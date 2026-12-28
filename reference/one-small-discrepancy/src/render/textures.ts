/** 程序化贴图：噪声与云的体数据在 CPU 上算，岩石和木纹在显卡上合成，全部可平铺。 */
import {
  Data3DTexture,
  DataTexture,
  FloatType,
  LinearFilter,
  LinearMipmapLinearFilter,
  NearestFilter,
  RedFormat,
  RepeatWrapping,
  RGBAFormat,
  UnsignedByteType,
  WebGLRenderTarget,
  type Texture,
  type WebGLRenderer,
} from 'three';
import { hash2, hash3 } from '../world/noise.ts';
import { ROCK_SLOPE } from './glsl.ts';
import { Blit, SCREEN_VERT, material, u, type Uniforms } from './gpu.ts';

const fade = (t: number) => t * t * t * (t * (t * 6 - 15) + 10);

/** 周期值噪声 */
function tile2(x: number, y: number, per: number, seed: number): number {
  const ix = Math.floor(x);
  const iy = Math.floor(y);
  const fx = fade(x - ix);
  const fy = fade(y - iy);
  const w = (v: number) => ((v % per) + per) % per;
  const h = (i: number, j: number) => hash2(w(i), w(j), seed);
  const a = h(ix, iy) + (h(ix + 1, iy) - h(ix, iy)) * fx;
  const b = h(ix, iy + 1) + (h(ix + 1, iy + 1) - h(ix, iy + 1)) * fx;
  return a + (b - a) * fy;
}

/** RGBA：两组分形噪声、细胞噪声、白噪声。256²，可平铺 */
export function noiseTexture(): DataTexture {
  const n = 256;
  const data = new Uint8Array(n * n * 4);
  const fbm = (x: number, y: number, per: number, seed: number) => {
    let sum = 0;
    let amp = 0.5;
    for (let o = 0; o < 5; o++) {
      sum += amp * tile2(x * per, y * per, per, seed + o);
      per *= 2;
      amp *= 0.5;
    }
    return sum / 0.97;
  };
  const cells = 12;
  const worley = (x: number, y: number) => {
    const px = x * cells;
    const py = y * cells;
    let best = 9;
    for (let j = -1; j <= 1; j++) {
      for (let i = -1; i <= 1; i++) {
        const cx = Math.floor(px) + i;
        const cy = Math.floor(py) + j;
        const wx = ((cx % cells) + cells) % cells;
        const wy = ((cy % cells) + cells) % cells;
        const dx = cx + hash2(wx, wy, 71) - px;
        const dy = cy + hash2(wx, wy, 72) - py;
        best = Math.min(best, dx * dx + dy * dy);
      }
    }
    return Math.sqrt(best);
  };
  for (let j = 0; j < n; j++) {
    for (let i = 0; i < n; i++) {
      const k = (j * n + i) * 4;
      const x = i / n;
      const y = j / n;
      const contrast = (v: number) => Math.min(1, Math.max(0, (v - 0.5) * 1.7 + 0.5));
      data[k] = contrast(fbm(x, y, 5, 3)) * 255;
      data[k + 1] = contrast(fbm(x, y, 7, 40)) * 255;
      data[k + 2] = Math.min(1, worley(x, y)) * 255;
      data[k + 3] = hash2(i, j, 99) * 255;
    }
  }
  const t = new DataTexture(data, n, n, RGBAFormat, UnsignedByteType);
  t.wrapS = t.wrapT = RepeatWrapping;
  t.magFilter = LinearFilter;
  t.minFilter = LinearMipmapLinearFilter;
  t.generateMipmaps = true;
  t.needsUpdate = true;
  return t;
}

/** 立方体十二条棱的方向 */
const GRADIENTS: [number, number, number][] = [-1, 1].flatMap((a) =>
  [-1, 1].flatMap((b): [number, number, number][] => [
    [a, b, 0],
    [a, 0, b],
    [0, a, b],
  ]),
);

