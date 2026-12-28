"""What grows in Celadon Valley, and its standing stones. Built with the helpers of trees.py and rocks.py.

    python3 celadon_plants.py            bake them all
    python3 celadon_plants.py bamboo     only some

Greens lean to blue and grey, like the glaze. Everything that moves is one surface of leaf, so a grove is cheap to draw."""
import sys

import numpy as np

from kit import C, Model, Part, V, box, extrude, hexcol, icosphere, lathe, norm, smooth_normals, tube
from noise import fbm, gnoise
from rocks import n3, save
from trees import BLADE, OVAL, PETAL, Tree, bush, cores, finish, leaves, over_pads, pine, tufts

SPRIG = [(0, 0), (-0.34, 0.42), (0, 1.0), (0.34, 0.42)]
LANCE = [(0, 0), (-0.15, 0.32), (0, 1.0), (0.15, 0.32)]


def level(name, lv):
    return Model(name if lv == 0 else f"{name}.{lv}")


def mixed(a, b, t):
    return a + (b - a) * np.asarray(t)[:, None]


def bamboo(name, seed, culms=7, tall=13.0):
    """a clump of culms that lean apart and bow at the top, with leaves in hanging clouds"""
    dark, light, stem, old = map(hexcol, (0x2A4434, 0x86A67A, 0x6E9070, 0xA3A272))
    g = np.random.default_rng(seed)
    lines = []
    for i in range(culms):
        a = i * 2.4 + g.uniform(-0.4, 0.4)
        foot = V(np.cos(a), 0, np.sin(a)) * (0.25 + 1.25 * np.sqrt(i / culms))
        lean = norm(foot + V(g.normal(), 0, g.normal()) * 0.5)
        h, bow = tall * g.uniform(0.74, 1.1), g.uniform(1.2, 2.9)
        t = np.linspace(0, 1, 40)
        lines.append((foot + np.column_stack([lean[0] * bow * t**2.6, h * (t - 0.10 * t**4) - 0.2, lean[2] * bow * t**2.6]), h, lean, g.uniform(0, 1)))
    models = []
    for lv, (count, fat, sides, cuts) in enumerate([(150, 1.0, 5, 10), (44, 1.9, 3, 5), (13, 3.7, 3, 3), (6, 5.8, 0, 0)]):
        m, r = level(name, lv), np.random.default_rng(seed + 1)
        for P, h, lean, tone in lines:
            if sides:
                k = np.linspace(0, 39, cuts).astype(int)
                R = 0.052 * (h / tall) * (1 - 0.72 * k / 39) * (1, 1.2, 1.7)[lv]
                culm = tube(P[k], R, sides, caps=False)
                nodes = 0.86 + 0.14 * np.cos(culm.pos[:, 1] * 2.1 * np.pi)
                m.add(culm, "leaf", (stem + (old - stem) * tone * 0.7) * nodes[:, None] * 0.8, glow=0.05, shade=np.clip(0.45 + culm.pos[:, 1] / h * 0.6, 0, 1))
            q = r.beta(1.9, 1.15, count) * 0.74 + 0.26
            at = np.column_stack([np.interp(q, np.linspace(0, 1, 40), P[:, c]) for c in range(3)])
            a = r.uniform(0, 6.28, count)
            reach = r.uniform(0.15, 1.0, count) ** 0.7 * (1.45 - 0.95 * q)
            out = np.column_stack([np.cos(a), np.zeros(count), np.sin(a)])
            at = at + out * reach[:, None] + np.column_stack([np.zeros(count), 0.22 - 0.38 * reach + r.normal(0, 0.16, count), np.zeros(count)])
            size = r.uniform(0.38, 0.62, count) * fat
            part, along, which = leaves(at, size, norm(out * 0.7 + [0, 0.8, 0]), LANCE if lv == 0 else BLADE if lv == 1 else SPRIG, seed + 5, 0.5)
            part.pos[:, 1] -= along * size[which] * 0.35
            part.nrm = norm(part.nrm * 0.4 + out[which] * 0.5 + [0, 0.55, 0])
            tone2 = r.uniform(0.7, 1.2, count)[which]
            m.add(part, "leaf", mixed(dark, light, 0.35 + 0.5 * along) * tone2[:, None], wear=along, glow=0.6, sway=1.0, phase=r.uniform(0, 1, count)[which],
                  shade=np.clip(0.42 + 0.66 * q + 0.18 * reach, 0, 1)[which])
        models.append(m)
    finish(models, (0, 17, 48, 130))


