/**
 * 天文台：和灯塔相对的另一座圆塔。灯塔把光送出去，它把目光收进来。
 * 圆顶（bucket: dome）和镜筒（bucket: scope）单独成桶，运行时跟着访客的目光转动。
 */
import { arc, box, extrude, lathe, patch, rod, roundRect, sphere, tube, type Part, type V2 } from '../kit.ts';
import { tint, type AddOpts, type Sink } from '../mesh.ts';
import { C } from '../palette.ts';
import { Rng } from '../rng.ts';
import type { V3 } from '../scale.ts';
import type { IslandSinks } from './sinks.ts';
import { PLACES } from './terrain.ts';

const { observatory: O } = PLACES;

/** 圆顶转轴（圆心在墙顶）与镜筒的俯仰轴 */
export const DOME_AT: V3 = [O.x, O.y + 2.87, O.z];
export const SCOPE_AT: V3 = [O.x, O.y + 3.2, O.z];

const R = 2.45;
const WALL = 2.6;
const RD = 2.52;
/** 天窗半宽 */
const SLIT = 0.56;

/** 门的朝向；四扇圆窗按角度排在门的两侧 */
const FACING = -0.62;
const WINDOWS = [1.35, -1.35, 2.6, -2.6].map((a) => FACING + a);
export const LIT_WINDOWS: V3[] = WINDOWS.map((a) => [
  O.x + Math.sin(a) * (R + 0.12),
  O.y + 0.25 + 1.62,
  O.z + Math.cos(a) * (R + 0.12),
]);

export function buildObservatory(s: IslandSinks, dome: Sink, scope: Sink): void {
  const at: V3 = [O.x, O.y + 0.25, O.z];
  const put = (p: Part) => p.at(at);
  const rng = new Rng(3301);
  const white: AddOpts = { color: C.white, rough: 0.9, aux: [0.55, 0, 0], density: 26 };
  const trim: AddOpts = { color: C.trim, rough: 0.5, density: 30 };

  // 毛石台基与墙身
  s.solid.add(
    put(
      lathe(
        [
          [3.5, -1.8],
          [3.42, -0.1],
          [3.3, 0.0],
          [R, 0.04],
        ],
        { seg: 64, crease: 0.5 },
      ),
    ),
    { color: C.stone, rough: 0.95, aux: [1, 0, -0.7], density: 24 },
  );
  s.solid.add(
    put(
      lathe(
        [
          [R + 0.07, 0.02],
          [R + 0.05, 0.34],
          [R, 0.38],
          [R, WALL - 0.2],
        ],
        { seg: 72, crease: 0.5 },
      ),
    ),
    white,
  );
  s.solid.add(
    put(
      lathe(
        [
          [R, WALL - 0.2],
          [R + 0.12, WALL - 0.14],
          [R + 0.14, WALL - 0.02],
          [R + 0.1, WALL + 0.02],
          [R - 0.28, WALL + 0.02],
          [R - 0.28, WALL - 1.2],
        ],
        { seg: 72, crease: 0.5 },
      ),
    ),
    { ...white, aux: [0, 0, 0] },
  );
  // 里面是暗的，只露出一根镜墩
  s.solid.add(
    put(
      lathe(
        [
          [R - 0.3, 1.2],
          [0.42, 1.2],
          [0.36, 2.2],
          [0.3, 2.28],
          [0, 2.28],
        ],
        { seg: 32, crease: 0.4 },
      ),
    ),
    {
      color: tint(C.iron, 0.7),
      rough: 0.9,
      density: 14,
    },
  );

  const wall = (y: number, a: number, p: Part) =>
    put(
      p
        .move(0, 0, R - 0.02)
        .rotY(a)
        .move(0, y, 0),
    );
  const arch = (w: number, h: number): V2[] => [[-w / 2, 0], [w / 2, 0], ...arc(0, h - w / 2, w / 2, 0, Math.PI, 12)];
  s.solid.add(wall(0.06, FACING, extrude(arch(1.18, 2.1), 0.15, { bevel: 0.02 }).move(0, 0, -0.04)), trim);
  for (let i = 0; i < 5; i++) {
    const w = 0.184;
    const x = (i - 2) * w;
    const h = 1.42 + 0.48 * Math.sqrt(Math.max(0, 1 - (x / 0.48) * (x / 0.48)));
    s.wood.add(
      wall(
        0.08,
        FACING,
        box(w - 0.008, h, 0.05, { r: 0.006, grain: 1 })
          .shiftUv(i, i * 0.4)
          .move(x, h / 2, 0.11),
      ),
      {
        color: tint(C.verdigris, rng.range(0.85, 1.1)),
        rough: 0.9,
        density: 40,
      },
    );
  }
  s.metal.add(wall(1.05, FACING, sphere(0.045, 14, 8).move(0.34, 0, 0.19)), {
    color: C.brass,
    rough: 0.35,
    density: 40,
  });
  for (const a of WINDOWS) {
    const ring: V3[] = [];
    for (let i = 0; i < 28; i++)
      ring.push([Math.cos((i / 28) * 6.2832) * 0.3, Math.sin((i / 28) * 6.2832) * 0.3, 0.035]);
    s.solid.add(wall(1.62, a, tube(ring, 0.045, { seg: 8, closed: true })), trim);
    s.glow.add(
      wall(
        1.62,
        a,
        lathe(
          [
            [0.29, 0],
            [0, 0],
          ],
          { seg: 28 },
        )
          .rotX(Math.PI / 2)
          .move(0, 0, 0.035),
      ),
      {
        color: [1, 0.76, 0.46],
        aux: [0, 0, 0],
      },
    );
  }
  // 石阶
  for (let i = 0; i < 4; i++) {
    const z = 3.55 + i * 0.46;
    const p = box(1.5 + i * 0.12, 0.2, 0.52, { r: 0.03, seg: 2, div: [4, 1, 2] });
    p.map((q) => [q[0], q[1] + 0.012 * Math.sin(q[0] * 9 + i * 3) * Math.cos(q[2] * 7), q[2]]);
    s.solid.add(put(p.move(rng.range(-0.05, 0.05), -0.14 - i * 0.16, z).rotY(FACING)), {
      color: tint(C.stone, rng.range(0.85, 1.08)),
      rough: 0.95,
      aux: [0, 0, -0.9],
      density: 30,
    });
  }

  // 台基上的长椅，朝着海。坐得下两个人
  const bench = (p: Part) => p.rotY(0.75).at(at);
  const slats: [number, number, number][] = [
    [0.44, 2.82, 0],
    [0.44, 2.95, 0],
    [0.44, 3.08, 0],
    [0.7, 2.71, 1.35],
    [0.86, 2.68, 1.35],
  ];
  for (const [y, z, tilt] of slats) {
    s.wood.add(bench(box(1.5, 0.03, 0.11, { r: 0.006, grain: 0 }).rotX(-tilt).move(0, y, z)), {
      color: tint(C.driftwood, rng.range(0.9, 1.15)),
      rough: 1,
      density: 40,
    });
  }
  for (const x of [-0.62, 0.62]) {
    s.wood.add(bench(box(0.07, 0.42, 0.34, { r: 0.008 }).move(x, 0.22, 2.94)), { color: C.piling, density: 30 });
    s.wood.add(bench(box(0.06, 0.56, 0.05, { r: 0.006 }).rotX(-0.2).move(x, 0.68, 2.72)), {
      color: C.piling,
      density: 30,
    });
  }

  buildDome(dome, trim);
  buildScope(scope);
}

