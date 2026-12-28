/**
 * 海。三层世界的海面共面，所以共用同一张平面倒影。
 *
 * 网格以镜头为中心、半径按指数增长，外圈收拢到玻璃罩的圆上。
 * 折射取自已经解析好的不透明画面，按水中路程吸收；岸边的泡沫按水深推进。
 * 另有一块「水帘」：透过玻璃看见的水体侧面，从外看是球里的海，从里看是罩外的巨浪。
 */
import { BufferAttribute, BufferGeometry } from 'three';
import { BEHIND, EMIT, HEAD, LIGHT, PROJECT, SKY, SLOT, WAVES } from './glsl.ts';
import { OCEAN_TILE } from './ocean.ts';

/** 极坐标网格：position = [角度, 半径序 0..1, 0] */
export function seaGrid(rings: number, spokes: number): BufferGeometry {
  const pos = new Float32Array((rings + 1) * spokes * 3);
  const idx: number[] = [];
  for (let i = 0; i <= rings; i++) {
    for (let j = 0; j < spokes; j++) {
      const k = (i * spokes + j) * 3;
      // 相邻两圈错开半格，三角形更匀称
      pos[k] = ((j + (i & 1) * 0.5) / spokes) * Math.PI * 2;
      pos[k + 1] = i / rings;
    }
  }
  for (let i = 0; i < rings; i++) {
    for (let j = 0; j < spokes; j++) {
      const j1 = (j + 1) % spokes;
      const a = i * spokes + j;
      const b = i * spokes + j1;
      const c = (i + 1) * spokes + j;
      const d = (i + 1) * spokes + j1;
      if (i & 1) idx.push(a, b, d, a, d, c);
      else idx.push(a, b, c, b, d, c);
    }
  }
  const g = new BufferGeometry();
  g.setAttribute('position', new BufferAttribute(pos, 3));
  g.setIndex(new BufferAttribute(Uint32Array.from(idx), 1));
  return g;
}

/** 单位球的一段纬度带，朝外为正面 */
export function sphereBand(fromY: number, toY: number, rows: number, cols: number): BufferGeometry {
  const pos: number[] = [];
  const idx: number[] = [];
  const a0 = Math.asin(fromY);
  const a1 = Math.asin(toY);
  for (let i = 0; i <= rows; i++) {
    const e = a0 + ((a1 - a0) * i) / rows;
    for (let j = 0; j <= cols; j++) {
      const a = (j / cols) * Math.PI * 2;
      pos.push(Math.sin(a) * Math.cos(e), Math.sin(e), Math.cos(a) * Math.cos(e));
    }
  }
  for (let i = 0; i < rows; i++) {
    for (let j = 0; j < cols; j++) {
      const a = i * (cols + 1) + j;
      idx.push(a, a + 1, a + cols + 2, a, a + cols + 2, a + cols + 1);
    }
  }
  const g = new BufferGeometry();
  g.setAttribute('position', new BufferAttribute(Float32Array.from(pos), 3));
  g.setIndex(new BufferAttribute(Uint32Array.from(idx), 1));
  return g;
}

const BED = /* glsl */ `
uniform sampler2D uHeight;
float bedAt(vec2 p) { return textureLod(uHeight, p / FIELD_SPAN + .5, 0.).r; }
`;

/** 近岸水浅，浪被压低 */
const SEA = /* glsl */ `
${WAVES}
${BED}
vec3 sea(vec2 p, float bed) {
  return swell(p, uClock, uFloatAt.xz) * mix(.3, 1., smoothstep(-.2, -3.2, bed)) * uSea.w;
}
`;

export const WATER_VERT = /* glsl */ `
${HEAD}
${SLOT}
${PROJECT}
in vec3 position;
/** 网格中心 xz, 最小半径, 半径总倍率的对数 */
uniform vec4 uGrid;
uniform vec4 uSea;
${SEA}
void main() {
  vec2 dir = vec2(cos(position.x), sin(position.x));
  float r = uGrid.z * (exp(position.y * uGrid.w) - 1.);
  // 镜头在浮球里：从玻璃外壁起步，水线是真正的几何边缘
  vec2 o = uGrid.xy - uFloatAt.xz;
  float hole = dot(o, o) - FLOAT_R * FLOAT_R;
  if (hole < 0.) {
    float k = dot(o, dir);
    r += -k + sqrt(k * k - hole);
  }
  float b = dot(uGrid.xy, dir);
  float c = dot(uGrid.xy, uGrid.xy) - DOME_R * DOME_R;
  r = min(r, -b + sqrt(max(b * b - c, 0.)));
  vec2 p = uGrid.xy + dir * r;
  project(vec3(p.x, sea(p, bedAt(p)).x, p.y));
}
`;

