"""World 3, the Sandfall: its camels, the sleeping stone heads, and the small things people carry, dig with and look for.

    python3 tools/bake/sandfall_things.py [name ...]      then: tools/dev.sh pack name ...

Colours, stone and earth come from sandfall_props.py. An animal is a body, a head and a tail that meet at the marks "neck" and "tail"; it
looks to -z. Its shape is one skin over many soft masses, its coat locks of hair laid along that skin."""
import sys

import numpy as np

import isles_buildings as ib
from common_props import blend, box_uv, cloud, ease, facet, laid_rope, lash, rubble as found_stone, seat_stone, surface, timber, worn
from isles_buildings import PI, At, basket, build, jar, sheet, tone
from isles_props import limb, soft
from kit import C, TAU, V, Model, Part, box, curve, cylinder, extrude, hexcol, icosphere, lathe, norm, patch, rod, rot, smooth_normals, sphere, tube
from sandfall_props import CARVED, EARTH, WEAVE, S, ashlar, carve, mud, weathered

FLAME = (1.0, 0.55, 0.24)
INK = V(0.014, 0.011, 0.010)


def ball(P, c, r):
    """distance to a round mass, r its three half sizes; near enough to melt into others"""
    q = (P - V(*c)) / V(*r)
    k = np.linalg.norm(q, axis=1)
    return (k - 1) * min(r) * np.clip(k, 0.6, 1.4)


def both(P):
    """one side of an animal is enough: the other is its mirror"""
    return np.column_stack([np.abs(P[:, 0]), P[:, 1:]])


def grad(f, P, e=2e-3):
    return norm(np.stack([f(P + np.eye(3)[k] * e) - f(P - np.eye(3)[k] * e) for k in range(3)], 1))


def locks(m, f, spots, paint, flow, rng, long=0.14, wide=0.05, lift=0.35, sway=0.0, by=0.14, kind="cloth"):
    """locks of hair on the skin f = 0. spots: points near it; flow: where they lie to, one direction or a function of positions"""
    P = np.asarray(spots, float)
    for _ in range(5):
        P = P - grad(f, P) * f(P)[:, None] * 0.9
    n = len(P)
    N = grad(f, P)
    F = np.broadcast_to(flow(P) if callable(flow) else np.asarray(flow, float), P.shape)
    F = norm(F - N * (F * N).sum(1, keepdims=True) + 1e-9)
    F = norm(F + np.cross(N, F) * rng.normal(0, 0.18, (n, 1)))
    side = np.cross(N, F)
    l, w = long * rng.uniform(0.7, 1.25, (n, 1)), wide * rng.uniform(0.75, 1.25, (n, 1))
    rows = []
    for t, ww, up in ((0.0, 0.5, -0.3), (0.35, 1.0, 0.35), (0.72, 0.66, 0.7), (1.0, 0.05, 0.8)):
        c = P + F * l * t + N * (up * w * 0.55 + lift * l * t * t * 0.5)
        rows.append(np.stack([c - side * w * ww / 2 - N * w * 0.22 * ww, c + N * w * 0.2 * ww, c + side * w * ww / 2 - N * w * 0.22 * ww], 1))
    pos = np.stack(rows, 1).reshape(-1, 3)
    one = np.array([(r * 3 + a, r * 3 + a + 1, r * 3 + a + 4, r * 3 + a, r * 3 + a + 4, r * 3 + a + 3) for r in range(3) for a in range(2)]).reshape(-1, 3)
    p = Part(pos, pos * 0, np.stack([pos[:, 0] * 0.3, pos[:, 1]], 1), (one[None] + np.arange(n)[:, None, None] * 12).reshape(-1, 3))
    p = smooth_normals(p)
    out = np.repeat(N, 12, 0)
    if (p.nrm * out).sum() < 0:
        p.invert()
    p.nrm = norm(p.nrm + out * 1.1)
    m.add(p, kind, np.clip(np.repeat(paint(P) * rng.uniform(1 - by, 1 + by, (n, 1)), 12, 0), 0.02, 0.8), sway=sway)


def scatter(rng, n, lo, hi):
    return rng.uniform(lo, hi, (n, 3))


def drape(f, middle, turns, z, off=0.02, far=1.2):
    """points where a cloth touches the body: rays go out from the axis at `middle`, by angle from straight up, at each z"""
    a, z = np.broadcast_arrays(turns, z)
    d = np.stack([np.sin(a), np.cos(a), 0 * a], -1).reshape(-1, 3)
    o = np.stack([0 * a + middle[0], 0 * a + middle[1], z], -1).reshape(-1, 3)
    r = np.linspace(far, 0.05, 70)
    D = np.stack([f(o + d * k) for k in r], 1) - off
    i = np.maximum(1, np.argmax(D < 0, axis=1))
    j = np.arange(len(i))
    a0, a1 = D[j, i - 1], D[j, i]
    k = r[i - 1] + (r[i] - r[i - 1]) * np.clip(a0 / np.where(a0 == a1, 1, a0 - a1), 0, 1)
    return (o + d * k[:, None]).reshape(*a.shape, 3)


def tassel(m, p, color, long=0.12, r=0.018, seed=0, sway=0.05):
    """a knot and a skirt of wool, hanging"""
    q = V(*p)
    m.add(sphere(r * 0.95, 7, 5).at(q - V(0, r * 0.8, 0)), "cloth", color, sway=sway * 0.4)
    m.add(facet(lathe([(r * 0.55, -r * 1.4), (r * 1.15, -long * 0.6), (r * 1.4, -long), (0, -long * 0.92)][::-1], 10, 1.0), 5, seed).at(q), "cloth", color * 0.9, sway=sway)


# ---------------------------------------------------------------- the camels


NECK = 0.158                                             # radius of the ball where neck and head meet


def coat(shaggy=None):
    """dry-grass brown, paler below, darker where the winter wool is still on. shaggy(p): 0..1"""
    def paint(p):
        c = np.tile(S.coat, (len(p), 1)) * (1 + 0.12 * cloud(p, 2.0, 3) + 0.07 * cloud(p * [1, 0.35, 1], 9, 5))[:, None]
        k = np.clip((shaggy(p) if shaggy else 0 * p[:, 0]) * (0.85 + 0.35 * cloud(p, 3.5, 8)), 0, 1)
        return blend(c, S.coat_dark, k * 0.9)
    return paint


def neck_line(root, J):
    """down from the chest and up again: the bow of a camel's neck"""
    a, b = V(*root), V(*J)
    d = b - a
    return [a, a + V(d[0] * 0.2, -0.14, d[2] * 0.42), a + V(d[0] * 0.5, d[1] * 0.18, d[2] * 0.80), a + V(d[0] * 0.8, d[1] * 0.58, d[2] * 0.98), b]


def toes(m, x, z, yaw=0.0, y=0.0, r=0.135):
    """a wide soft foot with two nails"""
    p = lathe([(0, 0), (r * 0.94, 0), (r, 0.025), (r * 0.9, 0.06), (r * 0.55, 0.095), (0, 0.11)], 16, 1).scale(0.92, 1, 1.12)
    p.bend(lambda q: q - np.stack([0 * q[:, 0], 0 * q[:, 0], 0.03 * np.exp(-(q[:, 0] / 0.02) ** 2) * np.sign(q[:, 2]) * (q[:, 2] < -0.05)], 1))
    m.add(p.rot_y(yaw).move(x, y, z), "cloth", S.coat * 0.72)
    for k in (-1, 1):
        q = sphere(0.032, 8, 6).scale(1.0, 0.75, 0.9).move(k * 0.055, 0.045, -r * 0.98)
        m.add(q.rot_y(yaw).move(x, y, z), "paint", S.hair, wear=0.4)


def saddle_rug(m, f, y, z, rng, reach=2.05, wide=(0.17, 0.36), phase=0.1):
    """a woven rug laid between the humps, with a fringe where it ends"""
    u, v = np.linspace(0, 1, 9), np.linspace(-1, 1, 33)
    half = wide[0] + (wide[1] - wide[0]) * ease(0.25, 0.75, np.abs(v))
    turns = np.repeat(v[:, None] * reach, 9, 1)
    P = drape(f, (0, y), turns, z + (u[None] * 2 - 1) * half[:, None], 0.028)
    for _ in range(2):                                   # wool spans the hollows
        P[1:-1] = P[1:-1] * 0.5 + (P[:-2] + P[2:]) * 0.25
    along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P[:, 4], axis=0), axis=1))])
    uv = np.stack([np.repeat(u[None], len(v), 0), np.repeat(along[:, None] / 0.62, 9, 1)], -1)
    p = smooth_normals(sheet(P, lambda q: q - [0, y, 0], uv))
    m.add(p, WEAVE, S.madder, wear=0.45, glow=np.repeat(along / along[-1], 9)[:p.count] if p.count == P.shape[0] * 9 else 0.5, phase=phase)
    for e in (P[:, 0], P[:, -1], P[0], P[-1]):
        m.add(tube(e, 0.013, 5), "cloth", S.indigo)
    for e, s in ((P[0], -1), (P[-1], 1)):
        for i in range(9):
            tassel(m, e[i] + V(s * 0.012, 0, 0), (S.madder, S.cream, S.indigo)[i % 3], 0.13, 0.017, i)
    return P


def _down(f, x, z, high):
    """the point of the skin one lands on, coming down at x, z"""
    y = np.linspace(high, 0, 400)
    return V(x, y[np.argmax(f(np.stack([0 * y + x, y, 0 * y + z], 1)) < 0)], z)


def sparrow(m, at, yaw):
    """a desert sparrow who has heard all his opinions"""
    put = lambda q: q.rot_y(yaw).at(at)
    sand, wing = S.sand * 0.8, S.coat_dark
    m.add(put(sphere(0.045, 12, 9).scale(0.92, 0.95, 1.35).rot_x(0.45).move(0, 0.062, 0)), "cloth", lambda q: blend(np.tile(S.cream, (len(q), 1)), sand, ease(at[1] + 0.05, at[1] + 0.07, q[:, 1])))
    m.add(put(sphere(0.031, 12, 9).move(0, 0.118, -0.034)), "cloth", sand)
    m.add(put(lathe([(0, 0), (0.0085, 0), (0, 0.022)], 7).rot_x(-PI / 2).move(0, 0.116, -0.062)), "paint", INK * 2)
    m.add(put(patch(2, 3, lambda u, v: ((u - 0.5) * (0.020 + 0.018 * v), 0.050 - 0.030 * v, 0.045 + 0.085 * v), thick=0.004)), "cloth", wing)
    for k in (-1, 1):
        m.add(put(sphere(0.034, 9, 6).scale(0.32, 0.72, 1.35).rot_x(0.50).move(k * 0.038, 0.066, 0.012)), "cloth", wing)
        m.add(put(sphere(0.0048, 6, 5).move(k * 0.026, 0.124, -0.047)), "paint", INK)
        m.add(put(rod((k * 0.014, -0.02, 0), (k * 0.014, 0.03, -0.004), 0.0025, 4)), "paint", INK * 3)


