class_name ItemView
extends Control
## 小图用 shelf / battle，说明卡用 card。所有锚点都返回控件局部坐标。

const Cut := preload("res://src/view/common/cut_theme.gd")
const Art := preload("res://src/view/common/item_art.gd")
const Belly := preload("res://src/view/common/belly.gdshader")

var card: Dictionary = {}
var mode: String = "shelf"
var water: float = 0.0
var mouth: String = ""
var stored: int = 0
var marks: int = 0
var emphasis: float = 0.0
var _art: Dictionary = {}
var _face := TextureRect.new()
var _over := Control.new()
var _shader := ShaderMaterial.new()
var _flash_left: float = 0.0
var _flash_ink: bool = false
var _tension: float = 0.0
var _pulse: float = 0.0
var _inner: Texture2D
var _box := Rect2()

func _init() -> void:
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_SCALE
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_face.mouse_filter = MOUSE_FILTER_IGNORE
	_shader.shader = Belly
	_face.material = _shader
	_over.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_face)
	add_child(_over)
	_over.draw.connect(_paint_details)
	resized.connect(_arrange)
	mouse_filter = MOUSE_FILTER_PASS
	set_process(false)

func _ready() -> void:
	# setup 和容器排版都可以发生在进树之前，此时不会收到 resized。
	_arrange()
	set_process(_flash_left > 0.0)

func setup(data: Dictionary, display_mode: String = "shelf") -> void:
	card = data
	mode = display_mode
	water = 0.0
	mouth = ""
	stored = 0
	marks = 0
	_flash_left = 0.0
	set_process(false)
	_art = Art.get_art(card)
	_face.visible = not _art.is_empty()
	_face.texture = _art.get("base")
	if _face.visible:
		_shader.set_shader_parameter("belly", _art.mask)
		_shader.set_shader_parameter("cuts", _art.cuts)
		_shader.set_shader_parameter("bounds", _art.bounds)
		_shader.set_shader_parameter("show_cuts", mode in ["card", "detail", "large"] and _art.cuts != null)
		_shader.set_shader_parameter("level", 0.0)
		_shader.set_shader_parameter("solid_accent", mode == "battle")
	var belly: Variant = card.get("belly")
	_inner = null
	if belly is Dictionary and str(belly.get("kind", "空")) != "空":
		_inner = Art.get_art(belly).get("base")
	if size == Vector2.ZERO:
		size = Vector2(clampi(int(card.get("cells", 1)), 1, 3) * 120 - 13, 218)
	set_pose(0, 0, 0)
	_arrange()

func _arrange() -> void:
	if size.x < 1.0 or size.y < 1.0:
		return
	var blank_height := 193.0 if mode == "battle" else 150.0
	var dims: Vector2 = _art.get("size", Vector2(size.x, minf(size.y, blank_height)))
	var fitted := dims * minf(size.x / dims.x, size.y / dims.y)
	_box = Rect2((size - fitted) * 0.5, fitted)
	if mode == "battle":
		# 吊绳让位给肚子。单格的宽度受满架限制，竖向留足能看见涨水的壁高。
		var squeeze := 1.18 if "圆" in str(card.get("tags","")) else 1.34
		_box.size.y = minf(size.y,fitted.y*squeeze)
		_box.position.y = (size.y-_box.size.y)*0.65
	_face.position = _box.position
	_face.size = _box.size
	pivot_offset = size * 0.5
	_emphasize()
	_redraw()

func _emphasize() -> void:
	if _art.is_empty() or _box.size.x < 1.0 or _box.size.y < 1.0:
		return
	var pad := minf(11.0, _box.size.x * 0.08) if emphasis > 0.0 else 0.0
	_shader.set_shader_parameter("pad", pad)
	_shader.set_shader_parameter("pad_uv", Vector2.ONE * pad / _box.size)

func _redraw() -> void:
	queue_redraw()
	_over.queue_redraw()

