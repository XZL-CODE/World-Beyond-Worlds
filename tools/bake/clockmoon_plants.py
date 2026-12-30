"""What grows on Clockmoon Ridge, under snow: firs, birches, red plums, bushes, bent bamboo; and ice, and the stones of the hot springs.

    python3 clockmoon_plants.py              bake them all
    python3 clockmoon_plants.py fir plum     only some

Snow that is heaped up is a part of its own (material clockmoon_snow), so that dark boughs show under white shoulders."""
import sys

import numpy as np

from kit import C, Model, Part, _grid, hexcol, icosphere, norm, smooth_normals, tube
from noise import fbm
from rocks import boulder, crag
from trees import BLADE, OVAL, Tree, finish, leaves

SNOW = np.array([0.80, 0.84, 0.90])
NEEDLE, NEEDLE_TIP = hexcol(0x16262A), hexcol(0x3A5450)
STAR = [((1.0 if i % 2 == 0 else 0.62) * np.sin(i * np.pi / 5), 0.5 + 0.5 * (1.0 if i % 2 == 0 else 0.62) * np.cos(i * np.pi / 5)) for i in range(10)]


def heap(model, part, sway=0.0, shade=1.0):
    model.add(part, "clockmoon_snow", SNOW, sway=sway, shade=shade)


# ---------------------------------------------------------------- firs


def boughs(rng, h, spread, droop, bare, tiers, per):
    """every bough of one fir: foot, direction, length, rise, droop"""
    out = []
    for i in range(tiers):
        q = i / (tiers - 1)
        y = h * (bare + (0.95 - bare) * q ** 0.88)
        l = h * spread * (1 - q) ** 0.82 * (0.72 + 0.28 * min(1, 5 * q + 0.35)) + 0.16
        n = max(4, round(per * (1 - 0.45 * q)))
        start = rng.uniform(0, 6.28)
        for k in range(n):
            a = start + 2 * np.pi * k / n + rng.uniform(-0.25, 0.25)
            out.append((y + rng.uniform(-0.25, 0.25) * h / tiers, a, l * rng.uniform(0.72, 1.18), 0.30 * q + rng.uniform(-0.05, 0.12), droop * rng.uniform(0.75, 1.3) * (1.1 - 0.5 * q)))
    return out


def bough(b, t):
    """points along a bough, t from 0 at the trunk to 1 at the tip"""
    y, a, l, rise, droop = b
    out = l * t
    return np.stack([np.cos(a) * out, y + l * (rise * t - droop * t**1.7), np.sin(a) * out], -1)


def width_at(l, t):
    return l * 0.34 * np.sin(np.pi * np.clip(0.14 + 0.80 * t, 0, 1)) ** 0.8 + 0.05


def sprays(bs, n, rng, fat=1.0):
    """needle sprays along both sides of every bough, hanging a little"""
    at, d, size, tone = [], [], [], []
    for b in bs:
        t = (np.arange(n) + rng.uniform(0.1, 0.9, n)) / n
        t = 0.10 + 0.92 * t
        p = bough(b, t)
        a = b[1]
        for s in (-1, 1):
            turn = a + s * rng.uniform(0.55, 1.15, n)
            fall = rng.uniform(0.42, 0.88, n)
            at.append(p - [0, 0.02, 0])
            d.append(np.stack([np.cos(turn), -fall, np.sin(turn)], -1))
            size.append(width_at(b[2], t) * rng.uniform(0.85, 1.35, n) + 0.10)
            tone.append(rng.uniform(0.75, 1.25, n))
        tip = bough(b, np.array([0.93]))
        at.append(tip)
        d.append(np.array([[np.cos(a), -0.35, np.sin(a)]]))
        size.append(np.array([0.16 * b[2] + 0.12]))
        tone.append(np.array([1.1]))
    at, d, size, tone = np.vstack(at), norm(np.vstack(d)), np.concatenate(size), np.concatenate(tone)
    m = len(at)
    side = norm(np.cross(d, [0, 1, 0]))
    up = np.cross(side, d)
    w = (0.20 * size * fat)[:, None]
    # a leaf-shaped blade folded along its middle, saw-edged by its neighbours
    pos = np.stack([at, at + d * size[:, None] * 0.45 + side * w - up * w * 0.4, at + d * size[:, None], at + d * size[:, None] * 0.45 - side * w - up * w * 0.4], 1)
    idx = (np.array([(0, 1, 2), (0, 2, 3)])[None] + np.arange(m)[:, None, None] * 4).reshape(-1, 3)
    n = np.repeat(norm(up * 0.8 + d * 0.55), 4, 0)
    part = Part(pos.reshape(-1, 3), n, np.tile([[0, 0], [0.5, 0], [1, 0.5], [0.5, 1]], (m, 1)), idx)
    along = np.tile([0.0, 0.5, 1.0, 0.5], m)
    return part, along, np.repeat(tone, 4), np.repeat(np.arange(m), 4)


