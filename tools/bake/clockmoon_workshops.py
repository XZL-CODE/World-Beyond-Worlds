"""What is behind the doors of three houses of World 4: the clock-maker's, the bell-ringer's and the fox's. The houses themselves are drawn in
clockmoon_props.py, which calls these; how a house with a room in it is put together: home.py. What moves in them: worlds/clockmoon/houses.gd."""
import numpy as np

import clockmoon_props as P
import furniture as F
import home
import trifles as T
from clockmoon_props import K, cog, dapple, dial, patina, tone
from isles_buildings import PI, At, beam, block, box, build, firewood, gable, panel, rubble, sheet, wrap, basket, crate, barrel, jar
from kit import C, TAU, V, Part, arc, curve, cylinder, extrude, hexcol, icosphere, lathe, norm, rod, sphere, tube

rim = lambda q, y, a: np.stack([q * np.sin(a), 0 * a + y, q * np.cos(a)], 1)      # points round the middle, a from the front (+z) towards the right (+x)
IVORY, RED, TEAL, WARM = K.ivory, hexcol(0x8A4636), hexcol(0x3E5A5C), hexcol(0x8C6B50)


# ---------------------------------------------------------------- round walls


def stone_ring(h, rng, R, y0, y1, holes, size, color, proud, taper):
    """a round wall of rubble with doorways in it. holes: (angle, half their width, their top)"""
    holes = sorted((a % TAU * R, w, t) for a, w, t in holes)
    face = lambda x, w, lo, hi: h.add(wrap(p[0].move(x, lo, 0), R, taper), "stone", p[1]) if (p := rubble(rng, w, hi - lo, size, color, proud)) else None
    for (x, w, top), (x2, w2, _) in zip(holes, holes[1:] + [(holes[0][0] + TAU * R, holes[0][1], 0)]):
        face(x + w, x2 - w2 - x - w, y0, y1)
        face(x - w, 2 * w, top, y1)


def ring_wall(h, r0, r1, y0, y1, gaps=(), step=0.4):
    """what one bumps into of a round wall. gaps: (angle, half their width as an angle, their top)"""
    gaps = sorted((a - w, a + w, t) for a, w, t in gaps) or [(0, 0, y1)]
    for (_, a0, _), (a1, _, _) in zip(gaps, gaps[1:] + [(gaps[0][0] + TAU, 0, 0)]):
        k = int(np.ceil((a1 - a0) / step))
        for i in range(k):
            w = 2 * r1 * np.tan((a1 - a0) / k / 2)
            h.sub((0, 0, 0), a0 + (a1 - a0) * (i + 0.5) / k).solid((0, (y0 + y1) / 2, (r0 + r1) / 2), (w, y1 - y0, r1 - r0))
    for a0, a1, top in gaps:
        if y1 - top > 0.02 and a1 > a0:
            h.sub((0, 0, 0), (a0 + a1) / 2).solid((0, (top + y1) / 2, (r0 + r1) / 2), (2 * r1 * np.tan((a1 - a0) / 2) + 0.1, y1 - top, r1 - r0))


def straw_ceiling(k, roof, half, run, off, rng, tie=None):
    """what one sees of a steep roof from below: boards black with smoke, rafters, purlins, a tie beam. roof: Hands; half: along the ridge"""
    s = np.linspace(-run, run, 23)
    y = np.array([roof.y(z) for z in s]) - off
    q = np.stack([np.stack([0 * s + x, y, s], 1) for x in np.linspace(-half, half, 5)])
    k.add(sheet(q, (0, -1, 0)), "wood", dapple(K.old_straw * 1.1, 0.25, 0.8, 3.0, K.board))
    for x in np.linspace(-half + 0.12, half - 0.12, max(3, round(half / 0.42))):
        for sg in (-1, 1):
            z = sg * np.linspace(0.05, run, 5)
            k.add(beam(np.stack([0 * z + x, [roof.y(q) - off - 0.07 for q in z], z], 1), 0.09, 0.11), "wood", tone(rng, K.timber, 0.15))
    k.add(beam([(-half, roof.y(0) - off - 0.16, 0), (half, roof.y(0) - off - 0.16, 0)], 0.16, 0.2), "wood", K.timber)
    if tie is not None:
        for x in np.linspace(-half + 0.55, half - 0.55, 2):
            k.add(beam([(x, tie, -run + 0.05), (x, tie, run - 0.05)], 0.14, 0.17), "wood", tone(rng, K.timber))
            k.add(box(0.1, roof.y(0) - off - tie, 0.1).move(x, (roof.y(0) - off + tie) / 2, 0), "wood", tone(rng, K.timber))


def paper_window(at, w, h, rng, glow=0.24, wood=K.timber):
    """a window from within, its sill in the origin: paper over bars in a frame that lies on the wall"""
    at.add(F.quad(-w / 2, w / 2, 0, h, 0.012), "paper", K.paper, glow=glow, phase=rng.uniform())
    for s in (-1, 1):
        at.add(box(0.08, h + 0.12, 0.07).move(s * (w / 2 + 0.02), h / 2, 0.02), "wood", tone(rng, wood))
    at.add(box(w + 0.2, 0.08, 0.075).move(0, h + 0.03, 0.02), "wood", tone(rng, wood))
    at.add(box(w + 0.26, 0.05, 0.15).move(0, -0.02, 0.05), "wood", tone(rng, wood))
    nx, ny = max(2, round(w / 0.24)), max(2, round(h / 0.26))
    for i in range(1, nx):
        at.add(box(0.018, h, 0.024, skip="-z-y+y").move(-w / 2 + w * i / nx, h / 2, 0.02), "wood", wood * 0.8)
    for i in range(1, ny):
        at.add(box(w, 0.018, 0.024, skip="-z-x+x").move(0, h * i / ny, 0.022), "wood", wood * 0.8)


# ---------------------------------------------------------------- clocks


def small_cog(at, z, mod, h, spokes, color=K.brass, seed=0, turn=0.0, wear=0.45):
    """a wheel upright in the xy plane as cog() makes it, for the hand's breadth: few triangles"""
    paint = patina(color, seed)
    r = z * mod / 2
    root, inner = r - 1.1 * mod, r - 2.6 * mod
    add = lambda p: at.add(p.rot_z(turn), "metal", paint, wear=wear)
    add(lathe([(inner, -h / 2), (root, -h / 2), (root, h / 2), (inner, h / 2), (inner, -h / 2)], 24, 0.5).rot_x(PI / 2))
    for i in range(z):
        add(extrude([(-0.85 * mod, root - 0.01), (0.85 * mod, root - 0.01), (0.4 * mod, r + mod * 0.9), (-0.4 * mod, r + mod * 0.9)], h * 0.94).move(0, 0, -h * 0.47).rot_z(i * TAU / z))
    for i in range(spokes):
        add(box(mod * 0.8, inner * 0.95, h * 0.6).move(0, inner * 0.55, 0).rot_z((i + 0.5) * TAU / spokes))
    add(lathe([(0, -h * 0.65), (inner * 0.28, -h * 0.65), (inner * 0.28, h * 0.65), (0, h * 0.65)], 12, 0.5).rot_x(PI / 2))


class Clocks:
    """counts them, for the words in text/home.gd have to be true"""
    def __init__(self, r, rng):
        self.r, self.rng, self.n, self.bobs = r, rng, 0, 0

    def swing(self, at, p):
        """a small pendulum hangs here (worlds/clockmoon/houses.gd): the model clock_house_bob"""
        self.bobs += 1
        at.mark(f"tick_{self.bobs}", p)

    def face(self, at, r, color=IVORY, rim_=K.brass, kind="metal", minutes=715.0, deep=0.03):
        """a small dial, its middle in the origin, five to twelve"""
        self.n += 1
        at.add(F.disc(0, 0, r, deep, 20), "paint", color, wear=0.35)
        at.add(lathe([(r * 1.16, 0), (r * 1.16, deep * 0.9), (r * 1.08, deep + 0.012), (r * 0.98, deep + 0.004)], 20, 0.5).rot_x(PI / 2), kind, rim_, wear=0.4)
        ink = Part()
        for i in range(12):
            big = i % 3 == 0
            ink.merge(F.quad(-r * (0.045 if big else 0.025), r * (0.045 if big else 0.025), r * (0.7 if big else 0.8), r * 0.9, deep + 0.002).rot_z(-i * TAU / 12))
        for t, l, w, z in ((minutes / 720, 0.5, 0.07, 0.006), (minutes / 60, 0.8, 0.05, 0.010)):
            ink.merge(F.flat([(0, -r * 0.16), (r * w, r * l * 0.45), (0, r * l), (-r * w, r * l * 0.45)], deep + z).rot_z(-t * TAU))
        at.add(ink, "paint", K.ink * 0.8, wear=0.3)
        at.add(F.disc(0, 0, r * 0.07, deep + 0.013, 8), "metal", K.brass, wear=0.3)

    def round(self, at, r, rim_=K.brass, kind="metal", color=IVORY):
        at = at.sub((0, 0, 0.0))
        self.face(at, r, color, rim_, kind, deep=0.06)

    def house(self, at, s=1.0, wood=K.board, color=IVORY):
        """a little house with a gable; its pendulum and two fir cones hang out below"""
        f = At(at.m, at.p, at.yaw, at.size * s)
        rng = self.rng
        f.add(box(0.27, 0.30, 0.13).move(0, 0, 0.065), "wood", tone(rng, wood))
        f.add(extrude([(-0.135, 0), (0.135, 0), (0, 0.15)], 0.125).move(0, 0.15, 0.0), "wood", tone(rng, wood))
        for k in (-1, 1):
            f.add(box(0.245, 0.02, 0.19).rot_z(-k * 0.84).move(k * 0.082, 0.235, 0.085), "wood", tone(rng, K.timber))
        f.add(box(0.31, 0.022, 0.17).move(0, -0.155, 0.075), "wood", tone(rng, K.timber))
        f.add(box(0.05, 0.06, 0.012).move(0, 0.205, 0.128), "wood", RED)
        self.face(f.sub((0, -0.01, 0.115)), 0.098, color, K.brass, "metal")
        for x, l in ((-0.075, 0.42), (0.085, 0.29)):
            f.add(rod((x, -0.16, 0.06), (x, -l, 0.06), 0.0035, 3), "metal", K.brass, wear=0.4)
            f.add(lathe([(0, -0.12), (0.02, -0.09), (0.028, -0.05), (0.018, 0), (0, 0.004)], 7).move(x, -l, 0.06), "metal", K.bronze, wear=0.5)
        self.swing(f, (0.005, -0.165, 0.09))

    def drop(self, at, r=0.15, wood=K.timber, color=IVORY):
        """a round dial over a glazed box in which the pendulum goes"""
        rng = self.rng
        l = r * 2.5
        at.add(box(r * 1.35, l, 0.02).move(0, -r - l / 2 + 0.03, 0.012), "wood", wood * 0.45)
        for k in (-1, 1):
            at.add(box(0.026, l, 0.11).move(k * r * 0.68, -r - l / 2 + 0.03, 0.055), "wood", tone(rng, wood))
        at.add(box(r * 1.5, 0.03, 0.13).move(0, -r - l + 0.03, 0.06), "wood", tone(rng, wood))
        at.add(lathe([(r * 1.24, 0), (r * 1.24, 0.09), (r * 1.18, 0.11), (r * 1.0, 0.11)], 20, 0.5).rot_x(PI / 2), "wood", tone(rng, wood), wear=0.4)
        self.face(at.sub((0, 0, 0.09)), r, color, K.brass, "metal")
        self.swing(at, (0, -r * 0.95, 0.06))

    def tall(self, at, **k):
        F.tall_clock(at, self.rng, hour=(11, 55), **k)
        self.n += 1

    def table(self, at, r=0.085, wood=K.board, color=IVORY):
        """stands on a shelf"""
        rng = self.rng
        at.add(box(r * 2.7, 0.03, 0.13).move(0, 0.015, 0), "wood", tone(rng, K.timber))
        at.add(box(r * 2.3, r * 2.5, 0.1).move(0, 0.03 + r * 1.25, 0), "wood", tone(rng, wood))
        x = np.linspace(-1, 1, 9)
        at.add(extrude(np.stack([x * r * 1.25, 0.6 * r * (1 - x * x) ** 0.7], 1), 0.11).move(0, 0.03 + r * 2.5, -0.055), "wood", tone(rng, wood))
        self.face(at.sub((0, 0.03 + r * 1.3, 0.05)), r, color, K.brass, "metal", deep=0.012)


