"""What grows on the Candlestar Sea: crystal trees, star reeds, salt flowers, halite, pinnacles, and the paper lanterns afloat.

    python3 candlestar_plants.py              all of them
    python3 candlestar_plants.py tree         only some"""
import sys

import numpy as np

from kit import C, Model, Part, box, hexcol, icosphere, lathe, norm, patch, rod, rot, smooth_normals, tube
from noise import fbm
from trees import Tree

ICE, AQUA, LILAC, HONEY = map(hexcol, (0xDCEAF2, 0x9FD3DA, 0xB9ABDD, 0xF2D6A2))
SALT = hexcol(0xDDDAD2)


def shards(at, way, long, wide, seed, sides=4):
    """slender crystals with a point at both ends, many in one part"""
    rng = np.random.default_rng(seed)
    n = len(at)
    z = norm(way)
    x = norm(np.cross(z, rng.normal(size=(n, 3))))
    y = np.cross(z, x)
    a = np.arange(sides) * 2 * np.pi / sides
    out = (np.cos(a)[None, :, None] * x[:, None] + np.sin(a)[None, :, None] * y[:, None])
    belt = at[:, None] + z[:, None] * (long * 0.36)[:, None, None] + out * wide[:, None, None]
    pos = np.concatenate([at[:, None], belt, (at + z * long[:, None])[:, None]], 1)
    nrm = np.concatenate([-z[:, None], out, z[:, None]], 1)
    k = sides + 2
    face = []
    for i in range(sides):
        j = (i + 1) % sides
        face += [(0, 1 + j, 1 + i), (1 + i, 1 + j, sides + 1)]
    idx = (np.array(face)[None] + (np.arange(n) * k)[:, None, None]).reshape(-1, 3)
    along = np.tile(np.concatenate([[0], np.full(sides, 0.36), [1]]), n)
    return Part(pos.reshape(-1, 3), nrm.reshape(-1, 3), np.column_stack([along, np.zeros(n * k)]), idx), along, np.repeat(np.arange(n), k)


def save(models, far, ao=False):
    for m, d in zip(models[1:], far):
        models[0].lod(m, d)
    models[0].save(ao=ao, lods=False)


def level_name(name, lv):
    return name if lv == 0 else f"{name}.{lv}"


def tree(name, seed, tall=6.0, lean=0.2, spread=1.0, tips=(ICE, AQUA)):
    """a tree of clear branches that ends in needles of light"""
    rng = np.random.default_rng(seed)
    t = np.linspace(0, 1, 9)
    bend = lean * tall * (t ** 1.4) + 0.05 * tall * np.sin(t * 6 + seed) * t
    turn = rng.uniform(0, 6.28)
    trunk = np.column_stack([np.cos(turn) * bend, -0.4 + (tall * 0.62 + 0.4) * t, np.sin(turn) * bend])
    top = trunk[-1]
    pads = [(top + [0, tall * 0.20, 0], (tall * 0.20 * spread, tall * 0.17, tall * 0.20 * spread))]
    for i in range(6):
        a = turn + i * 2.4 + rng.uniform(-0.3, 0.3)
        q = rng.uniform(0.0, 1.0)
        reach = tall * spread * (0.20 + 0.16 * q)
        size = tall * (0.15 - 0.03 * q) * rng.uniform(0.9, 1.15)
        pads.append((top + [np.cos(a) * reach, tall * (0.12 - 0.20 * q), np.sin(a) * reach], (size * 1.15, size * 0.62, size * 1.05)))
    T = Tree(trunk, pads, food=13, first=5, step=0.24, kill=0.40, tip=0.011, pipe=2.25, seed=seed, max_nodes=2600)
    twigs = np.where(T.r < 0.03)[0]
    models = []
    for lv, (count, fat, sides) in enumerate([(1500, 1.0, 3), (520, 1.5, 3), (130, 2.6, 3)]):
        m = Model(level_name(name, lv))
        T.wood(m, ICE, thinnest=(0, 0.016, 0.04)[lv], sides=(0.55, 0.4, 0.3)[lv], skip=(2, 3, 4)[lv], rough=0.3, flare=1.1, height=tall)
        # the trunk holds its light low down, near the root, and thins to nothing before the twigs
        m.bins["crystal"] = [(p, np.asarray(ICE) * (0.62 + 0.38 * np.clip(p.pos[:, 1:2] / tall, 0, 1)),
                              np.column_stack([np.zeros(p.count), 0.16 + 0.42 * np.exp(-np.maximum(p.pos[:, 1], 0) / tall * 5), 0.25 * np.clip(p.pos[:, 1] / tall, 0, 1), np.zeros(p.count)]), s)
                             for p, _, _, s in m.bins.pop("bark")]
        g = np.random.default_rng(seed)
        k = g.choice(twigs, count)
        at = T.P[k] + g.normal(0, 0.05, (count, 3))
        _, q, out = T.pad_of(at)
        way = norm(out * 0.9 + [0, 0.15, 0] + g.normal(0, 0.42, (count, 3)))
        big = g.uniform(0, 1, count) ** 2
        long = (0.13 + 0.42 * big) * fat * tall / 6
        part, along, which = shards(at, way, long, long * g.uniform(0.045, 0.085, count) * (1, 1.25, 1.7)[lv], seed + 7, sides)
        mix = np.clip(g.uniform(0, 1, count) * 0.7 + 0.3 * (q[:, 1] * 0.5 + 0.5), 0, 1)[which][:, None]
        col = tips[0] + (tips[1] - tips[0]) * mix
        m.add(part, "crystal", col, glow=0.30 + 0.62 * along, sway=np.clip(part.pos[:, 1] / tall, 0, 1) * 0.45, phase=g.uniform(0, 1, count)[which],
              shade=np.clip(0.72 + 0.3 * q[:, 1], 0.5, 1)[which])
        models.append(m)
    models[0].solid_cylinder((0, 0, 0), 0.22 * tall / 6, tall * 0.5)
    save(models, (38, 120))


