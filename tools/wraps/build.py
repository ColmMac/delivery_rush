"""blender -b --factory-startup -P tools/wraps/build.py -- [--sheet out.png] [--only A,B]

Draws the car wraps. Writes build/wraps/<Name>.raw; then run  lune run tools/wraps/bake

Every wrap is one 1024 x 512 picture that fits all cars (src/server/MeshStore.luau lays it on them):
  rows   0-223  the sides, nose on the left, roof at the top. Both sides use the same picture
  rows 224-415  the top, from the middle of the car (first row) out to its edge
  rows 416-511  left half the nose, right half the tail, from the middle outwards

A wrap is drawn on one flat sheet, as if the car's skin were unrolled: z runs from the nose (0) to the tail (14) and g
from the middle of the roof (0) over the shoulder (3.5) and down the side (9.5), in studs. So a stripe or a flame runs
from the bonnet on to the doors without a break.

The animated ones also set a.glow, written as <Name>.glow: a small 256 x 128 picture of when each spot lights up, 1 to 255,
and 0 for never. Paintwork.luau plays it; the drawing itself never changes, so its edges stay sharp.

One byte a pixel: how much of the wrap covers the paint (low 4 bits) and which of its colours it is (high 4 bits). The
colours themselves are in src/shared/StyleConfig.luau, so a player can choose others.
"""
import math, os, sys
import bpy
import numpy as np

W, H, SS = 1024, 512, 2
SIDE, TOP, ENDS = (0, 224), (224, 416), (416, 512)
L, HALF, TALL = 14.0, 3.5, 6.0
rng = np.random.default_rng(7)


def sheet():
    """z, g and the size of a pixel, for every (supersampled) pixel."""
    w, h = W * SS, H * SS
    col = (np.arange(w) + 0.5) / w
    z, g, px = np.zeros((h, w)), np.zeros((h, w)), np.zeros((h, w))
    def rows(part):
        a, b = part[0] * SS, part[1] * SS
        return slice(a, b), ((np.arange(b - a) + 0.5) / (b - a))[:, None]
    s, v = rows(SIDE); z[s], g[s], px[s] = col * L, HALF + v * TALL, TALL / (224 * SS)
    s, v = rows(TOP); z[s], g[s], px[s] = col * L, v * HALF, HALF / (192 * SS)
    s, v = rows(ENDS)
    u = (col * 2) % 1
    z[s] = np.where(col < 0.5, -v * TALL, L + v * TALL)
    g[s], px[s] = u * HALF, TALL / (96 * SS)
    return z, g, px


Z, G, PX = sheet()
D = G - HALF                     # how far down the side
SIDES = (np.arange(H * SS) < SIDE[1] * SS)[:, None]
END = (np.arange(H * SS) >= ENDS[0] * SS)[:, None]
TOPS = ~SIDES & ~END
ink = lambda d: np.clip(0.5 - d / PX, 0, 1)      # from a distance (negative inside) to coverage
inside = lambda v, a, b: np.maximum(a - v, v - b)
smooth = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


class Art:
    """Layers painted over each other. tone 0 to 1 picks from the wrap's colours."""
    def __init__(self):
        self.a, self.t = np.zeros_like(Z), np.zeros_like(Z)
        self.glow = None

    def add(self, cover, tone):
        cover = np.clip(cover, 0, 1)
        a = cover + self.a * (1 - cover)
        self.t = np.where(a > 1e-6, (tone * cover + self.t * self.a * (1 - cover)) / np.maximum(a, 1e-6), 0)
        self.a = a


def noise(x, y, seed=0, octaves=3):
    out, amp, total = 0, 1.0, 0
    table = np.random.default_rng(seed).random((256, 256))
    for o in range(octaves):
        f = 2 ** o
        X, Y = x * f + 37.2 * o, y * f + 11.7 * o
        i, j = np.floor(X).astype(int), np.floor(Y).astype(int)
        u, v = X - i, Y - j
        u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
        q = lambda a, b: table[(i + a) % 256, (j + b) % 256]
        out = out + amp * ((q(0, 0) * (1 - u) + q(1, 0) * u) * (1 - v) + (q(0, 1) * (1 - u) + q(1, 1) * u) * v)
        total += amp; amp *= 0.5
    return out / total


