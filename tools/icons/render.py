"""Models and renders the UI icon set.
blender -b --factory-startup -P tools/icons/render.py -- <out dir> [part/parts | names...]
Each icon is a glossy toy-like model about 2 units across, seen from the front, a little above and to the right.
x is right, z is up, and negative y is towards the viewer.
"""
import bpy, math, os, sys
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
OUT = args[0]
PIXELS = 256
pi, sin, cos = math.pi, math.sin, math.cos

GOLD, YELLOW, ORANGE, RED, PINK = "FFB81C", "FFD83A", "FF8420", "F23B3B", "FF5CA8"
PURPLE, BLUE, SKY, GREEN, DARKGREEN = "8F56F5", "2487F0", "57C4FF", "3CCB4E", "1F9A3C"
WHITE, CREAM, GREY, STEEL, DARK, CARD, TAPE = "FFFFFF", "FFF1D6", "9AA8C4", "C7D1E4", "2B3350", "D9975A", "F4D3A4"


def linear(h):
    out = []
    for i in (0, 2, 4):
        v = int(h[i:i + 2], 16) / 255
        out.append(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4)
    return (*out, 1)


materials = {}
def material(color, shine=False):
    key = (color, shine)
    if key not in materials:
        m = bpy.data.materials.new(color)
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = linear(color)
        b.inputs["Roughness"].default_value = 0.22 if shine else 0.36
        b.inputs["Metallic"].default_value = 0.35 if shine else 0
        b.inputs["Coat Weight"].default_value = 0.35
        b.inputs["Emission Color"].default_value = linear(color)
        b.inputs["Emission Strength"].default_value = 0.16  # keeps shadows colourful
        m.use_nodes = True
        materials[key] = m
    return materials[key]


def finish(o, color, bevel, rot, shine=False, smooth=True):
    o.data.materials.append(material(color, shine))
    if bevel:
        b = o.modifiers.new("b", "BEVEL")
        b.width, b.segments, b.limit_method, b.angle_limit = bevel, 4, "ANGLE", math.radians(40)
    o.rotation_euler = [math.radians(a) for a in rot]
    if smooth:
        for p in o.data.polygons:
            p.use_smooth = True
        w = o.modifiers.new("w", "WEIGHTED_NORMAL")
        w.keep_sharp = True
    return o


def mesh(verts, faces, at):
    me = bpy.data.meshes.new("m")
    me.from_pydata(verts, [], faces)
    me.update()
    o = bpy.data.objects.new("m", me)
    o.location = at
    bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    return o


def box(at, size, color, bevel=0.08, rot=(0, 0, 0), shine=False):
    x, y, z = [s / 2 for s in size]
    v = [(a * x, b * y, c * z) for a in (-1, 1) for b in (-1, 1) for c in (-1, 1)]
    f = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    return finish(mesh(v, f, at), color, bevel, rot, shine)


def poly(points, depth, color, at=(0, 0, 0), bevel=0.06, rot=(0, 0, 0), shine=False):
    """A flat outline in x/z given thickness in y."""
    n = len(points)
    v = [(x, -depth / 2, z) for x, z in points] + [(x, depth / 2, z) for x, z in points]
    f = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    return finish(mesh(v, f, at), color, bevel, rot, shine)


def lathe(profile, color, at=(0, 0, 0), rot=(0, 0, 0), shine=False, n=48, bevel=0):
    """Spins (radius, z) pairs about z."""
    v, f = [], []
    for r, z in profile:
        v += [(max(r, 0.0005) * cos(2 * pi * i / n), max(r, 0.0005) * sin(2 * pi * i / n), z) for i in range(n)]
    for k in range(len(profile) - 1):
        for i in range(n):
            j = (i + 1) % n
            f.append((k * n + i, k * n + j, (k + 1) * n + j, (k + 1) * n + i))
    f += [tuple(range(n - 1, -1, -1)), tuple(range((len(profile) - 1) * n, len(profile) * n))]
    return finish(mesh(v, f, at), color, bevel, rot, shine)


def disc(at, r, depth, color, bevel=0.06, shine=False, rot=(0, 0, 0)):
    """A coin facing the viewer."""
    return lathe([(r, -depth / 2), (r, depth / 2)], color, at, (90 + rot[0], rot[1], rot[2]), shine, bevel=bevel)


def can(at, r, h, color, bevel=0.06, rot=(0, 0, 0), shine=False):
    return lathe([(r, -h / 2), (r, h / 2)], color, at, rot, shine, bevel=bevel)


def ball(at, size, color, shine=False):
    p = [(cos(a), sin(a)) for a in [(-pi / 2) + pi * i / 20 for i in range(21)]]
    o = lathe(p, color, at, shine=shine)
    o.scale = size if isinstance(size, tuple) else (size,) * 3
    return o


def ring(at, R, r, color, start=0, end=360, rot=(0, 0, 0), shine=False, squash=1):
    """A tube bent round in the x/z plane."""
    n, k, v, f = 48, 16, [], []
    full = end - start >= 360
    for i in range(n if full else n + 1):
        a = math.radians(start + (end - start) * i / n)
        for j in range(k):
            b = 2 * pi * j / k
            v.append(((R + r * cos(b)) * cos(a), r * sin(b) * squash, (R + r * cos(b)) * sin(a)))
    rows = n if full else n + 1
    for i in range(n if full else n):
        for j in range(k):
            a, b = i * k, ((i + 1) % rows) * k
            f.append((a + j, a + (j + 1) % k, b + (j + 1) % k, b + j))
    if not full:
        f += [tuple(range(k)), tuple(range(n * k, (n + 1) * k))]
    return finish(mesh(v, f, at), color, 0, rot, shine)


def text(s, at, size, color, depth=0.06, weight=0.035):
    c = bpy.data.curves.new("t", "FONT")
    c.body, c.size, c.extrude, c.bevel_depth, c.align_x, c.align_y, c.offset = s, size, depth, 0.01, "CENTER", "CENTER", weight
    o = bpy.data.objects.new("t", c)
    o.data.materials.append(material(color))
    o.location, o.rotation_euler = at, (pi / 2, 0, 0)
    bpy.context.collection.objects.link(o)


