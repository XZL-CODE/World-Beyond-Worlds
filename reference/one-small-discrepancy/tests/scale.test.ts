import assert from 'node:assert/strict';
import { test } from 'node:test';
import { DOME_R, FIXED, FLOAT, GLASS_R, S, inward, outward, type V3 } from '../src/world/scale.ts';

const near = (a: number, b: number, eps = 1e-9) => assert.ok(Math.abs(a - b) <= eps, `${a} ≉ ${b}`);

test('往里走一层再走出来，回到原处', () => {
  const p: V3 = [-9.5, 14.55, -34];
  outward(inward(p)).forEach((v, i) => near(v, p[i]));
  inward(outward(p)).forEach((v, i) => near(v, p[i], 1e-7));
});

test('不动点在两层里坐标相同', () => {
  outward(FIXED).forEach((v, i) => near(v, FIXED[i]));
});

test('内层玻璃的内壁落在外层浮球的玻璃里，海面共面', () => {
  const edge = outward([DOME_R, 0, 0]);
  const r = Math.hypot(edge[0] - FLOAT[0], edge[2] - FLOAT[2]);
  near(r, DOME_R * S);
  assert.ok(r < GLASS_R * S);
  near(edge[1], 0);
});
