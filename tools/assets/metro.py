"""Manhaven: the late-game city. An island of avenues and streets out at sea, far east of Pinebrook in the same world.

Everything here is planned round (0, 0) and moved OFFSET studs east at the end, so the rest of the tools can treat it
like the town. Towers are one block of dark glass with a grid of floors and piers laid over it: each bar runs right
through the building and shows on both sides, so a tower with hundreds of windows takes some sixty parts.
"""
import math, random
from dsl import Asset
from region import GROUND, LANE, MAIN, STREET, Region, draw_roads, heading
from city import SLAB, router, tree_lights

OFFSET = 9000
AVENUES = [-900, -600, -300, 0, 300, 600, 900]
STREETS = [-960, -720, -480, -240, 0, 240, 480, 720, 960]
AVENUE_NAMES = ["Harbor Avenue", "Linden Avenue", "Union Avenue", "Grand Avenue", "Fulmar Avenue", "Mercer Avenue", "Pier Avenue"]
STREET_NAMES = ["80th Street", "70th Street", "60th Street", "50th Street", "40th Street", "30th Street", "20th Street", "10th Street", "Battery Street"]
PARK = (-300, 300, -960, -480)                      # Central Green: no grid inside
PARKING = 9                                         # width of the parking lane along an avenue
BW, BD = 300 - 2 * MAIN - 2 * PARKING, 240 - 2 * STREET                 # a block's pavement
WALK = 13
SHORE = (-900 - MAIN - 30, 900 + MAIN + 30, -960 - STREET - 30, 960 + STREET + 30)
BRIDGE = -1560                                      # where the bridge ends, out at sea
D = dict(collide=False, shadow=False)

FOOD = iter(["Golden Bowl Ramen", "Marlow's Bistro", "Brick Oven Joe's", "Dockside Oysters", "Lucky Lantern", "The Copper Pot", "Uptown Bagels", "Green Fork", "Night Owl Diner", "Saffron House",
             "Tango Grill", "Pier Nine Fish", "Corner Slice", "Little Lisbon", "Hot Griddle", "Blue Door Deli"])
SHOPS = iter(["Halden & Sons", "Vinyl Basement", "Metro Hardware", "Bloom Street Flowers", "Fifth Page Books", "Lamplight Toys", "Union Tailors", "Orbit Electronics", "Pocket Camera Co",
              "Corner Bodega", "Grand Avenue Shoes", "Parkside Pharmacy", "Mercer Records", "The Hat Room", "Tin Robot Comics", "Harbor Cycles"])
WORK = iter(["Fulmar House", "Meridian Tower", "Linden Exchange", "Aldgate Building", "Union Trust", "Mercer Studios", "Northlight Media", "Keystone House", "Beacon Works", "Harbor Mutual",
             "Paragon Tower", "The Foundry", "Cobalt Centre", "Sterling House", "Bayview Offices", "Atlas Building", "Compass House", "Windsor Tower", "Signal House", "Emerald Centre"])
FLATS = iter(["The Belvoir", "Parkview Flats", "Linden Court", "The Aurelia", "Union Lofts", "Harbor Court", "The Marlowe", "Fulmar Mansions", "Greenside House", "The Dakoma", "Mercer Lofts",
              "Skyline Court", "Battery Lofts", "The Ellery", "Riverhead House", "Garden Court", "The Winslow", "Copper Court"])
DEPOTS = iter(["Pier 1 Freight", "Pier 4 Cold Store", "Eastway Parcels", "Union Freight House", "Battery Bonded", "Manhaven Imports", "Harbor Paper Co", "Anchor Storage"])
SIGNS = ["RAMEN", "DELI", "BAGELS", "BOOKS", "PIZZA", "FLOWERS", "TAILOR", "PHARMACY", "COFFEE", "RECORDS", "DRY CLEANING", "BISTRO", "GIFTS", "NAILS", "SHOE REPAIR", "GROCERY", "BARBER", "NOODLES", "CAMERAS", "HARDWARE"]

# wall, its material, stone round the ground floor, trim, dark glass, bay width, pier width, floor height, window height
BRICKS = [dict(wall=w, mat="Brick", base=b, trim=t, glass="26323A", bay=12, pier=6.2, fh=12, win=6.8, sash=True)
          for w, b, t in (("7A3F33", "bone", "bone"), ("8C5A44", "palebrick", "oat"), ("6B3A32", "tanbrick", "tanbrick"), ("A07E62", "bone", "bone"), ("8E6A54", "slabgrey", "ash"), ("5F4A42", "palebrick", "palebrick"))]
STONES = [dict(wall=w, mat="Concrete", base=b, trim=t, glass="2A343B", bay=12.5, pier=6.6, fh=12, win=7, sash=True)
          for w, b, t in (("B9AF9E", "palebrick", "bone"), ("A39C90", "slabgrey", "ash"), ("C4B79F", "bone", "trim"), ("8F8A82", "slabgrey", "ash"))]
WHITES = [dict(wall=w, mat="Concrete", base="slabgrey", trim=w, glass="333D44", bay=9.5, pier=6, fh=12, win=7.6, sash=False) for w in ("C9C9C4", "B4B6B4", "D2CDC0")]
DARKS = [dict(wall=w, mat="SmoothPlastic", base="charcoal", trim=w, glass=g, bay=15, pier=1.6, fh=12, win=7.4, sash=False) for w, g in (("34383D", "2C3A44"), ("3D3A38", "39434A"), ("2B3238", "3B4C58"))]
GLASSES = [dict(wall=w, mat="Metal", base="slabgrey", trim="ash", glass=g, bay=16, pier=0.7, fh=13, win=11.2, sash=False) for w, g in (("5E6B74", "4B6678"), ("6E777B", "56707A"), ("47545C", "3E5A6E"))]


# ================================================================== models
def shell(a, y0, w, d, floors, st, fx, x=0, z=0, lit=0.45, solid=True):
    """`floors` storeys of windows from height y0. Returns the height of the top."""
    fh, win, high = st["fh"], st["win"], floors * st["fh"]
    band = fh - win
    a.box(x, y0, z, w, high, d, st["glass"], "Glass", glass=True, name="Pane", collide=solid)
    for k in range(floors):
        y = y0 + k * fh
        a.box(x, y, z, w + 0.8, band, d + 0.8, st["wall"], st["mat"], **D)
        if fx.random() < lit:                             # a floor with its blinds down: paler by day, lit after dark
            a.box(x, y + band, z, w + 0.24, win, d + 0.24, fx.choice(("55656E", "6C777B", "485A66")), "Glass", glass=True, name="Glass", **D)
        if st["sash"]:
            a.box(x, y + band + win * 0.48, z, w + 0.44, 0.35, d + 0.44, st["trim"], **D)
            if floors < 10:
                a.box(x, y + band - 0.4, z, w + 1.7, 0.45, d + 1.7, st["trim"], "Limestone", **D)
    nx, nz = max(2, round(w / st["bay"])), max(2, round(d / st["bay"]))
    for i in range(1, nx):
        a.box(x - w / 2 + i * w / nx, y0, z, st["pier"], high, d + 1.14, st["wall"], st["mat"], **D)
    for i in range(1, nz):
        a.box(x, y0, z - d / 2 + i * d / nz, w + 1.14, high, st["pier"], st["wall"], st["mat"], **D)
    p = max(1.4, st["pier"] * 0.8)
    for s in (-1, 1):
        for t in (-1, 1):
            a.box(x + s * (w / 2 - p / 2 + 0.64), y0, z + t * (d / 2 - p / 2 + 0.64), p, high, p, st["wall"], st["mat"], **D)
    return y0 + high


def cap(a, y, w, d, st, x=0, z=0, big=True):
    """Cornice, roof and a little snow."""
    out = 3.4 if big else 1.8
    a.box(x, y, z, w + out, 1.6, d + out, st["trim"], "Limestone" if big else "SmoothPlastic", collide=False)
    if big:
        a.box(x, y - 1.5, z, w + out - 1.6, 1.5, d + out - 1.6, st["trim"], "Limestone", **D)
    a.box(x, y + 1.6, z, w + 1.2, 1.8, d + 1.2, st["wall"], st["mat"], collide=False)
    a.box(x, y + 3.4, z, w - 1, 0.25, d - 1, "snow", "Snow", name="Winter", **D)


def water_tank(a, x, y, z):
    a.cyl(x, y + 5, z, 9, 10, "timber", "WoodPlanks", collide=False)
    for k in range(3):
        a.cyl(x, y + 15 + k * 1.3, z, 9.8 - k * 3.2, 1.3, "timberdark", "Wood", **D)
    for s in (-1, 1):
        for t in (-1, 1):
            a.box(x + s * 3, y, z + t * 3, 0.7, 5, 0.7, "edge", "Metal", **D)