def crowned(name, seed, trunk, pads, dark, light, counts=(2400, 620, 150, 40), leaf=(0.13, 0.2), flower=None, share=0.12, bark=C.bark, thick=0.012, food=16, scale=1.0, tilt=0.55):
    """a round-headed tree: cushions of leaves on a grown frame"""
    T = Tree(trunk, pads, food=food, first=3, step=0.24, kill=0.4, tip=thick, seed=seed)
    high = max(c[1] + q[1] for c, q in T.pads)
    a, b = hexcol(dark), hexcol(light)
    twigs = np.where((T.r < thick * 3.2) & (T.P[:, 1] > high * 0.3))[0]
    models = []
    for lv, count in enumerate(counts):
        m, r = level(name, lv), np.random.default_rng(seed)
        if lv < 3:
            T.wood(m, bark, thinnest=(0, 0.02, 0.05)[lv], sides=(0.8, 0.5, 0.36)[lv], skip=(1, 2, 4)[lv], height=high)
        few = count // 5                       # most leaves clothe the cushions, the rest sit along the twigs
        at = np.concatenate([over_pads(T.pads, count - few, r, low=-0.75, seed=seed)[0], T.P[r.choice(twigs, few)] + r.normal(0, 1, (few, 3)) * [0.2, 0.14, 0.2]])
        _, q, out = T.pad_of(at)
        size = r.uniform(*leaf, count) * (1.0, 1.9, 3.5, 6.0)[lv]
        part, along, which = leaves(at, size, norm(out * 0.7 + [0, 0.8, 0]), OVAL if lv < 2 else SPRIG, seed + 1, tilt)
        part.nrm = norm(part.nrm * 0.35 + out[which] * 0.7 + [0, 0.2, 0])
        col = mixed(a, b, np.clip(0.2 + 0.4 * along + 0.45 * q[which, 1], 0, 1)) * r.uniform(0.75, 1.25, count)[which][:, None]
        if flower is not None:
            bloom = (r.uniform(0, 1, count) < share)[which]
            col = np.where(bloom[:, None], hexcol(flower) * (0.75 + 0.3 * along[:, None]), col)
        shade = np.clip(0.70 + 0.30 * q[:, 1] + 0.16 * np.hypot(q[:, 0], q[:, 2]), 0.25, 1)[which]
        m.add(part, "leaf", col, wear=along, glow=0.65, sway=0.8, phase=r.uniform(0, 1, count)[which], shade=shade)
        cores(m, T, a * 0.55 + b * 0.45, size=(0.50, 0.58, 0.76, 0.92)[lv], flat=0.9, shade=0.72, level=(2, 1, 1, 0)[lv], seed=seed)
        for ps in m.bins.values():
            for p, *_ in ps:
                p.pos *= scale
        models.append(m)
    finish(models, (0, 26, 80, 210)[:len(models)])


def cloud_tree(name, seed, h, dark, light):
    """the evergreens that crowd the pinnacle tops: a short bole, a head of three to five cushions"""
    g = np.random.default_rng(seed)
    bend = g.uniform(-0.5, 0.5, 2)
    trunk = [(0, -0.6, 0), (0.02, h * 0.12, 0), (bend[0] * 0.3, h * 0.28, bend[1] * 0.3), (bend[0], h * 0.46, bend[1])]
    pads = [((bend[0], h * 0.78, bend[1]), (h * 0.27, h * 0.21, h * 0.27))]
    for i in range(g.integers(3, 5)):
        a, d = i * 2.2 + g.uniform(-0.5, 0.5), h * g.uniform(0.18, 0.27)
        s = h * g.uniform(0.20, 0.27)
        pads.append(((bend[0] + np.cos(a) * d, h * g.uniform(0.46, 0.66), bend[1] + np.sin(a) * d), (s, s * 0.74, s)))
    crowned(name, seed, trunk, pads, dark, light, counts=(3400, 900, 170, 34), leaf=(0.18, 0.28), food=9)


