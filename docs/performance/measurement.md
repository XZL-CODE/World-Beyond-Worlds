# 把“有点卡”变成可验证的问题

[返回案例首页](README.md) · [技术复盘](retrospective.md) · [渲染原理与实验](rendering.md) · [构建与维护](delivery.md)

## 先分开三类时间

1. **启动和首次遇到新材质。** 读 `user://start.txt`，对照游戏的 [Diary](../../core/diary.gd) 和 [Kiln](../../core/kiln.gd)。若数百毫秒的长帧与新管线集中出现，先分开记录冷缓存和热缓存。把窗口缩小通常无法消除编译等待。
2. **一帧持续需要多少工作。** 在同一镜头固定内部像素数，查看视口 GPU 耗时、CPU 渲染耗时、可见与阴影绘制次数，再用 `--gpu-profile` 找到具体通道。改变一个变量，复测后恢复原条件。关闭特效只用于定位。
3. **玩家真正感受到的节奏。** 恢复实际窗口、垂直同步、正常时间推进和正式渲染器，记录连续帧间隔。CPU 与 GPU 并行工作，显示器也会限速，简单地把几个时间相加无法得到 FPS。

以青釉谷 `DeepGrove` 为例，原版墙钟帧间隔中位数为 39.506 毫秒，视口 GPU 时间为 38.533 毫秒，视口 CPU 时间为 1.892 毫秒。优化后对应为 19.578、18.554、1.488 毫秒。GPU 时间跟随帧间隔大幅下降，结合分辨率与渲染通道的对照，支持这段场景主要受 GPU 限制的判断。视口 CPU 时间只覆盖渲染的一部分，不能据此断言整个游戏逻辑只花了 1.9 毫秒。

### 项目里现成的诊断工具

| 工具 | 适合回答的问题 | 使用限制 |
| --- | --- | --- |
| 设置中的“显示性能”及 [Readout](../../core/ui/readout.gd) | 当前帧率、最慢帧、GPU 时间和内部边长比例如何变化 | 约半秒刷新，无法替代长序列统计。 |
| [tools/play.gd](../../tools/play.gd) 的 `pace`、`cost`、`speed` | 脚本与物理负载、几何规模、无显示同步时的绘制吞吐 | `cost` 使用固定参照阈值。`speed` 会解除帧率限制和垂直同步。 |
| [tools/dev.sh](../../tools/dev.sh) 的 `play` | 沿脚本固定位置、时间与朝向，截取画质对照图 | 包装脚本传入 `--fixed-fps 60`，模拟的时间步长不能证明每秒真实呈现 60 帧。 |
| Godot `--gpu-profile` | 哪些 GPU 通道最值得查 | 输出与测量有开销，只在诊断轮启用。计时标签随版本变化。 |
| [tests/start.gd](../../tests/start.gd) 与 `Performance.PIPELINE_COMPILATIONS_*` | 预热覆盖和加载后新增的管线 | 只覆盖计数器监测的管线。首次预热其他世界仍可能有明显停顿。 |

## 正式配对测量

| 条件 | 本次设置 |
| --- | --- |
| 设备 | MacBook Pro，Apple M1 Pro，10 核 CPU、16 核 GPU、32 GB 统一内存，macOS 27.3.1 |
| 运行时 | `4.8.stable.official.6b1d9928d` 的 Apple Silicon 发布运行时，Metal 4.0、Forward+。两组使用同一运行时，分开加载基线和优化数据包。 |
| 画面 | 外接 3840 × 2160、60 Hz 显示器，窗口 2448 × 1530，精细（High），帧率上限 120，垂直同步开启，显示性能开启。 |
| 输入与时钟 | 使用游戏已有的 `Keys.bot`，随机种子 2026，每次切世界重新设种子。使用真实经过时间，音频驱动为 Dummy。 |
| 缓存与预热 | `GODOT_MTL_SHADER_LOAD_STRATEGY=lazy`。每段先真实绘制 113 帧。测试入口使用项目的工具模式，抑制后台预热下一世界，单独检查正式应用的启动。 |
| 采样 | 每次 `RenderingServer.frame_post_draw` 读取微秒计时器，按真实秒数结束。两组各 11 段，竹林深处 7 秒，其他各 8 秒。先测优化版，再测基线。 |

