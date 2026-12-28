"""A quick look at baked models without starting the engine: a second or two, no waiting for a free screen.

    python3 tools/bake/view.py out.png mill mill_wheel          several models stand in a row, a traveller of 1.5 m beside them
      --views=30,12;120,12;210,18;300,40    yaw,pitch[,closeness] in degrees; closeness 2 is twice as near
      --look=door        aim at a mark instead of the middle      --marks     write the marks into the picture
      --solid            show what can be bumped into             --size=640x450      --cols=2      --evening

Shapes, proportions, colours and shade are right; grain, haze and water are the engine's: finish with tools/dev.sh show.
"""
import json
import os
import sys

import numpy as np
from numba import njit, prange
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
MESH = os.path.join(HERE, "..", "..", "build", "mesh")
SUN = np.array([0.55, 0.62, 0.56]) / np.linalg.norm([0.55, 0.62, 0.56])
LOW, HIGH, GROUND, UP = np.array([0.80, 0.78, 0.72]), np.array([0.42, 0.54, 0.66]), np.array([0.20, 0.21, 0.15]), np.array([0.0, 1.0, 0.0])
ABOVE, BELOW, WARM = np.array([0.34, 0.42, 0.52]), np.array([0.26, 0.22, 0.17]), np.array([1.75, 1.45, 1.05])
NIGHT, FIRE, EMBER = np.array([0.05, 0.07, 0.11]), np.array([5.0, 3.0, 1.4]), np.array([0.5, 0.4, 0.25])


def read(name):
    """triangles of one model: corners, normals, colours (linear, ao), glow; and its marks, lamps and shapes"""
    level = 0
    if "@" in name:
        name, level = name.split("@")[0], int(name.split("@")[1])
    raw = open(os.path.join(MESH, name + ".mesh"), "rb").read()
    n = int(np.frombuffer(raw[:4], "<u4")[0])
    info = json.loads(raw[4:4 + n])
    blob = raw[4 + n:]
    get = lambda s, t, w: np.frombuffer(blob[s[0]:s[0] + s[1]], t).reshape(-1, w)
    P, N, A, G = [], [], [], []
    for s in info["levels"][min(level, len(info["levels"]) - 1)]["surfaces"]:
        idx = get(s["idx"], "<i4", 3)
        col = get(s["col"], "u1", 4) / 255.0
        aux = get(s["aux"], "u1", 4) / 255.0
        a = np.column_stack([col[:, :3] ** 2, col[:, 3]])
        g = aux[:, 1] + (0.8 if s["kind"] in ("paper", "glow") else 0.0)
        P.append(get(s["pos"], "<f4", 3)[idx]); N.append(get(s["nrm"], "<f4", 3)[idx]); A.append(a[idx]); G.append(g[idx])
    solid = []
    for s in info["shapes"]:
        q = {k: (get(v, "<f4", 3) if k in ("tri", "points") else v) for k, v in s.items()}
        solid.append(q)
    return dict(name=name, P=np.concatenate(P).astype(float), N=np.concatenate(N).astype(float), A=np.concatenate(A), G=np.concatenate(G), marks=info["marks"], lamps=info["lamps"], shapes=solid)


def traveller():
    """somebody 1.5 m tall, to measure by"""
    seg = 14
    ring = lambda r, y: np.array([[r * np.cos(a), y, r * np.sin(a)] for a in np.linspace(0, 2 * np.pi, seg, endpoint=False)])
    rows = [(0.26, 0.0), (0.21, 0.6), (0.13, 1.05), (0.11, 1.12), (0.13, 1.25), (0.33, 1.28), (0.02, 1.5)]
    tri, col = [], []
    for (r0, y0), (r1, y1) in zip(rows, rows[1:]):
        a, b = ring(r0, y0), ring(r1, y1)
        for i in range(seg):
            j = (i + 1) % seg
            tri += [[a[i], b[i], b[j]], [a[i], b[j], a[j]]]
            col += [[0.6, 0.45, 0.25] if y0 > 1.2 else [0.075, 0.14, 0.19]] * 2
    P = np.array(tri)
    n = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
    n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
    n[(n[:, [0, 2]] * P.mean(1)[:, [0, 2]]).sum(1) < 0] *= -1
    A = np.ones((len(P), 3, 4)); A[:, :, :3] = np.array(col)[:, None]
    return P, np.repeat(n[:, None], 3, 1), A, np.zeros((len(P), 3))


