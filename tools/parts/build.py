"""blender -b --factory-startup -P tools/parts/build.py -- [--sheet out.png]

Models for the garage, as smooth meshes grouped by colour:
  tuning parts   engine, gearbox, tyres, brakes, suspension and nitro, each as stock and stages 1 to 3
  body kits      spoilers, front splitters, side skirts and roof toppers that bolt on to any car
Writes build/parts/*.bin + parts.json; then run  lune run tools/parts/bake
"""
import json, math, os, struct, sys
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(HERE + "/../..")
sys.path.insert(0, ROOT + "/tools/cars")
import bpy
import numpy as np
from mathutils import Vector
from shape import Car
import build as cars
import specs

TAU = 2 * math.pi
circle = lambda n, r: [(r * math.cos(TAU * k / n), r * math.sin(TAU * k / n)) for k in range(n)]


def disc(c, look, at, r, h, axis="y", seg=24, edge=0.06):
    """Solid disc or cylinder with softened edges, centred on `at`."""
    c.lathe(look, [(0.001, h / 2), (r - edge, h / 2), (r - edge, h / 2), (r, h / 2 - edge), (r, h / 2 - edge), (r, edge - h / 2), (r, edge - h / 2), (r - edge, -h / 2), (r - edge, -h / 2), (0.001, -h / 2)][::-1], at, axis, seg)


def arc(p, q, bulge, n=10):
    """Curved path from p to q, pushed out by `bulge` in the middle."""
    p, q, b = (np.array(v, float) for v in (p, q, bulge))
    return [p + (q - p) * t + b * math.sin(math.pi * t) for t in np.linspace(0, 1, n)]


def spring(c, look, x, z, y0, y1, r, wire, turns):
    n = int(turns * 14)
    c.tube(look, [(x + r * math.cos(TAU * turns * k / n), y0 + (y1 - y0) * k / n, z + r * math.sin(TAU * turns * k / n)) for k in range(n + 1)], wire, 7)


# ------------------------------------------------------------------ tuning parts (about 4 studs across, standing on y = 0)
def pulley(c, x, y, z, r, look="Metal"):
    disc(c, look, (x, y, z), r, 0.22, "z", 22, 0.04); disc(c, "Dark", (x, y, z - 0.09), r * 0.55, 0.16, "z", 16, 0.03)


def turbo(c, x, y, z, s=1.0, side=1):
    """Snail housing with an open mouth to the front."""
    for k in range(18):
        a, b = TAU * k / 22, TAU * (k + 1.4) / 22
        r = (0.2 + 0.011 * k) * s
        c.tube("Metal", [(x + side * 0.42 * s * math.cos(t), y + 0.42 * s * math.sin(t), z) for t in np.linspace(a, b, 3)], r, 9)
    c.lathe("Metal", [(0.2 * s, -0.5 * s), (0.36 * s, -0.52 * s), (0.36 * s, -0.42 * s), (0.27 * s, -0.1 * s)], (x, y, z), "z", 20)
    disc(c, "Dark", (x, y, z - 0.3 * s), 0.27 * s, 0.1, "z", 18, 0.02); disc(c, "Accent", (x, y, z + 0.36 * s), 0.34 * s, 0.4 * s, "z", 18, 0.05)


def engine(stage):
    c = Car()
    vee = stage >= 2
    long = 3.4 if vee else 3.0
    c.box("Dark", (0, 0.35, 0.1), (1.5, 0.6, long * 0.82), 0.14)                         # sump
    c.box("Metal", (0, 1.15, 0), (2.0 if not vee else 1.7, 1.2, long), 0.12)              # block
    for k in range(5):
        c.box("Metal", (1.02 if not vee else 0.88, 1.1, -long * 0.4 + k * long * 0.2), (0.1, 1.0, 0.14), 0.04, mirror=True)
    disc(c, "Dark", (0, 1.1, long / 2 + 0.16), 0.95, 0.3, "z", 26, 0.08)                   # flywheel end
    f = -long / 2 - 0.16
    pulley(c, 0, 0.85, f, 0.46); pulley(c, 0.72, 1.55, f, 0.3); pulley(c, -0.68, 1.62, f, 0.34)
    belt = [(0.0, 0.36), (0.45, 0.62), (1.02, 1.5), (0.8, 1.86), (-0.7, 1.98), (-1.03, 1.62), (-0.46, 0.7), (0.0, 0.36)]
    c.tube("Rubber", [(x, y, f - 0.02) for x, y in belt], 0.05, 6)
    disc(c, "Accent" if stage else "Metal", (0.95, 1.2, f + 0.5), 0.36, 0.7, "z", 18, 0.07)  # alternator
    if not vee:
        c.box("Metal", (0, 1.95, 0), (1.5, 0.5, long * 0.96), 0.1)
        c.box("Accent" if stage else "Dark", (0, 2.36, 0), (1.15, 0.42, long * 0.94), 0.16)      # cam cover
        for k in range(4):
            z = -1.08 + k * 0.72
            disc(c, "Dark" if stage else "Metal", (0, 2.62, z), 0.15, 0.2, "y", 12, 0.04)
            c.tube("Rubber", arc((0, 2.7, z), (0.62, 2.3, z + 0.12), (0.12, 0.28, 0)), 0.045, 6)
            c.tube("Metal", arc((-0.7, 1.9, z), (-1.15, 0.95, 0.2 + z * 0.35), (-0.42, 0.12, 0)), 0.15 if stage else 0.12, 9)   # headers
            c.tube("Metal", arc((0.7, 2.0, z), (1.45, 2.05, z * 0.8), (0.1, 0.16, 0)), 0.14, 9)
        c.tube("Metal", [(-1.15, 0.95, 0.5), (-1.2, 0.6, 1.1), (-1.2, 0.5, 1.9)], 0.2, 10)
        c.tube("Accent" if stage else "Dark", [(1.5, 2.05, z) for z in np.linspace(-1.1, 1.1, 6)], 0.3, 12)
        if stage:                                                                        # open cone filter
            c.tube("Metal", arc((1.5, 2.05, -1.1), (1.35, 2.3, -1.95), (0.1, 0.1, 0)), 0.22, 12)
            c.lathe("Accent", [(0.24, 0), (0.46, -0.05), (0.46, -0.05), (0.33, -0.75), (0.33, -0.75), (0.001, -0.78)], (1.35, 2.3, -1.95), "z", 20)
            for k in range(12):
                a = TAU * k / 12
                c.tube("Dark", [(1.35 + 0.45 * math.cos(a), 2.3 + 0.45 * math.sin(a), -2.02), (1.35 + 0.34 * math.cos(a), 2.3 + 0.34 * math.sin(a), -2.68)], 0.025, 4)
        else:
            c.box("Dark", (1.5, 2.45, -0.2), (0.8, 0.5, 1.5), 0.16)
        return c
    # V8: two banks leaning out, headers on the outside
    n = 4
    for s in (-1, 1):
        c.box("Metal", (s * 0.95, 1.95, 0), (0.95, 0.95, long * 0.94), 0.1, rot=(0, 0, -s * 42))
        c.box("Accent", (s * 1.32, 2.36, 0), (0.86, 0.38, long * 0.9), 0.14, rot=(0, 0, -s * 42))
        for k in range(n):
            z = -1.23 + k * 0.82
            disc(c, "Gold" if stage == 3 else "Metal", (s * 1.42, 2.6, z), 0.1, 0.14, "y", 10, 0.03)
            c.tube("Gold" if stage == 3 else "Metal", arc((s * 1.35, 1.65, z), (s * 1.5, 0.72, 0.5 + z * 0.35), (s * 0.42, -0.02, 0)), 0.15, 9)
            c.tube("Rubber", arc((s * 1.5, 2.66, z), (s * 0.4, 2.55, z * 0.5), (0, 0.32, 0)), 0.04, 5)
        c.tube("Gold" if stage == 3 else "Metal", [(s * 1.5, 0.72, 0), (s * 1.5, 0.6, 1.2), (s * 1.42, 0.5, 2.1)], 0.22, 10)
    if stage == 2:                                                                       # plenum with runners and one big turbo
        c.tube("Metal", [(0, 3.05, z) for z in np.linspace(-1.35, 1.35, 7)], 0.4, 14)
        for k in range(n):
            for s in (-1, 1):
                z = -1.05 + k * 0.7
                c.tube("Metal", arc((s * 0.3, 3.0, z), (s * 0.55, 2.2, z), (s * 0.28, 0.05, 0)), 0.13, 8)
        c.tube("Metal", arc((0, 3.05, -1.35), (0.9, 2.5, -2.3), (0, 0.3, -0.35)), 0.24, 12); turbo(c, 1.25, 2.05, -2.25, 0.95)
    else:                                                                                # blower, scoop and eight gold trumpets
        c.box("Dark", (0, 2.62, 0.05), (1.2, 0.5, 2.7), 0.1); c.box("Metal", (0, 3.12, 0.05), (1.3, 0.72, 2.5), 0.24)
        for k in range(9):
            c.box("Metal", (0, 3.14, -1.02 + k * 0.27), (1.42, 0.72, 0.08), 0.03)
        disc(c, "Accent", (0, 3.12, -1.42), 0.5, 0.36, "z", 24, 0.06); c.tube("Rubber", [(x, y, -1.45) for x, y in ((-0.5, 3.1), (-0.42, 0.9), (0.42, 0.9), (0.5, 3.1))], 0.09, 6)
        for k in range(4):
            for s in (-1, 1):
                c.lathe("Gold", [(0.13, 0), (0.13, 0.32), (0.18, 0.5), (0.27, 0.62), (0.25, 0.63), (0.12, 0.42), (0.11, 0.05)], (s * 0.32, 3.45, -0.82 + k * 0.58), "y", 16)
        for s in (-1, 1):
            turbo(c, s * 1.55, 1.5, -2.2, 0.85, s); c.tube("Gold", arc((s * 1.35, 1.9, -2.2), (s * 0.5, 3.1, -1.15), (s * 0.35, 0.35, 0)), 0.17, 10)
    return c


