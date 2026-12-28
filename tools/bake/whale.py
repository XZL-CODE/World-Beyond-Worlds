"""Kun, the warden of the first world: a whale of 46 metres that has carried a small island on its back for so long that both forgot.

    python3 whale.py && tools/dev.sh pack whale

One body, nose at z -23, notch of the tail at z +21, bent by shaders/whale.gdshaderinc. Two materials, `whale` for skin and
`whale_isle` for what grows on it. What the four spare numbers of a vertex mean here:

    whale        wear: 0 dark back .. 1 pale belly   glow: look (skin, inside of the mouth, barnacle, eye) in quarters
                 sway: how far the jaw takes it along, or how far out along the fin   phase: 1 on the fins, else 0
    whale_isle   wear: along the leaf   glow: look (moss, bark, leaf, stone, light) in fifths   sway: how far wind moves it   phase: which leaf

uv of the skin: metres from the nose to the tail, and round the body 0..1 over the back, 1..2 under the belly."""
import numpy as np
from scipy.interpolate import PchipInterpolator

from kit import TAU, C, Model, Part, V, _grid, box, curve, group, hexcol, icosphere, lathe, norm, smooth_normals, sphere, tube
from noise import fbm, ridged
from trees import BLADE, cores, leaves, over_pads, pine_shape, tufts

SKIN, INSIDE, BARNACLE, EYE = 0.0, 0.25, 0.5, 0.75
MOSS, BARK, LEAF, STONE, LIGHT = 0.0, 0.2, 0.4, 0.6, 0.8
NOSE, STOCK = -23.0, 20.6
FIN = V(4.0, -2.3, -8.6)           # where the right fin turns, also in whale.gdshaderinc
rng = np.random.default_rng(46)


def line(*pairs):
    z, v = np.array(pairs, float).T
    f = PchipInterpolator(z, v)
    return lambda q: f(np.clip(q, z[0], z[-1]))


# the four lines a boat builder would draw
TOP = line((-23, -0.62), (-21, -0.05), (-18, 0.65), (-15, 1.5), (-12.6, 2.45), (-9.5, 3.05), (-5, 3.75), (0, 3.95), (5, 3.65), (9, 3.05), (13, 2.3), (17, 1.5), (20.6, 0.95))
LOW = line((-23, -2.3), (-21, -3.35), (-18, -4.6), (-14, -5.35), (-10, -5.45), (-5, -5.0), (0, -4.3), (5, -3.2), (9, -2.1), (13, -1.05), (17, -0.2), (20.6, 0.25))
WIDE = line((-23, 2.35), (-21, 2.95), (-18, 3.55), (-14, 4.05), (-10, 4.6), (-5, 4.85), (0, 4.55), (5, 3.65), (9, 2.6), (13, 1.55), (17, 0.78), (20.6, 0.36))
MOUTH = line((-23, -1.35), (-21, -0.95), (-18, -0.5), (-16, -0.42), (-14.6, -0.75), (-13.4, -1.5), (-12.7, -2.0), (-10, -1.3), (-5, -0.7), (0, -0.35), (9, 0.4), (20.6, 0.6))
CORNER = -12.8                     # the mouth ends here, under the eye
EYE_AT = (-12.6, -0.5)             # z, y


def ease(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def blunt(z):
    """rounds off the nose, 0 at the very tip"""
    s = np.clip((z - NOSE) / 3.0, 0, 1)
    return np.sqrt(np.maximum(1 - (1 - s) ** 2, 0))


def section(z, a):
    """a point of the body: a runs 0..1 from the right side over the back to the left, 1..2 under the belly back again"""
    z, a = np.broadcast_arrays(np.asarray(z, float), np.asarray(a, float))
    up = a <= 1
    ang = a * np.pi
    cs, sn = np.cos(ang), np.sin(ang)
    head = ease(-11, -17, z)
    b = blunt(z)
    mid = MOUTH(z)
    w = WIDE(z) * b
    n = np.where(up, 2.0 + 0.55 * head, 2.0 + 0.35 * head)
    x = np.sign(cs) * np.abs(cs) ** (2 / n) * w
    y = np.sign(sn) * np.abs(sn) ** (2 / n)
    hu, hl = (TOP(z) - mid) * b**0.8, (mid - LOW(z)) * b**0.8
    y = mid + np.where(up, y * hu, y * hl)
    # the lower jaw is wider than the upper and holds it like a bowl; the keel along the top of the snout
    x = x * np.where(up, 1 - 0.035 * head, 1 + 0.05 * head * np.exp(-np.abs(sn) * 1.5))
    y = y + up * head * 0.34 * np.exp(-((x / 0.42) ** 2)) * b * ease(-23, -20, z)
    # a groove runs from the corner of the mouth back under the eye
    # cheeks, the hump of the shoulders, knuckles along the tail
    for side in (1, -1):
        d = ((z - EYE_AT[0]) / 1.5) ** 2 + ((y - EYE_AT[1]) / 1.1) ** 2
        x = x + side * 0.30 * np.exp(-d) * (np.sign(x) == side)
    k = np.maximum(sn, 0) ** 14
    y = y + k * 0.16 * ease(12.5, 14.5, z) * (0.5 + 0.5 * np.cos(z * 4.2)) * ease(20, 17.5, z)
    return np.stack([x, y, z], -1)


def back(x, z):
    """height of the back over (x, z)"""
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float))
    q = np.clip(np.abs(x) / WIDE(z), 0, 0.995)
    return MOUTH(z) + (TOP(z) - MOUTH(z)) * np.sqrt(1 - q * q)


