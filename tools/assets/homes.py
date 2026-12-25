"""Houses of an American country town, and the pieces every building is put together from.

Low walls, wide overhanging roofs, small framed windows. Houses face -Z with the origin at ground centre.
Parts named "Winter" (snow, wreaths, lights) are taken away by src/server/Season.luau outside the season.
"""
import math
from dsl import Asset

D = dict(collide=False)                          # decoration
DS = dict(collide=False, shadow=False)           # small decoration
W = dict(collide=False, shadow=False, name="Winter")


def side_ry(sx):
    """Yaw that turns something facing -Z so it faces the +X (sx=1) or -X (sx=-1) side."""
    return -90 if sx > 0 else 90


# ------------------------------------------------------------------ walls
def walls(a, w, h, d, col="@wall", kind="batten", y=0.8, x=0, z=0, trim="trim", corners=True, base=True):
    """A block of wall: "batten" upright boards, "lap" level boards, "brick", or "plain" render."""
    mat = {"brick": "Brick", "batten": "SmoothPlastic", "lap": "SmoothPlastic", "plain": "Plaster"}[kind]
    if base:
        a.box(x, 0, z, w + 0.5, y, d + 0.5, "concrete", "Concrete")
    a.box(x, y, z, w, h, d, col, mat)
    if kind == "batten":                                  # one thin sheet makes the batten on both faces
        n = round(w / 3.4)
        for i in range(1, n):
            a.box(x - w / 2 + i * w / n, y, z, 0.32, h, d + 0.26, col, **DS)
        n = round(d / 3.4)
        for i in range(1, n):
            a.box(x, y, z - d / 2 + i * d / n, w + 0.26, h, 0.32, col, **DS)
    elif kind == "lap":
        n = round(h / 1.9)
        for i in range(n):
            a.box(x, y + (i + 1) * h / n - 0.2, z, w + 0.2, 0.2, d + 0.2, col, **DS)
    if corners and kind != "brick":
        for s in (-1, 1):
            for t in (-1, 1):
                a.box(x + s * (w / 2 - 0.35), y, z + t * (d / 2 - 0.35), 0.95, h, 0.95, trim, **DS)
    if kind == "brick":
        a.box(x, y + h - 1.0, z, w + 0.24, 1.0, d + 0.24, trim, **DS)
        a.box(x, y + 0.1, z, w + 0.24, 0.5, d + 0.24, col, "Brick", **DS)


# --------------------------------------------------------------- openings
def window(a, x, y, z, w, h, ry=0, trim="trim", cols=2, rows=2, shutters=None, sill=True, head=True, glass="panelow"):
    """Framed sash window; its glass starts at height y on a wall at (x, z)."""
    s = Asset("w")
    s.box(0, -0.4, -0.05, w + 0.9, h + 0.8, 0.42, trim, **DS)
    s.box(0, 0, -0.2, w, h, 0.2, glass, "Glass", glass=True, **DS)
    for k in range(1, cols):
        s.box(-w / 2 + k * w / cols, 0, -0.26, 0.16, h, 0.2, trim, **DS)
    for k in range(1, rows):
        thick = 0.34 if k * 2 == rows else 0.16
        s.box(0, k * h / rows - thick / 2, -0.27, w, thick, 0.22, trim, **DS)
    if head:
        s.box(0, h + 0.4, -0.18, w + 1.5, 0.4, 0.7, trim, **DS)
    if sill:
        s.box(0, -0.75, -0.24, w + 1.4, 0.35, 0.85, trim, **DS)
    if shutters:
        for t in (-1, 1):
            s.box(t * (w / 2 + 1.35), -0.4, -0.1, 1.55, h + 0.8, 0.26, shutters, "WoodPlanks", **DS)
    a.add(s, x, y, z, ry)


def plain(a, x, y, z, w, h, ry=0, trim="trim"):
    """Window for the sides and backs, which are seen in passing."""
    s = Asset("w")
    s.box(0, -0.4, -0.05, w + 0.9, h + 0.8, 0.42, trim, **DS); s.box(0, 0, -0.2, w, h, 0.2, "panelow", "Glass", glass=True, **DS)
    s.box(0, h / 2 - 0.16, -0.27, w, 0.32, 0.22, trim, **DS)
    a.add(s, x, y, z, ry)


