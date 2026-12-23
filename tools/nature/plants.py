"""Shapes of the trees and plants. Game coordinates: studs, y up, origin on the ground at the trunk.

Every mesh is (V, N, F, C): positions, normals, triangles and a colour per vertex. The colour multiplies the
part's own colour, so it only ever darkens or tints: deep folds are dark and cool, sunlit tops stay clear.
"""
import math, random
import bpy
import numpy as np
from mathutils import Vector, noise
from mathutils.bvhtree import BVHTree


def unit(a):
    return a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9)


def face_normals(V, F):
    return np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])


def vertex_normals(V, F):
    N = np.zeros_like(V)
    for k in range(3):
        np.add.at(N, F[:, k], face_normals(V, F))
    return unit(N)


def mix(a, b, t):
    t = np.clip(np.asarray(t, float), 0, 1)[..., None]
    return np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t


def bumpy(p, seed):
    return noise.noise(Vector((p[0] + seed * 17.3, p[1] - seed * 5.1, p[2] + seed * 9.7)))


def join(*meshes):
    V, N, F, C, at = [], [], [], [], 0
    for v, n, f, c in meshes:
        V.append(v); N.append(n); F.append(np.asarray(f) + at); C.append(c)
        at += len(v)
    return np.concatenate(V), np.concatenate(N), np.concatenate(F), np.concatenate(C)


# leafy volumes ---------------------------------------------------------------------------------------
def merged(blobs, voxel):
    """One closed skin around overlapping ellipsoids: (centre, radii) pairs. Returns the dense V, F."""
    import bmesh
    bm = bmesh.new()
    for c, r in blobs:
        got = bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1)
        for v in got["verts"]:
            v.co = (v.co.x * r[0] + c[0], v.co.y * r[2] - c[2], v.co.z * r[1] + c[1])
    me = bpy.data.meshes.new("blobs")
    bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new("blobs", me)
    bpy.context.scene.collection.objects.link(ob)
    re = ob.modifiers.new("r", "REMESH"); re.mode, re.voxel_size = "VOXEL", voxel
    sm = ob.modifiers.new("s", "SMOOTH"); sm.factor, sm.iterations = 0.5, 3
    return ob


def puffs(lobes, count, size, rnd):
    """Smaller masses budding from the outside of the big ones, for a fluffy outline."""
    out = list(lobes)
    tries = [(rnd.choice(lobes), unit(np.array([rnd.gauss(0, 1), rnd.gauss(0.25, 0.8), rnd.gauss(0, 1)]))) for _ in range(count * 30)]
    got = []
    for (c, r), d in tries:
        p = np.array(c) + d * np.array(r) * 0.92
        if len(got) < count and all(sum(((p - np.array(c2)) / r2) ** 2) > 0.72 for c2, r2 in lobes) and all(np.linalg.norm(p - g) > size * 1.35 for g in got):
            got.append(p)
            s = size * rnd.uniform(0.8, 1.2)
            out.append((tuple(p), (s, s * 0.9, s)))
    return out


def extract(ob):
    bpy.context.view_layer.update()
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
    me = ev.to_mesh()
    me.calc_loop_triangles()
    v = np.array([p.co[:] for p in me.vertices])
    f = np.array([t.vertices[:] for t in me.loop_triangles])
    ev.to_mesh_clear()
    return np.stack([v[:, 0], v[:, 2], -v[:, 1]], 1), f


def openness(tree, V, N, reach, rays=40, seed=1):
    """0 deep in a fold, 1 out in the open."""
    rnd = random.Random(seed)
    dirs = unit(np.array([[rnd.gauss(0, 1) for _ in range(3)] for _ in range(rays)]))
    out = np.zeros(len(V))
    for i in range(len(V)):
        d = np.where((dirs @ N[i])[:, None] < 0, -dirs, dirs)
        free = 0
        for e in d:
            hit = tree.ray_cast(Vector(V[i] + N[i] * 0.06), Vector(e), reach)
            free += 1 if hit[0] is None else hit[3] / reach * 0.6
        out[i] = free / rays
    return out


