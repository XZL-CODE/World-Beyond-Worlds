/** 朱红拱桥。aux.x 是出场次序：从主岛这一头开始，一块一块从水里升起来接上去。 */
import { box, extrude, lathe, tube, type Part } from '../kit.ts';
import { tint, type AddOpts } from '../mesh.ts';
import { C } from '../palette.ts';
import { Rng } from '../rng.ts';
import type { V3 } from '../scale.ts';
import type { IslandSinks } from './sinks.ts';
import { PLACES, terrain } from './terrain.ts';

const A = PLACES.bridgeA;
const B = PLACES.bridgeB;
const LEN = Math.hypot(B.x - A.x, B.z - A.z);
const YAW = Math.atan2(B.x - A.x, B.z - A.z);
const RISE = 2.7;

/** 桥面中心线，t∈[0,1] */
export function bridgePoint(t: number): V3 {
  const y0 = terrain().height(A.x, A.z) + 0.32;
  const y1 = terrain().height(B.x, B.z) + 0.32;
  return [A.x + (B.x - A.x) * t, y0 + (y1 - y0) * t + RISE * 4 * t * (1 - t), A.z + (B.z - A.z) * t];
}

export function buildBridge(s: IslandSinks): void {
  const rng = new Rng(88);
  const right: V3 = [Math.cos(YAW), 0, -Math.sin(YAW)];
  const W = 1.05;
  const at = (t: number, side: number, up: number): V3 => {
    const p = bridgePoint(t);
    return [p[0] + right[0] * side, p[1] + up, p[2] + right[2] * side];
  };
  const birth = (t: number) => 0.02 + 0.68 * t;
  const slope = (t: number) => {
    const e = 0.004;
    const a = bridgePoint(Math.max(0, t - e));
    const b = bridgePoint(Math.min(1, t + e));
    return Math.atan2(b[1] - a[1], Math.hypot(b[0] - a[0], b[2] - a[2]));
  };
  const place = (p: Part, t: number, side: number, up: number) =>
    p
      .rotX(-slope(t))
      .rotY(YAW)
      .at(at(t, side, up));
  const red = (t: number, k = 1): AddOpts => ({
    color: tint(C.vermilion, k * rng.range(0.92, 1.06)),
    rough: 0.48,
    density: 26,
    aux: [birth(t), 0, 0],
  });

  // 两根拱梁与栏杆扶手按段切开，才能逐段出场
  const spans = 14;
  const seg = (side: number, up: number, t0: number, t1: number, r: number, oval: [number, number]) => {
    const path: V3[] = [];
    for (let i = 0; i <= 5; i++) path.push(at(t0 + ((t1 - t0) * i) / 5, side, up));
    return tube(path, r, { seg: 12, oval, up: [0, 1, 0] });
  };
  for (let i = 0; i < spans; i++) {
    const t0 = i / spans;
    const t1 = (i + 1) / spans;
    const tm = (t0 + t1) / 2;
    for (const k of [-1, 1]) {
      s.solid.add(seg(k * (W - 0.12), -0.19, t0, t1, 0.13, [1.25, 0.72]), red(tm, 0.9));
      s.solid.add(seg(k * W, 1.02, t0, t1, 0.052, [0.85, 1.2]), red(tm));
      s.solid.add(seg(k * W, 0.62, t0, t1, 0.03, [1.3, 0.8]), red(tm));
      s.solid.add(seg(k * W, 0.24, t0, t1, 0.034, [1.3, 0.8]), red(tm));
    }
  }
  const planks = Math.floor(LEN / 0.215);
  for (let i = 0; i < planks; i++) {
    const t = (i + 0.5) / planks;
    const b = box(W * 2 - 0.1, 0.055, 0.198, { r: 0.008, grain: 0 }).shiftUv(rng.range(0, 9), rng.range(0, 9));
    s.wood.add(place(b, t, 0, 0), {
      color: tint(C.oak, rng.range(0.62, 0.86)),
      rough: 1,
      density: 26,
      aux: [birth(t), 0, 0],
    });
  }
  for (let i = 0; i <= spans; i++) {
    const t = i / spans;
    const major = i % 2 === 0;
    for (const k of [-1, 1]) {
      const h = major ? 1.24 : 1.0;
      const w = major ? 0.13 : 0.075;
      s.solid.add(
        box(w, h + 0.3, w, { r: 0.008 })
          .move(0, h / 2 - 0.15, 0)
          .rotY(YAW)
          .at(at(t, k * W, 0)),
        red(t),
      );
      if (!major) continue;
      // 拟宝珠
      s.metal.add(
        lathe(
          [
            [0, 0],
            [0.082, 0],
            [0.088, 0.03],
            [0.06, 0.055],
            [0.056, 0.085],
            [0.088, 0.13],
            [0.094, 0.175],
            [0.075, 0.225],
            [0.03, 0.262],
            [0.008, 0.29],
            [0, 0.292],
          ],
          { seg: 20, crease: 0.8 },
        ).at(at(t, k * W, h)),
        { color: C.brass, rough: 0.38, density: 40, aux: [birth(t), 0, 0] },
      );
    }
  }
  // 水中桥墩
  for (const t of [0.29, 0.71]) {
    const top = bridgePoint(t)[1] - 0.3;
    for (const k of [-1, 1]) {
      const foot = at(t, k * (W + 0.14), 0);
      const head = at(t, k * (W - 0.12), 0);
      s.solid.add(
        tube(
          [
            [foot[0], -5, foot[2]],
            [(foot[0] + head[0]) / 2, (top - 5) / 2, (foot[2] + head[2]) / 2],
            [head[0], top, head[2]],
          ],
          0.13,
          { seg: 14 },
        ),
        red(t, 0.86),
      );
    }
    for (const y of [0.9, top - 0.35]) {
      const p = at(t, 0, 0);
      s.solid.add(
        box(W * 2 + 0.5, 0.17, 0.12, { r: 0.012 })
          .rotY(YAW)
          .move(p[0], y, p[2]),
        red(t, 0.86),
      );
    }
  }
  // 两端石礅
  for (const t of [0, 1]) {
    const p = bridgePoint(t);
    const dir = t === 0 ? -1 : 1;
    const c: V3 = [p[0] + Math.sin(YAW) * 0.5 * dir, p[1], p[2] + Math.cos(YAW) * 0.5 * dir];
    s.solid.add(
      extrude(
        [
          [-1.5, -0.8],
          [1.5, -0.8],
          [1.4, 0.8],
          [-1.4, 0.8],
        ],
        2.2,
        { bevel: 0.06 },
      )
        .rotX(-Math.PI / 2)
        .rotY(YAW)
        .move(c[0], c[1] - 2.2, c[2]),
      { color: [0.24, 0.235, 0.21], rough: 0.95, aux: [birth(t) * 0.99, 0, -0.9], density: 20 },
    );
  }
}
