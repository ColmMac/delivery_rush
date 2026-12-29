"""The ten thumbnails. Each function builds one scene and returns (grade settings, lines of lettering, outline settings)."""
import math, random
import bpy
from mathutils import Matrix, Vector
import kit, people
from kit import ORANGE, ball, blaze, box, camera, car, cash, empty, land, light, mat, mesh, mountains, parcel, puff, rush, sky, smoke, snowfall, sun, town, words
from people import driver, person

STREET = (60, 0)  # Pinebrook's high street runs along x


def logo(x=0.5, y=0.86, k=1.0, turn=2.5, align="CENTER"):
    """The game's name: white over orange, leaning forward."""
    first, second = kit.NAME.split("\n")
    return [dict(text=first, at=(x, y + 0.052 * k), size=0.135 * k, look="white", turn=turn, tip=14), dict(text=second, at=(x + 0.006 * k, y - 0.056 * k), size=0.165 * k, look="orange", turn=turn, tip=14)]


def lean_out(at, turn, **kw):
    """A raider bent out of a car window, seen from the waist up."""
    return person(at, turn, role="raider", feet=None, **kw)


def flames(root, x, y, z, size=3.0, count=6, colours=("#ffffff", "#7fc4ff")):
    """Nitro out of an exhaust; the car faces its own +y."""
    for i in range(count):
        k = i / count
        puff("boom", (x + random.uniform(-0.1, 0.1), y - size * k, z + 0.25 * k), size * (0.55 - 0.4 * k), colours[0] if i > 1 else colours[1], 7 - 4 * k, 1, parent=root)
    light((x, y - 1, z + 0.4), 900, "#ff8a30", 0.6, parent=root, kind="POINT")


def dust(root, side, back, count=8, size=(1.2, 4.5), tint="#ffffff", away=(0, -9, 2.2), strength=0.7):
    smoke((side, back, 0.5), away, count, size, tint, 0.95, strength, 0.25, root)


# ------------------------------------------------------------------------------------------ 1
def getaway():
    """The chase down the high street, seen from the front."""
    t = town(STREET, 520, snow=0.2)
    land(parent=t); mountains(90, 900, 430, 70, 4, parent=t)
    rush(t, (0.55, 0, 0))
    hero = car("Hatchback", (0.5, -3.4, 0), 90 + 13, spin=40, steer=-8, roll=2.5, inside=420, lights=2.0, tint=0.03)
    driver(hero, "scared", look=(-0.05, 0.0), head=(0, 0, 10), head_size=1.45, drop=0.0, ahead=1.0)
    parcel(2.5, (0.2, -2.6, 7.35), (4, 3, 12), hero)
    parcel(1.7, (-0.7, -2.4, 9.2), (-6, 10, -24), hero, True)
    parcel(1.7, (3.6, 2.4, 10.6), (30, 25, 50)); parcel(1.3, (9, 6.5, 13), (60, 15, 20))
    chase = car("Summit", (8.0, 8.8, 0), 90 + 3, color="#14161b", accent="#0c0d10", rim="#30333b", spin=40, inside=0)
    lean_out((4.4, 5.4, 4.6), 90 + 14, lean=(-22, -16, 0), head=(12, 8, 4), grab=((0.2, 0.9, 8.0), (2.6, 8.0, 5.0)), scale=1.15, head_size=1.45, look=(-0.05, 0))
    far = car("Ridgeback", (30, -9, 0), 90 - 4, color="#1b1d22", accent="#0c0d10", spin=40, inside=0)
    for s in (-1, 1):
        dust(hero, s * 2.9, -5, 7, (1, 4))
        dust(chase, s * 3, -6, 6, (1, 4))
    sky(top="#1565dd", low="#b9e0ff", clouds=0.55, seed=3); sun(-140, 40, 4.6, "#fff0d2")
    light((-15, 2, 7), 1300, "#ffffff", 9, (0, 0, 5))
    camera((-16.2, 1.1, 3.6), (3, -0.1, 5.3), 27, roll=-4, focus=(-5, -2, 4), fstop=6)
    return dict(exposure=1.0), []


# ------------------------------------------------------------------------------------------ 2
def tug_of_war():
    """Two cars side by side at sunset, one parcel, four hands."""
    kit.HAZE.update(color=(1.0, 0.6, 0.34), far=3600)
    t = town(STREET, 480, snow=0.15)
    land(parent=t); mountains(90, 900, 330, 70, 11, rock="#7a5a66", parent=t)
    rush(t, (0.7, 0, 0))
    hero = car("Trekka", (0.8, -5.6, 0), 90, spin=45, roll=-2, lights=1.0)
    chase = car("Ridgeback", (2.6, 7.0, 0), 90, color="#17191e", accent="#101114", spin=45, inside=0)
    P = Vector((-2.6, -0.1, 6.0))
    parcel((2.7, 2.2, 2.0), P, (8, -10, 90 + 4), None, True)
    person((0.0, -4.5, 3.4), 90, lean=(-6, -10, 0), head=(4, 8, 6), grab=((-1.2, -6.4, 4.6), (-3.0, -1.55, 5.7)),
           feet=((-0.5, 1.8, -0.5), (0.5, 1.8, -0.5)), mood="grit", look=(0.07, 0.0), head_size=1.6, scale=1.1)
    lean_out((-0.2, 4.6, 4.3), 90, lean=(-8, -14, 0), head=(4, 10, -4), grab=((-3.0, 1.35, 5.9), (-1.6, 6.9, 5.4)), scale=1.18, head_size=1.55, look=(-0.06, 0))
    for p, r, k in (((6, -10, 11), (20, 40, 10), 1.7), ((8, 1.5, 11.5), (50, 10, 70), 1.6), ((3, 9, 12), (10, 60, 20), 1.4)):
        parcel(k, p, r)
    sky(top="#3b3f9a", low="#ffb066", clouds=0.6, cloud="#ffd2a0", shade="#b0527a", seed=8, strength=0.95); sun(62, 14, 5.5, "#ff9c4a", 2)
    light((-17, 3, 10), 2600, "#ffe8d0", 8, (0, 0, 6)); light((-13, -10, 5), 500, "#9fb8ff", 7, (0, 0, 5))
    camera((-14.2, 0.0, 6.3), (0, 0.0, 6.5), 33, roll=3, focus=(-2.5, 0, 6), fstop=2.8)
    return dict(warm=0.012, exposure=1.2), []


