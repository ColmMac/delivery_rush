"""The garage: every car described by its proportions. Lengths in studs (about 0.28 m); z runs nose (-) to tail (+)."""
from buggy import buggy
from extras import *

BASE = dict(
    W=7.2, zf=-8, zb=8, axles=(-5, 4.9), wheel=2.8, track=6.3, tyre_w=1.05, arch=0.26,
    # body: `top`, `low` and `plan` are (z, value) points joined by straight folds. `nose` and `tail` are how far the
    # front and back lean in at each height, from (0, sill) to (1, bonnet)
    plan=[(-8, 0.93), (-4, 1), (4, 1), (8, 0.92)], low=[(-8, 1.05), (-5, 0.9), (5, 0.9), (8, 1.15)], crown=0.05,
    nose=[(0, 0.3), (0.14, 0.06), (0.4, 0), (0.62, 0.02), (0.88, 0.2), (1, 0.34)], tail=[(0, 0.35), (0.14, 0.1), (0.42, 0), (0.66, 0.02), (0.9, 0.1), (1, 0.2)],
    corner_f=0.8, corner_b=0.6, chamfer=0.3, crease_low=0.4, shoulder=0.7, lean=0.05, tuck=0.1, bulge=(0.16, 0.2), wing_h=0.12, trim_h=0.28,
    lip="Paint", lip_w=0.2, lip_out=0.09, holes=[],
    # cabin
    roof=None, cab_base=2.8, cab_w=6.4, tumble=0.2, cab_front=0.03, cab_back=0.06, pillar_bevel=0.16, two_tone=None,
    belt=3.5, frame=0.12, glass_r=0.14, screen=True, rear_glass=True, windows=[], cowl=0.12, header=0.2, rear_header=0.22, a_pillar=0.1, c_pillar=0.14,
    seat=None, seat_back=1.7, seat_look="Interior#c23a34", load=False,
    head_lamps=[], tail_lamps=[], grilles=[], doors=[], handles="Chrome", hood_line=None, mirrors=None, mirror_mat="Trim", sill="Trim", exhausts=[], markers=None, plate=None, plate_out=0.0, extras=[],
    color="#d94f3d", accent="#20242c", rim="Five", rim_color="#d4d7dd", offroad=False, open=False, cargo=None, custom=None,
)
CARS = {}


def car(id, **kw):
    s = {**BASE, **kw}
    CARS[id] = s
    return s


def intake(w0, w1, y0, y1, r=0.18, **kw):
    """Lower/upper grille opening: half widths at the bottom and top."""
    return dict(shape=[(-w0, y0), (w0, y0), (w1, y1), (-w1, y1)], r=r, **kw)


def vent(x0, x1, y0, y1, slant=0.0, r=0.12, **kw):
    return dict(shape=[(x0, y0), (x1, y0 + slant), (x1, y1 + slant), (x0, y1)], r=r, mirror=True, **kw)


R = "round"
# 1 --------------------------------------------------------------------------------------------- starter
car("Hatchback", zf=-7.1, zb=6.9, W=7.0, axles=(-4.6, 4.5), wheel=2.7, track=6.1, color="#f0785f",
    top=[(-7.1, 2.9), (-6.0, 3.35), (-3.8, 3.75), (0, 3.95), (5, 4.05), (6.9, 3.9)], low=[(-7.1, 1.15), (-4.6, 0.95), (4.5, 0.95), (6.9, 1.2)],
    plan=[(-7.1, 0.94), (-4, 1), (4, 1), (6.9, 0.95)],
    roof=[(-4.6, 3.3), (-1.5, 5.85, 1.0), (1.2, 6.15, 1.5), (4.9, 5.85, 0.8), (6.5, 3.6)], cab_base=3.2, cab_w=6.4, belt=4.05, tumble=0.18,
    windows=[(None, 0.7), (0.95, None)],
    head_lamps=[(R, 2.2, 2.65, 0.5)], tail_lamps=[("slab", 2.35, 3.0, 2.55, 3.6, 0, 0.2)],
    grilles=[intake(1.9, 2.15, 1.35, 1.95, bars=1), intake(1.15, 1.25, 2.5, 2.75, 0.1, chrome=0.06)],
    doors=[(-2.6, 0.85, 1.35, 3.95), (0.85, 3.3, 1.6, 3.95)], hood_line=(-6.3, -3.4, 2.1, 2.5), mirrors=(-2.3, 4.15, 3.2), exhausts=[(1.9, 1.3, 0.16)],
    rim="Five", extras=[roof_lip(4.9, 0, 3.7)])

car("Bean", zf=-5.6, zb=5.6, W=6.4, axles=(-3.7, 3.7), wheel=2.5, track=5.5, color="#8fd0c0", accent="#f4f1e8",
    top=[(-5.6, 3.0), (-4.6, 3.6), (-3.0, 4.0), (0, 4.1), (4, 4.15), (5.6, 3.9)], low=[(-5.6, 1.1), (0, 0.95), (5.6, 1.2)],
    roof=[(-4.2, 3.5), (-1.9, 6.0, 1.3), (0.6, 6.5, 1.6), (3.4, 6.1, 1.3), (5.2, 3.7)], cab_base=3.3, cab_w=5.9, belt=4.2, tumble=0.17, two_tone=5.65,
    windows=[(None, 1.2), (1.45, None)],
    head_lamps=[(R, 2.05, 2.9, 0.62)], tail_lamps=[(R, 2.35, 3.2, 0.36)], grilles=[intake(1.0, 1.2, 1.45, 1.9, 0.2)],
    doors=[(-1.7, 1.5, 1.35, 4.05)], mirrors=(-1.7, 4.35, 2.9), rim="Steel", rim_color="#f4f1e8", handles="Chrome")

car("Crumpet", zf=-6.0, zb=5.9, W=6.4, axles=(-4.2, 4.1), wheel=2.4, track=5.6, color="#c2322f", accent="#f5f3ec",
    top=[(-6.0, 3.0), (-5.4, 3.35), (-2.8, 3.65), (0, 3.75), (5.9, 3.7)], low=[(-6.0, 1.15), (0, 0.95), (5.9, 1.2)], tuck=0.05,
    roof=[(-3.0, 3.3), (-1.7, 5.5, 0.5), (0.5, 5.75, 1.5), (4.3, 5.6, 0.5), (5.5, 3.4)], cab_base=3.1, cab_w=5.9, belt=3.85, tumble=0.14, two_tone=5.05,
    windows=[(None, 0.9), (1.1, None)], mirror_mat="Accent",
    head_lamps=[(R, 2.25, 2.7, 0.48)], tail_lamps=[("slab", 2.35, 2.8, 2.3, 3.2, 0, 0.16)], grilles=[dict(shape=[(-1.0, 2.05), (1.0, 2.05), (1.5, 2.95), (-1.5, 2.95)], r=0.3, chrome=0.1, bars=5)],
    doors=[(-2.0, 1.0, 1.3, 3.7)], hood_line=(-5.5, -2.9, 1.9, 2.1), mirrors=(-1.7, 4.0, 2.9), exhausts=[(0, 1.2, 0.17)], handles="Chrome",
    rim="Wire", extras=[stripes((-0.95, 0.95), 0.5, False, z1=-2.9), bumper(-6.0, 1.45, 5.9, 0.34, 0.4), bumper(5.9, 1.5, 5.9, 0.34, 0.4)])

