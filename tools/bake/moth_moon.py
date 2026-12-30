"""The moon moth, warden of the fourth world: wings 20 m across, a furred white body of 6 m, tails like two long sleeves.

    python3 moth_moon.py && tools/dev.sh pack moth_moon moth_moon_cocoon      and  art/moth_moon.png, the painted wings

Looks to -z, its middle is the origin; it stands on y -1.15. The wings lie flat here: shaders/moth_moon.gdshaderinc opens, bends and
crumples them. What the four spare numbers of a vertex mean:

    moth_moon        wear: from root to tip of a hair   sway: along the antenna or down the leg   phase: part (body head antenna leg eye) in fifths
    moth_moon_wing   wear: towards the edge where the gold lies   phase: 0 fore wing, 1 hind wing

uv of a wing: its place in art/moth_moon.png, 85 dots to the metre, the fore wing above, the hind wing below it."""
import os

import numpy as np
from PIL import Image
from scipy.interpolate import PchipInterpolator, splev, splprep
from scipy.ndimage import gaussian_filter

from kit import TAU, C, Model, Part, V, _grid, curve, hexcol, icosphere, lathe, norm, smooth_normals, tube
from noise import fbm

BODY, HEAD, ANTENNA, LEG, EYE = 0.0, 0.2, 0.4, 0.6, 0.8
GROUND = -1.15
NECK = V(0, -0.05, -2.0)
ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "art")
DOTS, WIDE, HIGH = 85.0, 1024, 2048
FORE_AT, HIND_AT = V(-0.7, -4.0), V(-0.7, -8.4)     # x, z of the wing that lies at u 0, v 0 of the picture
SNOW, SHADE = hexcol(0xEFF0EC), hexcol(0xB9C0CC)
STRAW = hexcol(0xCDB98A)
rng = np.random.default_rng(28)


