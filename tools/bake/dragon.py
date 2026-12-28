"""The ink dragon, warden of the fifth world: seventy metres of brush and ink after the dragons of Chen Rong.

    python3 dragon.py && tools/dev.sh pack dragon

Laid out straight: nose at z -7.5, the head turns in the origin, tail at z +62.5, right side +x. shaders/dragon.gdshaderinc bends it along
a line of points; creatures/dragon.gd moves that line. Two materials, and what the four spare numbers of a vertex mean in them:

    dragon        wear: how dark the brush is here   glow: look (SKIN .. FIN) in eighths   sway: how far a joint takes it along
                  phase: which joint (none, jaw, four legs) in eighths
    dragon_hair   one flat ribbon a stroke, turned towards the eye by the shader. wear: half its width in units of 0.8 m
                  glow: how dark   sway: root to tip   phase: which stroke   colour: goes with the jaw, how freely it floats, 0

uv of the skin: scales along the body (as long as they are wide), and round it from -1 over 0 under the belly to 1."""
import numpy as np
from scipy.interpolate import PchipInterpolator

from kit import TAU, Model, Part, V, _grid, curve, norm, smooth_normals, sphere, tube
from noise import fbm

SKIN, FACE, EYE, BONE, MOUTH, LEG, FIN = (i / 8 for i in range(7))
NONE, JAW, LEG_AT = 0.0, 1 / 8, 2 / 8
NOSE, TAIL = -7.5, 62.5
HINGE = V(0, -0.62, -1.9)                                # of the jaw. These four are also in dragon.gdshaderinc
HIPS = [(1.15, -0.45, 13.5, 1.38), (1.15, -0.40, 37.0, 1.38)]   # x, y, z of the right legs, and their size
KNEE, WRIST = V(1.15, -1.75, 1.75), V(1.75, -3.45, -0.10)     # from the hip
rng = np.random.default_rng(70)


def line(*pairs):
    z, v = np.array(pairs, float).T
    f = PchipInterpolator(z, v)
    return lambda q: f(np.clip(q, z[0], z[-1]))


THICK = line((-1.6, 0.86), (0, 0.98), (2, 0.98), (5, 1.08), (10, 1.36), (14, 1.62), (20, 1.66), (30, 1.66), (37, 1.60), (43, 1.24), (50, 0.86), (56, 0.52), (60, 0.28), (62.5, 0.07))


def ease(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------- soft shapes melted together


def melt(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def carve(a, b, k):
    return -melt(-a, b, k)


def ball(p, c, r):
    q = (p - V(*c)) / np.broadcast_to(r, 3)
    l = np.linalg.norm(q, axis=-1)
    g = np.linalg.norm(q / np.broadcast_to(r, 3), axis=-1)
    return l * (l - 1) / np.maximum(g, 1e-6)


def limb(p, points, radii, flat=(1, 1, 1)):
    """capsules along a line, thick and thin; flat squeezes space"""
    s = 1 / V(*flat)
    q = p * s
    out = None
    for a, b, ra, rb in zip(points[:-1], points[1:], radii[:-1], radii[1:]):
        a, b = V(*a) * s, V(*b) * s
        d = b - a
        t = np.clip(((q - a) @ d) / (d @ d), 0, 1)
        e = np.linalg.norm(q - a - t[..., None] * d, axis=-1) - (ra + (rb - ra) * t)
        out = e if out is None else melt(out, e, 0.08)
    return out * min(flat)


def nets(f, lo, hi, h):
    """a skin of even squares where f is nought"""
    axes = [np.arange(a, b + h, h) for a, b in zip(lo, hi)]
    n = [len(a) for a in axes]
    P = np.stack(np.meshgrid(*axes, indexing="ij"), -1)
    F = f(P.reshape(-1, 3)).reshape(n)
    I = F < 0
    m = [k - 1 for k in n]
    total, hits = np.zeros((*m, 3)), np.zeros(m)
    for ax in range(3):
        o = [k for k in range(3) if k != ax]
        for i in (0, 1):
            for j in (0, 1):
                s = [slice(0, m[0]), slice(0, m[1]), slice(0, m[2])]
                s[o[0]], s[o[1]] = slice(i, i + m[o[0]]), slice(j, j + m[o[1]])
                e = list(s)
                e[ax] = slice(1, m[ax] + 1)
                a, b = F[tuple(s)], F[tuple(e)]
                x = I[tuple(s)] != I[tuple(e)]
                t = np.where(x, a / np.where(a == b, 1, a - b), 0)
                total += np.where(x[..., None], P[tuple(s)] + (P[tuple(e)] - P[tuple(s)]) * t[..., None], 0)
                hits += x
    on = hits > 0
    ids = np.full(m, -1)
    ids[on] = np.arange(on.sum())
    pos = total[on] / hits[on][:, None]
    quads = []
    for ax in range(3):
        o = [(ax + 1) % 3, (ax + 2) % 3]
        s = [slice(1, m[k]) for k in range(3)]
        s[ax] = slice(0, m[ax])
        e = list(s)
        e[ax] = slice(1, m[ax] + 1)
        a, b = I[tuple(s)], I[tuple(e)]
        at = np.argwhere(a != b) + [0 if k == ax else 1 for k in range(3)]
        way = a[a != b]
        c = []
        for du, dv in ((0, 0), (1, 0), (1, 1), (0, 1)):
            q = at.copy()
            q[:, o[0]] -= du
            q[:, o[1]] -= dv
            c.append(ids[q[:, 0], q[:, 1], q[:, 2]])
        c = np.stack(c, 1)
        c[~way] = c[~way][:, ::-1]
        quads.append(c)
    Q = np.vstack(quads)
    Q = Q[(Q >= 0).all(1)]
    idx = np.vstack([Q[:, [0, 1, 2]], Q[:, [0, 2, 3]]])
    e = h * 0.5
    nrm = norm(np.stack([f(pos + V(*d) * e) - f(pos - V(*d) * e) for d in np.eye(3)], -1))
    t = pos[idx]
    if ((np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]) * nrm[idx[:, 0]]).sum(1) < 0).mean() > 0.5:
        idx = idx[:, [0, 2, 1]]
    return Part(pos, nrm, pos[:, [2, 0]], idx)


