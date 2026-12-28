/** 地形：岩、草皮、小路、滩涂、海底，按坡度和高度混合。 */
import { EMIT, HEAD, LIGHT, PROJECT, SKY, SLOT, TRIPLANAR } from './glsl.ts';
import { ROCK_SURF } from './solid.ts';

export const GROUND_VERT = /* glsl */ `
${HEAD}
${SLOT}
${PROJECT}
in vec3 position;
in vec4 normal;
out vec3 vN;
void main() {
  vN = normal.xyz;
  project(position);
}
`;

export const GROUND_FRAG = /* glsl */ `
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
/** r 小路磨损, gb 天空可见度 */
uniform sampler2D uGroundMap;
/** 红枫、桥各长出了几成 */
uniform vec2 uGrown;
uniform vec4 uBoulder;
uniform float uWind;
void main() {
  if (uMirror > .5 && vPos.y < -.03) discard;
  float dn = length(vRel);
  float d = dn / uK;
  vec3 v = -vRel / dn;
  vec3 n = normalize(vN);
  vec4 gm = texture(uGroundMap, vPos.xz / FIELD_SPAN + .5);

  vec3 nn;
  float cav;
  vec3 rock = rockSurf(vPos, n, d, nn, cav);
  float big = texture(uNoise, vPos.xz * .021).g;
  float mid = texture(uNoise, vPos.xz * .13).r;
  float fine = texture(uNoise, vPos.xz * .71).g;

  // 草皮：平缓、离水有一段距离；边缘被岩石的凹凸咬碎
  float turf = smoothstep(.66, .80, n.y + (cav - .5) * .2 + (mid - .5) * .24);
  turf *= smoothstep(.75, 1.5, vPos.y + (mid - .5) * .8);
  vec3 grassA = vec3(.040, .070, .017), grassB = vec3(.112, .146, .034), straw = vec3(.205, .172, .066);
  vec3 grass = mix(grassA, grassB, smoothstep(.2, .8, mid * .6 + fine * .4));
  grass = mix(grass, straw, .5 * smoothstep(.52, .85, big));
  grass *= .62 + .7 * fine;

  float worn = smoothstep(.25, .75, gm.r + (fine - .5) * .5) * step(.3, vPos.y);
  vec3 path = mix(vec3(.205, .172, .128), vec3(.30, .262, .205), fine) * (.75 + .4 * mid);

  vec3 c = mix(rock, grass, turf);
  float soft = max(turf * .85, worn * .8);
  c = mix(c, path, worn * smoothstep(.55, .75, n.y));

  // 滩：水线附近的缓坡是碎石
  float beach = smoothstep(.62, .82, n.y) * smoothstep(1.1, .35, vPos.y + (mid - .5) * .7) * smoothstep(-5., -.5, vPos.y);
  float peb = texture(uNoise, vPos.xz * .93).b;
  vec3 sand = mix(vec3(.20, .188, .165), vec3(.36, .335, .29), smoothstep(.1, .65, peb)) * (.65 + .6 * fine);
  c = mix(c, sand, beach * .8);

  // 海底
  float deep = smoothstep(-.4, -3., vPos.y);
  vec3 bed = mix(vec3(.30, .28, .215), vec3(.10, .125, .085), smoothstep(.35, .6, mid * .5 + big * .5));
  c = mix(c, bed * (.7 + .5 * fine), deep * smoothstep(.55, .85, n.y) * .85);

  // 天空可见度是载入时烘的：g 只有常驻的东西，b 加上桥、白屋和红枫
  float sky = mix(gm.g, gm.b, vPos.x < -7.6 ? uGrown.y : uGrown.x);
  vec3 bv = uBoulder.xyz - vPos;
  float b2 = dot(bv, bv);
  sky *= 1. - uBoulder.w * .85 * min(1., 4.4 / b2) * sat(.5 + .5 * dot(n, bv) * inversesqrt(b2));
  Surf s = Surf(c, normalize(n + nn * mix(1., .22, soft)), .88, 0., sky * mix(.45 + .6 * cav, 1., soft), 0.);
  float wet = max(uWet * .55, smoothstep(.42, -.05, vPos.y + (mid - .5) * .35));
  s.albedo *= 1. - .5 * wet;
  s.rough = mix(.88, .28, wet * .85);
  s.albedo = snowOn(s.albedo, s.n, n, vPos, .06, s.rough);
  // 风吹过草坡的光泽
  float gust = texture(uNoise, vPos.xz * .018 - uClock * vec2(.012, .005) * (.4 + uWind)).r;
  s.albedo *= 1. + turf * uWind * .5 * smoothstep(.45, .8, gust);
  emit(applyHaze(shade(s, vPos, v, n), vPos, vRel), dn);
}
`;
