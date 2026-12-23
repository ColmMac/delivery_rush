"""Beyond the town: motorway ring, docks, factory, speedway, farmland and the southern lanes."""
import math
from dsl import Asset, rot
from homes import D, DS, door, plain, side_ry, window
from library import asset
from region import (GROUND, LANE, MOTORWAY, RIVER, ROAD, TRACK, X0, X1, Z0, Z1, MAIN, curve, dist, heading, move, river_x, unit)

CONIFER = ("TreePine", "TreePine", "TreeSpruce", "TreeBirch")
MIXED = ("TreeOak", "TreeMaple", "TreePine", "TreeBirch", "TreeSpruce", "Bush")


# ================================================================== models
def models():
    a = asset("Signal")                                   # mast arm: drivers look along +Z, the arm reaches over them to -X
    a.cyl(0, 0, 0, 1.7, 1.4, "charcoal", "Metal"); a.cyl(0, 1.4, 0, 0.8, 18.6, "charcoal", "Metal"); a.ball(0, 20.2, 0, 1.1, "charcoal", "Metal", **DS)
    a.tube((0, 18.2, 0), (-20, 19.4, 0), 0.6, "charcoal", "Metal", **D); a.tube((0, 14.6, 0), (-5, 18.4, 0), 0.4, "charcoal", "Metal", **DS)
    for x, y in ((-10, 15.0), (-19, 15.4), (0.1, 8.2)):
        z = -0.5 if x < 0 else -0.8
        a.box(x, y + 0.9, z, 1.9, 3.6, 1.1, "black", **D)
        for t in (0.9, 4.5):
            a.cyl(x, y + t, z, 1.9, 1.06, "black", axis="z", **DS)
        for k, (n, c) in enumerate((("Green", "2F5A45"), ("Amber", "6B5530"), ("Red", "6B3330"))):
            a.cyl(x, y + 1.05 + k * 1.65, z - 0.58, 1.3, 0.16, c, axis="z", name=n, **DS)

    a = asset("Gantry", "Roadside", sign="enamelgreen")          # motorway sign bridge
    for s in (-1, 1):
        a.cyl(s * 41, 0, 0, 2, 25, "silver", "Metal"); a.cyl(s * 41, 0, 0, 3.4, 1.4, "slabgrey", "Concrete")
    for y in (21, 24.6):
        a.cyl(0, y, 0, 0.8, 82, "silver", "Metal", axis="x", **D)
    for k in range(12):
        x = -38.5 + k * 7
        a.tube((x - 3.5, 21, 0), (x + 3.5, 24.6, 0) if k % 2 else (x - 3.5, 24.6, 0), 0.4, "silver", "Metal", **DS)
    for ry, key in ((0, "sign"), (180, "static")):
        s = Asset("s")
        s.box(17, 18, -0.9, 31, 9, 0.4, "trim", **DS); s.text(17, 18.4, -1.15, 30, 8.2, "PINEBROOK", "trim", "@sign", key=key)
        a.add(s, 0, 0, 0, ry)

    a = asset("SignPost", sign="enamelgreen")                # direction board at a junction
    for x in (-5, 5):
        a.cyl(x, 0, 0.3, 0.5, 9.6, "midgrey", "Metal", **D)
    a.box(0, 5, 0.05, 15.6, 5, 0.3, "trim", **D); a.text(0, 5.25, -0.12, 15, 4.5, "TOWN", "trim", "@sign")
    a = asset("ChevronSign")
    for x in (-2.2, 2.2):
        a.cyl(x, 0, 0.3, 0.4, 4, "midgrey", "Metal", **D)
    a.box(0, 2.2, 0, 7, 3.2, 0.3, "black", **D)
    for k in range(3):
        for s in (-1, 1):
            a.box(-2 + k * 2 + 0.35, 3.1 + s * 0.6, -0.2, 0.55, 1.75, 0.14, "trim", rz=s * 35, **DS)
    a = asset("TyreWall", tyre="enamel")                     # stacked tyres by the track: light, so they scatter
    for k in range(4):
        for h in range(3):
            a.cyl(-3.9 + k * 2.6, h * 0.95, 0, 2.5, 0.93, "@tyre" if (k + h) % 2 else "trim", "SmoothPlastic", **D)
            if h == 2:
                a.cyl(-3.9 + k * 2.6, 2.75, 0, 1.3, 0.14, "black", **DS)
    a = asset("HayBale")
    a.cyl(0, 2.3, 0, 4.6, 4.6, "C9A65A", "Grass", axis="x"); a.cyl(0, 2.3, 0, 3.6, 4.68, "B08C48", "Grass", axis="x", **DS)
    a = asset("RailFence")                                # field fence
    for x in (-6, 0):
        a.box(x, 0, 0.2, 0.8, 4.2, 0.8, "timber", "Wood", **D)
    for y in (0.9, 2.1, 3.3):
        a.box(0, y, -0.25, 12, 0.6, 0.25, "timberpale", "WoodPlanks", **DS)

    # ---------------------------------------------------------------- docks
    a = asset("DockCrane", "Docks", paint="B5532F")       # ship-to-shore crane; the boom points to +X, out over the ship
    for x in (-17, 17):
        for z in (-14, 14):
            a.cyl(x, 2.4, z, 3.2, 50, "@paint", "Metal"); a.rbox(x, 0, z, 7, 2.6, 4, 1.2, "charcoal", "Metal", corners="front")
        a.cyl(x, 40, 0, 2.2, 28, "@paint", "Metal", axis="z", **D)
        a.tube((x, 6, -14), (x, 38, 14), 1.2, "@paint", "Metal", **D)
    for z in (-14, 14):
        a.cyl(0, 30, z, 2.2, 34, "@paint", "Metal", axis="x", **D); a.tube((-17, 32, z), (17, 51, z), 1.2, "@paint", "Metal", **D)
    a.box(0, 51, 0, 40, 3, 32, "@paint", "Metal", **D)
    for z in (-4, 4):
        a.box(24, 54, z, 128, 3.4, 1.6, "@paint", "Metal", **D)
    for k in range(9):
        a.box(-32 + k * 14, 55, 0, 1, 1.4, 8, "@paint", "Metal", **DS)
    a.tube((0, 56, 0), (4, 84, 0), 2.4, "@paint", "Metal", **D); a.tube((4, 84, 0), (84, 57, 0), 0.7, "charcoal", "Metal", **DS); a.tube((4, 84, 0), (-38, 57, 0), 0.7, "charcoal", "Metal", **DS)
    a.rbox(-26, 57, 0, 20, 10, 13, 3, "trim", corners="front", **D); a.box(-26, 60.5, 0, 20.2, 3, 13.2, "pane", "Glass", glass=True, **DS)
    a.rbox(34, 47, 0, 8, 6, 7, 2, "trim", corners="front", **D); a.box(34, 48.5, 0, 8.2, 2.6, 7.2, "panedark", "Glass", glass=True, **DS)
    for x in (48, 54):
        for z in (-3, 3):
            a.cyl(x, 33, z, 0.25, 21, "charcoal", "Metal", **DS)
    a.box(51, 31.4, 0, 10, 1.6, 8, "yellow", "Metal", **D)

    a = asset("CargoShip", "Docks", hull="2A3B52")        # moored alongside, bow to -Z
    pts = [(-150, 30), (-120, 24), (110, 24), (132, 27)]
    a.profile(pts, 4, 58, "@hull", "Metal", **D); a.profile([(-138, 4), (128, 4)], -4, 54, "6E2F2B", "Metal", **D)
    a.cyl(0, -4, -120, 58, 27.8, "@hull", "Metal", **D); a.cyl(0, -4, -120, 54, 8, "6E2F2B", "Metal", **DS)
    for s in (-1, 1):
        a.box(s * 29, 23.6, -4, 0.6, 3, 228, "trim", "Metal", **DS)
    cols = ("8E3F38", "3F5F85", "3E6E68", "B0823A", "6E757B", "7D4A3C")
    for r in range(6):
        for c in range(5):
            for h in range(2 + (r * 3 + c * 5) % 3):
                a.box(-21.6 + c * 10.8, 24 + h * 9.2, -96 + r * 27, 10.2, 9, 25.4, cols[(r * 2 + c * 3 + h * 5) % 6], "Metal", **D)
    a.rbox(0, 24, 92, 50, 34, 24, 5, "trim", corners="front", **D); a.rbox(0, 58, 90, 58, 9, 18, 4, "trim", corners="front", **D)
    for y in (32, 40, 48, 60.5):
        a.box(0, y, 79.8 if y < 58 else 80.8, 40, 4, 0.5, "panedark", "Glass", glass=True, **DS)
    a.cyl(0, 58, 116, 13, 26, "@hull", "Metal", **D); a.cyl(0, 74, 116, 13.3, 5, "trim", "Metal", **DS); a.cyl(0, 67, 90, 1, 20, "trim", "Metal", **DS)

    a = asset("HarbourOffice", "Docks", accent="enamelgreen")
    a.cyl(0, 0, 0, 40, 14, "trim"); a.cyl(0, 14, 0, 43, 1.4, "charcoal", **D); a.cyl(0, 4, 0, 40.4, 6, "pane", "Glass", glass=True, **DS)
    a.cyl(0, 15.4, 0, 15, 30, "trim"); a.cyl(0, 45, 0, 25, 1.4, "@accent", **D); a.cyl(0, 46.4, 0, 22, 7, "pane", "Glass", glass=True, **D); a.cyl(0, 53.4, 0, 26, 1.6, "@accent", **D)
    a.ell(0, 55, 0, 20, 5, 20, "trim", shadow=False); a.cyl(0, 56, 0, 0.6, 14, "enamel", "Metal", **DS)
    for k in range(12):
        an = math.radians(k * 30)
        a.cyl(math.sin(an) * 20.2, 0, math.cos(an) * 20.2, 0.9, 14, "trim", **DS); a.cyl(math.sin(an) * 11.1, 46.4, math.cos(an) * 11.1, 0.5, 7, "trim", **DS)
    door(a, 0, 0.4, -20, 6, 8, "@accent", "trim", glass=True, step=False)
    a.rbox(0, 10, -23, 16, 0.8, 8, 3, "@accent", corners="front", **D); a.text(0, 16, -20.4, 28, 4.4, "HARBOUR OFFICE", "trim", "@accent")
    a = asset("MooringPost")
    a.cyl(0, 0, 0, 2.2, 2.2, "charcoal", "Metal"); a.cyl(0, 2, 0, 3, 0.7, "charcoal", "Metal", **D)
    a = asset("ContainerStack", "Docks")                  # 2 x 3 x 3 block of boxes, few parts because there are many
    for r in range(2):
        for c in range(3):
            for h in range(3 if (r + c) % 3 else 2):
                col = cols[(r * 3 + c * 2 + h * 5) % 6]
                a.box(-10.4 + c * 10.4, h * 9.3, -12.6 + r * 25.2, 9.6, 9, 24.4, col, "Metal")
                for k in range(3):
                    a.box(-10.4 + c * 10.4, h * 9.3 + 0.6, -20.6 + r * 25.2 + k * 8, 9.9, 7.8, 1.6, col, "Metal", **DS)

    # ---------------------------------------------------------------- factory
    a = asset("Factory", "Factory", wall="oldbrick", trim="shingle")      # faces -Z
    a.box(0, 0, 0, 150, 1.2, 92, "slabgrey", "Concrete"); a.rbox(0, 1.2, 0, 148, 26, 90, 4, "@wall", "Brick", corners="front")
    for i in range(6):
        x = -74 + (i + 0.5) * 148 / 6
        a.wedge(x, 27.2, 0, 90, 12, 148 / 6, "@trim", "Metal", ry=90); a.box(x + 12.1, 29, 0, 0.5, 8.6, 82, "pane", "Glass", glass=True, **DS)
        window(a, x, 7, -45, 14, 12, trim="edge", cols=4, rows=3, head=False)
        a.box(x + 12.3, 1.2, -45.4, 1.6, 26, 1.4, "@trim", "Concrete", **DS)
    a.box(0, 25.6, -45.3, 150, 2.2, 1.4, "bone", "Concrete", **DS)
    for s in (-1, 1):                                     # brick piers and tall windows down both sides
        for k in range(6):
            a.box(s * 74.2, 1.2, -43 + k * 17.2, 1.4, 24.4, 2.4, "@wall", "Brick", **DS)
        for k in range(5):
            plain(a, s * 74, 7, -34.4 + k * 17.2, 10, 13, side_ry(s), "edge")
        a.box(s * 74.3, 25.6, 0, 1.4, 2.2, 90, "bone", "Concrete", **DS); a.box(s * 74.3, 1.2, 0, 1, 2.6, 90, "slabgrey", "Concrete", **DS)
    a.rbox(0, 1.2, -52, 40, 18, 16, 4, "bone", "Concrete", corners="front")
    for x in (-10, 10):
        a.box(x, 1.2, -60.2, 15, 13, 0.5, "ash", "Metal", **DS)
        for k in range(4):
            a.box(x, 3.4 + k * 2.6, -60.5, 15, 0.25, 0.25, "midgrey", "Metal", **DS)
    a.pill(0, 20.4, -52, 62, 9, 2, "charcoal", **D); a.text(0, 21.2, -53.2, 52, 7, "RUSH MOTOR WORKS", "mustard", "charcoal")
    for x, h in ((-52, 96), (-30, 82)):
        a.cyl(x, 0, 62, 15, 6, "slabgrey", "Concrete"); a.cyl(x, 6, 62, 11, h * 0.55, "@wall", "Brick"); a.cyl(x, 6 + h * 0.55, 62, 9.6, h * 0.45, "@wall", "Brick", **D)
        a.cyl(x, h + 1, 62, 11, 5, "trim", "Concrete", **D); a.cyl(x, h - 12, 62, 10, 5, "enamel", "Concrete", **D)
    for x in (10, 32, 54):
        a.cyl(x, 0, 64, 18, 34, "silver", "Metal"); a.ell(x, 34, 64, 18, 9, 18, "ash", "Metal"); a.cyl(x, 12, 64, 18.3, 1, "yellow", "Metal", **DS)
    a.cyl(32, 42, 64, 2.4, 62, "orange", "Metal", axis="x", **D); a.tube((4, 42, 64), (-4, 34, 40), 2.4, "orange", "Metal", **D)
    a = asset("StorageTank", "Factory", band="mustard")
    a.cyl(0, 0, 0, 40, 1, "slabgrey", "Concrete"); a.cyl(0, 1, 0, 36, 20, "ash", "Metal"); a.cyl(0, 13, 0, 36.4, 4, "@band", "Metal", **DS); a.ell(0, 21, 0, 36, 7, 36, "trim", "Metal")
    for k in range(9):
        an = math.radians(40 + k * 12)
        a.box(math.cos(an) * 19, 1 + k * 2.2, math.sin(an) * 19, 3, 0.4, 4.6, "charcoal", "Metal", ry=-40 - k * 12, **DS)

    # ---------------------------------------------------------------- speedway
    a = asset("Grandstand", "Speedway", accent="enamel")     # the crowd looks towards -Z
    w = 104
    for k in range(7):
        a.box(0, 0, -12 + k * 4.4, w, 3.4 + k * 2.6, 4.4, "ash", "Concrete"); a.box(0, 3.4 + k * 2.6, -11 + k * 4.4, w - 4, 1.2, 1.4, ("@accent", "trim")[k % 2], **DS)
    a.box(0, 0, 20.5, w, 36, 1, "trim", "Concrete")
    for x in range(-48, 49, 16):
        a.cyl(x, 19, 18, 1.2, 19, "charcoal", "Metal", **D); a.tube((x, 37.6, 20), (x, 41, -16), 0.9, "charcoal", "Metal", **DS)
    a.box(0, 38.4, 2, w + 4, 0.9, 40, "trim", "Metal", rx=5.5, **D); a.cyl(0, 40.6, -18, 1.6, w + 4, "@accent", "Metal", axis="x", **DS)
    a.text(0, 42, -17, 60, 6, "RUSH SPEEDWAY", "trim", "@accent")
    for x in (-w / 2, w / 2):
        a.cyl(x, 0, 18, 7, 40, "@accent", "Metal", **D)
    a = asset("StartGantry", "Speedway")                  # spans the straight; drivers look along +Z
    for s in (-1, 1):
        a.cyl(s * 29, 0, 0, 3, 25, "charcoal", "Metal"); a.cyl(s * 29, 0, 0, 5, 1.2, "slabgrey", "Concrete"); a.ball(s * 29, 25, 0, 3, "enamel", **DS)
    a.box(0, 18, 0, 58, 7.4, 2.4, "charcoal", "Metal", **D)
    for ry in (0, 180):
        s = Asset("s")
        s.text(0, 19, -1.4, 30, 5.4, "START  FINISH", "trim", "enamel", key="static")
        for t in (-1, 1):
            for i in range(5):
                for j in range(3):
                    if (i + j) % 2:
                        s.box(t * (17.6 + i * 2.1), 18.6 + j * 2.1, -1.3, 2.1, 2.1, 0.2, "trim", **DS)
        a.add(s, 0, 0, 0, ry)
    for k in range(5):
        a.ball(-6 + k * 3, 17.2, -0.4, 1.7, "neonred", "Neon", glow=True, **DS)
    a = asset("PitBuilding", "Speedway", accent="enamel")    # garages face -Z
    a.rbox(0, 0, 0, 132, 15, 30, 4, "trim", corners="front"); a.rbox(0, 15, -2, 136, 1.4, 36, 5, "charcoal", corners="front", **D)
    a.rbox(0, 16.4, 2, 90, 10, 22, 5, "ash", corners="front", **D); a.box(0, 18.4, -9.2, 78, 6, 0.4, "pane", "Glass", glass=True, **DS); a.rbox(0, 26.4, 1, 96, 1.2, 28, 6, "charcoal", corners="front", **D)
    for k in range(8):
        x = -54.6 + k * 15.6
        a.box(x, 0.2, -15.1, 12.4, 11.6, 0.4, "@accent" if k % 2 else "darkgrey", "Metal", **DS); a.text(x, 12, -15.4, 5, 2.2, str(k + 1), "trim", "charcoal", key="static")
    a.cyl(56, 16.4, 2, 12, 26, "trim", **D); a.cyl(56, 36, 2, 15, 6, "pane", "Glass", glass=True, **D); a.cyl(56, 42.4, 2, 17, 1.6, "@accent", **D)

    # ---------------------------------------------------------------- countryside
    a = asset("WindPump", "Farm")                         # steel lattice tower with a many-bladed wheel
    for x in (-5, 5):
        for z in (-5, 5):
            a.tube((x, 0, z), (x * 0.12, 44, z * 0.12), 0.5, "ash", "Metal", **D)
    for y in (9, 18, 27, 35):
        k = 5 * (1 - 0.88 * y / 44)
        for s in (-1, 1):
            a.box(0, y, s * k, 2 * k, 0.35, 0.35, "ash", "Metal", **DS); a.box(s * k, y, 0, 0.35, 0.35, 2 * k, "ash", "Metal", **DS)
            a.tube((-k * s, y, k), (k * 0.84 * s, y + 8, k * 0.84), 0.2, "ash", "Metal", **DS); a.tube((-k * s, y, -k), (k * 0.84 * s, y + 8, -k * 0.84), 0.2, "ash", "Metal", **DS)
    a.cyl(0, 45, -1.6, 2.2, 3, "edge", "Metal", axis="z", **DS); a.box(0, 44.4, 7, 0.3, 4, 6, "enamel", "Metal", **DS); a.tube((0, 45, 0), (0, 45, 5), 0.4, "ash", "Metal", **DS)
    for k in range(12):
        an = math.radians(k * 30)
        a._add("box", (1.9, 7, 0.15), (math.sin(an) * 5, 45 + math.cos(an) * 5, -3), rot(0, 0, -k * 30), "ash", "Metal", **DS)
    a = asset("Lighthouse", "Docks")
    a.cyl(0, 0, 0, 34, 3, "slabgrey", "Slate")
    for k in range(5):
        a.cyl(0, 3 + k * 13, 0, 18 - k * 1.8, 13, "trim" if k % 2 == 0 else "enamel")
    a.cyl(0, 68, 0, 15, 1.4, "charcoal", "Metal", **D); a.cyl(0, 69.4, 0, 8.4, 7, "warm", "Neon", glow=True, **D); a.ell(0, 77, 0, 11, 8, 11, "enamel", shadow=False)
    door(a, 0, 3, -8.8, 4, 7, "enamel", step=False)


