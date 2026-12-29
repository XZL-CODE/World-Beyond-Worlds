"""Every sound but the beds of ambience (sound_air.py) and the music (music.py): steps, tools, silence, rewards, bells, animals.

  python3 tools/bake/sound.py            all of them into sound/
  python3 tools/bake/sound.py step gull  those whose names begin so

Tuned things use only D, G and A, which belong to the scale of every world."""
import sys
from multiprocessing import Pool

import sound_kit as kit
from sound_kit import *

ALL = {}
D3, G3, A3, D4, G4, A4, D5, G5, A5, D6, G6, A6 = 50, 55, 57, 62, 67, 69, 74, 79, 81, 86, 91, 93


def sound(name, lufs, count=1, loop=False, quality=3.0):
    """lufs is its loudest 0.4 s, or the whole of a loop"""
    def keep(make):
        ALL[name] = (make, lufs, count, loop, quality)
        return make
    return keep


def crumbs(d, count, lo, hi, when, long=(0.004, 0.02), width=0.35):
    """grains of sand, gravel, snow: when(u) turns 0..1 into a time"""
    at = np.array([when(u) for u in rand(0, 1, count)])
    return grains(d, count, lambda i: (tick(rand(*long), lo * (hi / lo) ** rand(), width), rand(0.1, 1) ** 2.5, 0), when=at)


def thud(f, t60, vel=1.0):
    return ring(t60 * 1.3, f, (1, 1.7, 2.4), (1, 0.35, 0.15), (t60, t60 * 0.6, t60 * 0.4), 0, 0.004, lambda t: 3 * np.exp(-t / 0.02)) * vel


# ---------------------------------------------------------------- steps: a heel, a roll, a toe

def tread(d, heel, toe, gap):
    return mix(d, (0.0, heel, 1.0), (gap, toe, rand(0.45, 0.7)))


@sound("step_grass", -31, 4)
def _(i):
    def blade(d, g):
        x = noise(d, lambda t, f: swell(d, 0.03, d - 0.03)[np.minimum((t * SR).astype(int), int(round(d * SR)) - 1)]
                  * (bump(f, 2600, 0.75) + 0.5 * bump(f, 700, 0.6)))
        return x * g + crumbs(d, 26, 1800, 6500, lambda u: u * d * 0.7) * 1.2
    x = tread(0.34, blade(0.17, 0.8), blade(0.18, 0.7), rand(0.09, 0.12))
    put(x, 0.004, thud(rand(75, 88), 0.09), 0.55)
    return x


@sound("step_path", -30, 4)
def _(i):
    x = tread(0.32, crumbs(0.16, 60, 1100, 5200, lambda u: u ** 1.6 * 0.12), crumbs(0.16, 40, 1500, 5600, lambda u: u ** 1.4 * 0.12), rand(0.08, 0.11))
    x += noise(0.32, lambda t, f: bump(f, 1500, 0.9) * np.exp(-t / 0.05)) * 0.35
    put(x, 0.0, thud(rand(92, 108), 0.10), 0.8)
    return x


@sound("step_sand", -32, 4)
def _(i):
    x = noise(0.36, lambda t, f: (np.exp(-((t - 0.05) / 0.04) ** 2) + 0.55 * np.exp(-((t - 0.17) / 0.055) ** 2))
              * (bump(f, 1900, 0.8) + 0.35 * bump(f, 480, 0.6)))
    x += crumbs(0.36, 90, 2000, 6000, lambda u: 0.02 + u * 0.24, (0.002, 0.006)) * 0.4
    put(x, 0.02, thud(rand(66, 76), 0.08), 0.5)
    return x


@sound("step_rock", -30, 4)
def _(i):
    def sole(v):
        x = ring(0.12, rand(330, 420), (1, 1.83, 2.71, 4.1), (1, 0.7, 0.5, 0.25), (0.045, 0.035, 0.025, 0.015)) * 0.5 * v
        put(x, 0, tick(0.018, 2100, 0.9), 0.8 * v)
        return x
    x = tread(0.30, sole(1), sole(0.8), rand(0.085, 0.11))
    x += noise(0.30, lambda t, f: bump(f, 2700, 0.6) * np.exp(-((t - 0.07) / 0.035) ** 2)) * 0.22
    put(x, 0, thud(rand(115, 135), 0.07), 0.7)
    return x


@sound("step_wood", -29, 4)
def _(i):
    f = rand(118, 148)
    x = ring(0.42, f, (1, 1.62, 2.45, 3.9, 5.6), (1, 0.75, 0.45, 0.22, 0.1), (0.20, 0.15, 0.10, 0.06, 0.04), 2.0, 0.002)
    put(x, 0, tick(0.016, 1300, 0.9), 0.5)
    put(x, rand(0.10, 0.12), ring(0.25, f * 1.22, (1, 1.7, 2.6), (1, 0.6, 0.3), (0.13, 0.09, 0.06), 2.0, 0.002), 0.38)
    if i % 2:
        put(x, 0.14, creak(0.16, 190, 260), 0.05)
    return x


@sound("step_snow", -31, 4)
def _(i):
    x = crumbs(0.42, 240, 700, 3400, lambda u: 0.02 + 0.24 * u ** 1.3, (0.004, 0.012), 0.5)
    x += noise(0.42, lambda t, f: bump(f, 1250 + 900 * t / 0.4, 0.5) * np.exp(-((t - 0.10) / 0.07) ** 2)) * 0.6
    put(x, 0.0, thud(rand(60, 70), 0.10), 0.5)
    return x


@sound("step_water", -29, 4)
def _(i):
    return plunge(0.55, 0.28, 16, 500, 1900)


def plunge(d, size, drops, lo, hi):
    """water thrown aside, then the bubbles it leaves"""
    x = noise(d, lambda t, f: (1 - np.exp(-t / 0.008)) * np.exp(-t / (0.10 + size * 0.4)) * (bump(f, 1500 - 700 * t / d, 0.9) + 0.4 * bump(f, 4200, 0.6)))
    drip = grains(d, drops, lambda k: (bubble(lo * (hi / lo) ** rand(), rand(0.03, 0.09)), rand(0.1, 0.6), 0),
                  when=0.02 + rand(0, 1, drops) ** 1.6 * d * 0.6)
    return x * 0.9 + drip * 0.55


def creak(d, a, b):
    """wood holding and letting go: a stick-slip pulse train through a plank"""
    n = int(round(d * SR))
    rate = np.interp(np.linspace(0, 1, n), [0, 0.4, 1], [a * 0.12, b * 0.2, a * 0.10]) * (1 + 0.5 * (drift(d, 20) - 0.5))
    saw = np.cumsum(rate) / SR
    pulses = np.diff(np.floor(saw), prepend=0) * rand(0.5, 1, n)
    body = ring(0.09, a * 2.2, (1, 1.55, 2.3, 3.2, 4.4), (0.8, 1, 0.7, 0.4, 0.2), (0.06, 0.05, 0.04, 0.03, 0.02))
    return ends(signal.fftconvolve(pulses, body)[:n] * swell(d, d * 0.3, d * 0.5), 0.004, 0.02)


# ---------------------------------------------------------------- the traveller

def whoosh(d, points, wide=0.6, shape=None):
    """air passing: the pitch of the hill follows points (time, hz)"""
    e = shape if shape is not None else swell(d, d * 0.35, d * 0.6)
    t0 = times(d)
    f0 = np.exp(line(d, *[(a, np.log(b)) for a, b in points]))

    def moving(t, f):
        t = np.clip(t, 0, d)
        c = np.interp(t, t0, f0)
        return np.interp(t, t0, e) * (np.exp(-0.5 * (np.log2(np.maximum(f, 1) / c) / wide) ** 2) + 0.18 * bump(f, 400, 0.8))
    return noise(d, moving)


def cloth(d, flaps, lo=500, hi=2400):
    x = np.zeros(int(round(d * SR)))
    for at, g in flaps:
        put(x, at, whoosh(0.11, ((0, lo), (0.04, hi), (0.11, lo)), 0.7, swell(0.11, 0.012, 0.09)), g)
    return x