def circle(r, n=40, cx=0, cz=0, a0=0, a1=360):
    full = a1 - a0 >= 360
    return [(cx + r * cos(math.radians(a0 + (a1 - a0) * i / (n if full else n - 1))), cz + r * sin(math.radians(a0 + (a1 - a0) * i / (n if full else n - 1)))) for i in range(n)]


def rounded(w, h, r):
    out = []
    for cx, cz, a in ((w / 2 - r, h / 2 - r, 0), (-w / 2 + r, h / 2 - r, 90), (-w / 2 + r, -h / 2 + r, 180), (w / 2 - r, -h / 2 + r, 270)):
        out += circle(r, 8, cx, cz, a, a + 90)
    return out


def starshape(R, r, n=5):
    return [((R if i % 2 == 0 else r) * cos(pi / 2 + i * pi / n), (R if i % 2 == 0 else r) * sin(pi / 2 + i * pi / n)) for i in range(2 * n)]


def heartshape(s):
    out = []
    for i in range(48):
        t = 2 * pi * i / 48
        out.append((s * 16 * sin(t) ** 3 / 17, s * (13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t) + 2) / 17))
    return out


BOLT = [(0.12, 1), (-0.62, -0.12), (-0.08, -0.12), (-0.22, -1), (0.62, 0.2), (0.1, 0.2), (0.42, 1)]
def bolt(at, s, color=YELLOW, depth=0.3):
    poly([(x * s, z * s) for x, z in BOLT], depth, color, at, 0.05 * s)


def parcel(at, s, color=CARD, tape=TAPE, turn=28):
    box(at, (s, s, s * 0.86), color, 0.06 * s, (0, 0, turn))
    box((at[0], at[1], at[2] + 0.004), (s * 0.22, s * 1.015, s * 0.875), tape, 0.05 * s, (0, 0, turn))


def wheel(at, r, w=0.3, hub=STEEL):
    disc(at, r, w, DARK, 0.09)
    disc((at[0], at[1] - w / 2, at[2]), r * 0.55, 0.08, hub, 0.03, True)


# --- the icons -----------------------------------------------------------------------------------
def cash():
    for i in range(3):
        box((0.03 * i, 0, -0.38 + i * 0.3), (1.9, 1.05, 0.24), [DARKGREEN, "2CB345", GREEN][i], 0.05, (0, 0, 14 - i * 3))
    box((0.06, 0, 0.225), (0.42, 1.09, 0.3), CREAM, 0.04, (0, 0, 8))
    lathe([(0.2, 0), (0.2, 0.06)], GOLD, (0.06, 0, 0.37), shine=True, bevel=0.02)

def coin():
    disc((0, 0, 0), 0.98, 0.3, GOLD, 0.08, True)
    disc((0, -0.13, 0), 0.76, 0.08, YELLOW, 0.03)
    text("£", (0, -0.2, 0), 1.35, "E08A00", 0.05)

def boxicon():
    parcel((0, 0, 0), 1.35)
    box((0.42, -0.62, -0.22), (0.42, 0.03, 0.28), WHITE, 0.01, (0, 0, 28))

def express():
    disc((0, 0, -0.12), 0.86, 0.36, ORANGE, 0.09)
    disc((0, -0.17, -0.12), 0.66, 0.08, WHITE, 0.03)
    box((0, 0, 0.86), (0.26, 0.24, 0.26), DARK, 0.05)
    box((0, 0, 1.02), (0.5, 0.3, 0.18), ORANGE, 0.06)
    box((0.7, 0, 0.62), (0.3, 0.22, 0.2), DARK, 0.05, (0, 45, 0))
    bolt((0, -0.28, -0.12), 0.55, "FFB400", 0.16)

def truck():
    box((-0.32, 0.1, 0.2), (1.35, 0.9, 1.05), PURPLE, 0.09)
    box((-0.32, -0.36, 0.2), (0.95, 0.04, 0.2), WHITE, 0.02)
    poly([(0, -0.5), (0.72, -0.5), (0.72, 0.02), (0.5, 0.42), (0, 0.42)], 0.88, YELLOW, (0.4, 0.1, 0.02), 0.08)
    poly([(0.14, 0.02), (0.6, 0.02), (0.46, 0.32), (0.14, 0.32)], 0.05, SKY, (0.4, -0.35, 0.02), 0.02)
    box((0.02, 0.1, -0.42), (2.1, 0.8, 0.2), DARK, 0.05)
    wheel((-0.6, -0.3, -0.55), 0.29); wheel((0.66, -0.3, -0.55), 0.29)

def crown():
    poly([(-0.92, -0.45), (0.92, -0.45), (1.0, 0.62), (0.48, 0.12), (0, 0.86), (-0.48, 0.12), (-1.0, 0.62)], 0.5, GOLD, (0, 0, 0), 0.09, shine=True)
    box((0, 0, -0.58), (1.95, 0.62, 0.32), "F59B00", 0.09, shine=True)
    for x, z, c in ((-1.0, 0.7, RED), (0, 0.95, RED), (1.0, 0.7, RED)):
        ball((x, 0, z), 0.17, c)
    for x, c in ((-0.55, SKY), (0, RED), (0.55, SKY)):
        ball((x, -0.3, -0.58), (0.13, 0.09, 0.13), c)

def multi():
    parcel((-0.5, 0.1, -0.5), 0.82, turn=20)
    parcel((0.48, 0, -0.52), 0.78, "C67F42", turn=32)
    parcel((0, 0.05, 0.16), 0.68, turn=26)
    ball((0.0, -0.1, 0.98), 0.3, RED)
    lathe([(0, 0), (0.26, 0.42)], RED, (0.0, -0.1, 0.5))
    ball((0.0, -0.36, 1.0), 0.11, WHITE)

def fragile():
    p = [(0.3, -1), (0.36, -0.94), (0.5, -0.72), (0.7, -0.35), (0.74, 0), (0.62, 0.32), (0.36, 0.56), (0.28, 0.7), (0.34, 0.86), (0.46, 0.96), (0.42, 1.0), (0.3, 0.94)]
    lathe(p, "F2643D")
    lathe([(0.715, -0.32), (0.77, -0.16), (0.765, 0.1), (0.7, 0.2)], CREAM)
    lathe([(0.755, -0.16), (0.8, -0.1), (0.79, 0.02), (0.75, 0.06)], SKY)
    for s in (-1, 1):
        ring((s * 0.56, 0, 0.48), 0.26, 0.075, "F2643D", 0, 360)

