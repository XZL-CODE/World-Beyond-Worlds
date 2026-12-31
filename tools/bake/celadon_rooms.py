"""World 2, Celadon Valley, from within: what one finds in the bamboo houses, the mill and behind Su's workshop (see home.py).

The houses themselves are in celadon_props.py; each hands over its Home, and these functions furnish the room. The same numbers hold on both
sides of a wall: x to the right of whoever looks at the front from outside, y up, z towards them. What moves is a model of its own here:

    python3 tools/bake/celadon_rooms.py [mill_gear mill_stone dye_cloth]"""
import sys

import numpy as np

import furniture as F
import home
import trifles as T
from celadon_props import AXLE, W, cane, cells, cobbled, culm, dyed, paper_window, pot, round_beam, river_lantern, stool, tie, weave
from isles_buildings import PI, At, basket as reed_basket, block, box, crate, dapple, gable, panel, rubble, sheet, tone
from kit import C, TAU, V, Model, curve, extrude, hexcol, icosphere, lathe, rod, sphere, tube


SAND, FLOUR, GRAIN = map(hexcol, (0xCDA873, 0xE9E3D2, 0xC09A4C))


# ---------------------------------------------------------------- shared by the houses


def roof_skin(at, skin):
    """how high the thatch of a hood lies over any place of the house. at: the frame the hood was drawn in, seen from the house; skin: what hood() gives back"""
    from scipy.interpolate import LinearNDInterpolator
    P = skin.reshape(-1, 3) + V(*at)
    _, i = np.unique(np.round(P[:, [0, 2]], 3), axis=0, return_index=True)
    f = LinearNDInterpolator(P[i][:, [0, 2]], P[i][:, 1])
    return lambda x, z: np.nan_to_num(f(x, z), nan=99.0)


def thatch_within(r, hx, hz, a, top, wall, rng, skin, rafters=0.62):
    """the inside of a hipped thatch: straw between rafters of smoked bamboo. a: half the ridge, top: its height, wall: height at the walls.
    Returns the height of this ceiling at any place"""
    def high(x, z):
        x, z = np.asarray(x, float), np.asarray(z, float)
        t = np.maximum(np.abs(z) / hz, np.clip((np.abs(x) - a) / (hx - a), 0, None))
        return np.minimum(top + (wall - top) * t, skin(x, z) - 0.10)
    X, Z = np.meshgrid(np.linspace(-hx, hx, 33), np.linspace(-hz, hz, 25))
    q = np.stack([X, high(X, Z), Z], -1)
    straw = dapple(W.thatch * 0.72, 0.35, 0.5, 2.0, W.smoked)
    r.add(sheet(q, (0, -1, 0), np.stack([np.abs(Z) * 1.3, X * 1.3], -1)), "wood", lambda p: straw(p) * (0.8 + 0.25 * np.sin(p[:, :1] * 41) * np.sin(p[:, 2:] * 23)))
    block(r.m, sheet(q[::4, ::4], (0, -1, 0)).rot_y(r.yaw).at(r.p), both=True)
    pole = lambda A, B, rr, c: r.add(tube([V(x, high(x, z) - rr - 0.01, z) for x, z in (V(*A) + (V(*B) - V(*A)) * t for t in np.linspace(0, 1, 5))], rr, 6), "paint", tone(rng, c, 0.2), wear=0.7)
    for k in (-1, 1):
        for i in range(n := round(2 * hx / rafters)):
            x = -hx + (i + 0.5) * 2 * hx / n
            pole((np.clip(x, -a, a), 0), (x, k * hz), 0.038, W.dark_cane * 1.4)
        for i in range(1, m := round(2 * hz / rafters)):
            z = -hz + i * 2 * hz / m
            pole((k * a, 0), (k * hx, z), 0.034, W.dark_cane * 1.4)
        for t in (0.3, 0.55, 0.8):                       # laths the straw is tied to
            e = a + (hx - a) * t
            for A, B in (((-e, k * hz * t), (e, k * hz * t)), ((k * e, -hz * t), (k * e, hz * t))):
                pole(A, B, 0.018, W.dark_cane * 1.7)
    culm(r, (-a - 0.1, top - 0.12, 0), (a + 0.1, top - 0.12, 0), 0.07, rng, W.dark_cane * 1.3)
    return high


def inner_walls(r, hx, hz, foot, wall, high, openings, rng, thick=0.16, color=W.split, size=0.17, post=W.old_cane, lime=None):
    """bamboo walls from within, up to where the roof lies. openings: (side, 'win' | 'door', x, y above the floor, w, h) as seen from outside.
    lime: with a colour they are coated with it instead of bare mats"""
    for name, (s, half) in home.sides(r, hx, hz).items():
        mine = [o[1:] for o in openings if o[0] == name]
        w = s.sub((0, 0, -thick), PI)                    # looks into the room; its x runs the other way
        half -= thick
        def cover(x, w=w):
            q = w.point((x, 0, 0)) - r.p                 # back into the axes of the room, which may stand turned in the model
            c, d = np.cos(r.yaw), np.sin(r.yaw)
            return float(high(c * q[0] - d * q[2], d * q[0] + c * q[2]))
        holes = [(-x - ww / 2, foot + y, -x + ww / 2, foot + y + h) for _, x, y, ww, h in mine]
        if lime is None:
            weave(w, (-half, half), (foot, max(cover(x) for x in np.linspace(-half, half, 21))), rng, size, holes, color, top=cover)
        else:
            w.add(panel((-half, half), (foot, wall - 0.25), holes, bare=range(len(holes)), step=0.35), "plaster", lime)
            w.add(gable((-half, half), wall - 0.25, cover, 0.3), "plaster", lime)
        for (what, *_), (x0, y0, x1, y1) in zip(mine, holes):
            for a, b, n in (((x0, y0), (x1, y0), (0, 1, 0)), ((x0, y1), (x1, y1), (0, -1, 0)), ((x0, y0), (x0, y1), (1, 0, 0)), ((x1, y0), (x1, y1), (-1, 0, 0))):
                if what == "win" or n[1]:
                    w.add(sheet([[(*a, 0), (*b, 0)], [(*a, 0.07 - thick), (*b, 0.07 - thick)]], n), "wood", W.post * 0.8)
            for x in (x0 - 0.02, x1 + 0.02):
                w.add(box(0.08, y1 - y0 + 0.12, 0.05).move(x, (y0 + y1) / 2, 0.012), "wood", tone(rng, W.post))
            w.add(box(x1 - x0 + 0.2, 0.08, 0.055).move((x0 + x1) / 2, y1 + 0.03, 0.012), "wood", tone(rng, W.post))
            if what == "win":
                w.add(box(x1 - x0 + 0.26, 0.045, 0.17).move((x0 + x1) / 2, y0 - 0.02, 0.05), "wood", tone(rng, W.plank))
        free = lambda x: all(not (a - 0.12 < x < c + 0.12) for a, _, c, _ in holes)
        for x in [-half + 0.04, half - 0.04] + [x for x in np.linspace(-half, half, max(2, round(2 * half / 1.3)) + 1)[1:-1] if free(x)]:
            culm(w, (x, foot, 0.03), (x, cover(x) - 0.02, 0.03), 0.045, rng, post, step=0.38)
        level = min(cover(-half + 0.1), cover(0), wall) - 0.06
        culm(w, (-half, level, 0.05), (half, level, 0.05), 0.045, rng, post)
        cut = sorted([(a, c) for (what, *_), (a, _, c, _) in zip(mine, holes) if what == "door"]) + [(half, half)]
        x = -half
        for a, c in cut:
            if a - x > 0.1:
                culm(w, (x, foot + 0.05, 0.03), (a, foot + 0.05, 0.03), 0.04, rng, post)
            x = c


