"""Builds one car from a spec (see specs.py)."""
import math
import numpy as np
from shape import Car, Surface, block, curve, cut, cylinder, ellipse, grid_faces, quarter, rounded, smoothstep, split_height, tidy, vertex_normals


def ends(z, zf, zb, rf, rb, p):
    """1 along the car, falling to 0 round the nose and tail."""
    e = np.ones_like(z)
    a, b = np.clip((zf + rf - z) / rf, 0, 1), np.clip((z - (zb - rb)) / rb, 0, 1)
    return e * (1 - a ** p) ** (1 / p) * (1 - b ** p) ** (1 / p)


def body_shell(s):
    zf, zb, W = s["zf"], s["zb"], s["W"] / 2
    rf, rb = s["nose_r"], s["tail_r"]
    u = np.sin(np.linspace(0, math.pi / 2, 9))
    front = np.sort(zf + rf * (1 - u))
    back = np.sort(zb - rb * (1 - u))
    mid = np.linspace(front[-1], back[0], 30)[1:-1]
    Z = np.concatenate([front, mid, back])
    top, low = curve(s["top"], Z), curve(s["low"], Z)
    half = W * curve(s["plan"], Z)
    e = ends(Z, zf, zb, rf, rb, s["end_p"])
    waist = low + (top - low) * s["waist"]
    cu, su = quarter(s["n_top"], 14)
    cl, sl = quarter(s["n_low"], 7)
    # right half from the bottom centre up to the top centre, then mirrored back down
    X, Y = [], []
    for c, sn in zip(cl[::-1], sl[::-1]):
        X.append(half * c); Y.append(waist - (waist - low) * sn)
    for c, sn in list(zip(cu, su))[1:]:
        # fenders rise wherever the wheel arch would otherwise break through the bonnet or boot
        rise = np.zeros_like(Z)
        reach = s["wheel"] / 2 + s["arch"] + 0.24
        for za in s["axles"]:
            arc = np.sqrt(np.maximum(reach ** 2 - (Z - za) ** 2, 0)) + s["wheel"] / 2 + 0.05
            need = waist + (arc - waist) / 0.84
            rise = np.maximum(rise, np.where(np.abs(Z - za) < reach, need - top, 0))
        rise = np.convolve(np.pad(rise, 2, "edge"), (0.1, 0.2, 0.4, 0.2, 0.1), "valid") if rise.max() > 0 else rise
        X.append(half * c * (1 - s["lean"] * sn)); Y.append(waist + (top + np.maximum(rise, 0) * smoothstep(0.4, 0.85, c) - waist) * sn)
    X, Y = np.array(X).T, np.array(Y).T  # station x ring
    ring = X.shape[1]
    # fenders swell over the wheels, doors tuck in between them
    ZZ = np.repeat(Z[:, None], ring, 1)
    side = np.clip(X / np.maximum(half[:, None], 1e-6), 0, 1) ** 3
    r = s["wheel"] / 2
    for za, amount in zip(s["axles"], s["bulge"]):
        d = np.hypot((ZZ - za) * 0.8, Y - r * 1.05)
        X = X + amount * side * np.exp(-np.maximum(d - r * 0.95, 0) ** 2 / (2 * 0.75 ** 2))
    for za, amount in zip(s["axles"], s["hump"]):
        up = smoothstep(0.5, 0.95, (Y - waist[:, None]) / np.maximum((top - waist)[:, None], 1e-6))
        across = np.exp(-((X / np.maximum(half[:, None], 1e-6) - 0.74) / 0.2) ** 2)
        Y = Y + amount * up * across * np.exp(-((ZZ - za) / 2.0) ** 2)
    a, b = s["axles"][0] + r + 0.7, s["axles"][1] - r - 0.7
    door = smoothstep(a, a + 1.4, ZZ) * (1 - smoothstep(b - 1.4, b, ZZ))
    tuck_y = low[:, None] + (top - low)[:, None] * 0.34
    X = X - s["tuck"] * side * door * np.exp(-((Y - tuck_y) / 0.55) ** 2)
    # a crisp shoulder line catches the light
    sh = low[:, None] + (top - low)[:, None] * s["shoulder"]
    X = X + s["crease"] * side * np.exp(-((Y - sh) / 0.22) ** 2)
    # close the ends, lean the bumpers, sweep the corners back
    yc = np.where(Z < 0, s["nose_y"], s["tail_y"])[:, None]
    X = X * e[:, None]
    Y = yc + (Y - yc) * (e[:, None] ** 0.8)
    ff, fb = 1 - smoothstep(zf, zf + 3.2, ZZ), smoothstep(zb - 3.2, zb, ZZ)
    ZZ = ZZ + ff * (s["bow_f"] * (X / W) ** 2 + s["rake_f"] * (Y - s["nose_y"])) - fb * (s["bow_b"] * (X / W) ** 2 + s["rake_b"] * (Y - s["tail_y"]))
    P = np.stack([np.concatenate([X, -X[:, ::-1][:, 1:-1]], 1), np.concatenate([Y, Y[:, ::-1][:, 1:-1]], 1), np.concatenate([ZZ, ZZ[:, ::-1][:, 1:-1]], 1)], 2)
    rows, cols = P.shape[:2]
    F = grid_faces(rows, cols, True)
    V = P.reshape(-1, 3)
    V, F = tidy(V, F)
    vol = (V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum()
    if vol < 0:
        F = F[:, ::-1]
    return V, F


def cabin_shell(s):
    """Greenhouse: arches of falling height fold over the ends, so upright backs and raked screens both work."""
    path = rounded(s["roof"], s["roof_r"], 5)
    keep = [path[0]]
    for a, b in zip(path, path[1:]):
        n = max(1, int(np.linalg.norm(b - a) / 0.9))
        keep += [a + (b - a) * k / n for k in range(1, n + 1)]
    path = np.array(keep)
    base, high = s["cab_base"], path[:, 1].max()
    c, sn = quarter(s["n_cab"], 10)
    zs, ys = path[:, 0], path[:, 1]
    z0, z1 = zs.min(), zs.max()
    taper = curve([(z0, 1 - s["cab_front"]), (z0 + (z1 - z0) * 0.4, 1), (z1, 1 - s["cab_back"])], zs)
    half = s["cab_w"] / 2 * taper
    rows = []
    for z, y, h in zip(zs, ys, half):
        H = max(y - base, 0.0)
        X, Y = h * c, base + H * sn
        X = X * (1 - s["tumble"] * (Y - base) / (high - base))
        t = (z - z0) / (z1 - z0)
        bend = (1 - smoothstep(0, 0.5, t)) * s["screen_bow"] - smoothstep(0.6, 1, t) * s["back_bow"]
        ZZ = z + bend * (X / (s["cab_w"] / 2)) ** 2
        rows.append(np.stack([np.concatenate([X, -X[::-1][1:]]), np.concatenate([Y, Y[::-1][1:]]), np.concatenate([ZZ, ZZ[::-1][1:]])], 1))
    P = np.array(rows)
    F = grid_faces(P.shape[0], P.shape[1], False)
    V, F = tidy(P.reshape(-1, 3), F)
    fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    mid = V[F].mean(1) - np.array([0, base, (z0 + z1) / 2])
    if (fn * mid).sum() < 0:
        F = F[:, ::-1]
    return V, F, path


def interp_roof(path, z, front):
    """Height of the front (or rear) slope of the roofline at z."""
    i = int(np.argmax(path[:, 1]))
    seg = path[: i + 1] if front else path[i:]
    o = np.argsort(seg[:, 0], kind="stable")
    return float(np.interp(z, seg[o, 0], seg[o, 1]))


def at_height(path, y, front):
    i = int(np.argmax(path[:, 1]))
    seg = path[: i + 1] if front else path[i:][::-1]
    return float(np.interp(y, seg[:, 1], seg[:, 0]))


def build(s):
    car = Car()
    V, F = body_shell(s)
    shell = Surface(V, F)
    low, W, r = curve(s["low"], 0.0), s["W"] / 2, s["wheel"] / 2
    trim_top = s["trim_h"]
    mid = V[F].mean(1)
    slots = np.where(mid[:, 1] < curve(s["low"], mid[:, 2]) + trim_top, 1, 0)
    arch = r + s["arch"]
    shell.arches = [(za, r + 0.05, arch + s["lip_w"] * 0.6) for za in s["axles"]]
    cutters = []
    depth = s["track"] / 2 - s["tyre_w"] / 2 - 0.35
    for za in s["axles"]:
        for side in (-1, 1):
            cutters.append(cylinder(*sorted((side * depth, side * (W + 2))), r + 0.05, za, arch, 30))
    for lo, hi in s["holes"]:
        cutters.append(block(lo, hi))
    CV, CF, CS = cut(V, F, slots, cutters)
    smooth = np.array([shell.normal(*nearest(shell, v)) for v in CV])
    for slot, material in ((0, "Paint"), (1, "Trim")):
        f = CF[CS == slot]
        if len(f):
            car.add(material, CV, smooth, f)
    walls = CF[CS == 2]
    flat_v = CV[walls].reshape(-1, 3)
    fn = np.cross(CV[walls[:, 1]] - CV[walls[:, 0]], CV[walls[:, 2]] - CV[walls[:, 0]])
    fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-9)
    car.add("Trim", flat_v, np.repeat(fn, 3, 0), np.arange(len(flat_v)).reshape(-1, 3))
    # arch lips
    for za in s["axles"]:
        lip(car, s["lip"], shell, za, r + 0.05, arch, s["lip_w"], s["lip_out"], low)
    cab = None
    if s["roof"]:
        KV, KF, path = cabin_shell(s)
        cab = Surface(KV, KF)
        cab.path = path
        if s["two_tone"]:
            TV, TN, above, below = split_height(KV, cab.N, KF, s["two_tone"])
            car.add("Accent", TV, TN, above)
            car.add("Paint", TV, TN, below)
        else:
            car.add("Paint", KV, cab.N, KF)
        glasshouse(car, s, cab)
    front_and_back(car, s, shell)
    sides(car, s, shell, cab)
    for extra in s["extras"]:
        extra(car, s, shell, cab)
    return car


