"""World 1: lighthouse, observatory, houses and the small things people leave beside them.

    python3 tools/bake/isles_buildings.py [name ...]      then: tools/dev.sh pack name ...

Plans are drawn in a frame of their own (see At): x to the right of someone who looks at the front, y up, z towards them.
A finished prop faces -z, stands on y = 0 and has a foundation down to DEEP."""
import sys

import numpy as np

import kit
from kit import (C, TAU, V, Model, Part, arc, curve, cylinder, extrude, hexcol, icosphere, lathe, norm, patch, rod, rot,
                 smooth_normals, sphere, tube)

DEEP = -1.5
PI = np.pi


class K:
    """colours of the isles, linear"""
    tile, tile_old, mortar, clay, thatch, straw, dry = map(hexcol, (0x7C8486, 0x6D7470, 0xCFCABC, 0x8A6F5C, 0x9A8A66, 0xB8A67A, 0x8E8468))
    timber, weathered, pale, bamboo, plank = map(hexcol, (0x6C5A4B, 0x91867A, 0xB0A592, 0xAFA06C, 0x7A6D60))
    lime, plaster, foot, coping, moss = map(hexcol, (0xE4E1D6, 0xDDD7C6, 0x8D8A80, 0xA5A298, 0x66703F))
    paper, linen, blue, sky, ochre, net = map(hexcol, (0xE9DEC2, 0xD9D3C2, 0x35506F, 0x7F98A8, 0xB79A5C, 0x5E6B62))
    copper, copper_dark, brass, bronze, iron = map(hexcol, (0x84998F, 0x60756D, 0xD0AA62, 0xB98A4E, 0x2C2F31))
    dark = V(0.012, 0.012, 0.014)


# ---------------------------------------------------------------- a frame to draw in


class At:
    """A place on a model with its own axes: x to the right of someone looking at it, y up, z towards them"""

    def __init__(self, m, p=(0, 0, 0), yaw=0.0, size=1.0):
        self.m, self.p, self.yaw, self.size = m, V(*p), yaw, size

    def point(self, p):
        c, s = np.cos(self.yaw), np.sin(self.yaw)
        x, y, z = V(*p) * self.size
        return self.p + V(c * x + s * z, y, c * z - s * x)

    def sub(self, p, yaw=0.0):
        return At(self.m, self.point(p), self.yaw + yaw, self.size)

    def add(self, part, kind, color=C.stone, **k):
        if self.size != 1.0:
            part.scale(self.size)
        return self.m.add(part.rot_y(self.yaw).at(self.p), kind, color, **k)

    def solid(self, centre, size, yaw=0.0, tilt=0.0):
        self.m.solid_box(self.point(centre), np.asarray(size) * self.size, self.yaw + yaw, tilt)

    def post(self, base, radius, height):
        self.m.solid_cylinder(self.point(base), radius * self.size, height * self.size)

    def hull(self, points):
        self.m.solid_hull([self.point(p) for p in points])

    def lamp(self, kind, at, **k):
        self.m.lamp(kind, self.point(at), **k)

    def mark(self, name, at, yaw=0.0):
        self.m.mark(name, self.point(at), self.yaw + yaw - PI)


def build(name, seed):
    """an empty model, its random numbers, and a frame whose front is the model's front (-z)"""
    m = Model(name)
    m.rng = np.random.default_rng(seed)
    return m, m.rng, At(m, yaw=PI)


def block(m, part, both=False):
    """bump into this part without drawing it. The physics engine wants its triangles clockwise"""
    t = part.pos[part.idx]
    m.shapes.append({"type": "mesh", "tri": np.concatenate([t[:, ::-1], t] if both else [t[:, ::-1]]).reshape(-1, 3)})


def age(m, amount=0.02, seed=0.0):
    """nothing built by hand is quite straight: everything leans and swells a little, all together"""
    def fn(p):
        k = amount * np.clip(p[:, 1:2] / 1.5, 0, 1)
        a, b, c = p.T
        d = np.stack([np.sin(a * 0.9 + b * 1.3 + seed) + 0.6 * np.sin(c * 1.7 + b * 0.7 + seed * 2), 0.7 * np.sin(a * 1.1 + c * 0.8 + seed * 3),
                      np.sin(c * 0.8 + b * 1.1 + seed * 5) + 0.6 * np.sin(a * 1.6 + b * 0.8 + seed)], 1)
        return p + d * k
    for ps in m.bins.values():
        for p, *_ in ps:
            p.bend(fn)
    return m


# ---------------------------------------------------------------- shapes the kit does not have


def box(w, h, d, r=0.0, **k):
    """the kit's box, but edges too fine to be seen are left sharp: a house has hundreds of them"""
    return kit.box(w, h, d, r if r > 0.012 else 0.0, **k)


def tone(rng, color, by=0.12):
    return np.asarray(color) * (1 + rng.uniform(-by, by))


def dapple(color, by=0.18, size=1.4, seed=0.0, other=None):
    """a colour that wanders: weather, damp, hands"""
    def fn(p):
        a, b, c = (p / size).T
        n = (np.sin(a * 2.1 + seed) * np.sin(b * 1.7 + c * 0.6 + seed * 2) + np.sin(c * 2.3 + a * 0.8 + seed * 3) * np.sin(b * 2.9 + seed)) * 0.5
        if other is None:
            return np.asarray(color) * (1 + by * n)[:, None]
        k = np.clip(n * 0.9 + 0.1, 0, 1)[:, None] * by * 2
        return np.asarray(color) * (1 - k) + np.asarray(other) * k
    return fn


def face_out(p):
    """triangles turned to the side their normals look to"""
    a, b, c = (p.pos[p.idx[:, k]] for k in range(3))
    bad = (np.cross(b - a, c - a) * p.nrm[p.idx].sum(1)).sum(1) < 0
    p.idx[bad] = p.idx[bad][:, [0, 2, 1]]
    return p


def sheet(P, toward, uv=None):
    """a surface through a grid of points (rows x columns x 3). toward: the side it faces, a direction or a function of positions"""
    P = np.asarray(P, float)
    nv, nu = P.shape[:2]
    n = norm(np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0)))
    want = toward(P.reshape(-1, 3)).reshape(P.shape) if callable(toward) else np.broadcast_to(np.asarray(toward, float), P.shape)
    if (n * want).sum() < 0:
        n = -n
    if uv is None:
        du = np.concatenate([np.zeros((nv, 1)), np.cumsum(np.linalg.norm(np.diff(P, axis=1), axis=2), 1)], 1)
        dv = np.concatenate([np.zeros((1, nu)), np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=2), 0)], 0)
        uv = np.stack([du, dv], -1)
    i, j = np.meshgrid(np.arange(nu - 1), np.arange(nv - 1))
    k = (j * nu + i).ravel()
    idx = np.concatenate([np.stack([k, k + 1, k + nu + 1], 1), np.stack([k, k + nu + 1, k + nu], 1)])
    return face_out(Part(P, n, uv, idx))


def _frames(path, up):
    P = np.asarray(path, float)
    T = norm(np.gradient(P, axis=0)) if len(P) > 2 else norm(np.tile(P[1] - P[0], (2, 1)))
    U = np.broadcast_to(np.asarray(up, float), P.shape)
    N = norm(U - T * (U * T).sum(1, keepdims=True))
    along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    return P, T, N, np.cross(T, N), along


def beam(path, w, h, up=(0, 1, 0), ends=True, shift=0.0):
    """a squared timber along a path. w across, h along `up`"""
    P, T, N, S, along = _frames(path, up)
    c = [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)]
    out = Part()
    v0 = shift
    for k in range(4):
        a, b = c[k], c[(k + 1) % 4]
        q = np.stack([P + S * a[0] + N * a[1], P + S * b[0] + N * b[1]], 1)
        m = V(a[0] + b[0], a[1] + b[1])
        n = norm(S * m[0] + N * m[1])
        l = np.hypot(b[0] - a[0], b[1] - a[1])
        uv = np.stack([np.repeat((along + shift)[:, None], 2, 1), np.tile([v0, v0 + l], (len(P), 1))], -1)
        v0 += l
        out.merge(sheet(q, n[:, None].repeat(2, 1), uv))
    if ends:
        for i, s in ((0, -1), (-1, 1)):
            q = np.array([[P[i] + S[i] * c[0][0] + N[i] * c[0][1], P[i] + S[i] * c[1][0] + N[i] * c[1][1]],
                          [P[i] + S[i] * c[3][0] + N[i] * c[3][1], P[i] + S[i] * c[2][0] + N[i] * c[2][1]]])
            out.merge(sheet(q, T[i] * s, np.array([[[0, 0], [0, w]], [[0.1, 0], [0.1, w]]])))
    return out


def roll(path, r, up, seg=5, cap=True, row=0):
    """a line of half-round tiles"""
    P, T, N, S, along = _frames(path, up)
    a = np.linspace(-1.5, 1.5, seg)
    n = N[:, None] * np.cos(a)[None, :, None] + S[:, None] * np.sin(a)[None, :, None]
    q = P[:, None] + n * r
    uv = np.stack([np.repeat(along[:, None], seg, 1), np.broadcast_to((row + 0.5 + a * 0.02) * 0.21, (len(P), seg))], -1)
    out = sheet(q, n, uv)
    out.nrm = n.reshape(-1, 3)
    if cap:
        e = np.vstack([P[-1:], q[-1]])
        idx = [(0, i, i + 1) for i in range(1, seg)]
        out.merge(face_out(Part(e, np.tile(T[-1], (len(e), 1)), np.full((len(e), 2), 0.105) + e[:, :2] * 0.05, idx)))
    return out


def pebble(r, seed, squash=(1, 0.6, 1), level=1):
    p = icosphere(level)
    rng = np.random.default_rng(seed)
    a, b = rng.uniform(0, 9, 3), rng.normal(size=(3, 3))
    p.pos = p.pos * (1 + 0.16 * np.sin(p.pos @ b * 1.4 + a).sum(1, keepdims=True) / 1.7) * r * squash
    return smooth_normals(p)


def rubble(rng, w, h, size=0.34, color=K.foot, proud=0.05):
    """a face of rough stones, w by h, from (0, 0) up, looking to +z: one part and its colours"""
    out, cols = Part(), []
    rows = max(1, round(h / size))
    edge = np.concatenate([[0], np.sort(np.linspace(0, h, rows + 1)[1:-1] + rng.uniform(-0.05, 0.05, rows - 1)), [h]])
    for y0, y1 in zip(edge[:-1], edge[1:]):
        x = 0.0
        while x < w - 0.01:
            l = min(size * rng.uniform(0.8, 2.0), w - x)
            if w - x - l < size * 0.5:
                l = w - x
            p = box(l + 0.02, y1 - y0 + 0.02, 0.2, r=0.055, skip="-z+x-x+y-y")
            p.pos += rng.uniform(-0.016, 0.016, p.pos.shape)
            p.pos[:, 2] += p.pos[:, 0] * rng.uniform(-0.05, 0.05) + rng.uniform(-0.02, 0.02)
            smooth_normals(p).move(x + l / 2, (y0 + y1) / 2, proud - 0.1).shift_uv(rng.uniform(0, 5), rng.uniform(0, 5))
            out.merge(p)
            cols.append(np.tile(tone(rng, color, 0.2) * (1 + V(0.05, 0, -0.06) * rng.uniform(-1, 1)), (p.count, 1)))
            x += l
    return out, np.vstack(cols)


def wrap(part, r, taper=None):
    """bend a flat thing (x along, z out) around the y axis: x = 0 stands at +z. taper: r as a function of y"""
    def fn(p):
        q = r if taper is None else taper(p[:, 1])
        a = p[:, 0] / r
        return np.stack([(q + p[:, 2]) * np.sin(a), p[:, 1], (q + p[:, 2]) * np.cos(a)], 1)
    return part.bend(fn)


def panel(xs, ys, holes=(), depth=0.12, step=0.45, bare=()):
    """a wall face to +z with square holes (x0, y0, x1, y1), and the cheeks of the holes. bare: which holes have none"""
    def lines(a, b, k):
        cuts = sorted({round(v, 4) for v in [a, b] + [h[i] for h in holes for i in (k, k + 2)] if a - 1e-4 <= v <= b + 1e-4})
        out = [cuts[0]]
        for u, v in zip(cuts[:-1], cuts[1:]):
            out += list(np.linspace(u, v, max(1, int(np.ceil((v - u) / step))) + 1)[1:])
        return np.array(out)
    X, Y = lines(*xs, 0), lines(*ys, 1)
    gx, gy = np.meshgrid(X, Y)
    pos = np.stack([gx, gy, 0 * gx], -1)
    p = sheet(pos, (0, 0, 1), np.stack([gx, gy], -1))
    c = p.pos[p.idx].mean(1)
    keep = np.ones(len(c), bool)
    for x0, y0, x1, y1 in holes:
        keep &= ~((c[:, 0] > x0) & (c[:, 0] < x1) & (c[:, 1] > y0) & (c[:, 1] < y1))
    p.idx = p.idx[keep]
    for i, (x0, y0, x1, y1) in enumerate(holes):
        if i in bare:
            continue
        for a, b, n in (((x0, y0), (x1, y0), (0, 1, 0)), ((x0, y1), (x1, y1), (0, -1, 0)), ((x0, y0), (x0, y1), (1, 0, 0)), ((x1, y0), (x1, y1), (-1, 0, 0))):
            p.merge(sheet([[(*a, 0), (*b, 0)], [(*a, -depth), (*b, -depth)]], n))
    return p


def gable(xs, y0, top, step=0.45):
    """the part of a wall under a roof: from y0 up to top(x)"""
    X = np.linspace(xs[0], xs[1], int(np.ceil((xs[1] - xs[0]) / step)) + 1)
    if xs[0] < 0 < xs[1]:
        X = np.unique(np.append(X, 0.0))
    t = np.linspace(0, 1, 4)[:, None]
    y = y0 + (np.array([max(top(x), y0) for x in X])[None] - y0) * t
    x = np.broadcast_to(X, y.shape)
    return sheet(np.stack([x, y, 0 * y], -1), (0, 0, 1), np.stack([x, y], -1))


def hang(a, b, sag, n=10):
    a, b = V(*a), V(*b)
    t = np.linspace(0, 1, n + 1)[:, None]
    return a + (b - a) * t - V(0, sag, 0) * 4 * t * (1 - t)


def bell(profile, sides=0, lift=0.0, seg=48):
    """a lathe whose rim rises gently at its corners"""
    p = lathe(profile, seg, 0.7)
    if not sides:
        return p
    rim = max(r for r, _ in profile)

    def fn(q):
        r = np.hypot(q[:, 0], q[:, 2])
        a = np.arctan2(q[:, 0], q[:, 2])
        k = np.abs(np.cos(a * sides / 2)) ** 3 * np.clip(r / rim, 0, 1) ** 4
        return np.stack([q[:, 0] * (1 + 0.05 * k), q[:, 1] + lift * k, q[:, 2] * (1 + 0.05 * k)], 1)
    return p.bend(fn)


# ---------------------------------------------------------------- roofs


class Slope:
    """One side of a roof, facing +z. x runs along the ridge, v from the ridge (0) to the eave (1).
    a, b: half length at ridge and eave. hollow: how much steeper it starts. lift: rise of the eave corners. sag: how far the middle hangs"""

    def __init__(self, a, b, run, y0, y1, hollow=0.3, lift=0.14, sag=0.06):
        self.a, self.b, self.run, self.y0, self.y1, self.hollow, self.lift, self.sag = a, b, run, y0, y1, hollow, lift, sag

    def half(self, v):
        return self.a + (self.b - self.a) * v

    def p(self, x, v, off=0.0):
        x, v = np.broadcast_arrays(np.asarray(x, float), np.asarray(v, float))
        def at(x, v):
            u = np.clip(np.abs(x) / np.maximum(self.half(v), 1e-3), 0, 1)
            y = self.y0 + (self.y1 - self.y0) * (v * (1 + self.hollow) - self.hollow * v * v)
            return np.stack([x, y + self.lift * u**3 * v * v - self.sag * (1 - u * u) * (1 if self.a > 0.3 else 0), self.run * v], -1)
        q = at(x, v)
        if off:
            e = 1e-3
            n = norm(np.cross(at(x, v + e) - at(x, v - e), at(x + e, v) - at(x - e, v)))
            q = q + n * off
        return q

    def up(self):
        return norm(V(0, self.run, self.y0 - self.y1))

    def y(self, z):
        """height of the roof over the middle, z metres from the ridge"""
        return float(self.p(0, z / self.run)[1])


def boards_under(at, s, rng, color=K.plank, rafters=0.42, off=-0.10, thick=0.09):
    """what one sees from below: boards, rafters, and the board along the eave"""
    v = np.linspace(0, 1, 5)
    u = np.linspace(-1, 1, 9)
    q = np.array([s.p(u * s.half(t), t, off) for t in v])
    x = np.array([u * s.half(t) for t in v])
    at.add(sheet(q, (0, -1, 0), np.stack([x, np.repeat(v[:, None] * s.run, 9, 1)], -1)), "wood", dapple(color, 0.15))
    e = np.linspace(-1, 1, 11) * s.b
    at.add(beam(s.p(e, 1.0, off * 0.5 - 0.005), 0.035, thick + 0.04, s.up()), "wood", tone(rng, color, 0.1))
    if rafters:
        n = int(2 * s.b / rafters)
        for i in range(n):
            x = -s.b + (i + 0.5) * 2 * s.b / n
            v0 = max(0.45, (abs(x) - s.a) / max(s.b - s.a, 1e-6) + 0.03 if s.b > s.a else 0)
            if v0 < 0.9:
                at.add(beam(s.p(x, np.linspace(v0, 0.975, 3), off - 0.045), 0.06, 0.09, s.up(), shift=rng.uniform(0, 4)), "wood", tone(rng, color, 0.15))


def tiled(at, s, rng, color=K.tile, pitch=0.32, seg=6):
    """clay tiles: a rippled bed and lines of half-round tiles down to the eave"""
    u = np.linspace(-1, 1, 17)
    v = np.linspace(0, 1, seg + 1)
    x = np.array([u * s.half(t) for t in v])
    q = np.array([s.p(x[i], v[i]) for i in range(len(v))])
    down = np.hypot(s.run, s.y0 - s.y1)
    at.add(sheet(q, (0, 1, 0.3), np.stack([np.repeat(v[:, None] * down, 17, 1), x * 0.21 / pitch * 2], -1)), "tile", dapple(color * 0.8, 0.2, 1.7, rng.uniform(0, 9)))
    lip = np.stack([s.p(u * s.b, 1.0), s.p(u * s.b, 1.0, -0.06)])
    at.add(sheet(lip, (0, 0, 1)), "tile", color * 0.55)
    n = int(round(2 * s.b / pitch))
    for i in range(n + 1):
        x = np.clip(-s.b + i * 2 * s.b / n, -s.b + 0.05, s.b - 0.05)
        v0 = (abs(x) - s.a) / (s.b - s.a) + 0.02 if s.b > s.a + 0.05 and abs(x) > s.a else 0.0
        if v0 > 0.93:
            continue
        k = max(2, int(round((1 - v0) * seg)) + 1)
        line = s.p(x + 0.01 * rng.normal(), np.linspace(v0, 1.0, k))
        line[-1] += norm(line[-1] - line[-2]) * rng.uniform(0.02, 0.05)
        at.add(roll(line, 0.075, s.up(), row=i), "tile", tone(rng, color, 0.16))


def ridge(at, path, rng, w=0.2, h=0.2, color=K.tile, ends=True, curl=0.0):
    """white mortar under a line of round tiles, with a block at each end"""
    P = base = np.asarray(path, float)
    if curl:
        t = np.abs(np.linspace(-1, 1, len(P)))[:, None]
        P = base + V(0, curl, 0) * t**4
        _, _, _, S, _ = _frames(base, (0, 1, 0))
        for k in (-1, 1):
            at.add(sheet(np.stack([base + S * k * w * 0.5 - V(0, 0.08, 0), P + S * k * w * 0.42]), S.mean(0) * k), "plaster", K.mortar)
        for i, o in ((0, 1), (-1, -2)):
            q = [[base[i] + S[i] * k * w * 0.5 - V(0, 0.08, 0) for k in (-1, 1)], [P[i] + S[i] * k * w * 0.42 for k in (-1, 1)]]
            at.add(sheet(q, base[i] - base[o]), "plaster", K.mortar)
    at.add(beam(P + V(0, h * 0.32, 0), w, h, ends=True), "plaster", K.mortar)
    for k in (-1, 1):
        _, _, _, S, _ = _frames(P, (0, 1, 0))
        at.add(roll(P + S * k * w * 0.5 + V(0, h * 0.1, 0), 0.05, norm(S.mean(0) * k + V(0, 0.8, 0)), 4), "tile", color * 0.85)
    at.add(roll(P + V(0, h * 0.78, 0), w * 0.52, (0, 1, 0), 7, row=3), "tile", tone(rng, color, 0.1))
    if ends:
        for i, s in ((0, -1), (-1, 1)):
            d = norm((P[i] - P[-2 if i else 1]) * [1, 0, 1])
            yaw = np.arctan2(d[0], d[2])
            face = extrude([(-0.15, -0.12), (0.15, -0.12), (0.17, 0.1), (0.1, 0.26), (0, 0.32), (-0.1, 0.26), (-0.17, 0.1)], 0.09, 0.015)
            at.add(face.scale(w / 0.2, h / 0.2, 1.0).move(0, h * 0.35, -0.03).rot_y(yaw).at(P[i]), "tile", color * 0.9)


def verge(at, s, side, color=K.tile, board=K.timber):
    """the open edge of a gable roof: two lines of tiles and the bargeboard"""
    v = np.linspace(0, 1, 7)
    x = side * s.b
    at.add(roll(s.p(x - side * 0.03, v, 0.02), 0.09, s.up(), row=1), "tile", color * 0.95)
    at.add(beam(s.p(x - side * 0.02, v, -0.13), 0.05, 0.2, s.up()), "wood", board)
    at.add(sheet(np.stack([s.p(x, v, 0.0), s.p(x, v, -0.06)]), (side, 0, 0)), "tile", color * 0.55)


def roof_stones(at, s, rng, n, v=0.86):
    for i in range(n):
        x = -s.b + 0.35 + (2 * s.b - 0.7) * (i + rng.uniform(0.2, 0.8)) / n
        at.add(pebble(rng.uniform(0.11, 0.17), rng.integers(1 << 30), (1.2, 0.7, 0.9)).rot_y(rng.uniform(0, 6)).at(s.p(x, v + rng.uniform(-0.03, 0.03), 0.12)), "stone",
               tone(rng, K.foot, 0.25))


def gable_roof(at, half, run, y0, y1, rng, over=0.45, color=K.tile, hollow=0.3, lift=0.12, sag=0.07, curl=0.12, pitch=0.32, stones=0, rafters=0.42, front=None, solid=True):
    """ridge along x. half, run: of the walls; the roof reaches `over` further. y1: height over the wall.
    front: (run, height of the eave) when the front comes down further, over a porch. Returns the height of the roof at any z"""
    r = run + over
    t = run / r
    back = Slope(half + over, half + over, r, y0, y0 + (y1 - y0) / (t * (1 + hollow) - hollow * t * t), hollow, lift, sag)
    fore = Slope(back.a, back.b, front[0], y0, front[1], hollow, lift, sag) if front else back
    for f, s in ((at, fore), (at.sub((0, 0, 0), PI), back)):
        tiled(f, s, rng, color, pitch, 9 if s.run > 3.2 else 6)
        boards_under(f, s, rng, rafters=rafters)
        for k in (-1, 1):
            verge(f, s, k, color)
        if stones:
            roof_stones(f, s, rng, stones)
    b = back.b
    ridge(at, back.p(np.linspace(-b, b, 13), 0.0), rng, color=color, curl=curl)
    if solid:                  # a house with a room under it has home.under_roof() instead
        at.hull([(-b, y0, 0), (b, y0, 0), (-b, fore.y1, fore.run), (b, fore.y1, fore.run), (-b, back.y1, -r), (b, back.y1, -r)])

    def height(z):
        return fore.y(z) if z > 0 else back.y(-z)
    height.front, height.back = fore, back
    return height


def hip_roof(at, hx, hz, y0, y1, rng, over=0.45, color=K.tile, hollow=0.35, lift=0.2, sag=0.04, pitch=0.32, solid=True):
    """four sides; the ridge runs along x (hx >= hz). Returns the front slope and the side slope. solid=False: one bumps into its skin only, there is a room under it"""
    a, r = hx - hz, hz + over
    t = hz / r
    e = y0 + (y1 - y0) / (t * (1 + hollow) - hollow * t * t)
    long, short = Slope(a, a + r, r, y0, e, hollow, lift, sag), Slope(0.0, r, r, y0, e, hollow, lift, 0.0)
    for f, s in ((at, long), (at.sub((0, 0, 0), PI), long), (at.sub((a, 0, 0), PI / 2), short), (at.sub((-a, 0, 0), -PI / 2), short)):
        tiled(f, s, rng, color, pitch)
        boards_under(f, s, rng)
    v = np.linspace(0.0, 1.0, 9)
    for sx in (-1, 1):
        for sz in (-1, 1):
            line = long.p(long.half(v), v) * [sx, 1, sz]
            line[-1] += V(sx, 0.35, sz) * 0.07
            ridge(at, line, rng, 0.15, 0.14, color, ends=False)
            at.add(box(0.2, 0.22, 0.2, 0.03).move(0, 0.1, 0).rot_y(PI / 4).at(line[-1]), "tile", color * 0.9)
    if a > 0.1:
        ridge(at, long.p(np.linspace(-a, a, 9), 0.0), rng, 0.24, 0.24, color, curl=0.08)
    if solid:
        at.hull([(-a - 0.05, y0, 0), (a + 0.05, y0, 0)] + [(x * (a + r), e, z * r) for x in (-1, 1) for z in (-1, 1)])
    else:
        for f, s in ((at, long), (at.sub((0, 0, 0), PI), long), (at.sub((a, 0, 0), PI / 2), short), (at.sub((-a, 0, 0), -PI / 2), short)):
            block(at.m, sheet([s.p(np.linspace(-1, 1, 7) * s.half(w), w, -0.1) for w in np.linspace(0, 1, 7)], (0, -1, 0)).rot_y(f.yaw).at(f.p), both=True)
    return long, short


def thatched(at, hx, hz, y0, y1, rng, over=0.6, thick=0.36, a=None, color=K.thatch, seed=0.0, solid=True):
    """a thick straw hat with round corners. The ridge runs along x"""
    a = hx - hz * 0.55 if a is None else a
    ex, ez = hx + over, hz + over
    slope = (y0 - y1) / hz
    ye = y1 - slope * over * 0.8
    n = 88
    levels = [(c / 4 + v, l) for c in range(4) for v, l in ((0.0, 0.0), (0.13, 0.6), (0.246, 1.0))] + [(1.0, 1.0)]
    t = np.linspace(0, TAU, n + 1)
    c, s = np.cos(t), np.sin(t)
    q = 5.0
    k = (np.abs(c) ** q + np.abs(s) ** q) ** (-1 / q)
    rim = np.stack([c * k * ex, s * k * ez], 1)
    top = np.stack([np.clip(rim[:, 0], -a, a), 0.10 * np.sign(s) * np.minimum(1, np.abs(s) * 8)], 1)
    rough = 0.05 * np.sin(t * 23 + seed) + 0.04 * np.sin(t * 41 + seed * 2) + 0.03 * np.sin(t * 9 + seed)
    rough[-1] = rough[0]
    P, col = [], []
    for v, lay in levels:
        bulge = 0.16 * np.sin(v * PI) - 0.05 * v
        xz = top + (rim - top) * v
        y = y0 + (ye - y0) * v + bulge + 0.075 * lay + rough * (0.25 * v + 0.5 * lay * (v > 0.2)) - 0.10 * (1 - (xz[:, 0] / ex) ** 2) * (1 - v)
        P.append(np.stack([xz[:, 0], y, xz[:, 1]], 1))
        col.append(v)
    crown = np.stack(P)
    grain = np.stack([np.repeat((np.array(col) * np.hypot(hz, y0 - ye))[:, None], n + 1, 1) * 0.8, np.broadcast_to(t * 6.0, (len(levels), n + 1))], -1)
    at.add(sheet(crown, (0, 1, 0), grain), "wood", dapple(color, 0.32, 1.3, seed, K.moss * 0.8))
    lip = [crown[-1]]
    for f, d in ((0.985, 0.5), (0.95, 0.95)):
        lip.append(crown[-1] * [f, 1, f] - V(0, thick * d, 0) - np.stack([0 * t, rough * 0.8, 0 * t], 1))
    at.add(sheet(np.stack(lip), lambda p: p * [1, 0, 1], np.stack([np.repeat(np.array([0, 0.2, 0.4])[:, None], n + 1, 1), np.broadcast_to(t * 9.0, (3, n + 1))], -1)), "wood",
           K.straw * 0.85)
    inner = lip[-1] * [0.80, 1, 0.80] + V(0, slope * over * 0.35, 0)
    at.add(sheet(np.stack([lip[-1], inner]), (0, -1, 0)), "wood", K.thatch * 0.45)
    # the ridge: a dark roll of bark held down by crossed poles
    x = np.linspace(-a - 0.25, a + 0.25, 11)
    yr = lambda x: y0 + 0.05 - 0.10 * (1 - (x / ex) ** 2)
    at.add(tube(np.stack([x, yr(x), 0 * x], 1), lambda u: 0.24 + 0.03 * np.cos(u * 40), 10, oval=(0.75, 1.15)), "wood", K.thatch * 0.42)
    m = max(3, int(a * 2 / 0.75))
    for i in range(m + 1):
        xx = -a + 2 * a * i / m
        for k in (-1, 1):
            at.add(rod((xx + 0.05 * k, yr(xx) + 0.50, -0.34 * k), (xx - 0.03 * k, yr(xx) - 0.28, 0.62 * k), 0.035, 6), "wood", tone(rng, K.weathered, 0.2))
        at.add(lathe([(0.075, -0.06), (0.09, 0), (0.075, 0.06)], 8).rot_x(PI / 2).move(xx, yr(xx) + 0.24, 0), "rope", C.tarred)
    for z in (-0.33, 0.33):
        at.add(tube(np.stack([x, yr(x) + 0.05, 0 * x + z], 1), 0.03, 6), "wood", K.bamboo)
    if not solid:                  # a house with a room under it: straw_within() keeps heads out of the thatch, this whoever lands on it
        block(at.m, sheet(crown[::3], (0, 1, 0)).rot_y(at.yaw).at(at.p), both=True)
        return
    at.hull([(-a, y0, 0), (a, y0, 0)] + [(sx * ex * f, ye - thick * 0.5, sz * ez * g) for sx in (-1, 1) for sz in (-1, 1) for f, g in ((1, 0.8), (0.85, 1))])


# ---------------------------------------------------------------- walls, windows, doors


def shutter(s, x, y, w, h, rng, color):
    n = max(2, int(round(w / 0.14)))
    for i in range(n):
        s.add(box(w / n - 0.008, h, 0.028, 0.004).shift_uv(rng.uniform(0, 5), i * 0.3).move(x - w / 2 + (i + 0.5) * w / n, y + h / 2, 0.045), "wood", tone(rng, color, 0.14))
    for k in (0.18, 0.82):
        s.add(box(w * 0.94, 0.06, 0.025).move(x, y + h * k, 0.072), "wood", tone(rng, color * 0.8, 0.1))


