"""World 6: salt houses, the first lamp, the star one can touch, the moon boat, the stand of the painted world. And the seven
vessels of the mote worlds, seen from within.

    python3 tools/bake/candlestar_props.py [name ...]      then: tools/dev.sh pack name ...

Salt things are grown: a body is a field of distances (see Salt) and its skin is found by common_props.surface(). Their plans are
drawn like the houses of the isles, in a frame At whose front looks to the viewer; a finished prop faces -z.
Vessels stand on y = 0 round an island of up to 90 m, look inward and have nothing solid."""
import sys

import numpy as np

import common_props as cp
from common_props import blend, cloud, ease, laid_rope, ribbon, surface
from isles_buildings import At, block, build, sheet
from kit import C, TAU, V, Model, Part, box, curve, cylinder, extrude, flat_normals, group, hexcol, hull_of, icosphere, lathe, norm, rod, smooth_normals, sphere, tube

PI = np.pi
SALT, SHADE, EARTH, BLUSH = map(hexcol, (0xE2DED5, 0xB9C2CB, 0xC9B79C, 0xD9C2B6))         # white, its hollows, the old crust at the foot, a breath of pink
BLEACHED, SILVER_WOOD, DEEP_WOOD = map(hexcol, (0xC2B8A6, 0x9D9588, 0x6E655A))            # driftwood: sun side, plain, its cracks
BRASS, WIRE, PAPER, INDIGO, LINEN = C.brass, hexcol(0xD6B26A), hexcol(0xEBDDC0), hexcol(0x4A5D78), hexcol(0xCFC8B8)
OLD_STONE = hexcol(0xA39A88)
WATER = hexcol(0x7F97A8)


# ---------------------------------------------------------------- salt that has grown


def smin(a, b, k):
    """two bodies grown into one"""
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def plan(p, at, half, r):
    """distance to a soft rectangle seen from above"""
    q = np.abs(p[:, [0, 2]] - [at[0], at[1]]) - np.asarray(half) + r
    return np.hypot(*np.maximum(q, 0).T) + np.minimum(q.max(1), 0) - r


def pile(d, y, low, top, r):
    """stands a plan up between two heights, with a round shoulder"""
    q = np.stack([d + r, np.maximum(y - top, low - y) + r], 1)
    return np.hypot(*np.maximum(q, 0).T) + np.minimum(q.max(1), 0) - r


def loaf(p, at, half, top, r=0.9, shoulder=0.5, lean=0.10, low=-1.6):
    """a house body: a soft rectangle that grows a little narrower towards its top"""
    d = plan(p, at, half, r) + lean * np.clip(p[:, 1], -0.5, 9)
    return pile(d, p[:, 1], low, top, shoulder), d


def rim(p, d, y, out=0.05, r=0.14, drip=0.0, seed=0):
    """the raised lip of a salt pool along the line d = 0, hanging down here and there"""
    n = cloud(p * [1, 0.1, 1], 1.5, seed) * 0.5 + cloud(p * [1, 0.05, 1], 4.0, seed + 3) * 0.5
    h = p[:, 1] - y - 0.05 * n
    h = np.where(h < 0, h * (1 - np.clip(drip * (0.55 + n), 0, 0.85)), h)
    return np.hypot(d - out - 0.05 * n, h) - r * (1 + 0.25 * n)


def step_up(p, at, half, top, r=0.8, lip=0.045, seed=0):
    """a low pan of salt: a flat step with a raised rim"""
    q = p + np.stack([cloud(p * [1, 0, 1], 0.9, seed + k) for k in (0, 1, 2)], 1) * [0.22, 0, 0.22]
    d = plan(q, at, half, r) + 0.12 * np.clip(top - p[:, 1], 0, 2) * -1
    return smin(pile(d, p[:, 1], -1.6, top, 0.05), np.hypot(d + 0.09, p[:, 1] - top + 0.02) - lip - 0.03, 0.05)


def bowl(p, at, r, deep):
    """a small pool that grew out of a wall: a cup of salt with a thin lip, brim at height at[1]"""
    q = p - V(*at) + np.stack([cloud(p, 1.8, 70 + k) for k in range(3)], 1) * [0.05, 0, 0.05]
    l = np.sqrt((q[:, 0] ** 2 + q[:, 2] ** 2) / r**2 + (np.minimum(q[:, 1], 0) / deep) ** 2)
    cup = smax((l - 1) * min(r, deep), q[:, 1], 0.03)
    flat = np.hypot(q[:, 0], q[:, 2])
    lip = np.hypot(flat - r + 0.02, q[:, 1] - 0.01) - 0.045
    return smin(cup, lip, 0.04)


def cascade(p, bowls):
    d = bowl(p, *bowls[0])
    for b in bowls[1:]:
        d = np.minimum(d, bowl(p, *b))
    return d


def salt_skin(m, h, fn, lo, hi, cell, seed=0, coarse=0.32, tops=(), warm=1.0):
    """draws the body fn, colours it by age and height, and makes a coarser one to bump into"""
    p = surface(fn, lo, hi, cell, 2)
    p.uv = np.stack([np.arctan2(p.pos[:, 0], p.pos[:, 2]) * 2.2, p.pos[:, 1]], 1)

    def paint(q):
        n = cloud(q, 0.8, seed) * 0.5 + 0.5
        band = 0.5 + 0.5 * np.sin(q[:, 1] * 11 + 3.0 * cloud(q * [1, 0.2, 1], 0.7, seed + 5))
        c = blend(np.tile(SALT, (len(q), 1)), SHADE, 0.10 + 0.22 * n * ease(0.3, -0.5, p.nrm[:, 1]))
        c = blend(c, BLUSH, 0.40 * n * band * ease(2.6, 0.4, q[:, 1]) * warm)
        c = blend(c, EARTH, (0.55 * ease(0.75, -0.1, q[:, 1] + 0.35 * n) * (0.5 + 0.5 * band)) * warm)
        return c * (0.94 + 0.10 * band)[:, None]
    h.add(p, "plaster", paint(p.pos))
    if coarse:
        s = At(Model("s"), h.p, h.yaw)
        q = surface(fn, V(*lo) - 0.01, hi, coarse, 2)
        block(h.m, s.add(q, "plaster"))
    return p


def reach(fn, start, way, far=6.0):
    """how far one can go from `start` before meeting the skin of fn"""
    t = np.linspace(0, far, 600)
    d = fn(V(*start) + np.outer(t, norm(V(*way))))
    k = np.argmax(d < 0)
    return float(t[k]) if d[k] < 0 else far


# ---------------------------------------------------------------- driftwood, brass, paper


def stick(rng, a, b, r, bow=0.05, taper=0.75, knots=5, seg=8):
    """a found branch between two points: bent, knotted, silver"""
    a, b = V(*a), V(*b)
    t = np.linspace(0, 1, knots + 2)
    side = norm(np.cross(b - a, rng.normal(size=3)))
    other = np.cross(norm(b - a), side)
    l = np.linalg.norm(b - a)
    P = a + np.outer(t, b - a) + np.outer(np.sin(t * PI) * bow * l, side) + np.outer(np.sin(t * TAU) * bow * 0.35 * l * rng.uniform(-1, 1), other)
    P = curve(P, 3)
    k = rng.uniform(0, 9)
    return tube(P, lambda u: r * (1 - (1 - taper) * u) * (1 + 0.10 * np.sin(u * 17 + k) + 0.07 * np.sin(u * 31 + 2 * k)), seg)


def wood(rng, by=0.12):
    """one piece of driftwood is never the colour of the next"""
    c = BLEACHED + (SILVER_WOOD - BLEACHED) * rng.uniform(0, 1)
    return c * (1 + rng.uniform(-by, by))


def plank(rng, w, h, d):
    """a board the sea has worked on: wavering edges, worn thin at the ends"""
    p = box(w, h, d, r=min(w, d) * 0.3, div=(1, 7, 1), grain=1)
    k = rng.uniform(0, 9, 3)
    p.bend(lambda q: q + np.stack([0.06 * w * np.sin(q[:, 1] * 3.1 + k[0]) + 0.03 * w * np.sin(q[:, 1] * 8 + k[1]) * np.sign(q[:, 0]), 0 * q[:, 0], 0.15 * d * np.sin(q[:, 1] * 2.3 + k[2])], 1))
    return p.shift_uv(rng.uniform(0, 5), rng.uniform(0, 5))


def wire_twist(path, r, strands=2, pitch=9.0, seg=5, thick=None, phase=0.0):
    """brass wires wound round each other along a path"""
    P = np.asarray(path, float)
    T = norm(np.gradient(P, axis=0))
    ref = V(0, 1, 0) if abs(T[0, 1]) < 0.9 else V(1, 0, 0)
    N = norm(ref - T * (T @ ref)[:, None])
    B = np.cross(T, N)
    along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    a = along / (r * pitch) * TAU
    out = Part()
    for i in range(strands):
        q = a + i * TAU / strands + phase
        out.merge(tube(P + N * (np.cos(q) * r)[:, None] + B * (np.sin(q) * r)[:, None], thick or r, seg))
    return out


def fine(path, step):
    """the same path in even small steps"""
    P = np.asarray(path, float)
    along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    t = np.linspace(0, along[-1], max(3, int(along[-1] / step) + 1))
    return np.stack([np.interp(t, along, P[:, k]) for k in range(3)], 1)


def paper_lantern(h, r=0.13, height=0.26, hook=0.12, glow=0.55, light=0.0, reach_=6.0, long=False):
    """a lantern of oiled paper on brass hoops, hanging from the frame's origin"""
    n = 6
    prof = []
    for i in range(n * 2 + 1):
        a = i / (n * 2)
        q = r * (0.52 + 0.48 * np.sin(a * PI) ** (0.35 if long else 0.7))
        prof.append((q * (1.03 if i % 2 == 0 else 0.97), -hook - height + height * a))
    h.add(lathe(prof, 14, 3), "paper", PAPER, glow=lambda q: glow * (0.65 + 0.35 * np.sin(np.clip((q[:, 1] - q[:, 1].min()) / height, 0, 1) * PI)), phase=0.3)
    for y in (-hook, -hook - height):
        h.add(lathe([(0, y - 0.012), (r * 0.56, y - 0.012), (r * 0.58, y), (r * 0.56, y + 0.012), (0, y + 0.012)], 12), "metal", BRASS, wear=0.5)
    h.add(tube([V(0, -hook + 0.012, 0) + V(np.cos(a) * r * 0.45, np.sin(a) * 0.055, 0) for a in np.linspace(0, PI, 7)], 0.005, 4), "metal", BRASS, wear=0.5)
    h.add(rod((0, 0, 0), (0, -hook + 0.06, 0), 0.005, 4), "rope", C.cord)
    if light:
        h.lamp("lamp", (0, -hook - height * 0.5, 0), energy=light, reach=reach_)


def salt_window(s, r, rng, light=0.9, phase=0.2):
    """the one round window of a salt house: paper on a ring of driftwood, a forked twig for bars. s: a frame on the wall"""
    s.add(lathe([(0, 0), (r, 0)], 28).rot_x(PI / 2).move(0, 0, -0.03), "paper", PAPER, glow=lambda q: 0.34 + 0.10 * np.cos(q[:, 0] * 2), phase=phase)
    a = np.linspace(0, TAU, 29)[:-1]
    ring_ = np.stack([np.cos(a) * r, np.sin(a) * r, 0.02 + 0.012 * np.sin(a * 3 + 1)], 1)
    s.add(tube(ring_ * [1.03, 1.03, 1], lambda t: 0.042 * (1 + 0.16 * np.sin(t * 40)), 7, closed=True), "wood", BLEACHED * 0.9)
    trunk = curve([(-0.12 * r, -r, 0), (-0.02 * r, -0.35 * r, 0.01), (0.10 * r, 0.25 * r, 0), (0.04 * r, r, 0)], 4)
    s.add(tube(trunk, lambda t: 0.021 - 0.007 * t, 6), "wood", SILVER_WOOD)
    for P in ([(-0.03 * r, -0.4 * r, 0), (-0.42 * r, 0.02 * r, 0.01), (-0.93 * r, 0.32 * r, 0)], [(0.05 * r, 0.02 * r, 0), (0.45 * r, 0.30 * r, 0.01), (0.80 * r, 0.60 * r, 0)],
              [(0.03 * r, -0.25 * r, 0), (0.45 * r, -0.36 * r, 0.01), (0.86 * r, -0.50 * r, 0)]):
        s.add(tube(curve(P, 4), lambda t: 0.014 - 0.005 * t, 5), "wood", SILVER_WOOD)
    if light:
        s.lamp("window", (0, 0, 0.45), energy=light, reach=6.0)


def drift_doorway(s, w, tall, rng):
    """two bent posts under a crooked lintel; w: the free way between them"""
    for k in (-1, 1):
        s.add(stick(rng, (k * (w / 2 + 0.06), -0.05, 0.0), (k * (w / 2 + 0.05), tall + 0.06, 0.0), 0.062, 0.02 * k, 0.85), "wood", wood(rng))
    s.add(stick(rng, (-w / 2 - 0.24, tall + 0.08, 0.02), (w / 2 + 0.28, tall + 0.13, 0.02), 0.075, 0.03, 0.7), "wood", wood(rng))
    # behind the posts a frame of salt that closes on the round wall: without it the sky shows past the door from indoors
    a, x = np.linspace(0, PI, 15), np.linspace(1, -1, 13) * (w / 2 + 0.02)
    out = [(0.90, -0.1)] + [(0.90 * np.cos(q), tall - 0.52 + 0.90 * np.sin(q)) for q in a] + [(-0.90, -0.1)]
    way = [(q, tall - 0.15 * abs(q / x[0]) ** 2.2) for q in x[::-1]]
    s.add(extrude(out + [(x[-1], -0.1)] + way + [(x[0], -0.1)], 0.10, 0.018).move(0, 0, -0.005), "plaster", SALT * 0.97)
    ring = lambda r: [(r * np.cos(q), tall - 0.52 + r * np.sin(q)) for q in a]
    s.add(extrude([(0.88, -0.1)] + ring(0.88) + [(-0.88, -0.1), (-0.72, -0.1)] + ring(0.72)[::-1] + [(0.72, -0.1)], 0.40).move(0, 0, -0.36), "plaster", SALT * 0.95)      # and its depth, where the wall bends away


def drift_leaf(l, w, tall, rng):
    """boards from the sea, no two alike, from the hinge at x = 0 towards +x, or towards -x where w is negative; seen from both sides"""
    side, w, n = np.sign(w), abs(w), 5
    at, l = l, type("Turned", (At,), dict(add=lambda _, p, *a, **k: at.add(p if side > 0 else p.rot_y(PI), *a, **k)))(l.m)
    edge = np.cumsum(np.concatenate([[0], rng.uniform(0.75, 1.3, n)]))
    edge = edge / edge[-1] * w
    top = lambda x: tall - 0.17 * abs(2 * x / w - 1) ** 2.2
    for i in range(n):
        x, ww = (edge[i] + edge[i + 1]) / 2, edge[i + 1] - edge[i]
        hh = top(x) - rng.uniform(0, 0.02)
        l.add(plank(rng, ww - 0.010, hh, 0.045).move(x, hh / 2, rng.uniform(-0.006, 0.006)), "wood", wood(rng, 0.16))
        l.add(box(ww, hh - 0.06, 0.012, grain=0).move(x, hh / 2 - 0.02, 0), "wood", DEEP_WOOD * 0.35)
    for z in (-1, 1):
        l.add(plank(rng, 0.10, w * 0.92, 0.03).rot_z(PI / 2 + 0.05 * z).move(w / 2, tall * 0.20, z * 0.036), "wood", wood(rng) * 0.85)
        l.add(plank(rng, 0.09, w * 0.90, 0.03).rot_z(PI / 2 - 0.03 * z).move(w / 2, tall * 0.72, z * 0.036), "wood", wood(rng) * 0.85)
        for y in (0.20, 0.72):
            l.add(box(0.16, 0.035, 0.012, r=0.004).move(0.09, tall * y, z * 0.054), "metal", BRASS, wear=0.6)
        l.add(tube([V(w * 0.86 + np.cos(a) * 0.05, tall * 0.50 + np.sin(a) * 0.05, z * 0.040) for a in np.linspace(0, TAU, 13)[:-1]], 0.008, 5, closed=True), "metal", BRASS, wear=0.45)


def doorway(p, x, z0, z1, leaf, w=0.55, up=1.72):
    """distance to the way through a wall, from z0 (indoors) to z1: upright sides, a round top. It is wider behind the leaf, which has to open"""
    side = np.where(p[:, 1] > up, np.hypot(p[:, 0] - x, p[:, 1] - up), np.abs(p[:, 0] - x))
    d = np.minimum(np.maximum(side - w, p[:, 2] - z1), np.maximum(side - w - 0.14, p[:, 2] - leaf))
    return np.maximum(np.maximum(d, z0 - p[:, 2]), 0.30 - p[:, 1])


def grown_house(H, body, room, way, lo, hi, cell, seed, solid=None):
    """a body of salt that is hollow: one skin outside and in, cut in two where the door is. body, room, way: distances, below 0 in the salt, in the
    room, in the doorway. What lies round the room goes to the model of the room, the rest stays the house. solid: another body to bump into"""
    air = lambda p: np.minimum(room(p), way(p))
    cut = lambda fn: lambda p: smax(fn(p), -air(p), 0.05)
    p = surface(cut(body), lo, hi, cell, 2)
    p.uv = np.stack([np.arctan2(p.pos[:, 0], p.pos[:, 2]) * 2.2, p.pos[:, 1]], 1)
    n = cloud(p.pos, 0.8, seed) * 0.5 + 0.5
    band = 0.5 + 0.5 * np.sin(p.pos[:, 1] * 11 + 3.0 * cloud(p.pos * [1, 0.2, 1], 0.7, seed + 5))
    y = p.pos[:, 1]
    c = blend(np.tile(SALT, (len(n), 1)), SHADE, 0.10 + 0.22 * n * ease(0.3, -0.5, p.nrm[:, 1]))
    c = blend(c, BLUSH, 0.40 * n * band * ease(2.6, 0.4, y))
    out = blend(c, EARTH, 0.55 * ease(0.75, -0.1, y + 0.35 * n) * (0.5 + 0.5 * band)) * (0.94 + 0.10 * band)[:, None]
    # indoors: cleaner, a little warmer, darker where hands and feet and smoke have been
    c = blend(np.tile(SALT * V(1.0, 0.975, 0.93), (len(n), 1)), BLUSH, 0.45 * n * band)
    in_ = blend(c, EARTH, np.maximum(0.55 * ease(0.62, 0.30, y), 0.30 * n * ease(1.9, 2.9, y))) * (0.92 + 0.10 * band)[:, None]
    near = (room(p.pos) + body(p.pos))[p.idx].mean(1) < 0
    u = p.uv[:, 0][p.idx]
    seam = u.max(1) - u.min(1) > PI * 2.2            # triangles across the seam behind, where the angle starts anew
    # indoors the pattern of the plaster runs on over floor and ceiling, towards the middle: there the height alone would stretch it to nothing
    flat = p.uv - np.hypot(p.pos[:, 0], p.pos[:, 2])[:, None] * V(0, 1)
    for keep, at, col, uv in ((~near, H.h, out, p.uv), (near, H.r, in_, flat)):
        for k in (False, True):
            used, back = np.unique(p.idx[keep & (seam == k)], return_inverse=True)
            at.add(Part(p.pos[used], p.nrm[used], uv[used] + (uv[used][:, :1] < 0) * k * V(TAU * 2.2, 0), back.reshape(-1, 3)), "plaster", col[used])
    s = At(Model("s"), H.h.p, H.h.yaw)
    block(H.m, s.add(surface(cut(solid or body), V(*lo) - 0.01, hi, cell, 2), "plaster"))


