/** 后期：景深、泛光、色调映射与印刷感。 */
import {
  HalfFloatType,
  LinearFilter,
  Vector2,
  Vector3,
  WebGLRenderTarget,
  type RawShaderMaterial,
  type Texture,
  type WebGLRenderer,
} from 'three';
import { Blit, SCREEN_VERT, material, u, type Uniforms } from './gpu.ts';
import type { Look } from './look.ts';

const LIB = /* glsl */ `
precision highp float;
in vec2 vUv;
layout(location = 0) out vec4 outColor;
#define sat(x) clamp(x, 0., 1.)
float luma(vec3 c) { return dot(c, vec3(.2126, .7152, .0722)); }
vec3 expand(vec3 c) { return c / max(1. - max(c.r, max(c.g, c.b)), 1e-4); }
`;

const HALVE = /* glsl */ `
${LIB}
uniform sampler2D uTex;
uniform vec2 uTexel;
void main() {
  vec3 sum = vec3(0.);
  float w = 0., coc = 0., pick = 0.;
  for (int i = 0; i < 4; i++) {
    vec2 o = vec2(i & 1, i >> 1) - .5;
    vec4 t = textureLod(uTex, vUv + o * uTexel, 0.);
    vec3 c = min(expand(t.rgb), vec3(48.));
    float k = 1. / (1. + luma(c));
    sum += c * k;
    w += k;
    float s = t.a * 2. - 1.;
    // 取离镜头最近的弥散圆，前景边缘才不会断
    if (i == 0 || s < pick) pick = s;
    coc += s * .25;
  }
  outColor = vec4(sum / w, pick < 0. ? pick : coc);
}
`;

/** 弥散圆查找表一格的边长（半分辨率像素）。半格要比 maxBlur 的上限再宽两个像素 */
const TILE = 32;

/** 每格记下其中最大的弥散圆 */
const REACH = /* glsl */ `
${LIB}
uniform sampler2D uTex;
void main() {
  ivec2 at = ivec2(gl_FragCoord.xy) * ${TILE};
  ivec2 top = textureSize(uTex, 0) - 1;
  float far = 0.;
  for (int y = 0; y < ${TILE}; y++) {
    for (int x = 0; x < ${TILE}; x++) far = max(far, abs(texelFetch(uTex, min(at + ivec2(x, y), top), 0).a));
  }
  outColor = vec4(far);
}
`;

/** 单趟散景：黄金角螺旋，近处的模糊可以盖到清晰处，远处的不行 */
const BOKEH = /* glsl */ `
${LIB}
uniform sampler2D uTex;
uniform sampler2D uReach;
uniform vec2 uTexel;
uniform float uMax;
/** 附近最大的弥散圆。半格的范围最多碰到四格 */
float reachAt(vec2 px) {
  ivec2 top = textureSize(uReach, 0) - 1;
  float far = 0.;
  for (int i = 0; i < 4; i++) {
    vec2 q = floor(px / ${TILE}. + vec2(i & 1, i >> 1) - .5);
    far = max(far, texelFetch(uReach, clamp(ivec2(q), ivec2(0), top), 0).r);
  }
  return far * uMax;
}
void main() {
  vec4 mid = textureLod(uTex, vUv, 0.);
  float size = abs(mid.a) * uMax;
  vec3 col = mid.rgb;
  float tot = 1., spread = size;
  float r = .9;
  float a = 0.;
  // 再往外的采样权重都是零，对上焦的画面几乎不花时间
  float rim = min(uMax, reachAt(gl_FragCoord.xy) + .6);
  // 圈距再大，星星、小窗这样的亮点就会印出采样点自己的图案
  for (int i = 0; i < 160; i++) {
    if (r > rim) break;
    a += 2.39996323;
    vec4 t = textureLod(uTex, vUv + vec2(cos(a), sin(a)) * uTexel * r, 0.);
    float s = abs(t.a) * uMax;
    if (t.a > mid.a) s = min(s, size * 1.6);
    float m = smoothstep(r - .6, r + .6, s);
    float k = m * (1. + .25 * luma(min(t.rgb, vec3(8.))));
    col += mix(col / tot, t.rgb, m);
    tot += 1.;
    if (t.a < 0.) spread = max(spread, s * m);
    r += .55 / r;
  }
  outColor = vec4(col / tot, spread);
}
`;

