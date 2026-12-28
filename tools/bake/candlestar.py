"""World 6, Candlestar Sea: a mirror sea, ankle deep, inside a paper lantern.

White salt on pale water: a black wick-stone in the middle, three slender tables with a road winding up each, one long
crescent isle, and sandbars drawn between them like strokes of a brush. The painted sky is baked here too: the constellations
and the ink on the lantern's paper, both as pictures of the upper half of the sky (zenith in the middle, horizon at the rim)."""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

from land import F, HERE, Land, _polyline, circle, ellipse, lerp, smooth, spline
from noise import cells_a, fbm_a, ridged_a

TAU = 2 * np.pi
WORLD = os.path.join(HERE, "..", "..", "worlds", "candlestar")
OUT = "/tmp/claude-0/s/670770906000/scratchpad/out/candlestar"

ARRIVAL = (0, 472)
HOME = (-262, 236)
GARDEN = (196, 262)
KEEPER = (-118, -462)
KUN = (-150, 78)
# x, z, height, foot radius, top radius, turns of the road, where it starts (x, z it faces), which way it winds
TABLES = {
    "whale": (-336, -96, 66, 30, 12.0, 1.7, (-150, -20), 1),
    "crane": (206, -322, 112, 40, 12.0, 2.5, (40, -170), -1),
    "dragon": (344, 34, 88, 35, 12.0, 2.2, (250, 160), 1),
}
WICK = (0, 0, 40, 19.0, 8.0, 1.4, (0, 60), 1)
LEDGE = 4.8                                   # how wide the winding roads are


# ---------------------------------------------------------------- shapes


def terraces(inside, height, reach, step, rise=0.24, lip=0.10):
    """salt pools climbing inland from the shore: steep front, crusted lip, level pool. Returns the height and where pools lie"""
    raw = height * (1 - np.exp(-np.maximum(inside, 0) / reach)) / step
    k = np.floor(raw)
    f = raw - k
    last = k >= np.floor(height * 0.93 / step)
    y = step * (k + np.where(last, smooth(0, rise, f), smooth(0, rise, f))) + lip * smooth(rise * 0.6, rise, f) * smooth(rise * 2.1, rise * 1.2, f)
    pool = smooth(rise * 1.5, rise * 2.2, f) * smooth(1.0, 0.94, f)
    return np.where(inside > 0, y, 0), np.where(inside > 0, pool, 0)


def spiral(L, x, z, height, foot, top, turns, facing, hand, y0=6.0, ledge=LEDGE, flute=1.0, seed=1):
    """a tower with a road cut round it from the foot to the flat top. Returns points along the middle of the road"""
    n = int((foot + 45) / L.cell)
    i, j = int((x + L.span / 2) / L.cell), int((z + L.span / 2) / L.cell)
    win = (slice(max(j - n, 0), j + n), slice(max(i - n, 0), i + n))
    dx, dz = L.X[win] - x, L.Z[win] - z
    r, a = np.hypot(dx, dz), np.arctan2(dz, dx)
    a0 = np.arctan2(facing[1] - z, facing[0] - x)
    phi = np.mod(hand * (a - a0) / TAU, 1.0)
    s = np.linspace(0, turns, 400)
    rho = lerp(foot, top + 0.5, (s / turns) ** 0.92)
    way = np.concatenate([[0], np.cumsum(np.hypot(np.diff(rho), 0.5 * (rho[1:] + rho[:-1]) * TAU * np.diff(s)))])
    rise = y0 + (height - y0) * way / way[-1]
    # curtains of salt: folds that run straight down the walls
    c, q = np.cos(a), np.sin(a)
    fold = 2.4 * fbm_a(c * 3.1, q * 3.1, 1.0, 3, seed) + 1.15 * (ridged_a(c * 9.5, q * 9.5, 1.0, 3, seed + 5) - 0.45) + 0.012 * dx
    base = L.h[win]
    h = base.copy()
    edge, ye = None, None
    for k in range(int(np.ceil(turns)) + 2):
        at = phi + k
        on = at <= turns
        if k <= int(np.ceil(turns)):
            pr, py = np.interp(at, s, rho), np.interp(at, s, rise)
        out = pr + ledge / 2
        if k == 0:
            edge, ye = out + 3.0 + 0.24 * (py - y0), np.minimum(base, py)
        for ok, to, y in ((on, out, py), (~on, np.minimum(edge - 3.0, top + 1.0) + 0 * r, height + 0 * r)):
            gap = np.maximum(edge - to, 0.6)
            t = np.clip((edge - r) / gap, 0, 1)
            t = np.clip((edge - r + flute * fold * np.sin(np.pi * t) * np.minimum(gap / 7, 1)) / gap, 0, 1)
            wall = lerp(t, smooth(0.0, 1.0, t), 0.45)
            wall += 0.035 * np.sin(t * TAU * 3) * smooth(4, 14, y - ye)
            h = np.where(ok & (r < edge), ye + (y - ye) * wall, h)
        edge = np.where(on, pr - ledge / 2, -1.0)
        ye = np.where(on, py, height)
    L.h[win] = np.where(r < foot + 40, h, base).astype(F)
    # the worn line in the middle of the road
    ang = a0 + hand * s * TAU
    P = np.column_stack([x + rho * np.cos(ang), z + rho * np.sin(ang)])
    D, _ = _polyline(L.X[win], L.Z[win], P[::4], 6)
    L.path[win] = np.maximum(L.path[win], (1 - smooth(0.7, 1.7, D + 0.4 * fbm_a(L.X[win], L.Z[win], 0.3, 2, 91))) * 0.9)
    return np.column_stack([P[:, 0], rise, P[:, 1]])


