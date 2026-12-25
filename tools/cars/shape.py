"""Car geometry. Game coordinates in studs: +X right, +Y up, front of the car = -Z.

Helpers for folded-panel bodywork (see body.py): flat panels that meet at crisp edges, solids, and "patches":
lights, grilles, lettering and seams drawn in 2D and projected onto the panels, so they follow every fold.
Everything ends up in one mesh per material, which keeps a car to a handful of draw calls. A material written
"Detail#c23a34" goes into the Detail mesh with that colour painted on its corners.
"""
import math
import bpy
import numpy as np
from mathutils import Vector, geometry
from mathutils.bvhtree import BVHTree


# curves ----------------------------------------------------------------------------------------------
def curve(points, z):
    """Monotone cubic through (z, value) points."""
    p = np.array(points, float)
    x, y = p[:, 0], p[:, 1]
    if len(x) == 1:
        return np.full(np.shape(z), y[0])
    h, d = np.diff(x), np.diff(y) / np.diff(x)
    m = np.zeros(len(x))
    m[0], m[-1] = d[0], d[-1]
    for i in range(1, len(x) - 1):
        if d[i - 1] * d[i] > 0:
            a, b = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
            m[i] = (a + b) / (a / d[i - 1] + b / d[i])
    z = np.clip(z, x[0], x[-1])
    i = np.clip(np.searchsorted(x, z) - 1, 0, len(h) - 1)
    t = (z - x[i]) / h[i]
    return ((1 + 2 * t) * (1 - t) ** 2 * y[i] + t * (1 - t) ** 2 * h[i] * m[i] + t * t * (3 - 2 * t) * y[i + 1] + t * t * (t - 1) * h[i] * m[i + 1])


def rounded(points, radius, steps=4, closed=False):
    """Polyline with its corners rounded off. A point may carry its own radius: (x, y, r)."""
    n, out = len(points), []
    for i, p in enumerate(points):
        c = np.array(p[:2], float)
        r = p[2] if len(p) > 2 else radius
        if (not closed and i in (0, n - 1)) or r <= 0:
            out.append(c)
            continue
        a, b = np.array(points[i - 1][:2], float), np.array(points[(i + 1) % n][:2], float)
        la, lb = np.linalg.norm(a - c), np.linalg.norm(b - c)
        s, e = c + (a - c) / la * min(r, la * 0.49), c + (b - c) / lb * min(r, lb * 0.49)
        for k in range(steps + 1):
            t = k / steps
            out.append((1 - t) ** 2 * s + 2 * t * (1 - t) * c + t * t * e)
    return np.array(out)


def ellipse(x, y, rx, ry=None, n=18):
    ry = ry or rx
    return np.array([(x + rx * math.cos(2 * math.pi * k / n), y + ry * math.sin(2 * math.pi * k / n)) for k in range(n)])


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def quarter(n_exp, count):
    """Superellipse quarter as (cos-part, sin-part), points spread by length and by bend."""
    a = np.linspace(0, math.pi / 2, 400)
    c, s = np.cos(a) ** (2 / n_exp), np.sin(a) ** (2 / n_exp)
    seg = np.hypot(np.diff(c), np.diff(s))
    ang = np.unwrap(np.arctan2(np.diff(s), np.diff(c)))
    w = np.concatenate([[0], np.cumsum(seg + 0.55 * np.abs(np.diff(ang, prepend=ang[0])))])
    at = np.interp(np.linspace(0, w[-1], count), w, a)
    at[0], at[-1] = 0, math.pi / 2
    c, s = np.cos(at) ** (2 / n_exp), np.sin(at) ** (2 / n_exp)
    c[-1] = 0
    return c, s


# meshes ----------------------------------------------------------------------------------------------
def vertex_normals(V, F):
    n = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    N = np.zeros_like(V)
    for k in range(3):
        np.add.at(N, F[:, k], n)
    return N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)


def crisp(V, F, angle=32):
    """Corners split wherever two panels meet at more than `angle`: flat panels, sharp folds, smooth curves."""
    V, F = np.asarray(V, float), np.asarray(F, int)
    n = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    area = np.linalg.norm(n, axis=1, keepdims=True)
    u, limit = n / np.maximum(area, 1e-12), math.cos(math.radians(angle))
    around = [[] for _ in range(len(V))]
    for f, tri in enumerate(F.tolist()):
        for v in tri:
            around[v].append(f)
    N = np.empty((len(F), 3, 3))
    for f, tri in enumerate(F.tolist()):
        for k, v in enumerate(tri):
            near = around[v]
            N[f, k] = n[near][(u[near] @ u[f]) >= limit].sum(0) if area[f] > 1e-9 else u[f]
    N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-12)
    return V[F].reshape(-1, 3), N.reshape(-1, 3), np.arange(len(F) * 3).reshape(-1, 3)


