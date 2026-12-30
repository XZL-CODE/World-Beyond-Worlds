"""What grows in Celadon Valley, and its standing stones. Built with the helpers of trees.py and rocks.py.

    python3 celadon_plants.py            bake them all
    python3 celadon_plants.py bamboo     only some

Greens lean to blue and grey, like the glaze. Everything that moves is one surface of leaf, so a grove is cheap to draw."""
import sys

import numpy as np
from scipy.spatial import ConvexHull

from kit import C, Model, Part, V, box, extrude, hexcol, icosphere, lathe, norm, smooth_normals, tube
from noise import fbm, gnoise
from rocks import n3
from trees import BLADE, OVAL, PETAL, Tree, finish, leaves, over_pads, pine, tufts

SPRIG = [(0, 0), (-0.34, 0.42), (0, 1.0), (0.34, 0.42)]
LANCE = [(0, 0), (-0.15, 0.32), (0, 1.0), (0.15, 0.32)]
SPIKE = [(0, 0), (-0.20, 0.38), (0.04, 1.0)]              # a spray of leaves from far away: one triangle, that ends in a point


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
    for lv, (count, fat, sides, cuts) in enumerate([(210, 0.82, 5, 10), (56, 1.6, 3, 5), (80, 2.3, 3, 3), (24, 3.6, 3, 2)]):
        m, r = level(name, lv), np.random.default_rng(seed + 1)
        for P, h, lean, tone in lines:
            if sides:
                k = np.linspace(0, 39, cuts).astype(int)
                R = 0.052 * (h / tall) * (1 - 0.72 * k / 39) * (1, 1.2, 1.7, 2.6)[lv]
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
            part, along, which = leaves(at, size, norm(out * 0.7 + [0, 0.8, 0]), LANCE if lv == 0 else BLADE if lv == 1 else SPIKE, seed + 5, 0.5)
            part.pos[:, 1] -= along * size[which] * 0.35
            part.nrm = norm(part.nrm * 0.4 + out[which] * 0.5 + [0, 0.55, 0])
            tone2 = r.uniform(0.7, 1.2, count)[which]
            m.add(part, "leaf", mixed(dark, light, 0.35 + 0.5 * along) * tone2[:, None], wear=along, glow=0.6, sway=1.0, phase=r.uniform(0, 1, count)[which],
                  shade=np.clip(0.42 + 0.66 * q + 0.18 * reach, 0, 1)[which])
        models.append(m)
    finish(models, (0, 17, 48, 130))


def boughs(pads, seed, fine=1.0, low=-0.45):
    """breaks each cushion of a crown into many small ones that overlap like clouds: every one catches light and shades the next"""
    g = np.random.default_rng(seed + 400)
    out = []
    for c, r in pads:
        n = max(5, int(7.5 * fine * (r[0] * r[2]) ** 0.5 + 5))
        k = np.arange(n) + 0.5
        y = 1 - k / n * (1 - low)
        a = k * 2.39996 + g.uniform(0, 6.28)
        d = np.column_stack([np.cos(a) * np.sqrt(1 - y * y), y, np.sin(a) * np.sqrt(1 - y * y)])
        s = (r[0] * r[1] * r[2]) ** (1 / 3) * g.uniform(0.40, 0.62, n) / fine**0.5
        for q, w in zip(d, s):
            out.append((c + q * r * g.uniform(0.62, 0.86), V(w * 1.12, w * 0.74, w * 1.12)))
    return out


def shingles(c, w, detail, r, big=1.0):
    """a bough's own coat: a ball whose every face is a leaf by itself, tilted a little and overlapping the next"""
    ball = icosphere(detail)
    f = ball.pos[ball.idx]
    mid = f.mean(1)
    n = len(f)
    d = norm(mid)
    tip = r.integers(0, 3, n)
    f = mid[:, None] + (f - mid[:, None]) * r.uniform(1.25, 1.75, (n, 1, 1)) * big
    f[np.arange(n), tip] += (f[np.arange(n), tip] - mid) * 0.35 * min(big, 1) ** 4 + r.normal(0, 0.05, (n, 3))
    f += d[:, None] * (r.normal(0, 0.11, (n, 3, 1)) + r.normal(0, 0.05, (n, 1, 1)))
    along = np.zeros((n, 3))
    along[np.arange(n), tip] = 1.0
    return c + f * w, c + mid * w, d, along