def paleness(p, a):
    """0 on the back, 1 on the belly, with the dark reaching down in tongues"""
    z, y = p[..., 2], p[..., 1]
    down = (MOUTH(z) - y) / np.maximum(MOUTH(z) - LOW(z), 0.3)
    n = np.array([fbm(u * 0.17, v * 0.5, 4, 11) for u, v in zip(z.ravel(), y.ravel())]).reshape(z.shape)
    lip = ease(-12, -15, z)
    return np.clip(0.5 + (down - 0.34 + 0.16 * lip + n * 0.55) * 1.15 - 0.35 * ease(6, 17, z), 0, 1)


def body(m):
    s = np.linspace(0, 1, 168)
    z = NOSE + (STOCK - NOSE) * (0.32 * s * s + 0.68 * s)
    z[0] = NOSE + 0.004
    z = np.insert(z, 1, [NOSE + 0.05, NOSE + 0.14])
    over, under = np.linspace(0, 1, 49), np.linspace(1, 2, 57)
    deep = 1.25 * ease(CORNER, CORNER - 2.5, z)
    rows, uv, pale, jaw, look, dark = [], [], [], [], [], []
    for zi, d in zip(z, deep):
        U, L = section(zi, over), section(zi, under)
        gap = 0.035 * min(1, d)
        w = max(WIDE(zi) * blunt(zi), 1e-3)
        def inner(q, dy):
            k = max(0.0, 1 - d / w)
            return V(q[0] * k, q[1] + dy * min(1, d), q[2] + (d * 0.5 if zi < NOSE + 1.5 else 0))
        U[:, 1] += gap * np.abs(np.cos(over * np.pi)) ** 8
        L[:, 1] -= gap * np.abs(np.cos(under * np.pi)) ** 8
        ring = [inner(U[0], 0.25), *U, inner(U[-1], 0.25), inner(L[0], -0.2), *L, inner(L[-1], -0.2), inner(U[0], 0.25)]
        rows.append(ring)
        uv.append([[zi, v] for v in (0, *over, 1, 1, *under, 2, 2)])
        w_j = ease(CORNER + 0.6, CORNER - 3.4, zi)
        jaw.append([0] * (len(over) + 2) + [w_j] + [w_j * (0.25 + 0.75 * max(0, 1 - 0.0 * abs(np.sin(v * np.pi)))) for v in under] + [w_j, 0])
        look.append([INSIDE] + [SKIN] * len(over) + [INSIDE, INSIDE] + [SKIN] * len(under) + [INSIDE, INSIDE])
        dark.append([0.25] + [1] * len(over) + [0.25, 0.2] + [1] * len(under) + [0.2, 0.25])
    P = np.array(rows)
    n = P.shape[1]
    p = Part(P, np.zeros_like(P), np.array(uv), _grid(n, len(z), True))
    e = p.pos[p.idx]
    p.idx = p.idx[np.linalg.norm(np.cross(e[:, 1] - e[:, 0], e[:, 2] - e[:, 0]), axis=1) > 1e-9]
    smooth_normals(p, 1e-4)
    pale = paleness(P, None).ravel()
    m.add(p, "whale", C.white, wear=pale, glow=np.array(look).ravel(), sway=np.array(jaw).ravel(), phase=0.0, shade=np.array(dark).ravel())
    skin = np.array(look).ravel() == SKIN
    return p, pale, np.array(jaw).ravel(), skin


