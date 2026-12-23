"""Builds one car from a spec (see specs.py).

The look: folded sheet metal. Flat panels meet at crisp edges with a narrow bevel, windows are real openings with
clear glass, and there is a proper cabin behind them. The body is a chain of cross-sections joined by flat panels;
the greenhouse is a set of flat frames; everything on the outside is drawn onto those panels.
"""
import math
import numpy as np
from cabin import furnish
from shape import Car, Surface, block, crisp, curve, cut, cylinder, ellipse, fill, grid_faces, rounded, tidy

RUBBER, LINER = "Trim", "Interior#24262d"
AMBER, RED, WHITE, INK = "Detail#ffa31a", "Detail#c8201c", "Detail#f4f4ef", "Detail#16181d"


def straight(points, z):
    p = np.array(points, float)
    return np.interp(z, p[:, 0], p[:, 1])


# lower body ------------------------------------------------------------------------------------------
def deck(s, z):
    """Height of the bonnet, waist or boot down the middle of the car."""
    return straight(s["top"], z) + s["crown"]


def body_shell(s):
    zf, zb, W, r = s["zf"], s["zb"], s["W"] / 2, s["wheel"] / 2
    reach = r + s["arch"]
    turn = np.radians([0, 25, 50, 75, 90])
    cf, cb = s["corner_f"], s["corner_b"]
    Z = [(zf + cf * (1 - math.sin(a)), cf * (1 - math.cos(a)), 1 - math.cos(a)) for a in turn[::-1]]
    Z += [(zb - cb * (1 - math.sin(a)), cb * (1 - math.cos(a)), 1 - math.cos(a)) for a in turn]
    marks = [p[0] for k in ("top", "plan", "low") for p in s[k]] + [za + d * k for za in s["axles"] for d in (-1, 1) for k in (reach * 0.35, reach * 1.0, reach * 1.3, reach * 1.65)]
    marks += [zf + 2.2, zb - 2.0]
    for z in sorted(marks):
        if zf + cf + 0.15 < z < zb - cb - 0.15 and min(abs(z - q[0]) for q in Z) > 0.16:
            Z.append((z, 0.0, 0.0))
    Z = np.array(sorted(Z))
    z, inset, shut = Z.T
    top, low, half = straight(s["top"], z), straight(s["low"], z), W * straight(s["plan"], z)
    # wings fold up over any wheel that would otherwise break through the bonnet or boot
    wing = top.copy()
    grow = np.zeros_like(z)
    for za, out in zip(s["axles"], s["bulge"]):
        d = np.abs(z - za)
        need = r + 0.05 + reach + s["wing_h"]
        wing = np.maximum(wing, top + (need - top) * np.clip((reach * 1.65 - d) / (reach * 1.3), 0, 1))
        grow = np.maximum(grow, out * np.clip((reach * 1.3 - d) / (reach * 0.3), 0, 1))
    half = half + grow
    a, b = s["axles"][0] + reach * 1.3, s["axles"][1] - reach * 1.3
    door = np.where((z > a - 0.05) & (z < b + 0.05), s["tuck"], 0.0)
    c, h = s["chamfer"], wing - low
    lip = shut * 0.24
    well = np.minimum(s["track"] / 2 - s["tyre_w"] / 2 - 0.5, half - inset - c - 0.05)
    x = [half * 0.0, half * 0.84 - inset, half * 0.95 - inset - door * 0.6, half - inset - door, half - inset, half - inset - 0.05 - s["lean"], half - inset - c, well, np.minimum(half * 0.5, well - 0.6), half * 0.0]
    y = [low, low + shut * 0.1, low + s["trim_h"], low + h * s["crease_low"], low + h * s["shoulder"], wing - c * 0.95 - lip, wing - lip, wing - lip, top + s["crown"] - lip, top + s["crown"] - lip]
    X, Y = np.array(x).T, np.array(y).T
    ZZ = np.repeat(z[:, None], X.shape[1], 1)
    for fold, at, k in ((s["nose"], zf, 1), (s["tail"], zb, -1)):  # the front and back lean and fold like a bumper does
        near = np.clip(1 - np.abs(ZZ - at) / 2.2, 0, 1)
        f = (Y - low[:, None]) / np.maximum((top - low)[:, None], 1e-6)
        ZZ = ZZ + k * near * straight(fold, f)
    P = np.stack([np.concatenate([X, -X[:, ::-1][:, 1:-1]], 1), np.concatenate([Y, Y[:, ::-1][:, 1:-1]], 1), np.concatenate([ZZ, ZZ[:, ::-1][:, 1:-1]], 1)], 2)
    rows, cols = P.shape[:2]
    F, S = [], []
    slot = lambda j: 1 if j in (0, 1, cols - 2, cols - 1) else 0
    ids = np.arange(rows * cols).reshape(rows, cols)
    for i in range(rows - 1):
        for j in range(cols):
            q = [ids[i, j], ids[i, (j + 1) % cols], ids[i + 1, (j + 1) % cols], ids[i + 1, j]]
            F += [(q[0], q[1], q[2]), (q[0], q[2], q[3])]
            S += [slot(j)] * 2
    m = X.shape[1]
    for i, flip in ((0, True), (rows - 1, False)):  # end panels: strips straight across
        for j in range(m - 1):
            a, b, c2, d = ids[i, j], ids[i, j + 1], ids[i, (cols - j - 1) % cols], ids[i, (cols - j) % cols]
            for t in ((a, b, c2), (a, c2, d)):
                F.append(t[::-1] if flip else t)
                S.append(slot(j))
    V, F, S = weld(P.reshape(-1, 3), np.array(F), np.array(S))
    if (V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum() < 0:
        F = F[:, ::-1]
    return V, F, S


def weld(V, F, S):
    key = np.round(V, 4) + 0.0
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    F = inv.reshape(-1)[F]
    keep = (F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])
    return V[first], F[keep], S[keep]


