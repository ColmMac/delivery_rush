"""Landmarks and civic buildings that fill the plots the shops leave empty, plus extra street dressing."""
import math
from library import asset, window, door, parapet, ac_unit


def hospital():
    a = asset("Hospital", "Landmarks")
    w, d, f = 82, 44, -22
    a.box(0, 0, 0, w + 1.5, 1, d + 1.5, "midgrey", "Concrete")
    a.box(0, 1, 3, w, 14, d - 6, "white")
    a.box(-14, 15, 5, 48, 20, d - 12, "lightgrey")
    a.box(0, 14.2, 3, w + 1.4, 1.3, d - 4.6, "teal")
    a.box(-14, 35, 5, 49.4, 1.3, d - 10.6, "teal")
    for i in range(5):
        for y in (18, 27):
            window(a, -33 + i * 9.5, y, f + 11, 6.4, 5, "white", sill=False)
    for x in (-33, -21, 21, 33):
        window(a, x, 4.4, f + 6, 8.6, 6, "white", sill=False)
    # glazed entrance under a deep canopy
    a.box(0, 1, f + 5.4, 20, 10.4, 1.4, "glassdark", "Glass", glass=True, transp=0)
    a.box(0, 12, f - 1, 28, 1.3, 14, "teal")
    for x in (-12.6, 12.6):
        a.box(x, 0, f - 6.6, 1.1, 12, 1.1, "white")
    a.text(0, 15.6, f + 5.4, 46, 4.2, "ST BLOOM HOSPITAL", "teal", "white")
    # big red cross, readable from the air and the road
    for s in (0, 1):
        a.box(27, 17 + (0 if s else 3.2), 2, 10 if not s else 3.4, 3.4 if not s else 10, 1.2, "red")
    a.box(27, 15, 3.2, 14, 14, 1.2, "white")
    a.cyl(-14, 36.3, 6, 22, 0.4, "darkgrey"); a.cyl(-14, 36.5, 6, 18, 0.4, "yellow"); a.cyl(-14, 36.7, 6, 16, 0.4, "darkgrey")
    for x in (-17.4, -10.6):
        a.box(x, 37.0, 6, 1.6, 0.25, 9, "white", collide=False)
    a.box(-14, 37.0, 6, 6, 0.25, 1.6, "white", collide=False)
    ac_unit(a, 22, 15, 12); ac_unit(a, 32, 15, 12)


def cinema():
    a = asset("Cinema", "Landmarks")
    w, d, f = 64, 50, -25
    a.box(0, 0, 0, w + 1, 1, d + 1, "midgrey", "Concrete")
    a.box(0, 1, 2, w, 24, d - 4, "purple")
    a.box(0, 25, 2, w + 1.2, 1.6, d - 2.8, "navy")
    for x in (-26, -19, 19, 26):                       # art-deco fins
        a.box(x, 1, f + 1.4, 2.4, 29, 2, "cream")
    a.box(0, 1, f + 3.6, 34, 11, 1.4, "glassdark", "Glass", glass=True, transp=0)
    a.box(0, 12, f - 1.5, 42, 4.6, 12, "charcoal")
    a.box(0, 12.1, f - 7.7, 42.6, 0.5, 0.5, "neonamber", "Neon", glow=True); a.box(0, 16.2, f - 7.7, 42.6, 0.5, 0.5, "neonamber", "Neon", glow=True)
    a.text(0, 12.8, f - 7.7, 40, 3.2, "TONIGHT: THE LAST PARCEL", "charcoal", "cream", key="static")
    a.box(0, 16.6, f + 1, 11, 22, 2.4, "red")
    a.box(-5.7, 16.6, f - 0.3, 0.5, 22, 0.5, "neonamber", "Neon", glow=True); a.box(5.7, 16.6, f - 0.3, 0.5, 22, 0.5, "neonamber", "Neon", glow=True)
    a.text(0, 26, f - 0.4, 10, 8, "LUMEN", "cream", "red")
    for x in (-11.5, 11.5):
        a.box(x, 2, f + 2.8, 6, 8, 0.4, "neonwhite", collide=False); a.box(x, 2.5, f + 2.6, 5, 7, 0.4, "teal" if x < 0 else "orange", collide=False)
    ac_unit(a, -16, 26.6, 10); ac_unit(a, 16, 26.6, 10)


