"""The music of the nest: ten pieces that share four notes.

The motif is 1 5 4 8, a door opening upward: D A G D. Turned round, 8 4 5 1, it leads back in. It fits the scale of every
world, so each one can say it in its own voice: koto by the sea, seven strings in the mist, a lute over a drum, a music box
in the snow, a single brush stroke of sound, and at the end all of them.

  python3 tools/bake/music.py [name...]        into sound/music/, with how loud each player is

Written as text: "D4:1.5 A4:.5 -:1" is note:beats, - a rest. Marks anywhere in it: ~ trembles, / slides up into it,
\\ falls into it, ' a harmonic, ! loud, ? soft."""
import sys
from multiprocessing import Pool

import sound_kit as kit
from sound_kit import *
from sound_air import ALL as AIR
from sound_air import curve

MARKS = "~/\\'!?"
STEP = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def midi(name):
    n = STEP[name[0]] + (name[1:2] == "#") - (name[1:2] == "b")
    return n + 12 * (int(name[-1]) + 1)


def notes(text):
    """(beat, length, midi, marks) for every note"""
    out, at = [], 0.0
    for word in text.replace("|", " ").split():
        marks = "".join(c for c in word if c in MARKS)
        name, _, long = "".join(c for c in word if c not in MARKS).partition(":")
        long = float(long or 1)
        if name != "-":
            out.append((at, long, midi(name), marks))
        at += long
    return out


def chord(text):
    return [midi(n) for n in text.split()]


class Score:
    """a sheet of music that ends where it began"""

    def __init__(self, beats, bpm, space, loop=True, leans=(), wet=0.5):
        grid = np.linspace(0, beats, int(beats * 24) + 1)
        pace = np.ones(len(grid))
        for beat, much, wide in leans:                       # the time a player takes at the end of a phrase
            pace -= much * np.exp(-((grid - beat) / wide) ** 2)
        secs = np.concatenate([[0], np.cumsum(np.diff(grid) * 60 / bpm / pace[:-1])])
        self.n = loop_length(secs[-1])
        self.d = self.n / SR
        self.grid, self.secs = grid, secs * self.d / secs[-1]
        self.beats, self.loop, self.space, self.wet = beats, loop, space, wet
        self.dry, self.echo = np.zeros((self.n, 2)), np.zeros((self.n, 2))
        self.power = {}

    def at(self, beat):
        turns, beat = divmod(beat, self.beats) if self.loop else (0, beat)
        return turns * self.d + np.interp(beat, self.grid, self.secs)

    def add(self, who, when, x, gain, side=0.0, wet=1.0):
        """when in seconds"""
        if x.ndim == 1:
            x = pan(x, side)
        put(self.dry, when, x, gain, self.loop)
        put(self.echo, when, x, gain * wet, self.loop)
        self.power[who] = self.power.get(who, 0) + (kit.weigh(x) ** 2).sum() * gain ** 2

    def human(self):
        return kit.rng.normal() * 0.009

    def strings(self, kind, beat, text, gain=0.5, vel=0.6, side=0.0, wet=0.8, up=0, twin=None):
        """plucked notes that ring on. twin: a second string a hair away, like a lute's double courses"""
        for at, long, m, marks in notes(text):
            t0 = self.at(beat + at)
            v = np.clip(vel + 0.22 * ("!" in marks) - 0.22 * ("?" in marks) + rand(-0.06, 0.06) + 0.05 * (at % 4 == 0), 0.15, 1)
            bends = []
            if "/" in marks:
                bends.append(slide(-2 if kind != "guqin" else -rand(2, 3), 0.10, 0.20 if kind == "guqin" else 0.13))
            if "\\" in marks:
                bends.append(slide(2, 0.12, 0.22))
            if "~" in marks:
                bends.append(sway(0.30 if kind == "guqin" else 0.22, 4.6 if kind == "guqin" else 5.4))
            bend = (lambda t, b=tuple(bends): sum(f(t) for f in b)) if bends else None
            x = pluck("fanyin" if "'" in marks else kind, m + up, None, v, bend)
            self.add(kind, t0 + max(self.human(), -t0), x, gain, side, wet)
            if twin:
                self.add(kind, t0 + 0.011, pluck(kind, m + up + 0.045, None, v * 0.8, bend), gain * twin, side + 0.1, wet)

    def bells(self, kind, beat, text, gain=0.4, vel=0.5, side=0.0, wet=0.9, up=0):
        for at, long, m, marks in notes(text):
            v = np.clip(vel + 0.2 * ("!" in marks) - 0.2 * ("?" in marks) + rand(-0.06, 0.06), 0.1, 1)
            self.add(kind, self.at(beat + at) + max(self.human() * 0.6, 0), struck(kind, m + up, None, v), gain * v * 1.6, side, wet)

    def breath(self, kind, beat, text, gain=0.16, vel=0.7, side=0.15, wet=1.0, up=0):
        """a line of flute, phrase by phrase"""
        line_, at0 = [], self.at(beat)
        for at, long, m, marks in notes(text):
            a, b = self.at(beat + at), self.at(beat + at + long)
            v = vel + 0.2 * ("!" in marks) - 0.25 * ("?" in marks) + rand(-0.04, 0.04)
            line_.append((a - at0 + 0.02, b - a, m + up, v, -1.2 if "/" in marks else -0.35))
        self.add(kind, at0, flute(kind, line_, 0.6), gain, side, wet)

    def pads(self, beat, text, each, kind="warm", gain=0.10, bright=None, up=1.6, down=2.6, over=0.5, wet=0.7):
        """chords, one for each `each` beats; - holds silence. Low notes a little louder"""
        for i, c in enumerate(text.split("|")):
            for m in chord(c) if c.strip() != "-" else ():
                a, b = self.at(beat + i * each), self.at(beat + (i + 1) * each)
                d = b - a + min(up, down) * over + 0.6
                self.add(kind, a, pad(kind, m, d, min(up, d * 0.4), min(down, d * 0.5), bright),
                         gain * rand(0.9, 1.1) * (1.25 - 0.006 * m), 0, wet)

    def rims(self, beat, text, gain=0.12, side=0.0, up=0, over=1.0):
        """bowed glass"""
        for at, long, m, marks in notes(text):
            a, b = self.at(beat + at), self.at(beat + at + long)
            self.add("rims", a, bowed_glass(m + up, b - a + over, min(1.2, (b - a) * 0.5), over + 0.5 * min(1.5, b - a)), gain, side)

    def run(self, kind, beat, low_, high_, scale, seconds, gain=0.2, vel=0.4, side=0.0, down=False):
        """a hand drawn across the strings"""
        tones = [m for m in range(low_, high_ + 1) if m % 12 in scale]
        tones = tones[::-1] if down else tones
        for k, m in enumerate(tones):
            u = k / len(tones)
            self.add(kind, self.at(beat) + seconds * u ** 0.85, pluck(kind, m, None, round(vel * (0.6 + 0.6 * u), 1)), gain, side + 0.5 * (u - 0.5), 1.0)

    def drum(self, beat, text, each, hits, gain=0.6, side=0.0, wet=0.6):
        """one letter for each `each` beats, . for a rest; hits: letter -> function(loudness) giving the sound. Capitals are strong"""
        for i, c in enumerate(text.replace(" ", "")):
            if c != ".":
                v = (0.9 if c.isupper() else 0.5) * rand(0.88, 1.08)
                self.add("drums", self.at(beat + i * each) + abs(self.human()), hits[c.lower()](v), gain * v, side + rand(-0.05, 0.05), wet)

    def air(self, name, gain):
        """weather under the music"""
        x = AIR[name][0](self.d)[:self.n]
        self.add("air", 0, x / np.sqrt((x ** 2).mean()) * 0.1, gain, 0, 0.0)

    def finish(self, name, lufs=-18.0, quality=4.0):
        x = reverb(self.echo, self.space, self.wet, self.loop, False, 0.0) + self.dry
        x = tone_circle(x, lambda f: 1 / (1 + (f / 11000) ** 4) * (1 + 0.5 * smooth(np.log2(np.maximum(f, 1) / 900) / 2)) * (1 - 0.25 * bump(f, 200, 0.7)), self.loop)
        save("music/" + name, x, lufs, False, self.loop, quality)
        all_ = sum(self.power.values())
        return f"{name} {self.d:.1f} s   " + "  ".join(f"{k} {10 * np.log10(v / all_):.0f}" for k, v in sorted(self.power.items(), key=lambda p: -p[1]))


