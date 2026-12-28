/** 路边的纸灯笼。只有一个形状，位置由访客的目光决定。aux.y 是纸罩的透亮程度。 */
import { box, extrude, lathe, type V2 } from '../kit.ts';
import { hex, Sink, tint, type MeshData } from '../mesh.ts';
import { C } from '../palette.ts';

/** 灯芯离地高度 */
export const WICK = 0.66;

export function buildLantern(): MeshData {
  const s = new Sink(null);
  const red = { color: C.vermilion, rough: 0.6 };
  const wood = { color: tint(C.iron, 1.6), rough: 0.8 };
  s.add(box(0.07, 0.56, 0.07, { r: 0.008 }).move(0, 0.2, 0), wood);
  s.add(box(0.25, 0.035, 0.25, { r: 0.008 }).move(0, 0.495, 0), red);
  const paper = hex(0xf4e6cc);
  for (let k = 0; k < 4; k++) {
    // 每面纸分三行，中段最亮
    const face = box(0.196, 0.29, 0.004, { r: 0, div: [2, 6, 1] })
      .move(0, WICK, 0.1)
      .rotY((k * Math.PI) / 2);
    s.add(face, {
      color: paper,
      rough: 0.95,
      aux: (p) => [0, 1.15 - 2.6 * Math.abs(p[1] - WICK + 0.02) - 0.9 * Math.min(Math.abs(p[0]), Math.abs(p[2])), 0],
    });
    const a = (k * Math.PI) / 2 + Math.PI / 4;
    s.add(box(0.018, 0.31, 0.018, { r: 0.003 }).move(Math.sin(a) * 0.143, WICK, Math.cos(a) * 0.143), red);
  }
  const roof: V2[] = [
    [-0.2, 0],
    [0.2, 0],
    [0.17, 0.035],
    [-0.17, 0.035],
  ];
  s.add(extrude(roof, 0.4, { bevel: 0.004 }).move(0, 0.815, -0.2), red);
  s.add(
    lathe(
      [
        [0.125, 0],
        [0.03, 0.075],
        [0.018, 0.11],
        [0, 0.115],
      ],
      { seg: 4, crease: 0.2 },
    )
      .rotY(Math.PI / 4)
      .move(0, 0.848, 0),
    red,
  );
  return s.done();
}
