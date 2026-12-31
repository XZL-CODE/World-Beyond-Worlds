"""World 5, Inkcloud Heights: what people, blots and tortoises own there. Everything has been drawn with a brush and knows it.

    python3 tools/bake/inkcloud_props.py [name ...]      then: tools/dev.sh pack name ...

The manner of this world: large plain areas of paper white, one black stroke for a roof, posts pulled in one go and a little bent.
Lines swell where the brush was pressed and thin out where it was lifted. Buildings are drawn in the frame At of isles_buildings."""
import sys

import numpy as np

from kit import C, TAU, V, Model, Part, box, curve, hexcol, icosphere, lathe, norm, rot, smooth_normals, sphere, tube
from common_props import cloud, ease, seat_stone, surface
from isles_buildings import At, K, age, basket, block, broom, bucket, build, face_out, firewood, jar, panel, sheet, tone
from inkcloud_plants import hanging
from noise import gnoise

PI = np.pi
INK, SOOT, WASH, MIST = hexcol(0x24262A), hexcol(0x3A3E43), hexcol(0x666D70), hexcol(0xA7A79F)       # one ink, more and more water
PAPER, SILK, OLD = hexcol(0xEAE4D5), hexcol(0xD6CDB8), hexcol(0xC2B69B)
AZURITE, MALACHITE, OCHRE = hexcol(0x4C6F88), hexcol(0x66907A), hexcol(0xA98A5E)
CINNABAR = hexcol(0xC8321E)
FLAME = (1.0, 0.70, 0.40)


# ---------------------------------------------------------------- the brush


def bone(t):
    """pressed, pulled, pressed again: the level stroke"""
    return 0.66 + 0.40 * np.exp(-((t - 0.06) / 0.13) ** 2) + 0.34 * np.exp(-((t - 0.95) / 0.11) ** 2) - 0.3 * np.exp(-(t / 0.02) ** 2) - 0.25 * np.exp(-((1 - t) / 0.015) ** 2)


def lift(t):
    """pressed at once, then slowly lifted to a point"""
    return np.clip((1 - t) ** 0.8 * (0.75 + 0.45 * np.exp(-((t - 0.1) / 0.16) ** 2)) - 0.35 * np.exp(-(t / 0.02) ** 2), 0.03, 2)


def leaf(t):
    """a point, a belly, a point"""
    return np.clip(np.sin(PI * np.clip(t, 0, 1)) ** 0.7, 0.03, 1)


def even(t):
    return np.ones_like(np.asarray(t, float))


def stroke(at, path, r, how=bone, color=INK, dry=0.35, wet=0.0, flat=(1, 1), up=None, seg=6, per=5, sway=0.0, kind="inkbrush"):
    """one pull of the brush, as a body: thick where it was pressed"""
    P = curve(path, per) if per > 1 else np.asarray(path, float)
    at.add(tube(P, lambda t: float(r * how(np.float64(t))), seg, oval=flat, up=up), kind, color, wear=dry, glow=wet, sway=sway, phase=float(np.abs(P).sum() * 0.37 % 1))


def lick(at, path, w, normal, how=leaf, color=INK, dry=0.4, wet=0.0, per=6, sway=0.0, phase=None, kind="inkbrush", off=0.004):
    """one pull of the brush, flat on a surface that looks along `normal` (one direction, or one per point of the path)"""
    P = curve(path, per) if per > 1 else np.asarray(path, float)
    N = np.broadcast_to(np.asarray(normal, float), P.shape)
    T = np.gradient(P, axis=0)
    S = norm(np.cross(T, N))
    t = np.linspace(0, 1, len(P))
    q = (w * how(t))[:, None] / 2
    P = P + N * off
    p = sheet(np.stack([P - S * q, P + S * q]), lambda _: np.tile(N, (2, 1)))
    k = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    p.uv = np.concatenate([np.stack([k, -q[:, 0]], 1), np.stack([k, q[:, 0]], 1)])
    at.add(p, kind, color, wear=dry, glow=wet, sway=sway, phase=float(np.abs(P).sum() * 0.37 % 1) if phase is None else phase)


def curl(c, r, turns=1.3, a0=0.0, hand=1, n=18, shrink=0.8):
    """points of a spiral in the xy plane that winds in to its middle"""
    t = np.linspace(0, 1, n)
    a = a0 + hand * t * turns * TAU
    q = r * (1 - shrink * t)
    return np.stack([c[0] + np.cos(a) * q, c[1] + np.sin(a) * q, np.full(n, c[2])], 1)


def seal(at, x, y, z, s=0.2, turn=0.04):
    """a painter's red square: the only vermilion that may stand on a wall"""
    f = lambda p: p.rot_z(turn).move(x, y, z)
    at.add(f(box(s, s, 0.012, r=0.004)), "cinnabar", CINNABAR, wear=0.8)
    for pts in ([(-0.3, 0.3), (0.3, 0.3)], [(0, 0.3), (0, -0.32)], [(-0.3, -0.02), (-0.3, -0.32), (0.3, -0.32), (0.3, -0.02)]):
        q = np.array([(a * s, b * s, 0.0075) for a, b in pts])
        for a, b in zip(q[:-1], q[1:]):
            d = b - a
            w = box(abs(d[0]) + s * 0.07, abs(d[1]) + s * 0.07, 0.003).at((a + b) / 2)
            at.add(f(w), "inkpaper", PAPER)


def inked(m, wash=0.45, kinds=("wood", "rope", "paint", "stone", "metal", "plaster", "tile")):
    """things borrowed from the isles, drawn over again with this world's brush: hardly any colour, no grain of wood"""
    if "paper" in m.bins:
        m.bins.setdefault("inkpaper", []).extend(m.bins.pop("paper"))
    for kind in kinds:
        for p, col, aux, shade in m.bins.pop(kind, []):
            grey = (col @ [0.21, 0.72, 0.07])[:, None] * V(0.98, 1.0, 1.02)
            aux = aux.copy()
            aux[:, 0], aux[:, 1] = 0.25, 0.0
            m.bins.setdefault("inkbrush", []).append((p, grey + (col - grey) * wash, aux, shade))
    return m


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def egg(P, c, r, turn=None):
    """distance to an ellipsoid, near enough"""
    q = P - V(*c)
    if turn is not None:
        q = q @ turn
    r = V(*r)
    k0, k1 = np.linalg.norm(q / r, axis=1), np.linalg.norm(q / r**2, axis=1)
    return k0 * (k0 - 1) / np.maximum(k1, 1e-9)


def limb(P, points, radii):
    """distance to a bent limb of changing thickness"""
    out = np.full(len(P), 1e9)
    for a, b, ra, rb in zip(points[:-1], points[1:], radii[:-1], radii[1:]):
        a, b = V(*a), V(*b)
        d = b - a
        t = np.clip((P - a) @ d / (d @ d), 0, 1)
        out = np.minimum(out, np.linalg.norm(P - a - t[:, None] * d, axis=1) - (ra + (rb - ra) * t))
    return out


def grain_uv(p, axis=1):
    """uvs for a carved thing: the brush was pulled along `axis`"""
    o = [k for k in range(3) if k != axis]
    p.uv = np.stack([p.pos[:, axis], p.pos[:, o[0]] * 0.7 + p.pos[:, o[1]] * 0.8], 1)
    return p


# ---------------------------------------------------------------- how houses are drawn


class Sweep:
    """A roof in one sweep: steep under the ridge, nearly level at the eaves, both ends of it flung up, the right one further.
    left, right: how far it reaches at the ridge. run: from the ridge to the eave. tail: how high the right end flies"""

    def __init__(self, left, right, run, y0, ye, tail=0.7, sag=0.10):
        self.left, self.right, self.run, self.y0, self.ye, self.tail, self.sag = left, right, run, y0, ye, tail, sag

    def p(self, u, v, side=1, off=0.0):
        """u along the ridge -1..1, v from the ridge 0 to the eave 1, side +1 front, -1 back"""
        u, v = np.broadcast_arrays(np.asarray(u, float), np.asarray(v, float))

        def f(u, v):
            x = -self.left + (self.left + self.right) * (u + 1) / 2 + u * np.abs(u) ** 3 * 0.22 * v
            up = np.where(u > 0, self.tail, self.tail * 0.55) * np.abs(u) ** 3.2 * (1.0 - 0.45 * v)
            y = self.ye + (self.y0 - self.ye) * (0.68 * np.maximum(1 - v, 0) ** 1.9 + 0.32 * (1 - v)) + up - self.sag * (1 - u * u) * (1 - 0.6 * v)
            return np.stack([x, y, side * self.run * v], -1)
        q = f(u, v)
        if off:
            e = 1e-3
            n = norm(np.cross(f(u, v + e) - f(u, v - e), f(u + e, v) - f(u - e, v)))
            q = q + n * np.sign(n[..., 1:2]) * off
        return q

    def u(self, x):
        return np.clip((np.asarray(x, float) + self.left) / (self.left + self.right) * 2 - 1, -1, 1)

    def y(self, x, z):
        return self.p(self.u(x), np.clip(abs(z) / self.run, 0, 1), np.sign(z) or 1)[..., 1]


def swept_roof(at, s, rng, gap=0.36, color=WASH, rafters=0.7):
    """the roof itself: a grey wash, black strokes let run down it, one great stroke for the ridge and one for every edge"""
    u, v = np.linspace(-1, 1, 21), np.linspace(0, 1, 9)
    for side in (1, -1):
        q = np.array([s.p(u, t, side) for t in v])
        d = np.repeat(v[:, None] * s.run * 1.2, 21, 1)
        fade = np.repeat((0.42 + 0.75 * v ** 1.4)[:, None], 21, 1).ravel()[:, None]
        p = sheet(q, (0, 1, side * 0.4), np.stack([d, q[..., 0]], -1))
        at.add(p, "inkbrush", np.clip(color * fade, 0, 0.8), wear=0.35)
        low = np.array([s.p(u, t, side, -0.13) for t in v])
        at.add(sheet(low, (0, -1, 0), np.stack([q[..., 0], d], -1)), "inkbrush", WASH * 0.7, wear=0.25)
        n = int(round((s.left + s.right) / gap))
        for i in range(n):
            uu = -0.975 + 1.95 * i / (n - 1) + rng.normal(0, 0.004)
            a, b = 0.03, rng.choice([1.0, 1.0, 0.98, rng.uniform(0.6, 0.9)])
            t = np.linspace(a, b, 8)
            stroke(at, s.p(uu + 0.004 * np.sin(t * 7 + i), t, side, 0.018), 0.062 * rng.uniform(0.75, 1.25), lift if b < 0.95 else (lambda t: 0.85 + 0.35 * t**3), tone(rng, SOOT, 0.35), 0.55,
                   flat=(0.62, 1), up=(0, 1, side * 0.5), seg=5, per=1)
        e = np.linspace(-1, 1, 17)
        stroke(at, s.p(e, 1.0, side, -0.05), 0.085, bone, INK, 0.45, up=(0, 1, 0), per=2)
        for k in np.arange(-0.9, 0.95, rafters * 2 / (s.left + s.right)):
            stroke(at, s.p(k, np.linspace(0.25, 0.97, 4), side, -0.17), 0.042, even, SOOT, 0.3, seg=4, per=1)
        for k in (-1, 1):
            t = np.linspace(-0.02, 1.03, 9)
            stroke(at, s.p(k * 1.0, t, side, -0.04), 0.10, lambda t: 0.75 + 0.55 * t**2 - 0.5 * np.exp(-((1 - t) / 0.03) ** 2), INK, 0.4, per=2)
        top = np.stack([q[0], low[0]])
        block(at.m, coarse_roof(at, s, side), both=True)
    r = s.p(np.linspace(-1, 1, 15), 0.0)
    ends = r.copy()
    ends[0] += V(-0.35, 0.16, 0)
    ends[-1] += V(0.55, 0.34, 0)
    at.add(sheet(np.stack([r + V(0, 0.13, 0.09), r + V(0, -0.02, 0.15)]), (0, 0, 1)), "inkbrush", PAPER)
    at.add(sheet(np.stack([r + V(0, 0.13, -0.09), r + V(0, -0.02, -0.15)]), (0, 0, -1)), "inkbrush", PAPER)
    stroke(at, ends + V(0, 0.19, 0), 0.17, lambda t: 0.62 + 0.55 * np.exp(-((t - 0.16) / 0.14) ** 2) + 0.35 * np.exp(-((t - 0.8) / 0.14) ** 2) - 0.6 * np.clip((t - 0.86) / 0.14, 0, 1) ** 1.3 - 0.45 * np.exp(-(t / 0.035) ** 2),
           INK, 0.3, flat=(0.9, 1), up=(0, 1, 0), seg=8, per=4)


def coarse_roof(at, s, side):
    """a few triangles in the model's own axes, to stand on"""
    q = np.array([s.p(np.linspace(-1, 1, 7), t, side, 0.03) for t in np.linspace(0, 1, 4)])
    return sheet([[at.point(b) for b in a] for a in q], (0, 1, 0))


def white_wall(s, half, foot, top, holes=(), cover=None, step=0.42, damp=0.5):
    """bare paper with a breath of ink where it stands on the ground. cover(x): height of the roof over it"""
    def paint(p):
        k = 0.55 * np.exp(-(p[:, 1] - foot) / 0.28) + 0.10 * np.sin(p[:, 0] * 1.7 + p[:, 2] + half) * np.exp(-(p[:, 1] - foot) / 0.9)
        return PAPER * (1 - np.clip(k * damp, 0, 0.6))[:, None]
    p = panel((-half, half), (foot, top), holes, step=step)
    s.add(p, "inkbrush", paint)
    if cover:
        X = np.linspace(-half, half, int(2 * half / step) + 1)
        y = np.array([max(cover(x), top) for x in X])
        s.add(sheet(np.stack([np.stack([X, np.full_like(X, top), 0 * X], -1), np.stack([X, y, 0 * X], -1)]), (0, 0, 1)), "inkbrush", PAPER * 0.93)


def bent_post(at, x, z, y0, y1, r=0.085, seed=0, foot=True, lean=(0, 0), solid=True):
    """a post pulled in one go: it bows a little and swells at both ends"""
    rng = np.random.default_rng(int(abs(x * 97 + z * 31 + seed)) + 5)
    a, b = rng.uniform(-0.05, 0.05, 2), rng.uniform(-0.05, 0.05, 2)
    t = np.linspace(0, 1, 6)
    line = np.stack([x + a[0] * np.sin(t * PI) + b[0] * np.sin(t * TAU) * 0.6 + lean[0] * t, y0 + (y1 - y0) * t, z + a[1] * np.sin(t * PI) + b[1] * np.sin(t * TAU) * 0.6 + lean[1] * t], 1)
    stroke(at, line, r, lambda t: 0.78 + 0.32 * np.exp(-(t / 0.12) ** 2) + 0.30 * np.exp(-((1 - t) / 0.13) ** 2), INK, 0.45, seg=8, per=2)
    if foot:
        at.add(lathe([(0, 0), (r * 1.9, 0), (r * 2.2, 0.07), (r * 1.7, 0.15), (0, 0.16)], 10, 0.8).move(x, y0 - 0.03, z), "inkbrush", MIST, wear=0.1)
    if solid:
        at.post((x, y0, z), r * 1.15, y1 - y0)


def ink_window(s, x, y, w, h, rng, glow=0.55, light=0.0, bars=3, deep=0.05):
    """paper behind a few strokes that overshoot their corners. deep: how far it lies behind the wall, below 0 where the wall has no hole"""
    s.add(sheet([[(x - w / 2, y, -deep), (x + w / 2, y, -deep)], [(x - w / 2, y + h, -deep), (x + w / 2, y + h, -deep)]], (0, 0, 1)), "inkpaper", SILK, glow=glow, phase=rng.uniform())
    for k in (0, 1):
        stroke(s, [(x - w / 2 - 0.12, y + k * h + rng.uniform(-0.01, 0.02), 0.01), (x, y + k * h - 0.01, 0.015), (x + w / 2 + 0.13, y + k * h + 0.025, 0.01)], 0.047, bone, INK, 0.35, per=5)
        stroke(s, [(x + (k - 0.5) * w, y + h + 0.05, 0.0), (x + (k - 0.5) * w + 0.012, y + h / 2, 0.0), (x + (k - 0.5) * w, y - 0.05, 0.0)], 0.04, bone, INK, 0.35, per=5)
    for i in range(1, bars + 1):
        xx = x - w / 2 + w * i / (bars + 1)
        stroke(s, [(xx, y + h, 0.02 - deep), (xx + rng.uniform(-0.01, 0.01), y + h / 2, 0.02 - deep), (xx, y, 0.02 - deep)], 0.018, bone, SOOT, 0.3, seg=5, per=3)
    stroke(s, [(x - w / 2, y + h * 0.62, 0.025 - deep), (x + w / 2, y + h * 0.63, 0.025 - deep)], 0.018, bone, SOOT, 0.3, seg=5, per=3)
    if light:
        s.lamp("window", (x, y + h * 0.45, 0.5), color=FLAME, energy=light, reach=5.0)


def moon_window(s, x, y, r, rng, glow=0.55, light=0.0):
    """a round window: the wall is not cut, the paper lies in a ring drawn with one turn of the brush"""
    a = np.linspace(0, TAU, 33)
    disc = Part([(x, y, 0.02)] + [(x + np.cos(k) * r, y + np.sin(k) * r, 0.02) for k in a], np.tile([0, 0, 1], (34, 1)), [(0, 0)] + [(np.cos(k) * r, np.sin(k) * r) for k in a], [(0, i, i + 1) for i in range(1, 33)])
    s.add(face_out(disc), "inkpaper", SILK, glow=glow, phase=0.3)
    enso(s, (x, y, 0.035), r, 0.065, a0=2.2)
    for dx in (-0.34, 0.36):  # a sprig of bamboo instead of bars
        k = np.sqrt(1 - dx * dx) * r
        stroke(s, [(x + dx * r, y - k, 0.04), (x + dx * r * 1.12, y, 0.045), (x + dx * r * 0.9, y + k, 0.04)], 0.017, bone, SOOT, 0.3, seg=5)
    k = np.sqrt(1 - 0.09) * r
    stroke(s, [(x - k, y - 0.3 * r, 0.05), (x, y - 0.27 * r, 0.055), (x + k, y - 0.3 * r, 0.05)], 0.018, bone, SOOT, 0.3, seg=5)
    if light:
        s.lamp("window", (x, y, 0.6), color=FLAME, energy=light, reach=5.0)


def enso(at, c, r, w, a0=2.0, over=0.10, color=INK, deep=0.5, seg=8, n=56):
    """a circle in one breath: heavy where it begins, dry and thin where it ends"""
    t = np.linspace(0, 1, n)
    a = a0 - t * TAU * (1 + over)
    q = r * (1 + 0.035 * np.clip((t - 0.8) / 0.2, 0, 1)) + 0.012 * r * np.sin(t * 9)
    P = np.stack([c[0] + np.cos(a) * q, c[1] + np.sin(a) * q, np.full(n, c[2]) + w * 0.35 * np.clip((t - 0.9) * 9, 0, 1)], 1)
    how = lambda t: np.interp(t, [0, 0.012, 0.06, 0.3, 0.55, 0.8, 0.95, 1], [0.15, 0.8, 1.35, 0.95, 1.15, 0.75, 0.5, 0.12])
    stroke(at, P, w, how, color, 0.55, flat=(1, deep) if deep != 1 else (1, 1), up=(0, 0, 1), seg=seg, per=1)


