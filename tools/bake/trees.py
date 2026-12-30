"""Trees grown by space colonisation: twigs reach for food scattered in flat cloud pads, the way a gardener clouds a pine.

    python3 trees.py                bake them all
    python3 trees.py pine maple     only some

A tree is one Model with two materials, bark and leaf, and three levels of detail. For the leaf material `wear` is how far
along the leaf a vertex is, `glow` how much light comes through, `sway` how far it moves, `phase` sets leaves apart."""
import sys

import numpy as np
from numba import njit

from kit import C, Model, Part, V, _grid, hexcol, icosphere, norm, occlusion, tube
from noise import fbm


@njit(cache=True)
def _grow(food, trunk, first, step, kill, seed, max_nodes):
    np.random.seed(seed)
    F = len(food)
    P = np.empty((max_nodes, 3))
    parent = np.full(max_nodes, -1)
    n = len(trunk)
    P[:n] = trunk
    for i in range(1, n):
        parent[i] = i - 1
    near = np.full(F, -1)
    dist = np.full(F, 1e9)
    alive = np.ones(F, np.bool_)

    def visit(k):
        for i in range(F):
            if alive[i]:
                d = np.sqrt(((food[i] - P[k]) ** 2).sum())
                if d < dist[i]:
                    dist[i] = d
                    near[i] = k
                if d < kill:
                    alive[i] = False

    for k in range(first, n):
        visit(k)
    for _ in range(260):
        pull = np.zeros((n, 3))
        any_ = False
        for i in range(F):
            if alive[i]:
                d = food[i] - P[near[i]]
                pull[near[i]] += d / (np.sqrt((d * d).sum()) + 1e-9)
                any_ = True
        if not any_:
            break
        start = n
        for k in range(start):
            q = pull[k]
            l = np.sqrt((q * q).sum())
            if l < 1e-9 or n >= max_nodes:
                continue
            back = np.array([0.0, 1.0, 0.0])
            if parent[k] >= 0:
                back = P[k] - P[parent[k]]
                back = back / (np.sqrt((back * back).sum()) + 1e-9)
            w = np.array([np.random.uniform(-0.22, 0.22), np.random.uniform(-0.16, 0.2), np.random.uniform(-0.22, 0.22)])
            d = q / l + back * 0.34 + w
            d = d / (np.sqrt((d * d).sum()) + 1e-9)
            p = P[k] + d * step
            twin = False
            for j in range(k + 1, n):
                if parent[j] == k and np.sqrt(((P[j] - p) ** 2).sum()) < step * 0.42:
                    twin = True
                    break
            if twin:
                for i in range(F):
                    if alive[i] and near[i] == k and np.random.random() < 0.5:
                        alive[i] = False
                continue
            P[n] = p
            parent[n] = k
            n += 1
        if n == start:
            break
        for k in range(start, n):
            visit(k)
    return P[:n].copy(), parent[:n].copy()


