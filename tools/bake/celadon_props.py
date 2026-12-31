"""World 2, Celadon Valley: houses on posts under thick thatch, the bamboo wheel and its mill, the bell hall, the ferry, the buffalo.

    python3 tools/bake/celadon_props.py [name ...]      then: tools/dev.sh pack name ...

Plans are drawn like those of World 1 (see At in isles_buildings.py): x to the right of someone who looks at the front, y up, z towards them.
A finished prop faces -z and stands on y = 0; its posts and stones go on down to DEEP or further. In the landing, the post of the float
and the ferry y 0 is the water, because that is what they are measured from."""
import sys

import numpy as np

from common_props import basket_at, cloud, ease, facet, lantern as paper_lantern, laid_rope, rubble as found_stone, slab, surface, worn
from isles_buildings import (DEEP, PI, At, Slope, age, beam, block, box, boards_under, bucket, build, cloth, coil, crate, dapple, firewood, gable, hang, panel, pebble, plinth,
                             rubble, sheet, steps, tone, window)
from isles_props import Hull, limb, netting, soft
from kit import C, TAU, V, Model, Part, arc, curve, cylinder, extrude, hexcol, icosphere, lathe, norm, patch, rod, rot, smooth_normals, sphere, tube


class W:
    """colours of the valley, linear: wet wood, old bamboo, moss, faded indigo, celadon"""
    post, plank, smoked, cypress = map(hexcol, (0x7A7062, 0x877D6D, 0x4B4338, 0x5B5145))
    cane, green_cane, old_cane, dark_cane, split = map(hexcol, (0xAFA472, 0x8E9A62, 0x8D8769, 0x5A5139, 0xC2B585))
    thatch, thatch_wet, straw, bark = map(hexcol, (0x8E8564, 0x5F5B45, 0xB0A477, 0x6C6353))
    moss, moss_deep, reed = map(hexcol, (0x66773F, 0x47572F, 0x9B9C5F))
    indigo, faded, pale = map(hexcol, (0x34496A, 0x5B728A, 0x9FB0B4))
    celadon, glaze, foam, white, blue, earth = map(hexcol, (0x9DB8A2, 0x6E9583, 0xC4D3BF, 0xDEE2DA, 0x3A5586, 0x8B7258))
    stone, stone_light, stone_dark = map(hexcol, (0x8B9087, 0xA9ADA0, 0x62675F))
    lime, paper, cord, gold = map(hexcol, (0xD5D5C6, 0xEBDFBF, 0xB9A67C, 0xE0B65A))
    bronze, verdigris = map(hexcol, (0x7A6A48, 0x5E8272))
    hide, hide_pale, mud, horn = map(hexcol, (0x57514C, 0x8D8379, 0x94836A, 0x5A5650))
    dark = V(0.014, 0.015, 0.014)


# ---------------------------------------------------------------- bamboo


def culm(at, a, b, r, rng, color=W.cane, r2=None, seg=7, step=0.42, bow=(0, 0, 0)):
    """a bamboo pole with its knots; bow: how far its middle leans aside"""
    a, b = V(*a), V(*b)
    l = np.linalg.norm(b - a)
    r2 = r * 0.86 if r2 is None else r2
    knots = np.arange(rng.uniform(0.3, 1.0) * step, l - 0.05, step * rng.uniform(0.92, 1.1))
    s = np.concatenate([[0.0], *[[k - 0.02, k, k + 0.02] for k in knots], [l]])
    swell = np.concatenate([[1.0], *[[0.99, 1.13, 0.97] for _ in knots], [1.0]])
    t = s / l
    p = tube(a + (b - a) * t[:, None] + V(*bow) * np.sin(PI * t)[:, None], (r + (r2 - r) * t) * swell, seg)
    along = p.uv[:, 0]
    near = np.min(np.abs(along[:, None] - knots[None]), 1) if len(knots) else along * 0 + 9
    at.add(p, "paint", tone(rng, color, 0.12) * (1 + 0.10 * np.sin(along * 3 + a[0]) - 0.32 * (near < 0.012))[:, None], wear=0.75)


def cane(at, a, b, r, rng, color=W.cane, seg=5):
    """a thin split stick"""
    at.add(rod(a, b, r, seg), "paint", tone(rng, color, 0.15), wear=0.8)


def tie(at, p, axis, r, w=0.045, color=W.cord):
    """cord wound round a joint"""
    q = lathe([(r, -w), (r + 0.015, -w * 0.5), (r + 0.007, 0), (r + 0.015, w * 0.5), (r, w)], 7, 3)
    y = norm(V(*axis))
    x = norm(np.cross(y, (0.31, 0.17, 0.9)))
    at.add(q.basis(x, y, np.cross(x, y)).at(p), "rope", color)


def cells(xs, ys, size, holes=()):
    """cuts a rectangle into cells of about `size` that respect the holes: rows of (x0, y0, x1, y1, i, j)"""
    def lines(a, b, k):
        cuts = sorted({round(float(v), 4) for v in [a, b] + [h[i] for h in holes for i in (k, k + 2)] if a - 1e-4 <= v <= b + 1e-4})
        out = [cuts[0]]
        for u, v in zip(cuts[:-1], cuts[1:]):
            out += list(np.linspace(u, v, max(1, round((v - u) / size)) + 1)[1:])
        return out
    X, Y = lines(*xs, 0), lines(*ys, 1)
    out = []
    for j, (y0, y1) in enumerate(zip(Y[:-1], Y[1:])):
        for i, (x0, x1) in enumerate(zip(X[:-1], X[1:])):
            cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
            if not any(a < cx < c and b < cy < d for a, b, c, d in holes):
                out.append((x0, y0, x1, y1, i, j))
    return np.array(out)


def weave(s, xs, ys, rng, size=0.17, holes=(), color=W.old_cane, top=None, proud=0.012, damp=0.0):
    """a wall of split bamboo, over and under, looking to +z. top(x): the height where a roof cuts it off"""
    c = cells(xs, ys, size, holes)
    if top is not None:
        c = c[[y0 < top((x0 + x1) / 2) for x0, y0, x1, y1, *_ in c]]
    n = len(c)
    x0, y0, x1, y1, i, j = c.T
    flat = (i + j) % 2 == 0
    P = np.stack([np.stack([x0, y0], 1), np.stack([x1, y0], 1), np.stack([x1, y1], 1), np.stack([x0, y1], 1)], 1)
    if top is not None:
        P[:, :, 1] = np.minimum(P[:, :, 1], np.vectorize(top)(P[:, :, 0]))
    u = np.where(flat[:, None, None], P, P[:, :, ::-1]) + rng.uniform(0, 5, (n, 1, 1)) * [1, 1]
    pos = np.concatenate([P, np.where(flat, proud, 0.0)[:, None, None].repeat(4, 1)], -1)
    lean = np.where(flat[:, None, None], [[0, -0.28, 0], [0, -0.28, 0], [0, 0.28, 0], [0, 0.28, 0]], [[-0.28, 0, 0], [0.28, 0, 0], [0.28, 0, 0], [-0.28, 0, 0]])
    nrm = norm(lean + [0, 0, 1]).reshape(-1, 3)
    k = np.arange(n)[:, None, None] * 4
    idx = (np.array([(0, 1, 2), (0, 2, 3)])[None] + k).reshape(-1, 3)
    col = np.where(flat[:, None], color * 1.08, color * 0.74) * rng.uniform(0.84, 1.14, (n, 1))
    col = np.repeat(col, 4, 0)
    if damp:
        k = np.clip(1 - (pos.reshape(-1, 3)[:, 1] - ys[0]) / damp, 0, 1)[:, None]
        col = col * (1 - 0.6 * k) + W.moss_deep * 0.6 * k
    s.add(Part(pos, nrm, u.reshape(-1, 2), idx), "wood", col)
    if size > 0.15:                                      # a house wall: what is dark between the strips, or a lamp within would shine through
        q = P + [[-0.012, -0.012], [0.012, -0.012], [0.012, 0.012], [-0.012, 0.012]]
        s.add(Part(np.concatenate([q, np.full((n, 4, 1), -0.008)], -1), np.tile([0, 0, 1.0], (n * 4, 1)), u.reshape(-1, 2), idx), "wood", col * 0.4)


