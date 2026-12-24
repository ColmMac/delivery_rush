"""Shops, landmarks and working buildings of the town. Fronts face -Z, origin at ground centre.

Glass fronts are really see-through, with a lit room behind, so streets look alive after dark.
"""
import math
from dsl import Asset
from homes import D, DS, W, side_ry, walls, window, plain, door, garage, lamp, post, column, chimney, rail, lights, wreath, ac_unit

LIB = None
CLEAR = dict(collide=False, shadow=False, transp=0.62, name="ShopGlass")


def asset(name, category, **slots):
    a = Asset(name, category)
    a.slots = slots
    LIB[name] = a
    return a


def shopfront(a, x, y, f, w, h, frame="ink", depth=6.5, room="oat", bays=3, doorway=None, goods=True, skirt="@accent", floor="timberpale", kick=1.6):
    """A glazed front with a lit room behind it. The wall behind must be left open for `depth` studs."""
    back = f + depth
    a.box(x, y - 0.1, f + depth / 2, w, 0.2, depth, floor, "WoodPlanks")
    a.box(x, y, back + 0.2, w, h, 0.4, room, "SmoothPlastic", **D)
    a.box(x, y + h - 0.35, f + depth * 0.55, w - 1.5, 0.2, 0.9, "warm", "Neon", glow=True, **DS)
    if goods:
        for k in range(2):
            a.box(x, y + 1.6 + k * 2.4, back - 0.5, w - 3, 0.2, 1.2, "timber", "Wood", **DS)
        n = max(3, round(w / 5))
        for k in range(n):
            c = ("enamel", "mustard", "bluesteel", "forest", "bone", "timber")[(k * 5 + len(a.name)) % 6]
            a.box(x - w / 2 + 2.6 + k * (w - 5.2) / (n - 1), y + 1.8 + (k % 2) * 2.4, back - 0.6, 1.9, 1.3 + (k % 3) * 0.3, 0.9, c, **DS)
    a.box(x, y + kick, f, w, h - kick, 0.16, "fog", "Glass", **CLEAR)
    a.box(x, y, f - 0.05, w, kick, 0.5, skirt, "WoodPlanks", **DS)
    for k in range(bays + 1):
        a.box(x - w / 2 + k * w / bays, y, f - 0.12, 0.45, h, 0.6, frame, "Metal", **DS)
    a.box(x, y + h - 0.45, f - 0.12, w + 0.4, 0.5, 0.65, frame, "Metal", **DS); a.box(x, y + h * 0.78, f - 0.12, w, 0.25, 0.45, frame, "Metal", **DS)
    a.box(x, y + kick, f - 0.16, w, 0.3, 0.7, frame, "Metal", **DS)
    if doorway is not None:
        door(a, doorway, y, f - 0.15, 4.4, h * 0.76, frame, frame, glass=True, step=False)


def awning(a, x, y, f, w, depth=4.6, drop=2.2, c1="@accent", c2="trim", n=9):
    """Striped canvas on a frame, with a straight valance."""
    an, ln, s = math.atan2(drop, depth), math.hypot(drop, depth), w / n
    for i in range(n):
        col, cx = (c1, c2)[i % 2], x - w / 2 + s * (i + 0.5)
        a.box(cx, y + drop / 2 - 0.1, f - depth / 2, s, 0.18, ln, col, "Fabric", rx=-math.degrees(an), **D)
        a.box(cx, y - 0.9, f - depth, s, 1.0, 0.14, col, "Fabric", **DS)
    for t in (-1, 1):
        a.tube((x + t * (w / 2 - 0.2), y + 0.2, f - 0.2), (x + t * (w / 2 - 0.2), y - 0.1, f - depth), 0.22, "edge", "Metal", **DS)


def flat_roof(a, w, d, h, col="@wall", mat="Brick", p=1.8, x=0, z=0, cap="slabgrey", units=1):
    a.box(x, h, z, w - 1.6, 0.4, d - 1.6, "gravel", "Slate"); a.box(x, h + 0.4, z, w - 1.8, 0.18, d - 1.8, "snow", "Snow", **W)
    for s in (-1, 1):
        a.box(x + s * (w / 2 - 0.5), h, z, 1, p, d, col, mat); a.box(x, h, z + s * (d / 2 - 0.5), w, p, 1, col, mat)
        a.box(x + s * (w / 2 - 0.5), h + p, z, 1.5, 0.35, d + 0.5, cap, "Concrete", **D); a.box(x, h + p, z + s * (d / 2 - 0.5), w + 0.5, 0.34, 1.5, cap, "Concrete", **D)
        a.box(x + s * (w / 2 - 0.5), h + p + 0.35, z, 1.2, 0.16, d + 0.2, "snow", "Snow", **W); a.box(x, h + p + 0.35, z + s * (d / 2 - 0.5), w + 0.2, 0.17, 1.2, "snow", "Snow", **W)
    for k in range(units):
        ux, uz = x + (-0.24 + k * 0.46) * w, z + d * 0.18
        a.box(ux, h + 0.4, uz, 5, 2.6, 4, "ash", "Metal", **D); a.cyl(ux, h + 3.0, uz, 3, 0.2, "edge", "Metal", **DS); a.box(ux, h + 0.9, uz - 2.05, 4.2, 1.6, 0.1, "midgrey", "Metal", **DS)


def sash(a, x, y, f, w, h, arch=False, lintel="slabgrey"):
    """Tall upstairs window in a brick front."""
    a.box(x, y, f - 0.02, w, h, 0.3, "panelow", "Glass", glass=True, **DS)
    if arch:
        a.cyl(x, y + h, f + 0.02, w + 1.1, 0.5, lintel, "Concrete", axis="z", **DS); a.cyl(x, y + h, f - 0.02, w, 0.52, "panelow", "Glass", axis="z", glass=True, **DS)
    else:
        a.box(x, y + h, f - 0.15, w + 1.4, 0.9, 0.7, lintel, "Concrete", **DS)
    a.box(x, y - 0.5, f - 0.3, w + 1.2, 0.5, 1.0, lintel, "Concrete", **DS); a.box(x, y + h * 0.5 - 0.15, f - 0.2, w, 0.35, 0.3, "@trim", **DS)
    for t in (-1, 1):
        a.box(x + t * (w / 2 - 0.12), y, f - 0.2, 0.3, h, 0.3, "@trim", **DS)
    a.box(x, y, f - 0.2, 0.2, h, 0.24, "@trim", **DS)


