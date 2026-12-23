"""Puts chosen models side by side on a plain floor, to look at them in Studio before they go into the town.

python tools/assets/gallery.py OUT.json [name prefix ...]
lune run tools/assets/bake OUT.json OUT_DIR
"""
import json, sys
import buildings, homes
from dsl import Asset, dump

lib = {}
homes.build(lib); buildings.build(lib)
want = sys.argv[2:]
names = [n for n in lib if (not want and not n.endswith("B")) or any(n.startswith(w) for w in want)]
ground, places, x, z, deep = Asset("Ground"), [], 0.0, 0.0, 0.0
for n in names:
    s = [(abs(p["pos"][k]) + max(p["size"]) / 2) for p in lib[n].prims for k in (0,)]
    w = min(160, 2 * max(s) + 10)
    if x + w > 620:
        x, z = 0.0, z + 150
    places.append(dict(asset=n, x=x + w / 2, y=0, z=z, ry=0))
    x += w
ground.box(310, -1, z / 2, 700, 1, z + 200, "6F7F55", "Grass")
json.dump(dict(assets={k: dump(v) for k, v in lib.items()}, ground=dump(ground), backdrop=dump(Asset("Backdrop")), city=dict(placements=places, spawns=[])), open(sys.argv[1], "w"))
print([(p["asset"], round(p["x"]), round(p["z"])) for p in places])