def moving_parts():
    """what the clock-maker's house and the bell-ringer's have hanging about: models of their own, for houses.gd moves them"""
    m, rng, h = build("clock_house_pendulum", 1511)          # hangs from its origin, 7.45 m down to its point
    h.add(rod((0, 0.05, 0), (0, -6.95, 0), 0.02, 6), "metal", K.bronze, wear=0.5)
    for y in (-2.3, -4.55):
        h.add(lathe([(0.02, -0.05), (0.034, -0.03), (0.034, 0.03), (0.02, 0.05)], 8).move(0, y, 0), "metal", K.brass, wear=0.4)
    h.add(lathe([(0, 0), (0.05, 0.004), (0.21, 0.03), (0.235, 0.055), (0.235, 0.075), (0.21, 0.1), (0.05, 0.126), (0, 0.13)], 32, 0.5).rot_x(PI / 2).move(0, -7.02, -0.065), "metal", patina(K.brass * 1.1, 3, 0.25), wear=0.25)
    for z in (-0.068, 0.068):
        h.add(cylinder(0.03, 0.012, 10).rot_x(PI / 2).move(0, -7.02, z), "metal", K.iron, wear=0.5)
    h.add(lathe([(0, -7.45), (0.013, -7.38), (0.03, -7.24), (0, -7.24)], 8, 0.8), "metal", K.iron, wear=0.4)
    m.save(rays=16, floor=None, quiet=True)
    for name, z, col, sp in (("clock_house_wheel", 30, K.brass, 6), ("clock_house_wheel_b", 15, K.copper, 5)):
        m, rng, h = build(name, 1512)
        cog(h, z, 0.05, 0.07, sp, color=col, seed=z, stand=True, hub=0.16)
        m.save(rays=16, floor=None, quiet=True)
    m, rng, h = build("clock_house_bob", 1514)
    h.add(rod((0, 0, 0), (0, -0.23, 0), 0.004, 4), "metal", K.bronze, wear=0.4)
    h.add(lathe([(0, 0), (0.034, 0.006), (0.034, 0.012), (0, 0.018)], 14).rot_x(PI / 2).move(0, -0.235, -0.009), "metal", K.brass * 1.2, wear=0.2)
    m.save(rays=8, floor=None, quiet=True)
    m, rng, h = build("bell_tower_bell", 1531)               # a hand bell on its strap, 0.26 m down
    h.add(tube([V(np.cos(a) * 0.03, -0.05 + np.sin(a) * 0.05, 0) for a in np.linspace(-0.6, PI + 0.6, 9)], 0.006, 5), "rope", RED)
    h.add(lathe([(0.072, -0.26), (0.08, -0.26), (0.074, -0.22), (0.058, -0.16), (0.052, -0.12), (0.03, -0.09), (0, -0.085)], 16, 0.6), "metal", patina(K.bronze * 1.2, 4, 0.5), wear=0.4)
    h.add(lathe([(0, -0.1), (0.045, -0.13), (0.07, -0.258)][::-1], 14).invert(), "metal", K.bronze * 0.35, wear=0.6)
    h.add(sphere(0.014, 8, 5).move(0, -0.262, 0), "metal", K.iron, wear=0.5)
    m.save(rays=12, floor=None, quiet=True)


# ---------------------------------------------------------------- Geng's house