def tone_circle(x, curve_, loop):
    if not loop:
        return tone(x, curve_)
    s = np.fft.rfft(x, axis=0) * curve_(np.fft.rfftfreq(len(x), 1 / SR))[:, None]
    return np.fft.irfft(s, len(x), axis=0)


PIECES = {}


def piece(make):
    PIECES[make.__name__] = make
    return make


def taiko(v):
    return skin(74, 1.6, 0.9, v, 3.5, 0.9, 0.45)


def big(v):
    return skin(55, 2.4, 1.5, v, 4, 0.8, 0.4)


def rim(v):
    return ring(0.10, 520, (1, 1.6, 2.7), (1, 0.6, 0.3), (0.06, 0.04, 0.03), 0, 0.001) * 0.5 * v


def dum(v):
    return skin(82, 1.0, 0.65, v, 2.5, 0.5, 0.18)


def tek(v):
    x = ring(0.25, 410, (1, 1.5, 1.98, 2.6, 3.4), (1, 0.8, 0.6, 0.4, 0.25), (0.14, 0.1, 0.08, 0.06, 0.04), 0, 0.001) * 0.35
    put(x, 0, tick(0.03, 2600, 0.8), 0.35)
    return x * v


def shaker(v):
    return tick(0.09, 5200, 0.5) * np.sin(np.linspace(0, np.pi, int(0.09 * SR))) * 0.5 * v


# ---------------------------------------------------------------- the pieces

@piece
def title():
    """glass, a few notes of koto, the sea a long way off"""
    s = Score(96, 50, "sky", leans=((16, .12, 2), (32, .12, 2), (48, .15, 2), (64, .12, 2), (80, .15, 2), (94, .15, 2)), wet=0.6)
    chords = "D3 A3 D4 G4 | G2 D3 B3 A4 | E3 B3 D4 G4 | C3 G3 B3 E4 | D3 A3 D4 G4 | G2 D3 B3 A4 | C3 G3 D4 E4 | A2 E3 C4 G4 | E3 B3 D4 G4 | C3 G3 B3 E4 | G2 D3 D4 A4 | D3 A3 E4 G4"
    s.pads(0, chords, 8, "warm", 0.115, "oo", 3.0, 4.0)
    s.pads(0, "D5 | A4 B4 | G4 | B4 | D5 A4 | B4 | G4 | E4 G4 | D5 B4 | B4 | D5 | A4", 8, "glass", 0.06, None, 3.5, 4.5)
    s.rims(4, "D5:4 A5:4 G5:4 D6:8", 0.10, 0.3)
    s.strings("koto", 8, "D4:3 A4:1 | G4:2 D5:6~", 0.55, 0.5, -0.15)
    s.strings("koto", 24, "B4:3~ A4:1 | G4:2 E4:4", 0.5, 0.45, -0.15)
    s.strings("koto", 32, "D3:4? | A3:2? D4:2?", 0.45, 0.4, -0.3)
    s.strings("koto", 40, "D4:1.5 A4:.5 G4:1 D5:3 E5:2~ | D5:1 B4:1 A4:4~", 0.55, 0.55, -0.15)
    s.rims(52, "E5:4 G5:4 A5:8", 0.08, -0.3)
    s.strings("koto", 56, "C3:2? G3:2? D4:4?", 0.42, 0.4, -0.3)
    s.strings("koto", 62, "G4:1 A4:1 | B4:3~ D5:1 | A4:6~", 0.52, 0.5, -0.1)
    s.bells("glass", 72, "D5:3 A5:1 G5:2 D6:6", 0.10, 0.4, 0.35)
    s.strings("koto", 76, "D5:1.5? G4:.5? A4:2? | D4:6~", 0.5, 0.45, -0.15)
    s.rims(84, "A5:4 D5:8", 0.08, 0.2)
    s.strings("koto", 90, "A3:2? D3:4?", 0.42, 0.4, -0.3)
    s.air("waves", 0.11)
    return s.finish("title", -19.0)


ISLES_A = "D4:1.5 A4:.5 G4:1 D5:1~ | -:1 B4:.5 A4:.5 G4:1 E4:1 | G4:1.5 A4:.5 B4:1/ D5:1 | A4:3~ -:1 |" \
          "D4:1.5 A4:.5 G4:1 D5:1 | E5:1~ D5:.5 B4:.5 A4:1 G4:1 | E4:1 G4:.5 A4:.5 E4:1 D4:1 | D4:3~ -:1"


