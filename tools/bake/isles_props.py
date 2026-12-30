"""The things of World 1: jetty, boats, the red bridge, the great arch, whale bones, a wreck, and the glass float itself.

    python3 isles_props.py                 bake them all
    python3 isles_props.py jetty skiff     only some
"""
import sys

import numpy as np

from common_props import (DARK_WOOD, FLAME, GLASS, GREY_WOOD, IRON, NEW_WOOD, OLD_ROPE, OLD_WOOD, RUST, WEED, beam, bench_at, blend, block, box_uv, bubble, cloud, coil,
                          crate_at, basket_at, ease, hang, lantern, lash, laid_rope, masonry, mossy, post_with_lantern, ramp, ribbon, rope, rubble, slab, surface, timber, tone, worn)
from kit import C, TAU, Model, Part, V, _grid, box, curve, cylinder, extrude, group, hexcol, icosphere, lathe, norm, patch, rod, sphere, tube

BONE = hexcol(0xC9BFA6)
FADED_RED, BARE = hexcol(0xB23A24), hexcol(0x6E5140)
FADED_BLUE = hexcol(0x4A6470)


# ---------------------------------------------------------------- jetties


def pile(m, x, z, top, r=0.14, foot=-5.0, rng=None, cap=True):
    """a round pile driven into the sea bed, with what the sea hangs on it"""
    lean = rng.uniform(-0.035, 0.035, 2)
    k = np.array([foot, -1.4, -0.3, 0.45, max(top - 0.35, 0.6), top])
    P = np.stack([x + lean[0] * (k - top) * 0.5, k, z + lean[1] * (k - top) * 0.5], 1)
    p = tube(P, [r * 1.12, r * 1.08, r * 1.03, r * 0.98, r, r * 0.97], 12, caps=False)
    p.pos += p.nrm * (0.10 * r * cloud(p.pos * [1, 0.25, 1], 5.5, int(rng.integers(99))))[:, None]
    m.add(p.shift_uv(rng.uniform(0, 9), 0), "wood", lambda q: blend(np.tile(OLD_WOOD * 0.72, (len(q), 1)), OLD_WOOD * 1.12, ease(0.3, 1.2, q[:, 1])), phase=rng.uniform())
    if cap:
        m.add(lathe([(r * 0.97, -0.004), (r * 0.80, 0.035), (0, 0.055)], 12).move(P[-1, 0], top, P[-1, 2]), "wood", OLD_WOOD * 1.1, phase=rng.uniform())
    for _ in range(16):   # barnacles
        a, y = rng.uniform(0, TAU), rng.normal(-0.02, 0.17)
        s = rng.uniform(0.014, 0.032)
        q = lathe([(s, 0), (s * 0.55, s * 0.8), (s * 0.3, s * 0.72)], 5, 0.2).rot_x(np.pi / 2).move(0, 0, r * 0.97).rot_y(a)
        cx, cz = np.interp(y, k, P[:, 0]), np.interp(y, k, P[:, 2])
        m.add(q.move(cx, y, cz), "plaster", hexcol(0xA9A593) * rng.uniform(0.7, 1.1))
    for _ in range(4):   # weed
        a, y = rng.uniform(0, TAU), rng.uniform(-0.15, 0.28)
        cx, cz = np.interp(y, k, P[:, 0]), np.interp(y, k, P[:, 2])
        d = V(np.cos(a), 0, np.sin(a))
        t = np.linspace(0, 1, 4)[:, None]
        l = rng.uniform(0.25, 0.6)
        q = V(cx, y, cz) + d * (r * 0.98 + 0.03 * np.sin(t * 3)) - V(0, l, 0) * t + np.cross(d, (0, 1, 0)) * 0.05 * t * t
        m.add(ribbon(q, rng.uniform(0.05, 0.10), np.cross(d, (0, 1, 0)), 0.3), "leaf", tone(WEED, rng.uniform(0.5, 0.9)), glow=0.3)
    return P[-1]


def deck_planks(m, z0, z1, y, wide, rng, gone=(), fresh=(), nails=True):
    z, i = z0, 0
    while z < z1 - 0.08:
        w = min(rng.uniform(0.155, 0.225), z1 - z)
        if i not in gone:
            l0, l1 = -wide / 2 - rng.uniform(0, 0.07), wide / 2 + rng.uniform(0, 0.07)
            h = y(z + w / 2) if callable(y) else y
            t = 0.055
            yaw, up = rng.uniform(-0.006, 0.006), rng.uniform(-0.007, 0.004)
            c = NEW_WOOD * 0.62 if i in fresh else GREY_WOOD * rng.uniform(0.74, 1.14)
            slope = 0.0
            if callable(y):
                slope = np.arctan2(y(z + w) - y(z), w)
            q = timber(np.array([(l0, 0, 0), (0, -rng.uniform(0.0, 0.012), 0), (l1, 0, 0)]), w - rng.uniform(0.012, 0.030), t, 0.009, rng=rng)
            q.rot_z(rng.uniform(-0.004, 0.004)).rot_y(yaw).rot_x(-slope).move(0, h - t / 2 + up, z + w / 2)
            m.add(q, "wood", c)
            if nails:
                for x in (-wide / 2 + 0.16, wide / 2 - 0.16):
                    for k in (-0.25, 0.25):
                        if rng.uniform() < 0.35:
                            continue
                        n = box(0.015, 0.010, 0.015, skip="-y").rot_y(rng.uniform(0, 1.5)).move(x + rng.uniform(-0.02, 0.02), h + up + 0.003, z + w / 2 + k * w)
                        m.add(n, "metal", RUST * 1.3, wear=1.0)
        z += w
        i += 1


def jetty_frame(m, bents, wide, deck, rng, tall, deep=-5.0):
    """piles in pairs with cap beams and braces, stringers between. tall: (bent, side) -> height of the posts that rise above the deck"""
    tops = {}
    for i, z in enumerate(bents):
        ground = -0.9 if z < 1 else -2.2 if z < 5 else deep
        for s in (-1, 1):
            h = tall.get((i, s), deck - 0.33)
            x = s * (wide / 2 - 0.06 if (i, s) not in tall else wide / 2 + 0.10)
            tops[(i, s)] = pile(m, x, z, h, 0.135 + rng.uniform(-0.01, 0.014), ground, rng, (i, s) in tall)
        y = deck - 0.055 - 0.20 - 0.09
        m.add(beam((-wide / 2 - 0.28, y + rng.uniform(-0.01, 0.01), z), (wide / 2 + 0.28, y, z + rng.uniform(-0.02, 0.02)), 0.17, 0.19, 0.022, rng=rng), "wood", OLD_WOOD * 0.92)
        for s in (-1, 1):
            m.add(lash((s * (wide / 2 + 0.0), y, z), (0.25 * s, 1, 0), 0.165, 3, 0.017, 10), "rope", OLD_ROPE * 0.75)
        if z > 4:
            for s in (-1, 1):
                m.add(beam((s * (wide / 2 - 0.1), 0.62, z + s * 0.13), (-s * (wide / 2 - 0.1), -1.25, z + s * 0.13), 0.075, 0.13, 0.012, up=(0, 0, 1), rng=rng), "wood", OLD_WOOD * 0.8)
    for x in (-wide / 2 + 0.22, 0.0, wide / 2 - 0.22):
        for a, b in zip(bents[:-1], bents[1:]):
            m.add(beam((x + rng.uniform(-0.03, 0.03), deck - 0.155, a - 0.16), (x + rng.uniform(-0.03, 0.03), deck - 0.155, b + 0.16), 0.13, 0.20, 0.016, rng=rng, sag=0.015, div=2), "wood", OLD_WOOD * rng.uniform(0.85, 1.0))
    return tops


def ladder(m, x, z, top, foot, rng, side=1):
    """on the side of a jetty that looks along `side` x"""
    for k in (-0.21, 0.21):
        m.add(beam((x, foot, z + k), (x - side * 0.02, top, z + k), 0.06, 0.085, 0.014, up=(1, 0, 0), rng=rng), "wood", OLD_WOOD * 0.95)
    y = foot + 0.25
    while y < top - 0.2:
        m.add(rod((x, y, z - 0.25), (x, y + rng.uniform(-0.01, 0.01), z + 0.25), 0.026, 7), "wood", GREY_WOOD * rng.uniform(0.8, 1.0), phase=rng.uniform())
        y += 0.29


