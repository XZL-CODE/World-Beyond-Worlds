"""Turns a handful of shapes (islands, peaks, pads, trails, rivers) into a finished heightfield.

    land = Land("isles", span=1536, size=2049)     # metres across, samples across
    land.h[...]                                     # float32 heights in metres, sea level is y = 0
    land.erode(...); land.pad(...); land.trail(...) # shaping
    land.scatter(...)                               # instances: x y z yaw scale tilt_x tilt_z variant
    land.save()                                     # raw files; tools/pack_land.gd makes the .res

Axes: +x east, +z south, -z north. Row j is z, column i is x.
"""
import json
import os
import time

import numpy as np
from numba import njit, prange
from scipy import ndimage

from noise import F, blocks_a, clamp, fbm, fbm_a, hash2, lerp, smooth, sstep

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "build", "land")


# ---------------------------------------------------------------- distance fields


def circle(X, Z, x, z, r):
    """signed distance, negative inside"""
    return np.hypot(X - x, Z - z) - r


def ellipse(X, Z, x, z, rx, rz, turn=0.0):
    """approximate signed distance to a turned ellipse"""
    c, s = np.cos(turn), np.sin(turn)
    dx, dz = X - x, Z - z
    u, v = (dx * c + dz * s) / rx, (-dx * s + dz * c) / rz
    k = np.hypot(u, v)
    return (k - 1) * min(rx, rz) * np.clip(k, 0.4, 1.6)


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def union(ds, k=8.0):
    out = ds[0]
    for d in ds[1:]:
        out = smin(out, d, k)
    return out


@njit(parallel=True, fastmath=True)
def _polyline(X, Z, P, reach):
    """nearest distance to a polyline and the arc length (metres) of the nearest point"""
    h, w = X.shape
    D = np.full((h, w), 1e9, F)
    T = np.zeros((h, w), F)
    lo_x, hi_x = P[:, 0].min() - reach, P[:, 0].max() + reach
    lo_z, hi_z = P[:, 1].min() - reach, P[:, 1].max() + reach
    seg = np.zeros(len(P))
    for k in range(1, len(P)):
        seg[k] = seg[k - 1] + np.hypot(P[k, 0] - P[k - 1, 0], P[k, 1] - P[k - 1, 1])
    for j in prange(h):
        for i in range(w):
            x, z = X[j, i], Z[j, i]
            if x < lo_x or x > hi_x or z < lo_z or z > hi_z:
                continue
            best, at = 1e18, 0.0
            for k in range(len(P) - 1):
                ax, az = P[k, 0], P[k, 1]
                dx, dz = P[k + 1, 0] - ax, P[k + 1, 1] - az
                l2 = dx * dx + dz * dz + 1e-9
                t = clamp(((x - ax) * dx + (z - az) * dz) / l2)
                ex, ez = x - ax - dx * t, z - az - dz * t
                d = ex * ex + ez * ez
                if d < best:
                    best = d
                    at = seg[k] + np.sqrt(l2) * t
            D[j, i] = np.sqrt(best)
            T[j, i] = at
    return D, T


def spline(points, step=2.0):
    """Catmull-Rom through the points, resampled every `step` metres"""
    P = np.asarray(points, float)
    if len(P) < 3:
        n = max(2, int(np.hypot(*(P[1] - P[0])) / step))
        return np.stack([lerp(P[0], P[1], t) for t in np.linspace(0, 1, n)])
    G = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]])
    out = []
    for i in range(1, len(G) - 2):
        a, b, c, d = G[i - 1], G[i], G[i + 1], G[i + 2]
        n = max(2, int(np.linalg.norm(c - b) / step))
        for t in np.arange(n) / n:
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t**3))
    out.append(P[-1])
    return np.asarray(out)


# ---------------------------------------------------------------- erosion and light