def willow(name, seed, h=7.5):
    """strands of narrow leaves that hang almost to the water"""
    dark, light = hexcol(0x4A6440), hexcol(0xB3C184)
    g = np.random.default_rng(seed)
    lean = g.uniform(0.6, 1.4)
    trunk = [(0, -0.6, 0), (0.06 * lean, 0.5, 0), (0.25 * lean, h * 0.2, 0.1), (0.62 * lean, h * 0.34, 0.05), (0.9 * lean, h * 0.48, -0.1)]
    pads = [((0.9 * lean, h * 0.86, 0), (1.5, 0.6, 1.4)), ((2.6 * lean, h * 0.78, 0.6), (1.4, 0.5, 1.2)), ((-1.1, h * 0.76, -0.5), (1.4, 0.5, 1.2)),
            ((0.5, h * 0.74, 2.1), (1.3, 0.5, 1.2)), ((0.9, h * 0.72, -2.1), (1.3, 0.5, 1.2))]
    T = Tree(trunk, pads, food=13, first=3, step=0.26, kill=0.42, tip=0.010, seed=seed)
    ends = np.where((T.r < 0.022) & (T.P[:, 1] > h * 0.6))[0]
    strands = 150
    top = T.P[g.choice(ends, strands)] + g.normal(0, 0.16, (strands, 3))
    drop = np.minimum(top[:, 1] - g.uniform(0.7, 2.6, strands), g.uniform(1.8, 5.4, strands))
    away = norm((top - [0.7 * lean, h * 0.6, 0]) * [1, 0, 1])
    models = []
    for lv, (each, fat, use) in enumerate([(17, 1.0, 1.0), (7, 1.9, 0.75), (4, 3.4, 0.42), (2, 5.2, 0.26)]):
        m, r = level(name, lv), np.random.default_rng(seed + 3)
        if lv < 3:
            T.wood(m, hexcol(0x57524A), thinnest=(0, 0.02, 0.05)[lv], sides=(0.9, 0.5, 0.36)[lv], skip=(1, 2, 4)[lv], height=h)
        n = int(strands * use)
        t = np.tile((np.arange(each) + 0.3) / each, n)
        which = np.repeat(np.arange(n), each)
        at = top[which] + away[which] * (0.55 * np.sin(t * 1.5) * 0.9)[:, None] - np.array([0, 1, 0]) * (drop[which] * t**1.15)[:, None]
        at += r.normal(0, 0.035 * fat, at.shape)
        size = r.uniform(0.24, 0.36, len(at)) * fat * (1.12 - 0.5 * t) * (1, 1, 1.15, 1.6)[lv]
        w = norm(np.cross(away[which] + r.normal(0, 0.5, at.shape), [0, 1, 0])) * (size * (0.13, 0.13, 0.16, 0.24)[lv])[:, None]
        down = np.array([0, -1, 0]) + r.normal(0, 0.22, at.shape)
        tip = at + norm(down) * size[:, None]
        belly = at + norm(down) * size[:, None] * 0.4
        k = len(at)
        pos = np.stack([at, belly - w, tip, belly + w], 1).reshape(-1, 3)
        idx = (np.array([(0, 1, 2), (0, 2, 3)])[None] + np.arange(k)[:, None, None] * 4).reshape(-1, 3)
        along = np.tile([0, 0.4, 1.0, 0.4], k)
        out = norm(away[which] + [0, 0.55, 0])
        part = Part(pos, np.repeat(out, 4, 0), np.tile(BLADE, (k, 1)), idx)
        tt = np.repeat(t, 4)
        col = mixed(dark, light, 0.25 + 0.55 * tt + 0.2 * along) * np.repeat(r.uniform(0.75, 1.15, k), 4)[:, None]
        m.add(part, "leaf", col, wear=along, glow=0.7, sway=np.clip(0.4 + 1.1 * tt, 0, 1), phase=np.repeat(r.uniform(0, 1, n), each * 4), shade=np.clip(0.62 + 0.45 * tt, 0, 1))
        cores(m, T, dark * 0.9, size=0.6, level=(2, 1, 1, 0)[lv], seed=seed)
        models.append(m)
    finish(models, (0, 30, 90, 220))


