extends RefCounted
## 小跷跷板：战斗零件（板、两条木腿、箍桶、白底刻度牌）按比例画一份，给战斗以外的页用——
## 「怎么算赢」的示意、清早提示里「装水」的小图、结局吞物品那段的板。
## 坐标全按战斗的 1920×1080 逻辑坐标、以支点为原点；base 把支点放到画面上并定缩放。

const Cut := preload("res://src/view/common/cut_theme.gd")
const Parts := preload("res://src/view/battle/battle_parts.gd")
const Frame := preload("res://src/view/battle/battle_frame.gd")
const Dippers := preload("res://src/view/battle/battle_dippers.gd")

## 板跟着转的那一层（板上沿中心为原点、x 朝我方），画板上的东西用。
static func plank_xform(base: Transform2D, angle: float) -> Transform2D:
	return base * Transform2D(angle, Vector2.ZERO)

## 整架：支架 → 板（on_plank(板的变换) 在板上画东西）→ 两只桶。
## filled[side] 是那边装了几桶（可带小数，正在装的那格从下往上涨）；side 0 是我方（右），1 是对方（左）。
static func draw(c: CanvasItem, base: Transform2D, angle: float, filled: Array, need: int = 3,
		on_plank: Callable = Callable(), with_buckets: bool = true) -> void:
	c.draw_set_transform_matrix(base)
	Parts.put(c, "support", Parts.SUPPORT_AT - Frame.PIVOT)
	plank(c, base, angle)
	if on_plank.is_valid():
		on_plank.call(plank_xform(base, angle))
	if with_buckets:
		for side: int in 2:
			var dx := Frame.sign_side(side) * Frame.RADIUS
			var hang := Vector2(dx, tan(angle) * dx + 23)
			bucket(c, base * Transform2D(0.0, hang), side, float(filled[side]), need)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)

## 只画板（结局吞物品那段只要一块转着的板）。
static func plank(c: CanvasItem, base: Transform2D, angle: float) -> void:
	c.draw_set_transform_matrix(plank_xform(base, angle))
	Parts.put(c, "plank", -Parts.PLANK_AXIS)

## 一只箍桶，at 的原点是挂点。提梁和归属牌 → 桶身 → 程序水 → 桶箍 → 刻度牌和数字。
static func bucket(c: CanvasItem, at: Transform2D, side: int, level: float, need: int) -> void:
	var mirror := float(-Frame.sign_side(side))
	var flip := at * Transform2D(0.0, Vector2(mirror, 1.0), 0.0, Vector2.ZERO)
	c.draw_set_transform_matrix(at)
	Parts.put(c, Parts.bucket_name(side, "bail"), -Parts.BUCKET_HANG)
	Cut.text(c, Cut.who(side), Rect2(-66, -94, 132, 58), Cut.px(36), Cut.PAPER, true)
	Parts.put(c, Parts.bucket_name(side, "body"), -Parts.BUCKET_HANG)
	if level > 0.0:
		c.draw_set_transform_matrix(flip)
		Dippers._fill(c, minf(level, need) / need)
	c.draw_set_transform_matrix(at)
	Parts.put(c, Parts.bucket_name(side, "hoop"), -Parts.BUCKET_HANG)
	c.draw_set_transform_matrix(flip)
	Dippers._plate(c, level, need, -1, true)
	var h := 153.0 / need
	for i: int in range(1, need + 1):
		var y := 168 - i * h
		c.draw_set_transform_matrix(at * Transform2D(0.0, Vector2(mirror * 76, y + h / 2 + 3)))
		Cut.text(c, str(i), Rect2(-26, -h / 2, 52, h), mini(Cut.px(37), roundi(h - 4)), Cut.INK, true)
	c.draw_set_transform_matrix(at)