# ================================================================== roads
def lay_roads(R):
    m = 1060
    ring = curve([(0, -m), (300, -1090), (480, -m), (640, -1000), (880, -800), (1000, -640), (m, -480), (1090, -240), (m, 0), (1085, 240), (m, 480), (980, 680), (860, 830), (700, 970), (480, m), (240, 1075),
                  (0, m), (-300, 1090), (-640, 1010), (-900, 800), (-1040, 520), (-1085, 260), (-m, 0), (-1090, -240), (-m, -480), (-960, -760), (-760, -960), (-480, -m), (-240, -1080)], 105, closed=True)
    R.motorway = ring
    R.road(ring + ring[:1], MOTORWAY, "motorway", name="ring")
    # docks and factory, east of the river
    for z in (-480, 0, 480):
        R.road([(m, z), (1500, z)], MAIN, "main", name="dock%d" % z); R.road([(1500, z), (1900, z)], ROAD, "yard")
    for x in (1500, 1900):
        R.road([(x, -900), (x, -480), (x, 0), (x, 480)], ROAD, "yard")
    R.road([(1500, -900), (1900, -900)], ROAD, "yard")
    # north: speedway, then the hill roads either side of it
    R.road([(0, -m), (0, -1400), (0, -1560 + TRACK)], ROAD, "country", name="Speedway Road")
    R.road([(0, -1400), (420, -1390), (820, -1340), (1130, -1180), (1400, -1080), (1500, -900)], LANE, "country", 105, name="north east")
    R.road([(-480, -m), (-500, -1230), (-760, -1370), (-1120, -1330), (-1390, -1130), (-1480, -820), (-1500, -480)], LANE, "country", 105, name="Ridge Road")
    # west: farmland
    R.road([(-m, 0), (-1500, 0)], ROAD, "country", name="Farm Road"); R.road([(-m, -480), (-1500, -480)], ROAD, "country", name="Barn Road"); R.road([(-1500, -480), (-1500, 0)], LANE, "country", name="Meadow Lane")
    R.road([(-1500, -480), (-1780, -540), (-1960, -250), (-1800, 50), (-1500, 0)], LANE, "country", 105, name="Prairie Loop")
    R.road([(-1500, 0), (-1540, 380), (-1330, 800), (-940, 1190), (-470, 1370), (0, 1400)], LANE, "country", 105, name="Forest Way")
    # south
    R.road([(0, m), (0, 1400)], ROAD, "country", name="South Road"); R.road([(480, m), (480, 1400)], ROAD, "country", name="Lake Road"); R.road([(0, 1400), (240, 1400), (480, 1400)], LANE, "lane", name="Lakeview Road")
    R.road([(480, 1400), (760, 1430), (1040, 1330), (1280, 1180), (1470, 860), (1500, 480)], LANE, "country", 105, name="Coast Road")
    R.road([(480, 1400), (440, 1640), (640, 1790), (900, 1740), (930, 1560), (760, 1430)], LANE, "lane", 85, name="Orchard Crescent")
    R.road([(0, 1400), (-40, 1620), (160, 1780), (300, 1640), (240, 1400)], LANE, "lane", 80, name="Cherry Close")
    # race track: a loop of its own, joined to the road at the start line
    R.track = curve([(330, -1560), (0, -1560), (-330, -1560), (-590, -1620), (-720, -1800), (-610, -1990), (-380, -1990), (-230, -1850), (-40, -1840), (60, -1990),
                     (230, -2150), (500, -2170), (720, -2040), (740, -1850), (600, -1740), (640, -1620), (520, -1555)], 62, closed=True)


