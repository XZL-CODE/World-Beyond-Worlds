/**
 * 云的全景图。体积云逐像素步进太贵，所以画进一张全景图里，每帧只算几条，
 * 算完一整张再和上一张慢慢叠化；天空的渐变底色不进图，换时辰时可以立刻响应。
 * 存的是预乘颜色 + 透射率。
 */
import {
  ClampToEdgeWrapping,
  HalfFloatType,
  LinearFilter,
  LinearMipmapLinearFilter,
  RepeatWrapping,
  WebGLRenderTarget,
  type RawShaderMaterial,
} from 'three';
import { Blit, SCREEN_VERT, material, u, type Uniforms } from './gpu.ts';
import { HEAD, SKY } from './glsl.ts';

const FRAG = /* glsl */ `
#define DOME_R 80.
${HEAD}
uniform vec3 uCam;
uniform float uK;
uniform float uGiant;
${SKY}
uniform sampler3D uVolume;
/** 覆盖率, 云底高度, 云顶高度, 风移 */
uniform vec4 uCloud;
uniform vec3 uCloudSun;
uniform vec3 uCloudAmb;
uniform vec3 uCloudDir;
uniform float uCirrus;
in vec2 vUv;
out vec4 outColor;

const float EARTH = 520.;

float shell(vec3 d, float h) {
  float b = d.y * EARTH;
  return -b + sqrt(b * b + 2. * EARTH * h + h * h);
}
float altitude(vec3 p) { return length(p + vec3(0., EARTH, 0.)) - EARTH; }

float density(vec3 p, bool fine) {
  float h = (altitude(p) - uCloud.y) / (uCloud.z - uCloud.y);
  if (h <= 0. || h >= 1.) return 0.;
  vec3 q = p + vec3(uCloud.w, 0., uCloud.w * .35);
  float field = textureLod(uNoise, q.xz * .0105, 0.).r * .7 + textureLod(uNoise, q.zx * .034 + .3, 0.).g * .3;
  float far = smoothstep(3., 16., length(p.xz));
  float cover = uCloud.x * mix(.72, 1.1, far) + (field - .5) * 1.15;
  float shape = smoothstep(0., .07, h) * (1. - smoothstep(.1 + .75 * sat(field * 1.5 - .25), 1., h));
  float n = textureLod(uVolume, q * vec3(.115, .16, .115), 0.).r;
  // 云要成片：离开大块云的地方，零星的小团收掉
  float mass = smoothstep(.34, .60, field + .3 * (uCloud.x - .45));
  float d = n * shape - (1. - cover) * .74 - (1. - mass) * .5;
  if (d <= 0.) return 0.;
  if (fine) {
    float e = textureLod(uVolume, q * .47 + n * .12, 0.).r * .65 + textureLod(uVolume, q * 1.31, 0.).r * .35;
    d -= (1. - e) * .27 * (1. - sat(d * 2.2));
  }
  return sat(d * 3.4);
}
float hg(float c, float g) { return (1. - g * g) / (4. * PI * pow(1. + g * g - 2. * g * c, 1.5)); }

void main() {
  float az = (vUv.x - .5) * 2. * PI;
  float y = vUv.y * vUv.y;
  float r = sqrt(1. - y * y);
  vec3 d = vec3(sin(az) * r, y, cos(az) * r);

  vec3 col = vec3(0.);
  float T = 1.;
  float t0 = shell(d, uCloud.y), t1 = min(shell(d, uCloud.z), t0 + 22.);
  float c = dot(d, uCloudDir);
  float phase = mix(hg(c, .72), hg(c, -.22), .45) * 4. * PI * .55 + .3;
  const int N = 60;
  float dt = (t1 - t0) / float(N);
  float t = t0 + dt * hash12(gl_FragCoord.xy + 7.);
  for (int i = 0; i < N; i++) {
    vec3 p = d * t;
    float rho = density(p, true);
    if (rho > .002) {
      float od = 0., st = .12;
      vec3 q = p;
      for (int k = 0; k < 6; k++) {
        q += uCloudDir * st;
        od += density(q, k < 2) * st;
        st *= 1.7;
      }
      float h = sat((altitude(p) - uCloud.y) / (uCloud.z - uCloud.y));
      float beer = max(exp(-od * 5.2), .34 * exp(-od * 1.25));
      float powder = 1. - .62 * exp(-rho * 5.);
      vec3 L = uCloudSun * beer * powder * phase + uCloudAmb * mix(.42, 1.05, h);
      float a = 1. - exp(-rho * dt * 7.);
      float air = exp(-t / 24.);
      col += T * a * mix(skyBase(d, 0.), L, air);
      T *= 1. - a;
      if (T < .01) break;
    }
    t += dt;
  }
  // 高空卷云：几道被风拉长的丝
  if (uCirrus > .001 && d.y > .03) {
    vec2 q = d.xz / (d.y + .12) * .06 + uCloud.w * .004;
    float w = textureLod(uNoise, q * vec2(.6, 2.6) + .2 * textureLod(uNoise, q * .8, 0.).rg, 0.).r;
    float m = textureLod(uNoise, q * .45 + .4, 0.).g;
    float a = uCirrus * smoothstep(.42, .95, w) * smoothstep(.35, .75, m) * smoothstep(.03, .3, d.y);
    col += T * a * (uCloudSun * (.35 + .4 * hg(c, .6)) + uCloudAmb * .8);
    T *= 1. - a;
  }
  outColor = vec4(col, T);
}
`;

