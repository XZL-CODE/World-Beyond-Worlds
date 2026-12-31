"""The small things that tell who lives in a house: books, tea, lamps, pictures, toys, a cat. For the rooms of all six worlds.
Leaves are of cloth here: the kind "leaf" opens before a lens nearer than 3 m, which indoors is everywhere.

Every function is name(at, rng, ...): `at` is a frame (see At in isles_buildings.py) whose origin lies on the floor or table, or at the spot
on the wall (z = 0) or ceiling the thing hangs from; +z looks at whoever stands before it. `floor=True` where offered: it stands on the floor,
so one bumps into it. Trial pictures: python3 tools/bake/trifles.py [name ...]      then: tools/dev.sh pack try_t_name"""
import sys

import numpy as np

from common_props import surface
from isles_buildings import At, K, basket, beam, box, build, dapple, hang, pebble, tone
from isles_buildings import sheet as _sheet
from kit import C, TAU, V, Part, _ear_clip, curve, hexcol, icosphere, lathe, norm, rod, rot, smooth_normals, sphere, tube

PI = np.pi


class T:
    """colours of small things, linear. Reds stay earthy: vermilion belongs to the player"""
    ink, soot, white, cream, cobalt, night = map(hexcol, (0x201D1F, 0x3A3532, 0xE6E7E0, 0xEFE4CB, 0x34548A, 0x18264A))
    lacquer, madder, chilli, persimmon, corn, bun = map(hexcol, (0x5C2A22, 0x9A4438, 0x9C2C1E, 0xCF7430, 0xDDAA3E, 0xF2E8D4))
    herb, sage, jade, plum, pink, lilac = map(hexcol, (0x6B7C48, 0x93A072, 0x5F9079, 0x74445E, 0xE0A0A4, 0x9A8FB4))
    tea, glass, gold, steel, skin, sand = map(hexcol, (0x8A5226, 0x5F9C94, 0xE2BA62, 0xA9AEB0, 0xE8CDA8, 0xD8BE8A))
    books = [hexcol(h) for h in (0x2F4468, 0x3E5A72, 0xA8854A, 0x7D4238, 0x5E6B4A, 0x8E8A78, 0x4A3A44)]


# ---------------------------------------------------------------- frames, flat shapes, brush strokes


class Tilt(At):
    """a frame that leans: drawing in it is turned by a full rotation first"""

    def __init__(self, at, p=(0, 0, 0), x=0.0, y=0.0, z=0.0, size=1.0):
        self.base, self.o, self.size = at, V(*p), size
        self.r = rot((0, 1, 0), y) @ rot((1, 0, 0), x) @ rot((0, 0, 1), z)
        self.m, self.p, self.yaw = at.m, at.point(p), at.yaw + y

    def point(self, p):
        return self.base.point(self.o + self.r @ (V(*p) * self.size))

    def sub(self, p, yaw=0.0):
        return Tilt(self, p, y=yaw)

    def add(self, part, kind, color=C.stone, **k):
        if self.size != 1.0:
            part.scale(self.size)
        return self.base.add(part.turn(self.r).at(self.o), kind, color, **k)


def lying(at, p=(0, 0, 0), yaw=0.0):
    """a frame for things drawn upright that lie on their back: their y runs away from the viewer, their z up"""
    return Tilt(at, p, -PI / 2, yaw)


def sheet(P, toward, uv=None):
    """as in isles_buildings.py, but rows may run together in a point"""
    p = _sheet(P, toward, uv)
    bad = np.linalg.norm(p.nrm, axis=1) < 0.5
    if bad.any():
        t = p.pos[p.idx]
        n, m = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), 0 * p.pos
        for k in range(3):
            np.add.at(m, p.idx[:, k], n * np.sign((n * p.nrm[p.idx].sum(1)).sum(1) + 1e-18)[:, None])
        m = norm(m)
        w = p.nrm.sum(0) if np.linalg.norm(p.nrm.sum(0)) > 1e-6 else V(0, 1, 0)
        p.nrm[bad] = np.where(np.linalg.norm(m[bad], axis=1, keepdims=True) > 0.5, m[bad], norm(w))
    return p


def flat(pts):
    """a filled outline in the plane z = 0, seen from +z"""
    P = np.asarray(pts, float)
    a, b = P.T
    if (a * np.roll(b, -1) - np.roll(a, -1) * b).sum() < 0:
        P = P[::-1]
    return Part(np.column_stack([P, 0 * P[:, 0]]), np.tile([0, 0, 1.0], (len(P), 1)), P, _ear_clip([P]))


def disc(r, n=12, x=0.0, y=0.0, squash=1.0, turn=0.0):
    a = turn + np.arange(n) * TAU / n
    P = np.stack([x + np.cos(a) * r, y + np.sin(a) * r * squash], 1)
    return Part(np.column_stack([P, 0 * a]), np.tile([0, 0, 1.0], (n, 1)), P, [(0, i, i + 1) for i in range(1, n - 1)])


def stroke(pts, w, fade="ink", per=0):
    """a brush stroke in the plane z = 0. fade: 'ink' swells and thins, 'tip' ends in a point, 'even'"""
    P = np.asarray(pts, float)
    if per:
        P = curve(np.column_stack([P, 0 * P[:, 0]]), per)[:, :2]
    t = np.linspace(0, 1, len(P))
    d = np.gradient(P, axis=0)
    d = d / np.maximum(np.hypot(*d.T), 1e-9)[:, None]
    k = {"even": 1 + 0 * t, "ink": 0.55 + 0.45 * np.sin(PI * np.clip(t * 1.15, 0, 1)), "tip": 1.02 - t}[fade]
    s = np.stack([-d[:, 1], d[:, 0]], 1) * (w / 2 * k)[:, None]
    z = np.zeros((len(P), 1))
    p = sheet([np.hstack([P - s, z]), np.hstack([P + s, z])], (0, 0, 1))
    p.nrm = np.tile([0, 0, 1.0], (p.count, 1))
    return p


def circle(r, w, n=24, x=0.0, y=0.0):
    a = np.linspace(0, TAU, n + 1)
    return stroke(np.stack([x + np.cos(a) * r, y + np.sin(a) * r], 1), w, "even")


def group(parts):
    out = Part()
    for p in parts:
        out.merge(p)
    return out


def clip(p, x0, y0, x1, y1):
    """what of a flat part lies within a rectangle"""
    q = p.pos
    if q[:, 0].min() >= x0 and q[:, 0].max() <= x1 and q[:, 1].min() >= y0 and q[:, 1].max() <= y1:
        return p, None
    out, tri, src = [], [], []
    for t in p.idx:
        poly = [(q[i], np.eye(3)[k]) for k, i in enumerate(t)]
        for ax, lim, s in ((0, x0, 1), (0, x1, -1), (1, y0, 1), (1, y1, -1)):
            new = []
            for (a, wa), (b, wb) in zip(poly, poly[1:] + poly[:1]):
                da, db = (a[ax] - lim) * s, (b[ax] - lim) * s
                if da >= 0:
                    new.append((a, wa))
                if da * db < 0:
                    k = da / (da - db)
                    new.append((a + (b - a) * k, wa + (wb - wa) * k))
            poly = new
            if not poly:
                break
        n = len(out)
        out += [a for a, _ in poly]
        src += [(t, w) for _, w in poly]
        tri += [(n, n + i, n + i + 1) for i in range(1, len(poly) - 1)]
    if not tri:
        return Part(), []
    out = np.array(out)
    return Part(out, np.tile([0, 0, 1.0], (len(out), 1)), out[:, :2], tri), src


class Page:
    """a sheet w by h standing on its lower edge, painted with flat shapes that lie on each other. warp: z of the paper at (x, y)"""

    def __init__(self, at, w, h, z=0.001, warp=None, kind="paper", lift=0.001, glow=0.0):
        self.at, self.w, self.h, self.z, self.warp, self.kind, self.lift, self.glow = at, w, h, z, warp, kind, lift, glow

    def add(self, part, color, kind=None, glow=None):
        """part or parts, on top of all that is there. color: one, or one per point"""
        part = group(part) if isinstance(part, list) else part
        p, src = clip(part, -self.w / 2, 0, self.w / 2, self.h)
        if p.count == 0:
            return
        color = np.asarray(color, float)
        if color.ndim == 2 and src is not None:
            color = np.array([color[t].T @ w for t, w in src])
        p = p.clone()
        p.pos[:, 2] += self.z + (self.warp(p.pos[:, 0], p.pos[:, 1]) if self.warp else 0)
        self.at.add(p, kind or self.kind, color, glow=self.glow if glow is None else glow)
        self.z += self.lift

    def wash(self, top, low, a, b=None, ease=1.0):
        """from a line of points down to a height: colour a at the line, running out into b"""
        P = np.asarray(top, float)
        t = np.linspace(0, 1, 2 if b is None else 4)
        g = np.stack([np.column_stack([P[:, 0], P[:, 1] + (low - P[:, 1]) * k, 0 * P[:, 0]]) for k in t])
        b = a if b is None else b
        self.add(sheet(g, (0, 0, 1)), np.repeat(np.array([np.asarray(a) + (np.asarray(b) - np.asarray(a)) * k**ease for k in t]), len(P), 0))


SIGNS = {  # real characters, in strokes on a unit square
    "山": [[(.5, .95), (.5, .12)], [(.1, .6), (.1, .1), (.9, .1)], [(.9, .62), (.9, .06)]],
    "水": [[(.5, .97), (.5, .04), (.36, .14)], [(.1, .68), (.38, .68), (.1, .18)], [(.88, .8), (.56, .52)], [(.54, .56), (.94, .1)]],
    "米": [[(.22, .9), (.36, .68)], [(.8, .92), (.64, .68)], [(.06, .55), (.94, .55)], [(.5, .98), (.5, .02)], [(.46, .52), (.08, .1)], [(.54, .52), (.94, .1)]],
    "木": [[(.08, .68), (.92, .68)], [(.5, .97), (.5, .02)], [(.47, .66), (.06, .16)], [(.53, .66), (.95, .16)]],
    "日": [[(.24, .92), (.24, .05)], [(.24, .9), (.76, .9), (.76, .05)], [(.24, .5), (.76, .5)], [(.24, .1), (.76, .1)]],
    "月": [[(.3, .94), (.3, .4), (.12, .04)], [(.3, .92), (.76, .92), (.76, .06), (.6, .14)], [(.3, .66), (.76, .66)], [(.3, .4), (.76, .4)]],
    "大": [[(.08, .62), (.92, .62)], [(.5, .96), (.46, .56), (.08, .04)], [(.5, .6), (.94, .04)]],
    "中": [[(.5, .98), (.5, .02)], [(.14, .74), (.14, .34)], [(.14, .72), (.86, .72), (.86, .34)], [(.14, .38), (.86, .38)]],
    "十": [[(.08, .52), (.92, .52)], [(.5, .96), (.5, .04)]],
    "二": [[(.2, .72), (.8, .72)], [(.08, .2), (.92, .2)]],
    "三": [[(.16, .84), (.84, .84)], [(.22, .5), (.78, .5)], [(.06, .12), (.94, .12)]],
    "火": [[(.2, .72), (.3, .5)], [(.84, .8), (.68, .5)], [(.5, .95), (.45, .5), (.1, .05)], [(.5, .5), (.92, .05)]],
    "人": [[(.5, .95), (.42, .5), (.08, .05)], [(.47, .62), (.94, .05)]],
    "川": [[(.18, .9), (.16, .4), (.06, .08)], [(.5, .84), (.5, .16)], [(.84, .94), (.84, .04)]],
    "茶": [[(.08, .84), (.92, .84)], [(.33, .97), (.33, .74)], [(.67, .97), (.67, .74)], [(.5, .74), (.06, .42)], [(.5, .74), (.94, .42)], [(.24, .4), (.76, .4)], [(.5, .56), (.5, .0)],
          [(.4, .28), (.18, .08)], [(.6, .28), (.82, .08)]],
    "酒": [[(.06, .9), (.2, .78)], [(.02, .62), (.16, .52)], [(.04, .06), (.22, .38)], [(.3, .9), (.97, .9)], [(.37, .66), (.37, .02)], [(.37, .66), (.9, .66), (.9, .02)], [(.37, .08), (.9, .08)],
          [(.54, .9), (.54, .55), (.46, .42)], [(.74, .9), (.74, .44), (.88, .44)], [(.44, .26), (.84, .26)]],
    "春": [[(.2, .9), (.8, .9)], [(.24, .77), (.76, .77)], [(.06, .63), (.94, .63)], [(.52, .98), (.44, .62), (.05, .32)], [(.56, .63), (.95, .34)], [(.32, .42), (.32, .0)],
          [(.32, .42), (.7, .42), (.7, .0)], [(.32, .22), (.7, .22)], [(.32, .03), (.7, .03)]],
}


def sign(s, x, y, size, w=0.11):
    """one character with its middle at (x, y)"""
    return group([stroke((np.array(p) - 0.5) * size + (x, y), size * w) for p in SIGNS[s]])


def scribble(rng, x, y, s):
    """handwriting too small to read: a few short strokes"""
    out = []
    for k in range(rng.integers(2, 4)):
        yy, l = y + s * (0.34 - 0.32 * k + rng.uniform(-0.06, 0.06)), s * rng.uniform(0.28, 0.46)
        out.append(stroke([(x - l, yy - s * 0.05), (x + l, yy + s * 0.05)], s * 0.15))
    out.append(stroke([(x + s * rng.uniform(-0.2, 0.2), y + s * 0.45), (x + s * rng.uniform(-0.3, 0.3), y - s * 0.45)], s * 0.15))
    return out


def lines_of(rng, x0, y0, x1, y1, s=0.013, full=0.8):
    """columns of handwriting, the first on the right"""
    out = []
    for x in np.arange(x1 - s / 2, x0, -s * 1.55):
        end = y0 if rng.uniform() < full else y0 + (y1 - y0) * rng.uniform(0.2, 0.6)
        for y in np.arange(y1 - s / 2, end, -s * 1.2):
            out += scribble(rng, x, y, s)
    return out


def loft(rings, out=None):
    """a skin over closed rings of points, all with the same number. out: middle to look away from"""
    P = np.asarray(rings, float)
    P = np.concatenate([P, P[:, :1]], 1)
    mid = P[:, :-1].mean((0, 1)) if out is None else V(*out)
    return smooth_normals(sheet(P, lambda p: p - mid))


def cord(at, pts, r=0.004, color=C.cord, seg=4):
    at.add(tube(pts, r, seg, caps=False), "rope", color)


def tassel(at, p, l=0.09, color=T.madder, r=0.011):
    at.add(lathe([(0, -l), (r * 1.25, -l), (r * 0.9, -l * 0.35), (r * 0.5, -l * 0.27), (r * 0.9, -l * 0.18), (r * 0.6, -0.004), (0, 0)], 6, 1).at(p), "rope", color)


def flame(at, p, s=1.0, light=0.0, reach=3.5):
    """a small fire, 4 cm tall"""
    q = lathe([(0, 0), (0.0055, 0.006), (0.0075, 0.014), (0.0045, 0.028), (0, 0.044)], 6, 3).scale(s)
    k = np.clip(q.pos[:, 1:2] / (0.044 * s), 0, 1)
    at.add(q.at(p), "glow", V(1.0, 0.72, 0.32) * (1 - k) + V(1.0, 0.42, 0.10) * k, glow=1.0, phase=0.4)
    if light:
        at.lamp("lamp", V(*p) + V(0, 0.05, 0), energy=light, reach=reach)


# ---------------------------------------------------------------- books, paper, ink


def book(at, rng, w=0.17, d=0.24, t=0.03, color=None):
    """one thread-bound book lying down, its back to the left. 80 triangles"""
    color = tone(rng, T.books[rng.integers(len(T.books))] if color is None else color)
    at.add(box(w - 0.008, t, d - 0.008, skip="-y+y").shift_uv(rng.uniform(0, 3), 0).move(0.002, t / 2, 0), "paper", tone(rng, K.paper * 0.85))
    at.add(box(w, 0.004, d).move(0, 0.002, 0), "cloth", color)
    at.add(box(w, 0.004, d, skip="-y").move(0, t - 0.002, 0), "cloth", color)
    top = lying(at, (0, t, 0))
    top.add(box(0.034, d * 0.6, 0.002, skip="-z").move(w / 2 - 0.032, d * 0.14, 0), "paper", K.paper)
    top.add(group([sign(s, w / 2 - 0.032, d * (0.36 - 0.11 * i), 0.022) for i, s in enumerate(rng.choice(list("山水月木大中"), 2, False))]).move(0, 0, 0.002), "paper", T.ink)
    top.add(group([stroke([(-w / 2, y), (-w / 2 + 0.018, y)], 0.0035, "even") for y in np.linspace(-0.4, 0.4, 4) * d] + [stroke([(-w / 2 + 0.018, -d / 2), (-w / 2 + 0.018, d / 2)], 0.0035, "even")]).move(0, 0, 0.001), "paper", K.paper)
    return t


def books(at, rng, n=5, w=0.17, d=0.24, colors=None, floor=False):
    """a pile of thread-bound books, none quite above the other. 70 triangles each, about 3 cm each"""
    y = 0.0
    for i in range(n):
        k = 1 - 0.05 * i * rng.uniform(0, 1)
        y += book(at.sub((rng.uniform(-0.014, 0.014), y, rng.uniform(-0.014, 0.014)), rng.uniform(-0.2, 0.2) + (0.5 if rng.uniform() < 0.15 else 0)), rng, w * k, d * k, rng.uniform(0.02, 0.045),
                  None if colors is None else colors[i % len(colors)])
    if floor and y > 0.12:
        at.solid((0, y / 2, 0), (w, y, d))
    return y


def book_row(at, rng, w=0.6, h=0.25, d=0.17, colors=None):
    """books in cloth cases standing on a shelf, w long, one leaning, one lying on the others. 45 triangles each"""
    colors = T.books if colors is None else colors
    x = -w / 2
    while x < w / 2 - 0.05:
        t, hh = rng.uniform(0.032, 0.062), h * rng.uniform(0.86, 1.0)
        lean = rng.uniform(0, 0.03) if x + 2 * t < w / 2 - 0.05 else 0.1
        b = Tilt(at, (x + t, 0, rng.uniform(-0.012, 0.0)), z=lean).sub((-t / 2, 0, 0))
        c = tone(rng, colors[rng.integers(len(colors))], 0.2)
        for k in (-1, 1):
            b.add(box(0.004, hh, d).move(k * (t / 2 - 0.002), hh / 2, 0), "cloth", c)
        b.add(box(t, hh, 0.004, skip="-z").move(0, hh / 2, d / 2), "cloth", c)
        b.add(box(t - 0.008, hh - 0.012, d - 0.01, skip="-y+z-x+x").move(0, hh / 2, 0), "paper", K.paper * 0.85)
        b.add(sheet([[(-t * 0.32, hh * 0.45, 0), (t * 0.32, hh * 0.45, 0)], [(-t * 0.32, hh * 0.88, 0), (t * 0.32, hh * 0.88, 0)]], (0, 0, 1)).move(0, 0, d / 2 + 0.003), "paper", K.paper)
        b.add(group([scribble(rng, 0, hh * (0.8 - 0.11 * i), t * 0.42)[k] for i in range(3) for k in range(3)]).move(0, 0, d / 2 + 0.0037), "paper", T.ink)
        x += t + 0.003 + lean * 0.05


def open_book(at, rng, w=0.19, d=0.25, picture="star"):
    """an open book, a page of writing and a page with a picture. picture: star, fish, leaf, or None. 590-710 triangles"""
    rise = lambda x: 0.006 + 0.022 * np.sin(np.clip(np.abs(x) / w, 0, 1) ** 0.6 * PI) * (1 - np.abs(x) / w * 0.4)
    at.add(box(2 * w + 0.014, 0.005, d + 0.012, skip="-y").move(0, 0.0025, 0), "cloth", tone(rng, T.books[rng.integers(4)]))
    x = np.concatenate([-w * np.linspace(1, 0, 7) ** 1.4, w * np.linspace(0, 1, 7)[1:] ** 1.4])
    f = lying(at)
    f.add(sheet([[(a, b, rise(a)) for a in x] for b in (-d / 2, d / 2)], (0, 0, 1)), "paper", np.tile(K.paper * (0.72 + 0.28 * np.clip(np.abs(x) / 0.03, 0, 1))[:, None], (2, 1)))
    f.add(sheet([[(a, -d / 2, 0.005) for a in x], [(a, -d / 2, rise(a)) for a in x]], (0, -1, 0)), "paper", K.paper * 0.7)
    for k in (-1, 1):
        f.add(sheet([[(k * w, b, 0.004) for b in (-d / 2, d / 2)], [(k * w, b, rise(w)) for b in (-d / 2, d / 2)]], (k, 0, 0)), "paper", K.paper * 0.7)
    s, c = 0.0135, w / 2
    pg = Page(f.sub((0, -d / 2, 0)), 2 * w, d, warp=lambda a, b: rise(a))
    pg.add(lines_of(rng, 0.025, 0.03, w - 0.018, d - 0.025, s, 0.7), T.ink)
    if picture is None:
        pg.add(lines_of(rng, 0.02 - w, 0.03, -0.022, d - 0.025, s, 0.9), T.ink)
    elif picture == "star":
        q = [(-c + a * w, b * d) for a, b in ((-0.34, 0.8), (-0.2, 0.72), (-0.1, 0.62), (0.02, 0.55), (0.0, 0.36), (0.26, 0.32), (0.3, 0.52))]
        pg.add([stroke([a, b], 0.0022, "even") for a, b in zip(q, q[1:] + [q[3]])] + [circle(0.075, 0.002, 20, -c, d * 0.54)], T.cobalt)
        pg.add([disc(0.0062, 6, *a) for a in q], T.madder)
    elif picture == "fish":
        pg.add([flat([(-c + a * w, d * b) for a, b in ((-0.36, 0.5), (-0.2, 0.6), (0.05, 0.62), (0.22, 0.53), (0.38, 0.64), (0.34, 0.5), (0.38, 0.37), (0.22, 0.47), (0.02, 0.38), (-0.2, 0.41))])], T.cobalt)
        pg.add([disc(0.006, 6, -c - 0.24 * w, d * 0.53)] + [stroke([(-c + a * w, d * 0.42), (-c + (a + 0.03) * w, d * 0.5), (-c + a * w, d * 0.58)], 0.003) for a in (-0.12, -0.02, 0.08)], K.paper)
    else:
        pg.add([stroke([(-c, 0.03), (-c + 0.01, d * 0.5), (-c, d * 0.86)], 0.004)] + [flat([(-c, d * b), (-c + k * w * 0.18, d * (b + 0.1)), (-c + k * w * 0.36, d * (b + 0.12)), (-c + k * w * 0.2, d * (b + 0.02))])
                for b in (0.2, 0.42, 0.62) for k in (-1, 1)], T.herb)


def papers(at, rng, n=4, spread=0.12, weight=True):
    """loose leaves with handwriting, corners curling, a pebble on top so they stay. 240-400 triangles each"""
    for i in range(n):
        w, d = rng.uniform(0.17, 0.2), rng.uniform(0.24, 0.29)
        a, r = rng.uniform(0, TAU), spread * np.sqrt(i / max(n, 1))
        f = lying(at, (np.sin(a) * r, 0.001 + 0.003 * i, np.cos(a) * r * 0.6), rng.uniform(-0.5, 0.5))
        k, q = rng.uniform(0.4, 1.3), rng.choice([-1, 1])
        up = lambda x, y: 0.05 * k * np.clip((q * x / w + y / d - 0.35), 0, 1) ** 2
        g = np.stack(np.meshgrid(np.linspace(-w / 2, w / 2, 5), np.linspace(0, d, 5)), -1)
        f = f.sub((0, -d / 2, 0))
        f.add(sheet(np.dstack([g, up(g[..., 0], g[..., 1])]), (0, 0, 1)), "paper", tone(rng, K.paper, 0.06))
        pg = Page(f, w, d, 0.0007, up)
        if i == n - 1 or rng.uniform() < 0.6:
            pg.add(lines_of(rng, 0.025 - w / 2, 0.03, w / 2 - 0.02, d - 0.03, 0.0165, 0.6), T.ink)
        else:
            pg.add([sign(rng.choice(list("山水月春人")), 0, d * 0.55, w * 0.62, 0.1)], T.ink)
            pg.add([box(0.02, 0.02, 0, skip="-z").move(w * 0.3, 0.045, 0)], T.madder)
    if weight:
        at.add(pebble(0.026, rng.integers(1 << 30), (1.2, 0.6, 1)).move(rng.uniform(-0.04, 0.04), 0.012 + 0.003 * n, 0.05), "stone", K.foot)


def scroll(at, a, b, r=0.02, color=K.paper, tie=T.madder, knob=K.timber):
    """a rolled scroll from a to b, tied with a ribbon. 80 triangles"""
    a, b = V(*a), V(*b)
    at.add(tube([a, b], r, 9), "paper", color)
    d = norm(b - a)
    at.add(tube([a - d * 0.02, b + d * 0.02], r * 0.5, 6), "wood", knob)
    m = a + (b - a) * 0.72
    at.add(tube([m - d * 0.008, m + d * 0.008], r * 1.07, 9, caps=False), "cloth", tie)


def scroll_jar(at, rng, n=7, r=0.12, h=0.34, color=T.white, band=T.cobalt, floor=True):
    """rolled scrolls standing in a tall glazed jar, 0.7 m over all. 850 triangles"""
    p = lathe([(0, 0), (r * 0.8, 0), (r * 0.98, h * 0.12), (r, h * 0.5), (r * 0.9, h * 0.82), (r * 1.02, h * 0.98), (r * 0.98, h), (r * 0.86, h * 0.97), (r * 0.8, h * 0.8), (0, h * 0.78)], 16, 0.9)
    y = p.pos[:, 1] / h
    k = ((np.abs(y - 0.98) < 0.03) | (np.abs(y - 0.12) < 0.02)) & (np.hypot(p.pos[:, 0], p.pos[:, 2]) > r * 0.88)
    col = np.where(k[:, None], band, color)
    col[(y < 0.81) & (np.hypot(p.pos[:, 0], p.pos[:, 2]) < r * 0.82) & (y > 0.5)] = color * 0.2
    at.add(p, "paint", col)
    for i in range(3):  # a landscape in blue once round the belly
        a0 = i * TAU / 3 + 0.3
        a = a0 + np.linspace(-0.9, 0.9, 9)
        top = h * (0.3 + 0.28 * np.array([0, 0.25, 0.4, 0.75, 1, 0.6, 0.7, 0.3, 0]))
        q = lambda a, y: np.stack([np.sin(a) * r * 1.008, y, np.cos(a) * r * 1.008], -1)
        at.add(sheet([q(a, 0 * a + h * 0.3), q(a, top)], lambda p: p * [1, 0, 1]), "paint", np.vstack([np.tile(color * 0.9 + band * 0.1, (9, 1)), np.tile(band, (9, 1))]))
    for i in range(n):
        a = i * 2.4 + rng.uniform(-0.3, 0.3)
        q = r * 0.62 * np.sqrt((i + 0.4) / n)
        o = V(np.sin(a), 0, np.cos(a))
        scroll(at, o * q * 0.6 + V(0, 0.06, 0), o * q * rng.uniform(1.3, 1.9) + V(0, h + rng.uniform(0.1, 0.34), 0), rng.uniform(0.017, 0.026), tone(rng, [K.paper, K.paper, K.sky, K.ochre * 1.2][i % 4], 0.12), [T.madder, T.cobalt, K.ochre][i % 3])
    if floor:
        at.post((0, 0, 0), r, 0.6)


def brush(at, a, b, r=0.005, hair=T.ink, stem=K.bamboo, loop=False):
    """a writing brush, its tip at a, its end at b. 60 triangles"""
    a, b = V(*a), V(*b)
    l = np.linalg.norm(b - a)
    d = (b - a) / l
    at.add(tube([a, a + d * 0.012, a + d * 0.03, a + d * 0.042], [0.0006, r * 1.1, r * 1.35, r * 0.95], 6, caps=False), "rope", hair)
    at.add(tube([a + d * 0.04, b], r, 6), "wood", stem)
    if loop:
        cord(at, [b, b + V(0, 0.02, 0)], 0.0012, T.madder, 3)


def ink_stone(at, rng, stone=T.soot, color=K.paper):
    """an ink stone with its pool, the stick, two brushes on a little mountain of porcelain, a water drop pot. 0.4 m wide, 470 triangles"""
    at.add(box(0.13, 0.024, 0.18, 0.013).move(-0.07, 0.012, 0), "stone", stone * 0.9)
    f = lying(at, (-0.07, 0.0245, 0))
    f.add(disc(0.05, 16, 0, -0.018), "stone", stone * 1.7)
    f.add(disc(0.034, 12, 0, 0.058, 0.55).move(0, 0, 0.0008), "paint", T.ink * 0.5)
    at.add(box(0.02, 0.013, 0.085).rot_y(0.5).move(-0.045, 0.034, 0.035), "paint", T.ink, wear=0.4)
    at.add(box(0.0205, 0.0135, 0.02).move(0, 0, 0.016).rot_y(0.5).move(-0.045, 0.034, 0.035), "paint", T.gold)
    q = V(0.11, 0, 0.0)
    for x, h in ((-0.034, 0.03), (0, 0.045), (0.034, 0.028)):
        at.add(lathe([(0.024, 0), (0.017, h * 0.5), (0.005, h), (0, h)], 7, 2).scale(1, 1, 0.6).rot_y(0.2).at(q + V(x, 0, -x * 0.2)), "paint", T.white if x else T.cobalt * 1.4)
    for x, r in ((-0.017, 0.006), (0.018, 0.0045)):
        brush(at, q + V(x - 0.004, 0.03, -0.085), q + V(x + 0.004, 0.018, 0.13), r, stem=tone(rng, [K.bamboo, T.lacquer][x > 0]))
    at.add(lathe([(0, 0), (0.02, 0), (0.028, 0.014), (0.018, 0.028), (0.007, 0.03), (0.007, 0.036), (0, 0.036)], 9, 1).move(0.03, 0, -0.07), "paint", C.celadon)


def brush_rack(at, rng, n=5, w=0.28, h=0.3, color=T.lacquer):
    """brushes hanging in a row from a little gate of wood, the biggest in the middle. 460 triangles"""
    for k in (-1, 1):
        at.add(box(0.016, 0.018, 0.1).move(k * w / 2, 0.009, 0), "wood", color)
        at.add(beam([(k * w / 2, 0.015, 0), (k * w / 2, h, 0)], 0.013, 0.013, (0, 0, 1)), "wood", color)
    x = np.linspace(-1, 1, 9)
    at.add(beam(np.stack([x * (w / 2 + 0.035), h + 0.018 * np.abs(x) ** 4, 0 * x], 1), 0.016, 0.014), "wood", color)
    at.add(beam([(-w / 2, 0.05, 0), (w / 2, 0.05, 0)], 0.01, 0.012), "wood", color)
    for i in range(n):
        x = -w / 2 + w * (i + 0.5) / n
        l = (0.21 - 0.02 * abs(i - (n - 1) / 2)) * rng.uniform(0.92, 1.03)
        brush(at, (x + rng.uniform(-0.004, 0.004), h - 0.025 - l, 0.0), (x, h - 0.025, 0), 0.0045 + 0.0035 * rng.uniform(), T.ink if rng.uniform() < 0.6 else K.straw, tone(rng, [K.bamboo, T.madder, T.jade, T.soot][i % 4]), True)


def brush_pot(at, rng, n=6, color=T.white, r=0.045, h=0.12):
    """a pot full of brushes, tips up. 530 triangles"""
    at.add(lathe([(0, 0), (r * 0.9, 0), (r, h), (r * 0.88, h), (r * 0.8, h * 0.8), (0, h * 0.75)], 12, 0.6), "paint", color)
    at.add(lathe([(r * 0.965, h * 0.62), (r * 1.01, h * 0.63), (r * 1.015, h * 0.72), (r * 0.98, h * 0.73)], 12), "paint", T.cobalt)
    for i in range(n):
        a = i * 2.4 + 0.4
        o = V(np.sin(a), 0, np.cos(a)) * r
        l = rng.uniform(0.08, 0.13)
        brush(at, o * (1.0 + l * 6) + V(0, h + l, 0), o * 0.2 + V(0, h * 0.7, 0), rng.uniform(0.004, 0.0075), T.ink if i % 3 else K.straw, tone(rng, [K.bamboo, T.madder, T.jade][i % 3]))


