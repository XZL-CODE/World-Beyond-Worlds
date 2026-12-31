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
REED = hexcol(0xA8946A)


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
    # the drums have no lids: a heart of stone, or one sees the sky through the joints
    top = ys[-2] + 0.05 if broken else y1
    carve(at, tip(lathe([(rad(y0) * 0.86, y0), (rad(top) * 0.86, top)], 14, 0.9), 0), seed=seed)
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
             extra=lambda P, d: _oculus(_niches(P, d, [(1.9, 1.5, 0.55, 2.4), (12.3, 1.0, 0.55, 1.9), (7.2, 0.9, 1.5, 4.0)], 1, 1.15), P, 7.2, 6.7, 0.95))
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


def _oculus(d, P, x, y, r):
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


# ---------------------------------------------------------------- the court of the sundial


SUN_FLOOR, SUN_TRACK, SUN_PLINTH, SIGN_AT, SUN_FOOT = 0.20, 0.62, 1.34, 7.0, 0.80


def bronze(at, part, age_=0.6, color=None, wear=0.9, seed=0, **k):
    """adds something cast in bronze. age_: how far it has gone green"""
    c = S.bronze if color is None else color
    def paint(p):
        n = np.clip(age_ + 0.75 * cloud(p, 1.9, seed) + 0.25 * cloud(p, 9.0, seed + 3), 0, 1)
        return blend(np.tile(np.asarray(c, float), (len(p), 1)), S.green, n)
    return at.add(part, "metal", paint, wear=wear, **k)


def outline(*runs, per=5):
    """a closed line made of soft runs that meet in sharp corners; each run begins where the last one ended"""
    return np.vstack([curve(r, per)[:-1] if len(r) > 2 else V(*r)[:-1] for r in runs])


def stroke(points, widths, per=5):
    """the outline of a brush stroke that swells and thins"""
    P = curve(np.asarray(points, float), per)
    w = np.interp(np.linspace(0, 1, len(P)), np.linspace(0, 1, len(widths)), widths)[:, None] / 2
    t = norm(np.gradient(P, axis=0))
    n = np.stack([-t[:, 1], t[:, 0]], 1)
    return np.vstack([P - n * w, (P + n * w)[::-1]])


def disc(x, y, r, n=18, hole=False):
    a = np.linspace(0, TAU, n + 1)[:-1] * (-1 if hole else 1)
    return np.stack([x + np.cos(a) * r, y + np.sin(a) * r], 1)


def mirrored(half):
    """a figure from its right half, drawn from the bottom up"""
    h = np.asarray(half, float)
    return np.vstack([h, (h * [-1, 1])[::-1]])


def _mountain():
    return [([(-0.60, -0.52), (0.60, -0.52), (0.33, 0.20), (0.20, 0.05), (0.08, 0.24), (-0.06, 0.04), (-0.20, 0.27), (-0.31, 0.16)], []),
            ([(-0.26, 0.40), (-0.18, 0.46), (-0.05, 0.22), (0.08, 0.42), (0.19, 0.24), (0.27, 0.36), (0.0, 0.98)], []),
            ([(-1.0, -0.52), (-0.70, -0.52), (-0.50, 0.02), (-0.68, 0.30)], []), ([(0.70, -0.52), (1.0, -0.52), (0.72, 0.16), (0.52, -0.02)], []),
            (stroke([(-0.95, -0.72), (-0.3, -0.66), (0.3, -0.74), (0.95, -0.68)], [0.03, 0.12, 0.12, 0.03]), []),
            (stroke([(-0.6, -0.93), (0.0, -0.88), (0.6, -0.94)], [0.03, 0.10, 0.03]), [])]


def _wave():
    curl = stroke([(-1.0, -0.42), (-0.62, -0.20), (-0.34, 0.30), (0.02, 0.74), (0.50, 0.76), (0.78, 0.42), (0.66, 0.06), (0.36, 0.06), (0.32, 0.30)],
                  [0.10, 0.34, 0.44, 0.42, 0.34, 0.26, 0.20, 0.16, 0.10], 6)
    return [(curl, []), (disc(0.98, 0.14, 0.09, 10), []), (disc(0.92, -0.10, 0.065, 9), []), (disc(1.0, 0.44, 0.06, 9), []),
            (stroke([(-0.35, -0.30), (0.0, -0.16), (0.35, -0.34), (0.68, -0.26), (1.0, -0.40)], [0.04, 0.17, 0.17, 0.17, 0.04]), []),
            (stroke([(-1.0, -0.66), (-0.66, -0.54), (-0.30, -0.70), (0.06, -0.54), (0.42, -0.70), (0.76, -0.56), (1.0, -0.68)], [0.04, 0.17, 0.17, 0.17, 0.17, 0.17, 0.04]), []),
            (stroke([(-0.7, -0.92), (-0.35, -0.82), (0.0, -0.94), (0.35, -0.82), (0.7, -0.92)], [0.03, 0.13, 0.13, 0.13, 0.03]), [])]


def _crane():
    body = outline([(-0.44, 0.02), (-0.30, -0.22), (0.10, -0.30), (0.52, -0.22), (0.98, -0.36)], [(0.98, -0.36), (0.80, -0.08), (0.36, 0.20), (-0.10, 0.24), (-0.44, 0.02)])
    return [(body, [stroke([(0.02, 0.02), (0.36, 0.02), (0.66, -0.12)], [0.02, 0.06, 0.02], 3)[::-1]]),
            (stroke([(-0.26, 0.04), (-0.50, 0.22), (-0.44, 0.48), (-0.28, 0.68), (-0.36, 0.86)], [0.30, 0.17, 0.13, 0.13, 0.16]), []),
            (outline([(-0.30, 0.98), (-0.48, 0.97), (-0.56, 0.86)], [(-0.56, 0.86), (-0.98, 0.66)], [(-0.98, 0.66), (-0.44, 0.74), (-0.28, 0.82), (-0.30, 0.98)]), []),
            (stroke([(0.06, -0.24), (0.04, -0.60), (0.06, -0.96)], [0.12, 0.08, 0.08], 3), []), (stroke([(-0.20, -0.97), (0.06, -0.93), (0.24, -0.97)], [0.03, 0.08, 0.03], 3), []),
            (stroke([(0.24, -0.24), (0.44, -0.52)], [0.12, 0.08], 2), []), (stroke([(0.46, -0.50), (0.16, -0.66)], [0.08, 0.05], 2), [])]


def _reed():
    out = []
    for x0, x1, y, k in ((-0.42, -0.60, 0.52, 0.9), (0.0, 0.03, 0.92, 1.0), (0.40, 0.62, 0.66, 0.92)):
        top = V(x1, y)
        way = norm(top - V(x0 * 0.5, -0.9))
        out.append((stroke([(x0 * 0.35, -0.96), (x0 * 0.8, -0.2), top - way * 0.44], [0.07, 0.065, 0.06], 4), []))
        out.append((stroke([top - way * 0.47, top - way * 0.40, top - way * 0.12, top - way * 0.05], [0.10, 0.22 * k, 0.22 * k, 0.10], 3), []))
        out.append((stroke([top - way * 0.03, top + way * 0.08], [0.06, 0.02], 2), []))
    for pts, w in (([(-0.10, -0.96), (-0.40, -0.56), (-0.92, -0.34)], 0.17), ([(0.10, -0.96), (0.38, -0.60), (0.96, -0.46)], 0.17), ([(-0.05, -0.90), (-0.26, -0.28), (-0.24, 0.24)], 0.13),
                   ([(0.05, -0.90), (0.22, -0.40), (0.24, 0.16)], 0.13)):
        out.append((stroke(pts, [w * 0.7, w, 0.02]), []))
    return out


def _bell():
    return [(mirrored(outline([(0.70, -0.30), (0.62, -0.02), (0.56, 0.24), (0.44, 0.48), (0.24, 0.62), (0.001, 0.66)])), [disc(0.0, 0.16, 0.13, 12, True), disc(-0.33, 0.12, 0.07, 9, True), disc(0.33, 0.12, 0.07, 9, True)]),
            (mirrored([(0.001, -0.62), (0.96, -0.62), (0.90, -0.52), (0.74, -0.38), (0.001, -0.38)][1:4]), []),
            (disc(0, 0.82, 0.18, 16), [disc(0, 0.83, 0.09, 12, True)]), (disc(0, -0.84, 0.15, 14), [])]


def _fire():
    skin = outline([(0.0, -0.96), (0.52, -0.84), (0.80, -0.42), (0.68, 0.0), (0.74, 0.44)], [(0.74, 0.44), (0.52, 0.22), (0.40, 0.18)], [(0.40, 0.18), (0.40, 0.56), (0.04, 0.99)],
                   [(0.04, 0.99), (0.02, 0.62), (-0.26, 0.34), (-0.38, 0.08)], [(-0.38, 0.08), (-0.44, 0.34), (-0.66, 0.56)], [(-0.66, 0.56), (-0.62, 0.18), (-0.82, -0.34), (-0.56, -0.82), (0.0, -0.96)])
    hollow = outline([(0.0, -0.76), (-0.34, -0.66), (-0.44, -0.34), (-0.16, 0.04), (0.02, 0.36)], [(0.02, 0.36), (0.08, 0.02), (0.38, -0.30), (0.32, -0.64), (0.0, -0.76)])
    drop = outline([(0.0, -0.66), (0.20, -0.50), (0.12, -0.24), (-0.02, -0.02)], [(-0.02, -0.02), (-0.08, -0.22), (-0.24, -0.42), (0.0, -0.66)])
    return [(skin, [hollow]), (drop, [])]


def _star():
    a = np.arange(10) * PI / 5 + PI / 2
    r = np.where(np.arange(10) % 2, 0.42, 1.0)
    big = np.stack([np.cos(a) * r, np.sin(a) * r], 1)
    return [(big, [(big * 0.42)[::-1]]), (big * 0.24, [])]


def _fish():
    skin = outline([(-0.98, 0.06), (-0.70, -0.26), (-0.24, -0.40), (0.22, -0.28), (0.50, -0.06)], [(0.50, -0.06), (0.74, -0.24), (1.0, -0.52)], [(1.0, -0.52), (0.84, 0.0), (1.0, 0.54)],
                   [(1.0, 0.54), (0.74, 0.28), (0.50, 0.10)], [(0.50, 0.10), (0.22, 0.32), (-0.24, 0.44), (-0.70, 0.32), (-0.98, 0.06)])
    gill = stroke([(-0.44, 0.34), (-0.36, 0.04), (-0.46, -0.26)], [0.05, 0.08, 0.05], 3)[::-1]
    scales = [stroke([(x, 0.22 - 0.2 * abs(x)), (x + 0.07, 0.02), (x, -0.18 + 0.2 * abs(x))], [0.02, 0.06, 0.02], 2)[::-1] for x in (-0.14, 0.08, 0.28)]
    return [(skin, [disc(-0.70, 0.10, 0.075, 10, True), gill, *scales]), (stroke([(-0.34, 0.50), (0.02, 0.74), (0.34, 0.42)], [0.05, 0.19, 0.03]), []),
            (stroke([(-0.20, -0.46), (0.06, -0.62), (0.16, -0.66)], [0.12, 0.12, 0.02]), []),
            (stroke([(-0.9, -0.84), (-0.45, -0.74), (0.0, -0.88), (0.45, -0.74), (0.9, -0.86)], [0.03, 0.12, 0.12, 0.12, 0.03]), [])]


def _moon():
    a, b = np.linspace(0.62, TAU - 0.62, 34), np.linspace(TAU - 1.02, 1.02, 26)
    P = np.vstack([np.stack([np.cos(a), np.sin(a)], 1) * 0.94, np.stack([0.42 + np.cos(b) * 0.64, np.sin(b) * 0.64], 1)[1:-1]])
    c, s = np.cos(0.45), np.sin(0.45)
    return [(P @ V((c, s), (-s, c)) + [0.05, 0], [])]


def _tree():
    a = np.linspace(0, TAU, 61)[:-1] - PI / 2
    r = 0.80 + 0.17 * np.abs(np.sin(a * 3.5 + PI / 4)) ** 0.7
    crown = np.stack([np.cos(a) * r, 0.34 + np.sin(a) * r * 0.76], 1)
    gaps = [stroke(p, w, 3)[::-1] for p, w in (([(0.0, -0.18), (-0.02, 0.18), (0.03, 0.66)], [0.14, 0.09, 0.02]), ([(-0.13, 0.02), (-0.30, 0.22), (-0.50, 0.40)], [0.02, 0.09, 0.02]),
                                                ([(0.13, 0.06), (0.30, 0.24), (0.48, 0.46)], [0.02, 0.09, 0.02]))]
    trunk = mirrored(outline([(0.44, -0.97), (0.17, -0.82), (0.12, -0.50)]))
    return [(crown, gaps), (trunk, [])]


def _wheel():
    out = [(disc(0, 0, 0.98, 40), [disc(0, 0, 0.74, 32, True)]), (disc(0, 0, 0.27, 18), [disc(0, 0, 0.10, 10, True)])]
    for i in range(8):
        d = V(np.cos(i * PI / 4 + PI / 8), np.sin(i * PI / 4 + PI / 8))
        out.append((stroke([d * 0.25, d * 0.5, d * 0.76], [0.15, 0.09, 0.15], 2), []))
    return out


def _eye():
    lid = lambda k, h, s: [(np.cos(t) * k, np.sin(t) * h * np.abs(np.sin(t)) ** 0.25 * s) for t in np.linspace(PI, 0, 17)]
    ring_ = np.vstack([V(*lid(0.99, 0.62, -1))[:-1], V(*lid(0.99, 0.62, 1))[::-1][:-1]])
    hole = np.vstack([V(*lid(0.74, 0.42, 1))[:-1], V(*lid(0.74, 0.42, -1))[::-1][:-1]])
    out = [(ring_, [hole]), (disc(0, 0, 0.34, 22), [disc(0, 0, 0.21, 16, True)]), (disc(0, 0, 0.12, 12), [])]
    for x, y, lean in ((-0.66, 0.60, -0.34), (-0.24, 0.72, -0.12), (0.24, 0.72, 0.12), (0.66, 0.60, 0.34)):
        out.append((stroke([(x, y), (x + lean * 0.6, y + 0.24)], [0.15, 0.06], 2), []))
    out += [(stroke([(-0.5, -0.80), (0.0, -0.90), (0.5, -0.80)], [0.04, 0.14, 0.04], 4), [])]
    return out


SIGNS = [_mountain, _wave, _crane, _reed, _bell, _fire, _star, _fish, _moon, _tree, _wheel, _eye]


def lay_flat(part, y, a=0.0, r=0.0, wide=1.0, far=1.0):
    """something drawn in x and y, laid on the floor at angle a (0 north, clockwise) and r metres out, its top pointing outwards"""
    return part.scale(wide, far, 1).rot_x(-PI / 2).move(0, y, -r).rot_y(-a)


def no_underside(part):
    """what nobody will ever see"""
    part.idx = part.idx[part.nrm[part.idx].mean(1)[:, 1] > -0.5]
    return part


def wedge(r0, r1, a0, a1, y, seed, seg=3, high=0.09, gap=0.012):
    """a floor stone between two circles; angles as in lay_flat"""
    g0, g1 = gap / max(r0, 0.3), gap / r1
    prof = [(r0 + gap, y - high), (r1 - gap, y - high), (r1 - gap, y - 0.016), (r1 - gap - 0.016, y), (r0 + gap + 0.016, y), (r0 + gap, y - 0.016), (r0 + gap, y - high)]
    p = lathe(prof, seg, 0.4, start=a0 + g1 - PI / 2, end=a1 - g1 - PI / 2)
    for a in (a0 + g1, a1 - g1):
        c, s = np.sin(a), -np.cos(a)
        side = V((r0 + gap, y - high), (r1 - gap, y - high), (r1 - gap, y - 0.01), (r0 + gap, y - 0.01))
        q = [[(c * r, h, s * r) for r, h in side[:2]], [(c * r, h, s * r) for r, h in side[[3, 2]]]]
        p.merge(sheet(q, V(-s, 0, c) * (-1 if a == a0 + g1 else 1)))
    return worn(no_underside(p), 0.006, 1.8, seed)


def band(r0, r1, y, a0=0.0, a1=TAU, seg=96, high=0.03):
    """a flat strip of bronze let into the floor"""
    return lathe([(r1, y - high), (r1, y - 0.006), (r1 - 0.008, y), (r0 + 0.008, y), (r0, y - 0.006), (r0, y - high)], seg, 0.4, start=a0 - PI / 2, end=a1 - PI / 2)


def sundial_floor():
    """the court: a floor one reads like a page, twelve signs round a needle. sign_1 lies in the north, the others follow clockwise.
    West, south and north are open; in the east a bay for the beacon"""
    m = Model("sundial_floor")
    rng = np.random.default_rng(17)
    F, R, OVAL = SUN_FLOOR, 9.0, (1.16, 1.36)
    chalk, warm, rosy = hexcol(0xDCCDB4), hexcol(0xCDB698), hexcol(0xB5907A)
    paint = lambda c, seed, by=0.05: weathered(tone(rng, c, by), seed, 0.05, chalk, 0.25)
    lay = dict(swept=0.9, uv=True)
    # the bed the stones lie in: what shows in the joints
    carve(m, lathe([(R + 0.02, DEEP), (R + 0.02, F - 0.05), (2.0, F - 0.035)], 72, 0.4), color=warm * 0.45, swept=1.0)
    ANG = np.arange(12) * TAU / 12
    for r0, r1, n, turn, c in ((2.34, 3.75, 12, 0.5, chalk), (3.75, 5.42, 24, 0.5, chalk)):
        for i in range(n):
            a = (i + turn) * TAU / n
            carve(m, wedge(r0, r1, a - PI / n, a + PI / n, F + rng.uniform(-0.007, 0.004), i + n, 4), color=paint(c, i), phase=rng.uniform(), seed=i, **lay)
    for i in range(48):
        a = i * TAU / 48
        y = F + rng.uniform(-0.01, 0.004) - (0.05 if i in (9, 31, 32) else 0)
        carve(m, wedge(8.55, R, a, a + TAU / 48, y, 200 + i, 2), color=paint(rosy, i, 0.1), phase=rng.uniform(), **lay)
    # the great ring: each sign on an oval of its own, and stones cut to fit between them
    half = TAU / 24
    for i, a in enumerate(ANG):
        oval = lambda k, n=44: np.stack([np.cos(t := np.linspace(0, TAU, n + 1)[:-1]) * OVAL[0] * k, np.sin(t) * OVAL[1] * k], 1)
        stone = no_underside(extrude(oval(0.955), 0.09, bevel=0.012))
        carve(m, lay_flat(stone, F - 0.09 - 0.012, a, SIGN_AT), color=weathered(hexcol(0xE8DEC9), i, 0.03, chalk, 0.2), phase=rng.uniform(), **lay)
        rim = no_underside(extrude(oval(1.035), 0.06, bevel=0.012, holes=[oval(0.965)[::-1]]))
        bronze(m, lay_flat(rim, F - 0.045, a, SIGN_AT), 0.75, seed=i)
        for k in (-1, 1):
            t = np.linspace(-PI / 2, PI / 2, 19)
            side = np.stack([np.cos(t) * OVAL[0] * 1.045 * k, np.sin(t) * OVAL[1] * 1.045 + SIGN_AT], 1)
            arc_ = lambda r, b0, b1: [(np.sin(b) * r, np.cos(b) * r) for b in np.linspace(b0, b1, 5)]
            g = k * 0.0016
            poly = np.vstack([arc_(5.435, g, k * half - g), arc_(8.535, k * half - g, g), side[::-1]])
            p = no_underside(extrude(poly[::k], 0.09, bevel=0.012))
            carve(m, worn(lay_flat(p, F - 0.09 + rng.uniform(-0.006, 0.003), a), 0.004, 1.6, i), color=paint(warm, i + 40, 0.07), phase=rng.uniform(), **lay)
        for j, (skin, holes) in enumerate(SIGNS[i]()):
            p = no_underside(extrude(skin, 0.05, bevel=0.014, holes=holes))
            bronze(m, lay_flat(p, F - 0.022 + 0.0015 * (j % 4), a, SIGN_AT, OVAL[0] * 0.77, OVAL[1] * 0.80), 0.25, S.bronze * 0.30, wear=1.0, seed=i)
        m.mark(f"sign_{i + 1}", (np.sin(a) * SIGN_AT, F, -np.cos(a) * SIGN_AT), -a)
    # hours: a line of bronze to each sign, a finer one between
    for i in range(24):
        a, big = i * TAU / 24, i % 2 == 0
        w = 0.055 if big else 0.028
        tip = 5.30 if big else 5.36
        line = [(-w, 2.40), (w, 2.40), (w * 0.8, tip - 0.40), (w * 3.4, tip - 0.24), (0, tip), (-w * 3.4, tip - 0.24), (-w * 0.8, tip - 0.40)] if big else [(-w, 3.80), (w, 3.80), (w, tip), (-w, tip)]
        bronze(m, lay_flat(no_underside(extrude(line, 0.04, bevel=0.006)), F - 0.03, a), 0.65, seed=i)
    for r, w in ((2.34, 0.10), (3.75, 0.045), (5.43, 0.07), (8.54, 0.09)):
        bronze(m, band(r - w / 2, r + w / 2, F + 0.008), 0.65, seed=int(r * 10))
    for i in range(72):
        a = i * TAU / 72
        if i % 6:
            bronze(m, lay_flat(no_underside(extrude([(-0.02, 8.62), (0.02, 8.62), (0.02, 8.78 + 0.08 * (i % 3 == 0)), (-0.02, 8.78 + 0.08 * (i % 3 == 0))], 0.03)), F - 0.022, a), 0.7, seed=i)
    _plinth(m, rng)
    _sun_kerb(m, rng, R)
    _sun_bay(m, rng)
    # underfoot: a round table with a slope down to the sand
    a = np.arange(32) / 32 * TAU
    ring_ = lambda r, y: np.stack([np.cos(a) * r, 0 * a + y, np.sin(a) * r], 1)
    m.solid_hull(np.vstack([ring_(9.0, F), ring_(9.6, -0.05), ring_(9.6, -0.6)]))
    m.mark("gnomon", (0, SUN_PLINTH, SUN_FOOT))
    m.mark("plinth", (0, SUN_TRACK, 0))
    m.mark("read", (0, F, 3.0))
    m.mark("beacon", (11.7, F, 0), PI / 2)
    m.save(rays=32, far=2.2)