func anchor(key: String) -> Vector2:
	var fallback := Vector2(0.5, 0.0)
	match key:
		"hook": fallback = Vector2(0.33, 0.05)
		"open": fallback = Vector2(0.5, 0.98)
		"center": fallback = Vector2(0.5, 0.72)
		"bottom":
			if _art:
				fallback = Vector2(_art.center.x,minf(0.97,_art.bounds.y+0.022))
			else:
				fallback = Vector2(0.5,0.94)
	return _box.position + _box.size * Vector2(_art.get(key, fallback))

func set_water(value: float) -> void:
	var next := clampf(value, 0.0, 1.0)
	if is_equal_approx(next, water):
		return
	water = next
	if _art.is_empty():
		queue_redraw()
	else:
		_shader.set_shader_parameter("level", water)

func set_mouth(state: String) -> void:
	if mouth != state:
		mouth = state
		_over.queue_redraw()

func set_contents(amount: int, notches: int = 0) -> void:
	if stored != amount or marks != notches:
		stored = amount
		marks = notches
		_over.queue_redraw()

## 战斗用演出时钟驱动，商店可独立调用 flash()，两者都不创建 Tween。
func set_pose(accent: float, pulse: float = 0.0, taut: float = 0.0) -> void:
	var changed := (emphasis > 0) != (accent > 0)
	emphasis = accent
	if changed:
		_emphasize()
		queue_redraw()
	_pulse = pulse
	_tension = taut
	var strength := [0.0, 0.4, 1.0][clampi(Cut.motion, 0, 2)] as float
	scale = Vector2(1.0 + (pulse * 0.07 - taut * 0.027) * strength,
		1.0 + (pulse * 0.095 + taut * 0.035) * strength)

func flash(accent: bool = true) -> void:
	_flash_ink = not accent
	_flash_left = 0.35
	set_process(true)
	set_pose(float(accent), 0.05)

func _process(delta: float) -> void:
	if _flash_left <= 0.0:
		set_process(false)
		return
	_flash_left = maxf(0.0, _flash_left - delta)
	set_pose(float(_flash_left > 0.0 and not _flash_ink), sin(PI * _flash_left / 0.35))
	if _flash_left <= 0.0:
		set_process(false)

func _draw() -> void:
	if _box.size.x < 1.0:
		return
	if emphasis > 0.0:
		if mode == "battle":
			Cut.slab(self,_box.grow(3),Cut.ORANGE,1)
		else:
			if _art.is_empty():
				Cut.slab(self, _box.grow(7.0), Cut.ORANGE, 2)
			var p := _box.end
			var dx := _box.size.x * 0.35
			Cut.poly(self, [p.x-dx-13,p.y+12, p.x-dx+6,p.y+10, p.x-dx-8,p.y+37], Cut.ORANGE)
			Cut.poly(self, [p.x-dx+12,p.y+14, p.x-dx+32,p.y+9, p.x-dx+28,p.y+28], Cut.ORANGE)
			var a := _box.position
			Cut.poly(self, [a.x+20,a.y-12, a.x-1,a.y-31, a.x+17,a.y-35], Cut.ORANGE)
	if _art.is_empty():
		_blank()

func _blank() -> void:
	var tier := clampi(int(card.get("tier", 0)), 0, 3)
	var variant := posmod(str(card.get("id", "")).hash(), 3)
	var w := _box.size.x
	var h := _box.size.y
	var lip := minf(7.0 + tier * 3.0, minf(w, h) * 0.16)
	draw_set_transform(_box.position)
	Cut.slab(self, Rect2(0, 0, w, h), Cut.INK, variant)
	var active := mode == "battle" and emphasis > 0
	if active:
		Cut.slab(self,Rect2(0,0,w,h).grow(-6),Cut.ORANGE,variant)
	var ink := Cut.INK if active else Cut.PAPER
	var well := Rect2(lip, h * 0.56, w - lip * 2, h * 0.44 - lip)
	if well.size.y > 0:
		Cut.slab(self, well, Cut.PAPER, variant + 1)
		if water > 0:
			draw_rect(Rect2(well.position.x, well.end.y - water * well.size.y,
				well.size.x, water * well.size.y), Cut.WATER)
	var label := str(card.get("name", card.get("id", "无名")))
	var inner := w-16
	var point := mini(Cut.px(31), maxi(24, int(inner / maxi(1,label.length()))))
	if inner < label.length() * point and h >= 102:
		var split := ceili(label.length() * 0.5)
		point = mini(Cut.px(27), maxi(24, int(inner/split)))
		Cut.text(self, label.left(split), Rect2(5, 5, w-10, h*0.26), point, ink, true)
		Cut.text(self, label.substr(split), Rect2(5, h*0.27, w-10, h*0.26), point, ink, true)
	else:
		Cut.text(self, label, Rect2(2, 0, w-4, h*0.56), point, ink, true)
	draw_set_transform(Vector2.ZERO)