def tea(name, seed, long=4.4):
    """a length of clipped hedge along x, as round as a loaf"""
    a, b = hexcol(0x2C4E35), hexcol(0x90B26E)
    models = []
    for lv, (count, fat) in enumerate([(820, 1.0), (190, 2.1), (42, 4.0)]):
        m, r = level(name, lv), np.random.default_rng(seed)
        x = r.uniform(-long / 2, long / 2, count)
        t = r.uniform(-0.12, np.pi + 0.12, count)
        lump = np.array([1 + 0.13 * fbm(u * 0.9 + seed, v * 1.3, 3, 7) for u, v in zip(x, t)])
        out = np.column_stack([np.zeros(count), np.sin(t), np.cos(t)])
        at = np.column_stack([x, np.sin(t) * 0.80 * lump, np.cos(t) * 0.66 * lump])
        part, along, which = leaves(at, r.uniform(0.08, 0.135, count) * fat, norm(out + [0, 0.5, 0]), OVAL if lv < 2 else SPRIG, seed + 2, 0.45)
        part.nrm = norm(part.nrm * 0.35 + out[which] * 0.8)
        col = mixed(a, b, np.clip(0.1 + 0.45 * along + 0.45 * np.sin(t)[which], 0, 1)) * r.uniform(0.78, 1.18, count)[which][:, None]
        m.add(part, "leaf", col, wear=along, glow=0.4, sway=0.25, phase=r.uniform(0, 1, count)[which], shade=np.clip(0.4 + 0.65 * np.sin(t), 0.3, 1)[which])
        k = np.linspace(-long / 2 - 0.25, long / 2 + 0.25, (7, 4, 2)[lv])
        ends = np.where(np.abs(k) > long / 2, 0.25 if lv < 2 else 0.72, 0.72)
        core = tube(np.column_stack([k, np.zeros((len(k), 2)) + [0.02, 0]]), ends, (10, 7, 5)[lv], caps=False, oval=(1.06, 0.86), up=(0, 1, 0))
        m.add(core, "leaf", lambda p: mixed(a * 0.6, b * 0.62, np.clip(p[:, 1], 0, 1)), sway=0.1, shade=lambda p: np.clip(0.35 + 0.7 * p[:, 1], 0.2, 1))
        models.append(m)
    models[0].solid_box((0, 0.35, 0), (long, 0.7, 1.1))
    finish(models, (0, 20, 62))


def fern(name, seed):
    """a rosette of arching fronds"""
    a, b = hexcol(0x24452F), hexcol(0x7FA56B)
    models = []
    for lv, (fronds, pairs) in enumerate([(11, 13), (8, 5)]):
        m, r = level(name, lv), np.random.default_rng(seed)
        for i in range(fronds):
            yaw, l, lift = i * 2.4 + r.uniform(-0.3, 0.3), r.uniform(0.55, 0.95), r.uniform(0.5, 1.0)
            out, side = V(np.cos(yaw), 0, np.sin(yaw)), V(-np.sin(yaw), 0, np.cos(yaw))
            t = (np.arange(pairs) + 0.6) / pairs
            mid = out * (l * t)[:, None] + V(0, 1, 0) * (l * lift * (t * 2.1 - 1.7 * t * t))[:, None]
            w = l * 0.30 * np.sin(np.pi * t**0.7) * 1.02 + 0.02
            step = l / pairs * 0.62
            for s in (1, -1):
                tip = mid + side * (s * w)[:, None] + out * step * 0.9 - V(0, 1, 0) * (w * 0.25)[:, None]
                pos = np.stack([mid - out * step, tip, mid + out * step], 1).reshape(-1, 3)
                part = Part(pos, np.tile(norm(V(0, 1, 0) + out * 0.35 + side * s * 0.2), (pairs * 3, 1)), np.tile([[0, 0], [1, 0], [0, 1]], (pairs, 1)), np.arange(pairs * 3).reshape(-1, 3))
                along = np.tile([0.0, 1.0, 0.0], pairs)
                m.add(part, "leaf", mixed(a, b, 0.3 * along + 0.6 * np.repeat(t, 3)), wear=along, glow=0.6, sway=np.repeat(t, 3) * 0.6, phase=i / fronds, shade=np.clip(0.4 + 0.75 * np.repeat(t, 3), 0, 1))
        models.append(m)
    finish(models, (0, 16))


