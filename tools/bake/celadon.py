"""World 2, Celadon Valley: a landscape in a glazed tray.

A winding lake among limestone pinnacles, a river that falls twice on its way to it, rice terraces on the west slope,
bamboo and tea in the east. All of it lies inside a ring of hills that is a little too smooth: the lip of the tray."""
import heapq

import numpy as np
from numba import njit, prange
from scipy import ndimage

from land import F, Land, _polyline, ellipse, lerp, smax, smooth, spline, union
from noise import fbm, fbm_a



class Valley(Land):
    """Land that only touches the ground near a path or a pad, so that a world of many paths still bakes quickly"""

    def _near(self, x0, z0, x1, z1, work):
        i = [int(np.clip((q + self.span / 2) / self.cell, 0, self.size)) for q in (x0, x1)]
        j = [int(np.clip((q + self.span / 2) / self.cell, 0, self.size)) for q in (z0, z1)]
        box = (slice(*j), slice(*i))
        whole = {k: getattr(self, k) for k in ("X", "Z", "h", "path", "lush")}
        before = whole["h"].copy()
        for k, v in whole.items():
            setattr(self, k, v[box])
        self.at = lambda x, z, field=None: Land.at(self, x, z, before if field is None else field)
        out = work()
        for k in ("h", "path", "lush"):
            whole[k][box] = getattr(self, k)
        for k, v in whole.items():
            setattr(self, k, v)
        del self.at
        return out

    def pad(self, x, z, r, soft=10.0, **more):
        w = r + soft * 1.5 + 4
        return self._near(x - w, z - w, x + w, z + w, lambda: Land.pad(self, x, z, r, soft, **more))

    def trail(self, points, width=2.2, soft=5.0, name=None, **more):
        q = np.array(points, float)
        lo, hi = q.min(0) - 60, q.max(0) + 60
        P, y = self._near(lo[0], lo[1], hi[0], hi[1], lambda: Land.trail(self, points, width, soft, **more))
        if name:
            self.lines[name] = [[float(a), float(self.at(a, b)), float(b)] for a, b in P[:: max(1, len(P) // 160)]]
        return P, y


L = Valley("celadon", span=1536, size=2049)
X, Z = L.X, L.Z
r = np.hypot(X, Z)
low = fbm_a(X, Z, 0.006, 4, 1)
wx = X + 15 * fbm_a(X, Z, 0.011, 3, 2) + 3.5 * fbm_a(X, Z, 0.045, 3, 3)
wz = Z + 15 * fbm_a(X, Z, 0.011, 3, 4) + 3.5 * fbm_a(X, Z, 0.045, 3, 5)


def bump(x, z, y, rx, rz=None):
    return y * np.exp(-(((wx - x) / rx) ** 2 + ((wz - z) / (rz or rx)) ** 2))


# ---- the valley floor: low by the water, rising to the rim, soft hills in the east
lake = union([
    ellipse(wx, wz, 2, 290, 98, 72),            # the first water, in front of the jetty
    ellipse(wx, wz, -12, 195, 46, 62),          # the gate between two pinnacles
    ellipse(wx, wz, -28, 78, 116, 68),          # the middle lake
    ellipse(wx, wz, -148, 112, 60, 34, 0.2),    # the village arm
    ellipse(wx, wz, 92, 48, 58, 32, -0.3),      # the arm under the crane's rock
    ellipse(wx, wz, -64, -22, 44, 44),          # where the river comes in
    ellipse(wx, wz, -120, 322, 62, 24, -0.15),  # the way to the quiet cove
    ellipse(wx, wz, -186, 330, 28, 24),
], 22)
floor = 5.5 + 13 * smooth(170, 540, r) + 6.5 * low * smooth(20, 160, lake)
tea_hills = [(292, 212, 26, 62), (352, 282, 20, 56), (236, 292, 15, 46), (386, 176, 17, 52), (300, 108, 12, 50)]
for x, z, y, rad in tea_hills:
    floor += bump(x, z, y, rad)
floor += bump(290, -160, 15, 125, 95) + bump(-300, 250, 14, 90) + bump(120, 440, 9, 70) + bump(-420, -20, 14, 90)
# the river's three storeys, held up between the northern pinnacles
span = smooth(-345, -265, X) * (1 - smooth(-30, 70, X))
up = lambda line, w: smooth(w, -w, Z - 0.12 * np.maximum(np.abs(X + 142) - 12, 0) + 22 * fbm_a(X, Z, 0.013, 3, 6) * smooth(45, 110, np.abs(X + 140)) - line)
floor += span * (24 * up(-337, 5) + 21 * up(-431, 5))
h = floor * (1 - np.exp(-np.maximum(lake, 0) * 0.075)) + 0.25
h = np.where(lake < 0, -0.25 - 7.5 * (1 - np.exp(np.minimum(lake, 0) / 17)) + 0.8 * low, h)

# ---- the hill that will carry the terraces. s: metres down from its head, wandering with the spurs
hx, hz, hub = -418.0, -222.0, 0.16
s_down = np.hypot(X - hx, Z - hz) + 17 * fbm_a(X, Z, 0.0085, 3, 11) + 4.5 * fbm_a(X, Z, 0.026, 2, 12)
turn = np.arctan2(Z - hz, X - hx) - hub
side = 1 - smooth(0.98, 1.22, np.abs(turn) + 0.05 * fbm_a(X, Z, 0.02, 2, 13))
broad, narrow, drop = 17.0, 6.2, 2.05
edges, levels, mains = [44.0], [], []
y = 48.0
for k in range(5):
    mains.append(len(levels))
    levels.append(y)
    edges.append(edges[-1] + broad)
    y -= drop
    for _ in range(3 if k < 4 else 1):
        levels.append(y)
        edges.append(edges[-1] + narrow)
        y -= drop
edges, levels = np.array(edges), np.array(levels)
mid = (edges[1:] + edges[:-1]) / 2
slope_y = np.interp(s_down, np.concatenate([[0, 24], mid, [edges[-1] + 34]]), np.concatenate([[54, 51], levels, [6.5]]))
hill = smooth(edges[-1] + 40, edges[-1] + 8, s_down) * (1 - smooth(1.2, 1.75, np.abs(turn))) * (X > hx - 60)
h = lerp(h, np.maximum(slope_y, h * (s_down > edges[-1])), np.where(X < hx, np.minimum(hill, smooth(hx - 60, hx, X)), hill))


# ---- pinnacles: thrown as radius over angle and height, so that a brow may hang over the wall below it
ANGLES, RISE = 600, 140
RING = np.linspace(0, 2 * np.pi, ANGLES, endpoint=False)
stain = np.zeros_like(X)                        # where water has run down a wall for a long time


@njit(parallel=True)
def _tower(d, a, reach, dark):
    """for every cell: how far up the tower it stands (0..1), and how dark the wall is there"""
    out, tone = np.zeros(d.shape, F), np.zeros(d.shape, F)
    last = reach.shape[0] - 1
    for j in prange(d.shape[0]):
        for i in range(d.shape[1]):
            q = a[j, i]
            c = int(q)
            w, e = q - c, (c + 1) % ANGLES
            lo, hi = 0, last
            if reach[0, c] * (1 - w) + reach[0, e] * w <= d[j, i]:
                continue
            while hi - lo > 1:
                m = (lo + hi) // 2
                if reach[m, c] * (1 - w) + reach[m, e] * w > d[j, i]:
                    lo = m
                else:
                    hi = m
            r0, r1 = reach[lo, c] * (1 - w) + reach[lo, e] * w, reach[hi, c] * (1 - w) + reach[hi, e] * w
            out[j, i] = (lo + (r0 - d[j, i]) / max(r0 - r1, 1e-4)) / last
            tone[j, i] = dark[lo, c] * (1 - w) + dark[lo, e] * w
    return out, tone


def prism(own):
    """the outline of one storey: jointed rock breaks in flat faces"""
    n = own.integers(5, 9)
    way = (np.arange(n) + own.uniform(-0.32, 0.32, n)) * 2 * np.pi / n + own.uniform(0, 6.28)
    c = np.cos(RING[:, None] - way)
    face = np.where(c > 0.2, own.uniform(0.84, 1.06, n) / np.maximum(c, 0.2), 9).min(1)
    return ndimage.gaussian_filter1d(np.minimum(face, 1.22), 5, mode="wrap")


def tower(seed, i, rho, high, calm):
    """radius for every height and angle, about 1 at the foot. high: height in radii. Each tower draws its own hand"""
    own = np.random.default_rng(seed * 13 + i + 900)
    t = np.linspace(0, 1, RISE)[:, None]
    c, s, y = [np.broadcast_to(q, (RISE, ANGLES)).astype(F) for q in (np.cos(RING), np.sin(RING), t * high)]
    n3 = lambda f, fy, o, k: 0.62 * (fbm_a(c * f, y * fy, 1.0, o, seed + k) + fbm_a(y * fy, s * f, 1.0, o, seed + k + 1) + fbm_a(s * f, c * f + y * fy * 0.6, 1.0, o, seed + k + 2))
    storeys, tilt, way = own.uniform(2.4, 5.2), own.uniform(0.1, 0.55), own.uniform(0, 6.28)
    q = t * storeys + tilt * np.cos(RING - way) * (0.4 + 0.6 * t) + 0.55 * n3(1.1, 0.5, 3, 110) + 1
    k, f = np.clip(np.floor(q).astype(int), 0, 9), q - np.floor(q)
    faces = np.array([prism(own) for _ in range(11)]) * np.append(1.03, own.uniform(0.90, 1.08, 10))[:, None]
    col = np.arange(ANGLES)[None]
    r = lerp(faces[k, col], faces[k + 1, col], smooth(0.93, 1.0, f))
    lean = own.uniform(-0.9, 0.9)               # which way the joints run: they cross the wall aslant, with a second set against them
    ribs = n3(2.6, 0.9, 3, 20) * smooth(-0.15, 0.35, n3(1.4, 0.9, 2, 80))
    joint = lambda g, w: np.exp(-(g / w) ** 2)
    cracks = np.maximum(joint(fbm_a(c * 1.5 + y * lean, s * 1.5 + y * 0.35, 1.0, 2, seed + 130), 0.040), 0.8 * joint(fbm_a(c * 1.9 - y * lean * 0.6, s * 1.9 + 7, 1.0, 2, seed + 140), 0.030))
    caves = smooth(0.18, 0.40, n3(1.6, 1.6, 2, 150)) * smooth(0.55, 0.05, f) * smooth(0.02, 0.10, t)
    head = smooth(1.0, 0.86, t)
    r = 1 + 0.19 * fbm_a(c, s, 1.1, 2, seed + i) + calm * head * (0.85 * (r - 1) + own.uniform(0.07, 0.15) * ribs + 0.09 * (smooth(0.0, 0.85, f) - 0.5) - 0.09 * cracks - 0.15 * caves)
    r = rho[:, None] * np.maximum(r, 0.3)
    dark = np.clip(smooth(0.10, 0.42, fbm_a(c * 4.6 + 3, s * 4.6 + y * 0.10, 1.0, 3, seed + 170)) * smooth(-0.15, 0.25, n3(1.3, 0.7, 2, 180)) + 0.8 * caves + 0.5 * cracks, 0, 1)
    return np.maximum.accumulate(r[::-1], 0)[::-1], dark


def pinnacle(x, z, tall, wide, seed, blunt=4.0, taper=0.36, skirt=0.16, parts=((0, 0, 1, 1),), foot=0.0, calm=1.0):
    """adds one tower. parts: (east, south, share of the height, share of the width) of the domes it is made of"""
    global h
    rng = np.random.default_rng(seed)
    reach = wide * 3.2
    a = max(0, int((x - reach + L.span / 2) / L.cell)), min(L.size, int((x + reach + L.span / 2) / L.cell))
    b = max(0, int((z - reach + L.span / 2) / L.cell)), min(L.size, int((z + reach + L.span / 2) / L.cell))
    box = (slice(*b), slice(*a))
    gx, gz, out = X[box], Z[box], None
    for i, (ex, ez, ph, pw) in enumerate(parts):
        dx, dz = gx - x - ex, gz - z - ez
        d, R = np.hypot(dx, dz), wide * pw
        t = np.linspace(0, 1, RISE)
        rho = (1 - taper * t) * np.sqrt(np.maximum(1 - t**blunt, 0))
        for q in rng.uniform(0.18, 0.8, 4):     # ledges, where the bushes hold on
            rho -= rng.uniform(0.02, 0.055) * smooth(q - 0.012, q + 0.012, t) * (1 - t)
        table, dark = tower(seed, i, rho, tall * ph / R, calm)
        ground = -3 + foot
        up, tone = _tower((d / R).astype(F), (np.arctan2(dz, dx) / (2 * np.pi) % 1 * ANGLES * 0.999999).astype(F), table.astype(F), dark.astype(F))
        part = ground + (tall * ph - ground) * up - 60 * np.clip(d / R / table[0].mean() - 1, 0, 1) * (up <= 0)
        stain[box] = np.maximum(stain[box], tone * (up > 0) * (out is None or part > out))
        out = part if out is None else smax(out, part, 5)
    lap = skirt * tall * np.exp(-np.maximum(np.hypot(gx - x, gz - z) - wide * 0.8, 0) / (wide * 0.42)) * (1 + 0.5 * fbm_a(gx, gz, 0.03, 3, seed + 50))
    under = np.where(lake[box] > 0, h[box] + lap * smooth(-2, 16, lake[box]), h[box])
    h[box] = smax(under, out, 3.5)


CLOUD = (44, -112)
pinnacle(*CLOUD, 152, 54, 1, calm=0.35, blunt=11, taper=0.42, skirt=0.10, parts=((0, 0, 1, 1), (-40, -16, 0.58, 0.60), (31, -36, 0.72, 0.62)))
pinnacle(-34, -200, 112, 40, 2, parts=((0, 0, 1, 1), (26, 18, 0.55, 0.7)))
pinnacle(126, -226, 96, 38, 3, blunt=3.2)
pinnacle(198, -22, 112, 44, 4, blunt=5, parts=((0, 0, 1, 1), (-28, 9, 0.60, 0.62), (24, 30, 0.55, 0.66)))
pinnacle(-114, 196, 96, 36, 5, blunt=5, taper=0.28, skirt=0.05, parts=((0, 0, 1, 1), (-26, 24, 0.66, 0.8)))
pinnacle(-184, 262, 64, 30, 6, blunt=3.4, skirt=0.08)
pinnacle(106, 206, 80, 32, 7, blunt=4.4, taper=0.30, skirt=0.06, parts=((0, 0, 1, 1), (19, 24, 0.56, 0.72)))
pinnacle(-62, -408, 148, 52, 8, blunt=5, skirt=0.10, parts=((0, 0, 1, 1), (38, 22, 0.7, 0.66), (-10, -40, 0.8, 0.7)))
pinnacle(-268, -408, 130, 48, 9, blunt=4, skirt=0.08, parts=((0, 0, 1, 1), (-36, 14, 0.72, 0.72)))
pinnacle(58, -456, 126, 44, 10, blunt=6)
pinnacle(180, -416, 142, 50, 11, blunt=4, parts=((0, 0, 1, 1), (42, 14, 0.62, 0.72)))
pinnacle(308, -372, 98, 40, 12, blunt=3)
pinnacle(412, -262, 118, 46, 13, blunt=5, parts=((0, 0, 1, 1), (12, 38, 0.6, 0.7)))
pinnacle(448, -48, 132, 48, 14, blunt=4, parts=((0, 0, 1, 1), (-8, 43, 0.58, 0.75)))
pinnacle(474, 66, 78, 34, 15, blunt=3.2)
pinnacle(370, 344, 104, 42, 16, blunt=4.6, parts=((0, 0, 1, 1), (-38, 12, 0.6, 0.7)))
pinnacle(-440, 92, 124, 48, 17, blunt=5, parts=((0, 0, 1, 1), (26, 38, 0.66, 0.72)))
pinnacle(-380, 196, 80, 35, 18, blunt=3.4)
pinnacle(-356, 340, 112, 45, 19, blunt=4.2, parts=((0, 0, 1, 1), (40, 5, 0.55, 0.7)))
pinnacle(-86, 474, 72, 33, 20, blunt=3.4)
pinnacle(222, 438, 84, 36, 21, blunt=4)
for i, (x, z, tall, wide) in enumerate([
        (-22, 96, 46, 13), (-46, 78, 25, 9), (52, 66, 32, 10), (24, 172, 20, 7), (-36, 268, 17, 6.5), (-118, 124, 27, 9),    # standing in the lake
        (66, -196, 52, 20), (170, -262, 46, 20), (-6, -250, 44, 18), (246, -300, 40, 20), (366, -330, 56, 24), (128, -372, 60, 24), (374, -190, 42, 20),
        (400, -112, 50, 22), (432, 134, 38, 20), (-330, 92, 34, 17), (-430, 180, 48, 22), (-300, 300, 40, 19), (-276, 380, 52, 22), (-30, 462, 34, 18),
        (296, 402, 44, 20), (170, 440, 30, 16), (-172, 470, 38, 19), (150, 236, 30, 14), (238, 46, 28, 13), (-120, -456, 88, 26), (-330, -392, 74, 28)]):
    pinnacle(x, z, tall, wide, 40 + i, blunt=3.0 + (i % 4) * 0.6, taper=0.3, skirt=0.06, parts=((0, 0, 1, 1), (wide * 0.5, wide * (0.4 - 0.27 * (i % 4)), 0.6, 0.68)))
L.h = (h + 0.35 * fbm_a(X, Z, 0.05, 4, 33) * smooth(0, 9, lake)).astype(F)
L.log("raw shape")
wall = smooth(1.5, 2.6, ndimage.gaussian_filter(L.slope(), 1.0))
before = L.h.copy()
L.erode(330_000, floor=0.5, seed=20261228, bite=0.12)
L.h = lerp(L.h, before, 0.75 * wall).astype(F)   # rain cuts the slopes; on the walls it would only comb them
L.crags(0.62, lo=0.75, hi=1.5, strata=0.75, above=-2.5)
before = L.h.copy()
L.erode(60_000, floor=0.4, seed=77, steps=30, bite=0.07)
L.h = lerp(L.h, before, 0.75 * wall).astype(F)

# ---- the river: from under the rim, down two cliffs, past the mill, into the lake
WATER = [(-176, -536), (-178, -492), (-164, -452), (-158, -424), (-164, -392), (-150, -356), (-142, -328), (-128, -298), (-122, -262), (-136, -222), (-146, -186), (-134, -150), (-112, -112), (-92, -72), (-78, -40)]
P = spline(WATER, 1.5)
arc = np.concatenate([[0], np.cumsum(np.hypot(*(np.diff(P, axis=0).T)))])
near = lambda x, z: float(arc[np.argmin(np.hypot(P[:, 0] - x, P[:, 1] - z))])
f1, f2, f3 = near(-159, -432), near(-144, -338), near(-124, -132)
run = [(0, 63), (f1, 57), (f1 + 3, 38.5), (f2, 34.5), (f2 + 3, 8.6), (f2 + 40, 7.6), (f3, 5.0), (f3 + 2.5, 1.5), (arc[-1] - 40, 0.12), (arc[-1], -0.2)]
wide = np.interp(arc, [0, f1 - 4, f1 + 12, f1 + 40, f2 - 8, f2 + 10, f2 + 34, f3 - 5, f3 + 8, arc[-1]], [6, 8, 15, 8.5, 9.5, 19, 9, 8, 11, 18])
surf = np.interp(arc, *zip(*run))
D, T = _polyline(X, Z, P, 70.0)
D_river = D
half = np.interp(T, arc, wide) * 0.5 * (1 + 0.16 * fbm_a(X, Z, 0.07, 2, 21))
ys = np.interp(T, arc, surf)
deep = np.interp(T, arc, [1.6 if not (f1 + 2 < q < f1 + 16 or f2 + 2 < q < f2 + 20) else 3.0 for q in arc])
bank = ys + 0.55 + 0.16 * np.maximum(D - half, 0) + 0.5 * fbm_a(X, Z, 0.11, 2, 22)
open_valley = smooth(f2 - 2, f2 + 6, T)          # under the great fall the land lies back from the water
k = 1 - smooth(half + 1.5 + 14 * open_valley, half + 13 + 36 * open_valley, D)
rock = lerp(L.h, np.clip(L.h, bank - 0.3, bank + 1.2 + lerp(0.4, 0.10, open_valley) * np.maximum(D - half, 0)), k)
L.h = np.where(D < half + 1.2, np.minimum(rock, ys - deep * (1 - np.clip(D / half, 0, 1.4) ** 2)), rock).astype(F)


def curve(name, rows):
    """keeps a curve that is not a path: lines are for walking on, so these go with the lists"""
    L.lists[name] = np.array([list(q) + [0] * (8 - len(q)) for q in rows], F)


def flow(name, S, ys, w, falls=()):
    """the sheet of water itself: points down the middle, leaving the rock in an arc where it falls"""
    out, at = [], 0.0
    for start, foot in falls + ((arc[-1] + 1, None),):
        for q in np.arange(at, min(start, arc[-1]), 1.5):
            out.append((q, float(np.interp(q, S, ys))))
        if foot is None:
            break
        top = float(np.interp(start, S, ys))
        fall = top - foot
        v, end = 2.6, np.sqrt(2 * fall / 9.8)
        for t in np.linspace(0, end, max(4, int(fall / 1.6)))[1:]:
            out.append((start + v * t, top - 4.9 * t * t))
        at = start + v * end + 1.0
    curve(name, [(np.interp(q, S, P[:, 0]), y - 0.05, np.interp(q, S, P[:, 1]), np.interp(q, S, w) * 0.5 + 0.9) for q, y in out])


flow("river", arc, surf, wide, ((f1, 38.4), (f2, 8.5), (f3, 1.45)))
L.log("river")

# ---- terraces: level after level, each with a low bank at its edge that holds the water in
step = np.clip(np.searchsorted(edges, s_down) - 1, 0, len(levels) - 1)
inner, outer, tread = edges[step], edges[step + 1], levels[step]
into, left = s_down - inner, outer - s_down
flat = tread + 0.46 * smooth(2.1, 1.3, left)
before = np.where(step > 0, levels[np.maximum(step - 1, 0)] + 0.46, tread + 2)
flat = np.where(into < 1.5, lerp(before, flat, smooth(-0.1, 1.5, into)), flat)
rng = np.random.default_rng(5)                  # and little ones that part one field from the next
start, gap = rng.uniform(0, 0.2, len(levels))[step], np.where(np.isin(step, mains), 0.23, 0.155)
aside = np.abs((turn - start + gap / 2) % gap - gap / 2) * s_down
cross = smooth(1.35, 0.6, aside)
field = np.floor((turn - start) / gap).astype(int) * 7 + step * 131
planted = (np.sin(field * 12.9898) * 43758.5453) % 1 < 0.62
flat = np.maximum(flat, tread + 0.44 * cross)
end = smooth(0.955, 0.965, np.abs(turn))         # and one at each end of a level
flat = np.maximum(flat, tread + 0.46 * end)
fields = (s_down > edges[0]) & (s_down < edges[-1])
grown = side * fields
L.h = lerp(L.h, flat, grown).astype(F)
paddy = np.where(fields & (np.abs(turn) < 0.96), smooth(0.44, 0.2, flat - tread), 0)
L.log("terraces")


def on_hill(s, a):
    """the point s metres down the hill in direction a"""
    q = np.arange(20.0, 320.0, 0.5)
    x, z = hx + np.cos(a + hub) * q, hz + np.sin(a + hub) * q
    d = np.maximum.accumulate(L.at(x, z, s_down))
    i = min(int(np.searchsorted(d, s)), len(q) - 1)
    return float(x[i]), float(z[i])


spread = np.linspace(-0.965, 0.965, 200)
rows = []                                       # the water on each level: its inner edge, its outer edge, which level
for i, top in enumerate(levels + 0.24):
    rows += [(a[0], top, a[1], b[0], top, b[1], i) for a, b in ((on_hill(edges[i] - 0.2, q), on_hill(edges[i + 1] - 0.9, q)) for q in spread)]
curve("fields", rows)

# ---- places people use
arrival, ferry_a, ferry_b = (6, 370), (106, 322), (22, 2)
village, mender = (-226, 128), (-226, 344)
mill, temple, tea = (-184, -176), (286, -158), (292, 212)
cloud_foot, falls, crane = (78, -38), (-112, -304), (148, -30)
yv = L.pad(*village, 21, soft=16, y=3.2)
for x, z in ((-206, 158), (-236, 92), (-262, 146)):
    L.pad(x, z, 7, soft=8, y=3.4)
L.pad(*arrival, 9, soft=16, y=1.5)
L.pad(95, 318.7, 7, soft=9, y=1.1)            # an open landing between the ferry post and the water
L.pad(*ferry_a, 5, soft=9, y=1.7)
L.pad(*ferry_b, 5, soft=9, y=1.7)
L.pad(*mender, 11, soft=11, y=2.6)
L.pad(*mill, 12, soft=9, y=7.6)
L.pad(*temple, 13, soft=12)
L.pad(*tea, 9, soft=12)
L.pad(*cloud_foot, 8, soft=9)
L.pad(*CLOUD, 10, soft=2.5, y=150.0)
L.pad(-122, -318, 6, soft=10, y=9.3)         # nothing hides the foot of the fall
L.pad(*falls, 5, soft=8, y=10.0)
L.pad(*crane, 7.5, soft=3.5, y=48.0)
vista_a, vista_b, vista_c = (352, 280), (-388, -206), (-177, -349)
L.pad(*vista_a, 5, soft=7)
L.pad(*vista_b, 6, soft=8)
L.pad(*vista_c, 5, soft=7)

# ---- the way round the lake, and the ways up
way = 2.4
L.trail([arrival, (44, 380), (84, 352), (110, 326), (142, 300), (172, 262), (204, 236), (244, 230), (274, 220), tea], way, name="tea")
L.trail([tea, (322, 236), (340, 262), vista_a], way, name="vista_a")
L.trail([(204, 236), (196, 196), (184, 150), (182, 112), (214, 84), (252, 40), (264, -10), (262, -62), (270, -112), temple], way, name="bamboo")
L.trail([temple, (244, -168), (206, -154), (164, -140), (128, -104), (112, -66), cloud_foot], way, name="cloud")
L.trail([(262, -62), (232, -74), (196, -76), (168, -58), crane], 2.0, soft=3.5, grade=0.5, ends=(None, 48.0), name="crane")
L.trail([cloud_foot, (44, -22), (16, -14), (-16, -58), (-40, -100), (-66, -122), (-100, -138)], way, name="north")
ford = float(np.interp(near(-141, -183), arc, surf))
L.trail([(-100, -138), (-116, -160), (-122, -176)], way, name="ford_a", ends=(None, ford + 0.5))
L.trail([(-122, -176), (-145, -183), (-168, -190)], 3.4, name="ford", wear=0.6, ends=(ford + 0.5, ford + 0.5))
L.trail([(-168, -190), (-174, -184), mill], way, name="ford_b", ends=(ford + 0.5, None))
L.h = np.where(D < half, np.minimum(L.h, ys - 0.30), L.h).astype(F)     # shallow enough to wade
L.trail([mill, (-176, -132), (-164, -88), (-170, -36), (-196, 14), (-214, 62), (-222, 100), village], way, name="village")
yard = (-229.5, 333.5), (-218, 352.5)            # both ways are down before they come to the mender's house, or they lift the ground through her floor
L.trail([village, (-226, 176), (-226, 222), (-232, 270), (-238, 310), yard[0]], way, grade=0.5, ends=(None, 2.7), name="mender")
L.trail([yard[1], (-196, 372), (-150, 380), (-100, 376), (-50, 386), arrival], way, grade=0.5, ends=(2.7, None), name="shore")
for n, a, b in (("mender", yard[0], mender), ("shore", mender, yard[1])):
    L.trail([a, b], way, soft=3, ends=(2.7, 2.7), name="yard")
    L.lines[n] = L.lines[n] + L.lines.pop("yard")[1:] if n == "mender" else L.lines.pop("yard")[:-1] + L.lines[n]
L.trail([(-104, -146), (-88, -186), (-90, -236), (-98, -272), falls], way, name="falls")
climb = [mill, on_hill(edges[-1] + 8, 0.10)]
stands = []
for i, a in zip(reversed(mains), (0.02, -0.17, 0.06, -0.13, 0.05)):
    stands.append(on_hill(mid[i] + 2, a))
    climb.append(stands[-1])
stands.reverse()
climb.append(vista_b)
L.trail(climb, 2.2, soft=2.4, grade=0.55, name="terraces")
L.trail([stands[0], (-344, -286), (-300, -326), (-242, -342), (-206, -348), vista_c], way, grade=0.5, name="vista_c")
# the paths may not let the water out
D, _ = _polyline(X, Z, np.array([[p[0], p[2]] for p in L.lines["terraces"]]), 12.0)
D2, _ = _polyline(X, Z, np.array([[p[0], p[2]] for p in L.lines["vista_c"]]), 12.0)
D = np.minimum(D, D2)
dam = smooth(1.2, 2.2, D) * smooth(5.4, 4.0, D) * (side > 0.99) * fields
L.h = np.maximum(L.h, lerp(L.h, tread + 0.46, dam)).astype(F)
paddy *= smooth(3.0, 4.5, D)
L.log("trails")

# ---- the lip of the tray: a flower-shaped ring, thrown on a wheel
a = np.arctan2(Z, X)
petal = np.abs(np.cos(a * 13)) ** 0.62
crest = 597 + 4 * petal
tall = 55 + 11 * petal + 3 * np.sin(a * 2 + 1)
t = np.clip((r - 548) / (crest - 548), 0, 1)
wall = 12 + (tall - 12) * np.where(t < 0.86, 0.80 * (t / 0.86) ** 1.9, 0.80 + 0.20 * np.sin(np.clip((t - 0.86) / 0.14, 0, 1) * np.pi / 2))
over = np.maximum(r - crest, 0)
wall = np.where(over > 0, tall - np.minimum(over**2 * 0.09, 6) - np.maximum(over - 8, 0) * 5.5, wall)
rim = smooth(548, 562, r)
L.h = np.where(r > crest, np.maximum(wall, -40), lerp(L.h, lerp(smax(np.minimum(L.h, wall + 4), wall, 5), wall, smooth(560, 574, r)), rim)).astype(F)

around = np.linspace(0, 2 * np.pi, 621)
petal = np.abs(np.cos(around * 13)) ** 0.62
crest, tall = 597 + 4 * petal, 55 + 11 * petal + 3 * np.sin(around * 2 + 1)
rows = []
creep = fbm_a((np.cos(around) * 550)[None].astype(F), (np.sin(around) * 550)[None].astype(F), 0.03, 3, 95)[0] * 8
for j, q in enumerate([-50, -44, -39, -34, -29, -24, -19, -14, -10, -7, -5, -3.5, -2, -1, 0, 1, 2, 3.2, 4.6, 6.2, 8, 9.5, 11, 14]):
    ring = crest + q
    y = L.at(np.cos(around) * ring, np.sin(around) * ring) + lerp(-1.6, 0.6, smooth(-46, -34, q + creep))
    if q > 0:                                   # over the crest the lip rolls outward
        y = tall + 0.6 - 0.09 * min(q, 8) ** 2 - max(q - 8, 0) * 5.5
    rows += [(np.cos(a) * w, h, np.sin(a) * w, j) for a, w, h in zip(around, ring, y)]
curve("rim", rows)



# ---- clefts: nobody may fall into one that neither walking nor jumping leads out of
@njit
def _spill(h, dry):
    """how high water would stand if it ran off to the lake and nowhere else"""
    n = h.shape[0]
    out, seen = h.copy(), ~dry
    seen[0], seen[-1], seen[:, 0], seen[:, -1] = True, True, True, True
    q = [(h[j, i], j, i) for j in range(n) for i in range(n) if seen[j, i]]
    heapq.heapify(q)
    while len(q):
        y, j, i = heapq.heappop(q)
        for a, b in ((j - 1, i), (j + 1, i), (j, i - 1), (j, i + 1)):
            if 0 <= a < n and 0 <= b < n and not seen[a, b]:
                seen[a, b] = True
                out[a, b] = max(h[a, b], y)
                heapq.heappush(q, (out[a, b], a, b))
    return out


full = _spill(L.h, L.h > 0.3)
label, n = ndimage.label(full - L.h > 0.8)
small = np.append(False, ndimage.sum(np.ones_like(L.h), label, np.arange(1, n + 1)) < 250)      # a wide hollow has a way out, and is meant
L.h = np.where(small[label] & (D_river > half + 2) & (r < 545), np.maximum(L.h, full - 0.8), L.h).astype(F)
L.log("clefts")

# ---- what covers the ground
s = ndimage.gaussian_filter(L.slope(), 0.8)
above = smooth(0.5, 1.6, L.h)
gentle = 1 - smooth(0.62, 1.15, s)
moist = 0.5 + 0.5 * fbm_a(X, Z, 0.013, 4, 50)
inside = 1 - smooth(556, 570, r)
grove = np.clip(1.25 - np.hypot((wx - 286) / 118, (wz + 158) / 92), 0, 1)
grove = smooth(0.18, 0.42, grove) * inside
L.lush = (above * gentle * (0.5 + 0.55 * smooth(0.3, 0.62, moist)) * (1 - 0.55 * grove) * inside * (1 - paddy)).astype(F)
L.lush = np.maximum(L.lush, 0.75 * grown * (1 - paddy)).astype(F)
L.extra = np.maximum(paddy * np.where(planted, 1.0, 0.72), 0.72 * smooth(1.1, 0.4, L.h) * smooth(-7, -1, L.h) * (s < 0.7)).astype(F)

landing = smooth(19, 11, np.hypot(X - arrival[0], (Z - arrival[1] + 8) * 0.9)) * smooth(-7, -1, L.h)      # a bare, silty beach to arrive on
L.lush = (L.lush * (1 - landing)).astype(F)
L.extra = np.maximum(L.extra, 0.8 * landing).astype(F)

# ---- names
names = {"arrival": arrival, "ferry_a": ferry_a, "ferry_b": ferry_b, "village": village, "mender": mender, "mill": mill, "temple": temple, "tea": tea,
         "cloud_foot": cloud_foot, "cloud_top": CLOUD, "falls": falls, "crane_pine": crane, "vista_a": vista_a, "vista_b": vista_b, "vista_c": vista_c,
         "house_a": (-206, 158), "house_b": (-236, 92), "house_c": (-262, 146), "ford_a": (-122, -176), "ford_b": (-168, -190)}
for i, p in enumerate(stands):
    names[f"terrace_{i + 1}"] = p
towards = {"arrival": (44, -108), "ferry_a": (0, 290), "ferry_b": (-20, 78), "village": (-150, 112), "mender": (-186, 330), "mill": (-146, -186), "temple": (250, -100),
           "tea": (0, 200), "cloud_foot": CLOUD, "cloud_top": (6, 370), "falls": (-142, -330), "crane_pine": (-20, 100), "vista_a": (40, 60), "vista_b": (-100, -180),
           "vista_c": (-60, 0)}
face = lambda p, q: float(np.arctan2(-(q[0] - p[0]), -(q[1] - p[1])))
for name, p in names.items():
    L.place(name, *p, yaw=face(p, towards[name]) if name in towards else 0.0)
for i in range(4):
    a, m = (-0.30, 0.22, -0.34, 0.24)[i], mains[i]
    p, q = on_hill(edges[m + 1] - 0.9, a), on_hill(edges[m + 1] + 6, a)
    L.place(f"sluice_{i + 1}", *p, y=levels[m] + 0.46, yaw=face(p, q))
    line = []
    for j in range(m, mains[i + 1]):            # the thread of water it lets go, from field to field
        for ds, dy in ((-1.6, 0.27), (-0.6, 0.27), (0.2, 0.05), (0.9, -0.9), (1.5, -1.75)):
            x, z = on_hill(edges[j + 1] + ds, a)
            line.append([x, float(levels[j] + dy), z, 0.75])
    curve(f"spill_{i + 1}", line)
rests = [(70, 361), (158, 281), (252, 226), (186, 128), (264, 14), (270, -104), (150, -128), (-26, -76), (-172, -112), (-218, 74), (-230, 246), (-124, 378)]
for i, (x, z) in enumerate(rests):
    ways = [np.array(L.lines[n]) for n in ("tea", "bamboo", "cloud", "north", "village", "mender", "shore")]
    w = min(ways, key=lambda w: np.hypot(w[:, 0] - x, w[:, 2] - z).min())
    j = int(np.clip(np.hypot(w[:, 0] - x, w[:, 2] - z).argmin(), 1, len(w) - 2))
    d = w[j + 1] - w[j - 1]
    n = np.array([-d[2], d[0]]) / np.hypot(d[0], d[2])
    best = min((1, -1), key=lambda q: float(L.at(w[j, 0] + n[0] * 3.6 * q, w[j, 2] + n[1] * 3.6 * q) < 0.9) * 9 + abs(float(L.at(w[j, 0] + n[0] * 3.6 * q, w[j, 2] + n[1] * 3.6 * q)) - w[j, 1]))
    x, z = w[j, 0] + n[0] * 3.4 * best, w[j, 2] + n[1] * 3.4 * best
    L.pad(x, z, 1.6, soft=2.5, y=float(w[j, 1]) + 0.1)
    L.place(f"lamp_{i + 1}", x, z, yaw=face((x, z), (w[j, 0], w[j, 2])))

wide_path = ndimage.maximum_filter(L.path, 7)

# ---- what grows where
people = [(*village, 24), (*mill, 15), (*temple, 14), (*tea, 11), (*cloud_foot, 9), (*CLOUD, 11), (*falls, 8), (*crane, 4), (*arrival, 13), (arrival[0], arrival[1] - 14, 15), (*ferry_a, 6), (*ferry_b, 6), (*mender, 13),
          (*vista_a, 6), (*vista_b, 6), (*vista_c, 6), (-206, 158, 9), (-236, 92, 9), (-262, 146, 9)] + [(p["p"][0], p["p"][2], 2.6) for n, p in L.places.items() if n.startswith("lamp")]
for n in ("arrival", "ferry_a", "ferry_b", "mender", "falls", "vista_a", "vista_b", "vista_c", "cloud_foot", "cloud_top", "temple"):     # nothing grows into the view
    (x, z), q = names[n], towards[n]
    d = np.hypot(q[0] - x, q[1] - z)
    people += [(x + (q[0] - x) / d * m, z + (q[1] - z) / d * m, w) for m, w in ((13, 8), (27, 12))]
people += [(-5, -124, 9), (69.5, -150, 9), (75, -141, 7), (-24, -92, 10), (-3, -158, 9), (25, -178, 10)]      # the ledges of the climb, and the mist that brings one back (cloud.gd)
dry = above * inside * (1 - grown) * smooth(8, 11, D_river)
crag = np.maximum(ndimage.maximum_filter(ndimage.gaussian_filter((s > 1.5).astype(F), 2.0)[::4, ::4], 9).repeat(4, 0).repeat(4, 1)[:L.size, :L.size], 0)
head = L.h - ndimage.minimum_filter(ndimage.gaussian_filter(L.h, 2)[::8, ::8], 9).repeat(8, 0).repeat(8, 1)[:L.size, :L.size]
crown = smooth(12, 26, head) * (1 - smooth(1.5, 2.2, s))
woods = smooth(0.50, 0.68, 0.5 + 0.5 * fbm_a(X, Z, 0.012, 3, 61))
tea_land = np.clip(sum(np.exp(-(((X - x) / (rad * 1.02)) ** 2 + ((Z - z) / (rad * 1.02)) ** 2) ** 2) for x, z, y, rad in tea_hills), 0, 1)
open_ = dry * (1 - grove) * (1 - smooth(0.12, 0.3, tea_land))
L.scatter("bamboo", 3.0, dry * np.maximum(grove * 0.92, 0.75 * smooth(0.70, 0.80, 0.5 + 0.5 * fbm_a(X, Z, 0.016, 3, 66)) * open_ * gentle), seed=3, scale=(0.8, 1.15), variants=3, sink=0.1, avoid=people, keep_off_path=2.2, lean=0.03)
L.scatter("tree", 5.2, np.clip(dry * (crown * 0.95 + open_ * gentle * (0.03 + 0.62 * woods * smooth(6, 20, lake)) + 0.40 * crag * gentle * open_), 0, 1), seed=4, scale=(0.75, 1.4), variants=4, sink=0.3, avoid=people, keep_off_path=3.2)
L.scatter("shrub", 3.4, np.clip(dry * inside * (0.10 * smooth(0.8, 1.1, s) * (1 - smooth(1.4, 1.9, s)) + 0.05 * gentle * open_ + 0.12 * woods * open_), 0, 1) * (L.h > 1.4), seed=5, scale=(0.9, 2.2), variants=2, sink=0.15, align=0.5, avoid=people, keep_off_path=1.8)
hold = ndimage.gaussian_filter(L.h, 1.0) - ndimage.gaussian_filter(L.h, 3.2)      # the brows of ledges, where a seed finds a crack
clumps = smooth(0.50, 0.66, 0.5 + 0.5 * fbm_a(X, Z, 0.045, 2, 67))
L.scatter("hang", 3.0, np.clip(inside * dry * smooth(1.3, 1.9, s) * smooth(0.5, 1.6, hold) * clumps * 0.55, 0, 1) * (L.h > 5), seed=17, variants=2, avoid=people, keep_off_path=1.5,
          sizes=lambda x, z, g: 0.8 + 2.1 * g.uniform(0, 1, len(x)) ** 2.2)
q = L.lists["hang"]
n = L.normal_at(q[:, 0], q[:, 2], 2.4)
q[:, 3] = np.arctan2(-n[:, 0], -n[:, 2])         # their branches hang to -z: away from the wall
edge = smooth(14, 30, head) * smooth(0.7, 1.3, s) * (1 - smooth(2.2, 3.2, s))
L.scatter("pine", 13.0, dry * edge * 0.55, seed=6, scale=(0.55, 0.95), variants=3, sink=0.4, avoid=people, keep_off_path=3.0)
shore = smooth(0.7, 1.5, L.h) * smooth(4.2, 2.6, L.h) * smooth(16, 8, lake) * (s < 0.6)
L.scatter("willow", 8.0, shore * 0.9, seed=7, scale=(0.8, 1.25), variants=2, sink=0.2, avoid=people, keep_off_path=3.4)
gardens = sum(np.exp(-((X - x) ** 2 + (Z - z) ** 2) / q**2) for x, z, q in ((*village, 46), (*mender, 30), (*tea, 18), (*arrival, 34), (*mill, 26), (*ferry_b, 22)))
L.scatter("blossom", 8.0, np.clip(gardens, 0, 1) * dry * gentle * 0.42, seed=8, scale=(0.85, 1.25), variants=2, sink=0.2, avoid=people, keep_off_path=3.0)
L.scatter("fern", 2.3, dry * gentle * (0.30 * grove + 0.24 * woods * open_ + 0.20 * crag * open_), seed=9, scale=(0.7, 1.5), variants=2, sink=0.04, align=0.7, avoid=people, keep_off_path=1.4)
wetland = np.clip(0.25 + 1.2 * fbm_a(X, Z, 0.022, 2, 63), 0, 1)
L.scatter("reed", 1.15, smooth(-0.75, -0.3, L.h) * smooth(0.75, 0.4, L.h) * (s < 0.5) * wetland * (lake < 6) * inside, seed=10, scale=(0.8, 1.3), variants=2, sink=0.0, avoid=[(*arrival, 17), (*ferry_a, 13), (*ferry_b, 13)], keep_off_path=1.5)
calm = sum(np.exp(-((X - x) ** 2 + (Z - z) ** 2) / q**2) for x, z, q in ((-184, 336, 34), (-194, 112, 30), (128, 44, 26), (-72, 340, 30), (76, 268, 26), (-60, 6, 22)))
L.scatter("lotus", 3.1, np.clip(calm, 0, 1) * smooth(-2.9, -2.2, L.h) * smooth(-0.35, -0.55, L.h) * 0.8, seed=11, scale=(0.8, 1.25), variants=2, avoid=[(*arrival, 17), (*ferry_a, 13)], keep_off_path=0, y_from=lambda x, z: 0 * x)
banks = smooth(half + 5, half + 0.5, D_river) + smooth(3.5, 0.5, np.abs(L.h - 0.1)) * (s > 0.35) + 0.5 * smooth(0.9, 1.4, s) * crag + 0.03 * open_
L.scatter("boulder", 3.6, np.clip(banks * 0.34 * inside * (1 - grown), 0, 1) * (L.h > -3), seed=12, variants=6, sink=0.35, align=0.4, lean=0.4, keep_off_path=2.0, avoid=people, sizes=lambda x, z, g: 0.4 + 2.0 * g.uniform(0, 1, len(x)) ** 2.4)
L.scatter("slab", 9.0, smooth(2.2, 3.2, s) * inside * (L.h > 3) * 0.55, seed=13, variants=3, sink=1.0, lean=0.10, keep_off_path=4.5, avoid=[(x, z, q + 6) for x, z, q in people], sizes=lambda x, z, g: 3.0 + 4.0 * g.uniform(0, 1, len(x)) ** 1.5)
fx, fz = np.linspace(-139.6, -148.5, 6), np.linspace(-181.0, -184.4, 6)
L.lists["boulder"] = np.concatenate([L.lists["boulder"], np.array([[x, ford - 0.16, z, 1.3 * i, 0.72, 0, 0, 3 if i % 2 else 1] for i, (x, z) in enumerate(zip(fx, fz))], F)])
# rocks that have come down with the falls and lie at their feet
rows, rng = [], np.random.default_rng(18)
for foot, ground, n in ((f2 + 10, 8.5, 15), (f1 + 9, 38.4, 9)):
    x, z = [float(np.interp(foot, arc, P[:, i])) for i in (0, 1)]
    ax, az = [float(np.interp(foot + 3, arc, P[:, i])) - q for i, q in enumerate((x, z))]
    ax, az = ax / np.hypot(ax, az), az / np.hypot(ax, az)
    w = float(np.interp(foot, arc, wide)) / 2
    for i in range(n):
        side_, on = (1, -1)[i % 2] * w * (rng.uniform(0.80, 1.15) if i < n * 0.7 else rng.uniform(0.25, 0.7)), rng.uniform(-5.5, 9)
        size = rng.uniform(1.0, 2.6) if i < n * 0.7 else rng.uniform(0.6, 1.1)
        rows.append([x - az * side_ + ax * on, ground - 0.35 * size, z + ax * side_ + az * on, rng.uniform(0, 6.28), size, rng.normal(0, 0.3), rng.normal(0, 0.3), rng.integers(0, 6)])
L.lists["boulder"] = np.concatenate([L.lists["boulder"], np.array(rows, F)])
stones = [(46, 236, 5.2, 0), (54, 229, 3.0, 1), (-58, 300, 3.6, 2), (-12, 40, 4.4, 1), (-84, 62, 5.6, 0), (-92, 70, 2.8, 2), (84, 28, 4.2, 2), (8, 128, 3.4, 1), (-160, 96, 3.4, 0), (62, 300, 2.6, 1), (-66, -8, 3.0, 2)]
L.lists["pillar"] = np.array([[x, min(float(L.at(x, z)), 0.0) * 0.5 - 0.2, z, i * 1.7, q, 0.03, -0.04, v] for i, (x, z, q, v) in enumerate(stones)], F)

# tea in rounds: hedges that follow the hill at one height, broken here and there to let a picker through
rows = []
rng = np.random.default_rng(14)
for i, (cx, cz, _, rad) in enumerate(tea_hills):
    for q in np.arange(7.0, rad * 1.02, 2.55):
        n = max(5, int(2 * np.pi * q / 4.7))
        for th in (np.arange(n) + rng.uniform()) * 2 * np.pi / n:
            x, z = cx + np.cos(th) * q, cz + np.sin(th) * q
            mine = np.argmax([np.hypot(x - a, z - b) * -1 / c for a, b, _, c in tea_hills]) == i
            if mine and rng.uniform() < 0.95 and L.at(x, z, s) < 0.8 and L.at(x, z, wide_path) < 0.15 and all(np.hypot(x - a, z - b) > w + 1.5 for a, b, w in people):
                gx, gz = -np.sin(th), np.cos(th)
                rise = float(L.at(x + gx * 2, z + gz * 2) - L.at(x - gx * 2, z - gz * 2)) / 4
                yaw = np.pi / 2 - th
                rows.append([x, float(L.at(x, z)) - 0.08, z, yaw, rng.uniform(0.94, 1.06), -rise * gz, rise * gx, rng.integers(0, 2)])
L.lists["tea"] = np.array(rows, F)
L.log(f"tea: {len(rows)} hedges")

# young rice: small squares of rows set along the hill
rows = []
rng = np.random.default_rng(15)
for i in range(len(levels)):
    for q in np.arange(edges[i] + 1.9, edges[i + 1] - 2.3, 1.95):
        line = np.array([on_hill(q, a) for a in np.linspace(-0.93, 0.93, 90)])
        run = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(line, axis=0).T))])
        at = np.arange(1.0, run[-1], 1.95)
        x, z = np.interp(at, run, line[:, 0]), np.interp(at, run, line[:, 1])
        dx, dz = np.interp(at + 0.5, run, line[:, 0]) - x, np.interp(at + 0.5, run, line[:, 1]) - z
        ok = (L.at(x, z, L.extra) > 0.93) & (L.at(x + dx * 1.8, z + dz * 1.8, L.extra) > 0.9) & (L.at(x - dx * 1.8, z - dz * 1.8, L.extra) > 0.9)
        rows += [[a, levels[i] + 0.2, b, np.arctan2(-w, u), 1.0, 0, 0, rng.integers(0, 2)] for a, b, u, w, k in zip(x, z, dx, dz, ok) if k]
