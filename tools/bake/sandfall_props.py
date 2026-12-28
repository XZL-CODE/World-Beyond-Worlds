"""World 3, the Sandfall: ruins of rose sandstone, oasis houses of rammed earth, tents, camels, the sundial court, the glass kiln.

    python3 tools/bake/sandfall_props.py [name ...]      then: tools/dev.sh pack name ...

Buildings are drawn in the frames of isles_buildings.py (see At there): x to the right of someone who looks at the front, y up, z
towards them. A finished prop faces -z, stands on y = 0 and has a foundation down to DEEP."""
import sys

import numpy as np
from numba import njit

import isles_buildings as ib
from common_props import blend, box_uv, ease, facet, lash, laid_rope, ribbon, rubble as found_stone, slab, surface, timber
from isles_buildings import DEEP, PI, At, age, basket, build, coil, dapple, hang, jar, sheet, steps, tone
from isles_props import limb, soft
from kit import C, TAU, V, Model, Part, arc, box, curve, cylinder, extrude, flat_normals, group, hexcol, icosphere, lathe, norm, patch, rod, smooth_normals, sphere, tube

from noise import fbm


class S:
    """colours of the Sandfall, linear"""
    rose, pale, deep, sand, floor = map(hexcol, (0xBF917A, 0xD6B89C, 0x8E6050, 0xCDA680, 0xC9B79E))
    earth, clay, lime, brick, soot = map(hexcol, (0xC09A78, 0xA97F60, 0xD8C6A8, 0xA8735A, 0x2C2522))
    poplar, twig, old_wood, fresh = map(hexcol, (0x96836A, 0x7C6850, 0x6E5B47, 0xB99C74))
    indigo, madder, cream, ochre, faded = map(hexcol, (0x34486A, 0x7E4438, 0xD8C8A6, 0xB08848, 0x6F7E92))
    bronze, green, gold, iron = map(hexcol, (0x94713F, 0x5F8878, 0xC29A54, 0x35302C))
    hair, hair_light, coat, coat_dark, muzzle = map(hexcol, (0x3A302A, 0x5C4C3E, 0xB48C62, 0x7A583C, 0xD0B590))
    apricot, date, melon, pepper = map(hexcol, (0xC98A45, 0x54362A, 0xA3A35E, 0x8A4A34))
    celadon = hexcol(0xA3BFA9)
    ember = V(1.0, 0.34, 0.09)
    dark = V(0.014, 0.012, 0.011)


FIRE = (1.0, 0.55, 0.24)
CARVED, EARTH, GLAZE, WEAVE = "sandfall_ruin", "sandfall_earth", "sandfall_glaze", "sandfall_weave"


# ---------------------------------------------------------------- stone and earth


@njit(cache=True)
def _cloud(P, f, seed, octaves):
    out = np.empty(len(P))
    for i in range(len(P)):
        a, b, c = P[i, 0] * f, P[i, 1] * f, P[i, 2] * f
        out[i] = (fbm(a + 7 * seed, b + 0.31 * c, octaves, seed) + fbm(b + 3, c + 5 * seed + 0.27 * a, octaves, seed + 1) + fbm(c - 0.29 * b, a + 11, octaves, seed + 2)) * 0.53
    return out


def cloud(P, f=1.0, seed=0, octaves=3):
    """soft noise in space, about -1..1: the one of common_props, for a great many small parts"""
    return _cloud(np.asarray(P, float).reshape(-1, 3), float(f), int(seed), int(octaves))


def worn(part, amp=0.01, f=3.0, seed=0):
    """years of weather: every point wanders a little, edges stay edges"""
    return part.bend(lambda p: p + np.stack([cloud(p, f, seed + k * 5) for k in range(3)], 1) * amp)


def weathered(base, seed=0, by=0.16, other=None, k=0.55):
    """a colour that wanders over a wall: sun-bleached here, still red there"""
    def fn(p):
        a, b = cloud(p, 0.35, seed), cloud(p, 1.7, seed + 9)
        c = blend(np.tile(np.asarray(base, float), (len(p), 1)), S.pale if other is None else other, np.clip(0.5 + a, 0, 1) * k)
        return np.clip(c * (1 + by * b + by * 0.6 * a)[:, None], 0.02, 0.8)
    return fn


def carve(at, part, color=None, wear=0.0, swept=0.0, uv=True, seed=0, phase=0.0, **k):
    """adds something cut from sandstone"""
    part = box_uv(part) if uv else part
    return at.add(part, CARVED, weathered(S.rose, seed) if color is None else color, wear=wear, sway=swept, phase=phase, **k)


def mud(at, part, color=None, wear=0.5, uv=True, seed=0, **k):
    """adds something of rammed earth or clay plaster"""
    return at.add(box_uv(part) if uv else part, EARTH, weathered(S.earth, seed, 0.12, S.lime, 0.35) if color is None else color, wear=wear, **k)


def ashlar(w, h, d, seed, amp=0.02, r=0.035):
    """one old block, its edges eaten"""
    return worn(box(w, h, d, r=r), amp, 1.7, seed)


