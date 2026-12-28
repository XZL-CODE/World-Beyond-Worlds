import assert from 'node:assert/strict';
import { test } from 'node:test';
import { buildIsland } from '../src/world/island/index.ts';
import { PASS, onWhale, whaleAt } from '../src/world/island/whale.ts';
import { terrain } from '../src/world/island/terrain.ts';
import { add, cross, dot, len, mul, sub } from '../src/world/kit.ts';
import type { MeshData } from '../src/world/mesh.ts';
import { S, type V3 } from '../src/world/scale.ts';
import { STORY } from '../src/story/levels.ts';

const island = buildIsland();
const parts: [string, MeshData][] = [
  ...Object.entries(island.base).map(([k, m]): [string, MeshData] => [`base.${k}`, m]),
  ...Object.entries(island.bridge).map(([k, m]): [string, MeshData] => [`bridge.${k}`, m]),
  ['harness', island.harness],
  ['dome', island.dome],
  ['scope', island.scope],
  ['maple', island.maple],
  ['pines', island.pines],
  ['boulder', island.boulder],
  ['whale', island.whale],
  ['boat', island.boat],
  ['sailboat', island.sailboat],
];

test('网格完好：索引不越界，坐标和法线有效', () => {
  for (const [name, m] of parts) {
    const n = m.pos.length / 3;
    let top = 0;
    for (const i of m.idx) top = Math.max(top, i);
    assert.ok(m.idx.length === 0 || top < n, `${name} 索引越界`);
    assert.ok(m.pos.every(Number.isFinite), `${name} 坐标无效`);
    for (let i = 0; i < n; i += 7) {
      const l = Math.hypot(m.nrm[i * 3], m.nrm[i * 3 + 1], m.nrm[i * 3 + 2]);
      assert.ok(Math.abs(l - 1) < 0.02, `${name} 第 ${i} 个法线长度 ${l}`);
    }
  }
});

/** 按连通的部件拆开，数一数有几件体积为负，也就是正反面翻了 */
function inverted({ pos, idx }: MeshData): number {
  const ids = new Map<string, number>();
  const weld = Array.from({ length: pos.length / 3 }, (_, i) => {
    const key = [0, 1, 2].map((k) => Math.round(pos[i * 3 + k] * 5000)).join();
    if (!ids.has(key)) ids.set(key, ids.size);
    return ids.get(key) as number;
  });
  const parent = Array.from(ids.values());
  const find = (a: number): number => {
    while (parent[a] !== a) a = parent[a] = parent[parent[a]];
    return a;
  };
  for (let i = 0; i < idx.length; i += 3) {
    for (const k of [1, 2]) parent[find(weld[idx[i + k]])] = find(weld[idx[i]]);
  }
  const pieces = new Map<number, V3[]>();
  for (let i = 0; i < idx.length; i++) {
    const root = find(weld[idx[i]]);
    if (!pieces.has(root)) pieces.set(root, []);
    const v = idx[i] * 3;
    pieces.get(root)?.push([pos[v], pos[v + 1], pos[v + 2]]);
  }
  let bad = 0;
  for (const tris of pieces.values()) {
    // 有些部件开着口，体积以自己的中心为准才有意义
    const center = mul(tris.reduce(add), 1 / tris.length);
    let volume = 0;
    let area = 0;
    for (let i = 0; i < tris.length; i += 3) {
      const [a, b, c] = [tris[i], tris[i + 1], tris[i + 2]];
      const n = cross(sub(b, a), sub(c, a));
      volume += dot(sub(a, center), n) / 6;
      area += len(n) / 2;
    }
    if (volume < -0.01 * area ** 1.5) bad++;
  }
  return bad;
}

test('部件的正面都朝外', () => {
  // 圆顶的里层和圆顶下的内墙本来就是从里面看的
  const inner: Record<string, number> = { dome: 1, 'base.solid': 1 };
  const stones = island.stoneShapes.map((m, i): [string, MeshData] => [`stone${i}`, m]);
  for (const [name, m] of [...parts, ...stones]) assert.equal(inverted(m), inner[name] ?? 0, `${name} 有部件翻了面`);
});

test('光照贴图放得下，坐标都在图内', () => {
  assert.ok(island.used <= 2048, `用了 ${island.used} 行`);
  for (const [name, m] of parts)
    assert.ok(
      m.lm.every((v) => v >= 0 && v <= 1),
      `${name} 展开图越界`,
    );
});

test('同样的种子两次生成完全一致', () => {
  const again = buildIsland();
  assert.equal(again.hash, island.hash);
  assert.deepEqual(again.leaves.data.subarray(0, 800), island.leaves.data.subarray(0, 800));
});

test('鲸看得见的部分不碰海底', () => {
  const T = terrain();
  // 下颌、腹部、两胁、尾柄、尾叶两端
  const hull: V3[] = [
    [0, -0.8, 6.6],
    [0, -1.6, 3],
    [1.6, -0.4, 2],
    [-1.6, -0.4, 2],
    [0, -1.6, 0.5],
    [0, -0.7, -3.5],
    [2.4, 0.3, -7.4],
    [-2.4, 0.3, -7.4],
  ];
  const clear = (t: number, visible: number) => {
    for (const p of hull) {
      const [x, y, z] = onWhale(whaleAt(t), p);
      if (y > visible)
        assert.ok(y - T.height(x, z) > 0.2, `t=${t.toFixed(1)} 在 ${x.toFixed(1)}, ${z.toFixed(1)} 处碰了底`);
    }
  };
  // 转圈时会从高处看见整个身体
  for (let t = 0; t < 400; t += 1.7) clear(t, -Infinity);
  // 在浮球后面露面时视线贴着海面，水下的部分看不见
  for (let t = PASS - 8; t < PASS + 12; t += 0.25) clear(t, -0.8);
});

test('文案里巨石的分量是照模型算的', () => {
  const { pos, idx } = island.boulder;
  const at = (i: number): V3 => [pos[idx[i] * 3], pos[idx[i] * 3 + 1], pos[idx[i] * 3 + 2]];
  let volume = 0;
  for (let i = 0; i < idx.length; i += 3) volume += dot(at(i), cross(at(i + 1), at(i + 2))) / 6;
  const tonnes = volume * 2.7;
  const { en, zh } = STORY[1].found;
  const grams = (tonnes * 1e6 * S ** 3).toFixed(1);
  assert.ok(Math.abs(tonnes - 60) < 3, `模型重 ${tonnes.toFixed(0)} 吨`);
  assert.ok(en.startsWith('Sixty tonnes') && en.includes(`${grams} grams`), en);
  assert.ok(zh.startsWith('六十吨') && zh.includes(`${grams} 克`), zh);
});