def roof_things(a, y, w, d, fx, old):
    a.box(-w * 0.18, y + 1.6, d * 0.1, w * 0.3, 11, d * 0.34, "8A8781", "Concrete", collide=False)
    if old and w > 50 and d > 40:
        water_tank(a, w * 0.24, y + 1.6, -d * 0.14)
    else:
        for k in range(2):
            a.box(w * (0.12 + 0.17 * k), y + 1.6, -d * 0.12, 9, 5.4, 11, "ash", "Metal", **D)


def street_level(a, w, d, st, fx, fronts, kind, sign=None, high=17):
    """The ground floor: stone, with shop windows or an entrance on the sides that face a road."""
    a.box(0, 0, 0, w + 1.4, high, d + 1.4, st["base"], "Concrete" if st["base"] != "charcoal" else "Granite")
    a.box(0, high - 1, 0, w + 3, 1.1, d + 3, st["trim"] if st["base"] != "charcoal" else "edge", "Limestone", **D)
    named = False
    for side in fronts:
        s = Asset("front")
        wide, deep = (w, d) if side % 180 == 0 else (d, w)
        f = -deep / 2 - 0.7
        n = max(1, int(wide / 27))
        u = wide / n
        for i in range(n):
            x = -wide / 2 + (i + 0.5) * u
            middle = i == n // 2
            if kind in ("Office", "House") and middle:    # lobby: doors under a canopy
                s.box(x, 0, f - 0.05, 11, 11, 0.5, "edge", "Metal", **D); s.box(x, 0.3, f - 0.2, 9.6, 9.4, 0.5, "4F6470", "Glass", glass=True, name="Glass", **D); s.box(x, 0.3, f - 0.3, 0.4, 9.4, 0.5, "edge", "Metal", **D)
                s.box(x, 11, f - 3.6, 13, 1, 7.4, "forest" if kind == "House" else "edge", "Fabric" if kind == "House" else "Metal", **D)
                if kind == "House":
                    for k in (-5.8, 5.8):
                        s.cyl(x + k, 0, f - 6.8, 0.5, 11, "mustard", "Metal", **D)
                if sign and not named:
                    s.text(x, 12.6, f - 0.25, min(u - 3, 22), 2.6, sign, "trim", "edge", key="static"); named = True
                continue
            pane = u - 5.5
            tone = fx.choice(("enamel", "forest", "navyblue", "ink", "mustard", "wine", "bluesteel"))
            s.box(x, 1.4, f - 0.05, pane, 9.4, 0.5, "1E272C", "Glass", glass=True, name="Glass", **D); s.box(x, 0, f - 0.12, pane + 0.8, 1.4, 0.6, "ink", "Metal", **D)
            for k in (-1, 0, 1):
                s.box(x + k * pane / 2, 1.4, f - 0.16, 0.5, 9.4, 0.5, "edge", "Metal", **D)
            words = sign if sign and middle and not named else (fx.choice(SIGNS) if kind in ("Shop", "Restaurant") or fx.random() < 0.6 else None)
            named = named or words == sign
            if words:
                s.text(x, 11, f - 0.3, pane + 0.6, 2.9, words, "trim" if tone != "mustard" else "ink", tone, key="static")
                if fx.random() < 0.5:
                    s.wedge(x, 8.4, f - 2.6, pane + 0.4, 2.4, 4.6, tone, "Fabric", **D)
        a.add(s, ry=side)
    return high


def fire_escape(a, x, f, y0, floors, fh):
    """Iron landings and stairs on the front of a brick building."""
    for k in range(floors):
        y = y0 + k * fh + fh - 7.6
        a.box(x, y, f - 1.9, 15, 0.25, 3.8, "edge", "DiamondPlate", **D); a.box(x, y + 2.6, f - 3.7, 15, 0.2, 0.2, "edge", "Metal", **D); a.box(x, y + 1.3, f - 3.7, 15, 0.15, 0.15, "edge", "Metal", **D)
        for s in (-7.4, 0, 7.4):
            a.box(x + s, y, f - 3.7, 0.18, 2.7, 0.18, "edge", "Metal", **D)
        if k:
            a.tube((x - 5, y - fh, f - 2.4), (x + 5, y, f - 2.4), 0.5, "edge", "Metal", **D)


def building(lib, name, w, d, floors, st, fx, fronts, kind, sign=None):
    a = Asset(name, "Towers")
    y = street_level(a, w, d, st, fx, fronts, kind, sign)
    old = st["sash"]
    if floors > 17:                                       # tall ones step back on the way up
        low = max(4, round(floors * fx.uniform(0.3, 0.45))); mid = round((floors - low) * fx.uniform(0.55, 0.75)); top = floors - low - mid
        y = shell(a, y, w, d, low, st, fx); cap(a, y, w, d, st, big=old)
        w2, d2 = w * 0.8, d * 0.8
        y = shell(a, y + 1.6, w2, d2, mid, st, fx, lit=0.5); cap(a, y, w2, d2, st, big=False)
        w, d = w2 * 0.76, d2 * 0.76
        y = shell(a, y + 1.6, w, d, top, st, fx, lit=0.5); cap(a, y, w, d, st, big=old)
    else:
        first = y
        y = shell(a, y, w, d, floors, st, fx); cap(a, y, w, d, st, big=old)
        if st["mat"] == "Brick" and floors < 9 and fronts:
            s = Asset("escape")
            wide, deep = (w, d) if fronts[0] % 180 == 0 else (d, w)
            fire_escape(s, wide * fx.choice((-0.22, 0.22)), -deep / 2 - 0.5, first, floors, st["fh"])
            a.add(s, ry=fronts[0])
    roof_things(a, y, w, d, fx, old)
    lib[name] = a
    return a


def brownstones(lib, name, n, fx):
    """A terrace of `n` houses 25 wide and 46 deep, facing -Z, each with its own steps."""
    a = Asset(name, "Towers")
    tones = ["6E4A3C", "7D5644", "8A6A54", "5F3F36", "94755C", "754C3E"]
    for i in range(n):
        x, col, h = (i - (n - 1) / 2) * 25, tones[(i * 5 + n) % 6], 43 + (i * 7 % 3) * 1.4
        a.box(x, 0, 0, 24.9, h, 46, col, "Concrete")
        for s in (-1, 1):                                 # front and garden side
            s2 = Asset("face")
            for k in range(4):
                y = 3 + k * 10
                for c in (-7.6, 0, 7.6):
                    if (s < 0 and k == 1 and c > 0) or (s > 0 and (c == 0 or k == 0)):
                        continue
                    s2.box(x * -s + c, y, -23.05, 4.2, 6.6, 0.4, "2A343B", "Glass", glass=True, name="Glass", **D)
                    if s < 0:
                        s2.box(x + c, y + 6.6, -23.25, 5.4, 0.8, 0.9, "oat", "Limestone", **D); s2.box(x + c, y + 3.2, -23.3, 4.2, 0.3, 0.3, "trim", **D)
            a.add(s2, ry=0 if s < 0 else 180)
        a.box(x, h - 1, -1, 25, 1.8, 48.6, ("edge", "bone", "4B3A32")[i % 3], "Limestone", collide=False); a.box(x, h - 2.6, -23.4, 24, 1.6, 1.2, col, "Limestone", **D)
        a.box(x, h + 0.8, 0, 24, 0.25, 45, "snow", "Snow", name="Winter", **D)
        door = ("wine", "ink", "enamelgreen", "navyblue", "enamel")[i % 5]
        a.box(x + 7.6, 10.4, -23.2, 6.2, 10.2, 0.8, "oat", "Limestone", **D); a.box(x + 7.6, 10.4, -23.5, 4.2, 8.4, 0.6, door, "Wood", **D)
        for k in range(4):                                # the stoop
            a.box(x + 7.6, 0, -24.4 - k * 1.8, 7, 10.4 - k * 2.6, 1.9, "8B7A6A", "Limestone", collide=k == 3, shadow=False)
        for t in (-3.4, 3.4):
            a.tube((x + 7.6 + t, 13.2, -24), (x + 7.6 + t, 4.6, -31), 0.3, "edge", "Metal", **D)
        a.box(x + 7.6, 16.4, -23.95, 2.2, 2.2, 0.3, "33523A", "Grass", name="Winter", **D)
    for s in (-1, 1):                                     # the ends of the row
        for k in range(4):
            for c in (-12, 0, 12):
                if (k + round(c / 12)) % 3:
                    a.box(s * (n * 12.5 + 0.05), 3 + k * 10, c, 0.4, 6.6, 4.4, "2A343B", "Glass", glass=True, name="Glass", **D); a.box(s * (n * 12.5 + 0.2), 9.6 + k * 10, c, 0.7, 0.8, 5.6, "oat", "Limestone", **D)
    lib[name] = a


def ad(a, x, y, z, w, h, design, ry=0):
    """A bright screen. `design`: background, then shapes and words in fractions of the board (see ADS)."""
    f = Asset("ad")
    f.box(0, y - 0.8, 0.5, w + 1.6, h + 1.6, 1.2, "edge", "Metal", collide=False)
    f._add("box", (w, h, 0.3), (0, y + h / 2, -0.2), None, design[0], "SmoothPlastic", screen=design[1], **D)
    a.add(f, x, 0, z, ry)


