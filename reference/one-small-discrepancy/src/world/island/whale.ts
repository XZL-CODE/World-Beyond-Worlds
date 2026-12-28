/**
 * 座头鲸，头朝 +z，原点在身体中心。没有用处，只是绕着岛游。
 * aux = [沿身体的位置 0..1（0 是尾尖）, 鳍的摆动权重, 左右]，摆尾在着色器里做。
 */
import { Part, patch, sphere, type V2 } from '../kit.ts';
import type { Sink } from '../mesh.ts';
import { clamp, fbm3, mix, smoothstep } from '../noise.ts';
import { C } from '../palette.ts';
import { FLOAT, type V3 } from '../scale.ts';
import { WHALE_LOOP, WHALE_PASS } from './terrain.ts';

const L = 14;
/** 每秒绕过的弧度。一圈换三次气 */
const SPEED = 0.085;
const LAP = (2 * Math.PI) / SPEED;

/** 浮得最高的时刻（秒），按那时在圈上的方位命名 */
export const SURFACE = { south: LAP / 6, west: LAP / 2, north: (LAP * 5) / 6 };
/** 喷气孔在身体坐标里的位置 */
export const BLOWHOLE: V3 = [0, 1.05, 4.7];
/** 比浮到最高早几秒喷气 */
const BLOW_LEAD = 1.4;

/**
 * 时间轴分三段。t >= 0 绕海湾转圈。t < 0 是在浮球后面露一次面：从深处浮上来，换气，
 * 拱起背，举尾下潜；PASS 是浮得最高的时刻。GIANT 是同一段，留给从球里往外看的时候：
 * 整段绕浮球转过一点，尾巴正好举在石拱门和太阳中间，不被绳子挡住。
 */
export const PASS = -20;
export const GIANT = -60;
const GIANT_FROM = -40;
const GIANT_SWING = 0.16;
const PASS_SPEED = 1.1;
/** 每秒向右转的弧度 */
const PASS_TURN = 0.03;

export interface WhalePose {
  at: V3;
  yaw: number;
  /** 正数为低头 */
  pitch: number;
  /** 身体顺着转弯弯过去的程度，等于转弯半径两倍的倒数 */
  bend: number;
  /** 后半身向上卷的曲率，每米弧度 */
  arch: number;
}

function passing(k: number): WhalePose {
  const [ax, az, bx, bz] = WHALE_PASS;
  const heading = Math.atan2(bx - ax, bz - az);
  const yaw = heading - PASS_TURN * k;
  const r = PASS_SPEED / PASS_TURN;
  const deep = 1 - smoothstep(-6, -1.2, k);
  const y = -0.05 - 3.9 * deep - 3.4 * smoothstep(2.4, 5.6, k) - 7 * smoothstep(6.2, 10.5, k);
  return {
    at: [
      (ax + bx) / 2 + r * (Math.cos(yaw) - Math.cos(heading)),
      y,
      (az + bz) / 2 - r * (Math.sin(yaw) - Math.sin(heading)),
    ],
    yaw,
    pitch: -0.1 * deep + 1.15 * smoothstep(2, 6, k),
    bend: 0.5 / r,
    arch: 0.06 * smoothstep(3.6, 6.2, k) - 0.05 * smoothstep(1.2, 2.8, k) * (1 - smoothstep(3, 5, k)),
  };
}

/** 绕浮球向右转过一个角度 */
function swing(pose: WhalePose, a: number): WhalePose {
  const dx = pose.at[0] - FLOAT[0];
  const dz = pose.at[2] - FLOAT[2];
  const [c, s] = [Math.cos(a), Math.sin(a)];
  return { ...pose, at: [FLOAT[0] + dx * c - dz * s, pose.at[1], FLOAT[2] + dz * c + dx * s], yaw: pose.yaw - a };
}

/** 某一时刻鲸的位置和姿态 */
export function whaleAt(t: number): WhalePose {
  if (t < GIANT_FROM) return swing(passing(t - GIANT), GIANT_SWING);
  if (t < 0) return passing(t - PASS);
  const w = t * SPEED;
  const [cx, cz, rx, rz] = WHALE_LOOP;
  const breath = w * 3 - Math.PI / 2;
  // 大半时间露着背，中间沉下去一阵
  const dip = 0.5 - 0.5 * Math.sin(breath);
  return {
    at: [cx + Math.cos(w) * rx, -0.1 - 2.5 * Math.pow(dip, 1.6), cz + Math.sin(w) * rz],
    yaw: Math.atan2(-Math.sin(w) * rx, Math.cos(w) * rz),
    pitch: -0.13 * Math.cos(breath),
    bend: 0.042,
    arch: 0,
  };
}

