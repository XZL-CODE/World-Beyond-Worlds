/**
 * 岛的地形：高度场 + 水力侵蚀 + 建筑平台与小路。
 * 单位米，海面 y = 0。主岛从 +z 的码头延伸到 -z 的灯塔岬角，西侧隔水是一座小礁。
 */
import { clamp, fbm2, hash2, mix, ridged2, smoothstep, vnoise2 } from '../noise.ts';
import { Rng } from '../rng.ts';
import type { V3 } from '../scale.ts';

const FIELD_N = 833;
export const FIELD_HALF = 83.2;
const CELL = (FIELD_HALF * 2) / (FIELD_N - 1);

/** 主要地点。y 由平台高度决定 */
export const PLACES = {
  observatory: { x: 17.2, z: 15.6, y: 4.7 },
  lighthouse: { x: -9.5, z: -34, y: 6.3 },
  cottage: { x: -33.5, z: -5, y: 3.3 },
  tree: { x: 12.4, z: -4.6 },
  boulder: { x: 3.3, z: 28.6 },
  jetty: { x: 5.2, z: 40.4 },
  bridgeA: { x: -7.6, z: 3.7 },
  bridgeB: { x: -28.3, z: -4.1 },
} as const;

/** 常走的路：码头 → 巨石 → 岔口，再分别通往天文台、桥和灯塔、红枫 */
export const TRAILS: [number, number][][] = [
  [
    [5.2, 40.6],
    [4.5, 36.6],
    [3.7, 32.6],
    [3.2, 28.4],
    [2.2, 24.4],
    [0.4, 19.6],
    [-1.2, 14.6],
    [-3.4, 9],
    [-4.6, 5.2],
    [-7.4, 3.8],
  ],
  [
    [2.2, 24.4],
    [6.6, 21.8],
    [11.4, 19.4],
    [14.6, 17.4],
  ],
  [
    [-4.6, 5.2],
    [-2.6, 0.2],
    [-1.9, -6],
    [-1.9, -12],
    [-2.4, -18],
    [-4.8, -23.6],
    [-7.6, -28.4],
    [-8.9, -31.4],
  ],
  [
    [0.4, 19.6],
    [5.2, 12.6],
    [8.8, 6.0],
    [10.8, 0.6],
    [11.6, -2.8],
  ],
];

/** 鲸的椭圆航线：圆心 x z，半径 x z。海底在这一圈上挖深 */
export const WHALE_LOOP: [number, number, number, number] = [-25, 15, 9.5, 9];

/** 鲸在浮球后面露面的那一段：两端的 x z。海底沿着它挖出一条水道 */
export const WHALE_PASS: [number, number, number, number] = [-4, 41, -19.5, 33.5];

/** Math.hypot 在热循环里比开方慢一个量级 */
const dist = (x: number, z: number) => Math.sqrt(x * x + z * z);

const smin = (a: number, b: number, k: number) => {
  const h = clamp(0.5 + (0.5 * (b - a)) / k);
  return mix(b, a, h) - k * h * (1 - h);
};

const MAIN: [number, number, number][] = [
  [0.5, 24, 11.4],
  [4.8, 36, 5.8],
  [15.6, 15.4, 7.6],
  [-0.5, 10, 9.6],
  [12.2, -4.4, 11.4],
  [20.5, -9.5, 5.2],
  [0.5, -4, 8.6],
  [-1.2, -18.5, 8],
  [-9, -33, 7.8],
  [21, 7, 5],
];

/** 各处台地的目标高度，按距离加权混合 */
const TABLE: [number, number, number, number][] = [
  // x, z, 高度, 影响半径
  [-1, 23, 3.7, 7],
  [4.8, 38, 1.3, 5],
  [3, 31, 2.6, 4],
  [17, 15.6, 4.7, 5],
  [-0.5, 10, 3.7, 6],
  [2, -4, 5.6, 6],
  [-1, -18, 5.4, 6],
  [-9.4, -34, 6.3, 6],
  [21, 8, 2.6, 5],
  [22, -6, 4.0, 6],
];

const ROCKS: [number, number, number][] = [
  [-33.5, -5, 6.8],
  [-37.5, 2.4, 3.6],
  [31, -23, 2.9],
  [-23, 33, 2.3],
  [27.5, 29, 2.1],
  [-17, -48.5, 1.9],
  [38, 13, 1.6],
  [34.5, -18.5, 1.5],
  [-51.6, 35, 3.1],
  [-39.4, 24.8, 2.5],
  [-52, -30, 3.2],
  [52, -4, 2.4],
  [14, -56, 2.7],
];

