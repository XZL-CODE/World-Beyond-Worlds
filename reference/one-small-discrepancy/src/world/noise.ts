/** 整数哈希的值噪声与分形。只用加乘和位运算，跨引擎结果一致。 */
export function hash2(ix: number, iy: number, seed = 0): number {
  let h = (Math.imul(ix, 374761393) + Math.imul(iy, 668265263) + Math.imul(seed, 1442695041)) | 0;
  h = Math.imul(h ^ (h >>> 13), 1274126177);
  h = Math.imul(h ^ (h >>> 15), 1911520717);
  return ((h ^ (h >>> 16)) >>> 0) / 4294967296;
}

export function hash3(ix: number, iy: number, iz: number, seed = 0): number {
  return hash2(ix + Math.imul(iz, 57), iy + Math.imul(iz, 113), seed + iz);
}

const fade = (t: number) => t * t * t * (t * (t * 6 - 15) + 10);
export const mix = (a: number, b: number, t: number) => a + (b - a) * t;
export const clamp = (x: number, a = 0, b = 1) => (x < a ? a : x > b ? b : x);
export const smoothstep = (a: number, b: number, x: number) => {
  const t = clamp((x - a) / (b - a));
  return t * t * (3 - 2 * t);
};

/** 二维值噪声，范围 0..1 */
export function vnoise2(x: number, y: number, seed = 0): number {
  const ix = Math.floor(x);
  const iy = Math.floor(y);
  const fx = fade(x - ix);
  const fy = fade(y - iy);
  return mix(
    mix(hash2(ix, iy, seed), hash2(ix + 1, iy, seed), fx),
    mix(hash2(ix, iy + 1, seed), hash2(ix + 1, iy + 1, seed), fx),
    fy,
  );
}

/** 三维值噪声，范围 0..1 */
export function vnoise3(x: number, y: number, z: number, seed = 0): number {
  const ix = Math.floor(x);
  const iy = Math.floor(y);
  const iz = Math.floor(z);
  const fx = fade(x - ix);
  const fy = fade(y - iy);
  const fz = fade(z - iz);
  const layer = (k: number) =>
    mix(
      mix(hash3(ix, iy, k, seed), hash3(ix + 1, iy, k, seed), fx),
      mix(hash3(ix, iy + 1, k, seed), hash3(ix + 1, iy + 1, k, seed), fx),
      fy,
    );
  return mix(layer(iz), layer(iz + 1), fz);
}

/** 分形叠加，范围约 -1..1 */
export function fbm2(x: number, y: number, oct = 5, seed = 0, gain = 0.5): number {
  let a = 1;
  let sum = 0;
  let norm = 0;
  for (let i = 0; i < oct; i++) {
    sum += a * (vnoise2(x, y, seed + i * 17) * 2 - 1);
    norm += a;
    a *= gain;
    // 每层旋转约 37°，避免网格方向性
    const nx = x * 1.6 - y * 1.2;
    y = x * 1.2 + y * 1.6;
    x = nx;
  }
  return sum / norm;
}

/** 山脊噪声，范围 0..1，脊线处接近 1 */
export function ridged2(x: number, y: number, oct = 5, seed = 0, gain = 0.5): number {
  let a = 1;
  let sum = 0;
  let norm = 0;
  let prev = 1;
  for (let i = 0; i < oct; i++) {
    const n = 1 - Math.abs(vnoise2(x, y, seed + i * 31) * 2 - 1);
    const v = n * n * prev;
    prev = n;
    sum += a * v;
    norm += a;
    a *= gain;
    const nx = x * 1.6 - y * 1.2;
    y = x * 1.2 + y * 1.6;
    x = nx;
  }
  return sum / norm;
}

export function fbm3(x: number, y: number, z: number, oct = 4, seed = 0): number {
  let a = 1;
  let sum = 0;
  let norm = 0;
  for (let i = 0; i < oct; i++) {
    sum += a * (vnoise3(x, y, z, seed + i * 17) * 2 - 1);
    norm += a;
    a *= 0.5;
    x *= 2.03;
    y *= 2.03;
    z *= 2.03;
  }
  return sum / norm;
}
