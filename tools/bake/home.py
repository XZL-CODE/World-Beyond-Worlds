"""Houses one can walk into. Each is made of models that belong together and are saved together:

    <name>            the house as before, seen from outside; hollow now, with a real opening where a door is
    <name>_door ...   each leaf of a door, its origin on the hinge ("_door", "_door_b" the other leaf of the same door, "_door_2" another door)
    <name>_in         the room: inner walls, floor, furniture. Drawn only while a door is open or somebody is in there

    H = Home("house_a", 31);  m, rng, h, r = H.m, H.rng, H.h, H.r      h draws on the house, r in the room: the same axes, the same numbers
    way_in(h, x, w, h)         the frame of a door without the door      leaf = H.leaf(h.sub((x - w / 2, F, z)), opens=1.8); planks(leaf, ...)
    hollow(h, ...)             solid walls with gaps for the doors       lining(r, ...)  what one sees of them from within
    r.mark("look_1", at, yaw)  something to look at, see core/play/home.gd and text/home.gd
    H.r.m.inside(...)          where one is indoors: the camera comes closer, the wind stays outside
    H.save(age=(0.022, 1.0))

In a frame x runs to the right of whoever looks at the front from outside, y up, z towards them. So the room lies towards -z of its front wall."""
import numpy as np

from isles_buildings import PI, At, K, V, age, beam, block, box, build, gable, panel, sheet, tone
from kit import Model, Part, cylinder, tube

DIM, FILL = 0.62, 0.42          # of the daylight finds its way into a room, and how evenly
DAY = (1.0, 0.93, 0.82)


class Home:
    def __init__(self, name, seed):
        self.m, self.rng, self.h = build(name, seed)
        self.room = Model(name + "_in")
        self.room.rng = np.random.default_rng(seed + 1000)
        self.room.dim, self.room.fill = DIM, FILL
        self.r = At(self.room, yaw=PI)
        self.leaves = []

    def leaf(self, hinge, tag="", opens=1.8, slide=(0, 0, 0), solid=True):
        """a frame to draw one leaf of a door in; its origin, at floor height, is the hinge. hinge: that place, as a frame of the house.
        opens: how far it turns, radians; with the leaf drawn towards +x a positive number opens it inwards, drawn towards -x a negative one.
        slide: how far it goes along its own axes instead. tag: "" the first door, "_b" its second leaf, "_2" the next door, "_2_b" ..."""
        l = Model(self.m.name + "_door" + tag)
        l.rng = self.rng
        at = At(l, hinge.p, hinge.yaw, hinge.size)
        self.leaves.append((l, at, tag, opens, slide, solid))
        return at

    def save(self, age_by=None, rays=32, far=5.0, room_rays=48):
        if age_by:
            for m in [self.m, self.room] + [l[0] for l in self.leaves]:
                age(m, *age_by)
        for l, at, tag, opens, slide, solid in self.leaves:
            for ps in l.bins.values():
                for p, *_ in ps:
                    p.move(*-at.p).rot_y(-at.yaw)
            if solid:
                lo, hi = l.bounds()
                l.solid_box((lo + hi) / 2, np.maximum(hi - lo, [0.05, 0.05, 0.09]))
            l.mark("open", V(*slide), opens)
            self.m.mark("hinge" + tag, at.p, at.yaw)
            l.save(rays=rays, quiet=True)
        self.room.walls.append(self.m.triangles())
        self.m.save(rays=rays)
        # light comes in by the doorways, so the leaves are no part of what keeps it out
        self.room.save(rays=room_rays, far=far, lods=False)
        return self


def daylight(r, at, energy=1.2, reach=5.0, color=DAY):
    """the light of the day that comes in at a window or a door: a lamp half a metre in front of it. Two or three to a room, they cost as much as any"""
    r.lamp("day", at, color=color, energy=energy, reach=reach)


def trim(m, inside, since, finer=4):
    """takes away what an annex leaves standing in the room it leans against. inside(points): whether they lie in there;
    since: {kind: how many parts there were before the annex}"""
    def split(row, pick):
        p, *more = row
        t = p.idx[pick]
        e = np.sort(np.stack([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]], 1).reshape(-1, 2), 1)
        u, back = np.unique(e, axis=0, return_inverse=True)
        mid = back.reshape(-1, 3) + len(p.pos)
        half = lambda a: np.concatenate([a, (a[u[:, 0]] + a[u[:, 1]]) / 2]) if np.ndim(a) and len(a) == len(p.pos) else a
        more = [half(np.asarray(a)) for a in more]
        a, b, c = t.T
        x, y, z = mid.T
        p.pos, p.nrm, p.uv = half(p.pos), half(p.nrm), half(p.uv)
        p.idx = np.concatenate([p.idx[~pick], np.stack([a, x, z], 1), np.stack([x, b, y], 1), np.stack([z, y, c], 1), np.stack([x, y, z], 1)])
        return (p, *more)
    for kind, ps in m.bins.items():
        for i in range(since.get(kind, 0), len(ps)):
            for _ in range(finer):
                k = inside(ps[i][0].pos)[ps[i][0].idx]
                cross = k.any(1) & ~k.all(1)
                if not cross.any():
                    break
                ps[i] = split(ps[i], cross)
            p = ps[i][0]
            p.idx = p.idx[~inside(p.pos)[p.idx].any(1)]