def rock_foot(at, rx, rz, top, seed, deep=-2.4, jut=0.12, n=72, solid=True):
    """the rock a thing stands on: level on top, broken into upright faces below"""
    a = np.linspace(0, TAU, n + 1)
    c, s = np.cos(a), np.sin(a)
    edge = np.array([1 + jut * gnoise(np.cos(k) * 1.6 + seed, np.sin(k) * 1.6, seed) for k in a])
    facet = np.array([gnoise(np.floor((k % TAU) / TAU * 15) * 1.7 + 0.5, 0.4 + seed, seed + 1) for k in a]) * 0.09
    facet[-1], edge[-1] = facet[0], edge[0]
    k = (np.abs(c) ** 2.6 + np.abs(s) ** 2.6) ** (-1 / 2.6)
    rows = [(0.0, top, 0), (0.55, top, 0), (0.93, top, 0), (0.975, top - 0.015, 0.4), (1.0, top - 0.09, 1), (1.03, top * 0.45, 1.2), (1.10, 0.02, 1.4), (1.07, -0.35, 1.2), (1.18, -1.0, 1.5), (1.26, deep, 1.6)]
    q = np.array([np.stack([c * k * rx * f * (1 + (edge - 1) * min(f * 1.4, 1) + facet * w * 0.8), np.full(n + 1, y) + 0.05 * w * facet * 5, s * k * rz * f * (1 + (edge - 1) * min(f * 1.4, 1) + facet * w * 0.8)], -1) for f, y, w in rows])
    p = sheet(q, lambda p: p * [1, 0, 1] + V(0, 1.5, 0))
    at.add(smooth_normals(p, 1e-4), "inkrock", np.full(3, 1.15))
    if solid:
        t = sheet(np.array([[at.point(b) for b in r[::6]] for r in q[[0, 3, 5, 8, 9]]]), lambda p: (p - at.p) * [1, 0, 1] + V(0, 1.5, 0))
        block(at.m, t)


def treads(at, w, top, n, rng, tread=0.32):
    """flat stones up to `top`, coming towards the viewer from z = 0; feet get a ramp"""
    for i in range(n):
        y = top * (n - i) / (n + 1)
        p = box(w * rng.uniform(0.94, 1.08), 0.7, tread + 0.08, 0.05, grain=0).rot_y(rng.uniform(-0.03, 0.03)).move(rng.uniform(-0.04, 0.04), y - 0.35, (i + 0.5) * tread)
        at.add(p, "inkbrush", tone(rng, MIST, 0.12), wear=0.2)
    l = tread * n + 0.3
    a = np.arctan2(top, l)
    at.solid((0, top / 2 - 0.1 * np.cos(a), l / 2 - 0.1 * np.sin(a)), (w, 0.2, np.hypot(top, l)), 0.0, a)


def boards(at, x0, x1, z0, z1, y, rng, wide=0.34, color=OLD):
    """a floor of broad pale boards that run along x"""
    n = max(2, round((z1 - z0) / wide))
    for i in range(n):
        z = z0 + (i + 0.5) * (z1 - z0) / n
        at.add(box(x1 - x0 + rng.uniform(-0.05, 0.05), 0.06, (z1 - z0) / n - 0.016, 0.0).shift_uv(rng.uniform(0, 9), i).move((x0 + x1) / 2, y - 0.03, z), "inkbrush", tone(rng, color, 0.10), wear=0.2, phase=rng.uniform())
    at.solid(((x0 + x1) / 2, y - 0.2, (z0 + z1) / 2), (x1 - x0, 0.4, z1 - z0))


# ---------------------------------------------------------------- what a painter needs


def brush(at, l=2.3, r=0.055, color=OLD, tuft=INK, wet=0.6, bend=0.10):
    """a brush standing on its tip at the frame's origin, handle up"""
    h = l * 0.24
    t = np.linspace(0, 1, 9)
    line = np.stack([bend * (1 - t) ** 2.2, h * t, 0 * t], 1)
    at.add(tube(line - V(bend, 0, 0), lambda t: r * 1.75 * np.interp(t, [0, 0.08, 0.35, 0.65, 0.9, 1], [0.04, 0.26, 0.82, 1.0, 0.86, 0.66]), 10), "inkbrush",
           lambda p: tuft + (MIST - tuft) * ease(h * 0.62, h * 1.02, p[:, 1])[:, None], wear=0.5, glow=lambda p: wet * (1 - ease(h * 0.4, h * 0.8, p[:, 1])))
    b = -bend
    at.add(lathe([(0, h * 0.97), (r * 1.18, h * 0.97), (r * 1.34, h * 1.06), (r * 1.2, h * 1.18), (r, h * 1.22)], 10, 0.8).move(b, 0, 0), "inkbrush", SOOT)
    at.add(tube([(b, h * 1.2, 0), (b + 0.006 * l, l * 0.6, 0), (b, l * 0.97, 0)], lambda t: r * (1 - 0.16 * t), 10), "inkbrush", color, wear=0.15)
    for y in (0.45, 0.70):  # joints of the bamboo
        at.add(lathe([(r * 0.93, l * y - 0.012), (r * 1.05, l * y), (r * 0.93, l * y + 0.012)], 10).move(b + 0.004 * l, 0, 0), "inkbrush", color * 0.55)
    at.add(lathe([(0, l * 0.965), (r * 0.98, l * 0.965), (r * 1.0, l * 0.985), (r * 0.6, l), (0, l)], 10, 0.8).move(b, 0, 0), "inkbrush", SOOT)
    at.add(tube([V(b + np.sin(a) * 0.035, l + 0.04 + np.cos(a) * 0.045, 0) for a in np.linspace(0, TAU, 11)[:-1]], 0.007, 4, closed=True), "inkbrush", SOOT)


def lean(at, foot, yaw, tilt):
    """a frame for something leaning: use its add for parts, they are tipped before they are placed"""
    class Leaning(At):
        def add(self, part, kind, color=C.stone, **k):
            if callable(color):
                color = color(part.pos)
            k = {a: (b(part.pos) if callable(b) else b) for a, b in k.items()}
            return at.add(part.rot_x(-tilt).rot_y(yaw).at(foot), kind, color, **k)
    return Leaning(at.m)


def roll_of_paper(at, a, b, r=0.045, color=PAPER, knobs=True):
    """a rolled scroll from a to b"""
    a, b = V(*a), V(*b)
    d = norm(b - a)
    at.add(tube([a, b], r, 9), "inkpaper", color)
    if knobs:
        for p, s in ((a, -1), (b, 1)):
            at.add(tube([p, p + d * s * 0.035, p + d * s * 0.07], [r * 0.42, r * 0.5, r * 0.4], 7), "inkbrush", INK)
    m = (a + b) / 2
    at.add(tube([m - d * 0.02, m + d * 0.02], r * 1.06, 9, caps=False), "inkbrush", AZURITE)


def hung_paper(at, x, y, z, w, h, rng, draw="hills", sway=0.55, yaw=0.0):
    """a sheet with something painted on it, hung by its upper edge. It moves in the wind and the ink moves with it"""
    s = at.sub((x, y, z), yaw)
    f, ph = rng.uniform(0, 6), rng.uniform()
    wave = lambda u, v: 0.035 * np.sin(u * 2.4 + f + v * 2.0) * v
    u, v = np.meshgrid(np.linspace(-0.5, 0.5, 6), np.linspace(0, 1, 8))
    q = np.stack([u * w, -v * h, wave(u, v)], -1)
    swing = lambda p: np.clip(-p[:, 1] / h, 0, 1) * sway
    s.add(sheet(q, (0, 0, 1)), "inkpaper", PAPER, sway=swing, phase=ph)
    stroke(s, [(-w * 0.54, 0.01, 0), (0, 0.02, 0), (w * 0.54, 0.01, 0)], 0.018, bone, INK, 0.2, seg=5)
    on = lambda pts: [(a * w, -b * h, wave(np.float64(a), np.float64(b))) for a, b in pts]
    pics = {"hills": [([(-0.42, 0.62), (-0.2, 0.38), (-0.05, 0.60)], 0.05, leaf), ([(-0.12, 0.66), (0.12, 0.26), (0.32, 0.64)], 0.09, leaf), ([(-0.3, 0.74), (0.05, 0.71), (0.4, 0.76)], 0.03, lift)],
            "orchid": [([(-0.05, 0.85), (-0.15, 0.5), (-0.38, 0.28)], 0.035, lift), ([(0.0, 0.85), (0.05, 0.45), (0.25, 0.15)], 0.045, lift), ([(0.02, 0.86), (0.18, 0.6), (0.42, 0.52)], 0.035, lift)],
            "words": [([(0.25, 0.12), (0.24, 0.5), (0.26, 0.86)], 0.05, bone), ([(0.0, 0.12), (0.01, 0.4), (0.0, 0.74)], 0.05, bone), ([(-0.25, 0.12), (-0.24, 0.3), (-0.25, 0.52)], 0.05, bone)]}
    for pts, ww, how in pics[draw]:
        lick(s, on(pts), ww, (0, 0, 1), how, INK, 0.5, sway=swing, phase=ph, off=0.008)


def cup(at, r=0.045, tea=OCHRE):
    at.add(lathe([(0, 0), (r * 0.55, 0), (r * 0.6, r * 0.25), (r, r * 1.0), (r * 1.04, r * 1.5), (r * 0.94, r * 1.5), (r * 0.8, r * 0.7), (0, r * 0.6)], 14, 0.8), "inkbrush", PAPER)
    at.add(lathe([(r * 0.9, r * 1.2), (0, r * 1.2)], 12), "inkbrush", tea * 0.4, glow=1.0)


def slab_of_ink(at, w=0.30, d=0.22, h=0.06):
    """a small inkstone with a stick of ink across it"""
    at.add(box(w, h, d, 0.018, 2).move(0, h / 2, 0), "inkbrush", SOOT)
    at.add(lathe([(d * 0.40, 0), (d * 0.36, 0.006), (0, 0.003)], 16).scale(1.15, 1, 0.9).move(0, h + 0.001, 0), "inkbrush", INK * 0.7, glow=1.0)
    at.add(box(0.028, 0.02, d * 0.9, 0.004).rot_y(0.5).move(w * 0.34, h + 0.013, 0), "inkbrush", INK)
    at.add(box(0.029, 0.021, d * 0.2, 0.004).rot_y(0.5).move(w * 0.34 + 0.03, h + 0.013, 0.05), "inkbrush", OCHRE)


def peaks(at, w=1.0, h=0.5, d=0.2, tips=(0.55, 0.8, 1.0, 0.78, 0.5), color=SOOT, solid=False):
    """the old shape of a brush rest: five peaks and the valleys between them"""
    n = len(tips)
    x = np.linspace(-0.5, 0.5, n * 12 + 1)
    c = (np.arange(n) + 0.5) / n - 0.5
    y = np.maximum.reduce([t * np.exp(-((x - k) * n / 0.62) ** 2 * 0.9) for t, k in zip(tips, c)])
    y = 0.34 + 0.66 * y
    y[0] = y[-1] = 0.30
    rows = []
    for v, f in ((0, 1.25), (0.12, 1.12), (0.5, 0.8), (0.85, 0.55), (1.0, 0.18)):
        rows.append(np.stack([x * w * (1 + 0.06 * (1 - v)), y * h * v, np.full_like(x, d / 2 * f)], -1))
    q = np.array(rows + [r * [1, 1, -1] for r in rows[::-1]])
    p = sheet(q, lambda p: p * [0.05, 0.1, 1])
    at.add(smooth_normals(p, 1e-4), "inkbrush", color, wear=0.45)
    if solid:
        at.solid((0, h * 0.3, 0), (w, h * 0.6, d))
    return lambda u: float(np.interp(u * w, x * w, y * h))


# ---------------------------------------------------------------- the painter's studio


def studio():
    """an open pavilion on its own rock. He has only gone to look at something: the cushion is warm, the tea too"""
    m, rng, h = build("studio", 501)
    F = 0.62
    rock_foot(h, 4.5, 3.6, 0.42, 3)
    hx, hz = 2.9, 2.0
    boards(h, -hx - 0.35, hx + 0.35, -hz - 0.35, hz + 0.45, F, rng)
    for z in (-hz - 0.35, hz + 0.45):
        stroke(h, [(-hx - 0.45, F - 0.08, z), (0, F - 0.10, z), (hx + 0.5, F - 0.07, z)], 0.09, bone, INK, 0.5)
    for x in (-hx - 0.35, hx + 0.35):
        stroke(h, [(x, F - 0.08, -hz - 0.4), (x, F - 0.1, 0), (x, F - 0.08, hz + 0.5)], 0.08, bone, INK, 0.5)
    roof = Sweep(hx + 1.0, hx + 1.25, hz + 1.15, 4.85, 2.95, 0.75)
    swept_roof(h, roof, rng)
    for x in (-hx, hx):
        for z in (-hz, hz):
            bent_post(h, x, z, F, roof.y(x, z) - 0.12)
        stroke(h, [(x, 2.92, -hz - 0.3), (x, 2.98, 0), (x, 2.92, hz + 0.35)], 0.07, bone, INK, 0.4)
        stroke(h, [(x, 2.98, 0), (x + 0.02, 3.6, 0), (x, roof.y(x, 0) - 0.1, 0)], 0.055, bone, INK, 0.4)
    for z in (-hz, hz):
        stroke(h, [(-hx - 0.35, 2.80, z), (0, 2.84, z), (hx + 0.4, 2.82, z)], 0.075, bone, INK, 0.4, per=8)
    # the wall behind him: a sheet as wide as the room, mountains begun, a long stroke that stops
    back = h.sub((0, 0, -hz + 0.02))
    back.add(box(4.9, 1.95, 0.04).move(0, F + 1.15, 0), "inkpaper", PAPER * 0.96)
    for x in (-2.47, 2.47):
        stroke(back, [(x, F + 0.02, 0), (x + 0.02, F + 1.1, 0.01), (x, F + 2.2, 0)], 0.045, bone, INK, 0.3)
    for y in (0.16, 2.14):
        stroke(back, [(-2.6, F + y, 0), (0, F + y - 0.015, 0.01), (2.62, F + y + 0.02, 0)], 0.045, bone, INK, 0.3)
    h.solid((0, F + 1.1, -hz), (4.9, 2.2, 0.12))
    pic = lambda pts: [(x, F + y, 0.022) for x, y in pts]
    for pts, w, how, col, dry in (([(-2.3, 0.62), (-1.95, 1.15), (-1.6, 1.62), (-1.4, 1.3), (-1.2, 0.72)], 0.20, leaf, INK, 0.6), ([(-1.7, 0.60), (-1.1, 1.05), (-0.75, 1.32), (-0.4, 1.0), (-0.1, 0.62)], 0.14, leaf, SOOT, 0.7),
                                 ([(-2.35, 0.5), (-1.2, 0.46), (0.1, 0.52)], 0.07, lift, WASH, 0.6), ([(-0.6, 0.62), (0.0, 0.86), (0.3, 0.95), (0.7, 0.66)], 0.09, leaf, MIST * 0.7, 0.6),
                                 ([(0.2, 1.35), (0.55, 1.75), (1.0, 1.62), (1.1, 1.2), (1.5, 1.0), (1.85, 1.3), (1.7, 1.62)], 0.12, lift, INK, 0.7)):
        lick(back, pic(pts), w, (0, 0, 1), how, col, dry, per=8)
    seal(back, -2.28, F + 1.92, 0.03, 0.13)
    # the low desk
    d = h.sub((0.25, F, 0.35))
    d.add(box(2.5, 0.055, 0.86, 0.012).move(0, 0.40, 0), "inkbrush", SOOT, wear=0.3)
    for k in (-1, 1):
        d.add(box(0.10, 0.075, 0.86, 0.02).rot_z(k * 0.35).move(k * 1.27, 0.435, 0), "inkbrush", SOOT, wear=0.3)
        for z in (-0.33, 0.33):
            stroke(d, [(k * 1.08, 0.39, z), (k * 1.0, 0.24, z), (k * 1.14, 0.0, z)], 0.045, bone, INK, 0.3)
    d.solid((0, 0.21, 0), (2.6, 0.43, 0.88))
    Y = 0.43
    v = np.concatenate([np.linspace(-0.36, 0.43, 5), [0.455, 0.46, 0.47, 0.50, 0.62, 0.85]])
    yy = np.concatenate([np.full(5, 0.0), [-0.03, -0.12, -0.28, -0.405, -0.422, -0.422]])
    q = np.array([[(x, Y + 0.008 + b, a) for x in (-0.36, 0, 0.36)] for a, b in zip(v, yy)])
    d.add(sheet(q, (0, 1, 0.3)), "inkpaper", PAPER)
    roll_of_paper(d, (-0.40, Y + 0.04, -0.38), (0.40, Y + 0.04, -0.38), 0.04)
    roll_of_paper(d, (-0.40, 0.035, 0.88), (0.40, 0.035, 0.88), 0.03)
    for pts, w, how in (([(-0.2, 0.05), (-0.05, -0.16), (0.1, 0.02)], 0.05, leaf), ([(0.02, 0.04), (0.16, -0.1), (0.27, 0.06)], 0.035, leaf), ([(-0.26, 0.16), (0.05, 0.14), (0.25, 0.19)], 0.02, lift)):
        lick(d, [(x, Y + 0.012, z) for x, z in pts], w, (0, 1, 0), how, INK, 0.5, 0.8)
    slab_of_ink(d.sub((0.66, Y, 0.0), 0.15))
    peaks(d.sub((0.98, Y, -0.22), 0.3), 0.26, 0.12, 0.05)
    for k in (0, 1):
        brush(lean(d.sub((0.86 + 0.09 * k, Y + 0.02, 0.10), 0.3), (0, 0, 0), 0.0, 1.18), 0.42, 0.011, wet=0.8, bend=0.01)
    d.add(lathe([(0, 0), (0.075, 0), (0.085, 0.16), (0.075, 0.16), (0.07, 0.04), (0, 0.04)], 12, 0.6).move(-0.95, Y, -0.2), "inkbrush", PAPER * 0.9)
    lick(d, [(-0.99, Y + 0.03, -0.12), (-0.95, Y + 0.09, -0.115), (-0.92, Y + 0.14, -0.12)], 0.03, (0, 0, 1), leaf, AZURITE)
    for i in range(6):
        a = i * 1.05
        d.add(tube([(-0.95, Y + 0.05, -0.2), (-0.95 + np.sin(a) * 0.09, Y + 0.33 + 0.05 * np.sin(i * 2.3), -0.2 + np.cos(a) * 0.06)], 0.007, 5), "inkbrush", tone(rng, OLD, 0.3))
        d.add(tube(np.array([(0, 0, 0), (np.sin(a) * 0.012, 0.05, np.cos(a) * 0.01), (np.sin(a) * 0.022, 0.09, np.cos(a) * 0.015)]) + V(-0.95 + np.sin(a) * 0.09, Y + 0.33 + 0.05 * np.sin(i * 2.3), -0.2 + np.cos(a) * 0.06), [0.011, 0.016, 0.001], 6),
              "inkbrush", (SOOT, OLD, INK)[i % 3])
    cup(d.sub((-0.62, Y, 0.18)))
    d.add(lathe([(0, 0), (0.05, 0), (0.09, 0.05), (0.085, 0.09), (0.035, 0.115), (0, 0.12)], 14, 0.9).move(-0.72, Y, -0.06), "inkbrush", MALACHITE * 0.6, glow=0.3)
    d.add(tube([(-0.80, Y + 0.05, -0.06), (-0.85, Y + 0.075, -0.06), (-0.86, Y + 0.10, -0.06)], [0.016, 0.012, 0.009], 6), "inkbrush", MALACHITE * 0.6)
    # the cushion, still warm: somebody's weight is in it
    p = lathe([(0, 0), (0.30, 0), (0.37, 0.05), (0.36, 0.10), (0.26, 0.115), (0.12, 0.075), (0, 0.065)], 24, 2)
    h.add(p.warp(lambda q: q + np.stack([0 * q[:, 0], 0.012 * np.sin(np.arctan2(q[:, 0], q[:, 2]) * 5) * (q[:, 1] > 0.05), 0 * q[:, 0]], 1)).move(0.25, F, -0.55), "cloth", AZURITE * 0.8)
    h.add(tube([V(0.25 + np.cos(a) * 0.37, F + 0.055, -0.55 + np.sin(a) * 0.37) for a in np.linspace(0, TAU, 25)[:-1]], 0.012, 5, closed=True), "inkbrush", INK)
    # paper in a great jar, books, drying sheets, brushes in a row
    j = h.sub((-2.25, F, -1.35))
    j.add(lathe([(0, 0), (0.20, 0), (0.27, 0.12), (0.29, 0.30), (0.26, 0.46), (0.28, 0.50), (0.25, 0.50), (0.23, 0.40), (0, 0.38)], 18, 0.8), "inkbrush", PAPER * 0.85)
    for k in range(3):
        lick(j, [(np.sin(b) * 0.29, 0.18 + 0.05 * np.sin(b * 5 + k), np.cos(b) * 0.29) for b in np.linspace(-1.2 + k, -0.2 + k, 7)], 0.05, [(np.sin(b), 0, np.cos(b)) for b in np.linspace(-1.2 + k, -0.2 + k, 7)], leaf, AZURITE, per=1)
    j.post((0, 0, 0), 0.27, 0.8)
    for i in range(8):
        a, l = i * 2.4, rng.uniform(0.75, 1.15)
        e = V(np.sin(a), 0, np.cos(a))
        roll_of_paper(j, e * 0.07 + V(0, 0.1, 0), e * (0.17 + 0.06 * (i % 3)) + V(0, l, 0), 0.036, tone(rng, PAPER, 0.07))
    b = h.sub((2.2, F, -1.45), 0.25)
    y = 0.0
    for i in range(6):
        t = rng.uniform(0.045, 0.08)
        b.add(box(0.44, t, 0.30, 0.0).rot_y(rng.uniform(-0.2, 0.2)).move(rng.uniform(-0.02, 0.02), y + t / 2, 0), "inkbrush", (AZURITE, SILK, AZURITE * 0.7, OCHRE, SOOT, SILK)[i])
        y += t
    roll_of_paper(b, (-0.25, y + 0.045, 0.05), (0.28, y + 0.045, -0.02), 0.045)
    for i, w in enumerate(("hills", "orchid", "words")):
        hung_paper(h, -hx + 0.02, 2.62, -1.05 + i * 0.95, 0.72, (1.15, 1.3, 1.0)[i], rng, w, yaw=PI / 2)
    stroke(h, [(-hx, 2.63, -hz), (-hx, 2.60, 0), (-hx, 2.63, hz)], 0.012, even, SOOT, 0.2, seg=4)
    r = h.sub((hx - 0.05, 2.35, -0.3), -PI / 2)
    stroke(r, [(-0.95, 0, 0), (0, 0.03, 0), (0.98, 0.0, 0)], 0.035, bone, INK, 0.3)
    for x in (-0.8, 0.8):
        r.add(tube([(x, 0.02, 0), (x, 0.52, 0)], 0.008, 4), "inkbrush", SOOT)
    for i in range(6):
        l = (0.62, 0.8, 0.5, 0.95, 0.7, 0.42)[i]
        s = r.sub((-0.72 + i * 0.29, -l - 0.06, 0.0))
        brush(s, l, (0.018, 0.026, 0.014, 0.034, 0.022, 0.014)[i], tone(rng, OLD, 0.2), (SOOT, OLD, INK, SOOT, INK, OLD)[i], 0.0, 0.0)
    ink_lantern(h.sub((-1.55, 2.78, hz)), 0.15, 0.36, light=1.1)
    # outside: brushes as tall as people, water, a stool to wait on
    o = h.sub((hx + 0.72, 0.42, 0.9), PI / 2 - 0.25)
    peaks(o, 1.25, 0.75, 0.30, solid=True)
    for i, (l, r_) in enumerate(((2.15, 0.055), (2.45, 0.075), (1.9, 0.045))):
        brush(lean(o, (-0.27 + 0.26 * i, 0.0, 0.42), 0.0, 0.42 + 0.05 * i), l, r_, tone(rng, OLD, 0.15), INK, 0.7, 0.0)
    bucket(h.sub((hx + 0.55, 0.42, 2.2)), 0.2, 0.28)
    jar(h.sub((-hx - 0.95, 0.42, -0.9)), 0.27, 0.6)
    s = h.sub((-hx - 0.8, 0.42, 1.55), 0.5)
    stool(s, rng)
    treads(h.sub((-1.1, 0, hz + 1.42)), 1.5, 0.42, 2, rng)
    h.add(box(1.5, 0.16, 0.42, 0.04, grain=0).move(-1.1, 0.46, hz + 0.72), "inkbrush", MIST)
    h.solid((-1.1, 0.48, hz + 0.80), (1.5, 0.06, 0.62), tilt=0.36)
    m.mark("desk", d.point((0, Y, 0)), 0.0)
    h.mark("door", (-1.1, F, hz + 0.1), PI)
    h.mark("seat", (0.25, F + 0.09, -0.55))
    return age(inked(m), 0.018, 2.0).save(rays=32)