/** 身体坐标里的一点此刻在世界里的位置。不含摆尾的小幅起伏，其余与着色器里的变形一致 */
export function onWhale({ at, yaw, pitch, bend, arch }: WhalePose, p: V3): V3 {
  let [x, y, z] = p;
  x -= bend * z * z;
  if (Math.abs(arch) > 0.001 && z < 0.5) {
    const a = (0.5 - z) * arch;
    const r = 1 / arch - y;
    y = 1 / arch - Math.cos(a) * r;
    z = 0.5 - Math.sin(a) * r;
  }
  [y, z] = [y * Math.cos(pitch) - z * Math.sin(pitch), y * Math.sin(pitch) + z * Math.cos(pitch)];
  [x, z] = [x * Math.cos(yaw) + z * Math.sin(yaw), z * Math.cos(yaw) - x * Math.sin(yaw)];
  return [at[0] + x, at[1] + y, at[2] + z];
}

/** 距上一次喷气过了几秒 */
export function sinceBlow(t: number): number {
  if (t < 0) {
    const x = t - (t < GIANT_FROM ? GIANT : PASS) + BLOW_LEAD;
    return x < 0 ? Infinity : x;
  }
  const every = LAP / 3;
  const x = t - SURFACE.south + BLOW_LEAD;
  return ((x % every) + every) % every;
}

/** 分段线性插值 */
const curveAt = (keys: V2[], t: number): number => {
  for (let i = 0; i < keys.length - 1; i++) {
    const [a, x] = keys[i];
    const [b, y] = keys[i + 1];
    if (t <= b) {
      const u = clamp((t - a) / (b - a));
      const s = u * u * (3 - 2 * u);
      return mix(x, y, s * 0.6 + u * 0.4);
    }
  }
  return keys[keys.length - 1][1];
};

/** 花纹用的噪声。先把坐标转一个角度，斑块的边才不会横平竖直 */
function blotch(p: V3, scale: V3, octaves: number, seed: number): number {
  const x = (p[0] * 0.8 + p[1] * 0.36 - p[2] * 0.48) * scale[0];
  const y = (p[1] * 0.8 - p[0] * 0.6) * scale[1];
  const z = (p[0] * 0.38 + p[1] * 0.29 + p[2] * 0.88) * scale[2];
  const warp = 0.7 * fbm3(x * 1.7, y * 1.7, z * 1.7, 2, seed + 50);
  return fbm3(x + warp, y - warp, z + warp, octaves, seed);
}

/** 口裂的高度：从吻端往后越来越低，到眼睛下面收住 */
const mouthAt = (t: number): number => -0.12 - (1 - t) * 2;

/** 吻端收成圆头。末端留一个看不见的小口，那里的法线才算得出来 */
const snout = (t: number): number => (t < 0.955 ? 1 : Math.sqrt(Math.max(0, 1 - Math.pow((t - 0.955) / 0.04501, 2))));

// t = 0 尾柄末端，t = 1 吻端
const TOP: V2[] = [
  [0, 0.16],
  [0.12, 0.34],
  [0.25, 0.66],
  [0.4, 1.12],
  [0.55, 1.42],
  [0.68, 1.42],
  [0.8, 1.06],
  [0.9, 0.62],
  [1, 0.3],
];
const BOTTOM: V2[] = [
  [0, -0.16],
  [0.12, -0.34],
  [0.25, -0.7],
  [0.4, -1.22],
  [0.55, -1.62],
  [0.68, -1.72],
  [0.8, -1.5],
  [0.9, -1.12],
  [1, -0.72],
];
const WIDTH: V2[] = [
  [0, 0.1],
  [0.12, 0.24],
  [0.25, 0.6],
  [0.4, 1.2],
  [0.55, 1.62],
  [0.68, 1.68],
  [0.8, 1.42],
  [0.9, 1.1],
  [1, 0.72],
];