# ------------------------------------------------------------------------------------------ 3
def payday():
    """The phone shows the pay; the car it buys stands behind."""
    s = 400
    mesh("floor", [(-s, -s, 0), (s, -s, 0), (s, s, 0), (-s, s, 0)], [(0, 1, 2, 3)], mat("#a9b8c9", 0.5, haze=True))
    mountains(0, 520, 170, 80, 6, snowline=0.15)
    c = car("Supercar", (-3.6, 3.2, 0), 180 + 38, steer=-16, inside=150, lights=1.5)
    # hand and phone, close to the camera
    cam = camera((0, -15.5, 4.2), (0, 0, 3.15), 34, focus=(-2, 0, 3), fstop=6)
    bpy.context.view_layer.update()
    ph = empty("phone"); ph.matrix_world = cam.matrix_world @ Matrix.Translation((2.02, -0.02, -6.6)) @ Matrix.Rotation(math.radians(-7), 4, "Z") @ Matrix.Rotation(math.radians(-14), 4, "Y")
    box((2.0, 3.75, 0.2), (0, 0, 0), mat("#15161b", 0.25, 0.7), 0.13, parent=ph, segments=5)
    glow = lambda c, k=1.0: mat(c, 0.6, glow=k * 0.55, spec=0.1)
    flat = lambda w, h, x, y, z, c, k=0.9, b=0.0: box((w, h, 0.02), (x, y, z), glow(c, k), b, parent=ph)
    say = lambda t, size, x, y, c, k=1.0, align="CENTER", font=kit.FONT_ITALIC: words(t, size, glow(c, k), (x, y, 0.15), (0, 0, 0), ph, font, 0.002, align=align)
    flat(1.84, 3.58, 0, 0, 0.1, "#1b1d26", 0.8)
    flat(1.84, 0.62, 0, 1.48, 0.112, "#ff7a18", 1.0)
    box((0.5, 0.1, 0.02), (0, 1.7, 0.125), mat("#0b0b0d", 0.3), 0.04, parent=ph)
    say("DELIVERED!", 0.3, 0, 1.38, "#ffffff", 1.2)
    flat(1.62, 1.08, 0, 0.53, 0.112, "#2f6fe4", 0.75)
    parcel(0.66, (0, 0.52, 0.36), (-62, 0, 24), ph)
    for i in range(5):
        a = [(math.cos(math.pi / 2 + q * math.pi / 5) * (0.15 if q % 2 == 0 else 0.066) - 0.62 + 0.31 * i, math.sin(math.pi / 2 + q * math.pi / 5) * (0.15 if q % 2 == 0 else 0.066) - 0.24, 0.13) for q in range(10)]
        mesh("star", a, [tuple(range(10))], glow("#ffc21f", 1.2), parent=ph)
    say("YOU EARNED", 0.17, 0, -0.55, "#c5cad6", 0.9)
    flat(1.7, 0.6, 0, -0.93, 0.112, "#0d3a1c", 0.8)
    say("+£12,480", 0.42, 0, -0.95, "#62ff7d", 1.5)
    flat(1.5, 0.36, 0, -1.5, 0.115, "#2fc455", 1.0)
    say("NEXT JOB", 0.22, 0, -1.51, "#ffffff", 1.2)
    skin, sleeve = mat(people.SKIN, 0.55, spec=0.3), mat(ORANGE, 0.75)
    box((1.55, 1.5, 0.62), (0.42, -1.75, -0.45), skin, 0.2, (0, 0, -12), ph, 5)
    box((1.8, 2.4, 1.0), (0.98, -3.4, -0.65), sleeve, 0.2, (0, 0, 16), ph, 5)
    box((0.42, 1.25, 0.42), (-1.12, -1.0, 0.02), skin, 0.16, (0, 0, -14), ph, 5)  # thumb
    for k in range(4):
        box((0.5, 0.33, 0.4), (1.03, -1.35 + 0.37 * k, 0.03), skin, 0.14, (0, 0, 0), ph, 5)
    for i in range(16):
        a = random.uniform(-7.5, 8); cash((a, random.uniform(2, 10), random.uniform(4.6, 9.5)), [random.uniform(0, 360) for _ in range(3)], random.uniform(0.6, 1.0))
    sky(top="#2f86f0", low="#d7ecff", clouds=0.35, seed=5); sun(-150, 48, 4.2)
    light((-10, -12, 9), 900, "#ffffff", 8, (-3, 2, 2))
    return dict(saturation=1.25, exposure=0.85, bloom=0.08), []