def chair_at(h, rng, solid=True):
    """bent from driftwood: a low seat, a back like two reeds leaning together"""
    seat = 0.36
    for x, z, dx, dz in ((-0.17, 0.17, -0.04, 0.05), (0.17, 0.17, 0.04, 0.05)):
        h.add(stick(rng, (x + dx, -0.01, z + dz), (x, seat + 0.01, z), 0.021, 0.03, 0.85), "wood", wood(rng))
    for k in (-1, 1):      # the back legs go on up and become the back
        P = curve([(k * 0.20, -0.01, -0.26), (k * 0.165, seat * 0.6, -0.19), (k * 0.175, seat + 0.1, -0.175), (k * 0.185, 0.66, -0.235), (k * 0.11, 0.88, -0.295), (0, 0.935, -0.31)], 5)
        h.add(tube(P, lambda t: 0.022 - 0.007 * t + 0.0015 * np.sin(t * 30), 8), "wood", wood(rng))
    for x0, x1 in ((-0.06, -0.035), (0.0, 0.0), (0.06, 0.035)):
        h.add(tube(curve([(x0, seat, -0.17), (x0 * 1.15, 0.62, -0.205), (x1, 0.905, -0.302)], 4), 0.0085, 6), "wood", wood(rng))
    h.add(tube(curve([(-0.183, 0.60, -0.215), (0, 0.615, -0.250), (0.183, 0.60, -0.215)], 4), 0.011, 6), "wood", wood(rng))
    for z, y in ((0.17, 0.15), (-0.20, 0.19)):
        h.add(stick(rng, (-0.18, y, z), (0.18, y + 0.01, z), 0.012, 0.03, 0.9, 3, 6), "wood", wood(rng))
    for x in (-0.18, 0.18):
        h.add(stick(rng, (x, 0.17, 0.18), (x, 0.20, -0.20), 0.012, 0.03, 0.9, 3, 6), "wood", wood(rng))
    # a seat of plaited sea grass, sunk where one sits
    n = 11
    g = np.linspace(-1, 1, n)
    X, Z = np.meshgrid(g, g)
    q = 1 - 0.10 * np.abs(X * Z) ** 3
    sink = 0.022 * (1 - X**2) * (1 - Z**2)
    P = np.stack([X * 0.205 * q * (1 + 0.06 * Z), seat + 0.012 - sink + 0.004 * (np.arange(n)[:, None] + np.arange(n)[None] & 1), Z * 0.195 * q - 0.005], -1)
    h.add(sheet(P, (0, 1, 0)), "rope", hexcol(0xB7A67E))
    h.add(sheet(P - [0, 0.02, 0], (0, -1, 0)), "rope", hexcol(0x8E8264))
    edge = np.vstack([P[0], P[1:, -1], P[-1, -2::-1], P[-2:0:-1, 0]])
    h.add(tube(edge, 0.019, 7, closed=True), "wood", wood(rng))
    if solid:
        h.solid((0, seat / 2, 0), (0.42, seat, 0.42))
        h.solid((0, 0.64, -0.25), (0.38, 0.6, 0.06))


def rake_at(h, a, b, rng):
    """a salt rake: a long pole and a wide board"""
    a, b = V(*a), V(*b)
    d = norm(b - a)
    side = norm(np.cross(d, (0, 0, 1)))
    h.add(stick(rng, a, b, 0.017, 0.012, 0.9), "wood", wood(rng))
    p = box(0.62, 0.12, 0.024, r=0.008, grain=0)
    h.add(p.basis(side, d, np.cross(side, d)).at(a + d * 0.02), "wood", wood(rng))


def salt_basket(h, r, tall, rng):
    """a basket heaped with raked salt"""
    prof = [(0, 0), (r * 0.72, 0), (r * 0.95, tall * 0.55), (r, tall), (r * 0.93, tall), (r * 0.88, tall * 0.8), (0, tall * 0.8)]
    p = lathe(prof, 18, 0.6)
    p.bend(lambda q: q * np.stack([1 + 0.012 * np.sin(q[:, 1] / tall * 40)] * 3, 1) * [1, 0, 1] + q * [0, 1, 0])
    h.add(p, "rope", hexcol(0xA79A78))
    h.add(tube([V(np.cos(a) * r * 0.97, tall, np.sin(a) * r * 0.97) for a in np.linspace(0, TAU, 19)[:-1]], 0.014, 6, closed=True), "rope", hexcol(0x8F8262))
    for k in (-1, 1):
        h.add(tube([V(k * (r + 0.02), tall + np.sin(a) * 0.06, np.cos(a) * 0.07) for a in np.linspace(0, PI, 7)], 0.010, 5), "rope", hexcol(0x8F8262))
    q = lathe([(r * 0.92, tall * 0.9), (r * 0.62, tall * 1.18), (r * 0.25, tall * 1.42), (0, tall * 1.48)], 16, 3)
    h.add(cp.worn(q, r * 0.05, 9, 3), "plaster", SALT)
    h.post((0, 0, 0), r, tall * 1.2)


def pool_water(h, at, half, y, r=0.7):
    """still water in a pan of salt"""
    a = np.linspace(0, TAU, 33)
    c, s = np.cos(a), np.sin(a)
    k = (np.abs(c / half[0]) ** 3 + np.abs(s / half[1]) ** 3) ** (-1 / 3)
    P = np.stack([np.stack([at[0] + c * k * f, 0 * a + y, at[1] + s * k * f], 1) for f in (0.0, 1.0)])
    h.add(sheet(P, (0, 1, 0)), "metal", WATER, wear=0.0)


# ---------------------------------------------------------------- salt houses


def salt_house_a():
    """a low wide house grown together from two bodies, each closed by a pool rim; three pans lead down into the water. In the large one lanterns are
    made, the small one is a place to sleep: see _lantern_room()"""
    import home
    H = home.Home("salt_house_a", 61)
    m, rng, h = H.m, H.rng, H.h

    def rooms(p, plain=False):
        q = p + np.stack([cloud(p * [1, 0.6, 1], 0.45, k) for k in (1, 2, 3)], 1) * [0.14, 0.05, 0.14]
        a, da = loaf(q, (-0.35, -0.15), (2.25, 1.95), 2.62, 1.15, 0.55, 0.11)
        b, db = loaf(q, (2.25, -0.55), (1.30, 1.22), 1.95, 0.85, 0.45, 0.12)
        top, _ = loaf(q, (-0.45, -0.25), (2.25, 1.92), 3.25, 1.25, 0.80, 0.24)
        if plain:
            return smin(smin(a, top, 0.10), b, 0.22)
        a = smin(a, rim(q, da + 0.02, 2.57, 0.02, 0.15, 0.8, 4), 0.12)
        b = smin(b, rim(q, db + 0.02, 1.91, 0.02, 0.12, 0.8, 6), 0.10)
        return smin(smin(a, top, 0.10), b, 0.22) + 0.014 * np.sin(q[:, 1] * 11 + 2.0 * cloud(q * [1, 0.2, 1], 0.7, 5))

    room = lambda p: smax(rooms(p, True) + 0.22, 0.30 - p[:, 1], 0.03)
    door_z = 4.0 - reach(rooms, (-1.05, 1.0, 4.0), (0, 0, -1)) - 0.10
    win = V(0.45, 1.42, 4.0 - reach(rooms, (0.45, 1.42, 4.0), (0, 0, -1)) - 0.12)

    pools = [((-2.50, 1.42, 0.72), 0.40, 0.42), ((-2.82, 0.98, 1.20), 0.46, 0.46), ((-2.90, 0.56, 1.82), 0.52, 0.60)]

    def body(p):
        d = smin(rooms(p), cascade(p, pools), 0.07)
        d = smax(d, -np.maximum(np.hypot(p[:, 0] - win[0], p[:, 1] - win[1]) - 0.47, win[2] - p[:, 2]), 0.09)
        d = smin(d, step_up(p, (-0.3, 1.05), (2.45, 1.80), 0.30, 1.1, seed=11), 0.10)
        d = smin(d, step_up(p, (-0.9, 2.55), (1.65, 1.15), 0.13, 0.9, seed=14), 0.05)
        return smin(d, step_up(p, (1.75, 2.55), (1.05, 0.80), 0.20, 0.7, 0.07, seed=17), 0.05)

    grown_house(H, body, room, lambda p: doorway(p, -1.05, 0.9, 3.0, door_z), (-3.9, -1.5, -2.9), (4.2, 3.7, 4.3), 0.118, 3)
    pool_water(h, (1.75, 2.55), (0.80, 0.56), 0.215)
    for at, r_, _ in pools:
        pool_water(h, (at[0], at[2]), (r_ * 0.93, r_ * 0.93), at[1] + 0.012)
    drift_doorway(h.sub((-1.05, 0.29, door_z + 0.10)), 0.96, 1.88, rng)
    drift_leaf(H.leaf(h.sub((-1.53, 0.33, door_z + 0.03)), opens=1.62), 0.96, 1.86, rng)
    salt_window(h.sub(win + V(0, 0, 0.085)), 0.42, rng)
    # what somebody who lives here has by the door
    chair_at(h.sub((0.55, 0.31, 2.35), 0.30), rng)
    salt_basket(h.sub((-1.98, 0.29, 2.16)), 0.23, 0.29, rng)
    rake_at(h, (1.50, 0.28, 2.00), (1.38, 2.30, 1.36), rng)
    pole = curve([(-0.38, 2.50, 1.50), (-0.36, 2.78, 1.85), (-0.40, 2.82, 2.20), (-0.42, 2.74, 2.45)], 4)
    h.add(tube(pole, lambda t: 0.032 - 0.014 * t, 7), "wood", BLEACHED)
    paper_lantern(h.sub(pole[-1] - V(0, 0.01, 0)), 0.14, 0.28, 0.20, light=0.9, reach_=7.0)
    clothes(h, (1.70, 2.00, 0.85), (3.75, 2.05, 1.12), rng)
    chimney(h.sub((-1.35, 2.82, -0.9)), rng)
    h.mark("door", (-1.05, 0.30, door_z + 0.85), PI)
    h.mark("step", (-0.75, 0.13, 3.35))
    h.mark("seat", (0.55, 0.67, 2.35), 0.30)
    _lantern_room(H, room)
    return H.save(rays=32)


def on_wall(r, room, at, way):
    """a frame on the inner skin of a room: from `at` straight on in the direction `way`, looking back"""
    way = norm(V(*way))
    d = reach(lambda p: -room(p), at, way)
    return r.sub(V(*at) + way * d, np.arctan2(-way[0], -way[2]))


NEW_SIGNS = {
    "沙": [[(.1, .9), (.22, .78)], [(.03, .62), (.16, .52)], [(.04, .06), (.22, .38)], [(.62, .97), (.62, .42)], [(.45, .8), (.34, .5)], [(.8, .82), (.94, .55)], [(.9, .42), (.7, .16), (.36, .02)]],
    "云": [[(.2, .85), (.8, .85)], [(.05, .56), (.95, .56)], [(.45, .55), (.15, .1), (.8, .14)], [(.66, .36), (.9, .0)]],
}
SIX = "水山沙月云 "                                # what the worlds are called on six lanterns; the last has no word for itself


LINE = cp.hang(V(-1.97, 2.42, 0.31), V(1.30, 2.42, -0.40), 0.06, 24)      # where they hang: above every hat


def salt_lanterns():
    """six paper lanterns on a line, hung up to dry, a word on each but the last. Dark until somebody lights them; its origin is the floor below"""
    import trifles as T
    m, rng, h = build("salt_lanterns", 63)
    T.SIGNS.update(NEW_SIGNS)
    q = LINE
    h.add(tube(q, 0.006, 5), "rope", C.cord)
    d = q[-1] - q[0]
    yaw = np.arctan2(-d[2], d[0])
    for i, s in enumerate(SIX):
        o = q[2 + i * 4]
        r, tall = (0.125, 0.112, 0.13, 0.115, 0.125, 0.12)[i], (0.25, 0.27, 0.22, 0.26, 0.24, 0.25)[i]
        l = h.sub(o, yaw + rng.uniform(-0.25, 0.25))
        paper_lantern(l, r, tall, 0.07, 0.62)
        if s != " ":
            for k in (0, PI):
                p = T.sign(s, 0, 0, r * 1.15, 0.13)
                p.bend(lambda v: np.stack([np.sin(v[:, 0] / r) * r * 1.035, v[:, 1], np.cos(v[:, 0] / r) * r * 1.035], 1))
                l.sub((0, -0.07 - tall / 2, 0), k).add(p, "paper", INDIGO * 0.35)
    h.lamp("always", (-0.2, 1.75, 0.0), energy=0.9, reach=5.5)
    return m.save(rays=24, floor=None)


def _lantern_room(H, room):
    """where the lanterns of the shore are made: a bench of paper and hoops under the window, a warm stove, a bed in the small body"""
    import furniture as F
    import home
    import trifles as T
    r, rng, Y = H.r, H.rng, 0.302
    grey, pale = SILVER_WOOD * 0.95, BLEACHED * 0.9
    for o in LINE[2::4][:6]:                       # nothing to bump into, but the eye behind the traveller must not end up inside one
        r.solid(o - (0, 0.21, 0), (0.25, 0.27, 0.25))
    w = on_wall(r, room, (0.45, 1.42, 0.0), (0, 0, 1))
    _window_ring(w, 0.43)
    salt_window(w.sub((0, 0, 0.11)), 0.42, rng, light=0)
    # mats of sea grass, one over the other
    F.mat(r.sub((-0.35, Y, -0.30), 0.08), rng, 2.3, 1.25, hexcol(0xB7A67E), INDIGO)
    F.mat(r.sub((1.35, Y, -0.35), -0.05), rng, 1.0, 1.3, hexcol(0xA79A78), INDIGO * 1.3, 0.016)
    # the bench
    t = r.sub((0.56, Y, 1.00), PI)
    F.high_table(t, rng, 1.35, 0.60, 0.64, grey)
    top = t.sub((0, 0.645, 0))
    paper_lantern(Standing(top.sub((0.44, 0, 0.02))), 0.12, 0.24, 0.0, 0.40)
    hoops(top.sub((0.10, 0, -0.06)), 0.115, 0.25)
    for i in range(5):                     # sheets, cut and counted
        top.add(sheet([[(-0.19, 0, -0.13), (0.19, 0, -0.13)], [(-0.19, 0, 0.13), (0.19, 0, 0.13)]], (0, 1, 0)).rot_y(rng.uniform(-0.12, 0.12)).move(-0.26 + rng.uniform(-0.01, 0.01), 0.004 + i * 0.004, 0.02), "paper", tone_of(rng, PAPER))
    T.oil_lamp(top.sub((-0.56, 0, -0.10)), rng, BRASS, light=0.45)
    T.bowls(top.sub((-0.52, 0, 0.15)), rng, 1, 0.055, SALT, INDIGO, sticks=False)
    T.brush(top.sub((-0.52, 0, 0.15)), (0.0, 0.03, 0.0), (0.09, 0.15, 0.03), 0.006)
    for i in range(4):
        top.add(tube(curve([(0.02 + 0.05 * i, 0.004 + 0.003 * i, 0.17), (0.14 + 0.04 * i, 0.012, 0.20 - 0.02 * i), (0.30 + 0.02 * i, 0.006, 0.17)], 4), 0.0035, 4), "metal", BRASS, wear=0.4)
    F.stool(r.sub((0.52, Y, 0.40)), rng, 0.17, 0.38, pale, cushion=INDIGO)
    r.mark("seat_1", (0.52, Y + 0.40, 0.42), 0)
    r.mark("look_1", (-0.10, Y, 0.62), PI / 2 - 0.5)
    for i in range(3):                     # hoops of wire on a nail over the bench
        a = np.linspace(0, TAU, 25)[:-1]
        q = 0.10 + 0.022 * i
        w.add(tube(np.stack([0.66 + np.cos(a) * q, 0.10 - q + np.sin(a) * q, np.full(24, 0.045 + 0.008 * i)], 1), 0.0045, 4, closed=True), "metal", BRASS, wear=0.4)
    # stove, wood, and what keeps warm beside it
    F.round_stove(r.sub((-1.50, Y, -1.05), 0.62), rng, 0.23, 0.76, 2.42, color=C.brass * 0.10 + V(0.012, 0.012, 0.014), light=0)
    T.shoes(r.sub((-1.86, Y, -0.42), PI / 2), rng, ("boots",), colors=(INDIGO, DEEP_WOOD, INDIGO))
    # shelf along the back
    s = on_wall(r, room, (0.12, 1.35, 0.0), (0, 0, -1))
    s = r.sub((0.12, Y, s.point((0, 0, 0))[2] * -1 + 0.02))
    F.shelf(s, rng, 1.35, 1.30, 4, ("baskets", _folded_lanterns, "jars", _folded_lanterns), 0.29, grey)
    T.candles(s.sub((-0.40, 1.33, 0.15)), rng, 4, SALT)
    T.scroll_jar(r.sub((-0.86, Y, -1.52)), rng, 9, 0.125, 0.36, SALT, INDIGO)
    # an oar that has nothing to do here
    c = r.sub((-2.02, Y, 0.32), PI / 2)
    c.add(stick(rng, (0.0, 0.42, 0.20), (0.05, 1.98, 0.02), 0.021, 0.006, 0.9), "wood", BLEACHED * 0.95)
    c.add(box(0.15, 0.50, 0.026, 0.012, 2, div=(1, 4, 1)).rot_x(-0.10).move(0, 0.24, 0.21), "wood", BLEACHED)
    for i in range(5):
        c.add(tube([(0.044 + np.cos(a) * 0.026, 1.62 + 0.035 * i + 0.008 * a / TAU, 0.062 - 0.004 * i + np.sin(a) * 0.026) for a in np.linspace(0, TAU, 9)], 0.010, 4), "cloth", LINEN)
    r.mark("look_2", (-1.55, Y, 0.36), -PI / 2)
    # the bed in the small body, a lantern no larger than a fist over it
    F.bed(r.sub((3.08, Y, -0.93), -PI / 2), rng, 0.92, 1.78, 0.30, grey, (INDIGO, LINEN, hexcol(0xA9B6BE), hexcol(0xB9AE90)), LINEN)
    r.mark("bed_1", (2.12, Y + 0.38, -0.93), -PI / 2)
    paper_lantern(r.sub((2.35, 1.72, -0.25)), 0.075, 0.13, 0.05, 0.6)
    r.lamp("always", (2.20, 1.50, -0.42), energy=0.55, reach=3.2)
    T.books(r.sub((2.72, Y, -0.17), 0.4), rng, 4)
    # the line of lanterns is a model of its own, see salt_lanterns(): it can be lit
    r.mark("play_1_lamp_kindle", (-0.55, Y, -0.38), PI)
    r.mark("look_3", (1.15, Y, -0.28), PI)
    home.daylight(r, (-0.95, 1.55, 0.95), 1.1, 5.0)
    H.room.inside(r.point((-0.35, 0.1, -0.15)), (4.2, 3.4, 3.7))
    H.room.inside(r.point((2.3, 0.1, -0.55)), (2.3, 1.8, 2.2))


def _window_ring(w, r):
    """the collar between a round window and the wall behind it, which bends away from it"""
    w.add(lathe([(r - 0.02, 0.12), (r + 0.03, 0.13), (r + 0.07, 0.09), (r + 0.10, -0.10)][::-1], 32, 1).rot_x(PI / 2), "plaster", SALT * 0.95)


class Standing(At):
    """a frame in which a paper lantern stands on its foot instead of hanging"""

    def __init__(self, at):
        super().__init__(at.m, at.p + V(0, 0.255, 0), at.yaw, at.size)


def tone_of(rng, c, by=0.05):
    return np.asarray(c) * (1 + rng.uniform(-by, by))


def hoops(at, r, tall):
    """a lantern before it gets its paper: rings of brass wire on six ribs"""
    prof = lambda t: r * (0.52 + 0.48 * np.sin(t * PI) ** 0.7)
    for i in range(7):
        t = i / 6
        at.add(tube([V(np.cos(a) * prof(t), 0.006 + tall * t, np.sin(a) * prof(t)) for a in np.linspace(0, TAU, 19)[:-1]], 0.0036, 4, closed=True), "metal", BRASS, wear=0.45)
    for k in range(6):
        a = k * TAU / 6
        at.add(tube([V(np.cos(a) * prof(t), 0.006 + tall * t, np.sin(a) * prof(t)) for t in np.linspace(0, 1, 9)], 0.0028, 4), "metal", BRASS, wear=0.45)


def _folded_lanterns(at, w, h, d):
    """on a shelf: lanterns pressed flat, and two that stand"""
    n = int(w / 0.23)
    for i in range(n):
        x = -w / 2 + (i + 0.5) * w / n
        tall = (0.05, 0.05, 0.17, 0.05, 0.045)[(i * 2 + 1) % 5]
        r = 0.088 + 0.008 * (i % 3)
        at.add(lathe([(0, 0), (r * 0.6, 0)] + [(r * (1.0 if k % 2 else 0.9) * (1 if tall < 0.1 else 0.62 + 0.4 * np.sin(k / 9 * PI)), 0.008 + (tall - 0.016) * k / 9) for k in range(10)] + [(r * 0.6, tall), (0, tall)], 14, 1).move(x, 0.003, d / 2), "paper", PAPER * (0.92 + 0.05 * (i % 3)), glow=0.0)