def tidy(V, F):
    """Weld equal points and drop collapsed triangles."""
    key = np.round(V, 4) + 0.0
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    F = inv.reshape(-1)[F]
    F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]
    return V[first], F


def grid_faces(rows, cols, wrap):
    F, ids = [], np.arange(rows * cols).reshape(rows, cols)
    for i in range(rows - 1):
        for j in range(cols if wrap else cols - 1):
            a, b, c, d = ids[i, j], ids[i, (j + 1) % cols], ids[i + 1, (j + 1) % cols], ids[i + 1, j]
            F += [(a, b, c), (a, c, d)]
    return np.array(F)


class Surface:
    """A triangle mesh of flat panels that patches can be projected onto."""

    def __init__(self, V, F):
        self.V, self.F, self.N = V, F, vertex_normals(V, F)
        self.arches = []  # (z, y, radius) wheel openings that side patches must avoid
        self.FN = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
        self.FN /= np.maximum(np.linalg.norm(self.FN, axis=1, keepdims=True), 1e-9)
        self.tree = BVHTree.FromPolygons([Vector(v) for v in V], [tuple(int(i) for i in f) for f in F])

    def normal(self, p, face):
        return self.FN[face]

    def cast(self, origin, direction):
        hit, _, face, _ = self.tree.ray_cast(Vector(origin), Vector(direction))
        if hit is None:
            hit, _, face, _ = self.tree.find_nearest(Vector(origin) + Vector(direction) * 30)
            return np.array(hit), self.normal(hit, face), False
        return np.array(hit), self.normal(hit, face), True