def nearest(surface, v):
    from mathutils import Vector
    p, _, face, _ = surface.tree.find_nearest(Vector(v))
    return np.array(p), face


def lip(car, material, shell, za, cy, radius, width, out, low):
    """Rolled edge round a wheel arch, following the bodywork."""
    n = 22
    start = math.asin(np.clip((float(low) + 0.02 - cy) / radius, -0.9, 0.9))
    rows = []
    for k in range(n + 1):
        th = start + (math.pi - 2 * start) * k / n
        d = np.array([math.cos(th), math.sin(th)])
        ring = []
        for rad, push in ((radius + width, 0.0), (radius + width * 0.55, out), (radius, out * 0.8), (radius - 0.03, -0.25)):
            z, y = za + d[0] * rad, cy + d[1] * rad
            q = max(rad, radius + 0.02)
            p, nn, hit = shell.cast((30, cy + d[1] * q, za + d[0] * q), (-1, 0, 0))
            ring.append((p[0] + push + (0.012 if push == 0 else 0), y, z))
        rows.append(ring)
    P = np.array(rows)
    F = grid_faces(P.shape[0], P.shape[1], False)
    V = P.reshape(-1, 3)
    fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    if fn[:, 0].sum() < 0:
        F = F[:, ::-1]
    car.mirrored(material, V, vertex_normals(V, F), F)


