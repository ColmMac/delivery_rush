"""Buildings and street props for Delivery Rush.

Everything is native parts, so shapes are kept soft with cylinders (rounded corners, copings, awnings),
overhanging roofs and layered fronts. Detail sits on the street side; backs are plain.
Colours written "@wall" etc. are slots that city.py repaints so neighbours differ.
"""
import math
from dsl import Asset

LIB = {}
PLANTS = ("TreeOak", "TreeBirch", "TreeBlossom", "TreePine", "Bush", "Hedge")   # only markers in the baked town
D = dict(collide=False)                          # decoration
DS = dict(collide=False, shadow=False)           # small decoration


def asset(name, category="Props", **slots):
    a = Asset(name, category)
    a.slots = slots
    LIB[name] = a
    return a


def side_ry(sx):
    """Yaw that turns something facing -Z so it faces the +X (sx=1) or -X (sx=-1) side."""
    return -90 if sx > 0 else 90


# ------------------------------------------------------------------ openings
def window(a, x, y, z, w, h, ry=0, trim="white", bars=1, cross=False, sill=True, arch=False, shutters=None, flowers=None,
           hood=False, glass="pane"):
    """Window whose glass starts at height y on a wall at (x, z); ry turns it (0 faces -Z)."""
    s = Asset("w")
    s.box(0, -0.35, -0.12, w + 0.9, h + 0.7 - (0.35 if arch else 0), 0.5, trim, **DS)
    s.box(0, 0, -0.3, w, h, 0.24, glass, "Glass", glass=True, **DS)
    if arch:
        s.cyl(0, h, -0.12, w + 0.9, 0.48, trim, axis="z", **DS)
        s.cyl(0, h, -0.3, w, 0.2, glass, "Glass", axis="z", glass=True, **DS)
    top = h + (w / 2 - 0.1 if arch else 0)
    for k in range(bars):
        bx = -w / 2 + (k + 1) * w / (bars + 1)
        s.box(bx, 0, -0.4, 0.26, top if bars == 1 else h, 0.2, trim, **DS)
    if cross:
        s.box(0, h * (0.98 if arch else 0.6), -0.4, w, 0.26, 0.2, trim, **DS)
    if hood:
        s.box(0, h + 0.3, -0.45, w + 1.6, 0.45, 1.1, trim, **DS)
    if sill:
        s.box(0, -0.62, -0.5, w + 1.5, 0.4, 1.2, trim, **DS)
    if shutters:
        for t in (-1, 1):
            s.box(t * (w / 2 + 1.35), -0.3, -0.16, 1.6, h + 0.6, 0.3, shutters, "WoodPlanks", **DS)
    if flowers:
        s.box(0, -1.5, -0.85, w * 0.86, 0.95, 1.2, "wooddark", "WoodPlanks", **DS)
        for t in (-1, 1):
            s.ell(t * w * 0.2, -0.45, -0.85, w * 0.46, 1.2, 1.3, "leaf" if t < 0 else flowers, shadow=False)
    a.add(s, x, y, z, ry)


def door(a, x, y, z, w=3.8, h=7, color="teal", trim="white", arch=True, step=2, glassy=False, ry=0):
    s = Asset("d")
    s.box(0, 0, -0.12, w + 1.0, h, 0.6, trim, **DS)
    s.box(0, 0, -0.34, w, h, 0.3, "panedark" if glassy else color, "Glass" if glassy else "SmoothPlastic", glass=glassy, **DS)
    if arch:                      # round head with a fanlight
        s.cyl(0, h, -0.12, w + 1.0, 0.56, trim, axis="z", **DS)
        s.cyl(0, h, -0.34, w - 0.1, 0.26, "pane", "Glass", axis="z", glass=True, **DS)
        s.box(0, h - 0.15, -0.42, w + 0.2, 0.3, 0.3, trim, **DS)
    else:
        s.box(0, h, -0.2, w + 1.6, 0.6, 0.9, trim, **DS)
    if glassy:
        s.box(0, 0, -0.45, 0.3, h, 0.24, trim, **DS)
        s.box(0.55, h * 0.36, -0.6, 0.2, 2, 0.2, "silver", "Metal", **DS)
    else:
        s.box(0, h * 0.5, -0.46, w * 0.62, h * 0.36, 0.16, "pane", "Glass", glass=True, **DS)
        s.ball(w * 0.36, h * 0.42, -0.62, 0.45, "yellow", "Metal", **DS)
    if step == 1:
        s.cyl(0, -0.9, 0, w + 5.5, 0.6, "stone", "Concrete")
    elif step:
        s.cyl(0, -0.45, 0, w + 4.5, 0.45, "stone", "Concrete")
        s.cyl(0, -0.9, 0, w + 7, 0.46, "stonedark", "Concrete")
    a.add(s, x, y, z, ry)


# ------------------------------------------------------------------- awnings
def scallop_awning(a, x, y, z, w, depth, c1, c2, stripes=8):
    """Sloping striped canvas with a round-scalloped edge."""
    s, drop = w / stripes, 2.6
    an = math.atan2(drop, depth)
    ln = math.hypot(drop, depth)
    for i in range(stripes):
        col, cx = (c1 if i % 2 == 0 else c2), x - w / 2 + s * (i + 0.5)
        a.box(cx, y + drop / 2, z - depth / 2, s, 0.26, ln, col, "Fabric", rx=-math.degrees(an), **D)
        n = (0, math.cos(an) * 0.11, -math.sin(an) * 0.11)                     # scallops lie in the canvas
        c = (cx, y + 0.13, z - depth)
        a.tube([c[k] - n[k] for k in range(3)], [c[k] + n[k] for k in range(3)], s, col, "Fabric", **DS)


def round_awning(a, x, y, z, w, col, trim="white"):
    """Bull-nosed canvas awning: three facets and a rolled edge."""
    for yc, zc, ln, ang in ((3.25, -1.0, 2.3, -14), (2.5, -2.75, 1.75, -45), (1.25, -3.55, 1.9, -78)):
        a.box(x, y + yc - 0.1, z + zc, w, 0.24, ln, col, "Fabric", rx=ang, **D)
    a.cyl(x, y + 0.35, z - 3.75, 0.42, w + 0.1, trim, axis="x", **DS)


def canopy(a, x, y, z, w, depth, col, edge):
    """Flat modern canopy with round front corners."""
    r = min(2.4, depth / 2)
    a.rbox(x, y, z - depth / 2, w, 0.8, depth, r, col, corners="front", **D)
    a.box(x, y + 0.25, z - depth - 0.02, w - 2 * r, 0.32, 0.2, edge, "Neon", glow=True, **DS)


def pot(a, x, z, dia=2.2, h=1.8, col="terracotta", plant="leaf", bloom=None):
    a.cyl(x, 0, z, dia, h, col)
    a.ell(x, h + dia * 0.38, z, dia * 1.35, dia * 1.3, dia * 1.35, plant, "Grass")
    if bloom:
        a.ell(x + 0.2, h + dia * 0.8, z - 0.25, dia * 0.95, dia * 0.7, dia * 0.95, bloom, shadow=False)


def ac_unit(a, x, y, z):
    a.box(x, y, z, 4, 2.4, 3.2, "lightgrey", "Metal", **D)
    a.cyl(x, y + 2.4, z, 2.4, 0.25, "darkgrey", "Metal", **DS)


def vent(a, x, y, z, h=3.5):
    a.cyl(x, y, z, 1.4, h, "midgrey", "Metal", **D)
    a.ell(x, y + h, z, 2.4, 1.5, 2.4, "silver", "Metal")


def sign_board(a, y, z, w, h, text, col, edge="white", fg="white"):
    """Round-ended sign with a coloured outline; the live text board sits just in front."""
    a.pill(0, y - 0.4, z, w + h + 0.8, h + 0.8, 0.9, edge, **D)
    a.pill(0, y, z - 0.3, w + h, h, 0.9, col, **D)
    a.text(0, y + 0.35, z - 0.63, w + 0.6, h - 0.7, text, fg, col)


# --------------------------------------------------------------- commercial
def glazing(a, x, y, z, w, h, trim, bars=2):
    """Tall shop window with a transom."""
    a.box(x, y - 0.4, z - 0.1, w + 0.9, h + 0.8, 0.6, trim, **DS)
    a.box(x, y, z - 0.32, w, h, 0.26, "pane", "Glass", glass=True, **DS)
    for k in range(bars):
        a.box(x - w / 2 + (k + 1) * w / (bars + 1), y, z - 0.44, 0.28, h, 0.24, trim, **DS)
    a.box(x, y + h * 0.76, z - 0.44, w, 0.28, 0.26, trim, **DS)
    a.box(x, y - 0.75, z - 0.6, w + 1.4, 0.5, 1.4, trim, **DS)


def shell(name, cat, w, d, h, col, mat, trim, r=3, deck=True, coping=True, **slots):
    a = asset(name, cat, **slots)
    f = -d / 2
    a.box(0, 0, 0, w + 0.8, 1.0, d + 0.8, "stonedark", "Concrete")
    a.rbox(0, 1, 0, w, h - 1, d, r, col, mat, corners="front")
    if deck:                                                        # parapet round a gravel roof
        p = 1.7
        a.box(0, h, 0.3, w - 1.6, 0.35, d - 1.8, "roofdeck", "Concrete")
        a.box(0, h, f + 0.5, w - 2 * r, p, 1, col, mat)
        a.box(0, h, -f - 0.5, w, p, 1, col, mat)
        for s in (-1, 1):
            a.box(s * (w / 2 - 0.5), h, r / 2, 1, p, d - r, col, mat)
            a.cyl(s * (w / 2 - r), h - 0.1, f + r, 2 * r, p + 0.1, col, mat)
            if coping:
                a.cyl(s * (w / 2 - r), h + p, f + r, 2 * r + 0.7, 0.47, trim, **D)
                a.box(s * (w / 2 - 0.45), h + p, r / 2, 1.6, 0.5, d - r + 0.5, trim, **D)
        if coping:
            a.box(0, h + p, f + 0.45, w - 2 * r, 0.5, 1.6, trim, **D)
        ac_unit(a, -w * 0.22, h + 0.3, d * 0.2)
        vent(a, w * 0.3, h + 0.3, d * 0.26)
    return a


def sides(a, w, d, trim, y=4.6, arch=False):
    for s in (-1, 1):
        for z in (-d * 0.14, d * 0.22):
            window(a, s * w / 2, y, z, 5, 4.6, side_ry(s), trim, arch=arch, sill=False)


