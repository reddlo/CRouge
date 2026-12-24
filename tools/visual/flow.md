# 单张场景换画后重建流向图

在项目根目录运行。下例的 `scene_ferry` 可换成任意场景 ID 或 `title_bg`。生成器依赖 Python 3、Pillow 和 NumPy。进程内取帧使用现有的 pywin32 独立桌面和 Dummy 音频驱动。

1. 将同名 16:9 原画放在 `visual/assets/art/scenes/`，执行 `py -3 tools/visual/flow_maps.py --guide scene_ferry`。查看 `.visual-check/flow-guides/scene_ferry_grid.png` 和 `scene_ferry_regions.png`。预览不覆盖正式遮罩。网格左上角为原点，白字为横坐标，黄字为纵坐标，每格 10 个单位，整幅 400 × 225。
2. 在 `flow_maps.py` 的 `maps['ferry']` 中按新图沿轮廓顺序填写多边形的 x、y 坐标对。其他 ID 去掉 `scene_` 前缀，标题保留 `title_bg`。只圈会动的地方，人物、船、墙、碑、道具留白。青色 water 和 puddle 为水面和水洼反光，蓝色 sky、fog 和 smoke 为云雾和烟，绿色 grass 为草尖和帚石楠，品红色 fire 为火焰，淡黄色 light 只调亮度。白色 rain 为斜雨，泥沟的天和水另外叠雨线。亮度区垫底，其余区域重叠时后画者优先。芦苇按每簇穗尖、根部单独画，底部自动收住。生成器按火色、边缘距离和流动方向收窄位移。
3. 重跑预览确认位置，然后执行 `py -3 tools/visual/flow_maps.py scene_ferry`，只写 `visual/flow/scene_ferry.png`。省略 ID 可全量重建。把 `flow_proof.py` 中对应的 `protected` 矩形更新到新人物、器物和固定根部，用同一坐标系的左、上、右、下。更换第一夜篝火还需改地面色度取样框，那个框使用 1280 × 720 坐标。
4. 执行下面三条命令，逐项看标准、强档和交付短片。省略场景 ID 时三条命令都会处理全部 17 张图。检查边缘、重影、根部和两相过渡。脚本自动检查原画静止、保护区、画框和首尾闭环。高清原始帧、拼图与热图在 `.visual-check/flow-hd/2/` 和 `3/`，短片用 ffmpeg 生成到发布目录旁的 `CRouge-visual-screenshots/flow/`。

```powershell
py -3 tools/visual/flow_proof.py --hd scene_ferry
py -3 tools/visual/flow_proof.py --hd --strong scene_ferry
py -3 tools/visual/flow_proof.py --clips scene_ferry
```

如需量化新画的位移，同步修改 `measure_flow.py` 的 1280 × 720 取样框，在安装 OpenCV 的环境运行 `py -3 tools/visual/measure_flow.py 旧短片目录 新短片目录`。各目录需有渡口、标题和独航的 24 fps、8 秒短片。输出是全周期每 0.25 秒取样、分别相隔 0.25 秒和 2.25 秒的光流位移中位数，单位为像素。
