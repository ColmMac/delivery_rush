"""Deterministic map: the town (this file) and everything around it (outskirts.py), with the GPS road graph."""
import math, random
import outskirts
from dsl import Asset
from outskirts import dist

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
        "RhOGHr",
        "PrHOHr",
        "rRhRPP"]
REMOVED = [("v", 3, 0), ("v", 5, 5), ("h", 1, 4)]   # road segments swallowed by merged blocks
GATES = {(0, -1): (-480, 0), (0, 1): (0, 480), (-1, 0): (-480, 0), (1, 0): (0, 480)}    # where roads leave town, per side
SIGNALS = (-240, 0, 240)                            # crossings with traffic lights: these lines, both ways


# repaints so that neighbours never match: (wall, upper wall, roof, door) per kind of house
HOUSE_PAINT = {
    "HouseCottageCream": [("plaster", 0, "terracotta", "teal"), ("butter", 0, "roofred", "navy"), ("blush", 0, "roofbrown", "leafdark"), ("clay", 0, "terracotta", "plaster")],
    "HouseCottageBlue": [("powder", 0, "roofslate", "yellow"), ("sage", 0, "roofteal", "coral"), ("white", 0, "roofslate", "red"), ("C9BFDA", 0, "roofbrown", "white")],
    "HouseTownBrick": [("bricksoft", "plaster", "roofslate", "leafdark"), ("brickpale", "white", "roofbrown", "navy"), ("brickwarm", "butter", "roofteal", "red"), ("A9655A", "stone", "roofslate", "yellow")],
    "HouseTownMint": [("sage", "plaster", "roofred", "red"), ("powder", "white", "roofbrown", "navy"), ("blush", "plaster", "terracotta", "teal"), ("butter", "white", "roofred", "blue")],
    "HouseModernWhite": [("white", "woodlight", 0, "orange"), ("stone", "B5764F", 0, "teal"), ("sage", "wood", 0, "yellow")],
    "HouseModernGrey": [("lightgrey", "wood", 0, "blue"), ("8C98A3", "woodlight", 0, "coral"), ("butter", "8A5A3C", 0, "teal")]}
# accent colours for the shops that share a building type (first one is the original)
SHOP_PAINT = {
    "RestaurantDiner": [dict(accent="red"), dict(accent="F08A2C", wall="butter"), dict(accent="teal"), dict(accent="E8B21F", wall="white"), dict(accent="blue", wall="powder")],
    "RestaurantPizza": [dict(accent="green"), dict(accent="B23A33", wall="brickpale"), dict(accent="navy", wall="brickwarm"), dict(accent="E09A2B", wall="A9655A")],
    "RestaurantNoodle": [dict(accent="orange"), dict(accent="red", wall="7A4A3A", roof="roofteal"), dict(accent="teal", wall="4C5560"), dict(accent="yellow", wall="6B4F3E", roof="roofbrown"), dict(accent="coral", roof="roofred")],
    "RestaurantCafe": [dict(accent="teal"), dict(accent="wooddark", wall="butter"), dict(accent="purple", wall="C9BFDA"), dict(accent="coral", wall="powder")],
    "ShopConvenience": [dict(accent="blue"), dict(accent="wooddark", wall="stone"), dict(accent="green"), dict(accent="F08A2C"), dict(accent="teal")],
    "ShopFlorist": [dict(accent="pink"), dict(accent="sky", wall="butter", roof="roofslate"), dict(accent="purple", wall="blush", roof="roofbrown"), dict(accent="coral", wall="powder", roof="roofred")],
    "ShopElectronics": [dict(accent="purple"), dict(accent="E5487A"), dict(accent="yellow", wall="5B4B43"), dict(accent="coral", wall="2F4858"), dict(accent="orange", wall="6A7078")],
    "ShopBakery": [dict(accent="E8A33A"), dict(accent="E5789A", wall="blush"), dict(accent="red", wall="brickwarm", upper="butter"), dict(accent="teal", upper="sage", roof="roofslate")]}


def half(i):
    return RING if i in (0, 6) else AVENUE if i == 3 else STREET