def restaurants():
    # 1. diner: a fifties curve with chrome bands and a giant burger
    w, d, h, r = 44, 40, 14.5, 6
    a = shell("RestaurantDiner", "Restaurants", w, d, h, "@wall", "SmoothPlastic", "white", r=r, wall="plaster", accent="red")
    f = -d / 2
    for y, c, m in ((1.0, "@accent", "SmoothPlastic"), (3.1, "silver", "Metal"), (12.0, "@accent", "SmoothPlastic")):
        t = 1.9 if y == 1.0 else 0.5 if c == "silver" else 1.5
        a.box(0, y, f - 0.02, w - 2 * r, t, 0.36, c, m, **DS)
        for s in (-1, 1):
            a.cyl(s * (w / 2 - r), y, f + r, 2 * r + 0.4, t, c, m, **DS)
            a.box(s * w / 2, y, r / 2, 0.36, t, d - r, c, m, **DS)
    for s in (-1, 1):
        glazing(a, s * 10.6, 4.2, f, 12.4, 6.4, "white")
        # curved corner glass
        a.cyl(s * (w / 2 - r), 4.2, f + r, 2 * r + 0.3, 6.4, "pane", "Glass", glass=True, **DS)
        for q in (20, 62):
            an = math.radians(q)
            a.cyl(s * (w / 2 - r + math.sin(an) * (r + 0.1)), 4.2, f + r - math.cos(an) * (r + 0.1), 0.5, 6.4, "white", **DS)
    door(a, 0, 1, f, 5, 7.2, "@accent", "silver", arch=False, glassy=True)
    canopy(a, 0, 11, f, 34, 5, "white", "@accent")
    sign_board(a, h + 0.2, f - 0.5, 25, 4.8, "GOLDEN FORK", "@accent")
    for s in (-1, 1):
        window(a, s * w / 2, 4.6, d * 0.2, 6, 4.6, side_ry(s))
        pot(a, s * 18.5, f - 3.2, 2.4, 1.8, "white", "leaf", "petalpink")
    x, y, z = -13, h + 3.2, 5
    a.cyl(x, h, z, 1.2, 3.6, "silver", "Metal", **D)
    a.ell(x, y + 1.2, z, 10, 2.8, 10, "D99A4E"); a.cyl(x, y + 1.2, z, 10.4, 0.7, "leaflight", **D)
    a.cyl(x, y + 1.9, z, 9.8, 1.3, "wooddark", **D); a.box(x, y + 3.1, z, 8.2, 0.35, 8.2, "yellow", ry=20, **D)
    a.cyl(x, y + 3.4, z, 9.4, 0.6, "red", **D); a.ell(x, y + 4.0, z, 10.2, 6.4, 10.2, "E2A657")
    for q in range(4):
        a.ell(x - 1.8 + (q % 2) * 3.2 + q * 0.3, y + 6.6, z - 2.6 + (q // 2) * 3.4, 0.9, 0.5, 0.6, "cream", shadow=False)

    # 2. pizzeria: brick, arches, stepped gable and a pizza sign
    w, d, h = 44, 40, 15
    a = shell("RestaurantPizza", "Restaurants", w, d, h, "@wall", "Brick", "plaster", r=2, wall="bricksoft", accent="green")
    f = -d / 2
    a.box(0, 1, f - 0.1, w - 3.6, 1.7, 0.6, "stone", "Concrete", **DS)
    for s in (-1, 1):
        for x in (8.4, 15.8):
            window(a, s * x, 3.2, f, 5.4, 4.2, trim="plaster", arch=True)
        a.cyl(s * 20, 1, f + 2, 4.3, 1.7, "stone", "Concrete", **DS)
        pot(a, s * 4.9, f - 2.4, 2.0, 1.8, "terracotta", "leafdark")
        a.box(s * 19.2, 9.4, f - 0.9, 0.3, 0.3, 1.8, "charcoal", "Metal", **DS)
        a.ball(s * 19.2, 9.0, f - 1.8, 1.2, "warm", "Neon", glow=True, **DS)
    door(a, 0, 1, f, 4.4, 6.6, "@accent", "plaster")
    scallop_awning(a, 0, 10.7, f, 33, 4.4, "@accent", "white", 10)
    a.box(0, h - 0.4, f + 0.7, 25, 7.6, 1.6, "@wall", "Brick")            # shaped gable
    a.cyl(0, h + 7.0, f + 0.7, 12, 1.55, "@wall", "Brick", axis="z", **D)
    a.box(0, h + 7.1, f + 0.6, 26, 0.6, 2.2, "plaster", **D)
    a.cyl(0, h + 9.4, f - 0.2, 5, 0.4, "D9A05A", axis="z", **D); a.cyl(0, h + 9.4, f - 0.35, 4.2, 0.4, "yellow", axis="z", **DS)
    for dx, dy in ((-1, 0.7), (0.9, 0.9), (-0.1, -1.1)):
        a.cyl(dx, h + 9.4 + dy, f - 0.5, 0.95, 0.3, "red", axis="z", **DS)
    sign_board(a, h + 1.1, f - 0.2, 18.5, 4.4, "SLICE STREET", "@accent", "plaster")
    sides(a, w, d, "plaster", arch=True, y=3.8)
    a.box(-14, h, 9, 4.4, 8, 4.4, "@wall", "Brick", **D); a.box(-14, h + 8, 9, 5.2, 0.7, 5.2, "plaster", **D)
    a.cyl(-14, h + 8.7, 9, 2, 1.4, "terracotta", **D)

    # 3. noodle bar: dark timber under a flared tiled roof, with lanterns
    w, d, h = 40, 36, 12.5
    a = shell("RestaurantNoodle", "Restaurants", w, d, h, "@wall", "WoodPlanks", "wood", r=1.5, deck=False, wall="5B4A42", accent="orange", roof="roofslate")
    f = -d / 2
    a.box(0, 1, f - 0.1, w - 2, 1.6, 0.5, "charcoal", "Slate", **DS)
    for s in (-1, 1):
        glazing(a, s * 11.4, 3.2, f, 11.6, 6.6, "woodlight", 3)
        for x in (3.9, 18.9):
            a.cyl(s * x, 1, f - 0.6, 1.1, h - 1, "red" if x < 5 else "wooddark", **D)
        window(a, s * w / 2, 4, 0, 8, 4.6, side_ry(s), "woodlight", bars=3)
        pot(a, s * 16.5, f - 3, 1.9, 2.2, "charcoal", "leafdark")
    door(a, 0, 1, f, 4.6, 7.2, "@accent", "woodlight", arch=False)
    for t in range(4):
        a.box(-1.65 + t * 1.1, 6.2, f - 0.75, 1.04, 2.4, 0.12, "@accent", "Fabric", **DS)               # noren curtain
    a.hip(0, h, 0, w + 7, 6.5, d + 9, "@roof", "CeramicTiles", "@accent", "wood")
    a.box(0, h + 4.4, 0, 20, 3.4, 12, "@wall", "WoodPlanks", **D)
    a.hip(0, h + 7.8, 0, 25, 4.6, 17, "@roof", "CeramicTiles", "@accent", "wood")
    sign_board(a, h + 0.2, f - 5.2, 23, 4.2, "NOODLE NOOK", "charcoal", "@accent", "cream")
    for x in (-17, -12.4, 12.4, 17):
        a.ell(x, h - 2.0, f - 3.6, 1.9, 2.3, 1.9, "FF7A4D", "Neon", glow=True)
        a.cyl(x, h - 0.95, f - 3.6, 0.9, 0.5, "charcoal", **DS)

    # 4. cafe: painted plaster, arched windows, big cup
    w, d, h = 38, 34, 13.5
    a = shell("RestaurantCafe", "Restaurants", w, d, h, "@wall", "Plaster", "white", r=4, wall="mint", accent="teal")
    f = -d / 2
    a.box(0, 1, f - 0.05, w - 8, 1.8, 0.4, "white", **DS)
    for s in (-1, 1):
        window(a, s * 9.6, 3.2, f, 8.6, 2.9, arch=True, bars=2, cross=True)
        a.cyl(s * (w / 2 - 4), 1, f + 4, 8.3, 1.8, "white", **DS)
        pot(a, s * 4.6, f - 2.2, 2.1, 1.9, "white", "leaf", "petalpink" if s < 0 else "petalyellow")
        a.cyl(s * (w / 2 - 4), 3.4, f + 4, 8.24, 5.6, "pane", "Glass", glass=True, **DS)
    door(a, 0, 1, f, 4.2, 6.6, "@accent")
    round_awning(a, -9.6, 7.9, f - 0.3, 11.5, "@accent"); round_awning(a, 9.6, 7.9, f - 0.3, 11.5, "@accent")
    sign_board(a, h - 0.6, f - 0.35, 22, 4.2, "BEAN & BLOOM", "@accent")
    sides(a, w, d, "white", y=3.8, arch=True)
    x, z = -9, 3
    a.cyl(x, h, z, 7.4, 0.5, "white", **D); a.cyl(x, h + 0.5, z, 4.6, 6.4, "white", **D); a.cyl(x, h + 2.2, z, 5.1, 2.8, "@accent", **D)
    a.cyl(x, h + 6.9, z, 5.6, 0.8, "wooddark", **D); a.cyl(x, h + 7.7, z, 4.8, 0.6, "wooddark", **D)
    for i, (dx, dy) in enumerate(((0, 9.4), (0.7, 10.8), (0, 12.4))):
        a.ell(x + dx, h + dy, z, 1.5 - i * 0.3, 1.8 - i * 0.3, 1.5 - i * 0.3, "white", shadow=False)


def shops():
    # 5. convenience store: crisp and modern, wide curved canopy
    w, d, h, r = 46, 38, 14.5, 5
    a = shell("ShopConvenience", "Shops", w, d, h, "@wall", "SmoothPlastic", "@accent", r=r, wall="white", accent="blue")
    f = -d / 2
    for s in (-1, 1):
        glazing(a, s * 12.2, 2.6, f, 14.4, 7.4, "white", 2)
        a.box(s * 12.2, 2.6, f - 0.47, 14.4, 1.5, 0.1, "@accent", **DS)
        a.cyl(s * (w / 2 - r), 1, f + r, 2 * r + 0.3, 9.4, "@accent", **DS)
        window(a, s * w / 2, 4.6, d * 0.12, 9, 4.6, side_ry(s), bars=2)
        a.cyl(s * 21, 1, f - 5.6, 0.8, 9.6, "white", "Metal", **D)
        # crates of fruit
        a.box(s * 7.6, 1.0, f - 2.4, 4.4, 1.5, 2.2, "wood", "WoodPlanks", rx=-12, **D)
        for t, c in ((-1, "red" if s < 0 else "orange"), (1, "leaflight" if s < 0 else "yellow")):
            a.ell(s * 7.6 + t, 2.6, f - 2.5, 2.0, 0.9, 1.9, c, shadow=False)
    a.box(0, 0.5, f - 3, 32, 0.5, 5.4, "stone", "Pavement")
    door(a, 0, 1, f, 6, 7.4, "@accent", "white", arch=False, glassy=True, step=0)
    a.rbox(0, 10.6, f - 3.2, w + 1, 1.1, 7.6, 3.6, "@accent", corners="front", **D)
    a.box(0, 10.35, f - 3.4, w - 8, 0.25, 6, "white", **DS)
    sign_board(a, h - 1.2, f - 0.4, 27, 4.8, "CORNER MART", "@accent")

    # 6. florist: little pitched-roof cottage shop covered in flowers
    w, d, h = 38, 34, 11.5
    a = shell("ShopFlorist", "Shops", w, d, h, "@wall", "Plaster", "white", r=1.5, deck=False, wall="plaster", accent="pink", roof="roofteal")
    f = -d / 2
    a.box(0, 1, f - 0.1, w - 3, 1.6, 0.5, "@roof", "WoodPlanks", **DS)
    for s in (-1, 1):
        glazing(a, s * 10, 3.0, f, 10.4, 5.4, "white", 2)
        # tiered flower stand
        for q in range(2):
            a.box(s * 10, 0.5 + q * 0.9, f - 3.4 + q * 1.3, 9, 0.9, 1.4, "woodlight", "WoodPlanks", **D)
            for t in range(3):
                a.ell(s * 10 - 3 + t * 3, 1.9 + q * 0.9, f - 3.4 + q * 1.3, 2.7, 1.5, 1.7,
                      ("petalpink", "petalyellow", "petalwhite", "petalviolet", "coral", "leaflight")[(t + q * 2 + (s > 0)) % 6], shadow=False)
        a.box(s * 9.5, h + 2.0, f + 4, 6.4, 5.2, 7, "@wall", "Plaster", **D)                     # dormers
        window(a, s * 9.5, h + 2.9, f + 0.5, 3.8, 3.2, sill=False)
        a.roof(s * 9.5, h + 7.0, f + 5, 7.5, 3, 6.4, "@roof", wall="@wall", over=0.8, side=0.5, t=0.5, along="z")
        window(a, s * w / 2, 4, 0, 5, 4.6, side_ry(s), shutters="@roof")
    door(a, 0, 1, f, 4, 6.2, "@roof")
    a.roof(0, h, 0, w, 12, d, "@roof", wall="@wall", over=1.6, side=1.2, ridge="white", trim="white")
    scallop_awning(a, 0, 8.7, f, 33, 4.2, "@accent", "white", 10)
    sign_board(a, h - 0.2, f - 2.2, 22, 4, "PETAL & STEM", "@accent")

    # 7. electronics: graphite, vertical fins and a glowing frame
    w, d, h, r = 44, 38, 16, 5
    a = shell("ShopElectronics", "Shops", w, d, h, "@wall", "SmoothPlastic", "charcoal", r=r, wall="3E4550", accent="purple")
    f = -d / 2
    for s in (-1, 1):
        glazing(a, s * 11, 2.4, f, 14, 8.2, "charcoal", 1)
        a.box(s * 11, 2.0, f - 0.62, 15.2, 0.3, 0.2, "@accent", "Neon", glow=True, **DS)
        a.box(s * 11, 11.2, f - 0.62, 15.2, 0.3, 0.2, "@accent", "Neon", glow=True, **DS)
        a.box(s * 8, 3.6, f - 0.5, 4.6, 3.0, 0.16, "sky", "Neon", glow=True, **DS)                 # screens
        a.box(s * 14.6, 3.2, f - 0.5, 3.6, 4.6, 0.16, "coral" if s < 0 else "accent", "Neon", glow=True, **DS)
        for q in range(4):
            an = math.radians(8 + q * 25)
            a.cyl(s * (w / 2 - r + math.sin(an) * r), 1, f + r - math.cos(an) * r, 0.8, h + 0.7, "lightgrey", "Metal", **D)
        for q in range(4):
            a.box(s * (w / 2 + 0.2), 1, f + 9 + q * 7, 0.6, h + 0.7, 0.8, "lightgrey", "Metal", **DS)
    door(a, 0, 1, f, 5.4, 7.8, "@accent", "charcoal", arch=False, glassy=True)
    canopy(a, 0, 11.6, f, 32, 4.4, "charcoal", "@accent")
    sign_board(a, h - 0.6, f - 0.3, 25, 4.8, "VOLT & CO", "@accent", "lightgrey")
    a.cyl(13, h, 6, 0.6, 7, "silver", "Metal", **D); a.ell(13, h + 6.4, 5, 6, 6, 1.6, "white", rx=-35)
    a.tube((13, h + 6.4, 5), (13, h + 7.6, 2.4), 0.3, "midgrey", **DS)

    # 8. bakery: brick ground floor, plaster flat above with a curved bay
    w, d, h = 40, 36, 21
    a = shell("ShopBakery", "Shops", w, d, 11.5, "@wall", "Brick", "white", r=2, deck=False, wall="brickpale", upper="plaster", accent="E8A33A", roof="roofbrown")
    f = -d / 2
    a.box(0, 11.5, 0, w + 0.9, 0.7, d + 0.9, "white", **D)
    a.box(0, 12.2, 0.4, w - 0.4, h - 12.2, d - 0.8, "@upper", "Plaster")
    for s in (-1, 1):
        glazing(a, s * 10.6, 3, f, 11, 6, "white", 2)
        window(a, s * 15.0, 14, f, 3.8, 4.6, shutters="@roof", flowers="petalpink" if s < 0 else "petalyellow")
        window(a, s * w / 2, 4.4, 2, 5, 4.6, side_ry(s)); window(a, s * w / 2, 14, 2, 4.4, 4.6, side_ry(s))
        pot(a, s * 18, f - 2.4, 2.2, 1.8, "wood", "leaf")
    door(a, 0, 1, f, 4.2, 6.6, "@roof")
    a.cyl(0, 16.6, f + 0.6, 10.2, h - 16.5, "@upper", "Plaster", **D)                            # bow window over the sign
    a.cyl(0, 17.2, f + 0.6, 10.5, 3.2, "pane", "Glass", glass=True, **DS)
    for q in (-52, -18, 18, 52):
        an = math.radians(q)
        a.cyl(math.sin(an) * 5.2, 17.2, f + 0.6 - math.cos(an) * 5.2, 0.4, 3.2, "white", **DS)
    a.cyl(0, h - 0.2, f + 0.6, 11.2, 0.6, "white", **D); a.ell(0, h + 0.4, f + 0.6, 10.1, 5.4, 10.1, "@roof")
    a.roof(0, h, 0, w, 9, d - 1, "@roof", "ClayRoofTiles", wall="@upper", over=1.6, side=1.2, trim="white")
    round_awning(a, -10.6, 7.6, f - 0.3, 13, "@accent"); round_awning(a, 10.6, 7.6, f - 0.3, 13, "@accent")
    sign_board(a, 11.6, f - 0.7, 18, 4.0, "LITTLE LOAF", "@accent")
    a.box(13, h + 3, 6, 3, 8, 3, "@wall", "Brick", **D); a.box(13, h + 11, 6, 3.8, 0.6, 3.8, "stone", "Concrete", **D); a.cyl(13, h + 11.6, 6, 1.6, 1.4, "terracotta", **D)


# -------------------------------------------------------------- residential
def chimney(a, x, y, z, h=7.5):
    a.box(x, y, z, 3, h, 2.8, "bricksoft", "Brick", **D)
    a.box(x, y + h, z, 3.7, 0.6, 3.5, "stone", "Concrete", **D)
    a.cyl(x, y + h + 0.6, z, 1.4, 1.5, "terracotta", **D)


def porch_lamp(a, x, y, z):
    a.ell(x, y, z - 0.5, 0.8, 1.2, 0.8, "warm", "Neon", glow=True)


def cottage(name, look, **slots):
    a = asset(look or name, "Houses", **slots)
    w, d, h, y0 = 34, 28, 10.5, 0.9
    f, top = -d / 2, 0.9 + 10.5
    a.box(0, 0, 0, w + 0.6, y0, d + 0.6, "stonedark", "Concrete")
    a.box(0, y0, 0, w, h, d, "@wall", "Plaster")
    if not look:                                          # A: gabled wing with a round bay window
        a.roof(0, top, 0, w, 9.5, d, "@roof", "@", wall="@wall", trim="white")
        a.box(-8, y0, f - 2.5, 13, h, 5, "@wall", "Plaster")
        a.roof(-8, top, f + 2, 14, 6.6, 13, "@roof", "@", wall="@wall", over=1.4, side=0.9, along="z")
        a.cyl(-8, top + 2.4, f - 5, 3.3, 0.5, "white", axis="z", **DS); a.cyl(-8, top + 2.4, f - 5.15, 2.5, 0.5, "pane", "Glass", axis="z", glass=True, **DS)
        z = f - 4.6
        a.cyl(-8, 0, z, 9.4, 3.6, "@wall", "Plaster", **D); a.cyl(-8, 3.6, z, 9.8, 0.4, "white", **DS)
        a.cyl(-8, 4, z, 8.9, 4.8, "pane", "Glass", glass=True, **DS)
        for q in (-50, 0, 50):
            an = math.radians(q)
            a.cyl(-8 + math.sin(an) * 4.4, 4, z - math.cos(an) * 4.4, 0.45, 4.8, "white", **DS)
        a.cyl(-8, 8.8, z, 10.2, 0.5, "white", **DS); a.ell(-8, 9.2, z, 9.0, 3.4, 9.0, "@roof")
        door(a, 3, y0, f, 3.8, 6.2, "@door", step=1)
        a.wedge(3, 9.6, f - 2, 8.6, 1.9, 4.6, "@roof", "@", **D)
        for s in (-1, 1):
            a.cyl(3 + s * 3.5, y0, f - 3.8, 0.6, 8.8, "white", **D)
        window(a, 11.6, 4, f, 5, 4.6, shutters="@door", flowers="petalpink")
        porch_lamp(a, 6.4, 6.4, f)
        chimney(a, 11, top + 4, 4)
    else:                                                 # B: hipped roof, veranda and a dormer
        a.hip(0, top, 0, w + 4, 9.5, d + 4, "@roof", "@", trim="white")
        a.box(5, 0, f - 3.5, 23, 0.85, 7, "woodlight", "WoodPlanks")
        a.wedge(5, top - 2.2, f - 3.8, 25, 2.7, 8.4, "@roof", "@", **D)
        a.box(5, top - 2.8, f - 7.2, 24, 0.6, 0.6, "white", **DS)
        for x in (-6, 1.4, 8.6, 16):
            a.cyl(x, 0.85, f - 6.6, 0.8, top - 3.4, "white", **D)
        for x0, x1 in ((-6, 1.4), (8.6, 16)):
            a.cyl((x0 + x1) / 2, 3.5, f - 6.6, 0.45, x1 - x0, "white", axis="x", **DS); a.cyl((x0 + x1) / 2, 1.7, f - 6.6, 0.35, x1 - x0, "white", axis="x", **DS)
        a.box(-1, top + 1.8, f + 5.2, 7, 5, 8, "@wall", "Plaster", **D)
        window(a, -1, top + 2.7, f + 1.2, 4, 3, sill=False)
        a.roof(-1, top + 6.6, f + 5.6, 8.4, 3, 7, "@roof", "@", wall="@wall", over=0.9, side=0.5, t=0.5, along="z")
        window(a, -11.4, 4, f, 6, 4.8, shutters="@door", flowers="petalyellow")
        door(a, 5, y0, f, 3.8, 6.2, "@door", step=0)
        window(a, 12, 4, f, 5, 4.6)
        porch_lamp(a, 8, 6.4, f)
        chimney(a, 10, top + 3, 5)
    for s in (-1, 1):
        window(a, s * w / 2, 4, 1, 5, 4.4, side_ry(s), sill=False)
    window(a, -6, 4, d / 2, 6, 4.4, 180, sill=False, bars=0)
    return a


def townhouse(name, look, **slots):
    a = asset(look or name, "Houses", **slots)
    w, d, y0 = 32, 28, 0.9
    f, top = -d / 2, 20.4
    brick = name == "HouseTownBrick"
    a.box(0, 0, 0, w + 0.6, y0, d + 0.6, "stonedark", "Concrete")
    a.box(0, y0, 0, w, 10, d, "@wall", "Brick" if brick else "WoodPlanks")
    a.box(0, 10.9, 0, w + 0.9, 0.6, d + 0.9, "white", **D)
    a.box(0, 11.5, 0, w, top - 11.5, d, "@upper", "Plaster")
    if not look:                                          # A: symmetrical, columned porch with a balcony, two dormers
        a.roof(0, top, 0, w, 9, d, "@roof", "@", wall="@upper", trim="white")
        for s in (-1, 1):
            a.box(s * 8.6, top + 1.6, f + 4.4, 6, 4.8, 7, "@upper", "Plaster", **D)
            window(a, s * 8.6, top + 2.4, f + 0.9, 3.4, 3.0, sill=False)
            a.roof(s * 8.6, top + 6.2, f + 4.8, 7.4, 2.8, 6, "@roof", "@", wall="@upper", over=0.8, side=0.5, t=0.5, along="z")
            a.cyl(s * 4, 0.9, f - 4, 0.9, 8.6, "white", **D)
            window(a, s * 10.6, 3.8, f, 5, 4.6, shutters="@door")
            window(a, s * 10.6, 13.6, f, 4.4, 4.6, flowers="petalpink" if s < 0 else "petalwhite", hood=True)
            a.cyl(s * 4.3, 10.3, f - 4.5, 0.45, 2.6, "white", **DS)
        a.box(0, 9.5, f - 2.4, 9.8, 0.8, 5, "white", **D)
        a.cyl(0, 12.6, f - 4.5, 0.35, 8.8, "white", axis="x", **DS)
        door(a, 0, y0, f, 3.8, 6.2, "@door", step=1)
        window(a, 0, 11.6, f, 4, 5.4, arch=True, sill=False)
        chimney(a, -10, top + 4, 5, 8)
    else:                                                 # B: two-storey round bay with a domed cap
        a.hip(0, top, 0, w + 3.6, 9, d + 3.6, "@roof", "@", trim="white")
        x, z, r = -8.6, f - 0.6, 5.6
        a.cyl(x, 0, z, 2 * r, 10.9, "@wall", "Brick" if brick else "SmoothPlastic", **D); a.cyl(x, 10.9, z, 2 * r + 0.8, 0.6, "white", **DS)
        a.cyl(x, 11.5, z, 2 * r, top - 11, "@upper", "Plaster", **D)
        for y, hh in ((3.6, 5), (13.6, 4.8)):
            a.cyl(x, y, z, 2 * r + 0.3, hh, "pane", "Glass", glass=True, **DS)
            a.cyl(x, y - 0.5, z, 2 * r + 0.9, 0.5, "white", **DS); a.cyl(x, y + hh, z, 2 * r + 0.7, 0.5, "white", **DS)
            for q in (-62, -21, 21, 62):
                an = math.radians(q)
                a.cyl(x + math.sin(an) * (r + 0.1), y, z - math.cos(an) * (r + 0.1), 0.5, hh, "white", **DS)
        a.cyl(x, top + 0.3, z, 2 * r + 1.8, 0.7, "white", **D); a.cyl(x, top + 0.9, z, 2 * r + 0.9, 0.5, "@roof", **D); a.ell(x, top + 1.3, z, 2 * r - 0.1, 9, 2 * r - 0.1, "@roof")
        a.ball(x, top + 5.8, z, 1, "yellow", "Metal", **DS)
        door(a, 4, y0, f, 3.8, 6.2, "@door", step=1)
        a.roof(4, 9.4, f - 2, 5, 2.4, 8, "@roof", "@", wall="white", over=0.7, side=0.4, t=0.5, along="z")
        for s in (-1, 1):
            a.cyl(4 + s * 3.4, 0.9, f - 4, 0.7, 8.5, "white", **D)
        window(a, 11.4, 3.8, f, 5, 4.6, shutters="@door"); window(a, 11.4, 13.6, f, 4.4, 4.6, flowers="petalviolet")
        window(a, 3.6, 13.6, f, 4.4, 4.6, hood=True)
        chimney(a, 8, top + 3, 5, 8)
    for s in (-1, 1):
        window(a, s * w / 2, 4, 1, 5, 4.4, side_ry(s), sill=False); window(a, s * w / 2, 13.6, 1, 4.4, 4.4, side_ry(s), sill=False, bars=0)
    window(a, 5, 13.6, d / 2, 5, 4.4, 180, sill=False, bars=0)
    return a


def modern(name, look, **slots):
    a = asset(look or name, "Houses", **slots)
    w, d, h, y0 = 36, 26, 10, 0.9
    f = -d / 2
    top = y0 + h
    a.box(0, 0, 0, w + 0.6, y0, d + 0.6, "stonedark", "Concrete")
    if not look:                                          # A: two rounded volumes with a balcony
        a.rbox(0, y0, 0, w, h, d, 4, "@wall", "Plaster", corners="front")
        a.rbox(0, top, -0.6, w + 2.6, 0.9, d + 3.4, 5, "charcoal", corners="front")
        a.rbox(-6, top + 0.9, 1, 22, 9, d - 3, 4, "@upper", "WoodPlanks", corners="front")
        a.rbox(-6, top + 9.9, 0.6, 24.4, 0.9, d - 1, 5, "charcoal", corners="front")
        window(a, -6, top + 2.6, f + 2.5, 12.5, 5.6, trim="charcoal", bars=2, sill=False)
        a.box(11, top + 0.9, f + 1, 9, 2.7, 0.25, "pane", "Glass", glass=True, transp=0.45, **DS)    # balcony
        a.cyl(11.2, top + 3.7, f + 1, 0.4, 10, "charcoal", "Metal", axis="x", **DS)
        a.cyl(16, top + 3.7, f + 9, 0.4, 16, "charcoal", "Metal", axis="z", **DS)
        for z in (f + 1, f + 9, f + 17):
            a.cyl(16, top + 0.9, z, 0.4, 2.8, "charcoal", "Metal", **DS)
        window(a, -8.4, 2.4, f, 10.6, 6.6, trim="charcoal", bars=2, sill=False)
        door(a, 1.6, y0, f, 3.8, 7.4, "@door", "charcoal", arch=False, step=1)
        a.box(9.6, y0, f - 0.1, 9, 7.8, 0.4, "woodlight", "WoodPlanks", **DS)
        for i in range(3):
            a.box(9.6, 2.6 + i * 2, f - 0.32, 8.8, 0.18, 0.2, "wooddark", **DS)
        pot(a, -2.2, f - 2, 1.8, 2.2, "charcoal", "leaf"); porch_lamp(a, 4.6, 7, f)
    else:                                                 # B: sweeping mono-pitch roofs, brick spine
        a.box(6, y0, 0, 24, h, d, "@wall", "Plaster")
        a.box(-10.5, y0, 0, 15, h + 2, d + 2, "@upper", "WoodPlanks")
        ang = 13.0
        a.box(-10.5, top + 4.1, 0, 18, 0.9, d + 7, "charcoal", rx=ang, **D)                       # rises towards the street
        a.wedge(-10.5, top + 2, 0, 15, 6.2, d + 2, "@upper", "WoodPlanks", ry=180, **D)
        a.box(6.6, top + 1.6, 0, 26, 0.8, d + 5, "charcoal", rx=-6, **D)
        a.wedge(6, top, 0, 24, 2.8, d, "@wall", "Plaster", **D)
        a.box(-1.9, 0, f + 6, 3, top + 9.5, 9, "bricksoft", "Brick"); a.box(-1.9, top + 9.5, f + 6, 3.7, 0.6, 9.7, "charcoal", **D)
        window(a, -10.5, 2.4, f - 1, 10.5, 7, trim="charcoal", bars=2, sill=False)
        window(a, -10.5, top + 1.2, f - 1, 10.5, 3.4, trim="charcoal", bars=2, sill=False)
        door(a, 3.4, y0, f, 3.8, 7.2, "@door", "charcoal", arch=False, step=1)
        window(a, 11.8, 3, f, 8.6, 5.6, trim="charcoal", bars=1, sill=False)
        a.rbox(5.6, 9.2, f - 2.4, 12, 0.6, 5, 2, "charcoal", corners="front", **D)
        a.cyl(10.4, 0.6, f - 3.8, 0.6, 8.6, "charcoal", "Metal", **D)
        pot(a, 7.4, f - 1.8, 1.8, 2.0, "white", "leaf", "petalwhite"); porch_lamp(a, 6.2, 7, f)
    for s in (-1, 1):
        window(a, s * w / 2, 4, 1.5, 6, 4.4, side_ry(s), "charcoal", sill=False)
    window(a, 7, 3.4, d / 2, 8, 5, 180, "charcoal", sill=False, bars=0)
    return a


ROOFMAT = {"HouseCottageCream": "ClayRoofTiles", "HouseCottageBlue": "RoofShingles", "HouseTownBrick": "RoofShingles", "HouseTownMint": "ClayRoofTiles"}


def houses():
    for kind, name, slots in (
            (cottage, "HouseCottageCream", dict(wall="plaster", roof="terracotta", door="teal")),
            (cottage, "HouseCottageBlue", dict(wall="powder", roof="roofslate", door="yellow")),
            (townhouse, "HouseTownBrick", dict(wall="bricksoft", upper="plaster", roof="roofslate", door="green")),
            (townhouse, "HouseTownMint", dict(wall="sage", upper="plaster", roof="roofred", door="red")),
            (modern, "HouseModernWhite", dict(wall="white", upper="woodlight", door="orange")),
            (modern, "HouseModernGrey", dict(wall="lightgrey", upper="wood", door="blue"))):
        for look in (None, name + "B"):
            a = kind(name, look, **slots)
            for p in a.prims:
                if p["mat"] == "@":
                    p["mat"] = ROOFMAT[name]


# ------------------------------------------------------------------ offices
def lobby(a, w, d, f, accent, sign, wall, r):
    a.rbox(0, 0, 0, w + 1.5, 1.0, d + 1.5, r, "stonedark", "Concrete")
    a.rbox(0, 1, 0, w - 4, 11, d - 4, r, "panedark", "Glass", glass=True)
    n = 5
    for i in range(n):                                    # round colonnade along the street
        a.cyl(-w / 2 + r + i * (w - 2 * r) / (n - 1), 1, f + 1.4, 1.8, 11, wall, "Concrete")
    for s in (-1, 1):
        for z in (0, d / 2 - r):
            a.cyl(s * (w / 2 - 1.4), 1, z, 1.8, 11, wall, "Concrete")
    a.rbox(0, 9.0, f - 3, w * 0.5, 1.0, 9, 4, accent, corners="front", **D)
    a.box(0, 8.85, f - 3, w * 0.4, 0.2, 5, "warm", "Neon", glow=True, **DS)
    a.text(0, 10.0, f - 6.9, w * 0.4, 3.2, sign, "white", accent)
    door(a, 0, 1, f + 2, 7, 7.4, "panedark", accent, arch=False, glassy=True, step=0)
    a.box(0, 0.4, f - 3, 16, 0.64, 7, "stone", "Marble")
    for s in (-1, 1):
        pot(a, s * 10, f - 4, 3, 2, "charcoal", "leaf", "petalwhite")


def glass_tower(name, floors, w, d, wall, fin, accent, sign, setback, r=6, crown="ring"):
    a = asset(name, "Offices", accent=accent)
    fh, f = 9.5, -d / 2
    lobby(a, w, d, f, "@accent", sign, wall, r)
    y, cw, cd = 12, w, d
    for part, n in ((0, setback), (1, floors - setback)):
        height = n * fh
        a.rbox(0, y, 0, cw - 1.4, height, cd - 1.4, r - 0.7, "paneoffice", "Glass", glass=True)
        for i in range(n):                                # curved floor bands
            a.rbox(0, y + i * fh, 0, cw, 2.6, cd, r, wall, "Concrete", **D)
        k = 4
        for i in range(k + 1):                            # full-height fins, one part serves two faces
            a.box(-cw / 2 + r + i * (cw - 2 * r) / k, y, 0, 0.7, height, cd + 0.7, fin, "Metal", **DS)
        for i in range(4):
            a.box(0, y, -cd / 2 + r + i * (cd - 2 * r) / 3, cw + 0.7, height, 0.7, fin, "Metal", **DS)
        y += height
        a.rbox(0, y, 0, cw + 1.2, 1.8, cd + 1.2, r + 0.6, wall, "Concrete")
        if part == 0:                                     # planted terrace on the setback
            for s in (-1, 1):
                a.box(s * (cw / 2 - 2.4), y + 1.8, 0, 2.2, 1.6, cd - 14, "leaf", "Grass", **D)
            a.box(0, y + 1.8, -cd / 2 + 2.2, cw - 16, 1.6, 2, "leaflight", "Grass", **D)
            cw, cd = cw - 12, cd - 10
        y += 0
    y += 1.8
    if crown == "ring":
        a.cyl(0, y, 0, 24, 5, "paneoffice", "Glass", glass=True, **D); a.cyl(0, y + 5, 0, 27, 1.2, wall, "Concrete", **D)
        a.cyl(0, y + 6.2, 0, 20, 0.6, "@accent", **D)
        a.cyl(0, y + 6.2, 0, 1.4, 9, "silver", "Metal", **D); a.cyl(0, y + 15, 0, 0.6, 10, "silver", "Metal", **D); a.ball(0, y + 25, 0, 1.4, "neonred", "Neon", glow=True, **D)
    else:                                                 # sloping glass crown
        a.wedge(0, y, 0, cw - 8, 11, cd - 8, "paneoffice", "Glass", glass=True, **D)
        for i in range(3):
            a.box((i - 1) * (cw - 9) / 2, y, 3, 0.9, 11.8, cd - 14, wall, "Concrete", **D)
        a.box(0, y + 11, cd / 2 - 4.2, cw - 7, 0.95, 1.5, "@accent", **D)
        a.cyl(10, y + 8, cd / 2 - 7, 0.6, 14, "silver", "Metal", **D); a.ball(10, y + 22, cd / 2 - 7, 1.4, "neonred", "Neon", glow=True, **D)
    return a


def offices():
    glass_tower("OfficeTower", 9, 56, 48, "white", "lightgrey", "teal", "SKYLINE TOWER", 6)
    glass_tower("OfficeCobalt", 7, 52, 46, "3A5179", "silver", "blue", "COBALT WORKS", 5, r=9, crown="slope")

    # civic stone building: columns, arches, cornice and a clock cupola
    a = asset("OfficeBlock", "Offices", accent="terracotta")
    w, d, h, r = 62, 46, 46, 3
    f = -d / 2
    a.box(0, 0, 0, w + 2, 1, d + 2, "stonedark", "Concrete")
    a.rbox(0, 1, 0, w, h - 1, d, r, "plaster", "Limestone")
    a.rbox(0, 1, 0, w + 0.8, 3, d + 0.8, r + 0.4, "stone", "Limestone", **D)
    for y in (14.4, h - 2.2):
        a.rbox(0, y, 0, w + (1.2 if y < 20 else 2.6), 1.4 if y < 20 else 2.2, d + (1.2 if y < 20 else 2.6), r + 0.6, "stone", "Limestone", **D)
    xs = (-24.5, -16, 16, 24.5)
    for x in xs:
        window(a, x, 4.8, f, 4.6, 4.8, trim="stone", arch=True, cross=True)
        for y in (18, 27.4, 36.6):
            window(a, x, y, f, 4.4, 5.6, trim="stone", hood=y < 20, sill=y > 20)
    for x in (-6.6, 0, 6.6):
        window(a, x, 18, f, 4, 6, trim="stone", arch=True, sill=False); window(a, x, 29, f, 4, 6, trim="stone", arch=True, sill=False)
    for s in (-1, 1):
        for z in (-13, 0, 13):
            window(a, s * w / 2, 4.8, z, 4.6, 4.8, side_ry(s), "stone", arch=True, sill=False)
            for y in (18, 27.4, 36.6):
                window(a, s * w / 2, y, z, 4.4, 5.6, side_ry(s), "stone", sill=False, bars=0)
    for x in (-22, -11, 0, 11, 22):                       # plainer back: tall strips crossed by the floors
        a.box(x, 17.6, -f + 0.05, 5, 25, 0.4, "stone", **DS); a.box(x, 18, -f + 0.15, 4, 24.2, 0.4, "pane", "Glass", glass=True, **DS)
    for y in (24, 33.4):
        a.box(0, y, -f + 0.2, 50, 2.6, 0.6, "plaster", "Limestone", **DS)
    for x in (-10, -3.4, 3.4, 10):                        # portico
        a.cyl(x, 1, f - 4, 1.9, 37.6, "white", "Marble", **D); a.cyl(x, 1, f - 4, 2.8, 1, "stone", "Marble", **D); a.cyl(x, 38, f - 4, 2.7, 0.8, "stone", "Marble", **D)
    a.box(0, 38.8, f - 3, 25, 2.4, 6.4, "stone", "Limestone", **D)
    a.roof(0, 41.2, f - 1, 9, 5.6, 25, "@accent", "ClayRoofTiles", wall="plaster", wallmat="Limestone", over=0.8, side=0.6, along="z")
    a.cyl(0, 43.6, f - 5.6, 3, 0.3, "white", axis="z", **DS); a.box(0, 43.6, f - 5.8, 0.25, 1.1, 0.1, "charcoal", **DS); a.box(0.4, 43.45, f - 5.8, 0.9, 0.25, 0.1, "charcoal", **DS)
    for q in range(3):
        a.box(0, 0.25 + q * 0.3 - 0.25, f - 4 + q * 0.0, 30 - q * 2.4, 0.33 + q * 0.33, 11 - q * 1.8, "stone", "Limestone")
    door(a, 0, 1, f, 6, 7.4, "@accent", "stone", step=0)
    a.box(0, 10.6, f - 5, 26, 0.6, 2.2, "@accent", **D)
    a.text(0, 11.2, f - 5.6, 25, 3.4, "MERIDIAN HOUSE", "white", "@accent")
    a.hip(0, h, 0, w - 2, 7, d - 2, "@accent", "ClayRoofTiles", trim="stone")
    a.box(0, h + 3.4, 0, 13, 6.6, 13, "plaster", "Limestone", **D); a.box(0, h + 10, 0, 14.4, 0.8, 14.4, "stone", "Limestone", **D)
    a.cyl(0, h + 10.8, 0, 11, 5.4, "plaster", "Limestone", **D)
    for q in range(8):
        an = math.radians(q * 45 + 22.5)
        a.cyl(math.sin(an) * 5.6, h + 10.8, math.cos(an) * 5.6, 0.9, 5.4, "white", **DS)
    a.cyl(0, h + 16.2, 0, 13, 0.8, "stone", "Limestone", **D); a.ell(0, h + 17, 0, 10.9, 12, 10.9, "roofteal")
    a.cyl(0, h + 22.6, 0, 1.6, 1.6, "white", **D); a.cyl(0, h + 24, 0, 0.4, 6, "yellow", "Metal", **D)
    for z, ry in ((-6.5, 0), (6.5, 180)):
        a.cyl(0, h + 7.4, z * 1.02, 4.6, 0.4, "white", axis="z", **DS); a.cyl(0, h + 7.4, z * 1.05, 0.6, 0.3, "charcoal", axis="z", **DS)
        a.box(0, h + 7.4, z * 1.05, 0.3, 1.9, 0.2, "charcoal", **DS); a.box(0.6, h + 7.25, z * 1.05, 1.3, 0.3, 0.2, "charcoal", **DS)


# --------------------------------------------------------------- industrial
def warehouse(name, roof, wall, trim, sign):
    a = asset(name, "Warehouses", wall=wall, trim=trim)
    w, d, h = 78, 56, 19
    f, top = -d / 2, 20.2
    a.box(0, 0, 0, w + 1, 1.2, d + 1, "stonedark", "Concrete")
    a.rbox(0, 1.2, 0, w, h, d, 3, "@wall", "Metal", corners="front")
    a.box(0, 1.2, f - 0.1, w - 6, 2.6, 0.4, "@trim", **DS)
    for s in (-1, 1):
        a.cyl(s * (w / 2 - 3), 1.2, f + 3, 6.3, 2.6, "@trim", **DS)
        a.box(s * (w / 2 + 0.05), 1.2, 1.5, 0.4, 2.6, d - 3, "@trim", **DS)
        for z in (-12, 0, 12):
            a.box(s * w / 2, 13, z, 0.4, 3.2, 8, "pane", "Glass", glass=True, **DS)
    for i in range(11):
        a.cyl(-w / 2 + 4 + i * (w - 8) / 10, 3.8, f - 0.05, 0.5, h - 2.6, "@wall", "Metal", **DS)
    if roof == "saw":                                     # north lights
        n = 4
        for i in range(n):
            x = -w / 2 + (i + 0.5) * w / n
            a.wedge(x, top, 0, d + 1, 7.5, w / n, "rooflight", "Metal", ry=90)
            a.box(x + w / n / 2 - 0.1, top + 1.2, 0, 0.4, 5.2, d - 4, "pane", "Glass", glass=True, **DS)
            a.box(x + w / n / 2, top + 6.9, 0, 0.9, 0.8, d + 1.6, "@trim", **DS)
    elif roof == "barrel":                                # shallow vault from five sheets
        pts = [(-30, 0), (-21, 4.6), (-8, 7.4), (8, 7.4), (21, 4.6), (30, 0)]
        for (z1, y1), (z2, y2) in zip(pts, pts[1:]):
            ln, an = math.hypot(z2 - z1, y2 - y1), math.degrees(math.atan2(y2 - y1, z2 - z1))
            a.box(0, top + (y1 + y2) / 2 - 0.4, (z1 + z2) / 2, w + 3, 0.8, ln + 0.3, "rooflight", "Metal", rx=-an)
        a.box(0, top, 0, w - 0.6, 4.4, 40, "@wall", "Metal", **D); a.box(0, top + 4.4, 0, w - 0.6, 2.4, 20, "@wall", "Metal", **D)
        for s in (-1, 1):
            a.wedge(0, top, s * 24, w - 0.6, 4, 8, "@wall", "Metal", ry=0 if s < 0 else 180, **D)
        for i in range(4):
            a.box(-27 + i * 18, top + 7.7, 0, 7, 0.35, 11, "pane", "Glass", glass=True, **DS)
    else:                                                 # wide gable with ridge vents
        a.roof(0, top, 0, w, 8, d, "rooflight", "Metal", wall="@wall", wallmat="Metal", over=2, side=1.5, trim="@trim")
        for i in range(3):
            a.cyl(-22 + i * 22, top + 7.6, 0, 3, 2.4, "silver", "Metal", **D); a.ell(-22 + i * 22, top + 10.6, 0, 4.2, 2.6, 4.2, "silver", "Metal")
    for i, x in enumerate((-26, -8, 10)):
        a.box(x, 1.2, f - 0.3, 13, 12.4, 0.6, "yellow", **DS)
        a.box(x, 1.2, f - 0.5, 11, 11.4, 0.6, "lightgrey", "Metal", **DS)
        for k in range(4):
            a.box(x, 3.4 + k * 2.4, f - 0.78, 11, 0.2, 0.2, "midgrey", "Metal", **DS)
        a.box(x, 14.2, f - 2.8, 14, 0.5, 6, "@trim", rx=-8, **D); a.cyl(x, 13.9, f - 5.8, 0.6, 14, "@trim", axis="x", **DS)
        a.ball(x + 7.6, 12.4, f - 0.9, 1.1, "warm", "Neon", glow=True, **DS)
        for sx in (-1, 1):
            a.cyl(x + sx * 5.6, 0, f - 1.6, 1.1, 3, "yellow", **D)
    door(a, 26, 1.2, f, 4.2, 7.2, "@trim", "white", arch=False)
    a.rbox(26, 9.6, f - 2.2, 9, 0.6, 5, 2, "@trim", corners="front", **D)
    window(a, 33.4, 4.6, f, 4, 4.2)
    a.text(26, 14.2, f - 0.6, 24, 4.6, sign, "white", "@trim")
    a.text(-8, 16.0, f - 0.7, 30, 3.6, "LOADING BAY 1 - 3", "charcoal", "yellow", key="static")
    return a


def warehouses():
    warehouse("WarehouseBlue", "saw", "8FB4CC", "navy", "NORTHGATE")
    warehouse("WarehouseGrey", "barrel", "lightgrey", "B9473F", "UNIT 7")
    warehouse("WarehouseSand", "gable", "E3D2AE", "teal", "HARBOURSIDE")


def specials():
    # showroom: sweeping white roof on slim columns, curved glass ends, open centre
    a = asset("Dealership", "Dealership")
    w, d, h, r = 92, 54, 18, 9
    f = -d / 2
    a.box(0, 0, 0, w + 2, 1, d + 2, "stonedark", "Concrete")
    a.box(0, 1, 18, w, h, d - 36, "white")
    for s in (-1, 1):
        a.box(s * (w / 2 - 1), 1, -4, 2, h, 26, "white")
        a.cyl(s * (w / 2 - r), 1, f + r + 0.4, 2 * r, h, "pane", "Glass", glass=True, transp=0.5, **D)
    a.box(0, 1, -9, w - 4, 0.15, 35, "white", "Marble")
    for s in (-1, 1):
        a.box(s * 24.5, 1, f + 0.6, 25, h, 0.5, "pane", "Glass", glass=True, transp=0.55)
        for k in range(4):
            a.box(s * (12.5 + k * 8.2), 1, f + 0.5, 0.6, h, 0.9, "charcoal", **D if k in (1, 2) else {})
        for q in (45, 90):
            an = math.radians(q)
            a.cyl(s * (w / 2 - r + math.sin(an) * r), 1, f + r + 0.4 - math.cos(an) * r, 0.7, h, "charcoal", **D)
    a.box(0, 13, f + 0.6, 24, h - 12, 0.5, "pane", "Glass", glass=True, transp=0.55, **D)
    a.box(0, 12.4, f + 0.5, 25, 0.8, 1.2, "charcoal", **D)
    a.rbox(0, h + 1, -2, w + 8, 2.4, d + 10, 12, "white")
    a.rbox(0, h + 0.5, -2, w + 5, 0.5, d + 7, 11, "charcoal", **D)
    fz = -2 - (d + 10) / 2
    a.box(0, h + 1.9, fz, w + 8 - 24, 0.7, 0.4, "accent", "Neon", glow=True, **DS)
    for s in (-1, 1):
        a.cyl(s * ((w + 8) / 2 - 12), h + 1.9, fz + 12, 24.3, 0.7, "accent", "Neon", glow=True, **DS)
        a.cyl(s * 34, 0.5, fz + 5, 1.5, h + 0.5, "white", **D)
        a.cyl(s * 14, 0.5, fz + 5, 1.5, h + 0.5, "white", **D)
        # turntables for the two cars on show
        a.cyl(s * 24, 1.0, -8, 23, 0.5, "accent", "Neon", glow=True); a.cyl(s * 24, 1.1, -8, 22, 0.7, "white")
        a.box(s * (w / 2 + 0.2), h - 4, 5, 0.4, 2, d * 0.7, "accent", **DS)
        window(a, s * w / 2, 4, 17, 12, 7, side_ry(s), "charcoal", bars=2, sill=False)
        pot(a, s * 17.5, f - 4.2, 3.4, 2.4, "charcoal", "leaf", "petalwhite")
    a.rbox(0, h + 3.4, f - 0.6, 62, 1.2, 5, 2.4, "charcoal", corners="front", **D)
    a.pill(0, h + 4.4, f - 1, 66, 8.2, 1.8, "white", **D); a.pill(0, h + 4.9, f - 1.6, 64, 7.2, 1.8, "accent", **D)
    a.text(0, h + 5.5, f - 2.39, 55, 6, "RUSH MOTORS", "white", "accent")
    a.cyl(-3, 1, 5, 4.4, 4, "woodlight", "WoodPlanks"); a.cyl(3, 1, 5, 4.4, 4, "woodlight", "WoodPlanks"); a.box(0, 1, 5, 6, 3.98, 4.4, "woodlight", "WoodPlanks")
    a.box(0, 5, 5, 6, 0.4, 5, "white", **D); a.cyl(-3, 5, 5, 5, 0.4, "white", **D); a.cyl(3, 5, 5, 5, 0.4, "white", **D)
    for x in (-24, 0, 24):
        a.box(x, h - 0.2, -8, 12, 0.3, 1.2, "warm", "Neon", glow=True, **DS)
    ac_unit(a, -20, h + 3.4, 12); ac_unit(a, 20, h + 3.4, 12)

    a = asset("DispatchHQ", "Dealership")
    w, d, h, r = 72, 44, 16, 7
    f = -d / 2
    a.box(0, 0, 0, w + 1.5, 1, d + 1.5, "stonedark", "Concrete")
    a.rbox(0, 1, 0, w, h, d, r, "white", corners="front")
    a.rbox(0, h + 1, -0.3, w + 2.4, 1.3, d + 2.6, r + 1.2, "charcoal", corners="front")
    a.rbox(-18, h + 2.3, 3, 32, 10.5, d - 10, 6, "accent", corners="front")                      # control room
    a.rbox(-18, h + 12.8, 2.6, 34.4, 1.1, d - 7, 7, "charcoal", corners="front")
    a.box(-18, h + 5, f + 8, 20, 5, 0.4, "pane", "Glass", glass=True, **DS)
    for s in (-1, 1):
        a.cyl(-18 + s * 10, h + 5, f + 14, 12.3, 5, "pane", "Glass", glass=True, **DS)
        a.box(-18 + s * 3.4, h + 5, f + 7.8, 0.4, 5, 0.3, "white", **DS); a.box(-18 + s * 10, h + 5, f + 7.8, 0.4, 5, 0.3, "white", **DS)
    a.box(0, 1, f - 0.05, w - 2 * r, 1.4, 0.4, "accent", **DS)
    for s in (-1, 1):
        a.cyl(s * (w / 2 - r), 1, f + r, 2 * r + 0.3, 1.4, "accent", **DS)
    a.cyl(-(w / 2 - r), 3.6, f + r, 2 * r + 0.3, 7, "pane", "Glass", glass=True, **DS)
    for q in (0, 30, 60, 90):
        an = math.radians(q)
        a.cyl(-(w / 2 - r) - math.sin(an) * (r + 0.1), 3.6, f + r - math.cos(an) * (r + 0.1), 0.5, 7, "charcoal", **DS)
    for x in (9.5, 23):
        a.box(x, 1, f - 0.2, 12.4, 12.4, 0.5, "accent", **DS)
        a.box(x, 1, f - 0.4, 11, 11.6, 0.5, "lightgrey", "Metal", **DS)
        for k in range(4):
            a.box(x, 3.2 + k * 2.4, f - 0.68, 11, 0.2, 0.2, "midgrey", "Metal", **DS)
        for s in (-1, 1):
            a.cyl(x + s * 6.4, 0, f - 1.4, 1, 3, "yellow", **D)
        a.ball(x, 14.4, f - 0.6, 1.1, "warm", "Neon", glow=True, **DS)
    window(a, -23.5, 3.6, f, 9, 7, trim="charcoal", bars=1, sill=False); window(a, -3.6, 3.6, f, 6.5, 7, trim="charcoal", sill=False)
    door(a, -13, 1, f, 5.4, 7.6, "accent", "charcoal", arch=False, glassy=True)
    canopy(a, -13, 11, f, 15, 5.5, "charcoal", "accent")
    a.pill(14, h + 2.1, f + 2.4, 47, 8.6, 1.4, "charcoal", **D); a.pill(14, h + 2.6, f + 1.95, 45.4, 7.6, 1.2, "accent", **D)
    a.text(14, h + 3.2, f + 1.46, 39, 6.4, "DELIVERY RUSH HQ", "white", "accent")
    for s in (-1, 1):
        window(a, s * w / 2, 4, 4, 12, 6, side_ry(s), "charcoal", bars=2, sill=False)
    # giant parcel on the roof, and a dish
    x, y, z = 22, h + 2.3, 9
    a.box(x, y, z, 12, 10, 12, "D2A46F", "Cardboard", **D); a.box(x, y - 0.1, z, 2.4, 10.3, 12.3, "accent", **D); a.box(x, y - 0.1, z, 12.3, 10.3, 2.4, "accent", **D)
    for s in (-1, 1):
        a.ell(x + s * 2.3, y + 11.2, z, 4.6, 2.6, 2.2, "accent", rz=s * 24)
    a.cyl(4, y, 12, 0.7, 6, "silver", "Metal", **D); a.ell(4, y + 6.4, 11, 7, 7, 1.8, "white", rx=-35)


# -------------------------------------------------------------------- props
def props():
    a = asset("StreetLamp")                               # swan neck
    a.cyl(0, 0, 0, 1.5, 1.6, "charcoal", "Metal"); a.cyl(0, 1.6, 0, 0.6, 13.4, "charcoal", "Metal")
    a.tube((0, 14.8, 0), (0, 16.6, -1.5), 0.5, "charcoal", "Metal", **DS); a.tube((0, 16.5, -1.3), (0, 16.8, -4.4), 0.5, "charcoal", "Metal", **DS)
    a.ell(0, 16.7, -5.4, 2.0, 1.0, 3.8, "charcoal", "Metal", shadow=False); a.ell(0, 16.42, -5.5, 1.5, 0.8, 2.9, "warm", "Neon", glow=True)

    a = asset("Bench")
    for x in (-2.6, 2.6):
        a.box(x, 0, 0.1, 0.35, 1.7, 1.7, "charcoal", "Metal")
        a.tube((x, 1.6, 0.8), (x, 3.9, 1.25), 0.35, "charcoal", "Metal", **DS)
    a.box(0, 1.7, -0.05, 6.8, 0.3, 1.8, "wood", "WoodPlanks"); a.box(0, 2.6, 0.95, 6.8, 1.3, 0.28, "wood", "WoodPlanks", rx=11, **D)

    # simple stand-ins, used by the previews only: the game grows its own plants on the markers
    def tree(name, blobs, trunk_h=7, trunk="wooddark"):
        t = asset(name)
        t.cyl(0, 0, 0, 1.4, trunk_h, trunk, "Wood")
        for x, y, z, dd, c in blobs:
            t.ball(x, y, z, dd, c, "Grass", foliage=True, collide=False)
    tree("TreeOak", [(0, 11, 0, 11, "leaf"), (3.4, 9.4, 1.6, 7.6, "leafdark"), (-3.2, 9.8, -1.4, 7.8, "leaflight"), (0.6, 14.6, -0.6, 7.2, "leaflight")])
    tree("TreeBirch", [(0, 11, 0, 7.6, "leaflight"), (0.4, 15, 0.2, 6.2, "leaf"), (-0.3, 18, 0, 4.2, "leaflight")], 9, "cream")
    tree("TreeBlossom", [(0, 9.6, 0, 9.4, "blossom"), (3, 8.6, -1.4, 6.4, "pink"), (-2.8, 9.2, 1.4, 6.8, "blossom")], 6.5)
    tree("TreePine", [(0, 6, 0, 9, "leafdark"), (0, 11, 0, 7, "leafdark"), (0, 15.4, 0, 4.6, "leaf")], 4)
    a = asset("Hedge")
    a.box(0, 0, 0, 10, 3, 2.2, "leafdark", "Grass", foliage=True)
    a = asset("Bush")
    a.ball(0, 0.9, 0, 3.6, "leaf", "Grass", foliage=True, collide=False); a.ball(1.5, 0.7, 0.5, 2.6, "leaflight", "Grass", foliage=True, collide=False)

    a = asset("Fence")                                    # boarded garden fence
    a.box(0, 0.3, 0, 11, 3.6, 0.35, "woodlight", "WoodPlanks"); a.cyl(0, 4.0, 0, 0.6, 11, "white", axis="x", **DS)
    a.cyl(-5.5, 0, 0, 0.9, 4.6, "white", **D); a.ball(-5.5, 4.8, 0, 1.2, "white", **DS)

    def sign(name, shape, col, txt):
        s = asset(name)
        s.cyl(0, 0, 0, 0.35, 8 if shape == "circle" else 10.2, "midgrey", "Metal", **D)
        if shape == "circle":
            s.cyl(0, 8, -0.2, 3.6, 0.2, col, axis="z", **D); s.cyl(0, 8, -0.28, 2.9, 0.2, "white", axis="z", **D)
            s.text(0, 7.1, -0.3, 1.8, 1.8, txt, "charcoal", "white", key="static")
        else:
            s.cyl(0, 8.3, -0.12, 4.8, 0.2, "white", axis="z", **D); s.cyl(0, 8.3, -0.2, 4.4, 0.24, col, axis="z", **D)
            s.text(0, 7.2, -0.3, 3.4, 2.2, txt, "white", col, key="static")
    sign("SignSpeed30", "circle", "red", "30"); sign("SignParking", "square", "blue", "P"); sign("SignStop", "square", "red", "STOP")
    a = asset("ParkingBarrier")
    a.rbox(-6, 0, 0, 2, 3.8, 2, 0.6, "yellow", corners="front"); a.cyl(-6, 3.8, 0, 2.2, 0.5, "charcoal", **D)
    for i in range(6):
        a.cyl(-4.3 + i * 2.1, 3.0, -0.2, 0.7, 2.1, "red" if i % 2 == 0 else "white", axis="x")
    a.cyl(8, 0, 0, 0.6, 2.9, "midgrey", "Metal")
    a = asset("Bollard")
    a.cyl(0, 0, 0, 0.9, 3, "charcoal", "Metal"); a.cyl(0, 2.2, 0, 1.0, 0.4, "neonwhite", **DS); a.ball(0, 3, 0, 0.95, "charcoal", "Metal", **DS)
    a = asset("TrafficCone")
    a.box(0, 0, 0, 1.8, 0.25, 1.8, "orange"); a.cyl(0, 0.25, 0, 1.2, 0.8, "orange"); a.cyl(0, 1.05, 0, 0.9, 0.6, "white"); a.cyl(0, 1.65, 0, 0.6, 0.8, "orange")
    a = asset("Bin")
    a.cyl(0, 0, 0, 2, 3, "roofteal", "Metal"); a.cyl(0, 2.7, 0, 2.3, 0.35, "yellow", **DS); a.ell(0, 3.1, 0, 2.2, 1.7, 2.2, "charcoal", "Metal", shadow=False)
    a = asset("PostBox")
    a.cyl(0, 0, 0, 2.3, 0.7, "charcoal"); a.cyl(0, 0.7, 0, 2.0, 4.7, "red"); a.cyl(0, 5.2, 0, 2.5, 0.45, "red", **DS); a.ell(0, 5.7, 0, 2.2, 1.3, 2.2, "red", shadow=False)
    a.box(0, 4.3, -0.95, 1.3, 0.3, 0.3, "black", **DS); a.box(0, 2.6, -0.98, 1.0, 1.2, 0.1, "white", **DS)
    a = asset("Mailbox")
    a.box(0, 0, 0, 0.45, 3.2, 0.45, "white", "Wood", **D); a.cyl(0, 3.6, 0, 1.4, 2.3, "@box", "Metal", axis="z", **D)
    a.slots = dict(box="red")
    a = asset("BusShelter")                               # curved glass-backed shelter
    a.box(0, 0, 0, 16, 0.3, 6, "stone", "Pavement")
    for x in (-7, 0, 7):
        a.cyl(x, 0.3, 2.3, 0.45, 7.2, "charcoal", "Metal"); a.tube((x, 7.4, 2.3), (x, 8.9, 1.3), 0.45, "charcoal", "Metal", **DS)
    a.box(0, 1.2, 2.3, 14, 6.0, 0.2, "pane", "Glass", glass=True, transp=0.4)
    for yc, zc, ln, an in ((8.35, 1.9, 2.0, 52), (9.25, 0.0, 2.8, 13), (9.2, -2.4, 2.5, -14)):     # three-facet curved roof
        a.box(0, yc, zc, 16, 0.35, ln, "accent", rx=an, **D)
    a.cyl(0, 8.95, -3.6, 0.5, 16.1, "white", axis="x", **DS)
    a.cyl(-0.0, 2.1, 1.2, 0.5, 10, "woodlight", "Wood", axis="x"); a.box(0, 1.9, 0.9, 10, 0.35, 1.5, "woodlight", "WoodPlanks")
    a.cyl(8.6, 0, -2.2, 0.35, 9, "midgrey", "Metal", **D); a.cyl(8.6, 9, -2.2, 2.8, 0.3, "accent", axis="z", **DS); a.cyl(8.6, 9, -2.3, 2.0, 0.3, "white", axis="z", **DS)
    a = asset("CafeTable")
    a.cyl(0, 0, 0, 1.8, 0.25, "charcoal", "Metal"); a.cyl(0, 0.2, 0, 0.3, 7.9, "white", "Metal"); a.cyl(0, 2.6, 0, 4, 0.25, "woodlight", "Wood")
    a.ell(0, 7.3, 0, 8.6, 2.6, 8.6, "@accent"); a.ell(0, 7.42, 0, 5.4, 2.52, 5.4, "white", shadow=False)
    a.slots = dict(accent="coral")
    for x in (-3, 3):
        a.cyl(x, 0, 0, 1.7, 1.7, "wood", "Wood"); a.cyl(x * 1.28, 2.7, 0, 1.6, 0.3, "wood", "Wood", axis="x", **DS)
    a = asset("DeliveryBox")
    a.box(0, 0, 0, 2.6, 2.0, 2.6, "woodlight"); a.box(0, -0.02, 0, 0.6, 2.06, 2.64, "sand"); a.box(0, 0.5, -1.32, 1.1, 0.8, 0.06, "white")
    a = asset("Pallet")
    a.box(0, 0.55, 0, 6, 0.35, 6, "woodlight", "WoodPlanks")
    for z in (-2.6, 2.6):
        a.box(0, 0, z, 6, 0.55, 0.6, "wood", "Wood", **DS)
    a.box(-1.2, 0.9, -1, 3, 2.6, 3.2, "D2A46F", "Cardboard"); a.box(1.6, 0.9, 1.2, 2.6, 2.0, 2.8, "wood", "Cardboard"); a.box(-1.0, 3.5, -0.8, 2.2, 1.8, 2.2, "sand", "Cardboard", ry=14)
    a.cyl(1.7, 0.9, -1.7, 2.2, 2.9, "blue", "Metal", **D)
    for name, c in (("ContainerRed", "C75146"), ("ContainerBlue", "4A79B8"), ("ContainerTeal", "3C988F")):
        a = asset(name)
        a.box(0, 0.3, 0, 8.7, 8.8, 23.6, c, "Metal")
        for k in range(5):                                # one rib serves both flanks
            a.box(0, 0.9, -9 + k * 4.5, 9.1, 7.6, 1.6, c, "Metal", **DS)
        for sx in (-1, 1):
            a.cyl(sx * 4.25, 0.35, 0, 0.7, 24, "darkgrey", "Metal", axis="z", **DS); a.cyl(sx * 4.25, 8.95, 0, 0.7, 24, c, "Metal", axis="z", **DS)
            for sz in (-1, 1):
                a.box(sx * 4.2, 0, sz * 11.7, 0.9, 9.35, 0.9, "darkgrey", "Metal", **D)
            a.cyl(sx * 1.4, 0.8, -11.95, 0.3, 8, "silver", "Metal", **DS)
    a = asset("Fountain")
    a.cyl(0, 0, 0, 27, 1.4, "stone", "Limestone"); a.cyl(0, 1.4, 0, 25.6, 0.7, "stonedark", "Limestone"); a.cyl(0, 1.5, 0, 23.4, 0.66, "shallow", "Glass", glass=True, **D)
    a.cyl(0, 0, 0, 6, 3, "stone", "Limestone"); a.cyl(0, 3, 0, 2.6, 3, "stone", "Limestone")
    a.ell(0, 6.2, 0, 12, 3.2, 12, "stone", "Limestone"); a.cyl(0, 6.4, 0, 12.6, 0.8, "stone", "Limestone", **D); a.cyl(0, 6.8, 0, 11, 0.5, "shallow", "Glass", glass=True, **DS)
    a.cyl(0, 6.4, 0, 1.6, 3.6, "stone", "Limestone", **D); a.ell(0, 10.2, 0, 5.4, 1.6, 5.4, "stone", "Limestone"); a.ell(0, 11.4, 0, 1.4, 2.6, 1.4, "foam")
    for q in range(4):
        an = math.radians(45 + q * 90)
        x, z = math.cos(an), math.sin(an)
        a.tube((x * 5.6, 7.0, z * 5.6), (x * 7.6, 2.0, z * 7.6), 0.7, "foam", transp=0.35, **DS)
        a.ell(x * 7.8, 2.2, z * 7.8, 2.8, 0.5, 2.8, "foam", shadow=False)
    a = asset("Gazebo")                                   # bandstand
    a.cyl(0, 0, 0, 26, 0.6, "stone", "Pavement"); a.cyl(0, 0.6, 0, 23.6, 0.7, "woodlight", "WoodPlanks")
    n = 8
    for q in range(n):
        an = math.radians(q * 360 / n + 22.5)
        x, z = math.sin(an) * 10.4, math.cos(an) * 10.4
        a.cyl(x, 1.3, z, 0.9, 9.4, "white")
        if q % 2 == 0 or q == 1 or q == 5:
            b = math.radians((q + 1) * 360 / n + 22.5)
            a.tube((x, 3.9, z), (math.sin(b) * 10.4, 3.9, math.cos(b) * 10.4), 0.45, "white", **DS); a.tube((x, 2.2, z), (math.sin(b) * 10.4, 2.2, math.cos(b) * 10.4), 0.3, "white", **DS)
    a.cyl(0, 10.7, 0, 25.4, 0.8, "white", **D)
    for y, dd, hh in ((11.5, 25, 1.4), (12.9, 20.6, 1.4), (14.3, 15.6, 1.4), (15.7, 10.4, 1.3)):
        a.cyl(0, y, 0, dd, hh, "terracotta" if hh and int(y) % 2 else "D27A5A", "RoofShingles", **D)
    a.ell(0, 17, 0, 6.4, 4.4, 6.4, "terracotta"); a.ball(0, 19.6, 0, 1.2, "yellow", "Metal", **DS)
    a = asset("Billboard")
    for x in (-9, 9):
        a.cyl(x, 0, 0.6, 1.2, 14, "charcoal", "Metal"); a.tube((x, 0, 6), (x, 12, 1.2), 0.6, "charcoal", "Metal", **D)
        a.cyl(x, 22.6, -1.4, 0.35, 3.6, "charcoal", "Metal", axis="z", **DS); a.ell(x, 22.5, -3.2, 2.4, 0.9, 1.4, "warm", "Neon", glow=True)
    a.box(0, 9, 0.2, 30, 13, 0.8, "white"); a.cyl(0, 22, 0.2, 1.0, 30.6, "charcoal", "Metal", axis="x", **DS); a.cyl(0, 9, 0.2, 1.0, 30.6, "charcoal", "Metal", axis="x", **DS)
    for x in (-15, 15):
        a.cyl(x, 9, 0.2, 1.0, 13, "charcoal", "Metal", **DS)
    a.text(0, 9.6, -0.35, 28.6, 11.8, "DRIVE FAST. TIP FASTER.", "white", "purple")

    # new pieces that fill squares, parks and yards
    a = asset("FlowerBed", rim="stone")                   # round island bed
    a.cyl(0, 0, 0, 11, 1.1, "@rim", "Limestone"); a.cyl(0, 0.9, 0, 10, 0.4, "soil", "Ground", **DS)
    for q in range(5):
        an = math.radians(q * 72)
        a.ell(math.sin(an) * 3.2, 1.7, math.cos(an) * 3.2, 3.8, 2.0, 3.8, ("petalpink", "petalyellow", "petalwhite", "petalviolet", "coral")[q], shadow=False)
    a.ell(0, 2.4, 0, 5, 3.4, 5, "leaf", "Grass")
    a = asset("Planter")                                  # long rounded trough
    a.box(0, 0, 0, 7, 1.7, 2.4, "@tub", "Concrete"); a.slots = dict(tub="stone")
    for s in (-1, 1):
        a.cyl(s * 3.5, 0, 0, 2.4, 1.68, "@tub", "Concrete", **D); a.ell(s * 2.6, 2.1, 0, 4.4, 2.4, 2.6, "leaf" if s < 0 else "leaflight", "Grass")
        a.ell(s * 1.2, 2.7, -0.4, 2, 1.4, 1.8, "petalpink" if s < 0 else "petalwhite", shadow=False)
    a = asset("MarketStall", accent="red")
    a.box(0, 0, 0, 10, 2.8, 4.4, "woodlight", "WoodPlanks"); a.box(0, 2.8, -0.3, 10.8, 0.3, 5.4, "wood", "WoodPlanks", **D)
    for x in (-4.8, 4.8):
        a.cyl(x, 0, -2.6, 0.4, 8, "white", **D); a.cyl(x, 0, 2.4, 0.4, 9.6, "white", **D)
    scallop_awning(a, 0, 7.8, 2.6, 11.4, 5.8, "@accent", "white", 5)
    for t, c in enumerate(("red", "orange", "leaflight", "petalyellow")):
        a.ell(-3.6 + t * 2.4, 3.3, -0.6, 2.2, 1.2, 3, c, shadow=False)
    a = asset("Dumpster")
    a.box(0, 0.5, 0, 7, 3.6, 4, "roofteal", "Metal"); a.cyl(0, 4.2, 0.4, 1.2, 7.2, "charcoal", axis="x", **DS); a.box(0, 4.1, -0.4, 7.2, 0.4, 3.6, "charcoal", rx=-10, **DS)


def parked(name, color, van=False):
    """Previews only: the server stands real car models on the markers."""
    a = asset(name, "ParkedCars")
    a.box(0, 1.0, 0, 6.4, 2.6, 14.6, color); a.box(0, 3.6, 0.8, 5.6, 3 if van else 1.9, 11 if van else 7.6, color if van else "panedark")
    for s in (-1, 1):
        for z in (-4.5, 4.5):
            a.cyl(s * 2.75, 1.25, z, 2.5, 1.2, "rubber", axis="x")


def build():
    restaurants(); shops(); houses(); offices(); warehouses(); specials(); props()
    parked("ParkedCoral", "coral"); parked("ParkedNavy", "navy"); parked("ParkedCream", "cream"); parked("ParkedVan", "white", True)
    return LIB
