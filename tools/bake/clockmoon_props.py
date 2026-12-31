"""World 4, Clockmoon Ridge: a village under snow, the clock-maker and his works, chimes under ice, and the animals.

    python3 tools/bake/clockmoon_props.py [name ...]      then: tools/dev.sh pack name ...

The manner of this world: roofs of thatch as steep as praying hands, a loaf of snow on everything that will hold it, dark wood, warm paper.
Frames and joinery come from isles_buildings.py (see At there): x to the right of whoever looks at the front, z towards them.
A finished prop faces -z. All wheels share one tooth, see Wheel, so any two of them mesh."""
import sys

import numpy as np

import isles_buildings as isles
from clockmoon_plants import ICE, ICE_DEEP, SNOW
from common_props import ALL as COMMON
from common_props import blend, cloud, ease, facet, lash, laid_rope, ramp, ribbon, rubble as stone, seat_stone, surface, worn
from isles_buildings import (DEEP, PI, At, age, barrel, basket, beam, block, box, broom, bucket, build, cloth, crate, dapple, door, firewood, hang, jar, panel, pebble, plinth,
                             rubble, sheet, steps, tone, walls, window, wrap)
from kit import (C, TAU, V, Model, Part, arc, curve, cylinder, extrude, flat_normals, group, hexcol, hull_of, icosphere, lathe, norm, patch, rod, smooth_normals, sphere, tube)


class K:
    """colours of the ridge, linear"""
    timber, board, grey, pale, bamboo = map(hexcol, (0x4A3B31, 0x5F4E40, 0x82766A, 0xA3937D, 0xA5976A))
    thatch, straw, old_straw = map(hexcol, (0x75634A, 0x9A855F, 0x4C4031))
    lime, stone, coping, dark_stone = map(hexcol, (0xCDC5B4, 0x747A80, 0x8F9597, 0x4F565D))
    paper, ivory, ink, linen, indigo, sky = map(hexcol, (0xF0DDB0, 0xE6DABC, 0x262C38, 0xD5CFC0, 0x33476A, 0x8496A8))
    brass, bronze, copper, iron, verdigris = map(hexcol, (0xA98650, 0x7E6242, 0x8F6650, 0x34383D, 0x5B7F74))
    persimmon, leaf_dry = hexcol(0xD98A3A), hexcol(0x6A5A38)
    dark = V(0.012, 0.012, 0.014)


# the joiners of the isles work here too, in this world's wood and stone
for _k, _v in dict(timber=K.timber, weathered=K.board, plank=K.board, pale=K.grey, plaster=K.lime, foot=K.stone, coping=K.coping, paper=K.paper, thatch=K.thatch, straw=K.straw,
                   moss=hexcol(0x59604A), clay=hexcol(0x6B5A50), linen=K.linen, iron=K.iron).items():
    setattr(isles.K, _k, _v)


# ---------------------------------------------------------------- snow and ice


def heap(at, part, shade=1.0, **k):
    return at.add(part, "clockmoon_snow", SNOW, shade=shade, **k)


LIP = ((-0.42, 1.0), (-0.16, 0.95), (0.02, 0.78), (0.12, 0.50), (0.11, 0.22), (0.0, 0.02), (-0.18, -0.05))


def quilt(P, N, thick, top=None, seed=0, lump=0.05, lip=1.0):
    """snow on a surface given as rings of points (rings x around x 3), from the middle outwards, and the way each point looks out.
    The last ring is the edge, over which the snow bulges and curls under. top: a height it does not grow above, a path to run on"""
    P, N = np.asarray(P, float), np.asarray(N, float)
    out = norm(P[-1] - P[-2])
    grow = np.broadcast_to(np.asarray(thick, float), P.shape[1:2])
    rows = [P[i] + N[i] * grow[:, None] for i in range(len(P) - 1)]
    rows += [P[-1] + (out * (o * lip) + N[-1] * h) * grow[:, None] for o, h in LIP]
    q = np.stack(rows)
    f = q.reshape(-1, 3)
    n = cloud(f, 0.55, seed) * 0.7 + cloud(f, 1.7, seed + 9, 2) * 0.3
    amount = lump * np.interp(np.arange(len(q)), [0, len(P), len(q) - 1], [1, 1, 0.25])
    q[..., 1] += n.reshape(q.shape[:2]) * amount[:, None]
    if top is not None:
        h = np.clip((q[..., 1] - top) / 0.24 + 0.5, 0, 1)
        q[..., 1] = q[..., 1] * (1 - h) + top * h - 0.12 * h * (1 - h) + 0.03 * n.reshape(q.shape[:2]) * h
    q[:, -1] = q[:, 0]
    return smooth_normals(sheet(q, (0, 1, 0)))


def loaf(w, d, h, seed=0, seg=16, power=3.0):
    """a cap of snow for flat things, w by d, its foot at y 0"""
    a = np.linspace(0, TAU, seg + 1)
    c, s = np.cos(a), np.sin(a)
    k = (np.abs(c) ** power + np.abs(s) ** power) ** (-1 / power)
    rim = np.stack([c * k * w / 2, s * k * d / 2], 1)
    rows = []
    for f, y in ((0.0, 1.0), (0.45, 0.97), (0.78, 0.82), (0.98, 0.5), (1.03, 0.2), (0.96, 0.0)):
        rows.append(np.stack([rim[:, 0] * f, np.full(seg + 1, y * h), rim[:, 1] * f], 1))
    q = np.stack(rows)
    q[:, :, 1] += (cloud(q.reshape(-1, 3) + seed * 3.7, 2.2 / max(w, d), seed).reshape(q.shape[:2]) * h * 0.25) * np.array([1, 1, 0.9, 0.5, 0.2, 0])[:, None]
    q[:, -1] = q[:, 0]
    return smooth_normals(sheet(q, (0, 1, 0)))


def icicles(at, a, b, rng, count, long=0.55, thick=1.0):
    """hang along a line from a to b, long and short"""
    a, b = V(*a), V(*b)
    for i in range(count):
        p = a + (b - a) * (i + rng.uniform(0.1, 0.9)) / count
        l = long * (0.16 + 0.84 * rng.uniform() ** 2.4)
        t = np.linspace(0, 1, 4)
        q = tube(np.stack([p[0] + 0 * t, p[1] + 0.03 - l * t, p[2] + 0 * t], 1), (0.014 + 0.05 * l) * thick * (1 - t) ** 0.8 + 0.002, 5, caps=False)
        at.add(q, "clockmoon_ice", blend(np.tile(ICE_DEEP, (q.count, 1)), ICE, np.repeat(t, 6)))


def drift(at, hx, hz, high, wide, seed=0, gaps=()):
    """snow blown against the foot of four walls. gaps: (x, z, radius) kept clear"""
    n = 56
    a = np.linspace(0, TAU, n + 1)
    c, s = np.cos(a), np.sin(a)
    k = (np.abs(c) ** 8 + np.abs(s) ** 8) ** (-1 / 8)
    wall = np.stack([c * k * (hx - 0.05), 0 * a, s * k * (hz - 0.05)], 1)
    out = norm(np.stack([c * k * hx, 0 * a, s * k * hz], 1) * [hz, 0, hx])
    rows = []
    for f, y in ((0, 1.0), (0.18, 0.86), (0.42, 0.5), (0.72, 0.16), (1.0, -0.12)):
        q = wall + out * f * wide
        h = high * (0.72 + 0.5 * cloud(q * [1, 0, 1], 0.5, seed)) * y
        for x, z, r in gaps:
            h = np.where(y > 0, h * ease(r * 0.7, r * 1.5, np.hypot(q[:, 0] - x, q[:, 2] - z)) - 0.02, h)
        rows.append(q + np.stack([0 * a, h, 0 * a], 1))
    q = np.stack(rows)
    q[:, -1] = q[:, 0]
    heap(at, smooth_normals(sheet(q, (0, 1, 0))))


def bank(at, w, high, run, seed=0):
    """a drift the wind has piled against a wall: up to `high` where the eave hangs at z = 0, filled in back to the wall, with a soft foot from z = run on.
    One walks up its crest. On the left it runs out long, on the right, in the lee, it falls off steeply under the crest, like a dune"""
    # from the long foot over the crest and down its lee side: how far from the middle, how high
    edge = np.array([(-3.05, -0.10), (-2.70, 0.02), (-2.35, 0.10), (-2.00, 0.25), (-1.65, 0.47), (-1.30, 0.70), (-0.95, 0.88), (-0.55, 0.975), (0.0, 1.0), (0.45, 1.0),
                     (0.72, 0.985), (0.88, 0.94), (0.99, 0.865), (1.09, 0.76), (1.19, 0.63), (1.30, 0.485), (1.44, 0.335), (1.61, 0.20), (1.82, 0.10), (2.10, 0.02),
                     (2.40, -0.10)]) * [w / 4.4, 1]
    mild = edge.copy()               # towards its foot the crest smooths out
    mild[9:] = np.stack([np.linspace(0.45, 2.6, 12) * w / 4.4, np.interp(np.linspace(0.45, 2.6, 12), -edge[::-1, 0] * 0.88 * 4.4 / w, edge[::-1, 1])], 1)

    def q(nv, fine=True):
        v = np.linspace(0, 1, nv)
        z = -1.2 + (run + 2.4) * v ** 1.1
        crest = 0.5 * np.log1p(np.exp(high * (1 - z / (run * 0.97)) / 0.5)) - 0.06 * ease(0, 1.5, z) - 0.12 * ease(run + 0.2, run + 1.2, z)
        crest = np.minimum(crest, high - 0.55 * ease(-0.45, -1.0, z))
        thick = np.clip(crest / high, 0, 1)
        bow = 0.16 * np.sin(z * 1.15 + seed) * ease(-0.2, 1.4, z)
        k = ease(0.35, 1.5, crest)[:, None, None]
        form = mild[None] * (1 - k) + edge[None] * k
        out = form[..., 0] * (0.74 + 0.26 * thick[:, None] ** 0.6) * np.sqrt(1 - 0.92 * np.clip((z - run + 0.6) / 1.8, 0, 1) ** 2)[:, None]
        y = np.where(form[..., 1] > 0, form[..., 1] * crest[:, None], form[..., 1] * 1.2)
        x = out + bow[:, None]
        y = y - 0.10 * (np.clip(z - run + 0.9, 0, 3)[:, None] * x) ** 2 * (y > 0)
        p = np.stack([x, y, np.repeat(z[:, None], len(edge), 1)], -1)
        if fine:
            f = p.reshape(-1, 3)
            k = cloud(f, 0.8, seed).reshape(y.shape) * 0.10 + 0.022 * np.sin(f[:, 0] * 2.2 + f[:, 2] * 7.5 + 2.5 * cloud(f, 0.6, seed + 4)).reshape(y.shape)     # the wind has combed it
            p[..., 1] += k * np.clip(form[..., 1] * 1.6, 0, 1) * np.clip(crest[:, None] * 1.5, 0, 1)
        return p

    def skin(p):
        back = np.stack([p[0], p[0] * [1, 0, 1] - V(0, 0.15, 0)])
        return smooth_normals(sheet(p, lambda f: f - V(0, 0.2, run * 0.3))), sheet(back, (0, 0, -1))
    for part in skin(q(44)):
        heap(at, part)
    for part in skin(q(12, False)):
        solid(at, part)


def solid(at, part, both=False):
    """blocks the traveller like a part drawn in this frame"""
    q = part.clone()
    if at.size != 1.0:
        q.scale(at.size)
    block(at.m, q.rot_y(at.yaw).at(at.p), both)


def rail_wall(at, path, high=0.95, low=0.1):
    """an upright invisible face along a railing"""
    P = np.asarray(path, float)
    solid(at, sheet(np.stack([P - V(0, low, 0), P + V(0, high, 0)]), (0, 0, 1)), both=True)


# ---------------------------------------------------------------- the roof of this world


class Hands:
    """A roof like praying hands. The ridge runs along x; s goes from the back eave (-1) over the ridge (0) to the front eave (1)"""

    def __init__(self, long, run, ridge, eave, more=0.35, sag=0.10):
        self.long, self.run, self.ridge, self.eave, self.more, self.sag = long, run, ridge, eave, more, sag

    def half(self, s):
        return self.long + self.more * (1 - np.abs(s))

    def p(self, x, s, off=0.0):
        x, s = np.broadcast_arrays(np.asarray(x, float), np.asarray(s, float))
        def at(x, s):
            q = np.sqrt(s * s + 0.0016) - 0.04
            y = self.ridge - (self.ridge - self.eave) * q * (1.07 - 0.07 * q) / 0.96
            return np.stack([x, y - self.sag * (1 - np.clip(x / self.long, -1, 1) ** 2) * (1 - 0.5 * np.abs(s)), self.run * s], -1)
        q = at(x, s)
        return q + self.n(x, s) * off if off else q

    def n(self, x, s):
        e = 1e-3
        p = lambda a: self.p(x, a)
        t = p(s + e) - p(s - e)
        return norm(np.stack([0 * t[..., 0], t[..., 2], -t[..., 1]], -1))

    def y(self, z):
        return float(self.p(0.0, z / self.run)[1])


def gassho(at, hx, hz, eave, ridge, rng, over=0.75, ends=0.85, thick=0.5, snow=0.72, crown=0.34, bare=(), reach=0.86, stairs=None, spill=0.4, cover=True, hull=True):
    """the steep thatched roof over walls hx by hz, with its snow. eave: how high the outer edge hangs. bare: (side, x, width, how far up) where snow
    has slid off. stairs: (side, x) treads set into the snow. hull: False when there is a room under it, which then needs home.under_roof().
    Returns the roof; the snow on its ridge is roof.top high"""
    seed = int(rng.integers(1000))
    r = Hands(hx + ends, hz + over, ridge, eave)
    s = np.linspace(-1, 1, 27)
    u = np.linspace(-1, 1, 15)
    P = np.stack([r.p(u * r.half(k), k) for k in s])
    P += r.n(P[..., 0], np.repeat(s[:, None], 15, 1)) * (cloud(P.reshape(-1, 3), 1.6, seed).reshape(27, 15) * 0.05)[..., None]
    arcs = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P[:, 7], axis=0), axis=1))])
    at.add(sheet(P, (0, 1, 0), np.stack([np.repeat(arcs[:, None], 15, 1), P[..., 0]], -1)), "wood", dapple(K.thatch, 0.35, 1.3, seed, K.old_straw))
    inner = lambda q, d: q - r.n(q[..., 0], q[..., 2] / r.run) * d
    # the cut edges, where every layer of straw can be counted
    for k in (0, -1):
        rows = [inner(P[k], thick * f) + V(0, 0, 0.03 * rng.normal()) for f in (0, 0.22, 0.24, 0.5, 0.52, 0.78, 0.8, 1.0)]
        for i in range(0, 8, 2):
            at.add(sheet(np.stack(rows[i:i + 2]), (0, -0.6, -1 if k == 0 else 1)), "wood", dapple(K.straw * (0.95 if i % 4 else 0.7), 0.25, 0.4, seed))
    for k, sg in ((0, -1), (-1, 1)):
        rows = [inner(P[:, k], thick * f) - V(sg * 0.10 * f, 0, 0) for f in (0, 0.22, 0.24, 0.5, 0.52, 0.78, 0.8, 1.0)]
        for i in range(0, 8, 2):
            q = np.stack(rows[i:i + 2])
            at.add(sheet(q, (sg, 0, 0), np.stack([np.repeat(np.array([[0], [0.12]]), 27, 1), np.repeat(arcs[None], 2, 0)], -1)), "wood", dapple(K.straw * (0.95 if i % 4 else 0.7), 0.25, 0.4, seed))
    for a, b in ((0, 14), (12, 27)):
        q = inner(P[a:b], thick)
        q[..., 1] = np.minimum(q[..., 1], ridge - thick * 0.9)
        at.add(sheet(q, (0, -1, 0)), "wood", K.old_straw * 0.7)
    # poles under the overhang, the purlins they rest on, and the roll of straw along the ridge
    low = ridge - thick * 1.5
    for sg in (-1, 1):
        for xx in (r.long - 0.18, r.long - 0.62):
            for sd in (-1, 1):
                line = np.stack([r.p(sg * xx, sd * k, -thick - 0.07) for k in (0.12, 0.5, 0.97)])
                at.add(tube(line, 0.065, 6), "wood", tone(rng, K.timber, 0.15))
        for k in (0.30, 0.55, 0.80):
            for sd in (-1, 1):
                q = r.p(sg * hx, sd * k, -thick - 0.2)
                at.add(rod(q - V(sg * 0.2, 0, 0), q + V(sg * (ends - 0.03), 0, 0), 0.075, 7), "wood", tone(rng, K.timber, 0.15))
        end = r.p(sg * (r.half(0) - 0.25), 0.0)
        at.add(tube([end - V(sg * 0.5, 0.0, 0), end + V(0, 0.03, 0), end + V(sg * 0.42, 0.08, 0)], 0.21, 9), "wood", K.old_straw)
        for q in (0.02, 0.24):
            at.add(lash(end + V(sg * q, 0.05, 0), (1, 0.1, 0), 0.215, 2, 0.016, 10), "rope", C.tarred)
        for sd in (-1, 1):
            at.add(rod(end + V(sg * 0.12, 0.42, -0.30 * sd), end + V(sg * 0.12, -0.42, 0.62 * sd), 0.04, 6), "wood", tone(rng, K.grey, 0.2))
    r.top = ridge + crown
    r.snow = snow
    if cover:
        _snow_on(at, r, rng, seed, snow, bare, reach, stairs, spill)
    if not hull:
        return r
    lo = r.p(0, 1.0, -thick)
    at.hull([(sx * r.half(0), ridge, 0) for sx in (-1, 1)] + [(sx * r.long, y, sz * z) for sx in (-1, 1) for sz in (-1, 1) for y, z in ((eave + 0.05, r.run), (lo[1], lo[2] - 0.05))])
    return r


def _snow_on(at, r, rng, seed, snow, bare, reach, stairs, spill):
    def edge(x, sd):
        """how far down the snow lies at x, on the front (1) or the back (-1)"""
        k = reach + 0.05 * np.sin(x * 1.1 + seed + sd) + 0.03 * np.sin(x * 2.7 + seed * 2)
        for side, at_x, wide, up in bare:
            if side == sd:
                k = np.minimum(k, up + (1 - up) * ease(0.45, 1.35, np.abs(x - at_x) / (wide / 2)) + 0.015 * np.sin(x * 4.3 + seed))
        return k
    n = 192
    a = np.linspace(0, TAU, n + 1)
    c, s = np.cos(a), np.sin(a)
    q = 7.0
    k = (np.abs(c) ** q + np.abs(s) ** q) ** (-1 / q)
    rs = s * k
    rx = c * k * (r.half(rs * reach) - 0.02)
    rs = rs * np.where(rs > 0, edge(rx, 1), edge(rx, -1))
    mid = np.clip(rx, -r.long + 1.0, r.long - 1.0)
    levels = np.array([0.0, 0.05, 0.10, 0.16, 0.24, 0.36, 0.50, 0.65, 0.80, 0.91, 1.0])
    P = np.stack([r.p(mid + (rx - mid) * v, rs * v) for v in levels])
    N = np.stack([r.n(mid + (rx - mid) * v, rs * v) for v in levels])
    fat = snow * (1 + 0.16 * cloud(np.stack([rx, 0 * rx, rs * r.run], 1), 0.6, seed + 4))
    heap(at, quilt(P, N, fat, r.top, seed))
    # icicles under the lip, long where the sun reaches
    for sd in (-1, 1):
        for i in range(int(r.long * 2 / 0.9)):
            if rng.uniform() < 0.75:
                x = -r.long + 0.3 + i * 0.9
                p, o = r.p(x, sd * 0.985, -0.42), r.p(x + 0.75, sd * 0.985, -0.42)
                icicles(at, p, o, rng, int(rng.integers(3, 8)), rng.uniform(0.3, 0.75))
    for side, x, wide, _ in bare:   # what slid off lies below
        g = at.sub((x, 0, side * (r.run + 0.25)), 0 if side > 0 else PI)
        heap(g, loaf(wide * 1.15, 1.7, spill * 1.3, seed, 20, 2.4).move(0, -0.08, 0))
        for i in range(5):
            heap(g, pebble(rng.uniform(0.12, 0.26), seed + i, (1.2, 0.8, 1)).move(rng.uniform(-wide / 2, wide / 2), rng.uniform(0.02, 0.12), rng.uniform(0.5, 1.2)))
    # what feet touch: the same shape in broad strokes
    x = np.array([-1, -0.9, -0.45, 0, 0.45, 0.9, 1])
    sg = np.array([-0.98, -0.72, -0.4, -0.17, -0.105, 0.105, 0.17, 0.4, 0.72, 0.98])
    rows = []
    for v in sg:
        xx = x * (r.half(v) - 0.02)
        lie = ease(0.0, 0.1, edge(xx, np.sign(v)) - abs(v))
        q = r.p(xx, v) + r.n(xx, 0 * xx + v) * (snow * lie)[:, None]
        q[:, 1] = np.minimum(q[:, 1], r.top)
        rows.append(q)
    solid(at, sheet(np.stack(rows), (0, 1, 0)))
    ends = np.stack(rows)
    for i, d in ((0, -1), (-1, 1)):
        e = ends[:, i]
        solid(at, sheet(np.stack([e, np.stack([e[:, 0], e[:, 1] - snow * 1.6, e[:, 2]], 1)]), (d, 0, 0)))
    if stairs:
        side, x = stairs
        f = at.sub((x, 0, 0), 0 if side > 0 else PI)
        first = r.p(0, 0.93)[1] + 0.3
        n = int(round((r.top - first) / 0.36))
        zz = np.linspace(0, 1, 200)
        line = r.p(0 * zz, zz) + r.n(0 * zz, zz) * snow
        for i in range(n):
            y = first + (i + 0.5) * (r.top - first) / n
            z = float(np.interp(-y, -line[:, 1], line[:, 2])) + 0.02
            f.add(box(0.95, 0.06, 0.34, 0.013).shift_uv(rng.uniform(0, 4), i * 0.3).rot_z(rng.uniform(-0.03, 0.03)).move(rng.uniform(-0.04, 0.04), y, z), "wood", tone(rng, K.grey, 0.18))
            heap(f, loaf(0.25, 0.2, 0.06, i).move(0.3 * (-1) ** i, y + 0.02, z))
            f.solid((0, y - 0.19, z - 0.05), (1.05, 0.44, 0.46))
        for k in (-1, 1):
            f.add(tube(np.stack([r.p(0, v, snow - 0.03) + V(k * 0.5, 0, 0) for v in np.linspace(0.16, 0.95, 7)]), 0.035, 6), "wood", tone(rng, K.timber))


def win(x, y, w, h, light=0.0, glow=0.34, **k):
    return ("win", x, y, w, h, dict(glow=glow, light=light, **k))


def way(x, w=1.0, h=1.9, style="planks", **k):
    return ("door", x, w, h, dict(style=style, **k))


def lamp_at(at, r=0.15, h=0.34, light=1.0, reach=7.0, **k):
    """a paper lantern with a cap of snow"""
    isles.lantern(at, r, h, glow=0.75, light=light, color=K.paper, reach=reach, **k)
    heap(at, loaf(r * 1.35, r * 1.35, 0.06, 3, 10).move(0, -0.115, 0))


