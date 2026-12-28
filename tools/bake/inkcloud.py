"""World 5, Inkcloud Heights: a landscape painted with brush and ink on a hanging scroll.

Pinnacles of jointed rock stand in a white sea of cloud (y = 0, the ground lies 60 m under it). Two ways lead round from the
flat rock in the south: east over the studio, the inkstone and the dragon's gate, west over two mountains, the poem and the
waterfall. They meet at the tallest pinnacle, where a chain of floating rocks climbs to the top."""
import sys

import numpy as np
from scipy import ndimage

from land import F, Land as Whole, circle, ellipse, lerp, smax, smin, smooth, spline, _polyline
from noise import cells_a, fbm_a



class Land(Whole):
    """the same land, but pads and ways are worked out only around where they are: this world is mostly air"""
    corner = (0, 0)

    def at(self, x, z, field=None):
        g = self.h if field is None else field
        u = (np.asarray(x, float) + self.span / 2) / self.cell - self.corner[0]
        v = (np.asarray(z, float) + self.span / 2) / self.cell - self.corner[1]
        return ndimage.map_coordinates(g, [np.atleast_1d(v), np.atleast_1d(u)], order=1, mode="nearest").reshape(np.shape(u))

    def near(self, x0, x1, z0, z1, do, reach=34):
        f = lambda v: int(np.clip((v + self.span / 2) / self.cell, 0, self.size))
        w = slice(f(z0 - reach), f(z1 + reach)), slice(f(x0 - reach), f(x1 + reach))
        names = ["X", "Z", "h", "path", "lush"]
        whole = {k: getattr(self, k) for k in names}
        for k in names:
            setattr(self, k, whole[k][w])
        self.corner = (w[1].start, w[0].start)
        out = do()
        for k in names[2:]:
            whole[k][w] = getattr(self, k)
        for k in names:
            setattr(self, k, whole[k])
        self.corner = (0, 0)
        return out

    def pad(self, x, z, r, **more):
        return self.near(x - r, x + r, z - r, z + r, lambda: Whole.pad(self, x, z, r, **more))

    def trail(self, points, width=2.2, **more):
        q = np.array(points)
        return self.near(q[:, 0].min(), q[:, 0].max(), q[:, 1].min(), q[:, 1].max(), lambda: Whole.trail(self, points, width, **more))


L = Land("inkcloud", span=1536, size=2049)
X, Z = L.X, L.Z
DEEP = -58.0

# ---- how rock stands here: upright columns side by side, each a little in front of or behind its neighbour, ledge under ledge
wob_x, wob_z = 2.2 * fbm_a(X, Z, 0.05, 3, 11), 2.2 * fbm_a(X, Z, 0.05, 3, 12)
_, big = cells_a(X + wob_x, Z + wob_z, 1 / 11.0, 21)
_, mid = cells_a(X + wob_x, Z + wob_z, 1 / 4.6, 22)
joint = 5.2 * (big - 0.5) + 1.9 * (mid - 0.5)
swing = 5.0 * fbm_a(X, Z, 0.022, 3, 13)
ledge = fbm_a(X, Z, 0.035, 3, 14)


def around(x0, x1, z0, z1, reach=62):
    """the part of the land a stack can touch"""
    f = lambda v: int(np.clip((v + L.span / 2) / L.cell, 0, L.size))
    return slice(f(z0 - reach), f(z1 + reach)), slice(f(x0 - reach), f(x1 + reach))


def fall(d, tread, riser, lip):
    """how far the rock has dropped, d metres outside its crown: walls of `riser` metres between ledges, `tread` metres apart"""
    q = np.maximum(d, 0) / tread + 0.35 * smooth(0, 6, d) * (lip + 1)
    k = np.floor(q)
    return riser * (k + smooth(0.32, 1.0, q - k)) + 1.1 * np.maximum(d, 0)


