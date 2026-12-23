"""Step 2: shapes the land round the roads. Needs numpy, so it runs in Blender's Python:

blender -b --factory-startup -P tools/assets/terrain.py

Reads build/world.json (step 1). Writes build/terrain.bin, the voxels exactly as Roblox stores them (Terrain.SmoothGrid),
and build/heights.json, the height of the land under everything step 1 left standing "on the terrain".
"""
import json, math, os, struct, sys, time
import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../.."))
sys.path.insert(0, ROOT + "/tools/assets")
from region import GROUND, RIVER, TRACK, X0, X1, Z0, Z1

W = json.load(open(ROOT + "/build/world.json"))
started = time.time()
CX, CZ = (-20, 22), (-20, 18)                       # chunks of 128 studs
SEA, POND, FLOOR = -2.8, -1.7, -5                   # water levels; lowest voxel layer
GRASS, SAND, ROCK, MUD, SOIL, LEAFY, WATER = 2, 6, 8, 12, 14, 19, 1

x = (np.arange(CX[0] * 32, CX[1] * 32) * 4 + 2).astype(np.float32)
z = (np.arange(CZ[0] * 32, CZ[1] * 32) * 4 + 2).astype(np.float32)
X, Z = np.meshgrid(x, z, indexing="ij")
FAR = 400.0


def noise(size, seed):
    """Smooth noise from 0 to 1 with lumps of about `size` studs."""
    rnd = np.random.default_rng(seed)
    n = int(max(x[-1] - x[0], z[-1] - z[0]) / size) + 4
    v = rnd.random((n, n)).astype(np.float32)
    u, w = (X - x[0]) / size, (Z - z[0]) / size
    i, j = u.astype(int), w.astype(int)
    fu, fw = u - i, w - j
    fu, fw = fu * fu * (3 - 2 * fu), fw * fw * (3 - 2 * fw)
    return (v[i, j] * (1 - fu) + v[i + 1, j] * fu) * (1 - fw) + (v[i, j + 1] * (1 - fu) + v[i + 1, j + 1] * fu) * fw


def smooth(v):
    v = np.clip(v, 0, 1)
    return v * v * (3 - 2 * v)


def window(cx, cz, r):
    i = np.searchsorted(x, (cx - r, cx + r)); j = np.searchsorted(z, (cz - r, cz + r))
    return slice(*i), slice(*j)


def nearest(field, items, reach, fn):
    """field = min(field, fn) inside a window round each item (cx, cz, radius, ...)."""
    for cx, cz, r, *rest in items:
        s = window(cx, cz, r + reach)
        if field[s].size:
            field[s] = np.minimum(field[s], fn(X[s], Z[s], cx, cz, *rest))
    return field


def segments(edges):
    return [((a + c) / 2, (b + d) / 2, math.hypot(c - a, d - b) / 2 + h, a, b, c, d, h) for a, b, c, d, h in edges]


def to_segment(px, pz, cx, cz, a, b, c, d, h):
    dx, dz = c - a, d - b
    t = np.clip(((px - a) * dx + (pz - b) * dz) / (dx * dx + dz * dz), 0, 1)
    return np.hypot(px - a - dx * t, pz - b - dz * t) - h


def to_rect(px, pz, cx, cz, w, d, ry):
    a = math.radians(-ry)
    u, v = px - cx, pz - cz
    lx, lz = np.abs(u * math.cos(a) + v * math.sin(a)) - w / 2, np.abs(-u * math.sin(a) + v * math.cos(a)) - d / 2
    return np.hypot(np.maximum(lx, 0), np.maximum(lz, 0)) + np.minimum(np.maximum(lx, lz), 0)


def rects(items):
    return [(cx, cz, math.hypot(w, d) / 2, w, d, ry) for cx, cz, w, d, ry in items]


blank = lambda: np.full(X.shape, FAR, np.float32)
track = [(*p, *q, TRACK) for p, q in zip(W["track"], W["track"][1:] + W["track"][:1])]
road = nearest(blank(), segments(W["edges"] + track), FAR, to_segment)
pad = nearest(blank(), rects(W["pads"]), 260, to_rect)
bed = nearest(blank(), rects(W["beds"]), 260, to_rect)
circle = lambda px, pz, cx, cz, r: np.hypot(px - cx, pz - cz) - r
solid = nearest(blank(), [(a, b, r, r) for a, b, r in W["solid"]], 260, circle)
lawn = nearest(blank(), [(a, b, r, r) for a, b, r in W["lawns"]], 260, circle)
lake = nearest(blank(), [(a, b, r, r) for a, b, r in W["lakes"]], 260, circle)
apron = to_rect(X, Z, 1766, -150, 590, 1450, 0)             # the docks
river = np.abs(X - (1282 + 34 * np.sin(Z / 330.0 + 0.6) + 16 * np.sin(Z / 141.0)))
assert abs(river.min()) < 3