def segment(z0, g0, z1, g1):
    """Distance to a line, and how far along it."""
    dz, dg = z1 - z0, g1 - g0
    t = np.clip(((Z - z0) * dz + (G - g0) * dg) / (dz * dz + dg * dg), 0, 1)
    return np.hypot(Z - z0 - t * dz, G - g0 - t * dg), t


def scatter(count, zs=(-4, 18), gs=(0, 9.5), apart=0.0, seed=1):
    r, out = np.random.default_rng(seed), []
    for _ in range(count * 30):
        p = (r.uniform(*zs), r.uniform(*gs))
        if all(math.hypot(p[0] - q[0], p[1] - q[1]) > apart for q in out):
            out.append(p)
            if len(out) == count:
                break
    return out, r


def near(z0, g0, r):
    """A box of pixels round a point, so small shapes are quick to draw."""
    m = (np.abs(Z - z0) < r) & (np.abs(G - g0) < r)
    return m


# the wraps --------------------------------------------------------------------------------------------
def stripes(a):
    top = np.where(SIDES, 9.0, G)
    a.add(ink(np.abs(top - 0.86) - 0.5), 0)
    a.add(ink(np.abs(top - 1.62) - 0.07), 1)


def rally(a):
    s = Z - 0.55 * (9.5 - G)
    for lo, hi, tone in ((5.0, 6.5, 0), (6.8, 7.8, 0.5), (8.1, 8.6, 1)):
        a.add(ink(inside(s, lo, hi) * 0.88), tone)
    low = np.where(SIDES, inside(D, 4.35, 4.75), 9)
    a.add(ink(np.maximum(low, s - 4.6)), 0)
    a.add(ink(np.maximum(np.where(SIDES, inside(D, 4.95, 5.1), 9), s - 4.6)), 1)


def halftone(z, g, size, radius):
    """Dots on a slanted grid; radius is a function of where the dot sits."""
    best = np.full_like(Z, 9.0)
    for off in (0, 0.5):
        i, j = np.round(z / size - off), np.round(g / (size) - off)
        cz, cg = (i + off) * size, (j + off) * size
        best = np.minimum(best, np.hypot(z - cz, g - cg) - radius(cz, cg) * size)
    return best


def fade(a):
    a.add(ink(halftone(Z, G, 0.5, lambda z, g: np.clip((z - 3.2) / 8.5, 0, 1) ** 0.8 * 0.56)), np.clip((Z - 5) / 9, 0, 1))


def checkers(a):
    size = 0.84
    i, j = np.floor(Z / size), np.floor(G / size)
    luck = np.random.default_rng(4).random((64, 64))[(i.astype(int) % 64), (j.astype(int) % 64)]
    keep = luck < smooth(i * size, 4.5, 9.0) * 1.05
    fz, fg = np.abs(Z / size - i - 0.5), np.abs(G / size - j - 0.5)
    a.add(ink((np.maximum(fz, fg) - 0.5) * size) * keep * ((i + j) % 2 == 0), 0)
    a.add(ink((np.maximum(fz, fg) - 0.5) * size) * keep * ((i + j) % 2 != 0), 1)


def camo(a):
    a.add(np.ones_like(Z), 0)
    for seed, tone, cut in ((11, 0.34, 0.51), (23, 0.67, 0.57), (31, 1, 0.64)):
        n = noise(Z * 0.42 + 9, G * 0.62 + 9, seed, 3)
        a.add(np.clip((n - cut) / 0.012 + 0.5, 0, 1), tone)


def pixels(a):
    size = 0.32
    z, g = (np.floor(Z / size) + 0.5) * size, (np.floor(G / size) + 0.5) * size
    n = noise(z * 0.42, g * 0.55, 5, 3) + (np.random.default_rng(3).random((97, 97))[(np.floor(Z / size).astype(int) % 97), (np.floor(G / size).astype(int) % 97)] - 0.5) * 0.16
    a.add(np.ones_like(Z), 0)
    for cut, tone in ((0.46, 0.34), (0.55, 0.67), (0.63, 1)):
        a.add((n > cut) * 1.0, tone)