def gear(c, look, at, r, w, teeth):
    disc(c, look, at, r * 0.88, w, "z", 28, 0.03); disc(c, "Dark", (at[0], at[1], at[2]), r * 0.3, w * 1.3, "z", 16, 0.03)
    for k in range(teeth):
        a = TAU * k / teeth
        c.box(look, (at[0] + r * 0.92 * math.cos(a), at[1] + r * 0.92 * math.sin(a), at[2]), (r * 0.2, r * 0.17, w * 0.94), 0.02, rot=(0, 0, math.degrees(a)))


def gearbox(stage):
    c = Car()
    case = "Metal" if stage != 3 else "Dark"
    c.lathe(case, [(1.35, -1.9), (1.45, -1.85), (1.45, -1.6), (1.45, -1.6), (0.95, -0.7), (0.95, -0.7), (0.9, -0.6)][::-1], (0, 1.45, 0), "z", 30)     # bell housing
    disc(c, "Dark", (0, 1.45, -1.86), 1.25, 0.1, "z", 28, 0.03)
    for x, y in circle(8, 1.33):
        disc(c, "Accent" if stage else "Metal", (x, 1.45 + y, -1.93), 0.09, 0.1, "z", 8, 0.02)
    if stage < 3:
        c.box(case, (0, 1.45, 0.4), (1.7, 1.6, 2.1), 0.3)
        for k in range(4 if stage < 2 else 7):
            c.box(case, (0, 1.45, -0.4 + k * (0.52 if stage < 2 else 0.27)), (1.86, 1.76, 0.1), 0.05)
    else:                                                                                # cut away: you can see the gold gears
        c.box(case, (0, 0.78, 0.4), (1.9, 0.6, 2.3), 0.2); c.box(case, (0, 1.45, 1.5), (1.8, 1.7, 0.25), 0.1); c.box(case, (0, 1.45, -0.62), (1.8, 1.7, 0.2), 0.08)
        for k, r in enumerate((0.62, 0.52, 0.72, 0.45, 0.58)):
            gear(c, "Gold" if k % 2 == 0 else "Metal", (-0.42, 1.55, -0.3 + k * 0.38), r * 0.82, 0.24, 14); gear(c, "Metal" if k % 2 == 0 else "Gold", (0.5, 1.45, -0.3 + k * 0.38), (1.12 - r) * 0.95, 0.24, 12)
        for x, y in ((-0.42, 1.55), (0.5, 1.45)):
            c.tube("Metal", [(x, y, -0.6), (x, y, 0.4), (x, y, 1.5)], 0.13, 12)
    c.lathe(case, [(0.62, 1.4), (0.55, 1.8), (0.34, 2.3), (0.34, 2.3), (0.3, 2.35)][::-1], (0, 1.45, 0), "z", 22); c.tube("Metal", [(0, 1.45, 2.2), (0, 1.45, 2.6), (0, 1.45, 2.9)], 0.18, 14)
    top = 2.2 if stage < 3 else 2.35
    c.box("Dark", (0, top + 0.08, 0.75), (0.8, 0.2, 0.9), 0.08); c.lathe("Rubber", [(0.34, 0), (0.24, 0.18), (0.27, 0.26), (0.17, 0.42), (0.1, 0.5)][::-1], (0, top + 0.15, 0.75), "y", 18)
    tall = (1.35, 1.0, 0.85, 1.25)[stage]
    c.tube("Metal", [(0, top + 0.5, 0.75), (0, top + 0.5 + tall * 0.5, 0.8), (0, top + 0.5 + tall, 0.72)], 0.08, 10)
    y = top + 0.6 + tall
    if stage < 3:
        c.lathe("Accent" if stage else "Dark", [(0.001, -0.24), (0.17, -0.17), (0.25, 0), (0.17, 0.18), (0.001, 0.25)], (0, y, 0.72), "y", 18)
    else:
        c.box("Accent", (0, y + 0.1, 0.72), (0.34, 0.75, 0.42), 0.14)
    c.box("Dark", (0, 0.32, 0.6), (1.2, 0.5, 0.5), 0.1)
    return c


