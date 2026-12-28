import { Sink, type Atlas, type MeshData } from '../mesh.ts';

/**
 * 岛上的构件按材质分桶。
 * solid 的 aux = [织纹或砌缝强度, 透光, 石料斑点（负值）]；
 * 会「出现」的构件（桥、小礁上的白屋）用 aux.x 存出场次序 0..1。
 */
export interface IslandSinks {
  wood: Sink;
  solid: Sink;
  metal: Sink;
  rock: Sink;
  /** 自发光。aux.y 是灯的种类：0 小窗，2 灯塔透镜，3 白屋圆窗，4 塔身小窗 */
  glow: Sink;
}

export type IslandBucket = keyof IslandSinks;

export function makeIslandSinks(atlas: Atlas): IslandSinks {
  return {
    wood: new Sink(atlas),
    solid: new Sink(atlas),
    metal: new Sink(atlas),
    rock: new Sink(atlas),
    glow: new Sink(null),
  };
}

export function finish(s: IslandSinks): Record<IslandBucket, MeshData> {
  return {
    wood: s.wood.done(),
    solid: s.solid.done(),
    metal: s.metal.done(),
    rock: s.rock.done(),
    glow: s.glow.done(),
  };
}