def reed(name, seed, stems=15):
    """thin stems, each with a point of light at its head"""
    rng = np.random.default_rng(seed)
    base = rng.normal(0, 0.24, (stems, 2))
    tall = rng.uniform(0.75, 1.55, stems)
    lean = rng.normal(0, 0.13, (stems, 2)) + base * 0.35
    models = []
    for lv in range(3):
        m = Model(level_name(name, lv))
        for i in range(0, stems, (1, 1, 3)[lv]):
            t = np.linspace(0, 1, (6, 4, 3)[lv])
            P = np.column_stack([base[i, 0] + lean[i, 0] * tall[i] * t ** 2, -0.35 + (tall[i] + 0.35) * t, base[i, 1] + lean[i, 1] * tall[i] * t ** 2])
            p = tube(P, lambda u: (0.0085 - 0.005 * u) * (1, 1.4, 2.2)[lv], 3, caps=False)
            h = np.clip(p.pos[:, 1] / 1.5, 0, 1)
            m.add(p, "crystal", hexcol(0x6E9A96) * 0.55, wear=0.55, glow=0.05 + 0.25 * h ** 3, sway=h, phase=i / stems)
            head = icosphere(1 if lv == 0 else 0)
            r = rng.uniform(0.020, 0.034) * (1, 1.25, 1.7)[lv]
            head.pos = head.pos * [r, r * 1.7, r] + P[-1] + [0, r * 1.2, 0]
            m.add(head, "crystal", HONEY if i % 4 else ICE, wear=1.0, glow=1.0, sway=min(tall[i] / 1.5, 1), phase=i / stems)
        models.append(m)
    save(models, (16, 48))


def flower(name, seed, heads=7, tint=ICE):
    """salt flowers: a cup of thin crystals on a crust, a few to a cushion"""
    rng = np.random.default_rng(seed)
    where = [(rng.normal(0, 0.17), rng.normal(0, 0.17), rng.uniform(0.5, 1.15)) for _ in range(heads)]
    models = []
    for lv in range(3):
        m = Model(level_name(name, lv))
        g = np.random.default_rng(seed + 1)
        for x, z, s in where[:: (1, 1, 2)[lv]]:
            up = norm([x * 1.4, 1, z * 1.4])
            for ring, (n, open_, size) in enumerate([((11, 7, 4)[lv], 0.95, 0.105), ((7, 4, 0)[lv], 0.45, 0.085)]):
                if n == 0:
                    continue
                a = np.arange(n) * 2 * np.pi / n + ring * 0.3 + g.uniform(-0.15, 0.15, n)
                way = np.column_stack([np.cos(a) * open_, np.full(n, 0.75), np.sin(a) * open_]) + up * 0.35
                long = size * s * g.uniform(0.8, 1.2, n) * (1, 1.1, 1.5)[lv]
                part, along, which = shards(np.tile([x, 0.012, z], (n, 1)), way, long, long * (0.17, 0.22, 0.34)[lv], seed + 3, (4, 3, 3)[lv])
                m.add(part, "crystal", SALT + (tint - SALT) * along[:, None], wear=0.75 - 0.45 * along, glow=0.10 + 0.34 * (1 - along) * (ring == 1) + 0.12 * along, phase=g.uniform(0, 1))
        models.append(m)
    save(models, (14, 42))