def gable_front(s, half, top, height, rng, light=1.0):
    """the tall gable of a house: rows of paper windows between floors, as many as fit. top: of the wall below; height: of the roof at any x"""
    y = top + 0.18
    row = 0
    while True:
        h = 1.05 if row == 0 else 0.8
        w = next((x for x in np.linspace(half, 0, 60) if height(x) - 0.95 > y + h), 0) * 2
        if w < 0.55:
            break
        n = max(1, int(w / 1.15))
        each = min(1.0, w / n - 0.16)
        s.add(box(2 * next((x for x in np.linspace(half, 0, 60) if height(x) - 0.75 > y), 0.3) + 0.2, 0.17, 0.2, 0.013).move(0, y - 0.12, 0.05), "wood", tone(rng, K.timber))
        for i in range(n):
            x = (i - (n - 1) / 2) * w / n
            window(s.sub((0, 0, 0.09)), x, y, each, h, rng, glow=0.4, light=light if i == n // 2 else 0.0, color=K.timber)
        y += h + 0.42
        row += 1


# ---------------------------------------------------------------- wheels


class Wheel:
    """One tooth for every wheel of the works: `MOD` metres of pitch circle a tooth, so wheels of z teeth stand MOD * (z1 + z2) / 2 apart.
    A tooth points along +x (or, for a standing wheel, along +x too): its neighbour there is turned by half a tooth, pi / z"""
    MOD = 0.25

    def __init__(self, z, mod=None):
        self.z = z
        self.mod = mod or Wheel.MOD
        self.r = self.mod * z / 2
        self.root, self.tip = self.r - 1.05 * self.mod, self.r + 0.9 * self.mod

    def line(self, inset=0.0):
        """the toothed outline as angles and radii"""
        a, r = [], []
        for i in range(self.z):
            for k, q in ((-0.5, self.root), (-0.31, self.root), (-0.245, self.r), (-0.15, self.tip), (0.15, self.tip), (0.245, self.r), (0.31, self.root)):
                a.append((i + k) * TAU / self.z)
                r.append(q - inset)
        return np.array(a + [a[0] + TAU]), np.array(r + [r[0]])

    def rim(self, inner, h, soft=0.03):
        """the toothed ring, lying flat, h thick, y 0 in its middle"""
        a, r = self.line()
        ring = lambda q, y: np.stack([np.cos(a) * q, 0 * a + y, np.sin(a) * q], 1)
        out = Part()
        for s in (-1, 1):
            out.merge(sheet(np.stack([ring(inner, s * h / 2), ring(r - soft, s * h / 2)]), (0, s, 0)))
            out.merge(flat_normals(sheet(np.stack([ring(r - soft, s * h / 2), ring(r, s * (h / 2 - soft))]), lambda p, s=s: p * [1, 0, 1] + V(0, s * 3, 0))))
        side = np.stack([ring(r, h / 2 - soft), ring(r, soft - h / 2)])
        out.merge(flat_normals(sheet(side, lambda p: p * [1, 0, 1])))
        b = np.linspace(0, TAU, 49)
        q = lambda y: np.stack([np.cos(b) * inner, 0 * b + y, np.sin(b) * inner], 1)
        return out.merge(sheet(np.stack([q(h / 2), q(-h / 2)]), lambda p: -p * [1, 0, 1]))


def patina(base, seed=0, amount=0.8, f=1.1, other=K.verdigris):
    """old metal: green where the snow melts, bright where things rub"""
    def paint(p):
        k = ease(-0.15, 0.45, cloud(p, f, seed) + 0.35 * cloud(p, f * 4, seed + 3, 2))
        return blend(np.tile(base, (len(p), 1)) * (1 + 0.22 * cloud(p, f * 2.3, seed + 7))[:, None], other * 0.9, k * amount)
    return paint


def cog(at, z, mod=None, h=0.5, spokes=6, rim=1.6, hub=0.2, color=K.brass, seed=0, turn=0.0, stand=False, wear=0.45, bore=0.45):
    """a whole wheel on its axis: teeth, rim, spokes, hub. stand: its axis along z instead of y"""
    w = Wheel(z, mod)
    paint = patina(color, seed)
    f = (lambda p: p.rot_y(turn).rot_x(PI / 2)) if stand else (lambda p: p.rot_y(turn))
    inner = w.root - rim * w.mod
    rh = hub * w.r
    put = lambda p, c=paint, kind="metal", k=wear: at.add(f(p), kind, c, wear=k)
    put(w.rim(inner, h, min(0.03, w.mod * 0.12)))
    for i in range(spokes):
        a = i * TAU / spokes
        q = beam([(rh * 0.8, 0, 0), ((rh + inner) / 2, 0, 0), (inner + 0.02 * w.r, 0, 0)], 0.75 * w.mod, h * 0.62)
        q.pos[:, 2] *= 1 + 0.55 * (np.abs(q.pos[:, 0] - (rh + inner) / 2) / (inner - rh) * 2) ** 2
        put(q.rot_y(-a))
    put(lathe([(rh * bore, -h * 0.62), (rh * 0.92, -h * 0.62), (rh, -h * 0.55), (rh, h * 0.55), (rh * 0.92, h * 0.62), (rh * bore, h * 0.62)], 28, 0.4))
    return w


# ---------------------------------------------------------------- the great wheels


def wheel_model(name, z, spokes, seed, rng_seed, stand=False):
    m = Model(name)
    f = At(m)
    rng = np.random.default_rng(rng_seed)
    h = 0.52
    w = cog(f, z, h=h, spokes=spokes, seed=seed, stand=stand, hub=0.19, color=K.brass)
    turn = (lambda p: p.rot_x(PI / 2)) if stand else (lambda p: p)
    inner = w.root - 1.6 * w.mod
    rh = 0.19 * w.r
    iron = patina(K.iron, seed + 5, 0.35, other=hexcol(0x6A5142))
    sides = (1, -1) if stand else (1,)
    for sd in sides:
        # an iron tyre let into the rim, held by rivets; bolts round the hub
        r0, r1 = inner + 0.10, w.root - 0.07
        f.add(turn(lathe([(r0, 0), (r0 + 0.02, 0.022), (r1 - 0.02, 0.022), (r1, 0)], 64, 0.4).scale(1, sd, 1).move(0, sd * h / 2, 0)), "metal", iron, wear=0.75)
        for i in range(z):
            a = (i + 0.5) * TAU / z
            f.add(turn(icosphere(0).scale(0.042, 0.03, 0.042).move(np.cos(a) * (r0 + r1) / 2, sd * (h / 2 + 0.024), np.sin(a) * (r0 + r1) / 2)), "metal", K.brass * 0.9, wear=0.3)
        for i in range(8):
            a = (i + 0.5) * TAU / 8
            f.add(turn(cylinder(0.055, 0.07, 6).scale(1, sd, 1).move(np.cos(a) * rh * 0.72, sd * h * 0.6, np.sin(a) * rh * 0.72)), "metal", iron, wear=0.6)
        f.add(turn(lathe([(rh * 0.5, 0), (rh * 0.5, 0.05), (rh * 0.36, 0.07), (0, 0.07)], 20, 0.4).scale(1, sd, 1).move(0, sd * h * 0.58, 0)), "metal", iron, wear=0.6)
        # maker's marks: twelve strokes, one of them long
        for i in range(12):
            a = i * TAU / 12
            f.add(turn(box(0.16 if i else 0.30, 0.012, 0.03).move(rh * 1.0 + 0.30, 0, 0).rot_y(-a - TAU / spokes / 2).move(0, sd * (h * 0.31 + 0.0), 0)), "metal", K.ivory * 0.7, wear=0.5)
    return m, f, w, inner, rh, h, rng


def flat_wheel(name, z, spokes, seed):
    """lies flat, axis y. y 0 is the middle of its thickness, its top is at 0.26. Between the spokes lies packed snow, nearly up to the rim"""
    m, f, w, inner, rh, h, rng = wheel_model(name, z, spokes, seed, seed)
    f.add(lathe([(rh, -0.16), (inner, -0.16)][::-1], 48).move(0, 0, 0), "metal", K.iron, wear=0.9)
    f.add(lathe([(rh, 0.02), (inner + 0.02, 0.02)][::-1], 48), "metal", patina(K.iron * 1.2, seed + 2, 0.4), wear=0.9)
    for i in range(spokes):
        a = (i + 0.5) * TAU / spokes
        half = TAU / spokes / 2 - 0.14 * 2.75 / w.r
        full = rng.uniform(0.75, 1.0) if i % 3 else 0.55
        u, v = np.meshgrid(np.linspace(-1, 1, 11), np.linspace(0, 1, 8))
        aa = a + u * (half + 0.03 - 0.09 / (rh + v * (inner - rh)) * 0.5)
        rr = rh + 0.02 + (inner - rh - 0.04) * (1 - (1 - v) * full)
        lip = np.clip(1 - np.maximum(np.abs(u) ** 6, (np.abs(v * 2 - 1)) ** 6 * (v < 0.5) * (full < 0.9)), 0, 1)
        p = np.stack([np.cos(aa) * rr, 0.05 + 0.15 * lip ** 0.6, np.sin(aa) * rr], -1)
        p[..., 1] += cloud(p.reshape(-1, 3), 1.5, seed + i).reshape(u.shape) * 0.025
        heap(f, smooth_normals(sheet(p, (0, 1, 0))))
    # snow caught between some of the teeth, and lying along the rim
    for i in range(z):
        if rng.uniform() < 0.6:
            a = (i + 0.5) * TAU / z
            heap(f, loaf(0.30, 0.36, rng.uniform(0.12, 0.34), i, 8, 2.4).move(w.root + 0.10, -0.22, 0).rot_y(-a))
    for i in range(int(z / 5)):
        a, l = rng.uniform(0, TAU), rng.uniform(0.7, 1.5)
        heap(f, wrap(loaf(l, 0.34, 0.07, i, 12), w.root - 0.2).move(0, h / 2 - 0.01, 0).rot_y(a))
    m.solid_cylinder((0, -h / 2, 0), w.r + 0.06, h)
    m.solid_cylinder((0, 0, 0), rh, h * 0.62)
    return m


def gear_big():
    """34 teeth, 8.95 m across the tips, pitch radius 4.25"""
    flat_wheel("gear_big", 34, 6, 41).save(rays=36, far=1.2, floor=None)


def gear_mid():
    """22 teeth, 5.95 m across the tips, pitch radius 2.75"""
    flat_wheel("gear_mid", 22, 5, 52).save(rays=36, far=1.2, floor=None)


def gear_wall():
    """stands, axis z: 26 teeth, 6.95 m across, pitch radius 3.25. Open between its spokes"""
    m, f, w, inner, rh, h, rng = wheel_model("gear_wall", 26, 6, 63, 5, stand=True)
    for i in range(26):  # snow sits on what looks up, for as long as the wheel stands still
        a = (i + 0.5) * TAU / 26
        if np.sin(a) > 0.35:
            heap(f, loaf(0.34, 0.42, 0.16 + 0.16 * np.sin(a), i, 8, 2.6).move(0, w.root - 0.02, 0).rot_z(a - PI / 2))
    n = 20
    c = [(np.cos(i * TAU / n), np.sin(i * TAU / n)) for i in range(n)]
    for i in range(0, n, 2):  # a ring of blocks: one can stand inside the open wheel
        q = [c[i], c[i + 1], c[(i + 2) % n]]
        f.hull([(x * r, y * r, z) for x, y in q for r in (inner, w.r + 0.05) for z in (-h / 2, h / 2)])
    for i in range(6):
        a = i * TAU / 6
        d, s = V(np.cos(a), np.sin(a), 0), V(-np.sin(a), np.cos(a), 0) * 0.13
        f.hull([d * r + s * k + V(0, 0, z) for r in (0, inner) for k in (-1, 1) for z in (-0.17, 0.17)])
    f.hull([(np.cos(i * TAU / 10) * rh, np.sin(i * TAU / 10) * rh, z) for i in range(10) for z in (-0.34, 0.34)])
    m.save(rays=36, far=1.2, floor=None)


def gear_axle():
    """an iron shaft for the lying wheels, axis y. y 0 is where the middle of a wheel sits; it ends 1 m above and goes 4 m down"""
    m = Model("gear_axle")
    f = At(m)
    iron = patina(K.iron * 1.3, 3, 0.4, 1.4, hexcol(0x7A5A44))
    m.add(lathe([(0, -4.0), (0.40, -4.0), (0.36, -3.0), (0.36, -0.75), (0.62, -0.62), (0.66, -0.5), (0.66, -0.36), (0.33, -0.34), (0.33, 0.30), (0.46, 0.34), (0.46, 0.44), (0.30, 0.50),
                 (0.24, 0.62), (0.24, 0.86), (0.18, 0.95), (0, 0.98)], 28, 0.5), "metal", iron, wear=0.7)
    for y in (-1.1, -1.9, -2.7):
        m.add(lathe([(0.35, y - 0.09), (0.45, y - 0.06), (0.45, y + 0.06), (0.35, y + 0.09)], 28, 0.4), "metal", patina(K.brass, 4), wear=0.5)
    for i in range(6):
        a = i * TAU / 6
        m.add(beam([(0.34, -1.05, 0), (0.42, -0.85, 0), (0.62, -0.60, 0)], 0.07, 0.09).rot_y(-a), "metal", iron, wear=0.7)
        m.add(cylinder(0.045, 0.07, 6).move(0.38, 0.43, 0).rot_y(-a - 0.5), "metal", patina(K.brass, 4), wear=0.5)
    heap(f, loaf(0.42, 0.42, 0.17, 2, 14, 2.2).move(0, 0.95, 0))
    m.solid_cylinder((0, -4, 0), 0.42, 4.95)
    m.mark("wheel", (0, 0, 0))
    m.save(far=0.8, floor=None)


def works_drum():
    """what a lift comes down on: a tower of stone under a toothed brass crown, 4.4 m in radius, its top at y 0 and 10.5 m deep. White where the frost has had it"""
    m = Model("works_drum")
    f = At(m)
    rng = np.random.default_rng(58)
    rime = lambda fn, seed, top: lambda p: blend(fn(p), SNOW * 0.72, 0.85 * ease(0.12, 0.5, cloud(p, 0.8, seed) + 0.6 * cloud(p, 3.1, seed + 2) + top(p)))
    iron = patina(K.iron * 1.35, 9, 0.45, 1.2, hexcol(0x7A5A44))
    brass = patina(K.brass * 1.05, 12, 0.75, 0.8)
    w = Wheel(34)
    f.add(w.rim(3.55, 0.44, 0.04).move(0, -0.27, 0), "metal", brass, wear=0.6)
    # the plate: iron, with a dial of brass let in, white towards the rim
    f.add(lathe([(3.86, -0.06), (3.84, -0.02), (3.62, -0.02), (3.60, 0.0)] + [(2.95, 0.0), (2.93, -0.02), (0, -0.02)], 64, 0.4), "metal",
          rime(iron, 21, lambda p: 0.45 * ease(1.4, 3.8, np.hypot(p[:, 0], p[:, 2])) - 0.2), wear=0.7)
    f.add(lathe([(2.90, -0.02), (2.88, 0.005), (2.62, 0.005), (2.60, -0.02)], 64, 0.4), "metal", brass, wear=0.7)
    for i in range(12):
        l = 0.62 if i % 3 == 0 else 0.36
        f.add(box(0.13 if i % 3 == 0 else 0.08, 0.03, l).move(0, -0.005, 2.45 - l / 2).rot_y(i * TAU / 12), "metal", patina(K.brass, i), wear=0.6)
        f.add(icosphere(1).scale(0.07, 0.03, 0.07).move(0, 0.0, 3.27).rot_y((i + 0.5) * TAU / 12), "metal", brass, wear=0.5)
    # below the crown an iron collar, and rough stone going down, held by hoops and straps
    f.add(lathe([(3.95, -0.46), (4.22, -0.50), (4.26, -0.60), (4.26, -0.92), (4.18, -1.0), (3.95, -1.02)], 64, 0.4), "metal", rime(iron, 5, lambda p: 0 * p[:, 0] - 0.1), wear=0.7)
    R = lambda y: 4.10 - 0.055 * y
    p, col = rubble(rng, TAU * 4.1, 9.7, 0.72, K.stone * 0.9, 0.07)
    a, y, out = p.pos[:, 0] / 4.1, p.pos[:, 1] - 10.6, p.pos[:, 2]
    c, s = np.cos(a), np.sin(a)
    n = p.nrm.copy()
    p.pos = np.stack([(R(y) + out) * s, y, (R(y) + out) * c], 1)
    p.nrm = np.stack([n[:, 0] * c + n[:, 2] * s, n[:, 1], n[:, 2] * c - n[:, 0] * s], 1)
    f.add(isles.face_out(p), "stone", rime(lambda q: col, 30, lambda q: 0.55 * ease(-6.0, -1.0, q[:, 1]) - 0.12))
    f.add(lathe([(R(y) - 0.07, y) for y in (-10.6, -0.9)], 48), "stone", K.dark_stone * 0.5)
    for y in (-3.3, -6.4):
        r = R(y) + 0.07
        f.add(lathe([(r, y - 0.20), (r + 0.07, y - 0.17), (r + 0.07, y + 0.17), (r, y + 0.20)], 64, 0.4), "metal", brass, wear=0.75)
    for i in range(8):
        g = lambda q: q.rot_y((i + 0.5) * TAU / 8)
        f.add(g(beam([(0, y, R(y) + 0.09) for y in (-0.9, -3.3, -6.4, -10.4)], 0.30, 0.09)), "metal", iron, wear=0.7)
        for y in (-1.5, -2.4, -3.3, -4.3, -5.4, -6.4, -7.4):
            f.add(g(icosphere(1).scale(0.075, 0.075, 0.05).move(0, y, R(y) + (0.17 if y in (-3.3, -6.4) else 0.14))), "metal", K.brass, wear=0.4)
    # snow on the crown between the teeth, and ice hanging from the collar
    for i in range(34):
        if rng.uniform() < 0.7:
            heap(f, loaf(0.34, 0.40, rng.uniform(0.18, 0.40), i, 8, 2.4).move(w.root + 0.12, -0.49, 0).rot_y(-(i + 0.5) * TAU / 34))
    for i in range(24):
        a0, a1 = i * TAU / 24, (i + 1) * TAU / 24
        if cloud(V(np.cos(a0) * 4, 0, np.sin(a0) * 4)[None], 0.5, 3)[0] > -0.25:
            icicles(f, (np.cos(a0) * 4.24, -0.93, np.sin(a0) * 4.24), (np.cos(a1) * 4.24, -0.93, np.sin(a1) * 4.24), rng, 5, 1.3, 1.5)
    m.save(rays=32, far=1.2, floor=None)


# ---------------------------------------------------------------- houses


def people(h, rng, *things):
    """what stands by the door: (what, x, z, more)"""
    for what, x, z, *more in things:
        what(h.sub((x, 0, z)), *more)


def shovel(at, lean=0.2):
    """for snow: a wide wooden blade on a long handle, leaning back against a wall"""
    f = lambda p: p.rot_x(-lean)
    at.add(f(rod((0, 0.42, 0), (0, 1.55, 0), 0.018, 6)), "wood", K.pale)
    at.add(f(rod((-0.09, 1.55, 0), (0.09, 1.55, 0), 0.018, 6)), "wood", K.pale)
    at.add(f(box(0.36, 0.44, 0.03, 0.012).move(0, 0.24, 0.02)), "wood", K.grey)


def snowshoes(at):
    """a pair on a peg"""
    for k in (-1, 1):
        ring = [V(np.sin(a) * 0.12 + k * 0.14, -0.3 + np.cos(a) * 0.26, 0.03 + 0.01 * k) for a in np.linspace(0, TAU, 15)[:-1]]
        at.add(tube(ring, 0.013, 5, closed=True), "wood", K.pale)
        for y in (-0.42, -0.3, -0.18):
            at.add(rod((k * 0.14 - 0.105, y, 0.03), (k * 0.14 + 0.105, y, 0.03), 0.008, 4), "rope", C.cord)
    at.add(rod((-0.05, -0.03, 0), (-0.05, -0.03, 0.09), 0.013, 5), "wood", K.timber)


def radishes(at, w, rng, n=9):
    """winter radishes drying on a pole at y 0"""
    at.add(rod((-w / 2 - 0.1, 0, 0), (w / 2 + 0.1, 0, 0), 0.02, 6), "wood", K.bamboo)
    for i in range(n):
        x = -w / 2 + w * (i + 0.5) / n
        l = rng.uniform(0.30, 0.42)
        at.add(lathe([(0, -0.12 - l), (0.012, -0.10 - l), (0.036, -0.08 - l * 0.55), (0.042, -0.13), (0.02, -0.09), (0, -0.09)], 8, 2).rot_z(rng.uniform(-0.06, 0.06)).move(x, 0, 0.03), "paint",
               hexcol(0xD9D6C4), wear=0.5)
        for k in (-1, 1):
            at.add(ribbon([(x, -0.10, 0.03), (x + 0.03 * k, -0.02, 0.05), (x + 0.05 * k, -0.16, 0.08)], 0.035, (1, 0, 0), 0.4), "leaf", hexcol(0x53663F), sway=0.05, glow=0.3)


def persimmons(at, long, rng, n=6):
    """peeled persimmons on strings under the eave"""
    at.add(tube([(0, 0, 0), (0, -long, 0)], 0.005, 4), "rope", C.cord)
    for i in range(n):
        at.add(sphere(0.042, 8, 6).scale(1, 0.85, 1).move(0.02 * (-1) ** i, -long * (i + 0.7) / n, 0), "paint", tone(rng, K.persimmon * 0.75, 0.2), wear=0.6)


def stool(at, r=0.17, h=0.36):
    at.add(cylinder(r, 0.045, 14, bevel=0.012).move(0, h - 0.045, 0), "wood", K.grey)
    for i in range(3):
        a = i * TAU / 3
        at.add(rod((np.cos(a) * r * 0.95, 0, np.sin(a) * r * 0.95), (np.cos(a) * r * 0.55, h - 0.04, np.sin(a) * r * 0.55), 0.018, 5), "wood", K.board)


def boards(at, w, d, y, rng, color=K.grey, along="x", each=0.24, thick=0.05):
    """a floor of planks with its top at y, w by d, in the middle of the frame"""
    l, n = (w, max(1, round(d / each))) if along == "x" else (d, max(1, round(w / each)))
    for i in range(n):
        q = (i + 0.5) * (d if along == "x" else w) / n - (d if along == "x" else w) / 2
        b = box(l + rng.uniform(-0.05, 0.05), thick, (d if along == "x" else w) / n - 0.012, 0.0, skip="-y", grain=0).shift_uv(rng.uniform(0, 5), i * 0.3)
        at.add((b if along == "x" else b.rot_y(PI / 2)).move(0 if along == "x" else q, y - thick / 2 + rng.uniform(-0.004, 0.004), q if along == "x" else 0), "wood", tone(rng, color, 0.17))


def open_walls(at, hx, hz, foot, top, rng, glass, door, wainscot, posts, post, free=None):
    """the walls of a house one can enter. glass: {side: windows}, door: (side, x, width, height), free: how much of that width an open door leaves"""
    import home
    side, x, w, high = door
    walls(at, hx, hz, foot, top, rng, wainscot=wainscot, posts=posts, post=post, solid=False,
          **{k: ([("way", x, w, high, None)] if k == side else []) + glass.get(k, []) for k in ("front", "back", "left", "right")})
    home.hollow(at, hx, hz, foot, top, [(side, x, free or w, high)])
    home.way_in(home.sides(at, hx, hz)[side][0], x, w, high, rng, foot, K.timber)


def seen(glass):
    """the same windows for home.lining()"""
    return [(side, "win", *o[1:5]) for side, all_ in glass.items() for o in all_]


def snow_house_a():
    """the long house of the village: its ridge runs along x and is the street of the roofs. A way up over the snow at the back"""
    import clockmoon_homes as homes
    import home
    H = home.Home("snow_house_a", 141)
    m, rng, h = H.m, H.rng, H.h
    hx, hz, F, T = 4.6, 3.1, 0.45, 2.75
    plinth(h, hx, hz, F, rng)
    r = gassho(h, hx, hz, 2.45, 7.7, rng, bare=[(1, -2.3, 3.0, 0.62), (-1, 1.0, 2.0, 0.78)], stairs=(-1, -2.6), hull=False)
    homes.under(h, r, hx, T)
    glass = dict(front=[win(-1.1, 0.72, 1.5, 1.1, 1.1), win(-3.3, 0.72, 1.4, 1.1), win(3.2, 0.72, 1.5, 1.1, 1.0)],
                 back=[win(0.25, 0.85, 1.2, 0.9, 0.8), win(-1.6, 0.95, 0.9, 0.7), win(-3.4, 0.95, 0.9, 0.7)],
                 left=[win(-1.3, 0.75, 1.1, 1.05), win(1.2, 0.75, 1.1, 1.05, 0.8)], right=[win(0.0, 0.75, 1.9, 1.05, 0.9)])
    open_walls(h, hx, hz, F, T, rng, glass, ("front", 0.9, 1.6, 1.95), 0.55, 1.55, 0.17, free=1.15)
    for k in (-1, 1):                          # two sliding screens
        l = H.leaf(h.sub((0.9 - 0.8 * (k < 0), F + 0.03, hz - 0.075 - 0.045 * (k > 0))), "" if k < 0 else "_b", opens=0.0, slide=(k * 0.56, 0, 0))
        home.screen(l, 0.82, 1.9, rng)
    for sg in (-1, 1):
        s = h.sub((sg * hx, 0, 0), sg * PI / 2)
        s.add(isles.gable((-hz, hz), T, lambda x: r.y(x) - 0.62), "wood", dapple(K.board, 0.18, 0.7, 2))
        gable_front(s, hz, T, r.y, rng, 0.9)
        persimmons(s.sub((-1.6, T + 0.55, 0.3)), 0.7, rng)
        persimmons(s.sub((1.75, T + 0.45, 0.3)), 0.6, rng, 5)
    drift(h, hx + 0.1, hz + 0.1, 0.5, 1.3, 3, [(0.9, hz + 0.4, 1.3)])
    # the porch step, and everything by the door
    h.add(box(2.4, 0.2, 0.62, 0.03, grain=0).move(0.9, 0.32, hz + 0.40), "wood", tone(rng, K.grey))
    h.add(box(2.0, 0.24, 0.5, 0.05, grain=0).move(0.9, 0.06, hz + 0.95), "stone", K.stone)
    h.solid((0.9, 0.2, hz + 0.40), (2.4, 0.44, 0.62))
    h.solid((0.9, 0.08, hz + 0.95), (2.0, 0.2, 0.5))
    for i in range(3):
        cloth(h.sub((0, 0, hz + 0.16)), 0.9 + (i - 1) * 0.53, F + 1.93, 0.51, 0.46, K.indigo * 1.1, rng, 0.2)
    h.add(rod((0.05, F + 1.95, hz + 0.16), (1.75, F + 1.95, hz + 0.16), 0.018, 6), "wood", K.bamboo)
    lamp_at(h.sub((2.0, 2.32, hz + 0.32)), 0.16, 0.38, 1.3)
    firewood(h.sub((-4.4, 0.42, hz + 0.02)), 1.5, 0.62, rng)
    h.solid((-3.65, 0.6, hz + 0.24), (1.6, 0.9, 0.46))
    shovel(h.sub((-0.25, 0.1, hz + 0.45)))
    snowshoes(h.sub((2.35, 1.75, hz + 0.05)))
    radishes(h.sub((-1.6, 2.28, hz + 0.42)), 1.9, rng)
    jar(h.sub((2.45, 0.35, hz + 0.35)), 0.2, 0.42)
    stool(h.sub((1.95, 0.42, hz + 0.45)), 0.15, 0.3)
    # the bank of snow behind, up to the treads
    bank(h.sub((-2.6, 0, -r.run - 0.35), PI), 4.4, 2.95, 4.4, 5)
    k = h.sub((-2.6, r.top - 0.1, 0.45))
    k.add(rod((0.35, 0.0, -0.25), (0.30, 1.15, -0.32), 0.02, 6), "wood", K.pale)
    k.add(box(0.36, 0.4, 0.03, 0.01).rot_x(0.05).move(0.29, 1.32, -0.33), "wood", K.grey)
    h.mark("door", (0.9, 0.44, hz + 0.45))
    h.mark("ridge_a", (-r.long + 0.6, r.top + 0.02, 0), PI / 2)
    h.mark("ridge_b", (r.long - 0.6, r.top + 0.02, 0), -PI / 2)
    h.mark("up", (-2.6, 0.05, -r.run - 4.6), PI)
    homes.long_room(H, r, hx, hz, F, T, seen(glass), ("front", "door", 0.9, 0, 1.6, 1.95))
    return H.save((0.025, 1.0), rays=32)


def snow_house_b():
    """turned with its gable to the street, four rows of lit paper one above the other: the picture of the village at night"""
    import clockmoon_homes as homes
    import home
    H = home.Home("snow_house_b", 142)
    m, rng, h = H.m, H.rng, H.h
    hx, hz, F, T = 3.9, 3.35, 0.45, 2.75       # hx along the ridge, which runs from the front to the back
    g = h.sub((0, 0, 0), -PI / 2)              # x of this frame points to the front
    plinth(g, hx, hz, F, rng)
    r = gassho(g, hx, hz, 2.45, 8.5, rng, bare=[(-1, 0.8, 2.6, 0.55)], stairs=(-1, -1.7), ends=1.1, hull=False)
    homes.under(g, r, hx, T)
    glass = dict(right=[win(0.15, 0.7, 1.5, 1.15, 1.2), win(2.1, 0.7, 1.5, 1.15)], left=[win(-1.4, 0.85, 1.2, 0.9, 0.8), win(1.3, 0.85, 1.2, 0.9)],
                 front=[win(-1.5, 0.8, 1.2, 1.0), win(1.5, 0.8, 1.2, 1.0, 0.8)], back=[win(-1.4, 0.8, 1.2, 1.0, 0.8), win(1.5, 0.8, 1.2, 1.0)])
    open_walls(g, hx, hz, F, T, rng, glass, ("right", -1.75, 1.0, 1.95), 0.55, 1.6, 0.17)
    home.planks(H.leaf(h.sub((-2.25, F + 0.03, hx - 0.05)), opens=1.75), 0.99, 1.9, rng, K.board)
    for sg in (-1, 1):
        s = g.sub((sg * hx, 0, 0), sg * PI / 2)
        s.add(isles.gable((-hz, hz), T, lambda x: r.y(x) - 0.62), "wood", dapple(K.board, 0.18, 0.7, 4))
        gable_front(s, hz, T, r.y, rng, 1.0)
    drift(h, hz + 0.1, hx + 0.1, 0.5, 1.3, 8, [(-1.75, hx + 0.4, 1.2)])
    f = h.sub((0, 0, hx))
    # a balcony under the first row, with bedding out to air
    f.add(box(4.6, 0.07, 0.75, 0.01, grain=0).move(0, T - 0.02, 0.42), "wood", tone(rng, K.grey))
    for x in (-2.25, -0.75, 0.75, 2.25):
        f.add(beam([(x, T - 0.65, 0.05), (x, T - 0.25, 0.35), (x, T - 0.05, 0.75)], 0.1, 0.11, (0, 1, 1)), "wood", tone(rng, K.timber))
        f.add(box(0.07, 0.72, 0.07).move(x, T + 0.34, 0.76), "wood", tone(rng, K.timber))
    f.add(box(4.7, 0.07, 0.08, 0.01).move(0, T + 0.7, 0.76), "wood", K.timber)
    f.add(box(4.6, 0.04, 0.04).move(0, T + 0.35, 0.76), "wood", K.timber)
    heap(f, loaf(1.7, 0.16, 0.09, 4).move(-1.3, T + 0.72, 0.76))
    cloth(f, 1.35, T + 0.74, 1.1, 0.75, K.sky, rng, 0.12)
    cloth(f, 1.35, T + 0.75, 1.0, 0.35, K.linen, rng, 0.1)
    f.solid((0, T + 0.02, 0.42), (4.6, 0.1, 0.78))
    f.solid((0, T + 0.4, 0.78), (4.6, 0.72, 0.08))
    f.add(box(1.5, 0.3, 0.55, 0.05, grain=0).move(-1.75, 0.15, 0.42), "stone", K.stone)
    f.solid((-1.75, 0.15, 0.42), (1.5, 0.3, 0.55))
    lamp_at(f.sub((-0.95, 2.45, 0.5)), 0.15, 0.36, 1.3)
    lamp_at(f.sub((-2.55, 2.45, 0.5)), 0.15, 0.36, 0.0)
    barrel(f.sub((3.0, 0.1, 0.55)), 0.29, 0.66)
    heap(f, loaf(0.5, 0.5, 0.2, 3, 14, 2.2).move(3.0, 0.72, 0.55))
    basket(f.sub((2.35, 0.2, 0.6)), 0.23, 0.3, rng, hexcol(0x7C5A48))
    broom(f.sub((-0.95, 0.22, 0.34), PI), 0.15)
    shovel(f.sub((0.95, 0.12, 0.4)))
    s = h.sub((-hz, 0, 0), -PI / 2)
    firewood(s.sub((0.6, 0.42, 0.05)), 2.2, 0.8, rng)
    s.solid((1.7, 0.6, 0.27), (2.2, 1.1, 0.46))
    radishes(s.sub((-1.6, 2.2, 0.45)), 1.6, rng, 8)
    # a sledge for small people
    t = h.sub((2.3, 0.10, hx + 1.55), 0.5)
    for k in (-1, 1):
        t.add(tube(curve([(k * 0.17, 0.02, -0.4), (k * 0.17, 0.02, 0.3), (k * 0.17, 0.09, 0.46), (k * 0.17, 0.20, 0.5)], 4), 0.016, 5), "wood", K.pale)
        for z in (-0.3, 0.2):
            t.add(rod((k * 0.17, 0.02, z), (k * 0.15, 0.18, z), 0.014, 5), "wood", K.pale)
    for i in range(3):
        t.add(box(0.115, 0.025, 0.86, 0.006).move((i - 1) * 0.125, 0.19, -0.02), "wood", tone(rng, K.grey, 0.2))
    bank(h.sub((r.run + 0.35, 0, -1.7), PI / 2), 4.4, 2.95, 4.4, 6)
    h.mark("door", (-1.75, 0.32, hx + 0.45))
    h.mark("ridge_a", (0, r.top + 0.02, r.long - 0.6), PI)
    h.mark("ridge_b", (0, r.top + 0.02, -r.long + 0.6), 0)
    h.mark("up", (r.run + 4.6, 0.05, -1.7), PI / 2)
    homes.shop_room(H, r, hx, hz, F, T, seen(glass), ("right", "door", -1.75, 0, 1.0, 1.95))
    return H.save((0.025, 4.0), rays=32)


def snow_house_c():
    """a small house for one, with a low shed leaning on it: from the ground to the shed, from the shed to the ridge"""
    import clockmoon_homes as homes
    import home
    H = home.Home("snow_house_c", 143)
    m, rng, h = H.m, H.rng, H.h
    hx, hz, F, T = 3.1, 2.6, 0.4, 2.6
    plinth(h, hx, hz, F, rng)
    r = gassho(h, hx, hz, 2.3, 6.7, rng, bare=[(1, 1.3, 2.0, 0.66)], stairs=(1, -2.2), thick=0.46, hull=False)
    homes.under(h, r, hx, T, 0.66)
    glass = dict(front=[win(2.0, 0.75, 1.2, 1.0, 1.0), win(-1.55, 0.75, 1.5, 1.0, 0.9)], back=[win(0.0, 0.85, 1.6, 0.9, 0.9)], right=[win(0.0, 0.75, 1.6, 1.0, 0.8)],
                 left=[win(1.4, 0.8, 0.8, 0.9)])
    open_walls(h, hx, hz, F, T, rng, glass, ("front", 0.55, 0.95, 1.9), 0.5, 1.5, 0.16)
    home.planks(H.leaf(h.sub((0.08, F + 0.03, hz - 0.05)), opens=2.75), 0.94, 1.85, rng, K.board)
    for sg in (-1, 1):
        s = h.sub((sg * hx, 0, 0), sg * PI / 2)
        s.add(isles.gable((-hz, hz), T, lambda x: r.y(x) - 0.58), "wood", dapple(K.board, 0.18, 0.7, 6))
        gable_front(s, hz, T, r.y, rng, 0.8)
    drift(h, hx + 0.1, hz + 0.1, 0.45, 1.2, 11, [(0.55, hz + 0.4, 1.1)])
    # the wood shed: four posts, a flat roof with a cushion of snow one can climb on
    s = h.sub((-hx - 1.35, 0, 0.75))
    for x in (-1.1, 1.0):
        for z in (-1.2, 1.2):
            s.add(tube([(x, -0.6, z), (x + 0.03, 1.0, z), (x, 1.95, z)], 0.075, 7), "wood", tone(rng, K.timber))
    for z in (-1.2, 1.2):
        s.add(rod((-1.35, 1.95, z), (1.25, 2.05, z), 0.07, 7), "wood", tone(rng, K.timber))
    top = s.sub((0, 0, 0))
    boards(top, 2.7, 3.0, 2.12, rng, K.board)
    top.solid((0, 1.98, 0), (2.7, 0.24, 3.0))
    q = loaf(2.8, 3.1, 0.5, 5, 28, 5.0).move(0, 2.10, 0)
    heap(top, q)
    top.solid((0, 2.3, 0), (2.35, 0.52, 2.65))
    icicles(top, (-1.3, 2.04, 1.5), (1.3, 2.04, 1.5), rng, 16, 0.6)
    firewood(s.sub((-1.0, 0.05, -0.95)), 2.0, 1.35, rng, 0.45)
    s.solid((0, 0.75, -0.75), (2.1, 1.5, 0.5))
    crate(s.sub((-0.65, 0.02, 0.35), 0.2), 0.75, 0.5, 0.55, rng=rng)
    crate(s.sub((0.75, 0.02, 1.65), -0.15), 0.8, 0.62, 0.6, rng=rng)
    crate(s.sub((0.80, 0.02, 0.75), 0.1), 0.9, 1.25, 0.7, rng=rng)
    heap(s, loaf(0.8, 0.6, 0.12, 2).move(0.75, 0.63, 1.65))
    chop = s.sub((-0.7, 0, 2.3))
    chop.add(tube([(0, -0.2, 0), (0, 0.42, 0)], [0.24, 0.21], 11), "bark", C.bark)
    chop.add(rod((0.02, 0.52, 0.02), (0.42, 0.86, 0.10), 0.018, 6), "wood", K.pale)
    chop.add(box(0.05, 0.15, 0.13, 0.01).rot_z(-0.8).move(-0.01, 0.47, 0.02), "metal", K.iron, wear=0.5)
    chop.post((0, 0, 0), 0.24, 0.42)
    f = h.sub((0, 0, hz))
    f.add(box(1.5, 0.26, 0.55, 0.05, grain=0).move(0.55, 0.12, 0.42), "stone", K.stone)
    f.solid((0.55, 0.12, 0.42), (1.5, 0.26, 0.55))
    lamp_at(f.sub((1.25, 2.15, 0.42)), 0.14, 0.33, 1.2)
    shovel(f.sub((-0.45, 0.1, 0.4)))
    snowshoes(f.sub((-0.45, 1.6, 0.05)))
    bucket(f.sub((-1.0, 0.24, 0.55)))
    jar(f.sub((2.75, 0.2, 0.5)), 0.22, 0.48)
    radishes(f.sub((-1.75, 2.05, 0.4)), 1.3, rng, 6)
    h.mark("door", (0.55, 0.27, hz + 0.45))
    h.mark("ridge_a", (-r.long + 0.6, r.top + 0.02, 0), PI / 2)
    h.mark("ridge_b", (r.long - 0.6, r.top + 0.02, 0), -PI / 2)
    homes.single_room(H, r, hx, hz, F, T, seen(glass), ("front", "door", 0.55, 0, 0.95, 1.9))
    return H.save((0.025, 7.0), rays=32)


# ---------------------------------------------------------------- the clock-maker


def round_roof(at, r, y0, y1, rng, seed=0, thick=0.45, snow=0.6, reach=0.9, foot=0.35):
    """a steep hat of thatch over a round house: from the tip at y1 down to its edge r at y0"""
    n = 60
    a = np.linspace(0, TAU, n + 1)
    c, s = np.cos(a), np.sin(a)
    v = np.linspace(0, 1, 14)
    prof = lambda v: (foot + (r - foot) * v, y1 - (y1 - y0) * (1.12 * v - 0.12 * v * v))
    def ring(v, off=0.0):
        q, y = prof(v)
        n_ = norm(V(y1 - y0, r - foot))
        q, y = q + n_[0] * off, y + n_[1] * off
        return np.stack([c * q, 0 * a + y, s * q], 1)
    P = np.stack([ring(k) for k in v])
    P *= 1 + (cloud(P.reshape(-1, 3), 1.4, seed).reshape(14, n + 1) * 0.012)[..., None] * [1, 0, 1]
    P[:, -1] = P[:, 0]
    at.add(sheet(P, (0, 1, 0), np.stack([np.repeat(v[:, None] * (y1 - y0) * 1.2, n + 1, 1), np.repeat(a[None] * r, 14, 0)], -1)), "wood", dapple(K.thatch, 0.35, 1.3, seed, K.old_straw))
    out = lambda p: p * [1, 0, 1]
    rows = [P[-1] * [1 - 0.02 * f, 1, 1 - 0.02 * f] - V(0, thick * f, 0) for f in (0, 0.3, 0.32, 0.65, 0.67, 1.0)]
    for i in (0, 2, 4):
        at.add(sheet(np.stack(rows[i:i + 2]), out), "wood", dapple(K.straw * (0.95 if i % 4 else 0.7), 0.25, 0.4, seed))
    at.add(sheet(np.stack([rows[-1], ring(0.72, -0.5)]), (0, -1, 0)), "wood", K.old_straw * 0.7)
    edge = reach + 0.035 * np.sin(a * 3 + seed) + 0.03 * np.sin(a * 7 + seed * 2)
    edge[-1] = edge[0]
    lv = np.array([0.03, 0.14, 0.27, 0.42, 0.58, 0.72, 0.84, 0.94, 1.0])
    Q, N = [], []
    for k in lv:
        q, y = prof(edge * k)
        Q.append(np.stack([c * q, y, s * q], 1))
        N.append(norm(np.stack([c * (y1 - y0), 0 * a + r, s * (y1 - y0)], 1)))
    heap(at, cylinder(foot + snow, 0.1, 24).move(0, prof(0.03)[1] + 0.12, 0))
    heap(at, quilt(np.stack(Q), np.stack(N), snow * np.interp(edge, [0.8, 1], [0.8, 1.1]), None, seed))
    for i in range(22):
        b = rng.uniform(0, TAU)
        e = lambda b: (np.cos(b) * (r - 0.05), y0 - thick * 0.92, np.sin(b) * (r - 0.05))
        icicles(at, e(b), e(b + 0.22), rng, int(rng.integers(2, 6)), rng.uniform(0.25, 0.7))
    solid(at, sheet(np.stack([ring(k, snow * (0.9 if k < 0.95 else 0)) for k in (0.0, 0.5, 0.9, 1.0)])[:, ::5], (0, 1, 0)))
    at.hull([(np.cos(t) * r, y0 - thick, np.sin(t) * r) for t in np.linspace(0, TAU, 13)[:-1]] + [(np.cos(t) * r, y0, np.sin(t) * r) for t in np.linspace(0, TAU, 13)[:-1]] + [(0, y1, 0)])


def hand(length, wide, loop=0.66):
    """a clock hand from behind the middle out to its tip, pointing up; the same as on the moon"""
    c = [(-wide * 0.55, -0.16), (wide * 0.55, -0.16), (wide, length * 0.45), (0.0, length), (-wide, length * 0.45)]
    p = extrude(np.array(c), 0.05, 0.008)
    if loop:
        p.merge(tube([V(np.cos(a) * wide * 1.7, length * loop + np.sin(a) * wide * 1.7, 0.025) for a in np.linspace(0, TAU, 17)[:-1]], wide * 0.42, 5, closed=True))
    return p


def dial(at, r, minutes=715.0, glow=0.16):
    """the ivory face of a clock, looking to +z, with the marks and hands of the moon"""
    f = lambda p: p.rot_x(PI / 2)
    paint = lambda p: K.ivory * (0.93 + 0.1 * cloud(p, 1.6 / r, 4) - 0.14 * (np.hypot(p[:, 0], p[:, 1]) / r) ** 2)[:, None]
    face = f(lathe([(r, 0), (r * 0.6, 0.02), (0.0, 0.03)], 56, 2))
    at.add(face, "paper", paint(face.pos), glow=glow)
    at.add(f(lathe([(r * 0.985, 0.0), (r * 0.985, 0.07), (r * 1.02, 0.11), (r * 1.08, 0.11), (r * 1.12, 0.06), (r * 1.12, -0.12)], 56, 0.4)), "metal", patina(K.brass, 3), wear=0.45)
    for k in range(60):
        a = k * TAU / 60
        turn = lambda p: p.rot_z(-a)
        if k % 5 == 0:
            big = k % 15 == 0
            l, w = (0.17, 0.088) if big else (0.11, 0.048)
            at.add(turn(box(w * r, l * r, 0.02).move(0, (0.775 if big else 0.80) * r, 0.03)), "paint", K.ink, wear=0.3)
        else:
            at.add(turn(box(0.018 * r, 0.03 * r, 0.012).move(0, 0.915 * r, 0.02)), "paint", K.ink, wear=0.3)
    for t, l, w, z in ((minutes / 720, 0.50, 0.072, 0.07), (minutes / 60, 0.78, 0.052, 0.13)):
        at.add(hand(l * r, w * r).rot_z(-t * TAU).move(0, 0, z), "metal", K.ink * 1.4, wear=0.5)
    at.add(f(lathe([(0.055 * r, 0), (0.055 * r, 0.21), (0.03 * r, 0.24), (0, 0.24)], 18, 0.5)), "metal", K.brass, wear=0.3)


def armillary(at, r, tilt=0.41):
    """rings of brass that once followed the moon; the origin is their middle"""
    ring = lambda q, w, t: lathe([(q - t, -w), (q, -w), (q, w), (q - t, w), (q - t, -w)], 40, 0.4)
    paint = patina(K.brass, 9, 0.9, 2.0)
    at.add(ring(r, 0.05, 0.04), "metal", paint, wear=0.5)
    at.add(ring(r * 0.99, 0.045, 0.04).rot_x(PI / 2), "metal", paint, wear=0.5)
    at.add(ring(r * 0.86, 0.09, 0.02).rot_z(tilt), "metal", paint, wear=0.5)
    at.add(ring(r * 0.84, 0.03, 0.03).rot_x(PI / 2).rot_y(1.0).rot_z(tilt), "metal", paint, wear=0.5)
    at.add(rod((0, -r, 0), (0, r, 0), 0.022, 6).rot_z(tilt), "metal", K.iron, wear=0.7)
    at.add(sphere(r * 0.2, 14, 9), "paint", K.ivory, wear=0.3)


def scoop_wheel(at, r, rng, n=18):
    """the wheel that drove the sky: scoops round a double rim, turned by water that has long been ice. Axis z, its origin the axle"""
    for z in (-0.2, 0.2):
        at.add(lathe([(r - 0.09, -0.035), (r, -0.035), (r, 0.035), (r - 0.09, 0.035), (r - 0.09, -0.035)], 44, 0.4).rot_x(PI / 2).move(0, 0, z), "wood", K.board)
        for i in range(9):
            a = i * TAU / 9
            at.add(beam([(0.12, 0, z * 0.6), (r - 0.05, 0, z)], 0.07, 0.07).rot_z(a), "wood", tone(rng, K.timber))
    for i in range(n):
        a = i * TAU / n + 0.1
        f = lambda p: p.move(0, r + 0.02, 0).rot_z(a)
        at.add(f(box(0.30, 0.03, 0.44).move(0, -0.06, 0)), "wood", tone(rng, K.board))
        at.add(f(box(0.03, 0.22, 0.44).rot_z(0.25).move(0.14, 0.04, 0)), "wood", tone(rng, K.board))
        for z in (-0.21, 0.21):
            at.add(f(box(0.26, 0.17, 0.03).move(0, 0.02, z)), "wood", tone(rng, K.grey))
        up = np.cos(a)
        if up > -0.1:
            at.add(f(box(0.24, 0.15, 0.38, 0.02).move(0, 0.03, 0)), "clockmoon_ice", ICE)
            if up > 0.3:
                heap(at, loaf(0.3, 0.42, 0.13, i, 10).move(0, r + 0.12, 0).rot_z(a))
    at.add(lathe([(0, -0.34), (0.13, -0.34), (0.17, -0.28), (0.17, 0.28), (0.13, 0.34), (0, 0.34)], 16, 0.4).rot_x(PI / 2), "metal", patina(K.bronze, 5), wear=0.6)


def moon_rabbit(at):
    """the weather vane: a rabbit in full leap, and an arrow"""
    run = [(-0.62, 0.02), (-0.42, 0.08), (-0.20, -0.02), (0.02, 0.0), (0.22, 0.02), (0.42, -0.10), (0.60, -0.14), (0.62, -0.09), (0.46, 0.0), (0.40, 0.12), (0.56, 0.20), (0.60, 0.28), (0.50, 0.36),
           (0.38, 0.37), (0.22, 0.54), (0.05, 0.62), (0.08, 0.52), (0.24, 0.34), (0.10, 0.30), (-0.12, 0.33), (-0.32, 0.27), (-0.44, 0.20), (-0.52, 0.24), (-0.55, 0.16), (-0.66, 0.10)]
    at.add(extrude(np.array(run) * 1.25, 0.035, 0.008).move(0, 0.12, -0.017), "metal", patina(K.copper * 0.8, 3, 1.0, 3.0), wear=0.9)
    at.add(rod((-0.95, 0, 0), (0.95, 0, 0), 0.018, 5), "metal", K.iron, wear=0.7)
    at.add(extrude([(0.9, -0.1), (1.2, 0), (0.9, 0.1)], 0.02).move(0, 0, -0.01), "metal", K.iron, wear=0.7)
    at.add(extrude([(-1.15, -0.12), (-0.9, 0.0), (-1.15, 0.12)][::1], 0.02).move(0, 0, -0.01), "metal", K.iron, wear=0.7)


def vice(at, rng):
    """the clock-maker's bench, 1.9 m along x, with what lies on it"""
    at.add(box(1.9, 0.08, 0.62, 0.014).move(0, 0.80, 0), "wood", tone(rng, K.grey))
    for x in (-0.82, 0.82):
        for z in (-0.22, 0.22):
            at.add(box(0.10, 0.78, 0.10, 0.013).move(x, 0.39, z), "wood", tone(rng, K.board))
        at.add(box(0.08, 0.08, 0.40).move(x, 0.2, 0), "wood", K.board)
    at.add(box(1.7, 0.05, 0.42).move(0, 0.24, 0), "wood", tone(rng, K.board))
    at.add(box(0.5, 0.13, 0.02).move(-0.5, 0.69, 0.30), "wood", tone(rng, K.grey))
    for i, (x, z, n, mod) in enumerate(((-0.6, 0.02, 18, 0.016), (-0.34, 0.12, 12, 0.016), (-0.42, -0.14, 26, 0.010), (0.12, 0.14, 14, 0.014))):
        cog(at.sub((x, 0.855 + 0.012 * i, z)), n, mod, 0.022, 5, color=[K.brass, K.bronze, K.brass, K.copper][i], seed=i, wear=0.25)
    at.add(box(0.12, 0.10, 0.10, 0.014).move(0.62, 0.89, 0.16), "metal", K.iron, wear=0.6)
    at.add(box(0.14, 0.06, 0.05, 0.013).move(0.62, 0.96, 0.22), "metal", K.iron, wear=0.6)
    at.add(rod((0.62, 0.90, 0.2), (0.62, 0.90, 0.40), 0.014, 6), "metal", K.iron, wear=0.6)
    at.add(rod((0.54, 0.90, 0.38), (0.70, 0.90, 0.38), 0.009, 5), "metal", K.iron, wear=0.6)
    for i in range(4):
        x = 0.24 + 0.07 * i
        at.add(rod((x, 0.85, -0.02), (x + 0.02, 0.85, 0.12), 0.012, 5), "wood", tone(rng, K.pale))
        at.add(rod((x + 0.02, 0.85, 0.12), (x + 0.03, 0.85, 0.20), 0.005, 4), "metal", C.steel, wear=0.3)
    clock = at.sub((-0.05, 0.84, -0.15), 0.15)
    clock.add(box(0.26, 0.34, 0.15, 0.015).move(0, 0.17, 0), "wood", K.timber)
    clock.add(extrude([(-0.16, 0), (0.16, 0), (0, 0.13)], 0.17).move(0, 0.34, -0.085), "wood", K.board)
    small = Model("face")
    dial(At(small), 0.095, 715.0, 0.1)
    for kind, ps in small.bins.items():
        for p, col, aux, _ in ps:
            clock.add(p.scale(1, 1, 0.3).move(0, 0.2, 0.077), kind, col, glow=aux[:, 1], wear=aux[:, 0])
    at.solid((0, 0.42, 0), (1.9, 0.84, 0.62))


def clock_house():
    """Geng's house: a round tower of stone and timber under a hat of thatch, the great dial looking out over his door; the works come out
    through the wall on the left, the workshop with its bench leans on the right. All three can be entered: clockmoon_workshops.py"""
    import clockmoon_workshops as shops
    import home
    H = home.Home("clock_house", 151)
    m, rng, h = H.m, H.rng, H.h
    R0, R1, F, MID, TOP = 3.45, 3.2, 0.4, 3.1, 7.7
    # stone foot, stone storey, timber storey
    m.add(lathe([(R0 + 0.32, -2.0), (R0 + 0.22, F - 0.05), (R0 + 0.05, F)], 40, 0.4), "stone", K.dark_stone, wear=0.6)
    LOFT, THROUGH = 3.64, F + 2.06                 # the floor behind the dial, and how high the way into the workshop is
    shops.stone_ring(h, rng, R0, -0.5, MID + 0.1, [(0, 0.72, F + 2.05), (PI / 2, 0.68, THROUGH)], 0.42, K.stone, 0.08, lambda y: R0 + 0.10 - 0.05 * y)
    m.add(lathe([(R0 - 0.08, MID - 0.1), (R0 + 0.12, MID - 0.02), (R0 + 0.14, MID + 0.14), (R1, MID + 0.16)], 40, 0.3), "wood", K.timber)
    BAY = 0.70                                     # half the opening towards the dial's house, as an angle
    h.add(wrap(panel((-PI * R1, PI * R1), (MID, TOP), [(-BAY * R1, MID + 0.2, BAY * R1, 7.5)], bare=[0]), R1), "plaster", dapple(K.lime, 0.08, 1.3, 2.0))
    m.solid_cylinder((0, -2, 0), R0 + 0.15, F + 2)
    shops.ring_wall(h, 3.08, R0 + 0.1, F, LOFT, [(0, 0.55 / R0, F + 2.03), (PI / 2, 0.61 / 3.08, THROUGH)])
    shops.ring_wall(h, 3.06, R1 + 0.1, LOFT, TOP, [(0, BAY - 0.03, 7.5)])
    for i in range(16):
        a = (i + 0.5) * TAU / 16
        if abs((a + 2 * PI) % TAU - PI) > PI - BAY - 0.05:     # these would stand before the dial
            continue
        h.add(box(0.17, TOP - MID, 0.14, 0.014).move(0, (TOP + MID) / 2, R1 + 0.02).rot_y(a), "wood", tone(rng, K.timber))
    for y, w, open_ in ((5.35, 0.16, BAY), (TOP - 0.1, 0.2, 0)):
        h.add(lathe([(R1, y - w / 2), (R1 + 0.10, y - w / 2), (R1 + 0.10, y + w / 2), (R1, y + w / 2)], 48, 0.3, PI / 2 + open_, PI / 2 + TAU - open_), "wood", K.timber)
    for i in range(16):  # lit lattice in every second field, all round; the front is hidden behind the dial
        a = i * TAU / 16
        if abs(a - PI) > 0.9 and i % 2 == 0 and i:
            for y in (3.95, 5.75):
                window(At(m, (np.sin(a) * (R1 + 0.07), 0, np.cos(a) * (R1 + 0.07)), a), 0, y, 0.82, 1.05, rng, glow=0.4, light=0.8 if y > 5 else 0.0, color=K.timber)
    for a, y in ((PI * 0.5 + 0.7, 1.35), (PI + 0.75, 1.3)):
        window(At(m, (np.sin(a) * (R0 + 0.10), 0, np.cos(a) * (R0 + 0.10)), a), 0, y, 0.8, 0.95, rng, glow=0.4, light=0.7, color=K.timber)
    round_roof(h, 4.35, 7.0, 12.4, rng, 5)
    # the dial's own house: a gabled box that stands out over the door
    D = h.sub((0, 0, 3.55))
    W, B, T = 2.15, 3.55, 7.65
    r = gassho(D.sub((0, 0, 0), -PI / 2), 1.05, W, T - 0.25, T + 2.95, rng, over=0.6, ends=0.75, thick=0.36, snow=0.5, crown=0.24)
    for x in (-1, 1):
        s = D.sub((x * W, 0, 0), x * PI / 2)
        s.add(panel((-1.05, 1.05), (B, T)), "plaster", K.lime)
        window(s.sub((0, 0, 0.03)), 0, B + 1.2, 0.9, 1.9, rng, glow=0.4, light=0.5, color=K.timber)
    f = D.sub((0, 0, 1.05))
    f.add(panel((-W, W), (B, T)), "wood", dapple(K.board, 0.2, 0.8, 3))
    f.add(isles.gable((-W, W), T, lambda x: r.y(x) - 0.45), "wood", dapple(K.board, 0.2, 0.8, 3))
    D.add(box(2 * W + 0.1, 0.12, 2.2, 0.02).move(0, B - 0.06, 0), "wood", K.timber)     # well below the loft: out here the wood is white with snow
    for x in (-W, W):
        f.add(box(0.22, T - B + 0.2, 0.22, 0.02).move(x, (T + B) / 2, 0), "wood", tone(rng, K.timber))
    for y in (B + 0.1, T - 0.02):
        f.add(box(2 * W + 0.5, 0.2, 0.2, 0.02).move(0, y, 0.04), "wood", tone(rng, K.timber))
    for x in (-1.75, 1.75):
        D.add(beam([(x, 1.7, -0.35), (x, 2.6, 0.12), (x, B - 0.1, 0.95)], 0.2, 0.22, (0, 0, 1)), "wood", tone(rng, K.timber))
    dial(f.sub((0, B + 2.05, 0.14)), 1.72)
    f.lamp("lamp", (0, B + 2.0, 1.6), energy=1.3, reach=8.0, color=(1.0, 0.80, 0.52))
    s = f.sub((0, T + 1.0, 0.09))
    for i, (x, y, z, mod) in enumerate(((-0.36, 0.0, 16, 0.055), (0.37, 0.13, 12, 0.055), (0.02, 0.63, 9, 0.055))):
        cog(s.sub((x, y, 0.02 + 0.04 * i)), z, 0.055, 0.07, 5, color=[K.brass, K.bronze, K.copper][i], seed=i, stand=True, turn=i * 0.2)
    D.solid((0, (B + T) / 2, 0.98), (2 * W, T - B, 0.14))
    for x in (-1, 1):
        D.solid((x * (W - 0.08), (B + T) / 2, 0), (0.16, T - B, 2.1))
    # the door under it
    d = h.sub((0, 0, R0 + 0.05))
    for x in (-1, 1):
        d.add(box(0.29, 2.6, 0.72, 0.03).move(x * 0.705, 1.2, -0.23), "stone", K.dark_stone)
        d.add(box(0.07, 2.05, 0.2, 0.012).move(x * 0.575, F + 1.0, 0.02), "wood", tone(rng, K.timber))
    d.add(box(1.7, 2.5 - F - 2.0, 0.72, 0.03).move(0, (2.5 + F + 2.0) / 2, -0.23), "stone", K.dark_stone)
    d.add(box(1.2, 0.07, 0.2, 0.012).move(0, F + 1.985, 0.02), "wood", tone(rng, K.timber))
    d.add(box(1.14, 0.06, 0.74, 0.012, grain=0).move(0, F - 0.005, -0.22), "stone", K.coping * 0.8)
    l = H.leaf(d.sub((0.54, F + 0.03, 0.02)), opens=-1.85)
    home.planks(l, 1.075, 1.91, rng, hexcol(0x3E5A5C), side=-1)
    for z in (0.024, -0.052):                      # a round pane of paper, seen from both sides
        l.add(extrude(arc(0, 0, 0.21, 0, TAU, 16)[:-1], 0.028).move(-0.54, 1.33, z), "paper", K.paper, glow=0.4)
        l.add(tube([V(-0.54 + np.cos(a) * 0.215, 1.33 + np.sin(a) * 0.215, z + 0.014) for a in np.linspace(0, TAU, 19)[:-1]], 0.02, 5, closed=True), "wood", K.timber)
    for i in range(3):
        d.add(box(1.9 + 0.5 * i, 0.16, 0.42, 0.03, grain=0).move(0, F - 0.08 - 0.15 * i, 0.5 + 0.34 * i), "stone", tone(rng, K.coping))
    a = np.arctan2(F, 1.35)
    d.solid((0, F / 2 - 0.1, 0.9), (2.0, 0.2, 1.4), tilt=a)
    d.solid((0, F / 2 - 0.01, 0.15), (1.5, F, 0.5))
    lamp_at(d.sub((1.05, 2.75, 0.85)), 0.17, 0.42, 1.3)
    d.add(rod((1.05, 2.72, 0.2), (1.05, 2.80, 0.9), 0.025, 6), "metal", K.iron, wear=0.7)
    # the chimney, the sphere and the vane
    c = h.sub((-1.9, 0, -1.7))
    c.add(tube([(0, 8.0, 0), (0, 11.3, 0), (0.05, 12.0, 0)], 0.27, 10), "stone", K.stone, wear=0.9)
    c.add(lathe([(0.24, 11.9), (0.36, 11.95), (0.36, 12.1), (0.24, 12.12)], 12).move(0.05, 0, 0), "stone", K.coping)
    heap(c, lathe([(0.37, 12.1), (0.40, 12.2), (0.33, 12.3), (0.24, 12.28), (0.2, 12.1)], 12, 2).move(0.05, 0, 0))
    m.add(lathe([(0.75, 12.05), (0.62, 12.35), (0.3, 12.5), (0.16, 12.9), (0.2, 13.0), (0.09, 13.1), (0, 13.1)], 20, 0.6), "metal", patina(K.copper, 5, 1.0), wear=0.8)
    armillary(h.sub((0, 13.95, 0)), 0.85)
    m.add(rod((0, 14.7, 0), (0, 16.0, 0), 0.028, 6), "metal", K.iron, wear=0.7)
    moon_rabbit(h.sub((0, 15.75, 0), 0.5))
    # the works, on the left: a train of wheels out of the wall, down to the frozen scoop wheel
    g = h.sub((-R0 - 0.05, 0, 0.55), -PI / 2)
    g.add(box(2.2, 2.9, 0.3, 0.02).move(0.0, 3.85, -0.18), "wood", K.dark * 2)
    for x, y, w, hh in ((-1.15, 3.85, 0.2, 3.2), (1.15, 3.85, 0.2, 3.2), (0, 5.4, 2.6, 0.2), (0, 2.3, 2.6, 0.2)):
        g.add(box(w, hh, 0.5, 0.02).move(x, y, 0.0), "wood", tone(rng, K.timber))
    A = Wheel(30, 0.075)
    a1, b1 = V(-0.15, 3.85, 0.18), 0.0
    cog(g.sub(a1), 30, 0.075, 0.16, 6, color=K.brass, seed=2, stand=True)
    e = PI * 0.23
    q = a1 + V(np.cos(e), np.sin(e), 0) * 0.075 * (30 + 14) / 2
    cog(g.sub(q), 14, 0.075, 0.16, 5, color=K.copper, seed=3, stand=True, turn=0.1)
    q2 = a1 + V(np.cos(-1.05), np.sin(-1.05), 0) * 0.075 * (30 + 18) / 2
    cog(g.sub(q2), 18, 0.075, 0.16, 5, color=K.bronze, seed=4, stand=True, turn=0.05)
    for p_ in (a1, q, q2):
        g.add(rod(p_ - V(0, 0, 0.3), p_ + V(0, 0, 0.26), 0.05, 8), "metal", K.iron, wear=0.6)
    for x, y in ((-0.7, 4.95), (0.2, 5.0), (0.85, 5.35)):
        heap(g, loaf(0.5, 0.3, 0.12, int(x * 9) + 9, 10).move(x, y if y < 5.2 else 5.5, 0.1))
    icicles(g, (-1.1, 2.24, 0.2), (1.1, 2.24, 0.2), rng, 14, 0.7)
    s = h.sub((-R0 - 1.15, 1.72, 0.55), -PI / 2)
    scoop_wheel(s, 1.42, rng)
    s.add(rod((0, 0, -1.0), (0, 0, 0.72), 0.075, 9), "metal", K.iron, wear=0.7)
    for z in (0.62,):
        for k in (-1, 1):
            s.add(beam([(k * 0.75, -2.3, z), (0, 0.05, z)], 0.16, 0.16, (0, 0, 1)), "wood", tone(rng, K.timber))
        s.add(box(0.5, 0.22, 0.2, 0.02).move(0, 0.02, z), "wood", K.timber)
    s.add(box(3.4, 0.5, 0.12, 0.02).move(0, -1.62, 0.42), "wood", tone(rng, K.board))
    s.add(box(3.4, 0.5, 0.12, 0.02).move(0, -1.62, -0.42), "wood", tone(rng, K.board))
    s.add(box(3.3, 0.06, 0.78).move(0, -1.50, 0), "clockmoon_ice", ICE)
    s.solid((0, -0.7, 0), (2.3, 2.2, 0.62))
    s.solid((0, -1.7, 0), (3.4, 0.66, 0.96))
    # a trough that brought the water
    s.add(beam([(2.6, 1.75, 0), (0.55, 1.62, 0)], 0.42, 0.06), "wood", tone(rng, K.grey))
    for z in (-0.2, 0.2):
        s.add(beam([(2.6, 1.86, z), (0.55, 1.73, z)], 0.04, 0.22), "wood", tone(rng, K.grey))
    s.add(rod((2.3, -2.3, 0), (2.3, 1.72, 0), 0.07, 7), "wood", tone(rng, K.timber))
    icicles(s, (0.52, 1.62, -0.2), (0.52, 1.62, 0.2), rng, 6, 0.8, 1.4)
    heap(s, loaf(1.6, 0.42, 0.18, 7).rot_z(0.063).move(1.7, 1.78, 0))
    # the workshop on the right
    before = {k: len(v) for k, v in m.bins.items()}
    w = h.sub((R0 + 1.55, 0, 0.1))
    hx, hz = 1.95, 1.95
    plinth(w, hx, hz, F, rng)
    r2 = gassho(w, hx, hz, 2.35, 5.3, rng, over=0.7, ends=0.6, thick=0.4, snow=0.55, bare=[(1, 0.3, 1.7, 0.6)], spill=0.0, hull=False)
    walls(w, hx, hz, F, 2.6, rng, wainscot=0.5, posts=1.3, post=0.15, front=[win(0.35, 0.72, 2.3, 1.15, 1.3)], back=[win(0.3, 0.85, 1.4, 0.9, 0.7)], right=[win(0.0, 0.8, 1.5, 0.95, 0.8)], solid=False)
    home.hollow(w, hx, hz, F, 2.6, [("left", None)])
    home.under_roof(w, hx, r2.y, hz + 0.5, hz + 0.5, 2.6, 0.55)
    s = w.sub((hx, 0, 0), PI / 2)
    s.add(isles.gable((-hz, hz), 2.6, lambda x: r2.y(x) - 0.5), "wood", dapple(K.board, 0.18, 0.7, 6))
    gable_front(s, hz, 2.6, r2.y, rng, 0.7)
    w.sub((-hx, 0, 0), -PI / 2).add(isles.gable((-hz, hz), 2.6, lambda x: r2.y(x) - 0.5), "wood", dapple(K.board, 0.18, 0.7, 6))
    home.trim(m, lambda p: (np.hypot(p[:, 0], p[:, 2]) < R0 - 0.02) & (p[:, 1] > F - 0.05) & (p[:, 1] < MID + 0.1) | (np.hypot(p[:, 0], p[:, 2]) < R1 - 0.02) & (p[:, 1] > MID), before)
    vice(w.sub((0.55, 0.12, hz + 0.80)), rng)
    boards(w.sub((0.35, 0, hz + 0.95)), 3.4, 1.7, 0.12, rng, K.grey)
    w.solid((0.35, 0.0, hz + 0.95), (3.4, 0.24, 1.7))
    stool(w.sub((0.35, 0.12, hz + 1.42)), 0.18, 0.42)
    for x in (-1.25, 1.95):
        w.add(box(0.13, 2.5, 0.13, 0.014).move(x, 1.2, hz + 1.65), "wood", tone(rng, K.timber))
        w.post((x, 0, hz + 1.65), 0.08, 2.3)
        w.add(beam([(x, 2.55, hz + 0.1), (x, 2.42, hz + 1.7)], 0.09, 0.11), "wood", tone(rng, K.timber))
    w.add(box(3.6, 0.13, 0.12, 0.013).move(0.35, 2.36, hz + 1.65), "wood", tone(rng, K.timber))
    lamp_at(w.sub((1.55, 2.3, hz + 1.2)), 0.14, 0.32, 1.1)
    for i, x in enumerate((-0.9, -0.55, -0.2)):   # tools and a cog or two under the eave
        cog(w.sub((x, 2.08 - 0.05 * i, hz + 1.65)), (16, 12, 20)[i], 0.016, 0.02, 4, color=[K.brass, K.copper, K.bronze][i], seed=i, stand=True)
        w.add(rod((x, 2.32, hz + 1.65), (x, 2.2, hz + 1.65), 0.006, 4), "rope", C.cord)
    jar(w.sub((1.7, 0.12, hz + 0.35)), 0.18, 0.4)
    firewood(w.sub((hx + 0.06, 0.35, 0.3), PI / 2), 1.5, 0.7, rng)
    barrel(h.sub((-1.55, 0, R0 + 0.55)), 0.3, 0.7)
    heap(h, loaf(0.55, 0.55, 0.2, 3, 14, 2.2).move(-1.55, 0.74, R0 + 0.55))
    cog(h.sub((-2.35, 0.58, R0 + 0.12), -0.6), 14, 0.075, 0.12, 5, color=K.copper, seed=8, stand=True, turn=0.2)
    shovel(h.sub((1.5, 0.05, R0 + 0.42)))
    h.mark("door", (0, F, R0 + 0.75))
    h.mark("bench", (0.35 + R0 + 1.55, 0.13, 0.1 + hz + 1.42), PI)
    h.mark("clock", (0, B + 2.05, 3.55 + 1.05 + 0.3))
    home.trim(m, lambda p: (abs(p[:, 0]) < 1.95) & (p[:, 2] < -2.6) & (p[:, 2] > -4.42) & (p[:, 1] > LOFT - 0.05) & (p[:, 1] < 7.6), {k: len(v) for k, v in m.bins.items() if k not in ("clockmoon_ice", "clockmoon_snow")})
    shops.clock_room(H, R0 + 0.1, F, LOFT, (1.98, 4.47, 7.52, B + 2.05), (((R0 + 1.55, 0, 0.1), 0.0), hx, hz, 2.6), r2)
    shops.moving_parts()
    return H.save((0.02, 2.0), rays=32)


def clock_terrace():
    """22 by 15 m of old paving before the clock-maker's house, bowed out to the north over the valley. Open to the west and the east.
    A dial is laid in the floor; the hourglass stands on its middle"""
    m, rng, h = build("clock_terrace", 152)
    X, Y = 11.0, 0.16
    at = V(-8.0, 0, -1.0)            # the stand, seen from the front: the hourglass's own place in the land
    front = lambda x: 7.4 + 1.5 * (1 - (x / X) ** 2)
    back = -6.6
    xs = np.linspace(-X, X, 23)
    line = np.array([[x, front(x)] for x in xs])
    edge = [(x, z) for x, z in line] + [(X, back), (-X, back)]
    h.add(extrude([(x, -z) for x, z in edge][::-1], 0.12).rot_x(-PI / 2).move(0, Y - 0.15, 0), "stone", K.dark_stone)
    # paving: courses across, broken joints, a few stones sunk or gone under snow
    z = back
    while z < 8.9:
        d = min(rng.uniform(0.72, 1.0), 9.0 - z)
        x = -X + rng.uniform(0, 0.5)
        while x < X:
            w = rng.uniform(0.8, 1.6)
            x1 = min(x + w, X)
            zz = min(z + d, front((x + x1) / 2) - 0.1)
            far = np.hypot((x + x1) / 2 - at[0], (z + zz) / 2 - at[2]) > 2.75
            if x1 - x > 0.3 and zz - z > 0.25 and far:
                h.add(box(x1 - x - 0.03, 0.12, zz - z - 0.03, skip="-y").shift_uv(rng.uniform(0, 5), rng.uniform(0, 5)).rot_z(rng.uniform(-0.006, 0.006)).move((x + x1) / 2, Y - 0.06 + rng.uniform(-0.012, 0.008), (z + zz) / 2),
                      "stone", tone(rng, K.stone, 0.16))
            x += w
        z += d
    # the dial in the floor
    q = h.sub(at)
    q.add(lathe([(2.85, 0.02), (2.85, Y + 0.012), (2.45, Y + 0.012), (2.45, Y - 0.02)], 48, 0.4), "stone", K.coping, wear=0.7)
    q.add(lathe([(2.45, Y - 0.004), (0, Y - 0.004)], 48), "stone", K.dark_stone * 1.25, wear=0.5)
    for i in range(12):
        l = 0.55 if i % 3 == 0 else 0.34
        q.add(box(0.10 if i % 3 == 0 else 0.06, 0.02, l).move(0, Y + 0.0, 2.2 - l / 2).rot_y(i * TAU / 12), "metal", patina(K.brass, i), wear=0.5)
    for i in range(48):
        q.add(box(0.03, 0.02, 0.12).move(0, Y + 0.012, 2.65).rot_y(i * TAU / 48), "metal", patina(K.bronze, i), wear=0.6)
    q.add(facet(lathe([(0, Y), (0.92, Y), (0.92, Y + 0.10), (0.80, Y + 0.13), (0.76, Y + 0.30), (0.84, Y + 0.34), (0.84, Y + 0.42), (0, Y + 0.43)], 48, 0.4), 8), "stone", K.coping, wear=0.0)
    q.post((0, 0, 0), 0.84, Y + 0.42)
    # the wall below the edge, and a rail of stone posts and heavy timber
    ribs = [(line, True), (np.array([[X, front(X)], [X, 1.6]]), False), (np.array([[-X, 1.6], [-X, front(X)]]), False), (np.array([[X, -2.4], [X, back]]), False),
            (np.array([[X, back], [-X, back]]), False), (np.array([[-X, back], [-X, -2.4]]), False)]
    rim = np.array(edge + edge[:1])
    along = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(rim, axis=0).T))])
    p, col = rubble(rng, along[-1], 2.7, 0.5, K.stone, 0.08)
    dx, dz = np.gradient(rim[:, 0]), np.gradient(rim[:, 1])
    for i in range(len(rim) - 1):  # the rough wall, side by side round the terrace
        a, b = rim[i], rim[i + 1]
        t = norm(b - a)
        o = V(-t[1], t[0]) if V(-t[1], t[0]) @ (a + b) > 0 else V(t[1], -t[0])
        c = p.pos[p.idx].mean(1)[:, 0]
        part = Part(p.pos.copy(), p.nrm.copy(), p.uv.copy(), p.idx[(c >= along[i]) & (c < along[i + 1])])
        if not len(part.idx):
            continue
        used, back_ = np.unique(part.idx, return_inverse=True)
        k = p.pos[used]
        flat = a + t * (k[:, :1] - along[i]) + o * k[:, 2:]
        n = p.nrm[used]
        part = Part(np.stack([flat[:, 0], k[:, 1] - 2.62, flat[:, 1]], 1), np.stack([t[0] * n[:, 0] + o[0] * n[:, 2], n[:, 1], t[1] * n[:, 0] + o[1] * n[:, 2]], 1), p.uv[used], back_.reshape(-1, 3))
        h.add(isles.face_out(part), "stone", col[used])
        mid, l = (a + b) / 2, np.hypot(*(b - a))
        h.add(box(0.34, 0.14, l + 0.03, 0.03).shift_uv(rng.uniform(0, 5), 0).rot_y(np.arctan2(t[0], t[1])).move(mid[0], Y - 0.02, mid[1]), "stone", tone(rng, K.coping, 0.1))
    h.hull([(x, y, zz) for x, zz in edge for y in (-2.6, Y)])
    for pts, bow in ribs:
        l = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(pts, axis=0).T))])
        n = max(1, round(l[-1] / 2.2))
        at_ = lambda s: V(np.interp(s, l, pts[:, 0]), 0, np.interp(s, l, pts[:, 1]))
        posts = [at_(l[-1] * i / n) for i in range(n + 1)]
        for i, o in enumerate(posts):
            h.add(box(0.26, 0.95, 0.26, 0.03).rot_y(rng.uniform(-0.1, 0.1)).at(o + V(0, Y + 0.42, 0)), "stone", tone(rng, K.coping, 0.1))
            heap(h, loaf(0.36, 0.36, rng.uniform(0.14, 0.24), i, 12, 2.6).at(o + V(0, Y + 0.88, 0)))
            if i < n:
                a, b = o, posts[i + 1]
                for y, d in ((0.70, 0.13), (0.34, 0.10)):
                    h.add(beam([a + V(0, Y + y, 0), (a + b) / 2 + V(0, Y + y - 0.02, 0), b + V(0, Y + y, 0)], 0.10, d), "wood", tone(rng, K.timber))
                if rng.uniform() < 0.8:
                    t = norm(b - a)
                    heap(h, loaf(0.17, np.linalg.norm(b - a) * rng.uniform(0.5, 0.85), 0.09, i, 12).rot_y(np.arctan2(t[0], t[2])).at((a + b) / 2 + V(0, Y + 0.75, 0)))
                rail_wall(h, [a + V(0, Y, 0), b + V(0, Y, 0)])
    # snow swept into the corners, a stone seat, and a post to hang a light on
    for x, zz, w, d, hh in ((-9.4, 6.4, 3.0, 2.0, 0.5), (8.9, 6.3, 3.6, 2.4, 0.6), (9.6, -5.4, 2.6, 2.2, 0.55), (0.5, 8.45, 4.0, 0.9, 0.3), (-9.6, -5.6, 2.4, 1.8, 0.45)):
        heap(h, loaf(w, d, hh, int(x + 20), 24, 2.4).move(x, Y - 0.05, zz))
    s = h.sub((3.6, Y, 7.35))
    s.add(box(1.7, 0.12, 0.46, 0.03).move(0, 0.42, 0), "stone", K.coping)
    for x in (-0.6, 0.6):
        s.add(box(0.24, 0.38, 0.36, 0.03).move(x, 0.18, 0), "stone", K.stone)
    heap(s, loaf(0.7, 0.4, 0.13, 6).move(0.45, 0.47, 0))
    s.solid((0, 0.24, 0), (1.7, 0.48, 0.46))
    m.mark("stand", q.point((0, Y + 0.43, 0)), PI)
    h.mark("lamp", (-5.2, Y, 2.6))
    h.mark("seat", (3.3, Y + 0.48, 7.35))
    return m.save(rays=32)