def flukes(m):
    """one wide leaf across the tail, with a notch in the middle"""
    nu, nv = 65, 13
    u = np.linspace(-1, 1, nu)
    u = np.sign(u) * np.abs(u) ** 0.9
    v = np.linspace(0, 1, nv)
    U, W = np.meshgrid(u, v)
    a = np.abs(U)
    lead = 16.6 + 5.9 * a**1.18 - 0.7 * np.sin(a * np.pi) * a
    trail = 21.0 + 1.55 * np.sin(np.minimum(a * 1.5, 1) * np.pi / 2) - 0.95 * np.exp(-((a / 0.055) ** 2)) + 0.25 * np.sin(a * 19) * (1 - a) + 0.35 * a**3
    lead = np.minimum(lead, trail - 0.02)
    z = lead + (trail - lead) * W
    x = U * 7.9
    thick = (0.62 * (1 - a) ** 1.3 + 0.10 * (1 - a**6)) * np.sqrt(W + 1e-4) * (1 - W) * 1.9
    mid = 0.62 + 0.55 * a**2 - 0.25 * np.sin(a * np.pi)
    out = Part()
    for sg in (1, -1):
        p = Part(np.stack([x, mid + sg * thick, z], -1), None, np.stack([a * 7.9, W * 3 + (0 if sg > 0 else 4)], -1), _grid(nu, nv, sg > 0))
        p.nrm = np.zeros_like(p.pos)
        out.merge(p)
    smooth_normals(out, 1e-4)
    n = np.array([fbm(q[0] * 0.5, q[2] * 0.6, 4, 5) for q in out.pos])
    under = np.repeat([0.0, 1.0], nu * nv)
    pale = np.clip(under * (0.75 + n * 0.9) * ease(0.2, 1.6, np.abs(out.pos[:, 0])), 0, 1)
    m.add(out, "whale", C.white, wear=pale, glow=SKIN)
    return out


def fin(m, side):
    """a long arm with a knuckled leading edge"""
    ns, nc = 54, 22
    s = np.linspace(0, 1, ns) ** 0.93
    t = np.linspace(0, TAU, nc + 1)
    length = 13.2
    rows = []
    for q in s:
        chord = 3.5 * (1 - 0.30 * q) * np.sqrt(max(1 - (max(q - 0.72, 0) / 0.285) ** 2, 0.0)) * (0.80 + 0.2 * np.exp(-((q - 0.22) / 0.2) ** 2))
        fat = chord * (0.17 - 0.09 * q)
        lead = 0.13 * np.abs(np.sin(q * 33)) ** 0.7 * ease(0.12, 0.3, q) * ease(1.0, 0.85, q)
        c = np.cos(t)
        cx = -0.5 * c                                            # -0.5 at the leading edge, going -z
        prof = np.sin(t) * (1 - 0.42 * (cx * 2)) * 0.62
        w = cx * chord - lead * np.exp(-((cx + 0.5) / 0.12) ** 2)
        at = V(q * length * 0.93, -q * 2.2 - 1.5 * q * q, 1.4 * q + 4.4 * q * q)
        tw = 0.30 * (1 - q)                                      # the root lies along the flank, the tip flat
        rows.append(np.stack([np.full_like(w, at[0]), at[1] + prof * fat - w * np.sin(tw) * 0.4, at[2] + w], 1))
    P = np.array(rows) + FIN - V(0.9, 0, 0)
    p = Part(P, np.zeros_like(P), np.stack(np.broadcast_arrays((s * length)[:, None], (t / TAU * 2)[None]), -1), _grid(nc + 1, ns))
    smooth_normals(p, 1e-4)
    if side < 0:
        p.scale(-1, 1, 1)
        p.uv[:, 1] += 5
    along = np.repeat(s, nc + 1)
    n = np.array([fbm(q[0] * 0.55 + side * 9, q[2] * 0.7, 4, 8) for q in p.pos])
    low = np.clip(-p.nrm[:, 1] * 1.3 + 0.35, 0, 1)
    pale = np.clip(low * 0.95 + n * 0.75 + 0.12 * along, 0, 1)
    m.add(p, "whale", C.white, wear=pale, glow=SKIN, sway=along, phase=1.0)
    lead = np.tile(np.exp(-((np.minimum(t, TAU - t)) / 0.5) ** 2), ns)
    return p, along, lead, pale


