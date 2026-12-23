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
# Crowns are made of small sprays of leaves on real branches, with sky between them. Each spray is three bent leaves
# seen from one side only, and sprays face every way, so a crown looks full from the road and from the air.
GREEN = ((0.36, 0.52, 0.55), (1, 1, 1))
LEAFY = ((0.34, 0.4, 0.42), (1, 1, 1))
BARK = (0.5, 0.45, 0.42)


def foliage(clumps, count, size, seed, flat=0.55, outward=0.62, long=1.0):
    """clumps: (centre, radii). Sprays are shared out by surface; shading is dark inside and below, light on top."""
    rnd = random.Random(seed)
    C = [np.array(c, float) for c, _ in clumps]
    R = [np.array(r, float) for _, r in clumps]
    weight = [r[0] * r[2] + r[0] * r[1] for r in R]
    middle = sum(c * w for c, w in zip(C, weight)) / sum(weight)
    low, high = min(c[1] - r[1] for c, r in zip(C, R)), max(c[1] + r[1] for c, r in zip(C, R))
    V, N, F, K = [], [], [], []
    for i in range(count):
        k = rnd.choices(range(len(C)), weights=weight)[0]
        d = unit(np.array([rnd.gauss(0, 1), rnd.gauss(0.12, 0.8), rnd.gauss(0, 1)]))
        p = C[k] + d * R[k] * rnd.uniform(0.62, 1.04)
        face = unit(d * (1, 0.8, 1) + np.array([0, flat, 0]) + np.array([rnd.gauss(0, 0.35) for _ in range(3)]))
        if rnd.random() > outward:
            face = -face
        u = unit(np.cross(face, [rnd.gauss(0, 1), rnd.gauss(0, 0.3), rnd.gauss(0, 1)])); w = np.cross(face, u)
        s, turn = size * rnd.uniform(0.75, 1.3), rnd.uniform(0, 6.28)
        soft = unit(unit(p - middle) * 0.75 + d * 0.45 + np.array([0, 0.35, 0]))
        inner = np.clip(np.linalg.norm((p - C[k]) / R[k]), 0, 1)
        shade = np.clip(0.18 + 0.34 * (d[1] * 0.5 + 0.5) + 0.36 * (p[1] - low) / (high - low) + 0.2 * (inner - 0.62) / 0.4 + rnd.uniform(-0.1, 0.12), 0, 1)
        base = len(V)
        V.append(p); N.append(soft); K.append(shade * 0.7)
        for j in range(3):
            a = turn + j * 2.094 + rnd.uniform(-0.3, 0.3)
            e = u * math.cos(a) + w * math.sin(a); side = -u * math.sin(a) + w * math.cos(a)
            reach = s * rnd.uniform(0.85, 1.15) * long
            mid, tip = p + e * reach * 0.5, p + e * reach + np.array([0, -0.22 * s, 0])
            o = len(V)
            V += [mid + side * s * 0.4, tip, mid - side * s * 0.4]
            N += [unit(soft + side * 0.3), soft, unit(soft - side * 0.3)]
            K += [shade * 0.9, min(1, shade + 0.14), shade * 0.9]
            for t in ((base, o, o + 1), (base, o + 1, o + 2)):
                q = [V[x] for x in t]
                F.append(t if np.dot(np.cross(q[1] - q[0], q[2] - q[0]), face) > 0 else (t[0], t[2], t[1]))
    return np.array(V), np.array(N), np.array(F), mix(*LEAFY, np.array(K))


def timber(height, r0, r1, limbs, rnd, shade, lean=0.5, sides=7, bend=None):
    end = np.array([rnd.uniform(-1, 1) * lean, height, rnd.uniform(-1, 1) * lean])
    mid = np.array([rnd.uniform(-1, 1), 0, rnd.uniform(-1, 1)]) * lean * 0.6
    at = lambda t: end * t + mid * math.sin(math.pi * t)
    levels = [0, 0.05, 0.3, 0.6, 0.85, 1]
    colour = lambda p: mix(shade, (1, 1, 1), 0.2 + 0.7 * np.clip(p[1] / height, 0, 1))
    parts = [tube([at(t) for t in levels], [r0 * 1.45, r0, r0 * 0.86, (r0 + r1) * 0.45, r1 * 1.3, r1 * 0.6], sides, colour, 0.1, 0.12)]
    for h, tip, r in limbs:
        a = at(h / height)
        parts.append(tube(path(a, tip, 3, -0.04 * np.linalg.norm(np.array(tip) - a), rnd, 0.25), [r, r * 0.7, r * 0.25], 4, lambda p: mix(shade, (1, 1, 1), 0.4)))
    return join(*parts), at


