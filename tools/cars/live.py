"""Shows cars in a Blender that is already open (for example through its MCP server):

	import sys; sys.path.insert(0, "<project>/tools/cars"); import live; live.show(["Hatchback"], "C:/out.png")

Each call reloads the sources, rebuilds the named cars in a scene called "Cars" and renders them as they stand in the garage.
"""
import importlib, math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector


def scene():
    sc = bpy.data.scenes.get("Cars") or bpy.data.scenes.new("Cars")
    bpy.context.window.scene = sc
    for ob in list(sc.collection.all_objects):
        bpy.data.objects.remove(ob)
    for coll in list(sc.collection.children):
        bpy.data.collections.remove(coll)
    bpy.ops.outliner.orphans_purge(do_recursive=True)
    return sc


def show(ids, path=None, angles=(35, 148), size=(760, 440), far=1.0, raised=0.3):
    """One row per car, one column per angle (0 is nose on)."""
    import shape, cabin, body, extras, buggy, specs, wheels, build
    for m in (shape, cabin, body, extras, buggy, specs, wheels, build):
        importlib.reload(m)
    sc = scene()
    rims, fixed, notes = wheels.build(), build.looks(), {}
    gap = 40
    for row, i in enumerate(ids):
        parts = body.build(specs.CARS[i]).merged()
        notes[i] = {k: len(m[2]) for k, m in parts.items()}
        for col, angle in enumerate(angles):
            coll = bpy.data.collections.new(f"{i} {angle}")
            sc.collection.children.link(coll)
            root = bpy.data.objects.new(f"{i} {angle}", None)
            sc.collection.objects.link(root)
            for ob in build.place(i, parts, rims, fixed, coll):
                ob.parent = root
                plain(ob)
            root.rotation_euler = (0, 0, -math.radians(angle))
            root.location = (col * gap, -row * gap, 0)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.lens_unit, cam.data.angle, cam.data.clip_end = "FOV", math.radians(36), 400
    # Workbench draws in an instant and shows clear glass; EEVEE locks up on some AMD laptop chips
    sc.render.engine = "BLENDER_WORKBENCH"
    look = sc.display.shading
    look.light, look.color_type, look.show_shadows, look.shadow_intensity = "STUDIO", "MATERIAL", True, 0.35
    look.show_specular_highlight, look.show_cavity, look.cavity_type = True, True, "SCREEN"
    look.background_type, look.background_color = "VIEWPORT", (0.46, 0.48, 0.52)
    sc.display.render_aa, sc.display.light_direction = "8", (-0.45, 0.45, 0.77)
    sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x, sc.render.resolution_y = size
    if path:
        shots = []
        for row, i in enumerate(ids):
            s = specs.CARS[i]
            high = max(p[1] for p in s["roof"]) if s["roof"] else 6
            away = (max(s["zb"] - s["zf"], 14) * 1.75 + max(0, high - 6) * 1.5) * far
            for col in range(len(angles)):
                at = Vector((col * gap, -row * gap, high * 0.44))
                cam.location = at + Vector((0, -1, raised)).normalized() * away
                cam.rotation_euler = (at - cam.location).to_track_quat("-Z", "Y").to_euler()
                for coll in sc.collection.children:
                    coll.hide_render = coll.name != f"{i} {angles[col]}"
                sc.render.filepath = f"{path}.{row}.{col}.png"
                bpy.ops.render.render(write_still=True)
                shots.append((row, col, sc.render.filepath))
        tile(path, shots, len(ids), len(angles), size)
    return notes


def plain(ob):
    """Gives a mesh plain colours that Workbench can draw, one material for each colour painted on it."""
    me = ob.data
    base = me.materials[0]
    shader = base.node_tree.nodes["Principled BSDF"].inputs
    if "Col" not in me.color_attributes:
        base.diffuse_color = (*shader["Base Color"].default_value[:3], shader["Alpha"].default_value)
        base.metallic, base.roughness = shader["Metallic"].default_value * 0.5, max(shader["Roughness"].default_value, 0.3)
        return
    slots = {}
    for poly in me.polygons:
        c = tuple(round(v, 4) for v in me.color_attributes["Col"].data[poly.vertices[0]].color)
        if c not in slots:
            name = "Plain " + " ".join(map(str, c[:3]))
            m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
            m.diffuse_color, m.roughness = c, 0.6
            slots[c] = len(me.materials)
            me.materials.append(m)
        poly.material_index = slots[c]


def tile(path, shots, rows, cols, size):
    import numpy as np
    w, h = size
    out = np.ones((rows * h, cols * w, 4), np.float32)
    for row, col, name in shots:
        im = bpy.data.images.load(name)
        px = np.empty(w * h * 4, np.float32)
        im.pixels.foreach_get(px)
        out[(rows - 1 - row) * h:(rows - row) * h, col * w:(col + 1) * w] = px.reshape(h, w, 4)
        bpy.data.images.remove(im)
        os.remove(name)
    im = bpy.data.images.new("sheet", cols * w, rows * h)
    im.pixels.foreach_set(out.ravel())
    im.filepath_raw, im.file_format = path, "PNG"
    im.save()
    bpy.data.images.remove(im)