def window(s, x, y, w, h, rng, style="paper", glow=0.17, color=K.timber, flap=None, light=0.0):
    """paper over thin bars, sunk in the wall. flap: 'side' for a pair of shutters, 'top' for one propped open with a stick"""
    xs = np.linspace(x - w / 2, x + w / 2, 2 if w < 1.6 else round(w / 0.4) + 1)          # a wide one bends with its bars, or they come through it
    s.add(sheet([[(q, y + v, -0.07) for q in xs] for v in ((0, h) if w < 1.6 else (0, h / 2, h))], (0, 0, 1)), "paper", K.paper, glow=glow, phase=rng.uniform())
    for dx in (-1, 1):
        s.add(box(0.075, h + 0.15, 0.11, 0.01).move(x + dx * (w / 2 + 0.02), y + h / 2, -0.005), "wood", tone(rng, color))
    for dy, d in ((0, 0.16), (1, 0.11)):
        s.add(box(w + 0.24, 0.075, d, 0.01).move(x, y + dy * h + (dy - 0.5) * 0.04, d / 2 - 0.06), "wood", tone(rng, color))
    if style == "paper":
        nx, ny = max(2, round(w / 0.22)), max(2, round(h / 0.26))
        bars = [(x - w / 2 + w * i / nx, 0) for i in range(1, nx)] + [(y + h * i / ny, 1) for i in range(1, ny)]
    else:
        nx = max(3, round(w / 0.11))
        bars = [(x - w / 2 + w * i / nx, 0) for i in range(1, nx)] + [(y + h * 0.5, 1)]
    t = 0.02 if style == "paper" else 0.034
    for b, flat in bars:
        s.add(box(w, t, 0.025).move(x, b, -0.055) if flat else box(t, h, 0.03 if style == "paper" else 0.05).move(b, y + h / 2, -0.05), "wood", color * 0.8)
    if flap == "side":
        for k in (-1, 1):
            shutter(s, x + k * (w * 0.75 + 0.09), y - 0.02, w / 2, h + 0.06, rng, K.weathered)
    elif flap == "top":
        lid = Model("lid")
        shutter(At(lid), 0, 0, w + 0.12, h + 0.02, rng, K.weathered)
        for kind, ps in lid.bins.items():
            for p, col, *_ in ps:
                s.add(p.move(0, -h - 0.02, -0.03).rot_x(-0.95).move(x, y + h + 0.06, 0.05), kind, col)
        s.add(rod((x + w * 0.35, y + 0.02, 0.09), (x + w * 0.35, y + h * 0.49, h * 0.80), 0.014, 5), "wood", K.pale)
    if light:
        s.lamp("window", (x, y + h * 0.4, 0.45), energy=light, reach=5.0)


def door(s, x, w, h, rng, color=K.weathered, style="planks", y=0.0, sill=True):
    """a closed door, sunk a little"""
    for k in (-1, 1):
        s.add(box(0.1, h + 0.08, 0.16, 0.012).move(x + k * (w / 2 + 0.03), y + h / 2, -0.02), "wood", tone(rng, K.timber))
    s.add(box(w + 0.3, 0.12, 0.17, 0.012).move(x, y + h + 0.05, -0.02), "wood", tone(rng, K.timber))
    if sill:
        s.add(box(w + 0.1, 0.05, 0.2, 0.01).move(x, y + 0.0, 0.0), "wood", K.timber)
    if style == "planks":
        n = max(3, round(w / 0.17))
        for i in range(n):
            s.add(box(w / n - 0.007, h, 0.04, 0.005).shift_uv(rng.uniform(0, 5), i * 0.31).move(x - w / 2 + (i + 0.5) * w / n, y + h / 2, -0.07), "wood", tone(rng, color, 0.16))
        for k in (0.16, 0.8):
            s.add(box(w - 0.04, 0.09, 0.03, 0.006).move(x, y + h * k, -0.035), "wood", color * 0.75)
        s.add(tube([V(x + w * 0.36 + np.cos(a) * 0.045, y + h * 0.5 + np.sin(a) * 0.045, -0.025) for a in np.linspace(0, TAU, 9)[:-1]], 0.008, 5, closed=True), "metal", K.iron, wear=0.7)
    else:
        for k in (-1, 1):  # two sliding screens
            xx, zz, ww = x + k * w / 4, -0.06 - 0.03 * (k > 0), w / 2 + 0.02
            s.add(sheet([[(xx - ww / 2, y + h * 0.3, zz - 0.012), (xx + ww / 2, y + h * 0.3, zz - 0.012)], [(xx - ww / 2, y + h, zz - 0.012), (xx + ww / 2, y + h, zz - 0.012)]], (0, 0, 1)),
                  "paper", K.paper, glow=0.17, phase=rng.uniform())
            s.add(box(ww, h * 0.3, 0.025, grain=0).move(xx, y + h * 0.15, zz), "wood", tone(rng, K.weathered))
            for a in (-1, 1):
                s.add(box(0.045, h, 0.035).move(xx + a * (ww / 2 - 0.022), y + h / 2, zz + 0.004), "wood", K.timber)
            for b in (0.3, 0.98):
                s.add(box(ww, 0.05, 0.035).move(xx, y + h * b, zz + 0.004), "wood", K.timber)
            for i in range(1, 5):
                s.add(box(ww, 0.016, 0.02).move(xx, y + h * (0.3 + 0.14 * i), zz), "wood", K.timber)
            for i in (-1, 0, 1):
                s.add(box(0.016, h * 0.7, 0.02).move(xx + i * ww / 4, y + h * 0.65, zz), "wood", K.timber)


def plinth(h, hx, hz, top, rng, color=K.foot, out=0.10, size=0.32):
    """a rough stone foot that goes on under the ground"""
    x, z = hx + out, hz + out
    h.add(box(2 * x - 0.1, top - DEEP - 0.02, 2 * z - 0.1, skip="-y").move(0, (top + DEEP) / 2 - 0.01, 0), "stone", color * 0.5)
    for f, w in ((h.sub((-x, 0, z)), 2 * x), (h.sub((x, 0, -z), PI), 2 * x), (h.sub((x, 0, z), PI / 2), 2 * z), (h.sub((-x, 0, -z), -PI / 2), 2 * z)):
        p, col = rubble(rng, w, top + 0.35, size, color)
        f.add(p.move(0, -0.35, -0.05), "stone", col)
        n = max(2, round(w / 0.7))
        for i in range(n):
            f.add(box(w / n - 0.012, 0.09, 0.3, 0.018, grain=0, skip="-z").shift_uv(rng.uniform(0, 5), 0).move((i + 0.5) * w / n, top - 0.035 + rng.uniform(-0.006, 0.006), -0.11), "stone", tone(rng, K.coping, 0.14))
    h.solid((0, (top + DEEP) / 2, 0), (2 * x, top - DEEP, 2 * z))


def walls(h, hx, hz, foot, top, rng, front=(), back=(), left=(), right=(), roof=None, wainscot=0.0, plaster=K.plaster, posts=1.6, post=0.13, beams=True, wear=0.0, truss=True, solid=True):
    """four walls of plaster between timbers. Openings: ('win', x, y above the floor, w, h, {how}) or ('door', x, w, h, {how}),
    or ('way', x, w, h, None): a doorway to walk through, see home.py, which also makes such a house solid.
    roof: height of the roof at any z, so the end walls can grow up to meet it"""
    lime = plaster if callable(plaster) else dapple(plaster, 0.06, 1.1, rng.uniform(0, 9))
    over = (lambda x: roof(-x), lambda x: roof(x)) if roof else (None, None)
    sides = ((h.sub((0, 0, hz)), hx, front, None), (h.sub((0, 0, -hz), PI), hx, back, None), (h.sub((hx, 0, 0), PI / 2), hz, right, over[0]), (h.sub((-hx, 0, 0), -PI / 2), hz, left, over[1]))
    for s, half, openings, cover in sides:
        holes = []
        for o in openings:
            if o[0] == "win":
                _, x, y, w, hh, how = o
                holes.append((x - w / 2, foot + y, x + w / 2, foot + y + hh))
                if how is not None:
                    window(s, x, foot + y, w, hh, rng, **how)
            else:
                _, x, w, hh, how = o
                holes.append((x - w / 2, foot, x + w / 2, foot + hh))
                if o[0] == "door":
                    door(s, x, w, hh, rng, y=foot, **how)
        s.add(panel((-half, half), (foot, top), holes, bare=[i for i, o in enumerate(openings) if o[-1] is None]), "plaster", lime, wear=wear)
        if cover:
            s.add(gable((-half, half), top, lambda x: cover(x) - 0.11), "plaster", lime, wear=wear)
        if beams:
            clear = lambda x: all(not (a - 0.12 < x < c + 0.12) for a, _, c, _ in holes)
            xs = [-half + 0.03, half - 0.03]
            n = max(1, round(2 * half / posts))
            xs += [x for x in (-half + 2 * half * i / n for i in range(1, n)) if clear(x)]
            for x in xs:
                s.add(box(post, top - foot, 0.1, 0.012).shift_uv(rng.uniform(0, 5), 0).move(x, (top + foot) / 2, -0.012), "wood", tone(rng, K.timber, 0.15))
            s.add(box(2 * half + 0.1, 0.15, 0.12, 0.012).move(0, top - 0.07, -0.005), "wood", tone(rng, K.timber))
            if truss and cover and cover(0) > top + 0.6:
                s.add(box(0.12, cover(0) - top - 0.15, 0.1, 0.012).move(0, (cover(0) + top) / 2 - 0.12, -0.012), "wood", tone(rng, K.timber))
                yy = top + (cover(0) - top) * 0.45
                ww = next((x for x in np.linspace(0, half, 30) if cover(x) - 0.2 < yy), half)
                s.add(box(2 * ww, 0.12, 0.11, 0.012).move(0, yy, -0.01), "wood", tone(rng, K.timber))
        if wainscot:
            n = int(2 * half / 0.19)
            for i in range(n):
                x = -half + (i + 0.5) * 2 * half / n
                if all(not (a - 0.1 < x < c + 0.1) for a, _, c, _ in holes) or all(foot + wainscot < b - 0.03 for a, b, c, _ in holes if a - 0.1 < x < c + 0.1):
                    hh = wainscot + rng.uniform(-0.015, 0.015)
                    s.add(box(2 * half / n - 0.006, hh, 0.03, skip="-z").shift_uv(rng.uniform(0, 5), i * 0.37).move(x, foot + hh / 2, 0.028 + 0.006 * (i % 2)), "wood", tone(rng, K.plank, 0.2))
    if solid:
        h.solid((0, (foot + top) / 2, 0), (2 * hx, top - foot, 2 * hz))


def steps(at, w, top, n, rng, tread=0.3, color=K.coping):
    """stone steps coming towards the viewer from z = 0, with a smooth ramp under the feet"""
    for i in range(n):
        y = top * (n - i) / (n + 1)
        at.add(box(w + 0.05 * i + rng.uniform(-0.03, 0.03), 0.6, tread + 0.04, 0.025, grain=0).shift_uv(rng.uniform(0, 5), 0).move(rng.uniform(-0.02, 0.02), y - 0.3, (i + 0.5) * tread), "stone", tone(rng, color, 0.12))
    l = tread * n + 0.25
    a = np.arctan2(top, l)
    at.solid((0, top / 2 - 0.1 * np.cos(a), l / 2 - 0.1 * np.sin(a)), (w, 0.2, np.hypot(top, l)), 0.0, a)


# ---------------------------------------------------------------- things people leave about


def barrel(at, r=0.27, h=0.62, color=K.weathered, open_top=False):
    at.add(lathe([(0, 0), (r * 0.84, 0), (r * 0.98, h * 0.3), (r, h * 0.5), (r * 0.98, h * 0.7), (r * 0.85, h), (r * 0.76, h), (r * 0.76, h - 0.04), (0, h - 0.04)], 14, 0.5), "wood",
           (K.dark * 3 if open_top else color))
    at.add(lathe([(r * 0.84, 0), (r * 0.98, h * 0.3), (r, h * 0.5), (r * 0.98, h * 0.7), (r * 0.85, h)], 14).scale(1.012, 1, 1.012), "wood", color)
    for k in (0.12, 0.34, 0.68, 0.9):
        q = r * (0.86 + 0.16 * np.sin(k * PI))
        at.add(lathe([(q + 0.005, h * k - 0.02), (q + 0.014, h * k - 0.02), (q + 0.014, h * k + 0.02), (q + 0.005, h * k + 0.02)], 14), "metal", K.iron, wear=0.9)
    at.post((0, 0, 0), r, h)


def bucket(at, r=0.17, h=0.26, color=K.pale):
    at.add(lathe([(0, 0), (r * 0.82, 0), (r, h), (r * 0.9, h), (r * 0.76, 0.05), (0, 0.05)], 12, 0.5), "wood", color)
    for k in (0.2, 0.75):
        q = r * (0.82 + 0.18 * k)
        at.add(lathe([(q, h * k - 0.012), (q + 0.008, h * k), (q, h * k + 0.012)], 12), "rope", C.cord)
    at.add(tube([V(np.cos(a) * r * 0.97, h + np.sin(a) * 0.15, 0) for a in np.linspace(0, PI, 9)], 0.009, 5), "rope", C.cord)


def jar(at, r=0.2, h=0.42, color=K.clay, lid=True):
    at.add(lathe([(0, 0), (r * 0.62, 0), (r * 0.92, h * 0.35), (r, h * 0.6), (r * 0.82, h * 0.85), (r * 0.55, h * 0.93), (r * 0.6, h), (r * 0.48, h), (r * 0.45, h * 0.9), (0, h * 0.9)], 16, 0.7), "paint",
           dapple(color, 0.2, 0.3), wear=0.55)
    if lid:
        at.add(lathe([(0, h * 0.98), (r * 0.66, h * 0.98), (r * 0.6, h * 1.08), (0, h * 1.14)], 12), "cloth", K.linen * 0.8)
        at.add(lathe([(r * 0.62, h * 0.93), (r * 0.66, h * 0.955), (r * 0.62, h * 0.98)], 12), "rope", C.cord)


def broom(at, lean=0.2):
    f = lambda p: p.rot_x(lean)
    at.add(f(rod((0, 0.42, 0), (0, 1.35, 0), 0.014, 6)), "wood", K.bamboo)
    at.add(f(lathe([(0, 0.0), (0.12, 0.0), (0.09, 0.2), (0.035, 0.44), (0, 0.46)], 9, 1).scale(1.25, 1, 0.55)), "rope", K.thatch)
    for y in (0.36, 0.42):
        at.add(f(lathe([(0.045, y - 0.012), (0.055, y), (0.045, y + 0.012)], 9).scale(1.2, 1, 0.75)), "rope", C.tarred)


def coil(at, r=0.24, turns=5, thick=0.022, color=C.cord, flat=True):
    """a rope laid down in rings"""
    t = np.linspace(0, 1, turns * 12 + 1)
    a = t * turns * TAU
    q = r * (0.45 + 0.55 * (np.abs((t * turns) % 1 - 0.5) * 0.12 + 0.9)) if not flat else r * (0.35 + 0.65 * t)
    y = thick + (t * turns * thick * 1.7 if not flat else 0 * t)
    at.add(tube(np.stack([np.sin(a) * q, y, np.cos(a) * q], 1), thick, 5), "rope", color)


def hung_coil(at, r=0.17, color=C.cord):
    """a coil of rope on a peg, against a wall at z = 0"""
    at.add(rod((0, 0, -0.03), (0, 0.02, 0.12), 0.014, 5), "wood", K.timber)
    for i in range(4):
        q = r * (1 - 0.05 * i)
        at.add(tube([V(np.sin(a) * q * 0.72, -q * 0.95 + np.cos(a) * q, 0.035 + 0.018 * i + 0.01 * np.sin(a * 2 + i)) for a in np.linspace(0, TAU, 15)[:-1]], 0.014, 5, closed=True), "rope", color)


def float_ball(at, r=0.15, color=K.net):
    at.add(sphere(r, 12, 8), "paint", color, wear=0.1)
    for k in range(3):
        at.add(tube([V(np.cos(a) * r * 1.03, np.sin(a) * r * 1.03, 0) for a in np.linspace(0, TAU, 15)[:-1]], 0.009, 4, closed=True).rot_y(k * PI / 3), "rope", C.tarred)


def lantern(at, r=0.16, h=0.34, glow=0.42, light=0.0, color=K.paper, hook=0.12, reach=6.0):
    """a paper lantern hanging from its origin"""
    n = 7
    prof = []
    for i in range(n * 2 + 1):
        a = i / (n * 2)
        q = r * (0.62 + 0.38 * np.sin(a * PI) ** 0.6)
        prof.append((q * (1.0 if i % 2 == 0 else 0.955), -hook - h + h * a))
    at.add(lathe(prof, 12, 3), "paper", color, glow=glow, phase=0.3)
    for y in (-hook, -hook - h):
        at.add(lathe([(0, y - 0.018), (r * 0.66, y - 0.018), (r * 0.66, y + 0.018), (0, y + 0.018)], 12), "wood", K.timber)
    at.add(rod((0, 0, 0), (0, -hook, 0), 0.006, 4), "rope", C.tarred)
    if light:
        at.lamp("lamp", (0, -hook - h * 0.5, 0), energy=light, reach=reach)


def net(at, a, b, drop, rng, sag=0.25, mesh=0.15, color=K.net, spread=0.0):
    """a fishing net hung between two points, falling by `drop`, corks along its top"""
    a, b = V(*a), V(*b)
    w = np.linalg.norm(b - a)
    side = norm(np.cross(b - a, (0, 1, 0)))
    nu, nv = max(6, round(w / mesh)), max(3, round(drop / mesh))
    f = rng.uniform(0, 6)

    def p(u, v):
        fold = np.sin(u * w * 3.1 + f) * 0.07 * v + np.sin(u * w * 7.3 + f * 2) * 0.03 * v
        s = sag * 4 * u * (1 - u)
        d = drop * (0.82 + 0.18 * np.sin(u * w * 2.3 + f))
        return a + (b - a) * u - V(0, s + d * v, 0) + side * (fold + spread * v)
    for k in (-1, 1):
        for i in range(-nv, nu + nv):
            pts = [p((i + k * j) / nu if k > 0 else (i - j) / nu, j / nv) for j in range(nv + 1) if 0 <= ((i + j) if k > 0 else (i - j)) <= nu]
            if len(pts) > 1:
                at.add(tube(pts, 0.0065, 3, caps=False), "rope", color)
    at.add(tube([p(u, 0) for u in np.linspace(0, 1, 15)], 0.013, 5), "rope", C.cord)
    at.add(tube([p(u, 1) for u in np.linspace(0, 1, 21)], 0.011, 4), "rope", C.tarred)
    for u in np.arange(0.06, 1, 0.42 / w):
        at.add(box(0.05, 0.1, 0.05, 0.015).at(p(u, 0) - V(0, 0.03, 0)), "wood", tone(rng, K.pale))


def cloth(at, x, y, w, h, color, rng, sway=0.7, rope=0.0):
    """washing on a line: hangs from y, moves at its foot"""
    f = rng.uniform(0, 6)
    p = patch(7, 6, lambda u, v: ((u - 0.5) * w * (1 - 0.06 * np.sin(v * PI)), (v - 1) * h - rope * 4 * u * (1 - u), 0.05 * np.sin(u * 9 + f) * (1.2 - v) + 0.02 * np.sin(u * 17 + f)), thick=0.006)
    p.move(x, y, 0)
    at.add(p, "cloth", color, sway=lambda q: np.clip((q[:, 1] - q[:, 1].max()) / -h, 0, 1) * sway, phase=rng.uniform())


def firewood(at, w, h, rng, depth=0.42):
    y = 0.0
    while y < h:
        x = 0.0
        r = rng.uniform(0.05, 0.075)
        while x < w - r:
            r = rng.uniform(0.045, 0.08)
            at.add(tube([(x + r, y + r + rng.uniform(-0.01, 0.01), rng.uniform(0, 0.05)), (x + r, y + r, depth - rng.uniform(0, 0.06))], r, 5), "wood", tone(rng, K.pale if rng.uniform() < 0.3 else K.weathered, 0.25))
            x += 2 * r
        y += 0.115


def crate(at, w=0.6, h=0.4, d=0.42, color=K.weathered, rng=None):
    n = 3
    for f, l in ((At(at.m, at.point((0, 0, d / 2)), at.yaw), w), (At(at.m, at.point((0, 0, -d / 2)), at.yaw + PI), w), (At(at.m, at.point((w / 2, 0, 0)), at.yaw + PI / 2), d), (At(at.m, at.point((-w / 2, 0, 0)), at.yaw - PI / 2), d)):
        for i in range(n):
            f.add(box(l, h / n - 0.018, 0.018).move(0, (i + 0.5) * h / n, 0), "wood", tone(rng, color, 0.15))
    for x in (-1, 1):
        for z in (-1, 1):
            at.add(box(0.04, h, 0.04).move(x * (w / 2 - 0.02), h / 2, z * (d / 2 - 0.02)), "wood", color * 0.8)
    at.add(box(w - 0.02, 0.02, d - 0.02).move(0, 0.03, 0), "wood", color * 0.5)
    at.solid((0, h / 2, 0), (w, h, d))


def basket(at, r, h, rng, fill=None):
    at.add(lathe([(0, 0), (r * 0.7, 0), (r, h), (r * 1.04, h + 0.02), (r * 0.96, h + 0.02), (r * 0.9, h * 0.75), (0, h * 0.75)], 14, 0.6), "rope", K.straw * 0.8)
    if fill is not None:
        for i in range(9):
            a, q = i * 2.4, r * 0.75 * np.sqrt(i / 9)
            at.add(pebble(r * 0.27, rng.integers(1 << 30), (1, 0.85, 1)).move(np.sin(a) * q, h * 0.86, np.cos(a) * q), "paint", tone(rng, fill, 0.25), wear=0.8)


def oar(at, a, b):
    a, b = V(*a), V(*b)
    d = norm(b - a)
    at.add(rod(a + d * 0.6, b, 0.021, 6), "wood", K.pale)
    at.add(box(0.13, 0.72, 0.022, 0.01).basis(np.cross(d, (0, 0, 1)), d, np.cross(np.cross(d, (0, 0, 1)), d)).at(a + d * 0.36), "wood", K.pale * 0.95)


def plant(at, rng, r=0.13, h=0.3, color=(0.05, 0.085, 0.035), bloom=None, n=16):
    """a pot with a small green thing in it"""
    at.add(lathe([(0, 0), (r * 0.7, 0), (r, r * 1.35), (r * 1.08, r * 1.4), (r * 0.9, r * 1.42), (r * 0.85, r * 1.2), (0, r * 1.2)], 11, 0.6), "paint", tone(rng, K.clay, 0.2), wear=0.8)
    for i in range(n):
        a, l = rng.uniform(0, TAU), h * rng.uniform(0.6, 1.1)
        o = rng.uniform(0.25, 0.8)
        pts = [V(np.sin(a), 0, np.cos(a)) * l * o * t * t + V(0, r * 1.2 + l * (t - 0.35 * o * t * t), 0) for t in (0, 0.5, 1)]
        side = V(np.cos(a), 0, -np.sin(a))
        ww = [0.006, 0.02, 0.002]
        p = sheet([[q - side * w, q + side * w] for q, w in zip(pts, ww)], (0, 1, 0))
        at.add(p.merge(p.clone().invert()), "leaf", tone(rng, V(*color), 0.3), glow=0.4, sway=0.12, phase=rng.uniform())
        if bloom is not None and i % 3 == 0:
            at.add(icosphere(0).scale(0.02).at(pts[-1]), "leaf", bloom, glow=0.3, sway=0.12)


def dried_fish(at, a, b, rng, n=7):
    """fish on a line"""
    line = hang(a, b, 0.05)
    at.add(tube(line, 0.007, 4), "rope", C.cord)
    for i in range(n):
        q = V(*a) + (V(*b) - V(*a)) * (i + 0.6) / (n + 0.2) - V(0, 0.05, 0)
        l = rng.uniform(0.2, 0.27)
        body = lathe([(0.002, 0), (0.012, -0.02), (0.035, -l * 0.3), (0.03, -l * 0.6), (0.01, -l * 0.86), (0.03, -l), (0.0, -l * 0.95)], 6, 3).scale(1, 1, 0.35)
        at.add(body.rot_y(rng.uniform(-0.6, 0.6)).at(q), "paint", tone(rng, C.steel * 0.7, 0.2), wear=0.5)


# ---------------------------------------------------------------- the lighthouse


def _tower_way(at, H, tag, rng, back, out, color, opens=1.9):
    """a round-topped doorway through the wall of the tower, and its door. The origin lies on the sill at the outer face, z looks out"""
    import home
    w, s = 0.47, 1.43
    ring = [(w, 0), (w + 0.2, 0)] + arc(0, s, w + 0.2, 0, PI, 16) + [(-w - 0.2, 0), (-w, 0)] + arc(0, s, w, 0, PI, 16)[::-1]
    at.add(extrude(ring, back + out, 0.02).move(0, 0, -back), "stone", K.coping)
    at.add(box(2 * w + 0.02, 0.1, back + out + 0.02, 0.01, grain=0).move(0, -0.03, (out - back) / 2), "stone", K.coping * 0.9)
    for k in (-1, 1):
        at.solid((k * (w + 0.16), 1.0, (out - back) / 2 - 0.04), (0.28, 2.1, back + out - 0.06))
    at.solid((0, 2.12, (out - back) / 2 - 0.04), (2 * w + 0.4, 0.42, back + out - 0.06))
    l = H.leaf(at.sub((-w + 0.005, 0.03, -0.04)), tag, opens=opens)
    home.planks(l, 2 * w - 0.01, s + w - 0.04, rng, color, arch=s - 0.03)


def _port_inside(at, rng, w=0.62, h=1.05):
    """a porthole() seen from within; the origin is its sill on the inner face of the wall, z looks into the room"""
    a = [(-w / 2 - 0.09, -0.09), (w / 2 + 0.09, -0.09)] + arc(0, h - w / 2, w / 2 + 0.09, 0, PI, 12)
    i = [(-w / 2, 0), (w / 2, 0)] + arc(0, h - w / 2, w / 2, 0, PI, 12)
    at.add(extrude(a, 0.22, 0.012, holes=[i[::-1]]).move(0, 0, -0.08), "wood", tone(rng, K.timber))
    at.add(extrude(i, 0.01).move(0, 0, 0.06), "paper", K.paper, glow=0.3, phase=rng.uniform())      # before the wall, which has no hole there and is hollow
    at.add(box(w + 0.3, 0.06, 0.28, 0.012).move(0, -0.09, 0.05), "wood", tone(rng, K.timber))
    at.add(box(0.03, h, 0.03).move(0, h / 2, 0.085), "wood", K.timber)
    for k in (0.33, 0.66):
        at.add(box(w, 0.03, 0.03).move(0, h * k, 0.085), "wood", K.timber)


