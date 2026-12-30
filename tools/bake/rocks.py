"""Boulders and crags: balls cut by planes, split along joints, ledged by bedding. Their colour comes from the rock shader."""
import sys

import numpy as np

from kit import C, Model, Part, V, box, group, icosphere, norm, smooth_normals
from noise import fbm, gnoise


def n3(p, f, seed, oct=3):
    """cheap 3D noise from three planes"""
    q = p * f
    return np.array([(fbm(a + 7 * seed, b, oct, seed) + fbm(b + 3, c + 5 * seed, oct, seed + 1) + fbm(c, a + 11, oct, seed + 2)) / 3 * 1.6 for a, b, c in q])


def boulder(seed, level=4, cuts=11, squash=(1, 0.8, 1), rough=1.0):
    rng = np.random.default_rng(seed)
    p = icosphere(level)
    u = p.pos.copy()
    q = u * 1.02
    for _ in range(cuts):
        n, d = norm(rng.normal(size=3)), rng.uniform(0.52, 0.86)
        over = q @ n - d
        k = np.where(over > 0, over * (1 - 0.06 / (0.06 + np.maximum(over, 0))), 0)
        q = q - n * k[:, None]
    q = q * (1 + 0.10 * n3(u, 2.1, seed) + rough * 0.035 * n3(u, 7.0, seed + 9, 4))[:, None]
    p.pos = q * squash
    return smooth_normals(p)


def crag(seed, level=5, tall=1.4, lean=0.12):
    """a jointed block of cliff: upright faces, ledges, a broken top. About one metre in radius, base sunk below 0"""
    rng = np.random.default_rng(seed)
    p = icosphere(level)
    u = p.pos.copy()
    q = u * 1.25
    yaw = rng.uniform(0, 3)
    for i in range(9):  # upright joints
        a = yaw + i * 2 * np.pi / 9 + rng.uniform(-0.25, 0.25)
        n, d = norm([np.cos(a), rng.uniform(-0.10, 0.16), np.sin(a)]), rng.uniform(0.62, 0.95)
        over = q @ n - d
        q = q - n * np.where(over > 0, over * 0.985, 0)[:, None]
    for _ in range(3):  # a broken, sloping top
        n, d = norm([rng.normal() * 0.45, 1, rng.normal() * 0.45]), rng.uniform(0.62, 0.9)
        over = q @ n - d
        q = q - n * np.where(over > 0, over * 0.985, 0)[:, None]
    q = q * [1, tall, 1]
    # bedding: each layer steps in or out
    out = norm(q * [1, 0, 1] + 1e-6)
    lay = q[:, 1] * 3.1 / tall + 0.35 * n3(u, 1.3, seed + 4)
    k = np.floor(lay)
    f = lay - k
    step = np.array([gnoise(v * 3.7 + 0.5, seed * 1.3, seed) for v in k]) * 0.20
    lip = 0.055 * np.where(f < 0.12, f / 0.12 - 1, 0)
    side = np.clip(1 - np.abs(norm(q / [1, tall, 1])[:, 1]) * 0.8, 0, 1)
    q = q + out * ((step + lip) * side)[:, None]
    q = q * (1 + 0.055 * n3(u, 2.4, seed + 1) + 0.028 * n3(u, 8.0, seed + 2, 4))[:, None]
    q[:, 0] += q[:, 1] * rng.uniform(-lean, lean)
    q[:, 2] += q[:, 1] * rng.uniform(-lean, lean)
    p.pos = q
    return smooth_normals(p)


def save(name, part, far=(0, 40, 130)):
    m = Model(name)
    m.add(part, "rock", np.ones(3))
    pts = part.pos[np.random.default_rng(1).choice(part.count, min(600, part.count), replace=False)]
    from scipy.spatial import ConvexHull
    h = ConvexHull(pts)
    v = pts[h.vertices]
    m.solid_hull(v[np.linspace(0, len(v) - 1, min(40, len(v))).astype(int)])
    m.save(ao=True, rays=32, far=0.8, floor=None)


def boulders():
    for i in range(6):
        save(f"boulder_{i}", boulder(100 + i, 4 if i < 4 else 3, [9, 12, 8, 14, 10, 16][i], [(1, 0.72, 0.9), (1.1, 0.62, 0.95), (0.9, 0.95, 1), (1.2, 0.5, 0.85), (1, 0.8, 1), (1, 0.66, 1.1)][i]))


def crags():
    for i in range(6):
        save(f"crag_{i}", crag(200 + i, 5, [1.3, 1.7, 1.1, 1.5, 0.9, 2.1][i]))


ALL = {"boulder": boulders, "crag": crags}
if __name__ == "__main__":
    for k in sys.argv[1:] or ALL:
        ALL[k]()