# ------------------------------------------------------------------------------------------ 4
def fairy_lights(root, id, runs, sides=()):
    """Strings of coloured bulbs laid over the car's skin."""
    bpy.context.view_layer.update()
    skins = [o for o in root.children if o.type == "MESH" and any(k in o.name for k in ("Paint", "Accent", "Trim", "Glass", "Screen")) and "Tyre" not in o.name]
    wire, back = mat("#0f3d1c", 0.6), root.matrix_world.inverted()
    bulbs = [mat(c, 0.3, glow=5) for c in ("#ff2a2a", "#2dff4d", "#3a8dff", "#ffd21f", "#ff4fd0")]
    n = 0
    for path, flat in [(r, False) for r in runs] + [(r, True) for r in sides]:
        pts = []
        for i in range(len(path) - 1):
            for k in range(14):
                q = Vector(path[i]).lerp(Vector(path[i + 1]), k / 14)
                hits = []
                for o in skins:
                    ok, at, normal, _ = o.ray_cast(Vector((30, q.x, q.y)), Vector((-1, 0, 0))) if flat else o.ray_cast(Vector((q.x, q.y, 30)), Vector((0, 0, -1)))
                    if ok:
                        hits.append(at)
                if hits:
                    pts.append(max(hits, key=lambda h: h.x if flat else h.z) + Vector((0.05, 0, 0) if flat else (0, 0, 0.05)))
        for i, p in enumerate(pts):
            if i and (p - pts[i - 1]).length < 1.5:
                people.bone(pts[i - 1], p, 0.05, wire, root, 0)
            if i % 3 == 0:
                ball(0.24, p + Vector((0.09, 0, 0) if flat else (0, 0, 0.09)), bulbs[n % 5], root, n=10); n += 1


def snow_drift():
    """Sideways down a snowy mountain road, nitro lit, raiders lost in the snow."""
    road = mat("#e4ebf5", 0.8, spec=0.2, haze=True)
    s = 900
    land("#c9d4e4", 1.2, 3000, -0.05)
    mountains(8, 520, 330, 75, 21)
    for i in range(70):
        a, d = random.uniform(-1, 1), random.uniform(45, 330)
        x = a * d * 0.95
        if abs(x + d * 0.06) > 22 + 700 / d:
            kit.plant(random.choice(["SpruceA", "SpruceB", "PineA", "PineC"]), (x, d - 20, 0), random.uniform(0, 360), random.uniform(0.8, 1.4), 0.62)
    c = car("Performance", (0.2, 1.5, 0), 180 + 36, steer=24, spin=50, roll=-3, inside=260, lights=2.0)
    driver(c, "grin", look=(0.04, 0), head=(0, 0, -12), head_size=1.3)
    fairy_lights(c, "Performance", [[(-2.6, 7.4), (2.4, 6.2), (-2.4, 4.8), (2.3, 3.4)], [(-2.2, 1.5), (2.2, 0.4), (-2.2, -1.2), (2.2, -2.6)], [(-2.6, -4.2), (2.6, -5.2), (-2.4, -6.4)]], [[(-8, 3.0), (-5, 3.5), (-2, 3.0), (1, 3.5), (4, 3.0), (7, 3.0)], [(-3.2, 1.5), (0, 1.9), (3, 1.5)]])
    for x in (-1.7, 1.7):
        flames(c, x, -8.6, 1.3, 4.2, 9)
    for s in (-1, 1):
        smoke((s * 3.3, -6.5, 0.4), (s * 1.5, -11, 3.4), 13, (1.4, 5.5), "#ffffff", 1.0, 0.85, 0.3, c)
    smoke((3.6, 4, 0.2), (3.4, -3, 0.5), 9, (0.6, 1.7), "#ffffff", 1.0, 0.8, 0.3, c)
    r = car("Summit", (-13, 34, 0.6), 180 - 20, color="#14161b", accent="#0c0d10", roll=-14, pitch=-9, inside=0)
    smoke((-12.5, 28, 4.6), (4, 8, 17), 14, (2, 7), "#3a3b42", 0.7, 0.85, 0.2)
    for _ in range(60):
        puff("flake", (random.uniform(-3, 10), random.uniform(-9, 6), random.uniform(0.2, 5)), random.uniform(0.12, 0.42), "#ffffff", 1, 1, spin=0, seed=0)
    parcel(1.8, (-6.4, 6, 7.2), (30, 20, 40), fragile=True)
    sky(top="#1a62d8", low="#c8e4ff", clouds=0.5, seed=14); sun(-128, 34, 4.4, "#fff0d6")
    light((-9, -16, 8), 1300, "#ffffff", 8, (0, 0, 2))
    snowfall((-2, -16, 2), (0, 0, 3), 150, 5, 60)
    camera((-2.2, -18.6, 3.0), (0.2, 0, 4.5), 31, roll=4, focus=(0, -5, 2), fstop=5)
    return dict(exposure=0.95), logo(0.5, 0.87, 1.0)