@sound("jump", -30, 2)
def _(i):
    x = whoosh(0.32, ((0, 500), (0.12, 1300), (0.32, 700)))
    x += cloth(0.32, ((0.01, 0.7), (0.09, 0.3))) + mix(0.32, (0, thud(90, 0.08), 0.5))
    return x


@sound("land", -27, 2)
def _(i):
    x = mix(0.42, (0, thud(rand(62, 70), 0.16), 1.0), (0.012, crumbs(0.2, 50, 900, 4000, lambda u: u ** 1.7 * 0.14), 0.7))
    return x + cloth(0.42, ((0.03, 0.55), (0.12, 0.25)))


@sound("leap", -25)
def _(i):
    x = whoosh(0.7, ((0, 600), (0.2, 2300), (0.7, 1100)), 0.5) * 0.8
    for k, (m, at) in enumerate(((D5, 0.0), (A5, 0.05), (D6, 0.10))):
        x = mix(1.3, (0, x, 1), (at, struck("glass", m, 1.1, 0.4), 0.16))
    return mono(reverb(x, "room", 0.18))


@sound("dash", -23)
def _(i):
    x = whoosh(0.75, ((0, 420), (0.10, 2600), (0.35, 1200), (0.75, 420)), 0.55, swell(0.75, 0.05, 0.68, 1.2))
    x += cloth(0.75, ((0.02, 0.9), (0.10, 0.6), (0.18, 0.4), (0.27, 0.25)))
    x = mix(0.75, (0, x, 1), (0, thud(70, 0.2), 0.5))
    return mono(reverb(x, "room", 0.15))


@sound("umbrella_open", -26)
def _(i):
    x = mix(0.8, (0, creak(0.09, 420, 700), 0.12), (0.07, cloth(0.3, ((0, 1.0), (0.05, 0.6), (0.13, 0.25)), 350, 1900), 1.3),
            (0.085, thud(105, 0.14), 0.8), (0.09, ring(0.12, 820, (1, 1.9, 2.8), (1, 0.5, 0.3), (0.05, 0.04, 0.03)), 0.18),
            (0.12, whoosh(0.6, ((0, 1400), (0.6, 500)), 0.6, swell(0.6, 0.05, 0.5)), 0.5))
    return x


@sound("umbrella_close", -29)
def _(i):
    return mix(0.5, (0, whoosh(0.26, ((0, 700), (0.2, 1600), (0.26, 900)), 0.6), 0.8), (0.18, cloth(0.2, ((0, 0.7),), 400, 1500), 1.0),
               (0.21, ring(0.10, 610, (1, 1.8, 2.9), (1, 0.6, 0.3), (0.05, 0.035, 0.02)), 0.3), (0.21, thud(120, 0.08), 0.4))


@sound("glide", -29, loop=True)
def _(i):
    d = whole(10)
    a, b = drift(d, 0.7, True), drift(d, 1.3, True)
    n = len(a)

    def air(t, f):
        k = (t * SR).astype(int) % n
        return (0.45 + 0.55 * a[k]) * (bump(f, 420 + 500 * b[k], 0.55) + 0.35 * bump(f, 1700 + 900 * a[k], 0.35)) + 0.10 * bump(f, 180, 0.7)
    x = noise(d, air, True)
    flutter = noise(d, lambda t, f: bump(f, 900, 0.6), True) * (0.5 + 0.5 * np.sin(TAU * round(7.4 * d) / d * times(d))) ** 3
    return x + flutter * 0.22 * a


@sound("swim", -27, 3)
def _(i):
    x = noise(0.9, lambda t, f: np.exp(-((t - 0.25) / 0.16) ** 2) * (bump(f, 750 + 500 * t, 0.7) + 0.3 * bump(f, 2600, 0.6)))
    drip = grains(0.9, 26, lambda k: (bubble(rand(350, 1300), rand(0.04, 0.11)), rand(0.1, 0.5) ** 1.5, 0), when=0.15 + rand(0, 0.55, 26))
    return x + drip


@sound("splash", -20)
def _(i):
    x = plunge(1.7, 1.0, 70, 260, 1700)
    x = mix(1.7, (0, x, 1), (0, thud(58, 0.3), 1.1), (0.09, plunge(1.2, 0.7, 40, 400, 2200), 0.5))
    return mono(reverb(x, "air", 0.25))


def pulse(d, base, power):
    """a warm ring of light: a soft drum, a breath going out, a chord of glass"""
    x = mix(d, (0, skin(base, 0.9, 0.7, 0.8, 4.0, 0.5, 0.1), 0.9),
            (0, whoosh(d * 0.6, ((0, 260), (0.12, 1500), (d * 0.6, 500)), 0.7, swell(d * 0.6, 0.04, d * 0.55, 1.4)), 0.7 * power))
    for k, m in enumerate((D4, A4, D5) if power < 1 else (D3, A3, D4, A4, D5, A5)):
        put(x, 0.012 * k, struck("glass", m, d - 0.1, 0.4), 0.20 / (1 + 0.15 * k))
    return mono(reverb(x, "room" if power < 1 else "hall", 0.22, tail=False))


@sound("pulse", -21)
def _(i):
    return pulse(1.1, 74, 0.8)


@sound("pulse_big", -17)
def _(i):
    return pulse(2.4, 49, 1.3)


@sound("charge", -27)
def _(i):
    d = 0.95
    x = whoosh(d, ((0, 300), (0.8, 1500), (d, 1700)), 0.4, swell(d, 0.85, 0.08, 1.5)) * 0.7
    t = times(d)
    for m, g in ((D4, 1), (A4, 0.6), (D5, 0.4)):
        f = hz(m) * 2 ** (-(1 - t / d) * 2 / 12)
        x += np.sin(TAU * np.cumsum(f) / SR) * swell(d, 0.85, 0.08, 2) * g * 0.16 * (1 + 0.3 * np.sin(TAU * (5 + 7 * t) * t))
    return ends(x, 0.01, 0.05)


@sound("hurt", -22)
def _(i):
    x = mix(0.9, (0, skin(68, 0.5, 0.35, 0.8, 5, 0.6, 0.5), 1.0), (0, whoosh(0.5, ((0, 1500), (0.5, 260)), 0.6, swell(0.5, 0.01, 0.48)), 0.8),
            (0.01, pluck("oud", 45, 0.85, 0.7, lambda t: -3 * smooth(t / 0.4)), 0.35))
    return mono(reverb(x, "room", 0.2))


@sound("faint", -22)
def _(i):
    d = 3.2
    x = whoosh(d, ((0, 1600), (1.2, 420), (d, 160)), 0.6, swell(d, 0.08, 3.0, 1.6)) * 0.6
    for k, m in enumerate((D5, A4, G4, D4)):                 # the motif, turned inward
        put(x, 0.28 * k + 0.05, struck("celesta", m, 2.4, 0.4), 0.30 - 0.04 * k)
    return reverb(low(x, 2600), "hall", 0.4)


@sound("wake", -25)
def _(i):
    d = 3.0
    x = whoosh(d, ((0, 300), (1.6, 1300), (d, 700)), 0.6, swell(d, 1.5, 1.4, 1.6)) * 0.35
    for k, m in enumerate((D4, A4, G4, D5)):
        put(x, 0.5 + 0.30 * k, struck("celesta", m, 2.2, 0.35), 0.24 + 0.02 * k)
    return reverb(x, "hall", 0.4)


@sound("gale", -20)
def _(i):
    d = 2.6
    x = whoosh(d, ((0, 260), (0.7, 1700), (1.5, 900), (d, 500)), 0.55, swell(d, 0.6, 1.9, 1.3))
    x += whoosh(d, ((0, 130), (0.8, 500), (d, 240)), 0.6, swell(d, 0.5, 2.0, 1.2)) * 1.1
    for k, m in enumerate((D5, A5, D6)):
        put(x, 0.5 + 0.09 * k, struck("glass", m, 1.8, 0.3), 0.07)
    return mono(reverb(x, "hall", 0.2, tail=False))


