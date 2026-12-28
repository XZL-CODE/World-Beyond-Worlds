/** 一个时刻的光与天气。所有颜色都是线性值，两个时刻之间逐项插值。 */
import type { V3 } from '../world/scale.ts';

export interface Look {
  /** 主光（太阳或月亮）的方位角与仰角，角度制；方位从 +z 转向 +x */
  sun: [number, number];
  sunCol: V3;
  /** 1 = 主光是月亮 */
  moon: number;
  zenith: V3;
  mid: V3;
  horizon: V3;
  /** 太阳一侧地平线的辉光 */
  glow: V3;
  /** 均匀雾, 贴水薄雾, 薄雾高度, 巨物的空气透视 */
  haze: [number, number, number, number];
  /** 覆盖率, 云底, 云顶 */
  cloud: V3;
  cloudSun: V3;
  cloudAmb: V3;
  cirrus: number;
  ambUp: V3;
  ambSide: V3;
  ambDown: V3;
  stars: number;
  /** 细浪, 白沫, 粗糙基底, 涌浪 */
  sea: [number, number, number, number];
  seaDeep: V3;
  /** 每米吸收 */
  seaClear: V3;
  wind: number;
  exposure: number;
  /** 窗灯 */
  lamps: number;
  /** 空气里能看见光柱的程度 */
  air: number;
  wet: number;
  /** 积雪，与正在下的雪 */
  snow: number;
  fall: number;
  /** 暗部与亮部的染色 */
  shade: V3;
  tint: V3;
  saturation: number;
  bloom: number;
}

type Mix<T> = (a: T, b: T, t: number) => T;

const num: Mix<number> = (a, b, t) => a + (b - a) * t;

export function mixLook(a: Look, b: Look, t: number): Look {
  const out: Record<string, unknown> = {};
  for (const k of Object.keys(a) as (keyof Look)[]) {
    const x = a[k];
    const y = b[k];
    if (typeof x === 'number') {
      out[k] = num(x, y as number, t);
    } else if (k === 'sun') {
      // 方位角走最短的一侧
      let d = (y as number[])[0] - x[0];
      d -= Math.round(d / 360) * 360;
      out[k] = [x[0] + d * t, num(x[1], (y as number[])[1], t)];
    } else {
      out[k] = x.map((v, i) => num(v, (y as number[])[i], t));
    }
  }
  return out as unknown as Look;
}

export function sunDir([az, el]: [number, number]): V3 {
  const a = (az * Math.PI) / 180;
  const e = (el * Math.PI) / 180;
  return [Math.sin(a) * Math.cos(e), Math.sin(e), Math.cos(a) * Math.cos(e)];
}
