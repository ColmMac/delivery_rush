"""Building blocks for the thumbnails: the game's own cars, town and plants as Blender scenes, plus sky, mountains and effects.

Everything is in studs. Blender's x, y, z are the game's x, -z, y, so a car's nose points along +y.
"""
import json, math, os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
for folder in ("nature", "cars"):
    sys.path.insert(0, f"{ROOT}/tools/{folder}")
import bpy
import numpy as np
from mathutils import Matrix, Vector
from specs import NAME  # the game's name on two lines, as on the cars

FONT_BLACK, FONT_ITALIC = "C:/Windows/Fonts/seguibl.ttf", "C:/Windows/Fonts/seguibli.ttf"
CARD, TAPE, ORANGE = "#c9925a", "#ffc21f", "#ff7a18"
HAZE = dict(color=(0.6, 0.75, 0.92), far=5200, most=0.8)


def lin(c):
    if isinstance(c, str):
        c = tuple(int(c[i:i + 2], 16) / 255 for i in (1, 3, 5))
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c[:3])


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATS.clear()
    for k in ("cars", "looks", "rims"):
        CACHE.pop(k, None)


MATS, CACHE = {}, {}


# ------------------------------------------------------------------------------------------ materials
def shader(m, base=None, rough=0.5, metal=0.0, coat=0.0, spec=0.5, glow=0.0, bump=None, haze=False):
    """Fills a material. `base` is a colour or a function(node tree) returning a socket; `bump` a function returning (socket, strength)."""
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value, b.inputs["Metallic"].default_value = rough, metal
    b.inputs["Coat Weight"].default_value, b.inputs["Specular IOR Level"].default_value = coat, spec
    b.inputs["Coat Roughness"].default_value = 0.03
    if callable(base):
        s = base(nt)
        nt.links.new(s, b.inputs["Base Color"])
        if glow:
            nt.links.new(s, b.inputs["Emission Color"])
    else:
        b.inputs["Base Color"].default_value = (*lin(base), 1)
        b.inputs["Emission Color"].default_value = (*lin(base), 1)
        m.diffuse_color = (*lin(base), 1)
    b.inputs["Emission Strength"].default_value = glow
    if bump:
        s, k = bump(nt)
        n = nt.nodes.new("ShaderNodeBump")
        n.inputs["Strength"].default_value, n.inputs["Distance"].default_value = k, 0.1
        nt.links.new(s, n.inputs["Height"])
        nt.links.new(n.outputs[0], b.inputs["Normal"])
    if haze:
        add_haze(m)
    return m


def add_haze(m):
    """Far things fade into the sky colour."""
    nt = m.node_tree
    out = nt.nodes["Material Output"]
    was = out.inputs[0].links[0].from_socket
    cam, div, power, mix, e = (nt.nodes.new(k) for k in ("ShaderNodeCameraData", "ShaderNodeMath", "ShaderNodeMath", "ShaderNodeMixShader", "ShaderNodeEmission"))
    div.operation, div.inputs[1].default_value = "DIVIDE", HAZE["far"]
    power.operation, power.inputs[1].default_value, power.use_clamp = "MINIMUM", HAZE["most"], True
    e.inputs[0].default_value = (*HAZE["color"], 1)
    nt.links.new(cam.outputs["View Distance"], div.inputs[0]); nt.links.new(div.outputs[0], power.inputs[0])
    nt.links.new(power.outputs[0], mix.inputs[0]); nt.links.new(was, mix.inputs[1]); nt.links.new(e.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs[0])


def mat(color, rough=0.5, metal=0.0, glow=0.0, coat=0.0, spec=0.5, haze=False, knit=False):
    key = (color, rough, metal, glow, coat, spec, haze, knit)
    if key not in MATS:
        bump = None
        if knit:
            def bump(nt):
                t = nt.nodes.new("ShaderNodeTexWave"); t.bands_direction = "Z"
                t.inputs["Scale"].default_value, t.inputs["Distortion"].default_value = 9, 1.5
                c = nt.nodes.new("ShaderNodeTexCoord"); nt.links.new(c.outputs["Object"], t.inputs[0])
                return t.outputs[1], 0.35
        MATS[key] = shader(bpy.data.materials.new(f"M {color} {len(MATS)}"), color, rough, metal, coat, spec, glow, bump, haze)
    return MATS[key]


def vertex_colour(nt, name="Col"):
    a = nt.nodes.new("ShaderNodeVertexColor"); a.layer_name = name
    return a.outputs[0]


def town_material(kind, wet=0.0, snow=0.0):
    """The Roblox materials, near enough. Colour comes from the mesh, patterns from the uv map, which is in studs."""
    key = ("town", kind, wet, snow)
    if key in MATS:
        return MATS[key]
    m = bpy.data.materials.new("Town " + kind)

    def pattern(nt):
        uv = nt.nodes.new("ShaderNodeUVMap").outputs[0]
        if kind == "Brick":
            t = nt.nodes.new("ShaderNodeTexBrick")
            t.inputs["Scale"].default_value, t.inputs["Brick Width"].default_value, t.inputs["Row Height"].default_value = 1, 1.3, 0.42
            t.inputs["Mortar Size"].default_value = 0.035
            t.inputs["Color1"].default_value, t.inputs["Color2"].default_value, t.inputs["Mortar"].default_value = (1.12,) * 3 + (1,), (0.72,) * 3 + (1,), (1.5, 1.45, 1.4, 1)
        elif kind in ("WoodPlanks", "RoofShingles"):
            t = nt.nodes.new("ShaderNodeTexBrick")
            t.inputs["Scale"].default_value = 1
            t.inputs["Brick Width"].default_value, t.inputs["Row Height"].default_value = (9, 0.8) if kind == "WoodPlanks" else (1.1, 0.8)
            t.inputs["Mortar Size"].default_value = 0.03
            t.inputs["Color1"].default_value, t.inputs["Color2"].default_value, t.inputs["Mortar"].default_value = (1.08,) * 3 + (1,), (0.86,) * 3 + (1,), (0.45,) * 3 + (1,)
        elif kind == "Pavement":
            t = nt.nodes.new("ShaderNodeTexBrick")
            t.offset = 0
            t.inputs["Scale"].default_value, t.inputs["Brick Width"].default_value, t.inputs["Row Height"].default_value, t.inputs["Mortar Size"].default_value = 1, 5, 5, 0.05
            t.inputs["Color1"].default_value, t.inputs["Color2"].default_value, t.inputs["Mortar"].default_value = (1.05,) * 3 + (1,), (0.93,) * 3 + (1,), (0.6,) * 3 + (1,)
        else:
            t = nt.nodes.new("ShaderNodeTexNoise")
            t.inputs["Scale"].default_value, t.inputs["Detail"].default_value = {"Asphalt": (5, 6), "Grass": (1.2, 8)}.get(kind, (0.35, 5))
        nt.links.new(uv, t.inputs[0])
        return t

    def base(nt):
        col = vertex_colour(nt)
        if kind in ("SmoothPlastic", "Metal", "Neon", "Glass"):
            return col
        t = pattern(nt)
        shade = t.outputs[0]
        if t.bl_idname == "ShaderNodeTexNoise":
            r = nt.nodes.new("ShaderNodeMapRange")
            r.inputs[1].default_value, r.inputs[2].default_value = 0.3, 0.7
            r.inputs[3].default_value, r.inputs[4].default_value = (0.65, 1.35) if kind in ("Grass", "Asphalt") else (0.88, 1.12)
            nt.links.new(t.outputs[0], r.inputs[0]); shade = r.outputs[0]
        x = nt.nodes.new("ShaderNodeMix"); x.data_type, x.blend_type = "RGBA", "MULTIPLY"
        x.inputs[0].default_value = 1
        nt.links.new(col, x.inputs[6]); nt.links.new(shade, x.inputs[7])
        return x.outputs[2]

    rough = {"Glass": 0.06, "Metal": 0.4, "SmoothPlastic": 0.45, "Asphalt": 0.85}.get(kind, 0.8)
    if wet and kind in ("Asphalt", "Pavement", "SmoothPlastic", "Concrete"):
        rough = 0.12 if kind == "Asphalt" else 0.25
    shader(m, base, rough, 0.2 if kind == "Metal" else 0, 0, 0.9 if kind == "Glass" else 0.5, 6.0 if kind == "Neon" else 0, haze=True)
    MATS[key] = m
    return m


