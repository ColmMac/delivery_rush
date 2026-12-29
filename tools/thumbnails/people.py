"""Blocky people with big readable faces: the courier, the masked raiders and the customers."""
import math, random
import bpy
from mathutils import Matrix, Vector
from kit import NAME, ORANGE, FONT_BLACK, FONT_ITALIC, ball, box, empty, lathe, mat, mesh, words

SKIN, DARK = "#f0b98d", "#17181d"
R, TALL, EDGE = 0.64, 1.24, 0.24  # the head: a drum with rounded edges


def outline(z, grow=0.0):
    """How wide the head is at height z above its middle."""
    h = TALL / 2
    q = abs(z) - (h - EDGE)
    r = R if q <= 0 else R - EDGE + math.sqrt(max(0, EDGE ** 2 - min(q, EDGE) ** 2))
    return r + grow


def drum(grow, material, parent, low=-1.0, high=1.0):
    h = TALL / 2
    zs = [-h + EDGE * (1 - math.cos(a)) for a in [math.pi / 2 * k / 8 for k in range(9)]]
    zs += [-z for z in reversed(zs)]
    zs = [z for z in zs if low * h <= z <= high * h] or zs
    k = 1 + grow / h
    profile = [(0.001, zs[0] * k)] + [(max(outline(z, grow), 0.02), z * k) for z in zs] + [(0.001, zs[-1] * k)]
    return lathe(profile, material, parent=parent, n=56)