def rock(h, x, z, rx, rz, turn, top, tread=8.0, riser=31.0, rough=1.0):
    """raises one stack. rough: how uneven its crown is; from 1 on nobody has to stand there, so it runs up to a point and leans"""
    w = around(x - rx, x + rx, z - rz, z + rz)
    d = ellipse(X[w] + 0.3 * swing[w], Z[w] - 0.3 * swing[w], x, z, rx, rz, turn)
    wild = rough >= 1
    if wild:
        d = d * (1 + 0.38 * np.cos(np.arctan2(Z[w] - z, X[w] - x) - 1.7 * x - 0.9 * z))
    d = d + joint[w]
    crown = top + rough * (7 * (big[w] - 0.62) + 2.6 * (mid[w] - 0.5)) * smooth(-9, 1, d) + rough * 0.18 * swing[w] - 1.2 * smooth(-10, 0, d)
    if wild:
        m = min(rx, rz)
        crown += (0.9 * m + 9) * (np.clip(-d / m, 0, 1.2) ** 1.25 - 0.35)
    h[w] = np.maximum(h[w], crown - fall(d, tread, riser, ledge[w]))


def ridge(h, points, half, tread=7.0, riser=30.0):
    """raises a narrow crest between two stacks: points are x, z, y"""
    P = spline([p[:2] for p in points])
    w = around(P[:, 0].min(), P[:, 0].max(), P[:, 1].min(), P[:, 1].max())
    D, T = _polyline(X[w], Z[w], P, 80)
    at = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(P, axis=0).T))])
    knots = [at[np.hypot(P[:, 0] - p[0], P[:, 1] - p[1]).argmin()] for p in points]
    d = np.minimum(D, 90) - half + 0.75 * joint[w]
    y = np.interp(T, knots, [p[2] for p in points]) + (3.0 * (big[w] - 0.7) + 1.6 * (mid[w] - 0.5)) * smooth(-half, 2, d)
    h[w] = smax(h[w], y - fall(d, tread, riser, ledge[w]), 2.0)


STACKS = {
    "arrival": [(0, 402, 27, 21, 0, 46, 8, 31, 0.5), (-18, 420, 20, 15, 0.3, 40, 8, 31, 0.6), (-46, 384, 6, 7, 0, 86, 5, 34), (-52, 398, 8, 8, 0, 62, 6, 32), (30, 424, 8, 8, 0, 56, 6, 30)],
    "nose": [(74, 326, 13, 12, 0.4, 51, 8, 31, 0.5), (90, 340, 6, 7, 0, 73, 5, 33)],
    "studio": [(122, 262, 34, 27, 0.3, 60, 8, 31, 0.4), (158, 288, 11, 13, 0.4, 88, 6, 33), (146, 300, 10, 9, 0, 70, 7, 31), (88, 250, 13, 12, 0, 55, 8, 29)],
    "mountain_a": [(62, 160, 18, 16, 0, 74, 8, 32, 0.5), (86, 148, 7, 9, 0.3, 104, 6, 34), (90, 164, 9, 8, 0, 86, 7, 32)],
    "mountain_b": [(-2, 90, 18, 16, 0, 84, 8, 32, 0.5), (-26, 74, 8, 9, 0.4, 116, 6, 34), (-32, 90, 8, 8, 0, 95, 7, 31), (6, 70, 9, 10, 0, 83, 7, 32, 0.5)],
    "poem": [(-118, 14, 30, 23, -0.3, 100, 8, 32, 0.4), (-146, -10, 9, 10, 0, 134, 6, 34), (-154, 6, 9, 9, 0, 116, 7, 32), (-104, -8, 7, 7, 0, 114, 6, 31)],
    "water": [(-226, 120, 40, 31, 0.15, 90, 8, 32, 0.4), (-268, 104, 15, 20, 0.1, 122, 7, 34, 0.6), (-272, 78, 10, 11, 0, 144, 6, 35), (-286, 96, 11, 12, 0, 132, 6, 33), (-250, 82, 9, 9, 0, 106, 7, 31)],
    "cloud": [(-40, -196, 12, 11, 0, 188, 6.5, 36, 0.4), (-26, -184, 10, 9, 0.2, 166, 6, 35), (-58, -204, 9, 10, 0, 172, 6, 35), (-36, -222, 9, 8, 0, 152, 6, 34), (-72, -192, 8, 8, 0, 138, 6, 33),
              (2, -128, 24, 17, 0.2, 112, 8, 32, 0.4), (-16, -156, 13, 11, 0.3, 128, 7, 32)],
    "tortoise": [(252, 122, 32, 27, 0.2, 68, 8, 31, 0.25), (286, 146, 7, 8, 0, 98, 5.5, 33), (292, 130, 8, 8, 0, 80, 7, 31), (264, 94, 10, 10, 0, 70, 7, 31, 0.5)],
    "ink_drop": [(194, 198, 12, 10, 0.5, 62, 7, 31, 0.5), (206, 210, 6, 6, 0, 79, 5, 32)],
    "east": [(280, 30, 15, 15, 0.2, 86, 7.5, 32, 0.5), (300, 18, 7, 8, 0, 121, 5.5, 34)],
    "gate": [(240, -120, 25, 21, 0.44, 118, 8, 32, 0.35), (198, -140, 13, 16, 0.44, 176, 6.5, 36, 0.8), (186, -160, 9, 9, 0, 148, 6, 34), (190, -122, 7, 7, 0, 136, 6, 33),
             (284, -100, 12, 15, 0.44, 162, 6.5, 35, 0.8), (302, -92, 8, 9, 0, 134, 6, 33), (292, -122, 8, 8, 0, 142, 6, 33)],
    "bend": [(134, -134, 14, 12, 0.2, 115, 7.5, 32, 0.5), (118, -150, 7, 7, 0, 143, 5.5, 34)],
    "middle": [(28, 6, 14, 13, 0.2, 92, 7.5, 32, 0.5), (44, -8, 6, 7, 0, 122, 5.5, 34)],
    "west": [(-112, 304, 13, 11, 0, 53, 7.5, 31, 0.5), (-126, 294, 6, 6, 0, 76, 5, 32)],
    "blank": [(-396, 250, 13, 10, 0.3, 9, 8, 26, 0.4)],
}
# stacks nobody climbs: they stand behind the others and make the picture deep
FAR = [(-190, -330, 13, 12, 0, 148, 6, 35), (-170, -346, 8, 8, 0, 116, 6, 33), (-206, -320, 7, 8, 0, 122, 6, 33), (-320, -200, 11, 13, 0, 128, 6, 34), (-338, -182, 7, 8, 0, 94, 6, 32),
       (70, -392, 14, 12, 0, 166, 6, 36), (90, -380, 8, 8, 0, 134, 6, 34), (48, -404, 8, 9, 0, 118, 6, 33), (394, -252, 12, 11, 0, 152, 6, 35), (376, -232, 8, 8, 0, 112, 6, 33),
       (438, -40, 9, 11, 0, 108, 6, 34), (-436, -66, 11, 10, 0, 112, 6, 34), (-424, -84, 6, 6, 0, 82, 6, 31), (400, 262, 8, 9, 0, 78, 6, 32), (-96, -474, 11, 10, 0, 124, 6, 34),
       (222, -420, 9, 9, 0, 126, 6, 34)]