def oak(seed):
    """Broad and open: heavy limbs that fork low and carry separate clouds of leaves."""
    rnd = random.Random(seed)
    turn, clumps, limbs = rnd.uniform(0, 6.28), [((0, 19.5, 0), (5.2, 3.2, 5.2))], []
    for i in range(6):
        a, r = turn + i * 1.047 + rnd.uniform(-0.3, 0.3), rnd.uniform(6.6, 9.4)
        y, s = rnd.uniform(12.2, 16.4), rnd.uniform(3.6, 4.8)
        c = (math.cos(a) * r, y, math.sin(a) * r)
        clumps.append((c, (s, s * 0.52, s)))
        limbs.append((rnd.uniform(5.4, 7.6), (c[0] * 0.86, y - 0.4, c[2] * 0.86), 0.55))
    for i in range(3):
        a, r = turn + 0.5 + i * 2.1, rnd.uniform(3.4, 5)
        c = (math.cos(a) * r, rnd.uniform(18, 20.4), math.sin(a) * r)
        clumps.append((c, (3.9, 2.3, 3.9))); limbs.append((10.4, (c[0] * 0.8, c[1] - 0.6, c[2] * 0.8), 0.4))
    wood, _ = timber(19, 1.0, 0.45, limbs, rnd, BARK, lean=1.4)
    return dict(Leaves=foliage(clumps, 460, 1.28, seed), Trunk=wood)


def pine(seed):
    """Tall southern pine: a long bare trunk, then ragged shelves of needles."""
    rnd = random.Random(seed)
    top = rnd.uniform(35, 41)
    clumps, limbs, a = [((0, top, 0), (2.2, 2.4, 2.2))], [], rnd.uniform(0, 6.28)
    for i in range(10):
        t = i / 9
        y = top * (0.47 + 0.48 * t) + rnd.uniform(-0.6, 0.6)
        a += 2.4 + rnd.uniform(-0.4, 0.4)
        r = (6.6 * math.sin(math.pi * min(1, 0.32 + t * 0.62)) + 0.8) * rnd.uniform(0.75, 1.15)
        c = (math.cos(a) * r, y + 1, math.sin(a) * r)
        s = 4.6 - t * 1.6
        clumps.append(((c[0] * 0.8, c[1], c[2] * 0.8), (s, s * 0.55, s))); limbs.append((y - 0.6, (c[0] * 0.95, y + 0.8, c[2] * 0.95), 0.26))
    wood, _ = timber(top, 0.68, 0.28, limbs, rnd, BARK, lean=1.1, sides=6)
    return dict(Leaves=foliage(clumps, 330, 1.7, seed, flat=0.8, outward=0.6, long=1.2), Trunk=wood)


def birch(seed):
    rnd = random.Random(seed)
    clumps, limbs, a = [((0, 20.4, 0), (2.4, 2.6, 2.4))], [], rnd.uniform(0, 6.28)
    for i in range(7):
        t = i / 6
        a += 2.4
        r, y = 4.0 * (1 - t * 0.6), 9.4 + t * 9.4
        c = (math.cos(a) * r, y, math.sin(a) * r)
        s = 2.9 - t * 0.7
        clumps.append((c, (s, s * 0.8, s))); limbs.append((y - 2.8, (c[0] * 0.85, y, c[2] * 0.85), 0.22))
    wood, _ = timber(20, 0.55, 0.22, limbs, rnd, (0.62, 0.62, 0.64), lean=1.0, sides=6)
    return dict(Leaves=foliage(clumps, 230, 1.2, seed, flat=0.3), Trunk=wood)


def maple(seed):
    """Round street tree."""
    rnd = random.Random(seed)
    turn, clumps, limbs = rnd.uniform(0, 6.28), [((0, 15.6, 0), (4.0, 3.6, 4.0))], []
    for i in range(6):
        a, r = turn + i * 1.047 + rnd.uniform(-0.2, 0.2), rnd.uniform(3.6, 4.6)
        y = 10.4 + (i % 2) * 2.4 + rnd.uniform(-0.4, 0.4)
        c = (math.cos(a) * r, y, math.sin(a) * r)
        clumps.append((c, (3.1, 2.5, 3.1))); limbs.append((6 + (i % 2) * 1.4, (c[0] * 0.8, y - 0.3, c[2] * 0.8), 0.3))
    wood, _ = timber(14.5, 0.6, 0.3, limbs, rnd, BARK, lean=0.6, sides=6)
    return dict(Leaves=foliage(clumps, 460, 0.92, seed, flat=0.35), Trunk=wood)


