/**
 * 各材质共用的 GLSL。
 *
 * 坐标：每个世界的顶点都存在自己的米制坐标里（vPos）。镜头先减、后乘比例，
 * 得到以镜头为原点、以「当前所在世界的米」为单位的 vRel，三层世界因此可以画进同一个深度缓冲。
 * 颜色：写进多重采样目标前先做可逆压缩 c/(1+max(c))，亮边缘解析时才不会锯齿，后期再展开。
 * alpha：存带符号的弥散圆大小，供景深使用。
 */

/** 岩石法线贴图能表示的最大坡度 */
export const ROCK_SLOPE = 1.6;

export const HEAD = /* glsl */ `
precision highp float;
precision highp int;
precision highp sampler3D;
#define PI 3.14159265
#define sat(x) clamp(x, 0., 1.)

uniform vec2 uRes;
uniform float uNear;
uniform float uRev;
uniform float uPx;
uniform float uFrame;
uniform float uMirror;
uniform vec4 uLens;

uniform sampler2D uNoise;

float hash12(vec2 p) {
  vec3 q = fract(vec3(p.xyx) * .1031);
  q += dot(q, q.yzx + 33.33);
  return fract((q.x + q.y) * q.z);
}
vec2 hash22(vec2 p) {
  vec3 q = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973));
  q += dot(q, q.yzx + 33.33);
  return fract((q.xx + q.yz) * q.zy);
}
float ign(vec2 p) {
  p += 5.588238 * mod(uFrame, 64.);
  return fract(52.9829189 * fract(dot(p, vec2(.06711056, .00583715))));
}
float luma(vec3 c) { return dot(c, vec3(.2126, .7152, .0722)); }
vec3 squeeze(vec3 c) { c = max(c, 0.); return c / (1. + max(c.r, max(c.g, c.b))); }
vec3 expand(vec3 c) { return c / max(1. - max(c.r, max(c.g, c.b)), 1e-4); }
float linDist(float z) { return uNear / max(uRev > .5 ? z : 1. - z, 1e-9); }
`;

/** 世界槽位：每层世界一份 */
export const SLOT = /* glsl */ `
uniform mat4 uVP;
uniform vec3 uCam;
uniform float uK;
uniform float uClock;
uniform float uGiant;
uniform vec3 uFloatAt;
`;

/** 水和玻璃透出背后已经画好的画面 */
export const BEHIND = /* glsl */ `
uniform sampler2D uScene;
uniform sampler2D uDepth;
vec2 toUv(vec3 rel) {
  vec4 c = uVP * vec4(rel, 1.);
  return c.xy / c.w * .5 + .5;
}
/** 折射后该看画面的哪里。偏出画面就只能重复最边上那行像素，拖出一道道竖条，所以越靠边偏得越少 */
vec2 bentUv(vec3 rel, vec2 here) {
  vec2 off = toUv(rel) - here;
  return here + off * smoothstep(vec2(0.), max(vec2(.05), 3. * abs(off)), min(here, 1. - here));
}
`;

/** 顶点着色器里把世界坐标送上屏幕 */
export const PROJECT = /* glsl */ `
out vec3 vPos;
out vec3 vRel;
void project(vec3 p) {
  vPos = p;
  vRel = (p - uCam) * uK;
  gl_Position = uVP * vec4(vRel, 1.);
}
`;

export const EMIT = /* glsl */ `
layout(location = 0) out vec4 outColor;
float cocOf(float d) {
  return clamp(uLens.y * (d - uLens.x) / max(d, 1e-6) / uLens.z, -1., 1.) * .5 + .5;
}
void emit(vec3 c, float d) { outColor = vec4(squeeze(c), cocOf(d)); }
`;

