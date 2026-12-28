/**
 * 自相似世界的坐标约定。
 *
 * 只有一种空间：world，单位米，海面 y = 0，-z 是从玻璃浮球望向岛的方向。
 * world(n) 的海上漂着一只玻璃浮球，球里装着整个 world(n+1)：
 *   p_world(n) = FLOAT + S * p_world(n+1)
 * 层与层之间只有缩放和平移，没有旋转，而且所有海面共面（FLOAT.y = 0），
 * 所以球里的小岛和它背后的大岛朝向相同，可以直接对照。
 */
export type V3 = [number, number, number];

/** 相邻两层的比例 1:320 */
export const S = 1 / 320;

/** 玻璃内半径（世界单位）。放在外面一层看，是直径 50cm 的浮球 */
export const DOME_R = 80;

/** 玻璃外半径 */
export const GLASS_R = 81.6;

/** 浮球球心在它所在的世界里的位置：码头尽头外侧的水面上 */
export const FLOAT: V3 = [4.6, 0, 50.6];

/** 相似变换的不动点：无论往里走多少层，镜头都收敛到这一点。p = FLOAT + S * p */
export const FIXED: V3 = [FLOAT[0] / (1 - S), 0, FLOAT[2] / (1 - S)];

/** 往里走一层，镜头到不动点的距离缩小 320 倍 */
export const LOG_SCALE = Math.log(1 / S);

/** 球里的世界 → 外面一层 */
export const outward = (p: V3): V3 => [FLOAT[0] + S * p[0], FLOAT[1] + S * p[1], FLOAT[2] + S * p[2]];

/** 外面一层 → 球里的世界 */
export const inward = (p: V3): V3 => [(p[0] - FLOAT[0]) / S, (p[1] - FLOAT[1]) / S, (p[2] - FLOAT[2]) / S];

/** 点到浮球球心的距离（外层单位） */
export const toFloat = (p: V3): number => Math.hypot(p[0] - FLOAT[0], p[1] - FLOAT[1], p[2] - FLOAT[2]);