def canopy(blobs, triangles, tufts, tuft, ramp, seed, voxel=0.3, rough=0.35, puff=0.42, freq=0.55):
    """Soft lumpy foliage. tufts: number of little leaf points that break up the outline; tuft: their length."""
    ob = merged(blobs, voxel)
    V, F = extract(ob)
    N = vertex_normals(V, F)
    V = V + N * np.array([[bumpy(p * freq, seed) * rough + bumpy(p * freq * 2.3, seed + 3) * rough * 0.45] for p in V])
    dense = bpy.data.meshes.new("dense")
    dense.from_pydata(np.stack([V[:, 0], -V[:, 2], V[:, 1]], 1).tolist(), [], F.tolist())
    ob.modifiers.clear(); ob.data = dense
    tree = BVHTree.FromPolygons([Vector(v) for v in V], F.tolist())
    N = vertex_normals(V, F)
    de = ob.modifiers.new("d", "DECIMATE"); de.ratio, de.use_collapse_triangulate = triangles / len(F), True
    LV, LF = extract(ob)
    bpy.data.objects.remove(ob)
    lo, hi = V.min(0), V.max(0)
    centre = (lo + hi) / 2 * (1, 0, 1) + np.array([0, lo[1] * 0.62 + hi[1] * 0.38, 0])

    def dress(P, own):
        soft = unit((P - centre) / ((hi - lo) / 2))
        n = unit(own * (1 - puff) + soft * puff)
        light = openness(tree, P, own, reach=float((hi - lo).max()) * 0.24)
        high = (P[:, 1] - lo[1]) / (hi[1] - lo[1])
        shade = 0.66 * np.clip((light - 0.45) / 0.47, 0, 1) ** 1.3 + 0.24 * high + 0.12 * (own[:, 1] * 0.5 + 0.5)
        return n, shade

    n, shade = dress(LV, vertex_normals(LV, LF))
    parts = [(LV, n, LF, mix(ramp[0], ramp[1], shade))]
    if tufts:
        # spread evenly: take candidates at random, keep those far from the ones already chosen
        rnd = random.Random(seed)
        area = np.linalg.norm(face_normals(LV, LF), axis=1)
        chosen, best = [], None
        pool = [rnd.choices(range(len(LF)), weights=area.tolist())[0] for _ in range(tufts * 12)]
        pts = np.array([LV[LF[k]].T @ np.array(sorted_bary(rnd)) for k in pool])
        dist = np.full(len(pts), 1e9)
        k = 0
        for _ in range(tufts):
            chosen.append(k)
            dist = np.minimum(dist, np.linalg.norm(pts - pts[k], axis=1))
            k = int(np.argmax(dist))
        FN = unit(face_normals(LV, LF))
        tv, tn, tf, tc = [], [], [], []
        for k in chosen:
            p, fn = pts[k], FN[pool[k]]
            # leaves lie on the foliage like shingles, pointing outwards and a little down
            side = unit(np.cross(fn, [rnd.gauss(0, 0.5), 1, rnd.gauss(0, 0.5)]))
            down = unit(np.cross(side, fn))
            down = down if down[1] < 0 else -down
            size = tuft * rnd.uniform(0.75, 1.3)
            lift = 0.34 * (1 - 0.75 * max(fn[1], 0))  # flat on top, where one would look underneath
            tip = p + fn * size * lift + down * size * 0.95 + side * size * rnd.uniform(-0.3, 0.3)
            back = p - down * size * 0.7 + fn * size * 0.03
            a, b = p + side * size * 0.62 - fn * size * 0.08, p - side * size * 0.62 - fn * size * 0.08
            q = np.array([a, b, back, tip])
            tri = [(0, 2, 3), (2, 1, 3), (1, 0, 3)]
            if np.dot(np.cross(q[2] - q[0], q[3] - q[0]), fn) < 0:
                tri = [(x, z, y) for x, y, z in tri]
            nn = unit(n[LF[pool[k]]].mean(0)[None] + np.array([side * 0.25, -side * 0.25, 0 * fn, fn * 0.2]))
            sh = shade[LF[pool[k]]].mean() + np.array([0, 0, -0.02, 0.26]) + rnd.uniform(-0.04, 0.08)
            tf += [[i + len(tv) * 4 for i in t] for t in tri]
            tv.append(q); tn.append(nn); tc.append(mix(ramp[0], ramp[1], sh))
        parts.append((np.concatenate(tv), np.concatenate(tn), np.array(tf), np.concatenate(tc)))
    return join(*parts)