def blind(at, x, y, w, drop, rng, color=W.split, roll=0.05, sway=0.06):
    """a blind of split bamboo hanging from y, the rest of it rolled up at its foot"""
    n = max(4, int(drop / 0.045))
    v = np.repeat(np.arange(n + 1), 2)[1:-1] / n
    z = np.tile([0.012, 0.0], n)
    xs = np.linspace(-w / 2, w / 2, 5)
    P = np.stack([np.stack([x + xs * (1 + 0.004 * rng.normal()), 0 * xs + y - drop * a, 0 * xs + b + 0.02 * np.sin(a * 5) * a], 1) for a, b in zip(v, z)])
    at.add(sheet(P, (0, 0, 1)), "cloth", lambda p: color * (0.72 + 0.4 * ((np.arange(len(p)) // 5) % 2))[:, None], sway=lambda p: np.clip((y - p[:, 1]) / drop, 0, 1) * sway, phase=rng.uniform())
    at.add(tube([(x - w / 2 - 0.03, y - drop - roll * 0.7, 0.02), (x + w / 2 + 0.03, y - drop - roll * 0.7, 0.02)], roll, 7), "paint", color * 0.8, wear=0.9)
    cane(at, (x - w / 2 - 0.05, y, 0.0), (x + w / 2 + 0.05, y, 0.0), 0.018, rng, W.dark_cane)
    for k in (-0.32, 0.32):
        at.add(rod((x + k * w, y, 0.028), (x + k * w, y - drop, 0.035), 0.006, 4), "rope", W.indigo)


def rail(at, a, b, rng, h=0.88, color=W.cane, solid=True, mid=True, bars=0.0):
    """a bamboo railing between two points of a deck"""
    a, b = V(*a), V(*b)
    up = V(0, 1, 0)
    d = norm(b - a)
    l = np.linalg.norm(b - a)
    n = max(1, round(l / 1.5))
    for i in range(n + 1):
        q = a + (b - a) * i / n
        culm(at, q - up * 0.08, q + up * (h + rng.uniform(0.02, 0.09)), 0.038, rng, color, seg=6, step=0.33)
        tie(at, q + up * h, d, 0.034, 0.04)
    culm(at, a - d * 0.12 + up * h, b + d * 0.12 + up * h, 0.034, rng, color, seg=6)
    if mid:
        culm(at, a + up * h * 0.52, b + up * h * 0.52, 0.024, rng, color * 0.85, seg=5)
    if bars:
        for i in range(1, int(l / bars)):
            q = a + d * i * bars
            cane(at, q + up * 0.06, q + up * h, 0.012, rng, color * 0.8, 4)
    if solid:
        at.solid((a + b) / 2 + up * h / 2, (np.hypot(d[0], d[2]) * l, h, 0.08), -np.arctan2(d[2], d[0]))


# ---------------------------------------------------------------- roofs


def straws(line, down, out, n, rng, l=(0.08, 0.26), w=0.035):
    """loose ends hanging from an edge: thin blades, seen from both sides"""
    t = rng.uniform(0, len(line) - 1.001, n)
    i = t.astype(int)
    f = (t - i)[:, None]
    p = line[i] * (1 - f) + line[i + 1] * f
    side = norm(line[i + 1] - line[i]) * w * rng.uniform(0.5, 1.3, (n, 1))
    d = norm(np.broadcast_to(down, line.shape)[i] + rng.normal(0, 0.16, (n, 3)))
    ln = rng.uniform(*l, (n, 1))
    pos = np.stack([p - side, p + side, p + d * ln], 1).reshape(-1, 3)
    nrm = np.repeat(norm(np.broadcast_to(out, line.shape)[i]), 3, 0)
    uv = np.tile([[0, 0], [0, 0.03], [0.3, 0.015]], (n, 1)) + np.repeat(rng.uniform(0, 5, (n, 2)), 3, 0)
    return Part(pos, nrm, uv, np.arange(n * 3).reshape(-1, 3))


def tuft(at, p, h, n, rng, color=W.reed, spread=0.6, w=0.012, sway=0.4):
    """a bunch of blades: grass on a roof, reeds at a post"""
    a = rng.uniform(0, TAU, n)
    out = np.stack([np.cos(a), 0 * a, np.sin(a)], 1)
    side = np.stack([-np.sin(a), 0 * a, np.cos(a)], 1) * w * rng.uniform(0.7, 1.3, (n, 1))
    tall = h * rng.uniform(0.55, 1.1, (n, 1))
    lean = out * tall * spread * rng.uniform(0.2, 1.0, (n, 1))
    foot = V(*p) + out * h * 0.06 * rng.uniform(0, 1, (n, 1))
    up = V(0, 1, 0)
    pos = np.stack([foot - side, foot + side, foot + up * tall * 0.6 + lean * 0.35 - side * 0.8, foot + up * tall * 0.6 + lean * 0.35 + side * 0.8, foot + up * tall + lean], 1).reshape(-1, 3)
    idx = (np.array([(0, 1, 3), (0, 3, 2), (2, 3, 4)])[None] + np.arange(n)[:, None, None] * 5).reshape(-1, 3)
    k = np.tile([0.0, 0.0, 0.6, 0.6, 1.0], n)
    col = (W.moss_deep * (1 - k[:, None]) + np.asarray(color) * k[:, None]) * np.repeat(rng.uniform(0.7, 1.2, n), 5)[:, None]
    at.add(Part(pos, np.repeat(norm(out * 0.5 + up), 5, 0), np.tile([[0, 0], [1, 0], [0, 0.6], [1, 0.6], [0.5, 1]], (n, 1)), idx), "leaf", col, wear=k * 0.4, glow=0.5, sway=k * sway,
           phase=np.repeat(rng.uniform(0, 1, n), 5), shade=0.45 + 0.55 * k)


def hood(at, hx, hz, y0, y1, rng, over=0.8, thick=0.44, a=None, round_=3.0, saddle=0.22, brow=None, seed=0.0, layers=5, moss=0.5, low=0.0, crest=True, solid=True):
    """thatch grown thick with the years: round at its corners, its ridge a little hollow like a saddle. The ridge runs along x.
    y1: height over the wall. brow: (x, how wide, how high) lifts the front eave over a door or a window. low: how much further the ends come down.
    solid=False: for a house with a room under it, which gets the ceiling of celadon_rooms.py. Returns the thatch as rows of points"""
    a = hx - hz * 0.62 if a is None else a
    ex, ez = hx + over, hz + over
    fall = (y0 - y1) / hz
    ye = y1 - fall * over * 0.72
    n = 104
    t = np.linspace(0, TAU, n + 1)
    c, s = np.cos(t), np.sin(t)
    k = (np.abs(c) ** round_ + np.abs(s) ** round_) ** (-1 / round_)
    rim = np.stack([c * k * ex, s * k * ez], 1)
    top = np.stack([np.clip(rim[:, 0] * a / max(ex * 0.72, 1e-3), -a, a), 0.12 * np.sign(s) * np.minimum(1, np.abs(s) * 8)], 1)
    lift = 0 * t - low * np.clip(np.abs(c) * 1.4 - 0.4, 0, 1)
    if brow:
        for bx, bw, bh in (brow if isinstance(brow, list) else [brow]):
            lift = lift + bh * np.exp(-((rim[:, 0] - bx) / bw) ** 4) * ease(0.3, 0.7, s)
    rough = 0.035 * np.sin(t * 23 + seed) + 0.03 * np.sin(t * 41 + seed * 2) + 0.03 * np.sin(t * 7 + seed)
    rough[-1] = rough[0]
    crown = lambda x: y0 + saddle * (np.abs(x) / max(a, 0.1)) ** 2 - 0.03 * np.cos(x * 3)
    levels = [(q / layers + v, l) for q in range(layers) for v, l in ((0.0, 0.0), (0.10, 0.75), (1 / layers - 0.004, 1.0))]
    P, col = [], []
    for v, lay in levels:
        xz = top + (rim - top) * v
        y = crown(top[:, 0]) * (1 - v) + (ye + lift) * v + 0.20 * np.sin(v * PI) - 0.02 * v + lift * 0.35 * np.sin(v * PI) + 0.085 * lay + rough * (0.4 * v + 0.6 * lay * (v > 0.15))
        P.append(np.stack([xz[:, 0], y, xz[:, 1]], 1))
        col.append(v)
    skin = np.stack(P)
    grain = np.stack([np.repeat((np.array(col) * np.hypot(hz, y0 - ye))[:, None], n + 1, 1) * 0.8, np.broadcast_to(t * 7.0, (len(levels), n + 1))], -1)
    old = lambda p: dapple(W.thatch, 0.26, 1.5, seed, W.thatch_wet)(p) * (1 - (m := moss * ease(0.05, 0.75, cloud(p, 0.55, int(seed) + 3) + 0.25 * ease(y1, y0, p[:, 1])))[:, None]) + (W.moss * m[:, None])
    at.add(sheet(skin, (0, 1, 0), grain), "wood", old)
    out = np.stack([rim[:, 0] / ex, 0 * t, rim[:, 1] / ez], 1)
    for q in range(1, layers + 1):                       # ragged ends of every layer
        row = skin[q * 3 - 1]
        at.add(straws(row, norm(out * [ex, 0, ez] * 0.75 - V(0, fall * 0.9, 0)), out + V(0, 0.9, 0), 90 if q < layers else 130, rng, (0.05, 0.17)), "leaf", tone(rng, W.straw * 0.8, 0.1), sway=0.05)
    lip = [skin[-1]]
    for f, d in ((0.992, 0.45), (0.955, 0.98)):
        lip.append(skin[-1] * [f, 1, f] - V(0, thick * d, 0) - np.stack([0 * t, rough * 0.6, 0 * t], 1))
    at.add(sheet(np.stack(lip), lambda p: p * [1, 0, 1], np.stack([np.repeat(np.array([0, 0.2, 0.4])[:, None], n + 1, 1), np.broadcast_to(t * 11.0, (3, n + 1))], -1)), "wood", W.straw * 0.72)
    at.add(straws(lip[2], (0, -1, 0), out, 150, rng, (0.04, 0.2), 0.03), "leaf", W.straw * 0.55, sway=0.08)
    inner = lip[-1] * [0.78, 1, 0.78] + V(0, fall * over * 0.45, 0)
    at.add(sheet(np.stack([lip[-1], inner]), (0, -1, 0)), "wood", W.thatch * 0.42)
    for u in np.arange(0, n, 4):                         # rafters of bamboo under the eave
        p, q = lip[-1][u] * [0.985, 1, 0.985] + V(0, 0.03, 0), inner[u] - V(0, 0.05, 0)
        at.add(rod(p, q, 0.032, 5), "paint", tone(rng, W.dark_cane * 1.3, 0.2), wear=0.8)
    if crest:
        x = np.linspace(-a - 0.42, a + 0.42, 15)
        w = np.linspace(-1, 1, 7)
        yr = lambda q: crown(np.clip(q, -a, a)) + 0.10 - 0.30 * np.maximum(np.abs(q) - a, 0)
        mat = np.stack([np.stack([0 * w + q, yr(q) + 0.16 - 0.42 * np.abs(w) ** 1.6, w * 0.52], 1) for q in x], 1)
        at.add(sheet(mat, (0, 1, 0), np.stack([np.broadcast_to(np.linspace(0, 1.2, 7)[:, None], (7, 15)), np.broadcast_to(x[None], (7, 15))], -1)), "wood", dapple(W.bark * 0.8, 0.3, 0.8, seed, W.moss_deep))
        for i in (0, -1):
            at.add(sheet(np.stack([mat[:, i], mat[:, i] * [1, 1, 0.5] - V(0, 0.14, 0)]), (-1 if i == 0 else 1, 0, 0)), "wood", W.bark * 0.35)
        for z, dy in ((-0.36, 0.0), (0.36, 0.0)):
            culm(at, (-a - 0.6, yr(-a - 0.4) + 0.06 + dy, z), (a + 0.6, yr(a + 0.4) + 0.06, z), 0.036, rng, W.old_cane, seg=6, bow=(0, -saddle * 0.9, 0))
        m = max(2, round(a * 2 / 0.95))
        for i in range(m + 1):                           # pins crossed over the ridge, longest at the ends, like horns
            q = -a - 0.25 + (2 * a + 0.5) * i / m
            e = 1.0 if i in (0, m) else 0.45
            lean = 0.22 * np.sign(q) * (i in (0, m))
            for z in (-1, 1):
                culm(at, (q + 0.04 * z, yr(q) - 0.24, 0.56 * z), (q - 0.03 * z + lean, yr(q) + 0.30 + 0.42 * e, -(0.16 + 0.34 * e) * z), 0.030, rng, W.old_cane, seg=5, step=0.3)
            tie(at, (q + lean * 0.4, yr(q) + 0.24, 0), (1, 0, 0), 0.05, 0.05, C.tarred * 1.4)
        for _ in range(int(3 + a * 2)):
            q = rng.uniform(-a, a)
            tuft(at, (q, yr(q) + 0.06, rng.uniform(-0.3, 0.3)), rng.uniform(0.16, 0.34), 14, rng)
    if not solid:
        for q, up in ((skin[::3, ::4], (0, 1, 0)), (np.stack([skin[-1], lip[-1], inner])[:, ::4], (0, -1, 0))):
            block(at.m, sheet(q, up).rot_y(at.yaw).at(at.p), both=True)
        return skin
    at.hull([(-a, y0, 0), (a, y0, 0)] + [(sx * ex * f, ye - thick * 0.5 + (0.0 if brow is None else 0.1), sz * ez * g) for sx in (-1, 1) for sz in (-1, 1) for f, g in ((0.98, 0.62), (0.7, 0.98))])
    return skin


def shingled(at, s, rng, course=0.27, wide=0.26, color=W.bark, moss=0.5, seed=0):
    """bark shingles, course over course, on one slope of a roof"""
    down = np.hypot(s.run, s.y0 - s.y1)
    n = max(3, round(down / course))
    A, B, nr, col, uvs = [], [], [], [], []
    for j in range(n):
        v0, v1 = max(0.0, (j - 0.22) / n), (j + 1) / n
        h0, h1 = s.half(v0), s.half(v1)
        k = max(1, round(2 * h1 / wide))
        cut = np.linspace(-1, 1, k + 1)
        cut[1:-1] += rng.uniform(-0.3, 0.3, k - 1) / k
        gap = 0.006 / max(h1, 0.05)
        v2 = v1 + rng.uniform(-0.016, 0.028, k) * (3 / max(down, 1)) + (0.012 if j == n - 1 else 0)
        off = (0.052 + rng.uniform(-0.012, 0.016, k))[:, None]
        proud = lambda x: s.p(x, v2) * (1 - off) + s.p(x, v2, 1.0) * off
        q = np.stack([s.p(cut[:-1] * h0, v0, 0.0), s.p(cut[1:] * h0, v0, 0.0), proud((cut[1:] - gap) * h1), proud((cut[:-1] + gap) * h1),
                      s.p((cut[1:] - gap) * h1, v2, 0.0), s.p((cut[:-1] + gap) * h1, v2, 0.0)], 1)
        A.append(q)
        t = rng.uniform(0.68, 1.22, (k, 1)) * (1 + V(0.04, 0, -0.04) * rng.uniform(-1, 1, (k, 1)))
        mid = q.mean(1)
        m = np.minimum(1.45 * moss, 0.9) * ease(-0.1, 0.65, cloud(mid, 0.5, seed) + 0.35 * cloud(mid, 2.1, seed + 1) + 0.12)[:, None]
        col.append((color * (1 - m) + W.moss * m) * t)
    x, v = np.linspace(-1, 1, 9), np.linspace(0, 1, 5)
    at.add(sheet(np.array([s.p(x * s.half(t), t, 0.004) for t in v]), (0, 1, 0)), "wood", color * 0.45)       # what shows between them
    q = np.concatenate(A)
    col = np.concatenate(col)
    N = len(q)
    n1 = norm(np.cross(q[:, 2] - q[:, 0], q[:, 1] - q[:, 0]))
    n1 *= np.where(n1[:, 1:2] < 0, -1, 1)
    e = norm(q[:, 3] - q[:, 0])
    pos = np.concatenate([q[:, :4], q[:, [3, 2, 4, 5]]], 1)
    nrm = np.concatenate([np.repeat(n1[:, None], 4, 1), np.repeat(e[:, None], 4, 1)], 1)
    l, w = np.linalg.norm(q[:, 3] - q[:, 0], axis=1), np.linalg.norm(q[:, 2] - q[:, 3], axis=1)
    o = 0 * l
    uv = np.stack([np.stack(p, 1) for p in ((o, o), (o, w), (l, w), (l, o), (o, o), (o, w), (o + 0.03, w), (o + 0.03, o))], 1) + rng.uniform(0, 6, (N, 1, 2))
    idx = (np.array([(0, 1, 2), (0, 2, 3), (4, 5, 6), (4, 6, 7)])[None] + np.arange(N)[:, None, None] * 8).reshape(-1, 3)
    p = Part(pos, nrm, uv, idx)
    f = p.idx
    bad = (np.cross(p.pos[f[:, 1]] - p.pos[f[:, 0]], p.pos[f[:, 2]] - p.pos[f[:, 0]]) * p.nrm[f[:, 0]]).sum(1) < 0
    p.idx[bad] = p.idx[bad][:, [0, 2, 1]]
    shade = np.tile([0.8, 0.8, 1.0, 1.0, 0.45, 0.45, 0.35, 0.35], N)
    at.add(p, "wood", np.repeat(col, 8, 0), shade=shade)


def bark_ridge(at, P, rng, r=0.13, ends=0.3, color=W.bark):
    """a roll of bark along a ridge, bound with cane, its ends turned up"""
    P = np.asarray(P, float).copy()
    t = np.linspace(0, 1, len(P))
    at.add(tube(P, lambda u: r * (1 + 0.05 * np.sin(u * 37)), 8, oval=(0.85, 1.25)), "wood", dapple(color * 0.75, 0.3, 0.7, r * 30, W.moss_deep))
    n = max(2, round(np.linalg.norm(P[-1] - P[0]) / 0.7))
    for i in range(1, n):
        q = np.array([np.interp(i / n, t, P[:, k]) for k in range(3)])
        d = np.array([np.interp(min(i / n + 0.02, 1), t, P[:, k]) for k in range(3)]) - q
        tie(at, q, d, r * 1.12, 0.05, C.tarred * 1.5)


def gable_shingles(at, half, run, y0, y1, rng, over=0.6, hollow=0.35, lift=0.22, sag=0.08, seed=0, moss=0.5, horn=0.45, solid=True):
    """a bark roof with its ridge along x and long soft eaves. y1: height over the wall. Returns the height of the roof at any z"""
    r = run + over
    t = run / r
    s = Slope(half + over, half + over, r, y0, y0 + (y1 - y0) / (t * (1 + hollow) - hollow * t * t), hollow, lift, sag)
    v = np.linspace(0, 1, 7)
    for f, i in ((at, 0), (at.sub((0, 0, 0), PI), 1)):
        shingled(f, s, rng, seed=seed + i, moss=moss)
        boards_under(f, s, rng, W.smoked, rafters=0.5)
        for k in (-1, 1):
            x = k * s.b
            f.add(beam(s.p(x - k * 0.02, v, -0.09), 0.05, 0.22, s.up()), "wood", tone(rng, W.post * 0.8))
            f.add(tube(s.p(x, v, 0.05), 0.05, 6), "paint", W.old_cane, wear=0.8)
    bark_ridge(at, s.p(np.linspace(-s.b - 0.05, s.b + 0.05, 13), 0.0) + V(0, 0.05, 0), rng)
    for k in (-1, 1):                                    # the bargeboards cross over the ridge
        for z in (-1, 1):
            culm(at, (k * (s.b + 0.03), y0 - 0.45, 0.42 * z), (k * (s.b + 0.10), y0 + horn, -0.36 * z), 0.045, rng, W.old_cane, seg=6, step=0.3)
        tie(at, (k * (s.b + 0.06), y0 + 0.06, 0), (1, 0, 0), 0.07, 0.06)
    if solid:                                            # a house with a room under it has home.under_roof() instead
        at.hull([(x, y0, 0) for x in (-s.b, s.b)] + [(x, s.y1, z) for x in (-s.b, s.b) for z in (-r, r)])
    height = lambda z: s.y(abs(z))
    height.slope = s
    return height


# ---------------------------------------------------------------- walls, floors, stairs


def stilt(at, x, z, top, rng, r=0.11, color=W.post, foot=True, deep=DEEP):
    """a post of whole trunk, a little crooked, on a flat stone"""
    q = rng.uniform(-0.03, 0.03, 2)
    p = tube([(x + q[0], deep, z), (x + q[0], 0.0, z + q[1]), (x, top * 0.55, z), (x, top, z)], [r * 1.15, r * 1.1, r, r * 0.92], 9)
    at.add(p, "wood", lambda w: tone(rng, color, 0.1) * (1 - 0.45 * ease(0.9, 0.0, w[:, 1:2])) + W.moss_deep * 0.35 * ease(0.8, 0.0, w[:, 1:2]))
    if foot:
        at.add(pebble(r * 2.3, rng.integers(1 << 30), (1, 0.55, 1)).move(x, 0.0, z), "stone", tone(rng, W.stone, 0.15))
    at.post((x, min(deep, 0) if deep < 0 else 0, z), r * 1.05, top - min(deep, 0))


def deck(at, x0, x1, z0, z1, y, rng, wide=0.21, along="z", color=W.plank, solid=0.18, under=True):
    """a floor of planks whose ends do not quite agree"""
    l = (x1 - x0) if along == "z" else (z1 - z0)
    n = max(2, round(l / wide))
    for i in range(n):
        u, e = (i + 0.5) * l / n, rng.uniform(-0.05, 0.05, 2)
        if along == "z":
            p = box(l / n - 0.012, 0.05, z1 - z0 + e[0] - e[1], 0.0, skip="-y", div=(1, 1, 2)).move(x0 + u, y - 0.025 + rng.uniform(-0.007, 0.004), (z0 + z1) / 2 + (e[0] + e[1]) / 2)
        else:
            p = box(x1 - x0 + e[0] - e[1], 0.05, l / n - 0.012, 0.0, skip="-y", div=(2, 1, 1)).move((x0 + x1) / 2 + (e[0] + e[1]) / 2, y - 0.025 + rng.uniform(-0.007, 0.004), z0 + u)
        at.add(p.shift_uv(rng.uniform(0, 5), i * 0.31), "wood", tone(rng, color, 0.18))
    if under:
        at.add(sheet([[(x0, y - 0.052, z0), (x1, y - 0.052, z0)], [(x0, y - 0.052, z1), (x1, y - 0.052, z1)]], (0, -1, 0)), "wood", color * 0.6)
    if solid:
        at.solid(((x0 + x1) / 2, y - solid / 2, (z0 + z1) / 2), (x1 - x0, solid, z1 - z0))


def flight(at, w, top, run, rng, n=None, rails=(True, True), color=W.plank):
    """an open wooden stair: from `top` at z 0 down to the ground at z = run"""
    n = n or round(top / 0.23)
    a = np.arctan2(top, run)
    for k in (-1, 1):
        at.add(beam([(k * w / 2, top - 0.10, -0.05), (k * w / 2, -0.12, run + 0.02)], 0.075, 0.2, (0, np.cos(a), np.sin(a))), "wood", tone(rng, W.post))
    for i in range(1, n):
        y = top * (n - i) / n
        z = run * i / n
        at.add(box(w + 0.03, 0.05, 0.30, 0.0, grain=0, div=(3, 1, 1)).shift_uv(rng.uniform(0, 5), 0).bend(lambda p: p - V(0, 0.014, 0) * (np.cos(p[:, :1] / w * PI))).move(rng.uniform(-0.01, 0.01), y - 0.025, z), "wood",
               tone(rng, color, 0.16))
    l = np.hypot(top, run + 0.12)
    at.solid((0, top / 2 - 0.1 * np.cos(a), (run + 0.12) / 2 - 0.1 * np.sin(a)), (w, 0.2, l), 0.0, a)
    for k, on in zip((-1, 1), rails):
        if on:
            x = k * (w / 2 + 0.03)
            for z, y in ((0.05, top - 0.05), (run - 0.08, 0.05)):
                culm(at, (x, y - 0.25, z), (x, y + 0.9, z), 0.038, rng, seg=6, step=0.33)
                tie(at, (x, y + 0.84, z), (0, -np.sin(a), np.cos(a)), 0.034)
            culm(at, (x, top + 0.82, -0.02), (x, 0.80, run + 0.05), 0.032, rng, seg=6)
            culm(at, (x, top + 0.40, 0.0), (x, 0.42, run), 0.022, rng, W.old_cane, seg=5)
            at.solid((x, top / 2 + 0.42, run / 2), (0.07, 0.85, np.hypot(top, run)), 0.0, a)


def paper_window(s, x, y, w, h, rng, light=0.8, blind_=0.0, color=W.post, glow=0.24):
    """a small warm window with a bamboo sill and a blind half rolled down in front of it"""
    window(s, x, y, w, h, rng, glow=glow, color=color, light=light)
    culm(s, (x - w / 2 - 0.2, y - 0.03, 0.10), (x + w / 2 + 0.2, y - 0.03, 0.10), 0.03, rng, seg=6, step=0.3)
    if blind_:
        blind(s.sub((0, 0, 0.09)), x, y + h + 0.12, w + 0.14, h * blind_, rng)


def moon_window(s, x, y, r, rng, light=0.8, glow=0.24, bars=5, color=W.post):
    """a round window: paper in a hoop of bent bamboo"""
    a = np.linspace(0, TAU, 33)
    disc = Part(np.vstack([[x, y, 0.02], np.stack([x + np.cos(a) * r, y + np.sin(a) * r, 0 * a + 0.02], 1)]), np.tile([0, 0, 1], (34, 1)), np.vstack([[0, 0], np.stack([np.cos(a) * r, np.sin(a) * r], 1)]), [(0, i, i + 1) for i in range(1, 33)])
    s.add(disc, "paper", W.paper, glow=glow, phase=rng.uniform())
    for q, w, z, c in ((r + 0.04, 0.05, 0.035, color), (r + 0.13, 0.034, 0.03, W.cane)):
        s.add(tube(np.stack([x + np.cos(a[:-1]) * q, y + np.sin(a[:-1]) * q, 0 * a[:-1] + z], 1), w, 6, closed=True, up=(0, 0, 1)), "paint" if c is W.cane else "wood", c, wear=0.7)
    for i in range(1, bars):
        d = -r + 2 * r * i / bars
        e = np.sqrt(r * r - d * d)
        s.add(box(0.022, 2 * e, 0.024).move(x + d, y, 0.036), "wood", color * 0.8)
        if i % 2:
            s.add(box(2 * e, 0.022, 0.024).move(x, y + d, 0.030), "wood", color * 0.8)
    if light:
        s.lamp("window", (x, y, 0.5), energy=light, reach=5.0)


def screen_door(s, x, y, w, h, rng, glow=0.2, cloth_=True):
    """two sliding screens of paper over woven cane; faded indigo hangs in the upper half"""
    for k in (-1, 1):
        s.add(tube([(x + k * (w / 2 + 0.05), y, 0), (x + k * (w / 2 + 0.05), y + h + 0.05, 0)], 0.075, 8), "wood", tone(rng, W.post))
        xx, z, ww = x + k * w / 4, -0.03 - 0.03 * (k > 0), w / 2 + 0.02
        s.add(sheet([[(xx - ww / 2, y + h * 0.36, z), (xx + ww / 2, y + h * 0.36, z)], [(xx - ww / 2, y + h, z), (xx + ww / 2, y + h, z)]], (0, 0, 1)), "paper", W.paper, glow=glow, phase=rng.uniform())
        weave(At(s.m, s.point((xx, 0, z)), s.yaw), (-ww / 2, ww / 2), (y + 0.04, y + h * 0.36), rng, 0.09, color=W.split * 0.8)
        for e in (-1, 1):
            s.add(box(0.05, h, 0.04).move(xx + e * (ww / 2 - 0.025), y + h / 2, z + 0.012), "wood", W.cypress)
        for e in (0.02, 0.36, 0.98):
            s.add(box(ww, 0.05, 0.04).move(xx, y + h * e, z + 0.012), "wood", W.cypress)
        for i in range(1, 4):
            s.add(box(ww, 0.016, 0.022).move(xx, y + h * (0.36 + 0.155 * i), z + 0.008), "wood", W.cypress)
        s.add(box(0.016, h * 0.62, 0.022).move(xx, y + h * 0.68, z + 0.008), "wood", W.cypress)
    s.add(tube([(x - w / 2 - 0.2, y + h + 0.06, 0.01), (x + w / 2 + 0.2, y + h + 0.06, 0.01)], 0.075, 8), "wood", W.post)
    s.add(box(w + 0.16, 0.06, 0.2, grain=0).move(x, y + 0.02, 0.0), "wood", W.post)
    if cloth_:
        curtain(s, x, y + h - 0.02, w, h * 0.30, rng)


def doorway(s, x, w, h, rng, y=0.0, cloth_=0.2, color=W.faded):
    """the frame of such a door without its screens, for a house one can enter: they are made by celadon_rooms.slides()"""
    for k in (-1, 1):
        s.add(box(0.13, h + 0.05, 0.07).move(x + k * (w / 2 + 0.045), y + h / 2, 0.02), "wood", tone(rng, W.post))
    s.add(tube([(x - w / 2 - 0.2, y + h + 0.05, 0.03), (x + w / 2 + 0.2, y + h + 0.05, 0.03)], 0.065, 8), "wood", W.post)
    s.add(box(w + 0.02, 0.05, 0.26, grain=0).move(x, y + 0.02, -0.05), "wood", W.post)
    s.add(box(w + 0.02, 0.04, 0.16, grain=0).move(x, y + h, -0.08), "wood", W.post * 0.8)
    if cloth_:
        curtain(s, x, y + h - 0.02, w, h * cloth_, rng, color)


def curtain(s, x, y, w, h, rng, color=W.faded, n=3, z=0.14):
    """short lengths of indigo over a door, white where the wax was"""
    cane(s, (x - w / 2 - 0.1, y, z), (x + w / 2 + 0.1, y, z), 0.016, rng)
    for i in range(n):
        ww = w / n
        cloth(s.sub((0, 0, z)), x - w / 2 + (i + 0.5) * ww, y, ww * 0.97, h * rng.uniform(0.95, 1.05), lambda p, y=y: dyed(p, y, h, color), rng, 0.25)


def dyed(p, top, h, color=W.indigo):
    """indigo that has seen many summers: darker above, a pale band near the foot"""
    v = np.clip((top - p[:, 1]) / h, 0, 1)
    k = (0.35 * v + 0.45 * np.exp(-((v - 0.8) / 0.07) ** 2))[:, None]
    return np.asarray(color) * (1 - k) + W.pale * k


def round_beam(at, a, b, r, rng, color=W.post, seg=8, bow=0.0):
    a, b = V(*a), V(*b)
    at.add(tube([a, (a + b) / 2 - V(0, bow, 0), b], [r, r * 0.97, r * 0.94], seg), "wood", tone(rng, color, 0.1))


# ---------------------------------------------------------------- pots


SHAPES = {
    "bowl": [(0, 0), (0.42, 0), (0.42, 0.10), (0.80, 0.34), (0.97, 0.62), (1.0, 0.72), (0.95, 0.72), (0.76, 0.40), (0.40, 0.18), (0, 0.14)],
    "plate": [(0, 0), (0.5, 0), (0.52, 0.06), (0.9, 0.16), (1.0, 0.22), (0.97, 0.24), (0.55, 0.12), (0, 0.10)],
    "jar": [(0, 0), (0.60, 0), (0.70, 0.10), (0.96, 0.62), (1.0, 0.95), (0.90, 1.30), (0.62, 1.52), (0.52, 1.60), (0.58, 1.72), (0.48, 1.72), (0.42, 1.55), (0, 1.5)],
    "vase": [(0, 0), (0.52, 0), (0.56, 0.12), (0.94, 0.80), (1.0, 1.20), (0.82, 1.62), (0.42, 2.0), (0.32, 2.35), (0.36, 2.70), (0.56, 2.92), (0.48, 2.92), (0.27, 2.60), (0, 2.5)],
    "gourd": [(0, 0), (0.6, 0), (0.92, 0.36), (1.0, 0.72), (0.82, 1.15), (0.44, 1.42), (0.56, 1.70), (0.60, 1.92), (0.44, 2.18), (0.22, 2.36), (0.24, 2.6), (0.16, 2.6), (0, 2.4)],
    "cup": [(0, 0), (0.5, 0), (0.55, 0.12), (0.88, 0.5), (1.0, 1.2), (0.93, 1.2), (0.8, 0.55), (0.45, 0.24), (0, 0.2)],
}


def pot(at, kind, r, rng, glaze="celadon", p=(0, 0, 0), seg=14, seams=0, wear=0.06, tilt=0.0):
    """a piece of Su's: celadon, white, or blue on white. seams: how many cracks have been mended with gold"""
    prof = np.array(SHAPES[kind]) * r
    fine = [prof[0]]
    for a, b in zip(prof[:-1], prof[1:]):
        k = max(1, int(np.linalg.norm(b - a) / (r * ((0.17 if seg > 10 else 0.30) if glaze == "blue" else 0.6))))
        fine += [a + (b - a) * (i + 1) / k for i in range(k)]
    body = lathe(np.array(fine), seg, 1.1)
    top = prof[:, 1].max()
    f = rng.uniform(0, 9)
    if glaze == "blue":
        def paint(q):
            v, a = q[:, 1] / top, np.arctan2(q[:, 2], q[:, 0])
            lines = np.maximum(np.exp(-((v - 0.12) / 0.03) ** 2), np.exp(-((v - 0.90) / 0.035) ** 2))
            swirl = ease(0.10, 0.55, np.sin(a * 3 + f + 2 * np.sin(v * 9)) * np.sin(v * 13 + a + f)) * ease(0.2, 0.3, v) * ease(0.85, 0.75, v)
            k = np.clip(lines + swirl, 0, 1)[:, None] * 0.9
            return W.white * (1 - k) + W.blue * k
    elif glaze == "white":
        paint = lambda q: np.tile(W.white, (len(q), 1))
    else:
        deep = rng.uniform(0.0, 0.8)
        paint = lambda q: (W.celadon * (1 - deep) + W.glaze * deep) * (0.72 + 0.4 * ease(0, 0.3, q[:, 1:2] / top)) + W.earth * 0.4 * ease(0.06, 0.0, q[:, 1:2] / top)
    col = paint(body.pos)
    turn = rot((0.3, 0, 1), tilt)
    at.add(body.turn(turn).at(p), "paint", col, wear=wear)
    out = prof[1:np.argmax(prof[:, 1]) + 1]
    for i in range(seams):
        v = np.linspace(rng.uniform(0.0, 0.3), rng.uniform(0.8, 1.0), 9)
        a = f + i * 2.1 + np.cumsum(rng.normal(0, 0.16, 9))
        n = np.linspace(0, 1, len(out))
        rr, yy = np.interp(v, n, out[:, 0]) + r * 0.012, np.interp(v, n, out[:, 1])
        at.add(tube(np.stack([np.cos(a) * rr, yy, np.sin(a) * rr], 1), r * 0.022, 4).turn(turn).at(p), "metal", W.gold, wear=0.1)


def shelf_of(at, w, rng, big=0.13, kinds=("bowl", "jar", "vase", "cup", "plate", "gourd"), glazes=("celadon", "blue", "celadon", "white", "blue"), gold=0.2, deep=0.0):
    """pots side by side from (0, 0) to the right"""
    x = 0.04
    while x < w - 0.12:
        k = kinds[rng.integers(len(kinds))]
        r = big * rng.uniform(0.62, 1.0) * {"plate": 1.15, "cup": 0.5, "vase": 0.72, "gourd": 0.72, "jar": 0.95, "bowl": 0.95}[k]
        if x + 2 * r > w:
            break
        g = glazes[rng.integers(len(glazes))]
        n = 3 if k in ("bowl", "cup") and rng.uniform() < 0.5 else 1
        for i in range(n):
            pot(at, k, r * (1 - 0.03 * i), rng, g, (x + r, i * r * 0.30, rng.uniform(-deep, deep)), 10, seams=1 if rng.uniform() < gold and n == 1 else 0)
        x += 2 * r + rng.uniform(0.01, 0.06)


def water_jar(at, r, rng, lid=True):
    """a big glazed jar for rain, a wooden lid and a gourd ladle on it"""
    pot(at, "jar", r, rng, "celadon", seg=18, wear=0.35)
    if lid:
        at.add(lathe([(0, 0), (r * 0.66, 0), (r * 0.66, 0.03), (0, 0.035)], 14).move(0, r * 1.72, 0), "wood", W.post)
        at.add(box(0.07, 0.05, r * 0.9).move(0, r * 1.72 + 0.05, 0), "wood", W.post)
    at.post((0, 0, 0), r, r * 1.7)


def stool(at, rng, h=0.40, r=0.16):
    at.add(lathe([(0, h - 0.045), (r, h - 0.045), (r * 1.03, h - 0.02), (r * 0.97, h), (0, h - 0.008)], 14, 0.5), "wood", W.plank)
    for i in range(3):
        a = i * TAU / 3 + 0.4
        cane(at, (np.sin(a) * r * 1.05, 0, np.cos(a) * r * 1.05), (np.sin(a) * r * 0.6, h - 0.04, np.cos(a) * r * 0.6), 0.02, rng, W.old_cane, 6)


def river_lantern(at, rng, r=0.17, h=0.3, light=1.0, reach=7.5, drop=0.12):
    """the valley's lantern: squat, oiled paper on bamboo hoops, an indigo tassel; hangs from its origin"""
    paper_lantern(at.m, at.point((0, 0, 0)), r, h, ribs=6, seg=14, phase=rng.uniform(), string=drop, energy=light, reach=reach)


# ---------------------------------------------------------------- the arrival: a landing, a post, a hook


def float_post():
    """leans out over the lake: from its iron hook the first world hangs. The origin is where the post meets the deck"""
    m, rng, h = build("float_post", 1)
    foot, tip = V(-0.52, 0, -0.10), V(-0.30, 3.05, 0.12)
    P = curve([foot + V(-0.14, -5.2, -0.1), foot + V(-0.05, -1.5, -0.04), foot, V(-0.47, 1.6, -0.02), tip], 6)
    post = tube(P, lambda t: 0.155 - 0.045 * t + 0.006 * np.sin(t * 31), 11)
    h.add(worn(post, 0.03, 1.6, 3), "wood", lambda p: tone(rng, W.post, 0.02) * (1 - 0.4 * ease(1.0, -0.6, p[:, 1:2])) + W.moss_deep * 0.5 * ease(0.8, -0.3, p[:, 1:2]))
    h.add(lathe([(0.112, 0), (0.06, 0.06), (0, 0.075)], 11).rot_z(-0.10).at(tip), "wood", W.plank * 1.05)
    # the arm: a bough that grew that way, pinned through and stayed with rope
    arm = curve([V(-0.44, 2.36, -0.03), V(-0.36, 2.62, 0.18), V(-0.16, 2.74, 0.52), V(0.0, 2.70, 0.86), V(0.05, 2.69, 1.02)], 6)
    h.add(tube(arm, lambda t: 0.078 - 0.026 * t, 9), "wood", tone(rng, W.cypress * 1.25, 0.05))
    for y, r in ((2.33, 0.125), (2.47, 0.122)):
        tie(h, V(-0.45 + (y - 2.3) * 0.12, y, 0.0), (0.12, 1, 0.08), r, 0.075, W.cord * 0.8)
    h.add(laid_rope(hang(tip - V(0, 0.22, 0), (0.0, 2.77, 0.90), 0.05, 26), 0.017), "rope", W.cord * 0.8)
    tie(h, tip - V(0, 0.22, 0), (0.1, 1, 0.1), 0.115, 0.06, W.cord * 0.8)
    tie(h, (0.0, 2.70, 0.90), (0.05, 0, 1), 0.056, 0.05, W.cord * 0.8)
    # the hook, hand-forged: down through the wood, round, and up to a curl
    H = V(0.0, 2.34, 0.88)
    hook = curve([H + V(0, 0.44, 0), H + V(0, 0.30, 0), H + V(0.005, 0.17, 0.0), H + V(0.062, 0.085, 0), H + V(0.045, 0.012, 0), H + V(-0.012, 0.0, 0), H + V(-0.062, 0.04, 0), H + V(-0.074, 0.10, 0), H + V(-0.095, 0.115, 0)], 5)
    h.add(tube(hook, lambda t: 0.021 - 0.010 * max(t - 0.6, 0) / 0.4, 8), "metal", C.iron * 2.2, wear=0.75)
    h.add(lathe([(0, 0), (0.05, 0), (0.05, 0.012), (0.02, 0.022), (0, 0.022)], 10).at(H + V(0, 0.41, 0)), "metal", C.iron * 2, wear=0.8)
    # what years of boats have left on it
    coil_ = h.sub((-0.52, 1.18, -0.02))
    for i in range(4):
        r = 0.158 + 0.012 * (i % 2)
        a = np.linspace(0, TAU, 17)[:-1]
        coil_.add(tube(np.stack([np.cos(a) * r, 0.035 * i + 0.03 * np.sin(a + i * 2), np.sin(a) * r], 1), 0.018, 6, closed=True), "rope", tone(rng, W.cord * 0.75, 0.1))
    coil_.add(laid_rope(curve([(0.1, 0.05, 0.13), (0.16, -0.2, 0.16), (0.12, -0.55, 0.17), (0.15, -0.8, 0.15)], 9), 0.017), "rope", W.cord * 0.75)
    for i, (a, y) in enumerate(((0.4, -0.9), (2.2, -1.0), (4.1, -0.85))):
        tuft(h, (-0.56 + np.sin(a) * 0.17, y, -0.1 + np.cos(a) * 0.17), 0.5, 7, rng, W.reed, 0.3)
    h.post((-0.50, -1.0, -0.06), 0.15, 3.9)
    h.mark("hook", H + V(-0.004, 0.02, 0), 0.0)
    return m.save(rays=48, far=1.0, floor=None)


def mooring(at, x, z, top, rng, r=0.13, rope=True, deep=-4.6):
    """a pile in the water with a rope groove worn round it"""
    q = rng.uniform(-0.06, 0.06, 2)
    P = [(x + q[0] * 2, deep, z + q[1] * 2), (x + q[0], 0, z + q[1]), (x, top * 0.7, z), (x, top, z)]
    at.add(worn(tube(P, [r * 1.12, r * 1.04, r, r * 0.93], 10), 0.012, 2.0, int(x * 10 + z)), "wood", lambda p: tone(rng, W.post, 0.02) * (1 - 0.5 * ease(0.9, 0.1, p[:, 1:2])) + W.moss_deep * 0.45 * ease(1.0, 0.1, p[:, 1:2]))
    at.add(lathe([(r * 0.93, 0), (r * 0.6, 0.05), (0, 0.075)], 10).move(x, top, z), "wood", W.plank * tone(rng, 1.0, 0.1))
    if rope:
        tie(at, (x, top - 0.24, z), (0, 1, 0), r * 0.96, 0.07, W.cord * 0.75)
    at.post((x, -1.5, z), r, top + 1.5)


def landing():
    """12 m from the shore out over the lake: worn stones first, then planks. y 0 is the water, the origin the shore end, it runs to -z"""
    m, rng, h = build("landing", 2)
    D = 1.12                                             # height of the deck
    # the stone part: a quay of old blocks, two of them sunk
    HX, Z1 = 1.75, 4.4
    h.add(box(2 * HX - 0.24, 3.6, Z1 + 1.4, skip="-y").move(0, D - 1.92, Z1 / 2 - 0.7), "stone", W.stone_dark * 0.5)
    for f, w in ((h.sub((-HX, 0, Z1)), 2 * HX), (h.sub((HX, 0, Z1), PI / 2), Z1 + 1.4), (h.sub((-HX, 0, -1.4), -PI / 2), Z1 + 1.4)):
        p, col = rubble(rng, w, D + 1.5, 0.42, W.stone)
        p.pos[:, 1] -= 1.6
        damp = ease(0.75, 0.0, p.pos[:, 1:2])
        f.add(p.move(0, 0, -0.06), "stone", col * (1 - 0.45 * damp) + W.moss_deep * 0.5 * damp)
    z = -1.35
    row = 0
    while z < Z1 - 0.05:                                 # flagstones, no two alike
        l = min(rng.uniform(0.55, 0.85), Z1 - z)
        if Z1 - z - l < 0.35:
            l = Z1 - z
        cuts = np.concatenate([[-HX - 0.05], np.sort(rng.uniform(-0.3, 0.3, 2) + [-0.6, 0.6]), [HX + 0.05]])
        for a, b in zip(cuts[:-1], cuts[1:]):
            low = -0.05 if row == 5 and a < -1 else 0.0
            p = box(b - a - 0.03, 0.24, l - 0.03, 0.035, div=(2, 1, 2))
            p = worn(p, 0.022, 1.4, int(row * 7 + a * 10))
            h.add(p.rot_x(rng.uniform(-0.012, 0.012)).rot_z(rng.uniform(-0.012, 0.012) + low * 0.8).shift_uv(rng.uniform(0, 5), rng.uniform(0, 5)).move((a + b) / 2, D - 0.12 + low + rng.uniform(-0.012, 0.012), z + l / 2), "stone",
                  dapple(tone(rng, W.stone_light, 0.13), 0.30, 0.9, row + a, W.moss))
        z += l
        row += 1
    h.solid((0, D - 1.9, Z1 / 2 - 0.7), (2 * HX + 0.1, 3.8, Z1 + 1.4))
    for x, zz, n in ((-1.6, 1.0, 12), (1.62, 2.6, 16), (-0.55, 0.2, 7), (1.55, -0.6, 14), (-1.66, 3.5, 13)):
        tuft(h, (x, D - 0.02, zz), 0.24, n, rng, W.reed, 0.8, 0.009)
    # the planks
    X = 1.32
    Z2 = 12.0
    bents = (5.6, 7.7, 9.8, 11.75)
    for i, b in enumerate(bents):
        for k in (-1, 1):
            tall = {(1, 1): 2.05, (3, -1): 1.72, (2, -1): 1.9}.get((i, k))
            if tall:
                mooring(h, k * (X + 0.16), b, tall, rng)
            else:
                mooring(h, k * (X - 0.12), b, D - 0.2, rng, rope=False)
        round_beam(h, (-X - 0.34, D - 0.26, b + 0.16), (X + 0.34, D - 0.26, b + 0.16), 0.095, rng)
        tie(h, (-X - 0.14, D - 0.26, b + 0.14), (1, 0, 0), 0.10, 0.07)
        round_beam(h, (-X, D - 0.4, b - 0.12), (X, -0.9, b - 0.12), 0.055, rng, W.post * 0.8, 6)
    for x in (-0.95, 0.0, 0.95):
        round_beam(h, (x, D - 0.115, 4.2), (x * 1.01, D - 0.115, Z2 + 0.06), 0.085, rng, W.post * 0.85, 7)
    z = 4.42
    i = 0
    while z < Z2:
        w = rng.uniform(0.17, 0.25)
        e = rng.uniform(-0.09, 0.09, 2)
        fresh = i in (9, 21)
        sag = 0.018 * np.sin((z - 4.4) / 2.1 * PI) ** 2
        p = box(2 * X + e[0] - e[1], 0.055, w - 0.014, 0.0, grain=0, div=(3, 1, 1)).shift_uv(rng.uniform(0, 5), i * 0.31)
        h.add(p.rot_x(rng.uniform(-0.02, 0.02)).rot_y(rng.uniform(-0.006, 0.006)).move((e[0] + e[1]) / 2, D - 0.028 - sag + rng.uniform(-0.007, 0.007), z + w / 2), "wood", tone(rng, W.split * 0.85 if fresh else W.plank, 0.17))
        z += w
        i += 1
    h.solid((0, D - 0.1, (4.3 + Z2) / 2), (2 * X, 0.2, Z2 - 4.3 + 0.1))
    # a low rail on one side, only where one would lean
    a, b = (X + 0.16, D, 5.6), (X + 0.16, D, 7.7)
    culm(h, (X + 0.14, D - 0.5, 5.6), (X + 0.16, D + 0.95, 5.6), 0.045, rng, W.old_cane, step=0.3)
    culm(h, (X + 0.15, D + 0.84, 5.35), (X + 0.06, D + 0.80, 7.95), 0.040, rng, W.old_cane)
    culm(h, (X + 0.15, D + 0.42, 5.5), (X + 0.05, D + 0.44, 7.8), 0.026, rng, W.old_cane, seg=6)
    for p in ((X + 0.15, D + 0.84, 5.6), (X + 0.08, D + 0.80, 7.7)):
        tie(h, p, (0, 0, 1), 0.043)
    h.solid((X + 0.15, D + 0.45, 6.65), (0.08, 0.9, 2.5))
    h.add(laid_rope(hang((X + 0.1, 1.80, 7.7), (X - 0.08, D + 0.07, 11.4), 0.10, 44), 0.022), "rope", W.cord * 0.75)
    # the small lamp: a bent bamboo whose tip carries a lantern, on the shore side of the planks
    L = V(-1.52, D, 4.05)
    h.add(found_stone((0.24, 0.22, 0.22), 4).at(L + V(0, 0.02, 0)), "stone", W.stone)
    P = curve([L + V(0, 0, 0), L + V(0.0, 0.9, 0.02), L + V(0.05, 1.65, 0.08), L + V(0.22, 2.02, 0.22), L + V(0.44, 2.02, 0.40)], 6)
    h.add(tube(P, lambda t: 0.036 - 0.016 * t, 8), "paint", lambda p: tone(rng, W.cane, 0.02) * (1 - 0.3 * (np.abs((p[:, 1:2] * 2.7) % 1 - 0.5) < 0.06)), wear=0.7)
    river_lantern(h.sub(L + V(0.44, 2.0, 0.40)), rng, 0.17, 0.30, light=1.3, reach=9)
    h.post(L, 0.12, 2.0)
    # a basket, a coiled rope, and a jar somebody uses as an anchor
    basket_at(m, h.point((-1.28, D, 3.2)), 0.20, 0.26)
    coil(h.sub((0.86, D, 10.9)), 0.21, 4, 0.02, W.cord * 0.8)
    pot(h.sub((1.38, D - 0.01, 3.55)), "jar", 0.19, rng, "celadon", wear=0.3)
    for i in range(3):                                   # reeds stuck in the jar
        tuft(h, (1.38, D + 0.28, 3.55), 0.75, 7, rng, W.reed, 0.35, 0.007, 0.7)
    for x, zz, n, tall in ((-2.0, 3.2, 26, 1.5), (-2.25, 4.6, 24, 1.8), (2.05, 4.1, 26, 1.6), (2.2, 2.4, 20, 1.3), (-1.95, 6.3, 16, 1.5), (-1.9, 1.6, 20, 1.2), (2.35, 5.2, 14, 1.7)):
        for q in range(3):
            tuft(h, (x + rng.normal(0, 0.2), -0.3, zz + rng.normal(0, 0.25)), tall * rng.uniform(0.8, 1.15) + 0.3, n // 3 + 2, rng, W.reed, 0.42, 0.014, 0.8)
    h.mark("end", (0.35, D, 10.7), 0.0)
    h.mark("post", (-1.32, D, Z2 - 0.42), 0.0)
    h.mark("lamp", L + V(0.44, 1.75, 0.40), 0.0)
    h.mark("boat", (-2.6, 0.0, 9.0), 0.0)
    h.mark("shore", (0.0, D, -0.9), 0.0)
    return m.save(rays=40, far=1.6, floor=None)


# ---------------------------------------------------------------- the ferry


def _ferry_lines():
    """its hull, the pin on the stern that carries the oar, and where the hands of whoever rows take hold of it"""
    H = Hull(9.4, lambda t: 1.06 * np.clip(np.sin(PI * (0.17 + 0.66 * t)), 0, 1) ** 0.55, lambda t: -0.20 + 0.66 * ease(0.66, 1.06, t) + 0.52 * ease(0.27, -0.06, t),
             lambda t: 0.40 + 0.52 * ease(0.55, 1.05, t) + 0.42 * ease(0.34, -0.05, t), [(0.0, 0.0), (0.80, 0.01), (0.90, 0.24), (0.96, 0.62), (1.0, 1.0)], 0.75)
    return H, V(0.36, H.sheer(0.0) + 0.08, 4.62), V(0.06, H.at(0.1, 0.80)[1] + 1.0, 3.19)


def ferry_oar():
    """5 m: it goes about its pin, which is the origin, and is drawn as it lies at rest. The hands hold it at "hold" and "hold2" """
    m = Model("ferry_oar")
    rng = m.rng = np.random.default_rng(5)
    _, pin, a = _ferry_lines()
    a = a - pin
    d = norm(-a)
    m.add(tube([a, a * 0.4, V(0, 0, 0), d * 1.7], [0.026, 0.032, 0.038, 0.034], 8), "wood", W.plank * 1.15)
    side = norm(np.cross(d, (0.25, 1, 0)))
    q = [d * k for k in (1.55, 2.0, 2.8, 3.5)]
    ww = [0.045, 0.10, 0.135, 0.12]
    m.add(slab([p - side * w for p, w in zip(q, ww)], [p + side * w for p, w in zip(q, ww)], 0.035, rng=rng), "wood", W.plank)
    m.add(rod(a + d * 0.05 - side * 0.13, a + d * 0.05 + side * 0.13, 0.020, 7), "wood", W.post)
    m.add(tube(curve([a + d * 0.42, a + d * 0.42 + V(0.02, -0.16, 0.0), a + d * 0.42 + V(0.0, -0.34, 0.02)], 6), 0.010, 5), "rope", W.cord)
    m.mark("hold", a + d * 0.05)
    m.mark("hold2", a + d * 0.27)
    return m.save(rays=40, far=0.6, floor=None)


def ferry():
    """9.4 m, flat and patient: a low roof of reeds on hoops, a lantern at the bow. y 0 is the waterline, the bow at -z. The oar is ferry_oar"""
    m = Model("ferry")
    rng = m.rng = np.random.default_rng(5)
    H, pin, _ = _ferry_lines()
    oiled = lambda j, side: W.cypress * (1.05 if j < 3 else 1.35)
    H.skin(m, 4, 0.03, oiled, rng, n=18)
    for side in (-1, 1):                                 # rubbing strake and rail
        t = np.linspace(0, 1, 22)
        P = H.at(t, 1.0, side)
        m.add(beam(P + V(side * 0.02, 0.02, 0), 0.10, 0.055), "wood", W.plank * 1.05)
        m.add(tube(H.at(t[1:-1], 0.72, side) + V(side * 0.03, 0, 0), 0.028, 6), "paint", W.old_cane, wear=0.8)
    for t, w in ((0.0, 0.10), (1.0, 0.09)):              # square ends, as river boats have
        a, b = H.at(t, 0.0), H.at(t, 1.0)
        z = 1 if t == 0 else -1
        q = [[a * [-1, 1, 1], a], [b * [-1, 1, 1] + V(0, 0.06, 0), b + V(0, 0.06, 0)]]
        m.add(sheet(q, (0, 0, z)), "wood", W.cypress)
        m.add(sheet(np.array(q) - V(0, 0, z * 0.05), (0, 0, -z)), "wood", W.cypress * 0.8)
        m.add(beam([b * [-1.1, 1, 1] + V(0, 0.06, 0), b * [1.1, 1, 1] + V(0, 0.06, 0)], w, 0.09), "wood", W.post)
    F = 0.19                                             # the floor amidships
    n = 38
    for i in range(n):                                   # floor boards across; fore and aft decks a hand higher
        t = 0.03 + 0.94 * (i + 0.5) / n
        q = H.at(t, 0.80)
        raised = t < 0.25 or t > 0.74
        y = max(F, q[1]) if raised else F
        half = q[0] - 0.03
        m.add(box(2 * half, 0.035, 0.94 * 9.4 / n - 0.012, 0.0, skip="-y", grain=0).shift_uv(rng.uniform(0, 5), i * 0.31).move(0, y - 0.018 + rng.uniform(-0.003, 0.003), q[2]), "wood", tone(rng, W.plank * (1.06 if raised else 0.85), 0.13))
    for t in (0.25, 0.42, 0.58, 0.74):
        m.add(H.frame(t, 0.07, 0.06, 0.03, 1.0), "wood", W.post)
    # benches along the sides, under the roof
    for side in (-1, 1):
        m.add(slab([(side * 0.98, 0.52, 1.75), (side * 0.98, 0.52, -1.4)], [(side * 0.62, 0.52, 1.75), (side * 0.62, 0.52, -1.4)], 0.045, rng=rng), "wood", tone(rng, W.plank * 1.1))
        for z in (1.5, 0.2, -1.15):
            m.add(box(0.05, 0.34, 0.28).move(side * 0.76, 0.34, z), "wood", W.post)
    # the roof: three mats of reed over hoops, the middle one slid up, their edges bound
    base, wide = 0.42, 1.10
    def hoop(a, out, z):
        return np.stack([np.cos(a) * (wide + out), base + np.sin(a) ** 0.62 * (1.62 + out), 0 * a + z], -1)
    for k, (z0, z1, out) in enumerate(((2.35, 0.85, 0.0), (0.35, -1.0, 0.0), (1.15, 0.05, 0.05))):
        nu, nv = 14, 30
        a = np.linspace(0.02, PI - 0.02, nv + 1)
        rows = np.stack([hoop(a, out + 0.012 * np.sin(np.arange(nv + 1) * 2.1 + k) + 0.018 * (i % 2), z0 + (z1 - z0) * i / nu) for i in range(nu + 1)])
        outward = lambda p: (p - V(0, base + 0.3, 0)) * [1, 1, 0]
        q = sheet(rows, outward)
        m.add(q, "wood", lambda p, k=k: dapple(W.reed * 0.72 + W.thatch * 0.3, 0.22, 0.7, k * 2.0, W.thatch_wet)(p))
        m.add(sheet(rows * [0.975, 0.985, 1], lambda p: -outward(p)), "wood", W.thatch * 0.55)
        for z in (z0, z1):
            m.add(tube(hoop(np.linspace(0, PI, 25), out + 0.015, z), 0.030, 6), "paint", tone(rng, W.cane, 0.1), wear=0.7)
        m.add(straws(rows[0 if z0 > z1 else -1], V(0, -0.35, np.sign(z0 - z1)), V(0, 1, 0), 60, rng, (0.03, 0.11), 0.02), "leaf", W.straw * 0.7)
        m.add(straws(rows[-1], V(0, -0.35, np.sign(z1 - z0)), V(0, 1, 0), 60, rng, (0.03, 0.11), 0.02), "leaf", W.straw * 0.7)
    top = At(m)
    for x in (-0.78, -0.30, 0.30, 0.78):                 # poles laid along it, tied at every hoop
        a = np.arccos(x / wide)
        y = float(hoop(np.array([a]), 0.09, 0)[0, 1])
        culm(top, (x, y, 2.55), (x, y, -1.2), 0.026, rng, W.cane, seg=6)
        for z in (2.3, 1.1, 0.1, -0.95):
            tie(top, (x, y - 0.01, z), (0, 0, 1), 0.026, 0.03)
    for z in (2.33, 0.6, -0.98):                         # the hoops' feet
        for side in (-1, 1):
            culm(top, (side * 1.09, 0.22, z), (side * 1.10, 0.95, z), 0.035, rng, W.cane, seg=6, step=0.25)
    blind(At(m, (0, 0, 2.30)), 0, 1.93, 1.25, 0.42, rng)
    # bow: a crooked post with a lantern, a rope, the boat pole
    b = H.at(0.955, 0.86)
    P = curve([(0.0, b[1] - 0.1, b[2] + 0.12), (0.01, b[1] + 0.9, b[2] + 0.02), (0.0, b[1] + 1.35, b[2] - 0.10), (0.0, b[1] + 1.52, b[2] - 0.34)], 6)
    m.add(tube(P, lambda t: 0.042 - 0.018 * t, 8), "wood", W.post)
    tip = V(0, b[1] + 1.50, b[2] - 0.34)
    river_lantern(At(m, tip), rng, 0.155, 0.28, light=1.2, reach=8, drop=0.10)
    m.mark("lantern", tip - V(0, 0.24, 0))
    coil(At(m, (0.42, H.at(0.88, 0.8)[1], H.at(0.88, 0.8)[2])), 0.19, 4, 0.018, W.cord * 0.8)
    s = At(m)
    culm(s, (0.93, 0.98, 4.1), (1.02, 1.04, -3.6), 0.030, rng, W.green_cane, seg=7)
    for z in (2.4, -1.05):
        tie(s, (0.98, 0.99, z), (0, 0, 1), 0.04, 0.05)
    # stern: the pin of the oar, and where she stands
    y = H.at(0.1, 0.80)[1]
    m.add(rod(pin - V(0, 0.25, 0), pin + V(0, 0.09, 0), 0.026, 7), "wood", W.cypress)
    # what she keeps aboard
    k = At(m)
    pot(k, "jar", 0.17, rng, "celadon", (-0.62, y + 0.0, 3.15), wear=0.25)
    pot(k, "bowl", 0.085, rng, "blue", (-0.62, y + 0.30, 3.15), 12)
    basket_at(m, (0.66, F, 1.95), 0.18, 0.22)
    for j, x in enumerate((-0.80, 0.80)):                # cushions of indigo
        for z in (-0.6, 0.75):
            m.add(box(0.30, 0.07, 0.36, 0.03, div=(2, 1, 2)).rot_y(rng.uniform(-0.2, 0.2)).move(x, 0.555, z), "cloth", tone(rng, W.faded if (j + (z > 0)) % 2 else W.indigo * 1.3, 0.1))
    # collision: a floor, two low sides, the roof
    m.solid_box((0, F - 0.15, 0.1), (1.9, 0.3, 4.6))
    for t0, t1 in ((0.02, 0.25), (0.74, 0.98)):
        p0, p1 = H.at(t0, 0.80), H.at(t1, 0.80)
        m.solid_hull([(sx * q[0], max(F, q[1]) - dy, q[2]) for q in (p0, p1) for sx in (-1, 1) for dy in (0, 0.3)])
    for side_ in (-1, 1):
        for t0, t1 in ((0.03, 0.27), (0.27, 0.73), (0.73, 0.97)):
            p0, p1 = H.at(t0, 1.0, side_), H.at(t1, 1.0, side_)
            m.solid_hull([q + V(dx * side_, dy, 0) for q in (p0, p1) for dx in (-0.08, 0.04) for dy in (-0.45, 0.04)])
        m.solid_hull([(side_ * x, y_, z) for x, y_ in ((1.02, 0.7), (1.14, 0.7), (0.62, 1.86), (0.72, 1.95)) for z in (2.35, -1.0)])
        m.solid_box((side_ * 0.80, 0.42, 0.17), (0.36, 0.24, 3.15))
    m.solid_hull([(x, y_, z) for x, y_ in ((-0.74, 1.92), (0.74, 1.92), (0, 2.13), (0, 2.02)) for z in (2.35, -1.0)])
    m.mark("seat", (-0.80, 0.59, -0.6), -PI / 2)
    m.mark("bow", (0, H.at(0.84, 0.8)[1], H.at(0.84, 0.8)[2]), 0.0)
    m.mark("stand", (-0.17, y, 3.38), 0.0)
    m.mark("pin", pin)
    return m.save(rays=40, far=1.0, floor=None)


# ---------------------------------------------------------------- houses on posts


def drying_frame(at, x, z, yaw, w, tall, rng, pieces=3, color=W.indigo):
    """long cloths fresh from the vat, hung high to drip"""
    f = at.sub((x, 0, z), yaw)
    for k in (-1, 1):
        culm(f, (k * w / 2 * 1.06, -0.8, 0.0), (k * w / 2, tall + 0.35, 0), 0.05, rng, W.cane, step=0.45)
        culm(f, (k * w / 2 * 1.02, -0.3, 0.75), (k * w / 2, tall * 0.62, 0.03), 0.03, rng, W.old_cane, seg=5)
        f.post((k * w / 2, 0, 0), 0.07, tall)
    culm(f, (-w / 2 - 0.4, tall, 0), (w / 2 + 0.4, tall + 0.05, 0), 0.036, rng, W.cane, seg=6)
    for k in (-1, 1):
        tie(f, (k * w / 2, tall + 0.02, 0), (1, 0, 0), 0.052, 0.06)
    ww = w / pieces
    for i in range(pieces):
        h = tall * rng.uniform(0.66, 0.84)
        shade = (W.indigo * 0.75, W.faded, W.indigo * 1.2, W.pale * 0.85)[(i * 3 + int(w * 7)) % 4]
        cloth(f, -w / 2 + (i + 0.5) * ww, tall + 0.03, ww * 0.86, h, lambda p, h=h, c=shade: dyed(p, tall, h, c), rng, 0.8)


def flat_basket(at, rng, r=0.24):
    """a flat basket of drying things: tea, beans, slices of melon"""
    at.add(lathe([(0, 0.02), (r * 0.92, 0.02), (r, 0.07), (r * 1.03, 0.065), (r * 0.95, 0), (0, 0)], 16, 0.8), "rope", W.split * 0.85)


def tray(at, r, rng, fill):
    """a round winnowing tray with something spread on it to dry"""
    flat_basket(at, rng, r)
    n = 40
    a, q = rng.uniform(0, TAU, n), r * 0.82 * np.sqrt(rng.uniform(0, 1, n))
    for x, z in zip(np.cos(a) * q, np.sin(a) * q):
        at.add(icosphere(0).scale(0.030, 0.012, 0.024).rot_y(rng.uniform(0, 6)).move(x, 0.035, z), "leaf", tone(rng, fill, 0.25), glow=0.2)


def hens_basket(at, rng, r=0.36, h=0.42):
    """a cage of split bamboo, turned over something that clucks"""
    n = 13
    for i in range(n):
        a = i * TAU / n
        P = [V(np.cos(a) * r * k, y, np.sin(a) * r * k) for k, y in ((1.0, 0), (1.02, h * 0.45), (0.74, h * 0.86), (0.30, h))]
        at.add(tube(curve(P, 3), 0.009, 4), "paint", tone(rng, W.cane, 0.15), wear=0.8)
    for k, y in ((1.02, 0.04), (1.03, h * 0.42), (0.80, h * 0.80), (0.31, h)):
        a = np.linspace(0, TAU, 19)[:-1]
        at.add(tube(np.stack([np.cos(a) * r * k, 0 * a + y, np.sin(a) * r * k], 1), 0.012, 4, closed=True), "paint", W.cane, wear=0.8)


def corn(at, a, b, rng, n=9, color=W.straw):
    """bundles hung under the eave"""
    a, b = V(*a), V(*b)
    cane(at, a, b, 0.016, rng, W.old_cane)
    for i in range(n):
        p = a + (b - a) * (i + 0.5) / n
        l = rng.uniform(0.26, 0.40)
        at.add(lathe([(0.0, 0.02), (0.018, 0), (0.045, -l * 0.35), (0.06, -l * 0.8), (0.035, -l), (0, -l * 0.98)], 7, 2).scale(1, 1, 0.8).at(p), "rope", tone(rng, color, 0.2))


def bamboo_house_a():
    """the village kind: the family lives above, the buffalo, the wood and the hens below"""
    import celadon_rooms as rooms
    import home
    H_ = home.Home("bamboo_house_a", 21)
    m, rng, h = H_.m, H_.rng, H_.h
    hx, hz, F, T = 3.1, 2.0, 1.95, 3.95                  # half the room, floor, top of the walls
    PZ, PX = 1.55, 1.2                                   # the porch in front, and round the right end
    xs = (-hx, -1.05, 1.05, hx, hx + PX)
    for i, x in enumerate(xs):
        for z in (-hz, 0.15, hz, hz + PZ - 0.12):
            up = T - 0.12 if z <= hz and x <= hx else F + 0.1
            if abs(x) == hx and abs(z) == hz:             # the thatch comes down at the corners
                up = T - 0.42
            if z == 0.15 and x <= hx or z == hz and -hx < x < hx:            # nothing stands in the doorway or before a window
                up = F
            stilt(h, x, z, up, rng, 0.12 if up > F + 0.2 else 0.10)
    for z in (-hz, 0.15, hz, hz + PZ - 0.12):            # joists through the posts, their ends showing
        round_beam(h, (-hx - 0.36, F - 0.24, z), (hx + PX + 0.3, F - 0.22, z), 0.095, rng, bow=0.02)
    for x in xs:
        round_beam(h, (x, F - 0.13, -hz - 0.3), (x, F - 0.13, hz + PZ + 0.18), 0.07, rng, W.post * 0.9, 7)
    deck(h, -hx, hx + PX + 0.1, hz - 0.05, hz + PZ, F, rng)
    deck(h, hx - 0.02, hx + PX + 0.1, -hz, hz - 0.05, F, rng, along="x")
    h.solid((0, F - 0.12, 0), (2 * hx, 0.24, 2 * hz))
    h.add(sheet([[(-hx, F - 0.06, -hz), (hx, F - 0.06, -hz)], [(-hx, F - 0.06, hz), (hx, F - 0.06, hz)]], (0, -1, 0)), "wood", W.plank * 0.6)
    H_.r.add(sheet([[(-hx, F - 0.035, -hz), (hx, F - 0.035, -hz)], [(-hx, F - 0.035, hz), (hx, F - 0.035, hz)]], (0, 1, 0)), "wood", W.plank * 0.3)
    for x, a, b in ((-hx, -hz, 0.15), (hx + PX, 0.15, hz + PZ - 0.12)):    # braces, or it would walk away in a flood
        round_beam(h, (x, 0.35, a), (x, F - 0.35, b), 0.045, rng, W.post * 0.8, 6)
    # walls: woven bamboo between the posts, paper windows
    DW, DH = 1.5, 1.88                                    # the doorway
    front = [(-0.92 - DW / 2, 0.0, -0.92 + DW / 2, DH), (0.55, 0.72, 1.55, 1.42), (2.05, 0.85, 2.65, 1.35)]
    s = h.sub((0, F, hz))
    H = T - F
    weave(s, (-hx, hx), (0, H), rng, 0.18, front, damp=0.35)
    doorway(s, -0.92, DW, DH, rng)
    rooms.slides(H_, s, -0.92, 0.05, DW, DH - 0.05, rng)
    paper_window(s, 1.05, 0.72, 0.92, 0.68, rng, 0.9, 0.35)
    paper_window(s, 2.35, 0.86, 0.52, 0.48, rng, 0.0)
    back = [(-1.9, 0.75, -1.0, 1.4), (1.0, 0.75, 1.9, 1.4)]
    s = h.sub((0, F, -hz), PI)
    weave(s, (-hx, hx), (0, H), rng, 0.18, back, damp=0.35)
    paper_window(s, -1.45, 0.76, 0.84, 0.62, rng, 0.7)
    paper_window(s, 1.45, 0.76, 0.84, 0.62, rng, 0.0, 0.7)
    for k in (-1, 1):
        s = h.sub((k * hx, F, 0), k * PI / 2)
        weave(s, (-hz, hz), (0, H + 0.02), rng, 0.18, [(-0.45, 0.8, 0.45, 1.4)], damp=0.35)
        paper_window(s, 0.0, 0.8, 0.84, 0.6, rng, 0.6 if k < 0 else 0.0, 0.0 if k < 0 else 0.5)
    for y in (F + 0.05, F + 1.02, T - 0.06):             # split poles that hold the mats
        for z, k in ((hz, 1), (-hz, -1)):
            for a, b in (((-hx, -1.74), (-0.10, hx)) if z > 0 and y < T - 0.1 else ((-hx, hx),)):
                if not (z > 0 and y == F + 1.02):
                    culm(h, (a, y, z + k * 0.05), (b, y, z + k * 0.05), 0.034, rng, W.old_cane, seg=6)
        for x in (-hx, hx):
            culm(h, (x + 0.05 * np.sign(x), y, -hz), (x + 0.05 * np.sign(x), y, hz), 0.034, rng, W.old_cane, seg=6)
    home.hollow(h, hx + 0.05, hz + 0.05, F, T, [("front", -0.92, DW, DH)], 0.24)
    # the roof reaches out over the porch on bamboo posts of its own
    r = h.sub((0.25, 0, 0.42))
    since = {k: len(v) for k, v in m.bins.items()}
    skin = hood(r, hx + 0.35, hz + 0.45, 6.15, T + 0.12, rng, over=0.95, brow=(-1.45, 1.6, 0.66), seed=1.0, saddle=0.26, solid=False)
    for x in (-hx + 0.05, -1.95, 0.35, hx + 0.4, hx + PX):
        culm(h, (x, F - 0.05, hz + PZ - 0.12), (x + 0.02, (T + 0.12 if x == -1.95 else T - 0.25) if x < hx + 0.5 else F + 0.95, hz + PZ - 0.10), 0.055, rng, W.cane, step=0.36)
        h.post((x, F, hz + PZ - 0.12), 0.06, T - F - 0.2 if x < hx + 0.5 else 0.95)
    culm(h, (-hx - 0.3, T - 0.24, hz + PZ - 0.1), (hx + 0.75, T - 0.22, hz + PZ - 0.1), 0.05, rng, W.cane)
    zr = hz + PZ - 0.06
    rail(h, (-0.05, F, zr), (hx + PX, F, zr), rng, bars=0.16)
    rail(h, (hx + PX, F, zr), (hx + PX, F, -hz), rng, bars=0.16)
    rail(h, (-hx, F, zr), (-hx, F, hz + 0.1), rng, bars=0.16)
    flight(h.sub((-1.62, 0, hz + PZ)), 1.35, F, 2.25, rng)
    h.add(found_stone((0.8, 0.26, 0.42), 9).move(-1.62, 0.0, hz + PZ + 2.45), "stone", W.stone_light)
    rail(h, (-hx, F, zr), (-2.38, F, zr), rng, mid=True)
    # porch: a stool, a loom's worth of thread, trays, the good jar
    stool(h.sub((1.75, F, hz + 0.95)), rng, 0.38)
    stool(h.sub((2.35, F, hz + 0.75)), rng, 0.32, 0.14)
    water_jar(h.sub((-2.72, F, hz + 0.40)), 0.27, rng)
    basket_at(m, h.point((0.28, F, hz + 0.42)), 0.21, 0.28)
    tray(h.sub((3.7, F + 0.42, 0.9)), 0.36, rng, W.moss * 0.7)
    tray(h.sub((3.72, F + 0.40, 0.05)), 0.33, rng, V(0.5, 0.38, 0.16))
    for z in (-0.35, 0.45, 1.25):
        cane(h, (3.35, F + 0.40, z), (4.1, F + 0.40, z), 0.02, rng)
        for x in (3.38, 4.07):
            cane(h, (x, F, z), (x, F + 0.41, z), 0.02, rng)
    corn(h, (0.55, T - 0.10, hz + 1.10), (2.9, T - 0.10, hz + 1.10), rng, 11, V(0.46, 0.34, 0.13))
    corn(h, (-2.9, T - 0.12, hz + 0.9), (-2.0, T - 0.12, hz + 0.9), rng, 4, W.reed)
    river_lantern(h.sub((-0.02, T - 0.02, hz + 0.95)), rng, 0.17, 0.28, 1.2)
    for i in range(3):                                   # indigo over the railing
        x = 1.35 + i * 0.78
        q = h.sub((0, 0, zr + 0.055))
        cloth(q, x, F + 0.93, 0.62, (0.95, 1.25, 1.05)[i], lambda p, i=i: dyed(p, F + 0.93, 1.2, (W.faded, W.indigo, W.pale)[i]), rng, 0.45)
    # below
    firewood(h.sub((-hx + 0.25, 0, -1.45)), 2.4, 1.15, rng, 0.45)
    h.solid((-1.65, 0.58, -1.22), (2.45, 1.15, 0.48))
    hens_basket(h.sub((0.45, 0, 1.5)), rng)
    cart = h.sub((1.9, 0, -0.7), 0.3)
    cart.add(beam([(-0.9, 0.34, 0), (0.2, 0.30, 0), (0.9, 0.46, 0)], 0.09, 0.14), "wood", W.post)               # the plough
    cart.add(tube(curve([(0.85, 0.44, 0), (0.2, 0.75, 0.0), (-0.75, 1.0, 0)], 5), 0.035, 7), "wood", W.plank)
    cart.add(extrude([(-0.16, 0), (0.1, 0), (0.16, 0.1), (0, 0.34), (-0.05, 0.34)], 0.03, 0.006).rot_y(0.5).move(-0.1, 0.0, 0), "metal", C.iron * 1.6, wear=0.8)
    pot(h.sub((2.72, 0, 2.55)), "jar", 0.26, rng, "celadon", wear=0.4)
    pot(h.sub((3.25, 0, 2.75)), "jar", 0.19, rng, "white", wear=0.4)
    bucket(h.sub((-0.55, 0, 3.3)))
    for x, z in ((-3.3, 2.1), (3.4, -2.2), (4.4, 1.2), (-3.2, -2.1), (1.1, -2.25)):
        for _ in range(2):
            tuft(h, (x + rng.normal(0, 0.12), 0, z + rng.normal(0, 0.12)), 0.42, 14, rng, W.reed, 0.8, 0.012)
    h.mark("door", (-0.92, F, hz + 0.75))
    h.mark("porch", (0.9, F, hz + 0.95))
    h.mark("under", (0.2, 0, 0.6))
    # within
    over = rooms.roof_skin((0.25, 0, 0.42), skin)
    weave(h.sub((0, F, hz + 0.01)), (-hx, hx), (H - 0.04, H + 1.1), rng, 0.18, (), W.old_cane * 0.8, top=lambda x: float(over(x, hz)) - 0.16 - F)      # under the raised brow
    h.add(gable((-hx, hx), T - 0.05, lambda x: float(over(x, hz)) - 0.16).move(0, 0, hz - 0.02), "wood", W.smoked * 0.5)
    high = rooms.thatch_within(H_.r, hx - 0.1, hz - 0.1, 1.3, 5.78, T, H_.room.rng, over)
    home.trim(m, lambda p: (np.abs(p[:, 0]) < hx - 0.13) & (np.abs(p[:, 2]) < hz - 0.13) & (p[:, 1] > F) & (p[:, 1] < high(-p[:, 0], -p[:, 2]) + 0.03), since, 3)      # no eave hangs into the room
    rooms.inner_walls(H_.r, hx, hz, F, T, high, [("front", "door", -0.92, 0, DW, DH), ("front", "win", 1.05, 0.72, 0.92, 0.68), ("front", "win", 2.35, 0.86, 0.52, 0.48), ("back", "win", -1.45, 0.76, 0.84, 0.62),
                                                ("back", "win", 1.45, 0.76, 0.84, 0.62), ("left", "win", 0, 0.8, 0.84, 0.6), ("right", "win", 0, 0.8, 0.84, 0.6)], H_.room.rng)
    home.boards(H_.r, -hx + 0.1, hx - 0.1, -hz + 0.1, hz - 0.06, F + 0.02, H_.room.rng, W.plank * 0.95, 0.24)
    rooms.family_room(H_, F, high, H_.room.rng, hx, hz)
    return H_.save((0.03, 1.0), rays=30)


def bamboo_house_b():
    """the dyer's: lower, one round room and a lean-to of bark, tall blue cloths beside it"""
    import celadon_rooms as rooms
    import home
    H_ = home.Home("bamboo_house_b", 22)
    m, rng, h = H_.m, H_.rng, H_.h
    hx, hz, F, T = 2.35, 1.95, 0.95, 2.95
    PZ = 1.35
    for x in (-hx, 0.0, hx):
        for z in (-hz, 0.0, hz, hz + PZ - 0.12):
            stilt(h, x, z, F if z > hz or x == 0 or z == 0 else T - 0.45, rng, 0.115)
    for z in (-hz, 0.0, hz, hz + PZ - 0.12):
        round_beam(h, (-hx - 0.32, F - 0.21, z), (hx + 0.32, F - 0.21, z), 0.09, rng)
    deck(h, -hx - 0.05, hx + 0.05, hz - 0.05, hz + PZ, F, rng)
    h.solid((0, F - 0.12, 0), (2 * hx, 0.24, 2 * hz))
    h.add(sheet([[(-hx, F - 0.06, -hz), (hx, F - 0.06, -hz)], [(-hx, F - 0.06, hz), (hx, F - 0.06, hz)]], (0, -1, 0)), "wood", W.plank * 0.5)
    H_.r.add(sheet([[(-hx, F - 0.035, -hz), (hx, F - 0.035, -hz)], [(-hx, F - 0.035, hz), (hx, F - 0.035, hz)]], (0, 1, 0)), "wood", W.plank * 0.3)
    H = T - F
    DW, DH = 1.3, 1.88                                   # the doorway
    s = h.sub((0, F, hz))
    weave(s, (-hx, hx), (0, H), rng, 0.17, [(-0.92 - DW / 2, 0, -0.92 + DW / 2, DH)], damp=0.4)
    doorway(s, -0.92, DW, DH, rng)
    rooms.slides(H_, s, -0.92, 0.05, DW, DH - 0.05, rng)
    moon_window(s, 1.12, 1.05, 0.44, rng, 1.0)
    s = h.sub((0, F, -hz), PI)
    weave(s, (-hx, hx), (0, H), rng, 0.17, [(-0.45, 0.7, 0.45, 1.35)], damp=0.4)
    paper_window(s, 0.0, 0.72, 0.84, 0.6, rng, 0.7)
    s = h.sub((-hx, F, 0), -PI / 2)
    weave(s, (-hz, hz), (0, H), rng, 0.17, [(-0.45, 0.7, 0.45, 1.35)], damp=0.4)
    paper_window(s, 0.0, 0.72, 0.84, 0.6, rng, 0.6, 0.45)
    weave(h.sub((hx, F, 0), PI / 2), (-hz, hz), (0, H), rng, 0.17, damp=0.4)
    for y in (F + 0.05, T - 0.05):
        for z, k in ((hz, 1), (-hz, -1)):
            if not (z > 0 and y < T - 0.5):
                culm(h, (-hx, y, z + k * 0.05), (hx, y, z + k * 0.05), 0.034, rng, W.old_cane, seg=6)
        for x in (-hx, hx):
            culm(h, (x + 0.05 * np.sign(x), y, -hz), (x + 0.05 * np.sign(x), y, hz), 0.034, rng, W.old_cane, seg=6)
    home.hollow(h, hx + 0.05, hz + 0.05, F, T, [("front", -0.92, DW, DH)], 0.24)
    since = {k: len(v) for k, v in m.bins.items()}
    skin = hood(h.sub((0, 0, 0.32)), hx + 0.15, hz + 0.35, 5.12, T + 0.20, rng, over=0.85, a=1.05, brow=(-1.0, 1.45, 0.78), seed=2.6, saddle=0.2, moss=0.65, round_=2.6, solid=False)
    for x in (-hx + 0.05, 0.1, hx - 0.05):
        culm(h, (x, F - 0.05, hz + PZ - 0.12), (x, T - 0.22, hz + PZ - 0.12), 0.05, rng, W.cane, step=0.36)
        h.post((x, F, hz + PZ - 0.12), 0.06, H - 0.2)
    culm(h, (-hx - 0.2, T - 0.2, hz + PZ - 0.1), (hx + 0.2, T - 0.2, hz + PZ - 0.1), 0.045, rng, W.cane)
    rail(h, (0.1, F, hz + PZ - 0.08), (hx, F, hz + PZ - 0.08), rng, bars=0.16)
    flight(h.sub((-1.1, 0, hz + PZ)), 1.3, F, 1.15, rng, 4, rails=(False, True))
    h.add(found_stone((0.7, 0.22, 0.36), 19).move(-1.1, -0.01, hz + PZ + 1.35), "stone", W.stone_light)
    stool(h.sub((1.72, F, hz + 0.85)), rng, 0.36)
    river_lantern(h.sub((0.15, T - 0.02, hz + 0.95)), rng, 0.16, 0.27, 1.1)
    corn(h, (0.5, T - 0.12, hz + 0.95), (2.1, T - 0.12, hz + 0.95), rng, 7, V(0.16, 0.20, 0.10))
    # the dye house: a lean-to with bark on it, vats sunk in stone
    Z, X = 1.7, 2.35
    k = h.sub((hx, 0, -0.1))
    for x in (X,):
        for z in (-Z, 0.0, Z):
            stilt(k, x, z, 1.95, rng, 0.095)
    lean = Slope(Z + 0.45, Z + 0.45, X + 0.55, 2.98, 1.86, 0.15, 0.12, 0.05)
    l = k.sub((-0.02, 0, 0), PI / 2)
    shingled(l, lean, rng, seed=5, moss=0.7)
    boards_under(l, lean, rng, W.smoked, rafters=0.55)
    for q in (-1, 1):
        l.add(beam(lean.p(q * lean.b, np.linspace(0, 1, 5), -0.08), 0.05, 0.2, lean.up()), "wood", tone(rng, W.post * 0.8))
    round_beam(k, (X, 1.90, -Z - 0.3), (X, 1.90, Z + 0.3), 0.075, rng)
    k.hull([(0, y, z) for y in (2.86, 2.98) for z in (-Z - 0.4, Z + 0.4)] + [(X + 0.5, y, z) for y in (1.76, 1.88) for z in (-Z - 0.4, Z + 0.4)])
    for z, dye in ((-0.95, W.indigo * 0.25), (0.35, V(0.05, 0.11, 0.09))):
        v = k.sub((1.25, 0, z))
        v.add(worn(lathe([(0.62, DEEP * 0.3), (0.60, 0.40), (0.50, 0.50), (0.42, 0.48), (0.40, 0.36)], 16, 0.7), 0.04, 2.4, int(z * 9 + 20)), "stone", dapple(W.stone, 0.3, 0.5, z, W.moss_deep), wear=0.9)
        v.add(lathe([(0.41, 0.40), (0, 0.40)], 16), "paint", dye, wear=0.0)
        v.post((0, 0, 0), 0.6, 0.48)
        cane(v, (0.25, 0.30, 0.1), (-0.35, 1.25, -0.15), 0.02, rng)
    for i in range(3):
        cloth(k.sub((1.0 + 0.5 * i, 0, Z - 0.1)), 0, 1.72 - 0.10 * i, 0.42, (0.85, 1.05, 0.7)[i], lambda p, i=i: dyed(p, 1.7, 1.0, (W.indigo, W.faded, W.indigo * 0.7)[i]), rng, 0.3)
    cane(k, (0.1, 1.80, Z - 0.1), (X, 1.70, Z - 0.1), 0.02, rng)
    pot(k.sub((0.45, 0, 1.15)), "jar", 0.24, rng, "celadon", wear=0.4)
    firewood(k.sub((0.15, 0, -Z - 0.12)), 1.9, 0.75, rng, 0.4)
    # the cloths, taller than the house
    drying_frame(h, 5.6, 2.6, -0.35, 2.7, 4.3, rng, 3)
    drying_frame(h, 6.3, 0.2, -0.20, 1.9, 3.7, rng, 2)
    pot(h.sub((-2.75, 0, 1.6)), "jar", 0.30, rng, "celadon", seg=18, wear=0.4)
    h.post((-2.75, 0, 1.6), 0.3, 0.5)
    bucket(h.sub((0.2, 0, 3.9)))
    for x, z in ((-2.5, 2.4), (2.5, 3.2), (4.8, 1.9), (-2.5, -2.1), (1.1, -2.2), (0.6, 3.4)):
        for _ in range(2):
            tuft(h, (x + rng.normal(0, 0.12), 0, z + rng.normal(0, 0.12)), 0.42, 14, rng, W.reed, 0.8, 0.012)
    h.mark("door", (-0.92, F, hz + 0.7))
    h.mark("porch", (0.85, F, hz + 0.75))
    # within
    over = rooms.roof_skin((0, 0, 0.32), skin)
    weave(h.sub((0, F, hz + 0.01)), (-hx, hx), (H - 0.04, H + 1.1), rng, 0.17, (), W.old_cane * 0.8, top=lambda x: float(over(x, hz)) - 0.16 - F)      # under the raised brow
    h.add(gable((-hx, hx), T - 0.05, lambda x: float(over(x, hz)) - 0.16).move(0, 0, hz - 0.02), "wood", W.smoked * 0.5)
    high = rooms.thatch_within(H_.r, hx - 0.1, hz - 0.1, 0.9, 4.72, T, H_.room.rng, over)
    home.trim(m, lambda p: (np.abs(p[:, 0]) < hx - 0.13) & (np.abs(p[:, 2]) < hz - 0.13) & (p[:, 1] > F) & (p[:, 1] < high(-p[:, 0], -p[:, 2]) + 0.03), since, 3)      # no eave hangs into the room
    rooms.inner_walls(H_.r, hx, hz, F, T, high, [("front", "door", -0.92, 0, DW, DH), ("front", "win", 1.12, 0.65, 0.8, 0.8), ("back", "win", 0, 0.72, 0.84, 0.6), ("left", "win", 0, 0.72, 0.84, 0.6)], H_.room.rng,
                      lime=lambda p: dapple(W.lime * 0.9, 0.12, 0.9, 4.0)(p) * (1 - (k := 0.75 * ease(F + 0.55, F, p[:, 1] + 0.12 * np.sin(p[:, 0] * 5) + 0.1 * np.sin(p[:, 2] * 7)))[:, None]) + W.faded * k[:, None])
    home.boards(H_.r, -hx + 0.1, hx - 0.1, -hz + 0.1, hz - 0.06, F + 0.02, H_.room.rng, W.plank * 0.7 + W.indigo * 0.18, 0.22, "z")
    rooms.dye_room(H_, F, high, H_.room.rng, hx, hz)
    return H_.save((0.03, 4.0), rays=30)


# ---------------------------------------------------------------- water: mill, wheel, sluices, flume


WHEEL = 3.5                                              # radius of the great wheel
AXLE = 3.85                                              # how high it turns


def mill_wheel():
    """the bamboo wheel, 7 m across: slender spokes crossed over a hub, woven paddles, bamboo cups along the rim. It turns about x"""
    m = Model("mill_wheel")
    rng = np.random.default_rng(31)
    R, HUB, W2 = WHEEL, 0.62, 0.40                       # W2: half the width at the rim
    at = lambda a, r, x: V(x, np.cos(a) * r, np.sin(a) * r)
    s = At(m)
    axle = [(0, -1.32), (0.10, -1.32), (0.11, -1.0), (0.19, -0.92), (0.21, -0.70), (0.15, -0.60), (0.145, 0.0), (0.15, 0.60), (0.21, 0.70), (0.19, 0.92), (0.11, 1.0), (0.10, 1.32), (0, 1.32)]
    m.add(lathe(axle, 16, 0.5).rot_z(-PI / 2), "wood", W.cypress)
    for x in (-0.96, -0.66, 0.66, 0.96):
        m.add(lathe([(0.20, -0.02), (0.225, -0.02), (0.225, 0.02), (0.20, 0.02)], 16, 0.5).rot_z(-PI / 2).move(x, 0, 0), "metal", C.iron * 2, wear=0.9)
    n = 24
    for i in range(n):
        a = i * TAU / n
        for k in (-1, 1):                                # every spoke leaves the hub at one end and reaches the rim at the other side
            b = a + k * 0.10
            p, q = at(b + k * 0.55, 0.16, k * 0.80), at(b, R * 1.01, -k * W2 * 0.92)
            culm(s, p, q, 0.030, rng, W.cane if i % 5 else W.green_cane, r2=0.021, seg=5, step=0.62)
    for r, w in ((R, 0.036), (R * 0.86, 0.026), (R * 0.56, 0.022)):
        for x in (-W2, W2) if r > 2.5 else (-0.18, 0.18):
            a = np.linspace(0, TAU, 73)[:-1]
            wob = 1 + 0.004 * np.sin(a * 5 + x * 9)
            m.add(tube(np.stack([0 * a + x, np.cos(a) * r * wob, np.sin(a) * r * wob], 1), w, 6, closed=True, up=(1, 0, 0)), "paint", tone(rng, W.old_cane, 0.08), wear=0.8)
    for i in range(n):
        a = (i + 0.5) * TAU / n
        f = lambda p, a=a: p @ np.stack([V(1, 0, 0), V(0, np.cos(a), np.sin(a)), V(0, -np.sin(a), np.cos(a))])
        for x in (-W2, W2):                              # the paddle's two sticks
            cane(s, at(a, R * 0.80, x), at(a, R * 1.06, x), 0.022, rng, W.cane, 5)
        c = cells((-W2 - 0.06, W2 + 0.06), (R * 0.84, R * 1.045), 0.115)
        for side in (1, -1):
            pos, nrm, uv, idx, col = [], [], [], [], []
            for x0, y0, x1, y1, u, v in c:
                flat = (u + v) % 2 == 0
                q = np.array([(x0, y0), (x1, y0), (x1, y1), (x0, y1)])
                z = 0.013 * side + (0.006 if flat else -0.006)
                base = len(pos)
                pos += [f(V(px, py, z)) for px, py in q]
                nrm += [f(V(0, 0, side))] * 4
                uv += [tuple(p if flat else p[::-1]) for p in q]
                idx += [(base, base + 1, base + 2), (base, base + 2, base + 3)] if side > 0 else [(base, base + 2, base + 1), (base, base + 3, base + 2)]
                col += [W.split * (0.82 if flat else 0.60)] * 4
            m.add(Part(pos, nrm, uv, idx), "wood", np.array(col) * rng.uniform(0.8, 1.1))
        # the cup: a length of thick bamboo, tied slantwise so that it fills below and pours above
        b = i * TAU / n + 0.03
        d = f(V(0, 0, 1))
        c0 = at(b, R * 1.035, W2 + 0.07)
        along = norm(V(0.42, 0, 0) + np.array([0, -np.sin(b), np.cos(b)]) * 0.9)
        p0, p1 = c0 - along * 0.30, c0 + along * 0.30
        cup = tube([p0, p0 + along * 0.02, p0 + along * 0.27, p0 + along * 0.30, p0 + along * 0.33, p1], [0.062, 0.064, 0.063, 0.070, 0.063, 0.062], 8, caps=False)
        m.add(cup, "paint", tone(rng, W.green_cane, 0.15), wear=0.6)
        ring_ = cup.pos[-9:]
        m.add(Part(np.vstack([p1 - along * 0.05, ring_]), np.tile(along, (10, 1)), np.zeros((10, 2)), [(0, j, j + 1) for j in range(1, 9)]), "paint", W.dark_cane * 0.35)
        m.add(Part(np.vstack([p0, cup.pos[:9]]), np.tile(-along, (10, 1)), np.zeros((10, 2)), [(0, j + 1, j) for j in range(1, 9)]), "paint", W.cane * 0.8)
        tie(s, c0, along, 0.062, 0.03)
        cane(s, at(b, R * 0.98, W2), c0, 0.018, rng, W.old_cane, 4)
        if i % 2 == 0:                                   # stays between neighbouring spokes
            for x in (-0.24, 0.24):
                cane(s, at(b, R * 0.70, x), at(b + TAU / n, R * 0.70, -x), 0.012, rng, W.old_cane, 4)
    a = np.arange(16) * TAU / 16
    m.solid_hull([(x, np.cos(t) * R, np.sin(t) * R) for x in (-0.45, 0.45) for t in a])
    return m.save(rays=24, far=0.9, floor=None)


def boulder_base(at, x0, x1, z0, z1, top, rng, size=0.46, batter=0.10, deep=DEEP, color=W.stone, solid=True, door=()):
    """heavy river stones laid up to `top`, the walls leaning in a little. solid=False: only the walls, for a house one can enter"""
    cx, cz, hx, hz = (x0 + x1) / 2, (z0 + z1) / 2, (x1 - x0) / 2, (z1 - z0) / 2
    at.add(box(2 * hx - 0.3, top - deep, 2 * hz - 0.3, skip="-y" if solid else "-y+y+z" if door else "-y+y").move(cx, (top + deep) / 2, cz), "stone", color * 0.35)
    if door:                                             # (x0, y0, x1, y1), a hole in the front
        at.sub((0, 0, z1 - 0.15)).add(panel((cx - hx + 0.15, cx + hx - 0.15), (deep, top), [door]), "stone", color * 0.35)
    for (ox, oz), yaw, w, d in (((cx, cz), 0, 2 * hx, hz), ((cx, cz), PI, 2 * hx, hz), ((cx, cz), PI / 2, 2 * hz, hx), ((cx, cz), -PI / 2, 2 * hz, hx)):
        f = at.sub((ox, 0, oz), yaw)
        p, col = rubble(rng, w + 0.05, top + 0.5, size, color, 0.09)
        p.move(-w / 2 - 0.025, -0.5, 0)
        y = p.pos[:, 1:2]
        damp = ease(0.9, -0.1, y)
        p.pos[:, 2] += d - batter * (p.pos[:, 1] / top)
        f.add(p, "stone", col * (1 - 0.45 * damp) + W.moss_deep * 0.55 * damp)
    if solid:
        at.solid((cx, (top + deep) / 2, cz), (2 * hx + 0.05, top - deep, 2 * hz + 0.05))


def cobbled(at, x0, x1, z0, z1, y, rng, size=0.62, color=W.stone_light):
    """a floor of old flags"""
    z = z0
    r = 0
    while z < z1 - 0.02:
        l = min(size * rng.uniform(0.75, 1.25), z1 - z)
        l = z1 - z if z1 - z - l < size * 0.4 else l
        x = x0
        while x < x1 - 0.02:
            w = min(size * rng.uniform(0.8, 1.9), x1 - x)
            w = x1 - x if x1 - x - w < size * 0.5 else w
            p = worn(box(w - 0.022, 0.16, l - 0.022, 0.028, skip="-y"), 0.014, 1.6, r)
            at.add(p.shift_uv(rng.uniform(0, 5), rng.uniform(0, 5)).move(x + w / 2, y - 0.08 + rng.uniform(-0.010, 0.008), z + l / 2), "stone", dapple(tone(rng, color, 0.13), 0.25, 0.9, r, W.moss))
            x += w
            r += 1
        z += l


def mill():
    """a heavy house of river stone with its feet in the race, timber and bark above; the wheel turns at its right side. Within, its axle drives
    the stones on the upper floor (mill_gear, mill_stone), and the flour comes down into a bin below"""
    import celadon_rooms as rooms
    import home
    H_ = home.Home("mill", 32)
    m, rng, h = H_.m, H_.rng, H_.h
    x0, x1, hz, S, T = -4.5, 1.3, 2.7, 2.55, 4.85          # stone up to S, timber up to T
    cx, hx = (x0 + x1) / 2, (x1 - x0) / 2
    WX, PIER = 2.6, 3.95                                 # where the wheel hangs, and its outer pier
    Y = 0.42                                              # the yard
    DX, DW, DH = -3.0, 1.18, 1.95                         # the door
    boulder_base(h, x0 - 0.12, x1 + 0.12, -hz - 0.12, hz + 0.12, S, rng, 0.50, solid=False, door=(DX - DW / 2 - 0.02, Y - 0.1, DX + DW / 2 + 0.02, Y + DH + 0.05))
    home.trim(m, lambda p: (np.abs(-p[:, 0] - DX) < DW / 2 + 0.02) & (p[:, 1] > Y + 0.02) & (p[:, 1] < Y + DH + 0.05) & (-p[:, 2] > 0.5), {}, 6)
    h.solid((cx, (Y + 0.05 + DEEP) / 2, 0), (2 * hx + 0.2, Y + 0.05 - DEEP, 2 * hz + 0.2))
    home.hollow(h.sub((cx, 0, 0)), hx + 0.12, hz + 0.12, Y + 0.05, S, [("front", DX - cx, DW, DH)], 0.52)
    # the race: two walls, a wet bed, the outer pier
    boulder_base(h, 3.45, 4.25, -5.2, 5.6, 0.95, rng, 0.42, 0.04)
    cobbled(h, 3.42, 4.28, -5.2, 5.6, 1.0, rng, 0.75)
    for a, b in ((-5.2, -hz - 0.1), (hz + 0.1, 5.6)):
        boulder_base(h, x1 - 0.55, x1 + 0.12, a, b, 0.95, rng, 0.42, 0.04)
        cobbled(h, x1 - 0.58, x1 + 0.15, a, b, 1.0, rng, 0.7)
    h.add(sheet([[(x1, 0.06, -5.2), (3.5, 0.06, -5.2)], [(x1, 0.03, 5.6), (3.5, 0.03, 5.6)]], (0, 1, 0)), "stone", dapple(W.stone_dark * 0.55, 0.3, 0.8, 1.0, W.moss_deep * 0.7))
    h.solid(((x1 + 3.5) / 2, -0.55, 0.2), (2.4, 1.2, 10.8))
    boulder_base(h, PIER - 0.45, PIER + 0.45, -0.75, 0.75, 2.5, rng, 0.42, 0.16)
    # the bearings: a trestle outside, a block in the wall inside
    for z in (-1, 1):
        round_beam(h, (PIER, 2.35, z * 0.55), (PIER, AXLE + 0.35, z * 0.16), 0.13, rng)
    h.add(box(0.36, 0.30, 0.95, 0.03).move(PIER, 2.62, 0), "wood", W.cypress)
    for x, d in ((PIER, 0.34), (x1 + 0.10, 0.5)):
        h.add(box(d, 0.26, 0.62, 0.03).move(x, AXLE - 0.23, 0), "wood", W.cypress)
        h.add(lathe([(0.11, -d / 2), (0.17, -d / 2), (0.17, d / 2), (0.11, d / 2)], 14, 0.5, PI, TAU).rot_z(-PI / 2).move(x, AXLE, 0), "metal", C.iron * 1.8, wear=0.8)
    h.add(box(0.5, 0.75, 0.42, 0.03).move(x1 + 0.10, AXLE - 0.72, 0), "stone", W.stone_light)
    h.post((PIER, 2.4, 0), 0.25, 1.9)
    # the arch through which a second water leaves the house
    AX, AW, AH = -0.55, 0.72, 1.25
    f = h.sub((AX, 0, hz + 0.13))
    a = np.linspace(0, PI, 10)
    dark = [(-AW, -0.1), (AW, -0.1)] + [(np.cos(t) * AW, AH - AW + 0.18 + np.sin(t) * AW * 0.9) for t in a]
    f.add(extrude(dark, 0.02).move(0, 0, 0.055), "stone", W.dark)
    for i in range(9):                                   # its ring of cut stones
        u, v = PI * i / 9 + 0.015, PI * (i + 1) / 9 - 0.015
        P = [(np.cos(t) * q, AH - AW + 0.18 + np.sin(t) * q * 0.92) for q, ts in ((AW, (v, (u + v) / 2, u)), (AW + 0.30 + 0.04 * (i % 2), (u, (u + v) / 2, v))) for t in ts]
        f.add(worn(extrude(P, 0.22, 0.03), 0.012, 2, i).move(0, 0, 0.0), "stone", tone(rng, W.stone_light, 0.12))
    for k in (-1, 1):
        f.add(box(0.32, AH - AW + 0.3, 0.22, 0.03).move(k * (AW + 0.15), (AH - AW) / 2, 0.11), "stone", tone(rng, W.stone_light, 0.1))
    f.add(sheet([[(-0.62, 0.10, 0.1), (0.62, 0.10, 0.1)], [(-0.55, 0.02, 2.9), (0.55, 0.02, 2.9)]], (0, 1, 0)), "stone", W.stone_dark * 0.5)
    for k in (-1, 1):                                    # a stone gutter through the yard
        for i in range(4):
            f.add(worn(box(0.30, 0.44, 0.70, 0.045, skip="-y"), 0.02, 2.0, i + 9 * k).move(k * 0.74, 0.05, 0.5 + i * 0.71), "stone", dapple(tone(rng, W.stone, 0.12), 0.3, 0.6, i, W.moss))
        f.solid((k * 0.74, 0.0, 1.6), (0.30, 0.52, 2.8))
    slab_ = worn(box(2.1, 0.16, 0.75, 0.04, div=(2, 1, 1)), 0.02, 1.6, 4)
    f.add(slab_.move(0.05, 0.33, 1.6), "stone", dapple(W.stone_light, 0.25, 0.8, 2.0, W.moss))
    f.solid((0.05, 0.32, 1.6), (2.1, 0.18, 0.75))
    # the yard: a quay for the beacon, two steps to the door
    boulder_base(h, -7.9, -2.0, hz - 1.6, hz + 5.9, Y, rng, 0.42, 0.03)
    cobbled(h, -7.95, -1.95, hz + 0.05, hz + 5.95, Y + 0.05, rng, 0.8)
    cobbled(h, -7.95, x0 - 0.1, hz - 1.65, hz + 0.05, Y + 0.05, rng, 0.8)
    q = h.sub((-1.95, 0, hz + 1.1), PI / 2)
    steps(q, 1.3, Y + 0.05, 1, rng, 0.34, W.stone_light)
    steps(h.sub((-5.2, 0, hz + 5.95)), 1.8, Y + 0.05, 1, rng, 0.34, W.stone_light)
    # the door in the stone
    d = h.sub((-3.0, Y + 0.05, hz + 0.12))
    for k in (-1, 1):
        d.add(box(0.26, 2.0, 0.32, 0.03).move(k * 0.72, 0.98, 0.02), "stone", tone(rng, W.stone_light, 0.1))
    d.add(worn(box(2.0, 0.30, 0.36, 0.04, div=(3, 1, 1)), 0.02, 1.5, 3).move(0, 2.10, 0.03), "stone", W.stone_light)
    for k in (-1, 1):                                    # the way through the wall
        d.add(box(0.12, 2.0, 0.42, 0.02).move(k * (DW / 2 + 0.06), 0.97, -0.33), "stone", tone(rng, W.stone, 0.1))
    d.add(box(1.4, 0.12, 0.42, 0.02).move(0, DH + 0.06, -0.33), "wood", W.cypress)
    d.add(box(DW + 0.06, 0.06, 0.74, 0.02, grain=0).move(0, 0.0, -0.18), "stone", W.stone_light)
    l = H_.leaf(d.sub((-DW / 2 + 0.01, 0.035, -0.10)), opens=1.62)
    home.planks(l, DW - 0.02, DH - 0.05, rng, W.post, iron=C.iron * 2)
    curtain(d, 0, 1.92, 1.2, 0.36, rng, W.indigo, z=0.22)
    paper_window(h.sub((x0 - 0.20, 0, -0.4), -PI / 2), 0, 1.25, 0.7, 0.6, rng, 0.8)
    # upstairs: posts, mats of split bamboo, paper; it leans out over the front on its beams
    J = 0.55
    ux0, ux1, uz0, uz1 = x0 + 0.05, x1 - 0.02, -hz + 0.05, hz + J
    for z in np.arange(ux0 + 0.3, ux1, 0.95):
        round_beam(h, (z, S + 0.02, hz - 0.6), (z, S + 0.0, uz1 + 0.24), 0.09, rng, W.post, 7)
        h.add(beam([(z, S - 0.62, hz + 0.10), (z, S - 0.12, uz1 - 0.05)], 0.09, 0.10), "wood", tone(rng, W.post))
    deck(h, ux0, ux1, hz - 0.1, uz1 + 0.05, S + 0.12, rng, solid=0.2)
    H, B = T - S - 0.1, S + 0.10
    sides = ((h.sub(((ux0 + ux1) / 2, B, uz1)), hx - 0.03, [(-2.15, 0.62, -1.05, 1.42), (-0.45, 0.62, 0.65, 1.42), (1.35, 0.62, 2.35, 1.42)]),
             (h.sub(((ux0 + ux1) / 2, B, uz0), PI), hx - 0.03, [(-1.6, 0.62, -0.6, 1.42), (0.9, 0.62, 1.9, 1.42)]),
             (h.sub((ux0, B, (uz0 + uz1) / 2), -PI / 2), (uz1 - uz0) / 2, [(-0.55, 0.62, 0.55, 1.42)]), (h.sub((ux1, B, (uz0 + uz1) / 2), PI / 2), (uz1 - uz0) / 2, []))
    ridge_y, run = 7.55, (uz1 - uz0) / 2
    rf = h.sub(((ux0 + ux1) / 2, 0, (uz0 + uz1) / 2))
    roof = gable_shingles(rf, hx - 0.03, run, ridge_y, T + 0.05, rng, over=0.72, hollow=0.42, lift=0.30, seed=3, moss=0.62, horn=0.6, solid=False)
    home.under_roof(rf, hx - 0.03, roof, run + 0.7, run + 0.7, T, 0.06)
    for i, (s, half, holes) in enumerate(sides):
        weave(s, (-half, half), (0, H), rng, 0.20, holes, W.old_cane * 0.92, damp=0.2)
        if i > 1:
            weave(s, (-half, half), (H, H + 3), rng, 0.20, (), W.old_cane * 0.85, top=lambda x: roof(x) - 0.12 - B)
        for j, (a, b, c, e) in enumerate(holes):
            paper_window(s, (a + c) / 2, b, c - a - 0.1, e - b, rng, 0.8 if (i, j) in ((0, 0), (0, 2), (1, 0), (2, 0)) else 0.0, 0.45 if (i + j) % 2 else 0.0)
        n = max(2, round(2 * half / 1.45))
        for j in range(n + 1):
            x = -half + 2 * half * j / n
            if all(not (a - 0.05 < x < c + 0.05) for a, _, c, _ in holes):
                s.add(tube([(x, -0.05, 0.0), (x, H, 0.0)], 0.085, 8), "wood", tone(rng, W.post, 0.12))
        for y in (0.03, 0.52, H - 0.03):
            s.add(tube([(-half - 0.1, y, 0.02), (half + 0.1, y, 0.02)], 0.055 if y == 0.52 else 0.075, 7), "wood", tone(rng, W.post, 0.1))
        if i > 1:
            top = roof(0) - B
            s.add(tube([(0, H, 0.02), (0, top - 0.2, 0.02)], 0.075, 7), "wood", W.post)
            for k in (-1, 1):
                s.add(tube([(k * half * 0.9, H, 0.03), (0, H + 0.95, 0.03)], 0.05, 6), "wood", W.post)
    home.hollow(rf, hx - 0.03, run, S, T + 0.05, (), 0.16)
    # the high trough that catches what the cups pour, on two long bamboo legs
    tx = WX + 0.86
    for z in (-0.5, 2.3):
        for k in (-1, 1):
            culm(h, (tx + 0.40 + k * 0.42, 0.9, z), (tx + 0.10 + k * 0.10, 6.62, z), 0.05, rng, W.cane, seg=6)
        tie(h, (tx + 0.12, 6.5, z), (0, 1, 0), 0.10, 0.07)
    a = np.linspace(-0.1, PI + 0.1, 9)
    U = np.stack([np.stack([tx - 0.02 - np.cos(a) * 0.17, 6.74 - np.sin(a) * 0.15 - 0.03 * (z + 1.2), 0 * a + z], 1) for z in (-1.3, 0.4, 2.2, 4.0)])
    h.add(sheet(U, lambda p: V(tx, 6.8, 0) * [1, 1, 0] - p * [1, 1, 0]), "paint", W.split * 0.7, wear=0.8)
    h.add(sheet(U + V(0, -0.02, 0), lambda p: p * [1, 1, 0] - V(tx, 6.8, 0) * [1, 1, 0]), "paint", W.cane, wear=0.8)
    # a miller's yard
    ms = h.sub((-6.9, Y + 0.05, hz - 0.5), 0.35)
    for lean in (0.24,):                                 # an old stone leant against the house of its successor
        g = lathe([(0.13, -0.11), (0.62, -0.11), (0.66, -0.07), (0.66, 0.07), (0.62, 0.11), (0.13, 0.11), (0.13, -0.11)], 28, 0.4).rot_x(PI / 2 - lean)
        h.add(g.rot_y(-PI / 2).move(x0 - 0.42, Y + 0.68, 1.75), "stone", dapple(W.stone_light, 0.25, 0.5, 1.0, W.moss))
    for i, (x, z, r) in enumerate(((-4.05, 0.48, 0.0), (-4.45, 0.62, 0.8), (-4.22, 0.95, 0.3))):
        p = sphere(0.27, 12, 8).scale(1, 1.15, 0.85)
        p.pos[:, 1] = np.maximum(p.pos[:, 1], -0.24)
        h.add(smooth_normals(worn(p, 0.04, 3.0, i)).rot_y(r).move(x, Y + 0.29, hz + z), "cloth", tone(rng, W.split * 0.72, 0.1))
        tie(h, (x, Y + 0.57, hz + z), (0, 1, 0), 0.075, 0.04)
        h.add(lathe([(0.05, 0), (0.10, 0.10), (0, 0.06)], 9).move(x, Y + 0.58, hz + z), "cloth", W.split * 0.72)
    hens_basket(h.sub((-6.2, Y + 0.05, hz - 0.9)), rng, 0.34, 0.4)
    water_jar(h.sub((x0 - 0.55, Y + 0.05, hz - 0.5)), 0.33, rng)
    cane(h, (x0 - 0.35, Y, 0.65), (x0 - 0.18, Y + 2.1, 0.6), 0.024, rng)
    stool(h.sub((-1.7, Y + 0.05, hz + 0.62)), rng, 0.38)
    river_lantern(h.sub((-1.95, S - 0.02, uz1 + 0.12)), rng, 0.17, 0.28, 1.2)
    corn(h, (-4.1, S - 0.10, uz1 + 0.16), (-2.4, S - 0.10, uz1 + 0.16), rng, 7, V(0.46, 0.34, 0.13))
    for x, z, n in ((3.3, 5.7, 16), (1.0, 5.75, 14), (4.35, 3.0, 14), (4.35, -2.5, 16), (-2.0, hz + 2.2, 10), (0.4, hz + 2.6, 12), (-8.0, hz + 1, 12), (x0 - 0.2, -hz, 16)):
        for _ in range(2):
            tuft(h, (x + rng.normal(0, 0.15), 0, z + rng.normal(0, 0.15)), 0.5, n, rng, W.reed, 0.8, 0.013)
    for z in (-3.4, -4.3, 3.5, 4.6, 1.2):
        tuft(h, (3.9 + rng.normal(0, 0.15), 1.0, z), 0.3, 14, rng, W.reed, 0.9, 0.010)
    h.mark("axle", (WX, AXLE, 0))
    h.mark("door", (-3.0, Y + 0.05, hz + 0.95))
    h.mark("beacon", (-5.35, Y + 0.05, hz + 3.35))
    h.mark("flume", (WX, 3.05, -3.75))
    h.mark("race", (WX, 0.30, 5.4))
    h.mark("splash", (WX, 0.35, 0.6))
    # within
    rr = H_.room.rng
    k = H_.r.sub(((ux0 + ux1) / 2, 0, (uz0 + uz1) / 2))
    rooms.inner_walls(k, hx - 0.03, run, S, T, lambda x, z: roof(z) - 0.13, [(n, "win", (a + c) / 2, b + B - S, c - a, e - b) for n, (_, _, holes) in zip(("front", "back", "left", "right"), sides) for a, b, c, e in holes], rr,
                      size=0.19, color=W.split * 0.92, post=W.old_cane * 0.9)
    rooms.mill_room(H_, rr, x0, x1, hz, Y + 0.05, S, T, uz0, uz1, lambda z: roof(z - (uz0 + uz1) / 2), DX, DW, DH)
    return H_.save((0.02, 2.0), rays=28)


def sluice():
    """two stone cheeks in the bank of a terrace, a plank to stand on, a beam with a hand wheel. y 0 is the top of the bank; the water runs to the front"""
    m, rng, h = build("sluice", 33)
    G, S = 0.80, -0.66                                   # half the opening; its floor
    for k in (-1, 1):
        for i, (y, w, d) in enumerate(((-2.35, 0.95, 1.7), (-1.55, 0.92, 1.62), (-0.85, 0.86, 1.5), (-0.28, 0.82, 1.42), (0.22, 0.74, 1.3))):
            hh = (0.9, 0.80, 0.62, 0.54, 0.46)[i]
            h.add(worn(box(w, hh, d, 0.06, div=(2, 1, 2)), 0.03, 1.5, i + 7 * k).shift_uv(rng.uniform(0, 5), rng.uniform(0, 5)).move(k * (G + w / 2) + rng.uniform(-0.015, 0.015), y, -0.05 + rng.uniform(-0.03, 0.03)), "stone",
                  dapple(tone(rng, W.stone, 0.12), 0.35, 0.8, i + k, W.moss))
        h.add(worn(box(0.88, 0.14, 1.42, 0.045, div=(2, 1, 2)), 0.02, 1.5, 40 + k).move(k * (G + 0.38), 0.50, -0.05), "stone", dapple(W.stone_light, 0.28, 0.6, k, W.moss))
        h.solid((k * (G + 0.42), -1.1, -0.05), (0.84, 3.3, 1.5))
        # wings of rubble that hold the bank
        for j in range(3):
            h.add(found_stone((0.42 - 0.05 * j, 0.34, 0.40), 50 + j + 5 * k).move(k * (G + 0.95 + 0.42 * j), -0.10 - 0.16 * j, 0.12 - 0.1 * j), "stone", dapple(tone(rng, W.stone, 0.15), 0.3, 0.7, j, W.moss))
        h.add(box(0.10, 1.35, 0.14).move(k * (G - 0.03), 0.02, 0.0), "wood", W.cypress)                    # grooves for the gate
        P = curve([(k * (G + 0.24), 0.40, 0.02), (k * (G + 0.22), 1.1, 0.0), (k * (G + 0.17), 1.72, 0.0)], 4)
        h.add(tube(P, lambda t: 0.105 - 0.02 * t, 9), "wood", tone(rng, W.post, 0.1))
        h.post((k * (G + 0.2), 0.5, 0), 0.11, 1.2)
    h.add(worn(box(2 * G + 0.1, 0.35, 1.5, 0.04, div=(3, 1, 2)), 0.02, 1.4, 9).move(0, S - 0.175, 0.0), "stone", dapple(W.stone_dark, 0.3, 0.6, 3.0, W.moss_deep))
    h.add(worn(box(2 * G - 0.05, 0.22, 0.55, 0.05, div=(3, 1, 1)), 0.03, 1.4, 11).rot_x(0.14).move(0, S - 0.16, 0.92), "stone", W.stone_dark)
    h.solid((0, S - 0.4, 0.1), (2 * G + 0.1, 0.8, 1.9))
    h.add(box(2 * G + 0.3, 2.2, 0.7).move(0, S - 1.3, 0.1), "stone", W.stone_dark * 0.6, wear=0.9)
    # beam, screw, plank
    round_beam(h, (-G - 0.52, 1.55, 0), (G + 0.52, 1.60, 0), 0.10, rng)
    for k in (-1, 1):
        tie(h, (k * (G + 0.17), 1.57, 0), (1, 0, 0), 0.105, 0.09)
    h.add(box(0.36, 0.46, 0.18, 0.02).move(0, 1.28, 0.05), "wood", W.cypress)                              # the block the axle runs in
    h.add(tube([(0, 1.08, -0.16), (0, 1.08, 0.20)], 0.045, 10), "metal", C.iron * 2, wear=0.7)
    h.add(box(0.5, 0.12, 0.12).move(0, 1.08, 0.04), "wood", W.cypress)
    for x in (-0.36, 0.36):                              # ropes that lift the gate over a bobbin
        h.add(lathe([(0.055, -0.05), (0.075, -0.04), (0.05, 0), (0.075, 0.04), (0.055, 0.05)], 10).rot_z(PI / 2).move(x, 1.46, 0.02), "wood", W.cypress)
    for i in range(3):
        z = -0.42 - i * 0.24
        h.add(box(2 * G + 1.1, 0.06, 0.225, grain=0, div=(3, 1, 1)).shift_uv(rng.uniform(0, 5), i * 0.3).move(rng.uniform(-0.05, 0.05), 0.60 + rng.uniform(-0.005, 0.005), z), "wood", tone(rng, W.plank, 0.15))
    h.solid((0, 0.55, -0.66), (2 * G + 1.1, 0.16, 0.75))
    for k in (-1, 1):
        h.solid((k * (G + 0.98), 0.24, -0.66), (0.95, 0.14, 0.75), 0.0)
        h.add(worn(box(0.42, 0.30, 0.85, 0.05), 0.02, 2, 60 + k).move(k * (G + 0.98), 0.12, -0.66), "stone", tone(rng, W.stone, 0.1))
        tuft(h, (k * (G + 0.8), 0.55, 0.45), 0.26, 14, rng, W.reed, 0.9, 0.010)
        tuft(h, (k * (G + 1.15), 0.0, 0.5), 0.45, 18, rng, W.reed, 0.8, 0.012)
    bucket(h.sub((1.35, 0.57, -0.28)), 0.13, 0.2)
    h.mark("gate", (0, S, 0.0))
    h.mark("wheel", (0, 1.08, -0.24), PI)
    h.mark("stand", (0, 0.63, -0.68), 0.0)
    h.mark("water", (0, -0.30, 0.55))
    return m.save(rays=40, far=1.2, floor=None)


def sluice_gate():
    """the board that keeps the water back; origin at the middle of its lower edge. It rises 0.8 m"""
    m, rng, h = build("sluice_gate", 34)
    for i in range(5):
        h.add(box(0.302, 0.86 + rng.uniform(-0.01, 0.02), 0.06, 0.0).shift_uv(rng.uniform(0, 5), i * 0.3).move(-0.62 + i * 0.31, 0.43, 0), "wood", lambda p, q=tone(rng, W.plank, 0.15): q * (0.45 + 0.6 * ease(0.1, 0.6, p[:, 1:2])))
    for y in (0.16, 0.70):
        for z in (-0.045, 0.045):
            h.add(box(1.5, 0.10, 0.045, grain=0).move(0, y, z), "wood", W.cypress)
    for x in (-0.36, 0.36):
        h.add(box(0.09, 0.42, 0.05).move(x, 0.98, 0), "wood", W.cypress)
        h.add(tube([V(x, 1.17 + np.sin(a) * 0.05, np.cos(a) * 0.05) for a in np.linspace(0, TAU, 9)[:-1]], 0.012, 5, closed=True), "metal", C.iron * 2, wear=0.8)
        h.add(rod((x, 1.22, 0), (x, 2.02, 0), 0.014, 5), "rope", W.cord * 0.8)
    m.solid_box((0, 0.43, 0), (1.55, 0.9, 0.12))
    return m.save(rays=40, far=0.6, floor=None)


def sluice_wheel():
    """the hand wheel, 0.9 m across, turned about z; origin in its hub"""
    m = Model("sluice_wheel")
    rng = np.random.default_rng(35)
    s = At(m)
    a = np.linspace(0, TAU, 37)[:-1]
    m.add(tube(np.stack([np.cos(a) * 0.36, np.sin(a) * 0.36, 0 * a], 1), 0.034, 8, closed=True, oval=(1, 0.85), up=(0, 0, 1)), "wood", W.cypress)
    m.add(lathe([(0, -0.08), (0.05, -0.08), (0.085, -0.055), (0.085, 0.055), (0.05, 0.08), (0, 0.08)], 14, 0.5).rot_x(PI / 2), "wood", W.cypress * 1.1)
    m.add(lathe([(0, -0.10), (0.032, -0.10), (0.032, 0.10), (0, 0.10)], 10, 0.5).rot_x(PI / 2), "metal", C.iron * 2.2, wear=0.7)
    for i in range(6):
        t = i * TAU / 6
        d = V(np.cos(t), np.sin(t), 0)
        m.add(tube([d * 0.06, d * 0.2, d * 0.35], [0.026, 0.020, 0.024], 7), "wood", tone(rng, W.post, 0.1))
        m.add(tube([d * 0.38, d * 0.42, d * 0.50], [0.022, 0.028, 0.022], 7), "wood", tone(rng, W.plank * 1.1, 0.1))
        tie(s, d * 0.36, d, 0.040, 0.018)
    # one grip is wound with faded cloth, so one can see it turn
    m.add(lathe([(0.031, 0.405), (0.037, 0.42), (0.036, 0.48), (0.028, 0.495)], 9).rot_z(-PI / 2), "cloth", W.faded)
    return m.save(rays=40, far=0.4, floor=None)


def flume():
    """6 m of wooden channel on trestles, running from the origin to -z and falling 0.3 m. y 0 is the bed where it begins; the next piece goes on `next`"""
    m = Model("flume")
    rng = np.random.default_rng(36)
    s = At(m)
    fall = lambda z: 0.05 * z                            # z runs from 0 to -6
    zs = np.linspace(0.12, -6.12, 7)
    P = lambda x, y: np.array([(x, y + fall(z) - 0.02 * np.sin(-z / 6 * PI), z) for z in zs])
    for i in range(3):
        a = -0.33 + 0.22 * i
        m.add(slab(P(a + 0.004, 0.0), P(a + 0.216, 0.0), 0.045, rng=rng), "wood", tone(rng, W.cypress * 0.85, 0.1) * 0.75 + W.moss_deep * 0.2)
    for k in (-1, 1):
        for j in range(2):
            y0, y1 = -0.03 + 0.21 * j, 0.17 + 0.21 * j
            m.add(slab(P(k * (0.33 + 0.03 * j), y0), P(k * (0.36 + 0.03 * j), y1), 0.04, (k, 0, 0), rng), "wood", tone(rng, W.plank * (0.8 if j == 0 else 1.05), 0.14))
        m.add(beam(P(k * 0.41, 0.40), 0.10, 0.045), "wood", tone(rng, W.post))
    for z in (-0.35, -2.1, -3.9, -5.65):                 # yokes that hold it together
        y = fall(z)
        m.add(box(1.02, 0.09, 0.10).move(0, y - 0.09, z), "wood", tone(rng, W.post))
        for k in (-1, 1):
            m.add(box(0.07, 0.62, 0.09).rot_z(-k * 0.10).move(k * 0.455, y + 0.17, z), "wood", tone(rng, W.post))
        cane(s, (-0.56, y + 0.47, z), (0.56, y + 0.47, z), 0.026, rng, W.cane, 7)
        for k in (-1, 1):
            tie(s, (k * 0.48, y + 0.45, z), (0, 1, 0), 0.05, 0.03)
    for z in (-0.95, -5.05):                             # trestles, long enough for any bank
        y = fall(z) - 0.14
        for k in (-1, 1):
            culm(s, (k * 1.25, -4.6, z + 0.12 * k), (k * 0.30, y + 0.02, z), 0.070, rng, W.old_cane, r2=0.055, seg=8)
            culm(s, (-k * 0.62, -1.9, z + 0.06), (k * 0.78, -1.75, z + 0.06), 0.032, rng, W.old_cane, seg=6)
            m.solid_hull([(k * 1.25 + a, -4.6, z + b) for a in (-0.07, 0.07) for b in (-0.07, 0.07)] + [(k * 0.30 + a, y, z + b) for a in (-0.06, 0.06) for b in (-0.06, 0.06)])
        culm(s, (-0.72, y, z), (0.72, y, z), 0.055, rng, W.cane, seg=7, step=0.3)
        for k in (-1, 1):
            tie(s, (k * 0.31, y - 0.02, z), (0, 1, 0), 0.075, 0.06)
    for k in (-1, 1):
        m.solid_hull([(k * x, y + fall(z), z) for x in (0.32, 0.46) for y in (-0.08, 0.43) for z in (0.1, -6.1)])
    m.solid_hull([(x, y + fall(z), z) for x in (-0.4, 0.4) for y in (-0.12, 0.0) for z in (0.1, -6.1)])
    for z in (-1.6, -3.1, -4.6):                         # moss that drips from the seams
        tuft(s, (0.36 * rng.choice((-1, 1)), fall(z) - 0.02, z), 0.16, 10, rng, W.moss, 1.0, 0.012)
    m.mark("next", (0, -0.36, -6.0), 0.0)
    m.mark("end", (0, -0.24, -6.12), 0.0)
    return m.save(rays=32, far=0.9, floor=None)


# ---------------------------------------------------------------- the bell hall


BELL_AT = [(-4.2, -2.1), (-2.8, -4.2), (0.0, -4.2), (2.8, -4.2), (4.2, -2.1)]          # seen from the entrance, left to right


def temple():
    """three stepped roofs of bark on dark posts, open on every side; five bells hang in a horseshoe at the back"""
    m, rng, h = build("temple", 41)
    F, B, E = 1.0, 4.2, 5.35                             # floor, half the ring of posts, half the stone base
    dark = W.cypress * 0.92
    boulder_base(h, -E, E, -E, E + 0.9, F - 0.16, rng, 0.52, 0.12)
    for f, w in ((h.sub((0, 0, E + 0.9)), 2 * E), (h.sub((0, 0, -E), PI), 2 * E), (h.sub((E, 0, 0.45), PI / 2), 2 * E + 0.9), (h.sub((-E, 0, 0.45), -PI / 2), 2 * E + 0.9)):
        n = round(w / 1.15)
        for i in range(n):
            f.add(worn(box(w / n - 0.014, 0.20, 0.55, 0.035, skip="-z"), 0.012, 1.6, i).shift_uv(rng.uniform(0, 5), 0).move(-w / 2 + (i + 0.5) * w / n, F - 0.09, -0.21), "stone", dapple(tone(rng, W.stone_light, 0.1), 0.25, 0.8, i, W.moss))
    h.solid((0, (F + DEEP) / 2, 0.45), (2 * E + 0.1, F - DEEP, 2 * E + 1.0))
    # the floor: flags round a middle of old boards
    I = 2.35
    for a, b, c, d in ((-E + 0.3, E - 0.3, I, E + 0.62), (-E + 0.3, E - 0.3, -E + 0.3, -I), (-E + 0.3, -I, -I, I), (I, E - 0.3, -I, I)):
        cobbled(h, a, b, c, d, F, rng, 0.78, W.stone)
    deck(h, -I, I, -I, I, F + 0.02, rng, 0.24, color=W.cypress * 1.25, solid=0, under=False)
    steps(h.sub((0, 0, E + 0.9)), 2.6, F, 4, rng, 0.34, W.stone_light)
    for k in (-1, 1):
        q = h.sub((k * 1.62, 0, E + 0.9))
        q.add(worn(extrude([(0, -0.3), (1.65, -0.3), (1.65, 0.10), (0.12, F + 0.10), (0, F + 0.10)], 0.32, 0.04), 0.015, 1.5, k + 3).rot_y(-PI / 2).move(0.16, 0, 0), "stone", dapple(W.stone_light, 0.3, 0.7, k, W.moss))
        h.hull([(k * 1.62 + a, y, E + 0.9 + z) for a in (-0.16, 0.16) for y, z in ((-0.3, 0), (F + 0.1, 0), (0.1, 1.65), (-0.3, 1.65))])
    # posts
    T1, T2, T3 = F + 3.05, 7.35, 9.75                    # where each roof rests
    outer = [(x, z) for x in (-B, -1.4, 1.4, B) for z in (-B, B)] + [(x, 0.0) for x in (-B, B)]
    for x, z in outer:
        h.add(lathe([(0, F - 0.02), (0.29, F - 0.02), (0.31, F + 0.06), (0.23, F + 0.16), (0, F + 0.16)], 12, 0.5).move(x, 0, z), "stone", tone(rng, W.stone_light, 0.1))
        p = tube([(x, F + 0.12, z), (x + rng.uniform(-0.02, 0.02), F + 1.6, z), (x, T1, z)], [0.165, 0.158, 0.145], 11)
        h.add(p, "wood", tone(rng, dark, 0.1))
        h.post((x, F, z), 0.17, T1 - F)
    C2 = 2.3
    for x in (-C2, C2):
        for z in (-C2, C2):
            h.add(lathe([(0, F - 0.02), (0.33, F - 0.02), (0.35, F + 0.07), (0.26, F + 0.18), (0, F + 0.18)], 12, 0.5).move(x, 0, z), "stone", tone(rng, W.stone_light, 0.1))
            h.add(tube([(x, F + 0.12, z), (x * 0.99, F + 2.5, z * 0.99), (x * 0.96, T2, z * 0.96)], [0.20, 0.19, 0.165], 12), "wood", tone(rng, dark, 0.08))
            h.post((x, F, z), 0.2, 4.0)
    # beams: two rounds outside, tie beams to the inner posts, all with their ends showing
    for z in (-B, B):
        for y, r in ((T1 - 0.12, 0.13), (T1 - 0.62, 0.085)):
            round_beam(h, (-B - 0.42, y, z), (B + 0.42, y, z), r, rng, dark)
            round_beam(h, (z, y + 0.02, -B - 0.42), (z, y + 0.02, B + 0.42), r, rng, dark)
        for x in (-B, B):
            cz = z * C2 / B
            round_beam(h, (x, T1 - 0.05, z), (x * C2 / B, T1 + 0.75, cz), 0.09, rng, dark)
        for x in (-1.4, 1.4):
            round_beam(h, (x, T1 - 0.1, z), (x * 1.0, T1 + 0.45, z * C2 / B), 0.075, rng, dark)
    for x, z in outer:                                   # bamboo brackets in the corners of every bay
        for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            if (abs(x + dx) <= B and abs(z) == B and dx) or (abs(x) == B and abs(z + dz) <= B and dz):
                P = curve([(x, T1 - 1.15, z), (x + dx * 0.16, T1 - 0.86, z + dz * 0.16), (x + dx * 0.58, T1 - 0.68, z + dz * 0.58)], 4)
                h.add(tube(P, 0.036, 6), "paint", tone(rng, W.dark_cane * 1.4, 0.12), wear=0.7)
    # the roofs
    def tier(half, inner, y0, y1, seed, over, lift):
        s = Slope(inner, half, half - inner, y0, y1, 0.75, lift, 0.0)
        for i in range(4):
            f = h.sub((0, 0, 0), i * PI / 2)
            g = f.sub((0, 0, inner))
            shingled(g, s, rng, 0.25, 0.27, W.bark * 0.92, 0.55, seed + i)
            boards_under(g, s, rng, W.cypress * 0.8, rafters=0.42)
            v = np.linspace(0, 1, 9)
            line = s.p(s.half(v), v, 0.03) + V(0, 0, inner)
            line[-1] += V(0.10, 0.14, 0.10)
            bark_ridge(f, line, rng, 0.10, color=W.bark * 0.8)
            tip = line[-1]
            f.add(tube(curve([tip - V(0.12, 0.06, 0.12), tip + V(0.10, 0.10, 0.10), tip + V(0.22, 0.34, 0.22), tip + V(0.20, 0.52, 0.20)], 4), lambda t: 0.075 * (1 - 0.8 * t), 7), "wood", W.bark * 0.75)
            f.add(tube(s.p(np.linspace(-1, 1, 15) * half, 1.0, 0.0) + V(0, 0, inner), 0.045, 6), "paint", W.old_cane * 0.9, wear=0.8)
            if half > 3.5:                               # a small wind bell under every corner
                w = tip + V(-0.18, -0.24, -0.18)
                f.add(rod(w + V(0, 0.22, 0), w, 0.006, 4), "rope", C.tarred)
                f.add(lathe([(0.058, -0.13), (0.045, -0.04), (0.02, 0), (0, 0.005)], 9, 1).at(w), "metal", W.bronze, wear=0.8)
        e = 0.8 * half
        h.hull([(x * half, y1, z * half) for x in (-1, 1) for z in (-1, 1)] + [(x * inner, y0, z * inner) for x in (-1, 1) for z in (-1, 1)] + [(0, y0, 0)])
        return s
    tier(5.95, 2.42, 5.75, 3.92, 1, 0, 0.42)
    tier(4.05, 1.62, 8.65, 7.20, 5, 0, 0.36)
    tier(2.75, 0.06, 11.55, 9.62, 9, 0, 0.32)
    # the two storeys between them: lattices of bamboo, and paper that glows
    for half, y0, y1, n, glow in ((2.2, 5.72, 7.32, 4, 0.36), (1.5, 8.62, 9.80, 3, 0.42)):
        for i in range(4):
            f = h.sub((0, 0, half), 0) if i == 0 else At(m, h.sub((0, 0, 0), i * PI / 2).point((0, 0, half)), h.yaw + i * PI / 2)
            for y in (y0 + 0.16, y1 - 0.12):
                round_beam(f, (-half - 0.12, y, 0), (half + 0.12, y, 0), 0.075, rng, dark)
            if half < 2:
                f.add(tube([(half, y0 - 0.1, 0), (half, y1, 0)], 0.09, 8), "wood", dark)
            w = 2 * half / n
            mid = (n - 1) / 2
            for j in range(n):
                x = -half + (j + 0.5) * w
                f.add(tube([(x + w / 2, y0, 0), (x + w / 2, y1, 0)], 0.055, 7), "wood", dark)
                open_ = half > 2 and i == 0 and j in (1, 2)
                if not open_:
                    f.add(sheet([[(x - w / 2, y0 + 0.2, -0.06), (x + w / 2, y0 + 0.2, -0.06)], [(x - w / 2, y1 - 0.2, -0.06), (x + w / 2, y1 - 0.2, -0.06)]], (0, 0, 1)), "paper", W.paper, glow=glow, phase=rng.uniform())
                    f.add(sheet([[(x - w / 2, y0 + 0.2, -0.07), (x + w / 2, y0 + 0.2, -0.07)], [(x - w / 2, y1 - 0.2, -0.07), (x + w / 2, y1 - 0.2, -0.07)]], (0, 0, -1)), "paper", W.paper, glow=glow, phase=rng.uniform())
                    for k in range(1, 7):
                        cane(f, (x - w / 2 + w * k / 7, y0 + 0.2, -0.02), (x - w / 2 + w * k / 7, y1 - 0.2, -0.02), 0.013, rng, W.dark_cane * 1.3, 4)
                    for k in (0.33, 0.67):
                        cane(f, (x - w / 2, y0 + (y1 - y0) * k, -0.005), (x + w / 2, y0 + (y1 - y0) * k, -0.005), 0.015, rng, W.dark_cane * 1.3, 4)
    # the loft, and the stair up to it on the right
    L = 4.62
    SX0, SX1 = 1.15, 2.15
    deck(h, -C2, SX0, -C2, C2, L, rng, 0.24, color=W.cypress * 1.2, solid=0.16)
    deck(h, SX0, C2, -C2, -1.62, L, rng, 0.24, color=W.cypress * 1.2, solid=0.16)
    for z in (-1.5, 0.0, 1.5):
        round_beam(h, (-C2, L - 0.16, z), (C2 if z < -1 else SX0, L - 0.16, z), 0.085, rng, dark)
    round_beam(h, (SX0, L - 0.16, -C2), (SX0, L - 0.16, C2), 0.085, rng, dark)
    flight(At(m, h.point((( SX0 + SX1) / 2, F, -1.62)), h.yaw), 0.86, L - F, 3.86, rng, 15, color=W.cypress * 1.3)
    rail(h, (SX0 - 0.02, L, -1.5), (SX0 - 0.02, L, 2.15), rng, 0.8, W.dark_cane * 1.5)
    for i in range(4):                                   # the walls of the loft keep one in
        f = h.sub((0, 0, 0), i * PI / 2)
        f.solid((0, 6.3, 2.28), (4.5, 1.9, 0.12))
    # the finial: a gourd of verdigris
    h.add(lathe([(0, 0), (0.30, 0), (0.33, 0.07), (0.14, 0.20), (0.11, 0.30), (0.27, 0.48), (0.31, 0.68), (0.22, 0.88), (0.10, 1.00), (0.17, 1.14), (0.15, 1.28), (0.05, 1.40), (0.025, 1.72), (0, 1.73)], 18, 0.8).move(0, 11.42, 0), "metal",
          W.verdigris, wear=0.9)
    # the bells' beams and hooks
    for i, (x, z) in enumerate(BELL_AT):
        y = F + 2.62
        side = abs(x) == B
        d = V(0, 0, 1) if side else V(1, 0, 0)
        c = V(x, y + 0.24, z)
        s = 1.95 if side else 1.35
        round_beam(h, c - d * s, c + d * s, 0.095, rng, W.cypress * 1.35)
        h.add(tube([V(x, y + 0.24, z) + (V(0, np.cos(a), np.sin(a)) if not side else V(np.cos(a + PI / 2), np.sin(a + PI / 2), 0)) * 0.115 for a in np.linspace(0, TAU, 13)[:-1]], 0.022, 6, closed=True), "metal", C.iron * 2, wear=0.7)
        h.add(tube(curve([(x, y + 0.13, z), (x, y + 0.06, z), (x + 0.045 * (not side), y + 0.02, z + 0.045 * side), (x, y - 0.03, z)], 3), 0.016, 6), "metal", C.iron * 2, wear=0.7)
        h.mark(f"bell_{i + 1}", (x, y, z), np.arctan2(-x, -z + 0.6))
        for k in (-1, 1):                                # a strip of blue under each beam's lashing
            tie(h, c + d * k * 0.35, d, 0.095, 0.06, W.faded)
    # what a man who counts bells needs
    st = h.sub((-0.55, F + 0.02, -0.55))
    st.add(lathe([(0, 0), (0.36, 0), (0.40, 0.05), (0.38, 0.12), (0, 0.15)], 18, 0.8), "rope", W.split * 0.7)
    st.add(lathe([(0, 0.15), (0.30, 0.15), (0.33, 0.18), (0.29, 0.22), (0, 0.23)], 18, 0.8), "cloth", W.indigo * 0.9)
    t = h.sub((-1.35, F + 0.02, -0.75), 0.15)
    t.add(worn(box(0.34, 0.05, 0.62, 0.015), 0.006, 3, 2).move(0, 0.24, 0), "wood", W.cypress * 1.5)
    for x in (-0.12, 0.12):
        for z in (-0.24, 0.24):
            t.add(box(0.04, 0.22, 0.04).move(x, 0.11, z), "wood", W.cypress)
    t.solid((0, 0.13, 0), (0.34, 0.26, 0.62))
    pot(t, "cup", 0.045, rng, "celadon", (0.05, 0.265, 0.15), 12)
    pot(t, "gourd", 0.075, rng, "celadon", (-0.05, 0.265, -0.10), 12)
    for i in range(23):                                  # pebbles, one for every hundred
        a = i * 0.42
        r = 0.55 + 0.045 * i * 0.6
        h.add(pebble(0.035, 300 + i, (1.2, 0.6, 1), 1).move(-0.55 + np.sin(a) * r * 0.9, F + 0.04, 0.55 + np.cos(a) * r * 0.55), "stone", tone(rng, W.stone_light, 0.25))
    for x, z in ((-B, B), (B, B)):
        river_lantern(h.sub((x * 0.93, T1 - 0.75, z + 0.32)), rng, 0.19, 0.30, 1.3, 9)
        h.add(rod((x * 0.93, T1 - 0.62, z), (x * 0.93, T1 - 0.76, z + 0.36), 0.022, 6), "wood", dark)
    river_lantern(h.sub((0.0, L - 0.24, -2.45)), rng, 0.24, 0.36, 1.5, 10, drop=0.34)      # lights the bells from within the ring
    h.lamp("window", (0, 6.5, 0.9), energy=0.8, reach=6)
    broom_ = h.sub((B - 0.2, F, B - 0.55))
    cane(broom_, (0, 0.35, 0), (-0.14, 1.45, 0.12), 0.016, rng)
    broom_.add(lathe([(0, 0), (0.13, 0), (0.09, 0.2), (0.03, 0.42), (0, 0.42)], 9, 1).scale(1.2, 1, 0.5), "rope", W.thatch)
    for x, z, n in ((-E - 0.1, 2.0, 14), (E + 0.1, -1.0, 16), (-3.0, E + 1.0, 14), (3.4, E + 1.0, 12), (-2.0, -E - 0.1, 16), (E + 0.1, 3.9, 12)):
        for _ in range(2):
            tuft(h, (x, 0, z + rng.normal(0, 0.2)), 0.45, n, rng, W.reed, 0.8, 0.012)
    # a round platform in the yard for the beacon, one step high
    y = h.sub((-7.6, 0, 9.2))
    for i in range(20):
        a0, a1 = i / 20 * TAU + 0.008, (i + 1) / 20 * TAU - 0.008
        y.add(worn(lathe([(2.2, -0.7), (2.72, -0.7), (2.75, 0.29), (2.70, 0.33), (2.2, 0.33)], 2, start=a0, end=a1), 0.015, 2, i), "stone", tone(rng, W.stone, 0.14))
    for r0, r1, n in ((0.02, 0.62, 5), (0.64, 1.42, 10), (1.44, 2.18, 14)):
        turn_ = rng.uniform(0, 1)
        for i in range(n):
            a0, a1 = (i + turn_) / n * TAU + 0.014 / r1, (i + 1 + turn_) / n * TAU - 0.014 / r1
            y.add(worn(lathe([(r1, 0.10), (r1, 0.285), (r1 - 0.02, 0.30), (r0, 0.30)], 3, start=a0, end=a1), 0.010, 2, i + n), "stone", dapple(tone(rng, W.stone_light, 0.13), 0.28, 0.8, i, W.moss))
    y.add(lathe([(2.25, 0.27), (0, 0.27)], 24), "stone", W.moss_deep * 0.6)
    m.solid_cylinder(y.point((0, -0.7, 0)), 2.72, 1.0)
    h.mark("beacon", (-7.6, 0.30, 9.2))
    h.mark("loft", (-0.9, L, -0.9), 0.0)
    h.mark("seat", (-0.55, F + 0.25, -0.55), 0.0)
    h.mark("gate", (0, 0, E + 3.4), PI)
    return age(m, 0.02, 7.0).save(rays=28, far=3.0)


def bronze_bell():
    """1.2 m of old bronze, green where the rain runs; hangs from its origin. Its lip is cut like a lotus"""
    m = Model("bronze_bell")
    prof = [(0.03, -0.20), (0.17, -0.205), (0.265, -0.24), (0.305, -0.31), (0.322, -0.42), (0.335, -0.60), (0.352, -0.78), (0.385, -0.94), (0.432, -1.08), (0.462, -1.17), (0.470, -1.20)]
    def lip(p):                                          # eight petals
        a = np.arctan2(p[:, 2], p[:, 0])
        k = ease(-0.86, -1.2, p[:, 1])
        return np.stack([p[:, 0], p[:, 1] + k * 0.075 * (1 - np.abs(np.cos(a * 4)) ** 0.7), p[:, 2]], 1)
    P = curve([(r, y, 0) for r, y in prof], 3)[:, :2]
    skin = lathe(P[::-1], 48, 2).bend(lip)
    green = lambda p: W.bronze * 0.95 * (1 - (k := (0.85 * ease(-0.25, 0.60, cloud(p * [1, 0.35, 1], 3.4, 4) + 0.3 * ease(-0.7, -0.2, p[:, 1])))[:, None])) + W.verdigris * k
    m.add(skin, "metal", green, wear=0.75)
    m.add(lathe(np.array([(max(r - 0.045, 0.01), y - 0.02) for r, y in P[2::3]] + [(0.425, -1.22)]), 48, 2).bend(lip), "metal", W.bronze * 0.35, wear=1.0)
    a = np.linspace(0, TAU, 49)
    rim = np.stack([lip(np.stack([np.cos(a) * r, 0 * a + y, np.sin(a) * r], 1)) for r, y in ((0.470, -1.20), (0.425, -1.22))])
    m.add(sheet(rim, (0, -1, 0)), "metal", W.bronze * 1.3, wear=0.4)
    def band(y, w=0.011):
        r = np.interp(-y, -P[:, 1], P[:, 0])
        m.add(lathe([(r - 0.004, y - w), (r + 0.012, y - w * 0.5), (r + 0.012, y + w * 0.5), (r - 0.004, y + w)], 48, 0.4).bend(lip), "metal", green, wear=0.5)
    for y in (-0.335, -0.375, -0.66, -0.70, -0.985, -1.015):
        band(y)
    for i in range(8):                                   # panels and bosses
        t = (i + 0.5) * TAU / 8
        for y0, y1 in ((-0.40, -0.64), (-0.72, -0.965)):
            q = [np.array([np.cos(t), 0, np.sin(t)]) * (np.interp(-y, -P[:, 1], P[:, 0]) + 0.004) + V(0, y, 0) for y in np.linspace(y0, y1, 5)]
            m.add(tube(q, 0.009, 5), "metal", green, wear=0.5)
        if i % 2 == 0:
            for u in (-0.22, 0.0, 0.22):
                for y in (-0.455, -0.52, -0.585):
                    r = np.interp(-y, -P[:, 1], P[:, 0])
                    b = t + TAU / 16 + u * 0.9
                    m.add(lathe([(0.021, 0), (0.017, 0.013), (0, 0.022)], 6, 2).rot_z(-PI / 2).rot_y(-b).move(np.cos(b) * r, y, np.sin(b) * r), "metal", green, wear=0.45)
        else:
            r = np.interp(0.84, -P[:, 1], P[:, 0])
            b = t + TAU / 16
            n = V(np.cos(b), 0.12, np.sin(b))
            ring_ = [n * r + V(0, -0.84, 0) + (V(-np.sin(b), 0, np.cos(b)) * np.cos(c) + V(0, 1, 0) * np.sin(c)) * 0.062 for c in np.linspace(0, TAU, 15)[:-1]]
            m.add(tube(ring_, 0.009, 5, closed=True), "metal", W.bronze * 1.7, wear=0.25)     # where it is struck, bright
    # the loop: two beasts back to back that became one handle
    arch = curve([(-0.115, -0.215, 0), (-0.150, -0.13, 0), (-0.105, -0.055, 0), (0, -0.012, 0), (0.105, -0.055, 0), (0.150, -0.13, 0), (0.115, -0.215, 0)], 6)
    m.add(tube(arch, lambda t: 0.030 + 0.012 * np.abs(np.cos(t * PI)) + 0.004 * np.sin(t * 50), 9), "metal", green, wear=0.6)
    for k in (-1, 1):
        m.add(sphere(0.042, 10, 7).scale(1.2, 0.9, 1).move(k * 0.135, -0.205, 0), "metal", green, wear=0.6)
    # the clapper and its strip of blue
    m.add(rod((0, -0.25, 0), (0, -1.02, 0), 0.010, 5), "rope", C.tarred)
    m.add(lathe([(0, -1.14), (0.05, -1.12), (0.062, -1.06), (0.03, -0.99), (0, -0.98)], 12, 2), "wood", W.cypress)
    m.add(patch(2, 8, lambda u, v: ((u - 0.5) * 0.11 * (1 + 0.12 * np.sin(v * 7)), -1.13 - 0.42 * v, 0.02 * np.sin(v * 6)), thick=0.003), "cloth", lambda p: dyed(p, -1.13, 0.42, W.faded), sway=lambda p: np.clip((-1.1 - p[:, 1]) / 0.42, 0, 1) * 0.5)
    return m.save(rays=48, far=0.5, floor=None)


def moon_gate():
    """a garden wall one steps through as through the moon: 2.5 m across, ringed with celadon bricks"""
    m, rng, h = build("moon_gate", 43)
    R, CY = 1.28, 1.36                                   # the ring's radius and its middle; the sill lies a hand above the ground
    X, D = 3.0, 0.46
    top = lambda x: 3.02 + 0.30 * np.cos(np.clip(np.abs(x) / 1.7, 0, 1) * PI) * 0.5 - 0.10 * np.clip(np.abs(x) - 1.7, 0, 2) + 0.15
    xs = np.linspace(-X, X, 41)
    low = -np.arcsin(min(1, (CY - 0.42) / (R + 0.06)))
    corner = [np.arctan2(y - CY, x) % TAU for x, y in ((X, 0.42), (X, top(X)), (-X, top(X)), (-X, 0.42))]
    ts = np.sort(np.concatenate([np.linspace(low, PI - low, 61), [corner[0] - TAU, corner[1], corner[2], corner[3]]]))
    def edge(t):
        """how far the wall reaches from the middle of the ring"""
        c, z = np.cos(t), np.sin(t)
        r = min(X / max(abs(c), 1e-6), (CY - 0.42) / max(-z, 1e-6))
        for _ in range(12 if z > 0 else 0):
            r = min(X / max(abs(c), 1e-6), (top(c * r) - CY) / z)
        return r
    rs = np.array([R + 0.06 + (edge(t) - R - 0.06) * np.linspace(0, 1, 8) for t in ts])
    face = np.stack([np.cos(ts)[:, None] * rs, CY + np.sin(ts)[:, None] * rs, 0 * rs], 2)
    lime = lambda p: dapple(W.lime, 0.13, 1.1, 2.0, W.stone_light)(p) * (1 - 0.42 * ease(1.1, 0.42, p[:, 1:2])) + W.moss * 0.25 * ease(1.0, 0.42, p[:, 1:2])
    for k in (-1, 1):
        h.add(sheet(face + V(0, 0, k * D / 2), (0, 0, k)), "plaster", lime)
    h.add(sheet(np.stack([face[:, -1] - V(0, 0, D / 2), face[:, -1] + V(0, 0, D / 2)]), lambda p: p - [0, CY, 0]), "plaster", lime)
    a = np.linspace(0, TAU, 49)                          # the bed of mortar in which the ring lies
    ring_ = lambda r, z: np.stack([np.cos(a) * r, CY + np.sin(a) * r, 0 * a + z], 1)
    h.add(sheet(np.stack([ring_(R + 0.03, -D / 2), ring_(R + 0.03, D / 2)]), lambda p: V(0, CY, 0) - p), "plaster", W.lime * 0.45)
    for k in (-1, 1):
        h.add(sheet(np.stack([ring_(R + 0.03, k * (D / 2 + 0.025)), ring_(R + 0.19, k * (D / 2 + 0.025))]), (0, 0, k)), "plaster", W.lime * 0.45)
    # foot of river stone, broken where the ring stands in it
    for s_, yaw in ((1, 0), (-1, PI)):
        for x0, x1 in ((-X - 0.08, -0.92), (0.92, X + 0.08)):
            f = h.sub((0, 0, s_ * (D / 2 + 0.03)), yaw)
            a0, a1 = (x0, x1) if s_ > 0 else (-x1, -x0)
            p, col = rubble(rng, a1 - a0, 0.95, 0.36, W.stone, 0.05)
            f.add(p.move(a0, -0.5, 0), "stone", col)
    for k in (-1, 1):
        h.add(box(X - 0.75, 2.0, D + 0.02, 0.03).move(k * (X + 0.93) / 2 + k * 0.03, 0.44 - 1.0, 0), "stone", W.stone, wear=0.9)
        h.solid((k * (X + 1.36) / 2, 1.0, 0), (X - 1.36 + 0.1, 5.0, D + 0.06))
    # the ring: thrown bricks with a celadon face
    n = 34
    for i in range(n):
        u, v = i * TAU / n + 0.012, (i + 1) * TAU / n - 0.012
        q = lathe([(R, -D / 2 - 0.05), (R + 0.19, -D / 2 - 0.05), (R + 0.21, -D / 2), (R + 0.21, D / 2), (R + 0.19, D / 2 + 0.05), (R, D / 2 + 0.05), (R - 0.015, D / 2), (R - 0.015, -D / 2), (R, -D / 2 - 0.05)], 2, 0.4, u, v)
        k = rng.uniform(0.75, 1.15)
        h.add(q.rot_x(PI / 2).move(0, CY, 0), "paint", (W.celadon if rng.uniform() < 0.6 else W.glaze * 1.1) * k * 0.92, wear=0.22)
    m.add(box(2.4, 1.6, D + 0.4, 0.04).move(0, -0.74, 0), "stone", W.stone, wear=0.8)      # the sill
    h.solid((0, -0.7, 0), (2.4, 1.55, D + 0.4))
    b = np.linspace(0, TAU, 13)
    for i in range(12):                                  # solid ring, in straight pieces
        if np.sin((b[i] + b[i + 1]) / 2) > -0.6:
            P = [(np.cos(t) * r, CY + np.sin(t) * r) for t in (b[i], b[i + 1]) for r in (R, R + 0.55)]
            m.solid_hull([(x, y, z) for x, y in P for z in (-D / 2, D / 2)])
    h.solid((0, 3.02, 0), (3.2, 0.5, D))
    # bark on its back, and a roll of it along the ridge
    line = np.stack([xs, top(xs) + 0.24, 0 * xs], 1)
    for k in (-1, 1):
        h.add(sheet([[(x, top(x) + y, k * r) for x in xs] for r, y in ((0.0, 0.19), (0.24, 0.05), (0.42, -0.06))], (0, 1, k * 0.5)), "wood", W.bark * 0.4)
        for x0, x1 in zip(xs[:-1], xs[1:]):
            for r0, r1, y0, y1 in ((0.0, 0.24, 0.20, 0.07), (0.17, 0.44, 0.13, -0.04)):
                e = rng.uniform(-0.02, 0.02)
                p = [(x0, top(x0) + y0, k * r0), (x1 - 0.008, top(x1) + y0, k * r0), (x0, top(x0) + y1, k * (r1 + e)), (x1 - 0.008, top(x1) + y1, k * (r1 + e))]
                q = sheet([p[:2], p[2:]], (0, 1, k * 0.5), np.array([[[0, x0], [0, x1]], [[0.3, x0], [0.3, x1]]]))
                q.merge(sheet([p[2:], [V(*p[2]) - V(0, 0.05, 0.0), V(*p[3]) - V(0, 0.05, 0.0)]], (0, 0, k)))
                t = rng.uniform(0.7, 1.2)
                mm = ease(-0.2, 0.7, cloud(np.array([p[0]]), 0.9, 3))[0]
                h.add(q, "wood", (W.bark * (1 - mm) + W.moss * mm) * t)
        h.add(sheet([[(x, top(x) - 0.08, k * 0.44) for x in xs], [(x, top(x) - 0.02, k * 0.1) for x in xs]], (0, -1, 0)), "wood", W.smoked)
    bark_ridge(h, line, rng, 0.085)
    for k in (-1, 1):
        h.add(tube(curve([line[0 if k < 0 else -1] - V(k * 0.1, 0.02, 0), line[0 if k < 0 else -1] + V(k * 0.12, 0.05, 0), line[0 if k < 0 else -1] + V(k * 0.22, 0.24, 0)], 4), lambda t: 0.08 * (1 - 0.7 * t), 7), "wood", W.bark * 0.8)
    pot(h.sub((2.35, 0, 0.62)), "jar", 0.24, rng, "celadon", seg=18, wear=0.25)
    tuft(h, (2.35, 0.36, 0.62), 0.55, 18, rng, W.reed, 0.7, 0.014)
    for x, z in ((-2.6, 0.45), (-1.7, 0.42), (1.75, -0.42), (2.8, -0.45), (-2.9, -0.4), (1.6, 0.5)):
        tuft(h, (x, 0, z), 0.4, 18, rng, W.reed, 0.8, 0.013)
    h.mark("middle", (0, 0.08, 0))
    return m.save(rays=36, far=1.5)


# ---------------------------------------------------------------- tea, and mending


def tea_pavilion():
    """a round hat of thatch on six bamboo posts, a low table, blinds against the evening sun"""
    m, rng, h = build("tea_pavilion", 51)
    F, R, T = 0.42, 2.25, 2.62
    at = lambda a, r, y=0.0: V(np.sin(a) * r, y, np.cos(a) * r)
    for i in range(26):                                  # a ring of field stones, boards inside it
        a = i * TAU / 26 + rng.uniform(-0.03, 0.03)
        h.add(worn(box(0.68, 0.9, 0.52, 0.09), 0.05, 1.6, i).rot_y(a).at(at(a, 2.62, F - 0.44 + rng.uniform(-0.02, 0.01))), "stone", dapple(tone(rng, W.stone, 0.15), 0.3, 0.7, i, W.moss))
        h.add(worn(box(0.72, 1.4, 0.5, 0.08), 0.05, 1.6, i + 40).rot_y(a + 0.1).at(at(a + 0.1, 2.72, -0.72)), "stone", tone(rng, W.stone_dark, 0.15))
    w = 0.23
    n = int(2 * 2.42 / w)
    for i in range(n):
        x = -2.42 + (i + 0.5) * 2 * 2.42 / n
        l = np.sqrt(max(2.44**2 - x * x, 0.05))
        h.add(box(w - 0.006, 0.05, 2 * l, 0.0, skip="-y", div=(1, 1, 2)).shift_uv(rng.uniform(0, 5), i * 0.3).move(x, F + 0.012 + rng.uniform(-0.005, 0.004), 0), "wood", tone(rng, W.plank, 0.15))
    m.solid_cylinder((0, DEEP, 0), 2.86, F - DEEP + 0.03)
    steps(h.sub((0, 0, 2.86)), 1.4, F, 1, rng, 0.36, W.stone_light)
    ang = [(i + 0.5) * TAU / 6 for i in range(6)]
    for i, a in enumerate(ang):
        p, q = at(a, R + 0.04, F - 0.05), at(a, R - 0.03, T + 0.1)
        for k in (-1, 1):                                # each post a pair of culms bound together
            e = at(a + PI / 2, 0.058 * k)
            culm(h, p + e, q + e, 0.062, rng, W.cane if k > 0 else W.green_cane, seg=8, step=0.37)
        for y in (F + 0.12, F + 1.0, T - 0.15):
            h.add(lathe([(0.115, -0.05), (0.135, -0.03), (0.125, 0), (0.135, 0.03), (0.115, 0.05)], 12, 2).scale(1.0, 1, 0.62).rot_y(a).at(at(a, R, y)), "rope", W.cord)
        h.post(at(a, R, F), 0.11, T - F)
        b = ang[(i + 1) % 6]
        A, B = at(a, R, 0), at(b, R, 0)
        for y, r in ((T, 0.055), (T - 0.30, 0.035)):
            culm(h, A + V(0, y, 0) - norm(B - A) * 0.2, B + V(0, y, 0) + norm(B - A) * 0.2, r, rng, W.cane, seg=7)
        for j in range(1, 7):
            c = A + (B - A) * j / 7
            cane(h, c + V(0, T - 0.30, 0), c + V(0, T, 0), 0.012, rng)
        f = h.sub((A + B) / 2 + V(0, 0, 0), np.arctan2(*((A + B) / 2)[[0, 2]]))
        l = np.linalg.norm(B - A)
        if i != 5:                                       # a bench and a rail, but for the way in
            rail(h, A * 1.0 + V(0, F, 0), B * 1.0 + V(0, F, 0), rng, 0.80, W.old_cane, mid=True)
        if i in (0, 2, 4):
            blind(f, 0, T - 0.05, l - 0.36, (0.75, 0, 0.45, 0, 1.0)[i], rng, W.split, sway=0.08)
    # the hat: round, thick, its peak a tied knot
    n = 80
    t = np.linspace(0, TAU, n + 1)
    c, s = np.cos(t), np.sin(t)
    rough = 0.05 * np.sin(t * 19) + 0.04 * np.sin(t * 31 + 1)
    rough[-1] = rough[0]
    EX, TOP, LOW = 3.35, 5.15, 2.42
    P, vs = [], []
    layers = 5
    for q in range(layers):
        for v, lay in ((q / layers, 0.0), (q / layers + 0.1, 0.8), ((q + 1) / layers - 0.004, 1.0)):
            r = 0.10 + (EX - 0.10) * v
            y = TOP + (LOW - TOP) * (v**0.86) + 0.20 * np.sin(v * PI) + 0.09 * lay + rough * (0.5 * v + 0.5 * lay * (v > 0.1))
            P.append(np.stack([c * r, 0 * t + y, s * r], 1))
            vs.append(v)
    skin = np.stack(P)
    old = lambda p: dapple(W.thatch, 0.26, 1.5, 3.0, W.thatch_wet)(p) * (1 - (k := 0.6 * ease(0.0, 0.7, cloud(p, 0.6, 8) + 0.15))[:, None]) + W.moss * k[:, None]
    h.add(sheet(skin, (0, 1, 0), np.stack([np.repeat(np.array(vs)[:, None] * 3.3, n + 1, 1), np.broadcast_to(t * 6, (len(vs), n + 1))], -1)), "wood", old)
    out = np.stack([c, 0 * t, s], 1)
    for q in range(1, layers + 1):
        h.add(straws(skin[q * 3 - 1], out * 0.7 - V(0, 0.55, 0), out + V(0, 0.8, 0), 40 + 25 * q, rng, (0.05, 0.17)), "leaf", W.straw * 0.8, sway=0.05)
    lip = np.stack([skin[-1], skin[-1] * [0.99, 1, 0.99] - V(0, 0.20, 0), skin[-1] * [0.95, 1, 0.95] - V(0, 0.42, 0)])
    h.add(sheet(lip, lambda p: p * [1, 0, 1], np.stack([np.repeat(np.array([0, 0.2, 0.4])[:, None], n + 1, 1), np.broadcast_to(t * 9, (3, n + 1))], -1)), "wood", W.straw * 0.72)
    h.add(straws(lip[2], (0, -1, 0), out, 110, rng, (0.04, 0.18), 0.03), "leaf", W.straw * 0.55, sway=0.08)
    peak = np.stack([np.stack([c * 0.06, 0 * t + TOP - 0.25, s * 0.06], 1), lip[2]])
    h.add(sheet(peak, (0, -1, 0)), "wood", W.thatch * 0.45)
    for i in range(18):
        a = i * TAU / 18
        cane(h, at(a, 0.1, TOP - 0.30), at(a, 3.18, LOW - 0.38), 0.032, rng, W.dark_cane * 1.6, 5)
    for r in (1.1, 2.1):
        a = np.linspace(0, TAU, 31)[:-1]
        y = TOP - 0.36 + (LOW - 0.38 - TOP + 0.30) * (r - 0.1) / 3.08
        h.add(tube(np.stack([np.cos(a) * r, 0 * a + y, np.sin(a) * r], 1), 0.022, 5, closed=True), "paint", W.old_cane, wear=0.8)
    h.add(lathe([(0.0, 4.95), (0.42, 4.93), (0.36, 5.12), (0.17, 5.24), (0.14, 5.30), (0.22, 5.46), (0.16, 5.66), (0.0, 5.74)], 14, 1), "wood", dapple(W.bark * 0.9, 0.3, 0.4, 1.0, W.moss_deep))
    for y, r in ((5.27, 0.145), (5.0, 0.41)):
        tie(h, (0, y, 0), (0, 1, 0), r, 0.06, C.tarred * 1.6)
    m.solid_hull([at(a, 3.25, LOW - 0.1) for a in ang] + [at(a, 1.2, 4.0) for a in ang] + [V(0, 5.2, 0)])
    # the table: a slab of old root, a tray, the good set
    t_ = h.sub((0, F + 0.04, -0.15))
    t_.add(worn(lathe([(0, 0.32), (0.50, 0.32), (0.60, 0.36), (0.61, 0.42), (0.56, 0.45), (0, 0.45)], 24, 0.5), 0.05, 1.8, 2).scale(1.25, 1, 0.9), "wood", W.cypress * 1.5)
    t_.add(worn(lathe([(0, 0), (0.34, 0), (0.24, 0.12), (0.22, 0.24), (0.40, 0.34), (0, 0.34)], 14, 1), 0.06, 2.4, 5), "bark", W.post)
    t_.solid((0, 0.23, 0), (1.35, 0.46, 0.95))
    t_.add(box(0.62, 0.03, 0.36, 0.012).move(0.0, 0.47, 0.02), "wood", W.split * 0.6)
    q = t_.sub((-0.14, 0.485, 0.0))                      # the pot
    q.add(lathe([(0, 0), (0.055, 0), (0.095, 0.04), (0.10, 0.075), (0.075, 0.115), (0.035, 0.125), (0.035, 0.135), (0.012, 0.14), (0.016, 0.16), (0, 0.165)], 16, 0.8), "paint", W.celadon, wear=0.05)
    q.add(tube(curve([(0.085, 0.045, 0), (0.135, 0.07, 0), (0.16, 0.115, 0)], 4), lambda t: 0.018 - 0.009 * t, 7), "paint", W.celadon, wear=0.05)
    q.add(tube(curve([(-0.08, 0.10, 0), (-0.11, 0.19, 0), (0.0, 0.235, 0), (0.09, 0.19, 0), (0.07, 0.11, 0)], 4), 0.007, 6), "paint", W.split, wear=0.6)
    for x, z in ((0.12, 0.10), (0.20, -0.04), (0.06, -0.08), (0.44, 0.22), (-0.42, 0.24)):
        pot(t_, "cup", 0.036, rng, "celadon", (x, 0.485 if abs(x) < 0.3 else 0.45, z), 11)
        t_.add(lathe([(0, 0), (0.029, 0)][::-1], 10).move(x, 0.485 + 0.032 if abs(x) < 0.3 else 0.482, z), "paint", V(0.22, 0.17, 0.05))
    pot(t_, "jar", 0.07, rng, "blue", (0.36, 0.45, -0.18), 14)
    # a clay stove with a kettle, tea spread to wither, cushions
    s_ = h.sub((-1.15, F + 0.04, -1.05), 0.6)
    s_.add(lathe([(0, 0), (0.15, 0), (0.19, 0.12), (0.18, 0.30), (0.20, 0.33), (0.15, 0.33), (0.13, 0.22), (0, 0.22)], 16, 0.6), "paint", W.earth, wear=0.9)
    s_.add(box(0.13, 0.09, 0.04).move(0, 0.10, 0.175), "glow", V(0.8, 0.30, 0.08), glow=0.6)
    s_.add(lathe([(0, 0.34), (0.11, 0.34), (0.13, 0.40), (0.11, 0.48), (0.04, 0.51), (0.015, 0.54), (0, 0.545)], 14, 0.8), "metal", C.iron * 2, wear=0.8)
    s_.add(tube(curve([(-0.10, 0.48, 0), (-0.09, 0.62, 0), (0.09, 0.62, 0), (0.10, 0.48, 0)], 4), 0.009, 5), "metal", C.iron * 2, wear=0.8)
    s_.add(tube(curve([(0, 0.42, 0.11), (0, 0.45, 0.17), (0, 0.50, 0.19)], 3), 0.015, 6), "metal", C.iron * 2, wear=0.8)
    s_.post((0, 0, 0), 0.2, 0.5)
    for x, z, c_ in ((0.0, 0.95, W.faded), (1.05, -0.25, W.indigo * 1.2), (-1.02, 0.1, W.pale), (0.1, -1.15, W.faded)):
        h.add(lathe([(0, 0), (0.24, 0), (0.28, 0.04), (0.25, 0.085), (0, 0.10)], 16, 1).move(x, F + 0.04, z), "cloth", tone(rng, c_, 0.08))
    tray(h.sub((1.45, F + 0.04, 1.0)), 0.30, rng, W.moss * 0.7)
    basket_at(m, h.point((1.6, F + 0.03, -1.0)), 0.22, 0.30)
    river_lantern(h.sub((0, 3.05, -0.15)), rng, 0.20, 0.30, 1.4, 8, drop=0.35)
    for x, z in ((2.9, 1.0), (-2.95, 0.6), (-1.9, -2.3), (1.5, -2.6), (-1.6, 2.6)):
        tuft(h, (x, 0, z), 0.42, 20, rng, W.reed, 0.8, 0.012)
    h.mark("table", (0.02, F + 0.04 + 0.455, 0.12), 0.0)
    h.mark("seat", (0.1, F + 0.13, -1.15), 0.0)
    h.mark("guest", (0.0, F + 0.13, 0.95), PI)
    h.mark("entry", (0, 0, 3.7), PI)
    return m.save(rays=32, far=2.2)


def mender_house():
    """Su's: open to the lake along its whole front, shelves to the roof, a bench under a lamp, a small round kiln outside. Behind the shelves a
    sliding screen leads to the narrow room where she sleeps"""
    import celadon_rooms as rooms
    import home
    H_ = home.Home("mender_house", 52)
    m, rng, h = H_.m, H_.rng, H_.h
    hx, hz, F, T = 3.3, 2.15, 0.46, 2.95
    BZ = 4.6                                             # how far back the room goes behind the workshop
    zc, hd = (hz - BZ) / 2, (hz + BZ) / 2                # the middle of the whole house, and half its depth
    boulder_base(h, -hx - 0.2, hx + 0.2, -BZ - 0.2, hz + 0.95, F - 0.10, rng, 0.40, 0.05)
    deck(h, -hx - 0.22, hx + 0.22, -BZ - 0.22, hz + 1.0, F, rng, 0.24, color=W.plank * 0.95, solid=0.12)
    steps(h.sub((0.6, 0, hz + 1.0)), 1.9, F, 1, rng, 0.38, W.stone_light)
    roof = gable_shingles(h.sub((0, 0, zc + 0.25)), hx, hd + 0.25, 5.65, T + 0.05, rng, over=1.0, hollow=0.45, lift=0.30, sag=0.12, seed=9, moss=0.6, solid=False)
    y_at = lambda z: roof(z - zc - 0.25)
    home.under_roof(h.sub((0, 0, zc + 0.25)), hx, roof, hd + 1.2, hd + 1.2, T, 0.06)
    for x in (-hx, 0.0, hx):
        for z in (-BZ, -hz, hz):
            if x == 0 and z > -BZ:
                continue
            h.add(tube([(x, F, z), (x + rng.uniform(-0.03, 0.03), (F + T) / 2, z), (x, T, z)], [0.125, 0.115, 0.105], 10), "wood", tone(rng, W.post, 0.1))
            h.post((x, F, z), 0.12, T - F)
    for x in (-hx + 0.1, hx - 0.1):                      # posts of the porch
        culm(h, (x, F, hz + 0.85), (x, y_at(hz + 0.85) - 0.16, hz + 0.85), 0.055, rng, W.cane, step=0.36)
        h.post((x, F, hz + 0.85), 0.07, T - F)
    culm(h, (-hx - 0.35, y_at(hz + 0.85) - 0.18, hz + 0.86), (hx + 0.35, y_at(hz + 0.85) - 0.18, hz + 0.86), 0.05, rng, W.cane)
    round_beam(h, (-hx - 0.3, T - 0.05, hz), (hx + 0.3, T - 0.05, hz), 0.115, rng, bow=0.03)
    round_beam(h, (-hx - 0.3, T - 0.05, -BZ), (hx + 0.3, T - 0.05, -BZ), 0.10, rng)
    for x in (-hx, 0.0, hx):
        round_beam(h, (x, T + 0.02, -BZ - 0.25 if x else -hz - 0.08), (x, T + 0.02, hz + 0.3), 0.10, rng)
        if x:
            round_beam(h, (x, T, zc + 0.2), (x, 5.35, zc + 0.25), 0.07, rng)
        else:
            round_beam(h, (x, T, -0.2), (x, y_at(-0.2) - 0.2, -0.2), 0.07, rng)
    H = T - F
    # walls: river clay behind bamboo on three sides, seen from both sides
    back = h.sub((0, F, -BZ), PI)
    weave(back, (-hx, hx), (0, H), rng, 0.19, [(-2.00, 1.05, -1.10, 1.75), (0.95, 1.05, 1.85, 1.75)], damp=0.35)
    paper_window(back, -1.55, 1.06, 0.84, 0.66, rng, 0.8)
    paper_window(back, 1.40, 1.06, 0.84, 0.66, rng, 0.0, 0.4)
    # between workshop and room: lime on lath, a window over the low shelf, a screen that slides behind the pots
    DX, DW, DH = 2.33, 0.92, 1.90
    wall = h.sub((0, 0, -hz + 0.03))
    lime = dapple(W.lime * 0.86, 0.10, 1.1, 1.0)
    wall.add(panel((-hx, hx), (F, T), [(0.1, F + 1.05, 1.0, F + 1.75), (DX - DW / 2, F, DX + DW / 2, F + DH)], depth=0.05, step=0.4, bare=(1,)), "plaster", lime)
    wall.add(panel((-hx, hx), (T, y_at(-hz) - 0.14), (), step=0.5), "plaster", W.lime * 0.72)
    paper_window(h.sub((0, F, -hz + 0.05)), 0.55, 1.06, 0.84, 0.66, rng, 0.0)
    doorway(h.sub((0, F, -hz + 0.03)), DX, DW, DH, rng, cloth_=0)
    rooms.slides(H_, h.sub((0, F, -hz)), DX, 0.05, DW, DH - 0.05, rng, leaves=1, way=-1, zs=(-0.06,))
    home.hollow(h, hx, hz, F, y_at(-hz) - 0.1, [("front", None), ("left", None), ("right", None), ("back", -DX, DW, DH)], 0.18)
    for k in (-1, 1):
        side = h.sub((k * hx, F, zc), k * PI / 2)
        bed_ = [(-2.55, 1.0, -1.75, 1.6)] if k < 0 else []
        weave(side, (-hd, hd), (0, H), rng, 0.19, bed_, damp=0.35)
        for a_, _, c_, _ in bed_:
            paper_window(side, (a_ + c_) / 2, 1.01, 0.74, 0.58, rng, 0.0)
        weave(side, (-hd - 0.05, hd + 0.05), (H, H + 2.9), rng, 0.19, (), W.old_cane * 0.9, top=lambda x, k=k: y_at(zc - x * k) - 0.12 - F)
        inner = h.sub((k * (hx - 0.035), 0, 0), -k * PI / 2)
        inner.add(panel((-hz, hz), (F, T), (), step=0.4), "plaster", dapple(W.lime * 0.86, 0.10, 1.1, 3.0))
        inner.add(gable((-hz, hz), T, lambda x, k=k: y_at(x * k) - 0.13), "plaster", W.lime * 0.75)
        for y in (F + 0.05, T - 0.05):
            culm(h, (k * (hx + 0.05), y, -BZ), (k * (hx + 0.05), y, hz), 0.035, rng, W.old_cane, seg=6)
        h.solid((k * hx, (F + T) / 2 + 0.5, zc), (0.16, H + 1.0, 2 * hd))
    moon_window(h.sub((-hx - 0.0, F, 0.45), -PI / 2), 0, 1.35, 0.46, rng, 0.8)
    moon_window(At(m, h.point((-hx + 0.05, F, 0.45)), h.yaw + PI / 2), 0, 1.35, 0.46, rng, 0.0, 0.3)
    h.solid((0, (F + T) / 2 + 0.3, -BZ), (2 * hx, H + 0.6, 0.16))
    # shelves along the back, from knee to beam, and on the right wall
    def shelves(f, w, ys, deep, big):
        for x in np.linspace(-w / 2, w / 2, max(2, round(w / 1.05) + 1)):
            for z in (0.05, deep):
                f.add(box(0.045, ys[-1] + 0.35, 0.045).move(x, (ys[-1] + 0.35) / 2, z), "wood", tone(rng, W.post, 0.12))
        for j, y in enumerate(ys):
            f.add(box(w + 0.1, 0.035, deep + 0.06, grain=0, div=(4, 1, 1)).bend(lambda p: p - V(0, 0.012, 0) * np.cos(p[:, :1] / w * TAU * 2)).shift_uv(rng.uniform(0, 5), j).move(0, y, deep / 2 + 0.02), "wood", tone(rng, W.plank, 0.12))
            top = (ys[j + 1] if j + 1 < len(ys) else y + 0.5) - y
            shelf_of(f.sub((-w / 2 + 0.04, y + 0.018, deep * 0.52)), w - 0.08, rng, min(big, top / 2.6), gold=0.25, deep=0.03)
        f.solid((0, ys[-1] / 2 + 0.1, deep / 2), (w, ys[-1] + 0.3, deep + 0.05))
    bk = h.sub((0, F, -hz + 0.10))
    shelves(bk.sub((-1.72, 0, 0)), 2.9, (0.14, 0.62, 1.04, 1.44, 1.82), 0.34, 0.17)
    shelves(bk.sub((1.43, 0, 0)), 0.62, (0.14, 0.62, 1.04, 1.44, 1.82), 0.34, 0.17)
    shelves(h.sub((hx - 0.06, F, -0.35), -PI / 2), 2.0, (0.14, 0.66, 1.10, 1.52), 0.30, 0.17)
    low = h.sub((0.55, F, -hz + 0.36))                   # under the window a low broad shelf, kept free
    low.add(box(1.0, 0.06, 0.62, 0.015, grain=0).move(0, 0.52, 0.02), "wood", W.cypress * 1.5)
    for x in (-0.42, 0.42):
        low.add(box(0.07, 0.5, 0.5, 0.01).move(x, 0.25, 0.02), "wood", W.cypress)
    low.solid((0, 0.27, 0.02), (1.0, 0.55, 0.62))
    # the bench: a thick plank, brushes, half-mended things with their seams of gold
    b = h.sub((-0.75, F, 0.55))
    b.add(worn(box(2.0, 0.085, 0.78, 0.02, div=(4, 1, 1)), 0.014, 1.2, 8).move(0, 0.66, 0), "wood", W.plank * 1.15)
    for x in (-0.85, 0.85):
        b.add(beam([(x, 0.0, -0.30), (x * 0.97, 0.62, -0.24)], 0.08, 0.09, (0, 0, 1)), "wood", W.post)
        b.add(beam([(x, 0.0, 0.30), (x * 0.97, 0.62, 0.24)], 0.08, 0.09, (0, 0, 1)), "wood", W.post)
        b.add(box(0.06, 0.07, 0.55).move(x * 0.98, 0.2, 0), "wood", W.post)
    b.solid((0, 0.35, 0), (2.0, 0.70, 0.78))
    by = 0.704
    pot(b, "vase", 0.13, rng, "blue", (-0.62, by, 0.10), 20, seams=3)
    pot(b, "bowl", 0.14, rng, "celadon", (0.30, by, 0.12), 20, seams=4)
    pot(b, "bowl", 0.11, rng, "white", (0.68, by, -0.10), 18, seams=2)
    pot(b, "cup", 0.04, rng, "celadon", (0.05, by, -0.12), 12)
    for i in range(9):                                   # shards, laid out in order
        a = rng.uniform(0, 6)
        s_ = extrude([(0, 0), (0.055, 0.005), (0.04, 0.045), (0.008, 0.05)], 0.007).scale(rng.uniform(0.7, 1.3)).rot_x(-PI / 2).rot_y(a)
        b.add(s_.move(-0.28 + 0.085 * (i % 5) + rng.uniform(-0.01, 0.01), by + 0.004, 0.20 + 0.09 * (i // 5)), "paint", (W.white, W.celadon, W.blue)[i % 3], wear=0.1)
    q = b.sub((-0.32, by, -0.20))
    q.add(lathe([(0, 0), (0.045, 0), (0.05, 0.10), (0.046, 0.10), (0.04, 0.01), (0, 0.01)], 12, 0.6), "paint", W.blue * 1.2, wear=0.1)
    for i in range(7):                                   # brushes finer than a hair
        a = i * 0.9
        e = V(np.sin(a) * 0.05, 0.27 + 0.02 * (i % 3), np.cos(a) * 0.05)
        cane(q, (np.sin(a) * 0.02, 0.02, np.cos(a) * 0.02), e, 0.0045, rng, W.split if i % 2 else W.dark_cane, 5)
        q.add(lathe([(0.006, 0), (0.007, 0.012), (0, 0.045)], 6, 2).at(e), "cloth", W.smoked * 0.7)
    b.add(lathe([(0, 0), (0.05, 0), (0.055, 0.02), (0.045, 0.02), (0.04, 0.008), (0, 0.008)], 14, 0.6).move(0.10, by, 0.16), "paint", W.white)
    b.add(lathe([(0.0, 0.0095), (0.038, 0.0095)][::-1], 12).move(0.10, by, 0.16), "metal", W.gold, wear=0.1)
    stool(h.sub((-0.75, F, -0.25)), rng, 0.40, 0.19)
    h.add(lathe([(0, 0), (0.17, 0), (0.18, 0.03), (0, 0.045)], 14, 1).move(-0.75, F + 0.40, -0.25), "cloth", W.faded)
    river_lantern(h.sub((-0.75, T - 0.02, 0.55)), rng, 0.18, 0.26, 1.7, 8, drop=0.42)
    # front: blinds, one down on the windward side; indigo over the middle; crates of straw and pots
    fr = h.sub((0, 0, hz + 0.02))
    blind(fr, -2.35, T - 0.12, 1.65, 1.0, rng, sway=0.08)
    blind(fr, 2.35, T - 0.12, 1.65, 0.45, rng, sway=0.08)
    curtain(fr, 0.35, T - 0.14, 2.1, 0.46, rng, W.indigo, 4, 0.02)
    paper_lantern(m, h.point((2.6, y_at(hz + 0.85) - 0.2, hz + 0.86)), 0.15, 0.32, 6, 14, energy=1.0, reach=7)
    c = h.sub((-2.55, F, hz + 0.45), 0.12)
    crate(c, 0.7, 0.34, 0.5, W.plank, rng)
    for i in range(4):
        pot(c, ("bowl", "jar", "cup", "vase")[i], (0.12, 0.10, 0.06, 0.08)[i], rng, ("blue", "celadon", "white", "blue")[i], (-0.22 + 0.15 * i, 0.27, (-0.08, 0.10, -0.1, 0.05)[i]), 12, tilt=0.3 * (i - 1.5))
    for _ in range(3):
        tuft(c, (rng.uniform(-0.25, 0.25), 0.26, rng.uniform(-0.15, 0.15)), 0.16, 12, rng, W.straw, 1.2, 0.006, 0.05)
    for x, z, r, g in ((2.75, hz + 0.35, 0.24, "blue"), (2.25, hz + 0.55, 0.16, "celadon"), (-1.75, hz + 0.6, 0.15, "white")):
        pot(h.sub((x, F, z)), "jar", r, rng, g, seg=20, seams=2 if g == "blue" else 0, wear=0.1)
        h.post((x, F, z), r, r * 1.6)
    # the kiln, round as a jar, its chimney a stack of broken pots
    kx, kz = 5.35, -0.35
    k = h.sub((kx, 0, kz), 0.25)
    clay = lambda p: dapple(W.earth * 0.95, 0.26, 0.9, 3.0, W.smoked)(p) * (0.75 + 0.3 * ease(0.0, 0.8, p[:, 1:2]))
    k.add(worn(lathe([(1.12, DEEP), (1.10, 0.0), (1.08, 0.55), (0.98, 1.00), (0.74, 1.42), (0.42, 1.66), (0.20, 1.72)], 28, 1), 0.05, 1.3, 7), "paint", clay, wear=1.0)
    for i in range(3):
        k.add(lathe([(0.23 - 0.02 * i, 1.62 + 0.42 * i), (0.27 - 0.02 * i, 1.74 + 0.42 * i), (0.25 - 0.02 * i, 1.96 + 0.42 * i), (0.19 - 0.02 * i, 2.05 + 0.42 * i)], 14, 1).move(0.02 * i, 0, 0), "paint", (W.celadon * 0.7, W.earth, W.glaze * 0.8)[i], wear=0.6)
    a = np.linspace(0, PI, 9)
    door_ = [(-0.27, 0.10), (0.27, 0.10)] + [(np.cos(t) * 0.27, 0.42 + np.sin(t) * 0.27) for t in a]
    k.add(extrude(door_, 0.08).move(0, 0, 1.02), "glow", V(0.75, 0.26, 0.07), glow=0.55)
    for i in range(9):
        t = PI * (i + 0.5) / 9
        k.add(worn(box(0.13, 0.17, 0.26, 0.02), 0.01, 3, i).rot_z(t - PI / 2).move(np.cos(t) * 0.36, 0.42 + np.sin(t) * 0.36, 1.03), "stone", tone(rng, W.earth * 1.2, 0.15))
    for s_ in (-1, 1):
        k.add(box(0.17, 0.36, 0.26, 0.02).move(s_ * 0.36, 0.22, 1.03), "stone", tone(rng, W.earth * 1.2, 0.1))
    k.lamp("lamp", (0, 0.5, 1.5), color=(1.0, 0.45, 0.15), energy=0.9, reach=4.0)
    k.post((0, DEEP, 0), 1.1, 2.7)
    firewood(h.sub((3.62, 0, -hz + 0.1)), 1.0, 0.9, rng, 0.45)
    h.solid((4.1, 0.45, -hz + 0.32), (1.0, 0.9, 0.5))
    for i in range(16):                                  # a heap of what could not be saved
        a, r = rng.uniform(0, 6), 0.5 * np.sqrt(rng.uniform())
        pot(h.sub((5.5 + np.cos(a) * r, 0.02 + 0.12 * (0.5 - r), 1.85 + np.sin(a) * r * 0.7)), "bowl", rng.uniform(0.07, 0.13), rng, ("celadon", "blue", "white")[i % 3], tilt=rng.uniform(-1.4, 1.4), seg=9)
    for x, z in ((-3.6, 3.0), (3.7, 3.1), (-3.65, -1.0), (-2.2, -BZ - 0.4), (3.7, -BZ), (4.4, 1.3), (6.5, 0.4), (-1.6, 3.3)):
        for _ in range(2):
            tuft(h, (x + rng.normal(0, 0.12), 0, z + rng.normal(0, 0.12)), 0.42, 14, rng, W.reed, 0.8, 0.012)
    h.mark("bench", (-0.75, F, -0.25), 0.0)
    h.mark("shelf", (0.55, F + 0.55, -hz + 0.34), 0.0)
    h.mark("door", (0.6, F, hz + 0.45), 0.0)
    h.mark("guest", (-0.6, F, 1.35), PI)
    # within
    rr = H_.room.rng
    k = H_.r.sub((0, 0, -(hz + BZ) / 2))
    high = lambda x, z: y_at(np.asarray(z) - (hz + BZ) / 2) - 0.13
    rooms.inner_walls(k, hx, (BZ - hz) / 2, F, T, high, [("front", "door", DX, 0, DW, DH), ("front", "win", 0.55, 1.06, 0.84, 0.66), ("back", "win", -1.55, 1.06, 0.84, 0.66), ("back", "win", 1.40, 1.06, 0.84, 0.66),
                                                     ("left", "win", 0.0, 1.0, 0.76, 0.6)], rr, post=W.cypress * 1.3, lime=dapple(W.lime * 0.93, 0.09, 1.0, 6.0))
    home.boards(H_.r, -hx + 0.1, hx - 0.1, -BZ + 0.1, -hz - 0.06, F + 0.02, rr, W.cypress * 1.45, 0.22)
    rooms.mender_room(H_, F, y_at, rr, hx, -BZ + 0.16, -hz - 0.16)
    return H_.save((0.018, 3.0), rays=30)


# ---------------------------------------------------------------- the buffalo


JOINT = 0.36                                             # radius of the ball where neck and head meet


def hide_paint(muddy, throat=None):
    """slate brown, paler below, two pale chevrons on the throat, dried mud where he has knelt. muddy(p): 0..1"""
    def paint(p):
        c = np.tile(W.hide, (len(p), 1)) * (1 + 0.13 * cloud(p, 1.4, 3) + 0.10 * cloud(p * [1, 0.3, 1], 7, 5))[:, None]
        if throat:
            j, d = V(*throat[0]), norm(V(*throat[1]))
            q = p - j
            along = q @ d - 0.16 * np.abs(q[:, 0]) / JOINT
            under = ease(0.05, -0.12, q[:, 1] - (q @ d) * d[1])
            k = sum(np.exp(-((along - a) / w) ** 2) for a, w in ((-0.30, 0.05), (-0.56, 0.06))) * under
            c = c * (1 - 0.75 * k[:, None]) + W.hide_pale * 0.75 * k[:, None]
        m = np.clip(muddy(p) * (0.75 + 0.55 * cloud(p, 3.2, 9)), 0, 1)[:, None] * 0.85
        return c * (1 - m) + W.mud * m
    return paint


def hoof(m, x, z, r=0.15, yaw=0.0, y=0.0):
    for k in (-1, 1):                                    # cloven
        p = lathe([(0, 0), (r, 0), (r * 1.02, 0.03), (r * 0.82, 0.17), (0, 0.18)], 14, 1).scale(0.52, 1, 1.05).move(k * r * 0.50, 0, -0.02)
        m.add(p.rot_y(yaw).move(x, y, z), "paint", W.horn * 0.55, wear=0.8)


def buffalo_up():
    """Dafu on his feet: 1.85 m at the withers. The neck comes forward to its mark, where the head hangs"""
    m = Model("buffalo_up")
    J = V(0, 1.42, -1.62)
    def f(P):
        q = P * [0.93, 1, 1]
        d = limb(q, [(0, 1.30, -0.92), (0, 1.20, -0.30), (0, 1.17, 0.35), (0, 1.27, 1.0)], [0.50, 0.62, 0.65, 0.50])
        d = soft(d, np.linalg.norm((P - [0, 1.60, -0.62]) * [1.25, 1, 0.75], axis=1) - 0.27, 0.28)
        d = soft(d, limb(P, [(0, 1.36, -0.85), (0, 1.40, -1.25), J], [0.46, 0.39, JOINT * 0.97]), 0.18)
        d = soft(d, limb(P, [(0, 0.98, -1.12), (0, 0.80, -0.92)], [0.22, 0.20]), 0.22)      # dewlap
        d = soft(d, np.linalg.norm((P - [0, 1.62, 1.02]) * [0.9, 1.3, 1], axis=1) - 0.30, 0.2)
        X = P * 1.0
        X[:, 0] = np.abs(X[:, 0])
        d = soft(d, limb(X, [(0.30, 1.18, -0.86), (0.35, 0.86, -0.86)], [0.32, 0.23]), 0.14)
        d = soft(d, limb(X, [(0.35, 0.86, -0.86), (0.35, 0.50, -0.88), (0.35, 0.30, -0.86), (0.35, 0.12, -0.88)], [0.21, 0.155, 0.112, 0.125]), 0.07)
        d = soft(d, limb(X, [(0.30, 1.22, 0.98), (0.36, 0.92, 0.94)], [0.38, 0.27]), 0.14)
        d = soft(d, limb(X, [(0.36, 0.92, 0.94), (0.36, 0.56, 1.14), (0.36, 0.32, 1.12), (0.36, 0.12, 1.08)], [0.25, 0.150, 0.110, 0.125]), 0.07)
        return d
    p = surface(f, (-0.95, -0.02, -2.1), (0.95, 2.05, 1.62), 0.082)
    paint = hide_paint(lambda q: ease(0.95, 0.35, q[:, 1]), (J, (0, 0.12, -1)))
    m.add(p, "paint", paint(p.pos), wear=0.85)
    for x in (-0.35, 0.35):
        hoof(m, x, -0.90)
        hoof(m, x, 1.06)
    hairs(m, [(0, 1.88, -0.62), (0, 1.80, -0.25), (0, 1.79, -1.15)], 0.13)
    m.solid_hull([(x, y, z) for x in (-0.5, 0.5) for y in (0.35, 1.7) for z in (-1.1, 1.35)])
    for x in (-0.35, 0.35):
        for z in (-0.88, 1.1):
            m.solid_cylinder((x, 0, z), 0.16, 0.6)
    m.mark("neck", J, 0.0)
    m.mark("tail", (0, 1.62, 1.33), 0.0)
    m.mark("back", (0, 1.84, 0.05), 0.0)
    return m.save(rays=40, far=1.0)


def hairs(m, spots, l):
    """a few stiff hairs along the crest"""
    rng = np.random.default_rng(6)
    for a, b in zip(spots[:-1], spots[1:]):
        n = 16
        t = rng.uniform(0, 1, (n, 1))
        p = V(*a) + (V(*b) - V(*a)) * t + rng.normal(0, 0.03, (n, 3)) * [1, 0, 1]
        s = V(0.010, 0, 0.004)
        tip = p + V(0, 0.7, 0.55) * l * rng.uniform(0.6, 1.2, (n, 1)) + rng.normal(0, 0.015, (n, 3))
        pos = np.stack([p - s - V(0, 0.03, 0), p + s - V(0, 0.03, 0), tip], 1).reshape(-1, 3)
        m.add(Part(pos, np.tile([0, 1, 0], (n * 3, 1)), np.zeros((n * 3, 2)), np.arange(n * 3).reshape(-1, 3)), "leaf", W.hide * 0.5, glow=0.1, sway=0.1)


def buffalo():
    """Dafu lying where he pleases, forelegs folded under, in no hurry whatever"""
    m = Model("buffalo")
    J = V(0.10, 1.00, -1.42)
    def f(P):
        lean = P.copy()
        lean[:, 0] = P[:, 0] + 0.12 * (0.5 - P[:, 1])    # his weight rests on one hip
        d = limb(lean * [0.84, 1, 1], [(0, 0.80, -0.78), (0, 0.66, -0.20), (0, 0.63, 0.45), (0.02, 0.70, 1.02)], [0.46, 0.62, 0.65, 0.48])
        d = soft(d, np.linalg.norm((P - [0, 1.10, -0.55]) * [1.25, 1, 0.75], axis=1) - 0.27, 0.28)
        d = soft(d, limb(P, [(0.0, 0.86, -0.70), (0.06, 0.95, -1.10), J], [0.45, 0.39, JOINT * 0.97]), 0.18)
        d = soft(d, limb(P, [(0.05, 0.52, -1.10), (0.0, 0.36, -0.90)], [0.24, 0.26]), 0.2)
        d = soft(d, np.linalg.norm((P - [0.0, 1.03, 1.0]) * [0.9, 1.3, 1], axis=1) - 0.28, 0.2)
        # forelegs: one folded under, one stretched a little ahead
        d = soft(d, limb(P, [(-0.42, 0.52, -0.72), (-0.50, 0.24, -1.12)], [0.24, 0.165]), 0.12)
        d = soft(d, limb(P, [(-0.50, 0.21, -1.12), (-0.44, 0.13, -0.72)], [0.16, 0.105]), 0.05)
        d = soft(d, limb(P, [(0.44, 0.50, -0.74), (0.56, 0.22, -1.08)], [0.24, 0.165]), 0.12)
        d = soft(d, limb(P, [(0.56, 0.17, -1.08), (0.60, 0.115, -1.62)], [0.15, 0.10]), 0.05)
        # hindquarters: the great thighs spread on the ground, shanks forward
        d = soft(d, np.linalg.norm((P - [0.58, 0.44, 0.88]) * [1.35, 1.0, 0.82], axis=1) - 0.40, 0.16)
        d = soft(d, np.linalg.norm((P - [-0.52, 0.46, 0.92]) * [1.35, 1.0, 0.82], axis=1) - 0.40, 0.16)
        d = soft(d, limb(P, [(0.72, 0.22, 0.62), (0.86, 0.13, 0.98), (0.88, 0.10, 0.52), (0.86, 0.095, 0.30)], [0.18, 0.13, 0.10, 0.095]), 0.07)
        d = soft(d, limb(P, [(-0.68, 0.22, 0.60), (-0.80, 0.13, 0.80), (-0.84, 0.10, 0.40)], [0.18, 0.12, 0.095]), 0.07)
        return np.maximum(d, 0.0 - P[:, 1])
    p = surface(f, (-1.15, -0.10, -2.0), (1.2, 1.55, 1.7), 0.082)
    paint = hide_paint(lambda q: np.maximum(ease(0.50, 0.08, q[:, 1]) * 0.8, ease(0.32, 0.12, np.linalg.norm((np.abs(q) - [0.53, 0.2, 1.10]) * [1, 1, 0.8], axis=1)) * (q[:, 2] < 0)), (J, (0.1, 0.25, -1)))
    m.add(p, "paint", paint(p.pos), wear=0.85)
    for x, z, yaw, t in ((0.605, -1.74, 0.05, 0.10), (-0.44, -0.60, PI, 0.10), (0.86, 0.17, 0.0, 0.09), (-0.84, 0.28, 0.0, 0.09)):
        for k in (-1, 1):
            q = sphere(0.10, 10, 7).scale(0.55, 0.85, 1.25).move(k * 0.052, 0.09, -0.01)
            m.add(q.rot_y(yaw).move(x, 0, z), "paint", W.horn * 0.55, wear=0.8)
    hairs(m, [(0, 1.38, -0.55), (0, 1.29, -0.15), (0.02, 1.34, -1.0)], 0.13)
    m.solid_hull([(x, 0, z) for x in (-0.8, 0.85) for z in (-1.0, 1.35)] + [(x, 0.9, z) for x in (-0.55, 0.55) for z in (-0.85, 1.2)] + [(0, 1.3, -0.6), (0, 1.2, 1.0)])
    m.solid_hull([(x, y, z) for x in (-0.2, 0.4) for y in (0.5, 1.35) for z in (-1.0, -2.0)])
    m.mark("neck", J, -0.12)
    m.mark("tail", (-0.02, 1.02, 1.36), 0.0)
    m.mark("back", (0, 1.28, 0.1), 0.0)
    return m.save(rays=40, far=1.0)


def buffalo_head():
    """broad and patient, horns swept back like a boat's ribs, small dark eyes; a child's straw hat hangs on one horn"""
    m = Model("buffalo_head")
    def f(P):
        X = P.copy()
        X[:, 0] = np.abs(X[:, 0])
        d = np.linalg.norm(P, axis=1) - JOINT
        d = soft(d, limb(P, [(0, 0.0, 0), (0, 0.04, -0.32), (0, 0.06, -0.47)], [0.33, 0.33, 0.29]), 0.10)
        d = soft(d, limb(P * [0.96, 1, 1], [(0, 0.05, -0.48), (0, -0.13, -0.72), (0, -0.28, -0.90)], [0.265, 0.215, 0.190]), 0.09)
        d = soft(d, np.linalg.norm((P - [0, -0.315, -0.955]) * [0.68, 1.02, 1.0], axis=1) - 0.172, 0.08)    # the wide soft muzzle
        d = soft(d, limb(P, [(0, -0.14, -0.38), (0, -0.30, -0.62), (0, -0.41, -0.86)], [0.21, 0.155, 0.115]), 0.09)
        d = soft(d, np.linalg.norm((X - [0.16, 0.22, -0.43]) * [1, 1.1, 1], axis=1) - 0.115, 0.08)          # where the horns grow
        d = soft(d, np.linalg.norm((X - [0.205, 0.075, -0.60]) * [1, 1.35, 0.8], axis=1) - 0.065, 0.07)     # brows
        return -soft(-d, np.linalg.norm((X - [0.110, -0.255, -1.105]) * [1, 1.2, 0.8], axis=1) - 0.030, 0.03)

    def skin(o, d, off=0.0):
        """where the ray from o along d leaves the hide"""
        o, d = V(*o), norm(V(*d))
        t = np.linspace(0, 0.6, 400)
        return o + d * (t[np.argmax(f(o + d * t[:, None]) > 0)] + off)

    p = surface(f, (-0.55, -0.70, -1.32), (0.55, 0.60, 0.45), 0.047)
    q = p.pos
    c = np.tile(W.hide, (len(q), 1)) * (1 + 0.12 * cloud(q, 2.2, 3))[:, None]
    pale = (ease(-0.70, -0.92, q[:, 2]) * ease(-0.24, -0.36, q[:, 1] + 0.25 * np.abs(q[:, 0])))[:, None] * 0.75
    c = c * (1 - pale) + W.hide_pale * pale
    nose = (ease(-0.98, -1.07, q[:, 2]) * ease(-0.385, -0.33, q[:, 1]))[:, None] * 0.6
    c = c * (1 - nose) + W.hide_pale * 0.62 * nose
    eye = skin((0, -0.02, -0.52), (0.80, 0.14, -0.62), -0.018)
    xs = np.stack([np.abs(q[:, 0]), q[:, 1], q[:, 2]], 1)
    ring_ = ease(0.125, 0.07, np.linalg.norm(xs - eye, axis=1))[:, None] * 0.55
    c = c * (1 - ring_) + W.hide_pale * ring_
    m.add(p, "paint", c, wear=0.8)
    dark = V(0.010, 0.008, 0.008)
    a = np.linspace(-1.75, 1.75, 23)                     # a long mouth, content at its corners
    lip = [skin((0, -0.36, -0.90), (np.sin(t), -0.40 + 0.19 * t * t - 0.06 * np.cos(2 * t), -np.cos(t)), -0.002) for t in a]
    m.add(tube(lip, lambda t: 0.004 + 0.007 * np.sin(t * PI) ** 0.5, 5), "paint", dark * 1.6, wear=0.0)
    for k in (-1, 1):
        side = V(k, 1, 1)
        look = norm(V(k * 0.80, 0.05, -0.60))
        m.add(sphere(0.058, 18, 12).at(eye * side), "paint", dark, wear=0.0)
        m.add(sphere(0.0125, 8, 6).at(eye * side + norm(look + V(-k * 0.10, 0.52, -0.25)) * 0.054), "paint", V(0.75, 0.74, 0.70), wear=0.0)
        a = np.linspace(0.10, PI / 2, 6)                   # the lid, a little heavy
        lid = lathe(np.stack([np.cos(a) * 0.066, np.sin(a) * 0.066], 1), 18, 2)
        up = norm(V(0, 1, 0) - look * 0.42)
        m.add(lid.basis(np.cross(up, look), up, look).at(eye * side), "paint", W.hide * 0.95, wear=0.85)
        m.add(sphere(0.034, 12, 8).scale(1.0, 0.70, 0.6).rot_z(k * 0.5).at(skin((0, -0.27, -0.90), (k * 0.105, 0.03, -0.20), -0.010)), "paint", dark, wear=0.0)
        # horns: out, back and up, ringed at the root
        P = curve([(k * 0.14, 0.235, -0.44), (k * 0.36, 0.30, -0.40), (k * 0.68, 0.36, -0.22), (k * 0.94, 0.47, 0.06), (k * 1.03, 0.64, 0.34), (k * 0.95, 0.80, 0.52)], 7)
        horn = tube(P, lambda t: (0.108 * (1 - t) ** 0.62 + 0.012) * (1 + 0.05 * np.sin(t * 95) * (t < 0.62)), 12, oval=(0.72, 1.15))
        t = horn.uv[:, 0] / horn.uv[:, 0].max()
        m.add(horn, "paint", (W.horn * 0.75)[None] * (1 - 0.55 * ease(0.5, 1.0, t))[:, None] * (1 + 0.20 * np.sin(t * 95) * (t < 0.62))[:, None], wear=0.45)
        # ears: long leaves that hang from below the horns, pale inside
        L = curve([(k * 0.25, 0.10, -0.42), (k * 0.44, 0.09, -0.40), (k * 0.62, -0.01, -0.36), (k * 0.70, -0.15, -0.34)], 4)
        ww = np.interp(np.linspace(0, 1, len(L)), [0, 0.2, 0.55, 0.85, 1], [0.045, 0.085, 0.105, 0.06, 0.004])
        fwd = V(0, -0.35, -1)
        sheet_ = lambda bulge, o: np.stack([L + norm(np.cross(np.gradient(L, axis=0), fwd)) * (ww * e)[:, None] - norm(fwd) * (bulge * (1 - e * e) * ww)[:, None] - norm(fwd) * o for e in (-1, -0.5, 0, 0.5, 1)])
        m.add(sheet(sheet_(0.55, 0.012), (0, 0.35, 1)), "paint", W.hide * 0.95, wear=0.9)
        m.add(sheet(sheet_(0.55, 0.0), (0, -0.35, -1)), "paint", lambda q: W.hide_pale * 0.85, wear=0.9)
    rng = np.random.default_rng(8)                       # a forelock between the horns
    for i in range(15):
        x = (i - 7) * 0.017 + rng.uniform(-0.01, 0.01)
        a = skin((0, 0.05, -0.42), (x * 2.2, 0.30, -0.06 - 0.10 * rng.random()), -0.02)
        l = rng.uniform(0.10, 0.19)
        P = curve([a, a + V(x * 0.5, 0.045, -0.05), a + V(x * 1.1, 0.0, -0.10 - l * 0.35), a + V(x * 1.4, -l * 0.75, -0.13 - l * 0.45)], 3)
        m.add(tube(P, lambda t: 0.016 * (1 - t) ** 0.7 + 0.002, 5, oval=(0.6, 1.4)), "paint", W.hide * rng.uniform(0.38, 0.62), wear=0.9)
    # the hat, hung by its string on his left horn
    c = V(-0.80, 0.42, -0.10)
    hat = lathe([(0.40, -0.010), (0.405, 0.004), (0.20, 0.105), (0.055, 0.205), (0.0, 0.222)], 26, 1)
    hat.merge(lathe([(0.0, 0.200), (0.05, 0.186), (0.19, 0.092), (0.40, -0.010)], 26, 1).invert().flip().invert())
    turn = rot((0, 0, 1), 1.12) @ rot((1, 0, 0), -0.28)
    at = c + V(-0.20, -0.27, -0.06)
    w = 0.5 + 0.5 * np.sin(np.arctan2(hat.pos[:, 2], hat.pos[:, 0]) * 26) * np.sin(np.hypot(hat.pos[:, 0], hat.pos[:, 2]) * 60)
    m.add(hat.turn(turn).at(at), "cloth", W.split * (0.72 + 0.35 * w)[:, None])
    a = np.linspace(0, TAU, 27)[:-1]
    m.add(tube((np.stack([np.cos(a) * 0.40, 0 * a, np.sin(a) * 0.40], 1) @ turn.T) + at, 0.011, 5, closed=True), "paint", W.cane, wear=0.8)
    for z in (-0.16, 0.16):
        m.add(tube(curve([V(0.0, 0.05, z) @ turn.T + at, c + V(-0.03, -0.06, -0.05 + z * 0.35), c + V(0.02, 0.085, z * 0.1), c + V(0.05, 0.0, 0.05)], 5), 0.0075, 5), "cloth", W.faded)
    m.mark("eyes", (0, 0.0, -0.76), 0.0)
    return m.save(rays=48, far=0.6, floor=None)


def brush(m, root, d, rng, l=0.28, n=44):
    """the dark hair at the end of a tail; d: the way it falls"""
    d = norm(V(*d))
    u = norm(np.cross(d, (0.3, 0.2, 1)))
    w = np.cross(d, u)
    a = rng.uniform(0, TAU, n)[:, None]
    out = np.cos(a) * u + np.sin(a) * w
    q = root + out * 0.018 - d * rng.uniform(-0.02, 0.10, (n, 1))
    mid, tip = q + out * 0.035 + d * l * 0.46, q + out * 0.02 + d * l * rng.uniform(0.78, 1.2, (n, 1))
    s = (np.cos(a) * w - np.sin(a) * u) * 0.013
    pos = np.stack([q - s, q + s, mid - s, mid + s, tip], 1).reshape(-1, 3)
    m.add(Part(pos, np.repeat(out, 5, 0), np.zeros((n * 5, 2)), (np.array([(0, 1, 3), (0, 3, 2), (2, 3, 4)])[None] + np.arange(n)[:, None, None] * 5).reshape(-1, 3)), "leaf", W.hide * 0.45, glow=0.1, sway=0.05)


def buffalo_tail():
    """laid round him as he lies: down over the rump and along the ground to one side"""
    m = Model("buffalo_tail")
    P = curve([(0, 0.05, -0.10), (0, 0.0, 0.05), (0.01, -0.22, 0.155), (0.03, -0.55, 0.205), (0.09, -0.83, 0.25), (0.26, -0.955, 0.27), (0.50, -0.965, 0.20)], 5)
    m.add(tube(P, lambda t: 0.058 * (1 - t) ** 1.1 + 0.021, 9), "paint", lambda p: W.hide * (1 + 0.1 * cloud(p, 5, 2))[:, None], wear=0.85)
    brush(m, P[-1], (1, -0.02, -0.40), np.random.default_rng(9))
    return m.save(rays=32, far=0.3, floor=None)


def buffalo_up_tail():
    """thin, with a brush of dark hair; hangs from its root and points a little to +z"""
    m = Model("buffalo_up_tail")
    P = curve([(0, 0.05, -0.09), (0, 0.02, 0.05), (0, -0.16, 0.13), (0, -0.44, 0.14), (0, -0.70, 0.11)], 5)
    m.add(tube(P, lambda t: 0.058 * (1 - t) ** 1.1 + 0.021, 9), "paint", lambda p: W.hide * (1 + 0.1 * cloud(p, 5, 2))[:, None], wear=0.85)
    brush(m, P[-1], (0, -1, 0), np.random.default_rng(9))
    return m.save(rays=32, far=0.3, floor=None)


# ---------------------------------------------------------------- small things


def lotus():
    """one flower to carry: white, rose at the tips, a breath of green at the root of each petal. Stands 0.5 m, origin at the cut end of its stem"""
    m = Model("lotus")
    rng = np.random.default_rng(61)
    top = V(0.02, 0.30, 0.0)
    m.add(tube(curve([(0, 0, 0), (0.03, 0.12, 0.01), top - V(0, 0.015, 0)], 6), lambda t: 0.011 + 0.003 * t, 7), "leaf", W.green_cane * 0.8, glow=0.3)
    # petals: spoon-shaped, in four rounds that open less and less
    for r_, (n, open_, l, w) in enumerate(((8, 1.62, 0.185, 0.060), (8, 1.25, 0.195, 0.064), (8, 0.86, 0.185, 0.058), (6, 0.48, 0.155, 0.048))):
        for i in range(n):
            a = (i + 0.5 * (r_ % 2) + rng.uniform(-0.09, 0.09)) * TAU / n
            o = open_ + rng.uniform(-0.09, 0.09)
            ll = l * rng.uniform(0.93, 1.07)
            def fn(u, v):
                x = (u - 0.5) * 2 * w * np.sin(np.clip(0.06 + v * 0.94, 0, 1) ** 0.72 * PI) ** 0.75
                bend = o * (1 - 0.50 * v)                # curls up towards the tip
                y, z = ll * v * np.cos(bend) , ll * v * np.sin(bend)
                cup = 5.5 * x * x
                return x, y + cup * np.sin(bend), z - cup * np.cos(bend)
            p = patch(5, 7, fn)
            v = np.linalg.norm(p.pos, axis=1) / ll
            col = W.white * (1.0 - 0.06 * r_) * (1 - 0.35 * ease(0.35, 0.0, v)[:, None]) + W.foam * 0.30 * ease(0.4, 0.0, v)[:, None] - V(0.10, 0.42, 0.30) * ease(0.45, 1.05, v)[:, None] ** 1.5
            m.add(p.rot_y(a).at(top), "leaf", np.clip(col, 0, 0.8), glow=0.75, sway=0.04, phase=0.1 * i, shade=0.62 + 0.38 * np.clip(v, 0, 1))
    m.add(lathe([(0.0, -0.022), (0.014, -0.018), (0.024, 0.0), (0.020, 0.012), (0, 0.012)], 10, 1).at(top), "leaf", W.green_cane * 0.7, glow=0.3)
    m.add(lathe([(0.0, 0), (0.016, 0.0), (0.036, 0.045), (0.034, 0.052), (0, 0.054)], 14, 0.6).at(top), "leaf", V(0.50, 0.46, 0.16), glow=0.4)
    for i in range(30):
        a = i * 2.4
        d = V(np.cos(a), 1.6, np.sin(a)) * 0.034
        m.add(rod(top + V(np.cos(a) * 0.018, 0.012, np.sin(a) * 0.018), top + V(0, 0.018, 0) + d, 0.0022, 3), "leaf", V(0.66, 0.56, 0.22), glow=0.6)
    return m.save(rays=40, far=0.15, floor=None)


def glaze_shard():
    """a sherd of the sky: thick green glaze, crackled, over brown clay. 0.34 m across, lies on its back; origin beneath it"""
    m = Model("glaze_shard")
    rng = np.random.default_rng(62)
    edge = np.array([(-0.17, -0.05), (-0.10, -0.13), (0.03, -0.12), (0.10, -0.155), (0.175, -0.03), (0.13, 0.06), (0.05, 0.075), (0.015, 0.15), (-0.08, 0.125), (-0.11, 0.05)])
    seeds = rng.uniform(-0.2, 0.2, (46, 2))
    n = 75
    g = np.linspace(-0.2, 0.2, n)
    X, Z = np.meshgrid(g, g)
    q = np.stack([X.ravel(), Z.ravel()], 1)
    def inside(p):                                       # signed distance to the broken outline
        a, b = edge, np.roll(edge, -1, 0)
        d = np.full(len(p), 1e9)
        s = np.ones(len(p))
        for u, v in zip(a, b):
            e, w = v - u, p - u
            t = np.clip(w @ e / (e @ e), 0, 1)
            d = np.minimum(d, np.linalg.norm(w - e * t[:, None], axis=1))
            c1, c2, c3 = p[:, 1] >= u[1], p[:, 1] < v[1], e[0] * w[:, 1] > e[1] * w[:, 0]
            s = np.where((c1 & c2 & c3) | (~c1 & ~c2 & ~c3), -s, s)
        return s * d
    bowl = lambda p: 0.030 + 1.25 * (p[:, 0] ** 2 + (p[:, 1] + 0.03) ** 2)
    d = np.sort(np.linalg.norm(q[:, None] - seeds[None], axis=2), 1)
    line = np.exp(-((d[:, 1] - d[:, 0]) / 0.0032) ** 2)
    pool = 0.5 + 0.5 * cloud(np.column_stack([q[:, 0], 0 * q[:, 0], q[:, 1]]), 9, 5)
    sd = inside(q)
    col = W.celadon * (0.75 + 0.35 * pool)[:, None] * (1 - 0.62 * line)[:, None]
    lip = ease(-0.014, -0.004, sd)[:, None]
    col = col * (1 - lip) + W.earth * 0.8 * lip
    pos = np.column_stack([q[:, 0], bowl(q) + 0.013 - 0.006 * ease(-0.018, 0, sd), q[:, 1]])
    idx = sheet(pos.reshape(n, n, 3), (0, 1, 0))
    tri = idx.idx[(sd[idx.idx] < 0.0025).all(1)]
    top = Part(pos, idx.nrm, q * 3, tri)
    m.add(top, "paint", col, wear=0.0)
    under = Part(pos - V(0, 0.026, 0), -idx.nrm, q * 3, tri[:, [0, 2, 1]])
    m.add(under, "paint", W.earth * 0.8, wear=0.9)
    e = np.vstack([edge, edge[:1]])
    fine = np.concatenate([e[i] + (e[i + 1] - e[i]) * np.linspace(0, 1, 7)[:-1, None] for i in range(len(edge))] + [e[:1]])
    fine = fine * (1 + 0.012 * np.sin(np.arange(len(fine)) * 1.9))[:, None]
    fine[-1] = fine[0]
    y = bowl(fine)
    rim = np.stack([np.column_stack([fine[:, 0], y + o, fine[:, 1]]) for o in (0.010, -0.002, -0.015)])
    m.add(sheet(rim, lambda p: p * [1, 0, 1]), "paint", lambda p: dapple(W.earth * 1.1, 0.25, 0.1, 1.0)(p), wear=0.9)
    a = np.linspace(0.3, 2.2, 13)                        # a piece of the foot ring, underneath, tells what it was
    m.add(tube(np.stack([np.cos(a) * 0.10, 0 * a + 0.020, np.sin(a) * 0.10 - 0.03], 1), 0.010, 6), "paint", W.earth, wear=0.9)
    return m.save(rays=32, far=0.2, floor=None)


def lake_step():
    """a pier of an old footbridge, three drums of stone that stand in the lake, 2.7 m across. One stands on y = 0; the water is 0.8 m below"""
    m, rng, h = build("lake_step", 71)
    for i, (y0, y1, r, dx, dz) in enumerate(((-0.52, 0.0, 1.35, 0.0, 0.0), (-1.16, -0.53, 1.30, 0.05, -0.04), (-4.2, -1.17, 1.38, -0.03, 0.05))):
        e = 0.05
        rows = [(0.0, y1), (r * 0.5, y1 + 0.004), (r - e * 1.6, y1), (r - e * 0.4, y1 - e * 0.5), (r, y1 - e * 1.6)]
        rows += [(r + 0.015 * np.sin(k * 5 + i), y) for k, y in enumerate(np.linspace(y1 - 0.2, y0 + 0.2, 4 if i < 2 else 7))] + [(r, y0 + e), (r - e, y0), (0.0, y0)]
        p = lathe(rows[::-1], 36, 1.0)

        def look(q, i=i):
            wet = ease(-0.42, -0.86, q[:, 1:2])
            col = dapple(W.stone_light * (1.08 if i == 0 else 0.92), 0.30, 0.9, i * 3.0, W.moss)(q)
            return col * (1 - 0.52 * wet) + W.moss_deep * 0.42 * wet
        h.add(worn(p, 0.030, 1.3, i + 5).rot_y(rng.uniform(0, TAU)).move(dx, 0, dz), "stone", look)
    for a, n in ((0.5, 13), (2.4, 9), (4.4, 15)):       # grass that has found the joint
        tuft(h, (np.cos(a) * 1.29, -0.55, np.sin(a) * 1.29), 0.26, n, rng, W.reed, 0.8, 0.009)
    c = np.arange(16) / 16 * TAU
    m.solid_hull([(np.cos(t) * r, y, np.sin(t) * r) for t in c for r, y in ((1.35, 0.0), (1.35, -3.2))])
    return m.save(rays=32, far=1.0, floor=None)


def cloud_pad():
    """a cushion of pine, 3 m across, soft to land on. y 0 is the top; it hangs in the air, and the mist it rides on is made by worlds/celadon/billow.gd"""
    m = Model("cloud_pad")
    rng = np.random.default_rng(63)
    # the bough that carries the pine: one crooked limb, forked
    bark = lambda q: dapple(C.pine_bark * 1.3, 0.3, 0.5, 2.0, W.moss_deep)(q)
    for pts, r in (([(-1.20, -0.30, 0.30), (-0.7, -0.31, 0.10), (0.0, -0.34, -0.08), (0.65, -0.28, 0.05), (1.32, -0.24, -0.15)], 0.085), ([(-0.55, -0.32, 0.10), (-0.25, -0.30, -0.55), (0.1, -0.25, -1.20)], 0.055),
                   ([(0.1, -0.33, -0.05), (0.35, -0.29, 0.55), (0.25, -0.25, 1.20)], 0.055), ([(0.62, -0.28, 0.04), (0.95, -0.25, 0.65)], 0.035), ([(-0.9, -0.38, 0.2), (-1.0, -0.26, -0.55)], 0.035)):
        m.add(tube(curve(pts, 5), lambda t, r=r: r * (1 - 0.55 * t) * (1 + 0.08 * np.sin(t * 23)), 8), "bark", bark)
    # the pad: cushions of needles, side by side, their tops at one height
    pads = [(0.0, 0.0, 0.78, 0.0)] + [(np.cos(t) * r, np.sin(t) * r, k, y) for t, r, k, y in ((0.1, 0.92, 0.58, -0.02), (0.85, 0.95, 0.50, -0.04), (1.62, 0.90, 0.60, -0.01), (2.45, 0.98, 0.50, -0.05), (3.15, 0.92, 0.60, -0.02),
            (3.95, 0.96, 0.52, -0.04), (4.70, 0.90, 0.60, -0.01), (5.50, 0.98, 0.50, -0.05))]
    def g(P):
        d = np.full(len(P), 9.0)
        for x, z, k, y in pads:
            q = (P - [x, y - 0.135, z]) / [k, 0.135, k]
            d = soft(d, (np.linalg.norm(np.sign(q) * np.abs(q) ** [1, 1.35, 1], axis=1) - 1) * 0.16, 0.02)
        return d
    q = surface(g, (-1.65, -0.36, -1.65), (1.65, 0.06, 1.65), 0.085)
    lit = ease(-0.22, -0.02, q.pos[:, 1])[:, None]
    m.add(q, "leaf", W.moss_deep * 0.42 * (1 - lit) + (W.moss_deep * 0.72 + W.glaze * 0.14) * lit, glow=0.2, sway=0.1)
    t = q.idx[rng.permutation(len(q.idx))]
    size = np.linalg.norm(np.cross(q.pos[t[:, 1]] - q.pos[t[:, 0]], q.pos[t[:, 2]] - q.pos[t[:, 0]]), axis=1)
    size = size * np.where(q.nrm[t[:, 0], 1] > 0.7, 1.7, q.nrm[t[:, 0], 1] > -0.35)       # most stand on top, where one looks
    pick = rng.choice(len(t), 1300, p=size / size.sum())
    foot = (q.pos[t[pick]] * rng.dirichlet((1, 1, 1), 1300)[:, :, None]).sum(1)
    out = norm(q.nrm[t[pick, 0]] + V(0, 0.35, 0) + rng.normal(0, 0.22, (1300, 3)))
    u = norm(np.cross(out, (0.3, 0.2, 1.0)))
    w = np.cross(out, u)
    n = 5                                                # needles from one spot
    b = (rng.uniform(0, TAU, 1300)[:, None] + np.arange(n) * TAU / n).ravel()
    big = lambda a: np.repeat(a, n, 0)
    e = big(u) * np.cos(b)[:, None] + big(w) * np.sin(b)[:, None]
    l = big(rng.uniform(0.085, 0.155, 1300) * (1 + 0.45 * (out[:, 1] < 0.6)))[:, None]
    s = np.cross(big(out), e) * 0.010
    pos = np.stack([big(foot) - s, big(foot) + s, big(foot) + (big(out) * 0.75 + e * 0.72) * l], 1).reshape(-1, 3)
    along = np.tile([0.0, 0.0, 1.0], 1300 * n)
    tint = np.repeat(rng.uniform(0.7, 1.3, 1300 * n), 3)[:, None]
    m.add(Part(pos, np.repeat(big(norm(out * [0.6, 1, 0.6])), 3, 0), np.zeros((len(pos), 2)), np.arange(len(pos)).reshape(-1, 3)), "leaf",
          (W.moss_deep * 0.55 * (1 - along[:, None]) + (W.moss * 0.72 + W.glaze * 0.16) * along[:, None]) * tint, wear=along * 0.4, glow=0.45, sway=along * 0.4, phase=np.repeat(rng.uniform(0, 1, 1300), 3 * n), shade=0.55 + 0.45 * along)
    c = np.linspace(0, TAU, 15)[:-1]
    m.solid_hull([(np.cos(t) * r, y, np.sin(t) * r) for t in c for r, y in ((1.46, -0.14), (1.25, 0.0), (1.1, -0.55))])
    return m.save(rays=32, far=0.8, floor=None)


def polygon_area(P):
    return abs(np.dot(P[:, 0], np.roll(P[:, 1], -1)) - np.dot(P[:, 1], np.roll(P[:, 0], -1))) / 2


def clipped(P, C):
    """what of the flat polygon P lies inside the convex polygon C around the origin"""
    P = [V(*p) for p in P]
    for a, b in zip(C, C[1:] + C[:1]):
        n = V(b[1] - a[1], a[0] - b[0])
        n = n if n @ V(*a) < 0 else -n                   # looks to the middle
        side = [(p - V(*a)) @ n for p in P]
        out = []
        for p, q, i, j in zip(P, P[1:] + P[:1], side, side[1:] + side[:1]):
            if i >= 0:
                out.append(p)
            if i * j < 0:
                out.append(p + (q - p) * i / (i - j))
        P = out
        if not P:
            break
    return np.array(P)


def cloud_terrace():
    """a worn platform on the tallest pinnacle: cracked flags, a rail of rough pine, a round table on one leg, two drum stools"""
    m, rng, h = build("cloud_terrace", 64)
    F = 0.52
    n = 10
    ang = np.linspace(0, TAU, n + 1)[:-1] + PI / n
    R = np.array([5.5, 5.35, 5.6, 5.3, 5.5, 5.45, 5.6, 5.35, 5.55, 5.4])
    corner = np.stack([np.sin(ang) * R, np.cos(ang) * R], 1)
    core = [(x * 0.95, z * 0.95) for x, z in corner]
    h.add(extrude([(x, -z) for x, z in core], F - 0.08 - DEEP).rot_x(-PI / 2).move(0, DEEP, 0), "stone", W.stone_dark * 0.4)
    openings = {2, 7}                                    # the sides where the steps are
    for i in range(n):
        a, b = corner[i], corner[(i + 1) % n]
        l = np.hypot(*(b - a))
        mid = (a + b) / 2
        f = h.sub((mid[0], 0, mid[1]), np.arctan2(mid[0], mid[1]))
        p, col = rubble(rng, l + 0.04, F + 0.75, 0.40, W.stone, 0.06)
        f.add(p.move(-l / 2 - 0.02, -0.80, 0), "stone", col)
        k = round(l / 1.1)
        for j in range(k):
            f.add(worn(box(l / k - 0.015, 0.17, 0.62, 0.035, skip="-z"), 0.018, 1.5, i * 9 + j).shift_uv(rng.uniform(0, 5), 0).move(-l / 2 + (j + 0.5) * l / k, F - 0.08 + rng.uniform(-0.01, 0.01), -0.24), "stone", dapple(tone(rng, W.stone_light, 0.13), 0.3, 0.8, i + j, W.moss))
        if i in openings:
            steps(f.sub((0, 0, 0.04)), 1.9, F, 2, rng, 0.36, W.stone_light)
    m.solid_hull([h.point((x * 1.01, y, z * 1.01)) for x, z in corner for y in (DEEP, F)])
    rows = 13                                            # flags cut to the round
    s = 10.6 / rows
    for i in range(rows):
        z0, z1 = -5.3 + i * s, -5.3 + (i + 1) * s
        x = -5.4 + rng.uniform(0, 0.5)
        while x < 5.4:
            w = rng.uniform(0.7, 1.35)
            q = np.array([(x, z0), (x + w, z0), (x + w, z1), (x, z1)]) + [0.012, 0.012]
            inner = [(cx * 0.905, cz * 0.905) for cx, cz in corner]
            cut = clipped(q[:, :] - [0.024, 0.024], inner)
            c = q.mean(0)
            if len(cut) > 2 and polygon_area(cut) < 0.97 * w * s:       # flags cut to the edge
                if polygon_area(cut) > 0.03:
                    mid = cut.mean(0)
                    flat = extrude([((px - mid[0]) * 0.97, -(pz - mid[1]) * 0.97) for px, pz in cut[::-1]], 0.14, 0.022)
                    h.add(flat.rot_x(-PI / 2).shift_uv(rng.uniform(0, 5), rng.uniform(0, 5)).move(mid[0], F - 0.146 + rng.uniform(-0.008, 0.006), mid[1]), "stone",
                          dapple(tone(rng, W.stone_light * 0.95, 0.14), 0.32, 1.1, i, W.moss))
            elif len(cut) > 2:
                p = worn(box(w - 0.024, 0.16, s - 0.024, 0.03, skip="-y", div=(2, 1, 1)), 0.016, 1.4, int(i * 13 + x * 7))
                h.add(p.rot_x(rng.uniform(-0.008, 0.008)).rot_z(rng.uniform(-0.008, 0.008)).shift_uv(rng.uniform(0, 5), rng.uniform(0, 5)).move(c[0], F - 0.082 + rng.uniform(-0.008, 0.006), c[1]), "stone",
                      dapple(tone(rng, W.stone_light * 0.95, 0.14), 0.32, 1.1, i, W.moss))
            x += w
    h.add(lathe([(5.1, F - 0.09), (0, F - 0.09)], 24), "stone", W.moss_deep * 0.8)
    # the rail: pine with the bark on, every post its own shape
    bark = lambda q: dapple(C.pine_bark * 1.7, 0.3, 0.7, 2.0, W.moss_deep)(q)
    for i in range(n):
        a, b = V(corner[i][0], F, corner[i][1]) * [0.93, 1, 0.93], V(corner[(i + 1) % n][0], F, corner[(i + 1) % n][1]) * [0.93, 1, 0.93]
        P = curve([a - V(0, 0.2, 0), a + V(rng.uniform(-0.05, 0.05), 0.4, rng.uniform(-0.05, 0.05)), a + V(0, 1.02, 0)], 5)
        h.add(tube(P, lambda t: 0.090 * (1 + 0.10 * np.sin(t * 9 + i)) - 0.012 * t, 9), "bark", bark)
        h.add(lathe([(0.083, 0), (0.05, 0.035), (0, 0.045)], 9).at(a + V(0, 1.02, 0)), "wood", W.split * 0.6)
        stub = norm(V(rng.normal(), 0.5, rng.normal()))
        h.add(rod(a + V(0, 0.65, 0), a + V(0, 0.65, 0) + stub * 0.16, 0.035, 6, 0.024), "bark", bark)
        h.post(a, 0.1, 1.05)
        if i in openings:
            continue
        for y, r in ((0.86, 0.062), (0.46, 0.046)):
            mid = (a + b) / 2 + V(0, y - rng.uniform(0.02, 0.07), 0) + V(rng.uniform(-0.04, 0.04), 0, rng.uniform(-0.04, 0.04))
            h.add(tube(curve([a + V(0, y, 0), mid, b + V(0, y, 0)], 5), lambda t, r=r: r * (1 + 0.09 * np.sin(t * 14 + i)) - 0.010 * t, 8), "bark", bark)
        for t in (0.3, 0.68):                            # crooked branches between them
            c = a + (b - a) * t
            h.add(tube(curve([c + V(0, 0.44, 0), c + (b - a) * 0.05 + V(0, 0.64, 0), c + (b - a) * rng.uniform(-0.06, 0.1) + V(0, 0.84, 0)], 3), 0.026, 6), "bark", bark)
        for q in (a, b):
            tie(h, q + V(0, 0.86, 0), norm(b - a) * [1, 0, 1], 0.075, 0.05)
        e = b - a
        h.solid((a + b) / 2 + V(0, 0.48, 0), (np.linalg.norm(e), 0.96, 0.10), -np.arctan2(e[2], e[0]))
    # one post grown tall, with a lamp in its fork
    c = corner[4] * 0.93
    P = curve([(c[0], F + 0.9, c[1]), (c[0] * 1.0 + 0.05, F + 1.5, c[1]), (c[0] * 0.97, F + 2.05, c[1] * 0.98), (c[0] * 0.86, F + 2.45, c[1] * 0.90), (c[0] * 0.76, F + 2.5, c[1] * 0.82)], 6)
    h.add(tube(P, lambda t: 0.080 - 0.048 * t, 9), "bark", bark)
    river_lantern(h.sub(P[-2]), rng, 0.17, 0.28, 1.2, 8)
    # the table on its one leg, a chessboard of worn lines, somebody's cup
    t = h.sub((0.0, F, 2.75))
    t.add(worn(lathe([(0, 0), (0.36, 0), (0.38, 0.05), (0.33, 0.10), (0.20, 0.16), (0.155, 0.30), (0.150, 0.50), (0.21, 0.62), (0.42, 0.68), (0, 0.68)], 22, 0.7), 0.012, 2.2, 3), "stone", dapple(W.stone, 0.3, 0.5, 1.0, W.moss))
    t.add(worn(lathe([(0, 0.67), (0.66, 0.67), (0.70, 0.69), (0.71, 0.75), (0.685, 0.785), (0.60, 0.79), (0, 0.79)], 36, 0.5), 0.010, 1.8, 5), "stone", dapple(W.stone_light, 0.22, 0.5, 2.0, W.moss))
    for i in range(9):
        o = -0.24 + i * 0.06
        for sz, p_ in (((0.006, 0.004, 0.48), (o, 0.793, 0)), ((0.48, 0.004, 0.006), (0, 0.793, o))):
            t.add(box(*sz).move(*p_), "stone", W.stone_dark * 0.6)
    for x, z, k in ((1, 2, 0), (3, 3, 1), (3, 4, 0), (4, 4, 1), (5, 2, 1), (2, 5, 0), (5, 5, 1), (4, 5, 0), (6, 3, 0)):
        t.add(lathe([(0, 0), (0.017, 0.004), (0.017, 0.010), (0, 0.015)], 8, 1).move(-0.24 + x * 0.06, 0.794, -0.24 + z * 0.06), "stone", (W.white * 0.9, W.stone_dark * 0.4)[k])
    pot(t, "cup", 0.042, rng, "celadon", (0.45, 0.79, 0.12), 12)
    pot(t, "gourd", 0.075, rng, "celadon", (0.42, 0.79, -0.22), 14)
    t.post((0, 0, 0), 0.30, 0.68)
    m.solid_cylinder(t.point((0, 0.68, 0)), 0.68, 0.12)
    for a in (0.35, PI - 0.5, PI + 1.0):                 # drums of stone to sit on
        q = t.sub((np.sin(a) * 1.18, 0, np.cos(a) * 1.18))
        q.add(worn(lathe([(0, 0), (0.18, 0), (0.20, 0.03), (0.235, 0.22), (0.20, 0.41), (0.18, 0.44), (0, 0.445)], 20, 0.8), 0.012, 2.4, int(a * 9)), "stone", dapple(tone(rng, W.stone_light, 0.08), 0.28, 0.4, a, W.moss))
        for y in (0.08, 0.36):
            for i in range(12):
                b_ = i * TAU / 12
                rr = 0.212
                q.add(icosphere(0).scale(0.014).move(np.sin(b_) * rr, y, np.cos(b_) * rr), "stone", W.stone)
        q.post((0, 0, 0), 0.22, 0.44)
    for x, z, k in ((-3.9, 2.6, 16), (3.6, 3.1, 14), (4.5, -1.2, 16), (-4.6, -0.8, 14), (0.9, 4.5, 12), (-1.6, -4.6, 14), (2.1, -4.4, 12), (-2.4, 0.4, 7), (2.6, 0.5, 8)):
        tuft(h, (x, F - 0.03, z), 0.26, k, rng, W.reed, 0.9, 0.009)
    h.mark("beacon", (0, F, -1.75))
    h.mark("seat", h_seat(t, PI - 0.5), 0.0)
    h.mark("rail", (0.0, F, 4.45), 0.0)
    return m.save(rays=32, far=2.0)


def h_seat(t, a):
    """the top of a drum stool, in the plan's own frame"""
    c, s = np.cos(-PI), np.sin(-PI)
    x, y, z = t.point((np.sin(a) * 1.18, 0.445, np.cos(a) * 1.18))
    return (c * x + s * z, y, c * z - s * x)


def scarecrow():
    """an old blue coat on two bamboo sticks, one arm waving, a hat with a hole in it; a sparrow has made up its mind"""
    m, rng, h = build("scarecrow", 65)
    culm(h, (0.03, -0.7, 0), (-0.05, 1.72, 0.03), 0.032, rng, W.cane, seg=7, step=0.36)
    L, R = V(-0.72, 1.20, 0.08), V(0.70, 1.52, -0.02)
    arm = curve([L, (-0.3, 1.32, 0.04), (0.25, 1.40, 0.03), R], 5)
    h.add(tube(arm, 0.021, 6), "paint", W.old_cane, wear=0.8)
    tie(h, (-0.04, 1.36, 0.03), (0.15, 1, 0), 0.045, 0.05)
    # the coat
    n, k = 26, 9
    a = np.linspace(0, TAU, n + 1)
    rows = []
    for v in np.linspace(0, 1, k):
        y = 1.44 - 0.80 * v
        w = 0.17 + 0.10 * ease(0, 0.25, v) + 0.10 * v
        fold = 1 + (0.03 + 0.10 * v) * np.sin(a * 6 + 1) + 0.05 * v * np.sin(a * 11)
        rows.append(np.stack([np.cos(a) * w * fold * 1.12 - 0.03 * v, 0 * a + y + 0.04 * v * np.sin(a * 5 + 2) + 0.03 * np.cos(a) * (1 - v), np.sin(a) * w * fold * 0.62 + 0.03], 1))
    coat = lambda p: dapple(W.faded, 0.25, 0.4, 2.0, W.pale)(p) * (1 - 0.35 * ease(0.9, 0.6, p[:, 1:2]))
    h.add(sheet(np.stack(rows), lambda p: (p - V(0, 1, 0.03)) * [1, 0, 1]), "cloth", coat, sway=lambda p: ease(1.3, 0.6, p[:, 1]) * 0.35, phase=0.4)
    h.add(sheet(np.stack([rows[0], rows[0] * [0.1, 1, 0.1] + V(-0.03, 0.05, 0.02)]), (0, 1, 0)), "cloth", coat)
    for (e, s_), t0 in (((L, -1), 0), ((R, 1), 1)):       # sleeves
        path = arm[:9] if s_ < 0 else arm[::-1][:9]
        path = np.array(path)[1:]
        t = np.linspace(0, 1, len(path))[:, None]
        b = np.linspace(0, TAU, 13)
        up = V(0, 1, 0)
        q = np.stack([path + up * (np.cos(c) * (0.105 + 0.02 * np.cos(c * 3)) - 0.05 - 0.05 * (1 - t) * (np.cos(c) < 0)) + V(0, 0, 1) * np.sin(c) * 0.085 for c in b])
        h.add(sheet(q, lambda p, m_=path.mean(0): (p - m_) * [0, 1, 1]), "cloth", coat, sway=0.12, phase=0.2 + 0.4 * t0)
        h.add(straws(np.array([e - V(0, 0.05, 0.05), e + V(0, 0.04, 0.0), e + V(0, -0.02, 0.06)]), V(s_, -0.35, 0), V(0, 0.4, 1), 34, rng, (0.12, 0.28), 0.010), "leaf", W.straw, sway=0.15)
    h.add(straws(rows[-1] * [0.8, 1, 0.8] + V(0, 0.06, 0), V(0, -1, 0), rows[-1] * [1, 0, 1], 90, rng, (0.10, 0.30), 0.012), "leaf", W.straw, sway=0.15)
    h.add(tube([V(np.cos(c) * 0.262 - 0.012, 1.02 + 0.01 * np.sin(c * 3), np.sin(c) * 0.158 + 0.03) for c in a[:-1]], 0.017, 6, closed=True), "rope", W.cord)
    h.add(tube(curve([(0.05, 1.02, 0.19), (0.10, 0.88, 0.22), (0.08, 0.72, 0.24)], 4), 0.012, 5), "rope", W.cord)
    # head: a sack, two stitches for eyes, a face somebody small has drawn
    head = worn(sphere(0.155, 16, 11).scale(0.95, 1.12, 0.92), 0.018, 5, 3).rot_z(0.14).move(-0.055, 1.66, 0.045)
    h.add(head, "cloth", dapple(W.split * 0.85, 0.15, 0.3, 1.0))
    f = h.sub((-0.055, 1.66, 0.185), 0.0)
    for x in (-0.052, 0.050):
        for d in (-1, 1):
            f.add(rod((x - 0.017, 0.022 - 0.017 * d, 0.004), (x + 0.017, 0.022 + 0.017 * d, 0.004), 0.0045, 4), "rope", W.smoked * 0.6)
    f.add(tube(curve([(-0.055, -0.045, -0.003), (-0.01, -0.066, 0.004), (0.055, -0.040, -0.003)], 4), 0.0045, 4), "rope", W.smoked * 0.6)
    h.add(straws(np.array([(-0.15, 1.53, 0.05), (-0.05, 1.51, 0.13), (0.05, 1.54, 0.05), (-0.05, 1.53, -0.05), (-0.15, 1.53, 0.05)]), V(0, -0.8, 0.2), V(0, 0.3, 1), 40, rng, (0.06, 0.14), 0.008), "leaf", W.straw, sway=0.1)
    hat = lathe([(0.36, -0.012), (0.366, 0.0), (0.19, 0.085), (0.05, 0.185), (0, 0.20)], 28, 1).merge(lathe([(0.0, 0.18), (0.18, 0.070), (0.36, -0.012)][::-1], 28, 1).invert())
    w = 0.5 + 0.5 * np.sin(np.arctan2(hat.pos[:, 2], hat.pos[:, 0]) * 28) * np.sin(np.hypot(hat.pos[:, 0], hat.pos[:, 2]) * 62)
    hat.idx = hat.idx[~((np.linalg.norm(hat.pos[hat.idx].mean(1) - V(0.19, 0.07, 0.17), axis=1)) < 0.06)]
    h.add(hat.rot_z(0.20).rot_x(-0.10).move(-0.075, 1.77, 0.045), "cloth", W.straw * (0.78 + 0.32 * w)[:, None])
    h.add(straws(np.array([V(-0.075 + np.cos(c) * 0.35, 1.77 - 0.07 * np.cos(c + PI) * -1, 0.045 + np.sin(c) * 0.35) for c in np.linspace(0, TAU, 14)]), V(0, -1, 0), V(0, 1, 0), 26, rng, (0.03, 0.08), 0.008), "leaf", W.straw)
    # clappers of split bamboo that knock in the wind
    for i, x in enumerate((-0.66, -0.58, -0.49)):
        y = 1.21 + 0.035 * i
        h.add(rod((x, y, 0.07), (x, y - 0.16, 0.07), 0.004, 4), "rope", W.cord)
        cane(h, (x, y - 0.16, 0.07), (x + 0.01, y - 0.40 - 0.04 * (i % 2), 0.07), 0.017, rng, W.green_cane, 6)
    # the sparrow
    b = h.sub((0.52, 1.525, 0.0), -0.5)
    b.add(sphere(0.045, 12, 8).scale(0.85, 0.9, 1.25).rot_x(-0.45).move(0, 0.045, 0), "paint", lambda p: dapple(V(0.24, 0.17, 0.11), 0.3, 0.03, 1.0, V(0.5, 0.46, 0.40))(p), wear=0.9)
    b.add(sphere(0.030, 10, 7).move(0, 0.095, 0.032), "paint", V(0.20, 0.13, 0.08), wear=0.9)
    b.add(lathe([(0.008, 0), (0, 0.022)], 6).rot_x(PI / 2).move(0, 0.092, 0.060), "paint", W.smoked * 0.5)
    b.add(box(0.026, 0.006, 0.075, grain=2).rot_x(0.35).move(0, 0.035, -0.075), "paint", V(0.17, 0.12, 0.08), wear=0.9)
    for k_ in (-1, 1):
        b.add(sphere(0.0055, 6, 4).move(k_ * 0.024, 0.102, 0.048), "paint", W.dark)
    h.post((0, 0, 0), 0.12, 1.5)
    return m.save(rays=32, far=0.8)


def fish_trap():
    """a long bottle of split bamboo laid on its side, its mouth a funnel one way in; weed on it, a stone to hold it down"""
    m = Model("fish_trap")
    rng = np.random.default_rng(66)
    s = At(m)
    L = 1.25
    # it lies along x and rests on the ground
    R = lambda t: 0.27 * (1 - 0.30 * ease(0.0, 0.10, 0.10 - np.minimum(t, 0.10)) - 0.80 * ease(0.55, 0.98, t))
    at = lambda t, a: V((0.5 - t) * L, 0.275 + 0.0 * t + np.cos(a) * R(t), np.sin(a) * R(t))
    n = 26
    for i in range(n):
        a = i * TAU / n
        t = np.linspace(0, 1, 9)
        m.add(tube([at(q, a) for q in t], 0.0075, 4, oval=(0.6, 1.5)), "paint", tone(rng, W.cane, 0.16), wear=0.85)
    for j, t in enumerate(np.linspace(0.015, 0.93, 11)):  # rounds of weaving, two sticks crossing over and under
        a = np.linspace(0, TAU, 53)[:-1]
        for k in (0, 1):
            P = np.stack([np.full(52, (0.5 - t) * L), 0.275 + np.cos(a) * (R(t) + 0.009 * np.cos(a * n / 2 + k * PI)), np.sin(a) * (R(t) + 0.009 * np.cos(a * n / 2 + k * PI))], 1)
            m.add(tube(P, 0.0070, 3, closed=True), "paint", tone(rng, W.old_cane if j % 4 else W.split, 0.12), wear=0.85)
    a = np.linspace(0, TAU, 33)[:-1]
    for t, w in ((0.0, 0.020), (0.95, 0.014)):
        m.add(tube(np.stack([0 * a + (0.5 - t) * L, 0.275 + np.cos(a) * (R(t) + 0.004), np.sin(a) * (R(t) + 0.004)], 1), w, 7, closed=True), "paint", W.cane, wear=0.8)
    for i in range(20):                                  # the funnel inside, its points all turned inwards
        b = i * TAU / 20
        p = [V(L / 2 - x, 0.275 + np.cos(b) * r, np.sin(b) * r) for x, r in ((0.0, 0.195), (0.16, 0.13), (0.36, 0.055))]
        m.add(tube(p, [0.007, 0.006, 0.003], 4), "paint", tone(rng, W.split, 0.15), wear=0.8)
    m.add(tube(curve([at(0.97, 0.5), at(1.0, 0.0) + V(-0.10, 0.10, 0.02), V(-0.95, 0.06, 0.16), V(-1.08, 0.018, 0.42), V(-0.86, 0.018, 0.52), V(-0.72, 0.02, 0.36)], 7), 0.011, 5), "rope", W.cord * 0.8)
    m.add(found_stone((0.17, 0.14, 0.13), 12).move(-0.70, 0.07, 0.34), "stone", W.stone)
    m.add(found_stone((0.13, 0.12, 0.12), 14).move(0.22, 0.04, 0.33), "stone", W.stone * 0.9)
    for t, b in ((0.2, 0.4), (0.45, -0.5), (0.7, 0.2)):   # weed dried on it
        for i in range(5):
            p = at(t + rng.uniform(-0.05, 0.05), b + rng.uniform(-0.3, 0.3))
            o = V(0, 0, np.sin(b))
            m.add(tube(curve([p + V(0, 0.012, 0), p + o * 0.06 + V(0.02, -0.06, 0), p + o * 0.09 + V(0.03, -0.19, 0)], 3), [0.006, 0.007, 0.006, 0.006, 0.005, 0.004, 0.002], 3, oval=(0.4, 2)), "leaf", W.moss_deep * 0.9, glow=0.2, sway=0.1)
    m.solid_hull([at(t, c) for t in (0, 0.55, 1.0) for c in np.arange(6) * TAU / 6])
    return m.save(rays=36, far=0.5)


MAKERS = [float_post, landing, ferry, ferry_oar, bamboo_house_a, bamboo_house_b, mill, mill_wheel, sluice, sluice_gate, sluice_wheel, flume, temple, bronze_bell, moon_gate, tea_pavilion, mender_house,
          buffalo, buffalo_up, buffalo_head, buffalo_tail, buffalo_up_tail, lotus, glaze_shard, lake_step, cloud_pad, cloud_terrace, scarecrow, fish_trap]

if __name__ == "__main__":
    want = sys.argv[1:]
    for make in MAKERS:
        if not want or make.__name__ in want:
            make()