class Tree:
    def __init__(self, trunk, pads, food=15, first=4, step=0.21, kill=0.34, tip=0.008, pipe=2.2, seed=1, max_nodes=6000):
        """pads: list of (centre, radii)"""
        rng = np.random.default_rng(seed)
        self.pads = [(np.asarray(c, float), np.asarray(r, float)) for c, r in pads]
        f = []
        for c, r in self.pads:
            m = max(6, int(food * r[0] * r[2]))
            q = norm(rng.normal(size=(m, 3))) * rng.uniform(0, 1, (m, 1)) ** (1 / 3)
            f.append(np.column_stack([c[0] + q[:, 0] * r[0], c[1] + q[:, 1] * r[1] - 0.12 * r[1] * 4 * (q[:, 0] ** 2 + q[:, 2] ** 2), c[2] + q[:, 2] * r[2]]))
        self.P, self.parent = _grow(np.vstack(f), np.asarray(trunk, float), first, step, kill, seed, max_nodes)
        n = len(self.P)
        self.kids = [[] for _ in range(n)]
        for i in range(1, n):
            self.kids[self.parent[i]].append(i)
        r = np.zeros(n)
        for i in range(n - 1, -1, -1):
            r[i] = (sum(r[k] ** pipe for k in self.kids[i]) ** (1 / pipe) + tip * 0.07) if self.kids[i] else tip
        self.r = r

    def chains(self):
        out, stack = [], [(0, -1)]
        while stack:
            i, p = stack.pop()
            c = [p] if p >= 0 else []
            while True:
                c.append(i)
                ks = sorted(self.kids[i], key=lambda k: -self.r[k])
                if not ks:
                    break
                stack += [(k, i) for k in ks[1:]]
                i = ks[0]
            if len(c) > 1:
                out.append(c)
        return out

    def wood(self, model, color, thinnest=0.0, sides=1.0, skip=1, rough=0.16, flare=0.85, height=8.0):
        """skins the branches. thinnest: leave out branches thinner than this; skip: use every n-th node"""
        for c in self.chains():
            own = self.r[c[1]]
            if own < thinnest:
                continue
            P, R = self.P[c], self.r[c].copy()
            R[0] = own
            S = P.copy()
            S[1:-1] = (P[:-2] + 2 * P[1:-1] + P[2:]) / 4
            if skip > 1 and len(S) > skip + 1:
                k = np.unique(np.append(np.arange(0, len(S), skip), len(S) - 1))
                S, R = S[k], R[k]
            R = R * (1 + flare * np.exp(-np.maximum(S[:, 1], 0) * 3.2 * 6.5 / height))
            seg = max(3, round((14 if own > 0.1 else 9 if own > 0.045 else 6 if own > 0.016 else 4) * sides))
            p = tube(S, R, seg, caps=False)
            if own > 0.05 and rough:
                k = np.array([rough * own * fbm(q[0] * 5 + 3, q[1] * 1.6 + q[2] * 5, 3, 3) for q in p.pos])
                p.pos += p.nrm * [1, 0, 1] * k[:, None]
            model.add(p, "bark", np.asarray(color) * (0.85 + 0.4 * min(1, own * 6)), sway=np.clip(p.pos[:, 1] / height, 0, 1) ** 2)

    def pad_of(self, p):
        """which pad each point belongs to, and the outward direction there"""
        d = np.stack([(((p - c) / r) ** 2).sum(1) for c, r in self.pads])
        k = d.argmin(0)
        c, r = np.array([c for c, _ in self.pads])[k], np.array([r for _, r in self.pads])[k]
        q = (p - c) / r
        return k, q, norm(q / r)


def tufts(at, size, blades, width, up, seed, spread=(0.12, 1.42)):
    """starbursts of thin needles. Returns the part, how far along the needle each vertex is, and which tuft it is in"""
    rng = np.random.default_rng(seed)
    n = len(at)
    a = np.arange(blades) * 2.39996 + rng.uniform(-0.3, 0.3, (n, blades)) + rng.uniform(0, 6.28, (n, 1))
    e = spread[0] + (spread[1] - spread[0]) * (np.arange(blades) + 0.5) / blades + rng.uniform(-0.12, 0.12, (n, blades))
    d = np.stack([np.cos(a) * np.cos(e), np.sin(e) * 0.8, np.sin(a) * np.cos(e)], -1)
    z = norm(up)
    x = norm(np.cross(np.where(np.abs(z[:, 1:2]) < 0.95, [[0, 1, 0]], [[1, 0, 0]]), z))
    y = np.cross(z, x)
    D = d[..., 0:1] * x[:, None] + d[..., 1:2] * z[:, None] + d[..., 2:3] * y[:, None]
    side = norm(np.cross(D, z[:, None] + 1e-3))
    l = size[:, None] * rng.uniform(0.8, 1.15, (n, blades))
    w = (width * size)[:, None]
    p = np.stack([at[:, None] + side * w[..., None], at[:, None] - side * w[..., None], at[:, None] + D * l[..., None]], 2)
    m = n * blades
    pos = p.reshape(-1, 3)
    part = Part(pos, np.repeat(norm(D * 0.55 + z[:, None] * 0.75).reshape(-1, 3), 3, 0), np.tile([[0, 0], [0, 1], [1, 0.5]], (m, 1)), np.arange(m * 3).reshape(-1, 3))
    return part, np.tile([0.0, 0.0, 1.0], m), np.repeat(np.arange(n), blades * 3)


