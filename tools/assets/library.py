"""Buildings and street props for Delivery Rush."""
from dsl import Asset

LIB = {}


def asset(name, category="Props"):
    a = Asset(name, category)
    LIB[name] = a
    return a


# ------------------------------------------------------------------ helpers
def window(a, x, y, z, w, h, frame="white", ry=0, sill=True, glass="glass"):
    """Window on a wall whose outward normal is -Z (ry=0), +Z (180), -X (90) or +X (-90)."""
    def put(dx, yy, out, ww, hh, dd, col, mat="SmoothPlastic", **kw):
        if ry == 0:
            a.box(x + dx, yy, z - out, ww, hh, dd, col, mat, collide=False, **kw)
        elif ry == 180:
            a.box(x - dx, yy, z + out, ww, hh, dd, col, mat, collide=False, **kw)
        elif ry == 90:
            a.box(x - out, yy, z + dx, dd, hh, ww, col, mat, collide=False, **kw)
        else:
            a.box(x + out, yy, z + dx, dd, hh, ww, col, mat, collide=False, **kw)
    put(0, y - 0.3, 0.08, w + 0.6, h + 0.6, 0.3, frame)
    put(0, y, 0.16, w, h, 0.3, glass, "Glass", glass=True)
    if sill:
        put(0, y - 0.6, 0.35, w + 1.0, 0.35, 0.9, frame)


def door(a, x, y, z, w=3.6, h=7, color="teal", frame="white"):
    a.box(x, y, z - 0.08, w + 0.8, h + 0.4, 0.3, frame, collide=False)
    a.box(x, y, z - 0.2, w, h, 0.3, color, collide=False)
    a.box(x, y + h * 0.55, z - 0.3, w * 0.6, h * 0.3, 0.25, "glass", "Glass", glass=True, collide=False)
    a.ball(x + w * 0.36, y + h * 0.45, z - 0.45, 0.4, "yellow", "Metal", collide=False)


def awning(a, x, y, z, w, depth, c1, c2, stripes=8):
    s = w / stripes
    for i in range(stripes):
        col = c1 if i % 2 == 0 else c2
        cx = x - w / 2 + s * (i + 0.5)
        a.wedge(cx, y, z - depth / 2, s, 1.6, depth, col, "Fabric", collide=False)
        a.box(cx, y - 0.9, z - depth + 0.12, s, 0.95, 0.24, col, "Fabric", collide=False)


def parapet(a, w, d, y, color, t=1.0, h=1.6, z=0):
    a.box(0, y, z - d / 2 + t / 2 - 0.3, w + 0.6, h, t, color)
    a.box(0, y, z + d / 2 - t / 2 + 0.3, w + 0.6, h, t, color)
    a.box(-w / 2 + t / 2 - 0.3, y, z, t, h, d - t, color)
    a.box(w / 2 - t / 2 + 0.3, y, z, t, h, d - t, color)


def ac_unit(a, x, y, z):
    a.box(x, y, z, 4, 2.4, 3.2, "lightgrey", "Metal")
    a.cyl(x, y + 2.4, z, 2.4, 0.2, "darkgrey", "Metal")


def planter(a, x, z, w=4, plant="leaf"):
    a.box(x, 0, z, w, 1.3, 1.8, "wooddark", "WoodPlanks")
    n = max(1, int(w / 2))
    for i in range(n):
        a.ball(x - w / 2 + (i + 0.5) * w / n, 1.9, z, 2.0, plant if i % 2 == 0 else "leaflight", "Grass", foliage=True)


