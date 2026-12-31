"""What stands in the houses of World 1's village: Old Zhou's (house_a), the old couple's, where Yanqing has the small room (house_b), and
Ah Li's workshop (white_house). The houses themselves are in isles_buildings.py, which calls these."""
import numpy as np

import furniture as U
import home
import trifles as L
from isles_buildings import GLASS, PI, At, K, barrel, basket, beam, block, bottle, box, coil, crate, dapple, dried_fish, face_out, hung_coil, jar, net, oar, sheet, tone
from kit import C, TAU, V, Model, Part, curve, cylinder, extrude, hexcol, lathe, rod, sphere, tube


def lattice(r, hx, hz, foot, windows):
    """the bars of the windows seen from within, before the glowing paper. windows: (side, "paper" | "bars", x, y, w, h) as given to walls()"""
    for side, style, x, y, w, h in windows:
        s, y = home.sides(r, hx, hz)[side][0], foot + y
        s.add(sheet([[(x - w / 2, y, -0.088), (x + w / 2, y, -0.088)], [(x - w / 2, y + h, -0.088), (x + w / 2, y + h, -0.088)]], (0, 0, -1)), "paper", K.paper, glow=0.2, phase=r.m.rng.uniform())
        fine = style == "paper"
        nx, ny = (max(2, round(w / 0.22)), max(2, round(h / 0.26))) if fine else (max(3, round(w / 0.11)), 2)
        t = 0.02 if fine else 0.034
        for i in range(1, nx):
            s.add(box(t, h, 0.03).move(x - w / 2 + w * i / nx, y + h / 2, -0.108), "wood", tone(r.m.rng, K.timber * 0.8))
        for i in range(1, ny):
            s.add(box(w, t, 0.026).move(x, y + h * i / ny, -0.106), "wood", tone(r.m.rng, K.timber * 0.8))


