"""Modelling by numbers. Everything solid in the game is made with this: shapes return a Part, Parts go into a Model.

    m = Model("lighthouse")
    m.add(lathe([(0, 0), (3, 0), (2.2, 9), (0, 9)]), "plaster", C.whitewash)
    m.add(box(1, 2, 0.1, r=0.01).move(0, 1, 3), "wood", C.cedar)
    m.solid_mesh()                      # what you bump into
    m.lamp("window", (0, 6, 2.4))       # a light that comes on in the evening
    m.mark("door", (0, 0, 3.2), yaw=0)  # a spot scripts can ask for
    m.save()                            # then: godot --headless --path . -s tools/pack_mesh.gd -- lighthouse

Metres. +y up, right-handed, counter-clockwise faces are the front. uv is in metres along the surface (u along the grain).
Materials (see shaders/): wood stone rock plaster tile metal rope cloth paint paper bark leaf glow glass
"""
import json
import os

import numpy as np
from numba import njit, prange

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "build", "mesh")
TAU = 2 * np.pi
V = lambda *a: np.array(a, float)


def hexcol(h):
    """0xrrggbb, as seen on screen, to linear"""
    c = np.array([(h >> 16) & 255, (h >> 8) & 255, h & 255]) / 255
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


class C:
    """Shared colours, linear. Vermilion marks the player and what matters; use it for nothing else."""
    white, whitewash, slate, stone, iron, trim = map(hexcol, (0xE4E1D6, 0xDEDBD0, 0x33393B, 0x96948A, 0x1B1D1F, 0x2F3B3D))
    verdigris, brass, steel, gold = map(hexcol, (0x4B6A64, 0xC9A45C, 0xB9BEC2, 0xE0B65A))
    oak, beech, driftwood, piling, cedar, dark_wood = map(hexcol, (0xC79F68, 0xD9B988, 0x8C8375, 0x5D554A, 0x8A6A48, 0x4E3B2C))
    cord, tarred, canvas, indigo, thatch = map(hexcol, (0xCDB98F, 0x54483A, 0xD8CFB8, 0x2B3F5C, 0xA08A5A))
    bark, pine_bark, birch, moss = map(hexcol, (0x4B423B, 0x4A3B30, 0xCFC9BD, 0x5B6B3A))
    whale_back, whale_belly, bone, celadon = map(hexcol, (0x25313A, 0xC9CDCA, 0xD9D0BC, 0x9DB8A2))
    lamp = V(1.0, 0.62, 0.28)
    vermilion = hexcol(0xD63A1C)


def norm(a):
    a = np.asarray(a, float)
    l = np.linalg.norm(a, axis=-1, keepdims=True)
    return a / np.where(l < 1e-12, 1, l)


def rot(axis, angle):
    x, y, z = norm(axis)
    c, s = np.cos(angle), np.sin(angle)
    k = 1 - c
    return np.array([[c + x * x * k, x * y * k - z * s, x * z * k + y * s], [y * x * k + z * s, c + y * y * k, y * z * k - x * s],
                     [z * x * k - y * s, z * y * k + x * s, c + z * z * k]])