def jetty():
    m = Model("jetty")
    rng = np.random.default_rng(2)
    wide, deck = 2.6, 1.15
    rise = lambda z: np.interp(z, (-0.5, 0.2, 2.8, 3.3), (0.0, 0.17, 1.10, deck))
    deck_planks(m, 3.3, 20.0, deck, wide, rng, gone=(), fresh=(17, 47))
    deck_planks(m, -0.35, 3.3, rise, wide - 0.1, rng)
    bents = [3.1, 6.1, 9.0, 11.9, 14.8, 17.5, 19.75]
    tall = {(0, -1): 2.02, (0, 1): 1.96, (2, -1): 1.95, (4, -1): 2.02, (6, -1): 2.16, (6, 1): 2.05, (3, 1): 1.72}
    tops = jetty_frame(m, bents, wide, deck, rng, tall)
    for s in (-1, 0, 1):
        m.add(beam((s * 1.0, -0.12, -0.42), (s * 1.0, deck - 0.17, 3.2), 0.13, 0.17, 0.016, rng=rng), "wood", OLD_WOOD * 0.9)
    for s in (-1, 1):   # stones that hold the foot of the ramp
        for k in range(4):
            q = rubble((0.26 - k * 0.03, 0.2, 0.24), 20 + k + 9 * s, 2).move(s * (1.38 + 0.12 * (k % 2)), 0.0, -0.45 + k * 0.42)
            masonry(m, q, mossy(C.stone, 0.4, k))
    # a rope rail on the west side, hung from post to post, and a loop to the last one
    posts = [tops[(i, -1)] for i in (0, 2, 4, 6)]
    for a, b in zip(posts[:-1], posts[1:]):
        m.add(rope(hang(a - V(0, 0.16, 0), b - V(0, 0.16, 0), 0.20 + rng.uniform(0, 0.08), 14), 0.021, 6), "rope", OLD_ROPE)
    for q in posts + [tops[(0, 1)], tops[(3, 1)], tops[(6, 1)]]:
        m.add(lash(q - V(0, 0.17, 0), (0, 1, 0), 0.153, int(rng.integers(2, 5)), 0.0185, 12), "rope", OLD_ROPE * rng.uniform(0.85, 1.05))
    P = curve([tops[(6, 1)] - V(0, 0.20, 0.0), tops[(6, 1)] + V(0.32, -0.75, -0.25), tops[(6, 1)] + V(0.42, -1.75, -0.5), tops[(6, 1)] + V(0.35, -3.2, -0.9)], 6)
    m.add(rope(P, 0.02, 6), "rope", OLD_ROPE * 0.8)
    post_with_lantern(m, (-1.08, deck, 17.55), 2.45, (1, 0, 0.12), 0.75, rng, energy=1.2, reach=10.0)
    bench_at(m, (0.98, deck, 15.9), np.pi / 2, 1.55, rng)
    ladder(m, wide / 2 + 0.17, 13.4, deck + 0.42, -1.5, rng)
    m.add(coil(0.21, 4, 0.021, 2, 3).move(0.92, deck, 18.75), "rope", OLD_ROPE)
    crate_at(m, (0.93, deck, 9.55), 0.13, 0.55, rng)
    basket_at(m, (0.95, deck, 10.22), 0.21, 0.27)
    # two net floats and a scrap of net hung from the post in the middle
    for k, (x, y, z) in enumerate(((1.42, 0.62, 11.75), (1.50, 0.50, 11.98))):
        m.add(worn(sphere(0.115, 14, 9), 0.006, 6, k).move(x, y, z), "glass", hexcol(0x6FA08A), wear=0.55)
        a = np.arange(14) / 14 * TAU
        for t in (0.0, np.pi / 2):
            m.add(tube(np.stack([np.cos(a) * 0.122, np.sin(a) * 0.122, 0 * a], 1), 0.007, 4, closed=True).rot_y(t).move(x, y, z), "rope", C.tarred)
        m.add(rope(hang((x, y + 0.12, z), tops[(3, 1)] - V(-0.12, 0.17, 0), 0.02, 4), 0.008, 5), "rope", C.tarred)
    for z in (7.4, 12.9):   # old rope fenders where boats lie
        m.add(lathe([(0, -0.20), (0.06, -0.19), (0.085, -0.08), (0.085, 0.08), (0.055, 0.18), (0, 0.20)], 10, 2).move(-wide / 2 - 0.16, 0.68, z), "rope", OLD_ROPE * 0.6)
        m.add(rod((-wide / 2 - 0.15, 0.86, z), (-wide / 2 - 0.02, deck + 0.01, z), 0.011, 5), "rope", OLD_ROPE * 0.7)
    # what one walks on is smooth
    m.solid_box((0, deck - 0.2, (3.2 + 20.0) / 2), (wide + 0.06, 0.4, 16.8))
    ramp(m, (0, -0.02, -0.5), (0, deck, 3.25), wide - 0.05, 0.3)
    for (i, s) in tall:
        q = tops[(i, s)]
        m.solid_cylinder((q[0], deck - 0.2, q[2]), 0.15, q[1] - deck + 0.2)
    for z in bents[1:]:
        for s in (-1, 1):
            m.solid_cylinder((s * 1.27, -5, z), 0.15, 5.8)
    m.solid_cylinder((-1.08, deck, 17.55), 0.08, 2.4)
    m.mark("end", (0, deck, 19.0))
    m.mark("bench", (0.98, deck + 0.48, 15.9), np.pi / 2)
    m.mark("boat", (-2.6, 0, 8.6))
    m.save(rays=48, far=1.6, floor=None)


def pier_small():
    """6 m from the shore to +z, deck 0.8 m above the water"""
    m = Model("pier_small")
    rng = np.random.default_rng(33)
    wide, deck = 1.5, 0.8
    rise = lambda z: np.interp(z, (-0.3, 1.7), (0.05, deck))
    deck_planks(m, 1.7, 6.0, deck, wide, rng)
    deck_planks(m, -0.3, 1.7, rise, wide, rng)
    tall = {(2, -1): 1.55, (2, 1): 1.42, (0, -1): 1.35}
    tops = jetty_frame(m, [1.8, 3.7, 5.75], wide, deck, rng, tall, -4.0)
    for s in (-1, 1):
        m.add(beam((s * 0.55, -0.16, -0.3), (s * 0.55, deck - 0.17, 1.9), 0.11, 0.15, rng=rng), "wood", OLD_WOOD * 0.9)
    for q in tops[(2, -1)], tops[(2, 1)]:
        m.add(lash(q - V(0, 0.15, 0), (0, 1, 0), 0.152, 3, 0.017, 12), "rope", OLD_ROPE)
    m.add(rope(hang(tops[(0, -1)] - V(0, 0.13, 0), tops[(2, -1)] - V(0, 0.15, 0), 0.2, 12), 0.018, 6), "rope", OLD_ROPE)
    m.add(coil(0.17, 3, 0.019, 2, 5).move(0.45, deck, 5.2), "rope", OLD_ROPE)
    m.solid_box((0, deck - 0.2, 3.85), (wide + 0.05, 0.4, 4.3))
    ramp(m, (0, -0.06, -0.55), (0, deck, 1.75), wide, 0.3)
    for (i, s) in tall:
        q = tops[(i, s)]
        m.solid_cylinder((q[0], -3, q[2]), 0.15, q[1] + 3)
    m.mark("end", (0, deck, 5.4))
    m.save(far=1.2, floor=None)


def jetty_giant():
    """for the sky: few big shapes, a clear outline. 20 m along z, deck 1.15 m above the water"""
    m = Model("jetty_giant")
    rng = np.random.default_rng(5)
    deck, wide = 1.15, 2.6
    z = 0.0
    while z < 20:
        w = min(rng.uniform(0.42, 0.62), 20 - z)
        q = beam((-wide / 2 - rng.uniform(0, 0.14), deck - 0.04 + rng.uniform(-0.02, 0.02), z + w / 2), (wide / 2 + rng.uniform(0, 0.14), deck - 0.04 + rng.uniform(-0.02, 0.02), z + w / 2), w - 0.04, 0.09, 0.015, rng=rng)
        m.add(q, "wood", GREY_WOOD * rng.uniform(0.75, 1.1))
        z += w
    tall = {(1, -1): 2.2, (3, 1): 1.95, (4, -1): 2.35, (5, 1): 2.5, (5, -1): 2.05}
    tops = {}
    for i, z in enumerate((0.6, 4.4, 8.3, 12.2, 16.0, 19.5)):
        for s in (-1, 1):
            h = tall.get((i, s), deck - 0.1)
            x = s * (wide / 2 + (0.12 if (i, s) in tall else -0.08))
            r = 0.17 + rng.uniform(-0.02, 0.03)
            P = np.array([(x + rng.uniform(-0.1, 0.1), -5, z + rng.uniform(-0.1, 0.1)), (x, 0, z), (x + rng.uniform(-0.03, 0.03), h, z)])
            p = tube(P, [r * 1.15, r, r * 0.92], 9)
            m.add(p, "wood", OLD_WOOD)
            m.add(lathe([(r * 0.92, 0), (r * 0.6, 0.07), (0, 0.10)], 9).at(P[-1]), "wood", OLD_WOOD)
            tops[(i, s)] = P[-1]
        m.add(beam((-wide / 2 - 0.42, deck - 0.36, z), (wide / 2 + 0.42, deck - 0.36, z), 0.22, 0.24, 0.03, rng=rng), "wood", OLD_WOOD * 0.9)
        for s in (-1, 1):
            m.add(beam((s * wide / 2, deck - 0.5, z + s * 0.2), (-s * wide / 2, -1.7, z + s * 0.2), 0.10, 0.18, 0.02, up=(0, 0, 1), rng=rng), "wood", OLD_WOOD * 0.85)
    for s in (-1, 1):
        m.add(beam((s * 1.0, deck - 0.18, -0.2), (s * 1.0, deck - 0.18, 20.1), 0.16, 0.22, 0.02, rng=rng), "wood", OLD_WOOD * 0.95)
    for a, b, sag in ((tops[(1, -1)], tops[(4, -1)], 0.62), (tops[(4, -1)], tops[(5, -1)], 0.28), (tops[(3, 1)], tops[(5, 1)], 0.45)):
        P = hang(a - V(0, 0.22, 0), b - V(0, 0.22, 0), sag, 90)
        m.add(laid_rope(P, 0.042), "rope", OLD_ROPE)
    for q in (tops[(1, -1)], tops[(4, -1)], tops[(5, -1)], tops[(5, 1)], tops[(3, 1)]):
        m.add(lash(q - V(0, 0.22, 0), (0, 1, 0), 0.19, 4, 0.036, 12), "rope", OLD_ROPE)
    P = curve([tops[(5, 1)] - V(0, 0.25, 0), tops[(5, 1)] + V(0.5, -1.3, 0.35), tops[(5, 1)] + V(0.8, -3.0, 0.7), tops[(5, 1)] + V(0.8, -5.5, 1.0)], 30)
    m.add(laid_rope(P, 0.042), "rope", OLD_ROPE)
    m.save(far=1.5, floor=None)


# ---------------------------------------------------------------- boats


class Hull:
    """the lines of a wooden boat. t runs from the stern (0, at +z) to the bow (1, at -z), v from the keel to the rail"""

    def __init__(self, length, half, keel, sheer, section, rake=0.0):
        self.L, self.half, self.keel, self.sheer, self.sec, self.rake = length, half, keel, sheer, np.asarray(section, float), rake

    def at(self, t, v, side=1.0, inset=0.0):
        t = np.asarray(t, float)
        k = np.linspace(0, 1, len(self.sec))
        w, h = np.interp(v, k, self.sec[:, 0]), np.interp(v, k, self.sec[:, 1])
        lo, hi = self.keel(t), self.sheer(t)
        y = lo + (hi - lo) * h
        z = self.L * (0.5 - t) - self.rake * (y - lo) * ease(0.7, 1.0, t)
        return np.stack(np.broadcast_arrays(side * np.maximum(self.half(t) * w - inset, 0.0), y + inset * (1 - h), z), -1)

    def skin(self, m, strakes, thick, color, rng, n=16, t0=0.0, t1=1.0, lap=0.010, gaps=None, solid=False, place=lambda p: p, inner=None):
        """plank after plank, each lapped over the one below. gaps(j, side) -> list of (from, to) that are still there"""
        for side in (-1, 1):
            for j in range(strakes):
                a, b = j / strakes, (j + 1) / strakes
                for f, g in (gaps(j, side) if gaps else [(t0, t1)]):
                    t = np.linspace(f, g, max(2, int(n * (g - f) + 1.5)))
                    A, B = self.at(t, a, side), self.at(t, b, side)
                    d = norm(B - A)
                    o = norm(np.stack([d[:, 1] * side, -np.abs(d[:, 0]), 0 * t], 1))
                    q = slab(A + o * lap, B + d * 0.012, thick, (side * 0.8, -0.6, 0), rng)
                    m.add(place(q), "wood", color(j, side) * rng.uniform(0.88, 1.1), solid=solid)

    def frame(self, t, w, h, inset, v1=1.0, v0=0.0, both=True, n=7):
        """a rib across the boat"""
        v = np.linspace(v0, v1, n)
        R = np.array([self.at(t, k, 1, inset) for k in v])
        if not both:
            return timber(R, w, h, min(w, h) * 0.18, up=(0, 0, 1))
        L = R * [-1, 1, 1]
        return timber(np.vstack([L[::-1], R[1:]]), w, h, min(w, h) * 0.18, up=(0, 0, 1))