def stool(at, rng):
    at.add(lathe([(0, 0.36), (0.18, 0.36), (0.2, 0.385), (0.18, 0.41), (0, 0.405)], 16, 0.9), "inkbrush", OLD, wear=0.2)
    for i in range(4):
        a = i * PI / 2 + 0.5
        e = V(np.sin(a), 0, np.cos(a))
        stroke(at, [e * 0.12 + V(0, 0.37, 0), e * 0.15 + V(0, 0.2, 0), e * 0.21], 0.024, bone, INK, 0.3, seg=5, per=3)
    at.post((0, 0, 0), 0.18, 0.4)


def ink_lantern(at, r=0.17, h=0.42, light=0.0, hook=0.14, glow=0.8, sprig=True):
    """a tall paper lantern hanging from its origin, with a few leaves of bamboo on it"""
    t = np.linspace(0, 1, 13)
    R = lambda t: r * (0.70 + 0.30 * np.sin(PI * (0.08 + 0.84 * np.asarray(t))) ** 0.7)
    at.add(lathe([(R(k) * (1 if i % 2 else 0.975), -hook - h + h * k) for i, k in enumerate(t)], 18, 3), "inkpaper", SILK, glow=glow, phase=0.3)
    for y, k in ((-hook, 1), (-hook - h, -1)):
        at.add(lathe([(0, -0.022), (r * 0.80, -0.022), (r * 0.86, 0.0), (r * 0.72, 0.03), (0, 0.03)], 14).scale(1, k, 1).move(0, y, 0), "inkbrush", INK)
    at.add(tube([(0, 0, 0), (0.004, -hook * 0.5, 0), (0, -hook, 0)], 0.007, 5), "inkbrush", SOOT)
    stroke(at, [(0, -hook - h, 0), (0.01, -hook - h - 0.12, 0), (0, -hook - h - 0.24, 0.01)], 0.016, lift, AZURITE * 0.6, 0.3, sway=0.0)
    if sprig:
        def on(a, y):
            q = float(R((y + hook + h) / h)) + 0.004
            return (np.sin(a) * q, y, np.cos(a) * q)
        for turn in (0.0, PI):
            for a0, y0, a1, y1, w in ((-0.55, 0.12, 0.45, 0.86, 0.018), (0.02, 0.52, -0.62, 0.40, 0.055), (0.05, 0.55, 0.55, 0.34, 0.06), (0.2, 0.70, -0.35, 0.72, 0.05), (0.22, 0.72, 0.8, 0.60, 0.055), (-0.2, 0.36, 0.2, 0.14, 0.05)):
                k = np.linspace(0, 1, 7)
                aa, yy = turn + a0 + (a1 - a0) * k, -hook - h + h * (y0 + (y1 - y0) * k - (0.05 * np.sin(k * PI) if w > 0.02 else 0))
                lick(at, [on(a, y) for a, y in zip(aa, yy)], w * r / 0.17, [(np.sin(a), 0, np.cos(a)) for a in aa], bone if w < 0.02 else leaf, INK, 0.3, per=1)
    if light:
        at.lamp("lamp", (0, -hook - h * 0.5, 0), color=FLAME, energy=light, reach=7.0)


def paper_lantern_ink():
    """hangs from its origin, 0.95 m from hook to tassel"""
    m = Model("paper_lantern_ink")
    ink_lantern(At(m), 0.21, 0.52, light=1.3)
    return m.save(rays=24, far=0.8, floor=None)


def brush_giant():
    """a brush taller than a person, standing on its bent tip as if in the middle of a word"""
    m = Model("brush_giant")
    at = At(m, (0.16, 0, 0))
    brush(at, 2.6, 0.085, OLD, INK, 0.9, 0.16)
    for i in range(3):
        lick(at, [(-0.16 + 0.086 * np.sin(a), y, 0.086 * np.cos(a)) for a, y in ((PI, 1.35 + 0.18 * i), (PI + 0.02, 1.42 + 0.18 * i), (PI, 1.47 + 0.18 * i))], 0.05, (0, 0, -1), leaf, OCHRE * 0.5, 0.2)
    m.solid_cylinder((0, 0, 0), 0.12, 2.6)
    return m.save(rays=32, far=0.8)


def brush_rest():
    """five peaks of old bronze-black stone, as wide as a bed, with two brushes laid against it"""
    m = Model("brush_rest")
    rng = np.random.default_rng(7)
    at = At(m, yaw=PI)
    peaks(at, 2.4, 1.15, 0.5, color=SOOT, solid=True)
    at.add(box(2.7, 0.7, 0.8, 0.06, grain=0).move(0, -0.27, 0), "inkbrush", MIST, wear=0.2)
    at.solid((0, -0.27, 0), (2.7, 0.7, 0.8))
    for x, l, r, t in ((-0.47, 2.5, 0.075, 0.62), (0.5, 2.1, 0.055, 0.55)):
        brush(lean(at, (x, 0.08, 0.72), 0.04, t), l, r, tone(rng, OLD, 0.12), INK, 0.8, 0.0)
    for x, y in ((-0.95, 0.2), (0.0, 0.3), (0.95, 0.2)):
        for k in (-1, 1):
            lick(at, curl((x, y + 0.05, k * 0.31), 0.13, 1.2, 0.4, k), 0.03, (0, 0, k), lift, MIST, 0.2, per=1, off=0.0)
    return m.save(rays=32, far=1.2)


def ink_stone():
    """the painter's stone, 1.7 m long: a pool at one end, a stick of ink half used up"""
    m = Model("ink_stone")
    at = At(m, yaw=PI)
    inkstone_top(at, 0.85, 0.58, 0.0, 0.34, foot=True)
    at.add(box(0.20, 0.13, 0.62, 0.02, grain=2).rot_z(0.25).rot_y(0.5).move(0.52, 0.42, 0.12), "inkbrush", INK, wear=0.15)
    at.add(box(0.205, 0.135, 0.14, 0.02, grain=2).move(0, 0, 0.14).rot_z(0.25).rot_y(0.5).move(0.52, 0.42, 0.12), "inkbrush", OCHRE)
    m.solid_box((0, 0.17, 0), (1.72, 0.34, 1.18))
    m.mark("pool", (0.32, 0.31, 0))
    return m.save(rays=32, far=0.8)


def oblong(a, n=3.6):
    c, s = np.cos(a), np.sin(a)
    k = (np.abs(c) ** n + np.abs(s) ** n) ** (-1 / n)
    return c * k, s * k


def inkstone_top(at, rx, rz, y0, y1, foot=False, color=SOOT, pool_x=-0.38, wide=0.0):
    """a carved slab with a raised rim, a grinding floor that slopes, and ink standing at its deep end (towards -x)"""
    a = np.linspace(0, TAU, 65)
    c, s = oblong(a)
    h = y1 - y0
    prof = [(0.90, 0.0), (0.97, 0.05), (1.0, 0.20), (0.985, 0.55), (1.0, 0.86), (0.985, 0.97), (0.95, 1.0), (0.88 - wide, 1.0), (0.855 - wide, 0.97), (0.835 - wide, 0.86)]
    q = [np.stack([c * rx * f, np.full_like(a, y0 + h * y), s * rz * (1 - (1 - f) * rx / rz)], -1) for f, y in prof]
    deep = lambda x: y1 - h * 0.14 - min(h * 0.55, 0.16) * (1 - ease(-0.75 * rx, 0.45 * rx, x)) ** 1.6
    for f in (0.81 - wide, 0.6, 0.35, 0.0):
        x, z = c * rx * f, s * rz * max(1 - (1 - f) * (rx / rz if f > 0.8 else 1.0), 0)
        q.append(np.stack([x, deep(x), z], -1))
    p = sheet(np.array(q), lambda p: V(0, 1, 0) + p * [0.4, 0, 0.4])
    at.add(smooth_normals(p, 1e-4), "inkbrush", lambda p: color * (0.75 + 0.6 * ease(y1 - h * 0.1, y1, p[:, 1]))[:, None], wear=0.35)
    if foot:
        for x in (-0.68, 0.68):
            for z in (-0.62, 0.62):
                at.add(lathe([(0, -0.35), (0.09, -0.35), (0.12, 0.0), (0.10, 0.03), (0, 0.03)], 10).move(x * rx, y0, z * rz), "inkbrush", color * 0.7)
    lvl = y1 - h * 0.14 - 0.045
    f = 0.80 - wide
    ring = np.stack([c * rx * f, np.full_like(a, lvl), s * rz * (1 - (1 - f) * rx / rz)], -1)
    ring[:, 0] = np.minimum(ring[:, 0], rx * 0.30 + 0.05 * np.sin(ring[:, 2] * 5))
    pool = sheet(np.stack([ring, ring * [0.5, 1, 0.5] + V(pool_x * rx * 0.5, 0, 0)]), (0, 1, 0))
    mid = pool.pos[len(a):].copy()
    pool.merge(face_out(Part(np.vstack([mid.mean(0), mid]), np.tile([0, 1, 0], (len(mid) + 1, 1)), np.zeros((len(mid) + 1, 2)), [(0, i, i + 1) for i in range(1, len(mid))])))
    pool.nrm[:] = (0, 1, 0)
    at.add(pool, "inkbrush", INK * 0.6, wear=0.0, glow=1.0)
    for k in (-1, 1):  # clouds cut into the rim
        for x in (0.55, 0.0, -0.55):
            z = k * rz * 1.0
            lick(at, curl((x * rx, y0 + h * 0.52, z), h * 0.26, 1.25, 0.3, k), 0.07 * h / 0.34, (0, 0, k), lift, MIST * 0.8, 0.2, per=1, off=0.012)


# ---------------------------------------------------------------- buildings of the way


def wave_wall(at, x0, x1, top, thick, hole=None, foot=0.0, capped=True, rng=None, solid=True):
    """a white wall whose upper edge runs like a wave, a black stroke along it. hole: (x, y, r) of a round opening"""
    n = int((x1 - x0) / 0.16)
    X = np.linspace(x0, x1, n + 1)
    Y = np.array([top(x) for x in X])
    for side in (1, -1):
        z = side * thick / 2
        if hole:
            cx, cy, r = hole
            a = np.linspace(0, TAU, 97)
            ca, sa = np.cos(a), np.sin(a)
            far = []
            for c, s in zip(ca, sa):  # from the ring outwards until the wall ends
                lo, hi = r, 20.0
                for _ in range(28):
                    k = (lo + hi) / 2
                    x, y = cx + c * k, cy + s * k
                    lo, hi = (k, hi) if x0 <= x <= x1 and foot <= y <= top(x) else (lo, k)
                far.append(lo)
            far = np.array(far)
            q = np.array([np.stack([cx + ca * (r + (far - r) * t), cy + sa * (r + (far - r) * t), np.full_like(a, z)], -1) for t in np.linspace(0, 1, 7)])
        else:
            q = np.array([np.stack([X, foot + (Y - foot) * t, np.full_like(X, z)], -1) for t in np.linspace(0, 1, 6)])
        damp = lambda p: PAPER * (1 - 0.38 * np.exp(-np.maximum(p[:, 1], 0) / 0.35) - 0.05 * np.sin(p[:, 0] * 1.3))[:, None]
        at.add(sheet(q, (0, 0, side)), "inkbrush", damp)
    for x, s in ((x0, -1), (x1, 1)):
        at.add(sheet([[(x, foot, -thick / 2), (x, foot, thick / 2)], [(x, top(x), -thick / 2), (x, top(x), thick / 2)]], (s, 0, 0)), "inkbrush", PAPER * 0.9)
    if hole:
        a = np.linspace(0, TAU, 65)
        q = [np.stack([hole[0] + np.cos(a) * hole[2], np.maximum(hole[1] + np.sin(a) * hole[2], foot), np.full_like(a, z)], -1) for z in (-thick / 2, thick / 2)]
        at.add(sheet(np.array(q), lambda p: (V(hole[0], hole[1], 0) - p) * [1, 1, 0]), "inkbrush", SILK)
    if capped:
        for side in (1, -1):
            e, d = np.stack([X, Y + 0.10, 0 * X], -1), np.stack([X, Y - 0.10, 0 * X + side * (thick / 2 + 0.16)], -1)
            at.add(sheet(np.stack([e, d]), (0, 1, side * 0.4)), "inkbrush", SOOT, wear=0.5)
            at.add(sheet(np.stack([d, np.stack([X, Y - 0.12, 0 * X + side * thick / 2], -1)]), (0, -1, 0)), "inkbrush", INK)
            for i in range(1, n, 2):
                stroke(at, [e[i], (e[i] + d[i]) / 2 + V(0, 0.03, 0), d[i] + V(0, 0, side * 0.03)], 0.045, lambda t: 0.7 + 0.45 * t, tone(rng, INK, 0.3), 0.4, seg=5, per=1)
        P = np.stack([X, Y + 0.14, 0 * X], -1)[:: 3]
        P = np.vstack([P[0] + V(-0.28, -0.05, 0), P, P[-1] + V(0.30, 0.10, 0)])
        stroke(at, P, 0.12, lambda t: 0.75 + 0.45 * np.exp(-((t - 0.12) / 0.12) ** 2) + 0.35 * np.exp(-((t - 0.7) / 0.16) ** 2) - 0.55 * np.clip((t - 0.93) / 0.07, 0, 1) - 0.4 * np.exp(-(t / 0.03) ** 2), INK, 0.3, seg=8, per=3)
    if solid:
        for a, b in zip(X[:-1:3], X[3::3]):
            y = min(top(a), top(b)) + 0.1
            if not hole or abs((a + b) / 2 - hole[0]) > hole[2]:
                at.solid(((a + b) / 2, (y + foot) / 2, 0), (b - a + 0.02, y - foot, thick))
            else:
                x = (a + b) / 2 - hole[0]
                low = hole[1] + np.sqrt(max(hole[2] ** 2 - max(abs(x) - (b - a) / 2, 0) ** 2, 0))
                at.solid(((a + b) / 2, (y + low) / 2, 0), (b - a + 0.02, y - low, thick))