def glasshouse(car, s, cab):
    path, base = cab.path, s["cab_base"]
    high = path[:, 1].max()
    belt, head = s["belt"], base + (high - base) * s["head"]
    gap, rad = 0.07, s["glass_r"]
    kw = dict(cell=0.55)

    def width(y):
        """Half width of the cabin's silhouette at a height."""
        t = np.clip((y - base) / (high - base), 0, 0.999)
        c, sn = quarter(s["n_cab"], 60)
        return s["cab_w"] / 2 * float(np.interp(t, sn, c)) * (1 - s["tumble"] * t)

    # windscreen and rear window
    for front in (True, False):
        if (front and not s["screen"]) or (not front and not s["rear_glass"]):
            continue
        lo, hi = (s["screen"] if front else s["rear_glass"])
        y0, y1 = base + (high - base) * lo, base + (high - base) * hi
        k = 1 - (s["cab_front"] if front else s["cab_back"]) * 0.7
        p = s["pillar"]
        ys = np.linspace(y0, y1, 5)
        right = [(width(y) * k - p, y) for y in ys]
        outline = rounded([(-x, y, rad if i in (0, 4) else 0) for i, (x, y) in enumerate(right)] + [(x, y, rad if i in (0, 4) else 0) for i, (x, y) in reversed(list(enumerate(right)))], rad, 4, True)
        view = "front" if front else "back"
        car.patch("Trim", cab, view, grow(outline, gap), 0.02, **kw)
        car.patch("Glass", cab, view, outline, 0.045, **kw)
    # side windows: one opening split by body-coloured or black pillars
    for i, w in enumerate(s["windows"]):
        z0, z1 = w[0], w[1]
        top = head if len(w) < 3 else base + (high - base) * w[2]
        f0 = (lambda y: at_height(path, y + s["frame"], True) + s["a_gap"]) if z0 is None else (lambda y: z0)
        f1 = (lambda y: at_height(path, y + s["frame"], False) - s["c_gap"]) if z1 is None else (lambda y: z1)
        ys = np.linspace(belt, top, 5)
        left = [(f0(y), y, rad * 0.8 if j in (0, 4) else 0) for j, y in enumerate(ys)]
        right = [(f1(y), y, rad * 0.8 if j in (0, 4) else 0) for j, y in enumerate(ys)]
        if left[-1][0] > right[-1][0] - 0.25:
            # the window runs out before the roof: close it to a point
            left, right = [q for q, t in zip(left, right) if q[0] < t[0] - 0.1], [t for q, t in zip(left, right) if q[0] < t[0] - 0.1]
        outline = rounded(left + right[::-1], rad * 0.8, 4, True)
        car.patch("Trim", cab, "side", grow(outline, 0.1), 0.02, mirror=True, **kw)
        car.patch("Glass", cab, "side", outline, 0.045, mirror=True, **kw)
        if s["window_chrome"]:
            car.line("Chrome", cab, "side", [(z, y - 0.1) for z, y in ((f0(belt) - 0.1, belt), (f1(belt) + 0.1, belt))], 0.07, 0.05, mirror=True)