# --------------------------------------------------------------- commercial
def storefront(name, wall, trim, c1, c2, sign, w=44, d=40, h=15, style="flat", cat="Restaurants", icon=None, flat=None):
    a = asset(name, cat)
    f = -d / 2
    a.box(0, 0, 0, w + 0.8, 1.0, d + 0.8, "midgrey", "Concrete")
    a.box(0, 1, 0, w, h - 1, d, wall, "Brick" if style == "brick" else "SmoothPlastic")
    if style == "brick":
        a.box(0, 1, f - 0.05, w + 0.3, 2.2, 0.6, "brickdark", "Brick", collide=False)
    # corner pilasters
    for sx in (-1, 1):
        a.box(sx * (w / 2 - 0.8), 1, f - 0.1, 2.2, h - 1, 1.0, trim)
    # shopfront glazing
    gw = (w - 12) / 2
    for sx in (-1, 1):
        gx = sx * (4 + gw / 2)
        a.box(gx, 2.2, f - 0.1, gw + 0.6, 7.2, 0.4, trim, collide=False)
        a.box(gx, 2.6, f - 0.22, gw, 6.4, 0.4, "glass", "Glass", glass=True, collide=False)
        a.box(gx, 2.6, f - 0.34, 0.3, 6.4, 0.3, trim, collide=False)
        a.box(gx, 2.3, f - 0.5, gw + 1, 0.4, 1.2, trim, collide=False)
    door(a, 0, 1, f, 4.4, 7.6, c1, trim)
    a.box(0, 0, f - 1.6, 7, 0.5, 3, "lightgrey", "Concrete")
    awning(a, 0, 9.8, f - 0.1, w - 3, 5, c1, c2, 10)
    # fascia + sign
    a.box(0, h - 0.2, f + 1.0, w * 0.74, 5.4, 1.6, c1)
    a.box(0, h - 0.2, f + 0.95, w * 0.74 + 0.8, 0.5, 2.0, trim)
    a.box(0, h + 5.0, f + 0.95, w * 0.74 + 0.8, 0.5, 2.0, trim)
    a.text(0, h + 0.6, f + 0.1, w * 0.7, 4.0, sign, "white", c1)
    top = h
    if flat:                                             # flats above the shop, set back behind the sign
        parapet(a, w, d, h, trim)
        a.box(0, h, 3.5, w - 2, 12, d - 9, flat, "Brick" if flat == "brick" else "SmoothPlastic")
        for x in (-w * 0.3, 0, w * 0.3):
            window(a, x, h + 6, f + 8, 5.6, 4.8, "white")
        for sx in (-1, 1):
            window(a, sx * (w / 2 - 1), h + 5, 4, 6, 5, "white", ry=-90 if sx > 0 else 90)
        top = h + 12
        a.box(0, top, 3.5, w - 0.6, 1, d - 7.6, trim)
        top += 1
    else:
        parapet(a, w, d, h, trim)
    ac_unit(a, -w * 0.25, top, d * 0.2)
    ac_unit(a, w * 0.22, top, d * 0.12)
    a.cyl(w * 0.35, top, d * 0.3, 1.6, 4.5, "midgrey", "Metal")
    a.cyl(w * 0.35, top + 4.5, d * 0.3, 2.4, 0.5, "darkgrey", "Metal")
    for sx in (-1, 1):
        window(a, sx * w / 2, 5, -d * 0.12, 6, 5, trim, ry=-90 if sx > 0 else 90)
        window(a, sx * w / 2, 5, d * 0.22, 6, 5, trim, ry=-90 if sx > 0 else 90)
    planter(a, -w / 2 + 5, f - 2.6, 5)
    planter(a, w / 2 - 5, f - 2.6, 5)
    if icon == "burger":
        x, y, z = -w * 0.3, h + 1.6, 4
        a.cyl(x, h, z, 1.2, 3.4, "darkgrey", "Metal")
        a.cyl(x, y + 1.8, z, 9, 1.4, "woodlight"); a.cyl(x, y + 3.2, z, 9.8, 0.5, "leaflight")
        a.cyl(x, y + 3.7, z, 9.2, 1.3, "wooddark"); a.cyl(x, y + 5.0, z, 9.6, 0.4, "yellow")
        a.cyl(x, y + 5.4, z, 9.2, 1.4, "sand"); a.cyl(x, y + 6.8, z, 7.4, 0.9, "sand")
    elif icon == "pizza":
        a.cyl(-w * 0.3, h, 4, 1, 3, "darkgrey", "Metal")
        a.cyl(-w * 0.3, h + 7.2, 4, 10, 0.9, "sand", axis="z")
        a.cyl(-w * 0.3, h + 7.2, 3.8, 8.6, 0.9, "yellow", axis="z")
        for dx, dy in ((-2, 1.5), (1.6, 2), (0, -0.6), (-1.8, -2.2), (2.2, -1.6)):
            a.cyl(-w * 0.3 + dx, h + 7.2 + dy, 3.6, 1.7, 0.9, "red", axis="z")
    elif icon == "cup":
        x = -w * 0.3
        a.cyl(x, h, 4, 5, 6.5, "white"); a.cyl(x, h + 2, 4, 5.4, 2.6, "wood"); a.cyl(x, h + 6.5, 4, 5.8, 0.8, "wooddark")
    return a