car("DeliveryVan", zf=-8.5, zb=8.5, W=7.6, axles=(-5.7, 5.3), wheel=2.9, track=6.7, color="#f1f1ec", accent="#19c37d",
    top=[(-8.5, 3.2), (-7.4, 3.9), (-5.8, 4.4), (-4, 4.6), (8.5, 4.6)], low=[(-8.5, 1.2), (0, 1.0), (8.5, 1.25)], tuck=0.06, lean=0.01,
    roof=[(-6.6, 4.0), (-3.7, 7.9, 1.2), (-1.0, 8.75, 1.8), (7.3, 8.85, 0.7), (8.12, 4.0, 0.2)], cab_base=3.8, cab_w=7.5, belt=4.95, tumble=0.09,
    windows=[(None, -1.0)],
    head_lamps=[("slab", 2.2, 3.25, 2.75, 3.6, 0.1, 0.25)], tail_lamps=[("slab", 3.15, 3.5, 2.6, 4.2, 0, 0.12)],
    grilles=[intake(1.7, 1.6, 2.5, 3.3, 0.2, bars=3, bar_mat="Trim", chrome=0.06), intake(2.3, 2.4, 1.4, 2.0, 0.2)],
    doors=[(-3.6, -0.6, 1.4, 4.5), (0.2, 4.0, 1.4, 4.5)], hood_line=(-7.9, -6.2, 2.2, 2.6), mirrors=(-3.6, 5.2, 3.6), mirror_mat="Trim",
    rim="Steel", chamfer=0.12, corner_b=0.2, corner_f=1.0, load=True, cab_back=0.0,
    extras=[cab_stripe(5.15, 5.55, -0.2, 7.2), van_sign("DELIVERIES", 3.5, 6.55, 0.74), rails(-1.6, 7.0, 2.9, "Trim"), flaps(), sign("PARCELS", -2.2, 2.9)])

car("Fielder", zf=-7.9, zb=8.3, W=7.1, axles=(-5.0, 4.9), wheel=2.75, track=6.25, color="#4f7f63",
    top=[(-7.9, 2.7), (-7.0, 3.1), (-4.2, 3.55), (0, 3.8), (8.3, 3.85)], low=[(-7.9, 1.1), (0, 0.95), (8.3, 1.2)],
    roof=[(-4.3, 3.3), (-1.2, 5.5, 1.0), (1.2, 5.8, 1.5), (6.6, 5.6, 0.8), (8.0, 3.5)], cab_base=3.1, cab_w=6.4, belt=3.95, tumble=0.18,
    windows=[(None, 0.7), (0.95, 3.6), (3.85, None)],
    head_lamps=[("slab", 1.9, 3.1, 2.35, 2.85, 0.1, 0.2)], tail_lamps=[("slab", 2.55, 3.15, 2.3, 3.7, 0, 0.16)], grilles=[intake(1.35, 1.5, 2.15, 2.75, 0.18, bars=3, chrome=0.07), intake(2.2, 2.3, 1.25, 1.75)],
    doors=[(-2.6, 0.8, 1.3, 3.8), (0.8, 3.6, 1.5, 3.8)], hood_line=(-7.0, -3.6, 2.0, 2.5), mirrors=(-2.3, 4.0, 3.2), exhausts=[(2.0, 1.3, 0.17)],
    rim="Multi", extras=[rails(-0.6, 6.4, 2.45), cladding(0.4), roof_box(2.4, 3.2, 0.9, 5.2)])

car("Mule", cargo=(0, 2.55, 5.3), zf=-8.3, zb=8.5, W=7.4, axles=(-5.4, 5.0), wheel=3.1, track=6.5, color="#d9a441", offroad=True,
    top=[(-8.3, 3.4), (-7.6, 3.9), (-4.2, 4.2), (0, 4.35), (8.5, 4.35)], low=[(-8.3, 1.6), (0, 1.35), (8.5, 1.6)], tuck=0.06, lean=0.02,
    roof=[(-4.2, 3.9), (-2.1, 6.4, 0.7), (-0.4, 6.7, 1.2), (1.8, 6.6, 0.5), (2.3, 3.9)], cab_base=3.7, cab_w=6.6, belt=4.55, tumble=0.15,
    windows=[(None, None)], holes=[((-3.05, 2.4, 2.7), (3.05, 9, 8.05))],
    head_lamps=[("slab", 2.35, 3.3, 2.7, 3.4, 0, 0.14)], tail_lamps=[("slab", 3.05, 3.45, 2.4, 3.7, 0, 0.1)], grilles=[intake(2.0, 2.0, 2.55, 3.45, 0.16, bars=2, chrome=0.1), intake(2.0, 2.1, 1.8, 2.2, 0.12)],
    doors=[(-2.6, 1.6, 1.75, 4.25)], hood_line=(-7.6, -3.8, 2.4, 2.7), mirrors=(-2.4, 4.7, 3.4), mirror_mat="Trim", lip="Trim", lip_out=0.12, lip_w=0.24,
    rim="Rugged", rim_color="#9aa0a8", extras=[bed(2.7, 8.05, 6.1, 4.35, 2.4), bumper(-8.4, 1.9, 7.0, 0.5, 0.5, "Trim"), bumper(8.55, 1.9, 7.0, 0.45, 0.5, "Trim")])

car("Civet", zf=-7.7, zb=7.7, W=7.0, axles=(-4.9, 4.7), wheel=2.65, track=6.15, color="#e6e2d6",
    top=[(-7.7, 2.6), (-6.8, 3.0), (-4.0, 3.45), (0, 3.7), (5, 3.8), (7.7, 3.65)], low=[(-7.7, 1.05), (0, 0.9), (7.7, 1.15)],
    roof=[(-4.0, 3.2), (-0.9, 5.4, 1.0), (1.2, 5.65, 1.6), (3.5, 5.4, 0.9), (6.0, 3.5)], cab_base=3.0, cab_w=6.3, belt=3.85, tumble=0.2,
    windows=[(None, 0.85), (1.1, None)],
    head_lamps=[("slab", 1.8, 3.0, 2.25, 2.75, 0.14, 0.22)], tail_lamps=[("slab", 1.9, 3.1, 2.75, 3.3, 0.06, 0.2)], grilles=[intake(1.2, 1.35, 2.1, 2.45, 0.14, chrome=0.06), intake(1.9, 2.1, 1.2, 1.7)],
    doors=[(-2.6, 0.95, 1.25, 3.7), (0.95, 3.5, 1.5, 3.72)], hood_line=(-6.7, -3.5, 2.0, 2.4), mirrors=(-2.3, 3.9, 3.1), exhausts=[(1.9, 1.25, 0.16)], rim="Five")

car("PipGTi", zf=-7.2, zb=6.9, W=7.3, axles=(-4.6, 4.5), wheel=2.85, track=6.4, tyre_w=1.15, color="#d62f2f",
    top=[(-7.2, 2.8), (-6.1, 3.25), (-3.8, 3.65), (0, 3.85), (5, 3.95), (6.9, 3.8)], low=[(-7.2, 0.85), (0, 0.75), (6.9, 1.0)], bulge=(0.26, 0.3),
    roof=[(-4.6, 3.2), (-1.5, 5.6, 1.0), (1.2, 5.88, 1.5), (4.9, 5.55, 0.8), (6.5, 3.5)], cab_base=3.1, cab_w=6.4, belt=3.95, tumble=0.19,
    windows=[(None, 0.7), (0.95, None)],
    head_lamps=[("blade", 1.75, 3.1, 2.3, 2.85, 0.14, 0.18)], tail_lamps=[("slab", 1.9, 3.1, 2.95, 3.45, 0.05, 0.16)], grilles=[intake(1.35, 1.5, 2.25, 2.65, 0.1, chrome=0.07), intake(1.6, 1.9, 1.1, 1.85, 0.2, bars=2, bar_mat="Paint"), vent(2.25, 3.05, 1.15, 1.8), dict(view="back", **intake(2.4, 2.1, 1.05, 1.5, 0.15))],
    doors=[(-2.6, 0.95, 1.2, 3.85)], hood_line=(-6.4, -3.4, 2.1, 2.5), mirrors=(-2.3, 4.05, 3.2), mirror_mat="Trim", exhausts=[(1.75, 1.2, 0.24)],
    rim="Twin", rim_color="#30343c", extras=[roof_lip(4.9, 0, 3.8, "Trim", 0.16), splitter(-7.2, 0.8, 5.6)])

car("Trekka", zf=-7.4, zb=7.3, W=7.2, axles=(-4.8, 4.7), wheel=3.2, track=6.3, tyre_w=1.3, color="#ffc21f", accent="#23262d", offroad=True, open=True, custom=buggy,
    top=[(-7.4, 2.5), (-3, 3.4), (3, 3.2), (7.3, 3.0)], low=[(-7.4, 1.5), (0, 1.35), (7.3, 1.5)], seat=(1.1, 1.85, 0.8, 12), seat_look="Interior#23262d", rim="Rugged", rim_color="#d9dce2")