# greenhouse ------------------------------------------------------------------------------------------
class Greenhouse:
    """The roofline as a path of (z, y) points from the foot of the windscreen to the foot of the rear window."""

    def __init__(self, s):
        self.s, self.base = s, s["cab_base"]
        raw = [(z, y) for z, y, *_ in s["roof"]]
        raw[0], raw[-1] = self.foot(raw[1], raw[0]), self.foot(raw[-2], raw[-1])
        self.raw, self.radii = raw, [0] + [min((p[2] if len(p) > 2 else 0.6) * 0.5, 0.7) for p in s["roof"][1:-1]] + [0]
        self.high = max(y for _, y in raw)
        self.path = self.inner(0)
        self.z0, self.z1 = self.path[0][0], self.path[-1][0]
        self.edge = self.inner(s["pillar_bevel"])
        i = int(np.argmax(self.path[:, 1]))
        self.front, self.rear = self.path[: i + 1], self.path[i:]

    def foot(self, a, b):
        """Follows the slope from a through b until it is tucked under the bonnet or boot."""
        for t in np.linspace(0.3, 3, 400):
            z, y = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
            if y <= self.base or y < deck(self.s, z) - 0.32:
                break
        return (z, y)

    def inner(self, d, steps=2):
        """The roofline moved inwards by d, with its corners eased."""
        P = np.array(self.raw)
        out = []
        for i in range(len(P)):
            t0 = P[i] - P[i - 1] if i else None
            t1 = P[i + 1] - P[i] if i < len(P) - 1 else None
            n = lambda t: np.array([t[1], -t[0]]) / np.linalg.norm(t) * d * (1 if True else -1)
            if t0 is None or t1 is None:
                t = t1 if t0 is None else t0
                q = P[i] + n(t)
                q = q + t * ((P[i][1] - q[1]) / t[1])
            else:
                a, b = P[i] + n(t0), P[i] + n(t1)
                m = np.array([t0, -t1]).T
                k = np.linalg.solve(m, b - a)[0] if abs(np.linalg.det(m)) > 1e-4 else 0
                q = a + t0 * k
            out.append((*q, max(self.radii[i] - d, 0.06) if 0 < i < len(P) - 1 else 0))
        return rounded(out, 0.1, steps)

    def half(self, z, y):
        """Half width of the cabin at a point on its side."""
        s = self.s
        t = np.clip((y - self.base) / (self.high - self.base), -0.2, 1)
        mid = self.z0 + (self.z1 - self.z0) * 0.45
        k = 1 - s["cab_front"] * np.clip((mid - z) / (mid - self.z0), 0, 1) - s["cab_back"] * np.clip((z - mid) / (self.z1 - mid), 0, 1)
        return s["cab_w"] / 2 * (1 - s["tumble"] * t) * k

    def surface(self):
        """Closed outer skin, to cast and draw on."""
        T, E = self.path, self.edge
        d = self.s["pillar_bevel"]
        V, F = [], []
        for (z, y), (ze, ye) in zip(T, E):
            a, b = self.half(z, y) - d, self.half(ze, ye)
            V += [(a, y, z), (b, ye, ze), (-b, ye, ze), (-a, y, z)]
        n = len(T)
        for i in range(n - 1):
            q, p = i * 4, i * 4 + 4
            for a, b in ((0, 1), (3, 0), (2, 3)):
                F += [(q + a, p + a, p + b), (q + a, p + b, q + b)]
        side, tri = fill(E)
        idx = [int(np.argmin(np.hypot(*(E - p).T))) for p in side]
        for t in tri:
            F += [tuple(idx[k] * 4 + 1 for k in t), tuple(idx[k] * 4 + 2 for k in t[::-1])]
        V, F = np.array(V, float), np.array(F)
        mid = V[F].mean(1) - np.array([0, self.base, (self.z0 + self.z1) / 2])
        fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
        flip = (fn * mid).sum(1) < 0
        F[flip] = F[flip][:, ::-1]
        out = Surface(V, F)
        out.path = T
        return out