def ease(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def line(*pairs):
    z, v = np.array(pairs, float).T
    f = PchipInterpolator(z, v)
    return lambda q: f(np.clip(q, z[0], z[-1]))


# ---------------------------------------------------------------- the body

THICK = line((-2.35, 0.36), (-2.05, 0.52), (-1.6, 0.86), (-1.0, 1.0), (-0.4, 0.92), (0.05, 0.74), (0.35, 0.70), (0.9, 0.80), (1.7, 0.76), (2.6, 0.56), (3.3, 0.32), (3.62, 0.05))
MID = line((-2.35, -0.02), (-1.0, 0.0), (0.2, -0.04), (1.6, -0.10), (3.62, -0.22))


def rings(z):
    """the joints of the hind body, shallow"""
    return 0.045 * ease(0.3, 0.8, z) * (np.cos((z - 0.35) * TAU / 0.47) - 1) * ease(3.6, 3.0, z)


def skin(z, a):
    r = THICK(z) * (1 + rings(z))
    return np.stack([np.cos(a) * r * 1.02, MID(z) + np.sin(a) * r * (0.95 - 0.06 * (np.sin(a) < 0)), z], -1)


def fur(m, at, out, along, size, part, tint=1.0, fat=1.0, lift=0.5):
    """soft tufts: a leaf of four corners that leaves the skin and lies down along the body"""
    n = len(at)
    out = norm(out)
    side = norm(np.cross(out, along) + rng.normal(0, 0.25, (n, 3)))
    lift = np.broadcast_to(lift, (n,))[:, None] * rng.uniform(0.6, 1.4, (n, 1))
    d = norm(along + out * lift + side * rng.normal(0, 0.22, (n, 1)))
    size = np.asarray(size)[:, None] if np.ndim(size) else size
    w = 0.105 * size * fat * rng.uniform(0.8, 1.25, (n, 1))
    mid = at + d * size * 0.42 + out * size * 0.07
    P = np.stack([at - out * 0.03, mid - side * w, at + norm(d - out * 0.18) * size, mid + side * w], 1)
    N = np.repeat(norm(out + d * 0.25 + rng.normal(0, 0.10, (n, 3)))[:, None], 4, 1)
    N[:, 1] = norm(N[:, 1] - side * 0.35)
    N[:, 3] = norm(N[:, 3] + side * 0.35)
    k = np.arange(n)[:, None] * 4
    idx = np.concatenate([k + [0, 1, 2], k + [0, 2, 3]])
    own = rng.uniform(0, 1, n)
    p = Part(P, N, np.stack([np.repeat(own, 4), np.tile([0, 0.45, 1, 0.45], n)], 1), idx)
    tip = np.tile([0.0, 0.5, 1.0, 0.5], n)
    base = np.asarray(tint(at) if callable(tint) else np.broadcast_to(SNOW, (n, 3)))
    c = np.repeat(base, 4, 0) * (np.repeat(rng.uniform(0.86, 1.06, n), 4) * (0.70 + 0.32 * tip))[:, None]
    m.add(p, "moth_moon", c, wear=tip, phase=part, shade=np.tile([0.45, 0.8, 1.0, 0.8], n))


def coat(at):
    """white, with a grey collar and a breath of gold over the joints of the hind body"""
    z = at[:, 2]
    band = np.clip(-rings(z) / 0.09, 0, 1) * ease(0.4, 1.0, z)
    collar = np.exp(-(((z + 2.02) / 0.16) ** 2)) * ease(-0.4, 0.3, at[:, 1])
    c = SNOW + (STRAW * 0.95 - SNOW) * (band * 0.55)[:, None]
    return c + (SHADE * 0.75 - c) * (collar * 0.8)[:, None]


def body(m):
    z, a = np.linspace(-2.34, 3.61, 44), np.linspace(0, TAU, 29)
    Z, A = np.meshgrid(z, a, indexing="ij")
    p = smooth_normals(Part(skin(Z, A), None, np.stack([Z, A], -1), _grid(29, 44, True)), 1e-4)
    if ((p.nrm * (p.pos - [0, 0, 0]) * [1, 1, 0]).sum()) < 0:
        p.nrm = -p.nrm
        p.flip()
    m.add(p, "moth_moon", SNOW * 0.72, phase=BODY, shade=0.7)
    # a coat for the whole of it, thick on the shoulders, cropped where somebody will sit
    n = 9400
    u = rng.uniform(0, 1, n * 2)
    z = np.where(rng.uniform(0, 1, n * 2) < 0.56, -2.3 + 2.6 * u, 0.2 + 3.4 * u)
    keep = rng.uniform(0, 1, n * 2) < 0.25 + 0.75 * THICK(z)
    z = z[keep][:n]
    a = rng.uniform(0, TAU, len(z))
    a = np.where((np.sin(a) < -0.5) & (rng.uniform(0, 1, len(z)) < 0.45), -a, a)
    at = skin(z, a)
    out = norm(np.stack([np.cos(a), np.sin(a), -0.25 * ease(0.5, -2.0, z)], -1))
    size = np.where(z < 0.2, 0.52, 0.34) * rng.uniform(0.75, 1.25, len(z)) * ease(3.75, 3.0, z) ** 0.5
    seat = np.exp(-((at[:, 0] / 0.42) ** 2 + ((z + 1.22) / 0.42) ** 2)) * (at[:, 1] > 0.3)
    size = size * (1 - 0.62 * seat)
    fur(m, at, out, V(0, -0.05, 1.0), size, BODY, coat, lift=0.45 + 0.35 * np.exp(-(((z + 1.9) / 0.4) ** 2)))
    # the brush at the end
    n = 260
    a = rng.uniform(0, TAU, n)
    at = V(0, MID(3.4), 3.35) + np.stack([np.cos(a) * 0.2, np.sin(a) * 0.17, rng.uniform(-0.1, 0.2, n)], -1)
    fur(m, at, np.stack([np.cos(a), np.sin(a), 0 * a], -1), V(0, 0, 1), 0.45 * rng.uniform(0.7, 1.2, n), BODY, coat, lift=0.25)


def head(m):
    at = V(0, -0.06, -2.62)
    ball = icosphere(3)
    ball.pos = ball.pos * [0.50, 0.46, 0.46] + at
    m.add(ball, "moth_moon", SNOW * 0.7, phase=HEAD, shade=0.75)
    n = 1500
    d = norm(rng.normal(size=(n, 3)) * [1, 1, 1])
    eye = np.minimum(np.linalg.norm(d - norm(V(0.80, 0.02, -0.42)), axis=1), np.linalg.norm(d - norm(V(-0.80, 0.02, -0.42)), axis=1))
    d = d[eye > 0.55]
    face = np.clip(-d[:, 2], 0, 1)
    fur(m, at + d * [0.50, 0.46, 0.46], d, norm(V(0, -0.55, 0.0) * face[:, None] + V(0, 0.25, 1.0) * (1.05 - face[:, None])), 0.30 * rng.uniform(0.7, 1.2, len(d)) * (1 - 0.35 * face), HEAD,
        lambda q: SNOW + (SHADE - SNOW) * (0.35 * face)[:, None], lift=0.55)
    for s in (1, -1):
        e = icosphere(3)
        axis = norm(V(0.80 * s, 0.04, -0.46))
        e.pos = e.pos * 0.30 + at + axis * 0.29
        e.uv = np.stack([(e.nrm @ norm(np.cross(axis, V(0, 1, 0)))) * 0.5 + 0.5, e.nrm[:, 1] * 0.5 + 0.5], 1)
        m.add(e, "moth_moon", V(0.03, 0.036, 0.06), phase=EYE)
    # two short palps under the face, like a folded letter
    for s in (1, -1):
        m.add(tube(curve([(0.13 * s, -0.36, -2.86), (0.16 * s, -0.42, -3.06), (0.12 * s, -0.33, -3.20)], 4), lambda t: 0.085 * (1 - 0.6 * t), 8), "moth_moon", SHADE * 0.9, phase=HEAD)


def antenna(m, s):
    """a feather: one stem, two rows of combs that grow shorter towards both ends"""
    path = curve([(0.17 * s, 0.30, -2.85), (0.42 * s, 0.78, -3.12), (0.95 * s, 1.28, -3.55), (1.62 * s, 1.52, -4.05), (2.25 * s, 1.42, -4.55)], 10)
    n = len(path)
    t = np.linspace(0, 1, n)
    stem = tube(path, lambda q: 0.045 * (1 - 0.75 * q), 6)
    near = np.argmin(np.linalg.norm(stem.pos[:, None] - path[None], axis=2), axis=1)
    m.add(stem, "moth_moon", STRAW * 0.62, sway=t[near], phase=ANTENNA)
    count = 44
    q = np.linspace(0.05, 0.985, count)
    at = np.stack([np.interp(q, t, path[:, k]) for k in range(3)], 1)
    go = norm(np.stack([np.gradient(np.interp(q, t, path[:, k])) for k in range(3)], 1))
    up = norm(V(-0.25 * s, 1, -0.15) - go * (go @ V(-0.25 * s, 1, -0.15))[:, None])
    across = norm(np.cross(go, up))
    for r in (1, -1):
        long = 0.66 * np.sin(np.pi * np.clip(q * 0.93 + 0.07, 0, 1)) ** 0.62 * rng.uniform(0.93, 1.07, count) + 0.04
        d = norm(across * r + go * 0.62 + up * 0.10)
        rows = []
        for k, (f, w) in enumerate([(0, 0.021), (0.35, 0.019), (0.72, 0.014), (1.0, 0.003)]):
            c = at + d * (long * f)[:, None] + go * (0.20 * long * f * f)[:, None] - up * (0.16 * long * f * f)[:, None]
            rows += [c - go * w, c + go * w]
        P = np.stack(rows, 1)
        k = np.arange(count)[:, None] * 8
        idx = np.concatenate([k + [i, i + 1, i + 3] for i in (0, 2, 4)] + [k + [i, i + 3, i + 2] for i in (0, 2, 4)])
        p = Part(P, np.repeat(up[:, None], 8, 1), np.tile(np.repeat([0, 0.35, 0.72, 1.0], 2)[:, None], (count, 2)), idx)
        f = np.tile(np.repeat([0, 0.35, 0.72, 1.0], 2), count)
        m.add(p, "moth_moon", STRAW * 0.72 + (hexcol(0xE6DCC0) - STRAW * 0.72) * f[:, None], wear=f, sway=np.repeat(q, 8), phase=ANTENNA)


def leg(m, s, z, knee, foot):
    path = curve([(0.42 * s, -0.62, z), (knee[0] * s, knee[1], knee[2]), ((knee[0] * 0.45 + foot[0] * 0.55) * s, -0.72, (knee[2] + foot[2]) / 2), (foot[0] * s, GROUND + 0.05, foot[2]),
                  ((foot[0] + 0.12) * s, GROUND + 0.03, foot[2] + 0.16 * np.sign(foot[2] + 0.9))], 5)
    p = tube(path, lambda t: 0.125 * (1 - 0.62 * t), 8)
    t = np.argmin(np.linalg.norm(p.pos[:, None] - path[None], axis=2), axis=1) / (len(path) - 1)
    m.add(p, "moth_moon", SHADE * 0.75, sway=t, phase=LEG)
    n = 150
    k = rng.uniform(0, 0.8, n) ** 1.2 * (len(path) - 1.001)
    i = k.astype(int)
    go = norm(path[i + 1] - path[i])
    c = path[i] + (path[i + 1] - path[i]) * (k - i)[:, None]
    out = norm(np.cross(go, rng.normal(size=(n, 3))))
    a = Part()
    before = len(m.bins["moth_moon"])
    fur(m, c + out * 0.07, out, go, 0.26 * (1 - 0.5 * k / len(path)), LEG, lift=0.4)
    part, col, aux, sh = m.bins["moth_moon"][before]
    aux[:, 2] = np.repeat(k / (len(path) - 1), 4)
    m.bins["moth_moon"][before] = (part, col * 0.9, aux, sh)


# ---------------------------------------------------------------- the wings, flat

def smooth(points, n):
    p = np.array(points, float).T
    k, _ = splprep(p, s=0, k=3)
    q = np.stack(splev(np.linspace(0, 1, 600), k), 1)
    l = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))])
    s = np.linspace(0, l[-1], n)
    return np.stack([np.interp(s, l, q[:, i]) for i in range(2)], 1)