def draw_edges(R):
    """Quay, limits of the map, and what is seen beyond them."""
    g, far, fx = R.g, R.far, R.fx
    g.box(X1 - 25, -14, -150, 50, 13.9, 1440, "slabgrey", "Concrete", name="Quay"); g.box(X1 - 1, -0.12, -150, 2, 1.1, 1440, "yellow", "Concrete", name="Kerb")
    for x in (X0 + 8, X1 - 4):                            # invisible limits
        for k in range(3):
            g.box(x, -4, Z0 + (k + 0.5) * (Z1 - Z0) / 3, 4, 160, (Z1 - Z0) / 3, "white", transp=1, name="Boundary")
    for z in (Z0 + 8, Z1 - 8):
        for k in range(3):
            g.box(X0 + (k + 0.5) * (X1 - X0) / 3, -4, z, (X1 - X0) / 3, 160, 4, "white", transp=1, name="Boundary")
    # terrain only loads near the player: a plain floor in the same colour closes the gap to the horizon
    soft = dict(collide=False, shadow=False)
    for x in range(-7200, 2060, 2048):
        for z in range(-7300, 7400, 2048):
            w = min(2048, 2040 - x) if x > 0 else 2048
            far.box(x + w / 2 if x > 0 else x + 1024, -20, z + 1024, w, 3, 2048, "farland", "Grass", name="Land", **soft)
    for x in range(int(X1) - 20, 8200, 2048):
        for z in range(-7300, 7400, 2048):
            far.box(x + 1024, -7.2, z + 1024, 2048, 3, 2048, "farsea", "SmoothPlastic", name="Sea", **soft)

    # wooded ridges one behind the other, each paler than the last
    def ridge(p, q, tall, col, seed, steps=13):
        s = Asset("ridge")
        ln = dist(p, q)
        pts = []
        for k in range(steps + 1):
            t = k / steps
            h = tall * (0.62 + 0.24 * math.sin(seed + t * 7.1) + 0.14 * math.sin(seed * 2.3 + t * 17))
            pts.append((-ln / 2 + ln * t, max(8, h * (0.55 + 0.45 * math.sin(math.pi * min(1, max(0, t * 1.04)))))))
        s.profile(pts, -20, 90, col, "SmoothPlastic", collide=False, shadow=False, name="Ridge")
        far.add(s, (p[0] + q[0]) / 2, 0, (p[1] + q[1]) / 2, heading(q[0] - p[0], q[1] - p[1]))
    a, b, c, d = X0 - 260, X1 - 60, Z0 - 260, Z1 + 260
    for k, (out, tall, col) in enumerate(((180, 120, "ridgenear"), (800, 260, "ridgemid"), (1750, 470, "ridgefar"), (3000, 760, "ridgeair"))):
        ridge((a - out, c - out), (a - out, (c + d) / 2 + 200), tall, col, 1.1 + k); ridge((a - out, (c + d) / 2 - 200), (a - out, d + out), tall * 0.9, col, 2.7 + k)
        ridge((a - out, c - out), (-300, c - out), tall * 1.15, col, 3.9 + k); ridge((-700, c - out), (b + out * 0.4, c - out), tall, col, 5.2 + k)
        ridge((a - out, d + out), (-300, d + out), tall, col, 6.4 + k); ridge((-700, d + out), (b + out * 0.4, d + out), tall * 0.85, col, 7.7 + k)
    for x, z, w, h in ((3500, -1700, 1500, 210), (4400, 600, 2100, 260), (3600, 1900, 1200, 150)):         # islands
        ridge((x, z - w / 2), (x + 200, z + w / 2), h, "ridgemid", x * 0.01, 9)
    for x, z, ry, c in ((2420, -760, 20, "enamel"), (2560, 300, -40, "mustard"), (2380, 900, 70, "bluesteel"), (2700, -260, 110, "trim"), (2500, 1500, 10, "enamel")):
        b = Asset("boat")
        b.ell(0, 0, 0, 9, 7, 28, "trim", shadow=False); b.cyl(0, 2, 0, 0.7, 34, "timber", **soft)
        b.wedge(0, 6, -5.2, 0.5, 27, 9.5, c, "Fabric", **soft); b.wedge(0, 6, 6.6, 0.5, 23, 12, "trim", "Fabric", ry=180, **soft)
        far.add(b, x, -3.6, z, ry)