def slides(H, s, x, y, w, h, rng, tag="", leaves=2, glow=0.2, zs=(-0.05, -0.10), lower=0.34, sill=True, way=None):
    """a door of sliding screens, paper over woven cane, that run into the hollow of the wall. leaves=1: one screen that goes to the side `way`"""
    for i in range(leaves):
        k = way if leaves == 1 else (-1, 1)[i]
        ww = w / leaves + 0.02
        l = H.leaf(s.sub((x + (k * w / 4 if leaves == 2 else 0), y, zs[i])), tag + ("" if i == 0 else "_b"), 0.0, (k * (ww - 0.07), 0, 0))
        l.add(sheet([[(-ww / 2, h * lower, 0), (ww / 2, h * lower, 0)], [(-ww / 2, h, 0), (ww / 2, h, 0)]], (0, 0, 1)), "paper", W.paper, glow=glow, phase=rng.uniform())
        for t in (0, PI):
            weave(l.sub((0, 0, 0), t), (-ww / 2, ww / 2), (0.04, h * lower), rng, 0.09, color=W.split * 0.8)
        for e in (-1, 1):
            l.add(box(0.05, h, 0.036).move(e * (ww / 2 - 0.025), h / 2, 0), "wood", W.cypress)
        for e in (0.02, lower, 0.985):
            l.add(box(ww, 0.05, 0.036).move(0, h * e, 0), "wood", W.cypress)
        for j in range(1, 4):
            l.add(box(ww, 0.016, 0.026).move(0, h * (lower + (1 - lower) * j / 4), 0), "wood", W.cypress)
        for e in np.linspace(-0.5, 0.5, 4)[1:-1]:
            l.add(box(0.016, h * (1 - lower), 0.026).move(e * ww, h * (1 + lower) / 2, 0), "wood", W.cypress)
        for z in (-1, 1):                                # a hollow for the fingers
            l.add(lathe([(0, 0), (0.028, 0), (0.034, 0.006), (0.036, 0)][::-1], 10).rot_x(z * PI / 2).move(-k * (ww / 2 - 0.10), h * 0.47, z * 0.012), "metal", C.iron * 2, wear=0.7)


def cushion_seat(r, at, yaw, rng, color, name):
    T.cushion(r.sub(at, yaw), rng, 0.25, 0.09, color, trim=W.pale)
    r.mark(name, V(*at) + V(0, 0.09, 0), yaw)


# ---------------------------------------------------------------- where a family lives


def clay_animals(at, rng):
    """a row of clay beasts a child has made: two buffalo, one better than the other, and four with something on their backs"""
    clay = W.earth * 0.9
    for i, (x, s, horns, humps) in enumerate(((-0.42, 0.8, 1, 0), (-0.24, 1.0, 1, 0), (0.0, 1.0, 0, 1), (0.16, 0.94, 0, 1), (0.31, 0.88, 0, 1), (0.44, 0.58, 0, 1))):
        q = At(at.m, at.point((x, 0, rng.uniform(-0.015, 0.02))), at.yaw + rng.uniform(-0.25, 0.25) + 0.3, 0.92 * s)
        c = tone(rng, clay if i % 2 else clay * 1.15, 0.12)
        tall = 0.055 if horns else 0.085
        q.add(sphere(0.045, 9, 6).scale(1.35, 0.82, 0.8).move(0, tall + 0.015, 0), "paint", c, wear=0.9)
        for a in (-1, 1):
            for b in (-1, 1):
                q.add(tube([(a * 0.035, 0, b * 0.02), (a * 0.034, tall, b * 0.017)], [0.010, 0.013], 5), "paint", c, wear=0.9)
        if horns:
            q.add(sphere(0.024, 8, 5).scale(1.2, 0.9, 0.9).move(0.072, tall + 0.022, 0), "paint", c, wear=0.9)
            for b in (-1, 1):
                q.add(tube(curve([(0.072, tall + 0.038, b * 0.012), (0.062, tall + 0.052, b * 0.045), (0.045, tall + 0.075, b * 0.05)], 3), lambda t: 0.007 - 0.004 * t, 5), "paint", c * 0.6)
        else:
            q.add(tube(curve([(0.045, tall + 0.015, 0), (0.078, tall + 0.02, 0), (0.088, tall + 0.075, 0)], 3), 0.011, 6), "paint", c, wear=0.9)
            q.add(sphere(0.017, 7, 5).scale(1.5, 0.9, 0.9).move(0.10, tall + 0.082, 0), "paint", c, wear=0.9)
            for e in (-0.018, 0.02):
                q.add(sphere(0.021, 7, 5).scale(0.9, 1.3, 0.8).move(e, tall + 0.052, 0), "paint", c, wear=0.9)


def family_room(H, F0, high, rng, hx, hz):
    """bamboo_house_a: the kettle over the fire, a loom by the window, two beds. In the valley two households live in houses of this kind"""
    r = H.r
    Y = F0 + 0.022
    ix, iz = hx - 0.16, hz - 0.16
    # the fire in the middle, under the smoke-black beams
    f = r.sub((0.50, Y, -0.35))
    up = 2.92
    e = 1.75
    for z in (-0.35,):
        round_beam(r, (-e, F0 + up + 0.05, z), (e, F0 + up + 0.05, z), 0.07, rng, W.smoked, bow=0.02)
    F.hearth(f, rng, 0.95, up, light=0.8)
    T.bowls(f.sub((-0.62, 0, 0.42)), rng, 3)
    q = f.sub((0.70, 0, 0.30))                            # a tray by the fire: cups and a plate
    T.tray(q, 0.40, 0.28)
    T.teapot(q.sub((-0.09, 0.012, 0.0)))
    for x, z in ((0.07, 0.06), (0.13, -0.05)):
        T.cup(q.sub((x, 0.012, z)), fill=V(0.22, 0.17, 0.05))
    cushion_seat(r, (0.50, Y, 0.48), PI, rng, W.indigo * 1.2, "seat_1")
    T.cushion(r.sub((-0.32, Y, -0.42), 0.4), rng, 0.24, 0.08, W.faded, trim=W.pale)
    # the loom, where the light is best
    l = r.sub((2.02, Y, 0.92), -PI / 2)
    F.loom(l, rng, weave=(W.indigo, W.pale, W.celadon, W.faded), warp=W.paper)
    r.mark("look_1", (1.55, F0, 0.92), PI / 2)
    T.wool_basket(r.sub((2.55, Y, 0.10)), rng, colors=(W.indigo, W.faded, W.pale, W.celadon, W.paper), escaped=False)
    # two beds side by side
    for i, (x, c) in enumerate(((-1.45, (W.indigo, W.faded, W.pale, W.celadon)), (-2.42, (W.faded, W.pale, W.lime, W.indigo * 1.3)))):
        F.bed(r.sub((x, Y, -iz + 0.03)), rng, 0.84, 1.75, 0.38, W.cypress * 1.3, c, W.lime)
    r.mark("bed_1", (-1.45, Y + 0.45, -0.95), 0.0)
    r.mark("look_3", (-2.35, F0, 0.12), PI)
    reed_basket(r.sub((-2.62, Y, 0.32)), 0.18, 0.24, rng)
    # what hangs and stands by the door
    T.pegs(r.sub((-ix + 0.05, F0 + 1.62, 1.12), PI / 2), rng, ("cape", None), 0.55, W.post)
    T.straw_hat(r.sub((-ix + 0.14, F0 + 1.63, 0.845), PI / 2), rng, band=W.indigo)
    T.shoes(r.sub((-1.98, Y, iz - 0.14), PI), rng, ("clogs", "small"), 0.24, colors=(W.earth, W.indigo, W.smoked))
    pot(r.sub((-2.62, Y, 1.52)), "jar", 0.21, rng, "celadon", seg=16, wear=0.35)
    r.post((-2.62, Y, 1.52), 0.2, 0.36)
    # the back wall: a low chest under the window with the clay animals, a shelf with the household's bowls
    c = r.sub((1.52, Y, -iz + 0.03))
    F.chest(c, rng, 0.95, 0.46, 0.42, W.plank, C.iron * 2)
    s = r.sub((1.45, F0 + 0.75 + 0.012, -iz + 0.085))      # on the sill
    s.add(box(1.14, 0.022, 0.16).move(0, -0.004, 0.02), "wood", tone(rng, W.plank))
    clay_animals(s.sub((0, 0.008, 0.025)), rng)
    r.mark("look_2", (1.35, F0, -1.12), PI)
    for x in (-1.9, 1.9):                                # ties across the room; in Weiniang's house an oar lies on them
        round_beam(r, (x, F0 + 2.0, -hz + 0.1), (x, F0 + 2.0, hz - 0.1), 0.06, rng, W.dark_cane * 1.3)
    r.mark("ties", (0.0, F0 + 2.10, 0.75), 0.0)
    F.shelf(r.sub((0.22, Y, -iz + 0.03)), rng, 0.9, 1.22, 4, ("jars", "baskets", "bowls", "bowls"), 0.27, W.plank)
    T.bottles(r.sub((0.22, Y + 1.235, -iz + 0.15)), rng, 3, 0.2, colors=(W.celadon, W.glaze, W.white))
    j = r.sub((2.52, Y, -iz + 0.32))
    pot(j, "jar", 0.24, rng, "blue", seg=18, wear=0.3)
    j.add(lathe([(0, 0), (0.17, 0), (0.17, 0.03), (0, 0.035)], 14).move(0, 0.42, 0), "wood", W.post)
    j.post((0, 0, 0), 0.24, 0.45)
    # food under the rafters, out of reach of the hens
    T.drying(r, (-1.35, F0 + 2.32, -0.95), (1.35, F0 + 2.32, -0.95), rng, ("corn", "herbs", "garlic", "corn", "herbs", "garlic"))
    for x in (-1.28, 1.28):
        r.add(rod((x, F0 + 2.31, -0.95), (x, float(high(x, -0.95)) + 0.01, -0.95), 0.006, 4), "rope", C.cord)
    # bamboo tubes that answer when touched
    b = r.sub((-2.45, F0 + 1.95, 0.62))
    T.wind_bells(b, rng, "tubes", 0.05, W.cane)
    cane(r, (-ix, F0 + 1.96, 0.62), (-2.36, F0 + 1.96, 0.62), 0.018, rng, W.old_cane)
    r.mark("play_n_chime_1", (-2.35, F0, 0.62), -PI / 2)
    r.add(rod((1.30, F0 + 2.03, 1.05), (1.30, float(high(1.30, 1.05)) + 0.01, 1.05), 0.006, 4), "rope", C.cord)
    river_lantern(r.sub((1.30, F0 + 2.05, 1.05)), rng, 0.15, 0.24, 0.9, 5.0, drop=0.5)
    home.daylight(r, (-0.7, F0 + 1.15, 1.0), 1.25, 5.5)
    r.m.inside(r.point((0, F0 - 0.2, 0)), (2 * ix + 0.05, 4.6, 2 * iz + 0.05))


