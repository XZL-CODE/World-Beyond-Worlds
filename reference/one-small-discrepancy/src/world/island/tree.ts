/**
 * 树：山腰上的红枫，和崖边被海风吹弯的黑松。
 * 枝条用空间殖民算法生长：先在几层扁平的「云片」里撒养分点，树枝朝最近的养分延伸，
 * 分叉和疏密都由竞争产生。枝干顶点 aux = [出生时刻, 局部半径, 相位]；
 * 叶子和松针是实例，生长动画与摇摆在着色器里完成。
 */
import { add, dot, len, mul, norm, sub, tube, type Part } from '../kit.ts';
import { tint, type Sink } from '../mesh.ts';
import { fbm3 } from '../noise.ts';
import { C } from '../palette.ts';
import { Rng } from '../rng.ts';
import type { V3 } from '../scale.ts';
import { shuffle, type Instances } from './scatter.ts';
import { PLACES, terrain } from './terrain.ts';

interface Node {
  p: V3;
  parent: number;
  kids: number[];
  r: number;
  dist: number;
}

interface TreeSpec {
  seed: number;
  /** 主干控制点，相对树根 */
  trunk: V3[];
  /** 云片：中心与三个半轴 */
  pads: [V3, V3][];
  /** 每立方米附近的养分密度（按云片俯视面积计） */
  food: number;
  /** 从主干第几个节点开始分叉 */
  from: number;
  step: number;
  kill: number;
  /** 末梢半径与管道模型指数 */
  tip: number;
  pipe: number;
}

function grow(spec: TreeSpec): Node[] {
  const rng = new Rng(spec.seed);
  const food: V3[] = [];
  for (const [c, r] of spec.pads) {
    const n = Math.round(spec.food * r[0] * r[2]);
    for (let i = 0; i < n; i++) {
      let q: V3;
      do q = [rng.range(-1, 1), rng.range(-1, 1), rng.range(-1, 1)];
      while (dot(q, q) > 1);
      food.push([c[0] + q[0] * r[0], c[1] + q[1] * r[1] - 0.12 * (q[0] * q[0] + q[2] * q[2]), c[2] + q[2] * r[2]]);
    }
  }
  const nodes: Node[] = [];
  const addNode = (p: V3, parent: number): number => {
    const dist = parent < 0 ? 0 : nodes[parent].dist + len(sub(p, nodes[parent].p));
    nodes.push({ p, parent, kids: [], r: 0, dist });
    if (parent >= 0) nodes[parent].kids.push(nodes.length - 1);
    return nodes.length - 1;
  };
  let last = -1;
  for (const p of spec.trunk) last = addNode(p, last);

  const { step, kill } = spec;
  const near = new Int32Array(food.length).fill(-1);
  const dist = new Float64Array(food.length).fill(1e9);
  const alive = new Uint8Array(food.length).fill(1);
  const visit = (id: number) => {
    const p = nodes[id].p;
    for (let i = 0; i < food.length; i++) {
      if (!alive[i]) continue;
      const d = len(sub(food[i], p));
      if (d < dist[i]) {
        dist[i] = d;
        near[i] = id;
      }
      if (d < kill) alive[i] = 0;
    }
  };
  for (let i = spec.from; i < nodes.length; i++) visit(i);
  for (let it = 0; it < 260; it++) {
    const pull = new Map<number, V3>();
    let left = 0;
    for (let i = 0; i < food.length; i++) {
      if (!alive[i]) continue;
      left++;
      const n = near[i];
      const d = norm(sub(food[i], nodes[n].p));
      const cur = pull.get(n) ?? [0, 0, 0];
      pull.set(n, add(cur, d));
    }
    if (!left) break;
    const fresh: number[] = [];
    for (const [n, dir] of pull) {
      const from = nodes[n];
      const back: V3 = from.parent >= 0 ? norm(sub(from.p, nodes[from.parent].p)) : [0, 1, 0];
      const wob: V3 = [rng.range(-0.22, 0.22), rng.range(-0.16, 0.2), rng.range(-0.22, 0.22)];
      const d = norm(add(add(norm(dir), mul(back, 0.34)), wob));
      const p = add(from.p, mul(d, step));
      if (from.kids.some((k) => len(sub(nodes[k].p, p)) < step * 0.42)) {
        // 已有几乎相同的枝：让这些养分点失效，避免原地打转
        for (let i = 0; i < food.length; i++) if (alive[i] && near[i] === n && rng.next() < 0.5) alive[i] = 0;
        continue;
      }
      fresh.push(addNode(p, n));
    }
    if (!fresh.length) break;
    for (const id of fresh) visit(id);
  }
  // 管道模型定粗细
  for (let i = nodes.length - 1; i >= 0; i--) {
    const n = nodes[i];
    n.r = n.kids.length
      ? Math.pow(
          n.kids.reduce((s, k) => s + Math.pow(nodes[k].r, spec.pipe), 0),
          1 / spec.pipe,
        ) +
        spec.tip * 0.07
      : spec.tip;
  }
  return nodes;
}

