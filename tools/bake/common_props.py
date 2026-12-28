"""The things every world shares: stone lanterns, beacons, benches, barrels, keepsakes. Also the joiner's and mason's shapes that
isles_props.py borrows.

    python3 common_props.py                 bake them all
    python3 common_props.py bench barrel    only some
"""
import sys

import numpy as np
from numba import njit, prange

from kit import C, TAU, Model, Part, V, _grid, box, curve, cylinder, extrude, group, hexcol, icosphere, lathe, norm, patch, ring, rod, smooth_normals, sphere, tube
from noise import fbm

GREY_WOOD, OLD_WOOD, DARK_WOOD, NEW_WOOD = hexcol(0x978C7C), hexcol(0x776A5A), hexcol(0x54483C), hexcol(0xB39C78)
OLD_ROPE, IRON, RUST = hexcol(0xA08D6B), hexcol(0x2A2A2B), hexcol(0x5A3F30)
PAPER, PORCELAIN = hexcol(0xE9DDBE), hexcol(0xE3E6DF)
MOSS, WEED = hexcol(0x5A6A36), hexcol(0x3B4526)
FLAME = (1.0, 0.68, 0.38)


# ---------------------------------------------------------------- shapes


@njit(parallel=True, cache=True)
def _cloud(P, f, seed, octaves):
    out = np.empty(len(P))
    for i in prange(len(P)):
        a, b, c = P[i, 0] * f, P[i, 1] * f, P[i, 2] * f
        out[i] = (fbm(a + 7 * seed, b + 0.31 * c, octaves, seed) + fbm(b + 3, c + 5 * seed + 0.27 * a, octaves, seed + 1) + fbm(c - 0.29 * b, a + 11, octaves, seed + 2)) * 0.53
    return out


def cloud(P, f=1.0, seed=0, octaves=3):
    """soft noise in space, about -1..1, one value per point"""
    return _cloud(np.asarray(P, float).reshape(-1, 3), float(f), int(seed), int(octaves))


def tone(c, k):
    return np.clip(np.asarray(c, float) * k, 0, 0.85)


def blend(a, b, k):
    return np.asarray(a) + (np.asarray(b) - np.asarray(a)) * np.asarray(k)[:, None]


def ease(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def worn(part, amp=0.01, f=3.0, seed=0):
    """years of weather: every point wanders a little, edges stay edges"""
    return part.bend(lambda p: p + np.stack([cloud(p, f, seed + k * 5) for k in range(3)], 1) * amp)


def facet(part, n, turn=0.0):
    """a round thing becomes one with n sides. Use a lathe whose seg is a multiple of 2 n"""
    def f(p):
        a = (np.arctan2(p[:, 2], p[:, 0]) - turn) % (TAU / n) - np.pi / n
        k = np.cos(np.pi / n) / np.cos(a)
        return p * np.stack([k, np.ones_like(k), k], 1)
    return part.bend(f)


def mossy(base, amount=0.6, seed=0, f=5.0):
    """a colour for stone: moss on what looks up, stains elsewhere. Pass the part to get one colour per vertex"""
    def paint(part):
        n = cloud(part.pos, f, seed)
        k = ease(0.25, 0.85, part.nrm[:, 1] * 0.55 + n * 0.55 + amount * 0.5) * amount
        return blend(tone(base, 1.4) * (1 + 0.16 * cloud(part.pos, f * 0.45, seed + 3))[:, None], MOSS * 0.8, k * 0.85)
    return paint


def masonry(m, part, paint, light=1.0, grain=2.6):
    """adds a carved stone: its pitted face is laid on from the sides, fine enough for things of a hand's size"""
    part = box_uv(part)
    part.uv = part.uv * grain
    m.add(part, "stone", np.clip(paint(part) * light, 0, 0.85))


def timber(path, w, h, c=0.012, up=(0, 1, 0), rng=None, taper=1.0):
    """a sawn beam along a path, w wide and h high, with chamfered edges. taper: how much is left at the far end"""
    P = np.asarray(path, float)
    n = len(P)
    T = norm(np.gradient(P, axis=0)) if n > 2 else norm(np.tile(P[1] - P[0], (2, 1)))
    U = norm(np.asarray(up, float) - T * (T @ np.asarray(up, float))[:, None])
    S = np.cross(U, T)
    a, b = w / 2, h / 2
    c = min(c, a * 0.8, b * 0.8)
    sec = V((a, -b + c), (a, b - c), (a - c, b), (-a + c, b), (-a, b - c), (-a, -b + c), (-a + c, -b), (a - c, -b))
    k = np.linspace(1, taper, n)[:, None, None]
    ring_ = P[:, None] + (S[:, None] * sec[None, :, :1] + U[:, None] * sec[None, :, 1:]) * k
    along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    du, dv = (rng.uniform(0, 9), rng.uniform(0, 9)) if rng is not None else (0, 0)
    out, girth = [], 0.0
    for i in range(8):
        j = (i + 1) % 8
        e = sec[j] - sec[i]
        l = np.hypot(*e)
        m = norm(S * e[1] - U * e[0])
        pos = np.stack([ring_[:, i], ring_[:, j]], 1).reshape(-1, 3)
        uv = np.stack([np.repeat(along, 2) + du, np.tile([girth + dv, girth + l + dv], n)], 1)
        out.append(Part(pos, np.repeat(m, 2, 0), uv, _grid(2, n)))
        girth += l
    for e, sg in ((0, -1), (n - 1, 1)):
        fan = np.array([(0, i, i + 1) for i in range(1, 7)])
        out.append(Part(ring_[e], np.tile(T[e] * sg, (8, 1)), sec * [0.2, 1] + [du, dv], fan if sg > 0 else fan[:, [0, 2, 1]]))
    return group(*out)


def beam(a, b, w, h, c=0.012, up=(0, 1, 0), rng=None, sag=0.0, div=1, taper=1.0):
    t = np.linspace(0, 1, div + 1)[:, None]
    p = V(*a) + (V(*b) - V(*a)) * t
    p[:, 1] -= (sag * 4 * t * (1 - t))[:, 0]
    return timber(p, w, h, c, up, rng, taper)


def slab(A, B, thick, out=(0, 1, 0), rng=None):
    """a plank bent between two curves; `out` is the direction its fair side looks"""
    A, B = np.asarray(A, float), np.asarray(B, float)
    n = len(A)
    d = norm(np.gradient(A, axis=0) + np.gradient(B, axis=0))
    N = norm(np.cross(d, B - A))
    N = N * (np.sign((N @ np.asarray(out, float)).sum()) or 1.0)
    up = norm(B - A)
    off = N * thick
    along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(A, axis=0), axis=1))])
    du, dv = (rng.uniform(0, 9), rng.uniform(0, 9)) if rng is not None else (0, 0)
    w = np.linalg.norm(B - A, axis=1)
    parts = []
    for p, q, m, width in ((A, B, N, w), (B, B - off, up, thick), (B - off, A - off, -N, w), (A - off, A, -up, thick)):
        s = Part(np.stack([p, q], 1).reshape(-1, 3), np.repeat(m, 2, 0), np.stack([np.repeat(along, 2) + du, np.stack([np.zeros(n), np.broadcast_to(width, n)], 1).ravel() + dv], 1), _grid(2, n))
        a, b, c = s.pos[s.idx[0]]
        parts.append(s if np.cross(b - a, c - a) @ m[0] > 0 else s.flip())
        dv += float(np.max(width))
    for e, sg in ((0, -1), (n - 1, 1)):
        q = np.array([A[e], B[e], B[e] - off[e], A[e] - off[e]])
        t = np.array([(0, 1, 2), (0, 2, 3)])
        if np.cross(q[1] - q[0], q[2] - q[0]) @ (d[e] * sg) < 0:
            t = t[:, [0, 2, 1]]
        parts.append(Part(q, np.tile(d[e] * sg, (4, 1)), [[0, 0], [0, w[e]], [0.02, w[e]], [0.02, 0]], t))
    return group(*parts)


def hang(a, b, sag, n=10):
    """points of a rope that hangs between a and b"""
    t = np.linspace(0, 1, n + 1)[:, None]
    p = V(*a) + (V(*b) - V(*a)) * t
    p[:, 1] -= sag * 4 * (t * (1 - t))[:, 0]
    return p


def rope(path, r=0.018, seg=6, closed=False):
    return tube(path, r, seg, closed=closed)


def laid_rope(path, r, pitch=6.5, seg=9, lobes=3, deep=0.24, closed=False):
    """rope whose strands can be seen: a lobed section that turns as it goes, so every edge of the mesh follows a strand"""
    p = tube(path, 1.0, seg, closed=closed, caps=False)
    P = np.asarray(path, float)
    P = np.vstack([P, P[:1]]) if closed else P
    n = len(P)
    along = p.uv[:: seg + 1, 0]
    if closed:
        pitch = along[-1] / r / max(1, round(along[-1] / r / pitch))
    N = p.nrm.reshape(n, seg + 1, 3)
    X, Y = N[:, :1], np.cross(np.cross(N[:, 0], N[:, 1]), N[:, 0])[:, None]
    a = np.linspace(0, TAU, seg + 1)[None]
    t = (a - (along / (r * pitch) * TAU / lobes)[:, None])[..., None]
    out, side = X * np.cos(t) + norm(Y) * np.sin(t), norm(Y) * np.cos(t) - X * np.sin(t)
    wave = (a * lobes)[..., None]
    p.pos = (P[:, None] + out * r * (1 - deep + deep * np.cos(wave))).reshape(-1, 3)
    p.nrm = norm(out + side * (deep * lobes * 0.8 * np.sin(wave))).reshape(-1, 3)
    p.uv[:, 1] = np.tile(a[0] * r, n)
    return p


def lash(at, axis, r, turns=3, thick=0.014, seg=12):
    """rope wound around a post"""
    n = turns * seg
    a = np.arange(n + 1) / seg * TAU
    q = np.stack([np.cos(a) * r, a / TAU * thick * 1.9, np.sin(a) * r], 1)
    q[:, 1] -= q[-1, 1] / 2
    p = tube(q, thick, 5)
    y = norm(axis)
    x = norm(np.cross(y, (0.3, 0.1, 1.0)))
    return p.basis(x, y, np.cross(x, y)).at(at)


def coil(r=0.22, rounds=4, thick=0.022, layers=2, seed=0, seg=18):
    """rope laid down in rings, not too neatly"""
    rng = np.random.default_rng(seed)
    pts = []
    for l in range(layers):
        for k in range(rounds):
            for i in range(seg):
                f = k + i / seg
                f = f if l % 2 == 0 else rounds - f
                q = r - f * thick * 1.9
                a = (l * rounds + k + i / seg) * TAU
                pts.append((np.cos(a) * q + rng.normal(0, 0.003), thick * (1 + l * 1.7) + rng.normal(0, 0.002), np.sin(a) * q + rng.normal(0, 0.003)))
    pts += [(r * 1.0, thick, r * 0.5), (r * 1.7, thick * 0.9, r * 0.9)]
    return tube(pts, thick, 5)