# ------------------------------------------------------------------------------------------ small shapes
def link(ob, coll=None):
    (coll or bpy.context.scene.collection).objects.link(ob)
    return ob


def empty(name="root", at=(0, 0, 0), turn=0.0, parent=None):
    ob = link(bpy.data.objects.new(name, None))
    ob.location, ob.rotation_euler = at, (0, 0, math.radians(turn))
    if parent:
        ob.parent = parent
    return ob


def mesh(name, V, F, material, smooth=False, parent=None):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in V], [], [tuple(f) for f in F])
    if smooth:
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.materials.append(material)
    ob = link(bpy.data.objects.new(name, me))
    if parent:
        ob.parent = parent
    return ob


def box(size, at, material, bevel=0.08, rot=None, parent=None, segments=3, name="box"):
    """A box with rounded edges. `rot` is a matrix or angles in degrees."""
    x, y, z = (s / 2 for s in size)
    V = [(a * x, b * y, c * z) for a in (-1, 1) for b in (-1, 1) for c in (-1, 1)]
    F = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    ob = mesh(name, V, F, material, bevel > 0, parent)
    ob.location = at
    if rot is not None:
        ob.rotation_euler = rot.to_euler() if isinstance(rot, (Matrix,)) else tuple(math.radians(a) for a in rot)
    if bevel:
        m = ob.modifiers.new("b", "BEVEL")
        m.width, m.segments, m.harden_normals = min(bevel, min(size) * 0.45), segments, True
    return ob


