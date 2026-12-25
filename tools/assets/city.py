"""Pinebrook: Main Street and the town square in the middle, four neighbourhoods of winding lanes round it.

The layout is fixed by the points below; everything random comes from seeded generators, so a rebuild gives the same town.
"""
import math
import outskirts, speedway
from dsl import Asset
from region import LANE, MAIN, STREET, Region, dist, draw_bridges, draw_roads, heading

SLAB = 0.5                                  # height of the pavement on Main Street
WALK = 14                                   # its width
SIGNALS = ((0, 0), (-240, 0), (240, 0), (0, -240), (0, 240))

FOOD = ["Golden Fork Grill", "Noodle Nook", "Burger Barn", "Casa Forno", "Taco Tide", "Sushi Spot", "Curry Corner", "Waffle Wagon"]
SHOPS = ["Corner Mart", "Little Loaf Bakery", "Page Turner Books", "Petal & Stem", "Vinyl Vault", "Paws & Co Pets", "Main Street Pharmacy"]


def lay_roads(R):
    m = 1060
    R.road([(0, -m), (0, -960), (40, -760), (30, -600), (0, -480), (0, -240), (0, 0), (0, 240), (0, 480), (-40, 640), (-40, 800), (0, 960), (0, m)], MAIN, "main", 90, "Highway 27")
    R.road([(-m, 0), (-940, 0), (-780, -40), (-620, -20), (-480, 0), (-240, 0), (0, 0), (240, 0), (480, 0), (640, 30), (800, 30), (940, 0), (m, 0)], MAIN, "main", 90, "Main Street")
    for z, name in ((-240, "First Street"), (240, "Third Street")):
        R.road([(-240, z), (0, z), (240, z)], STREET, "street", name=name)
    R.road([(-240, -240), (-240, 0), (-240, 240)], STREET, "street", name="Oak Avenue")
    R.road([(240, -240), (240, 0), (240, 240), (240, 360), (240, 480)], STREET, "street", name="Elm Avenue")
    lane = lambda name, pts, step=68: R.road(pts, LANE, "lane", step, name)
    lane("Maple Ridge", [(-240, -240), (-430, -270), (-610, -350), (-660, -480), (-600, -630), (-430, -710), (-240, -610), (-120, -490), (0, -480)])
    lane("Ridge Link", [(-660, -480), (-860, -500), (-m, -480)]); lane("Summit Road", [(-430, -710), (-500, -880), (-480, -m)]); lane("Birch Lane", [(-430, -270), (-470, -140), (-480, 0)])
    lane("Church Hill", [(240, -240), (430, -250), (620, -330), (690, -480), (600, -640), (400, -690), (230, -610), (120, -490), (0, -480)])
    lane("Chapel Road", [(690, -480), (880, -510), (m, -480)]); lane("Aspen Lane", [(430, -250), (470, -130), (480, 0)])
    lane("Willow Creek", [(-240, 240), (-430, 250), (-620, 330), (-690, 490), (-600, 650), (-410, 700), (-230, 620), (-120, 490), (0, 480)])
    lane("Creek Road", [(-690, 490), (-870, 515), (-1040, 520)]); lane("Cedar Lane", [(-430, 250), (-470, 130), (-480, 0)])
    lane("Quarry Road", [(0, 480), (120, 480), (240, 480), (420, 490), (640, 450), (860, 500), (m, 480)]); lane("Clover Lane", [(240, 240), (430, 250), (600, 330), (640, 450)])
    lane("Southgate", [(420, 490), (400, 640), (470, 800), (480, m)]); lane("Hazel Lane", [(430, 250), (470, 130), (480, 0)])


