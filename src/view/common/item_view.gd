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
var _dents: Array[Texture2D] = []
var _flaw: Texture2D
var _dent_size: float = 0.0
var _fold: bool = false
var _badge := Vector2.ZERO
var _count_extra := 0.0

func _init() -> void:
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_SCALE
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_face.mouse_filter = MOUSE_FILTER_IGNORE
	_shader.shader = Belly
	_face.material = _shader
	_over.mouse_filter = MOUSE_FILTER_IGNORE
	_over.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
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
	_read_marks()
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

func _read_marks() -> void:
	_dents.clear()
	for dent: Variant in card.get("dents",[]):
		var key := str(dent.get("id",dent.get("name",""))) if dent is Dictionary else str(dent)
		_dents.append(Art.mark("dents",key))
	# 原始物品表里的 flaw 是字符串，未解锁时不能据此把毛病画回来。
	var flaw: Variant = card.get("flaw")
	_flaw = Art.mark("flaws",str(int(flaw.n))) if flaw is Dictionary and flaw.has("n") else null

func _arrange() -> void:
	if size.x < 1.0 or size.y < 1.0:
		return
	# 720p 下，一枚至少要有约 32 个实际像素。过窄时只给最外一道和总数留位。
	_badge = Vector2.ZERO
	if card.has("tier") and size.x>=34 and size.y>=40:
		_badge = Vector2(clampf(floorf(size.x*0.34),34,44),clampf(floorf(size.y*0.29),40,52))
	var usable := size.x-_badge.x-3
	_fold = _dents.size()>1 and usable<_dents.size()*55
	_count_extra = 17.0 if _fold else 0.0
	var span := size
	_dent_size = 0
	if not _dents.is_empty():
		var room := usable-_count_extra if _fold else usable/_dents.size()-5
		_dent_size = floorf(minf(minf(room,size.y*0.45),clampf(size.y*0.32,48,68)))
		_dent_size = maxf(0,_dent_size)
		span.y -= _dent_size*0.84
	var blank_height := 193.0 if mode == "battle" else 150.0
	var dims: Vector2 = _art.get("size", Vector2(span.x, minf(span.y, blank_height)))
	var fitted := dims * minf(span.x / dims.x, span.y / dims.y)
	_box = Rect2((span - fitted) * 0.5, fitted)
	if mode == "battle":
		# 吊绳让位给肚子。单格的宽度受满架限制，竖向留足能看见涨水的壁高。
		var squeeze := 1.18 if "圆" in str(card.get("tags","")) else 1.34
		_box.size.y = minf(span.y,fitted.y*squeeze)
		_box.position.y = (span.y-_box.size.y)*0.65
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
	var u := clampf(minf(size.x / 105.0, size.y / 145.0), 0.35, 1.3)
	_draw_changes(u)
	if mouth:
		var mark := Art.mark("states",mouth)
		if mark:
			var rect := _mouth_rect(u)
			Cut.slab(_over,rect.grow(2.0),Cut.PAPER,1)
			_over.draw_texture_rect(mark,rect,false)
	_draw_contents(u)
	_draw_tier()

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
	_draw_marks()
	for i: int in mini(marks, 3):
		var q := _box.position + Vector2(_box.size.x-11, 11 + 10*i)
		Cut.cut(_over, q, q + Vector2(18,-6), 8, Cut.ME)

func flaw_rect() -> Rect2:
	if not _flaw:
		return Rect2()
	var edge := minf(minf(size.x*0.47,size.y*0.42),clampf(size.y*0.32,48,74))
	var x := maxf(0,_box.position.x-edge*0.52)
	if anchor("mouth").x < size.x*0.5:
		x = size.x-x-edge
	return Rect2(Vector2(x,maxf(0,_box.position.y-edge*0.74)).round(),Vector2.ONE*floorf(edge))