L.lists["rice"] = np.array(rows, F)
L.log(f"rice: {len(rows)} squares")

# dark, smooth runs where water has come down the walls: the mask of paths smooths a wall, its shade darkens it
stain = ndimage.gaussian_filter(stain, 0.6) * smooth(1.4, 2.2, s) * inside
L.path = np.maximum(L.path, 0.9 * stain).astype(F)
shade = L.sky
L.sky = lambda: shade() * (1 - 0.72 * stain)

# out of the way: crowns that have swallowed cushions of cloud or hide the next one (cloud.gd), and what stands before the lens where one lands and looks
for name, x, z in (("tree", 47.7, -53.9), ("tree", 52.7, -54.3), ("tree", 57.2, -48.2), ("tree", -0.6, -134.4), ("tree", -0.6, -133.1), ("shrub", -0.4, -135.4),
                   ("tree", 9.3, -140.5), ("pine", 9.2, -142.8), ("tree", 61.8, -156.6), ("tree", 30.1, 0.8), ("blossom", 30.1, 2.6), ("willow", -14.4, -0.9), ("shrub", -10.0, 3.0)):
    q = L.lists[name]
    L.lists[name] = q[np.hypot(q[:, 0] - x, q[:, 2] - z) > 0.3]
L.put("blossom", [(38.5, 4.0, 1.1, 1.05, 0)])
L.put("willow", [(-18.5, -1.5, 2.0, 0.95, 1)])