def restaurants():
    storefront("RestaurantDiner", "cream", "white", "red", "white", "GOLDEN FORK", icon="burger")
    storefront("RestaurantPizza", "brick", "cream", "green", "white", "SLICE STREET", style="brick", icon="pizza")
    storefront("RestaurantNoodle", "charcoal", "wood", "orange", "cream", "NOODLE NOOK", w=40, d=36, flat="brick")
    storefront("RestaurantCafe", "mint", "white", "teal", "white", "BEAN & BLOOM", w=38, d=34, h=14, icon="cup")
    storefront("ShopConvenience", "white", "blue", "blue", "white", "CORNER MART", w=46, d=38, cat="Shops")
    storefront("ShopFlorist", "cream", "leafdark", "pink", "white", "PETAL & STEM", w=38, d=34, h=14, cat="Shops")
    storefront("ShopElectronics", "lightgrey", "charcoal", "purple", "white", "VOLT & CO", w=44, d=38, cat="Shops", flat="cream")
    storefront("ShopBakery", "brick", "white", "yellow", "white", "LITTLE LOAF", w=40, d=36, style="brick", cat="Shops", flat="white")


# -------------------------------------------------------------- residential
def house(name, wall, roof, doorcol, kind="cottage"):
    a = asset(name, "Houses")
    if kind == "cottage":
        w, d, h = 34, 28, 11
        a.box(0, 0, 0, w + 0.6, 0.9, d + 0.6, "midgrey", "Concrete")
        a.box(0, 0.9, 0, w, h, d, wall)
        a.gable(0, h + 0.9, 0, w + 3, 9, d + 4, roof, "Slate")
        a.box(0, h + 0.4, -d / 2 - 1.9, w + 3.2, 0.7, 0.5, "white", collide=False)
        # porch gable
        a.box(-8, 0.9, -d / 2 - 2.5, 13, h - 1, 5, wall)
        a.gable(-8, h - 0.1, -d / 2 - 0.5, 15, 6.5, 11, roof, "Slate", along="z")
        window(a, -8, 4, -d / 2 - 5, 6.5, 5, "white")
        door(a, 3, 0.9, -d / 2, 3.8, 7.4, doorcol)
        a.wedge(3, 9, -d / 2 - 1.6, 7, 1.4, 3.4, roof, "Slate", collide=False)
        window(a, 11, 4, -d / 2, 5.4, 5, "white")
        a.box(11, h + 7, 4, 3, 7, 3, "brick", "Brick"); a.box(11, h + 14, 4, 3.6, 0.6, 3.6, "brickdark", "Brick")
    elif kind == "twostorey":
        w, d, h = 32, 28, 20
        a.box(0, 0, 0, w + 0.6, 0.9, d + 0.6, "midgrey", "Concrete")
        a.box(0, 0.9, 0, w, 10, d, "brick" if wall == "brickmix" else wall, "Brick" if wall == "brickmix" else "SmoothPlastic")
        a.box(0, 10.9, 0, w + 0.8, 0.7, d + 0.8, "white")
        a.box(0, 11.6, 0, w, h - 10.7, d, "cream" if wall == "brickmix" else wall)
        a.gable(0, h + 0.9, 0, w + 3, 8, d + 4, roof, "Slate")
        door(a, 0, 0.9, -d / 2, 3.8, 7.4, doorcol)
        a.box(0, 9.2, -d / 2 - 2, 8, 0.7, 4, "white")
        for sx in (-1, 1):
            a.box(sx * 3.4, 0.9, -d / 2 - 3.5, 0.7, 8.4, 0.7, "white")
        a.box(0, 0, -d / 2 - 2.4, 8, 0.7, 4.6, "lightgrey", "Concrete")
        for x in (-10.5, 10.5):
            window(a, x, 3.6, -d / 2, 5.4, 5, "white"); window(a, x, 13.6, -d / 2, 5, 4.8, "white")
        window(a, 0, 13.6, -d / 2, 4.2, 4.8, "white")
        a.box(-10, h + 5, 5, 3, 7, 3, "brick", "Brick"); a.box(-10, h + 12, 5, 3.6, 0.6, 3.6, "brickdark", "Brick")
        h = 10
    else:  # modern
        w, d, h = 36, 26, 11
        a.box(0, 0, 0, w + 0.6, 0.9, d + 0.6, "midgrey", "Concrete")
        a.box(0, 0.9, 0, w, h, d, wall)
        a.box(0, h + 0.9, 0, w + 3, 0.9, d + 3, "charcoal")
        a.box(-6, h + 1.8, 1, 22, 9.5, d - 4, roof, "WoodPlanks")
        a.box(-6, h + 11.3, 1, 24.5, 0.9, d - 1.5, "charcoal")
        window(a, -6, h + 4, -d / 2 + 3, 15, 5.4, "charcoal", sill=False)
        a.box(8.5, h + 1.8, -d / 2 + 0.4, 12, 2.8, 0.3, "glass", "Glass", glass=True)
        a.box(8.5, h + 4.6, -d / 2 + 0.4, 12, 0.3, 0.5, "charcoal")
        window(a, -9, 2.4, -d / 2, 12, 7, "charcoal", sill=False)
        door(a, 2.5, 0.9, -d / 2, 4, 7.8, doorcol, "charcoal")
        a.box(11.5, 0.9, -d / 2 - 0.1, 10, 8, 0.4, "wood", "WoodPlanks", collide=False)
        for i in range(3):
            a.box(11.5, 2.8 + i * 2, -d / 2 - 0.35, 9.6, 0.18, 0.2, "wooddark", collide=False)
    window(a, w / 2, 4, 2, 5, 4.6, "white", ry=-90)
    window(a, -w / 2, 4, 2, 5, 4.6, "white", ry=90)
    window(a, -6, 4, d / 2, 6, 4.6, "white", ry=180)
    return a


