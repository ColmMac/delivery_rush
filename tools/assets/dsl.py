"""Tiny modelling DSL shared by the Roblox and the Blender exporters.

Coordinates are Roblox ones: studs, Y up, assets face -Z, origin at ground centre.
Unless stated otherwise `y` is the BOTTOM of a primitive and x/z its centre.
"""
import math

PALETTE = {
    "white": "F4F1EA", "cream": "F2E3C6", "sand": "E8CF9B", "grey": "A9AFB5", "lightgrey": "CDD2D6",
    "midgrey": "7E868E", "darkgrey": "4A5058", "charcoal": "2B2F36", "black": "1B1D22",
    "asphalt": "4B4F57", "pavement": "BDB9B0", "kerb": "DAD7CF", "paving": "CFC3AE",
    "red": "E2504A", "brick": "B9614A", "brickdark": "8F4A3C", "coral": "F28066", "orange": "F39C3D",
    "yellow": "E3B23C", "green": "4FB06D", "mint": "8FD3B6", "teal": "2FA39A", "sky": "7CC4EA",
    "blue": "3F7FD1", "navy": "2C4470", "purple": "7D62C4", "pink": "F2A3B8",
    "wood": "A9774A", "wooddark": "7A5233", "woodlight": "D2A46F",
    "leaf": "5FAE57", "leaflight": "85C765", "leafdark": "3F8F50", "grass": "7DBB5C", "blossom": "F4B4C6",
    "glass": "9FD4E8", "glassdark": "35506B", "warm": "FFE3A3", "neonwhite": "FFFFFF", "neonred": "FF4B3E",
    "neonamber": "FFB03A", "accent": "19C37D", "water": "3E9CCB", "rubber": "22242A", "silver": "C9CED4",
    # town: warm neutrals for walls, muted roofs, a few clear accents
    "plaster": "F3EBDC", "butter": "F1DDAE", "blush": "EBCBB9", "sage": "BFD0B0", "powder": "B4D0DC", "clay": "D9A583",
    "stone": "D8D0C2", "stonedark": "A89F92", "brickwarm": "C27A5F", "bricksoft": "B8705A", "brickpale": "D3A78C",
    "terracotta": "C5694B", "roofslate": "5A6675", "roofbrown": "7C5A4A", "roofteal": "4C7077", "roofred": "A5523F", "rooflight": "8A8F96",
    "pane": "8AB3C6", "panedark": "456477", "paneoffice": "6FA9C6", "roofdeck": "9A9C9C", "flag": "CFC6B6", "flagdark": "B5AB9A",
    "tarmac": "3F4247", "tarmacpatch": "36393E", "tarmacworn": "4A4D52", "grate": "2F3238", "marking": "DEDCD4", "roadyellow": "D9A93A", "soil": "6B4B38",
    "lawn": "79B65A", "lawnlight": "8CC468", "sea": "459DC2", "shallow": "6CC6D6", "foam": "EAF6F5", "wetsand": "D6BC87", "hillnear": "78AE6A", "hillmid": "86B493", "hillfar": "A3C2C4",
    "skyline": "B7CBD8", "petalpink": "EE8FA8", "petalyellow": "F6CB55", "petalwhite": "F8F4EC", "petalviolet": "9C82CF",
    # country town: dull natural walls, dark roofs, one clear accent at a time
    "trim": "E9E7E0", "bone": "DAD5C4", "oat": "CFC6AE", "ash": "B9BDB8", "fog": "C9D0D2", "moss": "97A28B", "dusk": "8393A0", "barnred": "8A3B31",
    "oldbrick": "7D4A3C", "redbrick": "8C4B3B", "tanbrick": "A88468", "palebrick": "C4B5A1", "timber": "8A5A38", "timberdark": "5E4030", "timberpale": "B08A62",
    "shingle": "3E4246", "shinglebrown": "4F443C", "shinglegreen": "3F4F4A", "metalroof": "5F6B70", "edge": "24272A", "garage": "4A5654", "garagepale": "C7C8C2",
    "navyblue": "2E4160", "forest": "2F4B3F", "wine": "6E2A2E", "mustard": "C9973A", "enamel": "B3262B", "enamelgreen": "1F6B58", "ink": "1D2A2C", "bluesteel": "37536B",
    "racetar": "2B2E33", "panelow": "4C6068", "concrete": "9C9C97", "slabgrey": "A9A8A2", "gravel": "8E8A82", "earth": "6A4636", "snow": "E8EEF4", "foliage": "4F6A44",
    "townlawn": "5F7A48", "farland": "5C6B4C", "farsea": "4C7285", "ridgenear": "5D7066", "ridgemid": "75878A", "ridgefar": "8E9FA8", "ridgeair": "A6B4BF",
}