def pane(car, outer, holes, place, material, thick=0.16, mirror=False):
    """A flat frame with glazed openings. place(points, depth) puts 2D points into the car, depth inwards."""
    P, F = fill(outer, holes)
    face, back = place(P, 0), place(P, thick)
    out = face.mean(0) - back.mean(0)
    turn = lambda V, F, want: F if (np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]).sum(0) @ want) > 0 else F[:, ::-1]
    F = turn(face, F, out)
    car.folded(material, face, F, mirror)
    car.folded(LINER, back, F[:, ::-1], mirror)
    for hole in holes:
        O = np.asarray(hole)
        n = len(O)
        a, b, mid = place(O, -0.015), place(O, thick), O.mean(0)
        V = np.concatenate([a, b])
        T = np.array([t for i in range(n) for t in ((i, (i + 1) % n, n + (i + 1) % n), (i, n + (i + 1) % n, n + i))])
        inward = place(mid[None], thick / 2)[0] - V[T].mean(1)
        fn = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
        flip = (fn * inward).sum(1) < 0
        T[flip] = T[flip][:, ::-1]
        car.folded(RUBBER, V, T, mirror)
        rim = grow(O, 0.075)  # rubber seal round the opening
        R, E = fill(rim, [O])
        V = place(R, -0.015)
        car.folded(RUBBER, V, turn(V, E, out), mirror)
        G, T = fill(O)
        V = place(G, 0.05)
        car.folded("Glass", V, turn(V, T, out), mirror)


def clip(poly, axis, value, keep_above):
    out, n = [], len(poly)
    for i in range(n):
        a, b = np.array(poly[i]), np.array(poly[(i + 1) % n])
        ia, ib = (a[axis] >= value) == keep_above, (b[axis] >= value) == keep_above
        if ia:
            out.append(a)
        if ia != ib:
            out.append(a + (b - a) * (value - a[axis]) / (b[axis] - a[axis]))
    return out