def houses():
    house("HouseCottageCream", "cream", "coral", "teal")
    house("HouseCottageBlue", "sky", "navy", "yellow")
    house("HouseTownBrick", "brickmix", "darkgrey", "green", "twostorey")
    house("HouseTownMint", "mint", "brickdark", "red", "twostorey")
    house("HouseModernWhite", "white", "woodlight", "orange", "modern")
    house("HouseModernGrey", "lightgrey", "wood", "blue", "modern")


# ------------------------------------------------------------------ offices
def office(name, floors, w, d, wall, band, accent, sign, setback=0):
    a = asset(name, "Offices")
    fh = 9.5
    a.box(0, 0, 0, w + 1.5, 1.0, d + 1.5, "midgrey", "Concrete")
    a.box(0, 1, 0, w - 3, 11, d - 3, "glassdark", "Glass", glass=True, transp=0)
    for sx in (-1, 1):
        for sz in (-1, 1):
            a.box(sx * (w / 2 - 1.6), 1, sz * (d / 2 - 1.6), 3.2, 11, 3.2, wall, "Concrete")
        a.box(sx * w * 0.2, 1, -d / 2 + 1, 1.6, 11, 1.6, wall, "Concrete")
    a.box(0, 9.2, -d / 2 - 3, w * 0.42, 0.9, 8, accent)
    a.text(0, 10.1, -d / 2 - 6.6, w * 0.4, 3.0, sign, "white", accent)
    door(a, 0, 1, -d / 2 + 1.5, 6, 7.6, "glassdark", accent)
    y, cw, cd = 12, w, d
    for i in range(floors):
        if setback and i == setback:
            parapet(a, cw, cd, y, band, 1.0, 1.4)
            cw, cd = cw - 12, cd - 10
        a.box(0, y, 0, cw, 3.0, cd, wall, "Concrete")
        a.box(0, y + 3.0, 0, cw - 1.6, fh - 3.0, cd - 1.6, "sky" if i % 2 else "glass", "Glass", glass=True, transp=0)
        n = 4
        for k in range(1, n):
            a.box(-cw / 2 + k * cw / n, y + 3.0, 0, 0.9, fh - 3.0, cd - 0.4, band)
        for sx in (-1, 1):
            for sz in (-1, 1):
                a.box(sx * (cw / 2 - 0.8), y + 3.0, sz * (cd / 2 - 0.8), 1.6, fh - 3.0, 1.6, wall, "Concrete")
        for k in range(1, 4):
            a.box(0, y + 3.0, -cd / 2 + k * cd / 4, cw - 0.4, fh - 3.0, 0.9, band)
        y += fh
    a.box(0, y, 0, cw + 1, 1.6, cd + 1, wall, "Concrete")
    parapet(a, cw, cd, y + 1.6, band, 1.0, 1.4)
    a.box(cw * 0.15, y + 1.6, cd * 0.1, cw * 0.34, 5.5, cd * 0.3, "lightgrey", "Metal")
    ac_unit(a, -cw * 0.25, y + 1.6, cd * 0.15); ac_unit(a, -cw * 0.25, y + 1.6, -cd * 0.15)
    a.cyl(cw * 0.15, y + 7, cd * 0.1, 0.5, 12, "silver", "Metal"); a.ball(cw * 0.15, y + 19, cd * 0.1, 1.2, "neonred", "Neon", glow=True)
    return a


def offices():
    office("OfficeTower", 9, 56, 48, "white", "lightgrey", "teal", "SKYLINE TOWER", setback=6)
    office("OfficeBlock", 5, 62, 46, "cream", "wood", "orange", "MERIDIAN HOUSE")
    office("OfficeCobalt", 7, 52, 46, "navy", "silver", "blue", "COBALT WORKS", setback=5)