def door(a, x, y, z, w=3.7, h=7.4, col="@door", trim="trim", ry=0, glass=False, step=True, lite=True, pair=False):
    """Panelled front door; `glass` makes a shop door, `pair` double doors."""
    s = Asset("d")
    s.box(0, 0, -0.06, w + 1.0, h + 0.5, 0.46, trim, **DS)
    s.box(0, h + 0.5, -0.2, w + 1.6, 0.45, 0.8, trim, **DS)
    s.box(0, 0.1, -0.22, w, h - 0.1, 0.26, "panelow" if glass else col, "Glass" if glass else "SmoothPlastic", glass=glass, **DS)
    if glass:
        for t in (-1, 1):
            s.box(t * (w / 2 - 0.2), 0.1, -0.32, 0.4, h - 0.1, 0.2, col, "Metal", **DS)
        s.box(0, 0.1, -0.32, w, 0.7, 0.2, col, "Metal", **DS); s.box(0, h - 0.4, -0.32, w, 0.4, 0.2, col, "Metal", **DS); s.box(w * 0.28, 3, -0.5, 0.16, 1.5, 0.16, "silver", "Metal", **DS)
        if pair:
            s.box(0, 0.1, -0.33, 0.5, h - 0.1, 0.2, col, "Metal", **DS)
    else:
        leaves = ((-w / 4, w / 2), (w / 4, w / 2)) if pair else ((0, w),)
        for cx, lw in leaves:
            if lite:
                s.box(cx, h * 0.5, -0.36, lw * 0.6, h * 0.4, 0.1, "panelow", "Glass", glass=True, **DS)
                s.box(cx, 0.9, -0.38, lw * 0.6, h * 0.3, 0.12, col, **DS)
            else:
                for q in (0.1, 0.55):
                    for t in (-1, 1):
                        s.box(cx + t * lw * 0.2, h * q + 0.2, -0.38, lw * 0.28, h * 0.36, 0.12, col, **DS)
            s.ball(cx + lw * 0.36 * (-1 if pair and cx > 0 else 1), h * 0.42, -0.55, 0.38, "mustard", "Metal", **DS)
    if step:
        s.box(0, -0.8, -1.6, w + 2.6, 0.62, 3.2, "slabgrey", "Concrete")
    s.doors.append((0, 0, 0))
    a.add(s, x, y, z, ry)


def garage(a, x, y, z, w=15, h=9.6, col="garage", trim="trim", ry=0, cols=5):
    """Sectional garage door: a row of small windows over raised panels."""
    s = Asset("g")
    s.box(0, 0, -0.05, w + 1.6, h + 0.9, 0.4, trim, **DS)
    s.box(0, 0, -0.16, w, h, 0.36, col, **DS)
    rh, cw = h / 4, w / cols
    for r in range(4):
        if r:
            s.box(0, r * rh - 0.05, -0.36, w, 0.1, 0.08, "edge", **DS)
        for c in range(cols):
            cx = -w / 2 + (c + 0.5) * cw
            if r == 3:
                s.box(cx, r * rh + rh * 0.2, -0.36, cw * 0.72, rh * 0.62, 0.1, "panelow", "Glass", glass=True, **DS)
            else:
                s.box(cx, r * rh + rh * 0.18, -0.38, cw * 0.8, rh * 0.64, 0.14, col, **DS)
    a.add(s, x, y, z, ry)


def lamp(a, x, y, z):
    """Black coach lamp on a wall."""
    a.box(x, y, z - 0.45, 0.55, 1.2, 0.6, "warm", "Neon", glow=True, **DS)
    a.box(x, y + 1.2, z - 0.45, 0.95, 0.3, 1.0, "edge", "Metal", **DS); a.box(x, y - 0.3, z - 0.3, 0.8, 0.35, 0.8, "edge", "Metal", **DS)


def post(a, x, y0, z, h, col="timber", foot=True):
    """Squared timber post on a stone foot."""
    if foot:
        a.box(x, 0, z, 2.1, y0 + 1.9, 2.1, "concrete", "Limestone"); a.box(x, y0 + 1.9, z, 2.5, 0.35, 2.5, "slabgrey", "Concrete", **DS)
        a.box(x, y0 + 2.2, z, 1.15, h - 2.2, 1.15, col, "Wood")
    else:
        a.box(x, y0, z, 1.15, h, 1.15, col, "Wood")


