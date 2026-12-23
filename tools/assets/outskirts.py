"""Everything outside the town: motorway ring, docks, factory, speedway, farmland and the southern suburb.

Roads are lists of points. Each stretch between two points becomes an edge of the GPS graph, so what is drawn and
what can be driven are always the same thing. All of it is flat: no surface here is higher than a car can climb.
"""
import math, random
from dsl import Asset, rot, mat_vec
from library import asset, door, window, D, DS

# land limits (studs); the sea is to the east
X0, X1, Z0, Z1 = -2200, 2060, -2300, 2000
CANAL = (1225, 1335)                      # x range of the river between town and the docks
MOTORWAY, ROAD, LANE = 34, 22, 17         # road half widths
TRACK = 23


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

    a = asset("Gantry", "Roadside", sign="blue")          # motorway sign bridge
    for s in (-1, 1):
        a.cyl(s * 41, 0, 0, 2, 25, "silver", "Metal"); a.cyl(s * 41, 0, 0, 3.4, 1.4, "stonedark", "Concrete")
    for y in (21, 24.6):
        a.cyl(0, y, 0, 0.8, 82, "silver", "Metal", axis="x", **D)
    for k in range(12):
        x = -38.5 + k * 7
        a.tube((x - 3.5, 21, 0), (x + 3.5, 24.6, 0) if k % 2 else (x - 3.5, 24.6, 0), 0.4, "silver", "Metal", **DS)
    for ry, key in ((0, "sign"), (180, "static")):
        s = Asset("s")
        s.box(17, 18, -0.9, 31, 9, 0.4, "white", **DS); s.text(17, 18.4, -1.15, 30, 8.2, "TOWN", "white", "@sign", key=key)
        a.add(s, 0, 0, 0, ry)

    a = asset("SignPost", sign="roofteal")                # direction board at a junction
    for x in (-5, 5):
        a.cyl(x, 0, 0.3, 0.5, 9.6, "midgrey", "Metal", **D)
    a.box(0, 5, 0.05, 15.6, 5, 0.3, "white", **D); a.text(0, 5.25, -0.12, 15, 4.5, "TOWN", "white", "@sign")
    a = asset("ChevronSign")
    for x in (-2.2, 2.2):
        a.cyl(x, 0, 0.3, 0.4, 4, "midgrey", "Metal", **D)
    a.box(0, 2.2, 0, 7, 3.2, 0.3, "black", **D)
    for k in range(3):
        for s in (-1, 1):
            a.box(-2 + k * 2 + 0.35, 3.1 + s * 0.6, -0.2, 0.55, 1.75, 0.14, "white", rz=s * 35, **DS)
    a = asset("TyreWall", tyre="red")                     # stacked tyres by the track: light, so they scatter
    for k in range(4):
        for h in range(3):
            a.cyl(-3.9 + k * 2.6, h * 0.95, 0, 2.5, 0.93, "@tyre" if (k + h) % 2 else "white", "SmoothPlastic", **D)
            if h == 2:
                a.cyl(-3.9 + k * 2.6, 2.75, 0, 1.3, 0.14, "black", **DS)
    a = asset("HayBale")
    a.cyl(0, 2.3, 0, 4.6, 4.6, "E0BC62", "Grass", axis="x"); a.cyl(0, 2.3, 0, 3.6, 4.68, "CFA548", "Grass", axis="x", **DS)
    a = asset("RailFence")                                # field fence
    for x in (-6, 0):
        a.cyl(x, 0, 0, 0.7, 3.8, "wood", "Wood", **D)
    for y in (1.5, 3):
        a.cyl(0, y, 0, 0.45, 12, "woodlight", "Wood", axis="x", **DS)

    # ---------------------------------------------------------------- docks
    a = asset("DockCrane", "Docks", paint="E0673F")       # ship-to-shore crane; the boom points to +X, out over the ship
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
    a.rbox(-26, 57, 0, 20, 10, 13, 3, "white", corners="front", **D); a.box(-26, 60.5, 0, 20.2, 3, 13.2, "pane", "Glass", glass=True, **DS)
    a.rbox(34, 47, 0, 8, 6, 7, 2, "white", corners="front", **D); a.box(34, 48.5, 0, 8.2, 2.6, 7.2, "panedark", "Glass", glass=True, **DS)
    for x in (48, 54):
        for z in (-3, 3):
            a.cyl(x, 33, z, 0.25, 21, "charcoal", "Metal", **DS)
    a.box(51, 31.4, 0, 10, 1.6, 8, "yellow", "Metal", **D)

    a = asset("CargoShip", "Docks", hull="2F4A6D")        # moored alongside, bow to -Z
    pts = [(-150, 30), (-120, 24), (110, 24), (132, 27)]
    a.profile(pts, 4, 58, "@hull", "Metal", **D); a.profile([(-138, 4), (128, 4)], -4, 54, "9A3B34", "Metal", **D)
    a.cyl(0, -4, -120, 58, 27.8, "@hull", "Metal", **D); a.cyl(0, -4, -120, 54, 8, "9A3B34", "Metal", **DS)
    for s in (-1, 1):
        a.box(s * 29, 23.6, -4, 0.6, 3, 228, "white", "Metal", **DS)
    cols = ("C75146", "4A79B8", "3C988F", "E0A33C", "7E868E", "B9614A")
    for r in range(6):
        for c in range(5):
            for h in range(2 + (r * 3 + c * 5) % 3):
                a.box(-21.6 + c * 10.8, 24 + h * 9.2, -96 + r * 27, 10.2, 9, 25.4, cols[(r * 2 + c * 3 + h * 5) % 6], "Metal", **D)
    a.rbox(0, 24, 92, 50, 34, 24, 5, "white", corners="front", **D); a.rbox(0, 58, 90, 58, 9, 18, 4, "white", corners="front", **D)
    for y in (32, 40, 48, 60.5):
        a.box(0, y, 79.8 if y < 58 else 80.8, 40, 4, 0.5, "panedark", "Glass", glass=True, **DS)
    a.cyl(0, 58, 116, 13, 26, "@hull", "Metal", **D); a.cyl(0, 74, 116, 13.3, 5, "white", "Metal", **DS); a.cyl(0, 67, 90, 1, 20, "white", "Metal", **DS)

    a = asset("HarbourOffice", "Docks", accent="teal")
    a.cyl(0, 0, 0, 40, 14, "white"); a.cyl(0, 14, 0, 43, 1.4, "charcoal", **D); a.cyl(0, 4, 0, 40.4, 6, "pane", "Glass", glass=True, **DS)
    a.cyl(0, 15.4, 0, 15, 30, "white"); a.cyl(0, 45, 0, 25, 1.4, "@accent", **D); a.cyl(0, 46.4, 0, 22, 7, "pane", "Glass", glass=True, **D); a.cyl(0, 53.4, 0, 26, 1.6, "@accent", **D)
    a.ell(0, 55, 0, 20, 5, 20, "white", shadow=False); a.cyl(0, 56, 0, 0.6, 14, "red", "Metal", **DS)
    for k in range(12):
        an = math.radians(k * 30)
        a.cyl(math.sin(an) * 20.2, 0, math.cos(an) * 20.2, 0.9, 14, "white", **DS); a.cyl(math.sin(an) * 11.1, 46.4, math.cos(an) * 11.1, 0.5, 7, "white", **DS)
    door(a, 0, 0.4, -20, 6, 8, "@accent", "white", arch=False, glassy=True)
    a.rbox(0, 10, -23, 16, 0.8, 8, 3, "@accent", corners="front", **D); a.text(0, 16, -20.4, 28, 4.4, "HARBOUR OFFICE", "white", "@accent")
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
    a = asset("Factory", "Factory", wall="bricksoft", trim="roofslate")      # faces -Z
    a.box(0, 0, 0, 150, 1.2, 92, "stonedark", "Concrete"); a.rbox(0, 1.2, 0, 148, 26, 90, 4, "@wall", "Brick", corners="front")
    for i in range(6):
        x = -74 + (i + 0.5) * 148 / 6
        a.wedge(x, 27.2, 0, 90, 12, 148 / 6, "@trim", "Metal", ry=90); a.box(x + 12.1, 29, 0, 0.5, 8.6, 82, "pane", "Glass", glass=True, **DS)
        window(a, x, 7, -45, 14, 12, trim="charcoal", bars=3, cross=True, arch=False)
        a.box(x + 12.3, 1.2, -45.4, 1.6, 26, 1.4, "@trim", "Concrete", **DS)
    a.box(0, 25.6, -45.3, 150, 2.2, 1.4, "stone", "Concrete", **DS)
    a.rbox(0, 1.2, -52, 40, 18, 16, 4, "stone", "Concrete", corners="front")
    for x in (-10, 10):
        a.box(x, 1.2, -60.2, 15, 13, 0.5, "lightgrey", "Metal", **DS)
        for k in range(4):
            a.box(x, 3.4 + k * 2.6, -60.5, 15, 0.25, 0.25, "midgrey", "Metal", **DS)
    a.pill(0, 20.4, -52, 62, 9, 2, "charcoal", **D); a.text(0, 21.2, -53.2, 52, 7, "RUSH MOTOR WORKS", "yellow", "charcoal")
    for x, h in ((-52, 96), (-30, 82)):
        a.cyl(x, 0, 62, 15, 6, "stonedark", "Concrete"); a.cyl(x, 6, 62, 11, h * 0.55, "@wall", "Brick"); a.cyl(x, 6 + h * 0.55, 62, 9.6, h * 0.45, "@wall", "Brick", **D)
        a.cyl(x, h + 1, 62, 11, 5, "white", "Concrete", **D); a.cyl(x, h - 12, 62, 10, 5, "red", "Concrete", **D)
    for x in (10, 32, 54):
        a.cyl(x, 0, 64, 18, 34, "silver", "Metal"); a.ell(x, 34, 64, 18, 9, 18, "lightgrey", "Metal"); a.cyl(x, 12, 64, 18.3, 1, "yellow", "Metal", **DS)
    a.cyl(32, 42, 64, 2.4, 62, "orange", "Metal", axis="x", **D); a.tube((4, 42, 64), (-4, 34, 40), 2.4, "orange", "Metal", **D)
    a = asset("StorageTank", "Factory", band="orange")
    a.cyl(0, 0, 0, 40, 1, "stonedark", "Concrete"); a.cyl(0, 1, 0, 36, 20, "lightgrey", "Metal"); a.cyl(0, 13, 0, 36.4, 4, "@band", "Metal", **DS); a.ell(0, 21, 0, 36, 7, 36, "white", "Metal")
    for k in range(9):
        an = math.radians(40 + k * 12)
        a.box(math.cos(an) * 19, 1 + k * 2.2, math.sin(an) * 19, 3, 0.4, 4.6, "charcoal", "Metal", ry=-40 - k * 12, **DS)

    # ---------------------------------------------------------------- speedway
    a = asset("Grandstand", "Speedway", accent="red")     # the crowd looks towards -Z
    w = 104
    for k in range(7):
        a.box(0, 0, -12 + k * 4.4, w, 3.4 + k * 2.6, 4.4, "lightgrey", "Concrete"); a.box(0, 3.4 + k * 2.6, -11 + k * 4.4, w - 4, 1.2, 1.4, ("@accent", "white")[k % 2], **DS)
    a.box(0, 0, 20.5, w, 36, 1, "white", "Concrete")
    for x in range(-48, 49, 16):
        a.cyl(x, 19, 18, 1.2, 19, "charcoal", "Metal", **D); a.tube((x, 37.6, 20), (x, 41, -16), 0.9, "charcoal", "Metal", **DS)
    a.box(0, 38.4, 2, w + 4, 0.9, 40, "white", "Metal", rx=5.5, **D); a.cyl(0, 40.6, -18, 1.6, w + 4, "@accent", "Metal", axis="x", **DS)
    a.text(0, 42, -17, 60, 6, "RUSH SPEEDWAY", "white", "@accent")
    for x in (-w / 2, w / 2):
        a.cyl(x, 0, 18, 7, 40, "@accent", "Metal", **D)
    a = asset("StartGantry", "Speedway")                  # spans the straight; drivers look along +Z
    for s in (-1, 1):
        a.cyl(s * 29, 0, 0, 3, 25, "charcoal", "Metal"); a.cyl(s * 29, 0, 0, 5, 1.2, "stonedark", "Concrete"); a.ball(s * 29, 25, 0, 3, "red", **DS)
    a.box(0, 18, 0, 58, 7.4, 2.4, "charcoal", "Metal", **D)
    for ry in (0, 180):
        s = Asset("s")
        s.text(0, 19, -1.4, 30, 5.4, "START  FINISH", "white", "red", key="static")
        for t in (-1, 1):
            for i in range(5):
                for j in range(3):
                    if (i + j) % 2:
                        s.box(t * (17.6 + i * 2.1), 18.6 + j * 2.1, -1.3, 2.1, 2.1, 0.2, "white", **DS)
        a.add(s, 0, 0, 0, ry)
    for k in range(5):
        a.ball(-6 + k * 3, 17.2, -0.4, 1.7, "neonred", "Neon", glow=True, **DS)
    a = asset("PitBuilding", "Speedway", accent="red")    # garages face -Z
    a.rbox(0, 0, 0, 132, 15, 30, 4, "white", corners="front"); a.rbox(0, 15, -2, 136, 1.4, 36, 5, "charcoal", corners="front", **D)
    a.rbox(0, 16.4, 2, 90, 10, 22, 5, "lightgrey", corners="front", **D); a.box(0, 18.4, -9.2, 78, 6, 0.4, "pane", "Glass", glass=True, **DS); a.rbox(0, 26.4, 1, 96, 1.2, 28, 6, "charcoal", corners="front", **D)
    for k in range(8):
        x = -54.6 + k * 15.6
        a.box(x, 0.2, -15.1, 12.4, 11.6, 0.4, "@accent" if k % 2 else "darkgrey", "Metal", **DS); a.text(x, 12, -15.4, 5, 2.2, str(k + 1), "white", "charcoal", key="static")
    a.cyl(56, 16.4, 2, 12, 26, "white", **D); a.cyl(56, 36, 2, 15, 6, "pane", "Glass", glass=True, **D); a.cyl(56, 42.4, 2, 17, 1.6, "@accent", **D)

    # ---------------------------------------------------------------- countryside
    a = asset("Barn", "Farm", wall="B4473C")
    a.box(0, 0, 0, 48, 1, 62, "stonedark", "Concrete"); a.box(0, 1, 0, 46, 17, 60, "@wall", "WoodPlanks")
    for s in (-1, 1):                                     # gambrel roof
        a.box(s * 19.5, 21.6, 0, 11.5, 1, 65, "roofslate", "Metal", rz=-s * 58, **D); a.box(s * 8.2, 28.4, 0, 18.4, 1, 65, "roofslate", "Metal", rz=-s * 22, **D)
        a.box(0, 17.9, s * 29.7, 34, 9, 0.5, "@wall", "WoodPlanks", **D)
        a.wedge(-10, 26.6, s * 29.7, 0.5, 5.4, 17, "@wall", "WoodPlanks", ry=90, **D); a.wedge(10, 26.6, s * 29.7, 0.5, 5.4, 17, "@wall", "WoodPlanks", ry=-90, **D)
        a.wedge(s * 20, 17.9, 29.7, 0.5, 9, 6, "@wall", "WoodPlanks", ry=-s * 90, **D); a.wedge(s * 20, 17.9, -29.7, 0.5, 9, 6, "@wall", "WoodPlanks", ry=-s * 90, **D)
    a.box(0, 1, -30.2, 18, 14, 0.5, "white", "WoodPlanks", **DS)
    for s in (-1, 1):
        a.box(s * 4.4, 1.6, -30.5, 8, 12.8, 0.4, "@wall", "WoodPlanks", **DS); a.box(s * 4.4, 7, -30.8, 0.8, 14, 0.3, "white", "Wood", rz=s * 32, **DS)
    a.cyl(0, 24, -30, 6, 0.6, "white", axis="z", **DS); a.cyl(0, 24, -30.2, 5, 0.6, "panedark", axis="z", **DS)
    a = asset("GrainSilo", "Farm")
    a.cyl(0, 0, 0, 18, 1, "stonedark", "Concrete"); a.cyl(0, 1, 0, 16, 34, "silver", "Metal"); a.ell(0, 35, 0, 16, 12, 16, "lightgrey", "Metal")
    for k in range(4):
        a.cyl(0, 7 + k * 8, 0, 16.3, 0.6, "midgrey", "Metal", **DS)
    a = asset("Windmill", "Farm")
    for k in range(5):
        a.cyl(0, k * 8, 0, 22 - k * 2.4, 8, "plaster", "Plaster", **({} if k < 2 else D))
    a.ell(0, 41, 0, 14, 12, 14, "roofred", "RoofShingles"); a.cyl(0, 40, -7.5, 2, 5, "wooddark", "Wood", axis="z", **D); door(a, 0, 0.4, -10.8, 4.4, 8, "teal")
    for k in range(4):
        s = Asset("sail")
        s.box(0, 0, 0, 0.7, 28, 0.5, "wooddark", "Wood", **D); s.box(2.4, 6, 0, 4.2, 21, 0.25, "white", "Fabric", **D)
        an = math.radians(20 + k * 90)
        for p in s.prims:
            q = dict(p); v = mat_vec(rot(0, 0, 20 + k * 90), p["pos"])
            q["pos"], q["rot"] = [round(v[0], 3), round(v[1] + 40, 3), -9.6], rot(0, 0, 20 + k * 90)
            a.prims.append(q)
    a = asset("PetrolStation", "Shops", accent="F08A2C")  # faces -Z
    a.rbox(0, 0, 16, 44, 13, 20, 4, "white", corners="front"); a.rbox(0, 13, 15.4, 47, 1.6, 24, 5, "@accent", corners="front", **D); a.box(0, 2, 5.8, 32, 8.4, 0.4, "pane", "Glass", glass=True, **DS)
    a.text(0, 14.8, 5, 26, 4.4, "RUSH FUEL", "white", "@accent"); a.box(0, 0, 5.6, 6, 9, 0.5, "charcoal", "Glass", **DS)
    a.rbox(0, 17, -20, 62, 2.4, 30, 8, "white", **D); a.rbox(0, 17.6, -20, 62.6, 1.1, 30.6, 8, "@accent", **D)
    for x in (-20, 20):
        a.cyl(x, 0, -20, 1.6, 17, "white", "Metal"); a.rbox(x, 0, -20, 4, 0.7, 15, 1.6, "stone", "Concrete")
        for z in (-25, -15):
            a.rbox(x, 0.7, z, 2.4, 6.4, 3, 0.8, "@accent", corners="front", **D); a.box(x, 4.4, z - 1.56, 1.6, 1.6, 0.1, "panedark", "Glass", **DS)
        a.box(x, 16.8, -20, 14, 0.3, 3, "warm", "Neon", glow=True, **DS)
    a = asset("WaterTower", "Farm")
    for x in (-8, 8):
        for z in (-8, 8):
            a.tube((x, 0, z), (x * 0.7, 36, z * 0.7), 1.2, "lightgrey", "Metal")
    a.cyl(0, 36, 0, 24, 14, "powder", "Metal", **D); a.ell(0, 50, 0, 24, 12, 24, "blue", "Metal"); a.ell(0, 36, 0, 24, 9, 24, "powder", "Metal"); a.cyl(0, 0, 0, 2.4, 34, "lightgrey", "Metal")
    a = asset("Lighthouse", "Docks")
    a.cyl(0, 0, 0, 34, 3, "stonedark", "Slate")
    for k in range(5):
        a.cyl(0, 3 + k * 13, 0, 18 - k * 1.8, 13, "white" if k % 2 == 0 else "red")
    a.cyl(0, 68, 0, 15, 1.4, "charcoal", "Metal", **D); a.cyl(0, 69.4, 0, 8.4, 7, "warm", "Neon", glow=True, **D); a.ell(0, 77, 0, 11, 8, 11, "red", shadow=False)
    door(a, 0, 3, -8.8, 4, 7, "teal")