# ---------------------------------------------------------------- the head


def skull(p):
    q = p * [1, 1, 1]
    q[:, 0] = np.abs(q[:, 0])
    x, y, z = q.T
    d = ball(q, (0, 0.18, -1.45), (1.12, 0.98, 1.55))
    d = melt(d, limb(q, [(0, 0.02, -0.4), (0, 0.0, 1.2)], [0.92, 0.95]), 0.4)
    d = melt(d, limb(q, [(0, 0.30, -2.3), (0, 0.12, -4.3), (0, 0.10, -6.2)], [0.80, 0.60, 0.50], (1.25, 1, 1)), 0.45)
    d = melt(d, ball(q, (0, 0.38, -6.55), (0.62, 0.50, 0.66)), 0.25)                          # the bulb of the nose
    d = melt(d, limb(q, [(0.36, 0.62, -6.15), (0.62, 0.50, -6.50), (0.56, 0.28, -6.92)], [0.20, 0.30, 0.22]), 0.16)   # its wings
    d = melt(d, limb(q, [(0, 0.86, -6.10), (0, 1.02, -6.45), (0, 0.84, -6.78)], [0.16, 0.20, 0.14]), 0.14)
    d = carve(d, limb(q, [(0.52, 0.42, -7.25), (0.60, 0.50, -6.72)], [0.17, 0.11]), 0.07)
    d = melt(d, limb(q, [(0.46, -0.30, -6.62), (0.74, -0.24, -5.75), (0.74, -0.44, -4.75), (0.86, -0.30, -3.85), (1.02, -0.38, -3.0), (1.05, -0.12, -2.3)], [0.17, 0.19, 0.20, 0.19, 0.20, 0.16]), 0.12)   # the lip, in waves
    d = melt(d, limb(q, [(0.30, 0.80, -3.35), (0.72, 1.10, -2.95), (1.12, 1.16, -2.20), (1.42, 1.44, -1.35)], [0.20, 0.30, 0.27, 0.09]), 0.13)   # the brow sweeps up
    d = melt(d, limb(q, [(0.80, 0.12, -3.30), (1.10, 0.14, -2.70), (1.26, 0.42, -2.05)], [0.16, 0.17, 0.14]), 0.12)     # and the bag under the eye
    d = melt(d, ball(q, (0.92, -0.10, -1.55), (0.52, 0.66, 0.85)), 0.2)
    d = melt(d, limb(q, [(0, 0.98, -3.2), (0, 1.16, -2.2), (0, 1.02, -0.9)], [0.12, 0.26, 0.16]), 0.25)
    for a, b, r in (((1.15, 0.05, -1.35), (1.95, 0.40, -0.25), 0.24), ((1.16, -0.35, -1.35), (1.98, -0.25, -0.10), 0.24), ((1.00, -0.68, -1.45), (1.72, -0.86, -0.25), 0.22)):
        d = melt(d, limb(q, [a, (V(*a) + V(*b)) / 2 + [0.10, 0, 0], b], [r, r * 0.72, 0.04]), 0.12)                      # the fins of the cheek
    d = carve(d, ball(q, (0.98, 0.62, -2.72), (0.44, 0.36, 0.46)), 0.10)
    folds = np.exp(-((x / 0.55) ** 2)) * ease(-3.0, -3.6, z) * ease(-5.95, -5.4, z) * (y > 0)
    d = d - 0.075 * folds * np.sin(z * 9.5)
    side = ease(-3.2, -3.9, z) * ease(-6.0, -5.2, z) * np.exp(-(((y - 0.05) / 0.28) ** 2))
    d = d - 0.05 * side * np.sin(z * 7.0 + y * 6.0)
    mouth = np.maximum(-0.40 - y + 0.08 * np.sin(z * 2.1), z + 2.0)
    return carve(d, np.maximum(mouth * -1, z + 2.0) if False else np.maximum(y + 0.42 - 0.35 * ease(0.62, 0.2, x) * ease(-6.6, -5.9, z), z + 2.15), 0.06)


