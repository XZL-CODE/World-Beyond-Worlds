"""World 3, The Sandfall: a desert inside an hourglass.

A thread of sand falls on one great star dune in the middle. The wind blows from the west-north-west and bends around it;
every dune in the fields takes its shape from that wind. East of the dune stands a plateau of layered sandstone, cut by a
canyon whose dry river runs south around the dune to the only water there is: a crescent pool under a wall of sand."""
import heapq

import numpy as np
from numba import njit, prange
from scipy import ndimage

from land import F, Land, _polyline, circle, ellipse, lerp, smax, smin, smooth, spline, union
from noise import blocks_a, fbm_a, ridged_a



class Desert(Land):
    """a Land that levels pads and cuts trails in a window around them, which is ten times quicker"""

    corner = (0, 0)

    def at(self, x, z, field=None):
        g = self.h if field is None else field
        u = np.clip((np.asarray(x, float) + self.span / 2) / self.cell - self.corner[0], 0, g.shape[1] - 1.001)
        v = np.clip((np.asarray(z, float) + self.span / 2) / self.cell - self.corner[1], 0, g.shape[0] - 1.001)
        i, j = u.astype(int), v.astype(int)
        fx, fz = u - i, v - j
        return (g[j, i] * (1 - fx) + g[j, i + 1] * fx) * (1 - fz) + (g[j + 1, i] * (1 - fx) + g[j + 1, i + 1] * fx) * fz

    def _window(self, points, margin, work):
        q = np.asarray(points, float)
        lo = np.clip(((q.min(0) - margin + self.span / 2) / self.cell).astype(int), 0, self.size - 2)
        hi = np.clip(((q.max(0) + margin + self.span / 2) / self.cell).astype(int) + 2, 2, self.size)
        cut = (slice(lo[1], hi[1]), slice(lo[0], hi[0]))
        names = ("X", "Z", "h", "path", "lush")
        whole = {k: getattr(self, k) for k in names}
        for k in names:
            setattr(self, k, whole[k][cut])
        self.corner = (lo[0], lo[1])
        out = work()
        for k in names[2:]:
            whole[k][cut] = getattr(self, k)
        for k in names:
            setattr(self, k, whole[k])
        self.corner = (0, 0)
        return out

    def pad(self, x, z, r, soft=10.0, **more):
        return self._window([(x, z)], r + soft * 1.4 + 4, lambda: Land.pad(self, x, z, r, soft, **more))

    def trail(self, points, width=2.2, soft=5.0, **more):
        return self._window(points, 24 + soft * 2, lambda: Land.trail(self, points, width, soft, **more))


L = Desert("sandfall", span=1536, size=2049)
X, Z = L.X, L.Z
R = np.hypot(X, Z)

WIND = np.radians(14.0)              # the wind blows towards +x, and a little towards +z
REPOSE = 0.625                       # as steep as dry sand can lie: 32 degrees
POOL = (-300, 206)
WATER = 3.2


def wind_at(x, z, r0=165.0):
    """unit wind, flowing around the great dune the way a stream goes round a stone"""
    c, s = np.cos(WIND), np.sin(WIND)
    u, v = x * c + z * s, -x * s + z * c
    r2 = np.maximum(u * u + v * v, r0 * r0)
    k = 0.8 * r0 * r0 / r2
    a, b = 1 - k * (u * u - v * v) / r2, -2 * k * u * v / r2
    l = np.hypot(a, b) + 1e-6
    a, b = a / l, b / l
    return a * c - b * s, a * s + b * c


# ---- the floor of the desert falls gently to the pool
from_pool = np.hypot(X - POOL[0], Z - POOL[1])
base = 4.4 + 11 * smooth(40, 620, from_pool) + 1.6 * fbm_a(X, Z, 0.0062, 3, 5) * smooth(50, 140, from_pool)
base = base.astype(F)

# ---- sandstone: the same layers lie under the whole land, so every cliff and butte steps at the same heights
#         top of the layer, rise over run of its face
LAYERS = [(12.0, 0.55), (15.5, 0.72), (27.0, 6.5), (29.6, 0.62), (39.0, 6.0), (41.2, 0.7), (45.5, 4.0), (47.8, 0.6), (60.0, 7.0), (62.5, 0.8), (90.0, 6.0)]
ys, xs = [0.0], [0.0]
for top, grade in LAYERS:
    xs.append(xs[-1] + (top - ys[-1]) / grade)
    ys.append(top)
ys, xs = np.array(ys), np.array(xs)
CLIFF = np.interp(15.5, ys, xs)      # where the first wall starts


def ledges(d):
    """height of the rock this far in from the foot of its lowest wall"""
    return np.interp(d + CLIFF, xs, ys).astype(F)


wx = X + 15 * fbm_a(X, Z, 0.011, 3, 1) + 4 * fbm_a(X, Z, 0.045, 3, 3)
wz = Z + 15 * fbm_a(X, Z, 0.011, 3, 2) + 4 * fbm_a(X, Z, 0.045, 3, 4)
gully = ridged_a(X, Z, 0.021, 3, 11)
flute = fbm_a(X, Z, 0.16, 2, 12)
joint = blocks_a(X, Z, 0.075, 14)


def stone(d, bite=9.0):
    """d: metres inside the outline. Gullies bite back into the walls, joints make them stand in columns"""
    return ledges(d - bite * smooth(0.45, 0.95, gully) - 0.9 * flute - 1.5 * joint)


