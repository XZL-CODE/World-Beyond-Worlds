/** 灯塔。建得很好，得过奖，只是一直没人点亮它。 */
import { box, extrude, lathe, rod, sphere, tube, type Part, type V2 } from '../kit.ts';
import { tint, type AddOpts } from '../mesh.ts';
import { C } from '../palette.ts';
import type { V3 } from '../scale.ts';
import type { IslandSinks } from './sinks.ts';
import { PLACES } from './terrain.ts';

const { lighthouse: L } = PLACES;
export const LIGHT_AT: V3 = [L.x, L.y + 14.55, L.z];

export function buildLighthouse(s: IslandSinks): void {
  const at: V3 = [L.x, L.y, L.z];
  const put = (p: Part) => p.at(at);
  const white: AddOpts = { color: C.white, rough: 0.85, aux: [0.8, 0, 0], density: 22 };
  const trim: AddOpts = { color: C.trim, rough: 0.5, density: 30 };

  s.solid.add(
    put(
      lathe(
        [
          [2.75, -1.6],
          [2.7, 0.32],
          [2.6, 0.42],
          [2.28, 0.46],
        ],
        { seg: 56, crease: 0.5 },
      ),
    ),
    { color: C.stone, rough: 0.95, aux: [1, 0, -0.6], density: 20 },
  );
  const tower: V2[] = [];
  const radius = (y: number) => 1.36 + 0.86 * Math.pow(1 - y / 12.4, 1.55);
  for (let i = 0; i <= 26; i++) {
    const y = 0.44 + (i / 26) * 11.86;
    tower.push([radius(y), y]);
  }
  s.solid.add(put(lathe(tower, { seg: 72, crease: 1 })), white);
  // 挑台
  s.solid.add(
    put(
      lathe(
        [
          [1.36, 12.2],
          [1.44, 12.34],
          [1.62, 12.5],
          [1.78, 12.8],
          [1.98, 12.92],
          [2.12, 12.95],
          [2.16, 13.0],
          [2.16, 13.1],
          [2.1, 13.14],
          [0, 13.14],
        ],
        { seg: 64, crease: 0.5 },
      ),
    ),
    { ...white, aux: [0, 0, 0] },
  );
  for (let i = 0; i < 16; i++) {
    const a = (i / 16) * Math.PI * 2;
    const bracket: V2[] = [
      [0, 0],
      [0.14, 0.02],
      [0.42, 0.42],
      [0.56, 0.5],
      [0.56, 0.6],
      [0, 0.6],
    ];
    s.solid.add(put(extrude(bracket, 0.11, { bevel: 0.012 }).move(1.4, 12.32, -0.055).rotY(a)), {
      ...white,
      aux: [0, 0, 0],
      density: 30,
    });
  }
  // 栏杆
  const circle = (r: number, y: number, n = 72): V3[] => {
    const out: V3[] = [];
    for (let i = 0; i < n; i++) out.push([Math.cos((i / n) * Math.PI * 2) * r, y, Math.sin((i / n) * Math.PI * 2) * r]);
    return out;
  };
  for (const [y, r] of [
    [13.46, 0.018],
    [13.78, 0.018],
    [14.12, 0.028],
  ]) {
    s.solid.add(put(tube(circle(2.06, y), r, { seg: 8, closed: true })), trim);
  }
  for (let i = 0; i < 24; i++) {
    const a = (i / 24) * Math.PI * 2;
    const [x, z] = [Math.cos(a) * 2.06, Math.sin(a) * 2.06];
    s.solid.add(put(rod([x, 13.1, z], [x, 14.13, z], 0.022, 8)), trim);
  }

  // 灯室
  s.solid.add(
    put(
      lathe(
        [
          [1.16, 13.14],
          [1.16, 13.8],
          [1.22, 13.82],
          [1.22, 13.9],
          [1.12, 13.9],
        ],
        { seg: 48, crease: 0.5 },
      ),
    ),
    {
      ...white,
      aux: [0, 0, 0],
    },
  );
  const panes = 12;
  for (let i = 0; i < panes; i++) {
    const a = (i / panes) * Math.PI * 2;
    const b = ((i + 1) / panes) * Math.PI * 2;
    const p = (ang: number, y: number): V3 => [Math.cos(ang) * 1.13, y, Math.sin(ang) * 1.13];
    s.solid.add(put(rod(p(a, 13.88), p(a, 15.6), 0.024, 8)), trim);
    s.solid.add(put(rod(p(a, 13.9), p(b, 14.74), 0.013, 6)), trim);
    s.solid.add(put(rod(p(b, 13.9), p(a, 14.74), 0.013, 6)), trim);
    s.solid.add(put(rod(p(a, 14.74), p(b, 15.58), 0.013, 6)), trim);
    s.solid.add(put(rod(p(b, 14.74), p(a, 15.58), 0.013, 6)), trim);
  }
  s.solid.add(put(tube(circle(1.13, 14.74, 48), 0.016, { seg: 6, closed: true })), trim);
  s.solid.add(
    put(
      lathe(
        [
          [1.1, 15.56],
          [1.42, 15.56],
          [1.46, 15.62],
          [1.44, 15.7],
          [1.26, 15.8],
          [1.12, 16.05],
          [0.86, 16.46],
          [0.5, 16.78],
          [0.24, 16.9],
          [0.19, 17.02],
          [0.19, 17.2],
          [0.27, 17.24],
          [0.27, 17.3],
          [0.1, 17.4],
          [0, 17.42],
        ],
        { seg: 56, crease: 0.55 },
      ),
    ),
    { color: tint(C.verdigris, 0.55), rough: 0.4, density: 30 },
  );
  s.metal.add(put(sphere(0.13, 20, 12).move(0, 17.5, 0)), { color: C.brass, rough: 0.35, density: 40 });
  s.metal.add(put(rod([0, 17.5, 0], [0, 18.7, 0], 0.018, 8)), { color: C.brass, rough: 0.35, density: 30 });
  // 风向标
  const vane: V2[] = [
    [-0.5, 0],
    [-0.36, -0.1],
    [-0.36, -0.03],
    [0.26, -0.03],
    [0.4, -0.13],
    [0.52, -0.13],
    [0.44, 0],
    [0.52, 0.13],
    [0.4, 0.13],
    [0.26, 0.03],
    [-0.36, 0.03],
    [-0.36, 0.1],
  ];
  s.metal.add(put(extrude(vane, 0.02).move(0, 18.25, -0.01).rotY(0.5)), { color: C.brass, rough: 0.35, density: 30 });

  // 透镜：阶梯棱镜叠成的桶
  const lens: V2[] = [
    [0, 13.62],
    [0.3, 13.62],
  ];
  const rings = 9;
  for (let i = 0; i < rings; i++) {
    const y = 13.72 + (i * 1.62) / rings;
    const h = 1.62 / rings;
    const mid = Math.abs((i + 0.5) / rings - 0.5) * 2;
    const r = 0.56 - 0.17 * mid * mid;
    lens.push([r - 0.055, y], [r, y + h * (i < rings / 2 ? 0.82 : 0.18)], [r - 0.05, y + h * 0.98]);
  }
  lens.push([0.28, 15.42], [0, 15.42]);
  s.glow.add(put(lathe(lens, { seg: 40, crease: 0.3 })), { color: [1, 0.95, 0.82], aux: [0, 2, 0] });
  s.metal.add(
    put(
      lathe(
        [
          [0, 13.14],
          [0.34, 13.14],
          [0.34, 13.24],
          [0.14, 13.36],
          [0.14, 13.56],
          [0.34, 13.6],
          [0.34, 13.63],
          [0, 13.63],
        ],
        { seg: 32, crease: 0.5 },
      ),
    ),
    {
      color: C.brass,
      rough: 0.35,
      density: 30,
    },
  );

  // 门和逐层旋上去的小窗
  const facing = 0.62;
  const onWall = (y: number, a: number, p: Part) =>
    put(
      p
        .move(0, 0, radius(y) - 0.02)
        .rotY(a)
        .move(0, y, 0),
    );
  const arch = (w: number, h: number): V2[] => {
    const out: V2[] = [
      [-w / 2, 0],
      [w / 2, 0],
      [w / 2, h - w / 2],
    ];
    for (let i = 1; i <= 10; i++) {
      const t = (i / 10) * Math.PI;
      out.push([(Math.cos(t) * w) / 2, h - w / 2 + (Math.sin(t) * w) / 2]);
    }
    return out;
  };
  s.solid.add(onWall(0.5, facing, extrude(arch(1.25, 2.4), 0.16, { bevel: 0.02 }).move(0, -0.05, -0.14)), trim);
  s.wood.add(onWall(0.5, facing, extrude(arch(0.98, 2.2), 0.05, { bevel: 0.01 }).move(0, -0.02, 0.0)), {
    color: C.verdigris,
    rough: 0.8,
    density: 40,
  });
  s.solid.add(onWall(0.5, facing, box(1.7, 0.18, 0.7, { r: 0.02 }).move(0, -0.12, 0.26)), {
    color: C.stone,
    aux: [0, 0, -0.8],
    density: 30,
  });
  for (const [y, a] of [
    [4.0, facing - 0.7],
    [7.0, facing + 0.15],
    [10.0, facing + 1.0],
    [5.6, facing + 2.6],
    [8.8, facing + 3.5],
  ]) {
    s.solid.add(onWall(y, a, extrude(arch(0.62, 1.15), 0.12, { bevel: 0.015 }).move(0, -0.04, -0.08)), trim);
    s.glow.add(onWall(y, a, extrude(arch(0.44, 0.98), 0.02).move(0, 0.04, 0.035)), {
      color: tint([1, 0.75, 0.42], 0.8),
      aux: [0, 4, 0],
    });
  }
}