def clock_room(H, R0, FOOT, LOFT, bay, shop, roof):
    """below one lives round the pendulum, above one sleeps behind the great dial, and through the wall is the workshop.
    bay: (half its width, z of its front, its ceiling, height of the dial's middle); shop: (frame, hx, hz, height of its walls)"""
    r, rng = H.r, H.r.m.rng
    m = r.m
    IN, TOP, Y, G = 3.08, 7.55, FOOT + 0.022, LOFT + 0.004
    HOLE = 0.84                                       # round the pendulum
    lime = dapple(hexcol(0xCDBE9F), 0.09, 1.7, 4.0, K.old_straw)
    oak = hexcol(0x7C5E44)
    clocks = Clocks(r, rng)
    wall = lambda a, y=Y, d=0.0, turn=0.0: r.sub(((IN - d) * np.sin(a), y, (IN - d) * np.cos(a)), a + PI + turn)
    bw, bz, bt, by = bay
    ba = np.arcsin(bw / IN)
    # the wall, a skirting, a rail half way up, timbers
    holes = [(-0.56, FOOT, 0.56, FOOT + 2.02), (PI / 2 * IN - 0.62, FOOT, PI / 2 * IN + 0.62, FOOT + 2.06), (-ba * IN, LOFT, ba * IN, bt)]
    r.add(wrap(panel((-PI * IN, PI * IN), (FOOT, TOP + 0.15), holes, bare=range(3), step=0.5).invert(), IN), "plaster", lime, wear=0.3)
    for a0, a1 in ((0.32, PI / 2 - 0.26), (PI / 2 + 0.26, TAU - 0.32)):
        a = np.linspace(a0, a1, int((a1 - a0) / 0.12) + 2)
        r.add(sheet(np.stack([rim(IN - 0.03, FOOT, a), rim(IN - 0.03, FOOT + 0.75, a)]), lambda p: -p * [1, 0, 1]), "wood", dapple(oak * 0.72, 0.2, 0.35, 2.0))
        r.add(beam(rim(IN - 0.035, FOOT + 0.78, a), 0.07, 0.06), "wood", K.timber)
    a = np.linspace(ba + 0.04, TAU - ba - 0.04, 40)
    r.add(beam(rim(IN - 0.04, TOP - 0.02, a), 0.12, 0.2), "wood", K.timber)
    for a in [i * TAU / 10 for i in (2, 3, 4, 5, 6, 7, 8)]:
        r.sub((0, 0, 0), a).add(box(0.13, TOP - LOFT, 0.1).move(0, (TOP + LOFT) / 2, IN - 0.04), "wood", tone(rng, K.timber))
    # the hat of the roof from below, with its rafters, and the beam that carries the pendulum
    a = np.linspace(0, TAU, 41)
    r.add(sheet(np.stack([rim(q, y, a) for q, y in ((IN + 0.05, TOP + 0.1), (2.1, 8.95), (1.2, 10.2), (0.05, 11.7))]), lambda p: V(0, 8.0, 0) - p), "wood", dapple(K.old_straw * 1.15, 0.25, 0.8, 3.0, K.board))
    for i in range(12):
        s = r.sub((0, 0, 0), (i + 0.5) * TAU / 12)
        s.add(beam([(0, TOP + 0.02, IN - 0.02), (0, 8.87, 2.02), (0, 11.5, 0.1)], 0.1, 0.12), "wood", tone(rng, K.timber, 0.15))
    for sg in (-1, 1):
        r.add(beam([(-2.45, 8.28, sg * 0.2), (2.45, 8.28, sg * 0.2)], 0.16, 0.24), "wood", tone(rng, K.timber))
    r.add(box(0.34, 0.1, 0.56).move(0, 8.42, 0), "metal", K.iron, wear=0.6)
    r.add(rod((0, 8.36, -0.3), (0, 8.36, 0.3), 0.03, 8), "metal", K.brass, wear=0.3)
    r.mark("swing", (0, 8.35, 0))
    # floors
    home.disc_boards(r, IN + 0.03, Y, rng, oak)
    S0, S1, OPEN, NEAR = -0.60, -2.02, -0.92, 2.06     # the stair climbs from S0 to S1 along the wall; the hole above it begins at OPEN, NEAR metres from the middle
    turn = np.linspace(0, TAU, 61)
    clear = lambda b: not (S1 < (b + PI) % TAU - PI < OPEN)
    for b0, b1 in zip(turn[:-1], turn[1:]):
        b = np.linspace(b0 + 0.002, b1 - 0.002, 2)
        out = clear(b.mean())
        cuts = [HOLE, rng.uniform(1.5, 1.9), NEAR] + ([rng.uniform(2.3, 2.8), IN + 0.02] if out else [])
        for q0, q1 in zip(cuts[:-1], cuts[1:]):
            r.add(sheet(np.stack([rim(q0 + 0.003, LOFT, b), rim(q1, LOFT, b)]), (0, 1, 0)).shift_uv(rng.uniform(0, 5), b0), "wood", tone(rng, oak, 0.16))
        far = IN + 0.02 if out else NEAR
        b = np.array([b0, b1])
        r.add(sheet(np.stack([rim(HOLE, LOFT - 0.012, b), rim(far, LOFT - 0.012, b)]), (0, 1, 0)), "wood", oak * 0.3)      # no light through the cracks
        r.add(sheet(np.stack([rim(HOLE, LOFT - 0.05, b), rim(far, LOFT - 0.05, b)]), (0, -1, 0)), "wood", tone(rng, K.board * 0.9, 0.12))
    inward = lambda p: -p * [1, 0, 1]
    r.add(sheet(np.stack([rim(HOLE, LOFT - 0.2, turn), rim(HOLE, LOFT + 0.03, turn)]), inward), "wood", K.timber)
    r.add(sheet(np.stack([rim(HOLE + 0.09, LOFT - 0.2, turn), rim(HOLE + 0.09, LOFT - 0.05, turn)]), lambda p: p * [1, 0, 1]), "wood", K.timber)
    r.add(sheet(np.stack([rim(HOLE, LOFT - 0.2, turn), rim(HOLE + 0.09, LOFT - 0.2, turn)]), (0, -1, 0)), "wood", K.timber)
    b = np.linspace(S1, OPEN, 16)
    r.add(beam(rim(NEAR + 0.04, LOFT - 0.1, b), 0.09, 0.2), "wood", K.timber)
    for i in range(12):
        c = (i + 0.35) * TAU / 12
        r.sub((0, 0, 0), c).add(beam([(0, LOFT - 0.13, HOLE + 0.05), (0, LOFT - 0.13, IN if clear(c) else NEAR)], 0.1, 0.15), "wood", tone(rng, K.timber))
    ring = lambda q0, q1, b: block(m, sheet(np.stack([rim(q0, LOFT, b), rim(q1, LOFT, b)]), (0, 1, 0)).rot_y(r.yaw).at(r.p), both=True)
    ring(HOLE, NEAR + 0.02, turn)
    ring(NEAR, IN + 0.1, np.linspace(OPEN, TAU + S1, 40))
    home.rail(r, rim(HOLE + 0.05, LOFT, np.linspace(0, TAU, 17)), rng, 0.8)
    b = np.linspace(S1 + 0.02, OPEN, 8)
    home.rail(r, np.vstack([rim(NEAR + 0.03, LOFT, b), rim(IN - 0.04, LOFT, b[-1:])]), rng, 0.8)
    # the stair, with room for barrels under it
    k, wide = 15, (NEAR + 0.08, IN - 0.02)
    for i in range(k):
        a = np.linspace(S0 + (S1 - S0) * i / k + 0.008, S0 + (S1 - S0) * (i + 1) / k, 3)
        y = FOOT + (LOFT - FOOT) * (i + 1) / k
        tread = sheet(np.stack([rim(wide[0], y, a), rim(wide[1], y, a)]), (0, 1, 0)).merge(sheet(np.stack([rim(wide[0], y - 0.05, a), rim(wide[1], y - 0.05, a)]), (0, -1, 0)))
        tread.merge(sheet(np.stack([rim(wide[0], y - 0.05, a), rim(wide[0], y, a)]), inward))
        e = a[:1]
        tread.merge(sheet(np.stack([np.vstack([rim(wide[0], y - 0.05, e), rim(wide[1], y - 0.05, e)]), np.vstack([rim(wide[0], y, e), rim(wide[1], y, e)])]), V(np.cos(e[0]), 0, -np.sin(e[0]))))
        r.add(tread.shift_uv(rng.uniform(0, 5), i * 0.3), "wood", tone(rng, oak, 0.15))
    t = np.linspace(0, 1, 15)
    climb = np.stack([wide[0] * np.sin(S0 + (S1 - S0) * t), FOOT + (LOFT - FOOT) * t, wide[0] * np.cos(S0 + (S1 - S0) * t)], 1)
    r.add(beam(climb + V(0, 0.02, 0), 0.07, 0.28), "wood", K.timber)
    home.rail(r, climb[::2], rng, 0.85)
    a, y = np.linspace(S0 + 0.1, S1, 15), np.linspace(FOOT, LOFT, 15)
    block(m, sheet(np.stack([np.stack([q * np.sin(a), y, q * np.cos(a)], 1) for q in (wide[0], IN + 0.1)]), (0, 1, 0)).rot_y(r.yaw).at(r.p), both=True)
    # windows
    for a, y in ((PI * 0.5 + 0.7, 1.35), (PI + 0.75, 1.3)):
        paper_window(wall(a, y, 0.02), 0.8, 0.95, rng)
    for a in (PI / 2, -PI / 2):
        paper_window(wall(a, 5.75, 0.03), 0.82, 1.05, rng)
    paper_window(wall(PI / 2, 3.95, 0.03), 0.82, 1.05, rng)
    paper_window(wall(-PI / 2, 3.95, 0.03), 0.82, 1.05, rng)

    # ---- below: the tray of sand in which the pendulum writes
    s = r.sub((0, Y, 0))
    s.add(lathe([(0.68, 0), (0.70, 0.05), (0.66, 0.09), (0.66, 0.34), (0.72, 0.36), (0.72, 0.44), (0.62, 0.44), (0.60, 0.36)], 36, 0.4), "wood", dapple(oak * 0.9, 0.15, 0.3))
    for y in (0.13, 0.30):
        s.add(lathe([(0.662, y - 0.02), (0.672, y - 0.02), (0.672, y + 0.02), (0.662, y + 0.02)], 36, 0.4), "metal", K.brass, wear=0.6)
    sand = lathe([(0.61, 0.39), (0.4, 0.385), (0.0, 0.38)], 36, 2)
    s.add(sand, "plaster", hexcol(0xCBB48C))
    for z, l in ((0.0, 0.47), (0.012, 0.42)):
        s.add(F.flat([(-l, z), (0, z - 0.012), (l, z), (0, z + 0.012)], 0.0).rot_x(-PI / 2).move(0, 0.392, 0), "paint", hexcol(0x7A6440))
        for q in (-1, 1):
            s.add(sphere(0.04, 8, 4).scale(1.0, 0.3, 1.4).move(q * (l + 0.02), 0.39, z), "plaster", hexcol(0xD6C29C))
    s.post((0, 0, 0), 0.72, 0.46)
    r.mark("play_lever_1", (0.55, Y, 0.55), PI / 4)
    # the stove by the back wall, its pipe goes up through the loft and warms the bed
    a = -2.78
    st = r.sub((2.42 * np.sin(a), Y, 2.42 * np.cos(a)), a + PI)
    F.round_stove(st, rng, 0.25, 0.8, up=8.3 - Y, light=0.9)
    r.mark("look_2", (2.42 * np.sin(a), Y, 2.42 * np.cos(a)), a + PI)
    q = st.sub((0, 0, -0.105))
    for y in (LOFT - Y - 0.06, LOFT - Y + 0.012):
        q.add(lathe([(0.055, y), (0.15, y), (0.15, y + 0.02), (0.055, y + 0.03)], 14), "metal", K.iron, wear=0.7)
    firewood(wall(-2.2, Y, 0.46, 0.0).sub((-0.42, 0, 0)), 0.7, 0.42, rng, 0.34)
    # the table: two cups, one of them upside down
    a = 2.27
    t = r.sub((2.28 * np.sin(a), Y, 2.28 * np.cos(a)), a + PI)
    F.rug(t.sub((0, 0, 0.1)), rng, 1.75, 1.75, shape="round", colors=(TEAL, TEAL * 0.5, F.cream, RED, K.straw))
    F.round_table(t, rng, 0.42, 0.62)
    T.teapot(t.sub((-0.12, 0.625, -0.1), 0.5), color=hexcol(0x7E8F82))
    T.cup(t.sub((0.12, 0.625, 0.06)), color=C.celadon, fill=hexcol(0x8A6A34))
    t.add(lathe([(0.03, 0), (0.026, 0.028), (0.012, 0.04), (0, 0.04)], 10, 0.7).move(0.02, 0.625, 0.2), "paint", C.celadon, wear=0.2)
    T.plate(t.sub((-0.2, 0.625, 0.14)), rng, "buns", 0.1)
    F.chair(t.sub((0.62, 0, 0.12), -PI / 2 - 0.1), rng, cushion=RED)
    F.stool(t.sub((-0.45, 0, 0.45)), rng)
    r.mark("seat_1", t.point((0.62, 0.40, 0.12)), t.yaw - PI / 2 - 0.1)
    F.cupboard(wall(3.02, Y, 0.06), rng, 0.86, 1.4, 0.36, oak * 0.8, TEAL, ajar=0.5)
    # by the door
    T.pegs(wall(-0.44, FOOT + 1.62, 0.03), rng, ("scarf", "hat"), 0.26, colors=(RED, TEAL))
    clocks.tall(wall(0.70, Y, 0.05), w=0.44, h=1.95, color=K.board * 1.1)
    F.chest(wall(1.08, Y, 0.03), rng, 0.74, 0.42, 0.38)
    clocks.table(wall(1.03, Y + 0.44, 0.2), 0.08, K.board)
    # clocks, wherever there is a nail
    clocks.house(wall(0.98, 1.98), 0.95)
    clocks.round(wall(1.22, 2.12), 0.13, K.bronze)
    clocks.drop(wall(0.42, 2.25), 0.11, K.board * 1.2)
    clocks.round(wall(0.86, 2.62), 0.12, RED, "paint")
    clocks.house(wall(1.10, 2.75), 0.85, WARM)
    clocks.drop(wall(1.86, 2.35), 0.14)
    clocks.round(wall(2.02, 2.82), 0.10, K.copper)
    clocks.round(wall(2.66, 2.02), 0.17, K.brass)
    clocks.house(wall(2.92, 2.38), 1.0, K.board, hexcol(0xD9C79A))
    clocks.round(wall(3.14, 2.62), 0.11, TEAL, "paint")
    clocks.table(wall(2.92, Y + 1.43, 0.2), 0.075, WARM)
    clocks.drop(wall(-1.02, 2.72), 0.13, WARM)
    clocks.round(wall(-1.30, 3.20), 0.15, K.brass)
    clocks.house(wall(-1.88, 4.45), 0.9, K.board * 1.2)
    # under the stair
    barrel(r.sub((2.62 * np.sin(-1.78), Y, 2.62 * np.cos(-1.78))), 0.26, 0.6)
    crate(r.sub((2.55 * np.sin(-1.50), Y, 2.55 * np.cos(-1.50)), -1.50), 0.44, 0.34, 0.36, rng=rng)
    small_cog(r.sub((2.5 * np.sin(-1.50), Y + 0.42, 2.5 * np.cos(-1.50)), -1.3), 16, 0.026, 0.05, 5, color=K.copper, seed=5)

    # ---- above: behind the dial
    d = r.sub((0, 0, 0))
    wood = dapple(K.board * 1.1, 0.2, 0.7, 5)
    z0 = np.sqrt(IN * IN - bw * bw) - 0.12
    d.add(panel((-bw, bw), (LOFT, bt), step=0.6).invert().move(0, 0, bz), "wood", wood)
    for sg in (-1, 1):
        s = d.sub((sg * bw, 0, (z0 + bz) / 2), sg * PI / 2)
        s.add(panel((-(bz - z0) / 2, (bz - z0) / 2), (LOFT, bt), step=0.6).invert(), "plaster", lime, wear=0.3)
        paper_window(d.sub((sg * (bw - 0.02), LOFT + 1.15, 3.55), -sg * PI / 2), 0.8, 1.8, rng)
        d.add(box(0.16, bt - LOFT, 0.16).move(sg * (bw - 0.03), (bt + LOFT) / 2, z0 + 0.04), "wood", tone(rng, K.timber))
        d.add(box(0.14, bt - LOFT, 0.14).move(sg * (bw - 0.06), (bt + LOFT) / 2, bz - 0.06), "wood", tone(rng, K.timber))
    d.add(sheet([[(-bw, bt, z0 - 0.3), (bw, bt, z0 - 0.3)], [(-bw, bt, bz), (bw, bt, bz)]], (0, -1, 0)), "wood", wood)
    d.add(box(2 * bw + 0.1, 0.2, 0.18).move(0, bt - 0.02, z0 - 0.02), "wood", tone(rng, K.timber))
    for x in (-1.0, 0.0, 1.0):
        d.add(beam([(x, bt - 0.07, z0), (x, bt - 0.07, bz)], 0.1, 0.13), "wood", tone(rng, K.timber))
    home.boards(d, -bw, bw, z0 - 0.35, bz, LOFT + 0.004, rng, oak, 0.2, "z")
    d.solid((0, LOFT - 0.1, (z0 + bz) / 2 - 0.1), (2 * bw + 0.2, 0.2, bz - z0 + 0.6))
    dial(d.sub((0, by, bz - 0.12), PI), 1.72, 5.0, 0.30)                  # five to twelve, from behind
    d.solid((0, (LOFT + bt) / 2, bz - 0.09), (2 * bw, bt - LOFT, 0.42))    # its rim is thick: no eye behind it
    # its works: an arbor from the face to a pair of wheels, on two iron brackets that hang from the ceiling
    d.add(rod((0, by, bz - 0.35), (0, by, 3.05), 0.035, 8), "metal", K.iron, wear=0.4)
    for z in (3.12, 3.62):
        for x in (-0.24, 0.24):
            d.add(rod((x * 1.9, bt, z), (x, by + 0.1, z), 0.022, 6), "metal", K.iron, wear=0.6)
        d.add(box(0.62, 0.09, 0.05).move(0, by, z), "metal", K.iron, wear=0.6)
    q = V(np.cos(PI * 0.72), np.sin(PI * 0.72)) * 0.05 * 45 / 2
    d.mark("wheel_a", (0, by, 3.37))
    d.mark("wheel_b", (q[0], by + q[1], 3.37))
    d.add(rod((q[0], by + q[1], 3.08), (q[0], by + q[1], 3.66), 0.025, 7), "metal", K.iron, wear=0.4)
    for z in (3.12, 3.62):
        d.add(rod((q[0], bt, z), (q[0], by + q[1], z), 0.02, 6), "metal", K.iron, wear=0.6)
    d.solid((0, by - 0.35, 3.37), (1.2, 0.9, 0.5))            # nobody's head between the teeth
    d.mark("look_4", (-0.75, LOFT, 2.7), PI)
    # the sun and the moon see none of this: walls that only cast shadows, for those inside look inwards alone
    o = 0.03
    p = V([-bw - o, LOFT, 2.2], [bw + o, LOFT, 2.2], [bw + o, LOFT, bz + o], [-bw - o, LOFT, bz + o])
    q_ = p + [0, bt - LOFT + o, 0]
    for a_, b_, n_ in ((p[1:3], q_[1:3], (1, 0, 0)), (p[[3, 0]], q_[[3, 0]], (-1, 0, 0)), (p[2:4], q_[2:4], (0, 0, 1)), (q_[:2], q_[[3, 2]], (0, 1, 0)), (p[:2], p[[3, 2]], (0, -1, 0))):
        d.add(sheet(np.stack([a_, b_]), n_), "wood", K.timber)
    a = np.linspace(0, TAU, 17)
    r.add(sheet(np.stack([rim(q, y, a) for q, y in ((IN + 0.09, TOP + 0.1), (2.15, 8.99), (0.05, 11.8))]), lambda p: p - V(0, 8.0, 0)), "wood", K.timber)
    F.chair(d.sub((0.95, LOFT + 0.004, 2.75), -0.32), rng, cushion=TEAL, arms=True)
    d.mark("seat_2", (0.95, LOFT + 0.40, 2.75), -0.32)
    F.stool(d.sub((1.52, LOFT + 0.004, 2.95)), rng, r=0.15, h=0.4)
    T.cup(d.sub((1.52, LOFT + 0.405, 2.95)), color=C.celadon, fill=hexcol(0x8A6A34))
    F.rug(d.sub((0.35, LOFT + 0.006, 3.0), 0.05), rng, 2.0, 1.2, style="stripe", colors=(RED, RED * 0.5, F.cream, TEAL, K.straw))
    # the desk under the window, with slips on a nail
    dk = wall(1.30, G, 0.12)
    F.desk(dk, rng, 1.1, 0.5, 0.64)
    T.papers(dk.sub((0.22, 0.645, 0.27)), rng, 1)
    T.oil_lamp(dk.sub((-0.42, 0.645, 0.2)), rng)
    r.mark("look_5", (2.55 * np.sin(1.30), LOFT, 2.55 * np.cos(1.30)), 1.30 + PI)
    F.bookshelf(r.sub((0, G, 0)), rng, curve_=(IN - 0.03, 1.74, 2.04), h=1.5, boards=4)
    b = 2.72
    bed = r.sub(((IN - 0.64) * np.sin(b), G, (IN - 0.64) * np.cos(b)), b - PI / 2)
    F.bed(bed.sub((0, 0, -0.95)), rng, 0.88, 1.85, 0.34, quilt=(TEAL, RED, K.linen, K.straw))
    r.mark("bed_1", bed.point((0, 0.42, 0)), bed.yaw)
    clocks.round(wall(2.55, LOFT + 1.55, 0.02), 0.14, K.brass)
    clocks.house(wall(2.98, LOFT + 1.75), 0.9, K.board)
    clocks.round(wall(-2.85, LOFT + 1.9), 0.11, RED, "paint")
    clocks.drop(wall(-2.30, LOFT + 1.75), 0.13)
    crate(wall(-2.42, G, 0.36), 0.5, 0.36, 0.4, rng=rng)
    T.books(wall(-2.42, G + 0.0, 0.85).sub((0.1, 0, 0)), rng, 5, floor=True)

    # ---- the way through and the workshop
    j = r.sub((0, 0, 0), PI / 2)
    for sg in (-1, 1):
        j.add(box(0.12, 2.1, 0.66).move(sg * 0.65, FOOT + 1.03, IN + 0.21), "wood", tone(rng, K.timber))
        j.solid((sg * 0.68, FOOT + 1.1, IN + 0.2), (0.14, 2.2, 0.6))
    j.add(box(1.42, 0.12, 0.66).move(0, FOOT + 2.1, IN + 0.21), "wood", tone(rng, K.timber))
    j.add(box(1.2, 0.04, 0.66).move(0, FOOT + 0.012, IN + 0.21), "wood", K.board)
    f, hx, hz, top = shop
    k = r.sub(f[0], f[1])
    before = {kind: len(v) for kind, v in m.bins.items()}
    under = lambda z: roof.y(z) - 0.5
    windows = [("front", "win", 0.35, 0.72, 2.3, 1.15), ("back", "win", 0.3, 0.85, 1.4, 0.9), ("right", "win", 0.0, 0.8, 1.5, 0.95)]
    import clockmoon_homes
    clockmoon_homes.panes(k, hx, hz, FOOT, windows)
    home.lining(k, hx, hz, FOOT, top, windows, roof=under, color=lime, rng=rng, skirting=oak * 0.7)
    straw_ceiling(k, roof, hx, hz + 0.2, 0.52, rng, top - 0.02)
    home.boards(k, -hx + 0.02, hx - 0.18, -hz + 0.18, hz - 0.18, Y, rng, oak * 0.9, 0.22, "z")
    home.trim(m, lambda p: (np.hypot(p[:, 0], p[:, 2]) < R0 + 0.02) & (p[:, 1] > FOOT - 0.3), before)
    paper_window(k.sub((hx - 0.23, 2.85, 0), -PI / 2), 0.9, 0.95, rng)
    for sg in (-1, 1):       # what the round wall leaves of the fourth
        k.sub((-hx + 0.2, 0, 0), PI / 2).add(F.quad(-0.45, 0.45, FOOT, under(1.5) + 0.2, 0).move(sg * 1.62, 0, 0), "plaster", lime)
    _workshop(H, k, rng, hx, hz, FOOT, top, clocks)
    for a0, a1, y0, y1 in ((0.75, 1.36, FOOT, 4.0), (1.78, 2.4, FOOT, 4.0), (1.34, 1.80, FOOT + 2.12, 4.0)):      # mortar behind the stones of the tower
        a = np.linspace(a0, a1, 8)
        r.add(sheet(np.stack([rim(R0 - 0.13 - 0.05 * (y0 > 1), y0, a), rim(R0 - 0.29, y1, a)]), lambda p: p * [1, 0, 1]), "stone", K.dark_stone * 0.55)
    # light: the day behind the dial and by the table, a lamp
    home.daylight(r, (np.sin(2.27) * 1.7, FOOT + 1.6, np.cos(2.27) * 1.7), 0.9, 5.0)
    home.daylight(r, (0, by - 0.3, 3.0), 1.5, 6.5)
    T.ceiling_lamp(r.sub((np.sin(1.3) * 1.85, LOFT - 0.06, np.cos(1.3) * 1.85)), rng, "drum", 0.1, light=0.9, reach=5.0)
    r.add(rod((-1.1, 8.48, -1.55), (-1.1, 9.28, -1.55), 0.006, 4), "rope", C.tarred)
    T.ceiling_lamp(r.sub((-1.1, 8.5, -1.55)), rng, "palace", 1.5, light=1.0, reach=5.5)
    m.inside(r.point((0, FOOT - 0.3, 0)), (2 * IN + 0.1, 9.4, 2 * IN + 0.1), round=True)
    m.inside(r.point((0, LOFT - 0.2, (2.0 + bz) / 2)), (2 * bw + 0.1, 5.0, bz - 2.0 + 0.1), r.yaw)
    m.inside(k.point((-0.15, FOOT - 0.3, 0)), (2 * hx, 4.6, 2 * hz - 0.2), k.yaw)
    print("clocks:", clocks.n, "of them with a pendulum that goes:", clocks.bobs)


