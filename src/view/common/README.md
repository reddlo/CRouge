# 共享刻版控件

全部是可直接 `preload(...).new()` 的 Control 脚本，逻辑尺寸以 1920 × 1080 为准。纯净检出可直接运行 `godot --headless -s tests/view/battle/common_check.gd -- --data .scratch/common-check`。

| 文件 | 用法 |
| --- | --- |
| cut_theme.gd | `CutTheme.make()` 返回 Theme。正文 `body()`，标题 `title()`。全局 `text_scale = 1.0 / 1.25`，`motion = 0 / 1 / 2`（关、少、全）。 |
| item_view.gd | `setup(card, "shelf")` 接契约四的单张卡，`"battle"` 与货架关刀痕，`"card"` 开刀痕。设置 `size` 后等比居中。可调 `set_water(0.5)`、`set_mouth("糊")`、`set_contents(分量, 刻痕条数)`、`flash()`。`anchor("hook" / "mouth" / "open")` 是本地坐标。 |
| item_card.gd | `setup(card, 实时状态文本)`。视图负责悬停时贴近物品放置说明卡，卡片自行处理带点词的解释。效果可用 `original` 传原值。 |
| cut_button.gd | 原生 Button，`new("Buy", true)` 为橙色主操作，监听 `pressed`。`lock("Not enough coins.")` 禁用，`lock()` 解锁。 |
| cut_panel.gd | `fill`、`rim`、`variant` 分别控制垫色、墨边宽、刀型。 |
| price_tag.gd | `setup(6, false)`，参数是金额、已卖出。 |
| placement_guide.gd | 在同一架子上层覆盖，`setup(可放框, 连线, 可合件)`，放下时 `clear()`。框用本地 Rect2，连线为 `{from: Vector2, to: Vector2, text: String}`，可合件为 ItemView 数组，只鼓起一回。可放、影响和合并判定均由使用方提供，拖动与点取共用。 |

## 物品成品

按契约五优先读取 `assets/art/items/<id>/`。母版预览包单独放在 `assets/art/fx/pilot/`，无对应图时显示名字黑坯。标题、按钮和物品名使用 Lilita One，正文与小字使用 Nunito SemiBold。来源和许可见 [字体清单](../../../assets/font/README.md)。英文按实际字宽在词间换行。数字和后面的词放在同一行。

`py -3 -B src/view/common/pack_items.py` 只烘母版预览包。物品图线可传 `art/src/items --out assets/art/items`，依赖同 `art/style/check.py`。SVG 视框原点为零，格数用 `data-slots` 或 `data-cells`，肚子用 pad 中带 data-cavity 的路径或 water 中 clipPath。hook、mouth、open 均为一对数，空格或逗号分隔。每档的底图、刀版、肚子遮罩大小一致，遮罩白色部分可装水，外面透明。

```json
{"cells":2,"size":[454,296],"hook":[180,11],"mouth":[227,9],"open":[227,294],"belly":{"1":[34,113]},"center":{"1":[227,74]}}
```

坐标为成品像素。正式四档包可直接用 `"belly":[[上,下],[上,下],[上,下],[上,下]]`，缺档的母版用档位键。center 是可选的肚内物件摆放点。不同档必须共用画布和吊点。运行时从日志切水位，禁止按水位另烘 PNG。