class Face:
    """Draws flat shapes onto the front of the head. u runs to the viewer's right, v up, both in studs."""

    def __init__(self, head, grow=0.0):
        self.head, self.layer = head, grow + 0.006

    def at(self, u, v, out=0.0):
        r = outline(v, self.layer + out)
        a = u / R
        return (-math.sin(a) * r, math.cos(a) * r, v)

    def fill(self, points, color, glow=0.0, rough=0.35, centre=None):
        """A filled outline; every point must be visible from its middle."""
        n = len(points)
        cu, cv = centre or (sum(p[0] for p in points) / n, sum(p[1] for p in points) / n)
        V, F, rings = [self.at(cu, cv)], [], 6
        for k in range(1, rings + 1):
            V += [self.at(cu + (u - cu) * k / rings, cv + (v - cv) * k / rings) for u, v in points]
        for i in range(n):
            j = (i + 1) % n
            F.append((0, 1 + j, 1 + i))
            for k in range(rings - 1):
                a, b = 1 + k * n, 1 + (k + 1) * n
                F.append((a + i, a + j, b + j, b + i))
        mesh("face", V, F, mat(color, rough, glow=glow, spec=0.3), True, self.head)
        self.layer += 0.004

    def oval(self, u, v, w, h, color, turn=0, **kw):
        c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn))
        P = [(math.cos(a) * w / 2, math.sin(a) * h / 2) for a in [2 * math.pi * k / 36 for k in range(36)]]
        self.fill([(u + x * c - y * s, v + x * s + y * c) for x, y in P], color, **kw)

    def stroke(self, points, wide, color, ends=0.45):
        """A brush line, thinner at the ends."""
        P = []
        for i in range(len(points) - 1):
            for k in range(6):
                t = k / 6
                P.append([points[i][d] * (1 - t) + points[i + 1][d] * t for d in (0, 1)])
        P.append(list(points[-1]))
        n, V, F = len(P), [], []
        for i, (u, v) in enumerate(P):
            a, b = P[max(0, i - 1)], P[min(n - 1, i + 1)]
            du, dv = b[0] - a[0], b[1] - a[1]
            q = math.hypot(du, dv) or 1
            t = i / (n - 1)
            w = wide / 2 * (ends + (1 - ends) * math.sin(math.pi * min(1, max(0, t))) ** 0.5)
            V += [self.at(u - dv / q * w, v + du / q * w), self.at(u + dv / q * w, v - du / q * w)]
        F = [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(n - 1)]
        mesh("stroke", V, F, mat(color, 0.6, spec=0.2), True, self.head)
        self.layer += 0.004

    def eye(self, side, w, h, pupil, look=(0, 0), v=0.08, gap=0.27):
        u = side * gap
        self.oval(u, v, w + 0.05, h + 0.05, "#26181a")
        self.oval(u, v, w, h, "#ffffff", glow=0.12)
        self.oval(u + look[0], v + look[1], pupil, pupil * 1.12, "#15100f")
        self.oval(u + look[0] - pupil * 0.18, v + look[1] + pupil * 0.24, pupil * 0.34, pupil * 0.34, "#ffffff", glow=0.4)

    def mouth(self, v, w, top, bottom, teeth=0.3, tongue=True, low_teeth=False):
        """An open mouth: how far the top and bottom lips bend away from the corners (up is positive)."""
        n = 16
        lip = lambda a, k: [(w / 2 * math.sin(math.pi * (i / n - 0.5)), v + a * (1 - abs(2 * i / n - 1) ** 2.4) ** 0.6) for i in (range(n + 1) if k else range(n, -1, -1))]
        shape = lip(top, True) + lip(bottom, False)[1:-1]
        mid = (0, v + (top + bottom) / 2)
        grow = [(mid[0] + (u - mid[0]) * 1.1, mid[1] + (q - mid[1]) * 1.12) for u, q in shape]
        self.fill(grow, "#2a1012", centre=mid)
        self.fill(shape, "#5e1018", centre=mid)
        inside = lambda a, b: [(u, min(max(q, a), b)) for u, q in shape]
        tall = top - bottom
        if tongue:
            self.oval(0, v + bottom + tall * 0.22, w * 0.5, tall * 0.34, "#e8566a")
        if teeth:
            cut = v + top - tall * teeth
            self.fill([(u * 0.9, max(q, cut) if q > cut else cut) for u, q in shape if q > cut - tall * 0.05], "#ffffff", centre=(0, (cut + v + top) / 2), glow=0.1)
        if low_teeth:
            cut = v + bottom + tall * 0.2
            self.fill([(u * 0.8, min(q, cut)) for u, q in shape if q < cut + tall * 0.05], "#ffffff", centre=(0, (cut + v + bottom) / 2), glow=0.1)

    def brow(self, side, inner, outer, wide=0.1, color="#3b2214", v=0.36, gap=0.27, span=0.34, arch=0.04):
        s = side
        self.stroke([(s * (gap - span / 2), v + inner), (s * gap, v + (inner + outer) / 2 + arch), (s * (gap + span / 2), v + outer)], wide, color, 0.6)

    def drop(self, u, v, s):
        P = [(u + s * 0.5 * math.sin(a) * (0.35 + 0.65 * (1 - math.cos(a)) / 2), v - s * 0.7 * -math.cos(a)) for a in [2 * math.pi * k / 24 for k in range(24)]]
        self.fill(P, "#7fd0ff", glow=0.3, rough=0.1)
        self.oval(u - s * 0.1, v - s * 0.25, s * 0.16, s * 0.3, "#ffffff", glow=0.6)


