"""What you see through the windows: seats, dash with dials, wheel, mirror, and parcels on their way somewhere.
Everything goes into one mesh, "Interior", with its colours painted on."""
import math
import numpy as np

DARK, GREY, BLACK, WHITE = "Interior#30333c", "Interior#474b56", "Interior#14151a", "Interior#f2f0ea"
STEEL, CARD, TAPE, NEEDLE = "Interior#b9bdc6", "Interior#c08a52", "Interior#ffc21f", "Interior#e0352b"


def side(s):
    """Half width of the cabin at shoulder height."""
    return s["cab_w"] / 2 * (1 - s["tumble"] * 0.45)


def driver(s, high):
    """Where the driver sits: (x, y, z, lean in degrees). The lower the roof, the further the seat leans back."""
    if s["seat"]:
        return s["seat"]
    y = round(float(np.interp(0, *np.array(s["low"]).T)) + 0.35, 2)
    z = s["roof"][1][0] + s["seat_back"]
    room = (high - y - 0.45) / 4.0
    lean = 10 if room >= 1 else min(24, max(10, math.degrees(math.acos(max(room, 0.4)))))
    return (round(min(1.4, max(0.88, side(s) - 2.05)), 2), y,  # an avatar is 4 studs across the arms
            round(z, 2), round(lean, 1))


def seat(c, x, y, z, lean, insert, w=1.45, tall=2.0, mirror=False, shell=DARK):
    r = math.radians(lean)
    c.box(shell, (x, y + 0.12, z), (w, 0.44, 1.6), 0.07, mirror=mirror)
    c.box(insert, (x, y + 0.33, z - 0.05), (w * 0.5, 0.06, 1.35), 0.02, mirror=mirror)
    up, back = math.cos(r), math.sin(r)
    at = lambda h, out=0.0: (x, y + 0.2 + h * up + out * back, z + 0.78 + h * back - out * up)
    c.box(shell, at(tall / 2), (w, tall, 0.36), 0.08, (lean, 0, 0), mirror=mirror)
    c.box(insert, at(tall / 2, 0.17), (w * 0.5, tall * 0.8, 0.06), 0.02, (lean, 0, 0), mirror=mirror)
    c.box(shell, at(tall + 0.28), (w * 0.5, 0.42, 0.28), 0.07, (lean, 0, 0), mirror=mirror)


def dial(c, x, y, z, r):
    """A gauge facing the driver."""
    c.lathe(STEEL, [(r * 1.14, z - 0.06), (r * 1.14, z + 0.03), (r, z + 0.03)], (x, y, 0), "z", 14)
    c.lathe(WHITE, [(r, z + 0.02), (0.001, z + 0.02)], (x, y, 0), "z", 14)
    for k in range(7):
        a = math.radians(-120 + 40 * k)
        c.box(BLACK, (x + math.sin(a) * r * 0.78, y + math.cos(a) * r * 0.78, z + 0.03), (0.03, r * 0.2, 0.015), 0.004, (0, 0, -math.degrees(a)))
    c.box(NEEDLE, (x + r * 0.22, y + r * 0.22, z + 0.045), (0.035, r * 0.8, 0.015), 0.004, (0, 0, -45))


def wheel(c, x, y, z, tilt=24, r=0.54):
    k, t = math.radians(tilt), np.linspace(0, 2 * np.pi, 15)
    at = lambda a, q: (x + q * math.cos(a), y + q * math.sin(a) * math.cos(k), z - q * math.sin(a) * math.sin(k))
    c.tube(BLACK, [at(a, r) for a in t], 0.055, 5)
    for a in (math.radians(-90), math.radians(15), math.radians(165)):
        c.tube(GREY, [at(a, 0.05), at(a, r)], 0.05, 4)
    c.box("Interior#ffb400", (x, y, z + 0.01), (0.24, 0.24, 0.1), 0.03, (-tilt, 0, 0))
    c.tube(BLACK, [(x, y, z), (x, y - 0.25, z - 0.7)], 0.07, 5)


def parcel(c, x, y, z, w, h, d, turn=0):
    c.box(CARD, (x, y + h / 2, z), (w, h, d), 0.03, (0, turn, 0))
    c.box(TAPE, (x, y + h / 2, z), (w * 0.2, h + 0.03, d + 0.03), 0.01, (0, turn, 0))


def dash(c, s, x, y0, y1, z0, z1, dx):
    """Dashboard from z0 back to z1, its top at y1; dx: where the driver sits."""
    deep = max(z1 - z0, 0.5)
    c.box(DARK, (0, (y0 + y1) / 2, z1 - deep / 2), (x * 2, y1 - y0, deep), 0.08)
    c.box(BLACK, (dx, y1 + 0.1, z1 - 0.3), (1.75, 0.34, 0.56), 0.08)  # hood over the dials
    c.box(GREY, (0, y1 - 0.36, z1 + 0.01), (0.8, 0.5, 0.05), 0.02)
    c.box("Interior#58d0ff", (0, y1 - 0.28, z1 + 0.04), (0.6, 0.26, 0.02), 0.005)  # the courier's screen
    for q in (-0.22, 0.0, 0.22):
        c.box("Interior#ffb400", (q, y1 - 0.52, z1 + 0.04), (0.1, 0.07, 0.03), 0.01)
    for q in (-0.42, 0.42):
        dial(c, dx + q, y1 - 0.02, z1 + 0.03, 0.33)
    c.box(s["seat_look"], (-dx, y1 - 0.42, z1 + 0.01), (1.3, 0.13, 0.05), 0.02)


