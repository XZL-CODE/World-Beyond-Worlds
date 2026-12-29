"""World 3, the Sandfall: what the three children of the next world carry when they go by outside the hourglass.

    python3 tools/bake/sandfall_passers.py [name ...]      then: tools/dev.sh pack name ..."""
import sys

import numpy as np

from clockmoon_props import POST
from common_props import cloud
from isles_buildings import sheet
from kit import TAU, Model, curve, hexcol, lathe, norm, rod, smooth_normals, sphere, tube

PAPER, INK, INDIGO = hexcol(0xF3E6CC), hexcol(0x262C38), hexcol(0x33476A)
STRING = 0.085                        # from the end of the stick to the back of the rabbit


def skin(m, line, w, h, seg, glow, hoops=True):
    """oiled paper over hoops along a line; w and h are half sizes at every point"""
    P = np.asarray(line, float)
    t = norm(np.gradient(P, axis=0))
    a = np.linspace(0, TAU, seg + 1)
    up = norm(np.array([0, 1, 0]) - t * t[:, 1:2])
    side = np.cross(t, up)
    rows = P[:, None] + side[:, None] * (np.cos(a)[None] * w[:, None])[..., None] + up[:, None] * (np.sin(a)[None] * h[:, None])[..., None]
    m.add(smooth_normals(sheet(rows, lambda q: q - P[len(P) // 2])), "paper", PAPER, glow=glow)
    if hoops:
        for i in range(2, len(P) - 2, 2):
            m.add(tube(rows[i][:-1], 0.0022, 4, closed=True), "wood", hexcol(0x6E5236), glow=0.12)


def round_ends(n, k=0.55):
    return np.sin(np.linspace(0.05, 0.97, n) * np.pi) ** k


def rabbit_hand():
    """the paper rabbit of World 4 without its wheels, a small one to carry: hangs from its origin by two strings, 0.34 m long, faces -z"""
    m = Model("rabbit_hand")
    y = -STRING - 0.085
    body = curve([(0, y, 0.150), (0, y + 0.006, 0.08), (0, y + 0.008, 0.0), (0, y, -0.07), (0, y + 0.012, -0.110)], 4)
    skin(m, body, 0.088 * round_ends(len(body)), 0.085 * round_ends(len(body)), 18, 1.0)
    head = curve([(0, y + 0.060, -0.075), (0, y + 0.070, -0.12), (0, y + 0.062, -0.165), (0, y + 0.050, -0.195)], 4)
    skin(m, head, 0.060 * round_ends(len(head), 0.6), 0.058 * round_ends(len(head), 0.6), 16, 0.85, False)
    for k in (-1, 1):
        ear = curve([(k * 0.022, y + 0.110, -0.105), (k * 0.034, y + 0.165, -0.088), (k * 0.044, y + 0.215, -0.050), (k * 0.048, y + 0.245, -0.010)], 4)
        skin(m, ear, 0.024 * round_ends(len(ear), 0.6), 0.012 * round_ends(len(ear), 0.6), 10, 0.6, False)
        m.add(sphere(0.0095, 10, 7).move(k * 0.050, y + 0.078, -0.145), "paint", INK)
        for a in np.linspace(0, TAU, 6)[:-1]:
            m.add(sphere(0.012, 8, 5).scale(0.25, 1, 1).move(k * 0.086, y + 0.012 + 0.025 * np.cos(a), 0.02 + 0.025 * np.sin(a)), "paint", INDIGO * 1.6, glow=0.25)
        m.add(rod((0, 0, 0), (0, y + 0.088, k * 0.055), 0.0016, 4), "rope", INK)
    m.add(sphere(0.026, 12, 8).scale(1, 1, 0.6).move(0, y + 0.050, -0.190), "paper", PAPER, glow=0.85)      # its snout, and the nose on it
    m.add(sphere(0.009, 8, 5).move(0, y + 0.058, -0.206), "paint", hexcol(0xB98078), glow=0.2)
    m.add(sphere(0.052, 14, 8).scale(1, 1, 0.45).move(0, y + 0.012, -0.108), "paper", PAPER, glow=1.0)
    m.add(sphere(0.030, 12, 8).move(0, y + 0.028, 0.158), "paper", PAPER, glow=0.7)
    for i in range(7):                                                                    # a tassel under it
        a = i * TAU / 7
        m.add(rod((0, y - 0.080, 0), (0.010 * np.cos(a), y - 0.165, 0.010 * np.sin(a)), 0.0028, 4), "rope", INDIGO * 1.6, glow=0.2)
    m.mark("flame", (0, y + 0.005, 0))
    m.save(rays=24, far=0.05, floor=None)


def rabbit_stick():
    """the stick it hangs from: from the hand at the origin to its end, 0.34 m towards -z"""
    m = Model("rabbit_stick")
    m.add(tube(curve([(0, 0, 0.06), (0, 0.003, -0.08), (0, 0.012, -0.22), (0, 0.010, -0.34)], 5), 0.0065, 7), "wood", hexcol(0x6E5236))
    m.mark("end", (0, 0.008, -0.335))
    m.save(rays=16, far=0.05, floor=None)


def hourglass_post():
    """one of the four posts of World 4's `hourglass`, in its measure: turned from dark wood, bound with brass"""
    m = Model("hourglass_post")
    half = curve(POST[1:], 5)
    line = np.vstack([half, (half[::-1] * (1, -1) + (0, 1.70))[1:]])
    m.add(lathe(line, 40, 0.9), "wood", lambda p: hexcol(0x9A6238) * (0.88 + 0.24 * cloud(p * (30, 2.2, 30), 5, 3))[:, None])
    for y, wide in ((0.215, 1), (0.376, 1), (0.392, 0.6), (0.442, 0.6), (0.458, 1), (0.728, 1), (0.746, 0.6), (0.79, 1), (0.85, 1.2)):
        for at in {y, 1.70 - y}:
            r = np.interp(at, line[:, 1], line[:, 0])
            m.add(lathe([(r - 0.004, at - 0.009 * wide), (r + 0.005, at - 0.004 * wide), (r + 0.005, at + 0.004 * wide), (r - 0.004, at + 0.009 * wide)], 40, 0.5), "metal", hexcol(0xF0C468))
    m.save(rays=24, far=0.05, floor=None)


ALL = {f.__name__: f for f in (rabbit_hand, rabbit_stick, hourglass_post)}
if __name__ == "__main__":
    for k in sys.argv[1:] or ALL:
        ALL[k]()