def block(w, h, d, r=0.03, amp=0.015, f=3.0, seed=0, div=(1, 1, 1)):
    """a dressed stone, softened by age"""
    return worn(box(w, h, d, r=r, div=div), amp, f, seed)


def rubble(size, seed, level=1, flat=0.8):
    """a found stone"""
    rng = np.random.default_rng(seed)
    p = icosphere(level)
    q = p.pos.copy()
    for _ in range(7):
        n, d = norm(rng.normal(size=3)), rng.uniform(0.6, 0.85)
        q -= n * np.maximum(q @ n - d, 0)[:, None]
    p.pos = q * np.asarray(size) * [1, flat, 1]
    p = smooth_normals(p)
    return box_uv(p)


def box_uv(part):
    """gives a part uvs in metres, seen from the side each triangle faces"""
    i = part.idx
    n = np.abs(np.cross(part.pos[i[:, 1]] - part.pos[i[:, 0]], part.pos[i[:, 2]] - part.pos[i[:, 0]]))
    side = n.argmax(1)
    out = Part()
    for k, (a, b) in enumerate(((2, 1), (0, 2), (0, 1))):
        t = i[side == k]
        if len(t):
            used, back = np.unique(t, return_inverse=True)
            out.merge(Part(part.pos[used], part.nrm[used], part.pos[used][:, [a, b]], back.reshape(-1, 3)))
    return out


def surface(fn, lo, hi, cell, polish=1):
    """the skin where fn(N x 3) changes from below 0 (inside) to above 0, by surface nets. Smooth normals, uvs from the side"""
    ax = [np.arange(a, b + cell, cell) for a, b in zip(lo, hi)]
    n = tuple(len(a) for a in ax)
    G = np.stack(np.meshgrid(*ax, indexing="ij"), -1).reshape(-1, 3)
    D = fn(G).reshape(n)
    G = G.reshape(*n, 3)
    acc, cnt = np.zeros([k - 1 for k in n] + [3]), np.zeros([k - 1 for k in n])
    ident = lambda a: [slice(None)] * a
    quads = []
    for a in range(3):
        b, c = (a + 1) % 3, (a + 2) % 3
        s0, s1 = [slice(None)] * 3, [slice(None)] * 3
        s0[a], s1[a] = slice(0, -1), slice(1, None)
        d0, d1 = D[tuple(s0)], D[tuple(s1)]
        cut = (d0 < 0) != (d1 < 0)
        at = np.argwhere(cut)
        t = (d0 / np.where(d0 == d1, 1, d0 - d1))[cut]
        p = G[tuple(s0)][cut].copy()
        p[:, a] += t * cell
        for ob in (0, 1):
            for oc in (0, 1):
                q = at.copy()
                q[:, b] -= ob
                q[:, c] -= oc
                ok = (q[:, b] >= 0) & (q[:, c] >= 0) & (q[:, b] < n[b] - 1) & (q[:, c] < n[c] - 1)
                np.add.at(acc, tuple(q[ok].T), p[ok])
                np.add.at(cnt, tuple(q[ok].T), 1)
        ok = (at[:, b] > 0) & (at[:, c] > 0) & (at[:, b] < n[b] - 1) & (at[:, c] < n[c] - 1)
        q, out = at[ok], (d0[cut] < 0)[ok]
        eb, ec = np.eye(3, dtype=int)[b], np.eye(3, dtype=int)[c]
        four = [q - eb - ec, q - ec, q, q - eb]
        for flip in (False, True):
            m = out != flip
            f = [np.ravel_multi_index(tuple(k[m].T), cnt.shape) for k in four]
            quads.append(np.stack(f[::-1] if flip else f, 1))
    Q = np.concatenate(quads)
    used, back = np.unique(Q, return_inverse=True)
    back = back.reshape(-1, 4)
    pos = (acc.reshape(-1, 3) / np.maximum(cnt.reshape(-1, 1), 1))[used]
    e = cell * 0.25
    for _ in range(polish):
        d = fn(pos)
        g = np.stack([fn(pos + np.eye(3)[k] * e) - d for k in range(3)], 1) / e
        pos = pos - g * (d / np.maximum((g * g).sum(1), 0.3))[:, None] * 0.7
    A, B, C_, D_ = (pos[back[:, k]] for k in range(4))
    short = np.linalg.norm(A - C_, axis=1) <= np.linalg.norm(B - D_, axis=1)
    t = np.where(short[:, None, None], back[:, [0, 1, 2, 0, 2, 3]].reshape(-1, 2, 3), back[:, [0, 1, 3, 1, 2, 3]].reshape(-1, 2, 3)).reshape(-1, 3)
    return smooth_normals(Part(pos, pos * 0, pos[:, :2], t))


def ribbon(path, width, side, taper=0.1, twist=0.0):
    """a thin strip along a path: weed, rags, tails"""
    P = np.asarray(path, float)
    t = np.linspace(0, 1, len(P))
    s = norm(np.asarray(side, float) + np.stack([np.sin(t * twist), t * 0, np.cos(t * twist)], 1) * (1 if twist else 0))
    w = (width * (1 - (1 - taper) * t))[:, None] / 2
    n = norm(np.cross(s, np.gradient(P, axis=0)))
    pos = np.stack([P - s * w, P + s * w], 1).reshape(-1, 3)
    along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    return Part(pos, np.repeat(n, 2, 0), np.stack([np.repeat(along, 2), np.stack([-w[:, 0], w[:, 0]], 1).ravel()], 1), _grid(2, len(P)))


def ramp(m, foot, top, wide, deep=0.4):
    """a smooth slope to walk on, from one point to another, `wide` across"""
    a, b = V(*foot), V(*top)
    s = norm(np.cross((0, 1, 0), b - a)) * wide / 2
    d = V(0, deep, 0)
    m.solid_hull([a - s, a + s, b - s, b + s, a - s - d, a + s - d, b - s - d, b + s - d])


def dish(m, low, high, tall, seg=20, at=(0, 0, 0)):
    """a low round step one can walk onto from every side: radius `low` at the ground, `high` on top"""
    a = np.arange(seg) / seg * TAU
    c, s = np.cos(a), np.sin(a)
    m.solid_hull(np.vstack([np.stack([c * low, 0 * a - 0.2, s * low], 1), np.stack([c * low, 0 * a, s * low], 1), np.stack([c * high, 0 * a + tall, s * high], 1)]) + V(*at))


# ---------------------------------------------------------------- lanterns


def lantern(m, at, r=0.17, h=0.40, ribs=8, seg=16, phase=0.0, string=0.12, tassel=True, energy=1.0, reach=8.0, kind="lamp"):
    """a paper lantern whose hook is at `at`: oiled paper over bamboo hoops, a wooden cap and foot"""
    x, y, z = at
    top = y - string
    rows = ribs * 2
    prof = []
    for i in range(rows + 1):
        t = i / rows
        q = np.sin(np.pi * (0.13 + 0.74 * t)) ** 0.62
        prof.append((r * q * (1.0 if i % 2 == 0 else 1.045), top - 0.03 - h + h * t))
    p = lathe(prof, seg, 3)
    m.add(p.at((x, 0, z)), "paper", lambda q: blend(PAPER * 0.92, PAPER * 1.0, ease(0, 1, (q[:, 1] - top + h) / h)), glow=1.0, phase=phase)
    k = np.sin(np.pi * 0.13) ** 0.62
    for yy, s in ((top - 0.035, 1), (top - h - 0.055, -1)):
        m.add(lathe([(0, 0), (r * k * 1.12, 0), (r * k * 1.18, 0.02), (r * k * 0.95, 0.045), (0, 0.045)], 12).move(x, yy, z), "wood", DARK_WOOD * 0.7)
    m.add(tube([(x, top, z), (x + 0.004, y, z)], 0.006, 5), "rope", C.tarred)
    if tassel:
        m.add(lathe([(0, -0.15), (0.017, -0.15), (0.013, -0.04), (0.02, -0.03), (0.006, 0)], 7, 2).move(x, top - h - 0.055, z), "cloth", C.indigo, sway=0.15, phase=phase)
    m.lamp(kind, (x, top - h * 0.5, z), FLAME, energy, reach)


def stone_lamp():
    m = Model("stone_lamp")
    stone = hexcol(0x8D8B80)
    paint = mossy(stone, 0.75, 4, 6)
    def lay(p, seed, tilt=0.0, amp=0.008):
        p = worn(p, amp, 5.0, seed)
        p.rot_z(tilt).rot_x(tilt * 0.6)
        masonry(m, p, paint)
    lay(rubble((0.42, 0.13, 0.38), 5, 2).move(0, 0.02, 0), 1)
    lay(facet(lathe([(0, 0.08), (0.27, 0.08), (0.285, 0.11), (0.275, 0.19), (0.235, 0.22), (0.20, 0.25), (0.15, 0.265), (0, 0.265)], 24), 6), 2, 0.010)
    lay(lathe([(0.115, 0.25), (0.108, 0.40), (0.107, 0.47), (0.128, 0.485), (0.132, 0.51), (0.128, 0.535), (0.107, 0.55), (0.110, 0.66), (0.122, 0.74)], 14), 3, 0.014)
    petals = lathe([(0.10, 0.73), (0.15, 0.755), (0.21, 0.80), (0.245, 0.835), (0.25, 0.875), (0.225, 0.885), (0, 0.885)], 24)
    petals.bend(lambda p: p * np.stack([1 + 0.05 * np.abs(np.sin(6 * np.arctan2(p[:, 2], p[:, 0]))) * ease(0.875, 0.80, p[:, 1])] * 3, 1) * [1, 0, 1] + p * [0, 1, 0])
    lay(petals, 4, 0.018)
    # the light chamber: six posts, a sill and a lintel, open on every side
    chamber = group(facet(lathe([(0, 0.88), (0.175, 0.88), (0.175, 0.91), (0.12, 0.915), (0, 0.915)], 12), 6),
                    facet(lathe([(0, 1.115), (0.12, 1.115), (0.175, 1.12), (0.18, 1.15), (0, 1.15)], 12), 6))
    for i in range(6):
        a = (i + 0.0) * TAU / 6
        chamber.merge(box(0.042, 0.23, 0.05, r=0.008).move(0, 1.015, 0.148).rot_y(a))
    lay(chamber, 6, 0.018, 0.004)
    roof = lathe([(0, 1.145), (0.20, 1.145), (0.355, 1.165), (0.365, 1.19), (0.35, 1.205), (0.26, 1.245), (0.16, 1.305), (0.075, 1.365), (0, 1.37)], 36, 0.7)
    facet(roof, 6)
    roof.bend(lambda p: p + np.stack([0 * p[:, 0], 0.052 * (np.hypot(p[:, 0], p[:, 2]) / 0.36) ** 3 * (0.4 + 0.6 * np.cos(6 * (np.arctan2(p[:, 2], p[:, 0])))), 0 * p[:, 0]], 1))
    roof.move(0, -1.145, 0).rot_z(-0.05).rot_x(0.03).move(0.004, 1.136, 0)
    lay(roof, 7)
    lay(lathe([(0.05, 1.365), (0.062, 1.385), (0.05, 1.40), (0.062, 1.43), (0.066, 1.455), (0.045, 1.49), (0.012, 1.525), (0, 1.53)], 12, 2), 8, 0.004, 0.003)
    m.solid_cylinder((0, 0, 0), 0.24, 1.35)
    m.mark("flame", (0.0, 0.925, 0.0))
    m.save(rays=48, far=0.7)


