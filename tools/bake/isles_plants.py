"""The small plants of the Drifting Isles: silver grass, creeping pine, hydrangeas, irises, a kitchen garden, and where they grow.

    python3 isles_plants.py            bake them all
    python3 isles_plants.py pampas     only some
    python3 isles_plants.py sow        sow them anew on the land as it is baked, without making the land again

Flowers are white, pale yellow, violet or blue, never red."""
import json
import os
import sys

import numpy as np
from scipy import ndimage

import land
from kit import Model, Part, V, box, hexcol, icosphere, norm, rod, smooth_normals, tube
from noise import fbm, fbm_a
from trees import OVAL, PETAL, cores, finish, leaves, over_pads, tufts

UP = V(0, 1, 0)


def level(name, lv):
    return Model(name if lv == 0 else f"{name}.{lv}")


def mixed(a, b, t):
    return a + (b - a) * np.asarray(t)[:, None]


def strips(root, yaw, long, wide, lift, sag, seg):
    """long leaves that rise from their root and bow over. Returns the part, how far along each vertex is, and which leaf it is in"""
    n = len(root)
    t = np.linspace(0, 1, seg + 1)
    out = np.column_stack([np.cos(yaw), np.zeros(n), np.sin(yaw)])
    side = np.column_stack([-np.sin(yaw), np.zeros(n), np.cos(yaw)])
    away, high = 0.25 * t + 0.75 * t**1.6, lift[:, None] * t - sag[:, None] * t**2.4
    mid = root[:, None] + out[:, None] * (long[:, None] * away * np.sqrt(np.maximum(1 - lift[:, None] ** 2 * 0.5, 0.1)))[..., None] + UP * (long[:, None] * high)[..., None]
    w = (wide[:, None] * (0.55 + 0.45 * np.sin(np.pi * np.minimum(t * 1.4, 1))) * (1 - t**3))[..., None] * side[:, None]
    d = np.gradient(mid, axis=1)
    nrm = norm(np.cross(np.broadcast_to(side[:, None], d.shape), d))
    nrm = np.where(nrm[..., 1:2] < 0, -nrm, nrm)
    k = 2 * seg + 1
    pos = np.empty((n, k, 3))
    pos[:, 0:-1:2], pos[:, 1::2], pos[:, -1] = (mid - w)[:, :-1], (mid + w)[:, :-1], mid[:, -1]
    nor = np.empty((n, k, 3))
    nor[:, 0:-1:2], nor[:, 1::2], nor[:, -1] = nrm[:, :-1], nrm[:, :-1], nrm[:, -1]
    tri = [(2 * j, 2 * j + 1, 2 * j + 3) for j in range(seg - 1)] + [(2 * j, 2 * j + 3, 2 * j + 2) for j in range(seg - 1)] + [(k - 3, k - 2, k - 1)]
    idx = (np.array(tri)[None] + np.arange(n)[:, None, None] * k).reshape(-1, 3)
    along = np.append(np.repeat(t[:-1], 2), 1.0)
    uv = np.column_stack([np.append(np.tile([0.0, 1.0], seg), 0.5), along])
    return Part(pos.reshape(-1, 3), norm(nor.reshape(-1, 3) + UP * 0.4), np.tile(uv, (n, 1)), idx), np.tile(along, n), np.repeat(np.arange(n), k)


