/** 几何在后台线程里生成，主线程只负责上传显卡和动画。 */
import { buildIsland, type IslandGeometry } from './island/index.ts';
import { groundMaps, type GroundMaps } from './maps.ts';

export interface WorldData {
  island: IslandGeometry;
  maps: GroundMaps;
}

export function buildWorld(): WorldData {
  return { island: buildIsland(), maps: groundMaps() };
}

/** 收集所有底层缓冲，整体移交而不复制 */
function buffersOf(v: unknown, out = new Set<ArrayBuffer>()): Set<ArrayBuffer> {
  if (ArrayBuffer.isView(v)) out.add(v.buffer as ArrayBuffer);
  else if (v && typeof v === 'object') for (const x of Object.values(v)) buffersOf(x, out);
  return out;
}

if (typeof document === 'undefined' && typeof self !== 'undefined' && 'postMessage' in self) {
  self.onmessage = () => {
    const data = buildWorld();
    (self as unknown as Worker).postMessage(data, [...buffersOf(data)]);
  };
}