function sdf(list: [number, number, number][], x: number, z: number, k: number): number {
  let d = 1e9;
  for (const [cx, cz, r] of list) d = smin(d, dist(x - cx, z - cz) - r, k);
  return d;
}

function distToTrail(x: number, z: number): number {
  let best = 1e9;
  for (const line of TRAILS) {
    for (let i = 0; i < line.length - 1; i++) {
      const [ax, az] = line[i];
      const [bx, bz] = line[i + 1];
      const dx = bx - ax;
      const dz = bz - az;
      const t = clamp(((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz));
      best = Math.min(best, dist(x - ax - dx * t, z - az - dz * t));
    }
  }
  return best;
}

function table(x: number, z: number): number {
  let sum = 0;
  let w = 0;
  for (const [cx, cz, y, r] of TABLE) {
    const d2 = ((x - cx) * (x - cx) + (z - cz) * (z - cz)) / (r * r);
    const k = 1 / (0.12 + d2 * d2);
    sum += y * k;
    w += k;
  }
  return sum / w;
}

/** 节理岩块：每个泰森多边形单元有自己的高低和倾斜，单元之间留裂缝。返回约 -1..1 */
function blocks(x: number, z: number, seed: number): number {
  const ix = Math.floor(x);
  const iz = Math.floor(z);
  let f1 = 9;
  let f2 = 9;
  let value = 0;
  for (let j = -1; j <= 1; j++) {
    for (let i = -1; i <= 1; i++) {
      const cx = ix + i;
      const cz = iz + j;
      const px = cx + 0.12 + 0.76 * hash2(cx, cz, seed);
      const pz = cz + 0.12 + 0.76 * hash2(cx, cz, seed + 1);
      const dx = x - px;
      const dz = z - pz;
      const d = dx * dx + dz * dz;
      if (d < f1) {
        f2 = f1;
        f1 = d;
        const tx = hash2(cx, cz, seed + 2) - 0.5;
        const tz = hash2(cx, cz, seed + 3) - 0.5;
        value = (hash2(cx, cz, seed + 4) - 0.5) * 1.3 + (dx * tx + dz * tz) * 1.5;
      } else if (d < f2) {
        f2 = d;
      }
    }
  }
  const crack = 1 - smoothstep(0, 0.09, Math.sqrt(f2) - Math.sqrt(f1));
  return value - crack * 0.4;
}

/** 侵蚀前的原始高度 */
function rawHeight(x: number, z: number): number {
  const wx = x + 3.4 * fbm2(x * 0.06 + 3, z * 0.06, 4, 1);
  const wz = z + 3.4 * fbm2(x * 0.06, z * 0.06 + 9, 4, 2);
  const rough = 1.7 * fbm2(x * 0.16, z * 0.16, 5, 5, 0.55);
  const coast = -sdf(MAIN, wx, wz, 5) + rough;
  const skerry = -sdf(ROCKS, wx * 0.7 + x * 0.3, wz * 0.7 + z * 0.3, 2.2) + rough * 0.5;
  const s = Math.max(coast, skerry);

  // 海底缓降
  if (s < 0) {
    const deep = -0.4 * Math.pow(-s, 0.84) - 0.45 * smoothstep(0, 1.4, -s);
    const rubble = 0.5 * blocks(x * 0.42, z * 0.42, 60) * smoothstep(-7, -0.2, s);
    const shelf = Math.max(deep, -7.2 + 0.8 * fbm2(x * 0.09, z * 0.09, 3, 8)) + rubble * 0.6;
    // 靠近玻璃时向球底坠落，从侧面看是一座立在球里的海山
    const rim = smoothstep(58, 82, Math.hypot(x, z));
    const [cx, cz, rx, rz] = WHALE_LOOP;
    const ring = (Math.hypot((x - cx) / rx, (z - cz) / rz) - 1) * 10;
    const lane = 4.2 * Math.exp(-Math.pow(Math.max(ring, 0) / 4.2, 2)) * smoothstep(0, 5, -s);
    const [ax, az, bx, bz] = WHALE_PASS;
    const [ux, uz] = [bx - ax, bz - az];
    const k = clamp(((x - ax) * ux + (z - az) * uz) / (ux * ux + uz * uz));
    const off = Math.max(0, dist(x - ax - ux * k, z - az - uz * k) - 2.5) / 3;
    const cut = 2.8 * Math.exp(-off * off) * smoothstep(0.5, 4, -s);
    return shelf - 26 * rim * rim - lane - cut;
  }

  // 岸线：有的地方是崖，有的地方是缓坡
  const cliffy = smoothstep(0.36, 0.62, vnoise2(x * 0.075 + 4, z * 0.075 + 7, 12));
  let h: number;
  if (coast > skerry) {
    h = table(x + 1.5 * fbm2(x * 0.09, z * 0.09, 3, 40), z + 1.5 * fbm2(x * 0.09, z * 0.09, 3, 41));
    h *= 1 - Math.exp(-s * mix(0.26, 1.5, cliffy));
    // 主峰西缓东陡，脊线偏向西北；山肩上还有一座次峰，中间夹着一道谷
    const cone = (cx: number, cz: number, west: number, east: number, ns: number, sharp: number) => {
      const hx = x - cx - 0.18 * (z - cz);
      const ex = hx / (hx > 0 ? east : west);
      const ez = (z - cz) / ns;
      return Math.pow(clamp(1 - Math.sqrt(ex * ex + ez * ez) * 0.82), sharp);
    };
    const spine = 0.62 + 0.72 * ridged2(x * 0.06 + 5, z * 0.06 + 1, 4, 21);
    const peaks = Math.max(17.5 * cone(16.2, -7.4, 13.5, 8.2, 11.6, 1.5), 9.4 * cone(5.2, -11.8, 7.5, 7, 8.4, 1.25));
    h += peaks * spine * smoothstep(0, 4, s);
  } else {
    h = (2.1 + 0.18 * s) * (1 - Math.exp(-s * mix(0.6, 1.7, cliffy)));
    const inPad = Math.exp(-Math.pow(Math.hypot(x - PLACES.cottage.x, z - PLACES.cottage.z) / 5.5, 2));
    h += 1.1 * inPad * smoothstep(0, 2.5, s);
  }
  h += 0.4 * fbm2(x * 0.3, z * 0.3, 4, 33) * smoothstep(0, 1.5, s);
  return h;
}

/** 粒子式水力侵蚀，刻出沟壑、在缓坡堆积 */
function erode(h: Float32Array, n: number, drops: number): void {
  const rng = new Rng(20261222);
  const at = (x: number, y: number) => y * n + x;
  for (let k = 0; k < drops; k++) {
    let px = rng.range(2, n - 3);
    let py = rng.range(2, n - 3);
    if (h[at(px | 0, py | 0)] < 0.8) continue;
    let dx = 0;
    let dy = 0;
    let speed = 1;
    let water = 1;
    let sediment = 0;
    for (let step = 0; step < 46; step++) {
      const ix = px | 0;
      const iy = py | 0;
      const fx = px - ix;
      const fy = py - iy;
      const i = at(ix, iy);
      const [a, b, c, d] = [h[i], h[i + 1], h[i + n], h[i + n + 1]];
      const gx = (b - a) * (1 - fy) + (d - c) * fy;
      const gy = (c - a) * (1 - fx) + (d - b) * fx;
      const old = a * (1 - fx) * (1 - fy) + b * fx * (1 - fy) + c * (1 - fx) * fy + d * fx * fy;
      dx = dx * 0.12 - gx * 0.88;
      dy = dy * 0.12 - gy * 0.88;
      const l = Math.sqrt(dx * dx + dy * dy);
      if (l < 1e-6) break;
      dx /= l;
      dy /= l;
      px += dx;
      py += dy;
      if (px < 2 || py < 2 || px > n - 3 || py > n - 3) break;
      const jx = px | 0;
      const jy = py | 0;
      const ux = px - jx;
      const uy = py - jy;
      const j = at(jx, jy);
      const now =
        h[j] * (1 - ux) * (1 - uy) + h[j + 1] * ux * (1 - uy) + h[j + n] * (1 - ux) * uy + h[j + n + 1] * ux * uy;
      const diff = now - old;
      const capacity = Math.max(-diff, 0.004) * speed * water * 3.2;
      if (sediment > capacity || diff > 0) {
        const drop = diff > 0 ? Math.min(diff, sediment) : (sediment - capacity) * 0.22;
        sediment -= drop;
        h[i] += drop * (1 - fx) * (1 - fy);
        h[i + 1] += drop * fx * (1 - fy);
        h[i + n] += drop * (1 - fx) * fy;
        h[i + n + 1] += drop * fx * fy;
      } else {
        const take = Math.min((capacity - sediment) * 0.16, -diff);
        for (let oy = -2; oy <= 2; oy++) {
          for (let ox = -2; ox <= 2; ox++) {
            const w = Math.max(0, 2.6 - Math.sqrt(ox * ox + oy * oy)) / 20.6;
            const m = at(ix + ox, iy + oy);
            if (m >= 0 && m < h.length) h[m] -= take * w;
          }
        }
        sediment += take;
      }
      speed = Math.sqrt(Math.max(0, speed * speed - diff * 3.2));
      water *= 0.985;
      if (now < 0.1) break;
    }
  }
}

interface Terrain {
  n: number;
  half: number;
  h: Float32Array;
  /** 0..1，小路磨损 */
  trail: Float32Array;
  height(x: number, z: number): number;
  normal(x: number, z: number): V3;
}

let cached: Terrain | null = null;

export function terrain(): Terrain {
  if (cached) return cached;
  const n = FIELD_N;
  const h = new Float32Array(n * n);
  const trail = new Float32Array(n * n);
  for (let j = 0; j < n; j++) {
    for (let i = 0; i < n; i++) h[j * n + i] = rawHeight(-FIELD_HALF + i * CELL, -FIELD_HALF + j * CELL);
  }
  erode(h, n, 74000);

  const pads: { x: number; z: number; y: number; rx: number; rz: number; soft: number }[] = [
    { ...PLACES.observatory, rx: 2.2, rz: 2.4, soft: 3.2 },
    { ...PLACES.lighthouse, rx: 1.6, rz: 1.6, soft: 3.2 },
    { ...PLACES.cottage, rx: 1.8, rz: 2.2, soft: 2.8 },
  ];
  for (let j = 0; j < n; j++) {
    for (let i = 0; i < n; i++) {
      const x = -FIELD_HALF + i * CELL;
      const z = -FIELD_HALF + j * CELL;
      const k = j * n + i;
      let y = h[k];
      const i0 = Math.min(Math.max(i, 1), n - 2);
      const j0 = Math.min(Math.max(j, 1), n - 2);
      const slope =
        dist(h[j0 * n + i0 + 1] - h[j0 * n + i0 - 1], h[(j0 + 1) * n + i0] - h[(j0 - 1) * n + i0]) / (2 * CELL);
      if (y > 0.05) {
        // 坡陡的地方露出节理岩块，平缓处是草皮
        const bare = Math.max(
          smoothstep(0.34, 0.8, slope),
          smoothstep(0.62, 0.8, vnoise2(x * 0.13, z * 0.13, 55)) * 0.8,
        );
        const wob = 0.35 * fbm2(x * 0.5, z * 0.5, 2, 71);
        y += bare * (1.05 * blocks(x * 0.31 + wob, z * 0.31, 60) + 0.42 * blocks(x * 0.86, z * 0.86 + wob, 70));
        const band = y * 0.95 + 0.6 * fbm2(x * 0.1, z * 0.1, 3, 77);
        const f = band - Math.floor(band);
        y += bare * 0.5 * (smoothstep(0.25, 0.75, f) - f);
        y = Math.max(y, 0.05);
      }
      for (const p of pads) {
        const ox = Math.max(Math.abs(x - p.x) - p.rx, 0);
        const oz = Math.max(Math.abs(z - p.z) - p.rz, 0);
        const off = dist(ox, oz);
        if (off > p.soft * 1.4) continue;
        const w = 1 - smoothstep(0, p.soft * (1 + 0.35 * fbm2(x * 0.4, z * 0.4, 2, 81)), off);
        y = mix(y, p.y, w);
      }
      let worn = 0;
      if (y > 0.3) {
        const d = distToTrail(x, z) + 0.22 * fbm2(x * 0.9, z * 0.9, 2, 91);
        worn = (1 - smoothstep(0.42, 0.95, d)) * smoothstep(0.3, 0.9, y);
        y -= worn * 0.07;
      }
      trail[k] = worn;
      h[k] = y;
    }
  }

  const sample = (g: Float32Array, x: number, z: number) => {
    const u = clamp((x + FIELD_HALF) / CELL, 0, n - 1.001);
    const v = clamp((z + FIELD_HALF) / CELL, 0, n - 1.001);
    const i = Math.floor(u);
    const j = Math.floor(v);
    const fx = u - i;
    const fz = v - j;
    const k = j * n + i;
    return mix(mix(g[k], g[k + 1], fx), mix(g[k + n], g[k + n + 1], fx), fz);
  };
  const height = (x: number, z: number) => sample(h, x, z);
  const normal = (x: number, z: number): V3 => {
    const e = CELL;
    const gx = (height(x + e, z) - height(x - e, z)) / (2 * e);
    const gz = (height(x, z + e) - height(x, z - e)) / (2 * e);
    const l = Math.hypot(gx, 1, gz);
    return [-gx / l, 1 / l, -gz / l];
  };
  cached = { n, half: FIELD_HALF, h, trail, height, normal };
  return cached;
}
