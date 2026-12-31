"""Inside the snow houses of World 4. Ten homes in three kinds of house (snow_house_a, _b, _c in clockmoon_props.py): the rooms of a kind are one model,
and what makes them ten households lies in ten small models beside it, `<house>_own`, `<house>_2_own` ..., which worlds/clockmoon/story.gd puts into them.

    python3 tools/bake/clockmoon_homes.py [snow_house_a_2_own ...]      then: tools/dev.sh pack ...
    long_room(H, roof, ...)  shop_room(H, roof, ...)  single_room(H, roof, ...)      called by the houses themselves

It is the last evening of the year, five minutes to twelve, for longer than anybody remembers. Everybody has just stepped out and will be back by twelve."""
import sys

import numpy as np

import clockmoon_props as P
import furniture as F
import home
import isles_buildings as isles
import trifles as T
from clockmoon_props import C, K, PI, TAU, V, At, beam, block, box, curve, dapple, hexcol, lathe, rod, sheet, sphere, tone, tube

RED, SOOT, STRAW = T.T.madder, K.timber * 0.62, K.thatch * 0.8
OAK, FLOOR = hexcol(0x7A5C42), hexcol(0x6E5642)
QUILT = (hexcol(0x33476A), hexcol(0x8C3F36), hexcol(0xB08A4C), hexcol(0xCFC6B0), hexcol(0x5F7F78))
CLAY = dapple(hexcol(0xCBB493), 0.08, 1.4, 3.0)


# ---------------------------------------------------------------- the shell of a room


def under(at, roof, hx, top, thick=0.7):
    """the underside of a steep roof and its gables, to bump into"""
    s = np.linspace(-1, 1, 15)
    q = np.stack([np.stack([roof.p(x, k, -thick * min(1.0, 1.2 - 0.6 * abs(k))) for k in s]) for x in (-roof.long, roof.long)])
    q[..., 1] = np.minimum(q[..., 1], roof.ridge - thick)
    P.solid(at, sheet(q, (0, -1, 0)), both=True)
    for x in (-hx, hx):
        e = q[0] * [0, 1, 1] + [x, 0, 0]
        w = np.stack([np.minimum(e, [9e9, top - 0.05, 9e9]), np.maximum(e, [-9e9, top - 0.05, -9e9])])
        P.solid(at, sheet(w, (1, 0, 0)), both=True)


def ceiling(roof, thick):
    """height of the thatch as one sees it from the room, at any z"""
    z = np.linspace(-1, 1, 81)
    q = roof.p(0 * z, z, -thick - 0.05)
    q[:, 1] = np.minimum(q[:, 1], roof.ridge - thick * 1.25)
    k = np.argsort(q[:, 2])
    return lambda at: float(np.interp(at, q[k, 2], q[k, 1]))


def attic(r, roof, hx, hz, top, rng, thick=0.5, each=1.15, ties=(), light=0.4):
    """the open roof from within: smoked thatch on poles, rafters that meet in the ridge, and the paper windows of both gables"""
    high = ceiling(roof, thick)
    z = np.concatenate([np.linspace(-hz + 0.05, 0, 12), np.linspace(0, hz - 0.05, 12)[1:]])
    y = np.array([high(k) for k in z])
    q = np.stack([np.stack([np.full(len(z), x), y, z], 1) for x in np.linspace(-hx + 0.15, hx - 0.15, 9)])
    r.add(sheet(q, (0, -1, 0)), "wood", dapple(STRAW, 0.3, 0.9, 5, K.old_straw * 0.7))
    n = max(2, round(2 * hx / each))
    for i in range(n + 1):
        x = -hx + 0.28 + (2 * hx - 0.56) * i / n
        for s in (-1, 1):
            zz = np.array([0.0, 0.33, 0.67, 1.0]) * (hz - 0.12) * s
            r.add(beam([(x, high(k) - 0.07, k) for k in zz], 0.12, 0.14, shift=rng.uniform(0, 4)), "wood", tone(rng, SOOT, 0.15))
        r.add(beam([(x, high(1.05) - 0.12, -1.0), (x, high(1.05) - 0.12, 1.0)], 0.1, 0.13), "wood", tone(rng, SOOT, 0.15))
    for k in (0.24, 0.47, 0.70):
        for s in (-1, 1):
            r.add(rod((-hx + 0.16, high(s * k * hz) - 0.02, s * k * hz), (hx - 0.16, high(s * k * hz) - 0.02, s * k * hz), 0.045, 6), "wood", tone(rng, K.bamboo * 0.45, 0.15))
    r.add(beam([(-hx + 0.16, high(0) - 0.14, 0), (hx - 0.16, high(0) - 0.14, 0)], 0.2, 0.22), "wood", SOOT)
    for x in ties:           # beams across the room, on which everything hangs
        r.add(beam([(x, top - 0.02, -hz + 0.12), (x, top + 0.03, 0), (x, top - 0.02, hz - 0.12)], 0.19, 0.21, shift=rng.uniform(0, 4)), "wood", tone(rng, SOOT * 1.15))
    for sg in (-1, 1):
        s = r.sub((sg * (hx - 0.2), 0, 0), -sg * PI / 2)
        P.gable_front(s, hz, top, lambda x: roof.y(x) - 0.12, rng, 0.0)
    return high


def panes(r, hx, hz, foot, openings):
    """the bars of the paper windows, seen from within"""
    for name, (s, _) in home.sides(r, hx, hz).items():
        for side, what, x, y, w, h in openings:
            if side == name and what == "win":
                f = s.sub((x, foot + y, -0.105))
                for i in range(1, max(2, round(w / 0.24))):
                    f.add(box(0.018, h, 0.02).move(-w / 2 + w * i / max(2, round(w / 0.24)), h / 2, 0), "wood", K.timber * 0.8)
                for i in range(1, max(2, round(h / 0.28))):
                    f.add(box(w, 0.018, 0.02).move(0, h * i / max(2, round(h / 0.28)), 0), "wood", K.timber * 0.8)


def under_floor(at, w, d, y):
    """dark under the boards, so that no light of the snow comes up between them. w, d: half the room"""
    at.add(box(2 * w, 0.012, 2 * d, grain=0).move(0, y - 0.042, 0), "wood", K.timber * 0.3)


def knee(at, a, b, y, high, rng, wood=K.board):
    """a low wall of boards under the slope of the roof, where nobody could stand upright any more: from a to b along x, z = 0, seen from +z. high: up to there"""
    n = max(2, round((b - a) / 0.24))
    for i in range(n):
        at.add(box((b - a) / n - 0.006, high - y, 0.03, skip="-z").shift_uv(rng.uniform(0, 5), i * 0.3).move(a + (i + 0.5) * (b - a) / n, (y + high) / 2, 0), "wood", tone(rng, wood, 0.16))
    at.add(box(b - a, 0.08, 0.06).move((a + b) / 2, high - 0.02, 0.01), "wood", tone(rng, SOOT * 1.3))
    at.solid(((a + b) / 2, y + 1.0, -0.06), (b - a, 2.0, 0.15))


def indoors(room, r, roof, hx, hz, foot, top, thick=0.5, turned=False):
    """the space under a steep roof: boxes that grow narrower upwards, so that nobody up on the snow counts as being inside"""
    high = ceiling(roof, thick)
    size = lambda z, y0, y1: room.inside(r.point((0, y0, 0)), (2 * z, y1 - y0, 2 * hx - 0.1) if turned else (2 * hx - 0.1, y1 - y0, 2 * z))
    size(hz - 0.05, foot - 0.3, top - 0.1)
    y = top - 0.1
    while y < roof.ridge - 1.6:
        half = next((k for k in np.linspace(hz - 0.05, 0.3, 40) if high(k) > y + 0.75), 0.3)
        size(half, y, y + 0.75)
        y += 0.75


# ---------------------------------------------------------------- things only this village has


def red_paper(at, w=0.3, what="春"):
    """a square of red paper on its corner, for the new year"""
    g = At(at.m, at.p, at.yaw, at.size)
    g.add(box(w, w, 0.004).rot_z(PI / 4).move(0, 0, 0.004), "paper", RED)
    g.add(box(w * 0.88, w * 0.88, 0.004).rot_z(PI / 4).move(0, 0, 0.006), "paper", RED * 1.25)
    g.add(T.sign(what, 0, 0, w * 0.72, 0.11).move(0, 0, 0.0095), "paper", T.T.ink)