def column(a, x, y0, z, h, dia=1.3, col="trim"):
    a.box(x, y0, z, dia * 1.6, 0.6, dia * 1.6, col); a.cyl(x, y0 + 0.6, z, dia, h - 1.2, col, **D); a.box(x, y0 + h - 0.6, z, dia * 1.6, 0.6, dia * 1.6, col, **D)


def chimney(a, x, y, z, h, w=3.6, d=3.0, col="oldbrick"):
    a.box(x, y, z, w, h, d, col, "Brick"); a.box(x, y + h, z, w + 0.7, 0.55, d + 0.7, "slabgrey", "Concrete", **D)
    a.cyl(x, y + h + 0.5, z, 1.4, 1.1, "terracotta", **DS); a.box(x, y + h + 0.55, z, w + 0.5, 0.2, d + 0.5, "snow", "Snow", **W)


def rail(a, x0, x1, y, z, col="trim", n=None):
    """Porch rail with balusters."""
    ln, xm = x1 - x0, (x0 + x1) / 2
    a.box(xm, y + 2.7, z, ln, 0.3, 0.4, col, **DS); a.box(xm, y + 0.4, z, ln, 0.25, 0.3, col, **DS)
    for i in range(n or round(ln / 1.4)):
        a.box(x0 + (i + 0.5) * ln / (n or round(ln / 1.4)), y + 0.5, z, 0.2, 2.3, 0.2, col, **DS)


def lights(a, x0, y0, x1, y1, z, gap=2.6):
    """String of fairy lights."""
    ln = math.hypot(x1 - x0, y1 - y0)
    n = max(2, round(ln / gap))
    for i in range(n + 1):
        t = i / n
        a.box(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t - 0.2, z, 0.26, 0.42, 0.26, ("warm", "FFD28A")[i % 2], "Neon", glow=True, collide=False, shadow=False, name="WinterGlow")


def wreath(a, x, y, z, r=1.25):
    for k in range(8):
        p, q = math.radians(k * 45), math.radians(k * 45 + 50)
        a.tube((x + math.sin(p) * r, y + math.cos(p) * r, z), (x + math.sin(q) * r, y + math.cos(q) * r, z), 0.75, "33523A", "Grass", **W)
    a.box(x - 0.45, y + r - 0.35, z - 0.4, 0.8, 0.6, 0.25, "enamel", "Fabric", rz=24, **W); a.box(x + 0.45, y + r - 0.35, z - 0.4, 0.8, 0.6, 0.25, "enamel", "Fabric", rz=-24, **W)


def ac_unit(a, x, z, ry=0):
    s = Asset("ac")
    s.box(0, 0, 0, 3.4, 0.4, 3.4, "concrete", "Concrete"); s.box(0, 0.4, 0, 2.8, 3.0, 2.8, "ash", "Metal"); s.cyl(0, 3.4, 0, 2.3, 0.14, "edge", "Metal", **DS)
    for k in range(4):
        s.box(0, 0.9 + k * 0.6, 0, 2.9, 0.12, 2.9, "midgrey", "Metal", **DS)
    a.add(s, x, 0, z, ry)


# ------------------------------------------------------------------ houses
def house(name, **slots):
    a = Asset(name, "Houses")
    a.slots = slots
    return a


