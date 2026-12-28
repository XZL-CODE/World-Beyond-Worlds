/**
 * 镜头路线。八段旅程首尾相接，无限循环。
 *
 * 每段从「站台」出发（浮球正前方 80 厘米），穿过玻璃，绕球里的岛看一圈，回到那个世界的码头，
 * 停在它自己的浮球前。两个站台在相似变换下是同一点，所以接缝处位置、速度都连续。
 * 关键点一律写成「正要进入的那个世界」里的坐标；取样时先换到同一坐标系再插值。
 */
import { DOME_R, FLOAT, GLASS_R, S, inward, outward, type V3 } from '../world/scale.ts';

/** 站台：浮球在画面下方，大岛在它背后 */
export const STATION: V3 = [FLOAT[0] + 0.07, 0.2, FLOAT[2] + 0.77];
const STATION_LOOK: V3 = [FLOAT[0] + 0.012, 0.155, FLOAT[2]];

interface Key {
  s: number;
  /** 坐标所在的世界 */
  w: number;
  p: V3;
  yaw: number;
  pitch: number;
  fov: number;
}

/** [秒数增量, 位置, 看向, 视角] */
type Stop = [number, V3, V3, number?];

/** 各层旅程中段的停靠点。进场和回站台的部分是共用的 */
const TOURS: Stop[][] = [
  // 0 → 晨雾里的第一片红叶
  [
    [3.6, [6, 27, 55], [3, 9, 0]],
    [4.0, [-8, 21, 36], [7, 12, -4]],
    [4.2, [-6, 18.5, 14], [12.5, 18, -4.6]],
    [4.4, [4.2, 18.6, 3.4], [13, 18.7, -4.6]],
    [4.4, [11, 19.8, 5.2], [13.2, 18.4, -4.4]],
    [4.4, [23, 18, 10], [12, 14, -2]],
    [4.4, [28, 11, 28], [10, 4, 26]],
    [4.0, [19, 5.6, 47], [6, 1.4, 44]],
  ],
  // 1 → 沿着空出来的小路走回码头
  [
    [3.6, [2, 28, 52], [-2, 8, 0]],
    [4.2, [-15, 19, 26], [-4, 8, -8]],
    [4.4, [-13, 11, 4], [-2, 4, 14]],
    [3.8, [-4.4, 7.4, 6.5], [1.6, 3.6, 24]],
    [4.0, [0.2, 6.6, 17], [3.4, 2.4, 30]],
    [4.0, [2.8, 5.0, 26.5], [4.4, 1.6, 40]],
    [3.8, [4.4, 3.8, 35], [6, 0.8, 47]],
    [3.4, [6.6, 3.6, 43.0], [5.6, 0.2, 50.2]],
    [3.0, [10.2, 3.2, 47.6], [4.6, 0.02, 50.6]],
  ],
  // 2 → 从桥下穿过去
  [
    [3.6, [-2, 25, 53], [-10, 6, 4]],
    [4.4, [-17, 15, 36], [-20, 5, 0]],
    [4.4, [-20, 6, 19], [-19, 4.2, 0]],
    [4.0, [-18.2, 2.3, 6], [-18.6, 3.6, -9]],
    [3.6, [-18, 2.5, -7], [-15, 8, -26]],
    [4.4, [-22, 8, -20], [-9.5, 14, -34]],
    [4.4, [-20, 15, -40], [-8, 13, -20]],
    [4.6, [2, 19, -48], [2, 11, -8]],
    [4.8, [26, 19, -32], [6, 9, 0]],
    [4.8, [38, 13, -4], [12, 7, 6]],
    [4.6, [32, 8, 26], [6, 4, 28]],
    [4.0, [18, 4.4, 48], [5, 1, 48]],
  ],
  // 3 → 钻过石拱门，挨着鲸走
  [
    [3.6, [-6, 25, 56], [-40, 2, 28]],
    [4.4, [-26, 13, 51], [-46, 3, 29]],
    [4.0, [-38.6, 4.6, 38], [-47, 3.4, 27]],
    [3.4, [-46.2, 3.7, 28.9], [-50, 3.5, 12]],
    [4.0, [-51, 4.2, 16], [-28, 1, 14]],
    [4.4, [-46.5, 4.4, 8.5], [-27, 1, 17]],
    [4.4, [-45.6, 7.8, -6], [-28, 3, 8]],
    [4.4, [-33, 13, -20], [-14, 8, -4]],
    [4.4, [-15, 16, -12], [4, 9, 6]],
    [4.4, [-14.5, 13, 12], [4, 6, 24]],
    [4.2, [-16, 7, 35], [4, 2, 44]],
  ],
  // 4 → 贴着亮起来的灯塔绕半圈
  [
    [3.6, [14, 26, 56], [4, 9, 4]],
    [4.6, [32, 19, 26], [6, 10, -6]],
    [4.6, [36, 15, -14], [2, 13, -26]],
    [4.6, [16, 18, -41], [-9, 18, -34]],
    [4.4, [-2, 21.5, -46], [-9.5, 20, -34]],
    [4.4, [-17, 22, -42], [-8, 19, -28]],
    [4.4, [-19, 19, -28], [0, 9, 2]],
    [4.6, [-15, 13, -8], [-2, 6, 12]],
    [4.4, [-15, 8, 16], [2, 4, 32]],
    [4.2, [-10, 4.6, 40], [4, 1.4, 48]],
  ],
  // 5 → 在灯笼中间慢慢走
  [
    [3.8, [8, 24, 56], [2, 5, 20]],
    [4.4, [7.5, 10, 46], [2.6, 3.4, 26]],
    [4.4, [4.2, 6.4, 35], [1.2, 3.8, 20]],
    [4.4, [1.4, 6.8, 23], [-2.8, 4, 8]],
    [4.4, [-2.6, 7.6, 11], [-3, 5.6, -8]],
    [4.4, [-4.6, 8.8, -3], [-3, 6.4, -20]],
    [4.4, [-10.5, 12.6, -14], [-8.8, 12, -34]],
    [4.4, [-17, 16, -20], [-2, 6, 2]],
    [4.4, [-21, 14, 2], [0, 4, 18]],
    [4.4, [-16, 8, 28], [3, 3, 36]],
    [3.8, [-7, 3.6, 46], [4.4, 0.8, 49]],
  ],
  // 6 → 绕全岛一周，访客的光一路跟着
  [
    [3.8, [-6, 26, 55], [2, 7, 4]],
    [4.8, [-32, 21, 38], [0, 7, 4]],
    [4.8, [-45, 18, 0], [0, 7, 0]],
    [4.8, [-30, 20, -38], [0, 9, -6]],
    [4.8, [8, 22, -50], [2, 9, -4]],
    [4.8, [40, 18, -22], [4, 8, 0]],
    [4.8, [42, 12, 18], [4, 5, 14]],
    [4.4, [24, 5.6, 46], [5, 2, 42]],
  ],
  // 7 → 空岛。没有什么要看的，慢一点
  [
    [4.2, [16, 24, 56], [2, 7, 4]],
    [5.4, [35, 13, 30], [4, 6, 8]],
    [5.4, [41, 8, 2], [6, 7, 0]],
    [5.4, [37, 6, 26], [4, 5, 22]],
    [4.8, [21, 3.8, 48], [4, 2, 40]],
  ],
];