def draw_track(R):
    g, pts = R.g, R.track
    n = len(pts)
    ring = pts + pts[:1]
    for k, (p, q) in enumerate(zip(ring, ring[1:])):
        R.strip(p, q, TRACK * 2, -0.02 - 0.004 * (k % 2), 0.5, "tarmacpatch", "Asphalt", "Road")
        g.cyl(p[0], -0.535, p[1], TRACK * 2, 0.5, "tarmacpatch", "Asphalt", name="Road")
    for s in (-1, 1):
        R.line([pts[-1]] + ring + [pts[1]], s * (TRACK - 1.2), 0.7, "marking", top=-0.02)
    for i in range(n):                                    # kerbs and run-off where it bends
        a, p, b = pts[i - 1], pts[i], pts[(i + 1) % n]
        u, v = unit(a, p), unit(p, b)
        turn = math.asin(max(-1, min(1, u[0] * v[1] - u[1] * v[0])))
        if abs(turn) < math.radians(9):
            continue
        out = -1 if turn > 0 else 1                       # +1: right of travel is outside
        for half, d in ((a, u), (b, v)):
            for k in range(4):
                c = move(p, half, 3.5 + k * 7)
                for s in (-1, 1):
                    q = (c[0] - d[1] * s * (TRACK + 1.2), c[1] + d[0] * s * (TRACK + 1.2))
                    g.box(q[0], -0.45, q[1], 3, 0.5, 7.1, "enamel" if k % 2 else "trim", ry=heading(*d), name="Kerb")
        o = (p[0] - (u[1] + v[1]) / 2 * out * (TRACK + 26), p[1] + (u[0] + v[0]) / 2 * out * (TRACK + 26))
        g.cyl(o[0], -0.75, o[1], 62, 0.5, "gravel", "Pebble", name="Runoff")
        w = (p[0] - (u[1] + v[1]) / 2 * out * (TRACK + 50), p[1] + (u[0] + v[0]) / 2 * out * (TRACK + 50))
        if R.clear(w[0], w[1], 8):
            R.place("TyreWall", w[0], w[1], heading(u[0] + v[0], u[1] + v[1]) + 90, paint=dict(tyre=("enamel", "bluesteel")[i % 2]))
            R.place("ChevronSign", w[0] - (u[1] + v[1]) * out * 4, w[1] + (u[0] + v[0]) * out * 4, heading(u[0] + v[0], u[1] + v[1]))
    # start line, grid and buildings along the main straight (the race runs towards -X)
    sx, sz = -70, -1560
    for i in range(3):
        for j in range(18):
            g.box(sx - 3 + i * 3, -0.02, sz - TRACK + 2.6 + j * 2.4, 3, 0.055, 2.4, "white" if (i + j) % 2 else "black", collide=False, name="Marking")
    for k in range(10):
        g.box(sx + 26 + k * 13, -0.02, sz + (9 if k % 2 else -9), 0.6, 0.055, 9, "marking", collide=False, name="Marking")
    R.place("StartGantry", sx, sz, 90, 0)
    for x, c in ((-150, "enamel"), (-270, "bluesteel"), (150, "enamel"), (270, "bluesteel")):
        R.place("Grandstand", x, sz + TRACK + 28, 0, -0.4, r=58, paint=dict(accent=c))
    R.place("PitBuilding", 60, sz - TRACK - 44, 180, -0.4, r=66)
    R.pad(60, sz - TRACK - 14, 190, 28, 0, "tarmacworn", top=-0.08, name="Road")
    R.lakes += [(330, -1800, 72), (420, -1850, 82), (260, -1880, 62), (360, -1930, 58)]