def fisher_things(r, rng, F, T, kitchen):
    """a fire in the middle, a net that is never finished, and the tides of all his years on the wall"""
    Y = F + 0.024
    oak = hexcol(0x84603F)
    for x in (-1.75, 1.3):                             # tie beams, and what is kept on them
        r.add(box(0.15, 0.18, 3.7, 0.015).shift_uv(x, 0).move(x, T - 0.03, 0), "wood", tone(rng, K.timber))
    for i, z in enumerate((0.62, 0.8)):
        oar(r, (-2.35, T + 0.09, z), (1.75, T + 0.09, z - 0.12 + 0.1 * i))
    for z in (0.98, 1.05):
        r.add(rod((-2.2, T + 0.09, z), (2.2, T + 0.1, z + 0.05), 0.02, 6), "wood", tone(rng, K.bamboo))
    U.hearth(r.sub((1.3, Y, 0.1)), rng, 0.95, T - 0.12 - Y, light=0.9)
    U.mat(r.sub((1.3, Y, -0.88)), rng, 1.7, 0.8)
    U.mat(r.sub((0.42, Y + 0.005, 0.1), PI / 2), rng, 1.5, 0.7)
    L.cushion(r.sub((1.25, Y + 0.01, -0.82)), rng, 0.25, color=K.blue)
    L.cushion(r.sub((0.42, Y + 0.01, 0.1), 0.3), rng, 0.25, color=hexcol(0x6B7A5A), square=True)
    r.mark("seat_1", (1.25, Y + 0.09, -0.82), 0)
    L.tea_set(r.sub((1.95, Y + 0.01, -0.85), -0.2), rng, 2, color=K.clay)
    # his bed, a net for a curtain
    U.bed(r.sub((-2.48, Y, -1.78)), rng, 0.92, 1.8, 0.36, quilt=(K.blue, K.sky, K.linen, hexcol(0x5E6B62)))
    r.mark("bed_1", (-2.48, Y + 0.44, -0.88), 0)
    net(r, (-1.75, T - 0.1, -1.75), (-1.75, T - 0.1, 0.0), 0.8, rng, 0.08, 0.17)
    r.solid((-2.42, (F + 2.05 + T) / 2, -0.88), (1.2, T - F - 2.05, 1.9))                # no eye behind the curtain
    U.chest(r.sub((-2.5, Y, 0.12)), rng, 0.8, 0.44, 0.42, color=K.plank)
    # the net he is mending
    net(r, (-2.96, F + 1.75, 1.15), (-2.35, F + 1.75, 1.76), 1.55, rng, 0.12, 0.12, color=hexcol(0x7E8A78), spread=0.12)
    r.sub((-2.78, F + 1.3, 1.58), -PI / 4).solid((0, 0, 0), (0.86, 2.6, 0.30))          # nobody stands behind it, nor the camera
    for x, z in ((-2.96, 1.15), (-2.35, 1.76)):
        r.add(rod((x, F + 1.75, z), (x, F + 1.8, z), 0.03, 6), "wood", K.timber)
    basket(r.sub((-1.32, Y, -1.5)), 0.24, 0.3, rng, fill=K.pale)
    for z in (0.92, 1.28):
        hung_coil(r.sub((-2.95, F + 1.72 - 0.1 * (z > 1), z - 1.75), PI / 2), 0.17, C.cord if z < 1 else K.net)
    L.floats(r.sub((-2.62, Y, 1.42)), rng, 3, 0.1, floor=True)
    U.stool(r.sub((-2.05, Y, 0.92)), rng)
    r.add(box(0.16, 0.012, 0.03, 0.0).rot_y(0.7).move(-2.05, Y + 0.39, 0.92), "wood", K.bamboo)      # the needle
    # the tides, two lines a day, and a small boat on the table below them
    b = r.sub((0.1, F + 1.5, -1.66))
    b.add(box(1.5, 0.78, 0.025, 0.008).move(0, 0, 0.0), "wood", K.timber * 0.75)
    for i in range(3):
        x = -0.485 + 0.485 * i
        b.add(box(0.455, 0.68, 0.006).rot_z(rng.uniform(-0.012, 0.012)).move(x, 0, 0.0195), "paper", tone(rng, K.paper, 0.05), glow=0.02)
        wave = lambda y, u: y + 0.02 * np.sin(u * 40 + i + y * 9)
        for n in range(7):
            y = 0.26 - 0.085 * n
            u = np.linspace(-0.19, 0.19, 26)
            if i < 2 or n < 5:
                b.add(tube(np.stack([x + u, wave(y, u), 0 * u + 0.025], 1), 0.0028, 3).scale(1, 1, 1), "paint", K.blue * 0.6)
            for k in range(5):
                if (i < 2 or n < 5) and rng.uniform() < 0.8:
                    b.add(box(0.014, 0.02, 0.002).rot_z(rng.uniform(-0.3, 0.3)).move(x - 0.16 + 0.08 * k, y - 0.036, 0.025), "paint", K.dark * 3)
    t = r.sub((0.1, Y, -1.5))
    U.high_table(t, rng, 1.3, 0.5, 0.62)
    boat = t.sub((-0.33, 0.68, 0.02), 0.15)
    u = np.linspace(-1, 1, 15)
    half = 0.078 * (1 - np.abs(u) ** 2.6) + 0.004
    lift = 0.05 * np.abs(u) ** 2.5
    hull = np.stack([np.stack([u * 0.27, lift + h, half * q], 1) for q, h in ((1.0, 0.055), (0.86, 0.015), (0.45, -0.012), (0, -0.016), (-0.45, -0.012), (-0.86, 0.015), (-1.0, 0.055))])
    for flip in (1, -1):
        boat.add(sheet(hull, (0, -flip, 0)), "wood", K.pale * (1.0 if flip > 0 else 0.7))
    for q in (-1, 1):
        boat.add(tube(np.stack([u * 0.27, lift + 0.056, half * q], 1), 0.005, 5), "wood", K.weathered * 0.7)
    for x in (-0.12, 0.02, 0.15):
        boat.add(box(0.03, 0.006, 0.135).move(x, 0.045, 0), "wood", K.pale * 0.85)
    for x in (-0.13, 0.13):
        boat.add(box(0.025, 0.05, 0.12, 0.004).move(x, -0.032, 0), "wood", K.plank)
    r.mark("look_3", (-0.35, F, -1.05), 0)
    L.papers(t.sub((0.05, 0.625, 0.03)), rng, 3)
    L.ink_stone(t.sub((0.42, 0.625, -0.02)), rng)
    U.stool(r.sub((0.72, Y, -1.3)), rng, style="square")
    r.mark("look_1", (0.45, F, -1.3), 0)
    dried_fish(r, (1.3, T - 0.13, -1.45), (2.95, T - 0.05, -1.45), rng, 6)
    crate(r.sub((2.5, Y, -1.42), 0.08), 0.62, 0.36, 0.42, rng=rng)
    coil(r.sub((2.5, Y + 0.37, -1.42)), 0.2, 4)
    # a boat's bell beside the door
    q = r.sub((0.2, F + 1.7, 1.76), PI)
    q.add(box(0.12, 0.2, 0.03, 0.008).move(0, 0, 0.015), "wood", K.timber)
    q.add(tube([(0, 0.05, 0.02), (0, 0.1, 0.1), (0, 0.06, 0.19), (0, 0.0, 0.19)], 0.011, 6), "metal", K.iron * 1.5, wear=0.6)
    q.add(lathe([(0.0, 0.0), (0.035, -0.005), (0.055, -0.04), (0.066, -0.12), (0.096, -0.175), (0.1, -0.195), (0.088, -0.195), (0.05, -0.1), (0, -0.05)][::-1], 22, 0.6).move(0, 0.0, 0.19), "metal", K.brass, wear=0.4)
    q.add(tube([(0, -0.06, 0.19), (0.004, -0.24, 0.19), (0, -0.46, 0.195)], 0.009, 5), "rope", C.cord)
    q.add(sphere(0.022, 8, 6).move(0, -0.2, 0.19), "metal", K.iron * 1.5)
    q.add(sphere(0.02, 7, 5).move(0, -0.47, 0.195), "rope", C.cord)
    r.mark("play_n_bell_1", (0.2, F, 1.45), 0)
    L.shoes(r.sub((-0.02, Y, 1.55), PI), rng, ("boots",), colors=(K.dark * 4,))
    L.pegs(r.sub((2.5, F + 1.62, 1.77), PI), rng, ("cape", "hat"), 0.46)
    barrel(r.sub((2.68, Y, 1.42)), 0.23, 0.55)
    home.daylight(r, (0.2, F + 1.45, 1.35), 0.9, 5.5)
    home.daylight(r, (-2.4, F + 1.3, 0.2), 0.5, 3.6)
    # the kitchen
    KX, KZ, kx, kz, KF = kitchen
    k, G = r.sub((KX, 0, KZ)), KF + 0.024
    U.cook_stove(k.sub((0.2, G, -kz + 0.21)), rng, 1.05, 0.64, 0.6, up=2.24)
    L.pans(k.sub((0.02, KF + 1.68, -kz + 0.22)), rng, 0.56, ("wok", "ladle", "sieve"))
    jar(k.sub((-0.76, G, -kz + 0.44)), 0.21, 0.46)
    w = k.sub((kx - 0.47, G, 0.22), -PI / 2)
    U.high_table(w, rng, 0.95, 0.5, 0.62)
    L.plate(w.sub((0.2, 0.625, 0.0)), rng, "fish")
    L.bowls(w.sub((-0.2, 0.625, -0.05)), rng, 3)
    e = k.sub((0.58, G, kz - 0.21), PI)
    U.shelf(e, rng, 0.66, 0.95, 3, ("jars", "bowls", "jars"), d=0.24)
    L.bottle(e.sub((-0.16, 0.955, 0.12)), rng, "gourd", 0.3, K.clay)
    L.cup(e.sub((0.02, 0.955, 0.15)), fill=hexcol(0x8A5A30))
    L.bottle(e.sub((0.2, 0.955, 0.1)), rng, "round", 0.2, K.dark * 5)
    k.mark("look_2", (0.5, KF, kz - 0.5), 0)
    L.garlic(k.sub((kx - 0.23, KF + 1.72, -0.62), -PI / 2), rng)


