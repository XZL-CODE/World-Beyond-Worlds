"""Small animals, drawn in crowds by core/life.gd. Each looks towards -z and has its middle at the origin, unless it stands on feet.

    python3 life.py [gull ...] && tools/dev.sh pack gull ...

shaders/life.gdshaderinc moves them. What the four spare numbers of a vertex mean here:
    wear   how far out along a wing, 0 at the shoulder .. 1 at the tip; along a fish from the still head to the beating tail
    glow   light of its own, or light through thin wings
    sway   1 on legs
    phase  0 body, 0.25 wing, 0.5 hind wing, 0.75 tail, 1 legs"""
import sys

import numpy as np

from kit import TAU, C, Model, Part, V, _grid, curve, group, hexcol, icosphere, norm, rod, smooth_normals, sphere, tube

BODY, WING, HIND, TAIL, LEG = 0.0, 0.25, 0.5, 0.75, 1.0


def ease(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def rod_body(points, seg=8, oval=(1, 1)):
    """a body from (z, y, radius) rows, nose first"""
    P = np.array(points, float)
    q = curve(np.column_stack([P[:, 0], P[:, 1], P[:, 2]]), 3)
    return tube(np.column_stack([np.zeros(len(q)), q[:, 1], q[:, 0]]), np.maximum(q[:, 2], 0.0004), seg, oval=oval, up=(0, 1, 0))


def sheet(outline, thick=0.0, lift=None, cuts=1):
    """a flat wing: outline is a list of stations (x, lead z, trail z[, y]); three points of chord each, arched a little"""
    S = np.array([list(s) + [0] * (4 - len(s)) for s in outline], float)
    if cuts > 1:
        S = curve(S, cuts)
    k = np.array([0.0, 0.3, 0.65, 1.0])
    arch = np.array([0.0, 1.0, 0.75, 0.0])
    ch = S[:, 2] - S[:, 1]
    pos = np.stack([np.repeat(S[:, :1], 4, 1), S[:, 3:4] + arch * ch[:, None] * 0.085, S[:, 1:2] + ch[:, None] * k], -1)
    n = len(S)
    p = Part(pos, np.zeros_like(pos), np.stack([np.repeat(S[:, :1], 4, 1), np.tile(k, (n, 1))], -1), _grid(4, n, True))
    return smooth_normals(p)


def mirror(p):
    return group(p.clone(), p.clone().scale(-1, 1, 1))


def paint_by(p, fn):
    return np.array([fn(*q) for q in p.pos], float)


def bird(name, body, wing, tail, col_body, col_wing, span, beak=None, bill=C.brass, legs=None, col_tail=None, oval=(1, 1), glow=0.0, seg=8):
    m = Model(name)
    b = rod_body(body, seg, oval)
    m.add(b, "paint", paint_by(b, col_body), wear=0.0, phase=BODY)
    if beak:
        k = rod_body(beak, 5)
        m.add(k, "paint", bill, wear=0.0, phase=BODY)
    w = mirror(sheet(wing, cuts=2))
    m.add(w, "paint", paint_by(w, col_wing), wear=lambda p: np.clip(np.abs(p[:, 0]) / span, 0, 1), glow=glow, phase=WING, shade=0.95)
    t = sheet(tail)
    t = group(t, t.clone().scale(-1, 1, 1))
    m.add(t, "paint", paint_by(t, col_tail or col_wing), wear=0.0, glow=glow, phase=TAIL, shade=0.95)
    if legs:
        for s in (1, -1):
            for a, c in zip(legs[:-1], legs[1:]):
                m.add(rod((s * a[0], a[1], a[2]), (s * c[0], c[1], c[2]), a[3], 4, c[3]), "paint", hexcol(0xB9A06A), sway=1.0, phase=LEG)
    return m


WHITE, GREY, INK = hexcol(0xE9E8E2), hexcol(0x8F9AA2), hexcol(0x23272B)


def eye(m, at, r=0.012):
    for s in (1, -1):
        m.add(icosphere(1).scale(r).at((s * at[0], at[1], at[2])), "paint", V(0.012, 0.012, 0.014), phase=BODY)


def gull():
    def wing(x, y, z):
        a = abs(x)
        return INK * 1.3 if a > 0.56 and not (0.61 < a < 0.64) else WHITE if z > 0.075 - a * 0.02 else GREY
    m = bird("gull", [(-0.235, 0.022, 0.012), (-0.21, 0.026, 0.030), (-0.17, 0.028, 0.037), (-0.12, 0.014, 0.043), (-0.04, 0.0, 0.062), (0.06, 0.0, 0.058), (0.16, 0.012, 0.030), (0.22, 0.016, 0.012)],
             [(0.03, -0.10, 0.075, 0.022), (0.14, -0.135, 0.07, 0.035), (0.28, -0.165, 0.045, 0.045), (0.40, -0.13, 0.05, 0.040), (0.54, -0.065, 0.075, 0.028), (0.66, 0.02, 0.095, 0.014), (0.72, 0.085, 0.10, 0.006)],
             [(0.0, 0.15, 0.30, 0.012), (0.05, 0.15, 0.305, 0.010), (0.085, 0.18, 0.29, 0.006)],
             lambda x, y, z: WHITE, wing, 0.72, beak=[(-0.30, 0.004, 0.003), (-0.285, 0.012, 0.007), (-0.23, 0.020, 0.013)], bill=hexcol(0xD9A93F), col_tail=lambda x, y, z: WHITE)
    eye(m, (0.031, 0.036, -0.195), 0.0075)
    m.save(ao=False, lods=False)


def gull_stand():
    """on its feet, wings folded; the origin is under the feet"""
    m = Model("gull_stand")
    b = rod_body([(-0.155, 0.335, 0.014), (-0.135, 0.342, 0.032), (-0.095, 0.335, 0.036), (-0.075, 0.285, 0.040), (-0.04, 0.225, 0.062), (0.05, 0.200, 0.066), (0.15, 0.195, 0.036), (0.24, 0.195, 0.010)], 9)
    m.add(b, "paint", WHITE, phase=BODY)
    w = icosphere(2)
    w.pos = w.pos * [0.030, 0.045, 0.17]
    w.rot_x(0.10).at((0.050, 0.222, 0.075))
    tip = tube([(0.045, 0.215, 0.18), (0.02, 0.205, 0.30), (0.01, 0.203, 0.36)], [0.018, 0.010, 0.002], 6)
    for s in (1, -1):
        m.add(w.clone().scale(s, 1, 1), "paint", GREY, phase=BODY)
        m.add(tip.clone().scale(s, 1, 1), "paint", INK, phase=BODY)
        leg = [(0.028, 0.145, 0.03), (0.030, 0.075, 0.042), (0.030, 0.006, 0.02)]
        m.add(tube([(s * a, y, z) for a, y, z in leg], [0.008, 0.0055, 0.0055], 5), "paint", hexcol(0xC9A25A), phase=BODY)
        m.add(Part([(s * 0.030, 0.006, 0.03), (s * 0.055, 0.003, -0.035), (s * 0.005, 0.003, -0.035)], [[0, 1, 0]] * 3, [[0, 0]] * 3, [[0, 1, 2]] if s > 0 else [[0, 2, 1]]), "paint", hexcol(0xC9A25A), phase=BODY)
    m.add(rod_body([(-0.215, 0.318, 0.003), (-0.20, 0.326, 0.007), (-0.150, 0.334, 0.013)], 5), "paint", hexcol(0xD9A93F), phase=BODY)
    eye(m, (0.029, 0.350, -0.118), 0.0075)
    m.save(ao=False, lods=False)


def songbird():
    back, breast, wing = hexcol(0x5E6E77), hexcol(0xD9C58E), hexcol(0x39434A)
    m = bird("songbird", [(-0.078, 0.022, 0.006), (-0.066, 0.026, 0.017), (-0.045, 0.024, 0.022), (-0.018, 0.006, 0.027), (0.018, -0.002, 0.028), (0.052, 0.004, 0.014), (0.07, 0.007, 0.006)],
             [(0.012, -0.030, 0.030, 0.012), (0.05, -0.042, 0.030, 0.016), (0.085, -0.030, 0.034, 0.013), (0.118, 0.0, 0.034, 0.006)],
             [(0.0, 0.05, 0.125, 0.008), (0.010, 0.05, 0.13, 0.008), (0.020, 0.06, 0.122, 0.006)],
             lambda x, y, z: breast if y < 0.008 else back, lambda x, y, z: wing if z > 0.0 else back, 0.118,
             beak=[(-0.098, 0.018, 0.001), (-0.078, 0.021, 0.0055)], bill=INK, legs=[(0.010, -0.024, 0.008, 0.0022), (0.012, -0.045, 0.012, 0.0018), (0.012, -0.047, -0.008, 0.0015)], col_tail=lambda x, y, z: wing)
    eye(m, (0.016, 0.031, -0.060), 0.0040)
    m.save(ao=False, lods=False)


def swallow():
    top, low = hexcol(0x232F45), hexcol(0xE6DCC6)
    m = bird("swallow", [(-0.088, 0.008, 0.005), (-0.072, 0.010, 0.017), (-0.045, 0.006, 0.021), (-0.01, 0.0, 0.021), (0.035, 0.002, 0.014), (0.07, 0.004, 0.006)],
             [(0.012, -0.034, 0.022, 0.008), (0.05, -0.052, 0.012, 0.014), (0.09, -0.036, 0.020, 0.014), (0.13, -0.002, 0.038, 0.008), (0.175, 0.055, 0.066, 0.002)],
             [(0.0, 0.04, 0.085, 0.004), (0.012, 0.045, 0.105, 0.004), (0.026, 0.085, 0.15, 0.003), (0.036, 0.165, 0.172, 0.002)],
             lambda x, y, z: hexcol(0x8A4B32) if z < -0.055 and y < 0.008 else low if y < 0.002 else top, lambda x, y, z: top, 0.175, seg=7,
             beak=[(-0.100, 0.006, 0.001), (-0.086, 0.007, 0.006)], bill=INK)
    m.save(ao=False, lods=False)


def crane_far():
    """a crane as it is seen from below and far away: neck and legs stretched, black flight feathers"""
    def wing(x, y, z):
        a = abs(x)
        return INK if z > 0.05 + max(0, 0.45 - a) * 0.25 or a > 1.15 and z > -0.02 else WHITE
    m = bird("crane_far", [(-0.86, 0.06, 0.022), (-0.80, 0.065, 0.034), (-0.70, 0.045, 0.026), (-0.45, 0.02, 0.030), (-0.28, 0.0, 0.070), (-0.05, -0.02, 0.115), (0.18, 0.0, 0.080), (0.34, 0.01, 0.025)],
             [(0.05, -0.16, 0.20, 0.05), (0.30, -0.24, 0.17, 0.085), (0.60, -0.24, 0.14, 0.095), (0.90, -0.17, 0.17, 0.075), (1.15, -0.04, 0.22, 0.045), (1.27, 0.10, 0.23, 0.02)],
             [(0.0, 0.25, 0.47, 0.01), (0.07, 0.26, 0.46, 0.005), (0.11, 0.30, 0.42, 0.0)],
             lambda x, y, z: INK if -0.74 < z < -0.40 else WHITE, wing, 1.27, beak=[(-1.03, 0.03, 0.004), (-0.86, 0.055, 0.014)], bill=hexcol(0x8C8867), col_tail=lambda x, y, z: WHITE)
    for s in (1, -1):
        m.add(tube([(s * 0.035, -0.03, 0.22), (s * 0.03, -0.01, 0.55), (s * 0.028, -0.02, 0.92)], [0.014, 0.009, 0.006], 5), "paint", INK * 1.5, phase=BODY)
    m.save(ao=False, lods=False)


def butterfly():
    """white and pale yellow cards with drawn veins; the shader colours them"""
    m = Model("butterfly")
    m.add(rod_body([(-0.016, 0.002, 0.0010), (-0.012, 0.002, 0.0024), (0.0, 0.001, 0.0026), (0.018, 0.0, 0.0010)], 5), "paint", INK, phase=BODY)
    fore = [(0.0, 0.004), (0.006, -0.010), (0.022, -0.026), (0.034, -0.027), (0.036, -0.018), (0.030, -0.002), (0.018, 0.005)]
    hind = [(0.0, 0.004), (0.018, 0.004), (0.027, 0.012), (0.026, 0.022), (0.017, 0.028), (0.008, 0.022), (0.002, 0.012)]
    for pts, part, y in ((fore, WING, 0.001), (hind, HIND, 0.0)):
        c = curve(pts, 3, closed=True)
        mid = c.mean(0)
        n = len(c)
        P = np.vstack([[mid[0], y, mid[1]], np.column_stack([c[:, 0], np.full(n, y), c[:, 1]])])
        i = np.arange(n)
        f = np.stack([0 * i, 1 + i, 1 + (i + 1) % n], 1)
        p = Part(P, np.tile([0, 1, 0], (n + 1, 1)), P[:, [0, 2]] / 0.036, f)
        for s in (1, -1):
            q = p.clone()
            if s < 0:
                q.scale(-1, 1, 1)
            edge = np.concatenate([[0.0], np.ones(n)])
            m.add(q, "paint", lambda r, e=edge: np.outer(1 - 0.62 * e * (np.abs(r[:, 0]) > 0.010), [0.72, 0.72, 0.68]), wear=lambda r: np.clip(np.abs(r[:, 0]) / 0.036, 0, 1), glow=0.6, phase=part)
    for s in (1, -1):
        m.add(tube([(0, 0.003, -0.015), (s * 0.005, 0.008, -0.026), (s * 0.008, 0.009, -0.031)], 0.0004, 3), "paint", INK, phase=BODY)
    m.save(ao=False, lods=False)


def dragonfly():
    m = Model("dragonfly")
    blue = hexcol(0x4F8C9E)
    b = tube(curve([(0, 0.004, -0.014), (0, 0.004, -0.004), (0, 0.002, 0.008), (0, 0.002, 0.018), (0, 0.0, 0.055)], 4), lambda k: 0.0052 * (1 - ease(0.35, 0.5, k) * 0.66) * (0.6 + 0.4 * np.sin(min(k * 4, 1) * 1.57)), 6)
    m.add(b, "paint", lambda p: blue * (0.55 + 0.6 * (np.sin(p[:, 2] * 700) > -0.3))[:, None], phase=BODY)
    for s in (1, -1):
        m.add(icosphere(1).scale(0.0044).at((s * 0.0036, 0.006, -0.016)), "paint", hexcol(0x2B4438), phase=BODY)
        for z, part, l, w in ((-0.004, WING, 0.047, 0.0095), (0.004, HIND, 0.044, 0.0125)):
            q = np.linspace(0, 1, 7)
            wide = w * np.sin(np.pi * (0.12 + 0.86 * q)) ** 0.5
            P = np.concatenate([np.column_stack([0.003 + q * l, np.full(7, 0.006), z + (part == HIND) * 0.004 * q - wide * 0.4]), np.column_stack([0.003 + q * l, np.full(7, 0.006), z + (part == HIND) * 0.004 * q + wide * 0.6])])
            p = Part(P, np.tile([0, 1, 0], (14, 1)), np.column_stack([np.tile(q, 2), np.repeat([0, 1], 7)]), _grid(7, 2, True))
            if s < 0:
                p.scale(-1, 1, 1)
            m.add(p, "paint", hexcol(0xCFE0E0), wear=np.tile(q, 2), glow=0.9, phase=part)
    m.save(ao=False, lods=False)


def moth():
    m = Model("moth")
    m.add(rod_body([(-0.020, 0.002, 0.0020), (-0.012, 0.003, 0.0060), (0.002, 0.002, 0.0060), (0.022, 0.0, 0.0020)], 6), "paint", hexcol(0xD9D4C6), phase=BODY)
    fore = [(0.0, 0.006), (0.004, -0.008), (0.024, -0.020), (0.046, -0.022), (0.048, -0.012), (0.036, 0.008), (0.018, 0.010)]
    hind = [(0.0, 0.004), (0.020, 0.008), (0.032, 0.012), (0.030, 0.026), (0.016, 0.034), (0.006, 0.026), (0.001, 0.012)]
    for pts, part in ((fore, WING), (hind, HIND)):
        c = curve(pts, 3, closed=True)
        n = len(c)
        P = np.vstack([[0.02, 0.001, c[:, 1].mean()], np.column_stack([c[:, 0], np.full(n, 0.001), c[:, 1]])])
        i = np.arange(n)
        p = Part(P, np.tile([0, 1, 0], (n + 1, 1)), P[:, [0, 2]] / 0.048, np.stack([0 * i, 1 + i, 1 + (i + 1) % n], 1))
        for s in (1, -1):
            q = p.clone()
            if s < 0:
                q.scale(-1, 1, 1)
            m.add(q, "paint", hexcol(0xEFEBDD), wear=lambda r: np.clip(np.abs(r[:, 0]) / 0.048, 0, 1), glow=0.7, phase=part)
    for s in (1, -1):
        m.add(tube([(0, 0.004, -0.018), (s * 0.008, 0.008, -0.028), (s * 0.016, 0.006, -0.033)], [0.0014, 0.0011, 0.0003], 4), "paint", hexcol(0xCFC6AE), phase=BODY)
    m.save(ao=False, lods=False)


def swim_body(rows, seg=8):
    """a fish: rows of (z, height up, height down, half width)"""
    R = curve(np.array(rows, float), 3)
    a = np.linspace(0, TAU, seg + 1)
    c, s = np.cos(a), np.sin(a)
    P = np.stack([np.outer(R[:, 3], c), np.where(s > 0, np.outer(R[:, 1], s), np.outer(R[:, 2], s)), np.repeat(R[:, :1], seg + 1, 1)], -1)
    p = Part(P, np.zeros_like(P), np.stack([np.repeat(R[:, :1], seg + 1, 1), np.repeat(a[None], len(R), 0)], -1), _grid(seg + 1, len(R), True))
    return smooth_normals(p)


def flat_fin(points, x=0.0, lean=0.0):
    """an upright leaf in the yz plane (z, y)"""
    q = np.array(points, float)
    n = len(q)
    m = q.mean(0)
    P = np.vstack([[x, m[1], m[0]], np.column_stack([x + lean * (q[:, 1] - q[0, 1]), q[:, 1], q[:, 0]])])
    i = np.arange(n)
    return Part(P, np.tile([1, 0, 0], (n + 1, 1)), P[:, [2, 1]], np.stack([0 * i, 1 + i, 1 + (i + 1) % n], 1))


def fish():
    m = Model("fish")
    along = lambda p: ease(-0.06, 0.20, p[:, 2])
    b = swim_body([(-0.115, 0.002, 0.002, 0.002), (-0.10, 0.013, 0.013, 0.009), (-0.06, 0.026, 0.027, 0.015), (-0.01, 0.031, 0.033, 0.016), (0.05, 0.019, 0.021, 0.010), (0.092, 0.008, 0.008, 0.004), (0.105, 0.009, 0.009, 0.002)])
    top, low = hexcol(0x43606A), hexcol(0xD6DDD8)
    m.add(b, "paint", lambda p: np.where((p[:, 1] > 0.004)[:, None], top, low), wear=along, phase=BODY)
    for f in ([(0.100, 0.0), (0.125, 0.028), (0.152, 0.040), (0.140, 0.012), (0.132, 0.0), (0.140, -0.012), (0.152, -0.040), (0.125, -0.028)],
              [(-0.025, 0.028), (0.0, 0.050), (0.03, 0.040), (0.04, 0.020)], [(0.02, -0.026), (0.045, -0.042), (0.06, -0.018)]):
        m.add(flat_fin(f), "paint", hexcol(0x7D949A), wear=along, glow=0.3, phase=BODY)
    eye(m, (0.0105, 0.004, -0.092), 0.0042)
    m.save(ao=False, lods=False)


def koi():
    """seen from above: broad shoulders, long side fins. The shader paints the patches"""
    m = Model("koi")
    along = lambda p: ease(-0.10, 0.34, p[:, 2])
    b = swim_body([(-0.27, 0.006, 0.006, 0.012), (-0.25, 0.026, 0.026, 0.034), (-0.18, 0.050, 0.050, 0.052), (-0.07, 0.066, 0.066, 0.060), (0.05, 0.054, 0.052, 0.046), (0.15, 0.030, 0.030, 0.022), (0.21, 0.022, 0.022, 0.009)], 10)
    m.add(b, "paint", WHITE, wear=along, phase=BODY)
    for f in ([(0.20, 0.0), (0.25, 0.050), (0.34, 0.085), (0.325, 0.03), (0.30, 0.0), (0.325, -0.03), (0.34, -0.085), (0.25, -0.050)],
              [(-0.08, 0.060), (-0.03, 0.105), (0.05, 0.085), (0.10, 0.045)]):
        m.add(flat_fin(f), "paint", hexcol(0xDCD9CE), wear=along, glow=0.6, phase=TAIL)
    for s in (1, -1):
        for at, l, w in (((0.045, -0.02, -0.15), 0.105, 0.062), ((0.035, -0.045, 0.02), 0.060, 0.040)):
            q = curve([(0, 0), (0.4, -0.5), (1.0, -0.25), (0.95, 0.35), (0.35, 0.45)], 3, closed=True) * [l, w]
            n = len(q)
            P = np.vstack([[at[0] + l * 0.5, at[1] - 0.010, at[2] + l * 0.3], np.column_stack([at[0] + q[:, 0], at[1] - q[:, 0] * 0.2, at[2] + q[:, 1] + q[:, 0] * 0.55])])
            i = np.arange(n)
            p = Part(P, np.tile([0, 1, 0], (n + 1, 1)), P[:, [0, 2]], np.stack([0 * i, 1 + i, 1 + (i + 1) % n], 1))
            if s < 0:
                p.scale(-1, 1, 1)
            m.add(p, "paint", hexcol(0xDCD9CE), wear=lambda r, a=at, l=l: np.clip((np.abs(r[:, 0]) - a[0]) / l, 0, 1), glow=0.6, phase=WING)
        m.add(tube([(s * 0.018, -0.005, -0.262), (s * 0.032, -0.014, -0.285)], [0.003, 0.0008], 4), "paint", WHITE, phase=BODY)
    eye(m, (0.036, 0.016, -0.228), 0.0065)
    m.save(ao=False, lods=False)


def crab():
    m = Model("crab")
    shell, claw, pale = hexcol(0x6F7A66), hexcol(0x9A8F6C), hexcol(0xCBBF9C)
    b = icosphere(2)
    b.pos = np.sign(b.pos) * np.abs(b.pos) ** 0.85 * [0.050, 0.019, 0.036]
    b.pos[:, 0] *= 1 + 0.25 * np.clip(-b.pos[:, 2] / 0.036, -1, 1)
    b.move(0, 0.032, 0)
    smooth_normals(b)
    m.add(b, "paint", lambda p: np.where((p[:, 1] > 0.026)[:, None], shell * (0.8 + 0.35 * (np.sin(p[:, 0] * 190) * np.sin(p[:, 2] * 210) > 0.2))[:, None], pale), phase=BODY)
    for s in (1, -1):
        for i in range(4):
            z = -0.012 + i * 0.014
            fan = (i - 1.2) * 0.34
            d = V(np.cos(fan), 0, np.sin(fan))
            P = [V(0.040, 0.030, z), V(0.040, 0.030, z) + d * 0.034 + V(0, 0.022, 0), V(0.040, 0.030, z) + d * 0.068 + V(0, -0.028, 0)]
            leg = tube(np.array(P), [0.0056, 0.0046, 0.0012], 5)
            if s < 0:
                leg.scale(-1, 1, 1)
            m.add(leg, "paint", claw, wear=lambda p: np.clip((np.abs(p[:, 0]) - 0.04) / 0.07, 0, 1), sway=i / 4 + (0.5 if s < 0 else 0) * 0.5, phase=LEG)
        arm = tube([(0.044, 0.030, -0.024), (0.066, 0.036, -0.046), (0.050, 0.034, -0.066)], [0.006, 0.008, 0.009], 6)
        big = 1.35 if s > 0 else 0.95
        up = icosphere(1).scale(0.010 * big, 0.011 * big, 0.021 * big).rot_y(0.5).at((0.040, 0.037, -0.080))
        lo = icosphere(1).scale(0.006 * big, 0.007 * big, 0.018 * big).rot_y(0.1).at((0.026, 0.034, -0.078))
        g = group(arm, up, lo)
        if s < 0:
            g.scale(-1, 1, 1)
        m.add(g, "paint", lambda p: claw + (pale - claw) * ease(-0.075, -0.100, p[:, 2])[:, None], phase=TAIL)
        m.add(rod((s * 0.014, 0.044, -0.032), (s * 0.016, 0.060, -0.036), 0.0018, 4), "paint", claw, phase=BODY)
        m.add(icosphere(1).scale(0.0042).at((s * 0.016, 0.062, -0.036)), "paint", INK, phase=BODY)
    m.save(ao=False, lods=False)


def _facets(name, tris, col, glow=0.55, kind="paper", span=0.2):
    """folded paper: flat triangles seen from both sides"""
    m = Model(name)
    for pts, part, c in tris:
        for s in (1, -1):
            q = np.array(pts, float) * [s, 1, 1]
            n = norm(np.cross(q[1] - q[0], q[2] - q[0]))
            n = n if n[1] >= 0 or abs(n[1]) < 0.05 else -n
            m.add(Part(q, np.tile(n, (3, 1)), q[:, [0, 2]] * 4, [[0, 1, 2]]), "paint", col * c, wear=np.clip(np.abs(q[:, 0]) / span, 0, 1), glow=glow, phase=part)
    m.save(ao=False, lods=False)


def paper_crane():
    top, keel, front, tail = (0, 0.055, 0), (0, -0.035, 0), (0.0, 0.0, -0.055), (0.0, 0.0, 0.055)
    side = (0.022, 0.005, 0)
    neck, head, beak = (0, 0.115, -0.150), (0, 0.120, -0.158), (0, 0.075, -0.205)
    _facets("paper_crane", [
        ((side, front, keel), BODY, 0.86), ((side, keel, tail), BODY, 0.80), ((side, top, front), BODY, 0.95), ((side, tail, top), BODY, 0.90),
        (((0.0, 0.03, -0.030), (0.010, 0.0, -0.050), neck), BODY, 0.90), (((0.0, -0.02, -0.040), (0.010, 0.0, -0.050), neck), BODY, 0.72),
        ((neck, (0.004, 0.108, -0.156), beak), BODY, 0.95), ((neck, (0, 0.128, -0.160), beak), BODY, 0.8),
        (((0.0, 0.03, 0.030), (0.010, 0.0, 0.050), (0, 0.120, 0.170)), TAIL, 0.90), (((0.0, -0.02, 0.040), (0.010, 0.0, 0.050), (0, 0.120, 0.170)), TAIL, 0.72),
        (((0.006, 0.012, -0.048), (0.006, 0.012, 0.048), (0.115, 0.055, 0.010)), WING, 1.0), (((0.006, 0.012, -0.048), (0.115, 0.055, 0.010), (0.200, 0.070, -0.012)), WING, 0.92),
        (((0.115, 0.055, 0.010), (0.006, 0.012, 0.048), (0.200, 0.070, -0.012)), WING, 0.84)], hexcol(0xEDE7D6))


def ink_bird():
    """three strokes of a brush: two wings and a body"""
    m = Model("ink_bird")
    b = rod_body([(-0.17, 0.02, 0.002), (-0.13, 0.02, 0.018), (-0.04, 0.0, 0.032), (0.08, 0.0, 0.020), (0.24, 0.01, 0.002)], 6)
    m.add(b, "paint", V(0.02, 0.02, 0.024), phase=BODY)
    w = mirror(sheet([(0.0, -0.05, 0.05, 0.01), (0.12, -0.10, 0.03, 0.05), (0.24, -0.105, -0.01, 0.065), (0.38, -0.04, 0.03, 0.045), (0.54, 0.09, 0.10, 0.0)], cuts=3))
    m.add(w, "paint", V(0.02, 0.02, 0.024), wear=lambda p: np.clip(np.abs(p[:, 0]) / 0.54, 0, 1), phase=WING)
    m.save(ao=False, lods=False)


ALL = {f.__name__: f for f in (gull, gull_stand, songbird, swallow, crane_far, butterfly, dragonfly, moth, fish, koi, crab, paper_crane, ink_bird)}
if __name__ == "__main__":
    for k in sys.argv[1:] or ALL:
        ALL[k]()