# --------------------------------------------------------------- industrial
def warehouse(name, wall, trim, sign):
    a = asset(name, "Warehouses")
    w, d, h = 78, 56, 20
    f = -d / 2
    a.box(0, 0, 0, w + 1, 1.2, d + 1, "midgrey", "Concrete")
    a.box(0, 1.2, 0, w, h, d, wall, "Metal")
    for i in range(14):
        a.box(-w / 2 + 3 + i * (w - 6) / 13, 1.2, f - 0.1, 0.5, h, 0.4, trim, collide=False)
    a.gable(0, h + 1.2, 0, w + 2, 7, d + 2, "midgrey", "Metal")
    for i in range(4):
        a.box(-27 + i * 18, h + 3.6, -d / 4, 7, 0.4, 9, "glass", "Glass", rx=-13.5, glass=True)
    for i, x in enumerate((-26, -8, 10)):
        a.box(x, 1.2, f - 0.3, 13, 12.4, 0.6, "yellow", collide=False)
        a.box(x, 1.2, f - 0.5, 11, 11.4, 0.6, "lightgrey", "Metal", collide=False)
        for k in range(5):
            a.box(x, 3 + k * 2.1, f - 0.75, 11, 0.25, 0.25, "midgrey", "Metal", collide=False)
        a.box(x, 14, f - 3, 14, 0.5, 6, trim)
        for sx in (-1, 1):
            a.box(x + sx * 5.6, 0, f - 1.6, 1.0, 2.6, 1.0, "charcoal", "Rubber")
    door(a, 26, 1.2, f, 4.2, 7.6, trim, "white")
    a.box(26, 9.8, f - 2, 8, 0.6, 4, trim)
    window(a, 33, 4, f, 5, 4.6, "white")
    a.text(26, 14.4, f - 0.6, 24, 4.6, sign, "white", trim)
    a.text(-8, 16.6, f - 0.6, 30, 4.0, "LOADING BAY 1 - 3", "charcoal", "yellow", key="static")
    return a


def warehouses():
    warehouse("WarehouseBlue", "sky", "navy", "NORTHGATE")
    warehouse("WarehouseGrey", "lightgrey", "red", "UNIT 7")
    warehouse("WarehouseSand", "sand", "teal", "HARBOURSIDE")


def specials():
    a = asset("Dealership", "Dealership")
    w, d, h = 92, 54, 18
    f = -d / 2
    a.box(0, 0, 0, w + 2, 1, d + 2, "midgrey", "Concrete")
    a.box(0, 1, 18, w, h, d - 36, "white")
    a.box(-w / 2 + 1, 1, -9, 2, h, 36, "white"); a.box(w / 2 - 1, 1, -9, 2, h, 36, "white")
    a.box(0, 1, -9, w - 4, 0.15, 35, "lightgrey", "Marble")
    # glazing with a wide opening in the centre
    for sx in (-1, 1):
        a.box(sx * 28.5, 1, f + 0.6, 33, h, 0.5, "glass", "Glass", glass=True, transp=0.55)
        for k in range(4):
            a.box(sx * (12.5 + k * 10.6), 1, f + 0.5, 0.8, h, 0.9, "charcoal")
    a.box(0, 13, f + 0.6, 24, h - 12, 0.5, "glass", "Glass", glass=True, transp=0.55)
    a.box(0, h + 1, -1, w + 6, 2.2, d + 8, "charcoal")
    a.box(0, h + 1.5, f - 5.2, w + 6.4, 1.1, 0.5, "accent", "Neon", glow=True)
    a.box(0, h + 3.2, f - 1, 58, 7.4, 2, "accent")
    a.text(0, h + 3.9, f - 2.2, 55, 6, "RUSH MOTORS", "white", "accent")
    for sx in (-1, 1):
        a.box(sx * 24, 1.1, -8, 18, 0.7, 22, "white"); a.box(sx * 24, 1.0, -8, 18.8, 0.5, 22.8, "accent", "Neon", glow=True)
        a.box(sx * (w / 2 + 0.2), h - 4, -4, 0.4, 2, d * 0.7, "accent")
    a.box(0, 1, 5, 12, 4, 3.4, "wood", "WoodPlanks"); a.box(0, 5, 5, 12.8, 0.5, 4.2, "white")
    ac_unit(a, -20, h + 3.2, 10); ac_unit(a, 20, h + 3.2, 10)

    a = asset("DispatchHQ", "Dealership")
    w, d, h = 72, 44, 16
    f = -d / 2
    a.box(0, 0, 0, w + 1.5, 1, d + 1.5, "midgrey", "Concrete")
    a.box(0, 1, 0, w, h, d, "white")
    a.box(-18, h + 1, 3, 32, 11, d - 10, "accent")
    a.box(-18, h + 12, 3, 34, 1.2, d - 8, "charcoal")
    window(a, -18, h + 4, f + 8, 24, 5, "white", sill=False)
    a.box(0, h + 1, 0, w + 2, 1.2, d + 2, "charcoal")
    for x in (12, 28):
        a.box(x, 1, f - 0.2, 13.4, 12.4, 0.5, "accent", collide=False)
        a.box(x, 1, f - 0.4, 12, 11.6, 0.5, "lightgrey", "Metal", collide=False)
        for k in range(5):
            a.box(x, 2.8 + k * 2.1, f - 0.65, 12, 0.25, 0.25, "midgrey", "Metal", collide=False)
    window(a, -26, 3.4, f, 12, 7, "charcoal", sill=False)
    window(a, -5.5, 3.4, f, 8, 7, "charcoal", sill=False)
    door(a, -15, 1, f, 5, 8, "accent", "charcoal")
    a.box(-15, 10.6, f - 2.5, 12, 0.7, 5, "charcoal")
    a.text(14, h + 2.6, f + 1.6, 40, 6.6, "DELIVERY RUSH HQ", "white", "accent")
    a.box(14, h + 1.6, f + 2.4, 42, 8.4, 1.2, "charcoal")
    # giant parcel on the roof
    a.box(22, h + 2.2, 9, 12, 10, 12, "woodlight"); a.box(22, h + 2.1, 9, 2.4, 10.3, 12.3, "wood"); a.box(22, h + 2.1, 9, 12.3, 10.3, 2.4, "wood")