def _tower_inside(H, rng, IN, ports, W, door_at):
    """the well with its winding stair, the oil store at its foot, the watch room above. IN(y): radius of the wall inside; W: floor of the watch room"""
    import furniture as F
    import home
    import trifles as T
    from trifles import T as C2
    r = H.r
    rim = lambda q, y, b: np.stack(np.broadcast_arrays(q * np.sin(b), y, q * np.cos(b)), -1).astype(float)
    put = lambda part, both=True: block(r.m, part.rot_y(r.yaw).at(r.p), both=both)
    G, CEIL, WIDE, SL = 0.12, 19.6, 0.95, 0.70
    lime = dapple(K.lime * 0.9, 0.07, 2.0, 4.0)
    tide = dapple(hexcol(0x5F8F8C), 0.08, 2.0, 4.0)        # as high as a brush reaches: below, and again round the watch room
    oak = hexcol(0x8F6D4C)
    # the wall, in one piece up to the lamp
    q0 = 3.4
    holes = [(-0.5 * q0 / 3.68, 0.0, 0.5 * q0 / 3.68, 1.99)]
    x = door_at * q0
    holes.append((x - 0.5 * q0 / 2.53, W - 0.02, x + 0.5 * q0 / 2.53, W + 1.92))
    r.add(wrap(panel((-PI * q0, PI * q0), (0.0, CEIL), holes, bare=(0, 1), step=0.4).invert(), q0, IN), "plaster", lime)
    for lo, hi, hole in ((0.0, 1.3, holes[0]), (W, W + 0.92, holes[1])):
        for y0, y1, col in ((lo, hi, tide), (hi, hi + 0.05, K.lime * 0.4)):
            r.add(wrap(panel((-PI * q0, PI * q0), (y0, y1), [hole], bare=(0, 1), step=0.4).invert(), q0, lambda y: IN(y) - 0.012), "plaster", col)
    for b, y in ports:
        _port_inside(r.sub(rim(float(IN(y + 0.5)) - 0.02, y, b), b + PI), rng)
    for b in (PI, 5.33):                                      # two timbers from the ground to the lamp
        v = np.linspace(0.0, CEIL, 24)
        r.add(beam(rim(IN(v) - 0.03, v, b), 0.15, 0.13, (np.sin(b), 0, np.cos(b))), "wood", tone(rng, K.timber))
    # flagstones
    for i, (a, c) in enumerate(((0.0, 0.62), (0.62, 1.4), (1.4, 2.2), (2.2, 3.0), (3.0, 3.8))):
        n = (5, 10, 15, 20, 25)[i]
        for k in range(n):
            b = np.linspace(k, k + 1, 4) * TAU / n + i * 0.7 + V(0.012, 0, 0, -0.012) / max(c, 0.3)
            y = G + rng.uniform(-0.006, 0.006)
            r.add(sheet(np.stack([rim(a + 0.008, y, b), rim(c - 0.008, y, b)]), (0, 1, 0)).shift_uv(rng.uniform(0, 5), rng.uniform(0, 5)), "stone", tone(rng, K.coping * 0.8, 0.16), wear=0.5)
    r.add(sheet(np.stack([rim(0.0, G - 0.015, np.linspace(0, TAU, 33)), rim(3.75, G - 0.015, np.linspace(0, TAU, 33))]), (0, 1, 0)), "stone", K.foot * 0.35)
    # the stair along the wall
    ys = np.linspace(G, W, 400)
    turn = 0.45 + np.concatenate([[0], np.cumsum(np.diff(ys) / (SL * (IN(ys[:-1]) - WIDE / 2)))])
    at_y = lambda y: np.interp(y, ys, turn)
    B1 = float(turn[-1])
    n = int(round((W - G) / 0.19))
    face = lambda p: -p * [1, 0, 1]
    for i in range(n):
        y = G + (W - G) * (i + 1) / n
        b = np.linspace(at_y(G + (W - G) * i / n) - 0.008, at_y(y), 3)
        lo, hi = float(IN(y)) - WIDE, float(IN(y)) + 0.03
        t = sheet(np.stack([rim(lo, y, b), rim(hi, y, b)]), (0, 1, 0)).merge(sheet(np.stack([rim(lo, y - 0.05, b), rim(hi, y - 0.05, b)]), (0, -1, 0)), sheet(np.stack([rim(lo, y - 0.05, b), rim(lo, y, b)]), face))
        e = b[:1]
        t.merge(sheet(np.stack([np.vstack([rim(lo, y - 0.05, e), rim(hi, y - 0.05, e)]), np.vstack([rim(lo, y, e), rim(hi, y, e)])]), V(-np.cos(e[0]), 0, np.sin(e[0]))))
        r.add(t.shift_uv(rng.uniform(0, 5), i * 0.3), "wood", tone(rng, oak, 0.15))
        if i % 5 == 4:                                        # a bracket in the wall
            r.sub((0, 0, 0), float(b[1])).add(beam([(0, y - 0.5, hi - 0.04), (0, y - 0.1, lo + 0.12)], 0.08, 0.09, (1, 0, 0)), "wood", tone(rng, K.timber))
    y = np.linspace(G, W, 57)
    edge = rim(IN(y) - WIDE + 0.03, y, at_y(y))
    r.add(beam(edge - V(0, 0.08, 0), 0.07, 0.24), "wood", K.timber)
    home.rail(r, edge[1::2], rng, 0.9, gap=0.42)
    b = np.concatenate([[at_y(G) - 0.09], at_y(y)])
    yy = np.concatenate([[G - 0.02], y])
    put(sheet(np.stack([rim(IN(yy) - WIDE, yy, b), rim(IN(yy) + 0.1, yy, b)]), (0, 1, 0)))
    # the floor of the watch room, open where the stair comes up
    iw = float(IN(W))
    q = iw - WIDE - 0.05
    end = B1 % TAU
    start = end - 1.42
    top = end + 0.0, start + TAU
    cuts = np.linspace(*top, 46)
    for a, c in zip(cuts[:-1], cuts[1:]):
        b = np.linspace(a + 0.002, c - 0.002, 2)
        r.add(sheet(np.stack([rim(q, W + rng.uniform(-0.002, 0.002), b), rim(iw + 0.03, W, b)]), (0, 1, 0)).shift_uv(rng.uniform(0, 5), a), "wood", tone(rng, oak, 0.16))
    home.disc_boards(r, q + 0.01, W, rng, oak)
    b = np.linspace(0, TAU, 49)
    r.add(sheet(np.stack([rim(0.0, W - 0.09, b), rim(q, W - 0.09, b)]), (0, -1, 0)), "wood", K.plank * 0.8)
    r.add(sheet(np.stack([rim(q, W - 0.09, cuts), rim(iw + 0.03, W - 0.09, cuts)]), (0, -1, 0)), "wood", K.plank * 0.8)
    b = np.linspace(start, end, 15)
    r.add(sheet(np.stack([rim(q, W - 0.14, b), rim(q, W + 0.005, b)]), lambda p: p * [1, 0, 1]), "wood", K.timber)
    for a in (start, end):
        r.add(beam([rim(q - 0.1, W - 0.07, a), rim(iw + 0.05, W - 0.07, a)], 0.1, 0.14), "wood", K.timber)
    for k in (-0.95, 0.0, 0.95):
        l = np.sqrt(iw * iw - k * k)
        r.add(beam([(-l if k < 0.5 else -l, W - 0.18, k), (l if abs(k) > 0.5 else q, W - 0.18, k)], 0.14, 0.18), "wood", tone(rng, K.timber))
    c = np.linspace(*top, 40)
    slab = sheet(np.stack([rim(0.0, W, np.linspace(0, TAU, 41)), rim(q, W, np.linspace(0, TAU, 41))]), (0, 1, 0)).merge(sheet(np.stack([rim(q, W, c), rim(iw + 0.35, W, c)]), (0, 1, 0)))
    put(slab)
    b = np.linspace(start + 0.03, end - 0.12, 7)
    home.rail(r, rim(q + 0.02, W, b), rng, 0.86, gap=0.4)
    home.rail(r, [rim(q + 0.02, W, start + 0.03), rim(iw - 0.02, W, start + 0.03)], rng, 0.86)
    # the ceiling: the floor under the lamp
    b = np.linspace(0, TAU, 49)
    r.add(sheet(np.stack([rim(0.0, CEIL - 0.02, b), rim(2.5, CEIL - 0.02, b)]), (0, -1, 0)), "wood", K.plank * 0.9)
    for k in (-1.3, -0.45, 0.45, 1.3):
        l = np.sqrt(2.4**2 - k * k)
        r.add(beam([(k, CEIL - 0.1, -l), (k, CEIL - 0.1, l)], 0.14, 0.17), "wood", tone(rng, K.timber))
    put(sheet(np.stack([rim(0.0, CEIL - 0.1, b), rim(2.6, CEIL - 0.1, b)]), (0, -1, 0)))

    # ---- at the foot: oil for a year, wood for the fire, and what hauls it up
    wall = lambda b, y=G, d=0.02: r.sub(rim(float(IN(y + 0.5)) - d, y, b), b + PI)
    k = 0
    for i, b in enumerate(np.linspace(1.85, 3.72, 13)):          # one jar for each month, and one more
        big = 0.17 + 0.05 * (i in (10, 11, 0)) + 0.02 * (i % 3 == 1)
        f = wall(b, d=0.27)
        jar(f, big, big * 2.15, tone(rng, K.clay * (0.62 if i % 4 == 2 else 0.95), 0.15), lid=i not in (3,))
        lab = f.sub((0, big * 1.2, big * 0.99))
        lab.add(sheet([[(-0.05, -0.055, 0), (0.05, -0.055, 0)], [(-0.045, 0.055, -0.012), (0.045, 0.055, -0.012)]], (0, 0, 1)), "paper", K.paper)
        lab.add(T.sign("月" if i < 12 else "人", 0, 0, 0.07, 0.14).move(0, 0, 0.004), "paint", C2.soot)
    for b in np.linspace(1.9, 3.7, 7):
        wall(b, d=0.27).solid((0, 0.25, 0), (0.95, 0.5, 0.42))
    r.mark("look_1", rim(2.75, G, 2.8), 2.8 + PI)
    firewood(wall(4.35, d=0.62).sub((-0.75, 0, 0.0)), 1.5, 0.85, rng, 0.5)
    wall(4.35, d=0.37).solid((0, 0.43, 0), (1.5, 0.86, 0.5))
    f = wall(5.12, d=0.02)
    F.shelf(f, rng, 1.1, 1.35, 4, ("jars", "boxes", "bottles", "baskets"), d=0.3)
    hung_coil(wall(5.62, G + 1.55, 0.02), 0.2)
    hung_coil(wall(5.80, G + 1.65, 0.02), 0.16, C.tarred)
    broom(wall(5.98, d=0.32), 0.17)
    coil(r.sub(rim(2.1, G, 1.1)), 0.3, 5, 0.03)
    crate(r.sub(rim(3.15, G, 1.32), 1.32 + PI), 0.75, 0.42, 0.5, rng=rng)
    r.sub(rim(3.15, G, 1.32), 1.32).solid((0, 0.21, 0), (0.75, 0.42, 0.5))
    T.cat(r.sub(rim(3.12, G + 0.43, 1.32), 1.32 + PI), rng, "tabby")
    lantern(r.sub(rim(2.45, 3.3, -0.85)), 0.17, 0.38)
    r.lamp("always", rim(1.9, 3.1, -0.6), energy=3.0, reach=10.0)
    lantern(r.sub(rim(1.95, 9.6, 1.2)), 0.17, 0.38)                # half way up, over the well
    r.sub((0, 0, 0), 1.2).add(beam([(0, 9.62, 1.9), (0, 9.62, 3.1)], 0.07, 0.08), "wood", K.timber)
    r.lamp("always", rim(1.95, 9.3, 1.2), energy=2.4, reach=10.0)
    # signal flags from wall to wall, for airing
    for y0, b0, b1, sag in ((5.1, -0.35, 2.2, 0.5), (7.0, 4.0, 6.9, 0.5)):
        line = hang(rim(float(IN(y0)), y0, b0), rim(float(IN(y0)), y0 + 0.3, b1), sag, 16)
        r.add(tube(line, 0.009, 4), "rope", C.cord)
        for i in range(1, 15, 2 if b0 < 0 else 3):
            p, q2 = line[i], line[i + 1]
            f = r.sub((p + q2) / 2, np.arctan2(-(q2 - p)[2], (q2 - p)[0]))
            w = np.linalg.norm(q2 - p) * 1.1
            col = (K.blue, C2.madder, K.linen, K.ochre, C2.sage)[(i * 2 + (b0 > 0)) % 5]
            cloth(f, 0, 0, w, 0.52, col, rng, 0.0)
            f.add(sheet([[(-w * 0.2, -0.34, 0.075), (w * 0.2, -0.34, 0.075)], [(-w * 0.2, -0.18, 0.075), (w * 0.2, -0.18, 0.075)]], (0, 0, 1)), "cloth", K.linen if i % 4 else K.blue)
    # a corner to work in: wicks to trim, a stool, the lamp's old bowl
    t = wall(5.70, d=0.40)
    F.high_table(t, rng, 0.8, 0.5, 0.6)
    t.add(lathe([(0, 0.6), (0.09, 0.6), (0.16, 0.66), (0.19, 0.74), (0.17, 0.745), (0.14, 0.68), (0, 0.63)], 20, 0.6), "metal", K.brass, wear=0.6)
    T.candles(t.sub((0.27, 0.605, 0.05)), rng, 3)
    for i in range(5):
        t.add(rod((-0.34, 0.612, 0.13 - i * 0.03), (-0.16, 0.612, 0.16 - i * 0.03), 0.006, 5), "rope", C.cord)
    F.stool(t.sub((-0.05, 0, 0.48)), rng, 0.16, 0.36)
    r.sub((0, 0, 0), -0.85).add(beam([(0, 3.32, 2.4), (0, 3.32, 3.7)], 0.07, 0.08), "wood", K.timber)
    # the winch: a drum between two stands, a crank, a rope up to the pulley
    z0 = -0.95
    wn = r.sub((0, G, z0))
    for s in (-1, 1):
        wn.add(beam([(s * 0.48, 0, 0.34), (s * 0.42, 0.95, 0.0)], 0.09, 0.09, (1, 0, 0)), "wood", tone(rng, K.timber))
        wn.add(beam([(s * 0.48, 0, -0.34), (s * 0.42, 0.95, 0.0)], 0.09, 0.09, (1, 0, 0)), "wood", tone(rng, K.timber))
        wn.add(box(0.1, 0.09, 0.9, 0.012).move(s * 0.48, 0.045, 0), "wood", tone(rng, K.timber))
        wn.add(cylinder(0.055, 0.1, 10).rot_z(PI / 2).move(s * 0.42 + 0.05, 0.88, 0), "metal", K.iron, wear=0.7)
    wn.add(cylinder(0.13, 0.7, 16).rot_z(PI / 2).move(0.35, 0.88, 0), "wood", tone(rng, K.pale))
    for i in range(13):
        wn.add(lathe([(0.13, -0.018), (0.152, 0), (0.13, 0.018)], 16).rot_z(PI / 2).move(-0.27 + i * 0.036, 0.88, 0), "rope", tone(rng, C.cord, 0.1))
    wn.add(rod((0.42, 0.88, 0), (0.66, 0.88, 0), 0.022, 7), "metal", K.iron, wear=0.7)
    wn.add(beam([(0.64, 0.88, 0), (0.64, 0.62, 0.2)], 0.035, 0.06, (1, 0, 0)), "metal", K.iron, wear=0.7)
    wn.add(rod((0.62, 0.62, 0.2), (0.84, 0.62, 0.2), 0.024, 8), "wood", K.pale)
    wn.solid((0, 0.5, 0), (1.05, 1.0, 0.6))
    high = W - 0.62
    r.add(rod((-0.05, G + 1.0, z0 + 0.13), (0, high, z0 + 0.13), 0.013, 5), "rope", C.cord)
    r.add(rod((0, G + 0.02, z0 + 0.49), (0, high, z0 + 0.49), 0.013, 5), "rope", C.cord)
    r.add(cylinder(0.18, 0.06, 18).rot_z(PI / 2).move(0.03, high + 0.02, z0 + 0.31), "wood", tone(rng, K.pale))
    r.add(lathe([(0.17, -0.036), (0.2, -0.036), (0.2, 0.036), (0.17, 0.036)], 18).rot_z(PI / 2).move(0, high + 0.02, z0 + 0.31), "metal", K.iron, wear=0.7)
    for s in (-1, 1):
        r.add(box(0.03, 0.45, 0.07).move(s * 0.055, high + 0.18, z0 + 0.31), "metal", K.iron, wear=0.7)
    r.add(beam([(-1.4, W - 0.2, z0 + 0.31), (1.4, W - 0.2, z0 + 0.31)], 0.13, 0.16), "wood", tone(rng, K.timber))
    r.mark("play_1_lever", (0.0, G, z0 + 0.25), PI)
    r.mark("bucket", (0, G, z0 + 0.49), 0)

    # ---- the watch room
    w = lambda b, d, y=W, turn=0.0: r.sub(rim(d, y, b), b + PI + turn)
    F.rug(r.sub((0.25, W + 0.004, 0.1), 0.5), rng, 1.7, 1.7, shape="round", style="braid", colors=(K.blue, K.blue * 0.5, K.linen, C2.madder, K.ochre))
    bb = 3.86
    bed = r.sub(rim(1.86, W, bb), bb - PI / 2)
    F.bed(bed.sub((0, 0, -0.9)), rng, 0.8, 1.78, 0.36, quilt=(K.blue, K.linen, C2.sage, K.sky))
    r.mark("bed_1", rim(1.86, W + 0.44, bb), bb - PI / 2)
    T.books(w(4.42, 2.15), rng, 5, floor=True)
    T.candle(w(4.42, 2.15, W + 0.15), rng)
    db = 5.0
    d = w(db, 2.36)
    F.desk(d, rng, 1.05, 0.52, 0.68, busy=False)
    T.open_book(d.sub((0.02, 0.685, 0.3)), rng, picture=None)
    T.brush_pot(d.sub((0.36, 0.685, 0.14)), rng, 3)
    T.oil_lamp(d.sub((-0.36, 0.685, 0.16)), rng)
    T.cup(d.sub((0.3, 0.685, 0.4)), fill=C2.tea)
    F.chair(d.sub((-0.04, 0, 0.92), PI + 0.2), rng, cushion=C2.madder)
    r.mark("look_2", rim(1.75, W, db), db + PI)
    sb = 5.72
    F.round_stove(w(sb, 1.93), rng, 0.2, 0.66, 2.2, wall=0.55, light=0.8)
    # three pegs, two umbrellas
    f = w(6.22, float(IN(W + 1.5)) - 0.03, W + 1.52)
    f.add(box(0.72, 0.08, 0.025).move(0, 0, 0.012), "wood", tone(rng, K.timber))
    for i, c in enumerate((C2.madder, K.linen, None)):
        x = -0.25 + 0.25 * i
        f.add(rod((x, 0, 0.02), (x, 0.03, 0.1), 0.011, 6), "wood", K.pale)
        if c is not None:
            F.umbrella(f, rng, 0.78, c, (x + 0.02, -0.82, 0.07), (x, -0.02, 0.075))
    f.add(sheet([[(0.17, -0.2, 0.006), (0.33, -0.19, 0.006)], [(0.17, -0.1, 0.006), (0.33, -0.09, 0.006)]], (0, 0, 1)), "paper", K.paper)
    r.mark("look_3", rim(1.95, W, 6.2), 6.2 + PI)
    # the fog bell, its rope within reach
    bl = r.sub((0.1, CEIL - 0.18, 0.05))
    bl.add(rod((0, 0, 0), (0, -0.55, 0), 0.014, 5), "rope", C.tarred)
    bl.add(lathe([(0.27, -1.12), (0.25, -1.06), (0.185, -0.82), (0.155, -0.66), (0.09, -0.56), (0.0, -0.54)], 20, 0.8), "metal", K.bronze, wear=0.4)
    bl.add(lathe([(0.27, -1.12), (0.24, -1.10), (0.16, -0.68), (0, -0.62)], 20).invert(), "metal", K.bronze * 0.4, wear=0.8)
    bl.add(rod((0, -0.7, 0), (0.015, -2.35, 0), 0.01, 5), "rope", C.cord)
    bl.add(sphere(0.045, 8, 6).move(0, -1.08, 0), "metal", K.iron)
    bl.add(lathe([(0, -2.52), (0.02, -2.5), (0.026, -2.42), (0.02, -2.36), (0, -2.34)], 8).move(0.015, 0, 0), "rope", C2.madder)
    r.mark("play_2_n_bell", (0.1, W, 0.05), 0)
    lantern(r.sub((-0.9, CEIL - 1.3, 0.7)), 0.2, 0.42)
    r.lamp("always", (-0.9, CEIL - 1.7, 0.7), energy=1.7, reach=7.0)
    r.add(rod((-0.9, CEIL - 0.1, 0.7), (-0.9, CEIL - 1.3, 0.7), 0.007, 4), "rope", C.tarred)
    T.scroll_painting(w(3.62, float(IN(W + 1.7)) - 0.03, W + 2.1), rng, "boat", 0.42, 0.9)
    T.calendar(w(4.42, float(IN(W + 1.5)) - 0.03, W + 1.75), rng)
    home.daylight(r, rim(2.6, G + 1.4, 0.0), 1.3, 6.0)
    home.daylight(r, rim(1.7, W + 1.8, db), 0.9, 5.0)
    for y0, y1 in ((G - 0.3, 5.0), (5.0, 10.0), (10.0, 14.6), (14.6, CEIL)):
        q = 2 * (float(IN(y0)) - 0.06)
        H.room.inside((0, y0, 0), (q, y1 - y0, q), round=True)


def lighthouse_bucket():
    """what the winch in the tower hauls up: a jar of oil in a bucket. The origin is its place on the floor"""
    m, rng, h = build("lighthouse_bucket", 12)
    bucket(h.sub((0, 0.03, 0)), 0.2, 0.3)
    jar(h.sub((0, 0.08, 0)), 0.13, 0.3, K.clay * 0.8)
    h.add(lathe([(0.02, 0.47), (0.034, 0.5), (0.02, 0.53)], 8), "rope", C.tarred)
    return m.save(rays=24)


def lighthouse():
    import home
    H = home.Home("lighthouse", 11)
    m, rng = H.m, H.rng
    TOP, SLOPE, WIDE = 20.0, np.tan(np.radians(30)), 1.5
    R = lambda y: 2.7 + 1.3 * np.clip(1 - np.asarray(y, float) / TOP, 0, 1.1) ** 1.5
    pol = lambda a, r, y: np.stack(np.broadcast_arrays(r * np.sin(a), y, r * np.cos(a)), -1).astype(float)
    # how the stair turns with height, starting to the right of the door
    ys = np.linspace(-0.6, TOP, 700)
    turn = np.concatenate([[0], np.cumsum(np.diff(ys) / (SLOPE * (R(ys[:-1]) + WIDE / 2)))])
    A0 = PI + 0.36
    turn = turn - np.interp(0, ys, turn) + A0
    angle, climb = lambda y: np.interp(y, ys, turn), lambda a: np.interp(a, turn, ys)
    A1 = float(angle(TOP))
    outward = lambda p: p * [1, 0, 1]
    white = dapple(K.lime, 0.07, 2.6, 1.0)

    # tower
    a = np.linspace(0, TAU, 73)
    y = np.concatenate([np.linspace(1.7, 18.8, 34), [19.1]])
    m.add(sheet(np.stack([pol(a, R(v), v) for v in y]), outward, np.stack([np.broadcast_to(a * 3.4, (len(y), 73)), np.repeat(y[:, None], 73, 1)], -1)), "plaster", white, wear=0.5)
    m.add(lathe([(4.15, DEEP), (4.05, 0), (3.86, 1.7), (3.7, 1.72)], 48, 0.3), "stone", K.foot * 0.5)
    p, col = rubble(rng, TAU * 4.0, 2.05, 0.36, proud=0.07)
    m.add(wrap(p.move(0, -0.3, 0), 4.0, R), "stone", col)
    m.add(lathe([(2.70, 19.05), (2.86, 19.2), (2.9, 19.45), (2.9, 19.75), (2.7, 19.78)], 56, 0.4), "plaster", K.lime * 0.95)
    # two doors: at the foot, and high up from the watch room out onto the stair
    WATCH, UP = 15.35, 15.27
    IN = lambda y: R(y) - 0.32
    aw = float(angle(UP))
    door_at = (aw - PI) % TAU
    foot_door, high_door = At(m, pol(PI, 3.98, 0.1), PI), At(m, pol(aw, float(R(WATCH + 1)), WATCH), aw)

    def in_way(f, deep, far):
        def fn(p):
            q = p - f.p
            c, s = np.cos(f.yaw), np.sin(f.yaw)
            x, y, z = c * q[:, 0] - s * q[:, 2], q[:, 1], s * q[:, 0] + c * q[:, 2]
            return (z > -deep) & (z < far) & (np.abs(x) < 0.55) & ((y > -0.05) & (y < 1.43) | (np.hypot(x, y - 1.43) < 0.55) & (y > 0))
        return fn
    home.trim(m, in_way(foot_door, 0.8, 0.6), {})
    home.trim(m, in_way(high_door, 0.8, 0.3), {})
    k = np.arcsin(0.48 / 2.7)
    low = 0.5 / 3.8
    for y0, y1, a0, a1 in ((DEEP, 0.0, 0, TAU), (0.0, 2.05, PI + low, 3 * PI - low), (2.05, WATCH - 0.1, 0, TAU), (WATCH - 0.1, WATCH + 1.95, aw + k, aw + TAU - k), (WATCH + 1.95, 19.9, 0, TAU)):
        a, v = np.linspace(a0, a1, 49), np.linspace(y0, y1, 2 + int((y1 - y0) / 1.8))
        block(m, sheet(np.stack([pol(a, R(q), q) for q in v]), outward))
        if y0 > DEEP:
            block(m, sheet(np.stack([pol(a, IN(q), q) for q in v]), outward), both=True)
    m.solid_cylinder((0, DEEP, 0), 3.9, 0.12 - DEEP)
    high_door.solid((0, -0.1, -0.2), (1.0, 0.2, 0.5))

    # stair: steps, the ribbon that carries them, its parapet
    n = int(round(TOP / 0.17))
    rise = TOP / n
    for i in range(n):
        y0, y1 = i * rise, (i + 1) * rise
        a0, a1 = angle(y0), angle(y1)
        rr = np.linspace(R(y0) - 0.05, R(y0) + WIDE + 0.06, 4)
        dip = V(0, 0.010, 0.012, 0) * rng.uniform(0.6, 1.3)
        q0, q1, q2 = pol(a0, rr, y0 - 0.03), pol(a0 - 0.006, rr, y1 - dip), pol(a1 + 0.004, rr, y1 - dip * 0.6)
        step = sheet([q0, q1], pol(a0 - PI / 2, 1, 0)).merge(sheet([q1, q2], (0, 1, 0)))
        m.add(step.shift_uv(rng.uniform(0, 5), rng.uniform(0, 5)), "stone", tone(rng, K.coping, 0.1))
    N = 150
    t = np.linspace(A0 - 0.02, A1, N)
    lvl = climb(t)
    rin = R(lvl)
    rout = rin + WIDE
    wear_uv = lambda P, v: np.stack([np.broadcast_to((t * 4)[None], P.shape[:2]), np.broadcast_to(np.asarray(v)[:, None], P.shape[:2])], -1)
    walk = np.stack([pol(t, rin - 0.12, lvl - 0.02), pol(t, rout + 0.1, lvl - 0.02)])
    foot = np.linspace(A0 - 0.16, A0 - 0.02, 5)
    foot_y = climb(foot) - 0.02
    under = np.stack([pol(foot, R(0) - 0.12, foot_y), pol(foot, R(0) + WIDE + 0.1, foot_y)])
    block(m, sheet(np.concatenate([under[:, :-1], walk], 1), (0, 1, 0)))

    HIGH = 0.78
    inner = np.stack([pol(t, rout + 0.03 * k, lvl - 0.1 + (HIGH + 0.1) * k) for k in (0.0, 0.5, 1.0)])
    m.add(sheet(inner, lambda p: -outward(p), wear_uv(inner, [0, 0.4, 0.8])), "plaster", white)
    split = float(angle(3.3))  # below this the stair stands on a solid pier, above it hangs from the tower
    outer = np.stack([pol(t, rout + 0.25 + 0.03 * k, lvl + HIGH - (HIGH + 0.38) * k) for k in np.linspace(0, 1, 4)])
    m.add(sheet(outer, outward, wear_uv(outer, np.linspace(0, 1.2, 4))), "plaster", white)
    cop = [(-0.05, 0.0), (-0.05, 0.075), (-0.02, 0.10), (0.27, 0.10), (0.30, 0.075), (0.30, 0.0)]
    cp = np.stack([pol(t, rout + x, lvl + HIGH + y) for x, y in cop])
    for k in range(5):
        m.add(sheet(cp[k:k + 2], lambda p, k=k: (outward(p) * [-1, -1, 0.0, 1, 1][k]) + V(0, [0, 1, 9, 1, 0][k], 0), wear_uv(cp[k:k + 2], [0.1 * k, 0.1 * k + 0.1])), "stone", dapple(K.coping, 0.12, 0.9), wear=0.2)
    lipin = np.stack([cp[0], pol(t, rout + 0.03, lvl + HIGH - 0.01)])
    m.add(sheet(lipin, (0, -1, 0)), "stone", K.coping * 0.7)
    block(m, sheet(np.stack([pol(t, rout, lvl - 0.6), pol(t, rout, lvl + HIGH + 0.1)]), lambda p: -outward(p)))
    block(m, sheet(np.stack([pol(t, rout, lvl + HIGH + 0.1), pol(t, rout + 0.27, lvl + HIGH + 0.1)]), (0, 1, 0)))
    block(m, sheet(np.stack([pol(t, rout + 0.27, lvl + HIGH + 0.1), pol(t, rout + 0.27, np.where(t < split, DEEP, lvl - 0.6))]), outward))
    # the pier under its first turn
    s = t[t <= split + 1e-6]
    ls, ro = climb(s), R(climb(s)) + WIDE
    low = np.minimum(ls - 0.38, 9)
    x = (s - s[0]) * (R(0) + WIDE + 0.27)
    m.add(sheet(np.stack([pol(s, ro + 0.27, low), pol(s, ro + 0.30, DEEP)]), outward), "stone", K.foot * 0.5)
    p, col = rubble(rng, x[-1], 3.3, 0.36, proud=0.06)
    c = p.pos[p.idx].mean(1)
    p.idx = p.idx[c[:, 1] - 0.3 < np.interp(c[:, 0], x, low) + 0.12]
    p.pos[:, 1] = np.minimum(p.pos[:, 1] - 0.3, np.interp(p.pos[:, 0], x, low) + 0.03)
    aa = np.interp(p.pos[:, 0], x, s)
    rr = np.interp(p.pos[:, 0], x, ro) + 0.26 + p.pos[:, 2]
    yaw = aa
    nx, ny, nz = p.nrm.T
    p.pos = pol(aa, rr, p.pos[:, 1])
    p.nrm = np.stack([nz * np.sin(yaw) + nx * np.cos(yaw), ny, nz * np.cos(yaw) - nx * np.sin(yaw)], 1)
    m.add(p, "stone", col)
    end = At(m, pol(s[-1], 0, 0), s[-1] + PI / 2)  # the pier's end, a wall one can lean things against
    top_y = float(ls[-1])
    ri, re = float(R(top_y)) - 0.15, float(ro[-1]) + 0.27
    end.add(panel((-re, -ri), (DEEP, top_y - 0.3), step=0.6), "stone", K.foot * 0.5)
    p, col = rubble(rng, re - ri, top_y - 0.1, 0.34)
    end.add(p.move(-re, -0.3, -0.05), "stone", col)
    end.solid((-(re + ri) / 2, top_y / 2 - 0.9, -0.2), (re - ri, top_y + 0.4, 0.4))
    # the hanging ribbon, hollowed underneath
    g = t[t >= split - 1e-6]
    lg = climb(g)
    ri, ro = R(lg), R(lg) + WIDE + 0.28
    prof = [(1.0, -0.38), (0.93, -0.47), (0.75, -0.62), (0.5, -0.84), (0.25, -1.12), (0.08, -1.42), (-0.02, -1.75)]
    belly = np.stack([pol(g, ri + (ro - ri) * k, lg + y) for k, y in prof])
    m.add(sheet(belly, lambda p: outward(p) - V(0, 6, 0)), "plaster", dapple(K.lime * 0.96, 0.07, 2.0, 4.0))
    # a newel post at the foot
    q = At(m, pol(A0 - 0.05, R(0) + WIDE + 0.12, 0), A0 - 0.05)
    q.add(box(0.42, 1.0 - DEEP, 0.42, 0.03).move(0, (1.0 + DEEP) / 2, 0), "stone", K.foot, wear=0.8)
    q.add(box(0.52, 0.1, 0.52, 0.03).move(0, 1.04, 0), "stone", K.coping)
    q.add(sphere(0.17, 14, 9).move(0, 1.24, 0), "stone", K.coping)
    q.solid((0, 0.5, 0), (0.42, 1.3, 0.42))
    # a hand rope through rings on the tower side
    stops = np.arange(A0 + 0.25, A1 - 0.1, 0.42)
    for i, b in enumerate(stops):
        yb = climb(b) + 0.86
        if abs(b - aw) < 0.24:                     # not across the door of the watch room
            continue
        m.add(rod(pol(b, R(yb) - 0.03, yb), pol(b, R(yb) + 0.09, yb), 0.016, 5), "metal", K.iron, wear=0.8)
        m.add(tube([pol(b, R(yb) + 0.09, yb) + V(0, np.sin(k) * 0.04, 0) + pol(b, np.cos(k) * 0.04, 0) for k in np.linspace(0, TAU, 9)[:-1]], 0.009, 4, closed=True), "metal", K.iron, wear=0.8)
        if i and abs(stops[i - 1] - aw) >= 0.24 and not stops[i - 1] < aw < b:
            w = np.linspace(stops[i - 1], b, 8)
            yy = climb(w) + 0.86 - 0.28 * (w - w[0]) * (w[-1] - w) / (0.21**2) * 0.35
            m.add(tube(pol(w, R(yy) + 0.09, yy), 0.018, 5, caps=False), "rope", C.cord)

    # gallery: a timber deck on struts, open where the stair comes up
    OUT, OPEN = 4.62, 1.30
    b0, b1 = A1, A1 - OPEN + TAU
    boards = 78
    for i in range(boards):
        u, v = b0 + (b1 - b0) * i / boards, b0 + (b1 - b0) * (i + 1) / boards - 0.004
        o = OUT + rng.uniform(-0.03, 0.03)
        lift = rng.uniform(-0.006, 0.004)
        q = [pol(u, 2.7, TOP + lift), pol(v, 2.7, TOP + lift), pol(u, o, TOP + lift), pol(v, o, TOP + lift)]
        uv = np.array([[[0, 0], [0, 0.25]], [[1.9, 0], [1.9, 0.33]]]) + rng.uniform(0, 6)
        plank = sheet([[q[0], q[1]], [q[2], q[3]]], (0, 1, 0), uv).merge(sheet([[q[2], q[3]], [q[2] - V(0, 0.07, 0), q[3] - V(0, 0.07, 0)]], pol((u + v) / 2, 1, 0), uv))
        m.add(plank, "wood", tone(rng, K.weathered, 0.16))
    w = np.linspace(b0, b1, 60)
    m.add(sheet(np.stack([pol(w, 2.7, TOP - 0.07), pol(w, OUT, TOP - 0.07)]), (0, -1, 0)), "wood", K.plank * 0.8)
    floor = sheet(np.stack([pol(w, 2.6, TOP), pol(w, OUT, TOP)]), (0, 1, 0)).merge(cylinder(2.7, 0.3, 40).move(0, TOP - 0.3, 0), sheet(np.stack([pol(w, 2.6, TOP - 0.12), pol(w, OUT, TOP - 0.12)]), (0, -1, 0)))
    block(m, floor)
    for e in (b0, b1):
        m.add(beam([pol(e, 2.6, TOP - 0.13), pol(e, OUT, TOP - 0.13)], 0.12, 0.24), "wood", K.timber)
    for r, d in ((3.45, 0.16), (4.4, 0.18)):
        m.add(beam(pol(np.linspace(b0, b1, 40), r, TOP - 0.32), 0.14, d), "wood", K.timber)
    count = 17
    for i in range(count):
        b = b0 + 0.06 + (b1 - b0 - 0.12) * i / (count - 1)
        m.add(beam([pol(b, 2.6, TOP - 0.17), pol(b, 4.66, TOP - 0.17)], 0.13, 0.17), "wood", tone(rng, K.timber))
        m.add(beam([pol(b, 2.72, TOP - 1.75), pol(b, 3.5, TOP - 1.05), pol(b, 4.32, TOP - 0.42)], 0.13, 0.15, pol(b, -1, 0.8)), "wood", tone(rng, K.timber))
        m.add(box(0.2, 0.42, 0.14, 0.02).rot_y(b).at(pol(b, 2.79, TOP - 1.78)), "stone", K.coping)
    # railings
    posts = 24
    rim = np.linspace(b0 + 0.02, b1 - 0.02, posts + 1)
    for b in rim:
        m.add(box(0.09, 1.02, 0.09, 0.01).move(0, 0.42, 0).rot_y(b).at(pol(b, 4.5, TOP)), "wood", tone(rng, K.timber))
        m.add(box(0.12, 0.04, 0.12, 0.012).move(0, 0.95, 0).rot_y(b).at(pol(b, 4.5, TOP)), "metal", K.copper_dark, wear=1.0)
    fine = np.linspace(b0, b1, posts * 3 + 1)
    for h, d in ((0.84, 0.075), (0.45, 0.045), (0.14, 0.045)):
        m.add(beam(pol(fine, 4.5, TOP + h), 0.05, d), "wood", K.timber)
    well = np.linspace(b1 - TAU, b0, 14)
    inner_posts = np.linspace(b1 - TAU, b0 - 0.05, 6)
    for b in inner_posts:
        m.add(box(0.08, 1.0, 0.08, 0.01).move(0, 0.42, 0).rot_y(b).at(pol(b, 2.76, TOP)), "wood", tone(rng, K.timber))
    for h in (0.84, 0.45):
        m.add(tube(pol(well, 2.76, TOP + h), 0.02, 5), "rope", C.cord)
    for h, d in ((0.84, 0.075), (0.45, 0.045), (0.14, 0.045)):
        m.add(beam([pol(b1, 2.76, TOP + h), pol(b1, 4.5, TOP + h)], 0.05, d), "wood", K.timber)
    m.add(box(0.08, 1.0, 0.08, 0.01).move(0, 0.42, 0).rot_y(b1).at(pol(b1, 3.6, TOP)), "wood", K.timber)
    fence = lambda path: block(m, sheet(np.stack([path - V(0, 0.1, 0), path + V(0, 1.0, 0)]), (0, 0, 1)), both=True)
    fence(pol(fine, 4.46, TOP))
    fence(pol(well[:-1], 2.76, TOP))
    fence(np.stack([pol(b1, 2.76, TOP), pol(b1, 4.46, TOP)]))

    # lamp room: a ring of posts under a copper bell
    m.add(lathe([(2.72, TOP - 0.02), (2.7, TOP + 0.012), (1.72, TOP + 0.014)], 56, 0.4), "stone", K.coping, wear=0.6)
    m.add(lathe([(1.72, TOP + 0.014), (1.6, TOP + 0.014)], 56), "metal", K.brass, wear=0.6)
    m.add(lathe([(1.6, TOP + 0.014), (0, TOP + 0.016)], 56), "stone", K.foot * 0.8, wear=0.7)
    ph = A1 + PI / 8 + 0.2
    for i in range(8):
        b = ph + i * TAU / 8
        m.add(box(0.34, 0.2, 0.34, 0.03).move(0, 0.1, 0).rot_y(b).at(pol(b, 2.0, TOP)), "stone", K.coping)
        m.add(box(0.19, 3.45, 0.19, 0.02).move(0, 1.72, 0).rot_y(b).at(pol(b, 2.0, TOP)), "wood", tone(rng, K.timber))
        m.solid_cylinder(pol(b, 2.0, TOP), 0.13, 3.4)
        q = At(m, pol(b, 2.0, TOP + 3.45), b)
        for k in (-1, 1):
            q.add(beam([(0, -0.75, 0), (k * 0.26, -0.3, 0), (k * 0.62, -0.05, 0)], 0.09, 0.1, (0, 0, 1)), "wood", tone(rng, K.timber))
        q.add(beam([(0, -0.6, 0.05), (0, -0.2, 0.4), (0, 0.05, 1.0)], 0.1, 0.11), "wood", tone(rng, K.timber))
        c = ph + (i + 1) * TAU / 8
        m.add(beam([pol(b, 2.0, TOP + 3.42), pol(c, 2.0, TOP + 3.42)], 0.2, 0.2), "wood", tone(rng, K.timber))
        if i % 2 == 0:  # a low lattice on every second side
            for h, d in ((0.62, 0.06), (0.14, 0.05)):
                m.add(beam([pol(b, 2.0, TOP + h), pol(c, 2.0, TOP + h)], 0.06, d), "wood", K.timber)
            for k in range(1, 8):
                e = pol(b, 2.0, TOP) * (1 - k / 8) + pol(c, 2.0, TOP) * k / 8
                m.add(box(0.03, 0.46, 0.03).at(e + V(0, 0.38, 0)), "wood", K.timber)
            fence(np.stack([pol(b, 2.0, TOP - 0.4), pol(c, 2.0, TOP - 0.4)]))
    eave = TOP + 3.42
    m.add(bell([(0, eave + 0.55), (1.2, eave + 0.45), (1.9, eave + 0.14), (3.22, eave + 0.02)], 8, 0.16, 64), "wood", K.plank)
    for i in range(32):
        b = ph + i * TAU / 32
        up = 0.16 * abs(np.cos(b * 4)) ** 3
        m.add(beam([pol(b, 1.7, eave + 0.1), pol(b, 3.12, eave - 0.04 + up * 0.8)], 0.06, 0.09), "wood", tone(rng, K.timber))
    skin = [(3.2, eave + 0.02), (3.27, eave + 0.05), (3.27, eave + 0.12), (3.0, eave + 0.22), (2.65, eave + 0.42), (2.42, eave + 0.68), (2.3, eave + 0.98), (2.27, eave + 1.3),
            (2.18, eave + 1.7), (1.96, eave + 2.1), (1.6, eave + 2.45), (1.15, eave + 2.7), (0.65, eave + 2.85), (0.3, eave + 2.9), (0.22, eave + 3.05), (0.0, eave + 3.06)]
    m.add(bell(skin, 8, 0.16, 64), "metal", dapple(K.copper, 0.3, 0.9, 2.0, K.copper_dark), wear=1.0)
    for i in range(16):
        b = i * TAU / 16
        k = abs(np.cos(b * 4)) ** 3
        rib = [pol(b, r * (1 + 0.05 * k * (r / 3.27) ** 4) + 0.01, y + 0.16 * k * (r / 3.27) ** 4 + 0.01) for r, y in skin[2:-2]]
        m.add(tube(rib, 0.032 if i % 2 else 0.05, 5), "metal", K.copper_dark, wear=1.0)
    m.add(lathe([(0, 0), (0.24, 0), (0.12, 0.1), (0.09, 0.22), (0.2, 0.36), (0.22, 0.48), (0.14, 0.62), (0.05, 0.7), (0.03, 0.95), (0.0, 0.95)], 18, 0.8).move(0, eave + 3.02, 0), "metal", K.brass, wear=0.35)
    m.add(rod((0, eave + 3.9, 0), (0, eave + 5.1, 0), 0.022, 6), "metal", K.iron, wear=0.7)
    vane = At(m, (0, eave + 4.75, 0), 0.7)  # a whale turns with the wind up there
    whale = [(-0.62, 0.02), (-0.45, -0.10), (-0.1, -0.14), (0.25, -0.08), (0.5, 0.05), (0.66, 0.02), (0.82, 0.12), (0.68, 0.13), (0.72, 0.27), (0.54, 0.13), (0.3, 0.10), (0.0, 0.15), (-0.35, 0.15), (-0.58, 0.10)]
    vane.add(extrude(whale, 0.03, 0.006).move(0, 0, -0.015), "metal", K.copper_dark, wear=0.9)

    # windows beside the stair, a door at the foot
    for yy, da in ((3.2, 0.1), (6.6, 0), (10.0, 0), (13.4, 0), (16.6, 0)):
        b = float(angle(yy)) + da
        porthole(At(m, pol(b, float(R(yy + 1.4)), yy + 0.95), b), 0.62, 1.05, rng)
    lookout = (5.0, WATCH + 1.0)                   # and one over the desk of whoever keeps watch
    porthole(At(m, pol(lookout[0] + PI, float(R(lookout[1] + 0.45)), lookout[1]), lookout[0] + PI), 0.62, 1.05, rng)
    front = At(m, (0, 0, 0), PI)
    d = foot_door
    _tower_way(d, H, "", rng, 0.42, 0.22, K.copper_dark * 1.1)
    _tower_way(high_door, H, "_2", rng, 0.42, 0.05, K.copper_dark * 1.1, opens=1.8)
    d.add(box(1.5, 0.35, 0.7, 0.03, grain=0).move(0, -0.18, 0.5), "stone", K.coping)
    d.solid((0, -0.15, 0.45), (1.5, 0.3, 0.7))
    hood = Slope(0.95, 0.95, 0.8, 2.75, 2.35, 0.2, 0.08, 0.02)
    tiled(d, hood, rng, pitch=0.25, seg=3)
    boards_under(d, hood, rng, rafters=0.35)
    for k in (-1, 1):
        verge(d, hood, k)
        d.add(beam([(k * 0.78, 1.75, 0.05), (k * 0.78, 2.1, 0.3), (k * 0.78, 2.3, 0.66)], 0.08, 0.09), "wood", K.timber)
    lantern(d.sub((0.72, 2.24, 0.62)), 0.13, 0.28, light=0.9)
    barrel(front.sub((-1.55, 0, 4.35)), 0.3, 0.7)
    barrel(front.sub((-2.15, 0, 4.0)), 0.26, 0.6, tone(rng, K.weathered))
    coil(front.sub((-1.55, 0.7, 4.35)), 0.2, 4)
    broom(front.sub((1.0, 0.02, 4.18), PI), 0.16)
    firewood(end.sub((-re + 0.1, 0, 0.02)), 1.35, 0.75, rng)
    # a fog bell and a pale pennant under the lamp
    bb = ph + TAU / 16 * 3
    bl = At(m, pol(bb, 2.75, eave - 0.05), bb)
    bl.add(lathe([(0.17, -0.42), (0.15, -0.36), (0.11, -0.2), (0.09, -0.1), (0.05, -0.05), (0.0, -0.04)], 16, 0.8), "metal", K.bronze, wear=0.4)
    bl.add(lathe([(0.14, -0.36), (0.09, -0.1), (0, -0.08)], 12).invert(), "metal", K.bronze * 0.3, wear=1)
    bl.add(rod((0, 0.05, 0), (0, -0.05, 0), 0.012, 5), "rope", C.cord)
    bl.add(rod((0, -0.1, 0), (0, -0.62, 0), 0.007, 4), "rope", C.cord)

    m.mark("beacon", (0, TOP + 0.016, 0))
    m.mark("door", pol(PI, 5.1, 0.0), 0)
    m.mark("stair", pol(A0 - 0.2, R(0) + WIDE / 2, 0.0), A0 - PI / 2 - PI)
    m.mark("top", pol(A1 + 0.12, 3.55, TOP), A1 + 0.12 - PI)
    ports = [(float(angle(yy)) + da - PI, yy + 0.95) for yy, da in ((3.2, 0.1), (6.6, 0), (10.0, 0), (13.4, 0), (16.6, 0))]
    _tower_inside(H, np.random.default_rng(1101), IN, ports + [lookout], WATCH, door_at)
    return H.save(rays=32)