# ---------------------------------------------------------------- the dyer


HAND = [(-0.030, 0.0), (0.028, 0.0), (0.034, 0.030), (0.056, 0.052), (0.050, 0.062), (0.030, 0.050), (0.030, 0.098), (0.019, 0.100), (0.016, 0.060), (0.010, 0.060), (0.009, 0.112), (-0.003, 0.112),
        (-0.004, 0.060), (-0.010, 0.060), (-0.013, 0.104), (-0.024, 0.102), (-0.022, 0.056), (-0.028, 0.054), (-0.036, 0.084), (-0.046, 0.080), (-0.038, 0.030)]


def dye_room(H, F0, high, rng, hx, hz):
    """bamboo_house_b: a warm vat in the middle, blue on everything, a line of cloths under the roof, a bed in the corner"""
    r = H.r
    Y = F0 + 0.022
    ix, iz = hx - 0.16, hz - 0.16
    # the vat: indigo has to be kept as warm as a hand, so it stands in a clay hearth with a small fire under it
    v = r.sub((0.72, Y, -0.42))
    clay = dapple(W.earth * 1.1, 0.3, 0.5, 2.0, W.indigo * 0.5)
    v.add(lathe([(0.60, 0), (0.60, 0.30), (0.55, 0.42), (0.47, 0.46), (0.43, 0.46)], 26, 0.7), "paint", clay, wear=0.9)
    v.add(lathe([(0.43, 0.44), (0.47, 0.50), (0.50, 0.60), (0.47, 0.62), (0.44, 0.60), (0.42, 0.50)], 26, 0.7), "paint", dapple(W.glaze * 0.6, 0.3, 0.4, 1.0, W.indigo * 0.4), wear=0.3)
    v.add(lathe([(0.45, 0.555), (0.3, 0.555), (0, 0.555)], 26), "paint", lambda p: V(0.010, 0.020, 0.055) + V(0.05, 0.09, 0.14) * np.clip(np.sin(np.hypot(p[:, 0], p[:, 2]) * 40), 0, 1)[:, None])
    for i in range(16):                                   # its froth, which dyers call the flower
        a, q = rng.uniform(0, TAU), rng.uniform(0.18, 0.38)
        v.add(icosphere(1).scale(*(rng.uniform(0.02, 0.045, 1).repeat(3) * [1, 0.35, 1])).move(np.cos(a) * q, 0.557, np.sin(a) * q), "paint", tone(rng, V(0.10, 0.17, 0.36), 0.3))
    k = v.sub((0, 0, 0), 0.35)
    k.add(box(0.26, 0.2, 0.06).move(0, 0.13, 0.575), "paint", W.dark)
    F.embers(k.sub((0, 0.03, 0.62)), rng, 0.09, 0.10, 0.75, 3.5)
    for s in (-1, 1):
        k.add(box(0.07, 0.24, 0.12, 0.013).move(s * 0.17, 0.12, 0.585), "stone", W.earth * 1.2)
    k.add(box(0.44, 0.07, 0.12, 0.013).move(0, 0.27, 0.575), "stone", W.earth * 1.1)
    v.post((0, 0, 0), 0.60, 0.62)
    for i in range(4):
        r.add(tube([(0.20 + 0.07 * i, Y + 0.035 + 0.03 * (i % 2), 0.52), (0.06 + 0.08 * i, Y + 0.035 + 0.02 * (i % 2), 0.86)], 0.027, 6), "bark", tone(rng, W.post))
    # the pole over it with a line and a wheel: whoever pulls lets the cloth down
    top = F0 + 2.36
    round_beam(r, (0.72, top + 0.07, -1.45), (0.72, top + 0.07, 1.45), 0.055, rng, W.smoked)
    v.add(lathe([(0.0, -0.02), (0.075, -0.02), (0.055, 0), (0.075, 0.02), (0, 0.02)], 14).rot_z(PI / 2).move(0, top - Y - 0.07, 0), "wood", W.cypress)
    v.add(tube([(0.0, top - Y - 0.0, 0.07), (0.02, top - Y - 0.55, 0.55), (0.0, 1.02, 0.78)], 0.008, 5), "rope", W.cord)
    v.add(box(0.05, 0.06, 0.05).move(0, 1.0, 0.78), "wood", W.cypress)
    r.mark("dip", v.point((0, top - Y - 0.14, 0)) * [-1, 1, -1], 0.0)
    r.mark("play_splash_1", (0.80, F0, 0.42), PI)
    # the bed, with a blue nobody else in the village can afford
    F.bed(r.sub((-1.66, Y, -iz + 0.03)), rng, 0.86, 1.8, 0.36, W.cypress * 1.2, (W.indigo * 0.8, W.indigo * 1.3, W.faded, W.indigo), W.pale)
    r.mark("bed_1", (-1.66, Y + 0.43, -0.92), 0.0)
    T.shoes(r.sub((-1.95, Y, 0.30), PI / 2), rng, ("clogs",), 0.2, colors=(W.indigo, W.indigo, W.smoked))
    # finished work on the shelf
    blues = (W.indigo * 0.6, W.indigo, W.faded, W.pale, W.indigo * 1.4)
    F.shelf(r.sub((1.52, Y, -iz + 0.03)), rng, 1.1, 1.5, 4, ("cloth", "cloth", "cloth", "jars"), 0.32, W.plank, colors=blues)
    T.books(r.sub((1.30, Y + 1.515, -iz + 0.17)), rng, 3, colors=(W.indigo, W.faded))
    F.folded(r.sub((1.78, Y + 1.515, -iz + 0.17)), rng, 0.34, 0.14, 0.24, 0, 0, 0, W.indigo * 1.2)
    # the days, dyed: a strip for each, on a cord along the wall
    w = r.sub((ix - 0.02, F0 + 1.52, 0.72), -PI / 2)
    w.add(tube([(-0.78, 0.02, 0.035), (0, 0.0, 0.035), (0.78, 0.02, 0.035)], 0.005, 4), "rope", W.cord)
    sky = [W.pale * 0.95, W.faded, W.indigo * 1.7, W.pale * 0.6, W.indigo, W.faded * 1.25, W.indigo * 0.55, W.pale * 1.1, W.faded * 0.75, W.indigo * 1.25, W.pale * 0.8, W.celadon]
    for i, c in enumerate(sky):
        x = -0.70 + i * 0.127
        l = 0.40 + 0.05 * np.sin(i * 2.3)
        w.add(sheet([[(x - 0.045, -l * t, 0.03 + 0.012 * np.sin(t * 5 + i)), (x + 0.045, -l * t, 0.03 + 0.012 * np.sin(t * 5 + i + 0.6))] for t in np.linspace(0, 1, 6)], (0, 0, 1)), "cloth", c)
        w.add(box(0.03, 0.055, 0.004).move(x, 0.0, 0.045), "paint", W.paper)
        w.add(box(0.012, 0.03, 0.002).move(x, 0.0, 0.049), "paint", W.smoked * 0.5)
    r.mark("look_1", (ix - 0.62, F0, 0.75), PI / 2)
    # hands beside the door, from low to high
    d = r.sub((0.10, F0, iz - 0.004), PI)
    for i, (x, y, s) in enumerate(((0.10, 0.52, 0.55), (-0.06, 0.66, 0.62), (0.09, 0.81, 0.70), (-0.05, 0.95, 0.78), (0.08, 1.10, 0.86), (-0.06, 1.26, 0.95), (0.06, 1.43, 1.02))):
        p = extrude(HAND, 0.004).scale(s * (1 if i % 2 else -1), s, 1)
        if i % 2 == 0:
            p.idx = p.idx[:, ::-1]
        d.add(p.rot_z(rng.uniform(-0.18, 0.18)).move(x, y, 0.004), "paint", W.indigo * (0.55 if i == 6 else 1.0 + 0.12 * (6 - i)), wear=0.0 if i == 6 else 0.8)
    r.mark("look_2", (0.12, F0, 1.18), 0.0)
    r.add(lathe([(0.43, 0.0), (0.60, 0.0)][::-1], 32).rot_x(-PI / 2).move(1.12, F0 + 1.05, hz - 0.075), "wood", W.post * 0.8)     # behind the square hole a round one
    # under the round window: a low bench with bowls of colour, baskets of leaves
    b = r.sub((1.30, Y, iz - 0.22), PI)
    F.long_bench(b, rng, 1.2, 0.30, 0.42, W.plank)
    for i, c in enumerate((W.indigo * 0.35, W.faded, V(0.10, 0.17, 0.10))):
        q = b.sub((-0.36 + 0.30 * i, 0.425, 0))
        pot(q, "bowl", 0.10, rng, "white", seg=14, wear=0.3)
        q.add(lathe([(0.082, 0.055), (0, 0.055)], 14), "paint", c)
    T.brush(b, (0.48, 0.43, 0.05), (0.30, 0.50, -0.05), 0.012)
    k = r.sub((-0.28, Y, -iz + 0.30))
    reed_basket(k, 0.24, 0.34, rng)
    for i in range(70):
        a, q = rng.uniform(0, TAU), 0.22 * np.sqrt(rng.uniform())
        k.add(icosphere(0).scale(0.045, 0.012, 0.022).rot_z(rng.uniform(-0.6, 0.6)).rot_y(rng.uniform(0, 6)).move(np.cos(a) * q, 0.31 + 0.08 * (1 - q / 0.22) + rng.uniform(0, 0.02), np.sin(a) * q), "leaf", tone(rng, W.moss_deep * 1.1, 0.35), glow=0.2)
    k.post((0, 0, 0), 0.24, 0.34)
    stool(r.sub((-0.35, Y, 0.12)), rng, 0.38)
    r.mark("seat_1", (-0.35, Y + 0.38, 0.12), PI / 2)
    # cloths over the poles, too high to brush against
    for z, pieces in ((-1.05, ((-1.25, W.indigo, 0.62), (-0.55, W.faded, 0.50))), (0.35, ((-1.35, W.pale, 0.48), (-0.62, W.indigo * 0.7, 0.60)))):
        y = F0 + 2.42
        culm(r, (-1.75, y, z), (0.70, y, z), 0.026, rng, W.old_cane, seg=6)
        for x, c, l in pieces:
            for side, ll in ((-1, l), (1, l * 0.8)):
                P = [[(x + u, y + 0.03 - t * ll, z + side * (0.03 + 0.03 * t) + 0.022 * np.sin(u * 17 + x) * t) for u in np.linspace(-0.27, 0.27, 9)] for t in np.linspace(0, 1, 6)]
                r.add(sheet(P, (0, 0, side)), "cloth", lambda p, c=c, y=y, ll=ll: dyed(p, y, ll, c))
    r.add(rod((-0.75, F0 + 2.34, 1.0), (-0.75, float(high(-0.75, 1.0)) + 0.01, 1.0), 0.006, 4), "rope", C.cord)
    river_lantern(r.sub((-0.75, F0 + 2.36, 1.0)), rng, 0.14, 0.22, 0.8, 5.0, drop=0.22)
    home.daylight(r, (-0.3, F0 + 1.15, 0.95), 1.3, 5.5)
    r.m.inside(r.point((0, F0 - 0.2, 0)), (2 * ix + 0.05, 3.9, 2 * iz + 0.05))


