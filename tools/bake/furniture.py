"""What stands in the rooms, the large pieces. Shared by all worlds: every one hands in its own colours.

    from furniture import desk, rug, load ...          name(at, rng, ...)

at: an At frame (isles_buildings.py) on the floor, +z towards whoever looks at the front. There are two sorts of pieces:
  WALL  the origin is the middle of the back edge: the piece reaches from z = 0 (the wall) to z = its depth
  FREE  the origin is the middle of the piece
Most return a frame on their top, where small things can be put down. People are 1.5 m tall, so seats are 0.38 and tables 0.66 high.
It draws nothing by itself, it only lends."""
import numpy as np

from kit import C, TAU, V, Model, Part, arc, curve, extrude, hexcol, icosphere, lathe, norm, patch, rod, sphere, tube
from isles_buildings import At, K, PI, beam, box, bucket, dapple, hang, pebble, sheet, tone

madder, rust, jade, plum, cream, ash, soot, sootwood = map(hexcol, (0x87493B, 0x9C6642, 0x6F8C78, 0x6E4A5C, 0xE6DBC0, 0xA9A59C, 0x24211F, 0x3E3028))
oiled, worn = K.timber * V(1.42, 1.02, 0.74), K.weathered * V(1.12, 0.98, 0.84)      # the woods of the isles after years of hands and lamp smoke
EMBER, FLAME = V(0.95, 0.12, 0.015), V(1.0, 0.42, 0.09)
BOOKS = (K.blue, K.blue * 0.8, K.sky * 0.75, K.ochre * 0.75, madder, jade * 0.7, K.linen * 0.8, K.blue * 1.25)
CLOTHS = (K.blue, K.linen, K.ochre, K.sky, madder)
WARES = (K.clay, hexcol(0x9DB8A2), K.blue * 1.2, hexcol(0xD9D3C2), hexcol(0x6B5648))


# ---------------------------------------------------------------- helpers


def pick(rng, colors):
    return np.asarray(colors[rng.integers(len(colors))])


def bd(at, rng, w, h, d, x, y, z, color, by=0.1, r=0.0, kind="wood", skip="", rx=0.0, ry=0.0, rz=0.0, **k):
    """a board, its middle at x y z, with a grain and a tone of its own"""
    p = box(w, h, d, r, skip=skip).shift_uv(rng.uniform(0, 5), rng.uniform(0, 5))
    if rx: p.rot_x(rx)
    if ry: p.rot_y(ry)
    if rz: p.rot_z(rz)
    at.add(p.move(x, y, z), kind, tone(rng, color, by), **k)