def tiger(a):
    bend = noise(Z * 0.3, G * 0.5, 8, 2) * 3.4
    wave = np.sin((Z + bend) * 2.35 + G * 0.35)
    thin = 0.42 + 0.5 * np.abs(np.sin(G * 0.62 + 0.4)) * smooth(G, 0, 2.4) + 0.25 * (noise(Z * 0.9, G * 1.4, 12, 2) - 0.5)
    a.add(np.clip((wave - thin) / (PX * 6) + 0.5, 0, 1), 0)


def flames(a):
    r = np.random.default_rng(21)
    tongues, g = [], 0.0
    while g < 9.4:
        tongues.append((g, r.uniform(5.0, 9.4), r.uniform(0.44, 0.62), r.uniform(0, 6)))
        g += r.uniform(0.72, 0.98)
    for grow, tone in ((0.13, 1), (0.0, 0.5), (-0.17, 0)):
        d = Z - (1.7 + grow * 2) + 0.3 * np.sin(G * 3)
        for g0, long, wide, phase in tongues:
            t = np.clip(Z / (long + grow * 5), 0, 1)
            centre = g0 + 0.34 * np.sin(Z * 1.05 + phase) * t
            body = np.abs(G - centre) - (wide * (1 - t) ** 0.75 * (0.72 + 0.28 * np.sin(Z * 1.6 + phase)) + grow * (1 - t))
            d = np.minimum(d, np.maximum(body, Z - long - grow * 5))
        a.add(ink(d), tone)


def lightning(a):
    r = np.random.default_rng(15)
    for g0, seedz in ((5.9, 0.4), (1.5, 1.2)):
        pts, z, up = [], -0.5 + seedz, 1
        while z < 14.5:
            pts.append((z, g0 + up * r.uniform(0.5, 0.95)))
            z += r.uniform(1.5, 2.1) if up > 0 else r.uniform(0.35, 0.6); up = -up
        lines = [(*p, *q, 0.36) for p, q in zip(pts, pts[1:])]
        for p in pts[1::2]:
            lines.append((*p, p[0] + r.uniform(1.1, 1.8), p[1] + r.choice([-1, 1]) * r.uniform(0.7, 1.1), 0.17))
        for grow, tone in ((0.14, 1), (0, 0)):
            d = np.full_like(Z, 9.0)
            for z0, a0, z1, a1, w in lines:
                dist, t = segment(z0, a0, z1, a1)
                d = np.minimum(d, dist - w * (1 - 0.75 * t if w < 0.2 else 1 - 0.35 * np.abs(2 * t - 1)) - grow)
            a.add(ink(d), tone)


def splatter(a):
    for tone, seed, count in ((1, 3, 13), (0.5, 9, 11), (0, 14, 12)):
        spots, r = scatter(count, apart=1.5, seed=seed)
        d = np.full_like(Z, 9.0)
        for z0, g0 in spots:
            big = r.uniform(0.35, 0.95)
            m = near(z0, g0, big * 3.4)
            z, g = Z[m] - z0, G[m] - g0
            th, rad = np.arctan2(g, z), np.hypot(z, g)
            k = [r.uniform(0, 6) for _ in range(3)]
            edge = big * (0.8 + 0.16 * np.sin(5 * th + k[0]) + 0.13 * np.sin(8 * th + k[1]) + 0.1 * np.sin(13 * th + k[2]))
            best = rad - edge
            for _ in range(int(r.integers(5, 10))):
                q, far, size = r.uniform(0, 6.28), big * r.uniform(1.3, 2.7), big * r.uniform(0.07, 0.24)
                best = np.minimum(best, np.hypot(z - far * math.cos(q), g - far * math.sin(q)) - size)
            d[m] = np.minimum(d[m], best)
        a.add(ink(d), tone)


def hexes(size):
    """Distance to the nearest edge of a honeycomb, and the middle of each cell."""
    s3 = math.sqrt(3)
    best = None
    for off in (0, 0.5):
        i, j = np.round(Z / size - off), np.round(G / (size * s3) - off)
        cz, cg = (i + off) * size, (j + off) * size * s3
        d = (Z - cz) ** 2 + (G - cg) ** 2
        if best is None:
            best = (d, cz, cg)
        else:
            m = d < best[0]
            best = tuple(np.where(m, x, y) for x, y in zip((d, cz, cg), best))
    z, g = np.abs(Z - best[1]), np.abs(G - best[2])
    return size / 2 - np.maximum(z, z / 2 + g * s3 / 2), best[1], best[2]