def cube(P, at, half, r=0.0):
    """distance to a box"""
    q = np.abs(P - V(*at)) - np.asarray(half, float) + r
    return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - r


def fluted(y0, y1, r0, r1, seed=0, n=16, deep=0.085, chip=0.05, rows=4, ragged=0.0, top=True):
    """one drum of a column: hollow flutes meeting in sharp edges, its rims chipped. ragged: how uneven it broke off above"""
    a = np.linspace(0, TAU, n * 4 + 1)
    hollow = 1 - deep * np.abs(np.sin(a * n / 2)) ** 1.5
    t = np.concatenate([[0], np.linspace(0.05 / max(y1 - y0, 0.1), 1 - 0.05 / max(y1 - y0, 0.1), rows), [1]])
    pin = np.concatenate([[0.965], np.ones(rows), [0.965]])
    rim = np.stack([np.cos(a), 0 * a, np.sin(a)], 1)
    brk = ragged * (0.55 * np.sin(a + seed) + 0.3 * np.sin(2 * a + seed * 3) + 0.22 * np.sin(5 * a + seed * 7))
    P = np.stack([rim * (hollow * (r0 + (r1 - r0) * v) * q)[:, None] + np.outer(y0 + (y1 - y0 + brk) * v, V(0, 1, 0)) for v, q in zip(t, pin)])
    edge = np.abs(t - 0.5)[:, None] * 2
    bite = np.clip(cloud(P, 1.1, seed) * 1.6 - 0.35, 0, 1).reshape(len(t), -1) * (0.25 + 0.75 * edge ** 3) * chip * 3
    bite[:, -1] = bite[:, 0]
    P = P - rim[None] * bite[..., None]
    p = sheet(P, lambda q: q * [1, 0, 1], np.stack([np.broadcast_to(a * r0, P.shape[:2]), P[..., 1]], -1))
    if top:
        for ring_, s in ((P[-1], 1), (P[0], -1)):
            mid = ring_[:-1].mean(0) - V(0, ragged * 0.35, 0) * (s > 0)
            q = np.stack([ring_, mid + (ring_ - mid) * 0.5 + V(0, ragged * 0.12, 0) * np.sin(a * 3 + seed)[:, None], np.tile(mid, (len(a), 1))])
            p.merge(sheet(q, (0, s, 0), q[..., [0, 2]]))
    return p


def petal(w, h, r, out, curl, n=(6, 7), thick=0.03, point=0.75):
    """one leaf of a lotus, standing at +z on a bell of radius r: w wide, h high, leaning out and curling at its tip"""
    def fn(u, v):
        half = w / 2 * np.sin(np.clip(0.22 + 0.78 * (1 - v) ** point, 0, 1) * PI / 2) * (1 - v ** 7)
        x = (u * 2 - 1) * half
        keel = 0.10 * w * (1 - (u * 2 - 1) ** 2)
        z = out * v ** 1.8 + curl * np.maximum(v - 0.72, 0) ** 2 * 9 + keel
        a = x / r
        return np.sin(a) * (r + z), h * v - curl * np.maximum(v - 0.86, 0) ** 2 * 14, np.cos(a) * (r + z)
    return patch(*n, fn, thick=thick)


def lotus_capital(r, seed=0, gone=()):
    """a bell held by two rings of lotus leaves, and the slab the beam once lay on. 2.3 r high, from y 0 up"""
    out = lathe([(0, -0.02), (r * 1.02, -0.02), (r * 1.12, 0.05 * r), (r * 1.02, 0.14 * r), (r * 0.98, 0.2 * r), (r * 1.05, 0.8 * r), (r * 1.35, 1.5 * r), (r * 1.5, 1.75 * r), (0, 1.75 * r)], 32, 0.6)
    for i in range(8):
        for ring_, (w, h, lean, curl, y) in enumerate(((0.80, 1.15, 0.30, 0.20, 0.18), (0.74, 1.60, 0.52, 0.16, 0.2))):
            if (ring_, i) in gone:
                continue
            p = petal(w * r, h * r, r * (1.04 if ring_ == 0 else 0.98), lean * r, curl * r, thick=0.05 * r)
            out.merge(p.rot_y((i + 0.5 * ring_) * TAU / 8).move(0, y * r, 0))
    s = 1.52 * r
    side = [(x, -s + 0.16 * r * (1 - (x / s) ** 2)) for x in np.linspace(-s, s, 8)[:-1]]
    rim = []
    for k in range(4):
        c, q = np.cos(k * PI / 2), np.sin(k * PI / 2)
        rim += [(x * c - y * q, x * q + y * c) for x, y in side]
    slab_ = extrude(rim, 0.45 * r, bevel=0.05 * r).rot_x(-PI / 2).move(0, 1.74 * r, 0)
    out.merge(slab_)
    return worn(out, 0.02, 1.3, seed)


