"""World 4, Clockmoon Ridge: a bowl of snow mountains around a frozen lake, inside a snow globe.

The traveller arrives on a terrace in the south and looks north, down over the village and the lake, to the highest peak and
the clock that hangs above it. The rim is highest there, low in the south-east, where the sun will rise through a gap."""
import numpy as np
from scipy import ndimage

from land import F, Land, _drops, _polyline, circle, ellipse, lerp, smax, smin, smooth, spline, union
from noise import blocks_a, fbm, fbm_a, ridged_a


class Window(Land):
    """a Land whose pads and trails only touch the ground near them, so that many of them stay quick"""

    def _near(self, points, reach, work):
        keep = {k: getattr(self, k) for k in ("X", "Z", "h", "path", "lush")}
        P = np.atleast_2d(np.asarray(points, float)[..., :2])
        lo = np.clip(((P.min(0) - reach + self.span / 2) / self.cell).astype(int), 0, self.size)
        hi = np.clip(((P.max(0) + reach + self.span / 2) / self.cell).astype(int) + 1, 0, self.size)
        box = np.s_[lo[1]:hi[1], lo[0]:hi[0]]
        self.whole = self.h
        for k, a in keep.items():
            setattr(self, k, a[box])
        out = work()
        for k, a in keep.items():
            if k in ("h", "path", "lush"):
                a[box] = getattr(self, k)
            setattr(self, k, a)
        self.whole = None
        return out

    def at(self, x, z, field=None):
        return super().at(x, z, getattr(self, "whole", None) if field is None else field)

    def pad(self, x, z, r, rz=None, soft=10.0, **more):
        return self._near((x, z), 1.5 * max(r, rz or r) + soft * 1.5 + 4, lambda: super(Window, self).pad(x, z, r, rz=rz, soft=soft, **more))

    def trail(self, points, width=2.2, soft=5.0, **more):
        return self._near(points, width + soft * 2 + 30, lambda: super(Window, self).trail(points, width, soft, **more))


L = Window("clockmoon", span=1536, size=2049)

# the big shapes are made on a coarse grid first: water then cuts whole valleys, not only gullies
STEP = 4
cx, cz = L.X[::STEP, ::STEP], L.Z[::STEP, ::STEP]
CELL = L.cell * STEP
wx = cx + 30 * fbm_a(cx, cz, 0.0062, 4, 1) + 7 * fbm_a(cx, cz, 0.026, 3, 3)
wz = cz + 30 * fbm_a(cx, cz, 0.0062, 4, 2) + 7 * fbm_a(cx, cz, 0.026, 3, 4)

LAKE = (0, -40)