def storefronts():
    """Brick rows for the main street, 36 wide so that neighbours touch."""
    for name, h, arch, style, slots in (("StoreBrick", 27, True, "corbel", dict(wall="redbrick", trim="bone", accent="forest")),
                                        ("StorePainted", 24.5, False, "cornice", dict(wall="palebrick", trim="trim", accent="wine")),
                                        ("StoreTall", 31, False, "pediment", dict(wall="oldbrick", trim="oat", accent="bluesteel")),
                                        ("StoreLow", 17, False, "false", dict(wall="tanbrick", trim="trim", accent="enamelgreen"))):
        a = asset(name, "Shops", **slots)
        w, d, dep = 36, 44, 6.5
        f = -d / 2
        a.box(0, 0, 0, w, 0.7, d, "slabgrey", "Concrete")
        a.box(0, 0.7, dep / 2, w, h - 0.7, d - dep, "@wall", "Brick")                              # behind the shop window
        a.box(0, 12.2, f + dep / 2, w, h - 12.2, dep, "@wall", "Brick")
        for s in (-1, 1):
            a.box(s * (w / 2 - 1.1), 0.7, f + dep / 2 - 0.2, 2.2, 11.6, dep + 0.4, "@wall", "Brick"); a.box(s * (w / 2 - 1.1), 0.7, f - 0.5, 2.6, 1.4, 0.7, "slabgrey", "Concrete", **DS)
        shopfront(a, 0, 0.7, f + 0.3, w - 4.4, 10.4, "@trim" if style == "false" else "ink", dep - 0.4, doorway=0, bays=3)
        a.box(0, 11.0, f - 0.25, w - 2, 2.6, 0.7, "@accent", **DS); a.box(0, 13.6, f - 0.5, w - 1.4, 0.4, 1.3, "@trim", **DS); a.box(0, 10.8, f - 0.35, w - 2, 0.25, 0.8, "@trim", **DS)
        a.text(0, 11.15, f - 0.62, w - 6, 2.2, "SHOP", "trim", "@accent")
        if style == "false":                              # single storey behind a tall flat front
            a.box(0, h, f + 0.9, 20, 3.6, 1.6, "@wall", "Brick"); a.box(0, h + 3.6, f + 0.8, 21, 0.6, 2.4, "@trim", **D)
            for s in (-1, 1):
                a.box(s * 14, h + 1.8, f + 0.8, 8.4, 0.5, 2.2, "@trim", **D)
            awning(a, 0, 9.2, f - 0.4, w - 5)
        else:
            for x in (-11.4, 0, 11.4):
                sash(a, x, 16.4, f, 4.6, 6.0 if h < 30 else 6.6, arch)
            if h > 30:
                a.box(0, 25.2, f - 0.2, w, 0.7, 0.7, "@trim", **DS)
            if style == "corbel":
                for k in range(12):
                    a.box(-w / 2 + 1.5 + k * (w - 3) / 11, h - 1.6, f - 0.3, 1.2, 1.6, 0.9, "@wall", "Brick", **DS)
            else:
                a.box(0, h - 1.4, f - 0.6, w, 1.2, 1.6, "@trim", **D)
                for k in range(8):
                    a.box(-w / 2 + 1.4 + k * (w - 2.8) / 7, h - 2.6, f - 0.5, 0.7, 1.4, 1.2, "@trim", **DS)
            if style == "pediment":
                a.box(0, h + 1.8, f + 0.7, 14, 2.6, 1.4, "@wall", "Brick", **D); a.box(0, h + 4.4, f + 0.6, 15, 0.6, 2.2, "@trim", **D)
                a.text(0, h + 2.1, f - 0.1, 9, 1.9, "1908", "@trim", "@wall", key="static", mat="Brick")
            if name == "StorePainted":
                awning(a, 0, 9.4, f - 0.4, w - 5)
        flat_roof(a, w - 0.1, d, h)
        for x in (-10, 10):                               # back door and windows
            plain(a, x, 5, -f, 4, 4.6, 180)
        door(a, 0, 0.7, -f, ry=180, col="garage", lite=False)
        if h > 20:
            for x in (-10, 0, 10):
                plain(a, x, 16.4, -f, 3.6, 5, 180)
        for s in (-1, 1):
            a.box(s * (w / 2 - 4.6), 9.0, f - 1.0, 0.3, 0.3, 2.0, "edge", "Metal", **DS); a.box(s * (w / 2 - 4.6), 8.2, f - 1.9, 0.9, 0.9, 0.9, "warm", "Neon", glow=True, **DS)
        lights(a, -w / 2 + 1, 14.2, w / 2 - 1, 14.2, f - 1.2, 3.0)


def diner():
    """All glass at the front, brick behind, booths and menu boards inside, a round star badge on the roof."""
    a = asset("Diner", "Restaurants", accent="enamel", band="enamelgreen")
    w, d, h = 64, 38, 14
    f = -d / 2
    a.box(0, 0, -2, w + 6, 0.7, d + 10, "slabgrey", "Concrete")
    a.box(0, 0.7, 0, w, 0.15, d, "bone", "Marble")
    for z, c in ((-f - 0.6, "tanbrick"),):
        a.box(0, 0.7, z, w, h, 1.2, c, "Brick")
    a.box(w / 2 - 0.6, 0.7, 6, 1.2, h, d - 12, "tanbrick", "Brick"); a.box(-w / 2 + 0.6, 0.7, 10, 1.2, h, d - 20, "tanbrick", "Brick")
    # glass front and corners
    a.box(0, 0.9, f + 0.3, w, h - 1.6, 0.16, "fog", "Glass", **CLEAR)
    a.box(-w / 2 + 0.3, 0.9, f + 9.6, 0.16, h - 1.6, 18, "fog", "Glass", **CLEAR); a.box(w / 2 - 0.3, 0.9, f + 6, 0.16, h - 1.6, 11, "fog", "Glass", **CLEAR)
    for x in (-32, -21.4, -10.7, 0, 10.7, 21.4, 32):
        a.box(x, 0.7, f + 0.2, 0.6, h - 1, 0.7, "ink", "Metal")
    for z in (f + 9.6, f + 18.6):
        a.box(-w / 2 + 0.3, 0.7, z, 0.6, h - 1, 0.6, "ink", "Metal", **D)
    a.box(0, 10.4, f + 0.1, w, 0.45, 0.7, "ink", "Metal", **DS)
    for k in range(3):
        a.box(0, 0.9 + k * 0.75, f - 0.05, w + 0.2, 0.4, 0.5, "@accent", **DS)
    door(a, 16, 0.85, f, 5.4, 9.2, "ink", "ink", glass=True, step=False, pair=True)
    # inside
    a.box(4, 0.8, 9.5, 40, 3.6, 2.4, "@accent", "SmoothPlastic"); a.box(4, 4.4, 9.4, 41, 0.35, 3.4, "bone", "Marble", **D)
    for k in range(4):
        a.box(-13 + k * 11.4, 9.2, -f - 1.4, 9.6, 3.4, 0.3, "@band", **DS); a.box(-13 + k * 11.4, 10.2, -f - 1.6, 7.6, 0.25, 0.2, "bone", **DS); a.box(-13 + k * 11.4, 11.2, -f - 1.6, 7.6, 0.25, 0.2, "bone", **DS)
        a.cyl(-14 + k * 11, 10.6, -3, 2.6, 1.0, "bone", "Metal", **DS); a.cyl(-14 + k * 11, 10.4, -3, 1.9, 0.25, "warm", "Neon", glow=True, **DS); a.cyl(-14 + k * 11, 11.6, -3, 0.18, 2.6, "ink", "Metal", **DS)
        a.cyl(-10 + k * 9.4, 0.8, 5.8, 0.5, 2.6, "silver", "Metal", **D); a.cyl(-10 + k * 9.4, 3.3, 5.8, 2.2, 0.5, "@accent", **D)
    for z in (-13, -5, 3):                                # booths
        a.box(-27.6, 0.8, z, 6.6, 4.6, 1.2, "@accent", "Fabric"); a.box(-27.6, 0.8, z + 1.3, 6.6, 2.0, 1.6, "@accent", "Fabric", **D)
        a.box(-27.6, 3.2, z + 4, 6.2, 0.3, 2.6, "bone", **D)
    a.box(0, h - 0.5, 0, w - 2, 0.3, d - 2, "bone", **DS)
    # roof edge: green over red with a line of light, on slanted struts
    a.box(0, h - 0.2, -2.4, w + 6, 2.3, d + 6, "@band"); a.box(0, h + 0.7, -2.4, w + 6.3, 0.3, d + 6.3, "warm", "Neon", glow=True, **DS); a.box(0, h + 1.9, -2.4, w + 6.4, 0.5, d + 6.4, "@accent", **D)
    a.box(0, h + 2.4, -2.4, w + 5.2, 0.2, d + 5.2, "snow", "Snow", **W)
    for s in (-1, 1):
        x = s * (w / 2 + 1.6)
        a.box(x, 0.7, f - 3.4, 1.2, h - 0.8, 1.2, "ink", "Metal"); a.box(x, 0.7, f - 3.4, 1.7, 3.2, 1.7, "@accent", "Metal", **D)
        a.tube((x, 9.4, f - 3.4), (x - s * 5, h - 0.4, f - 3.4), 0.7, "ink", "Metal", **DS); a.tube((x, 9.4, f - 3.4), (x, h - 0.4, f + 1.4), 0.7, "ink", "Metal", **DS)
    # sign and badge
    a.box(7, h + 2.4, f - 1.2, 58, 9.4, 1.6, "ink", "Metal"); a.box(7, h + 11.8, f - 1.2, 59, 0.6, 2.2, "@band", "Metal", **D)
    a.text(8, h + 3.6, f - 2.1, 50, 7, "DINER", "bone", "ink")
    x, y, z = -26, h + 8, f - 2.2
    a.cyl(x, y, z, 15.6, 1.6, "ink", "Metal", axis="z", **D); a.cyl(x, y, z - 0.3, 14, 1.6, "@accent", axis="z", **D)
    a.box(x, y - 5, z - 1.15, 0.7, 10, 0.25, "warm", "Neon", glow=True, **DS)
    for an, ln in ((90, 10), (45, 7), (-45, 7)):
        a.box(x, y - ln / 2, z - 1.15, 0.7, ln, 0.25, "warm", "Neon", rz=an, glow=True, **DS)
    ac_unit(a, w / 2 + 5, 14)