# ---------------------------------------------------------------- the hourglass


# Half of a post of the hourglass, (radius, height) up to its middle: foot, neck, bead, belly. Out in the Sandfall one sees it from inside, 1500 times as large.
POST = [(0, 0.10), (0.045, 0.10), (0.05, 0.13), (0.034, 0.15), (0.03, 0.18), (0.042, 0.21), (0.031, 0.25), (0.031, 0.35), (0.033, 0.388), (0.047, 0.410), (0.047, 0.424), (0.033, 0.446),
        (0.029, 0.465), (0.037, 0.505), (0.049, 0.560), (0.050, 0.595), (0.040, 0.660), (0.030, 0.715), (0.030, 0.738), (0.046, 0.770), (0.052, 0.800), (0.052, 0.850)]


def hourglass():
    """1.7 m: two plates of dark wood bound in brass, four turned posts, two blown bulbs. A desert lies in the lower one"""
    m = Model("hourglass")
    wood, trim = hexcol(0x3E2A20), patina(K.brass * 1.1, 6, 0.35, 5.0)
    plate = [(0, 0), (0.52, 0), (0.56, 0.02), (0.56, 0.05), (0.52, 0.075), (0.50, 0.085), (0.47, 0.115), (0, 0.115)]
    for up in (False, True):
        f = (lambda p: p.rot_x(PI).move(0, 1.70, 0)) if up else (lambda p: p)
        m.add(f(facet(lathe(plate, 48, 0.4), 8, PI / 8)), "wood", wood * 1.2)
        m.add(f(facet(lathe([(0.562, 0.012), (0.574, 0.02), (0.574, 0.05), (0.562, 0.058)], 48, 0.4), 8, PI / 8)), "metal", trim, wear=0.3)
        m.add(f(lathe([(0.41, 0.112), (0.42, 0.135), (0.39, 0.16), (0.355, 0.16), (0.355, 0.112)], 40, 0.5)), "metal", trim, wear=0.3)
        for i in range(8):
            m.add(f(icosphere(1).scale(0.017).move(0.44, 0.116, 0).rot_y(i * TAU / 8 + PI / 8)), "metal", trim, wear=0.25)
        for i in range(4):
            m.add(f(sphere(0.05, 12, 7).scale(1, 0.6, 1).move(0.42, -0.012, 0).rot_y((i + 0.5) * TAU / 4)), "metal", trim, wear=0.4)
    turned = POST + [(r, 1.70 - y) for r, y in POST[::-1][1:]]
    for i in range(4):
        g = lambda p: p.move(0.495, 0, 0).rot_y((i + 0.5) * TAU / 4)
        m.add(g(lathe(turned, 14, 0.7)), "wood", wood)
        for y in (0.79, 0.85, 0.91):
            m.add(g(lathe([(0.050, y - 0.012), (0.058, y - 0.006), (0.058, y + 0.006), (0.050, y + 0.012)], 14, 0.5)), "metal", trim, wear=0.3)
    # the bulbs: one skin, narrow in the middle
    half = [(0.355, 0.125), (0.425, 0.19), (0.463, 0.28), (0.470, 0.37), (0.450, 0.47), (0.395, 0.57), (0.300, 0.66), (0.190, 0.73), (0.095, 0.785), (0.045, 0.822), (0.030, 0.85)]
    prof = curve(half + [(r, 1.70 - y) for r, y in half[::-1][1:]], 3)
    m.add(lathe(prof, 48, 3), "clockmoon_glass", hexcol(0xC9D8D2), wear=0.0)
    m.add(lathe([(0.032, 0.835), (0.042, 0.842), (0.042, 0.858), (0.032, 0.865)], 20, 0.6), "metal", trim, wear=0.3)
    # sand: a bed below for the desert to lie on, the rest of it above, drawn down in the middle
    sand = lambda p: hexcol(0xC9A878) * (0.95 + 0.12 * cloud(p, 9, 2))[:, None]
    inside = lambda y: np.interp(y, prof[:, 1], prof[:, 0]) - 0.008
    low = [(0, 0.128)] + [(inside(y), y) for y in np.linspace(0.13, 0.335, 7)] + [(0.30, 0.337), (0, 0.337)]
    m.add(lathe(low, 40, 0.8), "clockmoon_sand", sand)
    ys = np.linspace(0.875, 1.20, 12)
    high = [(0, 0.874)] + [(inside(y) + 0.002, y) for y in ys] + [(0.36, 1.195), (0.26, 1.150), (0.13, 1.095), (0.04, 1.062), (0, 1.055)]
    m.add(lathe(high, 40, 0.8), "clockmoon_sand", sand)
    m.solid_cylinder((0, 0, 0), 0.55, 1.7)
    m.mark("land", (0, 0.34, 0))
    m.mark("neck", (0, 0.85, 0))
    m.mark("sand", (0, 1.056, 0))
    m.save(rays=48, far=0.6)