def o(x, y, w, color, h=None, turn=0, r=0.5):
    return dict(x=x, y=y, w=w, h=h or w, color=color, turn=turn, round=r)


def t(x, y, w, h, words, color, font="GothamBlack"):
    return dict(x=x, y=y, w=w, h=h, text=words, color=color, font=font)


# x and y are the middle; widths of round shapes are in fractions of the board's height
ADS = dict(
    fuel=("F5B02E", [o(0.8, 0.45, 0.62, "E2504A"), o(0.8, 0.45, 0.4, "FFF3D6"), t(0.36, 0.36, 0.62, 0.36, "KEEP MOVING.", "1D2A2C"), t(0.3, 0.74, 0.5, 0.16, "RUSH FUEL", "1D2A2C", "Oswald")]),
    slice=("F4EEDF", [o(0.5, 0.24, 0.36, "D9912F"), o(0.5, 0.24, 0.29, "F3C95B"), o(0.47, 0.2, 0.07, "C43E2F"), o(0.54, 0.27, 0.07, "C43E2F"), o(0.49, 0.31, 0.06, "C43E2F"),
                      t(0.5, 0.57, 0.86, 0.17, "BIGGER", "1D2A2C", "Bangers"), t(0.5, 0.74, 0.86, 0.17, "THAN YOU", "C43E2F", "Bangers"), t(0.5, 0.91, 0.7, 0.08, "CORNER SLICE", "1D2A2C", "Oswald")]),
    crumb=("F6C9D4", [o(0.16, 0.5, 0.7, "E0708F"), o(0.16, 0.5, 0.26, "F6C9D4"), o(0.12, 0.3, 0.05, "FFF3D6"), o(0.2, 0.28, 0.05, "7CC4EA"), o(0.1, 0.64, 0.05, "F6CB55"),
                      t(0.62, 0.4, 0.62, 0.42, "Still warm.", "7B2F45", "Merriweather"), t(0.62, 0.74, 0.5, 0.16, "SWEET CRUMB CAKES", "7B2F45", "Oswald")]),
    harbor=("1F2C4C", [o(0.5, 0.3, 0.42, "F2894B"), o(0.5, 0.42, 1.2, "1F2C4C", 0.05, r=0), o(0.5, 0.33, 1.2, "1F2C4C", 0.03, r=0), o(0.5, 0.25, 1.2, "1F2C4C", 0.015, r=0),
                       t(0.5, 0.64, 0.84, 0.14, "HARBOR", "F6E3C0", "Oswald"), t(0.5, 0.78, 0.84, 0.14, "NIGHTS", "F2894B", "Oswald"), t(0.5, 0.92, 0.8, 0.07, "A NEW MUSICAL", "B4D0DC", "Oswald")]),
    bolt=("C8F03C", [o(0.78, 0.4, 0.5, "1B1D22", 0.14, -58, 0), o(0.86, 0.58, 0.5, "1B1D22", 0.14, -58, 0), t(0.34, 0.38, 0.62, 0.5, "BOLT", "1B1D22", "Bangers"), t(0.34, 0.76, 0.56, 0.16, "NO SUGAR. NO BRAKES.", "1B1D22", "Oswald")]),
    meteors=("22336B", [o(0.5, 0.26, 0.36, "F08A3C"), o(0.5, 0.26, 0.36, "1B1D22", 0.014, 0, 0), o(0.5, 0.26, 0.014, "1B1D22", 0.36, 0, 0), t(0.5, 0.58, 0.88, 0.15, "MANHAVEN", "FFFFFF", "Oswald"), t(0.5, 0.74, 0.88, 0.17, "METEORS", "F08A3C"),
                        t(0.5, 0.91, 0.8, 0.07, "HOME GAME SATURDAY", "FFFFFF", "Oswald")]),
    pinebrook=("9CC7D8", [o(0.24, 0.9, 0.9, "5D7066", None, 45, 0), o(0.6, 1.0, 1.0, "3F5A50", None, 45, 0), o(0.86, 0.22, 0.2, "FFF3D6"), t(0.4, 0.2, 0.7, 0.22, "Come up for air.", "1F3A33", "Merriweather"), t(0.5, 0.88, 0.7, 0.13, "PINEBROOK", "FFFFFF", "Oswald")]),
    kestrel=("16181D", [o(0.5, 0.62, 2.4, "E2504A", 0.03, 0, 0), t(0.5, 0.34, 0.86, 0.34, "KESTREL GT", "FFFFFF"), t(0.5, 0.78, 0.8, 0.13, "YOU EARNED IT", "C9CED4", "Oswald")]),
    bank=("0F4A3F", [o(0.5, 0.26, 0.32, "D9B85C"), o(0.5, 0.26, 0.22, "0F4A3F"), t(0.5, 0.58, 0.86, 0.18, "Save for the", "F4F1EA", "Merriweather"), t(0.5, 0.75, 0.86, 0.18, "fast one.", "D9B85C", "Merriweather"), t(0.5, 0.92, 0.7, 0.07, "TIDEWATER BANK", "F4F1EA", "Oswald")]),
    courier=("F28A2E", [o(0.8, 0.5, 0.5, "8A4A17", r=0.08), o(0.8, 0.5, 0.5, "F6D7A8", 0.09, 0, 0), t(0.35, 0.36, 0.6, 0.34, "2x PAY. ZERO CHILL.", "FFFFFF"), t(0.35, 0.72, 0.5, 0.16, "COURIERS WANTED", "2B2F36", "Oswald")]),
    hotel=("17332C", [t(0.5, 0.36, 0.86, 0.4, "Stay up late.", "F4F1EA", "Merriweather"), o(0.5, 0.6, 1.0, "D9B85C", 0.012, 0, 0), t(0.5, 0.76, 0.7, 0.18, "THE MARLOWE HOTEL", "D9B85C", "Oswald")]),
)