def clothe(m, T, small, count, size, shape, dark, light, seed, lv, tilt=0.5, flower=None, share=0.0, loose=0.16, heart=0.84, sway=0.8, close=1.0):
    """leaves all over a crown: every bough has a closed coat of them, loose ones over it make the edge airy"""
    r = np.random.default_rng(seed)
    a, b = hexcol(dark), hexcol(light)
    lo, hi = min(c[1] - q[1] for c, q in small), max(c[1] + q[1] for c, q in small)
    mid = np.mean([c for c, _ in small], 0) * [1, 0, 1]

    def lit(p, up):                            # light falls from above: on the crown as a whole, and on each bough
        return np.clip(0.16 + 0.40 * (p[:, 1] - lo) / (hi - lo) + 0.42 * up, 0, 1)

    def facing(p, d):
        # the light that falls through a crown keeps its underside from going black: nothing faces straight down
        q = d * 0.85 + norm((p - mid) * [1, 0.35, 1]) * 0.25 + [0, 0.42, 0]
        return norm(np.column_stack([q[:, 0], np.maximum(q[:, 1], -0.10), q[:, 2]]))

    def depth(p):                              # how far inside the neighbours: below 1 it is buried, just above it lies in a fold
        q = np.sort(np.stack([(((p - c) / w) ** 2).sum(1) for c, w in small]), 0)
        return q[0], np.clip((q[min(1, len(small) - 1)] - 0.7) / 1.3, 0, 1)

    def put(part, p, d, t, fold, along, which, tone, share):
        part.nrm = norm(part.nrm * 0.34 + facing(p, d)[which] * 0.8)
        col = mixed(a, b, np.clip(t[which] * 0.82 + 0.20 * along - 0.02, 0, 1)) * tone[which][:, None]
        if flower is not None:
            bloom = (r.uniform(0, 1, len(p)) < share)[which]
            col = np.where(bloom[:, None], hexcol(flower) * (0.70 + 0.22 * along + 0.18 * t[which])[:, None] * tone[which][:, None] ** 0.5, col)
        shade = np.clip((0.70 + 0.38 * t) * (0.70 + 0.30 * fold), 0, 1)
        m.add(part, "leaf", col, wear=along, glow=0.9, sway=sway, phase=r.uniform(0, 1, len(p))[which], shade=shade[which])

    # the coat
    coats = [shingles(c, w * heart * (1, 1, 1.08, 1.22)[lv], (2, 1, 0, 0)[lv] + (close < 1 and lv < 2), r, (1, 1, 1.2, 0.85)[lv] * close) for c, w in (small if lv < 3 else T.pads)]
    f, p, d, along = [np.concatenate(q) for q in zip(*coats)]
    near, fold = depth(p)
    keep = near > (0.62, 0.62, 0.66, 0.36)[lv] * heart**2
    keep &= r.uniform(0, 1, len(p)) < (0.74, 0.84, 0.74, 1.0)[lv]         # they overlap: some may be missing
    f, p, d, along, fold = f[keep], p[keep], d[keep], along[keep], fold[keep]
    n = len(f)
    flat = norm(np.cross(f[:, 1] - f[:, 0], f[:, 2] - f[:, 0]))
    flat *= np.sign((flat * d).sum(1))[:, None]
    part = Part(f.reshape(-1, 3), np.repeat(flat, 3, 0), np.tile([[0, 0], [1, 0], [0.5, 1]], (n, 1)), np.arange(n * 3).reshape(-1, 3))
    put(part, p, d, lit(p, d[:, 1]) * 0.9, fold, along.ravel(), np.repeat(np.arange(n), 3), r.uniform(0.80, 1.14, n), share * (share > 0.5))

    # the loose leaves
    at, d, q = over_pads(small, int(count * 1.6), r, low=-0.8, lump=0.2, seed=seed)
    near, fold = depth(at)
    keep = np.where(near > 0.55)[0][:count]
    at, d, q, fold = at[keep], d[keep], q[keep], fold[keep]
    n = len(at)
    stray = r.uniform(0, 1, n) < loose
    at = at + d * (stray * r.uniform(0.02, 0.24, n))[:, None]
    big = r.uniform(*size, n) * np.where(stray, 0.8, 1.0)
    part, along, which = leaves(at, big, norm(d * 0.8 + [0, 0.55, 0]), shape, seed + 1, tilt)
    put(part, at, d, lit(at, q[:, 1]), fold, along, which, r.uniform(0.84, 1.18, n), share)