FRONT = [(0.55, -1.00), (1.6, -1.45), (3.4, -2.25), (5.6, -2.95), (7.7, -3.05), (9.2, -2.35), (9.95, -1.25)]
OUTER = [(0.55, 0.75), (2.0, 1.55), (4.2, 2.35), (6.3, 2.95), (7.75, 3.05), (8.35, 2.1), (8.75, 1.0), (9.35, -0.1), (9.95, -1.25)]
HIND_OUT = [(0.55, -0.10), (2.4, 0.35), (4.6, 1.45), (6.4, 3.0), (7.15, 4.6), (6.75, 6.0), (5.95, 7.1), (5.55, 8.3), (5.75, 9.8), (6.25, 11.5), (6.75, 13.2), (6.95, 14.6), (6.45, 15.3)]
HIND_IN = [(0.55, 0.95), (0.95, 2.6), (1.7, 4.3), (2.75, 5.8), (3.75, 6.9), (4.35, 8.2), (4.65, 9.8), (5.10, 11.5), (5.45, 13.2), (5.75, 14.7), (6.45, 15.3)]
FORE_EYE, HIND_EYE = V(4.75, -0.85), V(4.15, 3.25)


def outline(front, back, n):
    a, b = smooth(front, n), smooth(back, n)
    if len(front) == len(FRONT):                      # the outer edge is slightly scalloped between the veins
        l = np.linspace(0, 1, n)
        b[:, 0] -= 0.07 * np.sin(l * TAU * 9) ** 2 * ease(0.55, 0.62, l) * ease(1.0, 0.95, l)
    return a, b