def leaves(at, size, facing, shape, seed, tilt=0.6):
    """flat leaves. shape: outline points (x, along) starting at the stalk, as a fan"""
    rng = np.random.default_rng(seed)
    n = len(at)
    S = np.asarray(shape, float)
    z = norm(facing + rng.normal(0, tilt, (n, 3)))
    x = norm(np.cross(rng.normal(size=(n, 3)), z))
    y = np.cross(z, x)
    fold = -np.abs(S[:, 0]) * 0.25
    pos = at[:, None] + (S[None, :, 0:1] * x[:, None] + S[None, :, 1:2] * y[:, None] + fold[None, :, None] * z[:, None]) * size[:, None, None]
    k = len(S)
    fan = np.array([(0, i, i + 1) for i in range(1, k - 1)])
    idx = (fan[None] + np.arange(n)[:, None, None] * k).reshape(-1, 3)
    part = Part(pos.reshape(-1, 3), np.repeat(z, k, 0), np.tile(S, (n, 1)), idx)
    return part, np.tile(np.clip(S[:, 1], 0, 1), n), np.repeat(np.arange(n), k)


MAPLE = [(0, 0), (-0.72, 0.22), (-0.24, 0.50), (0, 1.12), (0.24, 0.50), (0.72, 0.22)]
MAPLE_FAR = [(0, 0), (-0.52, 0.45), (0, 1.1), (0.52, 0.45)]
OVAL = [(0, 0), (-0.26, 0.42), (0, 1.0), (0.26, 0.42)]
BLADE = [(0, 0), (-0.10, 0.35), (0, 1.0), (0.10, 0.35)]
PETAL = [(0, 0), (-0.42, 0.55), (-0.2, 1.0), (0.2, 1.0), (0.42, 0.55)]


def cores(model, tree, color, size=0.60, level=2, seed=0, sway=0.6, flat=0.7, shade=0.4, glow=0.0):
    """dark hearts inside the pads, so a cloud of needles is never see-through. glow: how much light comes through them"""
    for i, (c, r) in enumerate(tree.pads):
        p = icosphere(level)
        k = np.array([1 + 0.5 * fbm(q[0] * 2.6 + i * 7 + seed, q[1] * 2.6 + q[2] * 3.1, 3, 5) for q in p.pos])
        p.pos = p.pos * k[:, None] * r * size * [1, flat, 1] + c + [0, r[1] * 0.05, 0]
        p.nrm = norm(p.nrm / r + [0, 0.6, 0])
        model.add(p, "leaf", color, wear=0.0, glow=glow, sway=sway, phase=(i * 0.37) % 1, shade=shade)


def over_pads(pads, count, rng, low=-0.35, lump=0.22, seed=0, top=0.74):
    """points spread over the cushions of a tree, most of them on top: where, and which way is out"""
    area = np.array([r[0] * r[2] for _, r in pads])
    k = rng.choice(len(pads), count, p=area / area.sum())
    C, R = np.array([c for c, _ in pads])[k], np.array([r for _, r in pads])[k]
    a = rng.uniform(0, 2 * np.pi, count)
    y = np.where(rng.uniform(0, 1, count) < top, rng.uniform(0.0, 1.0, count) ** 0.7, rng.uniform(low, 0.25, count))
    f = np.sqrt(np.maximum(1 - y * y, 0))
    d = np.column_stack([np.cos(a) * f, y, np.sin(a) * f])
    w = np.array([1 + lump * fbm(v[0] * 2.3 + j * 5.1 + seed, v[1] * 2.3 + v[2] * 2.9, 3, 23) for v, j in zip(d, k)])
    return C + d * R * (w * rng.uniform(0.80, 1.0, count))[:, None], norm(d / R), d


