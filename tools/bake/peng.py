"""Peng, the great bird the whale of the first world becomes: 62 metres from tip to tip, the same island on its back.

    python3 peng.py && tools/dev.sh pack peng          the bird
    python3 peng.py look fly rise fold                 build/mesh/peng_look_<pose>.mesh, posed and coloured, for tools/dev.sh view

It is made twice in one mesh: every point of the skin knows where it was on the whale (the colour holds the way back, REACH metres
at most), so the change is one number in shaders/peng.gdshaderinc. Wings are kept spread flat; rig() below and the shader hold the
same sums. Three materials:

    peng           the skin; the four spare numbers mean what they mean in whale.py
    peng_feather   colour is colour; wear: place along the arm, or in the fan   glow: whose (wing, tail, back, crest) in quarters
                   sway: 0 quill .. 1 tip   phase: which feather          uv: metres from the quill, -1..1 across the vane
    whale_isle     taken over from whale.py as it is"""
import sys

import numpy as np
from scipy.interpolate import PchipInterpolator

import whale as W
from kit import TAU, C, Model, Part, V, _grid, hexcol, icosphere, norm, smooth_normals, sphere, tube
from noise import fbm

WING, TAIL, BACK, CREST = 0.0, 0.25, 0.5, 0.75
REACH, REACH_FIN = 7.0, 18.0       # also in peng.gdshaderinc
SHOULDER = V(3.3, 1.5, -6.6)
JOINTS = np.array([(0, 0, 0), (5.6, 0, 1.6), (12.6, 0, -2.0), (19.0, 0, 0.6)], float)   # shoulder, elbow, wrist, tip, seen from the shoulder
BEND = (0.30, 0.66)                # where along the arm elbow and wrist are
FAN = V(0, 1.15, 9.6)             # where the tail turns
LEVEL = -9.6                       # in front of this the neck begins
NECK = 5.4
rng = np.random.default_rng(77)
ease = W.ease


# ---------------------------------------------------------------- the lines of the bird; from the shoulders to the hips they are the whale's

def joined(head, line, tail, a=-7.4, b=8.6):
    mid = [(z, float(line(z))) for z in np.linspace(a, b, 12)]
    z, v = np.array(head + mid + tail, float).T
    f = PchipInterpolator(z, v)
    return lambda q: f(np.clip(q, z[0], z[-1]))


ALONG = PchipInterpolator((-23, -20.5, -17, -12.8, -10.8, -9.2, 9.4, 13, 20.6), (-21.6, -20.7, -18.9, -16.0, -12.2, -9.2, 9.4, 11.0, 12.8))
TOP = joined([(-21.6, 0.02), (-20.6, 0.62), (-19, 1.40), (-17.4, 2.16), (-16, 2.48), (-14.4, 2.40), (-12.6, 2.24), (-11, 2.55), (-9.2, 3.08)], W.TOP, [(11, 2.35), (12.8, 1.45)])
LOW = joined([(-21.6, -0.72), (-20.8, -0.70), (-19, -0.62), (-17, -0.80), (-15.4, -0.94), (-13.6, -1.00), (-12, -1.62), (-10, -3.2), (-7.4, -4.45), (-4, -4.85), (0, -4.15), (4, -3.1)],
             lambda z: W.LOW(z) + 0.35, [(9.5, -0.9), (11.5, 0.1), (12.8, 0.7)], 6.0)
WIDE = joined([(-21.6, 0.42), (-20.4, 0.86), (-18.6, 1.38), (-16.8, 1.74), (-15.4, 1.76), (-13.6, 1.56), (-12, 1.86), (-10.4, 3.0), (-9, 4.05)], W.WIDE, [(11, 2.2), (12.8, 1.5)])
MOUTH = joined([(-21.6, -0.42), (-20.6, -0.12), (-19, 0.18), (-17.4, 0.24), (-16.5, 0.04), (-15.9, -0.16), (-14, 0.42), (-12, 0.35), (-9.4, -0.55)], W.MOUTH, [(12.8, 1.0)])
EYE = (-15.9, 0.96)
EYE_SIZE = 1.0