/** 以圆顶转轴为原点，天窗朝 -z */
function buildDome(s: Sink, trim: AddOpts): void {
  const skin: AddOpts = { color: C.verdigris, rough: 0.62, density: 26 };
  // 球面分成左右两片，让开天窗。u 绕 y 轴，v 从下到上
  const half = (side: number, r: number, inner: boolean) => {
    const p = patch(
      34,
      22,
      (u, v) => {
        const e = v * Math.PI * 0.5;
        const ring = Math.cos(e) * r;
        // 天窗是等宽的一道，越往上占的角度越大
        const gap = Math.asin(Math.min(1, SLIT / Math.max(ring, SLIT + 1e-4)));
        const from = gap;
        const to = Math.PI - 0.0;
        const a = from + (to - from) * u;
        return [side * Math.sin(a) * ring, Math.sin(e) * r, -Math.cos(a) * ring];
      },
      { size: [r * 3, r * 1.5] },
    );
    if (side > 0 !== inner) p.invert();
    return p;
  };
  for (const side of [-1, 1]) {
    s.add(half(side, RD, false), skin);
    s.add(half(side, RD - 0.07, true), { ...skin, color: tint(C.cedar, 0.55), rough: 1 });
  }
  // 立筋：把圆顶分成瓜瓣
  for (let i = 1; i < 16; i++) {
    const a = 0.36 + (i / 16) * (Math.PI * 2 - 0.72);
    const path: V3[] = [];
    for (let k = 0; k <= 14; k++) {
      const e = (k / 14) * Math.PI * 0.5 * 0.985;
      const ring = Math.cos(e) * (RD + 0.012);
      const x = Math.sin(a) * ring;
      const z = -Math.cos(a) * ring;
      if (z < 0 && Math.abs(x) < SLIT + 0.03) break;
      path.push([x, Math.sin(e) * (RD + 0.012), z]);
    }
    if (path.length > 2) s.add(tube(path, 0.02, { seg: 6 }), { ...skin, color: tint(C.verdigris, 0.86) });
  }
  // 底圈与天窗边框、推开的两扇罩板
  s.add(
    lathe(
      [
        [RD - 0.05, -0.1],
        [RD + 0.06, -0.08],
        [RD + 0.07, 0.04],
        [RD - 0.01, 0.07],
      ],
      { seg: 72, crease: 0.5 },
    ),
    trim,
  );
  for (const side of [-1, 1]) {
    const frame: V3[] = [];
    for (let k = 0; k <= 26; k++) {
      const a = (k / 26) * (Math.PI * 0.5 + 0.2);
      const r = Math.sqrt(Math.max(0, (RD + 0.02) * (RD + 0.02) - SLIT * SLIT));
      frame.push([side * SLIT, Math.sin(a) * r, -Math.cos(a) * r]);
    }
    s.add(tube(frame, 0.045, { seg: 6 }), trim);
    const shutter = patch(
      5,
      22,
      (u, v) => {
        const a = v * (Math.PI * 0.5 + 0.12);
        const x = SLIT + 0.08 + u * (SLIT + 0.06);
        const r = Math.sqrt((RD + 0.09) * (RD + 0.09) - x * x);
        return [side * x, Math.sin(a) * r, -Math.cos(a) * r];
      },
      { size: [0.62, 4.2], double: true },
    );
    s.add(shutter, { ...skin, color: tint(C.verdigris, 1.18) });
  }
}