car("Wanderer", zf=-7.9, zb=7.9, W=7.3, axles=(-4.9, 4.9), wheel=2.7, track=6.3, color="#3fa7a3", accent="#f6f0df",
    top=[(-7.9, 3.7), (-7.3, 4.1), (-5, 4.25), (7.9, 4.25)], low=[(-7.9, 1.25), (0, 1.05), (7.9, 1.25)], tuck=0.0, lean=0.02,
    roof=[(-7.55, 3.9), (-6.5, 7.2, 1.0), (-4.0, 8.0, 1.6), (5.6, 8.0, 1.4), (7.3, 7.0, 1.0), (7.75, 3.9)], cab_base=3.8, cab_w=7.15, belt=4.75, tumble=0.12, two_tone=4.45, frame=0.2,
    windows=[(None, -2.6), (-2.2, 0.4), (0.8, 3.4), (3.8, None)],
    head_lamps=[(R, 2.35, 2.9, 0.55)], tail_lamps=[("slab", 2.55, 3.0, 2.4, 3.4, 0, 0.22)], grilles=[],
    doors=[(-5.0, -2.3, 1.5, 4.2), (0.2, 3.6, 1.5, 4.2)], mirrors=(-5.6, 5.0, 3.5), mirror_mat="Chrome", handles="Chrome", rim="Steel", rim_color="#f6f0df",
    extras=[bumper(-8.05, 1.55, 6.9, 0.4, 0.4), bumper(8.0, 1.55, 6.9, 0.4, 0.4), rack(-2.4, 5.0, 5.0, "Trim", True)])

car("BlackCab", zf=-7.9, zb=7.8, W=7.2, axles=(-5.0, 4.9), wheel=2.75, track=6.3, color="#15171c",
    top=[(-7.9, 3.3), (-7.0, 3.7), (-3.8, 4.0), (0, 4.1), (5, 4.1), (7.8, 3.9)], low=[(-7.9, 1.2), (0, 1.0), (7.8, 1.2)], tuck=0.05,
    roof=[(-3.9, 3.6), (-2.2, 6.4, 1.0), (0.4, 6.9, 1.6), (4.6, 6.6, 1.2), (6.6, 3.7)], cab_base=3.4, cab_w=6.5, belt=4.3, tumble=0.15,
    windows=[(None, 0.3), (0.6, 3.2), (3.5, None)],
    head_lamps=[(R, 2.35, 2.75, 0.5)], tail_lamps=[("slab", 2.6, 3.05, 2.3, 3.3, 0, 0.14)], grilles=[dict(shape=[(-1.05, 1.85), (1.05, 1.85), (1.15, 3.25), (-1.15, 3.25)], r=0.25, chrome=0.12, uprights=7), intake(2.0, 2.1, 1.35, 1.65, 0.1)],
    doors=[(-2.5, 0.45, 1.35, 4.0), (0.45, 3.4, 1.5, 4.0)], hood_line=(-7.0, -3.4, 1.6, 2.1), mirrors=(-2.3, 4.45, 3.2), handles="Chrome", rim="Steel",
    extras=[sign("TAXI", -0.9), bumper(-8.0, 1.5, 6.6, 0.36, 0.36), bumper(7.9, 1.5, 6.6, 0.36, 0.36)])

car("SportsSedan", zf=-8.2, zb=8.2, W=7.2, axles=(-5.2, 4.9), wheel=2.85, track=6.35, color="#2f6bd8",
    top=[(-8.2, 2.5), (-7.2, 2.95), (-4.2, 3.4), (0, 3.65), (5, 3.75), (7.6, 3.7), (8.2, 3.5)], low=[(-8.2, 0.95), (-5, 0.85), (5, 0.85), (8.2, 1.1)],
    roof=[(-4.0, 3.1), (-0.8, 5.1, 1.1), (1.2, 5.38, 1.8), (3.6, 5.05, 1.2), (6.7, 3.4)], cab_base=2.9, cab_w=6.2, belt=3.72, tumble=0.24,
    windows=[(None, 0.95), (1.15, None)],
    head_lamps=[("blade", 1.75, 3.15, 2.2, 2.75, 0.12, 0.14)], tail_lamps=[("slab", 1.6, 3.2, 2.85, 3.25, 0.05, 0.14)],
    grilles=[intake(1.25, 1.45, 1.95, 2.6, 0.2, bars=4, bar_mat="Trim", chrome=0.07), intake(1.6, 1.9, 1.15, 1.65, 0.15), vent(2.2, 3.0, 1.2, 1.75), dict(view="back", **intake(2.2, 2.0, 1.15, 1.55, 0.15))],
    doors=[(-2.5, 1.05, 1.2, 3.65), (1.05, 3.7, 1.5, 3.68)], hood_line=(-7.0, -3.4, 2.0, 2.5), mirrors=(-2.2, 3.8, 3.15), exhausts=[(2.1, 1.25, 0.2)], rim="Twin", extras=[tail_lip(8.1, 0, 5.2)])

car("Ladybird", zf=-6.8, zb=6.9, W=6.7, axles=(-4.3, 4.2), wheel=2.6, track=5.9, color="#7fb4d8",
    top=[(-6.8, 2.6), (-5.6, 3.3), (-3.6, 3.75), (0, 3.95), (4, 3.95), (6.0, 3.3), (6.9, 2.5)], low=[(-6.8, 1.2), (0, 1.0), (6.9, 1.2)], plan=[(-6.8, 0.7), (-4.3, 0.96), (0, 0.93), (4.2, 1), (6.9, 0.72)],
    bulge=(0.34, 0.4), tuck=0.1,
    roof=[(-3.4, 3.4), (-1.9, 5.5, 1.0), (0.3, 6.1, 1.8), (3.0, 5.5, 1.8), (6.3, 2.9)], cab_base=3.0, cab_w=5.6, belt=4.0, tumble=0.18,
    windows=[(None, 0.7), (0.95, None)],
    head_lamps=[(R, 2.2, 2.75, 0.52)], tail_lamps=[(R, 2.2, 2.6, 0.32)], doors=[(-2.1, 1.1, 1.35, 3.85)], hood_line=(-6.1, -3.0, 1.2, 1.8), mirrors=(-1.8, 4.1, 2.9), mirror_mat="Chrome", handles="Chrome", rim="Steel", rim_color="#f1ede2",
    extras=[bumper(-6.9, 1.5, 5.4, 0.3, 0.34), bumper(7.0, 1.5, 5.4, 0.3, 0.34)])

car("Marlin", zf=-8.0, zb=8.0, W=7.2, axles=(-5.1, 4.8), wheel=2.85, track=6.35, color="#1f9e93",
    top=[(-8.0, 2.35), (-7.0, 2.85), (-4.2, 3.3), (0, 3.55), (5, 3.7), (8.0, 3.5)], low=[(-8.0, 0.9), (0, 0.8), (8.0, 1.05)],
    roof=[(-3.9, 3.0), (-0.6, 4.95, 1.2), (1.2, 5.2, 1.8), (3.0, 5.0, 1.6), (7.2, 3.5)], cab_base=2.8, cab_w=6.0, belt=3.65, tumble=0.26,
    windows=[(None, 1.5), (1.75, None)],
    head_lamps=[("slab", 1.8, 3.1, 2.1, 2.5, 0.2, 0.16)], tail_lamps=[("bar", 2.9, 3.05, 0.2)], grilles=[intake(1.5, 1.7, 1.2, 1.9, 0.2, bars=2, bar_mat="Trim"), vent(2.3, 3.0, 1.2, 1.7)],
    doors=[(-2.5, 1.6, 1.15, 3.55)], hood_line=(-6.9, -3.3, 2.0, 2.4), mirrors=(-2.1, 3.7, 3.1), exhausts=[(1.9, 1.2, 0.2)], rim="Multi", extras=[tail_lip(7.9, 0, 5.0)])