def section(z, a):
    """as in whale.py: a runs 0..1 over the back, 1..2 under the belly"""
    z, a = np.broadcast_arrays(np.asarray(z, float), np.asarray(a, float))
    up = a <= 1
    cs, sn = np.cos(a * np.pi), np.sin(a * np.pi)
    head = ease(-13, -17.5, z)
    b = np.sqrt(np.maximum(1 - (1 - np.clip((z + 21.6) / 1.5, 0, 1)) ** 2, 0))
    mid = MOUTH(z)
    n = np.where(up, 2.0 - 0.18 * head, 2.0 + 0.10 * head)
    x = np.sign(cs) * np.abs(cs) ** (2 / n) * WIDE(z) * b
    y = np.sign(sn) * np.abs(sn) ** (2 / n)
    y = mid + np.where(up, y * (TOP(z) - mid), y * (mid - LOW(z))) * b**0.8
    x = x * np.where(up, 1.0, 1 - 0.07 * head)
    # the ridge of the brow runs forward from over the eye into the beak
    for side in (1, -1):
        d = ((z - EYE[0]) / 1.25) ** 2 + ((y - EYE[1]) / 0.85) ** 2
        x = x + side * 0.20 * np.exp(-d) * (np.sign(x) == side)
        r = ((y - EYE[1] - 0.62 + 0.16 * (z - EYE[0])) / 0.30) ** 2 + ((z - EYE[0] + 0.5) / 1.7) ** 2
        x = x + side * 0.16 * np.exp(-r) * (np.sign(x) == side)
    return np.stack([x, y, z], -1)


def way_back(whale, bird, reach):
    """the colour that leads from the bird to the whale; the kit takes the square root of it"""
    d = np.clip((whale - bird) / reach * 0.5 + 0.5, 0, 1)
    return d * d


# ---------------------------------------------------------------- skin

def body(m):
    s = np.linspace(0, 1, 68)
    zw = W.NOSE + (W.STOCK - W.NOSE) * (0.32 * s * s + 0.68 * s)
    zw = np.insert(zw, 1, [W.NOSE + 0.05, W.NOSE + 0.14, W.NOSE + 0.28])
    zw[0] += 0.004
    over, under = np.linspace(0, 1, 23), np.linspace(1, 2, 25)
    uv, jaw, look, dark, forms = [], [], [], [], [[], []]
    for z0 in zw:
        d0 = 1.25 * ease(W.CORNER, W.CORNER - 2.5, z0)
        for form, sect, z, wide, d in ((0, W.section, z0, W.WIDE(z0) * W.blunt(z0), d0), (1, section, float(ALONG(z0)), WIDE(ALONG(z0)), d0 * 0.55)):
            U, L = sect(z, over), sect(z, under)
            gap = (0.035 if form == 0 else 0.022) * min(1, d)
            k = max(0.0, 1 - d / max(wide, 1e-3))
            inner = lambda q, dy: V(q[0] * k, q[1] + dy * min(1, d), q[2] + (d * 0.5 if z0 < W.NOSE + 1.5 else 0))
            U[:, 1] += gap * np.abs(np.cos(over * np.pi)) ** 8
            L[:, 1] -= gap * np.abs(np.cos(under * np.pi)) ** 8
            forms[form].append([inner(U[0], 0.2), *U, inner(U[-1], 0.2), inner(L[0], -0.2), *L, inner(L[-1], -0.2), inner(U[0], 0.2)])
        uv.append([[z0, v] for v in (0, *over, 1, 1, *under, 2, 2)])
        w = ease(W.CORNER + 0.6, W.CORNER - 3.4, z0)
        jaw.append([0] * (len(over) + 2) + [w] * (len(under) + 2) + [0])
        look.append([W.INSIDE] + [W.SKIN] * len(over) + [W.INSIDE, W.INSIDE] + [W.SKIN] * len(under) + [W.INSIDE, W.INSIDE])
        dark.append([0.25] + [1] * len(over) + [0.25, 0.2] + [1] * len(under) + [0.2, 0.25])
    old, new = np.array(forms[0]), np.array(forms[1])
    p = Part(new, np.zeros_like(new), np.array(uv), _grid(new.shape[1], len(zw), True))
    e = p.pos[p.idx]
    p.idx = p.idx[np.linalg.norm(np.cross(e[:, 1] - e[:, 0], e[:, 2] - e[:, 0]), axis=1) > 1e-9]
    smooth_normals(p, 1e-4)
    m.add(p, "peng", way_back(old, new, REACH).reshape(-1, 3), wear=W.paleness(old, None).ravel(), glow=np.array(look).ravel(), sway=np.array(jaw).ravel(), phase=0.0, shade=np.array(dark).ravel())


