"""What grows in the Sandfall, and its loose stone: date palms, golden desert poplars, tamarisk, camel thorn, reeds, tumbleweed;
slabs, crags, wind-carved pinnacles, arches and the bridge over the canyon.

    python3 sandfall_plants.py              bake them all
    python3 sandfall_plants.py palm arch    only some"""
import sys

import numpy as np

from kit import C, Model, Part, V, curve, hexcol, icosphere, norm, patch, smooth_normals, tube
from common_props import surface
from noise import fbm, gnoise
from rocks import boulder, crag, n3
from trees import OVAL, Tree, cores, finish, leaves, tufts

# ---------------------------------------------------------------- plants


def frond(path, side, count, long, width, seed, droop=0.35):
    """the leaflets of one palm frond. Returns the part, how far out each vertex is, and its place along the frond"""
    rng = np.random.default_rng(seed)
    s = np.repeat(np.linspace(0.10, 0.99, count), 2)
    hand = np.tile([1.0, -1.0], count)
    k = s * (len(path) - 1)
    i = np.minimum(k.astype(int), len(path) - 2)
    p = path[i] + (path[i + 1] - path[i]) * (k - i)[:, None]
    t = norm(path[i + 1] - path[i])
    up = norm(np.cross(side, t))
    up = up * np.sign(up[:, 1:2] + 1e-6)
    lean = 0.55 + 0.75 * s
    v = 0.30 + 0.15 * np.sin(np.arange(len(s)) * 2.4)
    d = norm(np.cross(t, up) * hand[:, None] * np.cos(lean)[:, None] + t * np.sin(lean)[:, None] + up * v[:, None])
    l = long * np.sin(np.clip(s * 0.92 + 0.12, 0, 1) * np.pi) ** 0.55 * rng.uniform(0.88, 1.1, len(s))
    w = t * width * 0.5
    mid = p + d * l[:, None] * 0.55
    tip = p + d * l[:, None] + V(0, -1, 0) * (droop * l)[:, None]
    pos = np.stack([p - w * 0.5, p + w * 0.5, mid + w, mid - w, tip], 1).reshape(-1, 3)
    idx = (np.array([(0, 1, 2), (0, 2, 3), (3, 2, 4)])[None] + np.arange(len(s))[:, None, None] * 5).reshape(-1, 3)
    n = np.repeat(norm(up * 0.8 + d * 0.3 + [0, 0.3, 0]), 5, 0)
    return Part(pos, n, np.zeros((len(pos), 2)), idx), np.tile([0.0, 0.0, 0.55, 0.55, 1.0], len(s)), np.repeat(s, 5)