func _mouth_rect(u: float) -> Rect2:
	var edge := clampf(61.0*u,minf(48.0,size.x),80.0)
	var p := anchor("mouth")
	if not _flaw:
		p.y = maxf(p.y-edge*0.21,edge*0.5+2)
		return Rect2((p-Vector2.ONE*edge*0.5).round(),Vector2.ONE*edge)
	var room := Rect2(Vector2.ZERO,size)
	var flaw := flaw_rect()
	if flaw.get_center().x < size.x*0.5:
		room.position.x = flaw.end.x+3
		room.size.x = size.x-room.position.x
	else:
		room.size.x = flaw.position.x-3
	edge = floorf(maxf(1,minf(edge,room.size.x-4)))
	var x := clampf(p.x-edge*0.5,room.position.x+2,room.end.x-edge-2)
	var y := maxf(2,p.y-edge*0.71)
	return Rect2(Vector2(x,y).round(),Vector2.ONE*edge)

func dent_texture(i: int) -> Texture2D:
	return _dents[i] if i >= 0 and i < _dents.size() else null

func dent_rect(i: int) -> Rect2:
	if i < 0 or i >= _dents.size() or (_fold and i != _dents.size()-1):
		return Rect2()
	var pitch := _dent_size+5
	var w := _dent_size+_count_extra if _fold else pitch*_dents.size()-5
	var x := (size.x-w-_badge.x)*0.5+(0.0 if _fold else i*pitch)
	var y := minf(size.y-_dent_size,_box.end.y-_dent_size*0.13)
	return Rect2(Vector2(x,y).round(),Vector2.ONE*_dent_size)

func count_rect() -> Rect2:
	if not _fold:
		return Rect2()
	var rect := dent_rect(_dents.size()-1)
	return Rect2(rect.end.x-6,rect.end.y-30,_count_extra+6,30)

func tier_rect() -> Rect2:
	if _badge.is_zero_approx():
		return Rect2()
	var end := Vector2(minf(size.x,_box.end.x+_badge.x*0.3),minf(size.y,_box.end.y+_badge.y*0.35))
	if not _dents.is_empty():
		var last := dent_rect(_dents.size()-1)
		end.x = minf(size.x,last.end.x+_count_extra+_badge.x+4)
		end.y = last.end.y
	return Rect2((end-_badge).max(Vector2.ZERO).round(),_badge)

func _draw_tier() -> void:
	var rect := tier_rect()
	if not rect.has_area():
		return
	var tier := clampi(int(card.tier),0,3)
	Cut.slab(_over,rect.grow(1),Cut.PAPER,2)
	Cut.slab(_over,rect.grow(-1),Cut.INK,2)
	for i: int in tier+1:
		var p := Vector2(rect.get_center().x+7*(i-tier*0.5),rect.position.y+1)
		Cut.poly(_over,[p.x-2,p.y, p.x+3,p.y, p.x,p.y+10, p.x-2,p.y+9],Cut.PAPER)
	var text := Rect2(rect.position+Vector2(0,9),rect.size-Vector2(0,13))
	Cut.text(_over,Cut.TIERS[tier],text,mini(Cut.px(26),int(text.size.y)-2),Cut.PAPER,true)

func _draw_marks() -> void:
	if _flaw:
		var flaw := flaw_rect()
		Cut.slab(_over,flaw,Cut.FOE,1)
		Cut.slab(_over,flaw.grow(-3),Cut.PAPER,1)
		_over.draw_texture_rect(_flaw,flaw.grow(-4),false)
	for i: int in _dents.size():
		var rect := dent_rect(i)
		if rect.size.x < 10:
			continue
		Cut.slab(_over,rect,Cut.INK,2)
		Cut.slab(_over,rect.grow(-3),Cut.PAPER,2)
		if _dents[i]:
			_over.draw_texture_rect(_dents[i],rect.grow(-4),false)
		else:
			Cut.text(_over,"?",rect,Cut.px(),Cut.INK)
		if _fold:
			var count := count_rect()
			Cut.slab(_over,count,Cut.INK,2)
			Cut.text(_over,str(_dents.size()),count,24,Cut.PAPER,true)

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