def ball(size, at, material, parent=None, rot=None, n=24):
    size = (size,) * 3 if isinstance(size, (int, float)) else size
    V, F = [], []
    for i in range(n // 2 + 1):
        a = math.pi * i / (n // 2)
        for j in range(n):
            b = 2 * math.pi * j / n
            V.append((math.sin(a) * math.cos(b) * size[0] / 2, math.sin(a) * math.sin(b) * size[1] / 2, math.cos(a) * size[2] / 2))
    for i in range(n // 2):
        for j in range(n):
            k = (j + 1) % n
            F.append((i * n + j, (i + 1) * n + j, (i + 1) * n + k, i * n + k))
    ob = mesh("ball", V, F, material, True, parent)
    ob.location = at
    if rot is not None:
        ob.rotation_euler = tuple(math.radians(a) for a in rot)
    return ob


def lathe(profile, material, at=(0, 0, 0), parent=None, n=40, rot=None, smooth=True):
    V = [(r * math.cos(2 * math.pi * j / n), r * math.sin(2 * math.pi * j / n), z) for r, z in profile for j in range(n)]
    F = [(i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j) for i in range(len(profile) - 1) for j in range(n)]
    ob = mesh("lathe", V, F, material, smooth, parent)
    ob.location = at
    if rot is not None:
        ob.rotation_euler = tuple(math.radians(a) for a in rot)
    return ob


def words(text, size, material, at=(0, 0, 0), rot=(90, 0, 0), parent=None, font=FONT_ITALIC, depth=0.02, bevel=0.0, shear=0.0, align="CENTER", offset=0.0):
    cu = bpy.data.curves.new("words", "FONT")
    cu.body, cu.size, cu.extrude, cu.bevel_depth, cu.shear, cu.offset = text, size, depth, bevel, shear, offset
    cu.align_x, cu.align_y, cu.space_line = align, "CENTER", 0.85
    cu.font = next((f for f in bpy.data.fonts if os.path.normcase(os.path.abspath(f.filepath)) == os.path.normcase(os.path.abspath(font))), None) or bpy.data.fonts.load(font)
    cu.materials.append(material)
    ob = link(bpy.data.objects.new("words", cu))
    ob.location, ob.rotation_euler = at, tuple(math.radians(a) for a in rot)
    if parent:
        ob.parent = parent
    return ob


def parcel(size, at, rot=(0, 0, 0), parent=None, fragile=False, label=True):
    """A taped cardboard box with a white label."""
    size = (size, size * 0.85, size * 0.72) if isinstance(size, (int, float)) else size
    root = empty("parcel", at, parent=parent)
    root.rotation_euler = tuple(math.radians(a) for a in rot)
    w, d, h = size
    k = min(size)
    box(size, (0, 0, 0), mat(CARD, 0.8, spec=0.2), 0.03 * k, parent=root)
    box((w * 0.2, d + 0.03 * k, h + 0.03 * k), (0, 0, 0), mat(TAPE, 0.35), 0.01 * k, parent=root)
    if label:
        for side in (1, -1):
            box((w * 0.3, 0.02 * k, h * 0.3), (w * 0.29, side * (d / 2 + 0.01 * k), h * 0.2), mat("#f7f5ef", 0.6), 0.005, parent=root)
    if fragile:
        for side in (1, -1):
            box((w * 0.92, 0.02 * k, h * 0.34), (0, side * (d / 2 + 0.024 * k), -h * 0.2), mat("#e4252b", 0.5), 0.005, parent=root)
            words("FRAGILE", h * 0.27, mat("#ffffff", 0.5), (0, side * (d / 2 + 0.04 * k), -h * 0.2), (90, 0, 180 if side > 0 else 0), root, FONT_BLACK, 0.004)
    return root


def cash(at, rot, size=1.0, parent=None, bend=0.3):
    """One bank note, gently curved."""
    root = empty("cash", at, parent=parent)
    root.rotation_euler = tuple(math.radians(a) for a in rot)
    w, h, n = 2.0 * size, 1.0 * size, 10
    curve = lambda x: bend * size * (1 - math.cos(x / w * 3.2))  # level in the middle, so that the sign lies flat
    def strip(x0, x1, hh, lift, m):
        V, F = [], []
        for i in range(n + 1):
            x = x0 + (x1 - x0) * i / n
            V += [(x, -hh / 2, curve(x) + lift), (x, hh / 2, curve(x) + lift)]
        F = [(2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1) for i in range(n)]
        mesh("note", V, F, m, True, root)
    strip(-w / 2, w / 2, h, 0, mat("#3fae5a", 0.6))
    for s in (1, -1):
        strip(-w * 0.45, w * 0.45, h * 0.82, 0.008 * s * size, mat("#8fe39a", 0.6))
        strip(-w * 0.41, w * 0.41, h * 0.7, 0.014 * s * size, mat("#45b862", 0.6))
        words("£", h * 0.75, mat("#eaffea", 0.5), (0, 0, (0.03 if s > 0 else 0.03) * s * size), (0 if s > 0 else 180, 0, 0), root, FONT_BLACK, 0.001)
    return root


# ------------------------------------------------------------------------------------------ cars
def car(id, at=(0, 0, 0), turn=0.0, color=None, accent=None, rim=None, spin=0.0, steer=0.0, tint=0.07, parent=None, lights=4.0, pitch=0.0, roll=0.0, inside=60.0):
    """One of the game's cars. `turn` 0 points its nose along +y; `spin` is how far the wheels roll during the shutter, in degrees."""
    import body, build, cabin, specs, wheels
    if "rims" not in CACHE:
        CACHE["rims"], CACHE["looks"], CACHE["cars"] = wheels.build(), build.looks(), {}
        looks = CACHE["looks"]
        for name, v in dict(Trim=(0.35, 0, 0.3), Tyre=(0.8, 0, 0), Chrome=(0.08, 1, 0)).items():
            b = looks[name].node_tree.nodes["Principled BSDF"]
            b.inputs["Roughness"].default_value, b.inputs["Metallic"].default_value, b.inputs["Coat Weight"].default_value = v
        for name in ("Glass", "Screen"):
            b = looks[name].node_tree.nodes["Principled BSDF"]
            b.inputs["Alpha"].default_value, b.inputs["Roughness"].default_value, b.inputs["Coat Weight"].default_value = tint, 0.02, 0
        for name, k in dict(Headlight=lights, BrakeLight=3.0, Glow=9.0).items():
            looks[name].node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = k
    if id not in CACHE["cars"]:
        CACHE["cars"][id] = body.build(specs.CARS[id]).merged()
    s = dict(specs.CARS[id])
    s.update({k: v for k, v in dict(color=color, accent=accent, rim_color=rim).items() if v})
    was, specs.CARS[id] = specs.CARS[id], s
    obs = build.place(id, CACHE["cars"][id], CACHE["rims"], CACHE["looks"], None)
    specs.CARS[id] = was
    root = empty(id, at, turn, parent)
    root.rotation_euler = (math.radians(pitch), math.radians(roll), math.radians(turn))
    for ob in obs:
        ob.parent = root
        for m in ob.data.materials:
            if m.name.startswith(id + "P") or m.name.startswith(id + "A"):
                b = m.node_tree.nodes["Principled BSDF"]
                b.inputs["Roughness"].default_value, b.inputs["Metallic"].default_value = 0.32, 0.15
                b.inputs["Coat Weight"].default_value, b.inputs["Coat Roughness"].default_value = 1.0, 0.03
            if m.name.startswith(id + "R"):
                b = m.node_tree.nodes["Principled BSDF"]
                b.inputs["Roughness"].default_value, b.inputs["Metallic"].default_value = 0.22, 0.75
    if spin or steer:
        for ob in obs:
            if "Tyre" in ob.name or "Rim" in ob.name:
                lo, hi = np.min(ob.bound_box, 0), np.max(ob.bound_box, 0)
                c = (lo + hi) / 2
                ob.data.transform(Matrix.Translation(-Vector(c)))
                ob.location = c
                front = c[1] > 0
                ob.rotation_mode = "ZXY" if False else "XYZ"
                for f, k in ((0, -0.5), (1, 0), (2, 0.5)):
                    ob.rotation_euler = (math.radians(-spin * k), 0, math.radians(steer if front else 0))
                    ob.keyframe_insert("rotation_euler", frame=f)
    high = max(p[1] for p in s["roof"]) if s["roof"] else 6
    x, y, z, lean = cabin.driver(s, high)
    if not s["open"]:
        y -= min(0.6, max(0, y + 3.8 * math.cos(math.radians(lean)) + 0.25 - high))
    if inside:
        light((0, -z + 2.2, high - 0.9), inside, "#fff3e0", 0.5, parent=root, kind="POINT")
    root["seat"] = (x, -z, y, lean)
    root["high"] = high
    return root


def glass_off(root, names=("Screen", "Glass")):
    for ob in root.children:
        if any(m and m.name.split(".")[0] in names for m in getattr(ob.data, "materials", [])):
            ob.hide_render = True


# ------------------------------------------------------------------------------------------ town
def unit_shapes():
    """Corners, faces, and for each face which two axes its pattern runs along."""
    B = np.array([(a, b, c) for a in (-1, 1) for b in (-1, 1) for c in (-1, 1)], float) / 2
    boxf = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    W = np.array([(-1, -1, -1), (1, -1, -1), (1, -1, 1), (-1, -1, 1), (-1, 1, 1), (1, 1, 1)], float) / 2
    wedgef = [(0, 1, 2, 3), (3, 2, 5, 4), (0, 4, 5, 1), (0, 3, 4), (1, 5, 2)]
    C = np.array([(-1, -1, -1), (1, -1, -1), (1, -1, 1), (-1, -1, 1), (1, 1, -1)], float) / 2
    cornerf = [(0, 1, 2, 3), (0, 4, 1), (1, 4, 2), (3, 2, 4), (0, 3, 4)]
    n = 20
    ring = [(math.cos(2 * math.pi * i / n) / 2, math.sin(2 * math.pi * i / n) / 2) for i in range(n)]
    Y = np.array([(-0.5, a, b) for a, b in ring] + [(0.5, a, b) for a, b in ring])
    cylf = [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)] + [tuple(range(n))[::-1], tuple(range(n, 2 * n))]
    S, sf, a, b = [], [], 8, 14
    for i in range(a + 1):
        for j in range(b):
            p, q = math.pi * i / a, 2 * math.pi * j / b
            S.append((math.sin(p) * math.cos(q) / 2, math.cos(p) / 2, math.sin(p) * math.sin(q) / 2))
    for i in range(a):
        for j in range(b):
            sf.append((i * b + j, i * b + (j + 1) % b, (i + 1) * b + (j + 1) % b, (i + 1) * b + j))
    return dict(box=(B, boxf), wedge=(W, wedgef), corner=(C, cornerf), cyl=(Y, cylf), ball=(np.array(S), sf), ell=(np.array(S), sf))


def town_data():
    if "town" not in CACHE:
        data = json.load(open(f"{ROOT}/build/assets.json"))
        heights, k = json.load(open(f"{ROOT}/build/heights.json")), 0
        for p in data["city"]["placements"]:
            if p["y"] is None:
                p["y"] = heights[k] if k < len(heights) else 0
                k += 1
        CACHE["town"] = data
    return CACHE["town"]


PLANT = dict(TreeOak=("OakA", "OakB", "OakC"), TreeMaple=("MapleA", "MapleB"), TreeBirch=("BirchA", "BirchB"), TreePine=("PineA", "PineB", "PineC"),
             TreeSpruce=("SpruceA", "SpruceB"), Bush=("BushA", "BushB", "BushC"), Hedge=("Hedge",))


def town(centre, radius, wet=0.0, snow=0.25, winter=True, parent=None, lamps=0.0, skip=(), only=None, night=0.0, ground=True, trees=True, plants_near=None):
    """Everything the game puts within `radius` studs of `centre` (the game's x, z), moved so that the centre is the origin."""
    data, shapes = town_data(), unit_shapes()
    cx, cz = centre
    root = empty("town", parent=parent)
    bins, texts = {}, []

    def add(p, R, T):
        name = p.get("name") or ""
        if not winter and name.startswith("Winter"):
            return
        kind, glass, neon = p["mat"], p.get("glass"), p["mat"] == "Neon" or p.get("glow")
        if (p.get("transp") or 0) > 0.85:
            return
        rgb = p["rgb"]
        V, F = shapes[p["shape"]]
        size = np.maximum(np.array(p["size"], float), 0.02)
        local = V * size
        r = R @ np.array(p["rot"], float)
        world = local @ r.T + R @ np.array(p["pos"], float) + T
        key = "Neon" if neon else "Glass" if glass else {"LeafyGrass": "Grass", "Ground": "Grass", "Granite": "Concrete", "Limestone": "Concrete", "Plaster": "Concrete", "Marble": "Concrete", "Slate": "RoofShingles", "Fabric": "SmoothPlastic", "DiamondPlate": "Metal", "CorrodedMetal": "Metal", "Wood": "Concrete", "Cardboard": "Concrete", "Snow": "SmoothPlastic", "Rubber": "SmoothPlastic"}.get(kind, kind)
        lit = 1.0
        if glass and night:  # some windows have their lights on
            if random.random() < 0.5:
                key, rgb, lit = "Neon", random.choice([(255, 206, 130), (255, 224, 170), (190, 215, 255)]), 0.12 * night
        b = bins.setdefault(key, dict(V=[], F=[], C=[], U=[], n=0))
        col = np.array(lin([c / 255 for c in rgb])) * lit
        for f in F:
            q = local[list(f)]
            e = np.ptp(q, axis=0)
            thin = int(np.argmin(e)) if p["shape"] in ("box",) else int(np.argmin(e))
            uv = [i for i in (0, 1, 2) if i != thin]
            if 1 in uv:  # rows stay level
                uv = [i for i in uv if i != 1] + [1]
            b["U"].append(q[:, uv])
        b["F"] += [tuple(i + b["n"] for i in f) for f in F]
        b["V"].append(world)
        b["C"].append(np.tile(col, (len(V), 1)))
        b["n"] += len(V)
        if p.get("text"):
            texts.append((p, r, R @ np.array(p["pos"], float) + T))
        if p.get("screen"):
            texts.append((p, r, R @ np.array(p["pos"], float) + T))

    here = np.array([cx, 0, cz], float)
    if ground:
        for p in data["ground"]["prims"]:
            reach = max(p["size"][0], p["size"][2]) / 2
            if math.hypot(p["pos"][0] - cx, p["pos"][2] - cz) < radius + reach and not (only and only(p)):
                add(p, np.eye(3), -here)
    for p in data["city"]["placements"]:
        x, z = p["x"] - cx, p["z"] - cz
        asset = data["assets"][p["asset"]]
        big = asset["category"] not in ("Props", "ParkedCars")
        if math.hypot(x, z) > radius * (1.0 if big else 0.7) or p["asset"] in skip or asset["category"] == "ParkedCars" or p.get("display"):
            continue
        a = math.radians(p["ry"])
        if p["asset"] in PLANT:
            if trees:
                plant(random.choice(PLANT[p["asset"]]), (x, -z, p["y"]), p["ry"], p.get("scale") or 1, snow, root)
            continue
        R = np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]])
        prims = data["assets"][p["look"]]["prims"] if p.get("look") else asset["prims"]
        T = np.array([x, p["y"], z])
        for q in prims:
            if q.get("wheel"):
                continue
            if p.get("paint") and q.get("slot") in p["paint"]:
                q = dict(q, rgb=p["paint"][q["slot"]])
            if q.get("text") and q.get("key") == "sign" and p.get("sign"):
                q = dict(q, text=p["sign"])
            add(q, R, T)
        if lamps and p["asset"] in ("StreetLamp", "TownLamp"):
            l = bpy.data.lights.new("lamp", "POINT"); l.energy, l.color, l.shadow_soft_size = lamps, (1, 0.72, 0.42), 0.6
            o = link(bpy.data.objects.new("lamp", l)); o.parent = root
            o.location = (x, -z, p["y"] + (12 if p["asset"] == "TownLamp" else 20))
    for key, b in bins.items():
        V = np.concatenate(b["V"]); V = np.stack([V[:, 0], -V[:, 2], V[:, 1]], 1)
        me = bpy.data.meshes.new("Town " + key)
        me.from_pydata(V.tolist(), [], b["F"])
        me.color_attributes.new("Col", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.concatenate([np.concatenate(b["C"]), np.ones((len(V), 1))], 1).ravel())
        me.uv_layers.new(name="UVMap").data.foreach_set("uv", np.concatenate(b["U"]).ravel())
        me.materials.append(town_material(key, wet, snow))
        ob = link(bpy.data.objects.new("Town " + key, me)); ob.parent = root
    conv = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))
    for p, r, at in texts:
        turn = conv @ Matrix(r.tolist())
        front = Vector((0, 0, -p["size"][2] / 2 - 0.03))
        place = conv @ Vector(at.tolist()) + turn @ front
        # letters lie in x, y facing +z; the sign faces the part's own -z
        face = (turn @ Matrix(((-1, 0, 0), (0, 1, 0), (0, 0, -1)))).to_4x4()
        def write(text, w, h, x, y, color, font=FONT_BLACK, out=0.0):
            ob = words(text, 1, mat(color, 0.5, glow=0.25 + 1.6 * night, haze=False), parent=root, font=font, depth=0)
            bpy.context.view_layer.update()
            d = ob.dimensions
            k = min(w / max(d.x, 0.01), h / max(d.y, 0.01))
            ob.matrix_local = Matrix.Translation(place) @ face @ Matrix.Translation((x, y, out)) @ Matrix.Scale(k, 4)
        tone = lambda c: "#%02x%02x%02x" % tuple(int(v) for v in c) if not isinstance(c, str) else ("#" + c.lstrip("#"))
        w, h = p["size"][0], p["size"][1]
        if p.get("text"):
            write(p["text"], w * 0.94, h * 0.7, 0, 0, tone(p["fgrgb"]))
        for i, item in enumerate(p.get("screen") or []):
            x, y = (item["x"] - 0.5) * w, (0.5 - item["y"]) * h
            if item.get("text"):
                write(item["text"], item["w"] * w, item["h"] * h * 0.7, x, y, tone(item["color"]), out=0.05 + 0.01 * i)
            else:
                sw, sh = item["w"] * h, item["h"] * h
                n = 28
                rnd = min(1, item["round"] * 2) if item["round"] else 0
                V = []
                for j in range(n):
                    a = 2 * math.pi * j / n + 1e-4
                    c, s = math.cos(a), math.sin(a)
                    q = 1 / max(abs(c), abs(s))
                    q = q * (1 - rnd) + rnd
                    V.append((c * q * sw / 2, s * q * sh / 2, 0))
                turn2 = -math.radians(item.get("turn") or 0)  # cut off at the edge of the board
                c, q = math.cos(turn2), math.sin(turn2)
                V = [(min(max(x + u * c - v * q, -w / 2), w / 2), min(max(y + u * q + v * c, -h / 2), h / 2), 0) for u, v, _ in V]
                ob = mesh("shape", V, [tuple(range(n))], mat(tone(item["color"]), 0.5, glow=0.3 + 1.6 * night), parent=root)
                ob.matrix_local = Matrix.Translation(place) @ face @ Matrix.Translation((0, 0, 0.03 + 0.01 * i))
    return root