def sorted_bary(rnd):
    a, b = sorted((rnd.random(), rnd.random()))
    return a, b - a, 1 - b


# wood ------------------------------------------------------------------------------------------------
def tube(points, radii, sides, colour, twist=0.0, lobes=0.0):
    """A tapering limb; the end closes to a point."""
    P = np.array(points, float)
    rings, normals = [], []
    ref = np.array([1.0, 0.13, 0.21])
    for i, (p, r) in enumerate(zip(P, radii)):
        d = unit(P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)])
        u = unit(np.cross(d, ref)); w = np.cross(d, u)
        a = np.arange(sides) / sides * 2 * math.pi + twist * i
        out = np.cos(a)[:, None] * u + np.sin(a)[:, None] * w
        flare = 1 + (lobes * np.cos(a * 3))[:, None] * (1 if i == 0 else 0)
        rings.append(p + out * r * flare); normals.append(out)
    V, N = np.concatenate(rings), np.concatenate(normals)
    F = []
    for i in range(len(P) - 1):
        for j in range(sides):
            a, b = i * sides + j, i * sides + (j + 1) % sides
            F += [(a, b, b + sides), (a, b + sides, a + sides)]
    F = np.array(F)
    if np.sum(face_normals(V, F) * N[F[:, 0]]) < 0:
        F = F[:, ::-1]
    t = np.repeat(np.array([colour(p) for p in P]), sides, 0)
    return V, N, F, t


def path(a, b, n, sag, rnd, wobble=0.0):
    a, b = np.array(a, float), np.array(b, float)
    out = []
    for i in range(n):
        t = i / (n - 1)
        p = a + (b - a) * t + np.array([0, -math.sin(math.pi * t) * sag, 0])
        if 0 < i < n - 1:
            p = p + np.array([rnd.uniform(-1, 1), 0, rnd.uniform(-1, 1)]) * wobble
        out.append(p)
    return out


def trunk(height, r0, r1, limbs, rnd, shade, lean=0.5, sides=7):
    """limbs: (start height, end point, radius)"""
    end = np.array([rnd.uniform(-1, 1) * lean, height, rnd.uniform(-1, 1) * lean])
    mid = np.array([rnd.uniform(-1, 1), 0, rnd.uniform(-1, 1)]) * lean * 0.5
    at = lambda t: end * t + mid * math.sin(math.pi * t)
    levels = [0, 0.09, 0.4, 0.72, 1]
    colour = lambda p: mix(shade, (1, 1, 1), 0.25 + 0.75 * (1 - np.clip(p[1] / height, 0, 1)) if p[1] > 0.3 else 0.35)
    parts = [tube([at(t) for t in levels], [r0 * 1.22, r0 * 0.92, r0 * 0.8, r0 * 0.68, r1], sides, colour, 0.12, 0.1)]
    for h, tip, r in limbs:
        parts.append(tube(path(at(h / height), tip, 3, 0.35, rnd, 0.15), [r, r * 0.75, r * 0.3], 5, lambda p: mix(shade, (1, 1, 1), 0.35)))
    return join(*parts), at


# trees -----------------------------------------------------------------------------------------------
GREEN = ((0.36, 0.52, 0.55), (1, 1, 1))
PINK = ((0.66, 0.42, 0.56), (1, 1, 1))
BARK = (0.5, 0.45, 0.47)


