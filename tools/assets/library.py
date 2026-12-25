"""Every model of the world: houses (homes.py), shops and landmarks (buildings.py), the outskirts, and street props (here).

Native parts only. Colours written "@wall" etc. are slots that a placement can repaint, so neighbours differ.
"""
import math
from dsl import Asset
import homes, buildings
from homes import D, DS, W

LIB = {}
PLANTS = ("TreeOak", "TreeMaple", "TreeBirch", "TreePine", "TreeSpruce", "Bush", "Hedge")   # only markers in the baked town


def asset(name, category="Props", **slots):
    a = Asset(name, category)
    a.slots = slots
    LIB[name] = a
    return a


def props():
    a = asset("StreetLamp")                               # steel post with a cobra head
    a.cyl(0, 0, 0, 1.5, 1.4, "edge", "Metal"); a.cyl(0, 1.4, 0, 0.55, 13.8, "edge", "Metal")
    a.tube((0, 14.8, 0), (0, 16.6, -1.5), 0.45, "edge", "Metal", **DS); a.tube((0, 16.5, -1.3), (0, 16.8, -4.4), 0.45, "edge", "Metal", **DS)
    a.box(0, 16.3, -5.4, 1.5, 0.5, 3.6, "edge", "Metal", **DS); a.box(0, 16.1, -5.6, 1.1, 0.24, 2.6, "warm", "Neon", glow=True, **DS)

    a = asset("TownLamp")                                 # old-fashioned lantern on Main Street
    a.box(0, 0, 0, 1.5, 0.6, 1.5, "edge", "Metal"); a.cyl(0, 0.6, 0, 0.9, 2, "edge", "Metal"); a.cyl(0, 2.6, 0, 0.45, 8.6, "edge", "Metal")
    a.box(0, 11.2, 0, 1.0, 0.35, 1.0, "edge", "Metal", **DS); a.box(0, 11.5, 0, 1.0, 1.7, 1.0, "warm", "Neon", glow=True, **DS)
    a.box(0, 13.2, 0, 1.7, 0.3, 1.7, "edge", "Metal", **DS); a.box(0, 13.5, 0, 0.9, 0.4, 0.9, "edge", "Metal", **DS)
    for k in range(6):                                    # winter: a spiral of greenery
        t, u = k * 1.3, (k + 1) * 1.3
        a.tube((math.sin(t) * 0.42, 3 + k * 1.2, math.cos(t) * 0.42), (math.sin(u) * 0.42, 4.2 + k * 1.2, math.cos(u) * 0.42), 0.4, "33523A", "Grass", **W)

    a = asset("Bench")
    for x in (-2.6, 2.6):
        a.box(x, 0, 0.1, 0.3, 1.7, 1.7, "edge", "Metal"); a.tube((x, 1.6, 0.8), (x, 3.7, 1.2), 0.3, "edge", "Metal", **DS)
    for k in range(3):
        a.box(0, 1.7, -0.6 + k * 0.6, 6.4, 0.22, 0.48, "timber", "Wood", **({} if k == 1 else DS)); a.box(0, 2.3 + k * 0.52, 0.85 + k * 0.1, 6.4, 0.42, 0.18, "timber", "Wood", rx=11, **DS)
    a = asset("PicnicTable")
    a.box(0, 2.6, 0, 7, 0.3, 3, "timberpale", "WoodPlanks")
    for s in (-1, 1):
        a.box(0, 1.5, s * 2.7, 7, 0.25, 1.1, "timberpale", "WoodPlanks", **D); a.tube((s * 2.4, 0, -2.6), (s * 2.4, 2.6, 0.9), 0.35, "timber", "Wood", **DS); a.tube((s * 2.4, 0, 2.6), (s * 2.4, 2.6, -0.9), 0.35, "timber", "Wood", **DS)

    # simple stand-ins, used by the previews only: the game grows its own plants on the markers
    for name, h, w, c in (("TreeOak", 24, 18, "foliage"), ("TreeMaple", 22, 16, "foliage"), ("TreeBirch", 24, 11, "foliage"), ("TreePine", 32, 11, "forest"), ("TreeSpruce", 26, 12, "forest"), ("Bush", 0, 3.6, "foliage")):
        a = asset(name)
        a.cyl(0, 0, 0, 1.2, max(1, h * 0.6), "timberdark", "Wood"); a.ball(0, h * 0.6 + w * 0.3, 0, w, c, "Grass", foliage=True, collide=False)
    a = asset("Hedge")
    a.box(0, 0, 0, 10, 3, 2.2, "foliage", "Grass", foliage=True)

    # fences and yard things
    a = asset("Fence", paint="timberpale")                # upright boards
    a.box(0, 0.2, 0, 11, 4.6, 0.25, "@paint", "WoodPlanks")
    for x in (-5.5, 0):
        a.box(x, 0, 0.3, 0.6, 5.1, 0.6, "@paint", "Wood", **D)
    a = asset("PicketFence")
    for y in (0.9, 2.3):
        a.box(0, y, 0.15, 11, 0.35, 0.2, "trim", **DS)
    for k in range(6):
        a.box(-4.6 + k * 1.84, 0.2, 0, 0.9, 3.0 + (0.4 if k == 0 else 0), 0.18, "trim", **DS)
    a = asset("Shed", wall="barnred", roof="metalroof")
    homes.walls(a, 13, 8, 10, kind="batten", y=0.5, corners=False); a.pitched(0, 8.5, 0, 13, 3.6, 10, mat="Metal", over=1, side=0.8, trim=None)
    homes.door(a, 0, 0.5, -5, 5, 6.4, "trim", "trim", lite=False, pair=True, step=False)
    a = asset("WoodPile")
    for r in range(2):
        for c in range(4):
            a.cyl(-2.3 + c * 1.45 + (r % 2) * 0.7, 0.75 + r * 1.25, 0, 1.45, 3.2, ("timberpale", "timber", "B89468")[(r + c) % 3], "Wood", axis="z", **DS)
    a.box(0, 0, 0, 6.4, 2.6, 2.6, "timberdark", "Wood", shadow=False)
    a = asset("Mailbox", box="edge")
    a.box(0, 0, 0, 0.42, 3.4, 0.42, "timber", "Wood", **D); a.box(0, 3.4, -0.1, 1.1, 0.7, 2.1, "@box", "Metal", **D); a.cyl(0, 4.1, -0.1, 1.1, 2.1, "@box", "Metal", axis="z", **D)
    a.box(0.62, 3.9, -0.5, 0.1, 0.9, 0.25, "enamel", "Metal", **DS)
    a = asset("PostBox")
    a.box(0, 0.5, 0, 2.1, 3.6, 2.0, "navyblue", "Metal"); a.cyl(0, 4.1, 0, 2.0, 2.1, "navyblue", "Metal", axis="x", **D); a.box(0, 4.1, -1.02, 1.5, 0.4, 0.1, "edge", "Metal", **DS)
    for x in (-0.8, 0.8):
        a.box(x, 0, 0, 0.3, 0.5, 1.6, "edge", "Metal", **DS)
    a = asset("Bin")
    a.cyl(0, 0, 0, 1.9, 3.1, "edge", "Metal"); a.cyl(0, 3.1, 0, 2.2, 0.3, "edge", "Metal", **DS)
    for k in range(4):
        a.box(0, 0.3, 0, 2.05 if k % 2 else 0.3, 2.6, 0.3 if k % 2 else 2.05, "timberdark", "Wood", ry=45 * (k // 2), **DS)
    a = asset("Dumpster")
    a.box(0, 0.4, 0, 8, 4, 4.4, "forest", "Metal"); a.box(0, 4.4, -0.2, 8.2, 0.3, 4.6, "edge", rx=-5, **DS)
    for k in range(4):
        a.box(-3 + k * 2, 0.6, 0, 0.3, 3.4, 4.7, "forest", "Metal", **DS)
    a = asset("HydrantRed")
    a.cyl(0, 0, 0, 1.0, 2.2, "enamel", "Metal"); a.ell(0, 2.2, 0, 1.0, 0.8, 1.0, "enamel", "Metal"); a.cyl(0, 1.4, 0, 0.6, 1.7, "ash", "Metal", axis="x", **DS)

    # road furniture
    def sign(name, col, txt):
        s = asset(name)
        s.box(0, 0, 0.1, 0.3, 10.2, 0.2, "ash", "Metal", **D)
        if name == "SignStop":                            # octagon: two crossed squares
            for r in (0, 45):
                s.box(0, 6.8, -0.1 - r * 0.0004, 3.0, 3.0, 0.16, "trim", rz=r, **D)
            s.text(0, 7.5, -0.22, 3.2, 1.6, txt, "trim", col, key="static")
            for r in (22.5, 67.5):
                s.box(0, 6.95, -0.2, 2.75, 2.75, 0.06, col, rz=r, **DS)
        else:
            s.box(0, 6, -0.1, 3.4, 4.2, 0.16, "trim", **D); s.text(0, 6.3, -0.16, 3.0, 3.6, txt, "ink" if name == "SignSpeed30" else "bluesteel", "trim", key="static")
    sign("SignSpeed30", "trim", "SPEED LIMIT 30"); sign("SignParking", "trim", "P"); sign("SignStop", "enamel", "STOP")
    a = asset("Bollard")
    a.cyl(0, 0, 0, 0.9, 3.2, "yellow", "Metal"); a.cyl(0, 2.3, 0, 0.94, 0.35, "neonwhite", **DS)
    a = asset("TrafficCone")
    a.box(0, 0, 0, 1.8, 0.25, 1.8, "orange"); a.cyl(0, 0.25, 0, 1.2, 0.8, "orange"); a.cyl(0, 1.05, 0, 0.9, 0.6, "white"); a.cyl(0, 1.65, 0, 0.6, 0.8, "orange")
    a = asset("GuardRail")                                # one 24 stud length
    for x in (-9, 3):
        a.box(x, 0, 0.35, 0.7, 2.7, 0.7, "timberdark", "Wood")
    a.box(0, 1.5, -0.1, 24, 1.1, 0.25, "ash", "Metal"); a.box(0, 1.95, -0.26, 24, 0.22, 0.12, "silver", "Metal", **DS)
    a = asset("UtilityPole", "Roadside")                  # the wires hang between these points, see Region.wires
    a.cyl(0, 0, 0, 1.2, 38, "timberdark", "Wood"); a.box(0, 34.4, 0, 11, 0.6, 0.6, "timberdark", "Wood", **D)
    for x in (-5, 0, 5):
        a.cyl(x, 35, 0, 0.45, 0.9, "ash", **DS)
    a = asset("PoleTransformer", "Roadside")
    a.cyl(0, 0, 0, 1.2, 38, "timberdark", "Wood"); a.box(0, 34.4, 0, 11, 0.6, 0.6, "timberdark", "Wood", **D); a.cyl(1.5, 27, 0, 2.2, 3.6, "ash", "Metal", **D)
    for x in (-5, 0, 5):
        a.cyl(x, 35, 0, 0.45, 0.9, "ash", **DS)
    a = asset("BusShelter")
    a.box(0, 0, 0, 16, 0.3, 6, "slabgrey", "Concrete")
    for x in (-7, 0, 7):
        a.box(x, 0.3, 2.3, 0.4, 8, 0.4, "edge", "Metal")
    a.box(0, 1.2, 2.3, 14, 6.4, 0.15, "fog", "Glass", transp=0.6, name="ShopGlass", shadow=False); a.box(0, 8.3, 0.4, 16.4, 0.4, 6.2, "edge", "Metal", rx=5, **D)
    a.box(0, 1.8, 1.2, 10, 0.3, 1.5, "timber", "Wood")

    # Main Street
    a = asset("CafeTable", accent="enamel")
    a.cyl(0, 0, 0, 1.6, 0.2, "edge", "Metal"); a.cyl(0, 0.2, 0, 0.25, 7.6, "timberpale", "Wood"); a.cyl(0, 2.6, 0, 3.4, 0.2, "timber", "Wood")
    a.hipped(0, 6.4, 0, 7.6, 1.7, 7.6, "@accent", "Fabric", trim=None, snow=False)
    for x in (-2.7, 2.7):
        a.box(x, 1.5, 0, 1.4, 0.2, 1.4, "timber", "Wood", **D); a.box(x * 1.22, 1.6, 0, 0.18, 1.8, 1.4, "timber", "Wood", **DS); a.box(x, 0, 0, 1.2, 1.5, 0.2, "edge", "Metal", **DS)
    a = asset("Planter", tub="timber")
    a.box(0, 0, 0, 7, 1.7, 2.2, "@tub", "WoodPlanks"); a.box(0, 1.5, 0, 7.3, 0.3, 2.5, "timberdark", "Wood", **DS)
    for k in range(4):
        a.ell(-2.5 + k * 1.7, 2.2, 0, 2.3, 1.9, 2.0, ("foliage", "5C7A4C")[k % 2], "Grass"); a.ell(-1.9 + k * 1.5, 2.9, -0.4, 0.9, 0.7, 0.9, ("wine", "trim")[k % 2], shadow=False)
    a = asset("FlowerBed", rim="slabgrey")
    a.cyl(0, 0, 0, 11, 1.0, "@rim", "Limestone"); a.cyl(0, 0.8, 0, 10, 0.4, "earth", "Ground", **DS)
    for q in range(6):
        an = math.radians(q * 60)
        a.ell(math.sin(an) * 3.2, 1.6, math.cos(an) * 3.2, 3.2, 1.8, 3.2, ("foliage", "5C7A4C", "wine")[q % 3], "Grass", shadow=False)
    a.ell(0, 2.0, 0, 4, 3.4, 4, "foliage", "Grass")
    a = asset("Fountain")
    a.cyl(0, 0, 0, 26, 1.7, "slabgrey", "Limestone"); a.cyl(0, 1.3, 0, 23.4, 0.5, "5E8291", "Glass", glass=True, **D); a.cyl(0, 1.7, 0, 26.6, 0.4, "bone", "Limestone", **D); a.cyl(0, 1.72, 0, 23.4, 0.42, "5E8291", "Glass", glass=True, **DS)
    a.cyl(0, 0, 0, 5, 3.4, "slabgrey", "Limestone"); a.cyl(0, 3.4, 0, 2.2, 3, "bone", "Limestone"); a.cyl(0, 6.2, 0, 11.4, 0.7, "bone", "Limestone", **D); a.cyl(0, 6.62, 0, 10.2, 0.32, "5E8291", "Glass", glass=True, **DS)
    a.cyl(0, 6.8, 0, 1.4, 3, "bone", "Limestone", **D); a.cyl(0, 9.6, 0, 4.4, 0.5, "bone", "Limestone", **D); a.ell(0, 10.4, 0, 1.2, 2.2, 1.2, "foam")
    a = asset("Gazebo")                                   # timber bandstand
    a.box(0, 0, 0, 24, 1.5, 24, "slabgrey", "Limestone"); a.box(0, 1.5, 0, 23, 0.2, 23, "timberpale", "WoodPlanks", **D)
    for x in (-10, 10):
        for z in (-10, 10):
            a.box(x, 1.6, z, 1.2, 9.6, 1.2, "trim", "Wood")
            for t in ((-math.copysign(3, x), 0), (0, -math.copysign(3, z))):
                a.tube((x, 8, z), (x + t[0], 11, z + t[1]), 0.6, "trim", "Wood", **DS)
    for s in (-1, 1):
        a.box(0, 10.8, s * 10, 21.4, 1.0, 1.0, "trim", "Wood", **D); a.box(s * 10, 10.8, 0, 1.0, 1.0, 21.4, "trim", "Wood", **D)
        b = Asset("rail"); homes.rail(b, -9.4, 9.4, 1.5, 0, n=9); a.add(b, s * 10, 0, 0, 90)
        homes.lights(a, -11, 11.4, 11, 11.4, s * 13.2, 2.4)
    b = Asset("rail"); homes.rail(b, -9.4, 9.4, 1.5, 0, n=9); a.add(b, 0, 0, 10, 0)
    a.hipped(0, 12.6, 0, 27, 7.4, 27, "shinglegreen"); a.box(0, 19.2, 0, 4, 2.6, 4, "trim", **D); a.hipped(0, 22.6, 0, 6, 3.4, 6, "shinglegreen")
    a.box(0, 0, -13, 8, 0.8, 2.4, "slabgrey", "Limestone")

    # work yards
    a = asset("DeliveryBox")
    a.box(0, 0, 0, 2.6, 2.0, 2.6, "woodlight"); a.box(0, -0.02, 0, 0.6, 2.06, 2.64, "sand"); a.box(0, 0.5, -1.32, 1.1, 0.8, 0.06, "white")
    a = asset("Pallet")
    a.box(0, 0.55, 0, 6, 0.35, 6, "timberpale", "WoodPlanks")
    for z in (-2.6, 2.6):
        a.box(0, 0, z, 6, 0.55, 0.6, "timber", "Wood", **DS)
    a.box(-1.2, 0.9, -1, 3, 2.6, 3.2, "B98F60", "Cardboard"); a.box(1.6, 0.9, 1.2, 2.6, 2.0, 2.8, "A67F52", "Cardboard"); a.box(-1.0, 3.5, -0.8, 2.2, 1.8, 2.2, "C49B6A", "Cardboard", ry=14)
    a.cyl(1.7, 0.9, -1.7, 2.2, 2.9, "bluesteel", "Metal", **D)
    a = asset("Billboard", ground="ink")
    for x in (-10, 0, 10):
        a.box(x, 0, 0.9, 1.2, 21, 1.2, "timberdark", "Wood"); a.tube((x, 0, 7), (x, 13, 1.4), 0.7, "timberdark", "Wood", **DS)
    a.box(0, 8, 0, 31, 13.6, 0.8, "timberpale", "WoodPlanks"); a.text(0, 8.6, -0.55, 29.8, 12.4, "DRIVE FAST. TIP FASTER.", "mustard", "@ground")
    for x in (-9, 9):
        a.tube((x, 21.4, 0), (x, 22.4, -3), 0.25, "edge", "Metal", **DS); a.box(x, 22, -3.2, 2.2, 0.4, 0.9, "warm", "Neon", glow=True, **DS)


def parked(name, color, van=False):
    """Previews only: the server stands real car models on the markers."""
    a = asset(name, "ParkedCars")
    a.box(0, 1.0, 0, 6.4, 2.6, 14.6, color); a.box(0, 3.6, 0.8, 5.6, 3 if van else 1.9, 11 if van else 7.6, color if van else "panedark")
    for s in (-1, 1):
        for z in (-4.5, 4.5):
            a.cyl(s * 2.75, 1.25, z, 2.5, 1.2, "rubber", axis="x")


def build():
    import outskirts, speedway
    outskirts.models(); speedway.models()
    homes.build(LIB); buildings.build(LIB); props()
    parked("ParkedCoral", "coral"); parked("ParkedNavy", "navy"); parked("ParkedCream", "cream"); parked("ParkedVan", "white", True); parked("ParkedCab", "yellow")
    return LIB