def furnish(c, s, g, room):
    x, floor, look = room["x"], room["floor"], s["seat_look"]
    sx, sy, sz, lean = driver(s, g.high)
    tall = min(2.0, (g.high - sy - 0.9) / math.cos(math.radians(lean)) - 0.35)
    seat(c, sx, sy, sz, lean, look, min(1.45, x * 0.92), tall, mirror=True)
    belt = s["belt"]
    z1 = sz - 2.0
    top = min(belt - 0.02, float(np.interp(g.z0 + 1, *np.array(s["top"]).T)) + 0.1)
    dash(c, s, float(min(x, g.half(room["front"], belt) - 0.32)), floor + 0.5, top, room["front"] - 0.1, max(z1, room["front"] + 0.4), -sx)
    wheel(c, -sx, top - 0.08, max(z1, room["front"] + 0.4) + 0.62)
    c.box(GREY, (0, floor + 0.35, sz - 0.4), (0.5, 0.6, 2.2), 0.06)
    c.tube(STEEL, [(0, floor + 0.6, sz - 0.9), (0, floor + 1.15, sz - 0.75)], 0.045, 5)
    c.lathe(BLACK, [(0.001, floor + 1.3), (0.11, floor + 1.22), (0.11, floor + 1.1), (0.001, floor + 1.05)], (0, 0, sz - 0.73), "y", 8)
    for q in (-1, 1):  # door cards
        c.box(look, (q * (x - 0.02), belt - 0.62, sz - 0.2), (0.06, 0.34, 2.3), 0.02)
    # mirror, with a tiny parcel swinging from it
    top_z, top_y = g.path[1]
    c.box(BLACK, (0, top_y - 0.42, top_z + 0.12), (0.95, 0.27, 0.12), 0.04)
    c.tube(BLACK, [(0.3, top_y - 0.45, top_z + 0.2), (0.3, top_y - 0.95, top_z + 0.2)], 0.014, 3)
    c.box(CARD, (0.3, top_y - 1.06, top_z + 0.2), (0.22, 0.22, 0.22), 0.02, (0, 25, 0))
    c.box(TAPE, (0.3, top_y - 1.06, top_z + 0.2), (0.06, 0.232, 0.232), 0.005, (0, 25, 0))
    # behind the front seats
    behind = sz + 1.7 + 2.0 * math.sin(math.radians(lean))
    space = room["z1"] - behind
    if s["load"] and space > 2:
        n = int(space // 1.5)
        for i in range(n):
            z = behind + 0.7 + i * (space - 1.4) / max(n - 1, 1)
            for k, (px, w, h, d) in enumerate(((-x * 0.55, 1.5, 1.2, 1.25), (x * 0.5, 1.7, 0.95, 1.3))):
                parcel(c, px, floor, z, w, h + 0.35 * ((i + k) % 2), d, 0)
                if (i + k) % 3 != 2:
                    parcel(c, px + 0.1, floor + h + 0.35 * ((i + k) % 2), z, w * 0.72, 0.8, d * 0.8, 9 * (1 if k else -1))
        for q in (-1, 1):
            c.box(STEEL, (q * (x - 0.12), belt - 0.1, (behind + room["z1"]) / 2), (0.1, 0.12, space), 0.03)
    elif space > 1.7:
        z = min(behind + 0.95, room["z1"] - 1.35)
        c.box(DARK, (0, sy + 0.12, z), (x * 1.86, 0.44, 1.4), 0.07)
        c.box(DARK, (0, sy + 1.15, z + 0.85), (x * 1.86, 1.75, 0.34), 0.08, (12, 0, 0))
        for q in (-1, 1):
            c.box(look, (q * x * 0.47, sy + 1.2, z + 0.65), (x * 0.5, 1.35, 0.06), 0.02, (12, 0, 0))
            c.box(look, (q * x * 0.47, sy + 0.34, z - 0.05), (x * 0.5, 0.05, 1.15), 0.02)
        parcel(c, x * 0.45, sy + 0.36, z, 1.15, 0.8, 0.95, 12)
    # shelf under the rear window, with room for one more parcel when it is high enough
    if room["back"] - room["z1"] > 1.0:
        w = float(g.half(room["back"], belt)) - 0.34
        c.box(GREY, (0, room["shelf"] + 0.05, (room["z1"] + room["back"]) / 2), (w * 2, 0.1, room["back"] - room["z1"] - 0.05), 0.02)
        z = room["z1"] + 0.75
        head = float(np.interp(z + 0.5, g.rear[:, 0], g.rear[:, 1])) - room["shelf"]
        if head > 1.25:
            parcel(c, -w * 0.45, room["shelf"] + 0.1, z, 1.2, min(0.75, head - 0.6), 0.9, -10)
