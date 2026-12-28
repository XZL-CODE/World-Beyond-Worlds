/**
 * 玻璃浮球的绳网与系绳。在外面看是几根细绳；
 * 进到球里抬头看，它们是横贯天空的六条巨索，所以三股绳的扭转是真的建出来的。
 */
import { add, cross, dot, len, mul, norm, sub, tube, curve, type Part } from '../kit.ts';
import { tint, type AddOpts, type Sink } from '../mesh.ts';
import { C } from '../palette.ts';
import { FLOAT, GLASS_R, S, type V3 } from '../scale.ts';
import { JETTY, jettyPoint } from './harbor.ts';

const R = GLASS_R * S;
/** 绳子半径 */
const ROPE_R = 0.0034;

/** 三股绳：三根细管绕着中心线拧在一起 */
function rope(path: V3[], r: number, pitch: number, seg = 9): Part[] {
  const n = path.length;
  const frames: { p: V3; N: V3; B: V3; s: number }[] = [];
  let N: V3 = [0, 0, 0];
  let s = 0;
  for (let i = 0; i < n; i++) {
    const T = norm(sub(path[Math.min(i + 1, n - 1)], path[Math.max(i - 1, 0)]));
    const ref: V3 = i === 0 ? (Math.abs(T[1]) < 0.9 ? [0, 1, 0] : [1, 0, 0]) : N;
    N = norm(sub(ref, mul(T, dot(ref, T))));
    if (i > 0) s += len(sub(path[i], path[i - 1]));
    frames.push({ p: path[i], N, B: cross(T, N), s });
  }
  return [0, 1, 2].map((k) => {
    const strand = frames.map(({ p, N: a, B: b, s: along }): V3 => {
      const t = (along / pitch) * Math.PI * 2 + (k * Math.PI * 2) / 3;
      return add(p, add(mul(a, Math.cos(t) * r * 0.52), mul(b, Math.sin(t) * r * 0.52)));
    });
    return tube(strand, r * 0.56, { seg });
  });
}

/** 按弧长重新采样，保证每圈扭转有足够的截面 */
function resample(path: V3[], step: number): V3[] {
  const out: V3[] = [path[0]];
  let need = step;
  for (let i = 1; i < path.length; i++) {
    let a = path[i - 1];
    const b = path[i];
    let l = len(sub(b, a));
    while (l >= need) {
      a = add(a, mul(sub(b, a), need / l));
      out.push(a);
      l = len(sub(b, a));
      need = step;
    }
    need -= l;
  }
  out.push(path[path.length - 1]);
  return out;
}

/** 浮球在外层世界里的绳网。球心在 FLOAT */
export function buildHarness(solid: Sink): void {
  const hemp: AddOpts = { color: C.tarred, rough: 1, aux: [0.9, 0, 0], density: 260 };
  const put = (parts: Part[], o: AddOpts) =>
    parts.forEach((p, i) => solid.add(p.at(FLOAT), { ...o, color: tint(C.tarred, 0.9 + 0.12 * i) }));
  const off = R + ROPE_R * 1.05;
  const pitch = 0.021;
  // 六条经线，正对来路（+z）的一格留空，好看清里面
  for (let k = 0; k < 6; k++) {
    const a = ((30 + k * 60) * Math.PI) / 180;
    const path: V3[] = [];
    for (let i = 0; i <= 150; i++) {
      const e = 1.49 - (i / 150) * 2.5;
      path.push([Math.sin(a) * Math.cos(e) * off, Math.sin(e) * off, Math.cos(a) * Math.cos(e) * off]);
    }
    put(rope(path, ROPE_R, pitch), hemp);
  }
  // 水下的收口圈与顶上的绳结
  const ring = (y: number, r: number, thick: number, turns = 1) => {
    const path: V3[] = [];
    const n = Math.round((r * Math.PI * 2 * turns) / 0.003);
    for (let i = 0; i <= n; i++) {
      const t = (i / n) * Math.PI * 2 * turns;
      path.push([Math.cos(t) * r, y + (turns > 1 ? (i / n - 0.5) * thick * 2 * turns : 0), Math.sin(t) * r]);
    }
    put(rope(path, thick, pitch), hemp);
  };
  const low = -0.62;
  ring(Math.sin(low) * off, Math.cos(low) * off, ROPE_R);
  ring(R + 0.006, 0.024, 0.0042, 2);
  ring(R + 0.022, 0.0125, 0.0042, 3);

  // 系到码头桩上的绳：中段几乎贴着水面
  const [px, pz] = jettyPoint(7.45, -0.7);
  const post: V3 = [px - FLOAT[0], JETTY.y + 0.34, pz - FLOAT[2]];
  const near: V3 = [post[0] - 0.11, post[1], post[2] + 0.06];
  const line = curve(
    [
      [0, R + 0.03, 0],
      [0.05, R + 0.052, -0.05],
      [0.3, 0.2, -0.34],
      [post[0] * 0.5, 0.075, post[2] * 0.5],
      [post[0] * 0.8, 0.42, post[2] * 0.8],
      near,
    ],
    26,
  );
  put(rope(resample(line, 0.0042), 0.0042, 0.027, 7), { ...hemp, density: 60 });
  const coil: V3[] = [];
  for (let i = 0; i <= 120; i++) {
    const t = (i / 120) * Math.PI * 2 * 3.4 + 2.6;
    coil.push([post[0] + Math.cos(t) * 0.117, post[1] + (i / 120 - 0.5) * 0.034, post[2] + Math.sin(t) * 0.117]);
  }
  put([tube(coil, 0.0048, { seg: 8 })], { ...hemp, density: 60 });
}
