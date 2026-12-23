"""An open dune buggy: a tube cage over a folded tub, with its engine out in the air at the back."""
import math
import numpy as np
from cabin import dash, parcel, seat, wheel
from shape import Car, Surface, block, cut, lettering, facing, vertex_normals

DARK, STEEL, RED, WHITE = "Interior#2b2e36", "Interior#aeb3bd", "Interior#d5322c", "Interior#f2f0ea"
INK, PAPER, LAMP_RED = "Detail#16181d", "Detail#f4f4ef", "Detail#c8201c"


def loft(stations):
    """Closed body from (z, y0, y1, half width at the bottom, half width at the top, bevel) sections."""
    V, F = [], []
    for z, y0, y1, w0, w1, b in stations:
        right = [(w0, y0), (w1, y1 - b), (w1 - b, y1)]
        V += [(x, y, z) for x, y in right] + [(-x, y, z) for x, y in right[::-1]]
    n = 6
    for i in range(len(stations) - 1):
        for j in range(n):
            a, b = i * n + j, i * n + (j + 1) % n
            F += [(a, b, b + n), (a, b + n, a + n)]
    last = (len(stations) - 1) * n
    F += [(0, k + 1, k) for k in range(1, n - 1)] + [(last, last + k, last + k + 1) for k in range(1, n - 1)]
    V, F = np.array(V, float), np.array(F)
    if (V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0:
        F = F[:, ::-1]
    return V, F


def guard(c, za, r, x0, x1, material="Paint"):
    """Folded mudguard over a wheel."""
    R = r + 0.42
    out = [(za + R * math.sin(math.radians(a)), r + R * math.cos(math.radians(a))) for a in (-88, -52, -22, 22, 52, 88)]
    inn = [(za + (z - za) * 0.93, r + (y - r) * 0.93) for z, y in out]
    ring = out + inn[::-1]
    n, V = len(ring), []
    for x in (x0, x1):
        V += [(x, y, z) for z, y in ring]
    F = []
    for k in range(n):
        a, b = k, (k + 1) % n
        F += [(a, b, b + n), (a, b + n, a + n)]
    m = len(out)
    for k in range(m - 1):
        q = (k, k + 1, n - 2 - k, n - 1 - k)
        F += [(q[0], q[2], q[1]), (q[0], q[3], q[2]), (q[0] + n, q[1] + n, q[2] + n), (q[0] + n, q[2] + n, q[3] + n)]
    V, F = np.array(V, float), np.array(F)
    if (V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0:
        F = F[:, ::-1]
    c.folded(material, V, F, True, 20)


def buggy(c, s):
    r, (zf, zr) = s["wheel"] / 2, s["axles"]
    # tub and nose
    V, F = loft([(-7.0, 1.75, 2.45, 1.1, 1.0, 0.12), (-5.9, 1.5, 2.95, 1.45, 1.35, 0.2), (-3.3, 1.35, 3.45, 1.75, 1.8, 0.25), (-2.5, 1.35, 3.5, 2.45, 2.6, 0.25), (2.6, 1.35, 3.2, 2.45, 2.6, 0.25), (3.0, 1.45, 3.0, 2.2, 2.3, 0.2)])
    CV, CF, CS = cut(V, F, np.zeros(len(F), int), [(*block((-2.2, 1.75, -2.4), (2.2, 9, 2.75)), 3), (*block((1.9, 2.35, -1.5), (4, 9, 1.2)), 3), (*block((-4, 2.35, -1.5), (-1.9, 9, 1.2)), 3)])
    c.folded("Paint", CV, CF[CS == 0])
    c.folded(DARK, CV, CF[CS == 3])
    tub = Surface(V, F)
    c.line("Trim", tub, "top", [(1.0, -3.5), (0.75, -6.3), (-0.75, -6.3), (-1.0, -3.5)], 0.06, 0.02, step=0.8)
    for k in range(4):
        c.line("Trim", tub, "top", [(-0.45, -5.4 + k * 0.3), (0.45, -5.4 + k * 0.3)], 0.1, 0.03)
    for za in (zf, zr):
        guard(c, za, r, s["track"] / 2 - s["tyre_w"] / 2 - 0.05, s["track"] / 2 + s["tyre_w"] / 2 + 0.08)
        for dz in (-0.55, 0.55):  # wishbones, then a sprung damper
            c.tube("Trim", [(1.2, 1.55, za + dz), (s["track"] / 2 - 0.4, r, za)], 0.08, 5, mirror=True)
        c.tube(RED, [(1.45, 2.95, za + 0.3), (s["track"] / 2 - 0.55, r + 0.1, za)], 0.17, 8, mirror=True)
        c.tube(STEEL, [(1.4, 3.05, za + 0.3), (s["track"] / 2 - 0.5, r, za)], 0.08, 6, mirror=True)
    c.box("Trim", (0, 1.4, 0.2), (4.6, 0.16, 10.4), 0.05)
    # cage
    t = lambda *p, q=0.12, m=True: c.tube("Trim", p, q, 7, mirror=m)
    A, B, C, D = (2.35, 3.35, -2.5), (1.95, 6.5, -1.1), (1.95, 6.55, 2.7), (2.2, 3.1, 2.9)
    t(A, B); t(B, C); t(C, D)
    for z, y in ((-1.1, 6.5), (2.7, 6.55)):
        t((-1.95, y, z), (1.95, y, z), m=False)
    t((-2.35, 3.4, -2.5), (2.35, 3.4, -2.5), m=False)
    t(C, (1.6, 3.2, 6.6)); t((1.6, 3.2, 6.6), (1.9, 1.6, 6.9)); t((1.6, 3.2, 6.6), (2.1, 2.7, 3.0), q=0.09)
    t((-1.6, 3.2, 6.6), (1.6, 3.2, 6.6), m=False)
    t((1.9, 6.5, 2.75), (-2.1, 3.3, 2.95), q=0.09, m=False); t((-1.9, 6.5, 2.75), (2.1, 3.3, 2.95), q=0.09, m=False)
    t((2.45, 2.2, -2.3), (3.0, 2.1, -1.6), (3.0, 2.1, 1.7), (2.45, 2.2, 2.5), q=0.11)
    for z, y in ((-7.35, 2.0), (7.2, 1.95)):
        k = -1 if z < 0 else 1
        t((-2.3, y, z - k * 0.4), (-1.8, y, z), (1.8, y, z), (2.3, y, z - k * 0.4), m=False)
        t((-1.4, y + 0.8, z - k * 0.25), (1.4, y + 0.8, z - k * 0.25), q=0.09, m=False)
        t((1.4, y - 0.1, z), (1.4, y + 0.8, z - k * 0.25), (1.2, y + 0.1, z - k * 1.6), q=0.09)
    c.box("Paint", (0, 6.72, 0.8), (3.7, 0.12, 3.9), 0.05, (-1, 0, 0))
    # tail tray, engine, air filter, pipes, radiator
    c.box("Paint", (0, 2.95, 6.35), (2.7, 0.14, 0.9), 0.04)
    c.box("Trim", (0, 1.9, 4.9), (2.4, 0.5, 3.4), 0.08)
    c.box(STEEL, (0, 2.6, 4.55), (1.5, 1.1, 1.9), 0.1)
    for x in (0.95,):
        c.box("Interior#7d838f", (x, 2.95, 4.55), (0.75, 0.6, 1.9), 0.08, (0, 0, 24), mirror=True)
        for k in range(3):
            c.tube("Chrome", [(1.2, 2.85, 3.95 + k * 0.55), (1.75, 2.5, 4.05 + k * 0.55), (1.8, 2.1, 5.3), (1.75, 2.15, 6.3)], 0.1, 6, mirror=True)
    c.box(RED, (0, 3.45, 4.5), (1.5, 0.22, 1.6), 0.06)
    c.lathe(WHITE, [(0.001, 3.55), (0.62, 3.55), (0.62, 3.55), (0.62, 3.95), (0.62, 3.95), (0.5, 4.02), (0.001, 4.02)], (0, 0, 4.5), "y", 18)
    c.tube("Chrome", [(1.75, 2.15, 6.2), (1.8, 2.5, 6.9), (1.85, 3.3, 7.35)], 0.2, 9, mirror=True)
    c.box("Trim", (0, 2.45, 6.95), (2.1, 1.0, 0.16), 0.05)
    for k in range(13):
        c.box("Detail#aeb3bd", (-0.9 + k * 0.15, 2.45, 7.04), (0.06, 0.86, 0.04), 0.01)
    # lights
    for x, y, z, q in ((1.75, 3.35, -5.0, 0.42),):
        c.tube("Trim", [(1.2, 2.7, z + 0.4), (x, y - 0.3, z + 0.1)], 0.07, 5, mirror=True)
        lamp(c, x, y, z, q)
    for x in (0.55, 1.35):
        lamp(c, x, 7.1, -0.75, 0.32)
    c.box("BrakeLight", (2.05, 2.75, 7.02), (0.5, 0.34, 0.14), 0.04, mirror=True)
    c.box("Trim", (2.05, 2.75, 6.96), (0.64, 0.48, 0.12), 0.04, mirror=True)
    c.box("Detail#ffa31a", (1.55, 2.2, -7.0), (0.42, 0.22, 0.2), 0.04, mirror=True)
    # fuel cans, number panels, whip aerial, mirrors
    c.box("Detail#d5322c", (-1.05, 3.6, 6.35), (0.55, 1.05, 0.42), 0.07)
    c.box("Trim", (-1.05, 3.6, 6.35), (0.58, 0.1, 0.45), 0.02)
    c.box("Trim", (-1.05, 4.18, 6.35), (0.2, 0.14, 0.2), 0.03)
    for side in (1, -1):
        c.box(PAPER, (side * 3.03, 2.3, 0.1), (0.08, 0.95, 1.5), 0.03)
        P, T = lettering("11")
        V = np.stack([np.full(len(P), side * 3.08), 2.3 + P[:, 1] * 0.62, 0.1 - side * P[:, 0] * 0.62], 1)
        c.folded(INK, V, facing(V, T, np.tile((side, 0, 0), (len(V), 1))))
    c.tube("Trim", [(1.7, 3.2, 6.5), (1.72, 6.0, 6.75), (1.72, 8.6, 7.3)], 0.025, 4)
    c.box("Detail#ffa31a", (1.72, 8.45, 7.45), (0.03, 0.5, 0.7), 0.01)
    c.tube("Trim", [(2.2, 4.6, -1.95), (2.9, 4.7, -1.9)], 0.05, 5, mirror=True)
    c.lathe("Trim", [(0.001, -2.0), (0.3, -1.95), (0.32, -1.8), (0.32, -1.8)], (2.95, 4.75, 0), "z", 12, mirror=True)
    c.lathe("Chrome", [(0.29, -1.79), (0.001, -1.79)], (2.95, 4.75, 0), "z", 12, mirror=True)
    # inside
    seat(c, 1.1, 1.8, 0.8, 14, s["seat_look"], 1.45, 2.0, mirror=True)
    dash(c, dict(seat_look=s["seat_look"]), 2.1, 2.5, 3.45, -2.6, -1.75, -1.1)
    wheel(c, -1.1, 3.35, -1.15)
    parcel(c, 0.0, 6.8, 1.5, 1.5, 0.8, 1.3, 8)


def lamp(c, x, y, z, r):
    c.lathe("Trim", [(0.001, z + r * 0.9), (r * 0.7, z + r * 0.75), (r * 1.08, z), (r * 1.08, z)], (x, y, 0), "z", 14, mirror=True)
    c.lathe("Chrome", [(r * 1.08, z), (r * 1.08, z - 0.05), (r * 1.08, z - 0.05), (r * 0.86, z - 0.05)], (x, y, 0), "z", 14, mirror=True)
    c.lathe("Headlight", [(r * 0.86, z - 0.04), (r * 0.5, z - 0.1), (0.001, z - 0.12)], (x, y, 0), "z", 14, mirror=True)