# ================================================================== layout helpers
def curve(points, step, closed=False):
    """Smooth line through the points (centripetal Catmull-Rom), sampled about every `step` studs. Keeps the points."""
    n, out = len(points), []
    get = (lambda i: points[i % n]) if closed else (lambda i: points[i] if 0 <= i < n else
           ((2 * points[0][0] - points[1][0], 2 * points[0][1] - points[1][1]) if i < 0 else (2 * points[-1][0] - points[-2][0], 2 * points[-1][1] - points[-2][1])))
    for i in range(n if closed else n - 1):
        p = [get(i + k) for k in (-1, 0, 1, 2)]
        t = [0.0]
        for a, b in zip(p, p[1:]):
            t.append(t[-1] + max(1e-6, dist(a, b)) ** 0.5)
        m = max(1, round(dist(p[1], p[2]) / step))
        for k in range(m):
            u = t[1] + (t[2] - t[1]) * k / m
            lerp = lambda a, b, ta, tb: tuple(((tb - u) * v + (u - ta) * w) / (tb - ta) for v, w in zip(a, b))
            a1, a2, a3 = lerp(p[0], p[1], t[0], t[1]), lerp(p[1], p[2], t[1], t[2]), lerp(p[2], p[3], t[2], t[3])
            out.append(lerp(lerp(a1, a2, t[0], t[2]), lerp(a2, a3, t[1], t[3]), t[1], t[2]))
    return out if closed else out + [points[-1]]


