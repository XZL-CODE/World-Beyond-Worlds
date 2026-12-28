/** 天空底图、灯塔光柱、光晕、雪、炊烟、海鸥。 */
import { BufferAttribute, BufferGeometry, InstancedBufferAttribute, InstancedBufferGeometry } from 'three';
import { Rng } from '../world/rng.ts';
import { EMIT, HEAD, LIGHT, PROJECT, SKY, SLOT } from './glsl.ts';

export const BACK_VERT = /* glsl */ `
in vec3 position;
out vec2 vNdc;
uniform float uRev;
void main() {
  vNdc = position.xy;
  gl_Position = vec4(position.xy, uRev > .5 ? 0. : 1., 1.);
}
`;

/** 天空：渐变、日月、星，最后盖上云 */
export const BACK_FRAG = /* glsl */ `
#define DOME_R 80.
${HEAD}
uniform vec3 uCam;
uniform float uK;
uniform float uGiant;
${SKY}
${EMIT}
uniform mat3 uRays;
uniform float uStars;
uniform vec4 uMoon;
in vec2 vNdc;

float starLayer(vec3 d, float s, float keep, out float hue) {
  vec3 k = abs(d);
  vec3 q = d;
  float face = 0.;
  if (k.x > k.y && k.x > k.z) { q = d.yzx / k.x; face = sign(d.x); }
  else if (k.y > k.z) { q = d.xzy / k.y; face = 2. * sign(d.y); }
  else { q = d.xyz / k.z; face = 3. * sign(d.z); }
  vec2 uv = q.xy * s + face * 31.7;
  vec2 c = floor(uv);
  vec2 r = hash22(c);
  float m = hash12(c + 3.1);
  hue = r.x;
  // 一个像素有多宽。不能用屏幕导数：立方体的面与面交界处坐标会跳，星星被拉成一道线
  float near = max(k.x, max(k.y, k.z));
  float px = uPx * (uMirror > .5 ? 2. : 1.) * s / (near * sqrt(near));
  vec2 o = fract(uv) - .5 - (r - .5) * .7;
  // 亮的只有寥寥几颗，绝大多数刚刚看得见
  float mag = pow(sat((m - keep) / (1. - keep)), 7.);
  float rad = px * (.5 + 1.1 * mag);
  float wink = .8 + .2 * sin(uFrame * .11 + r.y * 90.);
  return step(keep, m) * (mag * .96 + .04) * wink * smoothstep(rad * 1.6, rad * .2, length(o));
}

void main() {
  vec3 d = normalize(uRays * vec3(vNdc, 1.));
  vec3 up = d;
  up.y = abs(up.y);
  vec3 c = skyBase(up, 1.);
  float s = dot(d, uSunDir);
  // 日轮与近旁的光晕
  float off = acos(clamp(s, -1., 1.)) / .0125;
  c += uSunCol * (1. - uMoon.w) * (smoothstep(1.06, .94, off) * 60. + .9 / (1. + off * off * .35) + .22 * exp(-off * .06));
  if (uStars > .001) {
    float h1, h2;
    float a = starLayer(d, 21., .86, h1) * 5.;
    float b = starLayer(d, 70., .74, h2) * 1.6;
    float band = textureLod(uNoise, d.xz / (abs(d.y) + .6) * .35, 0.).r;
    float milky = exp(-pow(dot(d, normalize(vec3(.62, .28, -.73))) * 3.1, 2.));
    // 微浪把星光揉散了，倒影里只剩很淡的一点；对焦在近处时星光摊成小圆，补亮一些才不会整片消失
    float dim = uMirror > .5 ? .2 : 1. + .6 * uLens.y;
    vec3 big = mix(vec3(.72, .84, 1.), vec3(1., .86, .7), h1) * a;
    vec3 small = mix(vec3(.75, .86, 1.), vec3(1., .9, .8), h2) * b * .75;
    c += uStars * dim * (big + small) * smoothstep(0., .22, d.y);
    c += uStars * vec3(.052, .060, .082) * milky * smoothstep(.25, .85, band) * smoothstep(.02, .3, d.y);
  }
  // 月亮
  if (uMoon.w > .001) {
    vec3 m = uMoon.xyz;
    float md = dot(d, m);
    vec3 e1 = normalize(cross(m, vec3(0., 1., 0.)));
    vec2 q = vec2(dot(d, e1), dot(d, cross(e1, m))) / .021;
    float r = length(q);
    if (md > 0. && r < 1.3) {
      float mare = textureLod(uNoise, q * .11 + .37, 0.).r * .7 + textureLod(uNoise, q * .29, 0.).g * .3;
      float limb = sqrt(max(1. - r * r, 0.));
      float ph = smoothstep(-.25, .5, dot(vec3(q, limb), normalize(vec3(-.55, .25, .8))));
      vec3 face = vec3(1., .97, .9) * (.35 + .9 * smoothstep(.72, .32, mare)) * ph * 2.6;
      c = mix(c, face + c * .3, smoothstep(1.02, .98, r) * uMoon.w);
    }
    c += vec3(.36, .42, .52) * uMoon.w * (pow(max(md, 0.), 900.) * .35 + pow(max(md, 0.), 60.) * .06);
  }
  vec4 cl = pano(up, 0.);
  c = c * cl.a + cl.rgb;
  emit(c, 1e6);
}
`;

