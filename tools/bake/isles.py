"""World 1, The Drifting Isles: the sea inside a glass float.

One main island you can read from the first jetty (village, headland lighthouse, observatory shelf, peak),
and five outer isles that each promise something from across the water."""
import numpy as np

from isles_plants import sow
from land import F, Land, circle, ellipse, lerp, smax, smin, smooth, union
from noise import blocks_a, cells_a, fbm_a, ridged_a

L = Land("isles", span=1536, size=2049)
X, Z = L.X, L.Z

# coastlines wander: distances are measured from warped coordinates
wx = X + 26 * fbm_a(X, Z, 0.0085, 4, 1) + 6 * fbm_a(X, Z, 0.034, 3, 3)
wz = Z + 26 * fbm_a(X, Z, 0.0085, 4, 2) + 6 * fbm_a(X, Z, 0.034, 3, 4)

main = union([
    ellipse(wx, wz, 0, 118, 86, 78),            # village meadow
    ellipse(wx, wz, 14, 190, 30, 40),           # tongue of land that carries the jetty
    ellipse(wx, wz, 44, 8, 96, 92),             # the peak's skirts
    ellipse(wx, wz, 148, 46, 56, 50),           # observatory shelf
    ellipse(wx, wz, -46, -96, 70, 74),          # north saddle
    ellipse(wx, wz, -104, -186, 44, 46),        # lighthouse headland
    ellipse(wx, wz, 74, -118, 52, 46),          # north-east shoulder
    ellipse(wx, wz, -92, 62, 40, 46),           # west shoulder over the lagoon
    ellipse(X * 0.7 + wx * 0.3, Z * 0.7 + wz * 0.3, -92, -28, 44, 17),   # the cape the red bridge starts from
], 34)

# each outer isle has an outline of its own
ox = X * 0.25 + wx * 0.75 + 9 * fbm_a(X, Z, 0.023, 3, 61)
oz = Z * 0.25 + wz * 0.75 + 9 * fbm_a(X, Z, 0.023, 3, 62)
E = lambda *v: ellipse(ox, oz, *v)
outer = {
    "arch": union([E(-364, 206, 44, 38, 0.4), E(-346, 244, 34, 15, -0.45), E(-330, 208, 24, 10, 0.05)], 12),          # a crescent, one arm reaching for the arch
    "bones": smax(union([E(-322, -268, 66, 40, -0.4), E(-374, -246, 26, 12, 0.7)], 10), -E(-296, -214, 30, 26, 0.2), 9),   # a white cove
    "pines": union([E(342, -106, 40, 21, 0.9), E(372, -72, 30, 18, 0.5), E(388, -112, 15, 11, 0.0)], 9),                 # two ridges with a gully between
    "pines2": union([E(402, 66, 28, 17, 0.2), E(432, 48, 17, 8, -0.6), E(372, 86, 9, 7, 0.0)], 8),
    "stack": union([E(236, -336, 40, 36, 0.0), circle(X, Z, 202, -304, 7), circle(X, Z, 270, -300, 9), circle(X, Z, 188, -346, 5)], 3),
    "wreck": union([E(290, 316, 50, 22, 0.6), E(334, 350, 30, 9, 1.1), E(250, 288, 24, 8, 0.15)], 12),                   # a sandbar with a hook
    "white": ellipse(wx * 0.55 + X * 0.45, wz * 0.55 + Z * 0.45, -176, -30, 25, 22, 0.0),                                # the white house, joined by the red bridge
}
rocks = [(-60, 262, 8), (92, 236, 10), (128, 206, 6), (-196, 128, 9), (-222, 158, 6), (-150, 214, 7), (196, 128, 9), (222, -28, 8),
         (206, -92, 11), (-196, -118, 8), (-228, -176, 11), (-176, -262, 9), (-20, -226, 10), (30, -246, 7), (132, -214, 9),
         (300, -186, 12), (330, 190, 9), (-438, -40, 13), (-470, 96, 10), (60, 420, 14), (-120, 444, 11), (470, -250, 14),
         (-60, -452, 13), (120, -470, 10), (-455, -330, 9), (448, 262, 12)]
reef = union([circle(wx * 0.4 + X * 0.6, wz * 0.4 + Z * 0.6, *r) for r in rocks], 3)

coast = np.minimum(np.minimum(main, union(list(outer.values()), 6)), reef)
inland = np.maximum(-coast, 0)
off = np.maximum(coast, 0)

# ---- sea bed: a pale shelf, then a drop, then the bottom of the glass
r = np.hypot(X, Z)
shelf = -0.55 * np.power(off, 0.72) - 0.5 * smooth(0, 6, off)
bed = np.maximum(shelf, -13 + 2.2 * fbm_a(X, Z, 0.012, 4, 8)) - 9 * smooth(60, 170, off)
bed += 0.9 * blocks_a(X, Z, 0.07, 90) * smooth(40, 3, off) * smooth(0, 5, off)
bay = np.exp(-((np.maximum(circle(X, Z, -214, 78, 62), 0) / 34) ** 2))
bed -= 9 * bay * smooth(0, 16, off)             # deep water where the whale lives
bed -= 60 * smooth(520, 640, r) ** 2

