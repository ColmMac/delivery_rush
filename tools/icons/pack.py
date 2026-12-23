"""Packs the rendered icons into one sheet: assets/roblox/Icons.png, build/icons/sheet.raw and names.json.
blender -b --factory-startup -P tools/icons/pack.py -- <folder of 256 px renders>
"""
import bpy, json, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from render import ICONS

CELL, COLUMNS, WIDTH, HEIGHT = 128, 8, 1024, 1024
folder = sys.argv[sys.argv.index("--") + 1]
names = [n for n, _ in ICONS]
assert len(names) <= COLUMNS * HEIGHT // CELL
sheet = np.zeros((HEIGHT, WIDTH, 4), np.float32)
for i, name in enumerate(names):
    image = bpy.data.images.load(os.path.join(os.path.abspath(folder), name + ".png"))
    w, h = image.size
    px = np.empty(w * h * 4, np.float32)
    image.pixels.foreach_get(px)
    px = px.reshape(h, w, 4)[::-1]
    px[..., :3] *= px[..., 3:]
    k = w // CELL
    small = px.reshape(CELL, k, CELL, k, 4).mean((1, 3))
    a = small[..., 3:]
    rgb = np.where(a > 0.004, small[..., :3] / np.maximum(a, 0.004), 0)
    # colour spreads a little past the edge, so shrinking the icon never picks up a dark rim
    known = a[..., 0] > 0.03
    for _ in range(4):
        total, count = np.zeros_like(rgb), np.zeros((CELL, CELL, 1), np.float32)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            m = np.roll(known, (dy, dx), (0, 1))[..., None]
            total += np.roll(rgb, (dy, dx), (0, 1)) * m
            count += m
        new = (~known) & (count[..., 0] > 0)
        rgb[new] = (total / np.maximum(count, 1))[new]
        known |= new
    rgb[~known] = 0
    y, x = i // COLUMNS * CELL, i % COLUMNS * CELL
    sheet[y:y + CELL, x:x + CELL] = np.concatenate([np.clip(rgb, 0, 1), a], 2)

os.makedirs("build/icons", exist_ok=True)
(sheet * 255 + 0.5).astype(np.uint8).tofile("build/icons/sheet.raw")
json.dump(names, open("build/icons/names.json", "w"))
out = bpy.data.images.new("sheet", WIDTH, HEIGHT, alpha=True)
out.alpha_mode = "STRAIGHT"
out.pixels.foreach_set(sheet[::-1].ravel())
out.filepath_raw, out.file_format = os.path.abspath("assets/roblox/Icons.png"), "PNG"
out.save()
print("packed", len(names))