def crowned(name, seed, trunk, pads, dark, light, counts=(2400, 700, 120, 34), leaf=(0.13, 0.2), flower=None, share=0.12, bark=C.bark, thick=0.012, food=16, tilt=0.5, fine=1.0, loose=0.16, heart=0.84):
    """a round-headed tree: clouds of leaves on a grown frame"""
    T = Tree(trunk, pads, food=food, first=3, step=0.24, kill=0.4, tip=thick, seed=seed)
    high = max(c[1] + q[1] for c, q in T.pads)
    small = boughs(T.pads, seed, fine)
    models = []
    for lv, count in enumerate(counts):
        m = level(name, lv)
        if lv < 3:
            T.wood(m, bark, thinnest=(0.013, 0.03, 0.06)[lv], sides=(0.8, 0.5, 0.36)[lv], skip=(1, 2, 4)[lv], height=high)
        clothe(m, T, small, count, np.array(leaf) * (1.0, 1.85, 3.6, 4.2)[lv], OVAL if lv < 2 else SPRIG, dark, light, seed, lv, tilt, flower, share, loose, heart)
        models.append(m)
    finish(models, (0, 26, 75, 165)[:len(models)])


def camphor(name, seed, h, dark, light):
    """an old broad tree: a thick bole that parts low, arms that carry a wide, many-storeyed dome"""
    g = np.random.default_rng(seed)
    trunk = [(0, -0.6, 0), (0.04, h * 0.10, 0), (0.12, h * 0.22, 0.05), (0.1, h * 0.36, -0.05)]
    pads = [((0.1, h * 0.80, 0), (h * 0.34, h * 0.20, h * 0.32))]
    for i in range(6):
        a, d = i * 1.05 + g.uniform(-0.25, 0.25), h * g.uniform(0.30, 0.42)
        s = h * g.uniform(0.20, 0.27)
        pads.append(((np.cos(a) * d, h * g.uniform(0.50, 0.68), np.sin(a) * d), (s, s * 0.62, s)))
    crowned(name, seed, trunk, pads, dark, light, counts=(2800, 850, 140, 34), leaf=(0.17, 0.26), food=7, thick=0.017)


def tiered(name, seed, h, dark, light):
    """a slim tree that grows in storeys, each a flat cloud to one side, with sky between them"""
    g = np.random.default_rng(seed)
    t = np.linspace(0, 1, 9)
    wave = 0.35 * np.sin(t * 5 + seed)
    trunk = np.column_stack([wave * t, -0.6 + (h * 0.86 + 0.6) * t, 0.3 * np.sin(t * 3.4) * t])
    pads = []
    for i, q in enumerate((0.46, 0.60, 0.74, 0.86, 0.97)):
        a, s = i * 2.5 + g.uniform(-0.3, 0.3), h * (0.31 - 0.16 * q) * g.uniform(0.92, 1.1)
        d = s * 0.85 * (q < 0.95)
        pads.append(((np.interp(q, t, trunk[:, 0]) + np.cos(a) * d, h * q, np.sin(a) * d), (s * 1.25, s * 0.52, s * 1.1)))
    crowned(name, seed, trunk, pads, dark, light, leaf=(0.15, 0.23), food=12)