def ink_gate():
    """a white wall like a wave with a round way through it: the ring is one turn of a great brush"""
    m, rng, h = build("ink_gate", 511)
    top = lambda x: 3.25 + 0.62 * np.exp(-((x - 0.5) / 1.9) ** 2) - 0.95 * ease(1.6, 4.4, x) - 0.75 * ease(1.4, 4.0, -x) + 0.10 * np.sin(x * 1.5)
    C_ = (0.0, 1.42, 1.62)
    wave_wall(h, -3.9, 4.3, top, 0.46, C_, foot=-0.02, rng=rng)
    enso(h, (C_[0], C_[1], 0), C_[2] + 0.03, 0.27, a0=2.25, deep=1.3, seg=10, n=72)
    # sides of the opening close in under the feet: a sill of stones
    half = 0.95
    h.add(box(2 * half, 0.5, 1.5, 0.05, grain=0).move(0, -0.17, 0), "inkbrush", MIST, wear=0.2)
    for i, (x, z, r) in enumerate(((0.1, 1.15, 0.62), (-0.15, -1.2, 0.66), (0.3, 2.05, 0.5), (0.1, -2.1, 0.5))):
        p = lathe([(r * 0.96, -0.3), (r, 0.0), (r * 0.95, 0.045), (0, 0.055)], 20, 0.5)
        h.add(p.warp(lambda q, i=i: q * (1 + 0.07 * np.sin(np.arctan2(q[:, 0], q[:, 2]) * 3 + i))[:, None] * [1.25, 1, 0.8]).move(x, 0, z), "inkbrush", tone(rng, MIST, 0.1), wear=0.15)
    m.solid_box((0, -0.17, 0), (2 * half, 0.5, 1.5))
    for k in (-1, 1):  # the thick of the ring, low down where shins meet it
        h.solid((k * 1.32, 0.45, 0), (0.62, 0.95, 0.5), 0.0)
        rock_foot(h.sub((k * 3.0 + 0.2, 0, 0)), 1.9, 0.55, 0.16, 20 + k, deep=-1.8, n=40)
    seal(h, 3.35, 0.95, 0.24, 0.26)
    w = h.sub((2.55, 0.0, 0.235))
    for x, y0, y1, ww in ((0.0, 2.35, 1.0, 0.07), (-0.38, 2.5, 1.35, 0.07)):  # two lines nobody can read any more
        n = 5
        for i in range(n):
            y = y0 + (y1 - y0) * i / n
            lick(w, [(x - 0.09, y, 0), (x + 0.02, y + 0.02, 0), (x + 0.10, y - 0.015, 0)], 0.05, (0, 0, 1), bone, WASH, 0.7, off=0.006)
            lick(w, [(x + 0.03 * (-1) ** i, y + 0.07, 0), (x, y - 0.05, 0), (x - 0.08 * (-1) ** i, y - 0.15, 0)], 0.045, (0, 0, 1), lift, WASH, 0.7, off=0.007)
    ink_lantern(h.sub((-2.35, 2.62, 0.62)), 0.16, 0.38, light=1.0)
    stroke(h, [(-2.35, 2.75, 0.2), (-2.35, 2.80, 0.45), (-2.35, 2.62, 0.66)], 0.035, lift, INK, 0.2)
    h.mark("middle", (0, 0.09, 0), PI)
    return age(inked(m), 0.015, 5.0).save(rays=32)


class Hat:
    """a six-sided roof in one sweep: from a point down to eaves that fly up at the corners"""

    def __init__(self, sides, r, y0, ye, fly=0.55):
        self.n, self.r, self.y0, self.ye, self.fly = sides, r, y0, ye, fly

    def p(self, a, t, off=0.0):
        a, t = np.broadcast_arrays(np.asarray(a, float), np.asarray(t, float))
        half = PI / self.n
        k = np.abs(((a / half + 1) % 2) - 1)           # 0 in the middle of a side, 1 at a corner
        flat = np.cos(half) / np.cos(half * k)
        r = self.r * t * flat * (1 + 0.10 * k**4 * t**3)
        y = self.ye + (self.y0 - self.ye) * (0.72 * np.maximum(1 - t, 0) ** 2.1 + 0.28 * (1 - t)) + self.fly * k**3.5 * t**3 + off
        return np.stack([np.sin(a) * r, y, np.cos(a) * r], -1)


def ink_pavilion():
    """six posts, one hat: a place to sit where the way bends"""
    m, rng, h = build("ink_pavilion", 521)
    F, R, n = 0.42, 2.35, 6
    rock_foot(h, 3.35, 3.35, 0.24, 9)
    corner = lambda i, r: V(np.sin((i + 0.5) * TAU / n) * r, 0, np.cos((i + 0.5) * TAU / n) * r)
    pts = np.array([corner(i, R + 0.42) for i in range(n)])
    top = np.vstack([[0, F, 0], pts + V(0, F, 0), pts[:1] + V(0, F, 0)])
    h.add(face_out(Part(top, np.tile([0, 1, 0], (n + 2, 1)), top[:, [0, 2]], [(0, i, i + 1) for i in range(1, n + 1)])), "inkbrush", OLD, wear=0.2)
    h.hull(np.vstack([pts, pts + V(0, F, 0)]))
    a = np.linspace(0.3, 0.3 + TAU * 0.94, 60)  # somebody drew a circle on the floor and left it
    q = np.stack([np.sin(a) * 1.05, np.full(60, F), np.cos(a) * 1.05], 1)
    lick(h, q, 0.24, (0, 1, 0), lambda t: np.interp(t, [0, 0.05, 0.4, 0.8, 1], [0.3, 1.1, 0.85, 0.6, 0.05]), SOOT, 0.75, per=1, off=0.006)
    hat = Hat(n, 3.55, 5.35, 2.85)
    aa, tt = np.linspace(0, TAU, n * 10 + 1), np.linspace(0.0, 1, 10)
    q = np.array([hat.p(aa, t) for t in tt])
    fade = np.repeat((0.42 + 0.75 * tt**1.4)[:, None], len(aa), 1).ravel()[:, None]
    h.add(sheet(q, lambda p: p * [0.4, 0, 0.4] + V(0, 2, 0), np.stack([np.repeat(tt[:, None] * 4, len(aa), 1), np.broadcast_to(aa * 2.5, (10, len(aa)))], -1)), "inkbrush", np.clip(WASH * fade, 0, 1), wear=0.35)
    under = np.array([hat.p(aa, t, -0.13) for t in tt])
    h.add(sheet(under, (0, -1, 0)), "inkbrush", WASH * 0.7, wear=0.2)
    for i in range(n):
        c = i * TAU / n
        for j in range(-4, 5):
            t0 = 0.10 + 0.19 * abs(j) + 0.02 * rng.uniform()
            if t0 < 0.9:
                x = j * 0.36  # strokes run straight down the side they are on
                t = np.linspace(t0, 1.0, 6)
                ang = c + np.arctan2(x, hat.r * t * np.cos(PI / n))
                stroke(h, hat.p(np.clip(ang, c - PI / n * 0.97, c + PI / n * 0.97), t, 0.02), 0.06 * rng.uniform(0.8, 1.25), lambda t: 0.55 + 0.6 * t, tone(rng, SOOT, 0.3), 0.55, flat=(0.65, 1), up=(0, 1, 0), seg=5, per=1)
        k = c + PI / n
        t = np.linspace(0.03, 1.07, 11)
        stroke(h, hat.p(k, t, 0.05) + np.stack([0 * t, 0.22 * np.clip((t - 0.9) / 0.17, 0, 1) ** 2, 0 * t], 1), 0.135, lambda t: 0.55 + 0.6 * np.exp(-((t - 0.72) / 0.22) ** 2) - 0.6 * np.clip((t - 0.9) / 0.1, 0, 1) ** 1.5, INK, 0.3, seg=7, per=2)
        e = np.linspace(c - PI / n, c + PI / n, 9)
        stroke(h, hat.p(e, 1.0, -0.05), 0.075, even, INK, 0.45, seg=6, per=1)
        p = corner(i, R)
        yt = float(hat.p(k, R / hat.r)[1]) - 0.15
        bent_post(h, p[0], p[2], F, yt, 0.08, i)
        p2 = corner(i + 1, R)
        stroke(h, [p + V(0, 2.72, 0), (p + p2) / 2 + V(0, 2.62, 0), p2 + V(0, 2.72, 0)], 0.06, bone, INK, 0.4)
        # little brackets like leaves under the beam
        d = norm(p2 - p)
        for s, o in ((p, 1), (p2, -1)):
            stroke(h, [s + V(0, 2.18, 0), s + d * o * 0.16 + V(0, 2.48, 0), s + d * o * 0.52 + V(0, 2.62, 0)], 0.04, lift, INK, 0.4, seg=5)
        if i != 5:  # the side towards the way stays open
            f = h.sub(((p + p2) / 2)[[0, 1, 2]], (i + 1) * TAU / n)
            l = np.linalg.norm(p2 - p)
            f.add(box(l - 0.12, 0.06, 0.46, 0.014).move(0, F + 0.43, -0.22), "inkbrush", OLD * 0.8, wear=0.25)
            for x in (-l * 0.32, l * 0.32):
                stroke(f, [(x, F, -0.3), (x + 0.02, F + 0.2, -0.28), (x, F + 0.41, -0.3)], 0.035, bone, INK, 0.3, seg=5)
            stroke(f, [(-l / 2 + 0.05, F + 0.93, 0.16), (0, F + 0.90, 0.2), (l / 2 - 0.05, F + 0.93, 0.16)], 0.042, bone, INK, 0.35)
            for x in np.linspace(-l / 2 + 0.22, l / 2 - 0.22, 7):
                stroke(f, [(x, F + 0.46, 0.0), (x, F + 0.62, 0.10), (x, F + 0.92, 0.17)], 0.016, bone, SOOT, 0.3, seg=4, per=3)
            f.solid((0, F + 0.23, -0.22), (l - 0.1, 0.46, 0.46))
            f.solid((0, F + 0.7, 0.10), (l - 0.1, 0.5, 0.08))
        h.hull([hat.p(k, 1.0), hat.p(k - TAU / n, 1.0), (0, hat.y0, 0), hat.p(k, 0.45), hat.p(k - TAU / n, 0.45), (0, hat.ye, 0)])
    stroke(h, [(0, 5.1, 0), (0.01, 5.5, 0), (0.0, 5.9, 0), (0.05, 6.35, 0)], 0.17, lambda t: np.interp(t, [0, 0.12, 0.24, 0.42, 0.7, 1], [1.3, 0.55, 0.95, 1.0, 0.45, 0.04]), INK, 0.2, wet=0.4, seg=10)
    ink_lantern(h.sub((0, 3.6, 0)), 0.2, 0.46, light=1.4, hook=0.75)
    g = h.sub(corner(2, R * 0.72) * [1, 0, 1] + V(0, F + 0.46, 0), 0.4)
    cup(g.sub((0.1, 0, 0.0)))
    cup(g.sub((-0.12, 0, 0.07)))
    treads(h.sub((0, 0, 2.95)), 1.6, F - 0.02, 2, rng, 0.36)
    h.mark("middle", (0, F, 0))
    m.mark("seat", h.point((0, F + 0.46, -R * 0.866 + 0.25)), h.yaw - PI)
    return age(inked(m), 0.012, 7.0).save(rays=32)


def ink_house():
    """a white house under one black stroke. Its left gable grows into a wave, a small yard wall runs out of it. Shiju lives here, with all the words
    she has picked up: see _ink_room()"""
    import home
    H = home.Home("ink_house", 531)
    m, rng, h = H.m, H.rng, H.h
    hx, hz, F, T = 2.75, 1.95, 0.32, 2.62
    rock_foot(h, 4.2, 3.0, 0.14, 14, jut=0.09)
    h.add(box(2 * hx + 0.3, F + 0.6, 2 * hz + 0.3, 0.05, grain=0).move(0, F / 2 - 0.3, 0), "inkbrush", MIST * 0.8, wear=0.3)
    h.solid((0, F / 2 - 0.3, 0), (2 * hx + 0.3, F + 0.6, 2 * hz + 0.3))
    roof = Sweep(hx + 0.05, hx + 1.05, hz + 0.75, 4.75, 2.60, 0.95)
    swept_roof(h, roof, rng)
    front, back = h.sub((0, 0, hz)), h.sub((0, 0, -hz), PI)
    right = h.sub((hx, 0, 0), PI / 2)
    dx, dw, dh = -1.1, 1.05, 1.95
    white_wall(front, hx, F, T, [(dx - dw / 2, F, dx + dw / 2, F + dh)], lambda x: roof.y(x, hz) - 0.08)
    white_wall(back, hx, F, T, [(-0.9, F + 0.95, 0.1, F + 1.7)], lambda x: roof.y(-x, hz) - 0.08)
    white_wall(right, hz, F, T, [(-0.45, F + 1.0, 0.45, F + 1.65)], lambda x: roof.y(hx, x) - 0.08)
    ink_doorway(front, dx, dw, dh, F)
    ink_leaf(H.leaf(front.sub((dx - dw / 2 + 0.015, F + 0.055, -0.05)), "", opens=1.75), dw / 2 - 0.02, dh - 0.07, rng)
    ink_leaf(H.leaf(front.sub((dx + dw / 2 - 0.015, F + 0.055, -0.05)), "_b", opens=-1.68), dw / 2 - 0.02, dh - 0.07, rng, -1)
    moon_window(front, 1.25, F + 1.22, 0.62, rng, light=1.1)
    ink_window(back, -0.4, F + 0.95, 1.0, 0.75, rng, light=0.6)
    ink_window(right, 0, F + 1.0, 0.9, 0.65, rng, light=0.6)
    home.hollow(h, hx, hz, F, T + 0.3, [("front", dx, dw, dh)])
    h.solid((hx - 0.1, (T + 4.2) / 2, 0), (0.2, 4.2 - T, 1.9))
    for x, z in ((hx, hz), (hx, -hz)):
        bent_post(h, x + 0.01, z, F, roof.y(x, z) - 0.1, 0.075, foot=False, solid=False)
    # the wave on the left, higher than the roof
    crest = lambda z: 3.05 + 2.15 * np.exp(-((z) / 1.35) ** 2) + 0.28 * np.exp(-((np.abs(z) - 2.3) / 0.35) ** 2)
    g = h.sub((-hx - 0.08, 0, 0), -PI / 2)
    wave_wall(g, -hz - 0.55, hz + 0.55, crest, 0.34, foot=0.0, rng=rng)
    ink_window(g.sub((0, 0, 0.18)), 0.2, 2.15, 0.7, 0.55, rng, bars=2, deep=-0.01)
    # yard wall in front, low, with an opening like a leaf for looking through
    low = lambda x: 1.55 - 0.35 * ease(0, 2.0, x) + 0.08 * np.sin(x * 2.6)
    y = h.sub((-hx - 0.10, 0, hz + 0.5), -PI / 2)
    wave_wall(y, 0.0, 2.1, low, 0.26, foot=-0.5, rng=rng)
    # what somebody here needs
    treads(h.sub((dx, 0, hz + 0.18)), 1.35, F, 1, rng, 0.42)
    stool(h.sub((0.0, 0.14, hz + 0.75), 0.3), rng)
    basket(h.sub((0.55, 0.14, hz + 0.62)), 0.24, 0.26, rng)
    for i in range(9):  # a basket of loose words
        a = i * 2.4
        s = box(0.13, 0.004, 0.19).rot_x(rng.uniform(-0.5, 0.5)).rot_z(rng.uniform(-0.4, 0.4)).rot_y(a).move(0.55 + np.sin(a) * 0.09, 0.40 + 0.012 * i, hz + 0.62 + np.cos(a) * 0.09)
        h.add(s, "inkpaper", PAPER)
    f = h.sub((hx + 0.16, 0.10, -1.5), PI / 2)
    firewood(f, 1.6, 0.75, rng, 0.4)
    f.solid((0.8, 0.38, 0.2), (1.6, 0.76, 0.42))
    broom(h.sub((-0.38, F - 0.1, hz + 0.32), PI), 0.17)
    jar(h.sub((hx - 0.25, 0.12, hz + 0.45)), 0.25, 0.55, SILK * 0.7)
    jar(h.sub((hx + 0.2, 0.12, hz + 0.35)), 0.16, 0.34, MALACHITE * 0.6)
    a, b = V(hx + 0.55, 2.35, hz - 0.2), V(hx + 0.55, 2.35, -hz + 0.1)
    for p in (a, b):
        stroke(h, [(p[0], -0.4, p[2]), (p[0] + 0.03, 1.2, p[2]), (p[0], 2.5, p[2])], 0.04, lift, MALACHITE * 0.5, 0.3, seg=6)
        h.post((p[0], 0, p[2]), 0.05, 2.4)
    t = np.linspace(0, 1, 9)[:, None]
    h.add(tube(a + (b - a) * t - V(0, 0.12, 0) * 4 * t * (1 - t), 0.008, 4), "inkbrush", SOOT)
    robe(h.sub((hx + 0.55, 2.24, 0.75), PI / 2), rng, 1.25, 1.15, SILK, INK)
    robe(h.sub((hx + 0.55, 2.22, -0.55), PI / 2), rng, 0.9, 0.8, AZURITE * 0.8, INK)
    for x, l in ((dx - 0.86, 1.25), (dx + 0.92, 1.25)):  # paper strips beside the door
        front.add(box(0.2, l, 0.006).move(x, F + 1.15, 0.012), "inkpaper", SILK)
        for i in range(5):
            yy = F + 1.62 - i * 0.235
            lick(front, [(x - 0.06, yy, 0.016), (x + 0.065, yy + 0.012, 0.016)], 0.03, (0, 0, 1), bone, INK, 0.5)
            lick(front, [(x, yy + 0.06, 0.016), (x + 0.01, yy - 0.02, 0.016), (x - 0.045 * (-1) ** i, yy - 0.08, 0.016)], 0.028, (0, 0, 1), lift, INK, 0.5, off=0.006)
    seal(front, 2.42, F + 0.42, 0.02, 0.15)
    ink_lantern(h.sub((dx + 1.0, 2.52, hz + 0.45)), 0.15, 0.36, light=1.1)
    h.mark("door", (dx, F, hz + 0.75))
    _ink_room(H, roof, hx - 0.2, hz - 0.2, F, T, dx, dw, dh)
    for q in [m, H.room] + [l[0] for l in H.leaves]:
        inked(q, kinds=("wood", "rope", "paint", "stone", "metal", "plaster", "tile", "cloth"))
    return H.save(age_by=(0.02, 3.0), rays=32)


WORDS = "山水月日木火人中大春米川"


def word(at, s, size=0.15, paper=PAPER, lie=False, curl_=0.0, ink=INK):
    """a loose word: one character on a slip of its own. It hangs from the frame's origin, or lies on it"""
    import trifles as T
    x, v = np.meshgrid(np.linspace(-0.5, 0.5, 4), np.linspace(0.5, -0.5, 4))
    bend_ = lambda q: q + np.stack([0 * q[:, 0], 0 * q[:, 0], curl_ * size * (4 * (q[:, 0] / size) ** 2 - 0.5 * q[:, 1] / size)], 1)
    P = np.stack([x * size, v * size * 1.12, 0 * x], -1)
    parts = [(sheet(P, (0, 0, 1)), paper, "inkpaper"), (T.sign(s, 0, 0, size * 0.72, 0.13).move(0, 0, 0.003), ink, "inkbrush")]
    if not lie:
        parts.insert(1, (sheet(P * [1, 1, 0] - V(0, 0, 0.002), (0, 0, -1)), paper * 0.95, "inkpaper"))
        parts.append((T.sign(s, 0, 0, size * 0.72, 0.13).rot_y(PI).move(0, 0, -0.005), ink, "inkbrush"))      # whoever wrote it pressed hard
    for p, c, kind in parts:
        p.bend(bend_)
        at.add(p.rot_x(-PI / 2).move(0, 0.004, 0) if lie else p.move(0, -size * 0.56, 0), kind, c, **({} if kind == "inkpaper" else dict(wear=0.35)))