def baggage(m, rng):
    """what the desert is crossed with: two woven bags, a rolled felt, a kettle"""
    for k in (-1, 1):
        lean = lambda q: q.rot_z(k * 0.13).move(k * 0.53, 1.21, 0.05)
        q = icosphere(3)
        q.pos = np.sign(q.pos) * np.abs(q.pos) ** 0.62 * [0.125, 0.225, 0.27]
        q.pos[:, 0] *= 1 - 0.35 * ease(-0.05, 0.24, q.pos[:, 1])
        q = smooth_normals(q)
        m.add(lean(worn(q, 0.02, 4, 3 + k)), "cloth", S.hair_light * 1.15)
        flap = patch(8, 8, lambda u, v: ((0.06 + 0.115 * np.sin(np.clip(v * 1.25, 0, 1) * PI / 2)) * k, 0.225 + 0.02 * np.sin(v * PI) - 0.30 * v ** 1.5, (u - 0.5) * 0.50 * k * -1), thick=0.008)
        flap.uv = np.tile(np.stack(np.meshgrid(np.linspace(0, 1, 9), np.linspace(0, 0.75, 9)), -1).reshape(-1, 2), (2, 1))
        m.add(lean(flap), WEAVE, S.indigo, wear=0.4, glow=0.5, phase=0.5)
        for i in range(5):
            c = lean(Part([(k * 0.182, -0.075, (i - 2) * 0.115)], [(0, 1, 0)], [(0, 0)])).pos[0]
            tassel(m, c, (S.madder, S.ochre)[i % 2], 0.085, 0.014, i, 0.05)
        m.add(tube(curve([(k * 0.44, 1.42, 0.05), (k * 0.33, 1.60, 0.055), (k * 0.12, 1.735, 0.06), (0, 1.755, 0.06)], 4), 0.022, 6, oval=(0.5, 1)), "cloth", S.hair_light)
    roll = [(x, 1.80 - 0.32 * x * x, 0.06) for x in np.linspace(-0.46, 0.46, 11)]
    m.add(tube(roll, lambda t: 0.105 + 0.006 * np.sin(t * 40), 14, oval=(0.92, 1)), "cloth", lambda p: np.where(np.abs(np.abs(p[:, :1]) - 0.36) < 0.035, S.madder, S.cream * 0.85))
    for k in (-1, 1):
        for i in range(3):
            m.add(tube([V(k * 0.462, roll[-1][1], 0.06) + V(0, np.cos(a), np.sin(a)) * (0.03 + 0.026 * i) for a in np.linspace(0, TAU, 13)[:-1]], 0.007, 4, closed=True), "cloth", S.cream * 0.5)
        m.add(lash((k * 0.22, roll[5][1] - 0.012, 0.06), (1, 0, 0), 0.112, 3, 0.011, 12), "rope", C.cord)
    c = V(-0.50, 1.50, 0.33)
    m.add(lathe([(0, -0.10), (0.060, -0.10), (0.088, -0.07), (0.092, -0.03), (0.065, 0.02), (0.040, 0.035), (0.044, 0.045), (0, 0.062)], 16, 0.9).at(c), "metal", hexcol(0x8F6650), wear=0.7)
    m.add(tube(curve([c + V(0, -0.05, 0.08), c + V(0, -0.02, 0.13), c + V(0, 0.03, 0.145)], 4), [0.016, 0.014, 0.012, 0.012, 0.011, 0.010, 0.010, 0.009, 0.009], 7), "metal", hexcol(0x8F6650), wear=0.7)
    m.add(tube(curve([c + V(0, 0.01, -0.075), c + V(0, 0.10, -0.05), c + V(0, 0.10, 0.05), c + V(0, 0.01, 0.075)], 4), 0.006, 5), "metal", S.iron, wear=0.6)
    m.add(tube(curve([c + V(0, 0.09, 0), c + V(0.06, 0.16, -0.10), c + V(0.14, 0.24, -0.20)], 4), 0.008, 5), "rope", C.cord)


def camel(name="camel", laden=True):
    """the lead camel on his feet: 2.1 m to the humps, one of which has given up a little"""
    m, rng = Model(name), np.random.default_rng(201)
    J = V(0, 2.02, -1.66)
    line = neck_line((0, 1.36, -0.80), J)
    def f(P):
        X = both(P)
        d = limb(P * [1.10, 1, 1], [(0, 1.34, -0.62), (0, 1.27, -0.10), (0, 1.40, 0.60)], [0.40, 0.44, 0.33])
        d = soft(d, limb(P * [1.05, 1, 1], [(0, 1.60, -0.36), (0, 1.86, -0.34), (0, 2.03, -0.29)], [0.27, 0.19, 0.09]), 0.14)
        d = soft(d, limb(P * [1.05, 1, 1], [(0, 1.60, 0.44), (0.02, 1.88, 0.45), (0.14, 1.98, 0.47), (0.24, 1.88, 0.48)], [0.27, 0.17, 0.10, 0.07]), 0.13)
        d = soft(d, limb(P, line, [0.31, 0.245, 0.205, 0.175, NECK * 0.98]), 0.14)
        d = soft(d, limb(X, [(0.22, 1.22, -0.60), (0.235, 0.74, -0.63)], [0.20, 0.115]), 0.10)
        d = soft(d, limb(X, [(0.235, 0.74, -0.63), (0.23, 0.40, -0.60), (0.23, 0.08, -0.62)], [0.105, 0.066, 0.075]), 0.05)
        d = soft(d, limb(X * [1.15, 1, 1], [(0.17, 1.36, 0.66), (0.21, 0.98, 0.54)], [0.27, 0.15]), 0.10)
        d = soft(d, limb(X, [(0.205, 0.98, 0.54), (0.205, 0.64, 0.82), (0.205, 0.36, 0.79), (0.21, 0.08, 0.74)], [0.145, 0.078, 0.060, 0.072]), 0.06)
        return d
    wool = lambda p: np.maximum.reduce([ease(1.72, 1.95, p[:, 1]) * (p[:, 2] > -0.8), ease(-0.85, -1.05, p[:, 2]) * ease(1.55, 1.15, p[:, 1] + 0.35 * (p[:, 2] + 1.5)) , ease(0.95, 0.75, p[:, 1]) * ease(0.55, 0.7, p[:, 1])])
    paint = coat(wool)
    p = surface(f, (-0.62, -0.04, -2.0), (0.62, 2.25, 1.15), 0.062)
    m.add(p, "cloth", paint(p.pos))
    for x in (-0.23, 0.23):
        toes(m, x, -0.64)
        toes(m, x * 0.91, 0.70)
    down = lambda q: V(0, -1, 0.15)
    locks(m, f, scatter(rng, 60, (-0.12, 1.75, -0.45), (0.12, 2.1, -0.18)), paint, V(0.1, -1, 0.1), rng, 0.20, 0.080, 0.10)
    locks(m, f, scatter(rng, 60, (-0.1, 1.75, 0.32), (0.28, 2.0, 0.6)), paint, V(0.5, -1, 0), rng, 0.20, 0.080, 0.10)
    locks(m, f, np.array([line[1] + (line[4] - line[1]) * t + V(x, -0.12, -0.05) for t, x in zip(rng.uniform(0, 0.9, 90), rng.uniform(-0.1, 0.1, 90))]), paint, down, rng, 0.24, 0.065, 0.2, 0.03)
    locks(m, f, np.array([line[1] + (line[4] - line[1]) * t + V(x, 0.02, -0.30) for t, x in zip(rng.uniform(0, 0.93, 70), rng.uniform(-0.11, 0.11, 70))]), paint, down, rng, 0.22, 0.055, 0.12, 0.02)
    for s in (-1, 1):
        locks(m, f, scatter(rng, 50, (s * 0.24 - 0.14, 0.74, -0.78), (s * 0.24 + 0.14, 1.12, -0.45)), paint, down, rng, 0.20, 0.06, 0.25, 0.02)
    if laden:
        saddle_rug(m, f, 1.30, 0.05, rng)
        baggage(m, rng)
    m.solid_hull([(x, y, z) for x in (-0.36, 0.36) for y in (0.9, 1.7) for z in (-1.0, 1.0)])
    for x in (-0.23, 0.23):
        for z in (-0.62, 0.72):
            m.solid_cylinder((x, 0, z), 0.12, 1.0)
    m.mark("neck", J)
    m.mark("tail", (0, 1.55, 0.98))
    m.mark("back", (0, 1.76, 0.06))
    m.mark("bell", (0, 0.80, -1.42))
    return m.save(rays=36, far=0.9)


def camel_young():
    """one who carries nothing yet and walks last: only seen as a giant from Celadon Valley, whose passer.gd makes him small and his humps low"""
    return camel("camel_young", False)