# ================================================================== Main Street
def block(R, sx, sz):
    """One raised town block: paved edge with rounded corners. Returns its middle."""
    g = R.g
    x0, x1, z0, z1 = (MAIN, 240 - STREET, MAIN, 240 - STREET)
    cx, cz, w, d, r = sx * (x0 + x1) / 2, sz * (z0 + z1) / 2, x1 - x0, z1 - z0, 13
    g.box(cx, -0.56, cz, w, 0.55, d, "tarmac", "Asphalt", name="Road")
    for col, mat, inset, top in (("concrete", "Concrete", 0, SLAB - 0.03), ("slabgrey", "Pavement", 0.9, SLAB)):
        q = r - inset
        g.box(cx, -0.5, cz, w - 2 * r, top + 0.5, d - 2 * inset, col, mat, name="Pavement")
        for s in (-1, 1):
            g.box(cx + s * (w / 2 - (r + inset) / 2), -0.5, cz, r - inset, top + 0.5, d - 2 * r, col, mat, name="Pavement")
            for t in (-1, 1):
                g.cyl(cx + s * (w / 2 - r), -0.5, cz + t * (d / 2 - r), 2 * q, top + 0.496, col, mat, name="Pavement")
    # joints between the slabs
    for s in (-1, 1):
        for k in range(1, 14):
            g.box(cx - w / 2 + k * w / 14, SLAB - 0.05, cz + s * (d / 2 - WALK / 2 - 0.4), 0.14, 0.065, WALK - 1, "concrete", "Concrete", collide=False, name="Detail")
            g.box(cx + s * (w / 2 - WALK / 2 - 0.4), SLAB - 0.05, cz - d / 2 + k * d / 14, WALK - 1, 0.065, 0.14, "concrete", "Concrete", collide=False, name="Detail")
    R.pads.append((cx, cz, w, d, 0)); R.solid.append((cx, cz, 0.7 * w))
    return cx, cz, w, d