def tyre(c, at, r, w, stripe, slick, look="Metal", spokes=5):
    x, y, z = at
    i = r * (0.62 if not slick else 0.68)
    c.lathe("Rubber", [(i, -w * 0.46), (r * 0.94, -w * 0.5), (r * 0.99, -w * 0.38), (r, -w * 0.25), (r, w * 0.25), (r * 0.99, w * 0.38), (r * 0.94, w * 0.5), (i, w * 0.46)][::-1], at, "x", 36)
    if not slick:
        for k in range(26):
            a = TAU * k / 26
            for s in (-1, 1):
                c.box("Rubber", (x + s * w * 0.25, y + r * math.cos(a + s * 0.06), z + r * math.sin(a + s * 0.06)), (w * 0.38, 0.05, r * 0.13), 0.015, rot=(math.degrees(a), 0, 0))
    if stripe:
        for s in (-1, 1):
            c.lathe("Accent", [(r * 0.80, s * w * 0.492), (r * 0.80, s * w * 0.505), (r * 0.88, s * w * 0.512), (r * 0.88, s * w * 0.49)][::s], at, "x", 36)
    c.lathe(look, [(i * 0.94, -w * 0.4), (i, -w * 0.42), (i * 1.02, w * 0.42), (i * 0.95, w * 0.44), (i * 0.9, w * 0.2)][::-1], at, "x", 32)
    for k in range(spokes):
        a = TAU * k / spokes
        c.box(look, (x + w * 0.24, y + i * 0.5 * math.cos(a), z + i * 0.5 * math.sin(a)), (0.16, i * 0.98, i * (0.26 if spokes < 7 else 0.13)), 0.05, rot=(math.degrees(a), 0, 0))
    disc(c, "Dark", (x + w * 0.27, y, z), i * 0.2, 0.2, "x", 16, 0.04)
    disc(c, "Dark", (x - w * 0.1, y, z), i * 0.93, 0.08, "x", 28, 0.02)


def tyres(stage):
    c = Car()
    if stage == 0:
        tyre(c, (0, 1.6, 0), 1.6, 0.95, False, False, "Metal", 5)
    elif stage == 1:
        tyre(c, (0, 1.7, 0), 1.7, 1.25, True, False, "Metal", 7)
    elif stage == 2:
        tyre(c, (0, 1.75, 0), 1.75, 1.6, True, True, "Dark", 7)
    else:
        tyre(c, (0.5, 1.85, 0), 1.85, 1.95, True, True, "Gold", 10); tyre(c, (-1.6, 1.85, 0.35), 1.85, 1.6, True, True, "Gold", 10)
    return c


def brakes(stage):
    c = Car()
    r, y = (1.35, 1.5, 1.7, 1.9)[stage], 2.0
    face = "Metal" if stage < 3 else "Carbon"
    for x in (-0.13, 0.13):
        c.lathe(face, [(r * 0.55, x - 0.05), (r, x - 0.05), (r, x - 0.05), (r, x + 0.05), (r, x + 0.05), (r * 0.55, x + 0.05)][::-1], (0, y, 0), "x", 44)
    for k in range(30):                                                                  # cooling vanes between the two faces
        a = TAU * k / 30
        c.box("Dark", (0, y + r * 0.78 * math.cos(a), r * 0.78 * math.sin(a)), (0.17, r * 0.4, 0.05), 0.01, rot=(math.degrees(a), 0, 0))
    disc(c, "Dark" if stage < 3 else "Gold", (0.16, y, 0), r * 0.58, 0.34, "x", 32, 0.08); disc(c, "Metal", (0.4, y, 0), r * 0.24, 0.3, "x", 20, 0.05)
    for a, b in circle(5, r * 0.4):
        c.tube("Metal", [(0.3, y + a, b), (0.5, y + a, b), (0.72, y + a, b)], 0.07, 8)
    if stage:
        for ring, m in ((0.68, 12), (0.8, 12), (0.92, 12)):
            for k in range(m):
                a = TAU * (k + ring * 3) / m
                if stage == 1 or ring != 0.8:
                    disc(c, "Dark", (0.185, y + r * ring * math.cos(a), r * ring * math.sin(a)), 0.045, 0.02, "x", 8, 0.004)
        if stage >= 2:
            for k in range(8):
                a = TAU * k / 8
                c.box("Dark", (0.183, y + r * 0.8 * math.cos(a), r * 0.8 * math.sin(a)), (0.02, r * 0.34, 0.05), 0.005, rot=(math.degrees(a) + 24, 0, 0))
    size = (0.55, 0.75, 1.0, 1.25)[stage]                                                # caliper wraps over the rear edge
    for k in range(-4, 5):
        a = math.radians(90 + k * 9 * size)
        c.box("Accent" if stage else "Metal", (0, y + r * 0.86 * math.cos(a), r * 0.86 * math.sin(a)), (0.86, r * 0.17 * size + 0.12, r * 0.46), 0.12, rot=(math.degrees(a), 0, 0))
    for k in range((1, 2, 3, 3)[stage]):
        a = math.radians(90 + (k - ((1, 2, 3, 3)[stage] - 1) / 2) * 24 * size)
        disc(c, "Metal", (0.46, y + r * 0.84 * math.cos(a), r * 0.84 * math.sin(a)), 0.15, 0.08, "x", 14, 0.03)
    c.tube("Accent" if stage else "Rubber", arc((0, y + 0.2, r * 1.05), (-0.7, 0.5, r * 0.9), (-0.1, -0.1, 0.5)), 0.06, 8)
    c.box("Dark", (0, 0.1, 0), (1.4, 0.2, 1.6), 0.08); c.box("Dark", (-0.35, y / 2, 0), (0.3, y, 0.42), 0.1)
    return c


def suspension(stage):
    c = Car()
    def shock(x, z, tall, r, wire, look, turns):
        disc(c, "Metal", (x, 0.28, z), 0.3, 0.42, "z", 18, 0.06); disc(c, "Rubber", (x, 0.28, z), 0.16, 0.5, "z", 14, 0.04)
        c.lathe("Metal" if stage < 3 else "Gold", [(0.001, 0.5), (r * 0.58, 0.5), (r * 0.58, 0.55), (r * 0.58, tall * 0.55), (r * 0.52, tall * 0.57), (0.001, tall * 0.57)][::-1], (x, 0, z), "y", 20)
        c.tube("Metal", [(x, tall * 0.5, z), (x, tall * 0.8, z), (x, tall - 0.2, z)], r * 0.2, 12)
        disc(c, "Dark" if stage < 2 else "Accent", (x, 0.86, z), r * 1.18, 0.16, "y", 24, 0.05); disc(c, "Dark" if stage < 2 else "Accent", (x, tall - 0.4, z), r * 1.18, 0.16, "y", 24, 0.05)
        spring(c, look, x, z, 0.98, tall - 0.52, r, wire, turns)
        disc(c, "Dark", (x, tall - 0.14, z), r * 1.0, 0.34, "y", 22, 0.08)
        for a, b in circle(3, r * 0.68):
            c.tube("Metal", [(x + a, tall, z + b), (x + a, tall + 0.14, z + b), (x + a, tall + 0.3, z + b)], 0.05, 8)
        if stage >= 2:                                                                   # height collar and gas reservoir
            for k in range(6):
                disc(c, "Metal", (x, 1.02 + k * 0.05, z), r * 0.64, 0.03, "y", 20, 0.008)
            disc(c, "Accent", (x + r * 1.5, 1.9, z), 0.24, 1.3, "y", 20, 0.07); c.tube("Metal", arc((x + r * 1.5, 1.2, z), (x + r * 0.5, 0.6, z), (0.1, -0.2, 0)), 0.06, 8)
    if stage == 0:
        shock(0, 0, 3.7, 0.55, 0.09, "Metal", 6)
    elif stage == 1:
        shock(0, 0, 3.6, 0.62, 0.12, "Accent", 7)
    elif stage == 2:
        shock(-0.2, 0, 3.6, 0.66, 0.13, "Accent", 7.5)
    else:
        for x in (-1.25, 0.75):
            shock(x, 0, 3.7, 0.66, 0.14, "Accent", 8)
        c.box("Dark", (-0.25, 4.05, 0), (3.2, 0.2, 0.9), 0.08); c.tube("Gold", [(-1.25, 4.2, -0.3), (-0.25, 4.35, -0.3), (0.75, 4.2, -0.3)], 0.09, 10)
    return c