def straw_height(xz, hx, hz, low, top):
    """height of straw_within() over points of a room"""
    rise = np.clip(np.minimum(hx - 0.1 - np.abs(xz[:, 0]), hz - 0.1 - np.abs(xz[:, 1])) / (hz - 0.1), 0, 1)
    return low - 0.02 + (top - low) * rise


def straw_within(r, hx, hz, low, top, rng):
    """what one sees under a thatched roof: straw over bamboo, black with old smoke towards the top, and beams from wall to wall"""
    x, z = hx - 0.1, hz - 0.1
    a = x - z
    soot = lambda p: K.straw * 0.62 * (1 - 0.62 * np.clip((p[:, 1:2] - low) / (top - low), 0, 1)) * (1 + 0.16 * np.sin(p[:, :1] * 31 + np.sin(p[:, 1:2] * 7) * 2) * np.sin(p[:, 2:] * 27))
    for f, e, g in ((r, x, z), (r.sub((0, 0, 0), PI), x, z), (r.sub((a, 0, 0), PI / 2), z, z), (r.sub((-a, 0, 0), -PI / 2), z, z)):
        end = a if e == x else 0.0
        v = np.linspace(0, 1, 9)
        q = np.array([np.stack([np.linspace(-1, 1, 21) * (e + (end - e) * t), np.full(21, low - 0.02 + (top - low) * t), np.full(21, g * (1 - t))], 1) for t in v])
        p = sheet(q, (0, -1, -0.5))
        block(r.m, p.clone().rot_y(f.yaw).at(f.p), both=True)
        f.add(p, "rope", soot)
        n = max(2, round(2 * e / 0.62))
        for i in range(n):
            u = -e + (i + 0.5) * 2 * e / n
            t = min(1.0, (e - abs(u)) / max(e - end, 1e-6)) if abs(u) > end else 1.0
            if t > 0.2:
                f.add(rod((u, low - 0.05, g - 0.03), (u, low - 0.05 + (top - low) * t, g * (1 - t) - 0.03), 0.03, 6), "wood", tone(rng, K.bamboo * 0.55, 0.2))
        for t in (0.3, 0.62):
            w = e + (end - e) * t - 0.03
            f.add(rod((-w, low - 0.07 + (top - low) * t, g * (1 - t) - 0.06), (w, low - 0.07 + (top - low) * t, g * (1 - t) - 0.06), 0.022, 6), "wood", tone(rng, K.bamboo * 0.5, 0.2))
    r.add(rod((-a - 0.1, top - 0.1, 0), (a + 0.1, top - 0.1, 0), 0.06, 8), "wood", K.timber * 0.7)
    for k in (-1, 1):
        b = min(1.05, a + 0.35)
        r.add(tube([(k * b, low + 0.0, -z - 0.05), (k * b, low + 0.06, 0), (k * b, low + 0.0, z + 0.05)], 0.085, 8), "wood", tone(rng, K.timber * 0.9))