def fuel():
    """Long lit canopy over two rows of pumps, a glass-fronted store behind, and a price sign."""
    a = asset("FuelStation", "Shops", accent="enamel")
    # store, at the back
    w, d, h, z0 = 56, 26, 12.4, 27
    f = z0 - d / 2
    a.box(0, 0, z0 - 1.5, w + 4, 0.6, d + 6, "slabgrey", "Concrete")
    a.box(0, 0.6, z0 + 4, w, h, d - 8, "oat", "Plaster"); a.box(0, 10.6, z0, w, 2.4, d, "oat", "Plaster")
    for s in (-1, 1):
        a.box(s * (w / 2 - 3), 0.6, f + 4, 6, 10.4, 8, "oat", "Plaster")
    shopfront(a, 0, 0.6, f + 0.4, w - 12, 9.6, "ink", 7.4, room="fog", bays=5, doorway=4.4, skirt="ash", floor="bone", kick=1.2)
    a.box(0, h - 0.8, f - 0.4, w + 1.6, 2.2, 1.6, "@accent", **D); a.box(0, h + 1.4, z0, w + 1.6, 0.5, d + 1.6, "trim", **D); a.box(0, h + 1.9, z0, w + 0.8, 0.18, d + 0.8, "snow", "Snow", **W)
    a.box(0, 9.8, f - 2, w - 8, 0.5, 4.6, "ink", "Metal", **D)
    a.box(0, h + 0.6, f - 0.9, 40, 4.4, 1.2, "@accent"); a.text(0, h + 1.1, f - 1.7, 36, 3.4, "FUEL", "trim", "@accent")
    a.box(-14, 0.6, f - 2.2, 4.6, 4.8, 2.4, "trim", "Metal"); a.text(-14, 2.4, f - 3.55, 3.6, 2.0, "ICE", "bluesteel", "trim", key="static")
    a.box(14, 0.6, f - 1.8, 5, 5.6, 1.8, "enamel", "Metal"); a.box(14, 1.4, f - 2.75, 4.2, 4.0, 0.1, "bone", **DS)
    a.cyl(20, 0.6, f - 2, 2.2, 3.4, "forest", "Metal"); a.box(-19.5, 0.6, f - 1.6, 1.9, 5.4, 1.6, "mustard", "Metal")
    # canopy
    cw, cd, y, cz = 104, 34, 17, -16
    a.box(0, y, cz, cw, 2.8, cd, "@accent"); a.box(0, y - 0.15, cz, cw - 1, 0.2, cd - 1, "trim", **DS); a.box(0, y + 1.7, cz, cw + 0.3, 0.45, cd + 0.3, "trim", **DS)
    a.box(0, y + 2.8, cz, cw - 1.2, 0.2, cd - 1.2, "snow", "Snow", **W)
    for x in (-39, -13, 13, 39):
        a.box(x, 0, cz, 2.0, y, 2.0, "trim", "Metal"); a.box(x, 0.4, cz, 2.6, 3.4, 2.6, "timberdark", "Metal", **D)
        for z in (-9, 9):
            a.box(x, y - 0.3, cz + z, 11, 0.2, 2.2, "neonwhite", "Neon", glow=True, **DS)
        # island: two pumps back to back, bollards at the ends
        a.box(x, 0, cz, 5, 0.6, 24, "concrete", "Concrete")
        for z in (-7.4, 7.4):
            a.box(x, 0.6, cz + z, 2.8, 6.0, 3.6, "bone", "Metal"); a.box(x, 6.6, cz + z, 3.2, 1.4, 4.0, "@accent", "Metal"); a.box(x, 0.6, cz + z, 3.0, 1.2, 3.8, "ink", "Metal", **D)
            for s in (-1, 1):
                a.box(x + s * 1.45, 4.4, cz + z, 0.12, 1.5, 2.2, "ink", "Glass", **DS); a.box(x + s * 1.5, 2.2, cz + z, 0.12, 1.4, 2.4, "ash", **DS)
                a.box(x + s * 1.6, 3.0, cz + z + 1.5, 0.4, 1.6, 0.5, "ink", **DS)
        for z in (-13.2, 13.2):
            for s in (-1, 1):
                a.cyl(x + s * 1.8, 0, cz + z, 0.9, 3.6, "yellow", "Metal", **D)
    a = asset("FuelSign", "Shops", accent="enamel")       # tall price sign, read from both sides
    a.box(0, 0, 0, 15, 5, 4, "redbrick", "Brick"); a.box(0, 5, 0, 15.8, 0.6, 4.8, "slabgrey", "Concrete", **D)
    for x in (-4.6, 4.6):
        a.cyl(x, 5, 0, 1.5, 13, "ink", "Metal")
    a.box(0, 17, 0, 17, 21, 2.2, "ink", "Metal"); a.box(0, 31.4, 0, 17.6, 8, 2.8, "@accent", "Metal", **D); a.box(0, 39.4, 0, 18, 0.5, 3.2, "ink", "Metal", **DS)
    for ry in (0, 180):
        s = Asset("s")
        s.text(0, 32, -1.5, 16.4, 6.6, "FUEL", "trim", "@accent")
        for k, (n, p, c) in enumerate((("DIESEL", "3.89", "7FD8A0"), ("PLUS", "3.79", "F0713C"), ("REGULAR", "3.49", "F0713C"))):
            s.box(0, 17.6 + k * 4.5, -1.15, 15.8, 4.0, 0.2, "black", **DS); s.text(-4.4, 18.6 + k * 4.5, -1.3, 6.2, 1.8, n, "bone", "black", key="static"); s.text(3.6, 17.9 + k * 4.5, -1.3, 7.6, 3.2, p, c, "black", key="static")
        a.add(s, 0, 0, 0, ry)