def draw(face, mood, hair="#3b2214", look=(0, 0)):
    f, (x, y) = face, look
    if mood == "scared":
        for s in (-1, 1):
            f.eye(s, 0.36, 0.44, 0.13, (x, y), 0.12)
            f.brow(s, 0.12, -0.05, 0.09, hair, 0.42)
        f.mouth(-0.3, 0.52, 0.12, -0.2, 0.26, low_teeth=True)
        f.drop(0.5, 0.34, 0.17); f.drop(-0.56, 0.2, 0.13)
    elif mood == "shock":
        for s in (-1, 1):
            f.eye(s, 0.4, 0.5, 0.12, (x, y), 0.13)
            f.brow(s, 0.1, 0.02, 0.08, hair, 0.46)
        f.mouth(-0.33, 0.34, 0.16, -0.18, 0.2)
    elif mood == "grin":
        for s in (-1, 1):
            f.eye(s, 0.3, 0.34, 0.2, (x, y), 0.08)
            f.brow(s, -0.05, 0.06, 0.11, hair, 0.33)
        f.mouth(-0.2, 0.62, 0.02, -0.26, 0.42)
    elif mood == "happy":
        for s in (-1, 1):
            f.eye(s, 0.32, 0.42, 0.25, (x, y), 0.08)
            f.brow(s, 0.03, 0.03, 0.09, hair, 0.4, arch=0.08)
        f.mouth(-0.18, 0.66, 0.03, -0.34, 0.34)
        for s in (-1, 1):
            f.oval(s * 0.48, -0.12, 0.2, 0.11, "#ff9d8a")
    elif mood == "grit":  # teeth clenched, pulling hard
        for s in (-1, 1):
            f.eye(s, 0.34, 0.32, 0.14, (x, y), 0.08)
            f.brow(s, -0.08, 0.1, 0.12, hair, 0.31)
        P = [(math.cos(a) * 0.32, -0.28 + math.sin(a) * 0.13) for a in [2 * math.pi * k / 40 for k in range(40)]]
        P = [(max(-0.29, min(0.29, u * 1.15)), max(-0.39, min(-0.17, v))) for u, v in P]
        f.fill([(u * 1.12, -0.28 + (v + 0.28) * 1.25) for u, v in P], "#2a1012")
        f.fill(P, "#ffffff", glow=0.1)
        for u in (-0.19, -0.065, 0.065, 0.19):
            f.stroke([(u, -0.18), (u, -0.38)], 0.018, "#7b5a58", 1)
        f.stroke([(-0.28, -0.28), (0.28, -0.28)], 0.018, "#7b5a58", 1)
        f.drop(0.52, 0.3, 0.15)


def raider_face(face, skin, look=(0, 0), grin=True):
    """Eyes and a nasty smile in the holes of a ski mask."""
    f = face
    hole = [(math.cos(a), math.sin(a)) for a in [2 * math.pi * k / 40 for k in range(40)]]
    squash = lambda w, h, v, p=0.55: [(math.copysign(abs(x) ** p, x) * w / 2, v + math.copysign(abs(y) ** p, y) * h / 2) for x, y in hole]
    f.fill(squash(1.16, 0.5, 0.11), "#08080a", rough=0.9)
    f.fill(squash(1.06, 0.4, 0.11), skin)
    for s in (-1, 1):
        f.eye(s, 0.33, 0.3, 0.15, look, 0.09)
        f.stroke([(s * 0.05, 0.13), (s * 0.27, 0.24), (s * 0.5, 0.36)], 0.13, "#2b1a12", 0.9)
    if grin:
        f.fill(squash(0.62, 0.27, -0.31, 0.8), "#08080a", rough=0.9)
        P = [(u, -0.3 + v) for u, v in [(-0.25, 0.05), (-0.12, 0.015), (0, 0.0), (0.12, 0.015), (0.25, 0.05), (0.2, -0.06), (0.1, -0.1), (0, -0.11), (-0.1, -0.1), (-0.2, -0.06)]]
        f.fill(P, "#ffffff", glow=0.1)
        for u in (-0.13, 0, 0.13):
            f.stroke([(u, -0.28), (u * 0.95, -0.4)], 0.015, "#6d5a58", 1)


def lock(head, root, tip, wide, color, bend=0.15):
    """One clump of hair, thick at the root and pointed."""
    a, b = Vector(root), Vector(tip)
    d = (b - a)
    side = d.cross(Vector((0, 0, 1)))
    side = side.normalized() if side.length > 1e-4 else Vector((1, 0, 0))
    out = side.cross(d).normalized()
    if out.dot(a) < 0:
        out = -out
    n, m, V, F = 9, 10, [], []
    for i in range(n + 1):
        t = i / n
        c = a + d * t + out * bend * math.sin(math.pi * t)
        w = wide * (1 - t ** 1.7) * (0.75 + 0.5 * math.sin(math.pi * min(1, t * 1.4))) + 0.004
        for j in range(m):
            q = 2 * math.pi * j / m
            V.append(c + side * math.cos(q) * w + out * math.sin(q) * w * 0.5)
        if i:
            F += [((i - 1) * m + j, (i - 1) * m + (j + 1) % m, i * m + (j + 1) % m, i * m + j) for j in range(m)]
    F.append(tuple(range(m)))
    mesh("lock", V, F, mat(color, 0.45, spec=0.35), True, head)