@piece
def isles():
    """morning over the water: the koto finds the tune, the shakuhachi takes it out to sea"""
    s = Score(144, 68, "hall", leans=((16, .06, 1), (47, .10, 1.5), (79, .10, 1.5), (111, .14, 1.5), (142, .18, 2)), wet=0.5)
    G, E, C, D, B, A = "D3 B3 D4 A4", "E3 B3 D4 G4", "C3 G3 D4 E4", "D3 A3 D4 G4", "B2 G3 D4 A4", "A2 E3 C4 G4"
    s.pads(0, "|".join([D, G, E, D, G, E, C, D, B, E, A, D, C, B, A, E, C, D, G, D, D, G, E, C, G, E, A, D, G, E, C, D, G, C, E, D]),
           4, "warm", 0.115, "strings", 1.8, 2.6)
    s.strings("koto", 4, "D3:1? A3:1? D4:2? | -:2 G4:.5? A4:.5? D5:1? | A3:1? D4:1? A4:2?", 0.36, 0.4, -0.25)
    s.strings("koto", 16, ISLES_A, 0.46, 0.60, -0.1)
    for bar, low_ in enumerate((43, 40, 48, 50, 47, 40, 45, 50)):
        s.strings("bass", 16 + 4 * bar, "C2:4", 0.22, 0.5, 0, 0.4, low_ - 36)
    s.breath("shakuhachi", 48, "G4:1/ A4:1 B4:2 | D5:3 B4:.9", 0.150, 0.62)
    s.breath("shakuhachi", 56, "A4:1.5 B4:.5 A4:1 G4:1 | E4:3.4/", 0.150, 0.58)
    s.breath("shakuhachi", 64, "G4:1 A4:1 D5:2/ | E5:2! D5:1.9", 0.150, 0.68)
    s.breath("shakuhachi", 72, "B4:1 A4:.5 B4:.5 D5:2 | A4:3.4?", 0.150, 0.62)
    wave = ("C3:.5 G3:.5 D4:.5 E4:.5 G4:1? E4:.5? D4:.5?", "B2:.5 G3:.5 D4:.5 A4:.5 B4:1? A4:.5? D4:.5?", "A2:.5 E3:.5 A3:.5 C4:.5 G4:1? E4:1?",
            "E3:.5 B3:.5 D4:.5 G4:.5 B4:2?", "C3:.5 G3:.5 D4:.5 E4:.5 B4:1? G4:.5? E4:.5?", "D3:.5 A3:.5 D4:.5 G4:.5 A4:2?",
            "G3:.5 D4:.5 A4:.5 B4:.5 D5:1? B4:1?", "D3:.5 A3:.5 D4:.5 E4:.5 A4:2?")
    s.strings("koto", 48, "|".join(wave), 0.34, 0.42, -0.35)
    s.run("koto", 79, 57, 88, (2, 4, 7, 9, 11), 0.9, 0.16, 0.4, -0.1)
    s.breath("shakuhachi", 80, "D4:3! A4:1 | G4:2 D5:3.8~", 0.165, 0.74)
    s.breath("shakuhachi", 90, "E5:1 D5:1 B4:2 | A4:1/ B4:1 G4:1.9", 0.155, 0.68)
    s.breath("shakuhachi", 96, "D5:3! A5:1 | G5:2 E5:1.9", 0.145, 0.78)
    s.breath("shakuhachi", 104, "D5:1 B4:1 A4:1 G4:1 | A4:3.6?", 0.155, 0.64)
    s.strings("koto", 80, "D3:.5 A3:.5 D4:.5 G4:.5 A4:1 D5:1 | G3:.5 D4:.5 A4:.5 B4:.5 D5:.5 A4:.5 G4:1 |"
              "E3:.5 B3:.5 D4:.5 G4:.5 D4:.5 A4:.5 G4:.5 D5:.5 | C3:.5 G3:.5 D4:.5 E4:.5 G4:1 B4:1 |"
              "G3:.5 D4:.5 G4:.5 B4:.5 D4:.5! A4:.5 G4:.5 D5:.5 | E3:.5 B3:.5 D4:.5 G4:.5 E5:1 D5:1 |"
              "A2:.5 E3:.5 C4:.5 G4:.5 A4:1 E4:1 | D3:.5 A3:.5 D4:.5 G4:.5 A4:2~", 0.44, 0.52, -0.3)
    for bar, low_ in enumerate((38, 43, 40, 48, 43, 40, 45, 38)):
        s.strings("bass", 80 + 4 * bar, "C2:4", 0.32, 0.6, 0, 0.4, low_ - 36)
    s.bells("glass", 82, "A5:4 D6:4 G5:4 B5:4 A5:4 E6:4 D6:4", 0.035, 0.3, 0.5)
    s.strings("koto", 112, "D5:1.5 G4:.5 A4:1 D4:1~ | -:4 | E4:1 G4:.5 A4:.5 B4:2~ | A4:3~ -:1", 0.52, 0.52, -0.1)
    s.bells("glass", 116, "D6:1.5? G5:.5? A5:1? D5:1?", 0.05, 0.4, 0.4)
    s.strings("koto", 128, "G4:1? E4:1? D4:2? | -:4 | D3:1? A3:1? G3:1? D4:1?", 0.42, 0.42, -0.2)
    s.air("waves", 0.12)
    return s.finish("isles")


@piece
def celadon():
    """seven strings and a bamboo flute, water going down through the terraces"""
    s = Score(108, 48, "valley", leans=((15, .10, 2), (31, .12, 2), (47, .12, 2), (79, .15, 2), (106, .18, 2)), wet=0.42)
    F, Dm, C, Bb, G = "C3 A3 C4 G4", "D3 A3 C4 F4", "C3 G3 C4 F4", "Bb2 F3 C4 D4", "G2 D3 C4 F4"
    s.pads(0, "|".join([C, C, F, Dm, F, Bb, Dm, C, F, Bb, G, C, F, Dm, Bb, F, Dm, G, Bb, C, F, Bb, Dm, C, F, Dm, C]), 4, "warm", 0.115, "oo", 2.6, 3.4)
    s.strings("guqin", 1, "C4':1.5 G4':.5 F4':1 C5':4 | -:1 A4':1 G4':1 C4':4", 0.60, 0.6, -0.12)
    first = "C3:1.5 G3:.5 F3:1 C4:1/ | -:1 A3:1 G3:2~/ | F3:1 G3:.5 A3:.5 C4:2~/ | D4:1/ C4:1 A3:2~\\ |" \
            "C3:1.5 G3:.5 F3:1 C4:1/ | D4:1.5~/ F4:.5 D4:1 C4:1 | A3:1 G3:.5 F3:.5 G3:2~/ | C3:4"
    s.strings("guqin", 16, first, 0.52, 0.66, -0.08)
    s.strings("guqin", 16, "C2:4? | G2:4? | F2:4? | D2:4? | F2:4? | -:4 | G2:4? | C2:4?", 0.36, 0.5, -0.05)
    s.breath("xiao", 48, "C5:2/ A4:1 G4:1 | F4:1 G4:1 A4:1.9", 0.20, 0.60)
    s.breath("xiao", 56, "C5:1.5 D5:.5 F5:2! | D5:3.5/", 0.20, 0.66)
    s.breath("xiao", 64, "C5:1 D5:1 A4:2/ | G4:1 F4:1 D4:1.9", 0.20, 0.58)
    s.breath("xiao", 72, "F4:1 G4:1 C5:2/ | G4:3.5?", 0.20, 0.60)
    s.strings("guqin", 48, "F2:2? C3:1? A3:1? | D2:2? A2:2? | Bb2:2? F3:1? D4:1?/ | F2:2? C3:1? G3:1? | D2:2? A3:2?~ | G2:2? D3:2? | Bb2:2? F3:1? G3:1? | C2:2? G3:1? F3:1?", 0.42, 0.5, -0.15)
    s.breath("xiao", 80, "C4:2.5 G4:1 | F4:1.5 C5:3.8/", 0.21, 0.70)
    s.strings("guqin", 82, "C3:1.5 G3:.5 F3:1 C4:2~/ -:1 | D4:1/ C4:.5 A3:.5 G3:2~ | -:2", 0.48, 0.62, -0.1)
    s.breath("xiao", 90, "D5:1 C5:1 A4:1.5 G4:.5 F4:1.9?", 0.19, 0.58)
    s.strings("guqin", 96, "C4:1.5\\ F3:.5 G3:1 C3:3~ | -:2 C4':1? G4':1? F4':1? C5':2?", 0.48, 0.55, -0.1)
    s.strings("guqin", 96, "C2:8?", 0.34, 0.45)
    drip = [60, 65, 67, 69, 72, 74, 77, 79, 81, 84]
    for t in np.sort(rand(0, s.d, 46)):
        s.add("drops", t, bubble(float(hz(drip[int(rand(0, 10))] + 12)), rand(0.08, 0.2), 0.05), rand(0.02, 0.09), rand(-0.8, 0.8))
    s.air("river", 0.12)
    return s.finish("celadon", -18.5)