@sound("fly", -20)
def _(i):
    d = 2.8
    x = whoosh(d, ((0, 400), (0.5, 2400), (d, 900)), 0.5, swell(d, 0.4, 2.3, 1.3)) * 0.7
    for k, m in enumerate((D4, A4, G4, D5, A5, G5, D6)):
        put(x, 0.05 + 0.065 * k, struck("glass", m, 2.4, 0.5), 0.17)
    return mono(reverb(x, "hall", 0.3, tail=False))


# ---------------------------------------------------------------- things

def flame(d, up, down):
    """fire catching: a soft roar and a few snaps"""
    x = whoosh(d, ((0, 240), (up, 900), (d, 380)), 0.7, swell(d, up, down, 1.4))
    x *= 0.75 + 0.5 * drift(d, 14)
    return x + crumbs(d, int(14 * d), 1200, 4200, lambda u: up * 0.6 + u * d * 0.7, (0.002, 0.007), 0.6) * 0.5


@sound("lamp_kindle", -21)
def _(i):
    x = mix(3.2, (0, flame(1.4, 0.12, 1.2), 0.38), (0, tick(0.03, 2600, 0.8), 0.3))
    for k, m in enumerate((D4, A4, G4, D5)):
        put(x, 0.12 + 0.17 * k, struck("chime", m, 2.4, 0.5), 0.30)
        put(x, 0.12 + 0.17 * k, pluck("koto", m, 2.0, 0.5), 0.30)
    return reverb(x, "hall", 0.35)


@sound("beacon_open", -21)
def _(i):
    d = 2.8
    x = mix(d, (0, creak(1.1, 90, 130), 0.5), (0.1, grind(1.3, 240), 0.8), (1.35, skin(58, 1.2, 0.8, 0.9, 3, 0.7, 0.5), 1.0),
            (1.36, ring(1.2, 196, (1, 1.51, 2.3, 3.1, 4.4), (1, 0.7, 0.5, 0.3, 0.2), (1.0, 0.8, 0.5, 0.3, 0.2), 1.0), 0.3))
    return mono(reverb(x, "hall", 0.25, tail=False))


def grind(d, f):
    """stone dragged over stone"""
    k = drift(d, 24)
    n = len(k)
    x = noise(d, lambda t, g: (0.25 + k[np.minimum((np.maximum(t, 0) * SR).astype(int), n - 1)] ** 2) * (bump(g, f, 0.7) + 0.5 * bump(g, f * 4.2, 0.7) + 0.12 * bump(g, f * 11, 0.6)))
    x += crumbs(d, int(70 * d), f * 3, f * 14, lambda u: u * d * 0.95, (0.003, 0.012), 0.5) * 0.5
    return x * swell(d, 0.12 * d, 0.2 * d, 1)


@sound("beacon_kindle", -15, quality=4.0)
def _(i):
    x = mix(6.5, (0.0, flame(3.6, 0.5, 3.0), 0.75), (0.0, skin(43, 2.4, 1.8, 1.0, 4, 0.5, 0.25), 1.6), (0.55, skin(43, 2.4, 1.8, 0.8, 4, 0.5, 0.2), 0.9))
    for k, m in enumerate((D3, A3, G3, D4)):                    # the motif outward, each note opening the next octave
        at = 0.35 + 0.42 * k
        put(x, at, struck("bell", m, 5.0, 0.6), 0.42)
        put(x, at, pluck("guqin", m, 4.0, 0.8), 0.35)
        put(x, at + 0.02, struck("chime", m + 12, 3.6, 0.5), 0.16)
        put(x, at + 0.04, struck("glass", m + 24, 3.0, 0.5), 0.07)
    out = reverb(x, "sky", 0.4)
    for m, g in ((D3, 0.5), (A3, 0.45), (D4, 0.4), (A4, 0.28), (D5, 0.2)):
        put(out, 1.2, reverb(pad("oo", m, 5.0, 1.3, 3.2, "ah"), "sky", 0.4), 0.42 * g)
    return out


@sound("vista", -20, quality=4.0)
def _(i):
    out = np.zeros((int(round(7.0 * SR)), 2))
    for m, g in ((D3, 0.6), (A3, 0.5), (D4, 0.4), (G4, 0.25), (A4, 0.25)):
        put(out, 0, pad("warm", m, 5.8, 1.6, 3.6, "strings"), 0.5 * g)
    x = np.zeros(int(round(6.0 * SR)))
    for at, m, v in ((0.7, D5, 0.5), (1.25, A5, 0.5), (1.6, G5, 0.45), (2.05, D6, 0.6)):
        put(x, at, struck("glass", m, 3.4, v), 0.17)
        put(x, at, pluck("koto", m - 12, 3.0, v), 0.34)
    put(out, 0, reverb(x, "sky", 0.45))
    return ends(out, 0.01, 0.8)


@sound("pickup", -26)
def _(i):
    x = mix(1.4, (0, struck("glass", D5, 1.2, 0.5), 0.3), (0.07, struck("glass", A5, 1.2, 0.5), 0.3), (0, pluck("koto", D4, 1.2, 0.5), 0.4),
            (0, whoosh(0.2, ((0, 900), (0.2, 2200)), 0.5), 0.25))
    return mono(reverb(x, "room", 0.25))


def spiral(inward):
    """into a keepsake: the motif shrinks up into glass; out of it: it unfolds again"""
    d = 2.6
    path = ((0, 300), (1.4, 2600), (d, 5200)) if inward else ((0, 4200), (1.0, 1200), (d, 320))
    x = whoosh(d, path, 0.4, swell(d, 1.5, 0.9, 1.4) if inward else swell(d, 0.4, 2.1, 1.4)) * 0.6
    tune = [D4, A4, G4, D5, A5, G5, D6, A6, G6] if inward else [G6, A6, D6, G5, A5, D5, G4, A4, D4]
    at = np.cumsum([0] + [0.24 * 0.86 ** k for k in range(8)]) if inward else np.cumsum([0] + [0.09 * 1.16 ** k for k in range(8)])
    for k, m in enumerate(tune):
        put(x, 0.1 + at[k], struck("music_box", m, 2.0, 0.6), 0.22)
        put(x, 0.1 + at[k], struck("glass", m, 2.0, 0.4), 0.10)
    return reverb(x, "hall", 0.45)


@sound("keepsake_in", -21)
def _(i):
    return spiral(True)


@sound("keepsake_out", -21)
def _(i):
    return spiral(False)


@sound("bounce", -23)
def _(i):
    d = 0.8
    x = ring(d, 98, (1, 2.0, 3.1), (1, 0.35, 0.12), (0.5, 0.3, 0.15), 0, 0.006, lambda t: 7 * (1 - np.exp(-t / 0.10)) - 2)
    x += whoosh(d, ((0, 350), (0.2, 1500), (d, 700)), 0.5, swell(d, 0.08, 0.7)) * 0.5
    return mix(d + 0.1, (0, x, 1), (0.05, struck("glass", D5, 0.8, 0.3), 0.08))


@sound("updraft", -27, loop=True)
def _(i):
    d = whole(10)
    a, b = drift(d, 0.6, True), drift(d, 0.9, True)
    n = len(a)

    def air(t, f):
        k = (t * SR).astype(int) % n
        rise = sum(np.sin(np.pi * u) ** 2 * bump(f, 260 * 2 ** (3.2 * u), 0.35) for u in ((t / d * 4 + j / 3) % 1 for j in range(3)))
        return (0.6 + 0.4 * a[k]) * (rise + 0.5 * bump(f, 330 + 160 * b[k], 0.7))
    x = noise(d, air, True)
    return x + grains(d, 14, lambda k: (struck("glass", (D6, A5, G6, A6)[k % 4], 1.6, 0.2), 0.02, 0), True)


@sound("boat_creak", -29, 3)
def _(i):
    x = mix(1.6, (0, creak(rand(0.7, 1.1), rand(100, 135), rand(150, 190)), 1.0), (rand(0.8, 0.95), creak(0.4, 170, 140), 0.5))
    x = mix(1.6, (0, x, 1), (rand(0.1, 0.4), plunge(1.0, 0.3, 9, 250, 700), 0.12))
    return mono(reverb(x, "air", 0.2))