class Part:
    def __init__(self, pos=None, nrm=None, uv=None, idx=None):
        self.pos = np.zeros((0, 3)) if pos is None else np.asarray(pos, float).reshape(-1, 3)
        self.nrm = np.zeros((0, 3)) if nrm is None else np.asarray(nrm, float).reshape(-1, 3)
        self.uv = np.zeros((0, 2)) if uv is None else np.asarray(uv, float).reshape(-1, 2)
        self.idx = np.zeros((0, 3), int) if idx is None else np.asarray(idx, int).reshape(-1, 3)

    @property
    def count(self):
        return len(self.pos)

    def clone(self):
        return Part(self.pos.copy(), self.nrm.copy(), self.uv.copy(), self.idx.copy())

    def merge(self, *others):
        for o in others:
            self.idx = np.vstack([self.idx, o.idx + self.count])
            self.pos = np.vstack([self.pos, o.pos])
            self.nrm = np.vstack([self.nrm, o.nrm])
            self.uv = np.vstack([self.uv, o.uv])
        return self

    # ---- placing. Every method changes the part and returns it
    def move(self, x=0.0, y=0.0, z=0.0):
        self.pos = self.pos + np.array([x, y, z], float)
        return self

    def at(self, p):
        return self.move(*p)

    def turn(self, m):
        """apply a 3x3 rotation"""
        self.pos, self.nrm = self.pos @ np.asarray(m).T, self.nrm @ np.asarray(m).T
        return self

    def rot_x(self, a):
        return self.turn(rot((1, 0, 0), a))

    def rot_y(self, a):
        """turns +z towards +x"""
        return self.turn(rot((0, 1, 0), a))

    def rot_z(self, a):
        return self.turn(rot((0, 0, 1), a))

    def basis(self, ax, ay, az):
        """the old x, y, z axes now point along ax, ay, az"""
        return self.turn(np.stack([norm(ax), norm(ay), norm(az)], 1))

    def aim(self, d, up=(0, 1, 0)):
        """the old +z now points along d"""
        z = norm(d)
        x = np.cross(up, z)
        x = norm(x) if np.linalg.norm(x) > 1e-6 else V(1, 0, 0)
        return self.basis(x, np.cross(z, x), z)

    def scale(self, x, y=None, z=None):
        y, z = x if y is None else y, x if z is None else z
        self.pos = self.pos * [x, y, z]
        self.nrm = norm(self.nrm / [x, y, z])
        return self.flip() if x * y * z < 0 else self

    def flip(self):
        self.idx = self.idx[:, [0, 2, 1]]
        return self

    def invert(self):
        """faces look the other way"""
        self.nrm = -self.nrm
        return self.flip()

    def shift_uv(self, du, dv):
        self.uv = self.uv + [du, dv]
        return self

    def warp(self, fn, tol=1e-5):
        """move every vertex: fn(N x 3) -> N x 3. Smooth normals are worked out again"""
        self.pos = np.asarray(fn(self.pos), float)
        return smooth_normals(self, tol)

    def bend(self, fn, e=1e-3):
        """like warp, but keeps creases: normals follow the local stretch of fn"""
        p = self.pos
        d = [(np.asarray(fn(p + np.eye(3)[k] * e)) - np.asarray(fn(p - np.eye(3)[k] * e))) / (2 * e) for k in range(3)]
        n = self.nrm
        co = np.cross(d[1], d[2]) * n[:, :1] + np.cross(d[2], d[0]) * n[:, 1:2] + np.cross(d[0], d[1]) * n[:, 2:3]
        self.nrm = norm(co)
        self.pos = np.asarray(fn(p), float)
        return self


def group(*parts):
    return Part().merge(*parts)


def ring(part, count, radius=0.0, start=0.0, span=TAU):
    """copies around the y axis"""
    out = Part()
    for i in range(count):
        out.merge(part.clone().move(0, 0, radius).rot_y(start + span * i / count))
    return out


def row(part, count, step):
    out = Part()
    for i in range(count):
        out.merge(part.clone().move(*(np.asarray(step, float) * i)))
    return out


def smooth_normals(p, tol=1e-5):
    key = np.round(p.pos / tol).astype(np.int64)
    _, inv = np.unique(key, axis=0, return_inverse=True)
    inv = inv.ravel()
    a, b, c = p.pos[p.idx[:, 0]], p.pos[p.idx[:, 1]], p.pos[p.idx[:, 2]]
    n = np.cross(b - a, c - a)
    acc = np.zeros((inv.max() + 1, 3))
    for k in range(3):
        np.add.at(acc, inv[p.idx[:, k]], n)
    p.nrm = norm(acc[inv])
    return p


def tangents(p):
    """unit vectors along growing u, with the handedness Godot expects in w"""
    i = p.idx
    e1, e2 = p.pos[i[:, 1]] - p.pos[i[:, 0]], p.pos[i[:, 2]] - p.pos[i[:, 0]]
    u1, u2 = p.uv[i[:, 1]] - p.uv[i[:, 0]], p.uv[i[:, 2]] - p.uv[i[:, 0]]
    det = u1[:, 0] * u2[:, 1] - u2[:, 0] * u1[:, 1]
    k = np.where(np.abs(det) < 1e-12, 0, 1 / np.where(det == 0, 1, det))[:, None]
    t, b = (e1 * u2[:, 1:] - e2 * u1[:, 1:]) * k, (e2 * u1[:, :1] - e1 * u2[:, :1]) * k
    T, B = np.zeros_like(p.pos), np.zeros_like(p.pos)
    for c in range(3):
        np.add.at(T, i[:, c], t)
        np.add.at(B, i[:, c], b)
    T = T - p.nrm * (T * p.nrm).sum(1, keepdims=True)
    l = np.linalg.norm(T, axis=1)
    other = np.cross(p.nrm, np.where(np.abs(p.nrm[:, 1:2]) < 0.9, [[0, 1, 0]], [[1, 0, 0]]))
    T = norm(np.where(l[:, None] < 1e-9, other, T))
    w = np.where((np.cross(p.nrm, T) * B).sum(1) < 0, -1.0, 1.0)
    return np.column_stack([T, w])


def flat_normals(p):
    """every triangle its own facet"""
    i = p.idx.ravel()
    pos, uv = p.pos[i], p.uv[i]
    n = norm(np.cross(pos[1::3] - pos[0::3], pos[2::3] - pos[0::3]))
    return Part(pos, np.repeat(n, 3, 0), uv, np.arange(len(i)).reshape(-1, 3))