def clean(poly, least=0.05):
    out = []
    for p in poly:
        if not out or np.hypot(*(np.array(p) - out[-1])) > least:
            out.append(np.array(p[:2], float))
    if len(out) > 1 and np.hypot(*(out[0] - out[-1])) <= least:
        out.pop()
    return out


def glasshouse(car, s, g):
    T, E, d = g.path, g.edge, s["pillar_bevel"]
    n, tone = len(T), s["two_tone"]
    roof = lambda y: "Accent" if tone and y > tone else "Paint"
    for i in range(n - 1):
        (za, ya), (zb, yb) = T[i], T[i + 1]
        xa, xb = g.half(za, ya) - d, g.half(zb, yb) - d
        length = math.hypot(zb - za, yb - ya)
        nz, ny = (yb - ya) / length, -(zb - za) / length  # inwards
        k0, k1 = za, ya

        def place(P, depth, za=za, ya=ya, zb=zb, yb=yb, length=length, nz=nz, ny=ny):
            P = np.asarray(P, float)
            t = P[:, 1] / length
            return np.stack([P[:, 0], ya + (yb - ya) * t + ny * depth, za + (zb - za) * t + nz * depth], 1)
        outer = [(-xa, 0), (xa, 0), (xb, length), (-xb, length)]
        holes = []
        if (i == 0 and s["screen"]) or (i == n - 2 and s["rear_glass"]):
            # the glass starts just above the bonnet or boot
            low, up = (0, length) if i == 0 else (length, 0)
            steps = np.linspace(low, up, 60)
            clear = [v for v in steps if ya + (yb - ya) * v / length > deck(s, za + (zb - za) * v / length) + s["cowl"]]
            if clear:
                v0 = clear[0]
                v1 = up - np.sign(up - low) * (s["header"] if i == 0 else s["rear_header"])
                w = lambda v: xa + (xb - xa) * v / length - (s["a_pillar"] if i == 0 else s["c_pillar"])
                if abs(v1 - v0) > 0.3:
                    holes.append(rounded([(-w(v0), v0), (w(v0), v0), (w(v1), v1), (-w(v1), v1)], s["glass_r"], 2, True))
        pane(car, outer, holes, place, "Paint" if i in (0, n - 2) else roof((ya + yb) / 2))
        # bevel between roof and sides
        a, b = g.half(*E[i]), g.half(*E[i + 1])
        V = [(xa, ya, za), (a, E[i][1], E[i][0]), (b, E[i + 1][1], E[i + 1][0]), (xb, yb, zb)]
        V = np.array(V)
        F = np.array([(0, 1, 2), (0, 2, 3)])
        if np.cross(V[1] - V[0], V[2] - V[0])[0] < 0:
            F = F[:, ::-1]
        car.folded("Paint" if i in (0, n - 2) else roof((ya + yb) / 2), V, F, True)
    # sides
    window = g.inner(d + s["frame"])
    holes = []
    for w in s["windows"]:
        poly = clip([tuple(p) for p in window], 1, max(s["belt"], g.base + 0.1), True)
        if len(w) > 2:
            poly = clip(poly, 1, g.base + (g.high - g.base) * w[2], False)
        if w[0] is not None:
            poly = clip(poly, 0, w[0], True)
        if w[1] is not None:
            poly = clip(poly, 0, w[1], False)
        poly = clean(poly)
        if len(poly) > 2:
            holes.append(rounded(poly, s["glass_r"] * 0.7, 2, True))

    def side(P, depth):
        P = np.asarray(P, float)
        return np.stack([g.half(P[:, 0], P[:, 1]) - depth, P[:, 1], P[:, 0]], 1)
    pane(car, E, holes, side, "Paint", mirror=True)
    # wipers and roof gutter
    if s["screen"]:
        (za, ya), (zb, yb) = T[0], T[1]
        t = np.linspace(0, 1, 60)
        up = next((k for k in t if ya + (yb - ya) * k > deck(s, za + (zb - za) * k) + s["cowl"]), None)
        if up is not None and up < 0.8:
            y, z = ya + (yb - ya) * (up + 0.02), za + (zb - za) * (up + 0.02) - 0.07
            for x in (-1.3, 0.9):
                car.tube("Trim", [(x, y, z), (x + 1.5, y + 0.2, z + 0.2 * (zb - za) / (yb - ya))], 0.035, 4)


