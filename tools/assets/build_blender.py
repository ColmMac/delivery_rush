"""Step 2: python build_blender.py [export] [previews] [city] [vehicles]   (pip install bpy)
Also runs inside Blender:  blender -b -P tools/assets/build_blender.py -- export previews city

Builds bevelled low-poly meshes, .blend sources, FBX files and preview renders from build/assets.json.
"""
import json, math, os, sys
import bpy, bmesh
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../.."))
DATA = json.load(open(ROOT + "/build/assets.json"))
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
args = args or ["export", "previews", "city"]
R2B = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))        # Roblox -> Blender axes

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# ------------------------------------------------- one palette texture for everything
COLORS = sorted({tuple(p["rgb"]) for a in list(DATA["assets"].values()) + [DATA["ground"]] for p in a["prims"]})
GRID, CELL = 8, 16
assert len(COLORS) <= GRID * GRID
SLOT = {c: i for i, c in enumerate(COLORS)}
img = bpy.data.images.new("DeliveryRushPalette", GRID * CELL, GRID * CELL)
px = [0.0] * (GRID * CELL * GRID * CELL * 4)
for y in range(GRID * CELL):
    for x in range(GRID * CELL):
        i = (y // CELL) * GRID + x // CELL
        c = COLORS[i] if i < len(COLORS) else (255, 0, 255)
        o = (y * GRID * CELL + x) * 4
        px[o:o + 4] = [c[0] / 255, c[1] / 255, c[2] / 255, 1.0]
img.pixels = px
os.makedirs(ROOT + "/assets/fbx", exist_ok=True)
img.filepath_raw = ROOT + "/assets/fbx/DeliveryRushPalette.png"
img.file_format = "PNG"
img.save()
img.pack()


def material(name, rough, metal=0.0, alpha=1.0, emit=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image, t.interpolation = img, "Closest"
    nt.links.new(t.outputs[0], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value, b.inputs["Metallic"].default_value = rough, metal
    b.inputs["Alpha"].default_value = alpha
    if emit:
        nt.links.new(t.outputs[0], b.inputs["Emission Color"])
        b.inputs["Emission Strength"].default_value = emit
    return m


MATS = dict(Body=material("DR_Body", 0.75), Glass=material("DR_Glass", 0.12, 0.25), Glow=material("DR_Glow", 0.4, emit=2.5))
font = bpy.data.fonts[0] if bpy.data.fonts else None


NO_BEVEL = [False]


def prim_mesh(bm, p, uv):
    """Append one primitive to bm, UV-mapped onto its palette cell."""
    sx, sy, sz = p["size"]
    tmp = bmesh.new()
    s = p["shape"]
    if s == "box":
        bmesh.ops.create_cube(tmp, size=1)
        bmesh.ops.scale(tmp, vec=(sx, sy, sz), verts=tmp.verts)
        m = min(sx, sy, sz)
        if m > 0.45 and not NO_BEVEL[0] and max(sx, sy, sz) < 200:
            bmesh.ops.bevel(tmp, geom=tmp.edges[:], offset=min(0.16, m * 0.14), segments=1, affect="EDGES")
    elif s == "wedge":
        x, y, z = sx / 2, sy / 2, sz / 2
        v = [tmp.verts.new(c) for c in ((-x, -y, -z), (x, -y, -z), (x, -y, z), (-x, -y, z), (-x, y, z), (x, y, z))]
        for f in ((0, 1, 2, 3), (3, 2, 5, 4), (0, 4, 5, 1), (0, 3, 4), (1, 5, 2)):
            tmp.faces.new([v[i] for i in f])
        bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    elif s == "cyl":
        n = 10 if sy < 1.3 else 16 if sy < 14 else 40
        bmesh.ops.create_cone(tmp, cap_ends=True, segments=n, radius1=sy / 2, radius2=sy / 2, depth=sx)
        bmesh.ops.rotate(tmp, verts=tmp.verts, matrix=Matrix.Rotation(math.pi / 2, 3, "Y"))
    elif s == "ball":
        bmesh.ops.create_icosphere(tmp, subdivisions=2 if sx > 1.5 else 1, radius=sx / 2)
        if p.get("foliage"):
            for vert in tmp.verts:      # chunky hand-cut canopy
                k = math.sin(vert.co.x * 3.1 + vert.co.y * 1.7) * math.cos(vert.co.z * 2.3)
                vert.co *= 1 + 0.06 * k
    finish(bm, tmp, uv, Matrix(p["rot"]), Vector(p["pos"]), tuple(p["rgb"]))


def finish(bm, tmp, uv, R, pos, col):
    i = SLOT[col]
    u, w = ((i % GRID) + 0.5) / GRID, ((i // GRID) + 0.5) / GRID
    vm = {v: bm.verts.new(R2B @ (R @ v.co + pos)) for v in tmp.verts}
    e = 0.3 / GRID
    for f in tmp.faces:
        nf = bm.faces.new([vm[v] for v in f.verts])
        k = len(f.verts)
        for j, l in enumerate(nf.loops):       # tiny non-degenerate island inside the cell
            a = 2 * math.pi * j / k
            l[uv].uv = (u + e * 0.5 * math.cos(a), w + e * 0.5 * math.sin(a))
    tmp.free()


def profile_mesh(bm, g, col, uv):
    """Vehicle shells: one closed silhouette with a slight tumblehome and bevelled shoulders."""
    tmp = bmesh.new()
    pts, hw = g["pts"], g["width"] / 2
    ring = [(pts[0][0], g["y0"])] + [tuple(p) for p in pts] + [(pts[-1][0], g["y0"])]
    ring = [p for i, p in enumerate(ring) if i == 0 or abs(p[0] - ring[i - 1][0]) + abs(p[1] - ring[i - 1][1]) > 0.02]
    top = max(p[1] for p in pts)
    span = max(0.1, top - g["y0"])
    lean = 0.34 if g.get("glass") else 0.12
    L, Rr = [], []
    for z, y in ring:
        w = hw - lean * (y - g["y0"]) / span
        L.append(tmp.verts.new((g["x"] - w, y, z))); Rr.append(tmp.verts.new((g["x"] + w, y, z)))
    n = len(ring)
    f1, f2 = tmp.faces.new(L), tmp.faces.new(Rr[::-1])
    for i in range(n):
        tmp.faces.new((L[i], L[(i + 1) % n], Rr[(i + 1) % n], Rr[i]))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    edges = {e for f in (f1, f2) for e in f.edges if (e.verts[0].co.y + e.verts[1].co.y) / 2 > g["y0"] + 0.05}
    bmesh.ops.bevel(tmp, geom=list(edges), offset=0.2, segments=2, profile=0.6, affect="EDGES", clamp_overlap=True)
    finish(bm, tmp, uv, Matrix.Identity(3), Vector((0, 0, 0)), col)


def layer(p):
    return "Glow" if p.get("glow") else "Glass" if p.get("glass") else "Body"


def build_asset(a, smooth_profiles=True):
    """-> [objects]; vehicles additionally get Wheel_xx objects with their origin on the hub."""
    groups = {}
    for p in a["prims"]:
        if p.get("transp") == 1:
            continue
        key = "Wheel_" + p["wheel"] if p.get("wheel") else layer(p)
        groups.setdefault(key, []).append(p)
    profs = a["meta"].get("profiles", {})
    objs = []
    for key, prims in groups.items():
        bm = bmesh.new()
        uv = bm.loops.layers.uv.new("Palette")
        seen = set()
        for p in prims:
            gid = p.get("group")
            if gid and smooth_profiles and gid in profs:
                if gid not in seen:
                    seen.add(gid)
                    profile_mesh(bm, profs[gid], tuple(p["rgb"]), uv)
                continue
            prim_mesh(bm, p, uv)
        me = bpy.data.meshes.new(a["name"] + "_" + key)
        if key.startswith("Wheel_"):
            hub = R2B @ Vector(prims[0]["pos"])
            bmesh.ops.translate(bm, verts=bm.verts, vec=-hub)
        bm.to_mesh(me)
        bm.free()
        me.materials.append(MATS["Body" if key.startswith("Wheel_") else key])
        ob = bpy.data.objects.new(a["name"] + "_" + key, me)
        if key.startswith("Wheel_"):
            ob.location = hub
        objs.append(ob)
    return objs


def text_objects(prims, sign=None, sign2=None):
    out = []
    for p in prims:
        if "text" not in p:
            continue
        s = sign if sign and p.get("key") == "sign" else sign2 if sign2 and p.get("key") == "sign2" else p["text"]
        cu = bpy.data.curves.new("txt", "FONT")
        cu.body, cu.align_x, cu.align_y = s, "CENTER", "CENTER"
        w, h = p["size"][0], p["size"][1]
        cu.size = min(h * 0.95, w / max(1, len(s)) * 1.45)
        cu.materials.append(flat(tuple(p["fgrgb"])))
        ob = bpy.data.objects.new("txt", cu)
        R = Matrix(p["rot"])
        # text plane: right = -X (viewer's right when looking at the -Z face), up = Y
        basis = Matrix(((-1, 0, 0), (0, 1, 0), (0, 0, -1)))
        M = (R2B @ R @ basis).to_4x4()
        M.translation = R2B @ (Vector(p["pos"]) + R @ Vector((0, 0, -0.2)))
        ob.matrix_world = M
        out.append(ob)
    return out


_flat = {}
def flat(c):
    if c not in _flat:
        m = bpy.data.materials.new("Text_%02X%02X%02X" % c)
        m.use_nodes = True
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        b.inputs["Base Color"].default_value = [(v / 255) ** 2.2 for v in c] + [1]
        _flat[c] = m
    return _flat[c]


def clear():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)


def stage(sun=3.2, sky=(0.62, 0.80, 0.95)):
    w = bpy.data.worlds.get("W") or bpy.data.worlds.new("W")
    scene.world = w
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value, bg.inputs[1].default_value = (*sky, 1), 0.75
    L = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    L.data.energy, L.data.angle, L.data.color = sun, 0.05, (1, 0.93, 0.82)
    L.rotation_euler = (math.radians(48), 0, math.radians(35 + 180))
    scene.collection.objects.link(L)


def render(path, cam, target, lens=50, res=(1280, 720), samples=14, far=6000):
    c = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    c.data.lens, c.data.clip_end = lens, far
    c.location = cam
    c.rotation_euler = (Vector(target) - Vector(cam)).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(c)
    scene.camera = c
    scene.render.engine = "CYCLES"
    scene.cycles.samples, scene.cycles.use_denoising, scene.cycles.max_bounces = samples, True, 4
    scene.view_settings.view_transform = "Standard"
    scene.render.resolution_x, scene.render.resolution_y = res
    scene.render.image_settings.file_format = "PNG"
    if path.endswith(".jpg"):
        scene.render.image_settings.file_format = "JPEG"
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(c)
    print("rendered", path, flush=True)


def link(objs, at=(0, 0, 0), ry=0):
    M = Matrix.Translation(R2B @ Vector(at)) @ Matrix.Rotation(math.radians(ry), 4, "Z")
    for o in objs:
        base = o.matrix_basis.copy()
        scene.collection.objects.link(o)
        o.matrix_basis = M @ base


if "export" in args:
    stats, os_blend = {}, ROOT + "/assets/blender"
    os.makedirs(os_blend, exist_ok=True)
    cats = {}
    for a in DATA["assets"].values():
        cats.setdefault(a["category"], []).append(a)
    for cat, items in cats.items():
        if cat == "ParkedCars":
            continue
        clear()
        x = 0
        for a in items:
            objs = build_asset(a)
            for o in objs:
                scene.collection.objects.link(o)
            root = bpy.data.objects.new(a["name"], None)
            scene.collection.objects.link(root)
            for o in objs:
                o.parent = root
            bpy.ops.object.select_all(action="DESELECT")
            root.select_set(True)
            for o in objs:
                o.select_set(True)
            d = f"{ROOT}/assets/fbx/{cat}"
            os.makedirs(d, exist_ok=True)
            bpy.ops.export_scene.fbx(filepath=f"{d}/{a['name']}.fbx", use_selection=True, object_types={"MESH", "EMPTY"},
                                     apply_unit_scale=True, global_scale=0.01, bake_space_transform=False, use_mesh_modifiers=True,
                                     mesh_smooth_type="FACE", add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
            for o in objs:
                o.data.calc_loop_triangles()
            stats[a["name"]] = dict(category=cat, triangles=sum(len(o.data.loop_triangles) for o in objs), objects=len(objs))
            w = max(max(abs((o.matrix_world @ Vector(c)).x) for c in o.bound_box) for o in objs)
            root.location.x = x + w      # lay the library out in a row inside the .blend
            x += 2 * w + 8
        bpy.ops.wm.save_as_mainfile(filepath=f"{os_blend}/{cat}.blend", compress=True)
    json.dump(stats, open(ROOT + "/assets/fbx/manifest.json", "w"), indent=1, sort_keys=True)
    print("exported", len(stats), "max tris", max(s["triangles"] for s in stats.values()))

if "vehicles" in args or "previews" in args:
    def sheet(names, path, gap, cam, target, ry=0, lens=34, roblox=False):
        clear(); stage()
        bm = bmesh.new(); bmesh.ops.create_grid(bm, size=900)
        me = bpy.data.meshes.new("floor"); bm.to_mesh(me); bm.free()
        me.materials.append(flat((205, 214, 220)))
        scene.collection.objects.link(bpy.data.objects.new("floor", me))
        x = -gap * (len(names) - 1) / 2
        for n in names:
            a = DATA["assets"][n]
            link(build_asset(a, not roblox) + text_objects(a["prims"]), (x, 0, 0), ry)
            x += gap
        render(path, cam, target, lens)
    P = ROOT + "/assets/previews/"
    os.makedirs(P, exist_ok=True)
    V = ["Hatchback", "DeliveryVan", "SportsSedan", "Performance", "Supercar"]
    # camera is on the FRONT side (+Y in Blender = -Z in Roblox)
    sheet(V, P + "vehicles.jpg", 13, (-16, 62, 24), (0, 0, 2), ry=-30)
    sheet(["Bramble", "Colt", "Titan", "Aurora", "VoltEV", "BigStomper"], P + "vehicles_more.jpg", 14, (-22, 86, 32), (0, 0, 3), ry=-30)
    if "robloxparts" in args:
        sheet(V, P + "vehicles_parts.jpg", 13, (-24, 44, 20), (0, 0, 2), ry=-30, roblox=True)
        sheet(V, P + "vehicles_rear_parts.jpg", 13, (24, 44, 14), (0, 0, 2), ry=150, roblox=True)
    if "previews" in args:
        sheet(["RestaurantDiner", "RestaurantPizza", "RestaurantCafe", "ShopConvenience", "ShopBakery"], P + "shops.jpg", 54, (60, 190, 62), (0, 0, 8))
        sheet(["HouseCottageCream", "HouseTownBrick", "HouseModernWhite", "HouseCottageBlue", "HouseTownMint"], P + "houses.jpg", 48, (60, 170, 58), (0, 0, 8))
        sheet(["OfficeTower", "WarehouseBlue", "Dealership", "DispatchHQ", "OfficeCobalt"], P + "landmarks.jpg", 105, (90, 370, 130), (0, 0, 22))
        sheet(["TreeOak", "TreeBirch", "TreePine", "TreeBlossom", "StreetLamp", "Bench", "SignSpeed30", "ParkingBarrier", "BusShelter", "CafeTable", "PostBox", "DeliveryBox", "ContainerRed", "ParkedCoral", "ParkedVan"],
              P + "props.jpg", 14, (30, 150, 45), (0, 0, 6), ry=25)

if "city" in args:
    clear(); stage(3.4)
    cache = {}
    def inst(name, at, ry, sign=None, sign2=None):
        a = DATA["assets"][name]
        if name not in cache:
            cache[name] = build_asset(a)
        copies = []
        for o in cache[name]:
            n = bpy.data.objects.new(o.name, o.data); n.location = o.location; copies.append(n)
        link(copies + (text_objects(a["prims"], sign, sign2)), at, ry)
    NO_BEVEL[0] = True
    link(build_asset(DATA["ground"]))
    NO_BEVEL[0] = False
    for p in DATA["city"]["placements"]:
        inst(p["asset"], (p["x"], p["y"], p["z"]), p["ry"], p.get("sign"), p.get("sign2"))
    P = ROOT + "/assets/previews/"
    S = 12
    # Blender axes: x = Roblox x, y = -Roblox z
    VIEWS = dict(aerial=((-1150, -1250, 760), (0, 40, 0), 38), dealer=((-230, -330, 58), (-120, -190, 4), 26), highstreet=((-330, 300, 62), (-120, 215, 0), 28),
                 hq=((330, -330, 60), (100, -190, 5), 26), homes=((-700, 520, 55), (-560, 400, 0), 28), industrial=((330, -300, 80), (520, -470, 0), 28),
                 street=((-252, 330, 9), (-250, 150, 7), 24), park=((-560, 740, 40), (-300, 600, 16), 26))
    only = [a[5:] for a in args if a.startswith("view=")]
    for name, (eye, target, lens) in VIEWS.items():
        if not only or name in only:
            render(P + "city_" + name + ".jpg", eye, target, lens, samples=S)
    for a in args:                                       # eye=x,y,z,tx,ty,tz[,lens] in Roblox coordinates -> build/view_N.jpg
        if a.startswith("eye="):
            v = [float(q) for q in a[4:].split(",")]
            render("%s/build/view_%d.jpg" % (ROOT, args.index(a)), (v[0], -v[2], v[1]), (v[3], -v[5], v[4]), v[6] if len(v) > 6 else 26, samples=S)

if "thumbs" in args:      # car thumbnails for tests/uishots.js, same angle as src/client/UI/Preview.luau
    for name, a in DATA["assets"].items():
        if a["category"] != "Vehicles":
            continue
        clear(); stage(3.0)
        scene.render.film_transparent = True
        link(build_asset(a, False) + text_objects(a["prims"]))
        L, top = a["meta"]["length"], a["meta"]["cargo"][1]
        k = (L * 1.75 + top * 0.7) / math.sqrt(0.62 ** 2 + 0.38 ** 2 + 0.78 ** 2)
        eye = R2B @ Vector((-0.62 * k, 0.38 * k + 2.2, -0.78 * k))
        os.makedirs(ROOT + "/build/ui", exist_ok=True)
        render(f"{ROOT}/build/ui/car_{name}.png", eye, R2B @ Vector((0, top * 0.45, 0)), 58, (420, 260), 8)