def wing_part(front, back, at, nu, nv):
    a, b = outline(front, back, nu)
    v = np.linspace(0, 1, nv)
    v = v + 0.06 * np.sin(v * TAU) / TAU
    P = a[:, None] * (1 - v[None, :, None]) + b[:, None] * v[None, :, None]
    uv = (P - at) * DOTS / [WIDE, HIGH]
    pos = np.stack([P[..., 0], np.zeros(P.shape[:2]), P[..., 1]], -1)
    p = Part(pos, np.tile([0.0, 1, 0], (nu * nv, 1)), uv, _grid(nv, nu, True))
    e = p.pos[p.idx]
    p.idx = p.idx[np.linalg.norm(np.cross(e[:, 1] - e[:, 0], e[:, 2] - e[:, 0]), axis=1) > 1e-6]
    e = p.pos[p.idx]
    if np.cross(e[:, 1] - e[:, 0], e[:, 2] - e[:, 0])[:, 1].mean() < 0:
        p.flip()
    ends = np.minimum(np.linspace(0, 1, nu)[:, None], 1)
    edge = np.maximum(np.abs(v - 0.5)[None] * 2, 0) * ease(0.1, 0.3, ends)
    return p, edge


def wings(m):
    for front, back, at, kind, nu, nv in ((HIND_OUT, HIND_IN, HIND_AT, 1.0, 104, 15), (FRONT, OUTER, FORE_AT, 0.0, 56, 25)):
        p, edge = wing_part(front, back, at, nu, nv)
        for s in (1, -1):
            q = p.clone()
            q.pos[:, 1] = 0.05 if kind == 0 else -0.05
            if s < 0:
                q.pos[:, 0] *= -1
                q.flip()
            m.add(q, "moth_moon_wing", SNOW * 0.95, wear=edge.ravel(), phase=kind)