def petrol():
    a = asset("PetrolStation", "Landmarks")
    a.box(0, 0, 14, 44, 1, 20, "midgrey", "Concrete")
    a.box(0, 1, 14, 42, 11, 18, "white"); a.box(0, 10.4, 14, 43, 2.4, 19, "accent")
    a.box(-7, 2.4, 4.9, 24, 6.4, 0.4, "glass", "Glass", glass=True, collide=False); door(a, 13, 1, 5, 4.2, 7.4, "accent", "charcoal")
    a.text(0, 10.7, 4.3, 18, 1.8, "SNACKS  MAPS  TYRES", "white", "accent", key="static")
    a.box(0, 15, -10, 52, 2.4, 25, "white"); a.box(0, 15.5, -10, 52.6, 1.2, 25.6, "accent")
    a.box(0, 14.8, -10, 40, 0.25, 1.4, "warm", "Neon", glow=True)
    a.text(0, 14.9, -23.1, 26, 2.5, "RUSH FUEL", "white", "accent")
    for x in (-15, 15):
        a.box(x, 0, -10, 5, 0.6, 14, "lightgrey", "Concrete")
        a.box(x, 0.6, -10, 1.6, 14.4, 1.6, "silver", "Metal")
        for z in (-14.4, -5.6):
            a.box(x, 0.6, z, 2.6, 5.6, 1.8, "red"); a.box(x, 4, z, 2.8, 1.4, 1.2, "charcoal", collide=False)
    a.box(31, 0, -20, 1, 20, 1, "charcoal", "Metal"); a.box(31, 12, -20, 9, 9, 1, "accent")
    a.text(31, 12.5, -20.7, 8, 8, "1.42 1.51", "neonamber", "charcoal", key="static")


def school():
    a = asset("School", "Landmarks")
    w, d, f = 78, 34, -17
    a.box(0, 0, 0, w + 1, 1, d + 1, "midgrey", "Concrete")
    a.box(0, 1, 0, w, 18, d, "brick", "Brick"); a.box(0, 10, 0, w + 0.7, 0.8, d + 0.7, "cream")
    a.gable(0, 19, 0, w + 3, 8, d + 4, "darkgrey", "Slate")
    a.box(0, 1, f - 2, 18, 22, 6, "cream"); a.gable(0, 23, f - 2, 20, 6, 9, "darkgrey", "Slate", along="z")
    door(a, 0, 1, f - 5, 6, 8, "blue"); a.cyl(0, 19.5, f - 5.1, 5, 0.4, "white", axis="z", collide=False)
    a.box(0, 19.6, f - 5.4, 0.35, 1.9, 0.2, "charcoal", collide=False); a.box(0.6, 19.4, f - 5.4, 1.4, 0.35, 0.2, "charcoal", collide=False)
    a.text(0, 10.8, f - 5.2, 17, 3.4, "SUNNYSIDE", "white", "blue")
    for s in (-1, 1):
        for k in range(3):
            for y in (3.6, 12.4):
                window(a, s * (14 + k * 9.2), y, f, 6, 5, "white")
    a.cyl(-34, 0, f - 8, 0.5, 26, "silver", "Metal"); a.box(-30.6, 22, f - 8, 6.4, 3.8, 0.2, "accent", "Fabric", collide=False)


def fire_station():
    a = asset("FireStation", "Landmarks")
    w, d, f = 62, 40, -20
    a.box(0, 0, 0, w + 1, 1, d + 1, "midgrey", "Concrete")
    a.box(-6, 1, 0, 50, 17, d, "red", "Brick"); a.box(-6, 18, 0, 51.4, 1.4, d + 1.4, "cream")
    for x in (-22, -6, 10):
        a.box(x, 1, f - 0.2, 13.6, 12.8, 0.5, "cream", collide=False); a.box(x, 1, f - 0.4, 12, 11.8, 0.5, "lightgrey", "Metal", collide=False)
        a.box(x, 8.4, f - 0.65, 10.6, 2, 0.25, "glassdark", "Glass", glass=True, collide=False)
    a.text(-6, 14.4, f - 0.5, 36, 3, "FIRE STATION", "white", "charcoal")
    a.box(24, 1, 4, 12, 34, 12, "red", "Brick"); a.box(24, 35, 4, 14, 1.2, 14, "cream"); a.gable(24, 36.2, 4, 13, 5, 13, "charcoal", "Slate")
    for y in (10, 19, 28):
        window(a, 24, y, -2, 4, 5, "cream", sill=False)
    # an engine waits on the apron
    a.box(-22, 1.2, f - 13, 7.4, 6, 18, "red"); a.box(-22, 3.2, f - 21.6, 7, 3.2, 1.2, "glassdark", "Glass", glass=True, collide=False)
    a.box(-22, 3, f - 13, 7.6, 0.6, 18.1, "white", collide=False); a.box(-22, 7.4, f - 12, 2.2, 0.6, 15, "silver", "Metal")
    a.box(-22, 7.2, f - 20, 5, 0.7, 1, "blue", "Neon", glow=True)
    for s in (-1, 1):
        for z in (-19, -7):
            a.cyl(-22 + s * 3.3, 1.5, f + z, 3, 1.2, "rubber", axis="x")