def heading(dx, dz):
    """Yaw that turns an asset's back (+Z) along (dx, dz), so its front looks the other way."""
    return math.degrees(math.atan2(dx, dz))


class Region:
    def __init__(self, g, far, put, nodes, edges, locations, house_paint):
        self.g, self.far, self.put, self.locations, self.house_paint = g, far, put, locations, house_paint
        self.nodes = nodes                                # shared with the town: dict(x, z)
        self.edges = edges                                # (a, b, half)
        self.index = {(round(n["x"]), round(n["z"])): i + 1 for i, n in enumerate(nodes)}
        self.town_edges = len(edges)
        self.fx = random.Random(4242)
        self.solid = []                                   # (x, z, radius) already taken by buildings
        self.roads = []
        self.track = []

    def node(self, p):
        key = (round(p[0]), round(p[1]))
        if key not in self.index:
            self.nodes.append(dict(x=round(p[0], 1), z=round(p[1], 1)))
            self.index[key] = len(self.nodes)
        return self.index[key]

    def road(self, points, half, style):
        ids = [self.node(p) for p in points]
        for a, b in zip(ids, ids[1:]):
            self.edges.append((a, b, half))
        self.roads.append(dict(ids=ids, half=half, style=style))

    def at(self, i):
        n = self.nodes[i - 1]
        return n["x"], n["z"]

    def clear(self, x, z, r, roads=True, buildings=True):
        """Is a circle free of roads, the track, the river and buildings?"""
        if CANAL[0] - r < x < CANAL[1] + r:
            return False
        if roads:
            for a, b, half in self.edges:
                if seg((x, z), self.at(a), self.at(b)) < half + r:
                    return False
            for p, q in zip(self.track, self.track[1:] + self.track[:1]):
                if seg((x, z), p, q) < TRACK + r:
                    return False
        return not buildings or all(math.hypot(x - a, z - b) > r + c for a, b, c in self.solid)

    def strip(self, p, q, width, top, thick, col, mat, name, **kw):
        ln = dist(p, q)
        if ln < 0.3:
            return
        for k in range(math.ceil(ln / 2000)):
            m = math.ceil(ln / 2000)
            t = (k + 0.5) / m
            self.g.box(p[0] + (q[0] - p[0]) * t, top - thick, p[1] + (q[1] - p[1]) * t, width, thick, ln / m + (0.4 if name in ("Road", "Shoulder") else 0), col, mat,
                       ry=heading(q[0] - p[0], q[1] - p[1]), name=name, **kw)

    def line(self, points, off, width, col, trim=(0, 0), dash=None, top=0.0):
        """Painted line beside a polyline, `off` studs to its right, mitred at the bends."""
        pts, n = [], len(points)
        for i, p in enumerate(points):
            ds = []
            if i > 0: ds.append(unit(points[i - 1], p))
            if i < n - 1: ds.append(unit(p, points[i + 1]))
            nx, nz = sum(-d[1] for d in ds) / len(ds), sum(d[0] for d in ds) / len(ds)
            k = off / max(0.5, nx * nx + nz * nz)
            pts.append((p[0] + nx * k, p[1] + nz * k))
        if trim[0]: pts[0] = move(pts[0], pts[1], trim[0])
        if trim[1]: pts[-1] = move(pts[-1], pts[-2], trim[1])
        for p, q in zip(pts, pts[1:]):
            ln = dist(p, q)
            if not dash:
                self.strip(p, q, width, top + 0.05, 0.05, col, "SmoothPlastic", "Marking", collide=False)
            else:
                m = max(1, round(ln / dash[1]))
                for k in range(m):
                    c = move(p, q, (k + 0.5) * ln / m)
                    self.g.box(c[0], top, c[1], width, 0.05, dash[0], col, ry=heading(q[0] - p[0], q[1] - p[1]), collide=False, name="Marking")

    def beside(self, a, b, t, side, off):
        """Point `off` studs from the centre line of stretch a-b, and the yaw that faces the road from there."""
        (ax, az), (bx, bz) = self.at(a), self.at(b)
        d = unit((ax, az), (bx, bz))
        n = (-d[1] * side, d[0] * side)
        return ax + (bx - ax) * t + n[0] * off, az + (bz - az) * t + n[1] * off, heading(*n)

    def stop(self, name, kind, a, b, t, side):
        half = next(e[2] for e in self.edges if e[:2] in ((a, b), (b, a)))
        x, z, _ = self.beside(a, b, t, side, half - 9)
        edge = next([e[0], e[1]] for e in self.edges if e[:2] in ((a, b), (b, a)))
        self.locations.append(dict(id="L%02d" % (max(int(l["id"][1:]) for l in self.locations) + 1), name=name, kind=kind, x=round(x, 1), z=round(z, 1), edge=edge))

    def place(self, name, x, z, ry=0, y=-0.4, r=0, **kw):
        self.put(name, x, z, ry, y, **kw)
        if r:
            self.solid.append((x, z, r))