def plant_material(snow):
    key = ("plant", snow)
    if key in MATS:
        return MATS[key]
    m = bpy.data.materials.new("Plant")

    def base(nt):
        col = vertex_colour(nt)
        geo, sep, ramp, x = (nt.nodes.new(k) for k in ("ShaderNodeNewGeometry", "ShaderNodeSeparateXYZ", "ShaderNodeMapRange", "ShaderNodeMix"))
        ramp.inputs[1].default_value, ramp.inputs[2].default_value, ramp.inputs[4].default_value = 0.95 - snow * 0.9, 1.05 - snow * 0.7, min(1, snow * 1.6)
        x.data_type = "RGBA"; x.inputs[7].default_value = (0.86, 0.91, 1, 1)
        nt.links.new(geo.outputs["Normal"], sep.inputs[0]); nt.links.new(sep.outputs[2], ramp.inputs[0]); nt.links.new(ramp.outputs[0], x.inputs[0]); nt.links.new(col, x.inputs[6])
        return x.outputs[2] if snow else col
    MATS[key] = shader(m, base, 0.8, spec=0.2, haze=True)
    return m


def plant(name, at, turn=0, scale=1.0, snow=0.25, parent=None):
    import plants
    key = ("plant mesh", name, snow)
    if key not in MATS:
        kind, make = plants.PLANTS[name]
        obs = []
        for part, (V, N, F, C) in make().items():
            rgb = np.array(lin(plants.COLOURS.get(name, {}).get(part) or plants.COLOURS[kind][part]))
            conv = lambda a: np.stack([a[:, 0], -a[:, 2], a[:, 1]], 1)
            me = bpy.data.meshes.new(name + part)
            me.from_pydata(conv(V).tolist(), [], np.asarray(F).tolist())
            me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
            me.normals_split_custom_set_from_vertices(plants.unit(conv(N)).tolist())
            C = np.where(C <= 0.04045, C / 12.92, ((np.maximum(C, 0) + 0.055) / 1.055) ** 2.4)
            me.color_attributes.new("Col", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.concatenate([C * rgb, np.ones((len(C), 1))], 1).ravel())
            me.materials.append(plant_material(snow))
            obs.append(me)
        MATS[key] = obs
    for me in MATS[key]:
        ob = link(bpy.data.objects.new(name, me))
        ob.location, ob.rotation_euler, ob.scale = at, (0, 0, math.radians(turn)), (scale,) * 3
        if parent:
            ob.parent = parent