def hook(m):
    """the small fin far back on the spine"""
    nu, nv = 15, 9
    u, v = np.meshgrid(np.linspace(0, 1, nu), np.linspace(0, 1, nv))
    out = Part()
    h = 1.35 * v**0.85
    z = 9.4 + 3.6 * u * (1 - v) ** 0.8 + 2.9 * v**1.35 + 0.4 * u * v
    y = back(0.0, z) - 0.22 + h
    t = 0.30 * (1 - v) ** 0.7 * np.sqrt(np.maximum(u * (1 - u), 0)) * 2
    for sg in (1, -1):
        out.merge(Part(np.stack([t * sg, y, z], -1), np.zeros((nu * nv, 3)), np.stack([z, 0.5 + 0.02 * sg + 0 * z], -1), _grid(nu, nv, sg > 0)))
    smooth_normals(out, 1e-4)
    m.add(out, "whale", C.white, wear=0.0, glow=SKIN)


def eyes(m):
    z, y = EYE_AT
    for side in (1, -1):
        g = section(np.full(2000, z), np.linspace(0, 1, 2000) if True else 0)
        x = np.interp(y, g[:1000, 1], g[:1000, 0])
        n = norm(V(side * 0.93, 0.10, -0.34))
        at = V(side * x, y, z) - n * 0.10
        ball = sphere(0.33, 28, 16)
        ball.rot_x(np.pi / 2)                                    # its pole looks along +z
        ball.uv = ball.pos[:, :2] / 0.33 * 0.5 + 0.5
        ball.aim(n).at(at)
        m.add(ball, "whale", C.white, glow=EYE, shade=1.0)
        # heavy lids: two folds that meet in the corners, and a crease above
        f = Part()
        for lift, thick, top in ((0.235, 0.105, 1), (0.215, 0.09, -1), (0.44, 0.06, 1), (0.36, 0.05, -1)):
            q = np.linspace(-1, 1, 19)
            wide = 0.50 if lift < 0.3 else 0.62
            path = np.stack([q * wide, top * lift * (1 - q * q) ** 0.8, 0.255 - 0.30 * q * q - (0.05 if lift > 0.3 else 0)], 1)
            f.merge(tube(path, lambda k: thick * (0.35 + 0.65 * np.sin(np.pi * np.clip(k, 0.02, 0.98)) ** 0.6), 8, oval=(1, 1.2)))
        f.aim(n).at(at)
        f.uv = np.stack([f.pos[:, 2], np.full(f.count, 0.02)], 1)
        m.add(f, "whale", C.white, wear=0.12, glow=SKIN, shade=0.8)
        m.mark("eye_r" if side > 0 else "eye_l", at + n * 0.4, yaw=float(np.arctan2(-n[0], -n[2])))


def nostrils(m):
    z = -11.6
    guard = icosphere(3)
    guard.pos = guard.pos * [0.75, 0.34, 1.35]
    guard.pos[:, 1] *= 1 - 0.35 * ease(0.3, 1.3, guard.pos[:, 2])
    guard.at((0, float(back(0, z)) - 0.02, z - 0.3))
    smooth_normals(guard)
    guard.uv = np.stack([guard.pos[:, 2], np.full(guard.count, 0.5)], 1)
    m.add(guard, "whale", C.white, wear=0.0, glow=SKIN)
    for side in (1, -1):
        hole = icosphere(2)
        hole.pos = hole.pos * [0.085, 0.06, 0.52]
        hole.rot_y(side * 0.26).rot_x(0.12).at((side * 0.24, float(back(0, z)) + 0.27, z - 0.15))
        m.add(hole, "whale", C.white, glow=INSIDE, shade=0.12)
    m.mark("blow", (0, float(back(0, z)) + 0.4, z))