def beacon():
    m = Model("beacon")
    stone = hexcol(0x8B897F)
    paint = mossy(stone, 0.55, 12, 2.2)
    # the ring step: eighteen wedges, none quite level
    rng = np.random.default_rng(7)
    n = 18
    for i in range(n):
        a0, a1 = i / n * TAU + 0.006, (i + 1) / n * TAU - 0.006
        up = 0.22 + rng.uniform(-0.012, 0.012)
        w = lathe([(1.42, -0.15), (2.15, -0.15), (2.18, up - 0.05), (2.12, up), (1.46, up), (1.42, up - 0.03)], 3, start=a0, end=a1)
        m.add(worn(w, 0.012, 2.5, i), "stone", paint(w) * rng.uniform(0.85, 1.12))
    m.add(lathe([(1.44, -0.1), (2.13, -0.1), (2.13, 0.16), (1.44, 0.16)], 36), "stone", tone(stone, 0.3))
    floor = lathe([(1.44, 0.17), (0, 0.17)], 24)
    m.add(floor, "stone", tone(stone, 0.62), wear=0.5)
    # four carved feet that curl outward like clouds
    foot = curve([(0.0, 0.16), (0.42, 0.16), (0.40, 0.30), (0.26, 0.42), (0.22, 0.62), (0.33, 0.82), (0.36, 0.95), (-0.06, 0.95), (-0.10, 0.60), (-0.06, 0.32)], 3, True)
    f = extrude(foot, 0.34, bevel=0.035)
    f.move(0, 0, -0.17).rot_y(-np.pi / 2)
    scroll = tube(curve([(0.176, 0.24, 0.30), (0.176, 0.33, 0.27), (0.176, 0.36, 0.19), (0.176, 0.29, 0.15), (0.176, 0.24, 0.20), (0.176, 0.275, 0.235)], 4), lambda t: 0.022 * (1 - 0.5 * t), 6)
    f.merge(scroll, scroll.clone().scale(-1, 1, 1))
    for i in range(4):
        g = worn(f.clone().move(0, 0, 0.52).rot_y((i + 0.5) * TAU / 4), 0.012, 3.0, 30 + i)
        masonry(m, g, paint)
    collar = lathe([(0.40, 0.90), (0.92, 0.90), (0.96, 0.94), (0.96, 1.04), (0.90, 1.09), (0.72, 1.10), (0.40, 1.06)], 32)
    worn(collar, 0.012, 2.4, 9)
    masonry(m, collar, paint)
    for i in range(16):   # a row of carved bosses
        m.add(sphere(0.045, 8, 5).move(0, 0.99, 0.955).rot_y(i / 16 * TAU), "stone", tone(stone, 1.05))
    # the iron basket
    prof = [(0.44, 1.02), (0.62, 1.16), (0.86, 1.42), (1.02, 1.74), (1.10, 2.02), (1.22, 2.20)]
    P = curve([(r, y, 0) for r, y in prof], 4)
    iron = lambda p: blend(IRON, RUST, ease(-0.1, 0.6, cloud(p, 3.0, 5)) * 0.7)
    n = 20
    for i in range(n):
        s = tube(P, 0.024, 6, oval=(0.6, 1.5), up=(0, 1, 0.001))
        tip = tube(curve([P[-1], P[-1] + V(0.07, 0.03, 0), P[-1] + V(0.09, -0.03, 0), P[-1] + V(0.05, -0.05, 0)], 3), 0.02, 5)
        s.merge(tip).rot_y(i / n * TAU)
        m.add(s, "metal", iron, wear=0.85)
    for y, w in ((1.20, 0.028), (1.56, 0.022), (1.90, 0.022), (2.14, 0.036)):
        r = np.interp(y, P[:, 1], P[:, 0]) + 0.012
        a = np.arange(40) / 40 * TAU
        m.add(tube(np.stack([np.cos(a) * r, 0 * a + y, np.sin(a) * r], 1), w, 6, closed=True, oval=(1.35, 0.5)), "metal", iron, wear=0.85)
    bowl = lathe([(0, 1.17), (0.42, 1.19), (0.66, 1.34), (0.86, 1.58), (0.98, 1.84), (0.955, 1.84), (0.83, 1.60), (0.64, 1.38), (0.40, 1.25), (0, 1.235)], 32, 1.0)
    m.add(bowl, "metal", tone(IRON, 0.8), wear=1.0)
    rng = np.random.default_rng(3)
    for i in range(16):   # charred wood and old coals wait in the bowl
        a, d = rng.uniform(0, TAU), rng.uniform(0.1, 0.55)
        c = V(np.cos(a) * d, 1.40 + rng.uniform(0, 0.12), np.sin(a) * d)
        t = rng.uniform(0, TAU)
        e = V(np.cos(t), rng.uniform(-0.1, 0.35), np.sin(t)) * rng.uniform(0.16, 0.32)
        m.add(rod(c - e, c + e, 0.05, 6, 0.04), "wood", hexcol(0x2B2622), phase=i / 16)
    m.solid_cylinder((0, 0, 0), 1.18, 2.2)
    dish(m, 2.5, 2.1, 0.22)
    m.mark("flame", (0, 1.52, 0))
    m.save(rays=48, far=1.2)


def vista_stone():
    m = Model("vista_stone")
    p = lathe([(0, 0.20), (0.24, 0.20), (0.255, 0.172), (0.29, 0.172), (0.305, 0.20), (0.56, 0.198), (0.575, 0.165), (0.62, 0.165), (0.635, 0.196), (0.72, 0.19), (0.79, 0.15), (0.82, 0.06), (0.80, -0.12)][::-1], 44, 0.9)
    p.bend(lambda q: q * np.stack([1 + 0.035 * cloud(q * [1, 0, 1], 1.7, 3), np.ones(len(q)), 1 + 0.035 * cloud(q * [1, 0, 1], 1.7, 4)], 1) + np.stack([0 * q[:, 0], 0.012 * cloud(q, 2.6, 8), 0 * q[:, 0]], 1))
    paint = mossy(hexcol(0x9A978C), 0.62, 21, 3.2)
    masonry(m, p, paint)
    for i in range(12):   # twelve notches, one for each hour
        a = i / 12 * TAU
        q = box(0.018 if i % 3 else 0.03, 0.012, 0.07 if i % 3 else 0.11, r=0.003).move(0, 0.196, 0.44).rot_y(a)
        m.add(q, "stone", tone(hexcol(0x55534B), 0.8))
    dish(m, 1.02, 0.78, 0.195, 18)
    for i, (a, d, s) in enumerate(((0.4, 0.95, 0.16), (0.9, 1.02, 0.09), (3.6, 0.98, 0.12))):
        q = rubble((s, s, s * 0.8), 60 + i, 2).move(np.cos(a) * d, 0.02, np.sin(a) * d)
        masonry(m, q, paint)
    m.save(rays=48, far=0.6)


def ring_stone():
    m = Model("ring_stone")
    p = box(0.40, 1.12, 0.24, r=0.085, seg=3, div=(3, 8, 1))
    p.bend(lambda q: q * np.stack([1 - 0.28 * ease(-0.2, 0.56, q[:, 1]), np.ones(len(q)), 1 - 0.18 * ease(-0.3, 0.56, q[:, 1])], 1))
    worn(p, 0.022, 3.2, 5)
    p.move(0, 0.34, 0).rot_z(0.05)
    paint = mossy(hexcol(0x8F8D84), 0.7, 31, 4)
    masonry(m, p, paint)
    a = np.arange(28) / 28 * TAU
    for r, w in ((0.115, 0.014), (0.062, 0.010)):
        for s in (1, -1):
            q = tube(np.stack([np.cos(a) * r, np.sin(a) * r, 0 * a], 1), w, 5, closed=True, up=(0, 0, 1)).move(0, 0.62, s * 0.104).rot_z(0.05)
            m.add(q, "stone", tone(hexcol(0xB4B1A4), 1.0))
    m.solid_cylinder((0, 0, 0), 0.2, 0.88)
    m.save(rays=48, far=0.5)


def signpost():
    m = Model("signpost")
    rng = np.random.default_rng(11)
    m.add(tube([(0, -0.3, 0), (0.01, 0.9, 0.005), (0.03, 2.15, 0.0)], [0.075, 0.066, 0.055], 9), "wood", OLD_WOOD, phase=0.2)
    m.add(lathe([(0.10, 0), (0.105, 0.02), (0.0, 0.11)], 9).move(0.03, 2.13, 0), "wood", DARK_WOOD)
    for i, (y, yaw, l, tag) in enumerate(((1.86, 0.10, 0.92, "board_a"), (1.50, -0.16, 0.84, "board_b"))):
        s = 1 if i == 0 else -1
        out = [(-0.16, -0.125), (l - 0.16, -0.115), (l, 0.0), (l - 0.17, 0.12), (-0.15, 0.13)]
        b = extrude(out, 0.036, bevel=0.007).move(0, 0, 0.055)
        b.uv = b.pos[:, :2] + rng.uniform(0, 5, 2)
        if s < 0:
            b.scale(-1, 1, 1)
        b.rot_z(0.03 * (1 - 2 * i)).rot_y(yaw).move(0.02, y, 0)
        m.add(b, "wood", GREY_WOOD * (1.1 if i else 0.98), phase=i * 0.4)
        c = V(s * l * 0.42, 0, 0.095)
        cy, sy = np.cos(yaw), np.sin(yaw)
        m.mark(tag, (0.02 + c[0] * cy + c[2] * sy, y + c[0] * 0.03 * (1 - 2 * i), -c[0] * sy + c[2] * cy), yaw + np.pi)
        m.add(lash((0.02, y, 0), (0.02, 1, 0), 0.075, 2, 0.012, 9), "rope", OLD_ROPE)
    for i in range(4):
        a = i * 1.7 + 0.3
        q = rubble((0.13, 0.12, 0.11), 80 + i).move(np.cos(a) * 0.13, 0.02, np.sin(a) * 0.13)
        masonry(m, q, mossy(C.stone, 0.6, i))
    m.solid_cylinder((0, 0, 0), 0.09, 2.1)
    m.save(far=0.6)