@sound("boat_water", -29, loop=True)
def _(i):
    d = whole(12)
    a = drift(d, 0.9, True)
    n = len(a)
    x = noise(d, lambda t, f: (0.2 + 0.8 * a[(t * SR).astype(int) % n] ** 2) * (bump(f, 650, 0.7) + 0.3 * bump(f, 2100, 0.6) + 0.5 * bump(f, 200, 0.5)), True)
    lap = grains(d, 120, lambda k: (bubble(280 * 5 ** rand() ** 1.4, rand(0.04, 0.13)), rand(0.05, 0.5) ** 1.6, 0), True)
    return x * 0.8 + lap * 0.9


@sound("stone_turn", -22)
def _(i):
    x = mix(2.0, (0, grind(1.5, 170), 1.0), (1.45, thud(76, 0.25), 1.2), (1.455, ring(0.3, 410, (1, 1.7, 2.6), (1, 0.6, 0.4), (0.12, 0.08, 0.05)), 0.3))
    return mono(reverb(x, "room", 0.25))


@sound("lever", -24)
def _(i):
    x = mix(1.0, (0, creak(0.4, 160, 230), 0.4), (0.40, ring(0.35, 175, (1, 1.6, 2.5, 3.8), (1, 0.8, 0.5, 0.25), (0.2, 0.15, 0.1, 0.06), 1.5), 0.8),
            (0.40, tick(0.02, 1500, 0.8), 0.6), (0.47, ring(0.3, 890, (1, 1.52, 2.7), (1, 0.6, 0.3), (0.2, 0.12, 0.08)), 0.12))
    return mono(reverb(x, "room", 0.2))


@sound("sluice", -21)
def _(i):
    d = 3.2
    x = noise(d, lambda t, f: smooth((t - 0.5) / 0.5) * np.exp(-np.maximum(t - 1.2, 0) / 1.0) * (bump(f, 600, 0.9) + 0.6 * bump(f, 2100, 0.8)))
    drip = grains(d, 110, lambda k: (bubble(rand(220, 1100), rand(0.04, 0.12)), rand(0.1, 0.5) ** 1.4, 0), when=0.6 + rand(0, 1, 110) ** 1.3 * 2.2)
    return ends(mix(d, (0, x, 0.9), (0, drip, 0.8), (0, creak(0.5, 120, 170), 0.7), (0.5, thud(72, 0.25), 1.0)), 0.002, 0.4)


@sound("gears", -28, loop=True)
def _(i):
    d = whole(8)
    out = np.zeros(loop_length(d))
    for beats, make, g in ((16, lambda k: ring(0.25, 310 + 35 * (k % 2), (1, 1.72, 2.6, 4.3), (1, 0.7, 0.4, 0.2), (0.12, 0.09, 0.06, 0.03)), 0.5),
                           (32, lambda k: tick(0.012, 2300 + 300 * (k % 2), 0.4), 0.35),
                           (4, lambda k: ring(1.4, 104, (1, 1.51, 2.4, 3.4), (1, 0.6, 0.4, 0.2), (1.1, 0.7, 0.4, 0.2), 0.8, 0.004), 0.9)):
        for k in range(beats):
            put(out, k * d / beats + 0.05, make(k), g * rand(0.8, 1.1), True)
    a = drift(d, 1.0, True)
    n = len(a)
    out += noise(d, lambda t, f: (0.4 + 0.6 * a[(t * SR).astype(int) % n]) * (bump(f, 210, 0.5) + 0.2 * bump(f, 900, 0.5)), True) * 0.35
    return out


@sound("door", -25)
def _(i):
    x = mix(1.5, (0, tick(0.02, 900, 0.7), 0.5), (0.05, creak(0.85, 170, 250), 0.6), (1.0, thud(95, 0.2), 1.0),
            (1.0, ring(0.3, 230, (1, 1.6, 2.4), (1, 0.6, 0.3), (0.14, 0.1, 0.06), 1.5), 0.5))
    return mono(reverb(x, "room", 0.2))


@sound("ice_crack", -20)
def _(i):
    d = 1.8
    x = crumbs(d, 90, 900, 5200, lambda u: 0.02 + 0.8 * u ** 2.4, (0.002, 0.010), 0.6) * 1.0
    for at, f in ((0, 520), (0.09, 780), (0.23, 610)):         # ice sings downward: high pitches arrive first
        t = times(0.5)
        chirp = np.sin(TAU * np.cumsum(f * (1 + 2.2 * np.exp(-t / 0.035))) / SR) * 10 ** (-3 * t / 0.4) * np.clip(t / 0.001, 0, 1)
        put(x, at, chirp, 0.35)
    put(x, 0, thud(70, 0.22), 0.9)
    for k in range(7):
        put(x, 0.3 + 0.09 * k + rand(0, 0.06), struck("glass", rand(86, 100), 0.7, 0.4), 0.05)
    return mono(reverb(x, "hall", 0.25))


@sound("ring_all", -17, quality=4.0)
def _(i):
    x = np.zeros(int(round(6.5 * SR)))
    for k, m in enumerate((D3, A3, D4, G4, A4, D5, G5, A5, D6)):
        put(x, 0.03 * k + rand(0, 0.02), struck("bell" if k < 3 else "chime", m, 6.0, 0.6), 0.35 / (1 + 0.12 * k))
    return reverb(x, "sky", 0.45)


# ---------------------------------------------------------------- silence

@sound("hush", -26, loop=True, quality=7.0)
def _(i):
    """not a noise but its absence: a held breath, a low fifth out of true, whispers without words"""
    d = whole(16)
    t = times(d)
    n = len(t)
    x = np.zeros(n)
    for f, g in ((69.0, 0.5), (103.9, 0.40), (138.6, 0.24), (166.0, 0.15), (208.0, 0.09)):
        f = round(f * d) / d
        x += np.sin(TAU * f * t + 2.0 * np.sin(TAU * t / d * round(rand(1, 4)))) * g * (0.12 + 0.88 * drift(d, 0.3, True) ** 1.3)
    a, b = drift(d, 1.1, True), drift(d, 2.6, True)
    m = len(a)
    k = lambda t: (t * SR).astype(int) % m
    x = x * 0.35 + noise(d, lambda t, f: a[k(t)] ** 2 * (bump(f, 480 + 350 * b[k(t)], 0.25) + 0.5 * bump(f, 1500 + 700 * a[k(t)], 0.18)), True) * 0.30
    return x + noise(d, lambda t, f: bump(f, 170, 0.6), True) * 0.18


def murk(d, f, points, rough=1.2):
    """ink that has a voice"""
    c = line(d, *points)
    x = voice(d, f, ((c, 0.35, 1.0), (c * 2.3, 0.3, 0.35)), 1.0, rough, 0.9, 1.0)
    return x


@sound("shade_notice", -25, 2)
def _(i):
    d = 0.95
    x = murk(d, line(d, (0, 78 + 9 * i), (0.35, 104), (d, 84)), ((0, 260), (0.4, 720), (d, 380))) * swell(d, 0.25, 0.6)
    x += whoosh(d, ((0, 400), (0.4, 1300), (d, 600)), 0.4, swell(d, 0.35, 0.55)) * 0.35
    return mono(reverb(x, "hall", 0.25))


@sound("shade_lunge", -22)
def _(i):
    d = 0.7
    x = murk(d, line(d, (0, 92), (0.2, 150), (d, 62)), ((0, 350), (0.18, 1100), (d, 300)), 1.6) * swell(d, 0.10, 0.5)
    x += whoosh(d, ((0, 300), (0.2, 1900), (d, 500)), 0.5, swell(d, 0.16, 0.5)) * 0.7
    return mono(reverb(x, "room", 0.25))


@sound("shade_hit", -23)
def _(i):
    x = mix(0.6, (0, skin(88, 0.4, 0.28, 0.8, 5, 0.6, 0.3), 1.0), (0, plunge(0.55, 0.3, 14, 180, 700), 0.6), (0, struck("glass", A4, 0.5, 0.4), 0.10))
    return mono(reverb(x, "room", 0.2))


