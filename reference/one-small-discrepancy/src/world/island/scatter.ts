/** 地表散布：草丛与碎石。全部是实例数据，顺序打乱，只取前 N 个就是均匀的低细节版本。 */
import { fbm2, smoothstep, vnoise2 } from '../noise.ts';
import { Rng } from '../rng.ts';
import { DOME_R } from '../scale.ts';
import { FIELD_HALF, PLACES, terrain } from './terrain.ts';

export interface Instances {
  data: Float32Array;
  count: number;
}

const { observatory, lighthouse, cottage, boulder } = PLACES;

export function shuffle(data: number[], stride: number, rng: Rng): Float32Array {
  const n = data.length / stride;
  const order = Array.from({ length: n }, (_, i) => i);
  for (let i = n - 1; i > 0; i--) {
    const j = Math.floor(rng.next() * (i + 1));
    [order[i], order[j]] = [order[j], order[i]];
  }
  const out = new Float32Array(data.length);
  order.forEach((from, to) => {
    for (let k = 0; k < stride; k++) out[to * stride + k] = data[from * stride + k];
  });
  return out;
}

/** 建筑脚下不长草、不放石头 */
export function occupied(x: number, z: number, margin = 0): boolean {
  if (Math.hypot(x - observatory.x, z - observatory.z) < 3.4 + margin) return true;
  if (Math.hypot(x - lighthouse.x, z - lighthouse.z) < 2.9 + margin) return true;
  return false;
}

/** 草丛，每丛 8 个数：xyz + 高度，朝向、倾斜、色相、相位 */
export function grass(): Instances {
  const t = terrain();
  const rng = new Rng(7001);
  const out: number[] = [];
  for (let i = 0; i < 420000 && out.length / 8 < 60000; i++) {
    const x = rng.range(-42, 30);
    const z = rng.range(-44, 44);
    if (Math.hypot(x, z) > DOME_R - 3) continue;
    const y = t.height(x, z);
    if (y < 1.1) continue;
    const n = t.normal(x, z);
    if (n[1] < 0.8) continue;
    if (occupied(x, z, -0.1)) continue;
    const clump = vnoise2(x * 0.55, z * 0.55, 81) * 0.6 + vnoise2(x * 0.14, z * 0.14, 82) * 0.6;
    const keep = smoothstep(0.3, 0.62, clump) * smoothstep(0.8, 0.9, n[1]);
    const cell = (v: number) => Math.round(((v + FIELD_HALF) / (2 * FIELD_HALF)) * (t.n - 1));
    const k = cell(z) * t.n + cell(x);
    const worn = t.trail[k];
    if (rng.next() > keep * (1 - worn * 1.4)) continue;
    const near = Math.hypot(x - cottage.x, z - cottage.z) < 3 ? 0.6 : 1;
    out.push(
      x,
      y - 0.02,
      z,
      rng.range(0.16, 0.4) * (0.65 + 0.6 * clump) * near,
      rng.range(0, 6.2832),
      rng.range(0.1, 0.55),
      0.5 + 0.5 * fbm2(x * 0.2, z * 0.2, 3, 90) + rng.range(-0.15, 0.15),
      rng.next(),
    );
  }
  const data = shuffle(out, 8, rng);
  return { data, count: data.length / 8 };
}

/** 石头的形状数。每个形状有三种精细度，个头越小用得越粗 */
export const STONE_SHAPES = 4;
/** 从精到粗，球面细分几次 */
export const STONE_LEVELS = [3, 2, 1];
const stoneLod = (size: number) => (size > 0.7 ? 0 : size > 0.24 ? 1 : 2);

/** 石头，每块 8 个数：xyz + 大小，朝向、压扁、明暗、形状编号 */
export function stones(): Instances {
  const t = terrain();
  const rng = new Rng(7002);
  const out: number[] = [];
  const put = (x: number, z: number, size: number, sink: number) => {
    if (Math.hypot(x, z) > DOME_R - 1.5 - size) return;
    const y = t.height(x, z);
    const yaw = rng.range(0, 6.2832);
    const flat = rng.range(0.6, 0.95);
    const tone = rng.range(0.72, 1.12);
    const shape = rng.int(0, STONE_SHAPES - 1) + stoneLod(size) * STONE_SHAPES;
    out.push(x, y - size * sink, z, size, yaw, flat, tone, shape);
  };
  // 沿水线的礁石
  for (let i = 0; i < 90000 && out.length / 8 < 700; i++) {
    const x = rng.range(-56, 56);
    const z = rng.range(-60, 48);
    const y = t.height(x, z);
    if (y < -1.5 || y > 0.8) continue;
    if (Math.hypot(x - 5.8, z - 44) < 4 && x > 3) continue;
    if (rng.next() > 0.16 + 0.8 * vnoise2(x * 0.24, z * 0.24, 14)) continue;
    const big = rng.next();
    put(x, z, big > 0.94 ? rng.range(0.9, 1.7) : big > 0.7 ? rng.range(0.45, 0.85) : rng.range(0.16, 0.42), 0.3);
  }
  // 崖脚与草坡上的碎石
  for (let i = 0; i < 90000 && out.length / 8 < 1900; i++) {
    const x = rng.range(-42, 30);
    const z = rng.range(-42, 42);
    const y = t.height(x, z);
    if (y < 1 || occupied(x, z, 0.4)) continue;
    if (Math.hypot(x - boulder.x, z - boulder.z) < 3) continue;
    const n = t.normal(x, z);
    if (rng.next() > smoothstep(0.93, 0.62, n[1]) * 0.8 + 0.05) continue;
    const big = rng.next();
    put(x, z, big > 0.965 ? rng.range(0.5, 1.0) : big > 0.7 ? rng.range(0.2, 0.42) : rng.range(0.07, 0.18), 0.35);
  }
  const data = shuffle(out, 8, rng);
  return { data, count: data.length / 8 };
}