def word_drawers(at, rng, w=1.3, h=0.82, d=0.38, cols=6, rows=4):
    """WALL. the cabinet of a herbalist, but for words: a character on every drawer, one of them left open. Returns its top"""
    at.add(box(w, h - 0.08, d - 0.02, 0.0, grain=0).move(0, h / 2 + 0.02, d / 2), "inkbrush", SOOT, wear=0.3)
    at.add(box(w + 0.1, 0.045, d + 0.05, 0.013).move(0, h, d / 2 + 0.01), "inkbrush", tone(rng, SOOT, 0.1), wear=0.4)
    for k in (-1, 1):
        for z in (0.05, d - 0.05):
            stroke(at, [(k * (w / 2 - 0.05), 0.12, z), (k * (w / 2 - 0.03), 0.06, z), (k * (w / 2 - 0.05), 0, z)], 0.032, bone, INK, 0.3, seg=6, per=3)
    cw, ch = (w - 0.08) / cols, (h - 0.17) / rows
    for i in range(cols):
        for j in range(rows):
            x, y = -w / 2 + 0.04 + cw * (i + 0.5), 0.10 + ch * (j + 0.5)
            out = 0.17 if (i, j) == (4, 2) else 0.03 if rng.uniform() < 0.16 else 0.0
            at.add(box(cw - 0.012, ch - 0.012, 0.016, 0.0).shift_uv(rng.uniform(0, 5), 0).move(x, y, d + out), "inkbrush", tone(rng, OLD, 0.14), wear=0.3)
            if out > 0.1:
                for k in (-1, 1):
                    at.add(box(0.01, ch - 0.03, out).move(x + k * (cw / 2 - 0.015), y - 0.006, d + out / 2), "inkbrush", OLD * 0.8)
                at.add(box(cw - 0.03, 0.01, out).move(x, y - ch / 2 + 0.02, d + out / 2), "inkbrush", OLD * 0.7)
                for n, c in enumerate("川日米"):
                    word(at.sub((x + 0.01 * (n - 1), y + 0.03, d + 0.05 + 0.04 * n), 0.15 * (n - 1)), c, 0.105)
            s = at.sub((x, y + 0.008, d + out + 0.009))
            s.add(sheet([[(-0.04, -0.045, 0), (0.04, -0.045, 0)], [(-0.04, 0.045, 0), (0.04, 0.045, 0)]], (0, 0, 1)), "inkpaper", PAPER)
            import trifles as T
            s.add(T.sign(WORDS[rng.integers(len(WORDS))], 0, 0, 0.058, 0.14).move(0, 0, 0.002), "inkbrush", INK, wear=0.3)
            at.add(sphere(0.011, 6, 4).move(x, y - ch * 0.40, d + out + 0.012), "inkbrush", OCHRE)
    at.solid((0, h / 2, d / 2), (w, h, d))
    return at.sub((0, h + 0.023, d / 2))


def paperweight(at):
    """a ball of glass on a dark foot, no larger than a fist: a white ridge in it, and it is snowing"""
    R = 0.075
    at.add(lathe([(0, 0), (0.058, 0), (0.064, 0.012), (0.05, 0.028), (0.044, 0.034), (0, 0.034)], 18, 0.7), "inkbrush", INK, glow=0.6)
    y = 0.034 + R * 0.86
    at.add(sphere(R, 24, 16).move(0, y, 0), "glass", hexcol(0xC4D3D6))
    q = np.sqrt(R**2 - (R * 0.3) ** 2) * 0.96
    a = np.linspace(-1.45, -0.32, 6)
    at.add(lathe([(np.cos(k) * R * 0.96, y + np.sin(k) * R * 0.96) for k in a] + [(0, y - R * 0.3)], 20, 0.9), "inkpaper", PAPER)
    for x, z, k in ((-0.02, -0.01, 0.055), (0.018, -0.02, 0.075), (0.03, 0.01, 0.04)):
        at.add(lathe([(k * 0.55, 0), (k * 0.3, k * 0.45), (0.003, k), (0, k)], 7, 0.3).move(x, y - R * 0.32, z), "inkbrush", AZURITE * 0.8, wear=0.3)
        at.add(lathe([(k * 0.27, k * 0.53), (0.004, k * 1.05), (0, k * 1.05)], 7, 0.3).move(x, y - R * 0.32, z), "inkpaper", PAPER)
    g = np.random.default_rng(8)
    for _ in range(16):
        d = norm(g.normal(size=3)) * R * 0.85 * g.uniform(0.2, 1) ** 0.5
        if d[1] > -0.01:
            at.add(icosphere(0).scale(0.0016).move(d[0], y + d[1], d[2]), "inkpaper", PAPER)


def ink_doorway(s, x, w, h, y=0.0, thick=0.2):
    """the strokes round an open doorway, seen from both sides of the wall"""
    for z, d in ((0.0, 0.01), (-thick, -0.01)):
        for k in (-1, 1):
            stroke(s, [(x + k * (w / 2 + 0.035), y - 0.02, z), (x + k * (w / 2 + 0.055), y + h * 0.5, z + d), (x + k * (w / 2 + 0.035), y + h + 0.05, z)], 0.055, bone, INK, 0.35, seg=7)
        stroke(s, [(x - w / 2 - 0.22, y + h + 0.05, z + d), (x, y + h + 0.035, z + 2 * d), (x + w / 2 + 0.25, y + h + 0.10, z + d)], 0.07, bone, INK, 0.35, seg=7)
    s.add(box(w + 0.16, 0.08, thick + 0.16, 0.015).move(x, y + 0.012, -thick / 2 + 0.02), "inkbrush", MIST)


def ink_leaf(l, w, h, rng, side=1):
    """one dark leaf, from the hinge at x = 0 towards +x or -x: three boards of wash, two bars, a ring"""
    for i in range(3):
        l.add(box(w / 3 - 0.004, h, 0.042).shift_uv(rng.uniform(0, 5), i * 0.3).move(side * w * (i + 0.5) / 3, h / 2, 0), "inkbrush", tone(rng, SOOT, 0.14), wear=0.55, phase=rng.uniform())
    l.add(box(w - 0.02, h - 0.02, 0.012, grain=0).move(side * w / 2, h / 2, 0), "inkbrush", INK)
    for z in (-1, 1):
        for y in (0.2, 0.8):
            stroke(l, [(side * 0.02, h * y, z * 0.024), (side * w / 2, h * y + 0.008, z * 0.026), (side * (w - 0.02), h * y, z * 0.024)], 0.03, bone, INK, 0.35, flat=(1, 0.5), up=(0, 0, 1), seg=6)
        l.add(tube([(side * (w - 0.09) + np.cos(a) * 0.045, h * 0.5 + np.sin(a) * 0.045, z * 0.032) for a in np.linspace(0, TAU, 11)[:-1]], 0.008, 5, closed=True), "inkbrush", OCHRE)


def _ink_room(H, roof, hx, hz, F, T, dx, dw, dh):
    """Shiju's room: words drying on two lines, words in a hundred drawers, and one line of a poem on the table that will not close. hx, hz: its half size within the walls"""
    import furniture as Fu
    import home
    import trifles as Tr
    r, rng = H.r, H.rng
    wall = {"front": r.sub((0, 0, hz), PI), "back": r.sub((0, 0, -hz)), "right": r.sub((hx, 0, 0), -PI / 2), "left": r.sub((-hx, 0, 0), PI / 2)}
    white_wall(wall["front"], hx, F, T, [(-dx - dw / 2, F, -dx + dw / 2, F + dh)], lambda x: roof.y(-x, hz) - 0.1, damp=0.4)
    white_wall(wall["back"], hx, F, T, [(-0.1, F + 0.95, 0.9, F + 1.7)], lambda x: roof.y(x, hz) - 0.1, damp=0.4)
    white_wall(wall["right"], hz, F, T, [(-0.45, F + 1.0, 0.45, F + 1.65)], lambda x: roof.y(hx, x) - 0.1, damp=0.4)
    white_wall(wall["left"], hz, F, T, [], lambda x: roof.y(-hx, x) - 0.1, damp=0.4)
    ink_window(wall["back"], 0.4, F + 0.95, 1.0, 0.75, rng, glow=0.6)
    ink_window(wall["right"], 0, F + 1.0, 0.9, 0.65, rng, glow=0.6)
    moon_window(wall["front"], -1.25, F + 1.22, 0.62, rng, glow=0.6)
    boards(r, -hx, hx, -hz, hz, F + 0.03, rng, 0.3)
    Y = F + 0.03
    # posts and beams, each one stroke
    for x in (-hx + 0.03, hx - 0.03):
        for z in (-hz + 0.03, hz - 0.03):
            bent_post(r, x, z, Y, roof.y(x, z) - 0.05, 0.06, foot=False, solid=False)
    for x in (-0.42, 1.62):
        bent_post(r, x, -hz + 0.02, Y, T + 0.55, 0.05, foot=False, solid=False)
    for name, l in (("front", hx), ("back", hx), ("left", hz), ("right", hz)):
        stroke(wall[name], [(-l, T - 0.02, 0.02), (0, T + 0.02, 0.02), (l, T - 0.01, 0.02)], 0.055, bone, INK, 0.4)
    stroke(r, [(-hx, 3.02, 0), (0, 3.07, 0), (hx, 3.03, 0)], 0.085, bone, INK, 0.45, per=8)
    for x in (-1.45, 1.3):
        stroke(r, [(x, T + 0.12, -hz), (x + 0.02, T + 0.17, 0), (x, T + 0.12, hz)], 0.07, bone, INK, 0.45)
    # hills somebody began on the plaster, over the bed, and went to sleep
    w = wall["left"]
    pic = lambda pts: [(x, F + y, 0.022) for x, y in pts]
    for pts, ww, how, col, dry in (([(0.1, 1.1), (0.55, 1.66), (0.85, 2.02), (1.12, 1.5), (1.5, 1.12)], 0.17, leaf, SOOT, 0.7), ([(-0.55, 1.12), (-0.1, 1.4), (0.2, 1.62), (0.5, 1.3), (0.8, 1.1)], 0.12, leaf, WASH, 0.7),
                                 ([(-1.5, 1.05), (-0.9, 1.22), (-0.5, 1.3), (-0.1, 1.06)], 0.10, leaf, MIST * 0.8, 0.6), ([(-1.6, 0.96), (0.0, 0.93), (1.55, 0.98)], 0.045, lift, WASH, 0.6)):
        lick(w, pic(pts), ww, (0, 0, 1), how, col, dry, per=8)
    # the table: one long sheet, a line laid out on it word by word, and a gap
    tx, tz = 0.62, 0.05
    t = r.sub((tx, Y, tz))
    Fu.low_table(t, rng, 1.75, 0.82, 0.34, SOOT * 1.6)
    top = t.sub((0, 0.348, 0))
    q = np.array([[(x, 0.004 + (0.03 * max(0, abs(x) - 0.7) ** 1.0), z) for x in np.linspace(-0.78, 0.78, 12)] for z in (-0.17, 0.17)])
    top.add(sheet(q, (0, 1, 0)), "inkpaper", PAPER)
    for i, c in enumerate("人中火大月 春"):
        x = -0.63 + i * 0.21
        if c == " ":
            enso(Lying(top, (x, 0.008, 0)), (0, 0, 0), 0.075, 0.009, a0=1.0, color=WASH, seg=4, n=30)
        else:
            word(top.sub((x, 0.008, rng.uniform(-0.012, 0.012)), rng.uniform(-0.09, 0.09)), c, 0.17, SILK * 1.1, True)
    for i, (x, z, a) in enumerate(((-0.66, -0.30, 0.5), (-0.44, -0.28, -0.7), (-0.52, 0.31, 0.3), (0.44, 0.29, 0.9), (0.66, 0.29, -0.3), (0.60, 0.33, 1.6))):
        word(top.sub((x, 0.002 + 0.003 * i, z), a), WORDS[i * 5 % 12], 0.12, OLD * 1.1 if i % 2 else PAPER, True, 0.06)
    slab_of_ink(top.sub((-0.12, 0, 0.30), 0.1), 0.22, 0.16, 0.045)
    cup(top.sub((0.16, 0, -0.29)))
    for i, z in enumerate((0.27, 0.32)):
        top.add(tube([(0.05, 0.012, z), (0.32, 0.010, z + 0.03)], 0.006, 5), "inkbrush", OLD)
        top.add(tube([(0.05, 0.012, z), (0.02, 0.012, z - 0.003), (-0.01, 0.010, z - 0.007)], [0.010, 0.008, 0.001], 6), "inkbrush", INK)
    Tr.cushion(r.sub((tx + 0.12, Y, tz - 0.68)), rng, 0.26, 0.09, AZURITE)
    r.mark("seat_1", (tx + 0.12, Y + 0.08, tz - 0.64), 0)
    r.mark("look_1", (tx, Y, tz + 0.62), PI)
    for i in range(7):                     # what did not fit lies about
        a = i * 2.4 + 0.6
        word(r.sub((tx - 0.1 + np.cos(a) * (1.05 + 0.12 * (i % 3)), Y + 0.002, tz + np.sin(a) * (0.62 + 0.13 * (i % 2))), a * 1.7), WORDS[(i * 7 + 2) % 12], 0.13, tone(rng, PAPER, 0.08), True, 0.09)
    # drawers under the window
    c = word_drawers(r.sub((0.42, Y, -hz)), rng)
    Tr.papers(c.sub((-0.38, 0, 0.0), 0.15), rng, 4, weight=False)
    paperweight(c.sub((-0.36, 0.008, 0.02), 0.5))
    r.mark("look_2", (0.1, Y, -hz + 0.72), PI)
    Tr.brush_pot(c.sub((0.12, 0, -0.03)), rng, 6, PAPER)
    Tr.oil_lamp(c.sub((0.46, 0, 0.0)), rng, OCHRE)
    # the line she has been saying for seven years
    s = wall["back"].sub((1.98, F + 2.02, 0.03))
    s.add(sheet([[(-0.2, -1.42, 0), (0.2, -1.42, 0)], [(-0.2, 0, 0), (0.2, 0, 0)]], (0, 0, 1)), "inkpaper", SILK)
    s.add(sheet([[(-0.155, -1.32, 0.003), (0.155, -1.32, 0.003)], [(-0.155, -0.12, 0.003), (0.155, -0.12, 0.003)]], (0, 0, 1)), "inkpaper", PAPER)
    for y in (0.0, -1.42):
        stroke(s, [(-0.25, y, 0.01), (0, y + 0.004, 0.012), (0.25, y, 0.01)], 0.017, bone, INK, 0.2, seg=6)
    for i, k in enumerate("人中火 大"):
        y = -0.25 - i * 0.235
        if k == " ":
            s.add(sheet([[(-0.1, y - 0.1, 0.005), (0.1, y - 0.1, 0.005)], [(-0.1, y + 0.1, 0.005), (0.1, y + 0.1, 0.005)]], (0, 0, 1)), "inkpaper", OLD * 1.08)
        else:
            s.add(Tr.sign(k, 0, y, 0.19, 0.13).move(0, 0, 0.006), "inkbrush", INK, wear=0.4)
    r.mark("look_3", (1.9, Y, -hz + 0.62), PI)
    # rolls and books along the right wall, a stove in the corner
    Fu.shelf(r.sub((hx, Y, -0.98), -PI / 2), rng, 0.86, 1.35, 4, ("boxes", "scrolls", "books", "scrolls"), 0.3, OLD * 0.75)
    Fu.round_stove(r.sub((hx - 0.42, Y, hz - 0.42), -PI / 2 - 0.35), rng, 0.2, 0.7, 1.95, 0.55, light=0.55)
    Tr.scroll_jar(r.sub((hx - 0.28, Y, 0.35)), rng, 8, 0.13, 0.36, PAPER * 0.9)
    # her bed at the back on the left, a jar with a lid beside it
    Fu.bed(r.sub((-hx + 0.52, Y, -hz)), rng, 0.92, 1.8, 0.34, SOOT * 1.5, (AZURITE, SILK, MIST, OCHRE), PAPER)
    r.mark("bed_1", (-hx + 0.52, Y + 0.42, -hz + 0.92), 0)
    j = r.sub((-0.86, Y, -hz + 0.34))
    j.add(lathe([(0, 0), (0.17, 0), (0.25, 0.14), (0.26, 0.30), (0.19, 0.44), (0.17, 0.47), (0.19, 0.50), (0, 0.50)], 22, 0.8), "inkbrush", MALACHITE * 0.55, wear=0.2, glow=0.4)
    j.add(lathe([(0, 0.495), (0.215, 0.495), (0.22, 0.52), (0.08, 0.55), (0.045, 0.60), (0, 0.61)], 18, 0.7), "inkbrush", OLD * 0.8, wear=0.3)
    for k in (-1, 1):                      # strips of paper over the lid: it stays shut
        lick(j, [(k * 0.10, 0.553, 0.10), (k * 0.12, 0.525, 0.20), (k * 0.125, 0.48, 0.228), (k * 0.13, 0.36, 0.255)], 0.05, [(0, 1, 0.3), (0, 0.6, 1), (0, 0, 1), (0, 0.3, 1)], even, PAPER, 0.0, per=1, kind="inkpaper")
    s = j.sub((0, 0.26, 0.262))
    s.add(sheet([[(-0.07, -0.09, 0.0), (0.07, -0.09, 0.0)], [(-0.07, 0.09, 0.0), (0.07, 0.09, 0.0)]], (0, 0, 1)), "inkpaper", PAPER)
    for q in ([(-0.04, 0.05), (0.04, -0.05)], [(0.045, 0.055), (-0.04, -0.05)]):      # a cross: wrong ones
        lick(s, [(a, b, 0.002) for a, b in q], 0.02, (0, 0, 1), bone, INK, 0.3)
    j.post((0, 0, 0), 0.24, 0.55)
    r.mark("play_1_paper", (-0.72, Y, -hz + 0.80), PI)
    # by the door: hat, bag, the basket she goes out with
    Tr.pegs(wall["front"].sub((2.06, F + 1.62, 0.0)), rng, ("hat", "bag"), 0.42, SOOT, (AZURITE, MIST, SOOT))
    b = r.sub((-2.12, Y, hz - 0.30))
    basket(b, 0.21, 0.34, rng)
    for i in range(6):
        a = i * 2.4
        word(Lying(b, (np.sin(a) * 0.09, 0.30 + 0.022 * i, np.cos(a) * 0.09), a, 0.3), WORDS[(i * 5 + 1) % 12], 0.14, PAPER, True, 0.1)
    Tr.shoes(r.sub((-1.88, Y, hz - 0.62), PI / 2), rng, ("clogs",))
    # words on two lines, drying
    for z, y0, y1, n, k0 in ((-0.80, 2.50, 2.44, 14, 0), (0.86, 2.42, 2.49, 13, 5)):
        t_ = np.linspace(0, 1, 25)[:, None]
        a, b = V(-hx, y0, z), V(hx, y1, z)
        cord = a + (b - a) * t_ - V(0, 0.13, 0) * 4 * t_ * (1 - t_)
        r.add(tube(cord, 0.005, 4), "inkbrush", SOOT)
        for i in range(n):
            u = (i + 0.5 + rng.uniform(-0.2, 0.2)) / n
            if rng.uniform() < 0.12:
                continue
            p = V(*[np.interp(u, t_[:, 0], cord[:, d]) for d in range(3)])
            e = r.sub(p, (0.0 if z < 0 else PI) + rng.uniform(-0.3, 0.3))
            word(e.sub((0, -0.012, 0)), WORDS[(i * 7 + k0) % 12], rng.uniform(0.14, 0.2), tone(rng, PAPER if i % 4 else OLD, 0.06), curl_=0.05)
            e.add(box(0.014, 0.05, 0.018).move(0, -0.012, 0), "inkbrush", OLD * 0.8)
    ink_lantern(r.sub((tx - 0.35, 3.02, 0)), 0.19, 0.44, light=1.0, hook=0.16)
    home.daylight(r, (-0.7, F + 1.5, 0.95), 1.0, 5.5)
    H.room.inside((0, F - 0.2, 0), (2 * hx, 4.3, 2 * hz))


