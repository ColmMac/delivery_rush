"""Drivable vehicles. Origin: ground level, centre of the wheelbase; front = -Z."""
from dsl import Asset

VEHICLES = {}


def vehicle(vid, body, lower, cabin, roof, W, wheel, track, front, back, color, trim="charcoal", cabin_w=None,
            seat=(-1.45, 1.2, 0.6, 0), light_y=2.6, tail_y=2.9, grille=True, rim="silver", clearance=1.05, cargo=(0, 5.6, 1.5)):
    a = Asset(vid, "Vehicles")
    VEHICLES[vid] = a
    L0, L1 = body[0][0], body[-1][0]
    paint = dict(paint=True)
    a.profile(lower, clearance, W - 0.1, trim)                       # sill / bumper band
    a.profile(body, lower[1][1] - 0.02, W, color, **paint)          # painted shell
    cw = cabin_w or W - 1.0
    a.profile(cabin, min(p[1] for p in cabin), cw, "glassdark", "Glass", glass=True, transp=0.35)
    # roof skin + pillars follow the cabin silhouette
    a.box(0, roof[2] - 0.12, (roof[0] + roof[1]) / 2, cw + 0.12, 0.3, roof[1] - roof[0], color, **paint)
    import math
    for (z1, y1), (z2, y2) in zip(cabin, cabin[1:]):
        if abs(y2 - y1) < 0.35:
            continue
        ln = math.hypot(z2 - z1, y2 - y1)
        ang = -math.degrees(math.atan2(y2 - y1, z2 - z1))
        for s in (-1, 1):
            a.box(s * (cw / 2 - 0.12), (y1 + y2) / 2 - 0.15, (z1 + z2) / 2, 0.36, 0.3, ln, color, rx=ang, **paint)
    for s in (-1, 1):
        zmid = (roof[0] + roof[1]) / 2
        a.box(s * (cw / 2 - 0.1), body_y(body, zmid) - 0.1, zmid, 0.32, roof[2] - body_y(body, zmid), 0.6, trim)
        # mirrors, handles, sill highlight
        mz = cabin[0][0] + 1.4
        a.box(s * (W / 2 + 0.25), body_y(body, mz) + 0.15, mz, 0.7, 0.55, 0.45, color, **paint)
        a.box(s * (W / 2 + 0.02), body_y(body, zmid) - 0.75, zmid + 1.1, 0.12, 0.2, 0.9, "silver", "Metal")
        # wheel arches
        for z in (front, back):
            cy, r = wheel / 2 + 0.42, wheel / 2 + 0.34
            a.cyl(s * (W / 2 - 0.55), cy, z, wheel + 0.6, 1.24, "black", axis="x")
            for deg in (-66, -33, 0, 33, 66):  # body-coloured flare over the wheel
                t = math.radians(deg)
                a.box(s * (W / 2 - 0.5), cy + r * math.cos(t), z + r * math.sin(t), 1.32, 0.26, r * 0.62, color, rx=deg, **paint)
        # lights
        a.box(s * (W / 2 - 1.15), light_y, L0 + 0.28, 1.6, 0.6, 0.6, "neonwhite", "Neon", glow=True, name="Headlight")
        a.box(s * (W / 2 - 1.0), tail_y, L1 - 0.22, 1.5, 0.55, 0.5, "neonred", "Neon", glow=True, name="BrakeLight")
        a.box(s * (W / 2 - 1.15), light_y - 0.12, L0 + 0.36, 1.9, 0.84, 0.6, "charcoal")
    if grille:
        a.box(0, light_y - 0.75, L0 + 0.12, W * 0.42, 0.7, 0.4, "black"); a.box(0, light_y - 0.42, L0 + 0.06, W * 0.36, 0.1, 0.4, "silver", "Metal")
    a.text(0, light_y - 1.45, L0 - 0.02, 1.7, 0.5, "RU5H", "charcoal", "white", key="static")
    a.text(0, tail_y - 1.2, L1 + 0.05, 1.7, 0.5, "RU5H", "charcoal", "yellow", ry=180, key="static")
    # wheels: exported as separate groups so the game can spin and steer them
    for tag, sx, z in (("FL", -1, front), ("FR", 1, front), ("RL", -1, back), ("RR", 1, back)):
        x = sx * track / 2
        a.cyl(x, wheel / 2, z, wheel, 1.15, "rubber", axis="x", wheel=tag, name="Tyre")
        a.cyl(x + sx * 0.07, wheel / 2, z, wheel * 0.66, 1.12, rim, "Metal", axis="x", wheel=tag, name="Rim")
        for k in range(3):
            a.box(x + sx * 0.62, wheel / 2 - wheel * 0.31, z, 0.1, wheel * 0.62, wheel * 0.13, "charcoal", rx=60 * k, wheel=tag, name="Spoke")
        a.cyl(x + sx * 0.62, wheel / 2, z, wheel * 0.2, 0.24, "silver", "Metal", axis="x", wheel=tag, name="Hub")
    a.meta.update(width=W, length=L1 - L0, front=L0, back=L1, wheel=wheel, track=track, axles=[front, back],
                  clearance=clearance, bodyTop=max(p[1] for p in body), seat=[abs(seat[0]), *seat[1:]], cargo=list(cargo))
    return a