def wheel_stand(at, rng):
    """what house_b_wheel turns in: a bench on three legs, two uprights, the spindle with its wool, a stool for whoever spins. The wheel hangs at x -0.2, y 0.46"""
    wood = hexcol(0x8E6B48)
    at.add(box(0.95, 0.05, 0.16, 0.012).move(0, 0.13, 0), "wood", tone(rng, wood))
    for x, z in ((-0.4, -0.12), (-0.4, 0.12), (0.4, 0.0)):
        at.add(rod((x, 0.14, z * 0.4), (x * 1.08, 0, z), 0.02, 6), "wood", tone(rng, wood))
    for z in (-0.065, 0.065):
        at.add(box(0.05, 0.42, 0.025, 0.006).move(-0.2, 0.34, z), "wood", tone(rng, wood * 0.85))
    for x in (0.27, 0.41):
        at.add(box(0.03, 0.24, 0.05, 0.006).move(x, 0.26, 0), "wood", tone(rng, wood * 0.85))
    at.add(rod((0.2, 0.36, 0), (0.56, 0.36, 0), 0.008, 6), "metal", K.iron * 2, wear=0.4)
    at.add(sphere(0.05, 10, 7).scale(1.5, 1, 1).move(0.34, 0.36, 0), "cloth", K.linen)
    for y in (0.2, -0.2):
        at.add(tube([(-0.2, 0.46 + y * 1.25, 0.035), (0.24, 0.36 + y * 0.12, 0.035)], 0.003, 4), "rope", K.linen)
    at.solid((0, 0.25, 0), (0.95, 0.5, 0.24))


