# 怎么让图没有 AI 味：给美术总监的调研要点

**先说结论**
- AI 味主要是设计问题，滤镜盖不住。生图模型只用来找剪影，定稿的形状、阴影和表情由人决定。
- 我的建议：主风格用「几何切形 + 孔版叠印」，战斗信息用「地图图例」的画法。两种墨叠出的第三色，正好拿来表示相邻物品在联动，图好看，战斗也看得懂。
- 单加颗粒滤镜没用，孔版风已经有[现成的 AI 提示词模板](https://www.stylekit.top/en/styles/risograph)。

文中没挂链接的数值和做法是我的经验起步值，要用样张校准。

## 一、凭什么一眼认出来

优设一位设计师把 AI 味归成[「平、黄、油」](https://www.uisdc.com/aigc-ui-3)，他认为最要命的是暗部太鲜艳。Krea 解释了根源：常用的审美打分模型[偏爱虚化背景、柔软质感和明亮画面](https://krea.ai/blog/flux-krea-open-source-release)。所以越是要求「精致完美」，越油。

| # | 怎么看出来 | 怎么避免 |
|---|---|---|
| 1 | [到处是均匀的油亮高光](https://istarry.com.cn/ps/aipaintingremovegreasyfeeling/) | 高光只能是手画的硬边形，一个角色最多一处 |
| 2 | 磨皮式过渡，明暗之间没有边 | 禁渐变，阴影单独算一种墨 |
| 3 | 暗部比亮部还艳 | 阴影色全局统一，压低饱和度 |
| 4 | [白和灰发黄](https://www.freepik.com/blog/fixing-openais-color-bias-with-simple-rgb-scaling/)（GPT-4o 时期最明显） | 纸色写死在色板里，抽查中性灰 |
| 5 | 背景虚化成光斑 | 前后景一样硬，靠明度和留白分层 |
| 6 | [高光对不上光源](https://itsme.biz/resources/how-to-spot-ai-art/)，凭空有轮廓光 | 规定唯一的阴影方向，或者干脆不打光 |
| 7 | 居中、对称、构图乏味 | 允许裁切、偏心、大块留白 |
| 8 | [细节说不出用途](https://itsme.biz/resources/how-to-spot-ai-art/) | 每个零件要答得出「干什么用」，答不出就删 |
| 9 | 相邻物体融在一起 | 分件画，交界处留缝或换色 |
| 10 | 线条无故断头，笔触不像同一支笔 | 只准三档线宽，端点形状统一 |
| 11 | 脚、弦、按钮的数目不对 | 设定表写明件数，每个状态都数一遍 |
| 12 | 重复物似同非同 | 要么用同一个矢量件，要么明显不同 |
| 13 | 乱码文字 | 图里不生成字，字交给引擎排 |
| 14 | 处处一样密，没有主次 | 一处密，三处空 |
| 15 | [自称版画，却有渐变和立体反光](https://www.louplr.com/blog/ai-art-styles-that-look-real) | 按第二节的规则逐条查 |
| 16 | [奇幻英雄、霓虹士兵、温馨店面](https://perthro.io/blog/2026-07-20-steam-ai-label-fight-trust)这类熟面孔 | 缩略图混进同类商店页，遮住名字还认得出才算过 |
| 17 | 同一角色换张图就变样 | 锁死部件库和比例表 |
| 18 | 封面和实机像两款游戏 | 封面用游戏内素材拼 |

单条都不算证据，[几条凑在一起才可疑](https://itsme.biz/resources/how-to-spot-ai-art/)。第 17 条有前车之鉴：Vapor World 换上 AI 过场后，玩家马上发现[角色每个镜头都不一样](https://indieforgames.com/steam-ai-art-backlash/)，工作室后来撤掉了这些过场。

## 二、机器不容易画油的风格

下列游戏只证明市场接受这条路，不能照搬它们的造型、配色和版式。

| 风格 | 造型规则 | 代码怎么强制 | 动效 | 市场参考 |
|---|---|---|---|---|
| 限色丝网 | 2–4 块平色，无渐变 | 归到最近的色板色，一色一层 | 整层滑入、换色 | [Hohokum](https://en.wikipedia.org/wiki/Hohokum)（无描边平色） |
| 孔版 | [两墨叠出第三色](https://reprographix.ink/risograph-printing/guide/)，允许套不准 | 正片叠底，各层偏移 1–3 像素，网点角度错开 | 受击时错位拉大，再合拢 | [Saltsea Chronicles](https://www.saltseachronicles.com/presskit) |
| 木口木刻 | 黑底刻白线，灰靠线的疏密 | 明度分四档，换成顺着形体走的排线 | 两三帧轮换刻线 | [Pentiment](https://www.gamereactor.eu/how-obsidan-brought-the-past-to-life-in-pentiment-1221583/)（近似，取自 15 世纪书籍插图） |
| 麻胶版 | 只有墨和纸，线要粗 | 二值化，去细枝，叠刀痕遮罩 | 正负形反转 | [The Cairn](https://killscreen.com/previously/articles/videogame-gets-its-art-style-15th-century-woodcuts/)（没查到是否发售） |
| 剪纸拼贴 | 一块一色，不描边 | 减少轮廓节点，直线配大弧 | 铆钉关节、翻面 | [Card Shark](https://unity.com/resources/card-shark-case-study)、[Papetura](https://www.gamedeveloper.com/design/crafting-world-paper-papetura) |
| 贴布 | 大布块加明线针脚 | 轮廓内缩，生成虚线 | 掀角、抽线 | [Quilts & Cats of Calico](https://monstercouch.com/press/sheet.php?p=quilts_and_cats_of_calico) |
| 刺绣 | 每块颜色一个针迹方向 | 每区一个方向场 | 只转针向；逐帧极贵 | [Scarlet Deer Inn](https://www.pcgamer.com/this-windswept-platformer-is-going-to-have-entirely-embroidered-character-art/)（每帧真绣） |
| 泥板 | 指印、压痕、厚薄不匀 | 不适合矢量，要真做真拍 | 定格 | [Hylics](https://killscreen.com/previously/articles/material-world-mason-lindroth/)、[Judero](https://en.wikipedia.org/wiki/Judero) |
| 铁皮玩具 | 平印图案贴简单体，有接缝和卡舌 | 只画折边线，禁反光 | 发条式顿挫 | 没查到合适的 2D 例子 |
| 标牌、图例 | 统一网格、线宽、圆角 | 用模板画，脚本查线宽 | 线路生长 | [Mini Metro](https://dinopoloclub.com/press/mini-metro/) |
| 教科书插图 | 剖面、引线、编号，一两种专色 | 统一描边和引线 | 剖开，标注逐条亮起 | 没查到 |
| 包装印刷 | 大色块、粗网点、套印色标 | 同孔版，网点更粗 | 像拆盒一样翻折 | 没查到 |
| 赛璐珞 | 一条墨线，一块平色，一块硬影 | 阴影只准一档 | 逐帧，成本高 | [Cuphead](https://www.inverse.com/article/36647-xbox-one-cuphead-animation) |
| 几何动物 | 直线加圆弧，[只数翅膀，不数羽毛](https://en.wikipedia.org/wiki/Charley_Harper) | 限制节点数，角度吸附 | 部件旋转、压扁 | [Thomas Was Alone](https://en.wikipedia.org/wiki/Thomas_Was_Alone)（纯矩形） |

**背景动效：** 只让局部小件动，比如一盏灯、一根线，整张背景不移动。

**避开中式观感：** 不用朱红配金、单色大红剪纸、对称团花、年画式黑线填色、水墨、印章和祥云。剪纸走不对称的大块切形，木刻走细密白线。

## 三、非人类角色

**剪影**
- 先画纯黑剪影，再谈颜色。Valve 做《军团要塞 2》时，就是[去掉内部细节看还认不认得出](https://steamcdn-a.akamaihd.net/apps/valve/2007/NPAR07_IllustrativeRenderingInTeamFortress2.pdf)。
- 每个角色只有一个「怪点」，比如重心极高、中间是空的、只有一条腿、总拖着东西。
- 从功能和习性出发，不从「动物加衣服」出发。验收时缩到 64 像素排成一排，两秒内要能分清。

**没有脸也有情绪**
- 早在 1944 年的实验里，34 名观众看几个几何图形移动，[只有 1 人没把它们当活物](https://www.open.edu/openlearn/society-politics-law/social-psychology-sense-making-crises/content-section-5.1)。
- 可用五个旋钮：重心高低、朝向、张开或收拢、动作快慢、和别人的距离。害怕是收拢加后仰，得意是重心抬高加慢动作。
- 每个角色再配一个专属「情绪器官」，如盖子、线头、影子或孔洞，全作不重复。

**像同一个作者画的**
- 共用规则：同一套墨色、三档线宽、两种转角、一种阴影方向、同一张部件比例表。
- 先定稿一个标杆角色，新角色都和它并排验收。
- 各阵营可以换刻法或网点，墨色不换。

**多状态立绘**
- 主要角色做五态：平常、起劲、受挫、说谎、告别。次要角色做两到三态。
- 每态至少改两样：剪影、朝向、道具、情绪器官。只换颜色或只歪一下不算。
- 自动检查：两态的黑影重合超过八成就退回。朝向登记成表，左、右、正、背、俯都要有，任何一种不超过四成。

## 四、技术管线

1. **草稿：** 只让模型出黑白剪影和姿势，一次几十张，人挑人改。不要拿成品渲染图去描。
2. **量化：** 用 OpenCV（Apache 2.0）去噪，再在 Lab 空间归到固定色板，关掉抖动。
3. **清理：** 用 scikit-image（BSD）做连通域，小于画面万分之八的碎块并进邻色，再平滑边界。
4. **矢量化：** 首选 [VTracer](https://github.com/visioncortex/vtracer)（MIT 或 Apache 2.0），支持固定色板。[Potrace](https://en.wikipedia.org/wiki/Potrace) 适合黑白稿，[pngquant](https://pngquant.org/) 适合位图，这两个是 GPL 或商业双授权。Inkscape（GPL）用来手工修节点。
5. **人工重画：** 重画阴影形、删节点、拆部件，这步不能省。

我在 Windows 上用 VTracer 1.1.0 试了一张脚本合成的「油球」图（1024 像素见方，不是真实 AI 图）：

| 做法 | 路径 | 颜色 | 大小 |
|---|---|---|---|
| 直接描 | 1107 | 1081 | 877 KB |
| 只限色板 | 387 | 5 | 499 KB |
| 量化加清理再描 | 6 | 5 | 5 KB |

第三种很干净，但看上去仍是「被压平的 3D 球」：高光成了一个洞，明暗交界一圈毛边。流程能去噪，去不掉 AI 的打光思路，所以才有第 5 步。

**在 Godot 4.8 里呈现**
- **拉伸：** 基准 1920×1080，[拉伸模式 `canvas_items`，比例 `expand`](https://docs.godotengine.org/en/stable/tutorials/rendering/multiple_resolutions.html)。
- **静态立绘和图标：** SVG 导入为 [`DPITexture`](https://docs.godotengine.org/en/stable/classes/class_dpitexture.html)，会随分辨率重新栅格化，还能用 `color_map` 换色。它仍标着实验性，要先做样张，并留好高分辨率 PNG 加 mipmap 的退路。
- **节点缩放：** 默认不会重新栅格化。[`oversampling_with_scale`](https://docs.godotengine.org/en/stable/classes/class_canvasitem.html) 可以打开，但每次缩放都耗 CPU，别用在持续的弹跳动画上。
- **会变形的部件：** 用 `Polygon2D` 配 `Skeleton2D`。它没有自带抗锯齿，[要开 MSAA 2D，且只有 Forward+ 和 Mobile 渲染器支持](https://docs.godotengine.org/en/stable/tutorials/2d/2d_antialiasing.html)。
- **网点和套印：** 用 shader 做，边缘靠 `fwidth` 平滑，MSAA 管不到这里。网点要贴在物体上，《奥伯拉丁》的开发者就遇到过[图案不跟画面走，看着像在蠕动](https://dukope.com/devlogs/obra-dinn/tig-32/)。网点大小按基准分辨率换算，720p 下周期小于 4 像素就改成平色。
- **SVG 限制：** [文字不会显示，复杂特性可能出错](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_images.html)。文字先转路径，滤镜和渐变一律不用。

**验收：** 720p、1080p、4K 各截一张，再加一张 64 像素剪影表和一张灰度图。灰度下分不清敌我和物品大小，就退回。

**上架提醒：** 用 AI 做出的美术只要进了成品或商店页，Steam 就[要求披露](https://www.notebookcheck.net/Steam-updates-AI-disclosure-form-requiring-developers-to-report-visible-and-in-game-AI-but-not-background-tools.1206103.0.html)。草稿经人重画后算不算，我没查到明确说法，建议照实写。

**没核实的**
- 第二节的游戏条目（Card Shark 除外）、《军团要塞 2》、1944 年实验和发黄那条，只看了搜索摘要或页面片段，没读全文。
- `DPITexture`、`Polygon2D` 和 shader 部分依据官方文档和经验，没有在 Godot 里实跑。