def safe():
    box((0, 0.1, 0.05), (1.75, 1.2, 1.65), "5B6E9C", 0.14)
    box((0, -0.5, 0.05), (1.4, 0.12, 1.3), "8296C6", 0.06)
    disc((-0.12, -0.62, 0.05), 0.42, 0.14, STEEL, 0.05, True)
    for a in (0, 60, 120):
        box((-0.12, -0.72, 0.05), (0.98, 0.08, 0.12), GOLD, 0.04, (0, a, 0), True)
    disc((-0.12, -0.78, 0.05), 0.16, 0.1, GOLD, 0.03, True)
    box((0.55, -0.6, 0.05), (0.12, 0.12, 0.6), GOLD, 0.04, shine=True)
    for x in (-0.55, 0.55):
        box((x, 0, -0.86), (0.34, 0.9, 0.2), DARK, 0.05)

def carshape(color, big=False, badge=False):
    y = 0.28 if big else 0
    poly([(-1.05, -0.3), (1.05, -0.3), (1.08, 0.02), (0.92, 0.16), (0.52, 0.22), (0.2, 0.62), (-0.55, 0.62), (-0.86, 0.22), (-1.05, 0.16)], 1.0, color, (0, 0.1, y), 0.12)
    poly([(-0.5, 0.24), (-0.18, 0.24), (-0.18, 0.5), (-0.44, 0.5)], 0.05, SKY, (0, -0.41, y), 0.02)
    poly([(-0.08, 0.24), (0.36, 0.24), (0.13, 0.5), (-0.08, 0.5)], 0.05, SKY, (0, -0.41, y), 0.02)
    ball((0.98, -0.25, y + 0.02), (0.1, 0.16, 0.1), YELLOW)
    box((-1.04, -0.2, y + 0.02), (0.06, 0.24, 0.14), RED, 0.02)
    r = 0.46 if big else 0.31
    for x in (-0.6, 0.62):
        wheel((x, -0.34, -0.36 if not big else -0.42), r, 0.36)
    if badge:
        bolt((-0.12, -0.46, y + 0.0), 0.28, YELLOW, 0.08)

def car(): carshape(RED)
def ev(): carshape(BLUE, badge=True)
def monster(): carshape(ORANGE, True)

def gift():
    box((0, 0, -0.25), (1.4, 1.4, 1.1), PINK, 0.07, (0, 0, 28))
    box((0, 0, 0.36), (1.58, 1.58, 0.34), "FF7DBB", 0.07, (0, 0, 28))
    box((0, 0, -0.02), (0.32, 1.62, 1.12), YELLOW, 0.04, (0, 0, 28))
    box((0, 0, -0.02), (1.62, 0.32, 1.12), YELLOW, 0.04, (0, 0, 28))
    for s in (-1, 1):
        ring((s * 0.3, 0, 0.72), 0.23, 0.1, YELLOW, rot=(0, s * -30, 0), squash=1.6)
    ball((0, -0.02, 0.62), 0.15, YELLOW)

def trophy():
    lathe([(0.12, -0.4), (0.16, -0.2), (0.5, 0.05), (0.7, 0.45), (0.74, 0.95), (0.66, 0.97), (0.6, 0.5)], GOLD, shine=True)
    lathe([(0.65, 0.88), (0.66, 0.9)], "E08A00")
    for s in (-1, 1):
        ring((s * 0.74, 0, 0.5), 0.27, 0.08, GOLD, shine=True)
    can((0, 0, -0.5), 0.17, 0.3, GOLD, 0.03, shine=True)
    can((0, 0, -0.66), 0.4, 0.14, GOLD, 0.04, shine=True)
    box((0, 0, -0.88), (1.05, 0.9, 0.34), "7A4A2A", 0.06)
    poly(starshape(0.27, 0.12), 0.1, WHITE, (0, -0.68, 0.5), 0.02)

def depot():
    box((0, 0.1, -0.3), (1.8, 1.2, 1.2), CREAM, 0.05)
    poly([(-1.08, 0.24), (1.08, 0.24), (1.08, 0.42), (0, 0.98), (-1.08, 0.42)], 1.4, PURPLE, (0, 0.08, 0), 0.06)
    box((0, -0.5, -0.45), (1.1, 0.1, 0.85), "5B6E9C", 0.03)
    for i in range(4):
        box((0, -0.57, -0.75 + i * 0.21), (1.0, 0.06, 0.14), STEEL, 0.03)
    disc((0, -0.64, 0.56), 0.17, 0.08, YELLOW, 0.02)

def cart():
    poly([(-0.62, 0.42), (0.95, 0.42), (0.72, -0.28), (-0.44, -0.28)], 0.9, GREEN, (0.05, 0, 0.1), 0.09)
    for x in (-0.3, 0.08, 0.46):
        box((x + 0.06, -0.46, 0.17), (0.1, 0.05, 0.44), WHITE, 0.03)
    box((-0.82, 0, 0.72), (0.5, 0.16, 0.15), DARK, 0.06)
    box((-0.6, 0, 0.36), (0.14, 0.16, 0.8), DARK, 0.05, (0, -12, 0))
    box((0.1, 0, -0.42), (1.2, 0.5, 0.12), DARK, 0.05)
    wheel((-0.32, -0.25, -0.7), 0.21, 0.22); wheel((0.6, -0.25, -0.7), 0.21, 0.22)

def refresh():
    for turn in (0, 180):
        a = math.radians(turn)
        ring((0, 0, 0), 0.68, 0.17, BLUE if turn == 0 else SKY, 20 + turn, 145 + turn)
        x, z = 0.68 * cos(a + math.radians(12)), 0.68 * sin(a + math.radians(12))
        poly([(-0.38, 0.12), (0.38, 0.12), (0, -0.42)], 0.34, BLUE if turn == 0 else SKY, (x, 0, z), 0.05, (0, -turn - 8, 0))

def lock():
    ring((0, 0, 0.22), 0.46, 0.14, STEEL, 0, 180, shine=True)
    for x in (-0.46, 0.46):
        can((x, 0, 0.08), 0.14, 0.34, STEEL, 0, shine=True)
    box((0, 0, -0.42), (1.5, 0.7, 1.05), GOLD, 0.14, shine=True)
    disc((0, -0.35, -0.34), 0.16, 0.08, DARK, 0.02)
    box((0, -0.35, -0.55), (0.13, 0.08, 0.36), DARK, 0.03)