def pine_shape(seed, h=6.5, tilt=0.42):
    """a black pine by the sea: the trunk bends and rights itself, the limbs reach out and carry clouds of needles, several to a limb"""
    rng = np.random.default_rng(9000 + seed)
    t = np.linspace(0, 1, 19)
    turn = rng.uniform(0, 6.28)
    bend = 0.085 * h * np.sin(t * rng.uniform(5.2, 6.8) + turn) * np.sqrt(t) * (1 - 0.35 * t)
    kink = 0.035 * h * np.sin(t * 12.5 + turn * 2) * np.minimum(t * 3, 1) * (1 - t)
    out = tilt * h * (1.15 * t - 0.62 * t * t)
    trunk = np.column_stack([out + kink, -0.4 + (h * 0.94 + 0.4) * t, bend - bend[0]])
    at = lambda q: np.array([np.interp(q, t, trunk[:, k]) for k in range(3)])
    pads = []

    def cloud(c, size, n, wide=1.0):
        """a cushion with smaller ones round it, each at its own height"""
        pads.append((c, (size * 1.12, size * 0.36, size)))
        a = rng.uniform(0, 6.28)
        for _ in range(n):
            a += rng.uniform(1.5, 2.6)
            s = size * rng.uniform(0.48, 0.76)
            d = (size * 0.72 + s * 0.42) * wide * rng.uniform(0.85, 1.1)
            pads.append((c + [np.cos(a) * d, rng.uniform(-0.34, 0.16) * size, np.sin(a) * d], (s * 1.1, s * 0.40, s)))

    limbs = 5 if h > 6 else 4
    side = turn
    for i in range(limbs):
        q = 0.43 + 0.39 * (i + rng.uniform(-0.18, 0.18)) / (limbs - 1)
        side += 2.4 + rng.uniform(-0.5, 0.5)
        long = h * (0.44 - 0.26 * (q - 0.43) / 0.39) * rng.uniform(0.82, 1.18) * (1.22 if i == 0 else 1.0)
        size = h * (0.150 - 0.045 * i / (limbs - 1)) * rng.uniform(0.9, 1.12)
        way = np.array([np.cos(side), 0.0, np.sin(side)])
        root = at(q)
        cloud(root + way * long + [0, 0.05 * h * rng.uniform(-0.6, 1.0), 0], size, 3 if i < 2 else 2)
        if long > 0.3 * h:
            pads.append((root + way * long * 0.52 + np.cross(way, [0, 1, 0]) * size * rng.uniform(-0.5, 0.5) + [0, 0.045 * h, 0], (size * 0.62, size * 0.25, size * 0.56)))
    cloud(at(1.0) + [0, 0.03 * h, 0], h * 0.150, 4, 1.1)
    cloud(at(0.88) + np.array([np.cos(side + 2.6), 0, np.sin(side + 2.6)]) * h * 0.15, h * 0.098, 1)
    return Tree(trunk, pads, food=30, first=5, step=0.19, tip=0.0092, pipe=2.05, seed=500 + seed)


def pine(name, seed, h=6.5, tilt=0.42, scale=1.7, dark=0x24382B, light=0x7C9455, bark=hexcol(0x68533F)):
    T = pine_shape(seed, h, tilt)
    twigs = np.where((T.r < 0.03) & (T.P[:, 1] > h * 0.3))[0]
    a, b = hexcol(dark), hexcol(light)
    spec = [(2700, 10, 0.070, 1.0), (800, 6, 0.125, 1.45), (230, 6, 0.20, 2.1)]
    models = []
    for lv, (count, blades, width, fat) in enumerate(spec):
        m = Model(name if lv == 0 else f"{name}.{lv}")
        T.wood(m, bark, thinnest=(0, 0.0095, 0.016)[lv], sides=(0.8, 0.55, 0.36)[lv], skip=(1, 2, 4)[lv], height=h)
        r2 = np.random.default_rng(seed)
        # most clothe the cushions, the rest sit along the twigs
        n = int(count * 0.84)
        on, _, _ = over_pads(T.pads, n, r2, low=-0.75, seed=seed, top=0.60)
        k = r2.choice(twigs, count - n)
        at = np.concatenate([on, T.P[k] + np.column_stack([r2.normal(0, 0.10, count - n), r2.uniform(-0.05, 0.10, count - n), r2.normal(0, 0.10, count - n)])])
        _, q, out = T.pad_of(at)
        size = r2.uniform(0.13, 0.21, count) * fat
        part, along, which = tufts(at, size, blades, width, norm(out + [0, 0.35, 0]), seed + 7)
        part.nrm = norm(part.nrm * 0.45 + out[which] * 0.85)
        # the tops of the cushions catch the light, their undersides are nearly black
        top = np.clip(0.5 + 0.55 * q[:, 1], 0, 1)[which]
        tone = r2.uniform(0.78, 1.16, count)[which] * (0.62 + 0.55 * top)
        shade = np.clip(0.40 + 0.62 * top + 0.12 * np.hypot(q[:, 0], q[:, 2])[which], 0.3, 1) * (0.66 + 0.34 * along)
        col = (a + (b - a) * (along * (0.35 + 0.65 * top))[:, None]) * tone[:, None]
        m.add(part, "leaf", col, wear=along, glow=0.35, sway=np.clip(0.25 + 0.75 * part.pos[:, 1] / h, 0, 1), phase=r2.uniform(0, 1, count)[which], shade=shade)
        if lv == 0:
            # near by one looks into the cushions: dark needles in there, not a dark lump
            deep, _, d = over_pads([(c, r * 0.55) for c, r in T.pads], 620, r2, low=-1.0, seed=seed, top=0.5)
            p, along, which = tufts(deep, r2.uniform(0.24, 0.36, 620), 8, 0.085, norm(d + [0, 0.2, 0]), seed + 8)
            m.add(p, "leaf", a * 0.8 * (0.8 + 0.5 * along[:, None]), wear=along, glow=0.2, sway=np.clip(0.25 + 0.75 * p.pos[:, 1] / h, 0, 1), phase=r2.uniform(0, 1, 620)[which], shade=0.42 + 0.2 * along)
        else:
            cores(m, T, a * 0.85, size=(0, 0.50, 0.72)[lv], level=2 - lv, seed=seed, shade=0.5)
        for ps in m.bins.values():
            for p, *_ in ps:
                p.pos *= scale
        models.append(m)
    finish(models, (0, 34, 110))