def farmers_things(r, rng, F, T):
    """cook, eat, spin and weave in one room"""
    Y = F + 0.024
    green, plum = hexcol(0x5F7355), hexcol(0x6A5270)
    U.kang(r.sub((-1.5, Y, -1.88)), rng, 2.1, 1.2, quilts=(K.blue, K.ochre, green, K.linen), table=False)
    U.pillow(r, 0.2, 0.1, 0.42, -1.86, Y + 0.425, -1.3, K.linen)
    r.mark("bed_1", (-1.18, Y + 0.44, -1.3), PI / 2)
    U.cook_stove(r.sub((0.17, Y, -1.88)), rng, 1.08, 0.7, 0.6, up=2.72, top="hood", color=hexcol(0xCDB68E))
    U.cupboard(r.sub((1.5, Y, -1.88)), rng, 0.95, 1.5, 0.42, panels=hexcol(0x8FA08A))
    basket(r.sub((1.3, Y + 1.52, -1.66)), 0.17, 0.2, rng, fill=hexcol(0xC9A24E))
    jar(r.sub((2.28, Y, -1.62)), 0.22, 0.5)
    U.loom(r.sub((1.74, Y, 0.0), -PI / 2), rng, weave=(K.blue, K.linen, K.sky, K.ochre))
    r.mark("look_2", (1.05, F, 0.0), 0)
    wheel_stand(r.sub((1.78, Y, 1.42), PI), rng)
    r.mark("wheel", (1.98, Y + 0.46, 1.42), PI)
    r.mark("play_lever_1", (1.7, F, 1.25), 0)
    L.wool_basket(r.sub((2.32, Y, 0.98)), rng, colors=(K.blue, K.ochre, K.linen, green), escaped=False)
    # three eat here, when the third one comes
    t = r.sub((-1.62, Y, 1.2))
    U.rug(t, rng, 1.75, 1.3, shape="oval", style="braid", colors=(K.ochre, K.blue, K.linen, green, plum))
    U.round_table(t, rng, 0.42, 0.3)
    L.plate(t.sub((0.0, 0.305, 0.02)), rng, "dumplings", 0.12)
    for a, s in ((PI / 2, 1.0), (-PI / 2, 1.0), (0.1, 1.0)):
        L.cup(t.sub((np.sin(a) * 0.3, 0.305, np.cos(a) * 0.3)), 0.055 * s, 0.05 * s, C.celadon, K.linen)
    L.cushion(t.sub((0.68, 0.01, 0.0)), rng, 0.24, color=K.blue)
    L.cushion(t.sub((-0.66, 0.01, 0.05)), rng, 0.24, color=plum)
    L.cushion(t.sub((0.05, 0.01, 0.52)), rng, 0.24, color=green)
    r.mark("seat_1", (-0.94, Y + 0.09, 1.2), -PI / 2)
    r.mark("look_1", (-1.55, F, 0.85), 0)
    L.calendar(r.sub((-2.54, F + 1.75, 1.0), PI / 2), rng, day="十二", board=K.blue)
    L.pegs(r.sub((2.53, F + 1.62, 1.12), -PI / 2), rng, ("robe", "hat"), 0.5, colors=(plum, green, plum))
    L.drying(r, (-1.05, T - 0.06, 0.35), (1.05, T - 0.06, 0.35), rng, ("corn", "garlic", "persimmons", "corn", "herbs", "garlic"))
    L.shoes(r.sub((1.02, Y, 1.72), PI), rng, ("clogs", "cloth"), colors=(K.blue, K.ochre, green))
    home.daylight(r, (0.0, F + 1.45, 1.25), 0.9, 5.5)