def _workshop(H, k, rng, hx, hz, FOOT, top, clocks):
    """a tower clock in pieces in the middle, the bench under the wide window, wheels on every nail"""
    Y = FOOT + 0.022
    # the bench
    b = k.sub((0.55, Y, hz - 0.52), PI)
    F.high_table(b, rng, 1.7, 0.58, 0.72, K.board * 1.2)
    b.solid((0, 0.36, 0), (1.7, 0.72, 0.58))
    t = b.sub((0, 0.725, 0))
    T.clockwork(t.sub((0.52, 0, -0.08), -0.25), rng)
    clocks.n += 1
    T.gears(t.sub((0.05, 0, 0.05)), rng, 6)
    t.add(box(0.26, 0.022, 0.2).move(-0.28, 0.011, 0.1), "cloth", hexcol(0x5A2A34))       # velvet, and the dent of a lens in it
    t.add(lathe([(0.062, 0.024), (0.05, 0.0228), (0.0, 0.0225)], 18, 2).move(-0.28, 0.001, 0.1), "cloth", hexcol(0x34161D))
    t.add(tube([V(-0.28 + np.cos(a) * 0.062, 0.025, 0.1 + np.sin(a) * 0.062) for a in np.linspace(0, TAU, 19)[:-1]], 0.0045, 5, closed=True), "cloth", hexcol(0x743A46))
    T.magnifier(t.sub((-0.5, 0, 0.12), 0.4), rng)
    T.oil_lamp(t.sub((-0.72, 0, -0.1)), rng, light=0.7)
    for i in range(6):
        x = -0.12 + 0.05 * i
        t.add(rod((x, 0.012, -0.2), (x + 0.012, 0.012, -0.10), 0.011, 6), "wood", tone(rng, C.oak, 0.2))
        t.add(rod((x + 0.012, 0.012, -0.10), (x + 0.02, 0.012, -0.03 + 0.01 * (i % 3)), 0.004, 4), "metal", C.steel, wear=0.3)
    k.mark("look_3", (0.83, FOOT, hz - 0.95), 0)
    F.stool(k.sub((0.35, Y, hz - 0.92)), rng, cushion=RED)
    k.mark("seat_3", (0.35, Y + 0.38, hz - 0.92), 0)
    # the tower clock: an iron frame, three wheels in it, the fourth leans against it
    c = k.sub((0.22, Y, -hz + 0.52), 0.05)
    for z in (-0.2, 0.2):
        for x in (-0.5, 0.5):
            c.add(box(0.05, 1.12, 0.05).move(x, 0.56, z), "metal", K.iron, wear=0.7)
        for y in (0.12, 0.62, 1.10):
            c.add(box(1.06, 0.05, 0.035).move(0, y, z), "metal", K.iron, wear=0.7)
    for x in (-0.5, 0.5):
        for y in (0.12, 1.10):
            c.add(box(0.035, 0.05, 0.4).move(x, y, 0), "metal", K.iron, wear=0.7)
    m1 = 0.036
    a, b_ = V(-0.18, 0.62, 0.02), None
    q = a + V(np.cos(0.55), np.sin(0.55), 0) * m1 * (24 + 11) / 2
    for p, z, col, dz in ((a, 24, K.brass, 0), (q, 11, K.copper, 0), (V(0.27, 0.36, 0.09), 14, K.bronze, 0.0)):
        small_cog(c.sub(p), z, m1, 0.05, 5, color=col, seed=z, turn=0.05)
        c.add(rod((p[0], p[1], -0.24), (p[0], p[1], 0.26), 0.018, 6), "metal", K.iron, wear=0.5)
    c.add(cylinder(0.13, 0.2, 12).rot_x(PI / 2).move(-0.18, 0.62, -0.17), "wood", K.grey)
    for i in range(5):
        c.add(tube([V(-0.18 + np.cos(q_) * 0.135, 0.62 + np.sin(q_) * 0.135, -0.14 + 0.035 * i) for q_ in np.linspace(0, TAU, 13)[:-1]], 0.012, 4, closed=True), "rope", C.cord)
    small_cog(c.sub((0.74, 0.34, 0.12), 0.35), 18, m1, 0.05, 5, color=K.brass, seed=9, turn=0.3)
    c.solid((0.05, 0.56, 0), (1.2, 1.12, 0.5))
    # shelves, chest, what hangs from the beams
    s = k.sub((hx - 0.22, Y, -0.35), -PI / 2)
    F.shelf(s, rng, 1.3, 1.02, 3, ("boxes", "jars", "books"), 0.28)
    s2 = k.sub((-0.95, Y, -hz + 0.22))
    F.shelf(s2, rng, 0.85, 1.65, 4, ("jars", "boxes", "bottles", "boxes"), 0.28)
    basket(k.sub((-1.15, Y, hz - 0.6)), 0.2, 0.3, rng, K.pale)
    crate(k.sub((hx - 0.5, Y, 0.62), 0.2), 0.42, 0.3, 0.36, rng=rng)
    clocks.drop(k.sub((-0.95 + 0.0, 2.32, -hz + 0.215)), 0.1, WARM)
    clocks.round(k.sub((hx - 0.215, 2.28, 0.98), -PI / 2), 0.12, K.brass)
    clocks.round(k.sub((hx - 0.215, 2.3, -1.12), -PI / 2), 0.15, K.bronze)
    for x, z, l, n, col in ((-0.62, -0.35, 0.32, 14, K.brass), (-0.6, 0.55, 0.22, 10, K.copper), (1.2, 0.25, 0.26, 12, K.bronze)):
        x = -hx + 0.55 if x < 0 else hx - 0.55
        g = k.sub((x, top - 0.1 - l, z), 0.5 * z + PI / 2)
        small_cog(g.sub((0, -0.18, 0)), n, 0.026, 0.03, 4, color=col, seed=n)
        g.add(rod((0, -0.1, 0.0), (0, l + 0.02, 0), 0.006, 4), "rope", C.cord)
    home.daylight(k, (0.4, 1.7, 0.7), 1.0, 4.5)


