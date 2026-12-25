"""Turns a raw render into the finished picture: glow, colour, sharpness, then lettering with a thick outline."""
import math, os
import bpy
import numpy as np
from mathutils import Matrix
import kit


def load(path):
    im = bpy.data.images.load(path, check_existing=False)
    w, h = im.size
    px = np.empty(w * h * 4, np.float32)
    im.pixels.foreach_get(px)
    bpy.data.images.remove(im)
    return px.reshape(h, w, 4)


def save(path, rgb, quality=None):
    h, w = rgb.shape[:2]
    im = bpy.data.images.new("out", w, h, alpha=False)
    im.colorspace_settings.name = "sRGB"
    im.pixels.foreach_set(np.concatenate([np.clip(rgb, 0, 1), np.ones((h, w, 1))], 2).astype(np.float32).ravel())
    im.filepath_raw, im.file_format = path, "JPEG" if path.endswith("jpg") else "PNG"
    im.save(quality=quality) if quality else im.save()
    bpy.data.images.remove(im)


def blur(a, r):
    """Gaussian blur through the Fourier transform; the edges are mirrored."""
    p = int(min(r * 3, min(a.shape[:2]) - 1))
    a = np.pad(a, ((p, p), (p, p), (0, 0)), "reflect")
    h, w = a.shape[:2]
    k = np.exp(-2 * (math.pi * r) ** 2 * (np.fft.fftfreq(h)[:, None] ** 2 + np.fft.rfftfreq(w)[None] ** 2))[..., None]
    out = np.fft.irfft2(np.fft.rfft2(a, axes=(0, 1)) * k, (h, w), axes=(0, 1))
    return out[p:h - p, p:w - p].astype(np.float32)


def grade(px, exposure=1.0, bloom=0.16, threshold=1.0, saturation=1.18, contrast=1.12, vignette=0.22, warm=0.0, sharpen=0.35):
    rgb = np.maximum(px[..., :3], 0) * exposure
    h, w = rgb.shape[:2]
    bright = np.minimum(np.maximum(rgb - threshold, 0), 6)
    glow = sum(blur(bright, r * h / 1080) * k for r, k in ((6, 0.5), (22, 0.32), (70, 0.18)))
    rgb = rgb + glow * bloom * 6
    knee = 0.7  # highlights roll off instead of clipping
    rgb = np.where(rgb > knee, knee + (1 - knee) * (1 - np.exp(-(rgb - knee) / (1 - knee) * 0.85)), rgb)
    rgb = np.where(rgb <= 0.0031308, rgb * 12.92, 1.055 * np.maximum(rgb, 1e-8) ** (1 / 2.4) - 0.055)
    rgb = 0.46 + (rgb - 0.46) * contrast
    grey = (rgb @ np.array([0.3, 0.59, 0.11], np.float32))[..., None]
    rgb = grey + (rgb - grey) * saturation
    rgb = rgb + np.array([warm, warm * 0.25, -warm], np.float32)
    if sharpen:
        rgb = rgb + (rgb - blur(rgb, 1.4 * h / 1080)) * sharpen
    y, x = np.mgrid[-1:1:h * 1j, -1:1:w * 1j]
    rgb = rgb * (1 - vignette * np.clip(np.hypot(x, y * 0.9) - 0.55, 0, 1) ** 1.5)[..., None]
    return np.clip(rgb, 0, 1).astype(np.float32)


def grown(alpha, r):
    """The letters' shape made fatter by r pixels."""
    h, w = alpha.shape
    p = int(r) + 3
    a = np.pad(alpha, p)
    H, W = a.shape
    y, x = np.minimum(np.arange(H), H - np.arange(H))[:, None], np.minimum(np.arange(W), W - np.arange(W))[None]
    disc = np.clip(r + 0.5 - np.hypot(x, y), 0, 1)
    out = np.fft.irfft2(np.fft.rfft2(a) * np.fft.rfft2(disc), (H, W))
    return np.clip(out / 3.5, 0, 1)[p:H - p, p:W - p].astype(np.float32)