car("Ridgeback", zf=-7.4, zb=7.2, W=7.3, axles=(-4.9, 4.7), wheel=3.5, track=6.5, tyre_w=1.25, color="#6f7f4e", accent="#f2efe4", offroad=True,
    top=[(-7.4, 4.35), (-6.9, 4.6), (-3.4, 4.75), (7.2, 4.8)], low=[(-7.4, 2.0), (0, 1.75), (7.2, 2.0)], tuck=0.0, lean=0.01, bulge=(0.05, 0.05),
    roof=[(-3.3, 4.4), (-2.5, 7.4, 0.35), (0, 7.6, 1.0), (6.5, 7.55, 0.35), (6.95, 4.4)], cab_base=4.3, cab_w=6.8, belt=5.15, tumble=0.07, two_tone=7.0,
    windows=[(None, 0.3), (0.6, 3.3), (3.6, None)],
    head_lamps=[(R, 2.2, 3.65, 0.5)], tail_lamps=[("slab", 3.0, 3.35, 3.2, 4.1, 0, 0.08)], grilles=[dict(shape=[(-2.9, 3.0), (2.9, 3.0), (2.9, 4.2), (-2.9, 4.2)], r=0.2), dict(shape=[(-1.35, 3.15), (1.35, 3.15), (1.35, 4.05), (-1.35, 4.05)], r=0.12, bars=4)],
    doors=[(-2.5, 0.45, 2.1, 4.75), (0.45, 3.0, 2.1, 4.75)], hood_line=(-7.0, -3.4, 2.5, 2.6), mirrors=(-2.6, 5.3, 3.4), mirror_mat="Trim", lip="Trim", lip_w=0.4, lip_out=0.3, rim="Rugged", rim_color="#d8d4c8",
    extras=[bumper(-7.6, 2.35, 7.0, 0.5, 0.6, "Trim"), bumper(7.4, 2.3, 7.0, 0.45, 0.5, "Trim"), spare(7.15, 4.6, 1.45), rack(-1.6, 5.9, 5.6, "Trim", True), light_bar(-2.0, 4.6, 4)])

car("Breeze", seat=(1.37, 1.75, 0.7, 6), cargo=(0, 3.35, 4.7), zf=-7.0, zb=7.0, W=6.9, axles=(-4.6, 4.4), wheel=2.6, track=6.1, color="#e8453c", accent="#7a4a2b", open=True,
    top=[(-7.0, 2.4), (-6.0, 2.9), (-3.6, 3.3), (0, 3.4), (4.5, 3.4), (7.0, 3.05)], low=[(-7.0, 0.95), (0, 0.85), (7.0, 1.05)], plan=[(-7.0, 0.88), (-4, 1), (4, 1), (7.0, 0.88)], bulge=(0.24, 0.28),
    holes=[((-2.75, 1.3, -2.0), (2.75, 9, 2.7))], head_lamps=[(R, 2.1, 2.4, 0.44)], tail_lamps=[(R, 2.35, 2.5, 0.28), (R, 1.7, 2.5, 0.28)], grilles=[dict(shape=ellipse(0, 1.7, 1.5, 0.36), r=0, chrome=0.08, bars=1)],
    doors=[(-1.9, 1.9, 1.2, 3.2)], hood_line=(-6.1, -2.9, 1.6, 2.1), mirrors=(-1.9, 3.55, 3.0), mirror_mat="Chrome", handles="Chrome", exhausts=[(1.7, 1.15, 0.18)], rim="Wire",
    extras=[cockpit(-2.0, 2.7, 5.5, 1.3, 0.6, 2.1, -2.3, 3.3, 1.35)])

car("GravelRS", zf=-7.7, zb=7.6, W=7.4, axles=(-4.9, 4.7), wheel=2.95, track=6.5, tyre_w=1.15, color="#2456b8", accent="#ffd23f",
    top=[(-7.7, 2.6), (-6.8, 3.05), (-4.0, 3.5), (0, 3.75), (5, 3.85), (7.6, 3.75)], low=[(-7.7, 0.95), (0, 0.9), (7.6, 1.1)], bulge=(0.34, 0.36),
    roof=[(-4.0, 3.2), (-0.9, 5.35, 0.9), (1.2, 5.6, 1.6), (3.6, 5.35, 0.8), (5.9, 3.5)], cab_base=3.0, cab_w=6.3, belt=3.9, tumble=0.2,
    windows=[(None, 0.85), (1.1, None)],
    head_lamps=[("slab", 1.8, 3.05, 2.25, 2.8, 0.12, 0.2)], tail_lamps=[("slab", 2.0, 3.15, 2.75, 3.35, 0.05, 0.16)], grilles=[intake(1.2, 1.35, 2.1, 2.55, 0.14), intake(2.0, 2.2, 1.1, 1.8, 0.2, bars=2, bar_mat="Trim")],
    doors=[(-2.6, 0.95, 1.2, 3.75), (0.95, 3.5, 1.5, 3.78)], hood_line=(-6.7, -3.5, 2.0, 2.4), mirrors=(-2.3, 4.0, 3.15), exhausts=[(2.1, 1.25, 0.26)], rim="Multi", rim_color="#ffd23f",
    extras=[scoop(-4.8, 1.9, 0.45, 1.6), wing(7.0, 5.15, 6.6, 1.2, 2.3), side_stripe(1.35, 2.05, -3.0, 2.8, slant=0.5), light_bar(-7.75, 3.6, 4, 2.55), scoop(-0.1, 0.01, 0.01, 0.01)][:-1])

car("Bruiser", zf=-8.7, zb=8.4, W=7.6, axles=(-5.6, 4.9), wheel=3.0, track=6.6, tyre_w=1.25, color="#e0672a", accent="#15171c",
    top=[(-8.7, 3.1), (-8.1, 3.4), (-3.6, 3.75), (0, 3.85), (5, 3.95), (8.4, 3.7)], low=[(-8.7, 1.1), (0, 0.95), (8.4, 1.2)], bulge=(0.16, 0.36), tuck=0.12,
    roof=[(-2.9, 3.4), (-0.4, 5.25, 0.9), (1.6, 5.5, 1.5), (3.4, 5.2, 1.2), (7.0, 3.6)], cab_base=3.2, cab_w=6.4, belt=4.0, tumble=0.24,
    windows=[(None, 1.9), (2.15, None)],
    head_lamps=[(R, 2.55, 2.6, 0.42)], tail_lamps=[("slab", 1.2, 3.1, 2.75, 3.2, 0, 0.1)], grilles=[dict(shape=[(-3.15, 2.1), (3.15, 2.1), (3.2, 3.05), (-3.2, 3.05)], r=0.15, chrome=0.09, bars=4, bar_mat="Trim"), intake(2.4, 2.4, 1.25, 1.6, 0.1)],
    doors=[(-2.0, 2.0, 1.3, 3.85)], hood_line=(-8.0, -2.7, 2.5, 2.7), mirrors=(-1.6, 4.0, 3.3), mirror_mat="Chrome", handles="Chrome", exhausts=[(2.2, 1.2, 0.22)], rim="Dish", rim_color="#d8dade",
    extras=[stripes((-0.85, 0.85), 0.9), scoop(-5.0, 1.8, 0.5, 2.2), bumper(-8.75, 1.75, 7.2, 0.32, 0.36), bumper(8.5, 1.8, 7.2, 0.32, 0.36), tail_lip(8.3, 0, 5.8)])

car("Summit", zf=-8.5, zb=8.4, W=7.8, axles=(-5.5, 5.2), wheel=3.3, track=6.85, tyre_w=1.2, color="#2b3550",
    top=[(-8.5, 3.9), (-7.7, 4.3), (-4.2, 4.65), (0, 4.8), (8.4, 4.8)], low=[(-8.5, 1.5), (0, 1.35), (8.4, 1.55)],
    roof=[(-4.6, 4.2), (-1.9, 7.0, 0.8), (0.6, 7.3, 1.5), (6.6, 7.15, 0.7), (8.0, 4.4)], cab_base=4.1, cab_w=7.1, belt=4.98, tumble=0.14,
    windows=[(None, 0.5), (0.75, 3.8), (4.05, None)],
    head_lamps=[("blade", 2.1, 3.4, 3.4, 4.0, 0.05, 0.14)], tail_lamps=[("slab", 2.9, 3.5, 3.1, 4.6, 0, 0.14)], grilles=[intake(1.75, 1.85, 2.75, 3.95, 0.18, bars=4, chrome=0.12), intake(2.6, 2.7, 1.7, 2.3, 0.18)],
    doors=[(-2.7, 0.6, 1.75, 4.7), (0.6, 3.6, 1.9, 4.7)], hood_line=(-7.6, -3.9, 2.3, 2.6), mirrors=(-2.5, 5.1, 3.6), handles="Chrome", exhausts=[(2.4, 1.6, 0.22)], rim="Turbine",
    extras=[rails(-0.8, 6.4, 2.75), side_stripe(1.75, 1.88, -3.4, 3.0, "Chrome"), skid(-8.4, 1.6, 3.4), roof_lip(6.6, 0, 4.4)])

