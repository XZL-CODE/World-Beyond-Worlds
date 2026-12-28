/** 西南海面上的石拱门，镜头会从中穿过。高度场做不出悬空的形状，所以单独建模。 */
import { add, curve, mul, norm, smoothNormals, tube, type Part } from '../kit.ts';
import type { Sink } from '../mesh.ts';
import { fbm3, smoothstep, vnoise3 } from '../noise.ts';
import type { V3 } from '../scale.ts';

/** 两个柱脚；拱洞的中心线与两脚连线垂直 */
export const ARCH = { a: [-50.5, -4.5, 34.2] as V3, b: [-40.2, -4.5, 25.6] as V3, top: 8.6 };

export function buildArch(rock: Sink): void {
  const { a, b, top } = ARCH;
  const mid = mul(add(a, b), 0.5);
  const spine = curve(
    [
      a,
      [a[0] + 0.7, 0.6, a[2] - 0.4],
      [a[0] * 0.82 + b[0] * 0.18, top * 0.72, a[2] * 0.82 + b[2] * 0.18],
      [mid[0] - 0.4, top, mid[2] + 0.5],
      [b[0] * 0.8 + a[0] * 0.2, top * 0.86, b[2] * 0.8 + a[2] * 0.2],
      [b[0] - 0.3, 1.0, b[2] + 0.5],
      b,
    ],
    30,
  );
  const width = (t: number) => 1.75 + 1.9 * Math.pow(Math.abs(t - 0.56) * 2, 1.7) + 0.45 * Math.sin(t * 9 + 1);
  const part = tube(spine, width, { seg: 128, caps: false, oval: [0.8, 1.25], up: [0, 1, 0] });
  carve(part);
  rock.add(part, { color: [1, 1, 1], rough: 1, density: 7 });
}

/** 层理 + 节理 + 细碎起伏 */
function carve(p: Part): void {
  for (let i = 0; i < p.pos.length; i += 3) {
    const q: V3 = [p.pos[i], p.pos[i + 1], p.pos[i + 2]];
    const n = norm([p.nrm[i], p.nrm[i + 1], p.nrm[i + 2]]);
    const big = 1.5 * fbm3(q[0] * 0.27, q[1] * 0.27, q[2] * 0.27, 3, 61);
    const band = q[1] * 0.9 + 0.8 * fbm3(q[0] * 0.2, q[1] * 0.2, q[2] * 0.2, 2, 62);
    const f = band - Math.floor(band);
    const ledge = 0.42 * (smoothstep(0.2, 0.8, f) - f);
    const crack = Math.abs(vnoise3(q[0] * 0.8, q[1] * 0.5, q[2] * 0.8, 63) - 0.5);
    const fine = 0.12 * fbm3(q[0] * 1.9, q[1] * 1.9, q[2] * 1.9, 4, 64);
    const k = big + ledge + fine - 0.34 * Math.max(0, 1 - crack * 14);
    p.pos[i] = q[0] + n[0] * k;
    p.pos[i + 1] = q[1] + n[1] * k * 0.8;
    p.pos[i + 2] = q[2] + n[2] * k;
  }
  smoothNormals(p, 1e-4);
}
