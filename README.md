# 界外有界 · World Beyond Worlds

![天的外头有人划船经过 Someone is rowing past, outside the sky](docs/pictures/passer.jpg)

一个小小的旅人，提着一盏灯，在一座码头的尽头醒来。把这个世界重新点亮，就会有什么醒过来，带你穿过天空。穿过去回头一看：
整个世界，原来只是更大的世界里的一件小东西。六个世界，一个套着一个；往外走，界外有界，往里看，界中有界。

A small traveller with a lantern wakes at the end of a jetty. Light a world again and something wakes in it, and carries you out
through the sky. Then you look back, and the whole of it was one small thing in a larger world. Six worlds, one inside another.
Outward there is always another world, and inward there is too.

![浮屿海 The Drifting Isles](docs/pictures/isles.jpg)

用 Godot 4.8 做的开放世界游戏，中文和英文都是原文。画面、模型、音乐、声响全部由这个仓库里的代码生成，没有下载来的素材（字体除外）。

An open-world game made with Godot 4.8, written in Chinese and in English. Every hill, model, sound and piece of music is made by
the code in this repository; nothing was downloaded, except the typefaces.

## 开始玩 · Play

1. 把这个仓库拿到电脑上：在 GitHub 页面点“Code → Download ZIP”再解开，或者用 `git clone --depth 1`（不带历史），都是约 200 MB。
   里头要有 `play.command`；没有，就是拿错了分支：先在页面左上角换到放着游戏的分支再下载，或者给 `git clone` 加上 `-b 分支名`。

   Get this repository onto your computer: Code → Download ZIP on the GitHub page, then unzip it, or `git clone --depth 1`, which
   leaves out the history. Either is about 200 MB. It must contain `play.command`. If it does not, you have the wrong branch: switch to
   the one that holds the game at the top left of the page before you download, or add `-b` and its name to `git clone`.