def salt(name, seed, blocks=9):
    """halite: cubes grown through each other"""
    rng = np.random.default_rng(seed)
    parts = []
    lean = rot(norm(rng.normal(size=3)), 0.35)
    for i in range(blocks):
        s = 0.62 * (0.80 ** i) * rng.uniform(0.85, 1.15)
        at = np.array([rng.normal(0, 0.34), s * 0.28 + abs(rng.normal(0, 0.16)), rng.normal(0, 0.34)]) * (0.3 if i == 0 else 1)
        m = lean @ rot((0, 1, 0), rng.normal(0, 0.10) + (0.785 if i % 4 == 3 else 0)) @ rot((1, 0, 0), rng.normal(0, 0.07))
        parts.append((s, at, m, rng.uniform(0, 1)))
    models = []
    for lv in range(3):
        mdl = Model(level_name(name, lv))
        for s, at, r, ph in parts[: (99, 5, 3)[lv]]:
            b = box(s, s * 0.94, s, r=s * 0.045 if lv == 0 else 0.0)
            # hopper faces: each face sinks in a step, the way salt grows fastest at its edges
            mdl.add(b.turn(r).at(at), "crystal", SALT * (0.86 + 0.2 * ph), wear=0.72, glow=0.05, phase=ph)
            if lv == 0 and s > 0.3:
                for ax, sg in ((0, 1), (0, -1), (2, 1), (2, -1), (1, 1)):
                    q = box(s * 0.62, s * 0.05, s * 0.62, r=s * 0.02)
                    q = q.rot_z(-np.pi / 2 * sg) if ax == 0 else q.rot_x(np.pi / 2 * sg) if ax == 2 else q
                    off = np.zeros(3)
                    off[ax] = sg * s * (0.47 if ax == 1 else 0.5)
                    mdl.add(q.at(off).turn(r).at(at), "crystal", SALT * 0.98, wear=0.5, glow=0.07, phase=ph)
        models.append(mdl)
    pts = np.concatenate([(np.array([[x, y, z] for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]) * s * 0.5) @ r.T + at for s, at, r, _ in parts[:4]])
    models[0].solid_hull(pts)
    save(models, (24, 80), ao=True)


def spire(name, seed, tall=4.0, wide=0.8):
    """a pinnacle of flowstone: drops upon drops, a skirt of small terraces"""
    rng = np.random.default_rng(seed)
    models = []
    n = 26
    y = np.linspace(-0.4, tall, n)
    u = np.clip(y / tall, 0, 1)
    r = wide * ((1 - u) ** 0.8 * 0.62 + 0.42 * np.exp(-u * 9) + 0.05) * (1 + 0.16 * np.sin(u * 17 + seed) * (1 - u) + 0.10 * np.sin(u * 41 + seed * 2))
    lean = np.column_stack([0.10 * tall * u ** 2 * np.cos(seed), 0.10 * tall * u ** 2 * np.sin(seed)])
    for lv, seg in enumerate((22, 12, 6)):
        k = slice(None, None, (1, 2, 4)[lv])
        p = lathe([(0, y[0])] + [(a, b) for a, b in zip(r[k], y[k])] + [(0, tall + 0.05)], seg, crease=3)
        a = np.arctan2(p.pos[:, 2], p.pos[:, 0])
        hang = np.array([fbm(np.cos(q) * 2.6 + seed, np.sin(q) * 2.6 + h * 0.18, 3, seed) for q, h in zip(a, p.pos[:, 1])])
        p.pos[:, [0, 2]] *= (1 + 0.34 * hang)[:, None]
        p.pos[:, 0] += np.interp(p.pos[:, 1], y, lean[:, 0])
        p.pos[:, 2] += np.interp(p.pos[:, 1], y, lean[:, 1])
        p = smooth_normals(p)
        m = Model(level_name(name, lv))
        m.add(p, "crystal", lambda q: SALT * (0.80 + 0.22 * np.clip(q[:, 1:2] / tall, 0, 1)), wear=1.0, glow=0.0)
        models.append(m)
    models[0].solid_cylinder((0, 0, 0), wide * 0.55, tall * 0.8)
    save(models, (45, 150), ao=True)