car("Regent", zf=-9.3, zb=9.2, W=7.7, axles=(-6.0, 5.6), wheel=3.05, track=6.8, color="#5a1f33", accent="#cfc6b4",
    top=[(-9.3, 3.3), (-8.6, 3.55), (-4.4, 3.85), (0, 4.0), (5.5, 4.05), (9.2, 3.7)], low=[(-9.3, 1.1), (0, 0.95), (9.2, 1.2)], tuck=0.06,
    roof=[(-4.1, 3.5), (-1.2, 5.7, 1.1), (1.4, 6.0, 1.8), (4.4, 5.75, 1.2), (7.4, 3.8)], cab_base=3.3, cab_w=6.7, belt=4.15, tumble=0.18, two_tone=5.35,
    windows=[(None, 0.9), (1.15, 4.3), (4.5, None)],
    head_lamps=[("slab", 2.15, 3.2, 2.55, 3.1, 0.02, 0.18)], tail_lamps=[("slab", 2.5, 3.2, 2.5, 3.4, 0, 0.12)], grilles=[dict(shape=[(-1.25, 1.75), (1.25, 1.75), (1.25, 3.3), (-1.25, 3.3)], r=0.1, chrome=0.16, uprights=9), intake(2.6, 2.6, 1.25, 1.55, 0.1, chrome=0.05)],
    doors=[(-2.8, 1.0, 1.3, 3.95), (1.0, 4.2, 1.4, 3.95)], hood_line=(-8.6, -3.6, 1.7, 2.4), mirrors=(-2.4, 4.3, 3.4), mirror_mat="Chrome", handles="Chrome", exhausts=[(2.4, 1.3, 0.24)], rim="Disc",
    extras=[side_stripe(1.5, 1.62, -4.0, 3.6, "Chrome"), side_stripe(3.35, 3.42, -8.0, 8.0, "Chrome")])

car("Performance", zf=-8.2, zb=8.1, W=7.5, axles=(-5.2, 4.9), wheel=2.9, track=6.6, tyre_w=1.2, color="#f2c230", accent="#15171c",
    top=[(-8.2, 2.15), (-7.2, 2.65), (-4.6, 3.15), (-2, 3.3), (2, 3.45), (5, 3.8), (7.4, 3.65), (8.1, 3.4)], low=[(-8.2, 0.8), (0, 0.75), (8.1, 1.0)], bulge=(0.24, 0.36), tuck=0.2,
    roof=[(-3.8, 2.8), (-0.5, 4.75, 1.2), (1.1, 5.0, 1.6), (3.0, 4.75, 1.6), (7.0, 3.4)], cab_base=2.7, cab_w=5.8, belt=3.5, tumble=0.28,
    windows=[(None, 1.9), (2.15, None)],
    head_lamps=[("blade", 1.8, 3.2, 2.0, 2.5, 0.25, 0.14)], tail_lamps=[(R, 2.6, 2.8, 0.34), (R, 1.75, 2.8, 0.34)], grilles=[intake(1.5, 1.8, 1.05, 1.75, 0.18, bars=2, bar_mat="Trim"), vent(2.2, 3.15, 1.05, 1.65, 0.05), dict(view="back", **intake(2.6, 2.3, 1.1, 1.6, 0.15)), dict(view="top", shape=[(0.9, -6.0), (1.5, -6.0), (1.7, -4.8), (1.1, -4.8)], r=0.12, mirror=True)],
    doors=[(-2.5, 1.7, 1.1, 3.35)], hood_line=(-7.0, -3.3, 2.0, 2.4), mirrors=(-2.1, 3.55, 3.0), mirror_mat="Trim", exhausts=[(1.7, 1.2, 0.26)], rim="Five", rim_color="#23262d",
    extras=[stripes((0,), 1.5), wing(7.3, 4.7, 6.7, 1.2, 2.4), splitter(-8.1, 0.78, 6.4), diffuser(7.9, 0.95, 4.4)])

car("Kaido", zf=-8.1, zb=7.9, W=7.5, axles=(-5.2, 4.7), wheel=2.85, track=6.7, tyre_w=1.2, color="#f3f4f6", accent="#e0397a",
    top=[(-8.1, 2.2), (-7.2, 2.7), (-4.2, 3.2), (0, 3.45), (5, 3.65), (7.9, 3.5)], low=[(-8.1, 0.65), (0, 0.6), (7.9, 0.8)], bulge=(0.36, 0.42), tuck=0.16,
    roof=[(-3.6, 2.9), (-0.5, 4.75, 1.0), (1.2, 4.98, 1.5), (3.0, 4.75, 1.2), (6.4, 3.4)], cab_base=2.8, cab_w=6.0, belt=3.6, tumble=0.25,
    windows=[(None, 1.6), (1.85, None)],
    head_lamps=[("slab", 1.9, 3.1, 2.1, 2.45, 0.1, 0.1)], tail_lamps=[(R, 2.7, 2.75, 0.32), (R, 1.95, 2.75, 0.32)], grilles=[intake(2.0, 2.2, 0.95, 1.7, 0.2, bars=1, bar_mat="Trim"), dict(view="back", **intake(2.6, 2.3, 0.95, 1.4, 0.15))],
    doors=[(-2.4, 1.65, 0.95, 3.5)], hood_line=(-7.1, -3.1, 2.0, 2.4), mirrors=(-2.0, 3.65, 3.1), exhausts=[(2.1, 1.15, 0.3)], rim="Dish", rim_color="#e0397a",
    extras=[wing(7.2, 5.0, 7.0, 1.3, 2.2), splitter(-8.05, 0.62, 6.8), side_stripe(1.1, 2.5, -1.8, 1.6, slant=1.4), flares(0.22, "Paint"), diffuser(7.7, 0.8, 4.4)])

car("Corsetta", zf=-8.4, zb=8.0, W=7.1, axles=(-5.3, 4.6), wheel=2.75, track=6.3, color="#a81e2c", accent="#efe9da",
    top=[(-8.4, 2.3), (-7.0, 2.9), (-3.6, 3.35), (0, 3.45), (4.6, 3.75), (6.6, 3.45), (8.0, 2.8)], low=[(-8.4, 1.05), (0, 0.9), (8.0, 1.1)], plan=[(-8.4, 0.78), (-5, 1), (0, 0.94), (4.6, 1), (8.0, 0.78)],
    bulge=(0.26, 0.4), tuck=0.16,
    roof=[(-2.6, 3.0), (-0.3, 4.85, 1.1), (1.2, 5.1, 1.5), (2.9, 4.8, 1.5), (6.4, 3.2)], cab_base=2.8, cab_w=5.6, belt=3.55, tumble=0.27,
    windows=[(None, 1.8), (2.0, None)],
    head_lamps=[(R, 2.25, 2.45, 0.46)], tail_lamps=[(R, 2.1, 2.3, 0.28)], grilles=[dict(shape=ellipse(0, 1.75, 1.45, 0.45), r=0, chrome=0.1, bars=3), dict(view="side", shape=[(-3.0, 2.0), (-2.4, 1.9), (-2.3, 2.6), (-2.9, 2.6)], r=0.1, mirror=True)],
    doors=[(-1.9, 1.7, 1.2, 3.35)], hood_line=(-7.4, -2.4, 1.5, 2.0), mirrors=(-1.5, 3.65, 2.95), mirror_mat="Chrome", handles="Chrome", exhausts=[(1.3, 1.15, 0.17), (1.8, 1.15, 0.17)], rim="Wire",
    extras=[scoop(-5.2, 1.0, 0.36, 2.2), stripes((0,), 0.8)])

