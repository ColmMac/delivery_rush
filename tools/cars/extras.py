"""Bolt-on details. Each returns a function(car, spec, shell, cabin)."""
import numpy as np
import cabin
from shape import curve, ellipse, facing, lettering, rounded, vertex_normals

INK, PAPER, SIGN = "Detail#16181d", "Detail#f4f4ef", "Detail#ffc01e"


def ground(surface, x, z):
    return surface.cast((x, 30, z), (0, -1, 0))[0][1]


def wing(z, y, w, chord, post_x, _=0, material="Trim"):
    def add(c, s, shell, cab):
        base = ground(shell, post_x, z - 0.1)
        c.box(material, (0, y, z), (w, 0.16, chord), 0.07, (-7, 0, 0))
        c.box(material, (w / 2, y - 0.05, z), (0.1, 0.6, chord * 1.1), 0.04, mirror=True)
        c.box("Trim", (post_x, (y + base) / 2 - 0.05, z - 0.1), (0.13, y - base + 0.1, chord * 0.5), 0.05, (-8, 0, 0), mirror=True)
    return add


def ducktail(c, material, surface, z, w, chord, h, rot):
    """Lip that follows the crown of the panel under it."""
    n = 9
    xs = np.linspace(-w / 2, w / 2, n)
    V, F = [], []
    for x in xs:
        lift = h * (0.35 + 0.65 * (1 - (abs(x) / (w / 2)) ** 4))
        edge = ground(surface, x, z)
        # each step sits on the panel right below it, so the lip never dips under a curved roof
        V.append((x, ground(surface, x, z - chord) - 0.03, z - chord))
        for t, up in ((0.75, 0.22), (0.5, 0.42), (0.25, 0.65)):
            V.append((x, ground(surface, x, z - chord * t) + 0.02 + lift * up, z - chord * t))
        V += [(x, edge + 0.02 + lift, z + chord * rot), (x, edge + lift * 0.55, z + chord * rot * 1.05), (x, edge - 0.12, z - 0.02)]
    k = 7
    for i in range(n - 1):
        for j in range(k - 1):
            a = i * k + j
            F += [(a, a + 1, a + k + 1), (a, a + k + 1, a + k)]
    V, F = np.array(V), np.array(F)
    fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    if fn[:2, 1].sum() < 0:
        F = F[:, ::-1]
    c.folded(material, V, F)


def tail_lip(z, _, w, material="Paint", h=0.22):
    return lambda c, s, shell, cab: ducktail(c, material, shell, z - 0.45, w, 0.9, h, 0.3)


def roof_lip(z, _, w, material="Paint", h=0.1):
    return lambda c, s, shell, cab: ducktail(c, material, cab, z, w, 0.8, h, 0.9)


def splitter(z, y, w, material="Trim"):
    return lambda c, s, shell, cab: c.box(material, (0, y, z + 0.9), (w, 0.12, 2.0), 0.05)


def diffuser(z, y, w):
    def add(c, s, shell, cab):
        for x in (0.45, 1.3):
            c.box("Trim", (x, y + 0.05, z - 0.4), (0.09, 0.55, 1.3), 0.03, (14, 0, 0), mirror=True)
        c.box("Trim", (0, y + 0.12, z - 0.5), (w, 0.1, 1.3), 0.04, (14, 0, 0))
    return add


def engine_slats(z0, z1, w, n=5):
    def add(c, s, shell, cab):
        for k in range(n):
            z = z0 + (z1 - z0) * k / (n - 1)
            p, _, _ = cab.cast((0, 30, z), (0, -1, 0))
            c.box("Trim", (0, p[1] + 0.04, z), (w * 2 * (1 - 0.06 * k), 0.09, 0.42), 0.04, (12, 0, 0))
    return add


def stripes(xs, width, on_cab=True, material="Accent", z0=None, z1=None):
    """Racing stripes over bonnet, roof and boot."""
    def add(c, s, shell, cab):
        a, b = (z0 if z0 is not None else s["zf"] + 0.9), (z1 if z1 is not None else s["zb"] - 0.7)
        for x in xs:
            o = [(x - width / 2, a), (x + width / 2, a), (x + width / 2, b), (x - width / 2, b)]
            c.patch(material, shell, "top", o, 0.022)
            if cab and on_cab:
                za, zb = cab.path[1][0] + 0.05, cab.path[-2][0] - 0.05  # the roof, not the glass
                c.patch(material, cab, "top", [(x - width / 2, za), (x + width / 2, za), (x + width / 2, zb), (x - width / 2, zb)], 0.012)
    return add