# ---------------------------------------------------------------- the hut under the bell tower


def chalk(at, pts, w=0.012, color=K.ivory, kind="paint", z=0.006):
    """a line drawn on a wall"""
    p = np.asarray(pts, float)[:, :2]
    d = np.gradient(p, axis=0)
    n = np.stack([-d[:, 1], d[:, 0]], 1) / np.maximum(np.linalg.norm(d, axis=1), 1e-6)[:, None] * w / 2
    n = n * (0.6 + 0.4 * np.sin(np.linspace(0.3, PI - 0.3, len(p))))[:, None]
    q = np.stack([np.c_[p - n, np.full(len(p), z)], np.c_[p + n, np.full(len(p), z)]])
    at.add(sheet(q, (0, 0, 1)), kind, color, wear=0.25)


def _bell_line(at, s=1.0, **k):
    """a bell in two strokes, 0.2 high, its mouth at the origin"""
    a = np.linspace(0, 1, 9)
    for sg in (-1, 1):
        chalk(at, np.stack([sg * s * (0.03 + 0.045 * a + 0.03 * a ** 6), s * (0.2 - 0.2 * a ** 1.3)], 1), 0.012 * s ** 0.5, **k)
    chalk(at, [(-0.105 * s, 0), (0, -0.008 * s), (0.105 * s, 0)], 0.012 * s ** 0.5, **k)
    chalk(at, arc(0, 0.215 * s, 0.022 * s, 0, TAU, 10), 0.01 * s ** 0.5, **k)


def _ripple(at, x0, x1, y, amp=0.02, waves=3, **k):
    x = np.linspace(x0, x1, 8 * waves + 1)
    chalk(at, np.stack([x, y + amp * np.sin((x - x0) / (x1 - x0) * TAU * waves)], 1), **k)