def church():
    """Square tower in the middle of the front, louvred belfry, timber porch, red doors."""
    a = asset("Church", "Offices", wall="trim", roof="shinglegreen", door="enamel")
    w, d, h, y0 = 40, 66, 17, 1.0
    f = -d / 2 + 8
    walls(a, w, h, d - 8, kind="batten", y=y0, z=4)
    a.pitched(0, y0 + h, 4, d - 8, 17, w, along="z", trim="timber", over=2.4, side=1.8)
    a.box(0, y0, 4, w + 0.4, 2.6, d - 7.6, "slabgrey", "Limestone", **DS)
    for s in (-1, 1):
        for z in (-14, -1, 12, 25):
            window(a, s * w / 2, 5, z, 4.4, 9.4, side_ry(s), "timber", rows=3, head=False)
        window(a, s * 14, 5.4, f, 6, 10, trim="timber", cols=2, rows=3, head=False)
        a.box(s * 14, 16.2, f - 1.4, 10.4, 0.5, 3.6, "@roof", "RoofShingles", rx=-14, **D); a.box(s * 14, 16.6, f - 1.4, 9.8, 0.2, 3.2, "snow", "Snow", rx=-14, **W)
        for x in (10, 18):
            a.tube((s * x, 13.6, f - 0.2), (s * x, 16, f - 2.8), 0.5, "timber", "Wood", **DS)
    # tower
    tz, tw = f - 1.5, 15
    walls(a, tw, 34, 13, kind="batten", y=y0, z=tz)
    a.box(0, y0, tz, tw + 0.4, 2.6, 13.4, "slabgrey", "Limestone", **DS)
    a.box(0, 34.6, tz, tw + 2.4, 0.8, 15.4, "trim", **D); a.box(0, 35.4, tz, tw + 1.4, 0.5, 14.4, "timber", **D)
    a.box(0, 35.9, tz, 11.6, 11, 10.6, "trim")
    for s in (-1, 1):
        for t in (-1, 1):
            a.box(s * 5.6, 35.9, tz + t * 5.1, 1.2, 11, 1.2, "timber", **DS)
    for k in range(8):
        a.box(0, 37.4 + k * 1.05, tz, 7.4, 0.55, 11.1, "bone", **DS); a.box(0, 37.4 + k * 1.05, tz, 12.1, 0.55, 6.6, "bone", **DS)
    a.box(0, 37, tz, 7.8, 8.8, 10.8, "ash", **DS); a.box(0, 37, tz, 11.8, 8.8, 7, "ash", **DS)
    a.hipped(0, 47.6, tz, 14.6, 4.6, 14.6, "@roof"); a.box(0, 51, tz, 5.4, 3.4, 5.4, "@roof", **D); a.hipped(0, 54.6, tz, 7, 10, 7, "@roof")
    a.box(0, 64, tz, 0.5, 5, 0.5, "mustard", "Metal", **D); a.box(0, 66.4, tz, 2.6, 0.5, 0.5, "mustard", "Metal", **D)
    ff = tz - 6.5
    a.box(0, 29.4, ff - 0.3, 13.6, 4.0, 0.5, "ink", **DS); a.text(0, 31.3, ff - 0.65, 12.6, 1.7, "PINEBROOK", "bone", "ink", key="static", font="Merriweather"); a.text(0, 29.7, ff - 0.65, 12.6, 1.4, "COMMUNITY CHURCH", "mustard", "ink", key="static", font="Merriweather")
    a.box(0, 17.4, ff - 0.3, 1.0, 10.4, 0.5, "timber", "Wood", **DS); a.box(0, 23.6, ff - 0.3, 6, 1.0, 0.5, "timber", "Wood", **DS)
    # porch
    a.box(0, 0, ff - 4.6, 20, 1, 10, "slabgrey", "Concrete")
    door(a, 0, y0, ff, 7, 9, "@door", "timber", step=False, pair=True)
    for s in (-1, 1):
        post(a, s * 7.8, 1, ff - 7.6, 9.4)
        a.tube((s * 7.8, 7.6, ff - 7.6), (s * 4.2, 11, ff - 7.6), 0.8, "timber", "Wood", **D); lamp(a, s * 5.4, 7, ff)
        a.tube((s * 5, 11.4, ff - 7.8), (0, 15, ff - 7.8), 0.7, "timber", "Wood", **DS)
    a.box(0, 10.6, ff - 7.6, 19, 1.0, 1.2, "timber", "Wood", **D); a.box(0, 11.6, ff - 7.6, 0.9, 5, 0.9, "timber", "Wood", **D)
    a.pitched(0, 11.4, ff - 4, 9.6, 6.2, 18, along="z", trim="timber", over=1.2, side=1.0, open_=True)
    wreath(a, 0, 13.4, ff - 9.4, 1.2)
    a = asset("ChurchSign", "Roadside")
    for x in (-8.6, 8.6):
        a.box(x, 0, 0, 2, 9.6, 2, "timber", "Wood")
    a.box(0, 2.6, 0, 16, 6.4, 1.2, "enamelgreen"); a.box(0, 9, 0, 19.4, 0.6, 2.2, "enamelgreen", **D); a.box(0, 9.6, 0, 18.8, 0.2, 1.8, "snow", "Snow", **W)
    for ry in (0, 180):
        s = Asset("s")
        s.text(0, 6.2, -0.7, 14.6, 2.4, "PINEBROOK", "bone", "enamelgreen", key="static", font="Merriweather"); s.text(0, 4.6, -0.7, 14.6, 1.6, "COMMUNITY CHURCH", "bone", "enamelgreen", key="static", font="Merriweather")
        s.text(0, 3.0, -0.7, 14.6, 1.3, "SUNDAY 10 AM · ALL WELCOME", "mustard", "enamelgreen", key="static")
        a.add(s, 0, 0, 0, ry)