def strip(at, words, w=0.17, each=0.2):
    """a strip of red paper with characters one below the other; hangs from the origin"""
    h = each * len(words) + 0.1
    at.add(box(w, h, 0.004).move(0, -h / 2, 0.004), "paper", RED)
    for i, c in enumerate(words):
        at.add(T.sign(c, 0, -0.05 - each * (i + 0.5), each * 0.72, 0.11).move(0, 0, 0.0075), "paper", T.T.ink)


def futon(at, rng, w=0.82, l=1.6, colors=QUILT, tossed=True):
    """FREE along z, the head at z = 0. bedding on the floor, somebody has just got out of it"""
    at.add(box(w + 0.06, 0.11, l + 0.05, 0.03).move(0, 0.06, l / 2), "cloth", tone(rng, K.linen * 0.85))
    F.drape(at, rng, w, l - 0.42, 0.115, 0.42, 0.10, colors, (5, 6))
    F.pillow(at, w * 0.62, 0.11, 0.26, 0.02, 0.115, 0.2, K.linen, rng.uniform(-0.15, 0.15), ends=colors[1])


def notches(at, rng, h, rows=((0.0, 9),)):
    """a post, z towards the room, on which children are measured each year: nine lines on the same height"""
    at.add(box(0.2, h, 0.2, 0.016).move(0, h / 2, 0), "wood", tone(rng, K.timber * 1.15))
    at.solid((0, h / 2, 0), (0.2, h, 0.2))
    for i, (dy, n) in enumerate(rows):
        for k in range(n):
            y = 1.16 + dy + rng.uniform(-0.004, 0.004)
            x = -0.035 + rng.uniform(-0.007, 0.007)
            at.add(box(rng.uniform(0.04, 0.055), 0.0035, 0.004).rot_z(rng.uniform(-0.05, 0.05)).move(x, y + (k - 4) * 0.0022, 0.1025), "paint", K.linen)
    at.add(tube([V(0.07, 1.42, 0.115), V(0.065, 1.25, 0.12), V(0.08, 1.12, 0.115)], 0.002, 4), "rope", C.cord)
    at.add(rod((0.08, 1.12, 0.115), (0.083, 1.05, 0.115), 0.006, 5), "paint", K.linen)


def pigeonholes(at, rng, w=1.5, h=2.05, d=0.34, wood=K.timber * V(1.35, 1.05, 0.8)):
    """WALL. forty small drawers and above them open boxes, a handful of papers in each"""
    y1 = h * 0.5
    at.add(box(w, h, 0.02).move(0, h / 2, 0.012), "wood", wood * 0.4)
    for x in (-1, 1):
        at.add(box(0.045, h, d).move(x * (w / 2 - 0.022), h / 2, d / 2), "wood", tone(rng, wood))
    for y in (0.05, y1, h - 0.02):
        at.add(box(w + (0.08 if y > 0.1 else 0.0), 0.04, d + (0.04 if y > 0.1 else 0.0)).move(0, y, d / 2), "wood", tone(rng, wood))
    n, m = 8, 5
    dx, dy = (w - 0.09) / n, (y1 - 0.09) / m
    for i in range(n):
        for j in range(m):
            out = 0.12 if (i, j) in ((2, 3), (6, 1)) else 0.0
            f = at.sub((-w / 2 + 0.045 + (i + 0.5) * dx, 0.07 + (j + 0.5) * dy, d + out))
            f.add(box(dx - 0.012, dy - 0.012, 0.02 + out, 0.0).move(0, 0, -0.012 - out / 2), "wood", tone(rng, wood * 1.15, 0.2))
            f.add(box(dx * 0.42, dy * 0.34, 0.002).move(0, dy * 0.16, 0.001), "paper", K.paper * 0.9)
            f.add(box(dx * 0.08, dy * 0.2, 0.002).move(rng.uniform(-0.008, 0.008), dy * 0.16, 0.0022), "paper", T.T.ink)
            f.add(sphere(0.011, 6, 4).move(0, -dy * 0.2, 0.008), "metal", K.brass, wear=0.4)
    n, m = 6, 4
    dx, dy = (w - 0.09) / n, (h - y1 - 0.06) / m
    for i in range(1, n):
        at.add(box(0.014, h - y1 - 0.05, d - 0.02).move(-w / 2 + 0.045 + i * dx, (h + y1) / 2, d / 2), "wood", tone(rng, wood))
    for j in range(1, m):
        at.add(box(w - 0.09, 0.014, d - 0.02).move(0, y1 + 0.02 + j * dy, d / 2), "wood", tone(rng, wood))
    for i in range(n):
        for j in range(m):
            f = at.sub((-w / 2 + 0.045 + (i + 0.5) * dx, y1 + 0.028 + j * dy, 0.05))
            what = rng.integers(5)
            if what < 2:            # letters or packets, leaning
                x = -dx / 2 + 0.03
                while x < dx / 2 - 0.05:
                    f.add(box(0.008, rng.uniform(0.1, 0.16), rng.uniform(0.16, 0.24)).rot_z(-rng.uniform(0.04, 0.2)).move(x, 0.08, 0.13), "paper",
                          tone(rng, (K.paper, K.linen, K.sky, K.ivory)[rng.integers(4)], 0.15))
                    x += rng.uniform(0.012, 0.028)
            elif what == 2:         # rolls
                for k, (x, y) in enumerate(((-0.05, 0.026), (0.004, 0.026), (0.056, 0.026), (-0.022, 0.07), (0.03, 0.07))[:rng.integers(2, 6)]):
                    f.add(rod((x, y, 0.02), (x, y, 0.27 + rng.uniform(-0.03, 0.02)), 0.024, 8), "paper", tone(rng, K.paper, 0.15))
            elif what == 3:         # a jar
                f.add(lathe([(0, 0), (0.04, 0), (0.058, 0.05), (0.05, 0.1), (0.035, 0.11), (0, 0.11)], 10, 0.6).move(0, 0, 0.17), "paint", tone(rng, (C.celadon, K.linen, K.indigo)[rng.integers(3)]))
    # a cord across each row: now and then somebody picks this world up
    for j in range(m):
        y = y1 + 0.075 + j * dy
        at.add(tube([(-w / 2 + 0.03, y, d + 0.004), (0, y - 0.012, d + 0.008), (w / 2 - 0.03, y, d + 0.004)], 0.004, 4, caps=False), "rope", C.cord)
    at.solid((0, h / 2, d / 2), (w, h, d))


def counter(at, rng, w=2.4, h=0.78, d=0.55, wood=K.board * V(1.15, 0.95, 0.75)):
    """FREE. a shop counter, its front to +z"""
    n = round(w / 0.24)
    for i in range(n):
        at.add(box(w / n - 0.008, h - 0.1, 0.03).shift_uv(rng.uniform(0, 5), 0).move(-w / 2 + (i + 0.5) * w / n, h / 2 + 0.01, d / 2 - 0.05), "wood", tone(rng, wood, 0.16))
    for x in (-1, 1):
        at.add(box(0.04, h - 0.04, d - 0.06).move(x * (w / 2 - 0.03), h / 2, 0), "wood", tone(rng, wood))
    at.add(box(w - 0.06, 0.03, d - 0.12).move(0, h * 0.42, -0.02), "wood", tone(rng, wood * 0.8))
    at.add(box(w + 0.1, 0.055, d + 0.06, 0.014).move(0, h - 0.027, 0), "wood", tone(rng, wood * 1.3))
    at.add(box(w, 0.06, 0.05).move(0, 0.05, d / 2 - 0.02), "wood", wood * 0.7)
    at.solid((0, h / 2, 0), (w, h, d))
    return at.sub((0, h, 0))