def camel_lying():
    """the same camel, folded up like a table, and not getting up for just anyone"""
    m, rng = Model("camel_lying"), np.random.default_rng(202)
    J = V(0.03, 1.40, -1.56)
    line = neck_line((0, 0.74, -0.74), J)
    def f(P):
        X = both(P)
        d = limb(P * [1.02, 1, 1], [(0, 0.60, -0.60), (0, 0.55, -0.05), (0, 0.62, 0.60)], [0.40, 0.47, 0.40])
        d = soft(d, limb(P * [1.05, 1, 1], [(0, 0.90, -0.36), (0, 1.17, -0.34), (0, 1.35, -0.29)], [0.28, 0.19, 0.09]), 0.14)
        d = soft(d, limb(P * [1.05, 1, 1], [(0, 0.90, 0.44), (0.02, 1.18, 0.45), (0.14, 1.28, 0.47), (0.25, 1.17, 0.48)], [0.28, 0.17, 0.10, 0.07]), 0.13)
        d = soft(d, limb(P, line, [0.31, 0.245, 0.205, 0.175, NECK * 0.98]), 0.14)
        d = soft(d, limb(X, [(0.27, 0.46, -0.55), (0.33, 0.17, -0.98)], [0.20, 0.125]), 0.09)          # the elbows, the knees set down
        d = soft(d, limb(X, [(0.33, 0.13, -0.98), (0.36, 0.08, -0.42)], [0.115, 0.075]), 0.05)
        d = soft(d, limb(X, [(0.27, 0.56, 0.62), (0.44, 0.34, 0.22)], [0.30, 0.185]), 0.10)
        d = soft(d, limb(X, [(0.44, 0.32, 0.22), (0.44, 0.10, 0.82)], [0.16, 0.085]), 0.06)
        d = soft(d, limb(X, [(0.45, 0.09, 0.82), (0.47, 0.075, 0.34)], [0.08, 0.07]), 0.04)
        return np.maximum(d, -0.02 - P[:, 1])
    wool = lambda p: np.maximum.reduce([ease(1.02, 1.28, p[:, 1]) * (p[:, 2] > -0.8), ease(-0.85, -1.05, p[:, 2]) * ease(0.95, 0.5, p[:, 1] + 0.35 * (p[:, 2] + 1.5)), ease(0.34, 0.2, p[:, 1]) * ease(-0.6, -0.8, p[:, 2])])
    paint = coat(wool)
    p = surface(f, (-0.72, -0.10, -1.9), (0.72, 1.55, 1.15), 0.062)
    m.add(p, "cloth", paint(p.pos))
    for s in (-1, 1):
        toes(m, s * 0.47, 0.24)
        toes(m, s * 0.36, -0.40, PI)
    down = V(0, -1, 0.15)
    locks(m, f, scatter(rng, 60, (-0.12, 1.06, -0.45), (0.12, 1.4, -0.18)), paint, V(0.1, -1, 0.1), rng, 0.20, 0.080, 0.10)
    locks(m, f, scatter(rng, 60, (-0.1, 1.06, 0.32), (0.28, 1.3, 0.6)), paint, V(0.5, -1, 0), rng, 0.20, 0.080, 0.10)
    locks(m, f, np.array([line[1] + (line[4] - line[1]) * t + V(x, -0.12, -0.05) for t, x in zip(rng.uniform(0, 0.9, 90), rng.uniform(-0.1, 0.1, 90))]), paint, down, rng, 0.24, 0.065, 0.2, 0.03)
    locks(m, f, np.array([line[1] + (line[4] - line[1]) * t + V(x, 0.02, -0.30) for t, x in zip(rng.uniform(0, 0.93, 70), rng.uniform(-0.11, 0.11, 70))]), paint, down, rng, 0.22, 0.055, 0.12, 0.02)
    saddle_rug(m, f, 0.58, 0.05, rng, 1.55)
    sparrow(m, _down(f, 0.10, 0.45, 1.6), 2.3)
    m.solid_hull([(x, y, z) for x in (-0.5, 0.5) for y in (0, 0.55) for z in (-1.05, 1.0)] + [(x, 1.0, z) for x in (-0.25, 0.25) for z in (-0.6, 0.7)])
    m.solid_hull([(x, y, z) for x in (-0.18, 0.18) for y, z in ((0.5, -1.0), (0.5, -1.55), (1.35, -1.35), (1.35, -1.75))])
    m.mark("neck", J, -0.10)
    m.mark("tail", (0, 0.78, 0.97))
    m.mark("back", (0, 1.05, 0.06))
    m.mark("bell", (0, 0.10, -1.45))
    return m.save(rays=36, far=0.9)


def camel_head():
    """origin in the neck joint. Chin up, eyes half shut, an underlip that says what he thinks of it"""
    m, rng = Model("camel_head"), np.random.default_rng(203)
    up = rot((1, 0, 0), 0.16)
    def g(P):
        X = both(P)
        d = soft(ball(P, (0, 0.05, -0.07), (0.150, 0.150, 0.175)), limb(P * [1.0, 1, 1], [(0, 0.06, -0.12), (0, 0.045, -0.36), (0, 0.035, -0.50)], [0.135, 0.086, 0.080]), 0.05)
        d = soft(d, ball(P, (0, 0.018, -0.555), (0.080, 0.070, 0.070)), 0.04)
        d = soft(d, limb(P, [(0, -0.055, -0.08), (0, -0.075, -0.36), (0, -0.075, -0.50)], [0.095, 0.058, 0.046]), 0.03)
        d = soft(d, ball(P, (0, -0.088, -0.545), (0.050, 0.036, 0.052)), 0.03)
        d = soft(d, ball(X, (0.105, 0.125, -0.19), (0.050, 0.038, 0.070)), 0.04)
        d = -soft(-d, limb(X, [(0.030, 0.052, -0.625), (0.062, 0.066, -0.575)], [0.011, 0.009]), 0.012)
        d = -soft(-d, limb(P, [(0, 0.0, -0.64), (0, -0.05, -0.615)], [0.010, 0.012]), 0.015)
        return d
    f = lambda P: soft(np.linalg.norm(P, axis=1) - NECK, g(P @ up), 0.05)
    put = lambda q: q.turn(up)
    def paint(p):
        q = p @ up
        c = coat(lambda _: ease(0.10, 0.19, q[:, 1]) * ease(-0.24, -0.12, q[:, 2]))(p)
        pale = ease(-0.40, -0.56, q[:, 2] + 0.02 * cloud(q, 15, 2))
        c = blend(c, S.muzzle, pale * 0.6)
        mouth = ease(0.013, 0.004, np.abs(q[:, 1] + 0.048 - 0.10 * np.maximum(-0.42 - q[:, 2], 0) - 0.5 * np.maximum(q[:, 2] + 0.33, 0))) * ease(-0.24, -0.28, q[:, 2])
        nose = ease(0.030, 0.012, np.linalg.norm(both(q) - [0.046, 0.059, -0.60], axis=1))
        return blend(c, S.hair, np.maximum(mouth * 0.75, nose * 0.8))
    p = surface(f, (-0.26, -0.26, -0.72), (0.26, 0.34, 0.24), 0.026)
    m.add(p, "cloth", paint(p.pos))
    for k in (-1, 1):
        e = V(k * 0.122, 0.083, -0.215)
        m.add(put(sphere(0.036, 14, 10).scale(0.62, 0.95, 1.1).at(e)), "paint", INK, wear=0.0)
        lid = sphere(0.043, 14, 10).scale(0.72, 0.95, 1.12)
        lid.pos[:, 1] = np.maximum(lid.pos[:, 1], -0.007)
        m.add(put(smooth_normals(lid).rot_x(-0.12).at(e)), "cloth", S.coat * 0.80)
        for i in range(6):                               # lashes any actress would envy
            z = e[2] + 0.034 - i * 0.0135
            r = np.array([V(e[0] + k * 0.021, e[1] - 0.005, z), V(e[0] + k * 0.042, e[1] - 0.016, z - 0.004), V(e[0] + k * 0.058, e[1] - 0.012, z - 0.010)])
            m.add(put(tube(r, [0.005, 0.0038, 0.001], 4)), "paint", S.hair * 0.6)
        m.add(put(icosphere(1).scale(0.0055).at(e + V(k * 0.020, -0.016, -0.012))), "glow", V(0.9, 0.9, 0.85), glow=0.35)
        ear = patch(6, 7, lambda u, v: ((u - 0.5) * 0.092 * np.sin(np.clip(0.14 + 0.86 * v, 0, 1) ** 0.8 * PI) ** 0.7, v * 0.135 - 0.02, 0.034 * (1 - (2 * u - 1) ** 2) - 0.02 * v * v), thick=0.012)
        m.add(put(ear.rot_y(PI).rot_x(0.30).rot_z(-k * 0.85).rot_y(-k * 0.35).at(V(k * 0.118, 0.140, 0.015))), "cloth", S.coat * 0.82)
    halter(m, f, put)
    on = lambda pts: _cling(f, up, pts)
    for k in (-1, 1):                                    # nostrils he can shut, and a mouth that has settled
        m.add(tube(on([(k * 0.022, 0.030, -0.70), (k * 0.044, 0.056, -0.70), (k * 0.070, 0.066, -0.66)]), [0.003, 0.0075, 0.003], 6, oval=(1, 0.6)), "paint", INK * 2)
    lip = [(0.115, -0.030, -0.30), (0.12, -0.044, -0.38), (0.12, -0.050, -0.46), (0.10, -0.050, -0.54), (0.07, -0.046, -0.64), (0, -0.036, -0.70)]
    m.add(tube(on(curve(lip + [(-x, y, z) for x, y, z in lip[-2::-1]], 3)), 0.0036, 5), "paint", INK * 3)
    m.add(tube(on([(0, -0.030, -0.70), (0, 0.0, -0.70), (0, 0.026, -0.70)]), [0.003, 0.0036, 0.002], 5), "paint", INK * 3)
    locks(m, f, scatter(rng, 80, (-0.10, 0.17, -0.20), (0.10, 0.24, 0.10)), paint, lambda q: np.column_stack([q[:, 0] * 3, 0 * q[:, 0] - 0.7, 0 * q[:, 0] - 1]), rng, 0.17, 0.042, 0.30, 0.03)
    locks(m, f, scatter(rng, 40, (-0.10, -0.2, -0.30), (0.10, -0.08, 0.02)), paint, V(0, -1, 0.25), rng, 0.15, 0.045, 0.5, 0.04)
    locks(m, f, scatter(rng, 60, (-0.17, -0.12, -0.02), (0.17, 0.14, 0.17)), paint, V(0, -1, 0.35), rng, 0.13, 0.055, 0.3)
    m.mark("eyes", up @ V(0, 0.09, -0.26))
    return m.save(rays=40, far=0.25, floor=None)


def _cling(f, up, pts):
    """points of the upright head, drawn in towards its middle line until they lie on the skin"""
    P = np.asarray(pts, float)
    mid = np.column_stack([0 * P[:, 0], 0 * P[:, 0] - 0.01, np.maximum(P[:, 2], -0.56)])
    t = np.linspace(1.6, 0.1, 160)
    D = np.stack([f((mid + (P - mid) * k) @ up.T) for k in t], 1)
    return (mid + (P - mid) * t[np.argmax(D < 0.001, 1)][:, None]) @ up.T


def halter(m, f, put):
    """woven bands round nose and cheeks, with a tassel at each side"""
    for z, tilt, w in ((-0.375, 0.1, 0.017), (-0.085, -0.25, 0.017)):
        a = np.linspace(0, TAU, 25)
        o = np.array([0, -0.01, z])
        d = np.stack([np.sin(a), np.cos(a), np.cos(a) * tilt], 1)
        g = lambda P: f(put(Part(P, P * 0, P[:, :2])).pos)
        r = np.linspace(0.24, 0.03, 60)
        D = np.stack([g(o + d * k) for k in r], 1) - 0.006
        P = o + d * r[np.argmax(D < 0, 1)][:, None]
        m.add(put(tube(P[:-1], w, 6, closed=True, oval=(0.35, 1.0))), "cloth", lambda q: np.where(np.sin(np.arctan2(q[:, :1], q[:, 1:2]) * 14) > 0.3, S.cream, S.indigo))
    for k in (-1, 1):
        band = np.array([(k * 0.098, -0.02, -0.375), (k * 0.125, 0.0, -0.24), (k * 0.155, 0.02, -0.095)])
        m.add(put(tube(band, 0.012, 5, oval=(1, 0.4))), "cloth", S.indigo)
        b = put(Part([band[2]], [(0, 1, 0)], [(0, 0)])).pos[0]
        tassel(m, b + V(k * 0.012, -0.01, 0), S.madder, 0.15, 0.021, 1, 0.12)
        tassel(m, b + V(k * 0.012, -0.01, -0.035), S.cream, 0.11, 0.015, 2, 0.12)


