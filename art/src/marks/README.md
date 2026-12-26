# 小刻印

成品统一路径为 `assets/art/marks/<类>/<编号>.png`。192 × 192 透明底，四周留约 9 像素，按浅色纸底画。引擎用带多级贴图的 PNG，源稿与验收样张留在本目录。小尺寸的纸白是有意挖出的空处，别把整件染成同一个色。

根目录 `meta.json` 列出每类入口及数量。各类自己的 `meta.json` 里，`order` 依总览从左到右、从上到下排列，`names` 供中文名反查编号，`items` 用编号取文件名和所属部位。族名沿用物品表文件名。状态用动作编号，短名「糊、盖、敞」也能反查。毛病编号取数据里的 n，写成十进制，不补零。

| 类 | 全色总览 | 48 像素去色 | 取图 |
|---|---|---|---|
| 族标 | [11 枚](sheets/families/sheet.png) | [缩样](sheets/families/silhouettes.png) | `families` 下按 gun、luo、zhan、ding、yi、bie、tao、shao、zan、huang、lao |
| 口状态 | [3 枚](sheets/states/sheet.png) | [缩样](sheets/states/silhouettes.png) | `states` 下按 goo、lid、open |
| 毛病 | [14 枚](sheets/flaws/sheet.png) | [缩样](sheets/flaws/silhouettes.png) | `flaws` 下按 1 到 14 |
| 凹痕 | [24 枚](sheets/dents/sheet.png) | [缩样](sheets/dents/silhouettes.png) | `dents` 取 dents.json 的 id，「滑」仍叫 gai |
| 散装零件 | [66 枚](sheets/parts/sheet.png) | [缩样](sheets/parts/silhouettes.png) | `parts` 取 parts.json 的 id。每两行一组，依次是口、底和衬 |

## 画法和复验

- 共用形状在 `pressmarks.py`。方缺一角，圆只留一道环刀，软扯丝，气在板下薄边向上鼓。推用斜掌，敲用偏锤，钉有宽帽，变用折回的刨花，劈有楔子和分向两侧的断面。口、沿、底部件直接取物品稿的零件表。
- 环境沿用 [物品图说明](../items/README.md) 的 Python 依赖和 Godot 4.8。仓库根目录执行 `py -3 -B art/src/marks/build.py families states` 出这两类。可依同一格式任选已完成的类别。加 `--preview` 只出校样及贴图，跳过引擎。加 `--verify` 对照已交稿，临时校样写在忽略目录。
- 每类按数据逐一核名称和编号，检查 192 像素透明边、48 像素灰度墨形的两两交并比和母版规则。独立临时工程用 Godot 无界面导入并读回多级贴图。盲认使用 `.scratch` 中打乱顺序的灰度缩样。

## 盲认后的改动

- 族标的粘原来看成人影，改为上下黏合的垂丝。顶加挤出的圆泡，捞加真网眼，套改三层方箱。滚、晃、捎、攒保留向下滚、板端换高低、一大一小的挑子、投实心方块入罐的动作。
- 口状态中盖、敞看对，糊被认作缠胶带。改成中间的长滴和两侧短滴，留出两个透气的缺口。
- 毛病里的两枚撞舌被看成沙漏，改成前两只铃直立、第三只横躺。缠铃的垂泥改成软滴，空位改成单独留空的四角。铃形可提示发响，次数、先后仍须配合说明文案。
- 凹痕里的「贴着」原像杯把，改成绑在一起的圆和方。「赊」改为两只铃下面还两块半，「服软」改在块下拉出泥滴。两只相邻器皿的图仍需结合绳结、遮挡和断绳区分熟、让、念。
- 零件中左右斜口各补了升降方向，赶早改成沙漏，开场白保留斜栓。把容易混的石座、塞石、卡球拆成三种承口。磨子和撒三段分别用方变圆、三粒圆。歪嘴／翘嘴、里应／外合仍保留相对应的左右朝向。