def clothes(h, a, b, rng):
    """a line with two things hung out to dry"""
    a, b = V(*a), V(*b)
    line = cp.hang(a, b, 0.10, 12)
    h.add(stick(rng, (b[0] + 0.02, -0.6, b[2]), b + V(0.0, 0.12, 0), 0.035, 0.02, 0.7), "wood", wood(rng))
    h.post((b[0], 0, b[2]), 0.06, b[1])
    h.add(tube(line, 0.006, 4), "rope", C.cord)
    side = norm((b - a) * [1, 0, 1])
    out = V(-side[2], 0, side[0])
    for t0, t1, l, c, f in ((0.22, 0.48, 0.62, LINEN, 1.0), (0.56, 0.72, 0.44, INDIGO, 2.4)):
        u, v = np.meshgrid(np.linspace(0, 1, 9), np.linspace(0, 1, 7))
        P = a + (b - a) * (t0 + (t1 - t0) * u)[..., None]
        P[..., 1] -= 0.10 * 4 * (t0 + (t1 - t0) * u) * (1 - t0 - (t1 - t0) * u) + l * v
        P = P + out * (0.05 * np.sin(u * 9 + f) * (0.3 + v) + 0.02 * np.sin(u * 19 + f))[..., None]
        for w in (out, -out):
            h.add(sheet(P + w * 0.002, w), "cloth", c, sway=lambda q, y=P[..., 1].max(): np.clip((y - q[:, 1]) / l, 0, 1) * 0.5, phase=f / 3)


def chimney(h, rng):
    """a neck of salt with a brass cowl"""
    h.add(cp.worn(lathe([(0, -0.3), (0.27, -0.3), (0.20, 0.1), (0.15, 0.45), (0.17, 0.60), (0.13, 0.64), (0.10, 0.60), (0, 0.55)], 18, 2), 0.02, 3, 8), "plaster", SALT)
    for a in np.arange(3) * TAU / 3:
        h.add(rod((np.cos(a) * 0.10, 0.58, np.sin(a) * 0.10), (np.cos(a) * 0.08, 0.76, np.sin(a) * 0.08), 0.008, 5), "metal", BRASS, wear=0.6)
    h.add(lathe([(0, 0.76), (0.19, 0.72), (0.195, 0.735), (0.10, 0.83), (0.02, 0.87), (0.025, 0.90), (0, 0.92)], 18, 0.8), "metal", BRASS, wear=0.55)


def stair_line(t):
    """the outside stair of salt_house_b: angle, radius and height for t 0..1"""
    a = -0.75 - 2.35 * t
    return a, 2.62 - 0.10 * t, 0.30 + 2.42 * t


def salt_house_b():
    """a house like a stack of bowls: a stair grows up round it to a roof with a rim, a chair, and a small room for looking out, which is open below:
    from the round room one sees up into it. See _keepers_room()"""
    import home
    H = home.Home("salt_house_b", 67)
    m, rng, h = H.m, H.rng, H.h
    steps = 9

    G = 0.34                                       # as much wider than it was, so that there is a room in it

    def rooms(p, plain=False):
        q = p + np.stack([cloud(p * [1, 0.6, 1], 0.5, k + 20) for k in (1, 2, 3)], 1) * [0.10, 0.04, 0.10]
        r = np.hypot(q[:, 0], q[:, 2])
        d = r - 2.02 - G + 0.09 * np.clip(q[:, 1], -0.5, 9)
        a = pile(d, q[:, 1], -1.6, 2.72, 0.30)
        c = np.hypot(q[:, 0] - 0.35, q[:, 2] + 0.62) - 1.08 + 0.16 * np.clip(q[:, 1] - 2.6, 0, 3)
        if plain:
            return smin(a + 0.24, pile(c, q[:, 1], 1.6, 4.32, 0.60) + 0.20, 0.10)
        a = smin(a, np.where(p[:, 1] > 2.2, rim(q, d + 0.10, 2.86, 0.02, 0.15, 0.7, 24), 9), 0.10)
        b = pile(c, q[:, 1], 2.0, 4.22, 0.42)
        b = smin(b, rim(q, c + 0.03, 4.08, 0.02, 0.11, 0.8, 26), 0.10)
        cap = np.sqrt(((q - [0.35, 4.14, -0.62]) ** 2 * [1, 1.6, 1]).sum(1)) - 0.60
        return smin(a, smin(b, cap, 0.12), 0.12) + 0.012 * np.sin(q[:, 1] * 11 + 2.0 * cloud(q * [1, 0.2, 1], 0.7, 25))

    room = lambda p: smax(rooms(p, True), 0.30 - p[:, 1], 0.03)

    def stairs(p, smooth):
        a = np.arctan2(p[:, 0], p[:, 2])
        a = np.where(a > 0.6, a - TAU, a)
        t = np.clip((-0.75 - a) / 2.35, 0, 1)
        k = t if smooth else np.clip((np.floor(t * steps) + 0.5 + 0.5 * np.clip((t * steps % 1) * 7 - 6, 0, 1)) / steps, 0, 1)
        top = 0.30 + 2.42 * k
        r = np.hypot(p[:, 0], p[:, 2])
        off = np.maximum(np.maximum(-0.75 - 2.35 - a, a + 0.75), 0) * r
        d = np.maximum(r - 2.62 - G + 0.06 * p[:, 1] - 0.05 * cloud(p * [1, 0, 1], 1.1, 31), off)
        s = pile(d, p[:, 1] - top, -5, 0.0, 0.05)
        lip = np.maximum(np.hypot(d + 0.03, p[:, 1] - (0.34 + 2.42 * t)) - 0.085, off)
        return smin(s, lip, 0.05)

    door_z = 4.0 - reach(rooms, (0.45, 1.0, 4.0), (0, 0, -1)) - 0.12
    way = norm(V(-0.10, 0, 1.0))
    eye = V(0.35, 3.42, -0.62)
    win = eye + way * (3.0 - reach(rooms, eye + way * 3.0, -way) - 0.10)

    pools = [((2.30, 1.62, 0.64), 0.38, 0.40), ((2.50, 1.12, 1.26), 0.44, 0.46), ((2.46, 0.62, 2.06), 0.50, 0.62)]

    def body(p, smooth=False):
        d = smin(smin(rooms(p), stairs(p, smooth), 0.03), cascade(p, pools), 0.07)
        gap = np.hypot(p[:, 0] - np.sin(-3.1) * (2.15 + G), p[:, 2] - np.cos(-3.1) * (2.15 + G))
        d = smax(d, -np.maximum(gap - 0.46, 2.74 - p[:, 1]), 0.05)                       # where the stair comes through the rim
        q = p - win
        d = smax(d, -np.maximum(np.sqrt(np.maximum((q * q).sum(1) - (q @ way) ** 2, 0)) - 0.40, -(q @ way)), 0.08)
        d = smin(d, step_up(p, (0.2, 2.0), (1.95, 1.30), 0.30, 1.0, seed=41), 0.08)
        return smin(d, step_up(p, (0.75, 3.15), (1.35, 0.95), 0.13, 0.8, seed=44), 0.05)

    grown_house(H, body, room, lambda p: doorway(p, 0.45, 1.2, 3.4, door_z), (-3.5, -1.5, -3.5), (3.6, 4.9, 4.6), 0.115, 23, lambda p: body(p, True))
    for at, r_, _ in pools:
        pool_water(h, (at[0], at[2]), (r_ * 0.93, r_ * 0.93), at[1] + 0.012)
    drift_doorway(h.sub((0.45, 0.29, door_z + 0.10)), 0.96, 1.88, rng)
    drift_leaf(H.leaf(h.sub((0.93, 0.33, door_z + 0.03)), opens=-1.62), -0.96, 1.86, rng)
    salt_window(h.sub(win + way * 0.07, np.arctan2(way[0], way[2])), 0.36, rng)
    chair_at(h.sub((-1.14, 2.72, 0.95), -0.35), rng)
    # a pole on the roof, a line of lanterns down to the door
    top = V(1.62, 4.35, 0.74)
    h.add(stick(rng, (1.56, 2.55, 0.84), top, 0.045, 0.03, 0.6), "wood", BLEACHED)
    h.post((1.58, 2.6, 0.82), 0.06, 1.7)
    foot = V(2.05, 0, 3.15)
    h.add(stick(rng, foot + V(0, -0.7, 0), foot + V(0.05, 1.98, 0.02), 0.042, 0.03, 0.75), "wood", BLEACHED)
    h.post(foot, 0.06, 1.95)
    line = cp.hang(top - V(0, 0.08, 0), foot + V(0.05, 1.93, 0.02), 0.22, 16)
    h.add(tube(line, 0.007, 4), "rope", C.cord)
    for i, r in ((4, 0.095), (8, 0.12), (12, 0.105)):
        paper_lantern(h.sub(line[i]), r, r * 2.0, 0.09, light=0.7 if i == 8 else 0.0, reach_=6.0)
    salt_basket(h.sub((-1.10, 0.29, 2.72)), 0.21, 0.26, rng)
    salt_basket(h.sub((-1.42, 0.28, 2.40), 0.6), 0.17, 0.22, rng)
    rake_at(h, (-0.62, 0.28, 2.66), (-0.52, 2.38, 2.05), rng)
    spyglass(h.sub((-0.15, 2.72, 1.62)), rng)
    h.mark("door", (0.45, 0.30, door_z + 0.85), PI)
    h.mark("step", (0.75, 0.13, 3.75))
    h.mark("roof", (-0.55, 2.72, 1.10))
    h.mark("seat", (-1.14, 3.08, 0.95), -0.35)
    _keepers_room(H, room, win, way)
    return H.save(rays=32)


def salt_lamp():
    """the large lantern that hangs from the lookout down into the round room, dark until somebody pulls it up. Its origin is the hook in the roof"""
    m, rng, h = build("salt_lamp", 69)
    h.add(tube([(0, 0, 0), (0.004, -0.9, 0), (0, -1.62, 0)], 0.009, 6), "rope", C.cord)
    l = h.sub((0, -1.5, 0))
    paper_lantern(l, 0.25, 0.44, 0.12, 0.60)
    a = np.linspace(0, TAU, 25)[:-1]
    for y, q in ((-0.125, 0.15), (-0.56, 0.15)):
        l.add(wire_twist(np.stack([np.cos(a) * q, np.full(24, y), np.sin(a) * q], 1), 0.007), "metal", BRASS, wear=0.4)
    l.add(tube([(0, -0.57, 0), (0.004, -0.66, 0), (0, -0.74, 0)], [0.010, 0.016, 0.004], 6), "rope", INDIGO)
    h.lamp("always", (0, -1.85, 0), energy=1.1, reach=6.0)
    return m.save(rays=24, floor=None)


def _keepers_room(H, room, win, way):
    """a keeper of lamps lives here: five things on a shelf and a place left free, a lamp being cleaned, a bed; a ladder up to the lookout"""
    import furniture as F
    import home
    import trifles as T
    from inkcloud_props import paperweight
    r, rng, Y = H.r, H.rng, 0.302
    grey, pale = SILVER_WOOD * 0.95, BLEACHED * 0.9
    round_ = lambda a, high=1.0: on_wall(r, room, (0, high, 0), (np.sin(a), 0, np.cos(a)))
    foot = lambda a, d: r.sub((np.sin(a) * d, Y, np.cos(a) * d), a + PI)
    w = on_wall(r, room, (0.35, 3.42, -0.62), way)
    _window_ring(w, 0.37)
    salt_window(w.sub((0, 0, 0.13)), 0.36, rng, light=0)
    # the middle: a rug, a low round table, a lamp in pieces on it
    F.rug(r.sub((-0.22, Y, -0.10)), rng, 2.1, 2.1, "round", "braid", (hexcol(0xA79A78), INDIGO, LINEN, hexcol(0x8C93A0), hexcol(0xB9AE90)))
    t = r.sub((-0.30, Y, -0.22))
    F.round_table(t, rng, 0.42, 0.36, grey)
    top = t.sub((0, 0.365, 0))
    for i, (x, z) in enumerate(((-0.17, -0.12), (0.02, -0.24), (0.22, -0.10))):
        T.oil_lamp(top.sub((x, 0, z), i), rng, (BRASS, BRASS * 0.55, hexcol(0x7C8F86))[i], h=(0.15, 0.11, 0.18)[i])
    top.add(lathe([(0.05, 0), (0.062, 0.004), (0.075, 0.05), (0.066, 0.055), (0.05, 0.012)], 16, 0.8).move(0.14, 0, 0.15), "metal", BRASS, wear=0.6)
    top.add(rod((-0.06, 0.012, 0.20), (0.05, 0.012, 0.26), 0.009, 6), "metal", BRASS, wear=0.6)
    p = sheet([[(x, 0.012 + 0.012 * np.sin(x * 40 + z * 23), z) for x in np.linspace(-0.12, 0.12, 9)] for z in np.linspace(-0.09, 0.09, 6)], (0, 1, 0))
    top.add(p.rot_y(0.5).move(-0.17, 0, 0.13), "cloth", hexcol(0x8C93A0))
    T.bottle(top.sub((0.30, 0, 0.06)), rng, "round", 0.17, hexcol(0x8A7B45), "火", LINEN)
    F.stool(r.sub((-0.12, Y, 0.50)), rng, 0.17, 0.30, pale, cushion=INDIGO)
    r.mark("seat_1", (-0.12, Y + 0.32, 0.48), PI)
    r.mark("look_2", (0.22, Y, 0.10), PI)
    # the shelf along the wall, and what stands on it: every world one has come through, in order
    high, R0 = Y + 0.92, 1.96
    A = np.linspace(-2.32, -0.92, 29)
    on = lambda a, d, y: np.stack([np.sin(a) * d, 0 * a + y, np.cos(a) * d], 1)
    r.add(sheet(np.stack([on(A, R0 - 0.30, high), on(A, R0 + 0.10, high)]), (0, 1, 0)), "wood", BLEACHED * 0.95)
    r.add(sheet(np.stack([on(A, R0 - 0.30, high - 0.045), on(A, R0 + 0.10, high - 0.045)]), (0, -1, 0)), "wood", SILVER_WOOD * 0.7)
    r.add(tube(on(A, R0 - 0.30, high - 0.022), lambda t: 0.027 + 0.004 * np.sin(t * 60), 6), "wood", BLEACHED * 0.85)
    for a in (-2.16, -1.62, -1.08):
        r.add(stick(rng, on(np.array([a]), R0 + 0.10, high - 0.36)[0], on(np.array([a]), R0 - 0.24, high - 0.04)[0], 0.024, 0.04, 0.9, 3, 6), "wood", wood(rng))
    for a in np.linspace(A[0], A[-1], 5):
        r.sub((np.sin(a) * (R0 - 0.08), 0, np.cos(a) * (R0 - 0.08)), a).solid((0, Y + 0.48, 0), (0.55, 0.96, 0.38))
    spots = [r.sub((np.sin(a) * (R0 - 0.13), high + 0.002, np.cos(a) * (R0 - 0.13)), a + PI) for a in np.linspace(-2.18, -1.06, 6)[::-1]]
    f = spots[0]                           # a glass float on a ring of rope
    f.add(tube([(np.cos(a) * 0.055, 0.012, np.sin(a) * 0.055) for a in np.linspace(0, TAU, 17)[:-1]], 0.013, 5, closed=True), "rope", C.cord)
    T._float(f.sub((0, 0.112, 0)), 0.10, hexcol(0x6FA39B))
    f.add(sphere(0.1012, 28, 18).move(0, 0.112, 0), "paint", lambda v, y=f.p[1] + 0.112: hexcol(0x6FA39B) * (0.55 + 0.7 * np.clip((v[:, 1:2] - y) * 8 + 0.35, 0, 1)))
    _hills_in_a_dish(spots[1], rng)
    T.sand_glass(spots[2], rng, 0.24, wood=DEEP_WOOD)
    g = At(r.m, spots[3].p, spots[3].yaw, 1.45)
    paperweight(g)
    e = spots[4].sub((0, 0, 0.0))          # a painted scroll, open as far as the first mountain
    for x in (-0.105, 0.105):
        T.scroll(e, (x, 0.02, -0.02), (x, 0.25, -0.02), 0.017, PAPER, INDIGO, DEEP_WOOD)
    e.add(sheet([[(-0.10, 0.035, -0.012), (0.10, 0.035, -0.012)], [(-0.10, 0.235, -0.012), (0.10, 0.235, -0.012)]], (0, 0, 1)), "paper", SALT, glow=0.05)
    for pts, c in (([(-0.095, 0.075), (0.0, 0.075), (-0.028, 0.115), (-0.052, 0.155), (-0.068, 0.125)], 0.50), ([(-0.045, 0.065), (0.095, 0.065), (0.068, 0.115), (0.038, 0.195), (0.022, 0.175), (0.0, 0.115)], 0.22),
                   ([(-0.095, 0.045), (0.05, 0.045), (0.01, 0.068), (-0.05, 0.075)], 0.11)):
        e.add(T.flat(pts).move(0, 0, -0.0105 + 0.002 * (0.5 - c)), "paper", V(1, 1, 1.05) * c)
    e.add(T.disc(0.012, 12, -0.055, 0.205).move(0, 0, -0.010), "paper", hexcol(0xC8705A))
    q = spots[5]                           # and nothing: a ring in the dust, as wide as the foot of a lantern
    q.add(lathe([(0.135, 0.001), (0.062, 0.0016)][::1], 26, 3), "plaster", BLEACHED * 1.12)
    q.add(lathe([(0.050, 0.0016), (0, 0.0016)], 20, 3), "plaster", BLEACHED * 1.12)
    r.mark("look_1", (np.sin(-1.62) * 1.42, Y, np.cos(-1.62) * 1.42), -1.62)
    # oil under the shelf, and somebody who lives behind it
    for a, k, c in ((-2.12, 0.17, hexcol(0x6B5648)), (-1.90, 0.13, hexcol(0x8A7B45)), (-1.36, 0.16, hexcol(0x7C6A58)), (-1.14, 0.12, SHADE)):
        F.pot(foot(a, 1.72), rng, k, k * 2.0, c, LINEN if k > 0.14 else None)
    T.mouse_hole(on_wall(r, room, (0, Y + 0.05, 0), (np.sin(-1.63), 0, np.cos(-1.63))).sub((0, -0.05, 0.012)), rng, 0.1, hexcol(0x6F8C78))
    # hat and robe by the door
    k = -0.42
    T.pegs(on_wall(r, room, (0, 1.88, 0), (np.sin(k), 0, np.cos(k))).sub((0, 0, 0.02)), rng, ("hat", "bag"), 0.42, pale, (INDIGO, INDIGO, LINEN))
    r.mark("look_3", (np.sin(-0.46) * 1.45, Y, np.cos(-0.46) * 1.45), -0.42)
    # a bed along the right-hand wall
    b = r.sub((np.sin(1.72) * 1.42, Y, np.cos(1.72) * 1.42), 1.72 - PI / 2)
    F.bed(b.sub((0, 0, -0.88)), rng, 0.84, 1.72, 0.30, grey, (hexcol(0xA9B6BE), LINEN, INDIGO, hexcol(0xB9AE90)), LINEN)
    r.mark("bed_1", (np.sin(1.72) * 1.42, Y + 0.38, np.cos(1.72) * 1.42), 1.72 - PI / 2)
    # behind: a chest, and the ladder to the lookout
    F.chest(foot(2.62, 1.98), rng, 0.66, 0.40, 0.40, pale, BRASS * 0.7)
    T.candles(foot(2.62, 1.98).sub((0.05, 0.412, 0.20)), rng, 3, SALT)
    F.ladder(r.sub((0.52, Y, -0.42), 0.0), rng, 2.75, 0.36, 0.20, pale)
    r.solid((0.52, Y + 0.6, -0.50), (0.40, 1.2, 0.10))
    n = 5                                  # boards across the back of the lookout, a cushion on them
    for i in range(n):
        z = -1.02 - i * 0.105
        l = np.sqrt(max(0.90**2 - (z + 0.62) ** 2, 0.02))
        r.add(box(2 * l, 0.035, 0.098).shift_uv(rng.uniform(0, 5), 0).move(0.35, 3.02 + rng.uniform(-0.003, 0.003), z), "wood", wood(rng))
    F.pillow(r, 0.42, 0.11, 0.36, 0.02, 3.045, -1.20, INDIGO, 0.3)
    r.add(sheet([[(x, y, z + 0.012 * np.sin(x * 25)) for x in np.linspace(-0.30, 0.12, 9)] for y, z in ((3.05, -1.22), (3.06, -1.02), (3.04, -0.95), (2.86, -0.945), (2.68, -0.95))], lambda p: V(0, 0.3, -1) * np.ones((len(p), 1))), "cloth", LINEN)
    # the lamp's rope runs over a hook in the roof to a cleat by the shelf
    c = on_wall(r, room, (0, 1.45, 0), (np.sin(-2.62), 0, np.cos(-2.62)))
    end = V(np.sin(-2.62) * 1.88, 1.45, np.cos(-2.62) * 1.88)
    turn = V(-0.24, 2.44, -1.07)
    r.add(tube([(-0.05, 3.98, -0.60), turn + V(0.03, 0.06, 0.03), turn, end * [0.98, 0, 0.98] + V(0, 2.16, 0), end], 0.008, 5), "rope", C.cord)
    r.add(tube([turn + V(np.cos(a) * 0.022, np.sin(a) * 0.022 + 0.018, 0) for a in np.linspace(0, TAU, 9)[:-1]], 0.006, 5, closed=True), "metal", BRASS, wear=0.5)
    c.add(stick(rng, (-0.10, 0.0, 0.05), (0.10, 0.02, 0.05), 0.018, 0.03, 0.9, 3, 6), "wood", wood(rng))
    c.add(rod((0, 0.01, -0.03), (0, 0.01, 0.05), 0.014, 6), "metal", BRASS, wear=0.5)
    for k in range(4):                     # wound round it crosswise
        q = np.linspace(0, TAU, 21)[:-1]
        c.add(tube(np.stack([np.sin(q) * (0.066 + 0.004 * k), 0.010 + np.sin(2 * q) * 0.026, 0.060 + 0.007 * k + 0.012 * np.cos(q)], 1), 0.0075, 5, closed=True), "rope", C.cord)
    r.mark("play_1_lamp_kindle", (np.sin(-2.62) * 1.45, Y, np.cos(-2.62) * 1.45), -2.62)
    home.daylight(r, (0.35, 3.3, -0.45), 0.9, 4.5)
    home.daylight(r, (0.35, 1.5, 1.25), 0.9, 4.5)
    H.room.inside((0, 0.1, 0), (4.3, 4.3, 4.3), round=True)