const DOWN = /* glsl */ `
${LIB}
uniform sampler2D uTex;
uniform vec2 uTexel;
void main() {
  vec4 a = vec4(-1., 1., -.5, .5);
  #define T(x, y) min(textureLod(uTex, vUv + vec2(x, y) * uTexel * 2., 0.).rgb, vec3(60.))
  vec3 c = T(0., 0.) * .125;
  c += (T(-1., -1.) + T(1., -1.) + T(-1., 1.) + T(1., 1.)) * .03125;
  c += (T(0., -1.) + T(0., 1.) + T(-1., 0.) + T(1., 0.)) * .0625;
  c += (T(-.5, -.5) + T(.5, -.5) + T(-.5, .5) + T(.5, .5)) * .125;
  outColor = vec4(c, 1.);
}
`;

const UP = /* glsl */ `
${LIB}
uniform sampler2D uTex;
uniform sampler2D uAdd;
uniform vec2 uTexel;
uniform float uSpread;
void main() {
  vec3 c = vec3(0.);
  for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
    float w = (2. - abs(float(x))) * (2. - abs(float(y))) / 16.;
    c += w * textureLod(uAdd, vUv + vec2(x, y) * uTexel, 0.).rgb;
  }
  outColor = vec4(mix(textureLod(uTex, vUv, 0.).rgb, c, uSpread), 1.);
}
`;

