/**
 * 天空光遮蔽。载入时在显卡上现算，不带任何烘焙好的文件，几何怎么改都对得上：
 * 从半球上近百个方向各画一张深度图，把「这个方向看得见天」累加进展开图和地面图。
 *
 * 布景分两套：只有常驻的东西，以及加上桥、白屋和红枫。地面两套都要（g、b 两个通道），
 * 构件只取自己所在的那一套。
 */
import {
  AdditiveBlending,
  BufferGeometry,
  HalfFloatType,
  LinearFilter,
  LinearMipmapLinearFilter,
  Matrix4,
  Mesh,
  NearestFilter,
  PerspectiveCamera,
  Scene,
  Vector3,
  WebGLRenderTarget,
  type RawShaderMaterial,
  type Texture,
  type WebGLRenderer,
} from 'three';
import type { V3 } from '../world/scale.ts';
import { Blit, SCREEN_VERT, material, u, type Uniforms } from './gpu.ts';
import type { Slot } from './slot.ts';

const ATLAS = 2048;
const GROUND = 1024;

const VIS = /* glsl */ `
#define sat(x) clamp(x, 0., 1.)
uniform sampler2D uShadow;
uniform mat4 uShadowM;
uniform float uRev;
uniform vec3 uDir;
float tap(vec2 uv, float t) {
  float z = textureLod(uShadow, uv, 0.).r;
  return step(t, uRev > .5 ? 1. - z : z);
}
/** x = 可见度 × 权重, y = 权重。略微放宽到背面，朝下的面才有地平线那一圈光 */
vec2 seen(vec3 p, vec3 n) {
  float w = max(dot(n, uDir) + .32, 0.) * (.6 + uDir.y);
  vec3 q = (uShadowM * vec4(p + n * .06, 1.)).xyz;
  if (any(lessThan(q.xy, vec2(0.))) || any(greaterThan(q.xy, vec2(1.)))) return vec2(w);
  vec2 e = 1.1 / vec2(textureSize(uShadow, 0));
  float v = tap(q.xy + vec2(e.x, .4 * e.y), q.z) + tap(q.xy + vec2(-.4 * e.x, e.y), q.z);
  v += tap(q.xy - vec2(e.x, .4 * e.y), q.z) + tap(q.xy - vec2(-.4 * e.x, e.y), q.z);
  return vec2(v * .25 * w, w);
}
`;

const PART_VERT = /* glsl */ `
precision highp float;
uniform mat4 uObj;
in vec3 position;
in vec4 normal;
in vec2 lm;
out vec3 vPos;
out vec3 vN;
void main() {
  vPos = (uObj * vec4(position, 1.)).xyz;
  vN = mat3(uObj) * normal.xyz;
  gl_Position = vec4(lm * 2. - 1., 0., 1.);
}
`;
const PART_FRAG = /* glsl */ `
precision highp float;
${VIS}
in vec3 vPos;
in vec3 vN;
out vec4 outColor;
void main() { outColor = vec4(seen(vPos, normalize(vN)), 0., 1.); }
`;

const GROUND_FRAG = /* glsl */ `
precision highp float;
${VIS}
uniform sampler2D uHeight;
uniform float uFull;
in vec2 vUv;
out vec4 outColor;
float h(vec2 o) { return textureLod(uHeight, vUv + o, 0.).r; }
void main() {
  float e = .25 / FIELD_SPAN;
  vec3 p = vec3((vUv.x - .5) * FIELD_SPAN, h(vec2(0.)), (vUv.y - .5) * FIELD_SPAN);
  vec3 n = normalize(vec3(h(vec2(-e, 0.)) - h(vec2(e, 0.)), .5, h(vec2(0., -e)) - h(vec2(0., e))));
  vec2 s = seen(p, n);
  outColor = uFull > .5 ? vec4(0., 0., s.x, 1.) : vec4(s, 0., 1.);
}
`;

/** 展开图：除以权重，再把颜色往空白处扩几个像素，双线性采样不会读到黑边 */
const PART_DONE = /* glsl */ `
precision highp float;
uniform sampler2D uTex;
out vec4 outColor;
void main() {
  ivec2 p = ivec2(gl_FragCoord.xy);
  vec2 s = texelFetch(uTex, p, 0).rg;
  if (s.y < .01) {
    float w = 0.;
    vec2 acc = vec2(0.);
    for (int j = -3; j <= 3; j++) for (int i = -3; i <= 3; i++) {
      vec2 t = texelFetch(uTex, clamp(p + ivec2(i, j), ivec2(0), ivec2(${ATLAS - 1})), 0).rg;
      if (t.y < .01) continue;
      float k = 1. / float(i * i + j * j);
      acc += k * vec2(t.x / t.y, 1.);
    }
    s = acc.y > 0. ? acc : vec2(1.);
  }
  outColor = vec4(vec3(clamp(s.x / s.y, 0., 1.)), 1.);
}
`;
const GROUND_DONE = /* glsl */ `
precision highp float;
uniform sampler2D uTex;
uniform sampler2D uTrail;
in vec2 vUv;
out vec4 outColor;
void main() {
  vec3 s = texelFetch(uTex, ivec2(gl_FragCoord.xy), 0).rgb;
  vec2 open = clamp(s.rb / max(s.g, 1e-3), 0., 1.);
  outColor = vec4(textureLod(uTrail, vUv, 0.).r, open, 1.);
}
`;