/** 云的密度基底：低频梯度噪声与细胞噪声混合，64³ 可平铺 */
export function cloudVolume(): Data3DTexture {
  const n = 64;
  const data = new Uint8Array(n * n * n);
  const wrap = (v: number, p: number) => ((v % p) + p) % p;
  // 梯度噪声：格点上存方向而不是数值，云团才不会长成一块块方的
  const gradient = (x: number, y: number, z: number, per: number, seed: number) => {
    const ix = Math.floor(x);
    const iy = Math.floor(y);
    const iz = Math.floor(z);
    const [dx, dy, dz] = [x - ix, y - iy, z - iz];
    const [fx, fy, fz] = [fade(dx), fade(dy), fade(dz)];
    const g = (i: number, j: number, k: number) => {
      const h = hash3(wrap(ix + i, per), wrap(iy + j, per), wrap(iz + k, per), seed);
      const [gx, gy, gz] = GRADIENTS[Math.floor(h * GRADIENTS.length)];
      return gx * (dx - i) + gy * (dy - j) + gz * (dz - k);
    };
    const l = (k: number) => {
      const a = g(0, 0, k) + (g(1, 0, k) - g(0, 0, k)) * fx;
      const b = g(0, 1, k) + (g(1, 1, k) - g(0, 1, k)) * fx;
      return a + (b - a) * fy;
    };
    const a = l(0);
    return 0.5 + 1.05 * (a + (l(1) - a) * fz);
  };
  // 每一档细胞噪声的特征点先算好
  const points = (per: number, seed: number) => {
    const p = new Float32Array(per * per * per * 3);
    for (let i = 0; i < p.length; i++) p[i] = hash2(i, seed, 5);
    return p;
  };
  const sets = [4, 8, 16].map((per, i) => ({ per, p: points(per, 60 + i) }));
  const worley = (x: number, y: number, z: number, s: { per: number; p: Float32Array }) => {
    const { per, p } = s;
    const px = x * per;
    const py = y * per;
    const pz = z * per;
    const [cx, cy, cz] = [Math.floor(px), Math.floor(py), Math.floor(pz)];
    let best = 9;
    for (let k = -1; k <= 1; k++) {
      for (let j = -1; j <= 1; j++) {
        for (let i = -1; i <= 1; i++) {
          const id = (wrap(cz + k, per) * per * per + wrap(cy + j, per) * per + wrap(cx + i, per)) * 3;
          const dx = cx + i + p[id] - px;
          const dy = cy + j + p[id + 1] - py;
          const dz = cz + k + p[id + 2] - pz;
          best = Math.min(best, dx * dx + dy * dy + dz * dz);
        }
      }
    }
    return 1 - Math.min(1, Math.sqrt(best));
  };
  for (let k = 0; k < n; k++) {
    for (let j = 0; j < n; j++) {
      for (let i = 0; i < n; i++) {
        const x = i / n;
        const y = j / n;
        const z = k / n;
        const base =
          gradient(x * 4, y * 4, z * 4, 4, 7) * 0.6 +
          gradient(x * 8, y * 8, z * 8, 8, 8) * 0.28 +
          gradient(x * 16, y * 16, z * 16, 16, 9) * 0.12;
        const w = worley(x, y, z, sets[0]) * 0.62 + worley(x, y, z, sets[1]) * 0.26 + worley(x, y, z, sets[2]) * 0.12;
        data[(k * n + j) * n + i] = Math.min(1, Math.max(0, base * 0.55 + w * 0.62 - 0.012)) * 255;
      }
    }
  }
  const t = new Data3DTexture(data, n, n, n);
  t.format = RedFormat;
  t.type = UnsignedByteType;
  t.wrapS = t.wrapT = t.wrapR = RepeatWrapping;
  t.magFilter = t.minFilter = LinearFilter;
  t.unpackAlignment = 1;
  t.needsUpdate = true;
  return t;
}