plateau = -union([ellipse(wx, wz, 379, -22, 140, 124), ellipse(wx, wz, 392, -165, 136, 118), ellipse(wx, wz, 354, -292, 106, 76)], 30)
top = 58.5 + 3.2 * fbm_a(X, Z, 0.012, 3, 21) - 7 * smooth(420, 520, X)
# joints have opened into long parallel clefts, and left fins of rock between them
cleft = np.cos((X * 0.96 + Z * 0.28 + 9 * fbm_a(X, Z, 0.014, 2, 23)) * 2 * np.pi / 27)
top -= 15 * smooth(0.35, 0.9, cleft) * smooth(-0.35, 0.15, fbm_a(X, Z, 0.0085, 2, 24)) * smooth(384, 404, X + 0.2 * Z)
rock = np.minimum(stone(plateau, 12), top)
# a second storey stands on the plateau: temples of the upper layers
for x, z, rx, rz, turn, y in [(448, -58, 34, 58, 0.25, 88.0), (452, -196, 30, 40, -0.3, 80.0), (420, 48, 26, 22, 0.0, 74.0), (330, -268, 11, 9, 0.0, 78.0), (430, -300, 26, 20, 0.5, 84.0)]:
    d = -ellipse(lerp(X, wx, 0.6), lerp(Z, wz, 0.6), x, z, rx, rz, turn)
    d = d - 7 * smooth(0.45, 0.95, gully) - 0.9 * flute - 1.5 * joint
    rock = np.maximum(rock, np.minimum(np.interp(d + np.interp(58, ys, xs), xs, ys), y + 1.6 * flute + 2 * joint))

#        x     z    rx  rz  turn  top: from a crumbled block to a needle
BUTTES = [(-352, -292, 58, 46, 0.4, 41.0), (-402, -352, 27, 23, 0.2, 78.0), (-330, -372, 15, 13, 0.0, 64.0),
          (-452, 30, 34, 26, 1.1, 61.0), (-425, 74, 14, 12, 0.0, 46.0), (-86, -478, 34, 26, 0.3, 66.0), (-28, -505, 18, 15, 0.0, 84.0),
          (196, -432, 27, 22, 0.7, 60.0), (212, 318 + 128, 26, 21, 0.4, 47.0), (352, 322, 38, 27, -0.5, 62.0), (402, 282, 13, 12, 0.0, 74.0),
          (-392, 352, 36, 25, 0.6, 45.0), (-446, 318, 17, 14, 0.2, 60.0), (182, 168, 12, 10, 0.3, 37.0)]
for x, z, rx, rz, turn, y in BUTTES:
    d = -ellipse(lerp(X, wx, 0.55), lerp(Z, wz, 0.55), x, z, rx, rz, turn)
    if y > 60 and max(rx, rz) < 30:
        d = d * np.clip(1.25 - 0.006 * (rock * 0 + y), 0.7, 1.2)
    crown = y + 0.02 * (X - x) + 1.6 * flute + 2.2 * joint
    rock = np.maximum(rock, np.minimum(stone(d, 3.5 if rx < 30 else 6), crown))
# low outcrops: the bones of the land coming through the sand
bones = ridged_a(X, Z, 0.0085, 4, 44)
rock = np.maximum(rock, base - 7 + 11.5 * smooth(0.52, 0.86, bones) * smooth(230, 300, R) * smooth(560, 500, R))
L.h = rock.astype(F)
L.log("rock")
L.erode(130_000, floor=17.0, seed=20261228, steps=40, bite=0.1)
L.crags(0.55, strata=0.9, above=15.0)

HALL = (366, -312)
L.h = np.maximum(L.h, ledges(58 - np.hypot(wx - HALL[0], wz - HALL[1])).clip(None, 57.5 + 1.2 * joint)).astype(F)
rock_top = ndimage.gaussian_filter(L.h, 8)

# ---- the red canyon: a slot that widens and pinches, its walls cut by water into waves
canyon = [(250, 126), (278, 112), (304, 88), (311, 52), (289, 18), (297, -22), (337, -42), (363, -78), (341, -121), (333, -166), (362, -200), (388, -236), (378, -274), (372, -296)]
P = spline(canyon)
run = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(P, axis=0).T))])
length = run[-1]
D, T = _polyline(X, Z, P, 60)
wave = 1.7 * np.sin(T * 0.085 + 2.6 * fbm_a(X, Z, 0.03, 2, 31)) + 3.4 * fbm_a(X, Z, 0.05, 3, 32)
half = 3.7 + 0.9 * np.sin(T * 0.043 + 1.0) + 5.5 * smooth(34, 0, T) + 1.2 * smooth(length - 50, length, T)
floor_y = np.interp(T, [0, 40, length * 0.55, length], [13.2, 15.5, 21.5, 28.0])
SLOT = np.array([(0, 0), (0.5, 0.35), (1.3, 3.0), (2.0, 9.5), (3.4, 11.0), (4.2, 18), (5.0, 24.5), (7.0, 26.2), (8.0, 33), (9.2, 38), (12, 40), (13.4, 48), (16, 60)])
off = np.maximum(D - half - wave * np.clip(1 - 0.02 * (L.h - floor_y), 0.55, 1) - 0.35 * flute, 0)
slot = floor_y + np.interp(off, SLOT[:, 0], SLOT[:, 1])
L.h = np.where(D < 59, np.minimum(L.h, slot), L.h).astype(F)
# clefts that drain the plateau into it; steep, but one can climb out by them
for q in [[(311, 52), (350, 58), (384, 78), (414, 78)], [(337, -42), (372, -28), (404, -36), (432, -20)], [(341, -121), (376, -128), (404, -118), (428, -128)], [(388, -236), (416, -244), (452, -250), (482, -240)]]:
    Q = spline(q)
    D2, T2 = _polyline(X, Z, Q, 40)
    far = np.hypot(*np.diff(Q, axis=0).T).sum()
    off = np.maximum(D2 - 1.6 - 1.1 * np.sin(T2 * 0.13) - 0.5 * wave, 0)
    side_floor = float(L.at(*q[0], floor_y)) + 1.2 + 34 * smooth(0.05, 1.0, T2 / far)
    L.h = np.where(D2 < 39, np.minimum(L.h, side_floor + np.interp(off, SLOT[:, 0], SLOT[:, 1])), L.h).astype(F)
