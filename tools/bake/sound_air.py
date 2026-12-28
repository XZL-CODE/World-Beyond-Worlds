"""The beds of ambience: endless, wide, quiet enough to forget. Each is a circle, so it has no seam.

  python3 tools/bake/sound_air.py [name...]"""
import sys
from multiprocessing import Pool

import sound_kit as kit
from sound_kit import *

ALL = {}


def bed(name, lufs, seconds):
    def keep(make):
        ALL[name] = (make, lufs, whole(seconds))
        return make
    return keep


def curve(d, per_second, power=1.0):
    """a wandering value that can be read at any time"""
    y = drift(d, per_second, True, 4096) ** power
    return lambda t: np.interp((t / d) % 1 * 4096, np.arange(4097), np.append(y, y[0]))


def wide(d, shape, together=0.35):
    """the same weather at both ears, but not the same air"""
    a, b, c = (noise(d, shape, True) for _ in range(3))
    k = np.sqrt(1 - together ** 2)
    return np.stack([a * k + c * together, b * k + c * together], 1)


def around(d, count, make, when=None):
    return grains(d, count, make, True, when, True)


@bed("waves", -26, 34)
def _(d):
    """small waves on a shore: each one draws back, gathers, falls and runs up the sand"""
    out = wide(d, lambda t, f: bump(f, 230, 0.8) * 0.34 + bump(f, 800, 0.8) * 0.10) * 0.6
    n = max(1, round(d / 6.8))
    for k in range(n):
        size = rand(0.6, 1.0)
        at = k * d / n + rand(-0.6, 0.6)
        side = rand(-0.5, 0.5)
        long = 8.5

        def fall_and_run(t, f):
            build = np.exp(-((t - 2.6) / 1.1) ** 2) * (t < 2.6) + (t >= 2.6) * np.exp(-(t - 2.6) / 1.5)
            run = smooth((t - 2.6) / 1.2) * np.exp(-np.maximum(t - 3.8, 0) / 1.3)
            back = smooth((t - 4.6) / 1.2) * np.exp(-np.maximum(t - 5.8, 0) / 0.9)
            return size * (build * (bump(f, 420, 0.95) + 0.25 * bump(f, 1500, 0.7)) + run * 0.42 * bump(f, 2400 - 180 * t, 0.85) + back * 0.13 * bump(f, 3600, 0.6))
        x = pan(noise(long, fall_and_run), side) * 0.6 + pan(noise(long, fall_and_run), -side) * 0.6
        put(out, at % d, ends(x, 0.2, 0.8), 1.0, True)
        fizz = grains(long, 160, lambda j: (bubble(rand(900, 3400), rand(0.01, 0.03)), rand(0.02, 0.10), rand(-0.8, 0.8)),
                      when=3.2 + rand(0, 1, 160) ** 1.3 * 3.6, stereo=True)
        put(out, at % d, fizz, size * 0.6, True)
    return out


def blowing(d, base, spread, body, whistle, gusts):
    """wind has no voice of its own: broad air, then two or three hollows that sing as it leans on them"""
    gust, lean, a, b = curve(d, gusts, 1.4), curve(d, gusts * 1.7), curve(d, 0.5), curve(d, 0.7)
    return wide(d, lambda t, f: (0.25 + 0.75 * gust(t)) * (body * bump(f, base * (1 + 0.5 * lean(t)), 1.0)
                                                           + 0.45 * (0.3 + 0.7 * lean(t)) * bump(f, base * spread * (1 + 0.6 * a(t)), 0.28)
                                                           + whistle * gust(t) * bump(f, base * spread * 2.3 * (1 + 0.5 * b(t)), 0.16)
                                                           + 0.10 * gust(t) * bump(f, 2600, 0.9)))


@bed("wind", -27, 30)
def _(d):
    return blowing(d, 260, 2.4, 0.8, 0.10, 0.2)


@bed("wind_high", -27, 30)
def _(d):
    return blowing(d, 340, 2.9, 0.55, 0.17, 0.2)


@bed("leaves", -30, 26)
def _(d):
    gust = curve(d, 0.3, 1.5)
    out = wide(d, lambda t, f: (0.12 + 0.88 * gust(t)) * (bump(f, 3300 + 900 * gust(t), 0.75) + 0.4 * bump(f, 1300, 0.7)), 0.2) * 0.8
    at = rand(0, d, 3000)
    at = np.sort(at[rand(0, 1, 3000) < 0.05 + gust(at)])
    return out + around(d, 0, lambda i: (tick(rand(0.004, 0.018), rand(1800, 6000), 0.4), rand(0.05, 0.5) ** 1.5, rand(-1, 1)), at) * 0.8