def eyes(m):
    """the same calm eye, a little nearer the front of the face"""
    for side in (1, -1):
        def spot(sect, at, tilt):
            z, y = at
            g = sect(np.full(2000, z), np.linspace(0, 1, 2000))
            x = np.interp(y, g[:1000, 1], g[:1000, 0])
            n = norm(V(side * 0.93, tilt, -0.34))
            return V(side * x, y, z) - n * 0.10, n
        old, new = spot(W.section, W.EYE_AT, 0.10), spot(section, EYE, 0.10)
        def put(part, **how):
            a, b = part.clone().aim(old[1]).at(old[0]), part.clone().scale(EYE_SIZE).aim(new[1]).at(new[0])
            m.add(b, "peng", way_back(a.pos, b.pos, REACH), **how)
        ball = sphere(0.33, 20, 12)
        ball.rot_x(np.pi / 2)
        ball.uv = ball.pos[:, :2] / 0.33 * 0.5 + 0.5
        put(ball, glow=W.EYE, shade=1.0)
        f = Part()
        for lift, thick, top in ((0.235, 0.105, 1), (0.215, 0.09, -1), (0.44, 0.06, 1), (0.36, 0.05, -1)):
            q = np.linspace(-1, 1, 13)
            wide = 0.50 if lift < 0.3 else 0.62
            path = np.stack([q * wide, top * lift * (1 - q * q) ** 0.8, 0.255 - 0.30 * q * q - (0.05 if lift > 0.3 else 0)], 1)
            f.merge(tube(path, lambda k: thick * (0.35 + 0.65 * np.sin(np.pi * np.clip(k, 0.02, 0.98)) ** 0.6), 6, oval=(1, 1.2)))
        f.uv = np.stack([f.pos[:, 2] - 12, np.full(f.count, 0.02)], 1)
        put(f, wear=0.12, glow=W.SKIN, shade=0.8)
        m.mark("eye_r" if side > 0 else "eye_l", new[0] + new[1] * 0.4, yaw=float(np.arctan2(-new[1][0], -new[1][2])))


def flukes(m):
    """the whale's tail, which draws in to become the root of the fan"""
    t = Model("t")
    old = W.flukes(t)
    _, _, aux, _ = t.bins["whale"][0]
    nu, nv = 65, 13
    keep = np.zeros((2, nv, nu), bool)
    iu, iv = np.arange(0, nu, 2), np.arange(0, nv, 2)
    keep[np.ix_([0, 1], iv, iu)] = True
    keep = keep.ravel()
    q = old.pos[keep]
    x, y, z = q.T
    new = np.stack([x * (1.15 / 7.9), 1.12 + (y - 0.62) * 0.35, 9.6 + (z - 16.6) * 0.62], 1)
    a, b = _grid(len(iu), len(iv), True), _grid(len(iu), len(iv), False) + len(iu) * len(iv)
    p = Part(new, np.zeros_like(new), old.uv[keep], np.vstack([a, b]))
    smooth_normals(p, 1e-4)
    m.add(p, "peng", way_back(q, new, REACH), wear=aux[keep, 0], glow=W.SKIN)


def arm(s):
    """the middle line of the spread wing's bones, seen from the shoulder"""
    s = np.asarray(s, float)
    k = [0, *BEND, 1]
    return np.stack([np.interp(s, k, JOINTS[:, i]) for i in range(3)], -1)


def front(s):
    """how far the leading edge runs before the bones"""
    s = np.asarray(s, float)
    edge = np.interp(s, [0, 0.3, 0.66, 0.85, 1], [-3.0, -3.3, -3.05, -1.9, 0.35])
    return edge - arm(s)[..., 2] - 0.25 * np.sin(np.clip((s - 0.5) / 0.32, 0, 1) * np.pi)


def fat(s):
    return 0.78 * (1 - np.asarray(s, float)) ** 1.1 + 0.10