def needle(name, seed, tall, wide, shelves=()):
    """a spire that has been growing for much longer: the same drops upon drops, a flat top to stand on, and shelves to rest on on the way.
    tall, wide: metres. shelves: (height, how broad)"""
    rows = max(int(tall * 1.6), 22)
    y = np.linspace(-1.6, tall, rows)
    for at, _ in shelves:
        y = np.sort(np.append(y[np.abs(y - at) > 0.35], [at - 0.45, at, at + 0.06]))
    u = np.clip(y / tall, 0, 1)
    r = 1.75 + (wide - 1.75) * (1 - u) ** 1.25 + wide * 0.45 * np.exp(-np.maximum(y, 0) / 1.6)
    r *= 1 + 0.05 * np.sin(y * 1.9 + seed) + 0.03 * np.sin(y * 4.7 + seed * 2)
    for at, broad in shelves:
        r += broad * (y <= at) * np.exp(-np.maximum(at - y, 0) / 5.0)
    r[-1] *= 0.93
    models = []
    for lv, seg in enumerate((44, 22, 11)):
        k = np.arange(len(y))[::(1, 1, 3)[lv]]
        k = np.union1d(k, [len(y) - 1])
        p = lathe([(0, y[0])] + [(a, b) for a, b in zip(r[k], y[k])] + [(0, tall + 0.10)], seg, crease=3)
        a = np.arctan2(p.pos[:, 2], p.pos[:, 0])
        hang = np.array([fbm(np.cos(q) * 2.2 + seed, np.sin(q) * 2.2 + h * 0.05, 3, seed) + 0.35 * fbm(np.cos(q) * 7 + seed, np.sin(q) * 7 + h * 0.10, 2, seed + 5) for q, h in zip(a, p.pos[:, 1])])
        v = np.clip(p.pos[:, 1] / tall, 0, 1)
        p.pos[:, [0, 2]] *= (1 + (0.62 - 0.34 * v) * hang)[:, None]
        p.pos[:, 1] += np.minimum(4 * v * (1 - v), 1) * 0.11 * tall * np.array([fbm(np.cos(q) * 0.9 + seed * 3, np.sin(q) * 0.9, 2, seed + 9) for q in a])       # no shelf is level all around
        p.pos[:, 0] += 0.05 * tall * (v ** 2 - v) * np.cos(seed)
        p.pos[:, 2] += 0.05 * tall * (v ** 2 - v) * np.sin(seed)
        p = smooth_normals(p)
        m = Model(level_name(name, lv))
        m.add(p, "crystal", lambda q: SALT * (0.74 + 0.26 * np.clip(q[:, 1:2] / tall, 0, 1)), wear=1.0, glow=0.0)
        models.append(m)
    models[0].solid_mesh()
    save(models, (90, 260), ao=True)


def lantern(name="candlestar_lantern"):
    """a square paper lantern on a little raft, let go on the water. The waterline is at y 0"""
    rng = np.random.default_rng(4)
    models = []
    for lv in range(2):
        m = Model(level_name(name, lv))
        m.add(box(0.46, 0.05, 0.46, r=0.008 if lv == 0 else 0).move(0, 0.02, 0), "wood", C.beech)
        w, h = 0.155, 0.40
        for i in range(4):
            sheet = patch(5 if lv == 0 else 1, 5 if lv == 0 else 1, lambda u, v: ((u - 0.5) * 2 * w, 0.05 + v * h, w - 0.012 * np.sin(np.pi * u) * np.sin(np.pi * v)))
            m.add(sheet.rot_y(i * np.pi / 2), "paper", hexcol(0xF0DFC0), glow=lambda q: 0.55 + 0.45 * np.exp(-((q[:, 1] - 0.2) / 0.14) ** 2), phase=i * 0.2)
            a = i * np.pi / 2 + np.pi / 4
            c = np.array([np.cos(a), 0, np.sin(a)]) * w * np.sqrt(2)
            m.add(rod(c + [0, 0.03, 0], c + [0, h + 0.09, 0], 0.011, 5 if lv == 0 else 3), "wood", C.dark_wood)
            if lv == 0:
                for y in (0.06, 0.05 + h):
                    m.add(box(w * 2, 0.018, 0.018).move(0, y, w).rot_y(i * np.pi / 2), "wood", C.dark_wood)
        models.append(m)
    models[0].lamp("lamp", (0, 0.32, 0), color=(1.0, 0.60, 0.28), energy=0.9, reach=5.0)
    models[0].solid_box((0, 0.2, 0), (0.46, 0.42, 0.46))
    save(models, (40,), ao=True)