def leaning(name, seed, h, dark, light):
    """a tree of the cliff tops: the wind has combed its head to one side"""
    g = np.random.default_rng(seed)
    trunk = [(0, -0.6, 0), (0.12, h * 0.12, 0), (0.42, h * 0.28, 0.05), (0.62, h * 0.44, 0), (1.0, h * 0.56, -0.05)]
    pads = [((h * 0.16, h * 0.80, 0), (h * 0.27, h * 0.17, h * 0.25)), ((h * 0.44, h * 0.70, h * 0.10), (h * 0.27, h * 0.14, h * 0.22)),
            ((h * 0.40, h * 0.60, -h * 0.20), (h * 0.21, h * 0.11, h * 0.18)), ((-h * 0.12, h * 0.62, h * 0.12), (h * 0.18, h * 0.11, h * 0.17)),
            ((h * 0.68, h * 0.60, -h * 0.02), (h * 0.18, h * 0.09, h * 0.15))]
    pads = [(V(*c) + g.normal(0, h * 0.015, 3), q) for c, q in pads]
    crowned(name, seed, trunk, pads, dark, light, counts=(2200, 650, 110, 34), leaf=(0.16, 0.24), food=12)


def willow(name, seed, h=7.5):
    """a soft head of leaves from which strands hang almost to the water"""
    shades = 0x52704E, 0xB4C48C
    dark, light = map(hexcol, shades)
    g = np.random.default_rng(seed)
    lean = g.uniform(0.7, 1.4)
    trunk = [(0, -0.6, 0), (0.06 * lean, 0.5, 0), (0.25 * lean, h * 0.2, 0.1), (0.62 * lean, h * 0.34, 0.05), (0.9 * lean, h * 0.48, -0.1)]
    pads = [((0.9 * lean, h * 0.90, 0), (1.5, 0.75, 1.4)), ((2.4 * lean, h * 0.80, 0.5), (1.35, 0.7, 1.2)), ((-0.9, h * 0.78, -0.4), (1.35, 0.7, 1.2)),
            ((0.5, h * 0.76, 1.9), (1.3, 0.65, 1.15)), ((0.9, h * 0.74, -1.9), (1.3, 0.65, 1.15))]
    T = Tree(trunk, pads, food=13, first=3, step=0.26, kill=0.42, tip=0.010, seed=seed)
    small = boughs(T.pads, seed, 1.0, low=-0.2)
    # curtains: strands that start on the brow of the boughs, in locks, some long and some short
    locks = 46
    root, away, _ = over_pads(T.pads, locks, g, low=-0.25, seed=seed)
    away = norm((root - [0.7 * lean, 0, 0]) * [1, 0, 1])
    each_lock = 5
    strands = locks * each_lock
    top = np.repeat(root, each_lock, 0) + g.normal(0, 0.20, (strands, 3)) * [1, 0.5, 1]
    away = norm(np.repeat(away, each_lock, 0) + g.normal(0, 0.18, (strands, 3)) * [1, 0, 1])
    drop = np.minimum(top[:, 1] - g.uniform(0.6, 1.6, strands), np.repeat(g.uniform(1.8, 5.6, locks), each_lock) * g.uniform(0.75, 1.1, strands))
    order = np.random.default_rng(seed + 9).permutation(strands)
    models = []
    for lv, (count, each, fat, use) in enumerate([(1500, 19, 1.0, 1.0), (560, 8, 1.8, 0.72), (130, 4, 3.6, 0.42), (30, 2, 6.4, 0.24)]):
        m, r = level(name, lv), np.random.default_rng(seed + 3)
        if lv < 3:
            T.wood(m, hexcol(0x57524A), thinnest=(0.012, 0.03, 0.06)[lv], sides=(0.9, 0.5, 0.36)[lv], skip=(1, 2, 4)[lv], height=h)
        clothe(m, T, small, count, np.array((0.20, 0.32)) * (1, 1.6, 2.7, 4.6)[lv], BLADE if lv == 0 else LANCE if lv == 1 else SPRIG, *shades, seed, lv, 0.7, loose=0.35, heart=0.74)
        pick = order[: int(strands * use)]
        n = len(pick)
        t = np.tile((np.arange(each) + 0.3) / each, n)
        which = np.repeat(pick, each)
        at = top[which] + away[which] * (0.62 * np.sin(np.minimum(t * 2.6, 1.57)))[:, None] - np.array([0, 1, 0]) * (drop[which] * t**1.15)[:, None]
        at += r.normal(0, 0.03 * fat, at.shape)
        size = r.uniform(0.26, 0.38, len(at)) * fat * (1.12 - 0.45 * t)
        w = norm(np.cross(away[which] + r.normal(0, 0.5, at.shape), [0, 1, 0])) * (size * (0.13, 0.14, 0.12, 0.13)[lv])[:, None]
        down = norm(np.array([0, -1, 0]) + r.normal(0, (0.26, 0.2, 0.08, 0.05)[lv], at.shape))
        tip = at + down * size[:, None]
        belly = at + down * size[:, None] * 0.4
        k = len(at)
        pos = np.stack([at, belly - w, tip, belly + w], 1).reshape(-1, 3)
        idx = (np.array([(0, 1, 2), (0, 2, 3)])[None] + np.arange(k)[:, None, None] * 4).reshape(-1, 3)
        along = np.tile([0, 0.4, 1.0, 0.4], k)
        out = norm(away[which] + [0, 0.55, 0])
        part = Part(pos, np.repeat(out, 4, 0), np.tile(BLADE, (k, 1)), idx)
        tt = np.repeat(t, 4)
        col = mixed(dark, light, 0.40 + 0.30 * tt + 0.2 * along) * np.repeat(r.uniform(0.82, 1.12, k), 4)[:, None]
        m.add(part, "leaf", col, wear=along, glow=0.7, sway=np.clip(0.4 + 1.1 * tt, 0, 1), phase=np.repeat((which % 17) / 17, 4), shade=np.clip(0.70 + 0.35 * tt, 0, 1))
        models.append(m)
    finish(models, (0, 28, 80, 180))