def desk_bell(at):
    """a brass bell one strikes with the hand"""
    at.add(lathe([(0, 0), (0.05, 0), (0.05, 0.012), (0, 0.014)], 14, 0.6), "wood", K.timber)
    at.add(lathe([(0.055, 0.022), (0.052, 0.045), (0.034, 0.064), (0, 0.07)], 16, 0.8), "metal", K.brass, wear=0.2)
    at.add(rod((0, 0.07, 0), (0, 0.086, 0), 0.006, 6), "metal", K.brass, wear=0.2)


def bowl_set(at, rng, n, rx=0.3, rz=0.2, start=0.4):
    """a place laid for each of n people round a table"""
    for i in range(n):
        a = start + i * TAU / n
        f = at.sub((np.sin(a) * rx, 0, np.cos(a) * rz), a)
        T.cup(f, 0.042, 0.045, T.T.white)
        for k in (0.0, 0.012):
            f.add(rod((0.06 + k, 0.005, -0.08), (0.058 + k, 0.005, 0.09), 0.0028, 4), "wood", RED)


def envelope(at, rng, size=1.0, color=K.sky, big=False):
    """a letter lying down"""
    w, d = 0.2 * size, 0.12 * size
    at.add(box(w, 0.006, d).move(0, 0.003, 0), "paper", tone(rng, color, 0.1))
    f = T.lying(at, (0, 0.0066, d / 2))
    f.add(T.group([T.stroke([(-w * 0.35, d * k), (w * (0.3 if big else 0.1), d * (k + 0.03))], 0.012 if big else 0.006) for k in ((0.72, 0.45, 0.2) if big else (0.6, 0.4))]), "paper", T.T.ink)


# ---------------------------------------------------------------- a: the long house, a family with a child in the loft


def long_room(H, roof, hx, hz, FT, TOP, windows, door):
    r, rng = H.r, H.room.rng
    Y, X0, LO = FT + 0.022, 1.55, FT + 2.48                   # the floor, where the loft begins, and how high it lies
    home.lining(r, hx, hz, FT, TOP, windows + [door], roof=roof.y, color=CLAY, frame=K.timber, rng=rng)
    panes(r, hx, hz, FT, windows)
    high = attic(r, roof, hx, hz, TOP, rng, ties=(-3.0, -1.0))
    under_floor(r, hx - 0.1, hz - 0.1, FT + 0.02)
    home.boards(r, -hx + 0.16, hx - 0.16, -hz + 0.16, hz - 0.16, FT + 0.02, rng, FLOOR, 0.24)
    in_x, in_z = hx - 0.2, hz - 0.2

    # the middle of the house: the fire in the floor, the kettle over it, cushions round it
    c = r.sub((-1.0, Y, 0.62))
    F.hearth(c, rng, 1.0, TOP - Y - 0.08, OAK, 0.9, 0.26)
    for x, z, col in ((-0.86, 0.1, RED), (0.1, 0.9, K.indigo * 1.2), (0.88, 0.15, K.persimmon * 0.55)):
        T.cushion(c.sub((x, 0, z), x), rng, 0.23, 0.08, col)
    T.tea_set(c.sub((-0.72, 0, 0.72), 0.6), rng, 3, C.celadon)
    r.mark("seat_1", (-1.0 + 0.88, Y + 0.05, 0.62 + 0.15), -PI / 2)

    # the kang along the end wall, still made up for the evening
    k = r.sub((-in_x, Y, -0.75), PI / 2)
    F.kang(k, rng, 3.3, 1.45, 0.42, hexcol(0xC0AC90), OAK, hexcol(0x84705F), QUILT, table=False)
    H.room.lamps.pop()                                        # the fire in the floor is light enough
    F.drape(k.sub((-0.2, 0.42, 0.95), PI / 2 + 0.05), rng, 0.86, 1.2, 0.02, 0.0, 0.05, QUILT, (5, 6), foot=False)
    F.pillow(k, 0.26, 0.11, 0.5, -0.62, 0.43, 0.95, K.linen, 0.08, ends=RED)
    r.mark("bed_1", k.sub((0.1, 0, 0.95)).p * [-1, 1, -1] + V(0, 0.45, 0), 0.0 + PI)
    T.cat(k.sub((0.95, 0.44, 0.42), 0.5), rng, "calico")
    red_paper(k.sub((-1.45, 1.55, 0.03)), 0.3)

    # under the front windows: a chest, the drum for the new year, shoes by the door
    f = r.sub((0, Y, in_z), PI)
    F.chest(f.sub((3.35, 0, 0.12)), rng, 0.95, 0.5, 0.46, K.board, K.iron, 0.35, "cloth")
    T.drum(f.sub((1.2, 0, 0.34), 0.3), rng, 0.24, 0.62, RED)
    r.mark("play_n_drum", (-1.2, Y, in_z - 0.4), PI)
    T.shoes(f.sub((0.45, 0, 0.17)), rng, ("boots", "small", "cloth"), 0.24)
    strip(f.sub((0.07, 1.95, 0.075)), "春日大", 0.16, 0.19)

    # behind the stair: what is dried and stored
    b = r.sub((0, Y, -in_z))
    F.shelf(b.sub((-2.05, 0, 0.02)), rng, 0.8, 0.62, 2, ("jars", "baskets"), 0.3, K.board)
    T.mouse_hole(b.sub((-1.42, 0, 0.0)), rng, 0.1, C.celadon, False)
    T.drying(r, (-2.95, TOP - 0.1, -1.55), (-1.05, TOP - 0.1, -1.55), rng, ("garlic", "corn", "chillies", "persimmons"))

    # the stair and the loft
    home.flight(r.sub((-0.85, 0, -1.42), -PI / 2), (0, Y, 0), LO - Y, 2.4, 0.86, rng, OAK)
    home.boards(r, X0, in_x + 0.04, -in_z, in_z, LO + 0.004, rng, OAK, 0.22, "z")
    r.add(box(in_x - X0, 0.02, 2 * in_z).move((X0 + in_x) / 2, LO - 0.045, 0), "wood", K.board * 0.75)
    r.solid(((X0 + in_x + 0.1) / 2, LO - 0.06, 0), (in_x + 0.1 - X0, 0.12, 2 * in_z + 0.2))
    for x in (X0 + 0.08, 2.55, 3.5):
        r.add(beam([(x, LO - 0.13, -in_z), (x, LO - 0.13, in_z)], 0.14, 0.17), "wood", tone(rng, SOOT * 1.2))
    home.rail(r, [(X0 + 0.05, LO, -0.93), (X0 + 0.05, LO, 1.95)], rng, 0.8, K.timber)
    r.sub((X0 + 0.08, Y, -0.8)).add(box(0.18, LO - Y - 0.1, 0.18, 0.014).move(0, (LO - Y - 0.1) / 2, 0), "wood", tone(rng, K.timber))
    r.post((X0 + 0.08, Y, -0.8), 0.1, LO - Y)
    notches(r.sub((X0 + 0.08, Y, 1.42), -0.55), rng, LO - Y - 0.1)
    r.mark("look_2", (X0 + 0.08, Y, 1.42), 0)
    strip(r.sub((X0 + 0.08, Y + 1.95, -0.7)), "中水春", 0.15, 0.18)

    P.firewood(r.sub((0.35, Y, -1.78)), 1.05, 0.62, rng, 0.36)
    P.basket(r.sub((-0.02, Y, -1.4)), 0.2, 0.26, rng, hexcol(0x7C5A48))
    F.mat(r.sub((0.85, Y, 1.95)), rng, 1.5, 0.8, K.straw, K.indigo)
    F.rug(r.sub((0.5, Y, 0.05)), rng, 1.5, 1.0, "rect", "stripe", (QUILT[0], QUILT[0] * 0.5, K.linen, QUILT[1], QUILT[2]))
    # the kitchen below it
    s = r.sub((3.35, Y, -in_z))
    F.cook_stove(s, rng, 1.25, 0.74, 0.62, hexcol(0xBFA98A), up=high(-in_z + 0.2) - Y + 0.15)
    H.room.lamps.pop()
    T.pans(r.sub((in_x, Y + 1.78, -1.75), -PI / 2), rng, 0.9)
    t = r.sub((3.2, Y, 0.72))
    F.round_table(t, rng, 0.52, 0.66, OAK)
    top = t.sub((0, 0.665, 0))
    T.plate(top.sub((0.06, 0, -0.03)), rng, "dumplings", 0.17)
    T.plate(top.sub((-0.2, 0, -0.2)), rng, "fish")
    T.bottle(top.sub((0.24, 0, -0.27)), rng, "round", 0.2, T.T.white)
    bowl_set(top, rng, 5, 0.38, 0.38)
    for a in (0.5, 1.75, 3.2, 4.75):
        F.stool(t.sub((np.sin(a) * 0.78, 0, np.cos(a) * 0.78), a), rng, style="square" if a > 3 else "round", color=K.board * 1.3)
    r.mark("look_4", (3.2, Y, 0.72), 0)
    T.lantern_row(r, (X0 + 0.2, LO - 0.24, 2.1), (in_x - 0.1, LO - 0.24, 2.1), rng, 5, 0.1, 0.075, (RED * 1.3, K.paper, K.persimmon * 0.8), "春大日")
    F.shelf(r.sub((in_x, Y, 2.1), -PI / 2), rng, 1.0, 1.0, 3, ("baskets", "bowls", "jars"), 0.28, K.board)
    r.mark("look_1", (2.4, Y, -in_z + 0.3), 0)                # the pegs, see the ten households

    for sg in (-1, 1):
        knee(r.sub((0, 0, sg * 1.98), PI if sg > 0 else 0), *((X0, in_x) if sg < 0 else (-in_x, -X0)), LO, high(1.98), rng)
    # the loft: a child sleeps here, the window is at the foot of the wall
    u = r.sub((0, LO + 0.006, 0))
    b = u.sub((in_x - 0.12, 0, -0.85), -PI / 2)
    futon(b, rng, 0.86, 1.55)
    r.mark("bed_2", (in_x - 0.9, LO + 0.14, -0.85), -PI / 2)
    T.quilt(u.sub((in_x - 0.55, 0, -1.72), -PI / 2 + 0.1), rng, 0.72, 0.46, (QUILT[4], QUILT[1], K.linen))
    F.rug(u.sub((3.0, 0, 0.85)), rng, 1.5, 1.1, "oval", "braid", (QUILT[1], QUILT[0], K.linen, QUILT[2], QUILT[4]), 0.05)
    T.toy_boats(u.sub((2.95, 0.015, 0.62), 0.7), rng, 2)
    T.top(u.sub((3.3, 0.015, 1.05)), rng)
    T.tumbler(u.sub((in_x - 0.17, 0, 0.35), -1.2), rng, 0.075)
    T.pinwheel(u.sub((in_x - 0.2, 0, 1.35), -1.0), rng)
    T.candle(u.sub((in_x - 0.25, 0, -0.18), 1.0), rng)
    P.crate(u.sub((3.5, 0, 1.7), 0.05), 0.62, 0.3, 0.4, rng=rng)
    T.book_row(u.sub((3.5, 0.05, 1.7), 0.05), rng, 0.5, 0.24)
    r.mark("look_3", (in_x - 0.35, LO, 0.75), 0)

    T.ceiling_lamp(r.sub((-0.5, high(0.6), 0.6)), rng, "palace", high(0.6) - Y - 3.55, 1.35, color=K.paper, reach=8.0)
    home.daylight(r, (2.3, Y + 1.75, -0.55), 0.9, 5.5)          # below the loft
    indoors(H.room, r, roof, hx, hz, FT, TOP)