def grow(outline, by):
    O = np.array(outline)
    a, b = np.roll(O, 1, 0), np.roll(O, -1, 0)
    t = b - a
    t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
    n = np.stack([t[:, 1], -t[:, 0]], 1)
    area = (O[:, 0] * np.roll(O[:, 1], -1) - np.roll(O[:, 0], -1) * O[:, 1]).sum()
    return O + n * by * (1 if area > 0 else -1)


def lamp(car, shell, view, kind, spec, material):
    """spec: ("round", x, y, r) | ("slab", x0, x1, y0, y1, slant, r) | ("bar", x, y, h)"""
    kw = dict(cell=0.4)
    if spec[0] == "round":
        _, x, y, r = spec
        car.patch("Trim", shell, view, ellipse(x, y, r * 1.22), 0.03, mirror=True, **kw)
        car.patch(material, shell, view, ellipse(x, y, r * 0.86, n=16), 0.07, mirror=True, **kw)
        for q in (r * 1.04,):
            car.line("Chrome", shell, view, ellipse(x, y, q), r * 0.2, 0.085, mirror=True, step=9, closed=True)
    elif spec[0] == "slab":
        _, x0, x1, y0, y1, slant, r = spec
        o = rounded([(x0, y0), (x1, y0 + slant), (x1, y1 + slant), (x0, y1)], r, 4, True)
        car.patch("Trim", shell, view, grow(o, 0.09), 0.025, mirror=True, **kw)
        car.patch(material, shell, view, o, 0.06, mirror=True, **kw)
    elif spec[0] == "blade":  # thin bright strip along the bottom of a dark housing
        _, x0, x1, y0, y1, slant, r = spec
        o = rounded([(x0, y0), (x1, y0 + slant), (x1, y1 + slant), (x0, y1)], r, 4, True)
        car.patch("Trim", shell, view, o, 0.03, mirror=True, **kw)
        h = (y1 - y0) * 0.36
        car.line(material, shell, view, [(x0 + 0.12, y1 - h * 0.7), (x1 - 0.14, y1 + slant - h * 0.7)], h, 0.06, mirror=True)
        car.patch(material, shell, view, ellipse((x0 + x1) / 2, (y0 + y1 + slant) / 2 - h * 0.45, h * 0.62, n=10), 0.06, mirror=True, **kw)
    elif spec[0] == "bar":
        _, x, y, h = spec
        car.line("Trim", shell, view, [(-x - 0.1, y), (x + 0.1, y)], h + 0.18, 0.03, step=0.4)
        car.line(material, shell, view, [(-x, y), (x, y)], h, 0.06, step=0.4)