# ---------------------------------------------------------------- shapes


def _lines(half, r, seg, div):
    inner = half - r
    out = []
    if r > 0:
        out += [-inner - r * np.tan((1 - i / seg) * np.pi / 4) for i in range(seg)]
    out += [-inner + 2 * inner * i / div for i in range(div + 1)]
    if r > 0:
        out += [inner + r * np.tan(i / seg * np.pi / 4) for i in range(1, seg + 1)]
    return np.array(out)


def box(w, h, d, r=0.0, seg=1, div=(1, 1, 1), skip="", grain=None):
    """centred box. r: rounded edges, div: cuts along x y z, skip: faces left out such as '-y+z', grain: axis the wood runs along"""
    half = np.array([w, h, d]) / 2
    r = min(r, *(half * 0.98))
    if grain is None:
        grain = int(np.argmax([w, h, d]))
    out = Part()
    for a in range(3):
        for s in (1, -1):
            if ("+" if s > 0 else "-") + "xyz"[a] in skip:
                continue
            b, c = ((a + 1) % 3, (a + 2) % 3) if s > 0 else ((a + 2) % 3, (a + 1) % 3)
            lb, lc = _lines(half[b], r, seg, div[b]), _lines(half[c], r, seg, div[c])
            vb, vc = np.meshgrid(lb, lc)
            p = np.zeros((vb.size, 3))
            p[:, a], p[:, b], p[:, c] = s * half[a], vb.ravel(), vc.ravel()
            if r > 0:
                inner = np.clip(p, -(half - r), half - r)
                n = norm(p - inner)
                q = inner + n * r
            else:
                n = np.zeros_like(p)
                n[:, a] = s
                q = p
            if b == grain:
                uv = np.stack([p[:, b], p[:, c] + p[:, a] * 0.7], 1)
            elif c == grain:
                uv = np.stack([p[:, c], p[:, b] + p[:, a] * 0.7], 1)
            else:
                uv = np.stack([p[:, b] * 0.12, p[:, c]], 1)
            out.merge(Part(q, n, uv, _grid(len(lb), len(lc))))
    return out


def _grid(nu, nv, flip=False):
    i, j = np.meshgrid(np.arange(nu - 1), np.arange(nv - 1))
    k = (j * nu + i).ravel()
    t = np.concatenate([np.stack([k, k + 1, k + nu + 1], 1), np.stack([k, k + nu + 1, k + nu], 1)])
    return t[:, [0, 2, 1]] if flip else t


def lathe(profile, seg=32, crease=0.6, start=0.0, end=TAU):
    """turn a profile of (radius, height) around y. Go from the bottom centre outwards, up, and back to the top centre"""
    P = np.asarray(profile, float)
    d = np.diff(P, axis=0)
    l = np.hypot(d[:, 0], d[:, 1])
    l = np.where(l < 1e-9, 1e-9, l)
    n = np.stack([d[:, 1] / l, -d[:, 0] / l], 1)
    out = Part()
    th = np.linspace(start, end, seg + 1)
    cs, sn = np.cos(th), np.sin(th)
    first, along = 0, 0.0
    for i in range(len(n)):
        if not (i == len(n) - 1 or n[i] @ n[i + 1] < np.cos(crease)):
            continue
        rows = np.arange(first, i + 2)
        at = np.concatenate([[0], np.cumsum(l[first:i + 1])])
        pos, nrm, uv = [], [], []
        for q, k in enumerate(rows):
            m = norm((n[k - 1] if k > first else n[k]) + (n[k] if k <= i else n[k - 1]))
            rr, y = P[k]
            pos.append(np.stack([rr * cs, np.full_like(cs, y), rr * sn], 1))
            nrm.append(np.stack([m[0] * cs, np.full_like(cs, m[1]), m[0] * sn], 1))
            uv.append(np.stack([th * max(P[rows, 0].max(), 1e-3), np.full_like(cs, along + at[q])], 1))
        idx = _grid(seg + 1, len(rows), True)
        p = Part(np.vstack(pos), np.vstack(nrm), np.vstack(uv), idx)
        a, b, c = p.pos[idx[:, 0]], p.pos[idx[:, 1]], p.pos[idx[:, 2]]
        p.idx = idx[np.linalg.norm(np.cross(b - a, c - a), axis=1) > 1e-12]
        out.merge(p)
        along += at[-1]
        first = i + 1
    return out


def sphere(r, seg=24, rings=14):
    a = np.linspace(-np.pi / 2, np.pi / 2, rings + 1)
    return lathe(np.stack([np.maximum(0, r * np.cos(a)), r * np.sin(a)], 1), seg, 2)