def library():
    a = asset("Library", "Landmarks")
    w, d, f = 66, 42, -21
    for k in range(3):
        a.box(0, k * 0.7, f - 4 + k * 1.6, 36 - k * 2, 0.7, 10, "lightgrey", "Concrete")
    a.box(0, 0, 2, w + 1, 2.1, d - 3, "lightgrey", "Concrete")
    a.box(0, 2.1, 4, w, 18, d - 8, "sand"); a.box(0, 20.1, 1.5, w + 2, 2, d - 1, "cream")
    for k in range(6):
        x = -14 + k * 5.6
        a.cyl(x, 2.1, f + 2, 2.2, 18, "white", "Marble")
    a.gable(0, 22.1, f + 6, 35, 7, 14, "cream", along="z")
    a.text(0, 20.3, f + 0.3, 30, 1.7, "TOWN LIBRARY", "charcoal", "cream")
    door(a, 0, 2.1, f + 8, 6, 10, "wooddark", "white")
    for x in (-27, -20, 20, 27):
        window(a, x, 6, f + 8, 4.2, 9, "white")
    a.cyl(0, 22, 8, 20, 4, "white", "Marble"); a.ball(0, 25, 8, 18, "teal", "Metal")


def big_landmarks():
    a = asset("FerrisWheel", "Landmarks")               # the client turns WheelSpin / WheelCabin parts about the hub
    H, R = 31, 24
    a.box(0, 0, 0, 30, 1.2, 16, "wood", "WoodPlanks")
    for s in (-1, 1):
        for k in (-1, 1):
            a.box(k * 7, 0.4, s * 5.2, 1.5, H + 1.6, 1.5, "white", "Metal", rz=k * 25)
    a.cyl(0, H, 0, 4, 12.4, "red", "Metal", axis="z")
    n = 10
    for i in range(n):
        t = 2 * math.pi * i / n
        deg = math.degrees(t)
        m = t + math.pi / n
        a.box(R / 2 * math.cos(t), H + R / 2 * math.sin(t) - 0.3, 0, R, 0.6, 0.6, "white", "Metal", rz=deg, collide=False, name="WheelSpin")
        chord = 2 * R * math.sin(math.pi / n)
        c = R * math.cos(math.pi / n)
        for s in (-1, 1):
            a.box(c * math.cos(m), H + c * math.sin(m) - 0.35, s * 2.6, chord, 0.7, 0.7, "neonamber" if i % 2 else "accent", "Neon", rz=math.degrees(m) + 90, collide=False, glow=True, name="WheelSpin")
        x, y = R * math.cos(t), H + R * math.sin(t)
        col = ("red", "yellow", "teal", "blue", "purple")[i % 5]
        a.box(x, y - 4.2, 0, 4.4, 3.2, 4, col, collide=False, name="WheelCabin"); a.box(x, y - 0.4, 0, 5, 0.6, 4.6, "white", collide=False, name="WheelCabin")
    a.box(-12, 1.2, -10.5, 6, 7, 5, "red"); a.gable(-12, 8.2, -10.5, 7.4, 3, 6.4, "white")
    a.text(-12, 5, -13.2, 5, 1.8, "TICKETS", "white", "charcoal", key="static")

    a = asset("Lighthouse", "Landmarks")
    a.cyl(0, 0, 0, 26, 3, "midgrey", "Slate")
    for k in range(5):
        a.cyl(0, 3 + k * 10, 0, 15 - k * 1.5, 10, "white" if k % 2 == 0 else "red")
    a.cyl(0, 53, 0, 13, 1, "charcoal", "Metal"); a.cyl(0, 54, 0, 7, 6, "warm", "Neon", glow=True); a.cyl(0, 60, 0, 9.4, 1.2, "red"); a.ball(0, 61, 0, 6, "red")
    a.box(0, 3, -7.4, 4, 7, 1, "teal")

    a = asset("TowerCrane", "Landmarks")
    a.box(0, 0, 0, 12, 1.6, 12, "midgrey", "Concrete")
    for s in (-1, 1):
        for k in (-1, 1):
            a.box(s * 2, 1.6, k * 2, 0.7, 62, 0.7, "yellow", "Metal")
    for y in range(6):
        a.box(0, 8 + y * 9.4, -2, 5.4, 0.5, 0.5, "yellow", "Metal", rz=45, collide=False); a.box(-2, 8 + y * 9.4, 0, 0.5, 0.5, 5.4, "yellow", "Metal", rx=45, collide=False)
    a.box(0, 63, 0, 6, 5, 6, "charcoal", "Metal"); a.box(18, 65, 0, 52, 1.4, 2.2, "yellow", "Metal"); a.box(18, 67.6, 0, 46, 0.5, 0.5, "yellow", "Metal")
    a.box(-17, 65, 0, 20, 1.4, 2.4, "yellow", "Metal"); a.box(-24, 60, 0, 6, 6, 4, "midgrey", "Concrete"); a.box(0, 66, 0, 1.6, 11, 1.6, "yellow", "Metal")
    a.cyl(34, 26, 0, 0.3, 39, "black", "Metal", collide=False); a.box(34, 22, 0, 8, 4, 5, "woodlight", collide=False)

    a = asset("ConstructionFrame", "Landmarks")
    for lvl in range(3):
        a.box(0, lvl * 11, 0, 44, 1.2, 34, "lightgrey", "Concrete")
        if lvl < 2:
            for x in (-20, 0, 20):
                for z in (-15, 15):
                    a.box(x, lvl * 11 + 1.2, z, 1.8, 9.8, 1.8, "orange", "Metal")
    a.box(-10, 23.2, 6, 10, 4, 6, "brick", "Brick"); a.box(8, 23.2, -4, 12, 1, 5, "wood", "WoodPlanks")
    a.text(0, 3.4, -18, 26, 5, "COMING SOON: RUSH ARENA", "charcoal", "yellow", key="static")