def hair(head, color, style="messy", seed=1):
    rng = random.Random(seed)
    top = TALL / 2
    on = lambda a, z, g=0.05: (math.sin(a) * outline(z, g), math.cos(a) * outline(z, g), z)
    if style != "cap":
        drum(0.05, mat(color, 0.5), head, low=0.42)
        for k in range(16):  # crown
            a = rng.uniform(-math.pi, math.pi)
            r0, r1 = rng.uniform(0, 0.25), rng.uniform(0.62, 0.86)
            lock(head, (math.sin(a) * r0, math.cos(a) * r0, top + 0.1), (math.sin(a + 0.35) * r1, math.cos(a + 0.35) * r1, top - rng.uniform(0.02, 0.2)), 0.2, color, 0.12)
        for k in range(8):  # fringe, swept to one side
            a = -0.95 + 1.9 * k / 7
            lock(head, on(a - 0.25, top - 0.06, 0.06), on(a + 0.18, top - rng.uniform(0.3, 0.46), 0.08), 0.17, color, 0.06)
    long = style == "long"
    for k in range(17):  # sides and back
        a = 1.05 + (2 * math.pi - 2.1) * k / 16
        lock(head, on(a, 0.38, 0.03), on(a + rng.uniform(-0.12, 0.12), -0.62 if long else rng.uniform(-0.3, -0.05), 0.12 if long else 0.07), 0.19, color, 0.05)


def cap(head, color=ORANGE, badge=NAME):
    """A baseball cap, pushed back a little so that the eyebrows show."""
    tilt = empty("cap", parent=head)
    tilt.matrix_local = Matrix.Translation((0, -0.05, 0.07)) @ Matrix.Rotation(math.radians(11), 4, "X")
    head = tilt
    m = mat(color, 0.55, spec=0.3)
    top = TALL / 2 - 0.2
    profile = [((R + 0.07) * math.cos(a) ** 0.62 if a < 1.57 else 0.001, top + 0.5 * math.sin(a)) for a in [math.pi / 2 * k / 12 for k in range(13)]]
    lathe([(R + 0.045, top - 0.1)] + profile, m, parent=head, n=48)
    lathe([(R + 0.075, top - 0.11), (R + 0.09, top - 0.04), (R + 0.075, top + 0.03)], mat("#2a2c33", 0.6), parent=head, n=48)
    ball((0.12, 0.12, 0.08), (0, 0, top + 0.5), mat("#2a2c33", 0.6), head)
    V, F, n = [], [], 20
    for up in (0.03, -0.03):
        for i in range(n + 1):
            a = -1.05 + 2.1 * i / n
            x, y = math.sin(a) * (R + 0.05), math.cos(a) * (R + 0.05)
            out = 0.52 * math.cos(a * 1.35) ** 0.6 if abs(a * 1.35) < math.pi / 2 else 0
            for k in range(5):
                t = k / 4
                V.append((x * (1 + 0.1 * t), y + out * t, top - 0.05 + up - 0.12 * t * t - 0.12 * (a / 1.05) ** 2 * t))
    w = 5
    for s in (0, 1):
        o = s * (n + 1) * w
        F += [(o + i * w + k, o + i * w + k + 1, o + (i + 1) * w + k + 1, o + (i + 1) * w + k) for i in range(n) for k in range(w - 1)]
    o = (n + 1) * w
    F += [(i * w + 4, (i + 1) * w + 4, o + (i + 1) * w + 4, o + i * w + 4) for i in range(n)]
    mesh("brim", V, F, mat("#d95f0c" if color == ORANGE else color, 0.55, spec=0.3), True, head)
    if badge:
        box((0.76, 0.04, 0.32), (0, R + 0.03, top + 0.27), mat("#ffffff", 0.5), 0.02, (24, 0, 0), head)  # high enough to clear the brim
        words(badge, 0.125, mat("#17181d", 0.5), (0, R + 0.052, top + 0.28), (90 - 24, 0, 180), head, FONT_ITALIC, 0.012)