@njit(cache=True, fastmath=True)
def fill(S, W, H, depth, which, bary):
    """nearest triangle for every pixel; S are screen corners (x, y, 1/z)"""
    for t in range(len(S)):
        x0, y0, w0 = S[t, 0]; x1, y1, w1 = S[t, 1]; x2, y2, w2 = S[t, 2]
        if w0 <= 0 or w1 <= 0 or w2 <= 0:
            continue
        area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
        if abs(area) < 1e-9:
            continue
        xa, xb = max(int(min(x0, x1, x2)), 0), min(int(max(x0, x1, x2)) + 1, W - 1)
        ya, yb = max(int(min(y0, y1, y2)), 0), min(int(max(y0, y1, y2)) + 1, H - 1)
        for y in range(ya, yb + 1):
            for x in range(xa, xb + 1):
                px, py = x + 0.5, y + 0.5
                b0 = ((x1 - px) * (y2 - py) - (x2 - px) * (y1 - py)) / area
                b1 = ((x2 - px) * (y0 - py) - (x0 - px) * (y2 - py)) / area
                b2 = 1.0 - b0 - b1
                if b0 < -1e-6 or b1 < -1e-6 or b2 < -1e-6:
                    continue
                w = b0 * w0 + b1 * w1 + b2 * w2
                if w > depth[y, x]:
                    depth[y, x] = w; which[y, x] = t
                    bary[y, x, 0] = b0 * w0 / w; bary[y, x, 1] = b1 * w1 / w; bary[y, x, 2] = b2 * w2 / w


@njit(cache=True, parallel=True, fastmath=True)
def shade(W, H, depth, which, bary, P, N, A, G, eye, right, up, ahead, f, floor, sm, sm_at, sm_x, sm_y, sun, evening, out):
    n = sm.shape[0]
    for y in prange(H):
        for x in range(W):
            dx, dy = (x + 0.5 - W / 2) / f, -(y + 0.5 - H / 2) / f
            d = ahead + right * dx + up * dy
            t = which[y, x]
            hit_floor = False
            if d[1] < -1e-5:
                k = (floor - eye[1]) / d[1]
                if k > 0 and (t < 0 or 1.0 / k > depth[y, x]):
                    hit_floor = True
            if t < 0 and not hit_floor:
                s = min(max(d[1] / np.sqrt((d * d).sum()) * 1.6 + 0.12, 0.0), 1.0)
                out[y, x] = LOW * (1 - s) + HIGH * s
                if evening:
                    out[y, x] *= 0.10
                continue
            if hit_floor:
                p = eye + d * k
                q = (int(np.floor(p[0])) + int(np.floor(p[2]))) & 1
                alb = GROUND * (1.0 if q else 0.88)
                nn = UP; ao = 1.0; glow = 0.0
            else:
                b = bary[y, x]
                p = P[t, 0] * b[0] + P[t, 1] * b[1] + P[t, 2] * b[2]
                nn = N[t, 0] * b[0] + N[t, 1] * b[1] + N[t, 2] * b[2]
                nn = nn / (np.sqrt((nn * nn).sum()) + 1e-9)
                if (nn * d).sum() > 0.25 * np.sqrt((d * d).sum()):
                    nn = -nn
                c = A[t, 0] * b[0] + A[t, 1] * b[1] + A[t, 2] * b[2]
                alb = c[:3]; ao = c[3]
                glow = G[t, 0] * b[0] + G[t, 1] * b[1] + G[t, 2] * b[2]
            # the sun's own picture tells what lies in shade
            q = p + nn * 0.03 - sm_at[:3]
            u = (q * sm_x).sum() * sm_at[3] + n / 2; v = (q * sm_y).sum() * sm_at[3] + n / 2
            far = (q * sun).sum()
            lit = 0.0
            for j in range(-1, 2):
                for i in range(-1, 2):
                    a, c2 = int(u) + i, int(v) + j
                    lit += 1.0 if a < 0 or c2 < 0 or a >= n or c2 >= n or sm[c2, a] < far + 0.05 else 0.0
            lit /= 9.0
            nl = max((nn * sun).sum(), 0.0) * lit
            sky = 0.5 + 0.5 * nn[1]
            e = (ABOVE * sky + BELOW * (1 - sky)) * ao + WARM * nl
            if evening:
                e = e * NIGHT
                out[y, x] = alb * e + alb * glow * FIRE
            else:
                out[y, x] = alb * e + alb * glow * EMBER


