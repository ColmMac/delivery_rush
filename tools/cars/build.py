"""blender -b -P tools/cars/build.py -- [--only A,B] [--sheet out.png] [--out build/cars]

Builds the cars and wheels, writes compact mesh files plus cars.json, and renders contact sheets.
Building goes quickest in parts: run it several times at once with different --only lists and the same --out,
then once with --join to put their notes together. In an open Blender, live.py shows single cars instead.
"""
import json, math, os, struct, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bpy
import numpy as np
from mathutils import Vector
import body, cabin, specs, wheels

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
opt = lambda k, d=None: args[args.index(k) + 1] if k in args else d


def hexrgb(h):
    return tuple(int(h[i:i + 2], 16) / 255 for i in (1, 3, 5))


def lin(c):
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


def material(name, rgb, rough, metal=0.0, glow=0.0, coat=0.0, painted=False, alpha=1.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*lin(rgb), 1)
    b.inputs["Roughness"].default_value, b.inputs["Metallic"].default_value = rough, metal
    b.inputs["Coat Weight"].default_value = coat
    if painted:  # colours stored on the corners
        a = m.node_tree.nodes.new("ShaderNodeVertexColor")
        a.layer_name = "Col"
        m.node_tree.links.new(a.outputs[0], b.inputs["Base Color"])
    if alpha < 1:
        b.inputs["Alpha"].default_value = alpha
        m.surface_render_method = "BLENDED"
    if glow:
        b.inputs["Emission Color"].default_value, b.inputs["Emission Strength"].default_value = (*lin(rgb), 1), glow
    return m


def to_blender(name, V, N, F, mat, scale=(1, 1, 1), offset=(0, 0, 0), flip=False, coll=None, colours=None):
    V, N = np.array(V) * scale, np.array(N) / np.array(scale)
    if flip:
        V, N = V * (-1, 1, -1), N * (-1, 1, -1)
    V = V + offset
    conv = lambda a: np.stack([a[:, 0], -a[:, 2], a[:, 1]], 1)
    me = bpy.data.meshes.new(name)
    me.from_pydata(conv(V).tolist(), [], np.array(F).tolist())
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    if len(me.vertices) == len(N):
        n = conv(N)
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        me.normals_split_custom_set_from_vertices(n.tolist())
    if colours:
        table = np.array([lin([v / 255 for v in c]) for c in colours[0]])
        me.color_attributes.new("Col", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.concatenate([table[colours[1]], np.ones((len(V), 1))], 1).ravel())
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    (coll or bpy.context.scene.collection).objects.link(ob)
    return ob


def join(path):
    """Puts the notes of builds that ran side by side into one cars.json."""
    data = dict(cars={}, wheels={})
    for name in sorted(os.listdir(path)):
        if name.startswith("cars-"):
            part = json.load(open(f"{path}/{name}"))
            data["cars"].update(part["cars"])
            data["wheels"] = part["wheels"]
            os.remove(f"{path}/{name}")
    missing = set(specs.CARS) - set(data["cars"])
    assert not missing, f"not built: {sorted(missing)}"
    json.dump(data, open(f"{path}/cars.json", "w"), indent=1)
    print(f"joined {len(data['cars'])} cars")


def main():
    t0 = time.time()
    if "--join" in args:
        join(opt("--out"))
        return
    bpy.ops.wm.read_factory_settings(use_empty=True)
    only = opt("--only")
    ids = only.split(",") if only else list(specs.CARS)
    wheel_meshes = wheels.build()
    built, report = {}, []
    for i in ids:
        s = specs.CARS[i]
        parts = body.build(s).merged()
        built[i] = parts
        tris = {k: len(v[2]) for k, v in parts.items()}
        w = 4 * (len(wheel_meshes["TyreRugged" if s["offroad"] else "Tyre"][2]) + len(wheel_meshes["Rim" + s["rim"]][2]))
        report.append(f"{i:14s} body {sum(tris.values()):5d} + wheels {w:4d} = {sum(tris.values()) + w:5d} tris, {len(parts)} parts")
    print("\n".join(report))
    print(f"built {len(ids)} in {time.time() - t0:.1f}s")
    out = opt("--out")
    if out:
        write(out, ids, built, wheel_meshes, f"cars-{ids[0]}.json" if only else "cars.json")
    sheet = opt("--sheet")
    if sheet:
        render(sheet, ids, built, wheel_meshes, opt("--view", "front"))
        print(f"rendered at {time.time() - t0:.1f}s")


