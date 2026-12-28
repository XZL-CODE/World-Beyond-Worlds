"""What every sound is made of: shaped noise, ringing bodies, strings, breath, voices, pads, rooms, and the way to disk.

Signals are numpy arrays at 44.1 kHz, (n,) or (n, 2). Times are seconds, pitches are MIDI numbers (60 = middle C).
Anything made with loop=True is a circle: what runs over the end comes in again at the start, so it has no seam."""
import os
import subprocess
import zlib

import numpy as np
from scipy import signal
from scipy.fft import next_fast_len
from scipy.interpolate import CubicSpline
from scipy.ndimage import gaussian_filter1d, maximum_filter1d, uniform_filter1d

SR = 44100
SOUND = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "sound")
TAU = 2 * np.pi
rng = np.random.default_rng(1)


def seed(name):
    global rng
    rng = np.random.default_rng(zlib.crc32(name.encode()))


def rand(a=0.0, b=1.0, n=None):
    return rng.uniform(a, b, n)


def times(d):
    return np.arange(int(round(d * SR))) / SR


def hz(midi):
    return 440.0 * 2.0 ** ((np.asarray(midi, float) - 69) / 12)


def db(x):
    return 10.0 ** (np.asarray(x, float) / 20)


def rounded(y, seconds):
    """a control curve with its corners taken off"""
    few = gaussian_filter1d(uniform_filter1d(y, 32, mode="nearest")[::32], seconds * SR / 32, mode="nearest")
    return np.interp(np.arange(len(y)), np.arange(len(few)) * 32, few)


def line(d, *points):
    """a curve through (time, value) points, corners rounded"""
    return rounded(np.interp(times(d), [p[0] for p in points], [p[1] for p in points]), 0.012 * d)


def swell(d, up, down, power=1.5):
    """rises for up seconds, falls for down, both like a breath"""
    t = times(d)
    a = np.clip(t / max(up, 1e-4), 0, 1)
    b = np.clip((d - t) / max(down, 1e-4), 0, 1)
    return (np.sin(a * np.pi / 2) * np.sin(b * np.pi / 2)) ** power


def fall(d, t60, attack=0.002):
    t = times(d)
    return 10 ** (-3 * t / t60) * np.clip(t / attack, 0, 1)


def ends(x, up=0.002, down=0.02):
    """no clicks where a sound begins and stops"""
    x = np.array(x)
    a, b = max(1, int(up * SR)), max(1, int(down * SR))
    shape = (-1,) + (1,) * (x.ndim - 1)
    x[:a] *= (0.5 - 0.5 * np.cos(np.pi * np.arange(a) / a)).reshape(shape)
    x[-b:] *= (0.5 + 0.5 * np.cos(np.pi * np.arange(1, b + 1) / b)).reshape(shape)
    return x


def mix(d, *parts):
    """parts are (start seconds, signal, gain); mono or stereo as the first one is"""
    n = int(round(d * SR))
    out = np.zeros((n,) + parts[0][1].shape[1:])
    for at, x, g in parts:
        a = int(at * SR)
        m = min(len(x), n - a)
        if m > 0:
            out[a:a + m] += x[:m] * g
    return out


def put(out, at, x, gain=1.0, loop=False):
    """adds x to out, at seconds; round the corner when it loops"""
    a, n = int(at * SR), len(out)
    if loop:
        a %= n
        while len(x):
            m = min(len(x), n - a)
            out[a:a + m] += x[:m] * gain
            x, a = x[m:], 0
    elif a < n:
        m = min(len(x), n - a)
        out[a:a + m] += x[:m] * gain


def pan(x, p):
    """mono to stereo, p from -1 left to 1 right, with the small delay between two ears"""
    a = (p + 1) * np.pi / 4
    late = int(abs(p) * 0.00045 * SR)
    l, r = x * np.cos(a), x * np.sin(a)
    if late:
        quiet = np.zeros(late)
        if p > 0:
            l = np.concatenate([quiet, l[:-late]])
        else:
            r = np.concatenate([quiet, r[:-late]])
    return np.stack([l, r], 1) * 1.2


# ---------------------------------------------------------------- filters