def civic():
    # town hall: brick, stone columns, clock tower
    a = asset("TownHall", "Offices", wall="redbrick", roof="shingle")
    w, d, h, y0 = 78, 46, 27, 2.4
    f = -d / 2
    a.box(0, 0, 0, w + 1, y0, d + 1, "slabgrey", "Limestone"); a.box(0, y0, 0, w, h, d, "@wall", "Brick")
    a.box(0, y0 + 12.4, 0, w + 0.5, 0.9, d + 0.5, "bone", "Limestone", **DS); a.box(0, y0 + h - 1.4, 0, w + 1.4, 1.6, d + 1.4, "bone", "Limestone", **D)
    a.hipped(0, y0 + h + 1.3, 0, w + 3, 10, d + 3)
    for s in (-1, 1):
        for t in (-1, 1):
            for k in range(7):
                a.box(s * (w / 2 - 0.9), y0 + 0.6 + k * 3.6, t * (d / 2 - 0.9), 2.3 + (k % 2) * 0.9, 2.0, 2.3 + (k % 2) * 0.9, "bone", "Limestone", **DS)
        for x in (18, 25, 32):
            window(a, s * x, y0 + 3.2, f, 3.8, 6.4, trim="bone", rows=3); window(a, s * x, y0 + 15.8, f, 3.8, 6.4, trim="bone", rows=3)
        for z in (-13, 0, 13):
            for y in (3.2, 15.8):
                plain(a, s * w / 2, y0 + y, z, 4, 6.2, side_ry(s), "bone")
    for x in (-28, -14, 0, 14, 28):
        for y in (3.2, 15.8):
            plain(a, x, y0 + y, -f, 4, 6.2, 180, "bone")
    a.box(0, 0, f - 5, 32, y0, 11, "slabgrey", "Limestone")
    for k in range(4):
        a.box(0, 0, f - 11 - k * 1.3, 26, y0 * (4 - k) / 5, 1.4, "concrete", "Limestone")
    for x in (-13, -4.6, 4.6, 13):
        column(a, x, y0, f - 8.6, 21, 2.2, "bone")
    a.box(0, y0 + 21, f - 5, 32, 2.6, 11, "bone", "Limestone", **D); a.text(0, y0 + 21.4, f - 10.75, 26, 1.9, "PINEBROOK TOWN HALL", "ink", "bone", key="static", font="Merriweather", mat="Limestone")
    a.pitched(0, y0 + 23.6, f - 2, 16, 6.6, 31, wall="bone", wallmat="Limestone", trim="bone", over=1.4, side=1, along="z")
    door(a, 0, y0, f, 7, 10, "timberdark", "bone", step=False, pair=True)
    for x in (-9, 9):
        window(a, x, y0 + 3, f, 3.6, 7, trim="bone", rows=3)
    for x in (-9, 0, 9):
        window(a, x, y0 + 15.4, f, 3.6, 5, trim="bone")
    y = y0 + h + 7
    a.box(0, y, 0, 13, 13, 13, "@wall", "Brick", **D); a.box(0, y + 13, 0, 14.6, 1, 14.6, "bone", "Limestone", **D)
    a.box(0, y + 14, 0, 11.6, 10, 11.6, "bone", "Limestone", **D); a.box(0, y + 24, 0, 13.4, 1, 13.4, "bone", "Limestone", **D); a.hipped(0, y + 25.6, 0, 13.4, 12, 13.4)
    for ry in (0, 90, 180, 270):
        s = Asset("clock")
        s.cyl(0, y + 19, -5.8, 7.6, 0.5, "ink", "Metal", axis="z", **DS); s.cyl(0, y + 19, -5.95, 6.8, 0.5, "FFF3D6", "Neon", axis="z", glow=True, **DS)
        s.box(0, y + 18.9, -6.25, 0.35, 2.7, 0.12, "ink", **DS); s.box(0.9, y + 18.6, -6.25, 1.9, 0.35, 0.12, "ink", **DS)
        a.add(s, 0, 0, 0, ry)
    a.cyl(0, y + 37, 0, 0.35, 7, "mustard", "Metal", **D)
    wreath(a, 0, y0 + 13.4, f - 0.8, 1.5)

    # bank: pale stone with a deep doorway
    a = asset("Bank", "Offices", wall="bone")
    w, d, h = 48, 42, 23
    f = -d / 2
    a.box(0, 0, 0, w + 1, 2, d + 1, "slabgrey", "Limestone"); a.box(0, 2, 0, w, h - 2, d, "@wall", "Limestone")
    for x in (-21, -12, 12, 21):
        a.box(x, 2, f - 0.4, 3, h - 5, 1.4, "trim", "Limestone", **D); a.box(x, 2, f - 0.5, 3.8, 1.2, 1.9, "slabgrey", "Limestone", **DS); a.box(x, h - 3.8, f - 0.5, 3.8, 0.9, 1.9, "trim", "Limestone", **DS)
    a.box(0, h - 3, f - 0.4, w + 1, 3, 1.8, "trim", "Limestone", **D); a.box(0, h, f - 0.8, w + 2.4, 0.9, 3.2, "trim", "Limestone", **D)
    a.text(0, h - 2.6, f - 1.45, 34, 2.1, "BANK", "ink", "trim", mat="Limestone", font="Merriweather")
    for s in (-1, 1):
        window(a, s * 16.5, 5, f, 4.6, 12, trim="ink", rows=4, head=False)
        for z in (-8, 8):
            plain(a, s * w / 2, 5, z, 4.6, 11, side_ry(s), "ink")
    window(a, 0, 13.4, f, 13, 5, trim="ink", cols=4, rows=1, head=False)
    door(a, 0, 2, f, 7.6, 9.6, "ink", "trim", glass=True, pair=True, step=False)
    a.box(0, 0, f - 2.6, 18, 2, 5, "slabgrey", "Limestone"); a.box(0, 0, f - 5.6, 18, 1, 1.4, "slabgrey", "Limestone")
    flat_roof(a, w, d, h, "@wall", "Limestone")

    # library and post office share a low brick hall with a glazed gable
    a = asset("Hall", "Offices", wall="tanbrick", roof="metalroof", accent="bluesteel")
    w, d, h = 62, 40, 13
    f = -d / 2
    walls(a, w, h, d, kind="brick"); a.pitched(0, 13.8, 0, w, 9, d, wallmat="Brick", mat="Metal")
    a.box(0, 0, f - 5, 22, 0.8, 10, "slabgrey", "Concrete")
    a.pitched(0, 13.8, f + 1, 20, 9, 22, wall="trim", along="z", over=1.6, side=1, mat="Metal")
    for x in (-9, 9):
        a.box(x, 0.8, f - 8, 1.6, 13, 1.6, "timber", "Wood")
    a.box(0, 0.8, f - 0.1, 17, 12, 0.5, "ink", "Metal", **DS); a.box(0, 1, f - 0.35, 16, 11.4, 0.3, "panelow", "Glass", glass=True, **DS)
    for x in (-5.4, 0, 5.4):
        a.box(x, 1, f - 0.55, 0.4, 11.6, 0.3, "ink", "Metal", **DS)
    a.box(0, 8.4, f - 0.55, 16.4, 0.4, 0.3, "ink", "Metal", **DS)
    a.box(0, 11.4, f - 9.2, 21, 2.6, 0.8, "@accent", **D); a.text(0, 11.6, f - 9.75, 19.4, 2.1, "LIBRARY", "trim", "@accent")
    for s in (-1, 1):
        for x in (16, 25):
            window(a, s * x, 3.6, f, 5.4, 6.4, trim="ink", cols=2, rows=2)
        plain(a, s * w / 2, 4, 0, 6, 5.6, side_ry(s), "ink")
    for x in (-20, 0, 20):
        plain(a, x, 4, -f, 6, 5.6, 180, "ink")

    # clinic and school: long, low and modern
    for name, w, d, wall, accent, sign in (("Clinic", 66, 40, "fog", "enamelgreen", "CLINIC"), ("School", 128, 44, "redbrick", "mustard", "SCHOOL")):
        a = asset(name, "Offices", wall=wall, accent=accent)
        h, f = 14, -d / 2
        mat = "Brick" if name == "School" else "Plaster"
        a.box(0, 0, 0, w + 0.6, 0.8, d + 0.6, "concrete", "Concrete"); a.box(0, 0.8, 0, w, h - 0.8, d, "@wall", mat)
        a.box(0, 0.8, f - 0.05, w + 0.2, 3, 0.5, "slabgrey", "Limestone", **DS)
        n = round((w / 2 - 12) / 10)
        for s in (-1, 1):
            for k in range(n):
                window(a, s * (15.4 + k * 10.4), 4.6, f, 8.6, 5.6, trim="trim", cols=3, rows=2, head=False)
            for k in range(2):
                plain(a, s * w / 2, 4.6, -9 + k * 18, 7, 5.6, side_ry(s))
        for k in range(round(w / 14)):
            plain(a, -w / 2 + 7 + k * 14, 4.6, -f, 9, 5.6, 180)
        flat_roof(a, w, d, h, "@wall", mat, units=2)
        a.box(0, h - 1, f - 0.2, w + 0.6, 1.2, 1.2, "@accent", **DS)
        a.box(0, 0.8, f - 4, 18, h + 5, 8, "@accent" if name == "Clinic" else "oldbrick", "Plaster" if name == "Clinic" else "Brick"); a.box(0, h + 5.8, f - 4, 19, 0.6, 9, "trim", **D); a.box(0, h + 6.4, f - 4, 18.4, 0.2, 8.4, "snow", "Snow", **W)
        a.text(0, h + 0.6, f - 8.2, 15.6, 3.6, sign, "trim", "@accent" if name == "Clinic" else "oldbrick")
        door(a, 0, 0.8, f - 8, 7.4, 9, "ink", "trim", glass=True, pair=True, step=False)
        a.box(0, 10.6, f - 11, 22, 0.8, 8, "trim", **D)
        for s in (-1, 1):
            a.box(s * 9.6, 0, f - 14, 1.2, 10.6, 1.2, "trim", "Metal", **D)
        a.box(0, 0, f - 11, 24, 0.7, 10, "slabgrey", "Concrete")

    # fire station: three red doors and a hose tower
    a = asset("FireStation", "Offices", wall="oldbrick")
    w, d, h = 70, 46, 18
    f = -d / 2
    a.box(0, 0, 0, w + 0.6, 0.6, d + 0.6, "concrete", "Concrete"); a.box(0, 0.6, 0, w, h, d, "@wall", "Brick")
    for x in (-22, -5, 12):
        garage(a, x, 0.6, f, 14, 13, col="enamel", trim="bone"); a.box(x, 14.4, f - 0.3, 3, 2.4, 0.7, "bone", "Limestone", **DS)
    a.text(-5, 15, f - 0.5, 46, 2.8, "PINEBROOK FIRE DEPARTMENT", "bone", "oldbrick", key="static", mat="Brick")
    door(a, 27, 0.6, f, 4.4, 7.6, "enamel", "bone"); window(a, 27, 11.4, f, 5, 4, trim="bone")
    flat_roof(a, w, d, h + 0.6)
    a.box(27, h + 0.6, 6, 14, 20, 14, "@wall", "Brick"); a.hipped(27, h + 21.6, 6, 17, 7, 17, "shingle")
    for ry, x, z in ((0, 27, -1), (-90, 34, 6), (90, 20, 6)):
        window(a, x, h + 12, z, 5, 6, ry, "bone", rows=3, head=False)
    for s in (-1, 1):
        lamp(a, -5 + s * 25.4, 9, f)