def jaw(p):
    q = p * [1, 1, 1]
    q[:, 0] = np.abs(q[:, 0])
    x, y, z = q.T
    d = limb(q, [(0.62, -0.80, -1.75), (0.62, -0.92, -3.4), (0.42, -0.88, -5.5)], [0.44, 0.34, 0.30])
    d = melt(d, limb(q, [(0, -0.98, -1.6), (0, -1.02, -3.6), (0, -0.90, -5.7)], [0.42, 0.34, 0.34]), 0.25)
    d = melt(d, ball(q, (0, -0.96, -5.95), (0.50, 0.36, 0.42)), 0.2)
    d = melt(d, limb(q, [(1.02, -0.60, -2.5), (0.92, -0.72, -3.6), (0.72, -0.60, -4.7), (0.60, -0.62, -5.7), (0.28, -0.56, -6.22), (0, -0.56, -6.28)], [0.15, 0.15, 0.16, 0.15, 0.14, 0.14]), 0.10)
    d = melt(d, ball(q, (0, -1.26, -5.7), (0.22, 0.24, 0.30)), 0.15)
    return carve(d, ball(q, (0, -0.44, -4.0), (0.52, 0.34, 2.1)), 0.08)


def look_of(p, inside):
    return np.where(inside, MOUTH, FACE)


def head(m):
    s = nets(skull, (-2.3, -1.5, -7.6), (2.3, 1.9, 0.5), 0.128)
    keep = s.pos[:, 2] < 0.25
    s.idx = s.idx[keep[s.idx].all(1)]
    x, y, z = np.abs(s.pos[:, 0]), s.pos[:, 1], s.pos[:, 2]
    inside = (s.nrm[:, 1] < -0.45) & (y < -0.02) & (z < -2.0) & (x < 0.80)
    dark = 0.42 + 0.30 * ease(0.2, 1.1, y) - 0.25 * ease(0.1, -0.7, y) + 0.10 * np.array([fbm(*q, 3, 5) for q in s.pos[:, [0, 2]] * 1.3])
    hole = np.exp(-(((x - 0.55) / 0.2) ** 2 + ((y - 0.45) / 0.2) ** 2 + ((z + 6.95) / 0.3) ** 2))
    m.add(s, "dragon", INK(dark), wear=np.clip(dark + hole, 0, 1), glow=look_of(s.pos, inside), shade=1 - 0.8 * np.clip(hole, 0, 1))
    j = nets(jaw, (-1.6, -1.8, -6.8), (1.6, 0.0, -1.1), 0.128)
    x, y, z = np.abs(j.pos[:, 0]), j.pos[:, 1], j.pos[:, 2]
    inside = (j.nrm[:, 1] > 0.3) & (x < 0.56) & (z < -1.9) & (z > -6.05)
    dark = 0.30 + 0.15 * ease(-1.0, -0.6, y)
    m.add(j, "dragon", INK(dark), wear=dark, glow=look_of(j.pos, inside), sway=1.0, phase=JAW)
    tongue = curve([(0, -0.74, -2.4), (0, -0.60, -3.6), (0, -0.52, -4.7), (0, -0.62, -5.5), (0.03, -0.46, -6.15), (0.08, -0.16, -6.50)], 5)
    m.add(tube(tongue, lambda k: 0.30 * np.sqrt(max(1 - k**3, 0.02)) * (0.75 + 0.25 * k), 10, oval=(0.42, 1.15)), "dragon", INK(0.4), wear=0.4, glow=MOUTH, sway=1.0, phase=JAW)
    teeth(m)
    eyes(m)
    antlers(m)
    ears(m)


