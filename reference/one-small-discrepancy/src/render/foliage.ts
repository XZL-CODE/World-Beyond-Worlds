/** 实例化的植被与碎石：枫叶、松针、草丛、石头。 */
import type { Instances } from '../world/island/scatter.ts';
import { Rng } from '../world/rng.ts';
import { EMIT, HEAD, LIGHT, PROJECT, SKY, SLOT, TRIPLANAR } from './glsl.ts';
import { ROCK_SURF } from './solid.ts';

interface Shape {
  pos: Float32Array;
  nrm: Float32Array;
  uv: Float32Array;
  idx: number[];
}

/** 五裂的枫叶，边长约 2，躺在 xz 平面 */
export function leafShape(): Shape {
  const lobes: [number, number][] = [
    [-2.35, 0.62],
    [-1.18, 0.92],
    [0, 1.12],
    [1.18, 0.92],
    [2.35, 0.62],
  ];
  const pos: number[] = [0, 0, -0.12];
  const uv: number[] = [0, 0];
  const push = (a: number, r: number, lift: number) => {
    pos.push(Math.sin(a) * r, lift, Math.cos(a) * r);
    uv.push(a, r);
  };
  // 裂片尖端与两片之间的凹口交替
  push(lobes[0][0] - 0.5, 0.32, 0.02);
  lobes.forEach(([a, r], i) => {
    push(a, r, -0.1);
    push(a + (i < 4 ? (lobes[i + 1][0] - a) / 2 : 0.5), 0.43, 0.03);
  });
  const idx: number[] = [];
  for (let i = 1; i < pos.length / 3 - 1; i++) idx.push(0, i, i + 1);
  return { pos: Float32Array.from(pos), nrm: up(pos.length / 3), uv: Float32Array.from(uv), idx };
}

const up = (n: number) => {
  const a = new Float32Array(n * 3);
  for (let i = 0; i < n; i++) a[i * 3 + 1] = 1;
  return a;
};

/** 一簇松针：朝上半球散开的细长三角。uv = [沿针 0..1, 随机] */
export function needleShape(blades: number): Shape {
  const rng = new Rng(31);
  const pos: number[] = [];
  const nrm: number[] = [];
  const uv: number[] = [];
  const idx: number[] = [];
  for (let i = 0; i < blades; i++) {
    const a = i * 2.39996 + rng.range(-0.2, 0.2);
    const e = 0.12 + 1.3 * ((i + 0.5) / blades);
    const d = [Math.cos(a) * Math.cos(e), Math.sin(e) * 0.8, Math.sin(a) * Math.cos(e)];
    const side = [-Math.sin(a), 0, Math.cos(a)];
    const w = 0.062;
    const l = rng.range(0.8, 1.15);
    const k = pos.length / 3;
    pos.push(side[0] * w, 0, side[2] * w, -side[0] * w, 0, -side[2] * w, d[0] * l, d[1] * l, d[2] * l);
    for (let j = 0; j < 3; j++) nrm.push(d[0] * 0.55, 0.75, d[2] * 0.55);
    const r = rng.next();
    uv.push(0, r, 0, r, 1, r);
    idx.push(k, k + 1, k + 2);
  }
  return { pos: Float32Array.from(pos), nrm: Float32Array.from(nrm), uv: Float32Array.from(uv), idx };
}

/** 一丛草：若干弯曲的叶片，每片两段 */
export function grassShape(blades: number): Shape {
  const rng = new Rng(77);
  const pos: number[] = [];
  const nrm: number[] = [];
  const uv: number[] = [];
  const idx: number[] = [];
  for (let i = 0; i < blades; i++) {
    const a = i * 2.39996 + rng.range(-0.4, 0.4);
    const r = 0.16 * Math.sqrt((i + 0.5) / blades);
    const o = [Math.cos(a) * r, 0, Math.sin(a) * r];
    const h = rng.range(0.6, 1.15);
    const out = rng.range(0.14, 0.46);
    const dir = [Math.cos(a), Math.sin(a)];
    const side = [-dir[1], dir[0]];
    const w = rng.range(0.028, 0.045);
    const k = pos.length / 3;
    const at = (t: number, s: number) => {
      const b = out * t * t;
      pos.push(o[0] + dir[0] * b + side[0] * s, h * t * (1 - 0.18 * t), o[2] + dir[1] * b + side[1] * s);
      nrm.push(dir[0] * 0.35, 0.94, dir[1] * 0.35);
      uv.push(t, i / blades);
    };
    at(0, w);
    at(0, -w);
    at(0.55, w * 0.8);
    at(0.55, -w * 0.8);
    at(1, 0);
    idx.push(k, k + 1, k + 2, k + 2, k + 1, k + 3, k + 2, k + 3, k + 4);
  }
  return { pos: Float32Array.from(pos), nrm: Float32Array.from(nrm), uv: Float32Array.from(uv), idx };
}