# -------------------------------------------------------------------- props
def props():
    a = asset("StreetLamp")
    a.cyl(0, 0, 0, 1.4, 0.9, "charcoal", "Metal"); a.cyl(0, 0.9, 0, 0.55, 16, "charcoal", "Metal")
    a.box(0, 16.3, -3.2, 0.7, 0.5, 7, "charcoal", "Metal")
    a.box(0, 15.85, -5.2, 1.0, 0.2, 2.6, "warm", "Neon", glow=True)

    a = asset("Bench")
    for x in (-2.6, 2.6):
        a.box(x, 0, 0, 0.4, 1.7, 1.8, "charcoal", "Metal"); a.box(x, 1.7, 0.95, 0.4, 2.0, 0.4, "charcoal", "Metal", rx=8)
    for k in range(3):
        a.box(0, 1.7, -0.65 + k * 0.62, 6.6, 0.25, 0.5, "wood", "WoodPlanks")
    for k in range(2):
        a.box(0, 2.3 + k * 0.8, 0.85 + k * 0.1, 6.6, 0.55, 0.25, "wood", "WoodPlanks", rx=8)

    def tree(name, blobs, trunk_h=7, trunk="wooddark"):
        t = asset(name)
        t.cyl(0, 0, 0, 1.5, trunk_h, trunk, "Wood")
        for x, y, z, dd, c in blobs:
            t.ball(x, y, z, dd, c, "Grass", foliage=True, collide=False)
    tree("TreeOak", [(0, 11, 0, 11, "leaf"), (3.4, 9.4, 1.6, 7.6, "leafdark"), (-3.2, 9.8, -1.4, 7.8, "leaflight"), (0.6, 14.6, -0.6, 7.2, "leaflight")])
    tree("TreeBirch", [(0, 11, 0, 7.6, "leaflight"), (0.4, 15, 0.2, 6.2, "leaf"), (-0.3, 18, 0, 4.2, "leaflight")], 9, "cream")
    tree("TreeBlossom", [(0, 9.6, 0, 9.4, "blossom"), (3, 8.6, -1.4, 6.4, "pink"), (-2.8, 9.2, 1.4, 6.8, "blossom")], 6.5)
    a = asset("TreePine")
    a.cyl(0, 0, 0, 1.4, 4, "wooddark", "Wood")
    for y, w, h, c in ((3, 11, 8.5, "leafdark"), (8.6, 7.6, 8.8, "leaf")):
        # crossed gables read as a faceted cone for just four parts per tier
        a.gable(0, y, 0, w * 0.52, h, w, c, "Grass", collide=False, foliage=True)
        a.gable(0, y, 0, w, h, w * 0.52, c, "Grass", along="z", collide=False, foliage=True)

    a = asset("Hedge")
    a.box(0, 0, 0, 10, 3, 2.2, "leafdark", "Grass", foliage=True); a.box(0, 2.6, 0, 10.3, 0.7, 2.5, "leaf", "Grass", foliage=True)
    a = asset("Bush")
    a.ball(0, 0.9, 0, 3.6, "leaf", "Grass", foliage=True, collide=False); a.ball(1.5, 0.7, 0.5, 2.6, "leaflight", "Grass", foliage=True, collide=False)
    a = asset("Fence")
    for x in (-5, 0.4):
        a.box(x, 0, 0, 0.6, 4, 0.6, "white", "Wood")
    a.box(0, 1.1, 0, 10.6, 0.6, 0.3, "white", "Wood"); a.box(0, 2.7, 0, 10.6, 0.6, 0.3, "white", "Wood")

    def sign(name, shape, col, txt):
        s = asset(name)
        s.cyl(0, 0, 0, 0.35, 8, "midgrey", "Metal", collide=False)
        if shape == "circle":
            s.cyl(0, 8, -0.2, 3.6, 0.2, col, axis="z", collide=False); s.cyl(0, 8, -0.28, 2.9, 0.2, "white", axis="z", collide=False)
            s.text(0, 7.1, -0.3, 1.8, 1.8, txt, "charcoal", "white", key="static")
        else:
            s.text(0, 6.6, -0.3, 3.4, 3.4, txt, "white", col, key="static")
    sign("SignSpeed30", "circle", "red", "30"); sign("SignParking", "square", "blue", "P"); sign("SignStop", "square", "red", "STOP")
    a = asset("ParkingBarrier")
    a.box(-6, 0, 0, 1.8, 3.8, 1.8, "yellow"); a.box(-6, 3.8, 0, 2.1, 0.4, 2.1, "charcoal")
    for i in range(6):
        a.box(-4.3 + i * 2.1, 2.7, -0.2, 2.1, 0.7, 0.4, "red" if i % 2 == 0 else "white")
    a.box(8, 0, 0, 0.6, 2.7, 0.6, "midgrey", "Metal")
    a = asset("Bollard")
    a.cyl(0, 0, 0, 0.9, 3, "charcoal", "Metal"); a.cyl(0, 2.2, 0, 1.0, 0.4, "neonwhite", collide=False)
    a = asset("TrafficCone")
    a.box(0, 0, 0, 1.8, 0.25, 1.8, "orange"); a.cyl(0, 0.25, 0, 1.1, 0.9, "orange"); a.cyl(0, 1.15, 0, 0.8, 0.5, "white"); a.cyl(0, 1.65, 0, 0.5, 0.8, "orange")
    a = asset("Bin")
    a.cyl(0, 0, 0, 2, 3, "leafdark", "Metal"); a.cyl(0, 3, 0, 2.3, 0.5, "charcoal", "Metal")
    a = asset("PostBox")
    a.cyl(0, 0, 0, 2.3, 0.6, "charcoal"); a.cyl(0, 0.6, 0, 2.1, 5, "red"); a.cyl(0, 5.6, 0, 2.5, 0.5, "red"); a.box(0, 4.4, -0.95, 1.3, 0.3, 0.3, "black", collide=False)
    a = asset("BusShelter")
    a.box(0, 0, 0, 14, 0.3, 5.5, "lightgrey", "Concrete")
    for x in (-6.5, 6.5):
        a.box(x, 0.3, 2.2, 0.5, 8.5, 0.5, "charcoal", "Metal"); a.box(x, 0.3, -1.6, 0.5, 8.5, 0.5, "charcoal", "Metal")
    a.box(0, 1.2, 2.2, 12.6, 6.6, 0.25, "glass", "Glass", glass=True); a.box(0, 8.8, 0, 15, 0.6, 6.4, "accent")
    a.box(0, 1.9, 1.2, 9, 0.4, 1.7, "wood", "WoodPlanks")
    a = asset("CafeTable")
    a.cyl(0, 0, 0, 0.4, 7.6, "white", "Metal"); a.cyl(0, 2.6, 0, 4, 0.3, "woodlight", "Wood")
    for y, dd in ((7.0, 8.4), (7.5, 5.6), (8.0, 2.8)):
        a.cyl(0, y, 0, dd, 0.5, "coral" if dd != 5.6 else "white", "Fabric", collide=False)
    for x in (-3, 3):
        a.box(x, 0, 0, 1.5, 1.6, 1.5, "wood", "Wood"); a.box(x * 1.23, 1.6, 0, 0.3, 1.7, 1.5, "wood", "Wood")
    a = asset("DeliveryBox")
    a.box(0, 0, 0, 2.6, 2.0, 2.6, "woodlight"); a.box(0, -0.02, 0, 0.6, 2.06, 2.64, "sand"); a.box(0, 0.5, -1.32, 1.1, 0.8, 0.06, "white")
    a = asset("Pallet")
    for k in range(4):
        a.box(-2.4 + k * 1.6, 0.6, 0, 1.2, 0.3, 6, "woodlight", "WoodPlanks")
    for z in (-2.6, 0, 2.6):
        a.box(0, 0, z, 6, 0.6, 0.6, "wood", "Wood")
    a.box(-1.2, 0.9, -1, 3, 2.6, 3.2, "woodlight"); a.box(1.6, 0.9, 1.2, 2.6, 2.0, 2.8, "wood"); a.box(-1.0, 3.5, -0.8, 2.2, 1.8, 2.2, "sand")
    for name, c in (("ContainerRed", "red"), ("ContainerBlue", "blue"), ("ContainerTeal", "teal")):
        a = asset(name)
        a.box(0, 0.3, 0, 9, 9, 24, c, "Metal")
        for k in range(5):
            for sx in (-1, 1):
                a.box(sx * 4.55, 0.9, -9.4 + k * 4.7, 0.25, 7.8, 1.9, c, "Metal", collide=False)
        for sx in (-1, 1):
            for sz in (-1, 1):
                a.box(sx * 4.3, 0, sz * 11.8, 0.8, 9.6, 0.8, "darkgrey", "Metal")
            a.box(sx * 1.4, 0.8, -12.1, 0.25, 8, 0.25, "silver", "Metal", collide=False)
    a = asset("Fountain")
    a.cyl(0, 0, 0, 26, 2, "lightgrey", "Concrete"); a.cyl(0, 1.2, 0, 23, 1.2, "water", "Glass", collide=False)
    a.cyl(0, 0, 0, 5, 5, "lightgrey", "Concrete"); a.cyl(0, 5, 0, 11, 1, "lightgrey", "Concrete"); a.cyl(0, 5.4, 0, 9.6, 0.8, "water", "Glass", collide=False)
    a.cyl(0, 6, 0, 2, 4, "lightgrey", "Concrete"); a.ball(0, 10.6, 0, 2.6, "accent")
    a = asset("Gazebo")
    a.box(0, 0, 0, 22, 1.2, 22, "paving", "WoodPlanks")
    for x in (-9, 9):
        for z in (-9, 9):
            a.box(x, 1.2, z, 1, 10, 1, "white", "Wood")
    a.gable(0, 11.2, 0, 24, 6, 24, "coral", "Slate"); a.box(0, 10.7, 0, 24, 0.6, 24, "white", "Wood")
    a = asset("Billboard")
    for x in (-9, 9):
        a.box(x, 0, 0.6, 1, 14, 1, "charcoal", "Metal")
    a.box(0, 9, 0.2, 30, 13, 0.8, "white"); a.text(0, 9.6, -0.35, 28.6, 11.8, "DRIVE FAST. TIP FASTER.", "white", "purple")