@njit(fastmath=True)
def _drops(h, count, seed, floor, carry, bite, settle, steps, inertia):
    """particle erosion: gullies on the slopes, fans at their feet"""
    n = h.shape[0]
    rnd = seed
    for _ in range(count):
        rnd = (rnd * 1103515245 + 12345) & 0x7FFFFFFF
        px = 3 + (n - 7) * (rnd / 2147483648.0)
        rnd = (rnd * 1103515245 + 12345) & 0x7FFFFFFF
        py = 3 + (n - 7) * (rnd / 2147483648.0)
        if h[int(py), int(px)] < floor:
            continue
        dx = dy = 0.0
        speed = water = 1.0
        load = 0.0
        for _s in range(steps):
            ix, iy = int(px), int(py)
            fx, fy = px - ix, py - iy
            a, b, c, d = h[iy, ix], h[iy, ix + 1], h[iy + 1, ix], h[iy + 1, ix + 1]
            gx = (b - a) * (1 - fy) + (d - c) * fy
            gy = (c - a) * (1 - fx) + (d - b) * fx
            old = a * (1 - fx) * (1 - fy) + b * fx * (1 - fy) + c * (1 - fx) * fy + d * fx * fy
            dx = dx * inertia - gx * (1 - inertia)
            dy = dy * inertia - gy * (1 - inertia)
            l = np.sqrt(dx * dx + dy * dy)
            if l < 1e-6:
                break
            dx /= l
            dy /= l
            px += dx
            py += dy
            if px < 3 or py < 3 or px > n - 4 or py > n - 4:
                break
            jx, jy = int(px), int(py)
            ux, uy = px - jx, py - jy
            now = (h[jy, jx] * (1 - ux) * (1 - uy) + h[jy, jx + 1] * ux * (1 - uy)
                   + h[jy + 1, jx] * (1 - ux) * uy + h[jy + 1, jx + 1] * ux * uy)
            diff = now - old
            cap = max(-diff, 0.004) * speed * water * carry
            if load > cap or diff > 0:
                drop = min(diff, load) if diff > 0 else (load - cap) * settle
                load -= drop
                h[iy, ix] += drop * (1 - fx) * (1 - fy)
                h[iy, ix + 1] += drop * fx * (1 - fy)
                h[iy + 1, ix] += drop * (1 - fx) * fy
                h[iy + 1, ix + 1] += drop * fx * fy
            else:
                take = min((cap - load) * bite, -diff)
                for oy in range(-2, 3):
                    for ox in range(-2, 3):
                        w = max(0.0, 2.6 - np.sqrt(ox * ox + oy * oy)) / 20.6
                        h[iy + oy, ix + ox] -= take * w
                load += take
            speed = np.sqrt(max(0.0, speed * speed - diff * 3.2))
            water *= 0.985
            if now < floor - 0.6:
                break


@njit(parallel=True, fastmath=True)
def _sky(h, cell, dirs, steps):
    """how much of the sky each point sees, 0..1"""
    n = h.shape[0]
    out = np.empty((n, n), F)
    for j in prange(n):
        for i in range(n):
            s = 0.0
            for k in range(dirs):
                a = 6.2831853 * (k + 0.5) / dirs
                cx, cz = np.cos(a), np.sin(a)
                top = 0.0
                r = 1.0
                for _ in range(steps):
                    x, z = int(i + cx * r + 0.5), int(j + cz * r + 0.5)
                    if x < 0 or z < 0 or x >= n or z >= n:
                        break
                    t = (h[z, x] - h[j, i]) / (r * cell)
                    if t > top:
                        top = t
                    r *= 1.32
                s += 1 - top / np.sqrt(1 + top * top)
            out[j, i] = s / dirs
    return out


# ---------------------------------------------------------------- the land itself


