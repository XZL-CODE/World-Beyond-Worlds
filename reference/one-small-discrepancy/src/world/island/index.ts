import { Atlas, Sink, type MeshData } from '../mesh.ts';
import type { V3 } from '../scale.ts';
import { buildArch } from './arch.ts';
import { buildBridge } from './bridge.ts';
import { buildCottage } from './cottage.ts';
import { buildHarness } from './float.ts';
import { groundMesh, type GroundMesh } from './ground.ts';
import { buildBoat, buildJetty, buildSailboat } from './harbor.ts';
import { buildLighthouse } from './lighthouse.ts';
import { buildObservatory } from './observatory.ts';
import { rock } from './rocks.ts';
import { STONE_LEVELS, grass, stones, type Instances } from './scatter.ts';
import { finish, makeIslandSinks, type IslandBucket } from './sinks.ts';
import { PLACES, terrain } from './terrain.ts';
import { buildMaple, buildPines, type MapleGeometry } from './tree.ts';
import { buildWhale } from './whale.ts';

export interface IslandGeometry extends MapleGeometry {
  ground: GroundMesh;
  /** 一直都在的：灯塔、天文台、码头、石拱门 */
  base: Record<IslandBucket, MeshData>;
  /** 浮球的绳网与系绳。面数多，只在看得清的时候画 */
  harness: MeshData;
  /** 桥与小礁上的白屋 */
  bridge: Record<IslandBucket, MeshData>;
  /** 天文台的圆顶与镜筒，跟着目光转 */
  dome: MeshData;
  scope: MeshData;
  maple: MeshData;
  pines: MeshData;
  needles: Instances;
  boulder: MeshData;
  boulderAt: V3;
  whale: MeshData;
  boat: MeshData;
  sailboat: MeshData;
  stoneShapes: MeshData[];
  stones: Instances;
  grass: Instances;
  hash: number;
  used: number;
}

/** 光照贴图的边长 */
const ATLAS = 2048;
const BOULDER_R = 2.15;

function boulderSpot(): V3 {
  const { x, z } = PLACES.boulder;
  return [x, terrain().height(x, z) + BOULDER_R * 0.74, z];
}

export function buildIsland(): IslandGeometry {
  const atlas = new Atlas(ATLAS);
  const base = makeIslandSinks(atlas);
  const dome = new Sink(atlas);
  const scope = new Sink(null);
  buildLighthouse(base);
  buildObservatory(base, dome, scope);
  buildJetty(base);
  buildArch(base.rock);
  const harness = new Sink(null);
  buildHarness(harness);

  const bridge = makeIslandSinks(atlas);
  buildBridge(bridge);
  buildCottage(bridge, 0.82);

  const maple = new Sink(atlas);
  const leaves = buildMaple(maple);
  const pines = new Sink(atlas);
  const needles = buildPines(pines);
  const boat = new Sink(atlas);
  buildBoat(boat);
  const sailboat = new Sink(null);
  buildSailboat(sailboat);
  atlas.pack();

  const boulder = new Sink(null);
  boulder.add(rock(3, 5, 15, [1.02, 0.96, 0.94], 0.55).scale(BOULDER_R), { color: [1, 1, 1], rough: 1 });
  const whale = new Sink(null);
  buildWhale(whale);
  // 四个一组，三组从精到粗
  const stoneShapes = STONE_LEVELS.flatMap((level) =>
    [11, 12, 17, 23].map((seed, i) => {
      const k = new Sink(null);
      k.add(rock(seed, level, 11 + i, [1, 0.8, 0.9], 0.8), { color: [1, 1, 1], rough: 1 });
      return k.done();
    }),
  );
  return {
    ground: groundMesh(),
    base: finish(base),
    harness: harness.done(),
    bridge: finish(bridge),
    dome: dome.done(),
    scope: scope.done(),
    maple: maple.done(),
    ...leaves,
    pines: pines.done(),
    needles,
    boulder: boulder.done(),
    boulderAt: boulderSpot(),
    whale: whale.done(),
    boat: boat.done(),
    sailboat: sailboat.done(),
    stoneShapes,
    stones: stones(),
    grass: grass(),
    hash: atlas.hash,
    used: atlas.used,
  };
}