def porthole(at, w, h, rng, glow=0.2, light=0.0):
    """a small arched window in a thick wall; the origin is its sill"""
    a = [(-w / 2 - 0.1, -0.1), (w / 2 + 0.1, -0.1)] + arc(0, h - w / 2, w / 2 + 0.1, 0, PI, 12)
    i = [(-w / 2, 0), (w / 2, 0)] + arc(0, h - w / 2, w / 2, 0, PI, 12)
    at.add(extrude(a, 0.3, 0.02, holes=[i[::-1]]).move(0, 0, -0.17), "stone", K.coping)
    at.add(extrude(i, 0.02).move(0, 0, 0.0), "paper", K.paper, glow=glow, phase=rng.uniform())
    at.add(box(w + 0.32, 0.08, 0.26, 0.02, grain=0).move(0, -0.1, 0.08), "stone", K.coping * 0.9)
    at.add(box(0.03, h, 0.03).move(0, h / 2, 0.035), "wood", K.timber)
    for k in (0.33, 0.66):
        at.add(box(w, 0.03, 0.03).move(0, h * k, 0.035), "wood", K.timber)
    if light:
        at.lamp("window", (0, h * 0.4, 0.5), energy=light, reach=5.0)


# ---------------------------------------------------------------- the mirror


def mirror():
    m, _, f = build("mirror", 5)
    m.add(lathe([(0.0, DEEP * 0.2), (0.66, DEEP * 0.2), (0.66, 0.08), (0.62, 0.12), (0, 0.12)], 32, 0.4), "stone", K.foot, wear=0.0)
    m.add(lathe([(0, 0.12), (0.5, 0.12), (0.55, 0.16), (0.55, 0.34), (0.5, 0.38), (0.2, 0.4), (0.16, 0.46), (0, 0.46)], 32, 0.4), "stone", K.coping)
    m.add(lathe([(0.545, 0.22), (0.565, 0.23), (0.565, 0.27), (0.545, 0.28)], 32), "metal", K.brass, wear=0.5)
    for i in range(12):
        m.add(box(0.03, 0.05, 0.02, 0.004).move(0, 0.095, 0.64).rot_y(i * TAU / 12), "metal", K.brass, wear=0.5)
    H, R = 1.36, 0.75
    m.add(lathe([(0, 0), (0.09, 0), (0.07, 0.05), (0.06, 0.14), (0, 0.14)], 16).move(0, 0.44, 0), "metal", K.bronze, wear=0.7)
    fork = [V(np.sin(a) * (R + 0.1), H - np.cos(a) * (R + 0.1), 0) for a in np.linspace(-PI / 2, PI / 2, 25)]
    f.add(tube(fork, lambda u: 0.045 + 0.022 * np.sin(u * PI) ** 3, 8), "metal", K.bronze * 0.6, wear=0.8)
    for k in (-1, 1):
        f.add(rod((k * (R - 0.02), H, 0), (k * (R + 0.18), H, 0), 0.028, 8), "metal", K.brass, wear=0.4)
        f.add(sphere(0.055, 10, 7).move(k * (R + 0.19), H, 0), "metal", K.brass, wear=0.4)
    tip = lambda p: p.rot_x(PI / 2).move(0, H, 0)
    f.add(tip(lathe([(0, 0.052), (R - 0.07, 0.046)][::-1], 56, 1)), "metal", hexcol(0xF0D6A0), wear=0.0)
    f.add(tip(lathe([(R, -0.03), (R + 0.02, 0.0), (R + 0.015, 0.05), (R - 0.02, 0.075), (R - 0.06, 0.066), (R - 0.07, 0.044)], 56, 0.9)), "metal", K.bronze, wear=0.5)
    f.add(tip(lathe([(0.0, -0.09), (0.09, -0.08), (0.12, -0.05), (0.3, -0.045), (0.32, -0.065), (0.35, -0.065), (0.37, -0.045), (0.55, -0.04), (0.57, -0.06), (0.6, -0.06), (0.62, -0.035), (R, -0.03)], 48, 0.4)), "metal",
          K.bronze * 0.75, wear=0.7)
    for i in range(16):
        a = i * TAU / 16
        f.add(tip(icosphere(0).scale(0.028).move(np.cos(a) * 0.46, -0.05, np.sin(a) * 0.46)), "metal", K.brass * 0.8, wear=0.6)
    # the bar to push it round by, behind the disc
    for k in (-1, 1):
        f.add(tube(curve([(k * 0.12, 0.42, 0), (k * 0.2, 0.5, -0.3), (k * 0.2, 0.86, -0.56), (k * 0.2, 0.98, -0.6)], 5), 0.022, 7), "metal", K.bronze * 0.6, wear=0.8)
    f.add(rod((-0.42, 0.98, -0.6), (0.42, 0.98, -0.6), 0.032, 10), "wood", K.weathered)
    for k in (-1, 1):
        f.add(lathe([(0.034, -0.05), (0.042, -0.03), (0.042, 0.03), (0.034, 0.05)], 10).rot_z(PI / 2).move(k * 0.3, 0.98, -0.6), "rope", C.cord)
    m.solid_cylinder((0, 0, 0), 0.6, 0.4)
    f.solid((0, H, 0), (1.7, 1.7, 0.16))
    f.mark("grip", (0, 0, -0.95))
    f.mark("face", (0, H, 0.06))
    return m.save(rays=40, far=1.0)


# ---------------------------------------------------------------- the observatory


def telescope(at, length=7.4, back=1.6):
    """a brass tube looking along +z, its pivot at the origin"""
    q = lambda p: p.rot_x(PI / 2).move(0, 0, -back)
    r = 0.30
    at.add(q(lathe([(0, 0), (0.13, 0), (0.13, 0.35), (0.2, 0.4), (0.2, 0.9), (r, 1.0), (r, length - 1.1), (r + 0.09, length - 1.0), (r + 0.09, length), (r + 0.05, length), (r + 0.05, length - 0.12), (0, length - 0.12)], 28, 0.4)),
           "metal", K.brass, wear=0.4)
    for y in (0.42, 1.02, 2.4, 4.2, length - 1.02, length - 0.04):
        w = r + 0.03 if 1 < y < length - 1.2 else (0.22 if y < 1 else r + 0.11)
        at.add(q(lathe([(w - 0.05, y - 0.05), (w, y - 0.04), (w, y + 0.04), (w - 0.05, y + 0.05)], 28, 0.4)), "metal", K.bronze, wear=0.5)
    at.add(q(lathe([(r + 0.04, length - 0.10), (0.2, length - 0.05), (0, length - 0.03)], 28)), "paint", V(0.02, 0.05, 0.075))
    at.add(q(cylinder(0.055, 2.3, 12).move(0, 0.8, 0)).move(0, 0.4, 0), "metal", K.brass, wear=0.5)


def _observatory_things(H, r, rng, IN, FOOT, LOFT, F, T):
    """Heng lives here: writes below, sleeps and looks up above"""
    import home
    Y, G = FOOT + 0.022, LOFT + 0.004
    at_wall = lambda a, y=Y, d=0.02: r.sub(((IN - d) * np.sin(a), y, (IN - d) * np.cos(a)), a + PI)
    mid = r.sub((0, Y, 0))
    F.bookshelf(mid, rng, curve_=(IN - 0.03, -1.46, -1.10), h=2.0)
    F.bookshelf(mid, rng, curve_=(IN - 0.03, -2.32, -1.94), h=2.3, boards=6)
    F.chest(at_wall(-0.55), rng)
    F.umbrella_stand(at_wall(0.40, d=0.25), rng)
    # the desk under a window, and what lies on it
    d = at_wall(0.85)
    F.rug(d.sub((0, 0, 1.1)), rng, 2.2, 1.5)
    F.desk(d, rng, 1.5, 0.66)
    F.chair(d.sub((0.1, 0, 1.0), PI - 0.25), rng)
    T.oil_lamp(d.sub((0.6, 0.68, 0.2)), rng)
    r.mark("look_1", (np.sin(0.85) * 4.1, FOOT, np.cos(0.85) * 4.1), 0.85 + PI)
    F.tall_clock(at_wall(1.17), rng, hour=(10, 9))
    r.mark("look_2", (np.sin(1.17) * 4.5, FOOT, np.cos(1.17) * 4.5), 1.17 + PI)
    T.scroll_jar(at_wall(1.70, d=0.25), rng, 8)
    # boxes in a row, each fits into the next
    t = r.sub((np.sin(-1.25) * 2.6, Y, np.cos(-1.25) * 2.6), 0.4)
    F.rug(t, rng, 2.1, 2.1, shape="round", style="medallion")
    F.round_table(t, rng, 0.5, 0.62)
    x = -0.30
    for i, q in enumerate((0.22, 0.16, 0.115, 0.08, 0.05)):
        F.casket(t.sub((x + q / 2, 0.625, 0.10 - 0.10 * (i % 2)), 0.2 * (i % 3 - 1)), rng, q, q * 0.72, q * 0.8, (K.timber, K.plank, K.weathered, K.pale, K.timber)[i])
        x += q + 0.02
    T.tea_set(t.sub((0.02, 0.625, -0.25), 2.9), rng, 2)
    F.stool(t.sub((0.75, 0, 0.25)), rng)
    F.stool(t.sub((-0.45, 0, -0.68)), rng, style="square")
    r.mark("look_3", t.p, 0)
    # under the stair
    crate(r.sub((4.45 * np.sin(3.42), Y, 4.45 * np.cos(3.42)), 3.42), 0.5, 0.42, 0.4, rng=rng)
    basket(r.sub((4.3 * np.sin(3.62), Y, 4.3 * np.cos(3.62))), 0.22, 0.3, rng)
    # lamps under the gallery
    for a, q in ((0.72, 3.9), (-1.35, 3.9)):
        T.ceiling_lamp(r.sub((q * np.sin(a), LOFT - 0.07, q * np.cos(a))), rng, "drum", 0.35, light=0.9)
    # above: a bed, books, a cushion
    b = 2.28                                      # at the far end, where nobody has to pass
    bed = r.sub(((IN - 0.52) * np.sin(b), G, (IN - 0.52) * np.cos(b)), b - PI / 2)
    F.bed(bed.sub((0, 0, -0.95)), rng, 0.9, 1.85, 0.34)
    r.mark("bed_1", ((IN - 0.52) * np.sin(b), G + 0.42, (IN - 0.52) * np.cos(b)), b - PI / 2)
    e = 0.55
    f = r.sub(((IN - 0.55) * np.sin(e), G, (IN - 0.55) * np.cos(e)), e + PI)
    F.rug(f, rng, 1.7, 1.0, style="stripe")
    F.low_table(f.sub((0.35, 0, -0.1)), rng, 0.8, 0.45, 0.28)
    T.open_book(f.sub((0.28, 0.285, -0.08)), rng)
    T.candle(f.sub((0.62, 0.285, -0.18)), rng, light=0.5)
    T.books(f.sub((-0.15, 0, -0.32)), rng, 6, floor=True)
    F.pillow(f, 0.5, 0.12, 0.5, -0.45, 0.01, 0.1, K.blue)
    r.mark("seat_1", (((IN - 0.65) * np.sin(e + 0.10)), G + 0.1, (IN - 0.65) * np.cos(e + 0.10)), e + PI)
    F.bookshelf(r.sub((0, G, 0)), rng, curve_=(IN - 0.03, 1.15, 1.45), h=1.2, boards=3)
    T.scroll_jar(at_wall(1.68, G, 0.25), rng, 6)
    for a in (0.0, 0.85, -1.7):
        home.daylight(r, (np.sin(a) * 3.0, FOOT + 1.9, np.cos(a) * 3.0), 0.8, 6.0)
    home.daylight(r, (np.sin(0.72) * 2.0, LOFT + 3.2, np.cos(0.72) * 2.0), 1.6, 8.0)


def _kitchen_things(H, k, rng, hx, hz, AF, AT, F, T):
    import home
    Y = AF + 0.022
    s = k.sub((0.85, Y, -hz + 0.21))
    F.cook_stove(s, rng, 1.1, 0.68, 0.62, up=3.0 - AF)
    T.pans(k.sub((-0.45, AF + 1.75, -hz + 0.22)), rng, 0.8)
    c = k.sub((-0.75, Y, -hz + 0.21))
    F.shelf(c, rng, 0.9, 0.95, 3, ("jars", "bowls", "baskets"))
    T.spice_jars(c.sub((0, 0.955, 0.12)), rng, 7, 0.115, "茶茶茶茶茶茶水")
    k.mark("look_4", (-0.75, AF, -hz + 0.7), PI)
    w = k.sub((hx - 0.55, Y, 0.35), -PI / 2)
    F.high_table(w, rng, 0.85, 0.6, 0.62)
    T.plate(w.sub((0.12, 0.625, 0.03)), rng, "buns")
    T.bowls(w.sub((-0.25, 0.625, 0)), rng, 3)
    F.stool(w.sub((0.0, 0, 0.52)), rng)
    k.mark("seat_2", (hx - 1.07, Y + 0.38, 0.35), PI / 2)
    F.wash_stand(k.sub((-0.95, Y, hz - 0.21), PI), rng, back=0.8)
    T.ceiling_lamp(k.sub((0.0, 2.95, 0.0)), rng, "drum", 0.25, light=0.8, reach=5.0)
    home.daylight(k, (-0.4, 1.9, 0.5), 0.5, 4.0)