def _hills_in_a_dish(at, rng):
    """the valley as one keeps it at home: a shallow glazed tray, three stones like mountains, moss, a boat no longer than a nail"""
    at.add(box(0.27, 0.030, 0.15, 0.012, 2).move(0, 0.022, 0), "paint", C.celadon, wear=0.1)
    at.add(box(0.245, 0.004, 0.125).move(0, 0.037, 0), "metal", WATER, wear=0.0)
    for k in (-1, 1):
        at.add(box(0.03, 0.012, 0.12).move(k * 0.09, 0.005, 0), "paint", C.celadon * 0.7)
    for x, z, q, t in ((-0.055, -0.02, 0.034, 0.17), (-0.01, 0.015, 0.024, 0.10), (0.075, -0.015, 0.028, 0.13)):
        p = lathe([(q * 1.2, 0), (q * 0.95, t * 0.25), (q * 0.9, t * 0.7), (q * 0.5, t * 0.94), (0, t)], 9, 0.8)
        at.add(cp.worn(p, 0.008, 22, int(t * 1000)).move(x, 0.035, z), "stone", lambda v, y=at.p[1] + t * 0.5: np.where(v[:, 1:2] > y + 0.06, hexcol(0x66774A), hexcol(0x8F9489)), wear=0.3)
    at.add(sphere(1, 6, 3).scale(0.016, 0.004, 0.006).move(0.028, 0.041, 0.042), "wood", DEEP_WOOD)


def spyglass(h, rng):
    """a brass glass on three sticks, turned to the sky"""
    for a in np.arange(3) * TAU / 3 + 0.4:
        h.add(stick(rng, (np.cos(a) * 0.24, 0, np.sin(a) * 0.24), (np.cos(a) * 0.02, 0.86, np.sin(a) * 0.02), 0.014, 0.01, 0.8, 3, 6), "wood", wood(rng))
    p = lathe([(0, -0.34), (0.026, -0.34), (0.034, -0.32), (0.026, -0.30), (0.028, -0.06), (0.036, -0.05), (0.036, 0.14), (0.046, 0.15), (0.046, 0.34), (0.056, 0.35), (0.056, 0.38), (0.045, 0.38), (0.043, 0.35), (0, 0.35)], 14)
    h.add(p.rot_x(0.75).move(0, 0.91, 0), "metal", BRASS, wear=0.3)
    h.add(sphere(0.04, 10, 6).move(0, 0.87, 0), "metal", BRASS, wear=0.5)


# ---------------------------------------------------------------- the first lamp


def keeper_lamp():
    """the first lamp ever lit, 3 m: everything the stone lamps have, still finding its shape. Salt has grown over its foot"""
    m, rng, h = build("keeper_lamp", 71)
    stone = lambda q: OLD_STONE * (0.95 + 0.16 * cloud(q, 1.6, 2) + 0.07 * np.sin(q[:, 1] * 23 + 3 * cloud(q, 1.1, 5)))[:, None]

    def six(p, r, turn=0.0):
        """distance to a worn six-sided plan"""
        a = (np.arctan2(p[:, 0], p[:, 2]) + turn + PI / 6) % (PI / 3) - PI / 6
        l = np.hypot(p[:, 0], p[:, 2])
        return l * np.cos(a) - r + 0.12 * r * (1 - np.cos(a) ** 6)

    def lamp(p):
        q = p + np.stack([cloud(p, 1.3, k + 50) for k in range(3)], 1) * 0.028
        q = q - np.outer(np.clip(q[:, 1], 0, 3) ** 2 * 0.012, [1, 0, 0.4])              # three thousand years of leaning
        y, r = q[:, 1], np.hypot(q[:, 0], q[:, 2])
        a = np.arctan2(q[:, 0], q[:, 2])
        d = pile(six(q, 0.60), y, 0.2, 0.62, 0.07)
        d = smin(d, pile(six(q, 0.45), y, 0.4, 0.74, 0.06), 0.05)
        shaft = 0.235 + 0.10 * ease(0.95, 0.62, y) + 0.09 * ease(1.30, 1.62, y) + 0.055 * np.exp(-((y - 1.10) / 0.055) ** 2)
        d = smin(d, np.maximum(r - shaft, np.maximum(0.6 - y, y - 1.62)), 0.05)
        petal = 0.055 * np.abs(np.cos(a * 4)) ** 0.7
        bowl = 0.26 + 0.28 * ease(1.44, 1.72, y)
        d = smin(d, pile(r - bowl - petal * ease(1.80, 1.55, y), y, 1.42, 1.79, 0.05), 0.04)
        d = smin(d, pile(six(q, 0.43), y, 1.70, 1.87, 0.03), 0.02)
        room = np.min([np.hypot(q[:, 0] - np.sin(k) * 0.385, (q[:, 2] - np.cos(k) * 0.385)) - 0.062 - 0.02 * ((y - 2.11) / 0.25) ** 2 for k in (np.arange(6) * PI / 3)], 0)
        d = smin(d, np.maximum(room, np.maximum(1.8 - y, y - 2.42)), 0.05)
        eave = np.clip(r / 0.80, 0, 1)
        lift = 0.13 * eave**3 * (0.35 + 0.65 * np.cos(6 * a))
        yy = y - lift
        slope = 0.80 - np.clip((yy - 2.45) / 0.44, 0, 1) ** 0.72 * 0.68
        roof = np.maximum(np.maximum(six(q, 0.0) + 0.02 - slope, 2.34 - yy), yy - 2.90)
        d = smin(d, roof * 0.8, 0.05)
        jewel = np.sqrt((q[:, 0] ** 2 + q[:, 2] ** 2) * 1.25 + (y - 2.95) ** 2 * 0.72) - 0.13
        return smin(d, jewel, 0.05)

    def salt(p):
        q = p + np.stack([cloud(p, 1.1, k + 60) for k in range(3)], 1) * [0.10, 0.04, 0.10]
        r = np.hypot(q[:, 0], q[:, 2])
        d = pile(r - 1.12 + 0.05 * q[:, 1], q[:, 1], -1.6, 0.42, 0.07)
        d = smin(d, np.hypot(r - 1.03, q[:, 1] - 0.40) - 0.075, 0.06)
        d = smin(d, pile(np.hypot(q[:, 0] - 0.25, q[:, 2] - 0.15) - 1.62, q[:, 1], -1.6, 0.17, 0.05), 0.06)
        d = smin(d, np.hypot(np.hypot(q[:, 0] - 0.25, q[:, 2] - 0.15) - 1.55, q[:, 1] - 0.15) - 0.06, 0.05)
        climb = 0.66 + 0.40 * np.clip(cloud(p * [1, 0.2, 1], 1.7, 66) + 0.15, 0, 1)
        return smin(d, np.maximum(lamp(p) - 0.035, p[:, 1] - climb), 0.09)

    p = surface(lamp, (-1.05, 0.30, -1.05), (1.05, 3.25, 1.05), 0.038, 2)
    p.uv = np.stack([np.arctan2(p.pos[:, 0], p.pos[:, 2]) * 0.8, p.pos[:, 1]], 1) * 1.6
    h.add(p, "stone", lambda q: np.clip(blend(stone(q), OLD_STONE * 1.35, 0.6 * ease(0.3, 0.9, p.nrm[:, 1])), 0, 0.8), wear=0.0)
    salt_skin(m, h, salt, (-1.75, -1.5, -1.75), (2.15, 1.45, 2.05), 0.062, 9, coarse=0, warm=0.6)
    cp.dish(m, 1.95, 1.62, 0.17)
    cp.dish(m, 1.12, 1.08, 0.42)
    m.solid_cylinder((0, 0.3, 0), 0.52, 1.4)
    m.solid_cylinder((0, 1.7, 0), 0.62, 1.4)
    # it broke once, and was bound with wire
    a = np.linspace(0, TAU * 7, 150)
    q = np.stack([np.cos(a) * 0.262, 1.215 + a / TAU * 0.021, np.sin(a) * 0.262], 1) + np.outer(np.full(150, 0.017), [1, 0, 0.4])
    h.add(tube(q, 0.0115, 5), "metal", WIRE, wear=0.45)
    h.add(tube(curve([q[-1], q[-1] + V(0.05, 0.03, 0.02), q[-1] + V(0.06, -0.02, 0.05), q[-1] + V(0.03, -0.04, 0.03)], 4), 0.009, 5), "metal", WIRE, wear=0.45)
    # the bowl of the flame, and the wax of every night it burned
    top = V(0.045, 1.87, 0.018)
    h.add(lathe([(0, 0), (0.10, 0), (0.13, 0.03), (0.215, 0.09), (0.225, 0.10), (0.205, 0.10), (0.12, 0.045), (0, 0.035)], 22, 0.8).at(top), "metal", BRASS, wear=0.6)
    h.add(cp.worn(lathe([(0.20, 0.085), (0.10, 0.075), (0.03, 0.10), (0, 0.10)], 16, 2), 0.008, 9, 2).at(top), "paint", hexcol(0xD9CDB2), wear=0.4)
    h.add(tube(curve([top + V(0, 0.09, 0), top + V(0.01, 0.15, 0.0), top + V(0.035, 0.19, 0.01)], 3), 0.012, 6), "wood", hexcol(0x2A2624))
    for i in range(13):
        a = rng.uniform(0, TAU) if i > 4 else rng.uniform(-0.8, 0.8)
        r0, l = 0.41 + rng.uniform(0, 0.03), rng.uniform(0.18, 0.52)
        P = [(r0 - 0.12, 1.885, 0), (r0 + 0.02, 1.875, 0), (r0 + 0.055, 1.80, 0), (r0 + 0.125, 1.72 if l > 0.2 else 1.76, 0)]
        P += [(r0 + 0.10, 1.62, 0), (r0 - 0.01, 1.53, 0)] if l > 0.4 else []
        w = tube(curve(P, 4), lambda t: 0.016 + 0.014 * t + 0.010 * np.sin(t * 9), 7).rot_y(a - PI / 2)
        h.add(w.move(0.03, 0, 0.01), "paint", hexcol(0xDDD2B8) * rng.uniform(0.92, 1.02), wear=0.35)
        end = V(P[-1][0], P[-1][1], 0)
        h.add(sphere(0.036, 8, 6).scale(1, 1.35, 1).at(end).rot_y(a - PI / 2).move(0.03, 0, 0.01), "paint", hexcol(0xDDD2B8), wear=0.35)
    ladder(h, (0.85, 0.40, -1.10), (0.32, 1.92, -0.42), rng)
    # a cup somebody left, and a cushion where he sits
    h.add(lathe([(0, 0), (0.035, 0), (0.05, 0.06), (0.052, 0.085), (0.045, 0.085), (0.036, 0.02), (0, 0.015)], 12).move(0.62, 0.425, 0.72), "paint", hexcol(0xA9BDB2), wear=0.1)
    seat = V(-0.08, 0.43, 0.86)
    c = box(0.42, 0.07, 0.34, r=0.034, seg=3, div=(3, 1, 3))
    h.add(cp.worn(c, 0.01, 6, 4).at(seat + V(0, 0.03, 0)), "cloth", INDIGO)
    h.mark("flame", top + V(0.02, 0.12, 0.0))
    h.mark("seat", seat + V(0, 0.065, 0.02))
    return m.save(rays=40, far=1.0)


def ladder(h, foot, top, rng):
    """for a keeper as tall as a child"""
    a, b = V(*foot), V(*top)
    d = b - a
    side = norm(np.cross(d, (0, 1, 0))) * 0.17
    b = b + d * 0.10
    for k in (-1, 1):
        h.add(stick(rng, a + side * k * 1.12, b + side * k * 0.85, 0.024, 0.012 * k, 0.85), "wood", wood(rng))
    n = 6
    for i in range(n):
        p = a + (b - a) * ((i + 0.55) / n)
        k = 1.12 - 0.27 * (i + 0.55) / n
        h.add(stick(rng, p - side * (k + 0.2), p + side * (k + 0.2), 0.015, 0.02, 0.95, 3, 6), "wood", wood(rng))
        for s in (-1, 1):
            h.add(cp.lash(p + side * s * k, side, 0.022, 2, 0.006, 8), "rope", C.cord)


# ---------------------------------------------------------------- a star, a boat, a lantern


def star_node():
    """a star one can touch, 1.2 m, its middle at the origin: clear glass cut in many faces, in it a small star of thin rays"""
    m = Model("star_node")
    n = 34
    k = np.arange(n) + 0.5
    y = 1 - 2 * k / n
    a = k * 2.39996
    r = np.sqrt(1 - y * y)
    P = np.stack([np.cos(a) * r * 0.415, np.sign(y) * np.abs(y) ** 1.05 * 0.50, np.sin(a) * r * 0.415], 1)
    P = np.vstack([P, [(0, 0.60, 0), (0, -0.60, 0)]])
    skin = hull_of(P)
    m.add(skin, "glass", hexcol(0xE3EEF2), wear=lambda q: 0.10 + 0.10 * (np.abs(q[:, 1]) > 0.4))
    core = hull_of(P * 0.60 @ V((0.8, 0, 0.6), (0, 1, 0), (-0.6, 0, 0.8)))
    m.add(core, "glass", hexcol(0xBFDDE8), wear=0.22)
    # its edges catch the light
    e = skin.pos.reshape(-1, 3, 3)
    seen = set()
    for t in e:
        for i in range(3):
            q = tuple(sorted([tuple(np.round(t[i], 4)), tuple(np.round(t[(i + 1) % 3], 4))]))
            if q not in seen:
                seen.add(q)
                m.add(tube([V(*q[0]), V(*q[1])], 0.0032, 3, caps=False), "glow", hexcol(0xCFE2EE), glow=0.22)
    m.add(icosphere(2).scale(0.085), "glow", hexcol(0xFFF0CF), glow=1.0)
    ways = np.vstack([norm(icosphere(0).pos)[:12] @ V((0.9, 0.1, 0.42), (-0.1, 1, 0), (-0.42, 0, 0.9)), [(0, 1, 0), (0, -1, 0)]])
    for i, w in enumerate(ways):
        l = 0.50 if i > 11 else 0.24 if i % 2 else 0.33
        needle = lathe([(0, 0), (0.026, 0.0), (0.012, l * 0.34), (0, l)], 5, 0.2)
        x = norm(np.cross(w, (0.3, 0.2, 0.9)))
        m.add(needle.basis(x, w, np.cross(x, w)), "glow", hexcol(0xFFE6B4), glow=lambda q: 0.95 - 0.55 * np.clip(np.linalg.norm(q, axis=1) / l, 0, 1))
    m.lamp("always", (0, 0, 0), (1.0, 0.84, 0.60), 1.1, 9.0)
    return m.save(ao=False, floor=None)


def moon_boat():
    """a small boat like the moon lying on its back, 3.8 m, bow to -z, waterline at y 0"""
    m = Model("moon_boat")
    rng = np.random.default_rng(73)
    R, mid, end = 1.92, 1.66, 1.46

    def at(t, s, skin=0.0):
        """t: -1 stern .. 1 bow. s: -1 one gunwale, 0 keel, 1 the other. skin: how far inside the hull"""
        t, s = np.broadcast_arrays(np.asarray(t, float), np.asarray(s, float))
        a = t * end
        u = np.abs(t)
        deep = 0.56 * (1 - u**2.3) ** 0.85 + 0.028 * (1 - u) ** 0.3
        wide = 0.60 * (1 - u**2.2) ** 0.95 + 0.018
        f = np.abs(s) * PI / 2
        x = np.sign(s) * np.maximum(wide - skin, 0.004) * np.sin(f) ** 0.80
        up = skin + np.maximum(deep - skin, 0) * (1 - np.cos(f) ** 0.95)
        rr = R - up
        return np.stack([x, mid - np.cos(a) * rr, -np.sin(a) * rr], -1)

    T, S = np.meshgrid(np.sin(np.linspace(-1, 1, 41) * PI / 2), np.linspace(-1, 1, 19), indexing="ij")
    out = at(T, S)
    down = lambda q: q - V(0, mid - 0.9, 0) * 1.0
    white = lambda q: blend(np.tile(hexcol(0xDFDDD6), (len(q), 1)), hexcol(0xB9C3CC), ease(0.05, -0.25, q[:, 1]) * 0.6) * (0.96 + 0.05 * np.sin(np.arctan2(q[:, 2], mid - q[:, 1]) * 46))[:, None]
    m.add(sheet(out, lambda q: q * [1, 0, 0.0] + V(0, -0.35, 0)), "paint", white, wear=0.22)
    inn = at(T, S, 0.045)
    m.add(sheet(inn, lambda q: -(q * [1, 0, 0]) + V(0, 0.35, 0)), "wood", lambda q: BLEACHED * (0.82 + 0.10 * np.sin(q[:, 0] * 60))[:, None])
    for s in (-1, 1):      # the gunwale, with a line of brass let in
        t = np.sin(np.linspace(-1, 1, 41) * PI / 2)
        g = (at(t, s) + at(t, s, 0.045)) / 2
        m.add(tube(g + V(0, 0.004, 0), lambda u: 0.030 * (0.45 + 0.55 * np.sin(u * PI)), 7, oval=(0.7, 1.1)), "wood", BLEACHED * 1.02)
        m.add(tube(at(t[3:-3], s * 0.86) + V(s * 0.004, 0, 0), 0.0075, 5), "metal", BRASS, wear=0.3)
    for t in (-0.42, -0.2, 0.02, 0.24, 0.46):
        m.add(tube(at(t, np.linspace(-0.96, 0.96, 13), 0.055), 0.016, 6), "wood", SILVER_WOOD)
    for i in range(5):     # floor boards
        x = (i - 2) * 0.125
        l = 0.80 - 0.10 * abs(i - 2)
        m.add(box(0.115, 0.02, l * 2, r=0.006).shift_uv(rng.uniform(0, 5), i).move(x, -0.045, 0.0), "wood", wood(rng))
    # the thwart, its cushion, a small deck at each horn
    for z, w in ((0.42, 0.28), (-0.62, 0.20)):
        t = -np.arcsin(z / 1.55) / end
        half = float(at(t, 0.80)[0]) - 0.03
        y = float(at(t, 0.80)[1])
        m.add(box(half * 2, 0.032, w, r=0.01).move(0, y, z), "wood", BLEACHED)
        if z > 0:
            m.add(cp.worn(box(0.42, 0.075, 0.27, r=0.036, seg=3, div=(3, 1, 3)), 0.008, 6, 2).move(0, y + 0.052, z), "cloth", INDIGO)
            m.mark("seat", (0, y + 0.085, z))
    tip = at(1.0, 0.0)
    m.add(tube(curve([at(0.97, 0.0) + V(0, 0.01, 0), tip, tip + V(0, 0.10, 0.02), tip + V(0, 0.16, 0.08), tip + V(0, 0.14, 0.145)], 5), lambda u: 0.024 - 0.013 * u, 7), "metal", BRASS, wear=0.35)
    paper_lantern(At(m, tip + V(0, 0.14, 0.145)), 0.105, 0.22, 0.10, 0.6, 0.8, 7.0)
    m.mark("lantern", tip + V(0, -0.08, 0.145))
    back = at(-1.0, 0.0)
    m.add(sphere(0.032, 10, 7).at(back + V(0, 0.02, 0)), "metal", BRASS, wear=0.35)
    # a paddle laid along the side
    a, b = V(0.30, 0.02, 0.95), V(0.36, 0.30, -0.85)
    d = norm(b - a)
    m.add(rod(a, b, 0.016, 7), "wood", SILVER_WOOD)
    q = box(0.13, 0.46, 0.018, r=0.008, div=(2, 4, 1))
    q.bend(lambda p: p * np.stack([1 - 0.35 * (p[:, 1] / 0.23) ** 2, 1 + 0 * p[:, 0], 1 + 0 * p[:, 0]], 1))
    side = norm(np.cross(d, (0.8, 1, 0)))
    m.add(q.basis(side, d, np.cross(side, d)).at(b - d * 0.05), "wood", BLEACHED)
    m.add(cp.coil(0.10, 3, 0.011, 2, 5).move(-0.16, -0.03, -0.95 + 0.42), "rope", C.cord)
    ts = np.array([-0.75, -0.45, 0, 0.45, 0.75])
    for s in (-1, 1):
        m.solid_hull(np.vstack([at(ts, s * k, i) for k, i in ((1.0, 0.0), (0.62, 0.0), (1.0, 0.09), (0.62, 0.09))]))
    m.solid_hull(np.vstack([at(ts, k) for k in (-0.62, 0, 0.62)] + [np.array([(x, -0.035, z) for x in (-0.3, 0.3) for z in (-0.8, 0.8)])]))
    return m.save(rays=40, far=0.8, floor=None)