def column(at, y0, y1, r, seed=0, capital=True, broken=0.0, base=False, taper=0.86, drum=1.7, solid=True, lean=0.0, gone=()):
    """a fluted column from y0 up to y1 (the top of its shaft). broken: it ends in a break this uneven, and has no capital"""
    rng = np.random.default_rng(seed)
    n = max(1, round((y1 - y0) / drum))
    ys = np.linspace(y0, y1, n + 1)
    ys[1:-1] += rng.uniform(-0.12, 0.12, n - 1)
    rad = lambda y: r * (1 - (1 - taper) * np.clip((y - y0) / 12.0, 0, 1.2) ** 1.4)
    paint = weathered(S.rose, seed)
    tip = lambda p, y: p.rot_z(lean).at((0, 0, 0))
    for i, (a, b) in enumerate(zip(ys[:-1], ys[1:])):
        last = broken and i == n - 1
        p = fluted(0, b - a - 0.012, rad(a), rad(b), seed * 31 + i, ragged=broken if last else 0.0, chip=0.05 if not last else 0.08, top=last)
        p.rot_y(rng.uniform(-0.03, 0.03)).rot_z(rng.normal(0, 0.004)).move(*(rng.normal(0, 0.014, 2).tolist() + [0]))
        p.move(0, a, 0)
        carve(at, tip(p, a), uv=False, seed=seed, phase=(i * 0.37 + seed * 0.13) % 1, color=lambda q, k=rng.uniform(0.9, 1.1): paint(q) * k)
    if base:
        carve(at, tip(lathe([(0, 0.28), (r * 1.42, 0.28), (r * 1.46, 0.36), (r * 1.40, 0.50), (r * 1.18, 0.54), (r * 1.14, 0.62), (r * 1.26, 0.70), (r * 1.2, 0.80), (r * 1.0, 0.82)], 32, 0.7).move(0, y0 - 0.8, 0), 0), seed=seed)
        carve(at, ashlar(r * 3, 1.2, r * 3, seed + 3).move(0, y0 - 1.08, 0), seed=seed)
    if capital:
        carve(at, tip(lotus_capital(rad(y1), seed, gone).rot_y(rng.uniform(-0.05, 0.05)).move(0, y1, 0), y1), seed=seed + 1)
    if solid:
        at.post((0, y0, 0), r, (y1 + (rad(y1) * 2.2 if capital else 0)) - y0)
        if base:
            at.solid((0, y0 - 0.6, 0), (r * 2.9, 1.2, r * 2.9))


def old_wall(at, length, high, thick, seed=0, cell=0.22, kind=EARTH, gnaw=0.22, batter=0.10, holes=(), ends=(True, True), color=None, wear=0.8, foot=-1.0, rough=0.06, extra=None, solid=True, uv=1.0):
    """a wall standing on the ground from x = 0 to `length`, `high` a height or a function of x. The wind has eaten its foot.
    holes: (x, y, half width, half height) of what goes through. extra: fn(P, d) -> d cuts or adds more"""
    top = high if callable(high) else (lambda x: np.full_like(x, high))
    X = np.linspace(0, length, 40)
    tall = float(np.max(top(X)))

    def f(P):
        x, y, z = P.T
        n = cloud(P, 0.8, seed)
        eaten = gnaw * np.exp(-((y - 0.42) / 0.40) ** 2) * np.clip(0.65 + 0.9 * cloud(P * [1, 0.3, 1], 0.45, seed + 4), 0, 1.5)
        half = thick / 2 * (1 + batter * (1 - y / max(tall, 1)) * 2) - eaten
        lid = top(x) + 0.16 * cloud(P * [1, 0, 1], 0.9, seed + 7) - 0.10 * (z / thick) ** 2 * 4
        side = np.abs(z) - half
        d = np.maximum(side, (y - lid) * 0.8)
        d = np.maximum(d, np.maximum(-x, x - length) + 0.05 * n)
        d = d - rough * n - rough * 0.45 * cloud(P, 2.6, seed + 2)
        for hx, hy, a, b in holes:
            d = np.maximum(d, -(np.hypot(np.maximum(np.abs(x - hx) - a * 0.5, 0) / 0.5, np.maximum(np.abs(y - hy) - b * 0.6, 0) / 0.4 * a / max(b, 0.01)) - a))
        return extra(P, d) if extra else d
    p = surface(f, (-0.3, foot, -thick * 0.95), (length + 0.3, tall + 0.6, thick * 0.95), cell)
    p = box_uv(p)
    p.uv = p.uv * uv
    at.add(p, kind, color or (weathered(S.earth, seed, 0.14, S.lime, 0.35) if kind == EARTH else weathered(S.rose, seed)), wear=wear, phase=(seed * 0.17) % 1)
    if solid:
        n = max(1, round(length / 1.8))
        xs = np.linspace(0, length, n + 1)
        w = thick / 2 * (1 + batter)
        for a, b in zip(xs[:-1], xs[1:]):
            ha, hb = (float(top(np.array([q]))[0]) for q in (a, b))
            at.hull([(x, y, z) for x, h in ((a, ha), (b, hb)) for y in (DEEP, h) for z in (-w, w)])