def skiff_hull():
    return Hull(4.6, lambda t: 0.70 * np.clip(np.sin(np.pi * (0.24 + 0.62 * t)), 0, 1) ** 0.8 * (1 - 0.30 * ease(0.72, 1.0, t)),
                lambda t: -0.17 + 0.34 * ease(0.62, 1.08, t) + 0.10 * ease(0.22, -0.06, t), lambda t: 0.33 + 0.40 * ease(0.45, 1.05, t) + 0.12 * ease(0.35, -0.05, t),
                [(0.0, 0.0), (0.66, 0.02), (0.82, 0.26), (0.93, 0.62), (1.0, 1.0)], 0.35)


def skiff_body(m, H, rng, paint=True, gaps=None, place=lambda p: p, worn_out=1.0):
    outside = lambda j, side: tone(FADED_BLUE, 0.9) if paint and j == 3 else OLD_WOOD * 1.12 * worn_out
    H.skin(m, 4, 0.022, outside, rng, 18, gaps=gaps, place=place)
    for s in (-1, 1):
        R = H.at(np.linspace(-0.01, 1.015, 17), 1.0, s, 0.005)
        m.add(place(timber(R + V(0, 0.018, 0), 0.062, 0.042, 0.012, rng=rng)), "wood", OLD_WOOD * 0.82 * worn_out)
    m.add(place(beam(H.at(0.02, 0) - V(0, 0.012, 0), H.at(0.62, 0) - V(0, 0.012, 0), 0.075, 0.05, rng=rng)), "wood", OLD_WOOD * 0.75 * worn_out)
    for t, thick in ((0.004, 0.035), (0.992, 0.045)):   # both ends are closed by a board
        q = H.at(t, np.linspace(0, 1, 5))
        w, y = q[:, 0], q[:, 1]
        pts = [(-w[k], y[k]) for k in range(4, 0, -1)] + [(w[k], y[k]) for k in range(1, 5)]
        b = extrude(pts, thick, bevel=0.006)
        b.uv = b.pos[:, :2] + rng.uniform(0, 9, 2)
        z0 = q[0, 2]
        top = q[-1, 2]
        b.bend(lambda p: p + np.stack([0 * p[:, 0], 0 * p[:, 0], (top - z0) * (p[:, 1] - y[0]) / (y[-1] - y[0])], 1))
        m.add(place(b.move(0, 0, z0 - thick / 2)), "wood", OLD_WOOD * worn_out)
    for t in (0.2, 0.42, 0.64, 0.82):
        m.add(place(H.frame(t, 0.04, 0.05, 0.045, 0.94)), "wood", OLD_WOOD * 0.85 * worn_out)


def skiff_fit(m, H, rng):
    """boards to stand on, two thwarts, a lantern at the bow"""
    for i in range(5):
        x = (i - 2) * 0.152
        m.add(beam((x, -0.075, H.L * (0.5 - 0.10)), (x, -0.075, H.L * (0.5 - (0.70 - 0.03 * abs(i - 2)))), 0.142, 0.022, 0.005, rng=rng), "wood", GREY_WOOD * rng.uniform(0.82, 1.06))
    for t, w in ((0.30, 0.27), (0.60, 0.24)):
        q = H.at(t, 0.80)
        m.add(beam((-q[0] + 0.02, q[1], q[2]), (q[0] - 0.02, q[1], q[2]), w, 0.036, 0.008, rng=rng), "wood", GREY_WOOD * 1.02)
    for a, b in ((0.0, 0.13), (0.87, 1.0)):   # little decks fore and aft
        A, B = H.at(a, 0.93), H.at(b, 0.93)
        n = 3
        for i in range(n):
            t = a + (b - a) * (i + 0.5) / n
            q = H.at(t, 0.93)
            m.add(beam((-q[0] + 0.01, q[1], q[2]), (q[0] - 0.01, q[1], q[2]), H.L * (b - a) / n - 0.008, 0.026, 0.006, rng=rng), "wood", GREY_WOOD * rng.uniform(0.85, 1.05))


def stern_oar(m, H, rng, side=0.12, up=0.0):
    """one long oar over the stern, resting on its pin"""
    pin = H.at(0.0, 1.0)
    pin = V(side, pin[1] + 0.05, pin[2] - 0.05)
    d = norm(V(0.05, -0.34 + up, 1.0))
    a, b = pin - d * 1.55, pin + d * 0.62
    m.add(tube([a, pin - d * 0.8, pin, b], [0.021, 0.027, 0.030, 0.028], 8), "wood", hexcol(0x9A8059))
    blade = beam(b - d * 0.35, b + d * 1.15, 0.15, 0.030, 0.012, rng=rng, taper=1.15, div=2)
    m.add(blade, "wood", hexcol(0x8E7551))
    m.add(lash(b - d * 0.2, d, 0.035, 3, 0.008, 8), "rope", OLD_ROPE)
    m.add(rod((side, pin[1] - 0.09, pin[2]), (side, pin[1] + 0.03, pin[2]), 0.02, 7), "wood", DARK_WOOD)
    m.add(rope(hang(a + d * 0.06, (0.05, -0.05, a[2] + 0.25), 0.05, 5), 0.008, 5), "rope", OLD_ROPE)


def skiff():
    m = Model("skiff")
    rng = np.random.default_rng(41)
    H = skiff_hull()
    skiff_body(m, H, rng)
    skiff_fit(m, H, rng)
    stern_oar(m, H, rng)
    bow = H.at(0.90, 1.0)
    foot = V(0.0, bow[1] - 0.05, bow[2])
    P = curve([foot, foot + V(0.02, 0.45, -0.02), foot + V(0.03, 0.85, -0.10), foot + V(0.0, 1.02, -0.34)], 5)
    m.add(tube(P, lambda t: 0.021 - 0.009 * t, 7), "wood", hexcol(0x8F8055))
    lantern(m, P[-1] + V(0, -0.005, 0), 0.105, 0.24, ribs=6, seg=14, string=0.06, energy=0.8, reach=7.0)
    m.mark("lantern", P[-1] - V(0, 0.2, 0))
    m.add(coil(0.12, 3, 0.012, 2, 8).move(0.0, H.at(0.95, 0.93)[1] + 0.012, H.at(0.95, 0.93)[2]), "rope", OLD_ROPE)
    m.mark("seat", (0, H.at(0.30, 0.80)[1] + 0.018, H.at(0.30, 0.80)[2]))
    m.mark("stand", (0, -0.06, H.at(0.18, 0.80)[2]))
    m.solid_hull(np.vstack([H.at(np.array([0, 0.25, 0.5, 0.75, 1.0]), v, s) for v in (0.05, 0.3, 0.75) for s in (-1, 1)]))
    m.save(far=0.7, floor=None)


def skiff_old():
    """turned over on the beach, one plank gone"""
    m = Model("skiff_old")
    rng = np.random.default_rng(43)
    H = skiff_hull()
    def place(p):
        return p.rot_z(np.pi + 0.10).rot_y(0.0).move(0.0, 0.50, 0)
    def gaps(j, side):
        return {(1, 1): [(0, 0.34), (0.58, 1.0)], (2, 1): [(0, 0.66), (0.71, 1.0)], (0, -1): [(0, 0.80), (0.83, 1.0)]}.get((j, side), [(0.0, 1.0)])
    skiff_body(m, H, rng, True, gaps, place, 1.05)
    for i in range(3):
        q = rubble((0.2, 0.16, 0.18), 70 + i, 1).move(*((0.62, 0.02, 1.2), (-0.66, 0.0, 0.9), (0.55, 0.0, -1.5))[i])
        masonry(m, q, mossy(C.stone, 0.3, i))
    m.add(beam((-0.9, 0.02, 1.9), (-0.72, 0.06, -0.6), 0.14, 0.03, 0.01, rng=rng), "wood", hexcol(0x8E7551))
    P = np.vstack([H.at(np.array([0.0, 0.25, 0.5, 0.75, 1.0]), v, s) for v in (0.0, 0.3, 1.0) for s in (-1, 1)])
    m.solid_hull(place(Part(P, P)).pos)
    m.save(far=0.8)


def sampan():
    """7 m, a mat roof on bamboo hoops, moored to a pole; y 0 is the water"""
    m = Model("sampan")
    rng = np.random.default_rng(47)
    H = Hull(7.0, lambda t: 0.98 * np.clip(np.sin(np.pi * (0.22 + 0.60 * t)), 0, 1) ** 0.75, lambda t: -0.24 + 0.52 * ease(0.60, 1.08, t) + 0.30 * ease(0.26, -0.08, t),
             lambda t: 0.40 + 0.46 * ease(0.5, 1.05, t) + 0.34 * ease(0.32, -0.05, t), [(0.0, 0.0), (0.70, 0.02), (0.84, 0.26), (0.94, 0.62), (1.0, 1.0)], 0.5)
    skiff_body(m, H, rng, False)
    for k in range(10):   # decks fore and aft
        for a, b in ((0.0, 0.26), (0.70, 1.0)):
            t = a + (b - a) * (k + 0.5) / 10
            q = H.at(t, 0.88)
            m.add(beam((-q[0] + 0.015, q[1], q[2]), (q[0] - 0.015, q[1], q[2]), 7 * (b - a) / 10 - 0.008, 0.03, 0.006, rng=rng), "wood", GREY_WOOD * rng.uniform(0.82, 1.08))
    for i in range(7):
        x = (i - 3) * 0.19
        m.add(beam((x, -0.12, 1.7), (x, -0.12, -1.4), 0.18, 0.025, 0.005, rng=rng), "wood", GREY_WOOD * 0.85)
    mat, dark = hexcol(0x9A8762), hexcol(0x6A5A40)
    for k, (z0, z1, lift) in enumerate(((1.85, 0.25, 0.0), (0.55, -1.25, 0.045))):   # two mats, one slid under the other
        def roof(u, v, z0=z0, z1=z1, lift=lift):
            a = np.pi * v
            z = z0 + (z1 - z0) * u
            w = 0.93 + lift
            wave = 0.006 * np.sin(u * 60)
            return np.cos(a) * (w + wave), 0.36 + (np.sin(a) ** 0.8) * (1.02 + lift + wave), z
        p = patch(24, 18, roof, thick=0.03)
        q = p.pos
        weave = 0.5 + 0.5 * np.sign(np.sin(q[:, 2] * 38) * np.sin(np.arctan2(q[:, 1] - 0.36, q[:, 0]) * 26))
        m.add(p, "cloth", blend(np.tile(mat, (p.count, 1)) * (0.85 + 0.2 * cloud(q, 3, k))[:, None], dark, weave * 0.35))
        for z in np.linspace(z0 - 0.03, z1 + 0.03, 4):
            a = np.linspace(-0.04, np.pi + 0.04, 17)
            m.add(tube(np.stack([np.cos(a) * (0.955 + lift), 0.36 + np.abs(np.sin(a)) ** 0.8 * (1.045 + lift), 0 * a + z], 1), 0.018, 5), "wood", hexcol(0xA08D58))
    for x in (-0.55, 0.0, 0.55):
        y = 0.36 + (1 - (x / 0.96) ** 2) ** 0.4 * 1.10
        m.add(rod((x, y, 1.95), (x, y + 0.02, -1.35), 0.016, 6), "wood", hexcol(0xA08D58))
    stern_oar(m, H, rng, 0.2, 0.02)
    m.add(rod((0.62, 0.98, 2.4), (0.75, 1.62, -2.6), 0.024, 7, 0.018), "wood", hexcol(0x9C8C5A))
    lantern(m, (0.0, 1.36, -1.36), 0.12, 0.27, ribs=6, seg=14, string=0.07, energy=0.7, reach=6.5)
    basket_at(m, (0.28, H.at(0.82, 0.88)[1] + 0.01, -2.2), 0.17, 0.2)
    pole = V(-1.15, 0, -3.0)
    m.add(tube([pole + V(0.1, -4.0, 0), pole + V(0, 0.4, 0), pole + V(-0.09, 2.3, 0.03)], [0.055, 0.05, 0.042], 8), "wood", OLD_WOOD)
    q = H.at(0.93, 1.0, -1)
    m.add(rope(hang(q + V(0, 0.03, 0), pole + V(0, 0.7, 0), 0.10, 7), 0.013, 5), "rope", OLD_ROPE)
    m.add(lash(pole + V(0, 0.7, 0), (0, 1, 0), 0.055, 3, 0.012, 9), "rope", OLD_ROPE)
    m.solid_hull(np.vstack([H.at(np.array([0, 0.25, 0.5, 0.75, 1.0]), v, s) for v in (0.05, 0.3, 0.88) for s in (-1, 1)]))
    m.solid_box((0, 0.9, 0.3), (1.8, 1.0, 3.1))
    m.mark("seat", (0, H.at(0.15, 0.88)[1] + 0.02, 2.4))
    m.save(far=0.9, floor=None)