# its far end: a round hall open to the sky
d = circle(wx * 0.3 + X * 0.7, wz * 0.3 + Z * 0.7, *HALL, 18) - 1.2 * flute
L.h = np.minimum(L.h, 28.0 + np.interp(np.maximum(d, 0), SLOT[:, 0], SLOT[:, 1])).astype(F)
carved = np.maximum(smooth(3, 0, D - half - wave), smooth(3, 0, d))
rock = L.h.copy()
L.log("canyon")


# ---- sand
@njit(parallel=True, fastmath=True)
def _barchans(X, Z, h, rows, repose):
    """crescents: a long back to the wind, a brink, a slip face at the angle of repose, horns that run ahead"""
    n, m = X.shape
    cell = X[0, 1] - X[0, 0]
    for j in prange(n):
        for q in range(len(rows)):
            x, z, ca, sa, wide, high, skew = rows[q, 0], rows[q, 1], rows[q, 2], rows[q, 3], rows[q, 4], rows[q, 5], rows[q, 6]
            reach = wide * 1.5
            if abs(Z[j, 0] - z) > reach:
                continue
            a = max(0, int((x - reach - X[0, 0]) / cell))
            b = min(m, int((x + reach - X[0, 0]) / cell) + 1)
            for i in range(a, b):
                dx, dz = X[j, i] - x, Z[j, i] - z
                u, v = dx * ca + dz * sa, (-dx * sa + dz * ca) / (wide * 0.5)
                v += skew * 0.25 * (1 - v * v)
                if abs(v) >= 1:
                    continue
                w = 1 - v * v
                brink = 0.62 * wide * (1 - np.sqrt(w)) * (1 + skew * v * 0.5) * 1.1 - 0.1 * wide
                crest = high * w ** 0.85
                s = u - brink
                if s > 0:
                    y = crest - repose * s
                else:
                    back = 0.95 * wide * np.sqrt(w) + 1e-3
                    t = -s / back
                    if t >= 1:
                        continue
                    # rises slowly, steepens, and is almost level where it meets the brink
                    y = crest * (1 - t * t * (1.9 - 0.9 * t))
                if y > h[j, i]:
                    h[j, i] = y
    return h


@njit(fastmath=True)
def _settle(h, bed, cell, repose):
    """sand steeper than it can lie slides away until no slope is steeper than this; rock stays"""
    n, m = h.shape
    a, b = repose * cell, repose * cell * 1.41421
    for _ in range(2):
        for turn in range(4):
            sj, si = 1 if turn < 2 else -1, 1 if turn % 2 == 0 else -1
            for j in range(1, n - 1) if sj > 0 else range(n - 2, 0, -1):
                for i in range(1, m - 1) if si > 0 else range(m - 2, 0, -1):
                    top = min(h[j - sj, i] + a, h[j, i - si] + a, h[j - sj, i - si] + b, h[j - sj, i + si] + b)
                    if h[j, i] > top:
                        h[j, i] = max(top, bed[j, i])
    return h


def star(arms, high):
    """the dune that the falling sand built: a heap as steep as sand can lie, drawn out by the wind into winding ridges"""
    out = np.zeros_like(X) - 50
    for k, pts in enumerate(arms):
        A = spline(pts, 3.0)
        D, T = _polyline(X, Z, A, 260)
        T = ndimage.gaussian_filter(T, 5)                      # the nearest point jumps from bend to bend; sand does not
        mile = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(A, axis=0).T))])
        s = np.clip(T / mile[-1], 0, 1)
        line = [np.interp(T, mile, A[:, c]) for c in (0, 1)]
        ahead = [np.interp(np.minimum(T + 6, mile[-1]), mile, A[:, c]) - np.interp(np.maximum(T - 6, 0), mile, A[:, c]) for c in (0, 1)]
        side = np.tanh((ahead[0] * (Z - line[1]) - ahead[1] * (X - line[0])) * 0.05)
        # the lee side of each bend lies a little steeper
        steep = REPOSE * (0.94 + 0.06 * np.sin(s * 9 + k * 2.1) * side)
        out = np.maximum(out, high * (1 - s) ** 0.96 + 2.5 * np.sin(s * 14 + k) * s * (1 - s) * 4 - steep * D)
    return out.astype(F)


