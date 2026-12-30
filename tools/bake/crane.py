"""The red-crowned crane, warden of the second world: 26 metres from wing tip to wing tip, 13 m tall when she stands.

    python3 crane.py && tools/dev.sh pack crane

She is made in flight: wings open along x, neck straight along -z, legs trailing along +z, the middle of the body at the origin.
creatures/crane.gd moves 28 bones, shaders/crane.gdshaderinc hangs the vertices on them and folds every feather by itself.
What the four spare numbers of a vertex mean here:

    crane          wear: bone / 255   glow: how much of the next bone   sway: 0 white .. 1 black plumage
                   phase: look (plumage, bare skin of the crown, horn, eye) in quarters
    crane_feather  wear: place on the wing / 3 (0 shoulder, 1 elbow, 2 wrist, 3 end of the hand)   glow: metres before the bone
                   sway: kind / 255 (0 right wing, 1 left wing, 2 body, 3 tail; + 8 stiff quills, + 16 below)   phase: 0 root .. 1 tip

uv: metres along the body or the feather, and metres round the body or -1..1 across the feather."""
import numpy as np
from scipy.interpolate import PchipInterpolator

from kit import TAU, Model, Part, V, _grid, curve, hexcol, norm, smooth_normals, sphere, tube

PLUME, CROWN, HORN, EYE = 0.0, 0.25, 0.5, 0.75
QUILL, BELOW = 8, 16
# where the bones turn, the same numbers as in creatures/crane.gd
NECK, NECK_Y, LINK, LINKS = -2.2, 0.5, 5.9 / 11, 12
HEAD, JAW, LEG, WING, TAIL = 13, 14, 15, 21, 27
JAW_AT = V(0, 0.42, -8.86)
KNEE, HOCK, FOOT = V(0.62, -0.72, 0.7), V(0.62, -0.72, 3.6), V(0.62, -0.72, 7.2)
SHOULDER, ELBOW, WRIST, HAND = V(0.95, 0.75, -1.35), V(3.70, 0.80, -0.80), V(7.45, 0.85, -1.75), V(9.35, 0.85, -1.35)
SPAN = np.stack([SHOULDER, ELBOW, WRIST, HAND])

WHITE, BLACK = hexcol(0xE6E3DA), hexcol(0x24262B)
CRIMSON, BILL, LEGS, IRIS = hexcol(0xB02A22), hexcol(0x8E8A66), hexcol(0x2B2D30), hexcol(0x5A2E16)
rng = np.random.default_rng(9)


def line(*pairs):
    z, v = np.array(pairs, float).T
    f = PchipInterpolator(z, v)
    return lambda q: f(np.clip(q, z[0], z[-1]))