export function buildWhale(solid: Sink): void {
  const back = C.whaleBack;
  const belly = C.whaleBelly;
  const body = patch(
    96,
    120,
    (u, v) => {
      // 两头的圆弧多分几排
      const t = mix(v, 0.5 - 0.5 * Math.cos(v * Math.PI), 0.7);
      const a = u * Math.PI * 2;
      const w = curveAt(WIDTH, t) * snout(t);
      const top = curveAt(TOP, t) * snout(t);
      const bot = curveAt(BOTTOM, t) * snout(t);
      const c = Math.cos(a);
      const s = Math.sin(a);
      const x = w * Math.sign(c) * Math.pow(Math.abs(c), 0.92);
      let y = s > 0 ? top * Math.pow(s, 0.9) : bot * Math.pow(-s, 0.9);
      // 腹褶
      const pleat = smoothstep(0.55, 0.7, t) * smoothstep(-0.12, -0.5, s) * (1 - smoothstep(0.96, 1, t));
      y += pleat * 0.045 * Math.sin(x * 21);
      const mouth = smoothstep(0.76, 0.8, t) * Math.exp(-Math.pow((y - mouthAt(t)) / 0.07, 2));
      const k = 1 - 0.05 * mouth;
      // 背鳍
      y += 0.42 * Math.exp(-Math.pow((t - 0.31) / 0.035, 2)) * smoothstep(0.93, 1, s);
      return [x * k, y, (t - 0.5) * L];
    },
    { size: [9, L] },
  );
  const shade = (p: V3, n: V3): V3 => {
    const t = p[2] / L + 0.5;
    const spots = blotch(p, [1.3, 1.3, 1.3], 4, 5);
    const under = smoothstep(0.1, -0.55, n[1] + spots * 0.5) * smoothstep(0.2, 0.55, t);
    const knob = smoothstep(0.84, 0.9, t) * smoothstep(0.42, 0.6, fbm3(p[0] * 5, p[1] * 5, p[2] * 5, 2, 8) + 0.25);
    const scar = smoothstep(0.32, 0.5, blotch(p, [0.9, 2.6, 0.9], 3, 12));
    const lip = smoothstep(0.76, 0.8, t) * Math.exp(-Math.pow((p[1] - mouthAt(t)) / 0.08, 2));
    const k = clamp(under + knob * 0.35 + scar * 0.18) * (1 - 0.85 * lip);
    return [mix(back[0], belly[0], k), mix(back[1], belly[1], k), mix(back[2], belly[2], k)];
  };
  // 吻端的小口合上
  for (let i = body.count - 97; i < body.count; i++) body.pos.splice(i * 3, 3, 0, -0.21, L / 2);
  const along = (p: V3): V3 => [clamp(p[2] / L + 0.5), 0, 0];
  solid.add(body, { color: shade, rough: 0.36, density: 1, aux: along });
  // 眼睛在口裂末端的上方，一圈眼睑包着
  for (const m of [1, -1]) {
    const lid = sphere(0.17, 20, 12)
      .scale(0.42, 0.72, 1)
      .move(m * 1.405, -0.31, 3.9);
    const eye = sphere(0.075, 16, 10).move(m * 1.435, -0.31, 3.9);
    solid.add(lid, { color: C.whaleBack, rough: 0.4, density: 1, aux: along });
    solid.add(eye, { color: [0.004, 0.004, 0.005], rough: 0.1, density: 1, aux: along });
  }

  /** 翼形薄片：骨线 + 弦长 + 厚度，上下两面 */
  const fin = (
    path: (s: number) => V3,
    chord: (s: number) => number,
    thick: number,
    chordDir: V3,
    up: V3,
    aux: (s: number) => V3,
    mirror: boolean,
  ) => {
    for (const face of [1, -1]) {
      const p = patch(
        12,
        26,
        (u, v) => {
          const c = path(v);
          const w = chord(v);
          const k = u - 0.36;
          const h = thick * (1 - v * 0.75) * Math.sqrt(Math.max(0, u * (1 - u))) * 2 * face;
          return [
            c[0] + chordDir[0] * k * w + up[0] * h,
            c[1] + chordDir[1] * k * w + up[1] * h,
            c[2] + chordDir[2] * k * w + up[2] * h,
          ];
        },
        { size: [1, 4] },
      );
      const q = new Part().merge(p);
      if (mirror) q.scale(-1, 1, 1);
      // 按几何确定朝外的方向
      const m = q.count >> 1;
      const ny = q.nrm[m * 3] * up[0] * (mirror ? -1 : 1) + q.nrm[m * 3 + 1] * up[1] + q.nrm[m * 3 + 2] * up[2];
      if (ny * face < 0) q.invert();
      let i = 0;
      solid.add(q, {
        color: (pp, n) => {
          const s = Math.floor((i % (13 * 27)) / 13) / 26;
          const white = smoothstep(
            0.1,
            0.45,
            blotch(pp, [0.9, 1, 1.4], 3, 40) * 0.6 + (n[1] < 0 ? 0.6 : 0.12) + s * 0.1,
          );
          return [mix(back[0], belly[0], white), mix(back[1], belly[1], white), mix(back[2], belly[2], white)];
        },
        rough: 0.4,
        density: 1,
        aux: () => aux(Math.floor((i++ % (13 * 27)) / 13) / 26),
      });
    }
  };
  for (const m of [false, true]) {
    // 胸鳍：很长，前缘有结节
    fin(
      (s) => [1.35 + s * 3.5, -0.75 - s * 0.95 - s * s * 0.3, 2.35 - s * 1.35 - s * s * 0.9],
      (s) => (0.98 - 0.52 * s) * (1 - Math.pow(s, 7)) * (1 + 0.075 * Math.sin(s * 34)),
      0.13,
      [0.22, 0, -0.97],
      [0.18, 0.98, 0],
      (s) => [0.66, s, m ? -1 : 1],
      m,
    );
  }
  flukes(solid);
}