# ---- mountains: crests drawn as lines of (x, z, height); the ground falls away from them in a hollow curve, as snow lies
RIDGES = [
    # the rim, clockwise from the pass: north massif, north-east, the gear mountain, the gap of dawn, south, west
    ([(-352, -262, 118), (-300, -345, 176), (-215, -440, 188), (-112, -478, 286), (-20, -496, 178), (70, -505, 158), (170, -480, 200),
      (262, -455, 176), (352, -385, 148), (430, -300, 186), (482, -190, 206), (512, -70, 168), (540, 60, 128), (528, 170, 84),
      (486, 262, 60), (428, 345, 98), (350, 430, 142), (240, 500, 128), (120, 535, 152), (-10, 540, 128), (-130, 520, 146), (-250, 470, 168),
      (-350, 392, 150), (-430, 292, 172), (-486, 180, 150), (-505, 60, 186), (-484, -60, 214), (-436, -160, 172), (-352, -262, 118)], 150),
    # arms that reach into the bowl
    ([(-112, -478, 286), (-86, -418, 196), (-42, -352, 116), (-20, -300, 74)], 74),
    ([(-215, -440, 188), (-205, -350, 122), (-180, -280, 72)], 64),
    ([(170, -480, 200), (150, -400, 140), (178, -330, 92), (170, -270, 58)], 72),
    ([(482, -190, 206), (420, -165, 146), (370, -205, 106), (300, -210, 74), (232, -190, 44)], 76),
    ([(512, -70, 168), (440, 0, 118), (372, 30, 86), (300, 36, 56)], 78),
    ([(-484, -60, 214), (-410, -50, 158), (-330, -72, 112), (-252, -76, 66), (-190, -92, 34)], 74),
    ([(-486, 180, 150), (-420, 140, 146), (-372, 150, 132), (-330, 178, 100), (-280, 214, 72), (-215, 232, 54)], 84),
    ([(-350, 392, 150), (-270, 356, 104), (-190, 340, 78), (-120, 352, 66)], 70),
    ([(350, 430, 142), (270, 380, 96), (196, 362, 78), (120, 380, 70)], 74),
    ([(528, 170, 84), (430, 168, 74), (352, 188, 74), (292, 210, 48)], 58),
]
dist = np.hypot(cx - LAKE[0], cz - LAKE[1]) - 112
around = np.maximum(dist, 0)
floor = 0.05 * around + 0.55 * np.maximum(around - 26, 0) ** 0.72
south = smooth(-60, 60, cz) * np.clip((cz - 74) * 0.205, 0, 72)
floor = lerp(floor, np.maximum(south, 0.25 * floor), smooth(210, 120, np.abs(cx + 6)) * smooth(30, 110, cz))
mount = np.full_like(cx, -80)
for i, (pts, width) in enumerate(RIDGES):
    P = np.array(pts, float)
    fine = spline(P[:, :2], 6.0)
    along = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(P[:, :2], axis=0).T))])
    D, T = _polyline(wx, wz, fine, 520)
    S = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(fine, axis=0).T))])
    crest = np.interp(T, np.linspace(0, S[-1], 400), np.interp(np.linspace(0, along[-1], 400), along, P[:, 2]))
    crest = crest * (1 + 0.07 * fbm_a(T / 60, cz * 0 + i * 9.7, 1.0, 3, 20 + i))
    crest = ndimage.gaussian_filter(crest, 1)
    near = D < 500
    fall = (crest + 20) * np.exp(-D / (1.25 * width * (0.8 + 0.4 * smooth(-0.4, 0.4, fbm_a(cx, cz, 0.006, 2, 40 + i))))) - 20
    mount = np.where(near, smax(mount, fall, 9.0), mount)
ribs = ridged_a(wx, wz, 0.0125, 4, 21)
mount = np.where(mount > 0, mount * (0.88 + 0.24 * ribs), mount)
r = np.hypot(cx, cz)
h = lerp(floor, smax(floor, mount, 16), smooth(8, 130, around))
h = lerp(h, 40 + 0 * h, smooth(596, 700, r))
basin = ellipse(wx * 0.35 + cx * 0.65, wz * 0.35 + cz * 0.65, *LAKE, 112, 106)
h = np.where(basin < 0, np.minimum(h, 0.5), h)
low = (h / STEP).astype(F)
_drops(low, 150_000, 5, 0.3 / STEP, 3.4, 0.17, 0.2, 90, 0.10)
low = ndimage.gaussian_filter(low * STEP, 0.7)
low = lerp(h, low, smooth(10, 190, around))     # what the water carried down must not fill the shore
L.log("great valleys")

X, Z = L.X, L.Z
h = ndimage.map_coordinates(low, [(Z + 768) / CELL, (X + 768) / CELL], order=3, mode="nearest")
s = np.hypot(*np.gradient(ndimage.gaussian_filter(h, 3), L.cell))
high = smooth(30, 120, h)
h += smooth(0.35, 1.0, s) * (0.4 + high) * 2.2 * (ridged_a(X, Z, 0.026, 3, 31) - 0.5)
L.h = h.astype(F)
L.erode(260_000, floor=0.4, seed=20261228, bite=0.10)
steep = smooth(0.85, 1.35, ndimage.gaussian_filter(L.slope(), 3))
L.crags(0.85, lo=1.0, hi=1.55, strata=0.6)