def cushions(bs, nu, nv, rng, seed, fat=1.0):
    """the snow each bough carries: a loaf that follows it, thick in the middle, lumpy, hanging over the edge, which is bitten and never straight"""
    out = Part()
    for i, b in enumerate(bs):
        t = np.linspace(0.06, 0.97, nu + 1)
        p = bough(b, t)
        a = b[1]
        side = np.array([-np.sin(a), 0, np.cos(a)])
        v = np.linspace(-1, 1, nv + 1)
        pillow = np.abs(np.sin(np.pi * (t * b[2] * 0.95 + 0.37 * i))) ** 0.7                       # it slid and settled in cushions, narrow between them
        w = width_at(b[2], t) * 0.98 * fat * (0.66 + 0.44 * pillow) * np.sqrt(1.02 - np.linspace(0, 1, nu + 1) ** 2.4)
        end = np.sin(np.pi * np.clip(t * 0.93 + 0.05, 0, 1)) ** 0.5
        thick = (0.08 + 0.10 * b[2]) * end * (0.85 + 0.25 * pillow)
        lump = np.array([[1 + 0.55 * fbm(q * 2.3 * b[2] + i * 3.1, u * 1.4 + seed, 2, 9) for u in v] for q in t])
        g = p[:, None] + side * (v[None] * w[:, None] * (0.62 + 0.50 * lump))[..., None]
        g[..., 1] += thick[:, None] * (1 - np.abs(v[None]) ** 2.4) * (0.55 + 0.45 * lump) - (np.abs(v[None]) ** 2) * w[:, None] * 0.42 * (0.55 + 0.45 * lump) + 0.05
        out.merge(Part(g.reshape(-1, 3), np.zeros((g.shape[0] * g.shape[1], 3)), np.zeros((g.shape[0] * g.shape[1], 2)), _grid(nv + 1, nu + 1)))
    out = smooth_normals(out)
    return out if out.nrm[:, 1].mean() > 0 else out.flip().warp(lambda p: p)


def skirt(y, r, fall, points, seed, inner=0.12, cut=0.28):
    """a jagged cone: one tier of boughs seen from far away"""
    rng = np.random.default_rng(seed)
    a = np.linspace(0, 2 * np.pi, points * 2 + 1)
    rr = np.where(np.arange(points * 2 + 1) % 2 == 0, 1.0, 1.0 - cut) * r
    jig = rng.uniform(0.86, 1.14, points * 2 + 1)
    jig[-1] = jig[0]
    rr = rr * jig
    ring = np.stack([np.cos(a) * rr, y - fall * rr / r, np.sin(a) * rr], -1)
    top = np.stack([np.cos(a) * inner * r, np.full_like(a, y + 0.10 * r), np.sin(a) * inner * r], -1)
    pos = np.vstack([top, ring])
    k = len(a)
    n = norm(np.stack([np.cos(a), np.full_like(a, 1.0), np.sin(a)], -1))
    p = Part(pos, np.vstack([n, n]), np.zeros((2 * k, 2)), _grid(k, 2))
    e = p.pos[p.idx]
    return p if np.cross(e[:, 1] - e[:, 0], e[:, 2] - e[:, 0])[:, 1].mean() > 0 else p.flip()


def fir(name, seed, h, spread, droop, bare=0.10, tiers=11, per=8):
    rng = np.random.default_rng(seed)
    bs = boughs(rng, h, spread, droop, bare, tiers, per)
    lean = rng.uniform(-0.02, 0.02, 2)
    spine = np.stack([lean[0] * h * np.linspace(0, 1, 9) ** 2 * 0, np.linspace(-0.5, h * 0.985, 9), 0 * np.linspace(0, 1, 9)], -1)
    models = []
    for lv in range(3):
        m = Model(name if lv == 0 else f"{name}.{lv}")
        g = np.random.default_rng(seed + 1)
        rad = 0.021 * h * (1 - np.linspace(0, 1, 9)) ** 0.8 + 0.02
        rad[0] *= 1.5
        m.add(tube(spine, rad, (9, 6, 4)[lv], caps=False), "clockmoon_bark", C.bark * 1.25)
        if lv < 2:          # snow blown up against the foot: the trunk grows out of it and is not cut off by it
            drift = icosphere(2 - lv)
            drift.pos = drift.pos * [0.050 * h + 0.42, 0.028 * h + 0.24, 0.044 * h + 0.36] * np.array([1 + 0.3 * fbm(v[0] * 1.6 + seed, v[2] * 1.6, 2, 4) for v in drift.pos])[:, None] + [0.06, -0.05, -0.04]
            heap(m, smooth_normals(drift))
        if lv < 2:
            some = bs if lv == 0 else [(y, a, l * 1.12, r, d) for y, a, l, r, d in bs[::2]]
            part, along, tone, which = sprays(some, (10, 5)[lv], g, (1.0, 1.9)[lv])
            high = np.clip(part.pos[:, 1] / h, 0, 1)
            out = np.hypot(part.pos[:, 0], part.pos[:, 2]) / (h * spread * (1.05 - high) + 0.3)
            col = (NEEDLE + (NEEDLE_TIP - NEEDLE) * along[:, None]) * tone[:, None]
            m.add(part, "clockmoon_leaf", col, wear=0.16 + 0.42 * along, glow=0.25, sway=0.25 + 0.5 * high, phase=(which * 0.618) % 1, shade=np.clip(0.30 + 0.75 * out, 0.3, 1))
            loaf = cushions(some, (10, 4)[lv], (4, 2)[lv], g, seed, (1.0, 1.3)[lv])
            heap(m, loaf, shade=np.clip(0.55 + 0.6 * np.hypot(loaf.pos[:, 0], loaf.pos[:, 2]) / (h * spread), 0.55, 1))
        else:
            for i in range(7):
                q = i / 6.6
                y = h * (bare + 0.10 + (0.86 - bare) * q)
                r = h * spread * (1 - q) ** 0.82 * g.uniform(0.88, 1.08) + 0.12
                tilt = g.uniform(-0.10, 0.10, 2)
                sides = [skirt(0, r, r * (droop * 0.9 + 0.25), 7, seed + i, cut=0.38),
                         skirt(0.042 * h * (1 - 0.6 * q), r * g.uniform(0.74, 0.95), r * 0.85 * (droop * 0.8 + 0.2), 7, seed + i * 3, cut=0.42)]
                for p in sides:
                    p.rot_x(tilt[0]).rot_z(tilt[1]).move(0, y, 0)
                m.add(sides[0], "clockmoon_leaf", NEEDLE * 1.25, wear=0.2, glow=0.1, sway=0.2, shade=0.62)
                heap(m, sides[1])
        knob = icosphere(1 if lv < 2 else 0)
        knob.pos = knob.pos * [0.09, 0.26, 0.09] + [0, h * 0.985, 0]
        heap(m, knob)
        models.append(m)
    finish(models, (0, 34, 100))