def post_with_lantern(m, at, h=2.6, side=(1, 0, 0), foot=0.35, rng=None, energy=1.2, reach=9.0, seed=0):
    """a leaning post, a bracket with a curl of iron, a paper lantern"""
    rng = rng or np.random.default_rng(seed)
    a, s = V(*at), norm(side)
    lean = V(rng.uniform(-0.03, 0.03), 0, rng.uniform(-0.03, 0.03))
    top = a + V(0, h, 0) + lean
    m.add(timber([a - V(0, foot, 0), a + V(0, h * 0.5, 0) + lean * 0.3, top], 0.115, 0.115, 0.022, up=(0.02, 0, 1), rng=rng, taper=0.86), "wood", OLD_WOOD)
    m.add(facet(lathe([(0, 0), (0.105, 0), (0.115, 0.02), (0.02, 0.085), (0, 0.085)], 8), 4, np.pi / 4).at(top - V(0, 0.01, 0)), "wood", DARK_WOOD)
    arm = top - V(0, 0.20, 0)
    end = arm + s * 0.52 + V(0, 0.055, 0)
    m.add(timber(np.array([arm - s * 0.16, arm + s * 0.2 + V(0, 0.01, 0), end]), 0.055, 0.075, 0.012, rng=rng), "wood", OLD_WOOD * 0.95)
    m.add(timber(np.array([top - V(0, 0.60, 0) + s * 0.04, top - V(0, 0.42, 0) + s * 0.14, arm + s * 0.34 - V(0, 0.01, 0)]), 0.045, 0.045, 0.01, up=np.cross(s, (0, 1, 0)), rng=rng), "wood", OLD_WOOD * 0.9)
    m.add(lash(arm + V(0, 0.0, 0), (0, 1, 0), 0.082, 3, 0.011, 9), "rope", OLD_ROPE)
    hook = end - s * 0.05 - V(0, 0.035, 0)
    lantern(m, hook, 0.165, 0.38, phase=rng.uniform(0, 1), string=0.10, energy=energy, reach=reach)


def lantern_post():
    m = Model("lantern_post")
    post_with_lantern(m, (0, 0, 0), 2.6, seed=3)
    for i in range(5):
        a = i * TAU / 5 + 0.3
        q = rubble((0.14, 0.13, 0.12), 90 + i).move(np.cos(a) * 0.14, 0.02, np.sin(a) * 0.14)
        masonry(m, q, mossy(C.stone, 0.6, i))
    m.solid_cylinder((0, 0, 0), 0.1, 2.6)
    m.save(far=0.6)


def lantern_string():
    """hangs along x between two hooks 6 m apart at y 0"""
    m = Model("lantern_string")
    P = hang((-3, 0, 0), (3, 0, 0), 0.55, 24)
    m.add(rope(P, 0.011, 5), "rope", C.tarred)
    for i in range(7):
        t = (i + 0.7) / 7.4
        at = P[0] + (P[-1] - P[0]) * t
        at[1] = -0.55 * 4 * t * (1 - t)
        s = (0.13, 0.115, 0.14, 0.12, 0.135, 0.115, 0.13)[i]
        lantern(m, at, s, s * (2.5 if i % 2 else 1.75), ribs=6, seg=12, phase=i / 7, string=0.07, tassel=i % 2 == 0, energy=0.5 if i % 2 == 0 else 0.0, reach=5)
    m.lamps = [l for l in m.lamps if l["energy"] > 0]
    for x in (-3, 3):
        a = np.linspace(0.3, TAU - 0.5, 9)
        m.add(tube(np.stack([x + np.cos(a) * 0.028, np.sin(a) * 0.028 + 0.0, 0 * a], 1), 0.007, 5), "metal", IRON, wear=0.8)
    m.save(far=0.3, floor=None)


# ---------------------------------------------------------------- yard and street


def bench_at(m, at=(0, 0, 0), yaw=0.0, l=1.5, rng=None):
    rng = rng or np.random.default_rng(5)
    parts = []
    for k, z in enumerate((-0.115, 0.115)):
        parts.append((beam((-l / 2 + rng.uniform(-0.02, 0.02), 0.45, z), (l / 2 + rng.uniform(-0.02, 0.02), 0.45 + rng.uniform(-0.006, 0.006), z), 0.215, 0.055, 0.012, rng=rng, sag=0.012, div=4), GREY_WOOD * (1.0 + 0.1 * k)))
    for s in (-1, 1):
        x = s * (l / 2 - 0.22)
        for z in (-1, 1):
            parts.append((beam((x, 0.42, z * 0.12), (x + s * 0.05, -0.04, z * 0.19), 0.065, 0.075, 0.012, up=(1, 0, 0), rng=rng), OLD_WOOD))
        parts.append((beam((x, 0.40, -0.2), (x, 0.40, 0.2), 0.07, 0.055, 0.012, rng=rng), OLD_WOOD))
        parts.append((beam((x + s * 0.03, 0.17, -0.17), (x + s * 0.03, 0.17, 0.17), 0.035, 0.045, 0.008, rng=rng), OLD_WOOD))
    parts.append((beam((-l / 2 + 0.2, 0.17, 0), (l / 2 - 0.2, 0.17, 0), 0.035, 0.05, 0.008, rng=rng), OLD_WOOD))
    for p, c in parts:
        m.add(p.rot_y(yaw).at(at), "wood", c)
    m.solid_box(V(*at) + V(0, 0.24, 0), (l, 0.48, 0.44), yaw)


def bench():
    m = Model("bench")
    bench_at(m)
    m.save(far=0.6)


def crate_at(m, at=(0, 0, 0), yaw=0.0, s=0.62, rng=None, lid=True):
    rng = rng or np.random.default_rng(6)
    out = []
    h, t = s * 0.86, 0.022
    n = 4
    for face in range(4):
        for i in range(n):
            y = h * (i + 0.5) / n
            e = s / 2 - t
            q = timber([(x, y, e) for x in (-e, -e + 0.075, e - 0.075, e)], t, h / n - rng.uniform(0.006, 0.014), 0.004, rng=rng)
            out.append((q.rot_y(face * np.pi / 2), GREY_WOOD * rng.uniform(0.78, 1.08)))
        for x in (-1, 1):
            q = beam((x * (s / 2 - 0.045), 0, s / 2), (x * (s / 2 - 0.045), h, s / 2), 0.075, 0.024, 0.005, up=(0, 0, 1), rng=rng)
            out.append((q.rot_y(face * np.pi / 2), OLD_WOOD))
    if lid:
        for i in range(n):
            x = -s / 2 + s * (i + 0.5) / n
            out.append((beam((x, h + 0.012, -s / 2 - 0.012), (x, h + 0.012 + rng.uniform(-0.004, 0.006), s / 2 + 0.012), s / n - 0.012, 0.024, 0.005, rng=rng), GREY_WOOD * rng.uniform(0.85, 1.1)))
        out.append((beam((-s / 2 + 0.02, h + 0.034, 0), (s / 2 - 0.02, h + 0.034, 0), 0.07, 0.022, 0.005, rng=rng), OLD_WOOD))
    out.append((box(s - 0.09, 0.02, s - 0.09).move(0, 0.04, 0), DARK_WOOD))
    for p, c in out:
        m.add(p.rot_y(yaw).at(at), "wood", c)
    m.solid_box(V(*at) + V(0, h / 2, 0), (s, h + 0.04, s), yaw)


def crate():
    m = Model("crate")
    crate_at(m)
    a = np.linspace(0, np.pi, 9)
    for s in (1, -1):
        m.add(tube(np.stack([np.cos(a) * 0.075, 0.33 - np.sin(a) * 0.075, 0 * a + s * 0.322], 1), 0.012, 5), "rope", OLD_ROPE)
    m.save(far=0.5)


def barrel():
    m = Model("barrel")
    rng = np.random.default_rng(8)
    n, h = 15, 0.86
    prof = lambda t: 0.255 + 0.065 * np.sin(np.pi * t)
    for i in range(n):
        t = np.linspace(0, 1, 6)
        P = np.stack([0 * t, t * h, prof(t)], 1)
        q = timber(P, TAU * 0.29 / n * 1.005, 0.03, 0.005, up=(0, 0, 1), rng=rng)
        q.pos[:, 0] *= prof(np.clip(q.pos[:, 1] / h, 0, 1)) / 0.29
        m.add(q.rot_y(i / n * TAU), "wood", tone(hexcol(0x7C664C), rng.uniform(0.82, 1.12)))
    a = np.arange(30) / 30 * TAU
    for y in (0.07, 0.27, 0.60, 0.79):
        r = prof(y / h) + 0.018
        m.add(tube(np.stack([np.cos(a) * r, 0 * a + y, np.sin(a) * r], 1), 0.021, 5, closed=True, oval=(1.2, 0.35)), "metal", blend(np.tile(IRON, (31 * 6, 1)), RUST, rng.uniform(0.2, 0.7, 31 * 6)), wear=0.9)
    for y, up in ((h - 0.045, 1), (0.04, -1)):
        for i in range(5):
            x = (i - 2) * 0.1
            l = np.sqrt(max(0.245**2 - (abs(x) + 0.03) ** 2, 0.01))
            m.add(beam((x, y, -l), (x, y, l), 0.098, 0.02, 0.004, rng=rng), "wood", tone(hexcol(0x7C664C), rng.uniform(0.7, 0.95)))
    m.solid_cylinder((0, 0, 0), 0.31, h)
    m.save(far=0.5)


def pot():
    m = Model("pot")
    belly = [tuple(q) for q in curve([(0.15, 0.02), (0.24, 0.13), (0.275, 0.24), (0.25, 0.35), (0.185, 0.42), (0.175, 0.44)], 3)]
    p = lathe([(0, 0), (0.13, 0)] + belly + [ (0.215, 0.47), (0.22, 0.485), (0.195, 0.49), (0.155, 0.44), (0.20, 0.36), (0.235, 0.24), (0.14, 0.06), (0, 0.05)], 28, 0.75)
    worn(p, 0.007, 4, 2)
    glaze, clay = hexcol(0x37433F), hexcol(0x7A5C46)
    drip = 0.17 + 0.05 * cloud(p.pos * [1, 0, 1], 6, 3)
    m.add(p, "paint", blend(np.tile(clay, (p.count, 1)), glaze, ease(-0.012, 0.012, p.pos[:, 1] - drip)), wear=0.5)
    m.solid_cylinder((0, 0, 0), 0.26, 0.48)
    m.save(far=0.4)


