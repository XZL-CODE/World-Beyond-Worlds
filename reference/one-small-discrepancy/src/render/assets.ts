/** 三层世界共用的几何与贴图，只上传一次。 */
import {
  BufferAttribute,
  BufferGeometry,
  DataTexture,
  DataUtils,
  HalfFloatType,
  LinearFilter,
  LinearMipmapLinearFilter,
  RedFormat,
  RGBAFormat,
  UnsignedByteType,
  type InstancedBufferGeometry,
  type Texture,
} from 'three';
import { STONE_SHAPES } from '../world/island/scatter.ts';
import type { IslandBucket } from '../world/island/sinks.ts';
import type { MeshData } from '../world/mesh.ts';
import type { WorldData } from '../world/worker.ts';
import { grassShape, leafShape, needleShape, splitStones } from './foliage.ts';
import { geometry, instanced, packNormals } from './gpu.ts';
import { seaGrid, sphereBand } from './water.ts';

export interface Assets {
  ground: BufferGeometry[];
  base: Record<IslandBucket, BufferGeometry>;
  bridge: Record<IslandBucket, BufferGeometry>;
  harness: BufferGeometry;
  dome: BufferGeometry;
  scope: BufferGeometry;
  maple: BufferGeometry;
  pines: BufferGeometry;
  boulder: BufferGeometry;
  whale: BufferGeometry;
  boat: BufferGeometry;
  sailboat: BufferGeometry;
  leaves: InstancedBufferGeometry;
  fallen: InstancedBufferGeometry;
  needles: InstancedBufferGeometry;
  grass: InstancedBufferGeometry;
  stones: InstancedBufferGeometry[];
  /** 同样的石头，形状粗一档，只用来投影子 */
  stoneCasters: InstancedBufferGeometry[];
  sea: BufferGeometry;
  hull: BufferGeometry;
  curtain: BufferGeometry;
  shell: BufferGeometry;
  /** 小路磨损；天空可见度由 bake.ts 补上 */
  groundMap: Texture;
  height: Texture;
  /** 烘焙前是一张白图 */
  ao: Texture;
}

function each<K extends string>(set: Record<K, MeshData>): Record<K, BufferGeometry> {
  const out = {} as Record<K, BufferGeometry>;
  for (const k of Object.keys(set) as K[]) out[k] = geometry(set[k]);
  return out;
}

function white(): Texture {
  const t = new DataTexture(new Uint8Array([255, 255, 255, 255]), 1, 1, RGBAFormat, UnsignedByteType);
  t.needsUpdate = true;
  return t;
}

export function makeAssets(world: WorldData): Assets {
  const { island: g, maps } = world;
  const pos = new BufferAttribute(g.ground.pos, 3);
  const nrm = new BufferAttribute(packNormals(g.ground.nrm), 4, true);
  const ground = g.ground.lods.map((idx) => {
    const b = new BufferGeometry();
    b.setAttribute('position', pos);
    b.setAttribute('normal', nrm);
    b.setIndex(new BufferAttribute(idx, 1));
    return b;
  });

  const groundMap = new DataTexture(maps.ground, maps.n, maps.n, RGBAFormat, UnsignedByteType);
  groundMap.magFilter = LinearFilter;
  groundMap.minFilter = LinearMipmapLinearFilter;
  groundMap.generateMipmaps = true;
  groundMap.needsUpdate = true;
  const half = new Uint16Array(maps.height.length);
  for (let i = 0; i < half.length; i++) half[i] = DataUtils.toHalfFloat(maps.height[i]);
  const height = new DataTexture(half, maps.n, maps.n, RedFormat, HalfFloatType);
  height.magFilter = height.minFilter = LinearFilter;
  height.needsUpdate = true;

  const last = g.stoneShapes.length - STONE_SHAPES;
  const stones = splitStones(g.stones, g.stoneShapes.length);
  const coarser = (i: number) => g.stoneShapes[i < last ? i + STONE_SHAPES : i];

  return {
    ground,
    base: each(g.base),
    bridge: each(g.bridge),
    harness: geometry(g.harness),
    dome: geometry(g.dome),
    scope: geometry(g.scope),
    maple: geometry(g.maple),
    pines: geometry(g.pines),
    boulder: geometry(g.boulder),
    whale: geometry(g.whale),
    boat: geometry(g.boat),
    sailboat: geometry(g.sailboat),
    leaves: instanced(leafShape(), g.leaves),
    fallen: instanced(leafShape(), g.fallen),
    needles: instanced(needleShape(44), g.needles),
    grass: instanced(grassShape(6), g.grass),
    stones: stones.map((s, i) => instanced(g.stoneShapes[i], s)),
    stoneCasters: stones.map((s, i) => instanced(coarser(i), s)),
    sea: seaGrid(150, 220),
    hull: sphereBand(-0.999, 0.012, 48, 160),
    curtain: sphereBand(-0.02, 0.3, 40, 320),
    shell: sphereBand(-0.9999, 0.9999, 72, 144),
    groundMap,
    height,
    ao: white(),
  };
}