def farmhouse():
    """Upright boards, timber porch on the right, garage on the left."""
    a = house("HouseFarm", wall="bone", roof="shingle", door="timber")
    w, d, h, y0 = 56, 32, 11.4, 0.8
    f, top = -d / 2, y0 + h
    walls(a, w, h, d)
    a.pitched(0, top, 0, w, 9.6, d)
    garage(a, -16.5, y0, f, 15.5)
    for x in (-26, -7):
        lamp(a, x, 7.6, f)
    window(a, 1.2, 4.4, f, 4.6, 5.2, trim="edge")
    a.box(17.6, 0, f - 4.2, 20.5, 0.8, 8.4, "slabgrey", "Concrete")
    door(a, 13.2, y0, f, col="@door", step=False)
    window(a, 21.6, 2.6, f, 5.0, 7.0, trim="edge", cols=3, rows=3)
    for x in (8.4, 17.6, 26.8):
        post(a, x, 0.8, f - 7.4, 9.0)
    a.box(17.6, 9.6, f - 7.4, 20.6, 1.0, 1.2, "timber", "Wood", **D)
    a.box(17.6, 11.4, f - 4.3, 22.6, 0.45, 9.9, "@roof", "RoofShingles", rx=-9, **D); a.box(17.6, 11.3, f - 4.3, 22.8, 0.2, 10.1, "edge", rx=-9, **DS)
    a.box(17.6, 11.85, f - 4.3, 21.8, 0.26, 9.2, "snow", "Snow", rx=-9, **W)
    for s in (-1, 1):
        for z in (-5, 7):
            plain(a, s * w / 2, 4.4, z, 4.2, 4.8, side_ry(s), trim="edge")
        a.box(s * (w / 2 + 0.15), top + 4.4, 0, 0.3, 2.8, 2.6, "trim", **DS)
        for k in range(3):
            a.box(s * (w / 2 + 0.35), top + 4.7 + k * 0.8, 0, 0.2, 0.35, 2.2, "ash", **DS)
    for x in (-18, -4, 10):
        plain(a, x, 4.4, -f, 4.6, 4.8, 180, trim="edge")
    door(a, 20, y0, -f, ry=180, col="trim")
    ac_unit(a, -w / 2 - 3, 8)
    lights(a, 7.4, 10.9, 27.8, 10.9, f - 9.2)
    return a


def brickhouse():
    """Hipped roof, white portico with a gable, blue shutters, garage on the left."""
    a = house("HouseBrick", wall="redbrick", roof="shingle", door="trim", shutter="navyblue")
    w, d, h, y0 = 54, 35, 11.6, 0.8
    f, top = -d / 2, y0 + h
    walls(a, w, h, d, kind="brick")
    a.hipped(0, top + 0.2, 0, w + 4, 10.4, d + 4)
    garage(a, -14.5, y0, f, 16.5, col="garage")
    for x in (-24.4, -4.4):
        lamp(a, x, 7.4, f)
    window(a, 3.0, 4.2, f, 4.4, 5.2, shutters="@shutter", cols=3, rows=4)
    # portico
    a.box(17, 0, f - 4.5, 16, 0.8, 9, "slabgrey", "Concrete")
    door(a, 13.8, y0, f, 3.8, 7.6, step=False, lite=False)
    window(a, 21.6, 3.4, f, 3.8, 6.0, shutters="@shutter", cols=3, rows=4)
    for x in (10.6, 23.4):
        column(a, x, 0.8, f - 7.6, 9.6)
    a.box(17, 10.4, f - 4, 16, 1.4, 9, "trim", **D)
    a.pitched(17, 11.8, f - 0.6, 15.6, 5.2, 16, wall="trim", over=1.2, side=0.9, along="z")
    chimney(a, w / 2 + 1.2, 0, 2, 25, 3.2, 6.4, "@wall")
    for s in (-1, 1):
        for z in ((-8, 9) if s < 0 else (-9, 12)):
            plain(a, s * w / 2, 4.2, z, 4.0, 4.8, side_ry(s))
    for x in (-16, -2, 12):
        plain(a, x, 4.2, -f, 4.4, 4.8, 180)
    ac_unit(a, -w / 2 - 3, 12)
    lights(a, -28, top - 0.9, 8, top - 0.9, f - 2.1); lights(a, 8.6, 11.3, 17, 16.6, f - 9.7); lights(a, 17, 16.6, 25.4, 11.3, f - 9.7)
    wreath(a, 17, 13.8, f - 9.0)
    return a


