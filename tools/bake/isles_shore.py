"""What is in Xiaoman's house, house_c of World 1. The house itself is in isles_buildings.py, the shared parts in home.py."""
import numpy as np

from isles_buildings import PI, K, V, basket, beam, block, box, crate, dapple, jar, lantern, sheet, tone
from kit import C, TAU, curve, cylinder, hexcol, lathe, rod, tube


def swallow_frame(at, rng, w, color, second, paper=True):
    """a kite as its maker sees it: the bamboo of it, flat in the plane y = 0, x along the wings; its left half is covered already"""
    from trifles import flat
    S = w / 0.8
    P = lambda *a: [(x * S, y * S) for x, y in a]
    lay = lambda q, y: np.array([(x, y, -z) for x, z in q])
    for k in (-1, 1):
        wing = P((0.03, 0.12), (0.2, 0.2), (0.36, 0.17), (0.4, 0.04), (0.3, -0.02), (0.05, -0.03))
        tail = P((0.0, -0.08), (0.05, -0.06), (0.2, -0.4), (0.09, -0.36))
        for q in (wing, tail):
            q = [(k * x, z) for x, z in q]
            at.add(tube(lay(q, 0.02), 0.009, 5, closed=True), "wood", tone(rng, K.bamboo))
            if k < 0:
                at.add(flat(q).rot_x(-PI / 2).move(0, 0.024, 0), "cloth", color)
        if k < 0:
            at.add(flat([(k * 0.27 * S + np.cos(a) * 0.05 * S, 0.065 * S + np.sin(a) * 0.05 * S) for a in np.arange(14) * TAU / 14]).rot_x(-PI / 2).move(0, 0.027, 0), "cloth", second)
            at.add(flat([(k * 0.27 * S + np.cos(a) * 0.025 * S, 0.065 * S + np.sin(a) * 0.025 * S) for a in np.arange(12) * TAU / 12]).rot_x(-PI / 2).move(0, 0.03, 0), "cloth", K.linen)
        for x in (0.12, 0.24):
            at.add(rod((k * x * S, 0.03, -0.17 * S), (k * x * S, 0.03, 0.02 * S), 0.006, 5), "wood", tone(rng, K.bamboo))
    at.add(tube(lay(P((0, 0.24), (0.07, 0.18), (0.075, 0.0), (0.03, -0.12), (-0.03, -0.12), (-0.075, 0.0), (-0.07, 0.18)), 0.03), 0.009, 5, closed=True), "wood", K.bamboo)
    at.add(rod((0, 0.035, -0.25 * S), (0, 0.035, 0.34 * S), 0.01, 6), "wood", K.bamboo)