def nitro(stage):
    c = Car()
    def bottle(x, tall, r, look):
        c.lathe(look, [(0.001, 0.0), (r * 0.8, 0.02), (r, 0.18), (r, 0.2), (r, tall * 0.76), (r * 0.94, tall * 0.84), (r * 0.6, tall * 0.94), (r * 0.3, tall), (0.001, tall)][::-1], (x, 0.25, 0), "y", 30)
        c.lathe("Metal", [(r * 1.015, tall * 0.42), (r * 1.03, tall * 0.42), (r * 1.03, tall * 0.62), (r * 1.015, tall * 0.62)][::-1], (x, 0.25, 0), "y", 30)
        y = 0.25 + tall
        disc(c, "Metal", (x, y + 0.12, 0), r * 0.32, 0.3, "y", 16, 0.04); c.box("Metal", (x, y + 0.38, 0), (0.42, 0.26, 0.3), 0.06); disc(c, "Red", (x, y + 0.62, 0), 0.24, 0.12, "y", 16, 0.04)
        disc(c, "White", (x, y + 0.38, -0.24), 0.2, 0.12, "z", 18, 0.03); disc(c, "Metal", (x, y + 0.38, -0.2), 0.23, 0.12, "z", 18, 0.03)
        for h in (0.24, 0.68):
            c.lathe("Dark", [(r * 1.02, tall * h - 0.09), (r * 1.09, tall * h - 0.09), (r * 1.09, tall * h + 0.09), (r * 1.02, tall * h + 0.09)][::-1], (x, 0.25, 0), "y", 28)
        c.box("Dark", (x, 0.25 + tall * 0.46, r + 0.14), (r * 1.1, tall * 0.66, 0.16), 0.05)
        return y
    if stage == 0:
        bottle(0, 2.0, 0.5, "Metal")
    elif stage == 1:
        bottle(0, 2.7, 0.66, "Accent")
    else:
        xs = (-0.85, 0.85) if stage == 2 else (-1.6, 0, 1.6)
        ys = [bottle(x, 2.8 if stage == 2 or x else 3.2, 0.7, "Accent") for x in xs]
        for a, b, ya, yb in zip(xs, xs[1:], ys, ys[1:]):
            c.tube("Gold" if stage == 3 else "Metal", arc((a + 0.2, ya + 0.38, 0), (b - 0.2, yb + 0.38, 0), (0, 0.45, 0)), 0.07, 9)
    w = (1.3, 1.7, 3.4, 5.0)[stage]
    c.box("Dark", (0, 0.13, 0), (w, 0.26, 1.7), 0.09)
    return c


PARTS = dict(Engine=engine, Gearbox=gearbox, Tyres=tyres, Brakes=brakes, Suspension=suspension, Nitro=nitro)


# ------------------------------------------------------------------ body kits
# Spoilers, splitters: x runs from -0.5 to 0.5 (scaled to the car's width), y and z are studs from the panel they sit on.
# Skirts: z runs from -0.5 to 0.5 (scaled to the gap between the wheels). Toppers: plain studs, standing on the roof.
def blade(c, look, y, z, chord, thick, span=1.0, tilt=-8, sweep=0.0, n=13):
    """Aerofoil across the car with a little curve in it."""
    prof = [(0.5, 0.0), (0.42, 0.34), (0.1, 0.62), (-0.3, 0.42), (-0.5, 0.05), (-0.3, -0.12), (0.1, -0.22)]
    t = math.radians(tilt)
    V, N, F, m = [], [], [], len(prof)
    for i in range(n):
        x = (i / (n - 1) - 0.5) * span
        lift, back = 0.10 * (1 - (2 * x / span) ** 2), sweep * (2 * x / span) ** 2
        for k, (pz, py) in enumerate(prof):
            a, b = prof[k - 1], prof[(k + 1) % m]
            nz, ny = -(b[1] - a[1]) * thick, (b[0] - a[0]) * chord
            q = np.array([pz * chord, py * thick])
            V.append((x, y + lift + q[1] * math.cos(t) - q[0] * math.sin(t), z + back + q[0] * math.cos(t) + q[1] * math.sin(t)))
            l = -math.hypot(nz, ny)
            N.append((0, (ny * math.cos(t) - nz * math.sin(t)) / l, (nz * math.cos(t) + ny * math.sin(t)) / l))
    for i in range(n - 1):
        for k in range(m):
            a, b = i * m + k, i * m + (k + 1) % m
            F += [(a, b, b + m), (a, b + m, a + m)]
    N = np.array(N)
    if (np.array(V)[2] - np.array(V)[5]) @ N[2] < 0:
        N = -N
    c.add(look, V, N, F)
    for x in (-span / 2, span / 2):                                                      # close the ends
        ring = [i for i, v in enumerate(V) if abs(v[0] - x) < 1e-6]
        c.add(look, [V[i] for i in ring], [(np.sign(x), 0, 0)] * m, [(0, k, k + 1) for k in range(1, m - 1)])


def spoiler(kind):
    c = Car()
    if kind == "Lip":
        blade(c, "Paint", 0.12, -0.1, 0.9, 0.34, 0.82, -14, -0.25)
    elif kind == "Ducktail":
        for k in range(5):
            blade(c, "Paint", 0.05 + k * 0.13, -0.42 + k * 0.17, 0.75, 0.34, 0.86 - k * 0.012, -18 - k * 5, -0.22)
        blade(c, "Trim", 0.78, 0.36, 0.3, 0.16, 0.82, -30, -0.2)
    elif kind == "Street":
        blade(c, "Paint", 1.0, 0.0, 1.15, 0.34, 0.86, -8, -0.15)
        c.box("Paint", (0.36, 0.5, -0.05), (0.022, 1.05, 0.75), 0.01, rot=(-14, 0, 0), mirror=True)
        c.box("BrakeLight", (0, 1.06, 0.58), (0.3, 0.09, 0.08), 0.02)
    elif kind == "GT":
        blade(c, "Trim", 1.75, 0.15, 1.35, 0.3, 1.0, -9)
        c.box("Paint", (0.5, 1.62, 0.15), (0.016, 0.95, 1.6), 0.006, mirror=True); c.box("Trim", (0.28, 0.85, -0.05), (0.018, 1.85, 0.6), 0.006, rot=(-10, 0, 0), mirror=True)
    else:                                                                                # Swan: hung from above, two blades
        blade(c, "Trim", 2.0, 0.3, 1.45, 0.3, 1.06, -8); blade(c, "Paint", 2.36, 0.98, 0.65, 0.2, 1.06, -26)
        c.box("Paint", (0.53, 2.0, 0.45), (0.016, 1.3, 2.0), 0.006, mirror=True)
        for s in (-1, 1):
            c.tube("Trim", [(s * 0.22, 0, -0.9), (s * 0.22, 1.2, -0.75), (s * 0.22, 2.1, -0.5), (s * 0.22, 2.5, -0.05), (s * 0.22, 2.3, 0.3)], 0.022, 8)
    return c