/** 以俯仰轴为原点，镜筒指向 -z */
function buildScope(s: Sink): void {
  const brass: AddOpts = { color: C.brass, rough: 0.36, density: 30, aux: [0, 1, 0] };
  const tubeColor: AddOpts = { color: C.white, rough: 0.4, density: 30 };
  const lay = (p: Part) => p.rotX(-Math.PI / 2);
  s.add(
    lay(
      lathe(
        [
          [0.2, -1.05],
          [0.21, -1.0],
          [0.21, 1.75],
          [0.23, 1.78],
          [0.26, 2.05],
          [0.26, 2.42],
        ],
        { seg: 40, crease: 0.5 },
      ),
    ),
    tubeColor,
  );
  s.add(
    lay(
      lathe(
        [
          [0.26, 2.42],
          [0.275, 2.42],
          [0.275, 2.5],
          [0.24, 2.5],
          [0.235, 2.1],
          [0, 2.1],
        ],
        { seg: 40, crease: 0.5 },
      ),
    ),
    brass,
  );
  s.add(
    lay(
      lathe(
        [
          [0, -1.52],
          [0.05, -1.52],
          [0.055, -1.4],
          [0.075, -1.38],
          [0.08, -1.18],
          [0.2, -1.05],
        ],
        { seg: 32, crease: 0.5 },
      ),
    ),
    brass,
  );
  for (const y of [-0.35, 0.35, 1.2]) {
    s.add(
      lay(
        lathe(
          [
            [0.21, y - 0.05],
            [0.235, y - 0.04],
            [0.235, y + 0.04],
            [0.21, y + 0.05],
          ],
          { seg: 40, crease: 0.5 },
        ),
      ),
      brass,
    );
  }
  // 寻星镜与配重
  s.add(
    lay(
      lathe(
        [
          [0, -0.9],
          [0.035, -0.9],
          [0.035, 0.1],
          [0.05, 0.14],
          [0.05, 0.26],
          [0, 0.26],
        ],
        { seg: 20, crease: 0.5 },
      ),
    ).move(0.2, 0.2, 0),
    brass,
  );
  s.add(rod([-0.95, 0, 0], [0.3, 0, 0], 0.05, 14), { color: C.steel, rough: 0.35, density: 30, aux: [0, 1, 0] });
  s.add(
    lathe(
      [
        [0, -0.13],
        [0.17, -0.13],
        [0.18, -0.11],
        [0.18, 0.11],
        [0.17, 0.13],
        [0, 0.13],
      ],
      { seg: 28, crease: 0.5 },
    )
      .rotZ(Math.PI / 2)
      .move(-0.8, 0, 0),
    {
      color: C.iron,
      rough: 0.5,
      density: 30,
    },
  );
  s.add(
    extrude(roundRect(0.3, 0.8, 0.06, 4), 0.2, { bevel: 0.02 })
      .rotY(Math.PI / 2)
      .move(0.2, -0.3, 0),
    { color: C.trim, rough: 0.5, density: 30 },
  );
}
