/** 地形网格。陆地用全分辨率，远离岸线的海底用粗格，圆形裁切到玻璃内壁。 */
import { DOME_R } from '../scale.ts';
import { FIELD_HALF, terrain } from './terrain.ts';

export interface GroundMesh {
  pos: Float32Array;
  nrm: Float32Array;
  /** 每级细节一份索引，共用顶点 */
  lods: Uint32Array[];
}

export function groundMesh(): GroundMesh {
  const t = terrain();
  const n = t.n;
  const cell = (FIELD_HALF * 2) / (n - 1);
  const pos = new Float32Array(n * n * 3);
  const nrm = new Float32Array(n * n * 3);
  /** 沿 (x, z) 方向，海底与玻璃内壁相交处离中心的比例。玻璃是球面，越深收得越窄 */
  const rim = (x: number, z: number): number => {
    let lo = 0;
    let hi = Math.min(1, DOME_R / Math.hypot(x, z));
    for (let i = 0; i < 14; i++) {
      const f = (lo + hi) / 2;
      if (Math.hypot(x * f, t.height(x * f, z * f), z * f) < DOME_R) lo = f;
      else hi = f;
    }
    return lo;
  };
  for (let j = 0; j < n; j++) {
    for (let i = 0; i < n; i++) {
      const k = (j * n + i) * 3;
      const x = -FIELD_HALF + i * cell;
      const z = -FIELD_HALF + j * cell;
      // 玻璃以外的顶点收回到交线上，得到干净的圆边
      const f = Math.hypot(x, z) > DOME_R * 0.85 ? rim(x, z) : 1;
      pos[k] = x * f;
      pos[k + 1] = t.height(x * f, z * f);
      pos[k + 2] = z * f;
      const m = t.normal(x * f, z * f);
      nrm[k] = m[0];
      nrm[k + 1] = m[1];
      nrm[k + 2] = m[2];
    }
  }
  const build = (fine: number, coarse: number): Uint32Array => {
    const idx: number[] = [];
    const quad = (i: number, j: number, s: number) => {
      const a = j * n + i;
      const b = a + s;
      const c = a + s * n;
      const d = c + s;
      const inside = (m: number) => {
        const x = -FIELD_HALF + (m % n) * cell;
        const z = -FIELD_HALF + Math.floor(m / n) * cell;
        return x * x + z * z < (DOME_R + s * cell) * (DOME_R + s * cell);
      };
      if (!(inside(a) && inside(b) && inside(c) && inside(d))) return;
      // 对角线沿坡度较小的方向，崖边少锯齿
      if (Math.abs(t.h[a] - t.h[d]) < Math.abs(t.h[b] - t.h[c])) idx.push(a, c, d, a, d, b);
      else idx.push(a, c, b, b, c, d);
    };
    for (let j = 0; j < n - 1; j += coarse) {
      for (let i = 0; i < n - 1; i += coarse) {
        let top = -99;
        for (let v = 0; v <= coarse; v += fine)
          for (let u = 0; u <= coarse; u += fine) top = Math.max(top, t.h[(j + v) * n + i + u]);
        if (top < -1.6 && coarse > fine) {
          quad(i, j, coarse);
          continue;
        }
        for (let v = 0; v < coarse; v += fine) for (let u = 0; u < coarse; u += fine) quad(i + u, j + v, fine);
      }
    }
    return Uint32Array.from(idx);
  };
  return { pos, nrm, lods: [build(1, 8), build(2, 8), build(4, 16)] };
}