def firs():
    fir("clockmoon_fir_0", 21, 13.0, 0.235, 0.55, 0.09, 12, 8)
    fir("clockmoon_fir_1", 22, 10.0, 0.290, 0.62, 0.07, 10, 8)
    fir("clockmoon_fir_2", 23, 16.0, 0.190, 0.60, 0.14, 14, 7)
    fir("clockmoon_fir_3", 24, 7.5, 0.330, 0.50, 0.04, 8, 8)
    fir("clockmoon_fir_4", 25, 14.0, 0.250, 0.78, 0.26, 11, 7)


# ---------------------------------------------------------------- bare trees and blossom


def birch(name, seed, h, lean):
    rng = np.random.default_rng(seed)
    t = np.linspace(0, 1, 16)
    trunk = np.column_stack([lean * h * t**1.6 + 0.10 * np.sin(t * 5 + seed), -0.4 + (0.86 * h + 0.4) * t, 0.12 * np.sin(t * 4.1 + 2 * seed)])
    pads = []
    for i in range(8):
        q = 0.42 + 0.58 * i / 7
        c = np.array([np.interp(q, t, trunk[:, k]) for k in range(3)])
        a, far = rng.uniform(0, 6.28) + i * 2.4, h * 0.20 * (1.15 - q)
        pads.append((c + [np.cos(a) * far, h * 0.10, np.sin(a) * far], (h * 0.13, h * 0.12, h * 0.13)))
    T = Tree(trunk, pads, food=26, first=6, step=0.26, kill=0.42, tip=0.0065, pipe=2.1, seed=seed)
    models = []
    for lv in range(3):
        m = Model(name if lv == 0 else f"{name}.{lv}")
        g = np.random.default_rng(seed)
        T.wood(m, C.birch * 0.95, thinnest=(0, 0.011, 0.018)[lv], sides=(0.62, 0.5, 0.35)[lv], skip=(1, 2, 3)[lv], rough=0.05, flare=0.35, height=h)
        # the trunk is white with dark scars, twigs are dark red-brown
        done = []
        for p, col, aux, shade in m.bins["bark"]:
            scar = np.array([fbm(q[0] * 1.5 + seed, q[1] * 5.5, 2, 4) for q in p.pos])
            thick = np.ptp(p.uv[:, 1]) > 0.18
            col = np.where((scar > 0.16)[:, None], hexcol(0x2B2624), col) if thick else np.broadcast_to(hexcol(0x4A3532), col.shape)
            done.append((p, col, aux, shade))
        m.bins["clockmoon_bark"] = done
        del m.bins["bark"]
        if lv > 0:
            # far twigs are a mist of long thin blades
            n = (0, 90, 44)[lv]
            tips = T.P[g.choice(np.where(T.r < 0.012)[0], n)]
            part, _, which = leaves(tips - [0, 0.2, 0], g.uniform(0.7, 1.3, n) * (1, 0.8, 1.3)[lv], g.normal(size=(n, 3)), BLADE, seed, 0.2)
            part.pos[:, 1] += 0.25 * np.abs(part.pos[:, 1] - tips[which][:, 1])
            part.nrm = norm(part.nrm * 0.3 + [0, 1, 0])
            m.add(part, "clockmoon_leaf", hexcol(0x6A5650), wear=0.5, glow=0.3, sway=0.3)
        models.append(m)
    finish(models, (0, 30, 90))