SAND_A = "A3:1.5! E4:.5 D4:1 A4:1~ | G4:.5 E4:.5 D4:.5 E4:.5 C4:1 D4:1~/ | C4:.5 D4:.5 E4:1 D4:.5 C4:.5 B3:.5 C4:.5 | A3:2~ -:1 E3:.5 G3:.5 |" \
         "A3:1.5! E4:.5 D4:1 A4:1 | B4:.5 A4:.5 G4:.5 A4:.5 E4:1 D4:1 | C4:.5 D4:.5 C4:.5 A3:.5 B3:.5 G3:.5 A3:1/ | A3:3~ -:1"


@piece
def sandfall():
    """a lute and a frame drum, walking"""
    s = Score(160, 78, "room", leans=((15, .10, 1.5), (95, .08, 2), (158, .15, 2)), wet=0.45)
    hits = {"d": dum, "t": tek, "s": shaker, "r": rim}
    A, G, D, E = "A2 E3 A3", "G2 E3 A3 D4", "A2 F#3 A3 D4", "E3 G3 B3 D4"
    s.pads(0, "|".join([A] * 10), 16, "strings", 0.075, None, 3.0, 4.0)
    s.strings("oud", 0, "A2:1 E3:.5 A3:2.5~ | C4:.5 B3:.5 A3:1 G3:.5 A3:1.5~/ | D4:.5 C4:.5 D4:.25 C4:.25 A3:1.5 G3:1 | E3:.5 G3:.5 A3:3~/", 0.6, 0.62, -0.1, 0.8, 0, 0.6)
    s.strings("oud", 16, SAND_A, 0.62, 0.68, -0.1, 0.7, 0, 0.6)
    for bar in range(4, 37):
        full = bar >= 24
        if bar in (20, 21):
            s.drum(bar * 4, "D.......", 0.5, hits, 0.7, 0.05)
            continue
        s.drum(bar * 4, "Dt.tD.t." if bar % 4 != 3 else "Dt.tDttt", 0.5, hits, 0.80 if full else 0.62, 0.05, 0.5)
        if full:
            s.drum(bar * 4, "s.sss.ss" * 1, 0.5, hits, 0.30, 0.45, 0.4)
    s.pads(48, "|".join([A, A, G, A, D, A, E, A]), 4, "warm", 0.09, None, 1.2, 2.0)
    s.strings("oud", 48, "|".join(["A2:.5 E3:.5 A3:.5 E3:.5 C4:.5 A3:.5 E3:.5 G3:.5", "A2:.5 E3:.5 A3:.5 E3:.5 D4:.5 A3:.5 E3:.5 G3:.5",
                                   "G2:.5 E3:.5 A3:.5 E3:.5 D4:.5 A3:.5 G3:.5 E3:.5", "A2:.5 E3:.5 A3:.5 C4:.5 E4:1 D4:.5 C4:.5"] * 2), 0.42, 0.46, -0.25, 0.7, 0, 0.5)
    s.breath("ney", 48, "E4:3/ D4:1 | C4:1 D4:1 E4:1.9", 0.181, 0.62, 0.25)
    s.breath("ney", 56, "G4:2 E4:1 D4:1 | A4:3.5/", 0.181, 0.68, 0.25)
    s.breath("ney", 64, "B4:1 A4:1 F#4:1 A4:1 | E4:2.6/ D4:.6 C4:.7", 0.181, 0.68, 0.25)
    s.breath("ney", 72, "D4:1 E4:.5 D4:.5 B3:1 G3:1 | A3:3.5/", 0.189, 0.60, 0.25)
    s.strings("oud", 80, "A3':1.5 E4':.5 D4':1 A4':3 | -:2 | A2:1 E3:1 D3:1 A3:2~ | -:2 E3:.5 G3:.5 A3:.5 C4:.5", 0.62, 0.6, -0.1, 0.9, 0, 0.5)
    s.strings("oud", 96, SAND_A, 0.62, 0.74, -0.15, 0.7, 0, 0.6)
    s.breath("ney", 97.5, "E5:.5? D5:1? A4:1 | G4:2.8", 0.131, 0.55, 0.3)
    s.breath("ney", 104, "A4:1 B4:1 A4:.5 G4:.5 F#4:1 | E4:3.5/", 0.167, 0.62, 0.3)
    s.breath("ney", 112, "A4:1.5! E5:.5 D5:1 A5:2.8/", 0.152, 0.74, 0.3)
    s.breath("ney", 120, "G4:.5 A4:.5 G4:.5 E4:.5 D4:1 E4:1 | A4:3.5", 0.167, 0.64, 0.3)
    s.pads(96, "|".join([A, G, D, A, A, G, E, A]), 4, "warm", 0.10, "strings", 1.2, 2.0)
    s.pads(128, "|".join([A, D, G, A]), 4, "warm", 0.10, "strings", 1.2, 2.4)
    s.strings("oud", 128, "A4:.5! G4:.5 E4:.5 G4:.5 D4:1 E4:1~ | F#4:.5 E4:.5 D4:.5 A3:.5 D4:2~/ | E4:.5 D4:.5 C4:.5 D4:.5 B3:.5 C4:.5 G3:1 | A3:3~ -:1", 0.62, 0.70, -0.15, 0.7, 0, 0.6)
    s.strings("oud", 144, "A4:1.5 D4:.5 E4:1 A3:2~ | -:3 | A3:1? D3:.5? E3:1.5? A2:4?", 0.58, 0.55, -0.1, 0.9, 0, 0.5)
    s.air("wind", 0.24)
    return s.finish("sandfall")


