"""The heap of stones on a high place (core/play/peak.gd), with the pole its pennant flies from: in stone, and one drawn with the brush."""
import sys

import numpy as np

from kit import C, TAU, Model, Part, V, rod, sphere, tube
from rocks import boulder

POLE = 4.6                             # metres
STONES = [(0.62, 0.00, 0.10, 0.40, 0.30), (0.50, 0.34, -0.42, 0.34, 0.25), (0.46, -0.44, -0.28, 0.33, 0.24), (0.36, -0.12, 0.62, 0.26, 0.18),       # wide, x, z, high, middle
          (0.46, 0.05, -0.06, 0.24, 0.55), (0.34, 0.03, 0.08, 0.20, 0.80), (0.25, -0.02, -0.04, 0.15, 1.00), (0.15, 0.03, 0.02, 0.10, 1.15)]


def cairn(name, stone, wood):
    m = Model(name)
    for i, (r, x, z, h, y) in enumerate(STONES):
        p = boulder(410 + i, 3, 9, (1.0, 1.0, 0.86)).scale(r, h, r).rot_y(i * 2.4).move(x, y - 0.04, z)
        m.add(p, stone, np.ones(3))
    lean = lambda y: V(0.16 + 0.02 * y, y, -0.13 - 0.012 * y)
    path = [lean(y) + V(0.012 * np.sin(y * 2.3), 0, 0.012 * np.cos(y * 1.7)) for y in np.linspace(-0.3, POLE, 9)]
    m.add(tube(np.array(path), np.linspace(0.042, 0.026, 9), 7), wood, C.driftwood * 0.7)
    top = path[-1]
    m.add(sphere(0.055, 10, 7).move(*top), wood, C.driftwood * 0.5)
    for y in (POLE - 0.22, POLE - 0.55):
        m.add(tube(np.array([lean(y) + V(np.cos(a) * 0.043, 0.02 * np.sin(a * 0.5), np.sin(a) * 0.043) for a in np.linspace(0, TAU, 9)]), 0.012, 5), wood, C.cord * 0.8)
    m.solid_hull([(np.cos(a) * r, y, np.sin(a) * r) for r, y in ((0.78, -0.2), (0.74, 0.35), (0.40, 0.75), (0.14, 1.2)) for a in np.linspace(0, TAU, 9)[:-1]])
    m.mark("tie", top - V(0, 0.36, 0))
    m.save(rays=40, far=1.2)


ALL = {"cairn": lambda: cairn("cairn", "rock", "wood"), "cairn_ink": lambda: cairn("cairn_ink", "inkrock", "inkbrush")}
if __name__ == "__main__":
    for k in sys.argv[1:] or ALL:
        ALL[k]()
