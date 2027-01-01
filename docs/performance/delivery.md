# 用官方 Godot 构建、验收和维护

[返回案例首页](README.md) · [技术复盘](retrospective.md) · [测量与复现](measurement.md) · [渲染原理](rendering.md)

## 源码和运行条件

优化基于 [v1.3.1 的公开提交 f3e5cbed](https://github.com/XZL-CODE/World-Beyond-Worlds/commit/f3e5cbed5e8332e0e3c525146f3990fe540bd48d)。该链接用于基线比较。构建优化版时，检出包含本目录和对应代码的提交即可。游戏需要的生成资源已在仓库中，无需重新烘焙模型、地形或音频，也无需编译 Godot 或应用额外补丁。

- 使用 [Godot 4.8 标准版](https://godotengine.org/download/archive/4.8-stable/) 和匹配的官方导出模板。验证版本为 `4.8.stable.official.6b1d9928d`。可在编辑器中通过“管理导出模板”安装。
- [macOS 预设](../../export_presets.cfg) 沿用 arm64、最低 macOS 13.0、高清显示和应用标识 `com.worldbeyondworlds.game`。使用本地临时签名，未做 Apple 公证。打开同一项目导出的多个副本可能共享存档和偏好。
- 在游戏“设置 → 画面”中手选“精细”（High）。支持两种 MetalFX 模式的设备才启用新路径。“自动”仍走原调节策略。打开“显示性能”可观察帧间隔、GPU 时间和内部边长比例。实测使用 120 FPS 上限和 60 Hz 屏幕垂直同步。

## 从干净检出构建

以下命令在项目根目录、同一终端内执行。让 `godot` 在 `PATH` 中可用，或事先将 `GODOT` 指向本机官方可执行文件。为每轮测试创建独立目录，防止 [tools/tests.sh](../../tools/tests.sh) 复用已有的成功记录。导入和导出使用正常的模板搜索路径，无头测试使用隔离的用户目录。

### 导入与快速检查

```bash
export GODOT="${GODOT:-godot}"
"$GODOT" --version
"$GODOT" --headless --path . --import
QA=$(mktemp -d)
mkdir -p "$QA/home"
HOME="$QA/home" tools/dev.sh check
HOME="$QA/home" "$GODOT" --headless --path . res://tests/size.tscn -- High
```

在上述版本应见 `213 scripts, 153 shaders, 0 broken` 和 `all in order`。`High` 参数跳过不匹配的长时 Auto 模拟，仍检查 High 和手选画质。要覆盖完整的 `size` 测试、切换与预热、界面、退出和六个世界的自动游玩，可运行下面的针对性回归。

```bash
HOME="$QA/home" N=2 OUT="$QA/targeted" tools/tests.sh \
    '^(size |kiln\.|pages\.|controls\.|leave\.|[a-z]+\.machine |celadon\.rooms |celadon\.climb )'
cat "$QA/targeted/summary.txt"
```

完整套件需要更长时间。`N` 控制并发进程数。预热和退出测试依赖真实时间，适合在机器空闲时进行。测试范围见[项目开发指南](../MAKING.md)。无头模式验证逻辑，Metal 和 MetalFX 画面需另外在图形窗口检查。

```bash
HOME="$QA/home" N=2 OUT="$QA/full" tools/tests.sh
cat "$QA/full/summary.txt"
```

### 导出 macOS 应用并验证签名

```bash
APP="$QA/World Beyond Worlds.app"
"$GODOT" --headless --path . --export-release macOS "$APP"
file "$APP/Contents/MacOS/World Beyond Worlds"
plutil -p "$APP/Contents/Info.plist"
codesign --verify --deep --strict --verbose=2 "$APP"
```

检查 `arm64`、版本 `1.3.1`、`LSEnvironment` 下的 `GODOT_MTL_SHADER_LOAD_STRATEGY=lazy` 和签名结果。发行入口为 [core/main.tscn](../../core/main.tscn)，预设排除 `tools/`、`tests/`、`docs/` 等目录。导入缓存和签名可能使重建结果逐字节不同。上面的产物位于临时目录，保留应用时请复制到持久位置。

## 验收记录

| 项目 | 结果 | 证据范围 |
| --- | --- | --- |
| 源码与着色器加载 | 213 个脚本、153 个着色器，0 个损坏 | 官方标准版从干净源码导入。 |
| High 控制器 | `all in order` | [size.gd](../../tests/size.gd) 用模拟 GPU 时间检查缩放、暂停、失焦、拍照、显示器与档位切换。 |
| 针对性无头回归 | 24/24 通过 | 六个世界自动游玩、青釉谷房屋与攀爬、预热与切换、输入和页面、退出、画质控制。 |
| 预热检查 | 浮屿海监测到 140 个程序，观察期内迟到 0 个，进度 21 步 | 离屏诊断构建，保留原渲染逻辑，抑制窗口激活和呈现。不能替代正式启动。 |
| 画质与拍照 | 低、中、高往返、调整窗口、拍照暂停、切相机、恢复尺寸和植被、草量与阴影检查通过 | 同类离屏诊断。另在真实窗口运行了[六世界配对路线](measurement.md)。 |
| 正常发行入口 | 官方运行时、arm64，严格签名验证通过。标题到达浮屿海，热缓存复测通过。 | 本机运行导出的应用，使用隔离偏好、Dummy 音频和定帧数自动退出。 |

### 启动与缓存

玩家包保留了原有的 [Main](../../core/main.gd) 和 [Kiln](../../core/kiln.gd) 加载流程。当前世界存在约 20 秒后，游戏会在标题、对话、站定等时机准备小世界和下一世界所需的管线。`lazy` 将部分编译推迟到真正需要时，首次准备和后续复用的体验差异很大。

在临时用户目录中先启动了 1600 × 1000 窗口，再用 2448 × 1530 窗口连续做了两次 3600 帧的正式应用检查。首个世界已有部分缓存，第一次大窗口运行期间，后续世界仍有大量未准备的管线。下表取自 `start.txt` 里已经写出的 `seen: isles` 记录，标题仍在画面上。

| 情况 | 实际观察 |
| --- | --- |
| 首次在标题停留到后台预热 | 开始两段约 10 秒分别为 59.1、58.7 FPS。约第 23 秒起出现多次与新管线同时发生的停顿，最长为 1299 毫秒。 |
| 相同设置与相同临时缓存再次启动 | 五段约 10 秒的记录为 59.1、60.0、60.1、60.0、60.0 FPS，最长间隔为 32 毫秒。 |

这解释了为什么稳定游玩均值不能描述初次启动。新机器、系统或驱动更新、全新缓存仍可能出现明显停顿。正式配对数据只回答预热后路线的流畅度。没有为追求好看的初次运行数字关闭后台预热，或在发行包里预置这台机器的专用缓存。

程序自动退出时，原版与优化版测试都出现过 Godot 的 `ParticlesShaderRD`、`ObjectDB`、RID 或资源尚未释放的日志。部分无头测试也有退出期资源提示。退出提示仍保留为已知限制，本轮没有做长时间内存增长验证。

### 拍照尺寸的一个误判

最初直接要求照片文件尺寸等于窗口尺寸，断言失败。回到原版做同样操作，两边窗口实读 `get_texture().get_image().get_size()` 都是 2448 × 1530，而照片都是 3746 × 2341。原因可以从 [Godot 的 ViewportTexture::get_size()](https://github.com/godotengine/godot/blob/6b1d9928daae3867beddb1110a99468b4b09cf34/scene/main/viewport.cpp#L178-L187) 和 [拍照输出](../../core/ui/pages/picture.gd) 对上。窗口纹理报告的尺寸乘入了画布伸缩系数 1.53 再向上取整，游戏按这个尺寸创建打印用视口。照片文件较大不等于有同等数量的独立场景样本。

两张照片去掉边缘后做灰度对照，平均亮度约 75.54 与 75.26，平均绝对误差约 1.28 个灰度级，局部结构相似度均值约 0.960。该次检查只用于排除明显的曝光或画面错位。两次动画时刻未逐帧锁定，且照片恢复了完整 High 预算，不能用这些数值证明低内部分辨率下的运动画质无损。

## 后续维护

| 改动文件 | 以后改动时优先确认 |
| --- | --- |
| [core/quality.gd](../../core/quality.gd) | High 的能力检测、帧预算、缺失计时、升降阈值、拍照还原。 |
| [core/post.gd](../../core/post.gd)、[shaders/post.gdshader](../../shaders/post.gdshader) | 对照两种取样方式的颜色与纸纹。检查相机归属、窗口 3D 恢复、子视口尺寸和网格阈值。 |
| [core/kiln.gd](../../core/kiln.gd) | 在支持的设备上先预热另一条路径，再回到选中的路径。分开验证首次和重复启动。 |
| [core/ui/pages/picture.gd](../../core/ui/pages/picture.gd) | 确保暂停时使用完整预算，退出时恢复原相机与游玩分辨率。 |
| [core/ui/readout.gd](../../core/ui/readout.gd)、[tools/play.gd](../../tools/play.gd) | GPU 读数覆盖场景和窗口。三角形、可见绘制与阴影调用来自实际 3D 视口。 |
| [worlds/celadon/crowd.gd](../../worlds/celadon/crowd.gd) | 更换竹林模型后重新确认相邻层级的边界、影子形状、静止镜头和拍照恢复。 |
| [shaders/lib/water.gdshaderinc](../../shaders/lib/water.gdshaderinc) | 二分的右端点与记录的坐标、深度差始终对应。检查岸边和画面边缘的反射。 |
| [tests/size.gd](../../tests/size.gd) | 模拟持续过载、单帧尖峰、计时失效、暂停、窗口变动、显示器和帧率限制切换。 |

升级 Godot 时先用配套官方模板重建。在同一屏幕、相同窗口下复测河边、竹林转身、竹林深处和浮屿海夜景，再检查拍照、读数与菜单切换。若新版本改变了运动矢量通道、网格阈值换算或屏幕复制方式，优先核对这些依赖引擎实现的假设。比较相同内部像素预算下的差别，确认效果和画质后，再决定是否能删掉某段兼容处理。