class Car:
    """Collects triangles per material: Paint, Accent, Trim, Glass, Chrome, Headlight, BrakeLight, ..."""

    def __init__(self):
        self.parts = {}

    def add(self, material, V, N, F):
        V, N, F = np.array(V, float), np.array(N, float), np.array(F, int)
        if len(F) == 0:
            return
        # faces must wind the same way as their normals
        fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
        flip = (fn * N[F].sum(1)).sum(1) < 0
        F[flip] = F[flip][:, ::-1]
        keep = np.linalg.norm(fn, axis=1) > 1e-7
        self.parts.setdefault(material, []).append((V, N, F[keep]))

    def folded(self, material, V, F, mirror=False, angle=32):
        """Adds bare panels, working out their shading."""
        F = np.array(F, int).reshape(-1, 3)
        if len(F):
            (self.mirrored if mirror else self.add)(material, *crisp(*tidy(np.array(V, float), F), angle))

    def mirrored(self, material, V, N, F):
        self.add(material, V, N, F)
        m = np.array([-1, 1, 1])
        self.add(material, np.array(V) * m, np.array(N) * m, F)

    def merged(self):
        """Mesh name -> (V, N, F), plus (colour table, index per vertex) for meshes with painted corners."""
        groups = {}
        for name, chunks in self.parts.items():
            mesh, _, colour = name.partition("#")
            groups.setdefault(mesh, []).extend((c, colour) for c in chunks)
        out = {}
        for name, chunks in groups.items():
            V, N, F, C, base = [], [], [], [], 0
            table = sorted({c for _, c in chunks})
            for (v, n, f), colour in chunks:
                V.append(v); N.append(n); F.append(f + base); C.append(np.full(len(v), table.index(colour)))
                base += len(v)
            V, N, F, C = np.concatenate(V), np.concatenate(N), np.concatenate(F), np.concatenate(C)
            key = np.round(np.concatenate([V * 500, N * 40, C[:, None]], 1)).astype(int)
            _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
            F = inv.reshape(-1)[F]
            F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]
            mesh = (V[first], N[first], F)
            if table != [""]:
                rgb = [tuple(int((c or "ffffff")[i:i + 2], 16) for i in (0, 2, 4)) for c in table]
                mesh += ((rgb, C[first]),)
            out[name] = mesh
        return out

    # simple solids ------------------------------------------------------------------------------------
    def box(self, material, centre, size, r=0.08, rot=(0, 0, 0), mirror=False, taper=1.0):
        """Rounded box: bevels shade as if curved. `taper` narrows the far (+Z) end."""
        h = np.array(size, float) / 2
        r = min(r, *(h * 0.95))
        V, N = [], []
        idx = {}
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    for ax in range(3):
                        s = np.array([sx, sy, sz], float)
                        p = s * (h - r)
                        p[ax] = s[ax] * h[ax]
                        n = np.zeros(3); n[ax] = s[ax]
                        if sz > 0:
                            p[0] *= taper
                        idx[(sx, sy, sz, ax)] = len(V)
                        V.append(p); N.append(n)
        F = []
        for ax in range(3):
            o = [a for a in range(3) if a != ax]
            for s in (-1, 1):
                def k(a, b):
                    t = [0, 0, 0]; t[ax] = s; t[o[0]] = a; t[o[1]] = b
                    return idx[(*t, ax)]
                F += [(k(-1, -1), k(1, -1), k(1, 1)), (k(-1, -1), k(1, 1), k(-1, 1))]
            for a in (-1, 1):
                for b in (-1, 1):
                    def e(s, w):
                        t = [0, 0, 0]; t[ax] = s; t[o[0]] = a; t[o[1]] = b
                        return idx[(*t, w)]
                    F += [(e(-1, o[0]), e(1, o[0]), e(1, o[1])), (e(-1, o[0]), e(1, o[1]), e(-1, o[1]))]
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    F.append(tuple(idx[(sx, sy, sz, a)] for a in range(3)))
        R = rotation(rot)
        V, N = np.array(V) @ R.T + np.array(centre, float), np.array(N) @ R.T
        (self.mirrored if mirror else self.add)(material, V, N, F)

    def lathe(self, material, profile, centre, axis="x", segments=20, mirror=False, smooth=True, squash=1.0):
        """Spin (radius, offset) points round an axis. Repeat a point to get a hard edge there."""
        P = np.array(profile, float)
        V, N, F = [], [], []
        runs, start = [], 0
        for i in range(1, len(P)):
            if np.allclose(P[i], P[i - 1]):
                runs.append(P[start:i]); start = i
        runs.append(P[start:])
        for run in runs:
            if len(run) < 2:
                continue
            t = np.gradient(run, axis=0)
            nr, no = -t[:, 1], t[:, 0]
            l = np.maximum(np.hypot(nr, no), 1e-9)
            nr, no = nr / l, no / l
            base = len(V)
            for (r, o), a, b in zip(run, nr, no):
                for k in range(segments):
                    th = 2 * math.pi * k / segments
                    c, s = math.cos(th), math.sin(th) * squash
                    V.append((o, r * c, r * s)); N.append((b, a * c, a * s))
            for i in range(len(run) - 1):
                for k in range(segments):
                    a, b = base + i * segments + k, base + i * segments + (k + 1) % segments
                    F += [(a, b, b + segments), (a, b + segments, a + segments)]
        V, N = np.array(V), np.array(N)
        if axis == "z":
            V, N = V[:, [2, 1, 0]], N[:, [2, 1, 0]]
        elif axis == "y":
            V, N = V[:, [1, 0, 2]], N[:, [1, 0, 2]]
        # profile direction decides the side; make normals face away from the axis on average
        V = V + np.array(centre, float)
        (self.mirrored if mirror else self.add)(material, V, N, F)

    def tube(self, material, path, r, sides=6, mirror=False):
        path = np.array(path, float)
        V, N, F = [], [], []
        T = np.gradient(path, axis=0)
        for p, t in zip(path, T):
            t = t / np.linalg.norm(t)
            u = np.cross(t, (0, 1, 0) if abs(t[1]) < 0.9 else (1, 0, 0)); u /= np.linalg.norm(u)
            w = np.cross(t, u)
            for k in range(sides):
                th = 2 * math.pi * k / sides
                n = u * math.cos(th) + w * math.sin(th)
                V.append(p + n * r); N.append(n)
        for i in range(len(path) - 1):
            for k in range(sides):
                a, b = i * sides + k, i * sides + (k + 1) % sides
                F += [(a, b, b + sides), (a, b + sides, a + sides)]
        for end, i in ((-1, 0), (1, len(path) - 1)):
            b = len(V)
            t = T[i] / np.linalg.norm(T[i]) * end
            for k in range(sides):
                V.append(V[i * sides + k]); N.append(t)
            F += [(b, b + k, b + k + 1) for k in range(1, sides - 1)]
        (self.mirrored if mirror else self.add)(material, V, N, F)

    # patches ------------------------------------------------------------------------------------------
    def patch(self, material, surface, view, outline, lift=0.03, cell=0.45, mirror=False):
        """Cut a filled 2D outline out of the surface itself, so it can never sink into a curved panel.
        view: front/back (x, y), side (z, y), top (x, z)."""
        del cell
        O = np.array(outline, float)
        lo, hi = O.min(0) - 0.01, O.max(0) + 0.01
        ax, look = {"front": ((0, 1), (0, 0, 1)), "back": ((0, 1), (0, 0, -1)), "side": ((2, 1), (-1, 0, 0)), "top": ((0, 2), (0, -1, 0))}[view]
        flat, look = surface.V[:, ax], np.array(look, float)
        T = flat[surface.F]
        near = ((T.max(1) >= lo) & (T.min(1) <= hi)).all(1) & ((surface.FN @ look) < (-0.05 if view == "side" else -0.2))
        if view in ("front", "back") and near.any():  # not the sides of the car, seen edge-on further along
            depth = surface.V[surface.F].mean(1) @ look
            near &= depth < depth[near].min() + (2.4 if view == "front" else 1.0)
        pts, index, edges = [Vector(p) for p in O], {}, [(i, (i + 1) % len(O)) for i in range(len(O))]
        for f in np.nonzero(near)[0]:
            c = surface.V[surface.F[f]].mean(0)
            hit = surface.tree.ray_cast(Vector(c - look * 60), Vector(look))
            if hit[0] is None or (np.array(hit[0]) - c) @ look < -0.05:
                continue  # hidden behind something nearer
            ids = []
            for v in surface.F[f]:
                if v not in index:
                    index[v] = len(pts)
                    pts.append(Vector(flat[v]))
                ids.append(index[v])
            edges += [(ids[0], ids[1]), (ids[1], ids[2]), (ids[2], ids[0])]
        arches = surface.arches if view == "side" else []
        for z, y, r in arches:
            base = len(pts)
            pts += [Vector((z + r * math.cos(2 * math.pi * k / 40), y + r * math.sin(2 * math.pi * k / 40))) for k in range(40)]
            edges += [(base + k, base + (k + 1) % 40) for k in range(40)]
        covered = flat[surface.F[[f for f in np.nonzero(near)[0]]]] if near.any() else np.zeros((0, 3, 2))
        P, _, faces, *_ = geometry.delaunay_2d_cdt(pts, edges, [], 0, 1e-4)
        P = np.array([p[:] for p in P])
        F = [t for f in faces for t in ((f[0], f[i], f[i + 1]) for i in range(1, len(f) - 1))
             if inside(O, P[list(t)].mean(0)) and on_any(covered, P[list(t)].mean(0)) and all(np.hypot(*(P[list(t)].mean(0) - (z, y))) > r for z, y, r in arches)]
        if not F:
            return
        used, F = np.unique(np.array(F), return_inverse=True)
        V, N = self.project(surface, view, P[used], lift)
        F = F.reshape(-1, 3)
        self.folded(material, V, facing(V, F, N), mirror)

    def line(self, material, surface, view, points, width=0.06, lift=0.02, mirror=False, step=0.3, closed=False):
        """Thin strip along a 2D polyline: door gaps, chrome strips, light bars. It bends with every fold it crosses."""
        del step
        P = [np.array(p, float) for p in points]
        if closed:
            P.append(P[0])
        n = len(P)
        T = [(b - a) / max(np.linalg.norm(b - a), 1e-9) for a, b in zip(P, P[1:])]
        off = []
        for i in range(n):  # mitred corners
            before, after = (T[i - 1] if i else (T[-1] if closed else T[0])), (T[i] if i < n - 1 else (T[0] if closed else T[-1]))
            m = before + after
            m = m / max(np.linalg.norm(m), 1e-9)
            off.append(np.array([-m[1], m[0]]) * width / 2 / max(m @ after, 0.4))
        for i in range(n - 1):
            self.patch(material, surface, view, [P[i] + off[i], P[i + 1] + off[i + 1], P[i + 1] - off[i + 1], P[i] - off[i]], lift, mirror=mirror)

    def write(self, material, surface, view, words, centre, height, lift=0.03, both=True):
        """Lettering on a panel. On the sides it reads the right way round on both."""
        P, F = lettering(words)
        P = P * height
        u = {"front": -1, "back": 1, "side": -1}[view]
        for side in ((1, -1) if view == "side" and both else (1,)):
            at = np.stack([centre[0] + P[:, 0] * u * side, centre[1] + P[:, 1]], 1)
            V, N = self.project(surface, view, at, lift)
            f = facing(V, F, N)
            if side < 0:
                V, f = V * (-1, 1, 1), f[:, ::-1]
            self.folded(material, V, f)

    @staticmethod
    def project(surface, view, pts, lift):
        V, N = [], []
        for a, b in pts:
            o, d = {"front": ((a, b, -30), (0, 0, 1)), "back": ((a, b, 30), (0, 0, -1)), "side": ((30, b, a), (-1, 0, 0)), "top": ((a, 30, b), (0, -1, 0))}[view]
            p, n, hit = surface.cast(o, d)
            for k in range(1, 9):  # just off the edge: step back onto the car
                if hit or view == "side":
                    break
                p, n, hit = surface.cast((o[0] * (1 - 0.012 * k), o[1], o[2]), d)
            V.append(p + n * lift); N.append(n)
        return np.array(V), np.array(N)