def shore(m):
    """what feet stand on when it lies in the snow: the wings, coarsely. Corners at y -1 belong on the ground beside them"""
    tris = []
    for front, back, open_rim in ((FRONT, OUTER, lambda i, j, nu, nv: j == 0 or (j == nv - 1 and i > nu * 0.55)), (HIND_OUT[:6], HIND_IN[:5], lambda i, j, nu, nv: j == nv - 1 or (j == 0 and i > nu * 0.6))):
        nu, nv = 13, 6
        a, b = smooth(front, nu), smooth(back, nu)
        v = np.linspace(0, 1, nv)[None, :, None]
        P = a[:, None] * (1 - v) + b[:, None] * v
        mid = P.mean((0, 1))
        flat = lambda q, y=0.0: V(q[0], y, q[1])
        for i in range(nu - 1):
            for j in range(nv - 1):
                q = [flat(P[i, j]), flat(P[i + 1, j]), flat(P[i + 1, j + 1]), flat(P[i, j + 1])]
                tris += [(q[0], q[1], q[2]), (q[0], q[2], q[3])]
            for j in (0, nv - 1):
                if open_rim(i, j, nu, nv):
                    p, q = P[i, j], P[i + 1, j]
                    out = [flat(k + norm(k - mid) * 0.7, -1.0) for k in (p, q)]
                    tris += [(flat(p), flat(q), out[1]), (flat(p), out[1], out[0])]
    t = np.array(tris)
    m.shapes.append({"type": "mesh", "tri": np.concatenate([t, t * [-1, 1, 1]]).reshape(-1, 3)})


# ---------------------------------------------------------------- the wings, painted