# ---------------------------------------------------------------- the bell tower


def great_bell(at, r=0.52, h=1.15):
    """a temple bell of bronze, struck by its own clapper. It hangs from its origin"""
    paint = patina(K.bronze, 8, 0.9, 1.8)
    prof = [(0.86, -1.16), (0.97, -1.16), (1.0, -1.13), (0.97, -1.05), (0.93, -0.98), (0.90, -0.78), (0.905, -0.75), (0.89, -0.72), (0.86, -0.42), (0.865, -0.39), (0.845, -0.36), (0.78, -0.22), (0.60, -0.14), (0.3, -0.12), (0, -0.115)]
    at.add(lathe([(q * r, y * h / 1.04) for q, y in prof], 40, 0.6), "metal", paint, wear=0.55)
    at.add(lathe([(0, -0.18 * h), (0.7 * r, -0.26 * h), (0.8 * r, -0.6 * h), (0.86 * r, -1.115 * h)][::-1], 28, 2).invert(), "metal", K.bronze * 0.4, wear=0.8)
    for k in range(4):
        for i in range(3):
            for j in range(3):
                at.add(icosphere(0).scale(0.026).move((i - 1) * 0.10, (-0.30 - 0.09 * j) * h, r * (0.80 + 0.012 * j)).rot_y((k + 0.5) * TAU / 4), "metal", K.bronze, wear=0.4)
        at.add(box(0.04, 0.80 * h, 0.02).move(0, -0.62 * h, r * 0.895).rot_x(0.0).rot_y(k * TAU / 4), "metal", paint, wear=0.5)
    at.add(tube(curve([(-0.13, -0.12, 0), (-0.13, 0.0, 0), (0, 0.10, 0), (0.13, 0.0, 0), (0.13, -0.12, 0)], 5), 0.04, 7), "metal", paint, wear=0.5)
    at.add(rod((0, -0.18, 0), (0, -1.05 * h, 0), 0.022, 6), "metal", K.iron, wear=0.7)
    at.add(sphere(0.085, 12, 8).move(0, -1.08 * h, 0), "metal", K.iron, wear=0.7)


def bell_tower():
    """four leaning posts, a stair that goes round once, a deck 6.4 m up, a bell under steep thatch. The rope comes down the middle.
    Behind it, its door towards the rope, the hut of whoever has to ring: clockmoon_workshops.py"""
    import home
    H = home.Home("bell_tower", 153)
    m, rng, h = H.m, H.rng, H.h
    DECK, EAVE, L, W = 6.4, 9.0, 1.60, 0.95      # L: middle of the flights from the axis
    post = lambda y: 2.62 - 0.05 * y
    m.add(box(6.0, 0.35 - DEEP, 6.0, 0.05).move(0, (0.35 + DEEP) / 2, 0), "stone", K.dark_stone, wear=0.6)
    for k in range(4):
        s = h.sub((0, 0, 0), k * PI / 2)
        s = s.sub((-3.05, 0, 3.05))
        p, col = rubble(rng, 6.1, 0.6, 0.45, K.stone)
        s.add(p.move(0, -0.28, -0.05), "stone", col)
    boards(h, 5.7, 5.7, 0.38, rng, K.board, "x", 0.45)
    m.solid_box((0, (0.38 + DEEP) / 2, 0), (6.0, 0.38 - DEEP, 6.0))
    steps(h.sub((-L, 0, 3.02)), 1.5, 0.38, 1, rng, 0.42)
    for sx in (-1, 1):
        for sz in (-1, 1):
            line = [V(sx * post(y), y, sz * post(y)) for y in (0.3, 3.4, DECK, EAVE + 0.2)]
            m.add(beam(line, 0.27, 0.27, (sx, 0, sz)), "wood", tone(rng, K.timber))
            m.add(box(0.5, 0.2, 0.5, 0.04).at((sx * post(0), 0.44, sz * post(0))), "stone", K.coping)
            for y0, y1 in ((0.3, 3.4), (3.4, DECK), (DECK, EAVE)):
                c = (post(y0) + post(y1)) / 2
                m.solid_box((sx * c, (y0 + y1) / 2, sz * c), (0.3, y1 - y0, 0.3))
    for k in range(4):
        s = h.sub((0, 0, 0), k * PI / 2)
        for y, d in ((3.35, 0.2), (DECK - 0.28, 0.24), (EAVE + 0.05, 0.24)):
            q = post(y)
            s.add(beam([(-q - 0.3, y, q), (q + 0.3, y, q)], 0.17, d), "wood", tone(rng, K.timber))
            for x in (-q, q):
                s.add(box(0.07, 0.12, 0.42).move(x + 0.18 * np.sign(x), y, q), "wood", K.grey)
        for sg in (-1, 1):
            q0, q1 = post(DECK - 1.3), post(DECK - 0.4)
            s.add(beam([(sg * q0, DECK - 1.35, q0), (sg * (q1 - 0.95), DECK - 0.4, q1)], 0.12, 0.13, (0, 0, 1)), "wood", tone(rng, K.timber))
            q0, q1 = post(EAVE - 1.0), post(EAVE)
            s.add(beam([(sg * q0, EAVE - 0.95, q0), (sg * (q1 - 0.8), EAVE, q1)], 0.12, 0.13, (0, 0, 1)), "wood", tone(rng, K.timber))
    # the stair: four flights with a landing in every corner, turning left as one climbs
    rise = (DECK - 0.38) / 4
    run = 2 * L - W
    corner = [(-L, L), (L, L), (L, -L), (-L, -L), (-L, L)]       # in the frame of the front
    n = 8
    for k in range(4):
        y0 = 0.38 + rise * k
        a, b = V(corner[k][0], y0, corner[k][1]), V(corner[k + 1][0], y0 + rise, corner[k + 1][1])
        d = norm((b - a) * [1, 0, 1])
        side = V(-d[2], 0, d[0])
        if side @ V(a[0] + b[0], 0, a[2] + b[2]) < 0:
            side = -side
        p0, p1 = a + d * W / 2, b - d * W / 2
        yaw = np.arctan2(d[0], d[2])
        for i in range(n):
            q = p0 + (p1 - p0) * (i + 0.5) / n
            y = y0 + rise * (i + 1) / n
            h.add(box(W, 0.055, run / n + 0.05, 0.013).shift_uv(rng.uniform(0, 5), i * 0.3).rot_y(yaw).at((q[0], y - 0.03, q[2])), "wood", tone(rng, K.grey, 0.16))
        for sg in (-1, 1):
            o = side * sg * (W / 2 - 0.02)
            h.add(beam([p0 + o - V(0, 0.18, 0), p1 + o - V(0, 0.12, 0)], 0.07, 0.30), "wood", tone(rng, K.timber))
        quad = [p0 + side * W / 2, p0 - side * W / 2, p1 + side * W / 2, p1 - side * W / 2]
        h.hull([c + V(0, dy, 0) for c in quad for dy in (0.02, -0.18)])
        out = side * (W / 2 - 0.03)
        if k < 3:
            boards(h.sub((b[0], 0, b[2])), W, W, b[1], rng, K.grey, "z" if k % 2 else "x")
            h.solid((b[0], b[1] - 0.09, b[2]), (W, 0.18, W))
            h.add(box(W, 0.14, W).move(b[0], b[1] - 0.14, b[2]), "wood", K.timber)
        # rails on both sides; the outer one goes on round the corner
        for o, c0, c1 in ((-out, p0, p1), (out, p0, p1)):
            e0, e1 = c0 + o, c1 + o
            h.add(beam([e0 + V(0, 0.9, 0), e1 + V(0, 0.9, 0)], 0.055, 0.07), "wood", tone(rng, K.timber))
            for i in range(5):
                q = e0 + (e1 - e0) * i / 4
                h.add(box(0.05, 0.95, 0.05).at(q + V(0, 0.43, 0)), "wood", tone(rng, K.timber))
            rail_wall(h, [e0, e1])
        if k < 3:
            c = b + out + d * (W / 2 - 0.03)
            e = b + out - d * (W / 2)
            nxt = V(corner[k + 2][0], 0, corner[k + 2][1]) - V(b[0], 0, b[2])
            g = b + d * (W / 2 - 0.03) + norm(nxt) * W / 2
            h.add(beam([e + V(0, 0.9, 0), c + V(0, 0.9, 0)], 0.055, 0.07), "wood", tone(rng, K.timber))
            h.add(beam([c + V(0, 0.9, 0), g + V(0, 0.9, 0)], 0.055, 0.07), "wood", tone(rng, K.timber))
            h.add(box(0.06, 0.95, 0.06).at(c + V(0, 0.43, 0)), "wood", tone(rng, K.timber))
            rail_wall(h, [e, c, g])
    # the deck, open where the last flight comes up along the left side, and round the rope in the middle
    D = 2.62
    slot = (-L - W / 2 - 0.03, -L + W / 2 + 0.08, -L - W / 2 + 0.35, L - W / 2)      # x0, x1, z0, z1
    nb = 20
    for i in range(nb):
        x0, x1 = -D + 2 * D * i / nb, -D + 2 * D * (i + 1) / nb - 0.012
        spans = [(-D, slot[2]), (slot[3], D)] if x1 > slot[0] and x0 < slot[1] else [(-D, D)]
        if x1 > -0.26 and x0 < 0.26:
            spans = [(-D, -0.26), (0.26, D)]
        for z0, z1 in spans:
            h.add(box(x1 - x0, 0.06, z1 - z0 + rng.uniform(-0.03, 0.03)).shift_uv(rng.uniform(0, 5), i * 0.3).move((x0 + x1) / 2, DECK - 0.03 + rng.uniform(-0.004, 0.004), (z0 + z1) / 2), "wood", tone(rng, K.grey, 0.16))
    for x0, x1, z0, z1 in ((slot[1], D, -D, D), (-D, slot[1], -D, slot[2]), (-D, slot[1], slot[3], D)):
        h.solid(((x0 + x1) / 2, DECK - 0.1, (z0 + z1) / 2), (x1 - x0, 0.2, z1 - z0))
    for x in (-1.9, -0.45, 0.45, 1.9):
        if x > -1.0:
            h.add(box(0.13, 0.18, 2 * D).move(x, DECK - 0.15, 0), "wood", tone(rng, K.timber))
    fence = [[(-D, D), (D, D)], [(D, D), (D, -D)], [(D, -D), (-D, -D)], [(-D, -D), (-D, D)], [(slot[1] + 0.03, slot[3]), (slot[1] + 0.03, slot[2])], [(slot[1] + 0.03, slot[2]), (-D, slot[2])]]
    for (x0, z0), (x1, z1) in fence:
        a, b = V(x0, DECK, z0) * [0.985, 1, 0.985], V(x1, DECK, z1) * [0.985, 1, 0.985]
        k = max(2, round(np.linalg.norm(b - a) / 0.65))
        for y, d in ((0.88, 0.09), (0.5, 0.05), (0.14, 0.05)):
            h.add(beam([a + V(0, y, 0), b + V(0, y, 0)], 0.06, d), "wood", tone(rng, K.timber))
        for i in range(k + 1):
            h.add(box(0.06, 0.95, 0.06).at(a + (b - a) * i / k + V(0, 0.42, 0)), "wood", tone(rng, K.timber))
        rail_wall(h, [a, b])
    for sx, sz, l in ((0.8, 1, 1.6), (-0.6, -1, 2.0), (1.3, -1, 0.9)):
        heap(h, loaf(l, 0.16, 0.08, int(l * 9), 12).move(sx, DECK + 0.92, sz * D * 0.985))
    heap(h, loaf(1.5, 0.8, 0.25, 4, 16, 2.2).move(1.75, DECK - 0.02, -2.15))
    # roof, bell, rope, light
    r = gassho(h, 2.2, 2.2, EAVE - 0.35, EAVE + 3.6, rng, over=0.85, ends=0.85, thick=0.42, snow=0.6)
    h.add(box(4.6, 0.3, 0.34, 0.03).move(0, EAVE + 0.28, 0), "wood", tone(rng, K.timber))
    for sg in (-1, 1):
        s = h.sub((sg * 2.2, 0, 0), sg * PI / 2)
        s.add(isles.gable((-2.2, 2.2), EAVE + 0.15, lambda x: r.y(x) - 0.5), "wood", dapple(K.board, 0.18, 0.7, 6))
        window(s.sub((0, 0, 0.05)), 0, EAVE + 0.55, 0.8, 0.8, rng, glow=0.4, color=K.timber)
    b = h.sub((0, EAVE + 0.02, 0), 0.4)
    great_bell(b)
    h.add(laid_rope(hang((0, EAVE - 1.2, 0), (0.03, 1.15, 0.0), 0.0, 22), 0.026, 6.5, 7), "rope", C.cord)
    h.add(sphere(0.07, 9, 6).scale(1, 1.5, 1).move(0.03, 1.12, 0), "rope", K.linen)
    for x in (-1.6, 1.6):
        lamp_at(h.sub((x, EAVE - 0.12, 2.15)), 0.17, 0.4, 1.4, 10.0)
    lamp_at(h.sub((0.9, 3.2, 2.3)), 0.15, 0.36, 1.0)
    barrel(h.sub((1.9, 0.38, 1.0)), 0.28, 0.64)
    stool(h.sub((1.2, 0.38, 1.5)))
    broom(h.sub((-2.25, 0.4, -2.2), 0.6), 0.1)
    m.mark("bell", (0, EAVE - 0.6, 0))
    h.mark("rope", (0.03, 0.39, 0.62), PI)
    h.mark("top", (1.0, DECK + 0.01, 1.7))
    h.mark("door", (-L, 0.05, 4.1), PI)
    _ringers_hut(H)
    return H.save((0.015, 3.0), rays=32)


def _ringers_hut(H):
    """its ridge points at the tower, so nobody has to stoop under the eaves"""
    import clockmoon_homes as homes
    import clockmoon_workshops as shops
    import home
    h, rng = H.h, np.random.default_rng(1532)
    where, hx, hz, F, T = ((0, 0, -4.72), -PI / 2), 1.52, 1.95, 0.38, 2.5     # hx: half its depth, hz: half its width
    g = h.sub(*where)
    plinth(g, hx, hz, F, rng)
    r = gassho(g, hx, hz, 2.15, 4.95, rng, over=0.5, ends=0.36, thick=0.4, snow=0.5, crown=0.24, spill=0.0, hull=False)
    homes.under(g, r, hx, T, 0.5)
    glass = dict(right=[win(-1.18, 0.8, 0.7, 0.85)], left=[win(0.0, 1.0, 0.9, 0.75, 0.8)])
    open_walls(g, hx, hz, F, T, rng, glass, ("right", 0.45, 1.0, 1.95), 0.5, 1.4, 0.15)
    home.planks(H.leaf(h.sub((0.45 + 0.47, F + 0.03, where[0][2] + hx - 0.05)), opens=-1.72), 0.94, 1.9, rng, hexcol(0x6B4A3A), side=-1)
    e = g.sub((hx, 0, 0), PI / 2)
    gable_front(e, hz, T, r.y, rng, 0.0)
    gable_front(g.sub((-hx, 0, 0), -PI / 2), hz, T, r.y, rng, 0.0)
    for s in (e, g.sub((-hx, 0, 0), -PI / 2)):
        s.add(isles.gable((-hz, hz), T, lambda x: r.y(x) - 0.36), "wood", dapple(K.board, 0.18, 0.7, 6))
        window(s.sub((0, 0, 0.05)), 0, T + 0.55, 0.6, 0.6, rng, glow=0.4, color=K.timber)
    e.lamp("window", (-0.3, 1.9, 0.6), energy=0.6, reach=4.0)
    h.add(box(1.3, 0.05, 0.4).move(0.45, F - 0.01, where[0][2] + hx + 0.16), "wood", tone(rng, K.grey))
    h.solid((0.45, F - 0.1, where[0][2] + hx + 0.16), (1.4, 0.2, 0.44))
    c = g.sub((-0.65, 0, -1.33))
    c.add(rod((0, r.y(-1.33) - 0.3, 0), (0, r.y(-1.33) + 1.15, 0), 0.085, 9), "metal", K.iron, wear=0.8)
    c.add(lathe([(0.0, 0.14), (0.17, 0.0), (0.18, 0.02), (0, 0.17)], 12).move(0, r.y(-1.33) + 1.22, 0), "metal", K.iron, wear=0.8)
    drift(g, hx + 0.1, hz + 0.1, 0.45, 0.75, 31, [(hx + 0.8, 0.0, 2.1)])
    firewood(g.sub((-0.2, 0.05, hz + 0.12)), 1.3, 0.8, rng, 0.35)
    shops.ringer_room(H, where, r, hx, hz, F, T, seen(glass), ("right", "door", 0.45, 0, 1.0, 1.95))


# ---------------------------------------------------------------- the chimes



def chime():
    """five bars of bronze in a carved frame, 1.6 m tall; the lowest note on the left"""
    m, rng, h = build("chime", 154)
    wood = hexcol(0x43302A)
    h.add(box(1.36, 0.14, 0.42, 0.03).move(0, 0.10, 0), "wood", wood)
    for x in (-0.60, 0.60):
        h.add(box(0.20, 0.14, 0.62, 0.03).move(x, 0.07, 0), "wood", tone(rng, wood))
        h.add(beam([(x, 0.1, 0), (x * 1.02, 0.8, 0), (x, 1.40, 0)], 0.11, 0.12, (0, 0, 1)), "wood", tone(rng, wood))
        for z in (-1, 1):
            h.add(beam([(x, 0.13, z * 0.26), (x, 0.30, z * 0.17), (x, 0.58, z * 0.05)], 0.07, 0.07, (0, 1, 0)), "wood", tone(rng, wood))
        h.add(lathe([(0.075, 0.70), (0.09, 0.72), (0.09, 0.78), (0.075, 0.80)], 10, 0.5).move(x * 1.02, 0, 0), "metal", K.brass, wear=0.4)
    # the beam on top is a cloud that lies down at both ends
    top = [(-0.86, 1.36), (-0.70, 1.33), (-0.45, 1.40), (0, 1.43), (0.45, 1.40), (0.70, 1.33), (0.86, 1.36), (0.92, 1.44), (0.86, 1.51), (0.78, 1.47), (0.66, 1.46), (0.52, 1.52), (0.36, 1.55), (0.18, 1.62), (0, 1.60),
           (-0.18, 1.62), (-0.36, 1.55), (-0.52, 1.52), (-0.66, 1.46), (-0.78, 1.47), (-0.86, 1.51), (-0.92, 1.44)]
    h.add(extrude(curve(top, 2, True), 0.13, 0.02).move(0, 0, -0.065), "wood", wood * 1.15)
    for s in (-1, 1):
        for k in (-1, 1):
            a = np.linspace(0, 2.4 * PI, 20)
            q = 0.075 * (1 - a / a[-1] * 0.75)
            h.add(tube(np.stack([k * (0.27 + q * np.cos(a)), 1.505 + q * np.sin(a), 0 * a + s * 0.068], 1), 0.009, 4), "metal", K.brass, wear=0.4)
    h.add(rod((-0.58, 1.30, 0), (0.58, 1.30, 0), 0.016, 6), "metal", K.iron, wear=0.6)
    for i in range(5):
        x, l = -0.42 + 0.21 * i, 0.98 - 0.13 * i
        paint = patina(K.bronze * 1.3, i, 0.7, 3.0)
        h.add(lathe([(0.032, -l), (0.046, -l), (0.046, -0.03), (0.040, 0.0), (0, 0.0)], 14, 0.5).move(x, 1.22, 0), "metal", paint, wear=0.35)
        for y in (0.08, l - 0.06):
            h.add(lathe([(0.046, -0.014), (0.052, -0.008), (0.052, 0.008), (0.046, 0.014)], 14, 0.5).move(x, 1.22 - y, 0), "metal", K.brass, wear=0.3)
        h.add(tube([(x, 1.21, 0), (x + 0.012, 1.27, 0), (x, 1.31, 0)], 0.007, 4), "rope", C.cord)
    heap(h, loaf(0.62, 0.14, 0.07, 3).move(-0.05, 1.59, 0))
    h.solid((0, 0.8, 0), (1.5, 1.6, 0.4))
    h.mark("strike", (0, 0.9, 0.7), PI)
    m.save(rays=40, far=0.6)