def float_lantern():
    """a folded paper boat, 0.7 m, with a round lantern for a passenger. Waterline at y 0"""
    m = Model("float_lantern")
    L, W, H = 0.36, 0.155, 0.20

    def hull(t, v, k):
        """t -1..1 stern to bow, v 0 keel .. 1 edge, k the side. A sheet with two folds, so its edge dips in the middle"""
        u = np.abs(t)
        top = 0.095 + 0.115 * u**1.3
        foot = -0.045 + 0.055 * u**3
        x = k * (W * (1 - u**1.7)) * (0.42 + 0.58 * v) * np.minimum(1, 0.25 + v * 6)
        return np.stack([x, foot + (top - foot) * v, -t * (L * (0.80 + 0.20 * v))], -1)

    tt, vv = np.meshgrid(np.linspace(-1, 1, 17), np.linspace(0, 1, 6))
    paper = hexcol(0xEFE6D2)
    lit = lambda q: 0.16 + 0.50 * np.exp(-(q[:, 2] / 0.13) ** 2) * np.clip(1.2 - np.abs(q[:, 1] - 0.05) * 5, 0, 1)
    for k in (-1, 1):
        P = hull(tt, vv, k)
        m.add(sheet(P, (k, 0, 0)), "paper", paper, glow=lit, phase=0.1)
        # the edge is folded over once, the way paper boats are
        e = hull(tt[-1], 1.0, k)
        f = hull(tt[-1], 0.72, k) + V(k * 0.009, 0, 0)
        m.add(sheet(np.stack([f, e + V(k * 0.004, 0.002, 0)]), (k, 0, 0)), "paper", paper * 0.96, glow=lambda q: lit(q) * 0.6, phase=0.1)
    a = np.linspace(-0.86, 0.86, 9)      # the paper floor, dry
    m.add(sheet(np.stack([hull(a, 0.30, -1), hull(a, 0.30, 1)]), (0, 1, 0)), "paper", paper * 0.9, glow=0.18)
    for k in (-1, 1):      # the two folded peaks fore and aft of the lantern
        z = -k * 0.115
        q = np.array([[(-0.10, 0.05, z * 1.0), (0.0, 0.245, z * 1.25), (0.10, 0.05, z * 1.0)], [(-0.012, 0.055, z * 2.55), (0, 0.10, z * 2.45), (0.012, 0.055, z * 2.55)]])
        m.add(flat_normals(sheet(q, (0, 1, 0))), "paper", paper, glow=lit, phase=0.3)
    h = At(m, (0, 0.335, 0))
    n = 6
    prof = [(0.112 * (0.50 + 0.50 * np.sin(i / 12 * PI) ** 0.6) * (1.03 if i % 2 == 0 else 0.97), 0.055 + 0.235 * i / 12) for i in range(n * 2 + 1)]
    m.add(lathe(prof, 16, 3), "paper", PAPER, glow=lambda q: 0.55 + 0.45 * np.exp(-((q[:, 1] - 0.14) / 0.07) ** 2), phase=0.2)
    for y in (0.05, 0.29):
        m.add(lathe([(0.045, y - 0.007), (0.060, y - 0.007), (0.060, y + 0.008), (0.045, y + 0.008)], 14), "metal", BRASS, wear=0.4)
    m.add(tube([V(np.cos(b) * 0.055, 0.295 + np.sin(b) * 0.085, 0) for b in np.linspace(0, PI, 11)], 0.0045, 5), "metal", BRASS, wear=0.4)
    m.lamp("lamp", (0, 0.24, 0), energy=0.9, reach=5.0)
    m.mark("name", (0, 0.42, 0))
    return m.save(rays=32, far=0.4, floor=None)


def chair_small():
    m, rng, h = build("chair_small", 79)
    chair_at(h, rng)
    h.mark("seat", (0, 0.36, 0))
    return m.save(far=0.6)


# ---------------------------------------------------------------- rail and bridge


def wick_rail():
    """a piece of railing of twisted brass wire, 0.9 m high, 24 degrees of a circle of 7 m whose middle lies 7 m behind it (+z)"""
    m = Model("wick_rail")
    R, half = 7.0, np.radians(12)
    on = lambda a, y, out=0.0: np.stack(np.broadcast_arrays((R + out) * np.sin(a), np.asarray(y, float), R - (R + out) * np.cos(a)), -1)
    a = np.linspace(-half, half, 90)
    m.add(wire_twist(on(a, 0.90 + 0.012 * np.sin(a * 40)), 0.017, 3, 8.0, 6, 0.0155), "metal", WIRE, wear=0.35)
    m.add(wire_twist(on(a, 0.10 + 0.006 * np.sin(a * 60 + 1)), 0.010, 2, 9.0, 5), "metal", WIRE, wear=0.5)
    posts = np.linspace(-half, half, 4)
    for i, p in enumerate(posts):
        l = 0.14 if i in (0, 3) else 0.05
        y = np.linspace(-0.45, 0.90 + l, 40)
        path = on(p + 0.0012 * np.sin(y * 7 + i), y, 0.010 * np.sin(y * 5 + i * 2))
        m.add(wire_twist(path, 0.0165 if i in (0, 3) else 0.012, 3, 9.0, 6, 0.0145 if i in (0, 3) else 0.0105, i), "metal", WIRE, wear=0.45)
        # each post ends in a curl; the outer ones hook into the next piece
        t = np.linspace(0, 1, 18)
        k = 1 if i < 2 else -1
        q = on(p, 0.90 + l)
        tang = V(np.cos(p), 0, np.sin(p)) * k
        c = q + V(0, 0.0, 0) + tang * 0.045
        g = [c - tang * np.cos(u * 4.9) * 0.045 * (1 - 0.6 * u) + V(0, 1, 0) * np.sin(u * 4.9) * 0.055 * (1 - 0.6 * u) for u in t]
        m.add(tube(g, lambda u: 0.013 * (1 - 0.45 * u), 6), "metal", WIRE, wear=0.35)
        for y0 in (0.10, 0.885):
            m.add(cp.lash(on(p, y0), (0, 1, 0), 0.030, 4, 0.0055, 10), "metal", WIRE * 0.9, wear=0.55)
    # between the posts one long wire bent into flames: up, round and down again
    for i in range(3):
        a0, a1 = posts[i], posts[i + 1]
        w = (a1 - a0)
        am = (a0 + a1) / 2
        for k in (-1, 1):
            f = [(0.0, 0.10), (0.30, 0.20), (0.36, 0.40), (0.16, 0.62), (0.0, 0.79), (-0.055, 0.70), (0.03, 0.60), (0.11, 0.66), (0.07, 0.72)]
            P = np.array([on(am + k * x * w, y, 0.012 * k) for x, y in f])
            m.add(tube(curve(P, 6), 0.0088, 6), "metal", WIRE, wear=0.35)
            f = [(0.495, 0.55), (0.40, 0.66), (0.30, 0.80), (0.38, 0.89)]
            m.add(tube(curve(np.array([on(am + k * x * w, y) for x, y in f]), 5), 0.007, 5), "metal", WIRE, wear=0.4)
        m.add(cp.lash(on(am, 0.112), (0, 1, 0), 0.016, 3, 0.005, 8), "metal", WIRE * 0.9, wear=0.55)
        m.add(sphere(0.026, 10, 7).scale(1, 1.5, 1).at(on(am, 0.42)), "glass", hexcol(0xE8CF9A), wear=0.8)
        m.add(rod(on(am, 0.455), on(am, 0.79), 0.0035, 4), "metal", WIRE, wear=0.4)
    for i in range(3):
        c = (posts[i] + posts[i + 1]) / 2
        q = on(c, 0.45)
        m.solid_box(q, (R * (posts[i + 1] - posts[i]) + 0.02, 0.95, 0.08), -c)
    return m.save(far=0.3)


def salt_bridge():
    """14 m along z, 1.5 m wide between its lips, 1.5 m high in the middle: the rim of a salt pool that went on growing over nothing"""
    m, rng, h = build("salt_bridge", 83)
    HALF = 7.0
    line = lambda z: 0.30 * np.sin(z * 0.42)
    crown = lambda z: 1.50 * np.clip(1 - (z / 6.9) ** 2, 0, 1) ** 0.85 + 0.10

    def body(p, deck_only=False):
        q = p + np.stack([cloud(p * [1, 0.7, 1], 0.8, k + 80) for k in range(3)], 1) * [0.10, 0.03, 0.05]
        z = q[:, 2]
        u = np.clip(np.abs(z) / HALF, 0, 1)
        x = q[:, 0] - line(z)
        lobe = np.abs(np.sin(z * 1.45 + np.where(x > 0, 0.0, 1.3) + 0.4 * np.sin(z * 0.7)))
        half = 0.84 + 0.17 * lobe**0.6 + 0.55 * u**4
        y = p[:, 1] - crown(z)
        thick = 0.10 + 0.80 * u**2.2
        end = (np.abs(z) - HALF - 0.1)
        d = np.maximum(np.abs(x) - half, end)
        slab_ = pile(d, y, -9, 0.0, 0.05)
        under = -(y + thick + 0.16 * (1 - (x / half) ** 2) + 0.10 * cloud(p * [1, 0, 1], 0.9, 85))
        a = smax(slab_, under, 0.10)
        tall = 0.09 + 0.08 * lobe
        lips = np.sqrt((np.abs(x) - half + 0.05) ** 2 + (np.maximum(np.abs(y - 0.04) - tall, 0)) ** 2) - 0.062
        a = smin(a, np.maximum(lips, end), 0.07)
        if not deck_only:                                                            # what has dripped from it
            s = (z * 1.9) % 1 - 0.5
            row = np.floor(z * 1.9)
            l = 0.16 + 0.85 * np.abs(np.sin(row * 2.7)) * (0.35 + u) * (np.abs(z) < 6.2)
            side = np.where(row % 2 > 0, 1, -1) * half * (0.80 + 0.12 * np.sin(row * 5.1))
            fall = -(y + thick * 0.5)
            t = np.clip(fall / np.maximum(l + thick * 0.5, 0.05), 0, 1)
            drop = np.hypot(x - side, s / 1.9) - 0.15 * (1 - t) ** 0.8
            a = smin(a, np.maximum(drop, np.maximum(-fall, fall - l - thick * 0.5)), 0.09)
        for k in (-1, 1):
            b = step_up(p, (line(k * HALF) + 0.15 * k, k * 6.7), (1.75, 1.05), 0.14, 0.95, 0.05, 90 + k)
            a = smin(a, b, 0.08)
            a = smin(a, step_up(p, (line(k * HALF) - 0.25 * k, k * 7.35), (2.35, 1.0), 0.05, 0.95, 0.04, 95 + k), 0.06)
        return a

    lo, hi = (-2.9, -1.5, -8.7), (2.9, 2.2, 8.7)
    salt_skin(m, h, body, lo, hi, 0.108, 84, coarse=0, warm=0.7)
    s = At(Model("s"), h.p, h.yaw)
    block(m, s.add(surface(lambda p: body(p, True), V(*lo) - 0.01, hi, 0.40, 2), "plaster"))
    # a lantern on a bent stick at each end
    for k in (-1, 1):
        x = line(k * 6.3) + k * 1.22
        P = curve([(x, -0.4, k * 6.2), (x + 0.03 * k, 0.9, k * 6.22), (x + 0.05 * k, 1.75, k * 6.15), (x - 0.10 * k, 2.02, k * 6.05), (x - 0.30 * k, 1.98, k * 5.98)], 5)
        h.add(tube(P, lambda t: 0.040 - 0.021 * t + 0.003 * np.sin(t * 40), 8), "wood", BLEACHED)
        paper_lantern(h.sub(P[-1] - V(0, 0.01, 0)), 0.115, 0.24, 0.12, light=0.9, reach_=7.0)
        h.post((x, 0, k * 6.2), 0.06, 1.8)
    return m.save(rays=32, far=1.2)


# ---------------------------------------------------------------- the stand of the painted world


def scroll_stand():
    """a low table of black lacquer with rising ends, 2.4 m along x; on it the painting, half unrolled. The hills go on the bare paper at `land`"""
    m = Model("scroll_stand")
    rng = np.random.default_rng(89)
    lac, edge_c = hexcol(0x24201F), hexcol(0x5B3A2C)
    top, L, D = 0.46, 1.20, 0.56
    black = lambda q: blend(np.tile(lac, (len(q), 1)), edge_c, 0.30 * ease(0.3, 0.9, cloud(q, 7, 3)))
    # the board: one profile pushed through, its ends turned up like wings
    up = [(-L, top + 0.115), (-L + 0.035, top + 0.125), (-L + 0.10, top + 0.045), (-L + 0.20, top), (L - 0.20, top), (L - 0.10, top + 0.045), (L - 0.035, top + 0.125), (L, top + 0.115)]
    low = [(L - 0.045, top + 0.02), (L - 0.13, top - 0.045), (-L + 0.13, top - 0.045), (-L + 0.045, top + 0.02)]
    m.add(extrude(low[::-1] + up[::-1], D * 2, 0.010, crease=0.35).move(0, 0, -D), "paint", black, wear=0.10)
    m.add(box(2 * L - 0.40, 0.022, 0.012).move(0, top - 0.022, -D - 0.002), "metal", BRASS, wear=0.5)
    m.add(box(2 * L - 0.40, 0.022, 0.012).move(0, top - 0.022, D + 0.002), "metal", BRASS, wear=0.5)
    # legs that swell, turn in and end in a curl, with an apron cut like a cloud between them
    leg = curve([(0.0, top - 0.04), (0.0, 0.30), (0.055, 0.20), (0.035, 0.09), (-0.035, 0.035), (-0.07, 0.0), (0.05, 0.0), (0.105, 0.055), (0.125, 0.16), (0.135, 0.28), (0.20, 0.36), (0.30, top - 0.04)], 4)
    leg = leg[np.r_[True, np.linalg.norm(np.diff(leg, axis=0), axis=1) > 1e-6]]
    for sx in (-1, 1):
        for z in (-D + 0.05, D - 0.05):
            p = extrude(leg[::-1], 0.055, 0.010)
            p.move(-0.02, 0, -0.0275)
            if sx > 0:
                p.scale(-1, 1, 1)
            m.add(p.move(sx * (L - 0.24), 0, z), "paint", black, wear=0.10)
            m.solid_box((sx * (L - 0.20), top / 2, z), (0.16, top, 0.08))
        a = curve([(-D + 0.08, top - 0.04), (-D + 0.10, 0.34), (-0.26, 0.36), (-0.17, 0.32), (-0.06, 0.345), (0, 0.31), (0.06, 0.345), (0.17, 0.32), (0.26, 0.36), (D - 0.10, 0.34), (D - 0.08, top - 0.04)], 4)
        m.add(extrude(a, 0.03, 0.006).rot_y(PI / 2).move(sx * (L - 0.20) - 0.015, 0, 0), "paint", black, wear=0.10)
        m.add(box(0.045, 0.035, 2 * D - 0.12, r=0.01).move(sx * (L - 0.22), 0.055, 0), "paint", black, wear=0.2)
    for sz in (-1, 1):
        a = curve([(-L + 0.32, top - 0.04), (-L + 0.42, 0.36), (-0.55, 0.385), (-0.36, 0.345), (-0.16, 0.375), (0, 0.335), (0.16, 0.375), (0.36, 0.345), (0.55, 0.385), (L - 0.42, 0.36), (L - 0.32, top - 0.04)], 4)
        m.add(extrude(a, 0.028, 0.006).move(0, 0, sz * (D - 0.05) - 0.014), "paint", black, wear=0.10)
    # brass at the corners
    for sx in (-1, 1):
        for sz in (-1, 1):
            m.add(box(0.10, 0.022, 0.016, r=0.004).rot_z(-sx * 0.55).move(sx * (L - 0.075), top + 0.005, sz * (D + 0.002)), "metal", BRASS, wear=0.45)
    # the painting: silk, a gold thread, paper
    y = top + 0.006
    x0, x1, half = -1.00, 0.62, 0.50
    lie = lambda x: y + 0.05 * ease(-0.86, -1.02, x) + 0.0035 * np.sin(x * 9)
    silk = lambda q: blend(np.tile(hexcol(0x6F8A8C), (len(q), 1)), hexcol(0xB7A877), 0.55 * (np.sin(q[:, 0] * 70) * np.sin(q[:, 2] * 70) > 0.35))
    xs, zs = np.meshgrid(np.linspace(x0, x1, 82), np.linspace(-half, half, 52))
    m.add(sheet(np.stack([xs, lie(xs), zs], -1), (0, 1, 0)), "cloth", silk)
    px0, ph = -0.80, 0.425
    xs, zs = np.meshgrid(np.linspace(px0, x1, 64), np.linspace(-ph, ph, 40))
    P = np.stack([xs, lie(xs) + 0.002, zs], -1)

    # what is painted on it, and the light it gives: shaders/solid/inkscroll.gdshader
    m.add(sheet(P, (0, 1, 0)), "inkscroll", hexcol(0xE6DCC4))
    for z in (-ph, ph):
        m.add(tube(np.stack([np.linspace(px0, x1, 20), lie(np.linspace(px0, x1, 20)) + 0.003, np.full(20, z)], 1), 0.0035, 4), "metal", C.gold, wear=0.3)
    m.add(tube(np.stack([np.full(9, px0), lie(np.full(9, px0)) + 0.003, np.linspace(-ph, ph, 9)], 1), 0.0035, 4), "metal", C.gold, wear=0.3)
    # what is still rolled up, and the rod at the free end
    n = 60
    a = np.linspace(0, TAU * 4.5, n * 2)
    r = 0.115 - 0.011 * a / TAU
    roll = lambda z: np.stack([x1 + 0.012 + np.sin(a) * r * -1.0, y + 0.115 - np.cos(a) * r, 0 * a + z], 1)
    cut = n
    m.add(sheet(np.stack([roll(-half)[:cut], roll(half)[:cut]]), lambda q: q - V(x1 + 0.012, y + 0.115, 0)), "cloth", silk)
    for s in (-1, 1):
        face = np.stack([roll(s * half), roll(s * half) - (roll(s * half) - V(x1 + 0.012, y + 0.115, s * half)) * [0.10, 0.10, 0]])
        m.add(sheet(face, (0, 0, s)), "paper", hexcol(0xD9CDB0))
        m.add(lathe([(0, 0), (0.030, 0), (0.030, 0.05), (0.042, 0.055), (0.045, 0.085), (0.032, 0.105), (0, 0.108)], 16).rot_x(PI / 2 * s).move(x1 + 0.012, y + 0.115, s * (half - 0.03)), "paint", hexcol(0x3A2A24), wear=0.2)
        m.add(lathe([(0, 0), (0.017, 0), (0.017, 0.06), (0.024, 0.065), (0.024, 0.09), (0.014, 0.10), (0, 0.10)], 12).rot_x(PI / 2 * s).move(x0 - 0.005, lie(x0) + 0.012, s * (half - 0.03)), "paint", hexcol(0x3A2A24), wear=0.2)
    m.add(rod((x0 - 0.005, lie(x0) + 0.012, -half - 0.01), (x0 - 0.005, lie(x0) + 0.012, half + 0.01), 0.017, 10), "paint", hexcol(0x3A2A24), wear=0.2)
    m.add(tube(curve([(x0 - 0.02, lie(x0) + 0.02, -0.12), (x0 - 0.14, y + 0.13, -0.03), (x0 - 0.20, y + 0.05, 0.05), (x0 - 0.23, y - 0.14, 0.09), (x0 - 0.22, y - 0.24, 0.10)], 5), 0.006, 5), "rope", hexcol(0x8A9A98))
    m.add(tube(curve([(x0 - 0.02, lie(x0) + 0.02, 0.12), (x0 - 0.12, y + 0.12, 0.05), (x0 - 0.20, y + 0.05, 0.055), (x0 - 0.235, y - 0.10, 0.07), (x0 - 0.23, y - 0.19, 0.06)], 5), 0.006, 5), "rope", hexcol(0x8A9A98))
    # two bars of jade keep the paper flat
    for z in (-0.47, 0.47):
        m.add(box(0.26, 0.026, 0.038, r=0.009, seg=2).rot_y(0.04 * np.sign(z)).move(-0.70 if z < 0 else 0.30, y + 0.016, z), "paint", hexcol(0x9CB8A4), wear=0.05)
    m.solid_box((0, top - 0.02, 0), (2 * L - 0.1, 0.05, 2 * D))
    m.solid_box((x1 + 0.012, y + 0.11, 0), (0.22, 0.22, 2 * half))
    m.mark("land", (-0.09, y + 0.004, 0), 0.0)
    return m.save(rays=40, far=0.5)