RIDGES = [
    ([(18, 388, 44), (40, 364, 40), (64, 338, 48)], 3.6),
    ([(146, 244, 58), (168, 224, 55), (188, 204, 60)], 3.4),
    ([(256, -82, 110), (250, -92, 113), (246, -106, 117)], 3.6),
    ([(-14, 84, 85), (-40, 66, 88), (-68, 44, 90), (-96, 26, 98)], 2.6),
]

# slim ones that only carry a bridge from one to the next: x, z, y
PILLARS = [(80, 206, 64), (272, -22, 97), (30, -72, 101)]

h = np.full_like(X, DEEP) + 4 * fbm_a(X, Z, 0.012, 3, 8)
for stacks in list(STACKS.values()) + [FAR]:
    for s in stacks:
        rock(h, *s)
for x, z, y in PILLARS:
    rock(h, x, z, 7, 7, 0, y, 5.5, 33, 0.4)
for points, half in RIDGES:
    ridge(h, points, half)
L.h = np.maximum(ndimage.gaussian_filter(h, 0.55), DEEP - 4).astype(F)
L.log("raw shape")
L.erode(260_000, floor=4.0, seed=5, steps=40, bite=0.10, carry=2.4)
L.crags(0.55, lo=0.6, hi=1.4, strata=0.3, above=-20)

# ---- places people use
P = {"arrival": (2, 402), "studio": (122, 262), "mountain_a": (56, 156), "mountain_b": (6, 92), "poem": (-114, 18), "water_isle": (-208, 122), "cloud_foot": (4, -128),
     "cloud_top": (-40, -196), "tortoise": (250, 122), "dragon_gate": (240, -120), "blank": (-396, 250)}
