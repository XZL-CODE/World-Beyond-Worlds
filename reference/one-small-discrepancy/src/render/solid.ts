/** 岛上的固体：建筑、岩石、船、鲸。顶点变形单独成段，阴影贴图用同一份。 */
import { EMIT, HEAD, LIGHT, PROJECT, SKY, SLOT, TRIPLANAR, WAVES } from './glsl.ts';

/**
 * 出场动画。uGrow 是该事物的显现程度 0..1，aux.x 是出场次序。
 *   RISE   桥：一段一段从水里升起；白屋从礁石上长高
 *   SPROUT 枫树枝干：沿枝条向外生长
 *   SWIM   鲸：身体起伏，胸鳍划水
 */
const DEFORM = /* glsl */ `
uniform float uGrow;
uniform mat4 uObj;
#ifdef SWIM
/** 向一侧弯的程度, 后半身向上卷的曲率。与 whale.ts 的 onWhale 对应 */
uniform vec2 uSpine;
#endif
void deform(inout vec3 p, inout vec3 n, vec3 aux) {
#ifdef RISE
  float k = sat((uGrow * 1.2 - aux.x) / .2);
  k = 1. - pow(1. - k, 3.);
  if (aux.x > .81) p.y = mix(2.2, p.y, k);
  else p.y -= (1. - k) * (p.y + 6.5 + 2. * sin(aux.x * 40.));
#endif
#ifdef SPROUT
  float k = smoothstep(aux.x, aux.x + .1, uGrow * .95);
  p -= n * aux.y * (1. - k);
#endif
#ifdef SWIM
  float t = 1. - aux.x;
  float w = uClock * 1.15 - t * 2.6;
  p.y += (.04 + .95 * t * t * t) * sin(w);
  p.z -= .12 * t * cos(w) * sign(p.y);
  p.x -= uSpine.x * p.z * p.z;
  if (aux.y > 0.) {
    float f = sin(uClock * .9 + .6) * .5 + .15;
    p.y += aux.y * aux.y * f * 1.9;
    p.x -= aux.z * aux.y * aux.y * abs(f) * .5;
  }
  if (abs(uSpine.y) > .001 && p.z < .5) {
    float a = (.5 - p.z) * uSpine.y, c = cos(a), q = sin(a), r = 1. / uSpine.y - p.y;
    p.yz = vec2(1. / uSpine.y - c * r, .5 - q * r);
    n.yz = vec2(n.y * c - n.z * q, n.y * q + n.z * c);
  }
#endif
#ifdef OBJ
  p = (uObj * vec4(p, 1.)).xyz;
  n = mat3(uObj) * n;
#endif
}
`;

export const SOLID_VERT = /* glsl */ `
${HEAD}
${SLOT}
${PROJECT}
in vec3 position;
in vec4 normal;
in vec2 uv;
in vec2 lm;
in vec4 color;
in vec3 aux;
out vec3 vN;
out vec2 vUv;
out vec2 vLm;
out vec4 vCol;
out vec3 vAux;
out vec3 vObj;
${DEFORM}
void main() {
  vec3 p = position, n = normal.xyz;
  vObj = position;
  deform(p, n, aux);
  vN = n;
  vUv = uv;
  vLm = lm;
  vCol = color;
  vAux = aux;
  project(p);
}
`;