# ---------------------------------------------------------------- vessels: what somebody sees who has stepped into a small thing


def giant(part, k=0.02):
    """grain and stains as large as everything else is"""
    part.uv = part.uv * k
    return part


def within(profile, seg=72, crease=0.5, start=0.0, end=TAU):
    """a turned wall whose fair side looks inward"""
    return giant(lathe(profile, seg, crease, start, end).invert())


class Wall:
    """the inside of something round: r(y). Things are painted on it by angle and height; angle 0 is north (-z), growing to the east"""

    def __init__(self, profile):
        self.P = np.asarray(profile, float)

    def r(self, y):
        return np.interp(y, self.P[:, 1], self.P[:, 0])

    def at(self, a, y, off=0.0):
        a, y = np.broadcast_arrays(np.asarray(a, float), np.asarray(y, float))
        r = self.r(y) - off
        return np.stack([np.sin(a) * r, y, -np.cos(a) * r], -1)

    def patch(self, A, Y, off=0.6):
        """a piece laid on the wall through a grid of angles and heights"""
        return giant(sheet(self.at(A, Y, off), lambda q: -q * [1, 0, 1]))

    def stroke(self, points, width, off=0.6, per=6):
        """a brush stroke through (angle, y): width in metres, a number or a function of 0..1"""
        q = curve([(a, y, 0) for a, y in points], per)
        t = np.linspace(0, 1, len(q))
        w = (width(t) if callable(width) else np.full(len(q), float(width))) / 2
        d = np.gradient(q[:, :2] * [135, 1], axis=0)
        n = np.stack([-d[:, 1], d[:, 0]], 1) / np.maximum(np.hypot(*d.T), 1e-6)[:, None]
        A = np.stack([q[:, 0] - n[:, 0] * w / 135, q[:, 0] + n[:, 0] * w / 135])
        Y = np.stack([q[:, 1] - n[:, 1] * w, q[:, 1] + n[:, 1] * w])
        return self.patch(A, Y, off)

    def blade(self, a, y, turn, length, width, off=0.7, seg=5, blunt=0.55):
        """a leaf or a petal from (a, y) on, pointing `turn` away from upright"""
        t = np.linspace(0, 1, seg + 1)
        w = width / 2 * np.sin(PI * t**blunt) ** 0.8
        c, s = np.cos(turn), np.sin(turn)
        u, v = np.stack([-w, w]), np.stack([t * length] * 2)
        return self.patch(a + (u * c + v * s) / 135, y + v * c - u * s, off)


def mirrored(m, w, a0, y0, wide, tall, lean, rows, tone_, off=1.2):
    """the window of a room mirrored in old glass: bowed like the wall it lies on, its bars and edges soft, its foot lost in the glass.
    With sharp edges it would be a card that hangs in the sky"""
    s, t = np.meshgrid(np.linspace(-1, 1, 19), np.linspace(-1, 1, 8 * rows + 1))
    a = a0 + wide * s * (1 - 0.16 * t * t) * (1 - 0.14 * t) + lean * (0.5 + 0.5 * t) ** 2 + 0.05 * wide * np.sin(t * 5.0 + s * 1.5)
    y = y0 + tall * (0.5 + 0.5 * t * (1 + 0.09 * (1 - s * s))) + 0.015 * tall * np.sin(s * 4.0 + 1)
    bar_ = np.minimum(np.abs(s), 1)
    row = (0.5 + 0.5 * t) * rows
    row = np.where((row > 0.5) & (row < rows - 0.5), np.abs(row - np.round(row)), 1.0)
    lit = ease(0.0, 0.17, bar_) * ease(0.0, 0.26, row) * ease(1.0, 0.74, np.abs(s)) * ease(1.0, 0.80, np.abs(t)) * (0.42 + 0.58 * ease(-1.0, 0.7, t + 0.35 * s))
    lit = lit.ravel()
    m.add(w.patch(a, y, off), "glass", hexcol(0xF4F5EA) * (tone_ * lit)[:, None], wear=lit)


def sheen(m, w, points, wide, milk, color, off=0.8, per=5):
    """a line of light in glass that swells and melts away, soft on both sides: sharp and even it would be a wire in the sky, or a trail of smoke"""
    q = curve([(a, y, 0) for a, y in points], per)[:, :2]
    t = np.linspace(0, 1, len(q))
    d = np.gradient(q * [135, 1], axis=0)
    d = d / np.maximum(np.hypot(*d.T), 1e-6)[:, None]
    side = np.array([-1.0, 0.0, 1.0])[:, None]
    b = wide * np.sin(PI * np.clip(t, 0.02, 0.98)) ** 0.7
    lit = (1 - np.abs(side)) * np.sin(PI * t) ** 1.2 * milk * (1 + 0.3 * np.sin(t * 13 + q[0, 0] * 5))
    m.add(w.patch(q[:, 0] - side * b * d[:, 1] / 135, q[:, 1] + side * b * d[:, 0], off), "glass", color, wear=lit.ravel())


def vessel_bottle():
    """green glass: shoulders that close to a neck and a cork 190 m up, bubbles, a window mirrored on the shoulder, a paper label outside"""
    m = Model("vessel_bottle")
    rng = np.random.default_rng(101)
    prof = curve([(112, -16, 0), (131, -9, 0), (141, 8, 0), (144, 36, 0), (142, 64, 0), (131, 92, 0), (108, 117, 0), (80, 135, 0), (55, 149, 0), (39, 163, 0), (32, 178, 0), (30, 196, 0), (31, 206, 0)], 3)[:, :2]
    w = Wall(prof)
    green = hexcol(0x74B48F)
    m.add(within(prof, 60, 3), "glass", lambda q: blend(blend(np.tile(green * 0.75, (len(q), 1)), hexcol(0x9FD2B0), ease(10, 70, q[:, 1])), green * 0.7, ease(92, 135, q[:, 1])), wear=lambda q: 1.0 - 0.45 * ease(5, 62, q[:, 1]) + 0.45 * ease(80, 128, q[:, 1]))
    # rings where the glass is thick: the foot, the root of the neck, the lip
    m.add(within([(137.5, -2), (138.6, 0.9), (140.4, 2.1), (142.0, 2.4)], 60, 3), "glass", green, wear=0.9)
    for y, r, k in ((9, 1.6, 0.5), (150, 1.5, 0.7), (157, 2.6, 0.9), (184, 1.4, 0.8)):
        a = np.arange(60) / 60 * TAU
        m.add(giant(tube(w.at(a, y, r * 0.5), r, 4, closed=True)), "glass", green * (0.6 + 0.4 * k), wear=1.0)
    # the glass was turned while it was soft: long slow threads, no two alike
    for i in range(9):
        a0, y0, y1 = i * 0.71 + rng.uniform(-0.2, 0.2), rng.uniform(4, 46), rng.uniform(74, 122)
        pts = [(a0 + 0.24 * j + 0.06 * np.sin(j * 1.7 + i), y0 + (y1 - y0) * (j / 5) ** 1.25) for j in range(6)]
        sheen(m, w, pts, rng.uniform(1.6, 3.4), 0.30, hexcol(0xD6EFDF))
    # bubbles that never got out: a bright skin round next to nothing
    for i in range(34):
        a, y = rng.uniform(0, TAU), rng.uniform(6, 128)
        r, long = rng.uniform(0.5, 2.0) * (1.5 if i % 11 == 0 else 1), rng.uniform(1.1, 1.7)
        s, k = np.meshgrid(np.linspace(0, TAU, 15), [0.0, 0.60, 0.88, 1.0])
        lit = np.interp(k, [0.0, 0.60, 0.88, 1.0], [0.04, 0.14, 0.62, 0.0]) * (0.75 + 0.25 * np.cos(s - 0.6))
        m.add(w.patch(a + np.cos(s) * k * r / 135, y + np.sin(s) * k * r * long, 1.0), "glass", hexcol(0xDDF2E4), wear=lit.ravel())
    # the window of a room, mirrored twice: large and bent on the shoulder, small and low across from it
    mirrored(m, w, 0.62, 74, 0.20, 52, 0.10, 3, 1.0)
    mirrored(m, w, 3.55, 26, 0.075, 26, -0.03, 3, 0.8)
    # what is left of a label on the far side, seen from behind: torn round about, a corner gone, the picture on it shining through:
    # hills, a sun, and the paste in long pale strokes
    nu, nv = 46, 26
    u, v = np.meshgrid(np.linspace(0, 1, nu), np.linspace(0, 1, nv))
    torn = lambda k, i: 0.009 * np.sin(k * 11 + i) + 0.006 * np.sin(k * 29 + 2.3 * i) + 0.004 * np.sin(k * 67 + 4.1 * i) + 0.002 * np.sin(k * 131 + i)
    lo_, hi_ = 0.03 + torn(v, 1.0) + 0.30 * ease(0.30, 0.0, v) ** 2, 0.97 + torn(v, 5.0) - 0.05 * ease(0.5, 1.0, v)
    us = lo_ + (hi_ - lo_) * u
    lo_, hi_ = 0.04 + 1.7 * torn(us, 3.0) + 0.10 * ease(0.25, 0.0, us), 0.96 + 1.7 * torn(us, 7.0) - 0.34 * ease(0.74, 1.0, us) ** 1.5
    vs = lo_ + (hi_ - lo_) * v
    q = w.at(-1.25 + 0.72 * us, 16 + 48 * vs, -2.2 - 10 * ease(0.74, 1.0, us) * ease(0.35, 0.75, vs))

    def print_(p):
        x, y = us.ravel(), vs.ravel()
        c = hexcol(0xE6DCC2) * (0.88 + 0.14 * cloud(p, 0.05, 3))[:, None]
        c = c * (1 + 0.07 * np.sin(x * 40 + 3 * np.sin(y * 6)) * ease(0.2, 0.8, cloud(p, 0.02, 5)))[:, None]
        far = 0.40 + 0.20 * np.exp(-((x - 0.34) / 0.12) ** 2) + 0.12 * np.exp(-((x - 0.56) / 0.09) ** 2)
        near = 0.22 + 0.17 * np.exp(-((x - 0.70) / 0.13) ** 2) + 0.05 * np.sin(x * 9)
        c = blend(c, hexcol(0x8FA6A0), 0.80 * ease(far + 0.02, far - 0.02, y) * ease(far - 0.36, far, y))
        c = blend(c, hexcol(0x5F7F7C), 0.92 * ease(near + 0.02, near - 0.02, y) * ease(near - 0.30, near, y))
        return blend(c, hexcol(0xA88D62), 0.40 * ease(0.10, 0.0, np.minimum(np.minimum(u, 1 - u), np.minimum(v, 1 - v) * 0.6).ravel()))
    # at night the lamp of that room shines through it, or it would be a black slab before the stars
    lamp = 0.03 + 0.05 * np.exp(-((us - 0.42) / 0.34) ** 2 - ((vs - 0.52) / 0.40) ** 2).ravel()
    m.add(giant(sheet(q, lambda p: -p * [1, 0, 1]), 0.12), "paper", print_, glow=lamp)
    s, r = np.meshgrid(np.linspace(0, TAU, 25), [0.0, 3.4])
    m.add(w.patch(-0.775 + np.cos(s) * r / 135, 49.5 + np.sin(s) * r, -1.8), "paper", hexcol(0xC9674A), glow=0.12)
    # the cork, seen from below, and the string round the neck
    cork = lambda p: blend(np.tile(hexcol(0xC29A6C), (len(p), 1)), hexcol(0x7C5A3C), ease(0.1, 0.6, cloud(p, 0.16, 6)))
    m.add(giant(cp.worn(lathe([(0, 187), (14, 186.2), (26, 187), (29.2, 190), (30, 200), (33, 214), (0, 216)], 36, 0.7), 0.7, 0.12, 4), 0.1), "wood", cork)
    for y in (163.5, 166.5, 169.5):
        a = np.arange(32) / 32 * TAU
        m.add(giant(tube(w.at(a, y + 0.6 * np.sin(a), -2.0), 1.6, 5, closed=True), 0.1), "rope", hexcol(0xA8936A))
    return m.save(ao=False, floor=None)


def vessel_shell():
    """the winding rooms of a shell: bands of nacre that wind up overhead, a wide lip in the north-east where daylight falls in"""
    m = Model("vessel_shell")
    G, H, R = 1.72, 176.0, 146.0
    pearl = [hexcol(c) for c in (0xF3E6D8, 0xEBC6BD, 0xDDE3D6, 0xA9D0D2, 0xC6B9DE, 0xF0D3C4)]
    gone = PI * 0.36                                                                  # width of the mouth
    at0 = -0.15                                                                       # where the winding begins, from north

    def wind(turns, v):
        """turns: how often it has gone round, v: 0..1 across the band. The wall starts upright and becomes a ceiling"""
        r0, r1 = R * G**-turns, R * G ** -(turns + 1)
        y0, y1 = H * (1 - G**-turns), H * (1 - G ** -(turns + 1))
        rib = 1 + 0.012 * np.sin(turns * TAU * 14) * (1 - v)
        a = at0 - turns * TAU
        r = (r0 - (r0 - r1) * (1 - np.cos(v * PI / 2)) + 0.10 * r0 * np.sin(v * PI)) * rib
        y = y0 + (y1 - y0) * np.sin(v * PI / 2)
        return np.stack([np.sin(a) * r, y, -np.cos(a) * r], -1)

    def nacre(turns, v):
        k = (v * 5 + turns * 2.2 + 0.25 * np.sin(turns * 9)) % 6
        i = np.floor(k).astype(int)
        f = ease(0.55, 1.0, k - i)[..., None]
        P = np.array(pearl)
        c = P[i % 6] * (1 - f) + P[(i + 1) % 6] * f
        line = 0.90 + 0.10 * np.sin(turns * TAU * 28) ** 3
        return c * (line * (0.80 + 0.20 * np.clip(v * 6, 0, 1)) * (1 - 0.18 * np.clip(turns - 1.5, 0, 2)))[..., None]

    T = np.concatenate([np.linspace(k, k + 1, n + 1)[(1 if k else 0):] for k, n in ((0, 112), (1, 64), (2, 40), (3, 24))])
    v = np.concatenate([[0.0], np.linspace(0, 1, 9)[1:]])
    tt, vv = np.meshgrid(T, v)
    P = wind(tt, vv)
    hub = lambda q: V(0, 40, 0) - q
    # painted, not paper with a flame behind it: by night the walls are as dark as the land
    m.add(giant(sheet(P, hub)), "paint", nacre(tt, vv).reshape(-1, 3), wear=0.12, shade=(0.72 + 0.28 * np.clip(vv * 5, 0, 1)).ravel())
    # below the first winding the wall goes down to the ground; at its end the edge lifts and leaves the mouth open
    full = 1 - gone / TAU
    a = np.append(T[T < full - 0.002], full) / full                                   # the same corners as above it: no gaps to see the sky through
    s = np.concatenate([np.linspace(0, 1, 7)])
    aa, ss = np.meshgrid(a, s)
    tr = aa * full
    y1 = H * (1 - G**-tr)
    r1 = R * G**-tr
    foot = -16 + (y1 + 16) * ease(0.86, 1.0, aa) ** 1.6
    y = foot + (y1 - foot) * ss
    r = r1 + 0.10 * R * np.sin(ss * PI) * (1 - 0.4 * aa) + (R * 0.96 - r1) * (1 - ss) ** 1.5 * (1 - ease(0.86, 1.0, aa))
    r = r * (1 + 0.012 * np.sin(tr * TAU * 14))
    q = np.stack([np.sin(at0 - tr * TAU) * r, y, -np.cos(at0 - tr * TAU) * r], -1)
    m.add(giant(sheet(q, hub)), "paint", nacre(tr, 0.15 + 0.85 * (1 - ss) ** 0.8).reshape(-1, 3), wear=0.12, shade=(0.70 + 0.30 * np.clip((1 - ss) * 5, 0, 1)).ravel())
    # the lip: thick, turned outward, the pink of the inside of a hand
    lip = hexcol(0xEBCFC2)
    t = np.linspace(full - 0.10, 1.0, 26)
    edge = [wind(k, 0.0) for k in t]
    side = [wind(0.0, k) for k in np.linspace(0, 1, 9)][::-1][1:]
    down = [np.array([np.sin(at0) * k, y, -np.cos(at0) * k]) for k, y in ((R * 1.05, -6), (R * 1.02, -20))]
    path = curve(np.array(edge + side + down), 2)
    m.add(giant(tube(path, lambda k: 3.0 + 3.0 * np.sin(np.clip(k * 1.15, 0, 1) * PI) ** 0.7, 8)), "paint", lip, wear=0.05)
    # threads of pearl where one winding leans on the next
    n = np.linspace(1.0, 3.6, 110)
    m.add(giant(tube(np.array([wind(k, 0.0) * [0.985, 1, 0.985] - [0, 0.6, 0] for k in n]), lambda k: 2.6 * G ** -(2.6 * k), 5)), "paint", hexcol(0xF1E6DC), wear=0.05)
    m.add(giant(lathe([(0, 158), (7, 160), (13, 166), (18, 176), (0, 180)], 14, 2)), "paint", hexcol(0xEBCFC2), wear=0.05)
    return m.save(ao=False, floor=None)