def ice_block(at, w, h, d, seed, cuts=14, stand=True, kind="clockmoon_clear"):
    """a clear block with a skin of flat facets, w by h by d. stand: its foot is flat on y 0"""
    rng = np.random.default_rng(seed)
    pts = []
    for sx in (-1, 1):
        for sy in (0, 1):
            for sz in (-1, 1):
                c = V(sx * w / 2, sy * h, sz * d / 2)
                for k in range(3):
                    q = c.copy()
                    q[k] -= (V(sx * w, (2 * sy - 1) * h, sz * d) * rng.uniform(0.08, 0.26))[k]
                    pts.append(q * [1, 1, 1])
    for _ in range(cuts):
        k = rng.integers(3)
        s = rng.choice([-1, 1])
        q = V(*rng.uniform(-0.36, 0.36, 3))
        q[k] = s * rng.uniform(0.50, 0.545)
        if k == 1 and s < 0 and stand:
            continue
        pts.append((q + V(0, 0.5, 0)) * [w, h, d])
    p = hull_of(np.array(pts))
    at.add(p, kind, lambda q: blend(np.tile(ICE_DEEP, (len(q), 1)), ICE, ease(0.1, 1.0, q[:, 1] / h)))
    return np.array(pts)


def chime_ice():
    """the ice round a chime: the same origin, a little larger on every side"""
    m, rng, h = build("chime_ice", 155)
    pts = ice_block(h, 2.05, 1.86, 0.92, 7)
    for i in range(6):   # broken plates standing round its foot
        x, z = (-1.15, 1.12, -0.6, 0.55, -1.0, 0.95)[i], (0.1, -0.15, 0.52, 0.56, -0.45, 0.42)[i]
        s = h.sub((x, -0.06, z), rng.uniform(0, 3))
        q = Model("chip")
        ice_block(At(q), 0.34, 0.42 + 0.16 * (i % 3), 0.22, i + 20, 5)
        for ps in q.bins.values():
            for p, col, *_ in ps:
                s.add(p.rot_z(rng.uniform(-0.3, 0.3)), "clockmoon_clear", col)
    heap(h, loaf(1.75, 0.72, 0.20, 5, 20, 3.0).move(0.05, 1.84, 0))
    heap(h, loaf(3.0, 1.9, 0.16, 6, 24, 2.4).move(0, -0.06, 0))
    h.hull(pts)
    m.save(rays=40, far=0.8)


def letter_ice():
    """a letter that fell into the lake and stayed: 0.5 m of clear ice"""
    m, rng, h = build("letter_ice", 156)
    s = h.sub((0, 0.30, 0), 0.0)
    f = lambda p: p.rot_x(-0.35).rot_z(0.16)
    s.add(f(box(0.36, 0.24, 0.018, 0.0)), "paper", hexcol(0xE6DCC2))
    for sg in (-1, 1):
        s.add(f(extrude([(-0.175, 0.115), (0.0, -0.02), (0.175, 0.115)], 0.004).move(0, 0, 0.010 if sg > 0 else -0.014)), "paper", hexcol(0xD6CAAC))
    s.add(f(cylinder(0.028, 0.012, 14).rot_x(PI / 2).move(0, 0.0, 0.014)), "paint", K.indigo * 1.3, wear=0.2)
    s.add(f(box(0.07, 0.05, 0.004).move(0.12, 0.075, -0.012)), "paint", K.verdigris, wear=0.4)
    for i in range(3):
        s.add(f(box(0.15 - 0.03 * i, 0.007, 0.003).move(-0.05, -0.02 - 0.035 * i, -0.011)), "paint", K.ink, wear=0.4)
    pts = ice_block(h, 0.62, 0.58, 0.40, 12, 10)
    heap(h, loaf(0.52, 0.32, 0.08, 5, 16).move(0.0, 0.57, 0))
    heap(h, loaf(1.0, 0.8, 0.10, 6, 18, 2.4).move(0, -0.04, 0))
    h.hull(pts)
    m.save(rays=40, far=0.4)


# ---------------------------------------------------------------- the top of the works


def works_top():
    """the platform above the gears: a floor of iron and boards, 7 by 6 m, with the great lever that lets the works go"""
    m, rng, h = build("works_top", 157)
    X, Z, Y = 3.5, 3.0, 0.75
    plinth(h, X - 0.25, Z - 0.25, Y - 0.12, rng, K.stone, size=0.42)
    boards(h, 2 * X, 2 * Z, Y, rng, K.grey, "x", 0.42)
    h.solid((0, (Y + DEEP) / 2, 0), (2 * X, Y - DEEP, 2 * Z))
    for z in (-Z, Z):
        h.add(box(2 * X + 0.12, 0.26, 0.12, 0.02).move(0, Y - 0.12, z), "metal", patina(K.iron * 1.3, 2, 0.4, 1.2, hexcol(0x7A5A44)), wear=0.7)
    for x in (-X, X):
        h.add(box(0.12, 0.26, 2 * Z, 0.02).move(x, Y - 0.12, 0), "metal", patina(K.iron * 1.3, 2, 0.4, 1.2, hexcol(0x7A5A44)), wear=0.7)
    for i in range(10):
        for z in (-Z, Z):
            h.add(icosphere(0).scale(0.045).move(-X + 0.35 + i * 0.7, Y - 0.12, z + 0.07 * np.sign(z)), "metal", K.brass, wear=0.4)
    steps(h.sub((0, 0, Z + 0.06)), 2.0, Y, 3, rng, 0.34)
    # a round plate for the beacon, let into the floor
    c = h.sub((-0.9, Y, -0.3))
    c.add(lathe([(1.32, 0), (1.32, 0.03), (1.22, 0.045), (0, 0.045)], 40, 0.4), "metal", patina(K.bronze, 5, 0.9), wear=0.6)
    for i in range(12):
        c.add(box(0.05, 0.02, 0.22 if i % 3 else 0.34).move(0, 0.05, 1.0).rot_y(i * TAU / 12), "metal", K.brass, wear=0.3)
    # the works' own case at the back: two wheels between iron plates, standing up to 3 m
    b = h.sub((2.0, Y, -1.75))
    iron = patina(K.iron * 1.25, 7, 0.45, 1.5, hexcol(0x7A5A44))
    for z in (-0.42, 0.42):
        for x in (-1.05, 1.05):
            b.add(beam([(x, 0, z), (x * 0.92, 2.2, z)], 0.15, 0.15, (0, 0, 1)), "metal", iron, wear=0.7)
        b.add(beam(np.array(arc(0, 2.15, 0.97, 0, PI, 12)) @ np.array([[1, 0, 0], [0, 1, 0]]) + V(0, 0, z), 0.13, 0.15, (0, 0, 1)), "metal", iron, wear=0.7)
        b.add(box(2.1, 0.14, 0.12, 0.02).move(0, 1.0, z), "metal", iron, wear=0.7)
        b.add(sphere(0.12, 12, 8).move(0, 3.2, z), "metal", patina(K.brass, 3), wear=0.4)
    big, low = V(0, 2.02, 0), 0.10
    cog(b.sub(big), 18, low, 0.26, 5, color=K.brass, seed=4, stand=True)
    q = big + V(np.cos(-2.0), np.sin(-2.0), 0) * low * (18 + 11) / 2
    cog(b.sub(q), 11, low, 0.26, 4, color=K.copper, seed=5, stand=True, turn=0.12)
    for p in (big, q):
        b.add(rod(p - V(0, 0, 0.55), p + V(0, 0, 0.55), 0.07, 9), "metal", iron, wear=0.6)
    heap(b, loaf(1.2, 0.75, 0.16, 4, 14).move(0, 3.14, 0))
    b.solid((0, 1.6, 0), (2.2, 3.2, 1.0))
    # the lever, in its quadrant
    l = h.sub((2.0, Y, 0.35))
    l.add(box(0.75, 0.16, 1.1, 0.03).move(0, 0.08, 0), "metal", iron, wear=0.7)
    for x in (-0.17, 0.17):
        l.add(lathe([(0.34, -0.03), (0.42, -0.03), (0.42, 0.03), (0.34, 0.03), (0.34, -0.03)], 28, 0.4, 0, PI).rot_x(-PI / 2).rot_y(PI / 2).move(x, 0.14, 0), "metal", patina(K.brass, 6), wear=0.5)
    s = lambda p: p.rot_x(-0.42).move(0, 0.16, 0)
    l.add(s(tube([(0, 0, 0), (0, 0.8, 0), (0, 1.35, 0)], [0.05, 0.04, 0.034], 9)), "metal", iron, wear=0.4)
    l.add(s(lathe([(0, 1.22), (0.045, 1.22), (0.055, 1.30), (0.048, 1.50), (0.03, 1.55), (0, 1.56)], 12, 0.8)), "wood", hexcol(0x8A5A3A))
    l.add(s(rod((0.04, 0.55, 0), (0.04, 1.2, 0.05), 0.010, 5)), "metal", K.brass, wear=0.3)
    l.add(rod((-0.26, 0.17, 0), (0.26, 0.17, 0), 0.06, 10), "metal", K.brass, wear=0.4)
    l.solid((0, 0.5, 0), (0.6, 1.0, 0.8))
    # rail on the three sides away from the steps, open next to the lever: from there one leaps out over the valley
    for (x0, z0), (x1, z1) in (((-X, Z), (-1.2, Z)), ((1.2, Z), (X, Z)), ((X, -1.15), (X, -Z)), ((X, -Z), (-X, -Z)), ((-X, -Z), (-X, Z))):
        a, e = V(x0, Y, z0), V(x1, Y, z1)
        k = max(1, round(np.linalg.norm(e - a) / 1.15))
        for i in range(k + 1):
            q = a + (e - a) * i / k
            h.add(cylinder(0.045, 0.9, 8).at(q), "metal", iron, wear=0.7)
            h.add(sphere(0.07, 9, 6).at(q + V(0, 0.92, 0)), "metal", patina(K.brass, i), wear=0.4)
        for y in (0.45, 0.82):
            h.add(rod(a + V(0, y, 0), e + V(0, y, 0), 0.024, 6), "metal", iron, wear=0.6)
        rail_wall(h, [a, e])
    heap(h, loaf(1.6, 1.2, 0.35, 3, 18, 2.4).move(-2.6, Y - 0.03, -2.3))
    heap(h, loaf(1.2, 0.8, 0.22, 5, 16, 2.4).move(2.8, Y - 0.03, 2.5))
    q = h.sub((-2.95, 0, Z - 0.1))
    q.add(tube([(0, Y, 0), (0, Y + 2.2, 0), (0.08, Y + 2.5, 0), (0.42, Y + 2.62, 0)], 0.045, 7), "metal", iron, wear=0.6)
    lamp_at(q.sub((0.42, Y + 2.6, 0)), 0.17, 0.4, 1.3)
    h.mark("beacon", (-0.9, Y + 0.045, -0.3))
    h.mark("lever", (2.0, Y + 0.01, 1.25), PI)
    m.save(rays=32)


# ---------------------------------------------------------------- things of the village


def sledge():
    """Aqiao's: 2.5 m long, faces -z, with the letters behind the seat and a rail to hold on to"""
    m, rng, h = build("sledge", 158)
    for k in (-1, 1):
        x = k * 0.34
        run = curve([(x, 0.035, -1.15), (x, 0.03, -0.3), (x, 0.03, 0.65), (x, 0.09, 1.0), (x * 0.96, 0.30, 1.25), (x * 0.85, 0.52, 1.28), (x * 0.75, 0.58, 1.12)], 5)
        h.add(beam(run, 0.05, 0.06, (0, 1, 0.001)), "wood", tone(rng, K.pale))
        h.add(beam(run[:18] - V(0, 0.035, 0), 0.055, 0.012), "metal", K.iron, wear=0.4)
        for z in (-0.95, -0.35, 0.25, 0.75):
            h.add(beam([(x, 0.05, z), (x * 0.92, 0.33, z)], 0.045, 0.05, (0, 0, 1)), "wood", tone(rng, K.grey))
            h.add(lash((x * 0.95, 0.27, z), (0, 1, 0), 0.036, 3, 0.008, 8), "rope", C.cord)
        h.add(beam([(x * 0.92, 0.35, -1.1), (x * 0.92, 0.36, 0.2), (x * 0.92, 0.40, 0.95), (x * 0.8, 0.55, 1.2)], 0.05, 0.06), "wood", tone(rng, K.pale))
        # the back rail bends up from the bed
        h.add(tube(curve([(x * 0.92, 0.42, 0.35), (x * 0.96, 0.62, -0.1), (x, 0.92, -0.85), (x * 0.9, 1.02, -1.05)], 5), 0.022, 6), "wood", tone(rng, K.pale))
        for z, y in ((-0.7, 0.86), (-0.35, 0.72), (0.0, 0.58)):
            h.add(rod((x * 0.92, 0.36, z), (x * 0.98, y, z), 0.014, 5), "wood", K.grey)
    h.add(rod((-0.33, 1.02, -1.05), (0.33, 1.02, -1.05), 0.026, 7), "wood", tone(rng, K.pale))
    h.add(rod((-0.27, 0.57, 1.15), (0.27, 0.57, 1.15), 0.024, 7), "wood", tone(rng, K.pale))
    for i in range(6):
        x = (i - 2.5) * 0.105
        h.add(box(0.095, 0.028, 1.75).shift_uv(i * 0.7, i * 0.3).move(x, 0.385, -0.15), "wood", tone(rng, K.grey, 0.16))
    # a seat of folded blankets, a mail bag, two parcels, a lantern on the bow
    blanket = lambda y, c, w: h.add(box(w, 0.075, 0.46, 0.034, seg=2).move(0, y, 0.36), "cloth", c)
    blanket(0.435, K.indigo, 0.60)
    blanket(0.50, K.linen, 0.56)
    sack_ = lathe([(0, 0), (0.22, 0.01), (0.29, 0.10), (0.29, 0.28), (0.22, 0.46), (0.10, 0.55), (0.085, 0.58), (0.14, 0.66), (0, 0.64)], 18, 1.2)
    sack_.bend(lambda p: p + V(0.02, 0, 0) * np.sin(p[:, 1:2] * 9) + p * [0.06, 0, 0.06] * np.sin(np.arctan2(p[:, 2:], p[:, :1]) * 5))
    h.add(sack_.scale(1.0, 1, 0.8).rot_x(0.10).move(0.02, 0.40, -0.34), "cloth", hexcol(0x8A7A5E))
    h.add(lash((0.02, 0.97, -0.28), (0, 1, 0.1), 0.095, 2, 0.012, 12), "rope", C.cord)
    for i, (x, y, z, a) in enumerate(((0.0, 1.03, -0.30, 0.2), (0.08, 1.02, -0.26, -0.5), (-0.07, 1.01, -0.24, 0.9))):
        h.add(box(0.14, 0.10, 0.006).rot_z(a).rot_x(-0.2).move(x, y, z), "paper", hexcol(0xE6DCC2))
    h.add(box(0.34, 0.24, 0.3, 0.02).rot_y(0.2).move(-0.10, 0.52, -0.84), "paper", hexcol(0xA98F68))
    h.add(box(0.26, 0.16, 0.22, 0.02).rot_y(-0.3).move(-0.05, 0.72, -0.84), "paper", hexcol(0x8496A8) * 0.8)
    for a in (0.2, 0.2 + PI / 2):
        h.add(box(0.012, 0.25, 0.33).rot_y(a).move(-0.10, 0.52, -0.84), "rope", C.cord)
    lamp_at(h.sub((0, 0.90, 1.22)), 0.11, 0.24, 1.1, hook=0.05)
    h.add(tube(curve([(0, 0.57, 1.15), (0.0, 0.78, 1.16), (0, 0.93, 1.12), (0, 0.93, 1.22), (0, 0.90, 1.22)], 4), 0.014, 5), "metal", K.iron, wear=0.6)
    for k in (-1, 1):
        h.add(tube(hang((k * 0.27, 0.57, 1.17), (0, 0.30, 2.0), 0.10, 8), 0.012, 5), "rope", C.cord)
    h.add(tube([V(np.cos(a) * 0.05, 0.30, 2.04 + np.sin(a) * 0.05) for a in np.linspace(0, TAU, 10)[:-1]], 0.012, 5, closed=True), "metal", K.brass, wear=0.4)
    h.solid((0, 0.25, 0.0), (0.72, 0.5, 2.3))
    h.solid((0, 0.7, -0.5), (0.66, 0.6, 0.7))
    h.mark("seat", (0, 0.54, 0.36))
    h.mark("trace", (0, 0.30, 2.04))
    m.save(rays=40, far=0.7)


