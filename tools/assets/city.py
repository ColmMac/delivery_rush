"""Deterministic town layout: roads, blocks, buildings, delivery locations and the GPS road graph."""
import random
from dsl import Asset, PALETTE

LINES = [-720, -480, -240, 0, 240, 480, 720]
RING, AVENUE, STREET = 26, 26, 20          # road half widths
WALK = 8                                    # pavement width
SLAB = 0.6                                  # pavement height
STREETS_X = ["Harbour Way", "Willow Road", "Station Road", "Grand Avenue", "Mill Lane", "Foundry Street", "Eastgate"]
STREETS_Z = ["North Parade", "Orchard Street", "Market Street", "High Street", "Clover Street", "Quarry Road", "Southshore Drive"]
# one letter per block, west -> east, north row first
PLAN = ["RrPPrR",
        "RHhOHr",
        "rHOOhR",
        "RhDGHr",
        "PrHRWw",
        "rRhWWW"]
# junctions with traffic lights, as (column, row) on LINES
SIGNALS = [(2, 2), (3, 2), (4, 2), (2, 3), (3, 3), (4, 3), (3, 4), (2, 4), (4, 4), (3, 5)]
REMOVED = [("v", 3, 0), ("v", 5, 5), ("h", 1, 4)]   # road segments swallowed by merged blocks


def half(i):
    return RING if i in (0, 6) else AVENUE if i == 3 else STREET


