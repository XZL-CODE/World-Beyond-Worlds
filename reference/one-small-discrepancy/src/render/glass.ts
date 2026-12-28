/**
 * 玻璃浮球。吹制的旧玻璃：偏青、有气泡和拉丝，边缘因为光程长而更绿。
 *   OUTSIDE 从外面看，正面画一次，直接改写背后的画面（折射）
 *   INSIDE  人在罩里往外看，80 米外的一层薄壳
 */
import { BEHIND, EMIT, HEAD, LIGHT, PROJECT, SKY, SLOT } from './glsl.ts';

export const GLASS_VERT = /* glsl */ `
${HEAD}
${SLOT}
${PROJECT}
in vec3 position;
out vec3 vDir;
void main() {
  vDir = position;
  project(position * SHELL_R);
}
`;

const MARKS = /* glsl */ `
/** 吹制留下的起伏（切向位移）和气泡 */
vec3 wobble(vec3 q) {
  vec3 a = texture(uNoise, q.xy * .21 + .13).rgb + texture(uNoise, q.zy * .23 + .61).rgb;
  vec3 b = texture(uNoise, q.xz * .83 + q.y * .3).rgb;
  return (a - 1.) * .75 + (b - .5) * .25;
}
float bubbles(vec3 q, float s, float fill, out vec2 off) {
  // 立方体贴图展开，避免两极挤压
  vec3 k = abs(q);
  vec2 uv = k.x > k.y && k.x > k.z ? q.yz / k.x : k.y > k.z ? q.xz / k.y : q.xy / k.z;
  uv = uv * s + dot(sign(q), vec3(17., 31., 53.));
  vec2 c = floor(uv);
  vec2 r = hash22(c);
  vec2 o = (r - .5) * .6;
  vec2 d = fract(uv) - .5 - o;
  d.y *= .6 + .4 * r.x;
  float R = .03 + .17 * r.y * r.y;
  float on = step(1. - fill, hash12(c + 7.7));
  float l = length(d) / R;
  off = d / R * on * step(l, 1.);
  return on * smoothstep(1., .82, l);
}
`;

export const FLOAT_FRAG = /* glsl */ `
${HEAD}
${SLOT}
${SKY}
${LIGHT}
${EMIT}
in vec3 vPos;
in vec3 vRel;
in vec3 vDir;
/** 0 = 球太小，用概括的颜色代替里面的世界；1 = 里面的世界已经真的画出来 */
uniform float uReveal;
uniform float uFade;
${BEHIND}
${MARKS}
void main() {
  float dn = length(vRel);
  vec3 rd = vRel / dn;
  vec3 v = -rd;
  vec3 q = normalize(vDir);
  float nv = sat(dot(q, v));
  float close = sat(1. - dn / uK / 900.);
  vec3 w = wobble(q);
  vec3 n = normalize(q + w * .05);

  // 视线穿过球壳的路程：正中两倍壁厚，越靠边越长
  float R = SHELL_R, r = DOME_R;
  float sinI = sqrt(max(1. - nv * nv, 0.));
  float b = sinI * R;
  float inner = sqrt(max(r * r - b * b, 0.));
  float whole = sqrt(max(R * R - b * b, 0.));
  float path = 2. * (whole - inner);
  float edge = smoothstep(.93, 1., sinI);

  vec2 bo;
  float bub = bubbles(q, 13., .30, bo) * close;
  vec2 bo2;
  bub = max(bub, bubbles(q, 41., .16, bo2) * .7 * close);
  // 折射偏移：薄壳几乎不偏，靠边才明显
  vec3 bend = -q * (.012 + .30 * pow(sinI, 7.)) + w * .010 + vec3(bo + bo2 * .5, 0.) * .004;
  vec2 here = gl_FragCoord.xy / uRes;
  vec2 uv = bentUv(vRel + bend * uFade * R * uK, here);
  // 偏过去的位置若挡着玻璃前面的东西（系绳、桩、球前的水面），就沿原路退到它的边上
  float z = linDist(gl_FragCoord.z);
  if (linDist(textureLod(uDepth, uv, 0.).r) < z) {
    float lo = 0., hi = 1.;
    for (int i = 0; i < 6; i++) {
      float m = (lo + hi) * .5;
      if (linDist(textureLod(uDepth, mix(here, uv, m), 0.).r) < z) hi = m;
      else lo = m;
    }
    uv = mix(here, uv, lo);
  }
  vec4 raw = textureLod(uScene, uv, 0.);
  vec3 bg = expand(raw.rgb);

  // 球还很小时：上半是天，下半是海，中间一点岛的影子
  if (uReveal < .999) {
    vec3 refr = refract(rd, q, .92);
    float isle = smoothstep(.16, .05, abs(q.y - .12)) * smoothstep(.75, .3, length(q.xz));
    vec3 tiny = mix(skyRefl(refr, .3), vec3(.05, .16, .17) * ambient(vec3(0., 1., 0.)), smoothstep(.02, -.04, q.y));
    tiny = mix(tiny, vec3(.10, .11, .08) * ambient(vec3(0., 1., 0.)), isle);
    bg = mix(tiny, bg, uReveal);
  }

  vec3 tint = exp(-vec3(.115, .030, .052) * path * .62);
  vec3 col = bg * mix(tint, vec3(.10, .24, .21), edge * .55);

  float F = .04 + .96 * pow(1. - nv, 5.);
  float sh = dot(uSunCol, vec3(1.)) > 1e-4 ? 1. : 0.;
  vec3 rfl = reflect(rd, n);
  vec3 env = skyRefl(rfl, .06);
  env = mix(vec3(.015, .05, .055) * ambient(vec3(0., 1., 0.)), env, smoothstep(-.06, .04, rfl.y));
  col += env * F * .95;
  // 玻璃后壁把天光翻转着再反射一次
  vec3 far = normalize(vRel / uK + rd * 2. * nv * R - (vRel / uK - vDir * R));
  vec3 r2 = reflect(rd, -normalize(far + w * .04));
  col += skyRefl(r2, .55) * .03 * (1. - F) * smoothstep(0., .3, r2.y);
  // 太阳的高光
  col += uSunCol * sh * min(ggx(n, v, uSunDir, .05), 220.) * F * uFade;
  // 拉丝：绕竖轴的细痕
  float streak = texture(uNoise, vec2(atan(q.x, q.z) * .4, q.y * 5.5)).r;
  col *= 1. - .10 * smoothstep(.62, .9, streak) * close;
  col += env * bub * .22;
  // 边缘聚光，让球从背景里站出来
  col += ambient(n) * vec3(.10, .20, .17) * edge * .55;
  // 水线以上几厘米挂着水珠
  float drip = smoothstep(.17, .0, abs(q.y - .02)) * close;
  float beads = bubbles(q + vec3(.013), 60., .5 * drip, bo2);
  col += env * beads * .25 * smoothstep(-.02, .02, bo2.y);

  col = mix(bg, col, uFade);
  outColor = vec4(squeeze(col), raw.a);
}
`;