@njit(cache=True, fastmath=True)
def sun_map(S, n, sm):
    for t in range(len(S)):
        x0, y0, z0 = S[t, 0]; x1, y1, z1 = S[t, 1]; x2, y2, z2 = S[t, 2]
        area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
        if abs(area) < 1e-9:
            continue
        for y in range(max(int(min(y0, y1, y2)), 0), min(int(max(y0, y1, y2)) + 1, n - 1) + 1):
            for x in range(max(int(min(x0, x1, x2)), 0), min(int(max(x0, x1, x2)) + 1, n - 1) + 1):
                px, py = x + 0.5, y + 0.5
                b0 = ((x1 - px) * (y2 - py) - (x2 - px) * (y1 - py)) / area
                b1 = ((x2 - px) * (y0 - py) - (x0 - px) * (y2 - py)) / area
                b2 = 1.0 - b0 - b1
                if b0 < -0.02 or b1 < -0.02 or b2 < -0.02:
                    continue
                z = b0 * z0 + b1 * z1 + b2 * z2
                if z > sm[y, x]:
                    sm[y, x] = z


def cross(at, size=0.12):
    e = np.eye(3) * size
    return [(at - e[i], at + e[i]) for i in range(3)]


def picture(scene, view, W, H, look, near_all, opts):
    P, N, A, G, marks, lo, hi, floor = scene
    yaw, pitch = np.radians(view[0]), np.radians(view[1])
    close = view[2] if len(view) > 2 else 1.0
    ss = 2
    w, h = W * ss, H * ss
    f = 0.5 * h / np.tan(np.radians(35) / 2)
    mid = (lo + hi) / 2 if look is None else look
    size = np.linalg.norm(hi - lo) if look is None else near_all
    away = size / 2 / np.sin(np.radians(35) / 2) * 0.72 / close
    ahead = -np.array([np.sin(yaw) * np.cos(pitch), np.sin(pitch), np.cos(yaw) * np.cos(pitch)])
    eye = mid - ahead * away
    eye[1] = max(eye[1], floor + 0.15) if opts["floor"] else eye[1]
    ahead = mid - eye; ahead /= np.linalg.norm(ahead)
    right = np.cross(ahead, [0, 1, 0]); right /= np.linalg.norm(right)
    up = np.cross(right, ahead)

    def screen(q):
        r = q - eye
        z = r @ ahead
        iz = np.where(z > 0.02, 1.0 / np.maximum(z, 0.02), 0.0)
        return np.stack([(r @ right) * iz * f + w / 2, -(r @ up) * iz * f + h / 2, iz], -1)

    depth, which, bary = np.zeros((h, w)), np.full((h, w), -1, np.int64), np.zeros((h, w, 3))
    fill(screen(P), w, h, depth, which, bary)
    sx = np.cross([0, 1, 0], SUN); sx /= np.linalg.norm(sx)
    sy = np.cross(SUN, sx)
    n = 1400
    k = n * 0.46 / (np.linalg.norm(hi - lo) / 2)
    c = (lo + hi) / 2
    sm = np.full((n, n), -1e9)
    sun_map(np.stack([(P - c) @ sx * k + n / 2, (P - c) @ sy * k + n / 2, (P - c) @ SUN], -1), n, sm)
    out = np.zeros((h, w, 3))
    shade(w, h, depth, which, bary, P, N, A, G, eye, right, up, ahead, f, floor if opts["floor"] else -1e9, sm, np.append(c, k), sx, sy, SUN, opts["evening"], out)
    out = out.reshape(H, ss, W, ss, 3).mean((1, 3))
    out = 1 - np.exp(-out * (1.25 if not opts["evening"] else 2.2))
    im = Image.fromarray((np.clip(out, 0, 1) ** (1 / 2.2) * 255).astype("u1"))
    d = ImageDraw.Draw(im)

    def line(a, b, colour):
        q = screen(np.array([a, b], float))
        if q[0, 2] > 0 and q[1, 2] > 0:
            d.line([q[0, 0] / ss, q[0, 1] / ss, q[1, 0] / ss, q[1, 1] / ss], fill=colour)

    if opts["solid"]:
        for a, b in scene_lines(scene_shapes):
            line(a, b, (220, 60, 40))
    if opts["marks"]:
        for name, at in marks:
            for a, b in cross(at):
                line(a, b, (200, 30, 160))
            q = screen(at[None])[0]
            if q[2] > 0:
                d.text((q[0] / ss + 5, q[1] / ss - 6), name, fill=(110, 0, 90))
    return im


scene_shapes = []