@bed("rain", -25, 24)
def _(d):
    a = curve(d, 0.3)
    out = wide(d, lambda t, f: (0.75 + 0.25 * a(t)) * (bump(f, 2300, 1.1) + 0.35 * bump(f, 600, 0.8) + 0.25 * bump(f, 6500, 0.6)), 0.2) * 0.5
    out += around(d, 5200, lambda i: (tick(rand(0.002, 0.008), rand(1500, 6500), 0.5), rand(0.05, 0.8) ** 2.2, rand(-1, 1))) * 0.9
    return out + around(d, 420, lambda i: (bubble(rand(500, 2200), rand(0.02, 0.06)), rand(0.05, 0.5) ** 1.8, rand(-1, 1))) * 0.7


@bed("river", -26, 24)
def _(d):
    """water over stones is thousands of closing bubbles, low ones slow and high ones quick"""
    a = curve(d, 0.8)

    def drop(i):
        f = 260 * 9 ** (rand() ** 1.2)
        return bubble(f, 22 / f + 0.02, rand(0.2, 0.8)), rand(0.05, 0.7) ** 1.7 * (420 / f) ** 0.35, rand(-0.9, 0.9)
    out = around(d, 5200, drop) * 0.55
    return out + wide(d, lambda t, f: (0.6 + 0.4 * a(t)) * (bump(f, 420, 0.8) + 0.4 * bump(f, 1500, 0.9) + 0.10 * bump(f, 4200, 0.7))) * 0.55


@bed("waterfall", -23, 20)
def _(d):
    a, b = curve(d, 1.5), curve(d, 4.0)
    out = wide(d, lambda t, f: (0.8 + 0.2 * a(t)) * (0.8 * bump(f, 260, 0.9) + bump(f, 900, 1.0)) + (0.5 + 0.5 * b(t)) * 0.45 * bump(f, 3200, 0.9), 0.25)
    return out + around(d, 1600, lambda i: (bubble(rand(180, 900), rand(0.03, 0.09)), rand(0.1, 0.8) ** 1.6, rand(-0.7, 0.7))) * 0.5


@bed("crickets", -33, 28)
def _(d):
    """seven of them in the grass, each with its own note, pace and moods; the nearest is not near"""
    out = np.zeros((loop_length(d), 2))
    for k in range(7):
        f = rand(2900, 4300)
        rate = round(rand(1.5, 2.3) * d)
        pulses = (3, 3, 4, 2, 3, 5, 3)[k]
        side = rand(-0.95, 0.95)
        t = times(0.024)
        one = np.sin(TAU * f * (1 - 0.02 * t / 0.024) * t) * np.sin(np.pi * t / 0.024) ** 1.5
        chirp = mix(0.034 * pulses + 0.02, *[(0.034 * j, one, 0.6 + 0.4 * j / pulses) for j in range(pulses)])
        chirp = pan(low(chirp, 4200, 1), side)
        mood = curve(d, 0.12)
        g = rand(0.15, 0.6)
        for j in range(rate):
            at = (j + rand(-0.04, 0.04)) * d / rate
            m = smooth((mood(at) - 0.25) / 0.2)
            if m > 0.02:
                put(out, at % d, chirp, g * m, True)
    out = reverb(out, "air", 0.5, True)
    return out + wide(d, lambda t, f: bump(f, 350, 1.0)) * 0.012