def stroke(L, points, width, height=0.55, seed=1, dry=0.25, name=None, wear=0.8):
    """a sandbar laid down like a brush stroke: pressed at the start, swelling and thinning, sometimes running dry"""
    P = spline(points, 4.0)
    n = len(P)
    t = np.linspace(0, 1, n)
    lo, hi = P.min(0) - 36, P.max(0) + 36
    i0, j0 = np.maximum((lo + L.span / 2) / L.cell, 0).astype(int)
    i1, j1 = ((hi + L.span / 2) / L.cell).astype(int)
    win = (slice(j0, j1), slice(i0, i1))
    X, Z, h = L.X[win], L.Z[win], L.h[win]
    D, T = _polyline(X, Z, P, 34)
    long = float(np.hypot(*np.diff(P, axis=0).T).sum())
    press = np.interp(t, [0, 0.05, 0.16, 0.5, 0.82, 1], [0.35, 1.0, 0.72, 0.5, 0.8, 0.12])
    wave = 1 + 0.5 * np.sin(t * long / 47 + seed) * np.sin(t * long / 19 + seed * 2.3)
    w = np.interp(T / long, t, np.maximum(width * press * wave, 0.9))
    low = np.interp(T / long, t, height * (1 - dry * (0.5 + 0.5 * np.sin(t * long / 33 + seed * 1.7)) * 2.4))
    off = D + 1.6 * fbm_a(X, Z, 0.055, 3, 200 + seed)
    crown = np.where(D < 33, low - (low + 0.42) * np.clip(np.maximum(off, 0) / w, 0, 2) ** 2, -99)
    k = 0.12
    m = np.clip(0.5 + 0.5 * (crown - h) / k, 0, 1)
    h = h * (1 - m) + crown * m + k * m * (1 - m)
    L.h[win] = h
    L.path[win] = np.maximum(L.path[win], (1 - smooth(0.5, 1.5, D + 0.4 * fbm_a(X, Z, 0.35, 2, 91))) * wear * (h > 0.02))
    if name:
        L.lines[name] = [[float(p[0]), max(float(L.at(*p)), 0.0), float(p[1])] for p in P]


# ---------------------------------------------------------------- the land


