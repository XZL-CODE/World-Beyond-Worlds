"""The handful of tiling textures every material shares, computed from scratch into art/.

  noise.png    r, g: two fractal noises   b: cells   a: white noise          256
  rock.png     r: tone   g: crevices (0) to edges (1)   ba: slope / SLOPE    1024
  wood.png     r: tone   g: roughness   ba: slope   (u along the grain)      1024 x 512
  caustic.png  sunlight focused by ripples                                   512
  volume.png   8 x 8 slices of a 64 cube, the raw stuff of clouds            512
"""
import os

import numpy as np
from numba import njit, prange
from PIL import Image

from noise import clamp, fade, hash2, sstep

ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "art")
SLOPE = 1.6


@njit(inline="always")
def vt(x, y, px, py, seed):
    """value noise that repeats every px, py cells"""
    ix, iy = int(np.floor(x)), int(np.floor(y))
    fx, fy = fade(x - ix), fade(y - iy)
    a, b = hash2(ix % px, iy % py, seed), hash2((ix + 1) % px, iy % py, seed)
    c, d = hash2(ix % px, (iy + 1) % py, seed), hash2((ix + 1) % px, (iy + 1) % py, seed)
    return (a + (b - a) * fx) * (1 - fy) + (c + (d - c) * fx) * fy


@njit
def ft(u, v, per, octaves, seed):
    s, a, n = 0.0, 0.5, 0.0
    for i in range(octaves):
        s += a * vt(u * per, v * per, per, per, seed + i)
        n += a
        a *= 0.5
        per *= 2
    return s / n


@njit
def worley(u, v, per, seed):
    px, py = u * per, v * per
    cx, cy = int(np.floor(px)), int(np.floor(py))
    best = 9.0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = (cx + i) % per, (cy + j) % per
            dx = cx + i + hash2(gx, gy, seed) - px
            dy = cy + j + hash2(gx, gy, seed + 1) - py
            best = min(best, dx * dx + dy * dy)
    return np.sqrt(best)


@njit(parallel=True)
def noise(n):
    out = np.empty((n, n, 4))
    for j in prange(n):
        for i in range(n):
            u, v = i / n, j / n
            out[j, i, 0] = clamp((ft(u, v, 5, 5, 3) - 0.5) * 1.7 + 0.5)
            out[j, i, 1] = clamp((ft(u, v, 7, 5, 40) - 0.5) * 1.7 + 0.5)
            out[j, i, 2] = min(1.0, worley(u, v, 12, 71))
            out[j, i, 3] = hash2(i, j, 99)
    return out


@njit
def facet(u, v, per, seed, tilt, ledge):
    """a wall of tilted planes that step into each other. Returns height and distance to the edge"""
    px, py = u * per, v * per
    cx, cy = int(np.floor(px)), int(np.floor(py))
    ds, hs = np.empty(9), np.empty(9)
    f1 = f2 = 9.0
    n = 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = (cx + i) % per, (cy + j) % per
            dx = px - (cx + i) - 0.1 - 0.8 * hash2(gx, gy, seed)
            dy = py - (cy + j) - 0.1 - 0.8 * hash2(gx, gy, seed + 1)
            kx, ky = hash2(gx, gy, seed + 2) * 2 - 1, hash2(gx, gy, seed + 3) * 2 - 1
            l = np.sqrt(dx * dx + dy * dy)
            hs[n] = (hash2(gx, gy, seed + 4) - 0.5) * ledge + (dx * kx + dy * ky) * tilt
            ds[n] = l
            n += 1
            if l < f1:
                f2, f1 = f1, l
            elif l < f2:
                f2 = l
    s = w = 0.0
    for i in range(9):
        k = np.exp((f1 - ds[i]) * 30)
        s += k * hs[i]
        w += k
    return s / w / per, f2 - f1


