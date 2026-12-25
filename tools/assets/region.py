"""The world as a plan: roads, river, what stands where, and what the terrain has to know about it.

Roads are lists of points. Each stretch between two points becomes an edge of the GPS graph, so what is drawn and
what can be driven are always the same thing. Roads are flat parts; the land round them is terrain (terrain.py).
"""
import math, random
from dsl import Asset
import homes

# land limits (studs); the sea is to the east
X0, X1, Z0, Z1 = -2200, 2060, -2300, 2000
RIVER = 52                                          # half width of the river
MOTORWAY, MAIN, ROAD, STREET, LANE = 34, 26, 22, 20, 17         # road half widths
GROUND = -0.45                                      # height of flat land


def river_x(z):
    """Centre of the river between the town and the docks."""
    return 1282 + 34 * math.sin(z / 330.0 + 0.6) + 16 * math.sin(z / 141.0)


# ================================================================== geometry
def dist(p, q):
    return math.hypot(q[0] - p[0], q[1] - p[1])


def unit(p, q):
    ln = dist(p, q)
    return (q[0] - p[0]) / ln, (q[1] - p[1]) / ln


def move(p, q, d):
    u = unit(p, q)
    return p[0] + u[0] * d, p[1] + u[1] * d


def seg(p, a, b):
    dx, dz = b[0] - a[0], b[1] - a[1]
    t = max(0, min(1, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dz) / (dx * dx + dz * dz)))
    return math.hypot(p[0] - a[0] - dx * t, p[1] - a[1] - dz * t)


def heading(dx, dz):
    """Yaw that turns an asset's back (+Z) along (dx, dz), so its front looks the other way."""
    return math.degrees(math.atan2(dx, dz))


def turned(x, z, ry, dx, dz):
    """World position of the point (dx, dz) of something that stands at (x, z) with yaw ry."""
    a = math.radians(ry)
    return x + dx * math.cos(a) + dz * math.sin(a), z - dx * math.sin(a) + dz * math.cos(a)


def curve(points, step, closed=False):
    """Smooth line through the points (centripetal Catmull-Rom), sampled about every `step` studs. Keeps the points."""
    n, out = len(points), []
    get = (lambda i: points[i % n]) if closed else (lambda i: points[i] if 0 <= i < n else
           ((2 * points[0][0] - points[1][0], 2 * points[0][1] - points[1][1]) if i < 0 else (2 * points[-1][0] - points[-2][0], 2 * points[-1][1] - points[-2][1])))
    for i in range(n if closed else n - 1):
        p = [get(i + k) for k in (-1, 0, 1, 2)]
        t = [0.0]
        for a, b in zip(p, p[1:]):
            t.append(t[-1] + max(1e-6, dist(a, b)) ** 0.5)
        m = max(1, round(dist(p[1], p[2]) / step))
        part = []
        for k in range(m):
            u = t[1] + (t[2] - t[1]) * k / m
            lerp = lambda a, b, ta, tb: tuple(((tb - u) * v + (u - ta) * w) / (tb - ta) for v, w in zip(a, b))
            a1, a2, a3 = lerp(p[0], p[1], t[0], t[1]), lerp(p[1], p[2], t[1], t[2]), lerp(p[2], p[3], t[2], t[3])
            part.append(lerp(lerp(a1, a2, t[0], t[2]), lerp(a2, a3, t[1], t[3]), t[1], t[2]))
        if all(seg(q, p[1], p[2]) < 0.5 for q in part):   # a straight needs no points along it
            part = part[:1]
        out += part
    return out if closed else out + [points[-1]]


STYLE = {   # verge: width, colour, material
    "motorway": (5, "tarmacworn", "Asphalt"), "main": (2.6, "slabgrey", "Pavement"), "street": (2.6, "slabgrey", "Pavement"),
    "lane": (3.4, "gravel", "Pebble"), "yard": (0, None, None), "drive": (1.6, "slabgrey", "Pavement"), "country": (4, "gravel", "Pebble")}