def oak(seed):
    rnd = random.Random(seed)
    turn = rnd.uniform(0, 6.28)
    lobes, limbs = [((0, 12.0, 0), (4.6, 4.3, 4.6))], []
    n = 5
    for i in range(n):  # a broad skirt of masses around the middle
        a, r = turn + i * 2 * math.pi / n + rnd.uniform(-0.25, 0.25), rnd.uniform(3.5, 4.3)
        y, s = rnd.uniform(9.2, 10.8), rnd.uniform(2.7, 3.4)
        lobes.append(((math.cos(a) * r, y, math.sin(a) * r), (s, s * 0.86, s)))
        if i % 2 == 0 or i == 3:
            limbs.append((5.4 + rnd.uniform(-0.5, 0.6), (math.cos(a) * r * 0.75, y - 1.4, math.sin(a) * r * 0.75), 0.36))
    for i in range(3):  # and a crown on top
        a, r = turn + 0.6 + i * 2.1 + rnd.uniform(-0.3, 0.3), rnd.uniform(1.6, 2.5)
        s = rnd.uniform(2.5, 3.1)
        lobes.append(((math.cos(a) * r, rnd.uniform(14.0, 15.2), math.sin(a) * r), (s, s * 0.9, s)))
    leaves = canopy(puffs(lobes, 16, 1.5, rnd), 420, 104, 1.2, GREEN, seed, rough=0.22)
    return dict(Leaves=leaves, Trunk=trunk(9.4, 0.72, 0.4, limbs, rnd, BARK)[0])


def birch(seed):
    rnd = random.Random(seed)
    turn = rnd.uniform(0, 6.28)
    lobes, limbs = [((0, 13.4, 0), (2.5, 5.2, 2.5))], []
    for i in range(7):  # airy masses climbing in a spiral
        a, t = turn + i * 2.4, i / 6
        r, s = 2.1 * (1 - t * 0.75), 2.15 - t * 0.75 + rnd.uniform(-0.15, 0.2)
        y = 9.0 + t * 8.8
        lobes.append(((math.cos(a) * r, y, math.sin(a) * r), (s, s * 1.0, s)))
        if i < 3:
            limbs.append((y - 2.6, (math.cos(a) * r, y - 0.6, math.sin(a) * r), 0.2))
    leaves = canopy(puffs(lobes, 12, 1.1, rnd), 380, 95, 0.95, GREEN, seed, voxel=0.24, rough=0.2, freq=0.75)
    wood, at = trunk(12, 0.52, 0.28, limbs, rnd, (0.72, 0.72, 0.78), lean=0.7)
    marks = []
    for k in range(9):  # dark bark marks, hugging the trunk
        y, a = 0.9 + k * 0.75 + rnd.uniform(-0.2, 0.2), rnd.uniform(0, 6.28)
        r = 0.52 * (0.93 - 0.026 * y) + 0.035
        w, h = rnd.uniform(0.45, 0.62), rnd.uniform(0.12, 0.2)
        q = [np.array([math.cos(a + da) * r, y + dy, math.sin(a + da) * r]) + at(y / 12) * (1, 0, 1) for da, dy in ((-w, 0), (0, h), (w, 0), (0, -h))]
        nn = np.array([[math.cos(a + da), 0, math.sin(a + da)] for da in (-w, 0, w, 0)])
        marks.append((np.array(q), nn, np.array([(0, 1, 3), (1, 2, 3)]), np.full((4, 3), 0.27)))
    return dict(Leaves=leaves, Trunk=join(wood, *marks))


def blossom(seed):
    rnd = random.Random(seed)
    turn = rnd.uniform(0, 6.28)
    lobes, limbs = [((0, 10.2, 0), (3.4, 2.7, 3.4))], []
    for i in range(6):  # wide, low clouds
        a, r = turn + i * math.pi / 3 + rnd.uniform(-0.25, 0.25), rnd.uniform(3.0, 4.2)
        y, s = rnd.uniform(8.1, 10.2), rnd.uniform(1.9, 2.6)
        lobes.append(((math.cos(a) * r, y, math.sin(a) * r), (s, s * 0.78, s)))
        if i % 3 != 2:
            limbs.append((3.6 + rnd.uniform(-0.3, 0.6), (math.cos(a) * r * 0.85, y - 0.9, math.sin(a) * r * 0.85), 0.34))
    for i in range(2):
        a = turn + i * 3
        lobes.append(((math.cos(a) * 1.5, 12.1, math.sin(a) * 1.5), (2.3, 1.8, 2.3)))
    leaves = canopy(puffs(lobes, 15, 1.25, rnd), 420, 104, 0.95, PINK, seed, voxel=0.26, rough=0.2)
    return dict(Leaves=leaves, Trunk=trunk(8.2, 0.66, 0.34, limbs, rnd, BARK, lean=1.0)[0])