# ---- snow lies on it: gentle ground is smoothed over, and the wind builds lips out over the crests, away from the moon's side
L.h = lerp(ndimage.gaussian_filter(L.h, 3.2), L.h, np.clip(steep + 0.12, 0, 1)).astype(F)
crestness = smooth(0.5, 3.0, L.h - ndimage.gaussian_filter(L.h, 22)) * smooth(50, 90, L.h)
for k in range(1, 6):
    L.h = np.maximum(L.h, lerp(L.h, np.roll(L.h, (k // 2, k), (0, 1)) - 0.10 * k, crestness)).astype(F)
L.h += (0.35 * fbm_a(X + 0.5 * Z, Z * 0.35 - 0.2 * X, 0.05, 3, 33) * (1 - steep) * smooth(1.5, 5, L.h)).astype(F)
L.log("snow")

# ---- the lake: flat ground under the ice sheet, a low bank around it
shore = ellipse(X + 9 * fbm_a(X, Z, 0.016, 3, 51), Z + 9 * fbm_a(X, Z, 0.016, 3, 52), *LAKE, 110, 104)
L.h = lerp(0.10 + np.maximum(shore, 0) * 0.16, np.maximum(L.h, 0.10 + np.maximum(shore, 0) * 0.05), smooth(3, 22, shore))
L.h = np.where(shore < 0, -0.02 - 0 * X, np.maximum(L.h, 0.0)).astype(F)

# ---- places people use
terrace, arrival, clock = (32, 374), (31, 367), (62, 382)
v1, v2, v3 = (4, 142), (0, 194), (-8, 246)
square, bell, springs = (-24, 194), (-124, -78), (206, 108)
moth, fox = (112, 74), (98, -238)
bluff = smooth(400, 372, Z) * smooth(70, 40, np.abs(X - 40))
L.h = lerp(L.h, np.minimum(L.h, 38 + np.maximum(Z - 262, 0) * 0.17), bluff * smooth(250, 275, Z)).astype(F)
L.pad(*terrace, 12, rz=8.5, soft=11, y=66.0)
L.pad(*clock, 9, rz=8, soft=10, y=66.6)
L.pad(*v3, 47, rz=9.5, soft=13, y=37.0, turn=0.05)
L.pad(*v2, 55, rz=10.5, soft=13, y=24.0, turn=-0.04)
L.pad(*v1, 46, rz=9, soft=13, y=11.0, turn=0.06)
L.pad(-128, -76, 9, soft=9, y=3.4)
L.pad(*fox, 8, soft=12)
knoll = np.exp(-((X - moth[0]) ** 2 + (Z - moth[1]) ** 2) / 30**2)
L.h = np.maximum(L.h, 14.5 * knoll + 1.2 * fbm_a(X, Z, 0.05, 3, 67) * smooth(0.95, 0.6, knoll)).astype(F)
L.pad(*moth, 5, soft=8, y=13.6)

# hot springs: a hollow with five pools, each a little lower than the last
POOLS = [(222, 92, 7.0, 21.2), (206, 100, 6.2, 20.3), (192, 112, 8.2, 19.2), (212, 118, 5.0, 19.8), (178, 126, 5.4, 18.2)]
hollow = np.hypot((X - springs[0]) / 1.25, Z - springs[1])
L.h = lerp(L.h, 18.6 + 0.085 * (X - 178) - 0.02 * (Z - 126) + 0.8 * blocks_a(X, Z, 0.21, 5) + 0.10 * np.maximum(hollow - 20, 0), smooth(46, 24, hollow)).astype(F)
for x, z, rad, y in POOLS:
    d = circle(X + 1.6 * fbm_a(X, Z, 0.13, 2, 61), Z + 1.6 * fbm_a(X, Z, 0.13, 2, 62), x, z, rad)
    L.h = lerp(L.h, np.maximum(L.h, y + 0.28), smooth(2.6, 0.6, d) * smooth(-0.6, 0.2, d)).astype(F)
    L.h = np.where(d < 0.4, np.minimum(L.h, y + 0.25 - 0.95 * smooth(0.4, -2.2, d)), L.h).astype(F)

# the gear slope: seven steps up the eastern mountain
GEARS = [(158, -66, 9), (190, -86, 10), (224, -80, 9), (256, -100, 11), (290, -92, 9), (322, -114, 10), (352, -104, 9), (386, -128, 12)]
for i, (x, z, rad) in enumerate(GEARS):
    L.pad(x, z, rad, rz=rad * 0.8, soft=9, y=9 + 15.5 * i + (0 if i else 0.0))

PASS, SLEDGE, FALL = (-342, -248), (-374, 150), (26, -318)
L.pad(*PASS, 11, soft=16, y=116.0)
L.pad(*SLEDGE, 8, soft=12)
L.pad(*FALL, 8, soft=12, y=74.0)
# behind that shelf a waterfall came over a cliff, and froze
aside = smooth(6, 11, np.abs(X - 26))
face = Z + 0.012 * (X - 26) ** 2 + 1.5 * fbm_a(X, Z, 0.12, 3, 66) + aside * 2.4 * blocks_a(X, Z, 0.16, 69)
cliff = 0.38 * smooth(-329.5, -331.5, face) + 0.34 * smooth(-331.0, -333.0, face + 2.6 * aside) + 0.28 * smooth(-331.5, -333.5, face + 5.4 * aside)   # ledges beside it
L.h = np.maximum(L.h, lerp(L.h, 88.5 + 0.35 * np.maximum(-334 - Z, 0), cliff * smooth(46, 22, np.abs(X - 26)) * smooth(-380, -350, Z))).astype(F)
L.put("icefall", [(26, -328.6, 0.0, 1.0, 0)])
L.lists["icefall"][:, 1] = 73.8
L.pad(340, 190, 7, soft=10, y=73.0)


def look_out(x, z, near, drop=0.24, reach=110):
    """the ground before a high place falls away on the side of the lake, so one sees the whole valley from there"""
    ax, az = np.array([-x, -40.0 - z]) / np.hypot(x, z + 40)
    along, off = (X - x) * ax + (Z - z) * az, np.abs((X - x) * az - (Z - z) * ax)
    eye = L.at(x, z) + 0.2 - drop * np.maximum(along - near, 0)
    lower = np.minimum(L.h, eye + 0.030 * np.maximum(off - 9 - 0.12 * along, 0) ** 2)
    return lerp(L.h, lower, smooth(near - 4, near + 3, along) * smooth(reach, reach * 0.6, along)).astype(F)


for x, z, near in [(*PASS, 9), (*SLEDGE, 7), (386, -128, 11), (290, -92, 8)]:
    L.h = look_out(x, z, near)

W = 2.6
L.trail([(20, 372), (6, 366), (-4, 350), (4, 334), (22, 326), (24, 310), (6, 296), (-6, 280), (4, 264), (6, 250)], W, name="first", grade=0.36)
L.trail([(6, 246), (36, 236), (40, 220), (20, 208), (16, 196)], W, name="village_a", grade=0.45)
L.trail([(-46, 246), (-66, 232), (-62, 214), (-46, 200)], 2.0, name="village_b", grade=0.5)
L.trail([(16, 194), (-16, 184), (-40, 172), (-36, 156), (-18, 146)], W, name="village_c", grade=0.45)
L.trail([(48, 192), (60, 176), (54, 158), (40, 146)], 2.0, name="village_d", grade=0.5)
L.trail([(4, 142), (22, 124), (20, 106), (8, 88), (6, 66)], W, ends=(None, 0.0), name="landing")
L.trail([(22, 106), (56, 96), (84, 92), (104, 84), (111, 78)], 2.2, name="moth", grade=0.45)
L.trail([(50, 194), (88, 182), (124, 164), (156, 144), (176, 138), (190, 126)], W, name="springs", grade=0.4)
L.trail([(190, 126), (222, 134), (238, 112), (240, 84), (222, 52), (196, 16), (172, -20), (160, -56)], W, name="gears_foot", grade=0.42)
L.trail([(84, 92), (80, 66), (100, 34), (122, 2), (138, -34), (156, -62)], 2.2, name="east shore")
stair = [(158, -66)]
for (ax, az, _), (bx, bz, _) in zip(GEARS[:-1], GEARS[1:]):
    side = 15 if az < bz else -15
    stair += [((ax * 2 + bx) / 3 - 3, (az * 2 + bz) / 3 - side), ((ax + bx * 2) / 3 + 5, (az + bz * 2) / 3 - side * 1.1), (bx, bz)]
L.trail(stair, 2.2, soft=4, name="gears", grade=0.56)
L.trail([(158, -66), (152, -110), (134, -150), (122, -190), (104, -222), (98, -238)], W, name="fox")
L.trail([(98, -238), (60, -226), (26, -206), (-14, -186), (-52, -172), (-86, -150), (-112, -118), (-124, -82)], W, name="north shore")
L.trail([(60, -226), (74, -256), (52, -274), (72, -296), (48, -312), (26, -318)], 2.0, name="waterfall", grade=0.55)
L.trail([(-86, -150), (-126, -160), (-150, -190), (-192, -184), (-206, -214), (-246, -204), (-262, -234), (-296, -226), (-312, -252), (-342, -248)], 2.2,
        name="pass", grade=0.5)
L.trail([(-128, -76), (-138, -44), (-134, -8), (-118, 34), (-92, 72), (-52, 92), (-14, 98), (18, 104)], 2.2, name="west shore")
L.trail([(-54, 246), (-96, 256), (-140, 246), (-184, 262), (-230, 250), (-262, 262), (-306, 236), (-322, 206), (-356, 188), (-374, 152)], 2.2, name="ridge", grade=0.5)
L.trail([(222, 134), (252, 152), (274, 180), (306, 186), (340, 190)], 2.0, name="dawn", grade=0.5)

# the sledge run: a smooth trough that banks in its bends and runs out on the ice
RUN = [(-374, 146), (-352, 118), (-312, 100), (-270, 112), (-232, 96), (-208, 60), (-170, 46), (-128, 30), (-84, 10), (-48, -6)]
P = spline(RUN, 3.0)
S = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(P, axis=0).T))])
t = S / S[-1]
fall = ndimage.gaussian_filter1d(L.at(P[:, 0], P[:, 1]).astype(float), 9)
fall[:3] = L.at(*SLEDGE)
for i in range(1, len(fall)):                   # as the ground goes, but never up and never steeper than 27 degrees
    fall[i] = min(fall[i - 1], max(fall[i], fall[i - 1] - 0.51 * (S[i] - S[i - 1])))