/** 把节点树蒙皮成枝条。birth 把沿枝距离换成出场时刻 */
function skin(nodes: Node[], wood: Sink, base: V3, color: V3, birth: (dist: number) => number, detail: number): void {
  const chains: number[][] = [];
  const stack: [number, number][] = [[0, -1]];
  while (stack.length) {
    const [startId, parent] = stack.pop()!;
    const chain = parent >= 0 ? [parent] : [];
    let id = startId;
    for (;;) {
      chain.push(id);
      const kids = [...nodes[id].kids].sort((a, b) => nodes[b].r - nodes[a].r);
      if (!kids.length) break;
      for (const k of kids.slice(1)) stack.push([k, id]);
      id = kids[0];
    }
    if (chain.length > 1) chains.push(chain);
  }
  for (const c of chains) {
    const own = nodes[c[1]].r;
    const pts = c.map((id) => nodes[id].p);
    const rs = c.map((id, i) => (i === 0 ? own : nodes[id].r));
    // 相邻平均一次，去掉生长的折角
    const smooth = pts.map((p, i) =>
      i === 0 || i === pts.length - 1 ? p : mul(add(add(pts[i - 1], mul(p, 2)), pts[i + 1]), 0.25),
    );
    const flare = (y: number) => 1 + 0.85 * Math.exp(-Math.max(0, y) * 3.2);
    const n = smooth.length - 1;
    const radius = (u: number) => {
      const k = Math.min(n - 1, Math.floor(u * n));
      const f = u * n - k;
      return (rs[k] + (rs[k + 1] - rs[k]) * f) * flare(smooth[k][1]);
    };
    const thick = Math.round((own > 0.1 ? 14 : own > 0.045 ? 9 : own > 0.016 ? 6 : 4) * detail);
    const part: Part = tube(smooth, radius, { seg: Math.max(3, thick), caps: false });
    if (own > 0.05) {
      for (let i = 0; i < part.pos.length; i += 3) {
        const q: V3 = [part.pos[i], part.pos[i + 1], part.pos[i + 2]];
        const k = 0.16 * own * fbm3(q[0] * 5, q[1] * 1.6, q[2] * 5, 3, 3);
        part.pos[i] += part.nrm[i] * k;
        part.pos[i + 2] += part.nrm[i + 2] * k;
      }
    }
    // tube 每个截面 seg+1 个顶点，按截面取出生时刻
    const cols = Math.max(3, thick) + 1;
    const d0 = c.map((id) => nodes[id].dist);
    let v = 0;
    wood.add(part.at(base), {
      color: tint(color, 0.85 + 0.4 * Math.min(1, own * 6)),
      rough: 1.1,
      density: own > 0.03 ? 22 : 0.5,
      aux: () => {
        const ring = Math.min(n, Math.floor(v++ / cols));
        return [birth(d0[ring]), radius(ring / n), 0];
      },
    });
  }
}