/** 三层世界的灯塔光柱，逐像素求视线与光轴的最近点，不需要步进 */
export const BEAM_FRAG = /* glsl */ `
${HEAD}
uniform mat3 uRays;
uniform mat3 uView;
uniform sampler2D uDepth;
uniform vec3 uLampRel[3];
uniform vec4 uLampBeam[3];
uniform float uLampK[3];
uniform vec3 uBeamTint;
uniform float uAir;
in vec2 vNdc;
layout(location = 0) out vec4 outColor;

float beam(vec3 rd, float tMax, vec3 o, vec3 b, float K) {
  // 视线 t*rd 与光轴 o + s*b
  float rb = dot(rd, b), ro = dot(rd, o), bo = dot(b, o);
  float den = 1. - rb * rb;
  if (den < 1e-5) return 0.;
  float t = (ro - rb * bo) / den;
  float s = rb * t - bo;
  s = max(s, 0.);
  t = max(dot(o + b * s, rd), 0.);
  float dist = length(o + b * s - rd * t) / K;
  float L = s / K;
  float r = .42 + L * .034;
  float g = exp(-dist * dist / (r * r) * 1.6);
  float sinG = sqrt(den);
  float cut = smoothstep(-1., 1., (tMax - t) / K / (r / max(sinG, .08)));
  float len = r / max(sinG, .06);
  float phase = .55 + 1.9 * pow(sat(-rb * .5 + .5), 6.) + .35 * pow(sat(rb * .5 + .5), 4.);
  return g * len / (r * r * 26. + .8) * exp(-L * .006) * cut * phase * step(1e-4, s);
}

void main() {
  vec3 dir = uRays * vec3(vNdc, 1.);
  float z = linDist(texture(uDepth, vNdc * .5 + .5).r);
  float k = length(dir);
  float tMax = z * k;
  vec3 rd = dir / k;
  float sum = 0.;
  for (int i = 0; i < 3; i++) {
    if (uLampBeam[i].w < .001) continue;
    sum += uLampBeam[i].w * beam(rd, tMax, uLampRel[i], uLampBeam[i].xyz, uLampK[i]);
    sum += uLampBeam[i].w * beam(rd, tMax, uLampRel[i], uLampBeam[i].xyz * vec3(-1., 1., -1.), uLampK[i]);
  }
  vec3 s = squeeze(uBeamTint * sum * uAir);
  outColor = vec4(s, max(s.r, max(s.g, s.b)));
}
`;