ARMS = [[(0, 0), (20, 40), (6, 84), (-22, 126), (-10, 172), (26, 214), (30, 244)],
        [(0, 0), (-46, -18), (-92, 4), (-140, -14), (-182, -56), (-232, -66)],
        [(0, 0), (22, -44), (68, -78), (74, -130), (112, -172), (166, -190)],
        [(0, 0), (50, 14), (96, -8), (142, 20), (196, 14), (226, 34)],
        [(0, 0), (-34, -40), (-28, -88), (-62, -130), (-58, -178)],
        [(0, 0), (-34, 30), (-58, 76), (-104, 102), (-120, 146)]]
dune = star(ARMS, 95.0)
L.log("great dune")

rng = np.random.default_rng(31)
# where nothing may be buried: x, z, radius
OPEN = [(0, 402, 46), (*POOL, 66), (238, 262, 48), (-150, 372, 44), (214, 150, 34), (92, 268, 20), (0, 214, 20), (-196, 262, 18), (-160, 212, 26), (-124, -300, 74), (-352, -292, 40)]
RIVER = [(250, 126), (226, 158), (224, 206), (184, 244), (126, 286), (62, 312), (-10, 318), (-72, 300), (-140, 306), (-196, 290), (-244, 252), (-268, 226)]
river_d, _ = _polyline(X, Z, spline(RIVER, 4.0), 80)


def fields(count, size, where, seed, tall=0.112):
    """crescents of one size, thrown over the land where a field of them lies; none closer than its own width allows"""
    g = np.random.default_rng(seed)
    out = []
    for _ in range(count * 14):
        x, z = g.uniform(-600, 600, 2)
        k = float(L.at(x, z, where))
        if g.uniform() > k:
            continue
        w = size * g.uniform(0.72, 1.3)
        if any(np.hypot(x - a, z - b) < r + w * 0.62 for a, b, r in OPEN) or float(L.at(x, z, river_d)) < w * 0.5 + 9:
            continue
        if any(np.hypot(x - q[0], z - q[1]) < 0.5 * (w + q[4]) * 0.74 for q in out):
            continue
        c, s = wind_at(np.array(x), np.array(z))
        out.append((x, z, float(c), float(s), w, w * tall * g.uniform(0.85, 1.15), g.uniform(-0.7, 0.7)))
        if len(out) >= count:
            break
    return out


bare = smooth(-22, -8, -np.maximum(rock - base - 3, 0)) * smooth(205, 225, R) * smooth(575, 545, R)
north = smooth(-60, -160, Z)
west = smooth(-150, -230, X) * smooth(170, 60, Z)
south = smooth(190, 240, Z)
big = bare * np.clip(north + west, 0, 1)
crescents = fields(46, 122, big, 1) + fields(46, 78, bare * np.clip(0.4 * north + 0.5 * west + south, 0, 1), 2) + fields(70, 44, bare, 3) + fields(70, 30, bare * (0.25 + south), 4)
# a few are set by hand, for the first view
for x, z, w, high in [(-84, 262, 92, 12.0), (58, 356, 74, 9.5), (-66, 372, 58, 7.0), (152, 318, 62, 7.5), (128, 214, 66, 8.0), (-176, 334, 50, 6.0)]:
    c, s = wind_at(np.array(x), np.array(z))
    crescents.append((x, z, float(c), float(s), w, high, 0.35 * np.sin(x)))
sand = _barchans(X, Z, np.zeros_like(X), np.array(crescents), REPOSE)
sand = sand + base + 0.9 * fbm_a(X, Z, 0.013, 2, 9) + 0.6
L.log(f"{len(crescents)} crescents")

# long dunes along the wind: a wall of sand holds the pool in its arm, another carries the heads
for pts, high in [([(-392, 118), (-352, 128), (-318, 138), (-272, 128), (-228, 142), (-190, 134)], 25.0), ([(-404, 204), (-380, 236), (-352, 262), (-308, 270), (-262, 296)], 17.0),
                  ([(-258, 420), (-190, 410), (-134, 418), (-84, 440), (-50, 436)], 10.0), ([(60, 392), (118, 380), (170, 396), (232, 388)], 9.0),
                  ([(-300, -420), (-236, -404), (-168, -424), (-110, -404)], 17.0), ([(20, -330), (84, -346), (150, -330), (212, -352), (252, -340)], 22.0),
                  ([(40, -420), (104, -408), (150, -470)], 16.0)]:
    A = spline(pts, 3.0)
    D, T = _polyline(X, Z, A, 90)
    full = np.hypot(*np.diff(A, axis=0).T).sum()
    s = np.clip(T / full, 0, 1)
    crest = high * np.clip(np.sin(s * np.pi), 0, 1) ** 0.6 * (0.86 + 0.14 * np.sin(T * 0.055))
    sand = np.maximum(sand, base + np.where(D < 88, crest - REPOSE * 0.86 * D, 0))