def paving(at, w, d, seed, size=1.1, gone=0.0, thick=0.10, lift=0.05, color=None, skip=None):
    """old floor slabs, some lost under the sand"""
    rng = np.random.default_rng(seed)
    nx, nz = max(1, round(w / size)), max(1, round(d / size))
    for j in range(nz):
        for i in range(nx):
            x, z = -w / 2 + (i + 0.5 + 0.25 * (j % 2) - 0.125) * w / nx, -d / 2 + (j + 0.5) * d / nz
            if rng.uniform() < gone or (skip and skip(x, z)):
                continue
            p = ashlar(w / nx - 0.035, thick, d / nz - 0.035, seed * 100 + j * nx + i, 0.012, 0.02)
            p.rot_x(rng.normal(0, 0.008)).rot_z(rng.normal(0, 0.008)).move(x, lift - thick / 2 + rng.uniform(-0.03, 0.01), z)
            carve(at, p, color=tone(rng, S.floor if color is None else color, 0.12), swept=0.35, phase=rng.uniform())


def fallen_stones(at, spots, seed, kind=CARVED):
    """blocks that came down and stayed: (x, z, size)"""
    rng = np.random.default_rng(seed)
    for i, (x, z, s) in enumerate(spots):
        p = ashlar(s * rng.uniform(0.9, 1.6), s * rng.uniform(0.6, 0.9), s * rng.uniform(0.8, 1.1), seed + i, 0.06 * s, 0.05)
        p.rot_z(rng.uniform(-0.3, 0.3)).rot_x(rng.uniform(-0.3, 0.3)).rot_y(rng.uniform(0, 3)).move(x, s * rng.uniform(0.0, 0.25), z)
        at.add(box_uv(p), kind, weathered(S.rose if kind == CARVED else S.earth, seed + i), phase=rng.uniform())
        if s > 0.45:
            at.hull([p.pos.min(0) * k + p.pos.max(0) * (1 - k) for k in np.array(np.meshgrid(*[(0.12, 0.88)] * 3)).reshape(3, -1).T])


# ---------------------------------------------------------------- the ruins


def ruin_column():
    """still standing, up to its knees in sand"""
    m, rng, h = build("ruin_column", 11)
    column(h, -1.8, 8.3, 0.86, 5, lean=0.022, gone=((1, 2),))
    fallen_stones(h, [(1.35, 0.7, 0.4), (-1.2, 1.1, 0.3)], 8)
    m.save(rays=32, far=2.0)


def ruin_column_broken():
    """a stump, and the drum that came down beside it"""
    m, rng, h = build("ruin_column_broken", 12)
    column(h, -1.8, 3.9, 0.88, 23, capital=False, broken=0.55, lean=-0.03)
    d = fluted(0, 1.45, 0.80, 0.78, 71, chip=0.09).rot_x(PI / 2).rot_z(0.3).rot_y(0.7).move(1.45, 0.55, 0.75)
    carve(h, d, uv=True, seed=3)
    h.solid((1.45 + 0.46, 0.45, 0.75 + 0.55), (1.35, 1.7, 1.5), yaw=0.7)
    fallen_stones(h, [(-1.2, 0.9, 0.42), (0.4, 1.6, 0.3), (-0.7, -1.4, 0.35)], 9)
    m.save(rays=32, far=2.0)


def ruin_column_fallen():
    """12 m of column lying along z, cracked through but not apart: one can run on its back"""
    m = Model("ruin_column_fallen")
    rng = np.random.default_rng(13)
    r, up = 0.86, 0.52
    cuts = [-6.0, -4.1, -2.3, -0.4, 1.5, 3.1, 4.4]
    paint = weathered(S.rose, 6)
    for i, (a, b) in enumerate(zip(cuts[:-1], cuts[1:])):
        p = fluted(0, b - a - 0.03, r - 0.012 * i, r - 0.012 * (i + 1), 40 + i, chip=0.08, ragged=0.10 if i in (1, 4) else 0.0)
        p.rot_x(PI / 2).rot_z(rng.uniform(0, 1)).rot_y(rng.normal(0, 0.012)).move(rng.normal(0, 0.035), up + rng.normal(0, 0.02), a)
        carve(m, p, uv=False, color=lambda q, k=rng.uniform(0.9, 1.1): paint(q) * k, phase=rng.uniform())
    cap = lotus_capital(0.76, 9, gone=((0, 1), (1, 5))).rot_x(PI / 2).rot_z(0.5).move(0.04, up - 0.02, 4.42)
    carve(m, cap, seed=7)
    top = up + r - 0.05
    for a, b in ((-6, -2.3), (-2.3, 1.5), (1.5, 4.45)):
        m.solid_hull([(x, y, z) for z in (a, b) for x, y in ((-0.58, top), (0.58, top), (-0.86, up), (0.86, up), (-0.6, -0.25), (0.6, -0.25))])
    m.solid_hull([(x, y, z) for z, k in ((4.4, 1.0), (6.1, 1.35)) for x, y in ((-0.55 * k, top - 0.02), (0.55 * k, top - 0.02), (-0.8 * k, up), (0.8 * k, up), (-0.55 * k, -0.25), (0.55 * k, -0.25))])
    m.save(rays=32, far=1.5)