# ---------------------------------------------------------------- behind the workshop


def broom_(at, color=W.split):
    """a hand broom of rice straw and a pan of split bamboo"""
    at.add(tube([(0.0, 0.62, 0.02), (0.03, 0.26, 0.07)], 0.014, 6), "paint", W.old_cane)
    at.add(lathe([(0.018, 0), (0.05, -0.07), (0.085, -0.24), (0, -0.24)], 9, 2).scale(1.2, 1, 0.5).rot_x(-0.18).move(0.03, 0.27, 0.07), "rope", color)
    tie(at, (0.03, 0.24, 0.075), (0, 1, 0), 0.03, 0.03)


def mender_room(H, F0, y_at, rng, hx, z0, z1):
    """where Su sleeps: a long narrow room. On the wall rubbings of the marks under the bowls she has had in her hands, round a large empty sheet"""
    r = H.r
    Y = F0 + 0.022
    ix = hx - 0.16
    # the bed at the far end, a stove near the door
    F.bed(r.sub((-ix + 0.03, Y, z0 + 0.52), PI / 2), rng, 0.86, 1.8, 0.38, W.cypress * 1.3, (W.celadon, W.pale, W.faded, W.foam), W.lime)
    r.mark("bed_1", (-ix + 0.95, Y + 0.45, z0 + 0.52), PI / 2)
    T.shoes(r.sub((-ix + 1.10, Y, z0 + 1.16), PI * 0.98), rng, ("cloth",), 0.2, 0.18, (W.indigo, W.faded, W.smoked))
    F.cook_stove(r.sub((ix - 0.03, Y, z0 + 0.66), -PI / 2), rng, 0.95, 0.60, 0.58, W.lime * 0.85, up=3.2)
    # the rubbings: ink on thin paper, the marks left white
    w = r.sub((-0.02, 0, z0))
    signs = "山水米茶月酒"
    def slip(x, y, a, b):
        w.add(sheet([[(x + u * a / 2, y - b * v, 0.012 + 0.022 * v * v * (0.6 + 0.4 * np.sin(x * 9 + u * 3))) for u in np.linspace(-1, 1, 4)] for v in np.linspace(0, 1, 5)], (0, 0, 1)), "paint", tone(rng, W.paper * 1.05, 0.04))
        for k in (-1, 1):
            w.add(box(0.014, 0.014, 0.01).move(x + k * a * 0.4, y - 0.014, 0.022), "wood", W.cypress)
    slip(0.0, F0 + 2.12, 0.52, 0.84)
    for i, (x, y, a) in enumerate(((-0.40, 2.10, 0.20), (-0.39, 1.78, 0.19), (-0.40, 1.46, 0.20), (0.40, 2.12, 0.19), (0.39, 1.80, 0.20), (0.40, 1.47, 0.19))):
        slip(x, F0 + y, a, a * 1.15)
        c = w.sub((x, F0 + y - a * 0.58, 0.030))
        c.add(lathe([(0, 0), (a * 0.38, 0)][::-1], 18).rot_x(PI / 2), "paint", dapple(W.smoked * 0.30, 0.5, 0.08, i))
        if signs[i] in T.SIGNS:
            c.add(T.sign(signs[i], 0, 0, a * 0.40).move(0, 0, 0.004), "paint", W.paper)
    r.mark("look_1", (0.30, F0, z0 + 1.05), PI)
    # a low table under them, with the bowl she is working on and her good brushes
    t = r.sub((0.10, Y, z0 + 0.42))
    F.low_table(t, rng, 0.95, 0.50, 0.30, W.cypress * 1.3)
    pot(t.sub((0.24, 0.30, 0.02)), "bowl", 0.115, rng, "celadon", seg=20, seams=4)
    T.brush_pot(t.sub((-0.34, 0.30, -0.08)), rng, 6, W.white)
    for x, z in ((-0.02, 0.08), (0.06, 0.02), (-0.08, 0.0), (0.02, -0.08)):
        t.add(extrude([(0, 0), (0.05, 0.005), (0.035, 0.04), (0.008, 0.045)], 0.006).rot_x(-PI / 2).rot_y(x * 60).move(x, 0.306, z), "paint", W.celadon, wear=0.1)
    T.oil_lamp(t.sub((-0.20, 0.30, 0.12)), rng, W.bronze)
    cushion_seat(r, (0.10, Y, z0 + 0.98), PI, rng, W.faded, "seat_1")
    # finished bowls on a board under the inner window: each has a voice, and the gold changes it
    b = r.sub((0.46, F0 + 0.76, z1), PI)
    b.add(box(1.75, 0.04, 0.27, 0.013).move(0, -0.02, 0.135), "wood", W.plank)
    for x in (-0.72, 0.0, 0.72):
        b.add(tube([(x, -0.03, 0.22), (x, -0.30, 0.02)], 0.022, 6), "wood", W.post)
    b.solid((0, -0.02, 0.13), (1.75, 0.08, 0.26))
    for i, (x, q, g, n) in enumerate(((0.62, 0.135, "blue", 3), (0.28, 0.12, "celadon", 4), (-0.02, 0.10, "white", 2), (-0.28, 0.085, "blue", 2), (-0.50, 0.07, "celadon", 1))):
        pot(b.sub((x, 0.0, 0.14)), "bowl", q, rng, g, seg=20, seams=n)
        r.mark("bowl_%d" % (i + 1), (0.46 - x, F0 + 0.76 + q * 0.75, z1 - 0.14), 0.0)
    b.add(tube([(-0.76, 0.012, 0.12), (-0.62, 0.012, 0.20)], 0.007, 6), "wood", W.split)
    r.mark("play_n_glass_1", (0.36, F0, z1 - 0.62), 0.0)
    # sand on the sill, sand on the floor, and it goes on running
    q = r.sub((1.52, Y, z0 + 0.10))
    sand = lambda p: SAND * (0.92 + 0.12 * np.sin(p[:, :1] * 90) * np.sin(p[:, 2:] * 70))
    q.add(lathe([(0.20, 0.0), (0.15, 0.022), (0.05, 0.088), (0, 0.105)], 18, 2).scale(1, 1, 0.8).move(0, 0, 0.08), "paint", sand)
    q.add(tube([(0, 1.05, 0.085), (0.002, 0.6, 0.085), (0, 0.09, 0.085)], [0.005, 0.0035, 0.003], 5), "paint", SAND)
    q.add(lathe([(0.09, 0.0), (0.04, 0.018), (0, 0.022)], 12, 2).scale(1.5, 1, 0.6).move(-0.06, 1.032, 0.035), "paint", SAND)
    broom_(r.sub((1.86, Y, z0 + 0.05)))
    r.mark("look_2", (1.52, F0, z0 + 0.85), PI)
    # clothes, a small chest, light
    T.robe(r.sub((-2.45, F0 + 1.86, z1 - 0.05), PI), rng, hexcol(0x5C7A84), W.pale, W.indigo, 0.95, 0.36)
    F.chest(r.sub((-1.55, Y, z1), PI), rng, 0.8, 0.42, 0.36, W.cypress * 1.3, W.bronze)
    river_lantern(r.sub((0.75, F0 + 2.62, z0 + 1.0)), rng, 0.15, 0.24, 1.0, 5.5, drop=0.40)
    cane(r, (0.75, F0 + 2.63, z0), (0.75, F0 + 2.63, z1), 0.022, rng, W.old_cane)
    home.daylight(r, (0.2, F0 + 1.5, z0 + 0.7), 1.0, 5.0, (0.92, 0.96, 0.90))
    r.m.inside(r.point((0, F0 - 0.2, (z0 + z1) / 2)), (2 * ix + 0.05, 4.4, z1 - z0 + 0.05))


