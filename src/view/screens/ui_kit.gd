extends RefCounted
## 白天五页的界面零件（统筹 12-28；源在 art/src/ui/v3，README 写摆放、拉伸区、四种状态）。
## 图在 assets/art/ui/v3/<名>.png，两倍像素；manifest.json 记每张在 1920×1080 样稿里的 rect、锚点 pivot、
## 可拉伸件的固定边 margins（左上右下）和拉法 axes（x 只拉中间横段、xy 九宫格）。各页都从这里取图，不手写坐标。

const DIR := "res://assets/art/ui/v3/"
const SCALE := 2.0
static var _sprites: Dictionary = {}
static var _tex: Dictionary = {}

static func sprites() -> Dictionary:
	if _sprites.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "manifest.json"))
		if d is Dictionary:
			_sprites = d.get("sprites", {})
	return _sprites

static func has(name: String) -> bool:
	return sprites().has(name)

static func info(name: String) -> Dictionary:
	return sprites().get(name, {})

static func tex(name: String) -> Texture2D:
	if not _tex.has(name):
		var path := DIR + name + ".png"
		# 打包后读 .bc7z（tools/art/pack_art.gd 打的，BC7 原样再压一道）；开发态读导入结果
		var t: Texture2D = PackedArt.load_texture(path) if PackedArt.has(path) else null
		if t == null and ResourceLoader.exists(path):
			t = load(path)
		_tex[name] = t
	return _tex[name]

## 样稿里的参考矩形（含透明留白）。
static func rect(name: String) -> Rect2:
	var r: Array = info(name).get("rect", [0, 0, 0, 0])
	return Rect2(r[0], r[1], r[2], r[3])

static func pivot(name: String) -> Vector2:
	var p: Array = info(name).get("pivot", [0, 0])
	return Vector2(p[0], p[1])

static func size(name: String) -> Vector2:
	return rect(name).size

## 按样稿原位原大画。
static func put(c: CanvasItem, name: String, tint: Color = Color.WHITE) -> void:
	draw(c, name, rect(name), tint)

## 锚点放在 at，原大。
static func at(c: CanvasItem, name: String, anchor: Vector2, tint: Color = Color.WHITE) -> void:
	draw(c, name, Rect2(anchor - pivot(name), size(name)), tint)

## 锚点放在 at，绕锚点转 angle（价签、币）。画完把画笔还给 base。
static func turned(c: CanvasItem, name: String, anchor: Vector2, angle: float, base: Transform2D) -> void:
	c.draw_set_transform_matrix(base * Transform2D(angle, anchor))
	draw(c, name, Rect2(-pivot(name), size(name)))
	c.draw_set_transform_matrix(base)

## 画进 r：可拉伸件按 margins 拉（x 只拉横向、高照 r；xy 九宫格），别的整张缩放进 r。
static func draw(c: CanvasItem, name: String, r: Rect2, tint: Color = Color.WHITE) -> void:
	var t := tex(name)
	if t == null or r.size.x <= 0.0 or r.size.y <= 0.0:
		return
	var d := info(name)
	var axes := str(d.get("axes", ""))
	if not d.has("margins") or axes == "":
		c.draw_texture_rect(t, r, false, tint)
		return
	var m: Array = d.margins
	var src := t.get_size()
	var l := float(m[0])
	var tp := float(m[1])
	var rt := float(m[2])
	var bt := float(m[3])
	# 源切线（两倍像素）和目标切线（逻辑），邻片共用一条线，不逐片取整
	var sx := [0.0, l * SCALE, src.x - rt * SCALE, src.x]
	var dx := [r.position.x, r.position.x + l, r.end.x - rt, r.end.x]
	var sy := [0.0, src.y]
	var dy := [r.position.y, r.end.y]
	if axes == "xy":
		sy = [0.0, tp * SCALE, src.y - bt * SCALE, src.y]
		dy = [r.position.y, r.position.y + tp, r.end.y - bt, r.end.y]
	for j: int in sy.size() - 1:
		for i: int in 3:
			var s := Rect2(sx[i], sy[j], sx[i + 1] - sx[i], sy[j + 1] - sy[j])
			var dst := Rect2(dx[i], dy[j], dx[i + 1] - dx[i], dy[j + 1] - dy[j])
			if s.size.x > 0.0 and s.size.y > 0.0 and dst.size.x > 0.0 and dst.size.y > 0.0:
				c.draw_texture_rect_region(t, dst, s, tint)

## 按钮四种状态的后缀：先看能不能点，再看是否按住，最后看指针。
static func state(enabled: bool, down: bool, hover: bool) -> String:
	if not enabled:
		return "disabled"
	if down:
		return "pressed"
	return "hover" if hover else "normal"