def front(top, low, side):
    """Letters that shade from `top` to `low` on the front and are plain on the edges."""
    m = bpy.data.materials.new("letters"); m.use_nodes = True
    nt = m.node_tree
    N, L = nt.nodes.new, nt.links.new
    tc, sep, ramp, geo, dot, mix, e, sidec = (N(k) for k in ("ShaderNodeTexCoord", "ShaderNodeSeparateXYZ", "ShaderNodeValToRGB", "ShaderNodeTexCoord", "ShaderNodeSeparateXYZ", "ShaderNodeMix", "ShaderNodeEmission", "ShaderNodeRGB"))
    L(tc.outputs["Generated"], sep.inputs[0]); L(sep.outputs[1], ramp.inputs[0])
    r = ramp.color_ramp.elements
    r[0].position, r[0].color, r[1].position, r[1].color = 0.25, (*kit.lin(low), 1), 0.72, (*kit.lin(top), 1)
    L(geo.outputs["Normal"], dot.inputs[0])
    step = N("ShaderNodeMath"); step.operation = "GREATER_THAN"; step.inputs[1].default_value = 0.8; L(dot.outputs[2], step.inputs[0])
    sidec.outputs[0].default_value = (*kit.lin(side), 1)
    mix.data_type = "RGBA"; L(step.outputs[0], mix.inputs[0]); L(sidec.outputs[0], mix.inputs[6]); L(ramp.outputs[0], mix.inputs[7])
    L(mix.outputs[2], e.inputs[0]); L(e.outputs[0], nt.nodes["Material Output"].inputs[0])
    return m


LOOKS = dict(white=("#ffffff", "#dfe6f2", "#8b95aa"), orange=("#ffb52e", "#ff5a0a", "#a42c00"), yellow=("#fff27a", "#ffb300", "#b36200"), green=("#a6ff8c", "#25c94a", "#0d6b26"), red=("#ff6a55", "#e3151c", "#7d0509"), cyan=("#c9fbff", "#28c3ff", "#0a5fa8"))


def lettering(size, lines, tmp):
    """Draws lines of text on nothing. Each: dict(text, at=(x, y) from 0 to 1 with y up, size as a part of the height, look, turn, wide)."""
    kit.reset()
    sc = bpy.context.scene
    W, H = size
    for t in lines:
        ob = kit.words(t["text"], t["size"], front(*LOOKS[t.get("look", "white")]), font=t.get("font", kit.FONT_ITALIC), depth=0.012 + t["size"] * 0.1, bevel=0, align=t.get("align", "CENTER"), rot=(0, 0, 0))
        ob.data.space_character = t.get("space", 0.94)
        ob.rotation_euler = (math.radians(t.get("tip", 16)), math.radians(t.get("swing", 0)), math.radians(t.get("turn", 0)))
        ob.location = ((t["at"][0] - 0.5) * W / H, t["at"][1] - 0.5, 0)
        ob.scale = (t.get("wide", 1.0), 1, 1)
    cam = kit.camera((0, 0, 4), (0, 0, 0), 50)
    cam.data.sensor_width = 36
    cam.data.lens = 36 * 4 / (W / H)
    sc.render.film_transparent = True
    sc.render.engine = "CYCLES"
    sc.cycles.device, sc.cycles.samples, sc.cycles.use_denoising = "CPU", 24, False
    sc.render.resolution_x, sc.render.resolution_y = size
    sc.view_settings.view_transform = "Standard"
    sc.render.image_settings.file_format, sc.render.image_settings.color_mode = "PNG", "RGBA"
    sc.render.filepath = tmp
    bpy.ops.render.render(write_still=True)
    px = load(tmp)
    os.remove(tmp)
    return px


def stamp(rgb, px, outline=9, color=(0.035, 0.035, 0.05), rim=0, rim_color=(1, 1, 1), shadow=0.55):
    """Lays lettering over the picture: soft shadow, optional outer rim, dark outline, letters."""
    h = rgb.shape[0]
    k = h / 1080
    a = px[..., 3]
    over = lambda base, c, m: base * (1 - m[..., None]) + np.asarray(c, np.float32) * m[..., None]
    wide = grown(a, (outline + rim) * k)
    soft = blur(np.roll(wide, (-int(9 * k), int(3 * k)), (0, 1))[..., None], 8 * k)[..., 0]
    rgb = over(rgb, (0, 0, 0), np.clip(soft, 0, 1) * shadow)
    if rim:
        rgb = over(rgb, rim_color, wide)
    drop = np.maximum(grown(a, outline * k), np.roll(grown(a, outline * k), -int(5 * k), 0))
    rgb = over(rgb, color, drop)
    return rgb * (1 - a[..., None]) + px[..., :3] * a[..., None]