@sound("shade_gone", -23, 2)
def _(i):
    d = 1.5
    x = murk(0.9, line(0.9, (0, 110), (0.9, 190 + 20 * i)), ((0, 380), (0.9, 1300)), 0.8) * swell(0.9, 0.05, 0.8)
    x = mix(d, (0, x, 0.6), (0, whoosh(1.0, ((0, 500), (1.0, 2600)), 0.4, swell(1.0, 0.05, 0.9)), 0.6))
    for k, m in enumerate((D5, G5, A5) if i else (D5, A5, D6)):
        put(x, 0.16 + 0.09 * k, struck("glass", m, 1.2, 0.4), 0.16)
    return mono(reverb(x, "hall", 0.3))


@sound("hush_clear", -18, quality=4.0)
def _(i):
    """colour running back over the ground"""
    out = np.zeros((int(round(5.5 * SR)), 2))
    x = whoosh(3.0, ((0, 250), (1.6, 1900), (3.0, 900)), 0.6, swell(3.0, 0.9, 2.0, 1.4)) * 0.5
    for k, m in enumerate((D4, G4, A4, D5, G5, A5, D6, A6)):
        put(x, 0.15 + 0.13 * k, struck("chime", m, 2.6, 0.5), 0.24)
        put(x, 0.15 + 0.13 * k, pluck("koto", m, 2.0, 0.5), 0.22)
    put(out, 0, reverb(x, "sky", 0.4))
    for m, g in ((D3, 0.6), (A3, 0.5), (D4, 0.45), (A4, 0.3)):
        put(out, 0.1, pad("oo", m, 4.6, 1.1, 3.0, "ah"), 0.45 * g)
    return ends(out, 0.005, 0.8)


# ---------------------------------------------------------------- rewards

def reward(tune, step, kinds, d, chord=(), up=0.5):
    out = np.zeros((int(round(d * SR)), 2))
    x = np.zeros(int(round((d - 0.6) * SR)))
    for k, m in enumerate(tune):
        for kind, g, octave in kinds:
            y = pluck(kind, m + octave, None, 0.6) if kind in STRINGS else struck(kind, m + octave, None, 0.6)
            put(x, 0.02 + step * k, y, g)
    put(out, 0, reverb(ends(x, 0.0001, 0.3), "hall", 0.4))
    for m, g in chord:
        put(out, 0, pad("warm", m, d - 0.2, up, d * 0.6, "strings"), g)
    return ends(out, 0.003, 0.5)


@sound("level", -18, quality=4.0)
def _(i):
    return reward((D4, A4, G4, D5, A5, D6), 0.115, (("koto", 0.4, 0), ("chime", 0.22, 0), ("glass", 0.08, 12)), 4.0,
                  ((D3, 0.35), (A3, 0.3), (D4, 0.25), (A4, 0.15)), 0.7)


@sound("boon", -21)
def _(i):
    return reward((G4, D5, A5), 0.09, (("celesta", 0.4, 0), ("koto", 0.25, 0)), 2.6)


@sound("ability", -17, quality=4.0)
def _(i):
    out = reward((D3, A3, G3, D4, A4, G4, D5, A5, G5, D6), 0.16, (("koto", 0.36, 0), ("chime", 0.2, 0), ("glass", 0.06, 12)), 6.5,
                 ((D3 - 12, 0.4), (D3, 0.35), (A3, 0.33), (D4, 0.3), (A4, 0.2), (D5, 0.13)), 1.8)
    put(out, 1.44, reverb(skin(55, 1.6, 1.2, 0.9, 3, 0.5, 0.2), "hall", 0.3), 0.7)
    return out


@sound("favour", -20)
def _(i):
    return reward((A4, D5, G5, A5), 0.16, (("koto", 0.42, 0), ("celesta", 0.2, 0)), 3.4, ((D3, 0.3), (A3, 0.25), (D4, 0.2)), 0.6)


# ---------------------------------------------------------------- the screen: paper, small wood, a string touched

@sound("ui_move", -38)
def _(i):
    return ring(0.07, 740, (1, 1.8, 2.9), (1, 0.4, 0.2), (0.05, 0.035, 0.02), 0, 0.002) + mix(0.07, (0, tick(0.01, 2000, 0.8), 0.15))


@sound("ui_pick", -31)
def _(i):
    return mono(reverb(mix(0.7, (0, pluck("koto", D5, 0.6, 0.5), 0.5), (0, ring(0.08, 620, (1, 1.8), (1, 0.4), (0.05, 0.03)), 0.3)), "room", 0.2))


@sound("ui_back", -32)
def _(i):
    return mono(reverb(mix(0.7, (0, pluck("koto", A4, 0.6, 0.4), 0.5), (0, ring(0.08, 480, (1, 1.8), (1, 0.4), (0.05, 0.03)), 0.3)), "room", 0.2))


def leaf(d, at, lift=1.0):
    """a sheet of paper: a slide and its stiff little crackles"""
    x = noise(d, lambda t, f: sum(g * np.exp(-((t - a) / w) ** 2) for a, w, g in at) * (bump(f, 2300 * lift, 0.7) + 0.5 * bump(f, 5200, 0.5) + 0.25 * bump(f, 600, 0.5)))
    return x + sum(g * crumbs(d, 40, 1500, 6000, lambda u: np.clip(a + (u - 0.5) * 3 * w, 0, d * 0.95), (0.001, 0.005), 0.6) for a, w, g in at) * 0.6


@sound("ui_open", -31)
def _(i):
    x = leaf(0.7, ((0.10, 0.06, 0.7), (0.30, 0.10, 1.0)))
    return mono(reverb(mix(0.9, (0, x, 0.7), (0.12, pluck("koto", D4, 0.75, 0.4), 0.35), (0.20, pluck("koto", A4, 0.65, 0.4), 0.3)), "room", 0.2))


@sound("ui_page", -32)
def _(i):
    return leaf(0.55, ((0.12, 0.05, 0.6), (0.27, 0.07, 1.0)), 1.1)


@sound("talk", -31, 6)
def _(i):
    """a murmur behind the lips, never a word"""
    d = (0.17, 0.22, 0.15, 0.25, 0.19, 0.21)[i]
    f = hz(D4 - 12 + (0, 5, 7, 3, -2, 9)[i]) * line(d, (0, 0.96), (d * 0.4, 1.04), (d, (0.93, 1.05, 0.9, 0.97, 1.02, 0.92)[i]))
    a, b = ((480, 900), (360, 1300), (560, 1050), (420, 820), (330, 1500), (520, 1200))[i]
    x = voice(d, f, ((line(d, (0, a * 0.8), (d, a)), 0.4, 1.0), (line(d, (0, b), (d, b * 0.85)), 0.28, 0.35), (2500, 0.3, 0.06)), 1.0, 0.1, 0.25, 0.9)
    return mono(reverb(low(x, 2600) * swell(d, 0.04, d * 0.7), "air", 0.15))


# ---------------------------------------------------------------- tuned things, on C, in three octaves

def tuned(name, kind, midi, d, vel, lufs, extra=None):
    for k, tail in enumerate(("", "_up", "_top")):
        def make(i, m=midi + 12 * k):
            x = pluck(kind, m, d, vel) if kind in STRINGS else struck(kind, m, d, vel)
            if extra:
                x = extra(x, m)
            return mono(reverb(ends(x, 0.0001, 0.3), "hall", 0.22, tail=False))
        ALL[name + tail] = (make, lufs - 1.0 * k, 1, False, 3.0)


tuned("n_glimmer", "glass", 72, 2.0, 0.35, -26, lambda x, m: x * 0.6 + mix(len(x) / SR, (0, struck("celesta", m, len(x) / SR, 0.3), 0.5)))
tuned("n_bell", "bell", 60, 5.0, 0.6, -20)
tuned("n_chime", "chime", 72, 3.6, 0.5, -23)
tuned("n_pluck", "koto", 60, 2.8, 0.6, -23)
tuned("n_glass", "glass", 72, 3.4, 0.6, -23)
tuned("n_drum", "tongue", 48, 2.4, 0.7, -21)