# ---- land: cliffs in some places, beaches in others
cliffy = smooth(0.42, 0.62, 0.5 + 0.5 * fbm_a(X, Z, 0.0105, 3, 12))
cliffy = np.clip(cliffy + smooth(70, 20, circle(X, Z, -104, -190, 0)) + smooth(66, 24, circle(X, Z, 150, 46, 0)), 0, 1)
beach = np.maximum(smooth(80, 30, np.hypot(X + 118, Z - 116)), smooth(56, 26, np.hypot(X - 16, Z - 214)))
beach = np.maximum(beach, smooth(90, 40, np.hypot(X - 292, Z - 318)))
cliffy *= 1 - beach
table = 7.5 + 0 * X
for cx, cz, y, rad in [(0, 130, 8.5, 60), (14, 196, 3.2, 34), (150, 46, 31, 46), (-104, -190, 25, 44), (-46, -90, 21, 60),
                       (74, -110, 27, 46), (-92, 60, 15, 40), (40, 40, 24, 60), (-116, -28, 4.5, 26)]:
    k = np.exp(-(((X - cx) ** 2 + (Z - cz) ** 2) / rad**2))
    table = lerp(table, y, np.clip(k * 1.35, 0, 1))
table = np.where(main < np.minimum(union(list(outer.values()), 6), reef), table, 6.5 + 6.5 * fbm_a(X, Z, 0.006, 2, 19))
for k, y in {"arch": 9, "bones": 3.4, "pines": 11, "pines2": 7, "stack": 44, "wreck": 2.6, "white": 9}.items():
    wild = {"arch": 5.5, "pines": 7.5, "pines2": 2.5, "stack": 0}.get(k, 0)
    y = y + wild * fbm_a(X, Z, 0.021, 4, 77)
    if k == "stack":
        y = np.where(np.hypot(X - 236, Z + 336) > 46, 17 + 6 * fbm_a(X, Z, 0.05, 2, 5), y)
    table = np.where(outer[k] < np.minimum(main, reef), y, table)
table = table + 3.2 * fbm_a(X, Z, 0.016, 4, 40) * smooth(4, 40, inland)
rise = 1 - np.exp(-inland * lerp(0.035, 0.24, cliffy))
hill = table * rise

peak = np.clip(1 - np.hypot((X - 52 + 0.2 * (Z + 34)) / np.where(X > 52, 74, 108), (Z + 34) / 92), 0, 1)
second = np.clip(1 - np.hypot((X - 4) / 62, (Z + 66) / 58), 0, 1)
spine = 0.66 + 0.62 * ridged_a(X, Z, 0.0115, 5, 21)
horn = np.clip(1 - np.hypot((X - 96) / 40, (Z + 70) / 46), 0, 1)             # a lower tooth to the north-east, so the outline is never a cone
hill += np.maximum(np.maximum(121 * peak**1.8, 52 * second**1.4), 46 * horn**1.2) * spine * smooth(0, 22, inland)
stack = np.clip(1 - np.hypot((X - 236) / 44, (Z + 336) / 40), 0, 1)
hill += 22 * stack**0.8 * smooth(0, 10, inland)

h = np.where(coast < 0, hill, bed)
L.h = (h + 0.5 * fbm_a(X, Z, 0.05, 4, 33) * smooth(0, 8, inland)).astype(F)
L.log("raw shape")
L.erode(420_000, floor=0.4, seed=20261228)
L.crags(1.0)
L.erode(60_000, floor=0.4, seed=77, steps=30, bite=0.08)
sandy = np.maximum(beach, smooth(70, 30, -outer["bones"] * -1 + 40) * (outer["bones"] < 6))
L.h = np.where((L.h < 3.2) & (L.h > -5) & (sandy > 0.25), lerp(L.h, L.h * 0.62 + 0.12, np.clip(sandy, 0, 1)), L.h).astype(F)

# ---- places people use
jetty = (15, 224)
village = (-4, 132)
obs = (152, 44)
light = (-106, -196)
maple = (92, 6)
L.pad(*village, 17, soft=22)
L.pad(-34, 112, 8, soft=9)
L.pad(26, 104, 8, soft=9)
L.pad(-30, 150, 7, soft=9)
L.pad(34, 146, 7, soft=9)
yo = L.pad(*obs, 20, soft=13)
yl = L.pad(*light, 13, soft=13)
ym = L.pad(*maple, 9, soft=10)
L.pad(-176, -30, 8, soft=7)
ytop = L.pad(50, -38, 4, soft=5)
L.pad(-318, -262, 24, soft=20, y=2.4)
L.pad(236, -336, 9, soft=9)
L.pad(-131, -28, 4, soft=6, y=2.6)
L.pad(-160, -30, 3.5, soft=5, y=2.4)
L.pad(122, -16, 2.8, soft=3.2, y=17)            # where the kite came down