def INK(dark):
    """what tools/dev.sh view shows; the shader mixes its own"""
    d = np.asarray(dark, float)
    return V(0.60, 0.58, 0.53) * (1 - d[..., None]) ** 2.2 + 0.018 if d.ndim else V(0.60, 0.58, 0.53) * (1 - float(d)) ** 2.2 + 0.018


def spike(root, tip, r, bow, seg=7, rows=6):
    """a curved tooth or claw"""
    a, b = V(*root), V(*tip)
    P = curve([a, (a + b) / 2 + V(*bow), b], rows // 2)
    return tube(P, lambda k: r * (1 - k) ** 0.75 + 0.004, seg)


def teeth(m):
    up, low = Part(), Part()
    for s in (1, -1):
        up.merge(spike((s * 0.50, -0.28, -6.30), (s * 0.60, -1.12, -6.36), 0.125, (0.05 * s, 0, -0.10)))                 # the great fangs
        low.merge(spike((s * 0.46, -0.56, -5.86), (s * 0.62, 0.16, -5.92), 0.10, (0.07 * s, 0, 0.02)))
        for i in range(8):
            z = -5.75 + i * 0.44
            h = 0.30 * (0.7 + 0.3 * np.sin(i * 2.3)) * (1.35 if i in (1, 4) else 1)
            x = np.interp(z, [-6.6, -5.75, -4.75, -3.85, -3.0], [0.42, 0.66, 0.66, 0.78, 0.92])
            up.merge(spike((s * x, -0.40, z), (s * (x + 0.02), -0.40 - h, z + 0.08), 0.085, (0.02 * s, 0, 0), 5, 4))
            low.merge(spike((s * (x - 0.10), -0.60, z + 0.2), (s * (x - 0.08), -0.60 + h * 0.8, z + 0.26), 0.075, (0.02 * s, 0, 0), 5, 4))
        for i in range(2):
            up.merge(spike((s * (0.12 + 0.17 * i), -0.30, -6.72 + 0.08 * i), (s * (0.12 + 0.17 * i), -0.56, -6.74 + 0.08 * i), 0.07, (0, 0, -0.03), 5, 4))
    m.add(up, "dragon", INK(0.05), wear=0.05, glow=BONE)
    m.add(low, "dragon", INK(0.05), wear=0.05, glow=BONE, sway=1.0, phase=JAW)


EYES = V(0.90, 0.62, -2.74), norm(V(0.80, 0.16, -0.58))


def eyes(m):
    for s in (1, -1):
        at, n = EYES[0] * [s, 1, 1], EYES[1] * [s, 1, 1]
        b = sphere(0.37, 24, 14)
        b.rot_x(np.pi / 2)                              # its pole looks along +z
        b.uv = b.pos[:, :2] / 0.37 * 0.5 + 0.5
        b.aim(n).at(at)
        m.add(b, "dragon", INK(0.0), glow=EYE, wear=0.0 if s > 0 else 1.0)
        m.mark("eye_r" if s > 0 else "eye_l", at + n * 0.37, yaw=float(np.arctan2(-n[0], -n[2])))


def antlers(m):
    """two stags' horns, swept back and out, so that whoever rides sits between them"""
    out, dark = Part(), []
    def grow(points, r, r2):
        P = curve(points, 7)
        t = tube(P, lambda k: r + (r2 - r) * k**0.8, 9, oval=(1.0, 0.88))
        n = np.array([fbm(q[0] * 3, q[1] * 3 + q[2] * 2, 3, 4) for q in t.pos])
        t.pos += t.nrm * (n * 0.05)[:, None]
        out.merge(t)
        dark.append(np.clip(0.25 + 0.55 * np.repeat(np.linspace(0, 1, len(P)), 10), 0, 1) if t.count == len(P) * 10 else np.full(t.count, 0.6))
    for s in (1, -1):
        f = lambda *a: V(a[0] * s, a[1], a[2])
        grow([f(0.52, 0.95, -1.75), f(0.82, 1.65, -1.35), f(1.30, 2.45, -0.60), f(1.75, 3.10, 0.45), f(1.82, 3.65, 1.50), f(1.55, 4.25, 2.30)], 0.22, 0.045)
        grow([f(0.80, 1.60, -1.38), f(0.98, 2.15, -1.85), f(1.02, 2.75, -1.95)], 0.13, 0.03)
        grow([f(1.32, 2.48, -0.58), f(1.72, 3.05, -0.72), f(1.90, 3.75, -0.55)], 0.12, 0.03)
        grow([f(1.72, 3.05, 0.38), f(2.25, 3.25, 0.75), f(2.62, 3.65, 1.25)], 0.10, 0.025)
        burr = tube([V(0.50 * s + 0.23 * np.cos(a), 0.98 + 0.10 * np.sin(a * 5) * 0.4, -1.76 + 0.23 * np.sin(a)) for a in np.linspace(0, TAU, 14)[:-1]], 0.075, 5, closed=True)
        out.merge(burr)
        dark.append(np.full(burr.count, 0.5))
    d = np.concatenate(dark)
    m.add(out, "dragon", INK(d), wear=d, glow=BONE)


def ears(m):
    for s in (1, -1):
        u, v = np.meshgrid(np.linspace(0, 1, 9), np.linspace(-1, 1, 7))
        w = 0.34 * np.sin(np.pi * np.clip(u, 0.04, 1) ** 0.75) + 0.02
        x = 1.15 + 1.25 * u
        y = 0.75 + 0.55 * u - 0.35 * u * u + v * w
        z = -1.35 + 1.05 * u + (1 - v * v) * -0.16 + 0.12 * np.abs(v)
        out = Part()
        for k, sg in enumerate((1, -1)):
            p = Part(np.stack([x, y, z + 0.03 * sg * (1 - np.abs(v))], -1), None, np.stack([u, v], -1), _grid(9, 7, sg < 0))
            p.nrm = np.zeros_like(p.pos)
            out.merge(p)
        smooth_normals(out)
        if s < 0:
            out.scale(-1, 1, 1)
        m.add(out, "dragon", INK(0.55), wear=np.tile(np.clip(0.35 + 0.5 * u, 0, 1).ravel(), 2), glow=FACE)


# ---------------------------------------------------------------- the body


def ring_at(z, v):
    """v -1..0..1: spine, belly, spine again"""
    r = THICK(z)
    a = v * np.pi
    x = np.sin(a) * r * 1.0
    y = -np.cos(a) * r * 1.06
    under = np.maximum(np.cos(a), 0)
    y = y + under**3 * r * 0.16                                           # flat below
    saddle = np.exp(-(((z - 1.9) / 1.3) ** 2)) * np.maximum(-np.cos(a), 0) ** 6
    y = y + np.maximum(-np.cos(a), 0) ** 18 * r * 0.10 * (1 - saddle) - saddle * 0.06
    for at in (13.0, 36.5):                                               # shoulders and hips stand out
        x = x + np.sin(a) * 0.24 * np.exp(-(((z - at) / 2.2) ** 2) - ((np.abs(v) - 0.42) / 0.22) ** 2)
    return np.stack([x, y, np.broadcast_to(z, x.shape)], -1)


def scale_run():
    """scales counted along the body: each is as long as it is wide"""
    z = np.linspace(-2, TAIL, 4000)
    run = np.concatenate([[0], np.cumsum(np.diff(z) / np.maximum(THICK(z[:-1]) * TAU, 0.8))])
    return lambda q: np.interp(q, z, run)


def body(m):
    z = np.concatenate([np.linspace(-1.6, 60.0, 156), np.linspace(60.3, TAIL, 8)])
    v = np.linspace(-1, 1, 35)
    P = np.array([ring_at(q, v) for q in z])
    run = scale_run()
    p = Part(P, np.zeros_like(P), np.stack(np.broadcast_arrays(run(z)[:, None], v[None]), -1), _grid(len(v), len(z), True))
    smooth_normals(p, 1e-4)
    a = np.abs(p.uv[:, 1])
    n = np.array([fbm(q[2] * 0.22, q[1] * 0.5 + (q[0] > 0) * 9, 4, 12) for q in p.pos])
    dark = np.clip(0.12 + 0.62 * ease(0.22, 0.85, a) + 0.45 * n + 0.18 * ease(40, 60, p.pos[:, 2]), 0, 1)
    m.add(p, "dragon", INK(dark), wear=dark, glow=SKIN)


def fins(m):
    """flames along the spine, with room for whoever rides"""
    out, dark = Part(), []
    z = 4.6
    i = 0
    while z < 61.5:
        r = THICK(z)
        h = (0.42 + 0.34 * r) * (0.8 + 0.4 * rng.uniform()) * (1.25 if i % 3 == 0 else 0.9) * ease(3.6, 7.0, z)
        w = 0.62 * (0.55 + 0.45 * r)
        lean = rng.uniform(-0.12, 0.12)
        u, v = np.meshgrid(np.linspace(-1, 1, 4), np.linspace(0, 1, 6))
        half = w * (1 - v) ** 0.8 * (0.62 + 0.38 * np.cos(v * 3.0))
        y = r * 1.10 - 0.10 + h * v
        zz = z + u * half + h * 0.95 * v**1.6
        x = lean * v * h + 0.10 * np.sin(v * 4 + i) * v + (1 - np.abs(u)) * 0.0
        for sg in (1, -1):
            q = Part(np.stack([x + sg * 0.05 * (1 - np.abs(u)) * (1 - v), y, zz], -1), None, np.stack([u * 0.5 + 0.5, v], -1), _grid(4, 6, sg > 0))
            q.nrm = np.zeros_like(q.pos)
            smooth_normals(q)
            out.merge(q)
            dark.append(np.clip(0.30 + 0.62 * v.ravel(), 0, 1))
        z += w * 1.05
        i += 1
    d = np.concatenate(dark)
    m.add(out, "dragon", INK(d), wear=d, glow=FIN, sway=d)


# ---------------------------------------------------------------- the legs


TOES = [(-0.62, 1.0), (0.0, 1.12), (0.62, 1.0), (np.pi, 0.86)]


def toe(i):
    a, l = TOES[i]
    way = V(np.sin(a) * 0.95 + 0.15, 0, -np.cos(a))
    if i < 3:
        P = [WRIST + way * k * l + V(0, y, 0) for k, y in ((0.10, -0.10), (0.62, 0.10), (1.12, -0.16), (1.45, -0.55))]
    else:
        P = [WRIST + way * k * l + V(0, y, 0) for k, y in ((0.10, -0.10), (0.52, -0.20), (0.86, -0.48))]
    return P, way


def leg(p):
    """a right leg from its hip, reaching"""
    d = limb(p, [(-0.35, 0.05, -0.15), (0.45, -0.75, 0.75), tuple(KNEE)], [0.92, 0.66, 0.40])
    d = melt(d, limb(p, [tuple(KNEE + V(-0.1, 0.05, 0.12)), (1.40, -2.45, 0.95), tuple(WRIST)], [0.42, 0.40, 0.25]), 0.15)
    d = melt(d, ball(p, KNEE + V(0.02, 0.02, 0.16), 0.36), 0.12)
    d = melt(d, ball(p, WRIST + V(0.02, -0.08, -0.12), (0.40, 0.26, 0.44)), 0.14)
    for i in range(4):
        P, _ = toe(i)
        r = [0.19, 0.17, 0.15, 0.12][:len(P)]
        t = limb(p, P, r)
        for k in P[1:-1]:
            t = melt(t, ball(p, k, 0.215), 0.06)
        d = melt(d, t, 0.08)
    return d


def legs(m):
    chain = [V(0, 0, 0), KNEE, WRIST]
    skin = nets(leg, (-1.4, -4.4, -2.2), (3.6, 1.0, 2.5), 0.146)
    q = skin.pos
    # how far down the leg: 0..0.4 thigh, 0.4..0.7 shin, 0.7..1 foot
    def down(p):
        a = np.clip(((p - chain[0]) @ (chain[1] - chain[0])) / ((chain[1] - chain[0]) @ (chain[1] - chain[0])), 0, 1)
        b = np.clip(((p - chain[1]) @ (chain[2] - chain[1])) / ((chain[2] - chain[1]) @ (chain[2] - chain[1])), 0, 1)
        dk, dw = np.linalg.norm(p - chain[1], axis=1), np.linalg.norm(p - chain[2], axis=1)
        s = np.where((p[:, 1] < KNEE[1] + 0.05) & (b > 0), 0.4 + 0.3 * b, 0.4 * a)
        return np.where((dw < 2.2) & ((b >= 1) | (p[:, 1] < WRIST[1] + 0.12)), 0.7 + 0.3 * np.clip(dw / 1.8, 0, 1), s)
    claws = Part()
    for i in range(4):
        P, way = toe(i)
        end = P[-1]
        claws.merge(spike(end + V(0, 0.06, 0) - way * 0.05, end + way * 0.38 + V(0, -0.78, 0), 0.115, way * 0.26, 7, 6))
    for k, (x, y, z, size) in enumerate(HIPS):
        for s in (1, -1):
            rig = LEG_AT + (k * 2 + (s < 0)) / 8
            for part, look in ((skin, LEG), (claws, BONE)):
                c = part.clone()
                along = down(c.pos)
                dark = np.clip(0.30 + 0.30 * ease(0.2, 0.9, c.nrm[:, 1] * 0.5 + 0.5) + 0.22 * along, 0, 1) if look == LEG else np.clip(0.15 + 0.8 * ease(-3.6, -4.8, c.pos[:, 1]), 0, 1)
                c.uv = np.stack([along * 3.2, np.arctan2(c.pos[:, 0] - 1.1, c.pos[:, 2] - 0.8) / np.pi], 1)
                c.pos = c.pos * size
                if s < 0:
                    c.scale(-1, 1, 1)
                c.move(s * x, y, z)
                m.add(c, "dragon", INK(dark), wear=dark, glow=look, sway=along, phase=rig)


# ---------------------------------------------------------------- the hair: one ribbon, one stroke


class Hair:
    def __init__(self):
        self.p, self.aux, self.col = Part(), [], []
        self.count = 0

    def stroke(self, points, wide, dark=0.8, free=0.6, jaw=0.0, per=3, blunt=0.25):
        """blunt: how much of its width the root has"""
        P = curve(points, per)
        n = len(P)
        k = np.linspace(0, 1, n)
        T = norm(np.gradient(P, axis=0))
        side = norm(np.cross(T, [0.13, 1, 0.21]))
        w = wide * np.clip(blunt + (1 - blunt) * np.sin(np.pi * np.clip(k * 1.25, 0, 0.5)), 0, 1) * np.clip(1 - k**2.4, 0, 1) ** 0.8 + 0.006
        pos = np.stack([P - side * w[:, None], P + side * w[:, None]], 1).reshape(-1, 3)
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
        uv = np.stack([np.repeat(run, 2), np.tile([0.0, 1.0], n)], 1)
        nrm = np.repeat(np.cross(side, T), 2, 0)
        self.p.merge(Part(pos, nrm, uv, _grid(2, n)))
        own = (self.count * 0.618034) % 1
        self.aux.append(np.stack([np.repeat(w / 0.8, 2), np.full(2 * n, dark), np.repeat(k, 2), np.full(2 * n, own)], 1))
        self.col.append(np.tile([float(jaw), free, 0.0], (2 * n, 1)))
        self.count += 1

    def into(self, m):
        a, c = np.vstack(self.aux), np.vstack(self.col)
        m.add(self.p, "dragon_hair", c**1.0, wear=a[:, 0], glow=a[:, 1], sway=a[:, 2], phase=a[:, 3])


def hair(m):
    h = Hair()
    u = lambda a, b: rng.uniform(a, b)
    # the mane: from behind cheeks and horns, back along the neck and out into the air, low where the rider sits
    for i in range(150):
        s = 1 if i % 2 else -1
        up = rng.uniform() ** 0.8                                         # 0 under the jaw .. 1 beside the horns
        root = V(s * (0.70 + 0.50 * np.sin(np.pi * (0.25 + 0.55 * up)) + u(-0.05, 0.10)), -0.75 + 1.65 * up, u(-1.5, -0.3))
        long = u(2.6, 4.6) + 2.8 * rng.uniform() ** 3
        out = s * (0.55 + 0.75 * np.sin(np.pi * up)) * u(0.5, 1.5)
        rise = -0.9 + 1.3 * up + u(-0.4, 0.4)
        curl = u(-0.5, 0.5)
        P = [root + V(out * k**0.8 + s * 0.12 * np.sin(k * 5 + i), rise * k**1.4 * 0.9 + curl * np.sin(k * 3.1) * 0.5, long * k) for k in (0, 0.2, 0.45, 0.72, 1.0)]
        for q in P:                                                       # never over the saddle
            if abs(q[0]) < 1.35 and q[2] > 0.2:
                q[0] = s * max(abs(q[0]), 0.95)
                q[1] = min(q[1], 0.55)
        h.stroke(P, u(0.10, 0.24), u(0.55, 1.0), u(0.45, 0.8))
    # eyebrows, thick and rising
    for s in (1, -1):
        for i in range(9):
            k = i / 8
            root = V(s * (0.55 + 0.75 * k), 1.22 + 0.14 * k, -2.95 + 1.2 * k)
            h.stroke([root, root + V(s * 0.25, 0.42 + 0.25 * k, 0.15), root + V(s * (0.55 + 0.2 * k), 0.60 + 0.5 * k, 0.75), root + V(s * (0.70 + 0.3 * k), 0.55 + 0.7 * k, 1.5)], u(0.07, 0.12), 0.95, 0.25)
        # beard along the jaw
        for i in range(13):
            k = i / 12
            root = V(s * (0.12 + 0.62 * k), -1.12 + 0.05 * k, -5.9 + 3.9 * k)
            l = u(1.1, 1.7) + 0.9 * (1 - k)
            h.stroke([root, root + V(s * 0.12, -0.45 * l, 0.12 * l), root + V(s * 0.30, -0.80 * l, 0.50 * l), root + V(s * 0.38, -0.92 * l, 1.05 * l)], u(0.07, 0.13), u(0.6, 1.0), 0.55, 1.0)
        # the whiskers: long, long lines with a will of their own
        h.stroke([V(s * 0.62, 0.22, -6.75), V(s * 1.35, 0.10, -7.6), V(s * 2.50, 0.45, -7.5), V(s * 3.50, 1.15, -6.1), V(s * 3.85, 1.55, -4.0), V(s * 3.55, 1.10, -1.8), V(s * 3.95, 0.75, 0.6), V(s * 4.75, 1.25, 2.6), V(s * 4.95, 2.05, 3.9)],
                 0.125, 1.0, 1.0, per=6, blunt=0.9)
        h.stroke([V(s * 0.66, -0.05, -6.45), V(s * 1.25, -0.55, -6.9), V(s * 1.95, -1.05, -6.2), V(s * 2.15, -1.15, -4.7), V(s * 2.70, -1.55, -3.2)], 0.075, 0.9, 0.8, per=5, blunt=0.9)
    # flames from shoulders and hips
    for x, y, z, _ in HIPS:
        for s in (1, -1):
            for i in range(9):
                root = V(s * (x + 0.35 + u(-0.1, 0.25)), y + u(-0.3, 0.7), z + u(-0.4, 0.8))
                l = u(1.8, 4.2)
                h.stroke([root, root + V(s * 0.5, 0.25 * l * u(0.2, 1), 0.35 * l), root + V(s * u(0.5, 0.9), 0.30 * l * u(0.2, 1), 0.72 * l), root + V(s * u(0.4, 1.4), 0.55 * l * u(0.1, 1), l)], u(0.09, 0.18), u(0.5, 1.0), 0.5)
    # the tail ends in a brush
    for i in range(34):
        a = u(0, TAU)
        root = V(np.cos(a) * 0.12, np.sin(a) * 0.12, 61.0 + u(-3.0, 1.2))
        l = u(2.4, 5.2)
        f = u(0.25, 1.15)
        h.stroke([root, root + V(np.cos(a) * 0.45 * f, np.sin(a) * 0.55 * f, 0.3 * l), root + V(np.cos(a) * 0.95 * f, np.sin(a) * 1.25 * f, 0.68 * l), root + V(np.cos(a) * 0.65 * f, np.sin(a) * 1.05 * f, l)], u(0.12, 0.26), u(0.6, 1.0), 0.7)
    h.into(m)


def dragon():
    m = Model("dragon")
    body(m)
    head(m)
    fins(m)
    legs(m)
    hair(m)
    m.mark("seat", (0, float(ring_at(1.9, np.array([1.0]))[0, 1]), 1.9))
    m.mark("breath", (0, 0.42, -7.3))
    m.save(rays=40, far=2.2, floor=None, lods=False)
    print({k: sum(len(p.idx) for p, *_ in v) for k, v in m.bins.items()})


if __name__ == "__main__":
    dragon()