@sound("giant_snow", -30, 4)
def _(i):
    """outside the glass a child as tall as the sky treads deep snow: it gives slowly, creaks low, and lies still"""
    d = 3.2
    x = noise(d, lambda t, f: smooth(t / 0.12) * np.exp(-np.maximum(t - 0.12, 0) / 0.42) * (bump(f, 240 - 60 * np.minimum(t, 1), 0.8) + 0.25 * bump(f, 760, 0.6)))
    x = x / np.abs(x).max() * 0.6 + crumbs(d, 130, 150, 620, lambda u: 0.05 + 0.95 * u ** 1.4, (0.03, 0.10), 0.5) * 0.5
    put(x, 0.02, thud(rand(38, 46), 0.42), 0.9)
    return reverb(low(x, 1300, 1), "sky", 0.4)


@sound("giant_giggle", -29)
def _(i):
    """she laughs, out there: what comes through the glass is a few small notes that ring in it"""
    x = np.zeros(int(4.6 * SR))
    for k, (m, at) in enumerate(((A4, 0), (D5, 0.17), (G5, 0.31), (D5, 0.52), (A5, 0.66))):
        put(x, 0.05 + at, struck("glass", m, 3.0, 0.45), 0.5 / (1 + 0.15 * k))
        put(x, 0.05 + at, struck("chime", m - 12, 2.6, 0.4), 0.22)
    return reverb(low(x, 3200, 1), "sky", 0.5)


# ---------------------------------------------------------------- creatures

def far(x, space="valley", wet=0.35):
    """heard over distance: the air has eaten the top"""
    return mono(reverb(low(x, 6500, 1), space, wet))


@sound("gull", -23, 3)
def _(i):
    calls = ((0, 0.55, 1.0), (0.62, 0.42, 0.9), (1.10, 0.36, 0.75), (1.52, 0.30, 0.55)) if i == 0 else \
            ((0, 0.9, 1.0), (1.05, 0.7, 0.7)) if i == 1 else tuple((0.27 * k, 0.20, 0.9 - 0.1 * k) for k in range(6))
    x = np.zeros(int(round(2.6 * SR)))
    top = (1180, 1050, 980)[i]
    for at, d, g in calls:
        f = line(d, (0, top * 0.72), (d * 0.22, top * rand(0.97, 1.04)), (d * 0.6, top * 0.90), (d, top * 0.62))
        y = voice(d, f, ((line(d, (0, 1500), (d * 0.3, 2300), (d, 1500)), 0.45, 1.0), (3600, 0.35, 0.25), (f, 0.5, 0.35)), 1.0, 0.35, 0.12, 0.7, 0.010)
        put(x, at, y * swell(d, 0.05, d * 0.6), g)
    return far(x, "valley", 0.4)


@sound("whale", -18, 2, quality=4.0)
def _(i):
    d = 7.5
    f = line(d, (0, 88), (1.2, 128), (2.6, 104), (3.4, 180), (4.6, 262), (5.6, 150), (d, 96)) if i == 0 else \
        line(d, (0, 210), (1.4, 160), (2.4, 236), (3.6, 118), (5.2, 88), (d, 74))
    loud = line(d, (0, 0), (0.7, 0.9), (2.3, 0.75), (2.9, 0.3), (3.6, 0.9), (5.0, 1.0), (6.5, 0.5), (d, 0))
    x = voice(d, f, ((line(d, (0, 240), (3, 480), (5, 620), (d, 260)), 0.7, 1.0), (line(d, (0, 700), (4, 1100), (d, 800)), 0.4, 0.22)), 1.0, 0.15, 0.05, 1.2, 0.006)
    sub = np.sin(TAU * np.cumsum(f * 0.5) / SR) * 0.35
    t = times(d)
    return reverb((x + sub) * loud * (1 + 0.10 * np.sin(TAU * 3.1 * t)), "sky", 0.5)


@sound("giant_oar", -24, 3, quality=3.5)
def _(i):
    """outside the glass somebody as large as a mountain leans on an oar: the pin groans, then the blade goes through the water"""
    d, long = 6.0, rand(1.9, 2.4)
    n = int(round(long * SR))
    rate = np.interp(np.linspace(0, 1, n), [0, 0.45, 1], [4.0, rand(7.0, 9.0), 3.0]) * (1 + 0.6 * (drift(long, 9) - 0.5))
    knocks = np.diff(np.floor(np.cumsum(rate) / SR), prepend=0) * rand(0.45, 1, n)
    wood = ring(0.7, rand(66, 78), (1, 1.55, 2.3, 3.2, 4.4, 6.1), (0.8, 1, 0.85, 0.6, 0.35, 0.2), (0.42, 0.36, 0.26, 0.18, 0.13, 0.09))
    groan = signal.fftconvolve(knocks * swell(long, long * 0.35, long * 0.5), wood)
    water = noise(4.2, lambda t, f: smooth(t / 1.4) * smooth((4.0 - t) / 2.4) * (bump(f, 150 + 110 * np.sin(np.clip(t / 4.2, 0, 1) * np.pi), 0.7) + 0.16 * bump(f, 620, 0.6)))
    x = mix(d, (0.05, groan / np.abs(groan).max(), 1.0), (1.3, water / np.abs(water).max(), 0.34))
    return reverb(low(x, 2600, 1), "sky", 0.45)


@sound("giant_paper", -27, quality=3.5)
def _(i):
    """behind the paper sky somebody leans close: the whole sheet gives a little, as deep as a sail"""
    d = 7.0
    sag = whoosh(d, ((0, 70), (2.6, 170), (4.4, 130), (d, 60)), 0.8, swell(d, 2.6, 4.2, 1.5))
    folds = low(leaf(d, ((1.5, 0.7, 0.5), (2.9, 0.9, 1.0), (4.6, 0.8, 0.45)), 0.7), 900, 2)
    x = sag / np.abs(sag).max() + 0.55 * folds / np.abs(folds).max()
    return reverb(low(x, 1500, 1), "sky", 0.45)


@sound("giant_tread", -30, 3, quality=3.5)
def _(i):
    """outside the paper a foot is set down: more a push of the air than a sound, then the lantern's paper gives a little"""
    d = 2.2
    t = times(d)
    f = 41 + 20 * np.exp(-t / 0.07) + rand(-2, 2)
    push = np.sin(TAU * np.cumsum(f) / SR) * smooth(t / 0.035) * np.exp(-t / 0.30)
    # small speakers say nothing below 80 hertz: these two are what is heard of it there
    body = np.sin(TAU * np.cumsum(f * 2.02) / SR) * smooth(t / 0.030) * np.exp(-t / 0.19)
    sole = np.sin(TAU * np.cumsum(f * 3.36) / SR) * smooth(t / 0.026) * np.exp(-t / 0.11)
    paper = noise(d, lambda t, f: smooth(t / 0.12) * np.exp(-t / 0.35) * bump(f, rand(230, 300), 0.7))
    x = 0.7 * push + 0.95 * body + 0.62 * sole + 0.30 * paper / np.abs(paper).max()
    return reverb(low(x, 640, 1), "sky", 0.28)


@sound("giant_bell", -26, 2, quality=3.5)
def _(i):
    """beyond the valley a camel as high as a mountain nods, and the bell at its neck gives one stroke, soft as from the next country"""
    d, f = 9.0, (58.3, 65.4)[i]
    t = times(d)
    x = sum(g * np.sin(TAU * f * k * t * (1 + 0.0004 * n) + n) * np.exp(-t / long) for n, (k, g, long) in
            enumerate(((1, 0.55, 3.4), (2, 1.0, 2.6), (2.41, 0.55, 1.9), (3.01, 0.45, 1.5), (4.1, 0.26, 0.9), (5.43, 0.14, 0.5))))
    x *= smooth(t / 0.035) * (1 + 0.12 * np.sin(TAU * 0.9 * t)) * smooth((d - t) / 1.5)
    return reverb(low(x, 1100, 1), "sky", 0.5)


@sound("giant_step", -27, 3, quality=3.5)
def _(i):
    """outside the glass something as heavy as a hill sets down a soft foot: the desk takes it, and gives a little"""
    d = 3.4
    board = ring(1.5, rand(43, 49), (1, 1.52, 2.36, 3.4, 5.2), (1, 0.75, 0.42, 0.2, 0.08), (0.55, 0.42, 0.28, 0.18, 0.1))
    sole = noise(0.7, lambda t, f: bump(f, 170, 0.8) * smooth(t / 0.10) * np.exp(-t / 0.16))
    gives = creak(1.1, rand(52, 60), rand(44, 50))
    x = mix(d, (0.06, board / np.abs(board).max(), 0.8), (0.0, sole / np.abs(sole).max(), 0.5), (0.55, gives / np.abs(gives).max(), 0.10))
    return reverb(low(x, 1100, 1), "sky", 0.4)