def land():
    L = Land("candlestar", span=1536, size=2049)
    X, Z = L.X, L.Z
    wx = X + 11 * fbm_a(X, Z, 0.013, 3, 1) + 3.0 * fbm_a(X, Z, 0.05, 2, 3)
    wz = Z + 11 * fbm_a(X, Z, 0.013, 3, 2) + 3.0 * fbm_a(X, Z, 0.05, 2, 4)
    scallop, _ = cells_a(X, Z, 0.105, 17)         # round lobes along every rim
    lobe = 3.4 * (0.55 - scallop)

    # the bed: a hand's breadth of water, a little deeper in wide pans
    L.h = (-0.30 + 0.13 * fbm_a(X, Z, 0.0065, 3, 8)).astype(F)
    pool = np.zeros_like(L.h)

    def isle(inside, height, reach, step, **more):
        nonlocal pool
        y, p = terraces(inside, height, reach, step, **more)
        up = y > np.maximum(L.h, 0.0)
        L.h = np.where(inside > 0, np.maximum(L.h, y), np.maximum(L.h, -0.42 * smooth(0, 7, -inside) - 0.01)).astype(F)
        pool = np.where(up, p, pool)

    # home: a long crescent, its hollow turned to the wick
    ax, az = -205, 196
    ring = np.hypot(wx - ax, wz - az)
    turn = np.angle(np.exp(1j * (np.arctan2(wz - az, wx - ax) - np.arctan2(HOME[1] - az, HOME[0] - ax))))
    fat = 34 * np.sqrt(np.clip(1 - (turn / 2.05) ** 2, 0, 1))
    crescent = fat - np.abs(ring - 78 - 3 * np.cos(turn * 2)) + lobe
    isle(np.where(fat > 1, crescent, -30), 5.4, 13, 0.62)
    # low isles: the wick's round one, the grove, the first keeper's
    isle(-circle(wx * 0.4 + X * 0.6, wz * 0.4 + Z * 0.6, 0, 0, 66) + lobe, 2.6, 15, 0.42)
    isle(-circle(wx, wz, *GARDEN, 50) + lobe, 3.4, 14, 0.5)
    isle(-circle(wx, wz, *KEEPER, 25) + lobe, 3.0, 8, 0.6)
    # salt pans of no name, long and low like brush marks, for the eye to rest on: x, z, half length, half width, turn, height
    for px, pz, rx, rz, turn_, y in [(-84, 340, 22, 8, 0.5, 0.9), (104, 398, 17, 7, -0.6, 0.8), (-186, 404, 27, 10, 0.3, 1.2), (338, 322, 34, 13, -0.7, 1.6), (118, 128, 24, 8, 0.9, 0.9),
                                     (-96, -166, 28, 11, -0.4, 1.4), (62, -222, 15, 7, 0.2, 0.9), (-252, -286, 38, 15, 0.6, 1.8), (-466, 66, 30, 12, 1.2, 1.5), (-436, -256, 24, 9, -0.9, 1.0),
                                     (456, -146, 33, 14, 1.1, 1.7), (416, 246, 21, 8, 0.4, 1.0), (66, -446, 26, 10, -0.2, 1.2), (334, -468, 22, 8, 0.5, 1.0), (-40, 224, 14, 5, 1.2, 0.7),
                                     (186, -64, 23, 8, -0.5, 1.0), (-424, 350, 25, 9, 0.8, 1.0), (502, 92, 20, 8, 1.4, 0.9), (-14, -250, 19, 6, 1.0, 0.8), (236, 420, 18, 6, 0.1, 0.7)]:
        isle(-ellipse(wx, wz, px, pz, rx, rz, turn_) + lobe * 0.7, y, rz * 0.5, 0.4)
    # the aprons of the tables: Pamukkale's white stairs
    for x, z, height, foot, *_ in TABLES.values():
        a = np.arctan2(Z - z, X - x)
        spill = 9 * np.sin(a * 2 + x) + 7 * np.sin(a * 3 + z)
        isle(foot + 14 + height * 0.24 + spill - np.hypot(wx * 0.6 + X * 0.4 - x, wz * 0.6 + Z * 0.4 - z) + lobe * 1.6, 7.6, 17 + height * 0.05, 1.05, rise=0.26, lip=0.16)
    L.log("isles")

    # Kun's deep: a round well in the salt, its wall in ledges
    k = circle(X + 0.25 * (wx - X), Z + 0.25 * (wz - Z), *KUN, 30)
    well = np.interp(k, [-19, -13, -11.5, -8, -6.5, -3, -1.6, 0], [-30, -26, -17, -15, -8, -6, -1.4, -0.35])
    L.h = np.where(k < 0, np.minimum(L.h, well), lerp(-0.16, L.h, smooth(0, 9, k))).astype(F)
    pool *= k > 4

    # ---- towers
    roads = {}
    for name, (x, z, height, foot, top, turns, facing, hand) in TABLES.items():
        roads[name] = spiral(L, x, z, height, foot, top, turns, facing, hand, seed=ord(name[0]))
        pool *= np.hypot(X - x, Z - z) > foot + 6
    x, z, height, foot, top, turns, facing, hand = WICK
    roads["wick"] = spiral(L, x, z, height, foot, top, turns, facing, hand, y0=2.5, ledge=3.6, flute=0.55, seed=51)
    pool *= np.hypot(X, Z) > foot + 9
    L.log("towers")

    # ---- strokes of the brush
    foot_of = {k: (float(v[0, 0]), float(v[0, 2])) for k, v in roads.items()}
    stroke(L, [(-4, 484), (20, 482), (50, 452), (68, 394), (66, 322), (38, 262), (22, 200), (24, 130), (8, 88), (0, 58)], 15, name="sandbar_1", seed=1)
    stroke(L, [(4, 486), (-26, 480), (-62, 450), (-92, 422), (-118, 402), (-168, 356), (-196, 314), (-214, 278)], 14, name="sandbar_2", seed=2)
    stroke(L, [(66, 388), (98, 352), (128, 320), (160, 288)], 12, name="sandbar_3", seed=3)
    stroke(L, [(226, 236), (262, 214), (282, 178), (272, 136), (296, 104)], 12, name="sandbar_4", seed=4, dry=0.3)
    stroke(L, [(-52, 6), (-98, -8), (-142, -40), (-190, -52), (-240, -52), (-282, -76)], 14, name="sandbar_5", seed=5)
    stroke(L, [(24, -54), (52, -96), (44, -146), (82, -196), (124, -232), (148, -272)], 14, name="sandbar_6", seed=6)
    stroke(L, [(112, -330), (54, -366), (-8, -388), (-62, -424), (-98, -450)], 11, name="to_keeper", seed=7, dry=0.35)
    stroke(L, [(-158, 156), (-122, 126), (-86, 74), (-56, 34)], 10, name="to_wick", seed=8, dry=0.3)
    # flourishes that lead nowhere
    for i, (w, pts) in enumerate([(12, [(-520, -60), (-470, -20), (-440, 40), (-462, 120), (-430, 190)]), (10, [(420, -300), (452, -230), (438, -160), (470, -90)]),
                                  (13, [(-300, -420), (-240, -380), (-190, -330), (-196, -270)]), (10, [(180, 460), (246, 440), (300, 396), (380, 390)]),
                                  (9, [(-330, 420), (-270, 446), (-200, 440), (-150, 470)]), (9, [(84, 60), (130, 20), (190, 6), (240, 30)])]):
        stroke(L, pts, w, height=0.42, seed=20 + i, wear=0.0)
    L.log("strokes")

    # ---- level ground and gentle ways
    L.pad(*HOME, 19, soft=11, y=4.7)
    house = {"home_a": (-279, 194), "home_b": (-248, 262), "home_c": (-214, 274), "home_d": (-268, 156)}
    for p in house.values():
        L.pad(*p, 7.5, soft=8)
    L.pad(*GARDEN, 9, soft=8)
    L.pad(*KEEPER, 9, soft=7)
    L.pad(0, 477, 5, soft=6, y=0.42)
    W = 2.4
    way = lambda pts, name, **o: L.trail(pts, W, soft=3.4, name=name, dip=0.05, wear=0.9, **o)
    way([(-214, 278), (-222, 262), (-238, 250), HOME], "home")
    way([HOME, (-272, 214), (-276, 190), (-268, 160), (-252, 134), (-232, 122)], "horn")
    way([(-238, 250), (-210, 264), (-184, 262), (-160, 244), (-148, 214), (-152, 184), (-158, 156)], "east_horn")
    way([(160, 288), (176, 276), GARDEN, (212, 250), (226, 236)], "garden")
    way([(-98, -450), (-108, -456), KEEPER], "keeper")
    fx, fz = foot_of["wick"]
    way([(0, 58), (2, 44), (fx * 0.98 - 1, 31), (fx, fz)], "wick_foot", ends=(None, 2.5))
    way([(-52, 6), (-44, 20), (-24, 34), (-4, 38), (2, 44)], "wick_west")
    way([(24, -54), (44, -38), (52, -4), (42, 28), (20, 42), (2, 44)], "wick_east")
    for name, start in {"whale": (-282, -76), "dragon": (296, 104), "crane": (148, -272)}.items():
        x, z = foot_of[name]
        d = np.array([x - start[0], z - start[1]])
        way([start, (start[0] + d[0] * 0.5, start[1] + d[1] * 0.5), (x, z)], name + "_foot", ends=(None, 6.0), grade=0.36)
    way([(148, -272), (118, -300), (112, -330)], "crane_round")

    # ---- crusts wear a little, never the roads
    before = L.h.copy()
    L.erode(130_000, floor=7.0, seed=6, steps=26, bite=0.10, carry=2.4)
    road = ndimage.maximum_filter(L.path, 9) > 0.1
    for x, z, height, foot, *_ in list(TABLES.values()) + [WICK]:
        road |= (np.hypot(X - x, Z - z) < 14) & (L.h > height - 3)
    keep = np.clip(ndimage.gaussian_filter(road.astype(F), 2.0) * 1.6, 0, 1)
    L.h = lerp(L.h, before, keep).astype(F)
    L.h = np.where(np.hypot(X, Z) > 640, -0.4, L.h).astype(F)

    for name, p in roads.items():
        L.lines[name + "_road"] = [[float(v) for v in q] for q in p[::4]]

    # ---- cover: r worn, g nothing grows as grass here, b pools
    s = L.slope()
    away = 1 - np.clip(ndimage.maximum_filter(L.path, 5) * 1.6, 0, 1)
    pads = np.minimum.reduce([circle(X, Z, *p, 13) for p in [*house.values(), GARDEN, KEEPER]] + [circle(X, Z, *HOME, 24)])
    level = smooth(0.16, 0.05, ndimage.gaussian_filter(s, 1.0))
    L.extra = (pool * away * level * smooth(0, 4, pads) * (L.h > 0.2)).astype(F)

    # ---- what stands where
    clear = [(*HOME, 24), *[(*p, 11) for p in house.values()], (*KEEPER, 10), (*GARDEN, 8), (*ARRIVAL, 14), (*KUN, 32)]
    dry = smooth(0.05, 0.35, L.h) * smooth(0.6, 0.35, s) * (1 - L.extra)
    grove = np.exp(-(np.hypot(X - GARDEN[0], Z - GARDEN[1]) / 34) ** 2)
    low = L.h < 9
    pans = smooth(0.45, 0.7, 0.5 + 0.5 * fbm_a(X, Z, 0.02, 3, 61))
    crown = np.maximum(np.where(crescent > 6, 0.2, 0), np.where(np.hypot(X, Z) < 70, 0.07, 0)) * (np.hypot(X, Z) > 34)
    L.scatter("tree", 5.6, np.clip(dry * low * (0.95 * grove + crown * pans + 0.02 * (L.h > 0.6)), 0, 1), seed=3, variants=4, sink=0.05, avoid=clear, keep_off_path=2.4,
              sizes=lambda x, z, g: g.uniform(0.62, 1.25, len(x)) * (0.75 + 0.5 * np.exp(-(np.hypot(x - GARDEN[0], z - GARDEN[1]) / 30) ** 2)))
    shore = smooth(-0.34, -0.12, L.h) * smooth(0.5, 0.15, L.h) * smooth(0.5, 0.25, s)
    beds = smooth(0.56, 0.74, 0.5 + 0.5 * fbm_a(X, Z, 0.035, 3, 88))
    inner = np.hypot(X, Z) < 545
    near = smooth(9, 2, ndimage.distance_transform_edt(L.h < 0.0) * L.cell) * smooth(26, 6, ndimage.distance_transform_edt(L.h > 0.0) * L.cell)
    L.scatter("reed", 2.6, shore * beds * near * inner * 0.5, seed=5, variants=3, scale=(0.75, 1.3), sink=0.02, avoid=clear, keep_off_path=1.3)
    L.scatter("flower", 2.2, dry * low * (0.05 + 0.40 * pans + 0.35 * grove) * (L.h > 0.35), seed=6, variants=3, scale=(0.7, 1.4), sink=0.01, avoid=clear, align=0.8, keep_off_path=0.9)
    edge = smooth(0.35, 0.8, s) * smooth(-0.2, 0.3, L.h) * smooth(16, 6, L.h)
    L.scatter("salt", 4.6, np.clip(edge * 0.30 + dry * low * 0.03 + shore * inner * 0.012, 0, 1), seed=7, variants=4, sink=0.12, lean=0.12, align=0.4, avoid=clear, keep_off_path=2.0,
              sizes=lambda x, z, g: 0.45 + 1.5 * g.uniform(0, 1, len(x)) ** 2.6)
    off = np.minimum.reduce([np.abs(np.hypot(X - x, Z - z) - foot - 22 - height * 0.12) for x, z, height, foot, *_ in TABLES.values()])
    ring = smooth(16, 4, off)
    L.scatter("spire", 9.0, np.clip((ring * 0.34 + 0.035 * (L.h > 0.5)) * dry * low + 0.003 * inner * (L.h < 0) * (L.h > -1), 0, 1), seed=8, variants=4, sink=0.15, lean=0.03, avoid=clear,
              keep_off_path=3.4, sizes=lambda x, z, g: 0.6 + 1.5 * g.uniform(0, 1, len(x)) ** 2)

    # ---- names
    to = lambda x, z, tx, tz: float(np.arctan2(-(tx - x), -(tz - z)))      # yaw that faces a place
    def name(k, x, z, look=(0, 0), **more):
        L.place(k, x, z, yaw=to(x, z, *look), **more)
    name("arrival", *ARRIVAL)
    name("home", *HOME)
    for k, p in house.items():
        name(k, *p, look=(ax, az))
    for k, (x, z, height, *_) in TABLES.items():
        name(k + "_star", x, z, sky=k)
        name(k + "_foot", *foot_of[k], look=(x, z))
    name("garden", *GARDEN)
    name("first_keeper", *KEEPER)
    name("wick", fx * 0.98 - 1, 32, look=(0, 0))
    name("wick_top", 0, 0, look=(0, 100))
    L.place("kun_deep", *KUN, y=0)
    for i, (x, z) in enumerate([(66, 322), (-118, 402), (128, 320), (272, 136), (-190, -52), (44, -146)]):
        name(f"sandbar_{i + 1}", x, z)
    half = lambda k, q: roads[k][int(q * (len(roads[k]) - 1))]
    name("vista_a", -232, 122)
    v = half("dragon", 0.62)
    name("vista_b", v[0], v[2], look=(0, 0))
    v = half("crane", 0.55)
    name("vista_c", v[0], v[2], look=(0, 100))
    lamps = [(19, 479), (-250, 222), (184, 250), (12, 38), (-122, -454), (foot_of["whale"][0] + 7, foot_of["whale"][1] + 5), (foot_of["crane"][0] - 5, foot_of["crane"][1] + 7),
             (foot_of["dragon"][0] - 2, foot_of["dragon"][1] + 8), (-146, 224), (-98, -8), (82, -196), (262, 214)]
    for i, (x, z) in enumerate(lamps):
        name(f"lamp_{i + 1}", x, z)
    # the stars of each constellation, as directions from the eye: for code that wants to point at them
    for k, c in CONSTELLATIONS.items():
        L.lines["sky_" + k] = [[float(v) for v in d] for d in star_dirs(c)]
    L.save()
    L.preview(os.path.join(OUT, "land.png"), 1100)


