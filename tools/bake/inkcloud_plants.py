"""What grows and hangs in Inkcloud Heights: ink pines, bare trees, bamboo, orchids, moss dots, rocks in the air, stone arches.

    python3 inkcloud_plants.py              make them all
    python3 inkcloud_plants.py pine floe    only some"""
import sys

import numpy as np

from kit import Model, Part, V, _grid, hexcol, icosphere, norm, smooth_normals, tube
from noise import cells, fbm, gnoise
from rocks import boulder, crag, n3
import trees
from trees import PETAL, Tree, cores, leaves, over_pads, tufts

BARK = hexcol(0x2C2826)
INK, SHADE = hexcol(0x141A1C), hexcol(0x3E5550)
REED = [(0, 0), (-0.055, 0.3), (-0.035, 0.7), (0, 1.0), (0.035, 0.7), (0.055, 0.3)]


def grown(m, k):
    for ps in m.bins.values():
        for p, *_ in ps:
            p.pos *= k


def finish(models, away):
    """everything that grows is drawn with one brush: wood and leaves share a material"""
    for m in models:
        for kind in ("leaf", "bark"):
            m.bins.setdefault("inkleaf", []).extend(m.bins.pop(kind, []))
    trees.finish(models, away)


def level_names(name):
    return [Model(name if i == 0 else f"{name}.{i}") for i in range(3)]


# ---------------------------------------------------------------- trees


def pine(name, seed, h, lean, layers, scale=1.25):
    """a pine of the high rocks: a crooked trunk and a few level shelves of needles, all reaching out the same way over the gap"""
    rng = np.random.default_rng(seed)
    t = np.linspace(0, 1, 15)
    bow = lean * h * (1.15 * t - 0.5 * t**2 + 0.10 * np.sin(t * 7 + seed))
    side = 0.10 * h * np.sin(t * 4.4 + seed * 1.7) * t
    trunk = np.column_stack([bow, -0.6 + (h + 0.6) * t * (1 - 0.12 * t), side])
    at = lambda q: np.array([np.interp(q, t, trunk[:, k]) for k in range(3)])
    pads = []
    for i in range(layers):
        q = 0.42 + 0.58 * i / (layers - 1)
        turn = rng.uniform(-0.55, 0.55) + (np.pi if i in (1, 4) else 0)
        reach = h * (0.44 - 0.34 * q) * rng.uniform(0.8, 1.2) * (0.6 if i in (1, 4) else 1.25)
        wide = h * (0.30 - 0.13 * q) * rng.uniform(0.85, 1.15)
        pads.append((at(q) + [np.cos(turn) * reach, 0.10 * h * (1 - q) * rng.uniform(0, 1), np.sin(turn) * reach], (wide * 1.35, wide * 0.17, wide * 0.92)))
    T = Tree(trunk, pads, food=14, first=5, step=0.22, seed=seed + 40)
    twigs = np.where((T.r < 0.032) & (T.P[:, 1] > h * 0.28))[0]
    models = level_names(name)
    for lv, (m, (count, blades, width, fat)) in enumerate(zip(models, [(1000, 12, 0.046, 1.0), (380, 8, 0.085, 1.45), (130, 6, 0.19, 2.2)])):
        T.wood(m, BARK, thinnest=(0, 0.016, min(0.05, 0.8 * T.r.max()))[lv], sides=(0.8, 0.55, 0.36)[lv], skip=(1, 2, 3)[lv], rough=0.24, height=h)
        r = np.random.default_rng(seed)
        k = r.choice(twigs, count)
        p = T.P[k] + np.column_stack([r.normal(0, 0.14, count), r.uniform(-0.01, 0.07, count), r.normal(0, 0.14, count)])
        _, q, out = T.pad_of(p)
        part, along, which = tufts(p, r.uniform(0.22, 0.36, count) * fat, blades, width, norm(out * 0.35 + [0, 1, 0]), seed + 7, spread=(0.05, 1.05))
        part.nrm = norm(part.nrm * 0.45 + out[which] * 0.5 + [0, 0.45, 0])
        tone = r.uniform(0.6, 1.35, count)[which]
        shade = np.clip(0.55 + 0.45 * q[:, 1] + 0.2 * np.hypot(q[:, 0], q[:, 2]), 0.25, 1)[which] * (0.6 + 0.4 * along)
        m.add(part, "leaf", (INK + (SHADE - INK) * along[:, None]) * tone[:, None], wear=along, glow=0.25, sway=np.clip(0.2 + 0.7 * part.pos[:, 1] / h, 0, 1), phase=r.uniform(0, 1, count)[which], shade=shade)
        # what fills a shelf are dark needles that stick out all round, not a slab; only from afar there is a small heart in it
        n, blades, width, fat = [(560, 9, 0.054, 1.0), (260, 6, 0.11, 1.4), (70, 5, 0.20, 1.9)][lv]
        p, _, d = over_pads([(c, b * [0.72, 0.55, 0.72]) for c, b in ((c, np.asarray(b)) for c, b in pads)], n, r, low=-1.0, seed=seed, top=0.45)
        part, along, which = tufts(p, r.uniform(0.24, 0.38, n) * fat, blades, width, norm(d * [1, 0.7, 1] + [0, 0.15, 0]), seed + 8, spread=(0.0, 1.0))
        m.add(part, "leaf", INK * 0.8 * (0.8 + 0.5 * along[:, None]), wear=along * 0.6, glow=0.2, sway=np.clip(0.2 + 0.7 * part.pos[:, 1] / h, 0, 1), phase=r.uniform(0.3, 1, n)[which], shade=0.42 + 0.2 * along)
        if lv == 2:
            cores(m, T, INK * 0.6, size=(0, 0.34, 0.42)[lv], level=1, seed=seed)
        grown(m, scale)
    finish(models, (0, 36, 120))


