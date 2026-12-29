# 《沉的那头》62 秒宣传片

在 Windows 仓库根目录执行 `py -3 -X utf8 tools/trailer/cut.py`。依赖 Godot 4.8 stable、FFmpeg 和 ffprobe（libx264、AAC、ebur128），以及 `py -3 -m pip install -r tools/audio/requirements.txt pywin32 Pillow`。Godot 查找方式沿用 `tools/capture/capture.py`，也可用 `CROUGE_GODOT` 指定。

成品为 `F:/Git/LiWork/tmp-view/trailer/final/Heavy-End.mp4`，同名 JPG 是带秒数和字幕的一秒一帧总览，同名 JSON 记录实际封装、AAC 的综合响度、真峰值和三次木敲后的最低电平。另有 `reel.sync.json` 记录主拍事件相对目标时刻的帧差。所有临时文件也只写在 trailer 输出目录。不要并行重用同一份 studio。

- 默认命令从工作区同步游戏资源和代码，在私有 Windows 桌面导入和录制。独立临时用户目录、`--data`、低优先级作业、前台窗口审计、Dummy 音频驱动。不开游戏外壳，不传系统输入。按 [Godot Movie Maker](https://docs.godotengine.org/en/stable/tutorials/animation/creating_movies.html) 的 `--write-movie` 和 `--fixed-fps 60` 录 3840 × 2160 MJPEG / 48 kHz PCM。导出副本采用固定 4K viewport 和 960 × 540 窗口，避免 Windows 限制窗口高度改变画幅，再缩到 1080p60。检查录像日志里的驱动、尺寸、帧率和结束标志。
- `--review` 输出在 `polish/Heavy-End-review.mp4`。调试时 `--reuse-import` 跳过资源同步和导入，游戏内容更新后须重新导入。`--reuse-take` 从已有同目录 4K 录像重做后期。旧版临时配乐粗剪可用 `--rough`，输出在 `draft/`。
- `casts.json` 每组依次为右侧阵容、左侧阵容、晚数，单件按 id、从零起的等级、从一起的格号填写，省略格号就紧接前件。左侧填整数表示第八晚对手数组的下标。用 `py -3 -X utf8 tools/trailer/stage.py` 输出 `events.json` 查规则事件对应的演出时刻。
- `shots.json` 的 at 是片中秒数，clock 每点为片中秒数与战斗回放秒数。相同回放的下一镜可以沿用 clock。cam 和 end 分别是起止构图的中心和倍率，以 1920 × 1080 为基准。spot 在物品快切中延续触发者的橙边，boost 是该物品的特写倍率。所有落块、合堆、气泡、钉子和桶来自规则回放。商店拖放走页面内部的命中、购买和落位流程。标题是用标题页图层和游戏的球、水花绘制的独立片尾。
- `cue.py` 生成 31 小节的《差一颗》，[许可清单](../audio/LICENSES/trailer.md) 记录音色来源。`mix.py` 用三次木敲的实际时间和游戏的收放规则控制独立配乐，限幅后反复量 AAC。全静留在 Rush 收尾和最后一根钉子飞出后。前后版本的音频审查用同帧率、同时间表的独立 Movie Maker 录音，按事件记录逐行核对。当同目录有重录的 live.avi 时，`--reuse-take --retake-audio` 才会替换音轨。