def rgb(c):
    """Colour name or hex. (Slot colours, "@wall", are resolved by the asset that owns them.)"""
    h = PALETTE.get(c, c)
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def mat_mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]


def mat_vec(m, v):
    return [sum(m[i][k] * v[k] for k in range(3)) for i in range(3)]


def rot(rx=0, ry=0, rz=0):
    """Degrees; same order as Roblox CFrame.Angles (X * Y * Z)."""
    a, b, c = (math.radians(v) for v in (rx, ry, rz))
    X = [[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]]
    Y = [[math.cos(b), 0, math.sin(b)], [0, 1, 0], [-math.sin(b), 0, math.cos(b)]]
    Z = [[math.cos(c), -math.sin(c), 0], [math.sin(c), math.cos(c), 0], [0, 0, 1]]
    return mat_mul(mat_mul(X, Y), Z)


class Asset:
    def __init__(self, name, category="Props"):
        self.name, self.category, self.prims, self.meta = name, category, [], {}
        self.doors = []      # where people go in: x, z and yaw, for the parcels thrown onto the doorstep
        self.slots = {}      # default colour of each "@slot"; a placement may repaint them

    def _add(self, shape, size, pos, r, color, mat, **kw):
        p = dict(shape=shape, size=[round(s, 4) for s in size], pos=[round(v, 4) for v in pos],
                 rot=r or rot(), color=color, mat=mat)
        p.update(kw)
        self.prims.append(p)
        return p

    def box(self, x, y, z, w, h, d, color, mat="SmoothPlastic", rx=0, ry=0, rz=0, **kw):
        return self._add("box", (w, h, d), (x, y + h / 2, z), rot(rx, ry, rz), color, mat, **kw)

    def wedge(self, x, y, z, w, h, d, color, mat="SmoothPlastic", rx=0, ry=0, rz=0, **kw):
        """High edge at +Z, slopes down toward -Z (as Roblox WedgePart)."""
        return self._add("wedge", (w, h, d), (x, y + h / 2, z), rot(rx, ry, rz), color, mat, **kw)

    def cyl(self, x, y, z, dia, h, color, mat="SmoothPlastic", axis="y", **kw):
        r = {"y": rot(0, 0, 90), "x": rot(), "z": rot(0, 90, 0)}[axis]
        cy = y + h / 2 if axis == "y" else y
        return self._add("cyl", (h, dia, dia), (x, cy, z), r, color, mat, **kw)

    def ball(self, x, y, z, d, color, mat="SmoothPlastic", **kw):
        return self._add("ball", (d, d, d), (x, y, z), None, color, mat, **kw)

    def ell(self, x, y, z, w, h, d, color, mat="SmoothPlastic", rx=0, ry=0, rz=0, **kw):
        """Ellipsoid around its centre (a block with a sphere mesh). Never solid: its collision would be a box."""
        kw["collide"] = False
        return self._add("ell", (w, h, d), (x, y, z), rot(rx, ry, rz), color, mat, **kw)

    def corner(self, x, y, z, w, h, d, color, mat="SmoothPlastic", ry=0, **kw):
        """Corner of a hipped roof; the peak is over (+x, -z) before ry (as Roblox CornerWedgePart)."""
        return self._add("corner", (w, h, d), (x, y + h / 2, z), rot(0, ry, 0), color, mat, **kw)

    def tube(self, p, q, dia, color, mat="SmoothPlastic", **kw):
        """Round bar between two points."""
        v = [b - a for a, b in zip(p, q)]
        ln = math.sqrt(sum(c * c for c in v))
        x = [c / ln for c in v]
        up = [0, 1, 0] if abs(x[1]) < 0.9 else [1, 0, 0]
        z = [x[1] * up[2] - x[2] * up[1], x[2] * up[0] - x[0] * up[2], x[0] * up[1] - x[1] * up[0]]
        zl = math.sqrt(sum(c * c for c in z))
        z = [c / zl for c in z]
        y = [z[1] * x[2] - z[2] * x[1], z[2] * x[0] - z[0] * x[2], z[0] * x[1] - z[1] * x[0]]
        return self._add("cyl", (ln, dia, dia), [(a + b) / 2 for a, b in zip(p, q)],
                         [[round(m[i], 6) for m in (x, y, z)] for i in range(3)], color, mat, **kw)

    def rbox(self, x, y, z, w, h, d, r, color, mat="SmoothPlastic", corners="all", **kw):
        """Box with quarter-round vertical corners: 7 parts, or 4 with corners="front" (-Z side only)."""
        n = (-1, 1) if corners == "all" else (-1,)
        if corners == "all":
            self.box(x, y, z, w, h, d - 2 * r, color, mat, **kw)
        else:
            self.box(x, y, z + r / 2, w, h, d - r, color, mat, **kw)
        for s in n:
            self.box(x, y, z + s * (d - r) / 2, w - 2 * r, h, r, color, mat, **kw)
            for t in (-1, 1):
                self.cyl(x + t * (w / 2 - r), y + 0.02, z + s * (d / 2 - r), 2 * r, h - 0.04, color, mat, **kw)

    def pill(self, x, y, z, w, h, d, color, mat="SmoothPlastic", **kw):
        """Upright board (facing -Z) with round ends; y is the bottom."""
        self.box(x, y, z, w - h, h, d, color, mat, **kw)
        for t in (-1, 1):
            self.cyl(x + t * (w - h) / 2, y + h / 2, z, h, d - 0.04, color, mat, axis="z", **kw)

    def pitched(self, x, y, z, w, h, d, color="@roof", wall="@wall", wallmat="SmoothPlastic", over=1.8, side=1.5, t=0.45, along="x", trim="trim",
                mat="RoofShingles", snow=True, open_=False):
        """Pitched roof: two shingled slabs with a thin dark edge, white boards under the eaves and up the gables, snow on top."""
        s = Asset("roof")
        a = math.atan2(h, d / 2)
        ln = (d / 2 + over) / math.cos(a)
        ca, sa = math.cos(a), math.sin(a)
        for k in (-1, 1):
            def slab(width, thick, length, up, col, m, x0=0.0, **kw):        # lies on the slope, `up` studs above it
                zc, yc = k * (d / 2 + over) / 2, h - (d / 2 + over) / 2 * math.tan(a)
                s._add("box", (width, thick, length), (x0, yc + ca * (up + thick / 2), zc + k * sa * (up + thick / 2)), rot(k * math.degrees(a), 0, 0), col, m, **kw)
            slab(w + 2 * side, t, ln + 0.2, 0, color, mat)
            slab(w + 2 * side + 0.14, 0.2, ln + 0.34, 0.02, "edge", "SmoothPlastic", collide=False, shadow=False)
            if snow:
                slab(w + 2 * side - 0.9, 0.28, ln - 0.35, t, "snow", "Snow", collide=False, shadow=False, name="Winter")
            if wall and not open_:
                s.wedge(0, 0, k * d / 4, w, h, d / 2, wall, wallmat, ry=0 if k < 0 else 180, collide=False)
            if trim:
                s.box(0, -over * math.tan(a) - 0.55, k * (d / 2 + over - 0.1), w + 2 * side - 0.1, 0.8, 0.3, trim, collide=False, shadow=False)
                for e in (-1, 1):
                    slab(0.35, 0.95, ln, -0.95, trim, "SmoothPlastic", e * (w / 2 + side - 0.25), collide=False, shadow=False)
        return self.add(s, x, y, z, 0 if along == "x" else 90)

    def hipped(self, x, y, z, w, h, d, color="@roof", mat="RoofShingles", trim="trim", snow=True):
        """Hipped roof, ridge along x: white eaves board, dark edge, snow on the slopes so the hips stay dark."""
        q, first = d / 2, len(self.prims)
        if w - d > 0.1:
            self.wedge(x, y, z - q / 2, w - d, h, q, color, mat)
            self.wedge(x, y, z + q / 2, w - d, h, q, color, mat, ry=180)
        for sx, sz, ry in ((-1, -1, -90), (1, -1, 180), (1, 1, 90), (-1, 1, 0)):
            self.corner(x + sx * (w - q) / 2, y, z + sz * q / 2, q, h, q, color, mat, ry=ry)
        if snow:
            for p in self.prims[first:]:
                c = dict(p)
                c["size"] = [v * 0.975 for v in p["size"]]
                c["pos"] = [p["pos"][0], p["pos"][1] + 0.3, p["pos"][2]]
                c.update(color="snow", mat="Snow", collide=False, shadow=False, name="Winter")
                self.prims.append(c)
        self.box(x, y - 0.28, z, w + 0.24, 0.3, d + 0.24, "edge", collide=False)
        if trim:
            self.box(x, y - 1.1, z, w - 0.1, 0.84, d - 0.1, trim, collide=False)

    def mirrored(self, name):
        """The same model with left and right swapped (no text)."""
        out = Asset(name, self.category)
        out.slots = dict(self.slots)
        out.doors = [(-x, z, -ry) for x, z, ry in self.doors]
        for p in self.prims:
            q = dict(p)
            q["pos"] = [-p["pos"][0], p["pos"][1], p["pos"][2]]
            r = p["rot"]
            q["rot"] = [[r[i][j] * (-1 if (i == 0) != (j == 0) else 1) for j in range(3)] for i in range(3)]
            if p["shape"] == "corner":                    # its own mirror image is itself, turned a quarter
                q["rot"], s = mat_mul(q["rot"], rot(0, 90, 0)), p["size"]
                q["size"] = [s[2], s[1], s[0]]
            out.prims.append(q)
        return out

    def roof(self, x, y, z, w, h, d, color, mat="RoofShingles", wall=None, wallmat="Plaster", over=2.0, side=1.4, t=0.7,
             along="x", ridge=None, trim=None):
        """Pitched roof of two overhanging slabs on a wall-coloured gable, with a ridge roll (and gutters)."""
        s = Asset("roof")
        a = math.atan2(h, d / 2)
        ln = (d / 2 + over) / math.cos(a)
        for k in (-1, 1):
            zc, yc = k * (d / 2 + over) / 2, h - (d / 2 + over) / 2 * math.tan(a)
            zc, yc = zc + k * math.sin(a) * t / 2, yc + math.cos(a) * t / 2
            s._add("box", (w + 2 * side, t, ln), (0, yc, zc), rot(k * math.degrees(a), 0, 0), color, mat)
            if wall:
                s.wedge(0, 0, k * d / 4, w, h, d / 2, wall, wallmat, ry=0 if k < 0 else 180, collide=False)
            if trim:
                s.cyl(0, -over * math.tan(a) + 0.15, k * (d / 2 + over + 0.1), 0.7, w + 2 * side, trim, axis="x", collide=False)
        if t > 0.5:
            s.cyl(0, h + t * 0.75, 0, t * 1.7, w + 2 * side + 0.1, ridge or color, "SmoothPlastic", axis="x", collide=False)
        return self.add(s, x, y, z, 0 if along == "x" else 90)

    def hip(self, x, y, z, w, h, d, color, mat="RoofShingles", ridge=None, trim=None):
        """Hipped roof (ridge along x) with a flat eaves board."""
        q = d / 2
        if trim:
            self.box(x, y - 0.5, z, w + 0.2, 0.5, d + 0.2, trim)
        if w - d > 0.1:
            self.wedge(x, y, z - q / 2, w - d, h, q, color, mat)
            self.wedge(x, y, z + q / 2, w - d, h, q, color, mat, ry=180)
            self.cyl(x, y + h, z, 0.9, w - d + 0.6, ridge or color, axis="x", collide=False)
        for sx, sz, ry in ((-1, -1, -90), (1, -1, 180), (1, 1, 90), (-1, 1, 0)):
            self.corner(x + sx * (w - q) / 2, y, z + sz * q / 2, q, h, q, color, mat, ry=ry)

    def text(self, x, y, z, w, h, text, fg="white", bg=None, ry=0, key="sign", mat="SmoothPlastic", **kw):
        """Sign board; the text is on the -Z face (before ry)."""
        return self._add("box", (w, h, 0.3), (x, y + h / 2, z), rot(0, ry, 0), bg or "charcoal", mat,
                         text=text, fg=fg, key=key, collide=False, **kw)

    def gable(self, x, y, z, w, h, d, color, mat="SmoothPlastic", along="x", **kw):
        """Pitched roof with its ridge along the given axis."""
        if along == "x":
            self.wedge(x, y, z - d / 4, w, h, d / 2, color, mat, **kw)
            self.wedge(x, y, z + d / 4, w, h, d / 2, color, mat, ry=180, **kw)
        else:
            self.wedge(x - w / 4, y, z, d, h, w / 2, color, mat, ry=90, **kw)
            self.wedge(x + w / 4, y, z, d, h, w / 2, color, mat, ry=-90, **kw)

    def profile(self, pts, y0, width, color, mat="SmoothPlastic", x=0, taper=0.0, **kw):
        """Extrude a side silhouette [(z, y), ...] (front to back) down to y0 across `width`.

        Roblox gets boxes + wedges, Blender gets one clean bevelled mesh.
        """
        gid = "g%d" % len(self.prims)
        self.meta.setdefault("profiles", {})[gid] = dict(pts=pts, y0=y0, width=width, color=color, mat=mat,
                                                          x=x, taper=taper, **kw)
        for (z1, y1), (z2, y2) in zip(pts, pts[1:]):
            d, zc = z2 - z1, (z1 + z2) / 2
            lo, hi = min(y1, y2), max(y1, y2)
            if d < 0.01:
                continue
            if lo - y0 > 0.02:
                self.box(x, y0, zc, width, lo - y0, d, color, mat, group=gid, **kw)
            if hi - lo > 0.02:
                self.wedge(x, max(lo, y0), zc, width, hi - lo, d, color, mat, ry=0 if y2 > y1 else 180, group=gid, **kw)

    def add(self, other, x=0, y=0, z=0, ry=0, sign=None):
        """Merge a transformed copy of another asset."""
        R = rot(0, ry, 0)
        for p in other.prims:
            q = dict(p)
            v = mat_vec(R, p["pos"])
            q["pos"] = [round(v[0] + x, 4), round(v[1] + y, 4), round(v[2] + z, 4)]
            q["rot"] = mat_mul(R, p["rot"])
            q.pop("group", None)
            if sign and q.get("key") == "sign":
                q["text"] = sign
            self.prims.append(q)
        for dx, dz, dry in other.doors:
            v = mat_vec(R, (dx, 0, dz))
            self.doors.append((v[0] + x, v[2] + z, dry + ry))
        return self


def dump(a):
    """An asset as plain data for the bake."""
    prims = []
    for p in a.prims:
        q = dict(p)
        if p["color"].startswith("@"):          # repaintable: see "paint" on the placements
            q["slot"] = p["color"][1:]
            q["color"] = a.slots[q["slot"]]
        q["rgb"] = rgb(q["color"])
        if "fg" in q:
            if q["fg"].startswith("@"):
                q["fgslot"], q["fg"] = q["fg"][1:], a.slots[q["fg"][1:]]
            q["fgrgb"] = rgb(q["fg"])
        prims.append(q)
    return dict(name=a.name, category=a.category, prims=prims, meta=a.meta)