# ---------------------------------------------------------------- b: the tall house, a counter and somebody who sleeps above it


def shop_room(H, roof, hx, hz, FT, TOP, windows, door):
    """hx along the ridge, which runs from the front to the back; all else in the frame of whoever comes in at the front: x across, z towards the door"""
    r, rng = H.r, H.room.rng
    g = r.sub((0, 0, 0), -PI / 2)
    Y, LO, Z0 = FT + 0.022, FT + 2.48, -0.75                  # floor, loft, and where the loft ends
    home.lining(g, hx, hz, FT, TOP, windows + [door], roof=roof.y, color=dapple(hexcol(0xC7BBA4), 0.08, 1.4, 6.0), frame=K.timber, rng=rng)
    panes(g, hx, hz, FT, windows)
    high = attic(g, roof, hx, hz, TOP, rng, ties=(1.35,))
    w, d = hz - 0.2, hx - 0.2                                 # half the room: across, and from the door to the back
    under_floor(r, w + 0.1, d + 0.1, FT + 0.02)
    home.boards(r, -w + 0.04, w - 0.04, -d + 0.04, d - 0.04, FT + 0.02, rng, FLOOR * 0.9, 0.24, "z")

    # the stove in the middle, its pipe straight up through the whole house, and where people wait
    s = r.sub((0.15, Y, 1.45))
    F.round_stove(s, rng, 0.27, 0.82, high(0.15) - Y + 0.1, color=K.iron, light=1.1)
    F.rug(r.sub((0.15, Y, 1.5)), rng, 2.3, 1.9, "rect", "diamond", (QUILT[1], QUILT[0] * 0.6, K.linen, QUILT[2], QUILT[4]))
    F.long_bench(r.sub((0.15, Y, 2.55)), rng, 1.35, 0.3, 0.38, K.board * 1.25)
    F.pillow(r.sub((0.15, Y, 2.55)), 0.42, 0.07, 0.28, 0.35, 0.38, 0, QUILT[1])
    r.mark("seat_1", (0.0, Y + 0.38, 2.5), PI)
    F.chair(r.sub((-1.0, Y, 1.35), PI / 2 + 0.1), rng, color=OAK, cushion=QUILT[4])

    # the counter, and the wall of drawers behind it
    c = counter(r.sub((-0.7, Y, -0.88)), rng, 2.35)
    desk_bell(c.sub((0.95, 0, 0.08)))
    r.mark("play_n_bell", (0.2, Y, -0.72), 0)
    T.scales(c.sub((0.35, 0, -0.03)), rng)
    T.abacus(c.sub((-0.32, 0, 0.02), 0.12), rng)
    T.oil_lamp(c.sub((-1.0, 0, -0.06)), rng, light=0.0)
    r.mark("look_2", (-1.15, Y, -0.8), 0)
    pigeonholes(r.sub((0.05, Y, -d)), rng, 1.5, 2.08)
    r.mark("look_1", (0.05, Y, -d + 0.4), 0)
    F.stool(r.sub((-0.95, Y, -1.75)), rng, 0.17, 0.44, K.board * 1.3)
    T.drying(r, (-2.3, LO - 0.16, -1.3), (0.5, LO - 0.16, -1.3), rng, ("herbs", "herbs", "garlic", "herbs", "persimmons"))

    # one cooks where there is room: under the loft on the right
    k = r.sub((w, Y, -2.55), -PI / 2)
    F.cook_stove(k, rng, 1.05, 0.62, 0.6, hexcol(0xBBA88C), top="", pan=False)
    H.room.lamps.pop()
    T.rice_pot(k.sub((0.36, 0.63, 0.22)), rng, 0.12)
    F.shelf(r.sub((-w, Y, -2.55), PI / 2), rng, 1.3, 1.55, 4, ("baskets", "jars+boxes", "bowls+bottles", "jars"), 0.3, K.board)
    P.barrel(r.sub((w - 0.36, Y, 2.35)), 0.27, 0.6)

    # the front corner: pegs, boots, brooms, an old clock that has stopped like all the others
    f = r.sub((0, Y, d), PI)
    F.umbrella_stand(f.sub((1.0, 0, 0.24)), rng, 2, 2, color=K.indigo)
    T.shoes(f.sub((2.72, 0, 0.18), 0.0), rng, ("boots", "clogs"), 0.26)
    T.pegs(r.sub((-w, Y + 1.72, 2.95), PI / 2), rng, ("scarf", "bag"), 0.4, K.timber, (RED, K.board, K.indigo))
    F.tall_clock(r.sub((w, Y, 0.2), -PI / 2), rng, color=K.timber * V(1.4, 1.05, 0.8), hour=(11, 55))
    red_paper(f.sub((1.02, 1.62, 0.02)), 0.3)

    # up the stair along the wall
    home.flight(r.sub((1.83, 0, 0)), (0, Y, 2.0), LO - Y, 2.0 - Z0 - 0.02, 0.86, rng, OAK)
    for i in range(3):
        T.books(r.sub((2.14, Y + (LO - Y) * (2 * i + 3) / 12 + 0.005, 2.0 - (2.0 - Z0) * (2 * i + 2.5) / 12), rng.uniform(-0.3, 0.3)), rng, 3 - i % 2)
    home.boards(r, -w, w, -d, Z0, LO + 0.004, rng, OAK, 0.22)
    r.add(box(2 * w, 0.02, d + Z0).move(0, LO - 0.045, (Z0 - d) / 2), "wood", K.board * 0.75)
    r.solid((0, LO - 0.06, (Z0 - d - 0.1) / 2), (2 * w + 0.2, 0.12, d + Z0 + 0.1))
    for z in (Z0 - 0.08, -1.7, -2.65):
        r.add(beam([(-w, LO - 0.13, z), (w, LO - 0.13, z)], 0.14, 0.17), "wood", tone(rng, SOOT * 1.2))
    for x in (-2.2, 0.62):
        r.add(box(0.17, LO - Y - 0.1, 0.17, 0.014).move(x, (LO + Y - 0.1) / 2, Z0 - 0.08), "wood", tone(rng, K.timber))
        r.post((x, Y, Z0 - 0.08), 0.1, LO - Y)
    home.rail(r, [(-2.36, LO, Z0 - 0.06), (1.36, LO, Z0 - 0.06)], rng, 0.8, K.timber)

    for sg in (-1, 1):
        knee(r.sub((sg * 2.42, 0, 0), -sg * PI / 2), *((-d, Z0) if sg > 0 else (-Z0, d)), LO, high(2.42), rng)
    # above: a bed under the thatch, a low table at the window
    u = r.sub((0, LO + 0.006, 0))
    F.bed(u.sub((-1.55, 0, -d + 0.1)), rng, 0.95, 1.7, 0.34, OAK, QUILT[:4], K.linen)
    r.mark("bed_1", (-1.55, LO + 0.42, -d + 1.0), 0)
    F.rug(u.sub((0.35, 0, -2.4)), rng, 1.5, 1.2, "rect", "stripe", (QUILT[4], QUILT[0], K.linen, QUILT[2], QUILT[1]))
    t = F.low_table(u.sub((0.45, 0, -d + 0.42)), rng, 0.95, 0.5, 0.3, OAK)
    T.candle(t.sub((-0.36, 0, 0.08)), rng)
    T.brush_pot(t.sub((0.38, 0, -0.1)), rng)
    T.cushion(u.sub((0.45, 0, -d + 1.05)), rng, 0.24, 0.08, QUILT[1])
    r.mark("look_3", (0.45, LO, -d + 0.45), 0)
    F.chest(u.sub((1.6, 0, -d + 0.12)), rng, 0.75, 0.42, 0.42, K.board, K.iron)

    T.ceiling_lamp(r.sub((-1.05, high(1.05), 0.2)), rng, "drum", high(1.05) - Y - 2.55, 1.15, reach=7.0)
    home.daylight(r, (0.9, Y + 1.4, d - 0.6), 0.9, 6.0)
    indoors(H.room, r, roof, hx, hz, FT, TOP, turned=True)