class Lying(At):
    """a frame on its back: what is drawn upright in it lies, its face up. dip: tipped back up by this much"""

    def __init__(self, at, p, yaw=0.0, dip=0.0):
        super().__init__(at.m, at.point(p), at.yaw + yaw, at.size)
        self.dip = dip

    def add(self, part, kind, color=C.stone, **k):
        return super().add(part.rot_x((self.dip if self.dip else -PI / 2)), kind, color, **k)


def robe(at, rng, w, l, color, trim):
    """a robe drying on a line, arms spread along it: long sleeves that move"""
    out = [(-0.5, 0), (0.5, 0)]
    f = rng.uniform(0, 6)
    sway = lambda p: np.clip(-p[:, 1] / l, 0, 1) * 0.6
    X = np.linspace(-0.5, 0.5, 15)
    deep = np.where(np.abs(X) < 0.19, 1.0, 0.42 + 0.10 * np.abs(X)) * l
    v = np.linspace(0, 1, 6)[:, None]
    q = np.stack([np.broadcast_to(X * w, (6, 15)), -deep * v, 0.05 * np.sin(X * 19 + f) * v + 0.02 * np.sin(X * 31)], -1)
    s = sheet(q, (0, 0, 1))
    k = np.abs(s.pos[:, 0] / w) < 0.19
    p = s.clone().merge(s.clone().move(0, 0, -0.012).invert())
    at.add(p, "inkbrush", color, wear=0.1, sway=sway, phase=0.4)
    for e in (1, -1):
        lick(at, [(-0.05 * w, -0.0, 0.02 * e), (0.0, -0.2 * l, 0.03 * e), (0.07 * w, -0.45 * l, 0.03 * e)], 0.05, (0, 0, e), even, trim, 0.2, sway=0.15, phase=0.4)


# ---------------------------------------------------------------- stones


def scholar_rock():
    """a stone somebody carried here because of its holes, 3.6 m tall. Its low shelf in front is level: something round could stand there"""
    m = Model("scholar_rock")
    S = 1.05

    smax = lambda a, b, k: -smin(-a, -b, k)

    def fn(P):
        x, y, z = P.T
        w = 0.20 * cloud(P, 0.8, 4, 2)
        q = P + np.stack([w, 0 * w, -w], 1)
        d = limb(q, [(0.85, -1.4, 0.55), (0.95, 0.5, 0.5), (0.62, 1.5, 0.6), (0.30, 2.3, 0.4), (-0.25, 3.0, 0.35), (-0.75, 3.35, 0.3)], [0.8, 0.46, 0.50, 0.40, 0.42, 0.22])
        d = smin(d, limb(q, [(-0.85, -1.4, 0.45), (-0.98, 0.6, 0.5), (-0.80, 1.5, 0.4), (-0.98, 2.35, 0.32)], [0.75, 0.36, 0.33, 0.24]), 0.30)
        d = smin(d, limb(q, [(-0.85, 1.75, 0.38), (-0.1, 2.02, 0.45), (0.5, 1.9, 0.5)], [0.24, 0.22, 0.3]), 0.22)
        d = smin(d, limb(q, [(0.55, 2.35, 0.4), (1.05, 2.72, 0.36), (1.28, 2.62, 0.34)], [0.26, 0.24, 0.12]), 0.18)
        for c, r, lean_ in (((0.66, 1.52), (0.17, 0.27), 0.3), ((-0.22, 3.02), (0.20, 0.13), -0.5), ((0.33, 2.42), (0.10, 0.17), 0.4), ((-0.98, 1.02), (0.11, 0.20), 0.0)):
            u, v = x - c[0], y - c[1]                                                   # eyes worn right through, wider on the outside
            u, v = u * np.cos(lean_) + v * np.sin(lean_), v * np.cos(lean_) - u * np.sin(lean_)
            open_ = 1 + 0.9 * (z - 0.42) ** 2
            d = smax(d, -(np.hypot(u / r[0], v / r[1]) - open_) * min(r), 0.07)
        for c, r in (((1.45, 1.1, 0.40), 0.20), ((-0.72, 1.62, -0.02), 0.12), ((1.0, 0.9, 1.08), 0.18), ((-1.36, 1.7, 0.4), 0.12)):
            d = smax(d, r - np.linalg.norm(P - V(*c), axis=1), 0.08)                     # hollows that stopped half way
        d += 0.05 * np.abs(cloud(P * [1.0, 0.55, 1.0], 1.5, 8, 2)) - 0.02
        a = np.arctan2(x, -z - 0.45)                                                    # the shelf: a tongue of rock, thinner below
        edge = 1.0 + 0.10 * np.sin(a * 2 + 0.7) + 0.06 * np.sin(a * 5 + 2) - 0.26 * ease(S - 0.10, S - 0.60, y) + 0.50 * ease(0.45, -1.2, y) + 0.16 * cloud(P * [1.3, 0.8, 1.3], 1.2, 12) * ease(S - 0.05, S - 0.4, y)
        shelf = smax((np.hypot(x * 0.84, z + 0.38) - edge) * 0.8, y - S, 0.05)
        d = smin(d, shelf, 0.22)
        d = np.maximum(d, np.where(np.hypot(x, z + 0.50) < 0.84, y - S, -1))
        return np.maximum(d, -1.55 - y)
    m.add(surface(fn, (-2.1, -1.7, -2.0), (2.1, 3.9, 1.8), 0.085), "inkrock", np.full(3, 1.25))
    block(m, surface(fn, (-2.1, -1.7, -2.0), (2.1, 3.9, 1.8), 0.30))
    m.mark("top", (0, S, -0.55))
    return m.save(rays=32, far=1.5)


def poem_rock():
    """a standing rock with one smooth face, 6 by 3 m, from y 0.6 to 3.6, ruled like a page. Three places in it are empty"""
    m, rng, h = build("poem_rock", 541)
    Z = 0.9                                    # the face, towards the reader
    p = icosphere(4)
    q = p.pos
    a = np.abs(q)
    k = (a[:, 0] ** 5 + a[:, 1] ** 4 + a[:, 2] ** 4) ** (-1 / 4.6)
    q = q * k[:, None] * [3.75, 3.35, 1.35] + V(0, 1.0, -0.15)
    r = cloud(p.pos * [1, 0.45, 1], 2.2, 6)
    q = q * [1, 1, 1] + p.pos * (0.42 * r + 0.22 * cloud(p.pos * [1, 0.4, 1], 5.0, 9))[:, None]
    q[:, 1] += 0.30 * np.sin(q[:, 0] * 0.8 + 0.6) * (q[:, 1] > 2)
    face = (np.abs(q[:, 0]) < 3.12) & (q[:, 1] > 0.5) & (q[:, 1] < 3.70) & (q[:, 2] > 0)
    q[:, 2] = np.where(q[:, 2] > 0, np.where(face, Z - 0.02, np.minimum(q[:, 2], Z + 0.16 * r + 0.10)), q[:, 2])
    p.pos = q
    h.add(smooth_normals(p), "inkrock", np.full(3, 1.2))
    block(m, sheet([[h.point(b) for b in a] for a in (((-3.6, -1.5, Z + 0.05), (3.6, -1.5, Z + 0.05)), ((-3.5, 3.9, Z), (3.5, 3.9, Z)))], (0, 0, -1)), both=True)
    h.hull([(x, y, z) for x in (-3.7, 3.7) for y in (-1.5, 3.2) for z in (-1.2, Z)] + [(x, 4.1, z) for x in (-2.6, 2.6) for z in (-0.8, Z - 0.1)])
    gx, gy = np.meshgrid(np.linspace(-1, 1, 49), np.linspace(-1, 1, 27))   # the smooth part, its edge left as the chisel left it
    a = np.arctan2(gy, gx)
    near = np.maximum(np.abs(gx), np.abs(gy)) ** 6
    rough = near * (0.05 * np.sin(a * 11) + 0.06 * np.sin(a * 5 + 1) + 0.03 * np.sin(a * 23 + 2) - 0.10 * (gx * gy) ** 4)
    face = sheet(np.stack([gx * (3.22 + rough), 2.1 + gy * (1.68 + rough), Z + 0.05 - 0.12 * near ** 5], -1), (0, 0, 1))
    face.uv = face.pos[:, [1, 0]]
    edge = lambda p: ease(0.86, 1.02, np.maximum(np.abs(p[:, 0]) / 3.22, np.abs(p[:, 1] - 2.1) / 1.68))
    h.add(face, "inkbrush", lambda p: SILK * (1.0 - 0.06 * np.sin(p[:, 0] * 1.1 + p[:, 1] * 0.7) - 0.62 * edge(p))[:, None], wear=lambda p: 0.3 * edge(p))
    f = h.sub((0, 0, Z + 0.05))
    for x in np.arange(-2.45, 2.5, 0.7) - 0.35:
        lick(f, [(x, 3.42, 0), (x + rng.uniform(-0.012, 0.012), 2.1, 0), (x, 0.78, 0)], 0.014, (0, 0, 1), bone, MIST, 0.5, per=6)
    lick(f, [(2.8, 3.42, 0), (2.8, 2.1, 0), (2.8, 0.78, 0)], 0.014, (0, 0, 1), bone, MIST, 0.5, per=6)
    for y in (0.72, 3.48):
        lick(f, [(-2.86, y, 0), (0, y + 0.01, 0), (2.86, y, 0)], 0.035, (0, 0, 1), bone, WASH, 0.6, per=10)
    for i, (x, y) in enumerate(((1.75, 2.45), (0.35, 1.55), (-1.75, 2.1))):
        s = 0.62
        f.add(box(s, s, 0.012, div=(8, 8, 1)).move(x, y, 0.004), "inkpaper", PAPER * 1.03, glow=0.10)
        w = s / 2 + 0.02
        for a, b in (((-w, w), (w, w)), ((w, w), (w, -w)), ((w, -w), (-w, -w)), ((-w, -w), (-w, w))):
            a, b = V(*a), V(*b)
            d = (b - a) * 0.09
            a, b = a - d, b + d
            stroke(f, [(x + a[0], y + a[1], 0.012), (x + (a[0] + b[0]) / 2, y + (a[1] + b[1]) / 2 + 0.006, 0.014), (x + b[0], y + b[1], 0.012)], 0.026, bone, INK, 0.4, flat=(0.7, 1), up=(0, 0, 1))
        f.mark(f"gap_{i + 1}", (x, y, 0.012))
    seal(f, -2.45, 1.02, 0.008, 0.24)
    for i in range(7):  # loose stones at its foot
        x = rng.uniform(-3.6, 3.6)
        g = icosphere(2)
        g.pos = g.pos * (1 + 0.2 * cloud(g.pos, 1.6, i))[:, None] * V(1, 0.55, 0.9) * rng.uniform(0.22, 0.5)
        h.add(smooth_normals(g).move(x, 0.0, Z + rng.uniform(0.35, 0.9)), "inkrock", np.ones(3))
    return m.save(rays=32, far=2.0)


def seal_stone():
    """a seal nobody could lift, 2 m: soapstone, three old signs on its front, a beast asleep on top"""
    m, rng, h = build("seal_stone", 551)
    jade = hexcol(0xB4B5A0)
    w, H = 0.98, 1.22
    p = box(w, H, w, 0.05, 2, (6, 8, 6), grain=1)
    p = p.warp(lambda q: q * np.stack([1 - 0.05 * (q[:, 1] / H + 0.5), np.ones(len(q)), 1 - 0.05 * (q[:, 1] / H + 0.5)], 1) + 0.010 * np.stack([cloud(q, 2.4, k) for k in range(3)], 1), 1e-4)
    veins = lambda q: jade * (0.92 + 0.18 * cloud(q * [1, 0.6, 1], 1.7, 2))[:, None] + (OCHRE - jade) * (0.35 * ease(0.25, 0.7, cloud(q, 1.2, 9)))[:, None]
    h.add(p.move(0, H / 2, 0), "inkbrush", veins, wear=0.0, glow=0.25)
    # its foot stands in red paste, a little of which has crept up
    h.add(box(w + 0.02, 0.10, w + 0.02, 0.04, 2, (8, 1, 8)).move(0, 0.05, 0), "cinnabar", CINNABAR * 0.8, wear=0.7)
    for k in range(4):
        s = h.sub((0, 0, 0), k * PI / 2)
        for i in range(5):
            x = -0.40 + 0.2 * i + rng.uniform(-0.05, 0.05)
            lick(s, [(x, 0.06, w / 2 + 0.004), (x + 0.01, 0.16 + 0.10 * rng.uniform(), w / 2 - 0.0)], 0.10, (0, 0, 1), lift, CINNABAR * 0.8, 0.3, per=4, kind="cinnabar", off=0.012)
    h.add(box(w + 1.0, 0.8, w + 0.9, 0.08, grain=0).move(0, -0.41, 0), "inkbrush", MIST * 0.8, wear=0.3)
    f = h.sub((0, 0, w / 2 - 0.018))
    frame = [((-0.36, 1.10), (0.36, 1.10)), ((-0.36, 0.30), (0.36, 0.30)), ((-0.36, 1.10), (-0.36, 0.30)), ((0.36, 1.10), (0.36, 0.30))]
    for (a, b), (c, d) in frame:
        stroke(f, [(a, b, 0), ((a + c) / 2, (b + d) / 2, 0.004), (c, d, 0)], 0.022, bone, SOOT, 0.2, flat=(0.8, 1), up=(0, 0, 1), seg=5)
    old = {  # mountain, water, cloud, as they were first drawn
        0: [[(-0.2, 0), (-0.17, 0.13), (-0.1, 0.02)], [(-0.1, 0.02), (0, 0.22), (0.1, 0.02)], [(0.1, 0.02), (0.17, 0.13), (0.2, 0)], [(-0.2, 0), (0, -0.015), (0.2, 0)]],
        1: [[(0.02, 0.2), (-0.03, 0.13), (0.03, 0.06), (-0.02, 0)], [(-0.14, 0.17), (-0.18, 0.12), (-0.13, 0.08)], [(-0.12, 0.06), (-0.16, 0.02), (-0.12, -0.01)], [(0.15, 0.18), (0.12, 0.13), (0.17, 0.09)], [(0.17, 0.06), (0.13, 0.02), (0.16, -0.01)]],
        2: [[(-0.18, 0.19), (0, 0.185), (0.18, 0.19)], [(-0.12, 0.12), (0, 0.115), (0.12, 0.12)], [(0.02, 0.115), (0.12, 0.04), (0.03, -0.02), (-0.06, 0.03), (0.0, 0.07)]]}
    for i, parts in old.items():
        for pts in parts:
            stroke(f, [(x * 1.25, 0.85 - 0.245 * i + y * 0.95, 0.002) for x, y in pts], 0.017, bone, SOOT, 0.2, flat=(0.8, 1), up=(0, 0, 1), seg=5, per=4)
    h.add(beast_asleep().move(0, H - 0.03, 0), "inkbrush", lambda q: jade * (0.72 + 0.30 * ease(H, H + 0.6, q[:, 1]) + 0.10 * cloud(q, 3, 5))[:, None], wear=0.0, glow=0.3)
    for k in (-1, 1):  # closed eyes, a nose, claws, curls of the mane
        stroke(h, [(0.22 + k * 0.10 - 0.05, H + 0.27, 0.425), (0.22 + k * 0.105, H + 0.245, 0.445), (0.22 + k * 0.10 + 0.055, H + 0.265, 0.42)], 0.013, leaf, INK, 0.0, seg=5)
    lick(h, [(0.17, H + 0.215, 0.485), (0.22, H + 0.20, 0.50), (0.27, H + 0.215, 0.485)], 0.035, (0, 0.5, 0.85), leaf, SOOT, 0.0)
    m.solid_box((0, H / 2, 0), (w, H, w))
    m.solid_box((0, -0.41, 0), (w + 1.0, 0.8, w + 0.9))
    m.solid_hull([(x, H, z) for x in (-0.44, 0.44) for z in (-0.44, 0.44)] + [(x, H + 0.5, z) for x in (-0.3, 0.3) for z in (-0.2, 0.25)])
    return m.save(rays=40, far=1.0)


def beast_asleep():
    """a lion-dog curled up, chin on its paws. It looks towards the reader's right"""
    def fn(P):
        d = egg(P, (-0.05, 0.24, -0.06), (0.42, 0.30, 0.34))
        d = smin(d, egg(P, (-0.24, 0.20, 0.10), (0.20, 0.22, 0.24)), 0.08)                    # haunch
        head = smin(egg(P, (0.22, 0.28, 0.20), (0.20, 0.17, 0.19)), egg(P, (0.22, 0.20, 0.38), (0.125, 0.09, 0.12)), 0.06)
        d = smin(d, head, 0.05)
        for k in (-1, 1):
            d = smin(d, limb(P, [(0.22 + k * 0.15, 0.10, 0.1), (0.22 + k * 0.13, 0.06, 0.42)], [0.085, 0.065]), 0.03)
            d = smin(d, egg(P, (0.22 + k * 0.15, 0.42, 0.13), (0.055, 0.075, 0.04), rot((0, 0, 1), k * 0.5)), 0.03)
        a = np.linspace(0, 1, 9)
        tail = np.stack([-0.36 + 0.30 * a**2, 0.20 - 0.10 * a, -0.30 + 0.62 * np.sin(a * 2.0) + 0.15 * a], 1) + np.stack([-0.10 * np.sin(a * PI), 0 * a, 0 * a], 1)
        d = smin(d, limb(P, tail, 0.075 * (1 - 0.35 * a)), 0.025)
        for i in range(9):  # the mane, in curls
            t = -0.9 + 1.8 * i / 8 + PI / 2
            c = V(0.22 + 0.24 * np.cos(t + 0) * 1.0, 0.27 + 0.19 * np.sin(t), 0.08)
            d = smin(d, egg(P, c, (0.075, 0.075, 0.07)), 0.012)
        spine = np.linspace(0, 1, 6)
        for t in spine:
            d = smin(d, egg(P, (0.05 - 0.42 * t, 0.535 - 0.20 * t**2, -0.02 - 0.12 * t), (0.05, 0.045, 0.05)), 0.02)
        return np.maximum(d, -P[:, 1])
    return grain_uv(surface(fn, (-0.65, -0.06, -0.52), (0.62, 0.68, 0.62), 0.026))