@njit(parallel=True)
def rock_height(n):
    H = np.empty((n, n))
    for j in prange(n):
        for i in range(n):
            u, v = i / n, j / n
            wu = u + 0.034 * (ft(u, v, 4, 4, 11) - 0.5)
            wv = v + 0.034 * (ft(u, v, 4, 4, 23) - 0.5)
            h, ea = facet(wu, wv, 5, 31, 0.80, 0.62)
            b, eb = facet(wu + 0.01 * h, wv + 0.01 * h, 13, 47, 0.62, 0.55)
            c, ec = facet(wu, wv, 34, 59, 0.5, 0.45)
            h += b * 0.85 + c * 0.7
            open_ = sstep(0.42, 0.68, ft(u, v, 7, 3, 83))
            h -= sstep(0.055, 0.0, ea) * 0.013 * (0.25 + open_)
            h -= sstep(0.06, 0.0, eb) * 0.0045 * open_
            H[j, i] = h + (ft(u, v, 11, 6, 5) - 0.5) * 0.017
    return H


@njit(parallel=True)
def rock_tone(n):
    T = np.empty((n, n))
    for j in prange(n):
        for i in range(n):
            u, v = i / n, j / n
            T[j, i] = 0.5 + (ft(u, v, 3, 6, 90) - 0.5) * 0.9 + (ft(u, v, 40, 4, 95) - 0.5) * 0.55
    return T


def rock(n):
    h = rock_height(n)
    r = lambda x, y: np.roll(h, (-y, -x), (0, 1))
    gx, gy = (r(1, 0) - r(-1, 0)) * n * 0.5, (r(0, 1) - r(0, -1)) * n * 0.5
    k, K = n // 340, n // 64
    tight = (r(k, 0) + r(-k, 0) + r(0, k) + r(0, -k)) / 4 - h
    wide = (r(K, 0) + r(-K, 0) + r(0, K) + r(0, -K) + r(K, K) + r(-K, K) + r(K, -K) + r(-K, -K)) / 8 - h
    return np.stack([rock_tone(n), 0.5 - tight * 62 - wide * 11, -gx / SLOPE * 0.5 + 0.5, -gy / SLOPE * 0.5 + 0.5], -1)


@njit(parallel=True)
def _grain(w, h):
    G, P = np.empty((h, w)), np.empty((h, w))
    for j in prange(h):
        for i in range(w):
            u, v = i / w, j / h
            warp = vt(u * 3, v * 4, 3, 4, 5) + 0.5 * vt(u * 7, v * 9, 7, 9, 6)
            rings = (0.5 + 0.5 * np.sin((v * 13 + warp * 2.6) * 6.2831853)) ** 2.2
            fib = vt(u * 9, v * 210, 9, 210, 7) * 0.6 + vt(u * 24, v * 480, 24, 480, 8) * 0.4
            G[j, i] = rings * 0.45 + fib * 0.55
            pore = sstep(0.72, 0.9, vt(u * 22, v * 330, 22, 330, 9))
            P[j, i] = (1 - 0.38 * G[j, i]) * (1 - 0.28 * pore) * (0.88 + 0.24 * vt(u * 2, v * 3, 2, 3, 12))
    return G, P


def wood(w, h):
    G, P = _grain(w, h)
    gx = (G - np.roll(G, -1, 1)) * 0.8
    gy = (G - np.roll(G, -1, 0)) * 1.4
    return np.stack([P * 0.8, 0.5 + G * 0.3, gx * 0.5 + 0.5, gy * 0.5 + 0.5], -1)