def stores():
    # supermarket with its own car park out front
    a = asset("Grocery", "Shops", accent="enamelgreen", wall="oat")
    w, d, h = 108, 62, 18
    f = -d / 2
    a.box(0, 0, 0, w + 0.6, 0.6, d + 0.6, "concrete", "Concrete"); a.box(0, 0.6, 4, w, h, d - 8, "@wall", "Plaster"); a.box(0, 12, f + 4, w, h - 11.4, 8, "@wall", "Plaster")
    for s in (-1, 1):
        a.box(s * 42, 0.6, f + 4, 24, 11.6, 8, "@wall", "Plaster"); a.box(s * 42, 0.6, f - 0.1, 24, 3.2, 0.6, "slabgrey", "Limestone", **DS)
        window(a, s * 42, 5, f, 16, 5.4, trim="ink", cols=4, rows=1, head=False)
    shopfront(a, 0, 0.6, f + 0.4, 60, 11.2, "ink", 7.4, room="bone", bays=8, doorway=None, skirt="ash", floor="bone")
    door(a, 0, 0.6, f, 9, 9.4, "ink", "ink", glass=True, pair=True, step=False)
    a.box(0, 11.8, f - 4, 64, 1.0, 9, "ink", "Metal", **D)
    for x in (-30, -10, 10, 30):
        a.box(x, 0, f - 7.4, 2.6, 5, 2.6, "slabgrey", "Limestone"); a.box(x, 5, f - 7.4, 1.4, 7, 1.4, "timber", "Wood", **D)
    a.box(0, 12.6, f - 0.4, 46, 13.6, 3, "@accent"); a.box(0, 26.2, f - 0.4, 47.4, 0.7, 4.2, "ink", "Metal", **D); a.text(0, 15.4, f - 2.1, 41, 7.6, "GROCERY", "trim", "@accent")
    flat_roof(a, w, d, h + 0.6, "@wall", "Plaster", units=3)
    for k in range(3):
        a.box(26 + k * 2.2, 0.6, f - 3.4, 1.6, 2.6, 3.2, "silver", "Metal", **D)

    # hardware store: a red barn with a long porch
    a = asset("Hardware", "Shops", wall="barnred", roof="metalroof", accent="ink")
    w, d, h = 62, 44, 15
    f = -d / 2
    walls(a, w, h, d, kind="batten"); a.pitched(0, 15.8, 0, w, 11, d, mat="Metal")
    a.box(0, 15.8, f + 0.7, 34, 10, 1.6, "@wall"); a.box(0, 25.8, f + 0.7, 35, 0.6, 2.4, "trim", **D)
    a.text(0, 18.4, f - 0.35, 29, 5, "HARDWARE", "trim", "@accent")
    a.box(0, 0, f - 5, w, 0.8, 10, "timberpale", "WoodPlanks")
    a.box(0, 11.8, f - 5, w + 1, 0.5, 11, "@roof", "Metal", rx=-9, **D); a.box(0, 12.25, f - 5, w, 0.22, 10.4, "snow", "Snow", rx=-9, **W)
    for x in (-30, -18, -6, 6, 18, 30):
        post(a, x, 0.8, f - 9, 9.6, "trim", foot=False)
    for x in (-20, 20):
        window(a, x, 3.4, f, 12, 6, trim="trim", cols=4, rows=2)
    door(a, 0, 0.8, f, 7, 8.4, "trim", "trim", glass=True, pair=True, step=False)
    for k, c in enumerate(("mustard", "timber", "forest", "ash")):
        a.box(-27 + k * 3.4, 0.8, f - 6.6, 2.8, 2.4 + (k % 2), 2.6, c, "WoodPlanks" if k == 1 else "Fabric", **D)
    for s in (-1, 1):
        plain(a, s * w / 2, 5, 0, 7, 5, side_ry(s))
    lights(a, -30, 11.2, 30, 11.2, f - 10.4, 3)

    # pizza house: a low hut with a broad roof
    a = asset("PizzaHouse", "Restaurants", wall="redbrick", roof="wine", accent="enamel")
    w, d, h = 54, 38, 10.6
    f = -d / 2
    a.box(0, 0, 0, w + 1, 0.8, d + 1, "concrete", "Concrete"); a.box(0, 0.8, 4, w, h, d - 8, "@wall", "Brick"); a.box(0, 10, f + 4, w, 1.4, 8, "timberdark")
    for s in (-1, 1):
        a.box(s * (w / 2 - 2), 0.8, f + 4, 4, 9.6, 8, "@wall", "Brick")
    shopfront(a, 0, 0.8, f + 0.4, w - 8, 9.0, "timberdark", 7.4, bays=6, doorway=0, room="tanbrick", goods=False, skirt="@wall")
    for k in range(4):
        a.cyl(-18 + k * 12, 1, f + 4.6, 3.4, 2.4, "timber", "Wood", **D); a.cyl(-18 + k * 12, 6.4, f + 4.6, 1.8, 0.9, "@accent", **DS)
    a.hipped(0, 11.8, 0, w + 9, 10.4, d + 9)
    a.box(0, 20.4, 0, 22, 4.6, 7, "@roof", **D); a.hipped(0, 25.6, 0, 26, 4.6, 11)
    a.box(0, 13.2, f - 4.6, 34, 5.6, 1.4, "@accent"); a.box(0, 18.8, f - 4.6, 34.8, 0.4, 2, "trim", **DS); a.text(0, 14, f - 5.45, 31, 4, "PIZZA", "trim", "@accent")
    for s in (-1, 1):
        plain(a, s * w / 2, 4, 6, 7, 4.6, side_ry(s))
    ac_unit(a, w / 2 + 6, 10)

    # coffee house: a timber cabin with a stone chimney
    a = asset("CoffeeHouse", "Restaurants", wall="timberdark", roof="shinglegreen", accent="mustard")
    w, d, h = 44, 34, 11.4
    f = -d / 2
    walls(a, w, h, d, kind="lap", trim="timberpale"); a.pitched(0, 12.2, 0, w, 12, d, trim="timberpale")
    a.box(0, 0, f - 5, w, 0.8, 10, "timberpale", "WoodPlanks"); a.pitched(0, 12.2, f - 2, 22, 9, 20, along="z", trim="timberpale", over=1.4, side=0.8, open_=False)
    for x in (-9, 9, -21, 21):
        post(a, x, 0.8, f - 9, 11 if abs(x) < 10 else 9.2, "timberpale")
    a.box(-15.5, 10, f - 5, 13, 0.45, 10.6, "@roof", "RoofShingles", rx=-6, **D); a.box(15.5, 10, f - 5, 13, 0.45, 10.6, "@roof", "RoofShingles", rx=-6, **D)
    for x in (-15.5, 15.5):
        a.box(x, 10.4, f - 5, 12.4, 0.22, 10, "snow", "Snow", rx=-6, **W); window(a, x, 3.4, f, 9, 5.8, trim="timberpale", cols=3, rows=2)
    door(a, 0, 0.8, f, 5, 8, "@accent", "timberpale", step=False)
    a.box(0, 10.4, f - 12.2, 18, 3.4, 0.9, "ink", "Wood", **D); a.text(0, 10.8, f - 12.75, 16.4, 2.6, "COFFEE", "mustard", "ink")
    chimney(a, w / 2 + 1.4, 0, 3, 28, 3.4, 6.4, "slabgrey")
    for s in (-1, 1):
        plain(a, s * w / 2, 4, -7, 6, 5, side_ry(s))
        a.cyl(s * 15, 0.8, f - 5, 0.4, 2.6, "edge", "Metal", **D); a.cyl(s * 15, 3.4, f - 5, 4, 0.3, "timber", "Wood", **D)
    lights(a, -21, 9.4, 21, 9.4, f - 10.2, 3)