fall = np.where(t > 0.86, 0, fall)
fall = ndimage.gaussian_filter1d(np.pad(fall, 12, mode="edge"), 4)[12:-12]
D, T = _polyline(X, Z, P, 80)
line = np.interp(T, S, fall)
bank = 0.030 * np.clip(D, 0, 9) ** 2
onland = smooth(-6, 6, shore)
wide = 15 + 1.7 * np.abs(L.h - line)            # deep cuts get wide, easy sides
cut = (line + bank - L.h) * (1 - smooth(5.5, np.clip(wide, 15, 72), D)) * onland
L.h = (L.h + lerp(cut, ndimage.gaussian_filter(cut, 7), smooth(6, 16, D))).astype(F)
L.lines["sledge"] = [[float(p[0]), max(0.0, float(L.at(*p))), float(p[1])] for p in P[::2]]
L.path = np.maximum(L.path, 0.34 * smooth(4.2, 2.6, D)).astype(F)
L.h = np.where(shore < 0, -0.02, L.h).astype(F)

# two houses of the middle street stand beside the filled-up way: the ground does not come in through their floors (see _village() in worlds/clockmoon/story.gd)
for x, z, hx, hz in [(24, 201, 4.6, 3.1), (10, 201, 3.9, 3.35)]:
    out = np.maximum(np.abs(X - x) - hx, np.abs(Z - z) - hz)
    L.h = np.minimum(L.h, 24.05 + 2.4 * np.maximum(out + 0.1, 0)).astype(F)