/** 岩石的反照率与法线，地形、礁石、石拱、巨石共用 */
export const ROCK_SURF = /* glsl */ `
/** 返回反照率；nn 是法线的扰动量，cavity 是凹凸 0..1 */
vec3 rockSurf(vec3 p, vec3 n, float d, out vec3 nn, out float cavity) {
  nn = vec3(0.);
  float big = texture(uNoise, p.xz * .017 + p.y * .021).r;
  vec4 m = triRock(p + 11.3, n, .049, .55, nn);
  vec4 a = triRock(p, n, .19, .85, nn);
  vec4 b = triRock(p + 3.7, n, .83, .62, nn);
  float near = 1. - smoothstep(5., 26., d);
  if (near > 0.) b = mix(b, .45 * b + .55 * triRock(p, n, 3.1, .5 * near, nn), near);
  // 水平的层理：崖面上一道一道的棱，平地上没有
  float steep = 1. - smoothstep(.35, .8, abs(n.y));
  float lay = p.y * .115 + big * .30 + p.x * .003;
  float s0 = texture(uNoise, vec2(lay, .37)).g;
  float s1 = texture(uNoise, vec2(lay + .006, .37)).g;
  nn.y -= clamp((s1 - s0) * 9., -.7, .7) * steep;

  cavity = m.g * .22 + a.g * .46 + b.g * .32;
  vec3 warm = vec3(.315, .272, .222), cool = vec3(.150, .160, .172), ochre = vec3(.360, .272, .168);
  vec3 c = mix(cool, warm, smoothstep(.22, .78, a.r * .45 + s0 * .35 + m.r * .25));
  c = mix(c, ochre, .42 * smoothstep(.60, .80, s0) * (.4 + .6 * steep));
  // 棱角磨得发白，裂缝里是黑的
  c *= .30 + 1.35 * smoothstep(.12, .95, cavity);
  c *= .74 + .52 * b.r;
  // 地衣
  float li = smoothstep(.60, .76, texture(uNoise, p.xz * .11 + p.y * .07).g + (b.r - .5) * .2);
  li *= smoothstep(-.1, .5, n.y) * smoothstep(1.2, 2.6, p.y);
  c = mix(c, vec3(.33, .335, .235) * (.6 + .7 * cavity), li * .6);
  // 潮间带：下面一圈墨绿的藻，往上一圈盐白
  float edge = p.y + (big - .5) * .7 + (b.r - .5) * .25;
  c = mix(c, vec3(.040, .055, .034) * (.5 + cavity), .88 * smoothstep(.62, .1, edge) * smoothstep(-3., -.2, edge));
  c = mix(c, c * 1.3 + .02, smoothstep(.55, .9, edge) * smoothstep(1.7, 1., edge));
  return c;
}
/** 积雪。整面的朝向决定积不积得住，贴图的细小起伏只咬边；陡处薄薄挂一层霜 */
vec3 snowOn(vec3 c, vec3 n, vec3 face, vec3 p, float bias, inout float rough) {
  if (uSnow < .01) return c;
  float drift = texture(uNoise, p.xz * .11).r * .6 + texture(uNoise, p.xz * .43).g * .4 - .5;
  float up = mix(face.y, n.y, .42) + drift * .34 + bias;
  float k = smoothstep(.50, .70, up);
  k = max(k, .42 * smoothstep(.12, .62, up) * smoothstep(.1, .7, n.y));
  k *= smoothstep(.15, .7, p.y) * smoothstep(0., .6, uSnow - (1. - k) * .3);
  rough = mix(rough, .75, k);
  return mix(c, vec3(.80, .84, .90), k);
}
`;