def pine(seed):
    rnd = random.Random(seed)
    tiers = 5
    parts = []
    lean = np.array([rnd.uniform(-0.3, 0.3), 0, rnd.uniform(-0.3, 0.3)])
    for k in range(tiers):
        t = k / (tiers - 1)
        tips = 10 - k
        radius = 5.4 * (1 - t) ** 0.85 + 1.55 * t
        low, top = 3.3 + 10.2 * t ** 0.94, 3.3 + 10.2 * t ** 0.94 + 4.7 - 0.6 * t
        turn = rnd.uniform(0, 6.28)
        m = tips * 2
        ang = turn + np.arange(m) * 2 * math.pi / m
        out = np.stack([np.cos(ang), 0 * ang, np.sin(ang)], 1)
        long = np.array([rnd.uniform(0.88, 1.12) for _ in range(tips)])
        droop = np.array([rnd.uniform(-0.35, 0.35) for _ in range(tips)])
        tip = np.arange(m) % 2 == 0
        edge_r = np.where(tip, np.repeat(long, 2), 0.74) * radius
        edge_y = np.where(tip, low + np.repeat(droop, 2) - 0.25, low + 0.75)
        c = lean * (t * 1.4)
        ring = lambda r, y: out * np.asarray(r).reshape(-1, 1) + np.stack([0 * ang, y + 0 * ang, 0 * ang], 1) + c
        apex = ring(np.full(m, 0.12), top)
        mid = ring(np.where(tip, 0.56, 0.45) * radius, low + (top - low) * np.where(tip, 0.40, 0.34))  # sweeps in, then out
        edge = ring(edge_r, edge_y)
        under = ring(np.full(m, radius * 0.25), low + 1.5)
        V = np.concatenate([apex, mid, edge, edge, under])
        F = []
        for a, b in ((0, 1), (1, 2), (3, 4)):
            for j in range(m):
                p, q = a * m + j, a * m + (j + 1) % m
                r, s = b * m + j, b * m + (j + 1) % m
                if a == 0:
                    F += [(p, s, r)]
                elif (j % 2 == 0):  # the ridge runs out to each tip
                    F += [(p, s, r), (p, q, s)]
                else:
                    F += [(p, q, r), (q, s, r)]
        F = np.array(F)
        slope = unit(out * 0.8 + np.array([0, 0.62, 0]))
        side = np.stack([-out[:, 2], 0 * ang, out[:, 0]], 1)
        N = np.concatenate([slope, slope, unit(slope + np.array([0, 0.15, 0])), unit(out * 0.35 - np.array([0, 1, 0]))[:], unit(out * 0.2 - np.array([0, 1, 0]))])
        top_c = lambda v: mix(GREEN[0], GREEN[1], v)
        s0 = 0.16 + 0.12 * t
        C = np.concatenate([top_c(np.full(m, 0.9 if k == tiers - 1 else s0)), top_c(np.where(tip, 0.62, 0.42) + 0.16 * t), top_c(np.where(tip, 1.0, 0.55) + 0.1 * t),
                            top_c(np.full(m, 0.12)), top_c(np.full(m, 0.0))])
        parts.append((V, N, F, C))
    return dict(Leaves=join(*parts), Trunk=trunk(6, 0.7, 0.5, [], rnd, BARK, lean=0.1)[0])


# small things ----------------------------------------------------------------------------------------
def bush(seed):
    rnd = random.Random(seed)
    turn = rnd.uniform(0, 6.28)
    lobes = [((0, 1.25, 0), (1.6, 1.4, 1.5))]
    for i in range(4):
        a, s = turn + i * 1.57 + rnd.uniform(-0.3, 0.3), rnd.uniform(0.85, 1.2)
        lobes.append(((math.cos(a) * 1.35, 0.75 + rnd.uniform(0, 0.35), math.sin(a) * 1.2), (s, s * 0.95, s)))
    m = canopy(lobes, 170, 34, 0.52, GREEN, seed, voxel=0.13, rough=0.16, freq=1.4)
    return dict(Leaves=grounded(m))