def observatory():
    """a round house under a copper dome, and the astronomer's kitchen beside it. Both can be entered, see home.py"""
    import furniture as F
    import home
    import trifles as T
    H = home.Home("observatory", 21)
    m, rng, h = H.m, H.rng, H.h
    R, FOOT, TOP, THICK = 5.3, 0.55, 4.25, 0.3
    IN = R - THICK
    LOFT = 3.62                                   # height of the gallery under the dome
    white = dapple(K.lime, 0.07, 2.4, 2.0)
    away = 1.942                                  # where the kitchen joins on
    rounds = (0.85, -0.85, 1.45, -1.7, -2.55)      # the round windows
    # foot, wall, cornice
    h.add(lathe([(6.3, DEEP), (6.25, FOOT - 0.03), (6.2, FOOT - 0.02)], 64, 0.4), "stone", K.foot * 0.5)
    p, col = rubble(rng, TAU * 6.25, FOOT + 0.35, 0.36, proud=0.05)
    h.add(wrap(p.move(0, -0.38, 0), 6.25), "stone", col)
    n = 44
    for i in range(n):
        a = np.linspace(i, i + 1 - 0.02, 4) * TAU / n
        q = lambda r, y: np.stack([r * np.sin(a), 0 * a + y + rng.uniform(-0.004, 0.004), r * np.cos(a)], 1)
        o = 6.36 + rng.uniform(-0.02, 0.02)
        h.add(sheet(np.stack([q(R - 0.05, FOOT), q(o, FOOT)]), (0, 1, 0)).merge(sheet(np.stack([q(o, FOOT), q(o, FOOT - 0.1)]), lambda p: p * [1, 0, 1])).shift_uv(rng.uniform(0, 5), rng.uniform(0, 5)), "stone", tone(rng, K.coping, 0.12))
    holes = [(-0.62, FOOT, 0.62, FOOT + 1.5), (-0.5, FOOT + 1.5, 0.5, FOOT + 1.97)]
    holes += [(away * R - 0.5, FOOT - 0.1, away * R + 0.5, FOOT + 1.95)]
    holes += [(b * R - 0.43, FOOT + 1.32, b * R + 0.43, FOOT + 2.18) for b in rounds]
    h.add(wrap(panel((-PI * R, PI * R), (FOOT, TOP), holes, bare=range(len(holes))), R), "plaster", white, wear=0.4)
    foot = lambda a0, a1: sheet(np.stack([
        np.stack([q * np.sin(np.linspace(a0, a1, 40)), np.full(40, y), q * np.cos(np.linspace(a0, a1, 40))], 1) for q, y in ((R + 0.1, FOOT), (R + 0.09, FOOT + 0.32), (R, FOOT + 0.38))]), lambda p: p * [1, 0, 1] + [0, 0.3, 0])
    for a0, a1 in ((0.78 / R, away - 0.6 / R), (away + 0.6 / R, TAU - 0.78 / R)):
        h.add(foot(a0, a1), "plaster", white, wear=0.4)
    h.add(lathe([(R, TOP - 0.02), (R + 0.1, TOP + 0.04), (R + 0.16, TOP + 0.16), (R + 0.16, TOP + 0.28), (R - 0.1, TOP + 0.3), (IN - 0.01, TOP + 0.3), (IN - 0.01, TOP + 0.29)], 72, 0.4), "plaster", K.lime * 0.95)
    m.solid_cylinder((0, DEEP, 0), 6.3, FOOT - DEEP)
    gaps = [(-0.6 / R, 0.6 / R, 2.0), (away - 0.47 / R, away + 0.47 / R, 1.93)]
    for (_, a0, _), (a1, _, _) in zip(gaps, gaps[1:] + [(gaps[0][0] + TAU, 0, 0)]):
        k = int(np.ceil((a1 - a0) / 0.3))
        for i in range(k):
            a = a0 + (a1 - a0) * (i + 0.5) / k
            w = 2 * R * np.tan((a1 - a0) / k / 2)
            h.sub((0, 0, 0), a).solid((0, (FOOT + TOP + 0.3) / 2, (R + IN) / 2), (w, TOP + 0.3 - FOOT, THICK))
    for a0, a1, high in gaps:
        h.sub((0, 0, 0), (a0 + a1) / 2).solid((0, (FOOT + high + TOP + 0.3) / 2, (R + IN) / 2), ((a1 - a0) * R + 0.1, TOP + 0.3 - FOOT - high, THICK))

    # dome: copper sheets on ribs, a slit from low down to over the top
    D = h.sub((0, TOP + 0.36, 0), 0.72)
    Rd, HALF, E0, E1 = 5.2, 0.78, np.radians(9), np.radians(77)
    copper = dapple(K.copper, 0.32, 1.7, 5.0, K.copper_dark)
    ball = lambda a, e, r=Rd: np.stack(np.broadcast_arrays(r * np.cos(e) * np.sin(a), r * np.sin(e), r * np.cos(e) * np.cos(a)), -1)
    e = np.linspace(E0, E1, 16)[:, None]
    gap = np.arcsin(HALF / (Rd * np.cos(e)))
    u = np.linspace(0, 1, 61)[None]
    a = gap + (TAU - 2 * gap) * u
    out = lambda p: p
    h_uv = lambda A, E: np.stack(np.broadcast_arrays(A * 3, E * 5), -1)
    D.add(sheet(ball(a, e), out, h_uv(a, e)), "metal", copper, wear=1.0)
    D.add(sheet(ball(a, e, Rd - 0.12), lambda p: -p, h_uv(a, e)), "wood", K.plank * 0.55)
    full = np.linspace(0, TAU, 65)[None]
    for lo, hi, k in ((0.0, E0, 3), (E1, PI / 2, 5)):
        E = np.linspace(lo, hi, k)[:, None]
        D.add(sheet(ball(full, E), out, h_uv(full, E)), "metal", copper, wear=1.0)
        D.add(sheet(ball(full, E, Rd - 0.12), lambda p: -p, h_uv(full, E)), "wood", K.plank * 0.55)
    for i in range(24):  # standing seams, and ribs inside
        b = (i + 0.5) * TAU / 24
        d = abs((b + PI) % TAU - PI)
        for lo, hi in (((0.0, E0),) if d < 0.2 else ((0.0, PI / 2 - 0.10),)):
            E = np.linspace(lo, hi, 12)
            keep = np.abs(Rd * np.cos(E) * np.sin(b)) > HALF + 0.1 if np.cos(b) > 0 else E < 9
            E = E[keep | (E <= E0 + 0.01)]
            if len(E) > 2:
                D.add(tube(ball(b, E, Rd + 0.012), 0.028, 5), "metal", K.copper_dark, wear=1.0)
        if d > 0.5 and i % 2:
            D.add(beam(ball(b, np.linspace(0, PI / 2 - 0.1, 9), Rd - 0.18), 0.09, 0.14, (0.01, 1, 0)), "wood", K.timber)
    for E in (np.radians(30), np.radians(54)):
        g = np.arcsin(HALF / (Rd * np.cos(E))) + 0.04
        D.add(tube(ball(np.linspace(g, TAU - g, 60), E, Rd + 0.005), 0.018, 4), "metal", K.copper_dark, wear=1.0)
    arcpath = lambda x, r, lo, hi, k: np.stack([np.full(k, x), np.sqrt(r * r - x * x) * np.sin(np.linspace(lo, hi, k)), np.sqrt(r * r - x * x) * np.cos(np.linspace(lo, hi, k))], 1)
    for k in (-1, 1):
        line = arcpath(k * (HALF + 0.03), Rd + 0.05, E0 - 0.02, E1 + 0.03, 20)
        D.add(beam(line, 0.13, 0.36, line * [0, 1, 1]), "metal", K.copper_dark * 0.9, wear=0.9)
    for E in (E0 - 0.01, E1 + 0.02):
        D.add(beam([(-HALF - 0.08, Rd * np.sin(E), Rd * np.cos(E)), (HALF + 0.08, Rd * np.sin(E), Rd * np.cos(E))], 0.16, 0.34, (0, np.sin(E), np.cos(E))), "metal", K.copper_dark * 0.9, wear=0.9)
    xs = np.linspace(HALF + 0.22, HALF + 1.75, 5)  # the shutter, slid aside
    lid = np.stack([arcpath(x, Rd + 0.17, E0 + 0.02, E1 - 0.05, 16) for x in xs])
    D.add(sheet(lid, out), "metal", dapple(K.copper * 1.08, 0.25, 1.2, 9.0, K.copper_dark), wear=1.0)
    for x in (xs[0], xs[2], xs[-1]):
        line = arcpath(x, Rd + 0.12, E0 + 0.02, E1 - 0.05, 16)
        D.add(beam(line, 0.07, 0.16, line * [0, 1, 1]), "metal", K.copper_dark, wear=0.9)
    for E in (E0 + 0.02, E1 - 0.05):
        line = np.array([arcpath(x, Rd + 0.12, E, E, 1)[0] for x in xs])
        D.add(beam(line, 0.07, 0.16, line), "metal", K.copper_dark, wear=0.9)
    D.add(lathe([(Rd + 0.02, 0.10), (Rd + 0.12, 0.06), (Rd + 0.14, -0.05), (Rd + 0.02, -0.07)], 72, 0.4), "metal", K.copper_dark, wear=0.9)
    for i in range(18):
        D.add(cylinder(0.07, 0.07, 10).rot_x(PI / 2).move(0, -0.01, Rd + 0.10).rot_y((i + 0.5) * TAU / 18), "metal", K.iron, wear=0.8)
    D.add(lathe([(0, 0), (0.34, 0), (0.3, 0.08), (0.12, 0.14), (0.09, 0.3), (0.17, 0.42), (0.17, 0.52), (0.05, 0.64), (0.02, 1.2), (0, 1.2)], 18, 0.6).move(0, Rd - 0.02, 0), "metal", K.brass, wear=0.4)
    under = sheet(ball(np.linspace(0, TAU, 25)[None], np.linspace(0, PI / 2, 8)[:, None], Rd - 0.1), lambda p: -p)
    block(m, under.rot_y(D.yaw).at(D.p), both=True)
    # the telescope on its pier
    D.add(cylinder(0.5, 1.75, 20, 0.36).move(0, -1.06, 0), "stone", K.coping)
    for k in (-1, 1):
        D.add(beam([(k * 0.12, 0.65, 0), (k * 0.42, 0.85, 0), (k * 0.42, 1.35, 0)], 0.12, 0.22, (0, 0, 1)), "metal", K.iron, wear=0.5)
        D.add(cylinder(0.14, 0.08, 14).rot_z(PI / 2).move(k * 0.42 + 0.04, 1.25, 0), "metal", K.brass, wear=0.4)
    tel = Model("telescope")
    telescope(At(tel))
    for kind, ps in tel.bins.items():
        for p, col, aux, _ in ps:
            D.add(p.rot_x(-np.radians(34)).move(0, 1.25, 0), kind, col, wear=aux[:, 0])
    D.lamp("lamp", (0, 2.2, 1.0), energy=1.3, reach=7.0)

    # door, steps, round windows
    d = h.sub((0, FOOT, R - 0.02))
    arch = [(0.6, 0), (0.86, 0)] + arc(0, 1.4, 0.86, 0, PI, 16) + [(-0.86, 0), (-0.6, 0)] + arc(0, 1.35, 0.6, 0, PI, 16)[::-1]
    d.add(extrude(arch, 0.54, 0.02).move(0, 0, -0.36), "stone", K.coping)
    d.add(box(1.2, 0.05, 0.56, 0.01, grain=0).move(0, 0.0, -0.09), "stone", K.coping * 0.9)
    l = H.leaf(d.sub((-0.6, 0.03, -0.02)), opens=1.9)
    home.planks(l, 1.19, 1.9, rng, K.blue * 0.9 + 0.01, arch=1.32)
    hood = Slope(1.25, 1.25, 1.05, 2.8, 2.38, 0.2, 0.1, 0.02)
    tiled(d, hood, rng, pitch=0.25, seg=4)
    boards_under(d, hood, rng, rafters=0.38)
    for k in (-1, 1):
        verge(d, hood, k)
        d.add(beam([(k * 1.05, 1.7, 0.02), (k * 1.05, 2.12, 0.3), (k * 1.05, 2.36, 0.88)], 0.09, 0.1), "wood", K.timber)
    lantern(d.sub((0.98, 2.24, 0.9)), 0.14, 0.32, light=1.0)
    steps(h.sub((0, 0, 6.3)), 2.3, FOOT, 3, rng)
    for b in rounds:
        w = h.sub((np.sin(b) * (R - 0.02), FOOT + 1.75, np.cos(b) * (R - 0.02)), b)
        w.add(lathe([(0.42, -0.30), (0.42, 0.11), (0.49, 0.15), (0.58, 0.15), (0.62, 0.12), (0.62, -0.12)][::-1], 28, 0.4).rot_x(PI / 2), "stone", K.coping)
        w.add(lathe([(0.45, 0.05), (0, 0.05)], 28).rot_x(PI / 2), "paper", K.paper, glow=0.2, phase=rng.uniform())
        for k in (0, PI / 2):
            w.add(box(0.94, 0.035, 0.04).move(0, 0, 0.075).rot_z(k), "wood", K.timber)
        w.add(tube([V(np.cos(q) * 0.24, np.sin(q) * 0.24, 0.072) for q in np.linspace(0, TAU, 21)[:-1]], 0.014, 5, closed=True), "wood", K.timber)

    # annex with a chimney
    an = h.sub((6.35, 0, -2.43), 0.35)
    hx, hz, AF, AT = 1.75, 1.5, 0.45, 2.7
    before = {k: len(v) for k, v in m.bins.items()}
    plinth(an, hx, hz, AF, rng)
    f = gable_roof(an, hx, hz, 3.75, 2.75, rng, over=0.38, curl=0.1, solid=False)
    walls(an, hx, hz, AF, AT, rng, front=[("way", 0.75, 0.9, 1.85, None), ("win", -0.7, 0.85, 0.8, 0.75, dict(light=0.8))], right=[("win", 0, 0.9, 0.9, 0.7, dict(style="bars"))],
          left=[("way", 0, 0.94, 2.05, None)], roof=f, plaster=K.lime, solid=False)
    home.hollow(an, hx, hz, AF, AT, [("front", 0.75, 0.9, 1.85), ("left", None)])
    home.under_roof(an, hx, f, hz + 0.38, hz + 0.38, AT)
    home.trim(m, lambda p: (np.hypot(p[:, 0], p[:, 2]) < IN + 0.06) & (p[:, 1] > FOOT - 0.1), before)
    home.way_in(an.sub((0, 0, hz)), 0.75, 0.9, 1.85, rng, AF)
    l = H.leaf(an.sub((0.31, FOOT + 0.05, hz - 0.03)), "_2", opens=1.75)
    home.planks(l, 0.88, AF + 1.84 - FOOT - 0.05, rng)
    chimney = an.sub((0.9, 0, -0.75))
    chimney.add(box(0.5, 2.1, 0.5, 0.03).move(0, 3.9, 0), "plaster", white, wear=0.4)
    chimney.add(box(0.62, 0.1, 0.62, 0.02).move(0, 4.95, 0), "stone", K.coping)
    for k in (-1, 1):
        chimney.add(box(0.08, 0.24, 0.5, 0.01).move(k * 0.2, 5.1, 0), "stone", K.coping)
    chimney.add(box(0.66, 0.08, 0.66, 0.02).move(0, 5.26, 0), "tile", K.tile)
    firewood(an.sub((1.95, 0.0, 0.2), PI / 2), 1.1, 0.8, rng)

    # an armillary sphere on a stone by the steps, and what astronomers leave outside
    s = h.sub((-2.35, FOOT, 5.75))
    s.add(lathe([(0, 0), (0.26, 0), (0.24, 0.1), (0.15, 0.16), (0.13, 0.6), (0.2, 0.68), (0.2, 0.74), (0, 0.74)], 16, 0.4), "stone", K.coping)
    ringed = lambda r, t: tube([V(np.cos(q) * r, 0, np.sin(q) * r) for q in np.linspace(0, TAU, 29)[:-1]], t, 6, closed=True, oval=(1.8, 0.8))
    c = (0, 1.2, 0)
    for r, t, ax, an2, col in ((0.42, 0.014, (1, 0, 0), PI / 2, K.brass), (0.42, 0.012, (0, 0, 1), 0.41, K.brass), (0.39, 0.012, (0, 0, 1), -0.05, K.bronze), (0.36, 0.010, (1, 0, 0.3), 1.0, K.brass)):
        s.add(ringed(r, t).turn(rot(ax, an2)).at(c), "metal", col, wear=0.35)
    s.add(sphere(0.09, 12, 8).at(c), "metal", K.bronze, wear=0.5)
    s.add(rod((-0.2, 0.75, 0), (0.2, 1.65, 0), 0.01, 6), "metal", K.iron, wear=0.5)
    s.add(cylinder(0.05, 0.1, 10).move(0, 0.72, 0), "metal", K.bronze, wear=0.5)
    s.post((0, 0, 0), 0.26, 1.6)
    seat = h.sub((2.9, FOOT, 5.1), 0.52)
    seat.add(box(1.3, 0.07, 0.38, 0.015).move(0, 0.42, 0), "wood", K.weathered)
    for k in (-1, 1):
        seat.add(box(0.08, 0.4, 0.32, 0.01).move(k * 0.5, 0.2, 0), "wood", K.plank)
    seat.solid((0, 0.22, 0), (1.3, 0.45, 0.38))
    for i in range(4):
        seat.add(rod((-0.35 + i * 0.045, 0.49 + (i % 2) * 0.05, -0.12), (0.1 + i * 0.04, 0.49 + (i % 2) * 0.05, 0.14 - i * 0.03), 0.028, 8), "paint", tone(rng, K.linen, 0.1), wear=0.9)
    broom(h.sub((1.35, FOOT, R + 0.2), PI + 0.24), 0.15)
    plant(h.sub((-1.25, FOOT, 5.75)), rng, 0.17, 0.42, bloom=V(0.55, 0.55, 0.62))
    for x, z, r in ((-3.7, 4.25, 0.24), (-4.15, 3.85, 0.19)):
        jar(h.sub((x, FOOT, z)), r, r * 2.1)
    # a ladder up to the dome
    l = h.sub((-5.0, FOOT, -1.95), -PI / 2 - 0.35)
    for k in (-1, 1):
        l.add(rod((k * 0.24, 0, 0.95), (k * 0.2, 4.05, 0.22), 0.032, 6), "wood", K.pale)
    for i in range(12):
        t = (i + 0.7) / 12.6
        l.add(rod((-0.25, 4.05 * t, 0.95 - 0.73 * t), (0.25, 4.05 * t, 0.95 - 0.73 * t), 0.02, 5), "wood", K.weathered)
    # ---- the round room
    r = H.r
    lime = dapple(K.lime * 0.92, 0.06, 2.0, 4.0)
    inner = [(x0 * IN / R, y0, x1 * IN / R, y1) for x0, y0, x1, y1 in holes]
    r.add(wrap(panel((-PI * IN, PI * IN), (FOOT, TOP + 0.3), inner, bare=range(len(inner))).invert(), IN), "plaster", lime)
    oak = hexcol(0x8F6D4C)
    home.disc_boards(r, IN + 0.02, FOOT + 0.02, rng, oak)
    for b in rounds:                              # a wooden rim round each window, that hides the square hole behind it
        w = r.sub((np.sin(b) * (IN - 0.03), FOOT + 1.75, np.cos(b) * (IN - 0.03)), b + PI)
        w.add(lathe([(0.40, -0.14), (0.40, 0.05), (0.47, 0.07), (0.62, 0.05), (0.66, -0.10)][::-1], 28, 0.4).rot_x(PI / 2), "wood", tone(rng, K.timber))
        w.add(lathe([(0.45, -0.02), (0, -0.02)], 28).rot_x(PI / 2), "paper", K.paper, glow=0.24, phase=rng.uniform())
        for q in (0, PI / 2):
            w.add(box(0.9, 0.035, 0.03).move(0, 0, 0.0).rot_z(q), "wood", K.timber)
    pier = r.sub((0, 0, 0))
    pier.add(lathe([(0.72, FOOT), (0.72, FOOT + 0.18), (0.62, FOOT + 0.26), (0.52, LOFT + 0.05)], 24, 0.4), "stone", K.coping, wear=0.8)
    pier.post((0, FOOT, 0), 0.66, LOFT - FOOT + 1.6)
    # the gallery: a ring along the wall, open where the stair comes up, and a bridge to the eyepiece
    S0, S1 = 2.75, 3.75                               # the stair climbs along the wall between these
    see = 0.72 + PI                                   # where one stands to look through the telescope
    OUT, HOLE = IN - 0.0, 3.35
    turn = np.linspace(S1, S0 + TAU - 0.02, 64)
    for a0, a1 in zip(turn[:-1], turn[1:]):
        a = np.linspace(a0 + 0.0015, a1 - 0.0015, 2)
        q = lambda rr, y: np.stack([rr * np.sin(a), 0 * a + y, rr * np.cos(a)], 1)
        c = tone(rng, oak, 0.16)
        r.add(sheet(np.stack([q(HOLE, LOFT), q(OUT, LOFT)]), (0, 1, 0)).shift_uv(rng.uniform(0, 5), a0), "wood", c)
    face = lambda p: -p * [1, 0, 1]
    rim = lambda rr, y, a: np.stack([rr * np.sin(a), 0 * a + y, rr * np.cos(a)], 1)
    r.add(sheet(np.stack([rim(HOLE, LOFT - 0.07, turn), rim(OUT, LOFT - 0.07, turn)]), (0, -1, 0)), "wood", K.plank * 0.85)
    r.add(sheet(np.stack([rim(HOLE, LOFT - 0.01, turn), rim(OUT, LOFT - 0.01, turn)]), (0, 1, 0)), "wood", K.dark)
    r.add(sheet(np.stack([rim(HOLE, LOFT - 0.16, turn), rim(HOLE, LOFT + 0.01, turn)]), face), "wood", K.timber)
    ring = sheet(np.stack([rim(HOLE, LOFT, turn), rim(OUT + 0.1, LOFT, turn)]), (0, 1, 0))
    block(r.m, ring.rot_y(r.yaw).at(r.p), both=True)
    for a in np.arange(S1 + 0.12, S0 + TAU, 0.62):         # brackets
        b = r.sub((0, 0, 0), a)
        b.add(beam([(0, LOFT - 0.13, HOLE + 0.02), (0, LOFT - 0.13, OUT)], 0.1, 0.12), "wood", tone(rng, K.timber))
        b.add(beam([(0, LOFT - 1.0, OUT - 0.02), (0, LOFT - 0.2, OUT - 0.95)], 0.08, 0.09), "wood", tone(rng, K.timber))
    way = 0.62 / HOLE                                      # half the opening towards the bridge
    a = np.linspace(see + way, S0 + TAU - 0.04, 22)           # from the bridge round to the stair, which comes up right beside it
    home.rail(r, rim(HOLE + 0.05, LOFT, a), rng, 0.86)
    home.rail(r, [rim(HOLE + 0.05, LOFT, np.array([S0 + TAU - 0.04]))[0], rim(OUT - 0.02, LOFT, np.array([S0 + TAU - 0.04]))[0]], rng, 0.86)
    br = r.sub((0, 0, 0), see)
    home.boards(br, -0.62, 0.62, 0.3, HOLE + 0.02, LOFT + 0.004, rng, oak, 0.22, "z")
    br.add(box(1.24, 0.03, HOLE - 0.4).move(0, LOFT - 0.05, HOLE / 2 + 0.2), "wood", K.plank * 0.7)
    for k in (-1, 1):
        br.add(beam([(k * 0.55, LOFT - 0.13, 0.35), (k * 0.55, LOFT - 0.13, HOLE)], 0.1, 0.13), "wood", K.timber)
        home.rail(br, [(k * 0.62, LOFT, HOLE), (k * 0.62, LOFT, 0.62)], rng, 0.86)
    br.solid((0, LOFT - 0.05, HOLE / 2 + 0.15), (1.3, 0.1, HOLE - 0.2))
    r.mark("look_5", (np.sin(see) * 1.75, LOFT, np.cos(see) * 1.75), see + PI)
    # the stair
    k = 15
    wide = (3.8, OUT - 0.02)
    for i in range(k):
        a = np.linspace(S0 + (S1 - S0) * i / k - 0.006, S0 + (S1 - S0) * (i + 1) / k, 3)
        y = FOOT + (LOFT - FOOT) * (i + 1) / k
        tread = sheet(np.stack([rim(wide[0], y, a), rim(wide[1], y, a)]), (0, 1, 0)).merge(sheet(np.stack([rim(wide[0], y - 0.05, a), rim(wide[1], y - 0.05, a)]), (0, -1, 0)))
        tread.merge(sheet(np.stack([rim(wide[0], y - 0.05, a), rim(wide[0], y, a)]), face))
        e = np.array([a[0]])
        tread.merge(sheet(np.stack([np.vstack([rim(wide[0], y - 0.05, e), rim(wide[1], y - 0.05, e)]), np.vstack([rim(wide[0], y, e), rim(wide[1], y, e)])]), V(-np.cos(a[0]), 0, np.sin(a[0]))))
        r.add(tread.shift_uv(rng.uniform(0, 5), i * 0.3), "wood", tone(rng, oak, 0.15))
    t = np.linspace(0, 1, 17)
    a, y = S0 + (S1 - S0) * t, FOOT + (LOFT - FOOT) * t
    climb = np.stack([wide[0] * np.sin(a), y, wide[0] * np.cos(a)], 1)
    r.add(beam(climb + V(0, 0.02, 0), 0.07, 0.3), "wood", K.timber)
    home.rail(r, climb[::2], rng, 0.9)
    a, y = np.linspace(S0 - 0.09, S1, 17), np.linspace(FOOT, LOFT, 17)
    slope = sheet(np.stack([np.stack([q * np.sin(a), y, q * np.cos(a)], 1) for q in (wide[0], OUT + 0.1)]), (0, 1, 0))
    block(r.m, slope.rot_y(r.yaw).at(r.p), both=True)
    _observatory_things(H, r, rng, IN, FOOT, LOFT, F, T)

    # ---- the kitchen
    k = r.sub((6.35, 0, -2.43), 0.35)
    home.lining(k, hx, hz, AF, AT, [("front", "door", 0.75, 0, 0.9, 1.85), ("front", "win", -0.7, 0.85, 0.8, 0.75), ("right", "win", 0, 0.9, 0.9, 0.7), ("left", "door", 0, 0, 0.94, 2.05)], roof=f, color=dapple(K.lime * 0.9, 0.06, 1.3, 7.0), rng=rng)
    home.boards(k, -hx + 0.1, hx - 0.18, -hz + 0.18, hz - 0.18, FOOT + 0.025, rng, oak)
    j = r.sub((0, 0, 0), away)                              # the way through between the two
    for s in (-1, 1):
        j.add(box(0.1, 2.05, 0.62, 0.01).move(s * 0.5, AF + 1.0, IN + 0.12), "wood", tone(rng, K.timber))
        j.solid((s * 0.55, AF + 1.1, IN + 0.2), (0.16, 2.2, 0.62))
    j.add(box(1.16, 0.12, 0.62, 0.01).move(0, AF + 2.06, IN + 0.12), "wood", tone(rng, K.timber))
    j.add(box(1.0, 0.1, 0.6, 0.02, grain=0).move(0, FOOT - 0.03, IN + 0.1), "stone", K.coping)
    k.solid((0, FOOT - 0.1, 0), (2 * hx - 0.3, 0.25, 2 * hz - 0.3))
    _kitchen_things(H, k, rng, hx, hz, FOOT, AT, F, T)
    H.room.inside((0, FOOT - 0.3, 0), (2 * IN + 0.1, 9.0, 2 * IN + 0.1), round=True)
    H.room.inside(k.point((0, AF - 0.3, 0)), (2 * hx - 0.1, 3.6, 2 * hz - 0.1), k.yaw)
    h.mark("door", (0, FOOT, 6.0))
    h.mark("bench", (2.9, FOOT, 5.1), 0.52)
    return H.save(rays=32)


def obs_terrace():
    m, rng, h = build("obs_terrace", 22)
    Y, R = 0.16, 7.5
    polar = lambda a, r, y: np.stack(np.broadcast_arrays(r * np.sin(a), y, r * np.cos(a)), -1).astype(float)
    side = lambda p: p * [1, 0, 1]
    h.add(lathe([(R, DEEP), (R, Y - 0.03), (0, Y - 0.03)], 72, 0.3), "stone", K.foot * 0.45)
    spots = {"mirror_a": (-4.6, 2.5), "mirror_b": (4.8, 1.2), "mirror_c": (-2.6, -4.6), "brazier": (0, 0)}
    rings = [1.22, 2.0, 2.8, 3.6, 4.4, 5.2, 6.0, 6.8, R + 0.04]
    for r0, r1 in zip(rings[:-1], rings[1:]):  # paving, laid in rings
        n = int(TAU * (r0 + r1) / 2 / 1.05)
        off, i = rng.uniform(0, 1), 0
        cuts = np.sort((np.arange(n) + rng.uniform(-0.18, 0.18, n)) / n * TAU + off)
        cuts = np.append(cuts, cuts[0] + TAU)
        for c0, c1 in zip(cuts[:-1], cuts[1:]):
            g = 0.012
            a = np.linspace(c0 + g / r0, c1 - g / r0, 4)
            y = Y - rng.uniform(0.002, 0.012)
            P = np.stack([polar(a, r0 + g, y - 0.012), polar(a, r0 + 0.05, y), polar(a, r1 - 0.05, y), polar(a, r1 - g, y - 0.012)])
            slab = sheet(P, (0, 1, 0)).shift_uv(rng.uniform(0, 5), rng.uniform(0, 5))
            if r1 > R:
                slab.merge(sheet(np.stack([polar(a, r1 - g, y - 0.012), polar(a, r1 - g, y - 0.2)]), side))
            h.add(slab, "stone", tone(rng, K.coping if rng.uniform() < 0.75 else K.foot, 0.13))
    for name, (x, z) in spots.items():  # flat round places, ringed with brass
        q, r = h.sub((x, Y + 0.012, z)), 1.18 if name == "brazier" else 0.95
        q.add(lathe([(r, -0.02), (r, 0.004), (r - 0.10, 0.006)], 40, 0.4), "metal", K.brass, wear=0.75)
        q.add(lathe([(r - 0.10, 0.007), (r - 0.32, 0.007)], 40), "stone", K.foot * 0.55, wear=0.0)
        q.add(lathe([(r - 0.32, 0.007), (0, 0.007)], 40), "stone", K.coping * 0.95, wear=0.0)
        for i in range(16 if name == "brazier" else 12):
            n = 16 if name == "brazier" else 12
            q.add(box(0.03, 0.008, 0.12 if i % 4 == 0 else 0.06).move(0, 0.008, r - 0.21).rot_y(i * TAU / n), "metal", K.brass, wear=0.7)
        h.mark(name, (x, Y + 0.019, z))
    sun = (0.0, -6.05)
    way = [sun, spots["mirror_a"], spots["mirror_b"], spots["mirror_c"], spots["brazier"]]
    for (x0, z0), (x1, z1) in zip(way[:-1], way[1:]):  # brass studs that show the way the light should go
        a, b = V(x0, Y, z0), V(x1, Y, z1)
        l = np.linalg.norm(b - a)
        for t in np.arange(1.25, l - 1.2, 0.42):
            h.add(lathe([(0.032, 0.0), (0.026, 0.010), (0, 0.013)], 8).at(a + (b - a) * t / l), "metal", K.brass, wear=0.6)
    # low wall with three ways in
    gaps = (0.0, 1.95, -1.95)
    G, HIGH, RW = 0.15, 0.55, 7.12
    for i in range(3):
        lo, hi = (gaps[i] + G, sorted([g % TAU + (TAU if g % TAU <= gaps[i] % TAU else 0) for g in gaps if g != gaps[i]])[0] - G + (0 if gaps[i] >= 0 else -TAU))
        n = int((hi - lo) * RW / 0.75)
        for face, r in ((1, RW + 0.2), (-1, RW - 0.2)):
            l = (hi - lo) * r
            p, col = rubble(rng, l, HIGH, 0.27, proud=0.04)
            p.move(-l / 2, Y - 0.04, 0)
            if face > 0:
                h.sub((0, 0, 0), (lo + hi) / 2).add(wrap(p, r), "stone", col)
            else:
                back = p.bend(lambda q, r=r: np.stack([-(r - q[:, 2]) * np.sin(q[:, 0] / r), q[:, 1], (r - q[:, 2]) * np.cos(q[:, 0] / r)], 1))
                h.sub((0, 0, 0), (lo + hi) / 2).add(back, "stone", col)
        a = np.linspace(lo, hi, 40)
        for r, s in ((RW + 0.17, 1), (RW - 0.17, -1)):
            h.add(sheet(np.stack([polar(a, r, Y - 0.05), polar(a, r, Y + HIGH)]), lambda p, s=s: side(p) * s), "stone", K.foot * 0.45)
        for k in range(n):
            u = np.linspace(lo + (hi - lo) * k / n + 0.0012, lo + (hi - lo) * (k + 1) / n - 0.0012, 3)
            y = Y + HIGH + rng.uniform(-0.01, 0.01)
            sec = [(RW - 0.27, y), (RW - 0.27, y + 0.09), (RW - 0.24, y + 0.12), (RW + 0.24, y + 0.12), (RW + 0.27, y + 0.09), (RW + 0.27, y)]
            col = tone(rng, K.coping, 0.14)
            for (r0, y0), (r1, y1), f in zip(sec[:-1], sec[1:], (lambda p: -side(p), lambda p: V(0, 9, 0) - side(p), (0, 1, 0), lambda p: V(0, 9, 0) + side(p), side)):
                h.add(sheet(np.stack([polar(u, r0, y0), polar(u, r1, y1)]), f).shift_uv(k * 1.3, r0), "stone", col)
        wall = sheet(np.stack([polar(a, RW + 0.25, Y - 0.1), polar(a, RW + 0.25, Y + HIGH + 0.12)]), side)
        wall.merge(sheet(np.stack([polar(a, RW - 0.25, Y - 0.1), polar(a, RW - 0.25, Y + HIGH + 0.12)]), lambda p: -side(p)))
        wall.merge(sheet(np.stack([polar(a, RW - 0.25, Y + HIGH + 0.12), polar(a, RW + 0.25, Y + HIGH + 0.12)]), (0, 1, 0)))
        block(m, wall.rot_y(PI), both=True)
        for e in (lo, hi):
            q = h.sub(tuple(polar(e, RW, Y)), e)
            q.add(box(0.5, 0.95, 0.5, 0.04).move(0, 0.42, 0), "stone", tone(rng, K.foot, 0.1), wear=0.7)
            q.add(lathe([(0, 0), (0.40, 0), (0.42, 0.05), (0.30, 0.16), (0.1, 0.24), (0, 0.25)], 4, 0.3).rot_y(PI / 4).move(0, 0.88, 0), "stone", K.coping)
            q.solid((0, 0.45, 0), (0.5, 0.95, 0.5))
    for g in gaps:
        q = h.sub(tuple(polar(g, R + 0.02, 0)), g)
        q.add(box(1.9, 0.5, 0.75, 0.04, grain=0).move(0.05, -0.17, 0.25), "stone", tone(rng, K.coping, 0.08))
    a = np.linspace(0, TAU, 49)
    ramp = sheet(np.stack([polar(a, 0.001, Y), polar(a, R, Y)]), (0, 1, 0)).merge(sheet(np.stack([polar(a, R, Y), polar(a, R + 0.95, -0.22)]), (0, 1, 0)))
    block(m, ramp)
    m.solid_cylinder((0, DEEP, 0), R, Y - DEEP - 0.01)
    # the stone eye
    s = h.sub((sun[0], Y, sun[1]))
    eye = 1.42
    out = [(-0.62, -0.2), (0.62, -0.2), (0.60, 0.5), (0.72, 1.1), (0.74, 1.6), (0.58, 2.1), (0.22, 2.42), (-0.14, 2.46), (-0.52, 2.2), (-0.72, 1.7), (-0.70, 1.1), (-0.58, 0.5)]
    edge = curve(np.column_stack([out, np.zeros(len(out))]), 6, closed=True) - V(0, eye, 0)
    t = np.arctan2(edge[:, 1], edge[:, 0])
    o = np.argsort(t)
    q = np.linspace(-PI, PI, 57)
    rim = np.interp(q, t[o], np.hypot(edge[:, 0], edge[:, 1])[o], period=TAU)
    disc = lambda r, z: np.stack([np.cos(q) * r, eye + np.sin(q) * r, 0 * q + z], 1)
    stone = dapple(K.foot * 1.1, 0.15, 0.7)
    for k in (-1, 1):
        s.add(sheet(np.stack([disc(0.4 + (rim - 0.05 - 0.4) * f, 0.25 * k) for f in (0, 0.2, 0.5, 0.8, 1)]), (0, 0, k)), "stone", stone)
    out = lambda p: (p - V(0, eye, 0)) * [1, 1, 0]
    s.add(sheet(np.stack([disc(rim - 0.05, 0.25), disc(rim, 0.19), disc(rim, 0.0), disc(rim, -0.19), disc(rim - 0.05, -0.25)]), out), "stone", stone)
    s.add(sheet(np.stack([disc(0.4, 0.25), disc(0.4, -0.25)]), lambda p: -out(p)), "stone", stone)
    tip = lambda p: p.rot_x(PI / 2).move(0, eye, 0)
    for k in (-1, 1):
        s.add(tip(lathe([(0.48, 0.24), (0.46, 0.27), (0.38, 0.27), (0.38, 0.23)], 32, 0.4)) if k > 0 else tip(lathe([(0.38, -0.23), (0.38, -0.27), (0.46, -0.27), (0.48, -0.24)], 32, 0.4)), "metal", K.brass, wear=0.4)
        s.add(tip(lathe([(0.40, 0.02), (0.25, 0.07), (0, 0.095)], 32, 2) if k > 0 else lathe([(0, -0.095), (0.25, -0.07), (0.40, -0.02)], 32, 2)), "glow", V(0.95, 0.72, 0.36), glow=0.7)
    for i in range(12):
        t = i * TAU / 12
        s.add(box(0.02, 0.13 if i % 3 == 0 else 0.08, 0.02).move(0, 0.57, 0.25).rot_z(t).move(0, eye, 0), "metal", K.brass, wear=0.7)
    s.solid((0, 1.2, 0), (1.35, 2.5, 0.5))
    h.mark("sun", (sun[0], Y + eye, sun[1] + 0.1))
    return m.save(rays=32)


# ---------------------------------------------------------------- houses


