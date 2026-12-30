"""The picture on the dock: six worlds, each inside the next, and a small flame in the innermost.   python3 tools/bake/icon.py"""
from pathlib import Path

import numpy as np
from PIL import Image

N = 1024
S = 2                                    # drawn twice as large and made smaller
ROOT = Path(__file__).resolve().parents[2]


def rgb(h):
    c = np.array([h >> 16 & 255, h >> 8 & 255, h & 255]) / 255.0
    return c ** 2.2


def grain(n, cells, seed):
    """soft noise of about so many cells across, 0..1"""
    small = np.random.default_rng(seed).random((cells + 3, cells + 3)).astype(np.float32)
    im = Image.fromarray(small).resize((n, n), Image.BICUBIC)
    return np.asarray(im)


n = N * S
y, x = np.mgrid[0:n, 0:n].astype(np.float32) / S - N / 2 + 0.25
paper = grain(n, 420, 1) * 0.5 + grain(n, 90, 2) * 0.3 + grain(n, 14, 3) * 0.2 - 0.5
img = np.ones((n, n, 3), np.float32) * rgb(0xE9E4D8) * (1.0 + 0.10 * paper[..., None])


def soft(d, w=1.0):
    return np.clip(0.5 - d / w, 0.0, 1.0)[..., None]


def disc(cy, r, top, low, seed):
    """a round world with a wavering edge: a shadow under it, light on its rim"""
    global img
    a = np.arctan2(y - cy, x)
    wob = sum(np.sin(a * k + seed * 1.7 * k) * r * w for k, w in ((2, 0.006), (3, 0.005), (5, 0.003), (9, 0.0015)))
    d = np.hypot(x, y - cy) - r - wob + (paper * 5.0)
    under = np.hypot(x, y - cy - r * 0.035) - r * 1.012
    img *= 1.0 - 0.34 * np.clip(1.0 - under / (r * 0.10), 0, 1)[..., None] ** 2 * (d > -2)[..., None]
    t = np.clip((y - cy + r) / (2 * r), 0, 1)[..., None]
    col = rgb(top) * (1 - t) + rgb(low) * t
    col = col * (1.0 + 0.22 * paper[..., None])
    edge = np.clip(1.0 + d / (r * 0.10), 0, 1)[..., None]
    col = col * (1.0 - 0.22 * edge ** 2)                              # pigment gathers at the rim
    k = soft(d, 2.0)
    img = img * (1 - k) + col * k
    return d


R = [372, 303, 239, 180, 126, 78]
FLOOR = 372.0
TONES = [(0x1B2550, 0x3A3F78), (0xF1ECE0, 0xBFBBB0), (0x5E83AD, 0xB9CEDC), (0xE6BD83, 0xC97F52), (0x9DBBA6, 0x5C8C82), (0x3F8FA3, 0x123F57)]
at = []
for i, (r, (top, low)) in enumerate(zip(R, TONES)):
    cy = FLOOR - r - 15.0 * i
    at.append((cy, r))
    d = disc(cy, r, top, low, i + 1)
    if i == 0:                                                        # stars, only in the outermost
        g = np.random.default_rng(8)
        for _ in range(46):
            a, q = g.random() * np.pi - np.pi, r * (0.62 + 0.33 * g.random())
            sx, sy, s = np.cos(a) * q, cy + np.sin(a) * q, 1.3 + 2.6 * g.random() ** 3
            k = np.exp(-((x - sx) ** 2 + (y - sy) ** 2) / (s * s))[..., None]
            img += k * rgb(0xF3E6C4) * 0.9
    if i == 1:                                                        # far hills in one wash of ink
        ridge = cy - r * 0.42 + 26 * np.sin(x / 47 + 1.0) + 15 * np.sin(x / 19) - 40 * np.exp(-((x + 92) / 46) ** 2) - 58 * np.exp(-((x - 74) / 38) ** 2)
        k = np.clip((y - ridge) / 3, 0, 1) * np.clip(1.0 - (y - ridge) / 120, 0, 1) * (d < -6)
        img = img * (1 - 0.62 * k[..., None]) + rgb(0x2A2D33) * 0.62 * k[..., None]

cy, r = at[-1]
f = cy + 22.0                                                         # the flame's foot
img += (np.exp(-(x ** 2 + (y - f + 34) ** 2) / 52.0 ** 2) * 0.30)[..., None] * rgb(0xF0B65C)
for scale, col, up in ((1.0, 0xC8321E, 0.0), (0.52, 0xF6E3B4, 3.0)):
    h = 86.0 * scale
    v = (f - up - y) / h
    wide = 25.0 * scale * np.clip(np.sin(np.pi * np.clip(v, 0, 1) ** 0.62), 0, 1) ** 0.85 * (1.0 - 0.25 * v)
    lean = 5.0 * scale * np.sin(v * 2.6)
    k = np.clip((wide - np.abs(x - lean)) / 1.5 + 0.5, 0, 1) * (v > 0) * (v < 1)
    img = img * (1 - k[..., None]) + rgb(col) * k[..., None]

# the rounded tile of the dock, with its own small shadow
half, corner = 412.0, 186.0
q = np.hypot(np.maximum(np.abs(x) - half + corner, 0), np.maximum(np.abs(y) - half + corner, 0)) - corner
q2 = np.hypot(np.maximum(np.abs(x) - half + corner, 0), np.maximum(np.abs(y - 10) - half + corner, 0)) - corner
tile = soft(q, 1.5)[..., 0]
shade = 0.30 * np.clip(1.0 - np.maximum(q2, 0) / 26.0, 0, 1) ** 2
alpha = tile + (1 - tile) * shade
out = np.concatenate([np.clip(img, 0, 1) ** (1 / 2.2) * (tile / np.maximum(alpha, 1e-4))[..., None], alpha[..., None]], -1)
im = Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").resize((N, N), Image.LANCZOS)
im.save(ROOT / "art/icon.png", optimize=True)