def pack(m):
    """Compact mesh: counts, bounds, then positions (u16), normals (i8) and faces (u16)."""
    V, N, F = m[:3]
    used, F = np.unique(F, return_inverse=True)  # stray vertices would stretch the bounds
    V, N, F = V[used], N[used], F.reshape(-1, 3)
    lo, hi = V.min(0), V.max(0)
    size = np.maximum(hi - lo, 0.02)
    q = np.round((V - lo) / size * 65535).clip(0, 65535).astype("<u2")
    n = np.round(N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9) * 127).astype("i1")
    assert len(V) < 65536
    raw = struct.pack("<II", len(V), len(F)) + (lo + size / 2).astype("<f4").tobytes() + size.astype("<f4").tobytes() + q.tobytes() + n.tobytes() + F.astype("<u2").tobytes()
    if len(m) > 3:  # colour table, then an index per vertex; see MeshStore.luau
        table, index = m[3]
        raw += struct.pack("<B", len(table)) + bytes(v for c in table for v in c) + index[used].astype("u1").tobytes()
    return raw, (lo + size / 2).round(4).tolist(), size.round(4).tolist(), len(F)


def group(meshes):
    """Several meshes in one blob: count, then (name length, name, byte length, bytes)."""
    raw, info = struct.pack("<I", len(meshes)), {}
    for name, m in meshes.items():
        b, centre, size, tris = pack(m)
        raw += struct.pack("<B", len(name)) + name.encode() + struct.pack("<I", len(b)) + b
        info[name] = dict(centre=centre, size=size, tris=tris)
    return raw, info


def write(path, ids, built, wheel_meshes, notes):
    os.makedirs(path, exist_ok=True)
    data = dict(cars={}, wheels={})
    raw, data["wheels"] = group(wheel_meshes)
    open(f"{path}/Wheels.bin", "wb").write(raw)
    for i in ids:
        s = specs.CARS[i]
        raw, info = group(built[i])
        high = max(p[1] for p in s["roof"]) if s["roof"] else 6
        x, y, z, lean = cabin.driver(s, high)
        if not s["open"]:  # sink a usual avatar (3.8 from seat to crown) into the cushion rather than put it through the roof
            y = round(y - min(0.6, max(0, y + 3.8 * math.cos(math.radians(lean)) + 0.25 - high)), 2)
        open(f"{path}/{i}.bin", "wb").write(raw)
        top = max(m[0][:, 1].max() for k, m in built[i].items() if k in ("Paint", "Accent", "Trim"))
        low = float(body.curve(s["low"], 0.0))
        belt = float(body.curve(s["top"], 0.0))
        data["cars"][i] = dict(parts=info, spec={k: s[k] for k in ("color", "accent", "rim", "rim_color", "offroad", "open", "wheel", "track", "tyre_w", "axles")}, geometry=dict(
            width=round(s["W"] + 0.2, 2), length=round(s["zb"] - s["zf"], 2), front=s["zf"], back=s["zb"], wheel=s["wheel"], track=s["track"], axles=list(s["axles"]), clearance=round(low, 2), bodyTop=round(belt, 2),
            seat=[round(float(v), 2) for v in (x, y, z, lean)], cargo=list(s["cargo"] or (0, round(top, 2), 1.2)), open=s["open"],
            cabin=round(cabin.side(s), 2) if s["roof"] else round(s["W"] / 2, 2)))
    json.dump(data, open(f"{path}/{notes}", "w"), indent=1)


def looks():
    return dict(Trim=material("Trim", (0.045, 0.047, 0.055), 0.5), Glass=material("Glass", (0.42, 0.52, 0.6), 0.04, 0.0, 0, 1.0, alpha=0.3), Chrome=material("Chrome", (0.85, 0.86, 0.88), 0.12, 1.0),
                 Headlight=material("Headlight", (1, 0.98, 0.9), 0.3, 0, 2.2), BrakeLight=material("BrakeLight", (0.9, 0.05, 0.05), 0.3, 0, 1.2), Tyre=material("Tyre", (0.03, 0.03, 0.035), 0.75),
                 Glow=material("Glow", (0.1, 0.9, 1), 0.3, 0, 2), Seat=material("Seat", (0.35, 0.2, 0.12), 0.6), Screen=material("Screen", (0.42, 0.52, 0.6), 0.05, 0, 0, 1, alpha=0.3),
                Interior=material("Interior", (1, 1, 1), 0.6, painted=True), Detail=material("Detail", (1, 1, 1), 0.4, painted=True))