const FINAL = /* glsl */ `
${LIB}
uniform sampler2D uScene;
uniform sampler2D uSoft;
uniform sampler2D uGlowTex;
uniform sampler2D uNoise;
uniform vec2 uRes;
uniform float uFrame;
uniform float uExposure;
uniform float uBloom;
uniform float uSaturation;
uniform vec3 uShade;
uniform vec3 uTint;
uniform float uMax;
/** 开场从纸白里显影 0..1 */
uniform float uDevelop;
/** 穿过玻璃瞬间的光学扰动 */
uniform float uPass;
uniform float uGrain;

/** Uchimura 曲线：趾部和肩部都柔和，中段保持线性 */
vec3 filmic(vec3 x) {
  const float P = 1., a = 1.16, m = .19, l = .36, c = 1.36;
  float l0 = (P - m) * l / a;
  float S0 = m + l0, S1 = m + a * l0;
  float C2 = a * P / (P - S1);
  vec3 w0 = 1. - smoothstep(vec3(0.), vec3(m), x);
  vec3 w2 = step(vec3(m + l0), x);
  vec3 w1 = 1. - w0 - w2;
  vec3 T = m * pow(max(x, 0.) / m, vec3(c));
  vec3 L = m + a * (x - m);
  vec3 S = P - (P - S1) * exp(-C2 * (x - S0) / P);
  return T * w0 + L * w1 + S * w2;
}
float hash(vec2 p) {
  vec3 q = fract(vec3(p.xyx) * .1031);
  q += dot(q, q.yzx + 33.33);
  return fract((q.x + q.y) * q.z);
}
/** 模糊画面只有一半分辨率，放大时四次双线性取样合成 3x3 的帐篷形滤波 */
vec4 softAt(vec2 uv) {
  vec2 h = 1. / uRes;
  vec4 a = textureLod(uSoft, uv + h, 0.) + textureLod(uSoft, uv - h, 0.);
  h.y = -h.y;
  return .25 * (a + textureLod(uSoft, uv + h, 0.) + textureLod(uSoft, uv - h, 0.));
}
void main() {
  vec2 q = vUv - .5;
  float r2 = dot(q, q);
  // 像隔着一层流动的水：几圈缓坡，不打碎画面
  float inner = 1. - smoothstep(.25, .5, max(abs(q.x), abs(q.y)));
  vec2 uv = vUv + q * uPass * (.035 * sin(r2 * 22. - uPass * 7.) + .05) * inner;
  float ab = (.0003 + .0048 * uPass) * r2 * 4.;
  vec4 t = textureLod(uScene, uv, 0.);
  vec3 sharp = expand(t.rgb);
  if (ab > .0001) {
    sharp.r = expand(textureLod(uScene, uv + q * ab, 0.).rgb).r;
    sharp.b = expand(textureLod(uScene, uv - q * ab, 0.).rgb).b;
  }
  vec4 soft = softAt(uv);
  float own = abs(t.a * 2. - 1.) * uMax;
  vec3 col = mix(sharp, soft.rgb, smoothstep(.35, 1.25, max(own, soft.a)));
  vec3 glow = textureLod(uGlowTex, uv, 0.).rgb;
  col = mix(col, glow, uBloom);

  col *= uExposure * (1. - r2 * .52);
  col = max(col, 0.);
  // 一半按通道、一半按亮度映射，亮部褪色但不变色相；特别亮的（日轮、灯）直接烧成白
  vec3 per = filmic(col);
  float L = max(col.r, max(col.g, col.b)) + 1e-5;
  vec3 hue = col / L * filmic(vec3(L)).r;
  vec3 c = mix(per, hue, .5 / (1. + .1 * L * L));
  float y = luma(c);
  c = mix(vec3(y), c, uSaturation);
  c *= mix(uShade, uTint, smoothstep(.02, .75, y));
  // 纸底：最深的黑也带一点墨青，最亮处是纸的暖白
  c = c * vec3(.985, .975, .95) + vec3(.0075, .0095, .0125) * (1. - y);

  c = pow(sat(c), vec3(1. / 2.2));
  // 木版的木纹与水印般的颗粒，暗部更明显
  vec2 px = vUv * uRes;
  float g = hash(px + fract(uFrame * .618) * 311.) + hash(px * 1.31 + 71. + fract(uFrame * .618) * 173.) - 1.;
  c += g * uGrain * (.55 + .45 * (1. - y));
  float paper = textureLod(uNoise, px / 900., 0.).g - .5;
  c *= 1. + paper * .018;
  float dev = smoothstep(0., 1., uDevelop * 1.7 - .7 * (1. - y) - .25 * textureLod(uNoise, vUv * 1.3, 0.).r);
  c = mix(vec3(.914, .894, .847), c, dev);
  outColor = vec4(c + (hash(px + 9.) - .5) / 255., 1.);
}
`;

export class Post {
  private half: WebGLRenderTarget | null = null;
  private reach: WebGLRenderTarget | null = null;
  private soft: WebGLRenderTarget | null = null;
  private downs: WebGLRenderTarget[] = [];
  private ups: WebGLRenderTarget[] = [];
  private readonly mats: Record<'halve' | 'reach' | 'bokeh' | 'down' | 'up' | 'final', RawShaderMaterial>;
  private readonly blit: Blit;
  private readonly renderer: WebGLRenderer;
  /** 半分辨率下最大弥散半径（像素） */
  maxBlur = 9;