def _plinth(m, rng):
    """a drum in two steps: on the lower one the ring turns, on the upper one the needle stands"""
    F, T, P = SUN_FLOOR, SUN_TRACK, SUN_PLINTH
    chalk = hexcol(0xD9C6AC)
    carve(m, lathe([(2.30, F - 0.1), (2.30, F + 0.09), (2.26, F + 0.12), (2.20, F + 0.13), (2.14, F + 0.20), (2.14, T - 0.10), (2.20, T - 0.04), (2.20, T - 0.02), (2.18, T), (1.3, T)], 64, 0.5), color=weathered(chalk, 3, 0.08), swept=0.9)
    bronze(m, band(1.60, 1.70, T + 0.012, seg=64), 0.35)
    bronze(m, band(2.00, 2.10, T + 0.012, seg=64), 0.35)
    for i in range(24):                            # a frieze of little arches under the track
        q = outline([(0.17, -0.06), (0.17, 0.04), (0.10, 0.11), (0.0, 0.14)], [(0.0, 0.14), (-0.10, 0.11), (-0.17, 0.04), (-0.17, -0.06)], per=2)
        carve(m, extrude(q, 0.05, bevel=0.012).move(0, F + 0.225, 2.115).rot_y((i + 0.5) * TAU / 24), color=tone(rng, S.rose, 0.08), swept=1.0)
    carve(m, lathe([(1.36, T - 0.02), (1.36, T + 0.07), (1.24, T + 0.12), (1.10, T + 0.16), (1.06, P - 0.22), (1.14, P - 0.17), (1.30, P - 0.11), (1.34, P - 0.08), (1.34, P - 0.02), (1.32, P), (0, P)], 48, 0.5), color=weathered(chalk, 5, 0.08), swept=0.9)
    for i in range(20):
        carve(m, worn(petal(0.36, 0.50, 1.1, 0.10, 0.05, (5, 6), 0.03).rot_y(i * TAU / 20).move(0, T + 0.12, 0), 0.006, 3, i), color=tone(rng, S.rose, 0.08), swept=1.0)
    bronze(m, band(1.12, 1.18, P + 0.008, seg=48), 0.5)
    # the rhyme, on a leaning plate
    plate = At(m, (0, P - 0.10, 1.30))
    lean = lambda p: p.rot_x(0.62)
    carve(plate, lean(box(1.26, 0.10, 0.62, r=0.02)).move(0, 0.01, 0.16), color=S.rose, swept=1.0)
    bronze(plate, lean(box(1.12, 0.03, 0.50, r=0.008).move(0, 0.06, 0)).move(0, 0.01, 0.16), 0.15, S.bronze * 0.7)
    for i in range(3):
        for j in range(6):
            w = rng.uniform(0.05, 0.13) * (0.6 if j == 5 else 1)
            bronze(plate, lean(box(w, 0.012, 0.03).move(-0.40 + j * 0.16, 0.08, -0.14 + i * 0.14)).move(0, 0.01, 0.16), 0.0, S.gold)
    m.solid_cylinder((0, F - 0.3, 0), 2.2, T - F + 0.3)
    m.solid_cylinder((0, T, 0), 1.3, P - T)


def _sun_kerb(m, rng, R):
    """a low seat of rose stone round the floor, open to the west, the north and the south, and nowhere whole"""
    n = 56
    for i in range(n):
        a = (i + 0.5) * TAU / n
        deg = np.degrees(a)
        if min(abs((deg - g + 180) % 360 - 180) for g in (0, 90, 180, 270)) < (24 if abs(deg - 90) < 45 else 17) or i in (12, 35, 47):
            continue
        end = i in (11, 13, 34, 36, 46, 48)
        high = 0.52 - (0.16 if end else 0) + rng.uniform(-0.02, 0.02)
        p = wedge(R + 0.16, R + 0.78, a - PI / n, a + PI / n, high, 300 + i, 2, high + 0.9, 0.008)
        if end:
            p.bend(lambda q, k=rng.uniform(-0.12, 0.12): q + np.stack([0 * q[:, 0], k * q[:, 0] * 0.3 * (q[:, 1] > 0.1), 0 * q[:, 0]], 1))
        carve(m, p, color=weathered(tone(rng, S.rose, 0.1), i, 0.1), wear=0.0, swept=0.45, phase=rng.uniform())
        c, s = np.sin(a), -np.cos(a)
        m.solid_hull([(np.sin(b) * r, y, -np.cos(b) * r) for b in (a - PI / n, a + PI / n) for r in (R + 0.16, R + 0.78) for y in (-0.5, high)])
    fallen_stones(m, [(9.9 * np.sin(a), -9.9 * np.cos(a), s) for a, s in ((1.37, 0.34), (3.98, 0.42), (4.05, 0.28), (5.35, 0.4), (5.42, 0.26), (2.70, 0.3))], 301)


def _sun_bay(m, rng):
    """the bay in the east: a round step for the beacon in the arm of a broken wall"""
    b = At(m, (11.4, 0, 0), PI / 2)                # x along the wall, z towards the middle's far side
    F = SUN_FLOOR
    carve(b, lathe([(2.3, -1.2), (2.3, F - 0.02), (2.27, F), (0, F)], 40, 0.5), color=weathered(S.floor, 9, 0.08), swept=0.7)
    a = np.arange(20) / 20 * TAU
    b.hull(np.vstack([np.stack([np.cos(a) * r, 0 * a + y, np.sin(a) * r], 1) for r, y in ((2.3, F), (2.7, -0.1), (2.7, -0.6))]))
    bronze(b, band(1.75, 1.83, F + 0.012, seg=48), 0.6)
    top = lambda t: np.interp(t, [-1.5, -1.15, -0.8, -0.35, 0.1, 0.5, 0.85, 1.2, 1.5], [0.7, 1.5, 2.3, 2.9, 3.0, 2.5, 2.3, 1.2, 0.5])

    def f(P):
        x, y, z = P.T
        r, t = np.hypot(x, z), np.arctan2(x, z)
        n = cloud(P, 0.8, 7)
        step = np.round(t / 0.24) * 0.24
        half = 0.42 - 0.14 * np.exp(-((y - 0.4) / 0.4) ** 2) * np.clip(0.6 + n, 0, 1.4)
        d = np.maximum(np.abs(r - 3.15) - half, (y - np.round(top(step) / 0.34) * 0.34 - 0.05 * n) * 0.8)
        d = np.maximum(d, (np.abs(t) - 1.42) * 3.0 + 0.1 * n)
        q = np.maximum(np.hypot(t * 3.1, np.maximum(y - 1.55, 0)) - 0.42, 0.75 - y)
        return np.maximum(d, -np.maximum(q, r - 3.15)) - 0.04 * n
    carve(b, surface(f, (-3.9, -1.2, -0.4), (3.9, 3.3, 3.9), 0.17), seed=11, wear=0.8)
    for k in (-1, 1):
        column(b.sub((np.sin(k * 0.95) * 2.72, 0, np.cos(k * 0.95) * 2.72)), 0.1, 2.0 if k < 0 else 1.3, 0.24, 130 + k, capital=k < 0, broken=0.0 if k < 0 else 0.2, drum=1.0)
    for t0, t1 in zip(np.linspace(-1.42, 1.42, 9)[:-1], np.linspace(-1.42, 1.42, 9)[1:]):
        b.hull([(np.sin(t) * r, y, np.cos(t) * r) for t in (t0, t1) for r in (2.75, 3.6) for y in (-1.0, float(top(t)))])


def sundial_gnomon():
    """the needle: 10 m of bronze, leaning so that the open globe at its head hangs exactly above the middle of the court. Its shadow is
    a ring. Origin at its foot, leaning towards -z"""
    m = Model("sundial_gnomon")
    head = SIGN_AT * np.tan(np.radians(56)) + SUN_FLOOR - SUN_PLINTH
    L, lean = np.hypot(head, SUN_FOOT), np.arctan2(SUN_FOOT, head)
    tip = lambda p: p.rot_x(-lean)
    knob = lambda y, r, h: [(r * 0.80, y - h), (r, y - h * 0.45), (r, y + h * 0.45), (r * 0.80, y + h)]
    foot = lathe([(0, -0.1), (0.50, -0.1), (0.50, 0.05), (0.47, 0.08), (0.40, 0.10), (0.36, 0.18), (0.40, 0.28), (0.41, 0.36), (0.34, 0.48), (0.27, 0.56), (0.25, 0.62)], 32, 0.6)
    bronze(m, tip(foot), 0.55, seed=1)
    for i in range(10):
        bronze(m, tip(petal(0.24, 0.46, 0.36, 0.10, 0.05, (4, 6), 0.02).rot_y(i * TAU / 10).move(0, 0.10, 0)), 0.45, seed=2)
    # an eight-sided blade that swells a little and then runs out into a thorn
    r = lambda y: 0.21 + 0.085 * np.exp(-((y - 2.0) / 1.6) ** 2) - 0.110 * np.clip(y / L, 0, 1) ** 1.25
    ys = np.linspace(0.5, L + 0.05, 16)
    bronze(m, tip(facet(lathe([(r(y), y) for y in ys], 32, 3), 8)), 0.62, seed=3)
    for y, k in ((0.66, 1.30), (0.86, 1.14), (4.30, 1.25), (4.46, 1.13), (L - 1.05, 1.6), (L - 0.90, 1.3)):
        bronze(m, tip(lathe(knob(y, r(y) * k, 0.06), 24, 0.7)), 0.35, seed=int(y * 7))
    t = np.linspace(0, 1, 90)
    y = 0.95 + 3.25 * t
    vine = np.stack([np.cos(t * 3 * TAU) * r(y) * 1.0, y, np.sin(t * 3 * TAU) * r(y) * 1.0], 1)
    bronze(m, tip(tube(vine, 0.034, 6)), 0.15, seed=5)
    # the open globe
    G, tick = 0.86, 0.085
    hoop = lambda: lathe([(G - tick, -tick * 1.25), (G + tick, -tick * 1.25), (G + tick, tick * 1.25), (G - tick, tick * 1.25), (G - tick, -tick * 1.25)], 44, 0.4)
    for k, p in enumerate((hoop().rot_x(0.42).rot_y(0.4), hoop().rot_x(PI / 2).rot_y(0.9), hoop().rot_x(1.05).rot_y(3.3))):
        bronze(m, tip(p.scale(1 - 0.001 * k).move(0, L, 0)), 0.30, S.gold * 0.8, seed=6 + k)
    bronze(m, tip(lathe([(0.09, L - 0.42), (0.17, L - 0.26), (0.24, L - 0.10), (0.24, L + 0.10), (0.17, L + 0.26), (0.08, L + 0.42), (0.06, L + G - 0.05), (0.10, L + G), (0.085, L + G + 0.08), (0.04, L + G + 0.12), (0.03, L + G + 0.5), (0, L + G + 0.95)], 20, 0.7)), 0.2, S.gold * 0.8, seed=9)
    q = np.array([tip(Part([[np.cos(a) * 0.26, y_, np.sin(a) * 0.26]], [[0, 1, 0]], [[0, 0]], [[0, 0, 0]])).pos[0] for a in np.arange(8) * TAU / 8 for y_ in (0, L - G)])
    m.solid_hull(q)
    m.save(rays=32, far=1.2, floor=0.0)


def sundial_ring():
    """the ring that turns the sun: lies on the plinth's lower step and is pushed at four swan-necked grips. Turns about y; the little sun
    on it looks to -z. Origin on the axis, at its underside"""
    m = Model("sundial_ring")
    rng = np.random.default_rng(19)
    A, B, H = 1.56, 2.12, 0.17
    bronze(m, lathe([(A, 0.02), (A + 0.04, 0.0), (B - 0.04, 0.0), (B, 0.03), (B + 0.03, 0.06), (B + 0.03, 0.10), (B - 0.02, 0.13), (B - 0.05, H), (B - 0.11, H + 0.02), (B - 0.14, H), (A + 0.14, H), (A + 0.11, H + 0.02), (A + 0.05, H), (A, 0.13), (A, 0.02)], 72, 0.7), 0.45, seed=1)
    mid = (A + B) / 2
    for i in range(36):
        a = i * TAU / 36
        if i % 9 == 0:
            continue
        if i % 3 == 0:
            bronze(m, lathe([(0.085, 0), (0.07, 0.03), (0.03, 0.045), (0, 0.045)], 12).move(0, H, -mid).rot_y(-a), 0.15, S.gold * 0.8, seed=2)
        else:                                      # clouds, two between every two bosses
            c = stroke([(-0.12, -0.04), (-0.02, 0.05), (0.09, 0.03), (0.08, -0.04), (0.02, -0.02)], [0.02, 0.05, 0.05, 0.04, 0.02], 3)
            c = c if i % 3 == 1 else (c * [-1, 1])[::-1]
            bronze(m, lay_flat(no_underside(extrude(c, 0.03, bevel=0.008)), H - 0.005, a, mid, 1.15, 1.6), 0.2, seed=3)
    for k in range(4):
        g = At(m, yaw=-k * PI / 2 + PI)             # z outwards
        bronze(g, box(0.34, 0.12, 0.34, r=0.03).move(0, 0.11, B - 0.02), 0.5, seed=4)
        for s in (-1, 1):
            neck = curve([(s * 0.10, 0.12, B + 0.02), (s * 0.15, 0.13, B + 0.20), (s * 0.24, 0.24, B + 0.32), (s * 0.27, 0.40, B + 0.29), (s * 0.25, 0.54, B + 0.34), (s * 0.27, 0.60, B + 0.44), (s * 0.29, 0.56, B + 0.53)], 5)
            bronze(g, tube(neck, np.interp(np.linspace(0, 1, len(neck)), [0, 0.3, 0.7, 0.86, 1], [0.062, 0.050, 0.036, 0.044, 0.012]), 9), 0.35, seed=5)
        bronze(g, tube([(-0.27, 0.50, B + 0.325), (0, 0.50, B + 0.325), (0.27, 0.50, B + 0.325)], [0.030, 0.036, 0.030], 10), 0.0, S.gold * 0.8, wear=0.5, seed=6)
    sun = At(m, (0, H, 0))
    for i in range(12):
        a = i * TAU / 12
        ray = extrude([(-0.035, 0.15), (0.035, 0.15), (0.0, 0.27 if i % 2 else 0.23)], 0.03, bevel=0.006).rot_z(a)
        bronze(sun, ray.rot_x(-PI / 2).move(0, 0, -mid), 0.0, S.gold, wear=0.4, seed=8)
    bronze(sun, lathe([(0.14, 0), (0.13, 0.04), (0.08, 0.065), (0, 0.07)], 24).move(0, 0, -mid), 0.0, S.gold, wear=0.3, seed=8)
    m.solid_cylinder((0, 0, 0), B, H)
    m.save(rays=32, far=0.8, floor=None)


# ---------------------------------------------------------------- the valley's tray and its table


def around(a, b, n, turn=0.0):
    """n places at even steps along an oval, with the way each one looks (yaw for a part that faces +z)"""
    t = np.linspace(0, TAU, 721)
    P = np.stack([np.sin(t) * a, np.cos(t) * b], 1)
    along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    for i in range(n):
        q = np.interp(((i + turn) / n % 1) * along[-1], along, t)
        yield V(np.sin(q) * a, 0, np.cos(q) * b), np.arctan2(np.sin(q) / a, np.cos(q) / b)


def oval(profile, a, b, seg=64, crease=0.6):
    """turns a profile round an oval: its radii are measured inwards from a rim of half length a and half width b"""
    p = lathe([(1.0 + r, y) for r, y in profile], seg, crease)
    d = np.hypot(p.pos[:, 0], p.pos[:, 2])
    u = p.pos[:, [0, 2]] / np.maximum(d, 1e-9)[:, None]
    way = norm(u * [b, a])
    k = np.clip(d, 0, 1)[:, None]                  # towards the middle the offsets fade out
    p.pos[:, [0, 2]] = u * [a, b] * k + way * (d - 1)[:, None] * (d > 1)[:, None] - way * 0
    p.nrm[:, [0, 2]] = way * np.hypot(p.nrm[:, 0], p.nrm[:, 2])[:, None] * np.sign((p.nrm[:, [0, 2]] * u).sum(1) + 1e-9)[:, None]
    return p


def tray():
    """the world of the valley stands in this: an oval celadon tray, 2.2 x 1.9 m, crazed all over. land: the gravel the valley lies on,
    room for a round land of radius 0.84"""
    m = Model("tray")
    rng = np.random.default_rng(21)
    A, B, Y = 1.0, 0.84, 0.205
    glaze = lambda p: np.clip(S.celadon * (0.94 + 0.10 * cloud(p, 2.1, 4) + 0.25 * ease(0.27, 0.30, p[:, 1]))[:, None], 0.02, 0.8)
    side = [(-0.16, 0.085), (-0.02, 0.080), (0.03, 0.095), (0.062, 0.14), (0.075, 0.20), (0.070, 0.245), (0.085, 0.262), (0.105, 0.272), (0.112, 0.288), (0.100, 0.302), (0.070, 0.305), (0.045, 0.298), (0.022, 0.270), (0.012, 0.20)]
    body = oval([(-1.0, 0.085), *side], A, B, 120, 0.9)

    def flute(p):                                  # soft petals pressed into its belly
        a = np.arctan2(p[:, 0] / A, p[:, 2] / B)
        d = np.hypot(p[:, 0] / A, p[:, 2] / B)
        k = np.clip((d - 0.98) / 0.03, 0, 1) * ease(0.255, 0.21, p[:, 1]) * ease(0.09, 0.13, p[:, 1])
        return p * [1, 1, 1] + np.stack([p[:, 0], 0 * d, p[:, 2]], 1) * (0.014 * (np.abs(np.sin(a * 20)) ** 0.7 - 0.7) * k)[:, None]
    body.bend(flute)
    m.add(body, GLAZE, glaze, wear=1.0)

    for sx in (-1, 1):                             # four small feet, each a curled cloud
        for sz in (-1, 1):
            q = mirrored(outline([(0.001, -0.005), (0.05, 0.0), (0.105, 0.03)], [(0.105, 0.03), (0.15, 0.045), (0.165, 0.085), (0.14, 0.12), (0.10, 0.12)], per=4))
            f = extrude(q, 0.06, bevel=0.014).move(0, 0, -0.03)
            yaw = np.arctan2(sx * 0.62, sz * 0.78 * A / B)
            m.add(f.rot_y(yaw).move(sx * 0.66 * A, 0, sz * 0.80 * B), GLAZE, S.celadon * 0.86, wear=1.0)
    # raked gravel, and at either end what will not fit under a valley: a stone, moss
    g = np.linspace(0, 1, 15)
    a = np.linspace(0, TAU, 73)
    P = np.array([[(np.sin(t) * A * 1.012 * q, Y + 0.0035 * np.sin(q * 60) * (q < 0.97), np.cos(t) * B * 1.012 * q) for t in a] for q in g])
    m.add(sheet(P, (0, 1, 0), P[..., [0, 2]]), "plaster", lambda p: hexcol(0xC9C2B0) * (1 + 0.10 * cloud(p, 14, 2))[:, None])
    for x, z, s, tall in ((-0.93, 0.08, 0.055, 1.6), (-0.91, -0.13, 0.034, 0.9), (0.93, -0.10, 0.050, 1.3), (0.915, 0.14, 0.028, 0.8)):
        r = found_stone((s, s * tall, s * 0.8), int(rng.integers(1000)), 2).rot_y(rng.uniform(0, 6)).move(x, Y + s * tall * 0.4, z)
        m.add(r, "stone", hexcol(0x6F7470))
    for x, z, s in ((-0.945, -0.02, 0.045), (0.94, 0.03, 0.045), (-0.89, 0.27, 0.035), (0.90, -0.24, 0.032)):
        m.add(sphere(1, 12, 6).scale(s, s * 0.32, s * 0.8).move(x, Y, z), "stone", hexcol(0x5E6C3C))
    for x in (-0.55, 0.0, 0.55):
        m.solid_box((x, 0.155, 0), (0.56 if x else 0.6, 0.30, 1.80 if x == 0 else 1.5))
    m.mark("land", (0, Y + 0.004, 0))
    m.save(rays=48, far=0.5)