# putting it together ---------------------------------------------------------------------------------
def build(s):
    if s["custom"]:
        car = Car()
        s["custom"](car, s)
        return car
    car = Car()
    V, F, S = body_shell(s)
    shell = Surface(V, F)
    W, r = s["W"] / 2, s["wheel"] / 2
    arch = r + s["arch"]
    shell.arches = [(za, r + 0.05, arch + s["lip_w"] * 0.6) for za in s["axles"]]
    depth = s["track"] / 2 - s["tyre_w"] / 2 - 0.35
    cutters = [(*cylinder(*sorted((side * depth, side * (W + 2))), r + 0.05, za, arch, 24), 2) for za in s["axles"] for side in (-1, 1)]
    cutters += [(*block(lo, hi), 2) for lo, hi in s["holes"]]
    house = Greenhouse(s) if s["roof"] else None
    room = None
    if house:
        room = tub(s, house)
        cutters += [(*block(lo, hi), 3) for lo, hi in room["cuts"]]
    CV, CF, CS = cut(V, F, S, cutters)
    for slot, material in ((0, "Paint"), (1, "Trim"), (2, "Trim"), (3, LINER)):
        car.folded(material, CV, CF[CS == slot])
    low = curve(s["low"], 0.0)
    for za in s["axles"]:
        lip(car, s["lip"], shell, za, r + 0.05, arch, s["lip_w"], s["lip_out"], low)
    cab = None
    if house:
        cab = house.surface()
        glasshouse(car, s, house)
        furnish(car, s, house, room)
    front_and_back(car, s, shell)
    sides(car, s, shell, cab)
    for extra in s["extras"]:
        extra(car, s, shell, cab)
    return car


def tub(s, g):
    """Where the cabin is hollowed out of the body: a deep part for people and shallow shelves up to the glass."""
    reach = s["wheel"] / 2 + s["arch"] + 0.25
    floor = float(straight(s["low"], 0.0)) + 0.3
    (za, ya), (zb, yb) = g.path[0], g.path[1]
    t = np.linspace(0, 1, 80)
    front = next((za + (zb - za) * k for k in t if ya + (yb - ya) * k > deck(s, za + (zb - za) * k)), za) + 0.3
    (za, ya), (zb, yb) = g.path[-1], g.path[-2]
    back = next((za + (zb - za) * k for k in t if ya + (yb - ya) * k > deck(s, za + (zb - za) * k)), za) - 0.3
    z0, z1 = max(front, s["axles"][0] + reach), min(back, s["axles"][1] - reach)
    x = g.half(0.0, s["belt"]) - 0.28
    zs = np.linspace(front, back, 9)
    shelf = float(min(straight(s["top"], zs))) - 0.42
    head = g.high + 2
    cuts = [((-x, floor, z0), (x, head, z1))]
    narrow = lambda z: float(g.half(z, s["belt"])) - 0.3
    if z0 - front > 0.25:
        w = narrow(front)
        cuts.append(((-w, shelf, front), (w, head, z0 + 0.1)))
    if back - z1 > 0.25:
        w = narrow(back)
        cuts.append(((-w, shelf, z1 - 0.1), (w, head, back)))
    return dict(cuts=cuts, floor=floor, front=front, back=back, z0=z0, z1=z1, x=x, shelf=shelf)