  constructor(renderer: WebGLRenderer, blit: Blit, noise: Texture) {
    this.renderer = renderer;
    this.blit = blit;
    const make = (name: string, frag: string, own: Uniforms): RawShaderMaterial =>
      material({ name, vert: SCREEN_VERT, frag, uniforms: [own], depthTest: false, depthWrite: false });
    const io = () => ({ uTex: u(null), uTexel: u(new Vector2()) });
    this.mats = {
      halve: make('halve', HALVE, io()),
      reach: make('reach', REACH, io()),
      bokeh: make('bokeh', BOKEH, { ...io(), uReach: u(null), uMax: u(9) }),
      down: make('down', DOWN, io()),
      up: make('up', UP, { ...io(), uAdd: u(null), uSpread: u(0.5) }),
      final: make('final', FINAL, {
        uScene: u(null),
        uSoft: u(null),
        uGlowTex: u(null),
        uNoise: u(noise),
        uRes: u(new Vector2()),
        uFrame: u(0),
        uExposure: u(1),
        uBloom: u(0.05),
        uSaturation: u(1),
        uShade: u(new Vector3(1, 1, 1)),
        uTint: u(new Vector3(1, 1, 1)),
        uMax: u(9),
        uDevelop: u(1),
        uPass: u(0),
        uGrain: u(0.016),
      }),
    };
  }

  resize(w: number, h: number): void {
    for (const t of [this.half, this.reach, this.soft, ...this.downs, ...this.ups]) t?.dispose();
    const rt = (x: number, y: number) =>
      new WebGLRenderTarget(Math.max(1, x), Math.max(1, y), {
        type: HalfFloatType,
        depthBuffer: false,
        minFilter: LinearFilter,
        magFilter: LinearFilter,
      });
    const hw = w >> 1;
    const hh = h >> 1;
    this.half = rt(hw, hh);
    this.reach = rt(Math.ceil(hw / TILE), Math.ceil(hh / TILE));
    this.soft = rt(hw, hh);
    this.downs = [];
    this.ups = [];
    for (let i = 1; i <= 6; i++) {
      this.downs.push(rt(hw >> i, hh >> i));
      if (i < 6) this.ups.push(rt(hw >> i, hh >> i));
    }
    this.maxBlur = Math.min(13, Math.max(5, hh / 74));
  }

  private pass(m: RawShaderMaterial, src: WebGLRenderTarget, dst: WebGLRenderTarget): void {
    m.uniforms.uTex.value = src.texture;
    m.uniforms.uTexel.value.set(1 / src.width, 1 / src.height);
    this.blit.run(m, dst);
  }

  run(scene: WebGLRenderTarget, look: Look, o: { frame: number; develop: number; pass: number }): void {
    const { half, reach, soft, downs, ups, mats } = this;
    if (!half || !reach || !soft) return;
    this.pass(mats.halve, scene, half);
    this.pass(mats.reach, half, reach);
    mats.bokeh.uniforms.uReach.value = reach.texture;
    mats.bokeh.uniforms.uMax.value = this.maxBlur;
    this.pass(mats.bokeh, half, soft);
    this.pass(mats.down, soft, downs[0]);
    for (let i = 1; i < downs.length; i++) this.pass(mats.down, downs[i - 1], downs[i]);
    let low = downs[downs.length - 1];
    for (let i = downs.length - 2; i >= 0; i--) {
      mats.up.uniforms.uAdd.value = low.texture;
      mats.up.uniforms.uSpread.value = 0.62;
      mats.up.uniforms.uTexel.value.set(1 / low.width, 1 / low.height);
      mats.up.uniforms.uTex.value = downs[i].texture;
      this.blit.run(mats.up, ups[i]);
      low = ups[i];
    }
    const f = mats.final.uniforms;
    f.uScene.value = scene.texture;
    f.uSoft.value = soft.texture;
    f.uGlowTex.value = low.texture;
    this.renderer.getDrawingBufferSize(f.uRes.value);
    f.uFrame.value = o.frame;
    f.uExposure.value = look.exposure;
    f.uBloom.value = look.bloom;
    f.uSaturation.value = look.saturation;
    f.uShade.value.set(...look.shade);
    f.uTint.value.set(...look.tint);
    f.uMax.value = this.maxBlur;
    f.uDevelop.value = o.develop;
    f.uPass.value = o.pass;
    this.blit.run(mats.final, null);
  }
}