def caustic(n, waves=44, seed=616):
    """push a grid of light rays through a rippled surface and count where they land"""
    rng = np.random.default_rng(seed)
    m = n * 4
    g = (np.arange(m) + 0.5) / m
    U, V = np.meshgrid(g, g)
    SX, SY = np.zeros_like(U), np.zeros_like(U)
    for i in range(waves):
        k = 1 + 11 * (i / (waves - 1)) ** 1.4
        a = rng.uniform(0, 2 * np.pi)
        kx, ky = round(np.cos(a) * k), round(np.sin(a) * k) or 1
        kk = np.hypot(kx, ky)
        amp = 0.021 / kk**1.55 * rng.uniform(0.7, 1.3)
        c = np.cos((kx * U + ky * V) * 2 * np.pi + rng.uniform(0, 6.28)) * amp * 2 * np.pi
        SX += kx * c
        SY += ky * c
    x = ((U - SX * 0.16) % 1 * n).astype(int) % n
    y = ((V - SY * 0.16) % 1 * n).astype(int) % n
    C = np.bincount((y * n + x).ravel(), minlength=n * n).reshape(n, n) / 16.0
    from scipy import ndimage

    C = ndimage.gaussian_filter(C, 1.1, mode="wrap")
    return np.clip(C / 5.0, 0, 1)


@njit(inline="always")
def _g3(ix, iy, iz, per, seed, dx, dy, dz):
    h = hash2((ix % per) + (iz % per) * 57, (iy % per) + (iz % per) * 113, seed + (iz % per))
    k = int(h * 12)
    a, b = (1.0 if k & 1 else -1.0), (1.0 if k & 2 else -1.0)
    ax = k // 4
    if ax == 0:
        return a * dx + b * dy
    if ax == 1:
        return a * dx + b * dz
    return a * dy + b * dz


@njit(inline="always")
def grad3(x, y, z, per, seed):
    ix, iy, iz = int(np.floor(x)), int(np.floor(y)), int(np.floor(z))
    dx, dy, dz = x - ix, y - iy, z - iz
    u, v, w = fade(dx), fade(dy), fade(dz)
    r = 0.0
    for k in range(2):
        for j in range(2):
            for i in range(2):
                r += (u if i else 1 - u) * (v if j else 1 - v) * (w if k else 1 - w) * _g3(ix + i, iy + j, iz + k, per, seed, dx - i, dy - j, dz - k)
    return 0.5 + 1.05 * r


@njit
def worley3(x, y, z, per, seed):
    px, py, pz = x * per, y * per, z * per
    cx, cy, cz = int(np.floor(px)), int(np.floor(py)), int(np.floor(pz))
    best = 9.0
    for k in range(-1, 2):
        for j in range(-1, 2):
            for i in range(-1, 2):
                gx, gy, gz = (cx + i) % per, (cy + j) % per, (cz + k) % per
                q = gx + gy * per + gz * per * per
                dx = cx + i + hash2(q, 1, seed) - px
                dy = cy + j + hash2(q, 2, seed) - py
                dz = cz + k + hash2(q, 3, seed) - pz
                best = min(best, dx * dx + dy * dy + dz * dz)
    return 1 - min(1.0, np.sqrt(best))


@njit(parallel=True)
def volume(n):
    out = np.empty((n, n, n))
    for k in prange(n):
        for j in range(n):
            for i in range(n):
                x, y, z = i / n, j / n, k / n
                base = grad3(x * 4, y * 4, z * 4, 4, 7) * 0.6 + grad3(x * 8, y * 8, z * 8, 8, 8) * 0.28 + grad3(x * 16, y * 16, z * 16, 16, 9) * 0.12
                w = worley3(x, y, z, 4, 60) * 0.62 + worley3(x, y, z, 8, 61) * 0.26 + worley3(x, y, z, 16, 62) * 0.12
                out[k, j, i] = clamp(base * 0.55 + w * 0.62 - 0.012)
    return out


def write(name, a, mode):
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype("u1"), mode).save(os.path.join(ART, name), optimize=True)
    print(name, a.shape, "mean", np.round(a.reshape(-1, a.shape[-1] if a.ndim == 3 else 1).mean(0), 3))


if __name__ == "__main__":
    write("noise.png", noise(256), "RGBA")
    write("rock.png", rock(1024), "RGBA")
    write("wood.png", wood(1024, 512), "RGBA")
    write("caustic.png", caustic(512), "L")
    v = volume(64)
    write("volume.png", v.reshape(8, 8, 64, 64).transpose(0, 2, 1, 3).reshape(512, 512), "L")