# ---------------------------------------------------------------- the mill


GEAR = V(0.70, AXLE, 0.0)                                # where the wheel on the axle turns, and the shaft that carries the upper stone
SHAFT, COG, PIN = 0.32, 0.50, 0.17                       # its x; how far out the pegs of the wheel sit, and the staves of the pinion
STONE = 0.62


def mill_room(H, rng, x0, x1, hz, Y, S, T_, uz0, uz1, y_at, DX, DW, DH):
    """below: sacks, the bin, the miller's scales; above, up a stair along the back wall: the stones, and a bed beside them"""
    r = H.r
    ix0, ix1, iz = x0 + 0.40, x1 - 0.40, hz - 0.40        # inside the stone walls
    U = S + 0.15                                          # the upper floor
    E = -1.35                                             # where it ends: over the door the house is open to the roof
    # stone walls from within
    for o, yaw, l in (((ix1, iz), PI, ix1 - ix0), ((ix0, -iz), 0, ix1 - ix0), ((ix0, iz), PI / 2, 2 * iz), ((ix1, -iz), -PI / 2, 2 * iz)):
        q = r.sub((o[0], 0, o[1]), yaw)                   # a frame in the left corner of each wall, looking into the room
        w0 = o[0] - DX                                    # the middle of the door, in the wall it is in
        for A, B in ((0, w0 - DW / 2 - 0.10), (w0 + DW / 2 + 0.10, l)) if yaw == PI else ((0, l),):
            p, col = rubble(rng, B - A, S - Y + 0.3, 0.52, W.stone * 1.02, 0.05)
            p.move(A, Y - 0.15, -0.045)
            q.add(p, "stone", col[:p.count] * (0.9 + 0.1 * np.clip((p.pos[:, 1:2] - Y) / 0.8, 0, 1)))
        if yaw == PI:
            for A, B in ((0, w0 - DW / 2 - 0.02), (w0 + DW / 2 + 0.02, l)):
                q.add(sheet([[(A, Y, -0.075), (B, Y, -0.075)], [(A, S, -0.075), (B, S, -0.075)]], (0, 0, 1)), "stone", W.stone_dark * 0.45)
            for k in (-1, 1):
                q.add(box(0.17, DH + 0.05, 0.16, 0.02).move(w0 + k * (DW / 2 + 0.085), Y + DH / 2, 0.0), "wood", tone(rng, W.cypress))
            q.add(box(DW + 0.55, 0.2, 0.2, 0.02).move(w0, Y + DH + 0.10, 0.0), "wood", W.cypress)
        else:
            q.add(sheet([[(0, Y, -0.075), (l, Y, -0.075)], [(0, S, -0.075), (l, S, -0.075)]], (0, 0, 1)), "stone", W.stone_dark * 0.45)
        q.add(box(l + 0.3, 0.05, 0.42, 0.0).move(l / 2, S - 0.02, -0.14), "wood", tone(rng, W.cypress))       # the plank on top
    for x, u in ((ix0, -1), (ix1, 1)):                   # nothing shines in where two walls meet
        for v in (-1, 1):
            r.add(box(0.26, S - Y, 0.26).move(x + u * 0.11, (S + Y) / 2, v * (iz + 0.11)), "stone", W.stone_dark * 0.7)
    # the window in the stone, over the scales
    q = r.sub((ix0 + 0.10, 0, -0.4), PI / 2)
    paper_window(q, 0, 1.30, 0.7, 0.6, rng, 0.8)
    # floor: flags below, boards above
    cobbled(r, ix0 - 0.05, ix1 + 0.05, -iz - 0.05, iz + 0.05, Y + 0.01, rng, 0.74, W.stone_light * 0.92)
    fz0, fz1, gz = uz0 + 0.15, uz1 - 0.15, iz + 0.06
    E2, sz = -0.95, -iz + 0.88                            # a notch in its edge for the head of the stair
    home.boards(r, E2, x1 - 0.15, fz0, fz1, U, rng, W.plank, 0.23, "z")
    home.boards(r, E, E2 - 0.003, sz, fz1, U, rng, W.plank, 0.21, "z")
    home.boards(r, E, E2 - 0.003, fz0, -iz, U, rng, W.plank, 0.21, "z")
    home.boards(r, x0 + 0.18, E - 0.003, gz, fz1, U, rng, W.plank, 0.23, "z")
    under = lambda a, b, c, d: r.add(sheet([[(a, U - 0.045, c), (b, U - 0.045, c)], [(a, U - 0.045, d), (b, U - 0.045, d)]], (0, -1, 0)), "wood", W.plank * 0.62)
    under(E2, x1 - 0.1, -iz - 0.1, fz1)
    under(E, E2, sz, fz1)
    under(x0 + 0.1, E, gz, fz1)
    r.solid(((E2 + x1) / 2, U - 0.06, (fz0 + fz1) / 2), (x1 - E2, 0.12, fz1 - fz0 + 0.2))
    r.solid(((E + E2) / 2, U - 0.06, (sz + fz1) / 2), (E2 - E, 0.12, fz1 - sz + 0.1))
    r.solid(((x0 + E) / 2, U - 0.06, (gz + fz1) / 2), (E - x0, 0.12, fz1 - gz + 0.1))
    round_beam(r, (E + 0.06, U - 0.14, sz), (E + 0.06, U - 0.14, gz + 0.1), 0.095, rng, W.cypress)
    for x in (-0.86, 0.70):
        round_beam(r, (x, U - 0.13, -iz - 0.1), (x, U - 0.13, iz + 0.1), 0.08, rng, W.post)
    round_beam(r, (ix0 - 0.1, U - 0.13, gz + 0.04), (E, U - 0.13, gz + 0.04), 0.085, rng, W.cypress)
    r.add(tube([(E + 0.06, Y, 0.75), (E + 0.06, U - 0.15, 0.75)], 0.09, 9), "wood", W.cypress)
    r.post((E + 0.06, Y, 0.75), 0.09, U - Y)
    s = r.sub((ix0 + 0.42, Y + 0.01, -iz + 0.46), -PI / 2)
    run = E2 - ix0 - 0.44
    home.flight(s, (0, 0, 0), U - Y - 0.01, run, 0.78, rng, W.plank)
    home.rail(r, [(E2, U, sz + 0.05), (E + 0.05, U, sz + 0.05), (E + 0.05, U, gz - 0.03)], rng, 0.86, W.cypress * 1.2)
    home.rail(r, [(E + 0.05, U, gz - 0.03), (x0 + 0.2, U, gz - 0.03)], rng, 0.86, W.cypress * 1.2)
    # the axle comes in, and a trestle holds its end
    ax = GEAR[0]
    r.add(tube([(x1 + 0.1, AXLE, 0), (ax - 0.14, AXLE, 0)], 0.10, 12), "wood", W.cypress)
    for z in (-1, 1):
        round_beam(r, (ax + 0.30, U, z * 0.46), (ax + 0.30, AXLE + 0.12, z * 0.12), 0.06, rng, W.cypress)
    r.add(box(0.14, 0.16, 0.36, 0.02).move(ax + 0.30, AXLE - 0.14, 0), "wood", W.cypress)
    r.solid((ax + 0.2, U + 0.9, 0), (0.75, 1.8, 0.95))
    top = AXLE + COG
    round_beam(r, (SHAFT, top + 0.32, uz0 + 0.1), (SHAFT, top + 0.32, uz1 - 0.1), 0.08, rng, W.cypress)
    r.add(box(0.24, 0.16, 0.26, 0.02).move(SHAFT, top + 0.25, 0), "wood", W.cypress * 1.2)
    # the stones stand in a tub on four stout legs
    q = r.sub((SHAFT, U, 0))
    q.add(lathe([(STONE + 0.10, 0.16), (STONE + 0.12, 0.17), (STONE + 0.12, 0.40), (STONE + 0.09, 0.40), (STONE + 0.08, 0.26), (0.0, 0.26)], 30, 0.5), "wood", W.plank * 0.95)
    for y in (0.20, 0.36):
        q.add(lathe([(STONE + 0.115, y - 0.016), (STONE + 0.135, y - 0.012), (STONE + 0.135, y + 0.012), (STONE + 0.115, y + 0.016)], 30, 0.5), "rope", W.cord * 0.8)
    q.add(lathe([(0, 0.26), (STONE, 0.26), (STONE, 0.42), (0, 0.42)], 30, 0.4), "stone", dapple(W.stone_light, 0.2, 0.4, 2.0))
    q.add(lathe([(STONE + 0.09, 0.262), (STONE - 0.01, 0.30)][::-1], 30), "paint", FLOUR)
    for a in np.arange(4) * PI / 2 + PI / 4:
        q.add(box(0.12, 0.17, 0.12).rot_y(a).move(np.cos(a) * 0.55, 0.085, np.sin(a) * 0.55), "wood", W.cypress)
    q.post((0, 0, 0), STONE + 0.12, 0.62)
    # a funnel on a stand feeds them; a shoe under it shakes the grain into the eye of the stone
    f = r.sub((SHAFT - 0.40, U, 0))
    for a in (-1, 1):
        for z in (-1, 1):
            f.add(tube([(a * 0.20 - 0.05, 0.60, z * 0.36), (a * 0.17 - 0.05, 1.08, z * 0.23)], 0.022, 6), "wood", W.post)
    for z in (-1, 1):
        f.add(box(0.60, 0.05, 0.05).move(-0.10, 0.60, z * 0.36), "wood", W.cypress)
        f.add(tube([(-0.38, 0, z * 0.36), (-0.38, 0.62, z * 0.36)], 0.028, 6), "wood", W.post)
        f.add(tube([(0.18, 0.40, z * 0.62), (0.18, 0.61, z * 0.38)], 0.022, 6), "wood", W.post)
    R4 = lambda k, y: [(a * k - 0.05, y, b * k) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    a, b = np.array(R4(0.28, 1.28)), np.array(R4(0.07, 0.86))
    for i in range(4):
        j = (i + 1) % 4
        out = (a[i] + a[j]) / 2 - V(-0.05, 1.28, 0)
        f.add(sheet([[b[i], b[j]], [a[i], a[j]]], out), "wood", tone(rng, W.plank))
        f.add(sheet([[b[i] - out * 0.05, b[j] - out * 0.05], [a[i] - out * 0.05, a[j] - out * 0.05]], -out), "wood", W.plank * 0.7)
    f.add(lathe([(0.24, 1.18), (0.12, 1.22), (0, 1.235)], 12, 2).move(-0.05, 0, 0), "paint", dapple(GRAIN, 0.35, 0.05))
    f.add(sheet([[(-0.12, 0.84, -0.06), (-0.12, 0.84, 0.06)], [(0.20, 0.72, -0.05), (0.20, 0.72, 0.05)]], (0, 1, 0)), "wood", W.plank * 1.1)
    f.add(box(0.33, 0.02, 0.13).rot_z(-0.36).move(0.04, 0.77, 0), "wood", W.plank * 0.9)
    r.mark("play_gears_1", (SHAFT - 1.0, U, 0.05), PI / 2)
    r.mark("dust", (SHAFT - 0.25, U + 0.5, 0.5), 0.0)
    r.mark("look_2", (0.0, U, -0.98), 0.0)
    # the flour goes down a square pipe into the bin
    q = r.sub((SHAFT, 0, 0.62))
    q.add(tube([(0, U + 0.24, 0.02), (0, U, 0.10), (0, Y + 1.02, 0.10)], 0.075, 4), "wood", W.plank)
    bx = r.sub((SHAFT, Y + 0.012, 0.80))
    bw, bd, bh = 0.92, 0.66, 0.68
    for a, b, c, d in ((0, bd / 2, bw, 0.04), (0, -bd / 2, bw, 0.04), (bw / 2, 0, 0.04, bd), (-bw / 2, 0, 0.04, bd)):
        bx.add(box(c, bh, d, 0.0, grain=0 if c > d else 2).move(a, bh / 2, b), "wood", tone(rng, W.plank, 0.15))
    for a in (-1, 1):
        for b in (-1, 1):
            bx.add(box(0.07, bh + 0.05, 0.07).move(a * bw / 2, bh / 2, b * bd / 2), "wood", W.cypress)
    X, Z = np.meshgrid(np.linspace(-bw / 2, bw / 2, 11), np.linspace(-bd / 2, bd / 2, 9))
    bx.add(sheet(np.stack([X, 0.53 + 0.16 * np.exp(-(X**2 + (Z + 0.08) ** 2) / 0.05) + 0.01 * np.sin(X * 31) * np.sin(Z * 27), Z], -1), (0, 1, 0)), "paint", FLOUR)
    bx.solid((0, bh / 2, 0), (bw + 0.05, bh, bd + 0.05))
    r.mark("chute", (SHAFT, Y + 1.0, 0.74), 0.0)
    # sacks: some full, some waiting
    def sack(x, y, z, yaw, k=1.0, lie=False):
        p = sphere(0.27, 12, 9).scale(0.95 * k, 1.2 * k, 0.8 * k)
        p.pos[:, 1] = np.maximum(p.pos[:, 1], -0.26 * k)
        p.pos += 0.012 * np.sin(p.pos[:, [1, 2, 0]] * 19 + x * 7)
        c = tone(rng, W.split * 0.74, 0.12)
        q = r.sub((x, y, z), yaw)
        t = (lambda g: g.rot_z(PI / 2).move(0, 0.21 * k, 0)) if lie else (lambda g: g.move(0, 0.26 * k, 0))
        q.add(t(p), "cloth", c)
        q.add(t(lathe([(0.04, 0.30 * k), (0.045, 0.33 * k), (0.095, 0.42 * k), (0, 0.38 * k)], 9, 2)), "cloth", c)
        q.add(t(lathe([(0.05, 0.30 * k), (0.058, 0.315 * k), (0.05, 0.33 * k)], 9, 2)), "rope", W.indigo)
    for x, y, z, yaw, k, lie in ((0.55, 0, -0.55, 0.3, 1.0, 0), (0.02, 0, -0.78, 1.0, 0.95, 0), (0.56, 0, -1.20, -0.4, 1.02, 0), (0.0, 0, -1.42, 0.2, 1.0, 1), (0.05, 0.40, -1.42, 0.0, 0.9, 1), (0.60, 0, -1.92, 0.5, 0.95, 0)):
        sack(x, Y + 0.01 + y, z, yaw, k, lie)
    r.solid((0.33, Y + 0.3, -1.25), (1.1, 0.6, 1.9))
    sack(-2.05, Y + 0.01, 1.92, 0.4, 1.0, True)
    r.mark("seat_1", (-2.05, Y + 0.44, 1.92), PI)
    r.solid((-2.05, Y + 0.18, 1.98), (0.62, 0.36, 0.42))
    # the scales on a table by the window, an abacus, the tally on the wall
    t = r.sub((ix0 + 0.06, Y + 0.012, -0.35), PI / 2)
    F.high_table(t.sub((0, 0, 0.27)), rng, 1.15, 0.52, 0.68, W.plank)
    T.scales(t.sub((-0.26, 0.685, 0.26)), rng, 0.38, W.bronze * 1.6, GRAIN)
    T.abacus(t.sub((0.24, 0.685, 0.30), 0.2), rng, wood=W.cypress)
    r.mark("seat_2", (ix0 + 0.86, Y + 0.40, -0.35), -PI / 2)
    stool(r.sub((ix0 + 0.86, Y + 0.012, -0.35)), rng, 0.40)
    # by the door: a peg with a hat's place left empty, and a note
    p = r.sub((ix0 + 0.03, Y + 1.55, 1.10), PI / 2)
    T.pegs(p, rng, (None, None), 0.42, W.cypress)
    T.bag(p.sub((0.21, 0.0, 0.03)), rng, W.split * 0.8, W.indigo)
    p.add(sheet([[(x, -0.02 - 0.26 * v, 0.034 + 0.03 * v * v) for x in (-0.34, -0.22, -0.10)] for v in (0, 0.4, 0.8, 1)], (0, 0, 1)), "paint", W.paper)
    for g in T.lines_of(rng, -0.32, -0.26, -0.12, -0.05, 0.022, 0.6):
        p.add(g.move(0, 0, 0.052), "paint", W.smoked * 0.3)
    r.mark("look_1", (ix0 + 0.70, Y, 1.18), -PI / 2)
    # a mouse has kept the miller company
    T.mouse_hole(r.sub((ix1 - 0.045, Y + 0.012, 1.62), -PI / 2), rng, 0.13, W.indigo * 1.3)
    r.mark("look_3", (ix1 - 0.72, Y, 1.75), PI / 2)
    broom_(r.sub((-1.18, Y + 0.012, 2.02), PI), W.split)
    # upstairs: the miller's bed by the front window, near enough to wake when the stones run dry
    b = r.sub((x1 - 0.68, U, uz1 - 0.19), PI)
    F.bed(b, rng, 0.84, 1.72, 0.36, W.cypress * 1.3, (W.split, W.faded, W.straw, W.indigo), W.lime)
    r.mark("bed_1", (x1 - 0.68, U + 0.42, uz1 - 1.08), PI)
    reed_basket(r.sub((0.92, U, -2.0)), 0.24, 0.32, rng, GRAIN)
    crate(r.sub((-0.35, U, uz0 + 0.42), 0.1), 0.62, 0.36, 0.44, W.plank, rng)
    pot(r.sub((0.45, U, uz0 + 0.42)), "jar", 0.21, rng, "celadon", seg=16, wear=0.4)
    r.solid((0.05, U + 0.2, uz0 + 0.40), (1.5, 0.4, 0.5))
    T.drying(r, (-3.9, S + 1.45, 2.94), (-1.6, S + 1.45, 2.94), rng, ("corn", "garlic", "persimmons", "corn"))
    for x in (-3.8, -1.7):                               # its two pegs in the wall
        r.add(rod((x, S + 1.43, 2.90), (x, S + 1.46, 3.12), 0.014, 6), "wood", W.old_cane)
    # beams across the open half, and a lamp hung low from one of them
    for x in (-3.0, E):
        round_beam(r, (x, T_ + 0.02, uz0), (x, T_ + 0.02, uz1), 0.09, rng, W.post)
    river_lantern(r.sub((-2.98, T_ - 0.05, 0.35)), rng, 0.19, 0.30, 1.5, 7.5, drop=1.15)
    home.daylight(r, (-2.6, S + 1.0, 1.9), 1.5, 7.0)
    home.daylight(r, (-0.95, Y + 1.3, 0.9), 0.55, 4.5)
    r.m.inside(r.point(((ix0 + ix1) / 2, Y - 0.2, 0)), (ix1 - ix0 + 0.05, S - Y + 0.3, 2 * iz + 0.05))
    r.m.inside(r.point(((x0 + x1) / 2, S + 0.1, (uz0 + uz1) / 2)), (x1 - x0 - 0.25, 4.8, uz1 - uz0 - 0.25))
    r.mark("gear", GEAR, 0.0)
    r.mark("stone", (SHAFT, U + 0.42, 0), 0.0)


def mill_gear():
    """the wheel on the axle, inside: pegs of hard wood stand out of its rim on the side of the stones. Turns about x, like mill_wheel"""
    m = Model("mill_gear")
    rng = np.random.default_rng(92)
    at = At(m, yaw=PI)
    ringed = lambda a, b, x, d: lathe([(a, x - d), (b, x - d), (b, x + d), (a, x + d), (a, x - d)], 28, 0.4).rot_z(-PI / 2)
    at.add(ringed(COG - 0.085, COG + 0.085, 0.0, 0.055), "wood", dapple(W.plank, 0.2, 0.3))
    at.add(ringed(0.09, 0.17, 0.0, 0.10), "wood", W.cypress)
    for i in range(4):
        a = i * PI / 4
        at.add(box(0.07, 2 * COG - 0.08, 0.10).rot_x(a).move(0.004 * i, 0, 0), "wood", tone(rng, W.cypress * 1.2, 0.15))
    n = 24
    for i in range(n):
        a = (i + 0.5) * TAU / n
        p = V(0, np.cos(a), np.sin(a)) * COG
        at.add(tube([p + V(-0.04, 0, 0), p + V(-0.17, 0, 0), p + V(-0.19, 0, 0)], [0.026, 0.023, 0.012], 7), "wood", tone(rng, W.split * 0.9, 0.12), wear=0.8)
    for i in range(8):
        a = i * TAU / 8
        at.add(lathe([(0.0, 0.0), (0.02, 0.0), (0.012, 0.012), (0, 0.014)][::-1], 7).rot_z(PI / 2).move(-0.055, np.cos(a) * (COG - 0.05), np.sin(a) * (COG - 0.05)), "metal", C.iron * 2, wear=0.7)
    return m.save(rays=24, far=0.6, floor=None, lods=False)


def mill_stone():
    """the upper stone with its shaft and the lantern pinion the pegs take hold of. Its origin: the face between the stones. Turns about y"""
    m = Model("mill_stone")
    rng = np.random.default_rng(93)
    at = At(m, yaw=PI)
    grain = dapple(W.stone_light * 1.03, 0.22, 0.35, 5.0, W.stone)
    at.add(lathe([(0.11, 0.006), (STONE - 0.02, 0.006), (STONE, 0.03), (STONE - 0.005, 0.15), (STONE - 0.03, 0.17), (0.20, 0.185), (0.12, 0.15), (0.11, 0.006)], 36, 0.4), "stone", grain, wear=0.6)
    at.add(lathe([(STONE - 0.0, 0.075), (STONE + 0.012, 0.08), (STONE + 0.012, 0.115), (STONE - 0.0, 0.12)], 36, 0.4), "metal", C.iron * 1.8, wear=0.8)
    for i in range(10):                                  # the furrows, and a white mark by which one sees it turn
        a = i * TAU / 10
        at.add(box(0.36, 0.012, 0.022).move(0.40, 0.180, 0.05).rot_y(a), "stone", W.stone_dark * 0.6)
    at.add(box(0.11, 0.012, 0.09).move(0.50, 0.182, 0).rot_y(0.3), "paint", W.lime)
    at.add(box(0.30, 0.035, 0.07).move(0, 0.165, 0), "metal", C.iron * 2, wear=0.7)
    top = AXLE + COG - (2.55 + 0.15 + 0.42)              # height of the pegs above the origin
    at.add(tube([(0, 0.02, 0), (0, top + 0.26, 0)], 0.045, 10), "wood", W.cypress)
    for y in (top - 0.12, top + 0.12):
        at.add(lathe([(0, y - 0.02), (PIN + 0.05, y - 0.02), (PIN + 0.05, y + 0.02), (0, y + 0.02)], 20, 0.4), "wood", tone(rng, W.plank))
    for i in range(8):
        a = i * TAU / 8
        at.add(tube([(np.cos(a) * PIN, top - 0.11, np.sin(a) * PIN), (np.cos(a) * PIN, top + 0.11, np.sin(a) * PIN)], 0.021, 7), "wood", tone(rng, W.split * 0.9), wear=0.8)
    return m.save(rays=24, far=0.6, floor=None, lods=False)


def dye_cloth():
    """a length of undyed linen on its rod, hanging from a cord at its origin. worlds/celadon/homes.gd lets it down into the vat and gives it its colour"""
    m = Model("dye_cloth")
    rng = np.random.default_rng(91)
    at = At(m)
    at.add(tube([(-0.05, 0.14, 0), (0, 0.13, 0), (0, 0, 0)], 0.006, 4), "rope", W.cord)
    for s in (-1, 1):
        at.add(tube([(0, 0.06, 0), (s * 0.26, -0.02, 0)], 0.005, 4), "rope", W.cord)
    cane(at, (-0.30, -0.02, 0), (0.30, -0.02, 0), 0.014, rng)
    x = np.linspace(-0.25, 0.25, 15)
    P = np.stack([np.stack([x * (1 - 0.10 * t), 0 * x - 0.02 - 0.72 * t, 0.045 * np.sin(x * 23) * (0.25 + t)], 1) for t in np.linspace(0, 1, 9)])
    for s in (-1, 1):
        at.add(sheet(P + V(0, 0, s * 0.004), (0, 0, s)), "cloth", V(0.80, 0.78, 0.70))
    return m.save(rays=24, far=0.4, floor=None, lods=False)


MAKERS = [dye_cloth, mill_gear, mill_stone]

if __name__ == "__main__":
    for make in MAKERS:
        if not sys.argv[1:] or make.__name__ in sys.argv[1:]:
            make()