export const WATER_FRAG = /* glsl */ `
${HEAD}
${SLOT}
${SKY}
${LIGHT}
${EMIT}
in vec3 vPos;
in vec3 vRel;
/** 细浪强度, 白沫量, 粗糙基底, 涌浪强度 */
uniform vec4 uSea;
uniform vec3 uSeaDeep;
uniform vec3 uSeaClear;
${SEA}
${BEHIND}
uniform sampler2D uMirrorTex;
uniform sampler2D uOcean;

/** B 样条插值，四次采样。隔着玻璃看外面的海时细浪放大了三百倍，双线性插值会露出格子 */
vec4 smoothOcean(vec2 uv) {
  vec2 size = vec2(textureSize(uOcean, 0));
  vec2 x = uv * size - .5, f = fract(x), g = 1. - f;
  x -= f;
  vec2 w0 = g * g * g / 6., w1 = (4. - 6. * f * f + 3. * f * f * f) / 6.;
  vec2 w3 = f * f * f / 6., w2 = 1. - w0 - w1 - w3;
  vec2 s0 = w0 + w1, s1 = w2 + w3;
  vec2 a = (x - .5 + w1 / s0) / size, b = (x + 1.5 + w3 / s1) / size;
  return s0.y * (s0.x * textureLod(uOcean, a, 0.) + s1.x * textureLod(uOcean, vec2(b.x, a.y), 0.)) +
         s1.y * (s0.x * textureLod(uOcean, vec2(a.x, b.y), 0.) + s1.x * textureLod(uOcean, b, 0.));
}

/** 画面上的东西比折射光线走出 t 米后的位置远多少，负数表示光线已经到了它后面 */
float ahead(vec3 dir, vec2 uv, float zw, float t) {
  float z = linDist(textureLod(uDepth, bentUv(vRel + dir * t * uK, uv), 0.).r);
  return (z - zw) / uK - t * dot(vec3(uVP[0].w, uVP[1].w, uVP[2].w), dir);
}
/**
 * 折射光线从水面往下走，碰到谁就看见谁，返回那里的画面坐标。
 * 不能只按正后方的水深去偏：水深在浮球和桩子的边上突变，会错出第二道轮廓。
 */
vec2 under(vec3 dir, vec2 uv, float zw) {
  vec2 to = bentUv(vRel + dir * 2.6 * uK, uv);
  if (length((to - uv) * uRes) < 2.) return to;
  float t0 = 0., t1 = 0.;
  for (int i = 1; i <= 8 && t1 == 0.; i++) {
    float t = 2.6 * float(i * i) / 64.;
    if (ahead(dir, uv, zw, t) < 0.) t1 = t;
    else t0 = t;
  }
  if (t1 == 0.) return to;
  for (int i = 0; i < 5; i++) {
    float t = (t0 + t1) * .5;
    if (ahead(dir, uv, zw, t) < 0.) t1 = t;
    else t0 = t;
  }
  if (ahead(dir, uv, zw, t1) > -.03 - 2. * (t1 - t0)) return bentUv(vRel + dir * t1 * uK, uv);
  // 远近突然跳变，说明光线其实是从它背后绕过去的，看见的还是它旁边的背景。贴边的像素混着它的颜色，再退开几格
  vec2 off = bentUv(vRel + dir * t0 * uK, uv) - uv;
  return uv + off * max(1. - 3. / max(length(off * uRes), 1e-3), 0.);
}

void main() {
  vec3 f = vPos - uFloatAt;
  float toFloat = length(f);
  float dn = length(vRel);
  float d = dn / uK;
  // 往球里多留一两个像素，锯齿藏在玻璃后面
  if (toFloat < FLOAT_R - 1.5 * d * uPx) discard;
  vec3 rd = vRel / dn;
  vec2 p = vPos.xz;
  float bed = bedAt(p);
  vec3 sw = sea(p, bed);

  // 三种尺度的细浪，彼此转过一个角度以免看出平铺
  const mat2 R1 = mat2(.829, -.559, .559, .829);
  const mat2 R2 = mat2(.341, .940, -.940, .341);
  vec4 a = texture(uOcean, p / ${OCEAN_TILE.toFixed(1)});
  vec4 b = texture(uOcean, (R1 * p) / 21.);
  vec2 cUv = (R2 * p) / 1.15;
  vec4 c = uK > 1.5 ? smoothOcean(cUv) : texture(uOcean, cUv);
  float patchy = texture(uNoise, p * .013 + uClock * .0011).g;
  float lee = mix(.38, 1., smoothstep(.3, 5., toFloat));
  float amp = uSea.x * (.55 + .9 * patchy) * lee;
  float fine = smoothstep(26., 4., d);
  vec2 sl = sw.yz + (a.xy * .75 + transpose(R1) * b.xy * .55 + transpose(R2) * c.xy * .42 * fine) * amp;
  // 贴着浮球的水面被表面张力带起一圈。掠射时这一圈比像素还窄，按像素的落地长度放宽、同时压低
  vec2 out2 = normalize(f.xz + 1e-6);
  float foot = d * uPx * (1. + abs(dot(out2, rd.xz)) / max(-rd.y, .02));
  float ring = max(.00625, 2.2 * foot);
  float men = exp(-(toFloat - FLOAT_R) / ring) * .00625 / ring;
  // 水下的折射不算这一圈，坡度太陡，会把没在水里的绳子放大成一大片
  vec2 lens = sl;
  sl -= out2 * men * .9;
  // 这一圈上法线转得快，一个像素里的倒影扫过大半个天空：云改取模糊的层级，倒影图不再参与
  float turn = men * .9 * foot / ring;
  float bent = smoothstep(.001, .01, turn);
  vec3 n = normalize(vec3(-sl.x, 1., -sl.y));
  vec3 v = -rd;
  // 远处的细浪已经被贴图层级抹平，改用粗糙度补回来
  float lost = sat(log2(1. + d * .045) * .28);
  float sigma = uSea.z + amp * .17 * lost;
  float blur = clamp(log2((turn + sigma) * float(textureSize(uSkyB, 0).x) / PI) / 7., .12, .95);
  blur = mix(.12, blur, bent);
  float nv = max(dot(n, v), .02);

  vec2 uv = gl_FragCoord.xy / uRes;
  float zw = linDist(gl_FragCoord.z);
  float zo = linDist(textureLod(uDepth, uv, 0.).r);
  // 草叶、桩子的剪影边上，解析出来的深度属于前景：改看旁边一个像素
  for (int i = 0; i < 4 && zo < zw; i++) {
    vec2 at = uv + vec2(i < 2 ? 0. : float(i) * 2. - 5., i < 2 ? float(i) * 2. - 1. : 0.) * 1.6 / uRes;
    float z = linDist(textureLod(uDepth, at, 0.).r);
    if (z > zw) { zo = z; uv = at; }
  }
  float thick = max(dn * (zo / zw - 1.) / uK, 0.);
  vec2 uvT = under(rd + vec3(lens.x, 0., lens.y) * .5, uv, zw);
  float zt = linDist(textureLod(uDepth, uvT, 0.).r);
  if (zt > zw * 1.0005) thick = max(dn * (zt / zw - 1.) / uK, 0.);
  else uvT = uv;
  vec3 below = expand(textureLod(uScene, uvT, 0.).rgb);
  float vert = thick * max(-rd.y, .02);

  float sh = dot(uSunCol, vec3(1.)) > 1e-4 ? sunShadow(vPos, vec3(0., 1., 0.)) : 0.;
  vec3 up = vec3(0., 1., 0.);
  vec3 light = uSunCol * sh * max(uSunDir.y, .05) + ambient(up) + localLight(vPos, up) * .6;
  vec3 path = exp(-uSeaClear * (thick + vert * .8));
  vec3 milk = uSeaDeep * light * (.7 + .6 * patchy);
  // 逆光时浪头透亮
  float back = pow(sat(dot(rd, uSunDir) * .5 + .5), 3.) * sat(uSunDir.y * 4. + .3);
  float crest = sat((sw.x * 5. + a.z * 9. + b.z * 14.) * uSea.x * 1.3 + .12);
  milk += vec3(.02, .13, .115) * uSunCol * sh * back * crest * .5;
  // 外面的水比球里高时，视线穿过玻璃落在里面的海面上。那片海还没画到，按同样的水色补上
  float drop = vPos.y / max(-rd.y, .02);
  if (drop > 0. && thick > drop && length(f + rd * drop) < DOME_R / 320.) {
    float skim = .02 + .98 * pow(1. - max(-rd.y, .02), 5.);
    below = mix(milk, skyRefl(vec3(rd.x, -rd.y, rd.z), .4), skim);
  }
  vec3 body = below * path + milk * (1. - exp(-(thick) * vec3(.42, .30, .27)));

  // 反射：沿扰动后的反射方向走一段，再投回倒影图；粗糙的部分沿视线方向拉长
  vec3 refl = vec3(0.);
  float wsum = 0.;
  vec2 along = normalize(rd.xz + 1e-6);
  float D = (dn * .45 + 5. * uK);
  for (int i = 0; i < 5; i++) {
    float k = (float(i) - 2.) * .8;
    vec2 s2 = sl + along * k * sigma;
    vec3 r = reflect(rd, normalize(vec3(-s2.x, 1., -s2.y)));
    r.y = abs(r.y) + .002;
    vec2 uvR = toUv(vRel + vec3(r.x, -r.y, r.z) * D);
    float w = exp(-k * k * .5);
    vec2 edge = smoothstep(vec2(-.02), vec2(.03), uvR) * smoothstep(vec2(1.02), vec2(.97), uvR);
    vec3 m = expand(textureLod(uMirrorTex, clamp(uvR, .002, .998), 0.).rgb);
    refl += w * mix(skyRefl(r, blur), m, edge.x * edge.y * (1. - bent));
    wsum += w;
  }
  refl /= wsum;

  float F = .02 + .98 * pow(1. - nv, 5. * exp(-2.69 * sigma)) / (1. + 22.7 * pow(sigma, 1.5));
  vec3 col = mix(body, refl, F);
  float rough = sqrt(clamp(sigma * 1.35, .05, .6));
  col += uSunCol * sh * ggx(n, v, uSunDir, rough) * (.02 + .98 * pow(1. - sat(dot(v, normalize(v + uSunDir))), 5.));

  // 泡沫：岸线一圈一圈推进，前沿锐利、后面拖出网状的花边；礁石和桩脚只有一圈细边
  float dep = max(vPos.y - bed, 0.);
  vec2 q = p + sl * .5 + uClock * vec2(.02, .013);
  float coarse = smoothstep(.42, .86, texture(uNoise, q * .16).b);
  float web = max(coarse, .8 * smoothstep(.45, .85, texture(uNoise, q * .47 + .3).b));
  float phase = dep * 1.5 + uClock * .13 + patchy * 1.6 + texture(uNoise, p * .06).r * .9;
  float fr = fract(phase);
  float front = smoothstep(0., .07, fr) * smoothstep(.8, .07, fr);
  float shore = exp(-dep * 1.5) * front * (.16 + web) * 1.35 + smoothstep(.22, .0, dep) * .6;
  float contact = smoothstep(.065, .0, vert) * step(zw, zo) * smoothstep(.5, 1.5, toFloat) * smoothstep(50., 12., d);
  float cap = smoothstep(.62, 1.25, (a.w * .022 + b.w * .09) * amp + patchy * .35) * uSea.y;
  float foam = sat(max(shore - .06, contact * (.12 + .75 * web)) + cap * (.3 + web));
  vec3 froth = vec3(.80, .83, .82) * light / PI;
  col = mix(col, froth, foam * .92);

  // 近玻璃处压暗一点，让水面与玻璃的交线清楚
  col *= 1. - .35 * exp(-(toFloat - FLOAT_R) * 95.);
  emit(applyHaze(col, vPos, vRel), dn);
}
`;