# ---------------------------------------------------------------- c: the small house, for one


def single_room(H, roof, hx, hz, FT, TOP, windows, door):
    r, rng = H.r, H.room.rng
    Y = FT + 0.022
    home.lining(r, hx, hz, FT, TOP, windows + [door], roof=lambda z: roof.y(z), color=dapple(hexcol(0xBFC0AE), 0.08, 1.2, 2.0), frame=K.timber, rng=rng)
    panes(r, hx, hz, FT, windows)
    high = attic(r, roof, hx, hz, TOP, rng, thick=0.46, each=1.25, ties=(-1.25, 1.35))
    under_floor(r, hx - 0.1, hz - 0.1, FT + 0.02)
    home.boards(r, -hx + 0.16, hx - 0.16, -hz + 0.16, hz - 0.16, FT + 0.02, rng, FLOOR * 1.1, 0.22, "z")
    w, d = hx - 0.2, hz - 0.2

    # a stove against the back wall, under the window
    s = r.sub((0.35, Y, -d + 0.62))
    F.round_stove(s, rng, 0.25, 0.78, high(-d + 0.52) - Y + 0.1, light=1.1)
    P.firewood(r.sub((0.72, Y, -d + 0.03)), 0.55, 0.4, rng, 0.3)
    F.rug(r.sub((0.35, Y, 0.0)), rng, 1.7, 1.15, "oval", "braid", (QUILT[0], QUILT[1], K.linen, QUILT[2], QUILT[4]), 0.05)

    # the kang on the left, with its little table
    k = r.sub((-w, Y, -0.93), PI / 2)
    F.kang(k, rng, 2.75, 1.3, 0.42, hexcol(0xB9AF98), OAK, hexcol(0x7E7468), (QUILT[4], QUILT[1], QUILT[2], K.linen), table=False)
    H.room.lamps.pop()
    F.drape(k.sub((-0.12, 0.42, 0.82), PI / 2 - 0.05), rng, 0.8, 1.1, 0.02, 0.0, 0.05, (QUILT[0], QUILT[4], K.linen, QUILT[2]), (5, 6), foot=False)
    F.pillow(k, 0.24, 0.1, 0.44, -0.52, 0.43, 0.86, K.linen, -0.1, ends=QUILT[1])
    r.mark("bed_1", (-w + 0.86, Y + 0.45, -0.93 - 0.05), PI)

    # what this person does all day: the table at the window
    t = r.sub((w - 0.36, Y, 0.0), -PI / 2)
    F.high_table(t, rng, 1.6, 0.68, 0.66, OAK)
    T.oil_lamp(t.sub((-0.62, 0.665, -0.18)), rng, light=0.0)
    T.cup(t.sub((0.6, 0.665, 0.18)), 0.036, 0.05, C.celadon, T.T.tea)
    F.chair(t.sub((0.05, 0, 0.72), PI + 0.2), rng, color=OAK, cushion=QUILT[1])
    r.mark("seat_1", (w - 0.36 - 0.72, Y + 0.4, 0.05), PI / 2)
    r.mark("look_1", (w - 0.4, Y, 0.0), 0)

    # the cupboard, tied shut: cups have flown before
    c = r.sub((1.98, Y, -d))
    F.cupboard(c, rng, 0.98, 1.6, 0.4, OAK * 0.9, ajar=0.0, metal=K.brass)
    for y in (0.72, 1.18):
        c.add(tube([(-0.52, y, 0.02), (-0.51, y, 0.44), (0, y - 0.015, 0.455), (0.51, y, 0.44), (0.52, y, 0.02)], 0.011, 6), "rope", C.cord)
    c.add(tube([V(np.sin(a) * 0.05 - 0.06, 1.17 + 0.03 * np.sin(2 * a), 0.47) for a in np.linspace(0, TAU, 17)[:-1]], 0.009, 5, closed=True), "rope", C.cord)
    for q in ((-0.03, 1.16), (0.02, 1.16)):
        c.add(tube([(q[0], 1.17, 0.47), (q[0] * 2, 1.05, 0.475), (q[0] * 2.4, 1.0, 0.465)], 0.009, 5), "rope", C.cord)
    T.bowls(c.sub((-0.25, 1.62, 0.2)), rng, 4, sticks=False)
    T.bottle(c.sub((0.2, 1.62, 0.2)), rng, "gourd", 0.24, K.leaf_dry)
    r.mark("look_2", (1.98, Y, -d + 0.45), 0)

    # by the door
    f = r.sub((0, Y, d), PI)
    T.shoes(f.sub((0.32, 0, 0.17)), rng, ("boots",), 0.26)
    F.shelf(r.sub((-w, Y, 1.42), PI / 2), rng, 1.05, 0.7, 2, ("baskets", "piles+jars"), 0.3, K.board)
    T.calendar(f.sub((-1.18, 1.62, 0.015)), rng, day="三十")
    r.mark("look_3", (1.18, Y, d - 0.05), 0)
    r.add(rod((-0.45, TOP + 0.01, d - 0.32), (-0.45, TOP + 0.46, d - 0.32), 0.005, 4), "rope", C.cord)
    T.wind_bells(r.sub((-0.45, TOP + 0.02, d - 0.32)), rng, "tubes", 0.42)
    r.mark("play_n_chime", (-0.45, Y, d - 0.35), 0)

    T.scroll_painting(r.sub((-w + 0.02, Y + 1.95, -1.25), PI / 2), rng, "crane", 0.42, 0.85, K.indigo)
    T.herbs(r.sub((-w + 0.05, Y + 1.7, -0.35), PI / 2), rng, 0.32)
    T.garlic(r.sub((-w + 0.05, Y + 1.75, -0.1), PI / 2), rng)
    # under the beams
    T.drying(r, (-1.25, TOP - 0.13, -0.95), (1.35, TOP - 0.13, -0.95), rng, ("persimmons", "corn", "garlic", "herbs", "chillies"))
    T.ceiling_lamp(r.sub((0.25, high(0.75), 0.75)), rng, "drum", high(0.75) - Y - 2.45, 1.0)
    home.daylight(r, (1.6, Y + 1.3, d - 0.6), 0.8, 5.0)
    indoors(H.room, r, roof, hx, hz, FT, TOP, 0.46)