def fins(m, side):
    """the whale's fin, drawn out into the arm of the wing: the knuckles are still along its front"""
    ns, nc = 40, 14
    s = np.linspace(0, 1, ns) ** 0.93
    t = np.linspace(0, TAU, nc + 1)
    old, new = [], []
    for q in s:
        c, sn = np.cos(t), np.sin(t)
        cx = -0.5 * c
        lead = 0.13 * np.abs(np.sin(q * 33)) ** 0.7 * ease(0.12, 0.3, q) * ease(1.0, 0.85, q)
        nib = np.exp(-((cx + 0.5) / 0.12) ** 2)
        chord = 3.5 * (1 - 0.30 * q) * np.sqrt(max(1 - (max(q - 0.72, 0) / 0.285) ** 2, 0.0)) * (0.80 + 0.2 * np.exp(-((q - 0.22) / 0.2) ** 2))
        prof = sn * (1 - 0.42 * (cx * 2)) * 0.62
        w = cx * chord - lead * nib
        at = V(q * 13.2 * 0.93, -q * 2.2 - 1.5 * q * q, 1.4 * q + 4.4 * q * q) + W.FIN - V(0.9, 0, 0)
        tw = 0.30 * (1 - q)
        old.append(np.stack([np.full_like(w, at[0]), at[1] + prof * chord * (0.17 - 0.09 * q) - w * np.sin(tw) * 0.4, at[2] + w], 1))
        f, r = float(front(q)), 1.6 - 1.0 * q
        z = f + (cx + 0.5) * (r - f) - lead * 1.7 * nib
        b = arm(q) + SHOULDER
        end = np.sqrt(max(1 - max((q - 0.9) / 0.1, 0) ** 2, 0.0))
        lift = sn * (1 - 0.55 * (cx * 2)) * 0.62 * float(fat(q)) * end
        new.append(np.stack([np.full_like(z, b[0] - 1.6 * (1 - q) ** 6), b[1] + lift, b[2] + z * (0.2 + 0.8 * end)], 1))
    old, new = np.array(old), np.array(new)
    p = Part(new, np.zeros_like(new), np.stack(np.broadcast_arrays((s * 13.2)[:, None], (t / TAU * 2)[None]), -1), _grid(nc + 1, ns))
    smooth_normals(p, 1e-4)
    pale = np.array([fbm(q[0] * 0.55 + side * 9, q[2] * 0.7, 4, 8) for q in old.reshape(-1, 3)]) * 0.75
    along = np.repeat(s, nc + 1)
    pale = np.clip(np.clip(-p.nrm[:, 1] * 1.3 + 0.35, 0, 1) * 0.95 + pale + 0.12 * along, 0, 1)
    back = way_back(old, new, REACH_FIN).reshape(-1, 3)
    if side < 0:                                                 # the way back is mirrored with the rest of it in the shader
        p.scale(-1, 1, 1)
        p.uv[:, 1] += 5
    m.add(p, "peng", back, wear=pale, glow=W.SKIN, sway=along, phase=1.0)


# ---------------------------------------------------------------- feathers

SLATE, DEEP, MIST, PAPER, CREAM = map(hexcol, (0x33485A, 0x1C2B38, 0x7F939E, 0xD6D6CC, 0xBEB9A8))


def towards(s):
    """the way a flight feather points: radians from outwards (0) to backwards (a quarter turn)"""
    s = np.asarray(s, float)
    out = np.clip((s - BEND[1]) / (1 - BEND[1]), 0, 1)
    return np.radians(100 - 17 * np.clip(s / BEND[1], 0, 1) - 66 * out**1.15)


def feather(length, width, nu, nv, tip=0.5, slot=0.0, droop=0.0, camber=0.10, hook=0.0):
    """one feather along +x from its quill, front vane towards -z, seen from above. tip: how round, slot: how much its outer half narrows"""
    u = 1 - (1 - np.linspace(0, 1, nu)) ** 1.55
    v = np.linspace(-1, 1, nv)
    U, Q = np.meshgrid(u, v, indexing="ij")
    w = width * 0.5 * (0.30 + 0.70 * ease(0, 0.22, U)) * np.sqrt(np.maximum(1 - np.clip((U - 1 + tip) / tip, 0, 1) ** 2.2, 0)) * (1 - slot * ease(0.38, 0.62, U))
    off = np.where(Q < 0, 0.72, 1.28 - 0.25 * slot)               # the front vane is the narrow one
    x = U * length - 0.10 * width * np.abs(Q) * ease(0.6, 1, U)
    z = Q * w * off + hook * length * U**2
    y = -droop * length * U**2 - camber * width * np.abs(Q) ** 1.5
    p = Part(np.stack([x, y, z], -1), None, np.stack([U * length, Q], -1), _grid(nv, nu))
    smooth_normals(p, 1e-6)
    if p.nrm[:, 1].sum() < 0:
        p.flip()
        p.nrm = -p.nrm
    return p, U.ravel(), Q.ravel()


def paint(u, q, base, tip, amount, edge=0.35):
    """a printer's gradation along the feather, lighter towards its edges"""
    k = np.clip(ease(0.35, 1.02, u) * amount + edge * ease(0.55, 1.0, np.abs(q)) * (0.3 + 0.7 * u), 0, 1)[:, None]
    return base + (tip - base) * k