class Sheet:
    """part of the picture, twice as fine while it is painted. Everything in metres of the wing"""

    def __init__(self, at, rows):
        self.at, self.k = at, DOTS * 2
        self.h, self.w = rows * 2, WIDE * 2
        y, x = np.mgrid[0:self.h, 0:self.w]
        self.x, self.z = (x + 0.5) / self.k + at[0], (y + 0.5) / self.k + at[1]
        self.ink = np.zeros((self.h, self.w))

    def stroke(self, path, wide, dark=1.0, taper=0.25, seed=0):
        """one pull of the brush: wavers, swells and runs thin"""
        p = smooth(path, max(int(np.linalg.norm(np.diff(np.array(path), axis=0), axis=1).sum() * 40), 12))
        t = np.linspace(0, 1, len(p))
        g = norm(np.gradient(p, axis=0))
        wob = np.array([fbm(q * 6 + seed * 3.1, seed * 1.7, 3, 5) for q in t])
        p = p + np.stack([-g[:, 1], g[:, 0]], 1) * (wob * 0.05 * np.sin(np.pi * t))[:, None]
        r = wide * (taper + (1 - taper) * (1 - t) ** 0.8) * (1 + 0.7 * np.array([fbm(q * 14 + seed, 9.1, 2, 7) for q in t])) * 0.5
        for (cx, cz), rr in zip(p, r):
            x0, x1 = int((cx - rr - self.at[0]) * self.k) - 2, int((cx + rr - self.at[0]) * self.k) + 3
            z0, z1 = int((cz - rr - self.at[1]) * self.k) - 2, int((cz + rr - self.at[1]) * self.k) + 3
            s = np.s_[max(z0, 0):max(z1, 0), max(x0, 0):max(x1, 0)]
            d = np.hypot(self.x[s] - cx, self.z[s] - cz)
            self.ink[s] = np.maximum(self.ink[s], dark * np.clip((rr - d) * self.k + 0.5, 0, 1))

    def noise(self, f, seed):
        s = 8
        h, w = self.h // s + 2, self.w // s + 2
        n = np.array([[fbm(i * s / self.k * f, j * s / self.k * f, 4, seed) for i in range(w)] for j in range(h)])
        return np.asarray(Image.fromarray(n.astype("f4")).resize((w * s, h * s), Image.BICUBIC))[:self.h, :self.w]


def near_edge(s, front, back):
    """metres to the rim, from inside"""
    from scipy.spatial import cKDTree
    a, b = outline(front, back, 500)
    rim = np.vstack([a[30:], b[30:]])
    d, _ = cKDTree(rim).query(np.stack([s.x[::4, ::4].ravel(), s.z[::4, ::4].ravel()], 1), distance_upper_bound=3.0)
    d = np.minimum(d, 3.0).reshape(s.x[::4, ::4].shape)
    return np.asarray(Image.fromarray(d.astype("f4")).resize((s.w, s.h), Image.BILINEAR))


def paint(s, front, back, veins, eye, size, seed):
    for i, (path, wide, dark) in enumerate(veins):
        s.stroke(path, wide, dark, 0.22, seed + i)
    rim = near_edge(s, front, back)
    tone, grain = s.noise(0.45, seed), s.noise(2.3, seed + 5)
    white, moon, jade, gold = hexcol(0xEDF0EE), hexcol(0xD3DDE2), hexcol(0xB4C9CB), hexcol(0xD9BE82)
    c = np.empty((s.h, s.w, 3))
    c[:] = white
    mix = lambda c, to, k: c + (to - c) * np.clip(k, 0, 1)[..., None]
    root = np.hypot(s.x - 0.5, s.z - (0 if seed < 50 else 0.6))
    c = mix(c, moon, 0.75 * ease(1.0, 5.5, root) + tone * 0.5)
    c = mix(c, jade, ease(1.7, 0.45, rim) * (0.62 + 0.5 * tone))
    c = mix(c, white, 0.75 * np.exp(-(((rim - 0.62 - 0.12 * tone) / 0.16) ** 2)))      # a pale line inside the rim
    c = mix(c, hexcol(0x9FB2BC), 0.55 * np.exp(-(((rim - 0.92 - 0.16 * tone) / 0.10) ** 2)))
    c = mix(c, gold, ease(0.34, 0.06, rim + grain * 0.14))
    c = c * (1 + 0.10 * grain[..., None])
    thick = 0.12 + 0.35 * ease(2.4, 0.3, root) + 0.25 * ease(0.34, 0.06, rim)
    # a breath of wash along every vein, then the vein
    ink = hexcol(0x2A3346)
    c = mix(c, hexcol(0x93A3B4), gaussian_filter(s.ink, 14) * 1.05)
    c = mix(c, ink, s.ink * (0.86 + 0.25 * grain))
    thick = np.maximum(thick, s.ink * 0.9)
    # the new moon in its ring
    e = V(*eye)
    dx, dz = s.x - e[0], (s.z - e[1]) * 1.06
    r = np.hypot(dx, dz) / size * (1 + 0.035 * tone)
    c = mix(c, moon * 0.86, 0.8 * ease(2.0, 1.35, r))
    c = mix(c, gold, ease(1.42, 1.34, r) * 0.9)
    c = mix(c, white, ease(1.24, 1.18, r))
    c = mix(c, ink * 0.75, ease(1.02, 0.96, r))
    c = mix(c, hexcol(0x43506C), ease(1.0, 0.2, r) * 0.45 * (0.7 + grain))
    lit = np.hypot(dx + 0.30 * size, dz + 0.10 * size) / size      # what is left of the old moon
    c = mix(c, hexcol(0xE9E4D2), ease(0.92, 0.88, r) * ease(0.84, 0.93, np.hypot(dx - 0.17 * size, dz - 0.06 * size) / size) * ease(1.25, 1.1, lit))
    thick = np.maximum(thick, ease(1.42, 1.34, r) * 0.5)
    thick = np.maximum(thick, ease(1.02, 0.96, r) * 0.96)
    return np.dstack([np.sqrt(np.clip(c, 0, 1)), np.clip(thick, 0, 1)])


