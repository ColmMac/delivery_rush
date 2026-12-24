"""The pictures on the Maps screen. Crops screenshots to 448 x 252 and writes them as raw pixels for bake_photos.luau:
blender -b --factory-startup -P tools/icons/photos.py -- Pinebrook=shot.jpg Manhaven=other.jpg && lune run tools/icons/bake_photos
Add :0.3 after a file name to take the crop from further left (0) or right (1); 0.5 is the middle.
"""
import bpy, os, sys
import numpy as np

W, H = 448, 252
os.makedirs("build/photos", exist_ok=True)
for entry in sys.argv[sys.argv.index("--") + 1:]:
    name, path = entry.split("=", 1)
    side = 0.5
    if path.rsplit(":", 1)[-1].replace(".", "", 1).isdigit():
        path, tail = path.rsplit(":", 1)
        side = float(tail)
    image = bpy.data.images.load(os.path.abspath(path))
    w, h = image.size
    cw, ch = (round(h * W / H), h) if w * H > h * W else (w, round(w * H / W))
    x = round((w - cw) * side)
    image.pixels  # loads it
    px = np.empty(w * h * 4, np.float32)
    image.pixels.foreach_get(px)
    px = px.reshape(h, w, 4)[::-1][:ch, x:x + cw, :3]
    # area average, by sampling each target pixel 4 x 4 times
    ys = np.minimum(((np.arange(H * 4) + 0.5) / (H * 4) * ch).astype(int), ch - 1)
    xs = np.minimum(((np.arange(W * 4) + 0.5) / (W * 4) * cw).astype(int), cw - 1)
    small = px[ys][:, xs].reshape(H, 4, W, 4, 3).mean((1, 3))
    grey = small.mean(2, keepdims=True)
    small = np.clip(((grey + (small - grey) * 1.2) - 0.5) * 1.1 + 0.53, 0, 1)  # a little brighter and richer
    (small * 63 + 0.5).astype(np.uint8).transpose(2, 0, 1).tofile(f"build/photos/{name}.raw")
    print("photo", name, w, h)