def place(i, built, wheel_meshes, fixed, coll):
    """One car as Blender objects, standing on the origin."""
    s = specs.CARS[i]
    paint, accent = material(i + "P", hexrgb(s["color"]), 0.25, 0.2, 0, 1.0), material(i + "A", hexrgb(s["accent"]), 0.3, 0.1, 0, 0.8)
    rimm = material(i + "R", hexrgb(s["rim_color"]), 0.3, 0.6)
    obs = [to_blender(i + p, *m[:3], {"Paint": paint, "Accent": accent}.get(p) or fixed[p], coll=coll, colours=m[3] if len(m) > 3 else None) for p, m in built.items()]
    for z in s["axles"]:
        for side in (-1, 1):
            scale, at = (s["tyre_w"], s["wheel"], s["wheel"]), (side * s["track"] / 2, s["wheel"] / 2, z)
            for nm, mt in (("TyreRugged" if s["offroad"] else "Tyre", fixed["Tyre"]), ("Rim" + s["rim"], rimm)):
                obs.append(to_blender(i + nm, *wheel_meshes[nm], mt, scale, at, side < 0, coll))
    return obs


def render(path, ids, built, wheel_meshes, view):
    sc = bpy.context.scene
    fixed = looks()
    cols = 3
    rows = math.ceil(len(ids) / cols)
    DX, DZ = 17.5, 21
    for k, i in enumerate(ids):
        cx, cz = (k % cols) * DX, (k // cols) * DZ
        ang = math.radians({"front": 35, "back": 145, "side": 90}[view])
        coll = bpy.data.collections.new(i)
        sc.collection.children.link(coll)
        obs = place(i, built[i], wheel_meshes, fixed, coll)
        root = bpy.data.objects.new(i, None)
        sc.collection.objects.link(root)
        for o in obs:
            o.parent = root
        root.rotation_euler = (0, 0, -ang)
        root.location = (cx, -cz, 0)
    floor = bpy.data.meshes.new("floor")
    floor.from_pydata([(-300, -300, 0), (300, -300, 0), (300, 300, 0), (-300, 300, 0)], [], [(0, 1, 2, 3)])
    floor.materials.append(material("Floor", (0.62, 0.66, 0.7), 0.85))
    sc.collection.objects.link(bpy.data.objects.new("floor", floor))
    world = bpy.data.worlds.new("w")
    sc.world = world
    world.use_nodes = True
    nt = world.node_tree
    bg = nt.nodes["Background"]
    tc, grad, ramp = nt.nodes.new("ShaderNodeTexCoord"), nt.nodes.new("ShaderNodeSeparateXYZ"), nt.nodes.new("ShaderNodeValToRGB")
    nt.links.new(tc.outputs["Generated"], grad.inputs[0]); nt.links.new(grad.outputs["Z"], ramp.inputs[0]); nt.links.new(ramp.outputs[0], bg.inputs[0])
    ramp.color_ramp.elements[0].color, ramp.color_ramp.elements[1].color = (0.75, 0.82, 0.9, 1), (0.25, 0.45, 0.8, 1)
    bg.inputs[1].default_value = 0.7
    sun = bpy.data.lights.new("sun", "SUN"); sun.energy, sun.angle = 3.2, 0.12
    so = bpy.data.objects.new("sun", sun); so.rotation_euler = (math.radians(42), 0, math.radians(38)); sc.collection.objects.link(so)
    cam = bpy.data.cameras.new("cam"); cam.type = "ORTHO"
    W, H = cols * DX, rows * DZ
    tilt = math.radians(66)
    cam.ortho_scale = W
    co = bpy.data.objects.new("cam", cam)
    centre = Vector(((cols - 1) * DX / 2, -(rows - 1) * DZ / 2, 2.6))
    co.location = centre + Vector((0, -math.sin(tilt), math.cos(tilt))) * 200
    co.rotation_euler = (tilt, 0, 0)
    cam.clip_end = 1000
    sc.collection.objects.link(co)
    sc.camera = co
    sc.render.resolution_x = 1500
    sc.render.resolution_y = int(1500 * ((rows - 1) * DZ * math.cos(tilt) + 13.5) / W)
    sc.render.engine = "CYCLES"  # EEVEE needs a graphics card
    sc.cycles.device, sc.cycles.samples, sc.cycles.use_denoising = "CPU", int(opt("--samples", "20")), True
    sc.cycles.max_bounces, sc.cycles.use_adaptive_sampling = 4, True
    sc.render.threads_mode, sc.render.threads = "FIXED", 6
    sc.view_settings.view_transform = "Standard"
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