def reed(name, seed):
    """a stand of reeds with a few pale plumes"""
    a, b, plume = hexcol(0x4C6444), hexcol(0xA9B782), hexcol(0xCFC4A8)
    models = []
    for lv, (count, wide) in enumerate([(52, 1.0), (18, 2.1), (7, 4.0)]):
        m, r = level(name, lv), np.random.default_rng(seed)
        th, d = r.uniform(0, 6.28, count), 0.85 * np.sqrt(r.uniform(0, 1, count))
        foot = np.column_stack([np.cos(th) * d, np.full(count, -0.5), np.sin(th) * d])
        tall = r.uniform(1.4, 2.5, count)
        yaw = r.uniform(0, 6.28, count)
        out = np.column_stack([np.cos(yaw), np.zeros(count), np.sin(yaw)])
        side = np.column_stack([-np.sin(yaw), np.zeros(count), np.cos(yaw)]) * (0.022 * wide)
        bend = out * (tall * r.uniform(0.08, 0.34, count))[:, None]
        up = np.array([0, 1.0, 0])
        knee, tip = foot + up * (tall * 0.62)[:, None] + bend * 0.3, foot + up * tall[:, None] + bend
        pos = np.stack([foot - side, foot + side, knee - side, knee + side, tip], 1).reshape(-1, 3)
        idx = (np.array([(0, 1, 3), (0, 3, 2), (2, 3, 4)])[None] + np.arange(count)[:, None, None] * 5).reshape(-1, 3)
        along = np.tile([0, 0, 0.6, 0.6, 1.0], count)
        part = Part(pos, np.repeat(norm(out * 0.5 + up), 5, 0), np.tile([[0, 0], [1, 0], [0, 0.6], [1, 0.6], [0.5, 1]], (count, 1)), idx)
        m.add(part, "leaf", mixed(a, b, along) * np.repeat(r.uniform(0.75, 1.15, count), 5)[:, None], wear=along, glow=0.55, sway=along, phase=np.repeat(r.uniform(0, 1, count), 5), shade=0.4 + 0.6 * along)
        n = (9, 4, 2)[lv]
        head = tip[:n] + up * 0.12
        fluff, al, which = tufts(head, np.full(n, 0.30), (9, 5, 3)[lv], 0.075 * wide, np.tile(norm(V(0.3, 1, 0)), (n, 1)), seed, (0.5, 1.45))
        m.add(fluff, "leaf", plume * 0.85, wear=al, glow=0.7, sway=1.0, phase=r.uniform(0, 1, n)[which])
        models.append(m)
    finish(models, (0, 24, 75))


