/**
 * Sink：同一种材质的零件合并成一个网格。
 * Atlas：给所有零件的展开图排版，得到光照贴图坐标。
 * 排版只依赖取整后的尺寸和登记顺序，每次载入结果一致。
 */
import type { Part, V2 } from './kit.ts';
import type { V3 } from './scale.ts';

class Grow {
  a: Float32Array;
  n = 0;

  constructor(cap = 4096) {
    this.a = new Float32Array(cap);
  }

  reserve(extra: number): void {
    if (this.n + extra <= this.a.length) return;
    let cap = this.a.length * 2;
    while (cap < this.n + extra) cap *= 2;
    const b = new Float32Array(cap);
    b.set(this.a.subarray(0, this.n));
    this.a = b;
  }

  push(v: number): void {
    if (this.n === this.a.length) this.reserve(1);
    this.a[this.n++] = v;
  }

  done(): Float32Array {
    return this.a.slice(0, this.n);
  }
}

/** 多个零件共用一张平面展开图（地板、墙面），避免每块板一张小图 */
interface PlanarChart {
  id: number;
  w: number;
  h: number;
  map: (p: V3) => V2;
}

export interface AddOpts {
  /** 线性空间颜色，与材质纹理相乘 */
  color?: V3 | ((p: V3, n: V3) => V3);
  /** 粗糙度倍率 0..2 */
  rough?: number;
  /** 光照贴图密度（纹素 / 米） */
  density?: number;
  planar?: PlanarChart;
  /** 自定义每顶点数据（动画出生时间、随机相位等） */
  aux?: V3 | ((p: V3, n: V3) => V3);
}

export interface MeshData {
  pos: Float32Array;
  nrm: Float32Array;
  uv: Float32Array;
  lm: Float32Array;
  col: Float32Array;
  aux: Float32Array;
  idx: Uint32Array;
}

export class Sink {
  readonly atlas: Atlas | null;
  private pos = new Grow();
  private nrm = new Grow();
  private uv = new Grow();
  private col = new Grow();
  private aux = new Grow();
  lm = new Float32Array(0);
  private idx: number[] = [];

  constructor(atlas: Atlas | null) {
    this.atlas = atlas;
  }

  get count(): number {
    return this.pos.n / 3;
  }

  add(part: Part, o: AddOpts = {}): this {
    const base = this.count;
    const n = part.count;
    const { color = [1, 1, 1], rough = 1, density = 120, aux = [0, 0, 0] } = o;
    for (const g of [this.pos, this.nrm, this.col, this.aux]) g.reserve(n * 4);
    this.uv.reserve(n * 2);
    for (let i = 0; i < n; i++) {
      const p: V3 = [part.pos[i * 3], part.pos[i * 3 + 1], part.pos[i * 3 + 2]];
      const m: V3 = [part.nrm[i * 3], part.nrm[i * 3 + 1], part.nrm[i * 3 + 2]];
      this.pos.push(p[0]);
      this.pos.push(p[1]);
      this.pos.push(p[2]);
      this.nrm.push(m[0]);
      this.nrm.push(m[1]);
      this.nrm.push(m[2]);
      this.uv.push(part.uv[i * 2]);
      this.uv.push(part.uv[i * 2 + 1]);
      const c = typeof color === 'function' ? color(p, m) : color;
      this.col.push(c[0]);
      this.col.push(c[1]);
      this.col.push(c[2]);
      this.col.push(rough * 0.5);
      const x = typeof aux === 'function' ? aux(p, m) : aux;
      this.aux.push(x[0]);
      this.aux.push(x[1]);
      this.aux.push(x[2]);
    }
    for (let i = 0; i < part.idx.length; i++) this.idx.push(part.idx[i] + base);
    if (this.atlas) {
      if (o.planar) {
        const { map } = o.planar;
        const cuv = new Float32Array(n * 2);
        for (let i = 0; i < n; i++) {
          const [u, v] = map([part.pos[i * 3], part.pos[i * 3 + 1], part.pos[i * 3 + 2]]);
          cuv[i * 2] = u;
          cuv[i * 2 + 1] = v;
        }
        this.atlas.span(o.planar.id, this, base, cuv);
      } else {
        for (const c of part.charts) {
          const cuv = Float32Array.from(part.cuv.slice(c.start * 2, (c.start + c.count) * 2));
          const id = this.atlas.open(c.w, c.h, density);
          this.atlas.span(id, this, base + c.start, cuv);
        }
      }
    }
    return this;
  }