def side_stripe(y0, y1, z0, z1, material="Accent", slant=0.0):
    return lambda c, s, shell, cab: c.patch(material, shell, "side", rounded([(z0, y0), (z1, y0), (z1 + slant, y1), (z0 + slant, y1)], 0.06, 2, True), 0.018, mirror=True)


def cab_stripe(y0, y1, z0, z1, material="Accent"):
    return lambda c, s, shell, cab: c.patch(material, cab, "side", [(z0, y0), (z1, y0), (z1, y1), (z0, y1)], 0.018, mirror=True)


def scoop(z, w, h, length, material="Paint"):
    def add(c, s, shell, cab):
        y = ground(shell, 0, z)
        c.box(material, (0, y + h * 0.3, z), (w, h, length), 0.14, (-4, 0, 0))
        c.box("Trim", (0, y + h * 0.42, z - length / 2), (w * 0.8, h * 0.42, 0.12), 0.05)
    return add


def rails(z0, z1, x, material="Chrome"):
    def add(c, s, shell, cab):
        zs = np.linspace(z0, z1, 7)
        lift = [0.02, 0.2, 0.24, 0.24, 0.24, 0.2, 0.02]
        c.tube(material, [(x, ground(cab, x, z) + l, z) for z, l in zip(zs, lift)], 0.075, 6, mirror=True)
    return add


def rack(z0, z1, w, material="Trim", load=False):
    def add(c, s, shell, cab):
        y = max(ground(cab, 0, z) for z in np.linspace(z0, z1, 5)) + 0.2
        for x in (w / 2,):
            c.tube(material, [(x, y, z0), (x, y, z1)], 0.07, 6, mirror=True)
            c.tube(material, [(x, y + 0.3, z0), (x, y + 0.3, z1)], 0.05, 6, mirror=True)
        for z in np.linspace(z0, z1, 6):
            c.box(material, (0, y, z), (w, 0.07, 0.14), 0.03)
        for z in (z0, z1):
            c.tube(material, [(-w / 2, y + 0.3, z), (w / 2, y + 0.3, z)], 0.05, 6)
            c.box(material, (w / 2, y + 0.05, z), (0.12, 0.6, 0.12), 0.04, mirror=True)
        if load:
            c.box("Accent", (-0.5, y + 0.45, (z0 + z1) / 2 + 0.3), (w * 0.55, 0.75, (z1 - z0) * 0.5), 0.12)
            c.box("Trim", (w * 0.28, y + 0.35, (z0 + z1) / 2 - 0.3), (w * 0.28, 0.55, (z1 - z0) * 0.4), 0.1)
    return add


def light_bar(z, w, n=4, y=None, material="Headlight"):
    def add(c, s, shell, cab):
        h = (y if y is not None else ground(cab, 0, z)) + 0.3
        c.box("Trim", (0, h - 0.12, z), (w, 0.16, 0.24), 0.06)
        for k in range(n):
            x = (k - (n - 1) / 2) * w / n
            c.lathe("Trim", [(0.001, z + 0.2), (0.28, z + 0.16), (0.32, z - 0.14)], (x, h + 0.1, 0), "z", 12)
            c.lathe(material, [(0.27, z - 0.13), (0.15, z - 0.17), (0.001, z - 0.18)], (x, h + 0.1, 0), "z", 12)
    return add


def bull_bar(z, y0, y1, w, material="Trim"):
    def add(c, s, shell, cab):
        c.tube(material, [(-w / 2, y0, z + 0.3), (-w / 2 + 0.2, y1 - 0.2, z), (-w / 2 + 0.5, y1, z), (w / 2 - 0.5, y1, z), (w / 2 - 0.2, y1 - 0.2, z), (w / 2, y0, z + 0.3)], 0.11, 8)
        c.box(material, (0, (y0 + y1) / 2 - 0.25, z + 0.08), (w, 0.14, 0.14), 0.05)
        c.box(material, (0.6, (y0 + y1) / 2 - 0.1, z + 0.08), (0.13, y1 - y0, 0.13), 0.05, mirror=True)
    return add


def bumper(z, y, w, h=0.42, d=0.5, material="Chrome"):
    """Separate classic bumper with wrapped corners."""
    def add(c, s, shell, cab):
        front = z < 0
        k = 1 if front else -1
        c.box(material, (0, y, z), (w * 0.86, h, d), 0.16)
        c.box(material, (w * 0.46, y, z + k * 0.32), (0.9, h * 0.96, d * 0.8), 0.16, (0, -k * 34, 0), mirror=True)
    return add