def grounded(m):
    """Nothing below the soil: flatten it, and drop the faces that end up lying there."""
    V, N, F, C = m
    V = V.copy(); V[:, 1] = np.maximum(V[:, 1], -0.1)
    F = F[~(V[F][:, :, 1] <= -0.0999).all(1)]
    return V, N, F, C


def hedge(seed):
    rnd = random.Random(seed)
    L, H, D, cols = 10.0, 3.0, 2.2, 10
    prof = [(-0.5, 0), (-0.52, 0.33), (-0.5, 0.68), (-0.4, 0.93), (-0.14, 1.03), (0.14, 1.03), (0.4, 0.93), (0.5, 0.68), (0.52, 0.33), (0.5, 0)]
    m = len(prof)
    lump = lambda x, k: sum(math.sin(2 * math.pi * f * x / L + ph + k * q) * a for f, ph, q, a in ((2, 0.4, 1.9, 0.07), (3, 1.7, -2.6, 0.1), (4, 0.9, 2.3, 0.1)))
    V, N, C = [], [], []
    for i in range(cols + 1):  # the pattern repeats every ten studs, so hedges meet without a seam
        x = -L / 2 + L * i / cols
        for k, (z, y) in enumerate(prof):
            out = unit(np.array([0, (y - 0.45) * 0.9, z * 1.25]))
            d = lump(x, k)
            V.append(np.array([x, y * H, z * D]) + out * d * (0.3 if k in (0, m - 1) else 1.2))
            N.append(unit(out + np.array([0, 0.12, 0]))); C.append(0.3 + 0.5 * min(y, 1) ** 1.2 + d * 1.3 + (0.1 if 3 <= k <= m - 4 else 0))
    V, N, C = np.array(V), np.array(N), np.array(C)
    F = []
    for i in range(cols):
        for k in range(m - 1):
            a, b = i * m + k, i * m + k + 1
            F += [(a, b + m, b), (a, a + m, b + m)] if (i + k) % 2 else [(a, a + m, b), (b, a + m, b + m)]
    F = np.array(F)
    if np.sum(face_normals(V, F) * N[F[:, 0]]) < 0:
        F = F[:, ::-1]
    parts = [(V, N, F, mix(*GREEN, C))]
    for s, base in ((-1, 0), (1, cols * m)):
        cap = V[base:base + m]
        f = np.array([(0, k, k + 1) for k in range(1, m - 1)])
        if face_normals(cap, f)[:, 0].sum() * s < 0:
            f = f[:, ::-1]
        parts.append((cap, np.tile([s * 1.0, 0.2, 0], (m, 1)), f, mix(*GREEN, C[base:base + m] * 0.8)))
    for j in range(33):
        i, k = (j * 7) % cols, 1 + (j * 5 + j // 7) % (m - 3)
        t = rnd.uniform(0.2, 0.8)
        p = V[i * m + k] * (1 - t) + V[(i + 1) * m + k + 1] * t
        n = unit(N[i * m + k] + N[i * m + k + 1])
        side = np.array([1.0, 0, 0]); down = unit(np.cross(side, n)); down = down if down[1] < 0 else -down
        s = rnd.uniform(0.75, 1.1)
        q = np.array([p + side * s * 0.6, p - side * s * 0.6, p - down * s * 0.6 + n * 0.04, p + n * s * 0.32 + down * s * 0.95 + side * rnd.uniform(-0.2, 0.2)])
        q[:2] -= n * 0.1
        tri = [(0, 2, 3), (2, 1, 3), (1, 0, 3)]
        if np.dot(np.cross(q[2] - q[0], q[3] - q[0]), n) < 0:
            tri = [(a, c, b) for a, b, c in tri]
        sh = C[i * m + k] + 0.05
        parts.append((q, np.tile(n, (4, 1)), np.array(tri), mix(*GREEN, np.array([sh, sh, sh, sh + 0.2]))))
    return dict(Leaves=join(*parts))


def blades(spots, rnd, ramp, bend):
    """Three-sided blades, so they show from everywhere. spots: (x, z, height, width, lean, direction)"""
    parts = []
    for x, z, h, w, lean, a in spots:
        d = np.array([math.cos(a), 0, math.sin(a)]); s = np.array([-d[2], 0, d[0]])
        base = np.array([x, -0.08, z])
        ring = np.array([d * w * 0.35, s * w * 0.5 - d * w * 0.2, -s * w * 0.5 - d * w * 0.2])
        tip = base + d * lean + np.array([0, h, 0])
        if bend:
            mid = base + d * lean * 0.32 + np.array([0, h * 0.58, 0])
            V = np.concatenate([ring + base, ring * 0.75 + mid, [tip]])
            F = [f for j in range(3) for f in ((j, j + 3, (j + 1) % 3 + 3), (j, (j + 1) % 3 + 3, (j + 1) % 3), (j + 3, 6, (j + 1) % 3 + 3))]
            sh = [0, 0, 0, 0.6, 0.6, 0.6, 1]
        else:
            V, F, sh = np.concatenate([ring + base, [tip]]), [(j, 3, (j + 1) % 3) for j in range(3)], [0.05, 0.05, 0.05, 1]
        F = np.array(F)
        out = V - V.mean(0)
        if np.sum(face_normals(V, F) * (V[F].mean(1) - (base + tip) / 2)) < 0:
            F = F[:, ::-1]
        N = unit(np.array([0, 1.0, 0]) + unit(out * (1, 0, 1)) * 0.45 + d * 0.2)
        parts.append((V, N, F, mix(*ramp, np.array(sh) + rnd.uniform(-0.08, 0.08))))
    return join(*parts)


def grass(seed, tall):
    rnd = random.Random(seed)
    n, spots = (13 if tall else 14), []
    for i in range(n):
        a, r = i * 2.4 + rnd.uniform(-0.3, 0.3), math.sqrt(i / n)
        h = (rnd.uniform(1.9, 2.9) if tall else rnd.uniform(0.75, 1.25)) * (1 - 0.35 * r)
        spots.append((math.cos(a) * r * 0.55, math.sin(a) * r * 0.55, h, 0.2 if tall else 0.24, h * (0.15 + 0.45 * r), a))
    return dict(Leaves=blades(spots, rnd, ((0.42, 0.6, 0.5), (1, 1, 1)), tall))


def flowers(seed):
    rnd = random.Random(seed)
    spots, heads = [], []
    for i in range(16):
        a, r = i * 2.4, math.sqrt((i + 0.5) / 16) * 1.25
        spots.append((math.cos(a) * r, math.sin(a) * r, rnd.uniform(0.6, 0.95), 0.42, 0.3, a + rnd.uniform(-1, 1)))
    for i in range(11):
        a, r = i * 2.4 + 1.1, math.sqrt((i + 0.4) / 11) * 1.2
        c = np.array([math.cos(a) * r, rnd.uniform(0.8, 1.2) * (1.1 - 0.15 * r), math.sin(a) * r])
        up = unit(np.array([math.cos(a) * 0.35 * r, 1, math.sin(a) * 0.35 * r]))
        u = unit(np.cross(up, [1, 0, 0.3])); w = np.cross(up, u)
        R, k = rnd.uniform(0.27, 0.36), 5
        ring = [c + (u * math.cos(2 * math.pi * j / 10) + w * math.sin(2 * math.pi * j / 10)) * R * (1 if j % 2 == 0 else 0.55) + up * (0.1 if j % 2 == 0 else 0.03) for j in range(10)]
        V = np.array([c - up * 0.02] + ring + [c - up * 0.22])
        F = [(0, 1 + (j + 1) % 10, 1 + j) for j in range(10)] + [(11, 1 + j, 1 + (j + 2) % 10) for j in range(0, 10, 2)]
        F = np.array(F)
        if np.dot(face_normals(V, F[:1])[0], up) < 0:
            F = F[:, ::-1]
        C = np.array([(1, 0.72, 0.3)] + [(1, 1, 1) if j % 2 == 0 else (0.86, 0.8, 0.84) for j in range(10)] + [(0.6, 0.6, 0.6)])
        heads.append((V, np.tile(up, (12, 1)), F, C))
    return dict(Leaves=blades(spots, rnd, ((0.36, 0.52, 0.5), (0.95, 1, 0.9)), False), Petals=join(*heads))


def rock(seed):
    import bmesh
    rnd = random.Random(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1)
    V = np.array([(v.co.x, v.co.z, -v.co.y) for v in bm.verts]); F = np.array([[v.index for v in f.verts] for f in bm.faces]); bm.free()
    for _ in range(9):  # chisel planes off a ball
        d = unit(np.array([rnd.gauss(0, 1), rnd.gauss(0.25, 0.7), rnd.gauss(0, 1)])); cut = rnd.uniform(0.6, 0.8)
        V = V - np.maximum(V @ d - cut, 0)[:, None] * d
    V = V * (1.25, 0.85, 0.95) + (0, 0.3, 0)
    V, _, F, _ = grounded((V, V, F, V))
    F = F[V[F][:, :, 1].max(1) > -0.09]
    N = vertex_normals(V, F)
    P = V[F].reshape(-1, 3)  # mostly flat facets with a hint of rounding
    n = unit(np.repeat(unit(face_normals(V, F)), 3, 0) * 0.65 + N[F].reshape(-1, 3) * 0.35)
    return dict(Stone=(P, n, np.arange(len(P)).reshape(-1, 3), mix((0.55, 0.57, 0.64), (1, 1, 1), 0.15 + P[:, 1] * 0.75)))


PLANTS = {  # template name -> (kind, builder)
    "OakA": ("TreeOak", lambda: oak(11)), "OakB": ("TreeOak", lambda: oak(24)), "OakC": ("TreeOak", lambda: oak(37)),
    "BirchA": ("TreeBirch", lambda: birch(5)), "BirchB": ("TreeBirch", lambda: birch(18)), "BirchC": ("TreeBirch", lambda: birch(42)),
    "BlossomA": ("TreeBlossom", lambda: blossom(3)), "BlossomB": ("TreeBlossom", lambda: blossom(16)), "BlossomC": ("TreeBlossom", lambda: blossom(29)),
    "PineA": ("TreePine", lambda: pine(7)), "PineB": ("TreePine", lambda: pine(21)), "PineC": ("TreePine", lambda: pine(33)),
    "BushA": ("Bush", lambda: bush(2)), "BushB": ("Bush", lambda: bush(9)), "BushC": ("Bush", lambda: bush(14)),
    "Hedge": ("Hedge", lambda: hedge(6)), "Flowers": ("Flowers", lambda: flowers(4)),
    "Grass": ("Grass", lambda: grass(8, False)), "TallGrass": ("Grass", lambda: grass(12, True)),
    "RockA": ("Rock", lambda: rock(1)), "RockB": ("Rock", lambda: rock(5)),
}
COLOURS = {  # template name -> part -> colour; anything missing uses the kind's
    "TreeOak": dict(Leaves="#7CC458", Trunk="#8A6244"), "TreeBirch": dict(Leaves="#A3D35F", Trunk="#EFE8DA"),
    "TreeBlossom": dict(Leaves="#FFC3D6", Trunk="#7A5448"), "TreePine": dict(Leaves="#58AD6B", Trunk="#7D573C"),
    "Bush": dict(Leaves="#79C25C"), "Hedge": dict(Leaves="#66B45A"), "Flowers": dict(Leaves="#77BE58", Petals="#FFF4F6"),
    "Grass": dict(Leaves="#9AD465"), "Rock": dict(Stone="#B4B8BE"),
    "OakB": dict(Leaves="#8ACA55"), "OakC": dict(Leaves="#6DBB5A"), "BirchB": dict(Leaves="#B3D65C"), "BirchC": dict(Leaves="#96CE66"),
    "BlossomB": dict(Leaves="#FFB3CC"), "BlossomC": dict(Leaves="#FFD6E2"), "PineB": dict(Leaves="#4FA36A"), "PineC": dict(Leaves="#66B468"),
    "BushB": dict(Leaves="#8BCB5B"), "BushC": dict(Leaves="#69B65C"),
}