def body_y(pts, z):
    for (z1, y1), (z2, y2) in zip(pts, pts[1:]):
        if z1 <= z <= z2:
            return y1 + (y2 - y1) * (z - z1) / (z2 - z1)
    return pts[0][1]


def build():
    # 1. Pip: friendly compact hatchback
    a = vehicle("Hatchback",
                body=[(-7.3, 2.5), (-7.05, 3.05), (-6.2, 3.35), (-3.6, 3.7), (0, 3.85), (5.6, 3.95), (6.7, 3.8), (7.0, 2.9)],
                lower=[(-7.4, 1.5), (-7.2, 1.95), (6.9, 1.95), (7.1, 1.5)],
                cabin=[(-3.9, 3.6), (-1.3, 5.75), (0.5, 6.0), (4.2, 5.85), (6.4, 3.85)], roof=(-1.2, 4.4, 5.98),
                W=7.0, wheel=2.7, track=6.1, front=-4.6, back=4.5, color="coral", cargo=(0, 6.2, 1.6), seat=(-1.45, 1.25, 0.9, 6))
    a.box(0, 5.75, 4.9, 5.6, 0.25, 1.3, "coral", paint=True, rx=8)
    for s in (-1, 1):
        a.box(s * 2.3, 6.1, 1.6, 0.25, 0.25, 4.6, "charcoal")
    # 2. Haulster: delivery van
    a = vehicle("DeliveryVan",
                body=[(-8.6, 2.7), (-8.3, 3.6), (-6.6, 4.1), (-5.6, 4.3), (8.3, 4.4), (8.6, 3.2)],
                lower=[(-8.7, 1.6), (-8.5, 2.1), (8.5, 2.1), (8.7, 1.6)],
                cabin=[(-6.3, 4.1), (-4.1, 7.3), (-3.4, 7.6), (0.4, 7.7)], roof=(-3.9, 0.4, 7.72),
                W=7.6, wheel=2.9, track=6.7, front=-5.6, back=5.4, color="white", cabin_w=7.0, light_y=2.9, tail_y=3.3,
                cargo=(0, 9.0, 4), seat=(-1.6, 2.2, -1.6, 0))
    a.profile([(-0.2, 8.3), (0.4, 8.8), (8.0, 8.8), (8.5, 8.2)], 4.2, 7.5, "white", paint=True)
    a.box(0, 5.0, 4.1, 7.62, 1.2, 8.2, "accent"); a.box(0, 6.5, 4.1, 7.62, 0.35, 8.2, "accent")
    a.text(3.83, 6.9, 4.1, 7.4, 1.4, "DELIVERY RUSH", "accent", "white", ry=-90, key="static")
    a.text(-3.83, 6.9, 4.1, 7.4, 1.4, "DELIVERY RUSH", "accent", "white", ry=90, key="static")
    a.box(0, 3.4, 8.6, 0.15, 4.6, 0.15, "midgrey")
    # 3. Strada S: sports sedan
    a = vehicle("SportsSedan",
                body=[(-8.2, 2.2), (-7.9, 2.75), (-6.8, 3.05), (-3.6, 3.4), (4.8, 3.65), (7.6, 3.6), (8.0, 3.3), (8.2, 2.5)],
                lower=[(-8.3, 1.3), (-8.1, 1.75), (8.0, 1.75), (8.2, 1.3)],
                cabin=[(-3.9, 3.3), (-0.9, 5.2), (0.8, 5.45), (3.0, 5.3), (6.3, 3.6)], roof=(-0.8, 3.2, 5.42),
                W=7.2, wheel=2.8, track=6.3, front=-5.2, back=4.9, color="blue", cabin_w=6.0, light_y=2.4, tail_y=2.85,
                clearance=0.9, cargo=(0, 5.6, 1.2), seat=(-1.45, 0.85, 1.0, 12))
    a.box(0, 3.65, 7.6, 6.0, 0.3, 1.0, "charcoal", rx=-10); a.box(0, 3.35, -5.4, 2.0, 0.2, 2.6, "charcoal", rx=-6)
    # 4. Kestrel GT: performance coupe
    a = vehicle("Performance",
                body=[(-8.2, 1.9), (-7.9, 2.5), (-6.8, 2.95), (-5.0, 3.25), (-3.2, 3.2), (2.6, 3.4), (5.0, 3.85), (7.4, 3.65), (8.0, 3.2), (8.1, 2.4)],
                lower=[(-8.45, 1.1), (-8.1, 1.55), (7.9, 1.55), (8.2, 1.1)],
                cabin=[(-3.3, 3.1), (-0.3, 4.95), (1.2, 5.15), (2.8, 5.0), (6.6, 3.6)], roof=(-0.2, 2.9, 5.1),
                W=7.5, wheel=2.9, track=6.6, front=-5.2, back=4.9, color="yellow", cabin_w=5.8, light_y=2.35, tail_y=2.8,
                rim="charcoal", clearance=0.85, cargo=(0, 5.3, 1.3), seat=(-1.4, 0.65, 1.3, 18))
    for s in (-1, 1):
        a.box(s * 2.4, 3.6, 7.2, 0.3, 1.5, 0.8, "charcoal"); a.box(s * 0.7, 3.1, -5.6, 0.5, 0.35, 5.0, "charcoal", rx=-7)
    a.box(0, 5.0, 7.4, 6.8, 0.25, 1.6, "charcoal", rx=-8)
    for s in (-1, 1):
        a.cyl(s * 1.2, 1.45, 8.15, 0.7, 0.5, "silver", "Metal", axis="z")
    # 5. Zenith: mid-engined supercar
    a = vehicle("Supercar",
                body=[(-8.5, 1.5), (-8.2, 1.95), (-6.6, 2.6), (-5.0, 2.95), (-3.8, 2.9), (0.6, 3.0), (3.6, 3.45), (5.4, 3.65), (7.6, 3.4), (8.2, 2.9), (8.3, 2.1)],
                lower=[(-8.75, 0.85), (-8.3, 1.3), (8.1, 1.3), (8.4, 0.85)],
                cabin=[(-4.4, 2.8), (-1.2, 4.55), (0.2, 4.8), (1.8, 4.65), (6.4, 3.4)], roof=(-1.1, 1.9, 4.74),
                W=7.9, wheel=2.9, track=6.95, front=-5.4, back=4.8, color="purple", cabin_w=5.6, light_y=2.05, tail_y=2.75,
                rim="yellow", clearance=0.7, cargo=(0, 5.0, 0.6), seat=(-1.35, 0.45, 0.8, 24), grille=False)
    for s in (-1, 1):
        a.wedge(s * 3.7, 1.7, 2.0, 0.7, 1.5, 2.4, "black")
        a.box(s * 2.8, 3.3, 7.4, 0.25, 1.7, 0.9, "black", rx=12)
        a.box(s * 2.2, 0.95, -8.3, 2.2, 0.6, 0.5, "black"); a.box(s * 0.9, 1.0, 8.2, 0.25, 0.7, 1.0, "charcoal")
        a.cyl(s * 0.75, 1.9, 8.25, 0.8, 0.5, "silver", "Metal", axis="z")
    a.box(0, 4.9, 7.7, 7.4, 0.25, 1.7, "black", rx=-10)
    a.box(0, 2.95, 8.05, 5.0, 0.2, 0.5, "neonred", "Neon", glow=True, name="BrakeLight")
    for k in range(4):
        a.box(0, 3.95 - k * 0.14, 3.6 + k * 0.75, 3.8, 0.14, 0.4, "black", rx=14)
    # 6. Volt EV: smooth one-box electric coupe (gamepass)
    a = vehicle("VoltEV",
                body=[(-7.9, 2.0), (-7.6, 2.7), (-6.4, 3.2), (-4.6, 3.55), (0, 3.7), (4.6, 3.9), (7.2, 3.8), (7.8, 3.3), (7.9, 2.3)],
                lower=[(-8.0, 1.15), (-7.8, 1.6), (7.7, 1.6), (7.95, 1.15)],
                cabin=[(-4.9, 3.4), (-1.9, 5.2), (0.2, 5.55), (2.4, 5.35), (6.9, 3.8)], roof=(-1.7, 2.6, 5.5),
                W=7.4, wheel=3.0, track=6.5, front=-5.1, back=5.0, color="silver", cabin_w=6.0, light_y=2.5, tail_y=3.0,
                rim="accent", clearance=0.85, cargo=(0, 5.7, 1.0), seat=(-1.4, 0.85, 0.9, 14), grille=False)
    a.box(0, 2.85, -7.62, 5.2, 0.16, 0.5, "accent", "Neon", glow=True); a.box(0, 3.4, 7.62, 6.2, 0.18, 0.5, "neonred", "Neon", glow=True, name="BrakeLight")
    for s in (-1, 1):
        a.box(s * 3.72, 1.75, 0, 0.1, 0.14, 6.6, "accent", "Neon", glow=True)
    # 7. Big Stomper: monster pickup (gamepass)
    a = vehicle("BigStomper",
                body=[(-8.2, 4.7), (-7.9, 5.6), (-6.6, 6.0), (-3.4, 6.2), (2.4, 6.3), (2.5, 6.0), (7.9, 6.0), (8.1, 5.0)],
                lower=[(-8.4, 3.6), (-8.2, 4.1), (8.0, 4.1), (8.3, 3.6)],
                cabin=[(-3.8, 6.1), (-1.9, 8.4), (-0.6, 8.6), (2.2, 8.5), (2.6, 6.2)], roof=(-1.8, 2.3, 8.6),
                W=7.8, wheel=5.0, track=8.2, front=-5.2, back=5.0, color="red", cabin_w=6.8, light_y=4.9, tail_y=5.1,
                clearance=2.9, cargo=(0, 6.1, 5.2), seat=(-1.5, 4.0, 0.4, 0), rim="yellow")
    for s in (-1, 1):
        a.box(s * 1.9, 8.9, -0.6, 1.1, 0.7, 0.6, "neonamber", "Neon", glow=True); a.box(s * 0.65, 8.9, -0.6, 1.1, 0.7, 0.6, "neonamber", "Neon", glow=True)
        a.box(s * 2.7, 2.3, 0, 0.6, 0.6, 12.5, "charcoal", "Metal"); a.cyl(s * 3.0, 6.2, 2.9, 0.6, 4.2, "silver", "Metal")
        for z in (-5.2, 5.0):
            a.box(s * 1.8, 2.6, z, 3.4, 0.6, 0.8, "charcoal", "Metal"); a.cyl(s * 2.4, 2.6, z + 1.0, 0.7, 2.2, "yellow", "Metal")
    a.box(0, 8.75, -0.6, 5.6, 0.25, 0.8, "charcoal"); a.box(0, 3.2, -8.9, 7.0, 1.0, 0.8, "charcoal", "Metal")
    # 8. Bramble: upright 4x4 with a spare on the back
    a = vehicle("Bramble",
                body=[(-7.5, 3.4), (-7.3, 4.4), (-6.6, 4.65), (-3.2, 4.8), (7.2, 4.9), (7.4, 3.6)],
                lower=[(-7.8, 2.1), (-7.6, 2.7), (7.4, 2.7), (7.6, 2.1)],
                cabin=[(-3.3, 4.7), (-2.3, 7.2), (-1.6, 7.45), (6.6, 7.45), (7.0, 4.8)], roof=(-2.1, 6.7, 7.5),
                W=7.4, wheel=3.5, track=6.7, front=-4.8, back=4.6, color="olive", cabin_w=6.8, light_y=3.7, tail_y=3.7,
                clearance=1.6, cargo=(0, 7.95, 2.4), seat=(-1.5, 2.3, 0.4, 0), rim="cream")
    a.cyl(0, 4.7, 7.9, 3.0, 0.9, "rubber", axis="z"); a.cyl(0, 4.7, 8.05, 1.7, 0.9, "cream", axis="z")
    a.box(0, 2.0, -7.9, 7.2, 0.8, 0.7, "charcoal", "Metal")
    for s in (-1, 1):
        a.box(s * 2.9, 7.85, 2.3, 0.25, 0.3, 7.6, "charcoal", "Metal"); a.box(s * 3.55, 1.7, 0, 0.7, 0.3, 5.0, "charcoal", "Metal")
        a.cyl(s * 1.5, 7.9, -1.7, 0.9, 0.5, "neonamber", "Neon", axis="z", glow=True)
    for z in (-0.8, 5.4):
        a.box(0, 7.85, z, 6.0, 0.25, 0.3, "charcoal", "Metal")
    # 9. Colt 72: long-bonnet muscle car with twin stripes
    a = vehicle("Colt",
                body=[(-9.2, 2.3), (-9.1, 3.4), (-7.6, 3.6), (-2.2, 3.85), (4.8, 4.0), (8.0, 3.85), (8.3, 3.4), (8.4, 2.4)],
                lower=[(-9.3, 1.3), (-9.2, 1.8), (8.3, 1.8), (8.5, 1.3)],
                cabin=[(-2.3, 3.75), (-0.2, 5.45), (0.8, 5.65), (2.6, 5.55), (6.9, 3.9)], roof=(-0.1, 2.7, 5.62),
                W=7.7, wheel=3.1, track=6.7, front=-5.7, back=4.9, color="burnt", cabin_w=6.2, light_y=2.85, tail_y=3.1,
                clearance=0.95, cargo=(0, 5.8, 1.2), seat=(-1.45, 0.95, 1.7, 12))
    for s in (-1, 1):
        a.box(s * 0.75, 3.62, -5.6, 0.8, 0.2, 6.4, "cream", rx=-2.5); a.box(s * 0.75, 5.72, 1.3, 0.8, 0.18, 2.7, "cream")
        a.cyl(s * 2.3, 1.35, 8.4, 0.6, 0.8, "silver", "Metal", axis="z"); a.box(s * 3.88, 2.35, 0, 0.1, 0.22, 9.6, "cream")
    a.box(0, 3.75, -4.6, 1.9, 0.6, 2.8, "charcoal"); a.box(0, 4.3, 7.9, 6.8, 0.25, 1.1, "burnt", paint=True, rx=-14)
    a.box(0, 1.55, -9.35, 7.4, 0.45, 0.4, "silver", "Metal"); a.box(0, 1.55, 8.5, 7.4, 0.45, 0.4, "silver", "Metal")
    # 10. Titan: cab-over box truck
    a = vehicle("Titan",
                body=[(-10.6, 3.4), (-10.5, 4.9), (-10.2, 5.4), (-5.4, 5.5), (-5.2, 3.5)],
                lower=[(-10.9, 1.9), (-10.7, 2.7), (10.2, 2.7), (10.4, 1.9)],
                cabin=[(-10.3, 5.3), (-9.4, 9.2), (-8.8, 9.5), (-5.6, 9.5), (-5.4, 5.4)], roof=(-9.2, -5.5, 9.55),
                W=8.6, wheel=3.6, track=7.5, front=-7.2, back=6.0, color="navy", cabin_w=8.0, light_y=3.6, tail_y=2.95,
                clearance=1.5, cargo=(0, 12.4, 3), seat=(-1.8, 3.2, -7.2, 0))
    a.box(0, 2.7, 2.6, 8.4, 1.8, 15.4, "charcoal"); a.box(0, 4.4, 2.7, 8.8, 7.8, 15.2, "white")
    a.box(0, 4.4, 2.7, 8.9, 0.4, 15.3, "silver", "Metal"); a.box(0, 11.8, 2.7, 8.9, 0.45, 15.3, "silver", "Metal")
    a.box(0, 5.2, 2.7, 8.86, 1.0, 15.24, "navy", paint=True)
    a.profile([(-8.6, 9.7), (-6.2, 11.6), (-5.2, 11.6), (-5.1, 9.7)], 9.6, 7.4, "navy", paint=True)
    a.text(4.46, 8.9, 2.7, 11.5, 2.6, "DELIVERY RUSH", "navy", "white", ry=-90, key="static")
    a.text(-4.46, 8.9, 2.7, 11.5, 2.6, "DELIVERY RUSH", "navy", "white", ry=90, key="static")
    a.box(0, 4.8, 10.35, 7.8, 6.8, 0.12, "lightgrey", "Metal"); a.box(0, 5.8, 10.45, 0.8, 0.25, 0.15, "charcoal")
    for s in (-1, 1):
        a.box(s * 3.3, 2.95, 10.4, 1.5, 0.55, 0.4, "neonred", "Neon", glow=True, name="BrakeLight")
        a.box(s * 2.6, 9.9, -9.0, 0.7, 0.3, 0.4, "neonamber", "Neon", glow=True); a.cyl(s * 4.0, 4.8, -4.8, 0.55, 6.2, "silver", "Metal")
    a.meta.update(length=21.1, back=10.4)
    # 11. Aurora: hypercar with a teardrop canopy and light blades
    a = vehicle("Aurora",
                body=[(-8.9, 1.2), (-8.6, 1.7), (-6.8, 2.6), (-5.4, 2.95), (-3.6, 2.6), (1.0, 2.75), (4.0, 3.3), (6.0, 3.45), (8.2, 3.0), (8.7, 2.5), (8.8, 1.7)],
                lower=[(-9.2, 0.7), (-8.7, 1.1), (8.5, 1.1), (8.9, 0.7)],
                cabin=[(-4.8, 2.5), (-1.8, 4.3), (-0.4, 4.6), (1.4, 4.5), (7.4, 3.1)], roof=(-1.6, 1.2, 4.55),
                W=8.1, wheel=3.1, track=7.1, front=-5.6, back=5.2, color="white", cabin_w=4.9, light_y=1.95, tail_y=2.5,
                rim="accent", clearance=0.62, cargo=(0, 4.8, 0.4), seat=(-1.2, 0.3, 0.3, 26), grille=False)
    a.box(0, 3.35, 5.0, 0.2, 1.7, 6.4, "charcoal", rx=7)
    a.box(0, 4.75, 8.2, 7.9, 0.22, 1.8, "charcoal", rx=-9)
    a.box(0, 2.62, 8.75, 6.6, 0.18, 0.4, "neonred", "Neon", glow=True, name="BrakeLight"); a.box(0, 1.5, -8.86, 5.4, 0.14, 0.4, "accent", "Neon", glow=True)
    for s in (-1, 1):
        a.box(s * 2.6, 3.1, 8.1, 0.22, 1.8, 0.9, "charcoal", rx=14); a.box(s * 4.05, 1.25, 0, 0.1, 0.14, 7.2, "accent", "Neon", glow=True)
        a.wedge(s * 3.75, 1.5, 2.4, 0.8, 1.4, 3.0, "charcoal"); a.box(s * 2.7, 0.75, -8.8, 2.6, 0.5, 0.5, "charcoal")
        a.cyl(s * 0.5, 1.7, 8.75, 0.7, 0.5, "silver", "Metal", axis="z")
    return VEHICLES
