"""The sand manta, warden of the third world: 24 metres from wing tip to wing tip, worn smooth like sandstone.

    python3 manta.py && tools/dev.sh pack manta

It lies flat along y 0, nose at z -4.6, root of the tail at z +5, tip of the tail at z +19; shaders/manta.gdshaderinc bends it.
One material, `manta`. What the spare numbers of a vertex mean here:

    uv      metres above the underside, and how far from the front edge to the back edge, 0..1
    wear    0 back .. 1 belly      glow    part: skin, horn fin, tail, eye, mouth, in fifths      sway    how thin the flesh is"""
import numpy as np
from scipy.interpolate import PchipInterpolator

from kit import TAU, C, Model, Part, V, _grid, hexcol, norm, smooth_normals, sphere, tube
from noise import fbm

SKIN, HORN, TAIL, EYE, MOUTH = 0.0, 0.2, 0.4, 0.6, 0.8
SPAN = 12.0
HORN_AT, HORN_LONG = V(1.62, -0.02, -3.95), 3.0        # also in manta.gdshaderinc
INWARD = norm(V(-0.80, -0.60, 0.0))                    # the way the right horn curls, also there
EYE_AT = V(2.02, 0.10, -3.42)
SEAT_Z = -2.25


def line(*pairs):
    z, v = np.array(pairs, float).T
    f = PchipInterpolator(z, v)
    return lambda q: f(np.clip(q, z[0], z[-1]))


FRONT = line((0, -4.62), (0.8, -4.58), (1.4, -4.36), (1.9, -3.86), (2.5, -3.24), (3.3, -2.86), (4.6, -2.50), (6.4, -1.84), (8.2, -0.82), (9.8, 0.55), (11.0, 2.0), (11.7, 3.25), (12, 4.1))
REAR = line((0, 5.0), (0.55, 5.55), (0.95, 5.75), (1.35, 5.35), (1.8, 4.55), (2.8, 3.72), (4.6, 2.92), (6.6, 2.52), (8.4, 2.56), (10.0, 3.0), (11.2, 3.65), (12, 4.14))
OVER = line((0, 1.30), (0.9, 1.24), (1.8, 1.02), (2.8, 0.72), (4.2, 0.44), (6.2, 0.26), (8.8, 0.15), (11, 0.08), (12, 0.015))
UNDER = line((0, 0.86), (1.3, 0.80), (2.3, 0.58), (3.6, 0.32), (5.8, 0.15), (8.8, 0.08), (11, 0.05), (12, 0.015))