const COMMON = /* glsl */ `
uniform float uGrow;
uniform float uWind;
/** 随距离淡出的范围（本层米） */
uniform vec2 uFade;
/** 只画前几分之一时把每个实例放大补偿 */
uniform float uFat;
in vec3 position;
in vec4 normal;
in vec2 uv;
in vec4 instA;
in vec4 instB;
mat2 rot(float a) { float c = cos(a), s = sin(a); return mat2(c, -s, s, c); }
vec3 gust(vec3 p, float t) {
  float a = sin(p.x * .21 + p.z * .13 + t * 1.3) + .6 * sin(p.x * .53 - p.z * .37 + t * 2.1);
  return vec3(a * .8 + .5, 0., a * .35 + .15);
}
`;

/** 顶点变形，正式绘制与阴影共用 */
export const LEAF_PLACE = /* glsl */ `
${COMMON}
void place(out vec3 p, out vec3 n) {
  float k = smoothstep(instB.z, instB.z + .03, uGrow * .97);
  float flut = sin(uClock * (3. + instB.w * 4.) + instB.w * 50.) * (.12 + .3 * uWind);
  float pitch = instB.y + flut * FLUTTER;
  p = position * instA.w * uFat * k;
  n = normal.xyz;
  mat2 a = rot(pitch), b = rot(instB.x);
  p.yz = a * p.yz;
  n.yz = a * n.yz;
  p.xz = b * p.xz;
  n.xz = b * n.xz;
  p += instA.xyz + gust(instA.xyz, uClock) * uWind * .07 * FLUTTER;
}
`;

export const NEEDLE_PLACE = /* glsl */ `
${COMMON}
void place(out vec3 p, out vec3 n) {
  p = position * instA.w * uFat;
  n = normal.xyz;
  mat2 a = rot(instB.y), b = rot(instB.x);
  p.yz = a * p.yz;
  p.xz = b * p.xz;
  n.xz = b * n.xz;
  p += instA.xyz + gust(instA.xyz, uClock) * uWind * .05;
}
`;

export const GRASS_PLACE = /* glsl */ `
${COMMON}
void place(out vec3 p, out vec3 n) {
  float d = length(instA.xyz - uCam);
  float k = 1. - smoothstep(uFade.x, uFade.y, d + 9. * instB.w);
  p = position * vec3(1.15, 1., 1.15) * instA.w * k * (1. - .35 * uSnowV);
  n = normal.xyz;
  mat2 b = rot(instB.x);
  p.xz = b * p.xz;
  n.xz = b * n.xz;
  vec3 g = gust(instA.xyz, uClock + instB.w) * (.12 + uWind * .55);
  p.xz += g.xz * uv.x * uv.x * instA.w * .55;
  p.y -= dot(g.xz, g.xz) * uv.x * uv.x * instA.w * .1;
  p += instA.xyz;
}
`;

export const foliageVert = (place: string) => /* glsl */ `
${HEAD}
${SLOT}
${PROJECT}
uniform float uSnowV;
${place}
out vec3 vN;
out vec2 vUv;
out vec4 vA;
out vec4 vB;
out float vSky;
uniform sampler2D uGroundMap;
void main() {
  vec3 p, n;
  place(p, n);
  vSky = textureLod(uGroundMap, instA.xz / FIELD_SPAN + .5, 0.).g;
  vN = n;
  vUv = uv;
  vA = instA;
  vB = instB;
  project(p);
}
`;

export const foliageShadow = (place: string) => /* glsl */ `
#define sat(x) clamp(x, 0., 1.)
precision highp float;
uniform mat4 uLightVP;
uniform float uClock;
uniform float uSnowV;
uniform vec3 uCam;
${place}
void main() {
  vec3 p, n;
  place(p, n);
  gl_Position = uLightVP * vec4(p, 1.);
}
`;