def badge(color):
    disc((0, 0, 0), 0.96, 0.34, color, 0.1)

def check():
    badge(GREEN)
    poly([(-0.58, 0.0), (-0.36, 0.22), (-0.12, -0.04), (0.4, 0.5), (0.6, 0.28), (-0.12, -0.46)], 0.16, WHITE, (0, -0.22, 0), 0.04)

def cross():
    badge(RED)
    for a in (45, -45):
        box((0, -0.22, 0), (1.15, 0.16, 0.3), WHITE, 0.05, (0, a, 0))

def warn():
    poly([(-1.0, -0.72), (1.0, -0.72), (0, 0.98)], 0.36, "FFA51E", (0, 0, 0), 0.16)
    box((0, -0.22, 0.05), (0.2, 0.12, 0.62), WHITE, 0.05)
    ball((0, -0.22, -0.46), (0.13, 0.08, 0.13), WHITE)

def info():
    poly([(-0.55, -0.24), (0.55, -0.66), (0.55, 0.66), (-0.55, 0.24)], 0.7, BLUE, (0.12, 0, 0.12), 0.08)
    box((-0.62, 0, 0.12), (0.4, 0.62, 0.62), WHITE, 0.09)
    box((-0.42, 0, -0.4), (0.26, 0.34, 0.6), DARK, 0.07, (0, -12, 0))
    ring((0.72, 0, 0.12), 0.42, 0.08, YELLOW, -50, 50)

def star(): poly(starshape(1.02, 0.5), 0.5, YELLOW, (0, 0, -0.06), 0.12)
def heart(): poly(heartshape(1.0), 0.6, "FF3D5E", (0, 0, 0), 0.18)
def boltsolo(): bolt((0, 0, 0), 1.0, YELLOW, 0.45)

def letter():
    box((0, 0, 0), (1.95, 0.3, 1.35), WHITE, 0.08)
    poly([(-0.92, 0.6), (0.92, 0.6), (0, -0.16)], 0.12, "FFD0E3", (0, -0.17, 0), 0.04)
    poly(heartshape(0.36), 0.16, "FF3D5E", (0, -0.28, 0.02), 0.05)

def person(x, y, s, color, cap=None):
    lathe([(0.62 * s, -0.55 * s), (0.62 * s, -0.25 * s), (0.5 * s, 0.05 * s), (0.2 * s, 0.24 * s)], color, (x, y, -0.35), bevel=0.04)
    ball((x, y, 0.36 * s - 0.05 + 0.05), 0.42 * s, "FFCB9A")
    if cap:
        lathe([(0.45 * s, 0.0), (0.44 * s, 0.16 * s), (0.3 * s, 0.38 * s), (0.02, 0.45 * s)], cap, (x, y, 0.44 * s))
        ball((x, y - 0.42 * s, 0.46 * s), (0.36 * s, 0.32 * s, 0.05 * s), cap)

def friends():
    person(0.46, 0.3, 0.92, GREEN)
    person(-0.38, -0.2, 1.08, BLUE)

def courier():
    person(0, 0, 1.3, ORANGE, RED)

def note(turn, y, paper="CFE3C4", ink="17613A"):
    """One printed banknote fanned out from its lower left corner."""
    e = bpy.data.objects.new("e", None)
    bpy.context.collection.objects.link(e)
    before = set(bpy.data.objects)
    def sheet(shape, out, color, at=(0.95, 0.5)):
        poly(shape, 0.012, color, (at[0], -out, at[1]), 0)
    sheet(rounded(1.9, 1.0, 0.05), 0, paper)
    sheet(rounded(1.76, 0.86, 0.04), 0.008, ink)
    sheet(rounded(1.68, 0.78, 0.03), 0.016, "5FA777")
    sheet(rounded(1.2, 0.7, 0.2), 0.024, "93C79B")
    sheet(circle(0.29), 0.032, ink)
    sheet(circle(0.25), 0.04, paper)
    text("£", (0.95, -0.05, 0.49), 0.42, ink, 0.004, 0.006)
    for x, z in ((0.26, 0.24), (1.64, 0.76), (0.26, 0.76), (1.64, 0.24)):
        sheet(circle(0.075), 0.032, ink, (x, z))
    for o in set(bpy.data.objects) - before:
        o.parent = e
    e.rotation_euler = (0, math.radians(-turn), 0)
    e.location = (-0.95, y, -0.55)

def double():
    """2x cash: a fan of notes and a dial that says 2x"""
    for i, turn in enumerate((46, 25, 4)):
        note(turn, 0.3 - i * 0.13)
    at = (0.55, -0.3, -0.5)
    disc(at, 0.56, 0.16, "D9A441", 0.04, True)
    disc((at[0], at[1] - 0.07, at[2]), 0.47, 0.08, "1B1F2A", 0.02)
    text("2x", (at[0], at[1] - 0.13, at[2] + 0.02), 0.62, "FFD27A", 0.02, 0.015)

FLAME = [(0, 1.05), (0.2, 0.62), (0.52, 0.28), (0.7, -0.15), (0.64, -0.6), (0.34, -0.92), (0, -1.0), (-0.34, -0.92), (-0.64, -0.6), (-0.7, -0.12), (-0.5, 0.3), (-0.34, 0.12), (-0.22, 0.5)]
def flame():
    poly(FLAME, 0.5, "FF5A1F", (0, 0, 0), 0.15)
    poly([(x * 0.58, z * 0.58 - 0.34) for x, z in FLAME], 0.3, "FFC21E", (0, -0.24, 0), 0.09)

def wrench():
    r = (0, 42, 0)
    box((0, 0, -0.2), (0.38, 0.28, 1.5), STEEL, 0.09, r, True)
    a = math.radians(42)
    x, z = sin(a) * 0.62, cos(a) * 0.62 - 0.2
    head = [(-0.46, 0.0), (-0.3, -0.36), (0.3, -0.36), (0.46, 0.0), (0.42, 0.4), (0.2, 0.52), (0.18, 0.12), (-0.18, 0.12), (-0.2, 0.52), (-0.42, 0.4)]
    poly(head, 0.32, STEEL, (x + 0.08, 0, z + 0.08), 0.07, r, True)
    disc((-sin(a) * 0.7, 0, -cos(a) * 0.7 - 0.2), 0.34, 0.3, RED, 0.07)
    disc((-sin(a) * 0.7, -0.15, -cos(a) * 0.7 - 0.2), 0.14, 0.06, DARK, 0.02)