func _paint_details() -> void:
	if _box.size.x < 1:
		return
	var p := anchor("mouth")
	var u := clampf(minf(size.x / 105.0, size.y / 145.0), 0.35, 1.3)
	_over.draw_set_transform(p, 0, Vector2.ONE * u)
	match mouth:
		"糊":
			Cut.poly(_over, [-38,1,-26,-18,-12,-13,6,-16,34,-9,38,6,21,3,17,26,10,12,-9,7,-28,13], Cut.FOE)
			Cut.cut(_over, Vector2(-29,-3), Vector2(12,-9), 5)
		"盖":
			Cut.poly(_over, [-42,5,-38,-11,-9,-15,-8,-26,10,-24,11,-14,40,-10,42,7])
			Cut.cut(_over, Vector2(-30,-6), Vector2(26,-4), 6)
		"敞":
			Cut.poly(_over, [-41,-25,-28,-24,-9,4,-24,10, -40,-7], Cut.ME)
			Cut.poly(_over, [11,6,23,-18,42,-29,38,-5,23,11], Cut.ME)
	_over.draw_set_transform(Vector2.ZERO)
	_draw_changes(u)
	_draw_contents(u)

func _draw_changes(u: float) -> void:
	var patched: Dictionary = card.get("patched", {})
	for key: String in ["mouth", "bottom"]:
		if not patched.get(key):
			continue
		var p := anchor(key)
		_over.draw_set_transform(p, -0.08, Vector2.ONE * u)
		Cut.poly(_over, [-34,-13,36,-11,32,13,-37,10], Cut.INK)
		Cut.poly(_over, [-31,-10,32,-8,28,10,-34,7], Cut.FOE)
		for x: int in [-19, 16]:
			Cut.cut(_over, Vector2(x,-12), Vector2(x+3,12), 6, Cut.PAPER)
	_over.draw_set_transform(Vector2.ZERO)
	for i: int in mini(3, card.get("dents", []).size()):
		var a := anchor("bottom") + Vector2(_box.size.x*(-0.25+i*0.25),4)
		Cut.poly(_over, [a.x-9,a.y+4, a.x+2,a.y-10, a.x+10,a.y+5], Cut.PAPER)
		Cut.cut(_over, a - Vector2(8,0), a + Vector2(2,-10), 5.0, Cut.FOE)
	for i: int in mini(marks, 3):
		var q := _box.position + Vector2(_box.size.x-11, 11 + 10*i)
		Cut.cut(_over, q, q + Vector2(18,-6), 8, Cut.ME)

func _draw_contents(u: float) -> void:
	var p := anchor("center")
	var belly: Variant = card.get("belly")
	if stored > 0:
		var edge := clampf(17 + sqrt(float(stored)) * 2.6, 22, 56) * u
		Cut.slab(_over, Rect2(p - Vector2.ONE * edge/2, Vector2.ONE * edge), Cut.INK)
	elif _inner:
		var dim := _inner.get_size()
		var fit := dim * (44 * u / maxf(dim.x, dim.y))
		_over.draw_texture_rect(_inner, Rect2(p - fit/2, fit), false)
	elif belly is Dictionary and str(belly.get("kind", "空")) not in ["空", "", "空着"]:
		Cut.slab(_over, Rect2(p - Vector2(21,14)*u, Vector2(42,28)*u), Cut.FOE)
		Cut.cut(_over, p - Vector2(19,9)*u, p + Vector2(17,9)*u, 7 * u)