def lay(m, p, u, q, at, turn, tilt=0.0, roll=0.0, side=1, **how):
    """a feather with its quill at a place, pointing turn radians back from outwards, tilted down, rolled over its neighbour"""
    p = p.clone()
    p.turn(np.array([[1, 0, 0], [0, np.cos(roll), -np.sin(roll)], [0, np.sin(roll), np.cos(roll)]]))
    p.rot_z(-tilt)
    p.rot_y(-turn).at(at)
    if side < 0:
        p.scale(-1, 1, 1)
    m.add(p, "peng_feather", **how)


def wing(m, side):
    g = np.random.default_rng(5)                                 # both wings alike
    # flight feathers: three at the elbow, sixteen along the arm, ten on the hand
    S = np.concatenate([np.linspace(0.03, 0.62, 17), np.linspace(0.665, 0.995, 10)])
    out = np.clip((S - BEND[1]) / (1 - BEND[1]), 0, 1)
    L = np.where(S < 0.63, 9.8 + 0.7 * np.sin(np.clip(S / 0.62, 0, 1) * np.pi), 10.0 + 2.9 * np.sin(np.minimum(out / 0.72, 1) * np.pi / 2) - 2.6 * ease(0.72, 1.0, out))
    for i, (s, l, o) in enumerate(zip(S, L, out)):
        hand = s > 0.63
        p, u, q = feather(l * g.uniform(0.985, 1.015), (1.85 if not hand else 1.85 - 0.25 * o), 13, 5, tip=0.30 if not hand else 0.42, slot=0.42 * ease(0.15, 0.6, o), droop=0.030, camber=0.07, hook=0.03 + 0.03 * o)
        c = paint(u, q, DEEP * 0.95 if hand else SLATE * 0.85, MIST if hand else PAPER * 0.6, 0.85 if hand else 0.55, 0.22)
        shade = 0.45 + 0.55 * ease(0.18, 0.62, u)
        lay(m, p, u, q, arm(s) + SHOULDER + V(0, -0.02 - 0.012 * (i % 2), 0.2), towards(s), 0.0, 0.06, side, color=c, wear=s, glow=WING, sway=u, phase=(i * 0.37) % 1, shade=shade)
    # what covers them, row over row, shorter each time; the last rows lie on the front of the arm
    rows = [(27, 0.46, 1.95, 0.10, 0.10), (27, 0.31, 1.75, 0.34, 0.22), (30, 0.215, 1.5, 0.55, 0.30), (32, 0.16, 1.35, 0.74, 0.30)]
    for r, (count, part, width, fore, over) in enumerate(rows):
        for i in range(count):
            s = 0.01 + 0.975 * (i + 0.5 * (r % 2)) / count
            l = float(np.interp(s, S, L)) * part * g.uniform(0.94, 1.06) * (1 - 0.18 * ease(0.8, 1, s))
            f, hang = float(front(s)), 1.6 - s
            z = hang + (f - hang) * fore
            hull = lambda k: 0.62 * float(fat(s)) * np.sqrt(max(1 - (2 * k - 1) ** 2, 0)) * (1 + 0.55 * (2 * k - 1)) if k > 0 else 0.0
            y = hull(fore) + 0.06
            end = hull((hang - z - l * 0.8) / (hang - f)) + over * (0.5 + 0.5 * float(fat(s)))
            p, u, q = feather(l, width * (1 - 0.30 * s), 8, 5, tip=0.45, droop=0.02, camber=0.10)
            tone = g.uniform(0.88, 1.14)
            c = paint(u, q, (SLATE if r else DEEP * 1.25) * tone, MIST * (1.25 if r == 1 else 0.95), 0.75 - 0.12 * r, 0.40)
            lay(m, p, u, q, arm(s) + SHOULDER + V(0, y, z), towards(s) * (1 - 0.06 * r) + 0.05 * r, float(np.arctan2(y - end, l * 0.8)), 0.09, side, color=c, wear=s, glow=WING, sway=u * part, phase=(i * 0.61 + r * 0.17) % 1, shade=0.42 + 0.58 * ease(0.05, 0.5, u))
    # underneath, paler
    for r, (count, part, width, fore, high) in enumerate([(24, 0.46, 1.9, 0.0, 0.35), (24, 0.29, 1.9, -0.40, 0.75)]):
        for i in range(count):
            s = 0.02 + 0.96 * (i + 0.5 * (r % 2)) / count
            l = float(np.interp(s, S, L)) * part * g.uniform(0.95, 1.05) * (1 - 0.2 * ease(0.8, 1, s))
            y = -float(fat(s)) * 0.55 * high - 0.06
            p, u, q = feather(l, width * (1 - 0.3 * s), 7, 3, tip=0.5, droop=-0.01, camber=-0.08)
            c = paint(u, q, MIST * (1.0 if r else 0.75), PAPER * 0.9, 0.6, 0.4)
            up = -float(np.arctan2(max(-y - 0.06, 0.02), l))
            lay(m, p, u, q, arm(s) + SHOULDER + V(0, y, 0.25 + (float(front(s)) - 0.25) * -fore), towards(s), up, 0.0, side, color=c, wear=s, glow=WING, sway=u * part, phase=(i * 0.61 + r * 0.31) % 1, shade=0.45 + 0.55 * ease(0.05, 0.5, u))