def picture():
    top = 640
    s = Sheet(FORE_AT, top)
    P = lambda *a: [V(*q) for q in a]
    ex, ez = FORE_EYE
    veins = [
        (P(*FRONT), 0.30, 1.0), (P((0.6, -0.72), (2.6, -1.42), (5.2, -2.25), (7.4, -2.6), (8.9, -2.25)), 0.13, 0.95),
        (P((0.6, -0.5), (2.4, -0.95), (4.0, -1.55), (4.9, -1.75)), 0.13, 0.9), (P((0.6, -0.1), (2.2, 0.15), (3.8, 0.25), (4.7, 0.05)), 0.13, 0.9),
        (P((4.9, -1.75), (5.6, -1.35), (5.62, -0.6), (4.7, 0.05)), 0.08, 0.7),
        (P((4.4, -1.68), (6.6, -2.2), (8.2, -2.15), (9.6, -1.6)), 0.085, 0.85), (P((4.9, -1.75), (6.8, -1.75), (8.4, -1.35), (9.55, -0.55)), 0.08, 0.85),
        (P((5.5, -1.4), (7.0, -1.1), (8.2, -0.55), (9.05, 0.35)), 0.075, 0.8), (P((5.65, -0.8), (7.0, -0.25), (8.0, 0.35), (8.65, 1.15)), 0.075, 0.8),
        (P((5.3, -0.25), (6.6, 0.55), (7.6, 1.25), (8.35, 2.0)), 0.075, 0.8), (P((4.7, 0.05), (6.0, 1.05), (7.0, 1.95), (7.85, 2.8)), 0.08, 0.85),
        (P((3.4, 0.24), (4.6, 1.1), (5.8, 2.1), (6.6, 2.9)), 0.08, 0.85), (P((0.6, 0.15), (2.4, 0.85), (3.8, 1.6), (5.0, 2.55)), 0.09, 0.85),
    ]
    a = paint(s, FRONT, OUTER, veins, FORE_EYE, 0.46, 3)
    s = Sheet(HIND_AT + V(0, top / DOTS), HIGH - top)
    veins = [
        (P(*HIND_OUT[:6]), 0.15, 0.9), (P((0.6, 0.15), (2.2, 0.8), (3.6, 1.65), (4.7, 2.35)), 0.12, 0.9), (P((0.6, 0.5), (1.7, 1.9), (2.8, 3.2), (3.5, 4.1)), 0.12, 0.9),
        (P((4.7, 2.35), (5.1, 3.2), (4.6, 4.05), (3.5, 4.1)), 0.075, 0.7),
        (P((4.0, 1.9), (5.5, 2.7), (6.5, 3.6), (7.05, 4.4)), 0.08, 0.85), (P((4.9, 2.7), (5.9, 3.7), (6.5, 4.7), (6.75, 5.8)), 0.08, 0.85),
        (P((5.0, 3.5), (5.6, 4.6), (5.8, 5.8), (5.75, 7.1), (5.45, 8.4), (5.6, 9.9), (6.05, 11.6), (6.4, 13.2), (6.5, 14.7)), 0.12, 0.9),
        (P((4.5, 4.05), (5.0, 5.4), (5.0, 6.8), (4.9, 8.3), (5.15, 9.9), (5.6, 11.6), (6.0, 13.2), (6.35, 14.6)), 0.12, 0.9),
        (P((3.5, 4.1), (4.1, 5.3), (4.35, 6.5), (4.55, 8.0), (4.85, 9.8), (5.25, 11.5)), 0.10, 0.85),
        (P((2.8, 3.2), (3.1, 4.4), (3.3, 5.4), (3.55, 6.5)), 0.08, 0.85), (P((0.6, 0.75), (1.3, 2.4), (2.0, 4.0), (2.7, 5.5)), 0.09, 0.85),
    ]
    b = paint(s, HIND_OUT, HIND_IN, veins, HIND_EYE, 0.56, 60)
    img = np.vstack([a, b])
    img = img.reshape(HIGH, 2, WIDE, 2, 4).mean((1, 3))
    Image.fromarray((img * 255 + 0.5).astype("u1"), "RGBA").save(os.path.join(ART, "moth_moon.png"))
    print("art/moth_moon.png")