def build(lib, vehicles):
    rnd = random.Random(20260)
    g = Asset("Ground", "City")
    placements, locations, spawns = [], [], []
    removed = {(k, a, b) for k, a, b in REMOVED}

    def put(name, x, z, ry=0, y=SLAB, sign=None, **extra):
        placements.append(dict(asset=name, x=round(x, 2), y=y, z=round(z, 2), ry=ry, sign=sign, **extra))

    def local(cx, cz, ry, dx, dz):
        s = {0: 1, 180: -1}[ry]
        return cx + dx * s, cz + dz * s

    # ---------------------------------------------------------------- island
    g.box(0, -12, 0, 1720, 11.6, 1720, "grass", "Grass", name="Grass")
    g.box(0, -13, 0, 1840, 11.8, 1840, "sand", "Sand", name="Beach")
    for sx in (-1, 1):
        for sz in (-1, 1):
            g.box(sx * 1000, -7, sz * 1000, 2000, 4, 2000, "water", "SmoothPlastic", collide=False, name="Sea")
    for sx, sz, w, d in ((0, -1, 1680, 4), (0, 1, 1680, 4), (-1, 0, 4, 1680), (1, 0, 4, 1680)):
        g.box(sx * 840, -4, sz * 840, w, 90, d, "white", transp=1, name="Boundary")
    # low hills on neighbouring islets close the horizon
    for x, z, s in ((-1500, -1300, 520), (-300, -1650, 620), (1100, -1500, 560), (1650, 100, 600), (1400, 1350, 480), (-1650, 300, 560), (-900, 1600, 500)):
        g.ball(x, -s * 0.32, z, s, "leaf", "Grass", collide=False, foliage=True)
        g.ball(x + s * 0.42, -s * 0.24, z + s * 0.1, s * 0.62, "leafdark", "Grass", collide=False, foliage=True)

    # ----------------------------------------------------------------- roads
    TOP = 0.0
    for i, p in enumerate(LINES):
        for j in range(6):
            a, b = LINES[j] + half(j), LINES[j + 1] - half(j + 1)
            mid, ln, hw = (a + b) / 2, b - a, half(i)
            for kind in ("v", "h"):
                if (kind, i, j) in removed:
                    continue
                def road(off, along, w, l, h0, h, col, mat="SmoothPlastic", **kw):
                    if kind == "v":
                        g.box(p + off, h0, mid + along, w, h, l, col, mat, **kw)
                    else:
                        g.box(mid + along, h0, p + off, l, h, w, col, mat, **kw)
                road(0, 0, hw * 2, ln, TOP - 0.5, 0.5, "asphalt", "Asphalt", name="Road")
                n = int(ln // 30)
                clear = ln - 34                          # keep the centre line out of the crossings
                for k in range(n):
                    road(0, -clear / 2 + (k + 0.5) * clear / n, 0.7, 11, TOP, 0.05, "white", collide=False, name="Marking")
                for s in (-1, 1):
                    road(s * (hw - 1.4), 0, 0.5, ln, TOP, 0.05, "yellow" if i == 3 else "white", collide=False, name="Marking")
                    if hw == RING:
                        for k in range(n // 2):
                            road(s * 12.5, -ln / 2 + (k + 0.5) * ln / (n // 2), 0.5, 9, TOP, 0.05, "white", collide=False, name="Marking")
                # zebra crossings in the middle of town
                if 1 <= i <= 5 and hw != RING:
                    for e, end in ((-1, j), (1, j + 1)):
                        # stop line across the left-hand lane of whoever is arriving
                        lane = hw / 2 * (e if kind == "v" else -e)
                        road(lane, e * (ln / 2 - (2 if end in (0, 6) else 11)), hw - 2.4, 1.1, TOP, 0.05, "white", collide=False, name="Marking")
                        if end in (0, 6):
                            continue
                        m = 9 if hw == AVENUE else 7
                        for k in range(m):
                            road((k - (m - 1) / 2) * (hw * 2 - 4) / m, e * (ln / 2 - 5), 2.7, 7, TOP, 0.06, "white", collide=False, name="Marking")
        for j, q in enumerate(LINES):
            g.box(p, TOP - 0.5, q, half(i) * 2, 0.5, half(j) * 2, "asphalt", "Asphalt", name="Road")
    # continuous outer kerb + pavement around the ring road
    o = 720 + RING
    for sx, sz in ((0, -1), (0, 1), (-1, 0), (1, 0)):
        L = 2 * o + 12
        w, d = (L, 6) if sz else (6, 2 * o)
        g.box(sx * (o + 3), -0.4, sz * (o + 3), w, SLAB + 0.4, d, "pavement", "Concrete", name="Pavement")

    # ---------------------------------------------------------------- blocks
    done = set()
    house_kinds = ["HouseCottageCream", "HouseTownBrick", "HouseModernWhite", "HouseCottageBlue", "HouseTownMint", "HouseModernGrey"]
    food = [("RestaurantDiner", "GOLDEN FORK", "Golden Fork Diner"), ("RestaurantPizza", "SLICE STREET", "Slice Street Pizza"),
            ("RestaurantNoodle", "NOODLE NOOK", "Noodle Nook"), ("RestaurantCafe", "BEAN & BLOOM", "Bean & Bloom Cafe"),
            ("RestaurantDiner", "BURGER BARN", "Burger Barn"), ("RestaurantPizza", "CASA FORNO", "Casa Forno"),
            ("RestaurantNoodle", "SPICE ROUTE", "Spice Route"), ("RestaurantCafe", "DAILY GRIND", "The Daily Grind"),
            ("RestaurantDiner", "TACO TIDE", "Taco Tide"), ("RestaurantNoodle", "SUSHI SPOT", "Sushi Spot"),
            ("RestaurantPizza", "DOUGH & CO", "Dough & Co"), ("RestaurantDiner", "WAFFLE WAGON", "Waffle Wagon"),
            ("RestaurantCafe", "TEA GARDEN", "The Tea Garden"), ("RestaurantNoodle", "CURRY CORNER", "Curry Corner"),
            ("RestaurantPizza", "KEBAB KING", "Kebab King"), ("RestaurantDiner", "CHIP SHOP", "The Chip Shop"),
            ("RestaurantCafe", "ROAST ROOM", "Roast Room"), ("RestaurantNoodle", "DUMPLING BAR", "Dumpling Bar")]
    shops = [("ShopConvenience", "CORNER MART", "Corner Mart"), ("ShopFlorist", "PETAL & STEM", "Petal & Stem"),
             ("ShopElectronics", "VOLT & CO", "Volt & Co"), ("ShopBakery", "LITTLE LOAF", "Little Loaf Bakery"),
             ("ShopConvenience", "PAGE TURNER", "Page Turner Books"), ("ShopFlorist", "PAWS & CO", "Paws & Co Pets"),
             ("ShopElectronics", "PIXEL PLAY", "Pixel Play Games"), ("ShopBakery", "SWEET CRUMB", "Sweet Crumb Cakes"),
             ("ShopConvenience", "FRESH BASKET", "Fresh Basket"), ("ShopElectronics", "TICK TOCK", "Tick Tock Watches"),
             ("ShopBakery", "TOY BOX", "The Toy Box"), ("ShopConvenience", "SPORTS HUB", "Sports Hub"),
             ("ShopFlorist", "GLOW BEAUTY", "Glow Beauty"), ("ShopElectronics", "VINYL VAULT", "Vinyl Vault"),
             ("ShopBakery", "HOME & HUE", "Home & Hue"), ("ShopConvenience", "PHARMACY", "High Street Pharmacy", "Medical"),
             ("ShopFlorist", "THREADS", "Threads Clothing"), ("ShopElectronics", "FIX IT", "Fix It Tools")]
    offs = [("OfficeTower", "SKYLINE TOWER", "Skyline Tower"), ("OfficeCobalt", "COBALT WORKS", "Cobalt Works"),
            ("OfficeBlock", "MERIDIAN HOUSE", "Meridian House"), ("OfficeCobalt", "QUAYSIDE ONE", "Quayside One"),
            ("OfficeTower", "ZENITH PLAZA", "Zenith Plaza"), ("OfficeBlock", "TOWN HALL", "Town Hall")]
    whs = [("WarehouseBlue", "NORTHGATE", "Northgate Logistics"), ("WarehouseGrey", "UNIT 7", "Unit 7 Distribution"),
           ("WarehouseSand", "HARBOURSIDE", "Harbourside Storage"), ("WarehouseBlue", "COLDCHAIN", "ColdChain Depot"),
           ("WarehouseGrey", "BIG CRATE", "Big Crate Supplies"), ("WarehouseSand", "TIMBERLINE", "Timberline Yard"),
           ("WarehouseBlue", "SWIFTSTORE", "SwiftStore")]
    civic = [("Hospital", "ST BLOOM HOSPITAL", "St Bloom Hospital", "Medical"), ("Cinema", "RITZ", "The Ritz Cinema", "Civic"),
             ("PetrolStation", "RUSH FUEL", "Rush Fuel", "Civic"), ("School", "SUNNYSIDE", "Sunnyside School", "Civic"),
             ("FireStation", "FIRE STATION", "Fire Station", "Civic"), ("Library", "TOWN LIBRARY", "Town Library", "Civic")]
    boards = iter(["DRIVE FAST. TIP FASTER.", "LOST CAT: ANSWERS TO GARY", "NOODLE NOOK: STILL HOT", "RAIDERS? NOT TODAY.", "RITZ: THE LAST PARCEL", "RUSH ARENA OPENS SOON",
                   "THIS WAY UP", "RUSH FUEL: SNACKS INSIDE"])
    specials = ["TODAY: 2 FOR 1", "FRESH AT 9", "COURIERS EAT FREE*", "*NOT REALLY", "OPEN LATE", "ASK ABOUT GARY"]
    trees = ["TreeOak", "TreeBirch", "TreeOak", "TreeBlossom", "TreePine"]
    it = {k: iter(v) for k, v in dict(food=food, shops=shops, offs=offs, whs=whs, civic=civic).items()}
    counters = {}
    alternating = [0]

    def location(name, kind, x, side, line):
        """A kerbside stop on horizontal road `line`; side=+1 when the building is south of the road."""
        locations.append(dict(id="L%02d" % (len(locations) + 1), name=name, kind=kind, x=round(x, 1),
                              z=LINES[line] + side * (half(line) - 9), axis="h", line=line, side=side))

    def next_commercial():
        alternating[0] += 1
        order = ("food", "shops") if alternating[0] % 2 else ("shops", "food")
        for k in order:
            v = next(it[k], None)
            if v:
                return v, ("Restaurant" if k == "food" else "Shop")
        return None, None

    for r in range(6):
        c = 0
        while c < 6:
            if (r, c) in done:
                c += 1
                continue
            letter, c2, r2 = PLAN[r][c], c, r
            if ("v", c + 1, r) in removed:
                c2 = c + 1
            if ("h", r + 1, c) in removed:
                r2 = r + 1
            for rr in range(r, r2 + 1):
                for cc in range(c, c2 + 1):
                    done.add((rr, cc))
            x0, x1 = LINES[c] + half(c), LINES[c2 + 1] - half(c2 + 1)
            z0, z1 = LINES[r] + half(r), LINES[r2 + 1] - half(r2 + 1)
            cx, cz, W, D = (x0 + x1) / 2, (z0 + z1) / 2, x1 - x0, z1 - z0
            kind = letter.upper()
            inner = {"R": ("grass", "Grass"), "P": ("grass", "Grass"), "H": ("paving", "Pavement"), "O": ("lightgrey", "Pavement"),
                     "W": ("midgrey", "Concrete"), "D": ("lightgrey", "Pavement"), "G": ("midgrey", "Asphalt")}[kind]
            # four pavement strips, a kerb lip and the block surface
            for s in (-1, 1):
                g.box(cx, -0.4, cz + s * (D / 2 - WALK / 2), W, SLAB + 0.4, WALK, "pavement", "Concrete", name="Pavement")
                g.box(cx + s * (W / 2 - WALK / 2), -0.4, cz, WALK, SLAB + 0.4, D - WALK * 2, "pavement", "Concrete", name="Pavement")
                g.box(cx, -0.4, cz + s * (D / 2 - 0.35), W + 0.1, SLAB + 0.45, 0.8, "kerb", "Concrete", name="Kerb")
                g.box(cx + s * (W / 2 - 0.35), -0.4, cz, 0.8, SLAB + 0.45, D + 0.1, "kerb", "Concrete", name="Kerb")
            g.box(cx, -0.4, cz, W - WALK * 2, SLAB + 0.4, D - WALK * 2, inner[0], inner[1], name="Block")
            iz0, iz1 = z0 + WALK, z1 - WALK           # usable depth
            ix0, ix1 = x0 + WALK, x1 - WALK
            iw = ix1 - ix0

            # street furniture on every pavement
            for s, line in ((-1, r), (1, r2 + 1)):
                zz = cz + s * (D / 2 - 1.8)
                nl = max(2, round(W / 100))
                for k in range(nl):
                    lx = x0 + (k + 0.5) * W / nl
                    put("StreetLamp", lx, zz, 0 if s < 0 else 180)
                    if kind in "HOP":
                        put(rnd.choice(["Bench", "Bin", "Bench"]), lx + 13, zz - s * 3.4, 0 if s < 0 else 180)
                if kind in "RHO":
                    for k in range(nl + 1):
                        tx = x0 + 12 + k * (W - 24) / nl
                        put("TreeBirch" if kind != "R" else "TreeBlossom", tx, zz - s * 1.6)
            for s in (-1, 1):
                xx = cx + s * (W / 2 - 1.8)
                for k in (-1, 1):
                    put("StreetLamp", xx, cz + k * D * 0.22, 90 if s < 0 else -90)
                if kind in "RHOPG":
                    put(rnd.choice(["TreeBirch", "TreeOak"]), xx - s * 2, cz)

            rows = ((0, iz0, r, 1), (180, iz1, r2 + 1, -1))    # (facing, frontage z, road line, side)
            if kind == "R":
                n = 3
                for ry, fz, line, side in rows:
                    for k in range(n):
                        px = ix0 + (k + 0.5) * iw / n
                        hk = house_kinds[rnd.randrange(6)]
                        set_back = 14 + rnd.choice([12, 15, 18])
                        bz = fz + side * (set_back + 6)
                        put(hk, px - 6, bz, ry)
                        counters[line] = counters.get(line, 0) + 1
                        location("%d %s" % (counters[line] * 2 + (0 if side > 0 else 1), STREETS_Z[line]), "House", px, side, line)
                        # path + drive
                        g.box(px + 19, SLAB - 0.05, fz + side * 16, 10, 0.12, 32, "lightgrey", "Concrete", name="Drive")
                        g.box(px - 6, SLAB - 0.05, fz + side * 7, 4, 0.12, 14, "paving", "Concrete", name="Path")
                        if rnd.random() < 0.42:
                            put(rnd.choice(["ParkedCoral", "ParkedNavy", "ParkedCream", "ParkedVan"]), px + 19, fz + side * 19, ry + 180 * rnd.randint(0, 1))
                        put("Hedge", px - 20, fz + side * 2, ry); put("Hedge", px + 5, fz + side * 2, ry)
                        put("Bush", px - 22, fz + side * 15); put("Bush", px + 9, fz + side * 13)
                        put(rnd.choice(trees), px + rnd.uniform(-22, 20), cz - side * rnd.uniform(6, 13))
                if D < 300:
                    for k in range(int(iw // 11)):
                        put("Fence", ix0 + 6 + k * 11, cz)
                else:                                              # shared green behind the houses
                    g.box(cx, SLAB - 0.05, cz, iw - 20, 0.12, 9, "paving", "Pavement", name="Path")
                    g.box(cx, SLAB - 0.05, cz, 9, 0.16, 220, "paving", "Pavement", name="Path")
                    g.cyl(cx, SLAB - 0.02, cz, 44, 0.24, "paving", "Pavement", name="Path")
                    put("Fountain", cx, cz); put("Playground", cx + 52, cz)
                    for s in (-1, 1):
                        for k in (-1, 1):
                            put("Gazebo" if s * k > 0 else "TreeOak", cx + s * 50, cz + k * 55)
                            put("TreeBlossom", cx + s * 22, cz + k * 30); put("TreeOak", cx + s * 74, cz + k * 28); put("Bench", cx + s * 8, cz + k * 60, 90 if s < 0 else -90)
            elif kind == "H":
                lot = (r + c) % 3 == 2                          # some blocks trade shops for a car park
                for ry, fz, line, side in rows:
                    if lot and side < 0:
                        g.box(cx, SLAB - 0.05, fz - 38, iw - 10, 0.14, 72, "asphalt", "Asphalt", name="CarPark")
                        for k in range(12):
                            lx = ix0 + 14 + k * (iw - 28) / 11
                            g.box(lx, SLAB + 0.05, fz - 58, 0.5, 0.1, 20, "white", collide=False, name="Marking")
                            if k < 11 and rnd.random() < 0.4:
                                put(rnd.choice(["ParkedCoral", "ParkedNavy", "ParkedCream", "ParkedVan"]), lx + (iw - 28) / 22, fz - 58, rnd.choice([0, 180]))
                        put("SignParking", ix0 + 6, fz - 3, 180); put("ParkingBarrier", cx + 40, fz - 4, 180)
                        for k in range(4):
                            put("Bollard", cx - 60 + k * 14, fz - 2)
                        continue
                    row = []
                    for k in range(3):
                        row.append(next_commercial())
                    if not any(v for v, _ in row):               # out of shops: two landmarks share the frontage
                        g.box(cx, SLAB - 0.05, fz + side * 40, iw - 6, 0.12, 78, "lightgrey", "Pavement", name="Plaza")
                        for dx in (-46, 46):
                            v = next(it["civic"])
                            put(v[0], cx + dx, fz + side * 40, ry, sign=v[1])
                            location(v[2], v[3], cx + dx, side, line)
                        put("Hydrant", cx, fz + side * 2, ry); put("PhoneBox", cx + 5, fz + side * 3, ry)
                        continue
                    for k in range(3):
                        v, what = row[k]
                        px = ix0 + (k + 0.5) * iw / 3
                        if not v:
                            put(rnd.choice(trees), px, fz + side * 22); put("Bench", px + 8, fz + side * 16, ry)
                            put("Fountain" if k == 1 else rnd.choice(trees), px, fz + side * 44)
                            continue
                        put(v[0], px, fz + side * 30, ry, sign=v[1])
                        location(v[2], v[3] if len(v) > 3 else what, px, side, line)
                        if rnd.random() < 0.5:
                            put("SandwichBoard", px - 8, fz + side * 5, ry, sign=rnd.choice(specials))
                        put("Dumpster", px + rnd.choice([-12, 12]), fz + side * 54, ry + 180)
                        if what == "Restaurant":
                            put("CafeTable", px - 14, fz + side * 4.5); put("CafeTable", px + 14, fz + side * 4.5)
                        else:
                            put(rnd.choice(["PostBox", "Bin"]), px + 14, fz + side * 2.6, ry)
                # the yard behind the shops: a market square or a shared car park, reached by a lane between the units
                if not lot:
                    if (r + c) % 2 == 0 or r == 4:
                        g.box(cx, SLAB - 0.05, cz, 120, 0.14, 44, "cream", "Pavement", name="Plaza")
                        g.cyl(cx, SLAB - 0.02, cz, 24, 0.2, "coral", "Pavement", name="Plaza")
                        for dx in (-46, -31, 31, 46):
                            put("MarketStall", cx + dx, cz + 13, 0); put("MarketStall", cx + dx, cz - 13, 180)
                        put("FoodTruck", cx, cz + 1, 90)
                        for dx in (-13, 13):
                            put("PicnicTable", cx + dx, cz - 14, 0)
                        for s in (-1, 1):
                            put("TreeBlossom", cx + s * 66, cz + 12); put("TreeOak", cx + s * 66, cz - 12); put("StreetLamp", cx + s * 57, cz, 90 * s)
                    else:
                        g.box(cx, SLAB - 0.05, cz, 128, 0.14, 54, "asphalt", "Asphalt", name="CarPark")
                        for s in (-1, 1):
                            for k in range(7):
                                lx = cx - 57 + k * 12
                                g.box(lx, SLAB + 0.05, cz + s * 17, 0.5, 0.1, 18, "white", collide=False, name="Marking")
                                if k < 6 and rnd.random() < 0.45:
                                    put(rnd.choice(["ParkedCoral", "ParkedNavy", "ParkedCream", "ParkedVan"]), lx + 6, cz + s * 17, rnd.choice([0, 180]))
                            put("StreetLamp", cx + s * 70, cz, 90 * s)
                            put("TreeBirch", cx + s * 74, cz + 14); put("TreeBirch", cx + s * 74, cz - 14)
                        put("SignParking", cx + 40, cz - 20)
                    g.box(cx + 30.6, SLAB - 0.05, cz, 11, 0.15, D + 0.4, "asphalt", "Asphalt", name="Lane")
            elif kind == "O":
                for ry, fz, line, side in rows:
                    v = next(it["offs"], None)
                    if not v:                                   # civic lawn
                        g.box(cx, SLAB - 0.05, fz + side * 42, iw - 16, 0.16, 70, "grass", "Grass", name="Lawn")
                        put("Fountain", cx - 38, fz + side * 40)
                    else:
                        put(v[0], cx - 38, fz + side * 38, ry, sign=v[1])
                        location(v[2], "Office", cx - 38, side, line)
                    px = cx + 42
                    if side > 0:
                        put("Fountain", px, fz + 34)
                    else:
                        put("BusShelter", px, fz - 5, 180)
                    for dx, dz in ((-22, 12), (22, 12), (-22, 56), (22, 56)):
                        put("TreeBlossom" if side > 0 else "TreeOak", px + dx, fz + side * dz)
                    for dx in (-16, 16):
                        put("Bench", px + dx, fz + side * 34, 90 if dx < 0 else -90)
            elif kind == "W":
                n = max(1, round(iw / 190))
                deep = (z1 - z0) > 300
                for ry, fz, line, side in rows:
                    for k in range(n):
                        px = ix0 + (k + 0.5) * iw / n
                        v = next(it["whs"], None) if (k + (side < 0) + r) % 2 == 0 or deep or n > 1 else None
                        if v:
                            put(v[0], px - 24, fz + side * 48, ry, sign=v[1])
                            location(v[2], "Warehouse", px - 24, side, line)
                            put("ContainerRed", px + 44, fz + side * 52); put("ContainerTeal", px + 56, fz + side * 52)
                            put("ContainerBlue", px + 50, fz + side * 52, 0, SLAB + 9.4)
                            put("Pallet", px + 30, fz + side * 34, rnd.randrange(0, 90)); put("Pallet", px + 34, fz + side * 60, 20)
                            put("ParkedVan", px + 44, fz + side * 22, ry)
                        elif not any(p["asset"] == "TowerCrane" for p in placements):
                            put("ConstructionFrame", px - 14, fz + side * 42, ry); put("TowerCrane", px + 38, fz + side * 56, 200 if ry else 20)
                            for q in range(3):
                                put("Pallet", px + 28 + q * 9, fz + side * 22, q * 25)
                        else:
                            for q, cn in enumerate(("ContainerBlue", "ContainerRed", "ContainerTeal", "ContainerRed", "ContainerBlue")):
                                put(cn, px - 50 + q * 22, fz + side * 40, 0)
                                if q % 2:
                                    put("ContainerTeal", px - 50 + q * 22, fz + side * 40, 0, SLAB + 9.4)
                            for q in range(5):
                                put("Pallet", px - 48 + q * 20, fz + side * 66, rnd.randrange(0, 90))
                        for q in (-70, -64):
                            put("TrafficCone", px + q, fz + side * 8)
            elif kind == "P":
                for s in (-1, 1):
                    g.box(cx, SLAB - 0.05, cz + s * D * 0.22, iw, 0.12, 9, "paving", "Pavement", name="Path")
                    g.box(cx + s * iw * 0.3, SLAB - 0.05, cz, 9, 0.16, D - WALK * 2, "paving", "Pavement", name="Path")
                if W > 300:
                    g.cyl(cx, SLAB - 0.02, cz, 74, 0.14, "sand", "Sand", name="Path")
                    g.cyl(cx, SLAB, cz, 66, 0.2, "water", "SmoothPlastic", collide=False, name="Pond")
                    put("Gazebo", cx - iw * 0.42, cz)
                    put("FerrisWheel", cx + iw * 0.42, cz, 90)
                    for k in (-1, 1):
                        put("PicnicTable", cx - iw * 0.36, cz + k * 14)
                else:
                    put("Fountain", cx, cz); put("Playground", cx, cz + D * 0.34)
                for _ in range(int(W * D / 1500)):
                    for _try in range(20):
                        tx, tz = rnd.uniform(ix0 + 6, ix1 - 6), rnd.uniform(iz0 + 6, iz1 - 6)
                        if all(abs(tz - cz - s * D * 0.22) > 9 and abs(tx - cx - s * iw * 0.3) > 9 for s in (-1, 1)) and \
                                (tx - cx) ** 2 + (tz - cz) ** 2 > 46 ** 2 and abs(abs(tx - cx) - iw * 0.42) > 18 and \
                                not (W <= 300 and abs(tx - cx) < 22 and abs(tz - cz - D * 0.34) < 16):
                            put(rnd.choice(trees + ["Bush"]), tx, tz, rnd.randrange(0, 360, 45))
                            break
                for s in (-1, 1):
                    for k in (-1, 1):
                        put("Bench", cx + k * iw * 0.12, cz + s * D * 0.22 + s * 7, 0 if s > 0 else 180)
            elif kind == "D":
                put("Dealership", cx, iz1 - 44, 180, sign="RUSH MOTORS")
                g.box(cx, SLAB - 0.05, iz1 - 8.5, 90, 0.12, 17, "paving", "Pavement", name="Path")
                spawns.append(dict(kind="dealer", x=cx, z=LINES[r2 + 1] - half(r2 + 1) + 9))
                for k, vid in enumerate(("DeliveryVan", "SportsSedan", "Performance", "Supercar")):
                    px = ix0 + 22 + k * (iw - 44) / 3
                    g.cyl(px, SLAB - 0.05, iz0 + 24, 24, 0.7, "white", name="Plinth"); g.cyl(px, SLAB - 0.05, iz0 + 24, 25, 0.5, "accent", "Neon", glow=True, name="Plinth")
                    placements.append(dict(asset=vid, x=px, y=SLAB + 0.65, z=iz0 + 24, ry=-25, sign=None, display=True))
                for dx in (-24, 24):
                    placements.append(dict(asset="Hatchback" if dx < 0 else "Supercar", x=cx + dx, y=SLAB + 1.8, z=iz1 - 36, ry=200, sign=None, display=True))
                for dx in (-62, 62):
                    put("TreeOak", cx + dx, iz1 - 16); put("Hedge", cx + dx, iz1 - 3)
            elif kind == "G":
                put("DispatchHQ", cx, iz1 - 48, 180, sign="DELIVERY RUSH HQ")
                g.box(cx, SLAB - 0.05, iz1 - 13, iw - 10, 0.13, 25, "asphalt", "Asphalt", name="CarPark")
                g.cyl(cx + 58, SLAB, iz1 - 12, 14, 0.12, "accent", name="SpawnPad", collide=False)
                spawns.append(dict(kind="player", x=cx + 58, z=iz1 - 12))
                spawns.append(dict(kind="hq", x=cx, z=LINES[r2 + 1] - half(r2 + 1) + 9))
                for k in range(8):
                    lx = ix0 + 14 + k * (iw - 28) / 7
                    g.box(lx, SLAB + 0.05, iz0 + 20, 0.5, 0.1, 20, "white", collide=False, name="Marking")
                    if k < 7:
                        put("ParkedVan" if k % 3 else "ParkedCoral", lx + (iw - 28) / 14, iz0 + 20, 0)
                put("Billboard", cx - 60, iz1 - 40, 180, sign=next(boards))
            c += 1

    # greenery + billboards on the outer verge
    for s in (-1, 1):
        for k in range(30):
            t = -790 + k * 54.5 + rnd.uniform(-9, 9)
            if t > 740:
                continue                                 # the lighthouse stands on this corner
            put(rnd.choice(["TreePine", "TreePine", "TreeOak", "TreeBirch"]), t, s * rnd.uniform(768, 812), 0, -0.4)
            put(rnd.choice(["TreePine", "TreePine", "TreeOak", "TreeBirch"]), s * rnd.uniform(768, 812), t, 0, -0.4)
        for t in (-360, 360):
            put("Billboard", t, s * 764, 0 if s > 0 else 180, -0.4, sign=next(boards))
    put("Lighthouse", 798, 798, 0, -0.4)
    for x, z, ry in ((-960, -420, 30), (-1010, 260, 110), (980, -300, 200), (1040, 420, 290), (-300, 1000, 80), (420, -1010, 20)):
        put("Sailboat", x, z, ry, -5.4)
    # traffic lights stand on the near-left corner of each approach; street names share one corner
    for c, r in SIGNALS:
        p, q, a, b = LINES[c], LINES[r], half(c), half(r)
        for ry, x, z, kind, seg in ((0, p + a + 1.6, q - b - 5, "NS", ("v", c, r - 1)), (180, p - a - 1.6, q + b + 5, "NS", ("v", c, r)),
                                    (90, p - a - 5, q - b - 1.6, "EW", ("h", r, c - 1)), (-90, p + a + 5, q + b + 1.6, "EW", ("h", r, c))):
            if seg not in removed:
                put("TrafficLight", x, z, ry, attrs=dict(Axis=kind))
    for c in range(1, 6):
        for r in range(1, 6):
            if ("v", c, r - 1) in removed or ("h", r, c) in removed:
                continue
            put("StreetName", LINES[c] + half(c) + 3.4, LINES[r] - half(r) - 10, 0, sign=STREETS_Z[r].upper(), sign2=STREETS_X[c].upper())
    for i in (1, 2, 4, 5):
        put("SignSpeed30", LINES[i] - half(i) - 3, 700 - 9, 180)
        put("SignStop", LINES[i] + half(i) + 3, -700 + 9, 0)

    # ---------------------------------------------------------- road graph
    nodes = [dict(x=x, z=z) for z in LINES for x in LINES]         # id = row * 7 + col + 1
    edges = []
    for r in range(7):
        for c in range(7):
            if c < 6 and ("h", r, c) not in removed:
                edges.append((r * 7 + c + 1, r * 7 + c + 2))
            if r < 6 and ("v", c, r) not in removed:
                edges.append((r * 7 + c + 1, (r + 1) * 7 + c + 1))
    # houses vastly outnumber businesses: keep a well spread subset as customers
    keep, seen = [], 0
    for l in locations:
        if l["kind"] == "House":
            seen += 1
            if seen % 5 in (0, 2):
                continue
        keep.append(l)
    for l in keep:       # snap onto the edge the stop belongs to
        row = l["line"]
        col = max(i for i in range(7) if LINES[i] <= l["x"])
        assert (row * 7 + col + 1, row * 7 + col + 2) in edges, l
        l["edge"] = [row * 7 + col + 1, row * 7 + col + 2]
    return dict(ground=g, placements=placements, locations=keep, spawns=spawns, nodes=nodes, edges=edges,
                roads=dict(lines=LINES, half=[half(i) for i in range(7)], removed=REMOVED))