@piece
def clockmoon():
    """a waltz for a clock that has stopped"""
    s = Score(192, 98, "hall", leans=((23, .10, 2), (71, .10, 2), (119, .12, 2), (167, .10, 2), (190, .25, 3)), wet=0.42)
    G, GB, C, Bm, Am, Em, D = "G2 D3 B3 D4", "B2 G3 D4 G4", "C3 G3 B3 E4", "B2 F#3 D4 A4", "A2 E3 C4 G4", "E3 B3 D4 G4", "D3 A3 C4 F#4"
    Cm = "C3 G3 Eb4 A4"
    A = [G, GB, C, GB, Am, Em, C, D, G, GB, C, Bm, Am, Em, D, G]
    B = [Em, Bm, C, G, Am, GB, Cm, D, Em, C, D, G, C, GB, Am, D]
    end = [G, C, GB, Cm, G, C, Cm, G]
    s.pads(0, "|".join([G, G, C, C, Em, Em, D, D] + A + B + A + end), 3, "strings", 0.105, None, 1.1, 1.8)
    box = "G4 D5 C5 | G5:3 | E5 D5 B4 | D5:3 | C5 B4 A4 | B4:2 G4 | A4 B4 C5 | D5:3 | G4 D5 C5 | G5:3 | A5 G5 E5 | D5:2 B4 | C5 E5 D5 | B4 A4 G4 | A4:2 F#4 | G4:3"
    s.bells("music_box", 0, "D5:3? | -:3 | E5:3? | -:3 | B4:3? | -:2 G4? | A4:3? | -:3", 0.32, 0.45, 0.1)
    s.bells("music_box", 24, box, 0.34, 0.55, 0.1)
    s.bells("celesta", 72, "E5:2 G5 | F#5:2 D5 | E5:2 B4 | D5:3 | C5:2 E5 | D5:2 B4 | A4 B4 C5 | D5:3 | E5:2 G5 | A5:2 G5 | F#5 E5 D5 | B5:3 | G5 E5 C5 | D5 B4 G4 | A4:2 C5 | D5:3", 0.36, 0.55, -0.1)
    s.pads(72, "E4|D4|E4|D4|C4|D4|Eb4|D4|G4|A4|F#4|B4|G4|D4|C4|D4", 3, "strings", 0.10, "ah", 0.8, 1.4)
    s.bells("music_box", 72, "|".join(["-:2 B5? | -:3 | -:2 G5? | -:2 A5?"] * 4), 0.14, 0.35, 0.4)
    s.bells("music_box", 120, box, 0.34, 0.6, 0.15)
    s.bells("celesta", 120, box, 0.13, 0.4, -0.3, 0.9, -12)
    s.bells("glass", 121.5, "G4:.5 D5:.5 C5:.5 G5:3 | -:4.5 | E5:.5 D5:.5 B4:.5 D5:3 | -:4.5 | G4:.5 D5:.5 C5:.5 G5:3 | -:3 | A5:.5 G5:.5 E5:.5 D5:3", 0.055, 0.3, 0.5, 1.0, 12)
    s.pads(120, "|".join(["D4|D4|E4|D4|C4|B3|C4|A3|D4|G4|E4|D4|C4|B3|A3|G3"]), 3, "oo", 0.10, "ah", 0.8, 1.4)
    roots = {G: "G2", GB: "B2", C: "C3", Bm: "B2", Am: "A2", Em: "E2", D: "D2", Cm: "C3"}
    for i, c in enumerate(A + B + A):
        tones = c.split()
        s.strings("bass", 24 + 3 * i, roots[c], 0.18 if i > 15 else 0.13, 0.5, 0, 0.5)
        quiet = 0.085 if i < 32 else 0.11
        for b in (1, 2):
            for k, n in enumerate(tones[2:]):
                s.bells("celesta", 24 + 3 * i + b + 0.03 * k, n, quiet, 0.35, -0.35)
    s.bells("music_box", 168, "G5 C5 D5 | G4:3 | -:3 | E5? D5? B4? | D5:3? | -:3 | C5? D5? | G4:3?", 0.30, 0.5, 0.1)
    clock = {"t": lambda v: ring(0.09, 1150, (1, 1.62, 2.7), (1, 0.5, 0.3), (0.05, 0.03, 0.02), 0, 0.001) * v,
             "k": lambda v: ring(0.09, 940, (1, 1.62, 2.7), (1, 0.5, 0.3), (0.05, 0.03, 0.02), 0, 0.001) * v}
    s.drum(0, "t..k.." * 32, 1, clock, 0.055, 0.35, 0.8)
    s.air("snowfall", 0.07)
    return s.finish("clockmoon", -18.5)


@piece
def inkcloud():
    """one player, seven strings, and all the paper left white"""
    s = Score(92, 44, "valley", leans=(), wet=0.45)
    s.strings("guqin", 0, "D2:2 | A3:5~/", 0.85, 0.7, -0.05)
    s.strings("guqin", 9, "G3:1? A3:1 C4:5~/", 0.85, 0.62, -0.05)
    s.strings("guqin", 18, "D3:1.5! A3:.5 G3:1 D4:5~/", 0.9, 0.75, -0.05)
    s.strings("guqin", 28, "E4:.5 D4:.5 C4:1\\ A3:4~", 0.8, 0.6, -0.05)
    for k, m in enumerate(("D2", "A2", "D3", "A3")):
        s.strings("guqin", 36 + 0.09 * k, m, 0.45, 0.6, -0.05)
    s.strings("guqin", 40, "D4':1.5 A4':.5 G4':1 D5':4", 0.85, 0.65, -0.05)
    s.strings("guqin", 53, "C4:1 D4:.5 E4:.5 G4:4~/", 0.85, 0.7, -0.05)
    s.strings("guqin", 60, "E4:.5 D4:1\\ C4:.5 A3:4~/", 0.8, 0.55, -0.05)
    beat = 67.0
    for k in range(9):                                       # a stroke repeated, faster and softer, till it becomes a line
        s.strings("guqin", beat, "A3", 0.8 * 0.9 ** k, 0.7 - 0.04 * k, -0.05)
        beat += 0.75 * 0.80 ** k
    s.strings("guqin", 70.6, "D3:4~", 0.65, 0.7, -0.05)
    s.strings("guqin", 70.6, "D2:4", 0.42, 0.6, -0.05)
    s.strings("guqin", 77, "D4:1.5 G3:.5\\ A3:1 D3:6~", 0.8, 0.6, -0.05)
    s.strings("guqin", 86, "A3':1? D4':3?", 0.7, 0.45, -0.05)
    s.breath("xiao", 23, "A4:1? D5:4?/ C5:1? A4:1.5?", 0.16, 0.55, 0.4)
    s.breath("xiao", 45, "D4:4? E4:1? G4:2.5?/", 0.18, 0.55, 0.4)
    s.breath("xiao", 72, "G4:2? A4:1? D5:3.5?/", 0.15, 0.55, 0.4)
    for b, v in ((7, 0.6), (27, 0.7), (35.9, 0.9), (51, 0.5), (51.9, 0.7), (66, 0.5), (70.6, 0.9), (84, 0.6)):
        s.add("drums", s.at(b), big(v), 0.55 * v, 0.1, 1.0)
    s.pads(0, "D2 A2 D3 | D2 A2 E3 | C3 G3 D3 | D2 A2 D3 | -", 16, "warm", 0.10, None, 4.0, 5.0)
    s.pads(34, "D3 A3 E4 | C3 G3 D4 | D3 A3 G4", 8, "oo", 0.05, None, 3.0, 4.0)
    s.air("wind", 0.13)
    return s.finish("inkcloud", -19.0)