def works():
    """Metal sheds with roller doors, and the courier depot."""
    for name, slots, w in (("ShedBlue", dict(wall="bluesteel", trim="trim"), 84), ("ShedGrey", dict(wall="ash", trim="enamel"), 78), ("ShedTan", dict(wall="oat", trim="forest"), 90)):
        a = asset(name, "Warehouses", **slots)
        d, h = 58, 20
        f = -d / 2
        a.box(0, 0, 0, w + 1, 1, d + 1, "concrete", "Concrete"); a.box(0, 1, 0, w, h, d, "@wall", "Metal"); a.box(0, 1, 0, w + 0.4, 3.4, d + 0.4, "slabgrey", "Concrete", **DS)
        n = round(w / 4)
        for i in range(n + 1):
            a.box(-w / 2 + i * w / n, 4.4, 0, 0.5, h - 3.4, d + 0.5, "@wall", "Metal", **DS)
        for i in range(12):
            a.box(0, 4.4, -d / 2 + (i + 0.5) * d / 12, w + 0.5, h - 3.4, 0.5, "@wall", "Metal", **DS)
        a.pitched(0, h + 1, 0, w, 6.4, d, "metalroof", wallmat="Metal", mat="Metal", trim="@trim", over=1.2, side=1)
        for i in range(4):
            a.cyl(-w * 0.36 + i * w * 0.24, h + 7.2, 0, 2.6, 2, "silver", "Metal", **D)
        for i in range(3):
            x = -w / 2 + 13 + i * 18
            garage(a, x, 1, f, 13, 13, col="garagepale", trim="@trim", cols=3)
            a.box(x, 14.8, f - 3, 15, 0.45, 6.4, "@trim", "Metal", rx=-7, **D); a.box(x, 15.2, f - 3, 14.4, 0.2, 6, "snow", "Snow", rx=-7, **W)
            for s in (-1, 1):
                a.cyl(x + s * 7.8, 0, f - 2.4, 1.0, 3.6, "yellow", "Metal", **D)
            a.box(x, 13.4, f - 0.9, 2.4, 0.5, 1.2, "warm", "Neon", glow=True, **DS)
        ox = w / 2 - 11
        a.box(ox, 0, f - 5, 20, 12, 10, "oldbrick", "Brick"); a.box(ox, 12, f - 5, 21, 0.8, 11, "trim", **D); a.box(ox, 12.8, f - 5, 20.4, 0.2, 10.4, "snow", "Snow", **W)
        door(a, ox + 5, 0.6, f - 10, 4, 7.4, "@trim", glass=True); window(a, ox - 4, 4, f - 10, 8, 5, cols=3, rows=2)
        a.box(ox - 2, 13.4, f - 0.5, 24, 5.4, 0.8, "@trim", **D); a.text(ox - 2, 13.9, f - 1.1, 22.4, 4.4, "DEPOT", "trim" if name != "ShedBlue" else "ink", "@trim")

    a = asset("DispatchHQ", "Headquarters", accent="mustard")
    w, d, h = 92, 46, 20
    f = -d / 2
    a.box(0, 0, 0, w + 1, 0.8, d + 1, "concrete", "Concrete"); a.box(14, 0.8, 0, w - 28, h, d, "oldbrick", "Brick"); a.box(-32, 0.8, 4, 28, h + 7, d - 8, "ink", "Metal"); a.box(-32, 11.6, f + 4, 28, h - 3.8, 8, "ink", "Metal")
    for s in (-1, 1):
        a.box(-32 + s * 13, 0.8, f + 4, 2, 10.8, 8, "ink", "Metal")
    shopfront(a, -32, 0.8, f + 0.4, 24, 10.8, "ink", 7.4, room="oat", bays=4, doorway=-32, skirt="@accent")
    window(a, -32, 14.6, f, 19, 7, trim="@accent", cols=5, rows=1, head=False, sill=False)
    for i, x in enumerate((-6, 13, 32)):
        garage(a, x, 0.8, f, 15, 13.4, col="@accent", trim="ink", cols=4); a.box(x, 15.4, f - 0.8, 2.4, 0.5, 1.4, "warm", "Neon", glow=True, **DS)
        for s in (-1, 1):
            a.cyl(x + s * 8.8, 0, f - 2, 1.0, 3.6, "yellow", "Metal", **D)
    a.box(13, 17, f - 0.5, 60, 0.6, 1.4, "bone", "Concrete", **DS)
    flat_roof(a, w - 28, d, h + 0.8, "oldbrick", x=14, units=2); flat_roof(a, 28, d, h + 7.8, "ink", "Metal", x=-32, p=1.2, units=0)
    a.box(13, h + 2, f + 1, 50, 8.4, 1.4, "ink", "Metal"); a.box(13, h + 10.4, f + 1, 51, 0.5, 2, "@accent", **D); a.text(13, h + 3, f + 0.15, 46, 6.2, "DELIVER OR GET ROBBED!", "mustard", "ink", key="static")
    a.box(-32, h - 0.6, f - 0.3, 20, 4.6, 0.7, "ink", **DS)
    a.text(-32, h + 2.6, f - 0.6, 18, 3.6, "DISPATCH", "bone", "ink", key="static")
    for s in (-1, 1):
        plain(a, s * w / 2, 6, 4, 12, 6, side_ry(s), "ink")
    lights(a, -45, h + 7.2, -19, h + 7.2, f - 0.8, 3); lights(a, -17, 17.4, 45, 17.4, f - 1.6, 3)