# ---------------------------------------------------------------- ten households


def own(name, seed, lean):
    """what lies in one of the ten houses and in no other, in the axes of its house. lean: the crookedness of that kind of house, see age()"""
    def deco(fn):
        def make():
            m = P.Model(name)
            m.rng = np.random.default_rng(seed)
            m.dim, m.fill = home.DIM, home.FILL
            fn(At(m, yaw=PI), m.rng)
            P.age(m, 0.025, lean)
            m.shapes.clear()
            m.lamps.clear()
            m.save(rays=32, lods=False)
        ALL[name] = make
        return fn
    return deco


ALL = {}
AY, BY, CY = 0.472, 0.472, 0.422                               # the floors, as above
ALO = BLO = 0.45 + 2.486                                       # the lofts
A_PEGS, A_WALL, A_TABLE = (2.5, AY + 1.62, -2.85), (-2.17, AY, 2.9), (3.2, AY + 0.665, 0.72)
B_COUNTER, B_DESK = (-0.7, BY + 0.78, -0.88), (0.45, BLO + 0.305, -3.28)
C_TABLE = (2.54, CY + 0.665, 0.0)


@own("snow_house_a_own", 501, 1.0)
def dahan(r, rng):
    """Dahan's: five pegs for five coats, all empty. A snowman's nose, a sledge"""
    T.pegs(r.sub(A_PEGS), rng, (None,) * 5, 0.145, K.timber)
    u = r.sub((2.25, ALO, 1.45), 1.2)
    for i in range(3):
        u.add(box(0.115, 0.025, 0.86, 0.006).move((i - 1) * 0.125, 0.19, -0.02), "wood", tone(rng, K.grey, 0.2))
    for k in (-1, 1):
        u.add(tube(curve([(k * 0.17, 0.02, -0.4), (k * 0.17, 0.02, 0.3), (k * 0.17, 0.09, 0.46), (k * 0.17, 0.20, 0.5)], 4), 0.016, 5), "wood", K.pale)
        for z in (-0.3, 0.2):
            u.add(rod((k * 0.17, 0.02, z), (k * 0.15, 0.18, z), 0.014, 5), "wood", K.pale)
    T.kite(r.sub((2.7, ALO + 0.72, -1.95), 0.0), rng, 0.8, K.indigo, K.persimmon)
    f = r.sub((*A_WALL[:2], 2.88), PI)
    T.framed(f.sub((0, 1.35, 0)), rng, "moon", 0.42, 0.42)


@own("snow_house_a_2_own", 502, 1.0)
def xiaohan(r, rng):
    """Xiaohan's: rabbit lanterns are made here. Birthday noodles, for a seventh birthday"""
    T.pegs(r.sub(A_PEGS), rng, ("robe", "scarf", "bag"), 0.27, K.timber, (K.indigo, RED, QUILT[4]))
    t = r.sub(A_TABLE)
    q = t.sub((-0.14, 0, 0.12))                               # the noodles, a red egg on them
    T.cup(q, 0.085, 0.075, T.T.white, hexcol(0xC9A35E))
    for i in range(9):
        a = i * 0.7
        q.add(tube([V(np.cos(a + k) * (0.055 - 0.008 * k), 0.078 + 0.006 * np.sin(i + k * 2), np.sin(a + k) * (0.055 - 0.008 * k)) for k in range(5)], 0.004, 4), "paint", T.T.bun)
    q.add(sphere(0.022, 9, 6).scale(1, 0.8, 1.2).move(0.01, 0.09, 0), "paint", RED * 1.2, wear=0.2)
    for i, (x, z, s) in enumerate(((2.2, 1.0, 1.0), (2.45, 1.6, 0.8))):
        rabbit(r.sub((x, ALO, z), 0.5 - 1.6 * i), s, done=i == 0)
    f = r.sub((*A_WALL[:2], 2.88), PI)
    T.masks(f.sub((0, 1.35, 0)), rng, ("rabbit",))
    T.papers(r.sub((3.0, ALO + 0.012, 0.3), 0.6), rng, 5, 0.25)


@own("snow_house_a_3_own", 503, 1.0)
def lichun(r, rng):
    """Lichun's, furthest down and always late: the one clock on the ridge that is already past midnight. A drawing of a very large room"""
    T.pegs(r.sub(A_PEGS), rng, ("hat", None, "bag"), 0.27, K.timber, (K.persimmon, QUILT[4], RED))
    F.tall_clock(r.sub((*A_WALL[:2], 2.88), PI), rng, 0.44, 0.28, 1.9, K.timber * V(1.4, 1.05, 0.8), hour=(12, 5))
    big_room(r.sub((3.5, ALO + 0.88, 1.945), PI), rng)
    r.sub((1.63, AY, 1.42), -0.55).add(box(0.075, 0.005, 0.004).rot_z(0.06).move(-0.02, 1.225, 0.1025), "paint", RED * 1.4)      # on tiptoe
    T.blossom(r.sub((3.75, ALO, 1.4)), rng, 0.6, T.T.pink)
    T.wool_ball(r.sub((2.4, ALO + 0.05, 1.3)), rng, 0.05, K.persimmon)


@own("snow_house_b_own", 511, 4.0)
def aqiao(r, rng):
    """the post: Aqiao sorts here, and Taxue has a bed by the stove. A reply out of the sand"""
    c = r.sub(B_COUNTER)
    for i, (x, z, a, col) in enumerate(((-0.72, 0.1, 0.3, K.paper), (-0.70, 0.08, -0.2, K.sky), (-0.71, 0.11, 0.8, K.linen), (-0.69, 0.09, 0.1, K.ivory), (-0.72, 0.09, -0.5, K.paper))):
        envelope(c.sub((x, 0.0065 * i, z), a), rng, 0.95, col)
    s = c.sub((-0.62, 0, -0.14))                              # half an ounce of sand, and what it fell out of
    s.add(lathe([(0.075, 0), (0.045, 0.014), (0.015, 0.036), (0, 0.04)], 14, 1).move(0.16, 0, 0.02), "paint", T.T.sand, wear=0.9)
    envelope(s.sub((0.27, 0.0, 0.03), 1.2), rng, 0.8, T.T.sand)
    for i, (x, z, w, h, d) in enumerate(((-2.35, 0.55, 0.5, 0.34, 0.4), (-2.42, 0.6, 0.36, 0.22, 0.3), (-2.62, 1.05, 0.34, 0.3, 0.3))):
        parcel(r.sub((x, BY + (0.34 if i == 1 else 0), z), 0.2 - 0.3 * i), rng, w, h, d)
    b = r.sub((1.0, BY + 0.012, 2.0), 0.4)                    # the dog's place
    b.add(lathe([(0, 0.03), (0.26, 0.03), (0.32, 0.09), (0.38, 0.1), (0.41, 0.03), (0.4, 0)], 20, 1).scale(1.15, 1, 0.9), "cloth", QUILT[0] * 1.2)
    T.cup(b.sub((-0.62, 0, 0.1)), 0.09, 0.06, K.linen, V(0.05, 0.07, 0.08))
    b.add(rod((-0.08, 0.075, 0.05), (0.1, 0.075, -0.02), 0.012, 6), "paint", T.T.cream, wear=0.5)
    t = r.sub(B_DESK)
    for i in range(4):
        envelope(t.sub((0.02 + 0.05 * i, 0.0065 * i, 0.02), 0.2 * i), rng, 0.9, K.sky if i == 3 else K.paper)
    T.sea_chart(r.sub((-3.13, BY + 1.62, 0.1), PI / 2), rng, 0.85, 0.58)


