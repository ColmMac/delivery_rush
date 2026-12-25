"""The race track north of town: its shape, what is built along it, and the models that stand beside it.

The lap is a chain of straights and round corners (LAYOUT). Everything else follows from it: tarmac, kerbs, gravel, walls,
and the line the racers follow (CityData.Track). It runs anticlockwise: along the pits towards +X, then left.

It is a loop of its own, joined to the town by nothing but the gap in the outer wall where Speedway Road ends. No road of
the GPS graph enters it, so no delivery can lead here.
"""
import math, random
from dsl import Asset
from homes import D, DS, W, side_ry
from library import asset
from region import dist, heading, unit

HALF = 23                                           # half width of the tarmac
LINE_Z = -1560                                      # the pit straight runs along this line
START = (52, LINE_Z)                                # the start and finish line
GAP = 31                                            # half width of the way in, centred on Speedway Road (x = 0)
ROAD_END = LINE_Z + 66                              # where that road stops, just outside the wall
WALL = 30                                           # from the middle of the track to a wall, where there is no run-off
PITS = (-150, 90)                                   # the pit building; the lane leaves the track before it and joins again after it
PIT_WALL = (-118, 152)

# corners: x, how far north of the pit straight, radius, and how much run-off the outside of the bend needs
LAYOUT = [(520, 0, 100, 40),                        # 1  long left at the end of the straight
          (410, 246, 170, 0),                       # 2  kink
          (446, 506, 88, 32),                       # 3  left on to the back
          (172, 598, 96, 28),                       # 4  left
          (-54, 428, 68, 24),                       # 5  right: the way into the esses
          (-268, 502, 68, 26),                      # 6  left
          (-392, 314, 64, 26),                      # 7  right
          (-584, 370, 74, 28),                      # 8  left
          (-736, 236, 88, 26),                      # 9  left
          (-702, 90, 126, 0),                       # 10 kink
          (-644, 0, 86, 30)]                        # 11 left, back on to the straight


def ease(v):
    v = min(1, max(0, v))
    return v * v * (3 - 2 * v)