def honeycomb(a):
    edge, cz, cg = hexes(0.92)
    much = smooth(cz, 2.0, 12.5)
    luck = noise(cz * 3.1, cg * 3.7, 2, 1)
    a.add(ink(0.05 + 0.3 * (1 - much) - edge) * (much > 0.03), np.where(luck > 0.6, 1, np.where(luck > 0.42, 0.5, 0)))


def star(z0, g0, r, points, deep, turn):
    m = near(z0, g0, r * 1.1)
    z, g = Z[m] - z0, G[m] - g0
    th = (np.arctan2(g, z) + turn) % (2 * math.pi / points) - math.pi / points
    return m, np.hypot(z, g) - r * (deep + (1 - deep) * (np.abs(th) * points / math.pi) ** 1.6)


def galaxy(a):
    n = noise(Z * 0.24 + 0.5 * noise(Z * 0.5, G * 0.5, 41, 2), G * 0.42, 40, 4)
    glow = np.clip((n - 0.34) * 2.6, 0, 1) ** 1.25
    a.add(np.ones_like(Z), glow * 0.78)
    stars, r = scatter(150, seed=6)
    for k, (z0, g0) in enumerate(stars):
        if k < 16:
            m, d = star(z0, g0, r.uniform(0.28, 0.5), 4, 0.1, 0)
        else:
            m = near(z0, g0, 0.2); d = np.hypot(Z[m] - z0, G[m] - g0) - r.uniform(0.025, 0.06)
        c = np.zeros_like(Z); c[m] = np.clip(0.5 - d / PX[m], 0, 1)
        a.add(c, 1)


# season wraps -----------------------------------------------------------------------------------------
def icicles(a):
    r = np.random.default_rng(5)
    for tone, grow, seed in ((1, 0.0, 5), (0.0, -0.24, 5)):
        r = np.random.default_rng(seed)
        edge, z = np.zeros_like(Z), -6.0
        while z < 20:
            w, long = r.uniform(0.3, 0.62), r.uniform(1.0, 3.6)
            t = np.clip(1 - np.abs(Z - z - w) / w, 0, 1)
            edge = np.maximum(edge, long * t ** 1.5)
            z += w * 1.45
        a.add(ink(G - (4.7 + grow * 1.6 + edge * (1 + grow * 0.4))), tone)


def flake(z0, g0, r, turn):
    m = near(z0, g0, r * 1.15)
    z, g = Z[m] - z0, G[m] - g0
    rad, th = np.hypot(z, g), (np.arctan2(g, z) + turn) % (math.pi / 3) - math.pi / 6
    x, y = rad * np.cos(th), np.abs(rad * np.sin(th))
    w = r * 0.075
    d = np.maximum(y - w, x - r)
    for at, long in ((0.42, 0.3), (0.7, 0.22)):              # little side branches at 60 degrees
        px, py = x - at * r, y
        t = np.clip((px * 0.5 + py * 0.866), 0, long * r)
        d = np.minimum(d, np.hypot(px - t * 0.5, py - t * 0.866) - w * 0.8)
    return m, np.minimum(d, rad - r * 0.14)


def blizzard(a):
    a.add(ink(halftone(Z, G, 0.46, lambda z, g: np.clip((g - 5.2) / 3.4 + 0.25 * np.sin(z * 0.8), 0, 1) * 0.62)), 1)
    spots, r = scatter(46, apart=1.35, seed=8)
    for z0, g0 in spots:
        m, d = flake(z0, g0, r.choice([0.42, 0.62, 0.95]), r.uniform(0, 1))
        c = np.zeros_like(Z); c[m] = np.clip(0.5 - d / PX[m], 0, 1)
        a.add(c, 0)