/**
 * 水帘。position 是单位球上的方向。
 * FROM_INSIDE：我们在罩里，看罩外那片巨大的海压在玻璃上的侧面；否则是从外面看球里的水体。
 */
export const HULL_VERT = /* glsl */ `
${HEAD}
${SLOT}
${PROJECT}
in vec3 position;
uniform vec4 uSea;
uniform float uOuterClock;
out float vUnder;
${SEA}
void main() {
  vec3 p = position * HULL_R;
#ifdef FROM_INSIDE
  float top = swell(uFloatAt.xz + p.xz / 320., uOuterClock, uFloatAt.xz).x * uSea.w * 320.;
#else
  float top = sea(p.xz, -9.).x;
#endif
  // 高出水线的几圈收拢到水线上，上缘就是干净的几何边
  p.y = min(p.y, top);
  p.xz *= sqrt(max(HULL_R * HULL_R - p.y * p.y, 0.)) / max(length(p.xz), 1e-4);
  vUnder = top - p.y;
  project(p);
}
`;

export const HULL_FRAG = /* glsl */ `
${HEAD}
${SLOT}
${SKY}
${LIGHT}
${EMIT}
${BED}
in vec3 vPos;
in vec3 vRel;
in float vUnder;
uniform vec3 uSeaDeep;
/** 海底以下的剖面：上面一层沙，下面是一层层压实的泥，越往下越暗 */
vec3 strata(float deep, float az) {
  float layer = deep + 14. * texture(uNoise, vec2(az * .35, .2)).r + 2.4 * texture(uNoise, vec2(az * 1.7, .6)).g;
  float band = texture(uNoise, vec2(.31 + az * .03, layer * .013)).r;
  float seam = texture(uNoise, vec2(.77 + az * .05, layer * .06)).g;
  float grit = texture(uNoise, vec2(az * 5.5, deep * .085)).g * .6;
  grit += texture(uNoise, vec2(az * 17., deep * .27)).r * .4;
  vec3 c = mix(vec3(.12, .092, .066), vec3(.27, .215, .145), smoothstep(.3, .7, band));
  c *= mix(.72, 1.12, smoothstep(.35, .5, seam));
  c = mix(vec3(.40, .345, .25), c, smoothstep(.6, 3.4, deep + (grit - .5) * 2.2));
  return c * (.6 + .8 * grit) * exp(-deep / 34.);
}
void main() {
  if (uMirror > .5 && vPos.y < -.02) discard;
  float dn = length(vRel);
  vec3 rd = vRel / dn;
#ifdef FROM_INSIDE
  float scale = 9.;
#else
  float scale = 14.;
#endif
  float under = vUnder;
  vec3 up = vec3(0., 1., 0.);
  vec3 light = uSunCol * max(uSunDir.y, .08) + ambient(up);
  float az = atan(vPos.x, vPos.z);
  float t = uClock;
  float rays = texture(uNoise, vec2(az * 2.2 + under * .004, t * .004)).r * .6;
  rays += texture(uNoise, vec2(az * 7.1, t * .007 + .5)).g * .4;
  vec3 deep = uSeaDeep * light;
  vec3 near = (uSeaDeep * 1.6 + vec3(.01, .05, .05)) * light;
  vec3 col = mix(deep * .5, near, exp(-under / scale)) * (.72 + .6 * rays);
#ifndef FROM_INSIDE
  float buried = bedAt(vPos.xz) - vPos.y;
  if (buried > 0.) col = strata(buried, az) * light * .3;
#endif
  // 水线处的弯月面：一条细亮线
  col += light * vec3(.10, .17, .16) * exp(-under / (scale * .035));
  vec3 n = normalize(vPos);
#ifdef FROM_INSIDE
  n = -n;
#endif
  float fr = pow(1. - sat(dot(n, -rd)), 4.);
  col = mix(col, skyRefl(reflect(rd, n), .15) * .8, fr * .5);
  emit(applyHaze(col, vPos, vRel), dn);
}
`;