car("Belfin", zf=-9.3, zb=9.6, W=7.8, axles=(-5.8, 5.3), wheel=2.9, track=6.7, color="#ef9db4", accent="#fbf7ee",
    top=[(-9.3, 3.2), (-8.4, 3.5), (-4, 3.75), (0, 3.85), (6, 3.8), (9.6, 3.5)], low=[(-9.3, 1.2), (0, 1.0), (9.6, 1.25)], tuck=0.05,
    roof=[(-3.0, 3.4), (-1.0, 5.4, 0.9), (1.4, 5.65, 1.8), (4.0, 5.4, 1.0), (6.0, 3.6)], cab_base=3.2, cab_w=6.6, belt=4.0, tumble=0.2, two_tone=5.0,
    windows=[(None, 1.0), (1.25, None)],
    head_lamps=[(R, 3.0, 2.75, 0.36), (R, 2.25, 2.75, 0.36)], tail_lamps=[], grilles=[dict(shape=[(-2.6, 1.75), (2.6, 1.75), (1.7, 2.6), (-1.7, 2.6)], r=0.2, chrome=0.1, bars=2, uprights=9)],
    doors=[(-2.4, 1.2, 1.4, 3.85), (1.2, 4.0, 1.5, 3.85)], hood_line=(-8.2, -2.8, 2.3, 2.6), mirrors=(-1.7, 4.15, 3.3), mirror_mat="Chrome", handles="Chrome", rim="Steel", rim_color="#fbf7ee",
    extras=[fins(3.0, 9.5, 3.1, 1.35), side_stripe(1.7, 2.5, -1.5, 8.6, slant=0.6), side_stripe(2.5, 2.58, -8.4, 8.9, "Chrome"), bumper(-9.4, 1.55, 7.6, 0.46, 0.46), bumper(9.65, 1.6, 7.6, 0.46, 0.46)])

car("VoltEV", zf=-7.9, zb=7.9, W=7.4, axles=(-5.1, 5.0), wheel=3.0, track=6.55, color="#dfe5ea", accent="#19c37d",
    top=[(-7.9, 2.5), (-6.9, 3.05), (-4.4, 3.55), (0, 3.8), (5, 3.95), (7.9, 3.75)], low=[(-7.9, 0.85), (0, 0.8), (7.9, 1.0)], tuck=0.2,
    roof=[(-5.0, 3.1), (-1.6, 5.2, 1.6), (0.6, 5.55, 1.8), (3.0, 5.25, 1.8), (7.4, 3.6)], cab_base=2.9, cab_w=6.2, belt=3.9, tumble=0.25,
    windows=[(None, 1.0), (1.2, None)],
    head_lamps=[("bar", 3.0, 2.75, 0.1), ("slab", 2.2, 3.15, 2.0, 2.4, 0.12, 0.16)], tail_lamps=[("bar", 3.2, 3.25, 0.13)], grilles=[intake(2.2, 2.4, 1.05, 1.4, 0.14), dict(view="back", **intake(2.5, 2.2, 1.05, 1.5, 0.15))],
    doors=[(-2.8, 1.05, 1.1, 3.75), (1.05, 3.8, 1.4, 3.8)], hood_line=(-6.8, -3.9, 2.1, 2.5), mirrors=(-2.6, 3.95, 3.15), mirror_mat="Trim", handles=None, rim="Turbine", rim_color="#7f8894",
    extras=[glow_strip("side", [(-3.2, 1.12), (3.1, 1.12)]), tail_lip(7.8, 0, 5.4, "Trim")])

car("Ion", zf=-8.6, zb=8.5, W=7.6, axles=(-5.6, 5.3), wheel=3.1, track=6.75, tyre_w=1.15, color="#22314f",
    top=[(-8.6, 2.2), (-7.4, 2.85), (-4.6, 3.35), (0, 3.6), (5, 3.8), (8.5, 3.7)], low=[(-8.6, 0.8), (0, 0.7), (8.5, 0.95)], bulge=(0.24, 0.32), tuck=0.22,
    roof=[(-5.0, 2.9), (-1.2, 4.95, 1.6), (1.2, 5.2, 1.8), (3.8, 4.9, 1.8), (8.0, 3.5)], cab_base=2.7, cab_w=6.2, belt=3.7, tumble=0.27,
    windows=[(None, 1.1), (1.3, None)],
    head_lamps=[("blade", 1.9, 3.3, 2.0, 2.45, 0.22, 0.14)], tail_lamps=[("bar", 3.3, 3.15, 0.12)], grilles=[intake(1.6, 1.9, 0.95, 1.5, 0.16), vent(2.3, 3.2, 0.95, 1.5, 0.05), dict(view="back", **intake(2.6, 2.3, 1.0, 1.5, 0.15))],
    doors=[(-2.8, 1.15, 1.0, 3.55), (1.15, 4.1, 1.3, 3.6)], hood_line=(-7.3, -4.0, 2.1, 2.5), mirrors=(-2.6, 3.75, 3.15), handles=None, rim="Turbine", rim_color="#c2a05a", extras=[tail_lip(8.4, 0, 5.8, "Trim"), diffuser(8.3, 0.9, 4.4)])

car("Supercar", zf=-8.9, zb=8.2, W=7.9, axles=(-5.4, 4.8), wheel=2.9, track=6.95, tyre_w=1.25, color="#7b3fd1",
    top=[(-8.9, 1.8), (-7.2, 2.35), (-5.0, 2.85), (-2.5, 3.0), (2, 3.2), (5, 3.6), (7.4, 3.45), (8.2, 3.2)], low=[(-8.4, 0.7), (-5, 0.65), (5, 0.7), (8.2, 1.05)],
    plan=[(-8.4, 0.95), (-5, 1), (-1, 0.94), (4.5, 1), (8.2, 0.94)], bulge=(0.2, 0.3), tuck=0.26,
    roof=[(-4.6, 2.5), (-1.2, 4.4, 1.4), (0.4, 4.72, 1.5), (2.4, 4.45, 1.6), (6.6, 3.2)], cab_base=2.4, cab_w=5.7, belt=3.18, tumble=0.32, windows=[(None, 1.9)],
    head_lamps=[("blade", 1.9, 3.35, 1.75, 2.2, 0.35, 0.12)], tail_lamps=[("bar", 3.0, 2.85, 0.16)],
    grilles=[intake(1.5, 1.2, 0.95, 1.35, 0.12), vent(1.8, 2.75, 0.95, 1.4, 0.05), dict(view="back", **intake(2.9, 2.7, 1.9, 2.5, 0.12, bars=2, bar_mat="Trim")), dict(view="side", shape=[(1.6, 1.5), (2.7, 1.35), (2.6, 2.75), (2.1, 2.7)], r=0.2, mirror=True)],
    doors=[(-2.7, 1.5, 1.05, 3.0)], hood_line=(-7.2, -4.2, 1.9, 2.1), mirrors=(-2.3, 3.3, 3.0), exhausts=[(0.55, 2.15, 0.26)], rim="Turbine", rim_color="#e8c64a",
    extras=[wing(7.6, 4.6, 7.2, 1.35, 2.5), splitter(-8.75, 0.72, 6.6), diffuser(8.0, 0.95, 4.6), engine_slats(2.9, 6.0, 1.5)])