def lip(car, material, shell, za, cy, radius, width, out, low):
    """Folded flare round a wheel arch."""
    n = 16
    start = math.asin(np.clip((float(low) + 0.02 - cy) / radius, -0.9, 0.9))
    rows = []
    for k in range(n + 1):
        th = start + (math.pi - 2 * start) * k / n
        d = np.array([math.cos(th), math.sin(th)])
        ring, found = [], True
        for rad, push in ((radius + width, 0.0), (radius + width * 0.5, out), (radius - 0.02, out), (radius - 0.02, -0.3)):
            z, y = za + d[0] * rad, cy + d[1] * rad
            q = max(rad, radius + 0.03)
            p, _, hit = shell.cast((30, cy + d[1] * q, za + d[0] * q), (-1, 0, 0))
            found = found and hit
            ring.append((p[0] + push + (0.012 if push == 0 else 0), y, z))
        if found:
            rows.append(ring)
    P = np.array(rows)
    F = grid_faces(P.shape[0], P.shape[1], False)
    V = P.reshape(-1, 3)
    fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    car.folded(material, V, F[:, ::-1] if fn[:, 0].sum() < 0 else F, True)


def grow(outline, by):
    O = np.array(outline, float)
    a, b = np.roll(O, 1, 0), np.roll(O, -1, 0)
    t = b - a
    t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
    n = np.stack([t[:, 1], -t[:, 0]], 1)
    area = (O[:, 0] * np.roll(O[:, 1], -1) - np.roll(O[:, 0], -1) * O[:, 1]).sum()
    return O + n * by * (1 if area > 0 else -1)


# lights, grilles, plates -----------------------------------------------------------------------------
def lamp(car, shell, view, spec, material):
    """spec: ("round", x, y, r) | ("slab", x0, x1, y0, y1, slant, r) | ("blade", same) | ("bar", x, y, h)"""
    front = view == "front"
    quad = lambda x0, x1, y0, y1, k: [(x0, y0 + k(x0)), (x1, y0 + k(x1)), (x1, y1 + k(x1)), (x0, y1 + k(x0))]
    if spec[0] == "round":
        _, x, y, r = spec
        k = 1 if front else -1
        around = [shell.cast((x + dx * r, y + dy * r, -30 * k), (0, 0, k)) for dx, dy in ((0, 0), (0.9, 0), (-0.9, 0), (0, 0.9), (0, -0.9))]
        z = (min if front else max)(p[2] for p, _, hit in around if hit)
        z -= 0.07 * k  # a proper round lamp, standing just proud of the panel
        at = lambda d: z + d * k
        car.lathe("Paint", [(r * 1.05, at(1.0)), (r * 1.17, at(0.12)), (r * 1.17, at(0.1))], (x, y, 0), "z", 20, mirror=True)
        car.lathe("Chrome", [(r * 1.2, at(0.13)), (r * 1.2, at(0.02)), (r * 1.2, at(0.02)), (r * 1.12, at(-0.04)), (r * 0.98, at(-0.04)), (r * 0.98, at(-0.04)), (r * 0.96, at(0.05))], (x, y, 0), "z", 20, mirror=True)
        car.lathe("Trim", [(r * 0.97, at(0.04)), (r * 0.8, at(0.05))], (x, y, 0), "z", 20, mirror=True)
        car.lathe(material, [(r * 0.86, at(0.045)), (r * 0.5, at(-0.05)), (0.001, at(-0.08))], (x, y, 0), "z", 16, mirror=True)
        return
    if spec[0] == "bar":
        _, x, y, h = spec
        car.line("Trim", shell, view, [(-x - 0.1, y), (x + 0.1, y)], h + 0.2, 0.03, step=0.6)
        car.line(material, shell, view, [(-x, y), (x, y)], h, 0.06, step=0.6)
        return
    kind, x0, x1, y0, y1, slant, _ = spec
    k = lambda x: slant * (x - x0) / (x1 - x0)
    h, w = y1 - y0, x1 - x0
    car.patch("Trim", shell, view, quad(x0 - 0.1, x1 + 0.1, y0 - 0.1, y1 + 0.1, k), 0.025, mirror=True)
    if kind == "slab" and w > h:
        split, gap = x0 + w * 0.5, 0.05
        base = y0 + (h * 0.26 if h > 0.3 else 0)
        for a, b in ((x0 + 0.03, split - gap), (split + gap, x1 - 0.03)):
            car.patch(material, shell, view, quad(a, b, base, y1 - 0.02, k), 0.05, mirror=True)
        if h > 0.3:
            car.patch(AMBER if front else WHITE, shell, view, quad(x0 + 0.03, split - gap, y0, base - 0.05, k), 0.05, mirror=True)
            car.patch(AMBER, shell, view, quad(split + gap, x1 - 0.03, y0, base - 0.05, k), 0.05, mirror=True)
    elif kind == "slab":  # upright: stacked blocks
        a = y0 + h * 0.3
        car.patch(AMBER, shell, view, quad(x0 + 0.02, x1 - 0.02, y0, a - 0.04, k), 0.05, mirror=True)
        car.patch(material, shell, view, quad(x0 + 0.02, x1 - 0.02, a, y1, k), 0.05, mirror=True)
    else:  # blade: a bright strip along the top, two square lenses under it
        a = y1 - h * 0.34
        car.patch(material, shell, view, quad(x0 + 0.04, x1 - 0.02, a, y1, k), 0.05, mirror=True)
        for q0, q1 in ((x0 + w * 0.08, x0 + w * 0.36), (x0 + w * 0.44, x0 + w * 0.72)):
            car.patch(material, shell, view, quad(q0, q1, y0 + 0.02, a - 0.07, k), 0.05, mirror=True)
        car.patch(AMBER, shell, view, quad(x0 + w * 0.79, x1 - 0.02, y0 + 0.02, a - 0.07, k), 0.05, mirror=True)