@own("snow_house_b_2_own", 512, 4.0)
def sweets(r, rng):
    """the shop on the square: sweets, paper, string. The children owe here, and are owed"""
    c = r.sub(B_COUNTER)
    for i, x in enumerate((-0.78, -0.62)):
        T.plate(c.sub((x + 0.02, 0, 0.1 - 0.2 * i)), rng, ("fruit", "mooncakes")[i], 0.11)
    j = c.sub((0.72, 0, -0.1))                                # fruit on sticks, in a straw bundle
    j.add(lathe([(0, 0), (0.07, 0), (0.075, 0.3), (0, 0.32)], 12, 0.6), "rope", K.straw)
    for i in range(9):
        a, y = i * 2.4, 0.12 + 0.02 * i
        o, e = V(np.sin(a) * 0.05, y, np.cos(a) * 0.05), V(np.sin(a) * 0.17, y + 0.13, np.cos(a) * 0.17)
        j.add(rod(o, e, 0.003, 4), "wood", K.bamboo)
        for k in range(4):
            j.add(sphere(0.017, 7, 5).at(o + (e - o) * (0.42 + 0.17 * k)), "paint", RED * 1.3, wear=0.1)
    T.lantern_row(r, (-2.9, BY + 2.35, 1.35), (0.0, BY + 2.35, 1.35), rng, 5, 0.12, 0.09, (RED * 1.3, K.paper, K.persimmon * 0.9), "春大月")
    rabbit(r.sub((-2.55, BY, 0.75), 0.9), 1.0)
    T.kite(r.sub((-3.13, BY + 1.6, 0.35), PI / 2), rng, 0.7, QUILT[4], K.persimmon)
    t = r.sub(B_DESK)
    T.toy_boat(t.sub((0.05, 0, 0)), rng, 0.2)
    T.tumbler(t.sub((0.22, 0, 0.08)), rng, 0.05)
    T.lantern_row(r, (-0.3, BLO + 2.0, -3.4), (1.2, BLO + 2.0, -3.4), rng, 3, 0.08, 0.08, (K.paper, RED * 1.3), "月")


@own("snow_house_b_3_own", 513, 4.0)
def inn(r, rng):
    """the inn above the lake: one night has been running on the slate for seventy years"""
    c = r.sub(B_COUNTER)
    for i in range(6):                                        # keys on their boards
        f = c.sub((-0.92 + 0.09 * i, 0.004, 0.17), rng.uniform(-0.3, 0.3))
        f.add(box(0.045, 0.01, 0.1).move(0, 0.005, 0), "wood", tone(rng, K.pale))
        f.add(rod((0, 0.012, -0.05), (0, 0.012, -0.12), 0.004, 4), "metal", K.brass, wear=0.4)
    T.open_book(c.sub((-0.72, 0, -0.08)), rng, 0.2, 0.26, None)
    T.tea_set(c.sub((0.72, 0, 0.0), 0.3), rng, 4, hexcol(0x8FA8A0))
    for i, x in enumerate((-1.02, -0.78, -0.54)):             # guests' slippers by the bench
        T.shoes(r.sub((x + 0.15, BY, 2.95), PI), rng, ("cloth",), 0.24, colors=(QUILT[i], RED, K.indigo))
    s = r.sub((-3.13, BY + 1.62, 0.55), PI / 2)               # the slate, one stroke for each evening
    s.add(box(0.72, 0.62, 0.03).move(0, 0, 0.015), "wood", K.timber)
    s.add(box(0.64, 0.54, 0.01).move(0, 0, 0.032), "stone", V(0.03, 0.035, 0.04))
    for j in range(5):
        for i in range(8):
            f = s.sub((-0.27 + 0.077 * i, 0.2 - 0.1 * j, 0.0385))
            for k in range(4):
                f.add(box(0.0035, 0.055, 0.001).rot_z(rng.uniform(-0.1, 0.1)).move(-0.018 + 0.011 * k, 0, 0), "paint", K.linen)
            f.add(box(0.055, 0.0035, 0.001).rot_z(0.4).move(0, 0, 0.001), "paint", K.linen)
    for k in range(3):
        T.quilt(r.sub((1.72, BLO + (0.42 if k == 0 else 0.0), -3.1 + (0.0 if k == 0 else 0.62 * k)), -0.1 * k), rng, 0.7, 0.45, (QUILT[k], QUILT[k + 1], K.linen), pillow=False)
    t = r.sub(B_DESK)
    T.open_book(t.sub((0.02, 0, 0)), rng, 0.19, 0.25, None)
    g = T.lying(t, (0.12, 0.022, 0.07))                        # a corner of a very large foot
    g.add(T.group([T.disc(0.055, 14, 0.03, -0.01, 0.7)] + [T.disc(0.014, 9, -0.028 + 0.035 * i, 0.05 + 0.012 * (i % 3 > 0)) for i in range(4)]), "paper", T.T.ink)


@own("snow_house_c_own", 521, 7.0)
def ringer(r, rng):
    """who rings the bell of the tower, or did: rope, gloves for the ears, a small bell to stay in practice"""
    t = r.sub(C_TABLE, -PI / 2)
    T.cord(t, curve([(-0.35, 0.02, 0.1), (-0.1, 0.02, 0.2), (0.15, 0.02, 0.05), (0.3, 0.02, 0.22), (0.42, 0.0, 0.36), (0.44, -0.3, 0.38), (0.4, -0.62, 0.45)], 6), 0.018, K.straw, 7)
    b = t.sub((0.12, 0.0, -0.14))
    b.add(lathe([(0.062, 0.0), (0.07, 0.004), (0.06, 0.05), (0.046, 0.1), (0.02, 0.12), (0, 0.122)], 16, 0.9), "metal", K.bronze, wear=0.4)
    b.add(rod((0, 0.12, 0), (0, 0.2, 0), 0.012, 7), "wood", K.timber)
    isles.coil(r.sub((-2.75, CY + 0.72, 1.55)), 0.13, 4, 0.02)
    isles.coil(r.sub((-1.62, CY, 1.65), 0.4), 0.26, 6, 0.028)
    T.pegs(r.sub((1.15, CY + 1.62, -2.39)), rng, ("scarf",), 0.3, K.timber, (K.indigo,))


@own("snow_house_c_2_own", 522, 7.0)
def knitter(r, rng):
    """who made the five coats: wool, a wheel, a sixth coat"""
    t = r.sub(C_TABLE, -PI / 2)
    T.wool_basket(t.sub((-0.22, 0, -0.08)), rng, 0.15, 0.13, (K.indigo, RED, K.persimmon, T.T.cream, QUILT[4]), False)
    F.folded(t, rng, 0.34, 0.08, 0.3, 0.22, 0, 0.0, K.persimmon * 0.8, 3, 0.15)
    T.wool_ball(t.sub((0.45, 0.04, 0.2)), rng, 0.04, RED)
    T.spinning_wheel(r.sub((-1.75, CY, 1.72), 0.3), rng, 0.25)
    T.robe(r.sub((-1.2, CY + 1.92, -2.36)), rng, K.persimmon * 0.75, K.linen, K.indigo, 0.75, 0.34)
    for i, y in enumerate((0.76, 1.22)):                       # she ties her cupboard with wool
        r.add(tube([V(1.98 - 0.525 + 1.05 * k / 24, CY + y + 0.022 * np.sin(k * 1.6), -2.4 + 0.462) for k in range(25)], 0.01, 5), "rope", (RED, K.indigo)[i] * 1.3)
    T.cat(r.sub((-0.62, CY + 0.012, -0.05), 0.6), rng, "tabby")