def knobs(m, parts):
    """the bumps on snout and chin, each with its one hair"""
    out = Part()
    spots = []
    for row, count in ((0.0, 9), (0.42, 9), (-0.42, 9)):
        for i in range(count):
            z = -21.8 + i * 1.02 + rng.uniform(-0.2, 0.2)
            x = row * WIDE(z) * 0.86 + rng.uniform(-0.12, 0.12)
            spots.append((x, z, 1))
    for i in range(22):
        side = 1 if i % 2 else -1
        z = -22.3 + (i // 2) * 0.75
        spots.append((side * 0.99, z, 0))
    for x, z, top in spots:
        r = rng.uniform(0.13, 0.22)
        if top:
            a = np.arccos(np.clip(x / max(WIDE(z) * blunt(z), 0.1), -1, 1)) / np.pi
        else:
            a = 1.93 if x > 0 else 1.07
        p, q, s = section(z, a), section(z + 0.05, a), section(z, a + 0.004)
        n = norm(np.cross(s - p, q - p))
        n = n if n @ (p - V(0, MOUTH(z), z + 1)) > 0 else -n
        b = icosphere(1)
        b.pos = b.pos * [r, r, r * 0.62]
        b.aim(n).at(p)
        b.uv = np.tile([z, a], (b.count, 1))
        out.merge(b)
        b.jaw = 0 if top else 1
    jaw = np.where(out.uv[:, 1] > 1, ease(CORNER + 0.6, CORNER - 3.4, out.pos[:, 2]), 0)
    m.add(out, "whale", C.white, wear=np.where(out.uv[:, 1] > 1, 0.35, 0.05), glow=SKIN, sway=jaw)


def barnacles(m, b, jaw, skin, fins, tail):
    """little limestone craters, thick in the places where water runs fast"""
    k = 6
    def crater(n):
        a = np.arange(n) * TAU / n
        ring = lambda r, z: np.stack([np.cos(a) * r, np.sin(a) * r, np.full(n, z)], 1)
        P = np.vstack([ring(1, -0.15), ring(0.60, 0.62), ring(0.40, 0.58), [[0, 0, 0.18]]])
        i = np.arange(n)
        j = (i + 1) % n
        f = [np.stack(q, 1) for q in ((i, j, n + j), (i, n + j, n + i), (n + i, n + j, 2 * n + j), (n + i, 2 * n + j, 2 * n + i), (2 * n + i, 2 * n + j, 0 * i + 3 * n))]
        return P, np.vstack(f), np.concatenate([np.full(n, 0.75), np.full(n, 1.0), np.full(n, 0.55), [0.18]])
    P0, F0, S0 = crater(k)
    sources = [(b.pos, b.nrm, jaw * (b.uv[:, 1] > 1), np.zeros(b.count), skin)]
    for p, along, lead, _ in fins:
        sources.append((p.pos, p.nrm, along, np.ones(p.count), lead > 0.35))
    sources.append((tail.pos, tail.nrm, np.zeros(tail.count), np.zeros(tail.count), np.abs(tail.pos[:, 0]) > 5.5))
    clusters = []
    pos, nrm = b.pos, b.nrm
    def pick(where, count, reach, each):
        c = np.flatnonzero(where)
        clusters.extend((0, i, reach * rng.uniform(0.6, 1.3), int(each * rng.uniform(0.5, 1.4))) for i in rng.choice(c, count))
    a = b.uv[:, 1]
    z = pos[:, 2]
    pick(skin & (z < -21) & (a > 1.25) & (a < 1.75), 6, 0.9, 26)                          # chin
    pick(skin & (z < -13) & (z > -21) & ((np.abs(a - 1.08) < 0.05) | (np.abs(a - 1.92) < 0.05)), 7, 0.6, 14)   # along the lips
    pick(skin & (z < -15) & (np.abs(a - 0.5) < 0.12), 4, 0.5, 14)                         # snout
    pick(skin & (z > -12) & (z < -9) & ((np.abs(a - 0.1) < 0.1) | (np.abs(a - 0.9) < 0.1)), 4, 0.6, 16)       # behind the eyes
    pick(skin & (z > -7) & (z < 12) & (a < 1) & (np.abs(a - 0.5) > 0.2), 9, 0.55, 12)     # flanks, below the island
    pick(skin & (z > -10) & (z < 8) & (a > 1.3) & (a < 1.7), 5, 0.6, 12)                  # belly
    pick(skin & (z > 9) & (z < 13) & (np.abs(a - 0.5) < 0.1), 2, 0.4, 9)
    for s in (1, 2):
        c = np.flatnonzero(sources[s][4] & (sources[s][2] > 0.2))
        clusters.extend((s, i, rng.uniform(0.25, 0.6), rng.integers(5, 13)) for i in rng.choice(c, 11))
    c = np.flatnonzero(sources[3][4])
    clusters.extend((3, i, 0.4, 7) for i in rng.choice(c, 5))
    out, way, rig, shade = Part(), [], [], []
    pp, nn, ii, base = [], [], [], 0
    for s, i, reach, each in clusters:
        P, N, W, R, _ = sources[s]
        n = norm(N[i])
        t = norm(np.cross(n, V(0.3, 0.5, 0.8)))
        u = np.cross(n, t)
        near = np.flatnonzero(((P - P[i]) ** 2).sum(1) < (reach * 2.2) ** 2)
        for _ in range(each):
            q = rng.normal(0, reach * 0.5, 2)
            g = P[i] + t * q[0] * 1.5 + u * q[1]
            d = ((P[near] - g) ** 2).sum(1)
            j = near[np.argsort(d)[:3]]
            w = 1 / (np.sort(d)[:3] + 1e-4)
            w /= w.sum()
            nj = norm((N[j] * w[:, None]).sum(0))
            g = g - nj * (((g - P[j]) @ nj) * w).sum()           # down onto the skin
            r = 0.055 + 0.13 * rng.uniform() ** 2.2 * np.exp(-(q @ q) / (reach * reach))
            tj = norm(np.cross(nj, V(0.3, 0.5, 0.8)))
            M = np.stack([tj, np.cross(nj, tj), nj], 1)
            T = rng.uniform(0, TAU)
            c0, s0 = np.cos(T), np.sin(T)
            L = P0 @ np.array([[c0, s0, 0], [-s0, c0, 0], [0, 0, rng.uniform(0.7, 1.2)]])
            pp.append((L * r) @ M.T + g)
            ii.append(F0 + base)
            base += len(P0)
            way.append(np.full(len(P0), W[i]))
            rig.append(np.full(len(P0), R[i]))
            shade.append(S0)
    q = Part(np.vstack(pp), np.zeros((base, 3)), np.zeros((base, 2)), np.vstack(ii))
    smooth_normals(q)
    q.uv = np.stack([q.pos[:, 2], q.pos[:, 0]], 1)
    m.add(q, "whale", C.white, wear=rng.uniform(0.3, 0.8, base // len(P0)).repeat(len(P0)), glow=BARNACLE, sway=np.concatenate(way), phase=np.concatenate(rig), shade=np.concatenate(shade))


def island(m):
    """moss, stones, two pines and a lantern, from the shoulders to where the tail begins"""
    K = "whale_isle"
    moss, dry, deep = hexcol(0x6C7A3C), hexcol(0x9A9558), hexcol(0x36452B)
    grown = lambda x, z: 0.62 - (np.abs(x) / (0.60 * WIDE(z))) ** 2.2 * 0.75 - (np.abs(z - 1.6) / 7.6) ** 3 + 0.72 * fbm(x * 0.42 + 2, z * 0.34, 4, 21)
    nx, nz = 60, 120
    X, Z = np.meshgrid(np.linspace(-3.9, 3.9, nx), np.linspace(-6.4, 9.8, nz))
    G = np.vectorize(grown)(X, Z)
    lump = np.vectorize(lambda x, z: fbm(x * 1.7, z * 1.7, 4, 33))(X, Z)
    clump = np.vectorize(lambda x, z: ridged(x * 0.9 + 3, z * 0.9, 3, 35))(X, Z)
    lift = ease(0, 0.42, G)
    Y = back(X, Z) + lift * (0.16 + 0.30 * np.clip(G, 0, 1) + 0.13 * lump + 0.10 * clump) - 0.10 * (1 - lift)
    p = Part(np.stack([X, Y, Z], -1), None, np.stack([X, Z], -1), _grid(nx, nz, True))
    keep = G.ravel()[p.idx].max(1) > 0.0
    p.idx = p.idx[keep]
    used, inv = np.unique(p.idx, return_inverse=True)
    q = Part(p.pos[used], np.zeros((len(used), 3)), p.uv[used], inv.reshape(-1, 3))
    smooth_normals(q)
    g, l = G.ravel()[used], (lump + clump * 0.6 - 0.3).ravel()[used]
    col = deep + (moss - deep) * np.clip(0.55 + l * 1.1, 0, 1)[:, None]
    col = col + (dry - col) * (0.55 * ease(0.30, 0.0, g) + 0.35 * ease(0.1, 0.5, l))[:, None]
    m.add(q, K, col, glow=MOSS, sway=0.0, shade=0.55 + 0.45 * ease(0, 0.3, g))
    top = lambda x, z: float(back(x, z) + ease(0, 0.42, grown(x, z)) * (0.16 + 0.30 * np.clip(grown(x, z), 0, 1)))

    def stone(x, z, r, flat, seed, sink=0.35):
        s = icosphere(3)
        k = np.array([1 + 0.42 * fbm(v[0] * 1.4 + seed, v[1] * 1.4 + v[2] * 1.7, 3, seed) for v in s.pos])
        s.pos = np.sign(s.pos) * np.abs(s.pos) ** 0.8 * k[:, None] * [r, r * flat, r * 0.85]
        s.rot_y(seed * 1.3).at((x, top(x, z) + r * flat * (1 - 2 * sink) * 0.8, z))
        smooth_normals(s)
        h = np.clip((s.pos[:, 1] - top(x, z)) / (r * flat * 1.5), 0, 1)
        grey = hexcol(0x7C7E76) * rng.uniform(0.8, 1.1)
        c = grey + (moss - grey) * (ease(0.35, 0.95, s.nrm[:, 1] + 0.35 * k - 0.35) * 0.75)[:, None]
        m.add(s, K, c, glow=STONE, shade=0.55 + 0.45 * h)
    for x, z, r, flat in ((1.75, -1.2, 0.85, 0.75), (2.35, -0.1, 0.45, 0.8), (1.2, -2.3, 0.32, 0.7), (-1.9, 3.0, 0.62, 0.8), (-2.2, 4.0, 0.3, 0.8), (1.5, 6.0, 0.42, 0.7),
                          (-0.9, -4.6, 0.36, 0.55), (0.9, -4.9, 0.28, 0.5), (0.2, 7.9, 0.3, 0.6)):
        stone(x, z, r, flat, int(abs(x * 31 + z * 17)) + 1)

    def pine(x, z, scale, seed, turn, tilt):
        T = pine_shape(seed, 6.5, tilt)
        t = Model("t")
        T.wood(t, hexcol(0x68533F), thinnest=0.016, sides=0.7, skip=2, height=6.5)
        r2 = np.random.default_rng(seed)
        count = 520
        at, _, _ = over_pads(T.pads, count, r2, seed=seed)
        _, w, o = T.pad_of(at)
        size = r2.uniform(0.17, 0.27, count) * 1.9
        part, along, which = tufts(at, size, 9, 0.085, norm(o * 0.5 + [0, 0.9, 0]), seed + 7)
        part.nrm = norm(part.nrm * 0.55 + o[which] * 0.75)
        tone = r2.uniform(0.72, 1.18, count)[which]
        shade = np.clip(0.66 + 0.40 * w[:, 1] + 0.16 * np.hypot(w[:, 0], w[:, 2]), 0.38, 1)[which] * (0.62 + 0.38 * along)
        a, b = hexcol(0x26382A), hexcol(0x72894E)
        t.add(part, "leaf", (a + (b - a) * along[:, None]) * tone[:, None], wear=along, glow=0.35, sway=np.clip(0.25 + 0.75 * part.pos[:, 1] / 6.5, 0, 1), phase=r2.uniform(0, 1, count)[which], shade=shade)
        cores(t, T, a * 0.62, size=0.72, level=1, seed=seed)
        for kind, look in (("bark", BARK), ("leaf", LEAF)):
            for q, c, aux, sh in t.bins[kind]:
                q.pos = q.pos * scale
                q.rot_y(turn).at((x, top(x, z) - 0.05, z))
                m.add(q, K, c, wear=aux[:, 0], glow=look, sway=aux[:, 2], phase=aux[:, 3], shade=sh)
    pine(1.45, 1.5, 0.50, 3, 0.7, 0.42)
    pine(-1.5, 4.9, 0.33, 5, 2.6, 0.5)

    # the lantern: someone set it here once, when this was still an island
    old = hexcol(0x8D8B80)
    lamp = V(-1.35, 0, -2.4)
    lamp[1] = top(lamp[0], lamp[2]) - 0.06
    rock = group(lathe([(0, 0), (0.30, 0), (0.33, 0.07), (0.27, 0.17), (0.17, 0.22), (0, 0.22)], 6, 0.3),
                 lathe([(0.115, 0.2), (0.10, 0.5), (0.125, 0.72), (0, 0.72)], 10),
                 lathe([(0, 0.7), (0.13, 0.7), (0.25, 0.80), (0.25, 0.86), (0, 0.86)], 6, 0.3),
                 lathe([(0, 1.10), (0.19, 1.10), (0.42, 1.14), (0.42, 1.17), (0.26, 1.27), (0.09, 1.37), (0, 1.38)], 6, 0.3),
                 lathe([(0, 1.36), (0.075, 1.38), (0.085, 1.46), (0.03, 1.55), (0, 1.56)], 10))
    for i in range(6):
        a = TAU * i / 6
        rock.merge(box(0.05, 0.26, 0.05).move(0, 0.98, 0.175).rot_y(a + np.pi / 6 * 0))
    rock.scale(0.95).rot_z(0.09).rot_x(-0.06).at(lamp)
    n = np.array([fbm(q[0] * 5, q[1] * 4 + q[2] * 5, 3, 3) for q in rock.pos])
    m.add(rock, K, old * (0.9 + 0.3 * n)[:, None] + (moss - old) * np.clip(ease(0.4, 0.9, rock.nrm[:, 1]) * 0.55 + n * 0.3, 0, 0.8)[:, None], glow=STONE)
    light = sphere(0.10, 10, 6).scale(0.95, 1.1, 0.95).at(lamp + V(-0.085, 0.94, -0.055))
    m.add(light, K, C.lamp, glow=LIGHT)
    m.mark("lantern", lamp + V(-0.085, 0.95, -0.055))

    # tufts of grass and small pale flowers
    at = []
    while len(at) < 230:
        x, z = rng.uniform(-3.2, 3.2), rng.uniform(-6, 9.5)
        if grown(x, z) > 0.12 and rng.uniform() < 0.35 + fbm(x, z, 2, 50):
            at.append((x, top(x, z) + 0.02, z))
    at = np.array(at)
    part, along, which = tufts(at, rng.uniform(0.18, 0.42, len(at)), 7, 0.045, np.tile([0, 1.0, 0], (len(at), 1)), 9, (0.5, 1.4))
    a, b = hexcol(0x3C4A25), hexcol(0xA3A463)
    m.add(part, K, a + (b - a) * along[:, None], wear=along, glow=LEAF, sway=along * 0.9, phase=rng.uniform(0, 1, len(at))[which], shade=0.55 + 0.45 * along)
    f = at[rng.choice(len(at), 46)] + rng.normal(0, 0.12, (46, 3)) * [1, 0, 1] + [0, 0.17, 0]
    part, along, which = leaves(np.repeat(f, 5, 0), np.full(46 * 5, 0.05), np.tile([0, 1.0, 0], (46 * 5, 1)), BLADE, 12, 0.5)
    m.add(part, K, hexcol(0xDDD8C4), wear=0.3, glow=LEAF, sway=0.5, shade=0.95)

    # what feet stand on: the back, coarsely, with moss, trunks, stones and lantern
    sx, sz = np.meshgrid(np.linspace(-0.97, 0.97, 15), np.linspace(-19.0, 17.5, 38))
    x = sx * WIDE(sz)
    y = np.vectorize(lambda x, z: top(x, z) if abs(x) < 3.9 and -6.4 < z < 9.8 else float(back(x, z)))(x, sz)
    walk = Part(np.stack([x, y, sz], -1), None, None, _grid(15, 38, True))
    solid = [walk.pos[walk.idx]]
    for q in (tube([(1.45, 2.5, 1.5), (1.75, 5.2, 1.3)], 0.16, 6), tube([(-1.5, 2.5, 4.9), (-1.6, 4.4, 4.8)], 0.12, 6), box(0.5, 1.4, 0.5).at(lamp + V(0, 0.7, 0)),
              box(1.3, 0.9, 1.1).at((1.75, top(1.75, -1.2) + 0.1, -1.2)), box(0.9, 0.7, 0.8).at((-1.9, top(-1.9, 3.0) + 0.05, 3.0))):
        solid.append(q.pos[q.idx])
    m.shapes.append({"type": "mesh", "tri": np.concatenate(solid).reshape(-1, 3)})


def whale():
    m = Model("whale")
    b, pale, jaw, skin = body(m)
    tail = flukes(m)
    fins = [fin(m, 1), fin(m, -1)]
    hook(m)
    eyes(m)
    nostrils(m)
    knobs(m, b)
    barnacles(m, b, jaw, skin, fins, tail)
    island(m)
    m.mark("seat", (0, float(back(0, -8.6)) + 0.02, -8.6))
    m.save(rays=56, far=5.0, floor=None)
    z = np.linspace(-23, 23, 24)
    b = blunt(z)
    print("const HULL: Array[Vector4] = [" + ", ".join(
        f"Vector4({WIDE(q) * k * ease(22.5, 20, q):.2f}, {MOUTH(q) + (TOP(q) - MOUTH(q)) * k:.2f}, {MOUTH(q) + (LOW(q) - MOUTH(q)) * k:.2f}, {MOUTH(q):.2f})" for q, k in zip(z, b)) + "]")


if __name__ == "__main__":
    whale()