# ------------------------------------------------------------------------------------------ 5
def saucer(at, radius=15, tilt=(0, 0, 0)):
    """The game's saucer: the same outline as World/Saucer.luau."""
    root = empty("saucer", at); root.scale = (radius,) * 3
    root.rotation_euler = tuple(math.radians(a) for a in tilt)
    hull, seam, glow = mat("#2c3a68", 0.28, 0.6, coat=0.6), mat("#111526", 0.4, 0.5), mat("#40d0ff", 0.3, glow=9)
    kit.lathe([(0.001, -0.2), (0.42, -0.19), (0.95, -0.075), (1, 0), (0.44, 0.225), (0.001, 0.225)], hull, parent=root, n=48, smooth=False)
    kit.lathe([(0.93, -0.088), (0.985, -0.05), (1.012, -0.012), (0.97, -0.05)], glow, parent=root, n=48)
    kit.lathe([(0.001, -0.215), (0.32, -0.225), (0.38, -0.225), (0.41, -0.18)], glow, parent=root, n=48)
    kit.lathe([(0.46, 0.21), (0.45, 0.255), (0.4, 0.255), (0.385, 0.2)], glow, parent=root, n=48)
    dome = bpy.data.materials.new("dome")
    kit.shader(dome, "#b0deff", 0.03, glow=0.35); dome.node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = 0.3
    kit.lathe([(math.cos(a) * 0.395, 0.225 + math.sin(a) * 0.245) for a in [k / 10 * math.pi / 2 for k in range(11)]], dome, parent=root, n=40)
    green = mat("#6de04a", 0.45, glow=0.35)  # the pilot
    ball((0.3, 0.27, 0.25), (0, 0, 0.34), green, root); ball((0.17, 0.14, 0.2), (0, 0, 0.22), green, root)
    for s in (-1, 1):
        ball((0.085, 0.04, 0.12), (s * 0.068, -0.122, 0.34), mat("#08090c", 0.05), root, (0, s * 18, 0))
    slope = math.atan2(0.225, 0.56)
    for i in range(6):
        for turn, w, m, lift in ((i * 60, 0.024, seam, 0.004), (i * 60 + 30, 0.25, seam, 0.006), (i * 60 + 30, 0.17, glow, 0.014)):
            a = math.radians(turn); d = 0.72
            z = 0.225 * (1 - d) / 0.56
            M = Matrix.Rotation(a, 4, "Z") @ Matrix.Translation((d, 0, z + lift)) @ Matrix.Rotation(slope, 4, "Y")
            o = box((0.56 if w < 0.1 else 0.26, w, 0.02), (0, 0, 0), m, 0 if w < 0.1 else 0.004, parent=root)
            o.matrix_local = M
    return root


def abduction():
    """Lifted off the road by a saucer at night."""
    kit.HAZE.update(color=(0.02, 0.035, 0.1), far=900, most=0.85)
    t = town(STREET, 420, snow=0.35, night=1.0, lamps=700)
    land("#46523a", 0.7); mountains(90, 800, 330, 70, 5)
    at = Vector((1, 0, 23.2))
    saucer(at, 14.5, (0, -9, 0))
    n, V, F = 56, [], []
    m = bpy.data.materials.new("beam"); m.use_nodes = True; nt = m.node_tree
    N, L = nt.nodes.new, nt.links.new
    tc, sep, k, k2, w, e, clear, mix = (N(q) for q in ("ShaderNodeTexCoord", "ShaderNodeSeparateXYZ", "ShaderNodeMapRange", "ShaderNodeMath", "ShaderNodeLayerWeight", "ShaderNodeEmission", "ShaderNodeBsdfTransparent", "ShaderNodeMixShader"))
    L(tc.outputs["Generated"], sep.inputs[0]); L(sep.outputs[2], k.inputs[0]); k.inputs[3].default_value, k.inputs[4].default_value = 0.1, 0.42
    k2.operation = "MULTIPLY"; inv = N("ShaderNodeMath"); inv.operation = "SUBTRACT"; inv.inputs[0].default_value = 1; L(w.outputs[1], inv.inputs[1])
    L(k.outputs[0], k2.inputs[0]); L(inv.outputs[0], k2.inputs[1])
    e.inputs[0].default_value, e.inputs[1].default_value = (0.1, 0.62, 1, 1), 1.5
    L(k2.outputs[0], mix.inputs[0]); L(clear.outputs[0], mix.inputs[1]); L(e.outputs[0], mix.inputs[2]); L(mix.outputs[0], nt.nodes["Material Output"].inputs[0])
    foot = Vector((-1.5, 0, 0.05))
    for r, c in ((5.4, at - Vector((0.4, 0, 3.0))), (10, foot)):
        V += [tuple(c + Vector((math.cos(2 * math.pi * i / n) * r, math.sin(2 * math.pi * i / n) * r, 0))) for i in range(n)]
    beam = mesh("beam", V, [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], m, True)
    beam.visible_shadow = False
    kit.lathe([(9.6, 0), (10.2, 0)], mat("#48d2ff", 0.4, glow=6), (-1.5, 0, 0.06), n=64)
    light((0.5, 0, 18.5), 22000, "#58c8ff", 4, kind="POINT"); light((-1.5, 0, 1), 1800, "#58c8ff", 3, kind="POINT")
    c = car("Bean", (-6.5, 0.2, 6.6), 90 + 24, color="#ff6a3d", accent="#fff1df", pitch=-9, roll=-13, inside=420, lights=2.5, tint=0.03)
    driver(c, "shock", hands=((-1.2, 1.4, 2.5), (1.2, 1.4, 2.5)), head_size=1.6, look=(0, 0.06), drop=-0.3, ahead=0.8)
    for p, r, s in (((-7, 7.6, 10.2), (30, 20, 10), 2.2), ((-5, -7.4, 11.4), (10, 50, 40), 2.1), ((-9, -7.2, 5.4), (60, 10, 80), 1.7), ((-7, 8.4, 4.2), (15, 70, 20), 1.6), ((-3, 2.5, 14.6), (15, 40, 60), 1.5)):
        parcel(s, p, r)
    for p, r in (((-9, 5.6, 12.6), (30, 0, 60)), ((-8, -4.6, 13.2), (70, 20, 10))):
        cash(p, r, 1.0)
    sky(top="#050a24", low="#28407c", clouds=0.42, cloud="#3a4f8c", shade="#141c40", seed=2, stars=2.5, light=("#3a55a8", 0.55)); sun(-120, 40, 0.5, "#a8c0ff")
    light((-25, -5, 9), 3400, "#ffe8d0", 7, (-6, 0, 8))
    camera((-29.5, 1.6, 6.0), (0, 0.2, 14.9), 24.5, roll=-3)
    return dict(exposure=1.15, bloom=0.2, saturation=1.2), []


