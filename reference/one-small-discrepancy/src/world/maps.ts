/** 由地形推出的贴图：小路与高度。天空可见度在显卡上烘（render/bake.ts）。 */
import { clamp } from './noise.ts';
import { terrain } from './island/terrain.ts';

export interface GroundMaps {
  n: number;
  /** r 小路磨损，其余通道先填满 */
  ground: Uint8Array<ArrayBuffer>;
  /** 高度，32 位浮点，上传时再转半精度 */
  height: Float32Array<ArrayBuffer>;
}

export function groundMaps(): GroundMaps {
  const { n, trail, h } = terrain();
  const ground = new Uint8Array(n * n * 4).fill(255);
  for (let k = 0; k < n * n; k++) ground[k * 4] = clamp(trail[k]) * 255;
  return { n, ground, height: Float32Array.from(h) };
}