def kite_house(H, r, g, rng, hx, hz, F0, M, U, T0, roof, STAIR, F, T, S):
    """below they build kites, above they sleep. r: the front looks to +z. S: the colours of small things"""
    import home
    Y = F0 + 0.022
    IX, IZ = hz - 0.2, hx - 0.2                               # half the width and half the depth, inside
    oak = hexcol(0x8F6D4C)
    home.boards(r, -IX, IX, -IZ, IZ, Y, rng, oak, along="z")
    # ---- the workshop: a table with a kite on it that will never pass the door
    t = r.sub((-0.52, Y, -0.35))
    F.high_table(t, rng, 1.5, 0.86, 0.62, color=K.plank)
    swallow_frame(t.sub((0.02, 0.625, 0.06), 0.06), rng, 1.95, S.persimmon, S.corn)
    f = t.sub((0.5, 0.625, 0.3))
    jar(f, 0.045, 0.09, K.clay, lid=False)
    T.brush(f, (0, 0.05, 0), (0.05, 0.22, 0.03))
    T.cup(t.sub((-0.62, 0.625, 0.34)), fill=S.cobalt)
    T.cup(t.sub((-0.52, 0.625, 0.37)), fill=S.madder)
    F.stool(r.sub((-0.75, Y, 0.45)), rng, 0.17, 0.36)
    F.stool(r.sub((0.52, Y, -0.35)), rng, 0.16, 0.36, style="square")
    r.mark("seat_1", (-0.75, Y + 0.37, 0.45), PI)
    r.mark("look_1", (-0.25, F0, 0.12), PI)
    # paper in rolls, paint in pots, along the back
    b = r.sub((-0.95, Y, -IZ + 0.02))
    def rolls(at, w, hh, d):
        x = -w / 2 + 0.05
        while x < w / 2 - 0.04:
            q = rng.uniform(0.026, 0.042)
            at.add(rod((x, q + 0.004, 0.02), (x + rng.uniform(-0.01, 0.01), q + 0.004, d + rng.uniform(0.0, 0.08)), q, 9), "paper", tone(rng, (S.persimmon, S.corn, K.sky, S.jade, K.paper, S.madder, S.cobalt)[rng.integers(7)], 0.1))
            x += 2 * q + 0.006
    F.shelf(b, rng, 1.5, 0.98, 3, ("boxes", rolls, rolls), d=0.3, color=K.plank)
    for i, c in enumerate((S.persimmon, S.corn, S.cobalt, S.jade, S.madder)):
        p = b.sub((-0.6 + i * 0.16, 0.985, 0.13))
        p.add(lathe([(0, 0), (0.045, 0), (0.052, 0.05), (0.048, 0.085), (0.04, 0.085), (0.04, 0.065), (0, 0.065)], 12, 0.8), "paint", K.linen * 0.8, wear=0.3)
        p.add(cylinder(0.04, 0.004, 12).move(0, 0.066, 0), "paint", c)
    T.scales(b.sub((0.45, 0.985, 0.15)), rng, 0.26)
    # kites on the left wall
    lw = r.sub((-IX, 0, 0), PI / 2)
    T.kite(lw.sub((0.95, F0 + 1.72, 0.03)), rng, 0.85, S.cobalt, S.corn)
    T.kite(lw.sub((-1.28, F0 + 1.80, 0.03)), rng, 0.6, S.jade, S.persimmon)
    # bamboo, split and whole, leaning by the stove corner; a pot of paste on coals
    c = r.sub((-IX + 0.2, Y, -0.9))
    for i in range(9):
        x = rng.uniform(-0.1, 0.12)
        c.add(rod((x, 0, rng.uniform(-0.1, 0.12)), (x * 0.6 - 0.14, rng.uniform(1.5, 2.2), rng.uniform(-0.12, 0.1)), rng.uniform(0.009, 0.02), 6), "wood", tone(rng, K.bamboo, 0.2))
    c.post((0, 0, 0), 0.16, 1.4)
    k = r.sub((-IX + 0.32, Y, 0.52))
    k.add(lathe([(0, 0), (0.14, 0), (0.19, 0.1), (0.2, 0.25), (0.17, 0.25), (0.16, 0.14), (0, 0.12)], 18, 0.7), "paint", dapple(K.clay, 0.2, 0.3), wear=0.7)
    F.embers(k.sub((0, 0.12, 0)), rng, 0.12, 0.05, light=0.9, reach=4.0, logs=2)
    for a in (0.5, 2.6, 4.7):
        k.add(box(0.05, 0.05, 0.05).move(0.16 * np.sin(a), 0.265, 0.16 * np.cos(a)), "paint", K.clay * 0.6)
    k.add(lathe([(0, 0.285), (0.1, 0.285), (0.14, 0.34), (0.145, 0.42), (0.13, 0.42), (0.125, 0.38), (0, 0.38)], 16, 0.7), "metal", K.iron, wear=0.6)
    k.add(lathe([(0, 0.385), (0.126, 0.385)][::-1], 16), "paint", K.linen)
    k.add(rod((0.02, 0.36, 0.0), (0.15, 0.66, 0.05), 0.011, 6), "wood", K.pale)
    k.post((0, 0, 0), 0.2, 0.42)
    # under the stair
    x0, x1, z0, z1 = STAIR
    sx = (x0 + x1) / 2
    basket(r.sub((sx, Y, -0.55)), 0.22, 0.3, rng, fill=S.corn * 0.6)
    crate(r.sub((sx + 0.05, Y, -1.12), PI / 2), 0.6, 0.45, 0.5, rng=rng)
    r.solid((sx, Y + 0.3, -0.85), (0.6, 0.6, 1.0))
    T.shoes(r.sub((-0.02, Y, IZ - 0.16), PI), rng, ("cloth", "small"))
    T.ceiling_lamp(r.sub((-0.52, M - 0.16, -0.35)), rng, "drum", 0.1, light=0.0)
    r.lamp("always", (-0.4, M - 0.75, 0.1), energy=1.2, reach=5.0)
    # the way up
    home.flight(r, (sx, Y, z0), U - Y, z0 - z1, x1 - x0 - 0.04, rng, oak)
    n = 8
    q = [(x0, Y + (U - Y) * i / n, z0 - (z0 - z1) * i / n) for i in range(n + 1)]
    home.rail(r, q, rng, 0.85, solid=False)
    side = sheet([[(x0, Y - 0.1, z0 - 0.05), (x0, U - 0.1, z1)], [(x0, Y + 0.85, z0 - 0.05), (x0, U + 0.85, z1)]], (-1, 0, 0))
    block(r.m, side.rot_y(r.yaw).at(r.p), both=True)
    # beams under the upper floor
    OX, OZ = IX + 0.1, IZ + 0.1
    hole = z0 - 0.72                                                 # so far to the front the floor above is open
    for z in np.linspace(-IZ + 0.25, IZ - 0.25, 6):
        right = IX if z > hole + 0.05 or z < z1 - 0.05 else x0 - 0.02
        r.add(beam([(-IX, U - 0.17, z), (right, U - 0.17, z)], 0.1, 0.15), "wood", tone(rng, K.timber))
    r.add(beam([(x0 - 0.05, U - 0.12, z1), (x0 - 0.05, U - 0.12, hole)], 0.08, 0.2), "wood", tone(rng, K.timber))

    # ---- above
    floor = ((-OX, x0 - 0.03, -OZ, OZ), (x0 - 0.03, OX, hole, OZ), (x0 - 0.03, OX, -OZ, z1))
    for a, b_, c_, d in floor:
        home.boards(r, a, b_, c_, d, U, rng, oak, along="z")
        r.add(box(b_ - a, 0.02, d - c_).move((a + b_) / 2, U - 0.085, (c_ + d) / 2), "wood", K.plank * 0.9)
        r.solid(((a + b_) / 2, U - 0.06, (c_ + d) / 2), (b_ - a, 0.12, d - c_))
    home.rail(r, [(x0 - 0.05, U, z1 + 0.02), (x0 - 0.05, U, hole), (IX + 0.05, U, hole)], rng, 0.82)
    # Xiaoman's bed under the roof, and what hangs over it
    bed = r.sub((-OX + 0.47, U, -OZ + 0.04))
    F.bed(bed, rng, 0.82, 1.62, 0.32, quilt=(S.corn, S.persimmon, K.sky, K.linen))
    r.mark("bed_1", (-OX + 0.47, U + 0.40, -OZ + 0.88), 0)
    T.tumbler(r.sub((-OX + 1.02, U, -OZ + 0.25)), rng)
    T.pinwheel(r.sub((-OX + 1.12, U, -OZ + 0.55)), rng)
    T.top(r.sub((-0.62, U, -0.5)), rng)
    # the grown-ups fold theirs away by day
    F.chest(r.sub((0.12, U, -OZ + 0.02)), rng, 0.85, 0.42, 0.42)
    T.quilt(r.sub((0.12, U + 0.5, -OZ + 0.24)), rng, 0.74, 0.4, (K.blue, S.madder, K.linen))
    # a low table by the stair rail, paper and paint on it
    lt = r.sub((0.42, U, 0.35), -PI / 2)
    F.rug(r.sub((-0.35, U + 0.004, 0.32)), rng, 1.5, 1.2, shape="oval", style="braid", colors=(S.cobalt, S.night, K.linen, S.persimmon, S.corn))
    F.low_table(lt, rng, 0.85, 0.5, 0.28)
    T.papers(lt.sub((0.1, 0.285, 0.0)), rng, 4, 0.1)
    T.toy_boat(lt.sub((-0.28, 0.285, -0.08)), rng, 0.17)
    T.cup(lt.sub((0.34, 0.285, 0.14)), fill=S.cobalt)
    T.cushion(r.sub((-0.12, U, 0.35), PI / 2), rng, 0.22, 0.09, S.persimmon)
    r.mark("seat_2", (-0.12, U + 0.1, 0.35), PI / 2)
    # the drawing on the left wall: a jetty, a lantern, in it a jetty
    lw = r.sub((-OX, 0, 0), PI / 2)
    pic = lw.sub((-0.43, U + 0.98, 0.012), 0.0)
    pic.add(box(0.64, 0.5, 0.008), "wood", K.weathered)
    pg = T.Page(pic.sub((0, -0.22, 0)), 0.6, 0.44, 0.006, kind="paint")
    pg.add(T.flat([(-0.3, 0), (0.3, 0), (0.3, 0.44), (-0.3, 0.44)]), K.paper)
    def jetty_(x, y, s):
        pg.add([T.stroke([(x - 0.27 * s, y + a * s), (x + 0.27 * s, y + (a + 0.012 * (-1) ** i) * s)], 0.012 * s) for i, a in enumerate((-0.12, -0.155, -0.19))], S.cobalt)
        pg.add([T.stroke([(x - 0.27 * s, y - 0.06 * s), (x + 0.1 * s, y - 0.055 * s)], 0.022 * s)] + [T.stroke([(x + a * s, y - 0.06 * s), (x + a * s, y - 0.15 * s)], 0.014 * s) for a in (-0.22, -0.06, 0.08)], S.tea)
        pg.add([T.flat([(x + (0.02 + np.array(q)[0]) * s, y + np.array(q)[1] * s) for q in ((-0.035, -0.05), (0.035, -0.05), (0.012, 0.045), (-0.012, 0.045))])], S.cobalt * 0.8)
        pg.add(T.disc(0.026 * s, 12, x + 0.02 * s, y + 0.062 * s), S.skin)
        pg.add([T.stroke([(x + 0.03 * s, y + 0.02 * s), (x + 0.10 * s, y + 0.045 * s)], 0.01 * s)], S.cobalt * 0.8)
        pg.add(T.disc(0.088 * s, 20, x + 0.185 * s, y + 0.04 * s), S.persimmon)
        pg.add(T.disc(0.078 * s, 20, x + 0.185 * s, y + 0.04 * s), S.corn * V(1, 1.05, 1.5))
    jetty_(-0.02, 0.24, 1.0)
    jetty_(-0.02 + 0.185, 0.24 + 0.055, 0.27)
    jetty_(-0.02 + 0.185 + 0.185 * 0.27, 0.24 + 0.055 + 0.055 * 0.27, 0.07)
    r.mark("look_2", (-OX + 0.25, U, 0.43), -PI / 2)
    f = lw.sub((-0.40, U + 1.42, 0.012), 0.0)
    f.add(sheet([[(-0.17, -0.12, 0), (0.17, -0.13, 0)], [(-0.17, 0.12, 0), (0.16, 0.12, 0)]], (0, 0, 1)), "paper", K.paper)
    pg2 = T.Page(f.sub((0, -0.12, 0)), 0.32, 0.24, 0.003, kind="paint")
    pg2.add([T.stroke([(-0.1 + 0.2 * i / 5, 0.05 + 0.09 * (i % 2)) for i in range(6)], 0.008)], S.madder)
    pg2.add([T.stroke([(-0.02, 0.24), (0.03, 0.17)], 0.02, "even"), T.stroke([(0.08, 0.24), (0.1, 0.17)], 0.02, "even")], S.sand * 0.8)
    # the reel, empty, by the way out to the balcony; bells in the draught
    q = r.sub((-1.62, U, OZ - 0.24))
    for s in (-1, 1):
        q.add(lathe([(0, -0.02), (0.17, -0.02), (0.17, 0.02), (0, 0.02)], 16).rot_z(PI / 2).move(s * 0.13, 0.3, 0), "wood", tone(rng, K.pale))
        q.add(beam([(s * 0.18, 0, 0.12), (s * 0.18, 0.32, 0)], 0.035, 0.05, (1, 0, 0)), "wood", K.timber)
        q.add(beam([(s * 0.18, 0, -0.12), (s * 0.18, 0.32, 0)], 0.035, 0.05, (1, 0, 0)), "wood", K.timber)
    q.add(cylinder(0.05, 0.26, 12).rot_z(PI / 2).move(0.13, 0.3, 0), "wood", K.weathered)
    q.add(rod((-0.24, 0.3, 0), (0.24, 0.3, 0), 0.014, 6), "wood", K.timber)
    q.add(tube(curve([(0.0, 0.25, 0.0), (0.06, 0.12, 0.1), (0.0, 0.02, 0.16), (0.12, 0.012, 0.06)], 5), 0.004, 4), "rope", C.cord)
    q.post((0, 0, 0), 0.18, 0.45)
    r.mark("look_3", (-1.5, U, OZ - 0.42), 0)
    top = lambda x: roof(x) - 0.2                                    # the underside of the roof, x from the ridge
    for z in (-0.95, 1.35):
        r.add(beam([(-OX, T0 - 0.02, z), (OX, T0 - 0.02, z)], 0.12, 0.14), "wood", tone(rng, K.timber))
    T.wind_bells(r.sub((0.55, T0 - 0.09, 1.35)), rng, "tubes", 0.12)
    r.mark("play_1_n_chime", (0.55, U, 1.35), 0)
    T.kite(r.sub((-0.35, T0 + 0.62, 1.28)), rng, 1.25, S.madder, S.corn)
    lantern(r.sub((-0.2, T0 - 0.1, -0.95)), 0.17, 0.36)
    r.lamp("always", (-0.2, T0 - 0.5, -0.6), energy=1.0, reach=5.0)
    T.pegs(r.sub((OX - 0.01, U + 1.55, 1.72), -PI / 2), rng, ("hat", "bag"), 0.42)
    basket(r.sub((1.55, U, 1.9)), 0.24, 0.26, rng)
    F.folded(r.sub((1.55, U + 0.2, 1.9)), rng, 0.3, 0.12, 0.26, 0, 0, 0, K.linen)
    home.daylight(r, (0.2, F0 + 1.3, IZ - 0.6), 0.9, 4.5)
    home.daylight(r, (-0.2, U + 1.2, OZ - 0.6), 1.0, 4.5)
    H.room.inside(r.point((0, F0 - 0.3, 0)), (2 * hz - 0.1, U - F0, 2 * hx - 0.1), r.yaw)
    H.room.inside(r.point((0, U - 0.3, 0)), (2 * hz + 0.1, T0 - U + 2.0, 2 * hx + 0.1), r.yaw)
