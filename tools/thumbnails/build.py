"""blender -b --factory-startup -P tools/thumbnails/build.py -- --only getaway,payday [--draft] [--out assets/thumbnails] [--threads 4] [--blend]

Renders the thumbnails at 1920 x 1080. --draft makes quick small ones in build/thumbnails. --blend also saves each scene, to change by hand.
--relight only repeats the colour and lettering on the last raw render.
"""
import os, random, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bpy
import numpy as np
import finish, kit, scenes

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
opt = lambda k, d=None: args[args.index(k) + 1] if k in args else d
draft = "--draft" in args
size, samples = ((640, 360), 20) if draft else ((1920, 1080), int(opt("--samples", "110")))
work = f"{kit.ROOT}/build/thumbnails"
out = work if draft else os.path.abspath(opt("--out", f"{kit.ROOT}/assets/thumbnails"))
os.makedirs(work, exist_ok=True); os.makedirs(out, exist_ok=True)
haze = dict(kit.HAZE)
names = list(scenes.SCENES)
for name in (opt("--only") or ",".join(names)).split(","):
    began = time.time()
    raw = f"{work}/{name}{'-draft' if draft else ''}.exr"
    kit.reset(); kit.HAZE.update(haze); random.seed(name)
    look, lines = scenes.SCENES[name]()
    kit.face()
    if "--blend" in args:
        bpy.ops.wm.save_as_mainfile(filepath=f"{work}/{name}.blend", compress=True)
    if "--relight" not in args:
        kit.render(raw, size, samples, int(opt("--threads", "0")))
    rgb = finish.grade(finish.load(raw), **look)
    if lines:
        rgb = finish.stamp(rgb, finish.lettering(size, lines, f"{work}/{name}-letters.png"))
    file = f"{out}/{names.index(name) + 1:02d}_{name}.png"
    finish.save(file, rgb)
    print(f"saved {file} in {time.time() - began:.0f}s")
