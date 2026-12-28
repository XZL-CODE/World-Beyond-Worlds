/** 岩石：球面被随机平面削切，再加细节扰动。巨石是其中最精细的一块。 */
import { Part, dot, norm, smoothNormals } from '../kit.ts';
import { fbm3, vnoise3 } from '../noise.ts';
import { Rng } from '../rng.ts';
import type { V3 } from '../scale.ts';

/** 细分二十面体，返回单位球上的点和三角形 */
function icosphere(level: number): { v: V3[]; f: [number, number, number][] } {
  const t = (1 + Math.sqrt(5)) / 2;
  const v: V3[] = (
    [
      [-1, t, 0],
      [1, t, 0],
      [-1, -t, 0],
      [1, -t, 0],
      [0, -1, t],
      [0, 1, t],
      [0, -1, -t],
      [0, 1, -t],
      [t, 0, -1],
      [t, 0, 1],
      [-t, 0, -1],
      [-t, 0, 1],
    ] as V3[]
  ).map(norm);
  let f: [number, number, number][] = [
    [0, 11, 5],
    [0, 5, 1],
    [0, 1, 7],
    [0, 7, 10],
    [0, 10, 11],
    [1, 5, 9],
    [5, 11, 4],
    [11, 10, 2],
    [10, 7, 6],
    [7, 1, 8],
    [3, 9, 4],
    [3, 4, 2],
    [3, 2, 6],
    [3, 6, 8],
    [3, 8, 9],
    [4, 9, 5],
    [2, 4, 11],
    [6, 2, 10],
    [8, 6, 7],
    [9, 8, 1],
  ];
  for (let l = 0; l < level; l++) {
    const mids = new Map<number, number>();
    const mid = (a: number, b: number) => {
      const key = a < b ? a * 1e6 + b : b * 1e6 + a;
      const hit = mids.get(key);
      if (hit !== undefined) return hit;
      v.push(norm([(v[a][0] + v[b][0]) / 2, (v[a][1] + v[b][1]) / 2, (v[a][2] + v[b][2]) / 2]));
      mids.set(key, v.length - 1);
      return v.length - 1;
    };
    const next: [number, number, number][] = [];
    for (const [a, b, c] of f) {
      const [x, y, z] = [mid(a, b), mid(b, c), mid(c, a)];
      next.push([a, x, z], [b, y, x], [c, z, y], [x, y, z]);
    }
    f = next;
  }
  return { v, f };
}

/** 半径约 1 的石头。cuts 越多越圆润，越少越有棱角 */
export function rock(seed: number, level: number, cuts: number, squash: V3, detail = 1): Part {
  const rng = new Rng(seed);
  const planes: { n: V3; d: number }[] = [];
  for (let i = 0; i < cuts; i++) {
    planes.push({ n: norm([rng.gauss(), rng.gauss(), rng.gauss()]), d: rng.range(0.52, 0.86) });
  }
  const { v, f } = icosphere(level);
  const p = new Part();
  for (const u of v) {
    let q: V3 = [u[0] * 1.02, u[1] * 1.02, u[2] * 1.02];
    for (const { n, d } of planes) {
      const over = dot(q, n) - d;
      if (over > 0) {
        // 留一点余量，让棱边略微磨圆
        const k = over * (1 - 0.06 / (0.06 + over));
        q = [q[0] - n[0] * k, q[1] - n[1] * k, q[2] - n[2] * k];
      }
    }
    const big = 0.075 * fbm3(u[0] * 2.1 + seed, u[1] * 2.1, u[2] * 2.1, 3, seed);
    const crack = Math.abs(vnoise3(u[0] * 2.6 + 9, u[1] * 2.6 + seed, u[2] * 2.6, seed + 5) - 0.5);
    const fine = detail * 0.03 * fbm3(u[0] * 9, u[1] * 9 + seed, u[2] * 9, 4, seed + 9);
    const k = 1 + big + fine - detail * 0.05 * Math.max(0, 1 - crack * 18);
    const r: V3 = [q[0] * k * squash[0], q[1] * k * squash[1], q[2] * k * squash[2]];
    p.vert(r, u, [u[0], u[1]], [0, 0]);
  }
  for (const [a, b, c] of f) p.tri(a, b, c);
  p.chart(0, 1, 1);
  return smoothNormals(p);
}