def camel_tail():
    """a cord with a brush at the end, for flies and for emphasis"""
    m, rng = Model("camel_tail"), np.random.default_rng(204)
    P = curve([(0, 0.06, -0.10), (0, 0.02, 0.03), (0, -0.14, 0.09), (0, -0.36, 0.09), (0, -0.50, 0.07)], 5)
    f = lambda q: limb(q, P, np.interp(np.linspace(0, 1, len(P)), [0, 0.3, 1], [0.06, 0.036, 0.022]))
    m.add(tube(P, lambda t: np.interp(t, [0, 0.3, 1], [0.06, 0.036, 0.022]), 8), "cloth", coat())
    locks(m, f, P[rng.integers(10, len(P), 46)] + rng.normal(0, 0.02, (46, 3)), coat(lambda p: 0 * p[:, 0] + 1), V(0, -1, 0.05), rng, 0.20, 0.035, 0.3, 0.12)
    return m.save(rays=32, far=0.25, floor=None)


def camel_whole():
    """the standing camel in one piece, for those of the caravan nobody talks to; he looks aside, at nothing in particular"""
    m = camel()
    m.name = "camel_whole"
    for part, mark, turn in ((camel_head(), "neck", rot((0, 1, 0), 0.42) @ rot((1, 0, 0), -0.10)), (camel_tail(), "tail", rot((0, 1, 0), 0.2))):
        for kind, ps in part.bins.items():
            for p, c, aux, shade in ps:
                m.bins.setdefault(kind, []).append((p.turn(turn).at(m.marks[mark]["at"]), c, aux, shade))
    del m.marks["neck"], m.marks["tail"]
    return m.save(rays=36, far=0.7)


def camel_bell():
    """a bronze bell on its woven collar, 0.4 m, standing a little askew where it fell"""
    m, rng = Model("camel_bell"), np.random.default_rng(205)
    t = lambda p: p.rot_z(0.14).rot_x(-0.08).move(0, -0.012, 0)
    prof = [(0.0, 0.235), (0.040, 0.233), (0.066, 0.215), (0.078, 0.18), (0.086, 0.11), (0.100, 0.045), (0.116, 0.012), (0.118, 0.0), (0.106, 0.0), (0.094, 0.04), (0.078, 0.11), (0.068, 0.18), (0, 0.205)]
    bronze = lambda q: blend(np.tile(S.bronze, (len(q), 1)), S.green, ease(-0.1, 0.5, cloud(q, 9, 3) + 0.35 * ease(0.1, 0.02, q[:, 1])) * 0.8)
    m.add(t(lathe(prof[::-1], 28, 0.9).scale(1.12, 1, 0.86)), "metal", bronze, wear=0.5)
    for y, r in ((0.052, 0.1005), (0.150, 0.0835), (0.166, 0.0815)):
        a = np.linspace(0, TAU, 29)[:-1]
        m.add(t(tube(np.stack([np.cos(a) * r * 1.12, 0 * a + y, np.sin(a) * r * 0.86], 1), 0.0045, 5, closed=True)), "metal", bronze, wear=0.5)
    for i in range(10):
        a = i * TAU / 10
        m.add(t(sphere(0.0075, 6, 4).move(np.cos(a) * 0.0865 * 1.12, 0.105, np.sin(a) * 0.0865 * 0.86)), "metal", S.gold, wear=0.4)
    a = np.linspace(-0.1, PI + 0.1, 9)
    m.add(t(tube(np.stack([np.cos(a) * 0.034, 0.228 + np.sin(a) * 0.045, 0 * a], 1), 0.010, 7)), "metal", bronze, wear=0.5)
    loop = curve([(-0.012, 0.262, 0), (-0.075, 0.300, 0.012), (-0.120, 0.375, 0.01), (-0.075, 0.445, -0.01), (0.02, 0.450, -0.015), (0.105, 0.395, 0.0), (0.085, 0.310, 0.012), (0.012, 0.262, 0)], 5)
    strap = tube(loop, 0.026, 10, oval=(1, 0.26), up=(0, 0, 1))
    m.add(t(strap), "cloth", lambda q: np.where(np.sin(np.arctan2(q[:, 1:2] - 0.36, q[:, :1]) * 13) > 0.35, S.cream, np.where(np.abs(q[:, 2:]) > 0.022, S.indigo, S.madder)))
    for s in (-1, 1):
        q = t(Part([(s * 0.03, 0.262, 0.026)], [(0, 1, 0)], [(0, 0)])).pos[0]
        tassel(m, q + V(s * 0.03, 0.0, 0.0), S.madder, 0.12, 0.019, 1, 0.04)
    m.solid_cylinder((0, 0, 0), 0.12, 0.25)
    m.mark("hook", (0, 0.45, 0))
    return m.save(rays=36, far=0.3)


# ---------------------------------------------------------------- the stone heads


def dome(x, y, cx, cy, rx, ry, n=2.0):
    """a round swelling, 1 in its middle and 0 at its rim"""
    return np.maximum(0, 1 - (np.abs((x - cx) / rx) ** n + np.abs((y - cy) / ry) ** n)) ** 0.75


def crease(d, w):
    """a line cut in stone, d away from its middle"""
    return np.exp(-(d / w) ** 2)


def relief(x, y):
    """how far a sleeping face comes forward of its egg, by where one stands before it: x is the distance from the middle"""
    nose = np.interp(y, [-1.02, -0.86, -0.66, -0.42, 0.2, 0.8, 1.25, 1.7], [0.0, 0.40, 0.70, 0.72, 0.50, 0.33, 0.16, 0.0])
    wide = np.interp(y, [-0.9, -0.55, 0.1, 0.9], [0.46, 0.42, 0.28, 0.25])
    h = nose * np.exp(-np.abs(x / wide) ** 2.3)
    h = h + 0.34 * dome(x, y, 0.46, -0.66, 0.32, 0.27)                                 # the wings of the nose
    arch = 0.86 + 0.36 * np.sin(np.clip((x - 0.22) / 1.95, 0, 1) * PI * 0.92)
    h = h + 0.20 * np.exp(-np.where(y > arch, (y - arch) / 0.42, (y - arch) / 0.13) ** 2) * ease(2.35, 1.8, x) * ease(0.0, 0.25, x)
    h = h - 0.30 * np.exp(-(((x - 0.98) / 0.80) ** 2 + ((y - 0.50) / 0.40) ** 2) ** 1.3)
    h = h + 0.33 * dome(x, y, 1.02, 0.36, 0.76, 0.38)                                   # the lid lies shut over the eye
    line = 0.24 - 0.23 * (1 - ((x - 1.02) / 0.78) ** 2)
    lash = ease(1.84, 1.70, x) * ease(0.22, 0.36, x)
    h = h - 0.10 * crease(y - line, 0.040) * lash + 0.05 * np.exp(-((y - line + 0.14) / 0.09) ** 2) * lash
    h = h - 0.06 * crease(y - 0.70 - 0.10 * (1 - ((x - 1.02) / 0.8) ** 2), 0.05) * lash
    h = h + 0.22 * np.exp(-((x - 1.35) / 0.75) ** 2 - ((y + 0.85) / 0.72) ** 2)         # cheeks
    seam = -1.66 + 0.10 * np.clip(x / 1.0, 0, 1.2) ** 2.4
    full = np.sqrt(np.clip(1 - (x / 1.06) ** 2, 0, 1))
    h = h + 0.20 * np.exp(-(x / 0.9) ** 4 - ((y + 1.62) / 0.55) ** 2)
    top = np.clip((y - seam) / (0.31 * full + 0.03) * 2 - 1, -1, 1)
    low = np.clip((seam - y) / (0.37 * full + 0.03) * 2 - 1, -1, 1)
    h = h + 0.21 * full ** 0.7 * np.sqrt(np.maximum(0, 1 - top ** 2)) * (y > seam) + 0.23 * full ** 0.7 * np.sqrt(np.maximum(0, 1 - low ** 2)) * (y <= seam)
    h = h - 0.07 * crease(y - seam, 0.045) * ease(1.16, 1.02, x) - 0.10 * np.exp(-((x - 1.12) / 0.10) ** 2 - ((y - seam - 0.02) / 0.12) ** 2)
    h = h - 0.05 * np.exp(-(x / 0.11) ** 2) * ease(-1.36, -1.22, y) * ease(-0.80, -1.0, y)
    return h + 0.42 * np.exp(-(x / 0.72) ** 2 - ((y + 2.72) / 0.42) ** 2) - 0.10 * np.exp(-(x / 0.9) ** 2 - ((y + 2.17) / 0.14) ** 2)


HAIR = lambda P: P[:, 1] - 1.86 - 0.10 * np.cos(P[:, 0] * 0.9)     # above 0: the band, and the hair combed back from it


def face(P, band=1.0):
    """distance to the whole head, upright, y 0 between the eyes and the nose, looking to -z"""
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]
    w = np.interp(y, [-3.6, -3.0, -2.2, -1.0, 0.4, 1.6, 2.6, 3.4, 3.9], [1.05, 1.62, 2.10, 2.38, 2.48, 2.44, 2.16, 1.52, 0.6])
    fwd = np.interp(y, [-3.6, -3.0, -2.2, -1.0, 0.4, 1.6, 2.6, 3.4, 3.9], [1.5, 2.05, 2.35, 2.50, 2.50, 2.42, 2.05, 1.35, 0.3])
    back = np.interp(y, [-3.6, -2.0, -1.2, 0.4, 1.6, 2.6, 3.4, 3.9], [1.7, 1.8, 2.2, 2.75, 2.75, 2.35, 1.55, 0.3])
    deep = np.where(z < 0, fwd, back)
    e = 2.25
    r = ((x / w) ** e + (np.abs(z) / deep) ** e) ** (1 / e)
    h = np.where(z < 0, relief(x, y), 0) * ease(0.0, -1.0, z)
    up = HAIR(P)
    a = np.arctan2(P[:, 0], -z + 0.6 * np.maximum(y - 1.8, 0))
    h = h + band * (0.16 * ease(-0.03, 0.03, up) - 0.10 * ease(0.56, 0.62, up))
    h = h - band * 0.05 * (crease(up - 0.09, 0.035) + crease(up - 0.49, 0.035))
    lozenge = np.abs((a * 2.6 / (PI / 7)) % 1.0 - 0.5) * 1.9 + np.abs(up - 0.29) / 0.17
    h = h + band * 0.07 * ease(1.0, 0.8, lozenge)
    h = h - band * 0.13 * (1 - np.abs(np.sin(a * 13 + 0.5 * np.maximum(up - 0.6, 0) * np.sign(a)))) ** 1.6 * ease(0.62, 0.80, up) * ease(3.95, 3.3, y)
    slope = np.where(up > 0, 1, np.clip(np.abs(z) / np.maximum(r * deep, 1e-3), 0.25, 1))
    d = np.maximum((r - 1) * np.minimum(w, deep) - h * slope, (y - 3.86 + 0.13 * (x * x + z * z)) * 0.9)
    return np.maximum(d, (-3.30 - y + 0.10 * (x * x + (z + 0.6) ** 2) + 0.10 * cloud(P, 1.5, 2)) * 0.9)