def wick(name="candlestar_wick"):
    """burnt fibres that curl up from the rim of the wick-stone; the south side is left open. Origin: middle of the flat top"""
    rng = np.random.default_rng(12)
    models = []
    horns = [(204, 18.0, 1.75), (240, 9.5, 1.15), (268, 14.0, 1.5), (304, 7.0, 1.0), (338, 11.5, 1.35), (166, 6.0, 1.0)]      # degrees round (270 is north), height, thickness
    wob = rng.uniform(0, 6.28, len(horns))
    for lv in range(3):
        m = Model(level_name(name, lv))
        for i, (deg, tall, thick) in enumerate(horns):
            a = np.radians(deg)
            u = np.linspace(0, 1, (26, 14, 7)[lv])
            out = 9.0 + 0.9 * np.sin(u * 2.2) - 4.2 * u ** 3 * tall / 13
            turn = a + 0.34 * u ** 1.5 + 0.05 * np.sin(u * 7 + wob[i])
            P = np.column_stack([np.cos(turn) * out, -9 + (tall + 9) * (u - 0.10 * u ** 4), np.sin(turn) * out])
            for s in range(3):                                       # three threads twisted into each
                b = u * 9 + s * 2.09 + wob[i]
                k = thick * 0.42 * (1 - 0.75 * u)
                Q = P + np.column_stack([np.cos(b) * k, 0 * b, np.sin(b) * k])
                p = tube(Q, thick * 0.62 * (1 - 0.86 * u ** 1.4), (8, 6, 3)[lv])
                m.add(p, "bark", hexcol(0x26262A) * 0.9)
                if lv < 2 and s == 0:
                    tip = icosphere(1)
                    tip.pos = tip.pos * [0.10, 0.22, 0.10] * thick + Q[-1]
                    m.add(tip, "glow", C.lamp, glow=0.9)
        models.append(m)
    for deg, tall, thick in horns:
        a = np.radians(deg)
        models[0].solid_cylinder((np.cos(a) * 8.9, -1, np.sin(a) * 8.9), thick * 0.8, min(tall, 5.0))
    save(models, (90, 260), ao=True)


ALL = {
    "wick": wick,
    "tree": lambda: [tree("candlestar_crystal_0", 61, 6.4, 0.10, 1.0, (ICE, AQUA)), tree("candlestar_crystal_1", 62, 5.0, 0.26, 1.15, (ICE, LILAC)),
                     tree("candlestar_crystal_2", 63, 7.4, 0.05, 0.85, (AQUA, LILAC)), tree("candlestar_crystal_3", 64, 4.2, 0.34, 1.2, (HONEY, ICE))],
    "reed": lambda: [reed(f"candlestar_reed_{i}", 71 + i, (15, 11, 19)[i]) for i in range(3)],
    "flower": lambda: [flower("candlestar_flower_0", 81, 7, ICE), flower("candlestar_flower_1", 82, 5, LILAC), flower("candlestar_flower_2", 83, 9, hexcol(0xEFE6BE))],
    "salt": lambda: [salt(f"candlestar_salt_{i}", 91 + i, (9, 6, 12, 7)[i]) for i in range(4)],
    "spire": lambda: [spire(f"candlestar_spire_{i}", 95 + i, (4.2, 2.6, 6.0, 3.2)[i], (0.8, 0.7, 1.0, 0.95)[i]) for i in range(4)],
    "needle": lambda: [needle("candlestar_needle_0", 201, 11.0, 4.2), needle("candlestar_needle_1", 202, 18.0, 5.0, [(9.5, 1.5)]),
                       needle("candlestar_needle_2", 203, 25.0, 5.6, [(10.0, 1.3), (18.0, 1.4)]), needle("candlestar_needle_3", 206, 41.0, 6.8, [(17.0, 1.5), (31.0, 1.5)])],
    "lantern": lantern,
}

if __name__ == "__main__":
    for k in sys.argv[1:] or ALL:
        ALL[k]()