def bare(name, seed, h, blossom=0, scale=1.2):
    """a leafless tree drawn in one dry stroke after another; blossom: how many pale flowers it still carries"""
    rng = np.random.default_rng(seed)
    t = np.linspace(0, 1, 14)
    trunk = np.column_stack([0.30 * h * np.sin(t * 5.3 + seed) * t * (1 - 0.4 * t) + 0.22 * h * t, -0.5 + (h * 0.7 + 0.5) * t, 0.24 * h * np.cos(t * 4.1 + seed * 2) * t])
    top = trunk[-1]
    pads = [(top + [np.cos(a) * h * d, h * u, np.sin(a) * h * d], (h * 0.24, h * 0.16, h * 0.24))
            for a, d, u in zip(rng.uniform(0, 6.28) + np.arange(6) * 2.4, rng.uniform(0.16, 0.42, 6), rng.uniform(-0.18, 0.26, 6))]
    T = Tree(trunk, pads, food=5, first=6, step=0.24, kill=0.30, tip=0.007, pipe=2.05, seed=seed)
    tips = np.where(T.r < 0.014)[0]
    models = level_names(name)
    for lv, m in enumerate(models):
        T.wood(m, BARK * 0.8, thinnest=(0, 0.0125, 0.03)[lv], sides=(0.75, 0.5, 0.4)[lv], skip=(1, 2, 3)[lv], rough=0.3, height=h)
        if blossom:
            n, fat = (blossom, blossom // 3, blossom // 8)[lv], (1, 1.8, 3.2)[lv]
            r = np.random.default_rng(seed)
            p = T.P[r.choice(tips, n)] + r.normal(0, 0.04, (n, 3))
            part, along, which = leaves(p, r.uniform(0.06, 0.11, n) * fat, norm(r.normal(size=(n, 3)) + [0, 0.5, 0]), PETAL, seed, 0.6)
            m.add(part, "leaf", hexcol(0xE6E2DC) * (0.75 + 0.25 * along[:, None]), wear=along, glow=0.7, sway=0.6, phase=r.uniform(0, 1, n)[which], shade=0.95)
        grown(m, scale)
    finish(models, (0, 34, 110))


def bamboo(name, seed, culms, h=6.0):
    """a stand of bamboo: each culm three or four strokes with a gap at the joint, leaves in threes like the character 个"""
    models = level_names(name)
    for lv, m in enumerate(models):
        rng = np.random.default_rng(seed)
        P, face = [], []
        for c in range(culms):
            a, d = rng.uniform(0, 6.28), 1.5 * np.sqrt(rng.uniform(0, 1))
            tall, lean, way = h * rng.uniform(0.6, 1.1), rng.uniform(0.10, 0.30), rng.uniform(0, 6.28)
            foot = V(np.cos(a) * d, -0.2, np.sin(a) * d)
            u = np.linspace(0, 1, 10)
            line = foot + np.column_stack([np.cos(way) * lean * tall * u**2.2, tall * u * (1 - 0.06 * u), np.sin(way) * lean * tall * u**2.2])
            r = 0.045 * (1 - 0.7 * u) + 0.006
            if lv == 0:
                for i in range(9):
                    m.add(tube([line[i], line[i] + (line[i + 1] - line[i]) * 0.5, line[i] + (line[i + 1] - line[i]) * 0.97], [r[i] * 1.12, r[i] * 0.92, r[i] * 1.1], 6), "bark", SHADE * rng.uniform(0.5, 0.9), sway=u[i])
            else:
                m.add(tube(line[::3], r[::3] * (1.2, 1.7)[lv - 1], 4 if lv == 1 else 3, caps=False), "bark", SHADE * 0.6, sway=u[::3].repeat(5 if lv == 1 else 4))
            for _ in range(22):
                q = rng.uniform(0.35, 1.0)
                twig = rng.uniform(0, 6.28)
                P.append([np.interp(q, u, line[:, k]) for k in range(3)] + np.array([np.cos(twig), rng.uniform(-0.1, 0.25), np.sin(twig)]) * rng.uniform(0.15, 0.75) * (1.25 - 0.6 * q))
        P = np.array(P)
        n, fan, fat = len(P), (5, 3, 1)[lv], (1, 1.35, 2.6)[lv]
        k = np.repeat(np.arange(n), fan)
        a = np.tile(np.linspace(-0.9, 0.9, fan) if fan > 1 else [0.0], n) + np.repeat(rng.uniform(0, 6.28, n), fan)
        d = norm(np.column_stack([np.cos(a), rng.uniform(-1.3, -0.35, n * fan), np.sin(a)]))
        size = rng.uniform(0.32, 0.58, n * fan) * fat
        across = norm(np.cross(d, V(0, 1, 0)) + rng.normal(0, 0.25, (n * fan, 3)))
        S = np.array([(0, 0), (-0.085, 0.3), (0, 1.0), (0.085, 0.3)])
        pos = P[k][:, None] + (S[None, :, :1] * across[:, None] + S[None, :, 1:] * d[:, None]) * size[:, None, None]
        idx = (np.array([(0, 1, 2), (0, 2, 3)])[None] + np.arange(n * fan)[:, None, None] * 4).reshape(-1, 3)
        nrm = np.repeat(norm(np.cross(across, d) * 0.4 + [0, 0.8, 0]), 4, 0)
        along = np.tile(S[:, 1], n * fan)
        tone = np.repeat(rng.uniform(0.5, 1.5, n * fan), 4)
        m.add(Part(pos.reshape(-1, 3), nrm, np.tile(S, (n * fan, 1)), idx), "leaf", INK + (SHADE - INK) * np.clip(tone * 0.6, 0, 1)[:, None], wear=along, glow=0.4,
              sway=np.clip(pos.reshape(-1, 3)[:, 1] / h, 0, 1), phase=np.repeat(rng.uniform(0, 1, n * fan), 4), shade=0.9)
    finish(models, (0, 30, 95))


def orchid(name, seed, blades=26, h=0.62):
    """a tuft of long leaves, each one bend of the wrist, and two or three pale flowers"""
    models = level_names(name)
    for lv, m in enumerate(models):
        rng = np.random.default_rng(seed)
        for i in range((blades, blades // 2, blades // 4)[lv]):
            a, l, bend = rng.uniform(0, 6.28), h * rng.uniform(0.7, 1.5), rng.uniform(0.5, 1.6)
            seg = (6, 4, 2)[lv]
            u = np.linspace(0, 1, seg + 1)
            out, up = l * (0.12 * u + 0.5 * bend * u**2), l * (u - 0.42 * bend * u**2.4)
            w = 0.016 * (1.0, 1.7, 3.5)[lv] * np.sin(np.clip(u * 0.94 + 0.06, 0, 1) * np.pi) ** 0.6
            c, s = np.cos(a), np.sin(a)
            mid = np.column_stack([c * (0.05 + out), up - 0.03, s * (0.05 + out)])
            off = np.column_stack([-s * w, 0 * w, c * w])
            p = np.stack([mid - off, mid + off], 1).reshape(-1, 3)
            m.add(Part(p, np.tile(norm([c * 0.3, 1, s * 0.3]), (len(p), 1)), np.column_stack([np.tile([0, 1], seg + 1), np.repeat(u, 2)]), _grid(2, seg + 1)), "leaf",
                  INK + (SHADE - INK) * rng.uniform(0.2, 1.0), wear=np.repeat(u, 2), glow=0.3, sway=np.repeat(u, 2) * 0.6, phase=rng.uniform(0, 1), shade=np.repeat(0.5 + 0.5 * u, 2))
        n = (18, 9, 4)[lv]
        stalk = rng.uniform(0, 6.28, 3)
        p = np.array([[np.cos(b) * 0.16, h * 0.95, np.sin(b) * 0.16] for b in stalk])[np.arange(n) % 3] + rng.normal(0, 0.03, (n, 3))
        part, along, which = leaves(p, np.full(n, 0.07) * (1, 1.4, 2)[lv], norm(rng.normal(size=(n, 3)) + [0, 0.6, 0]), PETAL, seed, 0.7)
        m.add(part, "leaf", hexcol(0xDCD9E2), wear=along, glow=0.7, sway=0.6, shade=1.0)
    finish(models, (0, 10, 26))


def dots(name, seed, n=26):
    """moss dots: the brush set down upright again and again along an edge, and the few stones they grow on"""
    models = level_names(name)
    for lv, m in enumerate(models):
        rng = np.random.default_rng(seed)
        for i in range(n // 5):
            a, d, s, tone = rng.uniform(0, 6.28), 1.2 * rng.uniform(0, 1) ** 0.7, rng.uniform(0.12, 0.34), rng.uniform(0.7, 1.0)
            wide = rng.uniform(0.6, 0.9)
            if lv == 2 and i % 2:
                continue
            p = icosphere(1 if lv < 2 else 0)
            q = p.pos * (1 + 0.22 * np.sin(p.pos[:, [1, 2, 0]] * 3.1 + i + seed))
            p.pos = np.column_stack([q[:, 0] * s, np.maximum(q[:, 1] * s * 0.72, -0.15), q[:, 2] * s * wide]) + [np.cos(a) * d, s * 0.25, np.sin(a) * d * 0.55]
            smooth_normals(p)
            m.add(p, "inkrock", np.full(3, tone))
        for i in range((n, n // 2, n // 4)[lv]):
            a, d = rng.uniform(0, 6.28), 1.4 * rng.uniform(0, 1) ** 0.7
            s = rng.uniform(0.022, 0.055) * (1, 1.35, 1.9)[lv]
            p = icosphere(0)
            p.pos = p.pos * [s, s * 0.7, s * rng.uniform(0.6, 0.9)] + [np.cos(a) * d, s * 0.3, np.sin(a) * d * 0.55]
            m.add(p, "leaf", INK * rng.uniform(0.7, 1.9), sway=0.02, phase=rng.uniform(0.3, 1), shade=0.6)
    finish(models, (0, 24, 60))


# ---------------------------------------------------------------- rock in the air


def hanging(seed, radius, depth, level, flat=0.10, blunt=0.0):
    """a rock with a level top at y = 0 that tapers to points below, split along upright joints. blunt: 1 for the round belly of a boulder"""
    rng = np.random.default_rng(seed)
    p = icosphere(level)
    u = p.pos.copy()
    a = np.arctan2(u[:, 2], u[:, 0])
    rho = np.hypot(u[:, 0], u[:, 1] * 0 + u[:, 2])
    edge = np.array([1 + 0.30 * gnoise(np.cos(q) * 1.4 + seed, np.sin(q) * 1.4, seed) + 0.13 * gnoise(np.cos(q) * 4 + seed, np.sin(q) * 4, seed + 1) for q in a])
    t = np.clip(-u[:, 1], 0, 1)
    out = np.where(u[:, 1] > 0, np.minimum(1, rho * 1.04) , (1 - t ** (1 + 1.6 * blunt)) ** 0.62)
    x, z = np.cos(a) * out * edge * radius, np.sin(a) * out * edge * radius
    col = np.array([cells(px / radius * 2.6 + seed, pz / radius * 2.6, seed + 5)[1] for px, pz in zip(x, z)])
    down = np.where(u[:, 1] > 0, -0.05 * smoothstep(0.86, 1.0, rho) * depth * 0.4, -depth * (0.05 + 0.95 * t ** 1.25) * (0.62 + 0.7 * col))
    lay = -down / depth * 5.2 + 0.4 * n3(u, 1.4, seed + 3)
    k = np.floor(lay)
    step = np.array([gnoise(v * 3.7 + 0.5, seed * 1.3, seed) for v in k]) * 0.16 * (t > 0.02)
    x, z = x * (1 + step), z * (1 + step)
    q = np.column_stack([x, down, z])
    rough = 0.05 * radius * n3(u, 5.0, seed + 8, 3)[:, None] * norm(q * [1, 0.2, 1] + 1e-6)
    p.pos = q + rough * (t > 0.01)[:, None]
    p.pos[:, 1] += (u[:, 1] > 0) * flat * n3(u, 3.0, seed + 2)
    return smooth_normals(p)


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def stone(name, seed, radius, depth, level, far, blunt=0.0):
    m = Model(name)
    m.add(hanging(seed, radius, depth, level, blunt=blunt), "inkrock", np.ones(3))
    m.solid_mesh()
    m.save(ao=True, rays=24, far=far, floor=None)


def block(name, part):
    """a loose block lying on the ground, its foot sunk"""
    m = Model(name)
    m.add(part, "inkrock", np.ones(3))
    m.solid_hull(part.pos[np.random.default_rng(1).choice(part.count, 40, replace=False)])
    m.save(ao=True, rays=24, far=0.8, floor=None)


def span(name, seed, long=30.0):
    """a natural arch, 30 m along z, its walkable back at y = 0"""
    nu, nv = 36, 76
    a, v = np.meshgrid(np.linspace(0, 2 * np.pi, nu + 1), np.linspace(-1, 1, nv + 1))
    z = v * long / 2
    half = 1.9 + 1.5 * np.abs(v) ** 2.5
    thick = 2.1 + 10.5 * np.abs(v) ** 2.6
    c, s = np.cos(a), np.sin(a)
    x = np.sign(c) * np.abs(c) ** 0.6 * half * np.where(s < 0, 1 - 0.28 * np.abs(s), 1)
    y = np.where(s > 0, 0.02 * s, s * thick) + 0.5 * np.cos(v * np.pi / 2)
    x = x + 0.9 * np.sin(v * 2.4 + seed) * (1 - v**2)
    p = Part(np.stack([x, y, z], -1), None, np.stack([a, z], -1), _grid(nu + 1, nv + 1, True))
    below = np.clip(-y / 1.2, 0, 1).ravel()
    q = p.pos
    k = np.array([cells(b[2] * 0.36 + seed, b[1] * 0.10 + b[0] * 0.2, seed)[1] for b in q]) - 0.5
    bump = np.array([fbm(b[0] * 0.8 + b[1] * 0.5, b[2] * 0.6 + b[1] * 0.3, 3, seed + 1) for b in q])
    n = norm(q - np.column_stack([0.9 * np.sin(v * 2.4 + seed).ravel() * (1 - v.ravel() ** 2), np.zeros(len(q)), q[:, 2]]))
    p.pos = q + n * ((1.5 * k + 0.7 * bump) * below)[:, None] * [1, 0.8, 0]
    p.pos[:, 1] += 0.06 * bump * (1 - below)
    p.nrm = np.zeros_like(p.pos)
    smooth_normals(p, 1e-4)
    m = Model(name)
    m.add(p, "inkrock", np.ones(3))
    m.solid_mesh()
    m.save(ao=True, rays=24, far=4.0, floor=None)


def face(name="inkcloud_face"):
    """a smooth, slightly leaning wall of rock, 24 m wide and 32 m high, that looks towards -z: the dragon is painted on it"""
    p = crag(977, 5, 1.0, 0.0)
    q = p.pos / np.abs(p.pos).max(0) * [13, 18, 5]
    q[:, 1] += 15
    front = q[:, 2] < 0
    q[front, 2] = np.maximum(q[front, 2], -2.2) + 0.25 * n3(p.pos[front], 1.3, 4)
    q[:, 2] += (q[:, 1] - 15) * 0.05
    p.pos = q
    smooth_normals(p)
    m = Model(name)
    m.add(p, "inkrock", np.full(3, 1.25))
    m.solid_mesh()
    m.mark("painting", (0, 15, -2.4))
    m.save(ao=True, rays=24, far=3.0, floor=None)


ALL = {
    "pine": lambda: [pine(f"inkcloud_pine_{i}", 61 + i, *q) for i, q in enumerate([(6.2, 0.55, 6), (5.0, 0.80, 5), (7.4, 0.32, 7), (4.2, 1.0, 5), (6.8, 0.48, 6)])],
    "bare": lambda: [bare("inkcloud_bare_0", 81, 5.0), bare("inkcloud_bare_1", 82, 6.2), bare("inkcloud_plum", 83, 4.4, blossom=420)],
    "bamboo": lambda: [bamboo("inkcloud_bamboo_0", 91, 9), bamboo("inkcloud_bamboo_1", 92, 14, 7.0), bamboo("inkcloud_bamboo_2", 93, 5, 4.6)],
    "orchid": lambda: [orchid("inkcloud_orchid_0", 101), orchid("inkcloud_orchid_1", 102, 18, 0.5)],
    "dots": lambda: [dots("inkcloud_dots_0", 111), dots("inkcloud_dots_1", 112, 16), dots("inkcloud_dots_2", 113, 36)],
    # round below: pointed ones hang in a chain like a string of flags
    "step": lambda: [stone(f"inkcloud_step_{i}", 121 + i, 2.3, (2.0, 2.7, 1.6)[i], 3, 1.5, 1.0) for i in range(3)],
    "floe": lambda: [stone(f"inkcloud_floe_{i}", 131 + i, 12.0, (17, 24, 13, 30)[i], 5, 5.0) for i in range(4)],
    "span": lambda: [span(f"inkcloud_span_{i}", 141 + i) for i in range(3)],
    "face": face,
    "crag": lambda: [block(f"inkcloud_crag_{i}", crag(300 + i, 4, (1.5, 2.2, 1.2, 1.9, 2.8)[i])) for i in range(5)],
    "boulder": lambda: [block(f"inkcloud_boulder_{i}", boulder(320 + i, 3, (9, 13, 8, 11)[i], (1, (0.7, 0.55, 0.9, 0.62)[i], 0.9))) for i in range(4)],
}

if __name__ == "__main__":
    for k in sys.argv[1:] or ALL:
        ALL[k]()