def palm(name, seed, h, lean):
    rng = np.random.default_rng(seed)
    t = np.linspace(0, 1, 26)
    bend = lean * h * t**1.7
    trunk = np.column_stack([bend, -0.5 + (h + 0.5) * t, 0.25 * np.sin(t * 4 + seed) * t])
    top = trunk[-1]
    dark, light, straw, date = hexcol(0x2F4424), hexcol(0x7F9152), hexcol(0xA98F5C), hexcol(0xB0702C)
    models = []
    for lv, (green, dry, count, fat) in enumerate([(30, 11, 40, 0.050), (24, 8, 15, 0.125), (15, 5, 6, 0.32)]):
        m = Model(name if lv == 0 else f"{name}.{lv}")
        rows = (130, 34, 9)[lv]
        q = np.linspace(0, 1, rows)
        P = np.column_stack([np.interp(q, t, trunk[:, k]) for k in range(3)])
        # old frond stubs make the trunk a stack of cups
        scar = 0.032 * (1 - (q * h * 3.4) % 1) if lv == 0 else 0.016
        R = 0.185 - 0.045 * q + 0.16 * np.exp(-q * h * 1.5) + 0.06 * np.exp(-((1 - q) * h) * 1.6) + scar
        m.add(tube(P, R, (12, 7, 5)[lv], caps=False), "bark", hexcol(0x7A6650) * (0.75 + 0.35 * np.repeat(q, (13, 8, 6)[lv]))[:, None], sway=lambda p: np.clip(p[:, 1] / h, 0, 1) ** 2)
        for i in range(green + dry):
            old = i >= green
            r = np.random.default_rng(seed * 100 + i)
            k = (i + 0.5) / green if not old else 1.0 + 0.12 * r.uniform()
            a = i * 2.39996 + r.uniform(-0.2, 0.2)
            rise = 1.35 - 1.65 * k ** 0.9 if not old else r.uniform(-1.15, -0.75)
            long = (2.7 + 0.9 * np.sin(np.clip(k, 0, 1) * 2.4)) * r.uniform(0.9, 1.1) * (0.72 if old else 1.0) * h ** 0.25 / 1.7
            out = V(np.cos(a), 0, np.sin(a))
            g = np.linspace(0, 1, (12, 7, 4)[lv])
            ang = rise - (1.35 if not old else 0.35) * g**1.35 * (1.1 - 0.35 * k)
            step = np.diff(g, prepend=0)[:, None] * long
            path = top + V(0, 0.05, 0) + np.cumsum((out * np.cos(ang)[:, None] + V(0, 1, 0) * np.sin(ang)[:, None]) * step, 0)
            side = np.cross(V(0, 1, 0), out)
            part, far, s = frond(path, side, count if not old else max(4, count // 2), 0.62 * (0.8 if old else 1), fat, seed + i, 0.35 if not old else 0.6)
            tone = r.uniform(0.78, 1.15)
            col = (straw * (0.6 + 0.4 * far[:, None]) if old else dark + (light - dark) * np.clip(0.25 + 0.6 * far + 0.25 * s, 0, 1)[:, None]) * tone
            depth = np.clip(np.linalg.norm(part.pos - top, axis=1) / 1.5, 0.35, 1)
            m.add(part, "leaf", col, wear=far, glow=0.45, sway=np.clip(0.3 + 0.7 * s, 0, 1), phase=r.uniform(), shade=depth)
            if lv < 2:
                m.add(tube(path, np.linspace(0.028, 0.006, len(path)), 4, caps=False), "leaf", (straw if old else light) * 0.8, sway=0.5, phase=r.uniform(), shade=0.8)
        if lv < 2:
            for i in range(4):
                a = i * 1.7 + seed
                c = top + V(np.cos(a) * 0.42, -0.45, np.sin(a) * 0.42)
                k = 46 if lv == 0 else 8
                at = c + rng.normal(0, 1, (k, 3)) * [0.10, 0.20, 0.10]
                for p in at:
                    m.add(icosphere(0).scale(0.036 if lv == 0 else 0.10).at(p), "leaf", date * rng.uniform(0.7, 1.2), glow=0.2, sway=0.3)
        models.append(m)
    finish(models, (0, 38, 130))


def poplar(name, seed, h, spread, gold):
    """a desert poplar: a thick, twisted trunk that has died back more than once, and a crown of coins"""
    rng = np.random.default_rng(seed)
    t = np.linspace(0, 1, 11)
    trunk = np.column_stack([0.34 * np.sin(t * 5 + seed) * t * h * 0.16, -0.4 + (h * 0.62 + 0.4) * t, 0.34 * np.cos(t * 4.2 + seed * 2) * t * h * 0.16])
    pads = []
    for i in range(11):
        q = i / 10
        a = i * 2.39996 + rng.uniform(-0.4, 0.4)
        out = spread * np.sin(np.pi * (0.16 + 0.80 * q)) * rng.uniform(0.45, 0.8)
        s = h * 0.175 * (1.15 - 0.4 * q) * rng.uniform(0.85, 1.2)
        pads.append((V(np.cos(a) * out, h * (0.40 + 0.56 * q), np.sin(a) * out), (s * 1.15, s * 1.0, s * 1.15)))
    T = Tree(trunk, pads, food=26, first=4, step=0.22, kill=0.4, tip=0.0068, pipe=2.05, seed=seed)
    cols = np.array([hexcol(c) for c in gold])
    twigs = np.where((T.r < 0.022) & (T.P[:, 1] > h * 0.25))[0]
    models = []
    for lv, (count, fat) in enumerate([(13000, 1.45), (4000, 2.5), (950, 4.8)]):
        m = Model(name if lv == 0 else f"{name}.{lv}")
        T.wood(m, hexcol(0x6E5F50), thinnest=(0, 0.016, 0.045)[lv], sides=(1, 0.6, 0.4)[lv], skip=(1, 2, 3)[lv], rough=0.34, height=h)
        g = np.random.default_rng(seed)
        k = g.choice(twigs, count)
        at = T.P[k] + g.normal(0, 1, (count, 3)) * [0.24, 0.19, 0.24]
        # half of them hang on the outside of the crown, where the light is
        pick = g.integers(0, len(T.pads), count)
        shell = np.array([c for c, _ in T.pads])[pick] + np.array([r for _, r in T.pads])[pick] * norm(g.normal(size=(count, 3))) * g.uniform(0.62, 1.04, (count, 1))
        at = np.where(g.uniform(0, 1, (count, 1)) < 0.86, shell, at)
        _, q, out = T.pad_of(at)
        part, along, which = leaves(at, g.uniform(0.13, 0.20, count) * fat, norm(out * 0.7 + [0, 0.7, 0]), OVAL, seed + 1, 0.7)
        part.nrm = norm(part.nrm * 0.4 + out[which] * 0.65 + [0, 0.2, 0])
        lump = np.array([fbm(p[0] * 0.55, p[1] * 0.7 + p[2] * 0.55, 2, seed) for p in at])
        u = np.clip(0.5 + 0.55 * lump + g.normal(0, 0.16, count), 0, 1)
        c = np.where(u[:, None] < 0.5, cols[0] + (cols[1] - cols[0]) * u[:, None] * 2, cols[1] + (cols[2] - cols[1]) * (u[:, None] * 2 - 1))
        # dark and small: gaps between leaves should look into shade, never on a smooth lump
        cores(m, T, cols[0] * 0.85, size=(0.42, 0.34, 0.32)[lv], level=(2, 1, 1)[lv], seed=seed, shade=0.5, glow=0.5)
        shade = np.clip(0.60 + 0.38 * q[:, 1] + 0.16 * np.hypot(q[:, 0], q[:, 2]), 0.3, 1)[which]
        m.add(part, "leaf", c[which], wear=along, glow=0.8, sway=1.0, phase=g.uniform(0, 1, count)[which], shade=shade)
        models.append(m)
    finish(models, (0, 45, 150))


def tamarisk(name, seed, h, bloom):
    """a fountain of thin wands with feathers of dusty violet at their ends"""
    rng = np.random.default_rng(seed)
    wands = []
    for i in range(34):
        a = i * 2.39996
        out = V(np.cos(a), 0, np.sin(a))
        q = np.sqrt((i + 0.5) / 34)
        long = h * rng.uniform(0.8, 1.1) * (1.05 - 0.25 * q)
        g = np.linspace(0, 1, 7)
        wands.append(out * 0.12 * q + (out * (q * 0.75 * long * g**1.25)[:, None] + V(0, 1, 0) * (long * (g - 0.30 * q * g**2.4))[:, None]) + rng.normal(0, 0.03, (7, 3)) * g[:, None] - [0, 0.1, 0])
    green, tip = hexcol(0x6F7A55), hexcol(bloom)
    models = []
    for lv, (each, blades, width, fat) in enumerate([(26, 9, 0.055, 1.0), (10, 7, 0.10, 1.6), (4, 5, 0.2, 2.6)]):
        m = Model(name if lv == 0 else f"{name}.{lv}")
        if lv < 2:
            for w in wands:
                m.add(tube(w, np.linspace(0.022, 0.004, 7), 4 if lv == 0 else 3, caps=False), "bark", hexcol(0x6B4438), sway=lambda p: np.clip(p[:, 1] / h, 0, 1))
        g = np.random.default_rng(seed)
        which = np.repeat(np.arange(len(wands)), each)
        s = g.uniform(0.30, 1.0, len(which)) ** 0.8
        at = np.array([[np.interp(q, np.linspace(0, 1, 7), wands[k][:, c]) for c in range(3)] for k, q in zip(which, s)]) + g.normal(0, 0.05, (len(which), 3))
        out = norm(at * [1, 0.4, 1] + 1e-6)
        part, along, w = tufts(at, g.uniform(0.14, 0.24, len(at)) * fat * h / 2.2, blades, width, norm(out * 0.5 + [0, 1, 0]), seed + 5, spread=(0.3, 1.45))
        part.nrm = norm(part.nrm * 0.5 + out[w] * 0.7)
        f = np.clip((s - 0.55) / 0.3 + g.normal(0, 0.3, len(s)), 0, 1)
        col = (green + (tip - green) * f[:, None]) * g.uniform(0.75, 1.15, len(s))[:, None]
        m.add(part, "leaf", col[w] * (0.65 + 0.35 * along)[:, None], wear=along, glow=0.6, sway=np.clip(0.3 + part.pos[:, 1] / h, 0, 1), phase=g.uniform(0, 1, len(s))[w],
              shade=np.clip(0.45 + 0.6 * s, 0, 1)[w])
        models.append(m)
    finish(models, (0, 26, 85))


def thorn(name, seed, r, low, high):
    """camel thorn: a cushion of stiff twigs"""
    models = []
    for lv, (count, blades, width, fat) in enumerate([(190, 9, 0.028, 1.0), (80, 7, 0.05, 1.3), (26, 6, 0.10, 1.8)]):
        g = np.random.default_rng(seed)
        m = Model(name if lv == 0 else f"{name}.{lv}")
        d = norm(g.normal(size=(count, 3)) * [1, 0.8, 1])
        d[:, 1] = np.abs(d[:, 1])
        reach = g.uniform(0.15, 1.0, count) ** 0.6
        at = d * reach[:, None] * [r, r * 0.62, r] * (1 + 0.25 * np.sin(np.arctan2(d[:, 2], d[:, 0]) * 3 + seed))[:, None]
        part, along, w = tufts(at, g.uniform(0.20, 0.34, count) * r * fat, blades, width, norm(d + [0, 0.25, 0]), seed + 1, spread=(0.05, 1.2))
        part.nrm = norm(part.nrm * 0.5 + d[w] * 0.7 + [0, 0.2, 0])
        a, b = hexcol(low), hexcol(high)
        col = (a + (b - a) * along[:, None]) * g.uniform(0.75, 1.2, count)[w][:, None]
        m.add(part, "leaf", col, wear=along, glow=0.3, sway=np.clip(part.pos[:, 1] / r, 0, 1) * 0.4, phase=g.uniform(0, 1, count)[w], shade=np.clip(0.4 + 0.65 * reach, 0, 1)[w])
        models.append(m)
    finish(models, (0, 18, 60))


def reed(name, seed, count, h):
    models = []
    for lv, (share, wide) in enumerate([(1.0, 1.0), (0.5, 1.8), (0.25, 3.2)]):
        g = np.random.default_rng(seed)
        m = Model(name if lv == 0 else f"{name}.{lv}")
        for i in range(int(count * share)):
            a, d = g.uniform(0, 6.28), 0.5 * np.sqrt(g.uniform())
            foot, tall, lean = V(np.cos(a) * d, -0.25, np.sin(a) * d), h * g.uniform(0.65, 1.1), g.uniform(0.05, 0.4)
            way = V(np.cos(a + g.normal(0, 0.7)), 0, np.sin(a + g.normal(0, 0.7)))
            s = np.linspace(0, 1, (6, 4, 3)[lv])
            P = foot + V(0, 1, 0) * (tall * (s - 0.18 * lean * s**3))[:, None] + way * (tall * lean * s**2.2)[:, None]
            side = np.cross(way, V(0, 1, 0))
            ph = g.uniform()
            w = 0.013 * wide * (1 - 0.88 * s**2)
            pos = np.stack([P - side * w[:, None], P + side * w[:, None]], 1).reshape(-1, 3)
            idx = [t for k in range(len(s) - 1) for t in ((2 * k, 2 * k + 1, 2 * k + 3), (2 * k, 2 * k + 3, 2 * k + 2))]
            far = np.repeat(s, 2)
            col = hexcol(0x59683A) + (hexcol(0xB7A566) - hexcol(0x59683A)) * np.clip(far * 1.3 - 0.35 + g.uniform(-0.2, 0.2), 0, 1)[:, None]
            m.add(Part(pos, np.tile(norm(way + [0, 0.6, 0]), (len(pos), 1)), np.zeros((len(pos), 2)), idx), "leaf", col, wear=far, glow=0.6, sway=far**1.5, phase=ph, shade=0.45 + 0.55 * far)
            if i % 4 == 0:
                part, along, _ = tufts(P[-1:] + [[0, 0.02, 0]], np.array([0.24 * tall / 1.8]), (16, 9, 5)[lv], 0.09 * wide**0.5, np.array([[way[0] * 0.5, 1.0, way[2] * 0.5]]), seed + i, spread=(0.7, 1.5))
                m.add(part, "leaf", hexcol(0xC9B793) * (0.7 + 0.35 * along)[:, None], wear=along, glow=0.7, sway=1.0, phase=ph)
        models.append(m)
    finish(models, (0, 20, 70))


def tumble():
    """a ball of dead twigs on its way somewhere"""
    models = []
    for lv, (count, seg, fat) in enumerate([(120, 7, 1.0), (46, 5, 1.7), (18, 4, 3.0)]):
        g = np.random.default_rng(5)
        m = Model("sandfall_tumble" if lv == 0 else f"sandfall_tumble.{lv}")
        for i in range(count):
            a, b = norm(g.normal(size=3)), norm(g.normal(size=3))
            t = np.linspace(-0.2, g.uniform(0.9, 1.6), seg)
            d = norm(a * np.cos(t)[:, None] + norm(np.cross(a, b)) * np.sin(t)[:, None])
            p = d * (0.40 * g.uniform(0.55, 1.0) * (0.75 + 0.3 * t / t[-1]))[:, None] + [0, 0.38, 0]
            m.add(tube(p, np.linspace(0.0075, 0.003, seg) * fat, 3, caps=False), "bark", hexcol(0xB08B5C) * g.uniform(0.7, 1.25), shade=np.clip(np.linalg.norm(p.mean(0) - [0, 0.38, 0]) * 2.6, 0.4, 1))
        models.append(m)
    finish(models, (0, 16, 50))


# ---------------------------------------------------------------- stone


def bands(y, seed):
    """how far each bed of the sandstone stands out, in metres; soft beds are worn back"""
    out = np.zeros_like(y)
    for q, (f, a) in enumerate([(0.42, 0.62), (1.15, 0.30), (3.1, 0.09)]):
        k = np.floor(y * f)
        s = np.clip((y * f - k) / 0.14, 0, 1)
        step = np.array([gnoise(v * 3.7 + 0.5, seed * 1.3 + q, seed + q) for v in np.concatenate([k, k - 1])]).reshape(2, -1)
        out += a * (step[1] + (step[0] - step[1]) * s * s * (3 - 2 * s))
    return out


def stone(name, part, solid=None, far=0.8, hull=False):
    m = Model(name)
    m.add(part, "sandstone", np.ones(3))
    if hull:
        from scipy.spatial import ConvexHull
        pts = part.pos[np.random.default_rng(1).choice(part.count, min(600, part.count), replace=False)]
        v = pts[ConvexHull(pts).vertices]
        m.solid_hull(v[np.linspace(0, len(v) - 1, min(40, len(v))).astype(int)])
    else:
        m.shapes.append({"type": "mesh", "tri": solid.pos[solid.idx].reshape(-1, 3)})
    m.save(ao=True, rays=32, far=far, floor=None)


def slabs():
    """blocks that fell from the hard layers: flat-bedded, corners gone round"""
    for i in range(5):
        p = boulder(700 + i, 4 if i < 3 else 3, [8, 7, 10, 9, 6][i], [(1.2, 0.50, 0.95), (1.0, 0.72, 0.85), (1.35, 0.38, 1.0), (0.95, 0.60, 1.05), (1.1, 0.85, 0.8)][i], 0.7)
        side = np.clip(1 - np.abs(p.nrm[:, 1:2]), 0, 1)
        p.pos = p.pos + norm(p.pos * [1, 0, 1] + 1e-6) * side * 0.16 * bands(p.pos[:, 1] * 3.2 + i * 5, 40 + i)[:, None]
        stone(f"sandfall_slab_{i}", smooth_normals(p), hull=True)


def crags():
    for i in range(4):
        p = crag(300 + i, 5, [1.5, 1.1, 1.9, 1.3][i], 0.06)
        side = np.clip(1 - np.abs(p.nrm[:, 1:2]), 0, 1)
        p.pos = p.pos + norm(p.pos * [1, 0, 1] + 1e-6) * side * 0.22 * bands(p.pos[:, 1] * 2.6 + i * 7, 60 + i)[:, None]
        stone(f"sandfall_crag_{i}", smooth_normals(p), hull=True)


def wrapped(p, seed, amount, fine=0.10):
    """weathering for the big carved shapes: beds stand out, and nothing is quite round"""
    side = np.clip(1.15 - np.abs(p.nrm[:, 1]), 0, 1)
    k = amount * bands(p.pos[:, 1] + 0.5 * n3(p.pos, 0.09, seed), seed) * side + 0.75 * amount * n3(p.pos, 0.23, seed + 3) + fine * n3(p.pos, 1.1, seed + 7, 4)
    p.pos = p.pos + p.nrm * k[:, None]
    return smooth_normals(p, 1e-3)


def hoodoo(name, seed, h, beds, cap, cell):
    """a pinnacle left standing under a slab of harder stone. beds: (share of the height, radius in heights) of the soft layers, which never
    lie quite above each other; cap: (from, to, radius, how far it sits to one side)"""
    rng = np.random.default_rng(seed)
    Q, R = np.array(beds, float).T
    off = np.cumsum(rng.normal(0, 0.016, (len(Q), 2)), 0) * h
    way, low, high, wide = rng.uniform(0, 6.28), *cap[:3]

    def make(cell):
        def f(P):
            x, y, z = P.T
            q = y / h
            cx, cz = np.interp(q, Q, off[:, 0]), np.interp(q, Q, off[:, 1])
            a = np.arctan2(z - cz, x - cx)
            k = 1 + 0.14 * np.sin(2 * a + seed + q * 2) + 0.09 * np.sin(3 * a + seed * 2 - q * 3) + 0.05 * np.sin(5 * a + seed)
            d = np.hypot(x - cx, z - cz) - np.interp(q, Q, R) * h * k - 0.30 * bands(y + 0.3 * n3(P, 0.12, seed), seed)
            # the cap: a slab with corners, sloping a little, broken off unevenly
            ux, uz = x - cx - np.cos(way) * cap[3] * h, z - cz - np.sin(way) * cap[3] * h
            tilt = q + 0.10 * (ux * np.cos(way) + uz * np.sin(way)) / h
            flat = (np.abs(ux) ** 2.5 + np.abs(uz * 1.22) ** 2.5) ** (1 / 2.5) - wide * h * (1 + 0.15 * np.sin(3 * a + seed) + 0.07 * np.sin(7 * a) - 1.6 * np.abs(q - (low + high) / 2 - 0.02))
            lid = np.maximum(tilt - high, low - tilt) * h
            slab = np.where((flat > 0) & (lid > 0), np.hypot(flat, lid), np.maximum(flat, lid)) - 0.018 * h
            return np.maximum(np.minimum(np.maximum(d, (q - high) * h), slab) * 0.8 - 0.26 * n3(P, 0.5, seed + 3) - 0.05 * n3(P, 1.6, seed + 7), -1.2 - y)
        w = max(wide + cap[3], R.max()) * h * 1.35 + 0.4
        return smooth_normals(surface(f, (-w, -1.4, -w), (w, h * 1.12 + 0.3, w), cell), 1e-3)
    stone(name, make(cell), make(cell * 3), far=2.0)


def arch(name, seed, path, thick, oval=(1.0, 1.0), rows=130, seg=52, amount=0.95):
    """a rib of rock left standing when the softer stone behind it went"""
    P = curve(path, 12)
    along = np.linspace(0, 1, len(P))

    def make(n, k):
        s = np.linspace(0, 1, n)
        Q = np.column_stack([np.interp(s, along, P[:, c]) for c in range(3)])
        R = np.interp(s, np.linspace(0, 1, len(thick)), thick)
        return wrapped(tube(Q, R, k, caps=True, oval=oval, up=(0, 0, 1)), seed, amount)
    stone(name, make(rows, seg), make(44, 14), far=5.0)


def fin(name, seed, out, hole, thick, cell):
    """a wall of rock the wind has broken through, not a hoop: out is its outline from one foot over the top to the other, hole the
    outline of the opening, thick (height, half depth)"""
    ring = lambda q: curve([(x, y, 0) for x, y in q], 4)[:, :2]
    body, gap = ring(out), ring(hole)
    H, D = np.array(thick, float).T

    def make(cell):
        def signed(line, x, y):
            """distance to a closed outline, below 0 inside"""
            near, inside = np.full(len(x), np.inf), np.zeros(len(x), bool)
            for a, b in zip(line, np.roll(line, -1, 0)):
                e, px, py = b - a, x - a[0], y - a[1]
                t = np.clip((px * e[0] + py * e[1]) / max(e @ e, 1e-9), 0, 1)
                near = np.minimum(near, np.hypot(px - t * e[0], py - t * e[1]))
                if a[1] != b[1]:
                    inside ^= ((a[1] > y) != (b[1] > y)) & (px < e[0] * py / e[1])
            return np.where(inside, -near, near)

        def f(P):
            x, y, z = P.T
            n = n3(P, 0.10, seed)
            beds = bands(y + 0.5 * n, seed)
            wx, wy = x + 0.9 * n3(P, 0.16, seed + 3), y + 0.5 * n3(P, 0.2, seed + 5)
            o, g = signed(body, wx, wy) - 0.85 * beds, signed(gap, wx, wy) + 0.45 * beds
            side = np.abs(z + 0.9 * n) - np.interp(y, H, D) - 0.9 * beds - 0.35 * np.clip(g, 0, 3)
            k = 1.1               # soft edges: stone that has stood in the wind
            s = lambda a, b: np.maximum(a, b) + np.maximum(k - np.abs(a - b), 0) ** 2 / (4 * k)
            both = s(s(o, side), -g * 0.9)
            return both * 0.8 - 0.55 * n3(P, 0.30, seed + 7) - 0.16 * n3(P, 0.95, seed + 9)
        (x0, y0), (x1, y1) = body.min(0), body.max(0)
        d = D.max() + 3.2
        return smooth_normals(surface(f, (x0 - 1.6, -4.2, -d), (x1 + 1.6, y1 + 1.8, d), cell), 1e-3)
    stone(name, make(cell), make(cell * 1.7), far=5.0)      # fine enough that nobody walks into the drawn rock


def arches():
    # what one walks through is as wide and high as ever; round it stands what is left of a cliff: a broad pier, a shoulder, a thin leg
    fin("sandfall_arch_0", 31, [(-19.5, -6), (-19, 3), (-17.2, 9), (-17, 14.5), (-13.6, 18.4), (-12.4, 22), (-6, 23.6), (0, 23.0), (5.5, 23.8), (10.4, 21.6), (12.6, 17), (15.8, 12), (16.4, 5), (19.2, -6)],
        [(-8.4, -8), (-9.2, 2), (-8.6, 8), (-6.2, 14), (-1.0, 17.9), (4.2, 18.0), (8.0, 14), (9.6, 7), (9.4, -8)], [(-5, 5.6), (2, 4.4), (9, 3.4), (16, 2.7), (24, 2.2)], 0.56)
    fin("sandfall_arch_1", 57, [(-14, -6), (-13.2, 3), (-12.6, 9), (-9.4, 12.6), (-8, 16), (-1.5, 17.0), (5, 15.4), (8.4, 11.8), (13, 7.6), (17.2, 4.4), (21.5, -6)],
        [(-5.0, -8), (-5.8, 3), (-4.6, 8.6), (-0.8, 12.2), (3.4, 10.4), (6.0, 4.6), (10.5, 0.4), (12, -8)], [(-5, 4.4), (2, 3.4), (8, 2.7), (17, 2.0)], 0.53)


ALL = {
    "palm": lambda: [palm("sandfall_palm_0", 21, 8.5, 0.10), palm("sandfall_palm_1", 22, 11.0, 0.17), palm("sandfall_palm_2", 23, 6.0, 0.26)],
    "poplar": lambda: [poplar("sandfall_poplar_0", 41, 9.5, 2.9, (0xA8741E, 0xD79A28, 0xE8BD4C)), poplar("sandfall_poplar_1", 42, 7.5, 3.1, (0x9C7A24, 0xD9A630, 0xEBC75E)),
                       poplar("sandfall_poplar_2", 47, 11.0, 2.7, (0xB07A20, 0xDE9F2C, 0xE6B440))],
    "tamarisk": lambda: [tamarisk("sandfall_tamarisk_0", 51, 2.6, 0xA88AA0), tamarisk("sandfall_tamarisk_1", 52, 1.9, 0xB99CA6)],
    "thorn": lambda: [thorn("sandfall_thorn_0", 61, 0.62, 0x5C5A38, 0xA8A06A), thorn("sandfall_thorn_1", 62, 0.5, 0x6A4F38, 0xB4946A)],
    "reed": lambda: [reed("sandfall_reed_0", 71, 44, 2.1), reed("sandfall_reed_1", 72, 30, 1.6)],
    "tumble": tumble,
    "slab": slabs,
    "crag": crags,
    "hoodoo": lambda: [hoodoo("sandfall_hoodoo_0", 81, 8.5, [(-0.2, 0.34), (0.0, 0.27), (0.16, 0.185), (0.30, 0.165), (0.40, 0.185), (0.52, 0.135), (0.62, 0.155), (0.76, 0.12), (1.0, 0.12)], (0.76, 0.96, 0.235, 0.045), 0.18),
                       hoodoo("sandfall_hoodoo_1", 82, 6.0, [(-0.2, 0.36), (0.05, 0.27), (0.22, 0.21), (0.38, 0.225), (0.50, 0.16), (0.66, 0.175), (0.80, 0.115), (1.0, 0.11)], (0.80, 0.93, 0.185, 0.06), 0.13),
                       hoodoo("sandfall_hoodoo_2", 83, 4.2, [(-0.3, 0.44), (0.05, 0.34), (0.26, 0.25), (0.44, 0.27), (0.60, 0.19), (0.74, 0.20), (1.0, 0.17)], (0.74, 1.0, 0.27, -0.05), 0.108)],
    "arch": arches,
    "bridge": lambda: arch("sandfall_bridge", 91, [(-19, -7, 0.5), (-14, -3.2, 0), (-7, -0.6, -0.3), (0, 0.2, 0), (7, -0.8, 0.3), (14, -3.4, 0), (19, -7, 0)], [5.5, 4.6, 3.5, 2.9, 3.4, 4.6, 5.5], (1.25, 0.72), 110, 44, 0.6),
}

if __name__ == "__main__":
    for k in sys.argv[1:] or ALL:
        ALL[k]()
