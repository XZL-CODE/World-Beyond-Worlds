/**
 * 参数化建模工具。每个函数返回一个 Part：顶点、法线、纹理坐标（米）、
 * 以及光照贴图用的展开图（chart）。展开图同样以米计，由 mesh.ts 里的图集统一排布。
 *
 * 约定：三角形逆时针为正面；车削轮廓从底部中心出发，向外、向上、再回到顶部中心。
 */
import { ShapeUtils, Vector2 } from 'three';
import type { V3 } from './scale.ts';

export type V2 = [number, number];

interface ChartRef {
  start: number;
  count: number;
  w: number;
  h: number;
}

const TAU = Math.PI * 2;

export const add = (a: V3, b: V3): V3 => [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
export const sub = (a: V3, b: V3): V3 => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
export const mul = (a: V3, k: number): V3 => [a[0] * k, a[1] * k, a[2] * k];
export const dot = (a: V3, b: V3): number => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
export const cross = (a: V3, b: V3): V3 => [
  a[1] * b[2] - a[2] * b[1],
  a[2] * b[0] - a[0] * b[2],
  a[0] * b[1] - a[1] * b[0],
];
export const len = (a: V3): number => Math.sqrt(dot(a, a));
export const norm = (a: V3): V3 => {
  const l = len(a) || 1;
  return [a[0] / l, a[1] / l, a[2] / l];
};

export class Part {
  pos: number[] = [];
  nrm: number[] = [];
  uv: number[] = [];
  cuv: number[] = [];
  idx: number[] = [];
  charts: ChartRef[] = [];

  get count(): number {
    return this.pos.length / 3;
  }

  vert(p: V3, n: V3, uv: V2, cuv: V2): number {
    this.pos.push(p[0], p[1], p[2]);
    this.nrm.push(n[0], n[1], n[2]);
    this.uv.push(uv[0], uv[1]);
    this.cuv.push(cuv[0], cuv[1]);
    return this.pos.length / 3 - 1;
  }

  tri(a: number, b: number, c: number): void {
    this.idx.push(a, b, c);
  }

  quad(a: number, b: number, c: number, d: number): void {
    this.idx.push(a, b, c, a, c, d);
  }

  /** 把从 start 起的顶点登记成一张展开图 */
  chart(start: number, w: number, h: number): void {
    this.charts.push({ start, count: this.count - start, w: Math.max(w, 1e-4), h: Math.max(h, 1e-4) });
  }

  /** 任意变形；法线用 nrmFn 变换（缺省不变） */
  map(fn: (p: V3) => V3, nrmFn?: (n: V3, p: V3) => V3): this {
    for (let i = 0; i < this.pos.length; i += 3) {
      const p: V3 = [this.pos[i], this.pos[i + 1], this.pos[i + 2]];
      if (nrmFn) {
        const n = nrmFn([this.nrm[i], this.nrm[i + 1], this.nrm[i + 2]], p);
        this.nrm[i] = n[0];
        this.nrm[i + 1] = n[1];
        this.nrm[i + 2] = n[2];
      }
      const q = fn(p);
      this.pos[i] = q[0];
      this.pos[i + 1] = q[1];
      this.pos[i + 2] = q[2];
    }
    return this;
  }

  move(x: number, y: number, z: number): this {
    return this.map((p) => [p[0] + x, p[1] + y, p[2] + z]);
  }

  at(p: V3): this {
    return this.move(p[0], p[1], p[2]);
  }

  /** 用一组正交基重新摆放：原 x/y/z 轴分别指向 ax/ay/az */
  basis(ax: V3, ay: V3, az: V3): this {
    const f = (p: V3): V3 => [
      ax[0] * p[0] + ay[0] * p[1] + az[0] * p[2],
      ax[1] * p[0] + ay[1] * p[1] + az[1] * p[2],
      ax[2] * p[0] + ay[2] * p[1] + az[2] * p[2],
    ];
    return this.map(f, f);
  }

  rotX(a: number): this {
    const c = Math.cos(a);
    const s = Math.sin(a);
    return this.basis([1, 0, 0], [0, c, s], [0, -s, c]);
  }

  rotY(a: number): this {
    const c = Math.cos(a);
    const s = Math.sin(a);
    return this.basis([c, 0, -s], [0, 1, 0], [s, 0, c]);
  }

  rotZ(a: number): this {
    const c = Math.cos(a);
    const s = Math.sin(a);
    return this.basis([c, s, 0], [-s, c, 0], [0, 0, 1]);
  }

  scale(x: number, y = x, z = x): this {
    const flip = x * y * z < 0;
    this.map(
      (p) => [p[0] * x, p[1] * y, p[2] * z],
      (n) => norm([n[0] / x, n[1] / y, n[2] / z]),
    );
    if (flip) this.flipWinding();
    return this;
  }

  flipWinding(): this {
    for (let i = 0; i < this.idx.length; i += 3) {
      const t = this.idx[i + 1];
      this.idx[i + 1] = this.idx[i + 2];
      this.idx[i + 2] = t;
    }
    return this;
  }

  /** 翻成朝内的面 */
  invert(): this {
    for (let i = 0; i < this.nrm.length; i++) this.nrm[i] = -this.nrm[i];
    return this.flipWinding();
  }

  /** 纹理坐标整体平移 / 交换轴，避免同类零件的木纹重复 */
  shiftUv(du: number, dv: number): this {
    for (let i = 0; i < this.uv.length; i += 2) {
      this.uv[i] += du;
      this.uv[i + 1] += dv;
    }
    return this;
  }

  clone(): Part {
    const q = new Part();
    q.pos = this.pos.slice();
    q.nrm = this.nrm.slice();
    q.uv = this.uv.slice();
    q.cuv = this.cuv.slice();
    q.idx = this.idx.slice();
    q.charts = this.charts.map((c) => ({ ...c }));
    return q;
  }

  merge(...others: Part[]): this {
    for (const o of others) {
      const base = this.count;
      const push = (dst: number[], src: number[]) => {
        for (let i = 0; i < src.length; i++) dst.push(src[i]);
      };
      push(this.pos, o.pos);
      push(this.nrm, o.nrm);
      push(this.uv, o.uv);
      push(this.cuv, o.cuv);
      for (let i = 0; i < o.idx.length; i++) this.idx.push(o.idx[i] + base);
      for (const c of o.charts) this.charts.push({ ...c, start: c.start + base });
    }
    return this;
  }
}

/** 按现有三角形重算平滑法线（位置相同的顶点合并计算），用于变形之后 */
export function smoothNormals(p: Part, tol = 1e-5): Part {
  const acc = new Map<string, V3>();
  const key = (i: number) =>
    `${Math.round(p.pos[i * 3] / tol)},${Math.round(p.pos[i * 3 + 1] / tol)},${Math.round(p.pos[i * 3 + 2] / tol)}`;
  const keys: string[] = [];
  for (let i = 0; i < p.count; i++) keys.push(key(i));
  const at = (i: number): V3 => [p.pos[i * 3], p.pos[i * 3 + 1], p.pos[i * 3 + 2]];
  for (let t = 0; t < p.idx.length; t += 3) {
    const [a, b, c] = [p.idx[t], p.idx[t + 1], p.idx[t + 2]];
    const n = cross(sub(at(b), at(a)), sub(at(c), at(a)));
    for (const i of [a, b, c]) {
      const cur = acc.get(keys[i]);
      if (cur) {
        cur[0] += n[0];
        cur[1] += n[1];
        cur[2] += n[2];
      } else {
        acc.set(keys[i], [...n]);
      }
    }
  }
  for (let i = 0; i < p.count; i++) {
    const n = norm(acc.get(keys[i]) ?? [0, 1, 0]);
    p.nrm[i * 3] = n[0];
    p.nrm[i * 3 + 1] = n[1];
    p.nrm[i * 3 + 2] = n[2];
  }
  return p;
}

/** 圆角盒一条边上的网格线：两端各 seg 段圆角 + 中间 div 段 */
function boxLines(half: number, r: number, seg: number, div: number): number[] {
  const out: number[] = [];
  const inner = half - r;
  if (r > 0) {
    for (let i = 0; i < seg; i++) out.push(-inner - r * Math.tan((1 - i / seg) * (Math.PI / 4)));
  }
  for (let i = 0; i <= div; i++) out.push(-inner + (2 * inner * i) / div);
  if (r > 0) {
    for (let i = 1; i <= seg; i++) out.push(inner + r * Math.tan((i / seg) * (Math.PI / 4)));
  }
  return out;
}

interface BoxOpts {
  /** 圆角半径 */
  r?: number;
  /** 圆角分段 */
  seg?: number;
  /** 三个方向的细分 */
  div?: [number, number, number];
  /** 省略哪些面，如 '-y+z' */
  skip?: string;
  /** 木纹方向：0/1/2 对应 x/y/z，缺省取最长边 */
  grain?: 0 | 1 | 2;
}

/** 以原点为中心的圆角盒 */
export function box(w: number, h: number, d: number, o: BoxOpts = {}): Part {
  const part = new Part();
  const half = [w / 2, h / 2, d / 2];
  const r = Math.min(o.r ?? 0.0015, half[0] * 0.98, half[1] * 0.98, half[2] * 0.98);
  const seg = o.seg ?? 1;
  const div = o.div ?? [1, 1, 1];
  const skip = o.skip ?? '';
  const grain = o.grain ?? (w >= h && w >= d ? 0 : h >= d ? 1 : 2);
  const axisName = 'xyz';
  for (let a = 0; a < 3; a++) {
    for (const s of [1, -1]) {
      if (skip.includes((s > 0 ? '+' : '-') + axisName[a])) continue;
      // b × c = +a；负面交换两轴保持逆时针
      let b = (a + 1) % 3;
      let c = (a + 2) % 3;
      if (s < 0) [b, c] = [c, b];
      const lb = boxLines(half[b], r, seg, div[b]);
      const lc = boxLines(half[c], r, seg, div[c]);
      const start = part.count;
      for (const vc of lc) {
        for (const vb of lb) {
          const p: V3 = [0, 0, 0];
          p[a] = s * half[a];
          p[b] = vb;
          p[c] = vc;
          let n: V3 = [0, 0, 0];
          let q: V3 = p;
          if (r > 0) {
            const inner = p.map((x, i) => Math.min(Math.max(x, -(half[i] - r)), half[i] - r)) as V3;
            n = norm(sub(p, inner));
            q = add(inner, mul(n, r));
          } else {
            n[a] = s;
          }
          // 纹理 u 沿木纹；端面看到的是年轮截面，压缩一个方向
          let tu: number;
          let tv: number;
          if (b === grain) [tu, tv] = [vb, vc + p[a] * 0.7];
          else if (c === grain) [tu, tv] = [vc, vb + p[a] * 0.7];
          else [tu, tv] = [vb * 0.12, vc];
          part.vert(q, n, [tu, tv], [vb + half[b], vc + half[c]]);
        }
      }
      const nb = lb.length;
      for (let j = 0; j < lc.length - 1; j++) {
        for (let i = 0; i < nb - 1; i++) {
          const k = start + j * nb + i;
          part.quad(k, k + 1, k + 1 + nb, k + nb);
        }
      }
      part.chart(start, half[b] * 2, half[c] * 2);
    }
  }
  return part;
}

interface LatheOpts {
  seg?: number;
  /** 相邻线段夹角超过它就断开法线（弧度） */
  crease?: number;
  /** 起止角，缺省整圈 */
  from?: number;
  to?: number;
}

/** 绕 y 轴车削。轮廓点为 [半径, 高度] */
export function lathe(profile: V2[], o: LatheOpts = {}): Part {
  const seg = o.seg ?? 48;
  const crease = Math.cos(o.crease ?? 0.6);
  const from = o.from ?? 0;
  const to = o.to ?? TAU;
  const part = new Part();
  const segN: V2[] = [];
  const segL: number[] = [];
  for (let i = 0; i < profile.length - 1; i++) {
    const dr = profile[i + 1][0] - profile[i][0];
    const dy = profile[i + 1][1] - profile[i][1];
    const l = Math.hypot(dr, dy) || 1e-9;
    segN.push([dy / l, -dr / l]);
    segL.push(l);
  }
  let runStart = 0;
  let along = 0;
  for (let i = 0; i < segN.length; i++) {
    const last = i === segN.length - 1;
    const sharp = last || segN[i][0] * segN[i + 1][0] + segN[i][1] * segN[i + 1][1] < crease;
    if (!sharp) continue;
    // 轮廓 [runStart .. i+1] 是一段光滑曲面
    const start = part.count;
    let runLen = 0;
    let rMax = 0;
    for (let k = runStart; k <= i + 1; k++) {
      const n0 = k > runStart ? segN[k - 1] : segN[k];
      const n1 = k <= i ? segN[k] : segN[k - 1];
      const nr = n0[0] + n1[0];
      const ny = n0[1] + n1[1];
      const nl = Math.hypot(nr, ny) || 1;
      const [r, y] = profile[k];
      rMax = Math.max(rMax, r);
      for (let j = 0; j <= seg; j++) {
        const t = j / seg;
        const th = from + (to - from) * t;
        const c = Math.cos(th);
        const s = Math.sin(th);
        part.vert(
          [r * c, y, r * s],
          [(nr / nl) * c, ny / nl, (nr / nl) * s],
          [t * (to - from) * 0.5, along + runLen],
          [t, runLen],
        );
      }
      if (k <= i) runLen += segL[k];
    }
    const cols = seg + 1;
    const rows = i + 2 - runStart;
    const wide = rMax * Math.abs(to - from);
    for (let v = start; v < part.count; v++) part.cuv[v * 2] *= wide;
    for (let k = 0; k < rows - 1; k++) {
      for (let j = 0; j < seg; j++) {
        const a = start + k * cols + j;
        if (profile[runStart + k][0] > 1e-7) part.tri(a, a + cols, a + 1);
        if (profile[runStart + k + 1][0] > 1e-7) part.tri(a + 1, a + cols, a + cols + 1);
      }
    }
    part.chart(start, wide, runLen);
    along += runLen;
    runStart = i + 1;
  }
  return part;
}

interface TubeOpts {
  seg?: number;
  closed?: boolean;
  caps?: boolean;
  /** 截面椭圆比例 [沿 N, 沿 B] */
  oval?: V2;
  /** 锁定截面朝向：N 尽量贴近该方向 */
  up?: V3;
}

/** 沿折线扫掠的管。半径可以是常数或 t∈[0,1] 的函数 */
export function tube(path: V3[], radius: number | ((t: number) => number), o: TubeOpts = {}): Part {
  const seg = o.seg ?? 10;
  const closed = o.closed ?? false;
  const oval = o.oval ?? [1, 1];
  const rad = typeof radius === 'number' ? () => radius : radius;
  const pts = closed ? [...path, path[0]] : path;
  const n = pts.length;
  const part = new Part();
  const tangent = (i: number): V3 => {
    if (closed) {
      const a = pts[(i - 1 + n - 1) % (n - 1)];
      const b = pts[(i + 1) % (n - 1)];
      return norm(sub(b, a));
    }
    return norm(sub(pts[Math.min(i + 1, n - 1)], pts[Math.max(i - 1, 0)]));
  };
  let T = tangent(0);
  const seed: V3 = o.up ?? (Math.abs(T[1]) < 0.9 ? [0, 1, 0] : [1, 0, 0]);
  let N = norm(sub(seed, mul(T, dot(seed, T))));
  const start = part.count;
  let along = 0;
  let rMax = 0;
  const rings: { p: V3; T: V3; N: V3; B: V3; r: number }[] = [];
  for (let i = 0; i < n; i++) {
    T = tangent(i);
    const ref: V3 = o.up ?? N;
    N = norm(sub(ref, mul(T, dot(ref, T))));
    const B = cross(T, N);
    const t = i / (n - 1);
    const r = rad(t);
    rMax = Math.max(rMax, r * Math.max(oval[0], oval[1]));
    if (i > 0) along += len(sub(pts[i], pts[i - 1]));
    rings.push({ p: pts[i], T, N, B, r });
    for (let j = 0; j <= seg; j++) {
      const a = (j / seg) * TAU;
      const c = Math.cos(a);
      const s = Math.sin(a);
      const off = add(mul(N, c * r * oval[0]), mul(B, s * r * oval[1]));
      const nn = norm(add(mul(N, c * oval[1]), mul(B, s * oval[0])));
      part.vert(add(pts[i], off), nn, [along, (j / seg) * TAU * r], [along, j / seg]);
    }
  }
  const wide = TAU * rMax;
  for (let v = start; v < part.count; v++) part.cuv[v * 2 + 1] *= wide;
  const cols = seg + 1;
  for (let i = 0; i < n - 1; i++) {
    for (let j = 0; j < seg; j++) {
      const a = start + i * cols + j;
      part.quad(a, a + 1, a + cols + 1, a + cols);
    }
  }
  part.chart(start, along, wide);
  if (!closed && (o.caps ?? true)) {
    for (const end of [0, n - 1]) {
      const { p, T: t, N: nn, B, r } = rings[end];
      if (r < 1e-6) continue;
      const nrm = end === 0 ? mul(t, -1) : t;
      const cs = part.count;
      part.vert(p, nrm, [0, 0], [r, r]);
      for (let j = 0; j <= seg; j++) {
        const a = (j / seg) * TAU;
        const x = Math.cos(a) * r * oval[0];
        const y = Math.sin(a) * r * oval[1];
        part.vert(add(p, add(mul(nn, x), mul(B, y))), nrm, [x, y], [r + x / oval[0], r + y / oval[1]]);
      }
      for (let j = 0; j < seg; j++) {
        if (end === 0) part.tri(cs, cs + j + 2, cs + j + 1);
        else part.tri(cs, cs + j + 1, cs + j + 2);
      }
      part.chart(cs, r * 2, r * 2);
    }
  }
  return part;
}

/** 过控制点的 Catmull-Rom 曲线采样 */
export function curve(points: V3[], per = 8, closed = false): V3[] {
  const n = points.length;
  const get = (i: number): V3 => {
    if (closed) return points[((i % n) + n) % n];
    if (i < 0) return sub(mul(points[0], 2), points[1]);
    if (i >= n) return sub(mul(points[n - 1], 2), points[n - 2]);
    return points[i];
  };
  const out: V3[] = [];
  const spans = closed ? n : n - 1;
  for (let i = 0; i < spans; i++) {
    const [a, b, c, d] = [get(i - 1), get(i), get(i + 1), get(i + 2)];
    for (let k = 0; k < per; k++) {
      const t = k / per;
      const t2 = t * t;
      const t3 = t2 * t;
      out.push(
        [0, 1, 2].map(
          (m) =>
            0.5 *
            (2 * b[m] +
              (c[m] - a[m]) * t +
              (2 * a[m] - 5 * b[m] + 4 * c[m] - d[m]) * t2 +
              (3 * b[m] - a[m] - 3 * c[m] + d[m]) * t3),
        ) as V3,
      );
    }
  }
  if (!closed) out.push([...points[n - 1]]);
  return out;
}

interface ExtrudeOpts {
  /** 上下边缘的倒角 */
  bevel?: number;
  /** 孔洞轮廓，顺时针 */
  holes?: V2[][];
  crease?: number;
}

/** 把 xy 平面的闭合轮廓（逆时针）沿 +z 拉伸 depth，底面在 z = 0 */
export function extrude(contour: V2[], depth: number, o: ExtrudeOpts = {}): Part {
  const part = new Part();
  const bevel = o.bevel ?? 0;
  const crease = Math.cos(o.crease ?? 0.5);
  const holes = o.holes ?? [];

  const edgeNormals = (ring: V2[]) =>
    ring.map((p, i) => {
      const q = ring[(i + 1) % ring.length];
      const dx = q[0] - p[0];
      const dy = q[1] - p[1];
      const l = Math.hypot(dx, dy) || 1e-9;
      return [dy / l, -dx / l] as V2;
    });

  /** 顶点沿平均法线内缩（倒角用） */
  const inset = (ring: V2[], by: number): V2[] => {
    const en = edgeNormals(ring);
    return ring.map((p, i) => {
      const a = en[(i - 1 + ring.length) % ring.length];
      const b = en[i];
      const mx = a[0] + b[0];
      const my = a[1] + b[1];
      const k = 2 / Math.max(mx * mx + my * my, 0.35);
      return [p[0] - mx * k * by, p[1] - my * k * by];
    });
  };

  const cap = (ring: V2[], hs: V2[][], z: number, up: boolean) => {
    const c = ring.map((p) => new Vector2(p[0], p[1]));
    const hh = hs.map((h) => h.map((p) => new Vector2(p[0], p[1])));
    const tris = ShapeUtils.triangulateShape(c, hh);
    const all = [...ring, ...hs.flat()];
    const xs = all.map((p) => p[0]);
    const ys = all.map((p) => p[1]);
    const x0 = Math.min(...xs);
    const y0 = Math.min(...ys);
    const start = part.count;
    for (const p of all) {
      part.vert([p[0], p[1], z], [0, 0, up ? 1 : -1], [p[0], p[1]], [p[0] - x0, p[1] - y0]);
    }
    for (const t of tris) {
      if (up) part.tri(start + t[0], start + t[1], start + t[2]);
      else part.tri(start + t[0], start + t[2], start + t[1]);
    }
    part.chart(start, Math.max(...xs) - x0, Math.max(...ys) - y0);
  };

  const wall = (ring: V2[]) => {
    const n = ring.length;
    const en = edgeNormals(ring);
    const inner = bevel > 0 ? inset(ring, bevel) : ring;
    // 沿厚度方向的几道环：内缩底、底、顶、内缩顶
    const levels: { ring: V2[]; z: number; nz: number }[] =
      bevel > 0
        ? [
            { ring: inner, z: 0, nz: -1 },
            { ring, z: bevel, nz: -0.35 },
            { ring, z: depth - bevel, nz: 0.35 },
            { ring: inner, z: depth, nz: 1 },
          ]
        : [
            { ring, z: 0, nz: 0 },
            { ring, z: depth, nz: 0 },
          ];
    const start = part.count;
    const cols: number[] = [];
    let along = 0;
    for (let i = 0; i <= n; i++) {
      const k = i % n;
      const prev = en[(k - 1 + n) % n];
      const next = en[k];
      const sharp = prev[0] * next[0] + prev[1] * next[1] < crease;
      const push = (nn: V2) => {
        cols.push(part.count);
        for (const lv of levels) {
          const p = lv.ring[k];
          part.vert([p[0], p[1], lv.z], norm([nn[0], nn[1], lv.nz]), [lv.z, along], [along, lv.z]);
        }
      };
      if (sharp) {
        if (i > 0) push(prev);
        if (i < n) push(next);
      } else {
        const m: V2 = [prev[0] + next[0], prev[1] + next[1]];
        const l = Math.hypot(m[0], m[1]) || 1;
        push([m[0] / l, m[1] / l]);
      }
      if (i < n) along += Math.hypot(ring[(k + 1) % n][0] - ring[k][0], ring[(k + 1) % n][1] - ring[k][1]);
    }
    for (let i = 0; i < cols.length - 1; i++) {
      const a = cols[i];
      const b = cols[i + 1];
      const pa = [part.pos[a * 3], part.pos[a * 3 + 1]];
      const pb = [part.pos[b * 3], part.pos[b * 3 + 1]];
      if (Math.hypot(pa[0] - pb[0], pa[1] - pb[1]) < 1e-9) continue;
      for (let l = 0; l < levels.length - 1; l++) part.quad(a + l, b + l, b + l + 1, a + l + 1);
    }
    part.chart(start, along, depth);
  };

  const capRing = bevel > 0 ? inset(contour, bevel) : contour;
  const capHoles = bevel > 0 ? holes.map((h) => inset(h, bevel)) : holes;
  cap(capRing, capHoles, 0, false);
  cap(capRing, capHoles, depth, true);
  wall(contour);
  for (const h of holes) wall(h);
  return part;
}

interface PatchOpts {
  /** 展开图尺寸（米），缺省按参数方向的弧长估计 */
  size?: V2;
  /** 同时生成背面 */
  double?: boolean;
}

/** 参数曲面 (u,v)∈[0,1]² → 位置。法线朝 ∂u × ∂v */
export function patch(nu: number, nv: number, fn: (u: number, v: number) => V3, o: PatchOpts = {}): Part {
  const part = new Part();
  const e = 1e-4;
  let w = 0;
  let h = 0;
  const start = part.count;
  const mid: V3[] = [];
  const midV: V3[] = [];
  for (let i = 0; i <= nu; i++) mid.push(fn(i / nu, 0.5));
  for (let j = 0; j <= nv; j++) midV.push(fn(0.5, j / nv));
  for (let i = 0; i < nu; i++) w += len(sub(mid[i + 1], mid[i]));
  for (let j = 0; j < nv; j++) h += len(sub(midV[j + 1], midV[j]));
  if (o.size) [w, h] = o.size;
  for (let j = 0; j <= nv; j++) {
    for (let i = 0; i <= nu; i++) {
      const u = i / nu;
      const v = j / nv;
      const p = fn(u, v);
      const du = sub(fn(Math.min(u + e, 1), v), fn(Math.max(u - e, 0), v));
      const dv = sub(fn(u, Math.min(v + e, 1)), fn(u, Math.max(v - e, 0)));
      part.vert(p, norm(cross(du, dv)), [u * w, v * h], [u * w, v * h]);
    }
  }
  for (let j = 0; j < nv; j++) {
    for (let i = 0; i < nu; i++) {
      const a = start + j * (nu + 1) + i;
      part.quad(a, a + 1, a + nu + 2, a + nu + 1);
    }
  }
  part.chart(start, w, h);
  if (o.double) part.merge(part.clone().invert());
  return part;
}

export function sphere(r: number, seg = 32, rings = 16): Part {
  const profile: V2[] = [];
  for (let i = 0; i <= rings; i++) {
    const a = -Math.PI / 2 + (Math.PI * i) / rings;
    profile.push([Math.max(0, r * Math.cos(a)), r * Math.sin(a)]);
  }
  return lathe(profile, { seg, crease: 2 });
}

/** 两点之间的圆柱杆 */
export function rod(a: V3, b: V3, r: number, seg = 10): Part {
  return tube([a, b], r, { seg });
}

/** 圆弧轮廓点（车削 / 拉伸时拼轮廓用） */
export function arc(cx: number, cy: number, r: number, a0: number, a1: number, n: number): V2[] {
  const out: V2[] = [];
  for (let i = 0; i <= n; i++) {
    const a = a0 + ((a1 - a0) * i) / n;
    out.push([cx + Math.cos(a) * r, cy + Math.sin(a) * r]);
  }
  return out;
}

/** 圆角矩形轮廓，逆时针，以原点为中心 */
export function roundRect(w: number, h: number, r: number, n = 4): V2[] {
  const x = w / 2 - r;
  const y = h / 2 - r;
  const q = Math.PI / 2;
  return [
    ...arc(x, -y, r, -q, 0, n),
    ...arc(x, y, r, 0, q, n),
    ...arc(-x, y, r, q, 2 * q, n),
    ...arc(-x, -y, r, 2 * q, 3 * q, n),
  ];
}