def dist(p, q):
    return math.hypot(q[0] - p[0], q[1] - p[1])


def unit(p, q):
    ln = dist(p, q)
    return (q[0] - p[0]) / ln, (q[1] - p[1]) / ln


def move(p, q, d):
    u = unit(p, q)
    return p[0] + u[0] * d, p[1] + u[1] * d


def seg(p, a, b):
    dx, dz = b[0] - a[0], b[1] - a[1]
    t = max(0, min(1, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dz) / (dx * dx + dz * dz)))
    return math.hypot(p[0] - a[0] - dx * t, p[1] - a[1] - dz * t)


# ================================================================== the region
def lay_roads(R):
    m, c = 1060, 380
    ring = []
    for sx, sz, start in ((1, -1, 0), (1, 1, 90), (-1, 1, 180), (-1, -1, 270)):
        cx, cz = sx * (m - c), sz * (m - c)
        side = {0: [(-480, -m), (0, -m)], 90: [(m, -480), (m, 0), (m, 480)], 180: [(480, m), (0, m)], 270: [(-m, 0), (-m, -480)]}[start]
        ring += side
        for k in range(6):
            an = math.radians(start + k * 18)
            ring.append((cx + math.sin(an) * c, cz - math.cos(an) * c))
    R.motorway = ring
    R.road(ring + ring[:1], MOTORWAY, "motorway")
    for p, q in (((0, -720), (0, -m)), ((-480, -720), (-480, -m)), ((0, 720), (0, m)), ((480, 720), (480, m)),
                 ((-720, 0), (-m, 0)), ((-720, -480), (-m, -480)), ((720, 0), (m, 0)), ((720, 480), (m, 480))):
        R.road([p, q], 26, "avenue")
    # docks and factory, east of the river
    for z in (-480, 0, 480):
        R.road([(m, z), (1500, z)], 26, "avenue"); R.road([(1500, z), (1900, z)], ROAD, "yard")
    for x in (1500, 1900):
        R.road([(x, -900), (x, -480), (x, 0), (x, 480)], ROAD, "yard")
    R.road([(1500, -900), (1900, -900)], ROAD, "yard")
    # north: speedway, then the hill roads either side of it
    R.road([(0, -m), (0, -1400), (0, -1560 + TRACK)], ROAD, "country")
    R.road(curve([(0, -1400), (420, -1390), (820, -1340), (1130, -1180), (1400, -1080), (1500, -900)], 105), LANE, "country")
    R.road(curve([(-480, -m), (-500, -1230), (-760, -1370), (-1120, -1330), (-1390, -1130), (-1480, -820), (-1500, -480)], 105), LANE, "country")
    # west: farmland
    R.road([(-m, 0), (-1500, 0)], ROAD, "country"); R.road([(-m, -480), (-1500, -480)], ROAD, "country"); R.road([(-1500, -480), (-1500, 0)], LANE, "country")
    R.road(curve([(-1500, -480), (-1780, -540), (-1960, -250), (-1800, 50), (-1500, 0)], 105), LANE, "country")
    R.road(curve([(-1500, 0), (-1540, 380), (-1330, 800), (-940, 1190), (-470, 1370), (0, 1400)], 105), LANE, "country")
    # south: suburb
    R.road([(0, m), (0, 1400)], ROAD, "suburb"); R.road([(480, m), (480, 1400)], ROAD, "suburb"); R.road([(0, 1400), (240, 1400), (480, 1400)], LANE, "suburb")
    R.road(curve([(480, 1400), (760, 1430), (1040, 1330), (1280, 1180), (1470, 860), (1500, 480)], 105), LANE, "suburb")
    R.road(curve([(480, 1400), (440, 1640), (640, 1790), (900, 1740), (930, 1560), (760, 1430)], 85), LANE, "suburb")
    R.road(curve([(0, 1400), (-40, 1620), (160, 1780), (300, 1640), (240, 1400)], 80), LANE, "suburb")
    # race track: a loop of its own, joined to the road at the start line
    R.track = curve([(330, -1560), (0, -1560), (-330, -1560), (-590, -1620), (-720, -1800), (-610, -1990), (-380, -1990), (-230, -1850), (-40, -1840), (60, -1990),
                     (230, -2150), (500, -2170), (720, -2040), (740, -1850), (600, -1740), (640, -1620), (520, -1555)], 62, closed=True)


