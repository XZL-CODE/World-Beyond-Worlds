/**
 * 海面细节贴图：几十列正弦波叠加，波数取整所以可以平铺，频率按真实的深水色散关系走。
 * 每帧重画，rg = 坡度，b = 高度，a = 波峰收拢程度（泡沫用）。
 *
 * 焦散贴图由它推出：把一张网格当作阳光的截面，每个顶点沿折射方向落到水底，
 * 网格被挤密的地方就是亮纹。亮度 = 原来的面积 / 落点的面积，折叠处自然相加。
 */
import {
  AdditiveBlending,
  BufferAttribute,
  BufferGeometry,
  HalfFloatType,
  LinearFilter,
  LinearMipmapLinearFilter,
  Mesh,
  PerspectiveCamera,
  RepeatWrapping,
  Scene,
  Vector4,
  WebGLRenderTarget,
  type RawShaderMaterial,
  type Texture,
  type WebGLRenderer,
} from 'three';
import { Rng } from '../world/rng.ts';
import { Blit, SCREEN_VERT, material, u } from './gpu.ts';

const WAVES = 44;
/** 一块贴图对应的边长（米） */
export const OCEAN_TILE = 5;

const FRAG = /* glsl */ `
precision highp float;
uniform vec4 uW[${WAVES}];
uniform float uT;
in vec2 vUv;
out vec4 outColor;
void main() {
  vec4 s = vec4(0.);
  for (int i = 0; i < ${WAVES}; i++) {
    vec2 k = uW[i].xy * (6.2831853 / ${OCEAN_TILE.toFixed(1)});
    float w = sqrt(9.8 * length(k));
    float a = dot(uW[i].xy, vUv) * 6.2831853 + uT * w + uW[i].w;
    // 波峰削尖一点
    float c = cos(a), n = sin(a);
    float A = uW[i].z;
    s.xy += A * k * c * (1. + .55 * n);
    s.z += A * (n - .25 * cos(2. * a));
    s.w += A * dot(k, k) * n;
  }
  outColor = s;
}
`;

/** 光线偏移量 = 坡度 × 焦距（以贴图边长为单位）。比真实水深夸张，网纹才清楚 */
const FOCUS = 0.19;
const MARGIN = 0.16;

const RAY_VERT = /* glsl */ `
precision highp float;
uniform sampler2D uOcean;
in vec3 position;
out vec2 vFrom;
void main() {
  vFrom = position.xy;
  vec2 q = vFrom - textureLod(uOcean, vFrom, 0.).xy * ${FOCUS.toFixed(2)};
  gl_Position = vec4(q * 2. - 1., 0., 1.);
}
`;
const RAY_FRAG = /* glsl */ `
precision highp float;
uniform float uSize;
in vec2 vFrom;
out vec4 outColor;
void main() {
  vec2 x = dFdx(vFrom), y = dFdy(vFrom);
  outColor = vec4(min(abs(x.x * y.y - x.y * y.x) * uSize * uSize, 7.), 0., 0., 1.);
}
`;

function rayGrid(n: number): BufferGeometry {
  const pos = new Float32Array((n + 1) * (n + 1) * 3);
  const idx = new Uint32Array(n * n * 6);
  for (let j = 0; j <= n; j++) {
    for (let i = 0; i <= n; i++) {
      const k = (j * (n + 1) + i) * 3;
      pos[k] = (i / n) * (1 + 2 * MARGIN) - MARGIN;
      pos[k + 1] = (j / n) * (1 + 2 * MARGIN) - MARGIN;
    }
  }
  let w = 0;
  for (let j = 0; j < n; j++) {
    for (let i = 0; i < n; i++) {
      const a = j * (n + 1) + i;
      idx.set([a, a + 1, a + n + 2, a, a + n + 2, a + n + 1], w);
      w += 6;
    }
  }
  const g = new BufferGeometry();
  g.setAttribute('position', new BufferAttribute(pos, 3));
  g.setIndex(new BufferAttribute(idx, 1));
  return g;
}

export class OceanTile {
  private readonly target: WebGLRenderTarget;
  private readonly mat: RawShaderMaterial;
  private readonly rays: WebGLRenderTarget;
  private readonly rayScene = new Scene();
  private readonly camera = new PerspectiveCamera();

  constructor(anisotropy: number, size = 512) {
    const rng = new Rng(616);
    const list: Vector4[] = [];
    for (let i = 0; i < WAVES; i++) {
      // 波数从 1 到约 40，方向围绕主风向散开
      const k = 1 + 39 * Math.pow(i / (WAVES - 1), 1.7);
      const a = 1.15 + rng.gauss() * (0.35 + 0.55 * (i / WAVES));
      const kx = Math.round(Math.cos(a) * k);
      const ky = Math.round(Math.sin(a) * k) || 1;
      const kk = Math.hypot(kx, ky);
      const amp = 0.028 / Math.pow(kk, 1.5) / (1 + Math.pow(kk / 34, 4));
      list.push(new Vector4(kx, ky, amp * rng.range(0.7, 1.3), rng.range(0, 6.2832)));
    }
    this.target = new WebGLRenderTarget(size, size, {
      type: HalfFloatType,
      depthBuffer: false,
      generateMipmaps: true,
      minFilter: LinearMipmapLinearFilter,
      magFilter: LinearFilter,
      wrapS: RepeatWrapping,
      wrapT: RepeatWrapping,
      anisotropy,
    });
    this.mat = material({
      name: 'ocean',
      vert: SCREEN_VERT,
      frag: FRAG,
      uniforms: [{ uW: u(list), uT: u(0) }],
      depthTest: false,
      depthWrite: false,
    });

    this.rays = new WebGLRenderTarget(size, size, {
      type: HalfFloatType,
      depthBuffer: false,
      generateMipmaps: true,
      minFilter: LinearMipmapLinearFilter,
      magFilter: LinearFilter,
      wrapS: RepeatWrapping,
      wrapT: RepeatWrapping,
      anisotropy,
    });
    const ray = material({
      name: 'caustics',
      vert: RAY_VERT,
      frag: RAY_FRAG,
      uniforms: [{ uOcean: u(this.target.texture), uSize: u(size) }],
      side: 'both',
      depthTest: false,
      depthWrite: false,
    });
    ray.blending = AdditiveBlending;
    ray.transparent = true;
    const grid = new Mesh(rayGrid(224), ray);
    grid.frustumCulled = false;
    this.rayScene.matrixWorldAutoUpdate = false;
    this.rayScene.add(grid);
  }

  get texture(): Texture {
    return this.target.texture;
  }

  get caustics(): Texture {
    return this.rays.texture;
  }

  update(renderer: WebGLRenderer, blit: Blit, t: number): void {
    this.mat.uniforms.uT.value = t;
    blit.run(this.mat, this.target);
    renderer.setRenderTarget(this.rays);
    renderer.clear(true, false, false);
    renderer.render(this.rayScene, this.camera);
  }
}