/** 天空与雾。天色是人工调的渐变，云来自预先光线步进好的全景图 */
export const SKY = /* glsl */ `
uniform vec3 uSunDir;
uniform vec3 uSunCol;
uniform vec3 uZenith;
uniform vec3 uMid;
uniform vec3 uHorizon;
uniform vec3 uGlow;
uniform vec4 uHaze;
uniform sampler2D uSkyA;
uniform sampler2D uSkyB;
uniform float uSkyMix;

vec3 skyBase(vec3 d, float peak) {
  float e = max(d.y, 0.);
  float t = pow(e, .45);
  vec3 c = mix(uHorizon, uMid, smoothstep(0., .5, t));
  c = mix(c, uZenith, smoothstep(.38, .95, t));
  float s = max(dot(d, uSunDir), 0.);
  float side = .5 + .5 * dot(normalize(d.xz + 1e-4), normalize(uSunDir.xz + 1e-4));
  c += uGlow * (pow(side, 4.) * exp(-e * 6.) * .5 + pow(s, 9.) * .3 + pow(s, 120.) * .7 * peak);
  return c;
}
vec3 hazeCol(vec3 d) { return skyBase(normalize(vec3(d.x, max(d.y, .025), d.z)), .25); }

vec2 panoUv(vec3 d) { return vec2(atan(d.x, d.z) / (2. * PI) + .5, sqrt(sat(d.y))); }
vec4 pano(vec3 d, float lod) {
  vec2 uv = panoUv(d);
  return mix(textureLod(uSkyA, uv, lod), textureLod(uSkyB, uv, lod), uSkyMix);
}
vec3 skyRefl(vec3 d, float rough) {
  d.y = abs(d.y);
  d = normalize(d);
  vec4 c = pano(d, rough * 7.);
  return c.rgb + c.a * skyBase(d, .3 * (1. - rough));
}

/** 视线在本层玻璃罩里走过的长度（镜头可能在罩外） */
float insideLen(vec3 ro, vec3 rd, float d) {
  float b = dot(ro, rd);
  float c = dot(ro, ro) - DOME_R * DOME_R;
  if (c <= 0.) return d;
  float h = b * b - c;
  if (h <= 0.) return 0.;
  return max(d - max(-b - sqrt(h), 0.), 0.);
}

/** uHaze = 均匀雾, 水面薄雾浓度, 薄雾高度, 巨物的空气透视 */
vec3 applyHaze(vec3 col, vec3 pos, vec3 rel) {
  float dn = length(rel);
  vec3 rd = rel / max(dn, 1e-9);
  float d = insideLen(uCam, rd, dn / uK);
  float y0 = pos.y - rd.y * d;
  float dy = rd.y * d;
  float H = uHaze.z;
  float layer = exp(-max(min(y0, pos.y), 0.) / H);
  float a = abs(dy) / H;
  layer *= a > 1e-3 ? (1. - exp(-a)) / a : 1.;
  float tau = d * (uHaze.x + uHaze.y * layer);
  vec3 veil = hazeCol(rd);
  // 外层巨物隔着几公里到二十几公里的空气，隐进去的底色要带上云，否则剪影会盖住云
  float far = uGiant * uHaze.w * d * (320. / 9000.);
  if (far > .002) {
    vec3 s = normalize(vec3(rd.x, max(rd.y, .01), rd.z));
    vec4 cl = pano(s, 3.5);
    veil = mix(veil, cl.rgb + cl.a * skyBase(s, .2), min(1., .55 + far * .12));
  }
  return mix(veil, col, exp(-tau - far));
}
`;