const TILE_NOISE = /* glsl */ `
precision highp float;
precision highp int;
in vec2 vUv;
out vec4 outColor;
float h2(ivec2 i, int per, int seed) {
  i = ((i % per) + per) % per;
  uvec2 q = uvec2(i) * uvec2(1597334673u, 3812015801u) + uint(seed) * 912271u;
  uint n = (q.x ^ q.y) * 1597334673u;
  n = (n ^ (n >> 15)) * 2246822519u;
  return float(n ^ (n >> 13)) * (1. / 4294967295.);
}
float vn(vec2 p, int per, int seed) {
  ivec2 i = ivec2(floor(p));
  vec2 f = fract(p);
  f = f * f * f * (f * (f * 6. - 15.) + 10.);
  return mix(mix(h2(i, per, seed), h2(i + ivec2(1, 0), per, seed), f.x),
             mix(h2(i + ivec2(0, 1), per, seed), h2(i + ivec2(1, 1), per, seed), f.x), f.y);
}
float fbm(vec2 uv, int per, int oct, int seed) {
  float s = 0., a = .5, n = 0.;
  for (int i = 0; i < oct; i++) {
    s += a * vn(uv * float(per), per, seed + i);
    n += a;
    a *= .5;
    per *= 2;
  }
  return s / n;
}
`;

/**
 * 节理岩面的高度，单位是贴图边长，所以求出来的导数就是真实坡度。
 * 每个单元是一块随机倾斜的平面，单元之间平滑过渡成台阶，三档大小叠在一起。
 */
const ROCK_HEIGHT = /* glsl */ `
${TILE_NOISE}
float facet(vec2 uv, int per, int seed, float tilt, float ledge, out float edge) {
  vec2 p = uv * float(per);
  ivec2 c = ivec2(floor(p));
  float ds[9];
  float hs[9];
  float f1 = 9., f2 = 9.;
  int n = 0;
  for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
    ivec2 g = c + ivec2(i, j);
    vec2 d = p - vec2(g) - .1 - .8 * vec2(h2(g, per, seed), h2(g, per, seed + 1));
    vec2 k = vec2(h2(g, per, seed + 2), h2(g, per, seed + 3)) * 2. - 1.;
    float l = length(d);
    hs[n] = (h2(g, per, seed + 4) - .5) * ledge + dot(d, k) * tilt;
    ds[n] = l;
    n++;
    if (l < f1) { f2 = f1; f1 = l; } else if (l < f2) f2 = l;
  }
  edge = f2 - f1;
  float s = 0., w = 0.;
  for (int i = 0; i < 9; i++) {
    float k = exp((f1 - ds[i]) * 30.);
    s += k * hs[i];
    w += k;
  }
  return s / w / float(per);
}
void main() {
  vec2 uv = vUv;
  vec2 w = uv + .034 * (vec2(fbm(uv, 4, 4, 11), fbm(uv, 4, 4, 23)) - .5);
  float ea, eb, ec;
  float h = facet(w, 5, 31, .80, .62, ea);
  h += facet(w + .01 * h, 13, 47, .62, .55, eb) * .85;
  h += facet(w, 34, 59, .5, .45, ec) * .7;
  // 只有一部分棱裂开
  float open = smoothstep(.42, .68, fbm(uv, 7, 3, 83));
  h -= smoothstep(.055, 0., ea) * .013 * (.25 + open);
  h -= smoothstep(.06, 0., eb) * .0045 * open;
  h += (fbm(uv, 11, 6, 5) - .5) * .017;
  outColor = vec4(h, 0., 0., 1.);
}
`;

/** r 反照率变化, g 凹凸（0.5 为平），ba 坡度的相反数 / ROCK_SLOPE */
const ROCK_FINISH = /* glsl */ `
${TILE_NOISE}
uniform sampler2D uTex;
float at(int x, int y) {
  ivec2 n = textureSize(uTex, 0);
  return texelFetch(uTex, (ivec2(gl_FragCoord.xy) + ivec2(x, y) + n) % n, 0).r;
}
void main() {
  float N = float(textureSize(uTex, 0).x);
  float h = at(0, 0);
  vec2 g = vec2(at(1, 0) - at(-1, 0), at(0, 1) - at(0, -1)) * N * .5;
  int k = int(N / 340.), K = int(N / 64.);
  float tight = (at(k, 0) + at(-k, 0) + at(0, k) + at(0, -k)) * .25 - h;
  float wide = (at(K, 0) + at(-K, 0) + at(0, K) + at(0, -K) + at(K, K) + at(-K, K) + at(K, -K) + at(-K, -K)) * .125 - h;
  float cav = .5 - tight * 62. - wide * 11.;
  float big = fbm(vUv, 3, 6, 90), fine = fbm(vUv, 40, 4, 95);
  float alb = .5 + (big - .5) * .9 + (fine - .5) * .55;
  outColor = vec4(clamp(alb, 0., 1.), clamp(cav, 0., 1.), clamp(-g / ${ROCK_SLOPE.toFixed(2)} * .5 + .5, 0., 1.));
}
`;