SPREAD = np.radians(52)


def tail(m):
    """a fan with a notch in the middle, as the flukes had"""
    g = np.random.default_rng(8)
    def fan(count, length, width, y, back, layer):
        for i in range(count):
            k = (i + 0.5) / count * 2 - 1
            a = k * SPREAD
            l = length(abs(k)) * g.uniform(0.985, 1.015)
            p, u, q = feather(l, width, 13 if layer == 0 else 8, 5, tip=0.32 if layer == 0 else 0.45, droop=0.02 * (1 if layer >= 0 else -1), camber=0.07 * (1 if layer >= 0 else -1), hook=0.10 * k if layer == 0 else 0.0)
            if k < 0:
                q = -q
            c = {0: lambda: paint(u, q, DEEP, PAPER * 0.75, 0.62, 0.2), 1: lambda: paint(u, q, SLATE, MIST, 0.7, 0.4), 2: lambda: paint(u, q, SLATE * 1.1, MIST * 1.2, 0.5, 0.4),
                 -1: lambda: paint(u, q, MIST * 0.8, PAPER, 0.6, 0.4)}[layer]()
            at = FAN + V(np.sin(a) * back, y - 0.35 * abs(k) - 0.012 * (i % 2) * (layer == 0), np.cos(a) * back)
            lay(m, p, u, q, at, np.pi / 2 - a, {0: 0.0, 1: 0.05, 2: 0.10, -1: -0.05}[layer], -0.05 * np.sign(k), 1, color=c, wear=k * 0.5 + 0.5, glow=TAIL, sway=u, phase=(i * 0.37 + 0.2 * layer) % 1, shade=0.45 + 0.55 * ease(0.1, 0.55, u))
    fan(14, lambda k: 10.0 + 3.4 * k**1.6 - 0.8 * ease(0.86, 1.0, k), 2.2, 0.0, 1.2, 0)
    fan(12, lambda k: 5.8 + 1.2 * k, 2.0, 0.28, 0.7, 1)
    fan(10, lambda k: 3.6 + 0.4 * k, 1.8, 0.62, -0.2, 2)
    fan(10, lambda k: 6.0 + 0.9 * k, 2.1, -0.30, 0.5, -1)


def back_feathers(m):
    """long feathers from the shoulders over the roots of the wings, and a few that trail from the nape"""
    g = np.random.default_rng(13)
    for side in (1, -1):
        for r in range(3):
            for i in range(9):
                z = -8.4 + i * 1.02 + 0.3 * r
                x = (0.93 - 0.115 * r) * float(W.WIDE(z))
                y = float(W.back(x, z)) + 0.10 + 0.05 * r
                l = (4.6 - 0.6 * r) * g.uniform(0.92, 1.08) * (0.72 + 0.28 * np.sin((i + 0.5) / 9 * np.pi))
                p, u, q = feather(l, 1.7, 8, 5, tip=0.42, droop=0.045, camber=0.10)
                c = paint(u, q, SLATE * g.uniform(0.85, 1.15), MIST * (1.2 if r % 2 else 0.9), 0.55, 0.42)
                lay(m, p, u, q, V(x, y, z), np.radians(74 + 4 * r), 0.10, -0.75 + 0.16 * r, side, color=c, wear=0.5 + 0.5 * side, glow=BACK, sway=u * 0.6, phase=(i * 0.37 + r * 0.2) % 1, shade=0.45 + 0.55 * ease(0.1, 0.5, u))
        for i in range(5):
            z, a = -14.6 + 0.30 * i, 0.44 - 0.055 * i
            at = section(z, a if side > 0 else 1 - a)
            p, u, q = feather(5.6 - 0.75 * i, 0.62, 10, 3, tip=0.85, droop=-0.035, camber=0.12)
            lay(m, p, u, q, V(abs(at[0]), at[1] - 0.06, at[2]), np.radians(86 - 1.5 * i), -0.05 - 0.03 * i, -0.4 - 0.12 * i, side, color=paint(u, q, DEEP * 1.2, MIST * 1.3, 0.9, 0.3), wear=0.5 + 0.5 * side, glow=CREST, sway=u, phase=(i * 0.31 + 0.1) % 1, shade=0.6 + 0.4 * u)