class Land:
    def __init__(self, name, span=1536.0, size=2049, seed=1):
        self.name, self.span, self.size, self.seed = name, float(span), size, seed
        self.cell = span / (size - 1)
        ax = np.linspace(-span / 2, span / 2, size, dtype=F)
        self.X, self.Z = np.meshgrid(ax, ax)
        self.h = np.zeros((size, size), F)
        # mask channels, 0..1: worn paths, lushness (grass and trees), a spare one each world names, sky
        self.path = np.zeros_like(self.h)
        self.lush = np.zeros_like(self.h)
        self.extra = np.zeros_like(self.h)
        self.lists = {}
        self.places = {}
        self.lines = {}
        self.t0 = time.time()

    def log(self, *a):
        print(f"[{self.name} {time.time() - self.t0:5.1f}s]", *a, flush=True)

    # ---- reading

    def at(self, x, z, field=None):
        g = self.h if field is None else field
        u = np.clip((np.asarray(x, float) + self.span / 2) / self.cell, 0, self.size - 1.001)
        v = np.clip((np.asarray(z, float) + self.span / 2) / self.cell, 0, self.size - 1.001)
        i, j = u.astype(int), v.astype(int)
        fx, fz = u - i, v - j
        return ((g[j, i] * (1 - fx) + g[j, i + 1] * fx) * (1 - fz) + (g[j + 1, i] * (1 - fx) + g[j + 1, i + 1] * fx) * fz)

    def slope(self):
        """steepness as rise over run"""
        gz, gx = np.gradient(self.h, self.cell)
        return np.hypot(gx, gz)

    def normal_at(self, x, z, e=1.5):
        gx = (self.at(x + e, z) - self.at(x - e, z)) / (2 * e)
        gz = (self.at(x, z + e) - self.at(x, z - e)) / (2 * e)
        l = np.sqrt(gx * gx + gz * gz + 1)
        return np.stack([-gx / l, 1 / l, -gz / l], -1)

    # ---- shaping

    def erode(self, count=500_000, floor=0.6, carry=3.2, bite=0.16, settle=0.22, steps=56, inertia=0.12, seed=7):
        _drops(self.h, count, seed, floor, carry, bite, settle, steps, inertia)
        self.log("eroded")

    def crags(self, amount=1.0, lo=0.42, hi=0.95, seed=60, strata=0.5, above=0.05):
        """steep ground breaks into jointed blocks and ledges; gentle ground is left alone"""
        s = ndimage.gaussian_filter(self.slope(), 1.2)
        bare = smooth(lo, hi, s) * (self.h > above) * amount
        wob = 0.35 * fbm_a(self.X, self.Z, 0.5, 2, 71)
        big = blocks_a(self.X + wob * 3, self.Z, 0.115, seed)
        mid = blocks_a(self.X + wob, self.Z + wob, 0.29, seed + 9)
        self.h += bare * (2.3 * big + 0.95 * mid)
        band = self.h * 0.36 + 0.8 * fbm_a(self.X, self.Z, 0.02, 3, 77)
        f = band - np.floor(band)
        self.h += bare * strata * 2.4 * (smooth(0.22, 0.78, f) - f)
        self.log("crags")

    def pad(self, x, z, r, soft=10.0, y=None, rz=None, turn=0.0, clear=True):
        """level ground for a building. Returns its height."""
        rz = r if rz is None else rz
        c, s = np.cos(turn), np.sin(turn)
        dx, dz = self.X - x, self.Z - z
        u, v = np.abs(dx * c + dz * s) - r, np.abs(-dx * s + dz * c) - rz
        off = np.hypot(np.maximum(u, 0), np.maximum(v, 0))
        if y is None:
            y = float(np.mean(self.at(x + np.array([0, r, -r, 0, 0]) * 0.7, z + np.array([0, 0, 0, rz, -rz]) * 0.7)))
        w = 1 - smooth(0, soft, off + 0.18 * soft * fbm_a(self.X, self.Z, 0.12, 2, 81) * (off > 0))
        self.h = lerp(self.h, y, w).astype(F)
        if clear:
            self.lush *= 1 - (off < 0.6)
        return y

    def trail(self, points, width=2.2, soft=5.0, grade=0.42, wear=1.0, name=None, ends=None, dip=0.12):
        """a walkable path: the ground is cut and filled so the way never climbs steeper than `grade`"""
        P = spline(points)
        L = np.concatenate([[0], np.cumsum(np.hypot(*(np.diff(P, axis=0).T)))])
        y = self.at(P[:, 0], P[:, 1]).astype(float)
        if ends is not None:
            y[0] = ends[0] if ends[0] is not None else y[0]
            y[-1] = ends[1] if ends[1] is not None else y[-1]
        a, b = y[0], y[-1]
        for _ in range(160):
            y[1:-1] = 0.5 * y[1:-1] + 0.25 * (y[:-2] + y[2:])
        dl = np.diff(L)
        for _ in range(60):  # limit the grade both ways, keep the ends
            for k in range(1, len(y)):
                y[k] = min(max(y[k], y[k - 1] - grade * dl[k - 1]), y[k - 1] + grade * dl[k - 1])
            y[-1] = b
            for k in range(len(y) - 2, -1, -1):
                y[k] = min(max(y[k], y[k + 1] - grade * dl[k]), y[k + 1] + grade * dl[k])
            y[0] = a
        D, T = _polyline(self.X, self.Z, P, width + soft * 2 + 4)
        wob = 0.5 * fbm_a(self.X, self.Z, 0.35, 2, 91)
        near = D < width + soft * 2
        target = np.interp(T, L, y)
        w = np.where(near, 1 - smooth(width * 0.5, width * 0.5 + soft, D + wob), 0)
        self.h = (self.h * (1 - w) + (target - dip * (D < width)) * w).astype(F)
        worn = np.where(near, 1 - smooth(width * 0.32, width * 0.75, D + wob * 0.8), 0) * wear
        self.path = np.maximum(self.path, worn).astype(F)
        if name:
            self.lines[name] = [[float(p[0]), float(self.at(p[0], p[1])), float(p[1])] for p in P[:: max(1, len(P) // 160)]]
        return P, y

    def river(self, points, width=6.0, depth=2.2, bank=7.0, name=None, fall=None):
        """a channel that only ever runs downhill. Returns the water line as [x, y, z, half width]"""
        P = spline(points, 3.0)
        L = np.concatenate([[0], np.cumsum(np.hypot(*(np.diff(P, axis=0).T)))])
        y = ndimage.gaussian_filter1d(self.at(P[:, 0], P[:, 1]).astype(float), 4)
        y = np.minimum.accumulate(y) if fall is None else np.interp(L, *fall)
        D, T = _polyline(self.X, self.Z, P, width + bank * 3)
        half = width * 0.5 * (1 + 0.25 * np.interp(T, L, np.array([fbm(l * 0.02, 3.0, 2, 5) for l in L])))
        surf = np.interp(T, L, y)
        bed = surf - depth * (1 - np.clip(D / half, 0, 1) ** 2) - 0.15
        w = 1 - smooth(half, half + bank, D)
        cut = np.minimum(self.h, lerp(self.h, surf + 0.35 * np.clip((D - half) / bank, 0, 1) * bank * 0.5, w))
        self.h = np.where(D < half, np.minimum(cut, bed), cut).astype(F)
        out = [[float(p[0]), float(yy - 0.12), float(p[1]), float(width * 0.5)] for p, yy in zip(P, y)]
        if name:
            self.lines[name] = out
        return np.asarray(out)

    # ---- life

    def scatter(self, name, spacing, density, seed=1, scale=(0.8, 1.25), variants=3, sink=0.0, lean=0.0,
                align=0.0, sizes=None, keep_off_path=1.2, avoid=None, y_from=None):
        """jittered-grid placement. `density` is an array 0..1 the size of the land (chance of an instance).

        align: 0 stands upright, 1 follows the ground. lean: random tilt in radians.
        avoid: list of (x, z, radius) kept clear. Stored as x y z yaw scale tiltx tiltz variant."""
        n = int(self.span / spacing)
        g = (np.arange(n) + 0.5) * spacing - self.span / 2
        gx, gz = np.meshgrid(g, g)
        rng = np.random.default_rng(seed * 7919 + 13)
        gx = gx + rng.uniform(-0.48, 0.48, gx.shape) * spacing
        gz = gz + rng.uniform(-0.48, 0.48, gz.shape) * spacing
        x, z, roll = gx.ravel(), gz.ravel(), rng.uniform(0, 1, gx.size)
        keep = roll < self.at(x, z, density)
        x, z = x[keep], z[keep]
        if keep_off_path:
            ok = self.at(x, z, ndimage.maximum_filter(self.path, int(2 * keep_off_path / self.cell) + 1)) < 0.2
            x, z = x[ok], z[ok]
        for ax, az, r in avoid or []:
            ok = np.hypot(x - ax, z - az) > r
            x, z = x[ok], z[ok]
        m = len(x)
        s = rng.uniform(scale[0], scale[1], m) if sizes is None else sizes(x, z, rng)
        nrm = self.normal_at(x, z, 2.0)
        tx = nrm[:, 2] * align + rng.normal(0, 1, m) * lean
        tz = -nrm[:, 0] * align + rng.normal(0, 1, m) * lean
        y = (self.at(x, z) if y_from is None else y_from(x, z)) - sink * s
        out = np.stack([x, y, z, rng.uniform(0, 2 * np.pi, m), s, tx, tz, rng.integers(0, variants, m)], -1).astype(F)
        self.lists[name] = out if name not in self.lists else np.concatenate([self.lists[name], out])
        self.log(f"scatter {name}: {m}")
        return out

    def put(self, name, rows):
        """hand-placed instances: rows of (x, z, yaw, scale, variant), y taken from the ground"""
        out = np.array([[x, float(self.at(x, z)), z, yaw, s, 0, 0, v] for x, z, yaw, s, v in rows], F)
        self.lists[name] = out if name not in self.lists else np.concatenate([self.lists[name], out])

    def place(self, name, x, z, y=None, yaw=0.0, **more):
        """a named spot the game scripts look up"""
        self.places[name] = {"p": [float(x), float(self.at(x, z)) if y is None else float(y), float(z)], "yaw": float(yaw), **more}

    # ---- writing

    def sky(self, step=2, dirs=20, steps=20):
        """sky visibility at reduced resolution, back to full size"""
        small = ndimage.zoom(ndimage.gaussian_filter(self.h, 0.8), 1 / step, order=1)
        s = _sky(small.astype(F), self.span / (small.shape[0] - 1), dirs, steps)
        self.log("sky visibility")
        return ndimage.zoom(s, self.size / s.shape[0], order=1)[: self.size, : self.size]

    def save(self, mask_size=1024):
        folder = os.path.join(OUT, self.name)
        os.makedirs(folder, exist_ok=True)
        lo, hi = float(self.h.min()) - 0.01, float(self.h.max()) + 0.01
        (np.clip((self.h - lo) / (hi - lo), 0, 1) * 65535 + 0.5).astype("<u2").tofile(os.path.join(folder, "height.u16"))
        k = mask_size / self.size
        chans = [self.path, self.lush, self.extra, self.sky()]
        small = [np.clip(ndimage.zoom(ndimage.gaussian_filter(c, 0.45 / k), k, order=1), 0, 1)[:mask_size, :mask_size] for c in chans]
        (np.stack(small, -1) * 255 + 0.5).astype("u1").tofile(os.path.join(folder, "mask.rgba8"))
        names = {}
        with open(os.path.join(folder, "lists.f32"), "wb") as f:
            at = 0
            for k2, v in self.lists.items():
                v.astype("<f4").tofile(f)
                names[k2] = [at, len(v)]
                at += v.size
        info = {"name": self.name, "span": self.span, "size": self.size, "mask": mask_size, "low": lo, "high": hi,
                "lists": names, "places": self.places, "lines": self.lines}
        with open(os.path.join(folder, "info.json"), "w") as f:
            json.dump(info, f, ensure_ascii=False)
        self.log(f"saved, heights {lo:.1f} to {hi:.1f}, {sum(len(v) for v in self.lists.values())} instances")

    def preview(self, name="land", size=1100):
        """a quick shaded relief map for checking shapes: build/land/<world>/<name>.png"""
        from PIL import Image
        gz, gx = np.gradient(self.h, self.cell)
        l = np.sqrt(gx * gx + gz * gz + 1)
        lit = np.clip((gx * 0.55 + gz * 0.35 + 0.75) / l, 0, 1)
        land = np.stack([0.42 + 0.2 * smooth(0.5, 1.1, np.hypot(gx, gz)), np.full_like(lit, 0.5), 0.3 + 0.12 * smooth(0.5, 1.1, np.hypot(gx, gz))], -1)
        land = lerp(land, np.array([0.8, 0.72, 0.52]), self.path[..., None])
        deep = np.clip(-self.h / 30, 0, 1)[..., None]
        sea = lerp(np.array([0.35, 0.66, 0.66]), np.array([0.05, 0.2, 0.33]), deep ** 0.6)
        c = np.where(self.h[..., None] > 0, land * (0.35 + 0.9 * lit[..., None]) * (0.85 + self.h[..., None] / 300), sea * (0.8 + 0.25 * lit[..., None]))
        im = Image.fromarray((np.clip(c, 0, 1) * 255).astype("u1"))
        folder = os.path.join(OUT, self.name)
        os.makedirs(folder, exist_ok=True)
        im.resize((size, size), Image.LANCZOS).save(os.path.join(folder, name + ".png"))