export const SOLID_FRAG = /* glsl */ `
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
in vec2 vUv;
in vec2 vLm;
in vec4 vCol;
in vec3 vAux;
in vec3 vObj;
uniform sampler2D uWood;
uniform sampler2D uAoTex;
uniform vec4 uLampAmt;
#ifdef SPLIT
${WAVES}
uniform vec4 uSea;
/** 0 全画，-1 只画玻璃背后和水面以下的绳子，1 只画玻璃前面的 */
uniform float uPart;
#endif

vec3 bump(vec3 n, vec2 uv, vec2 b) {
  vec3 dx = dFdx(vRel), dy = dFdy(vRel);
  vec2 ux = dFdx(uv), uy = dFdy(uv);
  vec3 a = cross(dy, n), c = cross(n, dx);
  vec3 T = a * ux.x + c * uy.x, B = a * ux.y + c * uy.y;
  float k = inversesqrt(max(dot(T, T), dot(B, B)) + 1e-30);
  return normalize(n + (T * b.x + B * b.y) * k);
}

void main() {
  if (uMirror > .5 && vPos.y < -.03) discard;
#ifdef SPLIT
  // 过了切平面、又露出水面的一段绳子挡在玻璃前面。两次绘制在分界处略有重叠，没入水里的由深度挡掉
  if (uMirror < .5 && uPart != 0.) {
    float ahead = dot(vPos - uFloatAt, uCam - uFloatAt) / (FLOAT_R * FLOAT_R) - 1.;
    float dry = vPos.y - swell(vPos.xz, uClock, uFloatAt.xz).x * uSea.w;
    if (uPart < 0. ? ahead > .02 && dry > 0. : ahead < 0. || dry < -.01) discard;
  }
#endif
  float dn = length(vRel);
  float d = dn / uK;
  vec3 v = -vRel / dn;
  vec3 n = normalize(vN);
#ifdef BOTH
  if (!gl_FrontFacing) n = -n;
#endif
  vec3 flatN = n;
  Surf s = Surf(vCol.rgb, n, clamp(vCol.a * 2., .04, 1.), 0., 1., 0.);
  float grime = texture(uNoise, vec2(vUv.x * .23, vUv.y * .05)).r;

#if defined(WOOD)
  vec4 w = texture(uWood, vUv * vec2(.625, 2.5));
  s.albedo *= .45 + w.r * .95;
  s.rough = clamp(s.rough * (.6 + .6 * w.g), .2, 1.);
  s.n = bump(n, vUv, (w.ba * 2. - 1.) * -.9);
  #ifndef KEEP_DRY
  // 泡在潮水里的木头：一圈墨绿的藻，藻上长着藤壶
  float line = vPos.y + (grime - .5) * .55;
  float tide = smoothstep(.62, .12, line) * smoothstep(-3., -.2, vPos.y);
  s.albedo = mix(s.albedo, vec3(.040, .052, .026) * (.5 + w.r), tide * .82);
  float shell = texture(uNoise, vUv * vec2(1.7, 1.7)).b + .35 * texture(uNoise, vUv * 5.3).b;
  shell = smoothstep(.34, .2, shell) * smoothstep(.42, .1, line) * smoothstep(-1.2, -.1, vPos.y);
  s.albedo = mix(s.albedo, vec3(.46, .44, .38), shell * .75);
  #endif
#elif defined(ROCK)
  vec3 nn;
  float cav;
  vec3 q = vPos;
  #ifdef OBJ
  q = vObj + 40.;
  q.y = vPos.y;
  #endif
  s.albedo = rockSurf(q, n, d, nn, cav) * vCol.rgb;
  s.n = normalize(n + nn);
  s.ao = .45 + .6 * cav;
  s.rough = .82;
#elif defined(ROPE)
  float fib = texture(uNoise, vec2(vUv.x * 40., vUv.y * 9. + vUv.x * 130.)).r;
  float big = texture(uNoise, vUv * vec2(6., 30.)).g;
  s.albedo *= .5 + .8 * fib * (.6 + .6 * big);
  s.n = bump(n, vUv, vec2(fib - .5) * vec2(.4, 1.1));
  s.rough = .95;
#elif defined(METAL)
  s.metal = 1.;
  float patina = texture(uNoise, vPos.xz * .7 + vPos.y * .4).r;
  s.rough = clamp(s.rough + (patina - .5) * .25, .12, 1.);
  s.albedo *= .75 + .4 * patina;
#elif defined(BARK)
  float ridge = texture(uNoise, vec2(vUv.x * 1.9, vUv.y * .42)).r;
  float crack = texture(uNoise, vec2(vUv.x * 4.7 + ridge * .3, vUv.y * .9)).b;
  s.albedo *= .42 + .75 * ridge * (.5 + .8 * crack);
  s.n = bump(n, vUv, vec2(ridge - .5, crack - .5) * vec2(1.1, .3));
  s.rough = .92;
  float moss = smoothstep(.55, .75, texture(uNoise, vPos.xz * .4 + vPos.y * .2).g);
  s.albedo = mix(s.albedo, vec3(.075, .088, .042), .45 * moss * sat(n.y * .5 + .6));
#elif defined(LANTERN)
  // 光在顶盖下面，朝上的面只有天光
  gLocal = mix(1., .06, smoothstep(-.2, .25, n.y));
#elif defined(WHALE)
  s.rough = .3 + .25 * texture(uNoise, vUv * .7).r;
  s.albedo *= .7 + .5 * texture(uNoise, vUv * vec2(.5, .25)).g;
#else
  s.trans = vAux.y;
  #ifdef SCOPE
  s.metal = vAux.y;
  s.trans = 0.;
  #endif
  // 砌缝：石灰抹面下隐约可见的石块轮廓
  if (vAux.x > .01 && vAux.x < 1.5) {
    vec2 b = vUv * vec2(1.35, 2.6);
    b.x += .5 * mod(floor(b.y), 2.);
    vec2 f = abs(fract(b) - .5);
    float joint = smoothstep(.5, .46, max(f.x * 1.0, f.y));
    float id = hash12(floor(b));
    s.albedo *= mix(1., (.93 + .1 * id) * mix(.8, 1., joint), vAux.x);
  }
  if (vAux.z < 0.) {
    float sp = texture(uNoise, vPos.xz * 1.7 + vPos.y * 1.3).r;
    s.albedo *= 1. + vAux.z * (.62 - sp) * 1.1;
    s.n = normalize(n + (texture(uNoise, vPos.xz * 2.3 + vPos.y * 1.9).rgb - .5) * -vAux.z * .5);
  }
  s.albedo *= mix(1., .74 + .42 * grime, .8);
#endif
#ifdef LM
  s.ao *= texture(uAoTex, vLm).r;
#endif
#ifdef KEEP_DRY
  float wet = 0.;
#else
  float wet = max(uWet * .6, smoothstep(.55, -.1, vPos.y + (grime - .5) * .4));
#endif
  s.albedo *= 1. - .45 * wet;
  s.rough = mix(s.rough, .22, wet * .8);
#ifndef NOSNOW
  s.albedo = snowOn(s.albedo, s.n, n, vPos, 0., s.rough);
#endif
  vec3 col = shade(s, vPos, v, flatN);
#ifdef LANTERN
  // 纸罩：越靠近灯芯越亮，边框投下的影子由顶点亮度给出
  col += vCol.rgb * vAux.y * uLampAmt.x * vec3(3.4, 1.55, .52) * (.65 + .5 * grime);
#endif
  emit(applyHaze(col, vPos, vRel), dn);
}
`;