2. 装 Godot 4.8 或更新的版本：到 [godotengine.org/download/macos](https://godotengine.org/download/macos) 下载（普通版，不用 .NET 版），
   解开后把 Godot 拖进“应用程序”。装了 Homebrew 的话，一行也行。

   Install Godot 4.8 or newer: download it from [godotengine.org/download/macos](https://godotengine.org/download/macos) (the plain
   version, not the .NET one), unzip it and drag Godot into Applications. If you have Homebrew, one line does it:

   ```bash
   brew install --cask godot
   ```

3. 双击 `play.command`；或者在终端里： Double-click `play.command`, or in a terminal:

   ```bash
   ./play.command
   ```

   从网上下载的压缩包，macOS 头一次会拦下 `play.command`：点“完成”，到“系统设置 → 隐私与安全性”，往下拉，点“仍要打开”，再输一次密码。
   以后就不再问了。

   In a copy downloaded as a zip, macOS stops `play.command` the first time: click Done, go to System Settings → Privacy & Security,
   scroll down, choose Open Anyway and enter your password. It does not ask again.

第一次打开要准备贴图和声音，最多约一分钟；接着显卡要为这台机器备好画法，标题页上有一条线慢慢填满，就是进度，等它就好。两样都只有第一次。
语言跟着系统走，标题页上随时能换。进度自动保存。

The first start takes up to about a minute to get pictures and sounds ready. After that the graphics chip prepares itself for the game, and
a line on the title page shows how far that is: just let it work. Both happen only once. The language follows the system and can be changed on
the title page. The journey saves itself.

| | 键盘与鼠标 Keyboard and mouse | 手柄 Gamepad |
|---|---|---|
| 走动 Walk | W A S D | 左摇杆 Left stick |
| 四下看 Look | 鼠标、触控板、方向键 Mouse, trackpad, arrow keys | 右摇杆 Right stick |
| 跳；空中按住滑翔 Jump; hold in the air to glide | 空格 Space | A |
| 按住跑 Hold to run | Shift | LB，或按一下左摇杆 LB, or click the left stick once |
| 说话、点灯、拾起 Talk, kindle, take | E | X |
| 放光，按久些更远 Pulse of light, hold for more | F 或左键 F or click | RB |
| 疾行（第三界学会）Dash (learned in the third world) | 点一下 Tap Shift | 点一下 Tap LB |
| 唤风（第五界学会）Call the wind (learned in the fifth) | R | Y |
| 请一点光带路 Ask a wisp for the way | Q | ↑ |
| 升级以后挑一样本领 Choose a boon after a level | B | B |
| 地图，还有各界的界图 Map, and the nest of worlds | M | ⧉ |
| 留影：镜头随你飞，照片存进“图片”文件夹 Take a picture: fly the camera, it is saved in your Pictures folder | P | ← |
| 所有操作 All controls | H | ↓ |
| 歇一歇、设置、离开 Pause, settings, quit | Esc | ≡ |

不知道该做什么的时候：屏幕右上角永远写着下一件事，**Q** 会放出一点光，沿着路飞给你看。

When you don't know what to do: the next thing is always written at the top right, and **Q** sends a wisp along the way there.

## 六个世界 · The six worlds

| | | |
|---|---|---|
| ![](docs/pictures/isles_small.jpg)<br>浮屿海 The Drifting Isles | ![](docs/pictures/celadon_small.jpg)<br>青釉谷 Celadon Valley | ![](docs/pictures/sandfall_small.jpg)<br>坠沙原 The Sandfall |
| ![](docs/pictures/clockmoon_small.jpg)<br>钟月岭 Clockmoon Ridge | ![](docs/pictures/inkcloud_small.jpg)<br>墨云天 Inkcloud Heights | ![](docs/pictures/candlestar_small.jpg)<br>烛星海 Candlestar Sea |

| | |
|---|---|
| ![](docs/pictures/clock_inside.jpg)<br>坠沙原的天上有一座钟，夜里有人提着灯从外头走过。<br>There is a clock in the sky over the Sandfall, and at night somebody walks past out there with a light. | ![](docs/pictures/clock_outside.jpg)<br>后来走到外头：钟的前面摆着一只沙漏，那片沙漠就在里面。<br>Later one stands outside. In front of the clock there is an hourglass, and that desert is in it. |

每个世界有三座烽火、一种新的本事、几位各有心事的人，和一头沉睡的大生灵。天的外头不时有人路过，和山一样大：那是下一个世界的人，
在赶自己的路。瓶子、贝壳、茶碗里还有数不完的小世界“芥子界”，每一个都是当场生成的，里头又摆着下一个。走完六界，路会接回起点：升的级、学会的本事都留着，时辰和旧相识会有些不同。

Each world has three beacons, one new thing to learn, a few people with small troubles of their own, and one great creature asleep.
Every so often somebody goes by outside the sky, as large as a mountain: one of the people of the next world, on an errand of their own.
Bottles, shells and teacups hold mote worlds without end, made up on the spot, each with the next one standing in it. After the
sixth world the road leads back to the first: what you have become stays, but the hour is different, and so are old friends.

## 打包成 Mac 应用 · Make a Mac app

先装导出模板：打开 Godot，导入这个文件夹里的 `project.godot`，在菜单“编辑器 → 管理导出模板”里点“下载并安装”。然后打开终端，
输入 `cd `（后面有个空格），把这个文件夹拖进去，按回车，再运行：

First install the export templates: open Godot, import the `project.godot` of this folder, and choose Editor → Manage Export
Templates → Download and Install. Then open Terminal, type `cd ` with a space after it, drag this folder in, press Return, and run:

```bash
mkdir -p export && godot --headless --path . --export-release macOS
```

不是用 Homebrew 装的，就把 `godot` 换成 `/Applications/Godot.app/Contents/MacOS/Godot`。
If Godot did not come from Homebrew, write `/Applications/Godot.app/Contents/MacOS/Godot` in place of `godot`.

得到 `export/World Beyond Worlds.zip`，解开就是应用（Apple 芯片）。自己打包的可以直接打开。它没有经过 Apple 公证，所以从网上
下载来的第一次会被拦下：先双击一次，再到“系统设置 → 隐私与安全性”最下面点“仍要打开”。应用头一次打开，也会在标题页上准备一会儿。

This makes `export/World Beyond Worlds.zip` with the app for Apple silicon. One you made yourself simply opens. It is not notarised
by Apple, so a copy that was downloaded is stopped the first time: double-click it once, then go to System Settings → Privacy &
Security and choose Open Anyway at the bottom. The app, too, prepares itself on the title page the first time.

## 画面太慢或太糊 · Too slow or too soft

“自动”会在每个世界打开时量一下这台机器，再决定画多细；一直慢，就自己降下来，有余力再升上去。也可以在设置里指定省力、适中或精细。
打开“显示性能”能看到帧数和每帧耗时。

"Automatic" tries out the machine whenever a world opens and decides how finely to draw it. It steps down by itself if the
picture stays slow, and up again when there is time to spare. You can also choose Low, Medium or High in the settings. "Performance
readout" shows frames a second and the time each takes.

Godot 4.8 在 Apple 芯片上画灯光，比应有的慢（[引擎的已知问题](https://github.com/godotengine/godot/issues/126382)，修复已经写好，还没有发布）。
游戏已经省着用灯了；以后出了 4.8.1 这样的小版本，还是值得更新：照第 2 步重新下载，换掉旧的；用 Homebrew 装的，输入
`brew upgrade --cask godot`。自己导出的 App 要再导出一次。

Godot 4.8 takes longer over lights on Apple chips than it should (a [known fault of the engine](https://github.com/godotengine/godot/issues/126382);
the mend is written but not released yet). The game already goes easy on lights, but a later 4.8.x is worth installing when it comes:
download it again as in step 2 and replace the old one, or with Homebrew: `brew upgrade --cask godot`. An app you exported yourself has
to be exported again.

## 画面不对，或者打不开 · If something looks wrong, or it does not open

换另一条画图的路试试（用 Vulkan 代替 Metal，慢一些）：打开终端，输入 `cd `（后面有个空格），把这个文件夹拖进去，按回车，再运行
第一行。玩的是应用，就先把它放进“应用程序”，再运行第二行。

Try the other way of drawing (Vulkan instead of Metal, a little slower): open Terminal, type `cd ` with a space after it, drag this
folder in, press Return, and run the first line. If you play the app, put it into Applications and run the second line.

```bash
./play.command --rendering-driver vulkan
```

```bash
open -a "World Beyond Worlds" --args --rendering-driver vulkan
```

出了什么事，记在这个文件里：What happened is written down in this file:
`~/Library/Application Support/Godot/app_userdata/World Beyond Worlds/logs/godot.log`

## 想改点什么 · To change something

- [docs/DESIGN.md](docs/DESIGN.md)：想法、规则、六个世界 the idea, the rules, the six worlds
- [docs/MAKING.md](docs/MAKING.md)：东西在哪、怎么做的、常用命令、测试 where things are, how they are made, everyday commands, tests
- [docs/STORY.md](docs/STORY.md)：每个世界里的人和事 the people and what happens

## 参考场景 · The reference scene

`reference/one-small-discrepancy/` 是先前用 Three.js 做的场景，完整，可以单独运行（`npm install`，`npm run dev`）。它只供找灵感：
这个游戏延续它的风景和建模风格，不沿用它的内容。

`reference/one-small-discrepancy/` is an earlier scene made with Three.js, complete and runnable on its own (`npm install`,
`npm run dev`). It is only there for inspiration: the game keeps the spirit of its landscapes and models, not its content.

## 字体与引擎 · Typefaces and engine

思源宋体（Noto Serif SC）、马善政楷书（Ma Shan Zheng）和 Newsreader 都用 SIL 开放字体许可证（OFL 1.1），全文在 `art/fonts/`。引擎是
[Godot](https://godotengine.org)，MIT 许可证，全文在 `art/LICENSE_godot.txt`。打包的应用里也带着它们。

Noto Serif SC, Ma Shan Zheng and Newsreader are under the SIL Open Font License 1.1; the texts are in `art/fonts/`. The engine is
[Godot](https://godotengine.org), under the MIT licence in `art/LICENSE_godot.txt`. The packed app carries them too.