def centre(R):
    g, fx = R.g, R.fx
    top = SLAB
    def lay(x, z, w, d, col, mat, up=0.05, name="Path"):
        g.box(x, top - 0.1, z, w, 0.1 + up, d, col, mat, name=name)
    def disc(x, z, dia, col, mat, up=0.06, name="Path"):
        g.cyl(x, top - 0.1, z, dia, 0.1 + up, col, mat, name=name)
    main, first, third = R.named("Main Street"), R.named("First Street"), R.named("Third Street")
    looks = ("StoreBrick", "StorePainted", "StoreTall", "StoreLow", "StorePainted", "StoreBrick", "StoreLow", "StoreTall")
    paints = {"StoreBrick": [dict(), dict(wall="oldbrick", accent="mustard"), dict(wall="tanbrick", accent="navyblue"), dict(wall="palebrick", accent="ink")],
              "StorePainted": [dict(), dict(wall="dusk", accent="ink"), dict(wall="oat", accent="enamelgreen"), dict(wall="moss", accent="timberdark")],
              "StoreTall": [dict(), dict(wall="redbrick", trim="bone", accent="ink"), dict(wall="palebrick", trim="trim", accent="wine")],
              "StoreLow": [dict(), dict(wall="redbrick", accent="mustard"), dict(wall="dusk", accent="enamel")]}
    used, names = {}, {"Restaurant": iter(FOOD), "Shop": iter(SHOPS)}
    order = 0

    def row(cx, sz):
        """Five storefronts shoulder to shoulder, facing Main Street."""
        nonlocal order
        ry = 180 if sz < 0 else 0
        for k in range(5):
            look = looks[(order * 3 + (1 if sz < 0 else 0)) % len(looks)]
            kind = "Restaurant" if order % 2 == 0 else "Shop"
            name = next(names[kind])
            n = used[look] = used.get(look, 0) + 1
            x, z = cx + (k - 2) * 36, sz * (MAIN + WALK + 22)
            R.place(look, x, z, ry, top, sign=name.upper(), paint=paints[look][(n - 1) % len(paints[look])])
            R.stop(name, kind, *R.nearest(x, sz * (MAIN + 4)))
            f = sz * (MAIN + 11)
            if kind == "Restaurant":
                R.place("CafeTable", x - 11, f, 0, top, paint=dict(accent=fx.choice(("enamel", "forest", "mustard", "bluesteel"))))
            else:
                R.place(fx.choice(("Planter", "Bench", "Planter")), x + 10, f + sz * 1.0, ry, top)
            order += 1

    def kerbside(cx, cz, w, d, trees="TreeMaple"):
        """Lamps, trees in the pavement, bins and boxes round a block."""
        for s in (-1, 1):
            for k in range(4):
                x = cx + (k - 1.5) * 48
                z = cz + s * (d / 2 - 3)
                R.place("TownLamp", x, z, 0, top)
                if k < 3:
                    lay(x + 24, z - s * 0.6, 5, 5, "earth", "Ground", 0.02); R.place(trees, x + 24, z - s * 0.6, 0, top, scale=0.72)
                z = cz + (k - 1.5) * 48
                x = cx + s * (w / 2 - 3)
                if k % 2:
                    R.place("TownLamp", x, z, 0, top)
                else:
                    lay(x - s * 0.6, z, 5, 5, "earth", "Ground", 0.02); R.place("TreeOak" if s > 0 else trees, x - s * 0.6, z, 0, top, scale=0.72)
            R.place("Bin", cx + s * 60, cz + s * (d / 2 - 3.4), 0, top); R.place("PostBox" if s > 0 else "HydrantRed", cx - s * 74, cz + s * (d / 2 - 3.4), 180 if s > 0 else 0, top)

    def yard(cx, z0, z1, cars=0.5):
        """Parking behind the shops, reached from the side streets."""
        lay(cx, (z0 + z1) / 2, 166, abs(z1 - z0), "tarmac", "Asphalt", 0.03, "Lot")
        s = 1 if z1 > z0 else -1
        R.bays(cx, z1 - s * 11, 13, 0, top + 0.03, cars)
        for k in (-1, 1):
            R.place("Dumpster", cx + k * 62, z0 + s * 4, 0 if s < 0 else 180, top + 0.03)

    # north west: the town square
    cx, cz, w, d = block(R, -1, -1)
    kerbside(cx, cz, w, d)
    R.place("TownHall", cx, -170, 180, top)
    R.stop("Town Hall", "Office", *R.nearest(cx + 40, -MAIN - 4))
    for s in (-1, 1):
        lay(cx + s * 48, -84, 70, 84, "townlawn", "LeafyGrass", 0.07, "Lawn"); lay(cx + s * 66, -168, 36, 62, "townlawn", "LeafyGrass", 0.07, "Lawn")
    lay(cx, -84, 26, 84, "tanbrick", "Brick", 0.04)
    lay(cx, -84, 166, 10, "tanbrick", "Brick", 0.09); disc(cx, -84, 62, "tanbrick", "Brick", 0.11); disc(cx, -84, 34, "slabgrey", "Limestone", 0.5); disc(cx, -84, 31, "earth", "Ground", 0.55)
    R.place("TreeSpruce", cx, -84, 0, top + 0.4, scale=1.75)
    tree_lights(R, cx, top + 0.4, -84)
    for k in range(8):
        an = math.radians(k * 45 + 22.5)
        R.place("Bench", cx + math.sin(an) * 24, -84 + math.cos(an) * 24, math.degrees(an), top + 0.1)
    R.place("Gazebo", cx - 58, -62, 0, top + 0.06); R.place("Fountain", cx + 60, -62, 0, top + 0.06)
    for x, z, kind in ((-34, -112, "TreeOak"), (36, -112, "TreeMaple"), (-74, -108, "TreeMaple"), (76, -108, "TreeOak"), (-70, -150, "TreeBirch"), (72, -150, "TreeBirch"), (-30, -56, "TreeBirch"), (32, -56, "TreeBirch")):
        R.place(kind, cx + x, z, 0, top + 0.06)
    for s in (-1, 1):
        for k in range(4):
            R.place("Hedge", cx + s * (20 + k * 10.2), -121, 0, top + 0.06)
        for k in range(3):
            R.place("Bush", cx + s * (30 + k * 6), -140, 0, top + 0.06)

    # north east: shops, then the bank and the library behind them
    cx, cz, w, d = block(R, 1, -1)
    kerbside(cx, cz, w, d, "TreeOak"); row(cx, -1)
    R.place("Bank", cx - 56, -183, 0, top); R.stop("Pinebrook Savings", "Office", *R.nearest(cx - 56, -216))
    R.place("Hall", cx + 34, -184, 0, top, sign="LIBRARY"); R.stop("Pinebrook Library", "Office", *R.nearest(cx + 34, -216))
    yard(cx, -88, -156)
    # south west: shops, the post office and the fire station
    cx, cz, w, d = block(R, -1, 1)
    kerbside(cx, cz, w, d, "TreeOak"); row(cx, 1)
    R.place("Hall", cx - 48, 182, 180, top, sign="POST OFFICE", paint=dict(wall="oldbrick", roof="shinglegreen", accent="navyblue")); R.stop("Post Office", "Office", *R.nearest(cx - 48, 216))
    R.place("FireStation", cx + 44, 178, 180, top); R.stop("Fire Station", "Office", *R.nearest(cx + 44, 216))
    lay(cx + 49, 208, 56, 13, "slabgrey", "Concrete", 0.03, "Lot")
    yard(cx, 88, 150)
    # south east: shops, and the dispatch depot looking on to Third Street
    cx, cz, w, d = block(R, 1, 1)
    kerbside(cx, cz, w, d); row(cx, 1)
    R.place("DispatchHQ", cx - 12, 186, 180, top)
    lay(cx, 198, 172, 40, "tarmac", "Asphalt", 0.03, "Lot")
    for k in range(6):
        g.box(cx - 78 + k * 11, top + 0.03, 204, 0.45, 0.05, 20, "marking", collide=False, name="Marking")
    for k, c in ((0, "ParkedVan"), (1, "ParkedVan"), (3, "ParkedCream")):
        R.place(c, cx - 72.5 + k * 11, 204, 0, top + 0.03)
    yard(cx, 88, 128, 0.35)
    # strings of lights over Main Street
    for x in (-196, -148, -52, 52, 100, 148, 196):
        z0 = MAIN + 3
        pts = [(x, 25 - 5 * (1 - (2 * k / 14 - 1) ** 2), -z0 + 2 * z0 * k / 14) for k in range(15)]
        for p, q in zip(pts[::2], pts[2::2]):
            g.tube(p, q, 0.1, "edge", collide=False, shadow=False, name="Winter")
        for k, p in enumerate(pts):
            g.box(p[0], p[1] - 0.6, p[2], 0.4, 0.55, 0.4, ("warm", "FFD28A")[k % 2], "Neon", glow=True, collide=False, shadow=False, name="WinterGlow")
        for s in (-1, 1):
            g.cyl(x, SLAB, s * z0, 0.4, 25, "edge", "Metal", collide=False, name="Winter")