def shrub(name, seed, dark, light, flower=None, r=0.85):
    """an evergreen thicket for level ground: a few unequal heaps that sit on the grass"""
    g = np.random.default_rng(seed)
    pads = [((0, 0.42 * r, 0), (r * 0.8, 0.58 * r, r * 0.75))]
    for i in range(3):
        a, d, s = i * 2.2 + g.uniform(-0.4, 0.4), g.uniform(0.6, 1.0) * r, g.uniform(0.38, 0.62) * r
        pads.append(((np.cos(a) * d, s * 0.45, np.sin(a) * d), (s, s * 0.75, s)))
    sprigs(name, seed, pads, dark, light, (600, 200, 60), flower)


def hanging(name, seed, dark, light, long=1.6):
    """a bush for cliffs: rooted in a crack at the origin, it leans out to -z and lets its branches hang"""
    g = np.random.default_rng(seed)
    pads = [((0, 0.10, -0.30), (0.62, 0.42, 0.42))]
    for i in range(6):
        side, q = g.uniform(-0.75, 0.75), g.uniform(0.15, 1.0)
        s = (0.46 - 0.22 * q) * g.uniform(0.85, 1.2)
        pads.append(((side * (1 - 0.35 * q), 0.12 - long * q, -0.42 - 0.20 * np.sin(q * 2.6)), (s * 0.95, s * 1.25, s * 0.72)))
    sprigs(name, seed, pads, dark, light, (500, 160, 50))