/** 面向镜头的光晕。instA = 位置 + 半径，instB = 颜色 + 种类；第 4 种是访客的光，位置跟着目光走 */
export const GLOW_VERT = /* glsl */ `
${HEAD}
${SLOT}
in vec3 position;
in vec4 instA;
in vec4 instB;
uniform sampler2D uDepth;
uniform vec4 uLampAmt;
uniform vec4 uYou;
uniform mat3 uView;
out vec2 vQ;
flat out vec3 vTint;
void main() {
  float kind = instB.w;
  bool you = kind > 3.5;
  vec3 rel = ((you ? uYou.xyz : instA.xyz) - uCam) * uK;
  float amt = kind < .5 ? uLampAmt.x : kind < 1.5 ? uLampAmt.y : kind < 2.5 ? uLampAmt.z : you ? uYou.w : uLampAmt.w;
  vec4 c = uVP * vec4(rel, 1.);
  float seen = 0.;
  if (c.w > 0.) {
    for (int i = 0; i < 9; i++) {
      vec2 o = vec2(float(i % 3) - 1., float(i / 3) - 1.) * 2.5 / uRes;
      vec2 uv = c.xy / c.w * .5 + .5 + o;
      if (any(lessThan(uv, vec2(0.))) || any(greaterThan(uv, vec2(1.)))) continue;
      float z = linDist(textureLod(uDepth, uv, 0.).r);
      seen += step(c.w - instA.w * .12 * uK, z) / 9.;
    }
  }
  // 远处的灯在屏幕上至少占几个像素，亮度相应降低
  float r = instA.w * uK;
  // 隔着玻璃看球里时，访客的光放大一些，不然混在灯笼里找不到
  if (you && uK < .5) r *= 2.6;
  float least = c.w * uPx * 5.;
  float R = max(r, least);
  vTint = instB.rgb * amt * seen * (r * r) / (R * R) * 1.6;
  vQ = position.xy;
  vec3 off = (transpose(uView) * vec3(position.xy, 0.)) * R;
  gl_Position = amt * seen < .002 ? vec4(2., 2., 2., 1.) : uVP * vec4(rel + off, 1.);
}
`;
export const GLOW_SPRITE_FRAG = /* glsl */ `
precision highp float;
in vec2 vQ;
flat in vec3 vTint;
layout(location = 0) out vec4 outColor;
void main() {
  float r = length(vQ);
  if (r > 1.) discard;
  float g = (exp(-r * r * 9.) * .55 + .045 / (r * r + .05)) * (1. - r) * (1. - r);
  vec3 c = vTint * g;
  float m = max(c.r, max(c.g, c.b));
  c /= 1. + m;
  outColor = vec4(c, max(c.r, max(c.g, c.b)));
}
`;

export function quadGeometry(): InstancedBufferGeometry {
  const g = new InstancedBufferGeometry();
  g.setAttribute('position', new BufferAttribute(new Float32Array([-1, -1, 0, 1, -1, 0, 1, 1, 0, -1, 1, 0]), 3));
  g.setIndex([0, 1, 2, 0, 2, 3]);
  return g;
}

/** 雪：以镜头为中心的盒子里循环飘落，只在本层玻璃罩内可见 */
export function snowGeometry(n: number): BufferGeometry {
  const rng = new Rng(909);
  const g = quadGeometry();
  const a = new Float32Array(n * 4);
  for (let i = 0; i < a.length; i++) a[i] = rng.next();
  g.setAttribute('instA', new InstancedBufferAttribute(a, 4));
  g.instanceCount = n;
  return g;
}

export const SNOW_VERT = /* glsl */ `
${HEAD}
${SLOT}
in vec3 position;
in vec4 instA;
uniform mat3 uView;
uniform float uFall;
uniform float uWind;
/** 盒子边长 */
uniform float uBox;
out vec2 vQ;
out float vA;
void main() {
  vec3 p = instA.xyz * uBox;
  float sp = .75 + .6 * instA.w;
  p += vec3(uClock * (.25 + uWind * 1.4), -uClock * sp, uClock * .18);
  p += .35 * vec3(sin(uClock * .9 + instA.w * 40.), 0., cos(uClock * .7 + instA.x * 40.));
  p = mod(p - uCam + uBox * .5, uBox) - uBox * .5;
  float d = length(p);
  vec3 w = p + uCam;
  float r = (.011 + .012 * instA.w) * uBox / 26.;
  float least = d * uPx * 1.1;
  float R = max(r, least);
  vA = uFall * min(1., (r * r) / (R * R) * 1.6) * smoothstep(uBox * .5, uBox * .32, d) * smoothstep(.12, .6, d);
  vA *= step(.02, w.y) * step(dot(w, w), 78. * 78.) * step(instA.y * .999, uFall * 1.2);
  vQ = position.xy;
  gl_Position = vA < .004 ? vec4(2., 2., 2., 1.) : uVP * vec4((p + transpose(uView) * vec3(position.xy, 0.) * R) * uK, 1.);
}
`;
export const SNOW_FRAG = /* glsl */ `
${HEAD}
uniform vec3 uAmbUp;
uniform vec3 uAmbSide;
uniform vec3 uSunCol;
in vec2 vQ;
in float vA;
layout(location = 0) out vec4 outColor;
void main() {
  float r = dot(vQ, vQ);
  float a = smoothstep(1., .2, r) * vA * .85;
  vec3 c = squeeze((uAmbUp + uAmbSide + uSunCol * .35) / PI * 1.5);
  outColor = vec4(c * a, a);
}
`;