def splitter(kind):
    """Sits under the nose: z = 0 is the very front, +z goes back under the car."""
    c = Car()
    if kind == "Street":
        blade(c, "Trim", 0.0, 0.55, 1.5, 0.2, 0.9, 0, 0.5)
    elif kind == "Race":
        blade(c, "Trim", -0.02, 0.4, 2.0, 0.18, 0.98, 0, 0.6); blade(c, "Paint", 0.13, 0.75, 1.3, 0.16, 0.95, 0, 0.6)
        c.box("Trim", (0.47, 0.3, 0.95), (0.014, 0.6, 1.2), 0.005, mirror=True)
    else:
        blade(c, "Trim", -0.02, 0.25, 2.3, 0.2, 1.02, 0, 0.6)
        for k in range(2):
            c.box("Trim", (0.475, 0.75 + k * 0.62, 1.15 + k * 0.1), (0.09, 0.07, 0.95), 0.02, rot=(16, 0, 0), mirror=True)
        for x in (0.14, 0.3):
            c.tube("Accent", [(x, 0.05, -0.55), (x, 0.4, -0.1), (x, 0.85, 0.35)], 0.012, 6); c.tube("Accent", [(-x, 0.05, -0.55), (-x, 0.4, -0.1), (-x, 0.85, 0.35)], 0.012, 6)
    return c


def skirts(kind):
    """x is studs out from the sill (mirrored by the game), z is scaled."""
    c = Car()
    if kind == "Street":
        c.box("Trim", (0.05, 0.1, 0), (0.5, 0.26, 1.0), 0.02)
    elif kind == "Race":
        c.box("Trim", (0.16, 0.02, 0), (0.8, 0.12, 1.02), 0.02); c.box("Paint", (0.02, 0.24, 0), (0.4, 0.36, 0.98), 0.02)
        c.box("Trim", (0.42, 0.3, 0.46), (0.08, 0.66, 0.1), 0.02)
    else:
        c.box("Trim", (0.12, 0.04, 0), (0.75, 0.14, 1.02), 0.02)
        for k in range(5):
            c.box("Accent", (0.3, 0.24, -0.4 + k * 0.2), (0.3, 0.4, 0.05), 0.015, rot=(0, 0, 18))
        c.box("Trim", (0.0, 0.3, 0), (0.36, 0.44, 0.99), 0.02)
    return c