const MAPLE: TreeSpec = {
  seed: 4417,
  trunk: [
    [0, -0.4, 0],
    [0.05, 0.3, 0.02],
    [0.24, 0.85, 0.08],
    [0.3, 1.35, 0.14],
    [0.14, 1.85, 0.12],
    [-0.02, 2.3, 0.02],
    [0.08, 2.75, -0.06],
    [0.32, 3.2, -0.04],
  ],
  pads: [
    [
      [0.7, 6.7, 0.0],
      [1.8, 0.6, 1.7],
    ],
    [
      [-1.6, 5.7, 0.9],
      [1.6, 0.5, 1.4],
    ],
    [
      [2.7, 5.7, -0.5],
      [1.9, 0.55, 1.6],
    ],
    [
      [0.7, 5.3, -2.3],
      [1.7, 0.45, 1.3],
    ],
    [
      [0.6, 5.0, 2.5],
      [1.9, 0.48, 1.4],
    ],
    [
      [4.0, 4.4, 1.1],
      [1.6, 0.42, 1.3],
    ],
    [
      [-2.8, 4.3, -1.0],
      [1.4, 0.42, 1.3],
    ],
    [
      [2.6, 3.8, -2.9],
      [1.3, 0.36, 1.1],
    ],
  ],
  food: 38,
  from: 5,
  step: 0.17,
  kill: 0.3,
  tip: 0.0052,
  pipe: 2.35,
};

export interface MapleGeometry {
  /** 每片叶 8 个数：xyz + 大小，朝向（绕 y、俯仰）、出生时刻、色相 */
  leaves: Instances;
  /** 已经落在地上的 */
  fallen: Instances;
  /** 树冠中心，落叶粒子从这里出发 */
  crown: V3;
}

export function buildMaple(wood: Sink): MapleGeometry {
  const t = PLACES.tree;
  const T = terrain();
  const base: V3 = [t.x, T.height(t.x, t.z), t.z];
  const nodes = grow(MAPLE);
  const maxDist = Math.max(...nodes.map((n) => n.dist));
  const birth = (d: number) => (d / maxDist) * 0.8;
  skin(nodes, wood, base, C.bark, birth, 1);

  const rng = new Rng(99);
  const out: number[] = [];
  for (const nd of nodes) {
    if (nd.r > 0.017 || nd.p[1] < 3) continue;
    const n = nd.kids.length === 0 ? 70 : 46;
    for (let i = 0; i < n; i++) {
      const off: V3 = [rng.gauss() * 0.17, rng.gauss() * 0.085 + 0.02, rng.gauss() * 0.17];
      const p = add(add(nd.p, off), base);
      out.push(
        p[0],
        p[1],
        p[2],
        rng.range(0.075, 0.13),
        rng.range(0, 6.2832),
        rng.range(-0.75, 0.75),
        Math.min(0.97, birth(nd.dist) + rng.range(0.02, 0.1)),
        rng.next(),
      );
    }
  }
  const leaves = shuffle(out, 8, rng);

  const fallen: number[] = [];
  for (let i = 0; i < 5200; i++) {
    const a = rng.range(0, 6.2832);
    const q = Math.pow(rng.next(), 0.7) * 7.4;
    const x = base[0] + 1.0 + Math.cos(a) * q * 1.12;
    const z = base[2] + 0.3 + Math.sin(a) * q;
    const y = T.height(x, z);
    if (y < 0.4 || T.normal(x, z)[1] < 0.6) continue;
    fallen.push(
      x,
      y + 0.022,
      z,
      rng.range(0.06, 0.11),
      rng.range(0, 6.2832),
      rng.range(-0.25, 0.25),
      rng.range(0.86, 0.99),
      rng.next(),
    );
  }
  return {
    leaves: { data: leaves, count: leaves.length / 8 },
    fallen: { data: Float32Array.from(fallen), count: fallen.length / 8 },
    crown: add(base, [0.9, 5.3, 0]),
  };
}