def facing(V, F, N):
    """Triangles turned to face the way their corners' normals point."""
    F = np.array(F, int).reshape(-1, 3)
    fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    flip = (fn * N[F].sum(1)).sum(1) < 0
    F[flip] = F[flip][:, ::-1]
    return F


def fill(outer, holes=()):
    """Triangulates a 2D outline with holes. Returns points and triangles."""
    pts, edges = [], []
    for loop in (outer, *holes):
        b, n = len(pts), len(loop)
        pts += [Vector((float(p[0]), float(p[1]))) for p in loop]
        edges += [(b + i, b + (i + 1) % n) for i in range(n)]
    P, _, faces, *_ = geometry.delaunay_2d_cdt(pts, edges, [], 0, 1e-5)
    P = np.array([p[:] for p in P])
    F = [(f[0], f[i], f[i + 1]) for f in faces for i in range(1, len(f) - 1)]
    F = [t for t in F if inside(np.asarray(outer), P[list(t)].mean(0)) and not any(inside(np.asarray(h), P[list(t)].mean(0)) for h in holes)]
    return P, np.array(F, int).reshape(-1, 3)


WORDS = {}


def lettering(words):
    """A word, or several lines, as flat triangles, one unit high in all and centred."""
    if words not in WORDS:
        text = bpy.data.curves.new("words", "FONT")
        text.body, text.align_x, text.align_y = words, "CENTER", "CENTER"
        text.resolution_u, text.offset, text.space_character, text.space_line = 2, 0.022, 1.08, 0.85
        ob = bpy.data.objects.new("words", text)
        bpy.context.scene.collection.objects.link(ob)
        dg = bpy.context.evaluated_depsgraph_get()
        dg.update()
        ev = ob.evaluated_get(dg)
        mesh = ev.to_mesh()
        mesh.calc_loop_triangles()
        P = np.array([v.co[:2] for v in mesh.vertices], float)
        F = np.array([t.vertices[:] for t in mesh.loop_triangles], int)
        ev.to_mesh_clear()
        bpy.data.objects.remove(ob)
        lo, hi = P.min(0), P.max(0)
        WORDS[words] = ((P - (lo + hi) / 2) / (hi[1] - lo[1]), F)
    return WORDS[words]