def street():
    a = asset("TrafficLight", "Signals")                # faces -Z, toward approaching drivers; lamps are switched by clients
    a.cyl(0, 0, 0, 0.7, 15, "charcoal", "Metal"); a.box(-4.2, 14.4, 0, 9, 0.5, 0.5, "charcoal", "Metal", collide=False)
    for x, y in ((-8, 11.4), (0, 7)):
        a.box(x, y, -0.5, 1.9, 4.8, 1, "black", collide=False)
        for k, (n, c) in enumerate((("LampRed", "neonred"), ("LampAmber", "neonamber"), ("LampGreen", "accent"))):
            a.cyl(x, y + 3.9 - k * 1.5, -1.05, 1.15, 0.25, c, axis="z", collide=False, name=n)

    a = asset("StreetName", "Signs")
    a.cyl(0, 0, 0, 0.4, 10.4, "charcoal", "Metal", collide=False)
    a.text(0, 9, -0.3, 9, 1.4, "STREET", "white", "navy"); a.text(-0.3, 7.4, 0, 9, 1.4, "ROAD", "white", "navy", ry=90, key="sign2")

    a = asset("MarketStall")
    for x in (-4.4, 4.4):
        a.box(x, 0, -2.4, 0.4, 8, 0.4, "wood", "Wood"); a.box(x, 0, 2.4, 0.4, 9, 0.4, "wood", "Wood")
    a.box(0, 0, -1.6, 9.6, 3, 3, "woodlight", "WoodPlanks")
    for i in range(4):
        a.box(-3.75 + i * 2.5, 8.2, 0, 2.5, 0.3, 7, "coral" if i % 2 else "cream", "Fabric", rx=9, collide=False)
        a.box(-3.6 + i * 2.4, 3, -1.6, 1.9, 0.9, 2.2, ("red", "yellow", "green", "orange")[i], collide=False)

    a = asset("FoodTruck")
    a.box(0, 1.3, 0, 7, 7.4, 16, "yellow"); a.box(0, 1.3, -9.4, 6.8, 3.6, 3.4, "yellow"); a.box(0, 4.8, -8.4, 6.2, 2.8, 1.4, "glassdark", "Glass", rx=-20, collide=False)
    a.box(3.5, 4, 1, 0.3, 3, 9, "charcoal", collide=False); a.box(4.8, 7.2, 1, 3, 0.25, 9.6, "coral", "Fabric", rz=-14, collide=False); a.box(4, 3.7, 1, 1.4, 0.3, 9, "wood", "Wood", collide=False)
    a.text(3.6, 1.7, 1, 9, 1.7, "HOT WRAPS", "charcoal", "cream", ry=-90, key="static")
    for s in (-1, 1):
        for z in (-6.5, 5):
            a.cyl(s * 3, 1.4, z, 2.8, 1.2, "rubber", axis="x", collide=False)

    a = asset("PicnicTable")
    a.box(0, 2.6, 0, 7, 0.35, 3.2, "wood", "WoodPlanks")
    for s in (-1, 1):
        a.box(0, 1.5, s * 2.7, 7, 0.3, 1.2, "wood", "WoodPlanks"); a.box(s * 2.4, 0, 0, 0.4, 2.6, 5.4, "wooddark", "Wood")

    a = asset("Dumpster")
    a.box(0, 0.4, 0, 7.4, 4, 4, "leafdark", "Metal"); a.box(0, 4.4, 0.2, 7.7, 0.4, 4.4, "charcoal", rx=5); a.box(4.9, 0, 0.4, 1.8, 2.2, 1.8, "black", ry=20)

    a = asset("SandwichBoard")
    a.text(0, 0.2, -0.5, 2.6, 3.6, "TODAY: 2 FOR 1", "white", "charcoal")
    a.box(0, 0.2, 0.6, 2.6, 3.6, 0.25, "wood", "Wood", rx=-12, collide=False)

    a = asset("PhoneBox")
    a.box(0, 0, 0, 3.4, 0.5, 3.4, "charcoal"); a.box(0, 0.5, 0, 3.1, 7.4, 3.1, "red"); a.box(0, 1.6, 0, 2.3, 5.2, 3.3, "glass", "Glass", glass=True, collide=False)
    a.box(0, 1.6, 0, 3.3, 5.2, 2.3, "glass", "Glass", glass=True, collide=False); a.box(0, 7.9, 0, 3.5, 0.8, 3.5, "red")

    a = asset("Hydrant")
    a.cyl(0, 0, 0, 1.1, 2, "red"); a.ball(0, 2.1, 0, 1.2, "red"); a.cyl(0, 1.4, 0, 0.6, 1.9, "yellow", axis="x")

    a = asset("Playground")
    a.box(0, 0, 0, 34, 0.25, 24, "sand", "Sand", collide=False)
    for x in (-9, -1):
        a.box(x, 0, 3, 0.5, 9, 0.5, "red", "Metal"); a.box(x, 0, 7, 0.5, 9, 0.5, "red", "Metal")
    a.box(-5, 9, 5, 9, 0.5, 0.5, "red", "Metal")
    for x in (-7, -3):
        a.box(x, 2, 5, 1.8, 0.3, 1, "charcoal", collide=False); a.box(x, 2.3, 5, 0.15, 6.7, 0.15, "silver", "Metal", collide=False)
    a.box(9, 0, 5, 5, 7, 5, "blue"); a.gable(9, 11, 5, 6, 3, 6, "yellow"); a.box(6.8, 7, 5, 0.4, 4, 5, "yellow"); a.box(11.2, 7, 5, 0.4, 4, 5, "yellow")
    a.box(9, 3.1, -3, 3, 0.4, 13, "yellow", rx=-33)
    a.cyl(-8, 0, -6, 7, 0.9, "teal"); a.cyl(-8, 0.9, -6, 0.5, 3, "silver", "Metal")

    a = asset("Sailboat")
    a.wedge(0, 0, -5, 5, 2.6, 5, "white", collide=False, rx=180); a.box(0, 0, 2, 5, 2.6, 9, "white", collide=False); a.box(0, 2.4, 1, 4.4, 0.4, 9, "wood", collide=False)
    a.cyl(0, 2, 0, 0.4, 19, "wooddark", "Wood", collide=False); a.wedge(0, 5, 4, 0.25, 14, 8, "coral", "Fabric", ry=180, collide=False)


def build():
    hospital(); cinema(); petrol(); school(); fire_station(); library(); big_landmarks(); street()
