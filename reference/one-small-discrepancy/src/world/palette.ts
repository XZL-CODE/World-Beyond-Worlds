/**
 * 固定物件的用色。基调取自新版画（shin-hanga）的雾、海和木色；
 * 朱红只留给「小世界与大世界的差别」，其它物件一律不用红。
 */
import { hex } from './mesh.ts';

export const C = {
  white: hex(0xe4e1d6),
  whitewash: hex(0xdedbd0),
  slate: hex(0x33393b),
  stone: hex(0x96948a),
  iron: hex(0x1b1d1f),
  trim: hex(0x2f3b3d),
  verdigris: hex(0x4b6a64),
  brass: hex(0xc9a45c),
  steel: hex(0xb9bec2),

  oak: hex(0xc79f68),
  beech: hex(0xd9b988),
  driftwood: hex(0x8c8375),
  piling: hex(0x5d554a),
  cedar: hex(0x8a6a48),
  cord: hex(0xcdb98f),
  tarred: hex(0x54483a),
  canvas: hex(0xd8cfb8),
  hull: hex(0xd9d8cf),
  hullBlue: hex(0x2d4a4d),

  bark: hex(0x4b423b),
  pineBark: hex(0x4a3b30),

  whaleBack: hex(0x25313a),
  whaleBelly: hex(0xc9cdca),

  vermilion: hex(0xd63a1c),
} as const;