W = 2.8
L.trail([(15, 206), (13, 190), (4, 172), (-2, 152), (-4, 134)], W, ends=(2.1, None), name="first")
L.trail([(-4, 134), (-34, 122), (-66, 112), (-86, 112)], W, ends=(None, 1.6), name="beach")
L.trail([(-4, 134), (12, 106), (30, 84), (56, 74), (88, 74), (114, 62), (134, 52), (150, 46)], W, name="observatory")
L.trail([(30, 84), (22, 60), (-8, 44), (-40, 26), (-56, -8), (-58, -46), (-66, -88), (-80, -126), (-92, -158), (-104, -184)], W, name="lighthouse")
L.trail([(88, 74), (118, 34), (112, 18), (92, 8)], 2.2, name="maple", grade=0.5)
L.trail([(92, 8), (100, -22), (92, -52), (66, -66), (44, -62), (36, -48), (50, -38)], 2.0, grade=0.62, name="summit")
L.trail([(-56, -8), (-84, -20), (-112, -26), (-131, -28)], 2.2, name="bridge")
L.trail([(-160, -30), (-170, -31)], 2.0, name="white")

# ---- what grows where
s = L.slope()
above = smooth(1.6, 4.2, L.h)
gentle = 1 - smooth(0.55, 1.05, s)
moist = 0.5 + 0.5 * fbm_a(X, Z, 0.013, 4, 50)
L.lush = (above * gentle * (0.45 + 0.75 * smooth(0.3, 0.62, moist)) * (1 - 0.75 * smooth(58, 92, L.h))).astype(F)
L.extra = np.clip(sandy * smooth(4.2, 1.4, L.h) * smooth(-9, -1, L.h), 0, 1).astype(F)

keep = [(*village, 26), (*obs, 26), (*light, 19), (*maple, 11), (-34, 112, 12), (26, 104, 12), (-30, 150, 11), (34, 146, 11), (-176, -30, 12),
        (50, -38, 8), (122, -16, 6), (-133, -28, 9), (-86, 112, 14), (30, 84, 9), (*jetty, 24), (-318, -262, 30), (236, -336, 11)]
groves = smooth(0.52, 0.72, 0.5 + 0.5 * fbm_a(X, Z, 0.02, 3, 61))
edge = smooth(0.35, 0.9, s) * (1 - smooth(1.5, 2.2, s))
pine = np.clip(above * (0.10 * gentle + 0.62 * groves * gentle + 0.34 * edge * (L.h > 5)) * (1 - 0.8 * smooth(70, 100, L.h)), 0, 1)
L.scatter("pine", 8.5, pine * 0.62, seed=3, scale=(0.75, 1.35), variants=5, sink=0.25, avoid=keep, keep_off_path=2.6)
L.scatter("bush", 5.0, above * gentle * (0.06 + 0.22 * groves), seed=4, scale=(0.7, 1.4), variants=3, sink=0.05, avoid=keep, keep_off_path=1.8)
steep = smooth(0.85, 1.5, s) * (L.h > -1.5)
L.scatter("cliff", 7.0, steep * 0.62, seed=5, scale=(1.0, 1.0), variants=6, sink=0.42, align=0.55, lean=0.18, keep_off_path=3.6,
          avoid=[(x, z, q * 0.8) for x, z, q in keep],
          sizes=lambda x, z, g: 2.2 + 4.2 * g.uniform(0, 1, len(x)) ** 1.6)
shore = smooth(5.5, 0.5, np.abs(L.h - 0.2)) * (1 - 0.8 * np.clip(sandy, 0, 1))
L.scatter("boulder", 6.0, np.clip(shore * 0.4 + above * 0.05 + smooth(0.6, 1.0, s) * 0.2, 0, 1) * (L.h > -4), seed=6, variants=6, sink=0.35, align=0.4,
          lean=0.4, keep_off_path=2.2, avoid=keep, sizes=lambda x, z, g: 0.5 + 2.4 * g.uniform(0, 1, len(x)) ** 2.4)

sow(L, keep)

for k, (x, z) in {"jetty": jetty, "village": village, "observatory": obs, "lighthouse": light, "maple": maple, "summit": (50, -38),
                  "beach": (-86, 112), "bridge_a": (-133, -28.5), "bridge_b": (-157, -30), "white": (-176, -30), "arch": (-352, 214),
                  "bones": (-318, -262), "pines": (356, -92), "pines2": (404, 66), "stack": (236, -336), "wreck": (292, 318),
                  "house_a": (-34, 112), "house_b": (26, 104), "house_c": (-30, 150), "house_d": (34, 146), "kite": (122, -16)}.items():
    L.place(k, x, z)
L.place("bay", -214, 78, y=0)
L.save()
L.preview("/tmp/claude-0/s/670770906000/scratchpad/isles.png", 1100)