def landmarks(lib, fx):
    # ---------------------------------------------- Crown Tower: the tallest, in steps, with a lit spire
    st = dict(wall="B3A994", mat="Limestone", base="bone", trim="bone", glass="2A343B", bay=11, pier=5.4, fh=12, win=7.4, sash=False)
    a = Asset("CrownTower", "Towers")
    y = street_level(a, 196, 160, st, fx, (0, 90, 180), "Office", "CROWN TOWER", 20)
    for w, d, n in ((190, 154, 4), (132, 108, 17), (104, 84, 9), (72, 60, 5)):
        y = shell(a, y, w, d, n, st, fx, lit=0.4); cap(a, y, w, d, st, big=True); y += 1.6
    for w, h in ((50, 16), (38, 14), (27, 14), (17, 14)):
        a.box(0, y, 0, w, h, w * 0.84, "bone", "Limestone", collide=False); a.box(0, y + 2, 0, w * 0.6, h - 4, w * 0.84 + 0.5, "C9A24A", "Glass", glass=True, name="Glass" if h - 4 < 10 else "Pane", **D)
        a.box(0, y + 2, 0, w + 0.5, h - 4, w * 0.5, "C9A24A", "Glass", glass=True, name="Glass" if h - 4 < 10 else "Pane", **D)
        y += h
    a.cyl(0, y, 0, 5, 30, "silver", "Metal", **D); a.cyl(0, y + 30, 0, 1.6, 40, "silver", "Metal", **D); a.ball(0, y + 70, 0, 3, "neonred", "Neon", glow=True, **D)
    lib[a.name] = a

    # ---------------------------------------------- Grand Terminal
    a = Asset("GrandTerminal", "Towers")
    a.box(0, 0, 0, 204, 5, 122, "slabgrey", "Limestone"); a.box(0, 5, 0, 196, 57, 114, "C8BCA4", "Limestone")
    for face in (0, 180):
        s = Asset("front")
        for i in range(5):
            x = (i - 2) * 34
            s.box(x, 12, -57.2, 19, 27, 0.6, "3A5560", "Glass", glass=True, name="Pane", **D); s.cyl(x, 39, -57.2, 19, 0.6, "3A5560", "Glass", axis="z", glass=True, name="Pane", **D)
            for k in (-1, 0, 1):
                s.box(x + k * 4.8, 12, -57.5, 0.5, 34 if k == 0 else 33, 0.5, "edge", "Metal", **D)
            for yy in (20, 29, 38):
                s.box(x, yy, -57.5, 19, 0.5, 0.5, "edge", "Metal", **D)
            s.box(x, 0.5, -57.4, 13, 9.4, 0.8, "4B4034", "Glass", glass=True, name="Glass", **D)
        for i in range(6):
            for k in (-2.6, 2.6):
                s.cyl((i - 2.5) * 34 + k, 11, -59, 3.4, 40, "bone", "Limestone", collide=False)
            s.box((i - 2.5) * 34, 5, -59, 10, 6, 5, "bone", "Limestone", **D)
        s.box(0, 51, -58, 200, 3, 7, "bone", "Limestone", **D); s.box(0, 61, -58, 204, 3, 9, "bone", "Limestone", **D)
        s.text(0, 54.6, -59.4, 120, 5.6, "MANHAVEN GRAND TERMINAL", "4B4034", "C8BCA4", key="static")
        s.box(0, 64, -57, 44, 14, 6, "bone", "Limestone", **D); s.cyl(0, 71, -60.4, 13, 1, "C9A24A", "Metal", axis="z", **D); s.cyl(0, 71, -60.7, 11, 1, "FFF6DC", "Neon", axis="z", glow=True, **D)
        s.box(0, 71, -61.4, 0.6, 4.4, 0.3, "ink", **D); s.box(1.6, 70.7, -61.4, 3.4, 0.6, 0.3, "ink", **D)
        a.add(s, ry=face)
    for s in (-1, 1):
        for k in range(3):
            a.box(s * 98.2, 12, (k - 1) * 34, 0.6, 32, 18, "3A5560", "Glass", glass=True, name="Pane", **D)
    a.box(0, 62, 0, 200, 2, 118, "bone", "Limestone", collide=False); a.hipped(0, 64, 0, 180, 26, 98, "5F8577", "Metal", trim=None)
    lib[a.name] = a

    # ---------------------------------------------- the Exchange: columns and a pediment
    a = Asset("Exchange", "Towers")
    a.box(0, 8, 8, 128, 54, 84, "C4BCAC", "Limestone")
    for k in range(5):
        a.box(0, 0, -34 - k * 3, 132, 8 - k * 1.6, 3.1, "bone", "Limestone", collide=k == 4)
    a.box(0, 0, 8, 134, 8, 90, "bone", "Limestone")
    for i in range(8):
        x = (i - 3.5) * 16
        a.cyl(x, 9, -40 + 5, 6, 41, "D5CDBE", "Limestone"); a.box(x, 8, -35, 7.6, 1.6, 7.6, "bone", "Limestone", **D); a.box(x, 49.4, -35, 7.6, 1.6, 7.6, "bone", "Limestone", **D)
        if 0 < i < 7:
            a.box(x + 8 if i < 4 else x - 8, 12, -34.2 + 0, 8, 9.4, 0.6, "3A5560", "Glass", glass=True, name="Glass", **D)
    a.box(0, 51, -28, 130, 8, 22, "bone", "Limestone", collide=False); a.text(0, 52.4, -39.3, 100, 5, "MANHAVEN EXCHANGE", "4B4034", "bone", key="static")
    a.gable(0, 59, -10, 130, 16, 58, "bone", "Limestone", along="z", collide=False); a.box(0, 62, 26, 124, 3, 48, "bone", "Limestone", collide=False)
    lib[a.name] = a

    # ---------------------------------------------- Beacon Square: a thin tower that is all screens, and the red steps
    a = Asset("BeaconTower", "Towers")
    a.box(0, 0, 0, 46, 210, 40, "33383E", "Metal"); a.box(0, 210, 0, 50, 3, 44, "edge", "Metal", collide=False)
    y = 14
    for h, k in ((40, "slice"), (40, "meteors"), (40, "harbor"), (40, "bank")):
        ad(a, 0, y, -21, 42, h, ADS[k]); y += h + 6
    y = 14
    for h, k in ((28, "bolt"), (28, "kestrel"), (28, "courier"), (28, "crumb"), (28, "fuel")):
        ad(a, -24, y, 0, 36, h, ADS[k], 90); ad(a, 24, y, 0, 36, h, ADS[("hotel", "pinebrook", "fuel", "bolt", "kestrel")[int(y // 34) % 5]], 270); y += h + 6
    a.box(0, 196, 0, 47, 8, 41, "neonamber", "Neon", glow=True, **D); a.cyl(0, 213, 0, 1.4, 50, "silver", "Metal", **D); a.ball(0, 262, 0, 7, "FFE08A", "Neon", glow=True, **D)
    lib[a.name] = a
    a = Asset("RedSteps", "Towers")
    for k in range(9):
        a.box(0, 0, -16 + k * 4, 54, 1.6 + k * 1.6, 4.05, "C4262E", "SmoothPlastic", collide=k in (0, 3, 6, 8)); a.box(0, 1.5 + k * 1.6, -17.9 + k * 4, 54, 0.14, 0.3, "FFB9A8", "Neon", glow=True, **D)
    for s in (-1, 1):
        a.box(s * 27.4, 0, 2, 0.8, 15, 38, "33383E", "Metal", collide=False)
    lib[a.name] = a

    # ---------------------------------------------- brick warehouses for Pier Side
    for name, wall in (("PierHouseRed", "7A3F33"), ("PierHouseTan", "93745A"), ("PierHouseDark", "54443E")):
        a = Asset(name, "Towers")
        a.slots = {}
        st = dict(wall=wall, mat="Brick", base=wall, trim="bone", glass="2A343B", bay=15, pier=6, fh=13, win=7.6, sash=True)
        a.box(0, 0, 0, 97.4, 18, 79.4, wall, "Brick"); a.box(0, 17, 0, 99, 1.1, 81, "bone", "Limestone", **D)
        for i in range(3):
            x = (i - 1) * 31
            a.box(x, 0, -39.9, 18, 13.4, 0.6, "edge", "Metal", **D); a.box(x, 0, -40.2, 16, 12.4, 0.5, ("garagepale", "bluesteel", "garagepale")[i], "CorrodedMetal" if i == 1 else "Metal", **D)
            for k in range(4):
                a.box(x, 2.4 + k * 2.6, -40.5, 16, 0.2, 0.2, "edge", **D)
            a.box(x, 14, -42.6, 20, 0.6, 6, "edge", "Metal", **D)
        a.text(0, 14.9, -40.3, 60, 2.4, "FREIGHT", "trim", "ink")
        y = shell(a, 18, 96, 78, 4, st, fx); cap(a, y, 96, 78, st)
        water_tank(a, 26, y + 1.6, 10); a.box(-20, y + 1.6, 12, 26, 9, 22, wall, "Brick", collide=False)
        lib[name] = a


def props(lib):
    a = Asset("SignalCity")                               # yellow lights on a steel arm. Same layout as "Signal"
    a.cyl(0, 0, 0, 1.8, 1.6, "ash", "Metal"); a.cyl(0, 1.6, 0, 0.9, 21, "ash", "Metal"); a.tube((0, 19.4, 0), (-20.4, 20.4, 0), 0.55, "ash", "Metal", **D)
    for x, y in ((-11, 15.6), (-19, 16.0)):
        a.box(x, y, -0.5, 1.9, 5.2, 1.5, "E0A526", "Metal", **D)
        for k, (n, c) in enumerate((("Green", "2F5A45"), ("Amber", "6B5530"), ("Red", "6B3330"))):
            a.cyl(x, y + 0.95 + k * 1.65, -1.3, 1.35, 0.3, c, axis="z", name=n, **D)
    a.box(-1.2, 8, -0.3, 1.9, 2.4, 1.5, "E0A526", "Metal", **D); a.box(-1.2, 8.5, -1.1, 1.3, 1.4, 0.15, "F4F1EA", "Neon", glow=True, **D)
    a.box(-4.6, 17.5, 0, 6.6, 1.5, 0.2, "enamelgreen", "Metal", **D)
    lib[a.name] = a
    a = Asset("CrowdBarrier")
    for y in (0.7, 3.9):
        a.box(0, y, 0, 10, 0.3, 0.3, "silver", "Metal", **D)
    for k in range(9):
        a.box(-4.85 + k * 1.21, 0.7, 0, 0.3 if k in (0, 8) else 0.14, 3.3, 0.14, "silver", "Metal", **D)
    for x in (-3.6, 3.6):
        a.box(x, 0, 0, 0.3, 0.3, 3, "silver", "Metal", **D)
    lib[a.name] = a
    a = Asset("SteamStack")                               # street works chimney; the client adds the steam
    for k in range(5):
        a.cyl(0, k * 2.2, 0, 2.6, 2.2, "E8662E" if k % 2 == 0 else "trim", **D)
    a.cyl(0, 0, 0, 5, 0.5, "charcoal", "Metal", **D)
    lib[a.name] = a
    a = Asset("SubwayEntrance", "Roadside")
    a.box(0, 0.02, 0, 9, 0.1, 18, "ink", **D)
    for x in (-4.8, 4.8):
        for y in (1.4, 3.4):
            a.box(x, y, 0, 0.3, 0.3, 18.6, "enamelgreen", "Metal", **D)
        for k in range(4):
            a.box(x, 0, -9 + k * 6, 0.5, 3.7, 0.5, "enamelgreen", "Metal", collide=k in (0, 3))
        a.cyl(x, 0, -9.4, 0.5, 9.4, "enamelgreen", "Metal", **D); a.ball(x, 10.2, -9.4, 1.9, "9BE3B4", "Neon", glow=True, **D)
    a.box(0, 0, 9.2, 9.6, 3.7, 0.4, "enamelgreen", "Metal"); a.text(0, 7, -9.4, 9.2, 2, "SUBWAY", "trim", "ink", key="static")
    lib[a.name] = a
    a = Asset("FoodCart", "Roadside", ); a.slots = dict(accent="enamel")
    a.box(0, 1.5, 0, 7.4, 3.6, 3.6, "silver", "Metal"); a.box(0, 3.4, -1.9, 7, 1.4, 0.1, "@accent", **D)
    for x in (-2.4, 2.4):
        a.cyl(x, 1.1, -1.4, 2.2, 0.4, "rubber", axis="z", **D)
    a.cyl(1.4, 5, 0.4, 0.25, 5, "silver", "Metal", **D); a.hipped(1.4, 9, 0.4, 8.4, 1.9, 8.4, "@accent", "Fabric", trim=None, snow=False); a.text(0, 3.45, -2.05, 6, 1.2, "HOT DOGS", "trim", "enamel", key="static")
    lib[a.name] = a
    a = Asset("NewsStand", "Roadside")
    a.box(0, 0, 0, 13, 9, 6.6, "forest", "Metal"); a.box(0, 9, -0.8, 14, 0.8, 9, "edge", "Metal", collide=False); a.box(0, 3, -3.4, 10.6, 4.6, 0.3, "5A6A70", "Glass", glass=True, name="Glass", **D)
    a.box(0, 2.4, -4.2, 11.6, 0.4, 1.8, "timber", "Wood", **D); a.text(0, 7.8, -3.5, 11, 1.5, "NEWS", "trim", "ink", key="static")
    lib[a.name] = a
    a = Asset("Flagpole", "Roadside"); a.slots = dict(flag="navyblue")
    a.cyl(0, 0, 0, 0.6, 30, "silver", "Metal"); a.ball(0, 30.3, 0, 1, "mustard", "Metal", **D); a.box(4.1, 23, 0, 7.6, 5.4, 0.15, "@flag", "SmoothPlastic", **D)
    lib[a.name] = a


# ================================================================== plan
def in_park(x, z):
    return PARK[0] < x < PARK[1] and PARK[2] < z < PARK[3]


def lay_roads(R):
    for x, name in zip(AVENUES, AVENUE_NAMES):
        zs = [z for z in STREETS if not (x == 0 and z < PARK[3])]
        R.road([(x, z) for z in zs], MAIN, "main", name=name)
    for z, name in zip(STREETS, STREET_NAMES):
        if z == -720:
            R.road([(-900, z), (-600, z), (-300, z)], STREET, "street", name=name); R.road([(300, z), (600, z), (900, z)], STREET, "street", name="East 70th Street")
        else:
            R.road([(x, z) for x in AVENUES if not (z == -960 and x == 0)], STREET, "street", name=name)
    # winding drives through the park; they meet in the middle
    R.road([(0, -480), (0, -530), (-34, -590), (-62, -655), (-40, -720)], LANE, "drive", 24, "Green Drive")
    R.road([(-300, -720), (-248, -720), (-180, -765), (-40, -720), (90, -660), (190, -690), (248, -720), (300, -720)], LANE, "drive", 24, "Lakeside Drive")
    R.road([(-900, 0), (BRIDGE, 0)], MAIN, "main", name="Manhaven Bridge")


def block(R, cx, cz):
    """Pavement of one block: parking lanes along the avenues, with the corners built out to the crossings."""
    g = R.g
    g.box(cx, -0.55, cz, BW + 2 * PARKING, 0.5, BD, "tarmac", "Asphalt", name="Road")
    for col, mat, i, top in (("concrete", "Concrete", 0, SLAB - 0.03), ("slabgrey", "Pavement", 0.9, SLAB)):
        g.box(cx, -0.5, cz, BW - 2 * i, top + 0.5, BD - 2 * i, col, mat, name="Pavement")
        for s in (-1, 1):
            for e in (-1, 1):
                z0, z1 = BD / 2 - 28 + i, BD / 2 - PARKING
                g.box(cx + s * (BW / 2 + PARKING / 2 - i), -0.5, cz + e * (z0 + z1) / 2, PARKING, top + 0.499, z1 - z0, col, mat, name="Pavement")
                g.cyl(cx + s * BW / 2, -0.5, cz + e * (BD / 2 - PARKING), 2 * (PARKING - i), top + 0.497, col, mat, name="Pavement")
    R.pads.append((cx, cz, BW + 2 * PARKING, BD, 0))


def furnish(R, cx, cz, trees="TreeMaple", cars=3):
    """Trees, lamps and the usual clutter round a block, and cars in its parking lanes."""
    fx, top = R.fx, SLAB
    for s in (-1, 1):
        for k in range(3):                                # along the streets
            x = cx + (k - 1) * 62
            R.g.box(x, top - 0.1, cz + s * (BD / 2 - 4.4), 5, 0.13, 5, "earth", "Ground", name="Path"); R.place(trees, x, cz + s * (BD / 2 - 4.4), 0, top, scale=round(fx.uniform(0.62, 0.78), 2))
        R.place("StreetLamp", cx - s * 31, cz + s * (BD / 2 - 2.6), 0 if s < 0 else 180, top)
        for k in range(2):                                # along the avenues
            z = cz + (k - 0.5) * 84
            R.g.box(cx + s * (BW / 2 - 4.4), top - 0.1, z, 5, 0.13, 5, "earth", "Ground", name="Path"); R.place(trees, cx + s * (BW / 2 - 4.4), z, 0, top, scale=round(fx.uniform(0.68, 0.84), 2))
        R.place("StreetLamp", cx + s * (BW / 2 - 2.6), cz + s * 8, 90 if s < 0 else -90, top)
        R.place("HydrantRed", cx + s * (BW / 2 - 2.4), cz - s * 22, 0, top)
        R.place(fx.choice(("Bin", "PostBox", "Bin")), cx + s * 78, cz + s * (BD / 2 - 3), 180 if s > 0 else 0, top)
    if fx.random() < 0.3:
        R.place("SteamStack", cx + fx.choice((-1, 1)) * (BW / 2 + PARKING / 2), cz + fx.uniform(-10, 10), 0, -0.05); cars -= 1
    spots = [(s, k) for s in (-1, 1) for k in range(-3, 4) if abs(k) > 0]
    fx.shuffle(spots)
    for s, k in spots[:max(0, cars)]:
        R.place(fx.choice(("ParkedCab", "ParkedCoral", "ParkedNavy", "ParkedCream", "ParkedCab", "ParkedVan")), cx + s * (BW / 2 + PARKING / 2), cz + k * 19, 0 if s < 0 else 180, -0.05)


def corner_things(R, cx, cz):
    fx = R.fx
    kind = fx.choice(("SubwayEntrance", "FoodCart", "NewsStand", "BusShelter", None, None))
    if kind:
        s = fx.choice((-1, 1))
        x, z = cx + s * 46, cz + s * (BD / 2 - (7 if kind != "SubwayEntrance" else 7.4))
        R.place(kind, x, z, (0 if s < 0 else 180) if kind != "SubwayEntrance" else 90, SLAB, paint=dict(accent=fx.choice(("enamel", "forest", "navyblue"))) if kind == "FoodCart" else None)


NAMES = dict(Restaurant=FOOD, Shop=SHOPS, Office=WORK, House=FLATS, Warehouse=DEPOTS)


def plot(R, cx, cz, dx, dz, w, d, floors, st, kind, fronts):
    """One building on a block, with a delivery stop at the kerb in front of it while there are names left."""
    name = next(NAMES[kind], None)
    key = "Metro%03d" % (len(R.built) + 1)
    building(R.lib, key, w, d, floors, st, R.fx, fronts, kind, name.upper() if name else None)
    R.built.append(key)
    R.place(key, cx + dx, cz + dz, 0, SLAB)
    if name:
        ax, az = {0: (0, -1), 90: (-1, 0), 180: (0, 1), 270: (1, 0)}[fronts[0]]
        R.stop(name, kind, *R.nearest(cx + dx + ax * (w / 2 + 30) if ax else cx + dx, cz + dz + az * (d / 2 + 30) if az else cz + dz))


def ordinary(R, cx, cz, i, j):
    """Two to five buildings that fill a block. Tall in the middle of the island, lower towards the park and the water."""
    fx = R.fx
    away = math.hypot((cx + 40) / 1000, (cz - 100) / 900)
    tall = 31 - 24 * min(1, away) + (7 if j == 6 else 0)
    old = BRICKS + STONES
    new = WHITES + DARKS + GLASSES
    W_, D_ = BW - 2 * WALK, BD - 2 * WALK
    def style(floors):
        return fx.choice(new if fx.random() < (0.62 if floors > 16 else 0.18) else old)
    def floors(k=1.0):
        return max(5, round(tall * k * fx.uniform(0.62, 1.1)))
    kinds = lambda f: fx.choice(("Office", "Office", "House") if f > 14 else ("Restaurant", "Shop", "House", "Restaurant", "Shop"))
    plan = (i * 3 + j * 5) % 4
    if plan == 0:                                         # four quarters
        for sx in (-1, 1):
            for sz in (-1, 1):
                w, d = W_ / 2 - 1.5, D_ / 2 - 1.5
                f = floors()
                plot(R, cx, cz, sx * (w / 2 + 1.5), sz * (d / 2 + 1.5), w, d, f, style(f), kinds(f), (0 if sz < 0 else 180, 90 if sx < 0 else 270))
    elif plan == 1:                                       # a tall one and two beside it
        s = fx.choice((-1, 1))
        f = floors(1.15)
        plot(R, cx, cz, s * W_ / 4 + s, 0, W_ / 2 - 2, D_ - 14, f, style(f), "Office", (90 if s < 0 else 270, 0, 180))
        for sz in (-1, 1):
            f = floors(0.6)
            plot(R, cx, cz, -s * W_ / 4 - s, sz * D_ / 4, W_ / 2 - 2, D_ / 2 - 2, f, style(f), kinds(f), (0 if sz < 0 else 180, 90 if s > 0 else 270))
    elif plan == 2:                                       # three narrow fronts on one street, one long building on the other
        s = fx.choice((-1, 1))
        for k in (-1, 0, 1):
            f = floors(0.55)
            w = W_ / 3 - 2
            plot(R, cx, cz, k * W_ / 3, s * (D_ / 4 + 1), w, D_ / 2 - 2, f, fx.choice(old), kinds(f), ((0 if s < 0 else 180),) + ((90 if k < 0 else 270,) if k else ()))
        f = floors(0.9)
        plot(R, cx, cz, 0, -s * (D_ / 4 + 1), W_, D_ / 2 - 2, f, style(f), kinds(f), (180 if s < 0 else 0, 90, 270))
    else:                                                 # one tower on its own forecourt, one low building
        s = fx.choice((-1, 1))
        f = floors(1.25)
        plot(R, cx, cz, s * 30, 0, 118, 112, f, fx.choice(new), "Office", (0, 180, 90, 270))
        R.g.box(cx + s * 30, SLAB - 0.1, cz, 140, 0.16, D_, "ash", "Granite", name="Path")
        for sz in (-1, 1):
            for k in (-1, 1):
                R.place("Planter", cx + s * 30 + k * 40, cz + sz * 70, 0, SLAB + 0.06, paint=dict(tub="slabgrey"))
        f = floors(0.5)
        plot(R, cx, cz, -s * 74, 0, 54, D_ - 6, f, fx.choice(old), kinds(f), (90 if s > 0 else 270, 0, 180))


def terrace(R, cx, cz, street_a, street_b, n0):
    """Brownstones along both streets of a block, gardens between, a door to deliver to at every other house."""
    fx = R.fx
    for s, street in ((-1, street_a), (1, street_b)):
        key = "Terrace%d" % (n0 % 3)
        if key not in R.lib:
            brownstones(R.lib, key, 8, random.Random(n0))
        z = cz + s * (BD / 2 - WALK - 8 - 23)
        R.place(key, cx, z, 0 if s < 0 else 180, SLAB)
        for k in (0, 2, 5, 7):
            x = cx + (k - 3.5) * 25
            R.stop("%d West %s" % (n0 * 8 + k * 2 + (1 if s < 0 else 2), street), "House", *R.nearest(x, cz + s * (BD / 2 + 8)))
        n0 += 1
    R.g.box(cx, SLAB - 0.1, cz, 190, 0.18, 40, "townlawn", "LeafyGrass", name="Lawn")
    for k in range(5):
        R.place(fx.choice(("TreeBirch", "TreeOak", "TreeMaple")), cx + (k - 2) * 40, cz + fx.uniform(-8, 8), 0, SLAB + 0.08, scale=round(fx.uniform(0.7, 0.9), 2))


def beacon_square(R, cx, cz):
    """The bright square: screens all round, red steps, cafe tables behind crowd barriers."""
    top = SLAB
    R.place("BeaconTower", cx + 10, cz + 52, 0, top); R.place("RedSteps", cx + 10, cz + 6, 0, top)
    R.g.box(cx, top - 0.1, cz - 20, BW - 26, 0.14, 128, "tanbrick", "Brick", name="Path")
    for k in range(6):
        R.place("CafeTable", cx - 74 + k * 29, cz - 54 + (k % 2) * 16, 0, top + 0.04, paint=dict(accent="enamel"))
    for k in range(4):
        R.place("Planter", cx - 66 + k * 44, cz - 32, 0, top + 0.04, paint=dict(tub="slabgrey"))
    for k in range(9):
        R.place("CrowdBarrier", cx - BW / 2 + 4, cz - 62 + k * 11, 90, top)
    for k in range(6):
        R.place("CrowdBarrier", cx - 46 + k * 18, cz - BD / 2 + 4, 0, top)
    for s in (-1, 1):
        R.place("FoodCart", cx + s * 84, cz - 10, 0, top + 0.04, paint=dict(accent="enamel" if s < 0 else "forest"))
        R.place("NewsStand", cx + 10 + s * 66, cz + 56, 0, top)
        for k in range(2):
            R.place("StreetLamp", cx + s * (BW / 2 - 2.6), cz + (k - 0.5) * 90, 90 if s < 0 else -90, top)
    R.place("SubwayEntrance", cx - 70, cz + 88, 90, top)
    R.stop("Beacon Square", "Shop", *R.nearest(cx - 150, cz - 20)); R.stop("Beacon Box Office", "Office", *R.nearest(cx + 40, cz + 118))


def screens(R, cx, cz):
    """Billboards on the buildings that look on to Beacon Square."""
    a = Asset("Screens", "Towers")
    # west side of Grand Avenue, facing the square across the road
    x = -(MAIN + PARKING + WALK) + 2.4
    for z, w, y, h, k in ((44, 60, 24, 34, "crumb"), (44, 60, 62, 46, "kestrel"), (118, 56, 24, 60, "hotel"), (186, 62, 24, 34, "courier"), (186, 62, 62, 40, "bolt"), (118, 56, 90, 36, "fuel")):
        ad(a, x, y, z, w, h, ADS[k], 270)
    # north of 40th Street and south of 30th Street
    for sx, w, y, h, k in ((74, 62, 24, 38, "pinebrook"), (142, 56, 24, 70, "meteors"), (212, 66, 24, 38, "fuel"), (74, 62, 66, 30, "hotel")):
        ad(a, sx, y, -(STREET + WALK) + 2.4, w, h, ADS[k], 180)
    for sx, w, y, h, k in ((80, 70, 24, 38, "bank"), (160, 66, 24, 52, "kestrel"), (228, 48, 24, 60, "harbor")):
        ad(a, sx, y, 240 + STREET + WALK - 2.4, w, h, ADS[k], 0)
    R.lib[a.name] = a
    R.place(a.name, 0, 0, 0, SLAB)


def lantern_plaza(R, cx, cz):
    top, g = SLAB, R.g
    st = dict(GLASSES[0], wall="9A958B", mat="Limestone", pier=4.4, bay=11, win=9)
    plot(R, cx, cz, 30, 50, 134, 60, 30, st, "Office", (0, 180, 90, 270))
    g.box(cx, top - 0.1, cz - 26, 200, 0.15, 86, "slabgrey", "Pavement", name="Path"); g.box(cx, top - 0.1, cz - 32, 74, 0.2, 44, "B9D3DE", "Ice", name="Path")
    for s in (-1, 1):
        g.box(cx, top, cz - 32 + s * 22.6, 76, 1.6, 1, "C9A24A", "Metal", collide=False, name="Path"); g.box(cx + s * 37.6, top, cz - 32, 1, 1.6, 44, "C9A24A", "Metal", collide=False, name="Path")
        for k in range(5):
            R.place("Flagpole", cx + s * 46, cz - 52 + k * 10, 0, top, paint=dict(flag=("enamel", "navyblue", "mustard", "enamelgreen", "bluesteel")[k]))
        R.place("Bench", cx + s * 66, cz - 32, 90 * s, top + 0.05)
    R.place("TreeSpruce", cx, cz + 6, 0, top, scale=1.75); tree_lights(R, cx, top, cz + 6)
    R.stop("Lantern Plaza", "Shop", *R.nearest(cx, cz - 120))


def park(R):
    """Central Green: lawns and woods round a lake, on real ground."""
    fx, g = R.fx, R.g
    R.lakes += [(130, -820, 62), (180, -860, 48), (84, -858, 40)]
    x0, x1, z0, z1 = PARK
    for z, off in ((z0 + STREET, 1), (z1 - STREET, -1)):  # pavement and a low wall along the edges
        for s in (-1, 1):
            a, b = (30, x1 - MAIN) if off < 0 else (0, x1 - MAIN)
            g.box(s * (a + b) / 2, -0.6, z + off * 6, b - a, 1.1, 12, "slabgrey", "Pavement", name="Pavement"); g.box(s * (a + b + 6) / 2, 0, z + off * 12.6, b - a - 34, 2.6, 1.4, "stonedark", "Cobblestone", name="Parapet")
            R.pads.append((s * (a + b) / 2, z + off * 7, b - a, 16, 0))
            for k in range(4):
                R.place("StreetLamp", s * (a + 34 + k * 64), z + off * 3, 0 if off < 0 else 180, SLAB); R.place("Bench", s * (a + 62 + k * 58), z + off * 9.4, 0 if off < 0 else 180, SLAB)
    for x, off in ((x0 + MAIN, 1), (x1 - MAIN, -1)):
        for lo, hi in ((z0 + STREET + 12, -720 - 34), (-720 + 34, z1 - STREET - 12)):
            g.box(x + off * 6, -0.6, (lo + hi) / 2, 12, 1.1, hi - lo, "slabgrey", "Pavement", name="Pavement"); g.box(x + off * 12.6, 0, (lo + hi) / 2, 1.4, 2.6, hi - lo - 6, "stonedark", "Cobblestone", name="Parapet")
            R.pads.append((x + off * 7, (lo + hi) / 2, 16, hi - lo, 0))
            for k in range(3):
                R.place("StreetLamp", x + off * 3, lo + 30 + k * 70, 90 if off < 0 else -90, SLAB)
    for x, z, kind, r in ((-190, -590, "Gazebo", 18), (120, -570, "Fountain", 18)):
        g.cyl(x, -0.9, z, 52, 0.7, "tanbrick", "Brick", name="Path"); R.place(kind, x, z, 0, -0.2); R.solid.append((x, z, 28)); R.pads.append((x, z, 56, 56, 0))
        for k in range(6):
            an = math.radians(k * 60 + 30)
            R.place("Bench", x + math.sin(an) * 23, z + math.cos(an) * 23, math.degrees(an), -0.2)
    n, tries = 0, 0
    while n < 150 and tries < 900:
        tries += 1
        n += R.tree(fx.choice(("TreeOak", "TreeMaple", "TreeOak", "TreeMaple", "TreeBirch", "TreePine")), fx.uniform(x0 + 48, x1 - 48), fx.uniform(z0 + 44, z1 - 44), 5)
    for _ in range(40):
        x, z = fx.uniform(x0 + 48, x1 - 48), fx.uniform(z0 + 44, z1 - 44)
        if R.clear(x, z, 4):
            R.place("Bush", x, z, 0)
    R.stop("Green Cafe", "Restaurant", *R.nearest(-150, -500)); R.stop("Park Boathouse", "Restaurant", *R.nearest(60, -690))
    print("park trees", n)


def waterfront(R):
    """Promenade and sea wall round the island."""
    g, fx = R.g, R.fx
    x0, x1, z0, z1 = SHORE
    gate = MAIN + 6                                       # the way out to the bridge
    runs = [((x0 + -900 - MAIN) / 2, (z0 - gate) / 2, 30, -gate - z0), ((x0 + -900 - MAIN) / 2, (z1 + gate) / 2, 30, z1 - gate), ((x1 + 900 + MAIN) / 2, 0, 30, z1 - z0),
            (0, (z0 - 960 - STREET) / 2, 1800 + 2 * MAIN, 30), (0, (z1 + 960 + STREET) / 2, 1800 + 2 * MAIN, 30)]
    for x, z, w, d in runs:
        g.box(x, -0.5, z, w, SLAB + 0.5, d, "slabgrey", "Pavement", name="Pavement"); R.pads.append((x, z, w, d, 0))
        long, out = max(w, d), (math.copysign(1, x) if d > w else 0, math.copysign(1, z) if w > d else 0)
        ex, ez = x + out[0] * 14.2, z + out[1] * 14.2
        g.box(ex, -16, ez, 1.8 if d > w else w, 18.4, d if d > w else 1.8, "stonedark", "Limestone", name="Parapet"); g.box(ex, 2.4, ez, 2.6 if d > w else w, 0.5, d if d > w else 2.6, "bone", "Limestone", collide=False, name="Parapet")
        n = int(long / 120)
        for k in range(n):
            o_ = (k + 0.5 - n / 2) * long / n
            px, pz = (x, z + o_) if d > w else (x + o_, z)
            face = heading(*out)
            R.place("TownLamp", px + out[0] * 8, pz + out[1] * 8, 0, SLAB); R.place(fx.choice(("Bench", "Bench", "Planter")), px + out[0] * 6 + (0 if d > w else 40), pz + out[1] * 6 + (40 if d > w else 0), face, SLAB)
            R.g.box(px - out[0] * 9 + (0 if d > w else 20), SLAB - 0.1, pz - out[1] * 9 + (20 if d > w else 0), 5, 0.13, 5, "earth", "Ground", name="Path")
            R.place("TreeBirch" if k % 2 else "TreeOak", px - out[0] * 9 + (0 if d > w else 20), pz - out[1] * 9 + (20 if d > w else 0), 0, SLAB, scale=0.7)
    # corners of the outermost roads
    for s in (-1, 1):
        for e in (-1, 1):
            g.box(s * (900 + MAIN / 2), -0.56, e * (960 + STREET / 2), MAIN, 0.5, STREET, "tarmac", "Asphalt", name="Road")


def bridge(R):
    """The suspension bridge you arrive on. Cables hang from two steel towers; the far end is a turning circle."""
    g = R.g
    a0, a1 = BRIDGE, SHORE[0] + 2
    mid, ln = (a0 + a1) / 2, a1 - a0
    g.box(mid, -5.6, 0, ln, 4.9, 2 * MAIN + 18, "bluesteel", "Metal", name="Shoulder")
    g.box(SHORE[0] + 15, -0.55, 0, 40, 0.5, 2 * MAIN + 14, "slabgrey", "Pavement", name="Shoulder")
    for s in (-1, 1):
        z = s * (MAIN + 3)
        g.box(mid, -0.7, z, ln, 1.3, 5.6, "slabgrey", "Concrete", name="Pavement"); g.box(mid, 0, s * (MAIN + 6.4), ln, 3.4, 1, "bluesteel", "Metal", name="Parapet"); g.box(mid, 3.4, s * (MAIN + 6.4), ln, 0.5, 1.6, "ash", "Metal", collide=False, name="Parapet")
        g.box(SHORE[0] + 14, -0.5, s * (MAIN + 5.4), 32, 4, 2, "bone", "Limestone", name="Parapet")
    towers = (-1390, -1090)
    for x in towers:
        for s in (-1, 1):
            z = s * (MAIN + 10)
            g.box(x, -30, z, 11, 34, 13, "stonedark", "Limestone", name="Pier"); g.box(x, 4, z, 7, 150, 7, "bluesteel", "Metal", name="Pier"); g.box(x, 153, z, 9, 5, 9, "ash", "Metal", collide=False, name="Pier"); g.ball(x, 160.5, z, 3, "neonred", "Neon", glow=True, name="Glow", **D)
        for y, h in ((40, 8), (92, 7), (144, 8)):
            g.box(x, y, 0, 6, h, 2 * MAIN + 20, "bluesteel", "Metal", collide=False, name="Pier")
        for y0, y1 in ((48, 92), (99, 144)):
            for s in (-1, 1):
                g.tube((x, y0, -s * (MAIN + 7)), (x, y1, s * (MAIN + 7)), 2, "bluesteel", "Metal", name="Pier", **D)
    # cables: anchor, tower, sag, tower, anchor
    for s in (-1, 1):
        z = s * (MAIN + 10)
        points = []
        spans = ((a0, 6, towers[0], 156, 10, 5), (towers[0], 156, towers[1], 156, 118, 12), (towers[1], 156, a1 + 30, 6, 10, 6))
        for xa, ya, xb, yb, sag, n in spans:
            points += [(xa + (xb - xa) * k / n, ya + (yb - ya) * k / n - sag * 4 * (k / n) * (1 - k / n), z) for k in range(n)]
        points.append((a1 + 30, 6, z))
        for p, q in zip(points, points[1:]):
            g.tube(p, q, 1.5, "bluesteel", "Metal", name="Pier", **D)
        for p in points[1:-1]:
            if p[1] > 8 and all(abs(p[0] - x) > 4 for x in towers):
                g.box(p[0], 3, z, 0.4, p[1] - 3, 0.4, "ash", "Metal", name="Pier", **D)
    # turning circle
    c = BRIDGE - 34
    g.cyl(c, -0.56, 0, 116, 0.5, "tarmac", "Asphalt", name="Road"); g.cyl(c, -6, 0, 124, 5.3, "slabgrey", "Concrete", name="Shoulder"); g.cyl(c, -40, 0, 60, 34, "stonedark", "Limestone", name="Pier")
    for k in range(20):
        an = math.radians(k * 18)
        x, z = c + math.cos(an) * 60, math.sin(an) * 60
        if not (math.cos(an) > 0 and abs(z) < MAIN + 9):
            g.box(x, -1, z, 19.4, 4.4, 1.6, "bone", "Limestone", ry=-math.degrees(an) + 90, name="Parapet")
    R.place("Gantry", -1490, 0, 90, -0.4, sign="WELCOME TO MANHAVEN"); R.place("Gantry", -1000, 0, 270, -0.4, sign="PINEBROOK BY FERRY")


def skyline(far):
    """The other shores: pale blocks in the haze. Always loaded, so from Pinebrook's docks the city shows on the horizon."""
    fx = random.Random(91)
    soft = dict(collide=False, shadow=False)
    for x, z, w, d in ((200, -2050, 3600, 500), (300, 2150, 3400, 500), (2150, 0, 520, 3400)):
        far.box(x, -10, z, min(w, 2048), 12, min(d, 2048), "ridgemid", name="Land", **soft)
        for k in range(15):
            px, pz = x + fx.uniform(-0.5, 0.5) * min(w, 2048), z + fx.uniform(-0.4, 0.4) * min(d, 2048)
            h, b = fx.uniform(70, 330), fx.uniform(70, 150)
            col = fx.choice(("8D9AA3", "98A3AA", "A3ABAF", "87929B"))
            far.box(px, 0, pz, b, h, b * 0.8, col, name="Tower", **soft)
            if h > 200:
                far.box(px, h, pz, b * 0.6, h * 0.28, b * 0.5, col, name="Tower", **soft)
    for x in (10232, 12280):                              # the sea goes on past the island
        for z in range(-7300, 7400, 2048):
            far.box(x + 1024 - OFFSET, -7.2, z + 1024, 2048, 3, 2048, "farsea", "SmoothPlastic", name="Sea", **soft)


def build(lib):
    g, far = Asset("Ground", "City"), Asset("Backdrop", "City")
    R = Region(g, far, lib)
    R.fx, R.built = random.Random(1811), []
    props(lib); landmarks(lib, random.Random(12))
    lay_roads(R)
    bad = R.crossings()
    assert not bad, bad[:3]
    links = {}
    for a, b, _ in R.edges:
        links.setdefault(a, []).append(b); links.setdefault(b, []).append(a)
    for x in AVENUES:
        for z in STREETS:
            if (x, z) in R.index and len(links[R.I(x, z)]) > 2:
                R.signals.add(R.I(x, z))
    draw_roads(R)
    for i in R.signals:                                   # an arm for every road that comes in
        x, z = R.at(i)
        for dx, dz, ry in ((0, 1, 0), (1, 0, 90), (0, -1, 180), (-1, 0, 270)):
            if any((R.at(j)[0] - x) * -dx + (R.at(j)[1] - z) * -dz > 60 for j in links[i]):
                mine, other = (MAIN, STREET) if dz else (STREET, MAIN)
                px, pz = x + dx * (other + 4) + dz * (mine + 4), z + dz * (other + 4) - dx * (mine + 4)
                R.place("SignalCity", px, pz, ry, SLAB)
    waterfront(R); bridge(R)
    # a green cycle lane down two avenues, a red bus lane along the park
    for name, col in (("Union Avenue", "3E7F55"), ("Fulmar Avenue", "3E7F55"), ("60th Street", "8E3A36")):
        ids = R.named(name)
        for a, b in zip(ids, ids[1:]):
            half = R.half(a, b)
            p, q = R.beside(a, b, 0.17, 1, half - 4.6), R.beside(a, b, 0.83, 1, half - 4.6)
            R.strip(p[:2], q[:2], 5.4, 0.025, 0.05, col, "SmoothPlastic", "Marking", collide=False)
    homes = 0
    for i in range(6):
        for j in range(8):
            cx, cz = -750 + 300 * i, -840 + 240 * j
            if in_park(cx, cz):
                continue
            block(R, cx, cz)
            trees, cars = R.fx.choice(("TreeMaple", "TreeOak", "TreeMaple")), 2 + (i + j) % 2
            if (i, j) == (3, 4):
                beacon_square(R, cx, cz); screens(R, cx, cz); continue
            if (i, j) == (2, 3):
                R.place("CrownTower", cx, cz, 0, SLAB); R.stop("Crown Tower", "Office", *R.nearest(cx, cz - 118)); R.stop("Crown Tower Observatory", "Office", *R.nearest(cx - 150, cz))
            elif (i, j) == (4, 3):
                lantern_plaza(R, cx, cz)
            elif (i, j) == (4, 4):
                R.place("GrandTerminal", cx, cz, 0, SLAB); R.stop("Grand Terminal", "Office", *R.nearest(cx - 30, cz - 118)); R.stop("Terminal Oyster Bar", "Restaurant", *R.nearest(cx + 30, cz + 118))
            elif (i, j) == (2, 6):
                R.place("Exchange", cx, cz - 14, 0, SLAB); R.stop("Manhaven Exchange", "Office", *R.nearest(cx, cz - 118))
                for s in (-1, 1):
                    R.place("Flagpole", cx + s * 74, cz - 64, 0, SLAB); R.place("TreeOak", cx + s * 84, cz + 20, 0, SLAB, scale=0.8)
            elif (i, j) in ((5, 5), (5, 6), (5, 7), (4, 7)):
                for sx, sz in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
                    name = next(DEPOTS, None) if sx == sz else None
                    x, z = cx + sx * 51, cz + sz * 45
                    R.place(("PierHouseRed", "PierHouseTan", "PierHouseDark")[(i + j + (sx + 1) + sz) % 3], x, z, 0 if sz < 0 else 180, SLAB, sign=name.upper() if name else None)
                    if name:
                        R.stop(name, "Warehouse", *R.nearest(x, cz + sz * 118))
                    R.place("Pallet", x + 24, cz + sz * 92, R.fx.randrange(90), SLAB)
            elif (i, j) in ((0, 2), (0, 3), (0, 4), (0, 5), (1, 5)):
                terrace(R, cx, cz, STREET_NAMES[j], STREET_NAMES[j + 1], homes); homes += 2
                trees = "TreeOak"
            else:
                ordinary(R, cx, cz, i, j)
            furnish(R, cx, cz, trees, cars)
            if (i, j) not in ((4, 3), (4, 4)):
                corner_things(R, cx, cz)
    park(R)
    skyline(far)
    loop = router(R)
    loops = [loop(*p) for p in (
        ((-900, -960), (900, -960), (900, 960), (-900, 960)), ((900, 720), (-600, 720), (-600, -720), (-900, -720), (-900, 480), (900, 480)),
        ((-300, -480), (300, -480), (300, 240), (-300, 240)), ((0, -480), (0, 960), (300, 960), (300, -480)), ((0, 960), (0, -480), (-300, -480), (-300, 960)),
        ((-600, -240), (600, -240), (600, 0), (-600, 0)), ((600, -960), (600, 960), (300, 960), (300, 480), (600, 480), (600, 0), (300, 0), (300, -960)),
        ((-300, -960), (-300, 0), (0, 0), (0, 480), (-600, 480), (-600, -960)), ((0, 0), (0, 240), (600, 240), (600, -240), (300, -240), (300, 0)),
        ((-900, -240), (0, -240), (0, 0), (-900, 0)))]
    x0, x1, z0, z1 = SHORE
    shift = lambda x: round(x + OFFSET, 1)
    areas = [("town", OFFSET, 0, x1 - x0, z1 - z0), ("park", OFFSET, -720, 600, 480)] + [("lake", x + OFFSET, z, r * 1.9, r * 1.9) for x, z, r in R.lakes]
    districts = [("Central Green", 0, -760), ("Beacon Square", 150, 170), ("Crown Tower", -150, -120), ("Grand Terminal", 470, 20), ("Brownstone Row", -720, 240), ("Pier Side", 750, 640), ("Exchange", -150, 610), ("Uptown", 600, -700),
                 ("Battery", -600, 850), ("The Bridge", -1330, 0)]
    # everything moves east together
    for a in (g, far):
        for p in a.prims:
            p["pos"][0] = round(p["pos"][0] + OFFSET, 4)
    for p in R.placements:
        p["x"] = round(p["x"] + OFFSET, 2)
    for n in R.nodes:
        n["x"] = shift(n["x"])
    for k, l in enumerate(R.locations):
        l["x"], l["id"] = shift(l["x"]), "M%02d" % (k + 1)
    world = dict(edges=[(*R.at(a), *R.at(b), half) for a, b, half in R.edges], pads=[(x + OFFSET, z, w, d, ry) for x, z, w, d, ry in R.pads], lakes=[(x + OFFSET, z, r) for x, z, r in R.lakes],
                 solid=[(x + OFFSET, z, r) for x, z, r in R.solid], shore=(x0 + OFFSET, x1 + OFFSET, z0, z1), park=(PARK[0] + OFFSET, PARK[1] + OFFSET, PARK[2], PARK[3]))
    print("Manhaven: %d buildings, %d stops, %d junctions" % (len(R.built), len(R.locations), len(R.nodes)))
    return dict(ground=g, backdrop=far, placements=R.placements, locations=R.locations, nodes=R.nodes, edges=R.edges, signals=sorted(R.signals), loops=loops, world=world,
                spawn=dict(kind="metro", x=OFFSET - 1470, z=-13), map=dict(areas=areas, districts=[(n, x + OFFSET, z) for n, x, z in districts], bounds=(OFFSET - 1720, OFFSET + 1120, -1220, 1220)))
