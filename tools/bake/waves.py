"""Ripples for every water surface: art/wave_a.png (long) and art/wave_b.png (short).

A band of travelling waves that share one frequency w is  C(x) cos(wt) + S(x) sin(wt),  so two still pictures give
motion that never repeats, never steps, and has mipmaps. rg = slope of C, ba = slope of S, both divided by SCALE."""
import os

import numpy as np
from PIL import Image

N = 256
TILE = 5.0          # metres the picture covers at its natural size
SCALE = 0.42        # slope stored as 1.0
ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "art")


def band(k0, k1, count, seed, wind=1.15):
    rng = np.random.default_rng(seed)
    v, u = np.mgrid[0:N, 0:N] / N
    out = np.zeros((4, N, N))
    ks = []
    for i in range(count):
        k = k0 * (k1 / k0) ** ((i + rng.uniform(0.1, 0.9)) / count)
        a = wind + rng.normal() * (0.32 + 0.5 * (k / 40))
        kx, ky = int(round(np.cos(a) * k)), int(round(np.sin(a) * k)) or 1
        kk = np.hypot(kx, ky)
        ks.append(kk)
        amp = 0.028 / kk**1.5 / (1 + (kk / 34) ** 4) * rng.uniform(0.7, 1.3)
        p = 2 * np.pi * (kx * u + ky * v) + rng.uniform(0, 2 * np.pi)
        s = amp * 2 * np.pi / TILE
        # height = A sin(p - wt); slope = A k cos(p - wt) = A k (cos p cos wt + sin p sin wt)
        c, n = np.cos(p), np.sin(p)
        out += np.stack([s * kx * c, s * ky * c, s * kx * n, s * ky * n])
    w = np.sqrt(9.8 * 2 * np.pi * np.mean(ks) / TILE)
    print(f"band {k0}-{k1}: rms slope {np.sqrt((out[:2] ** 2).sum(0).mean()):.3f}, peak {np.abs(out).max():.3f}, w = {w:.2f} rad/s")
    return out, w


for name, args in {"wave_a": (1.0, 8.0, 26, 616), "wave_b": (8.0, 38.0, 40, 617)}.items():
    s, w = band(*args)
    px = np.clip(s / SCALE * 0.5 + 0.5, 0, 1).transpose(1, 2, 0)
    Image.fromarray((px * 255 + 0.5).astype("u1"), "RGBA").save(os.path.join(ART, name + ".png"))