def stone_table():
    """a carved table for the tray: a foot of lotus leaves, an oval slab 2.9 m long, its top 0.72 m high"""
    m = Model("stone_table")
    rng = np.random.default_rng(22)
    A, B, T = 1.40, 1.12, 0.72

    m_ = lambda part, c, s=0.7, k=0.012: carve(m, worn(part, k, 1.6, 4), color=c, swept=s)
    m_(oval([(-1.0, -0.3), (-0.06, -0.3), (-0.06, 0.07), (-0.075, 0.09), (-0.13, 0.095), (-1.0, 0.095)], A, B, 80), weathered(S.rose, 2))
    a, b = A - 0.42, B - 0.42
    m_(oval([(0.10, 0.08), (0.03, 0.16), (-0.02, 0.26), (-0.03, 0.33), (-0.02, 0.40), (0.05, 0.50), (0.16, 0.56)], a, b, 80, 2), weathered(S.rose, 3))
    for up, n, w, y, out in ((1, 22, 0.235, 0.345, 0.17), (-1, 20, 0.27, 0.315, 0.20)):
        for i, (p, yaw) in enumerate(around(a - 0.02, b - 0.02, n, 0.0 if up > 0 else 0.5)):
            leaf = petal(w, 0.23, 2.0, out, 0.05, (6, 7), 0.03).move(0, 0, -2.0)
            if up < 0:
                leaf.rot_z(PI)
            carve(m, worn(leaf.rot_y(yaw).at(p).move(0, y, 0), 0.006, 3, i), color=tone(rng, S.pale if up > 0 else S.rose, 0.09), swept=0.8)
    bead = around(a + 0.005, b + 0.005, 44)
    for p, _ in bead:
        carve(m, sphere(0.024, 8, 6).at(p).move(0, 0.33, 0), color=S.pale, swept=1.0)
    m_(oval([(-0.9, 0.555), (-0.16, 0.555), (-0.05, 0.575), (0.0, 0.60), (0.02, 0.635), (0.02, 0.67), (0.0, 0.70), (-0.025, T), (-1.0, T)], A, B, 96, 0.5), weathered(hexcol(0xD3BEA0), 5, 0.08), 0.9, 0.010)

    for i, (p, yaw) in enumerate(around(A + 0.012, B + 0.012, 34)):   # a thread of clouds along the edge
        s = stroke([(-0.075, -0.012), (-0.02, 0.016), (0.035, 0.012), (0.05, -0.012), (0.015, -0.014)], [0.008, 0.02, 0.018, 0.014, 0.008], 3)
        carve(m, extrude(s if i % 2 else (s * [-1, 1])[::-1], 0.02, bevel=0.005).rot_y(yaw).at(p).move(0, 0.652, 0), color=S.pale * 0.95, swept=1.0)
    c = np.arange(16) / 16 * TAU
    m.solid_hull(np.vstack([np.stack([np.sin(c) * A * k, 0 * c + y, np.cos(c) * B * k], 1) for k, y in ((1.0, T), (1.0, 0.57))]))
    m.solid_hull(np.vstack([np.stack([np.sin(c) * A * k, 0 * c + y, np.cos(c) * B * k], 1) for k, y in ((0.95, -0.3), (0.95, 0.09), (0.7, 0.57))]))
    m.save(rays=48, far=1.0)


# ---------------------------------------------------------------- cloth, carpets, tents