def rabbit_lantern():
    """a festival toy: a paper rabbit on four wheels with a candle inside, pulled by a string; 0.75 m long, faces -z"""
    m, rng, h = build("rabbit_lantern", 159)
    paper = hexcol(0xF3E6CC)
    def skin(line, w, hh, seg=14, **k):
        """oiled paper over hoops along a line; w and hh are half sizes at every point"""
        P = np.asarray(line, float)
        t = norm(np.gradient(P, axis=0))
        a = np.linspace(0, TAU, seg + 1)
        up = norm(V(0, 1, 0) - t * t[:, 1:2])
        side = np.cross(t, up)
        rows = P[:, None] + side[:, None] * (np.cos(a)[None] * np.asarray(w)[:, None])[..., None] + up[:, None] * (np.sin(a)[None] * np.asarray(hh)[:, None])[..., None]
        p = smooth_normals(sheet(rows, lambda q: q - P[len(P) // 2]))
        h.add(p, "paper", paper, glow=k.get("glow", 0.95), phase=0.2)
        for i in range(1, len(P) - 1):
            if i % 2 == 0:
                h.add(tube(rows[i][:-1], 0.0045, 4, closed=True), "wood", K.bamboo * 0.7)
        return rows
    body = curve([(0, 0.33, -0.36), (0, 0.35, -0.33), (0, 0.38, -0.20), (0, 0.40, 0.0), (0, 0.38, 0.16), (0, 0.40, 0.25)], 3)
    t = np.linspace(0, 1, len(body))
    skin(body, 0.205 * np.sin(np.clip(t * 0.86 + 0.02, 0, 1) * PI) ** 0.55, 0.20 * np.sin(np.clip(t * 0.86 + 0.02, 0, 1) * PI) ** 0.55, 16)
    head = curve([(0, 0.50, 0.12), (0, 0.52, 0.16), (0, 0.53, 0.28), (0, 0.50, 0.40), (0, 0.48, 0.455)], 3)
    t = np.linspace(0, 1, len(head))
    skin(head, 0.145 * np.sin(np.clip(t * 0.93 + 0.05, 0, 1) * PI) ** 0.6, 0.140 * np.sin(np.clip(t * 0.93 + 0.05, 0, 1) * PI) ** 0.6, 14)
    for k in (-1, 1):
        ear = curve([(k * 0.05, 0.63, 0.20), (k * 0.07, 0.76, 0.14), (k * 0.09, 0.90, 0.04), (k * 0.10, 0.99, -0.07)], 3)
        t = np.linspace(0, 1, len(ear))
        skin(ear, 0.052 * np.sin(np.clip(t * 0.9 + 0.07, 0, 1) * PI) ** 0.6, 0.026 * np.sin(np.clip(t * 0.9 + 0.07, 0, 1) * PI) ** 0.6, 9, glow=0.75)
        h.add(sphere(0.021, 10, 7).move(k * 0.115, 0.555, 0.335), "paint", K.ink * 0.5, wear=0.0)
        h.add(tube([(k * 0.10, 0.592, 0.34), (k * 0.125, 0.585, 0.30)], 0.006, 4), "paint", K.ink, wear=0.2)
        h.add(sphere(0.03, 9, 6).scale(0.4, 0.7, 1).move(k * 0.115, 0.485, 0.35), "paint", hexcol(0xD8A79A), wear=0.6)
        for i in range(3):
            h.add(rod((k * 0.05, 0.49 - 0.008 * i, 0.43), (k * 0.17, 0.50 - 0.022 * i, 0.44), 0.0028, 3), "wood", K.ink)
    h.add(sphere(0.02, 9, 6).scale(1.2, 0.8, 0.8).move(0, 0.505, 0.455), "paint", hexcol(0xB98078), wear=0.4)
    h.add(sphere(0.07, 12, 8).move(0, 0.45, -0.385), "paper", paper, glow=0.8)
    # patterns in blue brushed on its sides
    for k in (-1, 1):
        for a0 in np.linspace(0, TAU, 6)[:-1]:
            c = V(k * 0.198, 0.40 + 0.055 * np.cos(a0), -0.05 + 0.055 * np.sin(a0))
            h.add(sphere(0.026, 8, 5).scale(0.25, 1, 1).at(c), "paint", K.indigo * 1.6, wear=0.7)
    h.add(box(0.30, 0.03, 0.62, 0.01).move(0, 0.175, 0.0), "wood", tone(rng, K.grey))
    for z in (-0.22, 0.22):
        h.add(rod((-0.23, 0.10, z), (0.23, 0.10, z), 0.012, 6), "wood", K.timber)
        h.add(box(0.05, 0.09, 0.05).move(0, 0.13, z), "wood", K.timber)
        for x in (-0.21, 0.21):
            h.add(lathe([(0, -0.016), (0.09, -0.016), (0.10, -0.008), (0.10, 0.008), (0.09, 0.016), (0, 0.016)], 18, 0.5).rot_z(PI / 2).move(x, 0.10, z), "wood", hexcol(0x8C6A48))
            h.add(sphere(0.02, 8, 5).move(x * 1.08, 0.10, z), "metal", K.brass, wear=0.3)
    h.add(tube(curve([(0, 0.185, 0.31), (0.02, 0.10, 0.44), (0.06, 0.02, 0.58), (0.16, 0.015, 0.70), (0.10, 0.02, 0.82)], 5), 0.006, 5), "rope", C.cord)
    h.add(rod((0.02, 0.02, 0.82), (0.17, 0.025, 0.83), 0.011, 6), "wood", K.pale)
    h.lamp("always", (0, 0.42, 0.0), energy=1.2, reach=6.0)
    m.save(rays=40, far=0.35)


def persimmon():
    """one ripe fruit; its stem is the origin, so that it can hang"""
    m = Model("persimmon")
    p = sphere(0.075, 22, 13)
    p.bend(lambda q: q * (1 + 0.035 * np.cos(4 * np.arctan2(q[:, 2:], q[:, :1])) * (1 - (q[:, 1:2] / 0.075) ** 2)) * [1, 0.82, 1] - V(0, 0.014, 0) * np.exp(-(np.hypot(q[:, :1], q[:, 2:]) / 0.022) ** 2) * np.sign(q[:, 1:2]))
    m.add(p.move(0, -0.085, 0), "paint", lambda q: blend(np.tile(K.persimmon, (len(q), 1)), hexcol(0xC46A2C), ease(-0.06, -0.14, q[:, 1])), wear=0.15)
    for i in range(4):
        a = i * TAU / 4 + 0.4
        s = patch(4, 3, lambda u, v: ((u - 0.5) * 0.05 * np.sin(v * 2.6 + 0.35), -0.030 + 0.010 * np.sin(v * PI) + 0.008 * (u - 0.5) ** 2 * 4 - 0.006 * v, 0.008 + v * 0.045), thick=0.002)
        m.add(s.rot_y(a), "leaf", K.leaf_dry, glow=0.2)
    m.add(tube(curve([(0, -0.03, 0), (0.002, -0.015, 0.002), (0, 0, 0)], 4), [0.006] * 8 + [0.0045], 6), "wood", K.board)
    m.save(rays=48, far=0.12, floor=None)


def snowman():
    """as tall as a traveller: a bucket for a hat, a cog for a button, and arms that say five to twelve"""
    m, rng, h = build("snowman", 160)
    ball = lambda r, y, s: heap(h, worn(sphere(r, 26, 17).scale(1.04, 0.93, 1.0), 0.03, 2.2, s).move(0, y, 0))
    ball(0.52, 0.42, 1)
    ball(0.36, 1.05, 2)
    heap(h, loaf(1.7, 1.6, 0.18, 4, 24, 2.3).move(0, -0.06, 0))
    b = h.sub((0.03, 1.32, -0.02))
    f = lambda p: p.rot_z(-0.16)
    b.add(f(lathe([(0.235, -0.02), (0.245, 0.0), (0.18, 0.30), (0, 0.30)], 18, 0.5)), "wood", K.grey)
    for y in (0.05, 0.23):
        q = 0.245 - 0.065 * y / 0.30
        b.add(f(lathe([(q, y - 0.014), (q + 0.01, y), (q, y + 0.014)], 18)), "rope", C.cord)
    heap(b, f(loaf(0.36, 0.36, 0.13, 7, 14, 2.2).move(0, 0.29, 0)))
    for k in (-1, 1):
        h.add(sphere(0.034, 10, 7).move(k * 0.125, 1.13, 0.322), "paint", K.dark * 1.5, wear=0.2)
    h.add(tube(curve([(-0.10, 0.955, 0.345), (-0.04, 0.925, 0.355), (0.04, 0.928, 0.355), (0.11, 0.965, 0.34)], 4), 0.010, 5), "wood", K.timber)
    h.add(tube([(0, 1.05, 0.33), (0.01, 1.045, 0.45), (0.015, 1.03, 0.56)], [0.036, 0.024, 0.004], 9), "paint", hexcol(0xD0843C), wear=0.6)
    # arms: the short one nearly up, the long one a little before it
    for t, l in ((715 / 720, 0.62), (55 / 60, 0.86)):
        a = t * TAU
        o = V(np.sin(a), np.cos(a), 0)
        q = V(-0.33 if t < 0.95 else 0.31, 0.78, 0.10)
        tip = q + o * l + V(-0.12 if t < 0.95 else 0.05, 0, 0.02)
        h.add(tube(curve([q - V(np.sign(q[0]) * 0.12, 0.05, 0), q + V(np.sign(q[0]) * 0.10, 0.10, 0), tip], 5), lambda u: 0.022 - 0.012 * u, 6), "bark", C.bark)
        for d in (0.4, -0.5):
            h.add(rod(tip - o * 0.16, tip - o * 0.02 + V(d * 0.17, 0.03, 0.02), 0.009, 5, 0.004), "bark", C.bark)
    cog(h.sub((0, 0.66, 0.505)).sub((0, 0, 0)), 11, 0.013, 0.02, 4, color=K.brass, stand=True)
    for y in (0.48, 0.30):
        h.add(sphere(0.03, 9, 6).scale(1, 1, 0.6).move(0, y, 0.515 if y > 0.4 else 0.505), "paint", K.dark * 1.5, wear=0.3)
    # a striped scarf
    ring = [V(np.cos(a) * 0.30, 0.80 + 0.02 * np.sin(a * 2), np.sin(a) * 0.29) for a in np.linspace(0, TAU, 25)[:-1]]
    p = tube(ring, 0.055, 8, closed=True, oval=(1.1, 0.8))
    h.add(p, "cloth", lambda q: np.where((np.floor(np.arctan2(q[:, 2:], q[:, :1]) * 3.4) % 2) > 0, K.sky, K.indigo * 1.2))
    s = patch(3, 9, lambda u, v: (0.17 + (u - 0.5) * 0.12, 0.80 - 0.42 * v, 0.31 + 0.16 * v ** 0.7 + 0.02 * np.sin(v * 7)), thick=0.025)
    h.add(s, "cloth", lambda q: np.where((np.floor(q[:, 1:2] * 15) % 2) > 0, K.sky, K.indigo * 1.2), sway=0.05)
    m.solid_cylinder((0, 0, 0), 0.5, 1.5)
    m.save(rays=40, far=0.6)


def stone_lantern_snow():
    """a snow-viewing lantern: a wide hat on three bent legs, 1.35 m, lit"""
    m, rng, h = build("stone_lantern_snow", 161)
    st = lambda p, k=1.0: m.add(worn(p, 0.012, 3.0, int(k * 10)), "stone", dapple(K.coping * k, 0.18, 0.5, k))
    st(stone((0.42, 0.16, 0.42), 5, 2).move(0, 0.0, 0), 0.8)
    for i in range(3):
        leg = curve([(0.14, 0.62, 0), (0.34, 0.60, 0), (0.45, 0.42, 0), (0.42, 0.18, 0), (0.50, -0.05, 0)], 4)
        st(tube(leg, lambda u: 0.085 - 0.02 * np.sin(u * PI), 8, oval=(0.8, 1.15)).rot_y(i * TAU / 3 + 0.5), 0.95)
    st(facet(lathe([(0, 0.58), (0.30, 0.58), (0.36, 0.63), (0.36, 0.69), (0.28, 0.73), (0, 0.73)], 36, 0.5), 6), 1.0)
    for i in range(6):
        st(box(0.055, 0.27, 0.06, 0.014).move(0, 0.86, 0.215).rot_y((i + 0.5) * TAU / 6 + PI / 6), 0.95)
    p = facet(lathe([(0.185, 0.73), (0.185, 0.99)], 24), 6)
    m.add(p, "paper", K.paper, glow=0.95, phase=0.4)
    m.add(facet(lathe([(0.193, 0.855), (0.197, 0.86), (0.193, 0.865)], 24), 6), "wood", K.timber)
    hat = [(0, 0.98), (0.30, 0.98), (0.55, 1.00), (0.60, 1.03), (0.585, 1.065), (0.42, 1.13), (0.22, 1.20), (0.10, 1.235), (0, 1.24)]
    st(facet(lathe(hat, 48, 0.6), 6).bend(lambda q: q + np.stack([0 * q[:, 0], 0.05 * (np.hypot(q[:, 0], q[:, 2]) / 0.6) ** 4 * (0.5 + 0.5 * np.cos(6 * np.arctan2(q[:, 2], q[:, 0]))), 0 * q[:, 0]], 1)), 1.05)
    a = np.linspace(0, TAU, 37)
    ring = lambda r, y: np.stack([np.cos(a) * r, 0 * a + y, np.sin(a) * r], 1)
    edge = 0.52 + 0.03 * np.sin(a * 3 + 1)
    P = np.stack([ring(edge * k, 1.24 - 0.21 * k) for k in (0.05, 0.3, 0.55, 0.8, 1.0)])
    N = np.stack([norm(ring(0.35, 1.0))] * 5)
    heap(h, quilt(P, N, 0.20, None, 4, 0.02))
    m.lamp("lamp", (0, 0.86, 0), (1.0, 0.68, 0.38), 1.2, 8.0)
    m.solid_cylinder((0, 0, 0), 0.42, 1.3)
    m.mark("flame", (0, 0.78, 0))
    m.save(rays=40, far=0.6)


def rope_line():
    """a line of paper lanterns, 12 m from x -6 to 6 at y 0; between two roofs or two posts"""
    m, rng, h = build("rope_line", 162)
    line = hang((-6, 0, 0), (6, 0, 0), 0.75, 40)
    h.add(tube(line, 0.013, 5), "rope", C.tarred)
    ink = [K.indigo * 1.2, K.sky, hexcol(0x6E7F6A)]
    for i in range(9):
        x = -5.0 + i * 1.25
        y = np.interp(x, line[:, 0], line[:, 1])
        s = h.sub((x, y, 0), rng.uniform(-0.4, 0.4))
        r = (0.15, 0.19, 0.16)[i % 3]
        lamp_at(s, r, (0.36, 0.30, 0.42)[i % 3], 0.9 if i % 2 == 0 else 0.0, 6.5, hook=0.1)
        hh = (0.36, 0.30, 0.42)[i % 3]
        s.add(tube([V(np.cos(a) * r * 1.0, -0.1 - hh * 0.5, np.sin(a) * r * 1.0) for a in np.linspace(0, TAU, 19)[:-1]], 0.012, 4, closed=True), "paint", ink[i % 3], wear=0.6)
        s.add(tube([(0, -0.12 - hh, 0), (0.0, -0.30 - hh, 0)], [0.012, 0.018], 5), "cloth", ink[i % 3], sway=0.1)
    for i in range(16):
        x = -5.6 + i * 0.75
        if i % 5 != 2:
            y = np.interp(x, line[:, 0], line[:, 1])
            w = 0.10
            h.add(patch(2, 3, lambda u, v: ((u - 0.5) * w + x, y - 0.24 * v, 0.02 * np.sin(v * 3)), thick=0.004), "cloth", [K.linen, K.sky][i % 2], sway=lambda q: np.clip(y - q[:, 1], 0, 1) * 1.2, phase=rng.uniform())
    m.save(rays=32, far=0.5, floor=None)


def snow_shaker():
    """a keepsake: a snow globe the size of a melon, a fir and a lit house in it, on its flat stone"""
    m = Model("snow_shaker")
    t = seat_stone(m, 27, 0.34, 0.15)
    f = At(m, (0, t, 0), PI)
    wood = hexcol(0x4A3126)
    f.add(lathe([(0, 0), (0.205, 0), (0.215, 0.015), (0.20, 0.04), (0.175, 0.06), (0.165, 0.10), (0.18, 0.115), (0.18, 0.13), (0, 0.13)], 32, 0.5), "wood", wood)
    for y in (0.028, 0.118):
        q = 0.212 if y < 0.1 else 0.18
        f.add(lathe([(q, y - 0.01), (q + 0.006, y - 0.004), (q + 0.006, y + 0.004), (q, y + 0.01)], 32, 0.5), "metal", K.brass, wear=0.3)
    c = 0.32
    f.add(sphere(0.215, 36, 20).move(0, c, 0), "glass", hexcol(0xC9D8DC), wear=0.0)
    hill = lathe([(0, 0.125), (0.13, 0.125), (0.165, 0.16), (0.165, 0.19), (0.12, 0.215), (0.05, 0.235), (0, 0.24)], 24, 2)
    heap(f, hill)
    for x, z, s in ((-0.075, -0.03, 1.0), (0.085, -0.06, 0.8), (-0.03, -0.095, 0.7)):
        for k in range(3):
            y = 0.215 + 0.045 * k * s
            f.add(cylinder(0.05 * s * (1 - 0.26 * k), 0.06 * s, 9, 0.002).move(x, y, z), "leaf", hexcol(0x2B4A44), glow=0.1)
            heap(f, cylinder(0.034 * s * (1 - 0.26 * k), 0.045 * s, 9, 0.002).move(x, y + 0.022 * s, z))
    b = f.sub((0.02, 0.222, 0.055), 0.25)
    b.add(box(0.075, 0.045, 0.06).move(0, 0.02, 0), "wood", K.board)
    b.add(box(0.022, 0.024, 0.004).move(-0.015, 0.02, 0.031), "paper", K.paper, glow=1.0)
    b.add(box(0.022, 0.024, 0.004).move(0.017, 0.02, 0.031), "paper", K.paper, glow=1.0)
    heap(b, extrude([(-0.055, 0), (0.055, 0), (0.0, 0.062)], 0.085, 0.008).move(0, 0.04, -0.0425))
    rng = np.random.default_rng(4)
    for _ in range(26):
        d = norm(rng.normal(size=3)) * 0.195 * rng.uniform(0.2, 1) ** 0.4
        if d[1] > -0.06:
            heap(f, icosphere(0).scale(0.0045).at(d + V(0, c, 0)))
    m.lamp("lamp", (0, t + 0.3, -0.25), energy=0.4, reach=2.5)
    m.mark("inside", (0, t + 0.25, 0))
    m.save(rays=40, far=0.35)


# ---------------------------------------------------------------- beyond the glass


def desk_giant():
    """the corner of a desk, 500 m along x: far below and outside the globe. y 0 is the desk top; it faces -z"""
    m, rng, h = build("desk_giant", 163)
    far = lambda p, c: h.add(p, "leaf", c)
    wood = hexcol(0x5A4334)
    far(box(500, 26, 210, 6, seg=2).move(0, -13, 0), wood)
    far(box(470, 40, 180, 4).move(0, -44, 0), wood * 0.7)
    for x in (-205, 205):
        far(box(34, 330, 34, 5).move(x, -220, 60), wood * 0.75)
    # a rest of five porcelain hills with one brush on it, an ink stone with its pool, a stick of ink
    hills = [(-62, 0)] + [(x, y) for x, y in curve([(-60, 14), (-44, 34), (-32, 22), (-18, 50), (-4, 28), (8, 62), (22, 30), (36, 44), (46, 24), (56, 30), (62, 8)], 4)] + [(64, 0)]
    far(extrude(np.array(hills)[::-1], 22, 3).move(-120, 0, -11), hexcol(0x8FA3AC))
    b = lambda p: p.rot_y(0.12).rot_z(0.07).move(-122, 31, 0)
    far(b(rod((-28, 0, -88), (-20, 0, 60), 5.2, 12)), hexcol(0x8C7A56))
    far(b(rod((-20.2, 0, 56), (-19.8, 0, 66), 6.4, 12)), hexcol(0x3A3F48))
    far(b(tube([(-19.8, 0, 65), (-19.4, 0, 75), (-19, -1, 88), (-18.6, -3, 104)], [6.0, 7.6, 5.4, 0.3], 12)), K.ink)
    s = h.sub((95, 0, 10), -0.18)
    s.add(extrude(round_corner(118, 74, 12), 14, 3).rot_x(-PI / 2).move(0, 0, 0), "leaf", hexcol(0x3B4048))
    s.add(extrude(round_corner(124, 80, 14), 5, 1, holes=[np.array(round_corner(100, 56, 9))[::-1]]).rot_x(-PI / 2).move(0, 13, 0), "leaf", hexcol(0x464C55))
    s.add(extrude(round_corner(100, 56, 9), 1.0).rot_x(-PI / 2).move(0, 13.4, 0), "leaf", hexcol(0x10141C))
    s.add(box(16, 10, 52, 2).rot_y(0.5).move(92, 5, 14), "leaf", hexcol(0x20242C))
    # a stack of books at the far end
    for i, (w, d, t, c) in enumerate(((92, 66, 11, 0x5B6B78), (86, 62, 9, 0x8A7E66), (88, 60, 12, 0x4C5A55))):
        y = (0, 11, 20)[i]
        far(box(w, t - 1.2, d, 1.5).rot_y(0.1 * i - 0.1).move(196, y + t / 2, -48), hexcol(c))
    m.save(rays=24, far=60.0, floor=None)


def desk_long():
    """the long side of the same desk, 6 km from end to end along z, in metres as large as they look from inside the globe: past it leads the way
    of the tortoise. y 0 is the top, x 0 the edge that looks at the globe (-x)"""
    m, rng, h = build("desk_long", 165)
    wood = hexcol(0x6A4D3A)
    x = 0.0
    for i, w in enumerate((230, 262, 214, 244)):                                      # four boards
        for k in range(6):
            c = wood * (1.0 + 0.10 * np.sin(i * 2.4 + k * 1.7))
            m.add(box(w - 4, 70, 998, 6 if i else 16, seg=2, div=(3, 1, 12)).at((x + w / 2, -35, -2500 + 1000 * k)), "leaf", c)
        x += w
    m.add(box(x - 40, 60, 5990).at((x / 2 + 10, -52, 0)), "leaf", wood * 0.25)       # seen between the boards
    m.add(box(9, 7, 5990, 2).at((-1.5, -30, 0)), "leaf", hexcol(0xA8885A))           # a thread of brass let into the edge
    m.add(box(60, 130, 5990, 8).at((70, -130, 0)), "leaf", wood * 0.7)
    m.save(rays=16, far=80.0, floor=None, lods=False)


def round_corner(w, h, r, n=4):
    """a rectangle with round corners, as a list of points"""
    from kit import round_rect
    return round_rect(w, h, r, n)


def scroll_giant():
    """a hanging scroll 500 m high with hills painted on it; it hangs from its origin and faces -z.
    glow: how much light of the lamp below it falls there"""
    m, rng, h = build("scroll_giant", 164)
    W, H = 190.0, 470.0
    wave = lambda x, y: 3.0 * np.sin(y * 0.011 + 0.5) + 2.0 * np.sin(x * 0.03 + y * 0.006)
    lamp = lambda q: 0.16 + 0.84 * np.exp(-((q[:, 1] + 345) / 150.0) ** 2 - (q[:, 0] / 120.0) ** 2)
    def strip(x0, x1, y0, y1, z, c, n=10, kind="leaf"):
        p = patch(8, n, lambda u, v: (x0 + (x1 - x0) * u, y0 + (y1 - y0) * v, z + wave(x0 + (x1 - x0) * u, y0 + (y1 - y0) * v)), thick=0.8)
        h.add(p, kind, c, glow=lamp)
    strip(-W / 2, W / 2, -H - 26, -26, 0, hexcol(0x5E6E78), 16)                       # brocade
    strip(-W / 2, W / 2, -62, -58, 0.8, hexcol(0xA89468), 2)
    strip(-W / 2, W / 2, -H + 14, -H + 18, 0.8, hexcol(0xA89468), 2)
    strip(-W / 2 + 16, W / 2 - 16, -H + 34, -78, 1.4, hexcol(0xD9CDB2), 30, "glow")   # the paper
    _hills(h, rng, W / 2 - 16, -H + 34, wave, lamp)
    for x in (-W / 4, W / 4):
        strip(x - 4, x + 4, -57, -27, 1.2, hexcol(0xA89468), 3)
    for y, r, o in ((-26, 4.5, 6), (-H - 26, 8.5, 17)):
        h.add(rod((-W / 2 - o, y, 3), (W / 2 + o, y, 3), r, 14), "leaf", hexcol(0x4A3328))
        for k in (-1, 1):
            h.add(rod((k * (W / 2 + o - 2), y, 3), (k * (W / 2 + o + 5), y, 3), r * 1.35, 14), "leaf", hexcol(0xB9B4A4))
    for k in (-1, 1):
        h.add(rod((0, 0, 0), (k * 52, -23, 2), 1.3, 6), "leaf", hexcol(0x7C6A4C))
    m.save(rays=24, far=60.0, floor=None, lods=False)                                 # simpler versions would lose the painting


def _hills(h, rng, half, low, wave, lamp):
    """what is painted on the great scroll: ink hills one behind the other, each dark along its crest and lost in mist at its foot"""
    paper, ink = hexcol(0xD9CDB2), hexcol(0x232A33)
    grid = rng.random((64, 64))
    def grain(x, y):
        """smooth chance, 0..1"""
        i, j = np.floor(x).astype(int), np.floor(y).astype(int)
        a, b = x - i, y - j
        a, b = a * a * (3 - 2 * a), b * b * (3 - 2 * b)
        g = lambda k, l: grid[k % 64, l % 64]
        return (g(i, j) * (1 - a) + g(i + 1, j) * a) * (1 - b) + (g(i, j + 1) * (1 - a) + g(i + 1, j + 1) * a) * b
    layer = [2.0]
    def paint(part, dark):
        layer[0] += 0.35
        part.pos[:, 2] = layer[0] + wave(part.pos[:, 0], part.pos[:, 1])
        h.add(part, "glow", paper + (ink - paper) * np.clip(dark(part.pos), 0, 1)[:, None], glow=lamp)     # worked out here: h turns x round
    def ridge(shape, foot, dark, rough=6.0, nx=110, ny=30, fade=1.8):
        """shape: points of the crest from left to right. foot: where it is gone. fade: how soon it pales below the crest"""
        px, py = np.array(shape, float).T
        crest = lambda x: np.interp(x, px, py) + rough * (grain(x * 0.09, x * 0 + foot) - 0.5) + rough * 0.45 * (grain(x * 0.31, x * 0 + foot + 9) - 0.5)
        x0, x1 = max(px[0], -half), min(px[-1], half)
        def at(u, v):
            x = x0 + (x1 - x0) * u
            top = np.maximum(crest(x), foot + 0.5)
            return x, foot + (top - foot) * v, 0 * u
        def tone(q):
            x, y = q[:, 0], q[:, 1]
            top = np.maximum(crest(x), foot + 0.5)
            t = np.clip((y - foot) / np.maximum(top - foot, 1.0), 0, 1)
            cuts = 0.62 + 0.75 * grain(x * 0.42 + y * 0.10, y * 0.05 + foot) * grain(x * 0.12, y * 0.03 + 5)     # the brush, dragged down the rock
            ends = (1.0 if x0 <= -half else np.clip((x - x0) / 14, 0, 1)) * (1.0 if x1 >= half else np.clip((x1 - x) / 14, 0, 1))
            return dark * t ** fade * cuts * (1.0 + 0.5 * np.clip((t - 0.93) * 14, 0, 1)) * ends
        paint(patch(nx, ny, at), tone)
    def dab(points, r, dark=0.9):
        """one stroke of the brush"""
        pts = np.array(points, float)
        d = np.gradient(pts, axis=0)
        n = np.stack([-d[:, 1], d[:, 0]], 1) / np.maximum(np.linalg.norm(d, axis=1), 1e-6)[:, None]
        k = len(pts)
        wide = np.asarray(r, float) * np.ones(k)
        s = np.linspace(0, 1, k)
        def at(u, v):
            c = lambda a: np.interp(u, s, a)
            w = c(wide) * (v - 0.5) * 2
            return c(pts[:, 0]) + c(n[:, 0]) * w, c(pts[:, 1]) + c(n[:, 1]) * w, 0 * u
        paint(patch(max(3, k), 2, at), lambda q: np.full(len(q), dark))
    def pine(x, y, s, dark=0.95):
        lean = rng.uniform(-0.25, 0.25)
        dab([(x, y), (x + lean * s * 0.3, y + s * 0.5), (x + lean * s, y + s)], [s * 0.05, s * 0.035, s * 0.012], dark)
        for k, f in enumerate((0.45, 0.62, 0.78, 0.92, 1.03)):
            w = s * (0.36 - 0.055 * k) * rng.uniform(0.85, 1.15)
            cx = x + lean * s * f + rng.uniform(-0.05, 0.05) * s
            dab([(cx - w, y + s * f - 0.03 * s), (cx, y + s * f + 0.03 * s), (cx + w, y + s * f - 0.02 * s)], [0.006 * s, 0.05 * s, 0.006 * s], dark)

    ridge([(-79, -205), (-60, -180), (-44, -196), (-20, -172), (6, -188), (30, -168), (52, -184), (79, -160)], -262, 0.26, 7)
    ridge([(-52, -262), (-40, -222), (-33, -178), (-24, -150), (-14, -122), (-4, -116), (4, -131), (13, -168), (20, -196), (33, -224), (44, -262)], -318, 0.86, 8, 130, 60)
    ridge([(12, -312), (28, -268), (40, -238), (55, -222), (66, -205), (79, -198)], -352, 0.80, 8, 90, 44, 1.4)
    ridge([(-79, -262), (-66, -268), (-50, -292), (-34, -306), (-14, -336)], -362, 0.56, 7, 80, 34)
    # a waterfall down the great peak, left white
    dab([(-8, -150), (-9, -178), (-7, -205), (-8.5, -240), (-8, -272)], [0.5, 1.3, 1.5, 1.9, 2.6], 0.02)
    # near ground, with pines and a roof under them; the lake is bare paper
    ridge([(-79, -352), (-62, -346), (-44, -360), (-22, -378), (2, -398), (18, -414)], -433, 1.0, 6, 90, 30, 0.75)
    ridge([(30, -424), (46, -408), (62, -398), (79, -392)], -435, 0.95, 5, 60, 20, 0.8)
    for x, y, s in ((-63, -349, 40), (-51, -356, 30), (-38, -366, 23), (66, -399, 29), (54, -405, 19)):
        pine(x, y, s)
    dab([(-32, -363.5), (-26, -359), (-20, -363.5)], [0.5, 1.8, 0.5])
    for x in (-29.5, -22.5):
        dab([(x, -364), (x, -379)], 0.5)
    dab([(16, -372), (22, -374), (29, -371.5)], [0.3, 1.1, 0.3])
    dab([(23, -372), (23.4, -366.5)], [0.9, 0.35])
    for x0, x1, y in ((-6, 14, -381), (34, 52, -384), (4, 26, -389.5), (-2, 9, -367)):
        dab([(x0, y), ((x0 + x1) / 2, y - 0.5), (x1, y)], [0.1, 0.35, 0.1], 0.4)
    for x, y in ((38, -128), (46, -134), (51, -125)):
        dab([(x - 3.2, y + 1.4), (x, y), (x + 3.4, y + 1.8)], [0.12, 0.5, 0.12], 0.8)
    # two lines of writing
    for c, (x, n) in enumerate(((-62, 7), (-70, 5))):
        for k in range(n):
            y = -96 - k * 9.0
            for _ in range(5):
                a, b = rng.uniform(-2.4, 2.4, 2), rng.uniform(-2.6, 2.6, 2)
                if rng.random() < 0.6:
                    b[1] = b[0] + rng.uniform(-0.7, 0.7)
                dab([(x + a[0], y + b[0]), (x + a[1], y + b[1])], [0.55, 0.3], 0.85)


# ---------------------------------------------------------------- animals: soft shapes melted together, like a netsuke


def melt(a, b, k):
    """the smaller of two distances, with a soft joint k wide"""
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def limb(a, b, ra, rb):
    """a round bone from a to b"""
    a, b = V(*a), V(*b)
    d = b - a
    def fn(p):
        t = np.clip((p - a) @ d / (d @ d), 0, 1)
        return np.linalg.norm(p - a - d * t[:, None], axis=1) - (ra + (rb - ra) * t)
    return fn


def egg(c, r, turn=None):
    """a round mass, r its three half sizes. turn: a rotation (3 x 3)"""
    c, r = V(*c), V(*r)
    def fn(p):
        q = p - c
        q = q if turn is None else q @ turn
        k0, k1 = np.linalg.norm(q / r, axis=1), np.linalg.norm(q / r ** 2, axis=1)
        return k0 * (k0 - 1) / np.maximum(k1, 1e-6)
    return fn


class Clay:
    """masses added one after another; joint is how softly each runs into the rest"""

    def __init__(self):
        self.parts = []

    def add(self, fn, joint=0.06, mirror=False):
        self.parts.append((fn, joint))
        if mirror:
            self.parts.append((lambda p: fn(p * [-1, 1, 1]), joint))
        return self

    def cut(self, fn, joint=0.03):
        self.parts.append((fn, -joint))
        return self

    def __call__(self, p):
        d = self.parts[0][0](p)
        for fn, k in self.parts[1:]:
            d = melt(d, fn(p), k) if k > 0 else -melt(-d, fn(p), -k)
        return d

    def skin(self, lo, hi, cell):
        return surface(self, lo, hi, cell)


def rx(a):
    from kit import rot
    return rot((1, 0, 0), a)


def fur(at, clay, spots, rng, color, flow, long=0.12, wide=0.045, lift=0.35, sway=0.0):
    """locks of hair that follow the body. spots: points near it; flow: a direction, or a function of positions; color of positions"""
    P = np.asarray(spots, float)
    e = 1e-3
    grad = lambda q: norm(np.stack([clay(q + np.eye(3)[k] * e) - clay(q - np.eye(3)[k] * e) for k in range(3)], 1))
    for _ in range(4):
        P = P - grad(P) * clay(P)[:, None]
    N = grad(P)
    F = np.broadcast_to(flow(P) if callable(flow) else np.asarray(flow, float), P.shape)
    F = norm(F - N * (F * N).sum(1, keepdims=True) + 1e-9)
    S = np.cross(N, F)
    out, col = Part(), []
    for p, n, f, s in zip(P, N, F, S):
        l, w = long * rng.uniform(0.7, 1.25), wide * rng.uniform(0.8, 1.2)
        f = norm(f + s * rng.normal(0, 0.18))
        s = np.cross(n, f)
        rows = []
        for t, ww, up in ((0.0, 0.55, -0.3), (0.35, 1.0, 0.35), (0.7, 0.62, 0.75), (1.0, 0.04, 0.9)):
            c = p + f * l * t + n * (up * w * 0.55 + lift * l * t * t * 0.5)
            rows.append([c - s * w * ww / 2 - n * w * 0.22 * ww, c + n * w * 0.20 * ww, c + s * w * ww / 2 - n * w * 0.22 * ww])
        q = smooth_normals(sheet(np.array(rows), n))
        out.merge(q)
        col.append(np.asarray(color(np.repeat(p[None], q.count, 0))) * rng.uniform(0.86, 1.14))
    at.add(out, "cloth", np.vstack(col), sway=sway)


def around(rng, n, lo, hi):
    return rng.uniform(lo, hi, (n, 3))


def eyes(at, x, y, z, r, tilt=0.0, ink=V(0.018, 0.013, 0.012), shine=True):
    """two dark dots with a spark of light in each"""
    for k in (-1, 1):
        at.add(sphere(r, 12, 8).scale(1, 1.08, 0.6).rot_y(k * tilt).move(k * x, y, z), "paint", ink, wear=0.0)
        if shine:
            at.add(icosphere(1).scale(r * 0.24).move(k * x + r * 0.28, y + r * 0.42, z + r * 0.52), "glow", V(0.9, 0.9, 0.85), glow=0.35)


def scarf(at, r, y, z, color, stripe, rng, thick=0.05, tail=0.32, oval=1.0, side=1):
    """knitted, wound once and a half, one end hanging in front"""
    a = np.linspace(0, TAU * 1.0, 33)[:-1]
    stitch = lambda q: np.where((np.sin(np.arctan2(q[:, 2:] - z, q[:, :1]) * 9) > 0.55), stripe, color)
    for k, (dy, dr) in enumerate(((0.0, 0.0), (0.055, -0.018))):
        ring = np.stack([np.sin(a) * (r + dr), y + dy + 0.012 * np.sin(a * 2 + k), z + np.cos(a) * (r + dr) * oval], 1)
        p = tube(ring, thick, 9, closed=True, oval=(1.05, 0.78))
        p.bend(lambda q: q * (1 + 0.012 * np.sign(np.sin(np.arctan2(q[:, 2:] - z, q[:, :1]) * 46)) * [1, 0, 1]))
        at.add(p, "cloth", stitch)
    s = patch(4, 12, lambda u, v: (side * 0.45 * r + (u - 0.5) * 0.085 + 0.02 * np.sin(v * 3), y - tail * v, z + (r * 0.95) * oval + 0.045 + 0.05 * np.sin(v * 2.2)), thick=0.022)
    at.add(s, "cloth", lambda q: np.where(np.sin((q[:, 1:2] - y) * 52) > 0.45, stripe, color), sway=0.04)
    for i in range(5):
        x = side * 0.45 * r + (i - 2) * 0.018 + 0.003
        at.add(rod((x, y - tail, z + r * 0.95 * oval + 0.075), (x + 0.004, y - tail - 0.045, z + r * 0.95 * oval + 0.08), 0.006, 4), "cloth", stripe)


# ---- the sledge dog Taxue, "walks on snow": dark as a winter night, with white feet, chest and brow
COAT, COAT_WARM, WHITE = hexcol(0x2D313A), hexcol(0x4C4C50), hexcol(0xD9DAD8)


def dog_paint(white):
    """white(p) from 0 to 1 says where the white is"""
    def fn(p):
        c = blend(np.tile(COAT, (len(p), 1)), COAT_WARM, ease(0.0, 0.7, cloud(p, 4.0, 2)))
        return blend(c, WHITE, np.clip(white(p), 0, 1))
    return fn


def dog():
    """sitting, 1.2 m to the brow with its head on; faces -z. Marks neck and tail carry dog_head and dog_tail"""
    m = Model("dog")
    f, rng = At(m, yaw=PI), np.random.default_rng(171)
    c = Clay()
    c.add(egg((0, 0.34, -0.20), (0.27, 0.30, 0.29)))
    c.add(limb((0, 0.42, -0.14), (0, 0.72, 0.10), 0.25, 0.225), 0.12)
    c.add(egg((0, 0.66, 0.15), (0.215, 0.26, 0.19)), 0.10)
    c.add(limb((0, 0.80, 0.09), (0, 0.98, 0.15), 0.185, 0.15), 0.10)
    c.add(egg((0.20, 0.24, -0.08), (0.135, 0.23, 0.25), rx(0.35)), 0.07, True)                      # haunches
    c.add(limb((0.23, 0.07, -0.02), (0.24, 0.06, 0.24), 0.075, 0.072), 0.05, True)                  # hind feet
    c.add(limb((0.125, 0.62, 0.16), (0.120, 0.34, 0.23), 0.098, 0.072), 0.06, True)
    c.add(limb((0.120, 0.34, 0.23), (0.118, 0.08, 0.22), 0.070, 0.062), 0.03, True)
    c.add(egg((0.118, 0.055, 0.265), (0.076, 0.058, 0.098)), 0.03, True)
    white = lambda p: np.maximum(ease(0.24, 0.15, p[:, 1] + 0.03 * cloud(p, 12, 3)) * (p[:, 2] > 0.02),
                                 ease(0.15, 0.08, np.abs(p[:, 0]) + 0.03 * cloud(p, 9, 4)) * ease(0.17, 0.22, p[:, 2]) * ease(0.40, 0.5, p[:, 1]))
    paint = dog_paint(white)
    p = c.skin((-0.42, -0.02, -0.60), (0.42, 1.18, 0.46), 0.034)
    f.add(p, "cloth", paint(p.pos))
    f2 = lambda n, lo, hi, flow, l, w, up=0.35: fur(f, c, around(rng, n, lo, hi), rng, paint, flow, l, w, up)
    f2(74, (-0.24, 0.42, 0.12), (0.24, 1.0, 0.40), (0, -1, 0.15), 0.17, 0.085, 0.40)                 # the chest, a shirt front of hair
    f2(96, (-0.30, 0.45, -0.50), (0.30, 1.0, 0.10), lambda q: np.stack([q[:, 0] * 1.2, 0 * q[:, 0] - 1, 0 * q[:, 0] - 0.45], 1), 0.17, 0.085)
    f2(70, (-0.36, 0.10, -0.52), (0.36, 0.45, 0.10), (0, -1, -0.35), 0.15, 0.08)
    f2(24, (0.05, 0.22, 0.05), (0.2, 0.6, 0.12), (0, -1, -0.3), 0.11, 0.05)
    f2(24, (-0.2, 0.22, 0.05), (-0.05, 0.6, 0.12), (0, -1, -0.3), 0.11, 0.05)
    for k in (-1, 1):
        for x in (-0.026, 0.026):
            f.add(rod((k * 0.118 + x, 0.075, 0.350), (k * 0.118 + x, 0.03, 0.362), 0.006, 4), "paint", COAT * 0.8, wear=0.8)
    dog_harness(f, 0.80, 0.115, 0.255, 0.225, 0.3)
    f.solid((0, 0.5, 0.0), (0.5, 1.0, 0.7))
    f.mark("neck", (0, 0.99, 0.15))
    f.mark("tail", (0, 0.12, -0.45))
    m.save(rays=40, far=0.5)


def dog_harness(f, y, z, rx_, rz, lean):
    """a padded collar with a bell"""
    a = np.linspace(0, TAU, 25)[:-1]
    ring = np.stack([np.sin(a) * rx_, y - lean * np.cos(a) * rz, z + np.cos(a) * rz], 1)
    f.add(tube(ring, 0.034, 8, closed=True), "cloth", K.indigo * 1.35)
    for i in range(0, 24, 3):
        f.add(icosphere(0).scale(0.013).at(ring[i] * [1.12, 1, 1.0] + V(0, 0.0, 0.034 * np.cos(a[i]))), "metal", K.brass, wear=0.3)
    f.add(sphere(0.048, 12, 8).at(ring[0] + V(0, -0.065, 0.028)), "metal", K.brass * 1.15, wear=0.25)
    f.add(box(0.05, 0.007, 0.03).at(ring[0] + V(0, -0.105, 0.030)), "paint", K.dark)


def dog_run():
    """at full stretch, 0.8 m at the shoulder; faces -z. Uses dog_head and dog_tail"""
    m = Model("dog_run")
    f, rng = At(m, yaw=PI), np.random.default_rng(172)
    c = Clay()
    c.add(limb((0, 0.62, -0.34), (0, 0.64, 0.24), 0.185, 0.225))
    c.add(egg((0, 0.60, 0.26), (0.20, 0.25, 0.24)), 0.08)
    c.add(egg((0, 0.61, -0.40), (0.185, 0.20, 0.22)), 0.08)
    c.add(limb((0, 0.72, 0.36), (0, 0.86, 0.52), 0.17, 0.145), 0.10)
    legs = [((0.13, 0.52, 0.34), (0.13, 0.36, 0.60), (0.13, 0.20, 0.80), (0.13, 0.19, 0.90)), ((-0.13, 0.50, 0.30), (-0.13, 0.27, 0.36), (-0.13, 0.12, 0.18), (-0.13, 0.05, 0.22)),
            ((0.13, 0.52, -0.46), (0.14, 0.34, -0.62), (0.14, 0.26, -0.86), (0.14, 0.14, -0.94)), ((-0.13, 0.50, -0.40), (-0.14, 0.30, -0.36), (-0.14, 0.18, -0.58), (-0.14, 0.06, -0.52))]
    for hip, knee, foot, toe in legs:
        c.add(limb(hip, knee, 0.115, 0.074), 0.06)
        c.add(limb(knee, foot, 0.070, 0.054), 0.03)
        c.add(limb(foot, toe, 0.058, 0.060), 0.03)
    ends = np.array([(foot, toe) for _, _, foot, toe in legs])
    def white(p):
        near = np.min([np.linalg.norm(p - e, axis=1) for pair in ends for e in pair], axis=0)
        breast = ease(0.14, 0.07, np.abs(p[:, 0]) + 0.03 * cloud(p, 9, 4)) * ease(0.40, 0.46, p[:, 2]) * ease(0.36, 0.46, p[:, 1])
        return np.maximum(ease(0.15, 0.09, near + 0.02 * cloud(p, 12, 3)), breast)
    paint = dog_paint(white)
    p = c.skin((-0.34, -0.02, -1.08), (0.34, 1.06, 1.02), 0.036)
    f.add(p, "cloth", paint(p.pos))
    back = (0, -0.25, -1)
    f2 = lambda n, lo, hi, flow, l, w, up=0.45: fur(f, c, around(rng, n, lo, hi), rng, paint, flow, l, w, up)
    f2(130, (-0.25, 0.60, -0.56), (0.25, 0.92, 0.44), back, 0.17, 0.08)
    f2(80, (-0.25, 0.36, -0.5), (0.25, 0.60, 0.42), (0, -0.7, -1), 0.17, 0.08)
    f2(40, (-0.18, 0.44, 0.38), (0.18, 0.9, 0.62), (0, -1, -0.5), 0.15, 0.08)
    f2(26, (-0.22, 0.30, -0.66), (0.22, 0.55, -0.50), (0, -0.8, -1), 0.14, 0.065)
    dog_harness(f, 0.70, 0.40, 0.215, 0.20, 0.55)
    f.solid((0, 0.6, 0), (0.45, 0.7, 1.4))
    f.mark("neck", (0, 0.87, 0.53))
    f.mark("tail", (0, 0.70, -0.58))
    m.save(rays=40, far=0.5)


def dog_head():
    """its origin is the neck joint; a broad brow, soft ears, a white blaze, tongue out a little"""
    m = Model("dog_head")
    f, rng = At(m, yaw=PI), np.random.default_rng(173)
    c = Clay()
    c.add(egg((0, 0.0, -0.01), (0.165, 0.165, 0.16)))
    c.add(egg((0, 0.17, 0.05), (0.175, 0.155, 0.165)), 0.10)
    c.add(egg((0.095, 0.10, 0.10), (0.085, 0.085, 0.095)), 0.05, True)
    c.add(limb((0, 0.125, 0.16), (0, 0.105, 0.285), 0.088, 0.066), 0.05)
    c.add(egg((0.036, 0.085, 0.275), (0.046, 0.044, 0.056)), 0.025, True)
    c.add(limb((0, 0.05, 0.15), (0, 0.038, 0.262), 0.055, 0.034), 0.02)
    c.add(egg((0.066, 0.225, 0.165), (0.045, 0.030, 0.034)), 0.03, True)
    c.add(limb((0.120, 0.275, 0.02), (0.205, 0.335, -0.005), 0.052, 0.030), 0.04, True)
    c.add(limb((0.205, 0.335, -0.005), (0.255, 0.225, 0.045), 0.034, 0.020), 0.02, True)
    def white(p):
        blaze = ease(0.045, 0.022, np.abs(p[:, 0]) - 0.05 * ease(0.16, 0.24, p[:, 2])) * ease(0.10, 0.14, p[:, 2])
        muzzle = ease(0.17, 0.21, p[:, 2] - 0.4 * np.maximum(p[:, 1] - 0.12, 0)) 
        chin = ease(0.075, 0.02, p[:, 1]) * ease(0.06, 0.12, p[:, 2])
        brow = ease(0.034, 0.018, np.hypot(np.abs(p[:, 0]) - 0.075, p[:, 1] - 0.245)) * (p[:, 2] > 0.1)
        return np.maximum.reduce([blaze, muzzle, chin, brow])
    paint = dog_paint(white)
    p = c.skin((-0.33, -0.24, -0.24), (0.33, 0.42, 0.40), 0.024)
    f.add(p, "cloth", paint(p.pos))
    fur(f, c, around(rng, 60, (-0.2, -0.16, -0.16), (0.2, 0.13, 0.10)), rng, paint, (0, -0.8, -0.7), 0.13, 0.065, 0.3)
    fur(f, c, around(rng, 16, (-0.14, 0.24, -0.1), (0.14, 0.34, 0.06)), rng, paint, (0, 0.1, -1), 0.09, 0.05, 0.4)
    eyes(f, 0.070, 0.178, 0.196, 0.0205, 0.35)
    f.add(sphere(0.036, 14, 9).scale(1.15, 0.8, 0.75).move(0, 0.132, 0.338), "paint", K.dark * 1.3, wear=0.1)
    f.add(tube(curve([(-0.055, 0.052, 0.285), (-0.03, 0.058, 0.322), (0, 0.072, 0.330), (0.03, 0.058, 0.322), (0.055, 0.052, 0.285)], 3), 0.0055, 4), "paint", K.dark * 1.3, wear=0.4)
    f.add(patch(4, 7, lambda u, v: ((u - 0.5) * 0.056 * (1 - 0.25 * v ** 3), 0.040 - 0.055 * v ** 1.6, 0.268 + 0.062 * np.sin(v * 1.7) - 0.006 * np.cos((u - 0.5) * 6)), thick=0.012), "paint", hexcol(0xB9777A), wear=0.25)
    f.mark("eyes", (0, 0.18, 0.21))
    m.save(rays=40, far=0.25, floor=None)


def dog_tail():
    """a plume that curls up over the back; from its root towards +z"""
    m = Model("dog_tail")
    f, rng = At(m), np.random.default_rng(174)
    path = curve([(0, 0, -0.04), (0, 0.07, 0.12), (0.01, 0.22, 0.24), (0.02, 0.38, 0.22), (0.02, 0.46, 0.09), (0.02, 0.42, -0.02)], 5)
    t = np.linspace(0, 1, len(path))
    r = 0.045 + 0.055 * np.sin(np.clip(t * 1.05, 0, 1) * PI) ** 0.7
    c = Clay()
    for i in range(len(path) - 1):
        c.add(limb(path[i], path[i + 1], r[i], r[i + 1]), 0.02)
    paint = dog_paint(lambda p: ease(0.08, -0.02, np.linalg.norm(p - path[-1], axis=1) - 0.10))
    p = c.skin((-0.17, -0.12, -0.14), (0.18, 0.60, 0.38), 0.032)
    f.add(p, "cloth", paint(p.pos))
    spots = path[rng.integers(1, len(path), 90)] + rng.normal(0, 0.08, (90, 3))
    way = norm(np.gradient(path, axis=0))
    flow = lambda q: way[np.argmin(np.linalg.norm(q[:, None] - path[None], axis=2), 1)]
    fur(f, c, spots, rng, paint, flow, 0.16, 0.07, 0.55)
    m.save(rays=32, far=0.3, floor=None)


# ---- the fox, who thinks about prices
RUST, SOCK, CREAM = hexcol(0xA9713F), hexcol(0x33292A), hexcol(0xE2D7C2)


def fox_paint(white, dark):
    def fn(p):
        c = blend(np.tile(RUST, (len(p), 1)), hexcol(0x86552F), ease(-0.1, 0.8, cloud(p, 4.0, 6)))
        return blend(blend(c, CREAM, np.clip(white(p), 0, 1)), SOCK, np.clip(dark(p), 0, 1))
    return fn


def fox():
    """sitting very upright, 0.95 m to the ear tips; faces -z. One paw lies on an abacus"""
    m = Model("fox")
    f, rng = At(m, yaw=PI), np.random.default_rng(175)
    c = Clay()
    c.add(egg((0, 0.17, -0.10), (0.155, 0.17, 0.17)))
    c.add(limb((0, 0.24, -0.07), (0, 0.50, 0.03), 0.135, 0.105), 0.07)
    c.add(limb((0, 0.48, 0.03), (0, 0.60, 0.035), 0.092, 0.072), 0.05)
    c.add(egg((0.105, 0.12, -0.03), (0.072, 0.13, 0.145), rx(0.35)), 0.04, True)
    c.add(limb((0.115, 0.035, 0.02), (0.118, 0.032, 0.13), 0.035, 0.033), 0.03, True)
    c.add(limb((0.062, 0.42, 0.06), (0.052, 0.20, 0.115), 0.046, 0.030), 0.03)
    c.add(limb((0.052, 0.20, 0.115), (0.050, 0.04, 0.115), 0.029, 0.027), 0.02)
    c.add(egg((0.050, 0.03, 0.138), (0.034, 0.028, 0.045)), 0.02)
    c.add(limb((-0.062, 0.42, 0.06), (-0.085, 0.27, 0.17), 0.046, 0.030), 0.03)                     # this paw is lifted, counting
    c.add(limb((-0.085, 0.27, 0.17), (-0.060, 0.215, 0.27), 0.029, 0.025), 0.02)
    c.add(egg((-0.057, 0.205, 0.288), (0.031, 0.028, 0.034)), 0.015)
    white = lambda p: ease(0.075, 0.04, np.abs(p[:, 0]) + 0.02 * cloud(p, 14, 2)) * ease(0.055, 0.085, p[:, 2]) * ease(0.24, 0.32, p[:, 1])
    lifted = lambda p: ease(0.13, 0.085, np.linalg.norm(p - V(-0.06, 0.215, 0.275), axis=1))
    dark = lambda p: np.maximum(ease(0.19, 0.13, p[:, 1] + 0.02 * cloud(p, 14, 3)) * ease(0.06, 0.085, p[:, 2]), lifted(p))
    paint = fox_paint(white, dark)
    p = c.skin((-0.24, -0.02, -0.32), (0.24, 0.72, 0.36), 0.0205)
    f.add(p, "cloth", paint(p.pos))
    fur(f, c, around(rng, 40, (-0.09, 0.28, 0.06), (0.09, 0.52, 0.2)), rng, paint, (0, -1, 0.1), 0.085, 0.042, 0.35)
    fur(f, c, around(rng, 46, (-0.18, 0.12, -0.28), (0.18, 0.55, -0.02)), rng, paint, (0, -1, -0.3), 0.09, 0.045, 0.25)
    scarf(f, 0.098, 0.565, 0.035, hexcol(0x5D7C8E), hexcol(0xDAD3C0), rng, 0.034, 0.26, 1.0, 1)
    # the abacus, on a low box of small drawers
    b = f.sub((-0.03, 0, 0.34), 0.12)
    b.add(box(0.34, 0.15, 0.20, 0.0).move(0, 0.075, 0), "wood", K.board)
    for i in range(3):
        b.add(box(0.095, 0.05, 0.012).move((i - 1) * 0.105, 0.105, 0.102), "wood", K.grey)
        b.add(box(0.095, 0.05, 0.012).move((i - 1) * 0.105, 0.045, 0.102), "wood", K.grey * 0.9)
        for y in (0.105, 0.045):
            b.add(icosphere(0).scale(0.008).move((i - 1) * 0.105, y, 0.112), "metal", K.brass, wear=0.3)
    s = b.sub((0, 0.158, 0))
    for x in (-0.145, 0.145):
        s.add(box(0.014, 0.022, 0.15).move(x, 0.01, 0), "wood", K.timber)
    for z in (-0.07, 0.025, 0.07):
        s.add(box(0.30, 0.022, 0.012).move(0, 0.01, z), "wood", K.timber)
    for i in range(8):
        x = -0.119 + i * 0.034
        s.add(rod((x, 0.012, -0.07), (x, 0.012, 0.07), 0.0022, 3), "metal", K.brass)
        for z in (-0.056, -0.040, -0.024, -0.004 if i % 3 else 0.012, 0.05 if i % 2 else 0.040):
            s.add(icosphere(0).scale(0.0145, 0.011, 0.0085).move(x, 0.014, z), "wood", hexcol(0x8A5A3A))
    f.solid((0, 0.3, 0.0), (0.36, 0.6, 0.5))
    f.solid((-0.03, 0.08, 0.34), (0.34, 0.16, 0.2), 0.12)
    f.mark("neck", (0, 0.645, 0.035))
    f.mark("tail", (0.03, 0.07, -0.24))
    m.save(rays=40, far=0.35)


def fox_head():
    """origin in the neck joint. A narrow, polite face, eyes half shut over a sum"""
    m = Model("fox_head")
    f, rng = At(m, yaw=PI), np.random.default_rng(176)
    c = Clay()
    c.add(egg((0, 0.0, 0.0), (0.072, 0.075, 0.072)))
    c.add(egg((0, 0.095, 0.02), (0.104, 0.090, 0.095)), 0.05)
    c.add(egg((0.064, 0.062, 0.035), (0.058, 0.046, 0.062)), 0.03, True)
    c.add(limb((0, 0.074, 0.085), (0, 0.055, 0.205), 0.050, 0.019), 0.035)
    ear = lambda s: limb((0.066, 0.155, -0.005), (0.098, 0.285, -0.012), 0.045, 0.007)
    c.add(ear(1), 0.03, True)
    c.cut(limb((0.076, 0.185, 0.045), (0.099, 0.285, 0.022), 0.026, 0.006), 0.012)
    c.cut(limb((-0.076, 0.185, 0.045), (-0.099, 0.285, 0.022), 0.026, 0.006), 0.012)
    def white(p):
        cheek = ease(0.020, -0.012, p[:, 1] - 0.058 - 0.55 * np.maximum(np.abs(p[:, 0]) - 0.055, 0) + 0.012 * cloud(p, 20, 4)) * ease(0.0, 0.04, p[:, 2])
        inner = ease(0.004, 0.018, p[:, 2]) * (p[:, 1] > 0.185) * ease(0.030, 0.018, np.abs(np.abs(p[:, 0]) - 0.088))
        brow = ease(0.016, 0.008, np.hypot(np.abs(p[:, 0]) - 0.038, p[:, 1] - 0.148)) * (p[:, 2] > 0.06)
        return np.maximum.reduce([cheek, inner, brow])
    dark = lambda p: ease(0.225, 0.262, p[:, 1])
    paint = fox_paint(white, dark)
    p = c.skin((-0.16, -0.11, -0.12), (0.16, 0.32, 0.26), 0.0145)
    f.add(p, "cloth", paint(p.pos))
    for k in (-1, 1):   # cheek hair
        s = np.array([(k * 0.10, 0.075 - 0.018 * i, 0.03 - 0.012 * i) for i in range(5)])
        fur(f, c, s, rng, paint, (k * 0.8, -0.5, -0.5), 0.075, 0.036, 0.5)
        # half-closed eyes: a dark almond, a lid of rust over its upper half
        f.add(sphere(0.0165, 12, 8).scale(1.25, 0.82, 0.6).rot_z(k * 0.28).rot_y(k * 0.5).move(k * 0.047, 0.101, 0.1015), "paint", V(0.018, 0.013, 0.012), wear=0.0)
        f.add(sphere(0.0185, 12, 8).scale(1.3, 0.50, 0.68).rot_z(k * 0.30).rot_y(k * 0.5).move(k * 0.0475, 0.1125, 0.1005), "cloth", RUST * 0.8)
        f.add(icosphere(0).scale(0.0034).move(k * 0.050 + 0.004, 0.1025, 0.1125), "glow", V(0.9, 0.9, 0.85), glow=0.35)
    f.add(sphere(0.0165, 12, 8).scale(1.15, 0.85, 0.8).move(0, 0.066, 0.222), "paint", K.dark * 1.3, wear=0.1)
    f.add(tube(curve([(-0.034, 0.047, 0.150), (-0.016, 0.040, 0.192), (0, 0.045, 0.212), (0.016, 0.040, 0.192), (0.038, 0.052, 0.150)], 3), 0.0026, 4), "paint", K.dark * 1.3, wear=0.4)
    # a pair of small round glasses, low on the nose
    for k in (-1, 1):
        f.add(tube([V(k * 0.030 + np.cos(a) * 0.022, 0.083 + np.sin(a) * 0.022, 0.158 - 0.35 * abs(np.cos(a) * 0.022 + k * 0.0)) for a in np.linspace(0, TAU, 17)[:-1]], 0.0021, 4, closed=True), "metal", K.brass * 1.2, wear=0.2)
        f.add(tube([(k * 0.052, 0.085, 0.150), (k * 0.085, 0.100, 0.080), (k * 0.102, 0.112, 0.020)], 0.0018, 4), "metal", K.brass * 1.2, wear=0.2)
    f.add(tube([(-0.009, 0.086, 0.158), (0, 0.090, 0.161), (0.009, 0.086, 0.158)], 0.0021, 4), "metal", K.brass * 1.2, wear=0.2)
    f.mark("eyes", (0, 0.10, 0.12))
    m.save(rays=40, far=0.15, floor=None)


def fox_tail():
    """as large as the rest of him; swings round from its root at the origin towards +z"""
    m = Model("fox_tail")
    f, rng = At(m), np.random.default_rng(177)
    path = curve([(0, 0.0, -0.03), (0.02, 0.0, 0.10), (0.10, 0.03, 0.24), (0.23, 0.10, 0.30), (0.33, 0.22, 0.25), (0.36, 0.36, 0.18)], 5)
    t = np.linspace(0, 1, len(path))
    r = 0.030 + 0.072 * np.sin(np.clip(t * 0.97 + 0.02, 0, 1) ** 1.35 * PI) ** 0.9
    c = Clay()
    for i in range(len(path) - 1):
        c.add(limb(path[i], path[i + 1], r[i], max(0.012, r[i + 1])), 0.02)
    tip = path[-1]
    paint = fox_paint(lambda p: ease(0.20, 0.14, np.linalg.norm(p - tip, axis=1) + 0.03 * cloud(p, 12, 5)), lambda p: ease(0.05, 0.0, np.abs(np.linalg.norm(p - tip, axis=1) - 0.225)) * 0.55)
    p = c.skin((-0.12, -0.10, -0.10), (0.47, 0.46, 0.42), 0.022)
    f.add(p, "cloth", paint(p.pos))
    spots = path[rng.integers(4, len(path), 80)] + rng.normal(0, 0.06, (80, 3))
    way = norm(np.gradient(path, axis=0))
    fur(f, c, spots, rng, paint, lambda q: way[np.argmin(np.linalg.norm(q[:, None] - path[None], axis=2), 1)], 0.11, 0.045, 0.4)
    m.save(rays=32, far=0.25, floor=None)


# ---- the old one of the springs
MONKEY, MONKEY_DARK, FACE = hexcol(0x8F8676), hexcol(0x655C50), hexcol(0xC08478)


def monkey_paint(p):
    return blend(np.tile(MONKEY, (len(p), 1)), MONKEY_DARK, ease(-0.2, 0.7, cloud(p, 6.0, 3)) * 0.8)


def macaque():
    """sitting in hot water up to the chest: y 0 is the surface of the water, the rest of it reaches 0.42 m below. Faces -z"""
    m = Model("macaque")
    f, rng = At(m, yaw=PI), np.random.default_rng(178)
    c = Clay()
    c.add(egg((0, -0.10, -0.02), (0.275, 0.33, 0.235)))
    c.add(egg((0, 0.13, 0.0), (0.235, 0.17, 0.185)), 0.10)
    c.add(egg((0, 0.23, 0.02), (0.150, 0.10, 0.140)), 0.08)
    c.add(limb((0.205, 0.14, 0.03), (0.275, -0.04, 0.14), 0.095, 0.070), 0.05, True)
    c.add(limb((0.275, -0.04, 0.14), (0.110, 0.015, 0.300), 0.064, 0.044), 0.03, True)              # hands rest on its knees
    c.add(limb((0.12, -0.33, 0.05), (0.145, -0.055, 0.265), 0.10, 0.078), 0.05, True)
    p = c.skin((-0.42, -0.46, -0.32), (0.42, 0.40, 0.44), 0.027)
    def paint(q):
        wet = ease(0.08, -0.02, q[:, 1])
        belly = ease(0.16, 0.09, np.abs(q[:, 0])) * ease(0.08, 0.14, q[:, 2]) * ease(0.0, 0.1, q[:, 1])
        return blend(monkey_paint(q), hexcol(0xB8AE9A), belly * 0.7) * (1 - 0.45 * wet)[:, None]
    f.add(p, "cloth", paint(p.pos))
    fur(f, c, around(rng, 74, (-0.26, 0.05, -0.20), (0.26, 0.28, 0.03)), rng, paint, lambda q: np.stack([q[:, 0], 0 * q[:, 0] - 1, q[:, 2] * 0.4], 1), 0.13, 0.062, 0.35)
    fur(f, c, around(rng, 22, (-0.12, 0.06, 0.12), (0.12, 0.25, 0.22)), rng, paint, (0, -1, 0.2), 0.09, 0.05, 0.3)
    for k in (-1, 1):   # small bare hands, fingers over the knee
        for i in range(4):
            x = k * (0.080 + 0.022 * i)
            f.add(tube([(x, 0.030, 0.315), (x * 0.99, 0.030, 0.345), (x * 0.98, 0.008, 0.362)], [0.013, 0.012, 0.009], 6), "paint", FACE * 0.8, wear=0.7)
        f.add(sphere(0.046, 12, 8).scale(1.0, 0.55, 0.85).move(k * 0.112, 0.028, 0.305), "paint", FACE * 0.8, wear=0.7)
    f.solid((0, 0.0, 0.02), (0.5, 0.7, 0.45))
    f.mark("neck", (0, 0.285, 0.035))
    m.save(rays=40, far=0.35, floor=None)


def macaque_head():
    """origin in the neck joint: a pink face in a ruff of grey, eyes nearly closed with comfort, a folded towel on top"""
    m = Model("macaque_head")
    f, rng = At(m, yaw=PI), np.random.default_rng(179)
    c = Clay()
    c.add(egg((0, 0.0, 0.0), (0.125, 0.105, 0.115)))
    c.add(egg((0, 0.130, -0.005), (0.172, 0.150, 0.150)), 0.07)
    c.add(egg((0.110, 0.075, 0.035), (0.075, 0.090, 0.075)), 0.04, True)
    p = c.skin((-0.24, -0.14, -0.20), (0.24, 0.32, 0.20), 0.022)
    f.add(p, "cloth", monkey_paint(p.pos))
    # the face is another, bare thing set into the hair
    q = Clay()
    q.add(egg((0, 0.118, 0.085), (0.104, 0.100, 0.075)))
    q.add(egg((0, 0.060, 0.135), (0.066, 0.052, 0.062)), 0.04)
    q.add(limb((-0.050, 0.158, 0.142), (0.050, 0.158, 0.142), 0.020, 0.020), 0.025)
    q.add(egg((0.062, 0.095, 0.130), (0.036, 0.032, 0.028)), 0.025, True)
    q.add(limb((0, 0.135, 0.150), (0, 0.092, 0.180), 0.012, 0.019), 0.018)
    p = q.skin((-0.15, -0.02, 0.02), (0.15, 0.25, 0.23), 0.0125)
    f.add(p, "paint", lambda s: blend(np.tile(FACE, (len(s), 1)), hexcol(0xB06A64), ease(0.02, 0.0, np.abs(np.abs(s[:, 0]) - 0.065) - 0.018) * ease(0.035, 0.0, np.abs(s[:, 1] - 0.095)) * 0.7), wear=0.75)
    for k in (-1, 1):   # closed eyes: two small arcs that smile, a slit of dark under each
        arc_ = [V(k * 0.046 + np.cos(a) * 0.021, 0.121 + np.sin(a) * 0.010, 0.1615 - 0.10 * abs(np.cos(a) * 0.021 + 0.006)) for a in np.linspace(0.05, PI - 0.05, 9)]
        f.add(tube(arc_, 0.0046, 5), "paint", V(0.02, 0.013, 0.012), wear=0.1)
        f.add(sphere(0.0036, 6, 4).move(k * 0.0085, 0.089, 0.1995), "paint", K.dark * 2, wear=0.4)
        f.add(sphere(0.030, 10, 7).scale(0.5, 1, 0.8).move(k * 0.178, 0.125, 0.012), "paint", FACE * 0.8, wear=0.7)
    f.add(tube(curve([(-0.042, 0.048, 0.183), (-0.02, 0.040, 0.1965), (0, 0.0385, 0.2005), (0.02, 0.040, 0.1965), (0.042, 0.050, 0.183)], 3), 0.0034, 4), "paint", hexcol(0x5B3430), wear=0.4)
    # a ruff that stands out all round the face
    a = np.linspace(-2.45, 2.45, 34)
    s = np.stack([np.sin(a) * 0.150, 0.115 + np.cos(a) * 0.125, 0.062 - 0.02 * np.abs(np.sin(a))], 1)
    fur(f, c, s, rng, lambda q: monkey_paint(q) * 1.25, lambda q: np.stack([q[:, 0] * 1.2, q[:, 1] - 0.115, 0 * q[:, 0] - 0.05], 1), 0.085, 0.042, 0.2)
    fur(f, c, around(rng, 36, (-0.18, -0.06, -0.16), (0.18, 0.22, 0.0)), rng, monkey_paint, (0, -0.7, -0.5), 0.10, 0.055, 0.25)
    # the towel, folded in three
    t = lambda p: p.rot_x(-0.10).rot_y(0.16).move(0.006, 0.272, 0.012)
    for i, (w, d) in enumerate(((0.225, 0.150), (0.220, 0.146), (0.214, 0.142))):
        p = kit_box(w, 0.024, d, 0.0115, 3, (4, 1, 3))
        p.bend(lambda q: q - V(0, 1, 0) * ((q[:, :1] / 0.11) ** 2 * 0.020 + (q[:, 2:] / 0.075) ** 2 * 0.006))
        f.add(t(p.move(0, 0.006 + 0.0245 * i, 0.002 * i)), "cloth", lambda q: np.tile(hexcol(0xE3E2DC), (len(q), 1)))
    band = patch(8, 3, lambda u, v: ((u - 0.5) * 0.224, 0.0685 - ((u - 0.5) * 0.222 / 0.11) ** 2 * 0.0200, -0.030 + 0.020 * v), thick=0.002)
    f.add(t(band.clone()), "cloth", K.indigo * 1.4)
    f.add(t(band.move(0, 0, 0.038)), "cloth", K.indigo * 1.4)
    f.mark("eyes", (0, 0.125, 0.17))
    m.save(rays=40, far=0.2, floor=None)


def kit_box(*a):
    import kit
    return kit.box(*a)


# ---------------------------------------------------------------- the fox's shop, the spring, the cocoon


def fox_shop():
    """a hollow old tree, 3.6 m across at the foot, broken off at 6 m: a round door, a counter window, a sign with a persimmon, shelves of odd things.
    The door opens in two halves; behind it a passage goes through the tree to the shop, which lies under a heap of snow: clockmoon_workshops.py"""
    import clockmoon_workshops as shops
    import home
    H = home.Home("fox_shop", 181)
    m, rng, h = H.m, H.rng, H.h
    F, C0, RM, RO = 0.38, V(0, 0, -3.8), 2.5, 3.45        # its floor, its middle, how wide it is inside and outside
    n, rows = 64, 30
    a = np.linspace(0, TAU, n + 1)
    roots = [(0.75, 1.0), (1.9, 0.75), (2.75, 1.1), (3.9, 0.8), (4.75, 1.05), (5.75, 0.8)]
    def radius(a, y):
        flare = 0.62 * np.exp(-np.maximum(y, -0.3) / 0.55)
        r = 1.42 - 0.075 * y + 0.10 * np.sin(y * 1.1 + 1)
        lobes = sum(k * np.maximum(0, np.cos(a - b - 0.07 * y)) ** 9 for b, k in roots)
        r = r + lobes * (0.16 + flare * 1.5) + 0.05 * np.sin(a * 11 + y * 0.8) + 0.03 * np.sin(a * 23 - y * 1.4)
        side = np.abs((a + PI) % TAU - PI)
        return np.minimum(r, 1.48 + 2.0 * np.maximum(ease(0.62, 0.95, side), ease(1.95, 2.4, y)))    # the door has room between the roots
    y = np.concatenate([np.linspace(-1.6, 0, 4)[:-1], np.linspace(0, 1, 9)[:-1] ** 1.2, np.linspace(1, 6.0, rows - 11)])
    lean = lambda y: V(0.22, 0, -0.10) * (np.clip(y, 0, 9) / 6)[..., None] ** 1.6 if np.ndim(y) else V(0.22, 0, -0.10) * (max(y, 0) / 6) ** 1.6
    P = np.stack([np.stack([np.sin(a) * radius(a, k), 0 * a + k, np.cos(a) * radius(a, k)], 1) + lean(k) for k in y])
    ragged = 0.55 * np.sin(a * 2 + 0.6) + 0.35 * np.sin(a * 5 + 1) + 0.15 * np.sin(a * 13)
    P[-1, :, 1] += ragged
    P[-2, :, 1] += ragged * 0.75
    P[-3, :, 1] += ragged * 0.4
    P[:, -1] = P[:, 0]
    bark = dapple(hexcol(0x5C5148), 0.3, 0.9, 2.0, hexcol(0x3C3531))
    along = np.stack([np.repeat(y[:, None], n + 1, 1), np.repeat(a[None] * 1.4, len(y), 0)], -1)
    h.add(smooth_normals(sheet(P, lambda q: q * [1, 0, 1], along)), "bark", bark)
    rim = P[-1]
    mid = lean(6.0) + V(0, 0, 0)
    inner = mid + (rim - mid) * [0.80, 1, 0.80] + V(0, 0.02, 0)
    h.add(smooth_normals(sheet(np.stack([rim, inner, mid + (rim - mid) * [0.7, 1, 0.7] - V(0, 1.4, 0)]), lambda q: V(0, 1, 0) - q * [0.6, 0, 0.6])), "wood", K.old_straw)
    # what one bumps into: the trunk without the passage, and the sides and the roof of that
    low, coarse = P[[0, 5, 11, 16]][:, ::4], P[[16, 22, -1]][:, ::4]
    solid(h, sheet(coarse, lambda q: q * [1, 0, 1]))
    for c0, c1 in ((2, 6), (10, 14)):
        solid(h, sheet(low[:, c0:c1 + 1], lambda q: q * [1, 0, 1]))
    for x in (-1, 1):
        h.solid((x * 1.02, 0.95, 0.0), (0.56, 2.5, 3.0))
    h.solid((0, 2.2, 0.0), (1.6, 0.24, 3.0))
    h.solid((0, F / 2 - 0.3, -0.35), (1.6, F + 0.6, 3.6))
    home.trim(m, lambda p: (np.hypot(p[:, 0], p[:, 1] - 1.05) < 1.03) & (abs(p[:, 2]) < 2.4), {})
    # snow on the broken rim, in a hollow of the trunk and on the roots
    inside = mid + (rim - mid) * [0.35, 1, 0.35] - V(0, 0.2, 0)
    heap(h, quilt(np.stack([mid + V(0, 5.65, 0) + 0 * rim, inside, inner, rim * [0.98, 1, 0.98]]), np.repeat(np.repeat(V(0, 1, 0)[None, None], 4, 0), n + 1, 1), 0.30, None, 3, 0.03))
    # limbs that still live: two of them, with snow along their backs
    for pts, r0 in (([(1.0, 4.4, 0.1), (2.1, 5.2, 0.35), (3.0, 5.3, 0.7), (3.7, 5.9, 0.9)], 0.30), ([(-1.0, 5.0, -0.2), (-1.8, 6.1, -0.5), (-2.0, 7.2, -0.9), (-2.6, 8.0, -1.0)], 0.26),
                    ([(2.1, 5.2, 0.35), (2.5, 6.0, 0.1), (3.0, 6.7, -0.3)], 0.13), ([(-1.8, 6.1, -0.5), (-2.8, 6.4, -0.1), (-3.5, 7.0, 0.1)], 0.13), ([(3.0, 5.3, 0.7), (3.6, 5.2, 1.4), (4.1, 5.5, 1.8)], 0.10)):
        q = curve(pts, 6)
        h.add(tube(q, lambda u: r0 * (1 - 0.82 * u), 9), "bark", bark)
        k = np.linspace(0.12, 0.85, 12)
        i = np.interp(k, np.linspace(0, 1, len(q)), np.arange(len(q)))
        c = np.stack([np.interp(i, np.arange(len(q)), q[:, j]) for j in range(3)], 1)
        rr = r0 * (1 - 0.82 * k)
        heap(h, tube(c + np.stack([0 * k, rr * 0.75, 0 * k], 1), rr * 0.9 * np.sin(np.linspace(0.12, PI - 0.05, 12)) ** 0.5 + 0.01, 8, oval=(0.75, 1.0)))
    for x, z, w, d, k in ((1.75, 1.75, 1.2, 0.8, 0.8), (-1.9, 1.2, 1.1, 0.7, -0.9), (2.3, -0.3, 1.0, 0.8, 0.1)):
        heap(h, loaf(w, d, 0.34, int(x * 7) + 30, 16, 2.2).rot_y(k).move(x, 0.12, z))
    # the round door, a little too small for its frame
    d = h.sub((0.0, 0.0, 1.50))
    R = 0.92
    ring = [V(np.cos(q) * (R + 0.07), 1.0 + np.sin(q) * (R + 0.07), 0.10) for q in np.linspace(0, TAU, 33)[:-1]]
    d.add(tube(ring, 0.13, 8, closed=True, oval=(1, 1.3)), "wood", dapple(K.board, 0.25, 0.5))
    for sg in (-1, 1):                             # two halves, each with half of the round window; they swing out, for in the tree there is no room
        l = H.leaf(d.sub((sg * (R + 0.01), 0.07, 0.10)), "" if sg < 0 else "_b", opens=sg * 1.95).sub((-sg * (R + 0.01), -0.07, 0))
        for i in range(4):
            x = 0.115 + i * 0.227
            y = np.sqrt(max(0.02, (R - 0.02) ** 2 - (x + 0.05) ** 2))
            l.add(box(0.219, 2 * y, 0.06, 0.013, div=(1, 7, 1)).shift_uv(rng.uniform(0, 4), i * 0.4).move(sg * x, 1.0, 0.0), "wood", tone(rng, hexcol(0x4F6E63), 0.12))
        q = np.linspace(-PI / 2, PI / 2, 15)
        half = [(0.02, 0.0)] + [(np.cos(k) * (R - 0.05), np.sin(k) * (R - 0.05)) for k in q]
        l.add(extrude([(sg * a_, b_) for a_, b_ in half][::sg], 0.012).move(0, 1.0, -0.006), "wood", hexcol(0x4F6E63) * 0.4)
        for z in (-1, 1):
            for yy in (0.55, 1.5):
                l.add(box(0.66, 0.09, 0.03).move(sg * 0.35, yy, z * 0.045), "metal", K.iron, wear=0.7)
            half = [(0.012 + np.cos(k) * 0.21, np.sin(k) * 0.21) for k in q]
            l.add(extrude([(sg * a_, b_) for a_, b_ in half][::sg], 0.01).move(0, 1.18, z * 0.045 - 0.005), "paper", K.paper, glow=0.6)
            l.add(tube([V(sg * (0.012 + np.cos(k) * 0.22), 1.18 + np.sin(k) * 0.22, z * 0.062) for k in q], 0.024, 6), "metal", K.brass, wear=0.4)
            l.add(box(0.2, 0.022, 0.02).move(sg * 0.115, 1.18, z * 0.06), "metal", K.brass, wear=0.4)
            l.add(sphere(0.042, 9, 6).move(sg * 0.10, 0.86, z * 0.07), "metal", K.brass, wear=0.3)
    d.lamp("window", (0, 1.2, 0.8), energy=0.8, reach=5.0)
    for i, (w, dd) in enumerate(((1.9, 0.75), (2.5, 0.7))):
        d.add(box(w, 0.2, dd, 0.04, grain=0).move(0, 0.13 - 0.15 * i, 0.5 + 0.45 * i), "stone", tone(rng, K.stone))
    d.solid((0, 0.05, 0.42), (1.9, 0.36, 0.9))
    d.solid((0, -0.06, 0.97), (2.4, 0.28, 0.7))
    # a hood of thatch over it, with snow
    hood = [V(np.cos(q) * (R + 0.28), 1.0 + np.sin(q) * (R + 0.28), 0) for q in np.linspace(0.35, PI - 0.35, 15)]
    for i, z in enumerate((-0.25, 0.1, 0.45)):
        d.add(tube(np.array(hood) + V(0, 0.02 * i, z), 0.17, 8, oval=(0.8, 1.35)), "wood", dapple((K.thatch, K.straw, K.old_straw)[i] * 1.0, 0.3, 0.4, i))
    heap(d, tube(np.array(hood)[2:-2] * [1.0, 1, 1] + V(0, 0.18, 0.10), 0.20 * np.sin(np.linspace(0.35, PI - 0.35, 11)) ** 0.6, 9, oval=(0.8, 2.2)))
    icicles(d, (-0.8, 2.12, 0.55), (0.8, 2.12, 0.55), rng, 9, 0.14) 
    # the counter: a hatch in the trunk to the right, its flap down on two chains, wares on it
    s = h.sub((np.sin(0.98) * 1.66, 0, np.cos(0.98) * 1.66), 0.98)
    s.add(box(1.0, 0.85, 0.1, 0.02).move(0, 1.62, 0.02), "wood", K.board)
    s.add(sheet([[(-0.42, 1.27, 0.08), (0.42, 1.27, 0.08)], [(-0.42, 1.97, 0.08), (0.42, 1.97, 0.08)]], (0, 0, 1)), "paper", K.paper * 0.9, glow=0.5)
    for k in range(3):
        s.add(box(0.84, 0.03, 0.10).move(0, 1.27 + 0.235 * k, 0.12), "wood", tone(rng, K.timber))
    s.lamp("window", (0, 1.7, 0.7), energy=0.9, reach=5.0)
    s.add(box(1.05, 0.05, 0.50, 0.013).move(0, 1.20, 0.34), "wood", tone(rng, K.grey))
    for k in (-1, 1):
        s.add(rod((k * 0.48, 1.22, 0.55), (k * 0.48, 1.85, 0.08), 0.009, 4), "metal", K.iron, wear=0.6)
    s.solid((0, 1.2, 0.34), (1.05, 0.08, 0.5))
    wares(s, rng)
    # shelves on the other side, where the trunk has a dry hollow
    s = h.sub((np.sin(-0.95) * 1.62, 0, np.cos(-0.95) * 1.62), -0.95)
    s.add(box(1.0, 1.55, 0.05, 0.0).move(0, 1.12, 0.04), "wood", K.dark * 3)
    for x in (-0.52, 0.52):
        s.add(box(0.07, 1.75, 0.34, 0.013).move(x, 1.12, 0.17), "wood", tone(rng, K.board))
    for y_ in (0.42, 0.92, 1.42, 1.98):
        s.add(box(1.12, 0.045, 0.36, 0.013).move(0, y_, 0.17), "wood", tone(rng, K.grey))
    heap(s, loaf(1.1, 0.36, 0.13, 4, 14).move(0, 2.0, 0.17))
    odd_things(s, rng)
    s.solid((0, 1.1, 0.17), (1.12, 1.8, 0.36))
    # the sign on its limb, and one last persimmon by the door
    q = h.sub((3.0, 5.1, 0.7))
    q.add(rod((-0.35, 0.1, 0), (0.42, 0.15, 0.05), 0.02, 6), "metal", K.iron, wear=0.6)
    for x in (-0.24, 0.24):
        q.add(rod((x, 0.12, 0.02), (x, -1.62, 0.02), 0.011, 4), "rope", C.cord)
    b = q.sub((0, -2.05, 0.02), 0.25)
    b.add(facet(cylinder(0.46, 0.06, 48), 8, PI / 8).rot_x(PI / 2).move(0, 0, -0.03), "wood", tone(rng, K.board))
    b.add(facet(lathe([(0.42, 0), (0.42, 0.02), (0.47, 0.02), (0.47, -0.08), (0.42, -0.08)], 48, 0.4), 8, PI / 8).rot_x(PI / 2).move(0, 0, 0.02), "wood", K.timber)
    for sg in (0, PI):
        g = b.sub((0, 0, 0), sg)
        g.add(sphere(0.215, 22, 12).scale(1.08, 0.92, 0.22).move(0, -0.04, 0.03), "paint", K.persimmon * 0.95, wear=0.5)
        for k in range(4):
            g.add(sphere(0.07, 9, 6).scale(1.35, 0.55, 0.3).move(0.07, 0, 0).rot_z(0.4 + (k - 1.5) * 0.85 + PI / 2).move(0, 0.12, 0.062), "paint", hexcol(0x55643F), wear=0.6)
        g.add(rod((0, 0.13, 0.06), (0.03, 0.24, 0.06), 0.016, 6), "paint", K.timber, wear=0.6)
    heap(b, loaf(0.5, 0.13, 0.08, 2, 12).move(0, 0.42, 0))
    lamp_at(h.sub((3.62, 5.1, 1.42)), 0.2, 0.46, 1.4, 9.0)
    e = h.sub((-1.22, 2.62, 1.88))
    e.add(tube([(0.55, 0.16, -1.0), (0.20, 0.10, -0.5), (0, 0.0, 0.0)], [0.045, 0.026, 0.012], 6), "bark", bark)
    lamp_at(h.sub((1.10, 2.50, 2.02)), 0.14, 0.33, 0.9)
    h.add(tube([(0.62, 2.78, 0.95), (0.98, 2.68, 1.5), (1.10, 2.5, 2.04)], [0.045, 0.028, 0.016], 6), "bark", bark)
    # a small window high up, a stove pipe, a ladder of pegs
    w = h.sub((np.sin(0.25) * 1.30 + 0.12, 3.75, np.cos(0.25) * 1.36), 0.25)
    w.add(cylinder(0.27, 0.05, 18).rot_x(PI / 2), "paper", K.paper, glow=0.6)
    w.add(tube([V(np.cos(q_) * 0.29, np.sin(q_) * 0.29, 0.05) for q_ in np.linspace(0, TAU, 21)[:-1]], 0.05, 6, closed=True), "wood", K.board)
    for r in (0, PI / 2):
        w.add(box(0.54, 0.03, 0.03).rot_z(r).move(0, 0, 0.07), "wood", K.timber)
    heap(w, loaf(0.55, 0.2, 0.1, 4, 12).move(0, 0.28, 0.08))
    h.add(tube(curve([(-0.9, 4.4, -0.9), (-1.6, 4.5, -1.2), (-1.7, 4.9, -1.25), (-1.72, 5.7, -1.27)], 5), 0.10, 9), "metal", K.iron, wear=0.8)
    h.add(lathe([(0.0, 0.16), (0.2, 0.0), (0.21, 0.02), (0, 0.2)], 12).move(-1.72, 5.74, -1.27), "metal", K.iron, wear=0.8)
    basket(h.sub((1.45, 0.05, 2.25)), 0.24, 0.3, rng, K.persimmon * 0.6)
    stool(h.sub((2.55, 0.05, 1.75)), 0.17, 0.36)
    h.mark("door", (0, 0.23, 2.05))
    m.mark("sign", b.point((0, 0, 0.1)), b.yaw - PI)
    h.mark("persimmon", (-1.22, 2.60, 1.88))
    h.mark("counter", (np.sin(0.98) * 2.75, 0.05, np.cos(0.98) * 2.75), 0.98 + PI)
    # behind the tree the snow lies higher than it should: the shop is under it, with one round window and a chimney
    before = {k: len(v) for k, v in m.bins.items()}
    q = np.linspace(0, TAU, 45)
    rows = []                                      # its shoulders stay clear of the vault below, or the snow stands in the shop
    for t in (1.12, 1.0, 0.95, 0.88, 0.79, 0.68, 0.55, 0.4, 0.24, 0.1, 0.004):
        p = shops.rim(t * RO, 0, q)
        p = p * (1 + 0.16 * np.maximum(cloud(p + 9, 2.2, 77) - 0.5, -0.1))[:, None] if t > 0.3 else p
        rows.append(p + V(0, 1, 0) * (3.4 * (1 - min(t, 1.0) ** 5) - 0.1 - 1.6 * max(0, t - 1.0) + 0.16 * (cloud(p, 1.1, 78) - 0.5) * min(1, 3 * t))[:, None])
        rows[-1][-1] = rows[-1][0]
    heap(h, smooth_normals(sheet(np.stack(rows), (0, 1, 0))).move(*C0))
    for b, t, w, d, y, k in ((1.35, 1.02, 1.9, 1.1, 0.7, 0.2), (2.75, 1.0, 2.3, 1.2, 0.8, -0.3), (-1.2, 1.03, 1.7, 1.0, 0.6, 0.3), (-2.2, 1.0, 2.0, 1.2, 0.85, 0.0)):
        heap(h, loaf(w, d, y, int(b * 9) + 40, 18, 2.2).rot_y(b + k).move(np.sin(b) * RO * t, 0.02, C0[2] + np.cos(b) * RO * t))
    for b, c, e in ((0.75, 1.15, 0.92), (-0.7, -1.2, 0.86), (0.2, 0.35, 0.55)):           # roots of the tree go over it and in
        top_ = lambda t: 3.4 * (1 - t ** 5) - 0.06
        pts = [(np.sin(b) * 1.0, 3.0, -1.0)] + [(np.sin(c) * RO * t * k, top_(t) + 0.03, C0[2] + np.cos(c) * RO * t * k) for t, k in ((0.55, 1), (0.75, 1))] + [(np.sin(c * 1.25) * RO * e, top_(e) - 0.25, C0[2] + np.cos(c * 1.25) * RO * e)]
        h.add(tube(curve(pts, 6), lambda u: 0.17 - 0.12 * u, 8), "bark", bark)
    home.trim(m, lambda p: (np.hypot(p[:, 0], p[:, 1] - 1.06) < 1.05) & (p[:, 2] < 2.0), before)            # the model looks to -z
    den = h.sub(C0)
    shops.ring_wall(den, RM, RO - 0.35, -1.0, 2.1, [(0, 0.68 / RM, 2.1)])
    q = np.linspace(0, TAU, 25)
    for prof in (((RO - 0.02, -0.6), (RO - 0.25, 1.0), (RM + 0.2, 2.3), (1.7, 3.12), (0.8, 3.3), (0.02, 3.35)), ((RM, 2.1), (2.1, 2.55), (1.2, 2.85), (0.02, 3.0))):
        part = sheet(np.stack([shops.rim(a_, b_, q) for a_, b_ in prof]), lambda p: p)
        if prof[0][1] < 0:                          # nothing across the passage
            t = part.pos[part.idx].mean(1)
            part.idx = part.idx[~((abs(t[:, 0]) < 0.8) & (t[:, 2] > 0) & (t[:, 1] < 2.3))]
        solid(den, part, both=True)
    den.post((0, -1.0, 0), RM + 0.1, F + 1.0)
    w = den.sub((2.86 * np.sin(1.98), 1.42, 2.86 * np.cos(1.98)), 1.98)
    w.add(cylinder(0.46, 0.6, 24).rot_x(PI / 2).move(0, 0, -0.28), "wood", dapple(K.board, 0.2, 0.4))
    w.add(cylinder(0.36, 0.02, 24).rot_x(PI / 2).move(0, 0, 0.33), "paper", K.paper, glow=0.6)
    w.add(tube([V(np.cos(k) * 0.40, np.sin(k) * 0.40, 0.34) for k in np.linspace(0, TAU, 25)[:-1]], 0.07, 7, closed=True), "wood", tone(rng, K.board))
    for k in (0, PI / 2):
        w.add(box(0.74, 0.03, 0.03).rot_z(k).move(0, 0, 0.35), "wood", K.timber)
    heap(w, loaf(1.15, 0.5, 0.2, 9, 14).move(0, 0.42, 0.12))
    w.lamp("window", (0, 0.1, 0.9), energy=0.5, reach=4.0)
    c = den.sub((1.92 * np.sin(2.42), 0, 1.92 * np.cos(2.42)))
    c.add(tube([(0, 2.2, 0), (0, 3.3, 0), (0.05, 3.75, 0.02)], 0.09, 9), "metal", K.iron, wear=0.8)
    c.add(lathe([(0.0, 0.14), (0.18, 0.0), (0.19, 0.02), (0, 0.18)], 12).move(0.05, 3.80, 0.02), "metal", K.iron, wear=0.8)
    far = lambda p: (p[:, 0] ** 2 + (p[:, 2] + C0[2]) ** 2) / (RM + 0.04) ** 2
    home.trim(m, lambda p: (far(p) < 1) & (p[:, 1] > F - 0.1) & (p[:, 1] < 2.12 + 0.93 * np.sqrt(np.clip(1 - far(p), 0, 1))), {"clockmoon_snow": len(m.bins["clockmoon_snow"])})
    shops.fox_den(H, C0, RM, F, (1.0, 1.06, 1.58))
    return H.save(rays=32)


def wares(s, rng):
    """on the counter: a pair of scales, a row of small jars, a bell"""
    b = s.sub((-0.22, 1.225, 0.36))
    b.add(lathe([(0, 0), (0.07, 0), (0.06, 0.02), (0.012, 0.04), (0.010, 0.30), (0, 0.32)], 12, 0.6), "metal", K.brass, wear=0.3)
    b.add(rod((-0.16, 0.285, 0), (0.16, 0.315, 0), 0.007, 5), "metal", K.brass, wear=0.3)
    for k in (-1, 1):
        y = 0.30 + 0.015 * k
        b.add(lathe([(0, y - 0.21), (0.05, y - 0.205), (0.068, y - 0.185)], 12, 2).move(k * 0.16, 0, 0), "metal", K.brass, wear=0.3)
        for a in (0, 2.1, 4.2):
            b.add(rod((k * 0.16, y, 0), (k * 0.16 + np.cos(a) * 0.066, y - 0.185, np.sin(a) * 0.066), 0.0025, 3), "metal", K.brass)
    b.add(sphere(0.032, 9, 6).scale(1, 0.85, 1).move(-0.16, 0.115, 0), "paint", K.persimmon * 0.8, wear=0.4)
    for i in range(3):
        jar(s.sub((0.14 + 0.13 * i, 1.225, 0.40 - 0.05 * (i % 2))), 0.052, 0.13 + 0.02 * (i % 2), (K.sky, hexcol(0x6B7F6A), hexcol(0x8C6B50))[i])


def odd_things(s, rng):
    """what a fox thinks will sell"""
    y0, y1, y2 = 0.4425, 0.9425, 1.4425
    # a glass float from a far sea, a cog, an umbrella handle, a jar of buttons, a shell, books, a tiny house, a clock that is right twice a day
    s.add(sphere(0.11, 18, 11).move(-0.33, y2 + 0.11, 0.18), "paint", hexcol(0x4F8478), wear=0.05)
    for k in range(3):
        s.add(tube([V(np.cos(a) * 0.113, np.sin(a) * 0.113, 0) for a in np.linspace(0, TAU, 15)[:-1]], 0.006, 4, closed=True).rot_y(k * PI / 3).move(-0.33, y2 + 0.11, 0.18), "rope", C.cord)
    cog(s.sub((-0.05, y2 + 0.13, 0.12), 0.1), 13, 0.018, 0.03, 5, color=K.brass, stand=True, seed=3)
    b = s.sub((0.25, y2, 0.18), -0.2)
    b.add(box(0.22, 0.26, 0.14, 0.013).move(0, 0.13, 0), "wood", K.board)
    small = Model("face")
    dial(At(small), 0.08, 715.0, 0.1)
    for kind, ps in small.bins.items():
        for p, col, aux, _ in ps:
            b.add(p.scale(1, 1, 0.3).move(0, 0.15, 0.072), kind, col, glow=aux[:, 1], wear=aux[:, 0])
    x = -0.45
    for i in range(7):
        w, hh = rng.uniform(0.035, 0.06), rng.uniform(0.20, 0.29)
        s.add(box(w, hh, 0.17).rot_z(-0.12 if i == 6 else 0).move(x + w / 2 + (0.02 if i == 6 else 0), y1 + hh / 2, 0.17), "paint", (K.indigo, K.sky, K.linen, hexcol(0x6B7F6A), hexcol(0x8C6B50))[i % 5], wear=0.7)
        x += w + 0.004
    jar(s.sub((0.10, y1, 0.18)), 0.075, 0.18, K.sky)
    s.add(lathe([(0, 0), (0.07, 0), (0.085, 0.03), (0.085, 0.13), (0.055, 0.17), (0.06, 0.19), (0, 0.19)], 14, 0.7).move(0.32, y1, 0.18), "paint", hexcol(0x9C8F72), wear=0.3)
    crate(s.sub((-0.24, y0, 0.18)), 0.40, 0.22, 0.26, rng=rng)
    for i in range(7):
        s.add(pebble(0.055, i + 60, (1, 0.9, 1)).move(-0.36 + 0.12 * (i % 3) + 0.03 * (i // 3), y0 + 0.2 + 0.045 * (i // 3), 0.14 + 0.07 * (i % 2)), "paint", tone(rng, (hexcol(0x8C5B3A), hexcol(0x71805A))[i % 2], 0.2), wear=0.6)
    s.add(tube([(0.12, y0 + 0.03, 0.06), (0.44, y0 + 0.03, 0.26)], 0.028, 8), "paper", hexcol(0xDDD2B4))
    s.add(tube([(0.16, y0 + 0.03, 0.24), (0.46, y0 + 0.03, 0.10)], 0.026, 8), "paper", hexcol(0xCFC4A8))
    s.add(tube([(0.18, y0 + 0.08, 0.10), (0.42, y0 + 0.08, 0.20)], 0.027, 8), "paper", hexcol(0xE3DAC0))


def spring_bath():
    """a round of stones for a hot spring, 4 m across: y 0 is the surface of the water, the floor lies 0.62 below. The spout comes from the back,
    a flat stone under water to sit on, a step to get in from the front"""
    m, rng, h = build("spring_bath", 182)
    wet = lambda q: blend(np.tile(K.dark_stone * 0.9, (len(q), 1)), K.stone, ease(0.02, 0.22, q[:, 1] + 0.05 * cloud(q, 3, 4)))
    n = 19
    for i in range(n):
        a = i * TAU / n + rng.uniform(-0.05, 0.05)
        low = abs((a + PI) % TAU - PI) < 0.42              # where one steps in
        size = V(rng.uniform(0.36, 0.52), rng.uniform(0.42, 0.62), rng.uniform(0.34, 0.46)) * (V(1, 0.72, 1) if low else 1)
        q = stone(size, 300 + i, 2, 1.0).rot_y(a).move(np.sin(a) * 1.92, (-0.32 if low else -0.20) + rng.uniform(-0.05, 0.05), np.cos(a) * 1.92)
        h.add(q, "stone", wet, wear=0.0)
        if not low and rng.uniform() < 0.75:
            heap(h, loaf(size[0] * 1.5, size[2] * 1.4, rng.uniform(0.12, 0.24), i, 14, 2.3).rot_y(a).move(np.sin(a) * 2.0, q.pos[:, 1].max() - 0.06, np.cos(a) * 2.0))
        h.hull([(np.sin(a + b) * r, y, np.cos(a + b) * r) for b in (-0.17, 0.17) for r in (1.58, 2.3) for y in (-1.5, q.pos[:, 1].max() - 0.06)])
    for i in range(11):   # smaller ones between them, outside
        a = rng.uniform(0.5, TAU - 0.5)
        h.add(stone((0.24, 0.24, 0.22), 340 + i, 1).move(np.sin(a) * 2.42, -0.08, np.cos(a) * 2.42), "stone", wet)
    h.add(lathe([(1.9, -0.62), (0, -0.64)], 28), "stone", K.dark_stone * 0.8, wear=0.8)
    h.solid((0, -0.92, 0), (3.6, 0.6, 3.6))
    s = h.sub((-0.75, 0, -0.95), 0.62)
    s.add(worn(box(1.15, 0.3, 0.6, 0.06, div=(3, 1, 2)), 0.03, 2, 4).move(0, -0.45, 0), "stone", wet)
    s.solid((0, -0.46, 0), (1.15, 0.32, 0.6))
    # the step outside, a board to leave clothes on, a bucket, a folded towel
    h.add(worn(box(1.3, 0.3, 0.7, 0.06, div=(3, 1, 2)), 0.03, 2, 7).move(0, 0.0, 2.55), "stone", dapple(K.stone, 0.2, 0.5))
    h.solid((0, 0.0, 2.55), (1.3, 0.3, 0.7))
    b = h.sub((2.55, 0, 1.05), 1.15)
    for z in (-0.13, 0.0, 0.13):
        b.add(box(1.1, 0.045, 0.12, 0.0).move(0, 0.42, z), "wood", tone(rng, K.grey))
    for x in (-0.4, 0.4):
        b.add(box(0.08, 0.7, 0.34).move(x, 0.07, 0), "wood", tone(rng, K.board))
    b.solid((0, 0.2, 0), (1.1, 0.5, 0.4))
    for i in range(3):
        b.add(kit_box(0.30, 0.045, 0.22, 0.02, 2).move(-0.28, 0.465 + 0.043 * i, 0.01 * i), "cloth", (K.linen, K.sky, K.linen)[i])
    bucket(b.sub((0.24, 0.445, 0)), 0.13, 0.19, K.pale)
    # bamboo: a pipe on two crossed poles, and the water that runs from it
    p = h.sub((0.55, 0, -1.95), -0.28)
    top, end = V(0, 1.08, -1.0), V(0, 0.86, 0.62)
    p.add(rod(top, end, 0.062, 10), "wood", K.bamboo)
    p.add(cylinder(0.050, 0.012, 12).rot_x(PI / 2).at(end + V(0, 0, -0.004)), "wood", K.dark * 2)
    for t in (0.05, 0.42, 0.80):
        q = top + (end - top) * t
        p.add(rod(q, q + norm(end - top) * 0.025, 0.069, 10), "wood", K.bamboo * 0.75)
    for z in (-0.75, 0.05):
        y = 1.08 - 0.136 * (z + 1.0)
        for k in (-1, 1):
            p.add(rod((k * 0.42, -0.6, z), (-k * 0.10, y + 0.16, z), 0.034, 7), "wood", tone(rng, K.bamboo, 0.15))
        p.add(lash((0, y - 0.06, z), (0, 0, 1), 0.07, 3, 0.012, 10), "rope", C.cord)
    heap(p, tube([top + V(0, 0.07, 0.05), (top + end) / 2 + V(0, 0.075, 0), end + V(0, 0.06, -0.12)], [0.03, 0.055, 0.02], 8, oval=(0.7, 1.1)))
    fall = np.array([end + V(0, -0.02, 0.0), end + V(0, -0.05, 0.07), end + V(0, -0.22, 0.14), end + V(0, -0.50, 0.19), V(0, -0.02, end[2] + 0.225)])
    p.add(tube(curve(fall, 4), lambda u: 0.036 - 0.010 * u, 8, caps=False), "glass", hexcol(0xCFE0E6), wear=0.55)
    p.solid((0, 0.5, -0.35), (0.35, 1.0, 1.3))
    lamp_at(h.sub((-2.0, 1.62, -1.35)), 0.15, 0.34, 1.2)
    h.add(tube([(-2.35, -0.5, -1.6), (-2.33, 1.4, -1.58), (-2.2, 1.66, -1.48), (-1.98, 1.64, -1.34)], 0.035, 7), "wood", K.board)
    h.mark("seat", (-0.75 + 0.05, -0.29, -0.95 + 0.06), 0.62)
    h.mark("water", (0, 0, 0))
    h.mark("spout", p_point(h, 0.55, -1.95, -0.28, (0, 0.0, end[2] + 0.22)))
    m.save(rays=36)


def p_point(h, x, z, yaw, p):
    """a point of a frame inside h, in h's own measures"""
    return At(None, (x, 0, z), yaw).point(p)


def cocoon():
    """3 m of wound silk that hangs from its origin; a light in it swells and fades"""
    m = Model("cocoon")
    f, rng = At(m), np.random.default_rng(183)
    H, TOP = 2.55, -0.45
    prof = lambda t: 0.62 * np.sin(np.clip(0.03 + 0.95 * t, 0, 1) ** 0.86 * PI) ** 0.62
    n, k = 64, 72
    a, t = np.meshgrid(np.linspace(0, TAU, k + 1), np.linspace(0, 1, n))
    r = prof(t)
    wind = sum(w * np.sin(f1 * a * s + t * q) for f1, s, q, w in ((1, 1, 60, 0.012), (1, -1, 74, 0.012), (2, 1, 47, 0.008), (2, -1, 95, 0.006)))
    lump = 0.05 * np.sin(a * 2 + 1 + t * 2) * np.sin(t * PI) + 0.03 * np.sin(a * 3 - t * 5)
    r = r * (1 + lump) + wind * (0.3 + 0.7 * np.sin(t * PI))
    P = np.stack([np.cos(a) * r + 0.05 * np.sin(t * 4), TOP - H * t, np.sin(a) * r], -1)
    p = smooth_normals(sheet(P, lambda q: q * [1, 0, 1], np.stack([a * 0.62 + t * 3, t * H + a * 0.05], -1)))
    silk, warm = hexcol(0xD9D8D0), hexcol(0xBFC9D6)
    f.add(p, "clockmoon_silk", lambda q: blend(np.tile(silk, (len(q), 1)), warm, ease(0.0, 0.7, cloud(q, 2.0, 4))), glow=lambda q: 0.35 + 0.5 * np.exp(-((q[:, 1] + 1.75) / 0.75) ** 2))
    # single threads laid round it, loose at the ends
    for i in range(34):
        s = rng.choice([-1, 1])
        t0, l, a0, tilt = rng.uniform(0.04, 0.8), rng.uniform(2.5, 8.0), rng.uniform(0, TAU), rng.uniform(0.02, 0.09)
        u = np.linspace(0, 1, int(l * 5))
        tt = np.clip(t0 + tilt * u * l + 0.012 * np.sin(u * 20), 0.01, 0.985)
        aa = a0 + s * u * l
        lum = 0.05 * np.sin(aa * 2 + 1 + tt * 2) * np.sin(tt * PI) + 0.03 * np.sin(aa * 3 - tt * 5)
        rr = prof(tt) * (1 + lum) + 0.022 + 0.05 * np.clip(u - 0.93, 0, 1) * 6
        f.add(tube(np.stack([np.cos(aa) * rr + 0.05 * np.sin(tt * 4), TOP - H * tt, np.sin(aa) * rr], 1), 0.0065, 4), "clockmoon_silk", hexcol(0xE6E4DA), glow=0.3, phase=rng.uniform())
    # what it hangs by: many threads that run together, and a few that hold it to the twigs
    for i in range(9):
        b = i * TAU / 9
        f.add(tube(curve([(np.cos(b) * 0.10, 0.02, np.sin(b) * 0.10), (np.cos(b + 0.6) * 0.045, -0.20, np.sin(b + 0.6) * 0.045), (np.cos(b + 1.2) * 0.13, -0.52, np.sin(b + 1.2) * 0.13)], 4), 0.016, 5), "clockmoon_silk", silk, glow=0.25)
    for b in (0.4, 2.5, 4.4):
        f.add(tube(curve([(np.cos(b) * 0.85, 0.12, np.sin(b) * 0.85), (np.cos(b) * 0.5, -0.32, np.sin(b) * 0.5), (np.cos(b) * 0.36, -0.75, np.sin(b) * 0.36)], 4), 0.007, 4), "clockmoon_silk", silk, glow=0.2)
    heap(f, lathe([(0.02, -0.50), (0.20, -0.56), (0.31, -0.66), (0.24, -0.58), (0.12, -0.46), (0.03, -0.40), (0, -0.40)][:], 18, 2).move(0.02, 0.02, 0))
    m.lamp("always", (0, -1.75, 0), (0.62, 0.78, 1.0), 0.9, 7.0)
    m.solid_cylinder((0, -2.9, 0), 0.58, 2.4)
    m.mark("heart", (0, -1.75, 0))
    m.save(rays=36, far=0.8, floor=None)


ALL = {f.__name__: f for f in (hourglass, clock_terrace, clock_house, snow_house_a, snow_house_b, snow_house_c, bell_tower, chime, chime_ice, gear_big, gear_mid, gear_wall, gear_axle, works_drum,
                               works_top, sledge, dog, dog_run, dog_head, dog_tail, rabbit_lantern, macaque, macaque_head, fox, fox_head, fox_tail, fox_shop, persimmon, spring_bath, cocoon,
                               letter_ice, snowman, stone_lantern_snow, rope_line, snow_shaker, desk_giant, desk_long, scroll_giant)}
if __name__ == "__main__":
    for k in sys.argv[1:] or ALL:
        ALL[k]()