# ---------------------------------------------------------------- the red bridge


SPAN, RISE = 24.0, 5.0
_x = np.linspace(0, SPAN, 481)
_e = np.minimum(_x, SPAN - _x)
_s = np.sign(SPAN / 2 - _x) * np.where(_e < 1.8, ease(0, 1.8, _e), 1 - np.clip((_e - 1.8) / (SPAN / 2 - 1.8), 0, 1) ** 1.8)
_y = np.concatenate([[0], np.cumsum((_s[1:] + _s[:-1]) / 2)])
_y *= RISE / _y.max()


def bridge_y(x):
    return np.interp(x, _x, _y)


def lacquer(seed):
    """vermilion that has stood in salt wind: thin and brown on edges and tops, deep where it is sheltered"""
    def paint(part, k=1.0):
        n = 0.6 * cloud(part.pos, 1.3, seed) + 0.5 * cloud(part.pos * [1, 0.5, 1], 6.0, seed + 1)
        up = np.clip(part.nrm[:, 1], 0, 1)
        c = blend(FADED_RED * 0.95, FADED_RED * [0.72, 0.62, 0.66], ease(-0.5, 0.6, n))
        return blend(c, BARE, ease(0.30, 0.75, n + up * 0.22) * 0.75) * k
    return paint


def bridge_red():
    """from the origin 24 m towards +x, 5 m high in the middle, 2 m between the rails; the sea bed may be 9 m below"""
    m = Model("bridge_red")
    rng = np.random.default_rng(51)
    red = lacquer(3)
    def add(p, k=1.0, wear=0.75):
        m.add(p, "paint", red(p, k), wear=wear)
    # deck: planks across, each with a tread to stop one's feet
    n = 104
    X = np.linspace(-0.15, SPAN + 0.15, n + 1)
    for i in range(n):
        a, b = X[i], X[i + 1]
        x = (a + b) / 2
        d = norm(V(b - a, bridge_y(b) - bridge_y(a), 0))
        l = 1.10 + rng.uniform(0, 0.03)
        up = V(-d[1], d[0], 0)
        c = V(x, bridge_y(x) - 0.03, 0) + up * rng.uniform(-0.004, 0.004)
        q = timber(np.array([c - V(0, 0, l), c + V(0, 0, l)]), 24.6 / n / d[0] - rng.uniform(0.012, 0.022), 0.055, 0.009, up=up, rng=rng)
        m.add(q, "wood", blend(np.tile(hexcol(0x8A6A52), (q.count, 1)), FADED_RED * 0.8, np.full(q.count, 0.18 + 0.35 * (abs(cloud([[x, 0, 0]], 0.5, 8)[0])))) * rng.uniform(0.8, 1.12))
    P = np.linspace(-0.2, SPAN + 0.2, 49)
    line = lambda z, up: np.stack([P, bridge_y(P) + up, 0 * P + z], 1)
    for s in (-1, 1):
        add(timber(line(s * 0.98, -0.24), 0.17, 0.36, 0.022, rng=rng), 0.92)          # the two great curved beams
        add(timber(line(s * 1.09, -0.03), 0.07, 0.12, 0.015, rng=rng), 1.05)          # a lip along the deck
        add(timber(line(s * 1.05, 0.98), 0.095, 0.075, 0.018, rng=rng), 1.08)         # hand rail
        add(timber(line(s * 1.05, 0.56), 0.045, 0.07, 0.010, rng=rng), 0.98)
        add(timber(line(s * 1.05, 0.22), 0.045, 0.06, 0.010, rng=rng), 0.95)
    m.add(timber(line(0, -0.17), 0.12, 0.22, 0.02, rng=rng), "wood", DARK_WOOD)
    posts = np.linspace(0, SPAN, 13)
    cap = lathe([(0.058, 0), (0.070, 0.012), (0.066, 0.035), (0.048, 0.05), (0.050, 0.062), (0.076, 0.095), (0.082, 0.13), (0.066, 0.17), (0.030, 0.195), (0.012, 0.222), (0, 0.225)], 12, 0.8)
    for i, x in enumerate(posts):
        big = i in (0, 12)
        for s in (-1, 1):
            y = bridge_y(x)
            h = 1.30 if big else 1.10
            w = 0.155 if big else 0.115
            add(beam((x, y - 0.38, s * 1.05), (x, y + h, s * 1.05), w, w, 0.016, up=(1, 0, 0), rng=rng), 1.0)
            k = 1.35 if big else 1.0
            m.add(cap.clone().scale(k).move(x, y + h, s * 1.05), "metal", lambda q: blend(np.tile(C.verdigris, (len(q), 1)), hexcol(0x5B5338), ease(-0.2, 0.5, cloud(q, 9, 2))), wear=0.75)
            m.add(box(w + 0.02, 0.035, w + 0.02, r=0.006).move(x, y + h - 0.05, s * 1.05), "metal", C.verdigris * 0.8, wear=0.8)
            if 0 < i < 12 and i % 2:   # a small bracket under every second post
                add(beam((x, y - 0.52, s * 0.95), (x, y - 0.30, s * 1.16), 0.07, 0.07, 0.012, up=(1, 0, 0), rng=rng), 0.9)
    for a, b in zip(posts[:-1], posts[1:]):
        x = (a + b) / 2
        for s in (-1, 1):
            add(beam((x, bridge_y(x) - 0.02, s * 1.05), (x, bridge_y(x) + 0.96, s * 1.05), 0.05, 0.05, 0.010, up=(1, 0, 0), rng=rng), 0.97)
    # cross pieces under the deck
    for x in np.linspace(1.5, SPAN - 1.5, 8):
        add(beam((x, bridge_y(x) - 0.33, -0.98), (x, bridge_y(x) - 0.33, 0.98), 0.11, 0.13, 0.015, rng=rng), 0.85)
    # two trestles standing in the sea
    for x in (7.3, SPAN - 7.3):
        y = bridge_y(x) - 0.42
        for s in (-1, 1):
            foot, head = V(x, -10.0, s * 1.75), V(x, y - 0.05, s * 0.92)
            T = np.linspace(0, 1, 9)[:, None]
            p = tube(foot + (head - foot) * T, 0.155, 12)
            m.add(p, "paint", blend(red(p), hexcol(0x4C4438), ease(-0.9, -2.6, p.pos[:, 1] + 0.3 * cloud(p.pos, 2, 6))), wear=0.8)
            m.add(lathe([(0.185, -0.10), (0.185, 0.10)], 12).move(*(foot + (head - foot) * 0.93)), "metal", C.verdigris * 0.8, wear=0.8)
        add(beam((x, y, -1.45), (x, y, 1.45), 0.22, 0.24, 0.03, rng=rng), 0.95)
        for t in (0.72, 0.86):
            q = -10 + (y + 10) * t
            w = 1.75 + (0.92 - 1.75) * t
            add(beam((x, q, -w - 0.30), (x, q, w + 0.30), 0.10, 0.20, 0.02, rng=rng), 0.92)
        lo, hi = -10 + (y + 10) * 0.72, -10 + (y + 10) * 0.86
        for s in (-1, 1):
            add(beam((x + s * 0.09, lo, s * 1.14), (x + s * 0.09, hi, -s * 1.03), 0.05, 0.11, 0.012, up=(1, 0, 0), rng=rng), 0.88)
        for s in (-1, 1):   # knees that carry the beams
            for z in (-0.95, 0.95):
                add(beam((x, y - 1.15, z * 1.10), (x + s * 1.35, bridge_y(x + s * 1.35) - 0.42, z), 0.10, 0.12, 0.018, up=(0, 0, 1), rng=rng), 0.9)
    # footings on both banks
    for x, s in ((0, -1), (SPAN, 1)):
        for k in range(3):
            q = block(0.75, 0.42, 0.84, 0.05, 0.03, 2.0, 70 + k + s).move(x - s * 0.12, -0.31, (k - 1) * 0.86)
            masonry(m, q, mossy(C.stone, 0.45, k), rng.uniform(0.85, 1.1))
    # smooth to walk on, rails one cannot fall through
    K = np.linspace(-0.6, SPAN + 0.6, 57)
    for a, b in zip(K[:-1], K[1:]):
        ya, yb = bridge_y(a), bridge_y(b)
        m.solid_hull([(x, y - d, z) for x, y in ((a, ya), (b, yb)) for d in (0.0, 0.4) for z in (-1.12, 1.12)])
    K = np.linspace(-0.05, SPAN + 0.05, 25)
    for a, b in zip(K[:-1], K[1:]):
        for s in (-1, 1):
            m.solid_hull([(x, bridge_y(x) + d, s * w) for x in (a, b) for d in (0.0, 1.02) for w in (0.99, 1.13)])
    for x in (7.3, SPAN - 7.3):
        for s in (-1, 1):
            m.solid_box((x, -3.0, s * 1.35), (0.4, 11, 0.5))
    m.mark("a", (0, 0, 0), np.pi / 2)
    m.mark("b", (SPAN, 0, 0), -np.pi / 2)
    m.mark("top", (SPAN / 2, RISE, 0))
    m.save(rays=48, far=1.8, floor=None)


# ---------------------------------------------------------------- rock and bone


def limb(P, points, radii, flat=(1, 1, 1)):
    """distance to a bent rod whose thickness changes along it"""
    f = np.asarray(flat, float)
    Q, K = P * f, np.asarray(points, float) * f
    best = np.full(len(P), 1e9)
    for a, b, r0, r1 in zip(K[:-1], K[1:], radii[:-1], radii[1:]):
        d = b - a
        t = np.clip((Q - a) @ d / (d @ d), 0, 1)
        best = np.minimum(best, np.linalg.norm(Q - a - d * t[:, None], axis=1) - (r0 + (r1 - r0) * t))
    return best