/** 一团团的雾气，炊烟和鲸的喷气都用它。instA = 序号 0..1 与三个随机数 */
export function puffGeometry(n: number): BufferGeometry {
  const rng = new Rng(414);
  const g = quadGeometry();
  const a = new Float32Array(n * 4);
  for (let i = 0; i < n; i++) a.set([i / n, rng.next(), rng.next(), rng.next()], i * 4);
  g.setAttribute('instA', new InstancedBufferAttribute(a, 4));
  g.instanceCount = n;
  return g;
}
/** 白屋烟囱的炊烟 */
export const SMOKE_VERT = /* glsl */ `
${HEAD}
${SLOT}
in vec3 position;
in vec4 instA;
uniform mat3 uView;
uniform vec3 uFrom;
uniform float uGrow;
uniform float uWind;
out vec2 vQ;
out float vA;
out vec3 vPos;
out vec3 vRel;
void main() {
  float t = fract(instA.x + uClock * .045);
  float age = t * 13.;
  vec3 p = uFrom + vec3(.35 + uWind * 1.1, .52 - uWind * .22, .12) * age;
  p += vec3(sin(age * .9 + instA.y * 6.), sin(age * .7 + instA.z * 5.), cos(age * .8 + instA.w * 6.)) * .055 * age;
  float r = .10 + .115 * age;
  vA = smoothstep(0., .04, t) * pow(1. - t, 1.7) * .30 * smoothstep(.95, 1., uGrow);
  float c = cos(instA.y * 6.28 + age * .2), s = sin(instA.y * 6.28 + age * .2);
  vQ = position.xy;
  vPos = p;
  vRel = (p - uCam) * uK;
  vec3 card = transpose(uView) * vec3(mat2(c, -s, s, c) * position.xy, 0.);
  gl_Position = vA < .004 ? vec4(2., 2., 2., 1.) : uVP * vec4(vRel + card * r * uK, 1.);
}
`;
export const SMOKE_FRAG = /* glsl */ `
${HEAD}
${SLOT}
${SKY}
${LIGHT}
in vec2 vQ;
in float vA;
in vec3 vPos;
in vec3 vRel;
layout(location = 0) out vec4 outColor;
void main() {
  float r = dot(vQ, vQ);
  float n = texture(uNoise, vQ * .12 + vPos.xy * .02).r;
  float a = smoothstep(1., .0, r + (n - .5) * 1.3) * vA;
  // 迎着光看，水汽自己会亮
  float toSun = pow(sat(dot(normalize(vRel), uSunDir)), 5.);
  vec3 c = PUFF_TINT * (ambient(vec3(0., 1., 0.)) + uSunCol * (.45 + 1.6 * toSun)) / PI;
  c = squeeze(applyHaze(c, vPos, vRel));
  outColor = vec4(c * a, a);
}
`;

/** 鲸喷出的水汽：猛地冲上去，被空气拖住，再随风散开 */
export const SPOUT_VERT = /* glsl */ `
${HEAD}
${SLOT}
in vec3 position;
in vec4 instA;
uniform mat3 uView;
/** 喷气孔的位置，喷出后过了几秒（负数 = 不画） */
uniform vec4 uBlow;
uniform float uWind;
out vec2 vQ;
out float vA;
out vec3 vPos;
out vec3 vRel;
void main() {
  // 一口气喷大半秒；先喷出的飞得最高，后面的跟不上，拉成一根柱子
  float t = uBlow.w - instA.x * .7;
  float k = t / (2.2 + 1.8 * instA.w);
  bool on = uBlow.w >= 0. && t > 0. && k < 1.;
  float rise = (1. - exp(-2.4 * t)) / 2.4;
  vec2 fan = (instA.yz - .5) * (1.1 + 1.4 * instA.w);
  vec3 v = vec3(fan.x, mix(8.8, .9, instA.x) * (.85 + .3 * instA.w), fan.y);
  vec3 p = uBlow.xyz + v * rise + vec3(.25 + uWind * 1.3, -.14 * t, .12) * t;
  float r = .07 + .55 * (1. - exp(-1.5 * t)) + .12 * t;
  // 刚喷出时很窄，一团团叠在一起会糊成一个白球，所以先淡后浓
  vA = on ? smoothstep(0., .5, t) * pow(1. - k, 1.6) * (.2 + .2 * instA.z) : 0.;
  float c = cos(instA.y * 6.28 + t * .5), s = sin(instA.y * 6.28 + t * .5);
  vQ = position.xy;
  vPos = p;
  vRel = (p - uCam) * uK;
  vec3 card = transpose(uView) * vec3(mat2(c, -s, s, c) * position.xy, 0.);
  gl_Position = vA < .004 ? vec4(2., 2., 2., 1.) : uVP * vec4(vRel + card * r * uK, 1.);
}
`;