def pampas(name, seed, tall=1.7, stalks=8):
    """silver grass: a fountain of leaves, and plumes that take the light from behind"""
    a, b, stem, plume, tip = map(hexcol, (0x5B6A3C, 0xB4AE72, 0xA99A62, 0xBFA98A, 0xE6DCC6))
    models = []
    for lv, (count, seg, fat, heads, hairs) in enumerate([(54, 5, 1.0, stalks, 46), (20, 3, 2.0, stalks, 14), (7, 2, 4.2, max(3, stalks // 2), 6)]):
        m, r = level(name, lv), np.random.default_rng(seed)
        yaw, d = r.uniform(0, 6.28, count), 0.20 * np.sqrt(r.uniform(0, 1, count))
        root = np.column_stack([np.cos(yaw) * d, np.full(count, -0.06), np.sin(yaw) * d])
        long = r.uniform(0.55, 0.95, count) * tall * 0.72
        part, along, which = strips(root, yaw + r.normal(0, 0.4, count), long, 0.0095 * fat * r.uniform(0.8, 1.2, count), r.uniform(0.80, 1.18, count), r.uniform(0.30, 0.85, count), seg)
        m.add(part, "leaf", mixed(a, b, along**0.8) * r.uniform(0.78, 1.15, count)[which][:, None], wear=along, glow=0.55, sway=along * 0.8, phase=r.uniform(0, 1, count)[which],
              shade=0.36 + 0.64 * along**0.6)
        g = np.random.default_rng(seed + 9)
        wind = g.uniform(0, 6.28)
        for i in range(heads):
            y = g.uniform(0, 6.28)
            lean = V(np.cos(y), 0, np.sin(y)) * g.uniform(0.10, 0.30) + V(np.cos(wind), 0, np.sin(wind)) * 0.16
            h = tall * g.uniform(0.78, 1.08)
            t = np.linspace(0, 1, (6, 4, 3)[lv])
            path = np.column_stack([lean[0] * h * t**2 + np.cos(y) * 0.08, h * t - 0.05, lean[2] * h * t**2 + np.sin(y) * 0.08])
            q = tube(path, np.linspace(0.0065, 0.003, len(t)) * (1, 1.5, 2.6)[lv], 3, caps=False)
            m.add(q, "leaf", stem, glow=0.2, sway=np.clip(q.pos[:, 1] / h, 0, 1), phase=i / heads, shade=np.clip(0.45 + q.pos[:, 1] / h * 0.6, 0, 1))
            # the plume: fine hair that leaves the stalk all along its last third and hangs to the lee side
            u = np.sort(g.uniform(0, 1, hairs))
            at = np.column_stack([np.interp(0.68 + 0.32 * u, t, path[:, c]) for c in range(3)])
            hy = wind + g.normal(0, 0.9, hairs)
            hair, al, wh = strips(at, hy, (0.36 - 0.20 * u) * g.uniform(0.8, 1.2, hairs), np.full(hairs, (0.011, 0.024, 0.050)[lv]), g.uniform(0.75, 1.15, hairs), g.uniform(0.25, 0.6, hairs), (3, 2, 2)[lv])
            m.add(hair, "leaf", mixed(plume, tip, 0.25 + 0.75 * al) * g.uniform(0.85, 1.08, hairs)[wh][:, None], wear=al, glow=0.95, sway=1.0, phase=i / heads, shade=0.80 + 0.2 * al)
        models.append(m)
    finish(models, (0, 19, 52))


def needles(m, pads, count, blades, width, fat, seed, dark=0x24382B, light=0x7C9455):
    """a cushion of pine needles on every pad, light above and nearly black below"""
    a, b = hexcol(dark), hexcol(light)
    r = np.random.default_rng(seed)
    at, out, q = over_pads(pads, count, r, low=-0.25, seed=seed, top=0.78)
    part, along, which = tufts(at, r.uniform(0.13, 0.21, count) * fat, blades, width, norm(out + [0, 0.35, 0]), seed + 7)
    part.nrm = norm(part.nrm * 0.45 + out[which] * 0.85)
    top = np.clip(0.5 + 0.55 * q[:, 1], 0, 1)[which]
    col = mixed(a, b, along * (0.35 + 0.65 * top)) * (r.uniform(0.78, 1.16, count)[which] * (0.62 + 0.55 * top))[:, None]
    m.add(part, "leaf", col, wear=along, glow=0.35, sway=0.35, phase=r.uniform(0, 1, count)[which], shade=np.clip(0.40 + 0.62 * top, 0.3, 1) * (0.66 + 0.34 * along))


def creeper(name, seed, wide=1.5):
    """a pine the wind has kept on its knees: it creeps over the edge of a cliff"""
    g = np.random.default_rng(seed)
    pads, boughs = [], []
    turn = g.uniform(0, 6.28)
    for i in range(7):
        y = turn + i * 2.4 + g.uniform(-0.4, 0.4)
        d = wide * (0.25 + 0.75 * np.sqrt(i / 6)) * g.uniform(0.8, 1.05)
        s = wide * (0.46 - 0.16 * i / 6) * g.uniform(0.85, 1.15)
        c = V(np.cos(y) * d, 0.34 + 0.22 * g.uniform(-0.6, 1) * (1 - i / 9), np.sin(y) * d)
        pads.append((c, V(s * 1.1, s * 0.42, s * 0.95)))
        t = np.linspace(0, 1, 7)
        boughs.append((np.column_stack([c[0] * t + 0.06 * np.sin(t * 7 + i), -0.12 + (c[1] + 0.06) * np.sqrt(t), c[2] * t + 0.06 * np.cos(t * 6 + i)]), 0.055 - 0.004 * i))
    models = []
    for lv, (count, blades, width, fat) in enumerate([(760, 9, 0.072, 1.05), (230, 6, 0.125, 1.55), (70, 6, 0.2, 2.4)]):
        m = level(name, lv)
        if lv < 2:
            for P, thick in boughs:
                m.add(tube(P, np.linspace(thick, 0.012, len(P)), (6, 4)[lv], caps=False), "bark", hexcol(0x68533F) * 0.9, shade=0.6)
        needles(m, pads, count, blades, width, fat, seed + 20)
        class T:
            pass
        T.pads = [(c, q) for c, q in pads]
        cores(m, T, hexcol(0x24382B) * 0.8, size=(0.62, 0.68, 0.8)[lv], level=(1, 1, 0)[lv], seed=seed, sway=0.2, shade=0.45)
        models.append(m)
    finish(models, (0, 24, 80))


def hydrangea(name, seed, tints, r=0.62):
    """a round bush under heads of blue"""
    g = np.random.default_rng(seed)
    a, b = hexcol(0x2B4A2E), hexcol(0x7F9E58)
    pads = [(V(0, 0.52 * r, 0), V(r, 0.62 * r, r))]
    for _ in range(3):
        y, d = g.uniform(0, 6.28), g.uniform(0.5, 0.85) * r
        s = g.uniform(0.5, 0.72) * r
        pads.append((V(np.cos(y) * d, s * 0.5, np.sin(y) * d), V(s, s * 0.72, s)))
    k = 17
    d = np.column_stack([np.cos(np.arange(k) * 2.4), np.zeros(k), np.sin(np.arange(k) * 2.4)])
    f = np.sqrt((np.arange(k) + 0.3) / k)
    out = norm(d * f[:, None] * 1.25 + UP * (1.12 - f)[:, None] + g.normal(0, 0.12, (k, 3)))
    host = np.where(f < 0.62, 0, 1 + np.arange(k) % 3)
    heads = np.array([pads[h][0] + o * pads[h][1] * 1.02 for h, o in zip(host, out)])
    size = g.uniform(0.135, 0.190, k) * r / 0.62
    tone = np.array([hexcol(tints[i % len(tints)]) for i in g.integers(0, 99, k)])
    models = []
    for lv, (count, fat, petals, big) in enumerate([(900, 1.0, 46, 1.2), (240, 1.8, 14, 2.1), (56, 3.3, 0, 0)]):
        m, q = level(name, lv), np.random.default_rng(seed + 1)
        at, way, _ = over_pads(pads, count, q, low=-0.45, seed=seed, top=0.46)
        part, along, which = leaves(at, q.uniform(0.115, 0.175, count) * fat, norm(way + [0, 0.5, 0]), OVAL, seed + 2, 0.45)
        part.nrm = norm(part.nrm * 0.5 + way[which] * 0.6)
        m.add(part, "leaf", mixed(a, b, 0.2 + 0.7 * along) * q.uniform(0.78, 1.15, count)[which][:, None], wear=along, glow=0.45, sway=0.3, phase=q.uniform(0, 1, count)[which],
              shade=np.clip(0.40 + 0.75 * at[:, 1] / r, 0.3, 1)[which])
        for c, w in pads:
            p = icosphere((2, 1, 0)[lv])
            p.pos = p.pos * w * 0.76 + c + UP * 0.05 * r
            m.add(p, "leaf", a * 0.7, shade=0.42, sway=0.15)
        for i in range(k):
            if lv == 0:
                p = icosphere(1)
                p.pos = p.pos * size[i] * [0.86, 0.68, 0.86] + heads[i]
                m.add(p, "leaf", tone[i] * 0.55, glow=0.3, sway=0.35, phase=i / k, shade=0.7)
            if petals:
                e = np.arange(petals) + 0.5
                y = 1 - e / petals * 1.55
                n = np.column_stack([np.cos(e * 2.39996) * np.sqrt(1 - y * y), y, np.sin(e * 2.39996) * np.sqrt(1 - y * y)])
                n = norm(n + out[i] * 0.25)
                p, al, wh = leaves(heads[i] + n * size[i] * [1, 0.8, 1], q.uniform(0.042, 0.056, petals) * big, n, PETAL, seed + 30 + i, 0.35)
                p.nrm = norm(p.nrm * 0.35 + n[wh] * 0.8)
                m.add(p, "leaf", tone[i] * (0.72 + 0.34 * al)[:, None] * q.uniform(0.88, 1.10, petals)[wh][:, None], wear=al, glow=0.7, sway=0.35, phase=i / k, shade=np.clip(0.62 + 0.4 * n[wh, 1], 0.4, 1))
            else:
                p = icosphere(0)
                p.pos = p.pos * size[i] * [1.1, 0.9, 1.1] + heads[i]
                m.add(p, "leaf", tone[i] * 0.86, glow=0.5, sway=0.3)
        models.append(m)
    finish(models, (0, 16, 50))


def iris(name, seed, tint=0x5B4FA0):
    """a stand of sword leaves and a few violet flowers"""
    a, b, heart = hexcol(0x3E5C3A), hexcol(0x9BB06C), hexcol(0xE3D28A)
    models = []
    for lv, (count, seg, fat, blooms) in enumerate([(34, 4, 1.0, 6), (12, 2, 2.0, 5)]):
        m, r = level(name, lv), np.random.default_rng(seed)
        yaw, d = r.uniform(0, 6.28, count), 0.26 * np.sqrt(r.uniform(0, 1, count))
        root = np.column_stack([np.cos(yaw) * d, np.full(count, -0.04), np.sin(yaw) * d])
        part, along, which = strips(root, yaw, r.uniform(0.45, 0.72, count), 0.014 * fat * r.uniform(0.85, 1.2, count), r.uniform(1.0, 1.25, count), r.uniform(0.05, 0.42, count), seg)
        m.add(part, "leaf", mixed(a, b, along) * r.uniform(0.8, 1.12, count)[which][:, None], wear=along, glow=0.5, sway=along * 0.6, phase=r.uniform(0, 1, count)[which], shade=0.4 + 0.6 * along)
        g = np.random.default_rng(seed + 5)
        for i in range(blooms):
            y = i * 2.4 + g.uniform(-0.4, 0.4)
            foot, h = V(np.cos(y), 0, np.sin(y)) * g.uniform(0.05, 0.22), g.uniform(0.62, 0.86)
            head = foot * 1.5 + UP * h
            q = rod(foot, head, 0.007 * (1, 1.6)[lv], 3)
            m.add(q, "leaf", a * 1.3, sway=np.clip(q.pos[:, 1] / h, 0, 1) * 0.6, phase=i / blooms, shade=0.75)
            turn = g.uniform(0, 2.1) + np.arange(6) * np.pi / 3
            falls = np.arange(6) % 2 == 0
            p, al, wh = strips(np.tile(head, (6, 1)), turn, np.where(falls, 0.17, 0.14), np.where(falls, 0.056, 0.040) * (1, 1.15)[lv], np.where(falls, 0.55, 1.15), np.where(falls, 1.0, 0.25), (4, 2)[lv])
            c = hexcol(tint) * np.where(falls, 1.0, 1.35)[wh][:, None] * (0.8 + 0.35 * al)[:, None]
            c = np.where((falls[wh] & (al < 0.3))[:, None], heart, c)
            m.add(p, "leaf", c, wear=al, glow=0.7, sway=0.6, phase=i / blooms)
        models.append(m)
    finish(models, (0, 15))


def garden(name="garden_bed", seed=71):
    """three ridges of dark earth: cabbages, leeks, and beans on canes"""
    g = np.random.default_rng(seed)
    earth, cane, twine = hexcol(0x5A4634), hexcol(0xB49C62), hexcol(0x9A8A66)
    m = Model(name)
    for row, z in enumerate((-1.05, 0.0, 1.05)):
        P = np.column_stack([np.linspace(-2.3, 2.3, 24), np.full(24, -0.04), z + 0.05 * np.sin(np.linspace(0, 9, 24) + row)])
        p = tube(P, 0.36 * np.minimum(1, 6 * np.minimum(np.linspace(0, 1, 24) + 0.04, 1.04 - np.linspace(0, 1, 24))) ** 0.5, 10, oval=(1.05, 0.62), up=(0, 1, 0))
        p.pos += np.column_stack([np.zeros(len(p.pos)), [0.05 * fbm(q[0] * 3.1, q[2] * 3.1 + row * 9, 3, 7) for q in p.pos], np.zeros(len(p.pos))])
        smooth_normals(p)
        m.add(p, "stone", earth * g.uniform(0.9, 1.05), shade=np.clip(0.55 + p.pos[:, 1] * 2.0, 0.4, 1))
    for i in range(8):                                               # cabbages: big leaves outside, a pale heart
        at, s = V(-2.0 + i * 0.57, 0.17, -1.05 + g.uniform(-0.05, 0.05)), g.uniform(0.8, 1.12)
        for ringi, (n, lift, sag, l, w) in enumerate([(7, 0.55, 0.42, 0.30, 0.105), (6, 0.95, 0.35, 0.25, 0.095), (5, 1.22, 0.25, 0.19, 0.075)]):
            y = np.arange(n) * 6.283 / n + ringi * 0.5 + g.uniform(0, 6)
            p, al, wh = strips(np.tile(at, (n, 1)), y, np.full(n, 1.45 * l * s), np.full(n, 1.4 * w * s), np.full(n, lift), np.full(n, sag), 4)
            m.add(p, "leaf", mixed(hexcol(0x4F7350), hexcol(0xA9C08A), 0.25 * ringi + 0.4 * al) * g.uniform(0.9, 1.08), wear=al, glow=0.45, sway=0.1, phase=i / 8, shade=0.55 + 0.45 * al)
        ball = icosphere(1)
        ball.pos = ball.pos * 0.12 * s + at + UP * 0.13 * s
        m.add(ball, "leaf", hexcol(0xB9CB97), glow=0.3)
    n = 60                                                            # leeks
    x = np.linspace(-2.1, 2.1, 15).repeat(4)
    p, al, wh = strips(np.column_stack([x + g.normal(0, 0.02, n), np.full(n, 0.14), g.normal(0, 0.03, n)]), g.uniform(0, 6.28, n), g.uniform(0.50, 0.78, n), np.full(n, 0.024), g.uniform(1.0, 1.25, n), g.uniform(0.05, 0.5, n), 3)
    m.add(p, "leaf", mixed(hexcol(0xD3DBB6), hexcol(0x4E7A5B), np.clip(al * 2.2, 0, 1)), wear=al, glow=0.5, sway=al * 0.4, phase=(wh // 4) / 15, shade=0.6 + 0.4 * al)
    for i in range(5):                                                # beans
        x = -1.9 + i * 0.95
        top = V(x, 1.75, 1.05)
        for z in (0.72, 1.38):
            m.add(rod(V(x + g.uniform(-0.05, 0.05), -0.1, z), top + V(0, 0.12, (1.05 - z) * 0.2), 0.013, 5), "wood", cane)
        turns = np.linspace(0, 1, 44)
        a = turns * 15 + i
        for z in (0.72, 1.38):
            foot = V(x, 0.1, z)
            spine = foot + (top - foot) * turns[:, None] + np.column_stack([np.cos(a), np.zeros(44), np.sin(a)]) * 0.07
            q, al, wh = leaves(spine + g.normal(0, 0.04, (44, 3)), g.uniform(0.15, 0.24, 44) * (1.1 - 0.4 * turns), norm(np.column_stack([np.cos(a), np.full(44, 0.7), np.sin(a)])), OVAL, seed + i * 2, 0.5)
            m.add(q, "leaf", mixed(hexcol(0x3E6238), hexcol(0x93AF62), 0.3 + 0.6 * al), wear=al, glow=0.55, sway=0.3, phase=i / 5, shade=0.75)
    m.add(rod(V(-2.15, 1.83, 1.05), V(2.1, 1.80, 1.05), 0.014, 5), "wood", cane)
    basket = box(0.30, 0.16, 0.22, 0.05).at((2.45, 0.08, -0.55))
    m.add(basket, "wood", twine, shade=0.9)
    m.save(ao=False)


KEEP = [(-4, 132, 26), (152, 44, 26), (-106, -196, 19), (92, 6, 11), (-34, 112, 12), (26, 104, 12), (-30, 150, 11), (34, 146, 11), (-176, -30, 12),
        (50, -38, 8), (122, -16, 6), (-133, -28, 9), (-86, 112, 14), (30, 84, 9), (15, 224, 24), (-318, -262, 30), (236, -336, 11)]


def sow(L, keep=KEEP):
    """where they grow: silver grass in drifts over the meadows and along the coast, creepers on the edges of cliffs, ferns in the
    groves, hydrangeas and irises where people walk and live"""
    X, Z, smooth = L.X, L.Z, land.smooth
    s = L.slope()
    above = smooth(1.6, 4.2, L.h)
    meadow = above * (1 - smooth(0.55, 1.05, s))
    edge = smooth(0.35, 0.9, s) * (1 - smooth(1.5, 2.2, s))
    groves = smooth(0.52, 0.72, 0.5 + 0.5 * fbm_a(X, Z, 0.02, 3, 61))
    inland = ndimage.distance_transform_edt(L.h > 0.0) * L.cell
    near_path = ndimage.distance_transform_edt(L.path < 0.35) * L.cell
    patch = lambda size, seed, lo=0.52, hi=0.66: smooth(lo, hi, 0.5 + 0.5 * fbm_a(X, Z, size, 3, seed))
    close = [(x, z, q * 0.72) for x, z, q in keep]
    L.scatter("pampas", 2.3, meadow * (0.75 * patch(0.024, 83) * (1 - 0.7 * groves) + 0.20 * smooth(28, 8, inland) * patch(0.05, 84, 0.42, 0.6)), seed=11,
              scale=(0.75, 1.25), variants=3, sink=0.02, lean=0.05, avoid=close, keep_off_path=1.5)
    L.scatter("creeper", 5.5, above * edge * 0.30 * (L.h > 4), seed=12, scale=(0.7, 1.3), variants=3, sink=0.12, align=0.7, avoid=close, keep_off_path=2.4)
    L.scatter("fern", 2.6, above * (0.36 * groves * meadow + 0.10 * edge) * patch(0.06, 85, 0.40, 0.60), seed=13, scale=(0.8, 1.5), variants=2, sink=0.03, align=0.4,
              avoid=close, keep_off_path=1.4)
    lived_in = np.maximum(smooth(78, 46, np.hypot(X, Z - 142)), smooth(26, 14, np.hypot(X + 172, Z + 32)))
    L.scatter("hydrangea", 2.4, meadow * lived_in * smooth(1.9, 2.5, near_path) * smooth(8.0, 4.0, near_path) * patch(0.055, 86, 0.46, 0.60) * 0.72, seed=14,
              scale=(0.8, 1.25), variants=3, sink=0.04, avoid=[(-4, 132, 13), (15, 224, 20), (-34, 112, 7.5), (26, 104, 7.5), (-30, 150, 7.5), (34, 146, 7.5)], keep_off_path=1.6)
    L.scatter("iris", 1.7, meadow * smooth(1.3, 1.7, near_path) * smooth(5.0, 2.4, near_path) * patch(0.045, 87, 0.50, 0.62) * 0.5, seed=15,
              scale=(0.8, 1.2), variants=2, sink=0.02, avoid=close[1:], keep_off_path=1.2)


def sow_again(name="isles"):
    """onto the baked land: only its lists change"""
    folder = os.path.join(land.OUT, name)
    info = json.load(open(os.path.join(folder, "info.json")))
    n, m = info["size"], info["mask"]
    L = land.Land(name, span=info["span"], size=n)
    L.h = (np.fromfile(os.path.join(folder, "height.u16"), "<u2").reshape(n, n) / 65535 * (info["high"] - info["low"]) + info["low"]).astype(land.F)
    mask = np.fromfile(os.path.join(folder, "mask.rgba8"), "u1").reshape(m, m, 4)
    L.path = np.clip(ndimage.zoom(mask[..., 0] / 255.0, n / m, order=1), 0, 1)[:n, :n].astype(land.F)
    sow(L)
    rows = np.fromfile(os.path.join(folder, "lists.f32"), "<f4")
    old = {k: rows[at:at + count * 8].reshape(-1, 8) for k, (at, count) in info["lists"].items() if k not in L.lists}
    info["lists"], at = {}, 0
    with open(os.path.join(folder, "lists.f32"), "wb") as f:
        for k, v in {**old, **L.lists}.items():
            v.astype("<f4").tofile(f)
            info["lists"][k] = [at, len(v)]
            at += v.size
    json.dump(info, open(os.path.join(folder, "info.json"), "w"), ensure_ascii=False)


ALL = {
    "pampas": lambda: [pampas("pampas_0", 41, 1.75, 9), pampas("pampas_1", 42, 1.45, 6), pampas("pampas_2", 43, 2.0, 11)],
    "creeper": lambda: [creeper("pine_creeper_0", 51, 1.55), creeper("pine_creeper_1", 52, 1.2), creeper("pine_creeper_2", 53, 1.9)],
    "hydrangea": lambda: [hydrangea("hydrangea_0", 61, (0x6F7FC4, 0x7C78BE, 0x90A2D6)), hydrangea("hydrangea_1", 62, (0x8C7CC0, 0xA79AD0, 0x7C78BE), 0.72), hydrangea("hydrangea_2", 63, (0xD8DCE0, 0xB9C6DE, 0xE4E2D6), 0.55)],
    "iris": lambda: [iris("iris_0", 66), iris("iris_1", 67, 0x7E86C2)],
    "garden": garden,
}

if __name__ == "__main__":
    for k in sys.argv[1:] or ALL:
        sow_again() if k == "sow" else ALL[k]()