def spruce(seed):
    """Dense cone of drooping boughs."""
    rnd = random.Random(seed)
    top, V, N, F, K = 25.0, [], [], [], []
    turn = 0.0
    for k in range(9):
        t = k / 8
        y, r, n = 3.0 + 18.8 * t ** 0.93, 6.4 * (1 - t) ** 0.86 + 1.1, 9 - k // 2
        turn += 0.5
        for j in range(n):
            a = turn + j * 2 * math.pi / n + rnd.uniform(-0.14, 0.14)
            e = np.array([math.cos(a), 0, math.sin(a)]); side = np.array([-e[2], 0, e[0]])
            reach, w = r * rnd.uniform(0.82, 1.15), 0.52 * (r * 6.28 / n)
            root, tip = np.array([0, y + 2.6 - t * 0.7, 0]) + e * 0.2, e * reach + np.array([0, y - rnd.uniform(0.2, 0.9), 0])
            mid = root * 0.42 + tip * 0.58 + np.array([0, -0.15, 0])
            o = len(V)
            V += [root, mid + side * w - (0, 0.45, 0), tip, mid - side * w - (0, 0.45, 0), mid + (0, 0.35, 0), mid - (0, 1.0, 0)]
            up = unit(e * 0.75 + np.array([0, 0.75, 0]))
            N += [up, unit(up + side * 0.5), up, unit(up - side * 0.5), up, unit(e * 0.3 - np.array([0, 1, 0]))]
            s = rnd.uniform(-0.08, 0.1) + 0.12 * t
            K += [0.12 + s, 0.42 + s, 0.95 + s, 0.42 + s, 0.6 + s, 0.0]
            for q in ((o, o + 4, o + 1), (o + 4, o + 2, o + 1), (o, o + 3, o + 4), (o + 4, o + 3, o + 2), (o + 5, o + 1, o + 2), (o + 5, o + 2, o + 3)):
                A = [V[x] for x in q]
                want = up if o + 5 not in q else -up
                F.append(q if np.dot(np.cross(A[1] - A[0], A[2] - A[0]), want) > 0 else (q[0], q[2], q[1]))
    o = len(V)
    for j in range(5):
        a = j * 1.2566
        V.append(np.array([math.cos(a) * 0.7, top - 3.4, math.sin(a) * 0.7])); N.append(unit(np.array([math.cos(a), 0.5, math.sin(a)]))); K.append(0.5)
    V.append(np.array([0, top, 0])); N.append(np.array([0, 1.0, 0])); K.append(1)
    F += [(o + j, o + 5, o + (j + 1) % 5) for j in range(5)]
    wood, _ = timber(12, 0.75, 0.4, [], rnd, BARK, lean=0.1, sides=6)
    return dict(Leaves=(np.array(V), np.array(N), np.array(F), mix(*LEAFY, np.clip(np.array(K), 0, 1))), Trunk=wood)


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
    "PineA": ("TreePine", lambda: pine(7)), "PineB": ("TreePine", lambda: pine(21)), "PineC": ("TreePine", lambda: pine(33)),
    "BirchA": ("TreeBirch", lambda: birch(5)), "BirchB": ("TreeBirch", lambda: birch(18)),
    "MapleA": ("TreeMaple", lambda: maple(3)), "MapleB": ("TreeMaple", lambda: maple(16)),
    "SpruceA": ("TreeSpruce", lambda: spruce(4)), "SpruceB": ("TreeSpruce", lambda: spruce(19)),
    "BushA": ("Bush", lambda: bush(2)), "BushB": ("Bush", lambda: bush(9)), "BushC": ("Bush", lambda: bush(14)),
    "Hedge": ("Hedge", lambda: hedge(6)), "Flowers": ("Flowers", lambda: flowers(4)),
    "Grass": ("Grass", lambda: grass(8, False)), "TallGrass": ("Grass", lambda: grass(12, True)),
    "RockA": ("Rock", lambda: rock(1)), "RockB": ("Rock", lambda: rock(5)),
}
COLOURS = {  # template name -> part -> colour; anything missing uses the kind's. Dull, natural greens.
    "TreeOak": dict(Leaves="#7E9A5C", Trunk="#7A6654"), "TreePine": dict(Leaves="#6F9068", Trunk="#8A6A54"),
    "TreeBirch": dict(Leaves="#A3AE62", Trunk="#D9D3C6"), "TreeMaple": dict(Leaves="#B9824A", Trunk="#6E5C4E"),
    "TreeSpruce": dict(Leaves="#5F8468", Trunk="#6B5444"),
    "Bush": dict(Leaves="#5F8052"), "Hedge": dict(Leaves="#557A4E"), "Flowers": dict(Leaves="#6F9A58", Petals="#FFF4F6"),
    "Grass": dict(Leaves="#8E9C62"), "Rock": dict(Stone="#A3A39E"),
    "OakB": dict(Leaves="#8B9E5A"), "OakC": dict(Leaves="#73925C"), "BirchB": dict(Leaves="#B5AE5E"), "MapleB": dict(Leaves="#A86A3E"),
    "PineB": dict(Leaves="#64885F"), "PineC": dict(Leaves="#7A966A"), "BushB": dict(Leaves="#6B8955"), "BushC": dict(Leaves="#56774F"),
}