# ---------------------------------------------------------------- the painted sky

# azimuth (from +z towards +x) and height of the middle, degrees across per unit; stars (x right, y up, size); lines through them.
# The five vessels one has come out of, then the three to be joined
CONSTELLATIONS = {
    "float": (243, 40, 8.5, [(0, 1, 1), (0.71, 0.71, .6), (1, 0, .8), (0.71, -0.71, .6), (0, -1, .9), (-0.71, -0.71, .6), (-1, 0, .8), (-0.71, 0.71, .6), (0, 0.05, .7), (0, 1.55, .8)],
              [[9, 0, 1, 2, 3, 4, 5, 6, 7, 0], [0, 8, 4], [6, 8, 2]]),
    "tray": (283, 32, 9.5, [(-1.3, 0, 1), (1.3, 0, 1), (1.0, -0.5, .7), (-1.0, -0.5, .7), (-0.75, 0.05, .5), (-0.45, 1.0, .9), (-0.15, 0.25, .5), (0.25, 0.7, .8), (0.6, 0.05, .5), (-0.8, -0.8, .6), (0.8, -0.8, .6)],
             [[0, 1, 2, 3, 0], [4, 5, 6, 7, 8], [3, 9], [2, 10]]),
    "hourglass": (92, 40, 9, [(-0.75, 1.15, .9), (0.75, 1.15, .9), (0.62, 0.55, .5), (0, 0, 1), (-0.62, 0.55, .5), (-0.62, -0.55, .5), (-0.75, -1.15, .9), (0.75, -1.15, .9), (0.62, -0.55, .5), (0, -0.75, .6)],
                  [[0, 1, 2, 3, 5, 6, 7, 8, 3, 4, 0], [3, 9]]),
    "globe": (45, 33, 8.5, [(0, 1.05, 1), (0.8, 0.65, .6), (1.0, -0.1, .8), (0.6, -0.75, .7), (-0.6, -0.75, .7), (-1.0, -0.1, .8), (-0.8, 0.65, .6), (0.85, -1.2, .8), (-0.85, -1.2, .8), (0, 0.35, .6), (0.35, -0.35, .5), (-0.35, -0.35, .5)],
              [[4, 5, 6, 0, 1, 2, 3], [3, 4, 8, 7, 3], [9, 10, 11, 9]]),
    "scroll": (342, 36, 9.5, [(-1.4, 0.75, 1), (-1.4, -0.75, .9), (1.4, -0.55, .9), (1.4, 0.95, 1), (-1.75, 0.95, .5), (-1.75, -0.95, .5), (1.75, -0.75, .5), (1.75, 1.15, .5), (-0.5, -0.1, .6), (0.0, 0.45, .8), (0.55, 0.0, .6)],
               [[4, 0, 1, 5, 4], [0, 9, 3, 2, 1], [3, 7, 6, 2], [8, 9, 10]]),
    "whale": (214, 25, 8.2, [(-1.75, 0.95, .8), (-1.25, 0.55, .7), (-1.75, 0.15, .7), (-0.65, 0.35, .6), (0.0, 0.62, .9), (0.8, 0.6, .7), (1.45, 0.2, 1), (1.3, -0.3, .7), (0.5, -0.45, .6), (-0.3, -0.2, .6), (0.35, -1.0, .8), (1.05, 0.08, .6)],
              [[0, 1, 2], [1, 3, 4, 5, 6, 7, 8, 9, 3], [8, 10, 9], [6, 11]]),
    "crane": (152, 28, 8.8, [(1.75, 0.15, .9), (1.2, 0.35, .7), (0.65, 0.05, .6), (0.1, -0.1, 1), (-0.35, 0.65, .7), (-1.0, 1.25, .9), (-0.75, 0.3, .5), (0.35, 0.75, .6), (0.75, 1.45, .9), (-0.6, -0.4, .7), (-1.55, -0.55, .6), (-1.6, -0.85, .6)],
              [[0, 1, 2, 3, 9, 10], [9, 11], [3, 4, 5, 6, 9], [2, 7, 8, 4]]),
    "dragon": (118, 27, 9.4, [(1.65, 0.75, 1), (1.3, 0.4, .7), (1.5, 0.05, .6), (0.95, 0.0, .7), (0.45, 0.45, .8), (-0.05, 0.75, .7), (-0.5, 0.35, .7), (-0.35, -0.25, .8), (0.1, -0.65, .7), (-0.35, -1.05, .7), (-1.0, -0.8, .8), (-1.5, -0.3, .6), (-1.75, 0.3, .7), (1.45, 1.2, .6), (0.7, -0.55, .5)],
               [[0, 1, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12], [1, 2], [0, 13], [3, 14]]),
}
SKY = 1536                                    # samples across half the sky
NEAR = 2.0                                    # degrees that one side of an offset can hold