# ------------------------------------------------------------------------------------------ 6
def upgrade():
    """From the free first car to the last one in the garage."""
    def rays(x0, x1, y, a, b, cx, cz):
        n = 30
        for i in range(n):
            q, w = 2 * math.pi * i / n, math.pi / n
            mesh("ray", [(cx, y, cz), (cx + 90 * math.cos(q), y, cz + 90 * math.sin(q)), (cx + 90 * math.cos(q + 2 * w), y, cz + 90 * math.sin(q + 2 * w))], [(0, 1, 2)], mat(a if i % 2 else b, 0.9, glow=0.75, spec=0))
    # two backdrops that meet on a slant, and a floor to match each
    rays(0, 0, 30, "#ff8a1c", "#ffa733", 9, 6)
    V = [(-80, 29.5, -5), (-3.4, 29.5, -5), (4.6, 29.5, 40), (-80, 29.5, 40)]
    mesh("left", V, [(0, 1, 2, 3)], mat("#50607c", 0.9, glow=0.55, spec=0))
    mesh("floor", [(-80, -60, 0), (-1.4, -60, 0), (-2.5, 29.5, 0), (-80, 29.5, 0)], [(0, 1, 2, 3)], mat("#5d6c88", 0.6))
    mesh("floor", [(-1.4, -60, 0), (90, -60, 0), (90, 30, 0), (-2.5, 29.5, 0)], [(0, 1, 2, 3)], mat("#ff9a2a", 0.3))
    mesh("line", [(-1.7, -60, 0.02), (-1.1, -60, 0.02), (-2.2, 29.4, 0.02), (-2.8, 29.4, 0.02)], [(0, 1, 2, 3)], mat("#ffffff", 0.5, glow=1))
    mesh("line", [(-2.8, 29.3, 0), (-2.2, 29.3, 0), (5.2, 29.3, 40), (4.6, 29.3, 40)], [(0, 1, 2, 3)], mat("#ffffff", 0.5, glow=1))
    old = car("Hatchback", (-7.8, 3.6, 0), 180 + 34, color="#b8705c", rim="#7d7f86", inside=80, lights=0.6)
    smoke((-4.6, -1.0, 3.6), (0.6, 1, 6.5), 11, (1.0, 3.4), "#6b6e78", 0.75, 0.8, 0.2)
    new = car("EclipseLM", (7.6, 3.4, 0), 180 - 36, inside=200, lights=1.5)
    for p in ((-4.6, -4.4),):
        person((p[0] - 8.7, p[1] + 1.4, 2.15), 180 + 12, mood="scared", head=(-8, 8, 0), hands=((-1.35, 0.6, 3.7), (1.35, 0.6, 3.7)), poles=((-1, 0.3, 0.2), (1, 0.3, 0.2)), head_size=1.35, scale=0.92)
    person((11.9, -3.2, 2.15), 180 - 10, mood="happy", head=(2, -6, 0), hands=((-1.9, 0.4, 3.9), (2.0, 0.5, 3.3)), poles=((-1, 0, -0.2), (1, 0, -0.2)), head_size=1.35, scale=0.98)
    for i in range(30):
        cash((random.uniform(1.8, 17), random.uniform(6, 14), random.uniform(5, 14)), [random.uniform(0, 360) for _ in range(3)], random.uniform(0.6, 1.05))
    for x, h in ((1.9, 2), (3.3, 3)):
        for k in range(h):
            box((1.3, 0.8, 0.34), (x - 0.6, -7.4, 0.17 + 0.35 * k), mat("#46b95f", 0.6), 0.05, (0, 0, random.uniform(-10, 10)))
            box((0.35, 0.83, 0.36), (x - 0.6, -7.4, 0.17 + 0.35 * k), mat("#fff3c4", 0.6), 0.02, (0, 0, 0))
    sky(top="#ffffff", low="#ffffff", clouds=0, strength=0.55); sun(-155, 50, 3.4, "#fff6ea", 3)
    light((14, -14, 11), 900, "#ffffff", 8, (8, 0, 2)); light((-14, -14, 8), 700, "#cfe0ff", 8, (-8, 0, 2))
    camera((-0.4, -27, 5.2), (-0.4, 0, 5.2), 28)
    return dict(contrast=1.08, vignette=0.12, exposure=0.86, bloom=0.08), [dict(text="FREE", at=(0.24, 0.86), size=0.2, look="white", turn=3), dict(text="£1.5M", at=(0.76, 0.86), size=0.24, look="yellow", turn=3)]


