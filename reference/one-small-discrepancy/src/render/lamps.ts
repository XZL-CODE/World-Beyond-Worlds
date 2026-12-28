/** 岛上的灯：路边灯笼（位置来自访客看过的地方）、灯塔、小窗。生成实例、光晕和地面光照图。 */
import {
  BufferAttribute,
  DataTexture,
  DataUtils,
  DynamicDrawUsage,
  HalfFloatType,
  InstancedBufferAttribute,
  InstancedBufferGeometry,
  LinearFilter,
  RGBAFormat,
  UnsignedByteType,
  type Texture,
} from 'three';
import { CHIMNEY_AT, ROUND_WINDOW_AT } from '../world/island/cottage.ts';
import { WICK, buildLantern } from '../world/island/lantern.ts';
import { LIGHT_AT } from '../world/island/lighthouse.ts';
import { LIT_WINDOWS } from '../world/island/observatory.ts';
import { hash2 } from '../world/noise.ts';
import type { V3 } from '../world/scale.ts';
import { quadGeometry } from './fx.ts';
import { packNormals } from './gpu.ts';

const MAX_LANTERNS = 72;
/** 光照图边长（纹素）与覆盖范围（米） */
const MAP = 512;
const SPAN = 116;

const FIXED_GLOWS: [V3, number, V3, number][] = [
  [LIGHT_AT, 3.4, [1.0, 0.74, 0.42], 1],
  [ROUND_WINDOW_AT, 1.5, [1.0, 0.55, 0.24], 2],
  ...LIT_WINDOWS.map((at): (typeof FIXED_GLOWS)[number] => [at, 0.62, [1.0, 0.6, 0.3], 3]),
  [[0, 0, 0], 2.6, [1.0, 0.86, 0.66], 4],
];

export class LampLight {
  readonly black: Texture;
  readonly map: DataTexture;
  readonly geometry: InstancedBufferGeometry;
  readonly halos: InstancedBufferGeometry;
  readonly chimney = CHIMNEY_AT;
  private readonly light = new Uint16Array(MAP * MAP * 4);

  constructor() {
    const black = new DataTexture(new Uint8Array([0, 0, 0, 0]), 1, 1, RGBAFormat, UnsignedByteType);
    black.needsUpdate = true;
    this.black = black;
    this.map = new DataTexture(this.light, MAP, MAP, RGBAFormat, HalfFloatType);
    this.map.magFilter = this.map.minFilter = LinearFilter;
    this.map.needsUpdate = true;

    const m = buildLantern();
    const g = new InstancedBufferGeometry();
    g.setAttribute('position', new BufferAttribute(m.pos, 3));
    g.setAttribute('normal', new BufferAttribute(packNormals(m.nrm), 4, true));
    g.setAttribute('uv', new BufferAttribute(m.uv, 2));
    g.setAttribute('lm', new BufferAttribute(m.lm, 2));
    g.setAttribute('color', new BufferAttribute(m.col, 4));
    g.setAttribute('aux', new BufferAttribute(m.aux, 3));
    g.setIndex(new BufferAttribute(m.idx, 1));
    const dyn = (n: number) => new InstancedBufferAttribute(new Float32Array(n * 4), 4).setUsage(DynamicDrawUsage);
    g.setAttribute('instA', dyn(MAX_LANTERNS));
    g.setAttribute('instB', dyn(MAX_LANTERNS));
    g.instanceCount = MAX_LANTERNS;
    this.geometry = g;

    const h = quadGeometry();
    const total = MAX_LANTERNS + FIXED_GLOWS.length;
    h.setAttribute('instA', dyn(total));
    h.setAttribute('instB', dyn(total));
    h.instanceCount = total;
    this.halos = h;
    FIXED_GLOWS.forEach(([p, r, c, kind], i) => {
      h.attributes.instA.setXYZW(MAX_LANTERNS + i, ...p, r);
      h.attributes.instB.setXYZW(MAX_LANTERNS + i, ...c, kind);
    });
  }

  /** 按给定位置重新摆灯笼；points 的顺序就是点亮的顺序 */
  place(points: V3[]): void {
    const { instA: a, instB: b } = this.geometry.attributes;
    const { instA: ha, instB: hb } = this.halos.attributes;
    const n = Math.min(points.length, MAX_LANTERNS);
    const acc = new Float32Array(MAP * MAP * 4);
    for (let i = 0; i < MAX_LANTERNS; i++) {
      if (i >= n) {
        a.setXYZW(i, 0, -50, 0, 0);
        b.setXYZW(i, 1, 0, 0, 0);
        ha.setXYZW(i, 0, -50, 0, 0);
        hb.setXYZW(i, 0, 0, 0, 0);
        continue;
      }
      const [x, y, z] = points[i];
      const k = 0.9 + 0.25 * hash2(i, 3, 7);
      a.setXYZW(i, x, y - 0.04, z, hash2(i, 5, 7) * 6.28);
      b.setXYZW(i, i / n, k, 0, 0);
      ha.setXYZW(i, x, y + WICK * k, z, 1.15);
      hb.setXYZW(i, 1.0, 0.52, 0.2, 0);
      this.splat(acc, points[i]);
    }
    for (const t of [a, b, ha, hb]) t.needsUpdate = true;
    for (let i = 0; i < MAP * MAP; i++) {
      const w = acc[i * 4 + 3];
      const y = w > 1e-5 ? acc[i * 4] / w : 0;
      const e = acc[i * 4 + 1];
      this.light[i * 4] = DataUtils.toHalfFloat(e);
      this.light[i * 4 + 1] = DataUtils.toHalfFloat(e * 0.5);
      this.light[i * 4 + 2] = DataUtils.toHalfFloat(e * 0.17);
      this.light[i * 4 + 3] = DataUtils.toHalfFloat(y);
    }
    this.map.needsUpdate = true;
  }

  private splat(acc: Float32Array, [x, y, z]: V3): void {
    const R = 7;
    const toCell = (v: number) => ((v / SPAN + 0.5) * MAP) | 0;
    for (let j = Math.max(0, toCell(z - R)); j <= Math.min(MAP - 1, toCell(z + R)); j++) {
      for (let i = Math.max(0, toCell(x - R)); i <= Math.min(MAP - 1, toCell(x + R)); i++) {
        const dx = ((i + 0.5) / MAP - 0.5) * SPAN - x;
        const dz = ((j + 0.5) / MAP - 0.5) * SPAN - z;
        const d2 = dx * dx + dz * dz;
        const fall = Math.max(0, 1 - d2 / (R * R));
        const e = (2.6 * fall * fall) / (d2 + 0.42);
        if (e <= 0) continue;
        const k = (j * MAP + i) * 4;
        acc[k] += y * e;
        acc[k + 1] += e;
        acc[k + 3] += e;
      }
    }
  }
}