# the first shore: a trodden way from the planks to the path, turf that has found the silt, and stones with ferns about them
off, _ = _polyline(X, Z, spline([(6.0, 358.0), (6.0, 363.5), (7.4, 367.5), (10.5, 371.0), (14.0, 373.0)]), 60)
tread = smooth(1.5, 0.7, off + 0.9 * fbm_a(X, Z, 0.35, 2, 81)) * landing
clump = 0.5 + 0.5 * fbm_a(X, Z, 0.11, 3, 82)
turf = smooth(0, 0.35, landing) * smooth(1.0, 1.35, L.h) * (0.42 + 0.58 * smooth(0.36, 0.58, clump)) * smooth(0.95, 0.7, s)
L.path = np.maximum(L.path, 0.85 * tread).astype(F)
L.lush = np.maximum(L.lush, turf * (1 - tread)).astype(F)
L.extra = np.where(landing > 0.02, np.minimum(L.extra, 0.72 - 0.30 * turf), L.extra).astype(F)
rng = np.random.default_rng(83)
stones = [(0.2, 364.4, 1.15, 0), (1.7, 366.0, 0.62, 3), (-1.3, 362.4, 0.55, 1), (12.6, 361.6, 0.95, 2), (14.0, 363.0, 0.55, 4), (11.3, 360.3, 0.42, 5), (22.5, 369.8, 1.0, 1),
          (2.4, 378.6, 1.25, 4), (0.6, 377.0, 0.60, 2), (17.6, 379.6, 0.9, 0), (19.0, 378.3, 0.5, 3)]
