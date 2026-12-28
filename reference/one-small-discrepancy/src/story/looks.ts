/**
 * 八个时辰，一层一个。配色按新版画的习惯来：天顶深、地平线暖、云边留白；
 * 朱红不出现在天色里，留给「差别」本身。
 */
import { hex } from '../world/mesh.ts';
import type { V3 } from '../world/scale.ts';
import { mixLook, type Look } from '../render/look.ts';

const c = (h: number, k = 1): V3 => hex(h).map((v) => v * k) as V3;

const day: Look = {
  sun: [130, 52],
  sunCol: [3.9, 3.55, 3.0],
  moon: 0,
  zenith: c(0x134a8a, 1.15),
  mid: c(0x4f97c6, 1.2),
  horizon: c(0xd6e4df, 1.0),
  glow: [0.35, 0.3, 0.2],
  haze: [0.0009, 0.0015, 5, 1],
  cloud: [0.58, 1.3, 4.2],
  cloudSun: [3.3, 3.0, 2.6],
  cloudAmb: [0.42, 0.54, 0.68],
  cirrus: 0.25,
  ambUp: [0.72, 0.98, 1.28],
  ambSide: [0.6, 0.74, 0.82],
  ambDown: [0.26, 0.3, 0.27],
  stars: 0,
  sea: [0.62, 0.18, 0.045, 1],
  seaDeep: [0.0022, 0.0185, 0.034],
  seaClear: [0.55, 0.17, 0.13],
  wind: 0.45,
  exposure: 1,
  lamps: 0,
  air: 0,
  wet: 0,
  snow: 0,
  fall: 0,
  shade: [0.92, 0.98, 1.09],
  tint: [1.03, 1.0, 0.95],
  saturation: 1.12,
  bloom: 0.045,
};

const dawn: Look = {
  ...day,
  sun: [62, 8],
  sunCol: [3.3, 2.0, 1.2],
  zenith: c(0x4f7596, 0.92),
  mid: c(0x9db4bb, 0.88),
  horizon: c(0xe9cdb2, 0.86),
  glow: [1.05, 0.52, 0.24],
  haze: [0.0024, 0.013, 2.6, 1.3],
  cloud: [0.3, 1.5, 2.3],
  cloudSun: [2.4, 1.6, 1.15],
  cloudAmb: [0.5, 0.56, 0.62],
  cirrus: 0.45,
  ambUp: [0.62, 0.74, 0.9],
  ambSide: [0.62, 0.6, 0.6],
  ambDown: [0.25, 0.26, 0.26],
  sea: [0.46, 0, 0.035, 0.85],
  seaDeep: [0.009, 0.039, 0.05],
  wind: 0.12,
  exposure: 1.12,
  wet: 0.25,
  shade: [0.92, 0.98, 1.1],
  tint: [1.04, 0.995, 0.94],
  saturation: 1.08,
  bloom: 0.09,
};

const morning: Look = {
  ...day,
  sun: [74, 27],
  sunCol: [3.7, 3.05, 2.3],
  zenith: c(0x2f72ab, 1.2),
  mid: c(0x83b7d1, 1.15),
  horizon: c(0xe2e9dc, 1.05),
  glow: [0.6, 0.45, 0.26],
  haze: [0.0011, 0.003, 4, 1.05],
  cloud: [0.44, 1.5, 3.0],
  cloudSun: [3.2, 2.75, 2.15],
  cirrus: 0.75,
  ambUp: [0.74, 0.95, 1.16],
  ambSide: [0.68, 0.78, 0.8],
  sea: [0.8, 0.5, 0.05, 1.35],
  wind: 0.95,
};

const golden: Look = {
  ...day,
  sun: [216, 23],
  sunCol: [4.1, 2.75, 1.45],
  zenith: c(0x3d7696, 1.1),
  mid: c(0xa9bfb0, 1.1),
  horizon: c(0xf4d6a2, 1.12),
  glow: [1.15, 0.62, 0.22],
  haze: [0.0013, 0.003, 5, 1.1],
  cloud: [0.46, 1.4, 3.6],
  cloudSun: [3.6, 2.35, 1.3],
  cloudAmb: [0.42, 0.45, 0.5],
  cirrus: 0.4,
  ambUp: [0.66, 0.78, 0.92],
  ambSide: [0.72, 0.66, 0.56],
  ambDown: [0.3, 0.27, 0.21],
  sea: [0.66, 0.05, 0.045, 1],
  wind: 0.3,
  exposure: 1.0,
  shade: [0.92, 0.98, 1.08],
  tint: [1.05, 0.995, 0.92],
  bloom: 0.08,
};

const sunset: Look = {
  ...day,
  sun: [198, 4.2],
  sunCol: [3.3, 1.3, 0.46],
  zenith: c(0x26457c, 0.95),
  mid: c(0x7f86a6, 0.92),
  horizon: c(0xf09a62, 1.05),
  glow: [2.5, 0.8, 0.2],
  haze: [0.0017, 0.0045, 4, 1.2],
  cloud: [0.42, 1.5, 3.0],
  cloudSun: [3.7, 1.3, 0.55],
  cloudAmb: [0.24, 0.27, 0.4],
  cirrus: 0.8,
  ambUp: [0.4, 0.46, 0.68],
  ambSide: [0.5, 0.42, 0.44],
  ambDown: [0.21, 0.17, 0.18],
  sea: [0.62, 0, 0.045, 0.95],
  seaDeep: [0.006, 0.024, 0.04],
  wind: 0.2,
  exposure: 1.15,
  lamps: 0.75,
  air: 0.5,
  shade: [0.9, 0.96, 1.14],
  tint: [1.05, 0.985, 0.93],
  saturation: 1.1,
  bloom: 0.1,
};