def voussoirs(at, r, wide, deep, y, z, seed, a0=0.0, a1=PI, n=15, keel=0.0, gone=(), proud=0.0):
    """the stones of an arch, wide in the ring and deep through the wall. keel: how much its crown is drawn up to a point"""
    rng = np.random.default_rng(seed)
    q = lambda a, rr: (np.cos(a) * rr, np.sin(a) * rr + keel * np.maximum(np.sin(a), 0) ** 6)
    for i in range(n):
        if i in gone:
            continue
        s, e = a0 + (a1 - a0) * (i + 0.02) / n, a0 + (a1 - a0) * (i + 0.98) / n
        up = proud * (i == n // 2)
        rim = [q(a, r + wide + up) for a in np.linspace(s, e, 3)] + [q(a, r) for a in np.linspace(e, s, 3)]
        p = extrude(rim, deep, bevel=0.03)
        worn(p, 0.02, 1.5, seed + i).move(rng.normal(0, 0.008), y, z - deep / 2 + rng.normal(0, 0.015))
        carve(at, p, color=tone(rng, S.rose if i % 2 else S.pale, 0.1), phase=rng.uniform())


def frieze(at, length, y, z, seed, size=0.55, gone=0.1):
    """a band of standing lotus leaves along x from 0 to length"""
    rng = np.random.default_rng(seed)
    n = max(2, round(length / size))
    for i in range(n):
        if rng.uniform() < gone:
            continue
        p = petal(length / n * 0.96, 0.62, 40.0, 0.12, 0.10, (4, 5), 0.04).move(0, 0, -40.0)
        carve(at, worn(p, 0.012, 2, seed + i).move((i + 0.5) * length / n, y, z), color=tone(rng, S.pale, 0.12))


def ruin_arch():
    """a gate 14 m high that has forgotten what it was the gate of. One walks through along z"""
    m, rng, h = build("ruin_arch", 14)
    R, SPRING, KEEL, D = 3.3, 5.6, 0.9, 1.55
    top = lambda x: np.interp(x, [-6.6, -5.9, -5.0, -4.2, -3.0, -1.5, 0.5, 2.2, 3.4, 4.6, 5.4, 6.0, 6.6], [6.2, 7.6, 9.6, 10.0, 11.4, 11.9, 13.2, 13.9, 14.0, 13.7, 12.6, 9.4, 8.2])

    def f(P):
        x, y, z = P.T
        n, fine = cloud(P, 0.45, 5), cloud(P, 1.6, 7)
        deep = D + 0.10 * (1 - y / 14) + 0.10 * (y < 0.8) - 0.20 * np.exp(-((y - 0.7) / 0.6) ** 2) * np.clip(0.6 + n, 0, 1.4)
        broad = 5.9 + 0.35 * (1 - y / 14)
        step = np.floor(x / 0.9 + 0.5 * (np.floor(y / 0.6) % 2)) * 0.9
        d = np.maximum(np.abs(z) - deep, np.abs(x) - broad)
        d = np.maximum(d, y - np.floor(top(step) / 0.6) * 0.6 - 0.14 * n)
        a = np.maximum(y - SPRING, 0)
        lift = KEEL * np.clip(a / np.hypot(x, a + 1e-6), 0, 1) ** 6
        opening = np.hypot(x, np.maximum(a - lift, 0)) - R - 0.40
        d = np.maximum(d, -np.where(y < SPRING, np.abs(x) - R, opening))
        for s in (-1, 1):                          # a blind niche in each pier, front and back
            q = np.maximum(np.hypot(x - s * 4.65, np.maximum(y - 4.0, 0)) - 0.55, 1.5 - y)
            d = np.maximum(d, -np.maximum(q, D - 0.35 - np.abs(z)))
        return d - 0.07 * n - 0.035 * fine
    p = box_uv(surface(f, (-7, -1.7, -2.1), (7, 14.6, 2.1), 0.27))
    h.add(p, CARVED, weathered(S.rose, 2), wear=0.75)
    voussoirs(h, R - 0.02, 0.85, 2 * D + 0.3, SPRING, 0, 5, n=17, keel=KEEL, proud=0.25)
    for s in (-1, 1):
        for k in (-1, 1):
            f1 = h.sub((0, 0, 0), 0 if k > 0 else PI)
            c = f1.sub((s * 5.55, 0, D + 0.25))
            column(c, -1.5, 9.0 if (s > 0) == (k > 0) else 4.6, 0.46, 60 + s + 3 * k, capital=(s > 0) == (k > 0), broken=0.0 if (s > 0) == (k > 0) else 0.4, drum=1.5, taper=0.88)
        # the stones the arch springs from
        carve(h, ashlar(1.0, 0.42, 2 * D + 0.55, 70 + s).move(s * (R + 0.32), SPRING - 0.22, 0), color=weathered(S.pale, 3))
        carve(h, ashlar(0.8, 0.22, 2 * D + 0.4, 72 + s).move(s * (R + 0.30), SPRING - 0.52, 0), color=weathered(S.rose, 4))
    for k, l0, l1 in ((1, -3.2, 5.9), (-1, -5.9, 3.2)):
        g = h.sub((0, 0, 0), 0 if k > 0 else PI)
        n = int((l1 - l0) / 1.2)
        for i in range(n):
            carve(g, ashlar(1.17, 0.34, 0.55, 80 + i + k).move(l0 + (i + 0.5) * 1.2, 10.55, D + 0.12), color=tone(rng, S.pale, 0.1), phase=rng.uniform())
        frieze(g.sub((l0, 0, 0)), n * 1.2, 9.82, D + 0.12, 33 + k, 0.6)
    fallen_stones(h, [(-6.6, 1.2, 0.9), (-7.4, 0.1, 0.6), (-5.6, 2.9, 0.7), (-6.9, 2.6, 0.45), (6.9, 1.6, 0.5), (2.9, 2.7, 0.4)], 31)
    # what one bumps into: two piers, the ring of the arch, the wall above it
    for s in (-1, 1):
        h.solid((s * 4.65, (DEEP + SPRING + 1.2) / 2, 0), (2.7, SPRING + 1.2 - DEEP, 2 * D + 0.1))
    a = np.linspace(0, PI, 9)
    for i in range(8):
        pts = []
        for b in (a[i], a[i + 1]):
            x, y = np.cos(b) * R, SPRING + np.sin(b) * R + KEEL * np.sin(b) ** 6
            pts += [(x, y, z) for z in (-D, D)] + [(x * 1.7, max(y + 1.6, SPRING + 1.2), z) for z in (-D, D)]
        h.hull(pts)
    for a, b in zip((-5.9, -4.2, -1.5, 2.2, 5.2), (-4.2, -1.5, 2.2, 5.2, 6.0)):
        h.hull([(x, y, z) for x in (a, b) for y in (SPRING + (4.6 if abs(a + b) < 7 else 1.0), float(top(x)) - 0.2) for z in (-D, D)])
    m.save(rays=40, far=3.5)


def ruin_hall():
    """a hall that lost its roof so long ago that the sky has got used to it. 14 x 19 m, the gate in front, the altar at the far end"""
    m, rng, h = build("ruin_hall", 15)
    X, Z, F = 6.6, 9.2, 0.05
    # the ground
    paving(h, 2 * X - 0.8, 2 * Z - 0.8, 41, 1.25, 0.16, lift=F)
    h.solid((0, F - 0.75, 0), (2 * X + 1, 1.5, 2 * Z + 1))
    # walls: x runs from left to right as one looks at each from inside
    back = h.sub((-X - 0.6, 0, -Z - 0.2))
    old_wall(back, 2 * X + 1.2, lambda x: np.interp(x, [0, 1.5, 2.6, 4.2, 5.5, 8.0, 9.4, 10.6, 12.0, 14.4], [4.6, 5.6, 7.0, 8.6, 9.3, 9.1, 7.6, 6.8, 4.2, 3.4]), 1.15, 51, 0.24, CARVED, 0.16, 0.05,
             extra=lambda P, d: _eye(_niches(P, d, [(1.9, 1.5, 0.55, 2.4), (12.3, 1.0, 0.55, 1.9), (7.2, 0.9, 1.5, 4.0)], 1, 1.15), P, 7.2, 6.7, 0.95))
    for k, prof in ((1, [3.6, 4.6, 5.2, 4.1, 2.6, 1.3, 1.0, 2.2, 2.9, 2.0]), (-1, [3.2, 5.4, 5.9, 5.6, 4.4, 4.9, 3.7, 1.9, 1.2, 1.5])):
        run = np.linspace(0, 2 * Z, 10)
        w = h.sub((X + 0.2, 0, Z), PI / 2) if k > 0 else h.sub((-X - 0.2, 0, -Z), -PI / 2)
        ys = prof[::-1] if k > 0 else prof
        old_wall(w, 2 * Z, lambda x, ys=ys: np.interp(x, run, ys), 0.95, 53 + k, 0.27, CARVED, 0.18, 0.05,
                 extra=lambda P, d: _niches(P, d, [(q, 1.2, 0.5, 2.0) for q in (3.1, 7.2, 11.2, 15.3)], -1, 0.95))
    for k, prof in ((-1, [2.2, 3.4, 5.2, 5.9, 6.0]), (1, [5.6, 5.0, 3.0, 1.6, 0.9])):
        x0 = -X - 0.6 if k < 0 else 2.0
        old_wall(h.sub((x0, 0, Z + 0.1)), X + 0.6 - 2.0, lambda x, prof=prof: np.interp(x, np.linspace(0, X - 1.4, 5), prof), 1.05, 57 + k, 0.24, CARVED, 0.16, 0.05)
        carve(h, ashlar(0.75, 5.2, 1.3, 60 + k).move(k * 1.95, 1.6 if k > 0 else 2.6 - 0.4, Z + 0.1), color=weathered(S.pale, 5))
        h.solid((k * 1.95, 1.6, Z + 0.1), (0.75, 5.2, 1.3))
    carve(h, ashlar(3.4, 0.7, 1.15, 62, 0.04).rot_z(0.62).move(1.3, 3.55, Z + 0.15), color=weathered(S.pale, 6))   # the lintel, fallen from one side
    h.hull([V(1.3 + np.cos(0.62) * a - np.sin(0.62) * b, 3.55 + np.sin(0.62) * a + np.cos(0.62) * b, Z + 0.15 + c) for a in (-1.7, 1.7) for b in (-0.35, 0.35) for c in (-0.55, 0.55)])
    # two rows of columns
    full = {(-1, 0): 0, (-1, 1): 7.6, (-1, 2): 3.0, (-1, 3): 7.7, (1, 0): 7.7, (1, 1): 7.6, (1, 2): 0, (1, 3): 5.4}
    for (s, i), y in full.items():
        c = h.sub((s * 3.7, 0, -6.0 + i * 4.0))
        whole = y > 7
        column(c, 0.86, y if y else 1.7, 0.62, 80 + i + 5 * s, capital=whole, broken=0.0 if whole else 0.45, base=True, drum=1.6, gone=((1, i),))
    # a beam that still knows its work
    carve(h, ashlar(1.0, 0.75, 5.6, 63, 0.03).move(3.7, 9.38, -4.0), color=weathered(S.pale, 7))
    h.solid((3.7, 9.38, -4.0), (1.0, 0.75, 5.6))
    # the dais and the altar
    for i, (w, d, y) in enumerate(((6.4, 3.6, 0.27), (5.2, 2.6, 0.49))):
        n = 5 - i
        for j in range(n):
            carve(h, ashlar(w / n - 0.02, 0.6, d, 64 + 7 * i + j, 0.015).move(-w / 2 + (j + 0.5) * w / n, y - 0.3, -7.0 + 0.0 * i), color=tone(rng, S.floor, 0.1), swept=0.5)
        h.solid((0, y - 0.5, -7.0), (w, 1.0, d))
    at = h.sub((0, 0.49, -7.1))
    carve(at, ashlar(2.3, 0.22, 1.15, 71, 0.012).move(0, 0.11, 0), color=S.pale)
    carve(at, ashlar(1.9, 0.62, 0.85, 72, 0.012).move(0, 0.5, 0), color=weathered(S.rose, 8))
    frieze(at.sub((-0.93, 0, 0)), 1.86, 0.24, 0.42, 9, 0.31, 0.0)
    carve(at, ashlar(2.35, 0.2, 1.2, 73, 0.012).move(0, 0.9, 0), color=S.pale, swept=0.6)
    at.solid((0, 0.5, 0), (2.3, 1.0, 1.15))
    fallen_stones(h, [(-4.6, 3.0, 0.8), (-5.2, 4.2, 0.5), (4.9, 1.6, 0.7), (4.4, 3.4, 0.45), (5.4, 6.8, 0.9), (4.2, 7.6, 0.55), (-2.4, 7.4, 0.4), (3.2, 10.8, 0.6), (-5.5, -7.7, 0.45), (0.9, 11.0, 0.35)], 74)
    h.mark("beacon", (0, F, 0.2))
    h.mark("altar", (0, 0.49 + 1.0, -7.1))
    h.mark("stand", (0, 0.49, -5.95), PI)
    m.save(rays=32, far=4.0)


def _niches(P, d, spots, side, thick):
    """round-headed hollows: (x, foot, half width, height), cut half through the wall from the side z looks to"""
    x, y, z = P.T
    for cx, y0, w, tall in spots:
        q = np.maximum(np.hypot(x - cx, np.maximum(y - y0 - tall + w, 0)) - w, y0 - y)
        d = np.maximum(d, -np.maximum(q, 0.02 - z * side))
    return d


def _eye(d, P, x, y, r):
    """a round window"""
    return np.maximum(d, r - np.hypot(P[:, 0] - x, P[:, 1] - y))


def ruin_court():
    """the walled courtyard where the valley lies on its table. 23 x 23 m, open to the north (-z), its colonnade mostly gone"""
    m, rng, h = build("ruin_court", 16)
    X, B, FZ = 11.3, -11.0, 11.6
    middle = lambda x, z: np.hypot(x, z + 3.5) < 5.2
    paving(h, 13, 15, 42, 1.15, 0.45, lift=0.03, skip=lambda x, z: middle(x, z - 1.0))
    # a round floor under the table: two rings of wedges about one great slab
    c = h.sub((0, 0, -3.5))
    for r0, r1, n in ((0.0, 1.55, 6), (1.58, 3.1, 16), (3.13, 4.5, 24)):
        for i in range(n):
            a0, a1 = (i + 0.012 * 3 / max(r1, 1)) / n * TAU, (i + 1 - 0.012 * 3 / max(r1, 1)) / n * TAU
            if r0 > 3 and i in (4, 5, 13, 19):
                continue
            prof = [(r0, -0.12), (r1, -0.12), (r1, 0.10), (r1 - 0.03, 0.125), (r0 + 0.02, 0.125), (r0, 0.10)]
            p = worn(lathe(prof, 3, start=a0, end=a1), 0.008, 2, i + n)
            carve(c, p, color=tone(rng, S.pale if (i + (n == 16)) % 2 else S.rose, 0.08), swept=0.7, phase=rng.uniform())
    a = np.arange(20) / 20 * TAU
    c.hull(np.vstack([np.stack([np.cos(a) * r, 0 * a + y, np.sin(a) * r], 1) for r, y in ((5.0, -0.3), (4.9, 0.0), (4.45, 0.125))]))
    # walls of rammed earth: the back one with a great hollow behind the table
    prof = lambda x: np.interp(x, [0, 2, 4.2, 6.4, 8.0, 11.5, 15.0, 16.8, 18.8, 21, 23.4], [2.3, 2.9, 3.3, 4.4, 5.9, 6.5, 6.1, 4.6, 3.9, 2.4, 1.7])
    old_wall(h.sub((-X - 0.5, 0, B)), 2 * X + 1.0, prof, 1.5, 81, 0.24, extra=lambda P, d: _niches(P, d, [(11.8, 0.3, 2.3, 4.9), (4.6, 1.1, 0.5, 1.5), (18.8, 1.1, 0.5, 1.5)], 1, 1.5))
    voussoirs(h.sub((0.0, 0, 0)), 2.28, 0.42, 0.42, 2.92, B + 0.86, 82, n=15, gone=(2,))
    for s in (-1, 1):
        for i in range(3):
            carve(h, ashlar(0.46, 0.9, 0.42, 83 + i + s, 0.02).move(s * 2.5, 0.42 + i * 0.93, B + 0.86), color=tone(rng, S.rose if i % 2 else S.pale, 0.1))
    run = np.linspace(0, 22, 12)
    for k, ys in ((1, [1.1, 1.7, 2.6, 3.0, 2.2, 1.4, 0.7, 0.5, 1.2, 2.3, 2.9, 1.9]), (-1, [2.4, 3.1, 3.4, 3.2, 2.5, 2.9, 3.2, 2.0, 1.1, 0.9, 1.6, 2.1])):
        w = h.sub((X, 0, FZ - 0.5), PI / 2) if k > 0 else h.sub((-X, 0, B), -PI / 2)
        old_wall(w, 22.0, lambda x, ys=ys: np.interp(x, run, ys), 1.1, 85 + k, 0.28, holes=[(16.5 if k > 0 else 5.4, 1.75, 0.34, 0.45)])
    for k, ys in ((-1, [2.2, 2.7, 2.1, 1.0, 0.5]), (1, [0.6, 0.9, 1.4, 1.2, 1.9])):
        old_wall(h.sub((-X - 0.4 if k < 0 else 5.0, 0, FZ)), 6.7, lambda x, ys=ys: np.interp(x, np.linspace(0, 6.7, 5), ys), 1.1, 88 + k, 0.26)
    # what is left of the gate and of the walk along the sides
    for s, y in ((-1, 4.7), (1, 2.1)):
        column(h.sub((s * 4.1, 0, FZ)), -1.5, y, 0.62, 90 + s, capital=s < 0, broken=0.0 if s < 0 else 0.4, drum=1.5)
    for s, z, y in ((-1, -7, 3.6), (-1, -2.6, 1.3), (-1, 1.8, 3.7), (-1, 6.2, 0.8), (1, -7, 0.9), (1, -2.6, 3.6), (1, 1.8, 0.45), (1, 6.2, 2.3)):
        whole = y > 3.5
        column(h.sub((s * 7.9, 0, z)), -1.5, y, 0.42, int(100 + z + 20 * s), capital=whole, broken=0.0 if whole else 0.3, drum=1.3)
    # the drums of the one that fell
    for i, (x, z, a) in enumerate(((6.1, 3.6, 0.4), (4.9, 4.7, 0.9), (7.0, 5.0, 2.0))):
        p = fluted(0, 1.1, 0.42, 0.41, 120 + i, chip=0.08).move(0, -0.55, 0).rot_x(PI / 2).rot_y(a).move(x, 0.24, z)
        carve(h, p, uv=False, seed=i, phase=i * 0.3)
        h.solid((x, 0.1, z), (0.74, 1.0, 1.1), yaw=a)
    fallen_stones(h, [(-9.6, 4.6, 0.7), (-8.7, 5.8, 0.4), (9.8, -3.1, 0.6), (9.4, -4.4, 0.4), (3.0, 10.6, 0.5), (-5.6, -9.4, 0.5), (6.8, -9.2, 0.6), (5.8, -9.6, 0.35)], 94, EARTH)
    h.mark("table", (0, 0.125, -3.5))
    m.save(rays=28, far=3.5)


MAKERS = [ruin_column, ruin_column_broken, ruin_column_fallen, ruin_arch, ruin_hall, ruin_court]

if __name__ == "__main__":
    want = sys.argv[1:]
    for make in MAKERS:
        if not want or make.__name__ in want:
            make()