def island(m):
    """the one the whale carries, stone for stone, with simpler stones"""
    fine, rounder = W.icosphere, lambda level=2: icosphere(min(level, 2))
    W.icosphere = rounder
    t = Model("whale")
    b, _, jaw, skin = W.body(t)
    tail_ = W.flukes(t)
    f = [W.fin(t, 1), W.fin(t, -1)]
    W.knobs(t)
    W.barnacles(t, b, jaw, skin, f, tail_)                       # both use up the same dice the whale does
    W.island(t)
    W.icosphere = fine
    m.bins["whale_isle"] = t.bins["whale_isle"][:-1]             # but for the smallest flowers
    m.marks["lantern"] = t.marks["lantern"]


# ---------------------------------------------------------------- how it moves: the same sums as in shaders/peng.gdshaderinc

def arc2(x, a, k1, x1, k2):
    """a line that starts at an angle and bends evenly, then differently after x1: where it is after x metres, and its angle"""
    def run(l, a, k):
        k = np.where(np.abs(k) < 1e-4, 1e-4, k)
        return (np.sin(a + k * l) - np.sin(a)) / k, (np.cos(a) - np.cos(a + k * l)) / k, a + k * l
    q = np.clip(x, 0, x1)
    X, Y, A = run(q, a, k1)
    X2, Y2, B = run(np.maximum(x - x1, 0), A, k2)
    back = np.minimum(x, 0)
    return X + X2 + back * np.cos(a), Y + Y2 + back * np.sin(a), B


REST = dict(turn=(0.0, 0.0, 0.0), fold=0.0, up=(0.10, 0.004, -0.018), twist=(0.0, 0.0), load=0.0, spread=1.0, tail=0.0, neck=(0.0, 0.0), nod=0.0)
POSES = dict(
    rest={},
    fly=dict(up=(0.16, -0.004, -0.030), load=0.05, spread=0.8),
    rise=dict(up=(0.62, 0.004, -0.05), twist=(-0.05, -0.1), load=-0.05, spread=0.75),
    beat=dict(up=(-0.42, 0.010, 0.022), twist=(0.05, 0.12), load=0.12, spread=0.9, tail=-0.1),
    fold=dict(turn=(1.35, -0.95, 1.15), fold=1.0, up=(-0.95, -0.12, -0.1), spread=0.25, neck=(1.3, 0.0), nod=0.92),
)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def rig(pos, nrm, kind, look, s, along, state):
    c = {**REST, **state}
    p, n = pos.copy(), nrm.copy()
    if kind == "wing":
        side = np.sign(p[:, 0])
        q = p * np.stack([side, side**2, side**2], 1) - SHOULDER
        n[:, 0] *= side
        root = arm(s)
        d = q - root
        k1, k2 = smooth(BEND[0] - 0.07, BEND[0] + 0.07, s), smooth(BEND[1] - 0.05, BEND[1] + 0.05, s)
        t = c["turn"]
        a = t[0] + (t[1] - t[0]) * k1 + (t[2] - t[1]) * k2
        a = a + (np.radians(94) - 0.10 * s - towards(s) - a) * c["fold"] * (look >= 0)
        def spin(v, a):
            return np.stack([v[..., 0] * np.cos(a) - v[..., 2] * np.sin(a), v[..., 1], v[..., 0] * np.sin(a) + v[..., 2] * np.cos(a)], -1)
        J = [np.zeros(3)]
        for i in range(3):
            J.append(J[-1] + spin(JOINTS[i + 1] - JOINTS[i], t[i]))
        J = np.array(J)
        k = [0, *BEND, 1]
        at = np.stack([np.interp(s, k, J[:, i]) for i in range(3)], -1)
        q = at + spin(d, a)
        n = spin(n, a)
        q[:, 1] += c["load"] * along**2 * 8 + c["fold"] * (0.55 - 0.9 * s) * (look >= 0)
        tw = c["twist"][0] + c["twist"][1] * s
        y, z = q[:, 1].copy(), q[:, 2] + 1.0
        q[:, 1], q[:, 2] = y * np.cos(tw) - z * np.sin(tw), y * np.sin(tw) + z * np.cos(tw) - 1.0
        ny = n[:, 1].copy()
        n[:, 1], n[:, 2] = ny * np.cos(tw) - n[:, 2] * np.sin(tw), ny * np.sin(tw) + n[:, 2] * np.cos(tw)
        X, Y, A = arc2(q[:, 0], c["up"][0], c["up"][1], 11.0, c["up"][2])
        h = q[:, 1]
        q[:, 0], q[:, 1] = X - np.sin(A) * h, Y + np.cos(A) * h
        nx = n[:, 0].copy()
        n[:, 0], n[:, 1] = nx * np.cos(A) - n[:, 1] * np.sin(A), nx * np.sin(A) + n[:, 1] * np.cos(A)
        p = q + SHOULDER + V(1.1, 0.4, 0) * c["fold"]
        p[:, 0] *= side
        n[:, 0] *= side
        return p, n
    if kind == "tail":
        a = -(s * 2 - 1) * SPREAD * (1 - c["spread"])
        q = p - FAN
        q[:, 0], q[:, 2] = q[:, 0] * np.cos(a) + q[:, 2] * np.sin(a), -q[:, 0] * np.sin(a) + q[:, 2] * np.cos(a)
        X, Y, A = arc2(q[:, 2], c["tail"], 0.0, 4.0, 0.01)
        q[:, 1], q[:, 2] = Y + np.cos(A) * q[:, 1], X - np.sin(A) * q[:, 1]
        return q + FAN, n
    l = LEVEL - p[:, 2]
    f = l > 0
    up = c["neck"][0]
    X, Y, A = arc2(l, 0.0, up / NECK, NECK, -c["nod"] * up / 2.6)
    A2 = np.where(l > NECK + 2.6, up * (1 - c["nod"]), A)
    X0, Y0, _ = arc2(np.minimum(l, NECK + 2.6), 0.0, up / NECK, NECK, -c["nod"] * up / 2.6)
    more = np.maximum(l - NECK - 2.6, 0)
    X, Y = X0 + more * np.cos(A2), Y0 + more * np.sin(A2)
    h = p[:, 1] - 0.8
    q = np.stack([p[:, 0], 0.8 + Y + np.cos(A2) * h, LEVEL - (X - np.sin(A2) * h)], 1)
    return np.where(f[:, None], q, p), n