const blue: Look = {
  ...day,
  sun: [188, -7],
  sunCol: [0, 0, 0],
  zenith: c(0x1a2f5c, 0.75),
  mid: c(0x3f6391, 0.7),
  horizon: c(0xc79f99, 0.55),
  glow: [0.34, 0.13, 0.08],
  haze: [0.0028, 0.012, 4.5, 1.3],
  cloud: [0.36, 1.5, 2.7],
  cloudSun: [0.22, 0.12, 0.12],
  cloudAmb: [0.13, 0.18, 0.29],
  cirrus: 0.5,
  ambUp: [0.2, 0.31, 0.52],
  ambSide: [0.22, 0.25, 0.36],
  ambDown: [0.07, 0.085, 0.12],
  stars: 0.12,
  sea: [0.36, 0, 0.05, 0.85],
  seaDeep: [0.005, 0.027, 0.044],
  wind: 0.14,
  exposure: 1.5,
  lamps: 1,
  air: 1,
  shade: [0.9, 0.97, 1.14],
  tint: [1.04, 0.99, 0.95],
  saturation: 1.0,
  bloom: 0.12,
};

const night: Look = {
  ...blue,
  sun: [151, 34],
  sunCol: [0.19, 0.25, 0.37],
  moon: 1,
  zenith: c(0x0b1531, 0.55),
  mid: c(0x18305a, 0.5),
  horizon: c(0x3a5a80, 0.42),
  glow: [0.012, 0.018, 0.03],
  haze: [0.0016, 0.006, 4, 1.2],
  cloud: [0.3, 1.5, 2.6],
  cloudSun: [0.2, 0.25, 0.34],
  cloudAmb: [0.02, 0.032, 0.058],
  cirrus: 0.25,
  ambUp: [0.05, 0.085, 0.165],
  ambSide: [0.045, 0.072, 0.13],
  ambDown: [0.018, 0.026, 0.045],
  stars: 1,
  sea: [0.4, 0, 0.05, 0.85],
  seaDeep: [0.004, 0.02, 0.034],
  wind: 0.16,
  exposure: 2.5,
  shade: [0.84, 0.95, 1.2],
  tint: [1.02, 0.99, 0.97],
  saturation: 0.94,
  bloom: 0.13,
};

const snow: Look = {
  ...night,
  sun: [118, 38],
  sunCol: [0.3, 0.36, 0.48],
  moon: 0.55,
  zenith: c(0x1f2c4a, 0.55),
  mid: c(0x40557a, 0.5),
  horizon: c(0x8295ac, 0.42),
  haze: [0.0055, 0.01, 6, 1.5],
  cloud: [0.6, 1.3, 2.9],
  cloudSun: [0.26, 0.3, 0.38],
  cloudAmb: [0.05, 0.068, 0.1],
  ambUp: [0.14, 0.19, 0.29],
  ambSide: [0.12, 0.16, 0.24],
  ambDown: [0.07, 0.085, 0.115],
  stars: 0.3,
  sea: [0.26, 0, 0.05, 0.7],
  wind: 0.1,
  exposure: 1.9,
  snow: 1,
  fall: 1,
  shade: [0.88, 0.96, 1.15],
  saturation: 0.92,
};

/** 雪停、天将亮：主光从月亮换成太阳，换的时候两者都在地平线下 */
const predawn: Look = {
  ...dawn,
  sun: [66, -6],
  sunCol: [0, 0, 0],
  zenith: c(0x34496e, 0.7),
  mid: c(0x8493ab, 0.7),
  horizon: c(0xd9bfb2, 0.72),
  glow: [0.3, 0.16, 0.1],
  haze: [0.0042, 0.02, 3.6, 1.4],
  cloudSun: [0.5, 0.36, 0.34],
  cloudAmb: [0.22, 0.26, 0.34],
  ambUp: [0.4, 0.48, 0.62],
  ambSide: [0.38, 0.4, 0.48],
  ambDown: [0.15, 0.16, 0.19],
  exposure: 1.4,
  lamps: 0.4,
  snow: 0.4,
};

/** 按层编号的时辰 */
export const LOOKS: Look[] = [dawn, morning, day, golden, sunset, blue, night, snow];

const TRACK: [number, Look][] = [...LOOKS.map((l, i): [number, Look] => [i, l]), [7.62, predawn], [8, dawn]];

/** u = 层编号 + 旅程进度。站台附近时辰停住不动，方便比较 */
export function lookAt(u: number): Look {
  const base = Math.floor(u);
  const f = u - base;
  const eased = Math.min(1, Math.max(0, (f - 0.1) / 0.82));
  const x = (((base % 8) + 8) % 8) + eased * eased * (3 - 2 * eased);
  let i = 0;
  while (i < TRACK.length - 2 && TRACK[i + 1][0] <= x) i++;
  const [a, la] = TRACK[i];
  const [b, lb] = TRACK[i + 1];
  return mixLook(la, lb, (x - a) / (b - a));
}