def soft(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def _hash(*k):
    s = sum(np.asarray(v, float) * w for v, w in zip(k, (127.1, 311.7, 74.7)))
    return (np.sin(s) * 43758.5453) % 1.0


def stone_skin(P, layer=2.3, joint=5.5, seed=0, dip=(0.07, 0.04), amount=1.0):
    """how far a cliff face steps in or out: beds of different hardness, upright joints, then weather"""
    x, y, z = P.T
    big = cloud(P, 0.09, seed)
    lay = (y + dip[0] * x + dip[1] * z) / layer + 0.55 * big
    k = np.floor(lay)
    f = lay - k
    bed = (_hash(k, seed + 3) - 0.5) * 1.5 * layer * 0.42 + layer * 0.09 * ease(0.55, 1.0, f) - layer * 0.16 * ease(0.16, 0.0, f)
    a = 0.55 + seed
    u, w = (x * np.cos(a) + z * np.sin(a)) / joint + 0.22 * big, (-x * np.sin(a) + z * np.cos(a)) / joint * 1.2 + 0.2 * big
    iu, iw = np.floor(u + 0.31 * _hash(np.floor(k / 2), 7)), np.floor(w + 0.27 * _hash(np.floor(k / 2), 5))
    cell = (_hash(iu, iw, np.floor(k / 2)) - 0.5) * joint * 0.28
    fu, fw = np.abs((u + 0.31 * _hash(np.floor(k / 2), 7)) % 1 - 0.5), np.abs((w + 0.27 * _hash(np.floor(k / 2), 5)) % 1 - 0.5)
    crack = joint * 0.085 * ease(0.43, 0.5, np.maximum(fu, fw))
    return amount * (bed + cell - crack + joint * 0.20 * big + joint * 0.055 * cloud(P, 1.6 / joint, seed + 5, 4))


def arch_rock():
    """y 0 is the water; the opening looks along z. One walks on the crown"""
    m = Model("arch_rock")
    top = 36.0
    spine = [(-21.0, -9, 1.5), (-20.0, 3, 1.0), (-18.6, 13, 0.4), (-12.0, 24.0, -0.4), (-3.0, 30.2, 0.0), (5.0, 30.6, 0.3), (12.5, 26.0, 0.5), (17.0, 16, 0.4), (20.5, 4, -0.8), (21.5, -9, -1.5)]
    radii = [9.6, 8.7, 6.9, 5.6, 5.7, 5.5, 4.7, 4.7, 6.2, 7.8]
    def f(P):
        d = limb(P, spine, radii, (1, 1, 0.92))
        d = soft(d, limb(P, [(-28, -9, 8.0), (-26.5, 1.5, 7.0)], [4.8, 3.0]), 2.5)        # fallen blocks at the feet
        d = soft(d, limb(P, [(26.5, -9, -7), (25.5, 1.8, -6)], [4.8, 2.4]), 2.0)
        d = soft(d, limb(P, [(-27.0, 13.5, -1.5), (-21, 14.5, -0.5)], [1.6, 3.4]), 2.0)     # a shoulder on the thick leg, a brow on the thin one
        d = soft(d, limb(P, [(16, 24.5, 2.0), (21.5, 23.0, 3.0)], [3.4, 1.5]), 1.6)
        d = d - stone_skin(P, 2.5, 5.6, 2, amount=ease(-14, -6, P[:, 1]) * (1 - 0.55 * ease(32, 35, P[:, 1])))
        q = P[:, 0] - 0.8
        r = np.hypot(q * 0.72, P[:, 2]) + 0.55 * cloud(P * [1, 0.4, 1], 0.33, 9)
        table = np.maximum(r - 5.0, np.abs(P[:, 1] - 33.9) - 2.1)
        d = soft(d, table, 2.2)
        lid = P[:, 1] - top - 0.05 * cloud(P * [1, 0, 1], 0.7, 4) - 2.0 * ease(5.4, 9.0, r)
        return np.maximum(d, lid)
    p = surface(f, (-36, -8.6, -14), (36, 41, 14), 0.52)
    m.add(p, "rock", np.ones(3))
    m.solid_mesh()
    m.mark("crown", (0.8, top, 0))
    m.save(rays=40, far=6.0, floor=None)


def stack_steps():
    """ledges cut into rock, climbing towards -z: foot at z 0, y 0, head 4 m up at z -6"""
    m = Model("stack_steps")
    rng = np.random.default_rng(61)
    n = 12
    edges = [(-(i) * 0.5 + rng.uniform(-0.05, 0.05), (i + 1) * 4 / n + rng.uniform(-0.025, 0.025), rng.uniform(-0.12, 0.12), rng.uniform(0.80, 1.05)) for i in range(n)]
    def f(P):
        x, y, z = P.T
        slope = -z * 4 / 6
        side = np.abs(x + 0.18 * np.sin(z * 1.1)) - 1.55 - 0.25 * cloud(P, 0.7, 4)
        d = np.maximum(np.maximum(side, (y - slope - 0.30 * ease(0.8, 1.35, np.abs(x)) - 0.05) * 0.83), np.maximum(z - 0.4, -6.9 - z)) - 0.10 * cloud(P, 1.5, 2) - stone_skin(P, 0.9, 1.4, 1, amount=0.18)
        for z0, h, c, w in edges:
            step = np.maximum(np.maximum(np.abs(x - c) - w, y - h), np.maximum(z - z0 - 0.02, z0 - 0.62 - z)) - 0.02 * cloud(P, 2.5, 7)
            d = soft(d, step, 0.04)
            d = np.maximum(d, -np.maximum(np.maximum(np.abs(x - c) - w, h + 0.012 * cloud(P, 3.0, 8) - y), np.maximum(z - z0, z0 - 0.5 - z)))
        return d
    p = surface(f, (-2.2, -0.7, -7.2), (2.2, 5.2, 0.9), 0.095)
    keep = p.pos[p.idx].mean(1)
    p.idx = p.idx[(keep[:, 1] > -keep[:, 2] * 4 / 6 - 1.1)]
    used, back = np.unique(p.idx, return_inverse=True)
    p = Part(p.pos[used], p.nrm[used], p.uv[used], back.reshape(-1, 3))
    m.add(p, "rock", np.ones(3))
    ramp(m, (0, 0.0, 0.42), (0, 4.0, -5.55), 1.7, 0.6)
    m.solid_box((0, 3.8, -6.1), (1.9, 0.4, 1.2))
    m.save(far=0.9, floor=None)


def bone_paint(seed):
    def paint(part):
        n = cloud(part.pos, 1.6, seed)
        c = blend(np.tile(BONE, (part.count, 1)), hexcol(0x8F8A72), ease(-0.1, 0.8, n) * 0.6)
        low = ease(0.55, -0.1, part.pos[:, 1] + 0.3 * n)
        return blend(c, hexcol(0x76765A), low * 0.6)
    return paint


def snapped(q, top, seed):
    """the upper end of a bone broken across: a long splinter at one side, teeth along the rim, hollow within"""
    d = q - top
    r = np.hypot(d[:, 0] / 0.72, d[:, 2] / 1.25) / 0.2
    a = np.arctan2(d[:, 2], d[:, 0])
    rim = 0.42 * np.cos(a - 1.2 - seed) + 0.17 * np.sin(a * 3 + seed) + 0.10 * np.sin(a * 5 + 2 * seed)
    q = q.copy()
    q[:, 1] += ease(-1.1, 0.0, d[:, 1]) * np.where(r > 0.4, rim + 0.15, -0.55)      # over a metre, or the side would fold over itself
    return q


def whale_ribs():
    """a nave of bone 13 m long along z, 5 m wide inside"""
    m = Model("whale_ribs")
    rng = np.random.default_rng(63)
    paint = bone_paint(1)
    n = 8
    for i in range(n):
        z = 6.2 - i * 1.78
        h = 5.0 + 2.1 * np.sin(np.pi * (0.18 + 0.64 * i / (n - 1))) ** 1.2
        w = 2.55 + 0.55 * np.sin(np.pi * (i + 0.8) / n)
        for s in (-1, 1):
            stump = (i, s) in ((2, 1), (6, -1))
            pts = [(0.86, -0.7, 0.0), (1.02, 0.4, 0.02), (1.16, 0.32 * h, -0.05), (1.10, 0.62 * h, -0.20), (0.78, 0.87 * h, -0.42), (0.34, 1.0 * h, -0.62)]
            P = curve([(s * w * x, y, z + q + rng.uniform(-0.05, 0.05)) for x, y, q in pts], 5)
            if stump:
                P = P[:13]
            P[:, 0] += rng.uniform(-0.08, 0.08) * P[:, 1] / 6
            t = np.linspace(0, 1, len(P))
            R = 0.19 + 0.05 * np.sin(np.pi * t * 0.9) - (0.0 if stump else 0.13 * t**2.5)
            if not stump:
                R *= np.sqrt(np.clip(1 - ((t - 0.90) / 0.104).clip(0) ** 2, 0, 1))      # worn round, not sawn off
            p = tube(P, R, 14 if stump else 10, oval=(0.72, 1.25), up=(1, 0, 0.001))
            if stump:
                p.bend(lambda q, top=P[-1], k=i: snapped(q, top, k))
            p.pos += p.nrm * (0.022 * cloud(p.pos, 2.3, i * 3 + (s > 0)))[:, None]
            m.add(p, "plaster", paint(p), solid=True, phase=rng.uniform())
    for i in range(9):   # the spine, sunk in sand
        z = 6.9 - i * 1.6 + rng.uniform(-0.1, 0.1)
        c = V(rng.uniform(-0.1, 0.1), -0.13, z)
        v = lathe([(0, -0.38), (0.40, -0.38), (0.44, -0.33), (0.35, -0.12), (0.35, 0.12), (0.44, 0.33), (0.40, 0.38), (0, 0.38)], 14, 0.8).rot_x(np.pi / 2)
        v.merge(beam((0, 0.2, 0.05), (rng.uniform(-0.1, 0.1), 0.72, 0.30), 0.09, 0.38, 0.03, up=(0, 0, 1)))
        for s in (-1, 1):
            v.merge(beam((s * 0.3, 0.05, 0), (s * 1.0, 0.0, 0.12), 0.30, 0.09, 0.03, taper=0.8))
        worn(v, 0.03, 2.5, i).rot_z(rng.uniform(-0.3, 0.3)).rot_y(rng.uniform(-0.15, 0.15)).at(c)
        m.add(v, "plaster", paint(v), solid=True, phase=i * 0.11)
    m.save(rays=48, far=1.6)


def whale_skull():
    """9 m long, the beak towards -z; one can walk under the jaws' arch at the sides"""
    m = Model("whale_skull")
    def f(P):
        A = np.stack([np.abs(P[:, 0]), P[:, 1], P[:, 2]], 1)
        d = (np.linalg.norm((A - [0, 1.10, 2.7]) / [1.85, 1.05, 1.75], axis=1) - 1) * 1.05
        d = soft(d, (np.linalg.norm((A - [0, 1.95, 2.3]) / [0.95, 0.85, 1.35], axis=1) - 1) * 0.85, 0.4)
        # the back of the head: a leaning, hollow shield with a raised rim, two knuckles for the neck below it
        lean = (A[:, 2] - 3.25) * 0.86 + (A[:, 1] - 1.6) * 0.51
        d = np.maximum(d, lean - 0.10 * ease(0.2, 1.5, A[:, 0]) * (A[:, 0] > 0) + 0.16 * np.exp(-((A[:, 0] / 0.9) ** 2) - ((A[:, 1] - 1.7) / 0.6) ** 2))
        d = soft(d, np.linalg.norm(A - [0.34, 0.62, 3.75], axis=1) - 0.36, 0.12)
        d = np.maximum(d, -limb(A, [(0, 0.95, 4.6), (0, 1.05, 3.0)], [0.24, 0.16]))
        d = soft(d, limb(A, [(1.0, 1.45, 3.0), (2.15, 1.1, 2.7), (2.35, 0.9, 1.9), (1.75, 1.15, 1.15), (0.8, 1.55, 1.0)], [0.55, 0.42, 0.30, 0.26, 0.35]), 0.25)
        d = soft(d, limb(A, [(0.42, 2.1, 2.2), (0.36, 2.15, 0.6), (0.30, 1.8, -1.6), (0.20, 1.15, -3.7), (0.10, 0.42, -5.2)], [0.42, 0.33, 0.27, 0.21, 0.12], (1, 1, 1)), 0.12)
        d = soft(d, limb(A, [(0.95, 1.7, 1.9), (0.92, 1.7, 0.4), (0.74, 1.4, -1.7), (0.44, 0.9, -3.6), (0.18, 0.36, -4.9)], [0.42, 0.30, 0.24, 0.17, 0.09], (1, 1.25, 1)), 0.10)
        d = np.maximum(d, -limb(A, [(0.0, 2.75, 1.9), (0.0, 2.5, 0.6), (0.0, 2.3, -0.3)], [0.30, 0.24, 0.10]))      # the blowhole
        d = np.maximum(d, -(np.linalg.norm((A - [1.95, 1.05, 2.15]) / [0.55, 0.32, 0.42], axis=1) - 1) * 0.35)
        jaw = limb(A, [(2.15, 0.45, 3.1), (2.75, 0.25, 1.4), (2.75, 0.12, -0.8), (1.95, 0.10, -3.2), (0.75, 0.16, -5.1), (0.32, 0.22, -5.6)], [0.44, 0.33, 0.27, 0.25, 0.22, 0.13], (1, 0.85, 1))
        return np.minimum(d, jaw) - 0.05 * cloud(P, 1.7, 5) - 0.02 * cloud(P, 5.0, 6)
    p = box_uv(surface(f, (-3.4, -0.45, -6.1), (3.4, 3.2, 4.5), 0.115))
    p.pos[:, 0] += 0.02 * p.pos[:, 2]
    p.rot_z(0.05).rot_x(0.02)
    m.add(p, "plaster", bone_paint(7)(p), solid=True)
    m.save(rays=48, far=1.2)


def wreck():
    """26 m, bow towards -z, heeled over and half sunk; y 0 is the sand. A gangway of fallen planks leads up to the deck"""
    m = Model("wreck")
    rng = np.random.default_rng(71)
    H = Hull(26.0, lambda t: 3.7 * np.clip(np.sin(np.pi * (0.20 + 0.72 * t)), 0, 1) ** 0.72, lambda t: -2.3 + 1.5 * ease(0.78, 1.05, t) ** 1.5 + 0.7 * ease(0.15, -0.05, t),
             lambda t: 2.75 + 2.3 * ease(0.62, 1.05, t) + 1.9 * ease(0.30, -0.05, t), [(0.0, 0.0), (0.42, 0.05), (0.72, 0.20), (0.90, 0.42), (0.98, 0.66), (1.0, 0.85), (0.97, 1.0)], 0.75)
    heel, pitch = 0.13, 0.035
    def place(p):
        return p.rot_z(heel).rot_x(pitch).move(0, 0.85, 0)
    grey, dark = hexcol(0x7F7566), hexcol(0x4B4238)
    n = 12
    def gaps(j, side):
        """most of the stern still has its planks; forward of the break only a few hang on"""
        out = []
        end = 0.50 + rng.uniform(-0.05, 0.07) - (0.07 if j > 8 else 0)
        cuts = [0.0]
        while cuts[-1] < end:
            cuts.append(cuts[-1] + rng.uniform(0.13, 0.26))
        cuts[-1] = end
        for a, b in zip(cuts[:-1], cuts[1:]):
            if b - a > 0.03 and not (rng.uniform() < 0.13 and j > 5):
                out.append((a, b - 0.002))
        if rng.uniform() < 0.92 - 0.045 * j:
            a = rng.uniform(0.62, 0.80)
            out.append((a, min(1.0, a + rng.uniform(0.14, 0.36))))
        if 4 < j < 9 and rng.uniform() < 0.4:   # one that still spans the gap
            out.append((end + 0.004, end + rng.uniform(0.08, 0.15)))
        return out
    H.skin(m, n, 0.075, lambda j, s: blend(grey, dark, [0.65 - 0.05 * j])[0] if j != 9 else FADED_BLUE * 0.8, rng, 22, lap=0.012, gaps=gaps, solid=True, place=place)
    for i, t in enumerate(np.linspace(0.05, 0.95, 21)):   # the ribs, bare towards the bow
        for s in (-1, 1):
            top = 1.0 if t < 0.45 else rng.uniform(0.70, 1.12)
            v = np.linspace(0, top, 9)
            R = np.array([H.at(t, k, s, 0.16) for k in v]) + V(0, 0, rng.uniform(-0.05, 0.05))
            q = timber(R, 0.20, 0.17, 0.025, up=(0, 0, 1), rng=rng, taper=0.8)
            m.add(place(q), "wood", tone(OLD_WOOD, rng.uniform(0.75, 1.0)), solid=t > 0.5)
    keel = np.linspace(0.0, 1.0, 14)
    K = H.at(keel, 0) - V(0, 0.12, 0)
    stem = np.vstack([K, K[-1] + V(0, 1.6, -0.75), K[-1] + V(0, 3.4, -1.45), K[-1] + V(0, 5.6, -2.0)])
    m.add(place(timber(stem, 0.26, 0.42, 0.04, up=(0, 1, 0.3), rng=rng)), "wood", OLD_WOOD * 0.85, solid=True)
    # stern: a flat board wall with two dark windows and the rudder
    q = H.at(0.002, np.linspace(0, 1, 9))
    for i in range(9):
        a, b = i / 9, (i + 1) / 9
        A, B = H.at(0.0, 0.12 + 0.88 * a), H.at(0.0, 0.12 + 0.88 * b)
        ya, yb, w = A[1], B[1] - 0.012, max(A[0], B[0])
        segs = [(-w, w)] if i not in (5, 6) else [(-w, -1.45), (-0.55, 0.55), (1.45, w)]
        for x0, x1 in segs:
            m.add(place(beam((x0, (ya + yb) / 2, A[2] + 0.03), (x1, (ya + yb) / 2, A[2] + 0.03), 0.07, yb - ya, 0.01, rng=rng)), "wood", grey * rng.uniform(0.75, 1.05), solid=True)
    for s in (-1, 1):
        y0, y1 = H.at(0, 0.12 + 0.88 * 5 / 9)[1], H.at(0, 0.12 + 0.88 * 7 / 9)[1]
        for a, b in (((s * 0.55, y0, 13.05), (s * 0.55, y1, 13.05)), ((s * 1.45, y0, 13.05), (s * 1.45, y1, 13.05)), ((s * 1.0, y0, 13.04), (s * 1.0, y1, 13.04))):
            m.add(place(beam(a, b, 0.09, 0.09, 0.012, up=(0, 0, 1), rng=rng)), "wood", dark)
        for y in (y0, y1, (y0 + y1) / 2):
            m.add(place(beam((s * 0.5, y, 13.06), (s * 1.5, y, 13.06), 0.08, 0.08, 0.012, rng=rng)), "wood", dark)
    m.add(place(beam((0, -1.9, 13.35), (0, 2.9, 13.2), 0.14, 0.95, 0.03, up=(0, 0, 1), rng=rng, taper=0.6)), "wood", OLD_WOOD * 0.8)
    # rails, wales
    for s in (-1, 1):
        for v, t1, w in ((1.0, 0.47, 0.20), (0.74, 0.53, 0.15)):
            t = np.linspace(0, t1 - (0.06 if s > 0 else 0), 13)
            m.add(place(timber(H.at(t, v, s, -0.03), w, 0.16, 0.025, rng=rng)), "wood", OLD_WOOD * 0.9)
    # the deck: aft half, boards fore and aft with some missing
    dv = 0.80
    tb = 0.44
    edge = lambda t: H.at(t, dv)[..., 0] - 0.12
    y_at = lambda t: 1.72 + 0.7 * ease(0.26, 0.0, t)
    N = 24
    for i in range(N):
        x = -3.55 + 7.1 * (i + 0.5) / N
        t = np.linspace(0.012, tb + rng.uniform(-0.05, 0.035), 12)
        ok = t[edge(t) > abs(x) + 0.12]
        if len(ok) < 3:
            continue
        t = np.linspace(ok[0], ok[-1], 9)
        cuts = [(0, 9)] if i not in (6, 15, 16) else [(0, 4), (6, 9)]
        for a, b in cuts:
            P = np.stack([0 * t + x, y_at(t) + rng.uniform(-0.012, 0.012), H.at(t, dv)[:, 2] * 0 + 26 * (0.5 - t)], 1)[a:b]
            m.add(place(timber(P, 7.1 / N - 0.022, 0.07, 0.01, rng=rng)), "wood", GREY_WOOD * rng.uniform(0.72, 1.05))
    for t in np.linspace(0.03, tb - 0.02, 8):
        e = edge(t)
        m.add(place(beam((-e, y_at(t) - 0.14, 26 * (0.5 - t)), (e, y_at(t) - 0.14, 26 * (0.5 - t)), 0.18, 0.2, 0.025, rng=rng)), "wood", OLD_WOOD * 0.8)
    for a, b in zip(np.linspace(0.012, tb, 7)[:-1], np.linspace(0.012, tb, 7)[1:]):
        P = np.array([(s * (edge(t) + 0.1), y_at(t) + 0.035 - d, 26 * (0.5 - t)) for t in (a, b) for s in (-1, 1) for d in (0, 0.2)])
        m.solid_hull(place(Part(P, P * 0)).pos)
    # a hatch, the stump of the mast, and the mast itself lying over the side
    for a, b in (((-0.8, 0), (0.8, 0)), ((-0.8, -1.4), (0.8, -1.4)), ((-0.8, 0), (-0.8, -1.4)), ((0.8, 0), (0.8, -1.4))):
        m.add(place(beam((a[0], 1.90, 6.6 + a[1]), (b[0], 1.90, 6.6 + b[1]), 0.12, 0.30, 0.02, rng=rng)), "wood", OLD_WOOD, solid=True)
    for i in range(5):
        m.add(place(beam((-0.8 + 0.32 * (i + 0.5), 2.0, 6.62), (-0.8 + 0.32 * (i + 0.5), 2.0, 5.18), 0.3, 0.05, 0.01, rng=rng)), "wood", GREY_WOOD * rng.uniform(0.7, 0.9))
    m.add(place(tube([(0, -1.5, 2.9), (0, 2.6, 2.9), (0.05, 3.1, 2.95)], [0.27, 0.25, 0.17], 12)), "wood", OLD_WOOD, solid=True)
    for k in range(5):   # splinters
        a = k / 5 * TAU
        m.add(place(beam((np.cos(a) * 0.12, 2.95, 2.9 + np.sin(a) * 0.12), (np.cos(a) * 0.10, 3.25 + 0.3 * _hash(k, 2), 2.92 + np.sin(a) * 0.10), 0.12, 0.07, 0.02, up=(0, 0, 1), taper=0.2)), "wood", NEW_WOOD * 0.6)
    mast = curve([(-2.4, 4.15, 2.2), (-5.6, 2.15, -0.8), (-9.6, 0.12, -5.0)], 5)
    m.add(tube(mast, lambda t: 0.23 - 0.09 * t, 11), "wood", OLD_WOOD * 1.05, solid=True)
    for t in (3, 6):
        m.add(lash(mast[t], mast[t + 1] - mast[t], 0.225, 4, 0.02, 12), "rope", OLD_ROPE * 0.8)
    m.add(rope(curve([mast[2], (-4.6, 1.6, 1.6), (-5.4, 0.12, 2.6), (-6.4, 0.05, 2.2), (-6.0, 0.05, 1.2)], 5), 0.025, 6), "rope", OLD_ROPE * 0.8)
    rag = patch(10, 12, lambda u, v: (-6.2 - 2.2 * u + 0.3 * v, 1.78 - 1.12 * u - v * (1.0 + 0.35 * np.sin(u * 9)) * (0.62 - 0.35 * u) * 1.4, -1.4 - 2.3 * u + 0.25 * np.sin(v * 5 + u * 6) * v))
    m.add(rag, "cloth", hexcol(0xA39B86) * 0.8, sway=np.linspace(0, 1, 13).repeat(11) * 0.4)
    # the way up: broken deck boards slope from the sand to the edge of the deck
    foot, head = V(-0.35, 0.02, -5.4), place(Part([(0.0, 1.76, 26 * (0.5 - tb) + 0.4)], [(0, 1, 0)])).pos[0]
    for i in range(5):
        x = (i - 2) * 0.33
        a, b = foot + V(x + rng.uniform(-0.05, 0.05), 0, rng.uniform(-0.5, 0.2)), head + V(x, x * np.tan(heel) + 0.0, 0.2)
        m.add(beam(a, b, 0.30, 0.07, 0.012, rng=rng, sag=0.05, div=4), "wood", GREY_WOOD * rng.uniform(0.75, 1.1))
    for k in range(8):
        c = foot + (head - foot) * (k + 0.7) / 8.6
        m.add(beam(c - V(0.78, 0.0, 0), c + V(0.78, 0.0, 0), 0.07, 0.10, 0.012, rng=rng), "wood", OLD_WOOD)
    ramp(m, foot + V(0, -0.02, -0.5), head + V(0, 0.05, 0.3), 1.65, 0.3)
    # scattered timbers in the sand
    for i in range(9):
        a = rng.uniform(0, TAU)
        c = V(rng.uniform(-6.5, 6.5), 0.03, rng.uniform(-13, -5))
        if abs(c[0]) < 1.4:
            continue
        d = V(np.cos(a), rng.uniform(-0.05, 0.12), np.sin(a)) * rng.uniform(0.8, 1.9)
        m.add(beam(c - d, c + d, 0.24, 0.08, 0.015, rng=rng), "wood", GREY_WOOD * rng.uniform(0.65, 1.0))
    q = place(Part([(0.0, y_at(0.16) + 0.04, 26 * 0.34)], [(0, 1, 0)])).pos[0]
    m.mark("deck", q)
    m.save(rays=48, far=3.0)


# ---------------------------------------------------------------- along the shore


def netting(m, fn, nu, nv, r=0.006, color=None, steps=2, sway=0.0):
    """a net over a surface fn(u, v): knotted diamonds"""
    color = hexcol(0x6B6250) if color is None else color
    k = max(nu, nv) * steps
    for i in range(-nv, nu + 1):
        for s in (1, -1):
            t = np.linspace(0, 1, nv * steps + 1)
            u = (i + t * nv) / nu if s > 0 else (i + nv - t * nv) / nu
            ok = (u >= -1e-6) & (u <= 1 + 1e-6)
            if ok.sum() < 3:
                continue
            P = np.stack(np.broadcast_arrays(*fn(u[ok], t[ok])), -1).astype(float)
            m.add(tube(P, r, 3, caps=False), "rope", color)


def net_rack():
    """nets drying on poles, 4.4 m along x"""
    m = Model("net_rack")
    rng = np.random.default_rng(81)
    for x in (-2.1, 0.0, 2.1):
        for s in (-1, 1):
            m.add(tube([(x + s * 0.05, -0.25, s * 0.62), (x, 1.75, 0), (x - s * 0.04, 2.0, -s * 0.09)], [0.045, 0.04, 0.035], 7), "wood", OLD_WOOD * rng.uniform(0.9, 1.1), phase=rng.uniform())
        m.add(lash((x, 1.74, 0), (0, 1, 0.1), 0.066, 3, 0.012, 9), "rope", OLD_ROPE)
    m.add(tube(hang((-2.5, 1.84, 0), (2.5, 1.80, 0), 0.04, 6), 0.038, 7), "wood", GREY_WOOD)
    def cloth(u, v, x0, x1, side, l):
        y = 1.86 - v * l * (0.82 + 0.18 * np.cos((u - 0.4) * 9))
        belly = 0.07 + 0.30 * np.sin(v * 2.2) + 0.05 * np.sin(u * 17) * v
        return x0 + (x1 - x0) * u + 0.10 * np.sin(v * 3 + u * 5) * v, y, side * belly
    for k, (x0, x1, side, l) in enumerate(((-1.95, -0.15, 1, 1.5), (0.2, 1.9, 1, 1.25), (-1.8, 1.7, -1, 0.75))):
        f = lambda u, v, a=x0, b=x1, s=side, l=l: cloth(u, v, a, b, s, l)
        netting(m, f, int((x1 - x0) / 0.15), int(l / 0.15), 0.0055, (hexcol(0x5E5746), hexcol(0x3F5560), hexcol(0x6B6250))[k])
        u = np.linspace(0, 1, 13)
        for v in (0.0, 1.0):
            m.add(rope(np.stack(np.broadcast_arrays(*f(u, v)), -1), 0.012, 5), "rope", OLD_ROPE * 0.85)
        for i in range(5):   # wooden floats along the foot rope
            q = V(*[float(c) for c in f(0.1 + i * 0.2, 1.0)])
            m.add(lathe([(0, -0.045), (0.03, -0.04), (0.036, 0), (0.03, 0.04), (0, 0.045)], 7, 2).rot_z(np.pi / 2).at(q), "wood", NEW_WOOD * 0.85, phase=i / 5)
    m.solid_box((0, 0.9, 0), (4.4, 1.8, 0.7))
    m.save(far=0.6)


def fish_rack():
    """split fish drying in the wind, 3 m along x"""
    m = Model("fish_rack")
    rng = np.random.default_rng(83)
    for x in (-1.4, 1.4):
        for s in (-1, 1):
            m.add(tube([(x + 0.03 * s, -0.25, s * 0.55), (x, 1.70, s * 0.02), (x, 1.92, -s * 0.05)], [0.042, 0.038, 0.034], 7), "wood", OLD_WOOD, phase=rng.uniform())
        m.add(lash((x, 1.70, 0), (0, 1, 0), 0.062, 3, 0.012, 9), "rope", OLD_ROPE)
    rails = [(1.76, 0.0), (1.05, 0.20), (1.05, -0.20)]
    for y, z in rails:
        m.add(tube(hang((-1.62, y, z), (1.62, y + rng.uniform(-0.02, 0.02), z), 0.03, 5), 0.026, 7), "wood", GREY_WOOD, phase=rng.uniform())
        k = 11
        for i in range(k):
            x = -1.2 + 2.4 * i / (k - 1) + rng.uniform(-0.03, 0.03)
            if rng.uniform() < 0.12:
                continue
            s = rng.uniform(0.85, 1.15)
            yy = y - 0.03 - 0.03 * (1 - (x / 1.62) ** 2)
            out = [(0, -0.44), (0.05, -0.36), (0.062, -0.22), (0.045, -0.09), (0.018, -0.045), (0.052, 0.015), (0, 0.0), (-0.052, 0.015), (-0.018, -0.045), (-0.045, -0.09), (-0.062, -0.22), (-0.05, -0.36)]
            f = extrude([(a * s, b * s) for a, b in out], 0.014, bevel=0.004)
            f.bend(lambda p: p + np.stack([0 * p[:, 0], 0 * p[:, 0], 0.25 * np.abs(p[:, 0]) + 0.10 * p[:, 1] ** 2], 1))
            c = blend(np.tile(hexcol(0xA59A84), (f.count, 1)), hexcol(0x5E6A6E), ease(-0.02, 0.05, np.abs(f.pos[:, 0]) - 0.02)) * rng.uniform(0.75, 1.1)
            m.add(f.rot_y(rng.uniform(-0.7, 0.7) + np.pi / 2 * 0).move(x, yy - 0.02, z), "paint", c, wear=0.55)
            m.add(rod((x, yy - 0.05, z + 0.005), (x, yy + 0.055, z), 0.006, 4), "rope", OLD_ROPE)
    m.solid_box((0, 0.9, 0), (2.9, 1.8, 0.5))
    m.save(far=0.5)


def rope_coil():
    m = Model("rope_coil")
    m.add(coil(0.34, 5, 0.030, 3, 2, 22), "rope", OLD_ROPE)
    m.save(far=0.3)


def anchor():
    """lies as it was dropped: the stock flat on the sand, one arm dug in, the other in the air. 1.7 m of old iron"""
    m = Model("anchor")
    iron = lambda q: blend(np.tile(hexcol(0x3A3532), (len(q), 1)), RUST * 1.2, ease(-0.4, 0.5, cloud(q, 4, 6)))
    p = tube([(0, 0.05, 0), (0, 1.0, 0), (0, 1.62, 0)], [0.062, 0.05, 0.042], 8)
    arms = curve([(-0.62, 0.52, 0), (-0.48, 0.22, 0), (-0.22, 0.05, 0), (0, 0.0, 0), (0.22, 0.05, 0), (0.48, 0.22, 0), (0.62, 0.52, 0)], 3)
    p.merge(tube(arms, lambda t: 0.028 + 0.042 * np.sin(np.pi * t), 8))
    for s in (-1, 1):
        p.merge(extrude([(0, 0.17), (-0.13, -0.05), (0, -0.12), (0.13, -0.05)], 0.028, bevel=0.007).rot_y(np.pi / 2).rot_z(s * -0.45).move(s * 0.56, 0.44, 0))
    a = np.arange(16) / 16 * TAU
    p.merge(tube(np.stack([0 * a, np.cos(a) * 0.11 + 1.73, np.sin(a) * 0.11], 1), 0.021, 7, closed=True, up=(1, 0, 0)))
    stock = timber(curve([(0, 1.38, -0.72), (0, 1.40, 0), (0, 1.38, 0.72)], 3), 0.10, 0.11, 0.025)
    T = lambda q: q.rot_y(np.pi / 2).rot_x(-1.70).rot_z(0.07).move(0, 0.29, 0.45)
    m.add(T(p), "metal", iron, wear=1.0)
    m.add(T(stock), "wood", OLD_WOOD)
    for z in (-0.35, 0.35):
        m.add(T(lathe([(0.083, -0.03), (0.083, 0.03)], 4).rot_y(np.pi / 4).rot_x(np.pi / 2).move(0, 1.39, z)), "metal", iron, wear=1.0)
    m.add(rope(curve([T(Part([(0, 1.80, 0)], [(0, 1, 0)])).pos[0], (-0.12, 0.03, -1.62), (-0.55, 0.03, -1.70), (-1.02, 0.03, -1.10), (-0.85, 0.03, -0.45), (-1.15, 0.03, 0.05)], 6), 0.027, 7), "rope", OLD_ROPE * 0.85)
    m.solid_box((0, 0.1, -0.7), (0.3, 0.2, 0.85))            # the shank, the stock across it, the arms with their upper fluke
    m.solid_box((0, 0.1, -0.95), (1.44, 0.2, 0.16))
    m.solid_box((0, 0.42, 0.1), (0.3, 0.84, 0.84))
    m.save(far=0.6)


def buoy():
    """a glass net float the size of a melon, y 0 at the waterline"""
    m = Model("buoy")
    r = 0.24
    p = worn(sphere(r, 24, 16), 0.008, 5, 3).move(0, 0.05, 0)
    m.add(p, "glass", hexcol(0x7FB09A), wear=0.40)
    f = lambda a, b: (np.cos(a) * np.cos(b), np.sin(b), np.sin(a) * np.cos(b))
    for i in range(6):
        for s in (1, -1):
            b = np.linspace(-1.35, 1.35, 13)
            a = i / 6 * TAU + s * (b + 1.35) / 2.7 * TAU / 3
            m.add(tube(np.stack(f(a, b), 1) * (r + 0.008) + V(0, 0.05, 0), 0.008, 4), "rope", C.tarred)
    a = np.arange(12) / 12 * TAU
    for y in (-1, 1):
        m.add(tube(np.stack([np.cos(a) * 0.055, 0 * a + 0.05 + y * (r + 0.0), np.sin(a) * 0.055], 1), 0.013, 5, closed=True), "rope", C.tarred)
    m.add(tube(curve([(0.04, 0.29, 0), (0.05, 0.37, 0.01), (0, 0.41, 0), (-0.05, 0.37, 0), (-0.04, 0.29, 0)], 4), 0.011, 5), "rope", OLD_ROPE)
    m.save(far=0.2, floor=None)


def sea_marker():
    """a leaning pole that marks shallow water: 4 m above, 5 below"""
    m = Model("sea_marker")
    rng = np.random.default_rng(87)
    P = curve([(0.25, -5, 0.1), (0.0, 0, 0), (-0.10, 2.2, 0.0), (-0.32, 4.1, 0.05)], 3)
    m.add(tube(P, lambda t: 0.075 - 0.035 * t, 9), "wood", OLD_WOOD)
    top = P[-1]
    m.add(beam(top + V(-0.42, -0.45, 0), top + V(0.5, -0.38, 0), 0.04, 0.05, 0.008, rng=rng), "wood", GREY_WOOD)
    m.add(lash(top + V(0.05, -0.42, 0), (0, 1, 0), 0.05, 3, 0.011, 9), "rope", OLD_ROPE)
    for k, (x, l, w, c) in enumerate(((0.26, 0.95, 0.30, FADED_BLUE), (-0.22, 0.62, 0.20, hexcol(0xCFC6AE)))):
        def rag(u, v, x=x, l=l, w=w):
            return top[0] + x + (u - 0.5) * w * (1 - 0.25 * v) + 0.05 * v, top[1] - 0.42 - v * l * (1 - 0.18 * np.abs(np.sin(u * 7))), top[2] + 0.05 * np.sin(u * 6 + v * 5) * v + 0.1 * v * v
        p = patch(6, 12, rag)
        m.add(p, "cloth", c * 0.9, sway=np.repeat(np.linspace(0, 1, 13), 7), phase=k * 0.4)
    basket_at(m, top + V(-0.02, -0.02, 0.0), 0.15, 0.2, 6, False)
    m.solid_cylinder((0, -3, 0), 0.12, 6)
    m.save(far=0.4, floor=None)


# ---------------------------------------------------------------- the float


def net_strands(n=8, rows=(66, 34, 2, -30, -62), out=1.0):
    """the ropes of the net: n run one way round the ball, n the other. Each is a list of points on the sphere, knots included"""
    lat = [81] + list(rows) + [-81]
    strands, knots = [], []
    for s in (1, -1):
        for i in range(n):
            a0 = i / n * TAU
            P = []
            for k, la in enumerate(lat):
                a = a0 + s * min(max(k, 1), len(lat) - 2) * np.pi / n
                P.append((np.cos(np.radians(la)) * np.cos(a), np.sin(np.radians(la)), np.cos(np.radians(la)) * np.sin(a)))
                if s > 0 and 0 < k < len(lat) - 1:
                    knots.append(P[-1])
            strands.append(np.array(P))
    return strands, np.array(knots) * out


def net(m, r, fine, low_fine=None, color=C.tarred, loop=0.22):
    """fine: steps between two knots"""
    strands, knots = net_strands()
    R = 1 + r * 0.85
    for S in strands:
        P = curve(S, fine)
        l = np.linalg.norm(P, axis=1, keepdims=True)
        P = P / l
        # ropes hang: between two knots they slip down the ball a little
        f = np.arange(len(P)) / fine % 1.0
        P[:, 1] -= 0.022 * np.sin(np.pi * f)
        P = norm(P) * R
        cut = P[:, 1] > -0.16 if low_fine else np.ones(len(P), bool)
        top = P[: cut.sum() + 1] if low_fine else P
        m.add(laid_rope(top, r), "rope", color)
        if low_fine:
            m.add(tube(P[cut.sum():][:: fine // low_fine], r * 0.95, 5), "rope", color)
    for i, k in enumerate(knots):
        n = norm(k)
        side = norm(np.cross(n, (0, 1, 0)))
        up = np.cross(side, n)
        c = k * (R + r * 0.2)
        for d, lift in ((side + up, 1.25), (side - up, 0.95), (up, 1.1)):   # turns drawn tight over the crossing
            if low_fine:            # seen from within the ball: they must close on that side, too, or one looks at their cut ends
                a = np.arange(22)[:, None] / 22 * TAU
                p = tube(c + norm(d) * np.cos(a) * r * 1.75 + n * np.sin(a) * r * lift, r * 0.80, 12, closed=True)
                p.uv[:, 1] /= 0.80  # three strands, however thin
                m.add(p, "rope", np.asarray(color) * 0.9)
                continue
            a = np.linspace(-0.25, np.pi + 0.25, 11)[:, None]
            m.add(tube(c + norm(d) * np.cos(a) * r * 1.75 + n * np.sin(a) * r * lift, r * 0.80, 7), "rope", np.asarray(color) * 0.9)
        m.add(sphere(r * 1.5, *((16, 10) if low_fine else (12, 8))).at(c), "rope", np.asarray(color) * 0.8)
    a = np.arange(60) / 60 * TAU
    for y, q, k in ((0.988, 0.157, 1.35), (-0.988, 0.157, 1.2)):
        m.add(laid_rope(np.stack([np.cos(a) * q, 0 * a + y * R, np.sin(a) * q], 1), r * k, closed=True), "rope", color)
    # the eight ropes gather into one, which makes the loop
    for i in range(8):
        t = (i + 0.5) / 8 * TAU
        p = curve([(np.cos(t) * 0.157, 0.99, np.sin(t) * 0.157), (np.cos(t) * 0.09, 1.045, np.sin(t) * 0.09), (np.cos(t) * r * 1.4, 1.11, np.sin(t) * r * 1.4), (np.cos(t + 0.4) * r * 1.2, 1.155, np.sin(t + 0.4) * r * 1.2)], 5)
        m.add(tube(p, r * 0.9, 6), "rope", color)
    m.add(lash((0, 1.115, 0), (0, 1, 0), r * 2.2, 4, r * 0.7, 14), "rope", np.asarray(color) * 0.85)
    w = loop * 0.42
    p = curve([(-r * 0.8, 1.12, 0), (-w * 0.8, 1.12 + loop * 0.4, 0.01), (-w * 0.9, 1.12 + loop * 0.8, 0), (0, 1.12 + loop, 0), (w * 0.9, 1.12 + loop * 0.8, 0), (w * 0.8, 1.12 + loop * 0.4, -0.01), (r * 0.8, 1.12, 0)], 12)
    m.add(laid_rope(p, r * 1.25), "rope", color)


def glass_float():
    """a ball of old glass, radius 1, in its net; the loop on top reaches y 1.34"""
    m = Model("glass_float")
    p = sphere(1.0, 64, 40)
    p.pos *= (1 + 0.010 * cloud(p.pos, 1.1, 3) + 0.004 * cloud(p.pos, 3.0, 5))[:, None]
    p.uv = p.uv * 0.6
    m.add(p, "glass", hexcol(0x9FC9AE), wear=0.0)
    bubble(m, 1.0, (0, 0, 0), 12, 22)
    # the seal, where the glass was closed
    m.add(lathe([(0.10, 0.985), (0.085, 1.012), (0.04, 1.025), (0, 1.022)], 18, 2).scale(1, -1, 1), "glass", hexcol(0x86B79A), wear=0.8)
    net(m, 0.017, 20)
    m.save(rays=32, far=0.12, floor=None)


def net_giant():
    m = Model("net_giant")
    net(m, 0.0125, 26, 6, hexcol(0x6E6252))
    m.save(rays=24, far=0.06, floor=None, lods=False)


ALL = {f.__name__: f for f in (jetty, pier_small, jetty_giant, skiff, skiff_old, sampan, bridge_red, arch_rock, stack_steps, whale_ribs, whale_skull, wreck, net_rack, fish_rack,
                               rope_coil, anchor, buoy, sea_marker, glass_float, net_giant)}
if __name__ == "__main__":
    for k in sys.argv[1:] or ALL:
        ALL[k]()