# ---------------------------------------------------------------- walls


def sides(at, hx, hz):
    """the four walls of a house as frames that look outwards, and half the length of each: front back left right"""
    return {"front": (at.sub((0, 0, hz)), hx), "back": (at.sub((0, 0, -hz), PI), hx), "right": (at.sub((hx, 0, 0), PI / 2), hz), "left": (at.sub((-hx, 0, 0), -PI / 2), hz)}


def hollow(at, hx, hz, foot, top, gaps=(), thick=0.2):
    """solid walls to bump into. gaps: (side, x, width, height above the floor); a side without a wall: (side, None)"""
    for name, (s, half) in sides(at, hx, hz).items():
        mine = sorted([g for g in gaps if g[0] == name], key=lambda g: g[1] or 0)
        if any(g[1] is None for g in mine):
            continue
        x0 = -half
        for _, x, w, h in mine:
            if x - w / 2 - x0 > 0.02:
                s.solid(((x0 + x - w / 2) / 2, (foot + top) / 2, -thick / 2), (x - w / 2 - x0, top - foot, thick))
            if top - foot - h > 0.02:
                s.solid((x, (foot + h + top) / 2, -thick / 2), (w, top - foot - h, thick))
            x0 = x + w / 2
        if half - x0 > 0.02:
            s.solid(((x0 + half) / 2, (foot + top) / 2, -thick / 2), (half - x0, top - foot, thick))


def under_roof(at, half, height, front, back, top, thick=0.12):
    """the underside of a gable roof to bump into, and its two gable walls. height: what gable_roof gives back; front, back: how far down it goes"""
    zs = np.linspace(-back, front, 13)
    y = np.array([height(z) for z in zs]) - thick
    q = np.stack([np.stack([np.full(13, x), y, zs], 1) for x in (-half - 0.3, half + 0.3)])
    a = At(at.m, at.p, at.yaw, at.size)
    place = lambda p: p.rot_y(a.yaw).at(a.p)
    block(at.m, place(sheet(q, (0, -1, 0))), both=True)
    for x in (-half, half):
        w = np.stack([np.stack([np.full(13, x), np.minimum(y, top), zs], 1), np.stack([np.full(13, x), np.maximum(y, top), zs], 1)])
        block(at.m, place(sheet(w, (1, 0, 0))), both=True)


def lining(r, hx, hz, foot, top, openings=(), roof=None, color=K.plaster, thick=0.2, frame=K.timber, beams=True, skirting=K.plank, kind="plaster", rng=None):
    """the walls from within. openings: (side, "win" | "door", x, y above the floor, w, h), the same numbers as for walls().
    roof: height of the roof at any z, so the end walls grow up to meet it"""
    rng = rng or r.m.rng
    over = {"right": lambda x: roof(-x), "left": lambda x: roof(x)} if roof else {}
    for name, (s, half) in sides(r, hx, hz).items():
        mine = [o[1:] for o in openings if o[0] == name]
        s = s.sub((0, 0, -thick))
        half -= thick
        holes = [(x - w / 2, foot + y, x + w / 2, foot + y + h) for _, x, y, w, h in mine]
        s.add(panel((-half, half), (foot, top), holes, bare=range(len(holes)), step=0.6).invert(), kind, color)
        if name in over:
            s.add(gable((-half, half), top, lambda x, n=name: over[n](x) - 0.1).invert(), kind, color)
        for (what, x, y, w, h), (x0, y0, x1, y1) in zip(mine, holes):
            d = thick - (0.06 if what == "win" else 0.1)
            for a, b, n in (((x0, y0), (x1, y0), (0, 1, 0)), ((x0, y1), (x1, y1), (0, -1, 0)), ((x0, y0), (x0, y1), (1, 0, 0)), ((x1, y0), (x1, y1), (-1, 0, 0))):
                q = V(n[0], n[1], 0) * 0.004                                    # in front of the outer wall's own, or the two would flicker
                s.add(sheet([[V(*a, 0) + q, V(*b, 0) + q], [V(*a, d) + q, V(*b, d) + q]], n), kind, np.asarray(color) * 0.95 if not callable(color) else color)
            for k in (0, 1):
                s.add(box(0.08, h + 0.12, 0.05, 0.01).move((x0 - 0.02, x1 + 0.02)[k], y0 + h / 2, -0.012), "wood", tone(rng, frame))
            s.add(box(w + 0.2, 0.08, 0.05, 0.01).move(x, y1 + 0.03, -0.012), "wood", tone(rng, frame))
            if what == "win":
                s.add(box(w + 0.26, 0.05, 0.16, 0.012).move(x, y0 - 0.02, -0.05), "wood", tone(rng, frame))
        if beams:
            clear = lambda x: all(not (a - 0.12 < x < c + 0.12) for a, _, c, _ in holes)
            n = max(1, round(2 * half / 1.7))
            for x in [-half + 0.04, half - 0.04] + [x for x in (-half + 2 * half * i / n for i in range(1, n)) if clear(x)]:
                s.add(box(0.12, top - foot, 0.09, 0.012).shift_uv(rng.uniform(0, 5), 0).move(x, (top + foot) / 2, -0.02), "wood", tone(rng, frame, 0.15))
            s.add(box(2 * half, 0.15, 0.1, 0.012).move(0, top - 0.08, -0.02), "wood", tone(rng, frame))
        if skirting is not None:
            x0 = -half
            for x, w in sorted([(o[1], o[3]) for o in mine if o[0] == "door"]) + [(half + 0.5, 1.0)]:
                l = x - w / 2 - x0
                if l > 0.05:
                    s.add(box(l, 0.12, 0.03).move(x0 + l / 2, foot + 0.06, -0.015), "wood", tone(rng, skirting))
                x0 = x + w / 2