/** 尾叶一侧的长度 */
const FLUKE = 2.45;

/** 尾叶前后缘的 z。s 是离中线的距离 0..1；后缘中间有缺口，边上不齐 */
function flukeEdge(s: number): { lead: number; trail: number } {
  const root = -L / 2 + 0.95;
  const lead = root - 0.5 * s - 1.35 * Math.pow(s, 2.1);
  const notch = 0.42 * Math.exp(-Math.pow(s / 0.05, 1.4));
  const nicks = 0.035 * Math.abs(Math.sin(s * 31)) * smoothstep(0.06, 0.16, s);
  const trail =
    root - 1.52 - 0.34 * Math.sin(Math.min(1, s * 1.15) * Math.PI) * 0.6 - 0.4 * Math.pow(s, 3) + notch + nicks;
  // 尖端按椭圆收住
  const tip = Math.sqrt(Math.max(0, 1 - Math.pow(Math.max(0, s - 0.84) / 0.16, 2)));
  return { lead, trail: mix(lead, Math.min(trail, lead), tip) };
}

/** 尾叶：左右连成一整片。底面的黑白花纹每头鲸都不一样，人们靠它认鲸 */
function flukes(solid: Sink): void {
  const black = C.whaleBack;
  const white = C.whaleBelly;
  const [nu, nv] = [18, 110];
  for (const face of [1, -1]) {
    const part = patch(
      nu,
      nv,
      (u, v) => {
        const side = v * 2 - 1;
        // 靠近尖端时多布几排
        const s = Math.sin(Math.abs(side) * Math.PI * 0.5);
        const { lead, trail } = flukeEdge(s);
        const thick =
          (0.17 * Math.exp(-s * 5) + 0.085 * (1 - s)) * Math.sqrt(Math.max(0, u * (1 - u))) * 2 * (1 - 0.35 * u);
        const lift = 0.02 + 0.3 * s * s - 0.07 * s * u * (lead - trail);
        return [Math.sign(side) * s * FLUKE, lift + thick * face, mix(lead, trail, u)];
      },
      { size: [1.6, 5.4] },
    );
    const mid = (Math.floor(nv / 4) * (nu + 1) + (nu >> 1)) * 3 + 1;
    if (part.nrm[mid] * face < 0) part.invert();
    solid.add(part, {
      color: (p) => {
        const s = Math.abs(p[0]) / FLUKE;
        const { lead, trail } = flukeEdge(s);
        const u = clamp((p[2] - lead) / (trail - lead));
        const blot = blotch([p[0], 3.1, p[2]], [1.1, 1, 1.5], 4, 77);
        const scratch = smoothstep(0.3, 0.42, blotch([p[0], 1.7, p[2]], [1.1, 1, 6], 3, 78));
        const inner =
          smoothstep(0.05, 0.24, s) *
          (1 - smoothstep(0.7, 0.96, s)) *
          (1 - smoothstep(0.62, 0.9, u)) *
          smoothstep(0.02, 0.14, u);
        const k = face < 0 ? smoothstep(0.3, 0.44, inner * 0.62 + blot * 0.5) * (1 - 0.55 * scratch) : 0.06 * scratch;
        return [mix(black[0], white[0], k), mix(black[1], white[1], k), mix(black[2], white[2], k)];
      },
      rough: 0.34,
      density: 1,
      aux: () => [0, 0, 0],
    });
  }
}