def sprigs(name, seed, pads, dark, light, counts, flower=None, size=(0.09, 0.15), far=(0, 22, 70), clipped=False, box=None, plain=None):
    """leaves without a trunk, three levels of detail. clipped: smooth heaps, not broken into boughs; box: what one bumps into.
    plain: fewer pads for the last level"""
    class Bush:
        pass
    T = Bush()
    T.pads = [(V(*c), V(*q)) for c, q in pads]
    small = T.pads if clipped else boughs(T.pads, seed, 0.7, low=-0.3)
    models = []
    for lv, count in enumerate(counts):
        m = level(name, lv)
        if plain and lv == 2:
            T.pads = small = [(V(*c), V(*q)) for c, q in plain]
        clothe(m, T, small, count, np.array(size) * (1.0, 1.8, 3.6)[lv], OVAL if lv < 2 else SPRIG, dark, light, seed, lv + (lv == 2), 0.5, flower, 0.16 if flower else 0.0, 0.06 if clipped else 0.16, heart=0.96 if clipped else 0.84, sway=0.35, close=0.85 if clipped else 1.0)
        models.append(m)
    if box:
        models[0].solid_box((0, box[1] / 2, 0), box)
    finish(models, far)


def tea(name, seed, long=4.4):
    """a length of clipped hedge along x, as round as a loaf"""
    g = np.random.default_rng(seed)
    pads = [((x, 0.08, g.normal(0, 0.03)), (0.90, 0.80 * g.uniform(0.93, 1.06), 0.68 * g.uniform(0.95, 1.05))) for x in np.linspace(-0.5, 0.5, 5) * (long - 1.2)]
    sprigs(name, seed, pads, 0x2F5040, 0x86A874, (900, 220, 14), size=(0.07, 0.115), far=(0, 15, 48), clipped=True, box=(long, 0.7, 1.1),
           plain=[((x, 0.08, 0), (0.95, 0.80, 0.70)) for x in (-1.45, 0, 1.45)])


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


def pillar(seed, tall=2.6, waist=0.72, detail=5, squash=(1, 1, 1), hung=False):
    """a karst stack: fluted sides, a waist eaten by the water, a brow that hangs over it. About a metre in radius. One that is hung on
    a wall has no foot: it runs into the rock below like a keel"""
    p = icosphere(detail)
    u = p.pos.copy()
    y = (u[:, 1] + 1) / 2
    side = np.hypot(u[:, 0], u[:, 2])
    ang = np.arctan2(u[:, 2], u[:, 0])
    # the radius up the stack: foot, notch, belly, ledges, a round head
    prof = np.interp(y, [0, 0.10, 0.17, 0.24, 0.42, 0.6, 0.62, 0.8, 0.93, 1], [0.05, 0.42, 0.66, 0.84, 1.04, 0.98, 0.90, 0.80, 0.50, 0] if hung else [1.05, 1.0, waist, 0.98, 1.06, 0.98, 0.90, 0.80, 0.50, 0])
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
    p.pos = q * squash
    return smooth_normals(p)


def standing(name, seed, tall, waist, details, far, squash=(1, 1, 1), hung=False):
    """a rock in three levels of detail, all cut from the same noise. A slab is a flatter one, to set against a wall"""
    models = []
    for lv, detail in enumerate(details):
        m = level(name, lv)
        p = pillar(seed, tall, waist, detail, squash, hung)
        m.add(p, "rock", np.ones(3))
        if lv == 0:
            pts = p.pos[np.random.default_rng(1).choice(p.count, min(600, p.count), replace=False)]
            v = pts[ConvexHull(pts).vertices]
            m.solid_hull(v[np.linspace(0, len(v) - 1, min(40, len(v))).astype(int)])
        models.append(m)
    for m, d in zip(models[1:], far):
        models[0].lod(m, d)
    models[0].save(ao=True, rays=32, far=0.8, floor=None, lods=False)


SAND = hexcol(0xC9A67C)


