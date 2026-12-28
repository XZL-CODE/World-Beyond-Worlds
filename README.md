# World Beyond Worlds 界外有界

An open-world game in the making: a universe of worlds nested inside one another. Explore a world, level up, and rise into the larger one that contains it.

开发中的开放世界游戏：界外有界，一个世界套着一个世界。探索一个世界，升级，再升入容纳它的那个更大的世界。

## 方向

- 一个宏大的、层层嵌套的宇宙，玩家可以一直探索、一直升级。
- 每个新的世界都是更高的一层存在。
- 每一层都是一个完整的世界，不沿用参考场景里「海上一座岛」的设定。
- 保留参考场景的风景和建模风格，不做「找不同」。

## 现状

需求还没有定，也还没有游戏代码。下一步是把需求写清楚。

## 参考场景

`reference/one-small-discrepancy/` 是先前做的 Three.js 场景，完整，可以单独运行。用它来看风格、取零件，新游戏不在它上面改。

```bash
cd reference/one-small-discrepancy
```

```bash
npm install
```

```bash
npm run dev
```

可以取用的零件，路径都从参考场景的 `src/` 算起：

| 零件                     | 位置                                                                 |
| ------------------------ | -------------------------------------------------------------------- |
| 建模工具、噪声、随机数   | `world/kit.ts`、`world/mesh.ts`、`world/noise.ts`、`world/rng.ts`    |
| 树、石头、草叶           | `world/island/tree.ts`、`world/island/rocks.ts`、`render/foliage.ts` |
| 天空、云、时辰配色       | `render/sky.ts`、`story/looks.ts`                                    |
| 材质、贴图、后期         | `render/solid.ts`、`render/textures.ts`、`render/post.ts`            |
| 水面                     | `render/ocean.ts`、`render/water.ts`                                 |
| 嵌套世界的换算与画法     | `world/scale.ts`、`render/engine.ts`、`render/slot.ts`               |
| 声音、双语切换、画质调节 | `story/audio.ts`、`lang.ts`、`ui/pace.ts`                            |

不在它上面改的原因：

- 它的世界只有边长 166 米的一张固定地图，地面、草和水的着色器都从这张图取数。
- 三层世界共用同一份几何和贴图，做不出各不相同的世界。
- 镜头沿固定路线前进，没有行走、碰撞和存档。
