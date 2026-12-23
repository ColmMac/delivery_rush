"""blender -b --factory-startup -P tools/nature/build.py -- [--only OakA,PineB] [--out build/nature] [--sheet out.png] [--samples 12] [--flat]

Builds the trees and plants, writes Nature.bin plus nature.json for bake.luau, and renders a contact sheet.
--flat ignores the vertex colours, to check that the shapes still work without them.
"""
import json, math, os, struct, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bpy
import numpy as np
from mathutils import Vector
import plants

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
opt = lambda k, d=None: args[args.index(k) + 1] if k in args else d


def pack(m):
    """The cars' compact mesh (see tools/cars/build.py), followed by a colour table (count, rgb bytes) and an index per vertex."""
    V, N, F, C = m
    used, F = np.unique(F, return_inverse=True)
    V, N, C, F = V[used], N[used], C[used], F.reshape(-1, 3)
    lo, hi = V.min(0), V.max(0)
    size = np.maximum(hi - lo, 0.02)
    q = np.round((V - lo) / size * 65535).clip(0, 65535).astype("<u2")
    n = np.round(plants.unit(N) * 127).astype("i1")
    for step in (6, 10, 16, 24):  # few distinct shades: the eye cannot tell, and Roblox stores less
        table, index = np.unique(np.round(np.clip(C, 0, 1) * 255 / step).astype(int), axis=0, return_inverse=True)
        if len(table) <= 64:
            break
    table = np.clip(table * step, 0, 255).astype("u1")
    assert len(V) < 65536 and len(table) < 256
    raw = struct.pack("<II", len(V), len(F)) + (lo + size / 2).astype("<f4").tobytes() + size.astype("<f4").tobytes() + q.tobytes() + n.tobytes() + F.astype("<u2").tobytes()
    raw += struct.pack("<B", len(table)) + table.tobytes() + index.reshape(-1).astype("u1").tobytes()
    return raw, dict(centre=(lo + size / 2).round(4).tolist(), size=size.round(4).tolist(), tris=len(F))


def colour(name, kind, part):
    return plants.COLOURS.get(name, {}).get(part) or plants.COLOURS[kind][part]


def main():
    t0 = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.threads_mode, bpy.context.scene.render.threads = "FIXED", 2
    names = opt("--only").split(",") if opt("--only") else list(plants.PLANTS)
    built = {}
    for name in names:
        built[name] = plants.PLANTS[name][1]()
        lo = np.min([m[0][np.unique(m[2])].min(0) for m in built[name].values()], 0)
        hi = np.max([m[0][np.unique(m[2])].max(0) for m in built[name].values()], 0)
        tris = {k: len(m[2]) for k, m in built[name].items()}
        print(f"{name:10s} {sum(tris.values()):4d} tris {tris}  x {lo[0]:.1f}..{hi[0]:.1f}  y {lo[1]:.1f}..{hi[1]:.1f}  z {lo[2]:.1f}..{hi[2]:.1f}")
    print(f"built {len(names)} in {time.time() - t0:.1f}s")
    if opt("--out"):
        write(opt("--out"), built)
    if opt("--sheet"):
        render(opt("--sheet"), built)
        print(f"rendered at {time.time() - t0:.1f}s")


def write(path, built):
    os.makedirs(path, exist_ok=True)
    blobs, data = [], {}
    for name, parts in built.items():
        kind = plants.PLANTS[name][0]
        data[name] = dict(kind=kind, parts={})
        for part, m in parts.items():
            raw, info = pack(m)
            key = f"{name}_{part}".encode()
            blobs.append(struct.pack("<B", len(key)) + key + struct.pack("<I", len(raw)) + raw)
            data[name]["parts"][part] = dict(info, color=colour(name, kind, part))
    open(f"{path}/Nature.bin", "wb").write(struct.pack("<I", len(blobs)) + b"".join(blobs))
    json.dump(data, open(f"{path}/nature.json", "w"), indent=1)