def rug(at, P, kind=0, ground=None, wear=0.5, fringe=True, seed=0):
    """a knotted carpet through a grid of points, rows along its length, facing up or out. kind: 0 diamonds, 1 flowers, 2 stripes"""
    P = np.asarray(P, float)
    nv, nu = P.shape[:2]
    wide = np.linalg.norm(np.diff(P[nv // 2], axis=0), axis=1).sum()
    along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P[:, nu // 2], axis=0), axis=1))])
    uv = np.stack([np.broadcast_to(np.linspace(0, 1, nu), (nv, nu)), np.repeat(along[:, None] / wide, nu, 1)], -1)
    face = np.cross(P[0, 1] - P[0, 0], P[1, 0] - P[0, 0])
    face = face * (1 if face[1] > -1e-6 else -1)
    p = sheet(P, face, uv)
    c = (S.madder, S.indigo * 1.1, S.madder * 0.75)[kind] if ground is None else ground
    at.add(p, WEAVE, c, wear=wear, glow=np.repeat(along / along[-1], nu), phase=(0.17, 0.50, 0.83)[kind])
    if fringe:
        rng = np.random.default_rng(seed)
        out = Part()
        for row_, inner in ((P[0], P[1]), (P[-1], P[-2])):
            t = np.linspace(0, nu - 1.001, int(wide / 0.045))
            for q in t:
                i = int(q)
                a = row_[i] + (row_[i + 1] - row_[i]) * (q - i)
                d = norm((row_[i] - inner[i]) * [1, 0.3, 1])
                b = a + d * rng.uniform(0.07, 0.11) + V(rng.normal(0, 0.012), 0.0, rng.normal(0, 0.006))
                s = norm(row_[i + 1] - row_[i]) * 0.011
                out.merge(Part([a - s, a + s, b], np.tile(norm(face), (3, 1)), [[0, 0], [0, 0.02], [0.1, 0.01]], [[0, 1, 2], [0, 2, 1]]))
        at.add(out, "rope", S.cream * 0.9)


def flat_rug(at, x, z, w, l, y=0.015, yaw=0.0, wave=0.012, seed=0, **k):
    """a carpet on the ground, its length along z"""
    u, v = np.meshgrid(np.linspace(-w / 2, w / 2, 9), np.linspace(-l / 2, l / 2, 13))
    h = y + wave * (1 + np.sin(v * 3.1 + seed) * np.sin(u * 2.3 + seed * 2)) + wave * 0.5 * np.sin(v * 7 + u * 3)
    c, s = np.cos(yaw), np.sin(yaw)
    rug(at, np.stack([x + c * u + s * v, h, z - s * u + c * v], -1), seed=seed, **k)


def carpet():
    """a carpet spread on the sand, 2.6 x 1.7 m, one corner turned over"""
    m = Model("carpet")
    u, v = np.meshgrid(np.linspace(-0.85, 0.85, 17), np.linspace(-1.3, 1.3, 25))
    y = 0.03 + 0.018 * np.sin(v * 2.9 + 0.6) * np.sin(u * 2.3 + 1.0) + 0.010 * np.sin(v * 6.3 + u * 3)
    P = np.stack([u, y, v], -1)
    fold = np.clip((u + v * 0.8 - 1.30) / 0.59, 0, 1)        # the wind has had a go at it
    P += np.stack([-0.52 * fold ** 2, 0.17 * np.sin(fold * PI * 0.86), -0.42 * fold ** 2], -1)
    rug(m, P, 1, wear=0.45, seed=3)
    m.save(rays=32, far=0.5)


def membrane(nx, nz, pins, edge=6.0, load=0.012, stiff=1.5):
    """a cloth pulled tight between points: a grid (rows x columns x 3) at rest. pins: {(column, row): (x, y, z)}.
    edge: how much stronger its hem is than the cloth. load: how far its weight pulls it down. stiff: how little it comes to a point"""
    from scipy.sparse import lil_matrix
    from scipy.sparse.linalg import spsolve
    key = lambda i, j: j * (nx + 1) + i
    n = (nx + 1) * (nz + 1)
    M, b = lil_matrix((n, n)), np.zeros((n, 3))
    for j in range(nz + 1):
        for i in range(nx + 1):
            k = key(i, j)
            total = 0.0
            for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if not (0 <= i + di <= nx and 0 <= j + dj <= nz):
                    continue
                w = edge if (di and j in (0, nz)) or (dj and i in (0, nx)) else 1.0
                M[k, key(i + di, j + dj)] = -w
                total += w
            M[k, k] = total
            b[k] = (0, -load * total, 0)
    M = (M.tocsr() + stiff * (M.T @ M).tocsr()).tolil()
    for (i, j), p in pins.items():
        k = key(i, j)
        M[k, :] = 0
        M[k, k] = 1
        b[k] = p
    return spsolve(M.tocsr(), b).reshape(nz + 1, nx + 1, 3)


def hair_cloth(at, P, seed=0, sway=0.0, base=None, bands=4, up=True, inner=None):
    """tent cloth of dark goat hair, woven in narrow strips and sewn together, with a skin on both sides. inner: the room its inner skin belongs to"""
    rng = np.random.default_rng(seed)
    nv, nu = P.shape[:2]
    c = np.tile(np.asarray(S.hair if base is None else base, float), (nu, 1))
    for i in range(nu):
        s = i // bands
        c[i] = c[i] * (0.85 + 0.35 * ((s * 7919 + seed) % 5) / 4) if s % 4 != 1 else S.hair_light * 1.1
    c = np.tile(c, (nv, 1))
    want = (0, 1, 0) if up else (lambda q: q * [1, 0, 1])
    top = sheet(P, want)
    sw = np.broadcast_to(np.asarray(sway, float), P.shape[:2]).ravel()
    at.add(top.clone(), "cloth", c, sway=sw, phase=0.2)
    under = top.invert()
    under.pos = under.pos + under.nrm * 0.02
    (inner or at).add(under, "cloth", c * 1.25, sway=sw, phase=0.2)


def patchwork(at, P, i0, i1, j0, j1, color):
    """a mend: a piece of other cloth sewn over the tent"""
    q = P[j0:j1 + 1, i0:i1 + 1].copy()
    n = sheet(q, (0, 1, 0)).nrm.reshape(q.shape)
    mid = q.mean((0, 1))
    at.add(sheet(mid + (q - mid) * 0.94 + n * 0.014, (0, 1, 0)), "cloth", color)


def curtain(at, top, drop=None, out=0.16, seed=0, color=None, folds=9.0, sway=0.10, foot=0.0, inner=None):
    """a wall of cloth from a hem (points) down to the ground"""
    top = np.asarray(top, float)
    mid = top.mean(0)
    t = np.linspace(0, 1, len(top))
    away = norm((top - mid) * [1, 0, 1] + 1e-6)
    v = np.linspace(0, 1, 6)[:, None, None]
    wave = 0.035 * np.sin(t * folds * TAU + seed) + 0.02 * np.sin(t * folds * 2.3 * TAU + seed * 2)
    foot_ = np.stack([top[:, 0], np.full(len(top), foot), top[:, 2]], 1) + away * out
    P = top[None] * (1 - v) + foot_[None] * v + (away * wave[:, None])[None] * np.sin(v * PI * 0.6)
    hair_cloth(at, P, seed, sway * (v[..., 0] * (1 - v[..., 0]) * 4), color, 3, False, inner)


def guy(at, a, b):
    """a rope from the tent to a stake"""
    a, b = V(*a), V(*b)
    at.add(tube(hang(a, b, 0.03, 6), 0.012, 5), "rope", C.cord)
    d = norm(b - a)
    at.add(rod(b + V(0, -0.2, 0), b + V(d[0] * 0.05, 0.12, d[2] * 0.05), 0.024, 6), "wood", S.poplar)


def pole(at, a, b, r=0.045, seed=0):
    """a poplar pole, never quite straight"""
    a, b = V(*a), V(*b)
    w = V(np.sin(seed * 3.1), 0, np.cos(seed * 5.3)) * 0.025
    at.add(tube(curve([a, a + (b - a) * 0.35 + w, a + (b - a) * 0.7 - w * 0.6, b], 3), [r * k for k in np.linspace(1.1, 0.85, 10)], 8), "wood", S.poplar)


def cushion(at, x, y, z, size, color, yaw=0.0, seed=0):
    w, h, d = size
    p = box(w, h, d, r=min(size) * 0.42, seg=2, div=(3, 1, 3))
    p.bend(lambda q: q * np.stack([1 + 0 * q[:, 0], 1 - 0.35 * np.clip(np.maximum(np.abs(q[:, 0]) / w, np.abs(q[:, 2]) / d) * 2 - 0.3, 0, 1) ** 2, 1 + 0 * q[:, 0]], 1))
    at.add(p.rot_y(yaw).move(x, y + h / 2, z), "cloth", color, phase=seed * 0.13 % 1)


def bolster(at, a, b, r, color):
    """a long round cushion with bound ends"""
    a, b = V(*a), V(*b)
    t = np.linspace(0, 1, 11)
    at.add(tube(a + (b - a) * t[:, None], r * np.array([0.25, 0.85, 1, 1.02, 1, 1.03, 1, 1.02, 1, 0.85, 0.25]), 12), "cloth", color)
    for k in (0.07, 0.93):
        at.add(tube([a + (b - a) * (k - 0.012), a + (b - a) * (k + 0.012)], r * 0.98, 12), "cloth", S.cream)


def teapot(at, x, y, z, s=1.0, color=None, kind="metal"):
    """a long-necked pot of tinned copper"""
    c = S.bronze if color is None else color
    b = At(at.m, at.point((x, y, z)), at.yaw, s)
    b.add(lathe([(0, 0), (0.06, 0), (0.065, 0.012), (0.11, 0.05), (0.12, 0.09), (0.095, 0.14), (0.045, 0.18), (0.04, 0.23), (0.055, 0.25), (0.03, 0.27), (0.01, 0.285), (0.016, 0.30), (0, 0.31)], 16, 0.8), kind, c, wear=0.4)
    b.add(tube(curve([(0.10, 0.07, 0), (0.17, 0.12, 0), (0.17, 0.21, 0), (0.215, 0.245, 0)], 4), np.linspace(0.022, 0.009, 13), 7), kind, c, wear=0.4)
    b.add(tube(curve([(-0.045, 0.22, 0), (-0.13, 0.23, 0), (-0.15, 0.14, 0), (-0.10, 0.07, 0)], 4), 0.009, 6), kind, c, wear=0.4)


def cup(at, x, y, z, color=None):
    at.add(lathe([(0, 0), (0.022, 0), (0.025, 0.008), (0.045, 0.04), (0.042, 0.04), (0.02, 0.012), (0, 0.012)], 12, 0.7).move(x, y, z), "paint", S.cream if color is None else color, wear=0.2)


def tassel(at, x, y, z, color, s=1.0, sway=0.2):
    at.add(lathe([(0, -0.13), (0.028, -0.13), (0.020, -0.045), (0.024, -0.03), (0.012, -0.005), (0, 0)], 8, 2).scale(s).move(x, y, z), "cloth", color, sway=sway, phase=(x * 3.7 + z) % 1)


def lamp_globe(at, x, y, z, r=0.10, light=0.8, drop=0.3, reach=6.0):
    """a lamp of pierced bronze with a flame behind oiled paper. Hangs from (x, y, z)"""
    b = at.sub((x, y - drop, z))
    b.add(tube([(0, r * 1.4, 0), (0, drop, 0)], 0.006, 5), "metal", S.iron, wear=0.7)
    b.add(lathe([(r * 0.50, -r), (r * 0.95, -r * 0.45), (r, 0.1 * r), (r * 0.80, r * 0.7), (r * 0.45, r)], 14, 2), "paper", S.ochre * 1.3, glow=0.75, phase=0.3)
    b.add(lathe([(0, -r * 1.35), (r * 0.2, -r * 1.25), (r * 0.55, -r * 1.05), (r * 0.6, -r * 0.92), (0, -r * 0.92)], 12, 0.6), "metal", S.bronze, wear=0.5)
    b.add(lathe([(r * 0.55, r * 0.92), (r * 0.62, r * 1.0), (r * 0.45, r * 1.2), (r * 0.12, r * 1.5), (0, r * 1.55)], 12, 0.6), "metal", S.bronze, wear=0.5)
    for i in range(8):
        a = i * TAU / 8
        q = [(np.sin(a) * rr * r * 1.03, yy * r, np.cos(a) * rr * r * 1.03) for rr, yy in ((0.52, -1.0), (0.95, -0.45), (1.0, 0.1), (0.8, 0.7), (0.47, 1.0))]
        b.add(tube(q, 0.007, 4), "metal", S.bronze, wear=0.5)
    b.lamp("lamp", (0, 0, 0), color=FIRE, energy=light, reach=reach)


def low_table(at, x, z, w=0.9, d=0.6, h=0.27):
    b = at.sub((x, 0, z))
    b.add(box(w, 0.04, d, r=0.012).move(0, h - 0.02, 0), "wood", S.old_wood)
    b.add(box(w - 0.10, 0.05, d - 0.10).move(0, h - 0.065, 0), "wood", S.old_wood * 0.8)
    for sx in (-1, 1):
        for sz in (-1, 1):
            b.add(rod((sx * (w / 2 - 0.06), 0, sz * (d / 2 - 0.06)), (sx * (w / 2 - 0.09), h - 0.06, sz * (d / 2 - 0.09)), 0.022, 7, 0.032), "wood", S.old_wood * 0.9)
    return b


def _framed(at, P):
    """a grid of points drawn in a frame, as a part of the model"""
    p = sheet(P, (0, 1, 0))
    p.pos = np.array([at.point(q) for q in p.pos])
    return p


def bale(at, w, h, d, color, rng, yaw=0.0):
    """a sack of the caravan, corded twice"""
    b = at.sub((0, 0, 0), yaw)
    cushion(b, 0, 0, 0, (w, h, d), color, 0, int(rng.integers(9)))
    for x in (-w * 0.24, w * 0.24):
        b.add(tube([(x, h / 2 + np.sin(a) * h * 0.505, np.cos(a) * d * 0.5) for a in np.linspace(0, TAU, 13)[:-1]], 0.009, 4, closed=True, oval=(1, 1)), "rope", C.cord)


def hung(l, w, h, color, side=1, seed=0, bands=(), z=0.0, low=-0.05, kind="cloth"):
    """a door of cloth from x = 0 to side * w, pleated, seen from both sides; bands: (height, half its width, colour)"""
    cuts = sorted({low + 0.03, h} | {q for at_, half, _ in bands for q in (at_ - half - 0.002, at_ - half + 0.002, at_ + half - 0.002, at_ + half + 0.002)} | set(np.linspace(low + 0.2, h, 8)))
    u, v = np.meshgrid(np.linspace(0, 1, 29), (h - np.array(cuts)) / (h - low - 0.03))
    x = side * u * w
    zz = z + (0.035 * np.sin(u * 5 * TAU + seed) + 0.012 * np.sin(u * 13 + v * 4 + seed)) * (0.55 + 0.45 * v)
    y = h - (h - low - 0.03) * v
    p = sheet(np.stack([x, y, zz], -1), (0, 0, 1))

    def paint(q):
        c = np.tile(np.asarray(color, float), (len(q), 1))
        for at_, half, other in bands:
            c[np.abs(q[:, 1] - at_) < half] = other
        return c
    for q in (p.clone(), p.invert()):
        l.add(q, kind, paint, sway=lambda s: np.clip((h - s[:, 1]) / h, 0, 1) * 0.12, phase=0.3)


def harp(at, rng):
    """an angular harp: a curved sound box of dark wood, a bar below it, strings between. 1.3 m high, played from +z"""
    box_ = curve([(-0.34, 0.30, 0), (-0.40, 0.62, 0), (-0.33, 0.98, 0), (-0.10, 1.26, 0), (0.14, 1.34, 0)], 6)
    at.add(tube(box_, np.linspace(0.085, 0.035, len(box_)), 9), "wood", S.old_wood * 0.75)
    for i in (2, 9, 16):
        at.add(tube([box_[i], box_[i + 1]], np.interp(i, [0, len(box_)], [0.092, 0.042]), 9), "metal", S.gold, wear=0.3)
    at.add(sphere(0.05, 10, 7).at(box_[-1]), "metal", S.gold, wear=0.3)
    at.add(rod((-0.42, 0.34, 0), (0.46, 0.30, 0), 0.026, 8), "wood", S.old_wood)
    for i in range(15):
        a = box_[3 + i] if 3 + i < len(box_) else box_[-1]
        x = -0.24 + 0.044 * i
        at.add(rod(a, (x, 0.325, 0), 0.0028, 3), "rope", S.cream)
        at.add(rod((x, 0.33, -0.035), (x, 0.33, 0.045), 0.007, 4), "wood", S.poplar)
    for k in (-1, 1):
        at.add(rod((-0.34, 0.32, 0), (-0.34 + 0.05 * k, 0.0, 0.2 * k), 0.022, 6), "wood", S.old_wood)
        at.add(rod((0.40, 0.31, 0), (0.42, 0.0, 0.16 * k), 0.018, 6), "wood", S.old_wood)
    tassel(at, 0.46, 0.30, 0, S.madder, 1.0, 0.0)
    at.post((-0.05, 0, 0), 0.3, 1.0)


def fire_bowl(at, rng, light=0.8):
    """a bronze bowl of coals on three feet, the tea keeping warm on it"""
    for i in range(3):
        a = i * TAU / 3 + 0.5
        at.add(rod((np.cos(a) * 0.24, 0, np.sin(a) * 0.24), (np.cos(a) * 0.17, 0.16, np.sin(a) * 0.17), 0.018, 6), "metal", S.iron, wear=0.7)
    at.add(lathe([(0, 0.10), (0.12, 0.11), (0.26, 0.20), (0.30, 0.27), (0.285, 0.275), (0.22, 0.2), (0, 0.19)], 24, 0.7), "metal", S.bronze * 0.7, wear=0.5)
    embers(at, 0, 0.21, 0, 0.19, int(rng.integers(99)), 0)
    for x in (-0.09, 0.09):
        at.add(rod((x, 0.285, -0.29), (x, 0.285, 0.29), 0.008, 5), "metal", S.iron, wear=0.6)
    at.lamp("always", (0, 0.5, 0.1), color=FIRE, energy=light, reach=4.5)
    at.post((0, 0, 0), 0.28, 0.4)


def _pole_tops(at, pins, picks):
    for ij in picks:
        p = pins[ij]
        pole(at, (p[0], -0.4, p[2]), (p[0], p[1] + 0.05, p[2]), 0.05, ij[0])
        at.post((p[0], -0.4, p[2]), 0.06, p[1] + 0.4)
        at.add(lathe([(0, 0.0), (0.12, -0.03), (0.13, -0.01), (0.05, 0.05), (0.04, 0.13), (0, 0.15)], 10, 0.7).move(p[0], p[1] + 0.03, p[2]), "cloth", S.hair_light)


def _tent_walls(at, lines, foot=-0.5):
    """to bump into: cloth from these hems (each a row of points) straight down"""
    for line in lines:
        q = np.stack([line, line * [1.02, 0, 1.02] + V(0, foot, 0)])
        ib.block(at.m, _framed(at, q), both=True)


def _under_foot(r, P, x, z0, z1):
    """what keeps the sand out of a tent: a floor of reed mats from hem to hem, trodden into waves. Its top is at y 0. P: the cloth above it; the rest: what one stands on"""
    loop = np.concatenate([P[0], P[1:, -1], P[-1, -2::-1], P[-2::-1, 0]])[::3] * V(1.035, 0, 1.035)
    q = np.linspace(0, 1, 8)[:, None, None] * loop[None]
    q[..., 1] = 0.004 + 0.006 * np.sin(q[..., 0] * 3 + 1) * np.sin(q[..., 2] * 4)
    r.add(sheet(q, (0, 1, 0), q[..., [0, 2]]), "rope", lambda p: REED * 0.85 * (1 + 0.2 * cloud(p, 2.0, 3))[:, None])
    r.solid((0, -0.3, (z0 + z1) / 2), (2 * x, 0.6, z1 - z0))


def tent_a():
    """the caravan's tent: black goat hair over four tall poles, 6 x 5 m, a striped curtain on a rope for a door. What the caravan carries, and who it carries it for"""
    import furniture as F
    import home
    import trifles as T
    H = home.Home("tent_a", 23)
    m, rng, h, r = H.m, H.rng, H.h, H.r
    NX, NZ = 36, 24
    HX, ZD, DOOR, L, R_ = 1.17, 2.62, 2.12, 11, 25
    tops = {(12, 11): (-1.1, 3.00, -0.15), (24, 11): (1.1, 2.90, -0.15)}
    hem = {(0, 0): (-3.05, 1.28, -2.35), (NX, 0): (3.0, 1.25, -2.4), (9, 0): (-1.55, 1.68, -2.65), (18, 0): (0, 1.74, -2.7), (27, 0): (1.55, 1.66, -2.65),
           (0, 12): (-3.4, 1.72, 0.0), (NX, 12): (3.4, 1.70, 0.0), (0, NZ): (-3.0, 1.45, 2.2), (NX, NZ): (3.05, 1.46, 2.25), (L, NZ): (-HX, 2.16, ZD), (R_, NZ): (HX, 2.12, ZD)}
    P = membrane(NX, NZ, tops | hem, 7.0, 0.004)
    hair_cloth(h, P, 5, sway=0.05, inner=r)
    patchwork(h, P, 5, 9, 14, 18, S.indigo * 0.9)
    patchwork(h, P, 26, 29, 5, 8, S.madder * 0.6)
    patchwork(h, P, 19, 21, 17, 19, S.hair_light * 1.6)
    low = dict(foot=-0.4, inner=r)
    curtain(h, P[0, :], seed=1, out=0.14, folds=14, **low)
    curtain(h, P[:, 0], seed=2, out=0.14, folds=9, **low)
    curtain(h, P[:, NX], seed=3, out=0.14, folds=9, **low)
    curtain(h, P[NZ, :L + 1], seed=4, out=0.03, folds=5, color=S.madder * 0.9, **low)
    curtain(h, P[NZ, R_:], seed=6, out=0.03, folds=5, **low)
    _pole_tops(h, tops | hem, ((12, 11), (24, 11), (L, NZ), (R_, NZ)))
    for ij in ((0, 0), (NX, 0), (9, 0), (27, 0), (0, 12), (NX, 12), (0, NZ), (NX, NZ), (L, NZ), (R_, NZ)):
        p = V(*hem[ij])
        away = norm(V(p[0] if ij[0] in (0, NX) else p[0] * 0.5, 0, p[2]))
        guy(h, p, p * [1, 0, 1] + away * (0.75 + p[1] * 0.45) - V(0, 0.1, 0))
    j_, i_ = np.arange(0, NZ + 1, 4), np.arange(0, NX + 1, 4)
    ib.block(m, _framed(h, P[np.ix_(j_, i_)]), both=True)
    _tent_walls(h, (P[0, ::6], P[::6, 0], P[::6, NX], P[NZ, [0, 4, 8, L]], P[NZ, [R_, 28, 32, NX]]))
    for i in range(9):                             # tassels along the front
        q = P[NZ, 2 + 4 * i]
        tassel(h, q[0], q[1] - 0.005, q[2] + 0.03, (S.madder, S.ochre, S.indigo * 1.4)[i % 3], 1.0, 0.35)
    # the door: two curtains on a rope between the front poles
    h.add(tube(hang(V(-HX, DOOR + 0.05, ZD + 0.07), V(HX, DOOR + 0.05, ZD + 0.07), 0.03, 8), 0.012, 5), "rope", C.cord)
    stripes = [(0.30, 0.05, S.cream), (0.42, 0.02, S.ochre), (0.18, 0.02, S.ochre), (1.25, 0.03, S.indigo * 1.3), (1.62, 0.05, S.cream), (1.52, 0.015, S.ochre)]
    for k, tag in ((-1, ""), (1, "_b")):
        l = H.leaf(h.sub((k * HX, 0, ZD + 0.09)), tag, opens=0.0, slide=(k * 0.84, 0, 0.05))
        hung(l, HX - 0.01, DOOR, S.madder * 0.85, -k, k, stripes)
        for i in range(6):
            l.add(tube([(-k * (0.08 + i * 0.2) + np.cos(a) * 0.022, DOOR + 0.02 + np.sin(a) * 0.03, 0.0) for a in np.linspace(0, TAU, 9)[:-1]], 0.005, 4, closed=True), "metal", S.bronze, wear=0.5)
    # what stands about outside
    jar(h.sub((2.35, -0.05, 2.75)), 0.21, 0.50, S.clay)
    basket(h.sub((1.95, -0.05, 3.05)), 0.18, 0.2, rng, S.date * 1.4)
    saddle = h.sub((-2.55, -0.05, 3.0), 0.4)
    cushion(saddle, 0, 0, 0, (0.75, 0.36, 0.5), S.hair_light, 0, 1)
    u, v = np.meshgrid(np.linspace(-0.3, 0.3, 7), np.linspace(-1, 1, 13))
    rug(saddle, np.stack([u, 0.40 - 0.36 * np.abs(v) ** 2.4, v * 0.36], -1), 2, wear=0.4, seed=7)
    _caravan_things(r, P, rng, F, T, home)
    r.m.inside((0, -0.3, 0), (6.5, 3.6, 5.2))
    h.mark("door", (0.1, 0, 3.6), 0)
    h.mark("seat", (-0.35, 0.18, -1.3), 0)
    H.save(rays=48, far=4.0)


def _caravan_things(r, P, rng, F, T, home):
    """tea in the middle, sleep on the left, goods on the right, the letter by itself"""
    _under_foot(r, P, 3.2, -2.6, 2.6)
    flat_rug(r, -1.55, -0.2, 1.9, 3.4, 0.014, 0.04, kind=1, seed=1, wear=0.5, wave=0.006)
    flat_rug(r, 1.35, -0.35, 1.8, 3.1, 0.020, -0.05, kind=0, seed=2, wear=0.6, wave=0.006)
    flat_rug(r, 0.05, 1.55, 1.05, 2.3, 0.030, PI / 2 + 0.06, kind=2, seed=5, wear=0.75, wave=0.006)
    fire_bowl(r.sub((0.0, 0.02, -0.35)), rng, 0.8)
    teapot(r, 0.0, 0.305, -0.37, 0.95)
    # the ring of those who drink it: bolsters at the back, a low table with the cups
    bolster(r, (-0.95, 0.17, -1.95), (0.15, 0.17, -2.0), 0.15, S.madder)
    bolster(r, (0.3, 0.17, -2.02), (1.25, 0.17, -1.95), 0.14, S.indigo * 1.3)
    for x, z, c, a in ((-0.35, -1.45, S.ochre, 0.1), (0.75, -1.4, S.faded, -0.2), (-1.0, 0.25, S.indigo * 1.2, 0.5)):
        cushion(r, x, 0.02, z, (0.54, 0.15, 0.5), c, a, int(x * 3) % 5)
    r.mark("seat_1", (-0.35, 0.17, -1.45), 0)
    t = r.sub((0.92, 0.03, 0.35), -0.4)
    F.low_table(t, rng, 0.8, 0.5, 0.27, S.old_wood)
    for x, z in ((-0.22, 0.10), (-0.08, -0.10), (0.02, 0.13)):
        cup(t, x, 0.27, z)
    t.add(lathe([(0, 0), (0.07, 0), (0.15, 0.05), (0.14, 0.055), (0.05, 0.015), (0, 0.015)], 16, 0.6).move(0.22, 0.27, 0.0), "paint", S.madder, wear=0.4)
    for i in range(8):
        t.add(sphere(0.026, 8, 6).move(0.22 + rng.uniform(-0.07, 0.07), 0.30 + 0.025 * (i > 5), rng.uniform(-0.07, 0.07)), "paint", S.apricot, wear=0.8)
    # goods: salt in reed mats, bolts of silk, bales
    s = r.sub((2.35, 0.02, -1.55), -0.12)
    for x, y, z, w, hh, d, c, a in ((0.0, 0, -0.1, 0.85, 0.42, 0.55, S.twig * 1.4, 0.05), (-0.05, 0.36, -0.12, 0.75, 0.36, 0.5, S.hair_light * 1.2, -0.08), (-0.82, 0, -0.2, 0.7, 0.4, 0.5, S.faded * 0.9, 0.12)):
        bale(s.sub((x, y, z)), w, hh, d, c, rng, a)
    s.solid((-0.35, 0.3, -0.12), (1.7, 0.7, 0.55))
    k = r.sub((2.72, 0.02, 0.0), -PI / 2 + 0.05)          # slabs of salt, white where the mat has slipped
    for i in range(7):
        x, y = (i % 3 - 1) * 0.40 + 0.2 * (i > 2) + 0.2 * (i > 4), 0.0 + 0.14 * (i // 3 + (i == 5) * 0)
        k.add(worn(box(0.37, 0.13, 0.46, r=0.02), 0.012, 4, i).move(x, y + 0.07, 0.0), "plaster", tone(rng, V(0.50, 0.45, 0.40), 0.14))
    k.add(tube([(x, 0.145 + 0.145 * np.sin(a) * 1.02, np.cos(a) * 0.25) for x, a in zip(np.full(17, -0.35), np.linspace(0, TAU, 17))], 0.012, 4), "rope", C.cord)
    k.solid((0.05, 0.2, 0), (1.3, 0.42, 0.5))
    q = r.sub((2.62, 0.02, 1.15), -PI / 2 - 0.1)
    for i, c in enumerate((S.indigo * 1.3, S.cream, S.ochre, S.madder, S.celadon, S.faded)):
        x, y = (i % 3 - 1) * 0.2 + 0.1 * (i > 2), 0.10 + 0.165 * (i // 3)
        bolster(q, (x, y, -0.32), (x, y, 0.34), 0.095, c)
    q.solid((0, 0.18, 0), (0.68, 0.36, 0.7))
    # the harp that was carried once and stayed
    p = r.sub((1.42, 0.03, -1.35), -0.55)
    harp(p, rng)
    r.mark("play_n_pluck", (1.42, 0.02, -1.25), 0)
    # sleep, on the left
    b = r.sub((-2.02, 0.02, -0.95), 0.05)
    b.add(box(0.95, 0.10, 1.9, r=0.04, seg=2, div=(3, 1, 5)).move(0, 0.05, 0), "cloth", S.hair_light * 1.3)
    F.drape(b, rng, 0.92, 1.35, 0.115, -0.42, 0.07, (S.indigo, S.madder, S.cream, S.ochre), (5, 6), 0.02)
    bolster(b, (-0.36, 0.17, -0.78), (0.36, 0.17, -0.78), 0.085, S.cream)
    r.mark("bed_1", (-2.02, 0.16, -0.95), 0.05)
    T.quilt(r.sub((-2.75, 0.02, 0.45), PI / 2), rng, 0.7, 0.45, (S.madder, S.indigo * 1.2, S.cream))
    # the letter has a chest to itself
    c = r.sub((-2.35, 0.02, 1.35), PI / 2 + 0.35)
    F.chest(c, rng, 0.78, 0.42, 0.42, S.old_wood, S.bronze)
    e = c.sub((0.0, 0.445, 0.2), 0.15)
    e.add(box(0.30, 0.05, 0.21, r=0.01).move(0, 0.02, 0), "wood", S.poplar)
    e.add(box(0.22, 0.006, 0.13).move(0.0, 0.049, 0.0), "paper", ib.K.paper * 0.95)
    for a, b_ in (((-0.115, 0), (0.115, 0)), ((0.015, -0.07), (0.015, 0.07))):
        e.add(rod((a[0], 0.054, a[1]), (b_[0], 0.054, b_[1]), 0.0035, 4), "rope", S.madder)
    r.mark("look_1", (-2.15, 0.02, 1.2), PI / 2 + 0.35)
    # a cord round the pole: one knot for each camel
    n = 31
    a = np.linspace(0, 4.4 * TAU, n * 6)
    y = 1.62 - 0.72 * a / a[-1]
    cord = np.stack([-1.1 + np.cos(a) * 0.062, y, -0.15 + np.sin(a) * 0.062], 1)
    r.add(tube(cord, 0.006, 4), "rope", S.cream)
    for i in range(n):
        r.add(icosphere(1).scale(0.017 if i else 0.024).at(cord[i * 6 + 3]), "rope", S.cream * 0.9 if i else S.bronze)
    r.mark("look_2", (-1.1, 0.02, -0.15), 0)
    # along the walls: a woven band behind the seats, halters and rope on a line, a bag, water jars
    u, v = np.meshgrid(np.linspace(0.34, 1.22, 7), np.linspace(-1.25, 1.25, 21))
    rug(r, np.stack([v, u + 0.02 * np.cos(v * 9), -2.52 + 0.012 * np.sin(v * 11) + 0.0 * u], -1), 0, wear=0.55, fringe=True, seed=11)
    line = hang(V(-1.45, 1.42, -2.45), V(1.45, 1.42, -2.45), 0.05, 10)
    r.add(tube(line, 0.009, 4), "rope", C.cord)
    side = r.sub((-3.05, 0, 0.0), PI / 2)
    side.add(rod((-1.0, 1.18, 0.0), (0.9, 1.20, 0.0), 0.022, 6), "wood", S.poplar)
    for i, x in enumerate((-0.75, -0.35, 0.35, 0.7)):
        ib.hung_coil(side.sub((x, 1.17, 0.05)), 0.13 + 0.02 * (i % 2), (C.cord, S.madder, S.ochre, S.indigo * 1.4)[i])
    for x, z, y0, y1 in ((2.95, 0.62, 1.21, 1.64), (-3.05, 0.8, 1.18, 1.62), (-3.05, -0.75, 1.18, 1.65), (-1.45, -2.45, 1.41, 1.70), (1.45, -2.45, 1.41, 1.70)):
        r.add(rod((x, y0, z), (x, y1, z), 0.007, 4), "rope", C.cord)
    T.bag(r.sub((2.95, 1.22, 0.62), -PI / 2), rng, S.madder * 0.9, S.ochre)
    for x, z, a, c in ((2.75, 1.85, 0.2, S.clay), (2.35, 2.1, 0.16, S.brick)):
        jar(r.sub((x, 0.01, z)), a, a * 2.3, c)
    bale(r.sub((-2.85, 0.01, -2.0)), 0.6, 0.45, 0.45, S.twig * 1.5, rng, 0.6)
    for x, y, c, a in ((-2.2, 0.0, S.hair_light * 1.4, 0.2), (-2.15, 0.30, S.madder * 0.9, 0.1)):
        bale(r.sub((x - 0.15, y + 0.01, -2.25)), 0.62, 0.32, 0.4, c, rng, a)
    lamp_globe(r, 0.0, 2.72, 0.05, 0.15, 2.0, 0.62, 7.0)
    r.add(rod((-1.1, 2.72, -0.15), (1.1, 2.72, -0.15), 0.03, 7), "wood", S.poplar)
    r.add(rod((0, 2.72, -0.15), (0, 2.72, 0.05), 0.008, 5), "metal", S.iron)
    home.daylight(r, (0, 1.5, 1.75), 1.8, 6.0)


def tent_b():
    """a traveller's tent with nobody in it: one ridge, the back pulled down against the wind, 4 m wide, a flap that is thrown back"""
    import furniture as F
    import home
    import trifles as T
    H = home.Home("tent_b", 24)
    m, rng, h, r = H.m, H.rng, H.h, H.r
    NX, NZ, L, R_ = 28, 20, 10, 18
    XA, XB, ZD, TOP = -0.56, 0.52, 2.12, 2.11
    tops = {(10, 9): (-0.62, 2.62, 0.0), (18, 9): (0.62, 2.56, 0.0), (14, 9): (0, 2.57, 0.0)}
    hem = {(0, 0): (-1.95, 1.25, -1.85), (NX, 0): (1.95, 1.25, -1.9), (14, 0): (0, 1.5, -2.3), (0, 11): (-2.3, 1.72, 0.1), (NX, 11): (2.3, 1.74, 0.1),
           (0, NZ): (-1.95, 1.25, 1.75), (NX, NZ): (2.0, 1.35, 1.85), (L, NZ): (XA, 2.12, ZD), (R_, NZ): (XB, 2.08, ZD)}
    P = membrane(NX, NZ, tops | hem, 7.0, 0.004)
    tan = S.hair_light * 1.15
    hair_cloth(h, P, 9, sway=0.05, base=tan, inner=r)
    patchwork(h, P, 5, 8, 8, 12, S.indigo * 1.2)
    patchwork(h, P, 20, 22, 13, 16, S.hair)
    low = dict(foot=-0.4, inner=r)
    curtain(h, P[0, :], seed=1, out=0.12, folds=8, color=tan * 0.9, **low)
    curtain(h, P[:, 0], seed=2, out=0.12, folds=7, color=tan * 0.9, **low)
    curtain(h, P[:, NX], seed=3, out=0.12, folds=7, color=tan * 0.9, **low)
    curtain(h, P[NZ, :L + 1], seed=4, out=0.03, folds=4, color=tan, **low)
    curtain(h, P[NZ, R_:], seed=6, out=0.03, folds=4, color=S.indigo * 0.9, **low)
    for x in (-0.62, 0.62):
        pole(h, (x * 1.15, -0.4, 0.0), (x, 2.6, 0.0), 0.042, x)
        h.post((x * 1.1, -0.4, 0.0), 0.055, 2.9)
    h.add(rod((-0.84, 2.60, 0.0), (0.84, 2.53, 0.0), 0.032, 7), "wood", S.poplar)
    _pole_tops(h, hem, ((L, NZ), (R_, NZ)))
    for ij in ((0, 0), (NX, 0), (14, 0), (0, 11), (NX, 11), (0, NZ), (NX, NZ), (L, NZ), (R_, NZ)):
        p = V(*hem[ij])
        away = norm(V(p[0] * (1 if ij[0] in (0, NX) else 0.6), 0, p[2]))
        guy(h, p, p * [1, 0, 1] + away * (0.45 + p[1] * 0.5) - V(0, 0.1, 0))
    j_, i_ = np.arange(0, NZ + 1, 4), np.arange(0, NX + 1, 4)
    ib.block(m, _framed(h, P[np.ix_(j_, i_)]), both=True)
    _tent_walls(h, (P[0, ::7], P[::5, 0], P[::5, NX], P[NZ, [0, 5, L]], P[NZ, [R_, 23, NX]]))
    for i in range(6):
        q = P[NZ, 1 + 5 * i]
        tassel(h, q[0], q[1], q[2] + 0.03, (S.madder, S.ochre)[i % 2], 0.9, 0.35)
    l = H.leaf(h.sub((XA, 0, ZD + 0.09)), opens=-2.55)
    hung(l, XB - XA + 0.06, TOP, tan * 1.2, 1, 2, [(0.25, 0.06, S.indigo * 1.3), (0.38, 0.015, S.cream), (1.75, 0.04, S.indigo * 1.3)])
    l.add(rod((0.0, TOP, 0), (XB - XA + 0.05, TOP, 0), 0.014, 6), "wood", S.poplar)
    # a fire place, a kettle on it, bags
    f = h.sub((1.75, -0.03, 3.1))
    for i in range(7):
        a = i * TAU / 7
        f.add(found_stone((0.11, 0.09, 0.10), i + 5, 1).move(np.sin(a) * 0.27, 0.04, np.cos(a) * 0.27), "stone", S.deep)
    for i in range(3):
        a = i * TAU / 3 + 0.4
        f.add(rod((np.sin(a) * 0.36, 0, np.cos(a) * 0.36), (-np.sin(a) * 0.05, 0.86, -np.cos(a) * 0.05), 0.016, 6), "wood", S.twig)
        f.add(rod((np.sin(a) * 0.20, 0.04, np.cos(a) * 0.20), (-np.sin(a + 1) * 0.10, 0.09, 0), 0.028, 6), "wood", S.soot)
    f.add(rod((0, 0.42, 0), (0, 0.80, 0), 0.006, 4), "metal", S.iron, wear=0.6)
    f.add(lathe([(0, 0.18), (0.08, 0.185), (0.125, 0.25), (0.12, 0.34), (0.08, 0.38), (0.03, 0.40), (0, 0.42)], 14, 0.8), "metal", S.soot, wear=0.8)
    f.solid((0, 0.35, 0), (0.6, 0.7, 0.6))
    cushion(h, -2.35, -0.05, 2.75, (0.5, 0.42, 0.42), S.twig * 1.3, 0.4, 4)
    _nobodys_things(r, P, rng, F, T, home)
    r.m.inside(r.point((0, -0.3, -0.05)), (4.5, 3.2, 4.3))
    h.mark("door", (0.0, 0, 3.1), 0)
    h.mark("seat", (-0.35, 0.16, -0.9), 0)
    H.save(rays=48, far=3.0)


def _nobodys_things(r, P, rng, F, T, home):
    """somebody of one's own size lived here, and went on"""
    _under_foot(r, P, 2.1, -2.1, 2.15)
    flat_rug(r, 0.05, 0.35, 1.5, 2.6, 0.016, 0.06, kind=0, seed=3, wear=0.75, wave=0.006)
    # the bed on the right, made, the blanket folded back
    b = r.sub((1.22, 0.02, -0.40), 0.03)
    b.add(box(0.85, 0.12, 1.75, r=0.045, seg=2, div=(3, 1, 5)).move(0, 0.06, 0), "cloth", S.faded)
    F.drape(b, rng, 0.82, 1.15, 0.135, -0.30, 0.08, (S.indigo, S.faded, S.cream, S.indigo * 1.5), (5, 6), 0.02)
    F.folded(b, rng, 0.8, 0.05, 0.22, 0, 0.14, -0.36, S.madder, 2)
    F.pillow(b, 0.5, 0.12, 0.26, 0, 0.115, -0.68, S.cream)
    r.mark("bed_1", (1.08, 0.17, -0.40), 0.03)
    # a table at the back, the notebook on it, a lamp, a sand glass
    t = r.sub((-0.35, 0.02, -1.15), 0.08)
    F.low_table(t, rng, 0.86, 0.5, 0.28, S.old_wood)
    T.open_book(t.sub((-0.05, 0.285, 0.03), 0.1), rng, picture="star")
    T.oil_lamp(t.sub((0.33, 0.285, -0.10)), rng, S.bronze, light=0.9)
    T.sand_glass(t.sub((-0.33, 0.285, -0.08), 0.4), rng, 0.19, S.sand * 1.1, full=0.12)
    T.brush(t, (0.12, 0.292, 0.16), (0.28, 0.292, 0.09))
    T.books(r.sub((-1.0, 0.02, -1.35), 0.3), rng, 5)
    r.mark("look_1", (-0.35, 0.02, -0.95), 0)
    cushion(r, -0.4, 0.02, -0.42, (0.5, 0.13, 0.46), S.ochre, 0.1, 2)
    r.mark("seat_1", (-0.4, 0.15, -0.42), PI)
    # over it hangs a chart of islands, and beside it a robe one knows
    T.sea_chart(r.sub((-0.3, 1.16, -1.50)), rng, 0.86, 0.5)
    for x in (-0.68, 0.08):
        r.add(rod((x, 1.38, -1.49), (x, 1.62, -1.47), 0.004, 4), "rope", C.cord)
    r.add(tube(hang(V(-0.69, 1.62, 0.0), V(-2.28, 1.60, 0.02), 0.04, 8), 0.008, 4), "rope", C.cord)
    T.robe(r.sub((-1.18, 1.44, 0.03), 0.1), rng, ib.K.blue, ib.K.linen, S.cream * 0.8, 0.82, 0.36)
    F.chest(r.sub((-1.88, 0.02, 0.55), PI / 2 + 0.06), rng, 0.72, 0.38, 0.4, S.poplar * 0.8, S.iron)
    T.straw_hat(r.sub((-1.66, 0.435, 0.55), 0.5), rng, 0.24, wall=False, band=S.indigo)
    F.umbrella(r, rng, 0.78, S.ochre * 0.9, (-1.32, 0.03, 0.92), (-1.48, 0.72, 1.12))
    r.mark("look_2", (-1.55, 0.02, 0.62), PI / 2)
    T.tea_set(r.sub((0.36, 0.035, -0.62), -0.35), rng, 2, S.celadon, S.old_wood)
    r.mark("look_3", (0.36, 0.03, -0.62), 0)
    T.shoes(r.sub((0.75, 0.03, 1.2), -0.5), rng, ("sandals",), colors=(S.twig, S.madder, S.twig))
    basket(r.sub((-1.55, 0.02, -0.55)), 0.2, 0.24, rng, S.apricot)
    # nobody stands behind the table, in the chart
    r.solid((-0.32, 0.8, -1.62), (1.3, 1.6, 0.6))
    # what goes along next time: a bag and a line on the front wall, a sack and a bottle below
    for x, z, y0, y1 in ((1.05, 1.92, 1.35, 1.80), (1.52, 1.84, 1.20, 1.56), (-1.18, 0.05, 1.43, 1.60)):
        r.add(rod((x, y0, z), (x, y1, z), 0.006, 4), "rope", C.cord)
    T.bag(r.sub((1.05, 1.36, 1.93), PI + 0.18), rng, S.madder * 0.9, S.ochre)
    ib.hung_coil(r.sub((1.52, 1.20, 1.85), PI + 0.18), 0.14, C.cord)
    bale(r.sub((1.58, 0.02, 1.42)), 0.62, 0.42, 0.42, S.twig * 1.5, rng, 0.3)
    T.bottle(r.sub((1.12, 0.02, 1.62)), rng, "gourd", 0.26)
    T.small_lantern(r.sub((0.0, 2.50, 0.0)), 0.11, 0.19, glow=0.5, hook=0.32)
    r.lamp("always", (0.0, 2.0, 0.15), color=FIRE, energy=0.6, reach=4.5)
    home.daylight(r, (0, 1.4, 1.3), 1.2, 4.5)


# ---------------------------------------------------------------- the ember road


def embers(at, x, y, z, r, seed=0, light=1.0):
    """a heap of live coals"""
    rng = np.random.default_rng(seed)
    for i in range(int(18 * r / 0.25)):
        a, q = rng.uniform(0, TAU), r * np.sqrt(rng.uniform(0, 1)) * 0.9
        s = rng.uniform(0.035, 0.06)
        hot = rng.uniform() < 0.6
        p = found_stone((s, s, s), int(rng.integers(999)), 1).move(x + np.cos(a) * q, y + (1 - (q / r) ** 2) * 0.05, z + np.sin(a) * q)
        at.add(p, "ember" if hot else "stone", S.ember if hot else S.soot, wear=0.5 if hot else 0.0, glow=rng.uniform(0.35, 0.8) if hot else 0.0, phase=rng.uniform())
    if light:
        at.lamp("lamp", (x, y + 0.3, z), color=FIRE, energy=light, reach=7.0)


def shelter():
    """a bent wall against the wind on the ember road: its back to +z, where the gusts come from. lee: where one sits, brazier: its coals"""
    m, rng, h = build("shelter", 25)
    top = lambda x: np.interp(x, [0, 0.7, 1.6, 2.6, 3.6, 4.5, 5.2], [1.2, 1.9, 2.55, 2.75, 2.5, 1.8, 1.1])
    R = 3.6
    base = Model("tmp")
    old_wall(At(base), 5.2, top, 0.62, 131, 0.17, gnaw=0.16, holes=[(3.5, 1.62, 0.16, 0.22)], solid=False)
    bend = lambda p: np.stack([(R - p[:, 2]) * np.sin((p[:, 0] - 2.6) / R), p[:, 1], R - 0.9 - (R - p[:, 2] + 0.16 * p[:, 1]) * np.cos((p[:, 0] - 2.6) / R)], 1)
    p, col, aux, _ = base.bins[EARTH][0]
    c = h.sub((0, 0, -0.55))
    c.add(p.bend(bend), EARTH, col, wear=0.8)
    for x0 in np.linspace(0, 5.2, 7)[:-1]:
        q = np.array([(x, y, z) for x in (x0, x0 + 5.2 / 6) for y in (-1.2, float(top(np.array([x]))[0])) for z in (-0.33, 0.33)])
        c.hull(bend(q))
    # the wind has piled sand against its back
    u, v = np.meshgrid(np.linspace(-1, 1, 19), np.linspace(0, 1, 9))
    lee = (1 - v) ** 1.6 * np.cos(u * 1.45) ** 1.3 * (1.0 + 0.25 * np.sin(u * 4 + 1))
    ang, far_ = u * 0.80, R - 0.05 + v * (1.5 + 0.5 * np.cos(u * 2))
    P = np.stack([np.sin(ang) * far_, 1.15 * lee - 0.12 + 0.02 * np.sin(v * 16 + u * 3), R - 0.9 - np.cos(ang) * far_], -1)
    drift = sheet(P, (0, 1, 0))
    mud(c, drift, color=S.sand, wear=0.0)
    for i in range(0, 18, 3):
        c.hull(np.vstack([P[::4, i:i + 4:3].reshape(-1, 3), P[-1, i:i + 4:3] - V(0, 0.5, 0), P[0, i:i + 4:3] * [1, 0, 1] - V(0, 0.5, 0)]))
    for x, y in ((0.7, 1.25), (1.9, 1.85), (3.1, 1.95), (4.3, 1.35)):      # the poles that were rammed into it
        a = (x - 2.6) / R
        q = lambda r_: (np.sin(a) * r_, y + 0.04 * np.sin(x * 9), R - 0.9 - np.cos(a) * r_)
        c.add(rod(q(R - 0.2), q(R + 0.52 + 0.1 * np.sin(x * 5)), 0.045, 8, 0.038), "wood", tone(rng, S.old_wood, 0.2))
    # an old awning: two posts, a pole across, what the wind left of the cloth
    pole(h, (-1.75, -0.4, 1.0), (-1.70, 1.92, 0.95), 0.05, 1)
    pole(h, (1.75, -0.4, 1.0), (1.72, 1.80, 0.95), 0.05, 2)
    pole(h, (-2.05, 1.90, 0.95), (2.0, 1.78, 0.95), 0.042, 3)
    for x, y in ((-1.2, 2.10), (0.05, 2.45), (1.25, 2.10)):
        pole(h, (x, y, -0.62 + 0.04 * abs(x)), (x * 1.15, 1.92 - 0.03 * x, 1.2), 0.032, x)
    for x in (-1.75, 1.75):
        h.post((x, -0.4, 1.0), 0.06, 2.2)
    NX, NZ = 20, 10
    pins = {(0, 0): (-1.55, 1.98, -0.45), (7, 0): (-0.4, 2.48, -0.55), (13, 0): (0.55, 2.42, -0.55), (NX, 0): (1.5, 2.06, -0.45),
            (0, NZ): (-1.85, 1.93, 1.15), (10, NZ): (0.05, 1.90, 1.25), (NX, NZ): (1.45, 1.55, 1.35), (15, 5): (0.95, 1.98, 0.35)}
    P = membrane(NX, NZ, pins, 5.0, 0.006, 0.2)
    hair_cloth(h, P, 3, sway=np.linspace(0.05, 0.35, NZ + 1)[:, None], base=S.indigo * 1.5, bands=2)
    for i in range(6):
        q = P[NZ, 1 + 3 * i]
        tassel(h, q[0], q[1], q[2], (S.madder, S.cream)[i % 2], 1.0, 0.4)
    # the bench along the wall, and what is left on it for the next one
    for i in range(5):
        a = (i - 2) * 0.23
        mud(c, worn(box(0.80, 0.80, 0.52, r=0.07), 0.03, 1.8, 140 + i).rot_y(a).move(np.sin(a) * 3.05, 0.02, R - 0.9 - np.cos(a) * 3.05), seed=i)
        s = np.sin(a) * 3.05, R - 0.9 - np.cos(a) * 3.05
        c.solid((s[0], 0.02, s[1]), (0.80, 0.80, 0.52), yaw=a)
    b = c.sub((0, 0, 0))
    u, v = np.meshgrid(np.linspace(-0.62, 0.62, 13), np.linspace(-1, 1, 11))
    zz = 0.62 - 1.05 + 0.40
    seat = np.stack([u, 0.44 - 0.30 * np.clip(v - 0.35, 0, 1) ** 1.4, zz - 0.42 + 0.0 * v + 0.30 * np.clip(v + 0.6, 0, 1.0) + 0.02 * np.sin(u * 5)], -1)
    rug(b, seat, 2, wear=0.7, seed=9)
    jar(h.sub((-1.45, 0, 0.35)), 0.19, 0.46, S.clay)
    basket(h.sub((-1.75, 0, 0.62)), 0.15, 0.16, rng, S.soot * 1.5)
    for i in range(8):
        h.add(rod((1.98 + 0.05 * i % 0.17, 0.05 + 0.045 * (i // 3), 0.15), (1.90 + 0.07 * i % 0.19, 0.05 + 0.045 * (i // 3), 0.72), 0.026, 6), "wood", tone(rng, S.twig, 0.2))
    # the brazier
    z = h.sub((0.95, 0, 1.02))
    carve(z, ashlar(0.95, 0.4, 0.95, 150, 0.02, 0.05).rot_y(0.2).move(0, -0.12, 0), seed=2)
    for i in range(3):
        a = i * TAU / 3 + PI / 2
        leg = curve([(np.cos(a) * 0.32, 0.07, np.sin(a) * 0.32), (np.cos(a) * 0.20, 0.22, np.sin(a) * 0.20), (np.cos(a) * 0.29, 0.42, np.sin(a) * 0.29), (np.cos(a) * 0.36, 0.60, np.sin(a) * 0.36)], 4)
        z.add(tube(leg, 0.024, 7), "metal", S.iron, wear=0.8)
        z.add(sphere(0.042, 9, 6).move(np.cos(a) * 0.33, 0.09, np.sin(a) * 0.33), "metal", S.iron, wear=0.8)
    bronze(z, lathe([(0, 0.40), (0.14, 0.41), (0.30, 0.50), (0.37, 0.62), (0.42, 0.655), (0.415, 0.685), (0.36, 0.665), (0.29, 0.55), (0, 0.52)], 28, 0.7), 0.45, S.bronze * 0.7, seed=3)
    embers(z, 0, 0.60, 0, 0.27, 4, 1.4)
    z.post((0, 0, 0), 0.42, 0.62)
    # a pennant, to be found by in blown sand
    pole(h, (-2.35, -0.5, -0.45), (-2.30, 4.3, -0.42), 0.045, 5)
    t = np.linspace(0, 1, 12)
    flag = np.stack([-2.28 + 1.5 * t, 4.15 - 0.10 * t + 0.10 * np.sin(t * 5), -0.42 + 0.16 * np.sin(t * 6.5)], 1)
    q = np.stack([flag + V(0, 0.0, 0), flag - V(0, 1, 0) * (0.42 * (1 - t) ** 0.8 + 0.02)[:, None]])
    h.add(sheet(q, (0, 0, 1)), "cloth", S.madder * 1.5, sway=np.tile(0.15 + 0.85 * t, 2), phase=0.4)
    h.add(sphere(0.07, 10, 7).move(-2.30, 4.34, -0.42), "metal", S.bronze, wear=0.4)
    fallen_stones(h, [(2.7, -0.4, 0.5), (3.0, 0.5, 0.3), (-2.9, 0.1, 0.34)], 151, EARTH)
    h.mark("brazier", (0.95, 0.66, 1.02))
    h.mark("lee", (-0.25, 0, 0.75), 0)
    m.save(rays=40, far=2.0)


# ---------------------------------------------------------------- the oasis


def lattice_bricks(at, w, h, rng, brick=(0.30, 0.105, 0.17), gap=0.13):
    """a wall of clay bricks set with holes between them, so that the wind can go through and dry the grapes: from x 0 to w, y 0 to h"""
    l, t, d = brick
    rows = int(round(h / (t + 0.012)))
    pitch = l + gap
    for j in range(rows):
        x = -(j % 2) * pitch / 2
        while x < w:
            a, b = max(x, 0), min(x + l, w)
            if b - a > 0.05:
                p = box(b - a, t, d, r=0.0, grain=0).rot_y(rng.normal(0, 0.03)).move((a + b) / 2, (j + 0.5) * h / rows, rng.normal(0, 0.008))
                mud(at, p, color=tone(rng, S.brick if rng.uniform() < 0.8 else S.clay, 0.16), wear=0.0, phase=rng.uniform())
            x += pitch


def carved_post(at, x, z, y0, y1, rng, r=0.085):
    """a veranda post of poplar: a turned foot, a slender waist, a bracket like two leaves"""
    h = y1 - y0
    q = lathe([(0, 0), (r * 1.5, 0), (r * 1.5, 0.12), (r * 1.1, 0.16), (r * 1.35, 0.24), (r * 1.25, 0.34), (r * 0.9, 0.42), (r, 0.5), (r * 0.82, h - 0.62), (r * 1.15, h - 0.55), (r * 1.15, h - 0.50), (r * 0.8, h - 0.46), (r * 0.9, h - 0.2), (0, h - 0.2)], 16, 0.7)
    at.add(facet(q, 8).move(x, y0, z), "wood", tone(rng, S.poplar, 0.1))
    leaf = mirrored(outline([(0.001, -0.26), (0.10, -0.22), (0.16, -0.12)], [(0.16, -0.12), (0.30, -0.12), (0.42, -0.03)], [(0.42, -0.03), (0.42, 0.0)], per=4))
    at.add(extrude(leaf, 0.11, bevel=0.012).move(x, y1, z - 0.055), "wood", tone(rng, S.poplar, 0.1))
    at.post((x, y0, z), r * 1.3, h)


def lattice_window(s, x, y, w, h, rng, light=0.0, glow=0.3):
    """a small window behind a lattice of turned sticks, oiled paper within"""
    s.add(sheet([[(x - w / 2, y, -0.10), (x + w / 2, y, -0.10)], [(x - w / 2, y + h, -0.10), (x + w / 2, y + h, -0.10)]], (0, 0, 1)), "paper", S.cream, glow=glow, phase=rng.uniform())
    for k in (-1, 1):
        s.add(box(0.08, h + 0.16, 0.16, 0.013).move(x + k * (w / 2 + 0.03), y + h / 2, -0.01), "wood", tone(rng, S.poplar))
    s.add(box(w + 0.34, 0.09, 0.20, 0.013).move(x, y + h + 0.03, -0.01), "wood", tone(rng, S.poplar))
    s.add(box(w + 0.26, 0.07, 0.24, 0.013).move(x, y - 0.03, 0.01), "wood", tone(rng, S.poplar))
    n, k = max(3, round(w / 0.13)), max(3, round(h / 0.13))
    for i in range(1, n):
        s.add(rod((x - w / 2 + w * i / n, y, -0.045), (x - w / 2 + w * i / n, y + h, -0.045), 0.012, 5), "wood", S.old_wood)
    for j in range(1, k):
        s.add(rod((x - w / 2, y + h * j / k, -0.035), (x + w / 2, y + h * j / k, -0.035), 0.012, 5), "wood", S.old_wood)
    if light:
        s.lamp("window", (x, y + h * 0.4, 0.45), color=FIRE, energy=light, reach=5.0)


def vine(at, path, rng, leaves=70, spread=0.45, grapes=5):
    """an old vine: a twisted stem, a cloud of leaves, bunches hanging under it"""
    at.add(tube(curve(path, 5), np.linspace(0.055, 0.018, (len(path) - 1) * 5 + 1), 6), "bark", S.twig, phase=0.3)
    P = curve(path[1:], 12)
    for i in range(leaves):
        q = P[int(rng.integers(len(P)))] + rng.normal(0, 1, 3) * V(spread, 0.10, spread)
        a, s = rng.uniform(0, TAU), rng.uniform(0.075, 0.13)
        w = np.array([(np.cos(t) * r_, 0.25 * r_ * abs(np.cos(t)), np.sin(t) * r_) for t, r_ in zip(np.linspace(0, TAU, 8)[:-1], (1.0, 0.72, 1.0, 0.8, 0.8, 1.0, 0.72))]) * s
        f = Part(np.vstack([[0, 0.02, 0], w]), np.tile((0, 1, 0), (8, 1)), np.vstack([[0, 0], w[:, [0, 2]]]), [(0, (k + 1) % 7 + 1, k + 1) for k in range(7)])
        f.rot_x(rng.normal(0, 0.5)).rot_z(rng.normal(0, 0.5)).rot_y(a).at(q)
        at.add(f, "leaf", tone(rng, hexcol(0x6E7F42) if rng.uniform() < 0.8 else hexcol(0xA58F45), 0.25), glow=0.5, sway=0.5, phase=rng.uniform())
    for i in range(grapes):
        bunch(at, P[int(rng.integers(len(P)))] + V(rng.normal(0, spread * 0.7), -0.08, rng.normal(0, spread * 0.7)), rng)


def bunch(at, p, rng, color=None, s=1.0):
    """a bunch of grapes"""
    c = hexcol(0x7F8B4C) if color is None else color
    for i in range(9):
        t = i / 9
        a = i * 2.4
        r = 0.045 * (1 - t) ** 0.7 * s
        at.add(icosphere(0).scale(0.030 * s).move(p[0] + np.cos(a) * r, p[1] - 0.05 * s - t * 0.17 * s, p[2] + np.sin(a) * r), "paint", tone(rng, c, 0.2), wear=0.3)


def heap(at, x, y, z, rx, rz, n, s, colors, rng, squash=0.75):
    """fruit laid out to dry on a round mat"""
    at.add(lathe([(0, 0), (1, 0), (1, 0.012), (0, 0.014)], 24, 0.6).scale(rx, 1, rz).move(x, y, z), "rope", REED * 1.1)
    for i in range(n):
        q, a = np.sqrt(rng.uniform(0, 1)) * 0.9, rng.uniform(0, TAU)
        at.add(icosphere(0).scale(s, s * squash, s).move(x + np.cos(a) * q * rx, y + s * squash * 0.8, z + np.sin(a) * q * rz), "paint", tone(rng, colors[i % len(colors)], 0.2), wear=0.8)


def ladder(at, a, b, w=0.42, n=9):
    a, b = V(*a), V(*b)
    for s in (-1, 1):
        at.add(tube([a + V(s * w / 2, 0, 0), (a + b) / 2 + V(s * w * 0.48, 0, 0.02), b + V(s * w * 0.44, 0, 0)], 0.03, 7), "wood", S.poplar)
    for i in range(n):
        q = a + (b - a) * (i + 0.7) / (n + 0.4)
        at.add(rod(q - V(w * 0.52, 0, 0), q + V(w * 0.52, 0, 0), 0.018, 6), "wood", S.twig)


def lute(at, rng):
    """a long-necked lute of the oases hanging by its scroll: its body at y 0.2, 1 m over all, flat against z = 0"""
    at.add(sphere(1.0, 18, 10).scale(0.135, 0.17, 0.075).move(0, 0.18, 0.05), "wood", S.old_wood * 1.1)
    at.add(cylinder(0.11, 0.012, 20).rot_x(PI / 2).scale(1, 1.25, 1).move(0, 0.18, 0.118), "wood", S.fresh)
    at.add(box(0.036, 0.62, 0.03, 0.006).move(0, 0.62, 0.085), "wood", S.old_wood * 0.7)
    for i in range(9):
        at.add(box(0.038, 0.006, 0.034, grain=0).move(0, 0.38 + 0.058 * i, 0.087), "rope", S.cream)
    at.add(box(0.05, 0.14, 0.035, 0.008).rot_x(-0.35).move(0, 0.98, 0.065), "wood", S.old_wood)
    for k in (-1, 1):
        at.add(rod((k * 0.02, 0.97, 0.07), (k * 0.085, 0.985, 0.07), 0.008, 5), "wood", S.cream)
        at.add(rod((k * 0.008, 0.10, 0.128), (k * 0.008, 0.95, 0.105), 0.0016, 3), "metal", S.bronze)
    at.add(box(0.07, 0.012, 0.018).move(0, 0.10, 0.125), "wood", S.soot)
    tassel(at, 0.0, 1.0, 0.09, S.madder, 1.0, 0.0)


def map_loom(at, rng, w=1.62, h=1.9):
    """an upright carpet loom against a wall (z = 0): on it, half done, a carpet that is a map. River, great dune, the glass round it, snow outside"""
    z = 0.16
    for k in (-1, 1):
        at.add(box(0.10, h, 0.11, 0.015).move(k * (w / 2 + 0.05), h / 2, z), "wood", tone(rng, S.poplar))
        at.add(box(0.14, 0.07, 0.42, 0.015).move(k * (w / 2 + 0.05), 0.035, z + 0.02), "wood", tone(rng, S.old_wood))
    for y, q in ((0.20, 0.06), (h - 0.13, 0.055)):
        at.add(rod((-w / 2 - 0.12, y, z), (w / 2 + 0.12, y, z), q, 10), "wood", S.poplar)
    # the carpet: knots 2.4 cm wide, up to a height that is not the same everywhere
    ww, y0, nx, ny = w - 0.16, 0.24, 62, 42
    s = ww / nx
    x = (np.arange(nx) + 0.5) / nx * 2 - 1
    y = (np.arange(ny) + 0.5) * 2 / nx
    X, Y = np.meshgrid(x, y)
    c = np.tile(S.sand * 0.95, (ny, nx, 1))
    R = np.hypot(X, (Y - 0.93))
    c[(np.sin(X * 21 + np.round(Y * 9)) > 0.86)] = S.sand * 0.78                     # ripples of the sand
    dune = np.abs(X - 0.05) + (Y - 0.93) * 0.9
    for i, col in enumerate((S.ochre, S.madder * 1.2, S.ochre * 0.8, S.cream)):
        q = 0.40 - 0.09 * i
        c[(np.abs(X - 0.05) * 0.9 + np.abs(Y - 0.95) < q) & (Y > 0.62)] = col
    river = np.abs(X + 0.42 - 0.22 * np.sin(Y * 6.0 + 0.4)) < 0.055
    c[river & (Y < 1.3)] = S.indigo * 1.9
    c[(np.hypot(X + 0.38, Y - 0.42) < 0.11)] = S.celadon
    for a, b in ((0.52, 0.55), (0.62, 1.05), (-0.60, 1.0), (0.24, 0.30)):          # a tent, a bell, a well, whatever she is told
        c[(np.abs(X - a) + np.abs(Y - b)) < 0.055] = S.madder
    out = R > 0.86
    c[out] = S.indigo * 0.75
    c[out & (rng.uniform(size=out.shape) < 0.10)] = S.cream * 1.1
    c[(R > 0.83) & (R < 0.90)] = V(0.55, 0.68, 0.66)
    edge = (np.abs(X) > 0.95) | (Y < 0.05)
    c[edge] = np.where(((np.arange(nx)[None] + np.arange(ny)[:, None]) // 2 % 2)[..., None] > 0, S.madder, S.cream)[edge]
    gx, gy = np.meshgrid(np.linspace(-ww / 2, ww / 2, nx + 1), y0 + np.arange(ny + 1) * s)
    import furniture as F
    top = ny - 4 + np.round(1.6 * np.sin(np.arange(nx) * 0.13 + 0.6) + 1.2 * (np.arange(nx) > nx * 0.55))
    p, col = F.cells(np.stack([gx, gy, np.full_like(gx, z + 0.065)], -1), c * rng.uniform(0.88, 1.08, c.shape[:2])[..., None], (0, 0, 1))
    keep = np.repeat((np.arange(ny)[:, None] < top[None]).ravel(), 1)
    n = nx * ny
    p.idx = p.idx[np.tile(keep, 2)]
    at.add(p, "cloth", col)
    for i in range(41):                               # the warp
        xx = -ww / 2 + ww * (i + 0.5) / 41
        at.add(box(0.004, h - 0.45, 0.004, grain=0).move(xx, (h + 0.2) / 2, z + 0.055), "rope", S.cream)
    at.add(rod((-w / 2, 1.42, z + 0.10), (w / 2, 1.44, z + 0.10), 0.02, 7), "wood", S.poplar)
    for i, q in enumerate((S.madder, S.indigo * 1.5, S.cream, S.ochre, S.celadon, S.sand)):
        xx = -0.6 + i * 0.235
        l = rng.uniform(0.12, 0.3)
        at.add(rod((xx, h - 0.16, z + 0.10), (xx, h - 0.16 - l, z + 0.13), 0.004, 3), "rope", q)
        at.add(sphere(0.055, 10, 7).move(xx, h - 0.2 - l, z + 0.13), "rope", q)
    comb = at.sub((0.55, 0, z + 0.09))
    comb.add(box(0.12, 0.05, 0.03, 0.006).move(0, y0 + 0.985, 0.01), "wood", S.old_wood)
    at.solid((0, h / 2, 0.14), (w + 0.2, h, 0.3))


def _clay_walls(r, hx, zb, zf, foot, top, holes, seed):
    """walls from within: smooth clay, white above, a red foot and a blue line. holes: (side, x, y0, w, h, depth, back) in the frame of whoever looks at that wall
    from inside, y0 above the floor; back: whether it is a niche"""
    zc, hz = (zb + zf) / 2, (zf - zb) / 2
    frames = {"back": (r.sub((0, 0, zb)), hx), "front": (r.sub((0, 0, zf), PI), hx), "left": (r.sub((-hx, 0, zc), PI / 2), hz), "right": (r.sub((hx, 0, zc), -PI / 2), hz)}

    def paint(p):
        c = weathered(S.lime * 1.08, seed, 0.07, S.pale, 0.3)(p)
        c[p[:, 1] < foot + 0.74] = S.indigo * 1.5
        c[p[:, 1] < foot + 0.70] = (S.clay * 0.95)
        return c * (1 + 0.05 * cloud(p, 2.2, seed + 2))[:, None]
    for side, (s, half) in frames.items():
        mine = [q[1:] for q in holes if q[0] == side]
        cut = [(x - w / 2, foot + y, x + w / 2, foot + y + h_) for x, y, w, h_, _, _ in mine]
        ys = (foot, foot + 0.70)
        for y0, y1 in ((foot, foot + 0.70), (foot + 0.70, foot + 0.74), (foot + 0.74, top)):
            part = [(a, max(b, y0), c, min(d, y1)) for a, b, c, d in cut if b < y1 - 1e-4 and d > y0 + 1e-4]
            col = [S.clay * 0.95, S.indigo * 1.5, S.lime * 1.05][0 if y0 == foot else 1 if y1 < foot + 1 else 2]
            s.add(panel_(( -half, half), (y0, y1), part), EARTH, weathered(col, seed, 0.06, S.pale, 0.25), wear=0.12)
        for (x, y, w, h_, deep, back), (x0, y0, x1, y1) in zip(mine, cut):
            c = S.lime * 1.0
            for a, b, n in (((x0, y0), (x1, y0), (0, 1, 0)), ((x0, y1), (x1, y1), (0, -1, 0)), ((x0, y0), (x0, y1), (1, 0, 0)), ((x1, y0), (x1, y1), (-1, 0, 0))):
                s.add(sheet([[(*a, 0), (*b, 0)], [(*a, -deep), (*b, -deep)]], n), EARTH, c, wear=0.05)
            if back:
                s.add(sheet([[(x0, y0, -deep), (x1, y0, -deep)], [(x0, y1, -deep), (x1, y1, -deep)]], (0, 0, 1)), EARTH, S.indigo * 1.35, wear=0.1)
    return frames


def panel_(xs, ys, holes):
    return ib.panel(xs, ys, holes, step=0.5, bare=range(len(holes)))


def _inner_window(s, x, y0, w, h, deep, rng, glow=0.42):
    """the same lattice window from within: paper with the day behind it, turned sticks before it"""
    s.add(sheet([[(x - w / 2, y0, -deep), (x + w / 2, y0, -deep)], [(x - w / 2, y0 + h, -deep), (x + w / 2, y0 + h, -deep)]], (0, 0, 1)), "paper", ib.K.paper, glow=glow, phase=rng.uniform())
    n, k = max(3, round(w / 0.13)), max(3, round(h / 0.13))
    for i in range(0, n + 1):
        s.add(rod((x - w / 2 + w * i / n, y0, 0.03 - deep), (x - w / 2 + w * i / n, y0 + h, 0.03 - deep), 0.012, 5), "wood", S.old_wood)
    for j in range(0, k + 1):
        s.add(rod((x - w / 2, y0 + h * j / k, 0.04 - deep), (x + w / 2, y0 + h * j / k, 0.04 - deep), 0.012, 5), "wood", S.old_wood)
    s.add(box(w + 0.16, 0.05, 0.16, 0.012).move(x, y0 - 0.02, 0.0), "wood", tone(rng, S.poplar))


def _oasis_things(r, rng, X, ZB, ZF, Y, TOP, frames, F, T, home):
    """Shasha's grandmother weaves what the child draws. X, ZB, ZF: the inner sides of the walls"""
    f = r.sub((0, Y, 0))
    # across from the door: the loom, and a plank to sit on
    l = r.sub((-1.42, Y, ZB))
    map_loom(l, rng)
    for k in (-1, 1):
        mud(l, worn(box(0.2, 0.32, 0.24, r=0.04), 0.012, 3, k + 4).move(k * 0.5, 0.15, 0.80), color=S.clay, wear=0.0)
    l.add(box(1.35, 0.05, 0.27, 0.015).move(0, 0.33, 0.80), "wood", S.old_wood)
    cushion(l, -0.05, 0.35, 0.80, (0.42, 0.07, 0.26), S.madder, 0.05, 3)
    l.solid((0, 0.18, 0.80), (1.35, 0.36, 0.27))
    r.mark("seat_1", (-1.47, Y + 0.41, ZB + 0.80), PI)
    r.mark("look_1", (-0.75, Y, ZB + 0.45), 0)
    T.wool_basket(l.sub((-0.98, 0, 0.62)), rng, 0.17, 0.16, (S.madder, S.indigo * 1.5, S.ochre, S.cream, S.celadon))
    # the raised bed at the back
    k = r.sub((1.68, Y, ZB))
    F.kang(k, rng, 2.3, 1.2, 0.42, S.earth, S.old_wood * 1.3, S.brick * 1.1, (S.indigo * 1.3, S.madder, S.ochre, S.cream), table=False)
    u, v = np.meshgrid(np.linspace(-0.5, 1.12, 9), np.linspace(0.08, 1.1, 7))
    rug(k, np.stack([u, 0.434 + 0.004 * np.sin(u * 7 + v * 5), v], -1).transpose(1, 0, 2), 1, wear=0.6, seed=4)
    F.pillow(k, 0.26, 0.11, 0.48, 0.95, 0.445, 0.56, S.cream, ends=S.madder)
    F.folded(k, rng, 0.55, 0.09, 0.8, -0.05, 0.44, 0.60, S.indigo * 1.4, 3, 0.05)
    T.cat(k.sub((-0.28, 0.44, 1.0), 0.5), rng, "ginger", 0.9)
    # hanks of dyed wool on a rod between the loom and the bed
    y = Y + 1.78
    r.add(rod((-0.42, y, ZB + 0.09), (0.62, y + 0.01, ZB + 0.09), 0.018, 6), "wood", S.poplar)
    for i, c in enumerate((S.madder, S.ochre, S.indigo * 1.4, S.celadon, S.cream, S.madder * 1.3)):
        x, d = -0.32 + i * 0.17, rng.uniform(0.34, 0.46)
        for q in (-0.02, 0.0, 0.02):
            r.add(tube([(x + q * 0.8 + np.sin(a) * (0.022 + 0.018 * (np.cos(a) < 0)), y - d / 2 + np.cos(a) * d / 2, ZB + 0.09 + q) for a in np.linspace(0, TAU, 13)[:-1]], 0.013, 5, closed=True), "rope", tone(rng, c, 0.12))
    r.mark("bed_1", (2.05, Y + 0.47, ZB + 0.56), -PI / 2)
    T.shoes(k.sub((0.55, 0, 1.38), PI + 0.2), rng, ("small", "cloth"), colors=(S.madder, S.soot, S.indigo))
    # the hearth on the left wall
    s = r.sub((-X, Y, -0.62), PI / 2)
    F.cook_stove(s, rng, 1.12, 0.66, 0.6, S.earth, S.brick, TOP - Y - 0.05, "hood")
    T.pans(r.sub((-X + 0.02, Y + 1.62, 0.42), PI / 2), rng, 0.62, ("pan", "ladle", "sieve"), S.old_wood)
    # the water jar in the corner by the door
    j = r.sub((-2.42, Y, 0.92))
    mud(j, worn(box(0.7, 0.16, 0.66, r=0.05), 0.012, 3, 8).move(0, 0.06, 0.05), color=S.clay, wear=0.0)
    jar(j.sub((0, 0.13, 0.05)), 0.27, 0.62, S.brick)
    j.add(lathe([(0.0, 0.0), (0.05, 0.005), (0.07, 0.05), (0.065, 0.05), (0, 0.012)], 12, 0.7).move(0.10, 0.80, 0.10), "paint", S.apricot, wear=0.5)
    j.solid((0, 0.4, 0.05), (0.62, 0.8, 0.6))
    r.mark("look_3", (-2.3, Y, 0.75), 0)
    # under the big window: tea, and the tray of sand she practises in
    flat_rug(r, 1.45, 0.12, 1.55, 2.3, Y + 0.012, PI / 2 + 0.05, kind=0, seed=6, wear=0.65, wave=0.004)
    t = r.sub((1.50, Y + 0.02, 0.42), 0.06)
    F.low_table(t, rng, 1.0, 0.62, 0.29, S.old_wood)
    tr = t.sub((-0.16, 0.29, 0.02), -0.08)
    tr.add(box(0.56, 0.016, 0.42).move(0, 0.008, 0), "wood", S.poplar)
    for a, b, w, d in ((0, 0.205, 0.56, 0.016), (0, -0.205, 0.56, 0.016), (0.275, 0, 0.016, 0.42), (-0.275, 0, 0.016, 0.42)):
        tr.add(box(w, 0.05, d, 0.004).move(a, 0.025, b), "wood", S.poplar)
    u, v = np.meshgrid(np.linspace(-0.265, 0.265, 40), np.linspace(-0.195, 0.195, 30))
    groove = np.abs(u + 0.03 - 0.06 * np.sin(v * 17)) < 0.013
    hill = np.abs(np.hypot(u - 0.13, v + 0.04) - np.array([0.04, 0.075, 0.105])[:, None, None]).min(0) < 0.007
    yy = 0.034 - 0.011 * (groove | hill) + 0.002 * np.sin(u * 40)
    tr.add(sheet(np.stack([u, yy, v], -1), (0, 1, 0)), EARTH, S.sand * 1.02 * np.where(groove | hill, 0.62, 1.0).reshape(-1, 1))
    tr.add(rod((0.02, 0.045, 0.08), (0.24, 0.062, 0.15), 0.006, 6), "wood", S.twig)
    teapot(t, 0.33, 0.29, -0.12, 0.8)
    cup(t, 0.36, 0.29, 0.10)
    cup(t, 0.22, 0.29, 0.23)
    r.mark("look_4", (1.38, Y, 0.40), 0)
    for x, z, c, a in ((0.62, 0.35, S.ochre, 0.1), (2.45, 0.30, S.madder, -0.1)):
        cushion(r, x, Y + 0.02, z, (0.46, 0.13, 0.46), c, a, int(x))
    # the door post on which two people are measured
    p = r.sub((-0.40, Y, ZF), PI)
    p.add(box(0.13, 1.86, 0.06, 0.012).move(0, 0.93, 0.03), "wood", S.poplar)
    for i, y in enumerate((0.62, 0.71, 0.78, 0.87, 0.93, 1.02)):
        p.add(box(0.055, 0.010, 0.012, grain=0).move(-0.032, y, 0.058), "wood", S.soot)
        p.add(box(0.02, 0.012, 0.014, grain=0).move(-0.052, y + 0.018, 0.060), "cloth", S.indigo * 2)
    for i, y in enumerate((1.46, 1.43, 1.41, 1.37, 1.36, 1.33)):
        p.add(box(0.055, 0.010, 0.012, grain=0).move(0.032, y, 0.058), "wood", S.soot)
        p.add(box(0.02, 0.012, 0.014, grain=0).move(0.052, y + 0.018, 0.060), "cloth", S.madder)
    r.mark("look_2", (-0.40, Y, ZF - 0.25), PI)
    T.pegs(r.sub((0.36, Y + 1.62, ZF - 0.01), PI), rng, ("cape", "bag"), 0.46, S.old_wood, (S.faded, S.madder, S.ochre))
    T.shoes(r.sub((0.25, Y, ZF - 0.25), PI - 0.1), rng, ("sandals",), colors=(S.twig, S.madder, S.twig))
    # the lute between the side windows
    g = r.sub((X - 0.005, Y + 0.72, -0.40), -PI / 2)
    lute(g, rng)
    g.add(rod((0, 1.03, 0.0), (0, 1.05, 0.10), 0.012, 6), "wood", S.poplar)
    r.mark("play_n_pluck", (X - 0.35, Y, -0.40), -PI / 2)
    chest = r.sub((X - 0.01, Y, -1.12), -PI / 2)
    F.chest(chest, rng, 0.66, 0.42, 0.42, S.faded * 0.8, S.bronze)
    T.oil_lamp(chest.sub((0.12, 0.46, 0.2)), rng, S.bronze)
    # niches over the bed
    n = frames["back"][0]
    T.bowls(n.sub((0.98, Y + 1.04, -0.12)), rng, 4, 0.07, S.cream, S.indigo, False)
    teapot(n, 1.70, Y + 1.04, -0.13, 0.75)
    T.plate(n.sub((2.42, Y + 1.04, -0.11)), rng, "fruit", 0.11, S.cream, S.madder)
    T.spice_jars(frames["left"][0].sub((-1.20 + 0.0, Y + 1.0, -0.1)), rng, 3, 0.12, "茶米山", S.clay)
    # from the beams: what keeps
    for i, (x, z, what) in enumerate(((-2.35, -1.45, "garlic"), (-1.9, 0.55, "chillies"), (0.35, -0.95, "herbs"), (0.75, -0.95, "herbs"), (2.55, 1.05, "corn"))):
        q = r.sub((x, TOP - 0.14, z), i)
        q.add(rod((0, -0.01, 0.006), (0, 0.15, 0.006), 0.004, 4), "rope", C.cord)
        getattr(T, what)(q, rng)
    lamp_globe(r, 0.0, TOP - 0.12, -0.55, 0.13, 1.2, 0.42, 6.0)
    home.daylight(r, (1.5, Y + 1.25, ZF - 0.55), 1.3, 5.5)
    home.daylight(r, (-1.15, Y + 1.3, ZF - 0.5), 0.9, 5.0)


def oasis_house():
    """a house of rammed earth: one room with a loom, a stair to the flat roof where fruit dries, a hut of pierced brick for the grapes, a veranda with a vine"""
    import furniture as F
    import home
    import trifles as T
    H = home.Home("oasis_house", 26)
    m, rng, h, r = H.m, H.rng, H.h, H.r
    T_, X, ZB, ZF, DX = 3.05, 3.3, -3.45, 1.9, -1.15
    U0, U1, V0, V1, UT = -0.35, 3.05, -3.05, 0.35, 5.36
    WALL, Y, DW, DH = 0.45, 0.22, 1.0, 1.96            # how thick, the height of the floor, the doorway
    IX, IB, IF, CEIL = X - WALL, ZB + WALL, ZF - WALL, 2.86

    def f(P):
        x, y, z = P.T
        n = cloud(P, 0.55, 3)
        lean = 0.055 * np.clip(y, -1, 4) + 0.10 * np.exp(-((y - 0.25) / 0.3) ** 2) * np.clip(0.3 + n, -0.2, 1)
        d = cube(P, (0, 0.9, (ZB + ZF) / 2), (X, 2.75, (ZF - ZB) / 2), 0.16) + lean
        rim = 0.10 * cloud(P * [1, 0, 1], 1.1, 5)
        d = np.maximum(d, y - T_ - 0.52 - rim)
        d = np.maximum(d, -cube(P, (0, T_ + 1.0, (ZB + ZF) / 2), (X - 0.42, 1.0, (ZF - ZB) / 2 - 0.42), 0.08))
        d = np.maximum(d, -cube(P, (-X, T_ + 1.0, -1.75), (0.8, 1.0, 0.52), 0.05))      # where the stair comes up
        d = np.maximum(d, -cube(P, (DX, Y + DH / 2 - 0.02, ZF - 0.1), (DW / 2 + 0.06, DH / 2 + 0.06, 0.75)))
        for cx, cy, a, b, zz in ((1.55, 1.42, 0.52, 0.52, ZF), (-2.45, 1.46, 0.24, 0.26, ZF)):
            d = np.maximum(d, -cube(P, (cx, cy, zz), (a, b, 0.26)))
        for cx, cy, cz in ((X, 1.75, 0.6), (X, 1.75, -1.4)):
            d = np.maximum(d, -cube(P, (cx, cy, cz), (0.26, 0.38, 0.32)))
        ramp_ = np.interp(z, [-2.3, -1.35, 2.45, 2.75], [T_, T_, 0.12, -0.1])
        body = np.maximum(np.maximum(np.abs(x + X + 0.40) - 0.62, -2.45 - z), np.maximum((y - ramp_ + 0.16) * 0.8, z - 2.62))
        curb = np.maximum(np.maximum(np.abs(x + X + 1.05) - 0.13, -2.45 - z), np.maximum((y - ramp_ - 0.26) * 0.8, z - 2.70))
        d = np.minimum(d, soft(body + lean * 0.5, curb, 0.08))
        for cx, cz in ((U0, V0), (U1, V0), (U0, V1), (U1, V1)):                         # the corner piers of the drying room
            d = np.minimum(d, cube(P, (cx, (T_ + UT) / 2, cz), (0.19, (UT - T_) / 2 + 0.1, 0.19), 0.06))
        return d - 0.045 * n - 0.018 * cloud(P, 2.4, 8)
    shell = surface(f, (-4.9, -1.75, -3.9), (3.8, UT + 0.4, 3.0), 0.205)
    mid = shell.pos[shell.idx].mean(1)                 # what the hole of the door shows of its heart is for the room to draw
    shell.idx = shell.idx[~((np.abs(mid[:, 0] - DX) < 0.9) & (mid[:, 1] > Y - 0.35) & (mid[:, 1] < 2.6) & (mid[:, 2] > 0.8) & (mid[:, 2] < IF + 0.02))]
    mud(h, shell, color=weathered(S.earth, 4, 0.13, S.lime, 0.5), wear=0.30)
    home.hollow(h.sub((0, 0, (ZB + ZF) / 2)), X - 0.05, (ZF - ZB) / 2 - 0.05, DEEP, T_, [("front", DX, DW + 0.02, Y + DH - DEEP)], WALL - 0.05)
    h.solid((0, (DEEP + Y) / 2, (ZB + ZF) / 2), (2 * X - 0.15, Y - DEEP, ZF - ZB - 0.1))
    h.solid((0, T_ - 0.095, (ZB + ZF) / 2), (2 * X - 0.1, 0.19, ZF - ZB - 0.1))
    for c, s in (((0, T_ + 0.25, ZF - 0.25), (2 * X - 0.2, 0.55, 0.36)), ((0, T_ + 0.25, ZB + 0.25), (2 * X - 0.2, 0.55, 0.36)), ((X - 0.25, T_ + 0.25, (ZB + ZF) / 2), (0.36, 0.55, ZF - ZB - 0.3)),
                 ((-X + 0.25, T_ + 0.25, 0.35), (0.36, 0.55, 3.0)), ((-X + 0.25, T_ + 0.25, -2.85), (0.36, 0.55, 1.0))):
        h.solid(c, s)
    # poplar beams come through the front and the back
    xs = [-2.9 + i * 0.725 + rng.uniform(-0.05, 0.05) for i in range(9)]
    for x in xs:
        for z, k in ((ZF, 1), (ZB, -1)):
            h.add(rod((x, T_ - 0.22, z - k * 0.4), (x, T_ - 0.24, z + k * rng.uniform(0.16, 0.30)), 0.062, 9, 0.055), "wood", tone(rng, S.poplar, 0.15))
    # the drying room: brick between the piers, beams, a roof of earth over reeds
    GATE = 0.98                                        # of its front, on the left, is the way in
    for (x, z), yaw, w in (((U0 + 0.18, V1), 0, U1 - U0 - 0.36), ((U1, V1 - 0.18), PI / 2, V1 - V0 - 0.36), ((U1 - 0.18, V0), PI, U1 - U0 - 0.36), ((U0, V0 + 0.18), -PI / 2, V1 - V0 - 0.36)):
        s = h.sub((x, T_, z), yaw)
        if yaw == 0:
            lattice_bricks(s.sub((GATE, 0.02, 0)), w - GATE, UT - T_ - 0.3, rng)
            s.add(box(GATE + 0.2, 0.10, 0.22, 0.013).move(GATE / 2, 1.98, 0), "wood", S.poplar)
            s.add(box(0.09, 1.96, 0.2, 0.013).move(GATE, 0.98, 0), "wood", S.poplar)
            s.solid(((GATE + w) / 2, (UT - T_) / 2, 0), (w - GATE + 0.1, UT - T_, 0.24))
            # its curtain, tied to the post by the day
            u, v = np.meshgrid(np.linspace(0, 1, 13), np.linspace(0, 1, 9))
            wide = 0.34 - 0.20 * np.exp(-((v - 0.55) / 0.2) ** 2)
            q = np.stack([GATE - 0.02 - u * wide, 1.93 - 1.75 * v, 0.13 + 0.03 * np.sin(u * 4 * TAU)], -1)
            for p in (sheet(q, (0, 0, 1)), sheet(q, (0, 0, -1))):
                s.add(p, "cloth", S.indigo * 1.4, sway=np.repeat(np.clip(np.linspace(-0.5, 0.4, 9), 0.02, 1), 13))
            s.add(tube([(GATE - 0.09 + np.cos(a) * 0.09, 0.98, 0.13 + np.sin(a) * 0.05) for a in np.linspace(0, TAU, 11)[:-1]], 0.012, 4, closed=True), "rope", S.cream)
        else:
            lattice_bricks(s.sub((0, 0.02, 0)), w, UT - T_ - 0.3, rng)
            s.solid((w / 2, (UT - T_) / 2, 0), (w + 0.3, UT - T_, 0.24))
    h.solid(((U0 + U1) / 2, UT, (V0 + V1) / 2), (U1 - U0 + 0.5, 0.2, V1 - V0 + 0.4))
    h.solid((U0 + 0.05, (T_ + UT) / 2, V1), (0.3, UT - T_, 0.3))
    n = 8
    for i in range(n):
        z = V0 + 0.1 + i * (V1 - V0 - 0.2) / (n - 1)
        h.add(rod((U0 - 0.45 - rng.uniform(0, 0.12), UT - 0.17, z), (U1 + 0.42 + rng.uniform(0, 0.12), UT - 0.15, z), 0.055, 8), "wood", tone(rng, S.poplar, 0.15))
        for k in range(4):
            low = 0.05 + 0.12 * ((i + k) % 3)
            if 0 < k < 3 and i > 2:                     # where one walks, and where one looks from
                continue
            x = U0 + 0.55 + k * 0.78 + rng.uniform(-0.1, 0.1)
            r.add(rod((x, UT - 0.2, z), (x, UT - 0.24 - low, z), 0.004, 3), "rope", C.cord)
            c = (S.pepper * 1.1, S.indigo * 1.0, hexcol(0x8C8E50))[(i * 2 + k) % 3]
            r.add(rod((x, UT - 0.24 - low, z), (x, UT - 0.50 - low, z), 0.005, 4), "bark", S.twig)
            for q in range(26):
                t = q / 26
                if (i + k) % 3 == 2 and t > 0.3:            # as high as a child can reach
                    b = q * 2.4
                    r.add(rod((x, UT - 0.24 - low - t * 0.25, z), (x + np.cos(b) * 0.05, UT - 0.26 - low - t * 0.25, z + np.sin(b) * 0.05), 0.003, 3), "bark", S.twig)
                    continue
                a, b = q * 2.4, 0.085 * (1 - t) ** 0.6 * rng.uniform(0.75, 1.1)
                r.add(icosphere(0).scale(0.021 * rng.uniform(0.85, 1.1)).move(x + np.cos(a) * b, UT - 0.24 - low - t * 0.27, z + np.sin(a) * b), "paint", tone(rng, c, 0.25), wear=0.7)
    h.add(box(U1 - U0 + 0.66, 0.05, V1 - V0 + 0.56).move((U0 + U1) / 2, UT - 0.085, (V0 + V1) / 2), "rope", REED)
    mud(h, worn(box(U1 - U0 + 0.56, 0.17, V1 - V0 + 0.46, r=0.06, seg=2, div=(8, 1, 7)), 0.05, 1.3, 9).move((U0 + U1) / 2, UT + 0.02, (V0 + V1) / 2), seed=9)
    # the stair along the left side, solid earth, a pole for the hand
    n, z0, z1 = 11, 2.45, -1.35
    for i in range(n):
        y, z = T_ * (i + 1) / n, z0 + (z1 - z0) * i / n
        depth = (z0 - z1) / n
        mud(h, worn(box(1.00, 0.55, depth + 0.08, r=0.03), 0.018, 1.7, 160 + i).move(-X - 0.45, y - 0.275, z - depth / 2), color=tone(rng, S.lime * 0.9, 0.08), wear=0.0)
    mud(h, worn(box(1.10, 0.3, 1.0, r=0.03), 0.02, 1.5, 173).move(-X - 0.42, T_ - 0.15, z1 - 0.47), color=S.lime * 0.9, wear=0.0)
    h.hull([(-X - 0.5 + a, y, z) for a in (-0.51, 0.55) for y, z in ((-1, z0 + 0.25), (0.0, z0 + 0.25), (T_, z1 + 0.05), (T_, z1 - 0.94), (-1, z1 - 0.94))])
    for z, y in ((2.3, 0.35), (0.6, 1.72), (-1.15, T_ + 0.1), (-2.25, T_ + 0.1)):
        pole(h, (-X - 1.05, y - 0.1, z), (-X - 1.06, y + 0.80, z), 0.032, z)
    pole(h, (-X - 1.05, 1.18, 2.42), (-X - 1.05, T_ + 0.92, -1.2), 0.030, 2)
    pole(h, (-X - 1.05, T_ + 0.90, -1.1), (-X - 1.05, T_ + 0.88, -2.4), 0.030, 1)
    h.hull([(-X - 1.05 + a, y + b, z) for a in (-0.08, 0.08) for b in (-0.3, 0.9) for y, z in ((0.1, 2.6), (T_, -1.35))])
    h.solid((-X - 1.05, T_ + 0.45, -1.9), (0.16, 0.9, 1.1))
    h.solid((-X - 0.5, T_ + 0.45, -2.42), (1.1, 0.9, 0.12))
    pole(h, (-X - 0.08, T_ + 0.0, -2.38), (-X - 0.08, T_ + 0.92, -2.38), 0.032, 4)
    pole(h, (-X - 1.08, T_ + 0.86, -2.38), (-X - 0.02, T_ + 0.86, -2.38), 0.030, 6)
    # the door, carved, once blue: two leaves in the thickness of the wall
    s = h.sub((0, 0, ZF - 0.04))
    home.way_in(s, DX, DW, DH, rng, Y, S.poplar, WALL - 0.02)
    s.add(box(DW + 0.34, 0.16, 0.30, 0.015).move(DX, Y + DH + 0.08, -0.06), "wood", S.poplar)
    s.add(box(DW + 0.24, 0.12, 0.42, 0.02).move(DX, Y - 0.07, 0.05), "wood", S.old_wood)
    for k, tag in ((-1, ""), (1, "_b")):
        l = H.leaf(s.sub((DX + k * (DW / 2 - 0.02), Y + 0.025, -0.13)), tag, opens=-k * 1.5)
        w = DW / 2 - 0.025
        l.add(box(w, DH - 0.05, 0.05, 0.010).move(-k * w / 2, DH / 2 - 0.02, 0), "wood", tone(rng, S.faded * 0.75, 0.1))
        for z in (-1, 1):
            for y, t in ((0.36, 0.52), (0.98, 0.46), (1.56, 0.44)):
                l.add(box(w * 0.68, t, 0.022, 0.010).move(-k * w / 2, y, z * 0.030), "wood", tone(rng, S.faded * 0.95, 0.1))
            l.add(tube([V(-k * (w - 0.10) + np.cos(a) * 0.045, 0.98 + np.sin(a) * 0.045, z * 0.056) for a in np.linspace(0, TAU, 10)[:-1]], 0.009, 5, closed=True), "metal", S.bronze, wear=0.5)
    lattice_window(s, 1.55, 0.92, 0.98, 1.0, rng, 0.9)
    lattice_window(s, -2.45, 1.22, 0.44, 0.48, rng, 0.3)
    for z in (0.6, -1.4):
        lattice_window(h.sub((X - 0.06, 0, z), PI / 2), 0, 1.40, 0.56, 0.68, rng, 0.6 if z > 0 else 0.0)
    # the veranda: a clay step to sit on, posts, a mat of reeds, the vine
    FL, ZV = 0.34, 4.05
    step = lambda x0, x1, z0, z1, y, sd: (mud(h, worn(box(x1 - x0, y + 0.9, z1 - z0, r=0.06, div=(5, 1, 3)), 0.03, 1.3, sd).move((x0 + x1) / 2, (y - 0.9) / 2, (z0 + z1) / 2), seed=sd, wear=0.25, color=weathered(S.earth, sd, 0.1, S.lime, 0.6)),
                                          h.solid(((x0 + x1) / 2, (y - 0.9) / 2, (z0 + z1) / 2), (x1 - x0, y + 0.9, z1 - z0)))
    step(-0.25, 3.35, 1.7, ZV, FL, 180)
    step(-2.05, -0.30, 1.7, 2.65, 0.16, 181)
    for x in (-0.05, 1.6, 3.2):
        carved_post(h, x, ZV - 0.18, FL, 2.62, rng)
    h.add(timber([(-0.6, 2.70, ZV - 0.18), (1.5, 2.67, ZV - 0.18), (3.7, 2.71, ZV - 0.18)], 0.15, 0.16, 0.015), "wood", S.poplar)
    for i in range(9):
        x = -0.45 + i * 0.5 + rng.uniform(-0.04, 0.04)
        h.add(rod((x, 2.92, ZF - 0.1), (x + rng.uniform(-0.05, 0.05), 2.80, ZV + rng.uniform(0.15, 0.35)), 0.04, 7), "wood", tone(rng, S.poplar, 0.15))
    u, v = np.meshgrid(np.linspace(-0.62, 3.72, 14), np.linspace(ZF - 0.02, ZV + 0.12, 8))
    P = np.stack([u, 2.97 - 0.055 * (v - ZF) + 0.03 * np.sin(u * 5) + 0.02 * np.sin(v * 7 + u), v], -1)
    for q, d in ((P, 1), (P - V(0, 0.035, 0), -1)):
        h.add(sheet(q, (0, d, 0)), "rope", REED)
    h.solid((1.55, 2.90, (ZF + ZV) / 2), (4.3, 0.14, ZV - ZF + 0.2))
    vine(h, [(3.62, 0, ZV + 0.05), (3.50, 1.5, ZV + 0.02), (3.4, 2.75, ZV + 0.05), (2.4, 3.04, ZV - 0.3), (1.2, 3.05, ZV - 0.6), (0.1, 3.03, ZV - 0.3)], rng, 150, 0.42, 10)
    flat_rug(h, 1.75, 2.95, 1.35, 2.4, FL + 0.015, PI / 2, kind=0, seed=6, wear=0.6)
    bolster(h, (0.85, FL + 0.15, 2.18), (2.15, FL + 0.15, 2.16), 0.13, S.madder)
    t = low_table(h.sub((0, FL, 0)), 1.75, 2.95, 0.7, 0.5, 0.24)
    teapot(t, -0.1, 0.24, 0, 0.9)
    cup(t, 0.12, 0.24, 0.1)
    cup(t, 0.2, 0.24, -0.06)
    lamp_globe(h, 0.72, 2.78, 3.1, 0.12, 1.0, 0.42)
    # on the roof: fruit, melons, a carpet airing over the edge, a ladder further up, the chimney
    heap(h, -1.9, T_ + 0.02, 0.75, 0.62, 0.55, 42, 0.055, (S.apricot, S.apricot * 1.15, S.apricot * 0.8), rng, 0.6)
    heap(h, -1.45, T_ + 0.02, -2.55, 0.52, 0.42, 36, 0.05, (S.pepper * 1.4, S.pepper), rng, 0.6)
    heap(h, 2.3, T_ + 0.02, 0.86, 0.5, 0.30, 30, 0.045, (S.date * 1.6, S.date), rng, 0.6)
    for i in range(5):
        h.add(sphere(0.13, 12, 8).scale(1.35, 1, 1).rot_y(rng.uniform(-0.3, 0.3)).move(1.35 + 0.30 * i, T_ + 0.13, 1.32 + rng.uniform(-0.04, 0.04)), "paint", tone(rng, S.melon if i % 2 else S.ochre, 0.15), wear=0.6)
    u, v = np.meshgrid(np.linspace(-2.75, -1.75, 9), np.linspace(0, 1, 15))
    y = np.interp(v, [0, 0.22, 0.30, 0.36, 1], [T_ + 0.24, T_ + 0.60, T_ + 0.63, T_ + 0.58, T_ - 0.92])
    z = np.interp(v, [0, 0.22, 0.30, 0.36, 1], [ZF - 0.53, ZF - 0.44, ZF - 0.22, ZF - 0.02, ZF + 0.12])
    rug(h, np.stack([u + 0.02 * np.sin(v * 9), y, z + 0.015 * np.sin(u * 8)], -1)[::-1], 2, wear=0.55, seed=8)
    ladder(h, (1.5, T_, 1.02), (1.5, UT + 0.35, 0.52))
    mud(h, worn(box(0.44, 0.85, 0.44, r=0.06, seg=2, div=(2, 3, 2)), 0.03, 1.9, 12).move(-2.62, T_ + 0.40, -0.62), seed=11, wear=0.1)
    h.add(box(0.26, 0.02, 0.26, grain=0).move(-2.62, T_ + 0.835, -0.62), "stone", S.soot * 0.6)
    h.solid((-2.62, T_ + 0.4, -0.62), (0.42, 0.85, 0.42))
    # by the wall: the bread oven, wood, jars
    o = h.sub((-2.75, 0, 2.95))
    mud(o, worn(lathe([(0, -0.3), (0.56, -0.3), (0.58, 0.25), (0.50, 0.62), (0.36, 0.80), (0.25, 0.83), (0.22, 0.78), (0.24, 0.6), (0, 0.55)], 24, 0.8), 0.03, 1.8, 4), color=weathered(S.clay, 3), wear=0.0)
    o.add(lathe([(0, 0.56), (0.24, 0.60), (0.235, 0.72)], 16, 0.8), "stone", S.soot * 0.6)
    o.post((0, 0, 0), 0.55, 0.8)
    o.add(lathe([(0, 0), (0.15, 0.0), (0.17, 0.02), (0.15, 0.035), (0.10, 0.028), (0, 0.03)], 16, 1).rot_z(0.08).move(-0.02, 0.84, 0.1), "paint", S.apricot * 1.1, wear=0.9)
    jar(h.sub((-0.48, 0.16, 2.42)), 0.15, 0.36, S.clay)
    jar(h.sub((3.75, 0, 2.6)), 0.24, 0.58, S.brick)
    basket(h.sub((-1.92, 0.16, 2.15)), 0.14, 0.16, rng, S.apricot)
    for i in range(14):
        k = i % 5
        h.add(rod((3.42 + 0.075 * k, 0.05 + 0.085 * (i // 5), -0.9 + rng.uniform(-0.1, 0.1)), (3.42 + 0.075 * k, 0.05 + 0.085 * (i // 5), 0.15 + rng.uniform(-0.1, 0.1)), 0.036, 6), "wood", tone(rng, S.twig, 0.25))
    ib.broom(h.sub((-0.42, 0.16, ZF + 0.22), 0.4), -0.10)

    # ---- the room
    holes = [("front", -DX, 0.0, DW + 0.08, DH + 0.02, WALL, False), ("front", -1.55, 0.92 - Y, 0.98, 1.0, 0.30, False), ("front", 2.45, 1.22 - Y, 0.44, 0.48, 0.30, False),
             ("right", 0.6 - (IB + IF) / 2, 1.40 - Y, 0.56, 0.68, 0.24, False), ("right", -1.4 - (IB + IF) / 2, 1.40 - Y, 0.56, 0.68, 0.24, False),
             ("left", -1.20, 1.0, 0.5, 0.42, 0.22, True)] + [("back", x, 1.04, 0.5, 0.46, 0.24, True) for x in (0.98, 1.70, 2.42)]
    frames = _clay_walls(r, IX, IB, IF, Y, CEIL, holes, 21)
    for side, x, y, w, hh, deep, back in holes[1:5]:
        _inner_window(frames[side][0], x, Y + y, w, hh, deep, rng)
    u, v = np.meshgrid(np.linspace(-IX, IX, 15), np.linspace(IB, IF, 12))
    r.add(sheet(np.stack([u, Y + 0.004 + 0.005 * np.sin(u * 2.7) * np.sin(v * 3.1), v], -1), (0, 1, 0)), EARTH, weathered(S.clay * 1.05, 31, 0.10, S.earth, 0.5), wear=0.25)
    r.add(sheet([[(DX - 0.6, Y + 0.003, IF - 0.01), (DX + 0.6, Y + 0.003, IF - 0.01)], [(DX - 0.6, Y + 0.003, ZF - 0.1), (DX + 0.6, Y + 0.003, ZF - 0.1)]], (0, 1, 0)), EARTH, S.clay)
    for x in xs:
        r.add(rod((x, CEIL - 0.06, IB - 0.03), (x, CEIL - 0.07, IF + 0.03), 0.068, 9), "wood", tone(rng, S.poplar * 0.9, 0.15))
    u, v = np.meshgrid(np.linspace(-IX, IX, 25), np.linspace(IB, IF, 5))
    r.add(sheet(np.stack([u, CEIL - 0.002 + 0 * u, v], -1), (0, -1, 0)), "rope", REED * 0.9)
    _oasis_things(r, rng, IX, IB, IF, Y, CEIL, frames, F, T, home)
    r.mark("look_5", ((U0 + U1) / 2 - 0.35, T_, (V0 + V1) / 2 + 0.2), 0)
    heap(r, U1 - 0.75, T_ + 0.02, V0 + 0.8, 0.5, 0.45, 60, 0.018, (S.date * 1.5, S.indigo * 0.8, S.pepper), rng, 0.7)
    basket(r.sub((U0 + 0.5, T_, V0 + 0.6)), 0.24, 0.26, rng, S.pepper)
    F.stool(r.sub((U0 + 0.55, T_, V0 + 1.6)), rng, color=S.old_wood)
    home.daylight(r, ((U0 + U1) / 2, T_ + 1.2, (V0 + V1) / 2 + 0.6), 0.9, 4.5)
    r.m.inside(r.point((0, Y - 0.2, (IB + IF) / 2)), (2 * IX + 0.1, CEIL - Y + 0.2, IF - IB + 0.1))
    r.m.inside(r.point(((U0 + U1) / 2, T_ - 0.1, (V0 + V1) / 2)), (U1 - U0 - 0.25, UT - T_, V1 - V0 - 0.25))
    h.mark("door", (DX, 0.16, 2.35), 0)
    h.mark("roof", (-1.0, T_ + 0.02, 0.0), 0)
    h.mark("seat", (2.35, FL + 0.06, 3.35), 0)
    H.save(rays=32, far=5.0)


# ---------------------------------------------------------------- the glass-blower


GLASS = [hexcol(c) for c in (0x3E6FA8, 0xD79A3E, 0x6FB49A, 0xB5605E, 0x9DB8C8, 0x7E9A4A)]
SHAPES = {
    "bottle": [(0, 0), (0.07, 0), (0.085, 0.02), (0.088, 0.13), (0.07, 0.17), (0.025, 0.20), (0.022, 0.28), (0.032, 0.29), (0.032, 0.30), (0.018, 0.30)],
    "flask": [(0, 0), (0.045, 0), (0.09, 0.05), (0.10, 0.10), (0.08, 0.155), (0.025, 0.19), (0.018, 0.33), (0.035, 0.35)],
    "vase": [(0, 0), (0.05, 0), (0.035, 0.03), (0.075, 0.10), (0.08, 0.17), (0.045, 0.24), (0.06, 0.29), (0.085, 0.31)],
    "bowl": [(0, 0), (0.045, 0), (0.045, 0.015), (0.09, 0.05), (0.115, 0.10), (0.12, 0.13)],
}


def blown(at, x, y, z, shape, color, s=1.0, seed=0):
    """a piece of glass, never quite round"""
    p = lathe([(r * s, h * s) for r, h in SHAPES[shape]], 16, 1.2)
    p.bend(lambda q: q + np.stack([0.06 * s * np.sin(q[:, 1] / s * 6 + seed) * q[:, 1], 0 * q[:, 1], 0.05 * s * np.cos(q[:, 1] / s * 5 + seed * 2) * q[:, 1]], 1))
    at.add(p.move(x, y, z), "glass", color, wear=0.45)


def globe(at, x, y, z, r, color, inside=None):
    """a glass ball; inside: the colour of the little heap of sand in it"""
    at.add(sphere(r, 18, 12).move(x, y, z), "glass", color, wear=0.35)
    at.add(lathe([(r * 0.10, r * 0.97), (r * 0.16, r * 1.02), (r * 0.10, r * 1.12), (0, r * 1.13)], 10, 0.8).move(x, y, z), "metal", S.bronze, wear=0.4)
    if inside is not None:
        prof = [(r * 0.93 * np.cos(a), r * 0.93 * np.sin(a)) for a in np.linspace(-PI / 2, -0.52, 6)]
        at.add(lathe([*prof, (r * 0.35, -r * 0.16), (0, r * 0.02)], 16, 0.7).move(x, y, z), "plaster", inside)


def glass_rack():
    """what the glass-blower has made: three shelves of bottles, and globes hung in a row, two of them with a world begun inside"""
    m, rng, h = build("glass_rack", 27)
    W, D, H = 1.9, 0.46, 1.72
    for sx in (-1, 1):
        for sz in (-1, 1):
            h.add(timber([(sx * W / 2, -0.1, sz * D / 2), (sx * W / 2, H if sz > 0 else H + 0.12, sz * D / 2 * 0.86)], 0.065, 0.065, 0.01, (0, 0, 1)), "wood", tone(rng, S.poplar, 0.1))
        h.add(rod((sx * W / 2, 0.15, -D / 2), (sx * W / 2, 1.2, D / 2 - 0.02), 0.017, 6), "wood", S.twig)
    h.add(timber([(-W / 2 - 0.16, H + 0.02, D / 2 - 0.03), (0, H - 0.01, D / 2 - 0.03), (W / 2 + 0.16, H + 0.02, D / 2 - 0.03)], 0.06, 0.075, 0.01), "wood", S.poplar)
    h.add(rod((-W / 2, 0.12, -D / 2), (W / 2, 1.4, -D / 2), 0.017, 6), "wood", S.twig)
    kinds = list(SHAPES)
    for j, y in enumerate((0.30, 0.76, 1.20)):
        for k in (-1, 0, 1):
            h.add(box(W + 0.05, 0.028, 0.142, 0.0).move(0, y - 0.014 + 0.002 * k, k * 0.148), "wood", tone(rng, S.poplar, 0.12))
        for sx in (-1, 1):
            h.add(box(0.05, 0.05, D).move(sx * (W / 2 - 0.05), y - 0.055, 0), "wood", S.old_wood)
        if j < 2:
            x = -W / 2 + 0.16
            while x < W / 2 - 0.12:
                c = GLASS[int(rng.integers(len(GLASS)))]
                blown(h, x, y, rng.uniform(-0.08, 0.10), kinds[int(rng.integers(4))], c, rng.uniform(0.85, 1.12), rng.uniform(0, 6))
                x += rng.uniform(0.20, 0.27)
        else:
            for i in range(26):                    # straw, so that nothing rolls
                a = V(rng.uniform(-0.8, 0.8), y + 0.012, rng.uniform(-0.14, 0.14))
                h.add(rod(a, a + V(rng.uniform(-0.12, 0.12), rng.uniform(0, 0.03), rng.uniform(-0.08, 0.08)), 0.004, 3), "rope", S.ochre * 1.3)
            for i, (x, r) in enumerate(((-0.72, 0.13), (-0.38, 0.16), (0.02, 0.19), (0.42, 0.15), (0.74, 0.12))):
                globe(h, x, y + r + 0.008, 0.0, r, (GLASS[4], GLASS[2], GLASS[4], GLASS[1], GLASS[0])[i], (None, S.sand, S.sand * 1.05, None, None)[i])
    for i, (x, drop, r) in enumerate(((-0.62, 0.20, 0.07), (-0.24, 0.13, 0.055), (0.16, 0.24, 0.075), (0.56, 0.15, 0.06))):
        h.add(rod((x, H, D / 2 - 0.03), (x, H - drop + r, D / 2 + 0.05), 0.004, 4), "rope", C.cord)
        globe(h, x, H - drop, D / 2 + 0.05, r, GLASS[(i * 2 + 1) % 6])
    h.solid((0, 0.85, 0), (W + 0.1, 1.75, D + 0.05))
    m.save(rays=32, far=0.8)


def glass_kiln():
    """the furnace: a clay dome with fire in its mouth, and beside it, under a mat, the bench where glass is turned"""
    m, rng, h = build("glass_kiln", 28)
    R, H, MY = 1.55, 2.75, 1.12

    def f(P):
        x, y, z = P.T
        n, fine = cloud(P, 0.9, 5), cloud(P, 2.8, 6)
        r = np.hypot(x, z)
        prof = np.interp(y, [-1.5, 0, 0.35, 0.40, 1.0, 1.6, 2.1, 2.45, 2.62, 3.05, 3.4], [1.85, 1.82, 1.78, 1.62, 1.60, 1.42, 1.08, 0.68, 0.46, 0.40, 0.44])
        d = np.maximum((r - prof) * 0.75, y - 3.25 - 0.05 * n)
        a = np.arctan2(x, z)
        for t in (0.85, -0.85, 1.75, -1.75, 2.6, -2.6):                    # ribs of clay that hold it together
            across = np.abs((a - t + PI) % TAU - PI) * np.maximum(r, 0.2)
            d = soft(d, np.maximum(np.maximum(across - 0.13, r - prof - 0.16 * ease(2.6, 0.8, y)), y - 2.5), 0.10)
        porch = np.maximum(np.maximum(np.hypot(x, np.maximum(y - MY - 0.10, 0)) - 0.62, 0.2 - y), np.abs(z - 1.2) - 0.62)
        d = soft(d, porch, 0.12)
        d = np.maximum(d, -np.maximum(np.hypot(x, np.maximum(y - MY, 0)) - 0.31, np.maximum(MY - 0.18 - y, 0.75 - z)))       # the mouth
        d = np.maximum(d, -np.maximum(np.hypot(x, np.maximum(y - 0.36, 0)) - 0.25, 0.9 - z))                                 # the ash hole
        d = np.maximum(d, -np.maximum(r - 0.24, 2.3 - y))
        return d - 0.045 * n - 0.018 * fine

    def paint(p):
        c = weathered(S.clay, 3, 0.16, S.earth, 0.6)(p)
        soot = np.exp(-np.hypot(p[:, 0], (p[:, 1] - 1.75) * 0.55) ** 2 / 0.12) * (p[:, 2] < 0) + ease(2.75, 3.2, p[:, 1])
        soot = np.clip(soot * (1.0 + 0.5 * cloud(p, 2.0, 4)), 0, 0.92)
        return blend(c, S.soot, soot)
    p = box_uv(surface(f, (-2.2, -1.5, -2.2), (2.2, 3.6, 2.2), 0.115))
    h.add(p, EARTH, paint, wear=0.0)
    for i in range(9):                             # bricks round the mouth
        a = PI * (i + 0.5) / 9
        b = worn(box(0.13, 0.24, 0.26, r=0.02), 0.012, 3, i).rot_z(a - PI / 2).move(np.cos(a) * 0.44, MY + np.sin(a) * 0.44, 1.78)
        mud(h, b, color=tone(rng, S.brick, 0.18), wear=0.0)
    carve(h, ashlar(1.15, 0.13, 0.46, 190).move(0, MY - 0.25, 1.86), color=S.deep)
    # fire: white-hot far in, redder towards the mouth
    q = lathe([(0, 0.0), (0.16, 0.02), (0.27, 0.10), (0.33, 0.30)], 20, 2).invert().rot_x(PI / 2).move(0, MY + 0.02, 0.84)
    h.add(q, "ember", lambda p: blend(np.tile(V(1.0, 0.62, 0.26), (len(p), 1)), S.ember, np.clip(np.hypot(p[:, 0], p[:, 1] - MY) / 0.30, 0, 1)), glow=1.0)
    embers(h, 0, 0.12, 1.45, 0.22, 7, 0)
    h.lamp("always", (0, MY + 0.05, 2.0), color=(1.0, 0.50, 0.20), energy=1.5, reach=8.0)
    h.lamp("lamp", (0, 0.3, 1.95), color=FIRE, energy=0.6, reach=4.0)
    h.post((0, -0.5, 0), 1.78, 0.9)
    h.post((0, 0.4, 0), 1.6, 1.3)
    h.post((0, 1.7, 0), 1.15, 0.75)
    h.solid((0, 0.8, 1.45), (1.2, 1.9, 0.75))
    # the workshop: posts, a mat, a bench with arms, tools
    w = h.sub((-3.35, 0, 0.35))
    for x, z, y in ((-1.35, 1.3, 2.25), (1.15, 1.3, 2.32), (-1.35, -1.2, 2.62), (1.15, -1.2, 2.66)):
        pole(w, (x, -0.5, z), (x, y, z), 0.055, x + z)
        w.post((x, -0.5, z), 0.07, y + 0.5)
    for z, y in ((1.3, 2.28), (-1.2, 2.64)):
        pole(w, (-1.75, y + 0.04, z), (1.6, y + 0.08, z), 0.05, z)
    for i in range(8):
        x = -1.6 + i * 0.44
        w.add(rod((x, 2.76, -1.5), (x + rng.uniform(-0.05, 0.05), 2.31, 1.65), 0.028, 6), "wood", tone(rng, S.poplar, 0.15))
    u, v = np.meshgrid(np.linspace(-1.75, 1.6, 12), np.linspace(-1.55, 1.75, 10))
    P = np.stack([u, 2.60 - 0.143 * v + 0.035 * np.sin(u * 4) * np.sin(v * 3) - 0.05 * np.clip(v - 1.3, 0, 1), v], -1)
    for q, d in ((P, 1), (P - V(0, 0.03, 0), -1)):
        w.add(sheet(q, (0, d, 0)), "rope", REED)
    w.hull([(x, 2.60 - 0.143 * z - k, z) for x in (-1.75, 1.6) for z in (-1.55, 1.75) for k in (0.0, 0.08)])
    b = w.sub((0.1, 0, 0.35))
    b.add(box(1.25, 0.07, 0.42, 0.013).move(0, 0.46, 0), "wood", S.old_wood)
    for sx in (-1, 1):
        b.add(timber([(sx * 0.60, 0.72, -0.5), (sx * 0.60, 0.70, 0.55)], 0.06, 0.08, 0.01), "wood", S.poplar)
        for zz in (-0.17, 0.17):
            b.add(rod((sx * 0.54, 0, zz * 1.5), (sx * 0.58, 0.70, zz), 0.03, 7), "wood", S.poplar)
    b.solid((0, 0.24, 0), (1.3, 0.48, 0.45))
    b.add(rod((-0.75, 0.755, 0.30), (0.95, 0.755, 0.42), 0.012, 7), "metal", S.iron, wear=0.7)       # a pipe across the arms, with a gather on it
    b.add(sphere(0.085, 14, 9).scale(1.3, 1, 1).move(0.98, 0.755, 0.425), "ember", V(1.0, 0.45, 0.14), glow=0.6)
    s = w.sub((0, 0, -1.12))                       # the shelf at the back
    for y in (0.95, 1.45):
        s.add(box(2.35, 0.04, 0.30, 0.0).move(-0.1, y - 0.02, 0), "wood", S.poplar)
        for x in (-1.1, 0.0, 0.95):
            s.add(rod((x, y - 0.03, 0.12), (x, y - 0.20, -0.08), 0.014, 5), "wood", S.twig)
    for x in (-0.55, 0.45):
        s.add(rod((x, 0, -0.08), (x, 1.5, -0.08), 0.03, 7), "wood", S.poplar)
    for i, (x, k) in enumerate(((-1.05, "vase"), (-0.75, "bottle"), (-0.42, "flask"), (-0.12, "bowl"), (0.25, "flask"), (0.55, "bottle"), (0.85, "vase"))):
        blown(s, x, 1.45, 0.02, k, GLASS[(i * 5 + 1) % 6], 0.95, i)
    globe(s, -0.95, 1.08, 0.0, 0.13, GLASS[4], S.sand)
    globe(s, -0.60, 1.05, 0.02, 0.10, GLASS[2])
    s.solid((-0.1, 0.72, 0), (2.4, 1.5, 0.3))
    for i in range(4):                             # blowpipes lean in the corner
        w.add(rod((-1.15 + 0.10 * i, 0.0, 1.02 - 0.05 * i), (-1.42 + 0.03 * i, 1.62, 1.28), 0.012, 6), "metal", S.iron, wear=0.6)
    v = w.sub((1.0, 0, 1.55))                      # the marver: a polished slab to roll the glass on
    carve(v, ashlar(0.42, 0.72, 0.42, 195, 0.02).move(0, 0.26, 0), seed=5)
    v.add(box(0.72, 0.07, 0.52, r=0.015).move(0, 0.66, 0), "metal", S.iron * 1.6, wear=0.35)
    v.solid((0, 0.33, 0), (0.7, 0.72, 0.5))
    ib.bucket(w.sub((-0.95, 0, 0.55)), 0.19, 0.30, S.poplar)
    basket(w.sub((-1.0, 0, -0.45)), 0.24, 0.26, rng, S.soot * 1.4)
    heap(w, 1.55, 0.0, -0.55, 0.34, 0.30, 26, 0.05, (GLASS[2] * 0.7, GLASS[4], GLASS[0] * 0.8), rng, 0.7)
    lamp_globe(w, 0.5, 2.44, 0.35, 0.11, 0.8, 0.35)
    for i in range(20):                            # wood for the fire
        k = i % 6
        h.add(rod((1.95 + 0.115 * k + 0.05 * (i // 6 % 2), 0.06 + 0.10 * (i // 6), 0.2 + rng.uniform(-0.08, 0.08)), (1.95 + 0.115 * k + 0.05 * (i // 6 % 2), 0.06 + 0.10 * (i // 6), 1.15 + rng.uniform(-0.08, 0.08)), 0.05, 7), "wood", tone(rng, S.twig, 0.25))
    h.solid((2.27, 0.2, 0.68), (0.8, 0.45, 1.0))
    h.mark("door", (0, 0, 2.75), PI)
    h.mark("shelf", V(-3.05, 0.95, -0.77), 0)
    h.mark("bench", (-3.25, 0.50, 0.75), 0)
    m.save(rays=36, far=2.0)


# ---------------------------------------------------------------- beyond the glass


def brass_pillar():
    """one of the pillars that hold the hourglass, 420 m high: seen only through haze"""
    m = Model("brass_pillar")
    k = 420.0
    prof = [(0.0, 0), (0.100, 0), (0.100, 0.022), (0.088, 0.030), (0.088, 0.040), (0.070, 0.050), (0.052, 0.062), (0.048, 0.075), (0.066, 0.105), (0.074, 0.140), (0.066, 0.180), (0.045, 0.205), (0.041, 0.215), (0.052, 0.225), (0.052, 0.235), (0.040, 0.245)]
    up = [(0.040, 0.755), (0.052, 0.765), (0.052, 0.775), (0.041, 0.785), (0.045, 0.795), (0.062, 0.820), (0.068, 0.850), (0.060, 0.882), (0.046, 0.905), (0.050, 0.925), (0.070, 0.945), (0.092, 0.958), (0.092, 0.970), (0.104, 0.978), (0.104, 1.0), (0, 1.0)]
    brass = lambda p: blend(np.tile(S.bronze * 1.05, (len(p), 1)), S.green * 0.8, np.clip(0.25 + 0.6 * cloud(p, 0.02, 3), 0, 0.8))
    for q in (prof, up):
        p = lathe([(r * k, y * k) for r, y in q], 40, 0.6)
        ribs = lambda v: 1 + 0.05 * np.abs(np.sin(np.arctan2(v[:, 2], v[:, 0]) * 6)) * (np.hypot(v[:, 0], v[:, 2]) > 20)
        p.bend(lambda v: v * np.stack([ribs(v), np.ones(len(v)), ribs(v)], 1))
        m.add(p, "metal", brass, wear=0.8)
    a, y = np.meshgrid(np.linspace(0, TAU, 61), np.linspace(0.245, 0.755, 26))     # the turned rope between the bulbs
    t = (y - 0.245) / 0.51
    r = (0.032 + 0.006 * np.sin(t * PI)) * (1 + 0.38 * np.abs(np.cos((a + t * 1.3 * TAU) * 2.0)))
    m.add(sheet(np.stack([np.cos(a) * r * k, y * k, np.sin(a) * r * k], -1), lambda q: q * [1, 0, 1]), "metal", brass, wear=0.8)
    m.add(lathe([(0.0465 * k, 0.49 * k), (0.054 * k, 0.495 * k), (0.054 * k, 0.505 * k), (0.0465 * k, 0.51 * k)], 40, 0.6), "metal", S.gold, wear=0.5)
    m.save(rays=24, far=60.0)


def globe_window():
    """a dark window 260 m high, beyond it a white day, snow on its sill and along every bar. Looks to -z"""
    m, rng, h = build("globe_window", 30)
    W, H, SP, D = 96.0, 260.0, 168.0, 16.0         # half width, height, where the arch begins, depth
    frame = hexcol(0x3A302B)
    snow = hexcol(0xE6EBF0)
    arch_ = lambda w, top: [(w * np.cos(a), SP + (top - SP) * np.sin(a)) for a in np.linspace(0, PI, 17)]
    ring_ = lambda w, y0, top: [(-w, y0), (w, y0), *arch_(w, top)]
    h.add(extrude(ring_(W, 0, H), D, bevel=2.0, holes=[ring_(W - 15, 16, H - 15)[::-1]]).move(0, 0, -D / 2), "wood", frame)
    h.add(extrude(ring_(W - 13, 12, H - 13), 1.0).move(0, 0, -D * 0.35), "paint", lambda p: blend(np.tile(hexcol(0xAFC3D4), (len(p), 1)), snow, np.clip(1 - p[:, 1] / 210, 0, 1) ** 1.5))
    drift = lambda x0, x1, y, high, deep, z, sd: h.add(sheet([[(x, y + high * np.sin(np.clip(t, 0, 1) * PI * 0.55) * (0.75 + 0.35 * np.sin(x * 0.05 + sd) + 0.2 * np.sin(x * 0.13 + sd * 2)), z + deep * (1 - t)) for x in np.linspace(x0, x1, 22)] for t in np.linspace(0, 1, 6)], (0, 0.5, 1)), "plaster", snow)
    for x in (-27.0, 27.0):
        h.add(box(6.5, H * 0.90 - 10, 8, 1.2).move(x, 10 + (H * 0.90 - 10) / 2, 0), "wood", frame)
    for i, y in enumerate((66.0, 117.0, SP)):
        h.add(box(2 * W - 24, 6.5, 9, 1.2).move(0, y, 0), "wood", frame)
        for k, (x0, x1) in enumerate(((-81, -30.5), (-23.5, 23.5), (30.5, 81))):
            drift(x0, x1, y + 3.0, 5.5 + 1.5 * ((i + k) % 2), 7.0, -2.5, i * 3 + k)
    h.add(box(2 * W + 30, 15, 46, 2.5).move(0, 1.5, 10), "wood", frame * 1.15)   # the sill, and the snow on it
    drift(-W + 4, W - 4, 8.5, 17.0, 27.0, 2.0, 5)
    m.save(rays=24, far=40.0, floor=None)


MAKERS = [ruin_column, ruin_column_broken, ruin_column_fallen, ruin_arch, ruin_hall, ruin_court, sundial_floor, sundial_gnomon, sundial_ring, tray, stone_table,
          carpet, tent_a, tent_b, shelter, oasis_house, glass_kiln, glass_rack, brass_pillar, globe_window]

if __name__ == "__main__":
    want = sys.argv[1:]
    for make in MAKERS:
        if not want or make.__name__ in want:
            make()