big, mid, small, fine = noise(340, 1), noise(120, 2), noise(38, 3), noise(15, 4)

# ------------------------------------------------------------------ height
free = np.minimum.reduce([road - 3, pad - 3, bed, solid + 2, lawn + 22, lake - 14, river - RIVER - 12, np.where(apron > 0, apron, 0)])
rise = smooth((free - 6) / 150)
field = blank()
for fx, fz, w, d, ry, kind in W["fields"]:
    field = np.minimum(field, to_rect(X, Z, fx, fz, w, d, ry))
rise *= 0.22 + 0.78 * smooth(field / 90)
h = GROUND + rise * (big * 24 + mid * 9 - 6 * (1 - big)) + smooth((free - 3) / 30) * (small - 0.35) * 2.2
edge = np.minimum.reduce([X - X0, Z - Z0, Z1 - Z])              # wooded hills along the limits of the map
h += smooth((300 - edge) / 330) * smooth((free - 10) / 110) * (38 + 70 * noise(230, 7) + 16 * mid)
coast = 1962 + 26 * noise(210, 9) - 13
beach = X - coast
quay = (Z > -872) & (Z < 572)
h = np.where(quay, np.where(X > X1 - 14, -16, h), np.where(beach > 0, GROUND - beach * 0.055 - np.maximum(0, beach - 90) * 0.07, h))
h = np.where((apron < 4) & (X < X1 - 14), -1.1, h)
h = np.minimum(h, np.interp(river, (0, 26, RIVER - 6, RIVER + 10, RIVER + 300), (-8.4, -7.6, -3.4, GROUND, 400)))
h = np.minimum(h, np.interp(lake, (-40, -14, 0, 12, 300), (-6.8, -6.0, -2.2, GROUND, 400)))
h = np.maximum(h, -17)

# --------------------------------------------------------------- materials
slope = np.hypot(*np.gradient(h, 4))
worn = noise(26, 11) * 0.6 + noise(70, 12) * 0.4
m = np.full(X.shape, GRASS, np.uint8)
m[worn > 0.66] = SOIL                                       # bare earth in patches
m[(worn > 0.60) & (worn <= 0.66)] = LEAFY
near = np.minimum(road, pad)
m[lawn + 26 * fine - 10 < 0] = LEAFY
verge = near < 6.5
m[verge] = np.where(small[verge] > 0.55, SOIL, LEAFY)       # blades would poke through the tarmac
m[(near >= 6.5) & (near < 11) & (small > 0.72)] = SOIL
m[bed + 9 * (fine - 0.5) + 5 * (small - 0.5) < 2] = SOIL    # red-brown earth round the houses
for fx, fz, w, d, ry, kind in W["fields"]:
    inside = to_rect(X, Z, fx, fz, w, d, ry) < 0
    a = math.radians(-ry)
    along = (X - fx) * math.cos(a) + (Z - fz) * math.sin(a)
    row = np.floor(along / 8).astype(int) % 2 == 0
    m[inside] = {"plough": np.where(row, SOIL, MUD), "stubble": np.where(row, GRASS, SOIL), "pasture": np.where(worn > 0.62, SOIL, LEAFY)}[kind][inside]
m[slope > 0.62] = SOIL
m[slope > 0.95] = ROCK
m[(river < RIVER + 14 + 6 * fine)] = np.where(small > 0.5, SOIL, MUD)[(river < RIVER + 14 + 6 * fine)]
m[river < RIVER - 8] = MUD
m[lake < 5 + 6 * fine] = SAND
m[~quay & (beach > -14 - 10 * fine)] = SAND
m[(apron < 6)] = SOIL
level = np.where(lake < 6, POND, SEA)
wet = (lake < 6) | (river < RIVER + 12) | ((X > 1900) & (beach > 0)) | (X > X1 - 14)
print("land shaped in %.1f s, highest %.0f" % (time.time() - started, h.max()))


# ------------------------------------------------------------------ voxels
def encode(mat, occ):
    """Runs of equal voxels, x fastest, then z, then y: flag, [occupancy], [count - 1]."""
    code = mat.astype(np.int32) * 256 + occ
    starts = np.flatnonzero(np.diff(code, prepend=-1))
    lengths = np.diff(np.append(starts, code.size))
    parts = (lengths + 255) // 256
    first = np.repeat(np.cumsum(parts) - parts, parts)
    k = np.arange(parts.sum()) - first
    starts, lengths = np.repeat(starts, parts), np.repeat(lengths, parts)
    n = np.minimum(256, lengths - k * 256)
    mm, oo = mat[starts], occ[starts]
    part = (mm > 0) & (oo < 255)
    rows = np.stack([mm | np.where(part, 0x40, 0) | np.where(n > 1, 0x80, 0), oo, n - 1], 1).astype(np.uint8)
    keep = np.stack([np.ones_like(part), part, n > 1], 1)
    return rows[keep].tobytes()