def bone(a, b, wide, material, parent, bevel=0.14, face=None):
    """A squared limb from a to b. `face` keeps the box from twisting."""
    a, b = Vector(a), Vector(b)
    d = b - a
    z = d.normalized()
    x = (Vector(face or (1, 0, 0)) - z * z.dot(Vector(face or (1, 0, 0)))).normalized()
    M = Matrix((x, z.cross(x), z)).transposed()
    w = wide if isinstance(wide, tuple) else (wide, wide)
    return box((*w, d.length), (a + b) / 2, material, bevel, M, parent)


def reach(a, b, l1, l2, pole):
    """Where the elbow goes, and the hand if b is too far."""
    a, b, pole = Vector(a), Vector(b), Vector(pole)
    d = b - a
    q = min(d.length, (l1 + l2) * 1.12)
    u = d.normalized()
    k = max(1, q / (l1 + l2) * 1.001)
    l1, l2 = l1 * k, l2 * k
    along = (l1 * l1 - l2 * l2 + q * q) / (2 * q)
    off = math.sqrt(max(0, l1 * l1 - along * along))
    side = (pole - u * pole.dot(u)).normalized()
    return a + u * along + side * off, a + u * q


def person(at, turn=0.0, lean=(0, 0, 0), head=(0, 0, 0), hands=(None, None), feet=(None, None), poles=((-0.6, -0.2, -1), (0.6, -0.2, -1)), role="courier",
           mood="scared", look=(0, 0), shirt=ORANGE, trousers="#2b3240", skin=SKIN, hair_color="#4a2b17", style="cap", scale=1.0, head_size=1.25, parent=None, rot=None, seed=1, torso=True, raider_grin=True, grab=(None, None), badge=NAME):
    """`at` is the hip. The person faces +y. Angles in degrees as (nod, tilt, turn); hands and feet are points measured from the hip; `grab` gives hands in the world instead."""
    root = empty(role, at, turn, parent)
    if rot:
        root.rotation_euler = tuple(math.radians(a) for a in rot)
    root.scale = (scale,) * 3
    if any(grab):
        bpy.context.view_layer.update()
        back = root.matrix_world.inverted()
        hands = [back @ Vector(g) if g else h for g, h in zip(grab, hands)]
    raid = role == "raider"
    cloth = mat("#23252c" if raid else shirt, 0.75, spec=0.25)
    T = Matrix.Rotation(math.radians(lean[2]), 4, "Z") @ Matrix.Rotation(math.radians(lean[0]), 4, "X") @ Matrix.Rotation(math.radians(lean[1]), 4, "Y")
    body = empty("body", parent=root); body.matrix_local = T
    if torso:
        box((2, 1.02, 2), (0, 0, 1.0), cloth, 0.14, parent=body)
        if role == "courier":
            for s in (-1, 1):
                box((0.26, 1.06, 1.9), (s * 0.56, 0, 1.02), mat("#ffe9a8", 0.4, glow=0.15), 0.02, parent=body)
            box((2.04, 1.06, 0.24), (0, 0, 0.62), mat("#ffe9a8", 0.4, glow=0.15), 0.02, parent=body)
            box((0.05, 0.03, 1.9), (0, 0.52, 1.02), mat("#2a2c33", 0.4), 0.005, parent=body)
            words(NAME, 0.28, mat("#ffffff", 0.5), (0, -0.54, 1.35), (90, 0, 0), body, FONT_ITALIC, 0.004)
        if raid:
            box((0.07, 0.04, 1.9), (0, 0.515, 1.02), mat("#8b8f99", 0.3, 0.8), 0.005, parent=body)
            for s in (-1, 1):
                box((0.55, 0.05, 0.07), (s * 0.5, 0.515, 0.62), mat("#0d0e11", 0.6), 0.01, parent=body)
            lathe([(0.55, 1.95), (0.6, 2.05), (0.56, 2.2), (0.4, 2.22)], mat("#1a1b20", 0.8), parent=body)
    skull = empty("head", parent=body)
    H = Matrix.Rotation(math.radians(head[2]), 4, "Z") @ Matrix.Rotation(math.radians(head[0]), 4, "X") @ Matrix.Rotation(math.radians(head[1]), 4, "Y")
    skull.matrix_local = Matrix.Translation((0, 0, 2.0)) @ H @ Matrix.Scale(head_size, 4) @ Matrix.Translation((0, 0, TALL / 2 - 0.02))
    drum(0, mat(skin, 0.55, spec=0.3), skull)
    if raid:
        drum(0.045, mat("#14151a", 0.9, spec=0.15, knit=True), skull)
        raider_face(Face(skull, 0.045), skin, look, raider_grin)
    else:
        draw(Face(skull), mood, hair_color, look)
        hair(skull, hair_color, style, seed)
        if style == "cap":
            cap(skull, badge=badge)
    glove = mat("#0f1013", 0.6) if raid else mat(skin, 0.55, spec=0.3)
    for i, s in enumerate((-1, 1)):
        shoulder = T @ Vector((s * 1.38, 0, 1.62))
        target = Vector(hands[i]) if hands[i] else shoulder + Vector((s * 0.25, 0.1, -1.8))
        elbow, hand = reach(shoulder, target, 1.05, 1.15, poles[i])
        across = T.to_3x3() @ Vector((1, 0, 0))
        bone(shoulder + (shoulder - elbow).normalized() * 0.42, elbow + (elbow - shoulder).normalized() * 0.2, 0.86, cloth, root, 0.16, across)
        wrist = elbow.lerp(hand, 0.62)
        bone(elbow + (elbow - wrist).normalized() * 0.2, wrist, 0.82, cloth, root, 0.14, across)
        bone(wrist, hand + (hand - elbow).normalized() * 0.25, 0.8, glove, root, 0.18, across)
    if feet is not None:
        for i, s in enumerate((-1, 1)):
            hip = Vector((s * 0.5, 0, 0.05))
            target = Vector(feet[i]) if feet[i] else hip + Vector((0, 0.05, -2.0))
            knee, foot = reach(hip, target, 1.0, 1.0, (0, 1, 0.1))
            cl = mat("#15161a" if raid else trousers, 0.8, spec=0.2)
            bone(hip, knee + (knee - hip).normalized() * 0.2, 0.92, cl, root)
            bone(knee + (knee - foot).normalized() * 0.2, foot, 0.88, cl, root)
            box((0.92, 1.25, 0.4), foot + Vector((0, 0.18, 0)), mat("#f2f2f2" if not raid else "#0c0c0e", 0.5), 0.12, parent=root)
    return root


def driver(car, mood="scared", hands=None, look=(0, 0), head=(0, 0, 0), drop=0.25, scale=0.92, ahead=0.0, **kw):
    """The courier at the wheel of a car made by kit.car."""
    x, y, z, lean = car["seat"]
    wheel = (0.42, 1.95, 1.0)
    kw.setdefault("badge", None)  # it would stick out through a low roof
    return person((x, y - 0.1 + ahead, z + 0.55 - drop), lean=(lean * 0.7, 0, 0), head=(-lean * 0.7 + head[0], head[1], head[2]), hands=hands or ((-wheel[0], wheel[1], wheel[2]), (wheel[0], wheel[1], wheel[2])),
                  feet=((-0.5, 1.8, -0.5), (0.5, 1.8, -0.5)), mood=mood, look=look, scale=scale, parent=car, **kw)
