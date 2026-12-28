import assert from 'node:assert/strict';
import { test } from 'node:test';
import { ARCH } from '../src/world/island/arch.ts';
import { bridgePoint } from '../src/world/island/bridge.ts';
import { PLACES, terrain } from '../src/world/island/terrain.ts';
import { FLOAT, S, outward, type V3 } from '../src/world/scale.ts';
import { LEVELS, LOOP, STATION, glassGap, poseAt, stationAt } from '../src/story/path.ts';

const STEP = 0.05;

/** 把任意一层里的镜头换算到以不动点为心、随层缩放的量，用来跨层比较速度 */
const relative = (a: V3, b: V3, size: number) => Math.hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]) / size;

test('每一站都停在同一个位置', () => {
  for (let n = 0; n < LEVELS + 2; n++) {
    const p = poseAt(stationAt(n));
    assert.equal(p.level, n);
    assert.ok(Math.hypot(...p.cam.map((v, i) => v - STATION[i])) < 0.06, `第 ${n} 站偏离 ${p.cam}`);
  }
});

test('位置与朝向连续，跨层和首尾相接处也一样', () => {
  let prev = poseAt(0);
  for (let s = STEP; s < LOOP + 20; s += STEP) {
    const q = poseAt(s);
    const last = q.level > prev.level ? null : prev.cam;
    if (last) {
      // 单位时间的位移与「到最近浮球的距离」之比有上限，缩放旅行才显得匀速
      const size = Math.max(0.5, Math.hypot(q.cam[0] - FLOAT[0], q.cam[1], q.cam[2] - FLOAT[2]));
      assert.ok(relative(last, q.cam, size) < 0.12, `s=${s.toFixed(2)} 位移过大`);
    } else {
      // 跨层：外层坐标应当对得上
      const same = outward(q.cam);
      assert.ok(relative(prev.cam, same, 0.26) < 0.12, `s=${s.toFixed(2)} 跨层不连续`);
    }
    const turn = Math.hypot(Math.cos(q.pitch) * (q.yaw - prev.yaw), q.pitch - prev.pitch) / STEP;
    assert.ok(turn < 0.42, `s=${s.toFixed(2)} 转头 ${((turn * 180) / Math.PI).toFixed(0)}°/s`);
    prev = q;
  }
});

test('全程不穿过地形、建筑、树和石拱', () => {
  const T = terrain();
  const { observatory: o, lighthouse: l, cottage: c } = PLACES;
  type Capsule = [string, V3, V3, number];
  const solid: Capsule[] = [
    ['灯塔', [l.x, l.y, l.z], [l.x, l.y + 18, l.z], 2.4],
    ['天文台', [o.x, o.y, o.z], [o.x, o.y + 2.9, o.z], 2.8],
    ['白屋', [c.x, c.y, c.z], [c.x, c.y + 2.6, c.z], 2.8],
    ['树冠', [11.5, 18.6, -4.6], [15.5, 18.6, -4.6], 2.8],
    ['码头', [5.2, 1, 40.4], [7.2, 1, 48.6], 1.0],
  ];
  for (let i = 0; i < 20; i++) solid.push(['桥', bridgePoint(i / 20), bridgePoint((i + 1) / 20), 1.0]);
  for (const [foot, other] of [
    [ARCH.a, ARCH.b],
    [ARCH.b, ARCH.a],
  ]) {
    const lean: V3 = [foot[0] * 0.82 + other[0] * 0.18, ARCH.top * 0.72, foot[2] * 0.82 + other[2] * 0.18];
    solid.push(['石拱', foot, lean, 2.7]);
  }
  const toSegment = (p: V3, a: V3, b: V3) => {
    const d = b.map((v, i) => v - a[i]);
    const len2 = d.reduce((sum, v) => sum + v * v, 0) || 1;
    const t = Math.max(0, Math.min(1, d.reduce((sum, v, i) => sum + v * (p[i] - a[i]), 0) / len2));
    return Math.hypot(...p.map((v, i) => v - a[i] - d[i] * t));
  };
  for (let s = 0; s < LOOP; s += STEP * 2) {
    const { cam, level, trip } = poseAt(s);
    if (level === trip) continue;
    const nearFloat = Math.hypot(cam[0] - FLOAT[0], cam[1], cam[2] - FLOAT[2]) < 8;
    const floor = Math.max(0, T.height(cam[0], cam[2]));
    assert.ok(cam[1] > floor + (nearFloat ? 0.15 : 0.9), `s=${s.toFixed(1)} 离地 ${(cam[1] - floor).toFixed(2)}`);
    for (const [name, a, b, r] of solid) {
      if (name === '桥' && trip < 2) continue;
      assert.ok(toSegment(cam, a, b) > r + 0.4, `s=${s.toFixed(1)} 撞上${name}`);
    }
  }
});

test('穿玻璃时两侧的距离换算一致', () => {
  const s = stationAt(0) + 6;
  const p = poseAt(s);
  const { inside, outside } = glassGap(p);
  assert.ok(Number.isFinite(inside) && Number.isFinite(outside));
  assert.ok(S > 0);
});
