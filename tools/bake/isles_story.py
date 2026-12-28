"""Things the story of World 1 hands to people: the traveller's own lantern, Old Zhou's oar."""
import numpy as np

from kit import *


def hand_lantern():
    """the lantern found on the jetty: a small six-sided paper light in dark bamboo, 0.34 m tall. The last world is inside it."""
    m = Model("hand_lantern")
    paper, dark = hexcol(0xF2E3C0), C.dark_wood
    for k in range(6):
        a = k * np.pi / 3
        m.add(rod((np.cos(a) * 0.084, 0.024, np.sin(a) * 0.084), (np.cos(a) * 0.084, 0.246, np.sin(a) * 0.084), 0.0065, 6), "wood", dark)
    six = lambda r, h, top=None: cylinder(r, h, 6, top)
    m.add(six(0.094, 0.022).move(y=0.004), "wood", dark, wear=0.4)
    m.add(six(0.100, 0.016).move(y=0.240), "wood", dark, wear=0.4)
    m.add(six(0.106, 0.045, 0.030).move(y=0.255), "wood", dark * 0.8, wear=0.3)
    m.add(six(0.072, 0.212).move(y=0.027), "paper", paper, glow=1.0)
    m.add(tube([(np.cos(a) * 0.05, 0.345 + np.sin(a) * 0.05, 0) for a in np.linspace(-0.5 * np.pi, 1.5 * np.pi, 15)], 0.0055, 6), "metal", C.iron)
    m.lamp("lamp", (0, 0.14, 0), energy=0.7, reach=4.0)
    m.save()


def oar():
    m = Model("oar")
    m.add(tube([(0, 0.02, -1.35), (0.01, 0.035, -0.4), (0, 0.03, 0.55), (0.0, 0.02, 0.8)], 0.024, 8), "wood", C.driftwood, wear=0.6)
    m.add(box(0.17, 0.022, 0.72, 0.008).move(0, 0.02, 1.12), "wood", C.driftwood * 1.05, wear=0.8)
    m.add(tube([(0.0, 0.035, -0.62), (0.0, 0.035, -0.46)], 0.033, 8), "rope", C.cord, wear=0.4)
    m.add(box(0.15, 0.03, 0.035, 0.008).move(0, 0.02, -1.36), "wood", C.oak, wear=0.7)
    m.save()


if __name__ == "__main__":
    hand_lantern()
    oar()