out, last, count = bytearray([1, 5]), (0, 0, 0), 0


def write(h, m, level, wet, CX, CZ):
    global out, last, count
    H = h - 2                                               # land (not water) sits half a voxel above what is stored
    top = int(math.floor(H.max() / 4 / 32))
    for cx in range(*CX):
        for cz in range(*CZ):
            s = (slice((cx - CX[0]) * 32, (cx - CX[0] + 1) * 32), slice((cz - CZ[0]) * 32, (cz - CZ[0] + 1) * 32))
            hh, mm, lv, ww = H[s].T, m[s].T, level[s].T, wet[s].T          # [z, x]
            for cy in range(-1, top + 1):
                low = (np.arange(cy * 32, cy * 32 + 32) * 4)[:, None, None]
                if hh.max() <= low[0, 0, 0] and cy >= 0:
                    continue
                occ = np.clip((hh - low) / 4, 0, 1)
                occ[(low < FLOOR * 4)[:, 0, 0]] = 0
                occ = np.rint(occ * 255).astype(np.int32)
                mat = np.where(occ > 0, mm, 0)
                sea = np.rint(np.clip((lv - low) / 4, 0, 1) * 255).astype(np.int32) * ww * (low >= FLOOR * 4)
                over = (sea > occ) & (occ < 255)
                mat, occ = np.where(over, WATER, mat), np.where(over, sea, occ)
                if not mat.any():
                    continue
                move = [struct.pack(">i", v - w) for v, w in zip((cx, cy, cz), last)]
                out += bytes(move[k][i] for i in range(4) for k in range(3)) + encode(mat.ravel(), occ.ravel())
                last, count = (cx, cy, cz), count + 1


write(h, m, level, wet, CX, CZ)
town = (x, z, h)

# ------------------------------------------------------------------ Manhaven: a flat island with one rolling park
M = W["metro"]
CX, CZ = (56, 81), (-10, 10)
x = (np.arange(CX[0] * 32, CX[1] * 32) * 4 + 2).astype(np.float32)
z = (np.arange(CZ[0] * 32, CZ[1] * 32) * 4 + 2).astype(np.float32)
X, Z = np.meshgrid(x, z, indexing="ij")
box = lambda x0, x1, z0, z1: to_rect(X, Z, (x0 + x1) / 2, (z0 + z1) / 2, x1 - x0, z1 - z0, 0)
road = nearest(blank(), segments(M["edges"]), 200, to_segment)
pad = nearest(blank(), rects(M["pads"]), 200, to_rect)
lake = nearest(blank(), [(a, b, r, r) for a, b, r in M["lakes"]], 200, circle)
shore, green = box(*M["shore"]), box(*M["park"])
small, fine, mid = noise(38, 21), noise(15, 22), noise(90, 23)
free = np.minimum.reduce([road - 3, pad - 3, lake - 14])
h = GROUND + np.where(green < 0, smooth((free - 4) / 60) * (mid * 9 + small * 2), 0)
h = np.minimum(h, np.interp(lake, (-40, -14, 0, 12, 300), (-6.8, -6.0, -2.2, GROUND, 400)))
h = np.where(shore > -5, -17, h)
m = np.full(X.shape, LEAFY, np.uint8)
m[green < 0] = np.where(small > 0.7, LEAFY, GRASS)[green < 0]
verge = np.minimum(road, pad) < 7
m[verge] = np.where(small > 0.6, SOIL, LEAFY)[verge]        # no grass blades: they would poke through the tarmac
m[lake < 5 + 6 * fine] = SAND
m[shore > -5] = MUD
sea = shore > -5
write(h, m, np.where(sea, SEA, POND), sea | (lake < 6), CX, CZ)
isle = (x, z, h)
open(ROOT + "/build/terrain.bin", "wb").write(out)


# ------------------------------------------------------ heights under things
def height(px, pz):
    x, z, h = isle if px > 5000 else town
    u, v = (px - x[0]) / 4, (pz - z[0]) / 4
    i, j = int(u), int(v)
    fu, fv = u - i, v - j
    return float((h[i, j] * (1 - fu) + h[i + 1, j] * fu) * (1 - fv) + (h[i, j + 1] * (1 - fu) + h[i + 1, j + 1] * fu) * fv)


json.dump([round(height(*p), 2) for p in W["standing"]], open(ROOT + "/build/heights.json", "w"))
print("terrain: %d chunks, %.1f MB, %d heights; %.1f s" % (count, len(out) / 1e6, len(W["standing"]), time.time() - started))