def weathered_block(w, h, d, seed, cuts=(3, 2, 1)):
    """a hewn stone after a thousand years: its faces belly a little and its edges are eaten"""
    p = box(w, h, d, 0.12, div=cuts)
    k = n3(p.pos + 9.0 * seed, 0.55, seed, 2)
    out = np.abs(p.pos) / (np.array([w, h, d]) / 2)
    edge = np.clip(np.sort(out, axis=1)[:, 1:2] * 4 - 3, 0, 1)            # 1 where two faces meet
    p.pos *= 1 - edge * np.clip(0.05 + 0.16 * k[:, None], 0, 0.2)
    p.pos[:, 1] += 0.10 * n3(p.pos, 0.9, seed + 3, 2)
    return p


def colonnade():
    """for the sky: a fallen palace of sandstone, 10 m to the lintel. Few big shapes, a clear outline: columns of drums, and on
    them what is left of the beam, stone by stone"""
    m = Model("celadon_colonnade")
    r = np.random.default_rng(171)
    grain = lambda c, s: lambda q: np.asarray(c)[None, :] * (1 + 0.22 * n3(q * [0.5, 1.6, 0.5] + s, 1.0, 5) - 0.16 * np.clip(1 - q[:, 1] / 2.5, 0, 1))[:, None]
    for i, (x, h) in enumerate(((-6.6, 10), (-2.2, 10), (2.2, 10), (6.6, 6.3), (11.0, 2.4))):
        top = min(h, 8.7)
        joints = [y for y in (2.75, 4.35, 5.8, 7.3) if y < top - 0.4]
        thick = lambda y: np.interp(y, [1.1, 8.7], [0.76, 0.66])
        line = [(0.98, 0), (0.98, 0.5), (0.80, 0.8), (0.76, 1.1)]
        for y in joints:
            line += [(thick(y), y - 0.07), (thick(y) - 0.075, y), (thick(y), y + 0.07)]
        p = lathe(line + [(thick(top), top)] + ([(thick(top) * 0.5, top), (0, top)] if h < 9 else []), 13)
        a = np.arctan2(p.pos[:, 2], p.pos[:, 0])
        if h < 9:                       # broken off aslant, with a tooth or two
            far = np.hypot(p.pos[:, 0], p.pos[:, 2]) / thick(top)
            p.pos[:, 1] += (p.pos[:, 1] > h - 0.05) * far * (0.42 * np.sin(a + 2 * i) + 0.22 * np.sin(a * 3 + i) + 0.12 * np.sin(a * 5))
        m.add(p.at((x, 0, 0)), "stone", grain(SAND * r.uniform(0.88, 1.08), i))
        if h > 9:
            m.add(lathe([(0.66, 8.6), (0.80, 8.72), (0.70, 8.86), (0.80, 9.2), (1.14, 9.62)], 14).at((x, 0, 0)), "stone", SAND * 1.05)
            m.add(weathered_block(2.5, 0.42, 2.5, 20 + i, (1, 1, 1)).at((x, 9.8, 0)), "stone", SAND * 0.98)
    # each stone of the beam reaches from column to column; the outermost broke off short, and of the course above it three are left
    for i, (x0, x1, y, h, d, tilt, c) in enumerate(((-7.9, -4.45, 10.72, 1.4, 2.1, 0.0, 1.0), (-4.38, -0.55, 10.70, 1.36, 2.1, 0.0, 0.93), (0.9, 3.25, 10.62, 1.3, 2.1, -0.05, 0.95),
                                                     (-7.6, -5.75, 11.80, 0.82, 2.5, 0.0, 1.06), (-5.68, -3.9, 11.76, 0.76, 2.5, 0.015, 0.97), (-3.75, -2.5, 11.66, 0.6, 2.3, -0.06, 1.03))):
        m.add(weathered_block(x1 - x0, h, d, 30 + i).rot_z(tilt).at(((x0 + x1) / 2, y, 0)), "stone", grain(SAND * c, 10 + i))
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