两边都检查了 `Engine.get_frames_drawn()` 增量、收到的帧数和窗口有焦点的帧数，三者在每段都相等。基线记录 2,858 帧，优化版 5,113 帧。两组设定相同的目标时长，采满最后一帧才停止，帧数可以不同。`frame_post_draw` 反映引擎绘制节奏，不包含显示器实际扫描、像素响应及端到端输入延迟的独立测量。

### 路线与顺序

下面列出配对测量的输入条件。`at`、`face`、`yaw`、`hour` 对应 [play.gd](../../tools/play.gd) 中的指令。进入每个世界重新应用 High。同一世界内连续执行，不重启、不重置调节器。以 `Spin` 开头的段按实时时钟每秒转 0.8 弧度，8 秒略多于一周。`WalkBamboo` 使用 `feet(Vector2(0, -1))`，结束时松开。

| 次序 | 世界 | 记录名 | 开始时的设置 |
| ---: | --- | --- | --- |
| 1 | celadon | SpinRiver | 世界入口 |
| 2 | celadon | SpinGrove | `at:lamp_6`、`face:temple` |
| 3 | celadon | DeepGrove | 留在 6 号灯，执行一次 `yaw:110`，不发转身指令 |
| 4 | celadon | WalkBamboo | `at:lamp_5`、`face:temple` |
| 5 | celadon | SpinVillage | `at:village` |
| 6 | isles | SpinBay | 世界入口 |
| 7 | isles | SpinNight | `at:village`、`hour:night` |
| 8 | sandfall | SpinOasis | `at:oasis` |
| 9 | clockmoon | SpinIce | 世界入口 |
| 10 | inkcloud | SpinLand | 世界入口 |
| 11 | candlestar | SpinStar | 世界入口 |

### 镜头核对

`DeepGrove` 的指令只设了一次初始角度。复核逐帧记录时，基线 177 帧的水平角都为 1.9199 弧度（约 110°）。优化组前 171 帧相同，约第 3.4 秒后开始变化，结束时约为 125.24°。具体触发原因没有确认。表中保留完整 7 秒的结果，不能视作全程锁定机位的严格对照。

事后取两边累计帧间隔不超过 3000 毫秒的前缀，记录的水平角仍一致。基线 75 帧，25.25 FPS，P95 为 40.556 毫秒。优化组 151 帧，50.48 FPS，P95 为 20.597 毫秒。这个检查支持提升方向，样本来自同一轮，不能当作一次独立复测。水平角相同也无法保证动画、俯仰角和光照逐帧一致。

### 读懂一条路线

`SpinGrove` 在竹林转身，原版画了 208 帧，优化版画了 457 帧。优化后的 P50 为 17.059 毫秒，P95 为 19.954 毫秒，P99 为 20.607 毫秒，最慢帧为 32.801 毫秒。`DeepGrove` 平均 FPS 更低，最慢帧却只有 21.111 毫秒。需同时观察典型开销和长帧，区分持续偏慢与偶尔停顿。

60、55、50 FPS 分别对应约 16.67、18.18、20.00 毫秒。每段平均 FPS 用 `1000 × 帧数 / 总毫秒数` 计算。对逐帧 FPS 求算术平均会过度强调快帧。每段按帧间隔从小到大排序，取从零开始的 `floor(N × q / 100)` 作为 Pq 的索引，不插值。

## 用公开汇总表复算