STYLE = {   # shoulder width, shoulder colour, material, edge line, centre line
    "motorway": (5, "tarmacworn", "Asphalt"), "avenue": (6, "pavement", "Pavement"), "yard": (0, None, None),
    "country": (4, "B79F78", "Ground"), "suburb": (7, "pavement", "Pavement")}


def draw_roads(R):
    """Surfaces and paint. Overlapping surfaces sit a hair apart in height, so they never flicker."""
    g = R.g
    touching = {}
    for a, b, half in R.edges:
        for i, j in ((a, b), (b, a)):
            touching.setdefault(i, []).append((half, unit(R.at(i), R.at(j)), j))

    def trim(i, d, j):                                    # how far paint stays back from a junction
        cross = [h / max(0.5, abs(d[0] * e[1] - d[1] * e[0])) for h, e, k in touching[i] if k != j and abs(d[0] * e[0] + d[1] * e[1]) < 0.94]
        return min(max(cross), 60) + 1 if len(touching[i]) > 2 and cross else 0

    for n, r in enumerate(R.roads):
        half, (wide, col, mat) = r["half"], STYLE[r["style"]]
        top = -0.01 - 0.0022 * n
        pts = [R.at(i) for i in r["ids"]]
        for k, (p, q) in enumerate(zip(pts, pts[1:])):
            R.strip(p, q, half * 2, top - 0.001 * (k % 2), 0.5, "tarmac", "Asphalt", "Road")
            if wide:
                R.strip(p, q, (half + wide) * 2, top - 0.12 - 0.001 * (k % 2), 0.45, col, mat, "Shoulder")
        for p, a, b in zip(pts[1:], pts, pts[2:]):
            u, v = unit(a, p), unit(p, b)
            if u[0] * v[0] + u[1] * v[1] < 0.9995:
                g.cyl(p[0], top - 0.504, p[1], half * 2, 0.5, "tarmac", "Asphalt", name="Road")
                if wide:
                    g.cyl(p[0], top - 0.61, p[1], (half + wide) * 2, 0.45, col, mat, name="Shoulder")
        for p in (pts[0], pts[-1]):                        # round the ends off, so roads that meet at a corner join up
            if max(abs(p[0]), abs(p[1])) > 760 and r["style"] != "motorway":
                g.cyl(p[0], top - 0.504, p[1], half * 2, 0.5, "tarmac", "Asphalt", name="Road")
        # paint, one stretch between junctions at a time
        start = 0
        for k in range(1, len(pts)):
            if k == len(pts) - 1 or len(touching[r["ids"][k]]) > 2:
                run, ids = pts[start:k + 1], r["ids"][start:k + 1]
                cut = (trim(ids[0], unit(run[0], run[1]), ids[1]), trim(ids[-1], unit(run[-1], run[-2]), ids[-2]))
                style = r["style"]
                for s in (-1, 1):
                    R.line(run, s * (half - 1.4), 0.5, "marking", cut, top=top)
                if style in ("motorway", "avenue"):
                    for s in (-1, 1):
                        R.line(run, s * (1.6 if style == "motorway" else 0.6), 0.5, "yellow", cut, top=top)
                        R.line(run, s * (half * 0.5 + 0.8), 0.6, "marking", cut, dash=(11, 36), top=top)
                else:
                    R.line(run, 0, 0.6, "marking", cut, dash=(9, 27), top=top)
                start = k
    # lamps
    for r in R.roads:
        gap = {"motorway": 150, "avenue": 105, "yard": 130, "suburb": 100}.get(r["style"])
        if not gap:
            continue
        run, side = 0.0, 1
        for a, b in zip(r["ids"], r["ids"][1:]):
            ln = dist(R.at(a), R.at(b))
            while run < ln:
                x, z, ry = R.beside(a, b, run / ln, side, r["half"] + 3)
                if R.clear(x, z, 1.5) and math.hypot(x, z) > 0:
                    R.place("StreetLamp", x, z, ry, -0.2)
                run += gap; side = -side
            run -= ln