def star_dirs(c):
    az, up, size, stars, _ = c
    a, e = np.radians(az), np.radians(up)
    d = np.array([np.sin(a) * np.cos(e), np.sin(e), np.cos(a) * np.cos(e)])
    right = np.cross(d, [0, 1, 0])
    right /= np.linalg.norm(right)
    over = np.cross(right, d)
    q = np.radians(np.array([[x, y] for x, y, _ in stars]) * size)
    v = d + right * np.tan(q[:, :1]) + over * np.tan(q[:, 1:])
    return v / np.linalg.norm(v, axis=1, keepdims=True)


def to_disc(d):
    """direction to a place on the round picture, in degrees from its middle"""
    d = np.asarray(d, float)
    flat = np.hypot(d[..., 0], d[..., 2]) + 1e-9
    off = np.degrees(np.arctan2(flat, d[..., 1]))
    return d[..., 0] / flat * off, d[..., 2] / flat * off


def sky():
    ax = (np.arange(SKY) + 0.5) / SKY * 180 - 90
    X, Z = np.meshgrid(ax.astype(F), ax.astype(F))
    best = np.full(X.shape, 99.0, F)
    star = np.full(X.shape, 99.0, F)
    ox, oz, who, order = (np.zeros(X.shape, F) for _ in range(4))
    for n, c in enumerate(CONSTELLATIONS.values()):
        V = star_dirs(c)
        total = sum(np.linalg.norm(np.diff(V[line], axis=0), axis=1).sum() for line in c[4])
        gone = 0.0
        for line in c[4]:
            for a, b in zip(line, line[1:]):
                l = np.linalg.norm(V[b] - V[a])
                # lines are drawn as short chords, so that they bend with the picture; they stop short of the stars
                gap = min(0.011 / l, 0.3)
                t = np.linspace(gap, 1 - gap, 7)
                px, pz = to_disc(V[a] + (V[b] - V[a]) * t[:, None])
                box = (X > px.min() - 9) & (X < px.max() + 9) & (Z > pz.min() - 9) & (Z < pz.max() + 9)
                bx, bz = X[box], Z[box]
                for k in range(6):
                    ex, ez = px[k + 1] - px[k], pz[k + 1] - pz[k]
                    u = np.clip(((bx - px[k]) * ex + (bz - pz[k]) * ez) / (ex * ex + ez * ez), 0, 1)
                    vx, vz = px[k] + ex * u - bx, pz[k] + ez * u - bz
                    d = np.hypot(vx, vz)
                    m = d < best[box]
                    for field, value in ((best, d), (ox, vx), (oz, vz), (who, np.full_like(d, n)), (order, (gone + l * (t[k] + (t[k + 1] - t[k]) * u)) / total)):
                        f = field[box]
                        f[m] = value[m]
                        field[box] = f
                gone += l
        px, pz = to_disc(V)
        for x, z, (_, _, size) in zip(px, pz, c[3]):
            star = np.minimum(star, np.hypot(X - x, Z - z) / size)
    k = np.minimum(1, NEAR / np.maximum(np.hypot(ox, oz), 1e-6))
    byte = lambda v: (np.clip(v, 0, 1) * 255 + 0.5).astype("u1")
    side = lambda v: byte(np.where(best < 90, v * k / NEAR * 0.5, 0.5) + 0.5 * (best < 90))
    save = lambda name, *ch: Image.fromarray(np.stack(ch, -1), "RGBA").save(os.path.join(WORLD, name), optimize=True)
    save("stars.png", side(ox), side(oz), byte(best / 4), np.maximum(byte(star / 4), 1))
    # which constellation is widened to the whole neighbourhood, so blending never mixes two near a line
    save("ink.png", byte(who / 8), byte(order), byte(wash(X, Z)), np.full(X.shape, 255, "u1"))
    print("sky painted")