def build(lib, vehicles):
    rnd = random.Random(20260)                  # decides the layout: keep the order of its calls
    fx = random.Random(77)                      # decoration only
    g = Asset("Ground", "City")
    far = Asset("Backdrop", "City")
    used = {}
    placements, locations, spawns = [], [], []
    removed = {(k, a, b) for k, a, b in REMOVED}

    def put(name, x, z, ry=0, y=SLAB, sign=None, look=None, paint=None):
        placements.append(dict(asset=name, x=round(x, 2), y=y, z=round(z, 2), ry=ry, sign=sign, look=look, paint=paint))

    def nth(name):
        used[name] = used.get(name, 0) + 1
        return used[name] - 1

    def lay(x, z, w, d, col, mat, top=0.07, name="Path", rounded=False):
        """Flat surface on a block; `rounded` gives it semicircular ends along its long side."""
        kw = dict(name=name)
        h = 0.05 + top
        if rounded and w > d:
            g.box(x, SLAB - 0.05, z, w - d, h, d, col, mat, **kw)
            for s in (-1, 1):
                g.cyl(x + s * (w - d) / 2, SLAB - 0.05, z, d, h - 0.01, col, mat, **kw)
        else:
            g.box(x, SLAB - 0.05, z, w, h, d, col, mat, **kw)

    def disc(x, z, dia, col, mat, top=0.07, name="Path"):
        g.cyl(x, SLAB - 0.05, z, dia, 0.05 + top, col, mat, name=name)

    def local(cx, cz, ry, dx, dz):
        s = {0: 1, 180: -1}[ry]
        return cx + dx * s, cz + dz * s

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
                road(0, 0, hw * 2, ln, TOP - 0.5, 0.5, "tarmac", "Asphalt", name="Road")
                n = int(ln // 24)
                for k in range(n):
                    road(0, -ln / 2 + (k + 0.5) * ln / n, 0.7, 10, TOP, 0.05, "marking", collide=False, name="Marking")
                for s in (-1, 1):
                    road(s * (hw - 1.4), 0, 0.5, ln, TOP, 0.05, "yellow" if i == 3 else "marking", collide=False, name="Marking")
                    if hw == RING:
                        for k in range(n // 2):
                            road(s * 12.5, -ln / 2 + (k + 0.5) * ln / (n // 2), 0.5, 7, TOP, 0.05, "marking", collide=False, name="Marking")
                # zebra crossings in the middle of town
                if 1 <= i <= 5 and hw != RING:
                    for e, end in ((-1, j), (1, j + 1)):
                        if end in (0, 6):
                            continue
                        m = 6 if hw == AVENUE else 5
                        for k in range(m):
                            road((k - (m - 1) / 2) * (hw * 2 - 6) / m, e * (ln / 2 - 5), 3.0, 6, TOP, 0.06, "marking", collide=False, name="Marking")
                        road((e if kind == "v" else -e) * hw / 2, e * (ln / 2 - 11.5), hw - 2, 1.0, TOP, 0.055, "marking", collide=False, name="Marking")      # stop line
                # wear and tear: drains in the gutters, manholes, patched and polished tarmac
                for s in (-1, 1):
                    road(s * (hw - 0.65), s * ln * 0.2 + fx.uniform(-9, 9), 0.8, 2.6, TOP, 0.05, "grate", "Metal", collide=False, name="Detail")
                road(fx.choice((-1, 1)) * hw * 0.32, fx.uniform(-0.3, 0.3) * ln, fx.uniform(6, 9), fx.uniform(9, 22), TOP, 0.03, fx.choice(("tarmacpatch", "tarmacworn")), "Asphalt", collide=False, name="Detail")
                at, lane = mid + fx.uniform(-0.35, 0.35) * ln, p + fx.choice((-1, 1)) * hw * 0.5
                g.cyl(lane if kind == "v" else at, TOP, at if kind == "v" else lane, 3, 0.045, "grate", "DiamondPlate", collide=False, name="Detail")
        for j, q in enumerate(LINES):
            g.box(p, TOP - 0.5, q, half(i) * 2, 0.5, half(j) * 2, "tarmac", "Asphalt", name="Road")
    # outer kerb + pavement around the ring road, open where the main roads leave town
    o = 720 + RING
    for (sx, sz), gates in GATES.items():
        ends = [-o - (6 if sz else 0)] + [v for q in gates for v in (q - 34, q + 34)] + [o + (6 if sz else 0)]
        for p, q in zip(ends[::2], ends[1::2]):
            m, L = (p + q) / 2, q - p
            if sz:
                g.box(m, -0.4, sz * (o + 3), L, SLAB + 0.4, 6, "pavement", "Pavement", name="Pavement"); g.box(m, -0.4, sz * (o + 0.35), L, SLAB + 0.45, 0.8, "kerb", "Concrete", name="Kerb")
            else:
                g.box(sx * (o + 3), -0.4, m, 6, SLAB + 0.4, L, "pavement", "Pavement", name="Pavement"); g.box(sx * (o + 0.35), -0.4, m, 0.8, SLAB + 0.45, L, "kerb", "Concrete", name="Kerb")
    # traffic lights on mast arms, one facing each way in
    for x in SIGNALS:
        for z in SIGNALS:
            hx, hz = half(LINES.index(x)), half(LINES.index(z))
            for dx, dz, ry in ((0, 1, 0), (1, 0, 90), (0, -1, 180), (-1, 0, 270)):
                mine, other = (hx, hz) if dz else (hz, hx)
                put("Signal", x + dx * (other + 4) + dz * (mine + 4), z + dz * (other + 4) - dx * (mine + 4), ry)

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
             ("ShopBakery", "HOME & HUE", "Home & Hue"), ("ShopConvenience", "PHARMACY", "High Street Pharmacy"),
             ("ShopFlorist", "THREADS", "Threads Clothing"), ("ShopElectronics", "FIX IT", "Fix It Tools")]
    offs = [("OfficeTower", "SKYLINE TOWER", "Skyline Tower"), ("OfficeCobalt", "COBALT WORKS", "Cobalt Works"),
            ("OfficeBlock", "MERIDIAN HOUSE", "Meridian House"), ("OfficeCobalt", "QUAYSIDE ONE", "Quayside One"),
            ("OfficeTower", "ZENITH PLAZA", "Zenith Plaza"), ("OfficeBlock", "TOWN HALL", "Town Hall"),
            ("OfficeCobalt", "THE EXCHANGE", "The Exchange"), ("OfficeTower", "RUSH TOWER", "Rush Tower"),
            ("OfficeBlock", "CITY LIBRARY", "City Library"), ("OfficeCobalt", "ORBIT HOUSE", "Orbit House")]
    trees = ["TreeOak", "TreeBirch", "TreeOak", "TreeBlossom", "TreePine"]
    it = {k: iter(v) for k, v in dict(food=food, shops=shops, offs=offs).items()}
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
            inner = {"R": ("grass", "Grass"), "P": ("grass", "Grass"), "H": ("flag", "Pavement"), "O": ("stone", "Pavement"),
                     "G": ("7C8086", "Asphalt")}[kind]
            # four pavement strips, a kerb lip and the block surface
            # (corners are rounded: tarmac shows where the square corner used to be)
            g.box(cx, TOP - 0.55, cz, W, 0.55, D, "tarmac", "Asphalt", name="Road")
            for s in (-1, 1):
                g.box(cx, -0.4, cz + s * (D / 2 - WALK / 2), W - WALK * 2, SLAB + 0.4, WALK, "pavement", "Pavement", name="Pavement")
                g.box(cx + s * (W / 2 - WALK / 2), -0.4, cz, WALK, SLAB + 0.4, D - WALK * 2, "pavement", "Pavement", name="Pavement")
                g.box(cx, -0.4, cz + s * (D / 2 - 0.35), W - WALK * 2, SLAB + 0.45, 0.8, "kerb", "Concrete", name="Kerb")
                g.box(cx + s * (W / 2 - 0.35), -0.4, cz, 0.8, SLAB + 0.45, D - WALK * 2, "kerb", "Concrete", name="Kerb")
                for t in (-1, 1):
                    kx, kz = cx + s * (W / 2 - WALK), cz + t * (D / 2 - WALK)
                    g.cyl(kx, -0.4, kz, WALK * 2, SLAB + 0.32, "kerb", "Concrete", name="Kerb")
                    g.cyl(kx, -0.4, kz, WALK * 2 - 1.6, SLAB + 0.355, "pavement", "Concrete", name="Pavement")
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
                        q = nth(hk)
                        col = HOUSE_PAINT[hk][q % len(HOUSE_PAINT[hk])]
                        put(hk, px - 6, bz, ry, look=hk + "B" if (k + (side > 0) + c + r) % 2 else None,
                            paint={n_: v for n_, v in zip(("wall", "upper", "roof", "door"), col) if v})
                        counters[line] = counters.get(line, 0) + 1
                        location("%d %s" % (counters[line] * 2 + (0 if side > 0 else 1), STREETS_Z[line]), "House", px, side, line)
                        # path + drive
                        g.box(px + 19, SLAB - 0.05, fz + side * 16, 10, 0.12, 32, fx.choice(("stone", "flag", "C9B8A8", "B9BBBC")), fx.choice(("Concrete", "Pavement", "Cobblestone")), name="Drive")
                        g.box(px - 6, SLAB - 0.05, fz + side * 7, 4, 0.12, 14, "flag", "Pavement", name="Path")
                        put("Mailbox", px - 9.4, fz + side * 1.6, ry, paint=dict(box=fx.choice(("red", "blue", "leafdark", "yellow", "charcoal"))))
                        disc(px - 6 + side * fx.uniform(-9, 9), cz - side * 20, fx.uniform(16, 24), "lawnlight", "Grass", 0.03, "Lawn")
                        if rnd.random() < 0.42:
                            put(rnd.choice(["ParkedCoral", "ParkedNavy", "ParkedCream", "ParkedVan"]), px + 19, fz + side * 19, ry + 180 * rnd.randint(0, 1))
                        put("Hedge", px - 20, fz + side * 2, ry); put("Hedge", px + 5, fz + side * 2, ry)
                        put("Bush", px - 22, fz + side * 15); put("Bush", px + 9, fz + side * 13)
                        put(rnd.choice(trees), px + rnd.uniform(-22, 20), cz - side * rnd.uniform(6, 13))
                if D < 300:
                    for k in range(int(iw // 11)):
                        put("Fence", ix0 + 6 + k * 11, cz)
                else:                                              # shared green behind the houses
                    g.box(cx, SLAB - 0.05, cz, iw - 20, 0.12, 9, "flag", "Pavement", name="Path")
                    g.box(cx, SLAB - 0.05, cz, 9, 0.16, 220, "flag", "Pavement", name="Path")
                    disc(cx, cz, 48, "stonedark", "Pavement", 0.17); disc(cx, cz, 45, "flag", "Pavement", 0.2)
                    for s in (-1, 1):
                        put("FlowerBed", cx + s * 13, cz + 34, 0); put("FlowerBed", cx + s * 13, cz - 34, 72)
                    put("Fountain", cx, cz)
                    for s in (-1, 1):
                        for k in (-1, 1):
                            put("Gazebo" if s * k > 0 else "TreeOak", cx + s * 50, cz + k * 55)
                            put("TreeBlossom", cx + s * 22, cz + k * 30); put("TreeOak", cx + s * 74, cz + k * 28); put("Bench", cx + s * 8, cz + k * 60, 90 if s < 0 else -90)
            elif kind == "H":
                lot = (r + c) % 3 == 2                          # some blocks trade shops for a car park
                gz, gd = (cz - 9, 24) if lot else (cz, 34)      # garden court between the two rows
                lay(cx, gz, iw - 46, gd + 3, "stonedark", "Pavement", 0.06, rounded=True)
                lay(cx, gz, iw - 49, gd, "lawn", "Grass", 0.09, "Lawn", rounded=True)
                lay(cx, gz, 8, gd + 8, "flag", "Pavement", 0.12)
                for s in (-1, 1):
                    put("FlowerBed", cx + s * 20, gz, fx.randrange(0, 360, 24)); put("Bench", cx + s * 6.2, gz, 90 if s < 0 else -90)
                    put("TreeBirch", cx + s * 46, gz + s * 5); put("TreeBlossom", cx + s * 34, gz - s * 5, 40); put("Bush", cx + s * 58, gz)
                    put("Dumpster", cx + s * iw / 3 + 12, cz - 34, 180)
                    lay(cx + s * iw / 6, iz0 + 4.5, 1.2, 9, "stonedark", "Pavement", 0.03); lay(cx + s * iw / 6, iz1 - 4.5, 1.2, 9, "stonedark", "Pavement", 0.03)
                    lay(cx, cz + s * (D / 2 - WALK - 9.5), iw, 1.2, "stonedark", "Pavement", 0.03)
                for ry, fz, line, side in rows:
                    if lot and side < 0:
                        g.box(cx, SLAB - 0.05, fz - 38, iw - 10, 0.14, 72, "tarmac", "Asphalt", name="CarPark")
                        lay(cx, fz - 38, 40, 5, "kerb", "Concrete", 0.45, "Kerb", rounded=True); lay(cx, fz - 38, 38.6, 3.6, "lawn", "Grass", 0.55, "Lawn", rounded=True)
                        for q in (-13, 0, 13):
                            put("Bush", cx + q, fz - 38, 40 * q, SLAB + 0.5)
                        for k in range(12):
                            lx = ix0 + 14 + k * (iw - 28) / 11
                            g.box(lx, SLAB + 0.05, fz - 58, 0.5, 0.1, 20, "white", collide=False, name="Marking")
                            if k < 11 and rnd.random() < 0.4:
                                put(rnd.choice(["ParkedCoral", "ParkedNavy", "ParkedCream", "ParkedVan"]), lx + (iw - 28) / 22, fz - 58, rnd.choice([0, 180]))
                        put("SignParking", ix0 + 6, fz - 3, 180); put("ParkingBarrier", cx + 40, fz - 4, 180)
                        for k in range(4):
                            put("Bollard", cx - 60 + k * 14, fz - 2)
                        continue
                    for k in range(3):
                        v, what = next_commercial()
                        px = ix0 + (k + 0.5) * iw / 3
                        if not v:
                            put(rnd.choice(trees), px, fz + side * 22); put("Bench", px + 8, fz + side * 16, ry)
                            put("Fountain" if k == 1 else rnd.choice(trees), px, fz + side * 44)
                            if k == 1:
                                disc(px, fz + side * 44, 43, "stonedark", "Pavement", 0.14); disc(px, fz + side * 44, 41, "pavement", "Pavement", 0.17)
                            for q, col in ((-15, "red"), (19, "teal")):
                                put("MarketStall", px + q, fz + side * 13, ry, paint=dict(accent=col if k % 2 else ("blue", "orange")[q > 0]))
                            put("FlowerBed", px + (17, -27, -17)[k], fz + side * 34, 48 * k)
                            continue
                        put(v[0], px, fz + side * 30, ry, sign=v[1], paint=SHOP_PAINT[v[0]][nth(v[0]) % len(SHOP_PAINT[v[0]])])
                        location(v[2], what, px, side, line)
                        if what == "Restaurant":
                            col = dict(accent=fx.choice(("coral", "teal", "yellow", "sky", "leaflight")))
                            put("CafeTable", px - 14, fz + side * 4.5, paint=col); put("CafeTable", px + 14, fz + side * 4.5, paint=col)
                        else:
                            put(rnd.choice(["PostBox", "Bin"]), px + 14, fz + side * 2.6, ry)
                            put("Planter", px - 14, fz + side * 2.4, ry)
            elif kind == "O":
                lay(cx, cz, iw, 7, "stonedark", "Pavement", 0.04); lay(cx, cz, iw, 5, "pavement", "Pavement", 0.06)
                lay(cx + 5, cz, 7, z1 - z0 - 20, "stonedark", "Pavement", 0.045); lay(cx + 5, cz, 5, z1 - z0 - 20, "pavement", "Pavement", 0.065)
                disc(cx + 5, cz, 24, "stonedark", "Pavement", 0.1); disc(cx + 5, cz, 21, "pavement", "Pavement", 0.13); put("FlowerBed", cx + 5, cz)
                for s in (-1, 1):
                    lay(cx + 42, cz + s * 15, 46, 10, "lawn", "Grass", 0.12, "Lawn", rounded=True)
                    put("Planter", cx - 4, cz + s * (D / 2 - WALK - 6), 90); put("Planter", cx - 74, cz + s * (D / 2 - WALK - 6), 90)
                for ry, fz, line, side in rows:
                    v = next(it["offs"], None)
                    if not v:                                   # civic lawn
                        g.box(cx, SLAB - 0.05, fz + side * 42, iw - 16, 0.16, 70, "grass", "Grass", name="Lawn")
                        put("Fountain", cx - 38, fz + side * 40)
                    else:
                        put(v[0], cx - 38, fz + side * 38, ry, sign=v[1], paint=dict(accent=("teal", "blue", "terracotta", "B5764F", "purple", "roofteal")[nth("Office") % 6]))
                        location(v[2], "Office", cx - 38, side, line)
                    px = cx + 42
                    if side > 0:
                        disc(px, fz + 34, 40, "stonedark", "Pavement", 0.09); disc(px, fz + 34, 37, "pavement", "Pavement", 0.12)
                        put("Fountain", px, fz + 34)
                    else:
                        put("BusShelter", px, fz - 5, 180)
                    for dx, dz in ((-22, 12), (22, 12), (-22, 56), (22, 56)):
                        put("TreeBlossom" if side > 0 else "TreeOak", px + dx, fz + side * dz)
                    for dx in (-16, 16):
                        put("Bench", px + dx, fz + side * 34, 90 if dx < 0 else -90)
            elif kind == "P":
                for s in (-1, 1):
                    g.box(cx, SLAB - 0.05, cz + s * D * 0.22, iw, 0.12, 9, "flag", "Pavement", name="Path")
                    g.box(cx + s * iw * 0.3, SLAB - 0.05, cz, 9, 0.16, D - WALK * 2, "flag", "Pavement", name="Path")
                    for t in (-1, 1):                           # round crossings with flowers beside them
                        ox, oz = cx + s * iw * 0.3, cz + t * D * 0.22
                        disc(ox, oz, 22, "stonedark", "Pavement", 0.14); disc(ox, oz, 20, "flag", "Pavement", 0.17)
                        put("FlowerBed", ox, oz, 72 * t)
                        disc(cx + s * iw * 0.4, cz + t * D * 0.36, 26, "lawnlight", "Grass", 0.03, "Lawn")
                if W > 300:
                    for q, (ox, oz, dd) in enumerate(((0, 0, 72), (-30, 7, 48), (31, -6, 52))):              # lobed pond: beach, shallows, deep
                        disc(cx + ox, cz + oz, dd + 7, "wetsand", "Sand", 0.05, "Shore")
                        g.cyl(cx + ox, SLAB, cz + oz, dd, 0.12 + q * 0.01, "shallow", collide=False, name="Pond")
                        g.cyl(cx + ox * 0.95, SLAB, cz + oz, dd - 12, 0.18 + q * 0.01, "sea", collide=False, name="Pond")
                    for q in range(16):
                        an = q * 0.39 + fx.uniform(-0.1, 0.1)
                        rr = fx.uniform(1.5, 4.5)
                        g.ell(cx + math.cos(an) * 57, SLAB + 0.2, cz + math.sin(an) * 34, rr, rr * 0.7, rr * 0.9, fx.choice(("stone", "stonedark", "grey")), "Slate", ry=q * 40, name="Rock", shadow=False)
                    for ox, oz in ((-34, 10), (-30, 5), (-38, 3), (32, -12), (37, -8), (4, 20)):
                        g.cyl(cx + ox, SLAB + 0.1, cz + oz, 3.6, 0.14, "leaf", collide=False, name="Lily")
                        g.ell(cx + ox + 0.6, SLAB + 0.5, cz + oz, 1.1, 0.8, 1.1, "petalpink", name="Lily", shadow=False)
                    g.box(cx, SLAB + 0.35, cz + 34, 5, 0.35, 26, "woodlight", "WoodPlanks", name="Jetty")
                    put("Gazebo", cx - iw * 0.42, cz)
                    put("Fountain", cx + iw * 0.42, cz)
                else:
                    put("Fountain", cx, cz)
                for _ in range(int(W * D / 1500)):
                    for _try in range(20):
                        tx, tz = rnd.uniform(ix0 + 6, ix1 - 6), rnd.uniform(iz0 + 6, iz1 - 6)
                        if all(abs(tz - cz - s * D * 0.22) > 9 and abs(tx - cx - s * iw * 0.3) > 9 for s in (-1, 1)) and \
                                (tx - cx) ** 2 + (tz - cz) ** 2 > 46 ** 2 and abs(abs(tx - cx) - iw * 0.42) > 18:
                            put(rnd.choice(trees + ["Bush"]), tx, tz, rnd.randrange(0, 360, 45))
                            break
                for s in (-1, 1):
                    for k in (-1, 1):
                        put("Bench", cx + k * iw * 0.12, cz + s * D * 0.22 + s * 7, 0 if s > 0 else 180)
            elif kind == "G":
                put("DispatchHQ", cx, iz1 - 48, 180, sign="DELIVERY RUSH HQ")
                g.box(cx, SLAB - 0.05, iz1 - 13, iw - 10, 0.13, 25, "tarmac", "Asphalt", name="CarPark")
                for q in range(6):
                    g.box(cx - 78 + q * 12, SLAB + 0.08, iz1 - 16, 0.5, 0.06, 17, "marking", collide=False, name="Marking")
                for s in (-1, 1):
                    put("Planter", cx + s * 46, iz1 - 27, 90)
                g.cyl(cx + 58, SLAB, iz1 - 12, 14, 0.12, "accent", name="SpawnPad", collide=False)
                spawns.append(dict(kind="player", x=cx + 58, z=iz1 - 12))
                spawns.append(dict(kind="hq", x=cx, z=LINES[r2 + 1] - half(r2 + 1) + 9))
                for k in range(8):
                    lx = ix0 + 14 + k * (iw - 28) / 7
                    g.box(lx, SLAB + 0.05, iz0 + 20, 0.5, 0.1, 20, "white", collide=False, name="Marking")
                    if k < 7:
                        put("ParkedVan" if k % 3 else "ParkedCoral", lx + (iw - 28) / 14, iz0 + 20, 0)
                put("Billboard", cx - 60, iz1 - 40, 180)
            c += 1

    # greenery + billboards on the outer verge
    for sx, sz in GATES:
        for k in range(30):
            t, out = -790 + k * 54.5 + rnd.uniform(-9, 9), rnd.uniform(774, 830)
            if all(abs(t - q) > 48 for q in GATES[sx, sz]):
                put(rnd.choice(["TreePine", "TreePine", "TreeOak", "TreeBirch"]), sx * out if sx else t, sz * out if sz else t, 0, -0.4)
        for t in (-240, 240):
            put("Billboard", sx * 766 if sx else t, sz * 766 if sz else t, {(0, 1): 0, (0, -1): 180, (1, 0): 90, (-1, 0): 270}[sx, sz], -0.4)
    for i in (1, 2, 4, 5):
        put("SignSpeed30", LINES[i] - half(i) - 3, 700 - 9, 180)
        put("SignStop", LINES[i] + half(i) + 3, -700 + 9, 0)

    # ---------------------------------------------------------- road graph
    nodes = [dict(x=x, z=z) for z in LINES for x in LINES]         # id = row * 7 + col + 1
    edges = []
    for r in range(7):
        for c in range(7):
            if c < 6 and ("h", r, c) not in removed:
                edges.append((r * 7 + c + 1, r * 7 + c + 2, half(r)))
            if r < 6 and ("v", c, r) not in removed:
                edges.append((r * 7 + c + 1, (r + 1) * 7 + c + 1, half(c)))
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
        assert (row * 7 + col + 1, row * 7 + col + 2, half(row)) in edges, l
        l["edge"] = [row * 7 + col + 1, row * 7 + col + 2]

    region = outskirts.Region(g, far, put, nodes, edges, keep, HOUSE_PAINT)
    outskirts.build(region)
    signals = [region.index[(x, z)] for x in SIGNALS for z in SIGNALS]
    return dict(backdrop=far, ground=g, placements=placements, locations=keep, spawns=spawns, nodes=nodes, edges=edges, signals=signals,
                loops=traffic(region), map=outskirts.map_data(region))


def traffic(region):
    """Circular routes for the ambient traffic: a few places to pass, joined up along the shortest roads."""
    links = {}
    for a, b, _ in region.edges:
        d = dist(region.at(a), region.at(b))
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
        ids = [region.index[p] for p in places]
        out = []
        for a, b in zip(ids, ids[1:] + ids[:1]):
            out += path(a, b)[:-1]
        return out
    ring = [region.index[(round(x), round(z))] for x, z in region.motorway]
    return [ring, ring[::-1],
            loop((-240, -240), (240, -240), (240, 240), (-240, 240)), loop((480, -480), (0, -480), (-480, -480), (-480, 0), (-480, 480), (0, 480), (480, 480), (480, 0)),
            loop((-720, -720), (0, -720), (720, -720), (720, 0), (720, 720), (0, 720), (-720, 720), (-720, 0)),
            loop((0, 0), (0, 480), (-720, 480), (-720, 0)), loop((720, 0), (0, 0), (0, -480), (240, -480), (240, -720), (720, -720)),
            loop((1060, -480), (1500, -480), (1500, 0), (1060, 0)), loop((1500, -900), (1900, -900), (1900, -480), (1900, 0), (1900, 480), (1500, 480), (1500, 0), (1500, -480)),
            loop((-1060, 0), (-1500, 0), (-1500, -480), (-1060, -480)), loop((0, 1060), (0, 1400), (480, 1400), (480, 1060))]
