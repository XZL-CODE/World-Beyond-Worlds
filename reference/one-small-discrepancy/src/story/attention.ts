/**
 * 记下访客看过哪里。只留在内存里，不保存也不上传。
 * 到第六层时，每个看得最久的地方会长出一盏灯笼。
 */
import { Rng } from '../world/rng.ts';
import { occupied } from '../world/island/scatter.ts';
import { PLACES, TRAILS, terrain } from '../world/island/terrain.ts';
import type { V3 } from '../world/scale.ts';

const CELL = 1.6;
const GAP = 2.1;

interface Ray {
  from: V3;
  dir: V3;
}

/** 视线与地形或海面的交点 */
export function cast({ from, dir }: Ray, far = 260): { at: V3; dist: number; sea: boolean } | null {
  const T = terrain();
  let t = 0;
  let last = 0;
  for (let i = 0; i < 160 && t < far; i++) {
    const p: V3 = [from[0] + dir[0] * t, from[1] + dir[1] * t, from[2] + dir[2] * t];
    const h = Math.max(T.height(p[0], p[2]), 0);
    const gap = p[1] - h;
    if (gap <= 0) {
      let a = last;
      let b = t;
      for (let k = 0; k < 12; k++) {
        const m = (a + b) / 2;
        const y = from[1] + dir[1] * m;
        if (y > Math.max(T.height(from[0] + dir[0] * m, from[2] + dir[2] * m), 0)) a = m;
        else b = m;
      }
      const at: V3 = [from[0] + dir[0] * b, from[1] + dir[1] * b, from[2] + dir[2] * b];
      return { at, dist: b, sea: T.height(at[0], at[2]) <= 0 };
    }
    last = t;
    t += Math.max(0.25, gap * 0.45);
  }
  return null;
}

/** 这里能不能立一盏灯笼 */
function buildable(x: number, z: number): boolean {
  const T = terrain();
  if (T.height(x, z) < 0.9 || T.normal(x, z)[1] < 0.72 || occupied(x, z, 0.5)) return false;
  if (Math.hypot(x - PLACES.cottage.x, z - PLACES.cottage.z) < 3.2) return false;
  return Math.hypot(x - PLACES.tree.x, z - PLACES.tree.z) > 1;
}

export class Attention {
  private readonly cells = new Map<string, { x: number; z: number; w: number; first: number }>();
  private order = 0;

  look(at: V3, seconds: number): void {
    const key = `${Math.round(at[0] / CELL)},${Math.round(at[2] / CELL)}`;
    const c = this.cells.get(key);
    if (!c) {
      this.cells.set(key, { x: at[0], z: at[2], w: seconds, first: this.order++ });
      return;
    }
    // 落点取加权平均，灯会立在目光真正停住的地方
    const k = seconds / (c.w + seconds);
    c.x += (at[0] - c.x) * k;
    c.z += (at[2] - c.z) * k;
    c.w += seconds;
  }

  get count(): number {
    return this.cells.size;
  }

  /** 选出灯笼的位置，按第一次看到的先后排列。seen 是其中有几盏真的立在看过的地方 */
  spots(max: number): { at: V3[]; seen: number } {
    const T = terrain();
    const picked: { x: number; z: number; first: number }[] = [];
    const free = (x: number, z: number) => picked.every((p) => Math.hypot(p.x - x, p.z - z) > GAP);
    const all = [...this.cells.values()].filter((c) => c.w > 0.05).sort((a, b) => b.w - a.w);
    for (const c of all) {
      if (picked.length >= max) break;
      if (buildable(c.x, c.z) && free(c.x, c.z)) picked.push(c);
    }
    const seen = picked.length;
    // 看得太少的人，沿小路补上几盏
    if (picked.length < max * 0.5) {
      const rng = new Rng(5);
      for (const line of TRAILS) {
        for (let i = 0; i < line.length - 1; i++) {
          const [ax, az] = line[i];
          const [bx, bz] = line[i + 1];
          const l = Math.hypot(bx - ax, bz - az);
          for (let d = 0; d < l && picked.length < max * 0.62; d += 3.1) {
            const side = (rng.next() > 0.5 ? 1 : -1) * rng.range(0.85, 1.2);
            const x = ax + ((bx - ax) * d) / l - ((bz - az) / l) * side;
            const z = az + ((bz - az) * d) / l + ((bx - ax) / l) * side;
            if (buildable(x, z) && free(x, z)) picked.push({ x, z, first: 1000 + picked.length });
          }
        }
      }
    }
    picked.sort((a, b) => a.first - b.first);
    return { at: picked.map((p): V3 => [p.x, T.height(p.x, p.z), p.z]), seen };
  }
}