def ringer_room(H, g_at, roof, hx, hz, FOOT, top, windows, door):
    """one ringer's bed, five hand bells, and a great many drawings by somebody who comes in without knocking. g_at: the frame of the walls, whose
    right side is the front of the hut"""
    import clockmoon_homes as homes
    r, rng = H.r, H.room.rng
    g = r.sub(*g_at)                          # the frame of the walls
    k = r.sub(g_at[0])                        # the same place seen from the door: x to the right, z towards whoever comes in
    Y = FOOT + 0.022
    smoke = hexcol(0x54443A)
    home.lining(g, hx, hz, FOOT, top, windows + [door], roof=lambda z: roof.y(z), color=dapple(smoke, 0.22, 0.6, 2.0, K.board * 0.7), frame=K.timber, rng=rng, kind="wood", skirting=K.timber)
    homes.panes(g, hx, hz, FOOT, windows)
    homes.attic(g, roof, hx, hz, top, rng, thick=0.4, each=0.95, ties=(-0.45,))
    home.boards(g, -hx + 0.16, hx - 0.16, -hz + 0.16, hz - 0.16, FOOT + 0.02, rng, K.board * 1.25, 0.2, "x")
    w, d = hz - 0.2, hx - 0.2                 # half the room as seen from the door
    # the bed along the back wall, warm bricks under it
    b = k.sub((-w + 1.0, Y, -d))
    F.kang(b, rng, 2.0, 0.95, 0.4, hexcol(0xA59A84), K.board * 1.3, hexcol(0x7E7468), (RED * 1.1, TEAL, K.straw, K.linen), table=False)
    F.drape(b.sub((-0.1, 0.4, 0.55), PI / 2 - 0.06), rng, 0.72, 0.95, 0.02, 0.0, 0.05, (TEAL, RED, K.linen, K.straw), (4, 5), foot=False)
    k.mark("bed_1", (-w + 1.0, Y + 0.44, -d + 0.48), PI / 2)
    # a stove in the corner, the kettle on it
    s = k.sub((w - 0.42, Y, -d + 0.42))
    F.round_stove(s, rng, 0.2, 0.66, up=2.95 - Y + 0.6, light=0.9)
    firewood(k.sub((w - 0.36, Y, -d + 0.98), -PI / 2), 0.5, 0.3, rng, 0.24)
    # five bells on a rail by the right-hand wall, to practise on
    q = k.sub((w - 0.16, 0, 0.42), -PI / 2)
    for x in (-0.62, 0.62):
        q.add(box(0.05, 0.05, 0.2).move(x, FOOT + 1.62, -0.04), "wood", K.timber)
    q.add(rod((-0.7, FOOT + 1.62, 0.06), (0.7, FOOT + 1.62, 0.06), 0.022, 8), "wood", K.bamboo * 0.8)
    for i in range(5):
        q.mark(f"bell_{i + 1}", (-0.5 + 0.25 * i, FOOT + 1.60, 0.06))
    q.add(box(1.3, 0.035, 0.2, 0.008).move(0, FOOT + 0.72, 0.06), "wood", tone(rng, K.board * 1.3))
    for x in (-0.55, 0.55):
        q.add(box(0.04, 0.72, 0.18).move(x, FOOT + 0.36, 0.05), "wood", tone(rng, K.timber))
    q.solid((0, FOOT + 0.36, 0.06), (1.3, 0.72, 0.2))
    T.cup(q.sub((-0.42, FOOT + 0.74, 0.07)), color=C.celadon)
    T.brush(q.sub((0, FOOT + 0.75, 0.05)), (0.0, 0, 0), (0.18, 0.004, 0.05))
    q.mark("play_n_bell_1", (0, FOOT, 0.45), 0)
    # the low table with the book, paint and brushes: whoever draws here has red fingers and doesn't put lids back
    t = k.sub((-w + 0.62, Y, 0.55), 0.3)
    F.rug(k.sub((-0.35, Y, 0.28)), rng, 1.9, 1.3, "oval", "braid", (RED * 0.9, TEAL * 0.8, F.cream, K.straw, RED), 0.05)
    t.add(box(0.95, 0.045, 0.58, 0.01).move(0, 0.3, 0), "wood", tone(rng, K.board * 1.7), wear=0.8)
    for x in (-0.4, 0.4):
        for z in (-0.22, 0.22):
            t.add(box(0.05, 0.28, 0.05).move(x, 0.14, z), "wood", tone(rng, K.board))
    t.solid((0, 0.16, 0), (0.95, 0.32, 0.58))
    o = t.sub((0.12, 0.325, 0.02), PI)
    for sg in (-1, 1):                        # the book lies open: on the left bell and wavy line, on the right the line is flat
        page = o.sub((sg * 0.135, 0.012, 0)).sub((0, 0, 0))
        page.add(box(0.262, 0.022, 0.34).move(0, 0, 0), "paper", K.paper * 0.97)
        lie = At(page.m, page.p, page.yaw, page.size)
        up = lambda part: part.rot_x(-PI / 2).move(0, 0.012, 0)
        flat = _Lying(lie, up)
        _bell_line(flat.sub((0, 0.0, 0)), 0.55, color=T.T.ink)
        if sg < 0:
            _ripple(flat, -0.09, 0.09, -0.07, 0.013, 3, color=TEAL, w=0.009)
            _ripple(flat, -0.09, 0.09, -0.10, 0.013, 3, color=TEAL, w=0.009)
        else:
            chalk(flat, [(-0.09, -0.08), (0, -0.081), (0.09, -0.08)], 0.009, color=TEAL)
    o.add(box(0.56, 0.012, 0.37).move(0, -0.004, 0), "cloth", TEAL)
    for x, z, col in ((-0.36, 0.16, RED), (-0.28, 0.2, TEAL), (-0.38, 0.04, K.straw)):
        T.cup(t.sub((x, 0.324, z)), 0.032, 0.036, K.ivory, col)
    T.brush_pot(t.sub((-0.34, 0.324, -0.16)), rng, 5)
    T.papers(t.sub((-0.12, 0.326, 0.2), 0.4), rng, 2, weight=False)
    k.mark("look_1", (-w + 0.77, FOOT, 0.6), 0)
    T.cushion(k.sub((-0.5, Y, 0.05)), rng, 0.24, 0.09, RED)
    k.mark("seat_1", (-0.5, Y + 0.1, 0.05), -0.75)
    # its drawings: on the boards in white, and the large one on eleven sheets of paper
    left = k.sub((-w - 0.0, FOOT, 0.69), PI / 2).sub((0, 0, 0.012))      # clear of the post in the middle of the wall
    _eleven(left.sub((0.0, 1.38, 0)), rng)
    k.mark("look_3", (-w + 0.5, FOOT, 0.1), PI / 2)
    back = k.sub((0, FOOT, -d + 0.012))
    _bell_line(back.sub((0.76, 1.38, 0)), 1.7)
    for i in range(3):
        _ripple(back, 0.54, 1.00, 1.24 - 0.06 * i, 0.016, 3 - i // 2, w=0.013)
    moon = back.sub((-1.32, 1.62, 0))
    chalk(moon, arc(0, 0, 0.13, 0.7, TAU - 0.7, 18), 0.014)
    chalk(moon, arc(0.08, 0, 0.10, 1.25, TAU - 1.25, 12), 0.012)
    right = k.sub((w - 0.012, FOOT, -0.55), -PI / 2)
    m_ = right.sub((0.0, 1.35, 0))             # itself, in a hot spring, with the towel on its head
    chalk(m_, arc(0, 0, 0.11, -0.35, PI + 0.35, 14), 0.013)
    for sg in (-1, 1):
        chalk(m_, arc(sg * 0.125, 0.0, 0.03, 0, TAU, 9), 0.01)
        chalk(m_, arc(sg * 0.04, 0.0, 0.009, 0, TAU, 7), 0.01)
    chalk(m_, [(-0.03, -0.045), (0, -0.055), (0.03, -0.045)], 0.009)
    chalk(m_, [(-0.09, 0.115), (-0.085, 0.16), (0.08, 0.165), (0.09, 0.115), (-0.09, 0.115)], 0.012)
    for i in range(2):
        _ripple(m_, -0.26, 0.26, -0.09 - 0.05 * i, 0.012, 4, w=0.012)
    # the towel's peg, by the door, and small wet feet on the boards
    p = k.sub((-0.40, FOOT + 1.42, d - 0.0), PI)
    p.add(box(0.42, 0.09, 0.03, 0.006).move(0, 0, 0.015), "wood", tone(rng, K.board * 1.4))
    for x in (-0.12, 0.12):
        p.add(rod((x, 0, 0.02), (x, 0.03, 0.12), 0.012, 6), "wood", K.timber)
    chalk(p.sub((-0.12, 0.16, 0.0)), [(-0.07, 0.05), (-0.07, -0.06), (0.07, -0.06), (0.07, 0.05), (-0.07, 0.05)], 0.011)
    for i in range(3):
        _ripple(p.sub((-0.12, 0.16, 0)), -0.05, 0.05, 0.02 - 0.03 * i, 0.006, 2, w=0.008)
    T.straw_hat(p.sub((0.12, -0.03, 0.03)), rng, 0.16)
    k.mark("look_2", (-0.40, FOOT, d - 0.4), PI)
    x, z, yaw = 0.45, d - 0.25, 0.25
    for i in range(7):
        sg = 1 if i % 2 else -1
        f = k.sub((x + sg * 0.06 * np.cos(yaw), Y + 0.004, z - sg * 0.06 * np.sin(yaw)), yaw + PI)
        f.add(sheet(np.stack([np.stack([np.linspace(-0.028, 0.028, 5) * w_, 0 * np.zeros(5), np.full(5, z_)], 1) for z_, w_ in ((-0.055, 0.55), (-0.02, 0.8), (0.03, 1.0), (0.05, 0.7))]), (0, 1, 0)), "paint", K.board * 0.33, wear=0.0)
        for j in range(4):
            f.add(sphere(0.009, 6, 3).scale(1, 0.12, 1.3).move(-0.024 + 0.016 * j, 0, 0.066 + 0.006 * (j in (1, 2))), "paint", K.board * 0.33, wear=0.0)
        x, z = x - np.sin(yaw) * 0.24, z - np.cos(yaw) * 0.24
        yaw += 0.12
    # things that hang from the beam (which runs across the room), and a coil of rope for the bell
    T.drying(k.sub((-0.15, top - 0.06, -0.45 + 0.1)), (-0.75, 0, 0), (0.75, 0, 0), rng, ("persimmons", "herbs", "persimmons", "garlic"))
    c = k.sub((w - 0.3, Y, d - 0.32))
    for i in range(4):
        c.add(tube([V(np.cos(a) * (0.2 - 0.008 * i), 0.035 + 0.055 * i, np.sin(a) * (0.2 - 0.008 * i)) for a in np.linspace(0, TAU, 19)[:-1]], 0.03, 6, closed=True), "rope", C.cord)
    c.post((0, 0, 0), 0.24, 0.24)
    T.ceiling_lamp(k.sub((-0.1, top + 1.0, 0.25)), rng, "drum", 0.42, light=0.9, reach=5.0)
    home.daylight(k, (-0.5, 1.6, 0.5), 0.8, 4.0)
    H.room.inside(g.point((0, FOOT - 0.3, 0)), (2 * hx - 0.1, 4.4, 2 * hz - 0.1), g.yaw)


class _Lying:
    """a frame whose drawings lie on something instead of hanging on a wall"""
    def __init__(self, at, up, dx=0.0, dy=0.0):
        self.at, self.up, self.dx, self.dy = at, up, dx, dy

    def sub(self, p, yaw=0.0):
        return _Lying(self.at, self.up, self.dx + p[0], self.dy + p[1])

    def add(self, part, kind, color, **k):
        self.at.add(self.up(part.move(self.dx, self.dy, 0)), kind, color, **k)


def _eleven(at, rng):
    """a globe of glass on a desk, drawn over eleven sheets of paper that do not quite meet"""
    n = 0
    for j, row in enumerate((4, 4, 3)):
        for i in range(row):
            s = at.sub((-0.45 + 0.30 * i + rng.uniform(-0.008, 0.008), 0.26 - 0.24 * j + rng.uniform(-0.008, 0.008), 0.002 * ((i + j) % 2)))
            p = F.quad(-0.153, 0.153, -0.125, 0.125, 0.0).rot_z(rng.uniform(-0.03, 0.03))
            s.add(p, "paper", K.paper * rng.uniform(0.88, 0.99), phase=rng.uniform())
            s.add(sphere(0.007, 6, 4).move(rng.uniform(-0.1, 0.1), 0.112, 0.003), "metal", K.iron)
            n += 1
    assert n == 11                             # text/home.gd says so
    ink = dict(color=T.T.ink, z=0.009)
    chalk(at, [(-0.58, -0.17), (0.0, -0.175), (0.57, -0.165)], 0.018, **ink)              # the desk
    chalk(at, [(-0.57, -0.205), (0.0, -0.21), (0.55, -0.20)], 0.013, **ink)
    for x in (-0.5, -0.44, 0.24, 0.29):
        chalk(at, [(x, -0.2), (x + 0.004, -0.27), (x, -0.335)], 0.014, **ink)
    ball = at.sub((-0.12, 0.06, 0))
    chalk(ball, arc(0, 0, 0.19, 0, TAU, 30), 0.017, **ink)
    for y, w in ((-0.2, 0.12), (-0.225, 0.14)):
        chalk(ball, [(-w, y), (0, y - 0.01), (w, y)], 0.016, **ink)
    chalk(ball, [(-0.17, -0.07), (-0.10, 0.04), (-0.06, -0.01), (0.01, 0.10), (0.08, -0.02), (0.11, 0.03), (0.17, -0.07)], 0.015, **ink)
    chalk(ball, [(-0.17, -0.075), (0, -0.10), (0.17, -0.075)], 0.011, color=TEAL, z=0.009)
    chalk(ball, arc(0.09, 0.115, 0.025, 0, TAU, 10), 0.011, color=RED, z=0.009)
    lamp = at.sub((0.36, -0.03, 0))             # a lamp on the desk, and a sheet of paper
    for p in ([(-0.06, -0.135), (0.06, -0.135)], [(0, -0.135), (0, 0.06)], [(-0.09, 0.06), (0.09, 0.06), (0.05, 0.17), (-0.05, 0.17), (-0.09, 0.06)]):
        chalk(lamp, p, 0.013, **ink)


# ---------------------------------------------------------------- the fox's shop


def fox_den(H, C0, RM, FOOT, TUN):
    """behind the round door a passage goes through the tree, and behind the tree there is more room than there ought to be. C0: middle of the den;
    RM: its radius; TUN: (radius of the passage, height of its middle, z of the door)"""
    r, rng = H.r, H.room.rng
    m = r.m
    k = r.sub(C0)
    Y = FOOT + 0.022
    WALL, TOP = 2.1, 3.0
    R, cy, z0 = TUN
    earth = dapple(hexcol(0x93897A), 0.14, 0.9, 6.0, hexcol(0x776455))
    zp = np.sqrt(RM * RM - 0.92 ** 2)              # where the flat front board meets the round wall
    zb = C0[2] + zp
    # the passage, boards all round and a floor
    a = np.linspace(0, TAU, 37)
    zs = np.linspace(z0 - 0.02, zb, 8)
    tun = np.stack([np.stack([np.cos(a) * R, cy + np.sin(a) * R, 0 * a + z], 1) for z in zs])
    r.add(sheet(tun, lambda p: V(0, cy, 0) - p * [1, 1, 0], np.stack([np.repeat(zs[:, None], 37, 1), np.repeat(a[None] * R, 8, 0)], -1)), "wood", dapple(hexcol(0x7C5E44), 0.22, 0.3, 3.0, K.board))
    for z in np.linspace(z0 - 0.35, zb + 0.12, 4):
        r.add(tube([V(np.cos(q) * (R - 0.03), cy + np.sin(q) * (R - 0.03), z) for q in np.linspace(0, TAU, 25)[:-1]], 0.05, 6, closed=True), "wood", tone(rng, K.timber))
    half = np.sqrt(R * R - (cy - FOOT) ** 2) - 0.01
    home.boards(r, -half, half, zb - 0.05, z0 - 0.02, FOOT + 0.004, rng, hexcol(0x6E523C), 0.2, "x")
    r.add(box(2 * half, 0.24, 0.05).move(0, FOOT - 0.12, z0 - 0.03), "wood", K.timber)
    # the front board of the den with the round hole in it
    q = np.linspace(0, TAU, 49)
    c_, s_ = np.cos(q), np.sin(q)
    far = np.minimum(0.93 / np.maximum(abs(c_), 1e-6), np.where(s_ > 0, (WALL + 0.02 - cy) / np.maximum(s_, 1e-6), (cy - FOOT + 0.05) / np.maximum(-s_, 1e-6)))
    far = np.maximum(far, R)
    r.add(sheet(np.stack([np.stack([c_ * R, cy + s_ * R, 0 * q + zb], 1), np.stack([c_ * far, cy + s_ * far, 0 * q + zb], 1)]), (0, 0, -1)), "wood", dapple(hexcol(0x6E523C), 0.2, 0.3))
    r.add(tube([V(np.cos(b) * (R + 0.02), cy + np.sin(b) * (R + 0.02), zb - 0.02) for b in np.linspace(0, TAU, 33)[:-1]], 0.075, 7, closed=True), "wood", tone(rng, K.board))
    # wall and vault of packed earth, held by roots
    ang = np.arcsin(0.92 / RM)
    k.add(wrap(panel((-PI * RM, PI * RM), (FOOT, WALL + 0.02), [(-ang * RM, FOOT, ang * RM, WALL + 0.02)], bare=[0], step=0.4).invert(), RM), "plaster", earth)
    u = np.linspace(0, PI / 2, 8)
    full = np.linspace(0, TAU, 41)
    dome = lambda t: (RM * np.cos(t), WALL + (TOP - WALL) * np.sin(t))
    k.add(sheet(np.stack([rim(max(dome(t)[0], 0.02), dome(t)[1], full) for t in u]), lambda p: V(0, 1.0, 0) - p), "plaster", earth)
    for i in range(9):
        b = (i + 0.5) * TAU / 9
        pts = [(RM * 0.99, FOOT + 0.1, b + rng.uniform(-0.12, 0.12)), (RM * 0.985, 1.1, b + rng.uniform(-0.1, 0.1)), (RM * 0.98, WALL - 0.05, b)]
        if abs(np.sin(b / 2)) < 0.38:
            pts = pts[2:]
        pts += [(dome(t)[0] - 0.03, dome(t)[1] - 0.03, b + rng.uniform(-0.12, 0.12)) for t in (0.45, 0.85, 1.25, 1.5)]
        line = curve([V(q_ * np.sin(b_), y_, q_ * np.cos(b_)) for q_, y_, b_ in pts], 4)
        k.add(tube(line, lambda v: 0.085 - 0.05 * v, 7), "bark", dapple(hexcol(0x5C5148), 0.3, 0.7, i))
        side = line[len(line) // 2:]
        end = side[-1] * [0.9, 1, 0.9] + V(rng.uniform(-0.5, 0.5), -0.12, rng.uniform(-0.5, 0.5))
        k.add(tube(curve([side[2], (side[2] + end) / 2 + V(0.1, -0.04, 0.1), end], 4), lambda v: 0.035 - 0.024 * v, 5), "bark", hexcol(0x5C5148))
    k.add(lathe([(RM + 0.02, FOOT), (RM - 0.05, FOOT), (RM - 0.05, FOOT + 0.14), (RM, FOOT + 0.16)], 40, 0.4, PI / 2 + ang, PI / 2 + TAU - ang), "wood", hexcol(0x5E4632))
    home.disc_boards(k, RM + 0.02, Y, rng, hexcol(0x7C5E44))
    at_wall = lambda b, y=Y, d=0.0: k.sub(((RM - d) * np.sin(b), y, (RM - d) * np.cos(b)), b + PI)

    # a round window to the right
    w = at_wall(1.98, 1.42, 0.02)
    w.add(cylinder(0.36, 0.02, 24).rot_x(PI / 2).move(0, 0, 0.02), "paper", K.paper, glow=0.3)
    w.add(tube([V(np.cos(b) * 0.38, np.sin(b) * 0.38, 0.04) for b in np.linspace(0, TAU, 25)[:-1]], 0.045, 6, closed=True), "wood", tone(rng, K.timber))
    for i in range(3):
        w.add(box(0.72, 0.022, 0.025).move(0, 0, 0.045).rot_z(i * PI / 3), "wood", K.timber)

    # the counter, across the room from the door: scales, the book, a bell, and nobody
    F.rug(k.sub((0, Y, 0.85)), rng, 2.1, 1.5, shape="oval", colors=(hexcol(0x7A3B2E), hexcol(0x3A2A2A), F.cream, hexcol(0xC98A3C), TEAL))
    c = k.sub((0, 0, -0.62))
    red = hexcol(0x8A4A34)
    for i in range(9):
        x = -0.8 + 0.2 * i
        c.add(box(0.19, 0.78, 0.035, 0.006).move(x, FOOT + 0.42, 0.2), "wood", tone(rng, red, 0.12))
    for x in (-0.88, 0.88):
        c.add(box(0.04, 0.8, 0.44).move(x, FOOT + 0.42, 0), "wood", tone(rng, red * 0.8))
        c.add(box(0.07, 0.84, 0.07).move(x, FOOT + 0.42, 0.2), "wood", tone(rng, K.timber))
    c.add(box(1.96, 0.055, 0.6, 0.014).move(0, FOOT + 0.86, 0), "wood", tone(rng, hexcol(0x6A4A34)), wear=0.7)
    c.add(box(1.7, 0.03, 0.4).move(0, FOOT + 0.4, -0.02), "wood", tone(rng, K.board))
    c.solid((0, FOOT + 0.44, 0), (1.96, 0.88, 0.6))
    top = c.sub((0, FOOT + 0.888, 0))
    T.scales(top.sub((-0.62, 0, -0.02)), rng, 0.4)
    T.open_book(top.sub((0.06, 0.0, 0.08), 0.0), rng, 0.24, 0.32, picture="")
    T.brush(top.sub((0.32, 0.008, 0.1)), (0, 0, 0.08), (0.03, 0.004, -0.1))
    T.abacus(top.sub((0.02, 0, -0.2)), rng)
    b = top.sub((0.55, 0, 0.12))
    b.add(lathe([(0.075, 0), (0.08, 0.012), (0.06, 0.02), (0.012, 0.025)], 16, 0.5), "wood", K.timber)
    b.add(lathe([(0.066, 0.03), (0.064, 0.045), (0.046, 0.08), (0.012, 0.094), (0, 0.095)], 18, 0.8), "metal", K.brass * 1.1, wear=0.2)
    b.add(sphere(0.012, 8, 5).move(0, 0.103, 0), "metal", K.iron, wear=0.3)
    T.candle(top.sub((0.82, 0, -0.12)), rng, light=0.0)
    k.mark("look_1", (-0.05, FOOT, -0.32), 0)
    k.mark("play_n_bell_top_1", (0.62, FOOT, -0.27), 0)
    F.stool(k.sub((0.1, Y, -1.28)), rng, cushion=hexcol(0xC98A3C))

    # behind it shelves bent to the wall, full of what the fox has been paid with
    F.bookshelf(k.sub((0, Y, 0)), rng, curve_=(RM - 0.04, PI - 0.52, PI + 0.52), h=1.72, boards=5, load_=("boxes", "jars", "boxes+bowls", "jars", "boxes+jars"))
    # sealed bottles, with nothing in them
    s = at_wall(1.27, Y, 0.06)
    F.shelf(s, rng, 1.0, 1.22, 3, ("jars", "", ""), 0.26, color=hexcol(0x6A4A34))
    for j in (1, 2):
        for i in range(6):
            _truth(s.sub((-0.40 + 0.16 * i + rng.uniform(-0.012, 0.012), 0.08 + 1.14 / 2 * j + 0.012, 0.13), rng.uniform(-0.3, 0.3)), rng, rng.uniform(0.16, 0.22))
    k.mark("look_2", (1.75 * np.sin(1.27), FOOT, 1.75 * np.cos(1.27)), 1.27 + PI)
    # the mirror that has to look at the wall
    s = at_wall(-1.32, Y, 0.07)
    e = lambda q0, q1: [V(np.cos(b_) * q0, 1.25 + np.sin(b_) * q1, 0) for b_ in np.linspace(0, TAU, 29)[:-1]]
    s.add(extrude([(p[0], p[1]) for p in e(0.36, 0.52)], 0.03).move(0, 0, 0.03), "wood", dapple(hexcol(0x6E5A44), 0.16, 0.3))
    s.add(tube([p + V(0, 0, 0.045) for p in e(0.38, 0.54)], 0.04, 7, closed=True), "metal", K.brass * 0.9, wear=0.5)
    for y in (0.95, 1.5):
        s.add(box(0.56, 0.06, 0.02).move(0, y, 0.07), "wood", tone(rng, K.board))
    s.add(rod((-0.3, 1.55, 0.075), (0, 1.98, 0.03), 0.006, 4), "rope", C.cord)
    s.add(rod((0.3, 1.55, 0.075), (0, 1.98, 0.03), 0.006, 4), "rope", C.cord)
    s.add(sphere(0.02, 7, 5).move(0, 1.98, 0.03), "metal", K.iron)
    n = s.sub((0.03, 1.24, 0.085))
    n.add(F.quad(-0.075, 0.075, -0.11, 0.11, 0.0).rot_z(0.06), "paper", K.paper)
    for x in (-0.03, 0.0, 0.03):
        chalk(n, [(x, 0.08), (x + 0.003, 0.0), (x, -0.07 + abs(x))], 0.012, color=T.T.ink, z=0.003)
    F.chest(at_wall(-1.32, Y, 0.05).sub((-0.05, 0, 0.0)), rng, 0.8, 0.42, 0.4, color=hexcol(0x7A5A3E), metal=K.brass)
    k.mark("look_3", (1.62 * np.sin(-1.32), FOOT, 1.62 * np.cos(-1.32)), -1.32 + PI)
    # the stub of ink on a stand of its own, under glass
    s = k.sub((1.98 * np.sin(-0.68), Y, 1.98 * np.cos(-0.68)), -0.68 + PI)
    s.add(lathe([(0.17, 0), (0.17, 0.03), (0.05, 0.06), (0.04, 0.5), (0.05, 0.62), (0.18, 0.66), (0.18, 0.69), (0, 0.69)], 18, 0.6), "wood", dapple(hexcol(0x6A3A2C), 0.12, 0.3))
    s.add(lathe([(0.12, 0.69), (0.10, 0.725), (0, 0.735)], 18, 0.7), "cloth", hexcol(0xC98A3C))
    s.add(box(0.045, 0.075, 0.022, 0.004).rot_z(0.1).move(0, 0.772, 0), "paint", hexcol(0x14161F), wear=0.1)
    for i in range(7):
        s.add(sphere(0.0022, 5, 3).move(rng.uniform(-0.018, 0.018), 0.772 + rng.uniform(-0.03, 0.03), 0.0115), "paper", K.paper, glow=1.2)
    s.add(F.quad(-0.05, 0.05, 0, 0.055, 0).rot_x(-0.5).move(0, 0.70, 0.14), "paper", K.paper)
    s.post((0, 0, 0), 0.18, 0.75)
    k.mark("look_4", (1.98 * np.sin(-0.68), FOOT, 1.98 * np.cos(-0.68)), -0.68 + PI)
    # the stove, a stool beside it, and where the fox sleeps
    b = 2.42
    s = k.sub((1.92 * np.sin(b), Y, 1.92 * np.cos(b)), b + PI)
    F.round_stove(s, rng, 0.22, 0.7, up=2.62 - Y, light=0.8)
    b = 0.62
    s = k.sub((1.85 * np.sin(b), Y, 1.85 * np.cos(b)), b + PI)
    F.stool(s, rng, r=0.2, h=0.36, style="drum", color=TEAL)
    k.mark("seat_1", (1.85 * np.sin(b), Y + 0.36, 1.85 * np.cos(b)), b + PI)
    b = -2.22
    s = k.sub((1.72 * np.sin(b), Y, 1.72 * np.cos(b)), b + PI)
    for i in range(5):
        q_ = 0.50 + 0.03 * i
        s.add(tube([V(np.cos(v) * q_, 0.035 + 0.055 * i, np.sin(v) * q_) for v in np.linspace(0, TAU, 25)[:-1]], 0.034, 6, closed=True), "wood", tone(rng, K.pale, 0.14))
    T.cushion(s.sub((0, 0.03, 0)), rng, 0.47, 0.2, hexcol(0x7A3B2E))
    T.cushion(s.sub((0.1, 0.18, -0.2)), rng, 0.2, 0.1, hexcol(0xC98A3C))
    s.post((0, 0, 0), 0.6, 0.25)
    # faces to wear when a customer expects somebody else
    T.masks(at_wall(0.80, 1.45, 0.05), rng, ("hero", "fox", "rabbit"), 0.27)
    # lanterns pawned by travellers: under the vault, not one like the other
    for b, q_, l, col, rr in ((0.35, 1.35, 0.38, K.paper, 0.085), (-0.9, 1.15, 0.30, hexcol(0xE8B58A), 0.1), (-2.5, 1.2, 0.34, hexcol(0xC9D6B8), 0.08), (1.75, 1.15, 0.28, hexcol(0xE2C98A), 0.075), (2.75, 1.3, 0.42, K.paper, 0.07)):
        y = WALL + (TOP - WALL) * np.sqrt(1 - (q_ / RM) ** 2) - 0.06
        s = k.sub((q_ * np.sin(b), y - l, q_ * np.cos(b)), b)
        s.add(rod((0, 0, 0), (0, l + 0.04, 0), 0.005, 4), "rope", C.cord)
        T.small_lantern(s, rr, rr * 1.8, col, glow=0.5)
    k.lamp("lamp", (0, 2.15, 0.35), energy=1.0, reach=5.5)
    home.daylight(k, (1.3, 1.5, -0.5), 0.7, 4.0)
    m.inside(k.point((0, FOOT - 0.3, 0)), (2 * RM + 0.1, 3.4, 2 * RM + 0.1), round=True)
    m.inside(r.point((0, FOOT - 0.3, (zb + z0) / 2 - 0.25)), (1.7, 2.6, z0 - zb - 0.4), r.yaw)


def _truth(at, rng, h):
    """an empty bottle with a cork, wax over it and a label"""
    glass = (hexcol(0x9FB8A8), hexcol(0xB8C4B0), hexcol(0xA8B8C4))[int(rng.integers(3))]
    q = h * 0.26
    at.add(lathe([(0, 0), (q, 0.0), (q * 1.05, h * 0.1), (q, h * 0.55), (q * 0.4, h * 0.74), (q * 0.36, h * 0.92), (q * 0.46, h * 0.94)], 12, 0.6), "tile", glass)
    at.add(lathe([(q * 0.5, h * 0.88), (q * 0.52, h), (q * 0.3, h * 1.08), (0, h * 1.09)], 9, 0.7), "paint", RED * 1.1, wear=0.1)
    at.add(wrap(F.quad(-q * 0.62, q * 0.62, h * 0.16, h * 0.46, 0), q * 1.06), "paper", K.paper)