def plum(name, seed, trunk, pads, flowers, scale, tip=0.006, food=30, far=(0, 45, 150)):
    T = Tree(trunk, pads, food=food, first=5, step=0.17, kill=0.32, tip=tip, pipe=2.25, seed=seed)
    twigs = np.where((T.r < 0.022) & (T.P[:, 1] > 1.2))[0]
    deep, bright, pale = hexcol(0xB01C48), hexcol(0xEC4C78), hexcol(0xF6A6B8)
    models = []
    for lv, (count, fat, shape) in enumerate([(flowers, 1.0, STAR), (flowers // 3, 1.7, OVAL), (flowers // 10, 3.0, OVAL)]):
        m = Model(name if lv == 0 else f"{name}.{lv}")
        T.wood(m, hexcol(0x3A2F30), thinnest=(0, 0.012, 0.03)[lv], sides=(0.9, 0.55, 0.4)[lv], skip=(1, 2, 3)[lv], rough=0.3, flare=1.0, height=7)
        m.bins["clockmoon_bark"] = m.bins.pop("bark")
        r = np.random.default_rng(seed)
        k = r.choice(twigs, count)
        at = T.P[k] + r.normal(0, 1, (count, 3)) * [0.12, 0.09, 0.12]
        _, q, out = T.pad_of(at)
        part, along, which = leaves(at, r.uniform(0.075, 0.125, count) * fat, norm(out * 0.7 + [0, 0.35, 0]), shape, seed + 1, 0.7)
        part.nrm = norm(part.nrm * 0.45 + out[which] * 0.55 + [0, 0.2, 0])
        u = r.uniform(0, 1, count)
        c = deep + (bright - deep) * np.clip(u / 0.75, 0, 1)[:, None]
        c = np.where((u > 0.93)[:, None], pale, c)
        shade = np.clip(0.66 + 0.34 * q[:, 1] + 0.15 * np.hypot(q[:, 0], q[:, 2]), 0.35, 1)[which]
        m.add(part, "clockmoon_leaf", c[which], wear=0.0, glow=0.9, sway=0.5, phase=r.uniform(0.0, 0.5, count)[which], shade=shade)
        # a little snow caught in the crown
        seat = np.where((T.r < 0.03) & (T.P[:, 1] > 1.2))[0]
        home = T.pad_of(T.P[seat])[0]
        for j in range(len(T.pads)):
            mine = seat[home == j]
            if len(mine) == 0:
                continue
            for i in r.choice(mine, (6, 3, 1)[lv]):
                b = icosphere((2, 1, 0)[lv])
                s = r.uniform(0.05, 0.10) * (1, 1.3, 2.0)[lv]
                d = norm((T.P[i] - T.P[max(T.parent[i], 0)]) * [1, 0, 1] + [1e-4, 0, 0])      # it lies along its twig
                k = np.array([1 + 0.35 * fbm(v[0] * 1.9 + i, v[2] * 1.9, 2, 6) for v in b.pos])[:, None]
                q = b.pos * [2.4 * s, 0.75 * s, 1.0 * s] * k
                b.pos = np.stack([q[:, 0] * d[0] - q[:, 2] * d[2], q[:, 1], q[:, 0] * d[2] + q[:, 2] * d[0]], -1) + T.P[i] + [0, 0.35 * s, 0]
                heap(m, smooth_normals(b))
        for ps in m.bins.values():
            for p, *_ in ps:
                p.pos *= scale
        models.append(m)
    finish(models, far)


def plums():
    plum("clockmoon_great_plum", 611,
         [(0, -0.4, 0), (0.12, 0.35, 0.05), (0.42, 0.95, 0.10), (0.38, 1.5, 0.22), (0.02, 2.0, 0.20), (-0.22, 2.5, 0.0), (-0.05, 3.0, -0.18), (0.3, 3.5, -0.1)],
         [((0.6, 6.1, 0), (1.7, 0.75, 1.6)), ((-1.9, 5.2, 0.9), (1.5, 0.6, 1.3)), ((2.6, 5.3, -0.5), (1.7, 0.6, 1.5)), ((0.4, 4.9, -2.4), (1.6, 0.55, 1.2)),
          ((0.5, 4.7, 2.5), (1.7, 0.5, 1.3)), ((4.1, 3.9, 1.0), (1.5, 0.45, 1.2)), ((-3.3, 3.7, -0.8), (1.4, 0.45, 1.1)), ((2.7, 3.4, -2.8), (1.2, 0.4, 1.0))],
         5000, 1.7, tip=0.0088)
    for i, bend in enumerate((0.5, -0.8)):
        plum(f"clockmoon_plum_{i}", 640 + i,
             [(0, -0.3, 0), (0.1 * bend, 0.3, 0.05), (0.42 * bend, 0.75, 0.1), (0.35 * bend, 1.15, 0.15), (0.62 * bend, 1.6, 0.0), (0.5 * bend, 2.05, -0.1)],
             [((0.6 * bend, 3.5, 0), (0.9, 0.5, 0.9)), ((-0.7, 2.9, 0.5), (0.9, 0.4, 0.8)), ((1.3, 3.0, -0.3), (0.95, 0.4, 0.85)), ((0.2, 2.7, -1.2), (0.85, 0.35, 0.7)),
              ((0.5, 2.5, 1.3), (0.9, 0.35, 0.75))], 1200, 1.25, far=(0, 32, 100))


# ---------------------------------------------------------------- low growth


def bush(name, seed, r):
    rng = np.random.default_rng(seed)
    pads = [(np.array([0, 0.36 * r, 0]), np.array([r, 0.55 * r, r]))]
    for _ in range(3):
        a, d, s = rng.uniform(0, 6.28), rng.uniform(0.6, 0.95) * r, rng.uniform(0.45, 0.7) * r
        pads.append((np.array([np.cos(a) * d, s * 0.34, np.sin(a) * d]), np.array([s, s * 0.62, s])))
    models = []
    for lv, (count, fat) in enumerate([(620, 1.0), (200, 1.7), (50, 3.0)]):
        m = Model(name if lv == 0 else f"{name}.{lv}")
        g = np.random.default_rng(seed)
        k = g.integers(0, len(pads), count)
        d = norm(g.normal(size=(count, 3)) * [1, 0.7, 1] + [0, 0.1, 0])
        c, q = np.array([c for c, _ in pads])[k], np.array([q for _, q in pads])[k]
        at = c + d * q * g.uniform(0.9, 1.06, (count, 1))
        ok = at[:, 1] > 0.02
        at, d, n = at[ok], d[ok], int(ok.sum())
        part, along, which = leaves(at, g.uniform(0.09, 0.15, n) * fat, norm(d + [0, 0.2, 0]), OVAL, seed + 3, 0.5)
        part.nrm = norm(part.nrm * 0.4 + d[which] * 0.8)
        m.add(part, "clockmoon_leaf", (NEEDLE * 1.3 + (hexcol(0x4E5C46) - NEEDLE) * along[:, None]) * g.uniform(0.75, 1.2, n)[which][:, None], wear=0.45 * along, glow=0.3, sway=0.1,
              phase=g.uniform(0, 1, n)[which], shade=np.clip(0.45 + 0.6 * at[:, 1] / r, 0.4, 1)[which])
        for i, (c, q) in enumerate(pads):
            core = icosphere((2, 1, 1)[lv])
            core.pos = core.pos * q * 0.88 + c
            m.add(core, "clockmoon_leaf", NEEDLE * 0.7, shade=0.5)
            cap = icosphere((2, 1, 1)[lv])
            k2 = np.array([1 + 0.30 * fbm(v[0] * 1.7 + i * 5 + seed, v[2] * 1.7, 2, 6) for v in cap.pos])
            cap.pos = cap.pos * [0.93, 0.62, 0.93] * k2[:, None] * q + c + [0, q[1] * 0.52, 0]
            heap(m, smooth_normals(cap))
        models.append(m)
    finish(models, (0, 22, 70))


def bamboo(name, seed, culms=11, h=6.4):
    rng = np.random.default_rng(seed)
    arcs = []
    for i in range(culms):
        a = rng.uniform(-1.1, 1.1) if i % 4 else rng.uniform(0, 6.28)
        foot = np.array([rng.normal(0, 0.45), 0, rng.normal(0, 0.6)])
        l, bend = h * rng.uniform(0.75, 1.15), rng.uniform(0.8, 1.75)
        t = np.linspace(0, 1, 15)
        turn = bend * t**1.7
        step = l / 14
        x, y = np.cumsum(np.sin(turn)) * step, np.cumsum(np.cos(turn)) * step
        arcs.append((np.stack([foot[0] + np.cos(a) * (x - x[0]), y - y[0] - 0.2, foot[2] + np.sin(a) * (x - x[0])], -1), l))
    models = []
    for lv in range(3):
        m = Model(name if lv == 0 else f"{name}.{lv}")
        g = np.random.default_rng(seed + 5)
        for i, (P, l) in enumerate(arcs):
            Q = P[:: (1, 2, 3)[lv]] if lv else P
            w = np.linspace(0.042, 0.010, len(Q)) * (1, 1.1, 1.5)[lv]
            m.add(tube(Q, w, (6, 4, 3)[lv], caps=False), "clockmoon_bark", hexcol(0x6F8152) * g.uniform(0.8, 1.2), sway=0.3)
            n = (70, 24, 8)[lv]
            q = g.uniform(0.38, 1.0, n) * (len(P) - 1)
            at = np.stack([np.interp(q, np.arange(len(P)), P[:, k]) for k in range(3)], -1) + g.normal(0, 0.16, (n, 3)) * [1, 0.6, 1]
            part, along, which = leaves(at, g.uniform(0.20, 0.34, n) * (1, 1.5, 2.6)[lv], norm(g.normal(size=(n, 3)) * [1, 0.4, 1] + [0, 0.5, 0]), BLADE, seed + i, 0.35)
            part.pos[:, 1] -= 0.10 * along
            m.add(part, "clockmoon_leaf", (hexcol(0x2C3F2B) + (hexcol(0x66784A) - hexcol(0x2C3F2B)) * along[:, None]) * g.uniform(0.8, 1.2, n)[which][:, None], wear=0.62 * along, glow=0.5,
                  sway=0.6, phase=g.uniform(0, 1, n)[which], shade=0.85)
            R = P[6:] + [0, 0.05, 0]
            load = np.sin(np.linspace(0.25, np.pi, len(R))) ** 0.7 * 0.11 * np.array([1 + 0.7 * fbm(k * 0.9, i * 3.3, 2, 8) for k in range(len(R))]) + 0.012
            heap(m, tube(R[:: (1, 2, 4)[lv]], load[:: (1, 2, 4)[lv]], (6, 4, 3)[lv], caps=False, oval=(0.62, 1.5)), sway=0.3)
        models.append(m)
    finish(models, (0, 28, 90))


# ---------------------------------------------------------------- ice and stone


def spike(x, z, top, length, r, seed, seg=7, rings=7):
    """one icicle hanging from top, ribbed where water froze ring by ring"""
    t = np.linspace(0, 1, rings)
    rad = r * (1 - t) ** 0.75 * np.array([1 + 0.22 * fbm(q * 9 + seed, seed * 0.7, 2, 3) for q in t]) + 0.002
    return tube(np.stack([x + 0.05 * length * np.sin(t * 2 + seed) * t, top - length * t, np.full_like(t, z)], -1), rad, seg, caps=False)


ICE, ICE_DEEP = hexcol(0xBFD6E2), hexcol(0x6C97B4)


def icicles():
    """2.4 m of icicles that hang from y 0, for eaves and ledges. x runs along the edge"""
    rng = np.random.default_rng(71)
    models = []
    for lv in range(2):
        m = Model("clockmoon_icicles" if lv == 0 else "clockmoon_icicles.1")
        g = np.random.default_rng(71)
        for i in range(26):
            x = -1.2 + 2.4 * (i + g.uniform(0, 1)) / 26
            l = 0.12 + 0.75 * g.uniform() ** 2.2 * (0.5 + 0.5 * np.cos(x * 2.4))
            p = spike(x, g.normal(0, 0.03), 0.03, l, 0.016 + 0.040 * l, i * 1.7, (7, 4)[lv], (7, 3)[lv])
            m.add(p, "clockmoon_ice", ICE_DEEP + (ICE - ICE_DEEP) * np.clip(-p.pos[:, 1:2] / 0.6, 0, 1), wear=0.0)
        lip = icosphere((3, 1)[lv])
        lip.pos = lip.pos * [1.28, 0.07, 0.13] + [0, 0.05, 0]
        heap(m, lip)
        models.append(m)
    finish(models, (0, 25))


# the cliff the icefall hangs on, as clockmoon.py lays it: how far back its face stands (z) every 1.5 m up from the foot; a row for every 2 m from x -14 to 14
CLIFF = np.array([
    [-1.6, -1.9, -2.1, -2.7, -6.2, -7.1, -7.6, -8.1, -9.0, -11.0, -11.7],
    [-1.4, -1.7, -2.0, -2.7, -6.7, -7.6, -8.0, -8.4, -9.0, -10.7, -11.4],
    [-0.8, -1.2, -1.6, -2.0, -6.8, -7.4, -7.8, -8.1, -8.9, -9.6, -10.3],
    [-0.8, -1.5, -2.0, -2.6, -5.3, -5.6, -6.0, -6.4, -6.7, -7.1, -7.7],
    [-1.0, -2.0, -2.4, -2.9, -3.4, -3.8, -4.0, -4.3, -4.6, -4.9, -6.3],
    [-1.0, -1.6, -2.0, -2.4, -2.8, -3.2, -3.6, -3.9, -4.2, -4.5, -6.3],
    [-0.7, -1.1, -1.5, -2.0, -2.4, -2.9, -3.2, -3.5, -3.9, -4.3, -6.3],
    [-0.8, -1.4, -1.8, -2.3, -2.9, -3.2, -3.5, -3.7, -4.0, -4.3, -6.3],
    [-1.0, -1.6, -2.1, -2.6, -3.0, -3.4, -3.7, -3.9, -4.2, -4.5, -6.3],
    [-1.4, -2.2, -2.6, -2.9, -3.3, -3.7, -3.9, -4.1, -4.4, -4.8, -6.3],
    [-1.8, -2.8, -3.3, -3.7, -4.2, -4.5, -4.7, -5.0, -5.3, -5.6, -6.4],
    [-1.4, -2.2, -2.8, -4.5, -5.0, -5.4, -5.8, -6.1, -6.5, -7.5, -8.1],
    [-2.0, -2.4, -2.7, -7.2, -7.6, -7.8, -8.0, -8.5, -9.1, -9.4, -9.9],
    [-2.7, -3.0, -3.5, -7.8, -8.2, -8.6, -8.9, -9.5, -10.6, -10.9, -11.3],
    [-3.7, -4.1, -6.1, -8.1, -8.5, -8.9, -9.3, -9.6, -10.9, -11.3, -11.6]])


def cliff_z(x, y):
    i, j = np.clip((np.asarray(x) + 14) / 2, 0, 13.999), np.clip(np.asarray(y) / 1.5, 0, 9.999)
    a, b = i.astype(int), j.astype(int)
    f, g = i - a, j - b
    return (CLIFF[a, b] * (1 - g) + CLIFF[a, b + 1] * g) * (1 - f) + (CLIFF[a + 1, b] * (1 - g) + CLIFF[a + 1, b + 1] * g) * f


def icefall():
    """a waterfall that froze: it comes over the edge of a cliff 15 m high, under the snow, and falls towards +z; the foot of the cliff is at the origin.
    Narrow and in two arms above, wide and heaped below, with rock between the strands and smaller falls from the ledges beside it"""
    g = np.random.default_rng(83)
    runs = []       # x at the top, x at the foot, from y, to y, half its width, how far it stands off the rock, does it come over the edge, seed

    def fall(n, tops, feet, top, low, wide, off, over, ragged=0.15):
        for k in range(n):
            u = (k + g.uniform(0.1, 0.9)) / n
            x = np.interp(u, [0, 1], tops)
            y = top + g.uniform(-0.2, 0.1) if over else top + ragged * (np.sin(x * 1.1 + top) + g.uniform(-0.7, 0.7))        # no two begin at one height
            runs.append((x, np.interp(u, [0, 1], feet) + g.normal(0, 0.15), y, g.uniform(*low), g.uniform(*wide), g.uniform(*off), over, g.uniform(0, 99)))

    # the body: broad and thick. Then what ran down over it: thin, of every length
    fall(6, (-2.9, 0.1), (-4.6, 1.9), 15, (-0.4, -0.2), (0.62, 0.95), (0.0, 0.2), True)
    fall(2, (2.7, 3.9), (2.6, 4.6), 15, (-0.4, 0.8), (0.42, 0.58), (0.0, 0.1), True)
    fall(26, (-3.6, 0.8), (-5.4, 2.6), 15, (-0.4, 11.0), (0.14, 0.36), (0.25, 0.55), True)
    fall(11, (2.2, 4.6), (1.8, 5.8), 15, (0.0, 11.5), (0.12, 0.30), (0.1, 0.4), True)
    # new curtains where the rock steps forward
    fall(15, (-4.3, 1.3), (-5.3, 2.0), 9.2, (-0.3, 6.6), (0.14, 0.42), (0.40, 0.75), False, 1.3)
    fall(17, (-4.6, 5.2), (-5.9, 6.2), 5.0, (-0.4, 2.4), (0.16, 0.50), (0.30, 0.85), False, 1.1)
    # beside it, from ledge to ledge
    fall(9, (-9.2, -6.6), (-9.0, -6.3), 11.6, (5.0, 10.4), (0.10, 0.34), (0.0, 0.2), False)
    fall(13, (-12.6, -7.2), (-12.4, -7.0), 4.5, (-0.3, 3.7), (0.10, 0.36), (0.0, 0.25), False)
    fall(7, (6.6, 8.6), (6.8, 8.4), 13.2, (6.5, 12.0), (0.10, 0.32), (0.0, 0.2), False)
    fall(9, (6.8, 11.4), (6.9, 11.2), 3.1, (-0.3, 2.3), (0.10, 0.30), (0.0, 0.2), False)
    # icicles that hang free from the bulges: x, y, z, length
    drips = []
    for _ in range(110):
        r = runs[g.integers(8, len(runs))]
        q = g.uniform(0, 0.8)
        y = r[2] + (r[3] - r[2]) * q
        if y > 1.6:
            x = r[0] + (r[1] - r[0]) * (r[2] - y) / max(r[2], 1) + g.normal(0, 0.25)
            drips.append((x, y, cliff_z(x, y) + r[5] + r[4] * 0.5, min(g.uniform(0.5, 1.0) ** 2 * 2.6, y * 0.6)))
    foot = [(g.uniform(-5.6, 4.6), g.uniform(0.9, 1.7), g.uniform(0, 1)) for _ in range(11)]

    models = []
    for lv in range(3):
        m = Model("clockmoon_icefall" if lv == 0 else f"clockmoon_icefall.{lv}")

        def colour(q):
            """white where it froze thin and late, blue in the depth of it"""
            t = 0.55 + 0.30 * np.sin(q[:, 1:2] * 0.9 + q[:, :1] * 1.7) + 0.35 * np.sin(q[:, 1:2] * 2.3 + q[:, :1] * 0.8)
            return ICE_DEEP + (ICE - ICE_DEEP) * np.clip(t, 0, 1)

        for k, (x0, x1, top, low, r, off, over, seed) in enumerate(runs):
            if lv == 2 and k >= 8 and r < 0.2:
                continue        # finer than a pixel from there on
            if low < 0.4 and abs(x1) > 6:
                low -= 1.3      # the ground falls away there
            n = max(5, round((top - low) * (1.9, 1.0, 0.4)[lv]))
            y = np.linspace(top - 0.9 if over else top, low, n)
            x = x0 + (x1 - x0) * ((top - y) / max(top, 1)) ** 0.8 + 0.30 * np.sin(y * 0.55 + seed * 0.4)
            z = cliff_z(x, y) + off
            z = np.maximum.accumulate(z)                                                 # water falls: never back under itself
            t = np.linspace(0, 1, n)
            lump = np.array([1 + 0.55 * fbm(q * 0.55 + seed, seed * 0.7, 2, 3) for q in y])      # it froze shelf upon shelf
            down = low < 0.4
            w = r * lump * (0.72 + 0.75 * t ** 1.5 if down else np.clip((1 - t) * 1.35, 0, 1) ** 0.7) + 0.004
            P = np.stack([x, y, z], -1)
            if over:            # out from under the snow and round the edge
                P = np.vstack([[[x0, 15.10, -7.4], [x0, 15.12, -6.4], [x0, 14.95, -5.6]], P])
                w = np.concatenate([[0.8 * w[0], 0.85 * w[0], 0.95 * w[0]], w])
            else:
                P = np.vstack([P[:1] + ([0, 0.45, -0.9] if abs(x0) < 6 else [0, 0.02, -0.7]), P])
                w = np.concatenate([[0.35 * w[0]], w])
            m.add(tube(P, w, ((12, 7, 5) if r > 0.4 else (9, 6, 4))[lv], caps=False, oval=(0.62, 1.12), up=(0, 0.6, 1)), "clockmoon_ice", colour, shade=0.8 if k < 8 else 1.0)
        for i, (x, y, z, l) in enumerate(drips[:: (1, 2, 5)[lv]]):
            m.add(spike(x, z, y, l, 0.03 + 0.055 * l * (1, 1.3, 2)[lv], i * 2.3, (7, 5, 3)[lv], (7, 4, 3)[lv]), "clockmoon_ice", colour)
        # what splashed and froze: a slope of ice hummocks, with snow in its lap
        for i, (x, s, q) in enumerate(foot):
            b = icosphere((3, 2, 1)[lv])
            b.pos = b.pos * [s * 1.15, s * (0.95 + 0.5 * q) * (1.25 - 0.1 * abs(x)), s * 0.9] * np.array([1 + 0.35 * fbm(v[0] * 2 + i, v[2] * 2 + v[1], 2, 5) for v in b.pos])[:, None] + [x, -0.15, 0.2 + 0.6 * q]
            m.add(smooth_normals(b), "clockmoon_ice", colour)
        h = np.random.default_rng(84)
        for i in range(12):
            b = icosphere((2, 2, 1)[lv])
            s = h.uniform(0.9, 1.7)
            b.pos = b.pos * [s * 1.6, s * 0.42, s] * np.array([1 + 0.25 * fbm(v[0] * 2 + i, v[2] * 2, 2, 5) for v in b.pos])[:, None] + [-6.6 + i * 1.12 + h.uniform(-0.4, 0.4), 0.0, h.uniform(1.0, 2.3)]
            heap(m, smooth_normals(b))
        # the snow above hangs over the edge, further to both sides than the ice, and on every ledge a little of it
        for x0, x1, y, z, r, seed in [(-7.4, 7.2, 15.05, -5.75, 0.75, 3), (-9.6, -6.0, 11.7, -6.5, 0.36, 5), (-13.4, -6.6, 4.55, -3.4, 0.42, 7), (6.2, 9.0, 13.3, -6.6, 0.34, 9), (6.3, 12.0, 3.15, -3.5, 0.40, 11)]:
            n = max(5, round((x1 - x0) * (3.5, 1.6, 0.9)[lv]))
            x = np.linspace(x0, x1, n)
            t = np.linspace(0, 1, n)
            wob = np.array([fbm(q * 0.6 + seed, seed * 1.3, 3, 12) for q in x])
            lie = z if y > 14 else cliff_z(x, np.full(n, y)) - 0.25
            w = r * np.sin(np.pi * np.clip(t, 0.004, 0.996)) ** 0.45 * (1 + 0.5 * wob)
            heap(m, tube(np.stack([x, y + 0.12 * wob, lie + 0.45 * wob * r / 0.4], -1), w, (14, 8, 6)[lv], caps=False, oval=(0.55, 1.5), up=(0, 1, 0)))
        models.append(m)
    # as wide as before where one can walk up to it; above, it leans back with the cliff
    models[0].solid_box((0, 1.6, -0.4), (10, 3.2, 2.4))
    models[0].solid_hull([(x, y, z) for x in (-4.6, 4.8) for y, z in ((3.0, 0.8), (3.0, -4.0), (15.2, -4.6), (15.2, -7.0))])      # from the front edge of the foot: no shelf to stand on
    models[0].lod(models[1], 60)
    models[0].lod(models[2], 180)
    models[0].save(ao=True, rays=24, far=1.4, floor=None, lods=False)      # dark between the strands


def stones():
    for i in range(4):
        p = boulder(300 + i, 3, [10, 8, 13, 9][i], [(1, 0.62, 0.9), (1.15, 0.5, 0.9), (0.95, 0.8, 1), (1.3, 0.42, 1.0)][i], 0.7)
        m = Model(f"clockmoon_stone_{i}")
        m.add(p, "clockmoon_hot", np.ones(3))
        m.solid_hull(p.pos[:: max(1, p.count // 40)])
        m.save(ao=True, rays=24, far=0.8, floor=None)


def rocks():
    """crags and boulders in this world's own stone: fewer triangles than World 1's, for there is snow on most of them"""
    for i in range(5):
        flat = [(1, 0.72, 0.9), (1.1, 0.62, 0.95), (0.9, 0.95, 1), (1.2, 0.5, 0.85), (1, 0.8, 1)][i]
        shapes = {"crag": lambda level: crag(400 + i, level, [1.3, 1.8, 1.0, 1.5, 2.2][i]), "boulder": lambda level: boulder(420 + i, level - 1, [9, 12, 8, 14, 10][i], flat)}
        for name, shape in shapes.items():
            models = []
            for lv in range(3):
                m = Model(f"clockmoon_{name}_{i}")
                m.add(shape(4 - lv), "clockmoon_rock", np.ones(3))
                models.append(m)
            p = shape(3)
            models[0].solid_hull(p.pos[:: max(1, p.count // 40)])
            models[0].lod(models[1], 14)
            models[0].lod(models[2], 42)
            models[0].save(ao=True, rays=32, far=0.8, floor=None, lods=False)


ALL = {
    "fir": firs,
    "birch": lambda: [birch(f"clockmoon_birch_{i}", 50 + i, h, lean) for i, (h, lean) in enumerate([(9.5, 0.06), (8.0, -0.14), (11.0, 0.02)])],
    "plum": plums,
    "bush": lambda: [bush(f"clockmoon_bush_{i}", 40 + i, r) for i, r in enumerate((0.7, 0.9, 0.55))],
    "bamboo": lambda: [bamboo("clockmoon_bamboo_0", 61), bamboo("clockmoon_bamboo_1", 62, 8, 5.4)],
    "icicles": icicles,
    "icefall": icefall,
    "stones": stones,
    "rocks": rocks,
}

if __name__ == "__main__":
    for k in sys.argv[1:] or ALL:
        ALL[k]()