R = {"arrival": 11, "studio": 13, "mountain_a": 9, "mountain_b": 9, "poem": 12, "water_isle": 12, "cloud_foot": 9, "cloud_top": 5, "tortoise": 13, "dragon_gate": 12, "blank": 6}
Y = {"arrival": 46, "studio": 60, "mountain_a": 74, "mountain_b": 84, "poem": 100, "water_isle": 90, "cloud_foot": 112, "cloud_top": 187, "tortoise": 68, "dragon_gate": 118, "blank": 9}
for k in P:
    L.pad(*P[k], R[k] * 0.8, soft=7, y=Y[k], turn=0.44 if k == "dragon_gate" else 0.0)
STANDS = {"nose": (74, 326, 51), "ink_drop": (194, 198, 62), "east": (280, 30, 86), "bend": (134, -134, 115), "middle": (28, 6, 92), "west": (-112, 304, 53)}
for x, z, y in STANDS.values():
    L.pad(x, z, 4.5, soft=6, y=y)
for x, z, y in PILLARS:
    L.pad(x, z, 4.0, soft=3, y=y)

# ---- the high spring, its fall, the pool, and the lip where the water leaves the rock for the cloud
SPRING, LIP, POOL, RIM = (-270, 112), (-254.5, 113), (-243, 116), (-232, 153)
POOL_Y = 88.6
L.pad(-262, 113, 7, soft=3, y=121.5, rz=3.2)
basin = circle(X + 1.2 * swing / 5, Z, *POOL, 8.0)
cliff = smooth(-250.5, -254.5, X) * smooth(15, 9, np.abs(Z - 113)) * smooth(-276, -270, X)
L.h = np.where(cliff > 0, lerp(L.h, np.maximum(L.h, 121.0), cliff), L.h).astype(F)
hollow = smooth(3.5, -3.0, basin) * (1 - cliff)
L.h = lerp(L.h, np.minimum(L.h, POOL_Y - 1.9), hollow).astype(F)
bank = smooth(9, 3, basin) * smooth(0, 3, basin) * (1 - cliff)
L.h = lerp(L.h, POOL_Y + 1.0, bank * 0.8).astype(F)
upper = L.river([SPRING, (-262, 113), LIP], width=2.6, depth=0.5, bank=1.6, name="spring", fall=([0, 20], [121.6, 121.0]))
brook = L.river([(-241, 122), (-240, 134), (-235, 144), RIM], width=3.0, depth=0.7, bank=3.0, name="brook", fall=([0, 14, 34], [POOL_Y, POOL_Y - 0.5, POOL_Y - 2.0]))

for k in ("spring", "brook"):
    L.lines[k] = [q[:3] for q in L.lines[k]]

L.pad(*P["mountain_b"], 6, soft=6, y=85)

# ---- the ways
W = 2.4
T = L.trail
T([(2, 396), (20, 386), (40, 364), (62, 340), (74, 326), (83, 316)], W, ends=(46, 53), name="first", grade=0.5)
T([(102, 288), (111, 276), (122, 264)], W, ends=(57, 60), name="studio", grade=0.5)
T([(122, 262), (108, 254), (94, 246), (90, 240)], W, ends=(60, 57), name="mountain", grade=0.5)
T([(66, 174), (62, 167), (57, 158)], W, ends=(71, 74), name="mountain_up", grade=0.5)
T([(122, 262), (142, 248), (168, 224), (186, 206), (194, 198)], W, name="inkstone", grade=0.55)
T([(267, 88), (262, 104), (250, 122)], W, ends=(71, 68), name="tortoise", grade=0.5)
T([(277, 44), (280, 30), (280, 18)], W, name="east", grade=0.5)
T([(257, -80), (250, -92), (246, -104), (240, -118)], W, ends=(110, 118), name="gate", grade=0.58)
T([(8, 62), (7, 76), (4, 90), (-14, 84), (-40, 66), (-68, 44), (-94, 27), (-112, 18)], W, name="poem", grade=0.5)
T([(4, -128), (12, -118), (18, -110)], W, ends=(112, 109), name="cloud_east", grade=0.5)
T([(30, -5), (28, 6), (24, 18)], W, name="middle", grade=0.5)
T([(-208, 122), (-198, 110), (-194, 104)], W, ends=(90, 90), name="water", grade=0.5)
T([(-208, 122), (-214, 138), (-222, 148)], W, name="lookout", grade=0.5)
T([(2, 402), (-18, 410), (-34, 412)], W, name="south", grade=0.5)
T([(4, -128), (-7, -124), (-15, -121)], W, ends=(112, 112), name="cloud", grade=0.5)