# ---- what lies where. Path: trodden snow. Lush: dry grass that pokes through. Extra: warm bare ground
s = L.slope()
gentle = 1 - smooth(0.45, 0.9, s)
moist = 0.5 + 0.5 * fbm_a(X, Z, 0.013, 4, 50)
L.lush = (gentle * smooth(0.55, 0.8, moist) * smooth(70, 20, L.h) * (shore > 2) * 0.7).astype(F)
L.lush = np.maximum(L.lush, gentle * smooth(12, 3, shore) * (shore > 1.0) * smooth(0.4, 0.6, moist)).astype(F)
L.lush = L.lush * smooth(0.52, 0.72, 0.5 + 0.5 * fbm_a(X, Z, 0.16, 3, 68))        # in tufts
L.lush = (L.lush * (1 - np.clip(L.path * 2, 0, 1))).astype(F)
pools = union([circle(X, Z, x, z, rad) for x, z, rad, _ in POOLS], 6)
L.extra = np.clip(smooth(7.5, 1.0, pools + 5 * fbm_a(X, Z, 0.09, 3, 63)), 0, 1).astype(F)

keep = [(*terrace, 19), (*clock, 15), (*moth, 30), (*fox, 10), (-128, -76, 13), (*PASS, 13), (*SLEDGE, 12), (*FALL, 14), (26, -336, 13), (340, 190, 10)]
keep += [(x + k, z, 17) for x, z, w in [(*v3, 50), (*v2, 58), (*v1, 50)] for k in range(-w, w + 1, 12)]
keep += [(x, z, rad + 3) for x, z, rad in GEARS] + [(x, z, rad + 2.5) for x, z, rad, _ in POOLS]
for x, z in (PASS, SLEDGE, (386, -128), (290, -92)):      # no tree stands in the view
    away = np.array([-x, -40.0 - z]) / np.hypot(x, z + 40)
    keep += [(x + away[0] * q, z + away[1] * q, 9 + 0.1 * q) for q in range(12, 90, 9)]