GREAT, BEDS = 1.12, 0.55                                             # how much larger the heads are than they were drawn, and how broad the layers of their stone


def skin(f, turn, O, nu=150, nv=128, far=5.2):
    """the head as one sheet drawn round its middle, its meridians crowded together where the face is"""
    u = np.linspace(-1, 1, nu + 1)
    lon = PI * (0.42 * u + 0.58 * u ** 3)
    v = np.linspace(-1, 1, nv + 1)
    lat = PI / 2 * (0.80 * v + 0.20 * v ** 3)
    A, B = np.meshgrid(lon, lat)
    d = np.stack([np.sin(A) * np.cos(B), np.sin(B), -np.cos(A) * np.cos(B)], -1).reshape(-1, 3)
    o = V(0, 0.0, -0.2)
    r = np.linspace(far, 0.5, 90)
    D = np.stack([f(o + d * k) for k in r], 1)
    i = np.maximum(1, np.argmax(D < 0, axis=1))
    j = np.arange(len(d))
    lo, hi = r[i], r[i - 1]
    for _ in range(14):
        mid = (lo + hi) / 2
        inside = f(o + d * mid[:, None]) < 0
        lo, hi = np.where(inside, mid, lo), np.where(inside, hi, mid)
    P = (o + d * lo[:, None]).reshape(nv + 1, nu + 1, 3)
    P[:, -1] = P[:, 0]
    P = P * GREAT @ turn.T + O
    keep = P[..., 1].max(1) > -1.3
    return smooth_normals(sheet(P[keep], lambda q: q - O))


def _bedded(p):
    """lays the stone on, its layers level"""
    p = box_uv(p)
    p.uv = p.uv * BEDS
    return p


def ear(head, s, turn, O, seed):
    """a long plain ear: a rim, a fold, a lobe"""
    rim = curve([(0, -0.10, -0.18), (0, 0.42, -0.30), (0, 0.86, -0.08), (0, 0.92, 0.32), (0, 0.56, 0.60), (0, 0.0, 0.48), (0, -0.46, 0.22), (0, -0.74, 0.02), (0, -0.74, -0.18), (0, -0.54, -0.24), (0, -0.30, -0.20)], 4)
    fold = curve([(0.02, 0.50, 0.24), (0.02, 0.18, 0.26), (0.0, -0.22, 0.12), (0.0, -0.34, -0.08)], 4)
    def f(P):
        q = P * [1, 1, 1]
        d = limb(q, rim[:, [0, 1, 2]], np.interp(np.linspace(0, 1, len(rim)), [0, 0.3, 0.6, 0.78, 1], [0.13, 0.15, 0.16, 0.22, 0.13]))
        d = soft(d, limb(q, fold, np.full(len(fold), 0.11)), 0.10)
        shell = np.maximum(np.abs(P[:, 0] + 0.14) - 0.10, np.sqrt(((P[:, 1] - 0.05) / 0.95) ** 2 + ((P[:, 2] - 0.12) / 0.45) ** 2) * 0.45 - 0.45)
        return soft(d, shell, 0.10) - 0.03 * cloud(P, 2.5, seed)
    p = surface(f, (-0.45, -1.4, -0.7), (0.4, 1.3, 0.95), 0.095)
    p.rot_y(-0.30).move(2.50, 0.05, 0.28)
    if s < 0:
        p.scale(-1, 1, 1)
    head(p.scale(GREAT).turn(turn).at(O))


def sleeper(name, seed, tip=0.13, roll=0.11, sink=1.40, ears=(1, -1), extra=None):
    """a head 7.6 m high from chin to crown, asleep in the sand. extra(P, d) breaks what the years have broken"""
    m, rng = Model(name), np.random.default_rng(seed)
    turn = rot((0, 0, 1), roll) @ rot((1, 0, 0), tip)
    O = V(0, 3.75 * GREAT - sink, 0)
    def f(P):
        d = face(P)
        if extra:
            d = extra(P, d)
        return d - 0.045 * cloud(P, 0.55, seed) - 0.018 * cloud(P * [1, 2.2, 1], 1.9, seed + 3)
    grain = weathered(S.rose, seed, 0.16, S.pale, 0.7)
    def paint(p):
        q = (p - O) @ turn / GREAT
        c = grain(p)
        run = np.clip(cloud(p * [1, 0.10, 1], 1.5, seed + 6) * 1.5 - 0.1, 0, 1) * ease(-3.0, 1.0, q[:, 1])
        c = blend(c, S.deep * 0.8, run * 0.40)                                          # where rain has run, once in a hundred years
        return np.clip(c, 0.02, 0.8)
    head = lambda p, **k: m.add(_bedded(p), CARVED, paint, **k)
    head(skin(f, turn, O), wear=0.0)      # one stone: worn as masonry it would show the courses of a wall
    for s in ears:
        ear(head, s, turn, O, seed + s)
        plait(head, turn, O, s)
    ib.block(m, skin(f, turn, O, 26, 22))
    return m, rng, f, turn, O


def nest(m, at, rng, r=0.42):
    """sticks, grass and three pale eggs"""
    for i in range(70):
        a, y = rng.uniform(0, TAU), rng.uniform(0, 0.20)
        k = r * (0.78 + y * 1.1) + rng.uniform(-0.05, 0.05)
        c = V(np.cos(a) * k, y, np.sin(a) * k)
        t = V(-np.sin(a), rng.uniform(-0.25, 0.25), np.cos(a)) + rng.normal(0, 0.22, 3)
        l = rng.uniform(0.16, 0.34)
        m.add(rod(V(*at) + c - t * l, V(*at) + c + t * l, rng.uniform(0.008, 0.015), 4), "wood", tone(rng, S.twig if i % 3 else S.fresh, 0.25))
    m.add(lathe([(r * 0.95, 0.12), (r * 0.7, 0.05), (0, 0.03)], 14, 2).at(at), "wood", S.old_wood * 0.8)
    for i in range(3):
        m.add(sphere(0.075, 9, 7).scale(1, 0.85, 1.25).rot_y(i * 2.0).at(V(*at) + V(np.cos(i * 2.1) * 0.10, 0.10, np.sin(i * 2.1) * 0.10)), "paint", S.lime, wear=0.2)


def crack(P, d, line, wide, deep, where):
    """a split along x = line(y, z), where the numbers of `where` are 1"""
    a = (P[:, 0] - line(P)) / (wide * (0.5 + 0.7 * np.clip(cloud(P, 0.9, 8) + 0.5, 0, 1.4)))
    return d + deep * np.exp(-a * a) * where


def plait(head, turn, O, s):
    """a braid of stone hair that hangs from the band before the ear"""
    q = curve([(2.9, 1.75, -1.02), (2.9, 0.9, -1.08), (2.9, -0.2, -1.12), (2.9, -1.4, -1.05), (2.9, -2.3, -0.95), (2.9, -2.8, -0.9)], 5)
    r = np.linspace(2.9, 1.0, 80)                        # it lies against the cheek
    line = q * [0, 1, 1] + np.outer(r[np.argmax(np.stack([face(q * [0, 1, 1] + [k, 0, 0], 0.0) for k in r], 1) < 0.02, axis=1)], V(1, 0, 0))
    n = 15
    at = np.stack([np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(line)), line[:, k]) for k in range(3)], 1)
    out = Part()
    for i, c in enumerate(at):
        k = 1 - 0.35 * (i / n) ** 2
        for e in (-1, 1):
            out.merge(sphere(1, 9, 7).scale(0.20 * k, 0.31 * k, 0.17 * k).rot_x(e * 0.72).move(0.02, 0, e * 0.13 * k).rot_y(0.45).at(c))
    out.merge(sphere(0.2, 10, 8).scale(0.9, 0.7, 1).at(at[-1] - V(0, 0.22, 0)))
    if s < 0:
        out.scale(-1, 1, 1)
    head(worn(out, 0.02, 1.5, 3).scale(GREAT).turn(turn).at(O))


def stone_head():
    """somebody very large and very calm, asleep; a bird has built where the crown is broken"""
    cut = norm(V(0.80, 0.58, -0.02))
    def broken(P, d):
        x, y, z = P.T
        n = cloud(P, 0.55, 4)
        k = P @ cut - 2.76 - 0.32 * n
        k = np.maximum(k, np.minimum(x - 1.05 - 0.2 * n, y - 2.30 - 0.05 * n))         # and a ledge where the band went
        d = np.where(y > 1.1, np.maximum(d, k * 0.9), d)
        return crack(P, d, lambda p: np.interp(y, [-3, -2.2, -1.0, 0.5, 1.6, 2.8], [-1.2, -1.32, -1.62, -2.0, -1.70, -1.2]) + 0.09 * np.sin(y * 3.1) + 0.05 * np.sin(y * 9), 0.045, 0.22, (z < 0) * ease(-3.0, -2.4, y))
    m, rng, f, turn, O = sleeper("stone_head", 210, extra=broken)
    y = np.linspace(3.6, 1.6, 200)
    q = V(1.55, 0, 0.15) + np.outer(y, V(0, 1, 0))
    top = q[np.argmax(f(q) < 0)] * GREAT @ turn.T + O
    nest(m, top - V(0, 0.03, 0), rng, 0.46)
    m.mark("nest", top)
    return m.save(rays=40, far=2.6)


def stone_head_b():
    """another, who has turned over in his sleep: he lies on his cheek, and his nose is somewhere in the sand"""
    def broken(P, d):
        x, y, z = P.T
        d = np.maximum(d, (P @ norm(V(0.25, -0.25, -1)) - 2.72 - 0.10 * cloud(P, 1.4, 5)) * 0.9 * (np.abs(x) < 0.9) - 9 * (np.abs(x) >= 0.9))
        d = np.maximum(d, (P @ norm(V(-0.9, 0.35, 0.3)) - 2.45 - 0.30 * cloud(P, 0.6, 9)) * 0.9 - 9 * (y < 0.9))
        return crack(P, d, lambda p: np.interp(y, [-3, -1.0, 0.8, 1.7, 2.8], [0.9, 1.45, 0.55, 0.15, -0.35]) + 0.08 * np.sin(y * 3.7), 0.045, 0.22, (z < 0) * ease(-0.4, 0.2, y))
    m, *_ = sleeper("stone_head_b", 211, 0.30, 1.32, 2.55, (1, -1), broken)
    return m.save(rays=40, far=2.6)


def stone_head_c():
    """the third has nearly gone: brow and shut eyes above the sand, still not worried"""
    def broken(P, d):
        x, y, z = P.T
        d = np.maximum(d, (P @ norm(V(-0.62, 0.78, 0.10)) - 3.15 - 0.35 * cloud(P, 0.6, 12)) * 0.9)
        return crack(P, d, lambda p: np.interp(y, [-1.0, 0.4, 1.7, 3.0], [2.1, 1.95, 1.25, 1.0]) + 0.08 * np.sin(y * 4.1), 0.050, 0.24, 1.0 * (z < 0))
    m, *_ = sleeper("stone_head_c", 212, -0.10, -0.16, 3.55, (1, -1), broken)
    return m.save(rays=40, far=2.6)