# ------------------------------------------------------------------------------------------ 7
def behind_the_wheel():
    """What the courier sees: hands, phone, clock, raiders."""
    t = town(STREET, 520, snow=0.2)
    land(parent=t); mountains(90, 900, 380, 70, 17, parent=t)
    rush(t, (-0.75, 0, 0))
    eye = Vector((0, -6.2, 5.6))
    cab = empty("cab", eye, -90)  # from here on x is right, y ahead, z up, measured from the eyes
    black, grey = mat("#1a1c22", 0.6), mat("#343843", 0.55)
    box((11, 2.6, 2.2), (-0.8, 4.3, -2.32), black, 0.35, parent=cab, segments=6)
    box((11, 0.1, 0.12), (-0.8, 2.98, -1.62), mat(ORANGE, 0.4, glow=0.4), 0.03, parent=cab)
    box((3.0, 1.3, 0.75), (0, 3.3, -1.08), grey, 0.3, parent=cab, segments=6)
    for k, (dx, r) in enumerate(((-0.62, 0.5), (0.62, 0.5))):  # dials
        kit.lathe([(0.001, 0), (r, 0), (r * 1.1, 0.05), (r * 1.12, -0.1)], mat("#cfd3da", 0.3, 0.6), (dx, 2.62, -0.98), cab, 40, (82, 0, 0))
        d = empty("dial", (dx, 2.6, -0.98), parent=cab); d.rotation_euler = (math.radians(82), 0, 0)
        kit.lathe([(0.001, 0.012), (r * 0.98, 0.012)], mat("#f6f7fa", 0.5, glow=0.5), parent=d, n=40)
        for q in range(9):
            a = math.radians(220 - q * 32.5)
            people.bone((math.cos(a) * r * 0.72, math.sin(a) * r * 0.72, 0.03), (math.cos(a) * r * 0.9, math.sin(a) * r * 0.9, 0.03), (0.045, 0.02), mat("#d8201f" if q > 6 else "#15161a", 0.5), d, 0, (0, 0, 1) if False else (math.sin(a), -math.cos(a), 0))
        a = math.radians(-22 if k else 10)
        people.bone((0, 0, 0.06), (math.cos(a) * r * 0.8, math.sin(a) * r * 0.8, 0.06), (0.06, 0.02), mat("#ff3a1f", 0.4, glow=1.2), d, 0, (math.sin(a), -math.cos(a), 0))
        ball((0.14, 0.14, 0.08), (0, 0, 0.07), black, d)
    w = empty("wheel", (0, 2.15, -1.2), parent=cab); w.rotation_euler = (math.radians(68), math.radians(-12), 0)
    n, m = 56, 14
    V = [((1.0 + 0.105 * math.cos(b)) * math.cos(a), (1.0 + 0.105 * math.cos(b)) * math.sin(a), 0.105 * math.sin(b)) for a in [2 * math.pi * i / n for i in range(n)] for b in [2 * math.pi * j / m for j in range(m)]]
    mesh("rim", V, [(i * m + j, ((i + 1) % n) * m + j, ((i + 1) % n) * m + (j + 1) % m, i * m + (j + 1) % m) for i in range(n) for j in range(m)], mat("#26282f", 0.45), True, w)
    for a in (190, -10, 270):
        a = math.radians(a); people.bone((0, 0, -0.03), (math.cos(a) * 0.95, math.sin(a) * 0.95, 0), (0.07, 0.24), mat("#8d93a0", 0.3, 0.7), w, 0.03, (0, 0, 1))
    box((0.8, 0.5, 0.18), (0, 0, 0.03), mat("#30333c", 0.5), 0.1, parent=w)
    words(kit.NAME, 0.115, mat(ORANGE, 0.4, glow=0.8), (0, -0.01, 0.13), (0, 0, 0), w, depth=0.01)
    bpy.context.view_layer.update()
    Wm = cab.matrix_world.inverted() @ w.matrix_world
    skin, sleeve = mat(people.SKIN, 0.55, spec=0.3), mat(ORANGE, 0.75)
    for s in (-1, 1):
        a = math.radians(90 - s * 62)
        grip = Wm @ Vector((math.cos(a) * 1.0, math.sin(a) * 1.0, 0.08))
        elbow = Vector((s * 1.75, 0.95, -1.75))
        wrist = elbow.lerp(grip, 0.74)
        people.bone(elbow, wrist, 0.6, sleeve, cab, 0.12); people.bone(wrist, grip + (grip - elbow).normalized() * 0.2, 0.52, skin, cab, 0.15)
    p = empty("phone", (1.78, 3.0, -0.3), parent=cab); p.rotation_euler = (math.radians(82), 0, math.radians(-20)); p.scale = (1.15,) * 3
    glow = lambda c, k=1.0: mat(c, 0.5, glow=k * 0.7, spec=0.1)
    box((1.0, 1.62, 0.12), (0, 0, 0), mat("#101116", 0.3, 0.5), 0.08, parent=p)
    box((0.9, 1.5, 0.02), (0, 0, 0.06), glow("#253046", 0.9), 0, parent=p)
    box((0.9, 0.5, 0.02), (0, 0.5, 0.07), glow("#e3202a", 1.2), 0, parent=p)
    words("0:07", 0.42, glow("#ffffff", 1.6), (0, 0.49, 0.09), (0, 0, 0), p, depth=0.002)
    for a, b in (((-0.26, -0.6), (-0.26, -0.15)), ((-0.31, -0.15), (0.29, -0.15)), ((0.24, -0.15), (0.24, 0.12))):
        up = a[0] == b[0]
        box((0.11 if up else abs(a[0] - b[0]), abs(a[1] - b[1]) if up else 0.11, 0.02), ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 0.08), glow("#ffb01f", 1.3), 0, parent=p)
    ball((0.22, 0.22, 0.03), (-0.26, -0.58, 0.1), glow("#4aa8ff", 1.6), p); ball((0.22, 0.22, 0.03), (0.24, 0.14, 0.1), glow("#5dff72", 1.6), p)
    people.bone((1.8, 3.1, -0.8), (1.9, 3.4, -1.6), 0.14, black, cab, 0.03)
    parcel(1.35, (-2.75, 3.5, -0.72), (0, 0, 22), cab, True)
    # bonnet, pillars, roof, mirror
    box((7.6, 6.4, 0.7), (-1.6, 8.4, -2.0), mat(ORANGE, 0.3, 0.1, coat=1.0), 0.3, (-4, 0, 0), cab, 6)
    for dx in (-2.6, -0.6):
        box((0.7, 6.3, 0.04), (dx, 8.4, -1.63), mat("#ffffff", 0.35, coat=1.0), 0.01, (-4, 0, 0), cab)
    for a, b in (((-6.0, 5.0, -1.3), (-4.6, 2.6, 2.3)), ((3.6, 5.0, -1.3), (2.9, 2.6, 2.3))):
        people.bone(a, b, (0.42, 0.3), black, cab, 0.08)
    box((10, 2.2, 0.4), (-0.8, 2.6, 2.02), black, 0.15, parent=cab)
    box((1.9, 0.2, 0.62), (-1.1, 2.9, 1.28), black, 0.12, parent=cab); box((1.72, 0.02, 0.46), (-1.1, 2.79, 1.28), mat("#a9cdf2", 0.05, 0.6, glow=0.25), 0.05, parent=cab)
    # outside
    r = car("Summit", (17.0, 3.0, 0), -90 - 8, color="#14161b", accent="#0c0d10", spin=40, inside=0)
    lean_out((14.0, -1.4, 4.5), 90 + 16, lean=(-18, -14, 0), head=(12, 8, 4), grab=((10.4, -4.6, 5.6), (11.6, 1.6, 5.6)), scale=1.2, head_size=1.55)
    r2 = car("Ridgeback", (38, -10.5, 0), -90 + 5, color="#1b1d22", accent="#0c0d10", spin=40, tint=0.6, inside=0)
    for s in (-1, 1):
        smoke((r.location.x - 5, r.location.y + s * 2.9, 0.4), (-7, s * 1.5, 1.6), 7, (0.9, 2.8), "#ffffff", 0.95, 0.55, 0.25)
    sky(top="#1565dd", low="#b9e0ff", clouds=0.55, seed=6); sun(150, 38, 4.4, "#fff0d2")
    light(eye + Vector((-0.8, 0.6, 1.2)), 75, "#fff2e2", 1.2, kind="POINT"); light(eye + Vector((4.5, 7, 4)), 900, "#ffffff", 5, (12, 0, 5))
    camera(eye, eye + Vector((10, 0.7, -1.15)), 20, roll=4)
    return dict(exposure=1.05), []