def spare(z, y, r=1.25):
    def add(c, s, shell, cab):
        c.lathe("Trim", [(0.001, z + 0.55), (r * 0.5, z + 0.55), (r * 0.62, z + 0.45), (r * 0.92, z + 0.5), (r, z + 0.35), (r, z), (r * 0.9, z - 0.1)][::-1], (0, y, 0), "z", 20)
        c.lathe("Chrome", [(0.001, z + 0.62), (0.28, z + 0.58), (0.34, z + 0.5)][::-1], (0, y, 0), "z", 12)
    return add


def bed(z0, z1, w, rim_y, floor_y, bars=True):
    """Dressing for a pickup bed; the hole itself is in the spec's `holes`."""
    def add(c, s, shell, cab):
        for k in range(5):
            c.box("Trim", ((k - 2) * w / 5.2, floor_y + 0.05, (z0 + z1) / 2), (0.3, 0.08, z1 - z0 - 0.1), 0.03)
        if bars:
            y = rim_y
            c.tube("Chrome", [(w / 2 - 0.1, y - 0.1, z0 + 0.35), (w / 2 - 0.25, y + 1.35, z0 + 0.45), (w / 2 - 0.6, y + 1.55, z0 + 0.45), (-w / 2 + 0.6, y + 1.55, z0 + 0.45), (-w / 2 + 0.25, y + 1.35, z0 + 0.45), (-w / 2 + 0.1, y - 0.1, z0 + 0.35)], 0.11, 8)
    return add


def cockpit(z0, z1, w, floor, seat_z, seat_y, screen_z, screen_y, screen_h, hoops=True):
    """Open cabin: seats, wheel, dash and a raked windscreen."""
    def add(c, s, shell, cab):
        x = w * 0.25
        cabin.seat(c, x, floor, seat_z, 12, s["seat_look"], 1.45, 1.75, mirror=True)
        cabin.dash(c, s, w * 0.48, floor + 0.7, seat_y + 0.85, z0 - 0.05, z0 + 0.75, -x)
        cabin.wheel(c, -x, seat_y + 0.75, z0 + 1.35)
        c.box(cabin.GREY, (0, floor + 0.35, seat_z), (0.5, 0.6, 2.4), 0.08)
        cabin.parcel(c, x, floor + 0.35, seat_z - 0.1, 1.0, 0.8, 1.0, 14)
        if hoops:
            c.tube("Chrome", [(x + 0.5, seat_y + 0.9, seat_z + 1.5), (x + 0.42, seat_y + 1.95, seat_z + 1.5), (x, seat_y + 2.12, seat_z + 1.5), (x - 0.42, seat_y + 1.95, seat_z + 1.5), (x - 0.5, seat_y + 0.9, seat_z + 1.5)], 0.08, 6, mirror=True)
        if screen_h:
            n, half = 10, w / 2 + 0.05
            rows = []
            for k in range(n + 1):
                u = -1 + 2 * k / n
                bow = 0.75 * u * u
                rows.append([(u * half, screen_y, screen_z + bow), (u * half * 0.93, screen_y + screen_h, screen_z + bow * 0.85 + screen_h * 0.85)])
            P = np.array(rows)
            F = [t for i in range(n) for t in ((i * 2, i * 2 + 1, i * 2 + 3), (i * 2, i * 2 + 3, i * 2 + 2))]
            V = P.reshape(-1, 3)
            N = vertex_normals(V, np.array(F))
            c.add("Screen", V, N, F)
            c.add("Screen", V + N * 0.02, -N, np.array(F)[:, ::-1])
            top = P[:, 1]
            c.tube("Trim", [P[0, 0]] + list(top) + [P[-1, 0]], 0.07, 6)
    return add