def rotation(deg):
    x, y, z = (math.radians(d) for d in deg)
    cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
    return np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]) @ np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]]) @ np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])


def inside(O, q):
    x, y, r = q[0], q[1], False
    for (x1, y1), (x2, y2) in zip(O, np.roll(O, -1, 0)):
        if (y1 > y) != (y2 > y) and x < (x2 - x1) * (y - y1) / (y2 - y1) + x1:
            r = not r
    return r


def on_any(T, q):
    """Is the point inside any of these 2D triangles?"""
    if not len(T):
        return False
    a, b, c = T[:, 0], T[:, 1], T[:, 2]
    side = lambda p, r: (r[:, 0] - p[:, 0]) * (q[1] - p[:, 1]) - (r[:, 1] - p[:, 1]) * (q[0] - p[:, 0])
    u, v, w = side(a, b), side(b, c), side(c, a)
    return bool((((u >= -1e-6) & (v >= -1e-6) & (w >= -1e-6)) | ((u <= 1e-6) & (v <= 1e-6) & (w <= 1e-6))).any())


def split_height(V, N, F, y):
    """Cut triangles along a horizontal plane. Returns V, N, faces above, faces below."""
    V, N, up, down, made = V.tolist(), N.tolist(), [], [], {}

    def mid(a, b):
        k = (min(a, b), max(a, b))
        if k not in made:
            t = (y - V[a][1]) / (V[b][1] - V[a][1])
            made[k] = len(V)
            V.append([p + (q - p) * t for p, q in zip(V[a], V[b])]); N.append([p + (q - p) * t for p, q in zip(N[a], N[b])])
        return made[k]
    for f in F.tolist():
        above = [V[i][1] >= y for i in f]
        if all(above) or not any(above):
            (up if above[0] else down).append(f)
            continue
        k = next(i for i in range(3) if above[i] != above[(i + 1) % 3] and above[i] != above[(i + 2) % 3])
        a, b, c = f[k], f[(k + 1) % 3], f[(k + 2) % 3]
        p, q = mid(a, b), mid(a, c)
        (up if above[k] else down).append([a, p, q])
        (down if above[k] else up).extend([[p, b, c], [p, c, q]])
    return np.array(V), np.array(N), np.array(up).reshape(-1, 3), np.array(down).reshape(-1, 3)