/** 半球上均匀分布的方向，最低抬到 4° */
function directions(n: number): V3[] {
  return Array.from({ length: n }, (_, i) => {
    const y = 0.07 + 0.93 * ((i + 0.5) / n);
    const a = i * 2.399963;
    const r = Math.sqrt(1 - y * y);
    return [Math.cos(a) * r, y, Math.sin(a) * r];
  });
}

interface Baked {
  atlas: Texture;
  ground: Texture;
}

/** 每画完几个方向就让出一次主线程，载入画面不会卡住 */
export async function bakeSky(
  renderer: WebGLRenderer,
  blit: Blit,
  slot: Slot,
  shared: { height: Texture; trail: Texture; reversed: boolean; fieldSpan: string },
  count: number,
  onProgress: (k: number) => void,
): Promise<Baked> {
  const accum = (size: number) =>
    new WebGLRenderTarget(size, size, {
      type: HalfFloatType,
      depthBuffer: false,
      minFilter: NearestFilter,
      magFilter: NearestFilter,
    });
  const atlas = accum(ATLAS);
  const ground = accum(GROUND);
  const dir = u(new Vector3());
  const vis: Uniforms = {
    uShadow: u(slot.shadowMap.depthTexture as Texture),
    uShadowM: slot.u.uShadowM,
    uRev: u(shared.reversed ? 1 : 0),
    uDir: dir,
  };
  const defines = { FIELD_SPAN: shared.fieldSpan };
  const add = (m: RawShaderMaterial): RawShaderMaterial => {
    m.blending = AdditiveBlending;
    m.transparent = true;
    return m;
  };

  const camera = new PerspectiveCamera();
  const scenes = [new Scene(), new Scene()];
  const mats: RawShaderMaterial[] = [];
  for (const { geo, obj, full } of slot.bakeables()) {
    const m = add(
      material({
        name: 'bake-part',
        vert: PART_VERT,
        frag: PART_FRAG,
        uniforms: [vis, { uObj: obj ?? u(new Matrix4()) }],
        defines,
        side: 'both',
        depthTest: false,
        depthWrite: false,
      }),
    );
    mats.push(m);
    const o = new Mesh<BufferGeometry, RawShaderMaterial>(geo, m);
    o.frustumCulled = false;
    scenes[full ? 1 : 0].add(o);
  }
  const uFull = u(0);
  const groundMat = add(
    material({
      name: 'bake-ground',
      vert: SCREEN_VERT,
      frag: GROUND_FRAG,
      uniforms: [vis, { uHeight: u(shared.height), uFull }],
      defines,
      depthTest: false,
      depthWrite: false,
    }),
  );
  mats.push(groundMat);

  for (const t of [atlas, ground]) {
    renderer.setRenderTarget(t);
    renderer.clear(true, false, false);
  }
  const dirs = directions(count);
  for (let k = 0; k < dirs.length * 2; k++) {
    const full = k >= dirs.length;
    if (k % dirs.length === 0) slot.stage(full);
    const d = dirs[k % dirs.length];
    dir.value.set(...d);
    slot.aimShadow(d, shared.reversed);
    renderer.setRenderTarget(slot.shadowMap);
    renderer.clear(false, true, false);
    renderer.render(slot.casters, camera);
    renderer.setRenderTarget(atlas);
    renderer.render(scenes[full ? 1 : 0], camera);
    uFull.value = full ? 1 : 0;
    blit.run(groundMat, ground);
    if (k % 6 === 5) {
      onProgress((k + 1) / (dirs.length * 2));
      await new Promise((r) => requestAnimationFrame(r));
    }
  }

  const finish = (src: WebGLRenderTarget, frag: string, size: number, mips: boolean, own: Uniforms): Texture => {
    const out = new WebGLRenderTarget(size, size, {
      depthBuffer: false,
      generateMipmaps: mips,
      minFilter: mips ? LinearMipmapLinearFilter : LinearFilter,
      magFilter: LinearFilter,
    });
    const m = material({
      name: 'bake-done',
      vert: SCREEN_VERT,
      frag,
      uniforms: [{ uTex: u(src.texture) }, own],
      depthTest: false,
      depthWrite: false,
    });
    blit.run(m, out);
    m.dispose();
    src.dispose();
    return out.texture;
  };
  const result = {
    atlas: finish(atlas, PART_DONE, ATLAS, false, {}),
    ground: finish(ground, GROUND_DONE, GROUND, true, { uTrail: u(shared.trail) }),
  };
  for (const m of mats) m.dispose();
  return result;
}