def finish(models, far):
    a = models[0]
    for m, d in zip(models[1:], far[1:]):
        a.lod(m, d)
    # bark gets real occlusion; leaves carry their own
    a.save(ao=False, lods=False)


def maple(name="maple", seed=4417, scale=1.25, hot=(0x9A2A14, 0xC94219, 0xD87A2A)):
    trunk = [(0, -0.4, 0), (0.05, 0.3, 0.02), (0.24, 0.85, 0.08), (0.3, 1.35, 0.14), (0.14, 1.85, 0.12), (-0.02, 2.3, 0.02), (0.08, 2.75, -0.06), (0.32, 3.2, -0.04)]
    pads = [((0.7, 6.7, 0), (1.8, 0.6, 1.7)), ((-1.6, 5.7, 0.9), (1.6, 0.5, 1.4)), ((2.7, 5.7, -0.5), (1.9, 0.55, 1.6)), ((0.7, 5.3, -2.3), (1.7, 0.45, 1.3)),
            ((0.6, 5.0, 2.5), (1.9, 0.48, 1.4)), ((4.0, 4.4, 1.1), (1.6, 0.42, 1.3)), ((-2.8, 4.3, -1.0), (1.4, 0.42, 1.3)), ((2.6, 3.8, -2.9), (1.3, 0.36, 1.1))]
    T = Tree(trunk, pads, food=38, first=5, step=0.17, kill=0.3, tip=0.0052, pipe=2.35, seed=seed)
    cols = np.array([hexcol(h) for h in hot])
    twigs = np.where((T.r < 0.017) & (T.P[:, 1] > 3))[0]
    models = []
    for lv, (count, fat, shape) in enumerate([(9000, 1.0, MAPLE), (2600, 1.75, MAPLE_FAR), (620, 3.3, MAPLE_FAR)]):
        m = Model(name if lv == 0 else f"{name}.{lv}")
        T.wood(m, hexcol(0x5E5148), thinnest=(0, 0.012, 0.035)[lv], sides=(1, 0.6, 0.4)[lv], skip=(1, 2, 3)[lv], height=7)
        r = np.random.default_rng(seed)
        k = r.choice(twigs, count)
        at = T.P[k] + r.normal(0, 1, (count, 3)) * [0.19, 0.095, 0.19] + [0, 0.02, 0]
        _, q, out = T.pad_of(at)
        part, along, which = leaves(at, r.uniform(0.085, 0.14, count) * fat, norm(out * 0.6 + [0, 1, 0]), shape, seed + 1, 0.55)
        part.nrm = norm(part.nrm * 0.45 + out[which] * 0.55 + [0, 0.25, 0])
        u = r.uniform(0, 1, count)
        c = cols[0] + (cols[1] - cols[0]) * np.clip(u / 0.6, 0, 1)[:, None]
        c = c + (cols[2] - c) * (np.clip((u - 0.8) / 0.2, 0, 1) * 0.7)[:, None]
        shade = np.clip(0.6 + 0.4 * q[:, 1] + 0.15 * np.hypot(q[:, 0], q[:, 2]), 0.3, 1)[which]
        m.add(part, "leaf", c[which], wear=along, glow=0.85, sway=1.0, phase=r.uniform(0, 1, count)[which], shade=shade)
        for ps in m.bins.values():
            for p, *_ in ps:
                p.pos *= scale
        models.append(m)
    finish(models, (0, 45, 150))