@own("snow_house_c_3_own", 523, 7.0)
def fisher(r, rng):
    """who fishes through the ice of the lake: a net, floats of green glass. In one of them is something"""
    t = r.sub(C_TABLE, -PI / 2)
    glass = t.sub((-0.12, 0, -0.02))
    T.floats(glass, rng, 1, 0.12, (T.T.glass,))
    isl = glass.sub((0.0, 0.1, 0.0))
    for i in range(5):                                         # islands, no larger than crumbs
        a = i * 1.3
        isl.add(sphere(0.011 - 0.001 * i, 6, 4).scale(1, 0.6, 1).move(np.sin(a) * 0.045, -0.01 + 0.008 * (i % 3), np.cos(a) * 0.045), "paint", hexcol(0x4E7046))
    T.shells(t.sub((0.3, 0, 0.12)), rng, 3, 0.2)
    isles.net(r, (-2.7, CY + 1.9, 1.05), (-1.25, CY + 1.95, 2.3), 0.9, rng, 0.25, 0.14)
    isles.dried_fish(r, (-1.2, CY + 1.95, 0.1), (1.3, CY + 1.95, 0.1), rng, 8)
    P.bucket(r.sub((-1.55, CY, 1.9)))
    f = r.sub((1.45, CY, 2.25))
    f.add(rod((0, 0, 0), (0.12, 1.75, 0.1), 0.014, 6), "wood", K.bamboo)
    f.add(rod((0.09, 0, -0.02), (0.18, 1.6, 0.1), 0.018, 6), "wood", K.pale)
    f.add(lathe([(0.0, 0), (0.02, 0.1), (0.018, 0.3), (0, 0.3)], 6).move(0.09, 0, -0.02), "metal", K.iron, wear=0.5)


@own("snow_house_c_4_own", 524, 7.0)
def writer(r, rng):
    """who writes to whoever sits at the desk: blue envelopes, a very large hand, many beginnings"""
    t = r.sub(C_TABLE, -PI / 2)
    T.papers(t.sub((-0.05, 0, 0.08)), rng, 4, 0.12)
    T.ink_stone(t.sub((0.36, 0, -0.12)), rng)
    for i in range(6):
        envelope(t.sub((-0.45 + 0.006 * i, 0.0065 * i, 0.12), 0.06 * (i % 3)), rng, 1.0, K.indigo * 2.0 + 0.04, big=True)
    for i in range(7):                                         # what did not get past the first line
        a, q = rng.uniform(0, TAU), rng.uniform(0.15, 0.45)
        r.add(isles.pebble(0.045, int(rng.integers(1 << 30)), (1, 0.9, 1)).move(1.45 + np.sin(a) * q * 0.7, CY + 0.045, 0.75 + np.cos(a) * q), "paper", tone(rng, K.paper))
    T.scroll_painting(r.sub((-1.12, CY + 2.0, -2.38)), rng, "mountains", 0.44, 0.95, K.indigo, K.paper)
    T.books(r.sub((-1.4, CY, 1.75), 0.4), rng, 9, floor=True)
    T.books(r.sub((-1.55, CY, 2.05), 0.1), rng, 5, floor=True)
    T.scroll_jar(r.sub((1.5, CY, 2.15)), rng, 6, 0.1, 0.3)


def rabbit(at, s=1.0, done=True):
    """a paper rabbit on four small wheels; its frame of bamboo shows where the paper is still missing"""
    body = [V(0.17, 0.14, 0), V(0.1, 0.17, 0), V(0, 0.18, 0), V(-0.1, 0.17, 0), V(-0.17, 0.13, 0)]
    rad = [0.02, 0.09, 0.115, 0.1, 0.03]
    at = At(at.m, at.p, at.yaw, s)
    for i in range(1, 4):
        at.add(tube([body[i] + V(0, np.cos(a) * rad[i], np.sin(a) * rad[i]) for a in np.linspace(0, TAU, 13)[:-1]], 0.004, 4, closed=True), "wood", K.bamboo)
    if done:
        at.add(tube(body, np.array(rad) * 0.97, 12), "paper", K.paper, glow=0.3, phase=0.3)
        at.add(sphere(0.035, 8, 6).move(-0.19, 0.17, 0), "paper", K.paper, glow=0.3, phase=0.3)
    else:
        for a in np.linspace(0, TAU, 7)[:-1]:
            at.add(tube([p + V(0, np.cos(a) * q, np.sin(a) * q) for p, q in zip(body, rad)], 0.0035, 4), "wood", K.bamboo)
    at.add(sphere(0.075, 12, 8).scale(1.15, 1, 0.95).move(0.2, 0.28, 0), "paper", K.paper, glow=0.3, phase=0.3)
    for k in (-1, 1):
        at.add(sphere(1.0, 10, 6).scale(0.02, 0.085, 0.03).rot_z(0.35).move(0.165, 0.4, k * 0.035), "paper", K.paper, glow=0.3, phase=0.3)
        at.add(sphere(0.011, 7, 5).move(0.265, 0.295, k * 0.04), "paint", RED)
        for x in (-0.11, 0.11):
            at.add(lathe([(0, -0.01), (0.035, -0.01), (0.035, 0.01), (0, 0.01)], 12).rot_x(PI / 2).move(x, 0.035, k * 0.09), "wood", RED * 0.9)
    at.add(tube([(0.25, 0.1, 0), (0.4, 0.02, 0.05), (0.55, 0.006, -0.03), (0.68, 0.006, 0.06)], 0.004, 4), "rope", RED)


def big_room(at, rng):
    """what the monkey drew: a very large room, a desk, a lamp, and on the desk a ball with mountains in it"""
    w, h = 0.62, 0.46
    ink = T.T.ink
    at.add(box(w, h, 0.004).rot_z(0.03), "paper", K.paper)
    line = lambda pts, k=0.008: T.stroke(pts, k, "even")
    s = [line([(-0.27, -0.12), (0.27, -0.12)], 0.01), line([(-0.22, -0.12), (-0.22, -0.2)]), line([(0.22, -0.12), (0.22, -0.2)]),
         line([(-0.28, 0.19), (-0.16, 0.11), (0.16, 0.11), (0.28, 0.19)]), line([(-0.16, 0.11), (-0.16, -0.11)], 0.005), line([(0.16, 0.11), (0.16, -0.11)], 0.005),
         line([(0.17, -0.115), (0.17, 0.0), (0.1, 0.05)]), line([(0.05, 0.03), (0.1, 0.05), (0.15, 0.02)], 0.012)]
    s += [line([(-0.06 + np.cos(a) * 0.055, -0.055 + np.sin(a) * 0.055) for a in np.linspace(0, TAU, 21)], 0.006)]
    s += [line([(-0.1, -0.085), (-0.075, -0.045), (-0.06, -0.07), (-0.04, -0.035), (-0.018, -0.085)], 0.005)]
    at.add(T.group(s).move(0, 0, 0.004), "paper", ink)
    for x in (-0.28, 0.28):
        at.add(sphere(0.008, 6, 4).move(x, h / 2 - 0.03, 0.005), "metal", K.brass)


def parcel(at, rng, w, h, d):
    """something for somebody, in brown paper and string"""
    at.add(box(w, h, d, 0.02).move(0, h / 2, 0), "paper", tone(rng, hexcol(0x9A8058), 0.1))
    for a in (box(0.012, h + 0.008, d + 0.008), box(w + 0.008, h + 0.008, 0.012)):
        at.add(a.move(0.02, h / 2, 0.01), "rope", C.cord)
    at.add(box(w * 0.4, 0.002, d * 0.3).move(-w * 0.18, h + 0.001, d * 0.25), "paper", K.paper)
    at.add(sphere(0.014, 6, 4).scale(1, 0.5, 1).move(0.02, h + 0.006, 0.01), "paint", RED)


if __name__ == "__main__":
    for k in sys.argv[1:] or ALL:
        ALL[k]()