class Region:
    def __init__(self, g, far, lib):
        self.g, self.far, self.lib = g, far, lib
        self.placements, self.locations, self.nodes, self.edges = [], [], [], []
        self.index, self.style = {}, {}                   # node by rounded position; road style by edge
        self.fx = random.Random(4242)
        self.solid = []                                   # (x, z, radius) already taken by buildings
        self.trees = []
        self.roads, self.motorway = [], []
        self.track = []                                   # stretches of the race track: x, z, x, z, half width with run-off and walls
        # for terrain.py
        self.pads, self.beds, self.lawns, self.lakes, self.fields, self.bridges = [], [], [], [], [], []
        self.signals = set()

    # ------------------------------------------------------------ roads
    def node(self, p):
        key = (round(p[0]), round(p[1]))
        if key not in self.index:
            self.nodes.append(dict(x=round(p[0], 1), z=round(p[1], 1)))
            self.index[key] = len(self.nodes)
        return self.index[key]

    def road(self, points, half, style, step=None, name=None):
        if step:
            points = curve(points, step)
        ids = [self.node(p) for p in points]
        for a, b in zip(ids, ids[1:]):
            self.edges.append((a, b, half))
        self.roads.append(dict(ids=ids, half=half, style=style, name=name))
        return ids

    def at(self, i):
        n = self.nodes[i - 1]
        return n["x"], n["z"]

    def I(self, x, z):
        return self.index[(round(x), round(z))]

    def named(self, name):
        return next(r["ids"] for r in self.roads if r["name"] == name)

    def road_gap(self, x, z):
        """Distance to the nearest edge of tarmac."""
        return min(seg((x, z), self.at(a), self.at(b)) - half for a, b, half in self.edges)

    def clear(self, x, z, r, roads=True, buildings=True):
        """Is a circle free of roads, the track, water and buildings?"""
        if abs(x - river_x(z)) < RIVER + 8 + r or any(math.hypot(x - a, z - b) < c + r for a, b, c in self.lakes):
            return False
        for cx, cz, w, d, ry in self.pads:
            dx, dz = turned(0, 0, -ry, x - cx, z - cz)
            if abs(dx) < w / 2 + r and abs(dz) < d / 2 + r:
                return False
        if roads:
            for a, b, half in self.edges:
                if seg((x, z), self.at(a), self.at(b)) < half + r:
                    return False
            if self.on_track(x, z, r):
                return False
        return not buildings or all(math.hypot(x - a, z - b) > r + c for a, b, c in self.solid)

    def on_track(self, x, z, r=0):
        return any(seg((x, z), (ax, az), (bx, bz)) < half + r for ax, az, bx, bz, half in self.track)

    def crossings(self):
        """Roads that cross without a junction: the plan must not have any."""
        out = []
        for i, (a, b, _) in enumerate(self.edges):
            p, q = self.at(a), self.at(b)
            for c, d, _ in self.edges[i + 1:]:
                if {a, b} & {c, d}:
                    continue
                r, s = self.at(c), self.at(d)
                side = lambda u, v, w: (v[0] - u[0]) * (w[1] - u[1]) - (v[1] - u[1]) * (w[0] - u[0])
                if side(p, q, r) * side(p, q, s) < 0 and side(r, s, p) * side(r, s, q) < 0:
                    out.append((p, q, r, s))
        return out

    # ---------------------------------------------------------- surfaces
    def strip(self, p, q, width, top, thick, col, mat, name, **kw):
        ln = dist(p, q)
        if ln < 0.3:
            return
        m = math.ceil(ln / 2000)
        for k in range(m):
            t = (k + 0.5) / m
            self.g.box(p[0] + (q[0] - p[0]) * t, top - thick, p[1] + (q[1] - p[1]) * t, width, thick, ln / m + (0.4 if name in ("Road", "Shoulder") else 0), col, mat,
                       ry=heading(q[0] - p[0], q[1] - p[1]), name=name, **kw)

    def line(self, points, off, width, col, trim=(0, 0), dash=None, top=0.0):
        """Painted line beside a polyline, `off` studs to its right, mitred at the bends."""
        pts, n = [], len(points)
        for i, p in enumerate(points):
            ds = []
            if i > 0: ds.append(unit(points[i - 1], p))
            if i < n - 1: ds.append(unit(p, points[i + 1]))
            nx, nz = sum(-d[1] for d in ds) / len(ds), sum(d[0] for d in ds) / len(ds)
            k = off / max(0.5, nx * nx + nz * nz)
            pts.append((p[0] + nx * k, p[1] + nz * k))
        if dist(pts[0], pts[-1]) < trim[0] + trim[1] + 4:
            return
        for end in (0, 1):                                # stay back from the junctions
            left = trim[end]
            pts = pts[::-1] if end else pts
            while left > 0 and dist(pts[0], pts[1]) <= left and len(pts) > 2:
                left -= dist(pts[0], pts[1]); pts.pop(0)
            if left > 0:
                pts[0] = move(pts[0], pts[1], min(left, dist(pts[0], pts[1]) - 0.5))
            pts = pts[::-1] if end else pts
        for p, q in zip(pts, pts[1:]):
            ln = dist(p, q)
            if not dash:
                self.strip(p, q, width, top + 0.05, 0.05, col, "SmoothPlastic", "Marking", collide=False)
            else:
                m = max(1, round(ln / dash[1]))
                for k in range(m):
                    c = move(p, q, (k + 0.5) * ln / m)
                    self.g.box(c[0], top, c[1], width, 0.05, dash[0], col, ry=heading(q[0] - p[0], q[1] - p[1]), collide=False, name="Marking")

    def pad(self, x, z, w, d, ry=0, col="tarmac", mat="Asphalt", top=-0.18, name="Lot"):
        """Level surface beside a road. Terrain stays flat and grassless under it."""
        self.g.box(x, top - 0.5, z, w, 0.5, d, col, mat, ry=ry, name=name)
        self.pads.append((x, z, w, d, ry))

    def bays(self, x, z, n, ry=0, top=-0.18, cars=0.4, depth=19, gap=10.5):
        """A row of n parking bays centred on (x, z); some hold a car."""
        for k in range(n + 1):
            px, pz = turned(x, z, ry, (k - n / 2) * gap, 0)
            self.g.box(px, top, pz, 0.45, 0.05, depth, "marking", ry=ry, collide=False, name="Marking")
            if k < n and self.fx.random() < cars:
                px, pz = turned(x, z, ry, (k + 0.5 - n / 2) * gap, 0)
                self.place(self.fx.choice(("ParkedCoral", "ParkedNavy", "ParkedCream", "ParkedVan")), px, pz, ry + self.fx.choice((0, 180)), top)

    # ------------------------------------------------------------ places
    def place(self, name, x, z, ry=0, y=None, r=0, **kw):
        """Stand a model somewhere. Without a height it stands on the terrain; `r` keeps other things away."""
        self.placements.append(dict(asset=name, x=round(x, 2), y=y, z=round(z, 2), ry=round(ry, 2), sign=kw.get("sign"), look=kw.get("look"), paint=kw.get("paint"), scale=kw.get("scale")))
        if r:
            self.solid.append((x, z, r))

    def beside(self, a, b, t, side, off):
        """Point `off` studs from the centre line of stretch a-b, and the yaw that faces the road from there."""
        (ax, az), (bx, bz) = self.at(a), self.at(b)
        d = unit((ax, az), (bx, bz))
        n = (-d[1] * side, d[0] * side)
        return ax + (bx - ax) * t + n[0] * off, az + (bz - az) * t + n[1] * off, heading(*n)

    def half(self, a, b):
        return next(e[2] for e in self.edges if e[:2] in ((a, b), (b, a)))

    def stop(self, name, kind, a, b, t, side):
        """A kerbside delivery stop."""
        x, z, _ = self.beside(a, b, t, side, self.half(a, b) - 9)
        assert not self.on_track(x, z, 30), (name, "is on the race track, where nothing is ever delivered")
        edge = next([e[0], e[1]] for e in self.edges if e[:2] in ((a, b), (b, a)))
        self.locations.append(dict(id="L%02d" % (len(self.locations) + 1), name=name, kind=kind, x=round(x, 1), z=round(z, 1), edge=edge))

    def nearest(self, x, z, style=None):
        """The stretch of road nearest to a point: (a, b, t, side)."""
        best = None
        for a, b, half in self.edges:
            p, q = self.at(a), self.at(b)
            d = seg((x, z), p, q) - half
            if best is None or d < best[0]:
                u, ln = unit(p, q), dist(p, q)
                t = max(0.06, min(0.94, ((x - p[0]) * u[0] + (z - p[1]) * u[1]) / ln))
                best = (d, a, b, t, 1 if (x - p[0]) * -u[1] + (z - p[1]) * u[0] > 0 else -1)
        return best[1:]

    def lot(self, look, name, kind, x, z, ry, sign=None, paint=None, apron=None, bays=0, r=None, material=("tarmac", "Asphalt"), stop=True, y=-0.3):
        """A business: building at (x, z) facing the way ry says, paved forecourt from its front to the road, stop at the kerb.

        apron = (width, depth); it starts at the building's front and must reach the road.
        """
        a = self.lib[look]
        front = -min(p["pos"][2] - p["size"][2] / 2 for p in a.prims if p["pos"][1] < 6 and p["rot"][1][1] > 0.9 and p["shape"] == "box")
        if apron:
            w, d = apron
            cx, cz = turned(x, z, ry, 0, -front - d / 2 + 2)
            self.pad(cx, cz, w, d, ry, *material)
            if bays:
                bx, bz = turned(x, z, ry, 0, -front - 12)
                self.bays(bx, bz, bays, ry)
        half = max(abs(p["pos"][0]) + p["size"][0] / 2 for p in a.prims if p["rot"][1][1] > 0.9)
        self.place(look, x, z, ry, y, r=r or min(half + 4, 70), sign=sign, paint=paint)
        self.beds.append((x, z, 2 * half + 14, 2 * front + 10, ry))
        if stop:
            self.stop(name, kind, *self.nearest(*turned(x, z, ry, 0, -front - 12)))

    # ------------------------------------------------------------ houses
    def house(self, look, x, z, ry, street, mirrored=False, paint=None, name=None):
        """A home with its drive, path, planting, mailbox and yard. The road runs past its front."""
        fx, g = self.fx, self.g
        kind, m = look, (-1 if mirrored else 1)
        w = homes.WIDTH[kind]
        door, drive = homes.DOOR[kind] * m, homes.DRIVE[kind] * m
        L = lambda dx, dz: turned(x, z, ry, dx, dz)
        a, b, t, side = self.nearest(*L(0, -30))
        p, q = self.at(a), self.at(b)
        gap = seg((x, z), p, q) - self.half(a, b)         # from the road's edge to the middle of the house
        self.place(kind + "B" if mirrored else kind, x, z, ry, -0.35, r=w / 2 + 3, paint=paint)
        self.lawns.append((x, z, 58))
        self.beds.append((x, z, w + 9, 48, ry))
        # drive: to the garage, or beside the house where there is none
        col, mat, wide = fx.choice((("concrete", "Concrete", 15), ("concrete", "Concrete", 15), ("gravel", "Pebble", 14), ("tarmac", "Asphalt", 14)))
        end = -homes.FRONT[kind] if homes.GARAGE[kind] else 6
        c = L(drive, (end - gap) / 2)
        g.box(c[0], -0.7, c[1], wide, 0.5, gap + end, col, mat, ry=ry, name="Drive")
        self.pads.append((c[0], c[1], wide, gap + end, ry))
        # path from the drive to the porch
        front = -homes.PORCH[kind]
        lo, hi = sorted((drive, door))
        c = L((lo + hi) / 2, front - 2.5)
        g.box(c[0], -0.72, c[1], hi - lo, 0.5, 4, "slabgrey", "Pavement", ry=ry, name="Path")
        # round bushes along the front wall, clear of the door and the garage
        for k in range(6):
            bx = -w / 2 + 3 + k * (w - 6) / 5
            if abs(bx - door) > 6.5 and (not homes.GARAGE[kind] or abs(bx - drive) > 11):
                q_ = L(bx, -max(homes.FRONT[kind], 15) - 3.4)
                self.place("Bush", q_[0], q_[1], fx.randrange(360), scale=round(fx.uniform(0.75, 1.15), 2))
        # by the road
        q_ = L(drive - math.copysign(wide / 2 + 3, drive - door), -gap + 5)
        self.place("Mailbox", q_[0], q_[1], ry, paint=dict(box=fx.choice(("edge", "edge", "enamel", "navyblue", "forest"))))
        if fx.random() < 0.45:
            q_ = L(drive, -gap * 0.55 - 6)
            self.place(fx.choice(("ParkedCoral", "ParkedNavy", "ParkedCream", "ParkedVan")), q_[0], q_[1], ry + fx.choice((0, 180)), -0.2)
        # garden
        for k in range(fx.randint(2, 4)):
            an = math.radians(fx.uniform(-35, 215))
            rr = fx.uniform(w / 2 + 9, w / 2 + 26)
            q_ = L(math.cos(an) * rr, math.sin(an) * rr * 0.8 + 4)
            self.tree(fx.choice(("TreeOak", "TreeMaple", "TreeMaple", "TreeBirch", "TreePine", "TreeSpruce")), *q_)
        extra = fx.random()
        q_ = L(-math.copysign(w / 2 + 2, drive), 34)
        if extra < 0.28 and self.clear(q_[0], q_[1], 9, buildings=False):
            self.place("Shed", q_[0], q_[1], ry + 90 * fx.choice((-1, 0, 1)), paint=dict(wall=fx.choice(("barnred", "bone", "moss", "timberdark"))))
        elif extra < 0.5:
            q_ = L(-math.copysign(w / 2 + 4, drive), 4)
            self.place("WoodPile", q_[0], q_[1], ry + 90)
        elif extra < 0.72:
            self.place("PicnicTable", *L(fx.uniform(-12, 12), 32), fx.randrange(0, 180))
        if fx.random() < 0.4:                             # fence along the back
            col = fx.choice(("timberpale", "timber", "trim"))
            for k in range(-3, 4):
                q_ = L(k * 11, 48)
                if self.clear(q_[0], q_[1], 6, buildings=False) and all(math.hypot(q_[0] - s[0], q_[1] - s[1]) > s[2] + 4 for s in self.solid):
                    self.place("Fence", q_[0], q_[1], ry, paint=dict(paint=col))
        elif fx.random() < 0.45:                          # or a low one at the front
            for k in range(-3, 4):
                bx = k * 11.2
                if abs(bx - drive) > wide / 2 + 8:
                    q_ = L(bx, -gap + 7)
                    if self.clear(q_[0], q_[1], 3, buildings=False):
                        self.place("PicketFence", q_[0], q_[1], ry)
        self.stop(name or street, "House", a, b, t, side)

    def homes_along(self, ids, street, gap=112, start=60, sides=(-1, 1), limit=99):
        """Houses down both sides of a road, never two alike next to each other. Returns how many fitted."""
        fx, stretches, total = self.fx, [], 0.0
        for a, b in zip(ids, ids[1:]):
            ln = dist(self.at(a), self.at(b))
            stretches.append((total, ln, a, b)); total += ln
        numbers, built = {-1: 1, 1: 2}, 0
        for side in sides:
            s = start + (gap / 2 if side > 0 else 0)
            while s < total - 45 and built < limit:
                s0, ln, a, b = next(q for q in stretches if q[0] + q[1] >= s)
                numbers[side] += 2
                t = min(0.94, max(0.06, (s - s0) / ln))
                half = self.half(a, b)
                kind = homes.HOUSES[(self.count * 5 + 2) % 6]
                off = half + 36 + fx.uniform(-2, 9)
                x, z, ry = self.beside(a, b, t, side, off)
                if self.clear(x, z, homes.WIDTH[kind] / 2 + 1) and self.road_gap(x, z) > 32:
                    paints = homes.PAINT[kind]
                    self.house(kind, x, z, ry + fx.uniform(-2.5, 2.5), "%d %s" % (numbers[side] + 100, street), fx.random() < 0.5, paints[(self.count // 6 + self.count) % len(paints)])
                    self.count += 1; built += 1
                    s += gap
                else:
                    s += 22
        return built
    count = 0

    # ------------------------------------------------------------ planting
    def tree(self, kind, x, z, room=3.5):
        """One tree, unless something is in the way."""
        if X0 + 14 < x < X1 - 60 and Z0 + 14 < z < Z1 - 14 and self.clear(x, z, room + 2) and all((x - a) ** 2 + (z - b) ** 2 > 49 for a, b in self.trees[-160:]):
            self.place(kind, x, z, self.fx.randrange(360))
            self.trees.append((x, z))
            return True
        return False

    def grove(self, x, z, r, kinds, every=17):
        fx, n = self.fx, 0
        for _ in range(int(math.pi * r * r / (every * every * 3))):
            an, d = fx.uniform(0, math.tau), r * math.sqrt(fx.random())
            n += self.tree(fx.choice(kinds), x + math.cos(an) * d, z + math.sin(an) * d)
        return n

    def poles(self, ids, side, off, gap=128, start=30, end=0):
        """Utility poles along a road, with sagging wires between them."""
        run, last, total = start, None, 0.0
        for a, b in zip(ids, ids[1:]):
            ln = dist(self.at(a), self.at(b))
            while run < total + ln:
                x, z, ry = self.beside(a, b, (run - total) / ln, side, self.half(a, b) + off)
                if self.clear(x, z, 1.5):
                    self.place("PoleTransformer" if self.fx.random() < 0.25 else "UtilityPole", x, z, ry + 90, GROUND - 0.6)
                    self.solid.append((x, z, 1.5))
                    if last and dist(last[:2], (x, z)) < gap * 1.7:
                        for w in (-5, 5):
                            p, q = turned(last[0], last[1], last[2], w, 0), turned(x, z, ry + 90, w, 0)
                            pts = [(p[0] + (q[0] - p[0]) * t, 35.4 - 5.2 * (4 * t * (1 - t)), p[1] + (q[1] - p[1]) * t) for t in (0, 0.2, 0.5, 0.8, 1)]
                            for u, v in zip(pts, pts[1:]):
                                self.g.tube(u, v, 0.14, "edge", collide=False, shadow=False, name="Wire")
                    last = (x, z, ry + 90)
                run += gap
            total += ln

    def rails(self, ids, side, off):
        """Guard rail beside a road, open wherever another road joins."""
        for a, b in zip(ids, ids[1:]):
            ln = dist(self.at(a), self.at(b))
            n = max(1, round(ln / 24))
            for k in range(n):
                x, z, ry = self.beside(a, b, (k + 0.5) / n, side, self.half(a, b) + off)
                if self.road_gap(x, z) > off - 0.6:
                    self.place("GuardRail", x, z, ry, -0.35)


# ================================================================== drawing
def draw_roads(R):
    """Surfaces and paint. Overlapping surfaces sit a hair apart in height, so they never flicker."""
    g = R.g
    touching = {}
    for a, b, half in R.edges:
        for i, j in ((a, b), (b, a)):
            touching.setdefault(i, []).append((half, unit(R.at(i), R.at(j)), j))

    def trim(i, d, j):                                    # how far paint stays back from a junction
        cross = [h / max(0.5, abs(d[0] * e[1] - d[1] * e[0])) for h, e, k in touching[i] if k != j and abs(d[0] * e[0] + d[1] * e[1]) < 0.94]
        return min(max(cross), 60) + (14 if i in R.signals else 1) if len(touching[i]) > 2 and cross else 0

    for n, r in enumerate(R.roads):
        half, (wide, col, mat), style = r["half"], STYLE[r["style"]], r["style"]
        top = -0.004 - 0.0021 * n
        pts = [R.at(i) for i in r["ids"]]
        for k, (p, q) in enumerate(zip(pts, pts[1:])):
            R.strip(p, q, half * 2, top - 0.001 * (k % 2), 0.5, "tarmac", "Asphalt", "Road")
            if wide:
                R.strip(p, q, (half + wide) * 2, top - 0.12 - 0.001 * (k % 2), 0.45, col, mat, "Shoulder")
        ends = [pts[0], pts[-1]] if style != "motorway" else [pts[0]]
        for p, a, b in list(zip(pts[1:], pts, pts[2:])) + [(p, None, None) for p in ends]:
            if a is None or dist(a, b) < dist(a, p) + dist(p, b) - 0.02:      # round joints at the bends and the ends
                g.cyl(p[0], top - 0.504, p[1], half * 2, 0.5, "tarmac", "Asphalt", name="Road")
                if wide:
                    g.cyl(p[0], top - 0.61, p[1], (half + wide) * 2, 0.45, col, mat, name="Shoulder")
        # paint, one stretch between junctions at a time
        start = 0
        for k in range(1, len(pts)):
            if k == len(pts) - 1 or len(touching[r["ids"][k]]) > 2:
                run, ids = pts[start:k + 1], r["ids"][start:k + 1]
                cut = (trim(ids[0], unit(run[0], run[1]), ids[1]), trim(ids[-1], unit(run[-1], run[-2]), ids[-2]))
                for s in (-1, 1):
                    R.line(run, s * (half - 1.4), 0.5, "marking", cut, top=top)
                if style in ("motorway", "main"):
                    for s in (-1, 1):
                        R.line(run, s * (1.4 if style == "motorway" else 0.55), 0.45, "roadyellow", cut, top=top)
                        R.line(run, s * (half * 0.5 + 0.8), 0.5, "marking", cut, dash=(10, 38), top=top)
                elif style == "street":
                    for s in (-1, 1):
                        R.line(run, s * 0.55, 0.4, "roadyellow", cut, top=top)
                else:
                    R.line(run, 0, 0.5, "roadyellow", cut, dash=(9, 34), top=top)
                start = k
    # crossings and stop lines where there are traffic lights
    for i in R.signals:
        p = R.at(i)
        for half, d, j in touching[i]:
            back = max(h for h, e, k in touching[i] if abs(d[0] * e[0] + d[1] * e[1]) < 0.5)
            n = (-d[1], d[0])
            m = round(half / 2.6)
            for k in range(m):
                o = (k - (m - 1) / 2) * (half * 2 - 5) / m
                g.box(p[0] + d[0] * (back + 7) + n[0] * o, 0, p[1] + d[1] * (back + 7) + n[1] * o, 1.7, 0.045, 7, "marking", ry=heading(*d), collide=False, name="Marking")
            o = half / 2                                  # traffic keeps left, so coming in it is on this side
            g.box(p[0] + d[0] * (back + 13) + n[0] * o, 0, p[1] + d[1] * (back + 13) + n[1] * o, half - 2, 0.045, 1.2, "marking", ry=heading(*d), collide=False, name="Marking")
    # wear and tear
    fx = random.Random(77)
    for a, b, half in R.edges:
        ln = dist(R.at(a), R.at(b))
        if fx.random() < 0.55:
            x, z, ry = R.beside(a, b, fx.uniform(0.15, 0.85), fx.choice((-1, 1)), half * fx.uniform(0.2, 0.6))
            g.box(x, 0, z, min(ln * 0.5, fx.uniform(9, 26)), 0.02, fx.uniform(5, 9), fx.choice(("tarmacpatch", "tarmacworn")), "Asphalt", ry=ry + 90, collide=False, name="Detail")
        if half in (MAIN, STREET) and fx.random() < 0.5:
            x, z, ry = R.beside(a, b, fx.uniform(0.2, 0.8), fx.choice((-1, 1)), half * 0.5)
            g.cyl(x, 0, z, 3, 0.03, "grate", "DiamondPlate", collide=False, name="Detail")
    # lamps
    for r in R.roads:
        gap = {"motorway": 170, "yard": 130, "lane": 190, "drive": 110, "main": 120}.get(r["style"])
        if not gap:
            continue
        run, side = gap * 0.4, 1
        for a, b in zip(r["ids"], r["ids"][1:]):
            ln = dist(R.at(a), R.at(b))
            while run < ln:
                x, z, ry = R.beside(a, b, run / ln, side, r["half"] + 4)
                if R.clear(x, z, 1.5) and max(abs(x), abs(z)) > 0:
                    R.place("StreetLamp", x, z, ry, -0.35)
                run += gap; side = -side
            run -= ln


def draw_bridges(R):
    """Decks, parapets and piers wherever a road runs over the river."""
    g = R.g
    for a, b, half in R.edges:
        p, q = R.at(a), R.at(b)
        ln = dist(p, q)
        n = max(2, int(ln / 4))
        over = [k / n for k in range(n + 1) if abs(p[0] + (q[0] - p[0]) * k / n - river_x(p[1] + (q[1] - p[1]) * k / n)) < RIVER + 16]
        if not over:
            continue
        t0, t1 = over[0], over[-1]
        u, v = move(p, q, t0 * ln) if t0 else p, move(p, q, t1 * ln)
        L, d = dist(u, v), unit(p, q)
        if L < 1:
            continue
        R.bridges.append((u[0], u[1], v[0], v[1], half))
        R.strip(u, v, half * 2 + 9, -0.4, 1.9, "slabgrey", "Concrete", "Shoulder")
        ry = heading(*d)
        for s in (-1, 1):
            c = ((u[0] + v[0]) / 2 - d[1] * s * (half + 3.4), (u[1] + v[1]) / 2 + d[0] * s * (half + 3.4))
            g.box(c[0], -0.5, c[1], 1.6, 3.0, L + 0.5, "bone", "Limestone", ry=ry, name="Parapet"); g.box(c[0], 2.5, c[1], 2.3, 0.5, L + 0.7, "slabgrey", "Limestone", ry=ry, name="Parapet", collide=False)
            for k in range(max(1, round(L / 26)) + 1):
                e = move(u, v, L * k / max(1, round(L / 26))) if k else u
                g.box(e[0] - d[1] * s * (half + 3.4), -0.5, e[1] + d[0] * s * (half + 3.4), 2.8, 4.3, 2.8, "bone", "Limestone", ry=ry, name="Parapet", collide=False)
            for k in range(1, max(2, round(L / 42))):
                e = move(u, v, L * k / max(2, round(L / 42)))
                g.box(e[0] - d[1] * s * (half - 3), -14, e[1] + d[0] * s * (half - 3), 7, 12, 5, "slabgrey", "Limestone", ry=ry, name="Pier")