/** 木纹：u 顺纹 1.6 米，v 横纹 0.4 米。rg = 明暗、粗糙，ba = 法线 */
const WOOD = /* glsl */ `
${TILE_NOISE}
float vn2(vec2 p, ivec2 per, int seed) {
  ivec2 i = ivec2(floor(p));
  vec2 f = fract(p);
  f = f * f * (3. - 2. * f);
  #define H(a, b) h2(ivec2(((i.x + a) % per.x + per.x) % per.x, ((i.y + b) % per.y + per.y) % per.y), 100000, seed)
  return mix(mix(H(0, 0), H(1, 0), f.x), mix(H(0, 1), H(1, 1), f.x), f.y);
}
float grain(vec2 uv) {
  float warp = vn2(uv * vec2(3., 4.), ivec2(3, 4), 5) + .5 * vn2(uv * vec2(7., 9.), ivec2(7, 9), 6);
  float r = uv.y * 13. + warp * 2.6;
  float rings = pow(.5 + .5 * sin(r * 6.2831853), 2.2);
  float fib = vn2(uv * vec2(9., 210.), ivec2(9, 210), 7) * .6 + vn2(uv * vec2(24., 480.), ivec2(24, 480), 8) * .4;
  return rings * .45 + fib * .55;
}
void main() {
  vec2 e = vec2(1. / 1024., 1. / 512.);
  float g = grain(vUv), gx = grain(vUv + vec2(e.x, 0.)), gy = grain(vUv + vec2(0., e.y));
  float pore = smoothstep(.72, .9, vn2(vUv * vec2(22., 330.), ivec2(22, 330), 9));
  float tone = mix(1., .62, g) * mix(1., .72, pore);
  tone *= .88 + .24 * vn2(vUv * vec2(2., 3.), ivec2(2, 3), 12);
  vec2 n = vec2((g - gx) * .8, (g - gy) * 1.4);
  outColor = vec4(clamp(tone * .8, 0., 1.), .5 + g * .3, clamp(n * .5 + .5, 0., 1.));
}
`;

function tileTarget(renderer: WebGLRenderer, w: number, h: number): WebGLRenderTarget {
  return new WebGLRenderTarget(w, h, {
    depthBuffer: false,
    generateMipmaps: true,
    minFilter: LinearMipmapLinearFilter,
    magFilter: LinearFilter,
    wrapS: RepeatWrapping,
    wrapT: RepeatWrapping,
    anisotropy: Math.min(8, renderer.capabilities.getMaxAnisotropy()),
  });
}

function run(blit: Blit, name: string, frag: string, target: WebGLRenderTarget, uniforms: Uniforms = {}): void {
  const m = material({ name, vert: SCREEN_VERT, frag, uniforms: [uniforms], depthTest: false, depthWrite: false });
  blit.run(m, target);
  m.dispose();
}

export function rockTexture(renderer: WebGLRenderer, blit: Blit, size: number): Texture {
  const height = new WebGLRenderTarget(size, size, {
    type: FloatType,
    format: RedFormat,
    depthBuffer: false,
    minFilter: NearestFilter,
    magFilter: NearestFilter,
  });
  run(blit, 'rock-height', ROCK_HEIGHT, height);
  const out = tileTarget(renderer, size, size);
  run(blit, 'rock', ROCK_FINISH, out, { uTex: u(height.texture) });
  height.dispose();
  return out.texture;
}

export function woodTexture(renderer: WebGLRenderer, blit: Blit): Texture {
  const out = tileTarget(renderer, 1024, 512);
  run(blit, 'wood', WOOD, out);
  return out.texture;
}