clear = (shore > 5) & (np.hypot(X, Z) < 600) & (D > 8.5)
# the first view stays open between the terrace and the peak
view = smooth(8, 26, np.abs(X - np.interp(Z, [70, 372], [-10, 26])) - np.interp(Z, [70, 360], [40, 10])) * (Z > 70) + (Z <= 70)
groves = smooth(0.50, 0.66, 0.5 + 0.5 * fbm_a(X, Z, 0.0125, 3, 61))
belt = smooth(5, 16, L.h) * smooth(172, 96, L.h + 40 * fbm_a(X, Z, 0.02, 2, 64))
fir = clear * view * belt * (1 - smooth(0.95, 1.35, s)) * (0.05 + 0.85 * groves) * (0.45 + 0.55 * smooth(0.12, 0.5, s))
fir = fir * (1 - 0.9 * smooth(200, 60, np.abs(X)) * (Z > 80) * (Z < 330) * (np.abs(X) < 80))
L.scatter("fir", 6.2, fir, seed=3, scale=(0.62, 1.3), variants=5, sink=0.12, avoid=keep, keep_off_path=3.2)
L.scatter("birch", 9.0, clear * view * gentle * smooth(1.5, 4, L.h) * smooth(60, 26, L.h) * (0.04 + 0.4 * smooth(0.55, 0.7, moist)) * (1 - groves), seed=8,
          scale=(0.8, 1.25), variants=3, sink=0.05, avoid=keep, keep_off_path=2.4)
L.scatter("bush", 6.0, clear * gentle * smooth(0.6, 3, L.h) * smooth(120, 40, L.h) * (0.05 + 0.16 * smooth(0.5, 0.7, moist)), seed=4, scale=(0.7, 1.5), variants=3,
          sink=0.08, avoid=keep, keep_off_path=1.8)
L.scatter("cliff", 7.5, clear * smooth(1.1, 1.7, s) * (L.h > 6) * 0.26, seed=5, variants=5, sink=0.45, align=0.5, lean=0.16, keep_off_path=4.0,
          avoid=[(x, z, q * 0.9) for x, z, q in keep], sizes=lambda x, z, g: 2.0 + 4.6 * g.uniform(0, 1, len(x)) ** 1.7)
L.scatter("boulder", 8.0, clear * (0.035 + 0.16 * smooth(0.6, 1.0, s) + 0.22 * smooth(9, 2, shore)), seed=6, variants=5, sink=0.42, align=0.4, lean=0.35,
          keep_off_path=2.4, avoid=keep, sizes=lambda x, z, g: 0.45 + 2.2 * g.uniform(0, 1, len(x)) ** 2.4)
rng = np.random.default_rng(44)
stones = []
for x, z, rad, _ in POOLS:
    for a in np.arange(0, 2 * np.pi, 1.05 / rad):
        k = rad + rng.uniform(-0.2, 1.7)
        if rng.uniform() < 0.8:
            stones.append((x + np.cos(a) * k, z + np.sin(a) * k, rng.uniform(0, 6.3), 0.35 + 1.0 * rng.uniform() ** 2.2, rng.integers(0, 4)))
L.put("stone", stones)
L.lists["stone"][:, 1] -= 0.25 * L.lists["stone"][:, 4]
L.put("plum", [(*moth, 0.4, 1.0, 0)])
L.put("plum_small", [(66, 226, 1.0, 1.0, 0), (-70, 208, 2.2, 0.95, 1), (52, 128, 4.0, 1.05, 1), (-62, 132, 0.4, 0.9, 0), (12, 360, 3.0, 0.9, 1), (232, 124, 5.0, 0.9, 0),
                    (-110, -100, 2.0, 1.0, 1), (170, 146, 1.6, 1.0, 1), (-34, 104, 5.4, 1.1, 0)])