def front_and_back(car, s, shell):
    for spec in s["head_lamps"]:
        lamp(car, shell, "front", spec, "Headlight")
    for spec in s["tail_lamps"]:
        lamp(car, shell, "back", spec, "BrakeLight")
    for g in s["grilles"]:
        view = g.get("view", "front")
        o = rounded(g["shape"], min(g.get("r", 0.1), 0.14), 2, True)
        mirror = g.get("mirror", False)
        car.patch("Trim", shell, view, o, 0.03, mirror=mirror)
        if g.get("chrome"):
            car.line("Chrome", shell, view, o, g["chrome"], 0.07, step=9, closed=True, mirror=mirror)
        lo, hi = o.min(0), o.max(0)
        rows = g.get("bars", 0) or (0 if g.get("uprights") else int((hi[1] - lo[1]) / 0.2))
        bright = g.get("bar_mat", "Chrome") if g.get("bars") else "Trim"
        bar = {"Trim": "Detail#565b66"}.get(bright, bright)
        for k in range(rows):
            y = lo[1] + (hi[1] - lo[1]) * (k + 1) / (rows + 1)
            xs = crossings(o, y)
            if xs:
                car.line(bar, shell, view, [(xs[0] + 0.07, y), (xs[-1] - 0.07, y)], 0.065, 0.055, mirror=mirror, step=0.8)
        for k in range(g.get("uprights", 0)):
            x = lo[0] + (hi[0] - lo[0]) * (k + 1) / (g["uprights"] + 1)
            car.line("Chrome", shell, view, [(x, lo[1] + 0.08), (x, hi[1] - 0.08)], 0.085, 0.055, mirror=mirror)
    if s["plate"]:
        words, yf, yb = s["plate"]
        for view, y in (("front", yf), ("back", yb)):
            if y is not None:
                plate(car, shell, view, words, y, s["plate_out"])


def plate(car, shell, view, words, y, out=0.0, x=0.0, w=1.65, h=0.46):
    k = 1 if view == "front" else -1
    p, _, _ = shell.cast((x, y, -30 * k), (0, 0, k))
    p[2] -= out * k
    car.box(WHITE, (x, y, p[2] - 0.05 * k), (w, h, 0.09), 0.03)
    face = p[2] - 0.105 * k
    from shape import facing, lettering
    P, F = lettering(words)
    size = min(h * 0.58, w * 0.84 / np.ptp(P[:, 0]))
    V = np.stack([x - P[:, 0] * size * k, y + P[:, 1] * size, np.full(len(P), face)], 1)
    car.folded(INK, V, facing(V, F, np.tile((0, 0, -k), (len(V), 1))))