def tyre():
    disc((0, 0.05, 0), 0.98, 0.6, DARK, 0.16)
    disc((0, -0.27, 0), 0.6, 0.1, STEEL, 0.04, True)
    for i in range(5):
        a = i * 72
        poly([(-0.1, 0.12), (0.1, 0.12), (0.15, 0.5), (-0.15, 0.5)], 0.08, DARK, (0, -0.32, 0), 0.02, (0, a, 0))
    disc((0, -0.36, 0), 0.14, 0.1, RED, 0.03)

def brake():
    disc((0, 0.05, 0), 0.95, 0.16, STEEL, 0.04, True)
    disc((0, -0.08, 0), 0.42, 0.2, "7B8AAD", 0.05, True)
    for i in range(10):
        a = 2 * pi * i / 10
        disc((0.68 * cos(a), -0.05, 0.68 * sin(a)), 0.07, 0.06, DARK, 0)
    poly(circle(1.06, 14, 0, 0, -48, 48) + circle(0.5, 14, 0, 0, 48, -48), 0.5, RED, (0, 0, 0), 0.08)

def nitro():
    e = bpy.data.objects.new("e", None)
    bpy.context.collection.objects.link(e)
    before = set(bpy.data.objects)
    lathe([(0.4, -0.95), (0.48, -0.85), (0.48, 0.3), (0.36, 0.52), (0.18, 0.6), (0.18, 0.7)], BLUE)
    lathe([(0.49, -0.45), (0.5, -0.43), (0.5, 0.03), (0.49, 0.05)], WHITE)
    can((0, 0, 0.74), 0.22, 0.14, STEEL, 0.03, shine=True)
    box((0.14, 0, 0.92), (0.56, 0.2, 0.16), RED, 0.05)
    bolt((0, -0.5, -0.2), 0.23, ORANGE, 0.06)
    for o in set(bpy.data.objects) - before:
        o.parent = e
    e.rotation_euler = (0, math.radians(18), 0)

def spray():
    can((0.12, 0, -0.35), 0.5, 1.2, PINK, 0.07)
    lathe([(0.505, 0), (0.51, 0.02), (0.51, 0.4), (0.505, 0.42)], WHITE, (0.12, 0, -0.6))
    lathe([(0.46, 0), (0.24, 0.24), (0.2, 0.26)], STEEL, (0.12, 0, 0.25), shine=True)
    can((0.12, 0, 0.6), 0.17, 0.26, DARK, 0.04)
    for x, z, r, c in ((-0.35, 0.68, 0.12, SKY), (-0.68, 0.86, 0.17, PURPLE), (-0.7, 0.48, 0.16, YELLOW), (-0.98, 0.68, 0.13, GREEN)):
        ball((x, 0, z), r, c)

def medal():
    poly([(-0.62, 1.0), (-0.12, 1.0), (0.24, 0.15), (-0.18, 0.05)], 0.1, BLUE, (0, 0.05, 0), 0.02)
    poly([(0.62, 1.0), (0.12, 1.0), (-0.24, 0.15), (0.18, 0.05)], 0.1, RED, (0, 0, 0), 0.02)
    disc((0, -0.08, -0.36), 0.64, 0.24, GOLD, 0.07, True)
    disc((0, -0.18, -0.36), 0.48, 0.06, YELLOW, 0.02)
    poly(starshape(0.36, 0.16), 0.1, "F08A00", (0, -0.24, -0.38), 0.02)

def book():
    box((0, 0, 0), (1.5, 0.5, 1.85), "E8442E", 0.08)
    box((0.08, 0, -0.02), (1.5, 0.34, 1.68), CREAM, 0.03)
    box((0, -0.24, 0), (1.52, 0.1, 1.88), "E8442E", 0.06)
    box((-0.6, -0.27, 0), (0.18, 0.1, 1.88), "B52E1E", 0.03)
    poly(heartshape(0.42), 0.12, WHITE, (0.14, -0.32, 0.12), 0.04)

def tag():
    poly([(-1.0, 0.0), (-0.52, 0.52), (0.95, 0.52), (0.95, -0.52), (-0.52, -0.52)], 0.26, ORANGE, (0, 0, 0), 0.09, (0, -24, 0))
    a = math.radians(24)
    disc((-0.58 * cos(a), -0.14, -0.58 * sin(a)), 0.15, 0.06, WHITE, 0.02)
    poly(starshape(0.34, 0.15), 0.12, WHITE, (0.28 * cos(a), -0.17, 0.28 * sin(a)), 0.03, (0, -24, 0))

def siren():
    can((0, 0, -0.7), 0.88, 0.3, DARK, 0.08)
    lathe([(0.66, -0.58), (0.66, 0.05), (0.55, 0.36), (0.3, 0.54), (0.01, 0.58)], RED)
    ball((-0.22, -0.52, 0.12), (0.1, 0.05, 0.24), "FFB3B3")
    for a in (-55, 0, 55):
        r = math.radians(a)
        box((sin(r) * 0.98, 0, cos(r) * 0.86 + 0.06), (0.15, 0.15, 0.34), YELLOW, 0.05, (0, a, 0))

def flag():
    can((-0.78, 0, -0.05), 0.08, 2.1, STEEL, 0.02, shine=True)
    ball((-0.78, 0, 1.02), 0.13, GOLD, True)
    for i in range(5):
        for j in range(4):
            box((-0.54 + i * 0.34, 0.07 * sin(i * 1.2), 0.74 - j * 0.3), (0.345, 0.1, 0.305), WHITE if (i + j) % 2 else DARK, 0)

def rain():
    for x, z, r in ((-0.5, 0.3, 0.42), (0.05, 0.52, 0.55), (0.56, 0.3, 0.4)):
        ball((x, 0, z), r, WHITE)
    box((0.02, 0, 0.12), (1.5, 0.7, 0.42), WHITE, 0.2)
    for x, z in ((-0.5, -0.5), (0.02, -0.72), (0.54, -0.5)):
        ball((x, 0, z), 0.15, BLUE)
        lathe([(0.14, 0), (0.01, 0.34)], BLUE, (x, 0, z + 0.04))