def vessel_teacup():
    """white porcelain to a rim 60 m up and the open sky: a branch of plum in blue, a bird, a crack mended with gold"""
    m = Model("vessel_teacup")
    rng = np.random.default_rng(103)
    prof = curve([(96, -18, 0), (112, -10, 0), (124, 2, 0), (133, 18, 0), (139, 36, 0), (143, 52, 0), (145, 60, 0)], 3)[:, :2]
    w = Wall(prof)
    white, blue, pale = hexcol(0xE3E6E2), hexcol(0x3C5E8E), hexcol(0x86A3C0)
    tea = lambda q: blend(blend(np.tile(white, (len(q), 1)), hexcol(0xC9D3D2), ease(12, -8, q[:, 1]) * 0.8), hexcol(0xC4A987), 0.35 * np.exp(-((q[:, 1] - 7.5) / 1.3) ** 2))
    m.add(within(prof, 84, 3), "paint", tea, wear=0.0)
    m.add(giant(lathe([(145, 60), (145.6, 61.6), (147.5, 62.6), (149.8, 61.8), (150.4, 59), (149, 50)], 84, 3)), "paint", lambda q: blend(np.tile(hexcol(0x9A7550), (len(q), 1)), white, ease(61, 57, q[:, 1])), wear=0.05)
    around = np.linspace(0, TAU, 85)
    for y0, y1, c in ((55.6, 56.8, blue), (53.4, 53.9, blue), (12.6, 13.1, pale)):
        m.add(w.patch(np.stack([around] * 2), np.stack([around * 0 + y0, around * 0 + y1]), 0.35), "paint", c, wear=0.0)
    # the branch comes in from the west, bends down and reaches across the north
    def branch(pts, a, b, c=blue, off=0.6):
        m.add(w.stroke(pts, lambda t: (a + (b - a) * t) * (1 + 0.16 * np.sin(t * 23)), off), "paint", c, wear=0.0)
        return curve([(p, q, 0) for p, q in pts], 8)[:, :2]

    trunk = branch([(-1.42, -8), (-1.30, 9), (-1.17, 23), (-1.04, 29), (-0.86, 40), (-0.66, 43), (-0.44, 37), (-0.20, 38), (0.06, 32), (0.26, 34)], 5.4, 0.9)
    branch([(-1.30, 3), (-1.24, 14), (-1.13, 25), (-1.01, 30.6), (-0.86, 41.2), (-0.67, 44)], 1.3, 0.5, pale, 0.8)
    twigs = [[(-1.07, 28), (-1.16, 38), (-1.13, 45), (-1.20, 51)], [(-0.86, 40), (-0.80, 47), (-0.72, 51)], [(-0.66, 43), (-0.52, 48), (-0.36, 49), (-0.26, 52)], [(-0.44, 37), (-0.40, 28), (-0.32, 22), (-0.33, 16)],
             [(-0.20, 38), (-0.08, 44), (0.04, 45), (0.12, 50)], [(0.06, 32), (0.12, 25), (0.21, 22)], [(-0.74, 42), (-0.70, 33), (-0.62, 28)], [(-0.40, 28), (-0.50, 23), (-0.52, 18)]]
    lines = [branch(t, 1.7, 0.45) for t in twigs]
    def blossom(a, y, s, turn, full=True):
        n = 5
        for i in range(n):
            m.add(w.blade(a, y, turn + i * TAU / n, s, s * 0.95, 0.9 + 0.05 * i, 4, 1.25), "paint", pale if full else blue, wear=0.0)
            m.add(w.blade(a, y, turn + i * TAU / n, s * 0.92, s * 0.74, 1.3 + 0.05 * i, 4, 1.25), "paint", white * 1.0 if full else pale, wear=0.0)
        for i in range(5):
            m.add(w.stroke([(a, y), (a + np.sin(turn + 0.6 + i * TAU / 5) * s * 0.25 / 135, y + np.cos(turn + 0.6 + i * TAU / 5) * s * 0.25), (a + np.sin(turn + 0.6 + i * TAU / 5) * s * 0.5 / 135, y + np.cos(turn + 0.6 + i * TAU / 5) * s * 0.5)], 0.35, 1.8, 1), "paint", blue)
    where = [(twigs[0][2], 4.6), (twigs[1][2], 4.4), (twigs[2][1], 5.0), (twigs[3][2], 4.8), (twigs[4][2], 4.6), (twigs[5][2], 4.0), (twigs[6][2], 4.4), ((-0.98, 33), 5.2), ((-0.30, 37.5), 5.0), ((0.27, 34.5), 4.2)]
    for i, ((a, y), s) in enumerate(where):
        blossom(a, y, s, i * 1.3)
    for l in lines:        # buds towards the ends of the twigs
        for k in (0.62, 0.80, 0.99):
            a, y = l[int(k * (len(l) - 1))]
            m.add(w.blade(a + rng.uniform(-0.008, 0.008), y, rng.uniform(0, TAU), 2.3, 1.9, 0.9, 4, 1.0), "paint", blue, wear=0.0)
    # five petals already falling, and the bird that shook them down
    for a, y in ((0.10, 17), (-0.10, 14), (0.36, 21), (0.52, 15), (-0.24, 9.5)):
        m.add(w.blade(a, y, rng.uniform(0, TAU), 2.8, 2.2, 0.7, 4, 1.1), "paint", pale, wear=0.0)
    b = (0.66, 36.0)
    wing = lambda pts, wide, c, off: m.add(w.stroke([(b[0] + x / 135, b[1] + y) for x, y in pts], wide, off, 6), "paint", c, wear=0.0)
    wing([(-9, -1.5), (-4, 0.0), (1, 0.8), (6, 2.6), (9.5, 3.8)], lambda t: 5.4 * np.sin(PI * np.clip(t, 0.03, 0.97)) ** 0.7, blue, 0.7)
    wing([(-8, -1.6), (-14, -4.2), (-20, -5.0)], lambda t: 2.4 - 1.2 * t, blue, 0.8)
    wing([(-8, -1.0), (-14, -1.5), (-19, -0.6)], lambda t: 2.2 - 1.3 * t, blue, 0.9)
    wing([(1, 1.5), (-2, 8), (-8, 13), (-13, 14.5)], lambda t: 5.2 * np.sin(PI * (0.25 + 0.72 * t)), blue, 1.0)
    wing([(3, 1.5), (4, 8), (1, 14), (-3, 17)], lambda t: 4.2 * np.sin(PI * (0.25 + 0.72 * t)), pale, 1.1)
    wing([(8.5, 3.8), (10.8, 4.0), (12.6, 3.7)], lambda t: 1.4 - 1.2 * t, blue, 1.0)
    wing([(-3, -1.3), (1, -0.8), (5, 0.8)], lambda t: 1.8 * np.sin(PI * np.clip(t, 0.05, 0.95)), white, 1.3)
    # across from it, thinner than breath, hills on the far side of a lake
    for a0, y, s_, c in ((2.75, 24, 1.0, hexcol(0xC0CEDB)), (3.15, 24, 0.7, hexcol(0xB1C3D4)), (3.62, 24, 1.15, hexcol(0xC6D2DD)), (4.02, 24, 0.55, hexcol(0xB4C5D5))):
        u = np.linspace(-1, 1, 17)
        crest = (17 * np.exp(-(u * 1.9) ** 2) + 6 * np.exp(-((u - 0.45) * 4) ** 2) + 4 * np.exp(-((u + 0.5) * 4) ** 2)) * s_ * (1 - u**4)
        m.add(w.patch(np.stack([a0 + u * 0.26 * s_] * 2), np.stack([0 * u + y - 1.2 * (1 - u * u), y + crest]), 0.5 + 0.1 * s_), "paint", c, wear=0.0)
    for a0, a1, y in ((2.55, 3.3, 20.5), (3.2, 4.25, 18.6), (2.9, 3.5, 16.6)):
        m.add(w.stroke([(a0, y), ((a0 + a1) / 2, y + 0.5), (a1, y)], lambda t: 0.9 * np.sin(PI * np.clip(t, 0.03, 0.97)), 0.6, 5), "paint", hexcol(0xB1C3D4), wear=0.0)

    # the crack: it ran down from a chip in the rim, and forks twice
    def gold(pts, a, b_):
        q = curve([(x, y, 0) for x, y in pts], 2)
        q[1::2, 0] += rng.uniform(-0.006, 0.006, len(q[1::2]))
        path = w.at(q[:, 0], q[:, 1], 0.4)
        m.add(giant(tube(path, lambda t: a + (b_ - a) * t, 5, oval=(1, 1))), "metal", C.gold * 1.05, wear=0.12)
    gold([(1.80, 61), (1.77, 52), (1.86, 45), (1.80, 38), (1.90, 29), (1.87, 21), (1.96, 13), (1.93, 4), (1.98, -6)], 1.25, 0.6)
    gold([(1.80, 38), (1.70, 32), (1.66, 24), (1.58, 19), (1.56, 11)], 0.85, 0.35)
    gold([(1.86, 45), (1.97, 42), (2.04, 36), (2.15, 34), (2.20, 28)], 0.85, 0.35)
    gold([(1.90, 29), (2.00, 25), (2.03, 19)], 0.6, 0.3)
    u, v = np.meshgrid(np.linspace(-1, 1, 7), np.linspace(0, 1, 4))
    m.add(w.patch(1.80 + u * 0.045 * v**0.8 + 0.004 * np.sin(u * 7), 55 + 6.4 * v, 0.55), "metal", C.gold * 1.05, wear=0.12)
    return m.save(ao=False, floor=None)


def bar(a, b, w, h, up=(0, 1, 0)):
    """a giant timber or slab from a to b"""
    a, b = V(*a), V(*b)
    p = box(w, h, np.linalg.norm(b - a))
    return giant(p.aim(b - a, up).at((a + b) / 2), 0.05)


def vessel_music_box():
    """inside a music box: in the north a pinned cylinder of brass and its comb, wooden walls, the lid propped half open over it"""
    m = Model("vessel_music_box")
    rng = np.random.default_rng(105)
    X, N, S, top = 150.0, 176.0, 132.0, 74.0
    oak, dark = hexcol(0xB98552), hexcol(0x7E5534)
    grain = lambda c: lambda q: c * (0.92 + 0.12 * np.sin(q[:, 1] * 0.42 + 2.2 * cloud(q * [1, 0.2, 1], 0.012, 4)) + 0.08 * cloud(q, 0.03, 8))[:, None]

    def panel_(o, u, v, nu, nv, c, to, k=0.05):
        s, t = np.meshgrid(np.linspace(0, 1, nu + 1), np.linspace(0, 1, nv + 1))
        P = V(*o) + s[..., None] * V(*u) + t[..., None] * V(*v)
        m.add(giant(sheet(P, to), k), "wood", grain(c), shade=0.92)
    y0 = -16
    panel_((-X, y0, S), (2 * X, 0, 0), (0, top - y0, 0), 16, 6, oak, (0, 0, -1))
    panel_((-X, y0, -N), (2 * X, 0, 0), (0, top - y0, 0), 24, 6, oak * 0.85, (0, 0, 1))
    panel_((-X, y0, -N), (0, 0, N + S), (0, top - y0, 0), 16, 6, oak, (1, 0, 0))
    panel_((X, y0, -N), (0, 0, N + S), (0, top - y0, 0), 16, 6, oak, (-1, 0, 0))
    for a, b in (((-X, 0, S), (X, 0, S)), ((-X, 0, -N), (X, 0, -N)), ((-X, 0, -N), (-X, 0, S)), ((X, 0, -N), (X, 0, S))):
        m.add(bar(V(*a) + V(0, top, 0), V(*b) + V(0, top, 0), 11, 5), "wood", dark)
        m.add(bar(V(*a) + V(0, 5, 0), V(*b) + V(0, 5, 0), 8, 14), "wood", dark)
    for x in (-X, X):                                                                 # dovetails at the corners
        for z in (S, -N):
            for i in range(5):
                m.add(giant(box(10, 7.2, 10).move(x, 16 + i * 13, z), 0.1), "wood", oak * 1.12)
    # the cylinder and its thousand pins
    cy, cz, cr, half = 45.0, -140.0, 30.0, 112.0
    brass = lambda q: BRASS * (0.95 + 0.10 * cloud(q, 0.05, 2))[:, None]
    m.add(giant(lathe([(0, -half), (cr - 1.2, -half), (cr, -half + 1.2), (cr, half - 1.2), (cr - 1.2, half), (0, half)], 40, 0.5).rot_z(PI / 2).move(0, cy, cz), 0.06), "metal", brass, wear=0.32)
    for x in (-half - 5, -half + 6, half - 6, half + 5):
        m.add(giant(lathe([(cr + 0.2, -1.6), (cr + 2.4, -1.4), (cr + 2.4, 1.4), (cr + 0.2, 1.6)] if abs(x) < half else [(0, -3), (cr * 0.55, -3), (cr * 0.55, 3), (0, 3)], 30, 0.5).rot_z(PI / 2).move(x, cy, cz), 0.06), "metal", BRASS * 0.85, wear=0.45)
    pins = []
    tune = np.cumsum(rng.integers(-4, 5, 60)) % 36
    for i in range(60):
        for add in (0, 7, 14)[: 1 + (i % 3 == 0) + (i % 5 == 0)]:
            pins.append((int(tune[i] + add) % 36, -1.15 + i * 0.058))
    for k, a in pins:
        x = -half + 16 + k * (2 * half - 32) / 35
        d = V(0, np.sin(a), np.cos(a))
        p = lathe([(1.15, 0), (0.95, 3.6), (0, 3.9)], 5, 0.9).basis((1, 0, 0), d, np.cross((1, 0, 0), d))
        m.add(p.at(V(x, cy, cz) + d * (cr - 0.2)), "metal", BRASS * 1.08, wear=0.2)
    # the comb: a steel plate on the floor of the box, one tongue for every note, long for the low ones
    steel = hexcol(0xAEB6BA)
    for k in range(36):
        x = -half + 16 + k * (2 * half - 32) / 35
        l = 34 - 16 * k / 35
        tip = V(x, cy - 9, cz + cr + 3.6)
        foot = V(x, tip[1] - l, cz + cr + 9.0)
        m.add(giant(box(4.7, l, 1.5).basis((1, 0, 0), norm(tip - foot), np.cross((1, 0, 0), norm(tip - foot))).at((tip + foot) / 2), 0.05), "metal", steel, wear=0.25)
    hull_ = [(-half + 12, 6, 0), (half - 12, 23, 0), (half - 12, -16, 0), (-half + 12, -16, 0)]
    m.add(giant(extrude([(x, y) for x, y, _ in hull_][::-1], 5, 0.6).move(0, 0, cz + cr + 8), 0.05), "metal", steel * 0.8, wear=0.35)
    for x in np.linspace(-half + 26, half - 26, 5):
        y = 5 + 7 * (x + half) / (2 * half)
        m.add(giant(lathe([(0, 2.6), (3.0, 2.3), (4.4, 0.8), (4.6, 0)][::-1], 14, 0.8).rot_x(PI / 2).move(x, y - 4, cz + cr + 13), 0.1), "metal", BRASS, wear=0.3)
        m.add(giant(box(6.4, 0.9, 0.5).rot_z(x * 0.7).move(x, y - 4, cz + cr + 15.4), 0.1), "metal", BRASS * 0.35, wear=0.6)
    for x in (-half - 14, half + 14):                                                 # the brackets it turns in
        m.add(giant(extrude([(-17, -16), (17, -16), (15, 20), (10, cy), (6, cy + 7), (-6, cy + 7), (-10, cy), (-15, 20)], 6, 0.6).rot_y(PI / 2).move(x - 3, 0, cz), 0.05), "metal", BRASS * 0.9, wear=0.4)
        m.add(giant(lathe([(0, -10), (5, -10), (5, 10), (0, 10)], 14).rot_z(PI / 2).move(x, cy, cz), 0.05), "metal", steel, wear=0.2)
    # wheels at the east end, where the spring is
    for (y, z, r, n) in ((cy, cz, 24, 30), (cy - 8, cz + 34, 12, 16)):
        t = np.arange(n * 4)
        rr = r + np.where(t % 4 < 2, 1.6, -1.6)
        a = t / (n * 4) * TAU
        m.add(giant(extrude(np.stack([np.cos(a) * rr, np.sin(a) * rr], 1), 4, 0).rot_y(PI / 2).move(half + 22, y, z), 0.05), "metal", BRASS, wear=0.35)
    # the lid: hinged behind the cylinder, leaning over it
    open_ = np.radians(52)
    d, up = V(0, np.sin(open_), np.cos(open_)), V(0, -np.cos(open_), np.sin(open_))
    hinge = V(0, top + 4, -N)
    long = N + S - 30
    at = lambda x, s, off=0.0: hinge + V(x, 0, 0) + d * s + up * off
    u, v = np.meshgrid(np.linspace(-X, X, 9), np.linspace(0, long, 9))
    P = at(0, 0) + u[..., None] * V(1, 0, 0) + v[..., None] * d
    m.add(giant(sheet(P, up), 0.05), "wood", grain(oak * 0.9))
    m.add(giant(sheet(P - up * 6, -up), 0.05), "wood", grain(oak * 0.7))
    k = 20.0
    u, v = np.meshgrid(np.linspace(-X + k, X - k, 21), np.linspace(k, long - k, 21))
    puff = 2.2 * np.abs(np.sin(u * PI / 26) * np.sin(v * PI / 26)) ** 0.6
    silk_ = blend(np.tile(hexcol(0x7F93AD), (u.size, 1)), hexcol(0x54688A), (0.6 * (1 - puff / 2.2)).ravel())
    P = at(0, 0) + u[..., None] * V(1, 0, 0) + v[..., None] * d + puff[..., None] * up
    m.add(giant(sheet(P, up), 0.05), "cloth", silk_)
    for (a, b) in ((at(-X, 0), at(-X, long)), (at(X, 0), at(X, long)), (at(-X, long), at(X, long)), (at(-X, 6), at(X, 6))):
        m.add(bar(V(*a) + up * 2, V(*b) + up * 2, 12, 9, up), "wood", dark)
    for q0, q1 in (((-X + k, k), (X - k, k)), ((X - k, k), (X - k, long - k)), ((X - k, long - k), (-X + k, long - k)), ((-X + k, long - k), (-X + k, k))):
        m.add(giant(rod(at(*q0, 1.4), at(*q1, 1.4), 1.3, 6), 0.1), "metal", C.gold, wear=0.2)
    # a round mirror let into the silk: the moon of this place
    disc = lathe([(0, 0.6), (30, 0.6), (30.5, 2.6), (34, 3.0), (35, 0)][::-1], 40, 0.4)
    m.add(giant(disc.basis((1, 0, 0), up, d * -1).at(at(38, long * 0.60, 2.6)), 0.05), "metal", hexcol(0xD3D3C6), wear=0.05)
    for x in (-X + 13, X - 13):                                                       # brass stays hold it
        a, b = V(x, top - 4, -20), at(x, 128, 0)
        m.add(giant(tube(curve([a, (a + b) / 2 + V(0, 6, 10), b], 6), 2.0, 6, oval=(1, 0.5)), 0.05), "metal", BRASS, wear=0.3)
        for q in (a, b):
            m.add(sphere(4.0, 10, 7).at(q), "metal", BRASS, wear=0.3)
    # the plate of the lock across from it, with a keyhole one can see day through
    m.add(giant(extrude([(-16, 34), (16, 34), (19, 46), (16, 66), (-16, 66), (-19, 46)], 1.6, 0.5).rot_y(PI).move(-30, 0, S - 0.4), 0.05), "metal", BRASS, wear=0.3)
    m.add(giant(cylinder(3.4, 0.5, 14).rot_x(-PI / 2).move(-30, 52, S - 2.4)), "glow", hexcol(0xFFF1D6), glow=1.0)
    m.add(giant(extrude([(-3.6, 41), (3.6, 41), (1.6, 51), (-1.6, 51)], 0.5).rot_y(PI).move(-30, 0, S - 2.2)), "glow", hexcol(0xFFF1D6), glow=1.0)
    return m.save(ao=False, floor=None)