def circuit(a):
    r = np.random.default_rng(19)
    step, taken = 0.42, set()
    for tone, count in ((0, 34), (1, 15)):
        d = np.full_like(Z, 9.0)
        for _ in range(count):
            i, j = int(r.integers(-6, 40)), int(r.integers(0, 23))
            if (i, j) in taken:
                continue
            pts, way = [(i, j)], 0
            for _ in range(int(r.integers(3, 7))):
                n, turn = int(r.integers(1, 5)), int(r.choice([-1, 0, 1])) if way == 0 else 0
                way, k = turn, 0
                while k < n and (i + 1, j + way) not in taken:
                    i, j, k = i + 1, j + way, k + 1
                    taken.add((i, j))
                pts.append((i, j))
            if len(set(pts)) < 2:
                continue
            for p, q in zip(pts, pts[1:]):
                if p != q:
                    d = np.minimum(d, segment(p[0] * step, p[1] * step, q[0] * step, q[1] * step)[0] - 0.055)
            for p in (pts[0], pts[-1]):
                d = np.minimum(d, np.abs(np.hypot(Z - p[0] * step, G - p[1] * step) - 0.13) - 0.05)
        a.add(ink(d), tone)


def synthwave(a):
    a.add(np.ones_like(Z), np.where(SIDES, np.clip(D / 4.2, 0, 1) * 0.62, 0.08))
    for z0, g0, r in ((9.6, 3.5 + 3.55, 1.75), (2.6, 0, 1.9)):   # a striped sun on the doors and the bonnet
        dist = np.hypot(Z - z0, G - g0) - r
        across = (G - (g0 - r)) if g0 else (Z - (z0 - r))
        cut = np.maximum(np.abs((across / 0.42) % 1 - 0.5) * 0.42 - 0.03 - 0.032 * across, 0)
        a.add(ink(dist) * np.clip(cut / PX * 0.6, 0, 1), np.clip(1.0 - across / (2 * r) * 0.35, 0, 1))
    grid = np.minimum(np.abs(((Z - 7) / (0.5 + 0.35 * np.clip(D - 4.2, 0, 2)) + 0.5) % 1 - 0.5) * 0.6, np.abs(((D - 4.2) ** 0.7 if False else np.sqrt(np.clip(D - 4.15, 0, 9)) * 2.6) % 1 - 0.0) * 0.3)
    a.add(np.where(SIDES & (D > 4.15), ink(grid - 0.035), 0), 0.8)
    a.add(np.where(SIDES, ink(np.abs(D - 4.15) - 0.05), 0), 1)
    lines = np.abs((G / 0.7 + 0.5) % 1 - 0.5) * 0.7
    a.add(np.where(TOPS & (Z > 5), ink(lines - 0.035), 0), 0.72)


def tartan(a):
    a.add(np.ones_like(Z), 0)
    size = 2.1
    bands = ((0.12, 0.62, 0.45, 0.5), (0.7, 0.76, 1, 0.9), (0.86, 0.94, 0.45, 0.5))
    twill = 0.86 + 0.14 * (np.sin((Z + G) * 40) > 0)
    for axis in (Z, G):
        f = (axis / size) % 1
        for lo, hi, tone, strong in bands:
            a.add(ink(inside(f, lo, hi) * size) * strong * twill, tone)


def leaves(a):
    spots, r = scatter(52, apart=1.15, seed=33)
    for z0, g0 in spots:
        big, turn, tone = r.uniform(0.5, 0.92), r.uniform(0, 6.28), r.choice([0, 0.5, 1])
        m = near(z0, g0, big * 1.35)
        z, g = Z[m] - z0, G[m] - g0
        z, g = z * math.cos(turn) - g * math.sin(turn), z * math.sin(turn) + g * math.cos(turn)
        th, rad = np.arctan2(z, -g), np.hypot(z, g)          # 0 points along the middle lobe
        ath = np.abs(th)
        edge = np.interp(ath, [0, 0.16, 0.3, 0.42, 0.62, 0.8, 0.94, 1.08, 1.3, 1.5, 1.72, 1.95, 2.2, 2.5, 2.8, math.pi],
                         [1, 0.62, 0.66, 0.36, 0.62, 0.95, 0.58, 0.62, 0.36, 0.56, 0.74, 0.42, 0.46, 0.34, 0.24, 0.2])
        d = np.minimum((rad - edge * big) * 0.6, np.maximum(np.abs(z) - 0.035, np.abs(g - big * 0.42) - big * 0.36))
        c = np.zeros_like(Z); c[m] = np.clip(0.5 - d / PX[m], 0, 1)
        a.add(c, tone)