def lin(h):
    c = np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)])
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def to_blender(name, m, rgb, at, turn, flat):
    V, N, F, C = m
    conv = lambda a: np.stack([a[:, 0], -a[:, 2], a[:, 1]], 1)
    me = bpy.data.meshes.new(name)
    me.from_pydata(conv(V).tolist(), [], np.asarray(F).tolist())
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.normals_split_custom_set_from_vertices(plants.unit(conv(N)).tolist())
    # Roblox multiplies the display colours; undo the display curve so that the preview does the same
    C = np.ones_like(C) if flat else np.where(C <= 0.04045, C / 12.92, ((C + 0.055) / 1.055) ** 2.4)
    at_ = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    at_.data.foreach_set("color", np.concatenate([C * rgb, np.ones((len(C), 1))], 1).ravel())
    mat = bpy.data.materials.get("Plant")
    if not mat:
        mat = bpy.data.materials.new("Plant"); mat.use_nodes = True
        b = mat.node_tree.nodes["Principled BSDF"]
        b.inputs["Roughness"].default_value = 0.75
        b.inputs["Specular IOR Level"].default_value = 0.2
        a = mat.node_tree.nodes.new("ShaderNodeVertexColor"); a.layer_name = "Col"
        mat.node_tree.links.new(a.outputs[0], b.inputs["Base Color"])
        mat.use_backface_culling = True
        # Roblox does not draw the backs of faces: make them see-through here as well
        geo, clear, pick = (mat.node_tree.nodes.new(k) for k in ("ShaderNodeNewGeometry", "ShaderNodeBsdfTransparent", "ShaderNodeMixShader"))
        out = mat.node_tree.nodes["Material Output"]
        mat.node_tree.links.new(geo.outputs["Backfacing"], pick.inputs[0]); mat.node_tree.links.new(b.outputs[0], pick.inputs[1])
        mat.node_tree.links.new(clear.outputs[0], pick.inputs[2]); mat.node_tree.links.new(pick.outputs[0], out.inputs[0])
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    ob.location, ob.rotation_euler = (at[0], -at[1], 0), (0, 0, turn)
    bpy.context.scene.collection.objects.link(ob)


def render(path, built):
    sc = bpy.context.scene
    flat = "--flat" in args
    big = [n for n in built if plants.PLANTS[n][0].startswith("Tree")]
    small = [n for n in built if n not in big]
    cols = 6
    spots = {}
    for k, n in enumerate(big):
        spots[n] = ((k % cols) * 14.5, (k // cols) * 21)
    rows = math.ceil(len(big) / cols)
    x, z = -5, rows * 21 - 8 if big else 0
    for n in small:
        w = 11 if n == "Hedge" else 5.6 if n.startswith("Bush") else 4.6
        spots[n] = (x + w / 2, z); x += w
        if n == "Hedge" and big:
            pass
    for n, at in spots.items():
        for part, m in built[n].items():
            to_blender(n + part, m, lin(colour(n, plants.PLANTS[n][0], part)), at, 0.35 if n != "Hedge" else 0, flat)
    floor = bpy.data.meshes.new("floor")
    floor.from_pydata([(-400, -400, 0), (400, -400, 0), (400, 400, 0), (-400, 400, 0)], [], [(0, 1, 2, 3)])
    fm = bpy.data.materials.new("Floor"); fm.use_nodes = True
    fm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*(lin("#7DBB5C") * 0.9), 1)
    fm.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.95
    floor.materials.append(fm)
    sc.collection.objects.link(bpy.data.objects.new("floor", floor))
    world = bpy.data.worlds.new("w"); sc.world = world; world.use_nodes = True
    bg = world.node_tree.nodes["Background"]; bg.inputs[0].default_value, bg.inputs[1].default_value = (0.62, 0.78, 1, 1), 0.75
    sun = bpy.data.lights.new("sun", "SUN"); sun.energy, sun.angle, sun.color = 3.3, 0.06, (1, 0.93, 0.82)
    so = bpy.data.objects.new("sun", sun); so.rotation_euler = (math.radians(48), 0, math.radians(-38)); sc.collection.objects.link(so)
    P = np.array(list(spots.values()))
    x0, x1 = P[:, 0].min() - 8, P[:, 0].max() + 8
    if not big:
        x0, x1 = P[:, 0].min() - 3.5, P[:, 0].max() + 3
    tilt = math.radians(float(opt("--tilt", "72")))
    tall = 19 if big else 3
    depth = P[:, 1].max() - P[:, 1].min()
    cam = bpy.data.cameras.new("cam"); cam.type, cam.ortho_scale, cam.clip_end = "ORTHO", x1 - x0, 2000
    co = bpy.data.objects.new("cam", cam)
    co.rotation_euler = (tilt, 0, 0)
    co.location = Vector(((x0 + x1) / 2, -P[:, 1].mean() if len(P) == 1 else -(P[:, 1].max() + P[:, 1].min()) / 2, tall / 2)) + Vector((0, -math.sin(tilt), math.cos(tilt))) * 300
    sc.collection.objects.link(co); sc.camera = co
    W = int(opt("--width", "1500"))
    high = (depth + 6) * math.cos(tilt) + (tall + 2) * math.sin(tilt)
    sc.render.resolution_x, sc.render.resolution_y = W, int(W * high / (x1 - x0))
    sc.render.engine = "CYCLES"
    sc.cycles.device, sc.cycles.samples, sc.cycles.use_denoising = "CPU", int(opt("--samples", "12")), True
    sc.cycles.max_bounces, sc.cycles.transparent_max_bounces = 3, 8
    sc.view_settings.view_transform = "Standard"
    sc.render.filepath = os.path.abspath(path)
    bpy.ops.render.render(write_still=True)


main()