def land(color="#7d8a58", snow=0.5, size=4000, z=-0.62, parent=None):
    """Flat ground outside the town: grass with patches of snow."""
    m = bpy.data.materials.new("Land")

    def base(nt):
        c = nt.nodes.new("ShaderNodeTexCoord")
        out = []
        for scale, detail in ((0.02, 8), (0.4, 8)):
            t = nt.nodes.new("ShaderNodeTexNoise"); t.inputs["Scale"].default_value, t.inputs["Detail"].default_value = scale, detail
            nt.links.new(c.outputs["Object"], t.inputs[0]); out.append(t.outputs[0])
        add = nt.nodes.new("ShaderNodeMath"); add.operation = "ADD"
        nt.links.new(out[0], add.inputs[0]); nt.links.new(out[1], add.inputs[1])
        r = nt.nodes.new("ShaderNodeMapRange"); r.inputs[1].default_value, r.inputs[2].default_value = 1.5 - snow * 1.1, 1.56 - snow * 1.0
        nt.links.new(add.outputs[0], r.inputs[0])
        x = nt.nodes.new("ShaderNodeMix"); x.data_type = "RGBA"
        x.inputs[6].default_value, x.inputs[7].default_value = (*lin(color), 1), (0.84, 0.89, 0.97, 1)
        nt.links.new(r.outputs[0], x.inputs[0])
        return x.outputs[2]
    shader(m, base, 0.9, spec=0.2, haze=True)
    s = size
    return mesh("land", [(-s, -s, z), (s, -s, z), (s, s, z), (-s, s, z)], [(0, 1, 2, 3)], m, parent=parent)


# ------------------------------------------------------------------------------------------ sky and mountains
def fbm(shape, scale, octaves=6, seed=0, ridged=False, gain=0.5):
    """Smooth random hills on a grid, 0..1."""
    rng = np.random.default_rng(seed)
    h, w = shape
    out, amp, total = np.zeros(shape), 1.0, 0.0
    for o in range(octaves):
        f = scale * 2 ** o
        gw, gh = int(math.ceil(f * w / max(w, h))) + 3, int(math.ceil(f * h / max(w, h))) + 3
        g = rng.random((gh, gw))
        y, x = np.linspace(0, gh - 2.001, h), np.linspace(0, gw - 2.001, w)
        yi, xi = y.astype(int), x.astype(int)
        fy, fx = y - yi, x - xi
        fy, fx = (fy * fy * (3 - 2 * fy))[:, None], (fx * fx * (3 - 2 * fx))[None]
        v = (g[yi][:, xi] * (1 - fx) + g[yi][:, xi + 1] * fx) * (1 - fy) + (g[yi + 1][:, xi] * (1 - fx) + g[yi + 1][:, xi + 1] * fx) * fy
        if ridged:
            v = 1 - np.abs(2 * v - 1)
        out += v * amp; total += amp; amp *= gain
    return out / total