def ranch():
    """Long and low: level boards, stone skirt, a timber gable over the door and a double garage."""
    a = house("HouseRanch", wall="ash", roof="shinglebrown", door="wine")
    w, d, h, y0 = 68, 31, 10.8, 0.8
    f, top = -d / 2, y0 + h
    walls(a, w, h, d, kind="lap")
    a.box(4, y0, f - 0.12, 24, 3.0, 0.5, "slabgrey", "Limestone", **DS); a.box(28, y0, f - 0.12, 12, 3.0, 0.5, "slabgrey", "Limestone", **DS)
    a.pitched(0, top, 0, w, 8.6, d)
    garage(a, -21, y0, f, 20, 9.2, col="garagepale", cols=7)
    a.box(8, 0, f - 4.6, 18, 0.8, 9.2, "slabgrey", "Concrete")
    door(a, 8, y0, f, 4, 7.4, step=False)
    for s in (-1, 1):
        window(a, 8 + s * 4.6, 2.4, f, 1.6, 5.8, cols=1, rows=3, sill=False)
        post(a, 8 + s * 7.4, 0.8, f - 8, 8.4)
    a.box(8, 9.2, f - 8, 17, 1.1, 1.3, "timber", "Wood", **D); a.box(8, 10.2, f - 8, 1.0, 5, 1.0, "timber", "Wood", **D)
    for s in (-1, 1):
        a.tube((8 + s * 6.6, 10.2, f - 8), (8 + s * 0.6, 14, f - 8), 0.8, "timber", "Wood", **D)
    a.pitched(8, 10.3, f - 0.4, 18, 5.8, 17, over=1.4, side=0.8, along="z", open_=True)
    window(a, 27.4, 4.6, f, 8.4, 4.6, cols=4, rows=2)
    window(a, -5.4, 4.6, f, 4.0, 4.6)
    for s in (-1, 1):
        plain(a, s * w / 2, 4.4, 2, 5, 4.4, side_ry(s))
    for x in (-24, -8, 24):
        plain(a, x, 4.4, -f, 5, 4.4, 180)
    a.box(8, y0, -f + 0.1, 9, 7.4, 0.5, "trim", **DS); a.box(8, y0 + 0.3, -f + 0.3, 8, 6.7, 0.3, "panelow", "Glass", glass=True, **DS)
    chimney(a, 22, top + 1, 4, 10)
    lamp(a, -32.6, 7.2, f); lamp(a, -9.6, 7.2, f)
    ac_unit(a, w / 2 + 3, 9)
    lights(a, -35, 10.5, -2, 10.5, f - 1.9)
    return a


def craftsman():
    """Deep porch right across the front, stone piers, and a dormer in a big roof."""
    a = house("HouseCraftsman", wall="moss", roof="shinglegreen", door="mustard")
    w, d, h, y0 = 46, 34, 11, 1.6
    f, top = -d / 2 + 5, y0 + h
    walls(a, w, h, d - 5, kind="lap", y=y0, z=2.5)
    a.pitched(0, top, 0, w, 12.4, d + 3, wallmat="SmoothPlastic", over=1.6)
    front = -d / 2 - 1.5
    a.box(0, 0, front + 4, w - 0.6, y0, 9, "timberpale", "WoodPlanks")
    for x in (-21, -8.4, 8.4, 21):
        a.box(x, 0, front + 0.9, 3.0, 5.6, 3.0, "slabgrey", "Limestone"); a.box(x, 5.6, front + 0.9, 3.4, 0.4, 3.4, "concrete", "Concrete", **DS)
        a.box(x, 6.0, front + 0.9, 1.5, 6.0, 1.5, "trim", **D); a.box(x, 11.4, front + 0.9, 2.3, 0.6, 2.3, "trim", **DS)
    a.box(0, top - 1.0, front + 0.9, w, 1.1, 1.4, "trim", **D)
    rail(a, -19.4, -10, y0, front + 0.9); rail(a, 10, 19.4, y0, front + 0.9)
    for k in range(3):
        a.box(0, 0, front - 1 - (2 - k) * 1.1 + 1.1, 9, 0.5 * (k + 1), 1.2, "slabgrey", "Concrete")
    door(a, 0, y0, f, 4.2, 7.4, step=False)
    for s in (-1, 1):
        window(a, s * 12.6, y0 + 3.0, f, 7.6, 5.2, cols=3, rows=2)
        for z in (-3, 9):
            plain(a, s * w / 2, y0 + 3.4, z, 4.2, 4.8, side_ry(s))
        plain(a, s * w / 2, top + 2.6, 0, 3.6, 4.0, side_ry(s))
        plain(a, s * 13, y0 + 3.4, d / 2, 5, 4.8, 180)
    # dormer
    a.box(0, top + 3.0, -5.8, 15, 6.6, 9, "@wall", **D)
    for x in (-4.4, 0, 4.4):
        window(a, x, top + 5.0, -10.3, 3.0, 3.4, sill=False)
    a.pitched(0, top + 9.6, -4.4, 11.8, 3.6, 15, over=1.0, side=0.8, along="z")
    chimney(a, 17, top + 5, 6, 9.6, 3.6, 3.6, "slabgrey")
    door(a, 0, y0, d / 2, ry=180, col="trim")
    lights(a, -23, top - 1.3, 23, top - 1.3, front - 0.1)
    return a


