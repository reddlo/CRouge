class_name CutTheme
extends RefCounted
## 全局六色、字体与刻版笔触。尺寸均按 1920×1080 的逻辑坐标。

const INK := Color("#181926")
const PAPER := Color("#fffcf3")
const WATER := Color("#60d6e6")
const ORANGE := Color("#ff722e")
const FOE := Color("#594469")
const ME := Color("#748249")
const TIERS := ["Level 1", "Level 2", "Level 3", "Level 4"]   # 15：等级写数字
const BASE := Vector2(1920, 1080)
const BODY_PATHS := ["Nunito-SemiBold.ttf"]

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

## 正文一律用随包的Nunito SemiBold（assets/font/Nunito-SemiBold.ttf，OFL），不用系统字体，所有机器看到的一样。
static func body() -> Font:
	if not _body:
		for file: String in BODY_PATHS:
			var font := _font_file("res://assets/font/" + file)
			if font:
				_body = font
				break
		if not _body:
			push_error("正文字体缺失：res://assets/font/Nunito-SemiBold.ttf，先用标题字体顶上")
			_body = title()
	return _body

static func title() -> Font:
	if not _title:
		_title = _font_file("res://assets/font/LilitaOne-Regular.ttf")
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
	return "You" if side == 0 else "Rival"

static func poly(c: CanvasItem, coords: Array, color: Color = INK) -> void:
	var pts := PackedVector2Array()
	pts.resize(coords.size() >> 1)
	for i: int in pts.size():
		pts[i] = Vector2(coords[2 * i], coords[2 * i + 1])
	c.draw_colored_polygon(pts, color)

## 块面：直边、四角方正，只在右下角一道规整的斜切（跟战斗画面收干净以后的名牌同一个样子）。
## variant 留着给老调用，不再变形状；整套界面边线都从这里出，改样子只改这一处。
static func chamfer(r: Rect2) -> PackedVector2Array:
	var k := floorf(minf(14.0, minf(r.size.x, r.size.y) * 0.2))
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y - k),
		Vector2(r.end.x - k, r.end.y), Vector2(r.position.x, r.end.y)])

static func slab(c: CanvasItem, r: Rect2, color: Color, _variant: int = 0) -> void:
	if r.size.x < 1.0 or r.size.y < 1.0:
		return
	c.draw_colored_polygon(chamfer(r), color)

## 块面的边线：等宽一圈，沿着同一个斜切。
static func outline(c: CanvasItem, r: Rect2, color: Color, width: float = 3.0) -> void:
	var pts := chamfer(r.grow(-width * 0.5))
	pts.append(pts[0])
	c.draw_polyline(pts, color, width, true)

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
	if record_text and width > r.size.x+1:
		overflows[line] = Vector2(width,r.size.x)
	var p := Vector2(r.position.x, r.get_center().y + (font.get_ascent(point) - font.get_descent(point)) * 0.5)
	ink(c,font,p.round(),line,align,maxf(width,r.size.x),point,color)
	var id := c.get_instance_id()
	if texts.has(id):
		var left := r.position.x + (r.size.x - width) * (0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else (1.0 if align == HORIZONTAL_ALIGNMENT_RIGHT else 0.0))
		# 按字身（字号见方）记，不含行距；转过的字记四角，查相交按真实朝向。
		var used := Rect2(left, r.get_center().y - point * 0.5, width, point)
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

## 只在词间断行。数字、带正负号的小数、百分数都和后一个词一起量。
static func wrap(face: Font, msg: String, point: int, limit: float) -> PackedStringArray:
	var rows := PackedStringArray()
	for line: String in msg.split("\n"):
		if face.get_string_size(line,0,-1,point).x <= limit:
			rows.append(line)
			continue
		var words := line.split(" ",false)
		var start := 0
		var cursor := 0
		var i := 0
		while i < words.size():
			var group := line.find(words[i],cursor)
			var end := group+words[i].length()
			while i+1 < words.size() and words[i].trim_prefix("(").trim_suffix("%").is_valid_float():
				i += 1
				end = line.find(words[i],end)+words[i].length()
			if cursor > start and face.get_string_size(line.substr(start,end-start),0,-1,point).x > limit:
				rows.append(line.substr(start,cursor-start))
				start = group
			cursor = end
			i += 1
		rows.append(line.substr(start,cursor-start))
	return rows

## 只在验收时记录送去绘制的实际字符串（包括分色、逐字、悬停提示）。
static var record_text := false
static var drawn := {}
static var overflows := {}
static func ink(c: CanvasItem, face: Font, pos: Vector2, line: String, align: HorizontalAlignment,
		span: float, point: int, color: Color) -> void:
	if record_text:
		drawn[line] = true
	c.draw_string(face,pos,line,align,span,point,color)

static func coin_text(n: int) -> String:
	return Plural.of(n,"coin")

## 截图、无头绘制一起查。每页单独清空，错误保留原句以便定位。
static func check_english(page: String) -> int:
	var cjk := RegEx.create_from_string("[\u3000-\u303f\u3400-\u9fff\uff01-\uff60“”‘’…—]")
	var count := 0
	for line: String in overflows:
		print(page," 超出 ",line," ",overflows[line])
		count += 1
	overflows.clear()
	for line: String in drawn:
		if cjk.search(line):
			print(page," 非英文绘字 ",line)
			count += 1
	drawn.clear()
	return count
