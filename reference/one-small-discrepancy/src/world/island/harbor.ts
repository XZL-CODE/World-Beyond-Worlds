/** 码头、系在旁边的小船，和远处的帆船。船单独成桶，运行时随浪摇晃。 */
import { box, curve, extrude, lathe, patch, rod, tube, type Part } from '../kit.ts';
import { tint, type AddOpts, type Sink } from '../mesh.ts';
import { C } from '../palette.ts';
import { Rng } from '../rng.ts';
import type { V3 } from '../scale.ts';
import type { IslandSinks } from './sinks.ts';
import { PLACES } from './terrain.ts';

export const JETTY = { x: PLACES.jetty.x, z: PLACES.jetty.z, len: 8.4, yaw: 0.24, y: 1.02 } as const;

export const jettyPoint = (along: number, side: number): [number, number] => {
  const c = Math.cos(JETTY.yaw);
  const s = Math.sin(JETTY.yaw);
  return [JETTY.x + s * along + c * side, JETTY.z + c * along - s * side];
};

export function buildJetty(s: IslandSinks): void {
  const rng = new Rng(1201);
  const put = (p: Part) => p.rotY(JETTY.yaw).move(JETTY.x, 0, JETTY.z);
  const W = 1.55;
  const n = Math.floor(JETTY.len / 0.165);
  for (let i = 0; i < n; i++) {
    const b = box(W + rng.range(-0.05, 0.05), 0.045, 0.15, { r: 0.006, grain: 0 }).shiftUv(
      rng.range(0, 9),
      rng.range(0, 9),
    );
    b.rotY(rng.range(-0.012, 0.012)).move(rng.range(-0.02, 0.02), JETTY.y + rng.range(-0.004, 0.004), -0.6 + i * 0.165);
    s.wood.add(put(b), { color: tint(C.driftwood, rng.range(0.78, 1.12)), rough: 1.15, density: 34 });
  }
  const dark: AddOpts = { color: C.piling, rough: 1.1, density: 22 };
  for (const x of [-0.55, 0.55]) {
    s.wood.add(
      put(box(0.12, 0.17, JETTY.len, { r: 0.008, div: [1, 1, 6] }).move(x, JETTY.y - 0.11, JETTY.len / 2 - 0.7)),
      dark,
    );
  }
  for (let k = 0; k < 4; k++) {
    const z = 1.0 + k * 2.15;
    for (const x of [-0.7, 0.7]) {
      const top = k === 3 ? JETTY.y + 0.72 : JETTY.y + 0.1;
      s.wood.add(
        put(
          lathe(
            [
              [0.115, -4.4],
              [0.11, 0],
              [0.105, top - 0.02],
              [0.09, top],
              [0, top + 0.015],
            ],
            { seg: 14, crease: 0.8 },
          ).move(x, 0, z),
        ),
        dark,
      );
    }
    s.wood.add(put(box(1.6, 0.13, 0.09, { r: 0.006 }).move(0, JETTY.y - 0.25, z)), dark);
    s.wood.add(put(rod([-0.7, -0.5, z], [0.7, JETTY.y - 0.35, z], 0.035, 8)), dark);
  }
  // 缆绳圈与蟹笼
  for (let k = 0; k < 4; k++) {
    const ring: V3[] = [];
    for (let i = 0; i < 26; i++) {
      const a = (i / 26) * Math.PI * 2;
      ring.push([
        -0.42 + Math.cos(a) * (0.2 - k * 0.012),
        JETTY.y + 0.045 + k * 0.034,
        5.6 + Math.sin(a) * (0.2 - k * 0.012),
      ]);
    }
    s.solid.add(put(tube(ring, 0.018, { seg: 7, closed: true })), {
      color: C.cord,
      rough: 0.95,
      aux: [0.5, 0, 0],
      density: 26,
    });
  }
  const trap: V3 = [0.36, JETTY.y + 0.02, 2.2];
  for (const [y, h] of [
    [0.02, 0],
    [0.42, 0],
  ] as const) {
    for (const z of [-0.3, 0.3])
      s.wood.add(put(rod([-0.28, y + h, z], [0.28, y + h, z], 0.014, 6).at(trap)), { color: C.driftwood, density: 20 });
    for (const x of [-0.28, 0.28])
      s.wood.add(put(rod([x, y, -0.3], [x, y, 0.3], 0.014, 6).at(trap)), { color: C.driftwood, density: 20 });
  }
  for (const x of [-0.28, 0.28]) {
    for (const z of [-0.3, 0.3])
      s.wood.add(put(rod([x, 0.02, z], [x, 0.42, z], 0.014, 6).at(trap)), { color: C.driftwood, density: 20 });
  }
  for (let i = -4; i <= 4; i++) {
    for (const z of [-0.3, 0.3]) {
      s.solid.add(put(rod([i * 0.062, 0.02, z], [i * 0.062, 0.42, z], 0.004, 4).at(trap)), {
        color: C.trim,
        density: 14,
      });
    }
    for (const x of [-0.28, 0.28]) {
      s.solid.add(put(rod([x, 0.02, i * 0.066], [x, 0.42, i * 0.066], 0.004, 4).at(trap)), {
        color: C.trim,
        density: 14,
      });
    }
  }
}

