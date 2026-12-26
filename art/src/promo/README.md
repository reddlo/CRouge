# 《沉的那头》对外用图交付

**选了把名字直接刻进板腹的构图。** 看「沉」时眼睛刚好落在低处的斗边，看「头」时已经走到了抬起的空斗。两张主视觉、五个商店画幅、七档提手图标均已出图，未发布。

[横版主视觉](../../../assets/promo/stamp-3840x2160.png)　[竖版主视觉](../../../assets/promo/poster-1200x1800.png)　[最小横幅](../../../assets/promo/small-462x174.png)　[三案混排](proof/selection.png)　[图标原大对照](proof/native.png)

## 构图取舍

[三案混排](proof/selection.png)的每格宽 462 像素。三个方案使用相同字库、同一块板和同一对斗。

| 位置 | 构图 | 取舍 |
|---|---|---|
| 第二排左 | 板腹反白，入选 | 左边的大斗正在舀第三格，唯一的橙色贴在新水线上。题字跟着板向左压低 13°。拱腹留空，支点和提手落在画宽约 56% 处。右下那块板始终水平，两块板的角度差在小图上也能看见。 |
| 第一排中 | 左上横题，落选 | 题名读得快，视线却停在上沿。架子被夹在题名和方摞之间，过了架子才能看到水从哪边进来。 |
| 第三排右 | 左侧两行叠题，落选 | 字块压在左边有分量，但四个字和水花挤在一起，方摞也得缩小。小图里最重的东西变成了字。 |

竖版把两架错开上下挂，天的一滴水和满缸对着，板加斜，撤掉会挤住提手的滚圆。最窄横幅则把板放平到 8°，收短吊绳，保留两头的斗、三条刻度和拱腹里的白。架上有盛满的罐、有接得浅的船，还有空凳，板上有摞方和黏圆。封口家的平板在所有构图中都为 0°。

## 成品与校样

画面提交 **59e66a44**。每幅使用 [layout.py](layout.py) 中各自的支点、角度、板厚、挂架、斗和字位。下列题名尺寸量的是宽 462 像素时四字整体的外接框。

| 成品 PNG | 题名 | 462 宽混排 | 逐层 SVG |
|---|---:|---|---|
| [3840 × 2160 横版](../../../assets/promo/stamp-3840x2160.png) | 219 × 96 | [横版](proof/stamp.png) | [源图](svg/stamp-3840x2160.svg) |
| [1200 × 1800 竖版](../../../assets/promo/poster-1200x1800.png) | 237 × 155 | [竖版](proof/poster.png) | [源图](svg/poster-1200x1800.svg) |
| [920 × 430](../../../assets/promo/header-920x430.png) | 193 × 78 | [横幅](proof/header.png) | [源图](svg/header-920x430.svg) |
| [1232 × 706](../../../assets/promo/main-1232x706.png) | 227 × 106 | [主图](proof/main.png) | [源图](svg/main-1232x706.svg) |
| [600 × 900](../../../assets/promo/library-600x900.png) | 229 × 136 | [小竖版](proof/library.png) | [源图](svg/library-600x900.svg) |
| [1438 × 810](../../../assets/promo/hero-1438x810.png) | 220 × 92 | [宽图](proof/hero.png) | [源图](svg/hero-1438x810.svg) |
| [462 × 174](../../../assets/promo/small-462x174.png) | 174 × 63 | [小横幅](proof/small.png) | [源图](svg/small-462x174.svg) |

图标提交 **49da7651**。按项目现有应用图标用纸白底、墨色提手。小号按像素格单独调整原扣耳，16 像素图上实墨占 14 × 12 像素。[原大对照](proof/native.png)左边把 16 像素图最近邻放大，右上为 128、64、32、16 原大，右下三行分别以 64、32、16 原大混排。

| 档位 | 1024 | 512 | 256 | 128 | 64 | 32 | 16 |
|---|---|---|---|---|---|---|---|
| PNG | [1024](../../../assets/promo/handle-1024.png) | [512](../../../assets/promo/handle-512.png) | [256](../../../assets/promo/handle-256.png) | [128](../../../assets/promo/handle-128.png) | [64](../../../assets/promo/handle-64.png) | [32](../../../assets/promo/handle-32.png) | [16](../../../assets/promo/handle-16.png) |
| 混排 | [1024](proof/handle-1024.png) | [512](proof/handle-512.png) | [256](proof/handle-256.png) | [128](proof/handle-128.png) | [64](proof/handle-64.png) | [32](proof/handle-32.png) | [16](proof/handle-16.png) |

## 已完成与检查

- [plates.py](plates.py) 直接取用 [粗刻版母版](../../style/)。板、支点、水舌、吊斗、架子用 tableau，家当用 items，落块用 blocks，提手用 residents，天与封口家用 places。只保留「沉的那头」四字，从 [正式字库](../../../assets/font/CRougeCut.ttf) 经 press.glyph 排为路径。成品不依赖机器上的字体。未引入外部素材、字体或模型。
- 仓库根目录运行 `python -B -X utf8 art/src/promo/build.py check` 可检查现有成品。实测 Python 3.14.3、Pillow 13.0、resvg-py 0.6、Shapely 2.2、fontTools 4.69.1、Godot 4.8 stable。引擎路径可用环境变量 `GODOT` 指向控制台程序。
- 共 14 份 SVG，母版检查 0 处问题。[audit.py](audit.py) 在临时目录配对 SVG 与 PNG，给共享检查器逐幅登记第三格的橙色范围，退出即恢复。另查四字曲线与字库相符、缩图没有挡字、三格水位、空斗、空拱和水平远板。七档图标均连成一体，左孔闭合，右扣开口。
- [exclusion.py](exclusion.py) 在临时项目里复制仓库 Windows 预设和正式素材目录，用 Godot 无窗口导入并导出测试包。目录外同图对照正常入包，宣传图入包 0/14，源图探针入包 0/1。测试目录自动回收。
- 如需改版，`python -B -X utf8 art/src/promo/build.py prints` 重出画面，`python -B -X utf8 art/src/promo/build.py icons` 重出图标。省略末尾参数会重出两组并检查隔离。

## 没做或没验证

混排是本轮作者自检。七幅成品分别和五张同项目场景放在一起看，图标分别和五个游戏内剪影混看，小尺寸另看原大。没有做外部玩家停留测试、真实商店预览或完整游戏发行构建。校样含游戏内其他场景，仅供内部比稿。

## 交接

只取 [assets/promo](../../../assets/promo/) 的 14 张 PNG。保留其中的 `.gdignore`。当前游戏标题画面、程序图标、导出预设均未改动，无需其他线接入。后续发布由统筹另行安排。

## 契约建议

无需修改现有契约。宣传图单独存放，继续与运行时资源隔离。