# animated wraps ---------------------------------------------------------------------------------------
# Tone 0 is the dark body; everything above it is drawn dim and lit up by the glow.
cycle = lambda v: 1 + (v % 1) * 254          # a place in a loop that repeats


def hexpulse(a):
    edge, cz, cg = hexes(0.98)
    luck = noise(cz * 3.1, cg * 3.7, 52, 1)
    on = luck > 0.34
    a.add(np.ones_like(Z), 0)
    a.add(ink(0.05 - edge) * on, 0.5)
    a.add(ink(np.abs(edge - 0.1) - 0.028) * on, 1)
    a.add(ink(0.23 - edge) * (luck > 0.62), 1)
    a.glow = np.where(on, cycle(cz / 14 + 0.1 * np.abs(cg - 4) / 4 + 0.16 * luck), 0)


def equaliser(a):
    size, step = 0.62, 0.3
    k = np.floor(Z / size)
    fz = np.abs(Z / size - k - 0.5) * size
    up = np.where(SIDES, TALL - 1.5 - D, HALF - G + 0.2)      # bars stand on the sill, and on the edge of the roof
    j = np.floor(up / step)
    fg = np.abs(up / step - j - 0.5) * step
    rows = np.where(SIDES, 14, 11)
    good = (j >= 0) & (j < rows) & ~END
    a.add(np.ones_like(Z), 0)
    a.add(ink(np.maximum(fz - size * 0.39, fg - step * 0.33)) * good, 0.5 + 0.5 * np.clip(j / rows, 0, 1))
    a.glow = np.where(good, (k % 16) * 16 + 1 + np.clip(j, 0, 14), 0)


def storm(a):
    a.add(np.ones_like(Z), 0)
    r = np.random.default_rng(77)
    best, when = np.full_like(Z, 9.0), np.zeros_like(Z)
    for bolt, (g0, z0, z1) in enumerate(((5.2, -1, 15), (1.2, -5, 11), (7.1, 1, 19), (2.5, 4, 19))):
        pts, z = [], z0
        while z < z1:
            pts.append((z, g0 + r.uniform(-0.75, 0.75))); z += r.uniform(0.45, 1.05)
        lines = [(*p, *q, 0.085, i / len(pts)) for i, (p, q) in enumerate(zip(pts, pts[1:]))]
        for i in range(1, len(pts) - 1, 2):                   # forks
            (z, g), way = pts[i], r.choice([-1, 1])
            for part in range(int(r.integers(2, 4))):
                q = (z + r.uniform(0.3, 0.7), g + way * r.uniform(0.25, 0.6))
                lines.append((z, g, *q, 0.05 - 0.012 * part, i / len(pts))); z, g = q
        for za, ga, zb, gb, w, along in lines:
            d = segment(za, ga, zb, gb)[0]
            m = d - w < best
            best = np.where(m, d - w, best)
            when = np.where(m, bolt * 64 + 1 + along * 62, when)
    a.add(np.clip(1 - best / 0.32, 0, 1) ** 2 * 0.8, 0.5)   # a haze round the bolt
    a.add(ink(best), 1)
    a.glow = np.where(best < 0.3, when, 0)


def datarain(a):
    size = 0.36
    i, j = np.floor(Z / size), np.floor(G / size)
    fz, fg = Z / size - i, G / size - j
    r = np.random.default_rng(9)
    font = (r.random((24, 5, 5)) < 0.52)                      # made-up letters
    which = r.integers(0, 24, (97, 97))[i.astype(int) % 97, j.astype(int) % 97]
    u, v = np.floor((fz - 0.12) / 0.76 * 5).astype(int), np.floor((fg - 0.12) / 0.76 * 5).astype(int)
    ok = (u >= 0) & (u < 5) & (v >= 0) & (v < 5)
    a.add(np.ones_like(Z), 0)
    a.add(np.where(ok, font[which, np.clip(u, 0, 4), np.clip(v, 0, 4)], 0) * 1.0, np.where(which < 5, 1, 0.55))
    start = r.random(97)[i.astype(int) % 97]
    down = np.where(END, D / 9.5, G / 9.5)
    a.glow = cycle(start + (np.floor(down * 9.5 / size) * size) / 9.5 * 0.9)