def pot_tall():
    m = Model("pot_tall")
    belly = [tuple(q) for q in curve([(0.135, 0.02), (0.18, 0.22), (0.232, 0.50), (0.226, 0.66), (0.155, 0.80), (0.105, 0.86)], 4)]
    p = lathe([(0, 0), (0.12, 0)] + belly + [ (0.105, 0.90), (0.14, 0.93), (0.135, 0.945), (0.10, 0.935), (0.08, 0.88), (0.085, 0.84), (0.0, 0.70)], 26, 0.75)
    worn(p, 0.008, 3, 6)
    a, b = hexcol(0x6E5B49), hexcol(0x43382E)
    m.add(p, "paint", blend(np.tile(a, (p.count, 1)), b, ease(0.42, 0.52, p.pos[:, 1] + 0.06 * cloud(p.pos, 5, 7))), wear=0.75)
    for y in (0.70, 0.735):
        t = np.arange(24) / 24 * TAU
        m.add(tube(np.stack([np.cos(t) * np.interp(y, (0.68, 0.80), (0.228, 0.153)), 0 * t + y, np.sin(t) * np.interp(y, (0.68, 0.80), (0.228, 0.153))], 1), 0.011, 5, closed=True), "rope", OLD_ROPE)
    m.solid_cylinder((0, 0, 0), 0.22, 0.94)
    m.save(far=0.4)


def basket_at(m, at=(0, 0, 0), r=0.24, h=0.32, rows=9, handle=True, color=None):
    color = hexcol(0x9C8358) if color is None else color
    n = 28
    a = np.arange(n) / n * TAU
    at = V(*at)
    for k in range(rows):
        t = k / (rows - 1)
        q = r * (0.72 + 0.34 * np.sin(t * 2.0)) * (1 + 0.035 * np.cos(a * n / 4 + k * np.pi))
        m.add(tube(np.stack([np.cos(a) * q, 0 * a + 0.02 + h * t, np.sin(a) * q], 1), h / rows * 0.66, 4, closed=True, oval=(1, 0.5)).at(at), "rope", tone(color, 0.8 + 0.25 * ((k * 7) % 5) / 5))
    t = np.linspace(0, 1, 5)
    m.add(lathe(np.stack([r * (0.70 + 0.34 * np.sin(t * 2.0)), 0.02 + h * t], 1), 14, 2).at(at), "rope", tone(color, 0.55))
    m.add(lathe(np.stack([r * (0.66 + 0.34 * np.sin(t * 2.0)), 0.02 + h * t], 1), 14, 2).invert().at(at), "rope", tone(color, 0.45))
    m.add(cylinder(r * 0.74, 0.02, 14).at(at), "rope", tone(color, 0.6))
    top = r * (0.72 + 0.34 * np.sin(2.0))
    m.add(tube(np.stack([np.cos(a) * top, 0 * a + h + 0.03, np.sin(a) * top], 1), 0.018, 6, closed=True).at(at), "wood", tone(color, 0.8))
    if handle:
        b = np.linspace(0, np.pi, 11)
        m.add(tube(np.stack([np.cos(b) * top, h + 0.02 + np.sin(b) * r * 1.0, 0 * b + 0.01], 1), 0.013, 6).at(at), "wood", tone(color, 0.75))


def basket():
    m = Model("basket")
    basket_at(m)
    m.solid_cylinder((0, 0, 0), 0.24, 0.32)
    m.save(far=0.4)


def sack():
    m = Model("sack")
    p = icosphere(3)
    u = p.pos.copy()
    y = u[:, 1]
    r = np.where(y < 0, 1.0, 1 - 0.80 * np.clip(y, 0, 1) ** 2.4)
    q = np.stack([u[:, 0] * r * 0.27, np.where(y < 0, y * 0.16, y * 0.44) + 0.15, u[:, 2] * r * 0.21], 1)
    a = np.arctan2(u[:, 2], u[:, 0])
    k = ease(0.35, 0.95, y) * 0.10 * np.cos(a * 9) + 0.05 * cloud(u, 2.2, 4)
    q[:, [0, 2]] *= (1 + k)[:, None]
    q[:, 1] = np.maximum(q[:, 1], 0.0)
    p.pos = q
    smooth_normals(p)
    p = box_uv(p).rot_z(0.07)
    c = hexcol(0xA8977A)
    m.add(p, "cloth", c * (0.95 + 0.12 * cloud(p.pos, 7, 2))[:, None])
    neck = lathe([(0.045, 0.555), (0.06, 0.575), (0.105, 0.66), (0.09, 0.66), (0.0, 0.59)], 18, 2)
    neck.bend(lambda q: q * np.stack([1 + 0.22 * np.cos(7 * np.arctan2(q[:, 2], q[:, 0])) * ease(0.57, 0.66, q[:, 1])] * 3, 1) * [1, 0, 1] + q * [0, 1, 0])
    m.add(neck.rot_z(0.07), "cloth", c)
    m.add(lash((-0.04, 0.565, 0), (-0.07, 1, 0), 0.053, 2, 0.01, 10), "rope", OLD_ROPE)
    m.solid_cylinder((0, 0, 0), 0.24, 0.5)
    m.save(far=0.4)


def fence():
    """2.4 m along x, posts at -1.2 and 0: pieces laid end to end share posts; finish a run with fence_post"""
    m = Model("fence")
    rng = np.random.default_rng(12)
    for x in (-1.2, 0.0):
        m.add(tube([(x, -0.35, 0), (x + rng.uniform(-0.02, 0.02), 0.5, 0), (x + rng.uniform(-0.03, 0.03), 1.05 + rng.uniform(-0.05, 0.05), rng.uniform(-0.03, 0.03))], [0.062, 0.058, 0.05], 8), "wood", OLD_WOOD, phase=rng.uniform())
    for y in (0.42, 0.84):
        for a, b in ((-1.24, 0.04), (-0.04, 1.24)):
            y0, y1 = y + rng.uniform(-0.03, 0.03), y + rng.uniform(-0.03, 0.03)
            m.add(tube(hang((a, y0, 0.055), (b, y1, 0.055), 0.015, 4), 0.032, 7), "wood", GREY_WOOD * rng.uniform(0.85, 1.05), phase=rng.uniform())
        for x in (-1.2, 0.0):
            m.add(lash((x, y, 0.02), (0.3, 1, 0), 0.066, 2, 0.011, 9), "rope", OLD_ROPE)
    m.solid_box((0, 0.5, 0), (2.4, 1.0, 0.14))
    m.save(far=0.5)


def fence_post():
    m = Model("fence_post")
    m.add(tube([(0, -0.35, 0), (0.01, 0.5, 0), (0.0, 1.06, 0.02)], [0.062, 0.058, 0.05], 8), "wood", OLD_WOOD)
    m.solid_cylinder((0, 0, 0), 0.07, 1.05)
    m.save(far=0.5)


def stone_wall():
    m = Model("stone_wall")
    rng = np.random.default_rng(14)
    c = hexcol(0x8E8C82)
    y, k = -0.12, 0
    for row, h in enumerate((0.27, 0.24, 0.22, 0.20)):
        d = 0.46 - row * 0.045
        x = -1.2
        while x < 1.19:
            w = rng.uniform(0.26, 0.52)
            if x + w > 1.0:
                w = 1.2 - x
            q = block(w - 0.012, h - 0.008, d + rng.uniform(-0.04, 0.04), 0.045, 0.028, 2.6, 40 + k)
            q.move(x + w / 2, y + h / 2, rng.uniform(-0.015, 0.015))
            masonry(m, q, mossy(c, 0.62, k), rng.uniform(0.78, 1.14))
            x += w
            k += 1
        y += h
    x = -1.2
    while x < 1.19:   # flat capping stones
        w = min(rng.uniform(0.42, 0.62), 1.2 - x)
        w = 1.2 - x if 1.2 - x - w < 0.2 else w
        q = block(w - 0.015, 0.085, 0.42, 0.028, 0.02, 2.4, 90 + k).rot_x(rng.uniform(-0.03, 0.03)).move(x + w / 2, y + 0.04, 0)
        masonry(m, q, mossy(c, 0.8, k), rng.uniform(0.9, 1.12))
        x += w
        k += 1
    m.add(box(2.38, 0.85, 0.24).move(0, 0.36, 0), "stone", tone(c, 0.35))
    m.solid_box((0, 0.44, 0), (2.4, 0.9, 0.44))
    m.save(far=0.6)


def stone_steps():
    """climbs towards -z: foot at z 1.5, y 0; head at z -1.5, y 1.2"""
    m = Model("stone_steps")
    rng = np.random.default_rng(15)
    c = hexcol(0x918F85)
    n = 8
    for i in range(n):
        z, y = 1.5 - (i + 0.5) * 3 / n, (i + 1) * 1.2 / n
        cut = rng.uniform(-0.28, 0.28)
        for a, b in ((-0.7, cut), (cut, 0.7)):
            q = block(b - a - 0.012, 0.21, 0.44, 0.022, 0.016, 2.4, i * 2 + (a < -0.6))
            q.move((a + b) / 2, y - 0.105 + rng.uniform(-0.008, 0.008), z + 0.01)
            masonry(m, q, mossy(c, 0.55, i, 3.5), rng.uniform(0.88, 1.12))
    for s in (-1, 1):
        for i in range(6):
            z = 1.4 - i * 0.55
            q = rubble((0.17, 0.19, 0.24), 100 + i + (s > 0) * 10).move(s * 0.80, (1.5 - z) * 0.4 - 0.02, z)
            masonry(m, q, mossy(c, 0.75, i), 0.9)
    m.add(Part([(-0.68, -0.1, 1.45), (0.68, -0.1, 1.45), (0.68, 1.0, -1.48), (-0.68, 1.0, -1.48)], np.tile(norm((0, 1, 0.37)), (4, 1)), [(0, 0), (1, 0), (1, 3), (0, 3)], [(0, 1, 2), (0, 2, 3)]), "stone", tone(c, 0.3))
    ramp(m, (0, 0.02, 1.72), (0, 1.2, -1.28), 1.5)
    m.solid_box((0, 1.0, -1.4), (1.5, 0.4, 0.26))
    m.save(far=0.6)


def wood_steps():
    """climbs towards -z like stone_steps, 1.2 m up in 2.4 m"""
    m = Model("wood_steps")
    rng = np.random.default_rng(16)
    for s in (-1, 1):
        m.add(beam((s * 0.55, -0.06, 1.28), (s * 0.55, 1.10, -1.2), 0.06, 0.24, 0.012, rng=rng), "wood", OLD_WOOD)
        m.add(beam((s * 0.50, -0.3, -1.05), (s * 0.50, 0.95, -1.05), 0.10, 0.10, 0.015, up=(0, 0, 1), rng=rng), "wood", OLD_WOOD)
    m.add(beam((-0.5, 0.35, -1.05), (0.5, 0.35, -1.05), 0.05, 0.09, rng=rng), "wood", OLD_WOOD)
    n = 6
    for i in range(n):
        z, y = 1.2 - (i + 0.5) * 2.4 / n, (i + 1) * 1.2 / n
        for k in (-1, 1):
            m.add(beam((-0.62 + rng.uniform(-0.015, 0.015), y - 0.025, z + k * 0.085), (0.62, y - 0.025 + rng.uniform(-0.005, 0.005), z + k * 0.085), 0.162, 0.048, 0.01, rng=rng, sag=0.008, div=2), "wood", GREY_WOOD * rng.uniform(0.85, 1.1))
    ramp(m, (0, 0.0, 1.42), (0, 1.2, -1.0), 1.25)
    m.solid_box((0, 1.1, -1.1), (1.25, 0.2, 0.22))
    m.save(far=0.6)