L.lists["boulder"] = np.concatenate([L.lists["boulder"], np.array([[x, float(L.at(x, z)) - 0.30 * q, z, rng.uniform(0, 6.28), q, rng.normal(0, 0.15), rng.normal(0, 0.15), v] for x, z, q, v in stones], F)])
rows = []
for x, z, q, v in stones:                       # in the lee of every stone, thinning out
    n = int(5 + 9 * q)
    a, d = rng.uniform(0, 6.28, n), q * 0.9 + 0.25 + 1.7 * rng.uniform(0, 1, n) ** 1.6
    rows += [(x + np.cos(b) * w, z + np.sin(b) * w, rng.uniform(0, 6.28), rng.uniform(0.55, 1.15), rng.integers(0, 2)) for b, w in zip(a, d)]
rows += [(x, z, rng.uniform(0, 6.28), rng.uniform(0.5, 0.95), rng.integers(0, 2)) for x, z in zip(rng.uniform(-6, 24, 260), rng.uniform(359, 382, 260)) if L.at(x, z, clump) > 0.60]
clear = lambda x, z, far: L.at(x, z) > 1.05 and L.at(x, z, landing) > 0.02 and L.at(x, z, off) > far and L.at(x, z, L.path) < 0.2 and all(np.hypot(x - a, z - b) > w for a, b, w in ((17, 370.5, 1.6), (11.5, 372.5, 1.8), (19.5, 374.5, 1.4)))
L.put("fern", [q for q in rows if clear(q[0], q[1], 1.5)])
L.put("shrub", [(-2.6, 365.6, 1.0, 1.0, 0), (15.2, 361.4, 2.2, 0.8, 1), (0.0, 379.8, 0.4, 1.1, 1), (19.6, 380.0, 4.0, 1.0, 0), (24.3, 371.0, 3.0, 0.9, 1)])
L.put("reed", [(x, z, rng.uniform(0, 6.28), rng.uniform(0.75, 1.05), rng.integers(0, 2)) for x, z in ((1.2, 357.6), (0.4, 358.4), (-0.7, 358.2), (10.6, 357.0), (11.6, 357.7), (12.5, 356.9), (24.5, 357.6), (23.4, 357.0))])