def chart():
    for x, h, c in ((-0.66, 0.6, SKY), (0, 0.95, BLUE), (0.66, 1.4, GREEN)):
        box((x, 0, -0.9 + h / 2), (0.5, 0.5, h), c, 0.07)
    e = [(-0.95, 0.1), (-0.2, 0.55), (0.35, 0.85)]
    box((-0.42, -0.1, 0.5), (1.15, 0.2, 0.17), RED, 0.05, (0, -30, 0))
    poly([(-0.26, 0), (0.26, 0), (0, 0.4)], 0.24, RED, (0.06, -0.1, 0.77), 0.04, (0, 60, 0))

def phone():
    box((0, 0, 0), (1.1, 0.24, 1.95), DARK, 0.12)
    box((0, -0.12, 0.04), (0.92, 0.06, 1.6), SKY, 0.05)
    for i in range(3):
        ring((0, -0.18, -0.28), 0.2 + i * 0.24, 0.06, WHITE, 42, 138)
    ball((0, -0.18, -0.28), 0.1, WHITE)

def briefcase():
    ring((0, 0, 0.5), 0.3, 0.09, DARK, 0, 180)
    box((0, 0, -0.18), (1.95, 0.62, 1.35), "A5622E", 0.12)
    box((0, 0, 0.02), (1.98, 0.65, 0.13), "7A4420", 0.03)
    box((0, -0.32, -0.02), (0.36, 0.1, 0.34), GOLD, 0.05, shine=True)

def goldbars():
    def bar(x, z):
        poly([(-0.5, -0.2), (0.5, -0.2), (0.38, 0.2), (-0.38, 0.2)], 1.1, GOLD, (x, 0, z), 0.05, (0, 0, 12), True)
    bar(-0.52, -0.5); bar(0.52, -0.5); bar(0, -0.06)
    ball((0.7, -0.4, 0.46), 0.05, WHITE)
    poly(starshape(0.24, 0.07, 4), 0.05, WHITE, (0.42, -0.6, 0.52), 0.01)

def saver():
    can((0, 0, -0.25), 0.46, 1.3, RED, 0.14)
    lathe([(0.465, 0), (0.47, 0.02), (0.47, 0.4), (0.465, 0.42)], WHITE, (0, 0, -0.5))
    can((0, 0, 0.52), 0.16, 0.24, DARK, 0.03)
    box((0.08, 0, 0.72), (0.7, 0.2, 0.15), DARK, 0.05, (0, -10, 0))
    ring((0.32, 0, 0.12), 0.5, 0.07, DARK, -40, 90)

def bulb():
    lathe([(0.3, -0.42), (0.36, -0.2), (0.62, 0.12), (0.7, 0.42), (0.58, 0.8), (0.3, 1.0), (0.01, 1.05)], YELLOW)
    for i in range(3):
        can((0, 0, -0.52 - i * 0.16), 0.3 - i * 0.03, 0.12, STEEL, 0.04, shine=True)
    ball((-0.25, -0.55, 0.6), (0.1, 0.05, 0.2), WHITE)

def gauge():
    disc((0, 0, -0.05), 0.98, 0.34, DARK, 0.09)
    disc((0, -0.15, -0.05), 0.78, 0.08, WHITE, 0.02)
    for a0, a1, c in ((150, 215, GREEN), (85, 148, YELLOW), (-35, 83, RED)):
        poly(circle(0.72, 16, 0, 0, a0, a1) + circle(0.5, 16, 0, 0, a1, a0), 0.06, c, (0, -0.2, -0.05), 0.01)
    box((0.15, -0.27, 0.1), (0.1, 0.07, 0.62), DARK, 0.03, (0, 45, 0))
    disc((0, -0.27, -0.05), 0.14, 0.1, RED, 0.03)

def shield():
    p = [(0, 1.0), (0.42, 0.8), (0.85, 0.74), (0.84, 0.1), (0.62, -0.5), (0, -1.02), (-0.62, -0.5), (-0.84, 0.1), (-0.85, 0.74), (-0.42, 0.8)]
    poly(p, 0.36, STEEL, (0, 0, 0), 0.09, shine=True)
    poly([(x * 0.76, z * 0.76) for x, z in p], 0.12, BLUE, (0, -0.2, 0), 0.04)
    poly([(x * 0.42, z * 0.42) for x, z in starshape(1, 0.46)], 0.1, WHITE, (0, -0.28, 0.02), 0.02)

def clipboard():
    box((0, 0.05, -0.05), (1.5, 0.2, 1.9), "A5622E", 0.09)
    box((0, -0.08, -0.1), (1.26, 0.06, 1.6), WHITE, 0.02)
    box((0, -0.08, 0.84), (0.7, 0.24, 0.28), STEEL, 0.07, shine=True)
    for z in (0.38, -0.1, -0.58):
        poly([(-0.2, 0.0), (-0.12, 0.09), (-0.03, -0.02), (0.18, 0.2), (0.26, 0.11), (-0.03, -0.18)], 0.06, GREEN, (-0.36, -0.14, z), 0.01)
        box((0.24, -0.12, z), (0.56, 0.04, 0.13), GREY, 0.02)

def raider():
    ball((0, 0, -0.05), (0.9, 0.6, 0.88), RED)
    for s in (-1, 1):
        lathe([(0.2, 0), (0.13, 0.3), (0.01, 0.62)], "FFE3C2", (s * 0.52, 0, 0.55), (0, s * 24, 0))
        ball((s * 0.34, -0.52, 0.08), (0.2, 0.1, 0.2), WHITE)
        ball((s * 0.28, -0.61, 0.05), (0.09, 0.05, 0.1), DARK)
        box((s * 0.36, -0.6, 0.3), (0.52, 0.12, 0.13), DARK, 0.04, (0, s * -24, 0))
    poly(circle(0.42, 16, 0, 0, 180, 360), 0.12, DARK, (0, -0.55, -0.28), 0.03)
    box((0, -0.62, -0.34), (0.6, 0.08, 0.12), WHITE, 0.03)