def wash(X, Z):
    """ink on the lantern's paper: far mountains in three thin layers, a few long strokes above them"""
    a = np.arctan2(X, Z)
    up = 90 - np.hypot(X, Z)
    c, s = np.cos(a), np.sin(a)
    out = np.zeros(X.shape, F)
    for i, (base, tall, f, ink) in enumerate([(7.5, 9.0, 2.2, 0.30), (4.0, 7.0, 3.4, 0.42), (1.2, 5.5, 5.5, 0.55)]):
        crest = base + tall * (ridged_a(c * f, s * f, 1.0, 5, 300 + i) - 0.25) + 1.2 * fbm_a(c * 14, s * 14, 1.0, 3, 310 + i)
        body = smooth(0.0, 0.5, crest - up) * lerp(0.25, 1.0, smooth(6.5, 0.0, crest - up))    # wet at the crest, fading into mist
        out = np.maximum(out, body * ink)
    grain = 0.5 + 0.5 * fbm_a(X, Z, 0.35, 4, 320)
    for i, (az, h, long, tilt, bend, wide) in enumerate([(200, 33, 34, 0.10, 7, 1.5), (120, 47, 40, -0.16, -9, 1.9), (300, 40, 46, 0.05, 8, 1.6), (30, 52, 36, 0.2, 7, 1.7), (250, 62, 60, -0.1, 9, 1.4)]):
        u = np.degrees(np.angle(np.exp(1j * (a - np.radians(az))))) * np.cos(np.radians(h)) / long
        v = up - h - bend * (u * 2) ** 2 * 0.5 - tilt * u * long
        press = np.sqrt(np.clip(1 - (2 * u) ** 2, 0, 1)) * (0.6 + 0.4 * np.cos(u * 9 + i))
        hair = 0.5 + 0.5 * np.sin(v * 13 + 3 * fbm_a(X, Z, 0.08, 2, 330 + i))
        body = smooth(1.0, 0.6, np.abs(v) / (wide * press + 1e-3)) * (press > 0.05)
        dry = smooth(0.1, 0.45, grain * lerp(1.0, hair, smooth(-0.2, 0.4, u)) - 0.12)
        out = np.maximum(out, body * dry * 0.5)
    return out * smooth(-0.5, 0.8, up)


if __name__ == "__main__":
    for job in sys.argv[1:] or ["sky", "land"]:
        {"sky": sky, "land": land}[job]()