car("Razor", zf=-8.3, zb=8.0, W=7.9, axles=(-5.2, 4.7), wheel=2.85, track=6.9, tyre_w=1.3, color="#f4f4f1", accent="#d2302c",
    top=[(-8.3, 1.7), (-7.6, 1.95), (-3.8, 2.95), (0, 3.25), (4, 3.7), (8.0, 3.7)], low=[(-8.3, 0.85), (0, 0.75), (8.0, 1.1)], lean=0.1, tuck=0.1, bulge=(0.1, 0.24),
    roof=[(-4.0, 2.7), (-0.6, 4.45, 0.5), (1.6, 4.55, 0.6), (3.0, 4.35, 0.8), (7.0, 3.5)], cab_base=2.6, cab_w=5.9, belt=3.35, tumble=0.36,
    windows=[(None, 2.0)],
    head_lamps=[("slab", 1.9, 3.2, 1.6, 1.85, 0.05, 0.06)], tail_lamps=[("slab", 0.6, 3.3, 2.7, 3.15, 0, 0.06)], grilles=[intake(2.4, 2.4, 0.95, 1.3, 0.08), dict(view="side", shape=[(1.4, 1.5), (2.8, 1.5), (2.8, 3.1), (2.2, 3.1)], r=0.08, mirror=True, bars=4, bar_mat="Paint"), dict(view="back", **intake(3.2, 3.2, 1.9, 2.5, 0.06, bars=2, bar_mat="Trim"))],
    doors=[(-2.8, 1.3, 1.1, 3.05)], hood_line=(-7.3, -4.0, 2.2, 2.3), mirrors=(-2.4, 3.45, 3.0), exhausts=[(1.0, 1.4, 0.22), (1.6, 1.4, 0.22)], rim="Disc", rim_color="#d9dbe0",
    extras=[wing(7.4, 4.9, 7.4, 1.5, 2.8), engine_slats(3.0, 6.4, 1.6, 6), side_stripe(1.15, 1.5, -3.2, 1.2)])

car("ApexGT3", zf=-8.5, zb=8.2, W=8.0, axles=(-5.4, 4.9), wheel=3.0, track=7.05, tyre_w=1.35, color="#18a35c", accent="#f4f4f1",
    top=[(-8.5, 2.0), (-7.4, 2.5), (-4.8, 3.05), (-2, 3.2), (2, 3.35), (5, 3.75), (8.2, 3.5)], low=[(-8.5, 0.6), (0, 0.55), (8.2, 0.85)], bulge=(0.4, 0.46), tuck=0.34,
    roof=[(-3.8, 2.7), (-0.6, 4.6, 1.2), (1.0, 4.85, 1.5), (3.0, 4.55, 1.6), (7.0, 3.3)], cab_base=2.6, cab_w=5.8, belt=3.4, tumble=0.28,
    windows=[(None, 1.9), (2.1, None)],
    head_lamps=[("slab", 2.1, 3.3, 1.9, 2.4, 0.25, 0.22)], tail_lamps=[("bar", 3.1, 2.95, 0.18)], grilles=[intake(1.9, 2.1, 0.85, 1.65, 0.2, bars=2, bar_mat="Trim"), vent(2.45, 3.4, 0.9, 1.5, 0.05), dict(view="back", **intake(3.0, 2.7, 1.0, 1.7, 0.15)), dict(view="top", shape=[(0.5, -6.3), (1.9, -6.3), (1.7, -4.9), (0.6, -4.9)], r=0.15, mirror=True)],
    doors=[(-2.5, 1.7, 0.95, 3.25)], mirrors=(-2.1, 3.5, 3.0), mirror_mat="Trim", exhausts=[(0.5, 1.4, 0.28)], rim="Multi", rim_color="#2a2d35",
    extras=[stripes((-1.0, 1.0), 0.5), wing(7.9, 5.6, 7.8, 1.5, 1.9), splitter(-8.6, 0.55, 7.6), diffuser(8.1, 0.8, 5.4)])

car("Nebula", zf=-8.6, zb=8.5, W=8.1, axles=(-5.6, 4.9), wheel=3.05, track=7.1, tyre_w=1.3, color="#101a3c", accent="#20c8ff",
    top=[(-8.6, 1.6), (-7.4, 2.15), (-5.2, 2.8), (-2.6, 3.0), (2, 3.25), (5, 3.75), (7.6, 3.5), (8.5, 3.15)], low=[(-8.6, 0.6), (0, 0.55), (8.5, 1.1)], plan=[(-8.6, 0.93), (-5.2, 1), (-0.6, 0.86), (4.6, 1), (8.5, 0.9)],
    bulge=(0.24, 0.36), tuck=0.36,
    roof=[(-4.9, 2.4), (-1.6, 4.35, 1.6), (0.2, 4.7, 1.6), (2.4, 4.45, 1.8), (7.4, 3.2)], cab_base=2.4, cab_w=5.4, belt=3.2, tumble=0.34, windows=[(None, 1.8)],
    head_lamps=[("blade", 1.9, 3.5, 1.6, 2.1, 0.42, 0.12)], tail_lamps=[("bar", 3.2, 2.9, 0.1)], grilles=[intake(1.0, 0.8, 0.85, 1.25, 0.12), vent(1.4, 2.8, 0.85, 1.35, 0.08), dict(view="back", **intake(3.0, 2.8, 1.7, 2.5, 0.14, bars=1, bar_mat="Trim")), dict(view="side", shape=[(1.2, 1.2), (2.7, 1.1), (2.5, 2.9), (2.0, 2.8)], r=0.3, mirror=True)],
    doors=[(-2.9, 1.2, 1.0, 2.95)], mirrors=(-2.5, 3.35, 3.0), mirror_mat="Trim", handles=None, exhausts=[(0.5, 2.1, 0.24)], rim="Turbine", rim_color="#20c8ff",
    extras=[glow_strip("side", [(-3.5, 0.95), (2.6, 0.95)]), wing(7.9, 4.35, 7.0, 1.2, 2.7), splitter(-8.4, 0.58, 7.0, "Accent"), diffuser(8.2, 1.0, 5.4), shark_fin(1.6, 7.0, 0.7, "Trim")])

car("EclipseLM", zf=-9.2, zb=9.0, W=8.2, axles=(-6.0, 5.4), wheel=3.0, track=7.1, tyre_w=1.4, color="#e8e8ec", accent="#ff5a1f",
    top=[(-9.2, 1.5), (-8.2, 1.9), (-6.0, 2.45), (-3.0, 2.5), (2, 2.7), (5.4, 3.1), (9.0, 2.7)], low=[(-9.2, 0.6), (0, 0.55), (9.0, 0.95)], plan=[(-9.2, 0.95), (-6, 1), (-1.5, 0.9), (2, 0.96), (5.4, 1), (9.0, 0.97)],
    bulge=(0.1, 0.12), tuck=0.4,
    roof=[(-4.2, 2.1), (-1.8, 4.2, 1.4), (-0.4, 4.45, 1.2), (1.6, 4.2, 1.8), (7.2, 2.6)], cab_base=2.1, cab_w=4.7, belt=2.9, tumble=0.32, windows=[(None, 0.7)], rear_glass=None,
    head_lamps=[("slab", 2.5, 3.5, 1.7, 2.3, 0.2, 0.14)], tail_lamps=[("slab", 3.0, 3.7, 1.9, 2.4, 0, 0.1)], grilles=[intake(1.6, 1.4, 0.85, 1.3, 0.14), dict(view="side", shape=[(-2.2, 1.0), (0.2, 1.0), (-0.2, 2.0), (-1.8, 2.0)], r=0.2, mirror=True), dict(view="back", **intake(3.6, 3.4, 1.05, 1.6, 0.12))],
    doors=[], handles=None, mirrors=None, rim="Disc", rim_color="#ff5a1f",
    extras=[stripes((0,), 1.3, False), shark_fin(1.2, 8.2, 1.1, "Accent"), wing(8.7, 4.6, 7.9, 1.5, 2.6), splitter(-9.3, 0.55, 7.8), diffuser(8.9, 0.85, 6.2), scoop(-0.2, 0.01, 0.01, 0.01)][:-1])