def bush(name, seed, dark=0x2C3D22, light=0x748A44, flower=None, r=0.75):
    """a clipped evergreen: leaves on a few overlapping cushions"""
    rng = np.random.default_rng(seed)
    pads = [((0, 0.42 * r, 0), (r, 0.55 * r, r))]
    for _ in range(3):
        a, d = rng.uniform(0, 6.28), rng.uniform(0.5, 0.9) * r
        s = rng.uniform(0.45, 0.7) * r
        pads.append(((np.cos(a) * d, s * 0.4, np.sin(a) * d), (s, s * 0.62, s)))
    P = [(V(*c), V(*q)) for c, q in pads]
    a, b = hexcol(dark), hexcol(light)
    models = []
    for lv, (count, fat) in enumerate([(1100, 1.0), (330, 1.8), (90, 3.3)]):
        m = Model(name if lv == 0 else f"{name}.{lv}")
        g = np.random.default_rng(seed)
        pick = g.choice(len(P), count, p=np.array([q[0] ** 2 for _, q in P]) / sum(q[0] ** 2 for _, q in P))
        d = norm(g.normal(size=(count, 3)))
        d[:, 1] = np.abs(d[:, 1]) * 1.1 - 0.12
        d = norm(d)
        c, q = np.array([c for c, _ in P])[pick], np.array([q for _, q in P])[pick]
        lump = np.array([1 + 0.22 * fbm(v[0] * 2.6 + seed, v[1] * 2.6 + v[2] * 3.1, 3, 11) for v in d])
        at = c + d * q * lump[:, None] * g.uniform(0.86, 1.03, (count, 1))
        # leaves buried in another cushion are never seen
        deep = np.stack([(((at - cc) / qq) ** 2).sum(1) for cc, qq in P]).min(0) < 0.62
        at, d = at[~deep], d[~deep]
        n = len(at)
        part, along, which = leaves(at, g.uniform(0.075, 0.125, n) * fat * r / 0.75, norm(d + [0, 0.4, 0]), OVAL, seed + 3, 0.5)
        part.nrm = norm(part.nrm * 0.4 + d[which] * 0.8)
        tone = g.uniform(0.75, 1.2, n)[which]
        col = (a + (b - a) * (0.25 + 0.75 * along[:, None])) * tone[:, None]
        if flower is not None:
            is_f = (g.uniform(0, 1, n) < 0.16)[which]
            col = np.where(is_f[:, None], hexcol(flower) * (0.7 + 0.4 * along[:, None]), col)
        shade = np.clip(0.42 + 0.75 * at[:, 1] / r, 0.35, 1)[which]
        m.add(part, "leaf", col, wear=along, glow=0.4, sway=np.clip(part.pos[:, 1] / r, 0, 1) * 0.35, phase=g.uniform(0, 1, n)[which], shade=shade)
        for i, (c, q) in enumerate(P):
            p = icosphere(2 if lv == 0 else 1)
            p.pos = p.pos * q * 0.88 + c
            m.add(p, "leaf", a * 0.6, shade=0.45, sway=0.1)
        models.append(m)
    finish(models, (0, 22, 70))


ALL = {
    "pine": lambda: [pine(f"pine_{i}", 11 + i, h, t) for i, (h, t) in enumerate([(6.8, 0.42), (5.6, 0.52), (7.4, 0.30), (5.2, 0.60), (7.0, 0.20)])],
    "maple": maple,
    "bush": lambda: [bush("bush_0", 31), bush("bush_1", 32, 0x33441F, 0x88964A), bush("bush_2", 33, 0x2D3F22, 0x728546, flower=0xF0EAEE)],
}

if __name__ == "__main__":
    for k in sys.argv[1:] or ALL:
        ALL[k]()