def cylinder(r, h, seg=20, top=None, bevel=0.0):
    """stands on y = 0; `top` is another radius for a cone"""
    t = r if top is None else top
    if bevel:
        return lathe([(0, 0), (r - bevel, 0), (r, bevel), (t, h - bevel), (t - bevel, h), (0, h)], seg)
    return lathe([(0, 0), (r, 0), (t, h), (0, h)], seg)


def curve(points, per=8, closed=False):
    """Catmull-Rom through the points"""
    P = np.asarray(points, float)
    n = len(P)
    if closed:
        G = np.vstack([P[-1], P, P[0], P[1]])
        spans = n
    else:
        G = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]])
        spans = n - 1
    t = (np.arange(per) / per)[:, None]
    out = []
    for i in range(spans):
        a, b, c, d = G[i], G[i + 1], G[i + 2], G[i + 3]
        out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t**3))
    if not closed:
        out.append(P[-1:])
    return np.vstack(out)


def tube(path, radius, seg=8, closed=False, caps=True, oval=(1, 1), up=None):
    """sweep a circle along a path. radius: a number, a list, or a function of 0..1. oval: squash along (up, side)"""
    P = np.asarray(path, float)
    if closed:
        P = np.vstack([P, P[:1]])
    n = len(P)
    if callable(radius):
        R = np.array([radius(i / (n - 1)) for i in range(n)], float)
    else:
        R = np.broadcast_to(np.asarray(radius, float), (n,)).astype(float)
    if closed:
        T = norm(np.roll(P[:-1], -1, 0) - np.roll(P[:-1], 1, 0))
        T = np.vstack([T, T[:1]])
    else:
        T = norm(np.gradient(P, axis=0)) if n > 2 else norm(np.tile(P[1] - P[0], (2, 1)))
    ref = np.asarray(up, float) if up is not None else (V(0, 1, 0) if abs(T[0, 1]) < 0.9 else V(1, 0, 0))
    N = np.zeros_like(P)
    cur = ref
    for i in range(n):
        base = ref if up is not None else cur
        q = base - T[i] * (base @ T[i])
        cur = q / max(np.linalg.norm(q), 1e-9)
        N[i] = cur
    B = np.cross(T, N)
    a = np.linspace(0, TAU, seg + 1)
    c, s = np.cos(a), np.sin(a)
    off = N[:, None] * (c * oval[0])[None, :, None] + B[:, None] * (s * oval[1])[None, :, None]
    pos = P[:, None] + off * R[:, None, None]
    nrm = norm(N[:, None] * (c * oval[1])[None, :, None] + B[:, None] * (s * oval[0])[None, :, None])
    along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    uv = np.stack([np.repeat(along[:, None], seg + 1, 1), a[None] * np.maximum(R, 1e-3)[:, None]], -1)
    out = Part(pos, nrm, uv, _grid(seg + 1, n))
    if not closed and caps:
        for e, sg in ((0, -1), (n - 1, 1)):
            if R[e] < 1e-6:
                continue
            rim = pos[e]
            k = np.arange(seg)
            idx = np.stack([np.zeros(seg, int), k + 1, k + 2], 1)
            out.merge(Part(np.vstack([P[e], rim]), np.tile(T[e] * sg, (seg + 2, 1)), np.vstack([[0, 0], np.stack([c, s], 1) * R[e]]), idx if sg > 0 else idx[:, [0, 2, 1]]))
    return out


def rod(a, b, r, seg=8, r2=None):
    return tube([a, b], [r, r if r2 is None else r2], seg)


def arc(cx, cy, r, a0, a1, n):
    a = np.linspace(a0, a1, n + 1)
    return [(cx + np.cos(t) * r, cy + np.sin(t) * r) for t in a]


def round_rect(w, h, r, n=4):
    x, y, q = w / 2 - r, h / 2 - r, np.pi / 2
    return arc(x, -y, r, -q, 0, n) + arc(x, y, r, 0, q, n) + arc(-x, y, r, q, 2 * q, n) + arc(-x, -y, r, 2 * q, 3 * q, n)