def ease(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def lump(x, z, ax, az, wx, wz):
    return np.exp(-(((x - ax) / wx) ** 2) - ((z - az) / wz) ** 2)


def bow(v, blunt):
    """height of a wing over its chord: round in front, thin behind, 1 at the highest"""
    a, b = blunt, 1.25
    top = a / (a + b)
    return np.maximum(v, 0) ** a * np.maximum(1 - v, 0) ** b / (top**a * (1 - top) ** b)


def sheet(x, v, up):
    """a point of the back (up) or the belly over |x| and the share v of the chord"""
    x, v = np.broadcast_arrays(np.asarray(x, float), np.asarray(v, float))
    f, r = FRONT(x), REAR(x)
    z = f + (r - f) * v
    head = ease(2.1, 1.2, x)
    blunt = 0.62 - 0.26 * head
    if up:
        y = OVER(x) * bow(v, blunt)
        body = ease(0.0, 0.12, v) * ease(1.0, 0.8, v)
        y = y + body * (0.13 * np.exp(-((x / 0.24) ** 2)) * ease(-1.6, 0.4, z) * ease(5.4, 3.0, z)     # the spine
                        + 0.17 * lump(x, z, 2.05, -0.5, 0.95, 1.9) - 0.10 * lump(x, z, 0.95, 0.9, 0.45, 2.0)   # shoulders, and the hollows beside the spine
                        - 0.15 * lump(x, z, 0, SEAT_Z, 0.62, 0.50) + 0.07 * lump(x, z, 0, SEAT_Z - 1.0, 0.75, 0.34)      # where one sits, and a fold to hold on to
                        + 0.10 * np.abs(np.sin(x * 1.9 + 0.7)) * ease(2.6, 4.0, x) * ease(10, 5, x) * np.sin(np.pi * v) ** 2 * 0.6)          # rays under the skin
        y = y + 0.20 * lump(x, z, 1.95, -3.36, 0.42, 0.55)
    else:
        y = -UNDER(x) * bow(v, blunt)
        y = y - 0.10 * lump(x, z, 1.95, -3.4, 0.4, 0.5)
    m = np.clip(1 - (x / 1.32) ** 2, 0, 1)             # the wide mouth in front
    gap = 0.12 * m * np.exp(-v / 0.03)
    y = y + (gap if up else -gap)
    return np.stack([x, y, z], -1)


def back(x, z):
    """height of the back over (x, z)"""
    x = abs(x)
    f, r = float(FRONT(x)), float(REAR(x))
    return float(sheet(x, np.clip((z - f) / (r - f), 0, 1), True)[1])


def disc(m):
    u = np.linspace(-1, 1, 173)
    X = SPAN * np.sign(u) * (0.72 * np.abs(u) + 0.28 * np.abs(u) ** 1.9)
    v = np.linspace(0, 1, 49) ** 1.35
    v = np.sort(np.concatenate([[0.0, 0.0008, 0.004, 0.012], v[2:]]))
    xx, vv = np.meshgrid(X, v)
    top, low = sheet(np.abs(xx), vv, True), sheet(np.abs(xx), vv, False)
    for s in (top, low):
        s[..., 0] = xx
    inside = np.clip(1 - (xx[0] / 1.32) ** 2, 0, 1) > 0
    deep = 0.75 * np.clip(1 - (xx[0] / 1.32) ** 4, 0, 1)
    for s, k in ((top, 1), (low, -1)):                 # the lips turn in, and it is dark behind them
        s[0, :, 2] += deep
        s[0, :, 1] = np.where(inside, k * 0.05, s[0, :, 1])
    thick = top[..., 1] - low[..., 1]
    n = np.array([fbm(a * 0.45, b * 0.5, 4, 21) for a, b in zip(xx.ravel(), top[..., 2].ravel())]).reshape(xx.shape)
    out = Part()
    for s, up in ((top, True), (low, False)):
        uv = np.stack([thick if up else np.zeros_like(thick), vv], -1)
        out.merge(Part(s, np.zeros_like(s), uv, _grid(len(X), len(v), up)))
    e = out.pos[out.idx]
    out.idx = out.idx[np.linalg.norm(np.cross(e[:, 1] - e[:, 0], e[:, 2] - e[:, 0]), axis=1) > 1e-9]
    smooth_normals(out, 1e-4)
    belly = np.concatenate([np.zeros(xx.size), np.clip(1.15 - 0.9 * ease(9.5, 12, np.abs(xx)) - 0.8 * ease(0.86, 1.0, vv) + 0.3 * n, 0, 1).ravel()])
    part = np.where(np.concatenate([(np.arange(len(v))[:, None] < 1) & inside[None], (np.arange(len(v))[:, None] < 1) & inside[None]]).ravel(), MOUTH, SKIN)
    thin = np.tile(np.clip(1 - thick / 0.55, 0, 1).ravel(), 2)
    crest, dark, cream = hexcol(0xD0A67E), hexcol(0x8A5A41), hexcol(0xE6D5B8)
    band = (0.5 + 0.5 * np.sin(vv * 34 + n * 5)).ravel()[:, None]
    col = np.vstack([crest * band + dark * (1 - band), np.broadcast_to(cream, (xx.size, 3))])
    m.add(out, "manta", col, wear=belly, glow=part, sway=thin, shade=np.where(part == MOUTH, 0.15, 1.0))


def tail(m):
    z = np.concatenate([np.linspace(3.9, 6, 8)[:-1], np.linspace(6, 19, 60)])
    k = np.clip((z - 5) / 14, 0, 1)
    r = 0.40 * (1 - ease(3.9, 6.5, z)) + 0.17 * (1 - k) ** 0.8 + 0.016
    lift = 0.16 * (1 - ease(3.9, 8, z))
    path = np.stack([np.zeros_like(z), lift, z], 1)
    p = tube(path, r, 12)
    base = np.interp(p.pos[:, 2], z, lift - r)
    p.uv = np.stack([p.pos[:, 1] - base, 0.5 + 0.4 * np.interp(p.pos[:, 2], z, k)], 1)
    n = np.array([fbm(a * 1.4, b * 0.6, 3, 8) for a, b in zip(p.pos[:, 0], p.pos[:, 2])])
    m.add(p, "manta", hexcol(0x8A5A41), wear=np.clip(0.35 - p.nrm[:, 1] * 1.2 + n * 0.4, 0, 1) * (1 - 0.7 * np.interp(p.pos[:, 2], z, k)), glow=TAIL, sway=0.1)
    # the little fin where the tail begins, and three worn spikes behind it
    fin = Part()
    for at, high, long in ((4.55, 0.62, 1.25), (6.4, 0.20, 0.42), (7.15, 0.15, 0.34), (7.8, 0.11, 0.28)):
        nu, nv = 13, 7
        u, v = np.meshgrid(np.linspace(0, 1, nu), np.linspace(0, 1, nv))
        zz = at + long * (u * (1 - v) ** 0.8 + 0.72 * v**1.3)
        yy = 0.10 + high * v**0.8 + (0.18 if at < 5 else 0.05)
        t = 0.13 * high / 0.62 * (1 - 0.75 * v) * np.sqrt(np.maximum(u * (1 - u), 0)) * 2
        for sg in (1, -1):
            fin.merge(Part(np.stack([t * sg, yy, zz], -1), np.zeros((nu * nv, 3)), np.stack([yy + 0.2, 0.5 + 0 * u], -1), _grid(nu, nv, sg > 0)))
    smooth_normals(fin, 1e-4)
    m.add(fin, "manta", hexcol(0x8A5A41), wear=0.0, glow=TAIL, sway=0.3)


def horns(m):
    """drawn straight out; the shader rolls them up"""
    ns, seg = 34, 20
    s = np.linspace(0, 1, ns)
    t = np.linspace(0, TAU, seg + 1)
    broad = norm(V(0.60, -0.80, 0))
    rows = []
    for q in s:
        w = 0.60 * (1 + 0.30 * np.sin(q * np.pi) - 0.50 * q) * np.sqrt(max(1 - (max(q - 0.80, 0) / 0.203) ** 2, 0.0))
        fat = 0.20 * (1 - 0.72 * q) * np.sqrt(max(1 - q**6, 0.0)) + 0.004
        root = ease(0.22, 0.0, q)
        w, fat = w * (1 + 0.1 * root), fat * (1 + 1.4 * root)
        c, d = np.cos(t), np.sin(t)
        rows.append(HORN_AT + V(0, 0, 0.35 - q * (HORN_LONG + 0.35)) + broad * (c * w)[:, None] - INWARD * (d * fat)[:, None])
    P = np.array(rows)
    for side in (1, -1):
        p = Part(P, np.zeros_like(P), np.stack(np.broadcast_arrays(np.full(seg + 1, 0.9)[None], s[:, None]), -1), _grid(seg + 1, ns))
        smooth_normals(p, 1e-4)
        if (p.nrm * (p.pos - np.repeat(P.mean(1), seg + 1, 0))).sum() < 0:
            p.invert()
        inner = np.clip(np.tile(-np.sin(t), ns) * 1.4, 0, 1)
        if side < 0:
            p.scale(-1, 1, 1)
        m.add(p, "manta", lambda q: hexcol(0xA87A5A), wear=inner * 0.75, glow=HORN, sway=np.repeat(s, seg + 1) * 0.7)


def eyes(m):
    for side in (1, -1):
        n = norm(V(side * 0.90, 0.30, -0.42))
        at = EYE_AT * [side, 1, 1]
        ball = sphere(0.25, 26, 16)
        ball.rot_x(np.pi / 2)
        ball.uv = ball.pos[:, :2] / 0.25 * 0.5 + 0.5
        ball.aim(n).at(at)
        m.add(ball, "manta", hexcol(0x6B4A22), glow=EYE)
        f = Part()
        for lift, thick, top in ((0.185, 0.085, 1), (0.175, 0.075, -1), (0.33, 0.055, 1)):
            q = np.linspace(-1, 1, 19)
            wide = 0.37 if lift < 0.3 else 0.47
            path = np.stack([q * wide, top * lift * (1 - q * q) ** 0.8, 0.185 - 0.24 * q * q - (0.05 if lift > 0.3 else 0)], 1)
            f.merge(tube(path, lambda k: thick * (0.35 + 0.65 * np.sin(np.pi * np.clip(k, 0.02, 0.98)) ** 0.6), 8, oval=(1, 1.2)))
        f.aim(n).at(at)
        f.uv = np.tile([1.0, 0.1], (f.count, 1))
        m.add(f, "manta", hexcol(0x8A5A41), wear=0.1, glow=SKIN, shade=0.85)
        m.mark("eye_r" if side > 0 else "eye_l", at + n * 0.25, yaw=float(np.arctan2(-n[0], -n[2])))


def walk(m):
    """what feet stand on: the back, coarsely"""
    x = SPAN * 0.985 * np.linspace(-1, 1, 37)
    v = np.linspace(0.015, 0.985, 15)
    xx, vv = np.meshgrid(x, v)
    p = sheet(np.abs(xx), vv, True)
    p[..., 0] = xx
    q = Part(p, None, None, _grid(len(x), len(v), True))
    m.shapes.append({"type": "mesh", "tri": q.pos[q.idx].reshape(-1, 3)})


def manta():
    m = Model("manta")
    disc(m)
    tail(m)
    horns(m)
    eyes(m)
    walk(m)
    m.mark("seat", (0, back(0, SEAT_Z) + 0.01, SEAT_Z))
    m.save(rays=48, far=2.5, floor=None)
    print("const UNDER: Array[float] = [" + ", ".join(f"{q:.2f}" for q in UNDER(np.linspace(0, SPAN, 13)) * 0.93) + "]")

if __name__ == "__main__":
    manta()