def lotus(name, seed):
    """round leaves, some lying on the water and some held over it, and white flowers. y 0 is the water"""
    dark, light, white, heart = map(hexcol, (0x2F5C4A, 0x86AE8C, 0xE9E6DC, 0xD8C878))
    models = []
    for lv, (pads, rim, blooms) in enumerate([(17, 11, 3), (17, 6, 3), (12, 4, 0)]):
        m, r = level(name, lv), np.random.default_rng(seed)
        for i in range(pads):
            a, d = i * 2.4 + r.uniform(-0.3, 0.3), 1.9 * np.sqrt((i + 0.5) / pads)
            c = V(np.cos(a) * d, 0, np.sin(a) * d)
            size, held = r.uniform(0.26, 0.48), r.uniform(0, 1) < 0.42
            y = r.uniform(0.35, 0.95) if held else 0.035
            tip = V(r.normal(), 0, r.normal()) * 0.22 if held else V(0, 0, 0)
            th = np.linspace(0.12, 6.16, rim + 1)
            edge = np.column_stack([np.cos(th), np.zeros(rim + 1), np.sin(th)]) * size
            edge[:, 1] = (0.13 + 0.05 * np.sin(th * 3 + i)) * size * 1.6 * held + edge @ tip
            pos = np.vstack([[0, 0, 0], edge]) + c + [0, y, 0]
            part = Part(pos, np.tile(norm(V(0, 1, 0) - tip), (rim + 2, 1)), np.vstack([[0, 0], edge[:, [0, 2]]]), [(0, j + 1, j) for j in range(1, rim + 1)])
            t = np.append(0.0, np.ones(rim + 1))
            m.add(part, "leaf", mixed(light, dark, t * 0.55 + r.uniform(0, 0.35)), glow=0.5, sway=0.35 * held, phase=r.uniform(), shade=0.95)
            if held and lv == 0:
                m.add(tube([c + [0, -0.6, 0], c + [0.03, y, 0]], 0.012, 3, caps=False), "leaf", dark * 1.2, sway=0.1)
        for i in range(blooms):
            a = r.uniform(0, 6.28)
            c = V(np.cos(a) * 1.1, r.uniform(0.75, 1.15), np.sin(a) * 1.1)
            n = (14, 6)[min(lv, 1)]
            th = np.arange(n) * 2.4
            tilt = np.linspace(1.25, 0.35, n)
            d = np.column_stack([np.cos(th) * np.cos(tilt), np.sin(tilt), np.sin(th) * np.cos(tilt)])
            part, along, which = leaves(np.tile(c, (n, 1)), np.full(n, 0.19), np.column_stack([-np.cos(th) * np.sin(tilt), np.cos(tilt), -np.sin(th) * np.sin(tilt)]), PETAL, seed + i, 0.0)
            side = np.column_stack([-np.sin(th), np.zeros(n), np.cos(th)])
            S = np.array(PETAL)
            part.pos = (c + (S[None, :, :1] * side[:, None] + S[None, :, 1:] * d[:, None]) * (0.19 * (1.6, 2.2)[min(lv, 1)] / 1.6)).reshape(-1, 3)
            m.add(part, "leaf", mixed(white * 0.95, white, along), glow=0.7, sway=0.3, phase=0.2 * i)
            if lv == 0:
                m.add(icosphere(1).scale(0.035).at(c + [0, 0.05, 0]), "leaf", heart)
                m.add(tube([c * [1, 0, 1] + [0, -0.6, 0], c], 0.011, 3, caps=False), "leaf", dark * 1.2)
        models.append(m)
    finish(models, (0, 22, 70))


def rice(name, seed):
    """a square of young rice, seven rows by seven, set in the water by hand. y 0 is the water"""
    a, b = hexcol(0x4F7A3C), hexcol(0xA9C46E)
    models = []
    for lv, (blades, wide) in enumerate([(4, 0.008), (1, 0.022)]):
        m, r = level(name, lv), np.random.default_rng(seed)
        i, j = np.meshgrid(np.arange(7), np.arange(7))
        foot = np.column_stack([(i.ravel() - 3) * 0.28, np.full(49, -0.06), (j.ravel() - 3) * 0.28]) + r.normal(0, 0.018, (49, 3)) * [1, 0, 1]
        foot = np.repeat(foot, blades, 0)
        n = len(foot)
        yaw = r.uniform(0, 6.28, n)
        out = np.column_stack([np.cos(yaw), np.zeros(n), np.sin(yaw)])
        side = np.column_stack([-np.sin(yaw), np.zeros(n), np.cos(yaw)]) * wide
        tip = foot + out * r.uniform(0.03, 0.10, (n, 1)) + V(0, 1, 0) * r.uniform(0.22, 0.36, (n, 1))
        part = Part(np.stack([foot - side, foot + side, tip], 1).reshape(-1, 3), np.repeat(norm(out * 0.4 + [0, 1, 0]), 3, 0), np.tile([[0, 0], [1, 0], [0.5, 1]], (n, 1)), np.arange(n * 3).reshape(-1, 3))
        along = np.tile([0.0, 0.0, 1.0], n)
        m.add(part, "leaf", mixed(a, b, along) * np.repeat(r.uniform(0.8, 1.15, n), 3)[:, None], wear=along, glow=0.6, sway=along * 0.5, phase=np.repeat(r.uniform(0, 1, n), 3), shade=0.55 + 0.45 * along)
        models.append(m)
    finish(models, (0, 15))