@sound("giant_knock", -20, 1, quality=3.5)
def _(i):
    """he walks into the globe: one deep knock of shell on lacquered wood, and the whole glass answers very faintly"""
    d = 6.0
    knock = ring(2.6, 41, (1, 1.48, 2.21, 3.05, 4.3, 6.2), (1, 0.8, 0.6, 0.38, 0.2, 0.1), (0.95, 0.7, 0.42, 0.26, 0.16, 0.08))
    again = ring(1.6, 47, (1, 1.5, 2.3, 3.4), (1, 0.6, 0.35, 0.15), (0.5, 0.35, 0.2, 0.12))
    sole = noise(0.5, lambda t, f: bump(f, 240, 0.9) * smooth(t / 0.012) * np.exp(-t / 0.09))
    glass = ring(4.5, 392, (1, 2.32, 4.25), (1, 0.5, 0.2), (2.2, 1.3, 0.7))
    x = mix(d, (0.05, knock / np.abs(knock).max(), 1.0), (0.05, sole / np.abs(sole).max(), 0.35), (0.62, again / np.abs(again).max(), 0.28), (0.10, glass / np.abs(glass).max(), 0.035))
    return reverb(low(x, 2400, 1), "sky", 0.45)


@sound("crane", -20, 2)
def _(i):
    x = np.zeros(int(round(2.6 * SR)))
    for at, d, top in (((0, 0.62, 880), (0.72, 0.9, 930)) if i == 0 else ((0, 0.45, 800), (0.52, 0.45, 860), (1.04, 1.0, 960))):
        f = line(d, (0, top * 0.70), (d * 0.14, top), (d * 0.7, top * 0.97), (d, top * 0.80))
        y = voice(d, f, ((1250, 0.5, 1.0), (2500, 0.4, 0.55), (f, 0.4, 0.5)), 1.0, 0.12, 0.05, 0.8, 0.006)
        t = times(d)
        roll = 1 - 0.55 * (0.5 + 0.5 * np.sin(TAU * 27 * t)) * smooth(1.2 - t / d * 0.8)
        put(x, at, y * roll * swell(d, 0.05, d * 0.45, 1.1), 1)
    return far(x, "valley", 0.5)


@sound("manta", -18, 2, quality=4.0)
def _(i):
    d = 5.2
    f = line(d, (0, 62), (1.8, 98 - 14 * i), (3.2, 74), (d, 55 + 12 * i))
    x = voice(d, f, ((line(d, (0, 160), (2, 420), (d, 180)), 0.6, 1.0), (900, 0.4, 0.12)), 1.0, 0.2, 0.25, 1.1) * swell(d, 1.6, 3.0, 1.2)
    hiss = whoosh(d, ((0, 900), (2.0, 3000), (d, 1100)), 0.6, swell(d, 1.9, 3.0, 1.6))
    wing = whoosh(d, ((0, 130), (1.8, 420), (d, 150)), 0.6, swell(d, 1.7, 3.0, 1.4))
    return reverb(x * 0.8 + hiss * 0.35 + wing * 0.8, "sky", 0.45)


@sound("moth", -22, 2, quality=4.0)
def _(i):
    d = 3.6
    x = np.zeros(int(round(d * SR)))
    at = 0.05
    k = 0
    while at < d - 0.5:
        g = np.sin(np.pi * at / d) ** 0.7
        put(x, at, whoosh(0.22, ((0, 260), (0.07, 700 + 200 * (k % 2)), (0.22, 240)), 0.7, swell(0.22, 0.05, 0.16)), g)
        at += rand(0.125, 0.15)
        k += 1
    dust = grains(d, 26, lambda j: (struck("glass", (D6, A6, G6, D6 + 12)[j % 4], 1.0, 0.2), rand(0.01, 0.05), 0), when=np.sort(rand(0.2, d - 0.8, 26)))
    f = line(d, (0, hz(D5)), (1.4, hz(A5 if i == 0 else G5)), (d, hz(D5)))
    sing = np.sin(TAU * np.cumsum(f * (1 + 0.004 * np.sin(TAU * 5 * times(d)))) / SR) * swell(d, 1.4, 1.8, 2) * 0.07
    return reverb(x + dust + sing, "hall", 0.45)


@sound("dragon", -15, 2, quality=4.0)
def _(i):
    d = 5.6
    f = line(d, (0, 44), (0.9, 66), (2.4, 58), (3.4, 80 - 22 * i), (d, 40))
    x = voice(d, f, ((line(d, (0, 180), (1.0, 520), (3.2, 700 - 250 * i), (d, 200)), 0.55, 1.0), (line(d, (0, 700), (1.4, 1500), (d, 800)), 0.35, 0.28)),
              1.0, 0.45, 0.16, 0.75, 0.012)
    growl = 0.45 + 0.55 * np.clip(np.sin(TAU * np.cumsum(17 + 9 * drift(d, 3)) / SR) + 0.4, 0, 1)
    x = x * rounded(growl, 0.004) * swell(d, 0.7, 3.4, 1.1)
    roll = rumble(d, 95) * swell(d, 0.5, 4.2, 1.2)
    return reverb(x * 0.9 + roll * 0.45, "cave", 0.4)


def rumble(d, f):
    k = drift(d, 7)
    n = len(k)
    return noise(d, lambda t, g: (0.25 + 0.75 * k[np.clip((t * SR).astype(int), 0, n - 1)] ** 2) * (bump(g, f, 0.8) + 0.22 * bump(g, f * 4, 0.8)))


@sound("peng", -15, quality=4.0)
def _(i):
    d = 8.0
    f = line(d, (0, 98), (1.6, 147), (3.0, 196), (4.4, 294), (5.6, 262), (d, 147))
    x = voice(d, f, ((line(d, (0, 300), (4.4, 900), (d, 420)), 0.7, 1.0), (1700, 0.5, 0.25)), 1.0, 0.12, 0.08, 1.0, 0.005) * swell(d, 2.4, 3.6, 1.1)
    x += voice(d, f * 1.498, ((900, 0.6, 1.0),), 1.0, 0.1, 0.05, 1.1) * swell(d, 4.2, 3.0, 2.0) * 0.4
    for at in (0.3, 2.3, 4.3, 6.2):
        put(x, at, whoosh(1.7, ((0, 90), (0.6, 420), (1.7, 110)), 0.7, swell(1.7, 0.6, 1.0)), 1.3)
    return reverb(x, "sky", 0.6)


@sound("buffalo", -23)
def _(i):
    d = 1.7
    x = voice(d, line(d, (0, 92), (0.35, 128), (1.1, 120), (d, 84)), ((line(d, (0, 260), (0.5, 520), (d, 330)), 0.4, 1.0), (line(d, (0, 700), (0.6, 1050), (d, 800)), 0.3, 0.35), (2400, 0.3, 0.05)),
              1.0, 0.5, 0.12, 0.8, 0.012) * swell(d, 0.25, 0.7)
    return far(x, "valley", 0.25)


@sound("camel", -23)
def _(i):
    d = 1.9
    x = voice(d, line(d, (0, 105), (0.5, 165), (1.2, 135), (d, 90)), ((line(d, (0, 420), (0.6, 760), (d, 450)), 0.35, 1.0), (line(d, (0, 1100), (0.6, 1500), (d, 1000)), 0.3, 0.5)),
              1.0, 1.1, 0.25, 0.75, 0.03)
    gargle = 0.55 + 0.45 * np.sin(TAU * np.cumsum(19 + 8 * drift(d, 4)) / SR)
    return far(x * rounded(gargle, 0.004) * swell(d, 0.3, 0.8), "valley", 0.2)