const HALF_PI = Math.PI / 2;
/** 关键点之间平均每秒最多转多少弧度 */
const TURN_RATE = 0.235;

/** 方向 → 偏航（0 朝 -z，向右为正）与俯仰 */
function toAngles(from: V3, to: V3): [number, number] {
  const d = [to[0] - from[0], to[1] - from[1], to[2] - from[2]];
  return [Math.atan2(d[0], -d[2]), Math.atan2(d[1], Math.hypot(d[0], d[2]))];
}

function buildKeys(): { keys: Key[]; starts: number[]; total: number } {
  const keys: Key[] = [];
  const starts: number[] = [];
  let s = 0;
  let last = 0;
  const push = (w: number, p: V3, look: V3, fov: number) => {
    let [yaw, pitch] = toAngles(p, look);
    const before = keys[keys.length - 1];
    if (before) {
      yaw += Math.round((last - yaw) / (2 * Math.PI)) * 2 * Math.PI;
      // 转头太快会晕：角度大的段落自动放慢
      const turn = Math.hypot((yaw - before.yaw) * Math.cos(pitch), pitch - before.pitch);
      s = Math.max(s, before.s + turn / TURN_RATE);
    }
    last = yaw;
    pitch = Math.max(-HALF_PI + 0.05, Math.min(HALF_PI - 0.05, pitch));
    keys.push({ s, w, p, yaw, pitch, fov });
  };
  TOURS.forEach((tour, i) => {
    const w = i + 1;
    starts.push(s);
    // 站台（从里面那个世界看，它在 270 米外）
    push(w, inward(STATION), inward(STATION_LOOK), 57);
    s += 3.4;
    push(w, [26, 48, 158], [0, 5, -4], 52);
    s += 2.6;
    push(w, [15, 37, 88], [0, 7, -4], 56);
    for (const [dt, p, look, fov] of tour) {
      s += dt;
      push(w, p, look, fov ?? 58);
    }
    // 绕到浮球的外侧，贴着水面慢慢靠近。间距按比例缩小，时间等分
    const [fx, , fz] = FLOAT;
    const from = tour[tour.length - 1][1][0] < fx ? -1 : 1;
    const back: [V3, V3, number][] = [
      [[fx + from * 5.4, 2.0, fz + 5.6], [fx, 0.6, fz - 2], 56],
      [[fx + from * 1.5, 0.98, fz + 4.1], [fx, 0.5, fz - 0.5], 55],
      [[fx + from * 0.3 + 0.05, 0.46, fz + 2.0], [fx, 0.24, fz], 55],
    ];
    for (const [p, look, fov] of back) {
      s += 3.2;
      push(w, p, look, fov);
    }
    s += 3.2;
  });
  return { keys, starts, total: s };
}

