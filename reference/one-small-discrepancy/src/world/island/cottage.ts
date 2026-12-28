/** 小礁上的白屋，和桥一起出现。只有外观，圆窗里透出灯光。aux.x 是出场次序。 */
import { box, extrude, lathe, rod, roundRect, tube, type Part, type V2 } from '../kit.ts';
import { tint, type AddOpts } from '../mesh.ts';
import { C } from '../palette.ts';
import type { V3 } from '../scale.ts';
import type { IslandSinks } from './sinks.ts';
import { PLACES } from './terrain.ts';

/** 白屋的位置与朝向：圆窗对着主岛 */
const COTTAGE_AT: V3 = [PLACES.cottage.x, PLACES.cottage.y - 0.02, PLACES.cottage.z];
const YAW = Math.atan2(-COTTAGE_AT[0], -COTTAGE_AT[2] + 6) - 0.1;

/** 屋子自身坐标 → 世界坐标 */
const cottagePoint = ([x, y, z]: V3): V3 => {
  const c = Math.cos(YAW);
  const s = Math.sin(YAW);
  return [COTTAGE_AT[0] + c * x + s * z, COTTAGE_AT[1] + y, COTTAGE_AT[2] - s * x + c * z];
};
export const CHIMNEY_AT = cottagePoint([-0.7, 4.3, -0.9]);
export const ROUND_WINDOW_AT = cottagePoint([0, 1.42, 2.2]);

export function buildCottage(s: IslandSinks, birth: number): void {
  const at = COTTAGE_AT;
  const yaw = YAW;
  const put = (p: Part) => p.rotY(yaw).at(at);
  const W = 1.75;
  const Dp = 2.15;
  const wallH = 2.05;
  const ridge = 3.35;
  const aux: V3 = [birth, 0, 0];
  const white: AddOpts = { color: C.whitewash, rough: 0.92, density: 24, aux };
  const roof = (x: number) => ridge - (Math.abs(x) * (ridge - wallH)) / W;
  const gable: V2[] = [
    [-W, -0.4],
    [W, -0.4],
    [W, roof(W)],
    [0, ridge],
    [-W, roof(W)],
  ];
  // 朝主岛的一面开一扇大圆窗
  const round: V2[] = [];
  for (let i = 0; i < 40; i++) {
    const a = -(i / 40) * Math.PI * 2;
    round.push([Math.cos(a) * 0.72, 1.42 + Math.sin(a) * 0.72]);
  }
  s.solid.add(put(extrude(gable, 0.2, { holes: [round], bevel: 0.01 }).move(0, 0, Dp - 0.2)), white);
  s.solid.add(put(extrude(gable, 0.2, { bevel: 0.01 }).move(0, 0, -Dp)), white);
  for (const k of [-1, 1]) {
    s.solid.add(put(box(0.2, wallH + 0.45, Dp * 2 - 0.1, { r: 0.01 }).move(k * (W - 0.1), wallH / 2 - 0.18, 0)), white);
  }
  const ang = Math.atan((ridge - wallH) / W);
  const L = Math.hypot(W + 0.25, (W + 0.25) * Math.tan(ang));
  for (const k of [-1, 1]) {
    const slab = box(L, 0.09, Dp * 2 + 0.5, { r: 0.012, div: [3, 1, 5] })
      .move(L / 2, 0.05, 0)
      .rotZ(-ang)
      .move(0, ridge + 0.02, 0)
      .scale(k, 1, 1);
    s.solid.add(put(slab), { color: C.slate, rough: 0.8, density: 22, aux });
  }
  // 圆窗框、窗棂与里面的光
  const ring: V3[] = [];
  for (let i = 0; i < 48; i++)
    ring.push([Math.cos((i / 48) * 6.2832) * 0.73, 1.42 + Math.sin((i / 48) * 6.2832) * 0.73, Dp - 0.02]);
  const red: AddOpts = { color: C.vermilion, rough: 0.5, density: 40, aux };
  s.solid.add(put(tube(ring, 0.045, { seg: 10, closed: true })), red);
  s.solid.add(put(box(1.42, 0.04, 0.05, { r: 0.006 }).move(0, 1.42, Dp - 0.08)), red);
  s.solid.add(put(box(0.04, 1.42, 0.05, { r: 0.006 }).move(0, 1.42, Dp - 0.08)), red);
  const pane = lathe(
    [
      [0.72, 0],
      [0, 0],
    ],
    { seg: 40 },
  )
    .rotX(Math.PI / 2)
    .move(0, 1.42, Dp - 0.13);
  s.glow.add(put(pane), { color: [1, 0.7, 0.38], aux: [birth, 3, 0] });
  // 朱红的门在侧面
  s.solid.add(put(box(0.05, 1.9, 0.86, { r: 0.008 }).move(W + 0.012, 0.95, -0.7)), red);
  s.metal.add(put(rod([W + 0.03, 0.95, -0.38], [W + 0.075, 0.95, -0.38], 0.02, 10)), {
    color: C.brass,
    density: 40,
    aux,
  });
  // 烟囱
  s.solid.add(put(box(0.44, 1.35, 0.44, { r: 0.02 }).move(-0.7, ridge + 0.1, -0.9)), white);
  s.solid.add(put(box(0.54, 0.09, 0.54, { r: 0.015 }).move(-0.7, ridge + 0.78, -0.9)), {
    ...white,
    color: tint(C.stone, 0.8),
  });
  // 屋前两把小凳
  for (const k of [-1, 1]) {
    const seat = extrude(roundRect(0.4, 0.3, 0.05, 4), 0.045, { bevel: 0.008 })
      .rotX(-Math.PI / 2)
      .move(k * 0.55, 0.4, Dp + 0.75);
    s.wood.add(put(seat), { color: C.oak, density: 40, aux });
    for (const [dx, dz] of [
      [-0.14, -0.1],
      [0.14, -0.1],
      [-0.14, 0.1],
      [0.14, 0.1],
    ]) {
      s.wood.add(
        put(rod([k * 0.55 + dx * 1.15, -0.2, Dp + 0.75 + dz * 1.2], [k * 0.55 + dx, 0.41, Dp + 0.75 + dz], 0.018, 8)),
        {
          color: C.oak,
          density: 30,
          aux,
        },
      );
    }
  }
}
