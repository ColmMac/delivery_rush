"""Wheels: one tyre shape and a handful of rims, all a unit wide so the game can scale them to any car.
Rims are bright and open, with the dark of the tyre well showing through."""
import math
import numpy as np
from shape import Car, tidy

# x is the axle, the outer face is +X. Diameter 1, width 1 (scaled by the part's Size in the game).
SEG = 24


def tyre(offroad=False):
    c = Car()
    r, i = 0.5, (0.335 if not offroad else 0.29)
    prof = [(i, -0.42), (r * 0.93, -0.5), (r * 0.985, -0.4), (r, -0.26), (r, 0.26), (r * 0.985, 0.4), (r * 0.93, 0.5), (i, 0.42)]
    c.lathe("Tyre", prof[::-1], (0, 0, 0), "x", SEG)
    c.lathe("Tyre", [(i, 0.42), (i * 0.98, -0.1), (0.001, -0.1)][::-1], (0, 0, 0), "x", SEG)
    c.lathe("Tyre", [(0.001, -0.42), (i, -0.42)][::-1], (0, 0, 0), "x", SEG)
    if offroad:
        for k in range(16):
            th = 2 * math.pi * k / 16
            c.box("Tyre", (0.24 * (1 if k % 2 else -1), 0.5 * math.cos(th), 0.5 * math.sin(th)), (0.42, 0.045, 0.1), 0.015, rot=(-math.degrees(-th), 0, 0))
    return c


def spoke(c, th, r0, r1, w0, w1, x0, x1, depth=0.12, twist=0.0):
    """Tapered spoke with bevelled shoulders."""
    rows = []
    for r, w, x, t in ((r0, w0, x0, 0), ((r0 + r1) / 2, (w0 + w1) / 2, (x0 + x1) / 2 + 0.02, twist / 2), (r1, w1, x1, twist)):
        rows.append([(x - depth, r, -w / 2 + t), (x - 0.03, r, -w / 2 + t), (x, r, -w * 0.3 + t), (x, r, w * 0.3 + t), (x - 0.03, r, w / 2 + t), (x - depth, r, w / 2 + t)])
    P = np.array(rows)
    n = np.array([(0, 0, -1), (0.6, 0, -0.8), (1, 0, -0.15), (1, 0, 0.15), (0.6, 0, 0.8), (0, 0, 1)])
    N = np.array([n] * 3)
    ct, st = math.cos(th), math.sin(th)
    R = np.array([[1, 0, 0], [0, ct, -st], [0, st, ct]])
    F = []
    for i in range(2):
        for j in range(5):
            a = i * 6 + j
            F += [(a, a + 1, a + 7), (a, a + 7, a + 6)]
    c.add("Rim", P.reshape(-1, 3) @ R.T, N.reshape(-1, 3) @ R.T, F)


def rim(style):
    c = Car()
    R = 0.34
    def lip(depth=0.12):  # flat outer ring with a step inside it
        c.lathe("Rim", [(R - 0.05, 0.40 - depth), (R - 0.045, 0.39), (R - 0.045, 0.39), (R - 0.03, 0.43), (R - 0.03, 0.43), (R + 0.004, 0.45), (R + 0.004, 0.45), (R + 0.006, 0.42)][::-1], (0, 0, 0), "x", SEG)
    def hub(r, x, dome=0.04):
        c.lathe("Rim", [(r, x - 0.12), (r, x), (r * 0.6, x + dome), (0.001, x + dome)][::-1], (0, 0, 0), "x", 12)
    k = 2 * math.pi
    if style == "Steel":       # pressed steel: ten slots round a chrome cap
        lip()
        for i in range(10):
            spoke(c, k * (i + 0.5) / 10, 0.2, R - 0.03, 0.075, 0.12, 0.33, 0.37)
        c.lathe("Rim", [(0.215, 0.24), (0.215, 0.33), (0.215, 0.33), (0.13, 0.36), (0.13, 0.36)][::-1], (0, 0, 0), "x", SEG)
        hub(0.12, 0.38, 0.05)
    elif style == "Five":      # five split spokes
        lip()
        for i in range(5):
            spoke(c, k * i / 5, 0.05, 0.19, 0.1, 0.085, 0.36, 0.385)
            for d in (-1, 1):
                spoke(c, k * i / 5 + d * 0.13, 0.15, R - 0.02, 0.05, 0.06, 0.37, 0.4, twist=d * 0.012)
        hub(0.085, 0.37)
    elif style == "Multi":     # fine ten-spoke
        lip()
        for i in range(10):
            spoke(c, k * i / 10, 0.05, R - 0.02, 0.05, 0.04, 0.33, 0.4)
        hub(0.07, 0.35)
    elif style == "Twin":      # five pairs
        lip()
        for i in range(5):
            for d in (-0.13, 0.13):
                spoke(c, k * i / 5 + d, 0.06, R - 0.02, 0.05, 0.045, 0.3, 0.4)
        hub(0.085, 0.33)
    elif style == "Dish":      # deep-dish muscle wheel
        lip(0.4)
        for i in range(5):
            spoke(c, k * i / 5, 0.05, R - 0.06, 0.12, 0.15, 0.16, 0.12)
        hub(0.09, 0.2, 0.08)
    elif style == "Turbine":   # swept aero blades
        lip()
        for i in range(9):
            spoke(c, k * i / 9, 0.06, R - 0.02, 0.07, 0.11, 0.37, 0.39, twist=0.09)
        hub(0.08, 0.38, 0.02)
    elif style == "Wire":      # classic wires
        lip()
        for i in range(18):
            spoke(c, k * i / 18, 0.05, R - 0.02, 0.014, 0.014, 0.36, 0.38, 0.03, 0.04 if i % 2 else -0.04)
        hub(0.055, 0.38, 0.1)
    elif style == "Rugged":    # beadlock off-roader
        lip()
        for i in range(8):
            th = k * i / 8
            spoke(c, th, 0.08, R - 0.03, 0.1, 0.1, 0.24, 0.36)
            c.box("Rim", (0.45, (R - 0.012) * math.cos(th), (R - 0.012) * math.sin(th)), (0.04, 0.03, 0.03), 0.008)
        hub(0.11, 0.3, 0.06)
    elif style == "Disc":      # racing cover
        c.lathe("Rim", [(R + 0.005, 0.42), (R - 0.02, 0.45), (0.2, 0.42), (0.1, 0.44), (0.001, 0.45)][::-1], (0, 0, 0), "x", SEG)
        hub(0.05, 0.45, 0.05)
    return c


STYLES = ["Steel", "Five", "Multi", "Twin", "Dish", "Turbine", "Wire", "Rugged", "Disc"]


def build():
    out = {"Tyre": tyre().merged()["Tyre"], "TyreRugged": tyre(True).merged()["Tyre"]}
    for st in STYLES:
        out["Rim" + st] = rim(st).merged()["Rim"]
    return out