def edge_distance(O, q):
    a, b, q = O, np.roll(O, -1, 0), np.array(q)
    t = np.clip(((q - a) * (b - a)).sum(1) / np.maximum(((b - a) ** 2).sum(1), 1e-9), 0, 1)
    return np.linalg.norm(a + (b - a) * t[:, None] - q, axis=1).min()


# cutting ---------------------------------------------------------------------------------------------
def to_object(name, V, F, materials):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(v) for v in V], [], [tuple(int(i) for i in f) for f in F])
    ob = bpy.data.objects.new(name, mesh)
    for k in range(4):
        mesh.materials.append(bpy.data.materials.get(f"slot{k}") or bpy.data.materials.new(f"slot{k}"))
    mesh.polygons.foreach_set("material_index", np.array(materials, np.int32))
    bpy.context.scene.collection.objects.link(ob)
    return ob


def cut(V, F, slots, cutters):
    """Subtract closed (V, F, slot) cutters. Returns triangles plus the slot of each; cut walls take the cutter's slot."""
    body = to_object("shell", V, F, slots)
    made = [body]
    for i, (cv, cf, slot) in enumerate(cutters):
        ob = to_object(f"cut{i}", cv, cf, np.full(len(cf), slot))
        made.append(ob)
        m = body.modifiers.new(f"cut{i}", "BOOLEAN")
        m.operation, m.object, m.solver, m.material_mode = "DIFFERENCE", ob, "EXACT", "INDEX"
    dg = bpy.context.evaluated_depsgraph_get()
    dg.update()
    ev = body.evaluated_get(dg)
    mesh = ev.to_mesh()
    mesh.calc_loop_triangles()
    W = np.array([v.co[:] for v in mesh.vertices])
    T = np.array([t.vertices[:] for t in mesh.loop_triangles])
    S = np.array([mesh.polygons[t.polygon_index].material_index for t in mesh.loop_triangles])
    ev.to_mesh_clear()
    for ob in made:
        me = ob.data
        bpy.data.objects.remove(ob)
        bpy.data.meshes.remove(me)
    return W, T, S


def cylinder(x0, x1, y, z, r, n=28):
    V = [(x, y + r * math.sin(2 * math.pi * k / n), z + r * math.cos(2 * math.pi * k / n)) for x in (x0, x1) for k in range(n)]
    F = []
    for k in range(n):
        a, b = k, (k + 1) % n
        F += [(a, b, b + n), (a, b + n, a + n)]
    F += [(0, k + 1, k) for k in range(1, n - 1)] + [(n, n + k, n + k + 1) for k in range(1, n - 1)]
    return outward(np.array(V, float), np.array(F))


def block(lo, hi):
    V = np.array([(x, y, z) for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])], float)
    F = np.array([(0, 1, 3), (0, 3, 2), (4, 6, 7), (4, 7, 5), (0, 4, 5), (0, 5, 1), (2, 3, 7), (2, 7, 6), (0, 2, 6), (0, 6, 4), (1, 5, 7), (1, 7, 3)])
    return outward(V, F)


def outward(V, F):
    vol = (V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum()
    return V, (F if vol > 0 else F[:, ::-1])