export class SkyPano {
  private readonly targets: WebGLRenderTarget[];
  private readonly mat: RawShaderMaterial;
  private readonly w: number;
  private readonly h: number;
  private strip = 0;
  private fade = 1;
  /** 正在叠化的两张与正在绘制的一张 */
  private a = 0;
  private b = 1;
  private c = 2;
  private readonly shared: Uniforms;
  /** 云的参数，由引擎每帧写入 */
  readonly own: Uniforms;
  private readonly strips: number;

  constructor(shared: Uniforms, own: Uniforms, width = 3072, strips = 48) {
    this.w = width;
    this.h = width / 4;
    this.strips = strips;
    this.shared = shared;
    this.own = own;
    this.targets = [0, 1, 2].map(
      () =>
        new WebGLRenderTarget(this.w, this.h, {
          type: HalfFloatType,
          depthBuffer: false,
          generateMipmaps: true,
          minFilter: LinearMipmapLinearFilter,
          magFilter: LinearFilter,
          wrapS: RepeatWrapping,
          wrapT: ClampToEdgeWrapping,
        }),
    );
    this.mat = material({
      name: 'clouds',
      vert: SCREEN_VERT,
      frag: FRAG,
      uniforms: [shared, own, { uCam: u([0, 0, 0]), uK: u(1), uGiant: u(0) }],
      depthTest: false,
      depthWrite: false,
    });
    this.bind();
  }

  private bind(): void {
    this.shared.uSkyA.value = this.targets[this.a].texture;
    this.shared.uSkyB.value = this.targets[this.b].texture;
    this.shared.uSkyMix.value = this.fade;
  }

  /** 立刻把整张天空算完（开场和截图时用） */
  fill(blit: Blit): void {
    const t = this.targets[this.b];
    t.scissorTest = false;
    blit.run(this.mat, t);
    this.fade = 1;
    this.strip = 0;
    this.bind();
  }

  /** 每帧推进一条；整张算完后轮换 */
  step(blit: Blit): void {
    const t = this.targets[this.c];
    const x0 = Math.round((this.strip / this.strips) * this.w);
    const x1 = Math.round(((this.strip + 1) / this.strips) * this.w);
    t.scissorTest = true;
    t.scissor.set(x0, 0, x1 - x0, this.h);
    blit.run(this.mat, t);
    this.strip++;
    this.fade = Math.min(1, this.fade + 1 / this.strips);
    if (this.strip >= this.strips) {
      this.strip = 0;
      this.fade = 0;
      [this.a, this.b, this.c] = [this.b, this.c, this.a];
    }
    this.bind();
  }
}