def mountains(facing, distance=900, height=420, spread=75, seed=3, snowline=0.3, rock="#6d7480", parent=None, at=(0, 0)):
    """A snowy range across the view. `facing` is the direction to it in degrees (0 = +y, 90 = +x)."""
    n, k = 520, 170
    H = fbm((k, n), 7, 7, seed, True, 0.48)
    H = (H - H.min()) / np.ptp(H)
    rows = np.sin(np.linspace(0, math.pi, k))[:, None] ** 0.8
    big = fbm((k, n), 3, 2, seed + 9)
    Z = height * rows * (0.25 + 0.95 * H ** 1.5) * (0.55 + 0.9 * big)
    a = np.radians(np.linspace(-spread, spread, n) + facing)[None]
    d = distance + np.linspace(0, distance * 0.8, k)[:, None]
    X, Y = np.sin(a) * d + at[0], np.cos(a) * d + at[1]
    V = np.stack([X, Y, Z - 12], -1).reshape(-1, 3)
    F = [(i * n + j, i * n + j + 1, (i + 1) * n + j + 1, (i + 1) * n + j) for i in range(k - 1) for j in range(n - 1)]
    m = bpy.data.materials.new("Mountain")

    def base(nt):
        geo, sep, up = (nt.nodes.new(q) for q in ("ShaderNodeNewGeometry", "ShaderNodeSeparateXYZ", "ShaderNodeSeparateXYZ"))
        nt.links.new(geo.outputs["Position"], sep.inputs[0]); nt.links.new(geo.outputs["Normal"], up.inputs[0])
        t = nt.nodes.new("ShaderNodeTexNoise"); t.inputs["Scale"].default_value, t.inputs["Detail"].default_value = 0.02, 8
        nt.links.new(geo.outputs["Position"], t.inputs[0])
        r = nt.nodes.new("ShaderNodeMapRange"); r.inputs[1].default_value, r.inputs[2].default_value = height * snowline * 0.5, height * snowline * 1.3
        nt.links.new(sep.outputs[2], r.inputs[0])
        s = nt.nodes.new("ShaderNodeMapRange"); s.inputs[1].default_value, s.inputs[2].default_value = 0.42, 0.62
        nt.links.new(up.outputs[2], s.inputs[0])
        p, q = nt.nodes.new("ShaderNodeMath"), nt.nodes.new("ShaderNodeMath")
        p.operation, q.operation = "MULTIPLY", "MULTIPLY"
        nt.links.new(r.outputs[0], p.inputs[0]); nt.links.new(s.outputs[0], p.inputs[1])
        q.inputs[1].default_value = 1
        nt.links.new(p.outputs[0], q.inputs[0])
        x = nt.nodes.new("ShaderNodeMix"); x.data_type = "RGBA"
        x.inputs[6].default_value, x.inputs[7].default_value = (*lin(rock), 1), (0.9, 0.94, 1, 1)
        nt.links.new(q.outputs[0], x.inputs[0])
        return x.outputs[2]
    shader(m, base, 0.95, spec=0.1, haze=True)
    return mesh("mountains", V.tolist(), F, m, True, parent)


def sky(top="#1f6fe0", low="#bfe2ff", strength=1.0, clouds=0.55, cloud="#ffffff", shade="#b9cbe6", scale=1.1, seed=0.0, light=None, stars=0.0):
    """Painted sky with drifting clouds. `light` (colour, strength) lights the scene in place of the picture."""
    w = bpy.data.worlds.new("sky"); bpy.context.scene.world = w; w.use_nodes = True
    nt = w.node_tree
    N, L = nt.nodes.new, nt.links.new
    bg, out = nt.nodes["Background"], nt.nodes["World Output"]
    tc, sep, ramp = N("ShaderNodeTexCoord"), N("ShaderNodeSeparateXYZ"), N("ShaderNodeValToRGB")
    L(tc.outputs["Generated"], sep.inputs[0]); L(sep.outputs[2], ramp.inputs[0])
    e = ramp.color_ramp.elements
    e[0].position, e[0].color, e[1].position, e[1].color = 0.0, (*lin(low), 1), 0.55, (*lin(top), 1)
    col = ramp.outputs[0]
    if clouds:
        up, dx, dy, comb = N("ShaderNodeMath"), N("ShaderNodeMath"), N("ShaderNodeMath"), N("ShaderNodeCombineXYZ")
        up.operation, up.inputs[1].default_value = "ADD", 0.16
        L(sep.outputs[2], up.inputs[0])
        for d, k in ((dx, 0), (dy, 1)):
            d.operation = "DIVIDE"; L(sep.outputs[k], d.inputs[0]); L(up.outputs[0], d.inputs[1]); L(d.outputs[0], comb.inputs[k])
        comb.inputs[2].default_value = seed
        noise = []
        for s, shift in ((scale, 0), (scale, 0.12)):
            t, mv = N("ShaderNodeTexNoise"), N("ShaderNodeVectorMath")
            mv.inputs[1].default_value = (shift, -shift, 0)
            t.inputs["Scale"].default_value, t.inputs["Detail"].default_value, t.inputs["Roughness"].default_value = s, 9, 0.55
            L(comb.outputs[0], mv.inputs[0]); L(mv.outputs[0], t.inputs[0]); noise.append(t.outputs[0])
        r = N("ShaderNodeMapRange"); r.inputs[1].default_value, r.inputs[2].default_value = 0.74 - clouds * 0.4, 0.92 - clouds * 0.4
        r.interpolation_type = "SMOOTHSTEP"; L(noise[0], r.inputs[0])
        s = N("ShaderNodeMapRange"); s.inputs[1].default_value, s.inputs[2].default_value = 0.45, 0.75
        L(noise[1], s.inputs[0])
        c = N("ShaderNodeMix"); c.data_type = "RGBA"; c.inputs[6].default_value, c.inputs[7].default_value = (*lin(cloud), 1), (*lin(shade), 1); L(s.outputs[0], c.inputs[0])
        edge = N("ShaderNodeMapRange"); edge.inputs[1].default_value, edge.inputs[2].default_value = 0.0, 0.1; L(sep.outputs[2], edge.inputs[0])
        both = N("ShaderNodeMath"); both.operation = "MULTIPLY"; L(edge.outputs[0], both.inputs[0]); L(r.outputs[0], both.inputs[1])
        x = N("ShaderNodeMix"); x.data_type = "RGBA"; L(both.outputs[0], x.inputs[0]); L(col, x.inputs[6]); L(c.outputs[2], x.inputs[7])
        col = x.outputs[2]
    if stars:
        t = N("ShaderNodeTexVoronoi"); t.inputs["Scale"].default_value = 130; L(tc.outputs["Generated"], t.inputs[0])
        r = N("ShaderNodeMapRange"); r.inputs[1].default_value, r.inputs[2].default_value, r.inputs[3].default_value, r.inputs[4].default_value = 0.03, 0.09, stars, 0
        L(t.outputs[0], r.inputs[0])
        x = N("ShaderNodeMix"); x.data_type, x.blend_type = "RGBA", "ADD"; x.inputs[0].default_value = 1; L(col, x.inputs[6]); L(r.outputs[0], x.inputs[7])
        col = x.outputs[2]
    L(col, bg.inputs[0]); bg.inputs[1].default_value = strength
    if light:
        b2, mix, path = N("ShaderNodeBackground"), N("ShaderNodeMixShader"), N("ShaderNodeLightPath")
        b2.inputs[0].default_value, b2.inputs[1].default_value = (*lin(light[0]), 1), light[1]
        L(path.outputs["Is Diffuse Ray"], mix.inputs[0]); L(bg.outputs[0], mix.inputs[1]); L(b2.outputs[0], mix.inputs[2]); L(mix.outputs[0], out.inputs[0])