def posed(name):
    """the bird as it will look in a pose, for tools/dev.sh view"""
    m, out = peng(False), Model("peng_look_" + name)
    for kind, bins in m.bins.items():
        for p, col, aux, shade in bins:
            p = p.clone()
            look = np.floor(aux[:, 1] * 4 + 0.5) / 4
            if kind == "whale_isle":
                out.add(p, "leaf", col, shade=shade)
                continue
            if kind == "peng":
                on = "wing" if aux[0, 3] > 0.5 else "body"
                col = SLATE * 0.8 + (PAPER * 0.8 - SLATE * 0.8) * ease(0.4, 0.62, aux[:, :1])
                s, along, who = aux[:, 2], np.zeros(p.count), np.full(p.count, -1.0)
            else:
                on = {WING: "wing", TAIL: "tail"}.get(look[0], "body")
                s, along, who = aux[:, 0], aux[:, 2], look
            p.pos, p.nrm = rig(p.pos, p.nrm, on, who, s, along, POSES[name])
            out.add(p, "stone", col, shade=shade)
    out.save(ao=False, lods=False)


def peng(whole=True):
    m = Model("peng")
    body(m)
    eyes(m)
    flukes(m)
    for side in (1, -1):
        fins(m, side)
        wing(m, side)
    tail(m)
    back_feathers(m)
    island(m)
    m.mark("seat", (0, float(W.back(0, -8.6)) + 0.02, -8.6))
    for a, b in ((-10.5, 11.0), (-21.0, -10.5)):
        z = np.linspace(a, b, 6)
        m.solid_hull(np.concatenate([section(z, q) for q in np.linspace(0, 2, 13)[:-1]]))
    if whole:
        z = np.linspace(-23, 23, 24)                             # for the foam around it as it lies: only what is in the water
        wet = ease(-11.5, -9.5, z) * ease(13.0, 10.5, z)
        print("const HULL: Array[Vector4] = [" + ", ".join(f"Vector4({WIDE(q) * k:.2f}, {TOP(q):.2f}, {LOW(q):.2f}, {MOUTH(q):.2f})" for q, k in zip(z, wet)) + "]")
        for k, ps in m.bins.items():
            print(k, sum(len(p.idx) for p, *_ in ps))
        m.save(rays=48, far=2.0, floor=None)
    return m


if __name__ == "__main__":
    if sys.argv[1:2] == ["look"]:
        for name in sys.argv[2:]:
            posed(name)
    else:
        peng()