@bed("cicadas", -31, 32)
def _(d):
    """a summer wall of sound a long way off, and the evening cicada calling down its falling ladder"""
    a, b = curve(d, 0.12), curve(d, 0.2)
    n = loop_length(d)
    t = np.arange(n) / SR
    out = wide(d, lambda t, f: (0.3 + 0.7 * a(t)) * bump(f, 4100, 0.16) + 0.55 * (0.3 + 0.7 * b(t)) * bump(f, 3300, 0.12), 0.2)
    out *= (0.72 + 0.28 * np.sin(TAU * round(23 * d) / d * t + 1.5 * np.sin(TAU * 5 / d * t)))[:, None] * 0.30
    for at, side, g, f0 in ((3.0, -0.6, 1.0, 3150), (14.0, 0.7, 0.6, 3000), (23.5, -0.1, 0.45, 3240)):
        when = at
        for k in range(26):
            long = 0.15 + 0.05 * (k / 26)
            x = times(long)
            f = f0 * (1 - 0.007 * k) * (1 + 0.035 * np.sin(np.pi * x / long))
            y = np.sin(TAU * np.cumsum(f) / SR) * swell(long, 0.03, 0.09) * (0.8 + 0.2 * np.sin(TAU * 95 * x))
            put(out, when, pan(y, side), g * 0.26 * np.sin(np.pi * (k + 1) / 28) ** 0.8, True)
            when += 0.17 + 0.0035 * k
    return low(reverb(out, "valley", 0.55, True), 5200, 1, True)


@bed("night_birds", -33, 36)
def _(d):
    """two owls that answer, a nightjar far down the valley"""
    out = np.zeros((loop_length(d), 2))

    def hoot(f, long):
        t = times(long)
        w = TAU * np.cumsum(line(long, (0, f * 0.95), (long * 0.3, f), (long, f * 0.93))) / SR
        return (np.sin(w) + 0.12 * np.sin(2 * w)) * swell(long, 0.06, long * 0.5) + low(rng_noise(len(t)), f * 1.5) * 0.10 * swell(long, 0.05, long * 0.6)
    for at, f, side, g in ((2.0, 392, -0.7, 1.0), (7.5, 330, 0.6, 0.6), (17.0, 392, -0.7, 0.9), (21.6, 330, 0.6, 0.7), (30.0, 392, -0.75, 0.6)):
        for gap, long, v in ((0, 0.22, 0.6), (0.42, 0.18, 0.5), (0.68, 0.62, 1.0)):
            put(out, at + gap, pan(hoot(f, long), side), g * v * 0.35, True)
    for at, side in ((11.5, 0.15), (26.0, -0.2)):
        for k in range(22):
            f = 1250 - 90 * np.cos(k)
            x = times(0.05)
            put(out, at + 0.085 * k, pan(np.sin(TAU * f * x + 3 * np.sin(np.pi * x / 0.05)) * np.sin(np.pi * x / 0.05) ** 2, side), 0.05 * np.sin(np.pi * (k + 1) / 24), True)
    return reverb(out, "valley", 0.8, True) + wide(d, lambda t, f: bump(f, 300, 1.0)) * 0.018


def rng_noise(n):
    return kit.rng.normal(size=n)


@bed("fire", -27, 20)
def _(d):
    a, b = curve(d, 3.0), curve(d, 0.8)
    out = wide(d, lambda t, f: (0.35 + 0.65 * a(t)) * (bump(f, 130, 0.8) + 0.30 * bump(f, 420, 0.7)) + 0.045 * (0.4 + 0.6 * b(t)) * bump(f, 3400, 0.8), 0.6) * 0.6
    at = np.sort(np.concatenate([c + np.cumsum(rand(0.004, 0.09, int(rand(2, 9)))) for c in rand(0, d, 44)] + [rand(0, d, 90)])) % d

    def snap(i):
        f = rand(900, 3800)
        x = ring(0.05, f, (1, 1.7, 2.7), (1, 0.6, 0.4), (0.018, 0.012, 0.008), 0, 0.0004)
        put(x, 0, tick(0.006, f, 0.9), 0.8)
        return x, rand(0.08, 1.0) ** 2.6, rand(-0.5, 0.5)
    out += around(d, 0, snap, at) * 1.3
    pops = around(d, 9, lambda i: (thud_low(rand(150, 260)), rand(0.2, 0.5), rand(-0.4, 0.4)))
    return reverb(out + pops, "air", 0.2, True)


def thud_low(f):
    return ring(0.12, f, (1, 1.6, 2.7), (1, 0.6, 0.4), (0.06, 0.04, 0.03), 0, 0.001)


@bed("snowfall", -37, 28)
def _(d):
    """what is left when snow has eaten every echo: soft air, a crystal now and then"""
    a = curve(d, 0.15)
    out = wide(d, lambda t, f: (0.5 + 0.5 * a(t)) * (bump(f, 320, 0.8) + 0.15 * bump(f, 2600, 0.7)), 0.25) * 0.7
    out += around(d, 260, lambda i: (tick(rand(0.004, 0.012), rand(2200, 5200), 0.3), rand(0.02, 0.10), rand(-1, 1))) * 0.6
    bits = around(d, 12, lambda i: (struck("glass", (86, 91, 93, 98)[i % 4], 1.6, 0.2), rand(0.02, 0.05), rand(-0.8, 0.8)))
    return out + reverb(bits, "hall", 0.6, True)