  done(): MeshData {
    const lm = this.lm.length === this.count * 2 ? this.lm : new Float32Array(this.count * 2);
    return {
      pos: this.pos.done(),
      nrm: this.nrm.done(),
      uv: this.uv.done(),
      lm,
      col: this.col.done(),
      aux: this.aux.done(),
      idx: Uint32Array.from(this.idx),
    };
  }
}

interface Chart {
  w: number;
  h: number;
  density: number;
  spans: { sink: Sink; start: number; cuv: Float32Array }[];
}

const PAD = 2;

export class Atlas {
  readonly size: number;
  private charts: Chart[] = [];
  /** 排版后占用的高度，超过 size 说明放不下 */
  used = 0;
  /** 排版结果的校验和，几何有任何变化它都会变 */
  hash = 0;

  constructor(size: number) {
    this.size = size;
  }

  open(w: number, h: number, density: number): number {
    this.charts.push({ w, h, density, spans: [] });
    return this.charts.length - 1;
  }

  planar(w: number, h: number, density: number, map: (p: V3) => V2): PlanarChart {
    return { id: this.open(w, h, density), w, h, map };
  }

  span(id: number, sink: Sink, start: number, cuv: Float32Array): void {
    this.charts[id].spans.push({ sink, start, cuv });
  }

  /** 取整前先量化再减一点余量，吸收不同引擎三角函数末位的差异 */
  private texels(meters: number, density: number): number {
    const t = Math.round(meters * density * 256) / 256;
    return Math.min(this.size - PAD * 2, Math.max(2, Math.ceil(t - 0.02)));
  }

  pack(): this {
    const items = this.charts.map((c, id) => {
      let w = this.texels(c.w, c.density);
      let h = this.texels(c.h, c.density);
      const flip = h > w;
      if (flip) [w, h] = [h, w];
      return { id, w, h, flip };
    });
    items.sort((a, b) => b.h - a.h || b.w - a.w || a.id - b.id);

    const touched = new Set<Sink>();
    for (const c of this.charts) for (const s of c.spans) touched.add(s.sink);
    for (const s of touched) s.lm = new Float32Array(s.count * 2);

    let x = 0;
    let y = 0;
    let shelf = 0;
    let hash = 2166136261;
    for (const it of items) {
      const w = it.w + PAD * 2;
      const h = it.h + PAD * 2;
      if (x + w > this.size) {
        x = 0;
        y += shelf;
        shelf = 0;
      }
      if (shelf === 0) shelf = h;
      const c = this.charts[it.id];
      for (const sp of c.spans) {
        for (let i = 0; i < sp.cuv.length / 2; i++) {
          let u = Math.min(Math.max(sp.cuv[i * 2] / c.w, 0), 1);
          let v = Math.min(Math.max(sp.cuv[i * 2 + 1] / c.h, 0), 1);
          if (it.flip) [u, v] = [v, u];
          // 边界顶点落在纹素中心，双线性采样不会读到邻居
          sp.sink.lm[(sp.start + i) * 2] = (x + PAD + 0.5 + u * (it.w - 1)) / this.size;
          sp.sink.lm[(sp.start + i) * 2 + 1] = (y + PAD + 0.5 + v * (it.h - 1)) / this.size;
        }
      }
      for (const k of [it.id, x, y, it.w, it.h]) hash = Math.imul(hash ^ k, 16777619);
      x += w;
    }
    this.used = y + shelf;
    this.hash = hash >>> 0;
    return this;
  }
}

/** sRGB 十六进制 → 线性颜色 */
export function hex(c: number): V3 {
  const f = (v: number) => {
    const x = v / 255;
    return x <= 0.04045 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4);
  };
  return [f((c >> 16) & 255), f((c >> 8) & 255), f(c & 255)];
}

export const tint = (c: V3, k: number): V3 => [c[0] * k, c[1] * k, c[2] * k];