def house_a():
    """the fisher's: a long roof that comes down over the porch, a lean-to kitchen, nets.
    Old Zhou lives here, with a fire in the floor, the tides written on the wall, and a bell"""
    import home
    import isles_village
    H = home.Home("house_a", 31)
    m, rng, h = H.m, H.rng, H.h
    hx, hz, F, T = 3.2, 2.0, 0.42, 2.72
    plinth(h, hx, hz, F, rng)
    roof = gable_roof(h, hx, hz, 4.55, 2.85, rng, over=0.5, stones=5, front=(4.0, 2.22), curl=0.16, solid=False)
    walls(h, hx, hz, F, T, rng, roof=roof, wainscot=0.62, posts=1.7,
          front=[("way", -1.05, 1.5, 1.87, None), ("win", 1.35, 0.75, 1.3, 0.85, dict(light=0.9)), ("win", -2.5, 0.95, 0.5, 0.6, dict(style="bars"))],
          back=[("win", -1.4, 0.95, 1.0, 0.7, dict(flap="side")), ("win", 1.6, 1.15, 0.7, 0.45, dict(style="bars"))],
          left=[("win", 0.1, 0.9, 1.0, 0.75, dict(flap="top"))], right=[("way", -0.1, 1.5, 2.0, None)], solid=False)
    home.hollow(h, hx, hz, F, T, [("front", -1.05, 1.5, 1.87), ("right", -0.1, 1.5, 2.0)])
    home.under_roof(h, hx, roof, 4.0, hz + 0.5, T)
    home.way_in(h.sub((0, 0, hz)), -1.05, 1.5, 1.87, rng, F)
    for k, tag in ((-1, ""), (1, "_b")):         # two screens that run into the wall
        l = H.leaf(h.sub((-1.05 + k * 0.75, F + 0.025, hz - 0.08 - 0.04 * (k > 0))), tag, opens=0.0, slide=(k * 0.7, 0, 0))
        home.screen(l, 0.77, 1.84, rng, side=-k)
    # porch
    Z = 3.62
    n = 26
    for i in range(n):
        h.add(box(2 * hx / n - 0.012, 0.05, Z - hz + 0.06 + rng.uniform(-0.03, 0.03), 0.008).shift_uv(rng.uniform(0, 5), i * 0.3).move(-hx + (i + 0.5) * 2 * hx / n, 0.38, (hz + Z) / 2), "wood", tone(rng, K.weathered, 0.17))
    h.add(box(2 * hx, 0.14, 0.1, 0.01).move(0, 0.28, Z - 0.05), "wood", K.timber)
    h.solid((0, 0.2, (hz + Z) / 2), (2 * hx, 0.41, Z - hz))
    for x in (-hx + 0.1, -1.0 - 0.95, 0.15, 1.75, hx - 0.1):
        y1 = roof.front.y(3.5) - 0.14
        h.add(pebble(0.2, int(x * 100) + 900, (1, 0.6, 1)).move(x, -0.02, 3.5), "stone", K.foot)
        h.add(box(0.13, y1, 0.13, 0.015).move(x, y1 / 2, 3.5), "wood", tone(rng, K.timber))
        h.add(beam([(x, y1 - 0.45, 3.5), (x + 0.3, y1 - 0.1, 3.5)], 0.07, 0.08, (0, 0, 1)), "wood", tone(rng, K.timber))
        h.post((x, 0, 3.5), 0.09, y1)
    h.add(box(2 * hx + 0.4, 0.15, 0.13, 0.012).move(0, roof.front.y(3.5) - 0.18, 3.5), "wood", K.timber)
    h.add(box(1.5, 0.24, 0.5, 0.05, grain=0).move(-1.0, 0.08, Z + 0.3), "stone", K.foot)
    h.solid((-1.0, 0.18, Z + 0.32), (1.5, 0.12, 0.95), tilt=0.42)
    h.add(box(1.75, 0.05, 0.05).move(-1.05, F + 1.97, hz + 0.12), "wood", K.bamboo)
    for i in range(3):
        cloth(h.sub((0, 0, hz + 0.12)), -1.56 + i * 0.51, F + 1.95, 0.49, 0.34, K.blue, rng, 0.25)
    # kitchen
    kx, kz, KF, KT = 1.15, 1.35, 0.3, 2.17
    KX, KZ = hx + kx, 0.1
    k = h.sub((KX, 0, KZ))
    plinth(k, kx, kz, KF, rng)
    lean = Slope(1.62, 1.62, 2 * kx + 0.45, 3.02, 2.2, 0.12, 0.08, 0.03)
    shed = lambda z: lean.y(kx + z)
    l = k.sub((0, 0, 0), PI / 2)
    walls(l, kz, kx, KF, KT, rng, wainscot=0.5, truss=False, left=[("way", -0.28, 0.9, 1.85, None)], front=[("win", 0, 0.85, 0.9, 0.6, dict(style="bars", light=0.6))],
          right=[("win", 0.62, 0.85, 0.7, 0.55, dict(style="bars"))], back=[("way", 0, 1.5, 2.3, None)], roof=shed, solid=False)
    home.hollow(l, kz, kx, KF, KT, [("back", None), ("left", -0.28, 0.9, 1.85)])
    u = k.sub((-kx, 0, 0), PI / 2)
    tiled(u, lean, rng)
    boards_under(u, lean, rng)
    for s in (-1, 1):
        verge(u, lean, s)
    v = np.linspace(0, 1, 5)
    for off in (0.0, -0.12):
        block(m, sheet(np.stack([lean.p(np.full(5, x), v, off) for x in (-1.6, 1.6)]), (0, 1, 0)).rot_y(u.yaw).at(u.p), both=True)
    for s in (-1, 1):                            # above the walls, under the slope
        w = np.stack([np.stack([np.linspace(-kx, kx, 5), np.full(5, KT), np.full(5, s * (kz - 0.1))], 1), np.stack([np.linspace(-kx, kx, 5), [shed(x) for x in np.linspace(-kx, kx, 5)], np.full(5, s * (kz - 0.1))], 1)])
        block(m, sheet(w, (0, 0, 1)).rot_y(k.yaw).at(k.p), both=True)
    e = k.sub((0, 0, kz))
    home.way_in(e, -0.28, 0.9, 1.85, rng, KF)
    home.planks(H.leaf(e.sub((-0.28 - 0.415, KF + 0.025, -0.04)), "_2", opens=-1.5), 0.85, 1.82, rng)
    k.add(box(0.95, 0.3, 0.36, 0.04, grain=0).move(-0.28, 0.0, kz + 0.26), "stone", K.foot)
    k.solid((-0.28, 0.1, kz + 0.36), (0.95, 0.12, 0.62), tilt=0.45)
    k.add(tube([(0.52, 2.2, -0.98), (0.52, 3.1, -0.98), (0.55, 3.55, -0.98)], 0.13, 10), "paint", K.clay * 0.8, wear=0.9)
    k.add(lathe([(0.16, 3.5), (0.19, 3.52), (0.19, 3.58), (0.12, 3.6)], 12).move(0.55, 0, -0.98), "paint", K.clay * 0.6, wear=0.9)
    k.add(lathe([(0.0, 3.86), (0.27, 3.72), (0.28, 3.70), (0, 3.80)][::-1], 12).move(0.55, 0, -0.98), "metal", K.iron, wear=0.9)
    # nets, floats, fish, tools
    net(h, (-hx + 0.1, 1.92, 3.56), (-1.95, 1.92, 3.56), 1.35, rng, 0.12)
    net(h, (0.2, 1.95, 3.6), (1.7, 1.9, 3.6), 0.7, rng, 0.22)
    for i, (x, y, r) in enumerate(((0.32, 1.35, 0.13), (0.42, 1.08, 0.16), (0.24, 0.86, 0.12), (1.86, 1.2, 0.15))):
        float_ball(h.sub((x, y, 3.66)), r, (K.net, V(0.09, 0.2, 0.19), V(0.16, 0.23, 0.16), V(0.08, 0.16, 0.21))[i])
        h.add(rod((x, y, 3.66), (x * 0.9 + 0.03, 1.95, 3.58), 0.008, 4), "rope", C.cord)
    for x in (3.0, 5.2):
        h.add(tube([(x, -0.3, 3.1), (x + 0.03, 0.9, 3.12), (x, 1.75, 3.1)], 0.03, 6), "wood", K.bamboo)
        h.post((x, 0, 3.1), 0.05, 1.7)
    dried_fish(h, (3.0, 1.62, 3.1), (5.2, 1.62, 3.1), rng, 8)
    oar(h, (-hx - 0.62, 0.02, 0.9), (-hx - 0.1, 2.35, 0.65))
    oar(h, (-hx - 0.75, 0.02, 0.6), (-hx - 0.12, 2.3, 0.5))
    barrel(h.sub((2.75, 0.41, 2.5)), 0.27, 0.62)
    bucket(h.sub((2.2, 0.41, 2.4)))
    crate(h.sub((-2.55, 0.41, 2.55), 0.15), 0.65, 0.34, 0.42, rng=rng)
    coil(h.sub((-2.55, 0.76, 2.55)), 0.19, 4)
    broom(h.sub((-0.12, 0.42, hz + 0.32), PI), 0.17)
    hung_coil(h.sub((0.35, 1.75, hz + 0.05)))
    lantern(h.sub((-0.05, 2.12, 3.42)), 0.13, 0.3, light=0.9)
    jar(h.sub((hx + 1.95, 0, 1.75)), 0.24, 0.5)
    jar(h.sub((hx + 1.45, 0, 1.8)), 0.17, 0.34, K.clay * 0.7)
    h.mark("door", (-1.05, 0.41, 2.75))
    h.mark("porch", (0.95, 0.41, 2.8))
    # ---- within
    r = H.r
    home.lining(r, hx, hz, F, T, [("front", "door", -1.05, 0, 1.5, 1.87), ("front", "win", 1.35, 0.75, 1.3, 0.85), ("front", "win", -2.5, 0.95, 0.5, 0.6),
                                  ("back", "win", -1.4, 0.95, 1.0, 0.7), ("back", "win", 1.6, 1.15, 0.7, 0.45), ("left", "win", 0.1, 0.9, 1.0, 0.75), ("right", "door", -0.1, 0, 1.5, 2.0)],
                roof=roof, color=dapple(hexcol(0xCFC3A8), 0.10, 1.2, 3.0))
    home.boards(r, -hx + 0.1, hx + 0.02, -hz + 0.15, hz - 0.05, F + 0.022, rng, hexcol(0x8A6A4C))
    q = r.sub((hx, 0, 0.1), PI / 2)
    home.way_in(q.sub((0, 0, 0.03)), 0, 1.5, 2.0, rng, F, thick=0.26, sill=False)
    q.add(box(1.5, 0.12, 0.34, 0.01).move(0, F - 0.045, 0.0), "wood", K.timber)
    home.lining(r.sub((KX - 0.09, 0, KZ), PI / 2), kz, kx + 0.09, KF, KT, [("front", "win", 0, 0.85, 0.9, 0.6), ("back", "door", 0, 0, 1.5, 2.3), ("right", "win", 0.53, 0.85, 0.7, 0.55), ("left", "door", -0.19, 0, 0.9, 1.85)],
                roof=lambda z: shed(z - 0.09), color=dapple(hexcol(0xC9BDA4), 0.12, 0.9, 5.0))
    home.boards(r, KX - kx + 0.03, KX + kx - 0.18, KZ - kz + 0.18, KZ + kz - 0.05, KF + 0.022, rng, hexcol(0x7C6450), along="z")
    isles_village.lattice(r, hx, hz, F, [("front", "paper", 1.35, 0.75, 1.3, 0.85), ("front", "bars", -2.5, 0.95, 0.5, 0.6), ("back", "paper", -1.4, 0.95, 1.0, 0.7), ("back", "bars", 1.6, 1.15, 0.7, 0.45), ("left", "paper", 0.1, 0.9, 1.0, 0.75)])
    isles_village.lattice(r.sub((KX, 0, KZ), PI / 2), kz, kx, KF, [("front", "bars", 0, 0.85, 0.9, 0.6), ("right", "bars", 0.62, 0.85, 0.7, 0.55)])
    isles_village.fisher_things(r, rng, F, T, (KX, KZ, kx, kz, KF))
    H.room.inside((-0.0, F - 0.3, 0.0), (2 * hx - 0.1, 4.6, 2 * hz - 0.1))
    H.room.inside(h.point((KX, KF - 0.3, KZ)), (2 * kx, 3.0, 2 * kz - 0.1))
    return H.save((0.022, 1.0))


def house_b():
    """two rooms under straw: old farmers, a kitchen garden's harvest hung to dry.
    An old couple lives here, with a warm bed of clay, a wheel and a loom, and lets the small room to Yanqing, who paints"""
    import home
    import isles_village
    H = home.Home("house_b", 32)
    m, rng, h = H.m, H.rng, H.h
    main, room = h.sub((1.1, 0, 0)), h.sub((-3.35, 0, -0.55), 0.0)
    hx, hz, F, T = 2.75, 2.1, 0.42, 2.7
    plinth(main, hx, hz, F, rng, K.foot)
    walls(main, hx, hz, F, T, rng, posts=1.4,
          front=[("way", 0.0, 1.7, 1.87, None), ("win", -1.9, 0.7, 0.95, 0.85, dict(light=0.8)), ("win", 1.9, 0.7, 0.95, 0.85, {})],
          back=[("win", 0.6, 0.9, 1.2, 0.6, dict(style="bars"))], right=[("win", 0.2, 0.75, 1.3, 0.8, dict(flap="top"))], left=[("way", 0.2, 0.92, 1.9, None)], solid=False)
    def within(p):                               # nothing of either roof hangs into either room
        out = np.zeros(len(p), bool)
        for x, z, a, b, low, top in ((1.1, 0.0, hx, hz, T, 4.7), (-3.35, -0.55, 1.75, 1.5, 2.3, 3.65)):
            q = np.stack([-p[:, 0] - x, -p[:, 2] - z], 1)
            out |= (np.abs(q[:, 0]) < a - 0.17) & (np.abs(q[:, 1]) < b - 0.17) & (p[:, 1] < isles_village.straw_height(q, a, b, low, top) + 0.03)
        return out
    before = {k: len(v) for k, v in m.bins.items()}
    thatched(main, hx, hz, 5.25, 2.95, rng, 0.62, 0.38, seed=1.0, solid=False)
    home.trim(m, within, before)
    home.hollow(main, hx, hz, F, T, [("front", 0.0, 1.7, 1.87), ("left", 0.2, 0.92, 1.9)])
    home.way_in(main.sub((0, 0, hz)), 0.0, 1.7, 1.87, rng, F)
    for k, tag in ((-1, ""), (1, "_b")):
        l = H.leaf(main.sub((k * 0.85, F + 0.025, hz - 0.08 - 0.04 * (k > 0))), tag, opens=0.0, slide=(k * 0.8, 0, 0))
        home.screen(l, 0.87, 1.84, rng, side=-k)
    ax, az = 1.75, 1.5
    plinth(room, ax, az, 0.32, rng)
    walls(room, ax, az, 0.32, 2.3, rng, posts=1.2, wainscot=0.7, front=[("way", -0.75, 0.9, 1.85, None), ("win", 0.62, 0.8, 0.8, 0.6, dict(style="bars", light=0.5))], left=[("win", 0, 0.8, 0.8, 0.6, dict(flap="side"))], right=[("way", -0.75, 0.92, 2.0, None)], solid=False)
    before = {k: len(v) for k, v in m.bins.items()}
    thatched(room, ax, az, 4.1, 2.5, rng, 0.5, 0.32, seed=4.0, solid=False)
    home.trim(m, within, before)
    home.hollow(room, ax, az, 0.32, 2.3, [("front", -0.75, 0.9, 1.85), ("right", -0.75, 0.92, 2.0)])
    home.way_in(room.sub((0, 0, az)), -0.75, 0.9, 1.85, rng, 0.32)
    home.planks(H.leaf(room.sub((-1.16, 0.345, az - 0.05)), "_2", opens=1.5), 0.85, 1.82, rng)
    room.add(box(1.0, 0.3, 0.36, 0.04, grain=0).move(-0.75, 0.0, az + 0.26), "stone", K.foot)
    room.solid((-0.75, 0.1, az + 0.36), (1.0, 0.12, 0.62), tilt=0.45)
    # a narrow veranda along the front
    Z = hz + 0.95
    n = 5
    for i in range(n):
        main.add(box(2 * hx - 0.1 + rng.uniform(-0.04, 0.04), 0.045, 0.95 / n - 0.012, 0.008).shift_uv(rng.uniform(0, 5), i * 0.4).move(0, 0.40, hz + 0.12 + (i + 0.5) * 0.92 / n), "wood", tone(rng, K.weathered, 0.14))
    for x in (-hx + 0.15, -0.95, 0.95, hx - 0.15):
        main.add(box(0.11, 0.42, 0.11, 0.012).move(x, 0.18, Z - 0.05), "wood", tone(rng, K.timber))
    main.add(box(2 * hx - 0.1, 0.09, 0.07, 0.01).move(0, 0.33, Z - 0.03), "wood", K.timber)
    main.solid((0, 0.21, hz + 0.52), (2 * hx - 0.1, 0.42, 0.98))
    main.add(pebble(0.52, 77, (1.25, 0.42, 0.7), 2).move(0.0, 0.03, Z + 0.32), "stone", K.foot)
    main.solid((0, 0.16, Z + 0.35), (1.3, 0.12, 0.98), tilt=0.42)
    # radishes and corn drying under the eave
    main.add(rod((-2.7, 2.16, hz + 0.36), (-0.95, 2.12, hz + 0.36), 0.022, 6), "wood", K.bamboo)
    for i in range(11):
        x, l = -2.6 + i * 0.17, rng.uniform(0.28, 0.4)
        r = lathe([(0, 0), (0.028, -0.01), (0.036, -0.08), (0.03, -l * 0.6), (0.004, -l)][::-1], 7, 2)
        main.add(r.rot_z(rng.uniform(-0.1, 0.1)).move(x, 2.02, hz + 0.36 + 0.04 * (i % 2)), "paint", tone(rng, V(0.68, 0.66, 0.56), 0.1), wear=0.8)
        for k in range(3):
            main.add(tube([(x, 2.03, hz + 0.36), (x + 0.03 * (k - 1), 2.13, hz + 0.34 + 0.03 * k)], 0.008, 4), "leaf", V(0.08, 0.12, 0.05), glow=0.3)
    main.add(rod((0.95, 2.16, hz + 0.36), (2.7, 2.13, hz + 0.36), 0.022, 6), "wood", K.bamboo)
    for i in range(8):
        x = 1.1 + i * 0.2
        for k in range(3):
            a = k * TAU / 3
            main.add(lathe([(0, -0.24), (0.018, -0.23), (0.027, -0.13), (0.022, -0.02), (0, 0)], 7, 2).rot_x(0.2).rot_y(a).move(x + np.sin(a) * 0.02, 2.05 - 0.02 * (i % 3), hz + 0.36 + np.cos(a) * 0.02), "paint", tone(rng, V(0.58, 0.42, 0.13), 0.15), wear=0.8)
            main.add(tube([(x, 2.04, hz + 0.36), (x + np.sin(a) * 0.05, 1.93, hz + 0.36 + np.cos(a) * 0.05)], 0.012, 4), "paint", K.straw, wear=1.0)
    # by the walls
    for x, z, r in ((-1.75, 1.35, 0.27), (-1.35, 1.75, 0.2)):
        jar(h.sub((x - 0.35, 0, z)), r, r * 1.95, K.clay * (0.8 if r > 0.25 else 1.1))
    basket(h.sub((3.1, 0.42, 2.55)), 0.24, 0.24, rng, fill=V(0.12, 0.16, 0.07))
    basket(h.sub((2.55, 0.42, 2.62)), 0.2, 0.15, rng, fill=V(0.42, 0.32, 0.16))
    broom(h.sub((-0.42, 0.42, hz + 0.3), PI), 0.15)
    tool = h.sub((3.98, 0, 1.2), PI / 2)
    for x, l in ((-0.1, 1.5), (0.25, 1.35)):
        tool.add(rod((x, 0.0, 0.42), (x + 0.04, l, 0.10), 0.017, 6), "wood", K.pale)
        tool.add(box(0.17, 0.22, 0.02, 0.005).rot_x(0.5).move(x, 0.10, 0.45), "metal", K.iron, wear=0.8)
    firewood(room.sub((0.35, 0, -az - 0.65)), 1.3, 0.9, rng)
    mill = h.sub((-3.0, 0, 2.15))
    mill.add(lathe([(0, 0), (0.36, 0), (0.42, 0.12), (0.42, 0.24), (0.34, 0.26), (0.32, 0.2), (0, 0.2)], 20, 0.4), "stone", K.foot)
    mill.add(lathe([(0, 0.2), (0.27, 0.2), (0.27, 0.44), (0.23, 0.46), (0.06, 0.42), (0, 0.42)], 20, 0.4), "stone", K.coping)
    mill.add(rod((0.2, 0.36, 0), (0.52, 0.38, 0), 0.02, 6), "wood", K.pale)
    mill.add(rod((0.48, 0.36, 0), (0.48, 0.58, 0), 0.018, 6), "wood", K.pale)
    mill.post((0, 0, 0), 0.42, 0.45)
    for x, z in ((-4.75, 1.15), (-4.4, 1.35)):
        plant(h.sub((x, 0, z)), rng, 0.13, 0.32, bloom=V(0.6, 0.52, 0.2))
    lantern(main.sub((-0.98, 2.24, hz + 0.36)), 0.13, 0.28, light=0.9)
    h.mark("door", (1.1, 0.42, 2.55))
    h.mark("porch", (2.3, 0.42, 2.6))
    # ---- within
    r, s = H.r.sub((1.1, 0, 0)), H.r.sub((-3.35, 0, -0.55))
    clay = hexcol(0xC8AE84)
    home.lining(r, hx, hz, F, T, [("front", "door", 0.0, 0, 1.7, 1.87), ("front", "win", -1.9, 0.7, 0.95, 0.85), ("front", "win", 1.9, 0.7, 0.95, 0.85), ("back", "win", 0.6, 0.9, 1.2, 0.6),
                                  ("right", "win", 0.2, 0.75, 1.3, 0.8), ("left", "door", 0.2, 0, 0.92, 1.9)], color=dapple(clay, 0.10, 1.3, 2.0))
    home.boards(r, -hx + 0.02, hx - 0.18, -hz + 0.18, hz - 0.05, F + 0.022, rng, hexcol(0x94724E), 0.24)
    isles_village.straw_within(r, hx, hz, T, 4.7, rng)
    home.lining(s, ax, az, 0.32, 2.3, [("front", "door", -0.75, 0, 0.9, 1.85), ("front", "win", 0.62, 0.8, 0.8, 0.6), ("left", "win", 0, 0.8, 0.8, 0.6), ("right", "door", -0.75, 0, 0.92, 2.0)],
                color=dapple(hexcol(0xD3C6A2), 0.08, 1.1, 6.0))
    home.boards(s, -ax + 0.18, ax - 0.02, -az + 0.18, az - 0.05, 0.342, rng, hexcol(0x8E7050), 0.2, "z")
    isles_village.straw_within(s, ax, az, 2.3, 3.65, rng)
    q = r.sub((-hx, 0, 0.2), -PI / 2)                    # the way between the two
    home.way_in(q.sub((0, 0, 0.21)), 0, 0.92, 1.9, rng, F, thick=0.42, sill=False)
    q.add(box(0.92, 0.12, 0.44, 0.01).move(0, F - 0.04, 0.0), "wood", K.timber)
    isles_village.lattice(r, hx, hz, F, [("front", "paper", -1.9, 0.7, 0.95, 0.85), ("front", "paper", 1.9, 0.7, 0.95, 0.85), ("back", "bars", 0.6, 0.9, 1.2, 0.6), ("right", "paper", 0.2, 0.75, 1.3, 0.8)])
    isles_village.lattice(s, ax, az, 0.32, [("front", "bars", 0.62, 0.8, 0.8, 0.6), ("left", "paper", 0, 0.8, 0.8, 0.6)])
    isles_village.farmers_things(r, rng, F, T)
    isles_village.painter_things(s, rng, 0.32)
    H.room.inside(h.point((1.1, F - 0.3, 0)), (2 * hx + 0.1, 4.8, 2 * hz - 0.1))
    H.room.inside(h.point((-3.35, 0.0, -0.55)), (2 * ax, 3.9, 2 * az - 0.1))
    return H.save((0.03, 2.0))


def house_b_wheel():
    """the wheel of that spinning wheel; it turns round its z axis, see World 1"""
    m = Model("house_b_wheel")
    at = At(m)
    wood = hexcol(0xA07A50)
    at.add(tube([V(np.cos(a), np.sin(a), 0) * 0.25 for a in np.linspace(0, TAU, 29)[:-1]], 0.017, 6, closed=True, oval=(1.0, 1.9)), "wood", wood)
    for i in range(8):
        a = i * TAU / 8
        at.add(rod((0, 0, 0), (np.cos(a) * 0.245, np.sin(a) * 0.245, 0), 0.0085, 5), "wood", wood * (0.8 if i else 1.5))
    at.add(cylinder(0.035, 0.1, 10).rot_x(PI / 2).move(0, 0, -0.05), "wood", wood * 0.7)
    at.add(rod((0, 0, 0.05), (0, 0, 0.13), 0.009, 6), "metal", K.iron * 1.5, wear=0.6)
    at.add(rod((0, 0, 0.12), (0.09, 0, 0.12), 0.009, 6), "metal", K.iron * 1.5, wear=0.6)
    at.add(rod((0.09, 0, 0.115), (0.09, 0, 0.2), 0.013, 6), "wood", wood * 0.9)
    return m.save(rays=16)


def house_c():
    """tall and narrow, gable to the street, a balcony with the washing out. Both floors can be entered"""
    import furniture
    import home
    import isles_shore
    import trifles
    H = home.Home("house_c", 33)
    m, rng, h = H.m, H.rng, H.h
    g = h.sub((0, 0, 0), PI / 2)  # its ridge runs from front to back
    hx, hz, F, M, T = 2.6, 2.1, 0.38, 2.95, 5.15
    plinth(g, hx, hz, F, rng)
    walls(g, hx, hz, F, M, rng, wainscot=1.0, posts=1.5, solid=False, left=[("way", -0.75, 0.95, 1.88, None), ("win", 0.7, 0.85, 1.0, 0.8, dict(style="bars", light=0.8))],
          front=[("win", -0.3, 1.15, 0.9, 0.55, dict(style="bars"))], back=[("win", 0.4, 1.15, 0.9, 0.55, dict(style="bars"))], right=[("win", 0.0, 1.15, 0.8, 0.6, {})])
    ux, uz = hx + 0.10, hz + 0.10
    roof = gable_roof(g, ux, uz, 7.12, 5.35, rng, over=0.48, hollow=0.45, lift=0.22, curl=0.42, solid=False)
    walls(g, ux, uz, M, T, rng, roof=roof, posts=1.4, truss=False, solid=False, left=[("way", -0.35, 1.0, 1.95, None), ("win", 0.95, 0.65, 0.95, 0.9, dict(light=0.8))], right=[("win", 0, 0.7, 1.1, 0.8, dict(flap="side"))],
          front=[("win", 0.3, 0.75, 1.1, 0.8, dict(flap="top"))], back=[("win", -0.5, 0.75, 1.0, 0.8, {})])
    # the round attic window every tall house here has
    a = h.sub((0, 5.95, ux + 0.0))
    a.add(lathe([(0.19, 0.0), (0.27, 0.0), (0.27, 0.05), (0.19, 0.06)], 20, 0.4).rot_x(PI / 2), "wood", K.timber)
    a.add(lathe([(0.2, 0.02), (0, 0.02)], 20).rot_x(PI / 2), "paper", K.paper, glow=0.17)
    # balcony
    D = 1.25
    z0 = hx
    n = 7
    for i in range(n):
        h.add(box(2 * hz + 0.3 + rng.uniform(-0.05, 0.05), 0.045, D / n - 0.012, 0.007).shift_uv(rng.uniform(0, 5), i * 0.4).move(0, M + 0.06, z0 + (i + 0.5) * D / n), "wood", tone(rng, K.weathered, 0.15))
    for x in np.linspace(-hz + 0.05, hz - 0.05, 5):
        h.add(box(0.12, 0.16, D + 0.25, 0.012).move(x, M - 0.05, z0 + D / 2 - 0.05), "wood", tone(rng, K.timber))
    h.add(box(2 * hz + 0.3, 0.16, 0.13, 0.012).move(0, M - 0.19, z0 + D - 0.12), "wood", K.timber)
    h.solid((0, M, z0 + D / 2), (2 * hz + 0.3, 0.16, D))
    for x in (-hz + 0.02, hz - 0.02):
        h.add(pebble(0.2, 50 + int(x), (1, 0.6, 1)).move(x, 0, z0 + D - 0.12), "stone", K.foot)
        h.add(box(0.14, M - 0.2, 0.14, 0.015).move(x, (M - 0.2) / 2, z0 + D - 0.12), "wood", tone(rng, K.timber))
        h.add(beam([(x, M - 0.75, z0 + D - 0.12), (x - 0.5 * np.sign(x), M - 0.25, z0 + D - 0.12)], 0.08, 0.09, (0, 0, 1)), "wood", tone(rng, K.timber))
        h.post((x, 0, z0 + D - 0.12), 0.09, M)
    zr, xr = z0 + D - 0.06, hz + 0.08
    rail = [V(-xr, 0, z0 + 0.12), V(-xr, 0, zr), V(xr, 0, zr), V(xr, 0, z0 + 0.12)]
    for p, q in zip(rail[:-1], rail[1:]):
        for y, t in ((0.80, 0.07), (0.42, 0.04), (0.14, 0.05)):
            h.add(beam([p + V(0, M + y, 0), q + V(0, M + y, 0)], 0.06, t), "wood", K.timber)
        l = np.linalg.norm(q - p)
        for i in range(int(l / 0.16) + 1):
            e = p + (q - p) * min(i * 0.16 / l, 1)
            big = i in (0, int(l / 0.16))
            h.add(box(0.09 if big else 0.028, 0.86 if big else 0.36, 0.09 if big else 0.028).move(0, 0.42 if big else 0.6, 0).at(e + V(0, M + 0.04 if big else M, 0)), "wood", tone(rng, K.timber))
        c = (p + q) / 2
        h.solid((c[0], M + 0.45, c[2]), (abs(q[0] - p[0]) + 0.06, 0.85, abs(q[2] - p[2]) + 0.06))
    # washing on a bamboo pole
    for x in (-xr, xr):
        h.add(rod((x, M + 0.8, zr), (x, M + 1.72, zr), 0.022, 6), "wood", K.bamboo)
    h.add(rod((-xr - 0.35, M + 1.62, zr), (xr + 0.35, M + 1.62, zr), 0.022, 6), "wood", K.bamboo)
    line = h.sub((0, 0, zr))
    for x, w, l, col in ((-1.4, 0.75, 0.95, K.linen), (-0.62, 0.6, 0.62, K.sky), (0.08, 0.55, 0.8, K.blue), (0.95, 0.9, 0.7, K.linen * V(1, 0.95, 0.82)), (1.72, 0.35, 0.5, K.ochre)):
        cloth(line, x, M + 1.63, w, l, col, rng, 0.8)
    for x in (-1.75, 1.6):
        plant(h.sub((x, M + 0.08, zr - 0.22)), rng, 0.12, 0.3, bloom=V(0.5, 0.5, 0.62) if x > 0 else None)
    # street level
    h.add(box(1.4, 0.4, 0.5, 0.05, grain=0).move(-0.75, 0.0, z0 + 0.35), "stone", K.coping)
    h.solid((-0.75, 0.15, z0 + 0.42), (1.4, 0.12, 0.95), tilt=0.42)
    lantern(h.sub((-1.45, M - 0.25, z0 + 0.75)), 0.16, 0.36, light=1.0)
    lantern(h.sub((-0.05, M - 0.25, z0 + 0.75)), 0.16, 0.36, light=0.0)
    barrel(h.sub((1.5, 0, z0 + 0.42)), 0.28, 0.66)
    basket(h.sub((1.5, 0.66, z0 + 0.42)), 0.2, 0.16, rng, fill=V(0.38, 0.34, 0.14))
    broom(h.sub((-0.12, 0.36, z0 + 0.32), PI), 0.16)
    firewood(h.sub((hz + 0.12, 0, 1.4), PI / 2), 1.7, 1.0, rng)
    jar(h.sub((-hz - 0.42, 0, 1.6)), 0.26, 0.52)
    jar(h.sub((-hz - 0.36, 0, 1.0)), 0.2, 0.38, K.clay * 0.75)
    # a dark pent roof over the side window
    for s in (-1, 1):
        w = h.sub((s * hz, 0, -0.35 * s), PI / 2 * s)
        pent = Slope(0.75, 0.75, 0.55, 2.62, 2.34, 0.1, 0.04, 0.01)
        tiled(w, pent, rng, pitch=0.25, seg=2)
        boards_under(w, pent, rng, rafters=0.35)
        for k in (-1, 1):
            verge(w, pent, k)
    h.mark("door", (-0.75, 0.0, z0 + 1.0))
    h.mark("porch", (0.7, 0.0, z0 + 0.85))
    h.mark("balcony", (0.6, M + 0.085, z0 + 0.6))
    U = M + 0.09
    home.hollow(g, hx, hz, F, M, [("left", -0.75, 0.95, 1.9)])
    home.hollow(g, ux, uz, M, T, [("left", -0.35, 1.0, 1.97)])
    home.under_roof(g, ux, roof, uz + 0.48, uz + 0.48, T)
    home.way_in(h.sub((0, 0, hx)), -0.75, 0.95, 1.88, rng, F)
    home.way_in(h.sub((0, 0, ux)), -0.35, 1.0, 1.95, rng, M)
    leaf = H.leaf(h.sub((-0.75 - 0.47, F + 0.03, hx - 0.04)), opens=1.8)
    home.planks(leaf, 0.94, 1.84, rng)
    leaf = H.leaf(h.sub((-0.35 - 0.52, U + 0.012, ux - 0.31)), "_2", opens=0.0, slide=(-0.98, 0, 0))
    home.screen(leaf, 1.04, 1.86, rng)
    r = H.r
    q, own = r.sub((0, 0, 0), PI / 2), np.random.default_rng(1033)
    warm = dapple(K.plaster * 0.92, 0.07, 1.3, 7.0)
    home.lining(q, hx, hz, F, U - 0.1, [("left", "door", -0.75, 0, 0.95, 1.88), ("left", "win", 0.7, 0.85, 1.0, 0.8), ("front", "win", -0.3, 1.15, 0.9, 0.55), ("back", "win", 0.4, 1.15, 0.9, 0.55), ("right", "win", 0.0, 1.15, 0.8, 0.6)],
                color=warm, rng=own)
    home.lining(q, ux, uz, M, T, [("left", "door", -0.35, 0, 1.0, 1.95), ("left", "win", 0.95, 0.65, 0.95, 0.9), ("right", "win", 0, 0.7, 1.1, 0.8), ("front", "win", 0.3, 0.75, 1.1, 0.8), ("back", "win", -0.5, 0.75, 1.0, 0.8)],
                roof=roof, color=warm, rng=own)
    r.solid((0, F - 0.1, 0), (2 * hz - 0.3, 0.24, 2 * hx - 0.3))
    isles_shore.kite_house(H, r, q, own, hx, hz, F, M, U, T, roof, (1.02, hz - 0.2, 1.6, -1.5), furniture, trifles, trifles.T)
    return H.save(age_by=(0.022, 3.0), rays=32)