/** 自发光：灯塔透镜、各处小窗 */
export const GLOW_FRAG = /* glsl */ `
${HEAD}
${SLOT}
${SKY}
${EMIT}
in vec3 vPos;
in vec3 vRel;
in vec3 vN;
in vec2 vUv;
in vec2 vLm;
in vec4 vCol;
in vec3 vAux;
in vec3 vObj;
/** 小窗, 灯塔透镜, 白屋圆窗 */
uniform vec3 uLamps;
uniform vec4 uBeam;
void main() {
  if (uMirror > .5 && vPos.y < -.03) discard;
  float dn = length(vRel);
  vec3 v = -vRel / dn;
  vec3 n = normalize(vN);
  float kind = vAux.y;
  float on = kind > 2.5 && kind < 3.5 ? uLamps.z : kind > 1.5 && kind < 2.5 ? uLamps.y : kind > 3.5 ? uLamps.y : uLamps.x;
  vec3 dark = mix(vec3(.02, .025, .03), skyRefl(reflect(-v, n), .1) * .5, .1 + .9 * pow(1. - sat(dot(n, v)), 4.));
  vec3 lit = vCol.rgb * (1.1 + .9 * texture(uNoise, vUv * .7).r);
  if (kind > 1.5 && kind < 2.5) {
    float face = pow(sat(dot(v, uBeam.xyz)), 24.);
    // 棱镜一圈亮一圈暗，转到正对镜头时整个烧白
    float ring = .3 + .9 * pow(abs(dot(n, v)), 1.5);
    lit = vec3(1., .80, .50) * (3.2 * ring + 90. * face);
    dark += vec3(.10, .12, .12) * pow(sat(dot(n, v)), 2.);
  }
  emit(applyHaze(mix(dark, lit, on), vPos, vRel), dn);
}
`;

/** 阴影贴图：只写深度 */
export const SHADOW_VERT = /* glsl */ `
#define sat(x) clamp(x, 0., 1.)
precision highp float;
uniform mat4 uLightVP;
uniform float uClock;
in vec3 position;
in vec4 normal;
in vec3 aux;
${DEFORM}
void main() {
  vec3 p = position, n = normal.xyz;
  deform(p, n, aux);
  gl_Position = uLightVP * vec4(p, 1.);
}
`;
export const SHADOW_FRAG = /* glsl */ `
precision mediump float;
layout(location = 0) out vec4 outColor;
void main() { outColor = vec4(0.); }
`;