def lunch():
    box((0, 0, -0.35), (1.8, 1.15, 0.8), "FF6A3D", 0.16)
    box((0, 0, 0.18), (1.86, 1.2, 0.36), "FF8F5E", 0.14)
    ring((0, 0, 0.36), 0.42, 0.09, DARK, 0, 180)
    box((0, -0.62, 0.02), (0.36, 0.1, 0.36), STEEL, 0.05, shine=True)
    disc((-0.55, -0.58, -0.4), 0.2, 0.06, YELLOW, 0.02); disc((0.55, -0.58, -0.4), 0.2, 0.06, YELLOW, 0.02)

def burger():
    lathe([(0.02, -0.72), (0.8, -0.72), (0.9, -0.6), (0.9, -0.42), (0.82, -0.36)], "E89A3C")
    lathe([(0.85, -0.36), (0.98, -0.28), (0.98, -0.12), (0.85, -0.06)], "7A3E1D")
    for i in range(12):
        a = 2 * pi * i / 12
        ball((0.86 * cos(a), 0.86 * sin(a), 0.0), (0.24, 0.24, 0.09), GREEN)
    lathe([(0.84, 0.04), (0.92, 0.08), (0.92, 0.14), (0.84, 0.18)], RED)
    box((0, 0, 0.1), (1.42, 1.42, 0.07), YELLOW, 0.02, (0, 0, 40))
    lathe([(0.86, 0.2), (0.95, 0.3), (0.9, 0.52), (0.7, 0.74), (0.4, 0.87), (0.01, 0.91)], "F2A84B")
    for x, y, z in ((-0.3, -0.55, 0.72), (0.25, -0.6, 0.7), (0.0, -0.35, 0.85), (-0.55, -0.2, 0.75), (0.5, -0.25, 0.78)):
        ball((x, y, z), (0.07, 0.05, 0.04), CREAM)

def dinner():
    v = lambda s, z: [(-s, -s, z), (s, -s, z), (s, s, z), (-s, s, z)]
    o = mesh(v(0.56, -0.95) + v(0.8, 0.35), [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], (0, 0, 0))
    finish(o, WHITE, 0.05, (0, 0, 24))
    for i, (x, y) in enumerate(((-0.35, 0.1), (0.05, -0.2), (0.4, 0.15), (0, 0.35), (-0.15, -0.35), (0.3, -0.3))):
        ball((x, y, 0.42), (0.34, 0.34, 0.2), YELLOW if i % 2 else "FFC05A")
    for x in (0.22, 0.46):
        can((x, 0.05, 0.95), 0.05, 1.3, "A5622E", 0.02, (0, 22, 0))

def platter():
    lathe([(0.6, -0.62), (1.0, -0.52), (1.04, -0.46), (0.95, -0.44)], STEEL, shine=True)
    lathe([(0.82, -0.45), (0.8, -0.2), (0.68, 0.12), (0.46, 0.34), (0.2, 0.45), (0.01, 0.47)], STEEL, shine=True)
    ball((0, 0, 0.58), 0.13, GOLD, True)
    lathe([(0.83, -0.46), (0.85, -0.42), (0.85, -0.34), (0.82, -0.3)], GOLD, shine=True)
    ball((-0.32, -0.56, 0.02), (0.1, 0.05, 0.16), WHITE)

def coffee():
    lathe([(0.42, -0.95), (0.46, -0.9), (0.62, 0.5)], CREAM)
    lathe([(0.51, -0.42), (0.535, -0.4), (0.6, 0.12), (0.585, 0.14)], "A5622E")
    lathe([(0.67, 0.48), (0.69, 0.52), (0.67, 0.62), (0.58, 0.66), (0.56, 0.78), (0.5, 0.82)], DARK)
    poly(heartshape(0.2), 0.08, WHITE, (0, -0.57, -0.14), 0.02)
    ring((0.8, -0.1, -0.68), 0.3, 0.14, "F2A84B")
    ring((0.8, -0.16, -0.68), 0.3, 0.11, PINK, squash=1.15)

def grocery():
    box((0, 0, -0.35), (1.3, 0.85, 1.25), CARD, 0.05, (0, 0, 16))
    ball((-0.3, 0, 0.42), (0.34, 0.3, 0.36), RED)
    ball((0.16, 0.12, 0.45), (0.28, 0.28, 0.3), ORANGE)
    for a in (-22, 0, 20):
        lathe([(0.08, 0), (0.17, 0.4), (0.12, 0.75), (0.01, 0.9)], GREEN, (0.42, 0.05, 0.2), (0, a + 8, 0))
    can((-0.04, 0.2, 0.62), 0.14, 0.9, "F2C38A", 0.1, (0, -14, 0))
    poly(circle(0.24, 24), 0.05, GREEN, (0.02, -0.47, -0.4), 0.02, (0, 0, 16))

def hamper():
    box((0, 0, -0.45), (1.7, 1.05, 0.85), "B8752F", 0.12)
    for z in (-0.72, -0.5, -0.28):
        box((0, 0, z), (1.76, 1.11, 0.1), "DFA052", 0.04)
    ring((0, 0, -0.1), 0.78, 0.09, "8A5320", 0, 180)
    ball((-0.45, 0, 0.08), 0.3, RED); ball((0.5, 0.05, 0.08), 0.3, GREEN)
    can((0.02, 0.1, 0.28), 0.17, 0.75, "7B2D5E", 0.06); can((0.02, 0.1, 0.72), 0.08, 0.3, GOLD, 0.02)
    for s in (-1, 1):
        ring((s * 0.2, -0.6, -0.3), 0.16, 0.08, PINK, rot=(0, s * -20, 0))
    ball((0, -0.66, -0.34), 0.11, PINK)

def shoes():
    poly([(-1.0, -0.42), (0.98, -0.42), (1.0, -0.12), (0.8, 0.1), (0.3, 0.26), (-0.08, 0.68), (-0.4, 0.62), (-0.6, 0.72), (-0.98, 0.66)], 0.66, RED, bevel=0.13)
    poly([(-1.06, -0.66), (0.98, -0.66), (1.1, -0.4), (1.04, -0.32), (-1.06, -0.32)], 0.76, WHITE, bevel=0.07)
    for i in range(3):
        box((0.04 + i * 0.19, 0, 0.5 - i * 0.14), (0.1, 0.62, 0.07), WHITE, 0.03, (0, 45, 0))
    poly(starshape(0.22, 0.1), 0.06, YELLOW, (-0.42, -0.34, 0.12), 0.02)

