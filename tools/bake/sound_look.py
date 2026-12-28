"""Looks at finished sounds, since the maker cannot hear them.

  python3 tools/bake/sound_look.py                       a table: length, loudness, peak, middle of the spectrum, sub-bass, whistling, seam
  python3 tools/bake/sound_look.py sheet.png name...     waveform over spectrogram (40 Hz to 16 kHz, 80 dB deep) for each name"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import signal

from sound_kit import SOUND, SR, db, load, loudness, mono

LOOPS = set("""glide boat_water gears updraft hush waves wind wind_high leaves rain river waterfall crickets cicadas night_birds
fire snowfall sandfall clockwork stars cave""".split())


def spectrum(x):
    f, p = signal.welch(mono(x), SR, nperseg=min(8192, len(x)))
    return f, p + 1e-16


def whistle(f, p):
    """how far the sharpest line above 2 kHz stands over what is around it, in dB, weighed by how much of the sound it is"""
    k = (f > 2000) & (f < 14000)
    q = p[k]
    around = signal.medfilt(q, 41)
    i = np.argmax(q / (around + 1e-13))
    return 10 * np.log10(q[i] / (around[i] + 1e-13)) if q[i] > 0.02 * p.max() else 0.0


def seam(x):
    """the step from the last sample to the first against the usual step"""
    y = mono(x)
    usual = np.abs(np.diff(y)).mean() + 1e-9
    a = np.concatenate([y[-2048:], y[:2048]])
    e = np.sqrt(np.convolve(a ** 2, np.ones(256) / 256, "valid"))
    return abs(y[0] - y[-1]) / usual, 20 * np.log10((e.max() + 1e-9) / (e.min() + 1e-9))


def table():
    total = 0
    print(f"{'name':24}{'sec':>7}{'LUFS':>7}{'moment':>7}{'peak':>7}{'centre':>7}{'<40Hz%':>7}{'line':>6}{'kB':>6}  seam")
    names = [os.path.relpath(os.path.join(d, f), SOUND)[:-4] for d, _, fs in os.walk(SOUND) for f in fs if f.endswith(".ogg")]
    for n in sorted(names):
        x = load(n)
        f, p = spectrum(x)
        size = os.path.getsize(os.path.join(SOUND, n + ".ogg"))
        total += size
        loop = n in LOOPS or n.startswith("music/") and n != "music/ascent"
        s = "%.1f x, %.1f dB" % seam(x) if loop else ""
        print(f"{n:24}{len(x) / SR:7.2f}{loudness(x):7.1f}{loudness(x, True):7.1f}{20 * np.log10(np.abs(x).max() + 1e-9):7.1f}"
              f"{(f * p).sum() / p.sum():7.0f}{100 * p[f < 40].sum() / p.sum():7.1f}{whistle(f, p):6.0f}{size / 1000:6.0f}  {s}")
    print(f"{total / 1e6:.1f} MB")


def picture(x, w=520, h=230):
    y = mono(x)
    img = np.zeros((h + 50, w, 3))
    edges = np.linspace(0, len(y), w + 1).astype(int)
    for i in range(w):
        part = y[edges[i]:edges[i + 1] + 1]
        a, b = 25 - part.max() * 24, 25 - part.min() * 24
        img[int(a):int(b) + 1, i] = (0.55, 0.75, 0.8)
    n = 2048 if len(y) < 3 * SR else 4096
    pad = np.concatenate([np.zeros(n // 2), y, np.zeros(n // 2)])
    at = np.linspace(0, len(y) - 1, w).astype(int)
    win = np.hanning(n)
    s = np.abs(np.fft.rfft(pad[at[:, None] + np.arange(n)] * win, axis=1)) / win.sum() * 2
    f = np.geomspace(16000, 40, h)
    k = f * n / SR
    i0 = np.floor(k).astype(int)
    m = s[:, i0] * (1 - (k - i0)) + s[:, i0 + 1] * (k - i0)
    v = np.clip((20 * np.log10(m.T + 1e-9) + 95) / 80, 0, 1)
    img[50:] = np.stack([np.clip(v * 1.9 - 0.45, 0, 1), np.clip(v * 1.7 - 0.75, 0, 1) + 0.1 * v, np.clip(np.sin(v * 2.4), 0, 1) * 0.75], 2)
    im = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    for mark in (100, 1000, 4000, 10000):
        yy = 50 + int(np.argmin(np.abs(f - mark)))
        d.line([(0, yy), (6, yy)], fill=(255, 255, 255))
        d.text((9, yy - 6), str(mark), fill=(150, 150, 150))
    return im


def sheet(out, names):
    """music gets the whole width"""
    columns = 1 if names[0].startswith("music/") else 3
    pics = [picture(load(n), 1576 if columns == 1 else 520) for n in names]
    w, h = pics[0].size
    rows = -(-len(pics) // columns)
    im = Image.new("RGB", (columns * (w + 8), rows * (h + 22)), (30, 30, 30))
    d = ImageDraw.Draw(im)
    for i, (n, p) in enumerate(zip(names, pics)):
        x, y = i % columns * (w + 8), i // columns * (h + 22)
        d.text((x + 4, y + 3), f"{n}   {len(load(n)) / SR:.2f} s", fill=(235, 225, 205))
        im.paste(p, (x, y + 16))
    im.save(out)


if __name__ == "__main__":
    sheet(sys.argv[1], sys.argv[2:]) if len(sys.argv) > 2 else table()