def draw_land(R):
    g, far = R.g, R.far
    for x0, x1 in ((X0, -500), (-500, CANAL[0]), (CANAL[1], X1 - 50)):
        for z0, z1 in ((Z0, -870), (-870, 570), (570, Z1)):
            g.box((x0 + x1) / 2, -12, (z0 + z1) / 2, x1 - x0, 11.6, z1 - z0, "grass", "Grass", name="Grass")
    c0, c1 = CANAL
    for z0, z1 in ((Z0, -870), (-870, 570), (570, Z1)):
        zc, d = (z0 + z1) / 2, z1 - z0
        g.box((c0 + c1) / 2, -12, zc, c1 - c0, 8.6, d, "wetsand", "Sand", name="Bed")
        g.wedge(c0 + 9, -3.4, zc, d, 3, 18, "wetsand", "Sand", ry=-90, name="Bank"); g.wedge(c1 - 9, -3.4, zc, d, 3, 18, "wetsand", "Sand", ry=90, name="Bank")
        g.box((c0 + c1) / 2, -2.2, zc, c1 - c0 - 14, 0.4, d, "sea", "Glass", transp=0.25, collide=False, shadow=False, name="Water")
        # coast: beach down to the sea, except along the quay
        if z0 != -870:
            g.wedge(X1 - 10, -6, zc, d, 5.6, 80, "sand", "Sand", ry=-90, name="Beach")
    g.box(X1 - 25, -12, -150, 50, 11.9, 1440, "9A9B99", "Concrete", name="Quay"); g.box(X1 - 1, -0.12, -150, 2, 1.1, 1440, "yellow", "Concrete", name="Kerb")
    # river banks: rocks and reeds
    for k in range(46):
        z, s = Z0 + 60 + k * 92 + R.fx.uniform(-30, 30), R.fx.choice((-1, 1))
        if min(abs(z - q) for q in (-480, 0, 480, -1130, 1240)) > 70:
            w = R.fx.uniform(4, 9)
            g.ell((c0 + c1) / 2 + s * R.fx.uniform(43, 50), -1.7, z, w, w * 0.6, w * 0.9, R.fx.choice(("stone", "stonedark", "grey")), "Slate", ry=k * 37, name="Rock", shadow=False)
    # bridges
    for z, half in ((-480, 26), (0, 26), (480, 26)):
        for s in (-1, 1):
            g.box((c0 + c1) / 2, -0.4, z + s * (half + 7), c1 - c0 + 16, 3.4, 1.6, "stone", "Concrete", name="Parapet"); g.cyl((c0 + c1) / 2, 3.1, z + s * (half + 7), 1.1, c1 - c0 + 16, "white", "Metal", axis="x", name="Parapet", collide=False)
            for t in (-30, 30):
                g.cyl((c0 + c1) / 2 + t, -3.6, z + s * (half - 4), 7, 3, "stonedark", "Concrete", name="Pier")
    # invisible limits
    for x in (X0 + 8, X1 - 4):
        for k in range(3):
            g.box(x, -4, Z0 + (k + 0.5) * (Z1 - Z0) / 3, 4, 90, (Z1 - Z0) / 3, "white", transp=1, name="Boundary")
    for z in (Z0 + 8, Z1 - 8):
        for k in range(3):
            g.box(X0 + (k + 0.5) * (X1 - X0) / 3, -4, z, (X1 - X0) / 3, 90, 4, "white", transp=1, name="Boundary")
    # beyond them: more land to the north, west and south, sea to the east, and hills all round
    soft = dict(collide=False, shadow=False)
    for z in (Z0 - 1000, Z1 + 1000):
        for x in (-5300, -3300, -1300, 700):
            far.box(x, -4, z, 2000, 3.4, 2000, "grass", "Grass", **soft)
        far.box(1880, -4.2, z, 360, 3.4, 2000, "grass", "Grass", **soft)
    for z in (-1583, -150, 1283):
        for x in (X0 - 1000, X0 - 3000):
            far.box(x, -4, z, 2000, 3.4, 1433.4, "grass", "Grass", **soft)
    for x in (X1 + 1000, X1 + 3000):
        for z in (-4150, -2150, -150, 1850, 3850):
            far.box(x, -6, z, 2000, 3, 2000, "sea", "SmoothPlastic", name="Sea", **soft)
    fx = R.fx
    def hills(x, z, k, near):
        w = fx.uniform(620, 900) if near else fx.uniform(1100, 1500)
        far.ell(x, -30, z, w, fx.uniform(150, 260) if near else fx.uniform(480, 760), w * 0.85, ("hillnear", "leaf")[k % 2] if near else ("hillmid", "hillfar")[k % 2], "Grass" if near else "SmoothPlastic", shadow=False)
    for k in range(9):
        x = X0 - 200 + k * 520
        hills(x, Z0 - 380, k, True); hills(x + 200, Z0 - 1500, k, False); hills(x, Z1 + 380, k, True); hills(x + 200, Z1 + 1500, k, False)
    for k in range(8):
        z = Z0 + k * 610
        hills(X0 - 400, z, k, True); hills(X0 - 1500, z + 200, k, False)
    for x, z, s in ((3300, -1500, 420), (3700, 500, 520), (3100, 1700, 380)):
        far.ell(x, -8, z, s * 1.5, 14, s * 1.1, "sand", "Sand", shadow=False); far.ell(x, -8, z, s * 1.2, s * 0.5, s * 0.9, "hillnear", "Grass", shadow=False); far.ell(x + s * 0.25, -8, z + 20, s * 0.7, s * 0.7, s * 0.6, "leaf", "Grass", shadow=False)
    for k in range(14):                                   # another city across the water
        z, h = -900 + k * 90 + fx.uniform(-14, 14), fx.uniform(120, 230) + 160 * math.exp(-((k - 7) / 3.0) ** 2)
        far.box(4300 + fx.uniform(-50, 50), -8, z, 60, h, fx.uniform(48, 70), "skyline", **soft)
    for x, z, ry, c in ((2420, -760, 20, "coral"), (2560, 300, -40, "petalyellow"), (2380, 900, 70, "sky"), (2700, -260, 110, "white"), (2500, 1500, 10, "coral")):
        b = Asset("boat")
        b.ell(0, 0, 0, 9, 7, 28, "white", shadow=False); b.cyl(0, 2, 0, 0.7, 34, "wood", **soft)
        b.wedge(0, 6, -5.2, 0.5, 27, 9.5, c, "Fabric", **soft); b.wedge(0, 6, 6.6, 0.5, 23, 12, "white", "Fabric", ry=180, **soft)
        far.add(b, x, -3, z, ry)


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
                    g.box(q[0], -0.45, q[1], 3, 0.5, 7.1, "red" if k % 2 else "white", ry=heading(*d), name="Kerb")
        o = (p[0] - (u[1] + v[1]) / 2 * out * (TRACK + 26), p[1] + (u[0] + v[0]) / 2 * out * (TRACK + 26))
        g.cyl(o[0], -0.75, o[1], 62, 0.5, "sand", "Sand", name="Runoff")
        w = (p[0] - (u[1] + v[1]) / 2 * out * (TRACK + 50), p[1] + (u[0] + v[0]) / 2 * out * (TRACK + 50))
        if R.clear(w[0], w[1], 8):
            R.put("TyreWall", w[0], w[1], heading(u[0] + v[0], u[1] + v[1]) + 90, -0.4, paint=dict(tyre=("red", "blue")[i % 2]))
            R.put("ChevronSign", w[0] - (u[1] + v[1]) * out * 4, w[1] + (u[0] + v[0]) * out * 4, heading(u[0] + v[0], u[1] + v[1]), -0.4)
    # start line, grid and buildings along the main straight (the race runs towards -X)
    sx, sz = -70, -1560
    for i in range(3):
        for j in range(18):
            g.box(sx - 3 + i * 3, -0.02, sz - TRACK + 2.6 + j * 2.4, 3, 0.055, 2.4, "white" if (i + j) % 2 else "black", collide=False, name="Marking")
    for k in range(10):
        g.box(sx + 26 + k * 13, -0.02, sz + (9 if k % 2 else -9), 0.6, 0.055, 9, "marking", collide=False, name="Marking")
    R.place("StartGantry", sx, sz, 90, 0)
    for x, c in ((-150, "red"), (-270, "blue"), (150, "red"), (270, "blue")):
        R.place("Grandstand", x, sz + TRACK + 28, 0, r=58, paint=dict(accent=c))
    R.place("PitBuilding", 60, sz - TRACK - 44, 180, r=66)
    g.box(60, -0.5, sz - TRACK - 14, 190, 0.42, 28, "tarmacworn", "Asphalt", name="Road")
    # lake in the infield
    for x, z, w in ((330, -1800, 150), (420, -1850, 170), (260, -1880, 130), (360, -1930, 120)):
        g.cyl(x, -0.6, z, w + 14, 0.24, "wetsand", "Sand", name="Shore", collide=False); g.cyl(x, -0.6, z, w, 0.3 + x * 0.00002, "sea", collide=False, name="Pond")
        R.solid.append((x, z, w / 2))


def docks(R):
    g, fx = R.g, R.fx
    g.box(1766, -0.62, -210, 588, 0.5, 1490, "9A9B99", "Concrete", name="Yard")          # one big apron: no kerbs to trip on
    for x in (1945, 2010):                                # crane rails
        g.box(x, -0.12, -150, 1.2, 0.1, 1400, "charcoal", "Metal", collide=False, name="Marking")
    for z, c in ((-300, "E0673F"), (60, "3F7FD1"), (330, "E0673F")):
        R.place("DockCrane", 1978, z, 0, -0.12, r=34, paint=dict(paint=c))
    R.place("CargoShip", 2098, -130, 0, -4)
    R.place("Lighthouse", 2015, 560, 0, -0.4, r=20)
    for k in range(13):
        R.place("MooringPost", 2050, -800 + k * 104, 0, -0.1)
    # container yard: aisles wide enough to drift through
    for x in (1580, 1660, 1740, 1820):
        for z in (-390, -290, -190, -90):
            if (x, z) not in ((1740, -190), (1660, -290)):
                R.place("ContainerStack", x, z, 0, -0.12, r=30)
    for i, z in enumerate((-440, -340, -240, -140, -40)):
        for s in (-1, 1):
            g.box(1700, -0.12, z + s * 1, 300, 0.05, 0.6, "yellow", collide=False, name="Marking")
    # warehouses round the southern block, doors to the road
    names = (("WarehouseBlue", "NORTHGATE", "Northgate Logistics"), ("WarehouseGrey", "UNIT 7", "Unit 7 Distribution"), ("WarehouseSand", "HARBOURSIDE", "Harbourside Storage"),
             ("WarehouseBlue", "COLDCHAIN", "ColdChain Depot"), ("WarehouseGrey", "BIG CRATE", "Big Crate Supplies"), ("WarehouseSand", "TIMBERLINE", "Timberline Yard"), ("WarehouseBlue", "SWIFTSTORE", "SwiftStore"))
    I = lambda x, z: R.index[(x, z)]
    spots = ((I(1500, 0), I(1900, 0), 0.3, 1), (I(1500, 0), I(1900, 0), 0.7, 1), (I(1500, 480), I(1900, 480), 0.3, -1), (I(1500, 480), I(1900, 480), 0.7, -1),
             (I(1500, 0), I(1500, 480), 0.5, 1), (I(1500, 480), I(1900, 480), 0.32, 1), (I(1500, 480), I(1900, 480), 0.7, 1))
    for (look, sign, name), (a, b, t, side) in zip(names, spots):
        x, z, ry = R.beside(a, b, t, side, ROAD + 52)
        R.place(look, x, z, ry, -0.12, r=46, sign=sign); R.stop(name, "Warehouse", a, b, t, side)
        for k in range(3):
            q = R.beside(a, b, t + 0.13, side, ROAD + 20 + k * 9)
            R.place("Pallet", q[0], q[1], fx.randrange(0, 90), -0.12)
        q = R.beside(a, b, t - 0.12, side, ROAD + 24)
        R.place("ParkedVan", q[0], q[1], ry, -0.12)
    x, z, ry = R.beside(I(1900, 0), I(1900, 480), 0.42, -1, ROAD + 34)
    R.place("HarbourOffice", 1700, 250, 180, -0.12, r=26)
    R.stop("Harbour Office", "Office", I(1900, 0), I(1900, 480), 0.3, 1)
    R.place("SignPost", 1470, -40, heading(1, 0), -0.4, sign="DOCKS")
    # factory
    R.place("Factory", 1700, -650, 0, -0.12, r=95)
    R.stop("Rush Motor Works", "Warehouse", I(1500, -900), I(1900, -900), 0.5, 1)
    for x, z, c in ((1590, -540, "orange"), (1640, -540, "teal"), (1800, -540, "orange")):
        R.place("StorageTank", x, z, fx.randrange(0, 360), -0.12, r=22, paint=dict(band=c))
    R.stop("Tank Farm Gatehouse", "Warehouse", I(1500, -480), I(1900, -480), 0.35, -1)
    for k in range(9):
        lx = 1590 + k * 13
        g.box(lx, -0.12, -800, 0.5, 0.05, 20, "white", collide=False, name="Marking")
        if k < 8 and k % 3:
            R.place(fx.choice(("ParkedCoral", "ParkedNavy", "ParkedCream", "ParkedVan")), lx + 6.5, -800, 0, -0.12)