@sound("fox", -25)
def _(i):
    x = np.zeros(int(round(1.5 * SR)))
    for at, d, g in ((0, 0.16, 0.8), (0.30, 0.15, 0.9), (0.60, 0.22, 1.0)):
        f = line(d, (0, 420), (d * 0.3, 760), (d, 460))
        put(x, at, voice(d, f, ((line(d, (0, 800), (d * 0.3, 1500), (d, 900)), 0.4, 1.0), (2900, 0.3, 0.2)), 1.0, 0.7, 0.3, 0.8, 0.02) * swell(d, 0.02, d * 0.6), g)
    return far(x, "valley", 0.25)


@sound("monkey", -25)
def _(i):
    x = np.zeros(int(round(1.9 * SR)))
    for k, (at, d, top) in enumerate(((0, 0.17, 420), (0.24, 0.17, 460), (0.48, 0.18, 520), (0.76, 0.34, 700), (1.18, 0.30, 640))):
        f = line(d, (0, top * 0.75), (d * 0.4, top), (d, top * 0.7))
        a, b = (380, 900) if k < 3 else (820, 1500)
        put(x, at, voice(d, f, ((a, 0.45, 1.0), (b, 0.35, 0.6), (2800, 0.3, 0.08)), 1.0, 0.25, 0.2, 0.9, 0.012) * swell(d, 0.04, d * 0.5), 0.6 + 0.08 * k)
    return far(x, "valley", 0.25)


@sound("songbird", -29, 4)
def _(i):
    songs = (   # start, length, hz at the start, the middle and the end, trill per second
        ((0, .16, 3100, 3500, 3000, 0), (.24, .12, 3600, 3900, 3400, 0), (.42, .55, 3300, 3350, 3200, 24), (1.05, .22, 3900, 3000, 2700, 0)),
        ((0, .55, 2650, 2650, 2640, 0), (.62, .10, 3000, 4100, 3600, 0), (.76, .14, 3700, 2600, 3300, 0), (.94, .30, 3300, 3500, 2600, 0)),    # the bush warbler
        ((0, .09, 4200, 3600, 3300, 0), (.15, .09, 4200, 3600, 3300, 0), (.30, .09, 4200, 3600, 3300, 0), (.46, .09, 4300, 3700, 3400, 0), (.62, .35, 2900, 3100, 2850, 30)),
        ((0, .30, 2400, 2900, 2500, 0), (.42, .26, 2900, 3300, 2700, 0), (.80, .42, 2500, 2550, 2150, 0)))
    x = np.zeros(int(round(1.7 * SR)))
    for at, d, a, b, c, trill in songs[i]:
        t = times(d)
        f = line(d, (0, a), (d / 2, b), (d, c))
        if trill:
            f = f * (1 + 0.055 * np.sin(TAU * trill * t))
        w = TAU * np.cumsum(f) / SR
        put(x, at, (np.sin(w) + 0.10 * np.sin(2 * w)) * swell(d, min(0.03, d * 0.3), d * 0.5, 1.2) * (1 - 0.35 * (trill > 0) * (0.5 + 0.5 * np.sin(TAU * trill * t))))
    return far(x, "valley", 0.35)


# ---------------------------------------------------------------- passages

@sound("glass_ring", -18, quality=4.0)
def _(i):
    """a finger's knock on the sky"""
    x = struck("glass", D3, 6.5, 0.9) * 0.8 + mix(6.5, (0.01, struck("glass", A3, 6.0, 0.7), 0.35), (0.02, struck("glass", D5, 5.0, 0.6), 0.12), (0, thud(60, 0.3), 0.5))
    out = reverb(x, "sky", 0.6)
    put(out, 0.3, bowed_glass(D4, 5.5, 1.6, 3.4), 0.10)
    return out


@sound("glass_break", -14, quality=4.0)
def _(i):
    """the sky gives way: a crack that runs, a held moment, then ten thousand bright pieces falling away"""
    d = 6.0
    out = np.zeros((int(round(d * SR)), 2))
    crack = crumbs(1.2, 240, 800, 5000, lambda u: 0.45 * u ** 1.8, (0.002, 0.012), 0.6) * 1.3
    put(crack, 0, thud(62, 0.5), 1.6)
    put(crack, 0.46, thud(54, 0.7), 2.0)
    put(crack, 0.46, tick(0.25, 1500, 1.2), 1.6)
    put(out, 0, np.stack([crack, crack], 1))

    def shard(k):
        size = rand() ** 1.5
        f = 1400 * 5 ** (1 - size) * rand(0.85, 1.15)
        t60 = 0.12 + 0.6 * size
        return ring(t60 * 1.2, f, (1, 2.32, 3.7), (1, 0.35, 0.15), (t60, t60 * 0.6, t60 * 0.3)), rand(0.05, 0.32), rand(-0.9, 0.9)
    put(out, 0, grains(d, 420, shard, when=np.sort(0.46 + rand(0, 1, 420) ** 2.2 * 3.6), stereo=True))
    air = whoosh(3.5, ((0, 3000), (0.5, 1500), (3.5, 350)), 0.8, swell(3.5, 0.04, 3.4, 1.8))
    put(out, 0.46, np.stack([air, whoosh(3.5, ((0, 2800), (0.6, 1300), (3.5, 350)), 0.8, swell(3.5, 0.04, 3.4, 1.8))], 1), 0.8)
    for k, m in enumerate((D4, A4, D5, A5, D6)):
        put(out, 0.5 + 0.03 * k, pan(struck("glass", m, 5.0, 0.7), (-1) ** k * 0.3), 0.18)
    out = tone(out, lambda f: 1 / (1 + (f / 7000) ** 2))
    return reverb(out, "sky", 0.45)


@sound("paper", -24)
def _(i):
    """a great sheet drawn over everything"""
    d = 1.9
    x = leaf(d, ((0.35, 0.18, 0.6), (0.8, 0.25, 1.0), (1.25, 0.18, 0.5)), 0.7)
    x += whoosh(d, ((0, 300), (0.9, 900), (d, 350)), 0.7, swell(d, 0.8, 1.0)) * 0.7
    return reverb(x, "room", 0.2)


@sound("ascent_rise", -18, quality=4.0)
def _(i):
    """the sea lets go: wind that climbs without arriving, a low voice under it"""
    d = 8.0
    e = swell(d, 6.2, 1.6, 1.5)
    x = whoosh(d, ((0, 160), (5, 900), (7, 2200), (d, 1500)), 0.55, e)
    y = whoosh(d, ((0, 180), (5, 1000), (7, 2000), (d, 1400)), 0.55, e)
    out = np.stack([x, y], 1) * 0.9
    out += (rumble(d, 70) * e)[:, None] * 0.9
    t = times(d)
    for m, g in ((D3 - 12, 0.30), (D3, 0.22), (A3, 0.16), (D4, 0.10)):
        f = hz(m) * 2 ** (np.interp(t, [0, 6.5, d], [-5, 0, 0]) / 12)
        out += (np.sin(TAU * np.cumsum(f) / SR) * e * g)[:, None]
    return reverb(out, "sky", 0.4)


@sound("thunder", -17, 2, quality=4.0)
def _(i):
    d = 6.5
    x = rumble(d, 75) * line(d, (0, 0.0), (0.12 + 0.5 * i, 1.0), (1.2, 0.5), (1.9, 0.8), (3.2, 0.35), (d, 0)) * 1.5
    if i == 0:
        x += crumbs(d, 200, 300, 1800, lambda u: 0.1 + 1.0 * u ** 2, (0.01, 0.05), 0.8) * 0.5
    return reverb(low(x, 1800), "valley", 0.6)


def bake(job):
    name, i = job
    make, lufs, count, loop, quality = ALL[name]
    file = name if count == 1 else f"{name}_{i + 1}"
    kit.seed(file)
    x = make(i)
    save(file, x if loop else ends(x, 0.0003, 0.02), lufs, not loop, loop, quality)
    return file


if __name__ == "__main__":
    want = tuple(sys.argv[1:])
    jobs = [(n, i) for n in ALL if not want or n.startswith(want) for i in range(ALL[n][2])]
    with Pool(4) as pool:
        for f in pool.imap_unordered(bake, jobs):
            print(f, flush=True)