car("BigStomper", cargo=(0, 5.05, 5.3), zf=-8.2, zb=8.2, W=7.6, axles=(-5.2, 5.0), wheel=5.0, track=8.3, tyre_w=2.1, arch=0.3, color="#d02a2a", accent="#f7c948", offroad=True,
    top=[(-8.2, 5.9), (-7.5, 6.3), (-4.0, 6.6), (0, 6.75), (8.2, 6.75)], low=[(-8.2, 4.1), (0, 3.75), (8.2, 4.1)], tuck=0.05, lean=0.02, bulge=(0.1, 0.1),
    roof=[(-4.0, 6.3), (-2.0, 8.8, 0.7), (-0.3, 9.1, 1.2), (1.9, 9.0, 0.5), (2.4, 6.3)], cab_base=6.1, cab_w=6.7, belt=6.95, tumble=0.15,
    windows=[(None, None)], holes=[((-3.1, 4.9, 2.8), (3.1, 12, 7.8))],
    head_lamps=[("slab", 2.35, 3.35, 5.15, 5.85, 0, 0.14)], tail_lamps=[("slab", 3.1, 3.5, 4.9, 6.1, 0, 0.1)], grilles=[intake(2.0, 2.0, 5.0, 5.95, 0.16, uprights=6, chrome=0.12), intake(2.2, 2.2, 4.3, 4.7, 0.1)],
    doors=[(-2.4, 1.7, 4.2, 6.6)], hood_line=(-7.5, -3.7, 2.4, 2.7), mirrors=(-2.3, 7.1, 3.5), lip="Trim", lip_w=0.3, lip_out=0.3, rim="Rugged", rim_color="#f7c948", sill="Chrome",
    extras=[suspension(), bed(2.8, 7.8, 6.2, 6.75, 4.9), light_bar(-0.6, 5.4, 5), bull_bar(-8.9, 4.1, 6.0, 5.6, "Chrome"), side_stripe(5.0, 5.7, -2.8, 7.4, slant=0.7), scoop(-5.6, 2.0, 0.6, 2.0)])


# Finishing touches: number plates (words, height at the front, height at the back), lettering, seats and side lights ----------------
def finish(id, plate, *extras, **kw):
    s = CARS[id]
    s.update(plate=plate, **kw)
    s["extras"] = s["extras"] + list(extras)


BLUE, TAN, GREEN, CREAM, YELLOW, SLATE, ORANGE = (f"Interior#{c}" for c in ("2f62c9", "a8713f", "2f8a5b", "e4dac2", "f0b21c", "6d7482", "e8662a"))
NAME = "DELIVER OR\nGET ROBBED!"
finish("Hatchback", ("PIP 01", 1.65, 2.2), sign(NAME, -0.5, 3.0, top=0.84, h=0.58), door_sign(NAME, -0.8, 2.75, 0.58), aerial(-1.9, 4.2), markers=2.3)
finish("Bean", ("BB 500", 1.65, 2.3), door_sign(NAME, -0.1, 2.75, 0.58), badge("500", 3.2, 0.24), seat_look=CREAM)
finish("DeliveryVan", ("VAN 02", 1.7, 1.75), gills(-3.3, 2.6, 3, 0.6), seat_look=GREEN, markers=2.4)
finish("Crumpet", ("TEA 4 2", 1.5, 1.55), aerial(-1.6, -1.2, 1.3), door_sign("7", -0.5, 2.6, 0.75, 1.5, False), seat_look=TAN, plate_out=0.42)
finish("Fielder", ("FLD 8", 1.5, 2.3), badge("FIELDER", 3.15, 0.2), aerial(1.7, 5.4), seat_look=TAN, markers=2.2)
finish("Mule", ("MULE 15", 2.0, 2.0), door_sign("MULE", -0.5, 3.1, 0.4), flaps(), badge("MULE 1500", 3.4, 0.36), aerial(2.4, -4.3, 1.5, False), seat_look=ORANGE, markers=2.9, plate_out=0.48)
finish("Civet", ("CVT 7", 1.45, 1.75), badge("CIVET", 2.45, 0.2), seat_look=BLUE, markers=2.2)
finish("PipGTi", ("GTI 16", 1.5, 1.9), gills(-2.95, 2.2, 2, 0.55), badge("GTi", 2.55, 0.26), aerial(0, 4.3, 1.1), markers=2.2)
finish("Wanderer", ("HOME 1", 2.35, 2.2), badge("WANDERER", 3.2, 0.22), door_sign(NAME, 1.6, 2.85, 0.54), seat_look=TAN, load=True, markers=2.5)
finish("BlackCab", ("CAB 9", 1.5, 2.1), door_sign("TAXI", -1.0, 2.75, 0.4), aerial(-1.8, 4.4, 1.2), seat_look=TAN, plate_out=0.4)
finish("SportsSedan", ("STR 4", 1.4, 1.95), gills(-2.95, 2.2, 2, 0.6), badge("STRADA", 2.45, 0.2), aerial(1.4, 3.0, 1.0), markers=2.1)
finish("Ladybird", ("LDY 63", 1.95, 2.0), aerial(-2.0, -3.0, 1.4, False), seat_look=CREAM)
finish("Marlin", ("MRL 2", 1.55, 1.75), badge("MARLIN", 2.4, 0.22), gills(-2.9, 2.1, 3, 0.6, 0.22), seat_look=TAN, markers=2.0)
finish("Ridgeback", ("RDG 110", 2.4, 2.3), door_sign("110", -1.0, 3.5, 0.42), flaps(), aerial(2.6, -3.7, 2.2, False), seat_look=SLATE, plate_out=0.62)
finish("Breeze", ("BRZ 1", 1.25, 1.75), badge("BREEZE", 2.55, 0.2), seat_look=TAN)
finish("GravelRS", ("RS 22", None, 1.85), door_sign("22", -0.8, 2.85, 0.62, 1.7, False), badge("RS", 2.45, 0.28), flaps(), aerial(0, 2.6, 1.2), louvres(-6.0, -5.5, 1.1, 1.9, 3), seat_look=BLUE)
finish("Bruiser", ("V8 427", 1.42, 2.1), badge("BRUISER", 3.0, 0.2), gills(-2.9, 2.3, 3, 0.7, 0.26), seat_look=SLATE, markers=2.4, plate_out=0.36)
finish("Summit", ("SMT 1", 2.0, 2.4), badge("SUMMIT", 3.6, 0.24), gills(-3.1, 3.0, 2, 0.7), seat_look=TAN, markers=2.8)
finish("Regent", ("RGT 1", 1.42, 1.95), badge("REGENT", 3.0, 0.2), aerial(2.3, 6.6, 1.5, False), seat_look=CREAM, markers=2.45)
finish("Performance", ("KGT 5", 1.4, 2.0), gills(-2.85, 1.9, 3, 0.7, 0.24), seat_look=YELLOW, markers=1.95)
finish("Kaido", ("R 34", 1.3, 1.75), badge("KAIDO", 2.45, 0.22), louvres(-6.0, -5.0, 1.0, 2.0, 4))
finish("Corsetta", ("CRS 250", None, 1.65), badge("CORSETTA", 2.55, 0.17), gills(-2.9, 2.0, 3, 0.6, 0.22), seat_look=TAN)
finish("Belfin", ("FIN 59", 1.55, 1.6), badge("BEL FIN", 2.5, 0.26), aerial(2.8, -5.2, 1.6, False), seat_look=CREAM, plate_out=0.5)
finish("VoltEV", ("EV 1", 1.55, 2.0), badge("VOLT", 2.6, 0.22), seat_look=GREEN, markers=2.2)
finish("Ion", ("ION 7", 1.6, 1.95), badge("ION", 2.55, 0.24), seat_look=CREAM, markers=2.05)
finish("Supercar", ("V12", None, 1.45), gills(-2.95, 1.5, 3, 0.8, 0.24), louvres(-7.0, -6.2, 0.8, 1.7, 3), seat_look=YELLOW)
finish("Razor", ("RZR 88", None, 1.65), gills(-2.95, 1.6, 4, 0.8, 0.22))
finish("ApexGT3", None, door_sign("63", -0.5, 1.95, 0.62, 1.7, False), louvres(-4.6, -4.0, 0.6, 1.6, 3), seat_look=SLATE)
finish("Nebula", ("NEB 16", None, 1.4), gills(-3.0, 1.3, 3, 0.7, 0.24), seat_look=BLUE)
finish("EclipseLM", None, louvres(-7.2, -5.2, 2.2, 3.1, 6), seat_look=ORANGE, wing_h=0.5, arch=0.12)
finish("BigStomper", ("STOMP", None, 4.6), door_sign("STOMP", -0.4, 5.55, 0.42), badge("STOMPER", 5.9, 0.42), seat_look=YELLOW)