# ================================================================== places
def docks(R):
    g, fx = R.g, R.fx
    g.box(1766, -0.62, -210, 588, 0.5, 1490, "slabgrey", "Concrete", name="Yard")          # one big apron: no kerbs to trip on
    for x in (1945, 2010):                                # crane rails
        g.box(x, -0.12, -150, 1.2, 0.1, 1400, "charcoal", "Metal", collide=False, name="Marking")
    for z, c in ((-300, "B5532F"), (60, "3F5F85"), (330, "B5532F")):
        R.place("DockCrane", 1978, z, 0, -0.12, r=34, paint=dict(paint=c))
    R.place("CargoShip", 2098, -130, 0, -4)
    R.place("Lighthouse", 1996, 640, 0, -0.6, r=20)
    for k in range(13):
        R.place("MooringPost", 2050, -800 + k * 104, 0, -0.1)
    for x in (1580, 1660, 1740, 1820):                    # container yard: aisles wide enough to drift through
        for z in (-390, -290, -190, -90):
            if (x, z) not in ((1740, -190), (1660, -290)):
                R.place("ContainerStack", x, z, 0, -0.12, r=30)
    for z in (-440, -340, -240, -140, -40):
        for s in (-1, 1):
            g.box(1700, -0.12, z + s * 1, 300, 0.05, 0.6, "yellow", collide=False, name="Marking")
    # sheds round the southern block, doors to the road
    names = (("ShedBlue", "NORTHGATE", "Northgate Logistics"), ("ShedGrey", "UNIT 7", "Unit 7 Distribution"), ("ShedTan", "HARBORSIDE", "Harborside Storage"),
             ("ShedBlue", "COLDCHAIN", "ColdChain Depot"), ("ShedGrey", "BIG CRATE", "Big Crate Supplies"), ("ShedTan", "TIMBERLINE", "Timberline Yard"), ("ShedBlue", "SWIFTSTORE", "SwiftStore"))
    I = R.I
    spots = ((I(1500, 0), I(1900, 0), 0.3, 1), (I(1500, 0), I(1900, 0), 0.7, 1), (I(1500, 480), I(1900, 480), 0.3, -1), (I(1500, 480), I(1900, 480), 0.7, -1),
             (I(1500, 0), I(1500, 480), 0.5, 1), (I(1500, 480), I(1900, 480), 0.32, 1), (I(1500, 480), I(1900, 480), 0.7, 1))
    for (look, sign, name), (a, b, t, side) in zip(names, spots):
        x, z, ry = R.beside(a, b, t, side, ROAD + 56)
        if side == 1 and a == I(1500, 480):
            R.pad(x, z, 100, 112, ry, "slabgrey", "Concrete", -0.12, "Yard")
        R.place(look, x, z, ry, -0.12, r=46, sign=sign); R.stop(name, "Warehouse", a, b, t, side)
        for k in range(3):
            q = R.beside(a, b, t + 0.13, side, ROAD + 20 + k * 9)
            R.place("Pallet", q[0], q[1], fx.randrange(0, 90), -0.12)
        q = R.beside(a, b, t - 0.12, side, ROAD + 24)
        R.place("ParkedVan", q[0], q[1], ry, -0.12)
    R.place("HarbourOffice", 1700, 250, 180, -0.12, r=26)
    R.stop("Harbor Office", "Office", I(1900, 0), I(1900, 480), 0.3, 1)
    R.place("SignPost", 1468, -42, heading(-1, 0), sign="DOCKS")
    # factory
    R.place("Factory", 1700, -650, 0, -0.12, r=95)
    R.stop("Rush Motor Works", "Warehouse", I(1500, -900), I(1900, -900), 0.5, 1)
    for x, z, c in ((1590, -540, "mustard"), (1640, -540, "enamelgreen"), (1800, -540, "mustard")):
        R.place("StorageTank", x, z, fx.randrange(0, 360), -0.12, r=22, paint=dict(band=c))
    R.stop("Tank Farm Gatehouse", "Warehouse", I(1500, -480), I(1900, -480), 0.35, -1)
    R.bays(1642, -800, 8, 0, -0.12, 0.6)