def crossings(O, y):
    out = []
    for a, b in zip(O, np.roll(O, -1, 0)):
        if (a[1] > y) != (b[1] > y):
            out.append(a[0] + (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]))
    return sorted(out)


def sides(car, s, shell, cab):
    low = float(curve(s["low"], 0.0))
    for z0, z1, y0, y1 in s["doors"]:  # (front z, rear z, bottom, top)
        car.line("Trim", shell, "side", [(z0, y1), (z0, y0), (z1, y0), (z1, y1)], 0.06, 0.015, mirror=True, step=0.9)
        if s["handles"]:
            hy = y1 - 0.42
            p, _, _ = shell.cast((30, hy, z1 - 0.6), (-1, 0, 0))
            car.box("Trim", (p[0], hy - 0.01, z1 - 0.6), (0.05, 0.2, 0.72), 0.02, mirror=True)
            car.box(s["handles"], (p[0] + 0.05, hy, z1 - 0.6), (0.09, 0.1, 0.62), 0.03, mirror=True)
    if s["hood_line"]:
        z0, z1, x0, x1 = s["hood_line"]
        car.line("Trim", shell, "top", [(x1, z1), (x0, z0), (-x0, z0), (-x1, z1)], 0.055, 0.015, step=0.9)
    if s["mirrors"]:
        z, y, _ = s["mirrors"]
        x = max(shell.cast((30, y - 0.25, z), (-1, 0, 0))[0][0] - 0.12, (cab.cast((30, y, z), (-1, 0, 0))[0][0] - 0.1) if cab else 0)
        car.box(s["mirror_mat"], (x + 0.44, y + 0.16, z), (0.6, 0.4, 0.3), 0.05, mirror=True)
        car.box("Chrome", (x + 0.44, y + 0.16, z + 0.15), (0.5, 0.3, 0.03), 0.01, mirror=True)
        car.tube("Trim", [(x - 0.05, y - 0.12, z + 0.02), (x + 0.3, y + 0.08, z)], 0.055, 5, mirror=True)
    reach = s["wheel"] / 2 + s["arch"]
    if s["sill"]:
        a, b = s["axles"][0] + reach + 0.12, s["axles"][1] - reach - 0.12
        p, _, _ = shell.cast((30, low + 0.32, 0), (-1, 0, 0))
        car.box(s["sill"], (p[0] - 0.08, low + 0.1, (a + b) / 2), (0.4, 0.26, b - a), 0.04, mirror=True)
    if s["markers"]:  # small amber and red side lights
        y = s["markers"]
        for z, look in ((s["zf"] + s["corner_f"] + 0.45, AMBER), (s["zb"] - s["corner_b"] - 0.4, RED)):
            if min(math.hypot(z - za, y - s["wheel"] / 2) for za in s["axles"]) > reach + 0.3:
                car.patch(look, shell, "side", [(z - 0.24, y - 0.07), (z + 0.24, y - 0.07), (z + 0.24, y + 0.07), (z - 0.24, y + 0.07)], 0.03, mirror=True)
    for x, y, rad in s["exhausts"]:
        p, _, _ = shell.cast((x, y, 30), (0, 0, -1))
        z = p[2]
        rad *= 1.1
        car.lathe("Chrome", [(rad, z - 0.5), (rad, z + 0.24), (rad, z + 0.24), (rad * 0.76, z + 0.24)], (x, y, 0), "z", 12, mirror=x != 0)
        car.lathe("Trim", [(rad * 0.76, z + 0.2), (0.001, z + 0.2)], (x, y, 0), "z", 12, mirror=x != 0)