# ------------------------------------------------------------------------------------------ 8
def overloaded():
    """A pickup with far too many parcels leaves the ground."""
    kit.HAZE.update(far=4200)
    land("#8f9a5c", 0.45, 3000, 0)
    mountains(0, 800, 400, 75, 12)
    V = [(-9, 60, 5.2), (9, 60, 5.2), (-9, 13, 4.4), (9, 13, 4.4)]
    road = mat("#4a4e57", 0.85, haze=True)
    hill = []
    prof = [(400, 0.05), (70, 0.1), (40, 1.2), (24, 3.4), (15, 4.6), (12.4, 4.7)]
    for y, z in prof:
        hill += [(-10, y, z), (10, y, z), (-13, y, z - 0.2), (13, y, z - 0.2), (-40, y, -0.5), (40, y, -0.5)]
    F = lambda a, b: [(6 * i + a, 6 * i + b, 6 * i + 6 + b, 6 * i + 6 + a) for i in range(len(prof) - 1)]
    mesh("road", hill, F(0, 1), road); mesh("bank", hill, F(4, 2) + F(3, 5) + F(2, 0) + F(1, 3), mat("#dfe6ef", 0.9, haze=True))
    mesh("cut", [(-10, 12.4, 4.7), (10, 12.4, 4.7), (13, 12.4, 4.5), (40, 12.4, -0.5), (-40, 12.4, -0.5), (-13, 12.4, 4.5)], [(4, 3, 2, 1, 0, 5)], mat("#b9c4d4", 0.95))
    for s in (-0.45, 0.45):
        mesh("line", [(s - 0.18, y, z + 0.05) for y, z in prof] + [(s + 0.18, y, z + 0.05) for y, z in prof], [(i, i + 6, i + 7, i + 1) for i in range(5)], mat("#ffc928", 0.6))
    c = car("Mule", (0.8, 0.5, 4.3), 180 + 27, color="#ff5a24", pitch=-3, roll=-9, spin=60, inside=420, lights=2.0, tint=0.03)
    driver(c, "scared", look=(0.03, 0), head_size=1.5, drop=-0.25, ahead=1.2)
    rng = random.Random(4)
    for layer in range(5):
        for i in (-1, 1):
            for j in (0, 1):
                if layer == 4 and j:
                    continue
                parcel((rng.uniform(2.1, 2.7), rng.uniform(2.1, 2.5), 1.9), (i * 1.35 + rng.uniform(-0.2, 0.2) + layer * 0.12, -3.9 - 2.45 * j - 0.18 * layer, 3.6 + 1.93 * layer), (rng.uniform(-4, 4), rng.uniform(-5, 5), rng.uniform(-14, 14)), c, fragile=rng.random() < 0.3)
    for p, r, s in (((-7.6, -3, 11.6), (40, 20, 15), 2.6), ((-10.5, 3, 6.8), (15, 60, 40), 2.3), ((9.8, -3.5, 10.8), (70, 30, 10), 2.3), ((8.6, -8.2, 4.6), (20, 35, 60), 2.3), ((-7.4, -9.6, 3.0), (55, 10, 30), 2.0), ((13, 4, 15), (10, 20, 70), 2.1), ((-13, 8, 14), (60, 40, 0), 2.1), ((3.2, 5, 18.6), (35, 25, 15), 1.9)):
        parcel(s, p, r, None, s in (2.6, 2.0))
    for s in (-1, 1):
        smoke((s * 6, 13, 4.6), (s * 5, -5, 3), 12, (2, 5.5), "#c9b18c", 0.95, 0.7, 0.35)
    for i in range(36):
        a, d = random.uniform(-1, 1), random.uniform(60, 330)
        if abs(a * d) > 22:
            kit.plant(random.choice(["OakA", "MapleA", "PineB", "SpruceA", "BirchA"]), (a * d, d, 0), random.uniform(0, 360), random.uniform(0.9, 1.4), 0.3)
    sky(top="#1a66e0", low="#c4e4ff", clouds=0.62, seed=9); sun(-140, 44, 4.6, "#fff0d0")
    light((-14, -26, 10), 2600, "#ffffff", 9, (0, 0, 8))
    camera((-3.8, -22.5, 5.6), (0.3, 0, 8.5), 29.5, roll=-5, focus=(0, -6, 8), fstop=5.6)
    return dict(), []