def pillar(seed, tall=2.6, waist=0.72, detail=5):
    """a karst stack: fluted sides, a waist eaten by the water, a brow that hangs over it. About a metre in radius"""
    p = icosphere(detail)
    u = p.pos.copy()
    y = (u[:, 1] + 1) / 2
    side = np.hypot(u[:, 0], u[:, 2])
    ang = np.arctan2(u[:, 2], u[:, 0])
    # the radius up the stack: foot, notch, belly, ledges, a round head
    prof = np.interp(y, [0, 0.10, 0.17, 0.24, 0.42, 0.6, 0.62, 0.8, 0.93, 1], [1.05, 1.0, waist, 0.98, 1.06, 0.98, 0.90, 0.80, 0.50, 0])
    lean = np.random.default_rng(seed).uniform(-0.28, 0.28, 2)
    c, s = np.cos(ang), np.sin(ang)
    flute = np.array([0.24 * fbm(a * 0.9 + seed, b * 0.9, 2, seed) + 0.16 * fbm(a * 2.6, b * 2.6 + h * 0.5, 3, seed + 3) for a, b, h in zip(c, s, y)])
    shelf = np.array([0.10 * gnoise(np.floor(h * 9 + 0.7 * a) * 3.7 + 0.5, seed * 1.7, seed) for h, a in zip(y, c)])
    rad = prof * (1 + flute + shelf) * np.where(side > 1e-6, np.minimum(1, side * 3), 0)
    q = np.column_stack([c * rad, y * tall, s * rad])
    q[:, 0] += lean[0] * y**1.5 * tall * 0.5
    q[:, 2] += lean[1] * y**1.5 * tall * 0.5
    q = q * (1 + 0.05 * n3(u, 5.0, seed + 2, 4))[:, None]
    q[:, 1] -= 0.12 * tall
    p.pos = q
    return smooth_normals(p)


def slab(seed, tall=2.5):
    """a tongue of cliff to set against a wall: taller than wide, thick at the brow"""
    p = pillar(seed, tall, waist=0.62, detail=4)
    p.pos = p.pos * [1.15, 1, 0.75]
    return smooth_normals(p)


SAND = hexcol(0xC9A67C)


def colonnade():
    """for the sky: a fallen palace of sandstone, 10 m to the lintel. Few big shapes, a clear outline"""
    m = Model("celadon_colonnade")
    r = np.random.default_rng(171)
    for i, (x, h) in enumerate(((-6.6, 10), (-2.2, 10), (2.2, 10), (6.6, 6.3), (11.0, 2.4))):
        p = lathe([(0.98, 0), (0.98, 0.5), (0.80, 0.8), (0.74, 1.1), (0.66, min(h, 8.7))], 24)
        a = np.arctan2(p.pos[:, 2], p.pos[:, 0])
        p.pos[:, [0, 2]] *= (1 - 0.05 * np.abs(np.sin(a * 6)) * (p.pos[:, 1] > 1))[:, None]
        p.pos[:, 1] += (p.pos[:, 1] > h - 0.1) * (h < 9) * 0.7 * np.sin(a * 2 + i)
        m.add(p.at((x, 0, 0)), "stone", SAND * r.uniform(0.88, 1.08))
        if h > 9:
            m.add(lathe([(0.66, 8.6), (0.74, 8.8), (1.18, 9.6), (1.18, 10.0), (0, 10.0)], 24).at((x, 0, 0)), "stone", SAND * 1.05)
        else:
            m.add(icosphere(2).scale(0.6).at((x, h - 0.35, 0)), "stone", SAND * 0.9)
    m.add(box(5.6, 1.5, 2.2, 0.10).at((-4.6, 10.75, 0)), "stone", SAND)
    m.add(box(4.6, 0.8, 2.6, 0.10).at((-5.0, 11.9, 0)), "stone", SAND * 1.06)
    m.add(box(2.4, 1.5, 2.2, 0.10).rot_z(-0.05).at((1.6, 10.72, 0)), "stone", SAND * 0.94)
    m.save()


def gateway():
    """for the sky: one pointed arch that still stands, 12 m high"""
    m = Model("celadon_gateway")
    t = np.linspace(0, 1, 13)
    rise = np.column_stack([2.6 * np.cos(t * 1.32) + 0.0, 5.2 + 3.6 * np.sin(t * 1.32) / np.sin(1.32)])
    rise[-1, 0] = 0
    hole = np.concatenate([[(2.6, -0.1)], rise, (rise * [-1, 1])[::-1][1:], [(-2.6, -0.1)]])
    outer = np.array([(4.6, -0.1), (4.7, 9.6), (4.2, 10.9), (2.4, 11.2), (1.7, 12.0), (-3.0, 11.8), (-4.5, 11.0), (-4.6, -0.1)])
    m.add(extrude(np.concatenate([outer, hole[::-1]]), 2.4, 0.08), "stone", SAND)
    m.save()