export const FOLIAGE_FRAG = /* glsl */ `
${HEAD}
${SLOT}
${SKY}
${LIGHT}
${EMIT}
in vec3 vPos;
in vec3 vRel;
in vec3 vN;
in vec2 vUv;
in vec4 vA;
in vec4 vB;
in float vSky;
uniform vec3 uCrown;
void main() {
  if (uMirror > .5 && vPos.y < -.03) discard;
  float dn = length(vRel);
  vec3 v = -vRel / dn;
  vec3 n = normalize(vN);
  vec3 flatN = n;
  Surf s;
#if defined(LEAF)
  if (dot(n, v) < 0.) n = -n;
  // 朱红到橙，少数几片还带着黄绿
  vec3 deep = vec3(.42, .022, .010), hot = vec3(.70, .075, .016), gold = vec3(.72, .24, .035);
  float h = vB.w;
  vec3 c = mix(deep, hot, smoothstep(.05, .6, h));
  c = mix(c, gold, smoothstep(.8, 1., h) * .7);
  float vein = 1. - .3 * smoothstep(.06, .0, abs(fract(vUv.x / 1.18 + .5) - .5)) * step(.01, vUv.y);
  s.albedo = c * vein;
  vec3 out3 = normalize((vA.xyz - uCrown) * vec3(.6, 1.5, .6) + vec3(0., 1.2, 0.));
  s.n = normalize(mix(n, out3, FLUTTER > .5 ? .55 : .2));
  s.rough = .55;
  s.trans = .85;
  s.ao = FLUTTER > .5 ? mix(.38, 1., smoothstep(-1.2, 1.2, vA.y - uCrown.y + length(vA.xz - uCrown.xz) * .35)) : .9;
#elif defined(NEEDLE)
  s.albedo = mix(vec3(.012, .026, .014), vec3(.050, .082, .034), vUv.x) * vB.w * (.75 + .5 * vUv.y);
  s.n = n;
  s.rough = .7;
  s.trans = .3;
  s.ao = mix(.35, 1., vUv.x);
#else
  vec3 a = vec3(.034, .058, .014), b = vec3(.135, .150, .040), straw = vec3(.31, .245, .105);
  vec3 c = mix(a, b, vUv.x);
  c = mix(c, straw, sat(vB.z * 1.3 - .45) * (.35 + .65 * vUv.x));
  s.albedo = c * (.8 + .4 * vUv.y);
  s.n = n;
  s.rough = .75;
  s.trans = .55;
  s.ao = mix(.35, 1., vUv.x) * vSky;
#endif
#ifndef LEAF
  float sn = uSnow * smoothstep(.35, .9, vUv.x + (vB.w - .5) * .4) * .85;
  s.albedo = mix(s.albedo, vec3(.80, .84, .90), sn);
#else
  s.albedo = mix(s.albedo, vec3(.80, .84, .90), uSnow * .35 * step(.55, vB.w));
#endif
  emit(applyHaze(shade(s, vPos, v, normalize(mix(flatN, vec3(0., 1., 0.), .5))), vPos, vRel), dn);
}
`;

export const STONE_VERT = /* glsl */ `
${HEAD}
${SLOT}
${PROJECT}
in vec3 position;
in vec4 normal;
in vec4 instA;
in vec4 instB;
out vec3 vN;
out float vTone;
out float vSky;
uniform sampler2D uGroundMap;
void main() {
  vSky = textureLod(uGroundMap, instA.xz / FIELD_SPAN + .5, 0.).g;
  float c = cos(instB.x), s = sin(instB.x);
  mat2 r = mat2(c, -s, s, c);
  vec3 p = position * vec3(1., instB.y, 1.) * instA.w;
  vec3 n = normalize(normal.xyz / vec3(1., instB.y, 1.));
  p.xz = r * p.xz;
  n.xz = r * n.xz;
  vN = n;
  vTone = instB.z;
  project(p + instA.xyz);
}
`;

export const STONE_SHADOW = /* glsl */ `
precision highp float;
uniform mat4 uLightVP;
in vec3 position;
in vec4 instA;
in vec4 instB;
void main() {
  float c = cos(instB.x), s = sin(instB.x);
  vec3 p = position * vec3(1., instB.y, 1.) * instA.w;
  p.xz = mat2(c, -s, s, c) * p.xz;
  gl_Position = uLightVP * vec4(p + instA.xyz, 1.);
}
`;

export const STONE_FRAG = /* glsl */ `
${HEAD}
${SLOT}
${SKY}
${LIGHT}
${TRIPLANAR}
${EMIT}
${ROCK_SURF}
in vec3 vPos;
in vec3 vRel;
in vec3 vN;
in float vTone;
in float vSky;
void main() {
  if (uMirror > .5 && vPos.y < -.03) discard;
  float dn = length(vRel);
  vec3 v = -vRel / dn;
  vec3 n = normalize(vN);
  vec3 nn;
  float cav;
  vec3 c = rockSurf(vPos, n, dn / uK, nn, cav) * vTone * 1.12;
  Surf s = Surf(c, normalize(n + nn * .8), .85, 0., vSky * (.7 + .3 * n.y) * (.5 + .55 * cav), 0.);
  float wet = smoothstep(.5, -.05, vPos.y);
  s.albedo *= 1. - .45 * wet;
  s.rough = mix(s.rough, .22, wet * .85);
  s.albedo = snowOn(s.albedo, s.n, n, vPos, .05, s.rough);
  emit(applyHaze(shade(s, vPos, v, n), vPos, vRel), dn);
}
`;

/** 按形状编号拆分实例 */
export function splitStones(all: Instances, kinds: number): Instances[] {
  const out: number[][] = Array.from({ length: kinds }, () => []);
  for (let i = 0; i < all.count; i++) {
    const k = all.data[i * 8 + 7] | 0;
    for (let j = 0; j < 8; j++) out[k].push(all.data[i * 8 + j]);
  }
  return out.map((d) => ({ data: Float32Array.from(d), count: d.length / 8 }));
}