def colonial():
    """Two full storeys, five windows wide, with a garage wing."""
    a = house("HouseColonial", wall="fog", roof="shingle", door="enamel", shutter="edge")
    w, d, h, y0 = 44, 30, 20.6, 0.8
    f, top = -d / 2, y0 + h
    walls(a, w, h, d, kind="lap", x=-7)
    a.pitched(-7, top, 0, w, 9.4, d)
    walls(a, 21, 10.4, 26, kind="lap", x=25.4, z=1.5)
    a.pitched(25.6, y0 + 10.4, 1.5, 20.4, 7.4, 26)
    garage(a, 25.6, y0, f + 3.5, 14.5, 9.2, col="garagepale")
    for k, x in enumerate((-24.4, -16, -7, 2, 10.4)):
        window(a, x, 13.2, f, 3.8, 5.2, shutters="@shutter", head=False)
        if k != 2:
            window(a, x, 3.4, f, 3.8, 5.6, shutters="@shutter")
    a.box(-7, 0, f - 3, 11, 0.8, 6, "slabgrey", "Concrete")
    door(a, -7, y0, f, 4, 7.6, step=False, lite=False)
    for s in (-1, 1):
        column(a, -7 + s * 4, 0.8, f - 4.8, 8.8)
        a.box(-7 + s * 2.9, y0 + 0.2, f - 0.2, 0.9, 7.2, 0.3, "panelow", "Glass", glass=True, **DS)
    a.box(-7, 9.6, f - 3, 11, 1.1, 6.4, "trim", **D); a.pitched(-7, 10.7, f - 2.4, 7.4, 3.2, 11, wall="trim", over=0.8, side=0.6, along="z")
    chimney(a, -7 - w / 2 - 1.3, 0, 0, 34, 2.8, 6.4)
    plain(a, 15, 13.2, 0, 4, 5, side_ry(1))
    for z in (-9, 9):
        plain(a, -7 - w / 2, 3.6, z, 3.8, 5.2, side_ry(-1)); plain(a, -7 - w / 2, 13.2, z, 3.8, 5.2, side_ry(-1))
    for x in (-22, -7, 8):
        plain(a, x, 13.2, -f, 4, 5, 180); plain(a, x, 3.6, -f, 4, 5, 180)
    lamp(a, 16.9, 7.4, f + 3.5); lamp(a, 34.3, 7.4, f + 3.5)
    lights(a, -29, top - 1.4, 15, top - 1.4, f - 1.9)
    wreath(a, -7, 6.6, f - 0.6, 0.9)
    return a


def cottage():
    """Small, with a steep front gable, brick chimney breast and window box."""
    a = house("HouseCottage", wall="oat", roof="shinglebrown", door="forest")
    w, d, h, y0 = 42, 30, 10.8, 0.8
    f, top = -d / 2, y0 + h
    walls(a, w, h, d, kind="plain", corners=False)
    a.box(0, y0, 0, w + 0.3, 2.4, d + 0.3, "tanbrick", "Brick", **DS)
    a.pitched(0, top, 0, w, 10.6, d, wallmat="Plaster")
    a.box(-9, 0, f - 1.5, 18, top, 5, "@wall", "Plaster"); a.box(-9, y0, f - 1.52, 18.3, 2.4, 5.3, "tanbrick", "Brick", **DS)
    a.pitched(-9, top, f + 4.6, 17.4, 12, 18, wallmat="Plaster", over=1.2, side=0.7, along="z")
    window(a, -9, 3.8, f - 4, 8, 5.6, cols=4, rows=3)
    a.box(-9, 2.2, f - 4.9, 8.6, 1.0, 1.2, "timberdark", "WoodPlanks", **DS)
    for k in range(4):
        a.ell(-12 + k * 2, 3.4, f - 4.9, 2.2, 1.1, 1.3, "foliage", "Grass", shadow=False)
    window(a, -9, top + 2.6, f - 4, 3.2, 3.8)
    a.box(6, 0, f - 2.6, 9, 0.8, 5.2, "slabgrey", "Concrete")
    door(a, 6, y0, f, 4, 7.2, step=False)
    a.pitched(6, 9.6, f - 1.6, 7.6, 3.2, 9, wall="trim", over=0.8, side=0.5, along="z")
    for s in (-1, 1):
        a.tube((6 + s * 3.4, 6.6, f - 0.2), (6 + s * 3.4, 9.6, f - 3.6), 0.5, "timberdark", "Wood", **DS)
    window(a, 15.4, 4.2, f, 5, 5, cols=3, rows=2, shutters="@door")
    chimney(a, w / 2 + 1, 0, -2, 25, 3, 5.4, "tanbrick")
    for s, z in ((-1, -3), (-1, 8), (1, 8)):
        plain(a, s * w / 2, 4.2, z, 4, 4.8, side_ry(s))
    for x in (-12, 2):
        plain(a, x, 4.2, -f, 5, 4.6, 180)
    door(a, 13, y0, -f, ry=180, col="trim")
    lamp(a, 10, 6.8, f)
    return a