@piece
def candlestar():
    """everyone comes home, one after another, and then all at once"""
    s = Score(128, 54, "sky", leans=((14, .10, 2), (32, .08, 2), (62, .12, 2), (110, .18, 2.5), (126, .15, 2)), wet=0.55)
    D, G, E, C, B, A = "D3 A3 E4 G4", "G2 D3 B3 A4", "E3 B3 D4 G4", "C3 G3 D4 E4", "B2 G3 D4 A4", "A2 E3 C4 G4"
    s.pads(0, "|".join([D, D, G, C, G, E, C, D, E, B, C, D, C, B, A, D, G, B, C, D, G, E, A, D, G, E, C, D, G, C, E, D]), 4, "oo", 0.105, "ah", 2.4, 3.4)
    s.pads(64, "D2 A2|B2 G2|C2 C3|D2 D3|G2 D3|E2 E3|A2 E3|D2 A2|G2 D3|E3|C3|D2", 4, "warm", 0.15, "strings", 1.6, 2.4)
    s.pads(64, "D5 A5|D5 G5|E5 G5|D5 A5|D5 B5|D5 G5|E5 A5|D5 A5|G5 B5|E5 B5|E5 G5|D5 A5", 4, "ah", 0.085, None, 1.6, 2.4)
    s.rims(0, "D5:3 A5:1 G5:4 D6:8", 0.13, 0.2)
    s.rims(16, "B5:4 G5:4 A5:4 E5:4", 0.05, -0.4)
    s.strings("koto", 12, "D4:1.5? A4:.5? G4:1? D5:1? | D4:1.5 A4:.5 G4:1 D5:1~ | -:1 B4:.5 A4:.5 G4:1 E4:1 | G4:1.5 A4:.5 B4:1/ D5:1 | A4:3~ -:1", 0.52, 0.55, -0.25)
    s.strings("guqin", 32, "E3:1 B3:.5 A3:.5 D4:2~/ | B3:1 A3:.5 G3:.5 A3:2~/ | C3:4 | D3:1.5 A3:.5 G3:1 D4:1/", 0.36, 0.6, -0.1)
    s.breath("xiao", 34, "G4:1 A4:1 | B4:2/ D5:1 B4:1 | E5:2 D5:1 B4:1 | A4:3.4?", 0.14, 0.6, 0.3)
    s.strings("oud", 48, "D3:.5 A3:.5 D4:.5 A3:.5 G4:.5 E4:.5 D4:.5 A3:.5 | G3:.5 D4:.5 E4:.5 D4:.5 B3:.5 A3:.5 G3:1 | A3:.5 C4:.5 E4:.5 D4:.5 C4:.5 A3:.5 E3:1 | D3:1.5 A3:.5 G3:1 D4:1~/", 0.26, 0.55, 0.3, 0.9, 0, 0.5)
    s.drum(48, "D..tD.t. Dt.tD.t. D..tD.t. Dt.tDtt.", 0.5, {"d": dum, "t": tek}, 0.26, 0.2, 0.8)
    s.bells("music_box", 56, "D5 A5 G5 D6:3 -:2", 0.26, 0.5, 0.45)
    s.breath("shakuhachi", 64, "D4:3! A4:1 | G4:2 D5:5.8/", 0.155, 0.74, 0.1)
    s.breath("shakuhachi", 77, "B4:1 D5:1 A4:.9 | B4:2 A4:1 G4:1 | E4:3.6/", 0.15, 0.66, 0.1)
    s.breath("xiao", 88, "D5:3 A5:1 | G5:2 E5:1 D5:1 | B4:1 D5:1 E5:2/ | D5:3.6", 0.125, 0.74, 0.3)
    s.breath("shakuhachi", 96, "D4:3! A4:1 | G4:2 B4:2 | C5:1 B4:1 G4:2 | A4:3.6/", 0.13, 0.66, -0.1)
    for bar, (a, b, c, d) in enumerate((("G2", "D3", "B3", "A4"), ("B2", "G3", "D4", "A4"), ("C3", "G3", "D4", "E4"), ("D3", "A3", "D4", "G4"),
                                        ("G2", "D3", "B3", "D4"), ("E3", "B3", "D4", "G4"), ("A2", "E3", "C4", "G4"), ("D3", "A3", "E4", "A4"),
                                        ("G2", "D3", "B3", "D4"), ("E3", "B3", "D4", "G4"), ("C3", "G3", "E4", "B4"), ("D3", "A3", "D4", "A4"))):
        s.strings("koto", 64 + 4 * bar, f"{a}:.5 {b}:.5 {c}:.5 {d}:.5 {c}:.5? {d}:.5? D5:1?", 0.34, 0.48, -0.4)
    s.bells("music_box", 66, "D5 A5 G5 D6:5 | E5:2 D5:2 B5:4 | D5 A5 G5 D6:5 | B5 A5 G5 E5:5 | D5 A5 G5 D6:5", 0.22, 0.5, 0.5)
    s.bells("celesta", 80, "G5:2 D5:2 E5:2 B4:2 A4:2 E5:2 D5:4", 0.17, 0.5, -0.5)
    s.drum(64, "B...t...b...t..." * 3, 1, {"b": big, "t": taiko}, 0.42, 0, 1.0)
    s.strings("koto", 112, "D5:1.5 G4:.5 A4:1 D4:1~", 0.46, 0.5, -0.25)
    s.rims(113, "D6:3 G5:2 A5:3 D5:7", 0.11, 0.2)
    s.bells("glass", 118, "G5:2 D6:2 A5:2 E6:3", 0.05, 0.35, 0.5)
    s.air("stars", 0.07)
    return s.finish("candlestar")