def painter_things(s, rng, F):
    """Yanqing's room: the same island nine years long, and three sheets that wait"""
    Y = F + 0.024
    green, russet = hexcol(0x6F8267), hexcol(0x8A4A34)
    U.bed(s.sub((-1.53, Y, -0.8), PI / 2), rng, 0.88, 1.7, 0.32, quilt=(green, K.linen, K.ochre, hexcol(0x4F5F62)))
    s.mark("bed_2", (-0.7, Y + 0.4, -0.8), PI / 2)
    for i, x in enumerate((-1.12, -0.7, -0.28)):              # nothing on them but the name of a place
        p = s.sub((x, F + 1.42 + 0.03 * (i % 2), -1.272))
        p.add(box(0.34, 0.44, 0.005).rot_z(0.02 * (i - 1)), "paper", tone(rng, K.paper * 1.05, 0.04), glow=0.04)
        for k in range(2 + i % 2):
            p.add(box(0.016, 0.02, 0.002).move(0.12, 0.16 - 0.032 * k, 0.004), "paint", K.dark * 3)
        p.add(sphere(0.009, 7, 5).move(0, 0.2, 0.006), "metal", K.brass)
    s.mark("look_4", (-0.35, F, -0.2), 0)
    # the easel, and on it what stands beyond the sea
    e = s.sub((0.88, Y, -0.78), -0.35)
    wood = hexcol(0x8A6748)
    for k in (-1, 1):
        e.add(beam([(k * 0.3, 0, 0.1), (k * 0.06, 1.62, -0.17)], 0.035, 0.04), "wood", tone(rng, wood))
    e.add(beam([(0, 0, -0.46), (0, 1.5, -0.18)], 0.035, 0.04), "wood", tone(rng, wood))
    e.add(box(0.74, 0.035, 0.08, 0.006).move(0, 0.55, 0.09), "wood", tone(rng, wood))
    lean = lambda p: p.rot_x(-0.16).move(0, 0.58, 0.075)
    e.add(lean(box(0.68, 0.8, 0.022, 0.004).move(0, 0.4, 0)), "wood", K.pale)
    e.add(lean(box(0.64, 0.76, 0.004).move(0, 0.4, 0.012)), "paper", K.paper, glow=0.03)
    def paint(points, color, z=0.0172):
        P = np.array([(x, y, z) for x, y in points], float)
        e.add(lean(face_out(Part(P, np.tile((0.0, 0.0, 1.0), (len(P), 1)), P[:, :2], [(0, i, i + 1) for i in range(1, len(P) - 1)]))), "paint", color)
    mist = lambda k: K.paper * (1 - k) + hexcol(0x4A5C66) * k
    for x, w, k in ((-0.2, 0.05, 0.5), (0.04, 0.075, 0.7), (0.235, 0.045, 0.38)):        # they go on past the upper edge
        for i in range(6):
            y0, y1 = 0.3 + 0.08 * i, 0.3 + 0.08 * (i + 1) + (0.0 if i < 5 else 0.0)
            paint([(x - w, y0), (x + w, y0), (x + w, y1), (x - w, y1)], mist(k * (0.35 + 0.13 * i)), 0.0164)
    paint([(-0.32, 0.3), (-0.32, 0.12), (0.32, 0.12), (0.32, 0.3)], mist(0.3))
    for i in range(6):
        y = 0.28 - 0.026 * i
        paint([(-0.3 + 0.1 * (i % 3), y), (0.02 + 0.09 * (i % 2), y - 0.004), (0.12 + 0.1 * (i % 2), y), (0.02, y + 0.004)], mist(0.7), 0.0192)
    paint([(-0.32, 0.12), (-0.32, 0.02), (0.32, 0.02), (0.32, 0.05), (0.1, 0.085), (-0.08, 0.15), (-0.2, 0.2), (-0.27, 0.17)][::-1], hexcol(0x39433C), 0.0204)
    paint([(-0.19, 0.19), (-0.186, 0.19), (-0.184, 0.215), (-0.192, 0.215)], K.dark * 2, 0.0216)       # somebody, for the scale
    s.mark("look_5", (0.62, F, -0.35), 0)
    for i, (x, z, a) in enumerate(((1.36, -0.98, 0.1), (1.42, -0.9, 0.2))):              # earlier ones, faces to the wall
        s.add(box(0.03, 0.72, 0.56, 0.004).rot_z(-0.12).move(x, Y + 0.37, z), "wood", tone(rng, K.pale))
    # colours on the floor, where she can reach them
    f = s.sub((0.28, Y, -0.62))
    for i, c in enumerate((K.blue, green, K.ochre, russet, K.linen)):
        L.cup(f.sub((0.08 * (i % 3) - 0.05, 0, 0.09 * (i // 3) + 0.02 * (i % 2))), 0.034, 0.03, L.T.white, c)
    L.brush_pot(f.sub((-0.12, 0, 0.16)), rng, 6)
    U.stool(s.sub((0.5, Y, 0.0)), rng, h=0.36, cushion=green)
    L.papers(s.sub((-0.45, Y, 0.55)), rng, 5, 0.26, weight=False)
    # the count of the leaves
    c = s.sub((0.62, Y, 1.27), PI)
    U.chest(c, rng, 0.72, 0.4, 0.36, color=K.pale)
    L.open_book(c.sub((0.0, 0.43, 0.2)), rng, picture="leaf")
    for x, z, a in ((-0.22, 0.24, 0.4), (-0.26, 0.12, 1.9), (0.24, 0.26, 3.0)):
        k = c.sub((x, 0.425, z), a)
        pts = [V(np.sin(q) * m, 0, np.cos(q) * m) * 0.045 for i, q in enumerate(np.linspace(0, TAU, 11)[:-1]) for m in ((1.0 if i % 2 == 0 else 0.45),)]
        k.add(face_out(Part(np.array([V(0, 0.004, 0)] + pts + pts[:1]), np.tile((0.0, 1.0, 0.0), (12, 1)), np.zeros((12, 2)), [(0, i, i + 1) for i in range(1, 11)])), "leaf", russet, glow=0.1)
    s.mark("look_3", (0.6, F, 0.85), 0)
    L.scroll_jar(s.sub((1.32, Y, -0.36)), rng, 6, 0.11, 0.3)
    L.scroll_painting(s.sub((1.53, F + 1.86, -0.32), -PI / 2), rng, "moon", 0.36, 0.72)
    L.mouse_hole(s.sub((-1.53, Y, 0.62), PI / 2), rng)
    s.add(rod((0.1, 2.99, 0.1), (0.1, 3.55, 0.1), 0.006, 4), "rope", C.cord)
    L.ceiling_lamp(s.sub((0.1, 3.0, 0.1)), rng, "drum", 0.12, light=0.7, reach=4.5)
    home.daylight(s, (-0.95, F + 1.15, 0.15), 0.6, 3.8)


def oven(at, rng):
    """a small glass oven of clay with a glowing mouth towards +z, a shelf round it, and a flue as crooked as the chimney it leads to"""
    clay = hexcol(0xA98C72)
    at.add(lathe([(0.56, 0), (0.56, 0.42), (0.6, 0.44), (0.6, 0.5), (0.5, 0.5)], 20, 0.5), "stone", dapple(K.foot * 1.05, 0.2, 0.4))
    at.add(lathe([(0.5, 0.5), (0.5, 0.7), (0.45, 0.93), (0.33, 1.1), (0.2, 1.2)], 20, 0.6), "plaster", dapple(clay, 0.16, 0.4, 3.0), wear=0.4)
    mouth = lambda r, y0=0.0: ([(-r, y0)] + [(-r * np.cos(a), 0.12 + r * np.sin(a)) for a in np.linspace(0, PI, 9)] + [(r, y0)])[::-1]
    m = at.sub((0, 0.56, 0.5))
    m.add(extrude(mouth(0.2, -0.05), 0.1, 0.02).move(0, 0, -0.04), "plaster", clay * 0.8)
    m.add(extrude(mouth(0.145), 0.02).move(0, 0, 0.058), "glow", V(1.0, 0.36, 0.08) * 1.4, glow=0.75)
    m.add(extrude(mouth(0.085), 0.02).move(0, 0.03, 0.066), "glow", V(1.0, 0.62, 0.22) * 2.2, glow=0.9)
    m.lamp("always", (0, 0.2, 0.42), color=(1.0, 0.5, 0.2), energy=0.9, reach=4.0)
    for k in (-1, 1):                          # the pipe, and an iron with a drop of glass at its end
        at.add(rod((k * 0.34, 0.02, 0.72), (k * 0.3, 1.25, 0.47), 0.012, 6), "metal", K.iron * 1.6, wear=0.7)
    at.add(sphere(0.05, 10, 7).scale(1, 1.3, 1).move(0.3, 1.28, 0.465), "paint", GLASS[0] * 1.3, wear=0.0)
    at.post((0, 0, 0), 0.58, 1.2)


def mender_things(r, rng, F, X, hx, hz):
    """the bench in the light of the round window, an oven, and bottles wherever there is a board"""
    Y, back = F + 0.024, X - 2 * hx + 0.22
    teal, rose = hexcol(0x5C8482), hexcol(0x8A6A72)
    U.rug(r.sub((-0.25, Y, 0.0)), rng, 1.9, 1.9, shape="round", style="medallion", colors=(teal, teal * 0.45, K.linen, K.ochre, rose))
    # the bench
    t = r.sub((0.92, Y, 1.42))
    U.high_table(t, rng, 1.55, 0.62, 0.66)
    j = t.sub((0.12, 0.665, 0.02))
    j.add(lathe([(0.07, 0), (0.1, 0.012), (0.1, 0.03), (0.07, 0.04)], 14).move(0, 0, 0), "rope", C.cord)
    j.add(lathe([(0, 0.02), (0.07, 0.02), (0.15, 0.1), (0.165, 0.18), (0.13, 0.27), (0.05, 0.33), (0.04, 0.42), (0.052, 0.43), (0.052, 0.45), (0, 0.45)], 20, 0.8), "glow", hexcol(0xBFD8BC) * 0.9, glow=0.28)
    for a0, pts in ((PI + 0.3, ((0, 0.3), (0.12, 0.25), (0.05, 0.19), (0.17, 0.12))), (PI + 0.3, ((0.05, 0.19), (-0.1, 0.16)))):          # where it was cracked, brass
        j.add(tube([V(np.sin(a0 + a) * 1, 0, np.cos(a0 + a) * 1) * (0.166 - 0.9 * abs(y - 0.18) ** 1.6) + V(0, y, 0) for a, y in pts], 0.0045, 4), "metal", K.brass, wear=0.2)
    L.oil_lamp(t.sub((0.55, 0.665, -0.12)), rng)
    L.magnifier(t.sub((-0.2, 0.665, 0.16), 0.4), rng)
    for x, z, h in ((-0.62, -0.14, 0.24), (-0.45, -0.18, 0.18), (0.68, 0.12, 0.2)):
        bottle(t.sub((x, 0.665, z)), rng, h)
    for i in range(7):                         # splinters, sorted by colour, more or less
        t.add(box(0.03, 0.006, 0.02).rot_y(i * 1.9).move(-0.55 + 0.045 * i, 0.67, 0.12 + 0.03 * (i % 3)), "paint", GLASS[i % len(GLASS)] * 1.4, wear=0.0)
    L.pegs(r.sub((-0.38, F + 1.62, X - 0.23), PI), rng, ("bag",), 0.3, colors=(teal, teal, teal))
    U.chair(r.sub((0.8, Y, 0.78), 0.12), rng, cushion=teal)
    r.mark("seat_1", (0.8, Y + 0.41, 0.78), 0.12)
    r.mark("look_1", (1.15, F, 1.12), 0)
    # the oven under that chimney
    o = r.sub((1.2, Y, -0.75), -PI / 2 + 0.45)
    oven(o, rng)
    r.add(tube(curve([(1.2, Y + 1.10, -0.75), (1.22, Y + 1.55, -0.75), (1.1, 2.6, -0.75), (1.05, 3.6, -0.75)], 5), 0.175, 16), "plaster", dapple(K.lime * 0.9, 0.12, 0.6), wear=0.3)
    for i, x in enumerate((-0.3, 0.05)):
        bottle(o.sub((-0.42 + 0.2 * i, 0.5, 0.38 - 0.03 * i)), rng, 0.15)
    # bottles before the window
    def row(at, w, h, d):
        x = -w / 2 + 0.09
        while x < w / 2 - 0.05:
            hh = min(rng.uniform(0.18, 0.34), h - 0.03)
            if rng.uniform() < 0.9:
                bottle(at.sub((x, 0.0, d * rng.uniform(0.4, 0.6))), rng, hh, lit=rng.uniform() < 0.12)
            x += rng.uniform(0.13, 0.2)
    U.shelf(r.sub((-1.88, Y, -0.08), PI / 2), rng, 1.6, 1.62, 5, (("boxes"), row, row, row, row), d=0.27)
    r.mark("look_3", (-1.5, F, -0.1), 0)
    # her bed, and a table for letters
    U.bed(r.sub((-1.4, Y, back)), rng, 0.95, 1.78, 0.34, quilt=(rose, teal, K.linen, K.ochre))
    L.cat(r.sub((-1.42, Y + 0.41, back + 1.45), 0.5), rng, "grey")
    r.mark("bed_1", (-1.4, Y + 0.42, back + 0.86), 0)
    q = r.sub((0.02, Y, back + 0.27))
    U.high_table(q, rng, 0.95, 0.5, 0.62)
    L.ink_stone(q.sub((0.25, 0.625, -0.04)), rng)
    L.candle(q.sub((-0.38, 0.625, -0.1)), rng)
    q.add(box(0.14, 0.004, 0.1).move(-0.1, 0.63, 0.08), "cloth", teal)
    q.add(box(0.026, 0.003, 0.036).rot_y(0.2).move(-0.1, 0.634, 0.08), "paper", K.paper, glow=0.15)
    U.stool(r.sub((0.0, Y, back + 0.78)), rng, cushion=rose)
    r.mark("look_2", (0.0, F, back + 0.62), 0)
    U.wash_stand(r.sub((1.35, Y, back)), rng, back=1.15, towel=K.linen, stripe=teal)
    L.herbs(r.sub((0.72, F + 1.72, back + 0.02)), rng)
    # bottles on strings: she tries by ear whether they are whole
    y = 2.98
    r.add(box(3.1, 0.13, 0.12, 0.012).move(0, y, 0.0), "wood", tone(rng, K.timber))
    for i in range(5):
        l = Model("b")
        h = 0.34 - 0.035 * i
        bottle(At(l), rng, h, lit=i == 3)
        x = -0.62 + 0.29 * i
        r.add(rod((x, y, 0.0), (x, y - 0.24 - 0.02 * i, 0.0), 0.005, 4), "rope", C.cord)
        for kind, ps in l.bins.items():
            for p, col, aux, _ in ps:
                r.add(p.move(x, y - 0.24 - 0.02 * i - h, 0.0), kind, col, glow=aux[:, 1])
    r.mark("play_n_glass_1", (-0.1, F, 0.0), 0)
    home.daylight(r, (0.72, F + 1.3, 1.2), 1.1, 5.5)
    home.daylight(r, (-0.2, F + 1.4, back + 0.6), 0.5, 4.0)