def tree_lights(R, x, y, z):
    """Lights spiralling up the big spruce, and its star."""
    for k in range(64):
        t = k / 64
        an, r = k * 0.62, 11.6 * (1 - t) + 0.5
        R.g.ball(x + math.sin(an) * r, y + 8 + t * 33, z + math.cos(an) * r, 0.7, ("warm", "enamel", "warm", "mustard", "warm", "5DA7C9")[k % 6], "Neon", glow=True, collide=False, shadow=False, name="WinterGlow")
    for r in (0, 45, 90, 135):
        R.g.box(x, y + 41.5, z, 0.6, 4.2, 0.6, "FFE08A", "Neon", rz=r, glow=True, collide=False, shadow=False, name="WinterGlow")


# ================================================================== round the centre
def approaches(R):
    """Bigger places along the main roads, just outside the middle."""
    lot = R.lot
    lot("Grocery", "Fresh Basket", "Shop", -355, -124, 180, "FRESH BASKET", apron=(150, 64), bays=12)
    lot("FuelStation", "Rush Fuel", "Shop", 352, -80, 180, "RUSH FUEL", apron=(136, 92)); R.place("FuelSign", 296, -40, 90, -0.3); R.solid.append((296, -40, 9))
    lot("Diner", "Main Street Diner", "Restaurant", 336, 92, 0, "MAIN ST DINER", apron=(104, 46), bays=8)
    lot("PizzaHouse", "Slice Street Pizza", "Restaurant", 424, 94, 0, "SLICE STREET", apron=(58, 46), bays=4)
    lot("Clinic", "Pinebrook Clinic", "Office", -330, 96, 0, "CLINIC", apron=(100, 46), bays=8)
    lot("CoffeeHouse", "Bean & Bloom", "Restaurant", -424, 92, 0, "BEAN & BLOOM", apron=(56, 42), bays=4)
    # Highway north: school and church face each other
    lot("School", "Pinebrook School", "Office", 118, -362, 90, "PINEBROOK SCHOOL", apron=(150, 56), bays=12)
    lot("Church", "Pinebrook Church", "Office", -128, -366, -90, apron=(64, 52), bays=0, material=("gravel", "Pebble"))
    R.place("ChurchSign", -44, -318, -90); R.solid.append((-44, -318, 9))
    # Highway south
    lot("Hardware", "Fix It Hardware", "Shop", 92, 368, -90 + 180, "HARDWARE", apron=(80, 46), bays=6)
    lot("CoffeeHouse", "Sweet Crumb Cakes", "Shop", -92, 352, -90, "SWEET CRUMB", apron=(66, 48), bays=5, paint=dict(wall="wine", roof="shingle", accent="trim"))
    # small works on the edge of town
    for x, z, ry, look, name, sign in ((790, 408, 180 - 13, "ShedTan", "Quarry Works", "QUARRY WORKS"), (930, 560, 10, "ShedGrey", "Pinebrook Lumber", "LUMBER")):
        lot(look, name, "Warehouse", x, z, ry, sign, apron=(96, 34), material=("slabgrey", "Concrete"))
    R.lakes.append((-430, 470, 62)); R.lakes.append((-395, 505, 44)); R.lakes.append((-470, 440, 40))
    R.place("WaterTower", 560, -480, 25, r=22)
    for x, z in ((-330, 470), (-430, 565), (-520, 480)):
        R.place("Bench", x, z, heading(x + 430, z - 470))
        R.place("PicnicTable", x + 9, z + 12, 30)