@piece
def mote():
    """a box no bigger than a thumb. Its spring runs down; someone winds it"""
    s = Score(120, 88, "room", leans=((31, .08, 2), (63, .10, 2), (95, .10, 2), (117, .45, 5)), wet=0.55)
    one = "A4:1.5 E5:.5 D5:1 A5:1 | -:1 F#5:.5 E5:.5 D5:1 B4:1 | D5:1.5 E5:.5 F#5:1 A5:1 | E5:3 -:1 | A4:1.5 E5:.5 D5:1 A5:1 | B5:1 A5:.5 F#5:.5 E5:1 D5:1 | B4:1 D5:.5 E5:.5 B4:1 A4:1 | A4:3 -:1"
    two = "F#5:1 E5:.5 D5:.5 E5:2 | D5:1 B4:.5 A4:.5 B4:2 | D5:.5 E5:.5 F#5:1 A5:1 B5:1 | A5:3 -:1 | F#5:1 A5:.5 F#5:.5 E5:2 | D5:1 E5:.5 D5:.5 B4:2 | A4:.5 B4:.5 D5:1 E5:1 D5:1 | A4:3 -:1"
    s.bells("music_box", 0, one, 0.40, 0.55, -0.1)
    s.bells("music_box", 32, two, 0.38, 0.55, -0.1)
    s.bells("music_box", 64, one, 0.40, 0.6, -0.1)
    s.bells("music_box", 66, "A5:1.5? E6:.5? D6:1? A6:3? | -:2 | D6:.5? E6:.5? F#6:1? | E6:3? -:5 | A5:1.5? E6:.5? D6:1? A6:3?", 0.17, 0.4, 0.45)
    s.bells("music_box", 96, "A5:1.5 D5:.5 E5:1 A4:1 | -:4 | F#5:1 E5:.5 D5:.5 E5:2 | D5:1 B4:1 D5:1 A4:1 | E5:1? D5:1? B4:1? | A4:3?", 0.38, 0.5, -0.1)
    low_ = "A3 E4 | B3 F#4 | D4 A4 | E4 B4 | A3 E4 | G3 D4 | E3 B3 | A3 E4"
    for i in range(3):
        for k, c in enumerate(low_.split("|")):
            a, b = c.split()
            s.bells("music_box", 32 * i + 4 * k, f"{a}:1 {b}:1 -:1 {b}:1?", 0.14, 0.4, -0.2)
    s.pads(0, "A3 E4 A4 | D4 A4 F#4 | A3 E4 B4 | G3 D4 B4 | E4 B4 | A3 E4 A4 | D4 A4 F#4 | A3 E4 A4", 15, "glass", 0.05, None, 3.0, 3.5)
    wheel = {"c": lambda v: tick(0.02, 2300, 0.4) * v}
    s.drum(0, "c" * 224, 0.5, wheel, 0.030, 0.0, 0.3)
    for k in range(11):
        s.add("drums", s.at(118.6) + 0.075 * k + 0.02 * (k > 5), ring(0.05, 1500 + 60 * (k % 2), (1, 1.7, 2.6), (1, 0.6, 0.3), (0.025, 0.02, 0.012), 0, 0.0008), 0.035, 0.05, 0.6)
    return s.finish("mote", -20.0)


@piece
def warden():
    """something vast turns over in its sleep, and stands, and you are on its back"""
    s = Score(168, 100, "hall", leans=((87, .10, 2),), wet=0.40)
    hits = {"b": big, "t": taiko, "r": rim}
    calm, walk, full = "B.......b.......", "B..t..t.b..tt.r.", "B.tt.tT.B.ttTtrt"
    for bar in range(42):
        p = calm if bar < 4 or bar >= 38 else walk if bar < 21 else "B......." + "tttttttt" if bar == 21 else full if bar < 34 else walk
        s.drum(bar * 4, p, 0.25, hits, 0.24 if bar < 4 or bar >= 38 else 0.28 if bar < 21 else 0.38 if bar < 34 else 0.26, 0, 0.7)
    Dm, C, Bb, Gm, A = "D2 A2 D3 F3", "C2 G2 C3 E3", "Bb1 F2 Bb2 D3", "G2 D3 F3 Bb3", "A2 E3 A3 D4"
    D, G, Em, Cd = "D2 A2 D3 A3", "G2 D3 G3 B3", "E2 B2 E3 G3", "C2 G2 E3 D4"
    low_ = [Dm] * 4 + [Dm, C, Bb, C, Dm, C, Gm, A] + [Dm, C, Bb, Gm, Dm, C, Bb, A, A, A] + [D, G, Em, Cd, G, D, Cd, A, G, Em, Cd, D] + [Dm, C, Bb, C, Dm, Dm, Dm, Dm]
    s.pads(0, "|".join(low_), 4, "warm", 0.12, "strings", 0.7, 1.2)
    figure = {Dm: "D3 D3 A3 D3 F3 D3 G3 A3", C: "C3 C3 G3 C3 E3 C3 G3 A3", Bb: "Bb2 Bb2 F3 Bb2 D3 Bb2 F3 G3", Gm: "G2 G2 D3 G2 Bb2 G2 D3 F3",
              A: "A2 A2 E3 A2 D3 A2 E3 G3", D: "D3 D3 A3 D3 G3 D3 A3 B3", G: "G2 G2 D3 G2 B2 G2 D3 E3", Em: "E3 E3 B3 E3 G3 E3 A3 B3", Cd: "C3 C3 G3 C3 E3 C3 G3 A3"}
    for bar in range(4, 38):
        g = 0.24 * min(1, (bar - 3) / 5) * (1.25 if 22 <= bar < 34 else 1) * min(1, (39 - bar) / 4)
        for k, m in enumerate(chord(figure[low_[bar]])):
            x = pad("strings", m, 0.42, 0.03, 0.30)
            s.add("bows", s.at(bar * 4 + k / 2) + abs(s.human()), x, g * (1.25 if k in (0, 2, 5) else 0.9), 0, 0.5)
    s.pads(16, "D3|A3|G3|D4|-|A3|Bb3|A3", 4, "horn", 0.34, None, 0.5, 1.4)
    s.pads(16, "-|-|-|D3|-|-|G3|E3", 4, "horn", 0.22, None, 0.5, 1.4)
    s.breath("shakuhachi", 48, "D5:3! A4:1 | G4:2 C5:1.9", 0.14, 0.72, 0.2)
    s.breath("shakuhachi", 56, "D5:1 F5:1 D5:1 C5:1 | Bb4:2 G4:1.9", 0.14, 0.70, 0.2)
    s.breath("shakuhachi", 64, "D5:2! A5:2 | G5:3.8/ ", 0.13, 0.8, 0.2)
    s.breath("shakuhachi", 72, "F5:1 G5:1 F5:1 D5:1 | E5:3.8", 0.13, 0.78, 0.2)
    s.pads(48, "D3|A3|G3|D4|D3|A3|Bb3|A3 C#4", 4, "horn", 0.26, None, 0.5, 1.4)
    s.pads(80, "A3 D4|A3 E4 A4", 4, "ah", 0.13, None, 1.8, 0.8)
    s.run("koto", 86.6, 57, 93, (2, 4, 7, 9, 11), 0.8, 0.22, 0.6)
    s.pads(88, "D4 D3|A4 A3|G4 G3|D5 D4", 4, "ah", 0.27, None, 0.35, 1.2)
    s.pads(104, "D4 G4|A4 D4|G4 E4|E5 A4", 4, "ah", 0.26, None, 0.35, 1.2)
    s.pads(120, "D5 G4|B4 G4|D5 E4|A4 D4", 4, "ah", 0.26, None, 0.35, 1.8)
    s.pads(88, "D3 D4|A3 A2|G3 D3|D4 D3|D3 G3|A3 D3|G3 E3|A3 E3|D3 B3|G3 B3|G3 C3|D3 A3", 4, "horn", 0.32, None, 0.4, 1.3)
    s.strings("koto", 88, "|".join(["D4:.5 A4:.5 G4:.5 D5:1.5 A4:1", "D5:.5 B4:.5 A4:.5 G4:1.5 A4:1", "E4:.5 B4:.5 G4:.5 E5:1.5 D5:1", "D4:.5 A4:.5 G4:.5 D5:1.5 E5:1"] * 3), 0.42, 0.72, -0.3)
    s.bells("chime", 88, "D5:4 A5:4 G5:4 D6:4 -:4 A5:4 G5:4 A5:4 D6:4 B5:4 E6:4 D6:4", 0.20, 0.6, 0.4)
    s.breath("shakuhachi", 120, "D5:2! B4:2 | G4:1 B4:1 E5:2 | E5:1 D5:1 B4:2 | A4:3.6/", 0.13, 0.8, 0.2)
    s.pads(136, "D4|C4|Bb3|C4|D3 A3", 4, "horn", 0.22, None, 0.6, 1.8)
    s.strings("guqin", 152, "D4:1.5! G3:.5 A3:1 D3:5~", 0.20, 0.6, -0.1)
    return s.finish("warden", -16.5)