HOUSES = ("HouseFarm", "HouseBrick", "HouseRanch", "HouseCraftsman", "HouseColonial", "HouseCottage")
WIDTH = dict(HouseFarm=56, HouseBrick=58, HouseRanch=68, HouseCraftsman=48, HouseColonial=66, HouseCottage=46)
# across the front, for paths, drives and planting: door, garage (or where the drive runs), wall line, porch edge
DOOR = dict(HouseFarm=13.2, HouseBrick=13.8, HouseRanch=8, HouseCraftsman=0, HouseColonial=-7, HouseCottage=6)
DRIVE = dict(HouseFarm=-16.5, HouseBrick=-14.5, HouseRanch=-21, HouseCraftsman=32, HouseColonial=25.6, HouseCottage=-30)
GARAGE = dict(HouseFarm=True, HouseBrick=True, HouseRanch=True, HouseCraftsman=False, HouseColonial=True, HouseCottage=False)
FRONT = dict(HouseFarm=16, HouseBrick=17.5, HouseRanch=15.5, HouseCraftsman=20.5, HouseColonial=12, HouseCottage=19)
PORCH = dict(HouseFarm=24.4, HouseBrick=26.5, HouseRanch=24.7, HouseCraftsman=22.5, HouseColonial=21, HouseCottage=20.5)
# repaints, so that neighbours never match
PAINT = {
    "HouseFarm": [dict(), dict(wall="trim", roof="shinglebrown", door="navyblue"), dict(wall="dusk", roof="shingle", door="timberpale"), dict(wall="barnred", roof="metalroof", door="trim"), dict(wall="moss", roof="shinglegreen", door="timber")],
    "HouseBrick": [dict(), dict(wall="oldbrick", roof="shinglebrown", door="enamel", shutter="edge"), dict(wall="tanbrick", roof="shinglebrown", door="forest", shutter="forest"), dict(wall="palebrick", roof="shingle", door="navyblue", shutter="bluesteel")],
    "HouseRanch": [dict(), dict(wall="bone", roof="shingle", door="forest"), dict(wall="bluesteel", roof="shingle", door="mustard"), dict(wall="oat", roof="shinglebrown", door="timber")],
    "HouseCraftsman": [dict(), dict(wall="dusk", roof="shingle", door="enamel"), dict(wall="oat", roof="shinglebrown", door="forest"), dict(wall="wine", roof="shingle", door="timberpale")],
    "HouseColonial": [dict(), dict(wall="trim", roof="shingle", door="navyblue", shutter="navyblue"), dict(wall="butter", roof="shinglebrown", door="forest", shutter="forest"), dict(wall="dusk", roof="shingle", door="trim", shutter="trim")],
    "HouseCottage": [dict(), dict(wall="trim", roof="shingle", door="enamel"), dict(wall="moss", roof="shinglebrown", door="timber"), dict(wall="fog", roof="shingle", door="navyblue")]}


def build(lib):
    for make in (farmhouse, brickhouse, ranch, craftsman, colonial, cottage):
        a = make()
        lib[a.name] = a
        lib[a.name + "B"] = a.mirrored(a.name + "B")