def scene_lines(shapes):
    out = []
    for s, off in shapes:
        if "tri" in s:
            t = s["tri"].reshape(-1, 3, 3) + off
            for a, b, c in t[:: max(1, len(t) // 4000)]:
                out += [(a, b), (b, c), (c, a)]
        elif "points" in s:
            p = s["points"] + off
            out += [(p[i], p[(i + 1) % len(p)]) for i in range(len(p))]
        elif "size" in s:
            x, y, z = np.array(s["size"], float) / 2
            m = np.eye(3)
            if s.get("yaw"):
                a = s["yaw"]; m = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
            q = np.array([[i, j, k] for i in (-x, x) for j in (-y, y) for k in (-z, z)]) @ m.T + np.array(s.get("at", s.get("centre", [0, 0, 0])), float) + off
            out += [(q[a], q[b]) for a, b in ((0, 1), (2, 3), (4, 5), (6, 7), (0, 2), (1, 3), (4, 6), (5, 7), (0, 4), (1, 5), (2, 6), (3, 7))]
        elif "radius" in s:
            c = np.array(s.get("at", s.get("base", [0, 0, 0])), float) + off
            r, hh = s["radius"], s.get("height", 1.0)
            ring = [np.array([r * np.cos(a), 0, r * np.sin(a)]) for a in np.linspace(0, 2 * np.pi, 17)]
            for a, b in zip(ring, ring[1:]):
                out += [(c + a - [0, hh / 2, 0], c + b - [0, hh / 2, 0]), (c + a + [0, hh / 2, 0], c + b + [0, hh / 2, 0]), (c + a - [0, hh / 2, 0], c + a + [0, hh / 2, 0])]
    return out


def main():
    global scene_shapes
    opts = dict(marks=False, solid=False, evening=False, floor=True, views="30,12;120,12;210,18;300,40", look="", size="640x450", cols="2")
    names = []
    for a in sys.argv[2:]:
        if a.startswith("--"):
            k, _, v = a[2:].partition("=")
            opts[k] = v if v else True
        else:
            names.append(a)
    if opts["floor"] == "none":
        opts["floor"] = False
    W, H = map(int, str(opts["size"]).split("x"))
    P, N, A, G, marks = [], [], [], [], []
    x = 0.0
    look = None
    for name in names:
        m = read(name)
        lo, hi = m["P"].min((0, 1)), m["P"].max((0, 1))
        off = np.array([x - lo[0], 0, 0]) if len(names) > 1 else np.zeros(3)
        x += (hi[0] - lo[0]) * 1.12 + 0.3
        P.append(m["P"] + off); N.append(m["N"]); A.append(m["A"]); G.append(m["G"])
        for k, v in m["marks"].items():
            at = np.array(v["at"] if isinstance(v, dict) else v[:3], float) + off
            marks.append((k, at))
            if k == opts["look"]:
                look = at
        scene_shapes += [(s, off) for s in m["shapes"]]
    P1 = np.concatenate(P)
    lo, hi = P1.min((0, 1)), P1.max((0, 1))
    tall = hi[1] - lo[1]
    if tall > 0.6 and opts["floor"]:
        t = traveller()
        s = np.array([hi[0] + 0.7, max(lo[1], 0) if lo[1] > -0.5 else 0.0, hi[2] * 0.4])
        P.append(t[0] + s); N.append(t[1]); A.append(t[2]); G.append(t[3])
        hi = np.maximum(hi, s + [0.4, 1.5, 0.4])
    scene = (np.concatenate(P), np.concatenate(N), np.concatenate(A), np.concatenate(G), marks, lo, hi, min(0.0, lo[1]) if lo[1] > -0.5 else 0.0)
    views = [tuple(float(q) for q in v.split(",")) for v in str(opts["views"]).split(";")]
    ims = [picture(scene, v, W, H, look, min(np.linalg.norm(hi - lo), 6.0), opts) for v in views]
    cols = min(int(opts["cols"]), len(ims))
    rows = (len(ims) + cols - 1) // cols
    sheet = Image.new("RGB", (W * cols, H * rows))
    for i, im in enumerate(ims):
        sheet.paste(im, ((i % cols) * W, (i // cols) * H))
    sheet.save(sys.argv[1])
    print(f"{sys.argv[1]}: {', '.join(names)}, {len(scene[0])} triangles, {hi[0] - lo[0]:.1f} x {tall:.1f} x {hi[2] - lo[2]:.1f} m")


if __name__ == "__main__":
    main()
