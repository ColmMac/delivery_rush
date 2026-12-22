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
    "yellow": "F7C948", "green": "4FB06D", "mint": "8FD3B6", "teal": "2FA39A", "sky": "7CC4EA",
    "blue": "3F7FD1", "navy": "2C4470", "purple": "7D62C4", "pink": "F2A3B8",
    "wood": "A9774A", "wooddark": "7A5233", "woodlight": "D2A46F",
    "olive": "7E8C57", "burnt": "D9672E", "leaf": "5FAE57", "leaflight": "85C765", "leafdark": "3F8F50", "grass": "7DBB5C", "blossom": "F4B4C6",
    "glass": "9FD4E8", "glassdark": "35506B", "warm": "FFE3A3", "neonwhite": "FFFFFF", "neonred": "FF4B3E",
    "neonamber": "FFB03A", "accent": "19C37D", "water": "3E9CCB", "rubber": "22242A", "silver": "C9CED4",
}


def rgb(c):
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
        return self