def front_and_back(car, s, shell):
    for spec in s["head_lamps"]:
        lamp(car, shell, "front", "head", spec, "Headlight")
    for spec in s["tail_lamps"]:
        lamp(car, shell, "back", "tail", spec, "BrakeLight")
    for g in s["grilles"]:
        view = g.get("view", "front")
        o = rounded(g["shape"], g.get("r", 0.2), 4, True)
        mirror = g.get("mirror", False)
        car.patch("Trim", shell, view, o, 0.03, mirror=mirror)
        if g.get("chrome"):
            car.line("Chrome", shell, view, o, g["chrome"], 0.07, step=9, closed=True, mirror=mirror)
        lo, hi = o.min(0), o.max(0)
        n = g.get("bars", 0)
        for k in range(n):
            y = lo[1] + (hi[1] - lo[1]) * (k + 1) / (n + 1)
            xs = crossings(o, y)
            if xs:
                car.line(g.get("bar_mat", "Chrome"), shell, view, [(xs[0] + 0.1, y), (xs[-1] - 0.1, y)], 0.07, 0.06, mirror=mirror)
        for k in range(g.get("uprights", 0)):
            x = lo[0] + (hi[0] - lo[0]) * (k + 1) / (g["uprights"] + 1)
            car.line("Chrome", shell, view, [(x, lo[1] + 0.08), (x, hi[1] - 0.08)], 0.09, 0.06, mirror=mirror)


def crossings(O, y):
    out = []
    for a, b in zip(O, np.roll(O, -1, 0)):
        if (a[1] > y) != (b[1] > y):
            out.append(a[0] + (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]))
    return sorted(out)


def sides(car, s, shell, cab):
    W = s["W"] / 2
    low = float(curve(s["low"], 0.0))
    for d in s["doors"]:  # (front z, rear z, bottom, top)
        z0, z1, y0, y1 = d
        car.line("Trim", shell, "side", rounded([(z0, y1), (z0 - 0.05, y0 + 0.3), (z0 + 0.35, y0), (z1 - 0.35, y0), (z1, y0 + 0.3), (z1 + 0.05, y1)], 0.3, 3), 0.055, 0.015, mirror=True, step=0.7)
        if s["handles"]:
            hy = y1 - 0.42
            p, n, _ = shell.cast((30, hy, z1 - 0.65), (-1, 0, 0))
            car.box(s["handles"], (p[0] + 0.04, hy, z1 - 0.65), (0.12, 0.13, 0.62), 0.05, mirror=True)
    if s["hood_line"]:
        z0, z1, x0, x1 = s["hood_line"]
        car.line("Trim", shell, "top", rounded([(x1, z1), (x0, z0), (-x0, z0), (-x1, z1)], 0.5, 3), 0.05, 0.015, step=0.7)
    if s["mirrors"]:
        z, y, _ = s["mirrors"]
        x = max(shell.cast((30, y - 0.25, z), (-1, 0, 0))[0][0] - 0.12, (cab.cast((30, y, z), (-1, 0, 0))[0][0] - 0.1) if cab else 0)
        car.box(s["mirror_mat"], (x + 0.38, y + 0.12, z), (0.62, 0.42, 0.36), 0.16, mirror=True)
        car.box("Chrome", (x + 0.38, y + 0.12, z + 0.17), (0.48, 0.3, 0.05), 0.02, mirror=True)
        car.box("Trim", (x + 0.02, y - 0.03, z), (0.34, 0.12, 0.2), 0.05, mirror=True)
    if s["sill"]:
        a, b = s["axles"][0] + s["wheel"] / 2 + s["arch"] + 0.1, s["axles"][1] - s["wheel"] / 2 - s["arch"] - 0.1
        p, _, _ = shell.cast((30, low + 0.32, 0), (-1, 0, 0))
        car.box(s["sill"], (p[0] - 0.08, low + 0.12, (a + b) / 2), (0.42, 0.3, b - a), 0.1, mirror=True)
    for x, y, rad in s["exhausts"]:
        p, _, _ = shell.cast((x, y, 30), (0, 0, -1))
        z = p[2]
        car.lathe("Chrome", [(rad, z - 0.5), (rad, z + 0.16), (rad, z + 0.16), (rad * 0.78, z + 0.16)], (x, y, 0), "z", 14, mirror=x != 0)
        car.lathe("Trim", [(rad * 0.78, z + 0.12), (0.001, z + 0.12)], (x, y, 0), "z", 14, mirror=x != 0)
