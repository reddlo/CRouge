class_name CutTheme
extends RefCounted
## 全局六色、字体与刻版笔触。尺寸均按 1920×1080 的逻辑坐标。

const INK := Color("#181926")
const PAPER := Color("#fffcf3")
const WATER := Color("#60d6e6")
const ORANGE := Color("#ff722e")
const FOE := Color("#594469")
const ME := Color("#748249")
const TIERS := ["1 级", "2 级", "3 级", "4 级"]   # 15：等级写数字
const BASE := Vector2(1920, 1080)
const BODY_PATHS := ["NotoSansSC.ttf"]

static var text_scale: float = 1.0
## 战斗画面的字框登记：每块画布画字时记下屏上占的框，分量签据此让位，检查据此查两两不相交。
static var texts: Dictionary = {}
static var _xform := Transform2D.IDENTITY
static var motion: int = 2
static var _body: Font
static var _title: Font

## 纯净工作树里可能只有 .import 清单，还没生成 .godot/imported。仅在编辑器读清单。
static func can_load(path: String) -> bool:
	if not ResourceLoader.exists(path):
		return false
	if not OS.has_feature("editor") or not FileAccess.file_exists(path+".import"):
		return true
	var config := ConfigFile.new()
	if config.load(path+".import") != OK:
		return false
	var target := str(config.get_value("remap","path",""))
	return target.is_empty() or FileAccess.file_exists(target)

static func _font_file(path: String) -> FontFile:
	if can_load(path):
		return load(path) as FontFile
	if FileAccess.file_exists(path):
		var font := FontFile.new()
		if font.load_dynamic_font(path) == OK:
			return font
	return null

## 正文一律用随包的思源黑体子集（assets/font/NotoSansSC.ttf，OFL），不用系统字体，所有机器看到的一样。
static func body() -> Font:
	if not _body:
		for file: String in BODY_PATHS:
			var font := _font_file("res://assets/font/" + file)
			if font:
				_body = font
				break
		if not _body:
			push_error("正文字体缺失：res://assets/font/NotoSansSC.ttf，先用标题字体顶上")
			_body = title()
	return _body

static func title() -> Font:
	if not _title:
		_title = _font_file("res://assets/font/CRougeCut.ttf")
	return _title

static func px(base: float = 24.0) -> int:
	return roundi(maxf(24.0, base) * clampf(text_scale, 1.0, 1.25))

static func make() -> Theme:
	var theme := Theme.new()
	theme.default_font = body()
	theme.default_font_size = px()
	theme.set_color("font_color", "Label", INK)
	theme.set_font("font", "Button", title())
	theme.set_font_size("font_size", "Button", px(32))
	theme.set_type_variation("CutTitle", "Label")
	theme.set_font("font", "CutTitle", title())
	theme.set_font_size("font_size", "CutTitle", px(44))
	return theme

static func team(side: int) -> Color:
	return ME if side == 0 else FOE

static func who(side: int) -> String:
	return "我方" if side == 0 else "对方"

static func poly(c: CanvasItem, coords: Array, color: Color = INK) -> void:
	var pts := PackedVector2Array()
	pts.resize(coords.size() >> 1)
	for i: int in pts.size():
		pts[i] = Vector2(coords[2 * i], coords[2 * i + 1])
	c.draw_colored_polygon(pts, color)

static func slab(c: CanvasItem, r: Rect2, color: Color, variant: int = 0) -> void:
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	var h := r.size.y
	var k := minf(15.0, minf(w, h) * 0.12)
	match posmod(variant, 3):
		0:
			poly(c, [x,y+k, x+k*2,y, x+w,y+k*0.35, x+w-k*0.4,y+h*0.46, x+w,y+h*0.58,
				x+w-k*0.3,y+h, x+w*0.21,y+h-k*0.25, x,y+h], color)
		1:
			poly(c, [x+k,y+k*0.42, x+w-k,y, x+w,y+h*0.65, x+w-k,y+h-k*0.35,
				x+w*0.6,y+h, x,y+h-k*0.4, x+k*0.4,y+h*0.32], color)
		_:
			poly(c, [x,y, x+w*0.63,y+k*0.4, x+w-k,y, x+w,y+k*1.7, x+w-k*0.4,y+h,
				x+w*0.38,y+h-k*0.25, x+k,y+h, x,y+h-k], color)

static func cut(c: CanvasItem, a: Vector2, b: Vector2, width: float, color: Color = PAPER) -> void:
	if width < 0.05 or a.distance_squared_to(b) < 0.01:
		return
	var d := (b - a).orthogonal().normalized() * width * 0.5
	c.draw_colored_polygon(PackedVector2Array([a, a.lerp(b, 0.42) + d, b, a.lerp(b, 0.5) - d]), color)

## 以中线为基准，按框宽收紧字距。绝不因长名字缩小到 24 px 以下。
static func text(c: CanvasItem, line: String, r: Rect2, size: int, color: Color = INK,
		bold: bool = false, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> void:
	if line.is_empty() or r.size.x <= 0.0:
		return
	var font := title() if bold and size >= 24 else body()
	var point := maxi(24, size)
	var width := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, point).x
	if width > r.size.x:
		point = maxi(24, floori(point * r.size.x / width))
		width = font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, point).x
	var p := Vector2(r.position.x, r.get_center().y + (font.get_ascent(point) - font.get_descent(point)) * 0.5)
	c.draw_string(font, p.round(), line, align, r.size.x, point, color)
	var id := c.get_instance_id()
	if texts.has(id):
		var left := r.position.x + (r.size.x - width) * (0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else (1.0 if align == HORIZONTAL_ALIGNMENT_RIGHT else 0.0))
		# 按字身（字号见方）记，不含行距；转过的字记四角，查相交按真实朝向。
		var used := Rect2(left, r.get_center().y - point * 0.5, minf(width, r.size.x), point)
		var corners := PackedVector2Array([used.position, Vector2(used.end.x, used.position.y), used.end, Vector2(used.position.x, used.end.y)])
		texts[id].append({"text": line, "rect": _xform * used, "poly": _xform * corners})

## 换画笔位置。和 draw_set_transform 一样，另记下来给字框登记换算到画布坐标。
static func place(c: CanvasItem, at: Vector2, angle: float = 0.0, scale: Vector2 = Vector2.ONE) -> void:
	c.draw_set_transform(at, angle, scale)
	_xform = Transform2D(angle, scale, 0.0, at)

## 一块画布开画时调：清空它上次的字框并开始登记。
static func track(c: CanvasItem) -> void:
	texts[c.get_instance_id()] = []
	_xform = Transform2D.IDENTITY

static func tracked(c: CanvasItem) -> Array:
	return texts.get(c.get_instance_id(), [])
