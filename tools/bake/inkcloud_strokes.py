"""The brush strokes of Inkcloud Heights, one tile that repeats: worlds/inkcloud/strokes.png.
R long hemp-fibre strokes that run down a slope, G axe-cut strokes for cliffs, B moss dots, A the grain of the paper.
Every stroke has a rank: a pixel holds 0.65 rank + 0.35 ink, so a shader that lowers its threshold gets more strokes, and wider ones.
v runs down the fall of the rock."""
import os
import numpy as np
from scipy.ndimage import gaussian_filter, gaussian_filter1d
from PIL import Image

N = 1024
rng = np.random.default_rng(505)


def hairs(rows, cols, fine, along):
	"""What single hairs of the brush do: lines that run with the stroke and fade in and out."""
	h = rng.normal(size=(rows + 8, cols + 8))
	h = gaussian_filter(h, (along, fine))[4:-4, 4:-4]
	return (h - h.mean()) / (h.std() + 1e-6)


def put(sheet, x0, y0, patch):
	"""Lays a stroke on the tile, over the edges and round again."""
	ys = (np.arange(patch.shape[0]) + int(y0)) % N
	xs = (np.arange(patch.shape[1]) + int(x0)) % N
	at = np.ix_(ys, xs)
	sheet[at] = np.maximum(sheet[at], patch)


def ranked(ink, body, rank):
	return (0.65 * rank + 0.35 * np.clip(ink, 0, 1)) * np.clip(body, 0, 1)


def pull(length, width, lean, bow, taper, dry, rank, chisel=0.0):
	"""One stroke pulled downwards. taper(s) is its width along the way, dry where the brush runs out, chisel: all ink on one edge."""
	reach = int(width * 1.6 + abs(lean) * length + abs(bow) * length + 10)
	y, x = np.mgrid[0:int(length), -reach:reach]
	s = y / length
	wob = gaussian_filter1d(rng.normal(size=int(length)), length * 0.10)
	wob = wob / (np.abs(wob).max() + 1e-6) * width * 0.55
	mid = lean * length * (s - 0.5) + bow * length * np.sin(np.pi * s) + wob[:, None]
	half = np.maximum(width * taper(s), 0.3) * (1 + 0.13 * gaussian_filter1d(rng.normal(size=int(length)), 5)[:, None] * 3)
	c = (x - mid) / half
	hair = hairs(int(length), 2 * reach, 0.9, length * 0.12)
	thirst = np.clip((s - (1 - dry)) / max(dry, 1e-3), 0, 1)
	edge = np.clip((1 - np.abs(c)) * half / 1.6, 0, 1)
	ink = 0.62 + 0.38 * np.abs(c) ** 3 + 0.12 * hair - 0.35 * s
	if chisel > 0:
		ink = ink * (1 - chisel) + chisel * np.clip(1.05 - 0.55 * (c + 1) + 0.18 * hair, 0, 1)
		thirst = np.maximum(thirst, np.clip((c + 0.25) * 0.8, 0, 1) * chisel)
	bare = np.clip((hair + 1.7 - 2.9 * thirst) * 1.6, 0, 1)
	body = edge * np.where(thirst > 0.02, bare, 1.0)
	return ranked(ink, body, rank), reach


def hemp():
	"""披麻皴: families of long loose lines, side by side, each starting a little lower than the last."""
	sheet = np.zeros((N, N))
	for _ in range(64):
		x, y, rank = rng.uniform(0, N), rng.uniform(0, N), rng.uniform(0, 1)
		lean, side = rng.normal(0, 0.10), rng.choice([-1, 1])
		length = rng.uniform(170, 400)
		for i in range(rng.integers(4, 9)):
			l = length * rng.uniform(0.6, 1.1)
			p, r = pull(l, rng.uniform(2.6, 5.6), lean + rng.normal(0, 0.03), rng.normal(0, 0.035),
					lambda s: np.minimum(1, s * 9 + 0.35) * (1 - s) ** 0.55 + 0.05, rng.uniform(0.35, 0.8), np.clip(rank + rng.normal(0, 0.13), 0, 1))
			put(sheet, x - r, y, p)
			x += side * rng.uniform(11, 27)
			y += rng.uniform(-10, 60)
	return sheet


def axe():
	"""斧劈皴: the side of the brush set down hard and dragged off, dark along one edge, dry on the other."""
	sheet = np.zeros((N, N))
	for _ in range(74):
		x, y, rank = rng.uniform(0, N), rng.uniform(0, N), rng.uniform(0, 1)
		lean = rng.normal(0.14, 0.10)
		for i in range(rng.integers(2, 7)):
			l = rng.uniform(70, 210)
			p, r = pull(l, rng.uniform(7, 19), lean + rng.normal(0, 0.05), rng.normal(0, 0.02),
					lambda s: np.minimum(1, s * 4 + 0.22) * (1 - 0.55 * s), rng.uniform(0.45, 0.85), np.clip(rank + rng.normal(0, 0.12), 0, 1), 0.75)
			put(sheet, x - r, y, p)
			x += rng.uniform(8, 34)
			y += rng.uniform(-30, 95)
	return sheet


def dots():
	"""苔点: the tip of a full brush touched to the paper, in little crowds."""
	sheet = np.zeros((N, N))
	for _ in range(70):
		x, y, rank = rng.uniform(0, N), rng.uniform(0, N), rng.uniform(0, 1)
		for i in range(rng.integers(3, 12)):
			a, b = rng.uniform(7, 15), rng.uniform(4, 8)
			t = rng.normal(0.3, 0.4)
			r = int(a * 1.7) + 3
			v, u = np.mgrid[-r:r, -r:r]
			p, q = u * np.cos(t) + v * np.sin(t), -u * np.sin(t) + v * np.cos(t)
			rough = gaussian_filter(rng.normal(size=u.shape), 2.2)
			f = np.hypot(p / a, q / (b * (1 + 0.35 * p / a))) + rough * 0.9
			put(sheet, x + rng.normal(0, 62), y + rng.normal(0, 24), ranked(0.55 + 0.45 * np.clip(f, 0, 1) ** 2, (1 - f) * b / 1.4, np.clip(rank + rng.normal(0, 0.15), 0, 1)))
	return sheet


def grain():
	"""Fibres and tooth of the paper: what a dry brush catches on."""
	tooth = gaussian_filter(rng.normal(size=(N, N)), 1.1, mode="wrap") * 2.6 + gaussian_filter(rng.normal(size=(N, N)), 4.5, mode="wrap") * 6.5
	fibre = np.zeros((N, N))
	for _ in range(1500):
		a, l = rng.uniform(0, np.pi), int(rng.uniform(20, 70))
		t = np.arange(l)
		bend = a + rng.normal(0, 0.012) * t
		xs = (rng.uniform(0, N) + np.cumsum(np.cos(bend))).astype(int) % N
		ys = (rng.uniform(0, N) + np.cumsum(np.sin(bend))).astype(int) % N
		fibre[ys, xs] = rng.uniform(0.3, 1.0)
	fibre = gaussian_filter(fibre, 0.8, mode="wrap")
	g = tooth / tooth.std() * 0.5 + fibre / fibre.std() * 0.35
	return np.clip(0.5 + g * 0.19, 0, 1)


if __name__ == "__main__":
	out = os.path.join(os.path.dirname(__file__), "../../worlds/inkcloud/strokes.png")
	img = np.stack([hemp(), axe(), dots(), grain()], -1)
	Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(out)
