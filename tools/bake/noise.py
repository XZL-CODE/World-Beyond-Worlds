"""Hash-based noise, compiled with numba. Every function is a pure function of its inputs, so a world
bakes to exactly the same land on every machine."""
import numpy as np
from numba import njit, prange

F = np.float32


@njit(inline="always")
def hash2(ix, iy, seed):
    h = (ix * 374761393 + iy * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    h = ((h ^ (h >> 15)) * 1911520717) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFFFFFF) / 4294967296.0


@njit(inline="always")
def fade(t):
    return t * t * t * (t * (t * 6 - 15) + 10)


@njit(inline="always")
def clamp(x, a=0.0, b=1.0):
    return a if x < a else (b if x > b else x)


@njit(inline="always")
def sstep(a, b, x):
    t = clamp((x - a) / (b - a))
    return t * t * (3 - 2 * t)


@njit(inline="always")
def _grad(ix, iy, seed, dx, dy):
    a = hash2(ix, iy, seed) * 6.283185307
    return np.cos(a) * dx + np.sin(a) * dy


@njit(inline="always")
def gnoise(x, y, seed):
    """gradient noise, about -1..1"""
    ix = int(np.floor(x))
    iy = int(np.floor(y))
    fx = x - ix
    fy = y - iy
    u = fade(fx)
    v = fade(fy)
    a = _grad(ix, iy, seed, fx, fy)
    b = _grad(ix + 1, iy, seed, fx - 1, fy)
    c = _grad(ix, iy + 1, seed, fx, fy - 1)
    d = _grad(ix + 1, iy + 1, seed, fx - 1, fy - 1)
    return ((a + (b - a) * u) * (1 - v) + (c + (d - c) * u) * v) * 1.5


@njit
def fbm(x, y, octaves, seed, gain=0.5):
    """fractal sum, about -1..1. Each octave is rotated so the lattice never shows."""
    a = 1.0
    s = 0.0
    n = 0.0
    for i in range(octaves):
        s += a * gnoise(x, y, seed + i * 17)
        n += a
        a *= gain
        x, y = x * 1.6 - y * 1.2, x * 1.2 + y * 1.6
    return s / n


@njit
def ridged(x, y, octaves, seed, gain=0.5):
    """ridge noise 0..1, near 1 on the crests"""
    a = 1.0
    s = 0.0
    n = 0.0
    prev = 1.0
    for i in range(octaves):
        r = 1 - abs(gnoise(x, y, seed + i * 31))
        r = r * r * prev
        prev = clamp(r * 1.6)
        s += a * r
        n += a
        a *= gain
        x, y = x * 1.6 - y * 1.2, x * 1.2 + y * 1.6
    return s / n


@njit
def blocks(x, y, seed):
    """jointed rock: each cell has its own height and tilt, with a crack between cells. About -1..1"""
    ix = int(np.floor(x))
    iy = int(np.floor(y))
    f1 = 9.0
    f2 = 9.0
    val = 0.0
    for j in range(-1, 2):
        for i in range(-1, 2):
            cx = ix + i
            cy = iy + j
            px = cx + 0.12 + 0.76 * hash2(cx, cy, seed)
            py = cy + 0.12 + 0.76 * hash2(cx, cy, seed + 1)
            dx = x - px
            dy = y - py
            d = dx * dx + dy * dy
            if d < f1:
                f2 = f1
                f1 = d
                tx = hash2(cx, cy, seed + 2) - 0.5
                ty = hash2(cx, cy, seed + 3) - 0.5
                val = (hash2(cx, cy, seed + 4) - 0.5) * 1.3 + (dx * tx + dy * ty) * 1.5
            elif d < f2:
                f2 = d
    crack = 1 - sstep(0.0, 0.09, np.sqrt(f2) - np.sqrt(f1))
    return val - crack * 0.4


@njit
def cells(x, y, seed):
    """distance to the nearest feature point 0..~1, and that cell's random value"""
    ix = int(np.floor(x))
    iy = int(np.floor(y))
    f1 = 9.0
    v = 0.0
    for j in range(-1, 2):
        for i in range(-1, 2):
            cx = ix + i
            cy = iy + j
            dx = x - (cx + hash2(cx, cy, seed))
            dy = y - (cy + hash2(cx, cy, seed + 1))
            d = dx * dx + dy * dy
            if d < f1:
                f1 = d
                v = hash2(cx, cy, seed + 2)
    return np.sqrt(f1), v


# ---- whole-array versions. X and Z are world coordinates in metres ----


@njit(parallel=True, fastmath=True)
def fbm_a(X, Z, freq, octaves, seed, gain=0.5):
    out = np.empty(X.shape, F)
    for j in prange(X.shape[0]):
        for i in range(X.shape[1]):
            out[j, i] = fbm(X[j, i] * freq + 13.7, Z[j, i] * freq - 7.1, octaves, seed, gain)
    return out


@njit(parallel=True, fastmath=True)
def ridged_a(X, Z, freq, octaves, seed, gain=0.5):
    out = np.empty(X.shape, F)
    for j in prange(X.shape[0]):
        for i in range(X.shape[1]):
            out[j, i] = ridged(X[j, i] * freq + 5.3, Z[j, i] * freq + 1.9, octaves, seed, gain)
    return out


@njit(parallel=True, fastmath=True)
def blocks_a(X, Z, freq, seed):
    out = np.empty(X.shape, F)
    for j in prange(X.shape[0]):
        for i in range(X.shape[1]):
            out[j, i] = blocks(X[j, i] * freq, Z[j, i] * freq, seed)
    return out


@njit(parallel=True, fastmath=True)
def cells_a(X, Z, freq, seed):
    out = np.empty(X.shape, F)
    val = np.empty(X.shape, F)
    for j in prange(X.shape[0]):
        for i in range(X.shape[1]):
            a, b = cells(X[j, i] * freq, Z[j, i] * freq, seed)
            out[j, i] = a
            val[j, i] = b
    return out, val


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def lerp(a, b, t):
    return a + (b - a) * t