# ================================================================== the lap
class Lap:
    """The middle line of the track, measured in studs from the start line."""

    def __init__(self):
        pts = [(x, LINE_Z - n) for x, n, _, _ in LAYOUT]
        bends = []
        for i, (_, _, r, out) in enumerate(LAYOUT):
            p, u, v = pts[i], unit(pts[i - 1], pts[i]), unit(pts[i], pts[(i + 1) % len(pts)])
            turn = math.atan2(u[0] * v[1] - u[1] * v[0], u[0] * v[0] + u[1] * v[1])       # + is to the right (z points south)
            t = r * math.tan(abs(turn) / 2)
            bends.append(((p[0] - u[0] * t, p[1] - u[1] * t), (p[0] + v[0] * t, p[1] + v[1] * t), u, turn, r, out))
        self.pieces, self.corners = [], []
        s, at = 0.0, START
        for enter, leave, u, turn, r, out in bends + [(START, None, (1, 0), 0, 0, 0)]:
            ln = dist(at, enter)
            assert unit(at, enter)[0] * u[0] + unit(at, enter)[1] * u[1] > 0.999, ("two corners overlap near", enter)
            self.pieces.append((s, ln, None, at, u))
            s += ln
            if not leave:
                break
            k = 1 if turn > 0 else -1
            c = (enter[0] - u[1] * k * r, enter[1] + u[0] * k * r)
            self.pieces.append((s, r * abs(turn), k / r, c, (enter[0] - c[0], enter[1] - c[1])))
            self.corners.append(dict(start=s, length=r * abs(turn), side=k, r=r, out=out))
            s += r * abs(turn)
            at = leave
        self.length = s
        self.count = round(s / 3)
        self.edges = {side: self._edge(side) for side in (-1, 1)}

    def at(self, s):
        """x, z and direction of travel at a distance along the lap, and how hard it bends there (+ to the right)."""
        s %= self.length
        start, _, bend, c, v = next(p for p in self.pieces if s <= p[0] + p[1] + 1e-6)
        d = s - start
        if not bend:
            return c[0] + v[0] * d, c[1] + v[1] * d, v[0], v[1], 0.0
        a, k = d * bend, 1 if bend > 0 else -1
        x, z = v[0] * math.cos(a) - v[1] * math.sin(a), v[0] * math.sin(a) + v[1] * math.cos(a)
        return c[0] + x, c[1] + z, -z * abs(bend) * k, x * abs(bend) * k, bend

    def beside(self, s, off):
        """The point `off` studs to the right of the middle line."""
        x, z, dx, dz, _ = self.at(s)
        return x - dz * off, z + dx * off

    def near(self, d):
        """A difference between two distances, by the shorter way round."""
        return (d + self.length / 2) % self.length - self.length / 2

    def straight(self, x):
        """Distance along the lap of a place on the pit straight."""
        return (x - START[0]) % self.length

    def _edge(self, side):
        far = []
        for i in range(self.count):
            s = i * self.length / self.count
            wide = WALL
            for c in self.corners:                        # cars run wide on the way out of a corner
                if c["side"] != side:
                    d = self.near(s - c["start"])
                    wide = max(wide, WALL + c["out"] * ease((d + 30) / (30 + 0.35 * c["length"])) * ease((c["length"] + 96 - d) / 90))
            x = START[0] + self.near(s)
            if side < 0 and -600 < x < 360:               # room for the pit lane
                wide = max(wide, WALL + 34 * ease((x + 300) / 80) * ease((290 - x) / 80))
            far.append(wide)
        for _ in range(2):                                # no sudden jogs in the walls
            far = [sum(far[(i + k) % len(far)] for k in range(-8, 9)) / 17 for i in range(len(far))]
        return far

    def edge(self, s, side):
        """How far the wall on one side stands from the middle line."""
        far = self.edges[side]
        u = s % self.length / self.length * len(far)
        i, t = int(u) % len(far), u % 1
        return far[i] * (1 - t) + far[(i + 1) % len(far)] * t

    def stops(self, fine=13.0, sharp=8.0):
        """Distances that follow the bends closely and skip along the straights."""
        out = []
        for start, ln, bend, _, _ in self.pieces:
            n = max(1, math.ceil(ln / min(fine, math.radians(sharp) / abs(bend)))) if bend else 1
            out += [start + ln * k / n for k in range(n)]
        return out

    def racing(self, room=HALF - 8):
        """The fast way round, as distances to the right of the middle line at even steps: the straightest line that fits."""
        off = [0.0]
        for n, sweeps in ((66, 1600), (132, 900), (264, 500)):
            base = [self.at(self.length * i / n) for i in range(n)]
            off = [off[i * len(off) // n] for i in range(n)]
            x = [b[0] - b[3] * o for b, o in zip(base, off)]
            z = [b[1] + b[2] * o for b, o in zip(base, off)]
            for _ in range(sweeps):
                for i in range(n):
                    a, b, c, d = i - 2, i - 1, (i + 1) % n, (i + 2) % n
                    bx, bz, dx, dz, _ = base[i]
                    o = (bz - (4 * (z[b] + z[c]) - z[a] - z[d]) / 6) * -dx + (bx - (4 * (x[b] + x[c]) - x[a] - x[d]) / 6) * dz
                    off[i] = o = min(room, max(-room, o))
                    x[i], z[i] = bx - dz * o, bz + dx * o
        return off


LAP = Lap()
POINTS = [LAP.at(s)[:2] for s in LAP.stops()]       # the middle of the track, for the map and the gates
RACING = LAP.racing()


def racing_line():
    """The lap at even steps from the start line: the middle of the track, which way it goes there, and how far to the
    right of it the fast way round is. Shared/RaceTrack fills in what lies between."""
    return [(*LAP.at(LAP.length * i / len(RACING))[:4], o) for i, o in enumerate(RACING)]


def land():
    """What the terrain has to leave flat, and trees have to stay off: stretches of the lap with their half width."""
    s = [LAP.length * i / 180 for i in range(181)]
    return [(*LAP.at(a)[:2], *LAP.at(b)[:2], max(LAP.edge(q, k) for q in (a, b) for k in (-1, 1)) + 5) for a, b in zip(s, s[1:])]


# ================================================================== printed boards
FONT = "Montserrat"                                 # the slanted capitals of the menus
INK, PAPER, LIME, RED = "16181D", "F1EFE8", "C8F03C", "B3232A"


def _checks(x, y, k, ink):
    return [(x + (i - 1) * k * 0.3, y + (j - 1) * k * 0.3, k * 0.3, k * 0.3, ink, 0, 0) for i in range(3) for j in range(3) if (i + j) % 2 == 0]


def _drop(x, y, k, ink):
    return [(x, y + k * 0.12, k * 0.62, k * 0.62, ink, 0, 0.5), (x, y - k * 0.13, k * 0.44, k * 0.44, ink, 45, 0)]


def _bolt(x, y, k, ink):
    return [(x + k * 0.07, y - k * 0.2, k * 0.22, k * 0.62, ink, 28, 0), (x - k * 0.07, y + k * 0.2, k * 0.22, k * 0.62, ink, 28, 0)]


def _arrows(x, y, k, ink):
    return [(x + dx * k, y + s * k * 0.17, k * 0.18, k * 0.5, ink, s * -35, 0) for dx in (-0.2, 0.14) for s in (-1, 1)]


# background, border, lettering, picture, its colour, words, studs one of them needs
BRANDS = dict(speedway=(RED, PAPER, PAPER, _checks, PAPER, ("PINEBROOK", "SPEEDWAY"), 15.0),
              fuel=(PAPER, RED, RED, _drop, RED, ("RUSH FUEL",), 14.6),
              bolt=(INK, "4A4F58", PAPER, _bolt, LIME, ("BOLT",), 9.4),
              store=("1F3358", PAPER, PAPER, _arrows, "F28A2E", ("SWIFTSTORE",), 16.4))


def design(brand, w, h, first=0):
    """What is printed on a w x h board: the name as often as it fits, or only the picture on a short one."""
    _, rim, ink, picture, tint, words, need = BRANDS[brand]
    k = h * 0.72                                          # size of the lettering
    need *= k / 2.3
    n = max(1, int(w / need + 0.12))
    shapes = [(w / 2, h * t, w, h * 0.035, rim, 0, 0) for t in (0.045, 0.955)]
    if w < need * 0.8:
        n = max(1, round(w / (k * 2.2)))
        for i in range(n):
            shapes += picture((i + 0.5) * w / n, h / 2, k * 0.92, tint)
    else:
        size = min(1, w / n / need)
        for i in range(n):
            word = words[(i + first) % len(words)]
            mid, wide = (i + 0.5) * w / n, (need - k * 1.25) * size
            shapes += picture(mid - wide / 2 - k * 0.12 * size, h / 2, k * 0.84 * size, tint)
            shapes.append(dict(x=(mid + k * 0.5 * size) / w, y=0.5, w=wide / w, h=k * size / h, text=word, color=ink, font=FONT))
    return [s if isinstance(s, dict) else dict(x=s[0] / w, y=s[1] / h, w=s[2] / h, h=s[3] / h, color=s[4], turn=s[5], round=s[6]) for s in shapes]


def board(a, x, y, z, w, h, brand, ry=0, first=0, thick=0.3):
    """An advert printed on a board that faces -Z before `ry`; y is its bottom."""
    a.box(x, y, z, w, h, thick, BRANDS[brand][0], ry=ry, screen=design(brand, w, h, first), printed=True, **DS)


# ================================================================== models
def stand(name, brand, seat, second):
    """A long roofed stand. The crowd looks towards -Z. Two side by side make one twice as long."""
    a = asset(name, "Speedway", seat=seat, second=second)
    w, rows, deep, rise = 108, 7, 3.6, 2.1
    front, back = -14.8, -14.8 + rows * deep
    a.box(0, 0, front - 1.4, w, 4.6, 1, "concrete", "Concrete"); a.box(0, 0, front - 0.45, w, 3, 0.9, "ash", "Concrete", **D)
    for k in range(rows):
        z, top = front + (k + 0.5) * deep, 3 + k * rise
        a.box(0, 0, z, w, top, deep, "ash", "Concrete")
        for part in range(4):
            for i in range(7):
                gold = abs(part * 7 + i - 9 - k * 1.4) < 3
                a.box(-50.2 + part * 27.07 + i * 3.2, top, z + 0.75, 2.5, 1.65, 1.3, "@second" if gold else "@seat", **DS)
    for s in (-1, 1):                                     # solid concrete ends, rising with the rows
        a.box(s * (w / 2 - 0.5), 0, (front + back) / 2, 1.1, 4.8, rows * deep, "concrete", "Concrete", **D)
        a.wedge(s * (w / 2 - 0.5), 4.8, (front + back) / 2, 1.1, rows * rise, rows * deep, "concrete", "Concrete", **D)
    a.box(0, 0, back + 0.6, w, 5 + rows * rise, 1.2, "ash", "Concrete"); a.box(0, 5 + rows * rise, back + 0.6, w, 0.5, 1.6, "edge", "Metal", **D)
    a.cyl(0, 6, front - 1.4, 0.3, w - 1, "edge", "Metal", axis="x", **DS)
    for k in range(10):
        a.cyl(-w / 2 + 2 + k * (w - 4) / 9, 4.6, front - 1.4, 0.3, 1.5, "edge", "Metal", **DS)
    tilt = math.degrees(math.atan2(4.4, 31))              # roof: steel frames at the back hold it out over the seats
    for k in range(7):
        x = -w / 2 + 1 + k * (w - 2) / 6
        a.box(x, 0, back + 2.2, 1.5, 28, 1.5, "edge", "Metal"); a.box(x, 28.2, (front + back) / 2 - 1, 0.9, 1.5, 32, "edge", "Metal", rx=tilt, **D)
        if k % 2 == 0:
            a.box(x, 28, back + 2.2, 0.9, 11, 0.9, "edge", "Metal", **DS); a.tube((x, 38.6, back + 2.2), (x, 32.6, front - 2.6), 0.32, "edge", "Metal", **DS)
    a.box(0, 29.9, (front + back) / 2 - 1.4, w, 0.6, 34, "trim", "Metal", rx=tilt, **D); a.box(0, 30.5, (front + back) / 2 - 1.4, w - 0.6, 0.35, 33.4, "snow", "Snow", rx=tilt, **W)
    a.box(0, 30.7, front - 4.2, w, 3.4, 0.5, "edge", "Metal", **D)
    for k in range(4):
        board(a, -w / 2 + (k + 0.5) * w / 4, 30.8, front - 4.55, w / 4 - 0.1, 3.2, brand, first=k)
    board(a, 0, 11.6, back + 1.4, 60, 4.6, "speedway", 180)


def screen(w, h):
    """The big screen: the lap drawn from above, and what there is to know about it."""
    x0, x1 = min(p[0] for p in POINTS), max(p[0] for p in POINTS)
    z0, z1 = min(p[1] for p in POINTS), max(p[1] for p in POINTS)
    k = min(w * 0.6 / (x1 - x0), h * 0.72 / (z1 - z0))
    put = lambda p: (w * 0.34 + (p[0] - (x0 + x1) / 2) * k, h * 0.55 + (p[1] - (z0 + z1) / 2) * k)
    pts = simplify([put(LAP.at(LAP.length * i / 240)) for i in range(241)], 0.12, 99)
    out = []
    for wide, col in ((1.5, "3A4150"), (0.95, "F4F1EA")):
        for p, q in zip(pts, pts[1:]):
            out.append(dict(x=(p[0] + q[0]) / 2 / w, y=(p[1] + q[1]) / 2 / h, w=(dist(p, q) + wide) / h, h=wide / h, color=col, turn=math.degrees(math.atan2(q[1] - p[1], q[0] - p[0])), round=0.5))
    s = put(START)
    out.append(dict(x=s[0] / w, y=s[1] / h, w=0.7 / h, h=3.4 / h, color="F5C518", turn=0, round=0))
    out.append(dict(x=0.5, y=0.985, w=w / h, h=0.03, color="C9973A", turn=0, round=0))
    words = lambda x, y, ww, hh, text, col, name=None: out.append(dict(x=x, y=y, w=ww, h=hh, text=text, color=col, font=FONT, name=name, left=True))
    words(0.27, 0.075, 0.5, 0.075, "PINEBROOK SPEEDWAY", "C9CED4")
    for i, (title, value, name) in enumerate((("LAP LENGTH", "%.2f KM" % (LAP.length / 1000), None), ("CORNERS", str(len(LAYOUT)), None), ("LAP RECORD", "-:--.--", "LapRecord"))):
        words(0.84, 0.2 + i * 0.26, 0.26, 0.07, title, "8E96A3"); words(0.84, 0.31 + i * 0.26, 0.26, 0.13, value, "FFFFFF", name)
    return out


def pit_building():
    """Garages below, a glazed gallery above, and the big screen on the roof. The garages face -Z."""
    a = asset("PitBuilding", "Speedway")
    w, deep = PITS[1] - PITS[0], 34
    f, gold = -deep / 2, "mustard"
    a.box(0, 0, 3, w, 13, deep - 6, "concrete", "Concrete"); a.box(0, 0, f + 3, w, 0.25, 8, "slabgrey", "Concrete", **D)
    for k in range(13):                                   # pillars between the garages, each with a number
        x = -w / 2 + k * w / 12
        a.box(x + (1.2 if k == 0 else -1.2 if k == 12 else 0), 0, f + 1.2, 2.4, 13, 2.4, "ink", "Metal")
        if k < 12:
            a.box(x + 2.6, 8.4, f + 0.05, 2.6, 3.2, 0.2, "trim", **DS); a.text(x + 2.6, 8.6, f - 0.1, 2.3, 2.8, str(k + 1), "ink", "trim", key="static")
            mid = x + w / 24
            if k in (2, 5, 8, 11):                        # open, with the lights on inside
                a.box(mid, 0.2, f + 5.9, 16, 10.6, 0.3, "2A2E34", "Concrete", **D); a.box(mid, 9.4, f + 5.7, 16, 1.6, 0.3, "garagepale", "Metal", **DS)
                a.box(mid, 8.6, f + 5.6, 11, 0.4, 0.2, "FFF1D6", "Neon", glow=True, **DS); a.box(mid, 0.2, f + 5.6, 12, 3.2, 0.3, "enamel", "Metal", **DS)
            else:
                a.box(mid, 0.2, f + 5.7, 16, 10.8, 0.4, "garagepale", "Metal", **D)
                for y in (2.4, 4.6, 6.8, 9):
                    a.box(mid, y, f + 5.45, 16, 0.18, 0.2, "midgrey", "Metal", **DS)
    a.box(0, 12.4, f + 0.6, w + 1, 4.8, 2.6, "ink", "Metal", **D)
    for y in (12.7, 16.6):
        a.box(0, y, f - 0.8, w + 1, 0.35, 0.24, gold, **DS)
    for k, brand in enumerate(("speedway", "store", "fuel", "bolt", "speedway", "store")):
        board(a, -w / 2 + (k + 0.5) * w / 6, 13.3, f - 0.75, 26, 3, brand, first=k)
    a.box(0, 17, 4, w - 6, 11, deep - 10, "ash", "Concrete"); a.box(0, 17.2, f + 2.4, w + 1, 0.5, 6, "slabgrey", "Concrete", **D)
    n = 24
    for k in range(n):                                    # the gallery
        a.box(-(w - 8) / 2 + (k + 0.5) * (w - 8) / n, 18.2, f + 8.8, (w - 8) / n - 0.7, 9, 0.4, "glassdark", "Glass", glass=True, **DS)
        if k % 2 == 0:
            a.box(-(w - 8) / 2 + k * (w - 8) / n, 17.6, f + 8.4, 0.7, 10.2, 1, "ink", "Metal", **DS)
    a.box((w - 8) / 2, 17.6, f + 8.4, 0.7, 10.2, 1, "ink", "Metal", **DS)
    for s in (-1, 1):                                     # the ends are seen from far down the straight
        e = Asset("e")
        board(e, 0, 3.4, -0.2, 25, 7, "speedway", first=(s + 1) // 2); e.box(0, 18.2, -0.2, 21, 9, 0.4, "glassdark", "Glass", glass=True, **DS)
        for k in range(5):
            e.box(-10.5 + k * 5.25, 17.6, -0.4, 0.7, 10.2, 0.6, "ink", "Metal", **DS)
        for p in e.prims:                                 # the gallery stands three studs further in than the garages
            if p["pos"][1] > 16:
                p["pos"][2] += 3
        a.add(e, s * w / 2, 0, 3.5, side_ry(s))
    a.box(0, 18, f - 0.4, w, 2.7, 0.2, "pane", "Glass", glass=True, name="Rail", **DS); a.box(0, 20.7, f - 0.4, w, 0.3, 0.4, "edge", "Metal", **DS)
    a.box(0, 27.8, 0, w + 6, 1.5, deep + 10, "trim", "Metal", **D); a.box(0, 29.3, 0, w + 4, 0.35, deep + 8, "snow", "Snow", **W)
    a.box(0, 27.4, f - 5.1, w + 6, 2.4, 0.5, "ink", "Metal", **D); a.box(0, 27.7, f - 5.4, w + 6, 0.45, 0.2, gold, **DS)
    for k in range(8):
        a.box(-w / 2 + (k + 0.5) * w / 8, 27.62, f - 1.6, 7, 0.16, 0.9, "FFF1D6", "Neon", glow=True, **DS)
    # the big screen
    x, y, sw, sh = -48, 35.5, 92, 42
    a.box(x, y - 1.2, -7.4, sw + 2.4, sh + 2.4, 2.4, "ink", "Metal", **D)
    a._add("box", (sw, sh, 0.3), (x, y + sh / 2, -8.8), None, "11141B", "SmoothPlastic", screen=screen(sw, sh), **DS)
    for s in (-1, -0.33, 0.33, 1):
        a.tube((x + s * 40, 29.3, 6), (x + s * 40, y + sh * 0.8, -6), 0.8, "edge", "Metal", **DS); a.box(x + s * 40, 29, -5.6, 1.3, sh, 1.3, "edge", "Metal", **DS)
    # race control, and a board turned towards the cars coming down the straight
    a.box(84, 29.3, 3, 30, 1, 22, "ink", "Metal", **D); a.box(84, 30.3, 3, 27, 9, 19, "glassdark", "Glass", glass=True, **DS); a.box(84, 39.3, 3, 32, 1.4, 24, "ink", "Metal", **D)
    a.box(84, 40.7, 3, 30.6, 0.35, 22.6, "snow", "Snow", **W); a.cyl(92, 40.7, 6, 0.4, 17, "edge", "Metal", **DS); a.ball(92, 58, 6, 1.1, "neonred", "Neon", glow=True, **DS)
    for s in (-1, 1):
        a.box(84 + s * 13.4, 30.3, -6.4, 0.8, 9, 0.8, "ink", "Metal", **DS)
    b = Asset("b")
    b.box(0, 0, 0.6, 31, 17, 0.9, "ink", "Metal", **D); board(b, 0, 9.2, 0, 29.4, 6.8, "speedway"); board(b, 0, 1, 0, 29.4, 6.8, "bolt")
    for s in (-1, 1):
        b.tube((s * 11, 0, 9), (s * 11, 13, 1), 0.7, "edge", "Metal", **DS)
    a.add(b, 36, 29.4, -2, -28)


def models():
    stand("Grandstand", "speedway", "navyblue", "mustard")
    stand("CornerStand", "fuel", "enamel", "enamel")
    pit_building()

    a = asset("StartGantry", "Speedway")                  # spans the straight and its walls; drivers look along +Z
    for s in (-1, 1):
        a.box(s * 35.6, 0, 0, 4.6, 1, 4.6, "slabgrey", "Concrete")
        for x in (-1.3, 1.3):
            for z in (-1.3, 1.3):
                a.box(s * 35.6 + x, 1, z, 0.6, 26, 0.6, "edge", "Metal", collide=x * s < 0)
        for k in range(6):
            a.tube((s * 35.6 - 1.3, 1.6 + k * 4, -1.3), (s * 35.6 + 1.3, 5.6 + k * 4, -1.3), 0.3, "edge", "Metal", **DS); a.tube((s * 35.6 + 1.3, 1.6 + k * 4, 1.3), (s * 35.6 - 1.3, 5.6 + k * 4, 1.3), 0.3, "edge", "Metal", **DS)
    for y in (20, 26.4):
        for z in (-1.3, 1.3):
            a.box(0, y, z, 74, 0.6, 0.6, "edge", "Metal", **D)
    for k in range(12):
        x = -33 + k * 6
        a.tube((x - 3, 20.3 if k % 2 else 26.7, 0), (x + 3, 26.7 if k % 2 else 20.3, 0), 0.34, "edge", "Metal", **DS)
    a.box(0, 20.2, 0, 60, 6.6, 1.6, "ink", "Metal", **D)
    for ry in (0, 180):
        s = Asset("s")
        s.text(0, 21, -1.0, 27, 5, "START  FINISH", "trim", "enamel", key="static", font=FONT)
        for t in (-1, 1):
            board(s, t * 22.4, 21, -1.0, 13.4, 5, "speedway", first=(t + 1) // 2)
        a.add(s, 0, 0, 0, ry)
    a.box(0, 16.4, 0, 19, 3.6, 1.8, "ink", "Metal", **D)
    for k in range(5):                                    # lit by World/StartLights
        a.cyl(-7 + k * 3.5, 18.2, -1, 2.5, 0.3, "3A1513", axis="z", name="StartLight%d" % (5 - k), **DS)   # the first is on the drivers' left

    a = asset("SpeedwayArch", "Speedway")                 # over the way in from town
    for s in (-1, 1):
        a.box(s * 35.6, 0, 0, 5, 1.2, 5, "slabgrey", "Concrete"); a.box(s * 35.6, 1.2, 0, 2.6, 25, 2.6, "ink", "Metal"); a.box(s * 35.6, 1.2, -1.4, 1, 25, 0.3, "enamel", **DS)
    a.box(0, 18.4, 0, 73, 7.6, 1.8, "ink", "Metal", **D); a.box(0, 26, 0, 74.4, 0.6, 3, "enamel", "Metal", **D)
    for ry, first in ((0, 0), (180, 0)):
        s = Asset("s")
        s.text(0, 19.2, -1.1, 46, 6, "PINEBROOK SPEEDWAY", "trim", "ink", key="static", font=FONT)
        for t in (-1, 1):
            for i in range(4):
                for j in range(3):
                    if (i + j) % 2 == 0:
                        s.box(t * (26 + i * 2), 19.2 + j * 2, -1, 2, 2, 0.2, "trim", **DS)
        a.add(s, 0, 0, 0, ry)

    a = asset("Floodlight", "Speedway")                   # lights the track in front of it (-Z)
    a.cyl(0, 0, 0, 3.4, 1.6, "slabgrey", "Concrete"); a.cyl(0, 1.6, 0, 1.5, 22, "edge", "Metal"); a.cyl(0, 23.6, 0, 1, 22, "edge", "Metal", **D)
    h = Asset("h")
    h.box(0, 0, 0, 10, 6.6, 0.7, "edge", "Metal", **DS)
    for i in range(3):
        for j in range(2):
            h.box(-3.1 + i * 3.1, 0.6 + j * 2.9, -0.5, 2.6, 2.4, 0.3, "FFF6E2", "Neon", glow=True, **DS)
    for p in h.prims:                                     # tipped forward, to look down at the track
        y, z, c, s = p["pos"][1], p["pos"][2], math.cos(math.radians(-28)), math.sin(math.radians(-28))
        a._add("box", p["size"], (p["pos"][0], 45 + y * c - z * s, -0.6 + y * s + z * c), [[1, 0, 0], [0, c, -s], [0, s, c]], p["color"], p["mat"], **{k: v for k, v in p.items() if k in ("collide", "shadow", "glow")})

    a = asset("TyreWall")                                 # stacks of old tyres: light, so they scatter
    for k in range(4):
        for h in range(4):
            a.cyl(-3.9 + k * 2.6, h * 0.86, 0, 2.62 if h % 2 else 2.5, 0.84, "rubber" if h % 2 else "2E3138", **D)
        a.cyl(-3.9 + k * 2.6, 3.36, 0, 1.3, 0.12, "101114", **DS)
    a = asset("BrakeBoard")                               # studs left to the next corner
    a.cyl(0, 0, 0.2, 0.4, 3.2, "edge", "Metal", **D); a.box(0, 3, 0, 4.4, 4.4, 0.3, "ink", **D); a.text(0, 3.2, -0.2, 4, 4, "100", "ink", "trim")
    a = asset("TrackGate")                                # closes the way in while there is a race on (RaceService)
    n = 8
    w = GAP * 2 / n
    for k in range(n):
        x, col = -GAP + (k + 0.5) * w, "B3232A" if k % 2 else "F1EFE8"
        a.box(x, -0.8, 0, w - 0.12, 1.7, 2.8, col); a.box(x, 0.9, 0, w - 0.12, 2.3, 1.5, col); a.box(x, 3.2, 0, w - 0.5, 0.22, 1.1, "ink", **DS)
        for s in (-1, 1):
            a.box(x + s * (w / 2 - 0.9), 1.6, 0, 0.7, 0.6, 1.62, "ink", **DS)
    for s in (-1, 1):                                    # a board on two of them, to be read from the road
        a.box(s * w * 2, 3.3, 0, 0.35, 1.5, 0.35, "edge", "Metal", **DS); a.box(s * w * 2, 4.6, 0, 9.4, 3, 0.4, "ink", **D)
        a.text(s * w * 2, 4.75, 0.24, 9, 2.6, "RACE ON", "ink", "trim", ry=180)
    a = asset("MarshalPost", "Speedway")
    a.box(0, 0, 0, 7, 4.2, 5, "E8662E", "Metal"); a.box(0, 2, -2.6, 5.6, 1.8, 0.2, "ink", **DS); a.box(0, 4.2, -0.4, 8.4, 0.6, 7, "trim", "Metal", **D)
    a.cyl(3, 4.8, 1.6, 0.25, 7, "silver", "Metal", **DS); a.box(1.4, 9.4, 1.6, 3, 2, 0.12, "F5C518", "Fabric", **DS)
    a = asset("CameraTower", "Speedway")                  # scaffold for the television cameras
    for x in (-3, 3):
        for z in (-3, 3):
            a.box(x, 0, z, 0.5, 22, 0.5, "edge", "Metal", collide=False)
    for k in range(3):
        for s in (-1, 1):
            a.tube((-3 * s, 0.6 + k * 6, -3), (3 * s, 6.6 + k * 6, -3), 0.28, "edge", "Metal", **DS); a.tube((-3 * s, 0.6 + k * 6, 3), (3 * s, 6.6 + k * 6, 3), 0.28, "edge", "Metal", **DS)
            a.tube((-3, 0.6 + k * 6, -3 * s), (-3, 6.6 + k * 6, 3 * s), 0.28, "edge", "Metal", **DS); a.tube((3, 0.6 + k * 6, -3 * s), (3, 6.6 + k * 6, 3 * s), 0.28, "edge", "Metal", **DS)
    a.box(0, 18.4, 0, 7.4, 0.5, 7.4, "timberpale", "WoodPlanks", **D); a.box(0, 22, 0, 7.6, 0.4, 7.6, "edge", "Metal", **D)
    a.box(0, 20.6, -2.6, 1.4, 1.3, 2.6, "ink", **DS); a.cyl(0, 21.2, -4.2, 1, 0.9, "ink", axis="z", **DS); a.cyl(0, 18.9, -2.4, 0.4, 1.8, "midgrey", "Metal", **DS)


# ================================================================== what stands along the lap
def simplify(pts, tol, most):
    """Leaves out points of a line that stay within `tol` of the straight between their neighbours."""
    out, i = [pts[0]], 0
    while i < len(pts) - 1:
        j = i + 1
        while j + 1 < len(pts) and dist(pts[i], pts[j + 1]) < most:
            p, q = pts[i], pts[j + 1]
            ln = max(1e-6, dist(p, q))
            if any(abs((q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0])) / ln > tol for r in pts[i + 1:j + 1]):
                break
            j += 1
        out.append(pts[j]); i = j
    return out


def side_line(side, a, b, step=3.0):
    """The foot of the wall on one side between two distances."""
    n = max(1, round((b - a) / step))
    return [LAP.beside(a + (b - a) * k / n, side * LAP.edge(a + (b - a) * k / n, side)) for k in range(n + 1)]


def wall(a, pts, side, brands, run=132.0, most=46):
    """Concrete wall with adverts on the side of the track. `pts` is its inner face, walked in the direction of travel."""
    pts = simplify(pts, 0.2, most)
    total, count = 0.0, {}
    for k, (p, q) in enumerate(zip(pts, pts[1:])):
        d, ln = unit(p, q), dist(p, q)
        o = (-d[1] * side, d[0] * side)                   # away from the track
        mid, ry = ((p[0] + q[0]) / 2, (p[1] + q[1]) / 2), heading(*o)
        top = 4.7 + 0.02 * (k % 2)
        a.box(mid[0] + o[0] * 1.3, -0.8, mid[1] + o[1] * 1.3, ln + 0.36, top + 0.8, 2.6, "concrete", "Concrete", ry=ry)
        a.box(mid[0] + o[0] * 0.05, 3.82, mid[1] + o[1] * 0.05, ln + 0.1, 0.4, 0.7, "edge", "Metal", ry=ry, **DS)
        brand = brands[int((total + ln / 2) / run) % len(brands)]
        count[brand] = count.get(brand, 0) + 1
        board(a, mid[0] - o[0] * 0.08, 0.5, mid[1] - o[1] * 0.08, ln - 0.04, 3.3, brand, ry, count[brand])
        total += ln
    return total


def strip(g, s0, s1, a, b, top, col, mat, name, **kw):
    """A piece of ground between two distances along the lap, from `a` to `b` studs right of the middle."""
    far = max((a, b), key=abs)
    p, q = LAP.beside(s0, far), LAP.beside(s1, far)
    d = LAP.at((s0 + s1) / 2)
    bend = [LAP.at(s)[4] for s in (s0 + 0.01, s1 - 0.01)]
    # measured where the piece is longest, so that neighbours meet on the outside of the bend. Ground overlaps a little
    # everywhere, or pinholes show along the joins. All of it is level: the smallest step shows as a line of dark dots
    ln = max(dist(LAP.beside(s0, v), LAP.beside(s1, v)) for v in (a, b)) + (0.3 if any(bend) or name in ("Road", "Runoff") else 0.02)
    m = LAP.at(s0)[:2], LAP.at(s1)[:2]
    c = ((m[0][0] + m[1][0]) / 2, (m[0][1] + m[1][1]) / 2)
    u = unit(*m)
    o = (a + b) / 2
    g.box(c[0] - u[1] * o, top - 0.5, c[1] + u[0] * o, abs(b - a), 0.5, ln, col, mat, ry=heading(*u), name=name, **kw)


def draw(R):
    """Everything on and along the track. Uses its own dice, so that the town stays as it is when the track changes."""
    g, fx, L = R.g, random.Random(88), LAP
    stops = L.stops() + [L.length]
    # tarmac, and its white edges
    for s0, s1 in zip(stops, stops[1:]):
        strip(g, s0, s1, -HALF, HALF, -0.02, "racetar", "Asphalt", "Road")
        for side in (-1, 1):
            strip(g, s0, s1, side * (HALF - 2.2), side * (HALF - 0.6), 0.02, "marking", "SmoothPlastic", "Marking", collide=False)
    # gravel out to the walls. The pit lane has a floor of its own
    lane = lambda s: PITS[0] - 150 < START[0] + L.near(s) < PITS[1] + 200
    m = round(L.length / 13)
    for side in (-1, 1):
        cuts, last = [0.0], None
        for i in range(1, m + 1):                         # long pieces where nothing changes
            s = L.length * i / m
            now = (round(L.edge(s, side), 1), L.at(s)[4], lane(s) and side < 0)
            before = (round(L.edge(s - L.length / m, side), 1), L.at(s - L.length / m)[4], lane(s - L.length / m) and side < 0)
            if now != before or last != now or now[1] or i == m:
                cuts.append(s)
            else:
                cuts[-1] = s
            last = now
        for s0, s1 in zip(cuts, cuts[1:]):
            far = max(L.edge(s0, side), L.edge(s1, side), L.edge((s0 + s1) / 2, side)) + 1.6
            pit = side < 0 and lane((s0 + s1) / 2)
            strip(g, s0, s1, side * (HALF - 1), side * far, -0.11, "slabgrey" if pit else "gravel", "Concrete" if pit else "Pebble", "Road" if pit else "Runoff")
    # kerbs: inside each corner, and outside on the way out of it
    for side in (-1, 1):
        spans = []
        for c in L.corners:
            if c["side"] == side:
                spans.append([c["start"] - 14, c["start"] + c["length"] + 14])
            elif c["out"]:
                spans.append([c["start"] + 0.42 * c["length"], c["start"] + c["length"] + 60])
        spans.sort()
        joined = spans[:1]
        for a, b in spans[1:]:
            if a < joined[-1][1] + 12:
                joined[-1][1] = max(joined[-1][1], b)
            else:
                joined.append([a, b])
        for a, b in joined:
            s, k = a, 0
            while s < b:
                bend = L.at(s + 1)[4]
                ds = 6.6 / (1 - bend * side * (HALF + 2.4))        # the same length of kerb, however sharp the bend
                strip(g, s, s + ds, side * HALF, side * (HALF + 5), 0.035 - 0.002 * (k % 2), "enamel" if k % 2 else "trim", "SmoothPlastic", "Kerb")
                s += ds; k += 1
    # start line and grid
    sx, sz = START
    for i in range(3):
        for j in range(18):
            g.box(sx - 3 + i * 3, 0.0, sz - 20.4 + j * 2.4, 3, 0.05, 2.4, "white" if (i + j) % 2 else "black", collide=False, name="Marking")
    for k in range(12):                                   # the same places as RaceTrack.slot
        x, z = sx - 9 - k * 12, sz + (9 if k % 2 else -9)
        g.box(x + 3.6, 0.0, z, 0.7, 0.05, 9, "marking", collide=False, name="Marking")
        for s in (-1, 1):
            g.box(x + 1.6, 0.0, z + s * 4.2, 4, 0.05, 0.6, "marking", collide=False, name="Marking")
    # walls: the outer one opens at the start line, and turns away along the road from town
    a = asset("SpeedwayWalls", "Speedway")
    bend = [(GAP + 12 - 12 * math.cos(math.radians(t)), WALL + 12 - 12 * math.sin(math.radians(t))) for t in range(0, 91, 15)]
    east = [(x, LINE_Z + z) for x, z in [(GAP, WALL + 34)] + bend]
    west = [(-x, z) for x, z in east[::-1]]
    wall(a, east + side_line(1, L.near(L.straight(GAP + 12)), L.straight(-GAP - 12))[1:-1] + west, 1, ("fuel", "speedway", "bolt", "fuel", "store", "speedway", "bolt"))
    wall(a, side_line(-1, L.straight(PITS[1]), L.straight(PITS[0])), -1, ("bolt", "speedway", "store", "bolt", "fuel", "speedway"))
    # the pit wall, with a fence on top
    pw = [(PIT_WALL[0], LINE_Z - WALL - 0.3), (PIT_WALL[1], LINE_Z - WALL - 0.3)]
    ln = pw[1][0] - pw[0][0]
    n = 6
    for k in range(n):
        x = pw[0][0] + (k + 0.5) * ln / n
        a.box(x, -0.8, pw[0][1] - 1, ln / n, 4.6, 2, "concrete", "Concrete")
        board(a, x, 0.4, pw[0][1] + 0.1, ln / n - 0.1, 3.1, ("fuel", "speedway", "store")[k % 3], 180, k)
        a.box(x, 5, pw[0][1] - 1, ln / n, 5.4, 0.12, "2B3036", "Metal", transp=0.72, **DS)
    for y in (5, 10.4):
        a.box((pw[0][0] + pw[1][0]) / 2, y, pw[0][1] - 1, ln, 0.3, 0.3, "edge", "Metal", **DS)
    for k in range(23):
        a.box(pw[0][0] + 0.3 + k * (ln - 0.6) / 22, 3.8, pw[0][1] - 1, 0.45, 6.9, 0.45, "edge", "Metal", **DS)
    R.lib[a.name] = a
    R.place("SpeedwayWalls", 0, 0, 0, 0)
    # the way in: the same tarmac as the track, under the arch
    g.box(0, -0.54, LINE_Z + (HALF + WALL + 36) / 2 - 1, GAP * 2 + 2, 0.5, WALL + 36 - HALF + 4, "racetar", "Asphalt", name="Road")
    for s in (-1, 1):
        g.box(s * (GAP + 6), -0.62, LINE_Z + 33, 14, 0.5, 20, "racetar", "Asphalt", name="Road")
    R.place("SpeedwayArch", 0, LINE_Z + WALL + 36, 0, 0)
    # pits
    mid = (PITS[0] + PITS[1]) / 2
    front = LINE_Z - WALL - 34
    R.place("PitBuilding", mid, front - 17, 180, -0.1, r=60)
    R.beds.append((mid, front - 17, PITS[1] - PITS[0] + 10, 44, 0))
    for x in range(PITS[0] + 10, PITS[1], 20):
        for s in (-1, 1):
            g.box(x + s * 8, -0.11, front + 7, 0.5, 0.05, 13, "marking", collide=False, name="Marking")
    g.box(mid, -0.11, front + 14.6, PITS[1] - PITS[0], 0.05, 0.6, "roadyellow", collide=False, name="Marking")
    for k, car in ((2, "ParkedCoral"), (5, "ParkedNavy"), (8, "ParkedCream"), (10, "ParkedVan")):
        R.place(car, PITS[1] - 10 - k * 20, front + 7.5, 180 if k % 4 else 0, -0.11)
    # stands: along the straight on both sides of the way in, and looking into the first corner and the esses
    R.place("StartGantry", sx, sz, 90, 0)
    row = LINE_Z + WALL + 2.6 + 19
    for x in (104, 212, -104, -212):
        R.place("Grandstand", x + (10 if x > 0 else -10), row, 0, -0.45, r=58)

    def outside(corner, share, side, off, turn=0):
        """A spot behind the wall of a corner, and the yaw that looks back at the track from there."""
        c = L.corners[corner - 1]
        s = c["start"] + c["length"] * share
        x, z = L.beside(s, side * (L.edge(s, side) + off))
        d = L.at(s)
        return x, z, heading(-d[3] * side, d[2] * side) + turn
    for corner, share, side in ((1, 0.62, 1), (6, 0.5, 1)):
        x, z, ry = outside(corner, share, side, 26)
        R.place("CornerStand", x, z, ry, -0.45, r=58)
    # tyres in front of the walls that get hit most
    for corner, first, last in ((1, 0.25, 0.95), (3, 0.2, 1.0), (5, 0.1, 1.1), (6, 0.1, 1.15), (7, 0.1, 1.15), (8, 0.1, 1.1), (11, 0.2, 0.9)):
        c = L.corners[corner - 1]
        side = -c["side"]
        s, end = c["start"] + first * c["length"], c["start"] + last * c["length"]
        while s < end:
            off = L.edge(s, side) - 1.9
            x, z = L.beside(s, side * off)
            d = L.at(s)
            R.place("TyreWall", x, z, heading(-d[3] * side, d[2] * side), -0.1)
            s += 10.9 / (1 - d[4] * side * off)
    # braking distances before the big corners
    for corner, side in ((1, 1), (3, 1), (6, 1), (8, 1), (11, 1)):
        c = L.corners[corner - 1]
        for k in (150, 100, 50) if corner == 1 else (100,):    # none in front of the camera in the stand (RaceRun)
            s = c["start"] - k
            x, z = L.beside(s, side * (HALF + 5))
            d = L.at(s)
            R.place("BrakeBoard", x, z, heading(d[2], d[3]), -0.1, sign=str(k))
    # masts, marshals and cameras
    for k in range(15):
        s = L.length * (k + 0.35) / 15
        side = 1 if k % 3 else -1
        x = START[0] + L.near(s)
        if side < 0 and lane(s) or side > 0 and -290 < x < 300:
            continue
        x, z = L.beside(s, side * (L.edge(s, side) + 7))
        d = L.at(s)
        R.place("Floodlight", x, z, heading(-d[3] * side, d[2] * side), -0.5, r=4)
    for x in (-50, 50, 160, -160, 268, -268):
        R.place("Floodlight", x, LINE_Z + WALL + 44, 0, -0.5)
    for corner, share, side in ((2, 0.5, -1), (4, 0.3, -1), (7, 0.4, 1), (9, 0.6, 1), (10, 0.5, -1)):
        x, z, ry = outside(corner, share, side, 9)
        R.place("MarshalPost", x, z, ry, -0.5, r=6)
    for corner, share, side in ((1, 0.12, 1), (4, 0.6, 1), (8, 0.6, 1)):
        x, z, ry = outside(corner, share, side, 13)
        R.place("CameraTower", x, z, ry, -0.5, r=6)
    # infield
    R.lakes += [(150, LINE_Z - 300, 66), (206, LINE_Z - 336, 54), (92, LINE_Z - 334, 48)]
    for x, n, r in ((330, 330, 46), (20, 250, 60), (-150, 210, 60), (-330, 170, 60), (-470, 220, 60), (-600, 150, 50), (290, 170, 40), (-60, 320, 40)):
        for _ in range(int(r * r / 260)):
            an, d = fx.uniform(0, math.tau), r * math.sqrt(fx.random())
            x1, z1 = x + math.cos(an) * d, LINE_Z - n + math.sin(an) * d
            if R.clear(x1, z1, 7) and all((x1 - p) ** 2 + (z1 - q) ** 2 > 90 for p, q in R.trees[-60:]):
                R.place(fx.choice(("TreePine", "TreeBirch", "TreeSpruce", "TreeOak", "Bush")), x1, z1, fx.randrange(360))
                R.trees.append((x1, z1))