/** 搭接板小船，原点在水线中心，船头朝 +z */
export function buildBoat(wood: Sink): void {
  const L = 3.7;
  const half = (t: number) => {
    // t: 船尾 0 → 船头 1
    const k = Math.pow(Math.sin(Math.PI * Math.min(1, 0.36 + t * 0.64)), 0.72);
    return 0.72 * k;
  };
  const sheer = (t: number) => 0.4 + 0.24 * Math.pow(Math.abs(t - 0.42) * 1.72, 2.2);
  const keel = (t: number) => -0.2 + 0.16 * Math.pow(Math.max(0, t - 0.74) / 0.26, 2) * 1.6;
  const skin = (side: number, off: number) =>
    patch(
      30,
      20,
      (u, v) => {
        const t = u;
        const w = Math.max(half(t) - off, 0.004);
        // 分成 5 道搭接板，每道略微外张
        const s5 = v * 5;
        const step = Math.min(4, Math.floor(s5));
        const f = s5 - step;
        const lap = 0.013 * (1 - f) * (v > 0.02 ? 1 : 0);
        const a = v * Math.PI * 0.5;
        const x = Math.pow(Math.sin(a), 0.62) * w + lap * (off > 0 ? 0 : 1);
        const y = keel(t) + off + (sheer(t) - keel(t) - off) * (1 - Math.pow(Math.cos(a), 0.85));
        const rake = 0.24 * Math.pow(t, 6) * (y + 0.2);
        return [side * x, y, (t - 0.46) * L + rake];
      },
      { size: [L, 0.95] },
    );
  const hull: AddOpts = { color: C.hull, rough: 0.62, density: 40 };
  const inside: AddOpts = { color: C.oak, rough: 0.85, density: 40 };
  for (const side of [-1, 1]) {
    const outer = skin(side, 0);
    const inner = skin(side, 0.022);
    if (side > 0) outer.invert();
    else inner.invert();
    wood.add(outer, { ...hull, color: (p) => (p[1] < 0.02 ? C.hullBlue : C.hull) });
    wood.add(inner, inside);
    const rail: V3[] = [];
    for (let i = 0; i <= 30; i++) {
      const t = i / 30;
      const y = sheer(t);
      rail.push([side * (half(t) + 0.002), y + 0.008, (t - 0.46) * L + 0.24 * Math.pow(t, 6) * (y + 0.2)]);
    }
    wood.add(tube(rail, 0.021, { seg: 8, oval: [0.8, 1.2], up: [0, 1, 0] }), {
      color: C.hullBlue,
      rough: 0.6,
      density: 40,
    });
  }
  // 尾板、坐板、肋骨
  const w0 = half(0);
  wood.add(
    extrude(
      [
        [0, -0.2],
        [w0 * 0.62, -0.03],
        [w0, sheer(0)],
        [-w0, sheer(0)],
        [-w0 * 0.62, -0.03],
      ],
      0.035,
      { bevel: 0.005 },
    ).move(0, 0, -0.46 * L - 0.012),
    hull,
  );
  for (const [z, w] of [
    [-1.15, 1.2],
    [-0.1, 1.4],
    [0.95, 1.12],
  ]) {
    wood.add(box(w, 0.03, 0.24, { r: 0.005, grain: 0 }).move(0, 0.24, z), inside);
  }
  for (let i = 0; i < 6; i++)
    wood.add(box(0.75 - i * 0.04, 0.014, 0.1, { r: 0.003, grain: 0 }).move(0, -0.11, -1.2 + i * 0.42), {
      ...inside,
      color: tint(C.oak, 0.8),
    });
  for (const side of [-1, 1]) {
    const oar = curve(
      [
        [side * 0.3, 0.28, -1.35],
        [side * 0.34, 0.31, 0.3],
        [side * 0.36, 0.33, 0.9],
      ],
      5,
    );
    wood.add(tube(oar, 0.019, { seg: 8 }), { color: C.beech, rough: 0.8, density: 40 });
    wood.add(
      box(0.13, 0.014, 0.5, { r: 0.005, grain: 2 })
        .rotZ(0.1)
        .move(side * 0.36, 0.335, 1.12),
      { color: C.beech, rough: 0.8, density: 40 },
    );
  }
}

/** 帆船：同样的船壳放大，竖一根桅杆，挂一面横条帆 */
export function buildSailboat(s: Sink): void {
  buildBoat(s);
  s.add(rod([0, -0.1, 0.25], [0, 4.6, 0.12], 0.045, 10), { color: C.oak, rough: 0.8, density: 20 });
  const panels = 9;
  for (let i = 0; i < panels; i++) {
    const v0 = i / panels;
    const sail = patch(
      14,
      3,
      (u, v) => {
        const h = v0 + v / panels;
        const w = 2.7 - 0.5 * h;
        const belly =
          0.62 * Math.sin(u * Math.PI) * (0.55 + 0.45 * Math.sin(h * Math.PI)) + 0.05 * Math.sin(v * Math.PI);
        return [(u - 0.5) * w, 0.75 + h * 3.7, 0.3 + belly];
      },
      { size: [2.7, 0.41], double: true },
    );
    s.add(sail, { color: tint(C.canvas, i % 3 === 1 ? 0.88 : 1.05), rough: 1, aux: [0.7, 0.6, 0], density: 12 });
  }
  for (const [y, w] of [
    [0.75, 2.75],
    [4.45, 2.25],
  ]) {
    s.add(rod([-w / 2, y, 0.3], [w / 2, y, 0.3], 0.03, 8), { color: C.oak, rough: 0.8, density: 20 });
  }
}