# the low rise with the ruined court, and dunes that lean on the glass
rise = 17 * np.exp(-((X / 80) ** 2 + (np.maximum(Z - 398, 0) / 60) ** 2) * 0.9)
sand = np.maximum(sand, base + np.minimum(rise + 1.2 * np.sin(X * 0.05), 0.60 * (Z - 356 - 0.0016 * X * X)))
turn = np.arctan2(Z, X)
k = turn * 9 + 1.1 * np.sin(turn * 3 + 1) + 0.7 * np.sin(turn * 5) + 0.012 * (R - 560)
ridge = np.clip(1 - np.abs((k / np.pi) % 2 - 1), 0, 1)                      # sharp crests that climb outwards
lean = (17 + 25 * ridge**1.15 + 5 * np.sin(turn * 2 + 0.6)) * np.clip((R - 508 - 14 * np.sin(turn * 4)) / 92, 0, 1.05) ** 1.7
sand = np.maximum(sand, base + lean)
sand = smax(sand, dune, 3 + 13 * smooth(60, 190, R))

# wind heaps sand against the feet of the rocks, and leaves none in the canyon or on the walls
c, s = wind_at(X, Z)
foot = ndimage.maximum_filter(ndimage.gaussian_filter(np.where(rock > base + 9, 1.0, 0.0)[::2, ::2], 1), 15)
foot = ndimage.zoom(ndimage.gaussian_filter(foot, 6), 2049 / foot.shape[0], order=1)
sand = sand + 4.2 * smooth(0.1, 1.0, foot) * (0.55 + 0.45 * fbm_a(X, Z, 0.03, 2, 6))
sand -= 30 * carved
hollow = np.exp(-((np.maximum(np.hypot((X + 124) / 1.15, Z + 300) - 14, 0) / 34) ** 2))
sand = lerp(sand, base + 3 - 10 * hollow, smooth(0.02, 0.5, hollow))                   # the bowl where the manta sleeps
h = np.maximum(rock, sand).astype(F)
L.h = _settle(h, np.minimum(rock, h), L.cell, REPOSE)
L.log("settled")

# ---- the dry river, and the pool it still feeds from below
L.river(RIVER, width=11, depth=1.1, bank=12, fall=([0, 80, 420, 700], [13.0, 10.6, 5.6, 4.0]))
outer, inner = circle(X, Z, POOL[0], POOL[1], 38), circle(X, Z, POOL[0] + 3, POOL[1] - 19, 31)
crescent = smax(outer, -inner, 5) + 0.9 * fbm_a(X, Z, 0.07, 2, 51)
shore = np.exp(-((np.maximum(np.hypot(X - POOL[0], Z - POOL[1] + 6) - 38, 0) / 15) ** 2))
L.h = lerp(L.h, np.clip(L.h, WATER + 0.55, WATER + 1.5), shore).astype(F)
L.h = np.where(crescent < 9, np.minimum(L.h, WATER + 0.13 * crescent), L.h)
L.h = np.where(crescent < 0, np.maximum(WATER + 0.2 * crescent, WATER - 1.7), L.h).astype(F)

# ---- places people use
court = (0, 402)
sundial = (238, 262)
L.pad(*court, 15.5, soft=9)
L.pad(POOL[0] + 4, POOL[1] - 18, 14, soft=8, y=WATER + 1.1)
L.pad(*sundial, 18.5, soft=13)
L.pad(-150, 372, 13, soft=12, rz=7)
L.pad(214, 150, 10, soft=9)
L.pad(92, 268, 5.5, soft=7)
L.pad(0, 214, 5, soft=8)
L.pad(-196, 262, 4, soft=9, y=8.5)
yt = L.pad(0, 0, 2.2, soft=5)
EMBER = {"ember_start": (-232, 34), "ember_1": (-290, -4), "ember_2": (-352, -36), "ember_3": (-404, -84), "ember_4": (-424, -152), "ember_5": (-392, -214)}
for k, (x, z) in EMBER.items():
    L.pad(x, z, 5.5 if k != "ember_start" else 7, soft=9)
ye = L.pad(-352, -292, 9, soft=5, y=42.0)
yc = L.pad(334, -330, 7, soft=6, y=59.0)
L.pad(285, -104, 17, soft=5, rz=7, y=57.0)
yv = L.pad(116, -338, 3.5, soft=5)