/** 黑松：位置、高度、倾斜方向与倾斜量 */
const PINES: { x: number; z: number; h: number; lean: number; tilt: number; seed: number }[] = [
  { x: 23.6, z: 7.6, h: 6.6, lean: 0.5, tilt: 0.5, seed: 11 },
  { x: 9.6, z: 23.6, h: 5.2, lean: 0.2, tilt: 0.34, seed: 12 },
  { x: -8.6, z: 21.2, h: 7.2, lean: 2.7, tilt: 0.44, seed: 13 },
  { x: -7.2, z: 25.4, h: 4.6, lean: 2.4, tilt: 0.52, seed: 14 },
  { x: -7.2, z: -20.4, h: 5.8, lean: 3.3, tilt: 0.36, seed: 15 },
  { x: 4.4, z: -15.4, h: 7.4, lean: -0.6, tilt: 0.3, seed: 16 },
  { x: 7.2, z: -13.2, h: 5.4, lean: -0.3, tilt: 0.4, seed: 17 },
  { x: 24.6, z: -9.4, h: 6.2, lean: -0.2, tilt: 0.52, seed: 18 },
  { x: -37.4, z: -2.0, h: 5.0, lean: 2.9, tilt: 0.5, seed: 19 },
  { x: 20.8, z: 10.4, h: 4.4, lean: 0.9, tilt: 0.38, seed: 20 },
];

export function buildPines(wood: Sink): Instances {
  const T = terrain();
  const out: number[] = [];
  const mix = new Rng(7070);
  for (const p of PINES) {
    const rng = new Rng(9000 + p.seed);
    const dir: V3 = [Math.cos(p.lean), 0, Math.sin(p.lean)];
    // 主干：先朝风吹的方向倒，再慢慢抬起头来
    const trunk: V3[] = [];
    const count = 13;
    for (let i = 0; i < count; i++) {
      const t = i / (count - 1);
      const out2 = p.tilt * p.h * (0.95 * t - 0.42 * t * t);
      const sway = 0.09 * p.h * Math.sin(t * 5.2 + p.seed) * t * (1 - t * 0.6);
      trunk.push([
        dir[0] * out2 - dir[2] * sway,
        -0.4 + (p.h + 0.4) * t * (1 - 0.1 * t),
        dir[2] * out2 + dir[0] * sway,
      ]);
    }
    const at = (t: number): V3 => {
      const k = Math.min(count - 2, Math.floor(t * (count - 1)));
      const f = t * (count - 1) - k;
      return add(mul(trunk[k], 1 - f), mul(trunk[k + 1], f));
    };
    const pads: [V3, V3][] = [];
    const layers = p.h > 6 ? 7 : p.h > 5 ? 6 : 5;
    for (let i = 0; i < layers; i++) {
      const t = 0.42 + 0.58 * (i / (layers - 1));
      const c = at(t);
      const side = p.lean + (i % 2 ? 2.3 : -0.5) + rng.range(-0.7, 0.7);
      const reach = i === layers - 1 ? 0 : p.h * (0.36 - 0.2 * t) * rng.range(0.8, 1.2);
      const size = p.h * (0.26 - 0.12 * t) * rng.range(0.9, 1.15);
      pads.push([
        [c[0] + Math.cos(side) * reach, c[1] + 0.12 + reach * 0.1, c[2] + Math.sin(side) * reach],
        [size * 1.15, size * 0.24, size * 0.95],
      ]);
    }
    const nodes = grow({
      seed: 500 + p.seed,
      trunk,
      pads,
      food: 15,
      from: 4,
      step: 0.21,
      kill: 0.34,
      tip: 0.008,
      pipe: 2.2,
    });
    const base: V3 = [p.x, T.height(p.x, p.z), p.z];
    skin(nodes, wood, base, C.pineBark, () => 0, 0.8);
    for (const nd of nodes) {
      if (nd.r > 0.03 || nd.p[1] < p.h * 0.3) continue;
      const n = nd.kids.length === 0 ? 7 : 4;
      for (let i = 0; i < n; i++) {
        const off: V3 = [rng.gauss() * 0.13, rng.range(-0.02, 0.1), rng.gauss() * 0.13];
        const q = add(add(nd.p, off), base);
        out.push(
          q[0],
          q[1],
          q[2],
          rng.range(0.13, 0.23),
          rng.range(0, 6.2832),
          rng.range(-0.5, 0.5),
          rng.next(),
          rng.range(0.7, 1.2),
        );
      }
    }
  }
  const data = shuffle(out, 8, mix);
  return { data, count: data.length / 8 };
}