def houses(R, a, b, ts, sides, street, count):
    kinds = ("HouseCottageCream", "HouseTownBrick", "HouseModernWhite", "HouseCottageBlue", "HouseTownMint", "HouseModernGrey")
    for t in ts:
        for side in sides:
            half = LANE
            x, z, ry = R.beside(a, b, t, side, half + 40)
            if not R.clear(x, z, 24):
                continue
            hk = kinds[(count[0] * 5 + 1) % 6]
            col = R.house_paint[hk][count[0] % len(R.house_paint[hk])]
            R.place(hk, x, z, ry, -0.4, r=25, paint={n: v for n, v in zip(("wall", "upper", "roof", "door"), col) if v})
            p, q = R.beside(a, b, t, side, half + 6), R.beside(a, b, t, side, half + 24)
            R.strip(p[:2], q[:2], 5, -0.16, 0.3, "flag", "Pavement", "Path")
            d = unit(R.at(a), R.at(b))
            for s in (-1, 1):
                h = R.beside(a, b, t, side, half + 9)
                R.place("Hedge", h[0] + d[0] * s * 11, h[1] + d[1] * s * 11, ry)
                R.place(R.fx.choice(("TreeOak", "TreeBirch", "TreeBlossom")), x + d[0] * s * 27, z + d[1] * s * 27, 0)
            p, q = R.beside(a, b, t, side, half + 6), R.beside(a, b, t, side, half + 38)
            off = (d[0] * 21, d[1] * 21)
            R.strip((p[0] + off[0], p[1] + off[1]), (q[0] + off[0], q[1] + off[1]), 10, -0.17, 0.3, "C9B8A8", "Concrete", "Drive")
            m = R.beside(a, b, t, side, half + 8)
            R.place("Mailbox", m[0] + d[0] * 4, m[1] + d[1] * 4, ry, paint=dict(box=R.fx.choice(("red", "blue", "yellow"))))
            if count[0] % 3 == 0:
                c = R.beside(a, b, t, side, half + 25)
                R.place(R.fx.choice(("ParkedCoral", "ParkedNavy", "ParkedCream")), c[0] + off[0], c[1] + off[1], ry, -0.17)
            count[0] += 1
            if count[0] % 3 != 2:
                R.stop("%d %s" % (count[0] * 2 - 1, street), "House", a, b, t, side)