# ---------------------------------------------------------------- small things


def coal():
    """a live coal in a clay cup, to be carried through the wind"""
    m, rng = Model("coal"), np.random.default_rng(220)
    cup = lathe([(0, 0), (0.050, 0), (0.054, 0.010), (0.078, 0.045), (0.092, 0.085), (0.094, 0.112), (0.086, 0.114), (0.082, 0.085), (0.066, 0.055), (0, 0.045)], 24, 0.9)
    m.add(worn(cup, 0.004, 9, 2), "paint", lambda p: blend(np.tile(S.clay, (len(p), 1)), S.soot, ease(0.07, 0.115, p[:, 1] + 0.012 * cloud(p, 20, 3)) * 0.75), wear=0.3)
    for i in range(9):
        a, r = rng.uniform(0, TAU), 0.052 * np.sqrt(rng.uniform(0.1, 1))
        q = ib.pebble(rng.uniform(0.018, 0.028), 30 + i, (1, 0.8, 1), 1).move(np.cos(a) * r, 0.068, np.sin(a) * r)
        m.add(q, "paint", S.soot * 0.8)
    q = ib.pebble(0.044, 41, (1.15, 0.85, 0.95), 2)
    q = worn(q, 0.010, 22, 7).move(0.004, 0.098, 0)
    hot = ease(-0.30, 0.30, cloud(q.pos, 30, 5)) ** 1.5
    m.add(q, "glow", lambda p: blend(np.tile(V(0.10, 0.012, 0.006), (len(p), 1)), S.ember, hot), glow=0.25 + 0.75 * hot)
    m.add(sphere(0.048, 12, 6).scale(1, 0.25, 1).move(0, 0.066, 0), "glow", S.ember * 0.6, glow=0.5)
    m.lamp("always", (0, 0.16, 0), FLAME, 0.9, 7.0)
    return m.save(rays=32, far=0.15)


def rough_round(w, d, seed, n=34, power=5.0, by=0.05):
    """an outline worn by weather: a rectangle that has lost its corners, counter-clockwise"""
    a = np.linspace(0, TAU, n + 1)[:-1] + 0.05
    r = 1 / (np.abs(np.cos(a)) ** power + np.abs(np.sin(a)) ** power) ** (1 / power)
    P = np.stack([np.cos(a) * r * w / 2, np.sin(a) * r * d / 2], 1)
    k = cloud(np.column_stack([P, 0 * a]), 1.5, seed) + 0.6 * cloud(np.column_stack([P, 0 * a]), 4.5, seed + 2)
    return P - norm(P) * (by * (0.5 + k))[:, None]


def plate(rim, y0, y1, seed, bevel=0.03, amp=0.012):
    """a layer of stone with this outline, from y0 up to y1"""
    return worn(extrude(rim, y1 - y0, bevel=bevel), amp, 2.2, seed).rot_x(-PI / 2).move(0, y0, 0)


def split(rim, x, gap):
    """an outline broken in two along x = x(y), both halves counter-clockwise"""
    left = rim[:, 0] < x(rim[:, 1])
    ys = lambda P: (P[:, 1].min(), P[:, 1].max())
    out = []
    for keep, s in ((left, -1), (~left, 1)):
        i = int(np.argmax(keep & ~np.roll(keep, 1)))
        P = np.roll(rim, -i, 0)[np.roll(keep, -i)]
        lo, hi = ys(P)
        y = np.linspace(hi - 0.02, lo + 0.02, 9) if s > 0 else np.linspace(lo + 0.02, hi - 0.02, 9)
        P = P[np.abs(P[:, 0] - x(P[:, 1])) > gap * 2]
        out.append(np.vstack([P, np.stack([x(y) + s * gap / 2, y], 1)]))
    return out


def canyon_slab():
    """3.2 x 2.4 m of layered red stone, its top at y 0, cracked through. It rests on less than one would like"""
    m, rng = Model("canyon_slab"), np.random.default_rng(221)
    line = lambda y: 0.38 + 0.16 * y + 0.10 * np.sin(y * 4.2) + 0.05 * np.sin(y * 11)
    red, pale, dark = blend(S.rose[None], S.deep, V(0.40))[0], blend(S.rose[None], S.pale, V(0.55))[0], S.deep
    lay = lambda q, c, k, **a: carve(m, q, color=weathered(c, k, 0.14, S.pale, 0.35), seed=k, phase=(k * 0.29) % 1, **a)
    for i, q in enumerate(split(rough_round(3.2, 2.4, 1, 46), line, 0.030)):
        lay(plate(q, -0.17, -0.004 * i, 3 + i, 0.028, 0.006), pale, 20 + i, swept=0.35)
    for i, (w, d, y0, y1, c, dx, dz) in enumerate(((3.02, 2.22, -0.235, -0.15, dark, 0, 0), (3.14, 2.34, -0.42, -0.23, red, 0.02, 0.01), (2.80, 2.04, -0.50, -0.40, dark, 0.03, 0.02), (2.92, 2.10, -0.68, -0.49, pale, 0.0, 0.03),
                                                 (2.36, 1.66, -0.76, -0.66, dark, 0.06, 0.0), (2.44, 1.70, -0.95, -0.75, red, 0.08, -0.03), (1.70, 1.10, -1.12, -0.93, dark, 0.12, 0.0))):
        lay(plate(rough_round(w, d, 31 + i, 36, 3.6, 0.09), y0, y1, 40 + i).move(dx, 0, dz), c, 30 + i)
    # crumbs along the crack and a corner that is thinking of leaving
    for i in range(7):
        y = rng.uniform(-0.95, 0.95)
        m.add(box_uv(ib.pebble(rng.uniform(0.025, 0.055), 60 + i, (1, 0.6, 1)).move(line(-y) + rng.uniform(-0.12, 0.12), 0.005, y)), CARVED, tone(rng, red, 0.2), wear=0)
    m.solid_hull([(x, 0, -z) for x, z in rough_round(3.18, 2.38, 1, 12)] + [(x, -0.9, z) for x in (-1.1, 1.2) for z in (-0.8, 0.8)])
    return m.save(rays=32, far=0.8, floor=None)