def _sos(x, sos, loop):
    if not loop:
        return signal.sosfilt(sos, x, axis=0)
    lead = min(len(x), SR)
    return signal.sosfilt(sos, np.concatenate([x[-lead:], x]), axis=0)[lead:]


def low(x, f, order=2, loop=False):
    return _sos(x, signal.butter(order, min(f, SR * 0.45), "low", fs=SR, output="sos"), loop)


def high(x, f, order=2, loop=False):
    return _sos(x, signal.butter(order, f, "high", fs=SR, output="sos"), loop)


def band(x, a, b, order=2, loop=False):
    return _sos(x, signal.butter(order, [a, min(b, SR * 0.45)], "band", fs=SR, output="sos"), loop)


def bump(f, centre, octaves):
    """a soft hill in the spectrum"""
    return np.exp(-0.5 * (np.log2(np.maximum(f, 1.0) / centre) / octaves) ** 2)


def tone(x, curve):
    """equaliser: curve(f) gives the gain; no phase, no ringing to speak of"""
    n = next_fast_len(len(x) + 4096)
    s = np.fft.rfft(x, n, axis=0)
    g = curve(np.fft.rfftfreq(n, 1 / SR))
    return np.fft.irfft(s * (g if x.ndim == 1 else g[:, None]), n, axis=0)[:len(x)]


# ---------------------------------------------------------------- noise

HOP = 512


def loop_length(d):
    return int(round(d * SR / HOP)) * HOP


def whole(d):
    """the nearest length a loop can have"""
    return loop_length(d) / SR


def drift(d, per_second, loop=False, n=None):
    """something that wanders between 0 and 1, n values over d seconds"""
    n = n or int(round(d * SR))
    if loop:
        most = max(1, int(round(d * per_second)))
        k = np.arange(1, most + 1)
        t = np.arange(n) / n
        y = np.zeros(n)
        for i in k:
            y += np.sin(TAU * (i * t + rand())) * rng.normal(1, 0.3) / np.sqrt(1 + (i / most * 1.5) ** 2)
    else:
        m = max(4, int(d * per_second) + 4)
        y = CubicSpline(np.arange(m), rng.normal(size=m))(np.linspace(1, m - 2, n))
    y = y - y.min()
    return y / max(y.max(), 1e-9)