def countryside(R):
    g, fx = R.g, R.fx
    I = lambda p: R.index[(round(p[0]), round(p[1]))]
    def stretch(r, k):
        return R.roads[r]["ids"][k], R.roads[r]["ids"][k + 1]
    by = lambda a, b: next(i for i, r in enumerate(R.roads) if I(a) == r["ids"][0] and I(b) == r["ids"][-1])
    # farm inside the western loop
    for x, z, w, d, c, ry in ((-1660, -330, 150, 190, "D9BE6A", 8), (-1820, -230, 130, 240, "8CC468", -14), (-1650, -110, 170, 120, "B7C95E", 4), (-1290, -240, 300, 330, "D9BE6A", 0),
                              (-1300, 260, 330, 260, "8CC468", 6), (-1840, 380, 420, 300, "D9BE6A", -8), (-1880, 800, 420, 360, "B7C95E", 12), (-1200, -720, 330, 260, "8CC468", 10), (-1850, -900, 440, 380, "D9BE6A", -6)):
        g.box(x, -0.6, z, w, 0.3, d, c, "Grass", ry=ry, name="Field")
        dx, dz = math.sin(math.radians(ry)), math.cos(math.radians(ry))
        for k in range(int(w // 24)):
            o = -w / 2 + 12 + k * 24
            g.box(x + dz * o, -0.6, z - dx * o, 3, 0.34, d - 6, "C9AC58" if c == "D9BE6A" else "7DB255", "Grass", ry=ry, name="Field", collide=False)
    west = R.index[(-1500, -480)], R.index[(-1500, 0)]
    x, z, ry = R.beside(*west, 0.28, 1, LANE + 62)
    R.place("Barn", x, z, ry, r=42); R.stop("Meadow Farm Barn", "Warehouse", *west, 0.28, 1)
    R.place("GrainSilo", x - 12, z + 52, 0, r=12); R.place("GrainSilo", x - 34, z + 50, 0, r=12)
    x, z, ry = R.beside(*west, 0.68, 1, LANE + 46)
    R.place("ShopFlorist", x, z, ry, -0.4, r=26, sign="FARM SHOP", paint=dict(accent="leafdark", wall="butter", roof="roofbrown")); R.stop("Meadow Farm Shop", "Shop", *west, 0.68, 1)
    R.place("Windmill", -1770, -90, heading(-1, 0), r=16); R.place("WaterTower", -1370, -430, 0, r=16)
    for k in range(16):
        x, z = fx.uniform(-1880, -1560), fx.uniform(-430, -60)
        if R.clear(x, z, 8):
            R.place("HayBale", x, z, fx.randrange(0, 180))
    for a, b in ((I((-1060, 0)), I((-1500, 0))), (I((-1060, -480)), I((-1500, -480))), west):
        ln = dist(R.at(a), R.at(b))
        for side in (-1, 1):
            for k in range(int(ln // 12)):
                x, z, ry = R.beside(a, b, (k + 0.5) * 12 / ln, side, 34)
                if R.clear(x, z, 9) and k % 11 not in (0, 1):
                    R.place("RailFence", x, z, ry)
    # petrol stations and roadside cafes
    r = by((-1060, 0), (-1500, 0))
    def roadside(a, b, t, side, look, off, name, kind, sign, rad, paint=None):
        half = next(e[2] for e in R.edges if e[:2] in ((a, b), (b, a)))
        x, z, ry = R.beside(a, b, t, side, half + off)
        p, q = R.beside(a, b, t, side, half - 1), R.beside(a, b, t, side, half + off - 6)
        R.strip(p[:2], q[:2], rad * 2, -0.2, 0.3, "tarmac", "Asphalt", "Forecourt")
        R.place(look, x, z, ry, -0.2, r=rad + 4, sign=sign, paint=paint); R.stop(name, kind, a, b, t, side)
    roadside(*stretch(r, 0), 0.45, -1, "PetrolStation", 50, "Rush Fuel West", "Shop", None, 34)
    ne, nw, sw, se = (by(a, b) for a, b in (((0, -1400), (1500, -900)), ((-480, -1060), (-1500, -480)), ((-1500, 0), (0, 1400)), ((480, 1400), (1500, 480))))
    roadside(*stretch(ne, 2), 0.5, 1, "RestaurantCafe", 36, "Pit Stop Cafe", "Restaurant", "PIT STOP", 26, dict(accent="red", wall="white"))
    roadside(*stretch(nw, 5), 0.5, -1, "RestaurantDiner", 36, "Hilltop Diner", "Restaurant", "HILLTOP", 26, dict(accent="teal", wall="butter"))
    roadside(*stretch(sw, 5), 0.5, -1, "PetrolStation", 50, "Rush Fuel South", "Shop", None, 34, dict(accent="green"))
    roadside(*stretch(sw, 11), 0.5, 1, "RestaurantPizza", 36, "Woodfire Lodge", "Restaurant", "WOODFIRE", 26, dict(accent="B23A33"))
    n = R.index[(0, -1060)], R.index[(0, -1400)]
    roadside(*n, 0.6, 1, "OfficeBlock", 52, "Speedway Office", "Office", "SPEEDWAY", 34, dict(accent="red"))
    roadside(*n, 0.55, -1, "ShopConvenience", 36, "Speedway Superstore", "Shop", "RACE GEAR", 26, dict(accent="F08A2C"))
    # homes
    count = [0]
    for i in range(1, 6):
        houses(R, *stretch(nw, i * 2 + 1), (0.5,), (1,), "Ridge Road", count)
    for i in (2, 4, 7, 9):
        houses(R, *stretch(sw, i), (0.5,), (-1, 1)[i % 2:][:1], "Forest Way", count)
    south = [i for i, r in enumerate(R.roads) if r["style"] == "suburb" and r["half"] == LANE]
    for i in south:
        name = {south[0]: "Lakeview Road", south[1]: "Coast Road", south[2]: "Maple Crescent", south[3]: "Cherry Close"}[i]
        for k in range(len(R.roads[i]["ids"]) - 1):
            a, b = stretch(i, k)
            ln = dist(R.at(a), R.at(b))
            houses(R, a, b, (0.27, 0.73) if ln > 160 else (0.5,), (-1, 1), name, count)
    a, b = I((480, 1060)), I((480, 1400))
    roadside(a, b, 0.62, -1, "ShopBakery", 36, "Southside Bakery", "Shop", "SOUTHSIDE", 26, dict(accent="E5789A", wall="blush"))
    a, b = I((0, 1060)), I((0, 1400))
    roadside(a, b, 0.6, -1, "ShopConvenience", 36, "Parkside Store", "Shop", "PARKSIDE", 26, dict(accent="green"))
    for x, z, w in ((230, 1230, 120), (300, 1250, 100), (180, 1260, 90)):       # suburb lake
        g.cyl(x, -0.6, z, w + 12, 0.24, "wetsand", "Sand", name="Shore", collide=False); g.cyl(x, -0.6, z, w, 0.3 + x * 0.00003, "sea", collide=False, name="Pond")
        R.solid.append((x, z, w / 2 + 4))
    # signs
    for x, z, dx, dz, text, col in ((-70, -1025, 0, 1, "", ""),):
        pass
    for x, z, ry, text in ((300, -1060, 90, "SPEEDWAY"), (-300, -1060, 270, "SPEEDWAY"), (1060, -240, 180, "DOCKS"), (1060, 240, 0, "DOCKS"), (-1060, -240, 0, "FARMLAND"), (240, 1060, 90, "SOUTHSIDE"), (-600, 1060, 90, "TOWN")):
        R.place("Gantry", x, z, ry, -0.2, sign=text)
    for x, z, ry, text in ((34, -1020, 180, "SPEEDWAY"), (-34, -1100, 0, "TOWN"), (1016, 34, 270, "DOCKS"), (-1016, -34, 90, "FARMLAND"), (-34, 1016, 0, "SOUTHSIDE"), (34, 1104, 180, "TOWN"), (1470, -520, 270, "FACTORY"), (-1100, 34, 270, "TOWN")):
        R.place("SignPost", x, z, ry + 180, -0.4, sign=text)
    # meadows: soft patches of other greens, so open country is not one flat colour
    for _ in range(90):
        x, z, w = fx.uniform(X0 + 150, 1100), fx.uniform(Z0 + 150, Z1 - 150), fx.uniform(60, 190)
        if max(abs(x), abs(z)) > 860:
            top = 0.21 + fx.uniform(0, 0.03)
            for q in range(3):
                g.cyl(x + fx.uniform(-0.4, 0.4) * w, -0.6, z + fx.uniform(-0.4, 0.4) * w, w * fx.uniform(0.6, 1), top + q * 0.004, fx.choice(("lawn", "lawnlight", "7FB85A")), "Grass", name="Meadow", collide=False, shadow=False)
    # woods and hedgerows
    groves = [(fx.uniform(X0 + 90, 1150), fx.uniform(Z0 + 90, Z1 - 90), fx.uniform(60, 150)) for _ in range(120)] + [(fx.uniform(1380, 1980), fx.choice((fx.uniform(-2200, -1000), fx.uniform(620, 1900))), fx.uniform(50, 110)) for _ in range(18)]
    planted = 0
    for x0, z0, r in groves:
        kind = fx.choice(("TreePine", "TreePine", "TreeOak", "TreeBirch"))
        for _ in range(int(r / 9)):
            an, d = fx.uniform(0, math.tau), r * math.sqrt(fx.random())
            x, z = x0 + math.cos(an) * d, z0 + math.sin(an) * d
            if max(abs(x), abs(z)) > 800 and X0 + 40 < x < X1 - 90 and Z0 + 40 < z < Z1 - 40 and R.clear(x, z, 16) and not (1470 < x and -930 < z < 540):
                R.place(kind if fx.random() < 0.75 else fx.choice(("TreeOak", "Bush")), x, z, fx.randrange(0, 360)); planted += 1
    print("woodland", planted)


def build(R):
    lay_roads(R)
    draw_land(R)
    draw_roads(R)
    draw_track(R)
    docks(R)
    countryside(R)


def map_data(R):
    """Simple shapes for the in-game map, back to front: kind, x, z, width, depth."""
    c = (CANAL[0] + CANAL[1]) / 2
    areas = [("sea", X1 + 400, (Z0 + Z1) / 2, 800, Z1 - Z0), ("river", c, (Z0 + Z1) / 2, CANAL[1] - CANAL[0], Z1 - Z0),
             ("yard", 1766, -210, 588, 1490), ("town", 0, 0, 1504, 1504), ("lake", 350, -1860, 250, 230), ("lake", 235, 1245, 190, 120),
             ("field", -1290, -240, 300, 330), ("field", -1300, 260, 330, 260), ("field", -1840, 380, 420, 300), ("field", -1880, 800, 420, 360), ("field", -1200, -720, 330, 260), ("field", -1850, -900, 440, 380)]
    districts = [("Town Centre", 0, 120), ("Speedway", 0, -1720), ("Docks", 1700, -230), ("Motor Works", 1700, -700), ("Farmland", -1700, -230), ("Southside", 480, 1590), ("Forest Way", -1080, 1290), ("North Ridge", -1040, -1470)]
    return dict(areas=areas, districts=districts, track=[(round(x, 1), round(z, 1)) for x, z in R.track], track_half=TRACK, start=(-70, -1560),
                bounds=(X0, X1, Z0, Z1))