# ---- what hangs in the air. Rows are x y z yaw scale tilt_x tilt_z variant; the walkable top of a rock is its origin
rng = np.random.default_rng(55)
air = {"span": [], "step": [], "floe": [], "floe_pine": []}


def ground(x, z):
    return float(L.at(x, z))


def span(a, b, name):
    """a natural arch from a to b; its ends reach three metres into the rock. The model is 30 m long"""
    a, b = np.array([a[0], ground(*a), a[1]]), np.array([b[0], ground(*b), b[1]])
    d = b - a
    flat = np.hypot(d[0], d[2])
    up = np.array([-d[0] / flat * d[1], flat, -d[2] / flat * d[1]]) / np.hypot(flat, d[1])
    c = (a + b) / 2
    air["span"].append([*c, np.arctan2(d[0], d[2]), (flat + 5) / 30, np.arcsin(up[2]), -np.arcsin(up[0]), len(air["span"])])
    L.lines[name] = [list(map(float, a)), list(map(float, b))]


def steps(points, every, name, size=(0.8, 1.15), rest=0):
    """stones to jump along a curve of x, y, z. every: metres between middles; rest: each so many-th is a broad one"""
    G = np.array(points, float)
    way = spline(G[:, [0, 2]], 0.5)
    s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(way, axis=0).T))])
    knot = [s[np.hypot(*(way - g[[0, 2]]).T).argmin()] for g in G]
    n = max(2, round(s[-1] / every))
    line = []
    for i, t in enumerate(np.linspace(0, s[-1], n + 1)):
        x, z, y = np.interp(t, s, way[:, 0]), np.interp(t, s, way[:, 1]), np.interp(t, knot, G[:, 1])
        broad = rest and i % rest == rest - 1
        line.append([float(x), float(y), float(z)])
        air["step"].append([x, y, z, rng.uniform(0, 6.28), rng.uniform(*size) * (1.45 if broad else 1), 0, 0, rng.integers(0, 3)])
    L.lines[name] = line


def floe(x, y, z, size, kind, pines=1):
    """a flat island in the air, 12 m in radius at size 1"""
    turn = rng.uniform(0, 6.28)
    air["floe"].append([x, y, z, turn, size, 0, 0, kind])
    for _ in range(pines):
        a, d = rng.uniform(0, 6.28), rng.uniform(0.45, 0.7) * 11 * size
        air["floe_pine"].append([x + np.cos(a) * d, y - 0.35, z + np.sin(a) * d, rng.uniform(0, 6.28), rng.uniform(0.75, 1.15), 0, 0, rng.integers(0, 5)])


span((83, 316), (102, 288), "arch_studio")
span((267, 88), (277, 44), "arch_east")
span((24, 18), (8, 62), "arch_middle")
span((90, 240), (83, 211), "arch_mountain_a")
span((78, 201), (67, 174), "arch_mountain_b")
span((280, 17), (273, -17), "arch_gate_a")
span((271, -27), (258, -79), "arch_gate_b")
span((18, -109), (28, -77), "arch_cloud_a")
span((30, -67), (30, -6), "arch_cloud_b")
steps([(200, 62.6, 192), (208, 64.5, 172), (220, 66.5, 154), (232, 68, 142)], 5.6, "steps_inkstone")
steps([(22, 112, -132), (42, 113, -136), (60, 114, -132)], 6.4, "steps_bend_a")
floe(72, 114, -130, 1.0, 0, 2)
steps([(84, 114, -128), (102, 115, -130), (120, 115, -134)], 6.4, "steps_bend_b")
steps([(147, 115, -128), (166, 114.5, -112), (190, 113, -96), (216, 111, -88), (244, 111.5, -92)], 6.6, "steps_gate", rest=5)
steps([(-138, 100, 30), (-146, 99, 40), (-152, 98, 50)], 6.2, "steps_water_a")
floe(-158, 98, 62, 0.95, 2, 1)
steps([(-164, 97.5, 73), (-172, 95.5, 82), (-184, 93, 94), (-194, 90.5, 103)], 6.2, "steps_water_b")
steps([(-103, 53, 310), (-88, 53, 326), (-76, 51, 340)], 6.2, "steps_south_a")
floe(-68, 50, 351, 0.85, 0, 1)
steps([(-70, 49.2, 363), (-75, 47.5, 382), (-74, 45, 404), (-60, 42, 419), (-42, 39.5, 420)], 5.6, "steps_south_b", rest=4)
# up round the tallest pinnacle, a turn and a half
steps([(-20.5, 112.6, -121), (-46, 117, -136), (-72, 122, -156), (-90, 128, -184), (-88, 134, -214), (-66, 140, -238), (-34, 146, -248), (-8, 152, -232), (4, 158, -206), (-2, 164, -178),
       (-24, 170, -162), (-52, 175.5, -166), (-70, 180.5, -184), (-66, 184, -202), (-46, 187, -197)], 5.7, "cloud_stair", size=(0.92, 1.15), rest=7)
