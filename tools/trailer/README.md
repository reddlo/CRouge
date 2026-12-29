# 《沉的那头》60 秒宣传片

## 一条命令重出全片

在 Windows 仓库根目录运行

```powershell
py -3 -B -X utf8 tools/trailer/cut.py
```

画面已经通过验收时，保留原片 `reel.avi`、`reel.log` 和已验收的 `Heavy-End-trailer.mp4`，在仓库根目录只重做声音

```powershell
py -3 -B -X utf8 tools/trailer/cut.py --audio-only
```

这条命令从原始录像取游戏音轨，直接复制现有成片的 H.264 数据，不启动 Godot，不重录、重编码或改动封面。先生成临时 MP4，复核视频流 SHA-256 与原片相同，音画检查全过后才替换原片。

需要 Godot 4.8 stable、FFmpeg 和 ffprobe（含 libx264、AAC、ebur128）。Godot 查找顺序沿用 `tools/capture/capture.py`，可用 `CROUGE_GODOT` 指定可执行文件。首次在新机器安装 Python 依赖可执行 `py -3 -m pip install -r tools/audio/requirements.txt pywin32 Pillow`。

成片和验收文件都在 `F:/Git/LiWork/tmp-view/trailer/final/`。

| 文件 | 用途 |
|---|---|
| `Heavy-End-trailer.mp4` | 1920 × 1080、60 fps、H.264、yuv420p、BT.709、48 kHz 双声道 AAC |
| `Heavy-End-cover.png` | 从 4K 原片缩出的 1920 × 1080 封面，标题落稳，小球刚滚入 |
| `Heavy-End-trailer.jpg` | 每秒一帧，标注秒数及当时字幕 |
| `Heavy-End-trailer.json` | 实际封装、画面流摘要、响度、峰值、连续性、九次木敲测量和最后一格连续亮橙的帧数 |
| `reel.sync.json` | 规则回放关键事件相对目标时刻的帧差 |
| `reel.json`、`reel.log` | 私有桌面焦点审计和 Movie Maker 日志 |

## 录制与检查

- 默认命令把工作区的游戏资源和代码同步到输出目录内的 studio 副本。在私有 Windows 桌面上先导入，再用 [Godot Movie Maker](https://docs.godotengine.org/en/stable/tutorials/animation/creating_movies.html) 的 `--write-movie` 和 `--fixed-fps 60` 录制一条 3840 × 2160 MJPEG / 48 kHz PCM。固定 4K viewport 和 960 × 540 窗口，避免 Windows 限制窗口高度影响出画。所有子进程低优先级，Godot 使用临时用户目录、`--data`、Dummy 音频驱动。不开游戏外壳，不传系统输入。同一 studio 不可并行使用。
- 脚本检查画幅、帧率、声音驱动、战斗关键事件和结尾标志，Lanczos 缩图并转换到 BT.709。最终 AAC 目标 −14 LUFS、峰值不高于 −1 dBTP。对封装后的每一次木敲，按音效原样本对齐，测量起头相对背景的分贝差及压低后的电平。Rush 第三次只检查到 37.5 秒的主动静音切点。最后从编码后的视频解码第三格区域，核对连续亮橙至少 18 帧。
- 从封装后的 AAC 解码 60 秒双声道。每 20 毫秒量 RMS，连续两格低于 −45 dBFS 即失败。另以 1 毫秒步长检查相邻两个 100 毫秒窗口，下降达到 15 dB 即失败。仅排除 37.5–38 秒主动留白和 59.7 秒后的淡出。留白段单验每格不超过 −60 dBFS。JSON 中 `continuity` 给出最低格的起点、最大降幅的分界点和留白段最高格。
- `--rough` 在 `recut/` 输出 540p30，`--review` 在 `review60/` 输出 1080p60。仅调后期可用 `--reuse-take` 复用对应目录已有的录像。调镜头时可用 `--reuse-import` 复用资源导入结果，游戏代码或资源更新后应重新导入。

## 镜头与配乐

- `casts.json` 每组依次为右侧阵容、左侧阵容、晚数。单件按 id、从零起的等级、从一起的格号填写，省略格号就紧接前件。左侧填整数表示第八晚对手数组的下标。执行 `py -3 -B -X utf8 tools/trailer/stage.py` 可输出 `events.json` 检查规则事件对应的演出时刻。
- `shots.json` 的 at 是片中秒数。clock 每点为片中秒数与战斗回放秒数，相同回放的下一镜可以沿用 clock。cam 和 end 是起止构图的中心和倍率，以 1920 × 1080 为基准。spot 延续道具触发时的橙边，boost 和 offset 调整道具特写的大小和位置。Stack 用 crop 在方块层裁去右侧泥堆，保留下方整块板面。
- 落块、合堆、气泡、钉子和桶均来自规则回放。Rush 以一条连续的 clock 切换景别。第八晚四钉和最后三格来自同一局，三格之间省略等待。商店拖放走页面内部命中、购买和落位流程。标题用标题页图层和游戏的球、水花绘制。
- `cue.py` 生成 120 BPM、30 小节的《差一颗》，[许可清单](../audio/LICENSES/trailer.md) 记录音色来源。`mix.py` 按三组木敲的实际时间和游戏的收放规则压低独立配乐，限幅后重测 AAC。水声和雨铺在低音管长音之下，木桶、拨弦和游戏动作共用木框反射。居民出声后接轻拨的低音，最后一根钉子飞出后仍有余声，只有 Rush 收尾留半秒全静。末和弦在尾球滚动和落水时自然收弱。
