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
            fall = rng.uniform(0.25, 0.75, n)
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
    """the snow each bough carries: a loaf that follows it, thick in the middle, lumpy, hanging over the edge"""
    out = Part()
    for i, b in enumerate(bs):
        t = np.linspace(0.06, 0.97, nu + 1)
        p = bough(b, t)
        a = b[1]
        side = np.array([-np.sin(a), 0, np.cos(a)])
        v = np.linspace(-1, 1, nv + 1)
        w = width_at(b[2], t) * 0.86 * fat
        end = np.sin(np.pi * np.clip(t * 0.93 + 0.05, 0, 1)) ** 0.5
        thick = (0.07 + 0.085 * b[2]) * end
        lump = np.array([[1 + 0.55 * fbm(q * 2.3 * b[2] + i * 3.1, u * 1.4 + seed, 2, 9) for u in v] for q in t])
        g = p[:, None] + side * (v[None] * w[:, None] * (0.85 + 0.25 * lump))[..., None]
        g[..., 1] += thick[:, None] * (1 - np.abs(v[None]) ** 2.4) * lump - (np.abs(v[None]) ** 2) * w[:, None] * 0.42 + 0.02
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
        m.add(tube(spine, rad, (9, 6, 4)[lv], caps=False), "clockmoon_bark", C.bark * 0.75)
        if lv < 2:
            some = bs if lv == 0 else [(y, a, l * 1.12, r, d) for y, a, l, r, d in bs[::2]]
            part, along, tone, which = sprays(some, (10, 5)[lv], g, (1.0, 1.9)[lv])
            high = np.clip(part.pos[:, 1] / h, 0, 1)
            out = np.hypot(part.pos[:, 0], part.pos[:, 2]) / (h * spread * (1.05 - high) + 0.3)
            col = (NEEDLE + (NEEDLE_TIP - NEEDLE) * along[:, None]) * tone[:, None]
            m.add(part, "clockmoon_leaf", col, wear=0.16 + 0.42 * along, glow=0.25, sway=0.25 + 0.5 * high, phase=(which * 0.618) % 1, shade=np.clip(0.30 + 0.75 * out, 0.3, 1))
            loaf = cushions(some, (6, 3)[lv], (4, 2)[lv], g, seed, (1.0, 1.3)[lv])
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
        for c0, r0 in T.pads:
            for _ in range((3, 2, 1)[lv]):
                b = icosphere((2, 1, 0)[lv])
                s = r.uniform(0.10, 0.22) * (1, 1.2, 1.7)[lv]
                b.pos = b.pos * [s * 1.7, s * 0.55, s * 1.3] + c0 + r0 * [r.uniform(-0.6, 0.6), r.uniform(-0.1, 0.4), r.uniform(-0.6, 0.6)]
                heap(m, b)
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


def icefall():
    """a waterfall that froze: 15 m high, 11 m wide, falls towards +z, its foot at the origin"""
    models = []
    for lv in range(3):
        m = Model("clockmoon_icefall" if lv == 0 else f"clockmoon_icefall.{lv}")
        g = np.random.default_rng(83)
        for i in range(96):
            u = g.uniform(-1, 1)
            ledge = g.choice([15.2, 15.0, 10.4, 6.2], p=[0.45, 0.2, 0.2, 0.15])
            deep = (15.5 - ledge) * 0.16
            l = g.uniform(3.5, 7.0) if ledge < 14 else g.uniform(8.0, 19.0) * (1 - 0.4 * abs(u) ** 2)
            r = g.uniform(0.24, 0.78) * (0.6 + 0.4 * (1 - abs(u)))
            p = spike(u * 5.2, g.uniform(-0.6, 0.9) + deep, ledge, min(l, ledge + 0.3), r, i * 2.3, (10, 7, 4)[lv], (16, 8, 4)[lv])
            m.add(p, "clockmoon_ice", lambda q: ICE_DEEP * 0.8 + (ICE - ICE_DEEP * 0.8) * np.clip(0.5 + 0.5 * np.sin(q[:, 1:2] * 0.9 + q[:, :1]), 0, 1))
        for i in range(16):
            # pillars that have reached the ground, wide at the foot, lower towards the sides
            u = -1 + (i + 0.5) / 8 + g.uniform(-0.05, 0.05)
            top = 15.3 - 5.5 * abs(u) ** 3 * g.uniform(0.6, 1.2)
            foot = spike(u * 5.0, g.uniform(-0.2, 0.7), 0.0, -top, g.uniform(0.8, 1.15), i * 1.7 + 40, (12, 8, 5)[lv], (16, 8, 4)[lv])
            m.add(foot, "clockmoon_ice", lambda q: ICE_DEEP * 0.8 + (ICE - ICE_DEEP * 0.8) * np.clip(0.6 + 0.4 * np.sin(q[:, 1:2] * 0.7 + q[:, :1]), 0, 1))
        for i in range(12):
            b = icosphere((3, 2, 1)[lv])
            s = g.uniform(0.9, 1.9)
            b.pos = b.pos * [s * 1.3, s * 0.6, s] * np.array([1 + 0.25 * fbm(v[0] * 2 + i, v[2] * 2, 2, 5) for v in b.pos])[:, None] + [g.uniform(-5.5, 5.5), 0.1, g.uniform(0.6, 2.8)]
            heap(m, smooth_normals(b))
        for i in range(9):
            b = icosphere((3, 2, 1)[lv])
            b.pos = b.pos * [g.uniform(0.9, 1.6), 0.45, 0.9] + [-5.0 + i * 1.25, 15.3 + g.uniform(-0.15, 0.2), -0.3]
            heap(m, b)
        models.append(m)
    models[0].solid_box((0, 7.5, -0.4), (10, 15, 2.4))
    finish(models, (0, 60, 180))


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