def rock_step():
    """a flat stone that hangs in the air, 2.4 m across. One stands on y = 0; it is pale on top so that one dares"""
    m = Model("rock_step")
    at = At(m)
    n = 60
    a = np.linspace(0, TAU, n + 1)
    e = 1.2 * (1 + 0.05 * np.sin(a * 2 + 1) + 0.035 * np.sin(a * 5 + 2) + 0.02 * np.sin(a * 9))
    fac = np.array([gnoise(np.floor((k % TAU) / TAU * 13) * 1.7, 0.3, 5) for k in a]) * 0.10
    fac[-1] = fac[0]
    rows = [(0.0, 0.0, 0), (0.55, 0.0, 0), (0.93, -0.004, 0), (0.985, -0.05, 0.5)]
    top = np.array([np.stack([np.sin(a) * e * f * (1 + fac * w), np.full(n + 1, y), np.cos(a) * e * f * (1 + fac * w)], -1) for f, y, w in rows])
    at.add(sheet(top, (0, 1, 0), top[..., [0, 2]]), "inkbrush", lambda p: SILK * (1 - 0.35 * ease(0.9, 1.25, np.hypot(p[:, 0], p[:, 2])) + 0.06 * cloud(p, 1.2, 3))[:, None], wear=0.0)
    at.add(hanging(47, 1.13, 1.5, 4, 0.0).move(0, -0.05, 0), "inkrock", np.full(3, 0.95))
    t = np.linspace(0, 1, n + 1)
    ring = np.stack([np.sin(a + 0.7) * np.interp(a + 0.7, a, e, period=TAU) * 1.0, np.full(n + 1, -0.065), np.cos(a + 0.7) * np.interp(a + 0.7, a, e, period=TAU) * 1.0], 1)
    stroke(at, ring, 0.055, lambda t: 0.9 + 0.5 * np.sin(t * TAU * 1.5 + 0.6) ** 2 - 0.8 * np.exp(-((1 - t) / 0.05) ** 2), INK, 0.4, seg=6, per=1)
    for x, z, s in ((0.72, -0.62, 1.0), (0.86, -0.44, 0.7), (-0.88, 0.45, 0.85), (0.55, -0.82, 0.6), (-0.72, 0.68, 0.55)):  # moss dots
        at.add(sphere(0.085 * s, 9, 6).scale(1.2, 0.5, 1).move(x, 0.005, z), "inkbrush", MALACHITE * 0.35)
    k = np.arange(14) / 14 * TAU
    c = np.interp(k, a, e, period=TAU) * 0.99
    m.solid_hull(np.vstack([np.stack([np.sin(k) * c, 0 * k, np.cos(k) * c], 1), np.stack([np.sin(k) * c * 0.9, 0 * k - 0.4, np.cos(k) * c * 0.9], 1), [[0, -1.4, 0]]]))
    return m.save(rays=32, far=1.0, floor=None)


def small_cloud():
    """a cloud that bears one, 3 m across: level at y = 0, curls round its rim, a tail drawn off to one side"""
    m = Model("small_cloud")
    at = At(m)
    lumps = [(0.95, 0.15, 0.62), (0.55, 0.85, 0.60), (-0.15, 1.0, 0.62), (-0.85, 0.65, 0.62), (-1.05, -0.05, 0.55), (-0.65, -0.78, 0.60), (0.1, -0.95, 0.58), (0.75, -0.62, 0.60)]

    def fn(P):
        d = egg(P, (0, -0.22, 0), (1.25, 0.34, 1.15))
        for i, (x, z, r) in enumerate(lumps):
            d = smin(d, egg(P, (x, -0.30, z), (r * 0.92, r * (0.62 if i % 2 else 0.54), r * 0.92)), 0.05)
        d = smin(d, limb(P, [(-1.2, -0.35, 0.1), (-1.75, -0.38, 0.28), (-2.2, -0.30, 0.25)], [0.22, 0.13, 0.03]), 0.12)
        d = smin(d, egg(P, (0.15, -0.55, 0), (0.7, 0.25, 0.6)), 0.12)
        level = P[:, 1] - 0.10 * ease(0.95, 1.45, np.hypot(P[:, 0], P[:, 2]))
        return np.maximum(d, level)
    p = surface(fn, (-2.4, -0.95, -1.8), (1.8, 0.3, 1.9), 0.09)
    p.uv = p.pos[:, [0, 2]]
    at.add(p, "inkcloud_cloud", PAPER)
    for i, (x, z, r) in enumerate(lumps):  # each lump of it one curl of thin ink
        c = np.arctan2(x, z)
        out, side = V(np.sin(c), 0, np.cos(c)), V(np.cos(c), 0, -np.sin(c))
        g = curl((0, 0, 0), r * 0.56, 1.35, 2.6 if i % 2 else 0.5, -1 if i % 2 else 1, 22, 0.86)
        mid = V(x, -0.26, z)
        up = r * (0.62 if i % 2 else 0.54)
        P = []
        for u, v, _ in g:
            s, y = u / (r * 0.92), np.clip(v / up * 0.8, -0.95, 0.95)
            q = np.sqrt(max(1 - min(s * s + y * y, 0.98), 0.02))
            P.append(mid + side * u + V(0, y * up - 0.04, 0) + out * q * r * 0.92)
        P = np.array(P)
        P[:, 1] = np.minimum(P[:, 1], 0.07)
        stroke(at, P, 0.030, lift, SOOT, 0.4, seg=6, per=1)
    q = np.array([(-1.05, -0.12, 0.62), (-1.5, -0.2, 0.52), (-1.95, -0.26, 0.40), (-2.35, -0.22, 0.32)])
    stroke(at, q, 0.026, lift, SOOT, 0.4, seg=5)
    k = np.arange(16) / 16 * TAU
    m.solid_hull(np.vstack([np.stack([np.sin(k) * 1.42, 0 * k, np.cos(k) * 1.42], 1), np.stack([np.sin(k) * 1.1, 0 * k - 0.5, np.cos(k) * 1.1], 1)]))
    return m.save(rays=32, far=1.0, floor=None)


# ---------------------------------------------------------------- the globe and the boxes


def snow_globe():
    """the ridge one has come from: a clear ball of glass, 1.24 m, on a foot of black lacquer; 1.5 m in all"""
    m = Model("snow_globe")
    at = At(m)
    R, Y = 0.62, 0.88
    p = sphere(R, 56, 36)
    at.add(p.move(0, Y, 0), "glass", hexcol(0xC4D3D6), wear=0.0)
    rng = np.random.default_rng(3)
    for _ in range(26):  # flakes that never quite settle
        d = norm(rng.normal(size=3)) * R * 0.9 * rng.uniform(0.25, 1) ** 0.5
        if d[1] > -0.12:
            at.add(icosphere(1).scale(rng.uniform(0.0020, 0.0042)).move(d[0], Y + d[1], d[2]), "inkpaper", PAPER)
    lvl = Y - 0.20
    r = np.sqrt(R**2 - 0.20**2) * 0.985
    bowl = [(0, lvl - 0.012), (0.50, lvl - 0.012), (0.535, lvl + 0.006), (0.565, lvl - 0.004), (r, lvl - 0.030)]
    at.add(lathe(bowl[::-1], 64, 2), "inkpaper", PAPER * 1.05)  # snow under the land, blown up against its edge
    a = np.linspace(np.arcsin(-0.245 / R), -PI / 2 + 0.05, 8)
    at.add(lathe([(np.cos(k) * R * 0.985, Y + np.sin(k) * R * 0.985) for k in a[::-1]], 48, 2), "inkbrush", INK, wear=0.0, glow=0.8)
    # the foot: a lacquer ring, a waist, six feet that curl like clouds
    lac = dict(wear=0.0, glow=0.9)
    at.add(lathe([(0, 0.10), (0.40, 0.10), (0.46, 0.13), (0.47, 0.17), (0.41, 0.20), (0.37, 0.23), (0.37, 0.26), (0.44, 0.30), (0.49, 0.35), (0.50, 0.40), (0.475, 0.43), (0.44, 0.42), (0.36, 0.36), (0, 0.33)], 48, 0.7), "inkbrush", INK, **lac)
    for y, q in ((0.150, 0.474), (0.375, 0.502), (0.245, 0.374)):
        at.add(tube([V(np.cos(b) * q, y, np.sin(b) * q) for b in np.linspace(0, TAU, 49)[:-1]], 0.006, 5, closed=True), "inkbrush", OCHRE, glow=0.6)
    for i in range(6):
        s = at.sub((0, 0, 0), i * PI / 3 + PI / 6)
        stroke(s, [(0, 0.15, 0.38), (0, 0.12, 0.47), (0, 0.045, 0.50), (0, 0.02, 0.56), (0, 0.055, 0.60), (0, 0.085, 0.565)], 0.047, lambda t: 1.15 - 0.65 * t, INK, 0.0, 0.9, seg=8)
        lick(s, curl((0, 0.31, 0.452), 0.045, 1.2, 0.5, 1 if i % 2 else -1), 0.012, norm((0, -0.6, 0.8)), lift, OCHRE, 0.0, 0.5, per=1, off=0.016)
    m.solid_cylinder((0, 0, 0), 0.52, 0.42)
    m.shapes.append({"type": "mesh", "tri": (lambda q: q.pos[q.idx][:, ::-1].reshape(-1, 3))(sphere(R, 14, 9).move(0, Y, 0))})
    m.mark("land", (0, lvl, 0))
    return m.save(rays=32, far=0.8)


def cinnabar():
    """a round box of carved red lacquer, no wider than two hands: 0.26 m"""
    m = Model("cinnabar")
    at = At(m, yaw=PI)
    red = CINNABAR
    at.add(lathe([(0, 0), (0.095, 0), (0.105, 0.012), (0.125, 0.03), (0.130, 0.06), (0.128, 0.078), (0, 0.078)], 32, 0.7), "cinnabar", red * 0.85, wear=0.2)
    at.add(lathe([(0.126, 0.076), (0.126, 0.084), (0, 0.084)], 32), "inkbrush", INK, glow=0.6)
    at.add(lathe([(0, 0.082), (0.131, 0.082), (0.133, 0.10), (0.122, 0.128), (0.095, 0.146), (0.088, 0.143), (0, 0.150)], 32, 0.7), "cinnabar", red, wear=0.2)
    for i in range(10):
        s = at.sub((0, 0, 0), i * TAU / 10)
        for y, k in ((0.045, 1), (0.105, -1)):
            stroke(s, curl((0, y, 0.130 if k > 0 else 0.131), 0.017, 1.1, 0.4, k, 10), 0.0045, lift, red * 0.55, 0, seg=4, per=1, kind="cinnabar")
    cl = [((0.0, 0.0), 0.034, 1.4, 0.3, 1), ((0.05, 0.01), 0.024, 1.1, 2.0, -1), ((-0.05, -0.008), 0.024, 1.1, 5.2, -1), ((0.012, 0.05), 0.022, 1.1, 4.0, 1), ((-0.014, -0.05), 0.022, 1.1, 0.8, 1)]
    for (x, z), r, tr, a0, k in cl:
        q = curl((x, z, 0), r, tr, a0, k, 14)
        stroke(at, np.stack([q[:, 0], np.full(14, 0.151), q[:, 1]], 1), 0.0055, lift, red * 0.5, 0, seg=4, per=1, kind="cinnabar")
    m.solid_cylinder((0, 0, 0), 0.13, 0.15)
    return m.save(rays=32, far=0.15)


def ink_box():
    """a keepsake: an open box of dark brass on a stone, the ink in it as still as a night"""
    m = Model("ink_box")
    y = seat_stone(m, 33, 0.36, 0.15)
    m.bins["inkbrush"] = [(p, (c @ [0.3, 0.6, 0.1])[:, None] * V(1, 1, 1.03), a * [0, 0, 1, 1] + [0.2, 0, 0, 0], s) for p, c, a, s in m.bins.pop("stone")]
    at = At(m, yaw=PI)
    dark = hexcol(0x4B4A42)
    prof = [(0, 0), (0.17, 0), (0.185, 0.015), (0.215, 0.04), (0.222, 0.10), (0.215, 0.145), (0.20, 0.15), (0.195, 0.12), (0, 0.10)]
    at.add(lathe(prof, 40, 0.7).move(0, y, 0), "inkbrush", dark, wear=0.1, glow=0.7)
    at.add(lathe([(0.197, 0.132), (0, 0.132)], 40).move(0, y, 0), "inkbrush", INK * 0.35, glow=1.0)
    at.add(lathe([(0.2, 0.146), (0.223, 0.150), (0.223, 0.158), (0.205, 0.158)], 40).move(0, y, 0), "inkbrush", OCHRE, glow=0.8)
    lid = lathe([(0, 0.05), (0.12, 0.046), (0.19, 0.03), (0.222, 0.0), (0.222, -0.03), (0.21, -0.03), (0.205, -0.005), (0.0, 0.02)][::-1], 40, 0.7)
    f = lambda p: p.rot_x(-1.28).move(0, y + 0.335, -0.235)
    at.add(f(lid), "inkbrush", dark, wear=0.1, glow=0.7)
    at.add(f(lathe([(0.205, -0.032), (0.224, -0.032), (0.224, -0.022)], 40)), "inkbrush", OCHRE, glow=0.8)
    for pts, w in (([(-0.12, -0.02), (-0.05, 0.10), (0.0, 0.0)], 0.022), ([(-0.03, -0.01), (0.05, 0.13), (0.13, -0.02)], 0.03), ([(-0.13, -0.05), (0.0, -0.045), (0.14, -0.055)], 0.012)):  # hills scratched inside the lid
        s = np.array([(x, 0.012, -z) for x, z in pts])
        q = s @ rot((1, 0, 0), -1.28).T + V(0, y + 0.335, -0.235)
        lick(at, q, w, rot((1, 0, 0), -1.28) @ V(0, -1, 0), leaf, SILK, 0.2, off=0.004)
    for x in (-0.05, 0.05):
        at.add(tube([(x, y + 0.13, -0.225), (x, y + 0.15, -0.245), (x, y + 0.13, -0.255)], 0.010, 6), "inkbrush", OCHRE, glow=0.8)
    m.mark("inside", (0, y + 0.137, 0))
    return m.save(rays=32, far=0.4)


# ---------------------------------------------------------------- the empty part of the paper


def ink_boat():
    """one stroke with a man's weight in it: 5.4 m, a low mat roof amidships. Water at y = 0, bow towards -z"""
    m, rng, h = build("ink_boat", 561)
    t = np.linspace(-1, 1, 25)                 # -1 stern, 1 bow (towards the viewer, +z)
    half = 0.66 * (1 - np.abs(t) ** 2.6) ** 0.75 * (1 - 0.12 * t) + 0.035
    rail = 0.34 + 0.62 * np.where(t > 0, t, -t * 0.94) ** 3.0
    keel = -0.20 + (rail + 0.13) * np.abs(t) ** 5
    z = t * 2.7
    girth = [(0.0, 0.0), (0.45, 0.02), (0.78, 0.18), (0.94, 0.55), (1.0, 1.0)]
    def hull(shrink=0.0, lift_=0.0):
        rows = []
        for f, g in [(-a, b) for a, b in girth[:0:-1]] + girth:
            rows.append(np.stack([f * np.maximum(half - shrink, 0.01), keel + lift_ + (rail - keel - lift_) * g, z], -1))
        return np.array(rows)
    out, inn = hull(), hull(0.035, 0.05)
    k = np.repeat(z[None], len(out), 0)
    v = np.repeat(np.arange(len(out))[:, None] * 0.25, len(z), 1)
    h.add(smooth_normals(sheet(out, lambda p: p * [1, 0, 0] + V(0, -0.6, 0), np.stack([k, v], -1)), 1e-4), "inkbrush", INK * 1.3, wear=0.5)
    h.add(smooth_normals(sheet(inn, lambda p: p * [-1, 0, 0] + V(0, 0.6, 0), np.stack([k, v], -1)), 1e-4), "inkbrush", OLD * 0.7, wear=0.2)
    for s in (-1, 1):
        P = np.stack([s * half, rail + 0.01, z], -1)[::2]
        stroke(h, P, 0.05, lambda t: 0.7 + 0.5 * np.exp(-((t - 0.35) / 0.25) ** 2), INK, 0.3, per=2)
    stroke(h, [(0, rail[-1] - 0.15, z[-1] - 0.05), (0, rail[-1] + 0.05, z[-1] + 0.06), (0, rail[-1] + 0.28, z[-1] + 0.05)], 0.06, lift, INK, 0.3)
    stroke(h, [(0, rail[0] - 0.15, z[0] + 0.05), (0, rail[0] + 0.05, z[0] - 0.10), (0, rail[0] + 0.12, z[0] - 0.30)], 0.07, lift, INK, 0.3)
    floor = 0.06
    for i in range(13):
        zz = -1.75 + i * 0.29
        w = float(np.interp(zz, z, half)) * 0.86
        h.add(box(2 * w, 0.03, 0.27, grain=0).shift_uv(rng.uniform(0, 5), i).move(0, floor, zz), "inkbrush", tone(rng, OLD, 0.12), wear=0.2)
    h.solid((0, -0.06, 0), (1.05, 0.27, 3.9))
    for s in (-1, 1):
        h.solid((s * 0.61, 0.16, 0), (0.1, 0.55, 3.4))
        for e in (-1, 1):
            h.hull([(s * 0.62, y, e * 1.65) for y in (-0.1, 0.42)] + [(s * 0.2, y, e * 2.6) for y in (0.1, 0.85)] + [(s * 0.52, y, e * 1.65) for y in (-0.1, 0.42)] + [(s * 0.1, y, e * 2.6) for y in (0.1, 0.85)])
    # the mat roof, bent over three hoops
    a = np.linspace(-0.1, PI + 0.1, 15)
    zz = np.linspace(-1.35, 0.15, 6)
    arch = lambda r, zz: np.stack([np.cos(a) * r, 0.42 + np.sin(a) * r * 1.28 + 0.03 * np.sin(zz * 3), np.full_like(a, zz)], -1)
    q = np.array([arch(0.64 + 0.03 * (abs(b + 0.6) / 0.75) ** 2, b) for b in zz])
    uv = np.stack([np.repeat(zz[:, None], 15, 1), np.broadcast_to(a * 0.65, (6, 15))], -1)
    h.add(sheet(q, lambda p: (p - V(0, 0.42, 0)) * [1, 1, 0], uv), "inkbrush", SOOT, wear=0.6)
    h.add(sheet(q * [0.965, 1, 1] - V(0, 0.025, 0), lambda p: (V(0, 0.42, 0) - p) * [1, 1, 0], uv), "inkbrush", OLD * 0.55, wear=0.2)
    for b, r in ((-1.36, 0.052), (-0.6, 0.03), (0.16, 0.055)):
        stroke(h, arch(0.655 + 0.03 * (abs(b + 0.6) / 0.75) ** 2, b), r, bone, INK, 0.3, seg=6, per=1)
    q = np.array([arch(0.66, b)[::2] for b in (-1.35, 0.15)])
    block(m, sheet([[h.point(p) for p in r] for r in q], lambda p: (p - V(0, 0.42, 0)) * [1, 1, 0]), both=True)
    h.add(box(1.0, 0.045, 0.30, 0.01, grain=0).move(0, 0.36, 1.25), "inkbrush", OLD, wear=0.2)
    h.solid((0, 0.30, 1.25), (1.0, 0.16, 0.30))
    basket(h.sub((0.26, floor, 0.62)), 0.2, 0.26, rng)
    jar(h.sub((-0.3, floor, 0.55)), 0.13, 0.28, MALACHITE * 0.6)
    ink_lantern(h.sub((0, 1.18, 0.30)), 0.1, 0.24, light=0.8, hook=0.06)
    stroke(h, [(0.72, 0.52, -2.55), (0.60, 0.46, -0.9), (0.72, 0.62, 1.6)], 0.028, bone, OLD, 0.2)  # the pole
    h.mark("seat", (0, 0.39, 1.25))
    return inked(m).save(rays=32, far=1.2, floor=None)