for f in [(-74, 74, 196, 1.15, 1, 2), (160, 86, 60, 1.35, 3, 3), (92, 142, -66, 0.95, 1, 1), (-176, 96, -92, 1.4, 3, 2), (346, 68, -8, 1.0, 1, 1), (164, 122, -236, 1.2, 3, 2), (-132, 104, -250, 1.0, 2, 1),
          (330, 52, 206, 0.95, 0, 1), (-310, 72, 4, 1.1, 1, 2), (-22, 128, 20, 0.8, 1, 1), (-250, 44, 236, 0.8, 2, 1), (52, 34, 236, 0.7, 0, 1), (246, 138, -196, 0.9, 1, 1), (10, 150, -300, 1.2, 3, 2)]:
    floe(*f)
if "--plan" in sys.argv:
    L.preview("/tmp/claude-0/s/670770906000/scratchpad/out/inkcloud/plan.png", 1100)
    sys.exit()

for k, v in air.items():
    L.lists[k] = np.array(v, F)
L.log("air")

# ---- what grows where. extra marks the bare painted ground (paler), lush the moss and short grass on the crowns
s = L.slope()
gentle = 1 - smooth(0.5, 1.05, s)
damp = 0.5 + 0.5 * fbm_a(X, Z, 0.028, 4, 50)
high = L.h > 5
L.lush = (high * gentle * (0.25 + 0.9 * smooth(0.34, 0.62, damp))).astype(F)
for k in P:
    L.lush *= smooth(R[k] * 0.55, R[k] * 1.15, np.hypot(X - P[k][0], Z - P[k][1]) + 10 * (damp - 0.5)) * 0.8 + 0.2
# where people stand the brush has left the paper almost bare
for k in P:
    bare = smooth(R[k] * 1.2, R[k] * 0.3, np.hypot(X - P[k][0], Z - P[k][1])) * smooth(0.30, 0.62, 0.5 + 0.5 * fbm_a(X, Z, 0.11, 4, 70))
    L.path = np.maximum(L.path, 0.62 * bare).astype(F)
keep = [(*P[k], R[k] + 1.5) for k in P] + [(*POOL, 11), (*LIP, 6), (*RIM, 5), (-240, 134, 5)] + [(x, z, 4) for x, z, _ in list(STANDS.values()) + PILLARS]
crest = ndimage.maximum_filter(L.h, 9)
brink = high * smooth(7, 3, crest - L.h) * smooth(0.3, 0.8, ndimage.maximum_filter(s, 15)) * (1 - smooth(1.2, 2.4, s))
ledges = high * (1 - smooth(0.9, 1.7, ndimage.gaussian_filter(s, 1.5)))
groves = smooth(0.48, 0.66, 0.5 + 0.5 * fbm_a(X, Z, 0.03, 3, 61))
L.scatter("pine", 7.5, np.clip(0.42 * brink + 0.20 * ledges * groves + 0.10 * ledges, 0, 1), seed=3, scale=(0.6, 1.25), variants=5, sink=0.35, avoid=keep, keep_off_path=2.8)
L.scatter("bare", 13.0, 0.30 * ledges, seed=8, scale=(0.7, 1.2), variants=3, sink=0.3, avoid=keep, keep_off_path=2.6)
wet = np.maximum(smooth(34, 16, np.hypot(X + 236, Z - 124)), np.maximum(smooth(34, 24, np.hypot(X - 122, Z - 262)), 0.8 * smooth(30, 18, np.hypot(X + 118, Z - 14))))
L.scatter("bamboo", 4.6, 0.62 * wet * gentle * high * smooth(0.42, 0.56, damp), seed=9, scale=(0.75, 1.2), variants=3, sink=0.1, avoid=keep, keep_off_path=2.6)
L.scatter("orchid", 3.2, high * gentle * (0.10 + 0.26 * groves), seed=10, scale=(0.7, 1.5), variants=2, sink=0.02, avoid=[(x, z, q * 0.7) for x, z, q in keep], keep_off_path=1.4)
L.scatter("dots", 3.4, np.clip(0.5 * brink + 0.20 * high * smooth(0.45, 0.9, s) * (1 - smooth(1.6, 2.6, s)), 0, 1), seed=11, scale=(0.7, 1.9), variants=3, sink=0.05, align=0.8,
          avoid=[(x, z, q * 0.8) for x, z, q in keep], keep_off_path=1.6)