def ink_sticks(at, rng, w=0.4, rows=3, n=9):
    """a stepped wooden rack where black ink sticks dry, some already gilded. 0.4 x 0.3 m, 35 triangles a stick"""
    for k in (-1, 1):
        at.add(beam([(k * w / 2, 0.0, 0.07), (k * w / 2, 0.09 * rows + 0.03, -0.08)], 0.016, 0.02, (0, 0, 1)), "wood", K.timber)
        at.add(beam([(k * w / 2, 0.0, -0.1), (k * w / 2, 0.09 * rows + 0.03, -0.08)], 0.014, 0.014, (0, 0, 1)), "wood", K.timber)
    for j in range(rows):
        y, z = 0.02 + 0.09 * j, 0.085 - 0.05 * j
        at.add(box(w + 0.03, 0.012, 0.05).move(0, y, z), "wood", tone(rng, K.pale))
        at.add(box(w, 0.012, 0.008).move(0, y + 0.05, z - 0.03), "wood", tone(rng, K.timber))
        for i in range(n):
            if rng.uniform() < 0.1:
                continue
            x, h = (i - (n - 1) / 2) * (w - 0.05) / (n - 1), rng.uniform(0.068, 0.08)
            f = Tilt(at, (x, y + 0.006, z + 0.004), -0.32, 0, rng.uniform(-0.05, 0.05))
            f.add(box(0.022, h, 0.011, skip="-y").move(0, h / 2, 0), "paint", T.ink * 0.8, wear=0.5)
            if (i + j) % 3:
                f.add(group(scribble(rng, 0, h * 0.68, 0.014) + scribble(rng, 0, h * 0.44, 0.014)).move(0, 0, 0.0064), "paint", T.gold)


# ---------------------------------------------------------------- kitchen and table


def cup(at, r=0.03, h=0.042, color=C.celadon, fill=None, seg=10):
    """a small bowl or cup, with something in it if `fill` is a colour. 110 triangles"""
    at.add(lathe([(r * 0.5, 0), (r * 0.52, h * 0.12), (r * 0.86, h * 0.45), (r, h), (r * 0.92, h), (r * 0.75, h * 0.45), (0, h * 0.25)], seg, 0.9), "paint", color)
    if fill is not None:
        at.add(disc(r * 0.88, seg).rot_x(-PI / 2).move(0, h * 0.8, 0), "paint", fill)


def teapot(at, r=0.062, color=C.celadon, trim=K.bamboo):
    """a round pot with a spout to the right and a cane handle over the lid. 410 triangles"""
    at.add(lathe([(r * 0.6, 0), (r * 0.65, r * 0.08), (r, r * 0.65), (r * 0.94, r * 1.05), (r * 0.5, r * 1.42), (r * 0.46, r * 1.5), (r * 0.2, r * 1.62), (0, r * 1.64)], 14, 1.1), "paint", color)
    at.add(sphere(r * 0.13, 6, 4).move(0, r * 1.72, 0), "paint", color * 0.8)
    at.add(tube(curve([(r * 0.8, r * 0.55, 0), (r * 1.3, r * 0.75, 0), (r * 1.5, r * 1.15, 0), (r * 1.75, r * 1.35, 0)], 2), [r * 0.26, r * 0.22, r * 0.17, r * 0.14, r * 0.12, r * 0.11, r * 0.12], 7), "paint", color)
    at.add(tube([(np.cos(a) * r * 0.78, r * 1.15 + np.sin(a) * r * 1.1, 0) for a in np.linspace(0.1, PI - 0.1, 9)], r * 0.07, 5), "wood", trim)


def tray(at, w=0.4, d=0.27, color=T.lacquer, h=0.022):
    at.add(box(w, 0.008, d).move(0, 0.005, 0), "wood", color)
    for k in (-1, 1):
        at.add(box(w + 0.014, h, 0.011).move(0, h / 2, k * d / 2), "wood", color * 0.9)
        at.add(box(0.011, h, d).move(k * w / 2, h / 2, 0), "wood", color * 0.9)