def way_in(s, x, w, h, rng, y=0.0, color=K.timber, thick=0.2, sill=True):
    """the frame round a doorway, through the whole wall; the wall itself is a hole of that size, given to walls() as ("way", x, w, h, {})"""
    for k in (-1, 1):
        s.add(box(0.1, h + 0.08, thick + 0.08, 0.012).move(x + k * (w / 2 + 0.03), y + h / 2, -thick / 2), "wood", tone(rng, color))
    s.add(box(w + 0.3, 0.12, thick + 0.09, 0.012).move(x, y + h + 0.05, -thick / 2), "wood", tone(rng, color))
    if sill:
        s.add(box(w + 0.1, 0.04, thick + 0.12, 0.01).move(x, y + 0.0, -thick / 2), "wood", color)


# ---------------------------------------------------------------- doors


def planks(l, w, h, rng, color=K.weathered, side=1, thick=0.045, iron=K.iron, arch=None):
    """a plank door, seen from both sides, from the hinge at x = 0 towards +x (side=-1: towards -x). arch: height of its shoulders if the top is round"""
    n = max(3, round(w / 0.17))
    for i in range(n):
        x = (i + 0.5) * w / n
        hh = h if arch is None else arch + np.sqrt(max(0.0, (w / 2) ** 2 - (abs(x - w / 2) + w / n * 0.4) ** 2)) * (h - arch) / (w / 2)
        l.add(box(w / n - 0.006, hh, thick, 0.005).shift_uv(rng.uniform(0, 5), i * 0.31).move(side * x, hh / 2, 0), "wood", tone(rng, color, 0.16))
    top = h if arch is None else arch
    l.add(box(w - 0.04, top - 0.02, 0.012, grain=0).move(side * w / 2, top / 2, 0), "wood", np.asarray(color) * 0.4)      # no daylight between them
    for z in (-1, 1):
        for k in (0.18, 0.78 if arch is None else arch / h * 0.92):
            l.add(box(w - 0.06, 0.09, 0.025, 0.006).move(side * w / 2, h * k, z * (thick / 2 + 0.012)), "wood" if z < 0 else "metal", np.asarray(color) * 0.75 if z < 0 else iron, wear=0.8)
        ring = [V(side * w * 0.86 + np.cos(a) * 0.045, h * 0.48 + np.sin(a) * 0.045, z * (thick / 2 + 0.03)) for a in np.linspace(0, 2 * PI, 11)[:-1]]
        l.add(tube(ring, 0.009, 5, closed=True), "metal", iron, wear=0.7)