def fishing_rod():
    """held at the origin, reaching 3.2 m towards -z and up; the line hangs 2.4 m from its tip with a small float and no hook"""
    m = Model("fishing_rod")
    at = At(m, yaw=PI)
    P = [(0, -0.18, -0.42), (0, 0.0, 0.0), (0, 0.62, 1.3), (0, 1.02, 2.4), (0, 1.10, 3.15)]
    stroke(at, P, 0.022, lambda t: 1.0 - 0.86 * t, OLD * 0.8, 0.15, seg=7, per=6)
    for t in (0.18, 0.34, 0.50, 0.66, 0.8):
        q = curve(P, 6)
        i = int(t * (len(q) - 1))
        at.add(tube([q[i], q[i] + (q[i + 1] - q[i]) * 0.14], 0.025 * (1 - 0.8 * t), 7), "inkbrush", SOOT)
    stroke(at, [(0, -0.16, -0.38), (0, -0.07, -0.18), (0, 0.03, 0.08)], 0.030, even, INK, 0.3, seg=7)
    tip = V(0, 1.10, 3.15)
    at.add(tube(curve([tip, tip + V(0.01, -0.8, 0.05), tip + V(0, -1.6, 0.02), tip + V(0, -2.4, 0.03)], 4), 0.0075, 3), "inkbrush", SOOT)
    at.add(lathe([(0, -0.055), (0.012, -0.045), (0.022, 0), (0.010, 0.05), (0.004, 0.10), (0, 0.10)], 9, 2).at(tip + V(0, -2.35, 0.03)), "inkbrush", PAPER)
    return m.save(rays=24, far=0.3, floor=None)


# ---------------------------------------------------------------- those who live here


def blot():
    """点点 without his head, which is nearly all of him: a cup of ink on two thin legs, fists on his hips, a brush across his back"""
    m = Model("blot")
    at = At(m, yaw=PI)
    N, R = 0.45, 0.262
    ink = dict(wear=0.0, glow=1.0)
    a = np.linspace(0, TAU, 41)
    rows = []
    for t in np.linspace(0, 1, 9):
        lip = 0.05 * np.sin(a * 3 + 0.6) + 0.035 * np.sin(a * 5 + 1.9)   # the rim runs like a drop does
        el = -PI / 2 + t * (PI / 2 + 0.05 + lip)
        r = R * (1.045 + 0.02 * np.sin(t * PI)) if t < 0.95 else R * 1.0
        rows.append(np.stack([np.cos(el) * np.sin(a) * r, N + np.sin(el) * r * 1.02, np.cos(el) * np.cos(a) * r], -1))
    at.add(smooth_normals(sheet(np.array(rows), lambda p: p - V(0, N, 0)), 1e-4), "inkbrush", INK, **ink)
    for k in (-1, 1):
        foot = V(k * 0.115, 0.022, 0.05 if k > 0 else 0.03)
        stroke(at, [(k * 0.085, N - 0.22, 0), (k * 0.10, 0.13, 0.012), foot], 0.017, lambda t: 1.25 - 0.45 * t, INK, 0.0, 1.0, seg=8)
        q = sphere(0.045, 14, 9).scale(1.0, 0.50, 1.55).rot_y(k * 0.30).at(foot + V(k * 0.012, 0.002, 0.035))
        at.add(q, "inkbrush", INK, **ink)
        # arms akimbo
        sh = V(k * 0.245, N - 0.075, 0.02)
        stroke(at, [sh, V(k * 0.385, N - 0.10, -0.005), V(k * 0.375, N - 0.175, 0.03), V(k * 0.255, N - 0.20, 0.10)], 0.017, even, INK, 0.0, 1.0, seg=8)
        at.add(sphere(0.031, 12, 8).at((k * 0.245, N - 0.198, 0.105)), "inkbrush", INK, **ink)
    # a sash, and the brush he will be a mountain with
    b = lean(at.sub((0, 0, 0)), (0, 0, 0), 0.0, 0.0)
    s = At(m, (0, 0, 0), PI)
    q = Model("tool")
    brush(At(q), 0.66, 0.0145, OLD, INK, 0.9, 0.01)
    for kind, ps in q.bins.items():
        for p, col, aux, _ in ps:
            s.add(p.move(0.01, -0.33, 0).rot_z(0.86).move(0.0, N - 0.09, -0.297), kind, col, wear=aux[:, 0], glow=aux[:, 1])
    band = []
    for v in np.linspace(0, TAU, 45)[:-1]:
        e = -0.32 + 0.16 * np.sin(v + 0.2)
        band.append((np.sin(v) * np.cos(e) * R * 1.075, N + np.sin(e) * R * 1.075, np.cos(v) * np.cos(e) * R * 1.075))
    at.add(tube(band, 0.0095, 6, closed=True), "inkbrush", SILK)
    m.solid_cylinder((0, 0, 0), 0.27, 0.72)
    m.mark("neck", (0, N, 0))
    return m.save(rays=32, far=0.4)


def blot_head():
    """a round drop, its origin in its middle: it can turn like an eye. A tuft like a brush tip, two pale eyes, a great deal of confidence"""
    m = Model("blot_head")
    at = At(m, yaw=PI)
    R = 0.262
    p = sphere(R, 48, 30)

    def drop(q):
        y = q[:, 1] / R
        k = np.clip(y, 0, 1)
        r = 1 + 0.02 * (1 - y**2) - 0.16 * k**5
        return np.stack([q[:, 0] * r, q[:, 1] * (1 + 0.10 * k**2), q[:, 2] * r], 1)
    at.add(p.warp(drop, 1e-4), "inkbrush", INK, wear=0.0, glow=1.0)
    # the tuft: a wet tip that has just been lifted off
    stroke(at, [(0, 0.22, 0), (0.005, 0.285, -0.005), (0.03, 0.335, -0.015), (0.085, 0.362, -0.02)], 0.088, lambda t: np.interp(t, [0, 0.3, 0.55, 0.8, 1], [1.0, 0.72, 0.48, 0.24, 0.02]), INK, 0.0, 1.0, seg=14, per=6)
    stroke(at, [(-0.02, 0.24, -0.02), (-0.045, 0.30, -0.03), (-0.085, 0.325, -0.03)], 0.030, lift, INK, 0.0, 1.0, seg=8)
    face = lambda x, y, o=0.0: norm(V(x, y, np.sqrt(max(1 - x * x - y * y, 0.01)))) * (R * 1.012 + o)
    for k in (-1, 1):
        x, y = k * 0.30, 0.17 + 0.02 * k
        n = norm(face(x, y))
        big = 0.068 if k > 0 else 0.062
        at.add(sphere(1, 22, 14).scale(big, big * 1.22, big * 0.34).aim(n).at(face(x, y, -0.006)), "inkpaper", PAPER)
        c = face(x - k * 0.055, y + 0.045, 0.016)
        at.add(sphere(1, 14, 9).scale(0.026, 0.031, 0.012).aim(n).at(c), "inkbrush", INK * 0.5, glow=1.0)
        at.add(sphere(1, 8, 6).scale(0.008, 0.008, 0.004).aim(n).at(c + V(0.009, 0.012, 0.010)), "inkpaper", PAPER)
        # brows: paper-pale, one higher than the other
        b = [face(k * q, 0.17 + 0.29 + h_ + 0.03 * (k > 0), 0.010) for q, h_ in ((0.14, -0.035), (0.30, 0.03), (0.47, 0.0))]
        stroke(at, b, 0.0105, bone, MIST, 0.0, seg=6)
    stroke(at, [face(-0.10, -0.115, 0.004), face(0.02, -0.165, 0.004), face(0.15, -0.095, 0.004)], 0.0085, leaf, MIST, 0.0, seg=6)
    m.mark("eyes", (0, 0.05, -R))
    return m.save(rays=24, far=0.12, floor=None)


SHELL = (0.80, 1.06)                          # half width, half length of the tortoise's shell
NECK = V(0, 0.60, 0.93)                       # its joint, in the frame that looks towards the viewer
NAPE = V(0, 0.60, 0.46)                       # where the skull sits on the neck, seen from that joint


def tortoise(walking=False):
    """砚龟 without head and tail: an old carved inkstone that got up one day. The deep end of its pool is over its shoulders.
    walking: without the legs too, which are parts of their own (tortoise_walking.py)"""
    m, rng, h = build("tortoise_walking" if walking else "tortoise", 571)
    rx, rz = SHELL
    skin = hexcol(0x6E6F66)

    def body(P):
        d = egg(P, (0, 0.50, 0), (rx * 0.86, 0.26, rz * 0.92))
        for sx in (-1, 1):
            for z, r in () if walking else ((0.66, 1.0), (-0.66, 0.95)):
                splay = 0.10 * np.sign(z)
                leg = limb(P, [(sx * 0.50, 0.55, z * 0.9), (sx * 0.66, 0.34, z + splay * 0.6), (sx * 0.68, 0.07, z + splay)], [0.23 * r, 0.185 * r, 0.185 * r])
                leg += 0.010 * np.sin(P[:, 1] * 62) * ease(0.10, 0.16, P[:, 1]) * ease(0.40, 0.28, P[:, 1])   # folds of old skin
                d = smin(d, leg, 0.06)
                for i in (-1, 0, 1):
                    d = smin(d, egg(P, (sx * 0.68 + i * 0.10, 0.05, z + splay + 0.17), (0.055, 0.05, 0.075)), 0.025)
        ring = np.hypot(np.hypot(P[:, 0], (P[:, 1] - NECK[1]) * 0.95) - 0.245, P[:, 2] - 0.90) - 0.062   # folds round the neck
        d = smin(d, ring, 0.05)
        hollow = egg(P, (0, NECK[1], 1.0), (0.215, 0.215, 0.34))
        d = np.maximum(d, -hollow)
        d += 0.010 * cloud(P * [1, 2.2, 1], 3.2, 5)
        return np.maximum(d, -P[:, 1])
    h.add(grain_uv(surface(body, (-1.05, -0.06, -1.15), (1.05, 0.86, 1.2), 0.048)), "inkbrush", lambda q: skin * (0.62 + 0.45 * ease(0, 0.7, q[:, 1]) + 0.2 * cloud(q, 2.5, 3))[:, None], wear=0.25)
    # the shell: belly plate, bulge with plates cut into it, and on top the stone
    a = np.linspace(0, TAU, 73)
    s, c = oblong(a, 2.9)
    prof = [(0.80, 0.40), (0.96, 0.47), (1.045, 0.56), (1.06, 0.62), (1.05, 0.69), (1.015, 0.79), (0.95, 0.88), (0.87, 0.95), (0.80, 0.985), (0.77, 0.99)]
    q = np.array([np.stack([s * rx * f, np.full_like(a, y) + 0.035 * np.cos(a * 2) * (y < 0.7), c * rz * f], -1) for f, y in prof])
    h.add(smooth_normals(sheet(q, lambda p: p * [1, 0, 1] + V(0, 0.05, 0)), 1e-4), "inkbrush", lambda p: SOOT * (0.8 + 0.5 * ease(0.5, 0.9, p[:, 1]))[:, None], wear=0.35)
    at = lambda ang, y: V(np.interp(ang % TAU, a, s) * rx, y, np.interp(ang % TAU, a, c) * rz) * [np.interp(y, [k[1] for k in prof], [k[0] for k in prof]), 1, np.interp(y, [k[1] for k in prof], [k[0] for k in prof])]
    n = 14
    for i in range(n):  # plates, each drawn as two strokes and a curl
        b = i * TAU / n + 0.05
        P = [at(b + 0.02 * k, y) * 1.004 for k, y in enumerate((0.64, 0.76, 0.88, 0.97))]
        stroke(h, P, 0.020, lift, INK, 0.2, seg=5, per=3)
        P = np.array([at(b + TAU / n * (0.5 + 0.30 * np.cos(v) * (1 - 0.75 * v / 7)), 0.81 + 0.10 * np.sin(v) * (1 - 0.75 * v / 7)) * [1.012, 1, 1.012] for v in np.linspace(0, 7, 16)])
        stroke(h, P, 0.013, lift, MIST * 0.75, 0.2, seg=5, per=1)
    e = np.array([at(b, 0.635) * [1.015, 1, 1.015] + V(0, 0.035 * np.cos(b * 2), 0) for b in np.linspace(0, TAU, 49)[:-1]])
    h.add(tube(e, 0.028, 6, closed=True), "inkbrush", INK, wear=0.3)
    stone = h.sub((0, 0, 0), PI / 2)  # the deep end to the front
    inkstone_top(stone, rz * 0.80, rx * 0.80, 0.86, 1.09, color=SOOT * 1.25, wide=0.08)
    # an ink stick nobody took away, a crack mended with ochre, moss, one dropped leaf
    h.add(box(0.13, 0.085, 0.46, 0.014, grain=2).rot_x(0.05).rot_y(-0.75).move(0.36, 1.13, -0.60), "inkbrush", INK, wear=0.1)
    h.add(box(0.134, 0.089, 0.11, 0.014, grain=2).move(0, 0, -0.11).rot_x(0.05).rot_y(-0.75).move(0.36, 1.13, -0.60), "inkbrush", OCHRE)
    stroke(h, [(-0.66, 1.03, -0.50), (-0.615, 1.095, -0.46), (-0.54, 1.095, -0.50), (-0.46, 1.075, -0.44), (-0.34, 1.035, -0.47)], 0.013, lift, OCHRE * 1.3, 0.0, 0.5, seg=5, per=4)
    for i in range(26):
        b = rng.choice([2.4, 3.6, 0.9, 5.2]) + rng.normal(0, 0.22)
        k = at(b, 0.70 + 0.24 * rng.uniform())
        r = rng.uniform(0.018, 0.045)
        h.add(sphere(r, 7, 5).scale(1, 0.6, 1).at(k), "inkbrush", MALACHITE * rng.uniform(0.25, 0.5))
    m.solid_hull([at(b, y)[[0, 1, 2]] * [-1, 1, -1] for b in np.linspace(0, TAU, 17)[:-1] for y in (0.47, 0.62, 0.88)] + [p * [-1, 1, -1] for p in (at(b, 0.95) + V(0, 0.15, 0) for b in np.linspace(0, TAU, 17)[:-1])])
    for sx in (-1, 1):
        for z in (-0.72, 0.72):
            m.solid_cylinder((sx * 0.68, 0, z), 0.2, 0.5)
    h.mark("pool", (0, 1.02, 0.36))
    h.mark("neck", NECK)
    h.mark("tail", (0, 0.50, -1.02))
    return age(m, 0.008, 4.0).save(rays=40, far=1.2)


def tortoise_head(only=""):
    """the long neck and the wise grey head. Origin in the joint; the eyes are 0.75 m in front of it and 0.72 m above.
    only: "neck", or "skull" with its origin where it sits on the neck (tortoise_walking.py)"""
    m = Model("tortoise_walking_" + only if only else "tortoise_head")
    at = At(m, tuple(V(0, -NAPE[1], NAPE[2])) if only == "skull" else (0, 0, 0), yaw=PI)
    skin = hexcol(0x84857A)
    H = V(0, 0.68, 0.62)                        # middle of the skull

    def fn(P):
        x, y, z = P.T
        d = limb(P, [(0, 0, -0.10), (0, 0.10, 0.14), (0, 0.30, 0.30), (0, 0.50, 0.38), (0, 0.63, 0.48)], [0.185, 0.165, 0.140, 0.125, 0.125])
        d += 0.012 * np.sin((y * 0.85 + z * 0.5) * 48) * ease(0.62, 0.45, y)                    # rings of an old neck
        if only == "neck":
            return d
        if only == "skull":
            d = np.linalg.norm(P - NAPE, axis=1) - 0.13
        q = P - H
        k = smin(egg(q, (0, 0.02, 0), (0.158, 0.135, 0.20)), egg(q, (0, -0.035, 0.17), (0.105, 0.085, 0.14)), 0.07)
        k = smin(k, egg(q, (0, -0.055, 0.285), (0.045, 0.062, 0.045)), 0.05)                    # beak
        for s in (-1, 1):
            k = smin(k, egg(q, (s * 0.105, 0.055, 0.075), (0.055, 0.050, 0.070)), 0.025)         # brow over the eye
            k = smin(k, egg(q, (s * 0.095, -0.065, 0.02), (0.06, 0.05, 0.10)), 0.04)            # cheek
        d = smin(d, k, 0.05)
        mouth = np.maximum(np.abs(q[:, 1] + 0.075 - 0.25 * np.abs(x) - 0.10 * (0.2 - q[:, 2]) ** 2) - 0.006, -(q[:, 2] - 0.02))
        return np.maximum(d, -np.where(np.abs(x) < 0.16, mouth, 1.0))
    at.add(grain_uv(surface(fn, (-0.26, -0.24, -0.34), (0.26, 0.92, 1.02), 0.027)), "inkbrush", lambda p: skin * (0.62 + 0.40 * ease(-0.1, 0.8, p[:, 1]) + 0.12 * cloud(p, 4, 2))[:, None], wear=0.15)
    if only == "neck":
        return m.save(rays=32, far=0.3, floor=None)
    for k in (-1, 1):
        e = H + V(k * 0.128, 0.012, 0.118)
        n = norm((k * 0.86, 0.10, 0.52))
        at.add(sphere(1, 14, 9).scale(0.036, 0.034, 0.024).aim(n).at(e), "inkbrush", OCHRE * 1.2, glow=0.8)
        at.add(sphere(1, 12, 8).scale(0.021, 0.021, 0.014).aim(n).at(e + n * 0.016), "inkbrush", INK * 0.4, glow=1.0)
        at.add(sphere(1, 6, 5).scale(0.006, 0.006, 0.004).aim(n).at(e + n * 0.029 + V(0, 0.009, 0)), "inkpaper", PAPER)
        # a heavy lid, and a long white brow that hangs past it
        s = norm(np.cross((0, 1, 0), n))
        stroke(at, [e + s * 0.05 + V(0, -0.002, 0) + n * 0.006, e + V(0, 0.022, 0) + n * 0.024, e - s * 0.05 + V(0, 0.002, 0) + n * 0.006], 0.017, bone, skin * 0.65, 0.0, seg=6)
        for i in range(3):
            stroke(at, [e + V(-k * 0.05, 0.055, 0.045 - 0.022 * i), e + V(k * 0.012, 0.072 - 0.004 * i, 0.012 - 0.026 * i), e + V(k * (0.055 + 0.012 * i), 0.042 - 0.012 * i, -0.03 - 0.036 * i), e + V(k * (0.078 + 0.016 * i), -0.03 - 0.022 * i, -0.055 - 0.045 * i)],
                   0.021 - 0.002 * i, lift, PAPER, 0.0, flat=(0.6, 1), seg=6)
        at.add(sphere(0.007, 6, 5).at(H + V(k * 0.02, -0.022, 0.315)), "inkbrush", INK)
    for x, l in ((-0.035, 0.15), (0.0, 0.22), (0.035, 0.16)):  # a beard, thin as three strokes
        stroke(at, [H + V(x, -0.10, 0.20), H + V(x * 1.2, -0.10 - l * 0.55, 0.215), H + V(x * 0.8, -0.10 - l, 0.18)], 0.012, lift, PAPER, 0.0, seg=5)
    if not only:
        m.mark("eyes", (0, H[1] + 0.02, -H[2] - 0.12))
    return m.save(rays=32, far=0.3, floor=None)


def tortoise_tail():
    """short and thick, bent a little to one side, ending like a lifted brush"""
    m = Model("tortoise_tail")
    at = At(m)
    stroke(at, [(0, 0.02, -0.12), (0, 0.0, 0.10), (0.02, -0.10, 0.26), (0.07, -0.17, 0.40), (0.14, -0.17, 0.52)], 0.125, lambda t: 1.0 - 0.96 * t**1.1, hexcol(0x6E6F66) * 0.8, 0.25, seg=12, per=6)
    return m.save(rays=24, far=0.4, floor=None)


ALL = {f.__name__: f for f in (snow_globe, scholar_rock, studio, brush_giant, brush_rest, ink_stone, ink_gate, ink_pavilion, poem_rock, blot, blot_head, tortoise, tortoise_head, tortoise_tail,
                               ink_boat, fishing_rod, ink_house, cinnabar, ink_box, seal_stone, paper_lantern_ink, rock_step, small_cloud)}
if __name__ == "__main__":
    for k in sys.argv[1:] or ALL:
        ALL[k]()