def well_dig():
    """forty years of digging: a shaft in its own spoil, a tripod with a wheel, and all that belongs to it. The heap stands on the ground:
    its rim is 0.86 m up, and whoever stands in the shaft shows from the waist"""
    m, rng, h = build("well_dig", 222)
    R, RIM = 0.80, 0.86
    n = 56
    a = np.linspace(0, TAU, n + 1)
    prof = ((R + 0.12, RIM - 0.02), (R + 0.32, RIM + 0.02), (R + 0.62, RIM - 0.03), (R + 0.95, 0.68), (R + 1.35, 0.46), (R + 1.85, 0.27), (R + 2.4, 0.10), (R + 2.9, -0.05), (R + 3.4, -0.4))
    P = []
    for i, (r, y) in enumerate(prof):
        far = min(1, i / 4)
        k = 1 + far * (0.10 * np.sin(a * 2 + 0.6) + 0.07 * np.sin(a * 3 + 2) + 0.035 * np.sin(a * 7 + i))
        p = np.stack([np.cos(a) * r * k, 0 * a + y, np.sin(a) * r * k], 1)
        # one side is higher: that is where he throws it; the front is trodden down
        p[:, 1] += far * max(0, 1 - i / 8) * (0.42 * np.exp(-((np.cos(a - 3.9) - 1) / 0.35) ** 2) - 0.20 * np.exp(-((np.cos(a - PI / 2) - 1) / 0.10) ** 2)) + 0.06 * far * cloud(p, 1.6, 5)
        p[-1] = p[0]
        P.append(p)
    P = np.array(P)
    mound = smooth_normals(sheet(P, (0, 1, 0)))
    earth = lambda p: np.clip(blend(weathered(S.earth, 4, 0.18, S.pale, 0.5)(p), S.clay, ease(0.0, 0.5, cloud(p, 0.8, 12)) * 0.6), 0.02, 0.8)
    mud(h, mound.clone(), earth, wear=0.0)
    ib.block(m, mound.rot_y(PI))
    for i in range(80):                                  # clods and stones that rolled down
        b, r = (rng.uniform(0, TAU) if i % 3 else rng.normal(3.9, 0.6)) % TAU, rng.uniform(1.6, 4.1)
        q = P[:, int(b / TAU * n)]
        y = np.interp(r, np.hypot(q[:, 0], q[:, 2]), q[:, 1])
        s = 0.035 + 0.13 * rng.uniform() ** 2.5 + (0.08 if i < 5 else 0)
        mud(h, ib.pebble(s, 100 + i, (1, 0.75, 1)).move(np.cos(b) * r, y + s * 0.15, np.sin(b) * r), tone(rng, (S.earth, S.clay, S.rose)[i % 3], 0.2), wear=0)
    # the shaft: its throat lined with old bricks, dark below
    wall = lathe([(0, 0.03), (R, 0.03), (R + 0.02, RIM - 0.12), (R + 0.16, RIM - 0.10)], 36, 0.5).invert()
    h.add(wall, EARTH, lambda p: blend(np.tile(S.dark * 1.5, (len(p), 1)), S.clay * 0.6, ease(0.25, 0.9, p[:, 1])), wear=0.4)
    for row, (y, k) in enumerate(((RIM - 0.21, 13), (RIM - 0.07, 13), (RIM + 0.055, 13))):
        for i in range(k):
            if row == 2 and i in (3, 8):
                continue
            b = (i + 0.5 * (row % 2)) * TAU / k + rng.normal(0, 0.012)
            q = ashlar(0.385, 0.125, 0.24, 70 + row * 20 + i, 0.014, 0.022).rot_y(rng.normal(0, 0.05)).move(0, y + rng.normal(0, 0.006), R + 0.105 + rng.normal(0, 0.012)).rot_y(b)
            mud(h, q, tone(rng, S.brick if (i + row) % 4 else S.earth, 0.16), wear=0)
    ring_ = lathe([(R, -0.2), (R, RIM + 0.11), (R + 0.24, RIM + 0.11), (R + 0.26, RIM - 0.3)], 14, 0.3)
    ib.block(m, ring_, both=True)
    # a ladder that knows the way down
    l = h.sub((-0.42, 0, -0.50), 0.55)
    for x in (-0.19, 0.19):
        l.add(tube([(x, 0.03, 0.18), (x * 1.02, 0.9, 0.05), (x * 0.95, 1.72, -0.10)], [0.030, 0.027, 0.022], 7), "wood", tone(rng, S.poplar))
    for i in range(6):
        y = 0.25 + i * 0.27
        z = np.interp(y, [0.03, 0.9, 1.72], [0.18, 0.05, -0.10])
        l.add(rod((-0.23, y + rng.normal(0, 0.012), z + 0.02), (0.23, y, z + 0.02), 0.018, 6), "wood", tone(rng, S.twig))
    # the tripod, its wheel, and the rope he let go of once
    top = V(0.10, 2.92, 0.12)
    feet = [V(np.cos(b) * 1.62, 0, np.sin(b) * 1.62) for b in (0.35, 2.55, 4.55)]
    for i, q in enumerate(feet):
        q[1] = 0.72 + 0.1 * (i == 2)
        up = norm(top - q)
        side = V(np.cos(i * 2.1), 0, np.sin(i * 2.1)) * 0.06
        h.add(tube(curve([q - up * 0.4, q * 0.55 + top * 0.45 + V(0.03, 0, 0.02) * (i - 1), top + side + up * (0.36 + 0.10 * i)], 5), lambda t: 0.058 - 0.018 * t, 9), "wood", tone(rng, S.poplar, 0.15), wear=0.4)
        h.post(q - V(0, 0.4, 0), 0.10, 1.5)
    h.add(lash(top - V(0, 0.02, 0), (0, 1, 0), 0.125, 5, 0.017, 14), "rope", C.cord)
    c, r = V(0.24, 2.42, 0.30), 0.17
    w = h.sub(c, 0.6)
    w.add(lathe([(0.03, -0.035), (r, -0.040), (r - 0.022, -0.012), (r - 0.022, 0.012), (r, 0.040), (0.03, 0.035)], 24, 0.4).rot_x(PI / 2), "wood", S.old_wood)
    w.add(rod((0, 0, -0.10), (0, 0, 0.10), 0.018, 7), "metal", S.iron, wear=0.7)
    for z in (-0.075, 0.075):
        w.add(tube([(0, -0.03, z), (0, 0.22, z), (0, 0.27, z * 0.4)], 0.014, 6), "metal", S.iron, wear=0.7)
    h.add(laid_rope([c + V(0, 0.27, 0), top - V(0, 0.06, 0)], 0.016), "rope", C.cord)
    rim = At(None, c, 0.6)
    over = [rim.point((np.cos(b) * (r - 0.006), np.sin(b) * (r - 0.006), 0)) for b in np.linspace(PI, 0, 7)]
    down, out = over[0], over[-1]
    rope_end = V(1.22, 0.97, 0.52)
    h.add(laid_rope(curve([down - V(0, down[1] - 0.05, 0), down - V(0, 0.9, 0), *over, (out + rope_end) / 2 + V(0.03, -0.05, 0.02), rope_end, rope_end + V(0.12, -0.08, 0.06), rope_end + V(0.10, -0.09, 0.22), rope_end + V(-0.05, -0.10, 0.25)], 5), 0.013), "rope", C.cord)
    # what a well-digger needs, and what he has found
    s = h.sub((-1.75, 0.62, 0.55), 0.5)
    s.add(tube([(0, -0.2, 0), (0.05, 0.5, -0.03), (0.09, 1.05, -0.05)], 0.020, 7), "wood", tone(rng, S.poplar))
    s.add(patch(4, 5, lambda u, v: ((u - 0.5) * 0.24 * (1 - 0.35 * v ** 3) - 0.01, 0.10 - v * 0.36, 0.05 * (2 * u - 1) ** 2), thick=0.008), "metal", S.iron * 1.6, wear=0.7)
    s = h.sub((1.75, 0.60, -0.35), -0.4)
    s.add(tube([(0, -0.06, 0.10), (0, 0.42, -0.10), (0, 0.80, -0.24)], 0.021, 7), "wood", tone(rng, S.poplar))
    s.add(tube(curve([(-0.32, 0.72, -0.18), (-0.15, 0.80, -0.23), (0, 0.815, -0.245), (0.15, 0.80, -0.23), (0.30, 0.74, -0.19)], 4), lambda t: 0.008 + 0.020 * np.sin(t * PI), 6, oval=(1, 0.8)), "metal", S.iron * 1.5, wear=0.7)
    basket(h.sub((-0.95, 0.88, 0.80), 0.3), 0.20, 0.22, rng, S.earth)
    basket(h.sub((-1.55, 0.60, 1.25), 1.3), 0.21, 0.22, rng, S.clay)
    jar(h.sub((1.62, 0.52, 1.00)), 0.15, 0.36, S.clay)
    hat = lathe([(0.27, 0), (0.274, 0.008), (0.13, 0.085), (0.05, 0.135), (0, 0.145)], 22, 1)
    hat.merge(lathe([(0, 0.13), (0.05, 0.12), (0.13, 0.072), (0.27, 0)], 22, 1).invert())
    q = feet[1] * 0.52 + top * 0.48
    h.add(hat.rot_x(PI / 2 - 0.35).rot_y(-0.75).at(q + V(-0.05, 0.06, 0.10)), "cloth", S.fresh * 1.1)
    b = h.sub((2.05, 0.36, 1.85), 0.45)                  # things from below: a shard, a coin, and a small green frog of glazed clay
    b.add(ib.box(1.0, 0.05, 0.30, 0.013).move(0, 0.22, 0), "wood", tone(rng, S.old_wood))
    for x in (-0.36, 0.36):
        mud(b, ashlar(0.24, 0.24, 0.24, int(90 + x * 10), 0.012).move(x, 0.08, 0), tone(rng, S.brick), wear=0)
    b.solid((0, 0.1, 0), (1.0, 0.3, 0.3))
    frog(b.sub((0.05, 0.245, 0.02), 0.2))
    b.add(patch(5, 4, lambda u, v: (0.30 + (u - 0.5) * 0.15, 0.255 + 0.045 * (2 * u - 1) ** 2 + 0.02 * v, (v - 0.5) * (0.12 - 0.05 * u)), thick=0.009), "paint", S.celadon, wear=0.05)
    b.add(lathe([(0.014, 0), (0.038, 0), (0.038, 0.006), (0.014, 0.006)], 14, 0.4).move(-0.16, 0.246, 0.05), "metal", S.green, wear=0.6)
    b.add(ib.pebble(0.045, 77, (1.3, 0.8, 1)).move(-0.33, 0.27, -0.02), "paint", hexcol(0x7E8F98), wear=0.1)
    h.mark("inside", (0, 0.77, 0))                       # the mouth of the shaft; who stands in it has his feet 0.72 lower
    h.mark("rope", (1.30, 0.85, 0.42))
    h.mark("stand", (0.15, 0.02, 3.6), PI)
    return m.save(rays=32, far=1.5)


def frog(at):
    """0.12 m of glazed clay that has been looking up for a thousand years"""
    glaze = lambda p: S.celadon * (0.75 + 0.35 * ease(-0.4, 0.4, cloud(p, 25, 3)))[:, None]
    f = lambda P: soft(soft(soft(ball(P, (0, 0.036, -0.004), (0.045, 0.034, 0.056)), ball(P, (0, 0.060, 0.030), (0.036, 0.024, 0.034)), 0.02), ball(both(P), (0.021, 0.082, 0.026), (0.013, 0.013, 0.013)), 0.006),
                       soft(ball(both(P), (0.046, 0.022, -0.024), (0.018, 0.022, 0.036)), limb(both(P), [(0.036, 0.034, 0.030), (0.046, 0.006, 0.044)], [0.011, 0.008]), 0.01), 0.010)
    at.add(surface(f, (-0.08, -0.01, -0.08), (0.08, 0.11, 0.09), 0.0085), "paint", glaze, wear=0.05)
    for k in (-1, 1):
        at.add(sphere(0.0062, 6, 5).move(k * 0.026, 0.085, 0.036), "paint", INK)


def bucket_old():
    """staves, two hoops, a rope for a handle; it has been to the bottom many times"""
    m, rng = Model("bucket_old"), np.random.default_rng(223)
    n = 13
    for i in range(n):
        a0, a1 = (i + 0.03) * TAU / n, (i + 0.97) * TAU / n
        top = 0.33 + rng.uniform(-0.012, 0.010) - (0.06 if i == 4 else 0)
        p = lathe([(0.112, 0.0), (0.128, 0.0), (0.162, top), (0.146, top), (0.112, 0.0)], 3, 0.6, a0, a1)
        m.add(worn(p, 0.003, 6, i), "wood", tone(rng, S.old_wood, 0.2))
    m.add(cylinder(0.122, 0.02, 20).move(0, 0.03, 0), "wood", S.old_wood * 0.7)
    for y in (0.07, 0.255):
        r = 0.128 + (y / 0.33) * 0.034 + 0.004
        m.add(lathe([(r - 0.004, y - 0.014), (r, y - 0.013), (r + 0.003, y + 0.013), (r - 0.002, y + 0.014)], 26, 0.6), "metal", S.iron, wear=0.8)
    loop = curve([(0.150, 0.285, 0), (0.158, 0.36, 0.02), (0.09, 0.47, 0.05), (-0.03, 0.49, 0.06), (-0.13, 0.41, 0.04), (-0.150, 0.285, 0)], 6)
    m.add(laid_rope(loop, 0.013), "rope", C.cord)
    m.solid_cylinder((0, 0, 0), 0.16, 0.33)
    m.mark("hook", (0, 0.49, 0.06))
    return m.save(rays=36, far=0.4)


def map_stone():
    """a flat stone as large as a tray, somebody's country cut into it: hills, a dune, a river, the way, and where it goes"""
    m, rng = Model("map_stone"), np.random.default_rng(224)
    rim = rough_round(0.62, 0.50, 7, 26, 2.8, 0.035)
    m.add(box_uv(plate(rim, -0.03, 0.075, 5, 0.014, 0.004)), CARVED, weathered(S.pale, 6, 0.10, S.lime, 0.5), sway=1.0)
    y = 0.0765
    def cut(P, r, color, closed=False):
        P = np.asarray(P, float)
        q = tube(np.stack([-P[:, 0], 0 * P[:, 0] + y, P[:, 1]], 1), r, 5, closed=closed, oval=(0.28, 1), up=(0, 1, 0))
        m.add(q, "paint", color, wear=0.35)
    brown = S.soot * 2.0
    cut(rim[::1] * 0.87, 0.0042, brown, True)
    for x, z, s in ((-0.17, 0.085, 1.0), (-0.115, 0.115, 1.25), (-0.055, 0.09, 0.9)):                     # hills
        cut([(x - 0.036 * s, z - 0.03), (x, z + 0.036 * s), (x + 0.036 * s, z - 0.03)], 0.0050, S.madder * 0.8)
    a = np.linspace(0.2, PI - 0.2, 9)
    cut(np.stack([0.135 + np.cos(a) * 0.068, 0.070 + np.sin(a) * 0.055], 1), 0.0050, S.ochre * 0.8)          # the dune, and the sand that falls on it
    for k in range(4):
        cut([(0.135, 0.174 - k * 0.011), (0.135, 0.169 - k * 0.011)], 0.0034, S.ochre * 0.8)
    x = np.linspace(-0.235, 0.05, 15)
    cut(np.stack([x, -0.015 + 0.016 * np.sin(x * 42)], 1), 0.0052, S.indigo)                               # water
    cut(np.stack([x + 0.012, -0.040 + 0.016 * np.sin(x * 42)], 1), 0.0046, S.indigo)
    way = curve([(-0.17, -0.13), (-0.07, -0.10), (0.03, -0.135), (0.11, -0.09), (0.145, -0.025)], 5)
    for q in way[1:-3:2]:
        m.add(sphere(0.0068, 7, 4).scale(1, 0.4, 1).move(-q[0], y, q[1]), "paint", brown, wear=0.3)
    c = way[-1] + [0.022, 0.012]
    for k in (-1, 1):
        cut([c + V(-0.020, -0.020 * k), c + V(0.020, 0.020 * k)], 0.0055, S.madder)
    a = np.linspace(0, TAU, 11)[:-1]
    cut(np.stack([-0.17 + np.cos(a) * 0.022, -0.135 + np.sin(a) * 0.022], 1), 0.0042, brown, True)
    m.solid_cylinder((0, 0, 0), 0.24, 0.075)
    return m.save(rays=32, far=0.3)