def parked(name, color, van=False):
    a = asset(name, "ParkedCars")
    if van:
        a.profile([(-7.6, 2.6), (-7.2, 3.3), (-5.6, 3.9), (-3.4, 6.8), (7.4, 7.0), (7.7, 6.4)], 1.0, 6.6, color)
        a.box(0, 4.3, -4.3, 5.8, 1.7, 2.6, "glassdark", "Glass", rx=-37, collide=False)
        for s in (-1, 1):
            a.box(s * 3.25, 4.2, -2.2, 0.2, 1.8, 2.8, "glassdark", "Glass", collide=False)
        L = 7.7
    else:
        a.profile([(-7.4, 2.4), (-7.0, 3.0), (-3.2, 3.5), (5.6, 3.6), (7.0, 3.4), (7.3, 2.6)], 1.0, 6.4, color)
        a.profile([(-3.6, 3.4), (-1.0, 5.4), (3.6, 5.4), (5.9, 3.5)], 3.4, 5.6, "glassdark", "Glass")
        a.box(0, 5.35, 1.3, 5.4, 0.25, 4.8, color)
        L = 7.4
    for s in (-1, 1):
        a.box(s * 2.3, 2.3, -L + 0.12, 1.3, 0.6, 0.4, "neonwhite", collide=False); a.box(s * 2.4, 2.4, L - 0.15, 1.1, 0.6, 0.4, "neonred", collide=False)
        for z in (-4.5, 4.5):
            a.cyl(s * 2.75, 1.25, z, 2.5, 1.2, "rubber", axis="x"); a.cyl(s * 2.85, 1.25, z, 1.4, 1.15, "silver", "Metal", axis="x")


def build():
    import landmarks
    restaurants(); houses(); offices(); warehouses(); specials(); props(); landmarks.build()
    parked("ParkedCoral", "coral"); parked("ParkedNavy", "navy"); parked("ParkedCream", "cream"); parked("ParkedVan", "white", True)
    return LIB