def vessel_hand_drum():
    """inside a hand drum: a lacquered hoop with small brass cymbals in its slots, cords, and the skin for a sky, torn in one place"""
    m = Model("vessel_hand_drum")
    rng = np.random.default_rng(107)
    r0, r1, top = 136.0, 150.0, 98.0
    lac = hexcol(0x3F6670)
    slots, wide, y0, y1 = 8, 0.17, 34.0, 60.0
    # the hoop, with eight slots
    for i in range(slots):
        c = (i + 0.5) * TAU / slots
        for a0, a1, b0, b1, na, nb in ((c - wide, c + wide, -16, y0, 6, 4), (c - wide, c + wide, y1, top + 3, 6, 4), (c + wide, c + TAU / slots - wide, -16, top + 3, 10, 9)):
            A, Y = np.meshgrid(np.linspace(a0, a1, na), np.linspace(b0, b1, nb))
            m.add(giant(Wall([(r0, -20), (r0, 120)]).patch(A, Y, 0.0), 1.0), "paint", lambda q: lac * (0.92 + 0.16 * cloud(q * [1, 6, 1], 0.012, 3))[:, None], wear=0.12, shade=0.95)
        cut = lambda r, a, y: np.stack([np.sin(a) * r, 0 * a + y, -np.cos(a) * r], -1)
        a = np.linspace(c - wide, c + wide, 6)
        for y, s in ((y0, 1), (y1, -1)):
            m.add(giant(sheet(np.stack([cut(r0, a, y), cut(r1, a, y)]), (0, s, 0))), "paint", lac * 0.7, wear=0.3)
        for k in (-1, 1):
            e = np.array([y0, y1])
            m.add(giant(sheet(np.stack([cut(r0, 0 * e + c + k * wide, e), cut(r1, 0 * e + c + k * wide, e)]), (-k * np.cos(c), 0, -k * np.sin(c)))), "paint", lac * 0.7, wear=0.3)
        mid = cut((r0 + r1) / 2, np.array(c), 0.0)
        m.add(giant(rod(mid + V(0, y0, 0), mid + V(0, y1, 0), 0.9, 6)), "metal", BRASS * 0.7, wear=0.5)
        for y, s, tilt in ((44.5, 1, 0.10), (50.5, -1, -0.16)):                           # a pair of cymbals
            p = lathe([(0, 2.6), (3.6, 2.4), (4.8, 0.6), (13, -0.4), (15.4, 0.2), (15.4, 0.7), (4.6, 1.3), (0, 3.2)], 18, 0.7)
            p = p if s > 0 else p.scale(1, -1, 1)
            m.add(giant(p.rot_x(tilt + 0.05 * i).rot_z(0.06 * (i % 3 - 1)).at(mid + V(0, y, 0)), 0.05), "metal", BRASS, wear=0.25)
    w = Wall([(r0, -20), (r0, 120)])
    around = np.linspace(0, TAU, 73)
    for ya, yb in ((4.0, 5.6), (7.4, 8.0), (26.0, 27.0), (64.0, 65.0)):
        m.add(w.patch(np.stack([around] * 2), np.stack([around * 0 + ya, around * 0 + yb]), 0.4), "metal", C.gold, wear=0.35)
    for i in range(slots):       # between the slots a running wave in worn gold
        c = i * TAU / slots
        t = np.linspace(0, 1, 9)
        for k in (-1, 0, 1):
            u = c + k * 0.13
            m.add(w.stroke([(u - 0.055, 44), (u - 0.02, 49), (u + 0.02, 51), (u + 0.045, 48), (u + 0.030, 45), (u + 0.012, 46.5)], lambda t: 1.5 - 0.9 * t, 0.4, 4), "metal", C.gold, wear=0.4)
    # the skin: a sky that lets the day through, darker along the back of the goat it was
    hole = V(46.0, -58.0)
    n, k = 72, 11
    a = np.linspace(0, TAU, n + 1)
    edge = 20 + 3.5 * np.sin(a * 5 + 1) + 3 * np.sin(a * 8) + 2 * np.sin(a * 13 + 2)
    edge[-1] = edge[0]
    rim_ = np.stack([np.cos(a), np.sin(a)], 1)
    inner = hole + rim_ * edge[:, None]
    # from the torn edge out to the hoop
    b = hole @ rim_.T
    far = -b + np.sqrt(b * b - hole @ hole + (r0 + 3) ** 2)
    outer = hole + rim_ * far[:, None]
    f = np.linspace(0, 1, k) ** 1.25
    XZ = inner[None] + (outer - inner)[None] * f[:, None, None]
    rr = np.hypot(XZ[..., 0], XZ[..., 1]) / r0
    y = top - 7.0 * (1 - np.clip(rr, 0, 1) ** 2)
    P = np.stack([XZ[..., 0], y, XZ[..., 1]], -1)

    def hide(q):
        s = q[:, 0] * 0.8 + q[:, 2] * 0.6 + 14 * np.sin(q[:, 2] * 0.02)
        c = blend(np.tile(hexcol(0xE6D2A8), (len(q), 1)), hexcol(0xB98D5C), 0.55 * np.exp(-(s / 20) ** 2) + 0.35 * ease(0.1, 0.7, cloud(q, 0.02, 7)))
        return blend(c, hexcol(0x8E6A45), ease(118, 136, np.hypot(q[:, 0], q[:, 2])) * 0.5)
    m.add(giant(sheet(P, (0, -1, 0))), "paper", hide, glow=lambda q: 0.34 - 0.12 * ease(60, 135, np.hypot(q[:, 0], q[:, 2])))
    # the torn edge has dried and curled down
    for i in range(0, n, 6):
        j = np.arange(i, i + 7)
        t = np.linspace(-1, 1, 7)
        l = (9 + 6 * np.sin(i * 1.7)) * (1 - t * t)
        c0 = np.stack([inner[j, 0], np.interp(np.hypot(*inner[j].T) / r0, [0, 1], [top - 7, top]) - 0.1, inner[j, 1]], 1)
        way = -np.stack([rim_[j, 0], 0 * t, rim_[j, 1]], 1)
        flap = np.stack([c0, c0 + way * (l * 0.30)[:, None] - V(0, 1, 0) * (l * 0.45)[:, None], c0 + way * (l * 0.12)[:, None] - V(0, 1, 0) * (l * 0.95)[:, None]])
        m.add(giant(sheet(flap, -way.mean(0) + V(0, -0.5, 0))), "paper", hexcol(0xC79C68), glow=0.26)
    # cords: over the edge of the skin, down and up again, held by a rope at the foot
    m.add(giant(tube(np.stack([np.sin(around[:-1]) * (r0 - 1.6), 0 * around[:-1] + 88.0, -np.cos(around[:-1]) * (r0 - 1.6)], 1), 2.3, 6, closed=True), 0.1), "rope", hexcol(0xBFA777))
    m.add(giant(tube(np.stack([np.sin(around[:-1]) * (r0 - 1.6), 0 * around[:-1] + 70.0, -np.cos(around[:-1]) * (r0 - 1.6)], 1), 1.7, 6, closed=True), 0.1), "rope", hexcol(0xBFA777))
    z = 40
    zig = [w.at(i / (z * 2) * TAU, 89.5 if i % 2 else 68.6, 2.6 + (0.5 if i % 2 else 0)) for i in range(z * 2 + 1)]
    m.add(giant(tube(np.array(zig)[:-1], 0.95, 4, closed=True), 0.1), "rope", hexcol(0xD6C394))
    for i in range(0, 72, 3):    # where the skin is sewn
        m.add(giant(rod(w.at(i / 72 * TAU, top - 0.5, -1), w.at(i / 72 * TAU, 89, 2.0), 0.8, 4), 0.1), "rope", hexcol(0xD6C394))
    return m.save(ao=False, floor=None)


def vessel_snow_shaker():
    """a dome of glass, hardly there: threads of light, a window mirrored high up. It rests in a turned wooden foot with a brass collar"""
    m = Model("vessel_snow_shaker")
    rng = np.random.default_rng(109)
    R, cy = 142.0, 14.0
    a = np.radians(np.linspace(-14, 90, 16))
    prof = np.stack([np.cos(a) * R, cy + np.sin(a) * R * 1.12], 1)
    prof[-1, 0] = 0.0
    w = Wall(prof)
    m.add(within(prof, 60, 3), "glass", hexcol(0xD4E4EA), wear=lambda q: 0.05 + 0.30 * ease(60, 10, q[:, 1]))
    # the wooden foot: rings on rings, and a groove full of old snow
    turned = [(104, -16), (119, -7), (124, -5.5), (126, -1), (126.5, 3.0), (129, 4.6), (131.5, 4.8), (132, 9), (133.5, 11.5), (136, 12), (138.5, 14.5), (140, 18), (144, 18.6), (150, 18), (158, 9)]
    wood_ = lambda q: hexcol(0x9C7651) * (0.95 + 0.13 * np.sin(np.arctan2(q[:, 0], q[:, 2]) * 21 + 3 * cloud(q, 0.02, 3)) * 0.7 + 0.10 * np.sin(q[:, 1] * 2.1 + np.hypot(q[:, 0], q[:, 2]) * 0.9))[:, None]
    m.add(giant(lathe(turned, 84, 0.45).invert(), 0.05), "wood", wood_, shade=lambda q: 0.80 + 0.20 * ease(-4, 12, q[:, 1]))
    m.add(giant(lathe([(136.6, 18.0), (137.2, 21.6), (139.0, 23.2), (141.5, 22.6), (142.6, 18.0)], 84, 0.8).invert(), 0.05), "metal", BRASS, wear=0.3)
    for y, r, t in ((23.4, 139.2, 0.7), (17.6, 137.4, 0.6)):
        q = np.arange(84) / 84 * TAU
        m.add(giant(tube(np.stack([np.sin(q) * r, 0 * q + y, -np.cos(q) * r], 1), t, 5, closed=True)), "metal", BRASS * 1.05, wear=0.2)
    # it leans on the foot like snow on a wall, and comes down to the ground: cut off above it, it would be a paper cloud
    around = np.linspace(0, TAU, 169)
    drift = np.clip(1.5 + 1.5 * np.sin(around * 5) + 1.2 * np.sin(around * 11 + 1), 0.2, 4) + 0.22 * np.sin(around * 37 + 2) + 0.16 * np.sin(around * 61)
    s = np.stack([np.stack([np.sin(around) * r, y + drift * k, -np.cos(around) * r], 1) for r, y, k in ((113, -2.6, 0.0), (120, 0.6, 0.15), (125.5, 3.5, 0.4), (129.5, 5.2, 0.75), (131.6, 5.7, 0.95), (133.0, 5.4, 1.0))])
    m.add(giant(sheet(s, lambda q: -q * [1, 0, 1] + V(0, 90, 0))), "plaster", lambda q: hexcol(0xDDE3E8) * (0.92 + 0.10 * cloud(q, 0.09, 4))[:, None])
    # reflections: long thin arcs, some broken
    pearl = hexcol(0xF2F7FA)
    arcs = [(0.50, 34, 0.42, 118, 2.0), (0.57, 40, 0.50, 104, 0.8), (-0.95, 30, -1.10, 88, 1.5), (2.35, 36, 2.55, 124, 1.7), (2.44, 44, 2.63, 112, 0.7), (-2.3, 32, -2.15, 74, 1.1), (1.55, 30, 1.50, 60, 0.9)]
    for a0, y0_, a1, y1_, b in arcs:
        t = np.linspace(0, 1, 6)
        pts = [(a0 + (a1 - a0) * k * k**0.2, y0_ + (y1_ - y0_) * k) for k in t]
        sheen(m, w, pts, b * 1.5, 0.34, pearl, 1.0)
    for y, a0, a1 in ((132, 0.1, 1.9), (140, 2.6, 4.2), (150, 0.4, 2.8)):
        t = np.linspace(a0, a1, 9)
        sheen(m, w, [(x, y + 2 * np.sin(x * 2)) for x in t], 1.8, 0.30, pearl, 1.0, 3)
    mirrored(m, w, -0.42, 86, 0.17, 42, 0.05, 2, 1.0, 1.4)
    for i in range(16):
        a_, y = rng.uniform(0, TAU), rng.uniform(34, 110)
        m.add(sphere(rng.uniform(0.4, 1.1), 6, 4).at(w.at(a_, y, 2.0)), "glass", pearl, wear=1.0)
    return m.save(ao=False, floor=None)


def vessel_ink_box():
    """a box of black lacquer: round its walls a landscape in mother-of-pearl, over it the lid, slid open a third towards the east"""
    m = Model("vessel_ink_box")
    rng = np.random.default_rng(111)
    X, Z, rc, top = 146.0, 132.0, 46.0, 72.0
    black, brown = hexcol(0x3A3638), hexcol(0x5E4238)
    pearl = [hexcol(c) for c in (0xDDE6DC, 0xB7D8D4, 0xC9C4E0, 0xE8CFD6, 0xB5CCE2, 0xE3E0C8)]
    # the plan: a rectangle with round corners, walked clockwise from north
    c = []
    for (cx, cz, a0) in ((X - rc, -Z + rc, -PI / 2), (X - rc, Z - rc, 0), (-X + rc, Z - rc, PI / 2), (-X + rc, -Z + rc, PI)):
        c += [(cx + np.cos(a) * rc, cz + np.sin(a) * rc) for a in np.linspace(a0, a0 + PI / 2, 9)]
    c = np.array(c + [c[0]])
    c = np.vstack([[0, -Z], c[:-1], [0, -Z]])
    along = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(c, axis=0).T))])
    girth = along[-1]
    s = np.unique(np.concatenate([along, np.arange(0, girth, 12)]))

    def on(u, y, off=0.0):
        """u: metres round the wall from north to the east"""
        u, y = np.broadcast_arrays(np.asarray(u, float) % girth, np.asarray(y, float))
        x, z = np.interp(u, along, c[:, 0]), np.interp(u, along, c[:, 1])
        d = np.stack([np.interp((u + 1) % girth, along, c[:, 0]) - np.interp((u - 1) % girth, along, c[:, 0]), np.interp((u + 1) % girth, along, c[:, 1]) - np.interp((u - 1) % girth, along, c[:, 1])], -1)
        n = d / np.maximum(np.linalg.norm(d, axis=-1, keepdims=True), 1e-6)
        return np.stack([x - n[..., 1] * off, y, z + n[..., 0] * off], -1)
    inward = lambda q: -q * [1, 0, 1]
    s[-1] = girth
    lac = lambda q: black * (1.0 + 0.22 * cloud(q, 0.02, 3))[:, None]
    round_ = np.stack([on(np.minimum(s, girth - 1e-6), y) for y in (-16, 2, 20, 40, 56, top)])
    m.add(giant(sheet(round_, inward)), "paint", lac, wear=0.06)
    # the rim: a step the lid runs in, a line of worn gold
    for y0, y1, o0, o1, k, col in ((top, top, 0, -10, "paint", brown), (top, top + 14, -10, -10, "paint", black * 0.8), (top - 3.4, top - 2.0, 0.5, 0.5, "metal", C.gold), (3.2, 4.4, 0.5, 0.5, "metal", C.gold), (6.0, 6.5, 0.5, 0.5, "metal", C.gold)):
        u = np.minimum(s, girth - 1e-6)
        m.add(giant(sheet(np.stack([on(u, y0, o0), on(u, y1, o1)]), inward if y0 != y1 else (0, 1, 0))), k, col, wear=0.35 if k == "metal" else 0.1)

    def inlay(U, Y, off, i, kind="paint"):
        m.add(giant(sheet(on(U, Y, off), inward)), kind, np.clip(pearl[int(i) % 6] * rng.uniform(0.85, 1.05), 0, 0.8), wear=0.0)

    def chips(u0, u1, low, high, off, n, seed):
        """a shape filled with slips of shell, each cut to it, each of its own colour"""
        g = np.linspace(u0, u1, n + 1)
        for i in range(n):
            u = np.linspace(g[i], g[i + 1] - (u1 - u0) / n * 0.07, 3)
            lo_, hi_ = low(u), high(u)
            if (hi_ - lo_).max() < 0.4:
                continue
            k = 1 + int((hi_ - lo_).max() > 13)
            for j in range(k):
                a, b = lo_ + (hi_ - lo_) * j / k, lo_ + (hi_ - lo_) * ((j + 1) / k - 0.02)
                inlay(np.stack([u, u]), np.stack([a, b]), off, i * 2 + j * 3 + seed + rng.integers(0, 2))

    def mountain(u, wide, tall, foot, off, n, seed):
        x = lambda q: (q - u) / wide * 2
        crest = lambda q: foot + tall * np.clip(np.exp(-(x(q) * 1.5) ** 2) * (1 + 0.18 * np.sin(q * 0.31 + seed) + 0.10 * np.sin(q * 0.83 + seed * 2)) - 0.10, 0, 2)
        chips(u - wide / 2, u + wide / 2, lambda q: foot + (crest(q) - foot) * (0.30 + 0.14 * np.sin(q * 0.5 + seed)), crest, off, n, seed)
    ranges = [(0, 96, 44, 14, 30), (-66, 80, 30, 14, 22), (62, 74, 33, 12, 22), (150, 90, 40, 14, 26), (212, 70, 24, 14, 18), (300, 110, 46, 14, 32), (372, 78, 28, 14, 20), (452, 90, 40, 14, 26), (520, 64, 26, 14, 18), (590, 90, 36, 14, 24), (690, 110, 46, 14, 30), (890, 74, 26, 14, 18), (946, 60, 20, 14, 14)]
    for i, (u, wide, tall, foot, n) in enumerate(ranges):
        mountain(u, wide, tall, foot, 0.8 + 0.15 * (i % 3), n, i)
    # water: long lines under the hills, a boat with one man, mist of gold dust
    for i in range(60):
        u, y, l = rng.uniform(0, girth), rng.uniform(8.5, 13.0), rng.uniform(10, 30)
        q = np.linspace(u, u + l, 6)
        b = 0.42 * np.sin(np.linspace(0.05, 0.95, 6) * PI)
        inlay(np.stack([q, q]), np.stack([y - b, y + b]) + 0.35 * np.sin(q * 0.35), 0.7, i)
    q = np.linspace(-1, 1, 9)
    inlay(np.stack([104 + q * 11] * 2), np.stack([10.6 + 2.2 * q**2, 13.0 + 1.9 * np.abs(q) ** 3]), 1.4, 0)
    inlay(np.stack([104 + 3 + q * 3.4] * 2), np.stack([12.4 + 0 * q, 16.4 - 1.4 * q**2]), 1.6, 3)
    inlay(np.array([[96.5, 97.1], [95.4, 95.8]]), np.array([[13, 13], [25, 25]]), 1.6, 5)
    # moon, and geese going to it
    a = np.linspace(0, TAU, 25)
    for i in range(3):
        f0, f1 = i / 3, (i + 0.96) / 3
        inlay(np.stack([52 + np.cos(a) * 9.5 * f for f in (f0, f1)]), np.stack([57 + np.sin(a) * 9.5 * f for f in (f0, f1)]), 1.3, 0 if i != 1 else 5)
    for i in range(7):
        u, y = -22 - i * 7.5 + (i % 2) * 2, 50 + 1.9 * abs(i - 3)
        for k in (-1, 1):
            q = np.linspace(0, 1, 5)
            inlay(np.stack([u + k * q * 3.4] * 2), np.stack([y + 1.6 * np.sin(q * 2.4), y + 0.75 * (1 - q) + 1.6 * np.sin(q * 2.4)]), 1.2, i)
    # a great pine leans in from the west: trunk of shell slips, clouds of needles
    trunk = curve([(792, 9, 0), (786, 24, 0), (795, 36, 0), (789, 48, 0), (775, 56, 0), (758, 59, 0)], 5)[:, :2]
    for i in range(len(trunk) - 1):
        p, q = trunk[i], trunk[i + 1]
        n = norm(V(-(q - p)[1], (q - p)[0]))
        t = 3.0 * (1 - 0.7 * i / len(trunk))
        A = np.array([[p - n * t, q - n * t * 0.96], [p + n * t, q + n * t * 0.96]])
        inlay(A[..., 0], A[..., 1], 1.7, 5 if i % 2 else 3)
    for u, y, s_ in ((756, 60, 1.25), (776, 62, 1.0), (805, 47, 1.15), (771, 45, 1.0), (812, 33, 0.85), (740, 54, 0.85), (775, 31, 0.6)):
        for i in range(13):
            t = -1.45 + 2.9 * i / 12
            p = V(u + np.sin(t) * 1.5, y + np.cos(t) * 0.6)
            q = V(u + np.sin(t) * 12 * s_, y + np.cos(t) * 6.0 * s_)
            n = norm(V(-(q - p)[1], (q - p)[0])) * 0.75
            inlay(np.array([[p[0] - n[0] * 0.3, q[0] - n[0]], [p[0] + n[0] * 0.3, q[0] + n[0]]]), np.array([[p[1] - n[1] * 0.3, q[1] - n[1]], [p[1] + n[1] * 0.3, q[1] + n[1]]]), 1.9, 1 if i % 3 else 4)
    for i in range(150):
        u = rng.choice([30, 110, 262, 340, 410, 560, 740, 830, 980]) + rng.normal(0, 22)
        y, b = np.clip(rng.normal(30 + 12 * np.sin(u * 0.05), 6), 8, 66), rng.uniform(0.25, 0.7)
        q = on(np.array([[u - b, u], [u, u + b]]), np.array([[y, y - b], [y + b, y]]), 0.6)
        m.add(giant(sheet(q, inward)), "metal", C.gold, wear=0.25)
    # the lid: two thirds of the sky. Its underside is warm brown lacquer with a scatter of shell stars; its edge catches the light
    e0, e1, y = -X - 14, 48.0, top + 5
    u, v = np.meshgrid(np.linspace(e0, e1, 19), np.linspace(-Z - 9, Z + 9, 23))
    m.add(giant(sheet(np.stack([u, 0 * u + y, v], -1), (0, -1, 0))), "paint", lambda q: brown * (0.72 + 0.35 * ease(-150, 48, q[:, 0]) + 0.12 * cloud(q, 0.02, 5))[:, None], wear=0.08)
    m.add(giant(box(5, 13, 2 * Z + 18, r=1.2).move(e1 + 2, y + 5.5, 0)), "paint", black * 1.5, wear=0.1)
    m.add(giant(box(0.8, 1.4, 2 * Z + 18).move(e1 + 4.7, y + 5.5, 0)), "metal", C.gold, wear=0.2)
    for i in range(80):
        x, z = rng.uniform(-X + 8, e1 - 8), rng.uniform(-Z + 8, Z - 8)
        b = rng.uniform(0.5, 1.2) * (2.2 if i % 13 == 0 else 1)
        t = np.arange(4) * PI / 2 + rng.uniform(0, 1)
        q = np.stack([x + np.cos(t) * b, 0 * t + y - 0.7, z + np.sin(t) * b], 1)[[0, 1, 3, 2]].reshape(2, 2, 3)
        m.add(giant(sheet(q, (0, -1, 0))), "paint", pearl[i % 6], wear=0.0)
    return m.save(ao=False, floor=None)


ALL = {f.__name__: f for f in (scroll_stand, salt_house_a, salt_house_b, salt_lanterns, salt_lamp, star_node, keeper_lamp, wick_rail, salt_bridge, float_lantern, moon_boat, chair_small,
                               vessel_bottle, vessel_shell, vessel_teacup, vessel_music_box, vessel_hand_drum, vessel_snow_shaker, vessel_ink_box)}

if __name__ == "__main__":
    for name in sys.argv[1:] or ALL:
        ALL[name]()