/** 海鸥：两片翅膀，绕着各自的圈飞。instA = 圈心 + 半径，instB = 相位、角速度、尺寸、滑翔 */
export function gullGeometry(): { geometry: InstancedBufferGeometry; count: number } {
  const g = new InstancedBufferGeometry();
  const wing = (s: number): number[] => [
    0,
    0,
    0.13,
    0,
    0,
    -0.12,
    s * 0.34,
    0,
    0.1,
    s * 0.34,
    0,
    -0.07,
    s * 0.86,
    0,
    -0.1,
  ];
  const pos = [...wing(1), ...wing(-1), 0, 0.02, 0.3, 0.055, 0, 0.06, -0.055, 0, 0.06, 0.05, 0, -0.3, -0.05, 0, -0.3];
  const idx = [0, 1, 2, 2, 1, 3, 2, 3, 4, 5, 7, 6, 7, 8, 6, 7, 9, 8, 10, 12, 11, 11, 12, 13, 12, 14, 13];
  g.setAttribute('position', new BufferAttribute(Float32Array.from(pos), 3));
  g.setIndex(idx);
  const rng = new Rng(52);
  const rows: [number, number, number, number][] = [
    [-9.5, 25, -34, 9],
    [-9.5, 27, -34, 12],
    [-9.5, 23.5, -33, 7],
    [13, 24, -6, 13],
    [15, 21, -4, 10],
    [6, 8.5, 48, 6],
    [2, 10, 46, 9],
    [-44, 14, 29, 8],
    [-44, 12.5, 30, 6],
    [-18, 12, 6, 14],
    [-15, 15, 4, 11],
  ];
  const a = new Float32Array(rows.length * 4);
  const b = new Float32Array(rows.length * 4);
  rows.forEach((r, i) => {
    a.set(r, i * 4);
    const w = ((rng.next() > 0.3 ? 1 : -1) * rng.range(3.6, 5.2)) / r[3];
    b.set([rng.range(0, 6.28), w, rng.range(0.62, 0.85), rng.next()], i * 4);
  });
  g.setAttribute('instA', new InstancedBufferAttribute(a, 4));
  g.setAttribute('instB', new InstancedBufferAttribute(b, 4));
  g.instanceCount = rows.length;
  return { geometry: g, count: rows.length };
}

export const GULL_VERT = /* glsl */ `
${HEAD}
${SLOT}
${PROJECT}
in vec3 position;
in vec4 instA;
in vec4 instB;
out vec3 vN;
out float vSpan;
void main() {
  float a = instB.x + uClock * instB.y;
  float flap = sin(uClock * 7. + instB.x * 9.) * smoothstep(.1, .8, sin(uClock * .37 + instB.w * 20.));
  vec3 p = position;
  float x = abs(p.x);
  float lift = .16 + .55 * flap;
  p.y += lift * x - (.35 + .5 * max(flap, 0.)) * max(x - .34, 0.);
  vec3 n = normalize(vec3(-sign(p.x) * lift * step(.02, x), 1., 0.));
  float s = sign(instB.y);
  // 前进方向是圆周切线，向圈内侧倾斜
  float bank = -s * .38;
  mat2 b = mat2(cos(bank), sin(bank), -sin(bank), cos(bank));
  p.xy = b * p.xy;
  n.xy = b * n.xy;
  float yaw = a + (s > 0. ? 0. : PI);
  mat2 r = mat2(cos(yaw), -sin(yaw), sin(yaw), cos(yaw));
  p.xz = r * p.xz;
  n.xz = r * n.xz;
  vec3 c = instA.xyz + vec3(cos(a), 0., sin(a)) * instA.w;
  c.y += sin(uClock * .31 + instB.x) * .9;
  vN = n;
  vSpan = x;
  project(c + p * instB.z);
}
`;
export const GULL_FRAG = /* glsl */ `
${HEAD}
${SLOT}
${SKY}
${LIGHT}
${EMIT}
in vec3 vPos;
in vec3 vRel;
in vec3 vN;
in float vSpan;
void main() {
  if (uMirror > .5 && vPos.y < 0.) discard;
  float dn = length(vRel);
  vec3 v = -vRel / dn;
  vec3 n = normalize(vN);
  if (dot(n, v) < 0.) n = -n;
  vec3 c = mix(vec3(.78, .79, .78), vec3(.42, .46, .50), step(0., vN.y) * .7);
  c = mix(c, vec3(.05), smoothstep(.68, .8, vSpan));
  vec3 e = ambient(n) + uSunCol * (sat(dot(n, uSunDir)) + .45 * sat(-dot(n, uSunDir)));
  emit(applyHaze(c * e / PI, vPos, vRel), dn);
}
`;