L.scatter("boulder", 7.0, np.clip(0.16 * ledges + 0.2 * brink, 0, 1), seed=12, variants=4, sink=0.4, align=0.4, lean=0.3, keep_off_path=2.4, avoid=keep + [(-230.8, 100.6, 4.5)],     # the last one: in front of the poem
          sizes=lambda x, z, g: 0.35 + 1.9 * g.uniform(0, 1, len(x)) ** 2.2)
L.scatter("crag", 9.0, high * smooth(1.2, 2.2, s) * 0.5, seed=13, variants=5, sink=0.5, align=0.35, lean=0.10, keep_off_path=4.5, avoid=keep, sizes=lambda x, z, g: 1.8 + 3.4 * g.uniform(0, 1, len(x)) ** 1.5)
# where the cloud laps at the rock
shore = smooth(9, 3, np.abs(L.h - 2))
L.scatter("wisp", 13.0, 0.8 * ndimage.maximum_filter(shore, 13), seed=14, scale=(0.7, 1.5), variants=4, keep_off_path=0, y_from=lambda x, z: 4 + 0 * x)

# long bands that cut the mountains off from their feet. x, y, z, size
BANDS = [(-20, 34, 250, 1.3), (150, 40, 120, 1.2), (-150, 48, -80, 1.5), (60, 62, -120, 1.4), (250, 56, -40, 1.2), (-60, 82, -150, 0.9), (230, 74, -190, 1.3), (-260, 40, 40, 1.2), (80, 70, -330, 1.6),
         (-250, 60, -260, 1.6), (370, 60, -200, 1.4), (-90, 30, 160, 1.1), (330, 34, 110, 1.2), (-380, 40, -20, 1.4), (-60, 60, -420, 1.4), (200, 50, -360, 1.4)]
L.lists["band"] = np.array([[x, y, z, i * 0.37, q, 0, 0, 0] for i, (x, y, z, q) in enumerate(BANDS)], F)
for k in P:
    L.place(k, *P[k])
L.place("pool", *POOL, y=POOL_Y)
# the smooth wall beside the gate, turned towards the pad
FACE = (213, -133)
turn = np.arctan2(FACE[0] - P["dragon_gate"][0], FACE[1] - P["dragon_gate"][1])
L.lists["face"] = np.array([[FACE[0], 115, FACE[1], turn, 1, 0, 0, 0]], F)
L.place("dragon_face", FACE[0] - 2.6 * np.sin(turn), FACE[1] - 2.6 * np.cos(turn), y=131, yaw=turn)
for i, (x, z, k) in enumerate([(8, 396, "arrival"), (69, 331, None), (131, 253, "studio"), (63, 151, "mountain_a"), (189, 194, None), (242, 114, "tortoise"), (286, 27, None), (232, -111, "dragon_gate"),
                               (11, -124, "cloud_foot"), (12, 88, "mountain_b"), (-107, 10, "poem"), (-201, 129, "water_isle")]):
    to = P[k] if k else (x + 1, z)
    L.place(f"lamp_{i + 1}", x, z, yaw=np.arctan2(to[0] - x, to[1] - z))
for k, x, z, to in [("vista_a", -34, 412, "cloud_top"), ("vista_b", -222, 148, "mountain_b"), ("vista_c", 253, -128, "cloud_top")]:
    L.place(k, x, z, toward=to)
L.save()
L.preview("/tmp/claude-0/s/670770906000/scratchpad/out/inkcloud/land.png", 1100)