def neighbourhoods(R):
    # the home of the opening scene: Intro.luau knows where it stands
    R.house("HouseFarm", 178, 303, 0, "18 Third Street", paint=None)
    n = 0
    for road, gap, start in (("Maple Ridge", 186, 64), ("Church Hill", 186, 74), ("Willow Creek", 186, 64), ("Clover Lane", 180, 64), ("Quarry Road", 200, 70), ("Southgate", 200, 80),
                             ("Birch Lane", 190, 70), ("Aspen Lane", 190, 70), ("Ridge Link", 220, 90), ("Chapel Road", 220, 90), ("Creek Road", 220, 90), ("Summit Road", 220, 90)):
        n += R.homes_along(R.named(road), road, gap, start)
    print("houses in town", n + 1)


def greenery(R):
    """Trees between the houses and on the verges of the main roads."""
    fx, n = R.fx, 0
    kinds = ("TreeOak", "TreeMaple", "TreeMaple", "TreeBirch", "TreePine", "TreeSpruce")
    for road in ("Highway 27", "Main Street"):
        ids = R.named(road)
        for a, b in zip(ids, ids[1:]):
            for side in (-1, 1):
                x, z, _ = R.beside(a, b, fx.uniform(0.2, 0.8), side, MAIN + fx.uniform(13, 22))
                n += R.tree(fx.choice(kinds), x, z)
    for _ in range(80):
        an, d = fx.uniform(0, math.tau), fx.uniform(330, 1000)
        n += R.grove(math.cos(an) * d, math.sin(an) * d, fx.uniform(35, 75), (("TreePine", "TreePine", "TreeSpruce"), kinds)[fx.random() < 0.5], 17)
    print("trees in town", n)


def signs(R):
    for x, z, ry, text in ((8, -860, 180, "RING ROAD"), (-26, 880, 0, "RING ROAD"), (-860, -20, 90, "RING ROAD"), (870, 14, 270, "RING ROAD")):
        a, b, t, side = R.nearest(x, z)
        px, pz, r = R.beside(a, b, t, 1, 0)
        face = r + 90 if abs(((r + 90 - ry + 180) % 360) - 180) < 90 else r - 90
        R.place("Gantry", px, pz, face, -0.4, sign=text)
    for x in (-240, 240):
        R.place("SignSpeed30", x - 26, 262 if x < 0 else 520, 180)
    for x, z, ry in ((-40, -505, 0), (40, 505, 180)):
        R.place("SignSpeed30", x, z, ry)
    for x, z, ry, text in ((272, -300, 300, "THE SPICE OF LIFE? SPEED."), (-300, 300, 120, "DRIVE FAST. TIP FASTER.")):
        if R.clear(x, z, 14):
            R.place("Billboard", x, z, ry, sign=text)
    for road, side in (("Highway 27", 1), ("Main Street", -1)):
        ids = R.named(road)
        far = [i for i in range(len(ids)) if math.hypot(*R.at(ids[i])) > 470]
        first, last = [i for i in far if i < len(ids) / 2], [i for i in far if i > len(ids) / 2]
        for part in (first, last):
            R.poles([ids[i] for i in part], side, 11, 124)
    for road in ("Quarry Road", "Church Hill", "Willow Creek", "Maple Ridge"):
        R.poles(R.named(road), 1, 9, 112)
    ids = R.named("ring")                                 # rails on the outside of the ring's bends
    n = len(ids)
    for i in range(n - 1):
        x, z = R.at(ids[i])
        if min(abs(x), abs(z)) > 520:
            R.rails(ids[i:i + 2], 1 if _outer(R, ids[i], ids[i + 1]) else -1, 8)


def _outer(R, a, b):
    x, z, _ = R.beside(a, b, 0.5, 1, 40)
    return math.hypot(x, z) > math.hypot(*R.at(a))