export const DOME_FRAG = /* glsl */ `
${HEAD}
${SLOT}
${SKY}
${LIGHT}
in vec3 vPos;
in vec3 vRel;
in vec3 vDir;
layout(location = 0) out vec4 outColor;
uniform float uFade;
${MARKS}
void main() {
  float dn = length(vRel);
  vec3 rd = vRel / dn;
  vec3 q = normalize(vDir);
  vec3 n = -q;
  float nv = sat(dot(n, -rd));
  if (vPos.y < -.2) discard;
  vec3 w = wobble(q * 1.7);
  float F = .045 + .95 * pow(1. - nv, 5.);
  vec3 rfl = reflect(rd, normalize(n + w * .02));
  // 内壁映出的是岛这一侧的天与海，很淡
  vec3 c = skyRefl(rfl, .25) * F * .55;
  // 太阳在内壁上的反光
  c += uSunCol * min(ggx(normalize(n + w * .02), -rd, uSunDir, .06), 60.) * .012 * smoothstep(.1, .4, uSunDir.y);
  float streak = texture(uNoise, vec2(atan(q.x, q.z) * 1.1, q.y * 9.)).r;
  c += ambient(q) * smoothstep(.72, .95, streak) * .018;
  vec2 bo;
  float bub = bubbles(q, 23., .09, bo);
  c += (skyRefl(rfl, .2) * .10 + ambient(q) * .03) * bub * (.4 + .6 * sat(bo.y + .3));
  // 靠近水线凝着雾气
  float fogged = exp(-vPos.y * .16) * (.4 + .8 * texture(uNoise, vec2(atan(q.x, q.z) * 2.3, q.y * 4.)).g);
  vec3 veil = hazeCol(rd) * fogged * .09;
  float a = .02 + .10 * fogged + .5 * pow(1. - nv, 4.);
  vec3 tint = vec3(.10, .24, .22) * ambient(vec3(0., 1., 0.)) * .25;
  vec3 s = squeeze((c + veil + tint * a) * uFade);
  outColor = vec4(s, max(max(s.r, max(s.g, s.b)), a * .55 * uFade));
}
`;