def ease(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# the body from the root of the bill to the root of the tail, by height of the back, of the breast, and half width
TOP = line((-9.30, 0.60), (-9.18, 0.74), (-9.0, 0.86), (-8.75, 0.95), (-8.45, 0.94), (-8.15, 0.86), (-7.8, 0.785), (-7.0, 0.755), (-6.0, 0.765), (-4.8, 0.83), (-3.8, 0.92),
           (-3.0, 0.99), (-2.2, 1.08), (-1.4, 1.20), (-0.4, 1.28), (0.8, 1.20), (2.0, 0.96), (2.9, 0.66), (3.5, 0.42))
LOW = line((-9.30, 0.42), (-9.18, 0.33), (-9.0, 0.26), (-8.75, 0.19), (-8.45, 0.17), (-8.15, 0.20), (-7.8, 0.235), (-7.0, 0.25), (-6.0, 0.22), (-4.8, 0.10), (-3.8, -0.12),
           (-3.0, -0.48), (-2.2, -0.98), (-1.4, -1.36), (-0.4, -1.52), (0.8, -1.38), (2.0, -0.82), (2.9, -0.12), (3.5, 0.22))
WIDE = line((-9.30, 0.08), (-9.18, 0.165), (-9.0, 0.245), (-8.75, 0.315), (-8.45, 0.325), (-8.15, 0.285), (-7.8, 0.255), (-7.0, 0.245), (-6.0, 0.265), (-4.8, 0.36), (-3.8, 0.50),
            (-3.0, 0.70), (-2.2, 0.98), (-1.4, 1.24), (-0.4, 1.40), (0.8, 1.30), (2.0, 0.92), (2.9, 0.48), (3.5, 0.20))


def skin(m, part, bone, weight, dark, look, color=WHITE, shade=1.0):
    """a piece of the body on its bones"""
    m.add(part, "crane", color, wear=np.asarray(bone) / 255.0, glow=weight, sway=dark, phase=look, shade=shade)


def spine_bone(z):
    """which link of the neck, and how much of the next"""
    c = 1 + (NECK - z) / LINK
    b = np.clip(np.floor(c), 1, LINKS)
    w = np.clip(c - b, 0, 1)
    end = b >= LINKS - 0.5
    w = np.where(end, 0, w)
    joint = NECK - LINK * (LINKS - 1)
    near = z < joint + 0.05
    b = np.where(near, LINKS, b)
    w = np.where(near, ease(joint + 0.05, joint - 0.34, z), w)
    body = z > NECK
    return np.where(body, 0, b), np.where(body, 0, w)


def body(m):
    z = np.concatenate([np.linspace(-9.30, -8.1, 30), np.linspace(-8.04, -3.0, 74), np.linspace(-2.9, 3.5, 44)])
    a = np.linspace(0, TAU, 37)
    Z, A = np.meshgrid(z, a, indexing="ij")
    hi, lo, w = TOP(Z), LOW(Z), WIDE(Z)
    mid = lo + (hi - lo) * 0.52
    c, s = np.cos(A), np.sin(A)
    fat = 1 + 0.06 * ease(-3, -1, Z)
    y = mid + np.where(s > 0, (hi - mid) * np.abs(s) ** (1 / fat), -(mid - lo) * np.abs(s) ** (1 / fat))
    x = w * np.sign(c) * np.abs(c) ** (1 / fat)
    # brows over the eyes, and hollows for them below
    head = np.exp(-(((Z + 8.80) / 0.20) ** 2) - ((y - 0.70) / 0.07) ** 2)
    x = x + np.sign(x) * 0.030 * head
    P = np.stack([x, y, Z], -1)
    length = NECK - Z
    round_ = (A / TAU - 0.25) * TAU * np.maximum(w, 0.2)
    p = Part(P, np.zeros_like(P), np.stack([Z + 10, round_], -1), _grid(len(a), len(z)))
    e = np.cross(p.pos[p.idx[:, 1]] - p.pos[p.idx[:, 0]], p.pos[p.idx[:, 2]] - p.pos[p.idx[:, 0]])
    if (e * (p.pos[p.idx[:, 0]] - [0, 0, 0])).sum(1).mean() < 0:
        p.flip()
    smooth_normals(p, 1e-4)
    # a white stripe runs from behind the eye down the nape; throat, cheeks and the front of the neck are black
    up = np.sin(A)
    nape = up - 0.10 + 0.85 * ease(-7.6, -5.2, Z) - 0.55 * ease(-8.45, -8.9, Z)
    dark = ease(-0.12, 0.12, -nape + 0.62 * ease(-6.3, -4.6, Z) * 0.6)
    dark = dark * ease(-4.15, -4.75, Z - 0.55 * up)
    dark = np.maximum(dark, ease(-8.72, -8.92, Z))
    crown = ease(0.70, 0.80, y + 0.03 * np.cos(c * 3)) * ease(-8.36, -8.44, Z) * ease(-9.22, -9.12, Z)
    look = np.where(crown > 0.5, CROWN, PLUME)
    col = np.where(crown[..., None] > 0.5, CRIMSON, WHITE)
    b, wt = spine_bone(Z)
    skin(m, p, b.ravel(), wt.ravel(), (dark * (crown <= 0.5)).ravel(), look.ravel(), col.reshape(-1, 3))
    # rump: closes the end
    return p


def bill(m):
    n = 15
    z = np.linspace(-9.10, -10.85, 26)
    k = (z[0] - z) / (z[0] - z[-1])
    for lower in (False, True):
        a = np.linspace(0, np.pi, n)
        rows, uv = [], []
        for zi, q in zip(z if not lower else z + 0.03 * k, k):
            w = 0.150 * (1 - q) ** 0.62 + 0.012 * (1 - q)
            h = (0.150 if not lower else 0.105) * (1 - q) ** 0.72 + 0.004
            y0 = 0.50 - 0.075 * q - 0.05 * q * q
            sg = -1 if lower else 1
            ring = np.stack([w * np.cos(a), y0 + sg * h * np.sin(a) ** 0.85, np.full(n, zi)], 1)
            rows.append(np.vstack([ring, ring[:1] * [1, 0, 1] + [0, y0, 0]]))
            uv.append(np.stack([np.full(n + 1, zi), np.append(a, TAU)], 1))
        P = np.array(rows)
        p = Part(P, np.zeros_like(P), np.array(uv), _grid(n + 1, len(z), lower))
        smooth_normals(p, 1e-4)
        col = BILL * (0.62 + 0.75 * np.repeat(k, n + 1))[:, None] * (0.8 if lower else 1.0)
        skin(m, p, JAW if lower else HEAD, 0.0, 0.0, HORN, col)
    for side in (1, -1):
        nostril = tube([(side * 0.082, 0.545, -9.42), (side * 0.070, 0.535, -9.58)], [0.012, 0.018], 6)
        skin(m, nostril, HEAD, 0, 0, HORN, BILL * 0.12)


def eyes(m):
    for side in (1, -1):
        c = V(side * 0.262, 0.625, -8.80)
        ball = sphere(0.096, 18, 12).turn(np.array([[0, 1, 0], [1, 0, 0], [0, 0, -1]]).T).scale(0.8, 1, 1).at(c)
        q = (ball.pos - c) / 0.096
        ball.uv = np.stack([q[:, 2], q[:, 1]], 1)
        skin(m, ball, HEAD, 0, 0, EYE, IRIS)


def shank(m):
    """one leg: feathered thigh, long scaled shank, three toes and a spur"""
    for side, bone in ((1, LEG), (-1, LEG + 3)):
        f = V(side, 1, 1)
        z = np.linspace(-0.55, 2.0, 18)
        r = line((-0.55, 0.05), (-0.35, 0.36), (0.1, 0.56), (0.7, 0.46), (1.4, 0.24), (2.0, 0.135))(z)
        thigh = tube([(KNEE + V(0, 0.04, q)) * f for q in z], r, 16, oval=(1.12, 0.86))
        skin(m, thigh, bone, 0, 0.0, PLUME, WHITE)
        parts = []
        upper = tube([(KNEE + V(0, 0, q)) * f for q in (1.4, 2.0, 2.4, 2.66, 2.82, 2.94)], [0.10, 0.105, 0.11, 0.135, 0.175, 0.13], 12)
        parts.append((upper, bone))
        lower = tube([(HOCK + V(0, 0, q)) * f for q in (-0.12, 0.0, 0.14, 0.34, 0.8, 1.8, 2.8, 3.25, 3.48, 3.62)],
                     [0.12, 0.180, 0.178, 0.128, 0.104, 0.098, 0.106, 0.125, 0.155, 0.12], 12)
        parts.append((lower, bone + 1))
        # toes lie along +z with the sole up, as they trail in flight
        for turn, long in ((-0.50, 1.35), (0.0, 1.70), (0.46, 1.45)):
            d = V(np.sin(turn), 0, np.cos(turn))
            t = np.linspace(0, 1, 13)
            pts = [(FOOT + V(0, 0.02, 0) + d * long * q + V(0, 0.055 * np.sin(q * np.pi), 0)) * f for q in t]
            rad = 0.092 * (1 - 0.55 * t) * (1 + 0.16 * np.cos(t * TAU * 3)) * np.where(t > 0.9, 0.55, 1)
            parts.append((tube(pts, rad, 8), bone + 2))
            claw = tube([(FOOT + d * long * 0.98 + V(0, 0.03, 0)) * f, (FOOT + d * (long + 0.12) + V(0, 0.05, 0)) * f, (FOOT + d * (long + 0.24) + V(0, 0.12, 0)) * f], [0.05, 0.035, 0.004], 6)
            parts.append((claw, bone + 2))
        parts.append((tube([(FOOT + V(0, -0.02, 0)) * f, (FOOT + V(0.02, 0.0, -0.22)) * f, (FOOT + V(0.03, 0.10, -0.42)) * f], [0.07, 0.05, 0.008], 7), bone + 2))
        for p, b in parts:
            smooth = p
            skin(m, smooth, b, 0, 0, HORN, LEGS)


# ---------------------------------------------------------------- wings


def quill(s):
    """a point of the line from shoulder to hand"""
    i = int(min(s, 2.9999))
    return SPAN[i] + (SPAN[i + 1] - SPAN[i]) * (s - i)


def lead(s):
    """how far the front edge of the wing lies before the bone"""
    return float(line((0, 0.42), (0.5, 0.62), (1.0, 0.76), (1.5, 0.46), (1.9, 0.24), (2.4, 0.17), (3.0, 0.08))(s))


def arm(m):
    """the fleshy front of the wing"""
    ss = np.concatenate([np.linspace(0.0, 0.86, 9), np.linspace(0.92, 1.08, 5), np.linspace(1.15, 1.88, 9), np.linspace(1.93, 2.07, 4), np.linspace(2.15, 3.0, 8)])
    a = np.linspace(0, TAU, 19)
    rows, bone, weight, uv = [], [], [], []
    for s in ss:
        o, l = quill(s), lead(s)
        back = 0.30 if s < 2 else 0.30 - 0.24 * (s - 2)
        thick = float(line((0, 0.33), (0.6, 0.27), (1, 0.21), (1.6, 0.17), (2, 0.155), (2.6, 0.09), (3, 0.03))(s))
        c = np.cos(a)
        cz = np.where(c < 0, c * (l + 0.10), c * back)
        cy = thick * np.sin(a) * (1 - 0.25 * c) + 0.05 * (c < 0) * c
        rows.append(np.stack([np.full_like(a, o[0]), o[1] + cy, o[2] + cz], 1))
        uv.append(np.stack([np.full_like(a, o[0]), a * 0.3], 1))
        i = min(int(s), 2)
        near = s - round(s)
        if round(s) in (1, 2) and abs(near) < 0.14:
            i, w = int(round(s)) - 1, float(ease(-0.14, 0.14, near))
        else:
            w = 0.0
        bone.append(np.full(len(a), i)); weight.append(np.full(len(a), w))
    P = np.array(rows)
    for side in (1, -1):
        p = Part(P * [side, 1, 1], np.zeros_like(P), np.array(uv), _grid(len(a), len(ss), side < 0))
        smooth_normals(p, 1e-4)
        skin(m, p, np.ravel(bone) + WING + (0 if side > 0 else 3), np.ravel(weight), 0.0, PLUME)


def blade(v, kind):
    """half width of a feather along its length, before and behind the shaft"""
    root = ease(-0.02, 0.10, v) * 0.72 + 0.28 * ease(0, 0.4, v)
    if kind == "finger":
        tip = np.sqrt(np.clip(1 - np.clip((v - 0.80) / 0.20, 0, 1) ** 2.2, 0, 1))
        notch = 1 - 0.46 * ease(0.40, 0.62, v)
        return root * tip * 0.72 * (1 - 0.34 * ease(0.30, 0.5, v)), root * tip * 1.15 * notch
    if kind == "plume":
        tip = np.clip(1 - np.clip((v - 0.35) / 0.65, 0, 1) ** 1.7, 0, 1) ** 0.8
        return root * tip, root * tip
    tip = np.sqrt(np.clip(1 - np.clip((v - 0.66) / 0.34, 0, 1) ** 2.4, 0, 1))
    return root * tip * 0.88, root * tip * 1.06


def feather(root, turn, long, wide, dip=0.0, sag=0.0, sweep=0.0, tilt=0.10, kind="broad", rows=9, cols=4, roll=0.0):
    """one feather as a thin sheet. turn: 0 points out along x, 90 degrees back along z. dip: how it slopes, sag: how it curves down,
    sweep: how it curves towards the body, tilt: front edge raised. Returns the part and the place along it of every vertex"""
    v = np.linspace(0, 1, rows + 1) ** 0.9
    f, b = blade(v, kind)
    q = np.linspace(-1, 1, cols + 1)
    an = turn + sweep * v
    step = np.diff(np.concatenate([[0], v])) * long
    d = np.stack([np.cos(an), np.zeros_like(an), np.sin(an)], 1)
    mid = np.cumsum(d * step[:, None], 0)
    mid[:, 1] += dip * v * long - sag * long * v * v
    e = np.stack([np.sin(an), np.zeros_like(an), -np.cos(an)], 1)           # towards the front edge
    h = np.where(q[None] > 0, f[:, None], b[:, None]) * q[None] * wide * 0.5
    P = mid[:, None] + e[:, None] * h[..., None]
    P[..., 1] += h * tilt * 2 + (0.02 - 0.10 * (h / max(wide, 0.01)) ** 2 * wide)
    if roll:
        P[..., 1] += h * roll
    slope = np.gradient(mid[:, 1]) / np.maximum(np.gradient(v * long), 1e-6)
    n = np.zeros_like(P) + [0, 1, 0]
    n -= d[:, None] * slope[:, None, None]
    n -= e[:, None] * ((tilt * 1.2 + roll) - 0.55 * q[None])[..., None] * 0.55
    uv = np.stack(np.broadcast_arrays(v[:, None] * long, q[None]), -1)
    p = Part(P + root, norm(n), uv, _grid(cols + 1, rows + 1))
    a = p.pos[p.idx]
    if np.cross(a[:, 1] - a[:, 0], a[:, 2] - a[:, 0])[:, 1].sum() < 0:
        p.flip()
    return p, np.repeat(v, cols + 1), np.tile(q, rows + 1)


def plume(m, made, s, before, kind, color, dim=0.5, cover=0.4, side=1):
    """hangs a feather in the model. dim: shade where its neighbours lie over it, cover: how much of its length they hide"""
    p, v, q = made
    p = p.clone()
    if side < 0:
        p.scale(-1, 1, 1)
    shade = dim + (1 - dim) * ease(cover * 0.35, cover * 1.25, v)
    shade = shade * (0.80 + 0.20 * ease(-1.0, 0.1, q))
    m.add(p, "crane_feather", color, wear=s / 3.0, glow=before, sway=(kind + (1 if side < 0 and kind % 8 == 0 else 0)) / 255.0, phase=v, shade=shade)


def wings(m):
    deg = np.pi / 180
    lay = []        # everything for the right wing, then mirrored

    def put(s, before, turn, long, wide, y, sort, color, dim=0.5, cover=0.4, **more):
        root = quill(s) + V(0, y, -before)
        jig = rng.normal(0, 1, 4)
        lay.append((feather(root, (turn + jig[0] * 1.0) * deg, long * (1 + jig[1] * 0.018), wide, **more), s, before, sort, np.asarray(color) * (1 + jig[2] * 0.03), dim, cover))

    # ten long fingers, white
    for k in range(10):
        u = k / 9
        s = 2.06 + 0.90 * u
        turn = 77 - 61 * u**1.12
        long = float(line((0, 3.35), (0.3, 3.85), (0.65, 4.35), (0.85, 4.35), (1, 3.85))(u))
        put(s, 0.0, turn, long, 0.74, -0.02 - 0.012 * k, QUILL, WHITE, cover=0.32, kind="finger" if k > 3 else "broad", dip=-0.01, sag=0.02, sweep=0.10, tilt=0.09, rows=15, cols=6)
    # the black arm feathers, and the long loose ones by the body
    for k in range(18):
        s = 1.985 - 0.97 * k / 17
        put(s, 0.0, 78 + 12 * k / 17, 3.25 + 0.12 * np.sin(k), 0.66, 0.0, QUILL, BLACK, cover=0.36, dip=-0.035, sag=0.035, sweep=0.05, tilt=0.10, rows=11)
    for k in range(10):
        u = k / 9
        s = 0.97 - 0.80 * u
        put(s, 0.0, 91 + 3 * u, 3.45 + 0.75 * np.sin(min(u * 1.4, 1) * np.pi * 0.8), 0.72, 0.03 + 0.006 * k, QUILL, BLACK, cover=0.34, kind="plume" if k > 2 else "broad", dip=-0.05, sag=0.07, sweep=0.08, tilt=0.10, rows=13)
    # coverts above: long ones over the quills, then shorter and shorter to the front edge
    for k in range(9):
        u = k / 8
        put(2.05 + 0.86 * u, 0.02, 72 - 52 * u, 1.55 - 0.35 * u, 0.50, 0.075, 0, WHITE, sag=0.05, rows=7)
    for k in range(25):
        s = 1.99 - 1.75 * k / 24
        put(s, 0.04, 79 + 12 * (k / 24), 1.45, 0.60, 0.085, 0, WHITE, sag=0.05, rows=7)
    for r, (long, wide, n, at, y) in enumerate(((1.0, 0.50, 27, 0.30, 0.125), (0.80, 0.42, 30, 0.58, 0.155), (0.62, 0.36, 32, 0.86, 0.150))):
        for k in range(n):
            s = 2.86 - 2.70 * (k + 0.5 * (r % 2)) / n
            t = 80 + 8 * (1 - s / 2) if s < 2 else 78 - 48 * (s - 2) / 0.9
            put(s, lead(s) * at, t, long * (1 if s < 2 else 0.8), wide, y * (1 if s < 2 else 0.6 - 0.25 * (s - 2)), 0, WHITE, sag=0.09, rows=5, tilt=0.06)
    # three at the thumb
    for k in range(3):
        put(2.03 + 0.04 * k, 0.16, 16 + 9 * k, 1.05 - 0.16 * k, 0.26, 0.07 - 0.02 * k, QUILL, WHITE, rows=6, tilt=0.05)
    # coverts below
    for k in range(9):
        u = k / 8
        put(2.05 + 0.86 * u, 0.02, 72 - 52 * u, 1.25 - 0.3 * u, 0.50, -0.10, BELOW, WHITE, sag=-0.02, rows=6, tilt=0.06)
    for r, (long, n, at, y) in enumerate(((1.35, 22, 0.0, -0.12), (0.9, 24, 0.45, -0.17))):
        for k in range(n):
            s = 1.98 - 1.75 * (k + 0.5 * r) / n
            put(s, lead(s) * at, 79 + 10 * (1 - s / 2), long, 0.58, y, BELOW, WHITE, sag=-0.03, rows=6, tilt=0.06)
    for made, s, before, kind, color, dim, cover in lay:
        for side in (1, -1):
            plume(m, made, s, before, kind, color, dim, cover, side)


def surface(z, a):
    """a point of the body: a = 0 at the right side, 90 degrees at the back"""
    hi, lo, w = TOP(z), LOW(z), WIDE(z)
    mid = lo + (hi - lo) * 0.52
    return V(np.cos(a) * w, mid + (hi - mid if np.sin(a) > 0 else mid - lo) * np.sin(a), z)


def cloak(m):
    """shoulder feathers that lie over the roots of the wings, flank feathers, and the tail"""
    deg = np.pi / 180
    for side in (1, -1):
        for r in range(7):
            for k in range(4):
                z = -2.0 + 0.42 * r + 0.10 * (k % 2)
                a = (66 - 13.0 * k - 2.0 * r) * deg
                at = surface(z, a)
                out = norm(at - V(0, 0, z)) * V(1, 1, 0)
                made = feather(V(0, 0, 0), (90 - 2.5 * k + rng.normal(0, 1.5)) * deg, 1.35 + 0.10 * r, 0.64, dip=0.01, sag=0.07, rows=6, tilt=0.03)
                made[0].rot_z(-np.arctan2(out[0], out[1]) * 0.85).at(at + out * (0.03 + 0.05 * k))
                plume(m, made, 0.0, 0.0, 2, WHITE, 0.62, 0.45, side)
    for k in range(12):
        u = (k - 5.5) / 5.5
        made = feather(V(u * 0.30, 0.42 + 0.05 * (1 - abs(u)), 2.95), (90 - u * 17) * deg, 2.15 - 0.28 * abs(u), 0.58, dip=-0.03, sag=0.05, tilt=0.05 * -np.sign(u), rows=9)
        plume(m, made, 0.0, 0.0, 3 + QUILL, WHITE, 0.6, 0.5)
    for r, (long, z) in enumerate(((1.35, 2.75), (1.2, 2.3), (1.1, 1.85))):
        for k in range(9):
            u = (k - 4) / 4
            a = (90 - u * 62) * deg
            made = feather(V(0, 0, 0), (90 - u * 9) * deg, long, 0.55, dip=-0.16 + 0.03 * r, sag=0.05, tilt=0.02, rows=6)
            made[0].rot_z(-u * 0.9).at(surface(z, a) + V(0, 0.03, 0))
            plume(m, made, 0.0, 0.0, 3 if r == 0 else 2, WHITE, 0.6, 0.45)
    for r, (long, z) in enumerate(((1.25, 2.6), (1.1, 2.1))):
        for k in range(8):
            u = (k - 3.5) / 3.5
            a = (-90 + u * 60) * deg
            made = feather(V(0, 0, 0), (90 - u * 8) * deg, long, 0.55, dip=0.30, sag=0.0, tilt=0.02, rows=6)
            made[0].rot_z(u * 0.8).at(surface(z, a) - V(0, 0.02, 0))
            plume(m, made, 0.0, 0.0, 3 + BELOW if r == 0 else 2 + BELOW, WHITE, 0.6, 0.45)


def make():
    m = Model("crane")
    body(m)
    bill(m)
    eyes(m)
    shank(m)
    arm(m)
    cloak(m)
    wings(m)
    m.mark("seat", (0, float(TOP(-1.30)), -1.30))
    return m


if __name__ == "__main__":
    make().save(far=0.7, rays=96, floor=None, lods=False)