def _ear_clip(rings):
    """triangles of a polygon with holes; rings[0] runs counter-clockwise, holes clockwise. Returns indices into the joined points"""
    pts = [tuple(p) for r in rings for p in r]
    order = list(range(len(rings[0])))
    base = len(rings[0])
    holes = []
    for r in rings[1:]:
        holes.append(list(range(base, base + len(r))))
        base += len(r)
    holes.sort(key=lambda h: -max(pts[i][0] for i in h))

    def crossv(a, b, c):
        return (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])

    def hits(p, q, loop, skip):
        for i in range(len(loop)):
            a, b = loop[i], loop[(i + 1) % len(loop)]
            if a in skip or b in skip:
                continue
            A, B = pts[a], pts[b]
            if crossv(p, q, A) * crossv(p, q, B) < 0 and crossv(A, B, p) * crossv(A, B, q) < 0:
                return True
        return False

    for h in holes:  # cut a bridge from each hole to the outline
        best = None
        for i, a in enumerate(order):
            for j, b in enumerate(h):
                d = (pts[a][0] - pts[b][0]) ** 2 + (pts[a][1] - pts[b][1]) ** 2
                if best is None or d < best[0]:
                    if not hits(pts[a], pts[b], order, (a, b)) and not any(hits(pts[a], pts[b], o, (a, b)) for o in holes):
                        best = (d, i, j)
        _, i, j = best
        order = order[: i + 1] + h[j:] + h[: j + 1] + order[i:]
    tris = []
    guard = 0
    while len(order) > 3 and guard < 20000:
        guard += 1
        n = len(order)
        cut = False
        for i in range(n):
            a, b, c = order[i - 1], order[i], order[(i + 1) % n]
            A, B, D = pts[a], pts[b], pts[c]
            if crossv(A, B, D) <= 1e-14:
                continue
            ok = True
            for k in order:
                q = pts[k]
                if q in (A, B, D):
                    continue
                if crossv(A, B, q) >= 0 and crossv(B, D, q) >= 0 and crossv(D, A, q) >= 0:
                    ok = False
                    break
            if ok:
                tris.append((a, b, c))
                order.pop(i)
                cut = True
                break
        if not cut:  # a sliver: drop the flattest corner
            i = min(range(n), key=lambda i: abs(crossv(pts[order[i - 1]], pts[order[i]], pts[order[(i + 1) % n]])))
            order.pop(i)
    if len(order) == 3:
        tris.append(tuple(order))
    return np.array(tris, int).reshape(-1, 3)


def extrude(contour, depth, bevel=0.0, holes=(), crease=0.5):
    """push a flat outline (counter-clockwise in xy) along +z by depth. holes are clockwise"""
    def edges(r):
        d = np.roll(r, -1, 0) - r
        l = np.maximum(np.hypot(d[:, 0], d[:, 1]), 1e-9)
        return np.stack([d[:, 1] / l, -d[:, 0] / l], 1)

    def inset(r, by):
        e = edges(r)
        m = np.roll(e, 1, 0) + e
        return r - m * (2 / np.maximum((m * m).sum(1), 0.35) * by)[:, None]

    rings = [np.asarray(contour, float)] + [np.asarray(h, float) for h in holes]
    inner = [inset(r, bevel) for r in rings] if bevel else rings
    flat = np.vstack(inner)
    t = _ear_clip(inner)
    out = Part()
    for z, up in ((0.0, False), (depth, True)):
        out.merge(Part(np.column_stack([flat, np.full(len(flat), z)]), np.tile([0, 0, 1 if up else -1], (len(flat), 1)), flat, t if up else t[:, [0, 2, 1]]))
    levels = [(1, 0.0, -1.0), (0, bevel, -0.35), (0, depth - bevel, 0.35), (1, depth, 1.0)] if bevel else [(0, 0.0, 0.0), (0, depth, 0.0)]
    for r, q in zip(rings, inner):
        n, e = len(r), edges(r)
        pos, nrm, uv, cols = [], [], [], 0
        along = 0.0
        joints = []
        for i in range(n + 1):
            k = i % n
            a, b = e[k - 1], e[k]
            if a @ b < np.cos(crease):
                each = ([a] if i > 0 else []) + ([b] if i < n else [])
            else:
                each = [norm(a + b)]
            for m in each:
                for ins, z, nz in levels:
                    p = q[k] if ins else r[k]
                    pos.append([p[0], p[1], z])
                    nrm.append(norm([m[0], m[1], nz]))
                    uv.append([z, along])
                joints.append(k)
            if i < n:
                along += np.hypot(*(r[(k + 1) % n] - r[k]))
        L = len(levels)
        idx = []
        for i in range(len(joints) - 1):
            if joints[i] == joints[i + 1]:
                continue
            for l in range(L - 1):
                a, b = i * L + l, (i + 1) * L + l
                idx += [(a, b, b + 1), (a, b + 1, a + 1)]
        out.merge(Part(pos, nrm, uv, idx))
    return out