def fins(z0, z1, x, h):
    """Fifties tail fins."""
    def add(c, s, shell, cab):
        zs = np.linspace(z0, z1, 8)
        V, F = [], []
        for i, z in enumerate(zs):
            t = i / 7
            y = ground(shell, x, min(z, s["zb"] - 0.5))
            V += [(x - 0.34, y - 0.12, z), (x + 0.02, y + h * t ** 1.4, z), (x + 0.12, y + h * t ** 1.4, z), (x + 0.36, y - 0.3, z)]
        for i in range(7):
            for j in range(3):
                a = i * 4 + j
                F += [(a, a + 1, a + 5), (a, a + 5, a + 4)]
        b = 28
        F += [(b, b + 1, b + 2), (b, b + 2, b + 3)]
        V, F = np.array(V), np.array(F)
        if np.cross(V[F[2, 1]] - V[F[2, 0]], V[F[2, 2]] - V[F[2, 0]])[1] < 0:
            F = F[:, ::-1]
        c.folded("Paint", V, F, True)
        y = V[29][1]
        for dy in (0.28, 0.72):
            c.lathe("BrakeLight", [(0.001, z1 + 0.3), (0.1, z1 + 0.12), (0.16, z1 - 0.02)][::-1], (x + 0.05, y - dy, 0), "z", 10, mirror=True)
    return add


def side_pipes(z0, z1, y, material="Chrome"):
    def add(c, s, shell, cab):
        p, _, _ = shell.cast((30, y + 0.2, (z0 + z1) / 2), (-1, 0, 0))
        c.tube(material, [(p[0] - 0.3, y, z0 - 0.3), (p[0] + 0.08, y, z0), (p[0] + 0.08, y, z1), (p[0] + 0.2, y, z1 + 0.35)], 0.17, 8, mirror=True)
    return add


def cladding(h=0.55, material="Trim"):
    """Dark lower body, off-roader style."""
    def add(c, s, shell, cab):
        a, b = s["axles"][0] + s["wheel"] / 2 + s["arch"], s["axles"][1] - s["wheel"] / 2 - s["arch"]
        y = float(curve(s["low"], 0.0))
        c.patch(material, shell, "side", [(a - 0.1, y), (b + 0.1, y), (b + 0.1, y + h), (a - 0.1, y + h)], 0.03, mirror=True)
    return add


def skid(z, y, w):
    return lambda c, s, shell, cab: c.box("Chrome", (0, y, z), (w, 0.3, 0.5), 0.12, (20 if z < 0 else -20, 0, 0))


def roof_box(z, w, h, length, material="Trim"):
    return lambda c, s, shell, cab: c.box(material, (0, ground(cab, 0, z) + h / 2 + 0.1, z), (w, h, length), 0.22)