L.put("bamboo", [(-74, 252, 0.3, 1.0, 0), (-80, 246, 1.3, 1.15, 1), (-76, 238, 2.6, 0.9, 0), (58, 240, 4.0, 1.0, 1), (64, 234, 5.1, 1.1, 0), (74, 196, 2.2, 1.0, 1),
                 (70, 206, 0.9, 0.85, 0), (-72, 186, 3.3, 1.05, 0), (-70, 178, 5.9, 0.9, 1), (14, 384, 1.9, 1.0, 0), (6, 378, 0.2, 0.9, 1), (240, 140, 0.8, 1.0, 1),
                 (172, 104, 2.9, 1.1, 0), (166, 110, 1.1, 0.95, 1), (62, 150, 1.0, 1.0, 0)])

# ---- names
LAMPS = [(20, 366), (6, 290), (16, 254), (-52, 202), (52, 200), (-14, 150), (12, 82), (118, 82), (196, 130), (150, -58), (-118, -72), (-336, -240)]
for i, (x, z) in enumerate(LAMPS):
    L.place(f"lamp_{i + 1}", x, z)
toward = lambda a, b: float(np.arctan2(a[0] - b[0], a[1] - b[1]))
L.place("arrival", *arrival, yaw=toward(arrival, (-60, -300)))
L.place("hourglass", 40, 375, yaw=toward((40, 375), arrival))
L.place("clock_house", *clock, yaw=toward(clock, arrival))
for k, p in {"village_1": v1, "village_2": v2, "village_3": v3, "square": square, "bell_tower": (-128, -76), "springs": (196, 126), "pass": PASS, "moth_tree": moth,
             "fox": fox, "sledge_top": SLEDGE}.items():
    L.place(k, *p, yaw=toward(p, LAKE))
L.place("roof_run_a", -48, 246)
L.place("roof_run_b", 36, 200)
L.place("lake_mid", *LAKE, y=0)
L.place("sledge_end", -48, -6, y=0)
for i, a in enumerate(np.array([200, 128, 56, -16, -88]) * np.pi / 180):
    k = (68, 58, 70, 62, 72)[i]
    L.place(f"chime_{i + 1}", LAKE[0] + k * np.sin(a), LAKE[1] + k * np.cos(a), y=0)
L.place("gears_foot", *GEARS[0][:2], yaw=toward(GEARS[0], GEARS[-1]))
for i in range(1, 7):
    L.place(f"gears_{i}", *GEARS[i][:2], yaw=toward(GEARS[i], LAKE))
L.place("gears_top", *GEARS[7][:2], yaw=toward(GEARS[7], LAKE))
L.place("vista_a", -366, 142, yaw=toward((-366, 142), LAKE))
L.place("vista_b", 26, -316, yaw=toward((26, -316), arrival))
L.place("icefall", 26, -324)
L.place("vista_c", 340, 190, yaw=toward((340, 190), LAKE))
L.lists["pool"] = np.array([[x, y, z, 0, rad, 0, 0, 0] for x, z, rad, y in POOLS], F)

# the great wheel (worlds/clockmoon/works.gd) hangs in a niche of the last cliff, open towards the cleft, so that one sees all of it from there
HUB, GO = np.array([365.5, -115.1]), np.array([0.673, -0.739])
along, off = (X - HUB[0]) * GO[0] + (Z - HUB[1]) * GO[1], -(X - HUB[0]) * GO[1] + (Z - HUB[1]) * GO[0]
rough = 0.7 * fbm_a(X, Z, 0.35, 3, 71) + 0.5 * blocks_a(X, Z, 0.4, 72)
niche = 101.7 - 0.16 * np.maximum(off, 0) + 7.0 * np.maximum(along - 9.3 - rough, 0) + 5.0 * np.maximum(np.maximum(off - 13 - rough, -3 - rough - off), 0)
L.h = np.where((along > -4) & (along < 13) & (np.abs(off - 5) < 16), np.minimum(L.h, np.maximum(niche, 99.4)), L.h).astype(F)

for k in L.lines:
    L.lines[k] = [[p[0], float(max(0.0, L.at(p[0], p[2]))), p[2]] for p in L.lines[k]]

# how steep the trails came out, in degrees along the way
for k, pts in L.lines.items():
    q = np.array(pts)[:, :3]
    d = np.diff(q, axis=0)
    print(f"  {k}: {np.hypot(d[:, 0], d[:, 2]).sum():.0f} m, steepest {np.degrees(np.arctan2(np.abs(d[:, 1]), np.hypot(d[:, 0], d[:, 2]))).max():.0f} degrees")
L.save()
L.preview()