def hand_drum():
    """a pedlar's rattle drum, its stick set in a stone; the two beads hang still. On the skin somebody has painted the whale"""
    m = Model("hand_drum")
    h = seat_stone(m, 27, 0.33, 0.14)
    y, R, D = h + 0.43, 0.185, 0.075
    m.add(lathe([(0, -0.05), (0.022, -0.05), (0.024, 0.02), (0.017, 0.05), (0.019, 0.15), (0.015, 0.22), (0.015, 0.64), (0.022, 0.655), (0.028, 0.68), (0.018, 0.705), (0, 0.712)], 12, 1).move(0, h, 0), "wood", S.old_wood * 1.1, wear=0.3)
    lacquer = hexcol(0x3F6670)                           # one can go inside: see vessel_hand_drum in candlestar_props.py
    m.add(lathe([(R * 0.93, -D), (R, -D * 0.5), (R * 1.03, 0), (R, D * 0.5), (R * 0.93, D)], 40, 2).rot_x(PI / 2).move(0, y, 0), "paint", lambda p: lacquer * (1 + 0.25 * cloud(p, 9, 3))[:, None], wear=0.4)
    for i in range(8):                                   # eight slots with a pair of little cymbals each, and a gold wave between
        b = (i + 0.5) * TAU / 8
        on = lambda q: q.move(0, R, 0).rot_z(b).move(0, y, 0)
        m.add(on(ib.box(0.070, 0.008, 0.032).move(0, 0.001, 0)), "paint", INK * 1.5)
        for z in (-0.007, 0.007):
            m.add(on(lathe([(0, -0.0015), (0.026, -0.0015), (0.027, 0.0015), (0.010, 0.003), (0, 0.005)], 14, 0.7).rot_x(PI / 2 if z > 0 else -PI / 2).rot_x(0.12).move(0, -0.006, z)), "metal", S.gold, wear=0.25)
        c = i * TAU / 8
        wave = np.linspace(-1, 1, 11)
        m.add(tube([V(np.cos(c + PI / 2 + k * 0.17) * (R * 1.03 + 0.001), y + np.sin(c + PI / 2 + k * 0.17) * (R * 1.03 + 0.001), 0.014 * np.sin(k * 5)) for k in wave], 0.0035, 5), "metal", S.gold, wear=0.35)
    a = np.linspace(0, TAU, 41)[:-1]
    for s in (-1, 1):
        skin_ = lathe([(R * 0.965, -0.016), (R * 0.965, -0.002), (R * 0.93, 0.004), (R * 0.6, 0.001), (0, 0.0)], 40, 0.8).rot_x(s * PI / 2).move(0, y, s * D)
        m.add(skin_, "paper", lambda p: blend(np.tile(S.cream * 1.05, (len(p), 1)), S.ochre, ease(R * 0.6, R, np.hypot(p[:, 0], p[:, 1] - y)) * 0.45), glow=0.03)
        for i in range(20):
            b = i * TAU / 20
            m.add(sphere(0.0062, 6, 4).move(np.cos(b) * R * 0.965, y + np.sin(b) * R * 0.965, s * (D - 0.012)), "metal", S.gold, wear=0.3)
        flat = lambda P: np.stack([np.asarray(P)[:, 0] * -s, y + np.asarray(P)[:, 1], 0 * np.asarray(P)[:, 0] + s * (D + 0.0025)], 1)
        ink = lambda P, r, c=S.indigo: m.add(tube(flat(P), r, 5, oval=(1, 0.18), up=(0, 1, 0)), "paint", c, wear=0.5)
        ink(np.stack([np.cos(a) * R * 0.80, np.sin(a) * R * 0.80], 1)[list(range(40)) + [0]], 0.0030, S.madder)
        # the whale: one curved stroke, a tail, an eye, three waves
        back = curve([(-0.088, -0.012), (-0.060, 0.030), (0.0, 0.040), (0.050, 0.010), (0.080, 0.022)], 5)
        m.add(_brush(flat, back, lambda t: 0.004 + 0.030 * np.sin(np.clip(t * 1.05, 0, 1) ** 0.7 * PI) ** 0.8, s), "paint", S.indigo, wear=0.45)
        for q in ([(0.076, 0.020), (0.092, 0.044), (0.082, 0.058)], [(0.076, 0.020), (0.103, 0.026), (0.114, 0.040)]):
            m.add(_brush(flat, curve(q, 4), lambda t: 0.010 * (1 - t) + 0.001, s), "paint", S.indigo, wear=0.45)
        m.add(sphere(0.0045, 6, 5).at(flat([(-0.062, 0.006)])[0] + V(0, 0, s * 0.001)), "paint", S.cream)
        for k in range(2):
            x = np.linspace(-0.09 + 0.02 * k, 0.09 - 0.02 * k, 15)
            ink(np.stack([x, -0.052 - 0.024 * k + 0.007 * np.sin(x * 105 + k)], 1), 0.0026)
    for k in (-1, 1):                                    # the beads
        p0, p1 = V(k * R * 1.02, y, 0), V(k * (R + 0.035), y - 0.20, 0.018 * k)
        m.add(tube(curve([p0, p0 + V(k * 0.028, -0.05, 0), p1], 4), 0.0032, 4), "rope", S.cream)
        m.add(sphere(0.021, 12, 8).scale(1, 0.92, 1).at(p1 - V(0, 0.016, 0)), "paint", S.ochre, wear=0.25)
        m.add(sphere(0.011, 8, 6).at(p0), "metal", S.gold, wear=0.3)
    tassel(m, V(0, h + 0.10, -0.022), S.indigo, 0.11, 0.013, 0, 0.05)
    m.add(tube(curve([(0.0, h + 0.17, 0.016), (0.018, h + 0.155, -0.006), (0, h + 0.10, -0.022)], 4), 0.003, 4), "rope", S.indigo)
    m.solid_cylinder((0, h, 0), 0.10, 0.7)
    m.mark("inside", (0, y, 0))
    return m.save(rays=32, far=0.4)


def _brush(flat, line, wide, s):
    """one stroke of a full brush on the skin of the drum"""
    P = flat(line)
    t = np.linspace(0, 1, len(P))
    d = norm(np.gradient(P, axis=0))
    side = np.cross(d, V(0, 0, 1)) * np.array([wide(q) for q in t])[:, None] / 2
    return sheet(np.stack([P - side, P + side]) + V(0, 0, s * 0.0012), (0, 0, s))


def bell_frame():
    """two bleached poplar trunks and a yoke for a bell, wedged up with stones. The mark `bell` is where it hangs, 2.26 m up"""
    m, rng, h = build("bell_frame", 226)
    wood = lambda k=0.12: tone(rng, blend(S.poplar[None], S.cream, V(0.18))[0], k)
    for s in (-1, 1):
        foot, head = V(s * 0.90, -0.7, 0.02 * s), V(s * 0.66, 2.44, -0.02 * s)
        t = np.linspace(0, 1, 7)[:, None]
        P = foot + (head - foot) * t + V(s * 0.035, 0, 0.03 * s) * np.sin(t * PI) + rng.normal(0, 0.006, (7, 3))
        h.add(tube(P, np.linspace(0.118, 0.084, 7), 11), "wood", wood())
        h.add(timber([(s * 0.755, 1.62, 0), (s * 0.43, 2.30, 0)], 0.075, 0.085, 0.014, (0, 0, 1), rng), "wood", wood())
        h.add(lash((s * 0.752, 1.63, 0.0), (0, 1, 0), 0.112, 4, 0.013, 12), "rope", C.cord)
        for sz in (-1, 1):
            q = [(s * 0.67 - 0.13, 2.20, sz * 0.10), (s * 0.67, 2.32, sz * 0.135), (s * 0.67 + 0.13, 2.45, sz * 0.10)]
            h.add(laid_rope(np.array(q), 0.020), "rope", C.cord)
            h.add(laid_rope(np.array(q) * [1, 1, 0] + V(0, 0, sz * 0.115) + V(0, 0, 0.012 * sz) + np.array([(0.26, 0, 0), (0, 0, 0.02 * sz), (-0.26, 0, 0)]), 0.018), "rope", C.cord)
        for i in range(9):
            a, r = i * TAU / 6 + rng.uniform(-0.3, 0.3), 0.19 + 0.10 * (i % 3) + rng.uniform(0, 0.05)
            size = rng.uniform(0.10, 0.19) * (1.15 - r)
            part = found_stone((size * 1.25, size, size), 300 + i + 20 * s, 2).rot_y(a).move(s * 0.86 + np.cos(a) * r, 0.02 + size * 0.25, np.sin(a) * r)
            h.add(part, CARVED, tone(rng, (S.rose, S.pale, S.deep)[i % 3], 0.14), wear=0)
    # the yoke sags a little under its bell and turns up at the ends
    x = np.linspace(-1, 1, 13)
    y = 2.36 + 0.13 * np.abs(x) ** 3 - 0.025 * (1 - x ** 2)
    h.add(timber(np.stack([x * 1.16, y, 0.012 * np.sin(x * 4)], 1), 0.17, 0.17, 0.035, rng=rng), "wood", wood(0.06))
    m.mark("bell", (0, 2.26, 0), 0)
    return m.save(rays=32, far=0.8, floor=None)


MAKERS = [camel, camel_young, camel_lying, camel_head, camel_tail, camel_whole, camel_bell, stone_head, stone_head_b, stone_head_c, coal, canyon_slab, well_dig, bucket_old, map_stone, hand_drum, bell_frame]

if __name__ == "__main__":
    want = sys.argv[1:]
    for make in MAKERS:
        if not want or make.__name__ in want:
            make()