def noise(d, shape, loop=False):
    """noise whose spectrum moves: shape(t, f) gives the loudness of every pitch at every moment. Short sounds get short steps"""
    hop = HOP if loop or d > 1.3 else HOP // 4
    n = loop_length(d) if loop else (int(round(d * SR)) // hop + 5) * hop
    win = np.hanning(4 * hop + 1)[:-1]
    frames = n // hop
    x = rng.normal(size=n)
    at = (np.arange(frames)[:, None] * hop + np.arange(4 * hop)) % n
    f = np.fft.rfftfreq(4 * hop, 1 / SR)
    t = (np.arange(frames) * hop + (2 * hop if loop else 0)) / SR
    out = np.zeros(n)
    for a in range(0, frames, 400):
        i = at[a:a + 400]
        s = np.fft.rfft(x[i] * win, axis=1) * shape(t[a:a + 400, None], f[None, :])
        np.add.at(out, i, np.fft.irfft(s, axis=1) * win / 1.5)
    return out if loop else out[2 * hop:][:int(round(d * SR))]


def grains(d, count, make, loop=False, when=None, stereo=False):
    """many small things: make(i) returns (signal, gain, pan)"""
    n = loop_length(d) if loop else int(round(d * SR))
    out = np.zeros((n, 2) if stereo else n)
    at = when if when is not None else np.sort(rand(0, n / SR, count))
    for i, t in enumerate(at):
        x, g, p = make(i)
        put(out, t, pan(x, p) if stereo else x, g, loop)
    return out


def bubble(f, t60, rise=0.6, gain=1.0):
    """one drop closing under water: a short tone that slides up"""
    t = times(min(t60 * 1.2, 0.5))
    k = t / t60
    return np.sin(TAU * f * (t + rise * t60 * k * k * 0.5)) * 10 ** (-3 * k) * np.clip(t / 0.0012, 0, 1) * gain


def tick(d, f, width=0.35):
    """a crumb of noise around one pitch"""
    n = max(32, int(round(d * SR)))
    x = rng.normal(size=n + 256)
    x = band(x, f * 2 ** -width, f * 2 ** width)[256:]
    return x * np.exp(-5 * np.arange(n) / n) * np.clip(np.arange(n) / 24, 0, 1)


# ---------------------------------------------------------------- things that ring

def ring(d, f0, ratios, gains, t60s, split=0.0, attack=0.0015, bend=None):
    """a struck body: each partial has its own loudness and decay. split makes pairs that beat, in hertz at the lowest"""
    t = times(d)
    out = np.zeros(len(t))
    slow = None if bend is None else TAU * np.cumsum(f0 * 2 ** (bend(t) / 12)) / SR
    for r, g, t60 in zip(ratios, gains, t60s):
        f = f0 * r
        if f > 17000 or g == 0:
            continue
        m = min(len(t), int(t60 * 1.3 * SR))
        e = 10 ** (-3 * t[:m] / t60)
        start = rand(0, TAU) * (split > 0)                 # both of a pair start together, or the note would begin at half strength
        for s, share in ((-split, 0.55), (split, 0.45)) if split else ((0, 1),):
            w = TAU * (f + s * (0.6 + 0.4 * r)) * t[:m] if slow is None else slow[:m] * r
            out[:m] += np.sin(w + start) * e * g * share
    a = max(2, int(attack * SR))
    out[:a] *= np.sin(np.linspace(0, np.pi / 2, a)) ** 2
    return ends(out, 0.0002, min(0.05, d * 0.2))


BAR = (1, 2.756, 5.404, 8.933, 13.34)
TINE = (1, 2.0, 3.01, 6.27, 9.2, 17.5)
GLASS = (1, 2.32, 4.25, 6.63, 9.38)
TEMPLE = (0.5, 1, 1.19, 1.51, 2.0, 2.66, 3.34, 4.12, 5.3)
SKIN = (1, 1.594, 2.136, 2.296, 2.653, 2.918, 3.156, 3.5)


def struck(kind, midi, d=None, vel=0.8):
    """bells of all sizes, at unit loudness"""
    f = float(hz(midi))
    k = (523 / f) ** 0.5                                   # small ones die sooner
    v = 0.35 + vel
    if kind == "music_box":
        x = ring(d or 3.2 * k, f, TINE, (1, 0.14, 0.09, 0.26 * v, 0.09 * v, 0.03 * v),
                 np.array((2.6, 1.6, 1.0, 0.5, 0.25, 0.1)) * k, 0.25, 0.0008)
        click = ring(0.05, 1900, (1, 1.7, 2.6), (0.5, 0.4, 0.2), (0.02, 0.015, 0.01))
        put(x, 0, click, 0.05 * v)
    elif kind == "celesta":
        x = ring(d or 3.0 * k, f, (1, 2.0, 2.756, 4.0, 5.4), (1, 0.16, 0.07 * v, 0.16 * v, 0.05 * v),
                 np.array((2.4, 1.2, 0.6, 0.45, 0.2)) * k, 0.18, 0.003)
    elif kind == "glass":
        x = ring(d or 4.0 * k, f, GLASS, (1, 0.34 * v, 0.17 * v, 0.07 * v, 0.03 * v),
                 np.array((3.6, 2.2, 1.2, 0.7, 0.4)) * k, 0.7, 0.002)
    elif kind == "chime":
        x = ring(d or 4.5 * k, f, BAR, (1, 0.30 * v, 0.13 * v, 0.05 * v, 0.02 * v),
                 np.array((4.2, 2.4, 1.0, 0.5, 0.3)) * k, 0.35, 0.0015)
    elif kind == "bell":
        x = ring(d or 7.0 * k, f, TEMPLE, (0.45, 1, 0.42, 0.22, 0.42 * v, 0.24 * v, 0.15 * v, 0.09 * v, 0.05 * v),
                 np.array((7.5, 5.5, 4.0, 2.8, 2.6, 1.5, 1.0, 0.7, 0.4)) * k, 0.5, 0.003)
        put(x, 0, tick(0.04, 1500, 0.8), 0.12 * v)
    else:                                                  # drum of wood or steel with a singing tongue
        x = ring(d or 2.2 * k, f, (1, 2.0, 3.0, 4.6), (1, 0.32 * v, 0.12 * v, 0.03), np.array((1.8, 1.1, 0.6, 0.2)) * k, 0.3, 0.004)
        put(x, 0, low(tick(0.06, 320, 0.9), 900), 0.35 * v)
    return x


def skin(f0, d, t60, vel=0.8, drop=1.2, bright=1.0, slap=0.3):
    """a drum: a skin that is tightest when it is struck"""
    v = 0.3 + vel
    n = np.arange(len(SKIN))
    x = ring(d, f0, SKIN, (1, *(0.55 * bright * v * np.exp(-0.35 * n[1:]))), t60 / (1 + 0.55 * n), 0, 0.003,
             lambda t: drop * v * np.exp(-t / 0.05))
    hit = tick(0.05, 900 * bright, 1.2)
    put(x, 0, low(hit, 2600 * bright), slap * v)
    return x


# ---------------------------------------------------------------- strings

STRINGS = {   # pluck place, inharmonicity, softness of the finger, slow decay s, body hills (hz, octaves, gain), knock
    "koto":   dict(at=0.12, stiff=6e-5, soft=3300, t60=3.8, damp=3200, body=((230, 0.35, 1.0), (520, 0.4, 0.9), (1500, 0.7, 0.5)), knock=0.10),
    "guqin":  dict(at=0.19, stiff=3e-5, soft=2300, t60=7.0, damp=2200, body=((150, 0.5, 0.7), (330, 0.45, 0.8), (900, 0.7, 0.6)), knock=0.07),
    "fanyin": dict(at=0.33, stiff=2e-5, soft=1500, t60=4.5, damp=2200, body=((400, 0.8, 0.7),), knock=0.03),
    "pipa":   dict(at=0.10, stiff=9e-5, soft=3000, t60=1.7, damp=2500, body=((420, 0.4, 1.2), (950, 0.45, 0.8), (2300, 0.5, 0.4)), knock=0.15),
    "oud":    dict(at=0.16, stiff=5e-5, soft=2900, t60=2.4, damp=2500, body=((190, 0.45, 0.8), (400, 0.4, 1.0), (1200, 0.7, 0.7)), knock=0.16),
    "bass":   dict(at=0.24, stiff=2e-5, soft=600, t60=3.5, damp=900, body=((100, 0.6, 0.9),), knock=0.08),
}
_plucked = {}


def pluck(kind, midi, d=None, vel=0.7, bend=None):
    """a plucked string. bend(t) in semitones: slides, vibrato, a press behind the bridge. Two ways of swinging that
    drift apart and die at different speeds, which is what makes a string sound like a string"""
    key = (kind, round(float(midi), 2), d, round(vel, 1))
    if bend is None and key in _plucked:
        return _plucked[key] * rand(0.94, 1.03)
    s = STRINGS[kind]
    f0 = float(hz(midi))
    t60 = s["t60"] * (196 / f0) ** 0.45
    d = d or min(t60 * 1.05, 9.0)
    t = times(d)
    move = np.zeros(len(t)) if bend is None else bend(t)
    phase = TAU * np.cumsum(f0 * 2 ** (move / 12)) / SR
    out = np.zeros(len(t))
    place = s["at"] * rand(0.92, 1.08)
    soft = s["soft"] * (0.45 + 1.1 * vel) * (1 + f0 / 1400)
    n = 1
    while True:
        f = f0 * n * np.sqrt(1 + s["stiff"] * n * n)
        if f > 14000 or n > 70:
            break
        g = abs(np.sin(np.pi * n * place)) / n ** 0.9 * np.exp(-(f - f0) / soft)
        if kind == "fanyin":
            g *= (1, 0.35, 0.10, 0.12, 0.03, 0.02)[n - 1] if n < 7 else 0
        for hill, wide, much in s["body"]:
            g *= 1 + much * bump(f, hill, wide)
        life = t60 / (1 + (f / s["damp"]) ** 1.25)
        if g > 2e-4:
            for share, longer, off in ((0.8, 0.62, 1.0), (0.32, 1.5, 1 + rand(1, 4) * 1.6e-4)):
                m = min(len(t), int(life * longer * 1.25 * SR))
                out[:m] += np.sin(phase[:m] * (f / f0) * off + rand(0, 0.6)) * 10 ** (-3 * t[:m] / (life * longer)) * g * share
        n += 1
    a = int((0.0009 if kind in ("koto", "pipa") else 0.0022) * SR)
    out[:a] *= np.linspace(0, 1, a)
    if s["knock"]:
        b = s["body"][0][0]
        put(out, 0, ring(0.16, b, (1, 1.8, 2.9), (1, 0.6, 0.35), (0.11, 0.07, 0.05)), s["knock"] * vel)
        put(out, 0, tick(0.012, 2400 if kind in ("koto", "pipa") else 1300, 0.9), s["knock"] * 0.6 * vel)
    out = ends(out * vel ** 0.8 * 0.8, 0.0001, min(0.3, d * 0.3))
    if bend is None:
        _plucked[key] = out
    return out


def slide(start, after=0.12, takes=0.18, to=0.0):
    """begins start semitones away and glides to its note"""
    return lambda t: to + (start - to) * (1 - smooth((t - after) / takes))


def smooth(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def sway(depth, speed=5.0, after=0.35):
    """vibrato that comes in once the note is standing, and tires"""
    return lambda t: depth * smooth((t - after) / 0.4) * np.exp(-0.35 * t) * np.sin(TAU * speed * (t - after))


# ---------------------------------------------------------------- breath

FLUTES = {   # loudness of the harmonics at full breath, breath noise, vibrato speed and depth
    "xiao":       dict(harm=(1, 0.22, 0.16, 0.045, 0.03, 0.012), air=0.10, speed=4.4, depth=0.16, lag=0.055),
    "shakuhachi": dict(harm=(1, 0.48, 0.30, 0.12, 0.09, 0.04, 0.02), air=0.19, speed=4.9, depth=0.26, lag=0.04),
    "ney":        dict(harm=(1, 0.60, 0.34, 0.20, 0.09, 0.05, 0.02), air=0.26, speed=5.3, depth=0.20, lag=0.045),
}


def flute(kind, notes, tail=0.5):
    """one breath or several: notes are (start, length, midi, loudness, scoop) in seconds. Notes that touch are slurred"""
    s = FLUTES[kind]
    d = max(n[0] + n[1] for n in notes) + tail
    t = times(d)
    pitch = np.full(len(t), float(notes[0][2]))
    loud = np.zeros(len(t))
    hold = np.zeros(len(t))
    chiff = np.zeros(len(t))
    scoop = np.zeros(len(t))
    for i, (at, long, midi, vel, off) in enumerate(notes):
        a = int(at * SR)
        b = int((at + long) * SR)
        pitch[a:] = midi
        u = np.linspace(0, 1, b - a, endpoint=False)
        joined = i > 0 and at - (notes[i - 1][0] + notes[i - 1][1]) < 0.06
        shape = 0.72 + 0.28 * np.sin(np.pi * u ** 0.8)
        if not (i + 1 < len(notes) and notes[i + 1][0] - at - long < 0.06):
            shape *= 1 - 0.75 * smooth((u - 0.55) / 0.45)
        loud[a:b] = vel * shape
        hold[a:b] = smooth((t[a:b] - at - 0.4) / 0.7)
        k = t[a:] - at
        chiff[a:] += np.exp(-k / 0.05) * vel * (0.25 if joined else 1.0)
        scoop[a:] += off * np.exp(-k / 0.07)
    pitch = rounded(pitch, 0.016) + scoop
    loud = rounded(loud, s["lag"] * 0.5)
    hold = rounded(hold, 0.05)
    wobble = np.cumsum(TAU * s["speed"] * (0.9 + 0.2 * drift(d, 1.5)) / SR)
    vib = np.sin(wobble) * hold
    f = hz(pitch + s["depth"] * vib + 0.10 * (drift(d, 3) - 0.5))
    phase = TAU * np.cumsum(f) / SR
    a = np.maximum(loud * (1 + 0.16 * vib + 0.10 * (drift(d, 6) - 0.5)), 0)
    out = np.zeros(len(t))
    for k, g in enumerate(s["harm"]):
        narrow = low(rng.normal(size=len(t)), 45 + 20 * k, 1) * 9
        out += np.sin(phase * (k + 1)) * g * a ** (1 + 0.45 * k) * (1 + 0.10 * narrow) * (f * (k + 1) < 15000)
        out += np.sin(phase * (k + 1) + 1.0) * low(rng.normal(size=len(t)), 160, 1) * 5 * g * s["air"] * a
    air = band(rng.normal(size=len(t)), 700, 5200, 1)
    hiss = band(rng.normal(size=len(t)), 1800, 7000, 1)
    out += (air * a ** 1.3 * 0.35 + (air + hiss) * chiff * 0.22) * s["air"]
    return ends(high(out, 120), 0.004, 0.08)


# ---------------------------------------------------------------- voices and pads

def voice(d, f0, formants, gain, rough=0.0, breath=0.0, tilt=1.1, jitter=0.004):
    """a throat: f0 is a curve in hertz, formants are (curve or number in hertz, octaves, gain)"""
    n = int(round(d * SR))
    f0 = np.broadcast_to(f0, n) * (1 + jitter * (drift(d, 18) - 0.5) * 2)
    phase = TAU * np.cumsum(f0) / SR
    if rough:
        phase = phase + rough * np.sin(phase * 0.5) + rough * 0.7 * (drift(d, 60) - 0.5)
    out = np.zeros(n)
    top = int(min(60, 15000 / max(f0.min(), 20)))
    for k in range(1, top + 1):
        f = f0 * k
        g = sum(much * bump(f, np.broadcast_to(c, n), wide) for c, wide, much in formants)
        out += np.sin(phase * k + 0.7 * k) * g * k ** -tilt * (f < 15000)
    if breath:
        x = noise(d, lambda t, f: sum(m * bump(f, np.interp(t, times(d)[::64], np.broadcast_to(c, n)[::64]), w)
                                      for c, w, m in formants))
        out += x * breath
    return ends(out * gain, 0.01, 0.03)


_tables = {}
PADS = {
    "warm":    lambda f, n: n ** -1.7 * np.exp(-f / 900),
    "strings": lambda f, n: n ** -1.05 * np.exp(-f / 2300) * (0.6 + 0.8 * bump(f, 420, 0.8) + 0.4 * bump(f, 1100, 0.6)),
    "oo":      lambda f, n: n ** -0.7 * (bump(f, 340, 0.5) + 0.30 * bump(f, 850, 0.4) + 0.05 * bump(f, 2600, 0.4)),
    "ah":      lambda f, n: n ** -0.7 * (bump(f, 620, 0.5) + 0.62 * bump(f, 1100, 0.32) + 0.16 * bump(f, 2700, 0.3) + 0.3 * bump(f, 260, 0.6)),
    "horn":    lambda f, n: n ** -0.8 * np.exp(-f / 700) * (0.5 + bump(f, 450, 0.7)),
    "glass":   lambda f, n: np.where(np.isin(n, (1, 2, 4)), n ** -1.9, 0) + np.where(n == 3, 0.05, 0),
}
WIDE = {"warm": 22, "strings": 26, "oo": 30, "ah": 32, "horn": 14, "glass": 7}


def _table(kind, midi):
    """six seconds of many players on one note: every harmonic is a small hill of random phases, so it never beats like a synth"""
    key = (kind, round(float(midi), 2))
    if key not in _tables:
        n = 1 << 18
        f0 = float(hz(midi))
        f = np.fft.rfftfreq(n, 1 / SR)
        g = np.zeros(len(f))
        for k in range(1, int(min(64, 12000 / f0)) + 1):
            fk = f0 * k
            w = max((2 ** (WIDE[kind] / 1200) - 1) * fk ** 0.85 * f0 ** 0.15, 0.25)
            a = float(PADS[kind](np.float64(fk), k))
            if a < 1e-4:
                continue
            i0, i1 = np.searchsorted(f, (fk - 5 * w, fk + 5 * w))
            g[i0:i1] += a * np.exp(-0.5 * ((f[i0:i1] - fk) / w) ** 2) / np.sqrt(w)
            g[int(round(fk / f[1]))] += a * 2.6 / np.sqrt(f[1]) * np.exp(-fk / 420)      # low notes stand on one steady player
        s = g[:, None] * np.exp(1j * rand(0, TAU, (len(f), 2)))
        s[:, 1] = 0.35 * s[:, 0] + 0.93 * s[:, 1]
        x = np.fft.irfft(s, n, axis=0)
        _tables[key] = x / np.sqrt((x ** 2).mean()) * 0.2
    return _tables[key]


def pad(kind, midi, d, up=1.5, down=2.0, bright=None):
    """one long note of an ensemble, stereo. bright: a second kind that opens as the note swells"""
    n = int(round(d * SR))
    at = (np.arange(n) + int(rand(0, 1 << 18))) % (1 << 18)
    e = swell(d, up, down, 1.3)[:, None]
    x = _table(kind, midi)[at]
    if bright:
        k = 0.6 * e ** 2
        x = x * (1 - k) + _table(bright, midi)[at] * k
    return x * e


def bowed_glass(midi, d, up=0.9, down=1.4):
    """a wet finger on the rim"""
    f = float(hz(midi))
    t = times(d)
    e = swell(d, up, down, 1.6)
    out = np.zeros((len(t), 2))
    for r, g in ((1, 1), (2.0, 0.06), (2.32, 0.035), (4.25, 0.012)):
        for side in (0, 1):
            w = TAU * f * r * t + 0.8 * np.sin(TAU * rand(0.15, 0.4) * t + rand(0, TAU)) + rand(0, TAU)
            out[:, side] += np.sin(w) * g
    out *= (e * (1 + 0.13 * np.sin(TAU * rand(3.2, 4.6) * t) * smooth(t / 1.5)))[:, None]
    rub = band(rng.normal(size=len(t)), f * 0.97, f * 1.03, 1) * e
    return out * 0.5 + rub[:, None] * 0.5


# ---------------------------------------------------------------- rooms

ROOMS = {   # seconds to fade: low, middle, high; how it builds up; silence before it; how much treble is left
    "air":    (0.5, 0.6, 0.35, 0.010, 0.004, 0.5),
    "room":   (0.8, 0.9, 0.5, 0.006, 0.003, 0.6),
    "hall":   (2.6, 2.9, 1.3, 0.035, 0.018, 0.55),
    "valley": (4.0, 4.4, 1.5, 0.080, 0.045, 0.40),
    "cave":   (4.6, 3.2, 0.9, 0.030, 0.012, 0.32),
    "sky":    (6.0, 6.8, 2.6, 0.120, 0.030, 0.50),
}
_irs = {}


def room(name):
    """the answer of a space to one click, left and right"""
    if name not in _irs:
        global rng
        keep, rng = rng, np.random.default_rng(zlib.crc32(name.encode()))
        lo, mid, hi, build, wait, treble = ROOMS[name]
        d = max(lo, mid) * 1.05

        def shape(t, f):
            life = np.where(f < 500, lo + (mid - lo) * np.clip(np.log2(np.maximum(f, 60) / 60) / 3, 0, 1),
                            mid + (hi - mid) * np.clip(np.log2(np.maximum(f, 500) / 500) / 4, 0, 1))
            return 10 ** (-3 * t / life) * (1 - np.exp(-t / build)) * f / (f + 90) / (1 + (f / 2500) ** (2 * (1 - treble)))

        x = np.stack([noise(d, shape), noise(d, shape)], 1)
        early = np.zeros_like(x)
        for i in range(14):
            early[int((0.004 + 0.075 * rand() ** 1.3) * SR * (0.4 + build * 12)), i % 2] += rand(0.3, 1) * (-1) ** (i // 2)
        early = low(early, 5000 * treble + 1500, 1) * np.abs(x).max() * 0.7
        x = np.concatenate([np.zeros((int(wait * SR), 2)), x + early])
        _irs[name] = x / np.sqrt((x ** 2).sum(0).mean())
        rng = keep
    return _irs[name]


def reverb(x, name, wet=0.3, loop=False, tail=True, dry=1.0):
    """puts a sound in a room, stereo out. Loops wrap their echo round to the start"""
    ir = room(name)
    if x.ndim == 1:
        x = np.stack([x, x], 1) * 0.75
    y = signal.fftconvolve(x, ir, axes=0)
    n = len(x)
    if loop:
        w = np.zeros_like(x)
        for a in range(0, len(y), n):
            part = y[a:a + n]
            w[:len(part)] += part
        return x * dry + w * wet
    if not tail:
        return x * dry + ends(y[:n], 0.0001, min(0.4, n / SR * 0.3)) * wet
    y *= wet
    y[:n] += x * dry
    return ends(y, 0.0001, 0.5)


def mono(x):
    return x if x.ndim == 1 else x.mean(1)


# ---------------------------------------------------------------- loudness and files

def weigh(x):
    """as the ear weighs it: less for the low, more for the bright (BS.1770)"""
    out = x
    for f0, q, g in ((1681.974, 0.7071752, 3.99984), (38.13547, 0.5003270, None)):
        k = np.tan(np.pi * f0 / SR)
        a0 = 1 + k / q + k * k
        if g is None:
            b = np.array([1.0, -2.0, 1.0])
        else:
            vh = 10 ** (g / 20)
            vb = vh ** 0.4996667741545416
            b = np.array([vh + vb * k / q + k * k, 2 * (k * k - vh), vh - vb * k / q + k * k]) / a0
        a = np.array([1, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0])
        out = signal.lfilter(b, a, out, axis=0)
    return out


def loudness(x, momentary=False):
    """LUFS: over the whole with its silences left out, or the loudest 0.4 s"""
    y = weigh(x if x.ndim == 2 else x[:, None])
    if len(y) < 0.4 * SR:
        y = np.concatenate([y, np.zeros((int(round(0.4 * SR)) - len(y), y.shape[1]))])
    power = np.concatenate([[0], np.cumsum((y ** 2).sum(1))])
    n, hop = int(round(0.4 * SR)), int(round(0.1 * SR))
    a = np.arange(0, len(y) - n + 1, hop)
    z = (power[a + n] - power[a]) / n + 1e-12
    if momentary:
        return -0.691 + 10 * np.log10(z.max())
    z = z[z > 10 ** ((-70 + 0.691) / 10)]
    z = z[z > z.mean() * 0.1] if len(z) else np.array([1e-12])
    return -0.691 + 10 * np.log10(z.mean())


def limit(x, ceiling=-1.6, loop=False):
    """turns loud moments down before they arrive, so nothing is ever cut off"""
    c = float(db(ceiling))
    peak = np.abs(x) if x.ndim == 1 else np.abs(x).max(1)
    if peak.max() <= c:
        return x
    w = int(round(0.006 * SR)) * 2 + 1
    mode = "wrap" if loop else "nearest"
    g = np.minimum(1, c / np.maximum(maximum_filter1d(peak, w * 2 + 1, mode=mode), 1e-9))
    g = uniform_filter1d(uniform_filter1d(g, w, mode=mode), w, mode=mode)
    return x * (g if x.ndim == 1 else g[:, None])


def trimmed(x, floor=-62):
    """without the part of the tail nobody hears"""
    peak = np.abs(x) if x.ndim == 1 else np.abs(x).max(1)
    last = np.nonzero(peak > peak.max() * db(floor))[0][-1]
    return ends(x[:last + 1], 0.0001, min(0.25, last / SR * 0.15))


def save(name, x, lufs, momentary=True, loop=False, quality=3.0):
    """to its loudness, under -1 dB, into sound/<name>.ogg"""
    x = high(x, 28, 2, loop)
    x = x - x.mean(0) if loop else trimmed(x)
    for _ in range(2):
        x = limit(x * db(lufs - loudness(x, momentary)), loop=loop)
    path = os.path.join(SOUND, name + ".ogg")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    channels = 1 if x.ndim == 1 else 2
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", str(channels), "-i", "-", "-map_metadata", "-1",
                    "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", str(quality), "-f", "ogg", path + ".new"],
                   input=x.astype("<f4").tobytes(), check=True)
    os.replace(path + ".new", path)
    return x


def load(name):
    """a finished sound back from disk, as the game will hear it"""
    path = name if os.path.isabs(name) else os.path.join(SOUND, name + ".ogg")
    channels = int(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "stream=channels", "-of", "csv=p=0", path],
                                  capture_output=True, text=True, check=True).stdout.strip())
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-"], capture_output=True, check=True).stdout
    x = np.frombuffer(raw, "<f4").astype(float)
    return x.reshape(-1, 2) if channels == 2 else x