def cat(at, coat=V(0.62, 0.58, 0.5), patch_of=V(0.1, 0.085, 0.075)):
    """asleep, more or less"""
    fur = lambda p: np.where((np.sin(p[:, :1] * 14 + 1) + np.sin(p[:, 2:] * 17) + np.sin(p[:, 1:2] * 11) > 0.55), patch_of, coat)
    k = lambda r, s, p: at.add(sphere(r, 14, 9).scale(*s).at(p), "cloth", fur)
    k(0.13, (1.55, 0.85, 1.0), (0, 0.105, 0))
    k(0.10, (1, 1.0, 1.05), (-0.12, 0.10, 0.015))
    k(0.075, (1.0, 0.9, 0.95), (0.20, 0.17, 0.05))
    k(0.035, (1.0, 0.7, 1.1), (0.24, 0.150, 0.095))
    for x in (0.165, 0.235):
        at.add(cylinder(0.028, 0.055, 6, 0.002).scale(1, 1, 0.55).rot_z(0.1 if x < 0.2 else -0.1).move(x, 0.225, 0.045), "cloth", patch_of if x < 0.2 else coat)
    at.add(tube(curve([(-0.2, 0.09, 0.02), (-0.27, 0.05, 0.08), (-0.2, 0.03, 0.15), (-0.03, 0.028, 0.16), (0.08, 0.03, 0.14)], 5), lambda u: 0.032 - 0.012 * u, 7), "cloth", patch_of)
    for z in (0.09, 0.05):
        at.add(tube([(0.1, 0.05, z), (0.2, 0.03, z + 0.03), (0.27, 0.025, z + 0.03)], [0.035, 0.028, 0.022], 7), "cloth", coat)


def garden_wall(at, l, rng, high=1.05):
    """a plastered garden wall under a line of tiles, from x = 0 to l"""
    for s in (at, at.sub((l, 0, 0), PI)):
        f = s.sub((0, 0, 0.13))
        f.add(panel((0, l), (0.38, high), step=0.5), "plaster", dapple(K.lime, 0.10, 0.8, rng.uniform(0, 9)))
        p, col = rubble(rng, l, 0.72, 0.26)
        f.add(p.move(0, -0.3, 0), "stone", col)
        slope = Slope(l / 2 + 0.05, l / 2 + 0.05, 0.3, high + 0.2, high + 0.03, 0.1, 0.0, 0.0)
        tiled(s.sub((l / 2, 0, 0)), slope, rng, pitch=0.25, seg=1)
    for x, y in ((0, -PI / 2), (l, PI / 2)):
        at.sub((x, 0, 0), y).add(sheet([[(-0.17, DEEP, 0.0), (0.17, DEEP, 0.0)], [(-0.17, high + 0.08, 0.0), (0.17, high + 0.08, 0.0)]], (0, 0, 1)), "plaster", K.lime * 0.9)
    at.add(box(l, 1.4, 0.24, skip="+y-y").move(l / 2, -0.3, 0), "stone", K.foot * 0.5)
    at.add(roll([(-0.06, high + 0.22, 0), (l / 2, high + 0.215, 0), (l + 0.06, high + 0.22, 0)], 0.085, (0, 1, 0), 7), "tile", K.tile)
    at.solid((l / 2, (high + 0.25 + DEEP) / 2, 0), (l, high + 0.25 - DEEP, 0.3))


def rack(at, l, rng, tiers=(1.72, 1.05), each=4):
    """a timber frame hung with lanterns waiting to be lit"""
    for x in (-l / 2, l / 2):
        for z in (-0.22, 0.22):
            at.add(beam([(x, -0.2, z), (x, tiers[0] + 0.12, z * 0.25)], 0.06, 0.06, (0, 0, 1)), "wood", tone(rng, K.timber))
        at.add(box(0.05, 0.05, 0.4).move(x, 0.45, 0), "wood", K.timber)
    for t, y in enumerate(tiers):
        at.add(rod((-l / 2 - 0.12, y, 0), (l / 2 + 0.12, y, 0), 0.024, 6), "wood", K.bamboo)
        for i in range(each):
            x = -l / 2 + l * (i + 0.5 + rng.uniform(-0.1, 0.1)) / each
            r = rng.uniform(0.10, 0.15)
            lantern(at.sub((x, y, 0)), r, r * 2.2, glow=0.4 if (i + t) % 3 != 1 else 0.0, color=tone(rng, K.paper * (V(1, 1, 1) if rng.uniform() < 0.7 else V(0.8, 0.95, 0.9)), 0.08), hook=0.07)
    at.solid((0, tiers[0] / 2, 0), (l + 0.1, tiers[0], 0.35))


def _house_d_things(H, r, rng, hx, hz, F0, T0, F, T, S):
    """Granny Deng's one room: a fire in the floor, and lanterns wherever there is a nail. S: the colours of small things"""
    import home
    Y = F0 + 0.022
    IX, IZ = hx - 0.2, hz - 0.2
    hearth = r.sub((-0.32, Y, -0.12))
    F.hearth(hearth, rng, 0.9, T0 - Y - 0.08, light=1.0, hang_=0.2)
    r.add(beam([(-IX - 0.05, T0 - 0.05, -0.12), (IX + 0.05, T0 - 0.05, -0.12)], 0.14, 0.16), "wood", tone(rng, K.timber))
    r.add(beam([(-IX - 0.05, T0 - 0.05, 0.95), (IX + 0.05, T0 - 0.05, 0.95)], 0.12, 0.14), "wood", tone(rng, K.timber))
    r.add(beam([(-IX - 0.05, T0 - 0.05, -1.1), (IX + 0.05, T0 - 0.05, -1.1)], 0.12, 0.14), "wood", tone(rng, K.timber))
    F.rug(r.sub((-0.32, Y, -0.1)), rng, 2.1, 1.9, style="plaid", colors=(K.linen * 0.8, K.blue * 0.7, K.linen, S.sage, K.ochre))
    T.cushion(r.sub((-0.3, Y + 0.012, 0.72), PI), rng, 0.24, 0.1, S.madder)
    T.cushion(r.sub((-1.08, Y + 0.012, -0.2), PI / 2), rng, 0.22, 0.08, K.ochre, square=True)
    r.mark("seat_1", (-0.3, Y + 0.13, 0.70), PI)
    T.tea_set(r.sub((0.38, Y + 0.012, 0.28), -0.5), rng, 2, S.jade * 0.8)
    # the bed in the corner by the right wall
    bed = r.sub((IX - 0.5, Y, -IZ + 0.03))
    F.bed(bed, rng, 0.88, 1.75, 0.38, quilt=(S.plum, K.linen, K.ochre, S.sage))
    r.mark("bed_1", (IX - 0.5, Y + 0.46, -IZ + 0.95), 0)
    # the shelf of lanterns along the back wall, one place empty
    def lamps(n, skip=None, tall=0.2):
        def fn(at, w, hh, d):
            for i in range(n):
                x = -w / 2 + (i + 0.5) * w / n
                if i == skip:
                    at.add(lathe([(0.058, 0), (0.058, 0.0015), (0.07, 0.0015), (0.07, 0)], 20).move(x, 0.0, d * 0.5), "wood", K.timber * 0.5)
                    continue
                q = rng.uniform(0.055, 0.075)
                f = at.sub((x + rng.uniform(-0.01, 0.01), 0.0, d * rng.uniform(0.42, 0.55)), rng.uniform(-0.3, 0.3))
                l = tall * rng.uniform(0.8, 1.05)
                f.add(cylinder(q * 0.8, 0.02, 10), "wood", K.timber)
                f.add(lathe([(q * 0.72, 0.02), (q, 0.02 + l * 0.3), (q * 0.97, 0.02 + l * 0.65), (q * 0.6, 0.02 + l)], 12, 3), "paper", tone(rng, (K.paper, V(0.8, 0.95, 0.9) * K.paper, V(1.0, 0.85, 0.66) * K.paper)[rng.integers(3)], 0.08),
                      glow=0.36 if rng.uniform() < 0.35 else 0.02, phase=rng.uniform())
                f.add(cylinder(q * 0.66, 0.018, 10).move(0, 0.02 + l, 0), "wood", K.timber)
                f.add(tube([V(np.cos(a) * q * 0.55, 0.035 + l + np.sin(a) * 0.045, 0) for a in np.linspace(0, PI, 7)], 0.004, 4), "metal", K.brass, wear=0.4)
        return fn
    s = r.sub((-0.62, Y, -IZ + 0.02))
    F.shelf(s, rng, 1.45, 1.66, 5, ("jars", lamps(6), lamps(5, 2, 0.21), lamps(6), "boxes"), d=0.28, color=K.plank)
    r.mark("look_1", (-0.62, F0, -IZ + 0.42), PI)
    # the board of names between shelf and bed
    n = r.sub((0.42, F0 + 1.02, -IZ + 0.025))
    n.add(box(0.26, 0.98, 0.028, 0.008).move(0, 0.49, 0.014), "wood", K.plank * 0.55)
    pg = T.Page(n, 0.24, 0.96, 0.031, kind="paint")
    names = ("大川", "木春", "三水", "山人", "春", "中火", "日月")
    y = 0.91
    for q in names:
        for c in q:
            pg.add(T.sign(c, 0, y, 0.052, 0.13), S.gold * 0.8)
            y -= 0.055
        y -= 0.022
    pg.add([T.stroke([(-0.045, 0.045), (0.045, 0.045), (0.045, 0.145), (-0.045, 0.145), (-0.045, 0.045)], 0.004, "even")], S.gold * 0.5)
    r.mark("look_2", (0.42, F0, -IZ + 0.3), PI)
    # her table under the left window: hoops, a pot of paste, a lamp one can light
    w = r.sub((-IX + 0.33, Y, 0.62), PI / 2)
    F.high_table(w, rng, 1.0, 0.56, 0.64)
    b = w.sub((0.24, 0.645, 0.0))
    for i in range(6):
        q = 0.115 * (0.62 + 0.38 * np.sin((i + 0.5) / 6 * PI))
        b.add(tube([V(np.cos(a) * q, 0.02 + i * 0.045, np.sin(a) * q) for a in np.linspace(0, TAU, 15)[:-1]], 0.005, 4, closed=True), "wood", K.bamboo)
    for a in np.linspace(0, TAU, 7)[:-1]:
        b.add(tube([V(np.cos(a) * 0.115 * (0.62 + 0.38 * np.sin((i + 0.5) / 6 * PI)), 0.02 + i * 0.045, np.sin(a) * 0.115 * (0.62 + 0.38 * np.sin((i + 0.5) / 6 * PI))) for i in range(6)], 0.0035, 3), "wood", K.bamboo)
    jar(w.sub((0.0, 0.64, -0.14)), 0.05, 0.1, K.clay, lid=False)
    T.brush(w, (0.0, 0.7, -0.14), (0.05, 0.86, -0.12))
    T.papers(w.sub((-0.02, 0.645, 0.1), 0.2), rng, 3, 0.06)
    k = w.sub((-0.32, 0.645, -0.02))                     # not burning: the game puts a flame on it, see _wick() in worlds/isles/world.gd
    k.add(lathe([(0, 0), (0.05, 0), (0.046, 0.012), (0.012, 0.022), (0.01, 0.1), (0.05, 0.12), (0.062, 0.14), (0.056, 0.14), (0.04, 0.127), (0, 0.124)], 16, 0.7), "metal", K.brass, wear=0.4)
    k.add(tube([(0, 0.126, 0), (0.02, 0.134, 0.01), (0.045, 0.15, 0.02)], 0.004, 5), "rope", K.linen * 0.6)
    H.room.mark("wick", k.point((0.045, 0.15, 0.02)))
    T.magnifier(w.sub((-0.3, 0.645, 0.18), 0.4), rng)
    F.stool(w.sub((0.05, 0, 0.52)), rng, 0.16, 0.36, cushion=K.blue)
    r.mark("play_1_lamp_kindle", (-IX + 0.33, F0 + 0.64, 0.94), PI / 2)
    # by the front window: oil to last till winter
    for i, (x, q) in enumerate(((-1.62, 0.16), (-1.28, 0.2), (-0.88, 0.17), (-0.55, 0.13))):
        jar(r.sub((x, Y, IZ - 0.21)), q, q * 2.1, tone(rng, K.clay * (0.65, 1.0, 0.8, 1.05)[i]))
        r.post((x, Y, IZ - 0.21), q, q * 2)
    T.pegs(r.sub((IX - 0.01, F0 + 1.62, 1.06), -PI / 2), rng, ("robe",), 0.34, colors=(hexcol(0x57506A), K.linen, hexcol(0x8A6A3C)))
    T.shoes(r.sub((IX - 0.22, Y, 0.55), -PI / 2 + 0.2), rng, ("cloth",))
    F.umbrella_stand(r.sub((-0.1, Y, IZ - 0.18)), rng, 1, 2, 0.1, 0.3)
    # lanterns under the roof
    for i, (x, z, d, q) in enumerate(((-1.35, 0.95, 0.04, 0.10), (-0.62, 0.95, 0.0, 0.12), (0.05, 0.95, 0.05, 0.09), (-1.5, -0.12, 0.06, 0.15), (0.78, -0.12, 0.05, 0.13), (-1.3, -1.1, 0.0, 0.11), (0.15, -1.1, 0.0, 0.14), (1.15, -1.1, 0.12, 0.12),
                                     (1.5, 0.95, 0.0, 0.10))):
        lantern(r.sub((x, T0 - 0.12 + 0.02, z)), q, q * 1.9, glow=0.42 if i not in (2, 6) else 0.0, color=tone(rng, K.paper * (V(1, 1, 1), V(1, 0.86, 0.68), V(0.84, 0.96, 0.9))[i % 3], 0.06), hook=0.05 + d, light=1.2 if i == 1 else 0.0, reach=5.5)
    home.daylight(r, (-0.75, F0 + 1.3, IZ - 0.5), 1.0, 4.5)
    H.room.inside(r.point((0, F0 - 0.3, 0)), (2 * hx - 0.1, 3.6, 2 * hz - 0.1), r.yaw)


def house_d():
    """the lampkeeper's: one room under a hipped roof, a walled garden, lanterns on racks. It can be entered"""
    import furniture
    import home
    import trifles
    H = home.Home("house_d", 34)
    m, rng, h = H.m, H.rng, H.h
    b = h.sub((-1.55, 0, -1.15))
    hx, hz, F, T = 2.15, 1.85, 0.4, 2.5
    plinth(b, hx, hz, F, rng)
    hip_roof(b, hx, hz, 4.15, 2.62, rng, over=0.6, hollow=0.5, lift=0.3, solid=False)
    b.add(lathe([(0, 0), (0.17, 0), (0.12, 0.08), (0.1, 0.14), (0.17, 0.27), (0.13, 0.4), (0.03, 0.5), (0, 0.52)], 14, 0.7).move(0, 4.38, 0), "tile", K.tile * 0.9)
    walls(b, hx, hz, F, T, rng, posts=1.45, plaster=K.lime, solid=False,
          front=[("way", 0.75, 0.92, 1.88, None), ("win", -0.75, 0.65, 1.35, 0.95, dict(light=1.0))], right=[("win", 0.0, 0.7, 1.2, 0.85, dict(light=0.8))],
          left=[("win", 0.0, 0.85, 0.9, 0.7, dict(flap="side"))], back=[("win", 0.5, 0.95, 0.8, 0.55, dict(style="bars"))])
    home.hollow(b, hx, hz, F, T, [("front", 0.75, 0.92, 1.9)])
    home.way_in(b.sub((0, 0, hz)), 0.75, 0.92, 1.88, rng, F)
    leaf = H.leaf(b.sub((0.75 + 0.455, F + 0.03, hz - 0.04)), opens=-1.8)
    home.planks(leaf, 0.91, 1.84, rng, side=-1)
    steps(b.sub((0.75, 0, hz + 0.1)), 1.2, F, 2, rng, 0.28)
    lantern(b.sub((1.42, 2.32, hz + 0.38)), 0.15, 0.36, light=1.1)
    # garden
    X, Z = 3.75, 3.15
    garden_wall(h.sub((X, 0, Z), PI / 2), Z + 2.7, rng)
    garden_wall(h.sub((1.05, 0, Z)), X - 1.05 + 0.15, rng)
    garden_wall(h.sub((-3.75, 0, Z)), 2.7, rng, 0.95)
    for x in (0.92, -0.92):
        h.add(box(0.26, 1.6, 0.26, 0.03).move(x, 0.55, Z), "stone", K.coping, wear=0.2)
        h.add(box(0.36, 0.1, 0.36, 0.03).move(x, 1.38, Z), "stone", K.coping)
        h.solid((x, 0.6, Z), (0.28, 1.6, 0.28))
    lantern_stone = h.sub((0.92, 1.42, Z))
    lantern_stone.add(box(0.2, 0.24, 0.2, skip="-y+y").move(0, 0.12, 0), "paper", K.paper, glow=0.4)
    for x in (-1, 1):
        for z in (-1, 1):
            lantern_stone.add(box(0.035, 0.26, 0.035).move(x * 0.105, 0.13, z * 0.105), "wood", K.timber)
    lantern_stone.add(lathe([(0, 0.25), (0.24, 0.25), (0.25, 0.28), (0.09, 0.38), (0.04, 0.46), (0, 0.47)], 4, 0.3).rot_y(PI / 4), "tile", K.tile)
    lantern_stone.lamp("lamp", (0, 0.15, 0.25), energy=0.8, reach=5.0)
    cat(h.sub((2.35, 1.28, Z), 0.25))
    r1, r2 = h.sub((2.55, 0, -1.55), 0.05), h.sub((3.0, 0, 0.75), -PI / 2)
    rack(r1, 1.7, rng)
    rack(r2, 1.5, rng, each=3)
    r1.lamp("lamp", (0, 1.4, 0.5), energy=0.9, reach=5.5)
    r2.lamp("lamp", (0, 1.4, 0.5), energy=0.7, reach=5.0)
    for i, (x, z) in enumerate(((0.05, 2.35), (0.15, 1.7), (-0.35, 1.2), (0.75, 1.0), (1.35, 0.6), (1.7, 0.0))):
        h.add(pebble(0.33, 300 + i, (1, 0.22, 0.85), 2).rot_y(i * 1.3).move(x - 0.15, 0.0, z), "stone", tone(rng, K.foot, 0.12))
    # work bench: a lantern half mended, oil, bamboo strips
    t = b.sub((-0.75, 0, hz + 0.62))
    t.add(box(1.5, 0.06, 0.5, 0.012).move(0, 0.52, 0), "wood", K.weathered)
    for x in (-0.62, 0.62):
        t.add(box(0.07, 0.5, 0.42, 0.01).move(x, 0.25, 0), "wood", K.plank)
    t.solid((0, 0.27, 0), (1.5, 0.56, 0.5))
    lantern(t.sub((-0.35, 1.0, 0.02)), 0.15, 0.33, glow=0.0, hook=0.1)
    t.add(rod((-0.35, 0.98, 0.02), (-0.35, 1.02, 0.02), 0.01, 5), "wood", K.timber)
    bare = t.sub((0.12, 0.56, 0))
    for i in range(5):
        y = 0.03 + i * 0.065
        q = 0.14 * (0.65 + 0.35 * np.sin((i + 0.5) / 5 * PI))
        bare.add(tube([V(np.cos(a) * q, y, np.sin(a) * q) for a in np.linspace(0, TAU, 15)[:-1]], 0.006, 4, closed=True), "wood", K.bamboo)
    jar(t.sub((0.5, 0.55, 0.05)), 0.09, 0.2, K.clay)
    for x, r in ((-2.0, 0.27), (-1.95 + 0.55, 0.2)):
        jar(h.sub((x - 1.95, 0, 2.55)), r, r * 2, K.clay * (0.7 if r > 0.25 else 1.0))
    broom(b.sub((1.5, 0.35, hz + 0.32), PI), 0.17)
    for x, z in ((1.35, 2.75), (1.75, 2.72), (3.4, 2.5)):
        plant(h.sub((x, 0, z)), rng, 0.15, 0.4, bloom=V(0.62, 0.6, 0.66))
    bucket(h.sub((0.35, 0, 0.35)))
    h.mark("door", (-0.8, 0.0, 1.55))
    h.mark("porch", (0.7, 0.0, 1.9))
    r, own = H.r.sub((-1.55, 0, -1.15)), np.random.default_rng(1034)
    home.lining(r, hx, hz, F, T, [("front", "door", 0.75, 0, 0.92, 1.88), ("front", "win", -0.75, 0.65, 1.35, 0.95), ("right", "win", 0.0, 0.7, 1.2, 0.85), ("left", "win", 0.0, 0.85, 0.9, 0.7),
                                  ("back", "win", 0.5, 0.95, 0.8, 0.55)], color=dapple(K.lime * 0.88, 0.07, 1.3, 7.0), rng=own)
    home.boards(r, -hx + 0.18, hx - 0.18, -hz + 0.18, hz - 0.18, F + 0.022, own, hexcol(0x8F6D4C))
    _house_d_things(H, r, own, hx, hz, F, T, furniture, trifles, trifles.T)
    return H.save(age_by=(0.02, 4.0), rays=32)


GLASS = [V(0.10, 0.30, 0.26), V(0.06, 0.16, 0.36), V(0.44, 0.27, 0.06), V(0.13, 0.28, 0.09), V(0.24, 0.14, 0.36), V(0.40, 0.52, 0.50), V(0.09, 0.24, 0.40), V(0.55, 0.50, 0.30)]


def bottle(at, rng, h=0.3, lit=False):
    """blown by hand: round, tall, or squat"""
    k = rng.integers(4)
    r = h * (0.24, 0.17, 0.33, 0.21)[k]
    s = (0.55, 0.7, 0.42, 0.5)[k] * h
    prof = [(0, 0.0), (r * 0.8, 0.0), (r, h * 0.05), (r * (1.0, 0.95, 1.08, 1.12)[k], s * 0.55), (r * 0.9, s * 0.9), (r * 0.42, s + h * 0.12), (r * 0.30, s + h * 0.2), (r * 0.30, h * 0.93), (r * 0.42, h * 0.95), (r * 0.42, h), (0, h)]
    col = tone(rng, GLASS[rng.integers(len(GLASS))], 0.15)
    if lit:
        at.add(lathe(prof, 9, 0.9), "glow", col * 2.0, glow=0.45)
    else:
        at.add(lathe(prof, 9, 0.9), "paint", col, wear=0.0)
    if rng.uniform() < 0.5:
        at.add(cylinder(r * 0.27, h * 0.09, 7).move(0, h * 0.98, 0), "wood", K.pale)


def white_house():
    """the bottle-mender's: thick white walls, one great round window, a chimney that changed its mind.
    Ah Li lives here: her bench stands in the light of that window, the oven behind her glows, and the bottles look on"""
    import home
    import isles_village
    H = home.Home("white_house", 41)
    m, rng, h = H.m, H.rng, H.h
    X, hx, hz, F, T = 2.15, 2.5, 2.1, 0.42, 2.45       # X: how far in front of the middle its face stands
    g = h.sub((0, 0, X - hx), PI / 2)
    plinth(g, hx, hz, F, rng)
    roof = gable_roof(g, hx, hz, 4.35, 2.62, rng, over=0.42, hollow=0.25, lift=0.16, curl=0.2, solid=False)
    lime = dapple(K.lime, 0.05, 1.1, 2.0)
    walls(g, hx, hz, F, T, rng, roof=roof, plaster=lime, beams=False, wear=0.12, left=[("way", -1.15, 0.9, 1.85, None), ("win", 0.72, 0.42, 1.6, 1.6, None)],
          back=[("win", 0.05, 0.9, 0.9, 0.75, dict(flap="side"))], right=[("win", 0, 0.9, 0.9, 0.75, {})], solid=False)
    home.hollow(g, hx, hz, F, T, [("left", -1.15, 0.9, 1.85)])
    home.under_roof(g, hx, roof, hz + 0.42, hz + 0.42, T)
    home.way_in(h.sub((0, 0, X)), -1.15, 0.9, 1.85, rng, F)
    home.planks(H.leaf(h.sub((-1.56, F + 0.025, X - 0.05)), opens=1.5), 0.85, 1.82, rng, K.copper_dark * 1.2)
    # the round window
    w = h.sub((0.72, F + 1.22, X))
    q = np.linspace(0, TAU, 65)
    c = np.stack([np.cos(q), np.sin(q), 0 * q], 1)
    square = c * 0.85 / np.abs(c).max(1, keepdims=True) - V(0, 0, 0.006)
    face = np.stack([c * 0.68 + (square - c * 0.68) * k for k in (0, 0.5, 1)])
    w.add(sheet(face, (0, 0, 1), face[..., :2] + V(0.72, F + 1.22)), "plaster", lime, wear=0.12)
    w.add(sheet(np.stack([c * 0.68, c * 0.68 - V(0, 0, 0.26)]), lambda p: -p * [1, 1, 0]), "plaster", K.lime)
    tip = lambda p: p.rot_x(PI / 2)
    w.add(tip(lathe([(0.66, -0.02), (0.68, 0.05), (0.76, 0.055), (0.79, 0.0)][::-1], 40, 0.5)), "wood", K.timber)
    w.add(tip(lathe([(0.7, -0.14), (0, -0.14)], 40)), "paper", K.paper, glow=0.3)
    for r in (0.24, 0.47):
        w.add(tube([V(np.cos(q) * r, np.sin(q) * r, -0.12) for q in np.linspace(0, TAU, 33)[:-1]], 0.014, 5, closed=True), "wood", K.timber)
    for i in range(8):
        w.add(box(0.44 if i % 2 else 0.68, 0.026, 0.035).move(0.46 if i % 2 else 0.34, 0, -0.12).rot_z(i * TAU / 8), "wood", K.timber)
    for i, x in enumerate((-0.42, -0.16, 0.12, 0.4)):  # bottles on the sill
        bottle(w.sub((x, -0.68 + 0.02 + (0.12 if abs(x) > 0.3 else 0.02), -0.03)), rng, 0.2 + 0.05 * (i % 2), lit=i == 1)
    w.lamp("window", (0, 0, 0.55), energy=1.3, reach=6.0)
    # the chimney
    path = curve([(1.05, 3.0, -0.75), (1.05, 3.9, -0.75), (1.12, 4.35, -0.75), (1.48, 4.75, -0.72), (1.55, 5.2, -0.72), (1.40, 5.65, -0.75)], 5)
    h.add(beam(path, 0.5, 0.5, (0, 0, 1)), "plaster", dapple(K.lime, 0.12, 0.7), wear=0.3)
    e = h.sub(tuple(path[-1]))
    e.add(box(0.62, 0.1, 0.62, 0.02).rot_z(0.3).move(0, 0.02, 0), "stone", K.coping)
    e.add(lathe([(0.0, 0.04), (0.17, 0.04), (0.14, 0.2), (0.17, 0.42), (0.19, 0.44), (0.12, 0.45), (0.1, 0.3), (0, 0.3)], 14, 0.6).rot_z(0.18).move(0, 0.03, 0), "paint", K.clay, wear=0.8)
    # shelves along the side wall
    s = h.sub((hz + 0.02, 0, 0.35), PI / 2)
    W = 2.7
    for x in (-W / 2, 0, W / 2):
        s.add(box(0.06, 1.72, 0.3, 0.008).move(x, 0.8, 0.2), "wood", tone(rng, K.weathered))
    for y in (0.3, 0.76, 1.2):
        s.add(box(W + 0.12, 0.045, 0.36, 0.008).move(0, y, 0.2), "wood", tone(rng, K.weathered))
        x = -W / 2 + 0.14
        while x < W / 2 - 0.1:
            hh = rng.uniform(0.2, 0.36)
            if abs(x) > 0.1 and rng.uniform() < 0.88:
                bottle(s.sub((x, y + 0.022, 0.2 + rng.uniform(-0.07, 0.09))), rng, hh, lit=rng.uniform() < 0.09)
            x += rng.uniform(0.15, 0.22)
    pent = Slope(W / 2 + 0.2, W / 2 + 0.2, 0.62, 2.02, 1.74, 0.1, 0.05, 0.02)
    tiled(s, pent, rng, pitch=0.25, seg=2)
    boards_under(s, pent, rng, rafters=0.45)
    for k in (-1, 1):
        verge(s, pent, k)
    s.solid((0, 0.85, 0.2), (W + 0.12, 1.75, 0.38))
    s.lamp("lamp", (0.0, 1.55, 0.75), energy=0.7, reach=4.5)
    # a dead branch with bottles on its fingers
    t = h.sub((-2.75, 0, 2.35))
    limbs = [[(0, -0.3, 0), (0.04, 0.7, 0.02), (-0.03, 1.2, 0.0)], [(-0.02, 1.15, 0), (-0.3, 1.55, 0.1), (-0.42, 1.95, 0.12)], [(-0.02, 1.1, 0), (0.28, 1.5, -0.08), (0.5, 1.75, -0.05)], [(0.02, 0.8, 0.02), (0.3, 1.02, 0.2), (0.42, 1.28, 0.25)],
             [(-0.02, 1.18, 0), (0.02, 1.7, -0.14), (0.0, 2.15, -0.2)], [(0.02, 0.6, 0), (-0.3, 0.88, -0.12), (-0.42, 1.1, -0.15)], [(-0.3, 1.55, 0.1), (-0.55, 1.7, 0.2), (-0.62, 1.88, 0.24)]]
    for i, l in enumerate(limbs):
        t.add(tube(curve(l, 4), [0.06 - 0.025 * u if i == 0 else 0.032 - 0.018 * u for u in np.linspace(0, 1, 9)], 6), "wood", K.pale * 0.9)
        if i:
            lid = Model("b")
            bottle(At(lid), rng, 0.27, lit=i in (2, 4))
            for kind, ps in lid.bins.items():
                for p, col, aux, _ in ps:
                    t.add(p.rot_x(PI).move(0, 0.24, 0).at(l[-1]), kind, col, glow=aux[:, 1])
    t.post((0, 0, 0), 0.1, 1.6)
    # small things
    h.add(box(1.25, 0.34, 0.45, 0.05, grain=0).move(-1.15, 0.05, X + 0.32), "stone", K.coping)
    h.solid((-1.15, 0.17, X + 0.4), (1.25, 0.12, 1.0), tilt=0.45)
    crate(h.sub((0.45, 0, X + 0.6), 0.1), 0.62, 0.3, 0.4, rng=rng)
    for x in (-0.18, 0.02, 0.2):
        bottle(h.sub((0.45 + x, 0.05, X + 0.6 + x * 0.2)), rng, 0.4)
    stool = h.sub((1.35, 0, X + 0.75))
    stool.add(cylinder(0.19, 0.05, 14, bevel=0.012).move(0, 0.38, 0), "wood", K.weathered)
    for i in range(3):
        a = i * TAU / 3 + 0.4
        stool.add(rod((np.sin(a) * 0.19, 0, np.cos(a) * 0.19), (np.sin(a) * 0.11, 0.39, np.cos(a) * 0.11), 0.018, 6), "wood", K.weathered)
    broom(h.sub((-0.52, 0.0, X + 0.36), PI), 0.17)
    lantern(h.sub((-0.52, F + 1.98, X + 0.2)), 0.12, 0.27, light=0.8)
    h.add(rod((-0.52, F + 1.98, X - 0.02), (-0.52, F + 2.0, X + 0.24), 0.012, 5), "metal", K.iron, wear=0.8)
    plant(h.sub((-1.95, 0, X + 0.4)), rng, 0.17, 0.42, bloom=V(0.3, 0.32, 0.62))
    h.mark("door", (-1.15, 0.0, X + 1.05))
    h.mark("shelf", (hz + 1.05, 0.0, 0.35), PI / 2)
    # ---- within
    r = H.r
    home.lining(r.sub((0, 0, X - hx), PI / 2), hx, hz, F, T, [("left", "door", -1.15, 0, 0.9, 1.85), ("back", "win", 0.05, 0.9, 0.9, 0.75), ("right", "win", 0, 0.9, 0.9, 0.75)],
                roof=roof, color=dapple(K.lime * 0.96, 0.06, 1.2, 8.0), beams=False, skirting=K.weathered)
    home.boards(r, -hz + 0.18, hz - 0.18, X - 2 * hx + 0.18, X - 0.05, F + 0.022, rng, hexcol(0xA08A6C), 0.22, "z")
    e = r.sub((0.72, F + 1.22, X - 0.2), PI)              # the round window from within
    e.add(tip(lathe([(0.66, 0.0), (0.68, 0.075), (0.75, 0.08), (0.78, -0.01)][::-1], 40, 0.5)), "wood", K.timber)
    e.add(tip(lathe([(0.69, 0.014), (0, 0.014)], 40)), "paper", K.paper, glow=0.3)
    for q in (0.24, 0.47):
        e.add(tube([V(np.cos(a) * q, np.sin(a) * q, 0.034) for a in np.linspace(0, TAU, 33)[:-1]], 0.014, 5, closed=True), "wood", K.timber)
    for i in range(8):
        e.add(box(0.44 if i % 2 else 0.68, 0.026, 0.03).move(0.46 if i % 2 else 0.34, 0, 0.034).rot_z(i * TAU / 8), "wood", K.timber)
    isles_village.lattice(r.sub((0, 0, X - hx), PI / 2), hx, hz, F, [("back", "paper", 0.05, 0.9, 0.9, 0.75), ("right", "paper", 0, 0.9, 0.9, 0.75)])
    isles_village.mender_things(r, rng, F, X, hx, hz)
    H.room.inside(h.point((0, F - 0.3, X - hx)), (2 * hz - 0.1, 4.6, 2 * hx - 0.1))
    return H.save((0.03, 5.0))