W = 2.6
L.trail([(0, 390), (6, 380), (-10, 352), (-22, 334), (-10, 318), (4, 286), (6, 250), (0, 214)], W, name="first", grade=0.4)
L.trail([(0, 214), (16, 206), (-6, 172), (-22, 126), (6, 84), (20, 40), (4, 5)], 1.5, soft=1.6, grade=0.6, wear=0.45, name="summit")
L.trail([(-22, 334), (-62, 344), (-104, 352), (-146, 358)], W, name="heads", grade=0.4)
L.trail([(-146, 358), (-178, 330), (-196, 266)], 2.2, name="arch", grade=0.45)
L.trail([(-196, 266), (-236, 262), (-262, 206), (-282, 190), (-296, 188)], W, name="oasis", grade=0.4)
L.trail([(4, 286), (44, 292), (92, 270), (146, 272), (194, 266), (238, 262)], W, name="sundial", grade=0.4)
L.trail([(238, 262), (240, 218), (228, 180), (214, 152)], W, name="glassblower", grade=0.4)
L.trail([(214, 152), (240, 134), *canyon[:-1], (HALL[0] + 4, HALL[1] + 9)], 2.0, soft=1.0, wear=0.5, name="canyon", grade=0.35)
a = np.linspace(1.1, -2.5, 10)
L.trail([(HALL[0] + np.cos(t) * 19, HALL[1] + np.sin(t) * 19) for t in a] + [(334, -330)], 3.6, soft=1.6, wear=0.6, name="hall", grade=0.46, ends=(28.0, yc))
RIM = [(334, -330), (316, -300), (314, -250), (306, -190), (302, -140), (294, -106)]
NORTH = [(334, -330), (300, -352), (262, -372), (216, -376), (176, -356), (140, -340), (116, -338)]
L.trail(RIM, 2.4, name="rim", grade=0.4)
L.trail(NORTH, 2.4, soft=6, name="north", grade=0.46)
L.trail([(116, -338), (66, -318), (10, -300), (-50, -282), (-100, -292), (-124, -300)], 2.2, name="basin", grade=0.45, wear=0.6)
L.trail([(-124, -300), (-190, -270), (-252, -262), (-310, -236), (-392, -214)], 2.2, name="west", grade=0.45, wear=0.6)
L.trail([(-296, 172), (-250, 160), (-214, 118), (-210, 74), (-232, 34)], W, name="ember_0", grade=0.45)
L.trail([*EMBER.values()], 2.2, soft=4, name="ember", grade=0.45, wear=0.7)
L.trail([(-392, -214), (-408, -250), (-412, -290), (-392, -322), (-352, -332), (-314, -312), (-312, -280), (-334, -276), (-352, -290)], 2.6, soft=3.5, name="ember_end", grade=0.42, ends=(None, ye))
L.trail([(214, 152), (164, 150), (128, 178), (60, 204), (0, 214)], 2.2, name="ring_east", grade=0.42, wear=0.7)
L.trail([(-296, 172), (-240, 208), (-204, 230), (-160, 238), (-112, 228), (-60, 216), (0, 214)], 2.2, name="ring_west", grade=0.42, wear=0.7)

L.h = _settle(L.h, np.minimum(rock, L.h), L.cell, REPOSE * 1.06)

# where the sand has slid out from under the two paths on the plateau, they go down into the cleft and up again
L.trail(RIM, 2.4, soft=8, name="rim", grade=0.55)
L.trail(NORTH, 2.4, soft=8, name="north", grade=0.6)


# ---- nobody is caught in a cleft
@njit
def _home(h, flat, i, j, cell):
    """where one can walk to this place from: up slopes of 46 degrees, down anything, over steps of a metre"""
    n = h.shape[0]
    ok = np.zeros((n, n), np.bool_)
    line = np.empty((n * n, 2), np.int32)
    ok[j, i] = True
    line[0] = i, j
    a, b = 0, 1
    while a < b:
        i, j = line[a]
        a += 1
        for y in range(max(j - 3, 0), min(j + 4, n)):
            for x in range(max(i - 3, 0), min(i + 4, n)):
                if ok[y, x]:
                    continue
                up, far = h[j, i] - h[y, x], np.hypot(x - i, y - j) * cell
                if (far < 1.5 * cell and up <= 1.036 * far and (flat[y, x] or up <= -0.4 * far)) or (-2.0 < up <= 1.1 and flat[j, i] and flat[y, x]):
                    ok[y, x] = True
                    line[b] = x, y
                    b += 1
    return ok