/** 阴影、环境光与局部灯光 */
export const LIGHT = /* glsl */ `
uniform sampler2D uShadow;
uniform mat4 uShadowM;
uniform vec4 uShadowP;
uniform vec3 uAmbUp;
uniform vec3 uAmbSide;
uniform vec3 uAmbDown;
uniform sampler2D uLampMap;
uniform vec4 uBeam;
uniform vec3 uBeamCol;
uniform vec3 uLightAt;
uniform vec4 uYou;
uniform vec3 uYouCol;
uniform float uSnow;
uniform float uWet;
uniform sampler2D uCaustics;

float shadowT(vec2 uv) {
  float z = textureLod(uShadow, uv, 0.).r;
  return uRev > .5 ? 1. - z : z;
}
/** 太阳有一点角直径：先找遮挡物平均距离，再按距离放大采样半径。倒影里只取一次 */
float sunShadow(vec3 p, vec3 n) {
  vec3 q = (uShadowM * vec4(p + n * uShadowP.z, 1.)).xyz;
  if (any(lessThan(q.xy, vec2(.002))) || any(greaterThan(q.xy, vec2(.998)))) return 1.;
  if (uMirror > .5) return step(q.z, shadowT(q.xy));
  float phi = ign(gl_FragCoord.xy) * 2. * PI;
  int taps = uShadowP.w > .5 ? 12 : 5;
  float find = uShadowP.x * uShadowP.y * 7.;
  float sum = 0., cnt = 0.;
  // 从正中开始往外找，越靠中间越密。漏掉细长的遮挡物会把影子里的像素当成全亮，连成一片麻点
  for (int i = 0; i < 8; i++) {
    float r = float(i) / 7.;
    float a = phi + float(i) * 2.39996;
    float t = shadowT(q.xy + vec2(cos(a), sin(a)) * r * find);
    if (t < q.z) { sum += t; cnt += 1.; }
  }
  if (cnt < .5) return 1.;
  float gap = (q.z - sum / cnt) * SHADOW_DEPTH;
  float rad = clamp(gap * .022 / SHADOW_SPAN, uShadowP.x * .8, find);
  float lit = 0.;
  for (int i = 0; i < taps; i++) {
    float r = sqrt((float(i) + .5) / float(taps));
    float a = phi + float(i) * 2.39996;
    lit += step(q.z, shadowT(q.xy + vec2(cos(a), sin(a)) * r * rad));
  }
  return lit / float(taps);
}

vec3 ambient(vec3 n) {
  vec3 c = mix(uAmbSide, uAmbUp, smoothstep(-.15, 1., n.y));
  c = mix(uAmbDown, c, smoothstep(-.9, .25, n.y));
  float side = dot(normalize(n + vec3(0., 1e-4, 0.)).xz, normalize(uSunDir.xz + 1e-4));
  return c + uGlow * .22 * sat(side) * (1. - abs(n.y));
}

/** 灯笼、灯塔的光柱、访客的光 */
vec3 localLight(vec3 p, vec3 n) {
  // 灯笼光照图：rgb 照度，a 灯所在的地面高度
  vec4 lm = texture(uLampMap, p.xz / 116. + .5);
  float up = (p.y - lm.a - .5) / 2.;
  vec3 e = lm.rgb * exp(-up * up) * (.55 + .45 * n.y);
  if (uBeam.w > .001) {
    vec3 v = p - uLightAt;
    float d = length(v);
    vec3 l = v / d;
    float c = dot(l, uBeam.xyz);
    float w = sat(1. - (1. - c) / .0035);
    e += uBeamCol * uBeam.w * w * w * sat(dot(n, -l) * .8 + .2) * 900. / (d * d + 260.);
  }
  if (uYou.w > .001) {
    vec3 v = uYou.xyz - p;
    float d2 = dot(v, v);
    e += uYouCol * uYou.w * sat(dot(n, v) / sqrt(d2 + 1e-3) * .7 + .3) * 14. / (d2 + 5.);
  }
  return e;
}

float ggx(vec3 n, vec3 v, vec3 l, float rough) {
  vec3 h = normalize(v + l);
  float a = rough * rough;
  float a2 = a * a;
  float nh = sat(dot(n, h));
  float d = nh * nh * (a2 - 1.) + 1.;
  float D = a2 / (PI * d * d);
  float nl = sat(dot(n, l));
  float nv = abs(dot(n, v)) + 1e-4;
  float k = a * .5;
  float V = .25 / ((nl * (1. - k) + k) * (nv * (1. - k) + k));
  return D * V * nl;
}

/** 水面聚光的网纹，均值为 1。q 是水面上的位置 */
float causticAt(vec2 q, float bias) {
  float a = texture(uCaustics, q / 4.3, bias).r;
  float b = texture(uCaustics, mat2(.766, .643, -.643, .766) * q / 7.1 + .37, bias).r;
  return a * .62 + b * .38;
}
/** 泡在水里的表面：阳光先在水面折射一次 */
float sunUnder(vec3 p) {
  float depth = -p.y;
  vec2 bent = uSunDir.xz / 1.33;
  vec2 q = p.xz + bent / sqrt(max(1. - dot(bent, bent), .2)) * depth;
  return mix(1., causticAt(q, depth * .35), smoothstep(0., .7, depth) * exp(-depth * .10));
}
/** 水面反射上来的阳光，在桩脚、船舷和崖脚上晃动 */
vec3 sunBelow(vec3 p, vec3 n) {
  float nl = dot(n, vec3(uSunDir.x, -uSunDir.y, uSunDir.z));
  if (nl <= 0. || uSunDir.y < .04 || p.y > 7.) return vec3(0.);
  float c = causticAt(p.xz + uSunDir.xz / uSunDir.y * p.y, .5 + p.y * .4);
  float F = .025 + .97 * pow(1. - uSunDir.y, 5.);
  return uSunCol * F * nl * c * c * exp(-max(p.y, 0.) * .32) * 2.2;
}

/** 局部灯光的倍率，个别材质会改它 */
float gLocal = 1.;

struct Surf {
  vec3 albedo;
  vec3 n;
  float rough;
  float metal;
  float ao;
  /** 透光：叶片、布帆 */
  float trans;
};

vec3 shade(Surf s, vec3 p, vec3 v, vec3 flatN) {
  float ndl = dot(s.n, uSunDir);
  float sh = 0.;
  bool sunny = dot(uSunCol, vec3(1.)) > 1e-4;
  if (max(ndl, s.trans) > 0. && sunny) sh = sunShadow(p, flatN);
  if (p.y < 0.) sh *= sunUnder(p);
  vec3 diff = s.albedo * (1. - s.metal);
  vec3 f0 = mix(vec3(.04), s.albedo, s.metal);
  vec3 e = uSunCol * sh * (sat(ndl) + s.trans * sat(-ndl) * .75);
  // 遮蔽处仍有几次漫反射带来的光，用反照率估一下
  e += ambient(s.n) * s.ao / (1. - .55 * luma(s.albedo) * (1. - s.ao));
  if (sunny && p.y >= 0. && uMirror < .5) e += sunBelow(p, s.n) * s.ao;
  e += localLight(p, s.n) * (.35 + .65 * s.ao) * gLocal;
  vec3 col = diff * e / PI;
  vec3 h = normalize(v + uSunDir);
  vec3 fr = f0 + (1. - f0) * pow(1. - sat(dot(v, h)), 5.);
  col += uSunCol * sh * ggx(s.n, v, uSunDir, max(s.rough, .06)) * fr;
  vec3 r = reflect(-v, s.n);
  float nv = sat(dot(s.n, v));
  vec3 env = skyRefl(r, s.rough);
  env = mix(uAmbDown * .3, env, smoothstep(-.3, .15, r.y));
  vec3 fe = f0 + (max(vec3(1. - s.rough), f0) - f0) * pow(1. - nv, 5.);
  float spOcc = sat(pow(nv + s.ao, exp2(-12. * s.rough)) - 1. + s.ao);
  col += env * fe * spOcc * (1. - s.rough * .6);
  return col;
}
`;