def sign(words, z, w=2.1, look=SIGN, top=0.62, h=0.34):
    """Lit box on the roof, lettered front and back."""
    def add(c, s, shell, cab):
        y = ground(cab, 0, z)
        c.box("Trim", (0, y + 0.07, z), (w * 0.8, 0.16, 0.5), 0.04)
        n = 4
        V = [(sx * (w / 2 - (0.16 if up else 0)), y + 0.14 + up * top, z + sz * (0.34 - 0.1 * up)) for up in (0, 1) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        F = [t for k in range(n) for t in ((k, k + 4, (k + 1) % n + 4), (k, (k + 1) % n + 4, (k + 1) % n))] + [(4, 7, 6), (4, 6, 5), (0, 1, 2), (0, 2, 3)]
        c.folded(look, V, F)
        P, T = lettering(words)
        size = min(h, w * 0.74 / np.ptp(P[:, 0]))
        for k in (-1, 1):
            up = 0.5 + P[:, 1] * size / top
            L = np.stack([k * P[:, 0] * size, y + 0.14 + up * top, z + k * (0.355 - 0.1 * up)], 1)
            c.folded(INK, L, facing(L, T, np.tile((0, 0, k), (len(L), 1))))
    return add


def door_sign(words, z, y, h=0.36, w=None, strip=True, panel=PAPER, ink=INK):
    """Lettering on both doors, on a panel so that it reads on any paint."""
    def add(c, s, shell, cab):
        P, _ = lettering(words)
        half = (w or np.ptp(P[:, 0]) * h + 0.5) / 2
        line = h / len(words.split("\n"))
        lo, hi = y - h / 2 - line * (0.95 if strip else 0.35), y + h / 2 + line * 0.45
        c.patch(panel, shell, "side", [(z - half, lo), (z + half, lo), (z + half, hi), (z - half, hi)], 0.03, mirror=True)
        c.write(ink, shell, "side", words, (z, y), h, 0.06)
        if strip:  # a row of dashes, like tape on a parcel
            n = int(half * 2 / 0.22)
            for k in range(n):
                a = z - half + 0.1 + k * (half * 2 - 0.2) / n
                c.patch(SIGN if k % 2 else ink, shell, "side", [(a, lo + 0.08), (a + 0.19, lo + 0.08), (a + 0.19, lo + 0.2), (a, lo + 0.2)], 0.045, mirror=True)
    return add


def van_sign(words, z, y, h, ink=INK, view="side"):
    """Big lettering straight onto the side of a van's cabin."""
    return lambda c, s, shell, cab: c.write(ink, cab, view, words, (z, y), h, 0.03)


def badge(words, y, h=0.2, x=0.0):
    """Name across the tail."""
    def add(c, s, shell, cab):
        light = sum(int(s["color"][i:i + 2], 16) for i in (1, 3, 5)) > 500
        c.write(INK if light else "Detail#eceef2", shell, "back", words, (x, y), h, 0.035)
    return add


def gills(z, y, n=3, w=0.7, gap=0.24):
    """Slots behind the front wheel."""
    def add(c, s, shell, cab):
        for k in range(n):
            c.patch("Trim", shell, "side", [(z, y + k * gap), (z + w, y + k * gap), (z + w, y + k * gap + 0.12), (z, y + k * gap + 0.12)], 0.03, mirror=True)
    return add


def aerial(x, z, h=1.6, on_cab=True):
    def add(c, s, shell, cab):
        y = ground(cab if on_cab else shell, x, z)
        c.box("Trim", (x, y + 0.04, z), (0.16, 0.1, 0.24), 0.03)
        c.tube("Trim", [(x, y, z), (x, y + h, z + h * 0.45)], 0.022, 4)
    return add


def flaps(y=0.55):
    """Mudflaps behind the wheels."""
    def add(c, s, shell, cab):
        for z in s["axles"]:
            c.box("Trim", (s["track"] / 2 + 0.05, s["wheel"] * 0.36 + 0.1, z + s["wheel"] / 2 + 0.22), (s["tyre_w"] * 1.05, s["wheel"] * 0.42, 0.07), 0.02, (-8, 0, 0), mirror=True)
    return add


def louvres(z0, z1, x0, x1, n=5):
    """Vents cut into the bonnet."""
    def add(c, s, shell, cab):
        for k in range(n):
            z = z0 + (z1 - z0) * k / max(n - 1, 1)
            c.patch("Trim", shell, "top", [(x0, z), (x1, z), (x1, z + 0.12), (x0, z + 0.12)], 0.03, mirror=True)
    return add


def glow_strip(view, pts, width=0.09, mirror=True):
    return lambda c, s, shell, cab: c.line("Glow", shell, view, pts, width, 0.05, mirror=mirror)


def shark_fin(z0, z1, h, material="Paint"):
    def add(c, s, shell, cab):
        y0, y1 = ground(cab, 0, z0), ground(shell, 0, z1)
        V = [(0.05, y0 - 0.1, z0), (0.05, y0 + h * 0.6, z0 + 1.6), (0.05, y0 + h * 0.6, z1), (0.05, y1 - 0.1, z1)]
        V = np.array(V + [(-x, y, z) for x, y, z in V])
        F = np.array([(0, 1, 2), (0, 2, 3), (4, 6, 5), (4, 7, 6)])
        c.add(material, V, np.array([(1, 0, 0)] * 4 + [(-1, 0, 0)] * 4), F)
    return add


def flares(out=0.3, material="Trim"):
    """Chunky bolt-on arches."""
    def add(c, s, shell, cab):
        from body import lip
        for za in s["axles"]:
            lip(c, material, shell, za, s["wheel"] / 2 + 0.05, s["wheel"] / 2 + s["arch"] - 0.01, 0.34, out, float(curve(s["low"], 0.0)))
    return add


def suspension(material="Trim"):
    """Frame, axles and springs for a jacked-up truck."""
    def add(c, s, shell, cab):
        y = float(curve(s["low"], 0.0))
        c.box(material, (1.9, y - 0.25, 0), (0.45, 0.5, s["zb"] - s["zf"] - 2.4), 0.1, mirror=True)
        for z in s["axles"]:
            c.lathe(material, [(0.3, -s["track"] / 2), (0.3, s["track"] / 2)], (0, s["wheel"] / 2, z), "x", 10)
            c.lathe("Chrome", [(0.001, -0.6), (0.62, -0.35), (0.62, 0.35), (0.001, 0.6)], (0, s["wheel"] / 2, z), "x", 12)
            for dz in (-0.75, 0.75):
                c.tube("Accent", [(2.5, s["wheel"] / 2 + 0.1, z + dz * 0.6), (2.2, y + 0.6, z + dz)], 0.2, 8, mirror=True)
    return add