def sun(turn, up, energy=4.0, color="#fff0d8", soft=1.2):
    """Light from the compass direction `turn` (0 = from +y, 90 = from +x), `up` degrees above the ground."""
    l = bpy.data.lights.new("sun", "SUN"); l.energy, l.color, l.angle = energy, lin(color), math.radians(soft)
    o = link(bpy.data.objects.new("sun", l))
    a, b = math.radians(turn), math.radians(up)
    d = Vector((math.sin(a) * math.cos(b), math.cos(a) * math.cos(b), math.sin(b)))
    o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    return o


def light(at, energy, color="#ffffff", size=2.0, aim=None, parent=None, kind="AREA", hide=True):
    l = bpy.data.lights.new("light", kind); l.energy, l.color = energy, lin(color)
    if kind == "AREA":
        l.size = size
    else:
        l.shadow_soft_size = size
    o = link(bpy.data.objects.new("light", l)); o.location = at
    if aim is not None:
        o.rotation_euler = (Vector(at) - Vector(aim)).to_track_quat("Z", "Y").to_euler()
    if parent:
        o.parent = parent
    if hide:
        o.visible_camera = False
        o.visible_glossy = kind == "AREA" and size > 6
    return o


# ------------------------------------------------------------------------------------------ fire, smoke, snow
def sprite(kind, seed):
    """A picture of one puff (r, g, b, alpha), worked out from noise."""
    n = 320
    y, x = np.mgrid[-1:1:n * 1j, -1:1:n * 1j]
    a, b = fbm((n, n), 4, 6, seed), fbm((n, n), 4, 6, seed + 50)
    px = np.empty((n, n, 4), np.float32)
    if kind == "smoke":
        def density(sx, sy):
            X, Y = x + (a - 0.5) * 0.9 + sx, y + (b - 0.5) * 0.9 + sy
            return np.clip(1.15 - np.hypot(X, Y) * 1.45 + (fbm((n, n), 6, 6, seed + 7) - 0.5) * 1.1, 0, 1)
        d, e = density(0, 0), density(0.12, 0.16)
        shade = np.clip(0.75 + (d - e) * 1.9, 0.28, 1.15)
        px[..., :3] = shade[..., None]
        px[..., 3] = np.clip(d * 1.8, 0, 1) ** 1.2 * np.clip((1 - np.hypot(x, y)) * 5, 0, 1)
    elif kind == "fire":  # a tongue of flame, foot at the bottom
        up = (y + 1) / 2  # 0 foot, 1 tip
        X = x + (a - 0.5) * 1.5 * up + (b - 0.5) * 0.5
        wide = 0.52 * np.sqrt(np.clip(up * 5, 0, 1)) * (1 - up) ** 0.75 + 0.02
        f = np.clip(1 - np.abs(X) / wide, 0, 1) * np.clip((1 - up) * 1.6 + (b - 0.45) * 1.8, 0, 1)
        f = np.clip(f * (0.65 + a), 0, 1)
        px[..., 0], px[..., 1], px[..., 2] = np.clip(0.5 + f * 3, 0, 1), np.clip(f * 1.35 - 0.05, 0, 1) ** 1.3, np.clip(f * 1.5 - 0.75, 0, 1)
        px[..., 3] = np.clip(f * 3.2, 0, 1) * np.clip(np.minimum(1 - np.abs(x), 1 - np.abs(y)) * 8, 0, 1)
    elif kind == "boom":  # a ball of fire
        d = np.clip(1.2 - np.hypot(x + (a - 0.5) * 1.1, y + (b - 0.5) * 1.1) * 1.5, 0, 1)
        f = np.clip(d * (0.3 + 1.5 * fbm((n, n), 7, 5, seed + 3, True)), 0, 1)
        px[..., 0], px[..., 1], px[..., 2] = np.clip(0.12 + f * 2.4, 0, 1), np.clip(f * 1.55 - 0.18, 0, 1) ** 1.3, np.clip(f * 1.5 - 0.85, 0, 1)
        px[..., 3] = np.clip(d * 2.6, 0, 1) * np.clip((1 - np.hypot(x, y)) * 6, 0, 1)
    elif kind == "flake":
        px[..., :3] = 1
        px[..., 3] = np.clip(1.25 - np.hypot(x, y) * 1.5, 0, 1) ** 1.5
    return px


def sprite_material(kind, seed, tint, glow, strength):
    key = ("sprite", kind, seed, tint, glow, strength)
    if key in MATS:
        return MATS[key]
    name = f"{kind}{seed}"
    im = bpy.data.images.get(name)
    if not im:
        px = sprite(kind, seed)
        im = bpy.data.images.new(name, px.shape[1], px.shape[0], alpha=True, float_buffer=False)
        im.alpha_mode = "CHANNEL_PACKED"
        im.pixels.foreach_set(px.ravel()); im.pack()
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree
    N, L = nt.nodes.new, nt.links.new
    t, mix, clear, tone = N("ShaderNodeTexImage"), N("ShaderNodeMixShader"), N("ShaderNodeBsdfTransparent"), N("ShaderNodeMix")
    t.image = im
    tone.data_type, tone.blend_type = "RGBA", "MULTIPLY"; tone.inputs[0].default_value = 1; tone.inputs[7].default_value = (*lin(tint), 1)
    L(t.outputs[0], tone.inputs[6])
    e = N("ShaderNodeEmission"); L(tone.outputs[2], e.inputs[0]); e.inputs[1].default_value = glow
    k = N("ShaderNodeMath"); k.operation = "MULTIPLY"; k.inputs[1].default_value = strength; L(t.outputs[1], k.inputs[0])
    L(k.outputs[0], mix.inputs[0]); L(clear.outputs[0], mix.inputs[1]); L(e.outputs[0], mix.inputs[2])
    L(mix.outputs[0], nt.nodes["Material Output"].inputs[0])
    MATS[key] = m
    return m