def patch(nu, nv, fn, double=False, thick=0.0):
    """a surface from fn(u, v) -> (x, y, z), u and v arrays 0..1. Its front faces du x dv"""
    u, v = np.meshgrid(np.linspace(0, 1, nu + 1), np.linspace(0, 1, nv + 1))
    f = lambda a, b: np.stack(np.broadcast_arrays(*fn(a, b)), -1).astype(float)
    p, e = f(u, v), 1e-4
    du = f(np.minimum(u + e, 1), v) - f(np.maximum(u - e, 0), v)
    dv = f(u, np.minimum(v + e, 1)) - f(u, np.maximum(v - e, 0))
    n = norm(np.cross(du, dv))
    w = np.linalg.norm(np.diff(p[nv // 2], axis=0), axis=1).sum()
    h = np.linalg.norm(np.diff(p[:, nu // 2], axis=0), axis=1).sum()
    out = Part(p, n, np.stack([u * w, v * h], -1), _grid(nu + 1, nv + 1))
    if double or thick:
        out.merge(Part(p - n * thick, n, np.stack([u * w, v * h], -1), _grid(nu + 1, nv + 1)).invert())
    return out


def icosphere(level=2):
    """unit sphere of even triangles"""
    t = (1 + 5**0.5) / 2
    v = [norm(p) for p in [(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)]]
    f = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2),
         (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    for _ in range(level):
        mid = {}

        def m(a, b):
            k = (min(a, b), max(a, b))
            if k not in mid:
                v.append(norm(v[a] + v[b]))
                mid[k] = len(v) - 1
            return mid[k]

        f = [t3 for a, b, c in f for t3 in ((a, m(a, b), m(c, a)), (b, m(b, c), m(a, b)), (c, m(c, a), m(b, c)), (m(a, b), m(b, c), m(c, a)))]
    p = np.array(v)
    return Part(p, p, p[:, :2], f)


def hull_of(points):
    """convex hull as a part with sharp faces"""
    from scipy.spatial import ConvexHull
    P = np.asarray(points, float)
    h = ConvexHull(P)
    c = P[h.vertices].mean(0)
    f = h.simplices.copy()
    n = np.cross(P[f[:, 1]] - P[f[:, 0]], P[f[:, 2]] - P[f[:, 0]])
    bad = ((P[f].mean(1) - c) * n).sum(1) < 0
    f[bad] = f[bad][:, [0, 2, 1]]
    return flat_normals(Part(P, P, P[:, :2], f))


# ---------------------------------------------------------------- occlusion


@njit(cache=True)
def _build_bvh(lo, hi, leaf):
    n = len(lo)
    order = np.arange(n)
    mid = (lo + hi) * 0.5
    nodes = np.zeros((2 * n + 2, 8))      # box lo, box hi, left or first, count (0 for a branch)
    stack = [(0, 0, n)]
    used = 1
    while stack:
        k, a, b = stack.pop()
        mn = np.full(3, 1e18)
        mx = np.full(3, -1e18)
        cl = np.full(3, 1e18)
        ch = np.full(3, -1e18)
        for i in range(a, b):
            t = order[i]
            for q in range(3):
                mn[q] = min(mn[q], lo[t, q])
                mx[q] = max(mx[q], hi[t, q])
                cl[q] = min(cl[q], mid[t, q])
                ch[q] = max(ch[q], mid[t, q])
        nodes[k, 0:3] = mn
        nodes[k, 3:6] = mx
        if b - a <= leaf:
            nodes[k, 6] = a
            nodes[k, 7] = b - a
            continue
        ax = 0
        for q in range(1, 3):
            if ch[q] - cl[q] > ch[ax] - cl[ax]:
                ax = q
        s = order[a:b]
        o = np.argsort(mid[s, ax])
        order[a:b] = s[o]
        m = (a + b) // 2
        nodes[k, 6] = used
        nodes[k, 7] = 0
        stack.append((used, a, m))
        stack.append((used + 1, m, b))
        used += 2
    return nodes[:used], order


@njit(cache=True)
def _blocked(nodes, order, tri, o, d, far):
    """distance to the first hit, or far"""
    inv = np.empty(3)
    for q in range(3):
        inv[q] = 1.0 / (d[q] if abs(d[q]) > 1e-12 else 1e-12)
    stack = np.zeros(64, np.int64)
    sp = 1
    best = far
    while sp:
        sp -= 1
        k = stack[sp]
        t0, t1 = 0.0, best
        for q in range(3):
            a = (nodes[k, q] - o[q]) * inv[q]
            b = (nodes[k, q + 3] - o[q]) * inv[q]
            if a > b:
                a, b = b, a
            t0 = max(t0, a)
            t1 = min(t1, b)
        if t0 > t1:
            continue
        c = int(nodes[k, 7])
        if c == 0:
            l = int(nodes[k, 6])
            stack[sp] = l
            stack[sp + 1] = l + 1
            sp += 2
            continue
        f = int(nodes[k, 6])
        for i in range(f, f + c):
            t = tri[order[i]]
            e1x, e1y, e1z = t[1, 0] - t[0, 0], t[1, 1] - t[0, 1], t[1, 2] - t[0, 2]
            e2x, e2y, e2z = t[2, 0] - t[0, 0], t[2, 1] - t[0, 1], t[2, 2] - t[0, 2]
            px, py, pz = d[1] * e2z - d[2] * e2y, d[2] * e2x - d[0] * e2z, d[0] * e2y - d[1] * e2x
            det = e1x * px + e1y * py + e1z * pz
            if abs(det) < 1e-14:
                continue
            iv = 1.0 / det
            sx, sy, sz = o[0] - t[0, 0], o[1] - t[0, 1], o[2] - t[0, 2]
            u = (sx * px + sy * py + sz * pz) * iv
            if u < 0 or u > 1:
                continue
            qx, qy, qz = sy * e1z - sz * e1y, sz * e1x - sx * e1z, sx * e1y - sy * e1x
            v = (d[0] * qx + d[1] * qy + d[2] * qz) * iv
            if v < 0 or u + v > 1:
                continue
            h = (e2x * qx + e2y * qy + e2z * qz) * iv
            if 1e-5 < h < best:
                best = h
    return best


@njit(parallel=True, cache=True)
def _occlusion(nodes, order, tri, P, N, rays, far, floor):
    out = np.empty(len(P))
    for i in prange(len(P)):
        n = N[i]
        a = np.array([0.0, 1.0, 0.0]) if abs(n[1]) < 0.9 else np.array([1.0, 0.0, 0.0])
        t = np.cross(a, n)
        t /= np.sqrt((t * t).sum()) + 1e-12
        b = np.cross(n, t)
        o = P[i] + n * 0.012
        s = 0.0
        for k in range(rays):
            u = (k + 0.5) / rays
            f = (k * 0.6180339887 + i * 0.7548776662) % 1.0 * 6.2831853
            r = np.sqrt(u)
            d = t * (r * np.cos(f)) + b * (r * np.sin(f)) + n * np.sqrt(1 - u)
            h = _blocked(nodes, order, tri, o, d, far)
            if floor > -1e8 and d[1] < -1e-3:
                h = min(h, max(0.0, (floor - o[1]) / d[1]))
            s += min(1.0, h / far) ** 0.6
        out[i] = s / rays
    return out


def occlusion(P, N, tri, rays=48, far=3.0, floor=None):
    """how open each point is, 0..1. floor: height of a ground plane that also blocks light"""
    lo, hi = tri.min(1), tri.max(1)
    nodes, order = _build_bvh(lo, hi, 4)
    return _occlusion(nodes, order, tri.astype(float), P.astype(float), N.astype(float), rays, float(far), -1e9 if floor is None else float(floor))


# ---------------------------------------------------------------- models


class Model:
    """Parts sorted by material, plus what the game needs to know about the thing."""

    def __init__(self, name):
        self.name = name
        self.bins = {}
        self.shapes = []
        self.lamps = []
        self.marks = {}
        self.lods = []
        self.rooms = []
        self.walls = []        # triangles of other models that stand round this one and keep light from it
        self.dim = 1.0         # how much of what is open here sees daylight at all: less in a room
        self.fill = 0.0        # and how much of that light bounces about and reaches every corner

    def add(self, part, kind, color=C.stone, wear=0.0, glow=0.0, sway=0.0, phase=0.0, solid=False, shade=1.0):
        """color: linear rgb, one or one per vertex, or a function of positions.
        wear: 0..1 joints, stains and chips. glow: light of its own. sway: how far wind moves it. phase: 0..1, sets copies apart.
        solid: also block the player with this part's own triangles. shade: darken by hand, one or one per vertex"""
        n = part.count
        if n == 0:
            return part
        col = color(part.pos) if callable(color) else color
        col = np.broadcast_to(np.asarray(col, float), (n, 3))
        f = lambda v: np.broadcast_to(np.asarray(v(part.pos) if callable(v) else v, float), (n,))
        aux = np.stack([f(wear), f(glow), f(sway), f(phase)], 1)
        self.bins.setdefault(kind, []).append((part.clone(), col, aux, f(shade)))
        if solid:
            self.shapes.append({"type": "mesh", "tri": part.pos[part.idx].reshape(-1, 3)})
        return part

    # ---- what you bump into
    def solid_box(self, centre, size, yaw=0.0, tilt=0.0):
        self.shapes.append({"type": "box", "at": list(map(float, centre)), "size": list(map(float, size)), "yaw": float(yaw), "tilt": float(tilt)})

    def solid_cylinder(self, base, radius, height):
        """stands on `base`"""
        self.shapes.append({"type": "cylinder", "at": [float(base[0]), float(base[1] + height / 2), float(base[2])], "radius": float(radius), "height": float(height)})

    def solid_mesh(self, *kinds):
        """use the drawn triangles (of some materials, or all). Exact, for buildings you walk in or on"""
        for k in kinds or list(self.bins):
            for p, *_ in self.bins.get(k, []):
                self.shapes.append({"type": "mesh", "tri": p.pos[p.idx].reshape(-1, 3)})

    def solid_hull(self, points):
        self.shapes.append({"type": "hull", "points": np.asarray(points, float).reshape(-1, 3)})

    def lamp(self, kind, at, color=(1.0, 0.62, 0.28), energy=1.0, reach=7.0):
        """kind: 'lamp' burns in the dark hours, 'window' too (close together they share one light, see core/prop.gd), 'always' by day as well,
        'day' is the daylight itself that comes in at a window or a door"""
        self.lamps.append({"kind": kind, "at": list(map(float, at)), "color": list(map(float, color)), "energy": float(energy), "reach": float(reach)})

    def mark(self, name, at, yaw=0.0):
        self.marks[name] = {"at": list(map(float, at)), "yaw": float(yaw)}

    def inside(self, at, size, yaw=0.0, round=False):
        """a space one is indoors in: a box standing on `at`, or an upright drum (size: across, height, across)"""
        self.rooms.append({"at": list(map(float, at)), "size": list(map(float, size)), "yaw": float(yaw), "round": bool(round)})

    # ---- finishing
    def triangles(self):
        return np.concatenate([p.pos[p.idx] for ps in self.bins.values() for p, *_ in ps])

    def bounds(self):
        t = self.triangles().reshape(-1, 3)
        return t.min(0), t.max(0)

    def count(self):
        return sum(len(p.idx) for ps in self.bins.values() for p, *_ in ps)

    def lod(self, other, distance):
        """draw `other` (a Model) instead from this many metres on"""
        self.lods.append((other, float(distance)))

    def pack(self, ao=True, rays=40, far=2.5, floor=None):
        surf = []
        solid = [p.pos[p.idx] for k, ps in self.bins.items() if not k.endswith("glass") for p, *_ in ps]      # glass throws no shade on what lies in it
        tri = np.concatenate((solid or [self.triangles()]) + self.walls)
        for kind, ps in self.bins.items():
            whole = Part()
            for p, *_ in ps:
                whole.merge(p)
            col = np.concatenate([c for _, c, _, _ in ps])
            aux = np.concatenate([a for _, _, a, _ in ps])
            open_ = np.concatenate([s for _, _, _, s in ps]).copy()
            if ao and kind not in ("glass", "glow"):
                open_ = open_ * (self.fill + (1 - self.fill) * occlusion(whole.pos, whole.nrm, tri, rays, far, floor)) * self.dim
            surf.append({"kind": kind, "part": whole, "tan": tangents(whole), "col": np.column_stack([np.clip(col, 0, 4), np.clip(open_, 0, 1)]), "aux": np.clip(aux, 0, 1)})
        return surf

    def save(self, folder=None, ao=True, rays=40, far=2.5, floor=0.0, lods=True, quiet=False):
        """ao: work out occlusion for every vertex, `far` metres around, with the ground at height `floor` (None for things in the air).
        lods: let Godot make simpler versions for the distance"""
        folder = folder or OUT
        os.makedirs(folder, exist_ok=True)
        info = {"name": self.name, "auto_lod": bool(lods), "lamps": self.lamps, "marks": self.marks, "rooms": self.rooms, "shapes": [], "levels": []}
        blob = bytearray()

        def put(a, dtype):
            a = np.ascontiguousarray(a, dtype)
            at = len(blob)
            blob.extend(a.tobytes())
            return [at, a.nbytes]

        for model, dist in [(self, 0.0)] + self.lods:
            level = {"from": dist, "surfaces": []}
            for s in model.pack(ao, rays, far, floor):
                p = s["part"]
                level["surfaces"].append({
                    "kind": s["kind"], "verts": p.count, "pos": put(p.pos, "<f4"), "nrm": put(p.nrm, "<f4"), "tan": put(s["tan"], "<f4"), "uv": put(p.uv, "<f4"),
                    # colours are kept as the square root so eight bits go further in the dark; shaders square them again
                    "col": put(np.clip(np.sqrt(np.column_stack([s["col"][:, :3], s["col"][:, 3:] ** 2])), 0, 1) * 255 + 0.5, "u1"),
                    "aux": put(s["aux"] * 255 + 0.5, "u1"), "idx": put(p.idx[:, [0, 2, 1]], "<i4")})
            info["levels"].append(level)
        for s in self.shapes:
            q = dict(s)
            for k in ("tri", "points"):
                if k in q:
                    q[k] = put(q[k], "<f4")
            info["shapes"].append(q)
        head = json.dumps(info).encode()
        with open(os.path.join(folder, self.name + ".mesh"), "wb") as f:
            f.write(np.array([len(head)], "<u4").tobytes())
            f.write(head)
            f.write(blob)
        if not quiet:
            lo, hi = self.bounds()
            print(f"{self.name}: {self.count()} triangles" + "".join(f", {m.count()} from {d:.0f} m" for m, d in self.lods)
                  + f", {hi[0] - lo[0]:.1f} x {hi[1] - lo[1]:.1f} x {hi[2] - lo[2]:.1f} m, {len(self.shapes)} shapes", flush=True)
        return self