def build(lib, vehicles):
    g, far = Asset("Ground", "City"), Asset("Backdrop", "City")
    R = Region(g, far, lib)
    outskirts.lay_roads(R); lay_roads(R)
    bad = R.crossings()
    assert not bad, bad[:3]
    R.signals = {R.I(*p) for p in SIGNALS}
    draw_roads(R); draw_bridges(R)
    for x, z in SIGNALS:                                  # traffic lights on mast arms, one facing each way in
        hx, hz = (MAIN if x == 0 else STREET), (MAIN if z == 0 else STREET)
        for dx, dz, ry in ((0, 1, 0), (1, 0, 90), (0, -1, 180), (-1, 0, 270)):
            mine, other = (hx, hz) if dz else (hz, hx)
            px, pz = x + dx * (other + 4) + dz * (mine + 4), z + dz * (other + 4) - dx * (mine + 4)
            R.place("Signal", px, pz, ry, SLAB if max(abs(px), abs(pz)) < 218 else -0.4)
    centre(R); approaches(R)
    speedway.draw(R); outskirts.docks(R)
    neighbourhoods(R); outskirts.countryside(R)
    signs(R); greenery(R); outskirts.woods(R)
    outskirts.draw_edges(R)
    spawns = [dict(kind="player", x=184, z=202), dict(kind="hq", x=123, z=229)]
    world = dict(edges=[(*R.at(a), *R.at(b), half) for a, b, half in R.edges], track=R.track, pads=R.pads, beds=R.beds, lawns=R.lawns, lakes=R.lakes, fields=R.fields,
                 solid=R.solid, trees=R.trees)
    return dict(backdrop=far, ground=g, placements=R.placements, locations=R.locations, spawns=spawns, nodes=R.nodes, edges=R.edges, signals=sorted(R.signals),
                loops=traffic(R), map=outskirts.map_data(R), world=world)


def router(R):
    """Returns loop(places...): a circular route for the ambient traffic, joined up along the shortest roads."""
    links = {}
    for a, b, _ in R.edges:
        d = dist(R.at(a), R.at(b))
        links.setdefault(a, []).append((b, d)); links.setdefault(b, []).append((a, d))

    def path(a, b):
        cost, came, todo = {a: 0}, {}, {a}
        while todo:
            n = min(todo, key=cost.get); todo.discard(n)
            if n == b:
                break
            for m, d in links[n]:
                if cost[n] + d < cost.get(m, 1e9) - 1e-6:
                    cost[m], came[m] = cost[n] + d, n; todo.add(m)
        out = [b]
        while out[-1] != a:
            out.append(came[out[-1]])
        return out[::-1]

    def loop(*places):
        ids = [R.I(*p) for p in places]
        out = []
        for a, b in zip(ids, ids[1:] + ids[:1]):
            out += path(a, b)[:-1]
        return out
    return loop


def traffic(R):
    loop = router(R)
    ring = [R.I(*p) for p in R.motorway]
    return [ring, ring[::-1],
            loop((-240, -240), (240, -240), (240, 240), (-240, 240)),
            loop((0, 0), (0, -480), (-660, -480), (-430, -270), (-480, 0)), loop((0, 0), (480, 0), (430, -250), (690, -480), (400, -690), (0, -480)),
            loop((0, 0), (-480, 0), (-430, 250), (-690, 490), (-410, 700), (0, 480)), loop((0, 240), (0, 480), (240, 480), (420, 490), (640, 450), (430, 250), (240, 240)),
            loop((0, 0), (0, 1060), (480, 1060), (400, 640), (420, 490), (240, 480), (240, 0)), loop((0, 0), (0, -1060), (-480, -1060), (-430, -710), (-240, -610), (-240, -240), (-240, 0)),
            loop((1060, 0), (0, 0), (-1060, 0), (-1060, -480), (-660, -480), (-430, -270), (-240, -240), (240, -240), (430, -250), (690, -480), (1060, -480)),
            loop((1060, -480), (1500, -480), (1500, 0), (1060, 0)), loop((1500, -900), (1900, -900), (1900, -480), (1900, 0), (1900, 480), (1500, 480), (1500, 0), (1500, -480)),
            loop((-1060, 0), (-1500, 0), (-1500, -480), (-1060, -480)), loop((0, 1060), (0, 1400), (480, 1400), (480, 1060))]