GREENS = [(0x2E4C3A, 0x86A886), (0x36523C, 0x98B488), (0x305048, 0x7CA492), (0x415A3E, 0xA9BC88)]
ALL = {
    "bamboo": lambda: [bamboo(f"celadon_bamboo_{i}", 70 + i, n, t) for i, (n, t) in enumerate([(8, 13.5), (6, 11.5), (7, 15.0)])],
    "tree": lambda: [cloud_tree(f"celadon_tree_{i}", 80 + i, h, *GREENS[i]) for i, h in enumerate((6.4, 5.2, 7.4, 4.6))],
    "shrub": lambda: [bush("celadon_shrub_0", 41, 0x2A4836, 0x7C9F78), bush("celadon_shrub_1", 42, 0x34503A, 0x98B488, flower=0xE8E4D8)],
    "pine": lambda: [pine(f"celadon_pine_{i}", 51 + i, h, t, s, 0x24402F, 0x6A8E68) for i, (h, t, s) in enumerate([(6.6, 0.5, 1.7), (5.4, 0.66, 1.7), (7.2, 0.28, 1.8)])],
    "willow": lambda: [willow("celadon_willow_0", 91), willow("celadon_willow_1", 93, 6.4)],
    "osmanthus": lambda: crowned("celadon_osmanthus", 97, [(0, -0.5, 0), (0.05, 0.5, 0), (-0.1, 1.1, 0.1), (0.05, 1.7, 0)],
                                 [((0, 3.9, 0), (1.5, 1.1, 1.5)), ((1.4, 3.1, 0.5), (1.1, 0.8, 1.1)), ((-1.3, 3.0, 0.7), (1.1, 0.8, 1.1)), ((0.1, 3.0, -1.4), (1.2, 0.8, 1.1))],
                                 0x345542, 0x8AAC80, flower=0xEBCB7A, share=0.2, leaf=(0.11, 0.17)),
    "plum": lambda: crowned("celadon_plum", 98, [(0, -0.5, 0), (0.12, 0.4, 0), (0.42, 0.95, 0.1), (0.3, 1.5, 0.3), (0.0, 2.0, 0.2)],
                            [((0.1, 3.7, 0.2), (1.4, 0.6, 1.3)), ((1.6, 3.0, 0.2), (1.2, 0.5, 1.0)), ((-1.4, 2.9, -0.2), (1.2, 0.5, 1.0)), ((0.2, 2.8, 1.7), (1.1, 0.45, 1.0)), ((0.1, 3.0, -1.4), (1.1, 0.45, 0.9))],
                            0x5F7A5C, 0xA9BC95, flower=0xEDE9EC, share=0.86, leaf=(0.09, 0.14), bark=C.pine_bark, tilt=0.9),
    "tea": lambda: [tea("celadon_tea_0", 101), tea("celadon_tea_1", 102)],
    "fern": lambda: [fern("celadon_fern_0", 111), fern("celadon_fern_1", 112)],
    "reed": lambda: [reed("celadon_reed_0", 121), reed("celadon_reed_1", 122)],
    "rice": lambda: [rice("celadon_rice_0", 161), rice("celadon_rice_1", 162)],
    "lotus": lambda: [lotus("celadon_lotus_0", 131), lotus("celadon_lotus_1", 132)],
    "pillar": lambda: [save(f"celadon_pillar_{i}", pillar(141 + i, t, w)) for i, (t, w) in enumerate([(3.0, 0.70), (2.3, 0.62), (3.8, 0.76)])],
    "beyond": lambda: [colonnade(), gateway()],
    "slab": lambda: [save(f"celadon_slab_{i}", slab(151 + i, t)) for i, t in enumerate((2.4, 3.2, 1.9))],
}

if __name__ == "__main__":
    for k in sys.argv[1:] or ALL:
        ALL[k]()