GREENS = [(0x35564A, 0x8CAC8C), (0x3E5C48, 0x9EBA8E), (0x365A52, 0x82AA98), (0x48634A, 0xAFC28E)]
ALL = {
    "bamboo": lambda: [bamboo(f"celadon_bamboo_{i}", 70 + i, n, t) for i, (n, t) in enumerate([(8, 13.5), (6, 11.5), (7, 15.0)])],
    "tree": lambda: [make(f"celadon_tree_{i}", 80 + i, h, *GREENS[i]) for i, (make, h) in enumerate([(camphor, 6.8), (tiered, 7.6), (camphor, 5.6), (leaning, 5.6)])],
    "shrub": lambda: [shrub("celadon_shrub_0", 41, 0x2E4C3C, 0x86A886), shrub("celadon_shrub_1", 42, 0x36523C, 0x98B488, flower=0xE8E4D8)],
    "hang": lambda: [hanging("celadon_hang_0", 43, 0x2E4C3C, 0x86A886), hanging("celadon_hang_1", 44, 0x3A5540, 0x9CB48C, 0.8)],
    "pine": lambda: [pine(f"celadon_pine_{i}", 51 + i, h, t, s, 0x24402F, 0x6A8E68) for i, (h, t, s) in enumerate([(6.6, 0.5, 1.7), (5.4, 0.66, 1.7), (7.2, 0.28, 1.8)])],
    "willow": lambda: [willow("celadon_willow_0", 91), willow("celadon_willow_1", 93, 6.4)],
    "osmanthus": lambda: crowned("celadon_osmanthus", 97, [(0, -0.5, 0), (0.05, 0.4, 0), (-0.1, 0.8, 0.1), (0.05, 1.3, 0)],
                                 [((0, 3.7, 0), (1.35, 1.1, 1.3)), ((1.05, 2.7, 0.5), (1.1, 0.9, 1.1)), ((-1.0, 2.6, 0.7), (1.1, 0.9, 1.1)), ((0.1, 2.6, -1.1), (1.2, 0.9, 1.1))],
                                 0x345542, 0x8AAC80, flower=0xEBCB7A, share=0.34, leaf=(0.09, 0.15), counts=(3400, 900, 150, 34)),
    "plum": lambda: crowned("celadon_plum", 98, [(0, -0.5, 0), (0.12, 0.4, 0), (0.42, 0.95, 0.1), (0.3, 1.5, 0.3), (0.0, 2.0, 0.2)],
                            [((0.1, 3.9, 0.2), (1.2, 0.5, 1.1)), ((1.8, 3.1, 0.2), (1.1, 0.42, 0.9)), ((-1.6, 2.9, -0.2), (1.1, 0.42, 0.9)), ((0.3, 2.9, 1.9), (1.0, 0.4, 0.95)), ((0.1, 3.1, -1.7), (1.0, 0.4, 0.85))],
                            0x6F6A66, 0xC9BDC0, flower=0xEFE6EA, share=0.9, leaf=(0.075, 0.12), bark=C.pine_bark, tilt=0.9, fine=1.5, loose=0.45, heart=0.72),
    "tea": lambda: [tea("celadon_tea_0", 101), tea("celadon_tea_1", 102)],
    "fern": lambda: [fern("celadon_fern_0", 111), fern("celadon_fern_1", 112)],
    "reed": lambda: [reed("celadon_reed_0", 121), reed("celadon_reed_1", 122)],
    "rice": lambda: [rice("celadon_rice_0", 161), rice("celadon_rice_1", 162)],
    "lotus": lambda: [lotus("celadon_lotus_0", 131), lotus("celadon_lotus_1", 132)],
    "pillar": lambda: [standing(f"celadon_pillar_{i}", 141 + i, t, w, (5, 4, 3), (45, 140)) for i, (t, w) in enumerate([(3.0, 0.70), (2.3, 0.62), (3.8, 0.76)])],
    "beyond": lambda: [colonnade(), gateway()],
    "slab": lambda: [standing(f"celadon_slab_{i}", 151 + i, t, 0.62, (4, 3, 2), (90, 320), (1.15, 1, 0.75), hung=True) for i, t in enumerate((2.4, 3.2, 1.9))],
}

if __name__ == "__main__":
    for k in sys.argv[1:] or ALL:
        ALL[k]()
