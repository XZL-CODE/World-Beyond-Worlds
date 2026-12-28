/** three.js 之上的一层薄封装：材质、几何、全屏绘制。渲染流程在 engine.ts 里。 */
import {
  AlwaysDepth,
  BackSide,
  BufferAttribute,
  BufferGeometry,
  PerspectiveCamera,
  CustomBlending,
  DoubleSide,
  FrontSide,
  GLSL3,
  InstancedBufferAttribute,
  InstancedBufferGeometry,
  Matrix4,
  Mesh,
  NoBlending,
  OneFactor,
  OneMinusSrcAlphaFactor,
  RawShaderMaterial,
  Scene,
  ZeroFactor,
  type IUniform,
  type WebGLRenderer,
  type WebGLRenderTarget,
} from 'three';
import type { MeshData } from '../world/mesh.ts';
import type { Instances } from '../world/island/scatter.ts';

export type Uniforms = Record<string, IUniform>;

/** 每个绘制阶段对应一个 three 图层 */
export const PASS = { solid: 0, water: 1, clear: 2, mirror: 3 } as const;

export const identity = new Matrix4();
/** 所有物体共用同一个世界矩阵。画倒影时换成 y 取反，three 会据此翻转正反面 */
export const worldMatrix = new Matrix4();

export interface MaterialSpec {
  name: string;
  vert: string;
  frag: string;
  uniforms: Uniforms[];
  defines?: Record<string, string | number | boolean>;
  side?: 'front' | 'back' | 'both';
  /** none: 不透明；over: 预乘透明；两者都不改动 alpha 里的弥散圆 */
  blend?: 'none' | 'over';
  depthWrite?: boolean;
  depthTest?: boolean;
  coverage?: boolean;
}

export function material(s: MaterialSpec): RawShaderMaterial {
  const m = new RawShaderMaterial({
    name: s.name,
    glslVersion: GLSL3,
    vertexShader: s.vert,
    fragmentShader: s.frag,
    uniforms: Object.assign({}, ...s.uniforms) as Uniforms,
    defines: s.defines ?? {},
    side: s.side === 'both' ? DoubleSide : s.side === 'back' ? BackSide : FrontSide,
    depthWrite: s.depthWrite ?? s.blend !== 'over',
    depthTest: s.depthTest ?? true,
    alphaToCoverage: s.coverage ?? false,
  });
  if (s.blend === 'over') {
    m.blending = CustomBlending;
    m.blendSrc = OneFactor;
    m.blendDst = OneMinusSrcAlphaFactor;
    m.blendSrcAlpha = ZeroFactor;
    m.blendDstAlpha = OneFactor;
    m.transparent = true;
  } else {
    m.blending = NoBlending;
  }
  if (s.depthTest === false) m.depthFunc = AlwaysDepth;
  return m;
}

export function geometry(m: MeshData): BufferGeometry {
  const g = new BufferGeometry();
  g.setAttribute('position', new BufferAttribute(m.pos, 3));
  g.setAttribute('normal', new BufferAttribute(packNormals(m.nrm), 4, true));
  g.setAttribute('uv', new BufferAttribute(m.uv, 2));
  g.setAttribute('lm', new BufferAttribute(m.lm, 2));
  g.setAttribute('color', new BufferAttribute(m.col, 4));
  g.setAttribute('aux', new BufferAttribute(m.aux, 3));
  g.setIndex(new BufferAttribute(m.idx, 1));
  return g;
}

export function packNormals(n: Float32Array): Int16Array {
  const out = new Int16Array((n.length / 3) * 4);
  for (let i = 0; i < n.length / 3; i++) {
    for (let k = 0; k < 3; k++) out[i * 4 + k] = Math.round(n[i * 3 + k] * 32767);
  }
  return out;
}

/** 实例几何：形状 + 每实例 8 个浮点数 */
export function instanced(
  shape: { pos: Float32Array; nrm: Float32Array; uv?: Float32Array; idx: ArrayLike<number> },
  inst: Instances,
): InstancedBufferGeometry {
  const g = new InstancedBufferGeometry();
  g.setAttribute('position', new BufferAttribute(shape.pos, 3));
  g.setAttribute('normal', new BufferAttribute(packNormals(shape.nrm), 4, true));
  if (shape.uv) g.setAttribute('uv', new BufferAttribute(shape.uv, 2));
  g.setIndex(new BufferAttribute(Uint16Array.from(shape.idx), 1));
  const a = new Float32Array(inst.count * 4);
  const b = new Float32Array(inst.count * 4);
  for (let i = 0; i < inst.count; i++) {
    for (let k = 0; k < 4; k++) {
      a[i * 4 + k] = inst.data[i * 8 + k];
      b[i * 4 + k] = inst.data[i * 8 + 4 + k];
    }
  }
  g.setAttribute('instA', new InstancedBufferAttribute(a, 4));
  g.setAttribute('instB', new InstancedBufferAttribute(b, 4));
  g.instanceCount = inst.count;
  return g;
}

export function mesh(g: BufferGeometry, m: RawShaderMaterial, passes: number[], order = 0): Mesh {
  const o = new Mesh(g, m);
  o.frustumCulled = false;
  o.matrixAutoUpdate = false;
  o.matrixWorldAutoUpdate = false;
  o.matrixWorld = worldMatrix;
  o.layers.disableAll();
  for (const p of passes) o.layers.enable(p);
  o.renderOrder = order;
  return o;
}

/** 覆盖全屏的一个三角形 */
export function screenTriangle(): BufferGeometry {
  const g = new BufferGeometry();
  g.setAttribute('position', new BufferAttribute(new Float32Array([-1, -1, 0, 3, -1, 0, -1, 3, 0]), 3));
  return g;
}

export const SCREEN_VERT = /* glsl */ `
in vec3 position;
out vec2 vUv;
void main() {
  vUv = position.xy * .5 + .5;
  gl_Position = vec4(position.xy, 0., 1.);
}
`;

/** 对整张渲染目标执行一次片元着色器 */
export class Blit {
  private scene = new Scene();
  private quad = new Mesh(screenTriangle());
  readonly camera = new PerspectiveCamera();

  private readonly renderer: WebGLRenderer;

  constructor(renderer: WebGLRenderer) {
    this.renderer = renderer;
    this.quad.frustumCulled = false;
    this.scene.matrixWorldAutoUpdate = false;
    this.scene.add(this.quad);
  }

  run(m: RawShaderMaterial, target: WebGLRenderTarget | null, layer = 0): void {
    this.quad.material = m;
    this.renderer.setRenderTarget(target, layer);
    this.renderer.render(this.scene, this.camera);
  }
}

export const u = <T>(value: T): { value: T } => ({ value });