@piece
def ascent():
    """from the deep to the glass and through it. The sky breaks at 40 s"""
    s = Score(60, 60, "sky", False, wet=0.6)
    t = times(60)
    deep = np.sin(TAU * 73.42 * t + 1.5 * np.sin(TAU * 0.07 * t)) * 0.4 + np.sin(TAU * 110.0 * t + np.sin(TAU * 0.05 * t)) * 0.2
    s.add("deep", 0, deep * line(60, (0, 0), (7, 0.7), (30, 0.9), (39.4, 1.0), (39.8, 0), (60, 0)), 0.22, 0, 0.3)
    s.breath("shakuhachi", 3.5, "D4:2.5? A4:3?/", 0.085, 0.5, 0.2)
    motif = (0, 7, 5, 12)                                    # the motif inside the motif: each time higher, sooner, wider
    at, step = 7.5, 1.80
    for turn, base in enumerate((38, 50, 50, 57, 62, 62, 69, 74, 74)):
        for k, m in enumerate(motif):
            v = 0.40 + 0.05 * turn
            when = at + k * step
            if when > 39.0:
                break
            s.add("koto", when, pluck("guqin" if base < 57 else "koto", base + m, None, round(v, 1)), 0.20 + 0.035 * turn, -0.2)
            if turn > 1:
                s.add("bells", when + 0.02, struck("chime", base + m + 12 * (base < 69), None, v), 0.045 * (turn - 1) ** 0.6, 0.35)
            if turn > 4:
                s.add("bells", when + 0.05, struck("glass", base + m + 12, None, v), 0.05, -0.4)
        at += 4 * step
        step *= 0.80
    for c, a, b, g in (("D2 A2", 6, 18, .8), ("D3 A3", 10, 19, .8), ("G2 D3 B3", 17, 25, .9), ("E3 B3 G4", 23.5, 30, .9), ("C3 G3 D4 E4", 28.5, 34, 1.0),
                       ("G3 B3 D4 A4", 32.5, 37, 1.1), ("A2 A3 E4 G4 D5", 35.5, 39.9, 1.3)):
        for m in chord(c):
            d = b - a
            s.add("choir", a, pad("oo", m, d, d * 0.55, min(1.6, d * 0.3), "ah"), 0.13 * g, 0, 0.8)
            s.add("bows", a, pad("warm", m - 12 * (m > 60), d, d * 0.6, min(1.4, d * 0.3), "strings"), 0.11 * g, 0, 0.6)
    wind = np.stack([noise(40, lambda t, f: (t / 40) ** 2.4 * bump(f, 220 * 2 ** (t / 40 * 3.2), 0.6)) for _ in range(2)], 1)
    s.add("wind", 0, ends(wind, 0.5, 0.35), 0.55, 0, 0.3)
    for k in range(64):                                      # a roll that gathers
        when = 28 + 11.4 * (k / 64) ** 0.72
        s.add("drums", when, taiko(0.25 + 0.6 * (k / 64) ** 1.5), 0.10 + 0.34 * (k / 64) ** 1.6, 0.3 * (-1) ** k, 0.7)
    s.add("drums", 40.0, big(1.0), 0.7, 0, 1.0)              # through
    for m, g in ((38, 1.0), (45, 0.9), (50, 0.9), (54, 0.45), (57, 0.8), (62, 0.7), (64, 0.4), (69, 0.5), (74, 0.35)):
        s.add("choir", 40.0, pad("oo", m, 17.0, 0.35, 13.0, "ah"), 0.40 * g, 0, 0.9)
        s.add("bows", 40.0, pad("warm", m, 15.0, 0.25, 12.0, "strings"), 0.26 * g, 0, 0.7)
    for k, m in enumerate((50, 57, 62, 66, 69, 74, 76, 81, 86, 88, 93)):
        s.add("koto", 40.0 + 0.045 * k, pluck("koto", m, None, 0.7), 0.34, 0.08 * (k - 5))
        s.add("bells", 40.0 + 0.045 * k, struck("glass", m, None, 0.6), 0.11, -0.08 * (k - 5))
    for t0, m in ((43.5, 74), (45, 81), (46, 79), (47.5, 86), (50.5, 86), (51.8, 79), (52.6, 81), (53.8, 74)):     # out, and in again
        s.add("bells", t0, struck("glass", m, None, 0.45), 0.18, 0.2)
        s.add("koto", t0, pluck("koto", m - 12, None, 0.45), 0.32, -0.15)
    s.add("bells", 40.2, np.concatenate([bowed_glass(74, 12, 1.5, 8), np.zeros((SR, 2))]), 0.09, 0, 1.0)
    s.dry[-int(3 * SR):] *= np.linspace(1, 0, int(3 * SR))[:, None] ** 1.5
    s.echo[-int(2 * SR):] *= np.linspace(1, 0, int(2 * SR))[:, None]
    return s.finish("ascent", -17.0)


def bake(name):
    kit.seed("music " + name)
    return PIECES[name]()


if __name__ == "__main__":
    with Pool(3) as pool:
        for line_ in pool.imap_unordered(bake, sys.argv[1:] or list(PIECES)):
            print(line_, flush=True)