# ------------------------------------------------------------------------------------------ 9
def big_city():
    """Manhaven at night: wet streets, neon, a drift."""
    kit.HAZE.update(color=(0.03, 0.035, 0.12), far=1100, most=0.9)
    town((9000, 40), 560, wet=1, snow=0.0, winter=False, night=1.0, lamps=1500, plants_near=200)
    c = car("Nebula", (0, 6, 0), 180 + 48, color="#2a3dff", steer=28, spin=50, inside=300, lights=2.5)
    driver(c, "grin", look=(0.03, 0), head=(0, 0, -14), head_size=1.25)
    for y in (-5, 0, 5):
        light((0, y, 0.45), 420, "#18d8ff", 1.0, parent=c, kind="POINT")
    for s in (-1, 1):
        flames(c, s * 1.5, -8.4, 1.4, 4.4, 9, ("#7fd8ff", "#ffffff"))
        smoke((s * 3.3, -5, 0.4), (7, -5, 4), 13, (1.4, 6), "#b9a4ff" if s > 0 else "#7fd0ff", 0.55, 0.55, 0.3, c)
    chase = car("Summit", (-13, 47, 0), 180 - 14, color="#101116", accent="#0c0d10", tint=0.6, inside=0, spin=40)
    car("BlackCab", (12.5, 66, 0), 180, color="#ffc21f", inside=0)
    sky(top="#070a26", low="#3a2a78", clouds=0.45, cloud="#4a3c8c", shade="#171437", seed=4, light=("#4a4ab0", 0.5))
    sun(150, 45, 0.4, "#9fb0ff")
    light((-14, -8, 9), 3200, "#ffd9c0", 6, (0, 3, 2)); light((15, 2, 7), 2600, "#ff3fb4", 6, (0, 6, 2)); light((-13, 16, 6), 2600, "#28c8ff", 6, (0, 6, 2))
    camera((-1.6, -13.5, 1.7), (0.4, 12, 5.4), 24, roll=3.5)
    return dict(exposure=1.45, bloom=0.2, saturation=1.2), [dict(text="2X PAY", at=(0.21, 0.86), size=0.21, look="green", turn=4), dict(text="IN THE NEW CITY", at=(0.212, 0.725), size=0.07, look="white", turn=4)]


# ------------------------------------------------------------------------------------------ 10
def special_delivery():
    """The customer did ask for it quickly."""
    t = town((178, 303), 330, snow=0.35, skip=("PicketFence", "Fence", "RailFence", "HouseFarm"))
    land("#7d8a58", 0.6); mountains(0, 800, 380, 75, 12)
    van = car("DeliveryVan", (-3.2, 26, 5.2), 180 - 20, pitch=-6, roll=10, spin=50, steer=10, inside=600, lights=2.0, tint=0.03)
    driver(van, "happy", look=(0.03, -0.03), head_size=1.6, drop=-0.7, ahead=0.9)
    white = mat("#f6f7fa", 0.6)
    for i in range(-22, 23):  # the fence, and the gap the van leaves in it
        x = i * 1.25
        if -9 < x < 3.5:
            continue
        box((0.75, 0.18, 3.0), (x, 22, 1.5), white, 0.05); box((0.36, 0.17, 0.36), (x, 22, 3.05), white, 0.02, (0, 45, 0))
    for z in (0.9, 2.3):
        box((18.6, 0.16, 0.34), (-18.5, 22.15, z), white, 0.03); box((24, 0.16, 0.34), (15.8, 22.15, z), white, 0.03)
    for i in range(20):
        box((0.75, 0.18, random.uniform(1.2, 3.0)), (random.uniform(-10, 5), random.uniform(11, 21), random.uniform(0.6, 6.5)), white, 0.05, [random.uniform(0, 360) for _ in range(3)])
    box((9, 40, 0.1), (2, 8, -0.28), mat("#b9b4aa", 0.85), 0)
    person((4.0, 8.2, 2.15), 180 + 14, role="customer", mood="shock", style="long", hair_color="#5a2f1a", shirt="#3f8fe0", trousers="#38405a", head=(-6, 8, 0),
           hands=((-0.98, 0.75, 2.9), (0.98, 0.75, 2.9)), poles=((-1, 0.4, -0.6), (1, 0.4, -0.6)), head_size=1.6, scale=1.25, look=(0.0, 0.0))
    for p, r, k, f in (((-3.6, 9, 3.4), (30, 20, 12), 2.5, True), ((-8.4, 14, 9.0), (50, 30, 60), 2.2, False), ((8.8, 15, 9.6), (20, 50, 30), 2.2, False), ((1.6, 15, 12.4), (65, 10, 20), 1.9, True), ((-10, 10, 3.0), (10, 60, 45), 1.8, False)):
        parcel(k, p, r, None, f)
    for s in (-1, 1):
        smoke((s * 5 - 2, 31, 0.6), (s * 6, -3, 3), 9, (2, 5), "#ffffff", 0.95, 0.6, 0.3)
    sky(top="#1a66e0", low="#c4e4ff", clouds=0.55, seed=19); sun(-150, 40, 4.4, "#fff0d2")
    light((-9, -8, 9), 1500, "#ffffff", 8, (1, 12, 4))
    camera((0.2, -4.2, 3.6), (0, 12, 5.35), 27, roll=-4, focus=(3.5, 7.5, 5), fstop=5)
    return dict(), []


SCENES = dict(getaway=getaway, tug_of_war=tug_of_war, payday=payday, snow_drift=snow_drift, abduction=abduction, upgrade=upgrade, behind_the_wheel=behind_the_wheel, overloaded=overloaded, big_city=big_city, special_delivery=special_delivery)