[results.csv](results.csv) 每行代表一个构建的一段采样。`realbase` 对应 [v1.3.1 基线](https://github.com/XZL-CODE/World-Beyond-Worlds/tree/f3e5cbed5e8332e0e3c525146f3990fe540bd48d)，`realplus` 对应本目录描述的优化实现。按 `world` 和 `route` 配对。

| 列 | 含义 |
| --- | --- |
| `frames`、`seconds`、`fps` | 帧数、实际秒数和每秒绘制帧数。秒数与 FPS 各自从原始时间计算后取三位小数。 |
| `wall_p50_ms`、`wall_p95_ms`、`wall_p99_ms`、`wall_max_ms` | 相邻两次绘制回调之间的墙钟时间分位数与最大值，单位为毫秒。 |
| `gpu_p50_ms`、`viewport_cpu_p50_ms` | 视口 GPU 和 CPU 渲染耗时中位数，单位为毫秒。启用独立场景视口时先合计场景与窗口。回读可能滞后。 |
| `scale_min`、`scale_max` | 窗口报告的 3D 边长比例极值。面积比例近似为其平方，取整和边缘校正会造成小偏差。 |

从项目根目录运行以下命令，只需要 Python 3 标准库。

```bash
python3 - <<'PY'
import csv
from collections import defaultdict
from statistics import median

groups = defaultdict(dict)
with open("docs/performance/results.csv", encoding="utf-8", newline="") as stream:
    for row in csv.DictReader(stream):
        key = (row["world"], row["route"])
        group = groups[row["build"]]
        assert key not in group
        group[key] = row

base = groups["realbase"]
plus = groups["realplus"]
assert base.keys() == plus.keys() and len(base) == 11

def throughput(group):
    frames = sum(int(row["frames"]) for row in group.values())
    seconds = sum(float(row["seconds"]) for row in group.values())
    return frames / seconds

ratios = [float(plus[k]["fps"]) / float(base[k]["fps"]) for k in base]
before = throughput(base)
after = throughput(plus)
print(f"路线倍数中位数 {median(ratios):.3f}×")
print(f"合计 {before:.2f} → {after:.2f} FPS，{after / before:.2f}×")
PY
```

预期得到约 1.955 倍和 32.76 → 58.73 FPS（1.79 倍）。汇总值已舍入，末位可能与逐帧计算有差异。**不能对各段 P95 取平均来推算全程 P95**。原始逐帧序列与临时采样入口没有随源码发布，无法从此表重新计算分位数、镜头轨迹或缩放切换时刻。

## 在其他机器上复测

1. 分别从基线和待测提交用同版官方运行时构建，见[构建指南](delivery.md)。记录机器、显示刷新率、实际窗口像素、画质档、同步方式、驱动和缓存状态。两边先分开测试冷启动，再预热。
2. 快速排查时，可在导入过的源码中用下面的命令测脚本负载。按[项目开发指南](../MAKING.md)使用 `cost` 比较几何工作，或用 `speed` 检查取消同步后的吞吐量。这些命令的目的是诊断，直接执行 `speed:SpinGrove` 只会给测量命名，不会驱动转向。
3. 要建立同口径的新基准，需要在独立测试环境中按上表驱动路线。保持真实窗口与焦点，开启视口计时，在 `frame_post_draw` 用 `Time.get_ticks_usec()` 的相邻差值记录毫秒数，同时记录朝向、缩放和视口耗时。逐段核对绘制计数、焦点计数和记录数。正常发行包仍使用 [主场景](../../core/main.tscn)。
4. 每组交换运行顺序并重复多轮，单独保存异常样本。需要严格固定镜头时持续控制相机，记录变换矩阵并核对轨迹。比较算法本身时固定内部和输出尺寸，比较玩家体验时恢复动态调节。两类结果分开报告。

```bash
QA=$(mktemp -d)
mkdir -p "$QA/home"
HOME="$QA/home" tools/dev.sh head --fixed-fps 60 res://tools/play.tscn -- \
    "$QA" celadon at:lamp_6 face:temple pace:grove
```

这里的 `--fixed-fps 60` 只固定模拟步长。正式配对测量没有这个参数。每组仅有一轮，缓存顺序、温度、系统负载和同一世界继承的画质状态均可能影响差异。