@bed("sandfall", -25, 22)
def _(d):
    """silk without end"""
    a, b = curve(d, 0.5), curve(d, 1.4)
    out = wide(d, lambda t, f: (0.75 + 0.25 * a(t)) * (bump(f, 2700 + 500 * b(t), 0.75) + 0.6 * bump(f, 900, 0.8)) + 0.7 * bump(f, 140, 0.8) * (0.6 + 0.4 * b(t)), 0.3) * 0.7
    return out + around(d, 6000, lambda i: (tick(rand(0.002, 0.005), rand(1800, 5600), 0.5), rand(0.05, 0.6) ** 2, rand(-0.8, 0.8))) * 0.5


@bed("clockwork", -30, 24)
def _(d):
    """a workshop of clocks that agree only now and then"""
    out = np.zeros((loop_length(d), 2))
    for beats, f, g, side, long in ((48, 1250, 0.5, -0.6, 0.05), (72, 1900, 0.28, 0.7, 0.03), (24, 640, 0.8, 0.15, 0.10), (120, 2600, 0.12, -0.2, 0.02)):
        for k in range(beats):
            up = 1.14 if k % 2 else 1.0
            x = ring(long * 2, f * up, (1, 1.62, 2.71, 3.9), (1, 0.6, 0.35, 0.2), (long, long * 0.7, long * 0.5, long * 0.3), 0, 0.0006)
            put(x, 0, tick(0.004, f * 1.5, 0.7), 0.4)
            put(out, (k + rand(-0.006, 0.006)) * d / beats + 0.1, pan(x, side), g * rand(0.85, 1.1), True)
    for k in range(6):
        put(out, k * d / 6 + 0.1, pan(ring(1.6, 98, (1, 1.5, 2.4, 3.3), (1, 0.5, 0.3, 0.2), (1.3, 0.8, 0.5, 0.3), 0.7, 0.006), -0.1), 0.55, True)
    out += wide(d, lambda t, f: bump(f, 160, 0.5) + 0.1 * bump(f, 800, 0.6)) * 0.10
    return reverb(out, "room", 0.35, True)


@bed("stars", -33, 40)
def _(d):
    """glass breathing: D, A, G and E, never together for long"""
    n = loop_length(d)
    out = np.zeros((n, 2))
    for i, m in enumerate((62, 69, 74, 67, 81, 76, 69, 86, 74, 79, 62, 81)):
        put(out, i * d / 12 + rand(-1, 1), bowed_glass(m, rand(7, 10), 3.0, 4.0), 0.30 * (62 / m) ** 2, True)
    for i in range(30):
        m = (86, 91, 93, 98, 88)[i % 5]
        put(out, rand(0, d), pan(struck("glass", m, 2.5, 0.2), rand(-1, 1)), rand(0.01, 0.045), True)
    out += wide(d, lambda t, f: bump(f, 600, 0.9) + 0.2 * bump(f, 3000, 0.5), 0.1) * 0.012
    return reverb(out, "sky", 0.7, True)


@bed("cave", -30, 32)
def _(d):
    a, b = curve(d, 0.2), curve(d, 0.3)
    out = wide(d, lambda t, f: (0.4 + 0.6 * a(t)) * (bump(f, 110, 0.5) + 0.6 * bump(f, 210 + 60 * b(t), 0.18) + 0.15 * bump(f, 520 + 200 * a(t), 0.2)), 0.3) * 0.5
    drips = around(d, 13, lambda i: (bubble(rand(700, 1700), rand(0.05, 0.10), 0.9), rand(0.10, 0.4), rand(-0.8, 0.8)),
                   np.arange(13) * d / 13 + rand(0, 2.2, 13))
    return out + reverb(drips, "cave", 1.0, True)


def bake(name):
    make, lufs, d = ALL[name]
    kit.seed(name)
    save(name, make(d), lufs, False, True, 2.0)
    return name


if __name__ == "__main__":
    with Pool(4) as pool:
        for f in pool.imap_unordered(bake, sys.argv[1:] or list(ALL)):
            print(f, flush=True)