def well():
    m = Model("well")
    rng = np.random.default_rng(17)
    c = hexcol(0x8C8A80)
    y = -0.1
    for row, h in enumerate((0.26, 0.24, 0.22, 0.13)):
        n = 11 if row < 3 else 9
        top = row == 3
        for i in range(n):
            a0 = (i + 0.5 * (row % 2)) / n * TAU
            r0, r1 = (0.50, 0.86) if not top else (0.47, 0.92)
            q = lathe([(r0, 0), (r1 - 0.02, 0), (r1, 0.025), (r1, h - 0.035), (r1 - 0.03, h - 0.008), (r0 + 0.02, h - 0.008), (r0, h - 0.02), (r0, 0)], 3, start=a0 + 0.008, end=a0 + TAU / n - 0.008)
            worn(q.move(0, y, 0), 0.016, 3, 60 + row * 20 + i)
            masonry(m, q, mossy(c, 0.6, row * 20 + i), rng.uniform(0.8, 1.15))
        y += h
    m.add(lathe([(0.78, -0.1), (0.78, y - 0.03), (0.54, y - 0.03), (0.54, -0.1)], 20), "stone", tone(c, 0.25))
    m.add(cylinder(0.52, 0.02, 20).move(0, 0.12, 0), "paint", hexcol(0x101A1C), wear=0.0)
    for s in (-1, 1):
        m.add(beam((s * 0.98, -0.3, 0), (s * 0.94, 2.15, 0), 0.12, 0.12, 0.018, up=(0, 0, 1), rng=rng), "wood", OLD_WOOD)
        for z in (-1, 1):
            m.add(beam((s * 0.95, 1.62, z * 0.04), (s * 0.95, 2.02, z * 0.42), 0.05, 0.06, 0.01, rng=rng), "wood", OLD_WOOD)
    m.add(rod((-1.12, 1.52, 0), (1.12, 1.52, 0), 0.065, 10), "wood", GREY_WOOD)
    m.add(lash((0.0, 1.52, 0), (1, 0, 0), 0.08, 7, 0.013, 10), "rope", OLD_ROPE)
    m.add(tube([(1.12, 1.52, 0), (1.2, 1.52, 0), (1.21, 1.30, 0.0), (1.34, 1.30, 0)], 0.018, 6), "metal", IRON, wear=0.8)
    m.add(beam((-1.18, 2.36, 0), (1.18, 2.36, 0), 0.09, 0.10, 0.015, rng=rng), "wood", OLD_WOOD)
    for s in (-1, 1):
        m.add(beam((s * 0.94, 2.14, -0.5), (s * 0.94, 2.14, 0.5), 0.07, 0.08, 0.012, rng=rng), "wood", OLD_WOOD)
        m.add(beam((s * 0.94, 2.10, 0), (s * 0.94, 2.36, 0), 0.08, 0.08, up=(0, 0, 1), rng=rng), "wood", OLD_WOOD)
        for k in range(4):   # shingle boards, each lapped over the one below
            a, b = 0.62 - k * 0.155, 2.13 + k * 0.066
            n = 9
            for i in range(n):
                x = -1.2 + 2.4 * (i + 0.5 + 0.25 * (k % 2 - 0.5)) / n
                q = box(2.4 / n - 0.012, 0.022, 0.24, r=0.004, grain=2, skip="-y").rot_x(s * 0.42 + rng.uniform(-0.02, 0.02)).move(x, b + rng.uniform(-0.004, 0.004), s * a)
                m.add(q.shift_uv(*rng.uniform(0, 9, 2)), "wood", GREY_WOOD * rng.uniform(0.62, 0.98))
    m.add(beam((-1.24, 2.435, 0), (1.24, 2.435, 0), 0.16, 0.035, 0.01, rng=rng), "wood", DARK_WOOD)
    # the bucket sits on the rim
    b = V(0.30, y, 0.58)
    for i in range(11):
        t = np.linspace(0, 1, 2)
        q = timber(np.stack([0 * t, t * 0.26, 0.112 + 0.02 * t], 1), 0.072, 0.016, 0.003, up=(0, 0, 1), rng=rng).rot_y(i / 11 * TAU).at(b)
        m.add(q, "wood", tone(hexcol(0x86705A), rng.uniform(0.85, 1.1)))
    m.add(cylinder(0.105, 0.02, 11).at(b + V(0, 0.02, 0)), "wood", DARK_WOOD)
    for yy, r in ((0.05, 0.125), (0.20, 0.136)):
        t = np.arange(18) / 18 * TAU
        m.add(tube(np.stack([np.cos(t) * r, 0 * t + yy, np.sin(t) * r], 1), 0.009, 4, closed=True).at(b), "metal", IRON, wear=0.8)
    m.add(tube(curve([(0.0, 1.45, 0.07), (0.06, 1.2, 0.2), (0.22, 1.20, 0.5), (0.30, y + 0.42, 0.58), (0.42, y + 0.26, 0.58)], 5), 0.012, 5), "rope", OLD_ROPE)
    m.solid_cylinder((0, 0, 0), 0.9, y + 0.05)
    m.mark("bucket", b + V(0, 0.2, 0))
    m.save(far=0.8)


def woodpile():
    m = Model("woodpile")
    rng = np.random.default_rng(18)
    k = 0
    for row in range(6):
        n = 11 - (row % 2) - (row > 3) * 2
        for i in range(n):
            x = (i - (n - 1) / 2) * 0.165 + rng.uniform(-0.01, 0.01)
            y = 0.10 + row * 0.142
            r, l = rng.uniform(0.066, 0.084), 0.30 + rng.uniform(-0.03, 0.03)
            z = rng.uniform(-0.03, 0.03)
            seg = 7
            if rng.uniform() < 0.45:   # split logs
                q = lathe([(0, 0), (r * 1.25, 0), (r * 1.25, 2 * l), (0, 2 * l)], 4, start=0, end=np.pi)
                q.merge(Part([(-r * 1.25, 0, 0), (r * 1.25, 0, 0), (r * 1.25, 2 * l, 0), (-r * 1.25, 2 * l, 0)], np.tile([0, 0, -1], (4, 1)), [(0, 0), (0, 0.2), (2 * l, 0.2), (2 * l, 0)], [(0, 2, 1), (0, 3, 2)])).move(0, 0, -r * 0.4)
                q.rot_y(rng.uniform(0, TAU))
            else:
                q = cylinder(r, 2 * l, seg, r * 0.93).rot_y(rng.uniform(0, 1))
            side = np.abs(q.nrm[:, 1]) < 0.5
            q.uv = np.where(side[:, None], q.uv[:, ::-1], q.uv * 0.2) + rng.uniform(0, 9, 2)
            col = np.where(side[:, None], hexcol(0x5B4C3F) * rng.uniform(0.75, 1.15), hexcol(0xB4945F) * rng.uniform(0.7, 1.0))
            q.move(0, -l, 0).rot_x(np.pi / 2).move(x, y, z)
            m.add(q, "wood", col, phase=k * 0.13 % 1)
            k += 1
    for s in (-1, 1):
        m.add(beam((s * 0.97, -0.25, 0.12), (s * 1.0, 1.12, 0.12), 0.08, 0.08, up=(0, 0, 1), rng=rng), "wood", OLD_WOOD)
        m.add(beam((s * 0.97, -0.25, -0.16), (s * 1.0, 1.05, -0.16), 0.08, 0.08, up=(0, 0, 1), rng=rng), "wood", OLD_WOOD)
        m.add(beam((-0.9, 0.012, s * 0.2), (0.9, 0.012, s * 0.2), 0.09, 0.06, rng=rng), "wood", DARK_WOOD)
    m.solid_box((0, 0.46, 0), (2.0, 0.95, 0.62))
    m.save(far=0.5)


def wheel(r=0.42, spokes=10, rng=None):
    out = []
    a = np.arange(30) / 30 * TAU
    out.append((tube(np.stack([0 * a, np.cos(a) * r, np.sin(a) * r], 1), 0.036, 6, closed=True, oval=(1.0, 0.75), up=(1, 0, 0)), "wood", OLD_WOOD))
    out.append((tube(np.stack([0 * a, np.cos(a) * (r + 0.032), np.sin(a) * (r + 0.032)], 1), 0.026, 4, closed=True, oval=(1.0, 0.35), up=(1, 0, 0)), "metal", IRON))
    for i in range(spokes):
        t = i / spokes * TAU
        out.append((beam((0, np.cos(t) * 0.05, np.sin(t) * 0.05), (0, np.cos(t) * (r - 0.02), np.sin(t) * (r - 0.02)), 0.026, 0.04, 0.007, up=(1, 0, 0), rng=rng), "wood", GREY_WOOD * 0.95))
    out.append((lathe([(0, -0.09), (0.055, -0.09), (0.075, -0.03), (0.075, 0.03), (0.055, 0.09), (0, 0.09)], 12).rot_z(np.pi / 2), "wood", DARK_WOOD))
    return out


def cart():
    """a hand cart, its shafts resting on the ground towards -z"""
    m = Model("cart")
    rng = np.random.default_rng(19)
    tilt, h = 0.115, 0.56
    T = lambda p: p.rot_x(-tilt).move(0, h, 0)
    for s in (-1, 1):
        for p, k, c in wheel(0.42, 10, rng):
            m.add(p.move(s * 0.62, 0.455, 0.12), k, c, wear=0.85 if k == "metal" else 0)
        m.add(T(beam((s * 0.40, 0, 0.92), (s * 0.40, 0, -0.9), 0.07, 0.09, rng=rng)), "wood", OLD_WOOD)
        m.add(T(timber(curve([(s * 0.40, 0, -0.8), (s * 0.38, 0.02, -1.35), (s * 0.33, 0.05, -1.95)], 3), 0.055, 0.06, 0.016, rng=rng, taper=0.75)), "wood", OLD_WOOD)
        for y in (0.13, 0.27):
            m.add(T(beam((s * 0.47, y, 0.95), (s * (0.47 + 0.01), y, -0.80), 0.03, 0.11, 0.007, rng=rng)), "wood", GREY_WOOD * rng.uniform(0.85, 1.08))
        for z in (-0.72, 0.1, 0.86):
            m.add(T(beam((s * 0.435, -0.03, z), (s * 0.44, 0.35, z), 0.045, 0.055, 0.008, up=(0, 0, 1), rng=rng)), "wood", OLD_WOOD)
    for i in range(9):
        z = -0.78 + i * 0.205
        m.add(T(beam((-0.47, 0.055, z), (0.47, 0.055, z), 0.195, 0.028, 0.006, rng=rng)), "wood", GREY_WOOD * rng.uniform(0.8, 1.1))
    for y in (0.13, 0.27):
        m.add(T(beam((-0.47, y, -0.80), (0.47, y, -0.80), 0.03, 0.11, 0.007, rng=rng)), "wood", GREY_WOOD)
    m.add(rod((-0.72, 0.455, 0.12), (0.72, 0.455, 0.12), 0.035, 8), "wood", DARK_WOOD)
    m.add(T(rod((-0.36, 0.05, -1.86), (0.36, 0.05, -1.86), 0.022, 8)), "wood", GREY_WOOD)
    m.solid_box((0, 0.55, 0.08), (1.3, 0.9, 1.8), 0.0)
    m.save(far=0.8)