def puff(kind, at, size, tint="#ffffff", glow=1.0, strength=1.0, spin=None, seed=None, stretch=1.0, lean=None, parent=None):
    """A picture that always faces the camera (see `face`). Fire stands up; `lean` turns it, in degrees on the screen."""
    seed = random.randrange(5) if seed is None else seed
    ob = mesh("puff", [(-0.5, -0.5, 0), (0.5, -0.5, 0), (0.5, 0.5, 0), (-0.5, 0.5, 0)], [(0, 1, 2, 3)], sprite_material(kind, seed, tint, glow, strength), parent=parent)
    ob.data.uv_layers.new().data.foreach_set("uv", (0, 0, 1, 0, 1, 1, 0, 1))
    ob.location, ob.scale = at, (size, size * stretch, size)
    ob["spin"] = float(lean if lean is not None else (random.uniform(0, 360) if spin is None and kind != "fire" else (spin or 0)))
    ob.visible_shadow = False
    ob.visible_diffuse = ob.visible_glossy = kind in ("fire", "boom")
    return ob


def smoke(start, along, count=14, grow=(2, 7), tint="#ffffff", glow=0.95, strength=0.75, wild=0.35, parent=None):
    """A trail of puffs from `start` along a vector, growing and thinning out."""
    for i in range(count):
        k = (i + random.random()) / count
        s = grow[0] + (grow[1] - grow[0]) * k
        p = Vector(start) + Vector(along) * k + Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-0.2, 1))) * s * wild
        puff("smoke", p, s * random.uniform(0.8, 1.25), tint, glow * random.uniform(0.85, 1.1), strength * (1 - k * 0.6), parent=parent)


def blaze(at, size=3.0, count=10, spread=1.0, glow=5.0, lean=0.0, smoke_up=8, parent=None, dark="#2a2624"):
    """Burning: tongues of flame with a black plume above."""
    at = Vector(at)
    for i in range(smoke_up):
        k = i / max(1, smoke_up - 1)
        s = size * (0.8 + 1.4 * k)
        off = Vector((random.uniform(-0.3, 0.3) * s - lean * 0.03 * k * size, random.uniform(-0.3, 0.3) * s, size * (0.6 + 2.6 * k)))
        puff("smoke", at + off, s, dark, 0.7, 0.8 * (1 - 0.55 * k), parent=parent)
    for i in range(count):
        s = size * random.uniform(0.6, 1.15)
        puff("fire", at + Vector((random.uniform(-1, 1) * spread, random.uniform(-1, 1) * spread, s * 0.42)), s * 0.8, "#ffffff", glow, 1, stretch=1.5, lean=lean + random.uniform(-12, 12), parent=parent)
    light(at + Vector((0, 0, size * 0.6)), 260 * size ** 2, "#ff7a1c", size * 0.4, parent=parent, kind="POINT")


def snowfall(cam_at, aim, count=260, near=5, far=70, size=(0.05, 0.16), spread=0.75, glow=1.0):
    c, f = Vector(cam_at), (Vector(aim) - Vector(cam_at)).normalized()
    side = f.cross(Vector((0, 0, 1))).normalized(); up = side.cross(f)
    for _ in range(count):
        d = near + (far - near) * random.random() ** 0.8
        p = c + f * d + side * random.uniform(-1, 1) * d * spread + up * random.uniform(-1, 1) * d * spread * 0.6
        puff("flake", p, random.uniform(*size) * (1 + d * 0.02), "#ffffff", glow, 0.9, spin=0, seed=0)


def face():
    """Turns every puff towards the camera. Call last."""
    bpy.context.view_layer.update()
    cam = bpy.context.scene.camera.matrix_world.to_quaternion()
    for ob in bpy.context.scene.objects:
        if ob.name.startswith("puff"):
            size = ob.scale.copy()
            q = cam @ Matrix.Rotation(math.radians(ob["spin"]), 4, "Z").to_quaternion()
            at = ob.matrix_world.translation.copy()
            ob.parent = None
            ob.matrix_world = Matrix.LocRotScale(at, q, size)


# ------------------------------------------------------------------------------------------ camera and picture
def camera(at, aim, lens=35, roll=0.0, focus=None, fstop=2.8):
    c = bpy.data.cameras.new("cam"); c.lens, c.clip_end, c.clip_start = lens, 9000, 0.05
    o = link(bpy.data.objects.new("cam", c)); o.location = at
    o.rotation_euler = ((Vector(aim) - Vector(at)).to_track_quat("-Z", "Y") @ Matrix.Rotation(math.radians(roll), 4, "Z").to_quaternion()).to_euler()
    if focus is not None:
        c.dof.use_dof, c.dof.aperture_fstop = True, fstop
        c.dof.focus_distance = (Vector(focus) - Vector(at)).length
    bpy.context.scene.camera = o
    return o


def rush(ob, by):
    """Moves something by a vector while the shutter is open, for motion blur."""
    base = ob.location.copy()
    for f, k in ((0, -1), (1, 0), (2, 1)):
        ob.location = base + Vector(by) * k
        ob.keyframe_insert("location", frame=f)
    straight(ob)
    bpy.context.scene.render.use_motion_blur = True
    bpy.context.scene.render.motion_blur_shutter = 1.0
    bpy.context.scene.frame_set(1)


def straight(ob):
    act = ob.animation_data and ob.animation_data.action
    if not act:
        return
    curves = getattr(act, "fcurves", None)
    if curves is None:
        curves = [c for layer in act.layers for strip in layer.strips for bag in strip.channelbags for c in bag.fcurves]
    for c in curves:
        for k in c.keyframe_points:
            k.interpolation = "LINEAR"


def render(path, size=(1920, 1080), samples=96, threads=0):
    sc = bpy.context.scene
    for ob in sc.objects:
        straight(ob)
    if any(o.animation_data for o in sc.objects):
        sc.render.use_motion_blur, sc.render.motion_blur_shutter = True, 1.0
    sc.frame_set(1)
    sc.render.engine = "CYCLES"  # EEVEE freezes on this graphics chip
    c = sc.cycles
    c.device, c.samples, c.use_denoising, c.denoiser = "CPU", samples, True, "OPENIMAGEDENOISE"
    c.use_adaptive_sampling, c.adaptive_threshold = True, 0.03
    c.max_bounces, c.diffuse_bounces, c.glossy_bounces, c.transmission_bounces, c.transparent_max_bounces = 6, 2, 3, 2, 40
    c.sample_clamp_indirect, c.caustics_reflective, c.caustics_refractive = 4, False, False
    if threads:
        sc.render.threads_mode, sc.render.threads = "FIXED", threads
    sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = *size, 100
    sc.render.image_settings.file_format = "OPEN_EXR"
    sc.render.image_settings.color_depth = "16"
    sc.view_settings.view_transform = "Standard"
    sc.render.use_persistent_data = False
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