def ufo():
    """The invasion's saucer: a flat navy disc with six lit windows and a glass dome (World/Saucer.luau is the real one)."""
    def turned(rings, sides, color, shine=False):
        v = [(r * cos(2 * pi * i / sides), r * sin(2 * pi * i / sides), z) for r, z in rings for i in range(sides)]
        f = [(k * sides + i, k * sides + (i + 1) % sides, (k + 1) * sides + (i + 1) % sides, (k + 1) * sides + i) for k in range(len(rings) - 1) for i in range(sides)]
        return finish(mesh(v, f, (0, 0, 0)), color, 0, (0, 0, 0), shine, False)
    e = bpy.data.objects.new("e", None)
    bpy.context.collection.objects.link(e)
    before = set(bpy.data.objects)
    turned([(0.02, -0.34), (0.55, -0.32), (1.12, -0.1), (1.16, 0.0), (0.44, 0.27), (0.02, 0.27)], 18, "2E3F78", True)
    turned([(1.09, -0.13), (1.175, -0.06), (1.12, -0.14)], 18, "3FE0FF")
    turned([(0.52, 0.235), (0.5, 0.31), (0.4, 0.31), (0.38, 0.26)], 18, "5BE6FF")
    ball((0, 0, 0.27), (0.4, 0.4, 0.34), "BFE9FF", True)
    slope = math.atan2(0.27, 0.72)
    for i in range(6):
        a = 2 * pi * (i + 0.5) / 6
        for size, lift, color in ((0.2, 0.0, "141C38"), (0.145, 0.035, "7CEBFF")):
            pts = [(size * cos(pi * k / 3), size * sin(pi * k / 3)) for k in range(6)]
            v = [(x, y, z) for z in (-0.03, 0.035 + lift) for x, y in pts]
            f = [tuple(range(5, -1, -1)), tuple(range(6, 12))] + [(k, (k + 1) % 6, 6 + (k + 1) % 6, 6 + k) for k in range(6)]
            o = finish(mesh(v, f, (0.8 * cos(a), 0.8 * sin(a), 0.135)), color, 0, (0, 0, 0), False, False)
            o.rotation_euler = (0, slope, a)
    for o in set(bpy.data.objects) - before:
        o.parent = e
    e.rotation_euler = (math.radians(24), math.radians(-9), 0)


ICONS = [
    ("cash", cash), ("coin", coin), ("box", boxicon), ("express", express), ("truck", truck), ("crown", crown), ("multi", multi), ("fragile", fragile),
    ("safe", safe), ("car", car), ("ev", ev), ("monster", monster), ("gift", gift), ("trophy", trophy), ("depot", depot), ("cart", cart),
    ("refresh", refresh), ("lock", lock), ("check", check), ("cross", cross), ("warn", warn), ("info", info), ("star", star), ("heart", heart),
    ("bolt", boltsolo), ("letter", letter), ("friends", friends), ("courier", courier), ("double", double), ("flame", flame), ("wrench", wrench), ("tyre", tyre),
    ("brake", brake), ("nitro", nitro), ("spray", spray), ("medal", medal), ("book", book), ("tag", tag), ("siren", siren), ("flag", flag),
    ("rain", rain), ("chart", chart), ("phone", phone), ("briefcase", briefcase), ("gold", goldbars), ("saver", saver), ("bulb", bulb), ("gauge", gauge),
    ("shield", shield), ("clipboard", clipboard), ("raider", raider), ("lunch", lunch), ("burger", burger), ("dinner", dinner), ("platter", platter), ("coffee", coffee),
    ("grocery", grocery), ("hamper", hamper), ("shoes", shoes), ("ufo", ufo),
]


def light(at, power, size, color=(1, 1, 1)):
    l = bpy.data.lights.new("l", "AREA")
    l.energy, l.size, l.color = power, size, color
    o = bpy.data.objects.new("l", l)
    o.location = at
    o.rotation_euler = (Vector((0, 0, 0)) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(o)


def render(name, build):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    materials.clear()
    scene = bpy.context.scene
    build()
    light((-3, -4, 5), 420, 3)
    light((4, -4, 1), 130, 4, (0.85, 0.92, 1))
    light((0, 3, 5), 260, 3)
    world = bpy.data.worlds.new("w")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background") or world.node_tree.nodes.new("ShaderNodeBackground")
    bg.inputs[0].default_value, bg.inputs[1].default_value = (0.8, 0.88, 1, 1), 0.55
    cam = bpy.data.cameras.new("c")
    cam.type = "ORTHO"
    o = bpy.data.objects.new("c", cam)
    o.location = (2.6, -7.5, 3.4)
    o.rotation_euler = (-Vector(o.location)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(o)
    scene.camera = o
    # frame the model: same margin for every icon
    bpy.context.view_layer.update()
    inv = o.matrix_world.inverted()
    dg = bpy.context.evaluated_depsgraph_get()
    pts = []
    for ob in scene.objects:
        if ob.type in ("MESH", "FONT"):
            pts += [inv @ (ob.matrix_world @ Vector(c)) for c in ob.evaluated_get(dg).bound_box] if ob.type == "FONT" else [inv @ (ob.matrix_world @ v.co) for v in ob.data.vertices]
    xs, ys = [p.x for p in pts], [p.y for p in pts]
    cam.ortho_scale = max(max(xs) - min(xs), max(ys) - min(ys)) * 1.12
    o.location = o.matrix_world @ Vector(((max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2, 0))
    scene.render.engine = "CYCLES"
    scene.cycles.samples, scene.cycles.use_denoising = 24, True
    scene.cycles.max_bounces = 4
    scene.render.resolution_x = scene.render.resolution_y = PIXELS
    scene.render.film_transparent = True
    scene.render.image_settings.file_format, scene.render.image_settings.color_mode = "PNG", "RGBA"
    scene.view_settings.view_transform = "Standard"
    scene.render.filepath = os.path.join(OUT, name + ".png")
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    pick = args[1:]
    if pick and "/" in pick[0]:
        k, n = map(int, pick[0].split("/"))
        todo = ICONS[k - 1::n]
    else:
        todo = [i for i in ICONS if not pick or i[0] in pick]
    for name, build in todo:
        render(name, build)
        print("icon", name)
