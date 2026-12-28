# World Beyond Worlds 界外有界

An open-world game in the making, built with Godot: a universe of worlds nested inside one another. Explore a world, level up, and rise into the larger one that contains it.

用 Godot 开发中的开放世界游戏：界外有界，一个世界套着一个世界。探索一个世界，升级，再升入容纳它的那个更大的世界。

## 方向

- 一个宏大的、层层嵌套的宇宙，玩家可以一直探索、一直升级。
- 每个新的世界都是更高的一层存在，也都是一个完整的世界。
- 喜欢参考场景的风景和建模风格，希望延续下去；不做「找不同」。

其余都开放：世界怎么嵌套、玩什么、长什么样，自由发挥。

还没有游戏代码。

## 参考场景

`reference/one-small-discrepancy/` 是先前用 Three.js 做的场景，完整，可以单独运行。它只供找灵感，有用的随便取，用不上的不必理会。

```bash
cd reference/one-small-discrepancy
```

```bash
npm install
```

```bash
npm run dev
```

想知道某样东西是怎么做的，可以从这些文件看起，路径从参考场景的 `src/` 算起：

| 内容                   | 位置                                                                 |
| ---------------------- | -------------------------------------------------------------------- |
| 天空、云、时辰配色     | `render/sky.ts`、`story/looks.ts`                                    |
| 水面                   | `render/ocean.ts`、`render/water.ts`                                 |
| 材质、贴图、后期       | `render/solid.ts`、`render/textures.ts`、`render/post.ts`            |
| 树、石头、草叶         | `world/island/tree.ts`、`world/island/rocks.ts`、`render/foliage.ts` |
| 建模工具、噪声、随机数 | `world/kit.ts`、`world/mesh.ts`、`world/noise.ts`、`world/rng.ts`    |
| 嵌套世界的换算与画法   | `world/scale.ts`、`render/engine.ts`、`render/slot.ts`               |

着色器是 GLSL ES 3.0，和 Godot 的着色语言相近。`reference/` 里放了 `.gdignore`，Godot 不会导入这个目录。