def countryside(R):
    fx, I = R.fx, R.I
    # fields: ploughed earth, pasture and stubble
    R.fields += [(-1660, -330, 150, 190, 8, "stubble"), (-1840, -250, 120, 230, -14, "pasture"), (-1650, -110, 170, 110, 4, "plough"), (-1290, -240, 300, 330, 0, "plough"),
                 (-1300, 280, 330, 260, 6, "pasture"), (-1840, 380, 420, 300, -8, "stubble"), (-1880, 800, 420, 360, 12, "plough"), (-1200, -720, 330, 260, 10, "stubble"), (-1850, -900, 440, 380, -6, "plough")]
    west = R.named("Meadow Lane")
    at = lambda t, side, off: R.beside(west[0], west[1], t, side, off)
    x, z, ry = at(0.24, 1, LANE + 66)
    R.lot("Barn", "Meadow Farm Barn", "Warehouse", x, z, ry, apron=(26, 40), material=("gravel", "Pebble"))
    for q in ((x - 6, z + 54), (x - 32, z + 50)):
        R.place("GrainSilo", q[0], q[1], 0, r=12)
    x, z, ry = at(0.52, 1, LANE + 58)
    R.place("HayBarn", x, z, ry, r=42); R.beds.append((x, z, 90, 60, ry))
    x, z, ry = at(0.84, 1, LANE + 50)
    R.lot("Hardware", "Meadow Farm Shop", "Shop", x, z, ry, sign="FARM SHOP", paint=dict(wall="oat", roof="shinglebrown", accent="forest"), apron=(60, 36), material=("gravel", "Pebble"))
    a = R.named("Meadow Lane")
    x, z, ry = at(0.3, -1, LANE + 38)
    R.house("HouseBrick", x, z, ry, "4 Meadow Lane")
    R.place("WindPump", -1770, -90, 20, r=10); R.place("WaterTower", -1350, -545, 0, r=22)
    for k in range(18):
        x, z = fx.uniform(-1880, -1560), fx.uniform(-430, -60)
        if R.clear(x, z, 8):
            R.place("HayBale", x, z, fx.randrange(0, 180))
    for ids in (R.named("Farm Road"), R.named("Barn Road"), west):
        a, b = ids[0], ids[-1]
        ln = dist(R.at(a), R.at(b))
        for side in (-1, 1):
            for k in range(int(ln // 12)):
                x, z, ry = R.beside(a, b, (k + 0.5) * 12 / ln, side, 36)
                if R.clear(x, z, 9) and k % 11 not in (0, 1) and abs(k * 12 - ln * 0.45) > 70:
                    R.place("RailFence", x, z, ry)

    def roadside(road, k, t, side, look, off, name, kind, sign=None, apron=None, bays=0, **kw):
        ids = R.named(road) if isinstance(road, str) else road
        half = R.half(ids[k], ids[k + 1])
        x, z, ry = R.beside(ids[k], ids[k + 1], t, side, half + off)
        R.lot(look, name, kind, x, z, ry, sign, apron=apron, bays=bays, **kw)
    roadside("Farm Road", 0, 0.45, -1, "FuelStation", 60, "Rush Fuel West", "Shop", "RUSH FUEL", (128, 74))
    roadside("north east", 3, 0.5, 1, "CoffeeHouse", 64, "Pit Stop Coffee", "Restaurant", "PIT STOP", (76, 40), 6)
    roadside("Ridge Road", 5, 0.5, -1, "Diner", 66, "Hilltop Diner", "Restaurant", "HILLTOP DINER", (92, 44), 7)
    roadside("Forest Way", 5, 0.5, -1, "FuelStation", 60, "Rush Fuel South", "Shop", "RUSH FUEL", (128, 74), paint=dict(accent="enamelgreen"))
    roadside("Forest Way", 11, 0.5, 1, "PizzaHouse", 62, "Woodfire Lodge", "Restaurant", "WOODFIRE", (76, 42), 6)
    roadside("Speedway Road", 0, 0.6, 1, "Clinic", 76, "Speedway Office", "Office", "SPEEDWAY", (90, 50), 7, paint=dict(accent="enamel"))
    roadside("Speedway Road", 0, 0.55, -1, "Hardware", 68, "Race Gear Superstore", "Shop", "RACE GEAR", (76, 46), 6, paint=dict(wall="ash", roof="shingle", accent="enamel"))
    roadside("Lake Road", 0, 0.62, -1, "CoffeeHouse", 62, "Southside Bakery", "Shop", "BAKERY", (70, 40), 5, paint=dict(wall="wine", roof="shingle"))
    roadside("South Road", 0, 0.6, -1, "Grocery", 92, "Parkside Market", "Shop", "MARKET", (120, 58), 10, paint=dict(accent="enamel"))
    R.lakes += [(230, 1230, 58), (300, 1250, 50), (180, 1262, 46)]
    # homes
    R.homes_along(R.named("Ridge Road"), "Ridge Road", 330, 190, (1,), 4)
    R.homes_along(R.named("Forest Way"), "Forest Way", 360, 250, (-1, 1), 5)
    R.homes_along(R.named("Lakeview Road"), "Lakeview Road", 230, 90)
    R.homes_along(R.named("Orchard Crescent"), "Orchard Crescent", 250, 80)
    R.homes_along(R.named("Cherry Close"), "Cherry Close", 260, 90)
    R.homes_along(R.named("Coast Road"), "Coast Road", 240, 190, (-1, 1), 5)
    # signs
    for x, z, ry, text in ((300, -1090, 90, "SPEEDWAY"), (-240, -1080, 270, "SPEEDWAY"), (1090, -240, 180, "DOCKS"), (1085, 240, 0, "DOCKS"), (-1090, -240, 0, "FARMLAND"), (240, 1075, 90, "LAKESIDE"), (-640, 1010, 98, "PINEBROOK")):
        x, z, ry = clear_span(R, x, z, ry)
        R.place("Gantry", x, z, ry, -0.4, sign=text)
    for x, z, ry, text in ((34, -1008, 0, "SPEEDWAY"), (-34, -1112, 180, "PINEBROOK"), (1010, 36, 90, "DOCKS"), (-1010, -36, 270, "FARMLAND"), (-36, 1010, 180, "LAKESIDE"), (36, 1112, 0, "PINEBROOK"), (1468, -522, 90, "FACTORY"), (-1112, 36, 90, "PINEBROOK")):
        if R.road_gap(x, z) > 2:
            R.placements[:] = [p for p in R.placements if p["asset"] != "Fence" or math.hypot(p["x"] - x, p["z"] - z) > 14]
            R.place("SignPost", x, z, ry, sign=text)
    # wires along the country roads
    for road, side, gap in (("Farm Road", 1, 128), ("South Road", 1, 110), ("Speedway Road", -1, 110), ("Coast Road", 1, 128), ("Forest Way", 1, 128)):
        R.poles(R.named(road), side, 12, gap)


def clear_span(R, x, z, ry):
    """The nearest spot along the road where both posts of a sign bridge stand clear of every road."""
    for k in range(60):
        a, b, t, _ = R.nearest(x + (k + 1) // 2 * 14 * (-1) ** k * math.sin(math.radians(ry)), z + (k + 1) // 2 * 14 * (-1) ** k * math.cos(math.radians(ry)))
        px, pz, r = R.beside(a, b, t, 1, 0)
        face = r + 90 if abs(((r + 90 - ry + 180) % 360) - 180) < 90 else r - 90
        dx, dz = 41 * math.cos(math.radians(face)), 41 * math.sin(math.radians(face))
        if R.road_gap(px + dx, pz - dz) > 2 and R.road_gap(px - dx, pz + dz) > 2:
            return px, pz, face
    raise ValueError("no room for a gantry near %d, %d" % (x, z))


def woods(R):
    """Trees everywhere outside the town: thick on the rim, in groves on the land between."""
    fx, n = R.fx, 0
    def outside(x, z):
        return math.hypot(x, z) > 1130 and not (1400 < x and -960 < z < 560) and not any(abs(x - f[0]) < f[2] / 2 + 12 and abs(z - f[1]) < f[3] / 2 + 12 for f in R.fields)
    for _ in range(70):
        x, z, r = fx.uniform(X0 + 90, 1980), fx.uniform(Z0 + 90, Z1 - 90), fx.uniform(55, 120)
        if outside(x, z):
            n += R.grove(x, z, r, CONIFER if fx.random() < 0.6 else MIXED, 19)
    for k in range(330):                                  # the wooded hills along the limits
        side, t, deep = k % 5, fx.random(), 20 + 190 * fx.random() ** 1.6
        x, z = ((X0 + deep, Z0 + t * (Z1 - Z0)), (X0 + t * (X1 - X0 - 120), Z0 + deep), (X0 + t * (X1 - X0 - 120), Z1 - deep), (X0 + deep, Z0 + t * (Z1 - Z0)), (X0 + t * (X1 - X0 - 120), (Z0 + deep, Z1 - deep)[k % 2]))[side]
        n += R.tree(fx.choice(CONIFER), x, z)
    for k in range(70):                                   # along the river
        z, s = Z0 + 60 + k * 61, fx.choice((-1, 1))
        n += R.tree(fx.choice(("TreeBirch", "TreeBirch", "TreeOak", "Bush")), river_x(z) + s * (RIVER + fx.uniform(17, 44)), z)
    print("woodland", n)


def map_data(R):
    """Simple shapes for the in-game map, back to front: kind, x, z, width, depth."""
    areas = [("sea", X1 + 400, (Z0 + Z1) / 2, 800, Z1 - Z0), ("yard", 1766, -210, 588, 1490), ("town", 0, 0, 440, 440)]
    areas += [("lake", x, z, r * 1.9, r * 1.9) for x, z, r in R.lakes]
    areas += [("field", x, z, w, d) for x, z, w, d, _, _ in R.fields]
    districts = [("Main Street", 0, 60), ("Maple Ridge", -430, -480), ("Church Hill", 440, -460), ("Willow Creek", -440, 470), ("Quarry Side", 700, 640), ("Speedway", 0, -1720), ("Docks", 1700, -230), ("Motor Works", 1700, -700),
                 ("Farmland", -1700, -230), ("Lakeside", 480, 1590), ("Forest Way", -1080, 1290), ("North Ridge", -1040, -1470)]
    river = [(round(river_x(z), 1), z) for z in range(Z0, Z1 + 1, 100)]
    return dict(areas=areas, districts=districts, river=river, river_half=RIVER, track=[(round(x, 1), round(z, 1)) for x, z in R.track], track_half=TRACK, start=(-70, -1560),
                bounds=(X0, X1, Z0, Z1))