def skin(c, look, rows):
    """Closed rings of points joined into one smooth shape, with both ends capped."""
    P = np.array(rows, float)
    n, m = P.shape[:2]
    N = np.zeros_like(P)
    F = []
    for i in range(n - 1):
        for j in range(m):
            k = (j + 1) % m
            F += [(i * m + j, i * m + k, (i + 1) * m + k), (i * m + j, (i + 1) * m + k, (i + 1) * m + j)]
    Q = P.reshape(-1, 3)
    middle = P.mean(1)
    outward = sum(np.dot(np.cross(Q[b] - Q[a], Q[d] - Q[a]), (Q[a] + Q[b] + Q[d]) / 3 - middle[a // m]) for a, b, d in F)
    if outward < 0:
        F = [(a, d, b) for a, b, d in F]
    for a, b, d in F:
        w = np.cross(Q[b] - Q[a], Q[d] - Q[a])
        for q in (a, b, d):
            N.reshape(-1, 3)[q] += w
    N = N.reshape(-1, 3) / np.maximum(np.linalg.norm(N.reshape(-1, 3), axis=1, keepdims=True), 1e-9)
    c.add(look, Q, N, F)
    for ring, way in ((P[0], middle[0] - middle[1]), (P[-1], middle[-1] - middle[-2])):
        way = way / np.linalg.norm(way)
        cap = [(0, j, j + 1) for j in range(1, m - 1)]
        if np.dot(np.cross(ring[1] - ring[0], ring[2] - ring[0]), way) < 0:
            cap = [(a, d, b) for a, b, d in cap]
        c.add(look, ring, np.repeat(way[None], m, 0), cap)


def taper(c, look, pts, radii, sides=14):
    """A round shape along a curve, as thick as `radii` says at each point: horns and hat tips."""
    P, rows = np.array(pts, float), []
    fine = np.linspace(0, len(P) - 1, (len(P) - 1) * 4 + 1)
    def at(t):                                                                           # a smooth curve through the points
        i = min(int(t), len(P) - 2); u = t - i
        a, b, d, e = P[max(i - 1, 0)], P[i], P[i + 1], P[min(i + 2, len(P) - 1)]
        return 0.5 * (2 * b + (d - a) * u + (2 * a - 5 * b + 4 * d - e) * u * u + (3 * b - a - 3 * d + e) * u ** 3)
    side = np.array([0, 0, 1.0])
    for t in fine:
        way = at(min(t + 0.05, len(P) - 1)) - at(max(t - 0.05, 0)); way /= np.linalg.norm(way)
        u = side - way * np.dot(side, way); u /= np.linalg.norm(u)
        v, r = np.cross(way, u), np.interp(t, range(len(P)), radii)
        rows.append([at(t) + r * (u * math.cos(TAU * k / sides) + v * math.sin(TAU * k / sides)) for k in range(sides)])
    skin(c, look, rows)


def topper(kind):
    c = Car()
    ball = lambda look, at, r, k=1.0: c.lathe(look, [(0.001, -r * k)] + [(r * math.cos(t), r * k * math.sin(t)) for t in np.linspace(-1.3, 1.3, 11)] + [(0.001, r * k)], at, "y", 26)
    if kind == "Taxi":
        c.box("Dark", (0, 0.12, 0), (2.5, 0.24, 0.9), 0.1); c.box("Yellow", (0, 0.62, 0), (2.3, 0.85, 0.75), 0.3)
        for s in (-1, 1):
            for k in range(6):
                for j in range(2):
                    if (k + j) % 2 == 0:
                        c.box("Dark", (-0.75 + k * 0.3, 0.52 + j * 0.24, s * 0.375), (0.3, 0.24, 0.03), 0.005)
    elif kind == "Crown":
        c.lathe("Gold", [(1.0, 0), (1.08, 0.05), (1.08, 0.35), (1.0, 0.4), (0.94, 0.4), (0.94, 0)][::-1], (0, 0, 0), "y", 36)
        for k in range(8):
            a = TAU * k / 8
            x, z = 1.0 * math.sin(a), 1.0 * math.cos(a)
            c.lathe("Gold", [(0.36, 0), (0.2, 0.42), (0.05, 0.85), (0.001, 0.88)][::-1], (x, 0.36, z), "y", 10)
            c.lathe(("Red", "Blue")[k % 2], [(0.001, -0.14), (0.1, -0.1), (0.14, 0), (0.1, 0.1), (0.001, 0.14)], (x * 1.02, 1.28, z * 1.02), "y", 12)
        c.lathe("Red", [(0.9, 0.1), (0.86, 0.55), (0.55, 0.85), (0.001, 0.92)][::-1], (0, 0, 0), "y", 28)
    elif kind == "Party":
        c.lathe("Pink", [(1.0, 0), (0.001, 2.3)][::-1], (0, 0.05, 0), "y", 32)
        for k in range(4):
            r, y = 1.0 - k * 0.24, k * 0.55
            c.tube("Yellow", [((r + 0.015) * math.cos(TAU * j / 26), 0.12 + y + 0.24 * j / 26 * 2, (r - 0.2 * j / 26) * math.sin(TAU * j / 26)) for j in range(27)], 0.06, 6)
        c.lathe("White", [(0.001, -0.3), (0.22, -0.2), (0.3, 0), (0.22, 0.2), (0.001, 0.3)], (0, 2.42, 0), "y", 16)
    elif kind == "Propeller":
        c.lathe("Red", [(1.05, 0), (1.0, 0.45), (0.72, 0.85), (0.001, 1.02)][::-1], (0, 0, 0), "y", 32); c.box("Blue", (0, 0.1, -1.1), (1.5, 0.12, 0.9), 0.05)
        c.tube("Metal", [(0, 1.0, 0), (0, 1.2, 0), (0, 1.45, 0)], 0.07, 10); disc(c, "Dark", (0, 1.42, 0), 0.14, 0.16, "y", 14, 0.04)
        for s in (-1, 1):
            c.box("Yellow", (s * 0.72, 1.45, 0), (1.25, 0.07, 0.38), 0.03, rot=(s * 14, 0, 0))
    elif kind == "Cat":
        for s in (-1, 1):
            c.lathe("Dark", [(0.62, 0), (0.42, 0.55), (0.1, 1.15), (0.001, 1.2)][::-1], (s * 1.2, 0, 0), "y", 20, squash=0.55); c.lathe("Pink", [(0.4, 0), (0.27, 0.4), (0.05, 0.84), (0.001, 0.86)][::-1], (s * 1.2, 0.06, -0.14), "y", 16, squash=0.5)
    elif kind == "Duck":
        ball("Yellow", (0, 0.75, 0.15), 1.0, 0.78); ball("Yellow", (0, 1.85, -0.45), 0.66)
        c.box("Yellow", (0, 1.15, 1.0), (0.7, 0.3, 0.75), 0.14, rot=(-34, 0, 0)); c.box("Orange", (0, 1.76, -1.15), (0.55, 0.17, 0.5), 0.08)
        for s in (-1, 1):
            ball("Dark", (s * 0.34, 2.05, -0.98), 0.1); c.box("Yellow", (s * 0.95, 0.85, 0.3), (0.22, 0.6, 1.0), 0.1, rot=(-12, 0, 0))
    elif kind == "Halo":
        c.tube("Glow", [(1.05 * math.cos(TAU * k / 32), 1.5, 1.05 * math.sin(TAU * k / 32)) for k in range(33)], 0.13, 10); c.tube("Metal", [(0, 0, 0.95), (0, 0.8, 1.05), (0, 1.5, 1.05)], 0.035, 6)
    elif kind == "Snowman":
        ball("White", (0, 0.66, 0), 0.85, 0.9); ball("White", (0, 1.72, 0), 0.6, 0.95); ball("White", (0, 2.52, 0), 0.43)
        disc(c, "Dark", (0, 2.86, 0), 0.58, 0.08, "y", 24, 0.03); disc(c, "Dark", (0, 3.12, 0), 0.36, 0.5, "y", 24, 0.05); disc(c, "Red", (0, 2.95, 0), 0.375, 0.12, "y", 24, 0.02)
        c.lathe("Orange", [(0.1, 0.0), (0.001, -0.5)], (0, 2.5, -0.38), "z", 14)
        for s in (-1, 1):
            ball("Dark", (s * 0.16, 2.64, -0.37), 0.06); c.tube("Trim", [(s * 0.5, 1.85, 0), (s * 1.0, 2.15, -0.05), (s * 1.35, 2.5, -0.05)], 0.05, 7)
        for y, z in ((1.95, -0.55), (1.7, -0.6), (1.45, -0.56)):
            ball("Dark", (0, y, z), 0.065)
        c.tube("Red", [(0.42 * math.cos(TAU * k / 24), 2.2, 0.42 * math.sin(TAU * k / 24)) for k in range(25)], 0.12, 9); c.box("Red", (0.24, 1.9, -0.56), (0.22, 0.6, 0.1), 0.04)
    elif kind == "Disco":
        disc(c, "Dark", (0, 0.1, 0), 0.7, 0.2, "y", 26, 0.05); c.tube("Metal", [(0, 0.1, 0), (0, 0.4, 0), (0, 0.7, 0)], 0.09, 12)
        ball("Mirror", (0, 1.65, 0), 1.0)
        for k in range(1, 9):                                                            # the gaps between the tiles
            t = math.pi * k / 9 - math.pi / 2
            r = 1.003 * math.cos(t)
            c.tube("Dark", [(r * math.cos(TAU * j / 26), 1.65 + 1.003 * math.sin(t), r * math.sin(TAU * j / 26)) for j in range(27)], 0.012, 4)
        for k in range(18):
            a = TAU * k / 18
            c.tube("Dark", [(1.003 * math.cos(t) * math.cos(a), 1.65 + 1.003 * math.sin(t), 1.003 * math.cos(t) * math.sin(a)) for t in np.linspace(-1.35, 1.35, 11)], 0.012, 4)
        disc(c, "Metal", (0, 2.66, 0), 0.16, 0.14, "y", 18, 0.03)
    elif kind == "Pumpkin":
        for k in range(10):
            a = TAU * (k + 0.5) / 10
            c.tube("Orange", [((0.16 + 0.66 * math.sin(t)) * math.cos(a), 0.88 - 0.52 * math.cos(t), (0.16 + 0.66 * math.sin(t)) * math.sin(a)) for t in np.linspace(0.12, math.pi - 0.12, 11)], 0.36, 12)
        c.tube("Green", [(0, 1.4, 0), (0.03, 1.75, 0.02), (0.16, 2.0, 0.05), (0.36, 2.08, 0.08)], 0.13, 9)
        c.tube("Green", [(0.05, 1.68, 0.1), (0.4, 1.86, 0.35), (0.62, 1.7, 0.55), (0.85, 1.72, 0.5)], 0.04, 6)
        for s in (-1, 1):
            c.box("Glow", (s * 0.4, 1.08, -1.1), (0.26, 0.24, 0.1), 0.03, rot=(0, s * -20, 0)); c.box("Glow", (s * 0.36, 0.62, -1.12), (0.24, 0.13, 0.1), 0.03, rot=(0, s * -20, 0))
        c.box("Glow", (0, 0.56, -1.14), (0.34, 0.14, 0.1), 0.03)
    elif kind == "Shark":
        rows = []                                                                        # a swept fin with a rounded front edge
        for t in np.linspace(0, 1, 12):
            front, back = -1.0 + 1.75 * t ** 0.8, 0.95 + 0.42 * t - 0.62 * math.sin(math.pi * min(t * 1.02, 1)) * 0.75
            wide = 0.2 * (1 - t) ** 0.7 + 0.025
            span = max(back - front, 0.1)
            rows.append([(wide * w, 0.05 + 1.95 * t, front + span * f) for f, w in ((0, 0), (0.06, 0.6), (0.25, 1), (0.6, 0.75), (1, 0.03), (1, -0.03), (0.6, -0.75), (0.25, -1), (0.06, -0.6))])
        skin(c, "Metal", rows)
        c.box("Blue", (0, 0.06, 0.1), (0.95, 0.14, 2.6), 0.06)
        for k in range(7):
            a = TAU * k / 7
            ball("White", (0.62 * math.cos(a), 0.12, 0.1 + 1.35 * math.sin(a)), 0.2, 0.55)
    elif kind == "Pizza":
        disc(c, "Orange", (0, 0.14, 0), 1.45, 0.2, "y", 34, 0.06)
        c.tube("Orange", [(1.4 * math.cos(TAU * k / 32), 0.24, 1.4 * math.sin(TAU * k / 32)) for k in range(33)], 0.17, 9)
        disc(c, "Yellow", (0, 0.24, 0), 1.3, 0.1, "y", 34, 0.03)
        for r, n, off in ((0.95, 7, 0.2), (0.42, 3, 0.8)):
            for k in range(n):
                a = TAU * k / n + off
                disc(c, "Red", (r * math.cos(a), 0.32, r * math.sin(a)), 0.2, 0.07, "y", 16, 0.02)
        for k in range(9):
            a = TAU * k / 9 + 0.55
            r = 0.62 + 0.22 * (k % 2)
            c.box("Green", (r * math.cos(a), 0.33, r * math.sin(a)), (0.26, 0.06, 0.1), 0.03, rot=(0, k * 47, 0))
    elif kind == "Viking":
        c.lathe("Metal", [(1.05, 0), (1.03, 0.4), (0.84, 0.86), (0.48, 1.18), (0.001, 1.3)][::-1], (0, 0, 0), "y", 32)
        c.lathe("Gold", [(1.04, 0), (1.13, 0.03), (1.13, 0.3), (1.04, 0.34)][::-1], (0, 0, 0), "y", 32)
        c.box("Gold", (0, 0.2, -1.12), (0.24, 0.7, 0.12), 0.05)
        c.tube("Gold", [(0, 0.3 + 1.03 * math.sin(t), -1.03 * math.cos(t)) for t in np.linspace(0.05, math.pi - 0.05, 15)], 0.08, 8)
        for k in range(10):
            a = TAU * (k + 0.5) / 10
            ball("Metal", (1.12 * math.cos(a), 0.17, 1.12 * math.sin(a)), 0.08)
        for s in (-1, 1):
            taper(c, "White", [(s * 0.9, 0.52, 0), (s * 1.3, 0.6, 0), (s * 1.62, 0.86, 0), (s * 1.8, 1.25, 0), (s * 1.82, 1.65, 0), (s * 1.7, 2.0, 0)], (0.27, 0.25, 0.205, 0.145, 0.08, 0.01))
            disc(c, "Gold", (s * 1.0, 0.56, 0), 0.32, 0.12, "x", 18, 0.03)
    elif kind == "Wizard":
        c.lathe("Blue", [(1.55, 0.02), (1.58, 0.08), (1.5, 0.13), (0.9, 0.2), (0.88, 0.24)][::-1], (0, 0, 0), "y", 34)
        taper(c, "Blue", [(0, 0.18, 0), (0, 0.7, 0), (0, 1.2, 0.02), (0.03, 1.65, 0.1), (0.13, 2.02, 0.26), (0.33, 2.28, 0.5), (0.6, 2.32, 0.72)], (0.93, 0.74, 0.55, 0.38, 0.25, 0.14, 0.015), 30)
        c.lathe("Gold", [(0.95, 0.2), (0.93, 0.44), (0.84, 0.46)][::-1], (0, 0, 0), "y", 34)
        for a, y, r in ((-1.9, 0.8, 0.74), (-1.1, 1.15, 0.62), (-2.6, 1.3, 0.56), (0.1, 0.85, 0.72), (1.3, 1.0, 0.67), (2.3, 0.75, 0.75)):
            x, z = r * math.cos(a), r * math.sin(a)
            for q in range(2):
                c.box("Yellow", (x, y, z), (0.1, 0.3, 0.1), 0.02, rot=(0, 0, 45 + q * 90))
    else:                                                                                # Cone
        c.box("Orange", (0, 0.1, 0), (1.7, 0.2, 1.7), 0.08)
        for r0, r1, y0, y1, look in ((0.62, 0.48, 0.2, 0.75, "Orange"), (0.48, 0.36, 0.75, 1.2, "White"), (0.36, 0.24, 1.2, 1.65, "Orange"), (0.24, 0.12, 1.65, 2.1, "White"), (0.12, 0.09, 2.1, 2.2, "Orange")):
            c.lathe(look, [(r0, y0), (r1, y1)][::-1], (0, 0, 0), "y", 26)
        disc(c, "Orange", (0, 2.2, 0), 0.09, 0.03, "y", 14, 0.01)
    return c


KITS = dict(Spoiler=(spoiler, ("Lip", "Ducktail", "Street", "GT", "Swan")), Bumper=(splitter, ("Street", "Race", "Attack")),
            Skirts=(skirts, ("Street", "Race", "Vented")), Topper=(topper, ("Taxi", "Crown", "Party", "Propeller", "Cat", "Duck", "Halo", "Cone", "Snowman", "Disco", "Pumpkin", "Shark", "Pizza", "Viking", "Wizard")))


def outline(tris, half, zs):
    """Height of the bodywork at each depth: the middle one of nine looks straight down, side to side."""
    a, b, c = (tris[:, i][:, [0, 2]] for i in range(3))
    det = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (c[:, 0] - a[:, 0]) * (b[:, 1] - a[:, 1])
    keep = np.abs(det) > 1e-7
    a, b, c, det, y = a[keep], b[keep], c[keep], det[keep], tris[keep][:, :, 1]
    out = []
    for z in zs:
        tops = []
        for x in np.linspace(-half, half, 9):
            u = ((x - a[:, 0]) * (c[:, 1] - a[:, 1]) - (c[:, 0] - a[:, 0]) * (z - a[:, 1])) / det
            v = ((b[:, 0] - a[:, 0]) * (z - a[:, 1]) - (x - a[:, 0]) * (b[:, 1] - a[:, 1])) / det
            hit = (u >= -1e-4) & (v >= -1e-4) & (u + v <= 1.0001)
            if hit.any():
                tops.append((y[hit, 0] + u[hit] * (y[hit, 1] - y[hit, 0]) + v[hit] * (y[hit, 2] - y[hit, 0])).max())
        out.append(np.median(tops) if tops else -1.0)
    return np.array(out)


def fits():
    """Where the boot lid, roof and nose are on every car, measured from the finished meshes."""
    info = json.load(open(ROOT + "/build/cars/cars.json"))["cars"]
    out = {}
    for name, car in info.items():
        raw, at, found = open(f"{ROOT}/build/cars/{name}.bin", "rb").read(), 4, {}
        corners = {}
        for _ in range(struct.unpack_from("<I", raw, 0)[0]):
            ln = raw[at]; key = raw[at + 1:at + 1 + ln].decode(); at += 1 + ln
            size = struct.unpack_from("<I", raw, at)[0]; at += 4
            n, faces = struct.unpack_from("<II", raw, at)
            centre, dims = np.frombuffer(raw, "<f4", 3, at + 8), np.frombuffer(raw, "<f4", 3, at + 20)
            q = np.frombuffer(raw, "<u2", n * 3, at + 32).reshape(-1, 3) / 65535 - 0.5
            found[key] = q * dims + centre
            corners[key] = found[key][np.frombuffer(raw, "<u2", faces * 3, at + 32 + n * 9).reshape(-1, 3)]; at += size
        g = car["geometry"]
        shell = np.concatenate([corners[k] for k in ("Paint", "Accent", "Glass") if k in corners])
        zs = np.linspace(g["front"] + 0.3, g["back"] - 0.3, 70)
        tops = outline(shell, g["width"] * 0.27, zs)
        roof = zs[tops > tops.max() - 0.12]
        ends = outline(shell, g["width"] * 0.27, np.linspace(g["back"] - 1.7, g["back"] - 0.08, 16))
        tail = np.percentile(ends[ends > 0], 88)  # up at the end of the roof on a hatchback, the tailgate on a pickup
        nose = found["Paint"][found["Paint"][:, 2] < g["front"] + 1.6]
        out[name] = dict(tail=[round(float(tail), 2), round(g["back"] - 0.75, 2)], roof=[round(float(tops.max()), 2), round(float((roof.min() + roof.max()) / 2), 2)],
                         nose=round(float(np.abs(nose[:, 0]).max() * 2), 2), wing=any(getattr(e, "__qualname__", "").startswith("wing.") for e in specs.CARS[name]["extras"]))
    return out


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    models = {}
    for name, make in PARTS.items():
        for stage in range(4):
            models[f"{name}{stage}"] = make(stage).merged()
    for slot, (make, kinds) in KITS.items():
        for kind in kinds:
            models[f"{slot}{kind}"] = make(kind).merged()
    os.makedirs(ROOT + "/build/parts", exist_ok=True)
    data = dict(models={}, fits=fits())
    raw, first = b"", True
    for group, names in (("Tuning", [n for n in models if n[:-1] in PARTS]), ("Kits", [n for n in models if n[:-1] not in PARTS])):
        meshes = {f"{n}{look}": m for n in names for look, m in models[n].items()}
        raw, info = cars.group(meshes)
        open(f"{ROOT}/build/parts/{group}.bin", "wb").write(raw)
        for n in names:
            data["models"][n] = dict(group=group, parts={look: info[n + look] for look in models[n]})
            print(f"{n:18s} {sum(i['tris'] for i in data['models'][n]['parts'].values()):6d} tris")
    json.dump(data, open(ROOT + "/build/parts/parts.json", "w"), indent=1)
    print("bytes", sum(os.path.getsize(f"{ROOT}/build/parts/{g}.bin") for g in ("Tuning", "Kits")))
    sheet = cars.opt("--sheet")
    if sheet:
        render(sheet, models)


STAGE = [(0.62, 0.66, 0.72), (0.2, 0.62, 1), (0.6, 0.35, 1), (1, 0.7, 0.12)]


def render(path, models):
    sc = bpy.context.scene
    looks = dict(Metal=((0.78, 0.8, 0.83), 0.3, 0.9), Dark=((0.11, 0.12, 0.14), 0.45, 0.4), Rubber=((0.05, 0.05, 0.055), 0.8, 0), Gold=((0.95, 0.68, 0.22), 0.25, 1), Carbon=((0.16, 0.17, 0.19), 0.35, 0.3), Red=((0.85, 0.12, 0.1), 0.35, 0),
                 White=((0.95, 0.95, 0.95), 0.4, 0), Yellow=((1, 0.78, 0.1), 0.4, 0), Orange=((1, 0.45, 0.08), 0.4, 0), Pink=((1, 0.4, 0.7), 0.4, 0), Blue=((0.15, 0.4, 0.95), 0.35, 0), Glow=((1, 0.9, 0.5), 0.3, 0), Trim=((0.07, 0.07, 0.08), 0.4, 0),
                 Paint=((0.85, 0.2, 0.15), 0.25, 0.1), BrakeLight=((0.9, 0.05, 0.05), 0.3, 0), Mirror=((0.85, 0.88, 0.95), 0.05, 1), Green=((0.2, 0.45, 0.12), 0.5, 0))
    mats = {k: cars.material(k, *v) for k, v in looks.items()}
    accents = [cars.material(f"A{i}", v, 0.3, 0.3) for i, v in enumerate(STAGE)]
    names = list(models)
    for k, n in enumerate(names):
        col, row = (k % 4, k // 4) if n[:-1] in PARTS else ((k - 24) % 8, 6.6 + (k - 24) // 8)
        x, y = (col * 7 if row < 6 else col * 4.0 - 1), -row * 6.6
        wide = 6.0 if n.startswith(("Spoiler", "Bumper")) else 1
        deep = 5.0 if n.startswith("Skirts") else 1
        for look, m in models[n].items():
            ob = cars.to_blender(n + look, *m, accents[int(n[-1])] if look == "Accent" and n[-1].isdigit() else mats.get(look, accents[1]))
            ob.location, ob.rotation_euler, ob.scale = (x, y, 0), (0, 0, math.radians(35)), ((0.55 * wide, 0.55 * deep, 0.55) if wide + deep > 2 else (1, 1, 1))
    me = bpy.data.meshes.new("floor"); me.from_pydata([(-60, -90, 0), (80, -90, 0), (80, 40, 0), (-60, 40, 0)], [], [(0, 1, 2, 3)]); me.materials.append(cars.material("floor", (0.3, 0.33, 0.38), 0.7))
    sc.collection.objects.link(bpy.data.objects.new("floor", me))
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.7, 0.78, 0.9, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.7
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 3.2; sun.rotation_euler = (math.radians(40), math.radians(-20), math.radians(30)); sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); cam.data.type = "ORTHO"; cam.data.ortho_scale = 62
    target = Vector((11.5, -25, 0)); cam.location = target + Vector((0, 60, 62)).normalized() * 120; cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(cam); sc.camera = cam
    sc.render.engine = "CYCLES"; sc.cycles.samples = 24; sc.cycles.use_denoising = True; sc.render.resolution_x, sc.render.resolution_y = 1100, 1500; sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


main()