const { keys: KEYS, starts: STARTS, total: TOTAL } = buildKeys();

/** 一整轮的长度（秒） */
export const LOOP = TOTAL;
export const LEVELS = TOURS.length;

/** 第 n 层站台所在的时刻，n 可以超过一轮 */
export const stationAt = (n: number): number => {
  const c = Math.floor(n / LEVELS);
  return c * TOTAL + STARTS[n - c * LEVELS];
};

export interface Pose {
  /** 镜头所在的世界 */
  level: number;
  cam: V3;
  yaw: number;
  pitch: number;
  fov: number;
  /** 本段旅程的编号与进度 0..1 */
  trip: number;
  t: number;
}

/** 取第 i 个关键点，自动跨轮 */
function keyAt(i: number): Key {
  const n = KEYS.length;
  const c = Math.floor(i / n);
  const k = KEYS[i - c * n];
  const turn = Math.round((KEYS[0].yaw - KEYS[n - 1].yaw) / (2 * Math.PI)) * 2 * Math.PI;
  // 每转一轮，偏航可能多出整圈
  const lap = turn === 0 ? 0 : -turn;
  return { ...k, s: k.s + c * TOTAL, w: k.w + c * LEVELS, yaw: k.yaw + c * lap };
}

const reframe = (p: V3, from: number, to: number): V3 => {
  let q = p;
  for (let w = from; w < to; w++) q = inward(q);
  for (let w = from; w > to; w--) q = outward(q);
  return q;
};

/** 非均匀 Catmull-Rom */
function spline(s: number): { w: number; v: number[] } {
  const c = Math.floor(s / TOTAL);
  const local = s - c * TOTAL;
  let i = KEYS.length - 1;
  while (i > 0 && KEYS[i].s > local) i--;
  i += c * KEYS.length;
  const k = [keyAt(i - 1), keyAt(i), keyAt(i + 1), keyAt(i + 2)];
  const w = k[1].w;
  const vals = k.map((q) => [...reframe(q.p, q.w, w), q.yaw, q.pitch, q.fov]);
  const h = k[2].s - k[1].s;
  const t = (s - k[1].s) / h;
  const t2 = t * t;
  const t3 = t2 * t;
  const v = vals[1].map((_, j) => {
    const [a, b, d, e] = [vals[0][j], vals[1][j], vals[2][j], vals[3][j]];
    const tangent = (x0: number, x1: number, x2: number, h0: number, h1: number) =>
      ((x1 - x0) / h0) * (h1 / (h0 + h1)) + ((x2 - x1) / h1) * (h0 / (h0 + h1));
    const m1 = tangent(a, b, d, k[1].s - k[0].s, h) * h;
    const m2 = tangent(b, d, e, h, k[3].s - k[2].s) * h;
    return (2 * t3 - 3 * t2 + 1) * b + (t3 - 2 * t2 + t) * m1 + (-2 * t3 + 3 * t2) * d + (t3 - t2) * m2;
  });
  return { w, v };
}

const TAPS = [-0.9, -0.6, -0.3, 0, 0.3, 0.6, 0.9];

/** 某一时刻的镜头。对样条再做一次滑动平均，去掉关键点处的加速度跳变 */
export function poseAt(s: number): Pose {
  const mid = spline(s);
  const sum = new Array<number>(6).fill(0);
  let wsum = 0;
  for (const d of TAPS) {
    const q = d === 0 ? mid : spline(s + d);
    const p = reframe([q.v[0], q.v[1], q.v[2]], q.w, mid.w);
    const g = Math.exp(-d * d * 2.2);
    [...p, q.v[3], q.v[4], q.v[5]].forEach((x, j) => {
      sum[j] += x * g;
    });
    wsum += g;
  }
  const v = sum.map((x) => x / wsum);
  let level = mid.w;
  let cam: V3 = [v[0], v[1], v[2]];
  if (Math.hypot(...cam) > (DOME_R + GLASS_R) / 2) {
    cam = outward(cam);
    level--;
  }
  const c = Math.floor(s / TOTAL);
  const local = s - c * TOTAL;
  let trip = LEVELS - 1;
  while (trip > 0 && STARTS[trip] > local) trip--;
  const end = trip + 1 < LEVELS ? STARTS[trip + 1] : TOTAL;
  return {
    level,
    cam,
    yaw: v[3],
    pitch: v[4],
    fov: v[5],
    trip: trip + c * LEVELS,
    t: (local - STARTS[trip]) / (end - STARTS[trip]),
  };
}

/** 离玻璃多远（内层的米）。正数在罩外 */
export function glassGap(pose: { level: number; cam: V3 }): { outside: number; inside: number } {
  const [x, y, z] = pose.cam;
  const inside = DOME_R - Math.hypot(x, y, z);
  const outside = Math.hypot(x - FLOAT[0], y - FLOAT[1], z - FLOAT[2]) / S - GLASS_R;
  return { outside, inside };
}