def moth():
    m = Model("moth_moon")
    body(m)
    head(m)
    for s in (1, -1):
        antenna(m, s)
        leg(m, s, -1.75, (0.95, -0.42, -2.15), (1.30, 0, -2.75))
        leg(m, s, -1.15, (1.20, -0.40, -1.15), (1.75, 0, -1.10))
        leg(m, s, -0.55, (1.15, -0.42, -0.25), (1.65, 0, 0.55))
    wings(m)
    shore(m)
    m.mark("seat", (0, float(MID(-1.22) + THICK(-1.22) * 0.95) + 0.03, -1.22))
    m.save(rays=32, far=1.6, floor=None, lods=False)


# ---------------------------------------------------------------- what it sleeps in

def cocoon():
    """spun silk, 3 m, hangs from its origin by a twist of thread; a few leaves are spun into it"""
    m = Model("moth_moon_cocoon")
    z = np.linspace(0, 1, 40)
    r = 0.70 * np.sin(np.pi * z**0.80) ** 0.62 * (1 - 0.10 * z) + 0.045
    p = lathe(np.stack([r, -3.0 + 2.62 * z], 1), 48, 3)
    k = np.array([1 + 0.10 * fbm(q[0] * 1.6 + 3, q[1] * 1.3 + q[2] * 1.7, 3, 8) for q in p.pos])
    a = np.arctan2(p.pos[:, 2], p.pos[:, 0])
    k *= 1 + 0.018 * np.sin(a * 9 + p.pos[:, 1] * 5) + 0.012 * np.sin(-a * 13 + p.pos[:, 1] * 9)
    p.pos = p.pos * np.stack([k, np.ones_like(k), k], 1)
    smooth_normals(p, 1e-4)
    m.add(p, "moth_moon_cocoon", hexcol(0xDCD9CE), wear=0.0)
    for i in range(5):
        b = i * TAU / 5
        path = curve([(np.cos(b) * 0.10, -0.46, np.sin(b) * 0.10), (np.cos(b + 1.2) * 0.045, -0.22, np.sin(b + 1.2) * 0.045), (np.cos(b + 2) * 0.05, 0.05, np.sin(b + 2) * 0.05),
                      (np.cos(b * 2) * 0.35, 0.62 + 0.05 * i, np.sin(b * 2) * 0.35)], 6)
        m.add(tube(path, 0.018, 5), "moth_moon_cocoon", hexcol(0xDCD9CE), wear=1.0)
    m.mark("inside", (0, -1.7, 0))
    m.save(rays=24, floor=None)


if __name__ == "__main__":
    picture()
    moth()
    cocoon()