/** 海浪。位移只用少数几条长波；near 决定能不能把浮球附近的短波也算进来 */
export const WAVES = /* glsl */ `
/** 返回 (高度, ∂/∂x, ∂/∂z) */
vec3 swell(vec2 p, float t, vec2 at) {
  vec3 s = vec3(0.);
  float r = length(p - at);
  float open = mix(.05, 1., smoothstep(.8, 14., r));
  const vec4 L[5] = vec4[5](
    vec4(.32, .947, 19., .062), vec4(-.55, .835, 12.5, .04), vec4(.83, .558, 8.2, .027),
    vec4(-.12, .993, 5.6, .018), vec4(.62, .785, 4.1, .012));
  for (int i = 0; i < 5; i++) {
    float k = 2. * PI / L[i].z;
    float a = dot(p, L[i].xy) * k + t * sqrt(9.8 * k) + float(i) * 1.7;
    s += L[i].w * open * vec3(sin(a), cos(a) * k * L[i].xy);
  }
  float near = 1. - smoothstep(2.2, 6.5, r);
  if (near > 0.) {
    const vec4 M[4] = vec4[4](
      vec4(.44, .898, 1.31, .0052), vec4(-.71, .704, .83, .0036),
      vec4(.95, .312, .57, .0025), vec4(-.26, .966, .39, .0014));
    for (int i = 0; i < 4; i++) {
      float k = 2. * PI / M[i].z;
      float a = dot(p, M[i].xy) * k + t * sqrt(9.8 * k) + float(i) * 2.3;
      s += M[i].w * near * vec3(sin(a), cos(a) * k * M[i].xy);
    }
  }
  return s;
}
`;

/** 三平面取样与法线扰动 */
export const TRIPLANAR = /* glsl */ `
#define SLOPE ${ROCK_SLOPE.toFixed(2)}
uniform sampler2D uRock;
vec3 triW(vec3 n) {
  vec3 w = pow(abs(n), vec3(5.));
  return w / (w.x + w.y + w.z);
}
/** 返回 r 反照率变化、g 凹凸；坡度按 bump 倍累加进 nn */
vec4 triRock(vec3 p, vec3 n, float s, float bump, inout vec3 nn) {
  bump *= SLOPE;
  vec3 w = triW(n);
  vec4 x = texture(uRock, p.zy * s);
  vec4 y = texture(uRock, p.xz * s);
  vec4 z = texture(uRock, p.xy * s);
  vec2 bx = x.ba * 2. - 1., by = y.ba * 2. - 1., bz = z.ba * 2. - 1.;
  nn += bump * (vec3(0., bx.y, bx.x) * w.x + vec3(by.x, 0., by.y) * w.y + vec3(bz.x, bz.y, 0.) * w.z);
  return x * w.x + y * w.y + z * w.z;
}
`;