# ---------------------------------------------------------------- keepsakes: small things with a world inside


def seat_stone(m, seed, r=0.34, h=0.16):
    """the mossy stone a keepsake stands on. Its top is flat at height h"""
    p = icosphere(3)
    rng = np.random.default_rng(seed)
    q = p.pos * [1.12, 0.95, 1.0]
    for _ in range(9):
        a = rng.uniform(0, TAU)
        n, d = norm([np.cos(a), rng.uniform(-0.2, 0.35), np.sin(a)]), rng.uniform(0.80, 0.98)
        q -= n * np.maximum(q @ n - d, 0)[:, None]
    q[:, 1] = np.where(q[:, 1] > 0.5, 0.5 + (q[:, 1] - 0.5) * 0.06, q[:, 1])
    q *= (1 + 0.05 * cloud(p.pos, 2.4, seed))[:, None]
    k = h / 0.52
    p.pos = q * [r, k, r]
    p = box_uv(smooth_normals(p))
    m.add(p, "stone", mossy(hexcol(0x86857A), 0.95, seed, 7)(p))
    rng = np.random.default_rng(seed)
    for i in range(3):
        a = rng.uniform(0, TAU)
        s = rng.uniform(0.05, 0.09)
        q = rubble((s, s, s), seed * 7 + i).move(np.cos(a) * r * 1.15, 0.01, np.sin(a) * r * 1.15)
        m.add(q, "stone", mossy(hexcol(0x86857A), 0.8, i)(q))
    m.solid_cylinder((0, 0, 0), r * 0.95, h + 0.35)
    return h


def bubble(m, r, at, seed, count=8):
    """a few bubbles caught in the glass"""
    rng = np.random.default_rng(seed)
    for _ in range(count):
        d = norm(rng.normal(size=3))
        s = r * rng.uniform(0.012, 0.028)
        m.add(sphere(s, 6, 4).scale(1, 1.4, 1).at(V(*at) + d * r * 0.985), "glass", C.celadon, wear=1.0)


GLASS = hexcol(0xA9CDB6)


def bottle():
    m = Model("bottle")
    h = seat_stone(m, 3)
    p = lathe([(0, 0.0), (0.13, 0.0), (0.185, 0.02), (0.218, 0.075), (0.226, 0.15), (0.212, 0.23), (0.165, 0.30), (0.095, 0.35), (0.066, 0.385), (0.060, 0.45), (0.074, 0.465), (0.076, 0.49), (0.058, 0.50)], 32, 2)
    worn(p, 0.006, 4, 3)
    m.add(p.move(0, h, 0), "glass", GLASS, wear=0.0)
    inner = lathe([(0.15, 0.03), (0.205, 0.10), (0.208, 0.20), (0.15, 0.29)], 24, 2).move(0, h, 0).invert()
    m.add(inner, "glass", GLASS, wear=0.3)
    bubble(m, 0.21, (0, h + 0.15, 0), 5, 7)
    m.add(lathe([(0, 0.45), (0.050, 0.45), (0.058, 0.50), (0.063, 0.545), (0.055, 0.56), (0, 0.562)], 12).move(0, h, 0).rot_z(0.0), "wood", hexcol(0xA88560))
    m.add(lash((0, h + 0.405, 0), (0, 1, 0), 0.071, 4, 0.0085, 14), "rope", OLD_ROPE)
    m.add(tube(curve([(0.075, h + 0.40, 0.02), (0.13, h + 0.33, 0.05), (0.175, h + 0.26, 0.07), (0.19, h + 0.20, 0.09)], 4), 0.006, 5), "rope", OLD_ROPE)
    tag = box(0.055, 0.085, 0.004).rot_x(-0.25).rot_y(1.0).move(0.205, h + 0.16, 0.10)
    m.add(tag, "paper", PAPER * 0.8)
    m.mark("inside", (0, h + 0.03, 0))
    m.save(far=0.4)