def magma(a):
    spots, _ = scatter(120, zs=(-6.5, 20.5), gs=(-0.5, 10), apart=0.95, seed=71)
    one, two = np.full_like(Z, 99.0), np.full_like(Z, 99.0)
    z, g = Z + 0.5 * (noise(Z * 1.1, G * 1.1, 72, 3) - 0.5), G + 0.5 * (noise(Z * 1.1, G * 1.1, 73, 3) - 0.5)
    for z0, g0 in spots:
        d = np.hypot(z - z0, g - g0)
        two = np.minimum(two, np.maximum(one, d)); one = np.minimum(one, d)
    gap = two - one
    n = noise(Z * 0.33, G * 0.5, 74, 3)
    wide = 0.1 + 0.3 * np.clip((n - 0.4) * 3, 0, 1)
    a.add(np.ones_like(Z), 0.05 * noise(Z * 2, G * 2, 75, 2))
    a.add(np.clip(1 - gap / (wide * 2.6), 0, 1) ** 1.5, 0.5)
    a.add(ink(gap - wide * 0.5), 1)
    a.glow = cycle(n * 1.6 + Z / 14)


def nebula(a):
    n = noise(Z * 0.26 + 1.6 * noise(Z * 0.4, G * 0.4, 81, 2), G * 0.45, 82, 4)
    m = noise(Z * 0.3 + 1.2 * noise(Z * 0.5, G * 0.5, 83, 2), G * 0.5, 84, 4)
    a.add(np.ones_like(Z), 0)
    a.add(np.clip((n - 0.4) * 4, 0, 1), 0.5)
    a.add(np.clip((m - 0.5) * 5, 0, 1), 0.85)
    stars, r = scatter(170, seed=85)
    late = n * 1.7 + m * 1.1
    for k, (z0, g0) in enumerate(stars):
        if k < 26:
            p, d = star(z0, g0, r.uniform(0.25, 0.5), 4, 0.1, 0)
        else:
            p = near(z0, g0, 0.2); d = np.hypot(Z[p] - z0, G[p] - g0) - r.uniform(0.03, 0.065)
        c = np.zeros_like(Z); c[p] = np.clip(0.5 - d / PX[p], 0, 1)
        a.add(c, 1)
    a.glow = cycle(late)


# shop wraps -------------------------------------------------------------------------------------------
def airmail(a):
    """The edge of an airmail envelope down the side and over the bonnet, with a postmark on the doors."""
    slant = Z - 0.55 * G
    for on, lo, hi in ((SIDES, 4.15, 5.05), (TOPS, 2.35, 3.0), (END, 2.35, 3.0)):
        across = np.where(SIDES, D, G)
        band = inside(across, lo, hi)
        a.add(np.where(on, ink(band - 0.1), 0), 0)
        for shift, tone in ((0.0, 0.5), (0.9, 1)):
            f = ((slant - shift) / 1.8) % 1 * 1.8
            a.add(np.where(on, ink(np.maximum(band, inside(f, 0.12, 0.72) * 0.88)), 0), tone)
    z0, g0 = 8.6, HALF + 2.35
    far = np.hypot(Z - z0, G - g0)
    a.add(np.where(SIDES, ink(np.minimum(np.abs(far - 1.18) - 0.055, np.abs(far - 0.8) - 0.04)), 0), 1)
    m, d = star(z0, g0, 0.52, 5, 0.42, math.pi / 2)
    c = np.zeros_like(Z); c[m] = np.clip(0.5 - d / PX[m], 0, 1)
    a.add(np.where(SIDES, c, 0), 0.5)
    waves = np.abs(((G - g0 + 0.13 * np.sin(Z * 4.2)) / 0.42 + 0.5) % 1 - 0.5) * 0.42
    room = np.maximum(inside(Z, z0 + 1.35, z0 + 4.1), np.abs(G - g0) - 0.95)
    a.add(np.where(SIDES, ink(np.maximum(waves - 0.045, room)), 0), 1)