def quad(x0, x1, y0, y1, z=0.0):
    """a flat piece looking to +z"""
    return Part([(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], [(0, 0, 1)] * 4, [(x0, y0), (x1, y0), (x1, y1), (x0, y1)], [(0, 1, 2), (0, 2, 3)])


def flat(points, z=0.0):
    """a fan of flat triangles looking to +z: petals, leaves, discs. The first point sees all the others, which run counter-clockwise"""
    n = len(points)
    return Part([(x, y, z) for x, y in points], [(0, 0, 1)] * n, points, [(0, i, i + 1) for i in range(1, n - 1)])


def disc(x, y, r, z=0.0, n=14, oval=1.0):
    return flat([(x, y)] + [(x + r * np.cos(a), y + r * oval * np.sin(a)) for a in np.linspace(0, TAU, n + 1)], z)


def cells(P, colors, toward):
    """a surface through a grid of points in which every cell keeps its own flat colour, as threads and patches do. Returns the part and its colours"""
    s = sheet(P, toward)
    nv, nu = np.shape(P)[:2]
    k = (np.arange(nv - 1)[:, None] * nu + np.arange(nu - 1)).ravel()
    q = np.stack([k, k + 1, k + nu + 1, k + nu], 1)
    i = np.arange(len(k))[:, None] * 4
    t = np.concatenate([i + [0, 1, 2], i + [0, 2, 3]])
    p = Part(s.pos[q.ravel()], s.nrm[q.ravel()], s.uv[q.ravel()], t)
    a, b, c = (p.pos[p.idx[:, j]] for j in range(3))
    bad = (np.cross(b - a, c - a) * p.nrm[p.idx].sum(1)).sum(1) < 0
    p.idx[bad] = p.idx[bad][:, [0, 2, 1]]
    return p, np.repeat(np.asarray(colors, float).reshape(-1, 3), 4, 0)


def limb(w, h, out=(0, 0), size=lambda t: 1 + 0 * t, n=5):
    """a leg from the floor up to h. out: how far (x, z) it wanders, as a function of 0..1, or the lean of its foot. size: its thickness on the way"""
    go = out if callable(out) else lambda t: (out[0] * (1 - t), out[1] * (1 - t))
    def fn(p):
        t = p[:, 1] / h
        a, b = go(t)
        s = size(t)
        return np.stack([p[:, 0] * s + a, p[:, 1], p[:, 2] * s + b], 1)
    from kit import box as kbox
    return kbox(w, h, w, div=(1, n, 1), skip="+y-y").move(0, h / 2, 0).bend(fn)


def cloud(u):
    """0..1 to 0..1: the bracketed line under a Chinese table, low at the ends, with a small point in the middle"""
    a = np.abs(np.asarray(u, float) * 2 - 1)
    return np.where(a > 0.8, (1 - a) / 0.2 * 0.55, 0.55 + 0.45 * np.sin(np.clip((0.8 - a) / 0.5, 0, 1) * PI / 2)) - 0.28 * np.clip(1 - a / 0.12, 0, 1)


def apron(at, rng, w, h, y, z, color, x=0.0, yaw=0.0):
    """a carved strip under an edge, hanging from y"""
    u = np.array([0, 0.05, 0.1, 0.17, 0.26, 0.36, 0.44, 0.5, 0.56, 0.64, 0.74, 0.83, 0.9, 0.95, 1])
    X = (u - 0.5) * w
    low = y - h + cloud(u) * h * 0.72
    p = sheet([np.stack([X, low, 0 * X], 1), np.stack([X, 0 * X + y, 0 * X], 1)], (0, 0, 1), np.stack([np.tile(X, (2, 1)), np.stack([low, 0 * X + y])], -1))
    p.merge(sheet([np.stack([X, low, 0 * X], 1), np.stack([X, low, 0 * X - 0.02], 1)], (0, -1, 0)))
    at.sub((x, 0, z), yaw).add(p.shift_uv(rng.uniform(0, 5), 0), "wood", tone(rng, color, 0.06))


def pull(at, x, y, z, color=K.brass, r=0.026, ring=True):
    """a round plate with a ring to pull at"""
    at.add(lathe([(r, 0), (r * 0.8, 0.006), (0, 0.009)], 10).rot_x(PI / 2).move(x, y, z), "metal", color, wear=0.35)
    if ring:
        at.add(tube([V(x + np.cos(a) * r * 0.85, y - r * 0.75 + np.sin(a) * r * 0.85, z + 0.014) for a in np.linspace(0, TAU, 9)[:-1]], 0.005, 4, closed=True), "metal", color * 0.8, wear=0.35)


def pillow(at, w, h, d, x, y, z, color, ry=0.0, rx=0.0, ends=None):
    """a stuffed cushion with four ears, lying at height y. ends: colour of its two ends"""
    p = sphere(1.0, 16, 8)
    def fn(q):
        a = np.sign(q) * np.abs(q) ** 0.62
        t = 1 - 0.55 * np.clip(np.abs(a[:, 0] * a[:, 2]), 0, 1) ** 2
        return np.stack([a[:, 0] * w / 2, q[:, 1] * h / 2 * t, a[:, 2] * d / 2], 1)
    p.warp(fn)
    col = color if ends is None else (lambda q: np.where((np.abs(q[:, :1]) > w * 0.36), ends, color))
    c = col(p.pos) if callable(col) else col
    at.add(p.move(0, h / 2, 0).rot_x(rx).rot_y(ry).move(x, y, z), "cloth", c)


def folded(at, rng, w, h, d, x, y, z, color, layers=3, ry=0.0, trim=None):
    """a quilt or a bolt of cloth, folded; stands on y"""
    from kit import box as kbox
    p = kbox(w, h, d, div=(4, layers * 3, 2), skip="-y").move(0, h / 2, 0)
    f = rng.uniform(0, 6)
    def fn(q):
        k = np.abs(np.sin(q[:, 1] / h * layers * PI)) ** 0.5
        e = np.maximum(np.abs(q[:, 0]) * 2 / w, np.abs(q[:, 2]) * 2 / d)
        s = 1 - 0.07 * (1 - k)
        return np.stack([q[:, 0] * s, q[:, 1] * (1 - 0.10 * e**3 + 0.04 * np.sin(q[:, 0] * 11 + f)), q[:, 2] * s + 0.008 * np.sin(q[:, 0] * 9 + q[:, 1] * 30 + f)], 1)
    col = tone(rng, color, 0.08)
    c = col if trim is None else np.where((np.abs(p.pos[:, :1]) < w * 0.13), trim, col)
    at.add(p.bend(fn).rot_y(ry).move(x, y, z), "cloth", c)


def drape(at, rng, w, l, y, z, drop, colors, patches=(6, 7), puff=0.03, foot=True, sway=0.0):
    """a quilt of patches over a bed w wide, from z on for l metres, hanging down at the sides (and the foot)"""
    nu, nv = patches[0] * 3, patches[1] * 2
    s = np.linspace(-w / 2 - drop, w / 2 + drop, nu + 1)
    t = np.linspace(0, l + (drop * 0.8 if foot else 0), nv + 1)
    S, T = np.meshgrid(s, t)
    f = rng.uniform(0, 6)
    fall = lambda a, edge: np.maximum(np.abs(a) - edge, 0)
    fs, ft = fall(S, w / 2), np.maximum(T - l, 0)
    down = np.maximum(fs, ft)
    lie = np.exp(-down * 14)
    X = np.clip(S, -w / 2, w / 2) + np.sign(S) * np.minimum(fs, 0.03 + 0.12 * fs) + 0.012 * np.sin(T * 9 + f) * (fs > 0)
    Z = z + np.minimum(T, l) + np.minimum(ft, 0.03 + 0.1 * ft) + 0.012 * np.sin(S * 11 + f) * (ft > 0)
    Y = y + lie * (0.02 + puff * (0.55 + 0.45 * np.abs(np.sin(S / (w + 2 * drop) * patches[0] * PI) * np.sin(T / t[-1] * patches[1] * PI))) + 0.022 * np.sin(S * 5 + f) * np.sin(T * 3.3 + f * 2)) - down * (0.95 + 0.05 * np.sin(S * 8 + T * 7))
    grid = np.array([[pick(rng, colors) * rng.uniform(0.86, 1.12) for _ in range(patches[0])] for _ in range(patches[1])])
    col = np.repeat(np.repeat(grid, 2, 0), 3, 1)
    p, c = cells(np.stack([X, Y, Z], -1), col, lambda q: q - V(0, y - 0.5, z + l / 2))
    at.add(p, "cloth", c, sway=sway)
    # the turned-back head of the quilt shows its lining
    x = np.linspace(-w / 2 - 0.028, w / 2 + 0.028, 13)
    ends = -0.16 * np.clip(np.abs(x) / (w / 2) - 0.86, 0, 1) ** 1.3 * 6
    a = np.linspace(-0.4, PI * 0.62, 5)
    roll = np.array([np.stack([x, y + 0.028 + ends + 0.02 + 0.035 * np.sin(b) + 0.008 * np.sin(x * 9 + f), 0 * x + z + 0.10 - 0.05 * np.cos(b) + (0.12 if i == 0 else 0)], 1) for i, b in enumerate(a[::-1])])
    at.add(sheet(roll, (0, 1, 0)), "cloth", cream)


def embers(at, rng, r=0.16, flame=0.16, light=0.55, reach=3.5, logs=3):
    """a small fire on the floor of its frame: logs, coals that glow, flames, and a light"""
    for i in range(logs):
        a = i * 2.2 + rng.uniform(-0.3, 0.3)
        d = V(np.sin(a), 0, np.cos(a)) * r * 0.95
        at.add(rod(d + V(0, 0.018, 0), -d * 0.35 + V(0, 0.045, 0), r * 0.15, 6), "wood", tone(rng, sootwood, 0.2))
    for i in range(8):
        a, q = i * 2.4, r * 0.8 * np.sqrt((i + 0.3) / 8)
        at.add(icosphere(0).scale(r * rng.uniform(0.15, 0.26)).move(np.sin(a) * q, 0.022, np.cos(a) * q), "glow", EMBER * rng.uniform(0.5, 1.0), glow=0.6, phase=rng.uniform())
    for i in range(4 if flame else 0):
        a, q, h = i * 2.1 + 0.5, r * 0.42 * (i > 0), flame * (1.0 if i == 0 else rng.uniform(0.45, 0.75))
        p = lathe([(0, 0), (h * 0.17, h * 0.08), (h * 0.21, h * 0.24), (h * 0.15, h * 0.48), (h * 0.06, h * 0.76), (0.0, h)], 8, 3)
        bend = rng.uniform(0.15, 0.4) * rng.choice([-1, 1])
        at.add(p.warp(lambda v: v + np.stack([bend * h * np.sin(v[:, 1] / h * 4.2) * v[:, 1] / h * 0.6, 0 * v[:, 1], 0 * v[:, 1]], 1)).move(np.sin(a) * q, 0.055, np.cos(a) * q), "glow", lambda v, h=h: EMBER + (FLAME - EMBER) * np.clip(1.15 - (v[:, 1:2] - at.p[1]) / h, 0, 1), glow=0.9)
    if light:
        at.lamp("always", (0, 0.16, r * 0.8), color=(1.0, 0.50, 0.20), energy=light, reach=reach)


def kettle(at, r=0.12, color=K.iron, handle=True, turn=0.5):
    """a round kettle with a spout, standing on its origin"""
    k = at.sub((0, 0, 0), turn)
    k.add(lathe([(0, 0), (r * 0.7, 0), (r, r * 0.55), (r * 0.94, r * 1.0), (r * 0.5, r * 1.38), (r * 0.42, r * 1.38), (r * 0.40, r * 1.46), (r * 0.12, r * 1.56), (r * 0.10, r * 1.66), (r * 0.16, r * 1.74), (0, r * 1.82)], 14, 0.7), "metal", color, wear=0.55)
    k.add(tube(curve([(r * 0.8, r * 0.6, 0), (r * 1.3, r * 0.85, 0), (r * 1.45, r * 1.4, 0)], 3), lambda t: r * (0.2 - 0.09 * t), 6), "metal", color, wear=0.55)
    if handle:
        k.add(tube([V(np.cos(a) * r * 0.8, r * 1.15 + np.sin(a) * r * 1.15, 0) for a in np.linspace(0.05, PI - 0.05, 8)], r * 0.06, 5), "metal", color * 1.2, wear=0.7)
    return at.sub((0, r * 2.3, 0))


def bow(at, r, turn, draw):
    """Any WALL piece bent to the inside of a round wall of radius r. at: the middle of the round room. turn: where the piece's middle stands,
    an angle from +z towards +x. draw(frame): draws the piece straight. What is bent must have cuts along x, the pieces here have"""
    m = Model("flat")
    draw(At(m))
    def fn(p):
        a = turn - p[:, 0] / r
        return np.stack([(r - p[:, 2]) * np.sin(a), p[:, 1], (r - p[:, 2]) * np.cos(a)], 1)
    for kind, ps in m.bins.items():
        for p, col, aux, shade in ps:
            at.add(p.bend(fn), kind, col, wear=aux[:, 0], glow=aux[:, 1], sway=aux[:, 2], phase=aux[:, 3], shade=shade)
    for s in m.shapes:
        c = fn(V(*s["at"])[None])[0]
        yaw = turn - s["at"][0] / r + PI
        if s["type"] == "box":
            at.solid(c, s["size"], yaw + s["yaw"], s["tilt"])
        else:
            at.post(c - V(0, s["height"] / 2, 0), s["radius"], s["height"])


# ---------------------------------------------------------------- what stands on boards


def _book(at, rng, x, y, t, h, d, color, tilt=0.0, front=0.0, marks=None):
    """one string-bound book standing up, its sewn back to the front"""
    f = lambda p: p.move(t / 2, 0, 0).rot_z(tilt).move(x, y, 0)
    at.add(f(box(t - 0.004, h, d, skip="-z-y").move(0, h / 2, front - d / 2)), "cloth", tone(rng, color, 0.14))
    marks.merge(f(group_quads([(-t / 2, t / 2, h * k - 0.0025, h * k + 0.0025) for k in (0.12, 0.37, 0.63, 0.88)], front + 0.002)))


def group_quads(qs, z):
    out = Part()
    for q in qs:
        out.merge(quad(*q, z))
    return out


def _pile(at, rng, x, w, h, front, colors, d=0.19):
    """string-bound books lying on each other, up to h high"""
    y, pages = 0.0, Part()
    while y < h - 0.03:
        t, ww, a = rng.uniform(0.022, 0.042), w * rng.uniform(0.86, 1.0), rng.uniform(-0.09, 0.09)
        c = tone(rng, pick(rng, colors), 0.14)
        g = lambda p: p.rot_y(a).move(x, 0, front - d / 2)
        at.add(g(box(ww, 0.007, d, skip="-z").move(0, y + t - 0.0035, 0).merge(box(ww, 0.007, d, skip="-z-y").move(0, y + 0.0035, 0))), "cloth", c)
        pages.merge(g(box(ww - 0.008, t - 0.012, d - 0.008, skip="-z-y+y").move(0, y + t / 2, 0)))
        y += t
    if pages.count:
        at.add(pages, "paper", cream * 0.9)
        if rng.uniform() < 0.6 and y > 0.07:      # a slip with the title hangs out of the pile
            u, l = x + rng.uniform(-0.25, 0.25) * w, min(y * rng.uniform(0.6, 0.85), 0.13)
            at.add(quad(u - 0.019, u + 0.019, y - 0.012 - l, y - 0.012, front + 0.011), "paper", cream * 1.08)
            at.add(group_quads([(u - 0.009, u + 0.009, y - 0.012 - l * k - 0.018, y - 0.012 - l * k) for k in (0.18, 0.48)], front + 0.0125), "paint", soot, wear=0.9)
    return y


def scroll(at, rng, a, b, r=0.022, color=cream, band=K.blue, knob=oiled, end=False):
    """a rolled picture from a to b, with knobs and a ribbon. end: only its end at b is to be seen, as on a shelf"""
    a, b = V(*a), V(*b)
    l = np.linalg.norm(b - a)
    d = norm(b - a)
    side = norm(np.cross(d, (0, 0, 1) if abs(d[2]) < 0.9 else (1, 0, 0)))
    if end:
        p = lathe([(r, l - 0.13), (r, l - 0.018), (r * 0.45, l - 0.018), (r * 0.45, l), (0, l)], 7, 0.5)
        y, q = p.pos[:, 1], np.hypot(p.pos[:, 0], p.pos[:, 2])
        at.add(p.basis(side, d, np.cross(side, d)).at(a), "paper", np.where(((y > l - 0.0181) & (q < r * 0.6))[:, None], knob if rng.uniform() < 0.6 else band, tone(rng, color, 0.1)))
        return
    p = lathe([(r * 0.45, 0), (r * 0.45, 0.018), (r, 0.018), (r, l - 0.018), (r * 0.45, l - 0.018), (r * 0.45, l), (0, l)], 8, 0.5)
    y = p.pos[:, 1:2]
    col = np.where((y < 0.0181) & (np.hypot(p.pos[:, 0], p.pos[:, 2])[:, None] < r * 0.6) | (y > l - 0.0181) & (np.hypot(p.pos[:, 0], p.pos[:, 2])[:, None] < r * 0.6), knob, tone(rng, color, 0.1))
    m = lathe([(r * 1.04, l * 0.44), (r * 1.1, l * 0.5), (r * 1.04, l * 0.56)], 8)
    at.add(p.basis(side, d, np.cross(side, d)).at(a), "paper", col)
    at.add(m.basis(side, d, np.cross(side, d)).at(a), "cloth", band)


def bowls(at, rng, n=4, r=0.075, color=WARES[1], inside=cream):
    """bowls in each other"""
    for i in range(n):
        q = r * rng.uniform(0.96, 1.03)
        y = i * r * 0.3
        full = i == n - 1
        prof = [(q * 0.42, 0), (q * 0.42, q * 0.14), (q * 0.8, q * 0.36), (q, q * 0.8)] + ([(q * 0.93, q * 0.8), (q * 0.7, q * 0.36), (0, q * 0.2)] if full else [])
        p = lathe(prof[0 if i == 0 else 1:], 10, 0.9)
        at.add(p.move(rng.uniform(-0.004, 0.004), y, rng.uniform(-0.004, 0.004)), "paint", tone(rng, color, 0.08), wear=0.25)


def pot(at, rng, r=0.08, h=0.18, color=K.clay, band=None, lid=True):
    """a small jar with a cloth or wooden lid"""
    k = rng.uniform(0.5, 0.7)
    prof = [(r * 0.6, 0), (r * 0.9, h * 0.25), (r, h * k), (r * 0.75, h * 0.86), (r * 0.55, h * 0.95)] + ([] if lid else [(r * 0.45, h), (r * 0.42, h * 0.8), (0, h * 0.8)])
    p = lathe(prof, 10, 0.9)
    c = tone(rng, color, 0.12)
    at.add(p, "paint", c if band is None else np.where(np.abs(p.pos[:, 1:2] - h * k) < h * 0.05, band, c), wear=0.45)
    if lid:
        at.add(lathe([(r * 0.66, h * 0.93), (r * 0.6, h * 1.05), (0, h * 1.12)], 9), "cloth", tone(rng, K.linen * 0.8, 0.1))


def casket(at, rng, w, h, d, color=oiled, trim=K.brass):
    """a small box with a lid, its middle over the origin"""
    bd(at, rng, w, h * 0.68, d, 0, h * 0.34, 0, color, skip="-y")
    bd(at, rng, w * 1.05, h * 0.3, d * 1.05, 0, h * 0.85, 0, color * 0.85, skip="-y")
    at.add(quad(-w * 0.09, w * 0.09, h * 0.52, h * 0.8, d * 0.54), "metal", trim, wear=0.3)


def load(at, rng, what, w, h, d, colors=None):
    """Things in a row on a board. at: the middle of the board's back edge, on its top; w, h, d: the room there is.
    what: books piles scrolls jars bowls boxes cloth baskets bottles mix, several with + between them share the board, '' leaves it empty,
    or a function(at, w, h, d) of your own"""
    if callable(what):
        return what(at, w, h, d)
    names = what.split("+")
    if len(names) > 1:
        for i, k in enumerate(names):
            load(at.sub((-w / 2 + (i + 0.5) * w / len(names), 0, 0)), rng, k, w / len(names) * 0.96, h, d, colors)
        return
    if what == "mix":
        kinds = [str(rng.choice(["books", "piles", "scrolls", "jars", "bowls", "boxes", "cloth"])) for _ in range(max(1, round(w / 0.4)))]
        return load(at, rng, "+".join(kinds + [""] if len(kinds) == 1 else kinds), w, h, d, colors)
    x, end, marks = -w / 2 + 0.01, w / 2 - 0.01, Part()
    if what in ("books", "piles"):
        cs = colors or BOOKS
        deep = min(d - 0.03, 0.19)
        while x < end - 0.05:
            if what == "piles" or rng.uniform() < 0.55 and end - x > 0.13:
                ww = min(rng.uniform(0.15, 0.2), end - x)
                if ww < 0.11:
                    break
                y = _pile(at, rng, x + ww / 2, ww, h * rng.uniform(0.35, 0.8), deep + 0.02, cs, deep)
                if y < h * 0.45 and rng.uniform() < 0.5:
                    pot(at.sub((x + ww / 2, y, deep * 0.6)), rng, 0.04, 0.08, pick(rng, WARES))
                x += ww + 0.02
            else:
                n, c, tall = rng.integers(4, 9), pick(rng, cs), min(h * 0.88, rng.uniform(0.21, 0.27))
                for i in range(n):
                    t = rng.uniform(0.022, 0.042)
                    if x + t > end:
                        break
                    if rng.uniform() < 0.3:
                        c, tall = pick(rng, cs), min(h * 0.9, rng.uniform(0.19, 0.28))
                    _book(at, rng, x, 0, t, tall * rng.uniform(0.97, 1.0), deep, c, 0.0, deep + 0.015 + rng.uniform(-0.012, 0.006), marks)
                    x += t
                if end - x > 0.12 and rng.uniform() < 0.8:      # the last one leans
                    t, q = 0.028, rng.uniform(0.16, 0.24)
                    _book(at, rng, x + tall * np.sin(q) * 0.98, 0, t, tall * 0.96, deep, pick(rng, cs), q, deep + 0.01, marks)
                    x += tall * np.sin(q) + t + 0.015
        if marks.count:
            at.add(marks, "cloth", cream * 0.9)
    elif what == "scrolls":
        n = max(2, int(w / 0.062))
        l, level = min(d + 0.02, 0.3), 0
        while n > 0 and (level + 1) * 0.055 < h * 0.8:
            for i in range(n):
                if level and rng.uniform() < 0.15:
                    continue
                xx = (i - (n - 1) / 2) * 0.056 + rng.uniform(-0.004, 0.004)
                scroll(at, rng, (xx, 0.027 + level * 0.047, d - l + rng.uniform(-0.01, 0.03)), (xx + rng.uniform(-0.01, 0.01), 0.027 + level * 0.047, d + rng.uniform(-0.02, 0.03)), 0.026, pick(rng, (cream, cream * 0.85, K.linen)), pick(rng, BOOKS), end=True)
            level += 1
            n -= rng.integers(1, 3)
    elif what in ("jars", "bottles", "bowls", "boxes", "baskets"):
        cs = colors or (WARES if what != "boxes" else (K.timber, madder * 0.8, K.pale, K.blue * 0.8))
        while x < end - 0.08:
            if what == "jars":
                r = min(rng.uniform(0.055, 0.1), h * 0.36, (end - x) / 2, d * 0.45)
                pot(at.sub((x + r, 0, d * 0.55 + rng.uniform(-0.02, 0.02))), rng, r, min(h * 0.85, r * rng.uniform(1.7, 2.6)), pick(rng, cs), cream if rng.uniform() < 0.3 else None)
            elif what == "bottles":
                r = min(rng.uniform(0.035, 0.055), (end - x) / 2)
                hh = min(h * 0.85, r * rng.uniform(4.0, 5.2))
                at.add(lathe([(r * 0.7, 0), (r, hh * 0.2), (r * 0.95, hh * 0.45), (r * 0.3, hh * 0.68), (r * 0.26, hh * 0.92), (r * 0.42, hh), (0, hh)], 9, 0.9).move(x + r, 0, d * 0.55), "paint", tone(rng, pick(rng, cs), 0.15), wear=0.3)
            elif what == "bowls":
                r = min(rng.uniform(0.06, 0.085), (end - x) / 2, h * 0.45)
                bowls(at.sub((x + r, 0, d * 0.55 + rng.uniform(-0.01, 0.02))), rng, int(np.clip((h * 0.8 - r * 0.8) / (r * 0.3), 1, rng.integers(2, 6))), r, pick(rng, cs))
            elif what == "boxes":
                r = min(rng.uniform(0.07, 0.13), (end - x) / 2)
                hh = min(h * 0.8, rng.uniform(0.09, 0.17))
                casket(at.sub((x + r, 0, d * 0.5), rng.uniform(-0.08, 0.08)), rng, r * 1.9, hh, d * 0.62, pick(rng, cs))
            else:
                r = min(rng.uniform(0.09, 0.13), (end - x) / 2, d * 0.5)
                at.add(lathe([(r * 0.75, 0), (r, min(h * 0.6, 0.16)), (r * 1.05, min(h * 0.6, 0.16) + 0.012), (r * 0.9, min(h * 0.6, 0.16)), (0, min(h * 0.6, 0.16) * 0.7)], 12, 0.6).move(x + r, 0, d * 0.52), "rope", tone(rng, K.straw * V(1.35, 1.2, 0.95), 0.15))
            x += 2 * r + rng.uniform(0.015, 0.05)
    elif what == "cloth":
        while x < end - 0.14:
            ww, y = min(rng.uniform(0.24, 0.34), end - x), 0.0
            while y < h * 0.5:
                t = rng.uniform(0.045, 0.07)
                folded(at, rng, ww * rng.uniform(0.92, 1), t, d * 0.8, x + ww / 2, y, d * 0.52, pick(rng, colors or CLOTHS), 2)
                y += t * 0.94
            x += ww + 0.03


# ---------------------------------------------------------------- tables


def low_table(at, rng, w=0.9, d=0.58, h=0.3, color=oiled, solid=True):
    """FREE. a tea table to kneel at: curled ends, carved apron, legs like a cat's"""
    r = 0.02
    bd(at, rng, w, 0.03, d, 0, h - 0.015, 0, color * 1.12, 0.05, 0.014)
    bd(at, rng, w - 0.05, 0.02, d - 0.05, 0, h - 0.04, 0, color * 0.7, skip="+y")
    for s in (-1, 1):
        at.add(tube([(s * (w / 2 - 0.012), h + 0.002, -d / 2 + 0.01), (s * (w / 2 - 0.012), h + 0.002, d / 2 - 0.01)], r, 7), "wood", tone(rng, color, 0.05))
        for q in (-1, 1):
            leg = limb(0.055, h - 0.045, lambda t: (s * 0.03 * np.sin(t * PI * 2.0 - 0.4) * (1 - t * 0.3), q * 0.03 * np.sin(t * PI * 2.0 - 0.4) * (1 - t * 0.3)), lambda t: 0.72 + 0.5 * t**2 + 0.35 * np.clip(0.2 - t, 0, 1) / 0.2, 6)
            at.add(leg.move(s * (w / 2 - 0.07), 0, q * (d / 2 - 0.06)), "wood", tone(rng, color, 0.08))
    for f, l, z in ((at, w, d), (at.sub((0, 0, 0), PI), w, d), (at.sub((0, 0, 0), PI / 2), d, w), (at.sub((0, 0, 0), -PI / 2), d, w)):
        apron(f, rng, l - 0.17, 0.08, h - 0.045, z / 2 - 0.05, color)
    if solid:
        at.solid((0, h / 2, 0), (w, h, d))
    return at.sub((0, h, 0))


def round_table(at, rng, r=0.45, h=0.66, color=oiled):
    """FREE. a round table on a drum of four bowed legs; h 0.3 makes it one to kneel at"""
    at.add(lathe([(r * 0.93, h - 0.035), (r, h - 0.025), (r, h - 0.008), (r * 0.985, h), (0, h)], 28, 0.5), "wood", tone(rng, color * 1.1, 0.05))
    at.add(lathe([(r * 0.78, h - 0.1), (r * 0.8, h - 0.035)], 20), "wood", color * 0.8)
    for i in range(5):
        a = i * TAU / 5 + 0.3
        leg = limb(0.05, h - 0.05, lambda t: (0 * t, r * 0.16 * np.sin(t * PI) - 0.02), lambda t: 0.8 + 0.3 * t**2 + 0.3 * np.clip(0.12 - t, 0, 1) / 0.12, 6)
        at.add(leg.move(0, 0, r * 0.62).rot_y(a), "wood", tone(rng, color, 0.08))
    at.add(tube([V(np.sin(a) * r * 0.62, h * 0.14, np.cos(a) * r * 0.62) for a in np.linspace(0, TAU, 17)[:-1]], 0.016, 5, closed=True), "wood", color * 0.8)
    at.post((0, 0, 0), r * 0.95, h)
    return at.sub((0, h, 0))


def high_table(at, rng, w=1.2, d=0.7, h=0.66, color=oiled, top=None):
    """FREE. a table for chairs: three broad boards in a frame, straight legs with a low rail, small carved corners"""
    top = color * 1.15 if top is None else top
    for i in range(3):
        bd(at, rng, w - 0.14, 0.028, (d - 0.02) / 3 - 0.004, 0, h - 0.016 + rng.uniform(-0.0015, 0.0015), (i - 1) * (d - 0.02) / 3, top, 0.09, skip="-y")
    for s in (-1, 1):
        bd(at, rng, 0.075, 0.038, d + 0.012, s * (w / 2 - 0.035), h - 0.018, 0, color, 0.08, 0.013)
        for q in (-1, 1):
            at.add(limb(0.062, h - 0.036, (s * 0.02, q * 0.015), lambda t: 0.82 + 0.18 * t, 2).move(s * (w / 2 - 0.075), 0, q * (d / 2 - 0.065)), "wood", tone(rng, color, 0.1))
    for f, l, z in ((at, w, d), (at.sub((0, 0, 0), PI), w, d), (at.sub((0, 0, 0), PI / 2), d, w), (at.sub((0, 0, 0), -PI / 2), d, w)):
        apron(f, rng, l - 0.2, 0.11, h - 0.03, z / 2 - 0.055, color * 0.95)
    for s in (-1, 1):
        bd(at, rng, 0.035, 0.035, d - 0.13, s * (w / 2 - 0.062), h * 0.2, 0, color * 0.9)
    bd(at, rng, w - 0.13, 0.04, 0.035, 0, h * 0.2, 0, color * 0.9)
    at.solid((0, h / 2, 0), (w, h, d))
    return at.sub((0, h, 0))


def desk(at, rng, w=1.3, d=0.62, h=0.68, color=oiled, metal=K.brass, busy=True):
    """WALL. a writing desk seen from the chair's side: two stacks of drawers, one left open with papers in it, upturned ends. busy: paper, brushes, ink stone"""
    sw = w * 0.27
    bd(at, rng, w, 0.034, d, 0, h - 0.017, d / 2, color * 1.15, 0.05, 0.014)
    for s in (-1, 1):
        at.add(sheet([[(s * (w / 2 - 0.03 + 0.05 * t), h + 0.045 * t * t, z) for z in (0.01, d - 0.01)] for t in np.linspace(0, 1, 5)], (-s * 0.3, 1, 0)), "wood", color)
        at.add(sheet([[(s * (w / 2 + 0.0 + 0.026 * t), h - 0.03 + 0.075 * t, z) for z in (0.01, d - 0.01)] for t in (0, 1)], (s, 0, 0)), "wood", color * 0.9)
        x = s * (w / 2 - sw / 2 - 0.03)
        f = at.sub((x, 0, 0))
        n = 3 if s < 0 else 2
        y0, y1 = 0.15, h - 0.036
        bd(f, rng, sw, y1 - y0, d - 0.06, 0, (y0 + y1) / 2, d / 2 - 0.005, color * 0.85, 0.05, skip="+y")
        for q in (-1, 1):
            for z in (0.04, d - 0.05):
                f.add(limb(0.05, y0 + 0.02, lambda t: (q * 0.012 * np.cos(t * PI), 0 * t), lambda t: 0.75 + 0.3 * t, 3).move(q * (sw / 2 - 0.025), 0, z), "wood", color * 0.8)
        apron(f, rng, sw - 0.09, 0.05, y0 + 0.004, d - 0.04, color * 0.9)
        for i in range(n):
            hh = (y1 - y0) / n
            y = y0 + (i + 0.5) * hh
            out = 0.13 if (s > 0 and i == n - 1) else rng.uniform(0, 0.008)
            z = d - 0.035 + out
            bd(f, rng, sw - 0.05, hh - 0.03, 0.022, 0, y, z, color * 1.08, 0.1)
            pull(f, 0, y + 0.012, z + 0.011, metal)
            if out > 0.05:
                for q in (-1, 1):
                    bd(f, rng, 0.012, hh - 0.06, out, q * (sw / 2 - 0.045), y, z - out / 2, color)
                f.add(sheet([[(-sw / 2 + 0.05, y - 0.02, z - out), (sw / 2 - 0.05, y - 0.02, z - out)], [(-sw / 2 + 0.05, y - 0.02, z), (sw / 2 - 0.05, y - 0.02, z)]], (0, 1, 0)), "wood", color * 0.5)
                for j in range(3):
                    f.add(box(0.15, 0.003, 0.12, skip="-y").rot_x(rng.uniform(-0.5, -0.25)).rot_y(rng.uniform(-0.4, 0.4)).move(rng.uniform(-0.05, 0.05), y + 0.045 + 0.01 * j, z - 0.055), "paper", tone(rng, cream, 0.08))
    gap = w - 2 * sw - 0.06
    apron(at, rng, gap, 0.09, h - 0.034, d - 0.05, color)
    bd(at, rng, gap, h * 0.5, 0.02, 0, h * 0.7, 0.03, color * 0.6, skip="-z")
    top = at.sub((0, h, d / 2))
    if busy:
        writing_things(top.sub((0, 0, 0.03)), rng)
    at.solid((0, h / 2, d / 2), (w, h, d))
    return top


def writing_things(at, rng, ink=K.blue * 0.3):
    """a sheet with a few lines of writing, weights, ink stone, brushes in a pot: lies on a table, 0.8 x 0.3"""
    f = at.sub((-0.02, 0, 0), -0.07)
    f.add(sheet([[(x, 0.004 + 0.012 * max(0, abs(x) - 0.17) * 8, z) for x in (-0.23, -0.17, 0, 0.17, 0.23)] for z in (-0.13, 0.15)], (0, 1, 0)), "paper", cream)
    lines = Part()
    for i in range(6):
        x, z = 0.15 - i * 0.045, -0.10
        while z < (0.12 if i < 4 else -0.02):
            l = rng.uniform(0.014, 0.024)
            lines.merge(quad(-0.009, 0.009, -l / 2, l / 2).rot_x(-PI / 2).rot_y(rng.uniform(-0.3, 0.3)).move(x + rng.uniform(-0.002, 0.002), 0.0062, z))
            z += l + 0.012
    f.add(lines, "paint", ink, wear=0.9)
    for x in (-0.1, 0.1):
        f.add(box(0.13, 0.014, 0.022).move(x, 0.012, -0.12), "metal", K.brass * 0.8, wear=0.4)
    g = at.sub((0.33, 0, -0.02), 0.2)
    g.add(box(0.11, 0.024, 0.15, 0.0).move(0, 0.012, 0), "stone", soot * 2)
    g.add(disc(0, 0.018, 0.038, 0, 12).rot_x(-PI / 2).move(0, 0.0255, 0), "paint", soot * 0.4, wear=0.0)
    g.add(box(0.022, 0.05, 0.03).rot_z(0.2).move(0.045, 0.045, -0.055), "paint", soot, wear=0.4)
    p = at.sub((-0.38, 0, -0.08))
    p.add(lathe([(0.04, 0), (0.045, 0.02), (0.04, 0.11), (0.046, 0.12), (0.036, 0.12), (0.034, 0.06), (0, 0.06)], 10, 0.6), "paint", tone(rng, WARES[1], 0.1), wear=0.2)
    for i in range(4):
        a = i * 1.7 + 0.4
        o = V(np.sin(a) * 0.045, 0.24 + 0.02 * (i % 3), np.cos(a) * 0.03)
        p.add(rod((-o[0] * 0.3, 0.05, 0), o, 0.0055, 5), "wood", K.bamboo)
        p.add(lathe([(0.007, 0), (0.011, 0.018), (0, 0.055)], 6, 2).at(o), "rope", (sootwood, cream * 0.8)[i % 2])


# ---------------------------------------------------------------- seats


def stool(at, rng, r=0.16, h=0.38, color=worn, style="round", cushion=None):
    """FREE. style: round (three splayed legs), square (four), drum (a bellied tub with holes, of glazed clay)"""
    f = at.sub((0, 0, 0), rng.uniform(-0.5, 0.5))
    if style == "drum":
        prof = [(r * 0.8, 0), (r * 0.86, h * 0.06), (r * 1.08, h * 0.35), (r * 1.1, h * 0.55), (r * 0.9, h * 0.94), (r * 0.82, h), (0, h * 1.01)]
        f.add(lathe(prof, 18, 0.7), "paint", tone(rng, color, 0.05), wear=0.2)
        for k in (0.14, 0.86):
            q = np.interp(h * k, [p[1] for p in prof[:6]], [p[0] for p in prof[:6]])
            for i in range(14):
                f.add(icosphere(0).scale(0.011).move(0, h * k, q + 0.003).rot_y(i * TAU / 14), "paint", color * 1.5, wear=0.2)
        for i in range(4):
            f.add(disc(0, h * 0.5, r * 0.34, r * 1.11, 10, 1.1).merge(disc(0, h * 0.5, r * 0.24, r * 1.118, 10, 1.1)).rot_y(i * PI / 2 + 0.4), "paint", np.repeat([color * 1.6, color * 0.18], 12, 0), wear=0.5)
        f.post((0, 0, 0), r * 1.05, h)
    else:
        n = 3 if style == "round" else 4
        if n == 3:
            f.add(lathe([(r * 0.8, h - 0.045), (r * 0.98, h - 0.035), (r, h - 0.012), (r * 0.94, h), (r * 0.5, h - 0.008), (0, h - 0.01)], 16, 0.7), "wood", tone(rng, color * 1.1, 0.08))
        else:
            bd(f, rng, 2 * r, 0.035, 1.8 * r, 0, h - 0.018, 0, color * 1.1, r=0.013)
        for i in range(n):
            a = (i + 0.5) * TAU / n
            d = V(np.sin(a), 0, np.cos(a) * (1 if n == 3 else 0.9)) * (1 if n == 3 else 1.25)
            f.add(rod(d * r * 1.05, d * r * 0.62 + V(0, h - 0.03, 0), 0.02, 7, 0.024), "wood", tone(rng, color, 0.12))
            b = (i + 1.5) * TAU / n
            e = V(np.sin(b), 0, np.cos(b) * (1 if n == 3 else 0.9)) * (1 if n == 3 else 1.25)
            y = h * (0.36 + 0.07 * (i % 2))
            f.add(rod(d * r * 0.9 + V(0, y, 0), e * r * 0.9 + V(0, y, 0), 0.011, 5), "wood", tone(rng, color * 0.9, 0.12))
        f.post((0, 0, 0), r, h)
    if cushion is not None:
        pillow(f, r * 2.1, 0.07, r * 2.1, 0, h - 0.012, 0, cushion)
        h += 0.055
    return at.sub((0, h, 0))


def chair(at, rng, w=0.46, d=0.42, h=0.38, back=0.98, color=oiled, arms=False, cushion=K.blue):
    """FREE. a chair whose top rail turns up at its ends like an official's hat; the sitter looks to +z. cushion: a colour or None"""
    f = at.sub((0, 0, 0), rng.uniform(-0.04, 0.04))
    bd(f, rng, w, 0.035, d, 0, h - 0.018, 0, color * 1.08, 0.05, 0.013)
    for s in (-1, 1):
        f.add(limb(0.042, h - 0.03, (s * 0.015, 0.015), lambda t: 0.85 + 0.15 * t, 2).move(s * (w / 2 - 0.035), 0, d / 2 - 0.035), "wood", tone(rng, color, 0.08))
        f.add(tube(curve([(s * (w / 2 - 0.02), 0, -d / 2 + 0.01), (s * (w / 2 - 0.035), h, -d / 2 + 0.035), (s * (w / 2 - 0.04), (h + back) / 2, -d / 2 + 0.02), (s * (w / 2 - 0.05), back - 0.02, -d / 2 - 0.05)], 3), 0.02, 6), "wood", tone(rng, color, 0.06))
        bd(f, rng, 0.022, 0.03, d - 0.08, s * (w / 2 - 0.033), h * 0.33, 0, color * 0.9)
        if arms:
            f.add(tube(curve([(s * (w / 2 - 0.035), h + 0.24, -d / 2 + 0.03), (s * (w / 2), h + 0.22, 0), (s * (w / 2 + 0.02), h + 0.19, d / 2)], 4), 0.016, 6), "wood", tone(rng, color, 0.06))
            f.add(rod((s * (w / 2 - 0.02), h, d / 2 - 0.08), (s * (w / 2 + 0.01), h + 0.2, d / 2 - 0.07), 0.013, 6), "wood", color)
    bd(f, rng, w - 0.07, 0.035, 0.022, 0, h * 0.2, d / 2 - 0.03, color * 0.9)
    bd(f, rng, w - 0.07, 0.03, 0.022, 0, h * 0.4, -d / 2 + 0.03, color * 0.9)
    apron(f, rng, w - 0.1, 0.07, h - 0.034, d / 2 - 0.03, color)
    x = np.linspace(-1, 1, 11)
    f.add(tube(np.stack([x * w * 0.64, back - 0.015 + 0.04 * np.abs(x) ** 3 + 0.02 * np.cos(x * PI / 2), -d / 2 - 0.05 - 0.035 * np.abs(x) ** 2 + 0.01], 1), lambda t: 0.017 + 0.011 * np.cos((t - 0.5) * PI), 7), "wood", tone(rng, color, 0.05))
    sp = np.linspace(0, 1, 7)
    zz = -d / 2 + 0.035 + 0.035 * np.sin(sp * TAU) * 0.7 - 0.085 * sp
    path = np.stack([0 * sp, h + sp * (back - h), zz], 1)
    f.add(beam(path, 0.13, 0.014, (0, 0, 1), ends=False), "wood", tone(rng, color * 1.15, 0.05))
    m = path[4] + V(0, 0.02, 0.0145)
    f.add(disc(0, 0, 0.038, 0, 12).rot_x(-0.12).at(m), "paint", color * 0.45, wear=0.4)
    if cushion is not None:
        pillow(f, w * 0.86, 0.075, d * 0.86, 0, h - 0.008, 0.01, cushion)
    f.solid((0, h / 2, 0), (w, h, d))
    f.solid((0, (h + back) / 2, -d / 2 - 0.01), (w, back - h, 0.06))
    return at.sub((0, h + (0.05 if cushion is not None else 0), 0))


def long_bench(at, rng, w=1.2, d=0.26, h=0.38, color=worn):
    """FREE. a plank on four splayed legs"""
    f = at.sub((0, 0, 0), rng.uniform(-0.03, 0.03))
    x = np.linspace(-w / 2, w / 2, 5)
    f.add(beam(np.stack([x, h - 0.025 - 0.008 * np.cos(x / w * PI), 0 * x], 1), d, 0.045, shift=rng.uniform(0, 4)), "wood", tone(rng, color * 1.1, 0.06))
    for s in (-1, 1):
        for q in (-1, 1):
            f.add(limb(0.05, h - 0.04, (s * 0.05, q * 0.055), n=1).move(s * (w / 2 - 0.17), 0, q * (d / 2 - 0.055)), "wood", tone(rng, color, 0.12))
        bd(f, rng, 0.03, 0.035, d + 0.03, s * (w / 2 - 0.14), h * 0.42, 0, color * 0.85)
    bd(f, rng, w - 0.3, 0.06, 0.02, 0, h - 0.08, d / 2 - 0.06, color * 0.9)
    bd(f, rng, w - 0.3, 0.06, 0.02, 0, h - 0.08, -d / 2 + 0.06, color * 0.9)
    f.solid((0, h / 2, 0), (w, h, d))
    return at.sub((0, h, 0))


# ---------------------------------------------------------------- pictures


def plum_twig(at, rng, w, h, kind="paint", ink=K.dark * 4, bloom=cream, z=0.0):
    """a flat branch with blossoms, growing from the lower left corner of a panel w by h (the origin is its middle)"""
    k = rng.choice([-1, 1])
    P = curve([(-k * w * 0.42, -h * 0.46, z), (-k * w * 0.1, -h * 0.2, z), (-k * w * 0.22, h * 0.08, z), (k * w * 0.18, h * 0.38, z)], 4)
    S = lambda pts, a, b: sheet([[p + V(-t, 0, 0), p + V(t, 0, 0)] for p, t in zip(pts, np.linspace(a, b, len(pts)))], (0, 0, 1))
    at.add(S(P, 0.05 * w, 0.008 * w), kind, ink)
    tips = []
    for i, dx, dy in ((4, 0.42, 0.16), (8, -0.16, 0.24), (6, 0.5, 0.36)):
        e = P[i] + V(k * dx * w, dy * h, 0)
        at.add(S(curve([P[i], (P[i] + e) / 2 + V(0, -0.03 * h, 0), e], 3), 0.022 * w, 0.006 * w), kind, ink)
        tips += [e, (P[i] + e) / 2]
    r = 0.075 * w
    for q in tips + [P[-1], P[10]]:
        x, y = np.clip(q[0], -w / 2 + r * 1.6, w / 2 - r * 1.6), np.clip(q[1], -h / 2 + r * 1.6, h / 2 - r * 1.6)
        s, a0 = rng.uniform(0.75, 1.2), rng.uniform(0, 6)
        at.add(flat([(x, y)] + [(x + np.cos(a0 + a) * r * s * q, y + np.sin(a0 + a) * r * s * q) for a, q in [((i + j) * TAU / 5, k) for i in range(5) for j, k in ((0, 0.5), (0.3, 1.1), (0.7, 1.1))] + [(TAU, 0.5)]], z + 0.0012), kind, tone(rng, bloom, 0.08))
        at.add(disc(x, y, r * 0.26 * s, z + 0.0024, 5), kind, K.ochre)


def _hills(at, x0, x1, X0, y0, h, seed, ink, paper, z):
    """ink hills in mist; X0: where this panel lies in the whole picture"""
    for i, (b, a, k) in enumerate(((0.66, 0.16, 0.30), (0.46, 0.17, 0.55), (0.24, 0.15, 0.95))):
        X = np.linspace(x0, x1, 11)
        q = (X + X0) * (2.2 + 1.1 * i) + seed * (i + 1)
        top = y0 + h * (b + a * (0.55 * np.sin(q) + 0.3 * np.sin(q * 2.3 + 1) + 0.13 * np.sin(q * 5.1 + 2)))
        rows = [top, top - 0.035 * h, top - 0.24 * h]
        rows[2] = np.maximum(rows[2], y0)
        p = sheet([np.stack([X, r, 0 * X + z + 0.0012 * (i + 1)], 1) for r in rows[::-1]], (0, 0, 1))
        c = paper * (1 - k) + ink * k
        at.add(p, "paper", np.repeat([paper * 0.97, paper * (0.45 - 0.1 * i) + c * (0.55 + 0.1 * i), c], 11, 0))


def painted(at, rng, what, w, h, X0=0.0, seed=1.0, i=0, ink=hexcol(0x2A3438), paper=K.paper, accent=K.ochre, z=0.0):
    """the picture on one leaf of a screen, w by h, the origin in its middle. what: hills plum bamboo moon cranes"""
    g = sheet([[(x, y, z) for x in (-w / 2, w / 2)] for y in np.linspace(-h / 2, h / 2, 5)], (0, 0, 1))
    k = np.clip(g.pos[:, 1:2] / h + 0.5, 0, 1)
    sky = paper * (1 - 0.16 * k) if what != "moon" else paper * (1 - k) * 0.8 + hexcol(0x4A6076) * (0.25 + 0.75 * k)
    at.add(g, "paper", sky)
    if what in ("hills", "moon", "cranes"):
        if i == 1:
            r = min(w, h) * 0.24
            at.add(disc(w * 0.08, h * 0.3, r, z + 0.0008, 20), "paper", cream * 1.1 if what == "moon" else accent)
        _hills(at, -w / 2, w / 2, X0, -h / 2, h, seed, ink, paper * (0.8 if what == "moon" else 1), z)
        if what != "moon" and i != 1:
            n = 2 if what == "hills" else 1
            for j in range(n):
                s = 0.05 if what == "hills" else 0.16
                x, y = rng.uniform(-0.2, 0.2) * w, h * rng.uniform(0.26, 0.38)
                bird = flat([(0, 0), (0.95 * s, 0.42 * s), (0.45 * s, 0.34 * s), (0, 0.10 * s), (-0.5 * s, 0.42 * s), (-1.0 * s, 0.34 * s)])
                if what == "cranes":
                    bird.merge(flat([(0, 0.06 * s), (0.05 * s, -0.12 * s), (0.75 * s, -0.42 * s), (0.72 * s, -0.36 * s)]), flat([(0, -0.06 * s), (0.02 * s, 0.08 * s), (-0.8 * s, -0.2 * s), (-0.8 * s, -0.25 * s)]))
                at.add(bird.rot_z(rng.uniform(-0.1, 0.35)).move(x, y, z + 0.005), "paper", ink if what == "hills" else np.where(np.abs(bird.pos[:, :1]) > 0.5 * s, ink, cream * 1.05))
    elif what == "plum":
        plum_twig(at, rng, w, h * 0.92, "paper", ink, tone(rng, accent, 0.05), z + 0.001)
    elif what == "bamboo":
        for j in range(2):
            x, lean, k = w * (-0.22 + 0.42 * j) + rng.uniform(-0.03, 0.03), rng.uniform(-0.05, 0.05), (0.85, 0.4)[j]
            c, t = paper * (1 - k) + ink * k, 0.014 + 0.006 * j
            y = -h / 2
            while y < h * 0.46:
                l = min(h * rng.uniform(0.13, 0.17), h * 0.49 - y)
                f = lambda yy: x + lean * (yy + h / 2)
                at.add(sheet([[(f(yy) - q, yy, z + 0.001 * (2 - j)), (f(yy) + q, yy, z + 0.001 * (2 - j))] for yy, q in ((y + 0.004, t * 1.1), (y + l / 2, t * 0.8), (y + l - 0.004, t * 1.1))], (0, 0, 1)), "paper", c)
                y += l
                if y > -h * 0.15 and rng.uniform() < 0.8:
                    side = rng.choice([-1, 1])
                    for q in range(4):
                        a = -PI / 2 + side * rng.uniform(0.25, 1.35)
                        ll = w * rng.uniform(0.22, 0.38)
                        d, m = V(np.cos(a), np.sin(a)), V(-np.sin(a), np.cos(a)) * ll * 0.09
                        o = V(f(y), y)
                        pts = [o, o + d * ll * 0.35 - m, o + d * ll, o + d * ll * 0.35 + m]
                        if all(abs(p[0]) < w / 2 and abs(p[1]) < h / 2 for p in pts):
                            at.add(flat([tuple(p) for p in pts], z + 0.0035), "paper", c * rng.uniform(0.8, 1.2))


def folding_screen(at, rng, n=4, w=0.5, h=1.5, picture="hills", color=oiled, ink=hexcol(0x2A3438), paper=K.paper, accent=K.ochre, fold=0.38):
    """FREE. n leaves in a zigzag, one picture over all of them: hills, moon, cranes, bamboo or plum. w: of one leaf. As wide as n * w * cos(fold)"""
    seed, step = rng.uniform(0, 6), w * np.cos(fold)
    for i in range(n):
        s = 1 if i % 2 else -1
        f = at.sub(((i - (n - 1) / 2) * step, 0, 0), s * fold)
        low, t = h * 0.2, 0.034
        for q in (-1, 1):
            bd(f, rng, t, h - 0.0, t, q * (w / 2 - t / 2), h / 2, 0, color, 0.05)
        for y in (0.075, low, h - t / 2):
            bd(f, rng, w - 2 * t, t, t * 0.8, 0, y, 0, color, 0.08)
        bd(f, rng, w - 2 * t, low - 0.08, 0.012, 0, (low + 0.075) / 2, 0, color * 0.8)
        f.add(tube([V(np.cos(a) * w * 0.27, (low + 0.075) / 2 + np.sin(a) * low * 0.24, 0.007) for a in np.linspace(0, TAU, 13)[:-1]], 0.006, 4, closed=True), "wood", color * 1.3)
        hh = h - low - t * 1.5
        painted(f.sub((0, low + t / 2 + hh / 2, 0.0)), rng, picture, w - 2 * t, hh, (i - (n - 1) / 2) * w, seed, i, ink, paper, accent)
        f.solid((0, h / 2, 0), (w, h, 0.06))


# ---------------------------------------------------------------- cupboards and shelves


def cupboard(at, rng, w=0.95, h=1.55, d=0.42, color=oiled, panels=None, inside=("bowls", "jars", "cloth"), ajar=0.75, metal=K.brass, twig=True, both=False):
    """WALL. two doors with a round brass plate, one of them ajar, and boards behind them. panels: colour of the door fields, twig: a painted plum branch
    on them, inside: what stands on the boards from the bottom up (words of load), ajar: how far the right door is open (0 shut)"""
    panels = K.blue * 1.1 if panels is None else np.asarray(panels)
    t, y0, y1 = 0.03, 0.16, h - 0.07
    for s in (-1, 1):
        bd(at, rng, t, y1 - 0.0, d - 0.03, s * (w / 2 - t / 2), y1 / 2 + 0.04, d / 2 - 0.0, color, 0.06, skip="-y+y")
    bd(at, rng, w + 0.09, 0.04, d + 0.05, 0, h - 0.045, d / 2 + 0.012, color * 1.05, 0.05, 0.013)
    bd(at, rng, w + 0.02, 0.035, d + 0.015, 0, h - 0.08, d / 2, color * 0.85, skip="+y")
    x = np.linspace(-1, 1, 9)
    crest = np.stack([x * w * 0.5, h - 0.02 + 0.055 * (1 - np.abs(x) ** 3) * (1 - 0.35 * np.cos(x * PI * 2)), 0 * x + d * 0.93], 1)
    at.add(sheet([crest * [1, 0, 1] + V(0, h - 0.03, 0), crest], (0, 0, 1)).merge(sheet([crest, crest - V(0, 0, 0.025)], (0, 1, 0))), "wood", color * 0.95)
    at.add(quad(-w / 2, w / 2, y0, y1, 0.02), "wood", color * 0.45)
    bd(at, rng, w - 0.02, 0.03, d - 0.03, 0, y0 - 0.0, d / 2, color * 0.8)
    apron(at, rng, w - 0.02, 0.09, y0 - 0.012, d - 0.01, color)
    n = len(inside)
    dy = (y1 - y0 - 0.02) / n
    if ajar > 0:
        for i, what in enumerate(inside):
            y = y0 + 0.016 + i * dy
            if i:
                bd(at, rng, w - 2 * t, 0.02, d - 0.09, 0, y - 0.01, d / 2 - 0.03, color * 0.75, skip="-z-x+x")
            load(at.sub((0, y, 0.03)), rng, what, w - 0.09, dy - 0.03, d - 0.14)
    dw, dh = w / 2 - t + 0.012, y1 - y0 - 0.03
    for s in (-1, 1):
        a = ajar if s > 0 else (ajar * 0.8 if both else 0.0)
        g = at.sub((s * (w / 2 - 0.02), y0 + 0.02 + dh / 2, d - 0.005), s * a)
        g = g.sub((-s * dw / 2, 0, 0))
        for q in (-1, 1):
            bd(g, rng, 0.05, dh, 0.026, q * (dw / 2 - 0.025), 0, 0, color, 0.05)
        for y, b in ((-0.5, 0.055), (-0.16, 0.045), (0.5, 0.055)):
            bd(g, rng, dw - 0.1, b, 0.026, 0, y * dh - np.sign(y) * b / 2 * (abs(y) > 0.2), 0, color, 0.05)
        fw, up, lo = dw - 0.1, (-0.16 * dh + 0.022, dh / 2 - 0.055), (-dh / 2 + 0.055, -0.16 * dh - 0.022)
        for y in (up, lo):
            g.add(quad(-fw / 2, fw / 2, *y, 0.004).merge(quad(-fw / 2, fw / 2, *y, 0.002).rot_y(PI).move(0, 0, 0)), "paint", np.repeat([tone(rng, panels, 0.03), color * 0.7], 4, 0), wear=0.75)
        if twig:
            plum_twig(g.sub((0, (up[0] + up[1]) / 2, 0)), rng, fw * 0.92, (up[1] - up[0]) * 0.94, "paint", K.pale * 0.5 if panels.sum() < 0.4 else color * 0.35, cream, 0.006)
        half = [(-s * dw / 2, 0.03)] + [(-s * dw / 2 + s * 0.065 * np.sin(b), 0.03 - s * 0.065 * np.cos(b)) for b in np.linspace(0, PI, 9)]
        g.add(flat(half, 0.0155), "metal", metal, wear=0.35)
        pull(g, -s * (dw / 2 - 0.028), 0.035, 0.016, metal * 0.9, 0.018)
        for y in (-0.36, 0.38):
            g.add(quad(s * (dw / 2 - 0.022) - 0.02, s * (dw / 2 - 0.022) + 0.02, y * dh - 0.035, y * dh + 0.035, 0.0145), "metal", metal, wear=0.45)
    at.solid((0, h / 2, d / 2), (w, h, d))
    return at.sub((0, h - 0.025, d / 2))


def shelf(at, rng, w=1.0, h=1.4, boards=4, load_=("jars", "boxes", "bowls", "books"), d=0.28, color=worn, back=False, colors=None, foot=0.08, solid=True):
    """WALL. an open shelf. boards: how many, the lowest `foot` above the floor. load_: what stands on each from the bottom up, words of load or functions;
    on the topmost there is 0.24 m of room"""
    t = 0.028
    dy = (h - foot) / max(boards - 1, 1)
    f = at
    for s in (-1, 1):
        for z in (0.025, d - 0.025):
            bd(f, rng, 0.042, h + 0.05, 0.042, s * (w / 2 - 0.021), (h + 0.05) / 2, z, color, 0.12)
        for i in range(boards - 1):
            if i % 2 == 0:
                l = np.hypot(dy, d - 0.06)
                bd(f, rng, 0.012, l, 0.03, s * (w / 2 - 0.02), foot + dy * (i + 0.5), d / 2, color * 0.85, rx=np.arctan2(d - 0.06, dy) * (1 if i % 4 else -1))
    for i in range(boards):
        y = foot + i * dy
        n = max(1, round(w / 0.2))
        X = np.linspace(-w / 2 + 0.03, w / 2 - 0.03, n + 1)
        sag = -0.007 * np.cos(X / w * PI)
        f.add(beam(np.stack([X, y - t / 2 + sag, 0 * X + d / 2], 1), d - 0.012, t, shift=rng.uniform(0, 4)), "wood", tone(rng, color * 1.1, 0.1))
        if back:
            f.add(quad(-w / 2, w / 2, y, min(y + dy, h), 0.004), "wood", tone(rng, color * 0.6, 0.1))
        if i < len(load_):
            load(f.sub((0, y - 0.003, 0.012)), rng, load_[i], w - 0.1, (dy - t) if i < boards - 1 else 0.24, d - 0.03, colors)
    if solid:
        at.solid((0, h / 2, d / 2), (w, h, d))
    return at.sub((0, h, d / 2))


def bookshelf(at, rng, w=1.1, h=1.9, boards=5, d=0.27, color=oiled, load_=None, colors=None, curve_=None, top=("", "boxes", "piles")):
    """WALL. a tall case full of string-bound books, with some scrolls and jars among them. load_: as for shelf, or None for a full one.
    curve_=(radius, from, to): bent to the inside of a round wall; then `at` is the middle of the room and the angles run from +z towards +x, w is not used"""
    if curve_ is not None:
        r, a0, a1 = curve_
        a0, a1 = min(a0, a1), max(a0, a1)
        return bow(at, r, (a0 + a1) / 2, lambda f: bookshelf(f, rng, (a1 - a0) * r, h, boards, d, color, load_, colors, None, top))
    bays = max(1, round(w / 1.0))
    t, y0, bw = 0.032, 0.09, w / bays
    dy = (h - y0 - 0.06) / boards
    cut = lambda l: np.linspace(-l / 2, l / 2, max(1, int(np.ceil(l / 0.16))) + 1)
    X = cut(w)
    line = lambda y, z: np.stack([X, 0 * X + y, 0 * X + z], 1)
    for i in range(bays + 1):
        x = np.clip(-w / 2 + i * bw, -w / 2 + t / 2, w / 2 - t / 2)
        bd(at, rng, t, h - 0.04, d, x, (h - 0.04) / 2, d / 2, color, 0.06, skip="-y+y-z")
    at.add(beam(line(h - 0.045, d / 2), d + 0.015, 0.035, shift=1.0), "wood", color * 0.9)
    at.add(beam(line(h - 0.015, d / 2 + 0.012), d + 0.07, 0.03, shift=2.0), "wood", tone(rng, color * 1.08, 0.04))
    at.add(sheet([line(y0, 0.008), line(h - 0.05, 0.008)], (0, 0, 1)), "wood", color * 0.35)
    at.add(beam(line(0.045, d - 0.02), 0.022, 0.09, shift=3.0), "wood", color * 0.85)
    words = ["books", "books", "piles", "books+scrolls", "books", "scrolls+books", "piles+books", "books+jars", "books+boxes"]
    for b in range(bays):
        x = -w / 2 + (b + 0.5) * bw
        k = rng.integers(len(words))
        for i in range(boards):
            y = y0 + i * dy
            q = cut(bw - t)
            at.add(beam(np.stack([x + q, y - 0.012 - 0.006 * np.cos(q / bw * PI), 0 * q + d / 2], 1), d - 0.01, 0.024, ends=False, shift=rng.uniform(0, 4)), "wood", tone(rng, color * 1.05, 0.08))
            what = words[(k + i * 2) % len(words)] if load_ is None else load_[i % len(load_)]
            load(at.sub((x, y - 0.004, 0.015)), rng, what, bw - t - 0.02, dy - 0.03, d - 0.035, colors)
        if top:
            load(at.sub((x, h, 0.02)), rng, top[(b + rng.integers(len(top))) % len(top)] if bays > 1 else "+".join(top), bw * 0.9, 0.2, d - 0.04, colors)
    m = max(1, round(w / 0.8))
    for i in range(m):
        at.solid((-w / 2 + (i + 0.5) * w / m, h / 2, d / 2), (w / m, h, d))
    return at.sub((0, h, d / 2))


def chest(at, rng, w=0.78, h=0.48, d=0.44, color=K.plank, metal=K.iron, open_=0.0, full="cloth"):
    """WALL, but leave 0.1 behind an open one. planks, iron bands and a round lid. open_: angle of the lid, 0 shut, 1.7 leaning back.
    full: cloth, scrolls, brass or '' """
    y1, t = h * 0.68, 0.028
    n = 3
    for i in range(n):
        yy = (y1 - 0.05) / n
        bd(at, rng, w, yy - 0.004, d, 0, 0.05 + (i + 0.5) * yy, d / 2, color, 0.12, skip="-y+y")
    bd(at, rng, w + 0.03, 0.055, d + 0.03, 0, 0.0275, d / 2, color * 0.75, skip="-y")
    def lid(p):
        return p.rot_x(-open_).move(0, y1, 0.005)
    R = np.array(arc(0, 0, 1, 0, PI, 8))
    hump = lambda g: np.stack([d / 2 + R[:, 0] * (d / 2 + g), R[:, 1] ** 0.8 * (h - y1 + g)], 1)      # z, y
    out = hump(0.0)
    X = np.linspace(-w / 2, w / 2, 2)
    at.add(lid(sheet([[(x, y, z) for x in X] for z, y in out], lambda q: q - V(0, -0.05, d / 2)).shift_uv(rng.uniform(0, 5), 0)), "wood", tone(rng, color * 1.06, 0.05))
    for s in (-1, 1):
        at.add(lid(flat([(d / 2, 0)] + [tuple(q) for q in out]).rot_y(-PI / 2 if s < 0 else PI / 2).move(s * w / 2, 0, d if s > 0 else 0)), "wood", color * 0.9)
    if open_ > 0.2:
        inn = hump(-t)
        at.add(lid(sheet([[(x * 0.93, y, z) for x in X] for z, y in inn], lambda q: V(0, -0.05, d / 2) - q)), "wood", color * 0.55)
        at.add(lid(sheet([[(x, 0, z) for x in X] for z in (0, t)], (0, -1, 0)).merge(sheet([[(x, 0, z) for x in X] for z in (d - t, d)], (0, -1, 0)))), "wood", color * 0.8)
        for z, q in ((t / 2, 1), (d - t / 2, 1)):
            bd(at, rng, w, 0.012, t, 0, y1 - 0.006, z, color)
        for s in (-1, 1):
            bd(at, rng, t, 0.012, d, s * (w / 2 - t / 2), y1 - 0.006, d / 2, color)
            at.add(sheet([[(s * (w / 2 - t), y, z) for z in (t, d - t)] for y in (y1 * 0.5, y1)], (-s, 0, 0)), "wood", color * 0.4)
            at.add(sheet([[(x, y, d / 2 + s * (d / 2 - t)) for x in (-w / 2 + t, w / 2 - t)] for y in (y1 * 0.5, y1)], (0, 0, -s)), "wood", color * 0.4)
        at.add(sheet([[(x, y1 * 0.55, z) for x in (-w / 2 + t, w / 2 - t)] for z in (t, d - t)], (0, 1, 0)), "wood", color * 0.2)
        g = at.sub((0, y1 * 0.56, 0.03))
        if full == "cloth":
            for i in range(3):
                x = (i - 1) * (w - 0.1) / 3
                for j in range(2):
                    folded(g, rng, (w - 0.1) / 3 - 0.01, 0.075, d - 0.1, x, j * 0.065 + 0.02 * (i % 2), d / 2 - 0.03, pick(rng, CLOTHS), 2, rng.uniform(-0.05, 0.05))
        elif full == "scrolls":
            for i in range(9):
                a = rng.uniform(-0.12, 0.12)
                scroll(g, rng, (-w * 0.34 + i * w * 0.085, 0.04, 0.06), (-w * 0.34 + i * w * 0.085 + a, 0.16 + rng.uniform(0, 0.12), d - 0.12), 0.024, pick(rng, (cream, K.linen)), pick(rng, BOOKS))
        elif full == "brass":
            for i in range(40):
                g.add(lathe([(0.021, 0), (0.021, 0.006), (0, 0.006)], 8).rot_x(rng.uniform(-0.6, 0.6)).rot_y(rng.uniform(0, 6)).move(rng.uniform(-0.4, 0.4) * w, 0.05 + 0.09 * rng.uniform() ** 0.5, rng.uniform(0.06, d - 0.12)), "metal", tone(rng, K.brass * 1.3, 0.2), wear=0.6)
    o = hump(0.006)
    for k in (-0.36, 0.0, 0.36):
        b = 0.026 if k else 0.034
        at.add(lid(sheet([[(k * w + x, y, z) for x in (-b, b)] for z, y in o], lambda q: q - V(k * w, -0.05, d / 2))), "metal", metal * 1.6, wear=0.75)
        at.add(quad(k * w - b, k * w + b, 0.055, y1, d + 0.005), "metal", metal * 1.6, wear=0.75)
        for y in np.linspace(0.09, y1 - 0.04, 4):
            for s in (-1, 1):
                at.add(lathe([(0.008, 0), (0.005, 0.005), (0, 0.006)], 6).rot_x(PI / 2).move(k * w + s * b * 0.55, y, d + 0.005), "metal", metal * 3, wear=0.5)
    for s in (-1, 1):
        for y in (0.09, y1 - 0.035):
            at.add(box(0.05, 0.05, 0.05, skip="-z" + ("-x" if s > 0 else "+x")).move(s * (w / 2 - 0.019), y, d - 0.019), "metal", metal * 1.6, wear=0.75)
        at.add(tube([(s * (w / 2 + 0.012), y1 * 0.62 + 0.05 * np.cos(a) - 0.02 * (abs(a) < 1), d / 2 + 0.075 * np.sin(a)) for a in np.linspace(-PI * 0.55, PI * 0.55, 7)[::1]], 0.009, 5), "metal", metal * 1.6, wear=0.7)
    at.add(quad(-0.045, 0.045, y1 - 0.11, y1 - 0.01, d + 0.011).merge(quad(-0.008, 0.008, y1 - 0.075, y1 - 0.045, d + 0.0125)), "metal", np.repeat([K.brass, K.dark], 4, 0), wear=0.4)
    at.add(lid(quad(-0.018, 0.018, -0.045, 0.03, d + 0.013)), "metal", K.brass * 0.8, wear=0.4)
    at.solid((0, h / 2, d / 2), (w, h, d))
    return at.sub((0, h, d / 2))


# ---------------------------------------------------------------- beds


def bed(at, rng, w=1.0, l=1.85, h=0.42, color=oiled, quilt=(K.blue, K.sky, K.linen, K.ochre), sheet_=K.linen, canopy=0.0, curtain=K.linen):
    """WALL, the head at the wall, the feet towards +z. a carved head board, a patchwork quilt, a long and a soft pillow.
    canopy: height of a light frame with curtains tied to its posts, 0 for none"""
    for s in (-1, 1):
        for z, hh in ((0.04, h + 0.42), (l - 0.04, h + 0.12)):
            if canopy:
                hh = canopy
            at.add(limb(0.065, hh, lambda t: (0 * t, 0 * t), lambda t: 0.92 + 0.08 * np.cos(t * 9), 5).move(s * (w / 2 - 0.02), 0, z), "wood", tone(rng, color, 0.06))
            if not canopy:
                at.add(sphere(0.036, 8, 5).move(s * (w / 2 - 0.02), hh + 0.02, z), "wood", color * 1.1)
        bd(at, rng, 0.04, 0.15, l - 0.08, s * (w / 2 - 0.02), h - 0.12, l / 2, color, 0.06)
        g = at.sub((s * (w / 2 - 0.004), 0, l / 2), s * PI / 2)
        apron(g, rng, l - 0.14, 0.11, h - 0.19, 0, color * 0.95)
    # head board: a wavy top and a round window of bars
    x = np.linspace(-1, 1, 13)
    top = h + 0.36 + 0.09 * np.cos(x * PI / 2) + 0.03 * np.cos(x * PI * 2.5)
    P = np.stack([x * (w / 2 - 0.05), top, 0 * x + 0.045], 1)
    at.add(sheet([P * [1, 0, 1] + V(0, h - 0.1, 0), P], (0, 0, 1)), "wood", tone(rng, color * 0.9, 0.05))
    at.add(tube(P + V(0, 0, 0.0), 0.024, 6), "wood", tone(rng, color * 1.15, 0.05))
    at.add(disc(0, h + 0.27, 0.095, 0.05, 16), "paint", cream * 0.8, wear=0.7)
    at.add(tube([V(np.cos(a) * 0.1, h + 0.27 + np.sin(a) * 0.1, 0.055) for a in np.linspace(0, TAU, 17)[:-1]], 0.009, 4, closed=True), "wood", color * 1.2)
    for s in (-1, 1):
        plum_twig(at.sub((s * w * 0.29, h + 0.23, 0)), rng, w * 0.22, 0.2, "paint", color * 0.45, cream, 0.052)
    bd(at, rng, w - 0.06, 0.24, 0.035, 0, h - 0.02, l - 0.03, color * 0.95, 0.05, 0.013)
    apron(at, rng, w - 0.08, 0.1, h - 0.13, l - 0.02, color)
    # mattress, sheet, pillows, quilt
    from kit import box as kbox
    p = kbox(w - 0.07, 0.15, l - 0.1, 0.05, 2, div=(3, 1, 5), skip="-y").move(0, h + 0.0, l / 2)
    at.add(p, "cloth", dapple(sheet_, 0.05, 0.4))
    y = h + 0.072
    pillow(at, w * 0.84, 0.13, 0.17, 0, y - 0.01, 0.16, quilt[0], 0.02, ends=cream)
    pillow(at, w * 0.5, 0.12, 0.27, w * 0.1, y + 0.0, 0.33, cream, -0.1, 0.16)
    drape(at, rng, w - 0.05, l * 0.63 - 0.05, y, l * 0.37 - 0.02, 0.17, quilt, foot=False)
    if canopy:
        for z in (0.04, l - 0.04):
            bd(at, rng, w + 0.03, 0.045, 0.045, 0, canopy - 0.02, z, color)
        for s in (-1, 1):
            bd(at, rng, 0.045, 0.045, l, s * (w / 2 - 0.02), canopy - 0.02, l / 2, color)
            for z in (0.07, l - 0.07):
                q = patch(8, 7, lambda u, v: (s * (w / 2 - 0.02) + 0.035 * np.cos(u * TAU * 2) * (0.6 + 0.7 * np.abs(v - 0.42)), 0.2 + v * (canopy - 0.24), z + (u - 0.5) * (0.06 + 0.5 * np.abs(v - 0.42) ** 1.2) * (1 if z < l / 2 else 1) + (0.09 if z < 1 else -0.09) * np.abs(v - 0.42) * 2))
                at.add(q, "cloth", curtain, sway=0.05)
                at.add(lathe([(0.052, -0.02), (0.058, 0), (0.052, 0.02)], 9).move(s * (w / 2 - 0.02), 0.2 + 0.42 * (canopy - 0.24), z), "cloth", quilt[0])
        x = np.linspace(-1, 1, 25)
        for f, ww in ((at.sub((0, 0, l - 0.01)), w), (at.sub((w / 2 + 0.01, 0, l / 2), PI / 2), l), (at.sub((-w / 2 - 0.01, 0, l / 2), -PI / 2), l)):
            low = canopy - 0.13 - 0.035 * np.abs(np.sin(x * PI * 3))
            f.add(sheet([np.stack([x * ww / 2, low, 0.012 * np.sin(x * 20)], 1), np.stack([x * ww / 2, 0 * x + canopy - 0.02, 0 * x], 1)], (0, 0, 1)), "cloth", quilt[0], sway=0.03)
    at.solid((0, (h + 0.1) / 2, l / 2), (w, h + 0.1, l))
    at.solid((0, h / 2 + 0.22, 0.04), (w, h + 0.44, 0.08))
    return at.sub((0, h + 0.1, l * 0.62))


def mat(at, rng, w=1.8, d=0.9, color=K.straw, edge=K.blue, y=0.008):
    """FREE. a woven straw mat with cloth along its long sides, lying at y"""
    nx, nz = max(4, round(w / 0.12)), max(4, round(d / 0.12))
    P = np.array([[(x, y, z) for x in np.linspace(-w / 2, w / 2, nx + 1)] for z in np.linspace(-d / 2, d / 2, nz + 1)])
    col = np.array([[color * (0.86 if (i + j) % 2 else 1.02) * rng.uniform(0.96, 1.04) for i in range(nx)] for j in range(nz)])
    p, c = cells(P, col, (0, 1, 0))
    i = np.repeat(np.add.outer(np.arange(nz), np.arange(nx)).ravel() % 2, 4) == 1      # half of the squares are plaited the other way
    p.uv[i] = p.uv[i][:, ::-1]
    at.add(p, "rope", c)
    for s in (-1, 1):
        at.add(box(w + 0.004, 0.005, 0.045, skip="-y").move(0, y + 0.002, s * (d / 2 - 0.02)), "cloth", tone(rng, edge, 0.05))


def kang(at, rng, w=2.1, d=1.25, h=0.42, color=K.plaster, wood=oiled, brick=hexcol(0x8C8279), quilts=(K.blue, madder, K.ochre, K.linen), table=True, fire=True):
    """WALL. the heated bed of cold villages: bricks and clay, a wooden edge worn smooth, a mat, folded quilts at the left end, a low table, a stoke hole
    that glows. Returns the top of the table"""
    hx, hw, hh = w * 0.27, 0.24, 0.2
    y1 = h - 0.05
    front = at.sub((0, 0, d))
    # bricks laid in bond, around the hole
    n = 5
    bh = y1 / n
    k = max(6, round(w / 0.24))
    at.add(quad(-w / 2, w / 2, 0, y1, 0.0).move(0, 0, d - 0.03), "plaster", brick * 0.45)
    for j in range(n):
        for i in range(k + 1):
            a, b = -w / 2 + (i - 0.5 * (j % 2)) * w / k, -w / 2 + (i + 1 - 0.5 * (j % 2)) * w / k
            a, b, y = max(a, -w / 2), min(b, w / 2), (j + 0.5) * bh
            if b - a < 0.03:
                continue
            if y - bh / 2 < hh + 0.02 and b > hx - hw / 2 - 0.02 and a < hx + hw / 2 + 0.02:
                for a, b in ((a, min(b, hx - hw / 2)), (max(a, hx + hw / 2), b)):
                    if b - a > 0.03:
                        front.add(box(b - a - 0.01, bh - 0.01, 0.05, skip="-z").shift_uv(rng.uniform(0, 5), rng.uniform(0, 5)).move((a + b) / 2, y, -0.022 + rng.uniform(-0.004, 0.004)), "plaster", tone(rng, brick * 0.75, 0.15))
                continue
            front.add(box(b - a - 0.01, bh - 0.01, 0.05, skip="-z").shift_uv(rng.uniform(0, 5), rng.uniform(0, 5)).move((a + b) / 2, y, -0.022 + rng.uniform(-0.004, 0.004)), "plaster", tone(rng, brick, 0.18))
    g = at.sub((hx, 0, d))
    g.add(box(hw + 0.12, 0.05, 0.075, 0.0).move(0, hh + 0.045, -0.005), "plaster", brick * 1.2)
    g.add(box(hw, hh + 0.02, 0.3, skip="+z").move(0, hh / 2 + 0.01, -0.16).invert(), "plaster", soot * 0.7)
    if fire:
        embers(g.sub((0, 0.005, -0.06)), rng, 0.085, 0.1, 0.35, 2.5, 2)
    for s in (-1, 1):
        at.sub((s * w / 2, 0, d / 2), s * PI / 2).add(quad(-d / 2, d / 2, 0, y1), "plaster", dapple(color, 0.1, 0.5))
    bd(at, rng, w + 0.03, 0.075, 0.11, 0, h - 0.035, d - 0.04, wood * 1.15, 0.04, 0.02)
    at.add(sheet([[(x, h - 0.012, z) for x in (-w / 2, w / 2)] for z in (0, d - 0.08)], (0, 1, 0)), "plaster", color * 0.8)
    mat(at.sub((0, h - 0.012, d / 2 - 0.045)), rng, w - 0.04, d - 0.12, edge=quilts[0])
    y = h
    for i, (q, t) in enumerate(zip([quilts[(i + rng.integers(2)) % len(quilts)] for i in range(4)], (0.12, 0.1, 0.11, 0.08))):
        folded(at, rng, 0.52 - 0.02 * i, t, 0.72 - 0.04 * i, -w / 2 + 0.33 + rng.uniform(-0.02, 0.02), y, 0.42, q, 3 if i % 2 else 2, rng.uniform(-0.06, 0.06), quilts[(i + 2) % len(quilts)] if i % 2 else None)
        y += t * 0.95
    pillow(at, 0.44, 0.12, 0.17, -w / 2 + 0.34, y - 0.01, 0.45, cream, 0.12, ends=quilts[1])
    at.solid((0, h / 2, d / 2), (w, h, d))
    top = at.sub((w * 0.13, h, d * 0.45))
    if table:
        top = low_table(top, rng, 0.66, 0.44, 0.25, wood * 0.85)
        for s in (-1, 1):
            pillow(at, 0.36, 0.07, 0.36, w * 0.13 + s * 0.56 * (1 if s > 0 else 0.98), h - 0.003, d * 0.47, quilts[1] if s > 0 else quilts[2], s * 0.15)
    return top


def hammock(at, rng, a=(-1.2, 1.3, 0), b=(1.2, 1.3, 0), sag=0.55, wide=0.8, color=C.cord, blanket=K.blue, cushion=K.ochre):
    """a net of rope hung between two points of the frame, with a cushion and a blanket somebody threw off"""
    a, b = V(*a), V(*b)
    l = np.linalg.norm(b - a)
    side = norm(np.cross(b - a, (0, 1, 0)))
    e = 0.2       # where the net begins
    def p(u, v, up=0.0):
        """u along, v -1..1 across"""
        c = np.sin(np.clip((u - e) / (1 - 2 * e), 0, 1) * PI) ** 0.55
        y = sag * 4 * u * (1 - u)
        ww = wide / 2 * (0.22 + 0.78 * c)
        return a + (b - a) * u + V(0, -y + 0.30 * ww * v * v * 1.6 + up, 0) + side * v * ww * (1 - 0.12 * v * v)
    nu, nv = 14, 7
    U = lambda i: e + (1 - 2 * e) * i / nu
    for k in (-1, 1):
        for i in range(-nv, nu + nv + 1):
            pts = [p(U(i + k * j), 2 * j / nv - 1) for j in range(nv + 1) if 0 <= i + k * j <= nu]
            if len(pts) > 1:
                at.add(tube(pts, 0.0075, 3, caps=False), "rope", tone(rng, color, 0.1))
    for v in (-1, 1):
        at.add(tube([p(u, v) for u in np.linspace(e, 1 - e, 15)], 0.014, 5), "rope", color * 0.85)
    for q, u in ((a, e), (b, 1 - e)):
        for v in np.linspace(-1, 1, 5):
            at.add(tube([q, p(u, v)], 0.008, 4, caps=False), "rope", tone(rng, color, 0.1))
        end = [p(u, v) for v in (-1, 0, 1)]
        d = norm(end[2] - end[0]) * 0.04
        at.add(rod(end[0] - d + V(0, 0, 0), end[2] + d, 0.017, 6), "wood", K.pale)
        at.add(sphere(0.03, 8, 5).at(q), "rope", color * 0.7)
    if cushion is not None:
        m, t = p(0.33, 0, 0.012), norm(p(0.38, 0) - p(0.28, 0))
        yaw = np.arctan2(-t[2], t[0])
        g = at.sub(m, yaw)
        pillow(g, 0.26, 0.11, 0.42, 0, 0, 0, cushion)
    if blanket is not None:
        f = rng.uniform(0, 6)
        S = np.linspace(-1.25, 0.9, 13)
        P = [[p(u + 0.012 * np.sin(s * 4 + f), min(max(s, -1), 1), 0.02 + 0.014 * np.sin(u * 40 + s * 3 + f)) + (V(0, -(-1 - s) * 1.3, 0) + side * (s + 1) * 0.06 if s < -1 else 0) for s in S] for u in np.linspace(0.5, 0.74, 9)]
        q, c = cells(np.array(P), np.array([[blanket if 1 < i < 10 else cream * 0.9 for i in range(12)] for _ in range(8)]), (0, 1, 0))
        at.add(q, "cloth", c)


# ---------------------------------------------------------------- fire


def cook_stove(at, rng, w=1.15, d=0.72, h=0.62, color=K.plaster, brick=hexcol(0x8C7466), up=2.3, top="pipe", pan=True, wood=K.pale):
    """WALL. a clay cooking stove: iron pot let into its top with a wooden lid pushed aside, a kettle at the back, a fire hole, kindling.
    top: 'pipe' of iron, 'hood' of plaster, or ''; both reach `up` above the floor"""
    hx = -w * 0.12
    arch = [(hx - 0.14, 0), (hx - 0.14, 0.2)] + [(hx + 0.14 * np.cos(a), 0.2 + 0.11 * np.sin(a)) for a in np.linspace(PI, 0, 8)[1:-1]] + [(hx + 0.14, 0.2), (hx + 0.14, 0)]
    out = arch + [(w / 2 - 0.02, 0), (w / 2, 0.03)] + [(x + rng.uniform(-0.006, 0.006), y + h - 0.05) for x, y in arc(w / 2 - 0.05, 0, 0.05, 0, PI / 2, 3) + arc(-w / 2 + 0.05, 0, 0.05, PI / 2, PI, 3)] + [(-w / 2, 0.03), (-w / 2 + 0.02, 0)]
    body = extrude(out, d, 0.03)
    at.add(body, "plaster", dapple(color, 0.14, 0.45, rng.uniform(0, 6)), wear=0.0)
    at.add(quad(hx - 0.2, hx + 0.2, 0.0, 0.4, 0.3), "plaster", soot * 0.5)
    at.add(sheet([[(x, 0.055, z) for x in (hx - 0.14, hx + 0.14)] for z in (0.3, d)], (0, 1, 0)), "plaster", soot)
    # an arch of bricks around the hole
    n = 7
    for i in range(n):
        a = PI * (i + 0.5) / n
        at.add(box(0.085, 0.066, 0.05, skip="-z").shift_uv(rng.uniform(0, 5), rng.uniform(0, 5)).rot_z(a).move(hx + np.cos(a) * 0.185, 0.2 + np.sin(a) * 0.155, d + 0.008), "plaster", tone(rng, brick * (0.62 if 1 < i < 5 else 0.9), 0.15))
    for s in (-1, 1):
        for j in range(2):
            at.add(box(0.085, 0.07, 0.05, skip="-z").shift_uv(rng.uniform(0, 5), 0).move(hx + s * 0.185, 0.085 + 0.075 * j, d + 0.008), "plaster", tone(rng, brick, 0.15))
    at.add(box(0.46, 0.05, 0.16, skip="-y-z").move(hx, 0.025, d + 0.07), "plaster", tone(rng, brick * 0.9, 0.1))
    embers(at.sub((hx, 0.055, d - 0.17)), rng, 0.11, 0.17, 0.6, 3.5)
    # tiles on the top, the pot
    px, pz, r = hx, d * 0.54, 0.225
    at.add(box(w + 0.03, 0.035, d + 0.03, 0.014).move(0, h + 0.012, d / 2 + 0.005), "plaster", tone(rng, brick * 1.15, 0.05))
    y = h + 0.03
    at.add(lathe([(r + 0.045, 0), (r + 0.035, 0.028), (r, 0.032)], 20).move(px, y - 0.004, pz), "plaster", color * 0.75)
    at.add(lathe([(r * 0.98, 0.02), (r * 1.07, 0.052), (r * 1.07, 0.06), (r * 0.99, 0.058), (r * 0.8, -0.0), (0, 0.004)], 22, 0.8).move(px, y, pz), "metal", K.iron * 1.3, wear=0.5)
    at.add(disc(0, 0, r * 0.86, 0, 18).rot_x(-PI / 2).move(px, y + 0.022, pz), "paint", hexcol(0xD8C79A), wear=0.15)      # rice porridge
    for i in range(3):
        at.add(disc(rng.uniform(-0.12, 0.05), rng.uniform(-0.12, 0.12), 0.016, 0, 7).rot_x(-PI / 2).move(px - 0.05, y + 0.024, pz), "paint", (madder, jade, madder)[i], wear=0.2)
    for s in (-1, 1):
        at.add(tube([(px + s * (r * 1.06 + 0.03 * np.sin(a)), y + 0.052, pz + 0.05 * np.cos(a)) for a in np.linspace(0, PI, 6)], 0.008, 5), "metal", K.iron * 1.3, wear=0.6)
    lid = lambda p: p.rot_z(-0.30).rot_y(0.25).move(px + 0.17, y + 0.105, pz - 0.02)
    for i in range(4):
        x0, x1 = -r + i * r / 2 + 0.002, -r + (i + 1) * r / 2 - 0.002
        q = lambda x: np.sqrt(max(r * r - x * x, 0.0004))
        X = np.linspace(x0, x1, 4)
        pts = [(x, -q(x)) for x in X] + [(x, q(x)) for x in X[::-1]]
        at.add(lid(extrude(pts, 0.02).rot_x(-PI / 2)), "wood", tone(rng, wood, 0.12))
    at.add(lid(box(0.05, 0.03, r * 1.5).move(0, 0.033, 0)), "wood", wood * 0.8)
    if pan:
        kettle(at.sub((w / 2 - 0.2, y, d * 0.62)), 0.095, turn=0.7)
    if top == "pipe":
        x = w / 2 - 0.2
        at.add(lathe([(0.1, 0), (0.09, 0.03), (0.068, 0.05)], 12).move(x, y, 0.15), "metal", K.iron * 1.4, wear=0.8)
        at.add(tube([(x, y, 0.15), (x, y + (up - y) * 0.5, 0.153), (x, up, 0.15)], 0.062, 12, caps=False), "metal", K.iron * 1.5, wear=0.8)
        for t in (0.3, 0.72):
            at.add(lathe([(0.063, -0.014), (0.072, 0), (0.063, 0.014)], 12).move(x, y + (up - y) * t, 0.152), "metal", K.iron * 2, wear=0.6)
    elif top == "hood":
        y0, y1 = h + 0.78, h + 1.25
        rows = [(w / 2 + 0.03, d * 0.92, y0), (w / 2 + 0.03, d * 0.92, y0 + 0.07), (w * 0.3, d * 0.55, y1), (w * 0.2, d * 0.38, up)]
        for a, b in zip(rows[:-1], rows[1:]):
            q = sheet([[(-a[0], a[2], a[1]), (0, a[2], a[1]), (a[0], a[2], a[1])], [(-b[0], b[2], b[1]), (0, b[2], b[1]), (b[0], b[2], b[1])]], (0, 0.2, 1))
            for s in (-1, 1):
                q.merge(sheet([[(s * a[0], a[2], 0), (s * a[0], a[2], a[1])], [(s * b[0], b[2], 0), (s * b[0], b[2], b[1])]], (s, 0, 0)))
            at.add(q, "plaster", dapple(color, 0.1, 0.5) if a[2] > y0 + 0.01 or b[2] > y0 + 0.1 else color)
        at.add(sheet([[(-w / 2, y0 + 0.001, 0), (w / 2, y0 + 0.001, 0)], [(-w / 2, y0 + 0.001, d * 0.9), (w / 2, y0 + 0.001, d * 0.9)]], (0, -1, 0)), "plaster", soot)
        at.solid((0, (y0 + y1) / 2, d * 0.40), (w * 0.9, y1 - y0, d * 0.8))          # or the camera looks out of it
        at.solid((0, (y1 + up) / 2, d * 0.23), (w * 0.5, up - y1, d * 0.46))
        bd(at, rng, w + 0.09, 0.05, 0.04, 0, y0 + 0.0, d * 0.92, K.timber)
        for s in (-1, 1):
            bd(at, rng, 0.04, 0.05, d * 0.92, s * (w / 2 + 0.03), y0 + 0.0, d * 0.46, K.timber)
        for i in range(4):      # a ladle, a sieve and what else one reaches for
            x = -w * 0.3 + i * w * 0.2
            at.add(rod((x, y0 - 0.02, d * 0.92 + 0.028), (x + 0.005, y0 - 0.2 - 0.02 * (i % 2), d * 0.92 + 0.03), 0.007, 5), "wood", tone(rng, K.pale, 0.1))
            at.add(sphere(0.048, 9, 5).scale(1, 1.25 if i % 2 else 0.8, 0.35).move(x + 0.005, y0 - 0.23 - 0.02 * (i % 2), d * 0.92 + 0.03), "metal" if i % 2 == 0 else "wood", K.iron * 1.6 if i % 2 == 0 else K.pale, wear=0.5)
    # kindling at the side of the hole
    for i in range(6):
        x = w * 0.27 + rng.uniform(-0.02, 0.02)
        at.add(rod((x - 0.12 + rng.uniform(-0.04, 0.04), 0.03 + 0.036 * (i // 2.5), d + 0.05 + 0.04 * (i % 3)), (x + 0.16, 0.03 + 0.036 * (i // 2.5), d + 0.07 + 0.04 * (i % 3)), 0.019, 5), "wood", tone(rng, K.weathered, 0.25))
    at.solid((0, h / 2, d / 2), (w, h, d))
    return at.sub((w * 0.3, y, d * 0.6))


def hearth(at, rng, s=0.95, hook=2.3, wood=oiled, light=0.8, hang_=0.24, solid=True):
    """FREE. a square fire place let into the floor: a wooden frame 9 cm high, raked ash, embers, and a kettle that hangs from the beam `hook` metres above
    on a bamboo and a wooden fish. hang_: how high the kettle's bottom is"""
    for k in range(4):
        f = at.sub((0, 0, 0), k * PI / 2)
        f.add(beam([(-s / 2 + 0.05 - 0.05 * (k % 2 == 0), 0.045, s / 2 - 0.05), (s / 2 - 0.05 + 0.05 * (k % 2 == 0), 0.045, s / 2 - 0.05)], 0.1, 0.09 + 0.004 * (k % 2), shift=rng.uniform(0, 4)), "wood", tone(rng, wood, 0.07))
    q = s / 2 - 0.09
    g = np.linspace(-q, q, 13)
    X, Z = np.meshgrid(g, g)
    R = np.hypot(X, Z)
    Y = 0.035 + 0.04 * np.exp(-(R / 0.16) ** 2) + 0.007 * np.sin(R * 95) * (R > 0.17)
    at.add(sheet(np.stack([X, Y, Z], -1), (0, 1, 0)), "plaster", ash * (0.62 + 0.5 * np.clip(R.reshape(-1, 1) / q, 0, 1)))
    embers(at.sub((0, 0.055, 0)), rng, 0.13, 0.12, light, 4.0, 3)
    for i in range(2):      # fish on sticks at the fire
        a = 2.3 + 0.5 * i
        d = V(np.sin(a), 0, np.cos(a))
        at.add(rod(d * 0.27 + V(0, 0.03, 0), d * 0.2 + V(0, 0.33, 0), 0.006, 4), "wood", K.bamboo)
        fish = lathe([(0.0, -0.085), (0.026, -0.05), (0.03, -0.01), (0.022, 0.04), (0.007, 0.07), (0.026, 0.1), (0, 0.095)], 7, 3).scale(1, 1, 0.4)
        at.add(fish.rot_y(a + PI / 2).move(*(d * 0.225 + V(0, 0.22, 0))), "paint", tone(rng, rust * 0.8, 0.15), wear=0.6)
    r = 0.13
    y = hang_ + r * 2.3
    low = y + 0.5
    at.add(tube([(0, hook, 0), (0.004, (hook + low) / 2, 0.004), (0, low, 0)], 0.026, 8), "wood", K.bamboo * 0.8)
    for k in np.arange(low + 0.15, hook - 0.1, 0.3):
        at.add(lathe([(0.027, -0.008), (0.031, 0), (0.027, 0.008)], 8).move(0, k, 0), "wood", K.bamboo * 0.6)
    at.add(lathe([(0.03, -0.03), (0.036, 0), (0.03, 0.03)], 8).move(0, hook - 0.03, 0), "rope", C.cord)
    at.add(tube([V(0, low + 0.06, 0), V(0, y + 0.03, 0), V(0.025, y - 0.008, 0), V(0.05, y + 0.02, 0)], 0.008, 5), "metal", K.iron * 1.4, wear=0.7)
    fish = [(0.19, 0.0), (0.15, 0.036), (0.05, 0.055), (-0.07, 0.03), (-0.12, 0.012), (-0.19, 0.055), (-0.165, 0.0), (-0.19, -0.05), (-0.12, -0.01), (-0.07, -0.028), (0.05, -0.045), (0.15, -0.03)]
    g = at.sub((0, low - 0.09, 0), 0.35)
    g.add(extrude(fish, 0.035, 0.009).rot_z(0.13).move(0.03, 0, -0.0175), "wood", tone(rng, wood * 1.2, 0.05))
    for z in (0.0185, -0.0185):
        g.add(sphere(0.009, 6, 4).move(0.16, 0.026, z), "paint", cream, wear=0.3)
    kettle(at.sub((0.025, hang_, 0)), r, turn=0.35)
    if solid:
        at.post((0, 0, 0), 0.3, 0.7)      # nobody walks through a fire


def round_stove(at, rng, r=0.24, h=0.78, up=2.3, wall=0.0, color=K.iron, light=0.8, pot_=True):
    """FREE. an iron stove for cold countries on bent legs, belly and grate aglow, a kettle on it. up: where its pipe ends;
    wall: with a number the pipe turns at that height and runs back (-z) so far into the wall"""
    y0, c = 0.16, color * 1.5
    H = h - y0
    prof = [(0, y0), (r * 0.7, y0), (r * 0.78, y0 + H * 0.1), (r * 0.9, y0 + H * 0.12), (r * 1.02, y0 + H * 0.32), (r, y0 + H * 0.52), (r * 0.8, y0 + H * 0.74), (r * 0.72, y0 + H * 0.9), (r * 0.92, y0 + H * 0.93), (r * 0.92, h - 0.01), (r * 0.88, h), (0, h)]
    at.add(lathe(prof, 20, 0.6), "metal", c, wear=0.7)
    for y, q in ((0.12, 0.89), (0.32, 1.012), (0.74, 0.795)):
        at.add(lathe([(r * q, y0 + H * y - 0.012), (r * q + 0.012, y0 + H * y), (r * q, y0 + H * y + 0.012)], 20), "metal", c * 1.5, wear=0.5)
    for i in range(3):
        a = i * TAU / 3 + PI / 3
        at.add(limb(0.045, y0 + 0.05, lambda t: (0 * t, 0.07 * (1 - t) ** 2 - 0.02 * np.sin(t * PI)), lambda t: 0.7 + 0.5 * t + 0.3 * (t < 0.1), 5).move(0, 0, r * 0.68).rot_y(a), "metal", c, wear=0.7)
    y = y0 + H * 0.42
    ww, hh = r * 0.62, H * 0.26
    X = np.linspace(-1, 1, 7)
    bent = lambda s, q, zz: sheet([[((r + zz) * np.sin(x * s * ww / r), y + v * hh / 2 * q, (r + zz) * np.cos(x * s * ww / r)) for x in X] for v in (-1, 1)], (0, 0, 1))
    at.add(bent(1.12, 1.25, 0.016), "metal", c * 1.3, wear=0.6)
    at.add(bent(0.8, 0.85, 0.019), "glow", lambda p: EMBER * 0.7 + (FLAME - EMBER) * 0.7 * np.clip((y + at.p[1] - p[:, 1:2]) / hh + 0.5, 0, 1), glow=0.8)
    for i in range(6):
        at.add(box(0.012, hh * 0.9, 0.016, skip="-z").move(0, y, r + 0.026).rot_y((-0.8 + 0.32 * i) * ww / r), "metal", c, wear=0.7)
    at.add(bent(0.82, 0.08, 0.034), "metal", c, wear=0.7)
    at.add(rod((ww * 1.02, y + 0.02, r * 0.87), (ww * 1.02, y - 0.05, r * 0.98), 0.008, 5).merge(sphere(0.018, 8, 5).move(ww * 1.02, y - 0.055, r * 0.99)), "metal", K.brass, wear=0.4)
    at.add(box(r * 1.0, 0.018, 0.12).move(0, y0 + 0.02, r * 0.86), "metal", c, wear=0.8)
    at.lamp("always", (0, y, r + 0.15), color=(1.0, 0.50, 0.20), energy=light, reach=4.0)
    pr, pz = 0.056, -r * 0.42
    if wall:
        path = [(0, h, pz), (0, up - 0.12, pz)] + [(0, up - 0.12 + 0.12 * np.sin(a), pz - 0.12 + 0.12 * np.cos(a)) for a in np.linspace(0, PI / 2, 5)[1:]] + [(0, up, -wall)]
    else:
        path = [(0, h, pz), (0.004, (h + up) / 2, pz), (0, up, pz)]
    at.add(tube(path, pr, 12, caps=False), "metal", c * 1.1, wear=0.8)
    for t in (0.03, 0.45, 0.8):
        at.add(lathe([(pr, -0.016), (pr + 0.012, 0), (pr, 0.016)], 12).move(0, h + (up - 0.13 - h) * t, pz), "metal", c * 1.5, wear=0.6)
    if pot_:
        kettle(at.sub((r * 0.15, h, r * 0.3)), 0.095, rust * 1.5, turn=0.6)
    at.add(lathe([(r * 2.0, 0), (r * 1.96, 0.02), (0, 0.022)], 18), "stone", tone(rng, K.foot, 0.08))
    at.post((0, 0, 0), r * 1.05, h)
    return at.sub((0, h, 0))


# ---------------------------------------------------------------- work


def _hammer(at, rng, f):
    at.add(f(rod((0, 0, 0), (0, 0.24, 0), 0.012, 6)), "wood", K.pale)
    at.add(f(box(0.1, 0.034, 0.034).move(0, 0.25, 0)), "metal", K.iron * 2, wear=0.4)


def _saw(at, rng, f, l=0.46):
    """a frame saw with a twisted string"""
    for s in (-1, 1):
        at.add(f(tube(curve([(s * l / 2, -0.1, 0), (s * l * 0.47, 0.02, 0), (s * l * 0.52, 0.13, 0)], 3), 0.013, 5)), "wood", tone(rng, K.pale, 0.1))
    at.add(f(rod((-l * 0.47, 0.02, 0), (l * 0.47, 0.02, 0), 0.011, 5)), "wood", K.pale)
    at.add(f(rod((-l * 0.51, 0.12, 0), (l * 0.51, 0.12, 0), 0.006, 4)), "rope", C.cord)
    x = np.linspace(-l / 2, l / 2, 23)
    at.add(f(sheet([np.stack([x, -0.115 + 0.012 * (np.arange(23) % 2), 0 * x], 1), np.stack([x, 0 * x - 0.075, 0 * x], 1)], (0, 0, 1)).merge(sheet([np.stack([x, -0.115 + 0.012 * (np.arange(23) % 2), 0 * x - 0.002], 1), np.stack([x, 0 * x - 0.075, 0 * x - 0.002], 1)], (0, 0, -1)))), "metal", C.steel, wear=0.3)


def _plane(at, rng, f):
    at.add(f(box(0.2, 0.045, 0.055).move(0, 0.0225, 0)), "wood", tone(rng, K.timber * 1.4, 0.05))
    at.add(f(box(0.012, 0.09, 0.036).rot_z(0.5).move(-0.01, 0.065, 0)), "metal", C.steel, wear=0.3)
    at.add(f(rod((-0.04, 0.05, -0.07), (-0.04, 0.05, 0.07), 0.01, 6)), "wood", K.timber)


def work_bench(at, rng, w=1.5, d=0.58, h=0.66, color=worn, board=0.62):
    """WALL. a joiner's bench: thick worn top, wooden vice at its left front, plane, hammer and shavings, a box of wood below.
    board: height of a panel behind it on which the tools hang, 0 for none"""
    for i in range(2):
        bd(at, rng, w, 0.07, d / 2 - 0.004, 0, h - 0.035, d * (0.25 + 0.5 * i), color * 1.12, 0.07, 0.013)
    for s in (-1, 1):
        for z in (0.07, d - 0.07):
            at.add(limb(0.085, h - 0.07, (s * 0.03, 0.0), n=1).move(s * (w / 2 - 0.16), 0, z), "wood", tone(rng, color * 0.85, 0.1))
        bd(at, rng, 0.05, 0.07, d - 0.1, s * (w / 2 - 0.15), 0.17, d / 2, color * 0.8)
    for i in range(3):
        bd(at, rng, w - 0.26, 0.022, 0.13, 0, 0.215, d / 2 + (i - 1) * 0.145, color * 0.85, 0.15)
    for i in range(7):      # offcuts on the lower board
        l = rng.uniform(0.3, 0.6)
        bd(at, rng, l, 0.035, 0.06, -w * 0.12 + rng.uniform(-0.08, 0.08), 0.245 + 0.036 * (i // 3), 0.17 + 0.09 * (i % 3) + 0.03 * (i // 3), pick(rng, (K.pale, C.oak * 0.8, color)), 0.15, ry=rng.uniform(-0.06, 0.06))
    at.add(lathe([(0.1, 0.226), (0.13, 0.4), (0.12, 0.4), (0.11, 0.36), (0, 0.36)], 12, 0.6).move(w * 0.27, 0, d * 0.55), "wood", K.pale * 0.9)
    # the vice
    vx = -w / 2 + 0.24
    bd(at, rng, 0.24, 0.3, 0.05, vx, h - 0.17, d + 0.09, color, 0.05, 0.014)
    at.add(rod((vx, h - 0.17, d - 0.04), (vx, h - 0.17, d + 0.2), 0.026, 9), "wood", K.pale)
    at.add(lathe([(0, 0), (0.036, 0), (0.042, 0.03), (0.036, 0.06), (0, 0.06)], 10).rot_x(PI / 2).move(vx, h - 0.17, d + 0.15), "wood", color * 0.8)
    at.add(rod((vx - 0.05, h - 0.30, d + 0.18), (vx + 0.05, h - 0.04, d + 0.18), 0.011, 6).merge(sphere(0.018, 7, 4).move(vx - 0.05, h - 0.30, d + 0.18), sphere(0.018, 7, 4).move(vx + 0.05, h - 0.04, d + 0.18)), "wood", K.pale)
    bd(at, rng, 0.16, 0.34, 0.028, vx, h + 0.0, d + 0.035, C.oak, 0.05, rz=0.12)      # what is being made: a small oar blade
    # on the top
    t = at.sub((0, h, 0))
    _plane(t, rng, lambda p: p.scale(1.25).rot_y(0.3).move(0.05, 0, d * 0.62))
    _hammer(t, rng, lambda p: p.rot_x(-PI / 2 + 0.05).rot_y(1.0).move(w * 0.42, 0.018, d * 0.8))
    bd(t, rng, 0.62, 0.028, 0.1, 0.12, 0.014, d * 0.33, C.oak, 0.05, ry=-0.05)
    for i in range(9):
        a0, r = rng.uniform(0, 6), rng.uniform(0.014, 0.026)
        a = np.linspace(0, 4.4, 8)
        q = np.array([[((r * (0.5 + s / 9)) * np.cos(s + a0), r + (r * (0.5 + s / 9)) * np.sin(s + a0), zz) for s in a] for zz in (-0.016, 0.016)])
        on = i < 5
        p = sheet(q, (0, 1, 0))
        (t if on else at).add(p.merge(p.clone().invert()).rot_y(rng.uniform(0, 3)).move(rng.uniform(-0.25, 0.05) if on else rng.uniform(-0.3, 0.3), 0.0, d * rng.uniform(0.5, 0.95) if on else d + rng.uniform(0.05, 0.25)), "wood", tone(rng, C.beech, 0.1))
    if board:
        for i in range(4):
            bd(at, rng, w, board / 4 - 0.003, 0.02, 0, h + (i + 0.5) * board / 4, 0.012, color * 0.85, 0.12, skip="-z")
        b = at.sub((0, h + 0.02, 0.03))
        _saw(b, rng, lambda p: p.rot_z(0.1).move(-w * 0.27, board * 0.58, 0.012))
        _hammer(b, rng, lambda p: p.move(w * 0.06, board * 0.34, 0.012))
        for i in range(5):
            x = w * (0.17 + 0.055 * i)
            b.add(rod((x, board * 0.56, 0.018), (x, board * 0.72, 0.018), 0.013, 6), "wood", tone(rng, C.oak, 0.15))
            b.add(box(0.012 + 0.004 * i, 0.15, 0.005, skip="-z").move(x, board * 0.49, 0.018), "metal", C.steel, wear=0.3)
        bd(b, rng, w * 0.3, 0.03, 0.05, w * 0.28, board * 0.56, 0.018, color)
        b.add(extrude([(0, 0), (0.2, 0), (0.2, 0.03), (0.03, 0.03), (0.03, 0.16), (0, 0.16)], 0.01).rot_z(-0.1).move(-0.02 - w * 0.06, board * 0.42, 0.0), "wood", K.pale)
    at.solid((0, h / 2, d / 2), (w, h, d))
    return at.sub((w * 0.1, h, d * 0.55))


def loom(at, rng, w=1.05, l=1.45, h=1.4, color=worn, warp=cream, weave=(K.blue, K.linen, K.ochre, madder)):
    """FREE. a floor loom, the weaver's board at +z: threads from the beam at the back over two heddle frames, a comb, and a striped cloth growing on the front beam"""
    zb, zf = -l / 2 + 0.08, l / 2 - 0.42      # back beam, cloth beam
    yb, yf = 0.82, 0.66
    for s in (-1, 1):
        x = s * (w / 2 - 0.04)
        bd(at, rng, 0.07, 0.08, l, x, 0.3, 0, color, 0.08)
        for z, hh in ((zb, yb + 0.1), (0.0, h), (zf, yf + 0.06), (l / 2 - 0.06, 0.42)):
            bd(at, rng, 0.065, hh, 0.075, x, hh / 2, z, color, 0.12)
        bd(at, rng, 0.05, 0.06, zf - zb, x, yb - 0.09, (zf + zb) / 2, color * 0.9, rx=0.13)
        bd(at, rng, 0.05, 0.06, 0.72, x, h - 0.05, 0.06, color)
    bd(at, rng, w + 0.06, 0.07, 0.07, 0, h - 0.0, 0.0, color * 1.1, 0.05)
    bd(at, rng, w - 0.05, 0.06, 0.06, 0, h - 0.05, 0.38, color * 1.1, 0.05)
    bd(at, rng, w - 0.08, 0.04, 0.24, 0, 0.44, l / 2 - 0.11, color * 1.15, 0.05, 0.014)      # the weaver's board
    bd(at, rng, w - 0.06, 0.06, 0.06, 0, 0.3, zb, color)
    cw = w - 0.26
    at.add(rod((-w / 2 - 0.02, yb, zb), (w / 2 + 0.02, yb, zb), 0.035, 9), "wood", tone(rng, color, 0.1))
    at.add(rod((-cw / 2, yb, zb), (cw / 2, yb, zb), 0.062, 12), "rope", warp * 0.85)
    for s in (-1, 1):
        for a in (0.4, 0.4 + PI / 2):
            at.add(box(0.02, 0.32, 0.04).rot_x(a).move(s * (w / 2 + 0.01), yb, zb), "wood", tone(rng, color, 0.1))
    at.add(rod((-w / 2 - 0.02, yf - 0.03, zf), (w / 2 + 0.02, yf - 0.03, zf), 0.035, 9), "wood", color)
    # stripes across the finished cloth
    zc = zf - 0.3
    n = 26
    prng = [weave[k] for k in (0, 0, 0, 1, 2, 1, 0, 0, 3, 1, 3, 0, 0, 0, 1, 2, 2, 1, 0, 3, 0, 1, 1, 0, 0, 0)]
    T = np.linspace(0, 1, n + 1)
    line = [(yf + 0.012 + (yb + 0.062 - yf - 0.012) * (zf - z) / (zf - zb), z) for z in np.linspace(zc, zf, 10)] + [(yf - 0.03 + 0.05 * np.cos(a), zf + 0.05 * np.sin(a)) for a in np.linspace(0.3, 3.0, 17)]
    P = np.array([[(x, y, z) for x in np.linspace(-cw / 2, cw / 2, 7)] for y, z in line])
    col = np.array([[prng[j] * (1.0 if (i + j) % 2 else 0.93) if prng[j] is not weave[2] else (weave[2] if i % 2 else weave[0]) for i in range(6)] for j in range(n)])
    p, c = cells(P, col, lambda q: q - V(0, yf - 0.1, zf - 0.08))
    at.add(p, "cloth", c)
    # threads: every other goes up behind the comb
    m = 26
    hz = (-0.10, -0.02)
    thr = Part()
    ya = lambda z: yf + 0.012 + (yb + 0.062 - yf - 0.012) * (zf - z) / (zf - zb)
    for i in range(m):
        x = -cw / 2 + (i + 0.5) * cw / m
        d = 0.045 * (1 if i % 2 else -1)
        zz = hz[i % 2]
        pts = [(ya(zc), zc), (ya(zz) + d, zz), (ya(zb), zb)]
        thr.merge(sheet([[(x - 0.005, y, z), (x + 0.005, y, z)] for y, z in pts], (0, 1, 0)))
    at.add(thr.merge(thr.clone().move(0, -0.001, 0).invert()), "cloth", warp)
    for k, z in enumerate(hz):
        d = 0.045 * (1 if k else -1)
        y0 = ya(z) + d
        for dy in (-0.17, 0.17):
            bd(at, rng, cw + 0.08, 0.026, 0.02, 0, y0 + dy, z, K.pale, 0.1)
        s = Part()
        for i in range(k, m, 2):
            x = -cw / 2 + (i + 0.5) * cw / m
            s.merge(quad(x - 0.003, x + 0.003, y0 - 0.16, y0 + 0.16, z + 0.001))
        at.add(s.merge(s.clone().move(0, 0, 0)), "cloth", K.linen)
        for sx in (-1, 1):
            at.add(rod((sx * cw * 0.3, y0 + 0.18, z), (sx * cw * 0.3, h - 0.03, 0.0), 0.006, 4), "rope", C.cord)
            at.add(rod((sx * cw * 0.12, y0 - 0.18, z), ((k - 0.5) * 0.24, 0.13, 0.12), 0.005, 4), "rope", C.cord)
        bd(at, rng, 0.09, 0.022, 0.5, (k - 0.5) * 0.24, 0.10 + 0.03 * k, 0.18, color, 0.1, rx=0.12)
    # the comb that beats the weft, hanging from the top
    zk = zc - 0.04
    for sx in (-1, 1):
        at.add(beam([(sx * (cw / 2 + 0.03), h - 0.06, 0.2), (sx * (cw / 2 + 0.03), ya(zk) - 0.08, zk)], 0.03, 0.03, (0, 0, 1)), "wood", tone(rng, color, 0.1))
    for dy in (-0.07, 0.07):
        bd(at, rng, cw + 0.1, 0.045, 0.035, 0, ya(zk) + dy, zk, color * 1.15, 0.05)
    # shuttle
    at.add(sphere(0.12, 8, 5).scale(1, 0.13, 0.2).rot_y(0.3).move(0.16, yf + 0.045, zf - 0.13), "wood", C.oak * 0.9)
    at.solid((0, 0.5, 0), (w, 1.0, l))
    at.solid((0, h - 0.2, 0.05), (w, 0.4, 0.4))


def ladder(at, rng, h=2.2, w=0.42, lean=0.24, color=K.pale, bamboo=False):
    """its feet stand at the origin, it leans back (-z): the top is at height h and z = -h * tan(lean). Every rung a little different"""
    k = np.tan(lean)
    for s in (-1, 1):
        a, b = V(s * w * 0.54, 0, 0), V(s * w * 0.46, h + 0.12, -(h + 0.12) * k)
        if bamboo:
            at.add(tube([a, (a + b) / 2 + V(s * 0.012, 0, 0), b], 0.026, 7), "wood", tone(rng, K.bamboo, 0.1))
        else:
            at.add(beam([a, (a + b) / 2 + V(s * 0.01, 0, 0), b], 0.032, 0.062, (0, 0, 1)), "wood", tone(rng, color, 0.08))
    n = max(2, round(h / 0.27))
    for i in range(n):
        y = (i + 0.7) * h / n + rng.uniform(-0.012, 0.012)
        q = w * (0.54 - 0.08 * y / h) + 0.02
        dy = rng.uniform(-0.01, 0.01)
        at.add(rod((-q, y - dy, -y * k), (q, y + dy, -y * k), 0.018, 6), "wood", tone(rng, color * (0.8 if i % 4 else 1.05), 0.14))
        if i in (1, n - 2):
            for s in (-1, 1):
                at.add(lathe([(0.03, -0.03), (0.046, 0), (0.03, 0.03)], 7).scale(1, 1, 1).move(s * w * (0.54 - 0.08 * y / h), y, -y * k), "rope", tone(rng, C.cord, 0.1))
    at.solid((0, h / 2, -h * k / 2), (w + 0.05, h / np.cos(lean) * 0.98, 0.09), 0.0, -lean)


# ---------------------------------------------------------------- cloth, water, rain


def curtain(at, rng, w=1.3, h=1.95, color=K.blue, hem=cream, open_=0.55, pole=K.bamboo, pair=True, style="drape", low=0.06, sway=0.08, posts=False):
    """divides a room or a door: hangs from a pole of length w at height h. style: drape (pleats on rings, open_ 0 drawn shut .. 0.8 tied aside, a pair or one
    from the left) or flaps (a short door curtain of split strips with a round sign, low: where it ends, 1.1 is good). posts: stands on two poles of its own"""
    at.add(tube([(-w / 2 - 0.06, h, 0), (0, h - 0.008, 0), (w / 2 + 0.06, h, 0)], 0.02, 8), "wood", pole)
    for s in (-1, 1):
        at.add(sphere(0.03, 8, 5).move(s * (w / 2 + 0.07), h, 0), "wood", K.timber)
        if posts:
            at.add(rod((s * (w / 2 + 0.03), 0.03, 0), (s * (w / 2 + 0.03), h + 0.05, 0), 0.022, 7), "wood", tone(rng, pole, 0.1))
            at.add(beam([(s * (w / 2 + 0.03), 0.025, -0.2), (s * (w / 2 + 0.03), 0.025, 0.2)], 0.06, 0.05), "wood", K.timber)
            at.post((s * (w / 2 + 0.03), 0, 0), 0.05, h)
    free = lambda q: np.clip((h - q[:, 1]) / (h - low), 0, 1) * sway
    if style == "flaps":
        n = max(2, round(w / 0.32))
        for i in range(n):
            x, ww, f = -w / 2 + (i + 0.5) * w / n, w / n - 0.012, rng.uniform(0, 6)
            P = np.array([[(x + (u - 0.5) * ww, h - 0.03 - v * (h - 0.03 - low) + 0.01 * np.sin(u * 5 + f) * v, 0.025 * np.sin(u * 6 + f) * (0.3 + v) + 0.03 * v * np.sin(f)) for u in np.linspace(0, 1, 6)] for v in np.linspace(0, 1, 9)])
            col = np.array([[hem if j == 7 else color for _ in range(5)] for j in range(8)])
            p, c = cells(P, col, (0, 0, 1))
            at.add(p, "cloth", c, sway=free, phase=rng.uniform())
            for u in (0.2, 0.8):
                at.add(tube([V(x + (u - 0.5) * ww, h + 0.028 * np.sin(a) - 0.012, 0.03 * np.cos(a)) for a in np.linspace(0, TAU, 9)[:-1]], 0.012, 4, closed=True), "cloth", color * 0.8)
        r = min(0.17, (h - low) * 0.27)
        for s, z in ((1, 0.052), (-1, 0.052)):      # the sign: a wave in a ring, on both sides
            g = at.sub((0, (h + low) / 2 + 0.02, 0), 0 if s > 0 else PI)
            ring_ = Part()
            for a0 in np.linspace(0, TAU, 21)[:-1]:
                q = [(np.cos(a) * rr, np.sin(a) * rr, z) for rr in (r * 0.84, r) for a in (a0, a0 + TAU / 20)]
                ring_.merge(sheet([[q[0], q[1]], [q[2], q[3]]], (0, 0, 1)))
            g.add(ring_, "cloth", hem)
            X = np.linspace(-0.7, 0.7, 13)
            for k in range(3):
                yy = (k - 1) * r * 0.36 + 0.08 * r * np.sin(X * 9 + k)
                q = np.sqrt(np.clip(0.66 - ((k - 1) * 0.36) ** 2, 0.1, 1)) / 0.7
                g.add(sheet([np.stack([X * r * q, yy - 0.05 * r, 0 * X + z], 1), np.stack([X * r * q, yy + 0.05 * r, 0 * X + z], 1)], (0, 0, 1)), "cloth", hem)
        return
    for s in ((-1, 1) if pair else (-1,)):
        full = w / 2 if pair else w
        near = full * (1 - open_)
        n = max(4, round(full / 0.14))
        f = rng.uniform(0, 6)
        tie = low + (h - low) * 0.42
        def at_(u, v):
            """u from the outer edge inwards, v downwards"""
            y = h - 0.055 - v * (h - 0.055 - low)
            k = np.exp(-(((y - tie) / 0.3) ** 2)) * np.clip(open_ * 1.6, 0, 1)
            wid = near * (1 - 0.7 * k) + (0.1 * near * np.clip((tie - y) / tie, 0, 1) if open_ > 0.3 else 0)
            amp = (0.036 + 0.032 * open_) * (0.6 + 0.6 * v) * (1 - 0.45 * k)
            return (s * (w / 2 - u * wid), y, amp * np.sin(u * n * TAU * 0.5 + f) + 0.008 * np.sin(v * 7 + u * 9))
        P = np.array([[at_(u, v) for u in np.linspace(0, 1, n * 3 + 1)] for v in np.linspace(0, 1, 11)])
        col = np.array([[hem if j == 9 else color * (0.96 + 0.04 * (i % 2)) for i in range(n * 3)] for j in range(10)])
        p, c = cells(P, col, (0, 0, 1))
        at.add(p, "cloth", c, sway=free, phase=rng.uniform())
        for i in range(n):
            x = at_((i + 0.5) / n, 0)[0]
            at.add(tube([V(x + 0.01 * np.cos(a * 1.0), h - 0.02 + 0.036 * np.sin(a), 0.034 * np.cos(a)) for a in np.linspace(0, TAU, 9)[:-1]], 0.0055, 4, closed=True), "metal", K.brass, wear=0.4)
        if open_ > 0.3:
            x0, x1 = at_(0, 0)[0], at_(1, (h - 0.055 - tie) / (h - 0.055 - low))[0]
            at.add(lathe([(1, -0.022), (1.06, 0), (1, 0.022)], 12).scale(abs(x1 - x0) / 2 + 0.014, 1, 0.055).move((x0 + x1) / 2, tie, 0), "cloth", K.ochre)


def wash_stand(at, rng, w=0.5, d=0.42, h=0.62, back=1.2, color=oiled, basin=hexcol(0x9DB8A2), towel=K.linen, stripe=K.blue, metal=K.brass):
    """WALL. a basin of water in a frame, a bronze mirror above it between two curled posts, a towel over the rail, a bucket below"""
    for s in (-1, 1):
        at.add(limb(0.04, h - 0.02, lambda t: (s * 0.02 * np.cos(t * PI), 0.02 * np.cos(t * PI)), n=4).move(s * (w / 2 - 0.03), 0, d - 0.04), "wood", tone(rng, color, 0.07))
        at.add(tube(curve([(s * (w / 2 - 0.03), 0, 0.04), (s * (w / 2 - 0.03), h, 0.04), (s * (w / 2 - 0.035), back - 0.1, 0.04), (s * (w / 2 + 0.03), back, 0.04), (s * (w / 2 + 0.05), back - 0.05, 0.04)], 4), 0.019, 7), "wood", tone(rng, color, 0.06))
        bd(at, rng, 0.026, 0.035, d - 0.08, s * (w / 2 - 0.03), h * 0.26, d / 2, color)
        bd(at, rng, 0.03, 0.045, d - 0.05, s * (w / 2 - 0.03), h - 0.04, d / 2, color)
    bd(at, rng, w - 0.05, 0.045, 0.03, 0, h - 0.04, d - 0.04, color)
    apron(at, rng, w - 0.1, 0.07, h - 0.06, d - 0.03, color)
    bd(at, rng, w - 0.05, 0.02, d - 0.06, 0, h * 0.26 + 0.02, d / 2, color * 0.9)
    for y in (back - 0.13, h + 0.12):
        bd(at, rng, w - 0.07, 0.028, 0.022, 0, y, 0.04, color)
    # mirror
    my = (h + back) / 2 + 0.03
    at.add(lathe([(0.135, 0), (0.14, 0.012), (0.12, 0.02), (0.115, 0.012), (0, 0.013)], 20, 0.5).rot_x(PI / 2 - 0.08).move(0, my, 0.05), "metal", np.array(metal) * 1.0, wear=0.12)
    # basin
    r = min(w, d) * 0.47
    q = lathe([(r * 0.55, h - 0.10), (r * 0.85, h - 0.05), (r * 0.98, h + 0.02), (r * 1.08, h + 0.032), (r * 1.08, h + 0.04), (r * 0.95, h + 0.034), (r * 0.86, h - 0.01), (r * 0.8, h - 0.02)], 22, 0.8).move(0, 0, d / 2 + 0.01)
    at.add(q, "paint", tone(rng, basin, 0.04), wear=0.1)
    at.add(disc(0, 0, r * 0.89, 0, 20).rot_x(-PI / 2).move(0, h + 0.006, d / 2 + 0.01), "paint", hexcol(0x55757C), wear=0.0)
    # towel over the rail on the right leg
    f = rng.uniform(0, 6)
    y = back - 0.12
    line = [(y - 0.24, 0.026), (y - 0.1, 0.024), (y + 0.014, 0.03), (y + 0.016, 0.054), (y - 0.08, 0.064), (y - 0.2, 0.068), (y - 0.3, 0.07), (y - 0.33, 0.07), (y - 0.36, 0.072), (y - 0.39, 0.074)]
    P = np.array([[(w * 0.29 + u * 0.075, yy, z + 0.006 * np.sin(u * 4 + f) * (i > 3)) for u in np.linspace(-1, 1, 5)] for i, (yy, z) in enumerate(line)])
    p, c = cells(P, np.array([[stripe if j == 7 else towel for _ in range(4)] for j in range(9)]), (0, 0, 1))
    at.add(p, "cloth", c)
    bucket(at.sub((0, h * 0.26 + 0.03, d / 2)), 0.12, 0.17)
    at.solid((0, h / 2, d / 2), (w, h, d))
    return at.sub((0, h, d / 2))


def umbrella(at, rng, l=0.78, color=K.ochre, a=(0, 0.04, 0), b=(0.05, 0.8, 0)):
    """a folded umbrella of oiled paper, its point at a, its handle towards b"""
    a, d = V(*a), norm(V(*b) - V(*a))
    n = 9
    prof = lathe([(0.006, 0.0), (0.012, 0.03), (0.034, l * 0.1), (0.05, l * 0.5), (0.064, l * 0.68), (0.03, l * 0.7), (0.014, l * 0.7)], n * 2, 3)
    ang = np.arctan2(prof.pos[:, 2], prof.pos[:, 0])
    k = 1 + 0.16 * np.cos(ang * n)
    prof.pos[:, 0] *= k
    prof.pos[:, 2] *= k
    from kit import smooth_normals
    smooth_normals(prof)
    y = prof.pos[:, 1:2]
    col = tone(rng, color, 0.08) * (0.88 + 0.16 * np.cos(ang * n))[:, None]
    col = np.where((y > l * 0.66) & (y < l * 0.69), cream * 0.9, col)
    side = norm(np.cross(d, (0, 0, 1)))
    f = lambda p: p.basis(side, d, np.cross(side, d)).at(a)
    at.add(f(prof), "paper", col)
    at.add(f(rod((0, l * 0.66, 0), (0, l, 0), 0.011, 7)), "wood", K.bamboo)
    at.add(f(lathe([(0.012, l * 0.95), (0.017, l * 0.97), (0.017, l), (0, l + 0.006)], 8)), "wood", K.timber)
    at.add(f(lathe([(0.058, l * 0.56), (0.064, l * 0.575), (0.06, l * 0.59)], 10)), "rope", C.cord)


def umbrella_stand(at, rng, n=3, sticks=2, r=0.15, h=0.34, color=K.blue * 1.3, umbrellas=(K.ochre, jade, madder, K.linen)):
    """FREE. a tall glazed jar with folded umbrellas and walking sticks in it"""
    prof = [(r * 0.78, 0), (r * 0.8, h * 0.05), (r, h * 0.3), (r * 0.98, h * 0.7), (r * 0.84, h * 0.88), (r * 0.94, h), (r * 0.84, h), (r * 0.74, h * 0.86), (r * 0.8, h * 0.4), (0, h * 0.4)]
    ys = [0, 0.05, 0.3, 0.38, 0.44, 0.56, 0.62, 0.7, 0.88, 1]
    q = [(np.interp(y, [p[1] / h for p in prof[:6]], [p[0] for p in prof[:6]]), y * h) for y in ys] + prof[6:]
    p = lathe(q, 18, 0.7)
    out = np.hypot(p.pos[:, 0], p.pos[:, 2]) > r * 0.76
    y = p.pos[:, 1] / h
    c = np.where((((np.abs(y - 0.41) < 0.031) | (np.abs(y - 0.59) < 0.031) | (y > 0.985)) & out)[:, None], cream, tone(rng, color, 0.05))
    at.add(p, "paint", c * np.where(out, 1, 0.25)[:, None], wear=0.15)
    m = n + sticks
    for i in range(m):
        a = i * TAU / m + 0.4
        d = V(np.sin(a), 0, np.cos(a))
        foot, top = -d * r * 0.4 + V(0, h * 0.42, 0), d * r * 0.72 + V(0, h, 0)
        t = norm(top - foot)
        if i < n:
            l = rng.uniform(0.78, 0.9)
            umbrella(at, rng, l, umbrellas[i % len(umbrellas)], foot - V(0, 0.02, 0), foot - V(0, 0.02, 0) + t)
        else:
            l, side = rng.uniform(0.68, 0.8), norm(V(t[2], 0, -t[0]))
            e = foot + t * l
            pts = [foot, foot + t * l * 0.5, e] + ([e + V(0, 0.035, 0) + side * 0.03, e + V(0, 0.03, 0) + side * 0.075, e + V(0, -0.015, 0) + side * 0.09] if i % 2 == 0 else [e + t * 0.04 + side * 0.01])
            at.add(tube(pts, lambda u: 0.0125 + (0.012 if i % 2 and u > 0.9 else 0), 6), "wood", tone(rng, K.timber * 1.4, 0.15))
    at.post((0, 0, 0), r, h + 0.2)


# ---------------------------------------------------------------- time


def tall_clock(at, rng, w=0.46, d=0.3, h=1.95, color=oiled, face=cream, metal=K.brass, hour=(10, 9), roof=None):
    """WALL. a clock taller than its owner: a little roof with turned-up eaves, a dial with a moon that peeps out, weights and a pendulum behind bars,
    a bird that looks whether it is time. hour: (hour, minute) of the hands"""
    roof = color * 0.6 if roof is None else roof
    y1, y2, y3 = h * 0.2, h * 0.63, h * 0.88
    g = at
    bd(g, rng, w + 0.04, 0.07, d + 0.02, 0, 0.035, d / 2, color * 0.8, r=0.014, skip="-y")
    bd(g, rng, w, y1 - 0.06, d - 0.02, 0, (y1 + 0.06) / 2, d / 2 - 0.01, color, 0.04, skip="-z")
    bd(g, rng, w * 0.68, y1 * 0.45, 0.014, 0, y1 * 0.6, d - 0.014, color * 1.15)
    pull(g, 0, y1 * 0.62, d - 0.006, metal, 0.02)
    bd(g, rng, w + 0.03, 0.03, d + 0.015, 0, y1 + 0.01, d / 2, color * 1.1, 0.03)
    # waist: open in front
    ww, dd = w * 0.74, d * 0.8
    g.add(quad(-ww / 2, ww / 2, y1, y2, 0.02), "wood", color * 0.4)
    for s in (-1, 1):
        bd(g, rng, 0.045, y2 - y1, dd, s * (ww / 2 - 0.022), (y1 + y2) / 2, dd / 2, color, 0.05, skip="-z-y+y")
        f = g.sub((s * ww * 0.27, 0, dd * 0.55))      # weights on chains
        yy = y1 + (y2 - y1) * (0.42 if s < 0 else 0.66)
        f.add(rod((0, yy, 0), (0, y2, 0), 0.004, 4), "metal", metal, wear=0.3)
        f.add(lathe([(0, -0.1), (0.022, -0.1), (0.027, -0.085), (0.027, -0.01), (0.012, 0.005), (0, 0.012)], 9, 0.6).move(0, yy, 0), "metal", metal, wear=0.25)
    a = 0.09
    e = V(np.sin(a) * (y2 - y1) * 0.72, y2 - np.cos(a) * (y2 - y1) * 0.72, dd * 0.78)
    g.add(rod((0, y2, dd * 0.78), e, 0.005, 5), "wood", K.pale)
    g.add(lathe([(0.052, -0.006), (0.052, 0.004), (0.04, 0.012), (0, 0.016)], 16).rot_x(PI / 2).at(e), "metal", metal * 1.1, wear=0.15)
    for s in (-1, 1):
        for t in (0.09, 0.91):
            yy = y1 + (y2 - y1) * t
            bd(g, rng, ww - 0.09, 0.012, 0.012, 0, yy, dd - 0.01, color * 1.2)
        bd(g, rng, 0.012, y2 - y1, 0.012, s * ww * 0.36, (y1 + y2) / 2, dd - 0.01, color * 1.2)
    # head
    bd(g, rng, w * 0.98, 0.035, d + 0.02, 0, y2 + 0.01, d / 2, color * 1.1, 0.03)
    bd(g, rng, w * 0.92, y3 - y2, d - 0.01, 0, (y2 + y3) / 2, d / 2, color, 0.04, skip="-z")
    r, cy = w * 0.37, (y2 + y3) / 2 + 0.005
    f = g.sub((0, cy, d - 0.003))
    f.add(lathe([(r * 1.1, 0), (r * 1.1, 0.014), (r * 1.0, 0.018), (r * 0.98, 0.006)], 26).rot_x(PI / 2), "metal", metal, wear=0.3)
    f.add(disc(0, 0, r * 0.99, 0.004, 26), "paint", face, wear=0.5)
    f.add(disc(0, -r * 0.42, r * 0.33, 0.0055, 16), "paint", K.blue, wear=0.3)
    f.add(disc(r * 0.07, -r * 0.40, r * 0.19, 0.0068, 12), "paint", K.ochre * 1.3, wear=0.3)
    marks = Part()
    for i in range(12):
        big = i % 3 == 0
        marks.merge(quad(-0.0065 if big else -0.004, 0.0065 if big else 0.004, r * (0.72 if big else 0.8), r * 0.92, 0.006).rot_z(-i * TAU / 12))
    f.add(marks, "paint", K.blue * 0.5, wear=0.4)
    for ang, l, b, z in ((-(hour[0] + hour[1] / 60) * TAU / 12, 0.5, 0.013, 0.012), (-hour[1] * TAU / 60, 0.8, 0.009, 0.015)):
        f.add(flat([(0, -r * 0.12), (b, r * l * 0.55), (0, r * l), (-b, r * l * 0.55)], z).rot_z(ang), "paint", soot, wear=0.3)
    f.add(sphere(0.013, 8, 5).move(0, 0, 0.012), "metal", metal, wear=0.2)
    # roof: two hollow slopes to the sides, and the bird's window in the gable
    top, X = h, np.linspace(-1, 1, 13)
    ry = lambda x: y3 + 0.0 + (top - y3) * (1 - np.abs(x)) ** 1.5 + 0.05 * np.clip(np.abs(x) - 0.75, 0, 1) / 0.25
    rx = X * (w * 0.68)
    R0 = np.stack([rx, ry(X) + 0.03, 0 * X - 0.0], 1)
    R1 = R0 + V(0, 0, d + 0.07)
    g.add(sheet([R0, R1], (0, 1, 0)), "wood", tone(rng, roof, 0.05))
    g.add(sheet([R1 - V(0, 0.032, 0), R1], (0, 0, 1)), "wood", roof * 1.5)
    g.add(sheet([R0 - V(0, 0.032, 0), R1 - V(0, 0.032, 0)], (0, -1, 0)), "wood", roof * 0.7)
    g.add(tube([(0, top + 0.035, 0), (0, top + 0.035, d + 0.085)], 0.02, 7), "wood", roof * 1.3)
    q = np.abs(X) < 0.75
    g.add(sheet([np.stack([rx[q], 0 * rx[q] + y3 - 0.01, 0 * rx[q] + d - 0.005], 1), np.stack([rx[q], ry(X[q]), 0 * rx[q] + d - 0.005], 1)], (0, 0, 1)), "wood", color * 1.05)
    b = g.sub((0, y3 + (top - y3) * 0.34, d))
    b.add(disc(0, 0, 0.042, -0.002, 14), "paint", soot * 0.6, wear=1)
    b.add(tube([V(np.cos(a) * 0.043, np.sin(a) * 0.043, 0) for a in np.linspace(0, TAU, 13)[:-1]], 0.006, 4, closed=True), "wood", color * 1.4)
    b.add(sphere(0.026, 10, 6).scale(1, 0.95, 1.2).move(0, -0.012, 0.012), "paint", K.ochre * 1.2, wear=0.5)
    b.add(lathe([(0.009, 0), (0, 0.026)], 6).rot_x(PI / 2).move(0, -0.014, 0.04), "paint", rust, wear=0.4)
    for s in (-1, 1):
        b.add(sphere(0.005, 6, 4).move(s * 0.013, -0.002, 0.035), "paint", soot * 0.3)
    at.solid((0, h / 2, d / 2), (w, h, d))
    return at.sub((0, h, d / 2))


# ---------------------------------------------------------------- rugs


def _weave(nx, ny, style, rng):
    """which of the colours each knot has: 0 ground, 1 dark, 2 light, 3 and 4 accents"""
    i, j = np.meshgrid(np.arange(nx), np.arange(ny))
    a, b = np.minimum(i, nx - 1 - i), np.minimum(j, ny - 1 - j)      # distance to the edges: every pattern is even on both sides
    e = np.minimum(a, b)
    along = np.where(a < b, b, a)
    m = np.zeros((ny, nx), int)
    cx, cy = np.abs(i - (nx - 1) / 2), np.abs(j - (ny - 1) / 2)
    if style == "stripe":
        s = [1, 1, 2, 3, 3, 2, 0, 0, 0, 4, 0, 0, 0]
        m = np.array(s)[a % len(s)]
        m = np.where((a % 13 == 9) & (b % 2 == 0), 2, m)
    elif style == "plaid":
        m = np.where((a // 3) % 2 == 0, 0, 1) + np.where((b // 3) % 2 == 0, 0, 1)
        m = np.where(m == 2, 1, np.where(m == 1, 3, 2))
    else:
        if style == "diamond":
            k = (cx + cy).astype(int)
            m = np.where(k % 12 < 2, 2, np.where(k % 12 < 5, 3, np.where(k % 12 == 8, 4, 0)))
        elif style == "medallion":
            k = np.round(cx * (ny / nx) * 1.25 + cy).astype(int)
            R = ny * 0.36
            m = np.where(k < R * 0.2, 4, np.where(k < R * 0.36, 2, np.where(k < R * 0.72, 3, np.where(k < R * 0.86, 2, np.where(k < R, 1, 0)))))
            stars = ((i + 2 * (j // 6)) % 7 == 3) & (j % 6 == 3)
            m = np.where((m == 0) & stars, 2, m)
            corner = (a + b) < ny * 0.36
            m = np.where(corner, np.where((a + b) > ny * 0.36 - 2, 2, 3), m)
        elif style == "cloud":
            for _ in range(max(3, nx * ny // 150)):
                x, y, l = rng.integers(6, nx - 6), rng.integers(6, ny - 6), rng.integers(2, 5)
                for dx, dy, c in [(q, 0, 2) for q in range(-l, l + 1)] + [(q, 1, 2) for q in range(-l + 1, l - 1)] + [(q, 2, 2) for q in range(-1, 1)] + [(q, -1, 4) for q in range(-l + 1, l)]:
                    if 5 < x + dx < nx - 6 and 5 < y + dy < ny - 6:
                        m[y + dy, x + dx] = c
        # the border: dark hem, light line, a running key, a light line
        key = np.array([[1, 1, 1, 1, 1, 0], [1, 0, 0, 0, 1, 0], [1, 0, 1, 1, 1, 0]]) if style == "cloud" else np.array([[1, 0, 0, 0, 0, 1], [1, 1, 0, 0, 1, 1], [1, 1, 1, 1, 1, 1]])
        band = np.where(key[np.clip(e - 2, 0, 2), along % 6] == 1, 3, 2)
        m = np.where(e == 0, 1, np.where(e == 1, 1, np.where(e < 5, band, np.where(e == 5, 1, m))))
    return m


def rug(at, rng, w=1.7, d=1.15, shape="rect", style="medallion", colors=(K.blue, K.blue * 0.45, cream, madder, K.ochre), knot=0.034, y=0.008, fringe=True):
    """FREE. lies y above the floor. shape: rect, round (w across) or oval. style for rect: medallion diamond cloud stripe plaid; round and oval ones are
    rings, plain with style 'braid' or with triangles and petals. colors: ground, dark, light, two accents. knot: size of the coloured squares"""
    cs = [np.asarray(c, float) for c in colors]
    if shape == "rect":
        nx, ny = max(12, round(w / knot)), max(12, round(d / knot))
        m = _weave(nx, ny, style, rng)
        X, Z = np.linspace(-w / 2, w / 2, nx + 1), np.linspace(-d / 2, d / 2, ny + 1)
        warp_ = lambda x, z: (x * (1 + 0.012 * np.sin(z * 5)), z * (1 + 0.014 * np.sin(x * 4 + 1)))
        done = np.zeros_like(m, bool)
        pos, col = [], []
        for j in range(ny):      # neighbours of one colour become one piece
            i = 0
            while i < nx:
                if done[j, i]:
                    i += 1
                    continue
                k = i
                while k + 1 < nx and m[j, k + 1] == m[j, i] and not done[j, k + 1] and k - i < 11:
                    k += 1
                q = j
                while q + 1 < ny and (m[q + 1, i:k + 1] == m[j, i]).all() and not done[q + 1, i:k + 1].any() and q - j < 11:
                    q += 1
                done[j:q + 1, i:k + 1] = True
                pos += [(X[i], Z[j]), (X[i], Z[q + 1]), (X[k + 1], Z[q + 1]), (X[k + 1], Z[j])]
                c = cs[m[j, i]] * (1 + 0.06 * np.sin(j * 1.9) + rng.uniform(-0.04, 0.04))
                col += [c] * 4
                i = k + 1
        g = np.array([warp_(x, z) for x, z in [(x, -d / 2) for x in X[::4]] + [(x, d / 2) for x in X[::4]]]) * 0.995      # a ground below, so that no light comes through the seams
        k = len(g) // 2
        at.add(sheet([[(x, y - 0.003, z) for x, z in g[:k]], [(x, y - 0.003, z) for x, z in g[k:]]], (0, 1, 0)), "cloth", cs[0])
        x, z = warp_(*np.array(pos).T)
        k = np.arange(len(pos) // 4)[:, None] * 4
        at.add(Part(np.stack([x, 0 * x + y, z], 1), np.tile([0, 1, 0], (len(x), 1)), np.stack([x, z], 1), np.concatenate([k + [0, 1, 2], k + [0, 2, 3]])), "cloth", np.array(col))
        if fringe:
            for s in (-1, 1):
                n = round(d / 0.04)
                f = Part()
                for i in range(n):
                    z0, l = -d / 2 + (i + 0.5) * d / n, rng.uniform(0.04, 0.06)
                    f.merge(Part([(s * (w / 2 - 0.004), y - 0.001, z0 - 0.013), (s * (w / 2 - 0.004), y - 0.001, z0 + 0.013), (s * (w / 2 + l), y - 0.004, z0 + rng.uniform(-0.012, 0.012))], [(0, 1, 0)] * 3, [(0, 0), (0, 0.03), (0.05, 0.015)], [(0, 1, 2) if s > 0 else (0, 2, 1)]))
                at.add(f, "cloth", cs[2] * 0.9)
        return
    rx, rz = w / 2, (w if shape == "round" else d) / 2
    if style == "braid":
        n, seg = max(5, round(min(rx, rz) / 0.055)), 44
        seq = [0, 0, 2, 0, 3, 3, 2, 1, 0, 4, 0, 2, 1]
        ring_ = [[seq[k % len(seq)] if (k % 3 or i % 2) else 1 for i in range(seg)] for k in range(n)][::-1]
        rad = np.linspace(1, 0, n + 1)
    else:
        seg = 48
        rad = np.array([1, 0.95, 0.9, 0.84, 0.78, 0.72, 0.68, 0.58, 0.48, 0.38, 0.33, 0.24, 0.14, 0.0])
        t = np.arange(seg)
        tri = lambda k: np.where(np.minimum(t % 6, 5 - t % 6) >= k, 3, 2)
        petal = lambda k: np.where(np.abs(t % 8 - 3.5) < k, 2, 0)
        ring_ = [np.full(seg, 1), np.full(seg, 2), tri(2), tri(1), tri(0), np.full(seg, 1), petal(1), petal(2.6), petal(2.6), petal(1.6), np.full(seg, 1), np.full(seg, 4), np.where(t % 8 < 4, 4, 3)]
        ring_ = [np.asarray(r) for r in ring_]
    a = np.linspace(0, TAU, seg + 1)
    P = np.array([[(np.cos(b) * (rx - (1 - q) * min(rx, rz) if q > 0 or rx == rz else rx - min(rx, rz)) , y, np.sin(b) * rz * q) for b in a] for q in rad])
    col = np.array([[cs[c] * (1 + 0.05 * np.sin(k * 2.3 + i * 0.7)) * rng.uniform(0.95, 1.05) for i, c in enumerate(r)] for k, r in enumerate(ring_)])
    p, c = cells(P, col, (0, 1, 0))
    p.nrm = np.tile([0.0, 1, 0], (p.count, 1))
    from isles_buildings import face_out
    at.add(face_out(p), "cloth", c)


if __name__ == "__main__":
    print(__doc__)