def shell():
    m = Model("shell")
    h = seat_stone(m, 9, 0.33, 0.15)
    # a nautilus: the tube grows by the same share with every turn, its mouth looks forward and up
    turns, grow = 2.35, 3.05
    n, s = 96, 20
    a = np.linspace(0, turns * TAU, n + 1)
    size = grow ** ((a - a[-1]) / TAU)
    R0, w0 = 0.215, 0.200
    c = np.stack([0 * a, -np.sin(a) * R0 * size * 1.0, -np.cos(a) * R0 * size], 1)
    T = norm(np.gradient(c, axis=0))
    out = norm(c)
    b = np.linspace(0, TAU, s + 1)
    ripple = 1 + 0.012 * np.cos(a * 26)
    ring_ = c[:, None] + (out[:, None] * np.cos(b)[None, :, None] * 1.06 + V(1, 0, 0)[None, None] * np.sin(b)[None, :, None] * 0.86) * (w0 * size * ripple)[:, None, None]
    uv = np.stack([np.repeat(a[:, None] * 0.12, s + 1, 1), np.repeat(b[None], n + 1, 0) * 0.1], -1)
    p = smooth_normals(Part(ring_, ring_ * 0, uv, _grid(s + 1, n + 1)))
    if (p.nrm[:s] * (p.pos[:s] - c[0])).sum() < 0:
        p.invert()
    inner = p.clone()
    keep = (inner.idx // (s + 1)).min(1) > n * 0.72
    inner.idx = inner.idx[keep]
    inner.pos = inner.pos - inner.nrm * 0.008
    inner.invert()
    t = np.repeat(np.arange(n + 1) / n, s + 1)
    around = np.tile(np.cos(b), n + 1)
    stripe = ease(0.1, 0.5, np.sin(np.repeat(a, s + 1) * 6.5 + around * 1.3) + 0.35 * cloud(p.pos, 9, 4)) * ease(0.94, 0.72, t) * ease(-0.45, 0.35, around)
    col = blend(np.tile(PORCELAIN, (p.count, 1)), hexcol(0xA66E45), stripe * 0.75)
    spin = lambda q: q.rot_x(-0.55).move(0, h + 0.375, 0.01)
    m.add(spin(p), "paint", col, wear=0.12)
    m.add(spin(inner), "paint", hexcol(0xE9DED6), wear=0.0)
    e = ring_[-1]
    m.add(spin(tube(e[:-1], 0.0075, 5, closed=True)), "paint", hexcol(0xEFE6DA), wear=0.05)
    mouth = c[-1] - T[-1] * 0.05
    q = spin(Part([mouth], [T[-1]], [(0, 0)], np.zeros((0, 3), int)))
    m.mark("inside", q.pos[0] - V(0, 0.06, 0), 0.0)
    m.save(far=0.3)


def teacup():
    m = Model("teacup")
    h = seat_stone(m, 15, 0.36, 0.15)
    glaze = hexcol(0xC9D8CB)
    saucer = lathe([(0, 0.0), (0.13, 0.0), (0.14, 0.012), (0.22, 0.03), (0.30, 0.062), (0.302, 0.07), (0.22, 0.045), (0.12, 0.025), (0, 0.024)], 32, 0.9)
    m.add(worn(saucer.move(0, h, 0), 0.004, 3, 1), "paint", glaze * 0.96, wear=0.1)
    y = h + 0.024
    cup = lathe([(0, 0.0), (0.105, 0.0), (0.112, 0.03), (0.105, 0.04), (0.17, 0.085), (0.232, 0.18), (0.262, 0.30), (0.276, 0.40), (0.279, 0.408), (0.270, 0.410), (0.254, 0.30), (0.222, 0.19), (0.16, 0.10), (0, 0.075)], 40, 0.9)
    worn(cup, 0.006, 3, 5)
    band = lambda q: blend(blend(np.tile(glaze, (len(q), 1)), hexcol(0x4F6F86), ease(0.006, 0.002, np.abs(q[:, 1] - 0.345 + 0.008 * np.sin(np.arctan2(q[:, 2], q[:, 0]) * 9)))), hexcol(0x8C6E4A), ease(0.398, 0.405, q[:, 1]))
    c = band(cup.pos)
    # a mended crack: gold where it once broke
    a = np.arctan2(cup.pos[:, 2], cup.pos[:, 0])
    m.add(cup.move(0, y, 0), "paint", c, wear=0.08)
    prof = lambda t: np.interp(t, (0.085, 0.18, 0.30, 0.40), (0.17, 0.232, 0.262, 0.276))
    crack = curve([(0.9, 0.405), (0.98, 0.34), (0.86, 0.27), (0.95, 0.20), (0.90, 0.13)], 4)
    m.add(tube([(np.cos(q) * (prof(t) + 0.001), y + t, np.sin(q) * (prof(t) + 0.001)) for q, t in crack], 0.0045, 5), "metal", C.gold, wear=0.1)
    crack = curve([(0.90, 0.30), (1.08, 0.27), (1.22, 0.29)], 4)
    m.add(tube([(np.cos(q) * (prof(t) + 0.001), y + t, np.sin(q) * (prof(t) + 0.001)) for q, t in crack], 0.0035, 5), "metal", C.gold, wear=0.1)
    m.mark("inside", (0, y + 0.23, 0))
    m.save(far=0.4)


def music_box():
    m = Model("music_box")
    h = seat_stone(m, 21, 0.36, 0.14)
    rng = np.random.default_rng(4)
    w, d, t = 0.44, 0.34, 0.15
    lacquer = hexcol(0x2C3A3A)
    m.add(box(w, t, d, r=0.012, seg=2).move(0, h + 0.025 + t / 2, 0), "paint", lacquer, wear=0.45)
    for y in (h + 0.03, h + 0.025 + t - 0.005):
        m.add(box(w + 0.03, 0.022, d + 0.03, r=0.008).move(0, y, 0), "wood", hexcol(0x6B4E36))
    for x in (-1, 1):
        for z in (-1, 1):
            m.add(sphere(0.026, 8, 6).move(x * w * 0.44, h + 0.018, z * d * 0.42), "metal", C.brass, wear=0.4)
    top = h + 0.025 + t + 0.006
    m.add(lathe([(0.175, 0), (0.18, 0.012), (0.165, 0.03), (0.150, 0.03), (0.150, 0.01), (0, 0.008)], 32).move(0, top, 0), "metal", C.brass, wear=0.4)
    dome = lathe([(0.158, 0.012), (0.160, 0.10), (0.156, 0.18), (0.130, 0.262), (0.075, 0.315), (0, 0.332)], 32, 2)
    m.add(dome.move(0, top, 0), "glass", GLASS, wear=0.0)
    m.add(sphere(0.016, 8, 6).move(0, top + 0.345, 0), "metal", C.brass, wear=0.4)
    bubble(m, 0.155, (0, top + 0.12, 0), 8, 5)
    # the crank, and a comb of brass teeth on the front
    m.add(tube([(w / 2, h + 0.11, 0), (w / 2 + 0.06, h + 0.11, 0), (w / 2 + 0.065, h + 0.19, 0.03), (w / 2 + 0.065, h + 0.195, 0.03), (w / 2 + 0.11, h + 0.195, 0.03)], 0.008, 6), "metal", C.brass, wear=0.4)
    m.add(sphere(0.02, 8, 6).move(w / 2 + 0.125, h + 0.195, 0.03), "wood", hexcol(0x6B4E36))
    m.add(box(0.27, 0.075, 0.006).move(0, h + 0.10, -d / 2 - 0.001), "paint", tone(lacquer, 0.4), wear=0.2)
    for i in range(13):
        x = -0.12 + i * 0.02
        l = 0.06 - i * 0.0025
        m.add(box(0.012, l, 0.006, r=0.002).move(x, h + 0.135 - l / 2, -d / 2 - 0.007), "metal", C.brass, wear=0.3)
    m.mark("inside", (0, top + 0.015, 0))
    m.save(far=0.35)


# ---------------------------------------------------------------- things people want


def scroll_case():
    """lies along x"""
    m = Model("scroll_case")
    p = lathe([(0, -0.24), (0.040, -0.24), (0.046, -0.235), (0.046, -0.15), (0.043, -0.147), (0.043, 0.147), (0.046, 0.15), (0.046, 0.235), (0.040, 0.24), (0, 0.24)], 18)
    k = np.abs(p.pos[:, 1])
    m.add(p.rot_z(np.pi / 2).move(0, 0.047, 0), "paint", np.where(k[:, None] > 0.1475, hexcol(0x5B4630), hexcol(0x2E4454)), wear=0.55)
    for x in (-0.15, 0.15):
        m.add(lash((x, 0.047, 0), (1, 0, 0), 0.047, 2, 0.004, 14), "rope", OLD_ROPE)
    m.add(tube(curve([(-0.15, 0.09, 0), (-0.08, 0.07, 0.05), (0.0, 0.012, 0.10), (0.08, 0.05, 0.06), (0.15, 0.09, 0)], 5), 0.0045, 5), "rope", OLD_ROPE)
    m.add(sphere(0.012, 8, 6).move(0.24, 0.047, 0).scale(1.0, 1, 1), "metal", C.brass, wear=0.4)
    m.save(far=0.2)


def letter():
    """an envelope lying on the ground, 24 cm wide"""
    m = Model("letter")
    p = patch(8, 6, lambda u, v: ((u - 0.5) * 0.24, 0.006 + 0.012 * (2 * u - 1) ** 2 + 0.004 * np.sin(v * 5), (0.5 - v) * 0.15), thick=0.004)
    c = hexcol(0xDCCDA8)
    m.add(p, "paper", c, glow=0.0)
    lift = 0.012
    flap = Part([(-0.12, 0.020, -0.075), (0.12, 0.020, -0.075), (0.0, 0.011, 0.012)], np.tile([0, 1, 0], (3, 1)), [(0, 0), (0.24, 0), (0.12, 0.09)], [(0, 2, 1)])
    m.add(flap, "paper", c * 0.86, glow=0.0)
    m.add(lathe([(0, 0), (0.017, 0), (0.018, 0.003), (0.012, 0.005), (0, 0.004)], 12).move(0, 0.012, 0.008), "paint", C.indigo, wear=0.4)
    for i in range(3):
        m.add(box(0.05 - i * 0.012, 0.0012, 0.004).move(0.055, 0.0165 - i * 0.001, 0.035 + i * 0.012), "paint", hexcol(0x33302C), wear=0.6)
    m.save(ao=False)


def kite():
    """flies nose up, its face to -z; the origin is where the string is tied"""
    m = Model("kite")
    red, pale = C.vermilion, hexcol(0xE7DCC0)
    def sail(u, v):
        w = np.interp(v, (0, 0.30, 0.62, 0.86, 1.0), (0.03, 0.17, 0.44, 0.30, 0.02))
        x = (u - 0.5) * 2 * w
        return x, (v - 0.55) * 0.86, 0.10 * (np.abs(x) / 0.44) ** 1.5 + 0.02 * np.cos(u * np.pi * 4) * (1 - v)
    p = patch(20, 20, sail)
    x, y = np.abs(p.pos[:, 0]), p.pos[:, 1]
    k = np.maximum(ease(0.028, 0.016, np.abs(np.hypot(x, y - 0.08) - 0.115)), ease(0.045, 0.035, np.hypot(x, y - 0.08)))
    m.add(p, "cloth", blend(np.tile(red, (p.count, 1)), pale, k), sway=0.10)
    bamboo = hexcol(0xB49A62)
    m.add(rod((0, -0.47, -0.006), (0, 0.40, -0.006), 0.0075, 6), "wood", bamboo)
    a = np.linspace(0, 1, 13)
    X, Y, Z = sail(a, 0.62 + 0 * a)
    m.add(tube(np.stack([X, Y, Z - 0.008], 1), 0.0065, 5), "wood", bamboo)
    t = np.linspace(0, 1, 26)
    for s, l, f in ((-1, 1.5, 0.0), (1, 1.25, 0.6)):
        P = np.stack([s * 0.02 + s * 0.10 * t + 0.10 * np.sin(t * 7 + f) * t, -0.47 - l * t, 0.10 * np.sin(t * 5 + 1 + f) * t + 0.35 * t * t], 1)
        q = ribbon(P, 0.045, (1, 0, 0.2), 0.6)
        m.add(q, "cloth", np.where((np.floor(np.repeat(t, 2) * 7) % 2 == 0)[:, None], red, pale), sway=np.repeat(0.1 + 0.9 * t, 2), phase=f)
    m.save(ao=False, lods=False)


def bell():
    """hangs from its loop at y 0; 0.5 m tall"""
    m = Model("bell")
    bronze = hexcol(0x6F7253)
    p = lathe([(0.148, -0.50), (0.163, -0.50), (0.170, -0.485), (0.160, -0.46), (0.153, -0.40), (0.149, -0.385), (0.147, -0.28), (0.150, -0.27), (0.143, -0.255), (0.138, -0.18), (0.120, -0.115), (0.08, -0.08), (0, -0.07)], 32, 0.7)
    col = lambda q: blend(blend(np.tile(bronze, (len(q), 1)), hexcol(0x4F8272), ease(0.0, 0.5, cloud(q, 7, 3))), C.brass * 0.8, ease(-0.475, -0.49, q[:, 1]))
    m.add(p, "metal", col, wear=0.6)
    m.add(lathe([(0, -0.10), (0.10, -0.13), (0.125, -0.2), (0.135, -0.38), (0.148, -0.50)][::-1], 24, 2).invert(), "metal", tone(bronze, 0.35), wear=0.8)
    for row, y in enumerate((-0.215, -0.185)):
        for i in range(16):
            r = 0.142 - row * 0.004
            m.add(sphere(0.0095, 6, 4).move(0, y, r).rot_y((i + 0.5 * row) / 16 * TAU), "metal", bronze * 0.9, wear=0.5)
    m.add(tube(curve([(-0.05, -0.08, 0), (-0.045, -0.02, 0), (0, 0.0, 0), (0.045, -0.02, 0), (0.05, -0.08, 0)], 5), 0.015, 7), "metal", bronze, wear=0.6)
    m.add(tube(np.array([(0, -0.10, 0), (0.0, -0.44, 0.0)]), 0.006, 5), "metal", IRON, wear=0.8)
    m.add(sphere(0.032, 10, 7).move(0, -0.455, 0), "metal", IRON, wear=0.8)
    m.add(tube(np.array([(0, -0.48, 0), (0.0, -0.60, 0.0)]), 0.004, 5), "rope", OLD_ROPE)
    m.add(box(0.075, 0.20, 0.004).move(0, -0.70, 0), "wood", GREY_WOOD)
    m.save(far=0.3, floor=None)


def wind_chime():
    """hangs from y 0: a glass bell with a paper tongue, and four bamboo pipes"""
    m = Model("wind_chime")
    m.add(tube([(0, 0, 0), (0, -0.10, 0)], 0.004, 5), "rope", OLD_ROPE)
    m.add(facet(lathe([(0, -0.10), (0.02, -0.105), (0.10, -0.14), (0.105, -0.15), (0.09, -0.152), (0, -0.14)][::-1], 16), 4), "wood", DARK_WOOD)
    for i, l in enumerate((0.36, 0.31, 0.27, 0.23)):
        a = (i + 0.5) / 4 * TAU
        x, z = np.cos(a) * 0.085, np.sin(a) * 0.085
        m.add(tube([(x, -0.15, z), (x, -0.22, z)], 0.0025, 4), "rope", OLD_ROPE)
        q = lathe([(0.009, -l), (0.0145, -l), (0.0145, -l * 0.52), (0.0165, -l * 0.5), (0.0145, -l * 0.48), (0.0145, 0), (0, 0)], 9)
        q.uv = q.uv[:, ::-1]
        m.add(q.move(x, -0.22, z), "wood", hexcol(0xAF9A63) * (0.85 + 0.07 * i))
    m.add(tube([(0, -0.14, 0), (0, -0.62, 0)], 0.0025, 4), "rope", OLD_ROPE)
    m.add(cylinder(0.034, 0.012, 14).move(0, -0.42, 0), "wood", DARK_WOOD)
    t = np.linspace(0, 1, 7)
    m.add(ribbon(np.stack([0 * t, -0.62 - 0.22 * t, 0.01 * np.sin(t * 4)], 1), 0.06, (1, 0, 0), 1.0), "cloth", hexcol(0xD9D3BE), sway=np.repeat(t, 2) * 0.5)
    m.save(far=0.2, floor=None)


ALL = {f.__name__: f for f in (stone_lamp, beacon, vista_stone, ring_stone, signpost, lantern_post, lantern_string, bench, crate, barrel, pot, pot_tall, basket, sack,
                               fence, fence_post, stone_wall, stone_steps, wood_steps, well, woodpile, cart, bottle, shell, teacup, music_box, scroll_case, letter,
                               kite, bell, wind_chime)}
if __name__ == "__main__":
    for k in sys.argv[1:] or ALL:
        ALL[k]()