@njit
def _way_out(h, ok, pit, cell):
    """the way from this hollow to where one can walk home that asks for the least digging"""
    n, m = h.shape
    cost = np.full((n, m), np.inf)
    came = np.full((n, m), -1, np.int64)
    heap = [(0.0, 0)]
    heap.pop()
    for j in range(n):
        for i in range(m):
            if pit[j, i]:
                cost[j, i] = 0.0
                heapq.heappush(heap, (0.0, j * m + i))
    while heap:
        c, at = heapq.heappop(heap)
        j, i = at // m, at % m
        if c > cost[j, i]:
            continue
        if ok[j, i]:
            out = [at]
            while came[out[-1] // m, out[-1] % m] >= 0:
                out.append(came[out[-1] // m, out[-1] % m])
            return out[::-1]
        for y in range(max(j - 1, 0), min(j + 2, n)):
            for x in range(max(i - 1, 0), min(i + 2, m)):
                far = np.hypot(x - i, y - j) * cell
                if far == 0:
                    continue
                up = h[y, x] - h[j, i]
                d = c + far + 5 * max(up - 0.7 * far, 0) + max(-up - 0.7 * far, 0)
                if d < cost[y, x]:
                    cost[y, x] = d
                    came[y, x] = at
                    heapq.heappush(heap, (d, y * m + x))
    return [0]


def ways_out(home, least=5.0, room=60):
    """a faint track is worn out of every hollow in which somebody could stand and could not leave"""
    for turn in range(5):
        gz, gx = np.gradient(L.h, L.cell)
        flat = np.hypot(gx, gz) < 1.036
        ok = _home(L.h, flat, int((home[0] + L.span / 2) / L.cell), int((home[1] + L.span / 2) / L.cell), L.cell)
        sure = ndimage.binary_erosion(ok & flat, iterations=2)
        spots, n = ndimage.label(~ok & flat & (R < 548), np.ones((3, 3)))
        wide = ndimage.sum(np.ones_like(spots), spots, range(1, n + 1)) * L.cell**2
        L.log(f"hollows without a way out: {n}, {wide.sum():.0f} square metres, {(wide >= least).sum()} to stand in")
        for k in np.flatnonzero(wide >= least):
            jj, ii = np.where(spots == k + 1)
            a, b = max(jj.min() - room, 0), max(ii.min() - room, 0)
            cut = (slice(a, jj.max() + room), slice(b, ii.max() + room))
            out = np.array(_way_out(L.h[cut], sure[cut], spots[cut] == k + 1, L.cell))
            if len(out) < 4:
                continue
            q = np.stack([X[0, b + out % L.h[cut].shape[1]], Z[a + out // L.h[cut].shape[1], 0]], -1).astype(float)
            q = q[np.unique(np.append(np.arange(0, len(q), 5), len(q) - 1))]
            L.trail(q, 1.7, soft=2.2, grade=0.72, wear=0.55)
        if not (wide >= least).any():
            return


ways_out((0, 395))

# ---- what covers the ground
s = L.slope()
sandy = smooth(0.05, 0.7, L.h - rock) * (1 - 0.85 * smooth(10, 3, river_d) * (R < 480))
pan = smooth(1.7, 0.7, L.h - base) * smooth(0.12, 0.05, ndimage.gaussian_filter(s, 6)) * smooth(0.45, 0.6, 0.5 + 0.5 * fbm_a(X, Z, 0.018, 3, 71)) * smooth(230, 270, R)
L.extra = np.clip(np.maximum(sandy * (1 - 0.8 * pan), 0.9 * carved * (s < 0.7)), 0, 1).astype(F)
damp = np.exp(-((np.maximum(crescent, 0) / 9) ** 2)) * (L.h > WATER + 0.12)
L.lush = np.clip(damp * (0.7 + 0.5 * fbm_a(X, Z, 0.05, 3, 72)) + 0.5 * smooth(13, 5, river_d) * smooth(280, 80, from_pool) * (0.5 + 0.5 * fbm_a(X, Z, 0.04, 3, 73)), 0, 1).astype(F)
L.lush *= smooth(0.7, 0.4, s) * (1 - smooth(0.3, 0.6, L.path))

keep = [(*court, 24), (*sundial, 26), (214, 150, 14), (92, 268, 8), (0, 214, 10), (-150, 372, 18), (POOL[0] + 4, POOL[1] - 18, 13), (-352, -292, 12), (334, -330, 9)]
keep += [(x, z, 9) for x, z in EMBER.values()]
dry = L.h > WATER + 0.25
inside = smooth(570, 540, R)
bank = smooth(20, 9, river_d) * smooth(4.5, 7.5, river_d) * (s < 0.6)
grove = damp * smooth(0.5, 0.25, s)
L.scatter("palm", 5.2, dry * grove * 0.62, seed=3, scale=(0.75, 1.25), variants=3, sink=0.1, lean=0.05, avoid=keep, keep_off_path=1.8)
L.scatter("reed", 1.5, (np.abs(crescent + 0.4) < 1.6) * (0.35 + 0.65 * smooth(-0.1, 0.3, fbm_a(X, Z, 0.06, 2, 74))), seed=4, scale=(0.7, 1.3), variants=2, keep_off_path=0.5,
          avoid=[(POOL[0] + 4, POOL[1] - 18, 9)])
L.scatter("poplar", 12.0, dry * inside * np.clip(0.42 * bank + 0.35 * damp, 0, 1) * (carved < 0.1), seed=5, scale=(0.75, 1.3), variants=3, sink=0.15, lean=0.04, avoid=keep, keep_off_path=2.6)
hollows = sandy * smooth(3.4, 1.4, L.h - base) * smooth(0.35, 0.15, s) * smooth(215, 240, R)
clumps = smooth(0.5, 0.75, 0.5 + 0.5 * fbm_a(X, Z, 0.022, 3, 75))
L.scatter("tamarisk", 9.0, dry * inside * np.clip(0.36 * bank + 0.16 * hollows * clumps + 0.3 * damp, 0, 1), seed=6, scale=(0.7, 1.35), variants=2, sink=0.1, avoid=keep, keep_off_path=2.2)
L.scatter("thorn", 5.0, dry * inside * np.clip(0.2 * bank + 0.20 * clumps * smooth(0.45, 0.2, s) * smooth(5, 2, L.h - base) * (R > 215) + 0.05 * (rock > L.h - 0.1) * (s < 0.5), 0, 1), seed=7,
          scale=(0.6, 1.4), variants=2, sink=0.04, align=0.5, avoid=keep, keep_off_path=1.5)
L.scatter("tumble", 24.0, inside * hollows * 0.13, seed=8, scale=(0.7, 1.25), variants=1, sink=0.05, avoid=keep, keep_off_path=0.5)
wall = smooth(1.0, 2.0, s) * (L.h - rock < 0.2) * (carved < 0.02) * (L.h > 13)
L.scatter("crag", 8.0, wall * 0.42, seed=9, variants=4, sink=0.45, align=0.35, lean=0.06, avoid=keep, keep_off_path=3.6, sizes=lambda x, z, g: 2.0 + 3.6 * g.uniform(0, 1, len(x)) ** 1.6)
cliff = ndimage.maximum_filter(((s > 1.6) & (rock > base + 6))[::4, ::4].astype(F), 9)
talus = ndimage.zoom(ndimage.gaussian_filter(cliff, 1.5), 2049 / cliff.shape[0], order=1) * smooth(1.0, 0.6, s) * (carved < 0.02) * (L.h < 34)
L.scatter("slab", 5.5, np.clip(talus * 0.34 + 0.05 * smooth(0.6, 1.0, L.h > 40) * (rock > L.h - 0.1) + 0.02 * smooth(12, 6, river_d), 0, 1) * inside, seed=10, variants=5, sink=0.3, align=0.5, lean=0.25,
          avoid=keep, keep_off_path=2.0, sizes=lambda x, z, g: 0.45 + 2.6 * g.uniform(0, 1, len(x)) ** 2.6)
L.scatter("slab", 7.0, smooth(0.7, 0.2, D - half - wave + 1.6) * (D < 12) * 0.12, seed=11, variants=5, sink=0.35, align=0.2, lean=0.3, keep_off_path=0.8,
          sizes=lambda x, z, g: 0.35 + 0.9 * g.uniform(0, 1, len(x)) ** 2)

# sand smokes off the crests: points on sharp brinks, turned with the wind
fine = ndimage.gaussian_filter(L.h, 1.6)
curl = -ndimage.laplace(ndimage.gaussian_filter(L.h, 1.2)) / L.cell**2
wc, ws = wind_at(X, Z)
gz, gx = np.gradient(fine, L.cell)
lee = -(np.roll(gx, -3, 1) * wc + np.roll(gz, -3, 0) * ws)
brink = (curl > 0.10) * (L.h > base + 5) * (sandy > 0.5) * (R < 590) * (lee > 0.1) * (L.path < 0.1)
rows = L.scatter("plume", 6.0, brink.astype(F) * 0.9, seed=12, variants=1, keep_off_path=0)
c, s = wind_at(rows[:, 0], rows[:, 2])
rows[:, 3] = np.arctan2(-s, c)                                 # +x of the plume runs down the wind
rows[:, 4] = np.clip((rows[:, 1] - L.at(rows[:, 0], rows[:, 2], base)) / 18, 0.45, 2.0)
rows[:, 5:7] = 0
L.lists["plume"] = rows

# ---- by hand: arches, wind-carved stones
L.put("arch", [(-160, 212, 0.05, 1.15, 0), (246, -368, 0.2, 0.8, 1), (300, 300, 1.2, 0.62, 1)])
at = P[np.searchsorted(run, length * 0.47)]
way = P[np.searchsorted(run, length * 0.47 + 6)] - at
L.put("bridge", [(*at, -np.arctan2(way[0], -way[1]), 1.0, 0)])
L.lists["bridge"][:, 1] = L.at(at[0], at[1], rock_top) + 0.6
L.put("hoodoo", [(-232, 352, 0.3, 1.0, 0), (-246, 366, 2.0, 0.8, 1), (-222, 374, 4.0, 0.7, 2), (-262, 346, 1.0, 0.55, 0), (176, 330, 0.4, 0.9, 1), (190, 344, 2.4, 0.6, 2),
                 (-256, -330, 1.4, 1.1, 0), (-242, -342, 3.0, 0.75, 1), (-330, 306, 0.5, 0.9, 2), (60, -258, 5.0, 0.8, 0)])

along = lambda k: P[np.searchsorted(run, length * k)]
for k, (x, z) in {"arrival": (0, 395), "oasis": (POOL[0] + 4, POOL[1] - 18), "sundial": sundial, **EMBER, "ember_end": (-352, -292), "canyon_in": (258, 122),
                  "canyon_end": (334, -330), "heads": (-150, 372), "head_1": (-162, 372), "head_2": (-150, 373), "head_3": (-138, 372), "glassblower": (214, 150), "well": (92, 268),
                  "dune_foot": (0, 214), "dune_top": (0, 0), "manta_basin": (-124, -300), "vista_a": (-196, 262), "vista_b": (274, -104), "vista_c": (116, -338),
                  "arch": (-160, 212), "hall": HALL, "lamp_1": (8, 392), "lamp_2": (POOL[0] - 8, POOL[1] - 24), "lamp_3": (86, 276), "lamp_4": (222, 246), "lamp_5": (-134, 362),
                  "lamp_6": (222, 142), "lamp_7": (-6, 220), "lamp_8": (-226, 40), "lamp_9": (-344, -284), "lamp_10": tuple(along(0.5)), "lamp_11": (328, -324), "lamp_12": (-108, -286)}.items():
    L.place(k, x, z)
for i in range(6):
    L.place(f"canyon_{i + 1}", *along((i + 0.7) / 6.3))
L.place("pool", POOL[0] + 2, POOL[1] + 22, y=WATER)

# beyond the glass the land is let fall, so nothing shows over the rim
L.h = lerp(L.h, -14.0, smooth(606, 640, R)).astype(F)
L.save()
L.preview("/tmp/claude-0/s/670770906000/scratchpad/out/sandfall/land.png", 1100)
steep = np.degrees(np.arctan(L.slope()))
for k, line in L.lines.items():
    q = np.array(line)
    g = np.degrees(np.arctan(np.abs(np.diff(L.at(q[:, 0], q[:, 2]))) / np.maximum(np.hypot(*np.diff(q[:, [0, 2]], axis=0).T), 0.1)))
    L.log(f"{k}: {len(q)} points, steepest {g.max():.0f} along, {L.at(q[:, 0], q[:, 2], steep).max():.0f} across")