# ---------------------------------------------------------------- small buildings


def boarded(at, s, rng, color=K.weathered, width=0.27):
    """a roof of overlapping boards"""
    n = int(round(2 * s.b / width))
    for v0, v1, up in ((0.0, 0.56, 0.045), (0.48, 1.0, 0.0)):
        for i in range(n):
            x = -s.b + (i + 0.5) * 2 * s.b / n
            v = np.linspace(v0, v1 + rng.uniform(-0.02, 0.025), 4)
            at.add(beam(s.p(x, v, 0.02 + up + 0.012 * (i % 2)), 2 * s.b / n - 0.008, 0.028, s.up(), shift=rng.uniform(0, 6)), "wood", tone(rng, color, 0.24))
    for v in (0.22, 0.86):
        at.add(tube(s.p(np.linspace(-s.b - 0.05, s.b + 0.05, 7), v, 0.10 if v < 0.5 else 0.06), 0.03, 6), "wood", K.bamboo)


def _hut_things(H, rng, F, T, S):
    """Old Zhou's: he mends his nets here and sleeps off the morning. S: the colours of small things"""
    r, y = H.r, 0.128
    import home
    home.boards(r, -2.12, 2.12, -1.46, 1.3, y, rng, K.weathered, 0.24)
    # a hammock behind the net at the front
    F.hammock(r.sub((-1.62, 0, 0)), rng, (0.0, 1.55, -1.45), (-0.04, 1.6, 1.47), 0.62, 0.78, blanket=S.sage, cushion=S.madder)
    r.mark("bed_1", (-1.62, 1.03, 0.0), 0)
    lw = r.sub((-2.16, 0, 0), PI / 2)
    T.sea_chart(lw.sub((0.15, 1.52, -0.055)), rng, 0.95, 0.62)
    r.mark("look_1", (-1.75, 0.1, -0.15), PI / 2)
    T.pegs(lw.sub((-0.9, 1.72, -0.055)), rng, ("cape",), step=0.4)
    # the shelf with the floats; the great one has a sea in it
    b = r.sub((-0.55, 0, -1.5))
    b.add(box(1.25, 0.035, 0.3, 0.008).move(0, 1.12, 0.16), "wood", tone(rng, K.weathered))
    for x in (-0.5, 0.5):
        b.add(beam([(x, 0.86, 0.02), (x, 1.1, 0.26)], 0.05, 0.05), "wood", tone(rng, K.timber))
    q = 0.165
    g = b.sub((0.1, 1.145 + q * 0.985, 0.17))
    g.add(sphere(q, 24, 16), "glass", hexcol(0x9CC9BE), wear=0.35)
    X = np.linspace(0, TAU, 25)
    lev = -0.045
    rr = np.sqrt(q * q - lev * lev) * 0.965
    g.add(sheet(np.stack([np.stack([k * rr * np.cos(X), 0 * X + lev, k * rr * np.sin(X)], 1) for k in (0.0, 0.5, 1.0)]), (0, 1, 0)), "paint", lambda p: V(0.05, 0.17, 0.20) * np.ones((len(p), 1)))
    low = np.linspace(np.arcsin(lev / q), -PI / 2, 6)
    g.add(sheet(np.stack([np.stack([q * 0.96 * np.cos(e) * np.cos(X), 0 * X + q * 0.96 * np.sin(e), q * 0.96 * np.cos(e) * np.sin(X)], 1) for e in low]), lambda p: p), "paint", V(0.04, 0.13, 0.17))
    isle = pebble(0.034, 5, (1.5, 0.75, 1.0), 2)
    g.add(isle.move(0.01, lev + 0.004, 0.02), "paint", lambda p: np.where((p[:, 1:2] > np.median(p[:, 1])), V(0.12, 0.2, 0.07), V(0.4, 0.34, 0.24)))
    g.add(pebble(0.02, 8, (1.0, 1.5, 1.0), 2).move(-0.012, lev + 0.026, 0.01), "paint", K.foot * 0.8)
    g.add(pebble(0.009, 9, (1.2, 0.9, 1.2), 1).move(0.036, lev + 0.036, 0.028), "paint", S.chilli)
    g.add(pebble(0.007, 3, (1.4, 0.8, 1), 1).move(-0.075, lev + 0.002, 0.05), "paint", K.foot)
    t = np.linspace(-1.5, 1.5, 11)
    for i in range(4):
        for s in (-1, 1):
            a = i * TAU / 4 + 0.4 + s * t * 0.8
            g.add(tube(np.stack([np.sin(a) * np.cos(t), np.sin(t), np.cos(a) * np.cos(t)], 1) * q * 1.02, 0.0035, 4, caps=False), "rope", C.cord * 0.8)
    g.add(lathe([(0, q * 0.99), (0.022, q), (0.018, q * 1.1), (0, q * 1.12)], 8, 2), "rope", C.cord * 0.75)
    T.floats(b.sub((-0.36, 1.138, 0.15)), rng, 2, 0.085)
    T.bottle(b.sub((0.47, 1.138, 0.14)), rng, "gourd", 0.22)
    r.mark("play_1_n_glass", (-0.45, 0.9, -1.33), 0)
    # the net he is at, hung along the right wall, and where he sits
    net(r, (2.0, 1.78, -0.62), (1.98, 1.72, 1.2), 1.35, rng, 0.16, mesh=0.13, color=K.pale * 0.8, spread=-0.2)
    for z, x in ((-0.62, 2.0), (1.2, 1.98)):
        r.add(tube([(x, 1.75, z), (2.15, 1.98, z)], 0.008, 4), "rope", C.cord)
    st = r.sub((1.28, y, 0.28), PI / 2)
    F.stool(st, rng, 0.17, 0.36, K.weathered, cushion=S.madder)
    r.mark("seat_1", (1.28, y + 0.38, 0.28), PI / 2)
    n = r.sub((1.93, 0.92, 0.42), PI / 2)                          # the needle, its twine still in the mesh
    n.add(extrude([(-0.085, -0.014), (0.06, -0.016), (0.1, 0.0), (0.06, 0.016), (-0.085, 0.014), (-0.07, 0.0)], 0.007).rot_z(-1.0), "wood", K.bamboo)
    n.add(tube(curve([(0.05, -0.07, 0.01), (0.09, 0.0, 0.03), (0.02, 0.12, -0.04), (0.05, 0.3, -0.16)], 5), 0.0035, 4), "rope", C.cord)
    r.mark("look_2", (1.7, 0.1, 0.62), PI / 2)
    T.wool_ball(r.sub((1.52, y, 0.72)), rng, 0.075, C.cord)
    # a clay pot with coals and his kettle on it
    k = r.sub((0.62, y, -0.62))
    k.add(lathe([(0, 0), (0.15, 0), (0.2, 0.1), (0.215, 0.24), (0.2, 0.26), (0.17, 0.25), (0.16, 0.14), (0, 0.12)], 18, 0.7), "paint", dapple(K.clay, 0.2, 0.3), wear=0.7)
    F.embers(k.sub((0, 0.12, 0)), rng, 0.13, 0.05, light=0.8, reach=4.0, logs=2)
    for a in (0.5, 2.6, 4.7):
        k.add(box(0.05, 0.05, 0.05).move(0.17 * np.sin(a), 0.275, 0.17 * np.cos(a)), "paint", K.clay * 0.6)
    F.kettle(k.sub((0, 0.295, 0)), 0.12)
    k.post((0, 0, 0), 0.22, 0.45)
    T.cup(r.sub((0.98, y, -0.22)), fill=S.tea)
    T.shoes(r.sub((-1.02, y, 0.75), PI / 2 + 0.3), rng, ("sandals",))
    T.drying(r, (0.35, 1.95, -0.1), (1.5, 1.98, -0.12), rng, ("garlic", "chillies"), pole=True)
    for x in (0.42, 1.43):                         # by two cords from the roof
        r.add(rod((x, 1.93, -0.11), (x, 2.93, -0.11), 0.005, 4), "rope", C.cord)
    r.add(box(0.62, 0.02, 0.42, 0.004).rot_y(-0.08).move(-0.66, 0.85, -1.12), "wood", tone(rng, K.weathered))      # a lid on the upper crate
    T.plate(r.sub((-0.62, 0.862, -1.08)), rng, "fish")
    H.room.inside((0, 0, 0), (4.3, 2.9, 3.0))


def hut():
    """the net shed: three walls, a board roof with stones on it, everything a boat needs. It has no door"""
    import furniture
    import home
    import trifles
    H = home.Home("hut", 51)
    m, rng, h = H.m, H.rng, H.h
    hx, hz = 2.2, 1.55
    s = Slope(hx + 0.35, hx + 0.35, hz + 0.45, 3.05, 1.92, 0.12, 0.03, 0.07)
    for f in (h, h.sub((0, 0, 0), PI)):
        boarded(f, s, rng)
        boards_under(f, s, rng, off=-0.02, thick=0.05, rafters=0.6)
        roof_stones(f, s, rng, 6)
        roof_stones(f, s, rng, 4, 0.25)
    h.add(tube(s.p(np.linspace(-s.b, s.b, 9), 0.0, 0.13), 0.07, 7), "wood", K.weathered * 0.8)
    b = s.b
    h.hull([(-b, 3.1, 0), (b, 3.1, 0)] + [(x, 1.98, z) for x in (-b, b) for z in (-2, 2)])
    h.add(box(2 * hx + 0.2, 1.62, 2 * hz + 0.2, 0.04).move(0, 0.10 - 0.81, 0), "stone", K.foot * 0.9, wear=0.8)
    h.solid((0, -0.7, 0), (2 * hx + 0.2, 1.6, 2 * hz + 0.2))
    steps(h.sub((1.1, -0.42, hz + 0.08)), 1.7, 0.52, 2, rng, 0.32)
    for x in (-hx, 0, hx):
        for z in (-hz, hz):
            y = s.y(abs(z)) - 0.08
            h.add(tube([(x, 0.05, z), (x + rng.uniform(-0.03, 0.03), y / 2, z), (x, y, z)], 0.075, 8), "wood", tone(rng, K.weathered))
            h.post((x, 0, z), 0.09, y)
    for z in (-hz, hz):
        h.add(tube([(-hx - 0.25, s.y(hz) - 0.13, z), (0, s.y(hz) - 0.16, z), (hx + 0.25, s.y(hz) - 0.13, z)], 0.065, 7), "wood", K.weathered)
    for x in (-hx, hx):
        h.add(rod((x, 2.02, -hz), (x, 2.02, hz), 0.055, 6), "wood", K.weathered)
        h.add(rod((x, 2.02, 0), (x, 2.95, 0), 0.05, 6), "wood", K.weathered)
    for f, w, cover in ((h.sub((0, 0, -hz - 0.04), PI), hx, None), (h.sub((hx + 0.04, 0, 0), PI / 2), hz, 1), (h.sub((-hx - 0.04, 0, 0), -PI / 2), hz, 1)):
        n = int(2 * w / 0.2)
        for i in range(n):
            x = -w + (i + 0.5) * 2 * w / n
            y = (s.y(min(abs(x), hz)) if cover else s.y(hz)) - 0.1
            f.add(box(2 * w / n - rng.uniform(0.006, 0.02), y - 0.08, 0.026).shift_uv(rng.uniform(0, 5), i * 0.37).move(x, (y + 0.08) / 2 + rng.uniform(-0.02, 0.02), 0.012 * (i % 2)), "wood", tone(rng, K.plank, 0.26))
        f.solid((0, 1.05, 0), (2 * w, 2.1, 0.08))
    net(h, (-1.95, 1.9, 1.42), (-0.15, 1.9, 1.42), 1.25, rng, 0.2)
    net(h, (0.2, 1.95, -1.3), (2.0, 1.95, -1.3), 1.5, rng, 0.15)
    oar(h, (0.33, 0.1, -1.05), (0.25, 2.3, -1.44))
    oar(h, (0.17, 0.1, -1.0), (0.1, 2.3, -1.44))
    barrel(h.sub((1.75, 0.1, -1.12)), 0.29, 0.68)
    barrel(h.sub((1.13, 0.1, -1.2)), 0.26, 0.6)
    crate(h.sub((-0.62, 0.1, -1.08), 0.05), 0.8, 0.42, 0.5, rng=rng)
    crate(h.sub((-0.66, 0.52, -1.12), -0.08), 0.6, 0.32, 0.42, rng=rng)
    coil(h.sub((1.0, 0.12, -0.98)), 0.2, 4, 0.026)
    hung_coil(h.sub((hx - 0.06, 1.65, 0.6), -PI / 2), 0.2)
    hung_coil(h.sub((hx - 0.06, 1.7, 0.05), -PI / 2), 0.17, C.tarred)
    for i, (x, y, z, r) in enumerate(((-1.2, 0.27, -1.2, 0.16), (-0.12, 0.24, -1.3, 0.13), (1.95, 0.30, 1.05, 0.18), (-2.32, 1.2, 1.62, 0.15), (-2.3, 0.86, 1.64, 0.17))):
        float_ball(h.sub((x, y, z)), r, (K.net, V(0.09, 0.2, 0.19), V(0.08, 0.16, 0.21), V(0.16, 0.23, 0.16), K.net)[i])
    h.add(rod((-2.32, 1.95, 1.6), (-2.31, 0.85, 1.64), 0.01, 5), "rope", C.cord)
    lantern(h.sub((0.55, 1.93, 1.3)), 0.12, 0.27, light=0.9)
    bucket(h.sub((1.72, 0.12, 1.2)))
    # nets to dry outside
    for z in (-0.9, 1.3):
        h.add(tube([(-3.35, -1.4, z), (-3.33, 0.8, z), (-3.35, 1.55, z)], 0.045, 7), "wood", K.weathered)
        h.post((-3.35, 0, z), 0.07, 1.5)
    h.add(rod((-3.35, 1.5, -1.1), (-3.35, 1.5, 1.5), 0.035, 6), "wood", K.bamboo)
    net(h, (-3.35, 1.52, -0.95), (-3.35, 1.52, 1.35), 1.15, rng, 0.02, spread=0.15)
    h.mark("inside", (0.2, 0.1, 0.2))
    _hut_things(H, np.random.default_rng(1051), furniture, trifles, trifles.T)
    return H.save(age_by=(0.03, 6.0), rays=32)


def gate():
    """the village gate: two posts, a small roof, a lantern"""
    m, rng, h = build("gate", 52)
    X = 1.55
    for x in (-X, X):
        h.add(box(0.62, 1.85, 0.62, 0.05).move(x, -0.62, 0), "stone", K.foot, wear=0.7)
        h.add(box(0.30, 2.75, 0.30, 0.03).move(x, 0.3 + 1.375, 0), "wood", tone(rng, K.timber, 0.08))
        h.add(box(0.36, 0.3, 0.36, 0.02).move(x, 0.45, 0), "metal", K.copper_dark, wear=1.0)
        h.solid((x, 0.9, 0), (0.5, 4.4, 0.5))
        for z in (-0.72, 0.72):
            h.add(box(0.15, 2.0, 0.15, 0.015).move(x, 0.9, z), "wood", tone(rng, K.timber))
            h.add(pebble(0.17, int(x * 10 + z * 100) + 500, (1, 0.7, 1)).move(x, 0, z), "stone", K.foot)
            h.post((x, 0, z), 0.1, 1.9)
        for y in (0.75, 1.62):
            h.add(box(0.07, 0.13, 1.75, 0.01).move(x, y, 0), "wood", tone(rng, K.timber))
        for k in (-1, 1):
            h.add(beam([(x, 2.40, 0), (x, 2.62, k * 0.35), (x, 2.76, k * 0.8)], 0.11, 0.12, (0, 1, -k * 0.7)), "wood", tone(rng, K.timber))
    h.add(beam([(-2.25, 2.62, 0), (0, 2.56, 0), (2.25, 2.62, 0)], 0.2, 0.26), "wood", K.timber)
    h.add(beam([(-2.0, 2.18, 0), (2.0, 2.18, 0)], 0.12, 0.16), "wood", K.timber)
    for x in (-0.55, 0.55):
        h.add(box(0.12, 0.3, 0.12).move(x, 2.36, 0), "wood", K.timber)
    h.add(box(0.95, 0.34, 0.05, 0.012).rot_x(0.12).move(0, 2.42, 0.17), "wood", K.weathered * 1.1)
    for z in (-0.78, 0.78):
        h.add(box(4.1, 0.12, 0.12, 0.01).move(0, 2.82, z), "wood", K.timber)
    gable_roof(h, 1.95, 0.75, 3.75, 3.03, rng, over=0.42, hollow=0.35, lift=0.18, curl=0.28, pitch=0.29)
    for s in (-1, 1):
        w = h.sub((s * X, 0, 0))
        g = w.sub((0.3, 0, 0)) if s > 0 else w.sub((-0.3 - 1.5, 0, 0))
        garden_wall(g, 1.5, rng, 0.95)
    lantern(h.sub((-0.98, 2.12, 0)), 0.17, 0.4, light=1.3, hook=0.1, reach=7.0)
    plant(h.sub((2.35, 0, 0.42)), rng, 0.16, 0.36)
    h.mark("middle", (0, 0, 0))
    return age(m, 0.018, 7.0).save(rays=32)


def shrine():
    """no taller than a child: a stone, a little house, someone's cup of water"""
    m, rng, h = build("shrine", 53)
    h.add(box(0.95, 1.1, 0.8, 0.04).move(0, -0.4, 0), "stone", K.foot, wear=0.5)
    h.add(box(0.74, 0.3, 0.6, 0.035).move(0, 0.29, 0), "stone", K.coping)
    h.add(box(0.82, 0.07, 0.68, 0.02).move(0, 0.46, 0), "stone", K.coping * 0.9)
    h.solid((0, 0.1, 0), (0.95, 0.8, 0.8))
    h.solid((0, 0.85, 0), (0.6, 0.8, 0.5))
    k = At(m, h.point((0, 0.47, -0.02)), h.yaw, 0.3)  # a whole house at a third of its size
    hx, hz = 0.82, 0.66
    k.add(box(2 * hx + 0.3, 0.12, 2 * hz + 0.3, 0.02).move(0, 0.06, 0), "wood", K.timber)
    roof = gable_roof(k, hx, hz, 2.62, 1.85, rng, over=0.42, hollow=0.45, lift=0.22, curl=0.3, pitch=0.26, rafters=0.3)
    walls(k, hx, hz, 0.12, 1.75, rng, roof=roof, posts=9, front=[("win", 0, 0.22, 1.0, 1.15, dict(glow=0.35))])
    # rope and folded paper
    line = [(x, 1.70 - 0.16 * (1 - (x / 0.95) ** 2), hz + 0.26) for x in np.linspace(-0.95, 0.95, 13)]
    k.add(tube(line, lambda u: 0.035 + 0.05 * np.sin(u * PI), 8), "rope", K.straw)
    for x in (-0.5, 0.0, 0.5):
        y = 1.66 - 0.16 * (1 - (x / 0.95) ** 2)
        for i in range(3):
            q = 0.05 * (1 if i % 2 else -1)
            k.add(box(0.13, 0.15, 0.012).rot_z(0.25 if i % 2 else -0.25).move(x + q, y - 0.12 - 0.13 * i, hz + 0.27 + 0.01 * i), "cloth", K.linen * 1.05, sway=0.12, phase=0.3)
    f = h.sub((0, 0.495, 0.26))
    f.add(lathe([(0, 0), (0.022, 0), (0.034, 0.045), (0.03, 0.045), (0.02, 0.012), (0, 0.012)], 12, 0.6).move(-0.1, 0, 0.02), "paint", C.celadon, wear=0.2)
    f.add(lathe([(0, 0), (0.025, 0), (0.036, 0.05), (0.016, 0.09), (0.02, 0.1), (0.012, 0.1), (0, 0.06)], 12, 0.8).move(0.24, 0, 0.0), "paint", K.blue, wear=0.2)
    for i in range(5):
        a = i * 1.9
        tip = V(0.24 + np.sin(a) * 0.05, 0.19 + 0.02 * (i % 3), np.cos(a) * 0.04)
        f.add(tube([(0.24, 0.08, 0), tip * V(1, 0.75, 0.6) + V(0, 0.02, 0), tip], 0.0035, 4), "leaf", V(0.06, 0.1, 0.04), glow=0.3)
        f.add(icosphere(1).scale(0.016, 0.012, 0.016).at(tip), "leaf", V(0.62, 0.6, 0.55), glow=0.4)
    for i, r in enumerate((0.075, 0.055, 0.04, 0.026)):
        h.add(pebble(r, 700 + i, (1.15, 0.6, 1)).move(-0.40 + 0.008 * i, 0.165 + (0.04, 0.115, 0.17, 0.205)[i], 0.32), "stone", tone(rng, K.foot, 0.2))
    h.lamp("lamp", (0, 0.72, 0.42), energy=0.6, reach=3.5)
    h.mark("offering", (0.05, 0.5, 0.3))
    return m.save(rays=40, far=1.0)


def pavilion():
    """six posts, a roof, a place to sit out the rain"""
    m, rng, h = build("pavilion", 54)
    A, F = 1.95, 0.34  # from the middle to a side; floor height
    half = A * np.tan(PI / 6)
    corner = A / np.cos(PI / 6)
    hexa = lambda r, y0, y1: lathe([(0, y0), (r, y0), (r, y1 - 0.02), (r - 0.02, y1), (0, y1)], 6, 0.3).rot_y(PI / 6 + PI / 6)
    h.add(hexa(corner + 0.36, DEEP, F - 0.08), "stone", K.foot, wear=0.9)
    h.add(hexa(corner + 0.44, F - 0.09, F), "stone", K.coping, wear=0.0)
    h.add(lathe([(1.35, F + 0.002), (1.25, F + 0.004)], 40), "metal", K.copper_dark, wear=0.9)
    for r0, r1, n in ((0.0, 0.6, 1), (0.62, 1.24, 9), (1.37, 1.95, 14)):
        for i in range(n):
            a = np.linspace(i + 0.02, i + 0.98, 5 if n > 1 else 25) * TAU / n
            P = np.stack([np.stack([r * np.sin(a), 0 * a + F + 0.004, r * np.cos(a)], 1) for r in (max(r0, 1e-3), r1)])
            h.add(sheet(P, (0, 1, 0)).shift_uv(i * 1.7, r0), "stone", tone(rng, K.coping, 0.12))
    m.solid_hull([(np.sin(i * PI / 3 + PI / 6) * (corner + 0.42), y, np.cos(i * PI / 3 + PI / 6) * (corner + 0.42)) for i in range(6) for y in (DEEP, F)])
    T = 2.55
    s = Slope(0.0, (A + 0.85) * np.tan(PI / 6), A + 0.85, 4.35, 2.55, 0.75, 0.42, 0.0)
    v = np.linspace(0, 1, 11)
    for i in range(6):
        f = h.sub((0, 0, 0), i * PI / 3)
        tiled(f, s, rng, pitch=0.27, seg=7)
        boards_under(f, s, rng, rafters=0.34)
        line = s.p(s.half(v), v)
        line[-1] += V(0.06, 0.07, 0.1)
        ridge(f, line, rng, 0.15, 0.15, ends=False)
        f.add(tube([line[-1] + V(0, 0.05, 0), line[-1] + V(0.05, 0.14, 0.09), line[-1] + V(0.06, 0.27, 0.10)], [0.07, 0.05, 0.02], 7), "tile", K.tile * 0.85)
        p = f.sub((half, 0, A))
        p.add(lathe([(0, F), (0.17, F), (0.17, F + 0.08), (0.12, F + 0.14), (0, F + 0.14)], 14, 0.4), "stone", K.coping)
        p.add(lathe([(0.085, F + 0.12), (0.09, F + 1.0), (0.08, T)], 12), "wood", tone(rng, K.timber, 0.08))
        p.post((0, F, 0), 0.1, T - F)
        f.add(box(2 * half, 0.17, 0.13, 0.012).move(0, T - 0.12, A), "wood", tone(rng, K.timber))
        f.add(box(2 * half, 0.07, 0.07, 0.01).move(0, T - 0.48, A), "wood", tone(rng, K.timber))
        for k in range(1, 7):
            f.add(box(0.025, 0.2, 0.025).move(-half + 2 * half * k / 7, T - 0.33, A), "wood", K.timber)
        for k in (-1, 1):
            f.add(beam([(k * (half - 0.05), T - 0.85, A), (k * (half - 0.32), T - 0.55, A)], 0.05, 0.07, (0, 0, 1)), "wood", K.timber)
        if i == 0:
            continue
        b = f.sub((0, F, A - 0.17))
        b.add(box(2 * half - 0.16, 0.055, 0.40, 0.012).move(0, 0.43, 0), "wood", tone(rng, K.weathered))
        for x in (-half + 0.22, half - 0.22):
            b.add(box(0.07, 0.41, 0.32, 0.01).move(x, 0.2, 0), "wood", K.timber)
        b.add(beam([(-half + 0.05, 0.86, 0.30), (half - 0.05, 0.86, 0.30)], 0.07, 0.055), "wood", tone(rng, K.timber))
        for k in range(8):
            x = -half + 0.2 + (2 * half - 0.4) * k / 7
            b.add(tube([(x, 0.45, 0.19), (x, 0.62, 0.31), (x, 0.86, 0.30)], 0.013, 5), "wood", K.timber)
        b.solid((0, 0.23, 0), (2 * half - 0.1, 0.46, 0.42))
        b.solid((0, 0.65, 0.26), (2 * half - 0.1, 0.5, 0.1))
    h.add(lathe([(0, 0), (0.26, 0), (0.3, 0.08), (0.15, 0.17), (0.12, 0.24), (0.22, 0.42), (0.18, 0.58), (0.05, 0.68), (0.03, 0.9), (0, 0.92)], 18, 0.7).move(0, 4.33, 0), "metal", K.copper, wear=0.9)
    h.hull([(0, 4.5, 0)] + [(np.sin(i * PI / 3 + PI / 6) * 3.2, 2.85, np.cos(i * PI / 3 + PI / 6) * 3.2) for i in range(6)] + [(np.sin(i * PI / 3 + PI / 6) * 1.5, 3.05, np.cos(i * PI / 3 + PI / 6) * 1.5) for i in range(6)])
    steps(h.sub((0, 0, A + 0.36)), 1.6, F, 1, rng, 0.34)
    h.add(rod((0, 3.35, 0), (0, 2.75, 0), 0.01, 5), "rope", C.tarred)
    lantern(h.sub((0, 2.8, 0)), 0.18, 0.4, light=1.3, reach=7.0)
    t = h.sub((-0.95, F + 0.46, -1.42), PI + 0.52)
    t.add(lathe([(0, 0), (0.05, 0), (0.075, 0.04), (0.07, 0.09), (0.03, 0.11), (0.03, 0.12), (0, 0.125)], 14, 0.6), "paint", C.celadon * 0.8, wear=0.3)
    t.add(tube([(0.07, 0.04, 0), (0.1, 0.06, 0), (0.115, 0.095, 0)], [0.014, 0.011, 0.008], 6), "paint", C.celadon * 0.8, wear=0.3)
    h.mark("middle", (0, F + 0.004, 0))
    h.mark("seat", (0, F + 0.46, -A + 0.2))
    return m.save(rays=32)


MAKERS = [lighthouse, lighthouse_bucket, mirror, observatory, obs_terrace, house_a, house_b, house_b_wheel, house_c, house_d, white_house, hut, gate, shrine, pavilion]

if __name__ == "__main__":
    want = sys.argv[1:]
    for make in MAKERS:
        if not want or make.__name__ in want:
            make()
