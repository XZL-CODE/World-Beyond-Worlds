"""砚龟 as World 4 sees it: the inkstone tortoise of World 5 (inkcloud_props.py), walking along the painter's desk outside the snow globe.
The same body, taken apart at the joints: worlds/clockmoon/passer.gd puts it together and makes it walk.

    python3 tools/bake/tortoise_walking.py [name ...]      then: tools/dev.sh pack name ..."""
import sys

import numpy as np

from kit import V, Model, box, hexcol, tube
from common_props import cloud, ease, surface
from isles_buildings import At
from inkcloud_props import OCHRE, PI, SOOT, bone, egg, grain_uv, limb, smin, stroke, tortoise, tortoise_head

SKIN = hexcol(0x6E6F66)
LEG = (0.34, 0.33, 0.12)                      # shoulder to elbow, elbow to ankle, ankle to the ground


def _part(name, fn, lo, hi, dark):
    m = Model(name)
    at = At(m, yaw=PI)
    at.add(grain_uv(surface(fn, lo, hi, 0.032)), "inkbrush", lambda q: SKIN * (dark[0] + (dark[1] - dark[0]) * ease(lo[1], hi[1], q[:, 1]) + 0.12 * cloud(q, 4.0, 3))[:, None], wear=0.25)
    return m.save(rays=32, far=0.3, floor=None)


def tortoise_walking():
    """the body without its legs"""
    return tortoise(True)


def tortoise_walking_neck():
    return tortoise_head("neck")


def tortoise_walking_skull():
    return tortoise_head("skull")


def tortoise_walking_arm():
    """the upper half of a leg. Hangs from its origin"""
    return _part("tortoise_walking_arm", lambda P: limb(P, [(0, 0, 0), (0, -LEG[0], 0)], [0.235, 0.185]) + 0.008 * cloud(P, 4, 6), (-0.3, -0.6, -0.3), (0.3, 0.3, 0.3), (0.80, 1.05))


def tortoise_walking_shin():
    """the lower half, in folds of old skin"""
    def fn(P):
        d = limb(P, [(0, 0, 0), (0, -LEG[1], 0)], [0.185, 0.165])
        return d + 0.013 * np.sin(P[:, 1] * 58 + 2.0 * P[:, 2]) * ease(-0.36, -0.28, P[:, 1]) * ease(0.02, -0.08, P[:, 1])
    return _part("tortoise_walking_shin", fn, (-0.24, -0.54, -0.24), (0.24, 0.24, 0.24), (0.62, 0.90))


def tortoise_walking_foot():
    """a round foot with three toes. Origin in the ankle"""
    def fn(P):
        d = limb(P, [(0, 0, 0), (0, -0.05, 0.02)], [0.168, 0.190])
        for i in (-1, 0, 1):
            d = smin(d, egg(P, (i * 0.115, -0.075, 0.185 - 0.02 * abs(i)), (0.060, 0.055, 0.085)), 0.025)
        return np.maximum(d, -P[:, 1] - LEG[2])
    return _part("tortoise_walking_foot", fn, (-0.28, -0.16, -0.24), (0.28, 0.2, 0.32), (0.58, 0.80))


def tortoise_walking_rod():
    """a bent brush handle, tied to the shell beside the neck, so long that a lantern hangs from its end before his nose. Origin on the rim of the stone"""
    m = Model("tortoise_walking_rod")
    at = At(m, yaw=PI)
    P = [(0, 0.02, -0.30), (0, 0.05, 0.0), (-0.05, 0.10, 0.45), (-0.16, 0.15, 0.90), (-0.30, 0.14, 1.25), (-0.36, 0.08, 1.42)]
    stroke(at, P, 0.034, lambda t: 1.12 - 0.5 * t, OCHRE * 0.9, 0.2, seg=8)
    for z in (-0.2, -0.05):
        at.add(tube([(np.cos(a) * 0.055, 0.03 + z * 0.1 + np.sin(a) * 0.055, z + 0.012 * np.sin(2 * a)) for a in np.linspace(0, 2 * PI, 13)[:-1]], 0.016, 6, closed=True), "inkbrush", SOOT, wear=0.3)
    m.mark("end", (0.36, 0.08, -1.42))
    return m.save(rays=24, far=0.3, floor=None)


ALL = {f.__name__: f for f in (tortoise_walking, tortoise_walking_neck, tortoise_walking_skull, tortoise_walking_arm, tortoise_walking_shin, tortoise_walking_foot, tortoise_walking_rod)}
if __name__ == "__main__":
    for k in sys.argv[1:] or ALL:
        ALL[k]()