# sheets of mist about the pinnacles and over the water. A row is x y z number width height - kind
rng = np.random.default_rng(16)
rows = []
for x, z, tall in ((44, -112, 150), (-34, -200, 112), (198, -22, 112), (-114, 196, 96), (106, 206, 80), (-62, -408, 148), (-268, -408, 130), (58, -456, 126), (180, -416, 142), (412, -262, 118),
                   (448, -48, 132), (-440, 92, 124), (370, 344, 104), (-356, 340, 112), (126, -226, 96), (-184, 262, 64)):
    for q in rng.uniform(0.16, 0.62, 3):
        a, d = rng.uniform(0, 6.28), rng.uniform(20, 58)
        rows.append([x + np.cos(a) * d, 4 + tall * q, z + np.sin(a) * d, rng.uniform(0, 9), rng.uniform(110, 190), rng.uniform(20, 40), 0, 0])
for x, z in ((0, 280), (-20, 80), (90, 50), (-60, -20), (-150, 110), (0, 190), (250, -140), (-250, -160)):
    rows.append([x, max(float(L.at(x, z)), 0) + 7, z, rng.uniform(0, 9), 150, 17, 0, 0])
for k, (q, y, w, tall) in enumerate(((f2 + 9, 14.0, 34, 22), (f2 + 8, 11.0, 24, 11), (f2 + 15, 10.0, 28, 7), (f1 + 7, 41.5, 20, 11), (f1 + 10, 40.0, 17, 6), (f3 + 4, 2.4, 11, 3.5))):
    rows.append([float(np.interp(q, arc, P[:, 0])), y, float(np.interp(q, arc, P[:, 1])), k * 1.7, w, tall, 0, 1])
L.lists["mist"] = np.array(rows, F)
print("levels of the five terraces:", mains)
L.save()
L.preview("/tmp/claude-0/s/670770906000/scratchpad/out/celadon/map.png", 1100)
steep = {n: max(np.degrees(np.arctan(np.abs(np.diff(np.array(v)[:, 1])) / np.maximum(np.hypot(*np.diff(np.array(v)[:, [0, 2]], axis=0).T), 0.01)))) for n, v in L.lines.items() }
print({k: round(float(v)) for k, v in steep.items()})
print({k: [round(q, 1) for q in v["p"]] for k, v in L.places.items()})