def screen(l, w, h, rng, side=1, wood=K.weathered, frame=K.timber, paper=K.paper, foot=0.3):
    """a sliding or folding screen of paper over bars, from x = 0 towards +x"""
    x = side * w / 2
    l.add(sheet([[(x - w / 2, h * foot, 0), (x + w / 2, h * foot, 0)], [(x - w / 2, h, 0), (x + w / 2, h, 0)]], (0, 0, 1)), "paper", paper, glow=0.17, phase=rng.uniform())
    l.add(box(w, h * foot, 0.022, grain=0).move(x, h * foot / 2, 0), "wood", tone(rng, wood))
    for a in (-1, 1):
        l.add(box(0.045, h, 0.036).move(x + a * (w / 2 - 0.022), h / 2, 0), "wood", frame)
    for b in (foot, 0.98):
        l.add(box(w, 0.05, 0.036).move(x, h * b, 0), "wood", frame)
    n = max(2, round(h * (1 - foot) / 0.26))
    for i in range(1, n):
        l.add(box(w, 0.016, 0.028).move(x, h * (foot + (1 - foot) * i / n), 0), "wood", frame)
    n = max(2, round(w / 0.24))
    for i in range(1, n):
        l.add(box(0.016, h * (1 - foot), 0.028).move(x - w / 2 + w * i / n, h * (1 + foot) / 2, 0), "wood", frame)


# ---------------------------------------------------------------- floors


def boards(r, x0, x1, z0, z1, y, rng, color=K.plank, w=0.2, along="x", kind="wood"):
    """floor boards from corner to corner, y their upper side"""
    a0, a1, b0, b1 = (x0, x1, z0, z1) if along == "x" else (z0, z1, x0, x1)
    n = max(1, round((b1 - b0) / w))
    for i in range(n):
        cut = a0 + (a1 - a0) * rng.uniform(0.25, 0.75)
        for u, v in ((a0, cut), (cut, a1)):
            p = box(v - u - 0.004, 0.03, (b1 - b0) / n - 0.006, skip="-y").shift_uv(rng.uniform(0, 5), i * 0.37).move((u + v) / 2, y - 0.015 + rng.uniform(-0.002, 0.002), b0 + (i + 0.5) * (b1 - b0) / n)
            r.add(p if along == "x" else p.rot_y(-PI / 2).scale(1, 1, 1), kind, tone(rng, color, 0.16))


def disc_boards(r, radius, y, rng, color=K.plank, w=0.24, holes=()):
    """the same in a round room"""
    n = round(2 * radius / w)
    for i in range(n):
        x = -radius + (i + 0.5) * 2 * radius / n
        half = np.sqrt(max(radius**2 - x * x, 0.01))
        cut = rng.uniform(-0.5, 0.5) * half
        for u, v in ((-half, cut), (cut, half)):
            r.add(box(v - u - 0.004, 0.03, 2 * radius / n - 0.006, skip="-y").shift_uv(rng.uniform(0, 5), i * 0.37).move((u + v) / 2, y - 0.015 + rng.uniform(-0.002, 0.002), x), "wood", tone(rng, color, 0.16))


# ---------------------------------------------------------------- stairs and rails


def flight(at, start, rise, run, w, rng, color=K.plank, solid=True):
    """wooden stairs going up towards -z from `start` (the foot of the flight, middle), with stringers"""
    n = max(3, round(rise / 0.21))
    f = at.sub(start)
    for i in range(n):
        f.add(box(w, 0.045, run / n + 0.04, 0.008).shift_uv(rng.uniform(0, 5), i * 0.3).move(0, rise * (i + 1) / n - 0.022, -run * (i + 0.5) / n), "wood", tone(rng, color, 0.15))
    for k in (-1, 1):
        f.add(beam([(k * (w / 2 + 0.03), -0.05, 0.05), (k * (w / 2 + 0.03), rise - 0.05, -run - 0.02)], 0.06, 0.24), "wood", tone(rng, color * 0.8))
    if solid:
        a = np.arctan2(rise, run)
        l = np.hypot(rise, run)
        f.solid((0, rise / 2 - 0.05 * np.cos(a), -run / 2 - 0.05 * np.sin(a)), (w, 0.1, l), 0.0, a)


def rail(at, path, rng, h=0.9, color=K.timber, solid=True, gap=0.5):
    """a railing along a line of points on the floor"""
    P = np.asarray(path, float)
    at.add(beam(P + V(0, h, 0), 0.07, 0.055), "wood", tone(rng, color))
    at.add(beam(P + V(0, h * 0.5, 0), 0.04, 0.04), "wood", tone(rng, color))
    for a, b in zip(P[:-1], P[1:]):
        l = np.linalg.norm(b - a)
        for t in np.arange(0, 1, 1 / max(1, round(l / gap))):
            q = a + (b - a) * t
            at.add(box(0.05, h, 0.05).move(q[0], q[1] + h / 2, q[2]), "wood", tone(rng, color))
        if solid:
            c, d = (a + b) / 2, b - a
            at.solid(c + V(0, h / 2, 0), (0.08, h, l), np.arctan2(d[0], d[2]))
    q = P[-1]
    at.add(box(0.05, h, 0.05).move(q[0], q[1] + h / 2, q[2]), "wood", tone(rng, color))