def gilded(a):
    """Gold art deco fans on black. A shine runs from nose to tail."""
    size = 1.9
    a.add(np.ones_like(Z), 0)
    row = np.floor(G / (size * 0.5))
    best, tone = np.full_like(Z, 9.0), np.zeros_like(Z)
    done = np.zeros_like(Z, bool)
    for up in (1, 0):                                         # the lower fan lies over the one behind it
        r = row + up
        middle = (np.round(Z / size - 0.5 * (r % 2)) + 0.5 * (r % 2)) * size
        dz, dg = Z - middle, (r * size * 0.5) - G + size * 0.5
        far = np.hypot(dz, dg)
        in_fan = (far < size * 0.52) & ~done
        rings = np.minimum.reduce([np.abs(far - size * k) - w for k, w in ((0.49, 0.045), (0.4, 0.02), (0.31, 0.02))])
        th = np.arctan2(dz, np.maximum(dg, 1e-6))
        rays = np.maximum(np.abs((th / 0.35 + 0.5) % 1 - 0.5) * 0.35 * far - 0.018, far - size * 0.31)
        heart = far - size * 0.09
        d = np.minimum(np.minimum(rings, rays), heart)
        best = np.where(in_fan, d, best)
        tone = np.where(in_fan, np.where(np.abs(far - size * 0.49) < 0.06, 1, 0.62), tone)
        done |= in_fan
    a.add(ink(best), tone)
    a.glow = np.where(best < 0.06, cycle(Z / 14 + 0.12 * np.sin(G * 1.3)), 0)


WRAPS = dict(HexPulse=hexpulse, Equaliser=equaliser, Storm=storm, DataRain=datarain, Magma=magma, Nebula=nebula, Stripes=stripes, Rally=rally, Fade=fade, Checkers=checkers, Camo=camo, Pixels=pixels, Tiger=tiger, Flames=flames,
             Lightning=lightning, Splatter=splatter, Honeycomb=honeycomb, Galaxy=galaxy, Icicles=icicles, Blizzard=blizzard,
             Circuit=circuit, Synthwave=synthwave, Tartan=tartan, Leaves=leaves, Airmail=airmail, Gilded=gilded)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    opt = lambda k: args[args.index(k) + 1] if k in args else None
    names = opt("--only").split(",") if opt("--only") else list(WRAPS)
    os.makedirs("build/wraps", exist_ok=True)
    shown = []
    for name in names:
        art = Art()
        WRAPS[name](art)
        shrink = lambda v: v.reshape(H, SS, W, SS).mean((1, 3))
        a, ta = shrink(art.a), shrink(art.a * art.t)
        t = np.where(a > 1e-3, ta / np.maximum(a, 1e-3), 0)
        alpha, tone = np.round(np.clip(a, 0, 1) * 15).astype(np.uint8), np.round(np.clip(t, 0, 1) * 15).astype(np.uint8)
        tone[alpha == 0] = 0
        (alpha + tone * 16).tofile(f"build/wraps/{name}.raw")
        if art.glow is not None:
            np.broadcast_to(art.glow, Z.shape)[4::8, 4::8].astype(np.uint8).tofile(f"build/wraps/{name}.glow")
        shown.append((alpha / 15, tone / 15))
    if opt("--sheet"):
        cols = 3
        rows = -(-len(shown) // cols)
        out = np.ones((rows * 262, cols * 522, 4), np.float32)
        ramp = np.array([(0.1, 0.12, 0.3), (0.95, 0.3, 0.35), (1, 0.85, 0.3)])
        for i, (a, t) in enumerate(shown):
            a, t = a[::2, ::2], t[::2, ::2]
            c = np.stack([np.interp(t, [0, 0.5, 1], ramp[:, k]) for k in range(3)], 2)
            r, q = i // cols * 262, i % cols * 522
            out[r:r + 256, q:q + 512, :3] = c * a[..., None] + 0.8 * (1 - a[..., None])
        image = bpy.data.images.new("sheet", out.shape[1], out.shape[0], alpha=True)
        image.pixels.foreach_set(out[::-1].ravel())
        image.filepath_raw, image.file_format = os.path.abspath(opt("--sheet")), "PNG"
        image.save()
    print("drew", len(names))


main()