def tea_set(at, rng, cups=4, color=C.celadon, wood=T.lacquer):
    """a pot, cups with tea in them and a little caddy on a tray, 0.42 x 0.28 m. 60 triangles"""
    tray(at, color=wood)
    teapot(at.sub((-0.08, 0.009, -0.03), rng.uniform(-0.5, 0.3)), color=color)
    for i in range(cups):
        cup(at.sub((0.02 + 0.075 * (i % 2) + 0.05 * (i // 2) + rng.uniform(-0.01, 0.01), 0.009, 0.065 - 0.075 * (i // 2) + rng.uniform(-0.01, 0.01))), color=tone(rng, color, 0.06), fill=T.tea if i else None)
    at.add(lathe([(0, 0), (0.024, 0), (0.026, 0.05), (0.02, 0.058), (0.02, 0.072), (0, 0.074)], 10, 0.6).move(-0.155, 0.009, 0.08), "paint", T.madder)


def bowls(at, rng, n=5, r=0.07, color=T.white, band=T.cobalt, sticks=True):
    """a stack of rice bowls with a blue band, chopsticks beside them. 110 triangles each"""
    y = 0.0
    for i in range(n):
        q = r * rng.uniform(0.96, 1.02)
        h = q * 0.8
        p = lathe([(q * 0.45, 0), (q * 0.48, h * 0.12), (q * 0.8, h * 0.45), (q * 0.96, h * 0.82), (q, h), (q * 0.93, h)] + ([(q * 0.7, h * 0.45), (0, h * 0.25)] if i == n - 1 else []), 14, 0.9)
        k = np.abs(p.pos[:, 1] / h - 0.82) < 0.03
        at.add(p.move(rng.uniform(-0.003, 0.003), y, rng.uniform(-0.003, 0.003)), "paint", np.where(k[:, None], band, tone(rng, color, 0.05)))
        y += h * 0.36
    if sticks:
        for i in range(4):
            at.add(rod((r * 1.25 + 0.011 * i, 0.004, -0.11), (r * 1.2 + 0.013 * i + rng.uniform(-0.006, 0.006), 0.004, 0.11), 0.002, 4, 0.0035), "wood", T.lacquer if i < 2 else K.bamboo)


def _wok(f, r, color):
    f.add(lathe([(0, -r * 0.42), (r * 0.45, -r * 0.36), (r * 0.8, -r * 0.18), (r, 0), (r * 0.96, 0.004), (r * 0.7, -r * 0.2), (0, -r * 0.36)], 18, 1.2).rot_x(-PI / 2), "metal", color, wear=0.75)
    for k in (-1, 1):
        f.add(tube([V(np.cos(a) * 0.042, k * (r - 0.008 + np.sin(a) * 0.045), 0.0) for a in np.linspace(0, PI, 6)], 0.006, 5), "metal", K.iron, wear=0.6)


def pans(at, rng, w=1.0, what=("wok", "ladle", "sieve", "pan", "knife", "turner"), wood=K.timber):
    """kitchen things on iron hooks under a board; the origin is the middle of the board, on the wall. Hangs 0.5 m down. 900 triangles.
    what: wok, pan, ladle, sieve, turner, knife, in this order from the left"""
    at.add(box(w, 0.055, 0.022).move(0, 0, 0.011), "wood", wood)
    wide = {"wok": 0.4, "pan": 0.28, "sieve": 0.24, "ladle": 0.13, "turner": 0.12, "knife": 0.12}
    x = -sum(wide[q] for q in what) / 2
    s = (w - 0.03) / max(-2 * x, w - 0.03)
    for q in what:
        x += wide[q] / 2
        at.add(tube([(x * s, 0.005, 0.02), (x * s, 0.0, 0.05), (x * s, -0.03, 0.056), (x * s, -0.036, 0.075), (x * s, -0.018, 0.082)], 0.0035, 4), "metal", K.iron, wear=0.6)
        f = Tilt(at, (x * s, -0.032, 0.062), 0.03, 0, rng.uniform(-0.05, 0.05))
        x += wide[q] / 2
        if q == "wok":
            _wok(f.sub((0, -0.215, 0.0)), 0.18, K.iron * 1.6)
        elif q == "pan":
            f.add(lathe([(0, -0.035), (0.095, -0.032), (0.12, 0), (0.114, 0), (0, -0.026)], 16, 0.5).rot_x(-PI / 2).move(0, -0.33, 0), "metal", hexcol(0xC07A4A), wear=0.3)
            f.add(beam([(0, 0.01, 0), (0, -0.12, 0.004), (0, -0.23, 0.01)], 0.02, 0.008, (0, 0, 1)), "metal", K.iron, wear=0.6)
        elif q == "ladle":
            f.add(rod((0, 0.012, 0), (0, -0.27, 0.004), 0.005, 5), "wood", K.bamboo)
            f.add(lathe([(0, -0.034), (0.028, -0.026), (0.04, 0), (0.035, 0), (0, -0.028)], 10, 1).rot_x(-0.9).move(0, -0.29, 0.02), "metal", K.brass, wear=0.4)
        elif q == "sieve":
            f.add(rod((0, 0.012, 0), (0, -0.2, 0), 0.008, 5), "wood", K.bamboo)
            f.add(lathe([(0, -0.03), (0.06, -0.02), (0.088, 0)], 14, 2).rot_x(-PI / 2).move(0, -0.285, 0), "rope", K.straw)
            f.add(circle(0.088, 0.012, 14, 0, -0.285).move(0, 0, 0.003), "wood", K.bamboo * 0.8)
            f.add(group([stroke([(-l, y), (l, y)], 0.004, "even") for y, l in ((-0.04, 0.07), (0, 0.082), (0.04, 0.07))] + [stroke([(y, -l), (y, l)], 0.004, "even") for y, l in ((-0.04, 0.07), (0, 0.082), (0.04, 0.07))]).move(0, -0.285, 0.0255), "rope", K.thatch)
        elif q == "turner":
            f.add(rod((0, 0.012, 0), (0, -0.24, 0), 0.007, 5), "wood", K.pale)
            f.add(flat([(-0.014, -0.23), (0.014, -0.23), (0.038, -0.32), (0.034, -0.335), (-0.034, -0.335), (-0.038, -0.32)]).move(0, 0, 0.006), "metal", K.iron * 2.5, wear=0.6)
        else:
            f.add(rod((0, 0.012, 0), (0, -0.1, 0), 0.011, 6), "wood", T.lacquer)
            f.add(flat([(-0.042, -0.1), (0.04, -0.1), (0.045, -0.265), (0.03, -0.275), (-0.042, -0.27)]).move(0, 0, 0.004), "metal", T.steel, wear=0.35)


def rice_pot(at, rng, r=0.16, color=K.iron, rice=T.white, floor=False):
    """a black pot full of white rice, the wooden lid pushed aside, the paddle stuck in it. 0.4 m wide, 500 triangles"""
    h = r * 1.15
    at.add(lathe([(r * 0.5, 0), (r * 0.85, h * 0.2), (r, h * 0.55), (r * 0.98, h * 0.7), (r * 1.2, h * 0.72), (r * 1.2, h * 0.76), (r * 0.96, h * 0.78), (r * 0.9, h), (r * 0.82, h), (r * 0.82, h * 0.85)], 18, 0.6), "metal", color * 1.5, wear=0.8)
    p = lathe([(r * 0.84, h * 0.86), (r * 0.6, h * 1.0), (r * 0.3, h * 1.08), (0, h * 1.1)], 14, 2)
    p.pos[:, 1] += np.sin(p.pos[:, 0] * 190) * np.sin(p.pos[:, 2] * 170) * 0.004
    at.add(smooth_normals(p), "plaster", rice)
    f = Tilt(at, (-r * 0.75, h * 1.04, -0.02), 0.06, 0, 0.36)
    f.add(lathe([(0, 0), (r * 0.98, 0), (r * 0.98, 0.022), (0, 0.022)], 16, 0.5), "wood", K.pale)
    f.add(box(r * 1.2, 0.024, 0.026).move(0, 0.034, 0), "wood", K.timber)
    g = Tilt(at, (r * 0.3, h * 0.98, 0.03), 0.35, 0, -0.5)
    g.add(beam([(0, 0, 0), (0, 0.05, 0), (0, 0.075, 0), (0, 0.17, 0)], 0.02, 0.008, (0, 0, 1)), "wood", K.bamboo)
    if floor:
        at.post((0, 0, 0), r * 1.2, h * 1.2)


def _bun(at, r, color, rng, dot=None):
    p = lathe([(r * 0.8, 0), (r, r * 0.4), (r * 0.72, r * 0.95), (r * 0.25, r * 1.15), (0, r * 1.08)], 12, 2)
    a = np.arctan2(p.pos[:, 0], p.pos[:, 2])
    y = np.clip(p.pos[:, 1:2] / r, 0, 1.2)
    p.pos = p.pos * (1 + 0.07 * np.sin(a * 6 + y[:, 0] * 2.5)[:, None] * y * [1, 0, 1])
    at.add(smooth_normals(p), "plaster", tone(rng, color, 0.05))
    if dot is not None:
        at.add(disc(r * 0.2, 6).rot_x(-PI / 2).move(0, r * 1.17, 0), "paint", dot, wear=1)


def fruit(at, rng, what="peach", r=0.035):
    """one fruit: peach, pear, orange, apple, persimmon. 80-100 triangles"""
    color = {"peach": hexcol(0xEAB08A), "pear": hexcol(0xC9B45A), "orange": hexcol(0xDE8A34), "apple": hexcol(0xA8443A), "persimmon": T.persimmon}[what]
    prof = {"pear": [(0, 0), (0.7, 0.1), (1, 0.7), (0.75, 1.35), (0.42, 1.8), (0.2, 2.1), (0, 2.1)], "persimmon": [(0, 0), (0.7, 0.05), (1.1, 0.6), (0.9, 1.15), (0.3, 1.3), (0, 1.25)]}.get(
        what, [(0, 0), (0.65, 0.12), (1, 0.85), (0.75, 1.65), (0.3, 1.88), (0, 1.75)])
    p = lathe(np.array(prof) * r, 9, 2)
    k = np.clip(np.sin(p.pos[:, 0] / r * 1.3 + 0.6) * 0.8, 0, 1)[:, None] * (p.pos[:, 1:2] / r / 2)
    f = Tilt(at, (0, 0, 0), rng.uniform(-0.2, 0.2), rng.uniform(0, 6), rng.uniform(-0.2, 0.2))
    f.add(p, "paint", tone(rng, color, 0.1) * (1 - k * 0.8) + k * 0.8 * (T.madder if what in ("peach", "apple") else color * 0.8), wear=0.7)
    top = prof[-1][1] * r
    if what == "persimmon":
        f.add(group([flat([(0, 0), (0.35 * r, 0.25 * r), (0.9 * r, 0), (0.35 * r, -0.25 * r)]).rot_z(i * PI / 2) for i in range(4)]).rot_x(-PI / 2).move(0, top + 0.002, 0), "paint", T.herb, wear=1)
    else:
        f.add(rod((0, top - 0.003, 0), (r * 0.15, top + r * 0.45, 0), r * 0.06, 3), "wood", K.timber)
        if what != "orange" or rng.uniform() < 0.6:
            f.add(flat([(0, 0), (r * 0.45, r * 0.25), (r * 1.1, 0), (r * 0.45, -r * 0.25)]).rot_x(-1.2).move(r * 0.1, top + r * 0.2, 0), "cloth", T.herb)


def plate(at, rng, food="buns", r=0.13, color=T.white, band=T.cobalt):
    """something to eat on a plate 0.26 m wide. food: buns, fish, fruit, dumplings, mooncakes, greens, skewers, or None. 260-1440 triangles"""
    p = lathe([(r * 0.55, 0), (r * 0.58, 0.007), (r * 0.9, 0.018), (r, 0.024), (r * 0.99, 0.028), (r * 0.88, 0.022), (r * 0.58, 0.012), (0, 0.011)], 20, 0.9)
    q = np.hypot(p.pos[:, 0], p.pos[:, 2]) / r
    at.add(p, "paint", np.where((np.abs(q - 0.88) < 0.012)[:, None], band, color))
    y = 0.013
    if food == "buns":
        for i in range(7):
            a, d = i * TAU / 6 + 0.2, 0 if i == 6 else r * 0.52
            _bun(at.sub((np.sin(a) * d, y + (0.026 if i == 6 else 0), np.cos(a) * d), rng.uniform(0, 6)), r * 0.27, T.bun, rng, T.madder if i % 3 == 0 else None)
    elif food == "fish":
        c = hexcol(0xC0854A)
        f = at.sub((-0.005, y, 0), 0.25)
        t = np.array([0, 0.06, 0.2, 0.42, 0.65, 0.85, 1.0])
        P = np.stack([(t - 0.52) * r * 1.95, 0.016 + 0 * t, np.sin(t * 5) * 0.006], 1)
        b = tube(P, np.array([0.006, 0.02, 0.031, 0.034, 0.024, 0.011, 0.007]), 9, oval=(0.62, 1.0))
        up = np.clip((b.pos[:, 1:2] - 0.012) / 0.02, 0, 1)
        f.add(b, "paint", c * (1 - 0.55 * up) + 0.12 * (1 - up), wear=0.35)
        f.add(group([flat([(0, 0.004), (0.05, 0.036), (0.038, 0), (0.05, -0.036), (0, -0.004)]), flat([(-0.10, 0.028), (-0.085, 0.055), (-0.045, 0.05), (-0.04, 0.028)]).move(-0.03, 0, 0)]).rot_x(-PI / 2).move(r * 0.92, 0.017, 0.0), "paint", c * 0.6, wear=0.5)
        f.add(sphere(0.0048, 6, 4).move(-r * 0.87, 0.026, 0.012), "paint", T.white)
        f.add(sphere(0.0028, 5, 3).move(-r * 0.88, 0.0295, 0.0135), "paint", T.ink)
        f.add(tube([(-r * 0.76, 0.034, 0.006), (-r * 0.73, 0.027, 0.02), (-r * 0.75, 0.016, 0.028)], 0.0016, 3, caps=False), "paint", c * 0.35)
        for x, q in ((-0.045, 0.031), (-0.012, 0.034), (0.021, 0.03)):  # three cuts across its side, as a cook makes them
            f.add(tube([(x, 0.0165 + q * 0.62, 0.004), (x + 0.007, 0.0165 + q * 0.55, 0.017), (x + 0.01, 0.0165 + q * 0.3, 0.027)], 0.0022, 3, caps=False), "paint", c * 0.3, wear=0.6)
        for i in range(9):
            x = rng.uniform(-0.06, 0.05)
            f.add(rod((x, 0.04, rng.uniform(-0.02, 0.0)), (x + rng.uniform(-0.02, 0.02), 0.034, rng.uniform(0.01, 0.025)), 0.002, 3), "paint", T.herb if i % 3 else T.chilli, wear=0.6)
    elif food == "fruit":
        kinds = ["peach", "pear", "orange", "apple", "persimmon", "orange"]
        for i in range(6):
            a, d = i * TAU / 5, 0 if i == 5 else r * 0.5
            fruit(at.sub((np.sin(a) * d, y + (0.045 if i == 5 else 0), np.cos(a) * d)), rng, kinds[i], r * 0.26)
    elif food == "dumplings":
        for i in range(8):
            a, d = i * TAU / 7, 0 if i == 7 else r * 0.58
            t = np.linspace(-1, 1, 6)
            q = np.stack([t * 0.027, 0.011 + 0.004 * t * t, 0.012 * t * t], 1)
            b = at.sub((np.sin(a) * d, y, np.cos(a) * d), a + 0.4)
            b.add(tube(q, 0.015 * np.sqrt(np.maximum(1 - (t * 0.97) ** 2, 0)) + 0.001, 7), "plaster", tone(rng, T.bun, 0.05))
            t = np.linspace(-1, 1, 13)
            q = np.stack([t * 0.03, 0.019 - 0.008 * t * t, 0.012 * t * t + 0.004 * (np.arange(13) % 2 - 0.5)], 1)
            b.add(sheet([q, q + np.stack([0 * t, 0.012 * np.sqrt(1.02 - t * t), 0.003 + 0 * t], 1)], (0, 0.3, 1)), "paper", T.bun)
    elif food == "mooncakes":
        for i in range(5):
            a, d = i * TAU / 4 + 0.6, 0 if i == 4 else r * 0.46
            f = at.sub((np.sin(a) * d, y + (0.027 if i == 4 else 0), np.cos(a) * d), rng.uniform(0, 1))
            p = lathe([(0.03, 0), (0.031, 0.022), (0.028, 0.026), (0, 0.026)], 16, 0.6)
            k = 1 + 0.045 * np.cos(np.arctan2(p.pos[:, 2], p.pos[:, 0]) * 8)
            p.pos = p.pos * np.stack([k, 1 + 0 * k, k], 1)
            f.add(p, "paint", tone(rng, hexcol(0xB4713A), 0.1), wear=0.6)
            f.add(group([circle(0.021, 0.003, 14)] + [sign("月", 0, 0, 0.022, 0.14)]).rot_x(-PI / 2).move(0, 0.0268, 0), "paint", hexcol(0x7C4420), wear=0.7)
    elif food == "greens":
        for i in range(20):
            a, l = i * 2.4, rng.uniform(0.045, 0.075)
            f = Tilt(at, (rng.uniform(-0.03, 0.03), y + 0.002 + 0.0016 * i, rng.uniform(-0.03, 0.03)), -rng.uniform(0.9, 1.3), a, 0)
            f.add(stroke([(0, -l * 0.6), (0.004, 0), (0, l * 0.5)], 0.007, "even"), "cloth", hexcol(0xC9D39A))
            f.add(flat([(0, l * 0.1), (0.017, l * 0.45), (0.01, l), (-0.012, l * 0.95), (-0.016, l * 0.4)]).move(0, 0, 0.001), "cloth", tone(rng, hexcol(0x47703A), 0.25))
    elif food == "skewers":  # candied haws
        for i in range(4):
            f = at.sub((0, y + 0.012, (i - 1.5) * 0.036), rng.uniform(-0.08, 0.08))
            f.add(rod((-0.1, 0, 0), (0.15, 0.004, 0), 0.0022, 4), "wood", K.bamboo)
            for j in range(5):
                f.add(sphere(0.0165, 7, 5).move(-0.075 + 0.032 * j, 0.002, 0), "paint", tone(rng, T.chilli, 0.15))


BOTTLES = {"gourd": [(0, 0), (.55, 0), (1, .22), (.95, .4), (.36, .56), (.62, .72), (.5, .85), (.2, .94), (.2, 1)], "tall": [(0, 0), (.75, 0), (.8, .5), (.68, .62), (.26, .72), (.22, .97), (.3, 1)],
           "round": [(0, 0), (.6, 0), (1, .25), (.9, .52), (.35, .68), (.24, .8), (.24, .96), (.33, 1)], "square": [(0, 0), (.85, 0), (.9, .05), (.9, .66), (.78, .74), (.34, .8), (.32, .97), (.42, 1)]}


def bottle(at, rng, shape="gourd", h=0.26, color=T.jade, label="酒", stop=T.madder):
    """one bottle with a cloth stopper and a paper label. shape: gourd, tall, round, square. 240-290 triangles"""
    prof = np.array(BOTTLES[shape]) * [h * {"tall": 0.24, "square": 0.26}.get(shape, 0.29), h]
    at.add(lathe(prof, 14, 1), "paint", dapple(tone(rng, color), 0.15, 0.1), wear=0.15)
    at.add(lathe([(prof[-1][0] * 1.25, h * 0.955), (prof[-1][0] * 1.4, h * 1.0), (prof[-1][0] * 0.9, h * 1.06), (0, h * 1.07)], 8, 2), "cloth", stop)
    if label:
        y = {"gourd": 0.25, "round": 0.3}.get(shape, 0.33) * h
        r, l = np.interp(y / h, prof[:, 1] / h, prof[:, 0]) + 0.001, h * 0.115
        a = np.linspace(-1, 1, 5) * l / r * 0.9
        ring = lambda yy, e=0.0: np.stack([np.sin(a) * (np.interp(yy / h, prof[:, 1] / h, prof[:, 0]) + 0.002 + e), 0 * a + yy, np.cos(a) * (np.interp(yy / h, prof[:, 1] / h, prof[:, 0]) + 0.002 + e)], 1)
        at.add(sheet([ring(y - l), ring(y), ring(y + l)], (0, 0, 1)), "paper", K.paper)
        s = sign(label, 0, 0, l * 1.45, 0.13)
        yy = s.pos[:, 1] + y
        q = np.interp(yy / h, prof[:, 1] / h, prof[:, 0]) + 0.0045
        s.pos = np.stack([np.sin(s.pos[:, 0] / q) * q, yy, np.cos(s.pos[:, 0] / q) * q], 1)
        at.add(s, "paper", T.ink)


def bottles(at, rng, n=4, step=0.135, colors=(T.jade, T.soot, T.white, K.clay, T.cobalt)):
    """bottles of all shapes in a row. 220 triangles each"""
    for i in range(n):
        shape = list(BOTTLES)[(i + rng.integers(2)) % 4]
        bottle(at.sub(((i - (n - 1) / 2) * step + rng.uniform(-0.01, 0.01), 0, rng.uniform(-0.02, 0.02)), rng.uniform(-0.3, 0.3)), rng, shape, rng.uniform(0.19, 0.29), colors[i % len(colors)], "酒水大米"[i % 4] if i % 3 != 1 else None,
               [T.madder, K.linen, K.ochre][i % 3])


def spice_jars(at, rng, n=5, step=0.105, labels="茶米山木水", color=T.white):
    """small jars, each with a paper label and a cloth over its mouth. 200 triangles each"""
    for i in range(n):
        h, r = rng.uniform(0.095, 0.12), rng.uniform(0.038, 0.046)
        f = at.sub(((i - (n - 1) / 2) * step, 0, rng.uniform(-0.01, 0.01)), rng.uniform(-0.15, 0.15))
        f.add(lathe([(r * 0.8, 0), (r, h * 0.18), (r, h * 0.7), (r * 0.72, h * 0.9)], 12, 1), "paint", tone(rng, [color, C.celadon, K.clay, T.soot][i % 4]))
        f.add(lathe([(r * 0.98, h * 0.78), (r * 0.8, h * 0.88), (r * 0.82, h), (r * 0.6, h * 1.06), (0, h * 1.08)], 12, 1), "cloth", tone(rng, [T.madder, T.cobalt, K.ochre, K.linen][(i + 1) % 4]))
        f.add(lathe([(r * 0.8, h * 0.85), (r * 0.86, h * 0.88), (r * 0.8, h * 0.91)], 8), "rope", C.cord)
        f.add(sheet([[(-0.02, h * 0.2, r + 0.0015), (0.02, h * 0.2, r + 0.0015)], [(-0.02, h * 0.66, r + 0.0015), (0.02, h * 0.66, r + 0.0015)]], (0, 0, 1)), "paper", K.paper)
        f.add(sign(labels[i % len(labels)], 0, h * 0.43, 0.031, 0.14).move(0, 0, r + 0.0025), "paper", T.ink)


# ---------------------------------------------------------------- light


def oil_lamp(at, rng, color=K.brass, light=0.0, kind="metal", h=0.17):
    """an oil dish on a stem with a burning wick. light: energy of a real light (0.5 is enough for a table). 400 triangles"""
    at.add(lathe([(0, 0), (0.05, 0), (0.054, 0.012), (0.045, 0.014), (0.012, 0.022), (0.009, h * 0.45), (0.016, h * 0.5), (0.009, h * 0.56), (0.011, h * 0.8), (0.04, h * 0.88), (0.052, h), (0.047, h), (0.02, h * 0.92), (0, h * 0.91)], 12, 0.8), kind, color, wear=0.35)
    at.add(disc(0.044, 10).rot_x(-PI / 2).move(0, h * 0.965, 0), "paint", hexcol(0x6A4A1C))
    at.add(tube([V(-0.05 - np.sin(a) * 0.022, h * 0.86 + np.cos(a) * 0.022, 0) for a in np.linspace(0, PI, 6)], 0.004, 4), kind, color, wear=0.35)
    at.add(rod((0.01, h * 0.96, 0.005), (0.04, h * 1.03, 0.018), 0.003, 4), "rope", T.soot)
    flame(at, (0.04, h * 1.03, 0.018), 1.0, light)


def candle(at, rng, h=0.13, r=0.017, color=T.cream, dish=True, light=0.0):
    """a burning candle, wax down its sides, in a dish with a ring to carry it by. 290 triangles"""
    y = 0.0
    if dish:
        at.add(lathe([(0, 0), (0.045, 0), (0.06, 0.016), (0.055, 0.017), (0.03, 0.006), (0, 0.006)], 12, 0.8), "metal", K.brass, wear=0.4)
        at.add(tube([V(0.075 - np.cos(a) * 0.018, 0.012, np.sin(a) * 0.018) for a in np.linspace(0, TAU, 9)[:-1]], 0.0035, 4, closed=True), "metal", K.brass, wear=0.4)
        y = 0.006
    p = lathe([(r * 1.5, 0), (r * 1.08, h * 0.08), (r, h * 0.5), (r * 0.97, h * 0.96), (r * 0.8, h), (0, h * 0.98)], 9, 1)
    a = np.arctan2(p.pos[:, 0], p.pos[:, 2]) + rng.uniform(0, 6)
    p.pos = p.pos * np.stack([1 + 0.13 * np.sin(a * 3), 1 + 0 * a, 1 + 0.13 * np.sin(a * 3)], 1)
    at.add(smooth_normals(p).move(0, y, 0), "paper", color, glow=np.clip((p.pos[:, 1] - y - h * 0.55) / (h * 0.45), 0, 1) ** 2 * 0.5)
    at.add(rod((0, y + h * 0.97, 0), (0.001, y + h + 0.01, 0), 0.0014, 3), "rope", T.ink)
    flame(at, (0.001, y + h + 0.006, 0), 0.95, light)


def candles(at, rng, n=4, color=T.cream, light=0.0):
    """candles of different age crowded on a plate, 0.24 m wide. 165 triangles each"""
    at.add(lathe([(0, 0), (0.09, 0), (0.12, 0.014), (0.112, 0.016), (0.085, 0.007), (0, 0.007)], 18, 0.8), "paint", K.clay * 0.7, wear=0.6)
    for i in range(n):
        a = i * 2.4
        d = 0.066 * np.sqrt((i + 0.3) / n)
        candle(at.sub((np.sin(a) * d, 0.007, -np.cos(a) * d)), rng, 0.15 * 0.72**i + 0.02, 0.016 + 0.004 * rng.uniform(), color, False)
    if light:
        at.lamp("lamp", (0, 0.2, 0.02), energy=light, reach=3.5)


def ceiling_lamp(at, rng, style="palace", drop=0.45, light=1.0, glow=0.4, wood=T.lacquer, color=K.paper, reach=6.0):
    """a lamp hanging from the ceiling, its foot `drop` + 0.5 m under the origin. 500-950 triangles.
    style: palace (six painted panes in a frame), drum (a wide paper drum), fish (a paper carp that glows)"""
    cord(at, [(0, 0, 0), (0, -drop, 0)], 0.006, C.tarred)
    at.add(lathe([(0, 0), (0.035, 0), (0.05, 0.03), (0, 0.03)][::-1], 8).move(0, -0.028, 0), "wood", wood)
    y = -drop
    if style == "palace":
        r, h, n = 0.16, 0.26, 6
        for i in range(n):
            f = at.sub((0, y - 0.05, 0), i * TAU / n)
            a = r * np.cos(PI / n)
            l = 2 * r * np.sin(PI / n)
            f.add(sheet([[(-l * 0.4, -h, a * 0.86), (l * 0.4, -h, a * 0.86)], [(-l / 2, 0, a), (l / 2, 0, a)]], (0, 0, 1)), "paper", color, glow=glow, phase=0.2)
            pg = Page(Tilt(f, (0, -h, a * 0.86 + 0.002), np.arctan2(a * 0.14, h)), l * 0.8, h, glow=glow * 0.4)
            if i % 2:
                pg.add([stroke([(-0.03, 0.05), (0.0, 0.1), (0.012, 0.19)], 0.006), stroke([(0.0, 0.1), (0.035, 0.15)], 0.004)], T.soot)
                pg.add([disc(0.011, 5, *q) for q in ((-0.02, 0.085), (0.014, 0.18), (0.034, 0.15), (0.01, 0.13))], T.madder)
            else:
                pg.add(sign("春山月"[i // 2], 0, 0.14, 0.075, 0.12), T.soot)
            c, s = np.cos(PI / n), np.sin(PI / n)
            f.add(beam([(l * 0.43, -h - 0.01, a * 0.87), (l * 0.52, 0.01, a * 1.01)], 0.014, 0.014, (0, 0, 1)), "wood", wood)
            for yy, k in ((0, 1.03), (-h, 0.9)):
                f.add(beam([(-l * 0.53 * k, yy, a * k), (l * 0.53 * k, yy, a * k)], 0.014, 0.018), "wood", wood)
            f.add(beam([(0, 0.05, 0), (l * 0.3, 0.012, a * 0.7), (l * 0.62, 0.03, a * 1.18)], 0.012, 0.014), "wood", wood)
            tassel(f, (l * 0.62, 0.025, a * 1.18), 0.13)
        cord(at, [(0, y, 0), (0, y - 0.05 - h - 0.012, 0)], 0.004)
        tassel(at, (0, y - 0.05 - h - 0.01, 0), 0.2, r=0.018)
        h += 0.05
    elif style == "drum":
        r, h = 0.24, 0.2
        at.add(lathe([(r, -h), (r * 1.015, -h * 0.5), (r, 0)], 20, 2).move(0, y - 0.06, 0), "paper", color, glow=glow, phase=0.2)
        at.add(disc(r * 0.97, 20).rot_x(PI / 2).move(0, y - 0.058 - h, 0), "paper", color, glow=glow * 1.2, phase=0.2)
        for yy in (0, -h):
            at.add(lathe([(r - 0.004, yy - 0.01), (r + 0.007, yy - 0.01), (r + 0.007, yy + 0.01), (r - 0.004, yy + 0.01)], 20).move(0, y - 0.06, 0), "wood", wood)
        for i in range(8):
            f = at.sub((0, y - 0.06, 0), i * TAU / 8)
            f.add(box(0.008, h, 0.008).move(0, -h / 2, r + 0.004), "wood", wood)
        for i in range(3):
            q = V(np.sin(i * TAU / 3), 0, np.cos(i * TAU / 3)) * r * 0.95
            cord(at, [(0, y, 0), q + V(0, y - 0.055, 0)], 0.004, C.tarred)
        h += 0.06
    else:
        h = 0.3
        t = np.array([0, 0.05, 0.16, 0.34, 0.52, 0.7, 0.84, 0.9])
        R = np.array([0.03, 0.07, 0.115, 0.135, 0.12, 0.08, 0.042, 0.035])
        P = np.stack([(0.45 - t) * 0.62, y - 0.17 - 0.02 * np.sin(t * PI), 0.05 * np.sin(t * 4)], 1)
        b = tube(P, R, 10, oval=(1.1, 0.8))
        f = at.sub((0, 0, 0), rng.uniform(-0.5, 0.5))
        back = np.clip((b.pos[:, 1:2] - y + 0.16) / 0.08, 0, 1)
        f.add(b, "paper", color * (1 - back) + T.persimmon * back, glow=glow, phase=0.2)
        for i in range(1, 7):
            f.add(tube([P[i] + V(0, np.cos(a) * R[i] * 1.12, np.sin(a) * R[i] * 0.82) for a in np.linspace(0, TAU, 11)[:-1]], 0.003, 3, closed=True), "wood", K.bamboo)
        tail = P[-1]
        for k in (-1, 1):
            f.add(sheet([[tail + V(0.03, 0, 0), tail + V(-0.05, 0, 0.02), tail + V(-0.11, 0.02 * k, 0.04)], [tail + V(0.03, 0.036 * k, 0), tail + V(-0.05, 0.09 * k, 0.0), tail + V(-0.17, 0.15 * k, 0.03)]], (0, 0, 1)), "paper", T.persimmon, glow=glow * 0.6, phase=0.2)
            f.add(group([stroke([(P[i][0] - 0.02, -0.035), (P[i][0] - 0.045, 0.0), (P[i][0] - 0.02, 0.035)], 0.007, "ink").move(0, P[i][1] + 0.01, k * R[i] * 0.85) for i in (3, 4, 5)]), "paper", T.persimmon, glow=glow * 0.5, phase=0.2)
            e = P[2] + V(0.015, 0.05, k * 0.072)
            f.add(sphere(0.03, 9, 6).scale(1, 1, 0.6).at(e), "paper", T.cream, glow=glow * 0.7)
            f.add(sphere(0.016, 8, 4).scale(1, 1, 0.6).at(e + V(0.005, 0, k * 0.012)), "paint", T.ink)
            f.add(sheet([[P[2] + V(-0.02, -0.05, k * 0.09), P[2] + V(-0.1, -0.12, k * 0.17)], [P[2] + V(-0.05, -0.02, k * 0.1), P[2] + V(-0.15, -0.06, k * 0.17)]], (0, 0, k)), "paper", T.persimmon, glow=glow * 0.5, phase=0.2)
        f.add(sheet([[P[2] + V(0, 0.12, 0), P[4] + V(0, 0.13, 0)], [P[2] + V(-0.05, 0.19, 0), P[4] + V(-0.06, 0.17, 0)]], (0, 0, 1)), "paper", T.persimmon, glow=glow * 0.5, phase=0.2)
        for k in (2, 4):
            cord(f, [(0, y, 0), P[k] + V(0, R[k] * 1.1, 0)], 0.003)
        tassel(f, P[3] - V(0, R[3] * 1.12, 0), 0.14)
    if light:
        at.lamp("lamp", (0, y - h - 0.03, 0), energy=light, reach=reach)


def small_lantern(at, r=0.075, h=0.13, color=K.paper, glow=0.42, sign_of=None, hook=0.06):
    """a little paper lantern hanging from its origin. 290 triangles"""
    n = 4
    at.add(lathe([(r * (0.6 + 0.4 * np.sin(PI * i / (2 * n)) ** 0.7) * (1 if i % 2 else 0.95), -hook - h + h * i / (2 * n)) for i in range(2 * n + 1)], 10, 3), "paper", color, glow=glow, phase=0.3)
    for y in (-hook, -hook - h):
        at.add(lathe([(0, y - 0.007), (r * 0.62, y - 0.007), (r * 0.62, y + 0.007), (0, y + 0.007)], 8), "wood", T.lacquer)
    cord(at, [(0, 0, 0), (0, -hook, 0)], 0.0025, C.tarred, 3)
    if sign_of:
        at.add(sign(sign_of, 0, -hook - h / 2, r * 0.95, 0.13).move(0, 0, r * 1.03), "paper", T.ink)
    tassel(at, (0, -hook - h, 0), 0.07, T.madder, 0.007)


def lantern_row(at, a, b, rng, n=5, sag=0.12, r=0.075, colors=(K.paper, hexcol(0xE8B58A), hexcol(0xC9D6B8)), signs="", glow=0.42, light=0.0):
    """small paper lanterns on a string from a to b (points of the frame). signs: characters written on them. 300 triangles each"""
    q = hang(a, b, sag, 2 * n)
    cord(at, q, 0.004)
    d = V(*b) - V(*a)
    yaw = np.arctan2(-d[2], d[0])
    for i in range(n):
        small_lantern(at.sub(q[2 * i + 1], yaw), r * rng.uniform(0.85, 1.1), r * 1.75 * rng.uniform(0.9, 1.15), colors[i % len(colors)], glow, signs[i % len(signs)] if signs else None)
    if light:
        at.lamp("lamp", q[n] - V(0, 0.25, 0), energy=light, reach=5.0)


# ---------------------------------------------------------------- pictures: flat shapes on paper, as a brush would lay them


def _ridge(rng, w, y, amp, n=26, peaks=2.0, steep=1.0):
    """a line of mountains across the page"""
    x = np.linspace(-0.5, 0.5, n) * w
    f = rng.uniform(0, 9, 4)
    h = np.abs(np.sin(x / w * PI * peaks + f[0])) ** steep * 0.62 + np.abs(np.sin(x / w * PI * peaks * 2.3 + f[1])) * 0.28 + np.sin(x / w * 41 + f[2]) * 0.045 + np.sin(x / w * 67 + f[3]) * 0.03
    return np.stack([x, y + amp * h], 1)


def _seal(pg, x, y, s):
    pg.add(box(s, s, 0, skip="-z").move(x, y, 0), T.madder)
    pg.add(sign("山", x, y, s * 0.7, 0.16), K.paper)


def _birds(pg, rng, x, y, s, n=3, c=T.soot):
    pg.add([stroke([(x + a * s * 2.4 - s, y + b * s + s * 0.45), (x + a * s * 2.4 - s * 0.4, y + b * s + s * 0.6), (x + a * s * 2.4, y + b * s), (x + a * s * 2.4 + s * 0.45, y + b * s + s * 0.7), (x + a * s * 2.4 + s, y + b * s + s * 0.5)], s * 0.16)
            for a, b in zip(range(n), rng.uniform(-0.8, 0.8, n) + np.arange(n) * 0.5)], c)


def _leaf(x, y, a, l, w=0.2):
    """a bamboo leaf hanging from (x, y) in the direction a"""
    d, s = V(np.cos(a), np.sin(a)), V(-np.sin(a), np.cos(a))
    o = V(x, y)
    return flat([o, o + d * l * 0.3 + s * l * w / 2, o + d * l, o + d * l * 0.3 - s * l * w / 2])


def _bloom(x, y, r, a=0.0):
    return [disc(r * 0.5, 6, x + np.cos(a + i * TAU / 5) * r * 0.55, y + np.sin(a + i * TAU / 5) * r * 0.55) for i in range(5)]


def _branch(pg, pts, w, color, rng, blooms=0, bloom=T.pink, r=0.02, heart=T.madder):
    """a gnarled branch with twigs and blossoms"""
    P = curve(np.column_stack([pts, np.zeros(len(pts))]), 4)[:, :2]
    st, tips = [stroke(P, w, "tip")], []
    for i in range(3, len(P) - 1, 2):
        d = P[i] - P[i - 1]
        a = np.arctan2(d[1], d[0]) + rng.choice([-1, 1]) * rng.uniform(0.5, 1.1)
        l = np.hypot(*(P[-1] - P[0])) * rng.uniform(0.12, 0.26)
        q = [P[i], P[i] + V(np.cos(a), np.sin(a)) * l * 0.5, P[i] + V(np.cos(a + 0.4), np.sin(a + 0.4)) * l]
        st.append(stroke(q, w * 0.4, "tip"))
        tips += q[1:]
    pg.add(st, color)
    tips += list(P[4::2])
    pick = [tips[i] for i in rng.permutation(len(tips))[:blooms]]
    pg.add([d for x, y in pick for d in _bloom(x, y, r * rng.uniform(0.7, 1.1), rng.uniform(0, 1))], bloom)
    pg.add([disc(r * 0.2, 5, x, y) for x, y in pick], heart)


def _paint(pg, rng, motif):
    """one of the MOTIFS on a page of any shape"""
    w, h = pg.w, pg.h
    s = min(w, h)
    P = lambda *q: [(x * w, y * h) for x, y in q]
    ink = lambda k: K.paper * (1 - k) + T.ink * k
    if motif == "mountains":
        pg.add(disc(s * 0.13, 20, -w * 0.2, h * 0.83), hexcol(0xD98A5E))
        for i, (y, amp, k) in enumerate(((0.56, 0.24, 0.22), (0.40, 0.27, 0.42), (0.22, 0.24, 0.68))):
            c = ink(k) * V(0.9, 1.0, 1.12)
            pg.wash(_ridge(rng, w, y * h, amp * h, peaks=1.4 + 0.5 * i, steep=1.6), (y - 0.13) * h, c, K.paper, 0.6)
        pg.wash(_ridge(rng, w, 0.05 * h, 0.13 * h, peaks=1.1), 0, ink(0.88), ink(0.7))
        x, y = -w * 0.2, h * 0.155
        pg.add([stroke([(x + w * 0.52, h * 0.42), (x + w * 0.51, h * 0.33), (x + w * 0.53, h * 0.24)], s * 0.018, "even")], K.paper * 1.05)
        pg.add([box(s * 0.12, s * 0.07, 0, skip="-z").move(x, y + s * 0.03, 0)], K.paper * 0.9)      # a hut that looks at it all
        pg.add([flat([(x - s * 0.12, y + s * 0.06), (x + s * 0.12, y + s * 0.06), (x + s * 0.05, y + s * 0.13), (x - s * 0.05, y + s * 0.13)])] + [stroke([(x + q, y), (x + q, y + s * 0.06)], s * 0.012, "even") for q in (-s * 0.055, 0, s * 0.055)], ink(0.95))
        for q, k in ((0.24, 1.0), (0.33, 0.7)):
            t = V(w * q, h * 0.11)
            pg.add([stroke([t, t + V(s * 0.02, s * 0.1 * k), t + V(-s * 0.01, s * 0.24 * k)], s * 0.018)] + [disc(s * r * k, 9, t[0] + a * s * k, t[1] + b * s * k, 0.4) for a, b, r in ((-0.05, 0.13, 0.055), (0.06, 0.18, 0.05), (-0.02, 0.25, 0.06))], ink(0.92))
        _birds(pg, rng, w * 0.1, h * 0.86, s * 0.045)
    elif motif == "bamboo":
        for x0, x1, k, t in ((-0.26, -0.18, 0.3, 0.05), (0.27, 0.16, 0.55, 0.055), (-0.04, 0.06, 0.88, 0.075)):
            y = np.concatenate([[-0.02], np.cumsum([0.13, 0.17, 0.19, 0.21, 0.2, 0.2])]) * h
            q = lambda y: x0 * w + (x1 - x0) * w * max(y / h, 0) ** 1.4
            pg.add([stroke([(q(a), a + s * 0.008), (q((a + b) / 2), (a + b) / 2), (q(b), b - s * 0.008)], s * t * (0.95 if i % 2 else 1.05), "even") for i, (a, b) in enumerate(zip(y[:-1], y[1:]))], ink(k) * V(0.9, 1.02, 0.92))
            pg.add([stroke([(q(b) - s * t * 0.62, b), (q(b) + s * t * 0.62, b)], s * 0.013) for b in y[1:-1]], ink(min(k + 0.2, 1)))
            lv = []
            for b in y[2:]:
                side = rng.choice([-1, 1])
                e = V(q(b) + side * s * 0.2, b + s * 0.1)
                lv.append(stroke([(q(b), b), (e[0] * 0.6 + q(b) * 0.4, b + s * 0.08), e], s * 0.01, "even"))
                for a in rng.uniform(-0.9, 0.7, 5):
                    lv.append(_leaf(*(e + rng.uniform(-0.03, 0.03, 2) * s), -PI / 2 + a + side * 0.4, s * rng.uniform(0.2, 0.32)))
            pg.add(lv, ink(k) * V(0.9, 1.02, 0.92))
        _seal(pg, w * 0.36, h * 0.08, s * 0.1)
    elif motif == "boat":
        pg.wash(_ridge(rng, w, h * 0.66, h * 0.16, peaks=1.3), h * 0.6, ink(0.35) * V(0.9, 1, 1.1), K.paper)
        pg.wash(_ridge(rng, w * 1.0, h * 0.62, h * 0.07, peaks=2.4), h * 0.57, ink(0.55), K.paper)
        x, y, b = -w * 0.04, h * 0.27, s * 0.36
        pg.add([stroke([(x + a * b, y - c * b), (x + (a + l) * b, y - c * b)], b * 0.028) for a, c, l in ((-1.15, 0.13, 0.8), (-0.2, 0.2, 1.3), (-0.9, 0.34, 0.5), (0.3, 0.42, 0.7), (-0.4, 0.55, 0.6))], hexcol(0x8FA3A6))
        pg.add(flat([(x - b, y + b * 0.17), (x - b * 0.72, y - b * 0.08), (x + b * 0.68, y - b * 0.08), (x + b * 1.02, y + b * 0.22), (x + b * 0.6, y + b * 0.06), (x - b * 0.6, y + b * 0.05)]), ink(0.92))
        pg.add(flat([(x - b * 0.42, y + b * 0.05), (x - b * 0.4, y + b * 0.3), (x - b * 0.12, y + b * 0.4), (x + b * 0.16, y + b * 0.3), (x + b * 0.18, y + b * 0.05)]), hexcol(0x9C7F55))
        pg.add([stroke([(x + a * b, y + b * 0.05), (x + a * b, y + b * (0.4 - abs(a + 0.12) * 0.45))], b * 0.018, "even") for a in (-0.3, -0.12, 0.06)], ink(0.8))
        m = V(x + b * 0.45, y + b * 0.06)
        pg.add(flat([m + (-b * 0.12, 0), m + (b * 0.13, 0), m + (b * 0.07, b * 0.27), m + (-b * 0.05, b * 0.27)]), hexcol(0x4F6B80))
        pg.add(disc(b * 0.06, 8, m[0] + b * 0.01, m[1] + b * 0.31), T.skin)
        pg.add(flat([m + (-b * 0.16, b * 0.33), m + (b * 0.18, b * 0.33), m + (b * 0.01, b * 0.48)]), hexcol(0xC59B52))
        pg.add([stroke([m + (b * 0.08, b * 0.18), m + (b * 0.5, b * 0.55), m + (b * 0.95, b * 0.62)], b * 0.02), stroke([m + (b * 0.95, b * 0.62), m + (b * 0.96, -b * 0.2)], b * 0.009, "even")], ink(0.9))
        pg.add(flat([m + (b * 0.91, -b * 0.22), m + (b * 1.01, -b * 0.22), m + (b * 0.96, -b * 0.15)]), T.madder)
        for i in range(5):  # a willow looks in from above
            x0 = w * (0.52 - 0.09 * i)
            q = np.array([(x0, h * 1.01), (x0 - w * 0.02, h * (0.93 - 0.02 * i)), (x0 - w * 0.03, h * (0.83 - 0.025 * (i % 3)))])
            pg.add([stroke(q, s * 0.008, "tip", 4)] + [_leaf(*(q[0] + (q[2] - q[0]) * t), -PI / 2 + k * 0.6, s * 0.075, 0.24) for t in np.linspace(0.2, 0.95, 6) for k in (-1, 1)], hexcol(0x6F8250))
        _seal(pg, -w * 0.36, h * 0.88, s * 0.1)
    elif motif == "moon":
        a, b = T.night * 1.5, hexcol(0x5F7B93)
        pg.wash([(x, h) for x in np.linspace(-w / 2, w / 2, 9)], 0, a, b, 1.3)
        pg.add(disc(s * 0.36, 28, w * 0.1, h * 0.66), hexcol(0x8A9AA8))
        pg.add(disc(s * 0.3, 28, w * 0.1, h * 0.66), hexcol(0xF3E9C8))
        pg.add([disc(s * r, 9, w * 0.1 + x * s, h * 0.66 + y * s, 0.8) for x, y, r in ((-0.1, 0.06, 0.06), (0.09, -0.08, 0.075), (0.06, 0.13, 0.035))], hexcol(0xE2D4AC))
        pg.add([disc(s * 0.008, 4, x * w, y * h) for x, y in rng.uniform((-0.48, 0.45), (0.48, 0.98), (16, 2))], hexcol(0xF3E9C8))
        pg.wash(_ridge(rng, w, h * 0.12, h * 0.16, peaks=1.7), 0, hexcol(0x33475E), hexcol(0x5A738A))
        pg.wash(_ridge(rng, w, h * 0.03, h * 0.09, peaks=1.2), 0, T.night * 0.7)
        g = V(-w * 0.12, h * 0.42)
        for k, (x, y) in enumerate(((0, 0), (-0.17, 0.07), (0.17, 0.05))):  # wild geese
            q = g + V(x, y) * s
            l = s * 0.09
            pg.add([flat([q + (-l, l * 0.1), q + (-l * 0.1, -l * 0.18), q + (l * 1.2, l * 0.22), q + (l * 0.1, l * 0.14)]), flat([q + (-l * 0.15, 0), q + (l * 0.25, l * 0.05), q + (-l * 0.35, l * 0.95)]), flat([q + (-l * 0.1, 0), q + (l * 0.3, 0), q + (l * 0.45, l * 0.8)])], K.paper)
    elif motif == "blossom":
        pg.add(disc(s * 0.2, 22, w * 0.2, h * 0.74), hexcol(0xE3C9A0))
        _branch(pg, P((-0.55, 0.12), (-0.3, 0.3), (-0.22, 0.48), (0.1, 0.6), (0.2, 0.76), (0.42, 0.9)), s * 0.09, ink(0.9), rng, 15, T.pink, s * 0.062)
        _branch(pg, P((-0.28, 0.32), (0.02, 0.33), (0.18, 0.42), (0.4, 0.4)), s * 0.045, ink(0.8), rng, 8, hexcol(0xEBC4C2), s * 0.052)
        b = V(-w * 0.13, h * 0.545)  # a small round bird
        pg.add([disc(s * 0.075, 12, *b), disc(s * 0.05, 10, b[0] + s * 0.05, b[1] + s * 0.075), flat([b + (-s * 0.05, s * 0.03), b + (-s * 0.2, -s * 0.02), b + (-s * 0.19, -s * 0.05), b + (-s * 0.04, -s * 0.05)])], hexcol(0x5F7A5A))
        pg.add([disc(s * 0.05, 10, b[0] + s * 0.02, b[1] - s * 0.015), disc(s * 0.017, 7, b[0] + s * 0.066, b[1] + s * 0.086)], K.paper)
        pg.add([disc(s * 0.009, 5, b[0] + s * 0.068, b[1] + s * 0.086), flat([b + (s * 0.09, s * 0.085), b + (s * 0.135, s * 0.07), b + (s * 0.09, s * 0.06)])], ink(1.0))
        _seal(pg, w * 0.36, h * 0.1, s * 0.1)
    elif motif == "crane":
        pg.add(disc(s * 0.2, 22, -w * 0.12, h * 0.8), hexcol(0xCE7C58))
        g, l = V(w * 0.03, h * 0.12), min(w * 0.9, h * 0.62)
        q = lambda *a: [g + V(x, y) * l for x, y in a]
        pg.wash(_ridge(rng, w, h * 0.04, h * 0.07, peaks=0.8), 0, ink(0.4), ink(0.15))
        pg.add([stroke(q((0.0, 0.42), (0.03, 0.2), (0.0, -0.04)), l * 0.022, "even"), stroke(q((0.05, 0.42), (0.17, 0.27), (0.06, 0.2)), l * 0.02, "even"), stroke(q((-0.06, -0.045), (0.07, -0.045)), l * 0.018)], ink(0.85))
        body = flat(q((-0.2, 0.56), (-0.1, 0.68), (0.06, 0.68), (0.2, 0.58), (0.26, 0.42), (0.06, 0.39), (-0.13, 0.45)))
        neck = [(-0.12, 0.6), (-0.2, 0.7), (-0.13, 0.86), (-0.15, 0.97), (-0.22, 1.0)]
        rim = body.clone()
        rim.pos = (rim.pos - rim.pos.mean(0)) * 1.06 + rim.pos.mean(0)
        pg.add([rim, stroke(q(*neck), l * 0.072, "even", 4)], ink(0.62))
        pg.add([body, stroke(q(*neck), l * 0.05, "even", 4)], T.white * 1.05)
        pg.add([flat(q(a, b, c)) for a, b, c in (((0.1, 0.52), (0.3, 0.3), (0.2, 0.55)), ((0.06, 0.47), (0.22, 0.24), (0.15, 0.5)), ((0.14, 0.56), (0.36, 0.38), (0.24, 0.58)))] + [stroke(q((-0.15, 0.78), (-0.13, 0.86), (-0.15, 0.93)), l * 0.04, "ink", 3), flat(q((-0.235, 1.015), (-0.4, 0.965), (-0.23, 0.975)))], ink(0.95))
        pg.add(disc(l * 0.03, 8, *q((-0.2, 1.02))[0]), T.madder * 1.2)
        pg.add([stroke(q((0.42 * s / l, 1.12), (0.3, 1.1), (0.1, 1.16)), l * 0.05, "tip", 3)], ink(0.8))
        pg.add([stroke([o, o + V(np.cos(a), np.sin(a)) * l * 0.12], l * 0.012, "tip") for o in q((0.12, 1.15), (0.24, 1.1), (0.36, 1.1)) for a in np.linspace(0.2, PI - 0.2, 7)], hexcol(0x4C6048))
    elif motif == "carp":
        for x, y, r, k in ((0.24, 0.80, 0.21, 0), (-0.3, 0.12, 0.24, 1), (0.34, 0.2, 0.13, 2)):  # lotus leaves
            a = np.linspace(0.25, TAU - 0.25, 18) + k * 2
            o = V(x * w, y * h)
            pg.add(flat([o] + [o + V(np.cos(t), np.sin(t)) * s * r for t in a]), hexcol(0x87A07E))
            pg.add([stroke([o, o + V(np.cos(t), np.sin(t)) * s * r * 0.9], s * 0.007, "tip") for t in a[1:-1:3]], hexcol(0x5C7A5C))
        for x, y, l, d, c, spot in ((-0.08, 0.60, 0.62, 1, hexcol(0xCE6A3A), K.paper), (0.1, 0.34, 0.5, -1, ink(0.85), ink(0.5))):
            t = np.linspace(0, 1, 13)
            q = np.stack([x * w + d * (0.5 - t) * l * s * 0.9, y * h + 0.16 * l * s * np.sin(t * 4.2 + (0.6 if d > 0 else 2.4))], 1)
            wide = l * s * np.interp(t, (0, 0.08, 0.3, 0.6, 0.86, 1), (0.05, 0.16, 0.25, 0.19, 0.07, 0.06))
            T_ = norm(np.gradient(q, axis=0))
            N = np.stack([-T_[:, 1], T_[:, 0]], 1)
            z = np.zeros((13, 1))
            e, b = q[-1], T_[-1]
            sd = N[-1]
            pg.add([flat([e - b * 0.02 * s, e + b * l * s * 0.24 + sd * l * s * k * 0.17, e + b * l * s * 0.12]) for k in (-1, 1)] + [flat([q[i] + N[i] * k * wide[i] * 0.4, q[i] + N[i] * k * (wide[i] * 0.5 + l * s * 0.1) + T_[i] * l * s * 0.11, q[i + 2] + N[i + 2] * k * wide[i + 2] * 0.4]) for i, k in ((3, 1), (3, -1), (7, 1), (7, -1))], c * 0.6 + K.paper * 0.4)
            p = sheet([np.hstack([q - N * wide[:, None] / 2, z]), np.hstack([q + N * wide[:, None] / 2, z])], (0, 0, 1))
            pg.add(p, c)
            pg.add([disc(l * s * r, 8, *(q[i] + N[i] * k * wide[i])) for i, r, k in ((4, 0.05, 0.15), (7, 0.04, -0.12), (9, 0.028, 0.1))], spot)
            pg.add([disc(l * s * 0.022, 6, *(q[1] + N[1] * k * wide[1] * 0.42)) for k in (-1, 1)], T.ink)
            pg.add([stroke([q[0] + N[0] * k * wide[0] * 0.4, q[0] - T_[0] * l * s * 0.05 + N[0] * k * l * s * 0.09], l * s * 0.012) for k in (-1, 1)], c * 0.7)
        _seal(pg, -w * 0.36, h * 0.9, s * 0.1)
    elif motif == "cat":  # a black cat on a wall looks at the moon, or at the moth before it
        pg.add(disc(s * 0.27, 26, w * 0.12, h * 0.68), hexcol(0xE9CF92))
        y = h * 0.2
        pg.add(box(w, y, 0, skip="-z").move(0, y / 2, 0), hexcol(0xB9AE97))
        pg.add([box(w / 4.4, s * 0.05, 0, skip="-z").move((i - 2) * w / 4 + 0.01 * w, y, 0) for i in range(5)], hexcol(0x59645F))
        l, o = min(s * 0.85, h * 0.5), V(-w * 0.12, y + s * 0.02)
        q = lambda *a: [o + V(a_, b_) * l for a_, b_ in a]
        pg.add([flat(q((-0.2, 0), (-0.25, 0.14), (-0.2, 0.32), (-0.1, 0.48), (-0.05, 0.6), (0.12, 0.6), (0.14, 0.4), (0.18, 0.2), (0.2, 0))), disc(l * 0.145, 14, *q((0.04, 0.66))[0]), flat(q((-0.1, 0.72), (-0.09, 0.9), (0.02, 0.79))), flat(q((0.06, 0.79), (0.16, 0.9), (0.18, 0.71)))], ink(0.97))
        pg.add(stroke(q((-0.18, 0.06), (-0.38, -0.02), (-0.42, -0.24), (-0.3, -0.3), (-0.27, -0.2)), l * 0.06, "ink", 4), ink(0.97))
        m = V(w * 0.27, h * 0.86)
        pg.add([flat([m, m + (-s * 0.07, s * 0.05), m + (-s * 0.06, -s * 0.03)]), flat([m, m + (s * 0.05, s * 0.07), m + (s * 0.07, -s * 0.0)])], T.lilac)
        pg.add([stroke([m + (-s * 0.01, -s * 0.025), m + (s * 0.012, s * 0.03)], s * 0.013)], T.soot)
    elif motif == "lotus":
        for x, y, r, k in ((-0.22, 0.42, 0.25, 0.45), (0.25, 0.3, 0.2, 0.62), (0.05, 0.14, 0.24, 0.8)):
            o = V(x * w, y * h)
            pg.add(stroke([o, o + (w * 0.03, -h * 0.25), (o[0] - w * 0.01, 0)], s * 0.016, "even"), ink(k))
            pg.add(disc(s * r, 16, *o, 0.55), ink(k) * V(0.85, 1.05, 0.9))
            pg.add([stroke([o + (0, s * r * 0.1), o + V(np.cos(t), np.sin(t) * 0.55) * s * r * 0.92], s * 0.008, "tip") for t in np.arange(9) * TAU / 9], ink(min(1, k + 0.2)))
        for x, y, r in ((0.02, 0.72, 0.2), (-0.32, 0.62, 0.09)):
            o = V(x * w, y * h)
            pg.add(stroke([o, o + (w * 0.05, -h * 0.3), o + (w * 0.02, -h * 0.55)], s * 0.013, "even"), hexcol(0x6B7F5C))
            for k, (n, c) in enumerate(((5, hexcol(0xD48E98)), (4, hexcol(0xE6B0B2)), (3, hexcol(0xF0CBC8)))):
                pg.add([_leaf(*(o - (0, s * r * 0.35)), PI / 2 + t, s * r * (1.35 - 0.1 * k), 0.52) for t in np.linspace(-1, 1, n) * (1.15 - 0.33 * k)], c)
        f = V(w * 0.26, h * 0.87)
        pg.add([stroke([f, f + (s * 0.17, s * 0.06)], s * 0.013)] + [_leaf(*(f + (s * 0.03, s * 0.01)), a, s * 0.13, 0.22) for a in (0.95, 1.5, 3.9, 4.5)], hexcol(0x8A4A40))
        _seal(pg, -w * 0.36, h * 0.08, s * 0.1)
    else:
        raise KeyError(motif)


MOTIFS = ("mountains", "bamboo", "boat", "moon", "blossom", "crane", "carp", "cat", "lotus")


def scroll_painting(at, rng, motif="mountains", w=0.42, h=1.0, silk=K.sky, paper=K.paper, knob=T.lacquer, words=True):
    """a hanging scroll; the origin is its nail, the scroll reaches h + 0.13 m down and is w wide. 340-970 triangles.
    motif: one of MOTIFS (mountains bamboo boat moon blossom crane carp cat lotus)"""
    at.add(rod((0, 0, -0.01), (0, 0.004, 0.03), 0.005, 5), "metal", K.iron)
    cord(at, [(-w * 0.32, -0.1, 0.012), (0, 0, 0.018), (w * 0.32, -0.1, 0.012)], 0.0025, T.madder, 3)
    s = Tilt(at, (0, -0.1, 0.0), 0.0, 0, rng.uniform(-0.012, 0.012))
    s.add(rod((-w / 2 - 0.006, 0, 0.012), (w / 2 + 0.006, 0, 0.012), 0.009, 6), "wood", K.timber)
    s.add(sheet([[(x * w / 2, y, 0.012 + 0.006 * (y < -h * 0.9) * 1.0) for x in (-1, 0, 1)] for y in (-h, -h * 0.9, -h * 0.5, 0)], (0, 0, 1)), "cloth", tone(rng, silk))
    s.add(rod((-w / 2 - 0.028, -h, 0.018), (w / 2 + 0.028, -h, 0.018), 0.015, 8), "wood", K.timber)
    for k in (-1, 1):
        s.add(rod((k * (w / 2 + 0.012), -h, 0.018), (k * (w / 2 + 0.035), -h, 0.018), 0.018, 8), "wood", knob)
        s.add(sheet([[(k * w * 0.2 - 0.007, -h * 0.13, 0.017), (k * w * 0.2 + 0.007, -h * 0.13, 0.017)], [(k * w * 0.2 - 0.007, 0, 0.022), (k * w * 0.2 + 0.007, 0, 0.022)]], (0, 0, 1)), "cloth", silk * 0.55)
    pw, ph, low = w * 0.84, h * 0.68, -h * 0.84
    f = s.sub((0, low, 0))
    f.add(group([box(w, 0.012, 0, skip="-z").move(0, y, 0) for y in (-0.012, ph + 0.012)]).move(0, 0, 0.0135), "cloth", knob * 1.3)
    f.add(sheet([[(-pw / 2, 0, 0), (pw / 2, 0, 0)], [(-pw / 2, ph, 0), (pw / 2, ph, 0)]], (0, 0, 1)).move(0, 0, 0.0145), "paper", paper)
    pg = Page(f, pw, ph, 0.0172)                  # clear of the paper: houses lean, and large faces bend otherwise than small ones
    _paint(pg, rng, motif)
    if words and motif in ("mountains", "crane", "blossom"):
        x = {"mountains": 0.36, "crane": 0.38, "blossom": -0.36}[motif] * pw
        pg.add([sign(q, x, ph * 0.94 - i * pw * 0.12, pw * 0.09, 0.13) for i, q in enumerate(rng.permutation(list("山水春月人"))[:4 if motif != "crane" else 2])], T.ink)


def framed(at, rng, motif="boat", w=0.5, h=0.36, wood=K.timber, paper=K.paper):
    """a picture in a wooden frame; the origin is its middle on the wall, w x h with the frame. 200-770 triangles. motif: one of MOTIFS"""
    s = Tilt(at, (0, 0, 0), 0.03, 0, rng.uniform(-0.025, 0.025))
    for k in (-1, 1):
        s.add(box(w, 0.035, 0.026).move(0, k * (h / 2 - 0.0175), 0.014), "wood", tone(rng, wood))
        s.add(box(0.035, h, 0.024).move(k * (w / 2 - 0.0175), 0, 0.013), "wood", tone(rng, wood))
    s.add(sheet([[(-w / 2, -h / 2, 0.004), (w / 2, -h / 2, 0.004)], [(-w / 2, h / 2, 0.004), (w / 2, h / 2, 0.004)]], (0, 0, 1)), "cloth", K.linen)
    pw, ph = w - 0.11, h - 0.11
    f = s.sub((0, -ph / 2, 0))
    f.add(sheet([[(-pw / 2, 0, 0.005), (pw / 2, 0, 0.005)], [(-pw / 2, ph, 0.005), (pw / 2, ph, 0.005)]], (0, 0, 1)), "paper", paper)
    _paint(Page(f, pw, ph, 0.006), rng, motif)


STARS = {  # figures on a unit square: the plough, the hunter, a fish, a crane, a kite
    "plough": ([(0, .75), (.2, .8), (.38, .7), (.55, .6), (.6, .3), (.95, .28), (1, .58)], [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (5, 6), (6, 3)]),
    "hunter": ([(.2, 1), (.75, .95), (.4, .55), (.5, .52), (.6, .49), (.25, .05), (.85, .0)], [(0, 1), (0, 2), (1, 4), (2, 3), (3, 4), (2, 5), (4, 6)]),
    "fish": ([(0, .5), (.3, .8), (.7, .62), (1, .9), (1, .2), (.7, .45), (.3, .2)], [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (5, 6), (6, 0)]),
    "crane": ([(0, .9), (.2, .7), (.5, .5), (.8, .2), (1, .0), (.35, .05), (.9, .85)], [(0, 1), (1, 2), (2, 3), (3, 4), (2, 5), (2, 6)]),
    "kite": ([(.5, 1), (.1, .6), (.9, .6), (.5, .3), (.4, .1), (.55, -.05)], [(0, 1), (0, 2), (1, 3), (2, 3), (1, 2), (3, 4), (4, 5)])}


def star_chart(at, rng, w=1.0, h=0.95, cloth=T.night, gold=T.gold, glow=0.12):
    """the sky on dark blue cloth, circles and constellations in gold, hanging from a rod; the origin is the nail, h + 0.1 m down. 1100 triangles"""
    cord(at, [(-w * 0.38, -0.09, 0.012), (0, 0, 0.02), (w * 0.38, -0.09, 0.012)], 0.003)
    at.add(rod((-w / 2 - 0.05, -0.09, 0.014), (w / 2 + 0.05, -0.09, 0.014), 0.011, 7), "wood", K.timber)
    for k in (-1, 1):
        at.add(sphere(0.018, 7, 5).move(k * (w / 2 + 0.055), -0.09, 0.014), "metal", K.brass, wear=0.3)
    f = at.sub((0, -0.09 - h, 0.012))
    x = np.linspace(-0.5, 0.5, 13) * w
    y = np.array([0, 0.02, 0.5, 1]) * h
    edge = lambda u, v: 0.012 * np.sin(u / w * 7) * (v < h * 0.01)
    f.add(sheet([[(a, b + edge(a, b), 0) for a in x] for b in y], (0, 0, 1)), "cloth", cloth * 1.3)
    f.add(group([stroke([(a, 0.012), (a + rng.uniform(-0.004, 0.004), -0.045)], 0.007) for a in np.linspace(-0.49, 0.49, 34) * w]), "rope", gold * 0.8)
    pg = Page(f, w, h, 0.0012, glow=glow)
    R, o = min(w, h) * 0.45, V(0, h * 0.52)
    t = np.linspace(-1, 1, 14)
    band = np.stack([t * R * 0.97, 0.35 * R * np.sin(t * 1.6) + 0.1 * R], 1)
    wide = R * (0.17 + 0.05 * np.sin(t * 9)) * np.sqrt(np.clip(1.02 - t * t, 0, 1))
    pg.add(sheet([np.column_stack([band[:, 0], band[:, 1] - wide, 0 * t]) + (0, o[1], 0), np.column_stack([band[:, 0], band[:, 1] + wide, 0 * t]) + (0, o[1], 0)], (0, 0, 1)), cloth * 1.3 + V(0.035, 0.045, 0.06), glow=0)
    pg.add([circle(R, 0.006, 40, *o), circle(R * 1.045, 0.003, 40, *o), circle(R * 0.62, 0.0028, 32, *o), circle(R * 0.27, 0.0028, 22, *o)] +
           [stroke([o + V(np.cos(a), np.sin(a)) * R * 0.27, o + V(np.cos(a), np.sin(a)) * R], 0.0018, "even") for a in np.arange(12) * TAU / 12 + 0.1], gold * 0.6)
    line, dot = [], []
    for k, (q, e) in enumerate(STARS.values()):
        a = k * TAU / 5 + 0.5
        c, z = o + V(np.cos(a), np.sin(a)) * R * 0.62, R * 0.44
        tw = rng.uniform(-0.4, 0.4)
        q = (np.array(q) - 0.5) @ np.array([[np.cos(tw), np.sin(tw)], [-np.sin(tw), np.cos(tw)]]) * z + c
        line += [stroke([q[i], q[j]], 0.0042, "even") for i, j in e]
        dot += [disc(rng.uniform(0.007, 0.012), 6, *p, turn=0.3) for p in q]
    pg.add(line, gold)
    small = [(a, r) for a, r in zip(rng.uniform(0, TAU, 60), R * np.sqrt(rng.uniform(0, 0.96, 60)))]
    pg.add([disc(rng.uniform(0.0022, 0.0045), 4, o[0] + np.cos(a) * r, o[1] + np.sin(a) * r) for a, r in small], gold)
    star = lambda r, n, c: flat([c + V(np.cos(i * PI / n + PI / 2), np.sin(i * PI / n + PI / 2)) * r * (0.42 if i % 2 else 1) for i in range(2 * n)])
    pg.add(dot + [star(R * 0.1, 4, o)], hexcol(0xF4E3B0), glow=min(1, glow * 2.5))
    for x_, y_, c in ((-1, 1, "日"), (1, 1, "月"), (-1, -1, "水"), (1, -1, "火")):
        q = V(x_ * w * 0.43, h * 0.52 + y_ * h * 0.41)
        pg.add([sign(c, *q, 0.05, 0.13), circle(0.036, 0.003, 14, *q)], gold)


def _island(rng, o, r, n=15, squash=0.8):
    a = np.arange(n) * TAU / n
    f = rng.uniform(0, 6, 3)
    k = r * (1 + 0.2 * np.sin(a * 2 + f[0]) + 0.13 * np.sin(a * 3 + f[1]) + 0.1 * np.sin(a * 5 + f[2]))
    return np.stack([o[0] + np.cos(a) * k, o[1] + np.sin(a) * k * squash], 1)


def _chart(pg, rng):
    """islands, a dotted way, a wind rose, a ship and something large that swims"""
    w, h = pg.w, pg.h
    s = min(w, h)
    pg.wash([(x, h * 0.97) for x in np.linspace(-0.47, 0.47, 5) * w], h * 0.03, hexcol(0xB9C9BC), hexcol(0xA3BCB6))
    pg.add([stroke([(x, 0), (x, h)], s * 0.004, "even") for x in np.linspace(-0.47, 0.47, 6) * w] + [stroke([(-w / 2, y), (w / 2, y)], s * 0.004, "even") for y in np.linspace(0.03, 0.97, 5) * h], hexcol(0x8FA8A2))
    spots = [((-0.3, 0.68), 0.17), ((0.05, 0.34), 0.12), ((0.33, 0.72), 0.11), ((-0.36, 0.2), 0.085), ((0.12, 0.8), 0.055), ((-0.1, 0.55), 0.04)]
    isl = [_island(rng, (x * w, y * h), r * s) for (x, y), r in spots]
    grow = lambda P, k: (P - P.mean(0)) * k + P.mean(0)
    pg.add([flat(grow(P, 1.28)) for P in isl], hexcol(0xC9D6C6))
    pg.add([flat(grow(P, 1.07)) for P in isl], T.soot)
    pg.add([flat(P) for P in isl], hexcol(0xD9C08C))
    pg.add([flat(grow(P, 0.62)) for P in isl[:4]], hexcol(0x9BA56E))
    pg.add([flat([p + (-q, 0), p + (q, 0), p + (q * 0.1, q * 1.7)]) for (x, y), r in spots[:3] for q in (s * r * 0.3,) for p in (V(x * w - q * 0.8, y * h - q * 0.4), V(x * w + q * 0.7, y * h - q * 0.7))], hexcol(0x6B6A55))
    way = curve(np.array([(-0.2, 0.62, 0), (-0.12, 0.42, 0), (0.02, 0.5, 0), (0.18, 0.5, 0), (0.3, 0.64, 0)]) * (w, h, 0), 7)[:, :2]
    pg.add([stroke([a, a + (b - a) * 0.6], s * 0.014, "even") for a, b in zip(way[:-1], way[1:])], T.madder)
    e = way[-1] + (s * 0.02, s * 0.03)
    pg.add([stroke([e - (k * s * 0.035, s * 0.035), e + (k * s * 0.035, s * 0.035)], s * 0.018) for k in (-1, 1)], T.madder)
    c, r = V(0.36 * w, 0.24 * h), s * 0.15
    pg.add(circle(r * 0.72, s * 0.007, 20, *c), T.soot)
    for k, col in ((0, T.soot), (1, T.madder)):
        pg.add([flat([c, c + V(np.cos(a + (0.4 if k else -0.4)), np.sin(a + (0.4 if k else -0.4))) * r * 0.25, c + V(np.cos(a), np.sin(a)) * r]) for a in np.arange(4) * PI / 2], col)
    b = V(0.17 * w, 0.6 * h)
    pg.add(flat([b + (-s * 0.06, 0), b + (-s * 0.035, -s * 0.03), b + (s * 0.035, -s * 0.03), b + (s * 0.065, s * 0.008)]), hexcol(0x6A4A34))
    pg.add([flat([b + (-s * 0.035, s * 0.008), b + (s * 0.03, s * 0.008), b + (s * 0.045, s * 0.08), b + (-s * 0.02, s * 0.09)])], K.paper)
    m = V(-0.12 * w, 0.15 * h)  # here be somebody
    a = np.linspace(0, PI, 8)
    pg.add([flat([m + V(dx + np.cos(t) * q, np.sin(t) * q * 1.1) * s for t in a]) for dx, q in ((0, 0.055), (0.13, 0.042), (0.23, 0.03))] + [stroke(np.array([(-0.08, 0), (-0.1, 0.09), (-0.15, 0.12), (-0.18, 0.09)]) * s + m, s * 0.035, "even", 3)], hexcol(0x4F7A78))
    pg.add(disc(s * 0.008, 5, *(m + V(-0.155, 0.118) * s)), K.paper)


def sea_chart(at, rng, w=0.95, h=0.65, wall=True, paper=hexcol(0xDCC898)):
    """a chart of islands with a dotted way, a wind rose and a sea serpent. 660 triangles.
    wall=True: pinned to the wall, the origin is the middle. wall=False: unrolled on a table, its ends curling, two stones on it"""
    up = lambda x, y: (0.004 + 0.02 * np.clip((np.abs(x) / w - 0.38) / 0.12, 0, 1) ** 2) if wall else 0.002 + 0 * x
    f = at.sub((0, -h / 2, 0)) if wall else lying(at).sub((0, -h / 2, 0))
    x = np.linspace(-0.5, 0.5, 9) * w
    f.add(sheet([[(a, y + rng.uniform(-0.004, 0.004), up(a, y)) for a in x] for y in np.linspace(0, h, 6)], (0, 0, 1)), "paper", paper)
    g = f.sub((0, h * 0.06, 0))
    _chart(Page(g, w * (0.84 if wall else 0.88), h * 0.88, 0.0025, up), rng)
    if wall:
        for k in (-1, 1):
            for y in (0.04, 0.96):
                f.add(sphere(0.009, 6, 4).move(k * w * 0.36, y * h, 0.007), "metal", K.brass, wear=0.3)
    else:
        for k in (-1, 1):
            a = np.linspace(0, 2.2 * PI, 12)
            q = np.stack([k * (w / 2 + np.sin(a) * (0.02 - 0.0015 * a)), 0.022 - np.cos(a) * (0.02 - 0.0015 * a)], 1)
            at.add(sheet([[(x_, y_, z) for x_, y_ in q] for z in (-h / 2, h / 2)], (0, 1, 0)), "paper", paper * 0.92)
        at.add(pebble(0.034, 5, (1.2, 0.6, 1)).move(-w * 0.4, 0.018, h * 0.36), "stone", K.foot)
        at.add(pebble(0.03, 8, (1.2, 0.6, 1)).move(w * 0.4, 0.016, -h * 0.33), "stone", K.foot)


def calendar(at, rng, w=0.26, h=0.46, day="十二", board=T.madder):
    """a tear-off calendar with the phases of the moon; the origin is its nail, 0.5 m down. 300 triangles"""
    cord(at, [(-w * 0.3, -0.045, 0.008), (0, 0, 0.012), (w * 0.3, -0.045, 0.008)], 0.002, C.cord, 3)
    s = Tilt(at, (0, -0.04, 0), 0, 0, rng.uniform(-0.03, 0.03))
    s.add(box(w, h, 0.01, skip="-z").move(0, -h / 2, 0.006), "wood", board)
    f = s.sub((0, -h * 0.95, 0))
    pw, ph = w * 0.86, h * 0.72
    f.add(box(pw, ph, 0.016, skip="-z").move(0, ph / 2, 0.018), "paper", K.paper)
    f.add(sheet([[(-pw / 2, 0.0, 0.034), (0, 0, 0.032), (pw / 2, 0.025, 0.055)], [(-pw / 2, ph * 0.4, 0.0275), (0, ph * 0.4, 0.0275), (pw / 2, ph * 0.4, 0.029)]], (0, 0, 1)), "paper", K.paper * 1.03)
    t = Page(f, pw, h * 0.92, 0.0122)
    t.add([sign("月", 0, h * 0.86, 0.05, 0.13)] + [stroke([(k * 0.04, h * 0.86), (k * 0.09, h * 0.86)], 0.006) for k in (-1, 1)], T.gold)
    pg = Page(f, pw, ph, 0.027)
    pg.add([sign(c, 0, ph * (0.8 - 0.26 * i), w * 0.32, 0.15) for i, c in enumerate(day[:2])], T.ink)
    pg.z = 0.0355
    q = [((i - 3) * pw * 0.125, ph * (0.31 - 0.1 * j)) for j in range(2) for i in range(7)]
    pg.add([disc(0.0105, 10, *p) for p in q], T.soot)
    pg.add([flat([p + V(np.cos(a), np.sin(a)) * 0.0085 for a in np.linspace(-PI / 2, PI / 2, 7)] + [p + V(np.cos(a) * 0.0085 * k, np.sin(a) * 0.0085) for a in np.linspace(PI / 2, -PI / 2, 7)[1:-1]]) for i, p in enumerate(map(np.array, q)) for k in (1 - 2 * (i / 13),) if i > 0], K.paper * 1.1)


# ---------------------------------------------------------------- what hangs from beams and pegs


def herbs(at, rng, l=0.34, color=None, bloom=None):
    """a bunch of herbs drying head down from its string. 290 triangles. bloom: colour of the flowers, or None"""
    color = [T.herb, T.sage, hexcol(0x8C8450)][rng.integers(3)] if color is None else color
    cord(at, [(0, 0, 0), (0, -0.09, 0)], 0.0028, seg=3)
    at.add(lathe([(0.013, -0.018), (0.019, 0), (0.013, 0.018)], 7).move(0, -0.1, 0), "rope", C.cord)
    at.add(lathe([(0.012, 0), (0.02, 0.045), (0, 0.05)], 6).move(0, -0.1, 0), "rope", color * 0.9)
    st, lv = [], []
    for i in range(11):
        a, o = i * 2.4, 0.16 + 0.2 * np.sqrt(i / 11)
        ll = l * rng.uniform(0.72, 1.0)
        d = V(np.sin(a) * o, -1, np.cos(a) * o)
        q = V(0, -0.1, 0) + d * ll * np.array([0, 0.5, 1])[:, None] - V(0, 0, 0)
        st.append(tube(q, 0.0022, 3, caps=False))
        for t, z in ((0.35, 0.045), (0.55, 0.06), (0.72, 0.06), (0.86, 0.05), (1.0, 0.045)):
            b, yaw = q[0] + (q[2] - q[0]) * t, rng.uniform(0, 6)
            lv.append(flat([(0, 0), (0.013, -z * 0.4), (0, -z), (-0.013, -z * 0.4)]).rot_x(-rng.uniform(0.4, 1.0)).rot_y(yaw).at(b))
        if bloom is not None:
            at.add(icosphere(0).scale(0.011, 0.016, 0.011).at(q[2]), "cloth", tone(rng, bloom, 0.2))
    at.add(group(st), "rope", color * 0.7)
    at.add(group(lv), "cloth", dapple(color, 0.35, 0.06, rng.uniform(0, 9)))


def garlic(at, rng, n=11):
    """a plait of garlic, 0.5 m. 970 triangles"""
    l = 0.09 + 0.036 * n
    y = np.linspace(0, -l, 9)
    for k in (0, 1):
        at.add(tube(np.stack([np.sin(y * 45 + k * PI) * 0.007, y, np.cos(y * 45 + k * PI) * 0.006 + 0.012], 1), 0.008, 5), "rope", K.straw)
    for i in range(n):
        a = [-0.9, 0.9, 0.0][i % 3] + rng.uniform(-0.2, 0.2)
        r = rng.uniform(0.024, 0.03)
        p = lathe([(0, -r * 0.8), (r * 0.7, -r * 0.62), (r, 0), (r * 0.7, r * 0.6), (r * 0.25, r * 1.1), (r * 0.16, r * 1.9)], 8, 2)
        b = np.arctan2(p.pos[:, 0], p.pos[:, 2])
        k = 0.5 + 0.5 * np.cos(b * 5)
        p.pos = p.pos * np.stack([0.93 + 0.1 * k, 1 + 0 * k, 0.93 + 0.1 * k], 1)
        c = tone(rng, hexcol(0xE9E1D2), 0.06) * (1 - (0.16 * (1 - k))[:, None] * V(0.7, 1.2, 0.6))
        at.add(smooth_normals(p).rot_x(0.35).rot_y(a).at((np.sin(a) * 0.036, -0.1 - 0.036 * i, 0.012 + np.cos(a) * 0.024)), "plaster", c)


def chillies(at, rng, n=40, l=0.5, color=T.chilli):
    """a string thick with dried chillies. 22 triangles each"""
    cord(at, [(0, 0, 0.012), (0, -l, 0.012)], 0.004)
    for i in range(n):
        a, t = i * 2.4 + rng.uniform(-0.3, 0.3), (i + 0.5) / n
        z = rng.uniform(0.06, 0.085)
        d = V(np.sin(a), 0, abs(np.cos(a)) * 0.8)
        o = V(0, -0.05 - (l - 0.05) * t, 0.012)
        at.add(tube([o + d * 0.006, o + d * z * 0.42 - V(0, z * 0.42, 0), o + d * z * 0.62 - V(0, z * 1.05, 0)], [0.008, 0.0105, 0.0008], 4, caps=False), "paint", tone(rng, color * 0.75 if rng.uniform() < 0.88 else T.persimmon, 0.3), wear=0.25)
        if i % 2:
            at.add(rod(o, o + d * 0.012 + V(0, 0.004, 0), 0.003, 3), "rope", T.herb)


def corn(at, rng, n=7):
    """cobs tied by their husks, 0.45 m. 80 triangles each"""
    cord(at, [(0, 0, 0.01), (0, -0.1, 0.01)], 0.005)
    for i in range(n):
        a, y = [-1.0, 1.0, 0.0][i % 3] + rng.uniform(-0.2, 0.2), -0.09 - 0.07 * (i // 3) - 0.02 * (i % 3)
        f = Tilt(at, (np.sin(a) * 0.022, y, 0.012 + np.cos(a) * 0.022), -0.22, a)
        l = rng.uniform(0.15, 0.18)
        p = lathe([(0.012, 0), (0.025, -l * 0.15), (0.0255, -l * 0.5), (0.017, -l * 0.88), (0, -l)], 9, 2)
        q = p.pos
        c = tone(rng, T.corn if rng.uniform() < 0.8 else T.plum, 0.12)
        f.add(p, "paint", c * (0.8 + 0.25 * (np.arange(p.count) % 2))[:, None], wear=0.6)
        for k in range(4):
            b = k * PI / 2 + 0.4
            f.add(sheet([[(-0.012, 0.045, 0.004), (0.012, 0.045, 0.004)], [(-0.017, -0.01, 0.022), (0.017, -0.01, 0.022)], [(-0.004, -l * rng.uniform(0.3, 0.55), 0.034), (0.004, -l * 0.4, 0.034)]], (0, 0, 1)).rot_y(b), "cloth", tone(rng, hexcol(0xCDBE8C), 0.12))


def persimmons(at, rng, n=6, step=0.075):
    """peeled persimmons drying on a string, white with their own sugar. 70 triangles each"""
    cord(at, [(0, 0, 0.0), (0, -0.05 - step * n, 0.0)], 0.0025, seg=3)
    for i in range(n):
        s = rng.choice([-1, 1]) * 0.012
        r = rng.uniform(0.024, 0.029)
        p = lathe([(0, -r * 1.1), (r * 0.6, -r * 0.9), (r, -r * 0.1), (r * 0.75, r * 0.55), (r * 0.2, r * 0.7)], 8, 2)
        k = np.clip(0.5 + 0.5 * np.sin(p.pos[:, 0] * 170 + i) * np.sin(p.pos[:, 1] * 130), 0, 1)[:, None] * 0.4
        o = V(s, -0.08 - step * i, 0)
        at.add(p.at(o), "paint", tone(rng, T.persimmon, 0.15) * (1 - k) + T.cream * k, wear=0.8)
        at.add(group([flat([(0, 0), (0.007, 0.005), (0.02, 0), (0.007, -0.005)]).rot_z(j * PI / 2) for j in range(4)]).rot_x(-PI / 2).at(o + (0, r * 0.74, 0)), "paint", hexcol(0x7A6A44), wear=1)


HUNG = {"herbs": herbs, "garlic": garlic, "chillies": chillies, "corn": corn, "persimmons": persimmons}


def drying(at, a, b, rng, what=("herbs", "garlic", "chillies", "corn", "persimmons", "herbs"), pole=True):
    """a pole (or a rope) from a to b with food and herbs drying on it, hanging 0.5 m down. 200-600 triangles for each piece.
    what: herbs garlic chillies corn persimmons"""
    a, b = V(*a), V(*b)
    n = len(what)
    q = hang(a, b, 0.0 if pole else 0.07, 2 * n)
    at.add(tube(q, 0.014 if pole else 0.006, 6), "wood" if pole else "rope", K.bamboo if pole else C.cord)
    d = b - a
    for i, k in enumerate(what):
        o = q[2 * i + 1] + rng.uniform(-0.02, 0.02) * norm(d)
        f = at.sub(o + V(0, -0.005, 0), np.arctan2(-d[2], d[0]) + rng.uniform(-0.2, 0.2))
        if k == "herbs":
            herbs(f, rng, rng.uniform(0.28, 0.36), bloom=[None, T.lilac, T.corn, T.pink][rng.integers(4)])
        elif k == "persimmons":
            for x in (-0.05, 0.04):
                persimmons(f.sub((x, 0, 0)), rng, rng.integers(4, 7))
        else:
            HUNG[k](f, rng)


def robe(at, rng, color=K.blue, trim=K.linen, sash=T.madder, l=1.0, w=0.4):
    """a long robe with crossed collar and wide sleeves hanging from a peg (the origin); 0.8 m wide, l + 0.05 down. 460 triangles"""
    f = rng.uniform(0, 6)
    X = lambda u, v: u * (w * 0.42 + w * 0.2 * v + 0.02 * np.clip(0.5 - np.abs(v - 0.48) * 4, 0, 1) * -1.6)
    Y = lambda u, v: -0.045 - 0.07 * np.abs(u) ** 1.3 * (1 - v) - l * v
    Z = lambda u, v: 0.02 + (0.075 + 0.03 * v) * np.sqrt(np.clip(1 - u * u, 0, 1)) + 0.016 * np.sin(u * 8 + f) * v**0.7 + 0.008 * np.sin(u * 17 + f * 2) * v
    u, v = np.meshgrid(np.linspace(-1, 1, 13), np.linspace(0, 1, 8))
    P = np.stack([X(u, v), Y(u, v) - (v == 1) * 0.015 * np.sin(u * 5 + f), Z(u, v)], -1)
    shade = 0.82 + 0.18 * np.sin(u * 8 + f)
    at.add(sheet(P, (0, 0, 1)), "cloth", (np.asarray(color)[None] * shade.ravel()[:, None]))
    at.add(sheet(P[-2:] * [1.005, 1, 1.03] + (0, 0.0, 0.002), (0, 0, 1)), "cloth", trim)
    for k in (-1, 1):  # sleeves, empty, falling from the shoulder
        t = np.linspace(0, 1, 5)
        path = np.stack([k * (w * 0.25 + 0.15 * np.sin(t * 1.5)), -0.115 - 0.5 * t**1.15, 0.05 + 0.02 * t], 1)
        R = 0.05 + 0.075 * t
        q = tube(path, R, 9, caps=False, oval=(0.45, 1.0), up=(0, 0, 1))
        at.add(q, "cloth", np.asarray(color) * (0.95 + 0.1 * rng.uniform(-1, 1)))
        q = tube(path[-1:] + np.array([[0, 0.05, 0], [0, -0.008, 0]]) * [1, 1, 1], [0.123, 0.13], 9, caps=False, oval=(0.47, 1.0), up=(0, 0, 1))
        at.add(q, "cloth", trim)
    on = lambda uu, vv, e: np.stack([X(uu, vv), Y(uu, vv), Z(uu, vv) + e], -1)
    vn = np.linspace(0, 0.17, 4)  # what one sees between the two sides: the shirt under it
    at.add(sheet([on(-0.3 * (1 - vn / 0.17), vn, 0.004), on(0.3 * (1 - vn / 0.17), vn, 0.004)], (0, 0, 1)), "cloth", K.linen * 0.55)
    for k, e, end in ((1, 0.007, 0.36), (-1, 0.013, 1.0)):  # the collar: one side over the other
        t = np.linspace(0, end, 8)
        uu, vv = k * (-0.32 + 0.98 * t**1.1), 0.44 * t
        a, b = on(uu - 0.12, vv, e), on(uu + 0.12, vv, e)
        a[0, 1] += 0.016
        b[0, 1] += 0.016
        at.add(sheet([a, b], (0, 0, 1)), "cloth", trim)
    uu = np.linspace(-1.0, 1.0, 9)
    at.add(sheet([on(uu, 0 * uu + 0.51, 0.013), on(uu, 0 * uu + 0.44, 0.013)], (0, 0, 1)), "cloth", sash)
    for x, z in ((0.1, 0.24), (0.16, 0.2)):
        q = on(np.array([x, x + 0.03, x + 0.02]), np.array([0.47, 0.47 + z * 0.5, 0.47 + z]), 0.02)
        at.add(sheet([q - (0.012, 0, 0), q + (0.012, 0, 0)], (0, 0, 1)), "cloth", sash * 0.9)
    at.add(tube([(0, -0.05, 0.03), (0, -0.01, 0.03), (0, 0.0, 0.05), (0, -0.05, 0.07)], 0.004, 4), "cloth", trim)


def straw_hat(at, rng, r=0.23, color=K.straw, wall=True, band=T.madder):
    """a pointed straw hat. wall=True: hangs by its string, the origin is the peg. wall=False: lies on the table or floor. 280 triangles"""
    n = 6
    prof = [(r * (1 - i / n) + 0.004, r * 0.55 * (i / n) ** 0.9 + (0.006 if i % 2 else 0)) for i in range(n)] + [(0, r * 0.56)]
    p = lathe([(r * 0.985, -0.004)] + prof, 18, 1.2)
    a = np.arctan2(p.pos[:, 0], p.pos[:, 2])
    p.pos[:, 1] += 0.012 * np.sin(a * 2 + 1) * (np.hypot(p.pos[:, 0], p.pos[:, 2]) / r) ** 2
    f = Tilt(at, (0, -r * 0.62, 0.022), PI / 2 - 0.12, 0, 0) if wall else at.sub((0, 0.004, 0))
    k = np.hypot(p.pos[:, 0], p.pos[:, 2]) / r
    f.add(p, "rope", color * (0.82 + 0.25 * (np.round(k * n) % 2))[:, None])
    q = np.array([1.0, 0.82]) * r
    f.add(lathe([(r * 0.36, r * 0.375), (r * 0.27, r * 0.475)], 14), "cloth", band)
    if wall:
        for k in (-1, 1):
            cord(at, [(0, 0, 0.03), (k * r * 0.5, -r * 0.35, 0.02)], 0.003, band)
    else:
        cord(at, curve([(r * 0.9, 0.012, 0.05), (r * 1.15, 0.004, 0.1), (r * 1.0, 0.004, 0.2), (r * 1.25, 0.004, 0.22)], 3), 0.003, band)


def straw_cape(at, rng, w=0.5, l=0.75, color=K.thatch):
    """a fisherman's rain cape of straw, shaggy, hanging from its peg. 730 triangles"""
    for j, (y0, ll, r) in enumerate(((-0.3, 0.45, 1.0), (-0.12, 0.38, 0.92), (0.0, 0.26, 0.72))):
        n = 34
        a = np.linspace(-1, 1, n)
        jag = rng.uniform(0.75, 1.05, n) * np.where(np.arange(n) % 2, 1, 0.72)
        top, W = r * w * 0.3 if j == 2 else r * w * 0.42, r * w / 2
        rows = []
        for t, m in ((0, 0), (0.5, 0), (0.75, 0), (1.0, 1)):
            x = top + (W - top) * t**0.7
            yy = (y0 - ll * t * (jag if m else 1)) * l / 0.75 - 0.05 * np.abs(a) ** 2 * (1 - t) - 0.03
            rows.append(np.stack([np.sin(a * 1.45) * x, yy, 0.02 + np.cos(a * 1.45) * (0.08 + 0.05 * t) + 0.022 * j + 0.006 * (np.arange(n) % 2) * t], 1))
        c = np.concatenate([np.tile(color * (0.55 + 0.45 * t), (n, 1)) * (1 + 0.35 * (np.arange(n) % 2 - 0.5))[:, None] for t in (0.35, 0.7, 0.9, 1.15)])
        q = sheet(np.stack(rows), (0, 0, 1), np.stack([np.repeat(np.array([0, 0.5, 0.75, 1])[:, None] * ll * 0.25, n, 1), np.broadcast_to(a * 1.6, (4, n))], -1))
        at.add(q, "rope", c)
    q = curve([(-w * 0.2, -0.05, 0.085), (-0.05, -0.015, 0.115), (0.05, -0.015, 0.115), (w * 0.2, -0.05, 0.085)], 3)
    at.add(tube(q, 0.016, 5), "rope", color * 0.7)
    cord(at, [(0, -0.02, 0.1), (0.02, -0.14, 0.15), (0.0, -0.26, 0.155)], 0.005)
    cord(at, [(0, -0.02, 0.1), (-0.03, -0.12, 0.15), (-0.035, -0.2, 0.155)], 0.005)


def bag(at, rng, color=T.jade, trim=K.ochre):
    """a cloth shoulder bag on its strap, 0.65 m down. 140 triangles"""
    y, w, h = -0.36, 0.13, 0.27
    for k in (-1, 1):
        q = np.array([(0, 0.0, 0.05), (k * w * 0.55, y * 0.5, 0.04), (k * w * 0.9, y, 0.035)])
        at.add(sheet([q - (0.014, 0, 0), q + (0.014, 0, 0)], (0, 0, 1)), "cloth", trim)
    u, v = np.meshgrid(np.linspace(-1, 1, 7), np.linspace(0, 1, 5))
    P = np.stack([u * w * (1 + 0.12 * v), y - v * h + 0.02 * np.abs(u) ** 2 * v - 0.015 * (1 - u * u) * (1 - v), 0.02 + 0.055 * (1 - u**4) * np.sin(0.5 + v * 2.2)], -1)
    at.add(sheet(P, (0, 0, 1)), "cloth", color)
    at.add(sheet(P[:3] * [1.02, 1, 1.0] + (0, 0.0, 0.008), (0, 0, 1)), "cloth", color * 0.75)
    pg = Page(at.sub((0, y - h, 0)), w * 2, h, 0, lambda a, b: 0.032 + 0.055 * (1 - (a / w) ** 4) * np.sin(0.5 + (1 - b / h) * 2.2))
    pg.add([d for q in ((-0.04, 0.17), (0.045, 0.19), (0.005, 0.16)) for d in _bloom(*q, 0.02)], trim)


def pegs(at, rng, what=("robe", "hat", "cape", "bag"), step=0.52, wood=K.timber, colors=(K.blue, T.jade, T.madder)):
    """a board with pegs and what hangs on them; the origin is its middle on the wall (put it 1.5 to 1.7 m up). 110-1710 triangles with all four.
    what: robe hat cape bag scarf, or None for an empty peg"""
    n = len(what)
    at.add(box(step * n, 0.075, 0.022).move(0, 0, 0.011), "wood", wood)
    for i, q in enumerate(what):
        x = (i - (n - 1) / 2) * step
        at.add(rod((x, -0.004, 0.02), (x, 0.022, 0.085), 0.011, 6), "wood", wood * 1.3)
        f = at.sub((x, 0.01, 0.01))
        c = colors[i % len(colors)]
        if q == "robe":
            robe(f, rng, c, sash=colors[(i + 2) % len(colors)] if len(colors) > 2 else T.madder)
        elif q == "hat":
            straw_hat(f, rng)
        elif q == "cape":
            straw_cape(f, rng)
        elif q == "bag":
            bag(f, rng, c)
        elif q == "scarf":
            for k, l in ((-1, 0.55), (1, 0.72)):
                y = np.linspace(0, -l, 6)
                q_ = np.stack([k * (0.02 + 0.03 * np.sin(-y * 3)), y + 0.015, 0.07 + 0.015 * np.sin(y * 7 + k) - 0.03 * (y < -0.1)], 1)
                f.add(sheet([q_ - (0.032, 0, 0), q_ + (0, 0, 0.012), q_ + (0.032, 0, 0)], (0, 0, 1)), "cloth", c)
                f.add(sheet([q_[-1:] + [(-0.033, 0.05, 0.014), (0, 0.05, 0.016), (0.033, 0.05, 0.014)], q_[-1:] + [(-0.033, 0.02, 0.014), (0, 0.02, 0.016), (0.033, 0.02, 0.014)]], (0, 0, 1)), "cloth", K.linen)


def _shoe(at, l, w, color, inside, sole, tall=0.0):
    """toe towards the viewer"""
    a = np.linspace(0, TAU, 15)[:-1]
    foot = np.stack([np.sin(a) * w / 2 * (1 + 0.16 * np.cos(a)), 0 * a, np.cos(a) * l / 2], 1)
    hole = np.stack([np.sin(a) * w * 0.33, 0 * a, np.cos(a) * l * 0.29 - l * 0.17], 1)
    at.add(loft([foot * 1.03, foot * 1.03 + (0, 0.014, 0)]), "rope", sole)
    up = 0.5 - 0.5 * np.cos(a)  # 0 at the toe, 1 at the heel
    top = hole + np.stack([0 * a, 0.046 + 0.022 * up + tall, 0 * a], 1)
    mid = foot * 0.5 + hole * 0.5
    at.add(loft([foot * 0.99 + (0, 0.013, 0), foot * 0.97 + np.stack([0 * a, 0.034 + 0.012 * up, 0 * a], 1), mid * [1.12, 0, 1.06] + np.stack([0 * a, 0.047 + 0.012 * up, 0 * a], 1), top]), "cloth", color)
    at.add(loft([top, top * [0.86, 1, 0.9] + (0, 0.004, 0)]), "cloth", inside * 0.9)
    q = top * [0.86, 0, 0.9]
    at.add(Part(np.vstack([[q.mean(0)], q]) + (0, 0.022, 0), np.tile([0, 1.0, 0], (15, 1)), np.zeros((15, 2)), [(0, 1 + i, 1 + (i + 1) % 14) for i in range(14)]), "cloth", inside * 0.25)


def shoes(at, rng, what=("cloth", "clogs"), step=0.24, l=0.2, colors=(T.cobalt, T.madder, T.soot)):
    """pairs of shoes side by side, toes to the viewer, one never quite straight. what: cloth, small, boots, clogs, sandals. 260-430 triangles a pair"""
    for i, q in enumerate(what):
        c = tone(rng, colors[i % len(colors)])
        for k in (-1, 1):
            f = at.sub(((i - (len(what) - 1) / 2) * step + k * 0.05, 0, rng.uniform(-0.025, 0.025)), k * 0.08 + rng.uniform(-0.2, 0.2) * (k > 0))
            if q in ("cloth", "small"):
                s = 0.68 if q == "small" else 1.0
                _shoe(f, l * s, 0.075 * s, c, K.linen, K.linen * 0.8)
                f.add(sheet([[(-0.02 * s, 0.05, l * s * 0.3), (0.02 * s, 0.05, l * s * 0.3)], [(-0.02 * s, 0.056, l * s * 0.19), (0.02 * s, 0.056, l * s * 0.19)]], (0, 1, 0.3)), "cloth", K.ochre)
            elif q == "boots":
                _shoe(f, l * 1.05, 0.085, hexcol(0x6B5A48), K.linen, T.soot, 0.13)
                f.add(lathe([(0.034, 0), (0.044, 0.012), (0.043, 0.035), (0.032, 0.045)], 10, 2).scale(0.8, 1, 1.35).move(0, 0.16, -l * 0.17), "cloth", K.linen)
            else:
                wood = tone(rng, K.pale if q == "clogs" else K.straw)
                a = np.linspace(0, TAU, 13)[:-1]
                s = flat(np.stack([np.sin(a) * 0.04, np.cos(a) * l * 0.52], 1) )
                y = 0.05 if q == "clogs" else 0.014
                f.add(s.rot_x(-PI / 2).move(0, y, 0), "wood" if q == "clogs" else "rope", wood)
                P = np.stack([np.sin(a) * 0.04, 0 * a, -np.cos(a) * l * 0.52], 1)
                f.add(loft([P + (0, y - 0.014, 0), P + (0, y, 0)]), "wood" if q == "clogs" else "rope", wood * 0.9)
                if q == "clogs":
                    for z in (-0.045, 0.04):
                        f.add(box(0.078, 0.038, 0.018).move(0, 0.019, z), "wood", wood * 0.85)
                for j in (-1, 1):
                    f.add(tube(curve([(0, y, l * 0.27), (j * 0.026, y + 0.017, l * 0.1), (j * 0.038, y - 0.004, -l * 0.1)], 3), 0.0065, 4, caps=False), "cloth", c)


# ---------------------------------------------------------------- to sit and sleep on, and who sleeps there


def cushion(at, rng, r=0.24, h=0.09, color=T.madder, square=False, trim=K.ochre):
    """a seat cushion with a dent and a button, round or square, 2 r wide. 440 triangles"""
    p = lathe([(0, 0), (r * 0.86, 0), (r * 0.98, h * 0.3), (r, h * 0.5), (r * 0.95, h * 0.75), (r * 0.6, h * 1.02), (r * 0.25, h * 0.98), (0, h * 0.72)], 20, 3)
    a = np.arctan2(p.pos[:, 0], p.pos[:, 2])
    k = (np.abs(np.cos(a)) ** 7 + np.abs(np.sin(a)) ** 7) ** (-1 / 7) if square else 1 + 0.012 * np.cos(a * 10)
    p.pos = p.pos * np.stack([k, 1 + 0.05 * np.sin(a * 2 + rng.uniform(0, 6)), k], 1)
    at.add(smooth_normals(p), "cloth", dapple(tone(rng, color), 0.12, 0.2, rng.uniform(0, 9)))
    q = np.stack([np.sin(a := np.linspace(0, TAU, 21)[:-1]), 0 * a, np.cos(a)], 1) * r * 1.0
    if square:
        q = q * ((np.abs(np.cos(a)) ** 7 + np.abs(np.sin(a)) ** 7) ** (-1 / 7))[:, None]
    at.add(tube(q + (0, h * 0.48, 0), 0.006, 4, closed=True), "rope", trim)
    at.add(sphere(0.014, 6, 4).scale(1, 0.5, 1).move(0, h * 0.74, 0), "cloth", trim)


def cushions(at, rng, n=3, colors=(T.madder, T.jade, K.ochre, T.cobalt), r=0.23, floor=True):
    """a pile of seat cushions. 250 triangles each"""
    for i in range(n):
        cushion(at.sub((rng.uniform(-0.02, 0.02), 0.075 * i, rng.uniform(-0.02, 0.02)), rng.uniform(0, 1)), rng, r * rng.uniform(0.94, 1.03), 0.09, colors[i % len(colors)], False)
    if floor and n > 1:
        at.post((0, 0, 0), r, 0.08 * n)


def _fold(at, w, t, d, color, lining, rng, layers=3):
    """a thick cloth folded to and fro, its folds to the front"""
    r = t / layers / 2
    s = [(-d / 2, t)]
    for i in range(layers):
        y, z = t - (2 * i + 1) * r, 1 if i % 2 == 0 else 0
        s += [(d / 2 - r + np.cos(a) * r * 1.15, y + np.sin(a) * r) for a in np.linspace(PI / 2, -PI / 2, 5)]
        s += [(d / 2 - r * 1.5, y - r * 0.96)]
    s = np.array(s)
    x = np.linspace(-0.5, 0.5, 6) * w
    f = rng.uniform(0, 6)
    P = np.stack([np.stack([x, s[j, 1] + 0.008 * np.sin(x * 9 + f + s[j, 0] * 6) * min(1, s[j, 1] / t * 1.3), 0 * x + s[j, 0] + 0.006 * np.sin(x * 7 + j)], 1) for j in range(len(s))])
    q = sheet(P, lambda p: p - (0, t / 2, 0))
    at.add(q, "cloth", color)
    for k in (-1, 1):
        for i in range(layers):
            y = t - (2 * i + 1) * r
            e = [(k * w / 2, y + np.sin(a) * r * 0.97, d / 2 - r + np.cos(a) * r) for a in np.linspace(PI / 2, -PI / 2, 4)] + [(k * w / 2, y - r * 0.97, -d / 2), (k * w / 2, y + r * 0.97, -d / 2)]
            e = np.array(e)
            at.add(Part(np.vstack([[e.mean(0) + (k * 0.012, 0, 0)], e]), np.tile([k, 0, 0.0], (7, 1)), np.vstack([[0, 0], e[:, 1:]]), [(0, 1 + j, 1 + (j + 1) % 6)[:: -k] for j in range(6)]), "cloth", lining if i % 2 else np.asarray(color) * 0.9)


def quilt(at, rng, w=0.8, d=0.5, colors=(T.cobalt, T.madder, K.linen), pillow=True, flowers=True):
    """two quilts folded one on the other and a pillow, 0.8 x 0.5 m and 0.42 m high. 770 triangles. colors: lower, upper, lining"""
    _fold(at, w, 0.16, d, colors[0], colors[2], rng)
    _fold(at.sub((0.01, 0.158, -0.01), 0.03), w * 0.95, 0.13, d * 0.94, colors[1], colors[2], rng)
    if flowers:
        pg = Page(lying(at, (0, 0.29, 0), 0.03).sub((0, -d * 0.45, 0)), w * 0.9, d * 0.86, 0.007, kind="cloth", lift=0.0008)
        pg.add([q for i in range(5) for j in range(3) if (i + j) % 2 == 0 for q in _bloom((i - 2) * w * 0.19, (j + 0.5) * d * 0.28, 0.034, i)], colors[2])
        pg = Page(at.sub((0.01, 0.16, 0)), w * 0.9, 0.13, d * 0.47 + 0.004, kind="cloth", lift=0.0008)
    if pillow:
        p = tube([(-0.2, 0, 0), (-0.19, 0, 0), (-0.1, 0.004, 0), (0.1, 0, 0), (0.19, 0, 0), (0.2, 0, 0)], [0.02, 0.055, 0.07, 0.068, 0.055, 0.02], 11, oval=(0.8, 1.15))
        at.add(p.rot_y(0.12).move(0.0, 0.345, -0.06), "cloth", K.linen)
        for x in (-0.185, 0.185):
            at.add(tube([(x - 0.006, 0, 0), (x + 0.006, 0, 0)], 0.061, 11, caps=False, oval=(0.8, 1.15)).rot_y(0.12).move(0, 0.345, -0.06), "cloth", colors[1])
    at.solid((0, 0.17, 0), (w, 0.34, d))


COATS = ("ginger", "tabby", "black", "calico", "white", "siamese")


def cat(at, rng, coat="ginger", size=1.0, side=0, cell=0.0185):
    """a cat curled up asleep, its face and tail to the viewer, 0.36 m wide and 0.15 m high. 1890 triangles. coat: one of COATS.
    side: 1 looks to the right, -1 to the left, 0 leaves it to the cat"""
    flip = side or (-1 if rng.uniform() < 0.5 else 1)
    ball = lambda p, c, r, sq=(1, 1, 1): (np.linalg.norm((p - c) / sq, axis=1) - r) * min(sq)
    def mix(a, b, k):
        h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
        return b + (a - b) * h - k * h * (1 - h)
    A = np.radians(np.array([48, 80, 115, 150, 185, 220, 255, 285, 312]))
    R = np.array([0.082, 0.086, 0.088, 0.088, 0.088, 0.088, 0.09, 0.092, 0.095])
    W = np.array([0.071, 0.078, 0.079, 0.076, 0.073, 0.071, 0.067, 0.06, 0.047])
    spine = np.stack([np.sin(A) * R, W * 0.94 - 0.004, np.cos(A) * R], 1)
    head, look = V(-0.03, 0.073, 0.116), 0.45
    Rh = rot((0, 1, 0), look) @ rot((0, 0, 1), 0.16) @ rot((1, 0, 0), 0.12)
    B = np.radians(np.linspace(62, -58, 9))
    tail = np.stack([np.sin(B) * np.linspace(0.13, 0.172, 9), np.linspace(0.034, 0.021, 9), np.cos(B) * np.linspace(0.135, 0.176, 9)], 1)
    tail[-1] += (0.012, 0.004, 0.0)
    def pipe(p, q, r):
        best = np.full(len(p), 9.0)
        for a, b, ra, rb in zip(q[:-1], q[1:], r[:-1], r[1:]):
            t = np.clip(((p - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)
            best = np.minimum(best, np.linalg.norm(p - a - t[:, None] * (b - a), axis=1) - ra - (rb - ra) * t)
        return best
    def body(p):
        d = mix(pipe(p, spine, W), ball(p, V(0, 0.035, 0.0), 0.05), 0.02)
        d = mix(d, ball(p, V(0.094, 0.055, 0.066), 0.05, (1, 1.05, 1)), 0.03)  # haunch
        q = (p - head) @ Rh
        h = ball(q, V(0, 0, 0), 0.055, (1.08, 0.9, 0.95))
        h = mix(h, ball(q, V(0, -0.016, 0.039), 0.023, (1.15, 0.8, 0.9)), 0.018)
        d = mix(d, h, 0.012)
        d = mix(d, pipe(p, np.array([(-0.085, 0.03, 0.09), (-0.02, 0.022, 0.142), (0.026, 0.021, 0.146)]), np.array([0.024, 0.019, 0.018])), 0.008)  # a paw under the chin
        d = np.minimum(d, mix(pipe(p, tail, np.linspace(0.021, 0.015, 9)), d + 0.02, 0.004))
        return np.maximum(d, 0.001 - p[:, 1])
    p = surface(body, (-0.2, -0.02, -0.2), (0.21, 0.18, 0.21), cell, 2)
    p.idx = p.idx[p.pos[p.idx][:, :, 1].min(1) > 0.004]
    q = p.pos
    a = np.arctan2(q[:, 0], q[:, 2])
    hq = (q - head) @ Rh
    dh = ball(q, head, 0.055)
    on_head = dh < 0.012
    d_tail = pipe(q, tail, np.linspace(0.021, 0.015, 9))
    on_tail = (d_tail < 0.004) & ~on_head
    stripe = np.where(on_head, np.sin(hq[:, 0] * 260 + 1.5) * (hq[:, 1] > 0.018) * (np.abs(hq[:, 0]) < 0.034), np.where(on_tail, np.sin(a * 13), np.sin(a * 11 + 0.8 * np.sin(q[:, 1] * 40))))
    stripe = np.clip(stripe * 1.6 - 0.35, 0, 1)
    low = np.clip((0.045 - q[:, 1]) / 0.03, 0, 1) * ~on_tail
    muzzle = np.clip((0.034 - np.linalg.norm(hq - V(0, -0.02, 0.045), axis=1)) / 0.01, 0, 1) * on_head
    tip = np.clip((np.radians(-38) - a) / 0.15, 0, 1) * on_tail
    paw = (pipe(q, np.array([(-0.02, 0.022, 0.142), (0.026, 0.021, 0.146)]), np.array([0.021, 0.02])) < 0.004) & ~on_tail & ~on_head
    lerp = lambda c, d, k: c + (np.asarray(d) - c) * np.asarray(k, float)[:, None]
    white, one = hexcol(0xEDE6D8), np.ones((len(q), 1))
    if coat in ("ginger", "tabby"):
        c0, c1 = (hexcol(0xD98F4E), hexcol(0xA85A28)) if coat == "ginger" else (hexcol(0x9C948A), hexcol(0x4A4540))
        c = lerp(lerp(one * c0, c1, stripe), white, np.maximum.reduce([low * 0.45, muzzle, tip * (coat == "ginger"), paw * 0.9]))
    elif coat == "black":
        c = lerp(one * hexcol(0x2E2B2D), white, np.maximum(tip, paw * 0.95))
    elif coat == "calico":
        n = np.sin(q[:, 0] * 31 + 1) * np.sin(q[:, 2] * 27 + 0.6) + 0.5 * np.sin(q[:, 1] * 50 + q[:, 0] * 20)
        c = one * white
        c = lerp(c, hexcol(0xCE7E3C), np.clip((n - 0.12) * 9, 0, 1) * ~on_head)
        c = lerp(c, hexcol(0x3A3432), np.clip((-n - 0.3) * 9, 0, 1) * ~on_head)
        c = lerp(c, hexcol(0xCE7E3C), on_head * (hq[:, 0] > 0.008) * (hq[:, 1] > -0.004))
        c = lerp(c, hexcol(0x3A3432), on_head * (hq[:, 0] < -0.012) * (hq[:, 1] > 0.004))
        c = lerp(c, hexcol(0x3A3432), on_tail * 1.0)
    elif coat == "siamese":
        c = lerp(lerp(one * hexcol(0xDCCBB0), hexcol(0xB79A78), np.clip((q[:, 1] - 0.09) * 14, 0, 1)), hexcol(0x4E3A30), np.maximum.reduce([on_tail * 1.0, np.clip((0.045 - np.linalg.norm(hq - V(0, -0.008, 0.045), axis=1)) / 0.02, 0, 1) * on_head, paw * 1.0]))
    else:
        c = one * white
    c = c * (0.93 + 0.1 * np.sin(q[:, 0] * 90 + q[:, 2] * 70) * np.sin(q[:, 1] * 110))[:, None]
    f = Tilt(at, size=size)
    mirror = lambda part: part.scale(flip, 1, 1)
    f.add(mirror(p), "plaster", c)
    main = {"ginger": hexcol(0xC87E40), "tabby": hexcol(0x6E675F), "black": hexcol(0x2A2729), "calico": hexcol(0x3A3432), "siamese": hexcol(0x4E3A30)}.get(coat, white)
    on = lambda part: mirror(part.turn(Rh).at(head))
    for k in (-1, 1):
        cc = hexcol(0xCE7E3C) if coat == "calico" and k > 0 else main
        e = [V(k * 0.008, 0.04, 0.012), V(k * 0.054, 0.018, 0.006), V(k * 0.032, 0.026, -0.02), V(k * 0.046, 0.094, 0.004)]
        ear = Part(np.array([e[0], e[1], e[3], e[1], e[2], e[3], e[2], e[0], e[3]]), np.zeros((9, 3)), np.zeros((9, 2)), np.arange(9).reshape(3, 3) if k > 0 else np.arange(9).reshape(3, 3)[:, ::-1])
        t = ear.pos[ear.idx]
        ear.nrm[ear.idx.ravel()] = np.repeat(norm(norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])) + (0, 0.9, 0)), 3, 0)  # ears are thin and lit through
        f.add(on(ear), "plaster", cc)
        n = norm(np.cross(e[1] - e[0], e[3] - e[0])) * k
        m = (e[0] + e[1] + e[3]) / 3
        inn = np.array([m + (x - m) * 0.62 + n * 0.0012 for x in (e[0], e[1], e[3])])
        f.add(on(Part(inn, np.tile(norm(norm(n) + (0, 0.9, 0)), (3, 1)), np.zeros((3, 2)), [[0, 1, 2] if k > 0 else [0, 2, 1]])), "plaster", T.pink * 0.85)
        x = np.linspace(-1, 1, 5)  # shut eyes, content
        ex = k * 0.024 + x * 0.0135
        ey = 0.0035 - 0.0055 * (1 - x * x)
        ez = np.sqrt(np.maximum(1 - (ex / 0.0594) ** 2 - (ey / 0.0495) ** 2, 0)) * 0.0523 + 0.0015
        f.add(on(tube(np.stack([ex, ey, ez], 1), 0.0024, 4, caps=False)), "paint", T.ink if coat not in ("black", "siamese") else hexcol(0xB8A890), wear=1)
        for j in (-1, 0, 1):
            o = V(k * 0.018, -0.017 + 0.003 * j, 0.057)
            w0 = [o, o + V(k * 0.042, 0.006 * j + 0.003, 0.002)]
            f.add(on(sheet([np.array(w0) - (0, 0.0005, 0), np.array(w0) + (0, 0.0005, 0)], (0, 0, 1))), "paint", white, wear=1)
    f.add(on(flat([(-0.0065, 0.003), (0.0065, 0.003), (0, -0.0045)]).move(0, -0.0085, 0.0615)), "paint", hexcol(0xB8686A), wear=0.6)


def bird(at, rng, color=hexcol(0xD9B04A), size=1.0):
    """a small round songbird on its perch, looking to the right. 200 triangles"""
    f = Tilt(at, size=size)
    p = tube([(-0.034, 0.018, 0), (-0.024, 0.02, 0), (-0.004, 0.028, 0), (0.014, 0.04, 0), (0.026, 0.056, 0), (0.034, 0.062, 0)], [0.006, 0.016, 0.0235, 0.022, 0.0165, 0.006], 9)
    k = np.clip((0.03 - p.pos[:, 1:2] + p.pos[:, :1] * 0.8) / 0.02, 0, 1)
    f.add(p, "plaster", color * (1 - k) + T.cream * k)
    f.add(sheet([[(-0.024, 0.024, -0.005), (-0.024, 0.024, 0.005)], [(-0.075, 0.004, -0.008), (-0.075, 0.004, 0.008)]], (0, 1, 0)), "plaster", color * 0.45)
    for s in (-1, 1):
        f.add(flat([(0.012, 0.042), (-0.006, 0.044), (-0.042, 0.022), (-0.01, 0.024)]).move(0, 0, 0.0245).scale(1, 1, s), "plaster", color * 0.5)
        f.add(sphere(0.0027, 5, 4).move(0.031, 0.06, s * 0.0115), "paint", T.ink)
        f.add(rod((0.0, 0.008, s * 0.006), (0.002, -0.002, s * 0.006), 0.0012, 3), "paint", T.persimmon)
    f.add(lathe([(0.0045, 0), (0, 0.014)], 5).rot_z(-PI / 2 - 0.1).move(0.036, 0.06, 0), "paint", T.persimmon)


def bird_cage(at, rng, drop=0.35, r=0.13, h=0.26, wood=K.bamboo, color=hexcol(0xD9B04A), guest=True):
    """a round bamboo cage hanging from its origin, a songbird inside; its floor is drop + 0.37 m down. drop=0: stands on a table instead. 1300 triangles"""
    y0 = -drop - 0.11 - h if drop else 0.0
    dome = r * 0.62
    at.add(lathe([(0, 0), (r * 1.04, 0), (r * 1.06, 0.028), (r * 0.98, 0.03), (0, 0.022)], 18, 0.6).move(0, y0, 0), "wood", wood * 0.7)
    n = 20
    for i in range(n):
        a = i * TAU / n
        d = V(np.sin(a), 0, np.cos(a))
        b = [d * r + V(0, y0 + 0.02, 0), d * r + V(0, y0 + h - dome, 0)] + [d * r * np.cos(t) + V(0, y0 + h - dome + np.sin(t) * dome, 0) for t in (0.45, 0.9, 1.4)]
        at.add(tube(b, 0.002, 3, caps=False), "wood", wood)
    for y in (0.36, 0.72):
        at.add(tube([V(np.sin(a) * r, y0 + (h - dome) * y / 0.72, np.cos(a) * r) for a in np.linspace(0, TAU, 19)[:-1]], 0.0035, 4, closed=True), "wood", wood * 0.8)
    at.add(lathe([(0.026, 0), (0.028, 0.01), (0.01, 0.02), (0.008, 0.035), (0, 0.04)], 8).move(0, y0 + h - 0.008, 0), "wood", wood * 0.7)
    q = [(0, y0 + h + 0.03, 0), (0, y0 + h + 0.05, 0), (0.02, y0 + h + 0.07, 0), (0.0, y0 + h + 0.095, 0), (-0.012, y0 + h + 0.08, 0)]
    at.add(tube(q, 0.004, 5), "metal", K.brass, wear=0.4)
    if drop:
        cord(at, [(0, 0, 0), (0, -drop - 0.015, 0)], 0.004)
    at.add(rod((-r * 0.97, y0 + 0.085, 0), (r * 0.97, y0 + 0.085, 0), 0.0045, 5), "wood", wood * 0.8)
    if guest:
        bird(at.sub((0.02, y0 + 0.091, 0), rng.uniform(-0.6, 0.6)), rng, color)
    cup(at.sub((-r * 0.62, y0 + 0.03, 0.03)), 0.022, 0.024, T.cobalt * 1.6, K.straw, 7)


def fish_bowl(at, rng, r=0.17, color=T.white, band=T.cobalt, n=2, floor=False):
    """a wide glazed bowl with water, goldfish and a lotus leaf, 0.36 m wide, 0.2 high. 890 triangles"""
    h = r * 1.05
    at.add(lathe([(r * 0.55, 0), (r * 0.6, h * 0.05), (r * 0.9, h * 0.35), (r, h * 0.68), (r * 0.93, h * 0.92), (r * 1.02, h * 0.98), (r * 1.0, h * 1.02), (r * 0.9, h * 0.97), (r * 0.9, h * 0.8)], 22, 0.8), "paint", color)
    prof = lambda y: np.interp(y, np.array([0.35, 0.68, 0.92]) * h, np.array([0.9, 1.0, 0.93]) * r) + 0.0012
    a = np.linspace(0, TAU, 34)
    for y0, y1 in ((h * 0.86, h * 0.89), (h * 0.3, h * 0.32)):
        q = lambda y: np.stack([np.sin(a) * prof(y), 0 * a + y, np.cos(a) * prof(y)], 1)
        at.add(sheet([q(y0), q(y1)], lambda p: p * [1, 0, 1]), "paint", band)
    wave = np.stack([a * r, h * (0.56 + 0.1 * np.sin(a * 6 * 34 / 34))], 1)
    q = lambda e: np.stack([np.sin(a) * prof(wave[:, 1] + e), wave[:, 1] + e, np.cos(a) * prof(wave[:, 1] + e)], 1)
    at.add(sheet([q(-0.004), q(0.006)], lambda p: p * [1, 0, 1]), "paint", band)
    y = h * 0.83
    at.add(disc(r * 0.915, 22).rot_x(-PI / 2).move(0, y, 0), "paint", hexcol(0x2F5F5C))
    f = lying(at, (0, y + 0.001, 0))
    f.add(circle(r * 0.8, 0.002, 20), "paint", hexcol(0x7FA8A0))
    for i in range(n):
        g = at.sub((np.sin(i * 2.6 + 0.4) * r * 0.42, y, np.cos(i * 2.6 + 0.4) * r * 0.42), i * 2.6 + 0.4 + rng.uniform(-0.3, 0.3))
        c = [T.persimmon, T.cream, T.chilli][i % 3]
        g.add(tube([(0.045, 0, 0), (0.035, 0.001, 0), (0.012, 0.002, 0.002), (-0.012, 0.001, 0.0), (-0.03, 0, -0.003)], [0.004, 0.011, 0.0165, 0.012, 0.004], 8, oval=(0.55, 1)), "paint", c)
        t = lying(g, (0, 0.0022, 0))
        t.add(group([flat([(-0.026, 0), (-0.05, 0.022 * k), (-0.072, 0.016 * k), (-0.05, 0.004 * k)]) for k in (-1, 1)] + [flat([(0.018, 0.012 * k), (0.002, 0.032 * k), (-0.002, 0.012 * k)]) for k in (-1, 1)]), "paint", c * 0.6 + T.cream * 0.4)
        for k in (-1, 1):
            g.add(sphere(0.0035, 5, 3).move(0.037, 0.006, k * 0.007), "paint", T.ink)
    a = np.linspace(0.3, TAU - 0.3, 13)
    f.sub((-r * 0.42, r * 0.36, 0.002), 0).add(flat([(0, 0)] + [(np.cos(t) * r * 0.36, np.sin(t) * r * 0.36) for t in a]), "cloth", hexcol(0x4F7A44))
    f.sub((-r * 0.02, r * 0.66, 0.003), 0).add(flat([(0, 0)] + [(np.cos(t) * r * 0.2, np.sin(t) * r * 0.2) for t in a]), "cloth", hexcol(0x6A8F50))
    if floor:
        at.post((0, 0, 0), r, h)


# ---------------------------------------------------------------- toys and games


def _lay_on(part, r, y0=0.0, tall=1.0):
    """a flat part bent round a ball of radius r whose middle is at height y0: x, y are lengths from the point that looks at the viewer"""
    x, y = part.pos[:, 0] / r, part.pos[:, 1] / r
    rr = r + part.pos[:, 2]
    part.pos = np.stack([np.sin(x) * np.cos(y) * rr, np.sin(y) * rr * tall + y0, np.cos(x) * np.cos(y) * rr], 1)
    part.nrm = norm(part.pos - (0, y0, 0))
    return part


def tumbler(at, rng, r=0.06, color=T.madder, trim=T.corn):
    """a roly-poly old man who always gets up again, leaning a little, 0.15 m tall. 610 triangles"""
    f = Tilt(at, (0, 0, 0), rng.uniform(-0.06, 0.1), rng.uniform(-0.3, 0.3), rng.choice([-1, 1]) * rng.uniform(0.12, 0.2))
    f.add(lathe([(0, 0), (r * 0.6, r * 0.14), (r * 0.98, r * 0.62), (r, r * 1.0), (r * 0.8, r * 1.45), (r * 0.62, r * 1.62)], 16, 2), "paint", color, wear=0.15)
    f.add(lathe([(r * 1.0, r * 0.86), (r * 1.015, r * 0.88), (r * 1.015, r * 1.02), (r * 0.99, r * 1.04)], 16), "paint", trim, wear=0.15)
    hr, hy = r * 0.68, r * 2.0
    f.add(sphere(hr, 14, 8).move(0, hy, 0), "paint", T.skin, wear=0.15)
    on = lambda ps, col, e=0.0006: f.add(_lay_on(group(ps).move(0, 0, e), hr, hy), "paint", col, wear=0.4)
    on([disc(r * 0.1, 8, k * r * 0.38, -r * 0.16) for k in (-1, 1)], T.pink)
    on([stroke([(k * r * 0.12, r * 0.1), (k * r * 0.24, r * 0.17), (k * r * 0.36, r * 0.08)], r * 0.07) for k in (-1, 1)] + [stroke([(-r * 0.12, -r * 0.27), (0, -r * 0.33), (r * 0.12, -r * 0.27)], r * 0.06)], T.ink, 0.0008)
    on([flat([(0, -r * 0.1), (k * r * 0.2, -r * 0.09), (k * r * 0.46, -r * 0.34), (k * r * 0.14, -r * 0.19)]) for k in (-1, 1)] + [stroke([(k * r * 0.1, r * 0.3), (k * r * 0.3, r * 0.36)], r * 0.07) for k in (-1, 1)], T.white, 0.001)
    f.add(lathe([(r * 0.7, r * 2.24), (r * 0.72, r * 2.32), (r * 0.5, r * 2.56), (r * 0.2, r * 2.74), (0, r * 2.76)], 14, 1), "paint", color * 0.6, wear=0.15)
    f.add(sphere(r * 0.12, 6, 4).move(0, r * 2.8, 0), "paint", trim, wear=0.15)
    f.add(_lay_on(sign("大", 0, -r * 0.02, r * 0.56, 0.13).move(0, 0, r * 0.03), r * 0.97, r * 0.9, 0.9), "paint", trim, wear=0.3)


def kite(at, rng, w=0.8, color=T.cobalt, second=T.persimmon):
    """a paper swallow kite; the origin is its middle on the wall, 0.8 x 0.7 m. 240 triangles"""
    s = Tilt(at, (0, 0, 0.02), 0, 0, rng.uniform(-0.12, 0.12), size=w / 0.8)
    pg = Page(s.sub((0, -0.5, 0)), 1.2, 1.0, 0.0)
    q = lambda *a: [(k * x, y + 0.5) for x, y in a]
    for k in (-1, 1):
        wing = np.array([(0.04, 0.12), (0.2, 0.2), (0.36, 0.17), (0.4, 0.04), (0.3, -0.02), (0.05, -0.03)]) * (k, 1) + (0, 0.5)
        pg.add(flat(wing), color)
        pg.add([stroke(np.array([(0.1, 0.13), (0.22, 0.155), (0.34, 0.13)]) * (k, 1) + (0, 0.5), 0.028, "ink")], K.paper)
        pg.add([disc(0.04, 12, k * 0.27, 0.565)], second)
        pg.add([disc(0.021, 10, k * 0.27, 0.565)], K.paper)
        pg.add([flat(np.array([(0.0, -0.08), (0.05, -0.06), (0.2, -0.4), (0.09, -0.36)]) * (k, 1) + (0, 0.5))], color)
        pg.add([stroke(np.array([(0.04, -0.13), (0.13, -0.33)]) * (k, 1) + (0, 0.5), 0.02, "ink")], K.paper)
    pg.add(flat([(0, 0.71), (0.055, 0.68), (0.075, 0.6), (0.07, 0.48), (0.035, 0.38), (-0.035, 0.38), (-0.07, 0.48), (-0.075, 0.6), (-0.055, 0.68)]), color * 0.7)
    pg.add([flat([(0, 0.6), (0.045, 0.56), (0.045, 0.47), (0, 0.4), (-0.045, 0.47), (-0.045, 0.56)])], K.paper)
    pg.add([d for y in (0.53, 0.46) for d in _bloom(0, y, 0.024)], second)
    pg.add([disc(0.021, 10, k * 0.035, 0.645) for k in (-1, 1)], K.paper)
    pg.add([disc(0.011, 8, k * 0.035, 0.643) for k in (-1, 1)] + [flat([(-0.013, 0.625), (0.013, 0.625), (0, 0.6)])], T.ink)
    s.add(tube([(-0.38, 0.13, -0.006), (0, 0.16, -0.004), (0.38, 0.13, -0.006)], 0.004, 4), "wood", K.bamboo)
    cord(at, curve([(0, -0.02, 0.03), (0.1, -0.3, 0.05), (0.06, -0.46, 0.02), (0.16, -0.62, 0.015)], 4), 0.002, C.cord, 3)


def top(at, rng, r=0.035, colors=(T.madder, T.corn, T.jade), spinning=False):
    """a wooden spinning top lying on its side with its whip, or spinning. 360 triangles"""
    f = at if spinning else Tilt(at, (0, r * 0.84, 0), 0.0, rng.uniform(0, 6), 1.92)
    p = lathe([(0, 0), (r * 0.1, r * 0.1), (r * 0.5, r * 0.55), (r, r * 1.05), (r * 0.98, r * 1.25), (r * 0.65, r * 1.32), (r * 0.32, r * 1.36), (r * 0.12, r * 1.4), (r * 0.12, r * 1.9), (0, r * 1.92)], 14, 0.8)
    q = np.hypot(p.pos[:, 0], p.pos[:, 2]) / r
    c = np.where((q > 0.8)[:, None], colors[0], np.where((q > 0.4)[:, None], colors[1], colors[2]))
    f.add(p.move(0, 0 if spinning else -r * 1.1, 0), "paint", c, wear=0.4)
    if not spinning:
        at.add(rod((0.05, 0.006, 0.07), (0.2, 0.006, 0.02), 0.005, 5), "wood", K.bamboo)
        cord(at, curve([(0.05, 0.007, 0.07), (0.0, 0.003, 0.09), (-0.03, 0.003, 0.05), (0.01, 0.003, 0.045), (0.02, 0.003, 0.08), (-0.05, 0.003, 0.1)], 4), 0.002, C.cord, 3)


def toy_boat(at, rng, l=0.2, hull=T.madder, sail=K.paper, stand=True):
    """a carved boat with a ribbed sail, 0.2 m long and as tall. 140 triangles"""
    y0 = 0.02 if stand else 0.0
    t = np.linspace(-1, 1, 9)
    wide, up = l * 0.16 * (1 - np.abs(t) ** 2.6), 0.045 * (1 + 0.5 * t * t) * l / 0.2
    f = at.sub((0, y0, 0))
    f.add(sheet([np.stack([t * l / 2, up, k * wide], 1) if a == 1 else np.stack([t * l * (0.5 if a else 0.38), up * a * 0.6 + (0.02 * t**2 if a else 0), k * wide * 0.85 * a], 1) for k, a in ((-1, 1), (-1, 0.5), (1, 0.0), (1, 0.5), (1, 1))], lambda p: p - (0, 0.05, 0)), "paint", hull, wear=0.5)
    f.add(sheet([np.stack([t * l / 2, up - 0.008, k * wide * 0.97], 1) for k in (-1, 1)], (0, 1, 0)), "wood", K.pale)
    f.add(rod((-0.01, 0.03, 0), (-0.012, l * 0.98, 0), 0.0032, 5), "wood", K.timber)
    s = np.array([(-0.42, 0.27), (0.3, 0.27), (0.34, 0.5), (0.26, 0.78), (-0.2, 0.92), (-0.34, 0.6)]) * l * [0.8, 1]
    f.add(flat(s).rot_y(0.25).move(0, 0, 0.006), "paper", sail)
    f.add(group([stroke([(-0.33 * l * 0.9, y * l), (0.32 * l * 0.8, y * l + 0.004)], 0.003, "even") for y in (0.28, 0.42, 0.56, 0.7)]).move(0, 0, 0.0015).rot_y(0.25).move(0, 0, 0.006), "wood", K.bamboo * 0.8)
    f.add(flat([(-0.012, l * 0.97), (-0.012, l * 0.86), (-0.05, l * 0.91)]), "cloth", hull)
    if stand:
        for k in (-1, 1):
            at.add(box(0.008, 0.026, 0.05).move(k * l * 0.24, 0.013, 0), "wood", K.timber)


def paper_boat(at, rng, l=0.13, color=K.paper):
    """a folded paper boat. 10 triangles"""
    f = at.sub((0, 0, 0), rng.uniform(-0.5, 0.5))
    for k in (-1, 1):
        n = V(0, 0.2, k)
        f.add(sheet([[(-l / 2, l * 0.26, 0), (0, l * 0.22, k * l * 0.17), (l / 2, l * 0.26, 0)], [(-l * 0.27, 0, 0), (0, 0, k * l * 0.08), (l * 0.27, 0, 0)]], n), "paper", color * (1 if k > 0 else 0.85))
        f.add(sheet([[(-l * 0.2, l * 0.1, k * 0.002), (l * 0.2, l * 0.1, k * 0.002)], [(-0.001, l * 0.42, 0), (0.001, l * 0.42, 0)]], n), "paper", color * 0.93)


def toy_boats(at, rng, n=3, colors=(T.madder, T.cobalt, K.ochre)):
    """a small fleet, 0.5 m wide: carved boats and one of folded paper. 200 triangles each"""
    for i in range(n):
        f = at.sub(((i - (n - 1) / 2) * 0.17, 0, rng.uniform(-0.03, 0.03)), rng.uniform(-0.5, 0.5))
        if i == 1:
            paper_boat(f, rng)
        else:
            toy_boat(f, rng, rng.uniform(0.15, 0.21), colors[i % len(colors)], tone(rng, K.paper, 0.1))


def pinwheel(at, rng, r=0.115, h=0.36, colors=(T.persimmon, T.corn, T.jade, T.cobalt), pot=True):
    """a paper windmill on its stick, 0.45 m tall, standing in a cup (pot=False: only the stick, from the origin up). 200 triangles"""
    f = Tilt(at, (0, 0.0, 0), -0.05, rng.uniform(-0.3, 0.3), rng.uniform(-0.12, 0.12))
    f.add(rod((0, 0.004, 0), (0, h, 0), 0.004, 5), "wood", K.bamboo)
    w = Tilt(f, (0, h - 0.01, 0.012), 0, 0, rng.uniform(0, 1.5))
    for i in range(4):  # one vane each: a corner of the paper folded to the middle
        c, s = np.cos(i * PI / 2), np.sin(i * PI / 2)
        turn = lambda p: np.array([(c * x - s * y, s * x + c * y, z) for x, y, z in p])
        w.add(sheet([turn([(0, 0, 0.0), (r * 0.5, 0.0, 0.004), (r, 0, 0.004)]), turn([(0, 0, 0.012), (r * 0.45, r * 0.5, 0.03), (r * 0.96, r * 0.96, 0.006)])], (0, 0, 1)), "paper", colors[i % len(colors)])
        w.add(sheet([turn([(0, 0, 0.014), (r * 0.25, r * 0.18, 0.026)]), turn([(r * 0.02, r * 0.02, 0.016), (r * 0.42, r * 0.42, 0.031)])], (0, 0, 1)), "paper", colors[i % len(colors)] * 0.6 + K.paper * 0.4)
    w.add(sphere(0.009, 6, 4).move(0, 0, 0.018), "paint", T.madder)
    if pot:
        cup(at, 0.035, 0.07, T.white, T.soot)


def go_board(at, rng, w=0.42, h=0.24, moves=46, wood=C.beech * 0.8, bowls_too=True):
    """a go board on four short feet, a game under way, two bowls of stones; 0.42 x 0.45 m, for the floor (h=0.05 for a table). 1680 triangles"""
    d, t = w * 1.07, min(h * 0.55, 0.13)
    at.add(box(w, t, d, 0.004).move(0, h - t / 2, 0), "wood", wood)
    if h > 0.1:
        for x in (-1, 1):
            for z in (-1, 1):
                at.add(lathe([(0.018, 0), (0.034, (h - t) * 0.45), (0.022, h - t)], 8, 1).move(x * w * 0.36, 0, z * d * 0.36), "wood", wood * 0.75)
    f = lying(at, (0, h + 0.0008, 0))
    n, g = 13, w * 0.9 / 12
    q = (np.arange(n) - 6) * g
    f.add(group([stroke([(-6 * g, y * 1.07), (6 * g, y * 1.07)], 0.0022, "even") for y in q] + [stroke([(x, -6 * g * 1.07), (x, 6 * g * 1.07)], 0.0022, "even") for x in q] + [disc(0.0042, 5, q[a], q[b] * 1.07) for a in (3, 6, 9) for b in (3, 6, 9)]), "paint", T.ink, wear=1)
    spots, last = set(), [(3, 3), (9, 9)]
    for i in range(moves):
        for _ in range(9):
            o = last[rng.integers(len(last))]
            c = (int(np.clip(o[0] + rng.integers(-2, 3), 1, 11)), int(np.clip(o[1] + rng.integers(-2, 3), 1, 11)))
            if c not in spots:
                break
        if c in spots:
            continue
        spots.add(c)
        last.append(c if i % 9 else (int(rng.integers(2, 11)), int(rng.integers(2, 11))))
        at.add(lathe([(g * 0.46, 0.0), (g * 0.36, 0.0068), (0, 0.0088)], 7, 2).move(q[c[0]] + rng.uniform(-0.001, 0.001), h, q[c[1]] * 1.07), "paint", T.white * 0.97 if i % 2 else T.ink * 0.7, wear=0.2)
    if bowls_too:
        for k, c in ((-1, T.ink * 0.7), (1, T.white * 0.97)):
            b = at.sub((k * (w / 2 + 0.1), 0, 0.06 * k))
            b.add(lathe([(0.03, 0), (0.055, 0.02), (0.06, 0.045), (0.048, 0.07), (0.043, 0.07), (0.043, 0.05)], 12, 1), "wood", T.lacquer)
            for i in range(7):
                a = i * 2.4
                b.add(lathe([(0.012, 0), (0.007, 0.004), (0, 0.005)], 6, 2).move(np.sin(a) * 0.012 * np.sqrt(i), 0.052 + 0.006 * (i < 3), np.cos(a) * 0.012 * np.sqrt(i)), "paint", c, wear=0.2)
    if h > 0.12:
        at.solid((0, h / 2, 0), (w, h, d))


def abacus(at, rng, w=0.34, h=0.17, rods=9, wood=T.lacquer, bead=hexcol(0x8A5A36), up=False):
    """an abacus with some sum still on it, lying down (up=True: leaning against the wall behind it). 1420 triangles"""
    f = Tilt(at, (0, 0.002, 0.05), -0.32) if up else lying(at, (0, 0.012, 0)).sub((0, -h / 2, 0))
    for y in (0.006, h * 0.68, h - 0.006):
        f.add(box(w, 0.013, 0.024, skip="-z").move(0, y, 0), "wood", wood)
    for k in (-1, 1):
        f.add(box(0.014, h, 0.026, skip="-z").move(k * w / 2, h / 2, 0), "wood", wood)
    g = 0.0165
    for i in range(rods):
        x = -w / 2 + w * (i + 0.5) / rods
        f.add(rod((x, 0.01, 0), (x, h - 0.01, 0), 0.0018, 3), "wood", K.bamboo)
        k, five = rng.integers(0, 5), rng.integers(0, 2)
        ys = [0.02 + g * j + (h * 0.68 - 0.026 - 0.02 - g * 3) * (j >= 4 - k) for j in range(4)] + [h * 0.68 + 0.016 + (h * 0.32 - 0.036) * (1 - five)]
        for y in ys:
            f.add(lathe([(0.004, -g * 0.46), (0.0142, 0), (0.004, g * 0.46)], 7).move(x, y, 0), "wood", tone(rng, bead, 0.12))


def scales(at, rng, h=0.36, metal=K.brass, goods=T.herb):
    """a balance on its post, herbs in one pan, weights in the other and beside it; 0.42 m wide. 850 triangles"""
    at.add(box(0.2, 0.022, 0.11, 0.004).move(0, 0.011, 0), "wood", T.lacquer)
    at.add(lathe([(0.02, 0.022), (0.013, 0.05), (0.008, 0.08), (0.008, h * 0.9), (0.014, h * 0.92), (0.014, h), (0, h * 1.05)], 8, 0.8), "metal", metal, wear=0.35)
    a = -0.1
    c, s = np.cos(a), np.sin(a)
    x = np.linspace(-0.17, 0.17, 7)
    at.add(beam(np.stack([x * c, h * 0.96 + x * s + 0.012 * (1 - (x / 0.17) ** 2), 0 * x + 0.017], 1), 0.007, 0.012), "metal", metal, wear=0.35)
    for k in (-1, 1):
        o = V(k * 0.17 * c, h * 0.96 + k * 0.17 * s, 0.017)
        y = -0.19
        for j in range(3):
            b = j * TAU / 3 + 0.5
            at.add(rod(o, o + V(np.sin(b) * 0.06, y, np.cos(b) * 0.06), 0.0011, 3), "metal", metal * 0.7, wear=0.5)
        f = at.sub(o + V(0, y - 0.012, 0))
        f.add(lathe([(0, 0), (0.035, 0.002), (0.062, 0.014), (0.058, 0.014), (0, 0.005)], 14, 1), "metal", metal, wear=0.3)
        if k < 0:
            for j in range(12):
                f.add(flat([(0, 0), (0.009, 0.014), (0, 0.032), (-0.009, 0.014)]).rot_x(rng.uniform(-1.4, -0.6)).rot_y(j * 2.4).move(rng.uniform(-0.02, 0.02), 0.008, rng.uniform(-0.02, 0.02)), "cloth", tone(rng, goods, 0.3))
        else:
            f.add(_weight(0.013).move(0.01, 0.005, 0.008), "metal", metal * 0.8, wear=0.3)
            f.add(_weight(0.009).move(-0.018, 0.005, -0.005), "metal", metal * 0.8, wear=0.3)
    for j, r in enumerate((0.016, 0.013, 0.01, 0.0075)):
        at.add(_weight(r).move(-0.075 + 0.036 * j, 0.0, 0.085), "metal", metal * 0.8, wear=0.3)


def _weight(r):
    return lathe([(r, 0), (r, r * 1.5), (r * 0.85, r * 1.7), (r * 0.3, r * 1.75), (r * 0.42, r * 2.2), (0, r * 2.4)], 8, 0.8)


def sand_glass(at, rng, h=0.2, sand=hexcol(0xE0A860), wood=T.lacquer, full=0.45):
    """a sand glass between two boards on three little columns. full: how much sand is still above. 560 triangles"""
    r = h * 0.24
    for y in (0.0, h - 0.014):
        at.add(lathe([(0, 0), (r * 1.25, 0), (r * 1.25, 0.014), (0, 0.014)], 14, 0.6).move(0, y, 0), "wood", wood)
    for i in range(3):
        a = i * TAU / 3 + PI
        at.add(rod((np.sin(a) * r * 1.08, 0.01, np.cos(a) * r * 1.08), (np.sin(a) * r * 1.08, h - 0.01, np.cos(a) * r * 1.08), 0.004, 5), "wood", wood)
    m = h / 2
    half = np.array([(0.004, 0), (0.007, 0.05), (0.55, 0.42), (0.86, 0.68), (0.84, 0.86), (0.6, 0.93)]) * [r, m]
    half[0, 0] = 0.0045
    clear = hexcol(0xBFD6D2)
    for k, fill in ((1, full), (-1, 1 - full)):
        lvl = m * (0.12 + 0.62 * fill) if k > 0 else m * (0.93 - 0.62 * fill)
        y = np.sort(np.append(half[:, 1], [lvl - 1e-4, lvl + 1e-4]))
        q = np.stack([np.interp(y, half[:, 1], half[:, 0]), m + k * y], 1)[:: k]
        p = lathe(q, 14, 2)
        yy = (p.pos[:, 1] - m) * k
        is_sand = yy < lvl if k > 0 else yy > lvl
        at.add(p, "paint", np.where(is_sand[:, None], sand, clear), wear=np.where(is_sand, 0.5, 0.0))


# ---------------------------------------------------------------- instruments of the curious


def gear(r, teeth=14, t=0.008, spokes=5, bite=0.14):
    """a cog wheel in the plane z = 0, facing +z; back left out. 12 triangles a tooth"""
    a = np.arange(teeth * 4) * TAU / (teeth * 4)
    k = np.tile([1 - bite, 1.0, 1.0, 1 - bite], teeth)
    o = np.stack([np.cos(a), np.sin(a)], 1) * (r * k)[:, None]
    o, i = np.vstack([o, o[:1]]), np.stack([np.cos(a), np.sin(a)], 1) * r * 0.66
    i = np.vstack([i, i[:1]])
    lift = lambda p, z: np.column_stack([p, np.full(len(p), z)])
    out = sheet([lift(i, t), lift(o, t)], (0, 0, 1))
    out.merge(flat_sides(o, t, 1))
    out.merge(lathe([(r * 0.66, t), (r * 0.66, t * 0.2)], 12).rot_x(PI / 2).invert())
    for j in range(spokes):
        out.merge(box(r * 0.5, r * 0.11, t * 0.7, skip="-z-x+x").move(r * 0.42, 0, t * 0.4).rot_z(j * TAU / spokes))
    return out.merge(lathe([(r * 0.2, 0), (r * 0.2, t * 1.3), (r * 0.08, t * 1.35), (r * 0.08, t * 1.8), (0, t * 1.8)], 7).rot_x(PI / 2))


def flat_sides(o, t, s):
    d = np.roll(o[:-1], -1, 0) - o[:-1]
    n = norm(np.column_stack([d[:, 1], -d[:, 0]])) * s
    pos = np.stack([np.column_stack([o[:-1], 0 * n[:, :1]]), np.column_stack([o[1:], 0 * n[:, :1]]), np.column_stack([o[1:], 0 * n[:, :1] + t]), np.column_stack([o[:-1], 0 * n[:, :1] + t])], 1).reshape(-1, 3)
    k = np.arange(len(n))[:, None] * 4
    return Part(pos, np.repeat(np.column_stack([n, 0 * n[:, :1]]), 4, 0), pos[:, :2], np.vstack([k + [0, 1, 2], k + [0, 2, 3]]))


def gears(at, rng, n=5, metals=(K.brass, hexcol(0xC07A4A), T.steel, K.bronze)):
    """a handful of small cog wheels and a coil spring lying about, 0.25 m wide. 330-380 triangles each"""
    for i in range(n):
        r = rng.uniform(0.022, 0.045)
        a, d = i * 2.4, 0.055 * np.sqrt(i)
        f = lying(at, (np.sin(a) * d * 1.3, 0.001 + 0.009 * (i % 3), np.cos(a) * d), rng.uniform(0, 6))
        Tilt(f, x=rng.uniform(-0.06, 0.06)).add(gear(r, int(r * 420), 0.008, 4 if r < 0.03 else 5), "metal", metals[i % len(metals)], wear=0.25)
    t = np.linspace(0, 3.2 * TAU, 34)
    at.add(tube(np.stack([0.11 + np.sin(t) * (0.006 + 0.0011 * t), 0.003 + 0 * t, 0.06 + np.cos(t) * (0.006 + 0.0011 * t)], 1), 0.0016, 3), "metal", T.steel, wear=0.2)


def clockwork(at, rng, w=0.28, h=0.42, d=0.15, wood=K.timber, metal=K.brass):
    """a table clock with its face taken off: wheels, spring and pendulum show, the face leans beside it. 0.5 m wide, 2120 triangles"""
    at.add(box(w + 0.05, 0.035, d + 0.04, 0.005).move(0, 0.018, 0), "wood", wood)
    for k in (-1, 1):
        at.add(box(0.018, h, d).move(k * (w / 2 - 0.009), 0.035 + h / 2, 0), "wood", wood)
    at.add(box(w, h, 0.012, skip="-z").move(0, 0.035 + h / 2, -d / 2 + 0.006), "wood", wood * 0.55)
    y = 0.035 + h
    at.add(box(w + 0.04, 0.02, d + 0.03, 0.004).move(0, y + 0.01, 0), "wood", wood)
    x = np.linspace(-1, 1, 11)
    q = np.stack([np.stack([x * w / 2, y + 0.02 + 0.06 * (1 - x * x) ** 0.8, 0 * x + z], 1) for z in (-d / 2, d / 2)])
    at.add(sheet(q, (0, 1, 0)), "wood", wood)
    at.add(flat(np.vstack([q[1][:, :2], [(-w / 2, y + 0.02)]])[:-1]).move(0, 0, d / 2), "wood", wood * 0.8)
    f = at.sub((0, 0.035 + h * 0.62, -d / 2 + 0.03))
    for (gx, gy, z), r, c in (((0, 0.0, 0), 0.085, metal), ((0.07, 0.062, 0.018), 0.045, hexcol(0xC07A4A)), ((-0.066, 0.075, 0.03), 0.04, T.steel), ((-0.075, -0.045, 0.02), 0.038, metal * 0.8), ((0.05, -0.07, 0.034), 0.05, K.bronze)):
        f.add(gear(r, int(r * 280), 0.008, 5).rot_z(rng.uniform(0, 1)).move(gx, gy, z), "metal", c, wear=0.2)
    t = np.linspace(0, 3 * TAU, 30)
    f.add(tube(np.stack([np.sin(t) * (0.005 + 0.0014 * t), np.cos(t) * (0.005 + 0.0014 * t), 0 * t + 0.03], 1), 0.0018, 3), "metal", T.steel, wear=0.1)
    f.add(beam([(-w * 0.45, 0.1, 0.05), (w * 0.45, 0.1, 0.05)], 0.004, 0.014, (0, 1, 0)), "metal", metal * 0.8, wear=0.3)
    p = Tilt(at, (0, 0.035 + h * 0.5, 0.03), 0, 0, 0.16)
    p.add(rod((0, 0, 0), (0, -h * 0.33, 0), 0.003, 5), "metal", metal, wear=0.2)
    p.add(lathe([(0, -0.007), (0.033, 0), (0, 0.007)], 14, 0.4).rot_x(PI / 2).move(0, -h * 0.36, 0), "metal", metal, wear=0.15)
    g = Tilt(at, (w * 0.5 + 0.11, 0.0, d / 2 - 0.01), -0.3, -0.25, 0)  # the face
    r = 0.095
    g.add(lathe([(0, 0), (r, 0), (r, 0.006), (0, 0.006)], 22, 0.5).rot_x(PI / 2).move(0, r, 0), "paint", T.cream, wear=0.3)
    g.add(circle(r * 0.95, 0.004, 22, 0, r).move(0, 0, 0.0072), "metal", metal, wear=0.2)
    g.add(group([stroke([(np.sin(a) * r * 0.7, r + np.cos(a) * r * 0.7), (np.sin(a) * r * 0.86, r + np.cos(a) * r * 0.86)], 0.008 if i % 3 == 0 else 0.004, "even") for i, a in enumerate(np.arange(12) * TAU / 12)] +
                [stroke([(0, r), (-r * 0.02, r * 1.45)], 0.008, "tip"), stroke([(0, r), (-r * 0.36, r * 1.62)], 0.006, "tip")]).move(0, 0, 0.0075), "paint", T.ink, wear=0.5)


def _on_ball(at, ps, r, lon, lat, kind, color, e=0.001, **k):
    """flat parts laid on a ball round the origin of `at`, at a longitude and latitude"""
    p = group(ps)
    x, y = p.pos[:, 0] / r, p.pos[:, 1] / r
    p.pos = np.stack([np.sin(x) * np.cos(y), np.sin(y), np.cos(x) * np.cos(y)], 1) * (r + e)
    p.nrm = p.pos / (r + e)
    at.add(p.turn(rot((0, 1, 0), lon) @ rot((1, 0, 0), -lat)), kind, color, **k)


def _hoop(r, w, t=0.004, seg=30):
    """a flat ring round the y axis, w high"""
    return lathe([(r, -w / 2), (r + t, -w / 2), (r + t, w / 2), (r, w / 2), (r, -w / 2)], seg, 0.5)


def celestial_globe(at, rng, r=0.2, h=0.95, ball=T.night, gold=T.gold, wood=T.lacquer, floor=True):
    """the sky as a ball, dark blue with gold stars, turning in brass rings on a four-legged stand; h is its whole height, 0.55 m wide. 2400 triangles.
    r=0.11, h=0.34, floor=False makes one for a table"""
    y = h - r * 1.12
    f = Tilt(at, (0, y, 0), 0, 0, -0.41)
    f.add(sphere(r, 24, 14), "paint", dapple(ball * 1.4, 0.35, r * 0.7, rng.uniform(0, 9), T.cobalt * 0.7), wear=0.05)
    for lon, lat, s, k in ((0.35, 0.3, 0.95, "plough"), (-0.75, 0.15, 0.85, "hunter"), (0.2, -0.55, 0.8, "fish"), (1.5, 0.1, 0.9, "crane"), (-1.7, -0.3, 0.8, "kite"), (2.6, 0.2, 0.9, "hunter"), (-0.2, 0.95, 0.6, "kite")):
        q, e = STARS[k]
        q = (np.array(q) - 0.5) * r * s
        _on_ball(f, [stroke([q[i], (q[i] + q[j]) / 2, q[j]], r * 0.017, "even") for i, j in e], r, lon, lat, "paint", gold * 0.8, wear=0.4)
        _on_ball(f, [disc(r * rng.uniform(0.032, 0.05), 6, *p) for p in q], r, lon, lat, "paint", hexcol(0xF6E6B4), 0.0018, wear=0.4)
    for i in range(46):
        _on_ball(f, [disc(r * rng.uniform(0.01, 0.018), 4)], r, rng.uniform(0, TAU), np.arcsin(rng.uniform(-0.9, 0.95)), "paint", hexcol(0xF6E6B4), wear=0.4)
    f.add(tube([V(np.sin(a), 0, np.cos(a)) * r * 1.004 for a in np.linspace(0, TAU, 33)[:-1]], r * 0.009, 3, closed=True), "metal", gold, wear=0.2)
    f.add(_hoop(r * 1.06, r * 0.09, r * 0.04).rot_x(PI / 2), "metal", K.brass, wear=0.3)
    for k in (-1, 1):
        f.add(lathe([(r * 0.04, r * 0.98), (r * 0.04, r * 1.12), (0, r * 1.16)], 6).scale(1, k, 1), "metal", K.brass, wear=0.3)
    R = r * 1.32
    at.add(lathe([(r * 1.12, y - 0.012), (R, y - 0.012), (R, y + 0.006), (r * 1.12, y + 0.006), (r * 1.12, y - 0.012)], 24, 0.5), "wood", wood)
    at.add(group([stroke([(np.sin(a) * r * 1.2, np.cos(a) * r * 1.2), (np.sin(a) * r * 1.29, np.cos(a) * r * 1.29)], r * 0.015, "even") for a in np.arange(24) * TAU / 24]).rot_x(-PI / 2).move(0, y + 0.007, 0), "metal", gold, wear=0.2)
    for i in range(4):
        a = i * PI / 2 + PI / 4
        d = V(np.sin(a), 0, np.cos(a))
        at.add(tube(curve([d * R * 0.93 + V(0, y - 0.01, 0), d * R * 0.98 + V(0, y * 0.62, 0), d * R * 0.72 + V(0, y * 0.25, 0), d * R * 1.02 + V(0, 0.012, 0)], 3), [r * 0.09, r * 0.1, r * 0.1, r * 0.09, r * 0.08, r * 0.07, r * 0.065, r * 0.065, r * 0.07, r * 0.1], 6), "wood", wood)
        at.add(beam([(0, y * 0.27, 0), d * R * 0.74 + V(0, y * 0.27, 0)], r * 0.12, r * 0.1), "wood", wood)
    at.add(lathe([(0, y * 0.24), (r * 0.2, y * 0.26), (r * 0.16, y * 0.33), (r * 0.07, y * 0.4), (r * 0.1, y - r * 1.2), (0, y - r * 1.05)], 8, 0.9), "wood", wood)
    if floor:
        at.post((0, 0, 0), R, h)


def telescope(at, rng, h=1.15, l=0.72, pitch=0.5, wood=T.lacquer, metal=K.brass, floor=True):
    """a small telescope on a wooden tripod: the eyepiece towards the viewer at about h - 0.15 m, the glass up and away (-z). 840 triangles"""
    for i in range(3):
        a = i * TAU / 3 + PI
        d = V(np.sin(a), 0, np.cos(a))
        at.add(beam([d * 0.03 + V(0, h - 0.05, 0), d * 0.31 * h / 1.15 + V(0, 0, 0)], 0.028, 0.02, d), "wood", tone(rng, wood))
        at.add(rod((0, h * 0.42, 0), d * (0.31 * h / 1.15 * 0.58) + V(0, h * 0.42, 0), 0.004, 4), "metal", metal, wear=0.4)
    at.add(lathe([(0, h * 0.4), (0.012, h * 0.42), (0, h * 0.44)], 6), "metal", metal, wear=0.4)
    at.add(lathe([(0, h - 0.08), (0.05, h - 0.075), (0.05, h - 0.045), (0.02, h - 0.035), (0.016, h), (0, h)], 10, 0.7), "metal", metal, wear=0.3)
    f = Tilt(at, (0, h + 0.03, 0), -PI / 2 + pitch)  # its y runs along the tube
    for k in (-1, 1):
        f.add(box(0.008, 0.05, 0.075).move(k * 0.042, 0, 0.02), "metal", metal, wear=0.3)
    a, b = -l * 0.48, l * 0.52
    f.add(lathe([(0.026, a + 0.15), (0.033, 0), (0.039, b - 0.05)], 14, 1), "wood", wood * 1.5)
    f.add(lathe([(0.0, a), (0.02, a), (0.021, a + 0.02), (0.014, a + 0.03), (0.014, a + 0.09), (0.02, a + 0.095), (0.02, a + 0.15), (0.03, a + 0.152), (0.03, a + 0.175), (0.026, a + 0.18)], 12, 0.5), "metal", metal, wear=0.15)
    f.add(lathe([(0.037, b - 0.06), (0.045, b - 0.055), (0.046, b), (0.04, b), (0.038, b - 0.03)], 14, 0.5), "metal", metal, wear=0.15)
    for y in (-0.03, 0.03, 0.18):
        q = 0.033 + 0.012 * max(y, 0)
        f.add(lathe([(q, y - 0.007), (q + 0.005, y - 0.005), (q + 0.005, y + 0.005), (q, y + 0.007)], 14, 0.5), "metal", metal, wear=0.15)
    f.add(disc(0.039, 12).rot_x(-PI / 2).move(0, b - 0.03, 0), "paint", hexcol(0x33506A))
    f.add(disc(0.0135, 8).rot_x(PI / 2).move(0, a - 0.001, 0), "paint", T.ink)
    if floor:
        at.post((0, 0, 0), 0.24 * h / 1.15, h + 0.1)


def armillary(at, rng, r=0.13, metal=K.brass, wood=T.lacquer):
    """rings of brass, one in the other, round a small earth; r + 0.12 m to its middle, 2.2 r wide. 1220 triangles"""
    y = r * 1.05 + 0.12
    at.add(lathe([(0, 0), (r * 0.62, 0), (r * 0.6, 0.016), (r * 0.3, 0.024), (r * 0.14, 0.04), (0.009, 0.06), (0.014, 0.085), (0.008, 0.105), (0.012, y - r * 1.06), (0, y - r * 1.02)], 12, 0.7), "wood", wood)
    o = V(0, y, 0)
    for q, w, turn, c in ((1.0, 0.09, rot((1, 0, 0), PI / 2) @ rot((0, 0, 1), 0), metal), (0.94, 0.1, rot((0, 0, 1), 0.42), metal * 0.9), (0.87, 0.06, rot((0, 0, 1), 1.2) @ rot((1, 0, 0), 0.7), hexcol(0xC07A4A)), (0.8, 0.12, rot((0, 0, 1), 0.02) @ rot((1, 0, 0), 0.4), metal)):
        at.add(_hoop(r * q, r * w, r * 0.035, 26).turn(turn).at(o), "metal", c, wear=0.2)
    d = rot((0, 0, 1), 0.42) @ V(0, 1, 0)
    at.add(rod(o - d * r, o + d * r, r * 0.018, 4), "metal", metal, wear=0.2)
    at.add(sphere(r * 0.24, 10, 7).at(o), "paint", dapple(T.cobalt * 1.3, 0.5, r * 0.12, 2.0, T.sage), wear=0.2)
    at.add(sphere(r * 0.07, 7, 5).at(o + V(r * 0.5, r * 0.1, r * 0.35)), "metal", T.white, wear=0.1)


def magnifier(at, rng, r=0.042, metal=K.brass, wood=T.lacquer):
    """a reading glass lying down, 0.18 m long. 260 triangles"""
    f = lying(at, (0, 0.006, 0), rng.uniform(-0.8, 0.8))
    f.add(tube([(np.cos(a) * r, np.sin(a) * r, 0) for a in np.linspace(0, TAU, 17)[:-1]], 0.005, 5, closed=True), "metal", metal, wear=0.15)
    f.add(disc(r * 0.98, 16).move(0, 0, 0.0005), "paint", hexcol(0xC9DAD6))
    f.add(stroke([(-r * 0.6, r * 0.1), (-r * 0.4, r * 0.5), (0, r * 0.68)], 0.007).move(0, 0, 0.0015), "paint", T.white * 1.1)
    f.add(rod((0, -r, 0), (0, -r - 0.02, 0), 0.0045, 6), "metal", metal, wear=0.15)
    f.add(tube([(0, -r - 0.018, 0), (0, -r - 0.05, 0), (0, -r - 0.09, 0), (0, -r - 0.1, 0)], [0.006, 0.009, 0.0085, 0.004], 7), "wood", wood)


# ---------------------------------------------------------------- music


def zither(at, rng, l=1.15, h=0.36, body=T.lacquer, silk=T.cobalt, stand=True):
    """a seven-stringed zither on a low stand to kneel at, 1.15 m long, 0.42 m high. stand=False: only the zither, 5 cm high. 1170 triangles"""
    y0 = h if stand else 0.012
    if stand:
        for k in (-1, 1):
            f = at.sub((k * l * 0.33, 0, 0))
            for z in (-1, 1):
                f.add(tube(curve([(0, h - 0.03, z * 0.07), (0, h * 0.55, z * 0.105), (0, h * 0.2, z * 0.085), (0, 0.004, z * 0.12)], 3), 0.013, 6), "wood", K.timber)
            f.add(box(0.04, 0.026, 0.25).move(0, h - 0.016, 0), "wood", K.timber)
            f.add(box(0.02, 0.02, 0.18).move(0, h * 0.24, 0), "wood", K.timber)
        at.add(box(l * 0.66, 0.02, 0.02).move(0, h * 0.24, 0), "wood", K.timber)
        at.solid((0, h * 0.55, 0), (l * 0.9, h * 1.1, 0.24))
    u = np.array([0, 0.03, 0.1, 0.17, 0.2, 0.25, 0.33, 0.6, 0.78, 0.8, 0.84, 0.86, 0.97, 1.0])
    w = np.array([0.075, 0.09, 0.096, 0.095, 0.084, 0.086, 0.1, 0.09, 0.08, 0.07, 0.07, 0.077, 0.074, 0.06])
    a = np.linspace(-1, 1, 7)
    P = np.array([[((uu - 0.5) * l, y0 + 0.03 + 0.018 * (1 - x * x), x * ww) for x in a] for uu, ww in zip(u, w)])
    at.add(sheet(P, (0, 1, 0)), "paint", dapple(body * 0.62, 0.3, 0.3, rng.uniform(0, 9)), wear=0.12)
    for j, k in ((0, -1), (-1, 1)):
        e = P[:, j]
        at.add(sheet([e * [1, 1, 0.94] - (0, 0.03, 0), e], (0, 0, k)), "paint", body * 0.5, wear=0.12)
    for i, k in ((0, -1), (-1, 1)):
        at.add(sheet([P[i] * [1, 0, 0.94] + (0, y0, 0), P[i]], (k, 0, 0)), "paint", body * 0.5, wear=0.12)
    at.add(box(0.014, 0.012, 0.17).move(l * 0.4, y0 + 0.053, 0), "wood", T.ink)
    for i in range(7):
        z = (i - 3) * 0.019
        at.add(rod((l * 0.4, y0 + 0.0605, z), (-l * 0.495, y0 + 0.0515 - abs(i - 3) * 0.0012, z * 0.8), 0.0011, 3), "metal", T.cream, wear=0.6)
    dots = np.array([1 / 8, 1 / 6, 1 / 5, 1 / 4, 1 / 3, 2 / 5, 1 / 2, 3 / 5, 2 / 3, 3 / 4, 4 / 5, 5 / 6, 7 / 8])
    for t in dots:
        x = l * (0.4 - 0.89 * t)
        at.add(disc(0.0055 if abs(t - 0.5) > 0.01 else 0.008, 7).rot_x(-PI / 2).move(x, y0 + 0.0415, 0.07), "metal", T.gold, wear=0.1)
    for i in range(4):
        tassel(at, (l * 0.4 + 0.008, y0 + 0.005, 0.03 * (i - 1.5)), 0.13 + 0.02 * (i % 2), silk, 0.007)


def flute(at, rng, l=0.52, color=K.bamboo, silk=T.madder):
    """a bamboo flute with its tassel, lying from left to right. 310 triangles"""
    f = at.sub((0, 0.011, 0), rng.uniform(-0.15, 0.15))
    x = np.linspace(-l / 2, l / 2, 7)
    f.add(tube(np.stack([x, 0 * x, 0 * x], 1), 0.0105, 9), "wood", color)
    for q in (-0.46, -0.2, 0.1, 0.42):
        f.add(tube([(q * l - 0.006, 0, 0), (q * l + 0.006, 0, 0)], 0.0118, 9, caps=False), "cloth", T.soot)
    for q in (-0.33, -0.14, -0.04, 0.03, 0.16, 0.23, 0.3):
        f.add(disc(0.0042, 7).rot_x(-PI / 2 + 0.5).move(q * l, 0.0105 * np.cos(0.5) + 0.001, 0.0105 * np.sin(0.5) + 0.001), "paint", T.ink * 0.5, wear=1)
    f.add(tube(curve([(l * 0.45, -0.008, 0.01), (l * 0.49, -0.009, 0.05), (l * 0.44, -0.009, 0.08)], 3), 0.0022, 3), "rope", silk)
    Tilt(f, (l * 0.44, -0.006, 0.075), -PI / 2 + 0.05, 0.4).add(lathe([(0, -0.09), (0.012, -0.09), (0.008, -0.03), (0.004, 0), (0, 0)], 6, 1).scale(1, 1, 0.5), "rope", silk)


def drum(at, rng, r=0.2, h=0.52, color=T.madder, skin=T.cream):
    """a round-bellied drum on a three-legged stand, its sticks on top, 0.45 m wide. 820 triangles"""
    t = r * 1.05
    y = h - t
    f = Tilt(at, (0, y, 0), 0.0)
    f.add(lathe([(r * 0.86, 0), (r * 0.98, t * 0.2), (r * 1.06, t * 0.5), (r * 0.98, t * 0.8), (r * 0.86, t)], 20, 2), "paint", color, wear=0.25)
    f.add(lathe([(r * 0.88, t * 0.93), (r * 0.885, t), (r * 0.84, t * 1.02), (0, t * 1.02)], 20, 0.8), "cloth", dapple(skin, 0.12, 0.3))
    f.add(lathe([(r * 0.86, 0), (r * 0.91, t * 0.075), (r * 0.89, t * 0.08)], 20), "cloth", skin)
    f.add(group([circle(r * 0.5, 0.006, 20), sign("大", 0, 0, r * 0.5, 0.13)]).rot_x(-PI / 2).move(0, t * 1.02 + 0.0015, 0), "cloth", T.soot)
    for i in range(18):
        a = i * TAU / 18
        for yy, q in ((0.88, 0.935), (0.12, 0.945)):
            f.add(lathe([(0.0075, 0), (0, 0.005)], 5).rot_x(PI / 2).move(0, t * yy, r * q).rot_y(a), "metal", K.brass, wear=0.2)
    for i in range(3):
        a = i * TAU / 3 + PI
        d = V(np.sin(a), 0, np.cos(a))
        at.add(beam([d * r * 0.98 + V(0, y + 0.05, 0), d * r * 0.8 + V(0, y * 0.6, 0), d * r * 1.12], 0.032, 0.026, d), "wood", K.timber)
        at.add(beam([V(0, y * 0.5, 0), d * r * 0.84 + V(0, y * 0.5, 0)], 0.022, 0.02), "wood", K.timber)
    for k in (-1, 1):
        p = [V(k * 0.05 - 0.08, t * 1.02 + 0.011, 0.02 * k + 0.09), V(k * 0.02 + 0.14, t * 1.02 + 0.011, 0.06 * k - 0.03)]
        f.add(rod(p[0], p[1], 0.0065, 5), "wood", K.pale)
        f.add(sphere(0.012, 7, 5).at(p[0]), "wood", K.pale)
    at.post((0, 0, 0), r * 1.05, h)


def wind_bells(at, rng, kind="tubes", drop=0.1, metal=K.brass, slip=K.paper):
    """what rings when the wind comes in, hanging from its origin. kind: tubes (0.5 m down, 310 triangles) or bell (0.4 m, 220)"""
    cord(at, [(0, 0, 0), (0, -drop, 0)], 0.0025, seg=3)
    if kind == "tubes":
        at.add(lathe([(0, -0.014), (0.055, -0.014), (0.05, 0), (0, 0.012)], 12, 0.6).move(0, -drop, 0), "wood", K.timber)
        for i in range(6):
            a, l = i * TAU / 6, 0.13 + 0.024 * i
            o = V(np.sin(a) * 0.042, -drop - 0.012, np.cos(a) * 0.042)
            cord(at, [o, o - V(0, 0.035, 0)], 0.0012, seg=3)
            at.add(tube([o - V(0, 0.035, 0), o - V(0, 0.035 + l, 0)], 0.0075, 7), "metal", tone(rng, metal), wear=0.25)
        y = -drop - 0.13
        at.add(lathe([(0, -0.006), (0.022, 0), (0, 0.006)], 8).move(0, y, 0), "wood", K.pale)
        q = y - 0.17
    else:
        y = -drop - 0.085
        at.add(lathe([(0.038, 0.0), (0.043, -0.004), (0.045, 0.002), (0.036, 0.022), (0.031, 0.052), (0.022, 0.07), (0, 0.078)], 14, 0.9).move(0, y, 0), "metal", metal, wear=0.4)
        at.add(tube([V(np.cos(a) * 0.01, y + 0.084 + np.sin(a) * 0.01, 0) for a in np.linspace(0, TAU, 9)[:-1]], 0.0028, 4, closed=True), "metal", metal, wear=0.4)
        for i in range(4):
            Tilt(at, (0, y, 0), 0, i * PI / 2).add(disc(0.007, 7, 0, 0.034).move(0, 0, 0.0365), "metal", metal * 0.5, wear=0.6)
        at.add(sphere(0.008, 6, 4).move(0, y - 0.012, 0), "metal", K.iron)
        q = y - 0.1
    cord(at, [(0, y, 0), (0, q, 0)], 0.0012, seg=3)
    f = at.sub((0, q - 0.12, 0), rng.uniform(-0.5, 0.5))
    f.add(sheet([[(-0.022, 0, 0.004), (0.022, 0, -0.004)], [(-0.022, 0.06, -0.002), (0.022, 0.06, 0.0)], [(-0.022, 0.12, 0), (0.022, 0.12, 0)]], (0, 0, 1)), "paper", slip)
    f.add(group([sign(c, 0, 0.09 - 0.036 * i, 0.027, 0.13) for i, c in enumerate("山月")]).move(0, 0, 0.004), "paper", T.ink)


# ---------------------------------------------------------------- the sea's gifts


def shell(at, rng, kind="scallop", s=0.05, color=None):
    """one shell, s: half its width. kind: scallop, whelk, star, urchin, cowrie. 70-380 triangles"""
    color = {"scallop": hexcol(0xE3A184), "whelk": hexcol(0xD9BE98), "star": hexcol(0xD0793F), "urchin": hexcol(0x9A86AE), "cowrie": hexcol(0xD7BC96)}[kind] if color is None else color
    f = at.sub((0, 0, 0), rng.uniform(-0.6, 0.6))
    if kind == "scallop":
        a, t = np.meshgrid(np.linspace(-1.15, 1.15, 19), np.array([0.05, 0.35, 0.65, 0.88, 1.0]))
        rib = np.where(np.arange(19) % 2, 1.0, 0.0)[None]
        q = t * s * 1.55 * (1 + 0.035 * rib * t)
        P = np.stack([np.sin(a) * q, s * (0.72 * np.sin(t * 2.5) * (0.86 + 0.14 * rib) * np.cos(a * 0.75) + 0.03), s * 0.75 - np.cos(a) * q], -1)
        c = color * (1.12 - 0.4 * np.sin(t * 17)[..., None] ** 2 * 0.6) * (0.8 + 0.25 * rib)[..., None]
        f.add(sheet(P, (0, 1, 0)), "paint", c.reshape(-1, 3), wear=0.5)
        f.add(flat([(-s * 0.42, 0), (s * 0.42, 0), (s * 0.3, s * 0.3), (-s * 0.3, s * 0.3)]).rot_x(-PI / 2 + 0.5).move(0, 0.012, s * 0.85), "paint", color * 0.85, wear=0.5)
    elif kind == "whelk":
        t = np.linspace(0, 1, 28)
        a = t * TAU * 3.4
        R = s * 0.62 * t**1.35 + 0.0005
        g = Tilt(f, (0, s * 0.52, 0), PI / 2 - 0.18, 0.7)
        g.add(tube(np.stack([np.sin(a) * R * 0.62, s * 1.5 - t**0.9 * s * 2.0, np.cos(a) * R * 0.62], 1), R * 0.74 + 0.001, 6), "paint", color, wear=0.55)
        g.add(tube([(0, -s * 0.2, 0), (0, -s * 1.35, 0)], [s * 0.5, s * 0.08], 8), "paint", color * 0.95, wear=0.55)
        g.add(disc(s * 0.3, 10, 0, 0, 1.7).move(0, -s * 0.62, s * 0.62), "paint", T.pink, wear=0.2)
    elif kind == "star":
        a = np.arange(10) * TAU / 10
        k = np.where(np.arange(10) % 2, 0.42, 1.15)
        o = np.stack([np.cos(a) * k * s, 0 * a + 0.002, np.sin(a) * k * s], 1)
        P = np.vstack([[(0, s * 0.3, 0)], o])
        P[1::2, 1] = 0.006
        f.add(face_up(Part(P, P, P[:, [0, 2]], [(0, 1 + (i + 1) % 10, 1 + i) for i in range(10)])), "plaster", color)
        f.add(group([disc(s * 0.05 * (1 - q * 0.5), 5, np.cos(b) * s * q, -np.sin(b) * s * q).move(0, 0, s * 0.31 * (1 - q) + 0.005) for b in a[::2] for q in (0.0, 0.3, 0.55, 0.8)]).rot_x(-PI / 2), "plaster", color * 0.5 + 0.35)
    elif kind == "urchin":
        p = lathe([(s * 0.6, 0), (s * 0.95, s * 0.3), (s * 0.9, s * 0.65), (s * 0.5, s * 0.95), (s * 0.12, s * 1.02), (0, s * 0.98)], 20, 2)
        k = (np.round(np.arctan2(p.pos[:, 2], p.pos[:, 0]) / TAU * 20) % 2)[:, None]
        f.add(p, "plaster", color * (0.75 + 0.4 * k))
    else:
        p = lathe([(0, -s), (s * 0.35, -s * 0.85), (s * 0.62, 0), (s * 0.45, s * 0.75), (0, s)], 12, 2).rot_x(PI / 2)
        k = np.clip(np.sin(p.pos[:, 0] * 190 / (s * 20)) * np.sin(p.pos[:, 2] * 170 / (s * 20)) * 2, 0, 1)[:, None]
        f.add(p.move(0, s * 0.45, 0), "paint", color * (1 - k * 0.55), wear=0.1)


def face_up(p):
    t = p.pos[p.idx]
    bad = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])[:, 1] < 0
    p.idx[bad] = p.idx[bad][:, [0, 2, 1]]
    return smooth_normals(p)


def shells(at, rng, n=5, w=0.36):
    """shells brought home from the beach, in a loose row w long. 70-380 triangles each"""
    kinds = ["scallop", "whelk", "star", "urchin", "cowrie"]
    for i in range(n):
        shell(at.sub(((i - (n - 1) / 2) * w / max(n - 1, 1), 0, rng.uniform(-0.03, 0.03))), rng, kinds[i % 5], rng.uniform(0.032, 0.05) * (0.7 if i % 5 == 4 else 1))


def _float(at, r, color):
    """a ball of thick glass in a net of thin cord"""
    p = sphere(r, 12, 8)
    k = np.clip((p.pos[:, 1:2] / r + 0.35) * 0.8, 0, 1)
    at.add(p, "paint", color * (0.45 + 0.75 * k), wear=0.0)
    t = np.linspace(-1.5, 1.5, 7)
    for i in range(4):
        for s in (-1, 1):
            a = i * TAU / 4 + s * t * 0.8
            at.add(tube(np.stack([np.sin(a) * np.cos(t), np.sin(t), np.cos(a) * np.cos(t)], 1) * r * 1.025, 0.0032, 3, caps=False), "rope", C.cord * 0.75)
    for s in (-1, 1):
        at.add(lathe([(0, r * 0.99), (r * 0.12, r * 1.0), (r * 0.1, r * 1.08), (0, r * 1.09)], 7, 2).scale(1, s, 1), "rope", C.cord * 0.75)


def floats(at, rng, n=3, r=0.1, colors=(T.glass, hexcol(0x7FB0C0), hexcol(0x86A860)), floor=False):
    """glass fishing floats in their nets, heaped together. 510 triangles each. For hanging ones use hung_floats"""
    p = [(0, 1.0, 0), (1.55, 0.8, -0.35), (0.72, 0.68, 1.3), (-1.3, 0.75, 0.6)][:n]
    for i, (x, q, z) in enumerate(p):
        _float(at.sub((x * r - r * 0.4, q * r, z * r - r * 0.2), rng.uniform(0, 3)), q * r, tone(rng, colors[i % len(colors)]))
    if floor:
        at.post((r * 0.2, 0, 0), r * 1.6, r * 2)


def hung_floats(at, rng, n=3, r=0.08, l=0.3, colors=(T.glass, hexcol(0x7FB0C0), hexcol(0x86A860))):
    """glass floats on one string, hanging from the origin; l + n * 1.9 r down. 510 triangles each"""
    y = -l
    for i in range(n):
        q = r * rng.uniform(0.75, 1.1)
        y -= q
        _float(at.sub((rng.uniform(-0.3, 0.3) * r, y, 0), rng.uniform(0, 3)), q, tone(rng, colors[i % len(colors)]))
        y -= q * 0.92
    cord(at, [(0, 0, 0), (0, y + r, 0)], 0.004, C.tarred)


# ---------------------------------------------------------------- masks


def mask(at, rng, who="fox", s=1.0):
    """a painted mask on the wall, the origin is its middle; 0.2 m wide, 0.26 to 0.36 high. who: fox, rabbit, elder, ogre, hero, moon, sun. 460-820 triangles"""
    f = Tilt(at, (0, 0, 0.004), 0.06, 0, rng.uniform(-0.05, 0.05), size=s)
    g = lambda x, y, cx, cy, a, b=None: np.exp(-(((x - cx) / a) ** 2) - ((y - cy) / (b or a)) ** 2)
    W, H, deep = {"fox": (0.092, 0.115, 0.05), "rabbit": (0.09, 0.105, 0.055), "elder": (0.092, 0.125, 0.055), "ogre": (0.108, 0.12, 0.06), "hero": (0.096, 0.13, 0.055), "moon": (0.115, 0.115, 0.05), "sun": (0.115, 0.115, 0.05)}[who]
    base = {"fox": T.white, "rabbit": T.cream, "elder": T.skin, "ogre": hexcol(0x4E7F86), "hero": T.white, "moon": hexcol(0xE9DFBE), "sun": hexcol(0xE0A650)}[who]
    chin = {"fox": 0.5, "rabbit": 0.25, "elder": 0.22, "ogre": 0.02, "hero": 0.2}.get(who, 0.0)

    def z(x, y):
        t = np.clip((x / W) ** 2 + (y / H) ** 2, 0, 1)
        q = deep * np.sqrt(1 - t * 0.97)
        if who == "fox":
            q = q + 0.05 * g(x, y, 0, -0.035, 0.024, 0.045)
        elif who == "rabbit":
            q = q + 0.018 * g(x, y, 0, -0.03, 0.035, 0.03)
        elif who in ("moon", "sun"):
            q = q + 0.012 * g(x, y, 0, -0.005, 0.014, 0.02) + 0.01 * (g(x, y, 0.06, -0.03, 0.025) + g(x, y, -0.06, -0.03, 0.025))
        else:
            big = 1.35 if who == "ogre" else 1.0
            q = q + 0.026 * big * g(x, y, 0, -0.018, 0.015 * big, 0.022) + 0.013 * g(x, y, 0, 0.018, 0.01, 0.03) + 0.012 * (g(x, y, 0.05, -0.022, 0.024) + g(x, y, -0.05, -0.022, 0.024)) + 0.012 * (g(x, y, 0.04, 0.05, 0.025, 0.01) + g(x, y, -0.04, 0.05, 0.025, 0.01))
        return q

    a = np.linspace(0, TAU, 25)
    k = 1 - chin * np.clip(-np.sin(a), 0, 1) ** 1.5 * np.abs(np.cos(a)) * 0.9
    t = np.array([1.0, 0.93, 0.78, 0.6, 0.42, 0.25, 0.1, 0.0])[:, None]
    X, Y = np.cos(a) * k * W * t, np.sin(a) * H * t
    f.add(smooth_normals(sheet(np.concatenate([np.stack([X[:1], Y[:1], 0 * X[:1]], -1), np.stack([X, Y, z(X, Y)], -1)]), (0, 0, 1))), "paint", base, wear=0.35)
    pg = Page(f.sub((0, -0.2, 0)), 0.6, 0.6, 0.005 if who == "hero" else 0.0025, lambda x, y: z(x, y - 0.2), "paint", 0.0007)

    def on(parts, color):
        for p in parts:
            p.pos[:, 1] += 0.2
        pg.add(parts, color)
    pair = lambda pts, w, fade="ink", per=2: [stroke([(q * x, y) for x, y in pts], w, fade, per) for q in (-1, 1)]
    ear = lambda pts, c, zz: f.add(group([flat([(q * x, y) for x, y in pts]) for q in (-1, 1)]).move(0, 0, zz), "paint", c, wear=0.35)
    if who in ("fox", "rabbit"):
        if who == "fox":
            ear([(0.03, 0.09), (0.088, 0.055), (0.092, 0.175)], base, 0.016)
            ear([(0.045, 0.092), (0.08, 0.073), (0.085, 0.148)], T.madder, 0.0175)
            on(pair([(0.022, 0.004), (0.045, 0.02), (0.074, 0.034)], 0.013), T.ink)
            on(pair([(0.018, 0.028), (0.045, 0.045), (0.07, 0.062)], 0.008), T.madder)
            on(pair([(0.045, -0.018), (0.062, -0.008), (0.08, 0.004)], 0.006) + pair([(0.043, -0.034), (0.057, -0.026), (0.07, -0.014)], 0.006), T.madder)
            on([flat([(0, 0.095), (0.016, 0.066), (0, 0.04), (-0.016, 0.066)])], T.madder)
            on([disc(0.0055, 8, 0, 0.066)], T.gold)
            on([disc(0.0105, 10, 0, -0.056, 0.75)], T.ink)
            on(pair([(0, -0.07), (0.014, -0.078), (0.03, -0.07)], 0.004), T.ink)
        else:
            ear([(0.012, 0.09), (0.058, 0.075), (0.08, 0.15), (0.074, 0.235), (0.05, 0.262), (0.024, 0.21)], base, 0.016)
            ear([(0.026, 0.1), (0.05, 0.095), (0.064, 0.155), (0.06, 0.215), (0.049, 0.235), (0.034, 0.2)], T.pink, 0.0175)
            on([disc(0.0125, 12, q * 0.037, 0.02, 1.25) for q in (-1, 1)], T.ink)
            on([disc(0.0042, 6, q * 0.037 + 0.004, 0.027) for q in (-1, 1)], T.white)
            on([disc(0.014, 10, q * 0.055, -0.02) for q in (-1, 1)], T.pink)
            on([flat([(-0.01, -0.018), (0.01, -0.018), (0, -0.031)])], T.madder)
            on(pair([(0, -0.03), (0.003, -0.043), (0.02, -0.046)], 0.004), T.ink)
            on([box(0.017, 0.016, 0, skip="-z").move(0, -0.056, 0)], T.white)
            on(pair([(0.02, 0.066), (0.036, 0.074), (0.05, 0.068)], 0.006), T.madder)
    elif who in ("moon", "sun"):
        on(pair([(0.018, 0.022), (0.036, 0.01), (0.056, 0.02)], 0.006), T.soot)
        on([disc(0.015, 10, q * 0.06, -0.028) for q in (-1, 1)], hexcol(0xDE8E62))
        on([stroke([(-0.03, -0.048), (0, -0.064), (0.03, -0.048)], 0.006, "ink", 3)], T.madder)
        on([disc(q, 9, x, y) for x, y, q in ((0.04, 0.075, 0.012), (-0.055, 0.06, 0.009), (-0.02, 0.09, 0.006), (0.075, 0.03, 0.007))], base * 0.8)
        n = 14 if who == "sun" else 0
        b = np.arange(2 * n) * PI / n
        f.add(flat(np.stack([np.cos(b), np.sin(b)], 1) * np.where(np.arange(2 * n) % 2, 0.118, 0.15)[:, None]).move(0, 0, 0.004), "paint", K.brass, wear=0.4) if n else None
    else:
        if who == "elder":
            on(pair([(0.016, 0.018), (0.036, 0.028), (0.06, 0.014)], 0.007) + [stroke([(-0.034, -0.052), (0, -0.068), (0.034, -0.052)], 0.009, "ink", 3)], T.ink)
            on(pair([(0.066, 0.02), (0.078, 0.028)], 0.003, per=0) + pair([(0.066, 0.012), (0.08, 0.012)], 0.003, per=0) + [stroke([(-0.03, y), (0, y + 0.004), (0.03, y)], 0.003) for y in (0.078, 0.09)], hexcol(0x9A6B48))
            on([disc(0.015, 10, q * 0.054, -0.022) for q in (-1, 1)], T.pink)
            u, v = np.meshgrid(np.linspace(-1, 1, 15), np.array([0, 0.3, 0.65, 1.0]))
            tuft = np.arange(15) % 2
            x = u * 0.052 * (1 - v * 0.62)
            y = -0.078 - 0.022 * (1 - u * u) - v * 0.13 * (1 - 0.72 * np.abs(u) ** 1.4) * np.where(v == 1, 0.86 + 0.14 * tuft, 1)
            f.add(sheet(np.stack([x, y, 0.03 + 0.022 * (1 - u * u) + 0.014 * np.sin(v * 2.6) + 0.005 * tuft], -1), (0, 0, 1)), "rope", T.white * (0.8 + 0.3 * np.tile(tuft, 4))[:, None])
            for q in (-1, 1):
                for x, y, l, w, d, zz in ((0.004, -0.044, 0.046, 0.012, 0.042, 0.064), (0.018, 0.046, 0.03, 0.013, 0.058, 0.056)):
                    t = np.linspace(0, 1, 6)
                    f.add(tube(np.stack([q * (x + d * t), y + 0.006 * np.sin(t * 3) - l * t**2.6, zz - 0.022 * t * t], 1), w * np.array([0.35, 0.8, 1, 0.9, 0.6, 0.05]), 6, oval=(0.7, 1)), "plaster", T.white * 1.05)
        elif who == "ogre":
            on([disc(0.0215, 14, q * 0.04, 0.02) for q in (-1, 1)], T.gold)
            on([disc(0.0095, 10, q * 0.037, 0.019) for q in (-1, 1)], T.ink)
            on(pair([(0.012, 0.035), (0.04, 0.056), (0.08, 0.075)], 0.017), T.ink)
            on([flat([(-0.055, -0.05), (0, -0.044), (0.055, -0.05), (0.045, -0.084), (0, -0.092), (-0.045, -0.084)])], T.madder * 0.6)
            on([box(0.011, 0.013, 0, skip="-z").move(x, -0.055, 0) for x in (-0.018, -0.006, 0.006, 0.018)], T.white)
            on(pair([(0.05, -0.02), (0.075, -0.012), (0.09, 0.012)], 0.008), T.white)
            on([disc(0.009, 8, 0, 0.08)], T.madder)
            for q in (-1, 1):
                f.add(tube(curve([(q * 0.05, 0.09, 0.03), (q * 0.075, 0.13, 0.045), (q * 0.07, 0.175, 0.035)], 3), [0.016, 0.0155, 0.014, 0.012, 0.009, 0.005, 0.001], 8), "paint", T.cream, wear=0.4)
                f.add(tube([(q * 0.034, -0.074, 0.054), (q * 0.038, -0.052, 0.066), (q * 0.034, -0.03, 0.066)], [0.007, 0.0055, 0.0008], 6), "paint", T.cream, wear=0.2)
        else:  # a hero of the opera
            on(pair([(0.012, 0.012), (0.04, 0.03), (0.082, 0.056)], 0.03, "ink", 4), T.ink)
            on(pair([(0.02, 0.012), (0.038, 0.021), (0.06, 0.03)], 0.008), T.white)
            on([flat([(0, 0.122), (0.02, 0.085), (0.009, 0.03), (0, 0.02), (-0.009, 0.03), (-0.02, 0.085)])], T.madder)
            on(pair([(0.02, 0.055), (0.045, 0.08), (0.07, 0.092)], 0.014), T.madder)
            on(pair([(0.022, -0.028), (0.052, -0.026), (0.078, -0.002)], 0.013) + pair([(0.028, -0.05), (0.05, -0.052), (0.064, -0.04)], 0.007), T.cobalt)
            on([flat([(-0.026, -0.064), (0, -0.057), (0.026, -0.064), (0, -0.079)])], T.madder)
            on([disc(0.007, 8, 0, 0.088)], T.gold)
            f.add(lathe([(0.1, 0.0), (0.108, 0.012), (0.1, 0.024)], 12, 1, 0, PI).scale(1, 1, 0.55).move(0, 0.098, 0), "paint", T.cobalt, wear=0.3)
            for i in range(5):
                x = (i - 2) * 0.036
                f.add(sphere(0.012, 7, 5).move(x, 0.134 - abs(i - 2) * 0.007, 0.042 - abs(i - 2) * 0.008), "cloth", [T.madder, T.gold][i % 2])


def masks(at, rng, who=("fox", "hero", "rabbit"), step=0.3):
    """masks in a row on the wall, the origin is the middle. 460-820 triangles each"""
    for i, q in enumerate(who):
        mask(at.sub(((i - (len(who) - 1) / 2) * step, rng.uniform(-0.03, 0.03), 0)), rng, q)


# ---------------------------------------------------------------- handwork


def spinning_wheel(at, rng, r=0.28, wood=K.weathered, wool=T.cream):
    """a spinning wheel seen from its side: the wheel left, the spindle with its wool right; 0.95 m wide, 0.8 high, 0.4 deep. 1450 triangles"""
    y = r + 0.2
    x0 = -0.2
    at.add(beam([(-0.44, 0.2, 0), (0.46, 0.27, 0)], 0.11, 0.04), "wood", tone(rng, wood))
    for x, h, l in ((-0.38, 0.2, 0.09), (0.38, 0.265, 0.09)):
        for k in (-1, 1):
            at.add(rod((x, h, k * 0.035), (x + 0.05 * np.sign(x), 0, k * (l + 0.06)), 0.016, 6), "wood", tone(rng, wood))
    for k in (-1, 1):
        at.add(beam([(x0, 0.2, k * 0.05), (x0, y + 0.05, k * 0.055)], 0.022, 0.034, (1, 0, 0)), "wood", tone(rng, wood))
    f = at.sub((x0, y, 0))
    f.add(_hoop(r - 0.018, 0.042, 0.02, 30).rot_x(PI / 2), "wood", wood * 0.95)
    f.add(lathe([(0, -0.06), (0.016, -0.06), (0.03, -0.03), (0.03, 0.03), (0.016, 0.06), (0, 0.06)], 9, 0.8).rot_x(PI / 2), "wood", wood * 0.8)
    turn = rng.uniform(0, 1)
    for i in range(10):
        a = turn + i * TAU / 10
        d = V(np.cos(a), np.sin(a), 0)
        f.add(tube([d * 0.025, d * r * 0.35, d * r * 0.65, d * (r - 0.015)], [0.008, 0.0125, 0.007, 0.009], 5, caps=False), "wood", tone(rng, wood))
    f.add(tube([(0, 0, 0.07), (0, 0, 0.1), (0.05, -0.03, 0.105), (0.06, -0.035, 0.14)], 0.007, 5), "metal", K.iron, wear=0.6)
    sx, sy = 0.33, 0.46
    for k in (-1, 1):
        at.add(rod((sx, 0.26, k * 0.05), (sx, sy + 0.03, k * 0.055), 0.013, 6), "wood", tone(rng, wood))
    at.add(rod((sx, sy, -0.09), (sx, sy, 0.17), 0.005, 5), "metal", K.iron, wear=0.4)
    at.add(tube([(sx, sy, -0.03), (sx, sy, -0.01), (sx, sy, 0.03), (sx, sy, 0.045)], [0.02, 0.036, 0.034, 0.015], 10), "rope", wool)
    at.add(lathe([(0.028, -0.006), (0.022, 0), (0.028, 0.006)], 8).rot_x(PI / 2).move(sx, sy, -0.045), "wood", wood * 0.7)
    a0 = np.linspace(1.35, TAU - 1.0, 14)
    loop = [V(x0 + np.cos(a) * (r + 0.004), y + np.sin(a) * (r + 0.004), -0.012) for a in a0]
    at.add(tube([V(sx, sy + 0.024, -0.045)] + loop + [V(sx, sy - 0.024, -0.045)], 0.0025, 3, caps=False), "rope", C.cord)
    at.add(rod((0.2, 0.25, -0.02), (0.18, 0.78, -0.03), 0.01, 5), "wood", tone(rng, wood))  # the distaff with a cloud of wool
    p = icosphere(2)
    p.pos = p.pos * (1 + 0.14 * np.sin(p.pos @ np.array([[5, 2, 1], [1, 6, 2], [2, 1, 5]]).T + 1).sum(1, keepdims=True) / 1.7) * V(0.065, 0.11, 0.06)
    at.add(smooth_normals(p).move(0.18, 0.7, -0.03), "cloth", wool)
    at.add(tube(curve([(0.2, 0.62, -0.01), (0.27, 0.5, 0.06), (sx, sy, 0.15)], 4), 0.0025, 3), "rope", wool)
    at.solid((0.0, 0.38, 0), (0.95, 0.76, 0.26))


def wool_ball(at, rng, r=0.05, color=T.madder):
    """a ball of wool, its thread wound criss-cross. 290 triangles"""
    at.add(sphere(r, 10, 6), "rope", color)
    for i in range(4):
        q = tube([V(np.cos(a), np.sin(a), 0) * r * 1.005 + V(0, 0, r * 0.12 * np.sin(2 * a)) for a in np.linspace(0, TAU, 9)[:-1]], r * 0.055, 3, closed=True)
        at.add(q.rot_x(rng.uniform(0, 3)).rot_y(i * 0.8 + rng.uniform(0, 0.5)), "rope", tone(rng, color * 1.25, 0.15))


def wool_basket(at, rng, r=0.18, h=0.17, colors=(T.madder, T.cobalt, K.ochre, T.cream, T.sage), escaped=True):
    """a basket of wool balls with needles in it; one ball has rolled away. 0.36 m wide, 2110 triangles"""
    basket(at, r, h, rng)
    for i in range(5):
        a, d = i * TAU / 4, 0 if i == 4 else r * 0.5
        wool_ball(at.sub((np.sin(a) * d, h * 0.9 + (0.045 if i == 4 else 0), np.cos(a) * d)), rng, r * rng.uniform(0.34, 0.4), colors[i % len(colors)])
    for k in (-1, 1):
        o, e = V(0.01, h * 0.95, 0), V(k * 0.09 + 0.02, h + 0.2, 0.02)
        at.add(rod(o, e, 0.0035, 5), "wood", K.bamboo)
        at.add(sphere(0.007, 6, 4).at(e), "wood", K.timber)
    if escaped:
        e = V(r * 1.5, r * 0.3, r * 1.1)
        wool_ball(at.sub(e), rng, r * 0.3, colors[0])
        at.add(tube(curve([e - (0, r * 0.28, 0), (r * 1.2, 0.004, r * 1.5), (r * 0.7, 0.004, r * 1.2), (r * 0.92, h * 0.6, r * 0.55), (r * 0.5, h * 1.05, r * 0.45)], 4), 0.003, 3), "rope", colors[0])
    at.post((0, 0, 0), r, h * 1.2)


def embroidery(at, rng, motif="blossom", w=0.6, h=0.72, silk=hexcol(0xE6DDC6), wood=T.lacquer):
    """an embroidery frame on two feet, slanting towards who sits before it, with a half-finished picture; 0.7 x 0.45 m, 0.95 high. 740-1330 triangles.
    motif: one of MOTIFS"""
    ph = w * 0.62
    for k in (-1, 1):
        at.add(beam([(k * (w / 2 + 0.03), 0.02, -0.17), (k * (w / 2 + 0.03), 0.02, 0.2)], 0.035, 0.035), "wood", wood)
        at.add(beam([(k * (w / 2 + 0.03), 0.02, -0.02), (k * (w / 2 + 0.03), h, -0.02)], 0.03, 0.03, (0, 0, 1)), "wood", wood)
    at.add(beam([(-w / 2 - 0.03, 0.17, -0.02), (w / 2 + 0.03, 0.17, -0.02)], 0.022, 0.03), "wood", wood)
    f = Tilt(at, (0, h - 0.02, -0.0), -0.62)
    for y in (-ph / 2, ph / 2):
        f.add(rod((-w / 2 - 0.05, y, 0), (w / 2 + 0.05, y, 0), 0.015, 7), "wood", wood * 1.2)
        for k in (-1, 1):
            f.add(sphere(0.019, 7, 5).move(k * (w / 2 + 0.055), y, 0), "wood", wood)
    for k in (-1, 1):
        f.add(beam([(k * w / 2, -ph / 2, -0.004), (k * w / 2, ph / 2, -0.004)], 0.024, 0.014, (0, 0, 1)), "wood", wood * 1.2)
    cw, ch = w * 0.88, ph * 0.93
    f.add(sheet([[(-cw / 2, -ph / 2, 0.012), (cw / 2, -ph / 2, 0.012)], [(-cw / 2, ph / 2, 0.012), (cw / 2, ph / 2, 0.012)]], (0, 0, 1)), "cloth", silk)
    f.add(group([stroke([(k * cw / 2, y), (k * w / 2, y + 0.012)], 0.003, "even") for k in (-1, 1) for y in np.linspace(-0.43, 0.4, 9) * ph]).move(0, 0, 0.011), "rope", K.linen)
    _paint(Page(f.sub((0, -ch / 2, 0)), cw * 0.9, ch, 0.0135, kind="cloth"), rng, motif)
    cord(f, curve([(cw * 0.2, -ch * 0.1, 0.014), (cw * 0.28, -ch * 0.2, 0.045), (cw * 0.36, -ch * 0.3, 0.016)], 3), 0.0016, T.madder, 3)
    f.add(rod((cw * 0.36, -ch * 0.3, 0.016), (cw * 0.4, -ch * 0.36, 0.02), 0.0013, 3), "metal", T.steel)
    for i, c in enumerate((T.madder, T.jade, T.corn, T.cobalt, T.plum)):  # threads over the lower bar
        q = f.sub(((i - 2) * 0.035 - 0.1, -ph / 2, 0.0))
        q.add(tube([(0, 0.0, 0.018), (0.002, -0.06, 0.02), (0, -0.1 - 0.02 * (i % 2), 0.012)], [0.007, 0.0085, 0.006], 5), "rope", c)
    at.solid((0, h * 0.6, 0), (w + 0.1, h * 1.2, 0.36))


def dipping_rack(at, rng, w=0.66, h=0.86, rows=3, n=6, colors=(T.cream, hexcol(0xE7C98A), hexcol(0xD99A86)), pot=True):
    """candles in pairs over the rods of a rack, drying, thinner above; a pot of wax stands before it. 0.7 x 0.5 m, 0.9 high. 2040-2370 triangles"""
    for k in (-1, 1):
        at.add(beam([(k * w / 2, 0.0, -0.12), (k * w / 2, h, -0.12)], 0.035, 0.035, (0, 0, 1)), "wood", tone(rng, K.timber))
        at.add(beam([(k * w / 2, 0.018, -0.25), (k * w / 2, 0.018, 0.06)], 0.04, 0.035), "wood", tone(rng, K.timber))
    at.add(beam([(-w / 2 - 0.03, h, -0.12), (w / 2 + 0.03, h, -0.12)], 0.04, 0.035), "wood", tone(rng, K.timber))
    for j in range(rows):
        y = h - 0.05 - (h - 0.1) / rows * j
        l = (h - 0.1) / rows * 0.74
        at.add(rod((-w / 2, y, -0.12), (w / 2, y, -0.12), 0.009, 6), "wood", K.bamboo)
        for i in range(n):
            x = -w / 2 + w * (i + 0.7) / (n + 0.4) + rng.uniform(-0.01, 0.01)
            if rng.uniform() < 0.08:
                continue
            c, r = tone(rng, colors[j % len(colors)], 0.06), 0.0075 + 0.0035 * j
            cord(at, [(x, y - 0.035, -0.135 - r), (x, y + 0.01, -0.12), (x, y - 0.035, -0.105 + r)], 0.0013, C.canvas, 3)
            for z in (-0.137 - r, -0.103 + r):
                ll = l * rng.uniform(0.92, 1.03)
                at.add(lathe([(0, -ll), (r * 0.8, -ll * 0.99), (r * 1.1, -ll * 0.93), (r, -ll * 0.4), (r * 0.6, -0.03), (0, -0.022)], 6, 1.2).move(x, y, z), "paint", c, wear=0.45)
    if pot:
        f = at.sub((0.02, 0, 0.12))
        f.add(lathe([(0.07, 0), (0.12, 0.05), (0.13, 0.12), (0.12, 0.17), (0.135, 0.185), (0.112, 0.185), (0.11, 0.15)], 16, 0.9), "metal", K.copper, wear=0.5)
        f.add(disc(0.112, 16).rot_x(-PI / 2).move(0, 0.16, 0), "paint", T.cream, wear=0.1)
        f.add(lathe([(0.122, 0.17), (0.138, 0.186), (0.128, 0.19)], 16), "paint", T.cream, wear=0.3)
        f.add(rod((0.0, 0.1, 0.02), (0.14, 0.3, 0.05), 0.008, 5), "wood", K.pale)
        at.post((0.02, 0, 0.12), 0.13, 0.19)
    at.solid((0, h / 2, -0.12), (w + 0.05, h, 0.12))


# ---------------------------------------------------------------- last touches


def blossom(at, rng, h=0.6, bloom=T.pink, vase=C.celadon, bark=T.soot, n=36):
    """a sprig of plum in a slender vase, h m tall over all. bloom: pink, white (T.white) or yellow (T.corn). 1420 triangles"""
    v = h * 0.36
    prof = np.array([(0, 0), (0.42, 0), (0.6, 0.12), (1, 0.55), (0.9, 0.72), (0.34, 0.86), (0.28, 0.95), (0.42, 1.0), (0.33, 1.0), (0.2, 0.92)]) * [v * 0.33, v]
    at.add(lathe(prof, 14, 1.1), "paint", vase, wear=0.05)
    tips = []
    for j, (dx, dz, k) in enumerate(((0.36, 0.06, 1.0), (-0.3, 0.1, 0.74), (0.08, -0.12, 0.55))):
        l = (h - v) * k
        a = np.array([(0, v * 0.6, 0), (dx * 0.12, v * 1.0, dz * 0.1), (dx * 0.25, v + l * 0.35, dz * 0.5), (dx * 0.8, v + l * 0.55, dz * 0.6), (dx * 0.8, v + l * 0.8, dz), (dx * 1.25, v + l, dz * 1.2)]) * [h, 1, h]
        P = curve(a, 3) + np.vstack([np.zeros((3, 3)), rng.normal(size=(13, 3)) * 0.004 * h])
        at.add(tube(P, np.linspace(0.0085, 0.002, len(P)) * h / 0.6, 5), "wood", bark)
        tips += [(q, 0) for q in P[6:]]
        for i in range(6, len(P) - 2, 2):
            d = norm(P[i + 1] - P[i] + rng.normal(size=3) * 0.02 * h)
            e = P[i] + d * h * rng.uniform(0.08, 0.18)
            at.add(tube([P[i], (P[i] + e) / 2 + rng.normal(size=3) * 0.005, e], [0.003, 0.0022, 0.001], 3, caps=False), "wood", bark)
            tips += [(e, 0), ((P[i] + e) / 2, 0)]
    five, hearts, buds = Part(), Part(), Part()
    for i in rng.permutation(len(tips))[:n]:
        q = tips[i][0]
        d = norm(rng.normal(size=3) + (0, 0.3, 0.9))
        s = h * rng.uniform(0.03, 0.042)
        if rng.uniform() < 0.22:
            buds.merge(icosphere(0).scale(s * 0.42).at(q + d * s * 0.3))
            continue
        a = np.arange(10) * TAU / 10
        k = np.where(np.arange(10) % 2, 0.7, 1.05)
        rim = np.column_stack([np.cos(a) * k * s, np.sin(a) * k * s, 0.28 * s * k])
        five.merge(Part(np.vstack([[0, 0, 0], rim]), np.vstack([[0, 0, 1.0], norm(rim * [-0.4, -0.4, 0] + (0, 0, s))]), np.zeros((11, 2)), [(0, 1 + j, 1 + (j + 1) % 10) for j in range(10)]).aim(d).at(q + d * s * 0.15))
        hearts.merge(disc(s * 0.2, 5).move(0, 0, s * 0.1).aim(d).at(q + d * s * 0.17))
    at.add(five, "cloth", dapple(bloom, 0.25, 0.05))
    at.add(buds, "cloth", bloom * 0.75)
    at.add(hearts, "paint", T.corn, wear=1)
    if rng.uniform() < 0.8:  # some have fallen
        for i in range(4):
            at.add(disc(h * 0.011, 5, turn=i).rot_x(-PI / 2 + 0.1).move(rng.uniform(-0.12, 0.16), 0.003, rng.uniform(0.02, 0.1)), "cloth", bloom)


def mouse_hole(at, rng, h=0.1, door=T.jade, light=True):
    """a mouse lives here: a round-topped hole in the foot of a wall (z = 0) with a tiny door ajar, a lit room behind, a step, a mat, a lantern and
    washing on a line. 0.3 m wide, 0.16 high, comes 5 cm out of the wall. 460 triangles. Put it where wall and floor meet, somewhere one finds late"""
    w = h * 0.62
    arch = lambda k, z=0.0: [(-w / 2 * k, 0), (w / 2 * k, 0)] + [(np.cos(a) * w / 2 * k, h - w / 2 + np.sin(a) * w / 2 * k) for a in np.linspace(0, PI, 9)]
    at.add(flat(arch(1.0)).move(0, 0, 0.0015), "paper", hexcol(0xE8A860), glow=0.35 if light else 0.0)
    pg = Page(at, w, h, 0.0022)  # the room inside: a chair, a table with cheese, a picture
    pg.add([box(w * 0.4, 0.004, 0, skip="-z").move(-w * 0.18, h * 0.3, 0)] + [box(0.003, h * 0.3, 0, skip="-z").move(x * w, h * 0.15, 0) for x in (-0.32, -0.05)] + [box(w * 0.22, h * 0.16, 0, skip="-z").move(-w * 0.16, h * 0.68, 0)], T.lacquer * 0.7)
    pg.add([flat([(-w * 0.3, h * 0.325), (-w * 0.05, h * 0.325), (-w * 0.05, h * 0.42)])], T.corn)
    a = np.linspace(0, PI, 10)
    for q0, q1 in (((-w / 2, 0), (-w / 2, h - w / 2)), ((w / 2, 0), (w / 2, h - w / 2))):
        at.add(beam([(*q0, 0.006), (*q1, 0.006)], 0.011, 0.014, (0, 0, 1)), "wood", K.timber)
    at.add(tube([(np.cos(t) * w / 2, h - w / 2 + np.sin(t) * w / 2, 0.006) for t in a], 0.0068, 5), "wood", K.timber)
    d = at.sub((w / 2, 0, 0.013), 1.05)  # hinge on the right, open towards the viewer
    d.add(flat(arch(0.94)).move(-w / 2, 0, 0.0035), "wood", door)
    d.add(flat(arch(0.94)).move(-w / 2, 0, 0.0035).rot_y(PI).move(-w, 0, 0), "wood", door * 0.8)
    d.add(group([stroke([(x * w - w / 2, 0.004), (x * w - w / 2, h * (0.92 - abs(x) * 0.5))], 0.0014, "even") for x in (-0.22, 0, 0.22)]).move(0, 0, 0.0042), "wood", door * 0.45)
    d.add(sphere(0.0036, 6, 4).move(-w * 0.86, h * 0.42, 0.006), "metal", K.brass, wear=0.1)
    d.add(disc(w * 0.12, 9, -w / 2, h * 0.7).move(0, 0, 0.0046), "paper", hexcol(0xF2C878), glow=0.4 if light else 0.0)
    at.add(box(w * 1.5, 0.008, 0.03, 0.0).move(0, 0.004, 0.02), "stone", K.coping)
    at.add(box(w * 0.9, 0.002, 0.026).move(-0.004, 0.0015, 0.052).rot_y(0.06), "cloth", T.madder)
    at.add(rod((-w * 0.85, h * 0.82, 0), (-w * 0.85, h * 0.84, 0.018), 0.0016, 4), "metal", K.iron)
    at.add(lathe([(0.004, -0.02), (0.0075, -0.013), (0.0075, -0.007), (0.004, 0)], 7, 2).move(-w * 0.85, h * 0.81, 0.017), "paper", K.paper, glow=0.7 if light else 0.0)
    q = hang((w * 1.0, h * 1.05, 0.006), (w * 2.6, h * 1.12, 0.006), 0.01, 6)
    at.add(tube(q, 0.0009, 3, caps=False), "rope", C.cord)
    for i, c in ((1, T.cobalt), (3, T.cream), (4, T.persimmon)):
        o = q[i]
        at.add(flat([(-0.006, 0), (0.006, 0), (0.0125, -0.007), (0.009, -0.011), (0.0062, -0.008), (0.0072, -0.021), (-0.0072, -0.021), (-0.0062, -0.008), (-0.009, -0.011), (-0.0125, -0.007)]).at(o + V(0, 0, 0.0015)), "cloth", c)
    for k in (-1, 1):
        at.add(sphere(0.0048, 6, 4).scale(0.75, 0.6, 1.4).move(-w * 0.75 + k * 0.0055, 0.003, 0.035), "cloth", T.madder)


# ---------------------------------------------------------------- trials


TRIALS = {}


def trial(fn):
    TRIALS[fn.__name__] = fn
    return fn


def stage(at, rng, rows, wall=0.0):
    """rows of (width, function of a frame) on boards one above the other, the lowest first"""
    for j, (y, row) in enumerate(rows):
        w = sum(k for k, _ in row)
        if y is not None and y >= 0:
            at.add(box(w + 0.1, 0.03, 0.42).move(0, y - 0.015, 0), "wood", K.plank)
        x = -w / 2
        for k, f in row:
            f(at.sub((x + k / 2, abs(y), 0)))
            x += k
    if wall:
        at.add(box(wall, 2.0, 0.02).move(0, 1.0, -0.22), "plaster", K.plaster)


@trial
def ink(at, rng):
    stage(at, rng, [(0.0, [(0.5, lambda a: book_row(a, rng, 0.45)), (0.4, lambda a: ink_stone(a, rng)), (0.45, lambda a: papers(a, rng)), (0.3, lambda a: scroll_jar(a, rng))]),
                    (0.75, [(0.5, lambda a: ink_sticks(a, rng)), (0.3, lambda a: books(a, rng)), (0.45, lambda a: open_book(a, rng)), (0.4, lambda a: brush_rack(a, rng)), (0.2, lambda a: brush_pot(a, rng))])])


@trial
def food(at, rng):
    q = [(0.31, lambda a, k=k: plate(a, rng, k)) for k in ("buns", "fish", "fruit", "dumplings")]
    q2 = [(0.31, lambda a, k=k: plate(a, rng, k)) for k in ("mooncakes", "greens", "skewers")]
    stage(at, rng, [(0.0, q + [(0.45, lambda a: rice_pot(a, rng))]), (0.4, q2 + [(0.45, lambda a: tea_set(a, rng)), (0.3, lambda a: bowls(a, rng))]), (0.8, [(0.55, lambda a: bottles(a, rng)), (0.6, lambda a: spice_jars(a, rng))]),
                    (-1.75, [(1.2, lambda a: pans(a.sub((0, 0, -0.2)), rng))])])


@trial
def light(at, rng):
    stage(at, rng, [(0.0, [(0.3, lambda a: oil_lamp(a, rng)), (0.3, lambda a: candle(a, rng)), (0.35, lambda a: candles(a, rng)), (0.4, lambda a: bird_cage(a, rng, 0)), (0.4, lambda a: fish_bowl(a, rng)), (0.4, lambda a: blossom(a, rng, bloom=T.white))]),
                    (-1.7, [(0.6, lambda a, s=s: ceiling_lamp(a, rng, s)) for s in ("palace", "drum", "fish")])])
    lantern_row(at, (-1, 0.6, -0.1), (1, 0.6, -0.1), rng, signs="春山月")


@trial
def pictures(at, rng):
    for i, q in enumerate(MOTIFS):
        scroll_painting(at.sub((-1.1 + 0.55 * (i % 5) if i < 5 else -1.1 + 0.55 * (i - 5), 2.35 if i < 5 else 1.15, -0.2)), rng, q, silk=[K.sky, K.ochre, T.sage, T.lilac, K.linen][i % 5])
    framed(at.sub((1.05, 0.9, -0.2)), rng, "boat")
    framed(at.sub((1.05, 0.45, -0.2)), rng, "carp")
    at.add(box(2.9, 2.5, 0.02).move(0, 1.2, -0.22), "plaster", K.plaster)


@trial
def charts(at, rng):
    at.add(box(2.7, 1.7, 0.02).move(0, 0.85, -0.22), "plaster", K.plaster)
    star_chart(at.sub((-0.75, 1.6, -0.2)), rng)
    sea_chart(at.sub((0.4, 1.25, -0.2)), rng)
    calendar(at.sub((1.15, 1.55, -0.2)), rng)
    stage(at, rng, [(0.3, [(1.1, lambda a: sea_chart(a, rng, 0.8, 0.4, False)), (0.4, lambda a: 0)])])


@trial
def beams(at, rng):
    at.add(box(4.6, 2.0, 0.02).move(0.45, 0.8, -0.22), "plaster", K.plaster)
    drying(at, (-1.7, 1.6, -0.1), (0.4, 1.6, -0.1), rng)
    pegs(at.sub((1.5, 1.55, -0.21)), rng)
    pegs(at.sub((-1.0, 0.85, -0.21)), rng, ("scarf", "bag", "robe"), 0.45)
    stage(at, rng, [(-0.0001, [(1.0, lambda a: shoes(a, rng, ("cloth", "small", "clogs", "sandals", "boots")))])])
    straw_hat(at.sub((1.1, 0, 0)), rng, wall=False)


@trial
def sleep(at, rng):
    stage(at, rng, [(0.0, [(0.45, lambda a, c=c: cat(a, rng, c)) for c in COATS]), (-0.55, [(0.9, lambda a: quilt(a, rng)), (0.55, lambda a: cushions(a, rng)), (0.55, lambda a: cushion(a, rng, color=T.jade, square=True)), (0.45, lambda a: fish_bowl(a, rng)), (0.35, lambda a: bird_cage(a, rng, 0))])])


@trial
def toys(at, rng):
    stage(at, rng, [(0.0, [(0.65, lambda a: go_board(a, rng)), (0.5, lambda a: scales(a, rng)), (0.3, lambda a: magnifier(a, rng)), (0.3, lambda a: gears(a, rng)), (0.5, lambda a: clockwork(a, rng))]),
                    (0.7, [(0.2, lambda a: tumbler(a, rng)), (0.3, lambda a: top(a, rng)), (0.55, lambda a: toy_boats(a, rng)), (0.25, lambda a: pinwheel(a, rng)), (0.4, lambda a: abacus(a, rng)), (0.4, lambda a: abacus(a, rng, up=True)), (0.2, lambda a: sand_glass(a, rng))])], 2.6)
    kite(at.sub((0.9, 1.55, -0.2)), rng)


@trial
def science(at, rng):
    stage(at, rng, [(-0.0001, [(0.7, lambda a: celestial_globe(a, rng)), (0.7, lambda a: telescope(a, rng)), (0.45, lambda a: celestial_globe(a, rng, 0.11, 0.34, floor=False)), (0.45, lambda a: armillary(a, rng))])])
    telescope(at.sub((1.6, 0, 0), 1.9), rng)


@trial
def close(at, rng):
    for i, q in enumerate(("ginger", "tabby", "white", "siamese")):
        cat(at.sub(((i - 1.5) * 0.42, 0, 0)), rng, q)
    for i, q in enumerate(("dumplings", "buns", "greens", "fish")):
        plate(at.sub(((i - 1.5) * 0.32, 0.3, 0)), rng, q)


@trial
def craft(at, rng):
    stage(at, rng, [(-0.0001, [(1.05, lambda a: spinning_wheel(a, rng)), (0.65, lambda a: wool_basket(a, rng)), (0.85, lambda a: embroidery(a, rng)), (0.8, lambda a: dipping_rack(a, rng))])])


@trial
def music(at, rng):
    stage(at, rng, [(-0.0001, [(1.3, lambda a: zither(a, rng)), (0.6, lambda a: drum(a, rng)), (0.65, lambda a: flute(a, rng)), (0.4, lambda a: blossom(a, rng))]),
                    (-1.35, [(0.3, lambda a: wind_bells(a, rng)), (0.3, lambda a: wind_bells(a, rng, "bell")), (0.3, lambda a: hung_floats(a, rng)), (0.4, lambda a: bird_cage(a, rng))])])


@trial
def sea(at, rng):
    stage(at, rng, [(0.0, [(0.5, lambda a: floats(a, rng)), (0.5, lambda a: shells(a, rng))]),
                    (-0.45, [(0.3, lambda a, q=q: mask(a.sub((0, 0, -0.18)), rng, q)) for q in ("fox", "rabbit", "elder", "sun")]),
                    (-0.9, [(0.3, lambda a, q=q: mask(a.sub((0, 0, -0.18)), rng, q)) for q in ("ogre", "hero", "moon")])], 1.3)


@trial
def mouse(at, rng):
    at.add(box(0.5, 0.3, 0.02).move(0, 0.15, -0.01), "plaster", K.plaster)
    at.add(box(0.5, 0.02, 0.2).move(0, -0.01, 0.1), "wood", K.plank)
    mouse_hole(at, rng)


if __name__ == "__main__":
    for name in sys.argv[1:] or TRIALS:
        m, rng, at = build("try_t_" + name, 5)
        at.yaw = 0.0
        TRIALS[name](at, rng)
        m.save(floor=None)