def farm():
    # open hay barn on posts
    a = asset("HayBarn", "Farm", wall="metalroof", roof="barnred")
    w, d, h = 76, 40, 19
    for x in (-37, -22.2, -7.4, 7.4, 22.2, 37):
        for z in (-19, 19):
            a.box(x, 0, z, 1.6, h, 1.6, "timberdark", "Wood")
    a.box(0, 3, 19.6, w, h - 3, 0.4, "@wall", "Metal"); a.box(0, h - 1, -19, w, 1.2, 1.2, "timberdark", "Wood", **D)
    a.pitched(0, h, 0, w, 7, d, mat="Metal", wall="timberdark", wallmat="WoodPlanks", trim="timberdark", over=2.4, side=2)
    for i in range(5):
        for j in range(3 if i % 2 else 2):
            for k in range(2):
                a.cyl(-26 + i * 12, 2.7 + j * 4.9, 6 + k * 6, 5.2, 5.4, "C9A65A" if (i + j) % 2 else "B8924A", "Grass", axis="z", **({} if j == 0 else D))
    a.box(27, 0, 4, 8, 4, 12, "timber", "WoodPlanks")
    # red barn with a gambrel roof
    a = asset("Barn", "Farm", wall="barnred", roof="metalroof")
    w, d, h = 48, 62, 17
    walls(a, w, h, d, kind="batten")
    pts = [(-w / 2 - 2, 16.4), (-w / 2 + 6, 28.6), (0, 34.6), (w / 2 - 6, 28.6), (w / 2 + 2, 16.4)]
    for (x1, y1), (x2, y2) in zip(pts, pts[1:]):
        ln, an = math.hypot(x2 - x1, y2 - y1), math.degrees(math.atan2(y2 - y1, x2 - x1))
        a.box((x1 + x2) / 2, (y1 + y2) / 2 - 0.25, 0, ln + 0.4, 0.5, d + 4, "@roof", "Metal", rz=an)
        a.box((x1 + x2) / 2 - math.sin(math.radians(an)) * 0.4, (y1 + y2) / 2 + 0.14, 0, ln - 0.6, 0.24, d + 3, "snow", "Snow", rz=an, **W)
    for s in (-1, 1):                                     # gable ends
        z = s * (d / 2 - 0.4)
        a.box(0, 17.8, z, w - 12, 10.6, 0.8, "@wall", **D); a.wedge(-9, 28.4, z, 0.8, 5.8, 18, "@wall", ry=90, **D); a.wedge(9, 28.4, z, 0.8, 5.8, 18, "@wall", ry=-90, **D)
        for t in (-1, 1):
            a.wedge(t * (w / 2 - 3), 17.8, z, 0.8, 10.6, 6, "@wall", ry=-t * 90, **D)
    f = -d / 2
    a.box(0, 0.8, f - 0.2, 20, 14.4, 0.5, "trim", **DS)
    for s in (-1, 1):
        a.box(s * 4.8, 1.4, f - 0.45, 8.8, 13, 0.4, "@wall", "WoodPlanks", **DS); a.tube((s * 0.8, 1.6, f - 0.7), (s * 8.8, 14.2, f - 0.7), 0.7, "trim", "Wood", **DS)
        a.tube((s * 8.8, 1.6, f - 0.7), (s * 0.8, 14.2, f - 0.7), 0.7, "trim", "Wood", **DS)
        for z in (-16, 0, 16):
            plain(a, s * w / 2, 6, z, 4, 4, side_ry(s))
    window(a, 0, 21, f, 5, 5, cols=2, rows=2)
    a.box(0, 34, 0, 5, 4.4, 5, "trim", **D); a.hipped(0, 39.4, 0, 7, 3.6, 7, "@roof", mat="Metal")
    a = asset("GrainSilo", "Farm")
    a.cyl(0, 0, 0, 19, 1, "concrete", "Concrete"); a.cyl(0, 1, 0, 17, 46, "ash", "Concrete")
    for k in range(8):
        a.cyl(0, 5 + k * 5.4, 0, 17.3, 0.35, "midgrey", "Metal", **DS)
    a.ell(0, 47, 0, 17.2, 13, 17.2, "metalroof", "Metal"); a.box(0, 1, -8.8, 2.4, 45, 1.2, "midgrey", "Metal", **D)
    a = asset("WaterTower", "Farm")
    for x in (-13, 13):
        for z in (-13, 13):
            a.tube((x, 0, z), (x * 0.72, 62, z * 0.72), 1.5, "ash", "Metal")
            a.cyl(x, 0, z, 4, 1.4, "concrete", "Concrete")
    for y, k in ((20, 0.91), (41, 0.815)):
        for s in (-1, 1):
            a.cyl(0, y, s * 13 * k, 0.7, 26 * k, "ash", "Metal", axis="x", **DS); a.cyl(s * 13 * k, y, 0, 0.7, 26 * k, "ash", "Metal", axis="z", **DS)
    a.cyl(0, 0, 0, 3.4, 62, "ash", "Metal"); a.cyl(0, 62, 0, 34, 1, "midgrey", "Metal", **D); a.cyl(0, 63, 0, 31, 19, "fog", "Metal", **D); a.ell(0, 82, 0, 31, 15, 31, "fog", "Metal"); a.ell(0, 63, 0, 31, 13, 31, "fog", "Metal")
    a.cyl(0, 69, 0, 31.3, 1.2, "bluesteel", "Metal", **DS); a.cyl(0, 78, 0, 31.3, 1.2, "bluesteel", "Metal", **DS); a.cyl(0, 89, 0, 1, 5, "enamel", "Neon", glow=True, **DS)
    for ry in (0, 90, 180, 270):
        s = Asset("s"); s.text(0, 71, -15.7, 20, 6, "PINEBROOK", "bluesteel", "fog", key="static", mat="Metal"); a.add(s, 0, 0, 0, ry)


def build(lib):
    global LIB
    LIB = lib
    storefronts(); diner(); fuel(); church(); civic(); stores(); works(); farm()
