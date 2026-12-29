class_name ItemView
extends Control
## 小图用 shelf / battle，说明卡用 card。所有锚点都返回控件局部坐标。
## fill：商店货卡、背包、图鉴里按看得见的那块撑满控件（留一成边），不按格数；左下角用小方格标占几格。

const Cut := preload("res://src/view/common/cut_theme.gd")
const Art := preload("res://src/view/common/item_art.gd")
const Belly := preload("res://src/view/common/belly.gdshader")
const Motion := preload("res://src/view/common/water_motion.gd")
const Derived := preload("res://src/view/common/art_derived.gd")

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
var _shown := Rect2()   # 图上看得见的那块（新图四级共用画布，四周有空）
var _anchor := Rect2()  # 角标（等级、缺陷、强化、几个）挂靠的那块：按图原来的位置算，图为了让开角标缩小时它不动
var _dents: Array[Texture2D] = []
var _flaw: Texture2D
var _dent_size: float = 0.0
var _dent_list := false
var _badge := Vector2.ZERO
var _detail: bool = false
var _has_flaw: bool = false
var _dent_names := PackedStringArray()
var _dent_texts := PackedStringArray()
var _flaw_text := ""
var _flaw_name := ""
var _tiny := false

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
	_over.draw.connect(_timed_details)
	resized.connect(_arrange)
	mouse_filter = MOUSE_FILTER_PASS
	set_process(false)

func _ready() -> void:
	# setup 和容器排版都可以发生在进树之前，此时不会收到 resized。
	_arrange()
	set_process(_flash_left > 0.0)

func setup(data: Dictionary, display_mode: String = "shelf") -> void:
	var _c := FrameCost.begin()
	_setup_raw(data, display_mode)
	FrameCost.add("物品控件", _c)
	

func _setup_raw(data: Dictionary, display_mode: String = "shelf") -> void:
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
		_shader.set_shader_parameter("span", span_of(_art.mask))
		_shader.set_shader_parameter("amp", 0.0)
		_shader.set_shader_parameter("tilt", 0.0)
		_shader.set_shader_parameter("bubble_count", 0)
		_shader.set_shader_parameter("solid_accent", false)
		if mode == "battle":
			ring_of(_art.base)   # 开打前先把橙边的轮廓取好，触发那一下不卡
	var belly: Variant = card.get("belly")
	_inner = null
	if _detail and belly is Dictionary and belly.get("kind")=="套" and belly.get("id"):
		_inner = Art.get_art(belly).get("base")
	if size == Vector2.ZERO:
		size = Vector2(clampi(int(card.get("cells", 1)), 1, 3) * 120 - 13, 218)
	set_pose(0, 0, 0)
	_arrange()

func _read_marks() -> void:
	_detail = mode in ["card","detail","large"]
	_dents.clear()
	_dent_names.clear()
	_dent_texts.clear()
	for dent: Variant in card.get("dents",[]):
		var key := str(dent.get("id",dent.get("name",""))) if dent is Dictionary else str(dent)
		_dents.append(Art.mark("dents",key))   # 架上、背包、货卡也画强化图标（六边牌），不只说明卡
		# 卡上写玩家看到的名字（data/systems/dents.json：尖刺、挡板、跟右形……）；图标清单里的「尖」「沿」「贴着」是旧代号，只在卡片没给名字时兜底
		var shown := str(dent.get("name","")) if dent is Dictionary else ""
		if shown == "" or shown == key:
			shown = Art.mark_name("dents",key)
		_dent_names.append(shown if shown else "Perk")
		_dent_texts.append(str(dent.get("text","")) if dent is Dictionary else "")
	# 原始物品表里的 flaw 是字符串，未解锁时不能据此把毛病画回来。
	var flaw: Variant = card.get("flaw")
	_has_flaw = flaw is Dictionary and int(flaw.get("n",0))>0
	var code := str(int(flaw.n)) if _has_flaw else ""
	_flaw = Art.mark("flaws",code) if _has_flaw else null
	_flaw_text = str(flaw.get("clause","")) if _has_flaw else ""
	# 缺陷同理：卡上给的名字（只触发一次……）优先，图标清单里的「一锤子买卖」这类旧叫法只兜底
	_flaw_name = ""
	if _flaw:
		_flaw_name = str(flaw.get("name","")) if flaw is Dictionary else ""
		if _flaw_name == "":
			_flaw_name = Art.mark_name("flaws",code)

func _arrange() -> void:
	if size.x<1 or size.y<1:
		return
	_badge = Vector2.ZERO
	if card.has("tier") and size.x>=34 and size.y>=40:
		_badge = Vector2(clampf(floorf(size.x*0.34),34,44),clampf(floorf(size.y*0.29),40,52))
	_tiny = not _detail and size.y<112
	if mode == "fill":
		_fill_box()
		_finish_arrange()
		return
	var span := size
	var top := 0.0
	if _detail:
		top = 48.0 if _flaw else 0.0
		_dent_size = minf(77,(size.x-_badge.x-4)/maxi(1,_dents.size())-4)
		_dent_list = Array(_dent_names).any(func(s: String) -> bool: return Cut.title().get_string_size(s,0,-1,24).x > _dent_size)
		if not _dents.is_empty():
			span.y -= 44*_dents.size()+4 if _dent_list else 78
	elif _tiny:
		span.x -= maxf(32 if _dents else 0,_badge.x)+2
	else:
		top = 22.0 if mode=="battle" or mouth else 0.0
		span.y -= maxf(_badge.y*0.68,27 if _dents else 0)
	span = Vector2(maxf(1,span.x),maxf(1,span.y-top))
	var blank_height := 193.0 if mode == "battle" else 150.0
	var dims: Vector2 = _art.get("size", Vector2(span.x, minf(span.y, blank_height)))
	var fitted := dims * minf(span.x / dims.x, span.y / dims.y)
	_box = Rect2((span - fitted) * 0.5, fitted)
	if mode == "battle":
		# 吊绳让位给肚子。单格的宽度受满架限制，竖向留足能看见涨水的壁高。
		var squeeze := 1.18 if "圆" in str(card.get("tags","")) else 1.34
		_box.size.y = minf(span.y,fitted.y*squeeze)
		_box.position.y = (span.y-_box.size.y)*0.65
	_box.position.y += top
	_shown = _box
	_finish_arrange()

func _finish_arrange() -> void:
	_anchor = _shown
	_avoid_marks()
	_face.position = _box.position
	_face.size = _box.size
	pivot_offset = size * 0.5
	_emphasize()
	_redraw()

## 撑满：看得见的那块等比放进控件、四边各留一成；画布上的空白可以伸到控件外面（透明）。
const FILL_PAD := 0.1
func _fill_box() -> void:
	var room := size * (1.0 - FILL_PAD * 2)
	if _art.is_empty():
		var blank := Vector2(room.x, minf(room.y, 150.0))
		_box = Rect2((size - blank) * 0.5, blank)
		_shown = _box
		return
	var dims: Vector2 = _art.size
	var used := used_of(_art.base)
	var body := used.size * dims
	var k := minf(room.x / maxf(1.0, body.x), room.y / maxf(1.0, body.y))
	var at := (size - body * k) * 0.5
	_shown = Rect2(at, body * k)
	_box = Rect2(at - used.position * dims * k, dims * k)

## 角标压图：细线条、占地散的图（弹弓、苍蝇拍、鱼钩……）在小格里同时带等级、强化、缺陷时，角标会压住一大块。
## 角标位置不动，按图的不透明像素量一下被盖了多少；超过 MARK_COVER 就把图以上沿正中为准一步步缩小，
## 缩到盖得少于它为止（最多缩到七成）。量法和 card_check 的遮挡检查一样，图的透明度按 24×24 取样、按图缓存。
const MARK_COVER := 0.15
const MARK_STEPS := [0.94, 0.88, 0.82, 0.76, 0.7]
static var _alpha: Dictionary = {}

func _mark_rects() -> Array[Rect2]:
	var out: Array[Rect2] = [tier_rect().grow(1), flaw_rect().grow(2), count_rect().grow(2)]
	for m: Dictionary in dent_marks():
		out.append(m.rect)
	return out.filter(func(r: Rect2) -> bool: return r.has_area())

static func _alpha_of(tex: Texture2D) -> PackedByteArray:
	var _c := FrameCost.begin()
	var _r = __alpha_of_raw(tex)
	FrameCost.add("读回像素", _c)
	return _r

static func __alpha_of_raw(tex: Texture2D) -> PackedByteArray:
	var key := tex.resource_path if tex.resource_path != "" else str(tex.get_rid())
	if _alpha.has(key):
		return _alpha[key]
	var pre: Variant = Derived.alpha(key)   # 打包前算好的（tools/art/derive_art.gd），不用从显卡读回整张图
	var out: PackedByteArray = pre if pre != null else alpha_image(_image(tex))
	_alpha[key] = out
	return out

static func alpha_image(img: Image) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(24 * 24)
	if img != null and not img.is_empty():
		for y: int in 24:
			for x: int in 24:
				var at := Vector2i(((Vector2(x, y) + Vector2.ONE * 0.5) / 24.0 * Vector2(img.get_size())).floor())
				out[y * 24 + x] = 1 if img.get_pixelv(at).a >= 0.5 else 0
	return out

## 读回整张图（解压好）；只在没有预先算好的数据时才走这里。
static func _image(tex: Texture2D) -> Image:
	var img := tex.get_image() if tex != null else null
	if img != null and img.is_compressed():
		img.decompress()
	return img

func cover_of(box: Rect2, ink: Array[Rect2]) -> float:
	var bits := _alpha_of(_art.base)
	var count := 0
	var hit := 0
	for y: int in 24:
		for x: int in 24:
			if bits[y * 24 + x] == 0:
				continue
			count += 1
			var at := box.position + (Vector2(x, y) + Vector2.ONE * 0.5) / 24.0 * box.size
			for r: Rect2 in ink:
				if r.has_point(at):
					hit += 1
					break
	return float(hit) / maxi(1, count)

## 让位还不够时，角标整体左右换边（等级去左下、强化去右下、缺陷去左上）。不镜像图（有的图有方向）。
## 换不换边按「这张图、这种格子」定一次（假设满配：等级、三个强化、一个缺陷），同一件物品同一种格子里位置固定。
var _flip := false
static var _flips: Dictionary = {}

func _mirror(r: Rect2) -> Rect2:
	return Rect2(size.x - r.end.x, r.position.y, r.size.x, r.size.y) if _flip and r.has_area() else r

func flaw_rect() -> Rect2:
	return _mirror(_flaw_rect_raw())

func count_rect() -> Rect2:
	return _mirror(_count_rect_raw())

func tier_rect() -> Rect2:
	return _mirror(_tier_rect_raw())

func dent_marks() -> Array[Dictionary]:
	var out := _dent_marks_raw()
	if _flip:
		for m: Dictionary in out:
			m.rect = _mirror(m.rect)
	return out

## 图缩小时放在哪：上中、左上、右上、正中偏上，都试，取盖得最少的。
const MARK_SPOTS := [Vector2(0.5, 0.0), Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(0.5, 0.35)]

func _best_fit(base_box: Rect2, ink: Array[Rect2]) -> Array:
	var best := base_box
	var best_cover := cover_of(base_box, ink)
	if best_cover <= MARK_COVER:
		return [best, best_cover]
	for k: float in MARK_STEPS:
		var room := base_box.size * (1.0 - k)
		var found := false
		for spot: Vector2 in MARK_SPOTS:
			var cand := Rect2(base_box.position + room * spot, base_box.size * k)
			var c := cover_of(cand, ink)
			if c < best_cover - 0.0001:
				best = cand
				best_cover = c
			if c <= MARK_COVER:
				found = true
		if found:
			break
	return [best, best_cover]

## 满配假设下哪一边好：先试原样，原样缩到底还盖得多、换边更少才换。
func _decide_flip(base_box: Rect2) -> bool:
	var key := "%s|%dx%d|%s|%s" % [_art.base.resource_path if _art.base.resource_path != "" else str(_art.base.get_rid()), int(size.x), int(size.y), mode, _tiny]
	if _flips.has(key):
		return _flips[key]
	var keep_dents := _dents.duplicate()
	var keep_has := _has_flaw
	var keep_flaw := _flaw
	var keep_names := _dent_names.duplicate()
	while _dents.size() < 3:
		_dents.append(null)
		_dent_names.append("")
	_has_flaw = true
	if _flaw == null:
		_flaw = Art.mark("flaws", "1")
	_flip = false
	var plain: float = _best_fit(base_box, _mark_rects())[1]
	var flipped := plain
	if plain > MARK_COVER:
		_flip = true
		flipped = _best_fit(base_box, _mark_rects())[1]
	_dents = keep_dents
	_dent_names = keep_names
	_has_flaw = keep_has
	_flaw = keep_flaw
	var choice := flipped < plain - 0.01
	_flips[key] = choice
	_flip = false
	return choice

func _avoid_marks() -> void:
	_flip = false
	if _detail or mode == "battle" or _art.is_empty() or _art.get("base") == null:
		return
	var base_box := _box
	var base_shown := _shown
	_flip = _decide_flip(base_box)
	var ink := _mark_rects()
	if ink.is_empty():
		return
	var fit := _best_fit(base_box, ink)
	var best: Rect2 = fit[0]
	if best == base_box:
		return
	var k2 := best.size.x / maxf(1.0, base_box.size.x)
	_shown = Rect2(best.position + (base_shown.position - base_box.position) * k2, base_shown.size * k2)
	_box = best
	_face.position = _box.position
	_face.size = _box.size

func _emphasize() -> void:
	if _art.is_empty() or _box.size.x < 1.0 or _box.size.y < 1.0:
		return
	# 战斗里改由 _draw_ring 沿外形描橙边，shader 不再垫底片
	var pad := minf(11.0, _box.size.x * 0.08) if emphasis > 0.0 and mode != "battle" else 0.0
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

## 20 号文档第四节：水面怎么动由 WaterMotion.sample 算好交来（显示水位、起伏、倾斜、相位、波数）。
## 画出来不到 64 像素高的只留水位和一条水线；减少动态时 sample 本身就只给水位。
const SMALL_PX := 64.0
static var _spans: Dictionary = {}
static var _used: Dictionary = {}

## 图上不透明像素的外框（UV）。读不到图就当整张。
static func used_of(tex: Texture2D) -> Rect2:
	var _c := FrameCost.begin()
	var _r = _used_of_raw(tex)
	FrameCost.add("读回像素", _c)
	return _r

static func _used_of_raw(tex: Texture2D) -> Rect2:
	if tex == null:
		return Rect2(0, 0, 1, 1)
	var key := tex.resource_path if tex.resource_path != "" else str(tex.get_rid())
	if not _used.has(key):
		var pre: Variant = Derived.used(key)
		_used[key] = pre if pre != null else used_image(_image(tex))
	return _used[key]

static func used_image(img: Image) -> Rect2:
	if img == null or img.is_empty():
		return Rect2(0, 0, 1, 1)
	var r := img.get_used_rect()
	var dims := Vector2(img.get_size())
	return Rect2(Vector2(r.position) / dims, Vector2(r.size) / dims) if r.size.x > 0 and r.size.y > 0 else Rect2(0, 0, 1, 1)

func set_motion(m: Dictionary, seed: float = 0.0) -> void:
	water = clampf(float(m.get("level", water)), 0.0, 1.0)
	if _art.is_empty():
		queue_redraw()
		return
	apply_motion(_shader, _box.size, _art.bounds, m, seed)

## 把一份水面交给肚子 shader（物品和样片共用）。box：画出来多大；bounds：肚子上下沿（UV）。
static func apply_motion(mat: ShaderMaterial, box: Vector2, bounds: Vector2, m: Dictionary, seed: float = 0.0) -> void:
	var level := clampf(float(m.get("level", 0.0)), 0.0, 1.0)
	var small := box.y * float(bounds.y - bounds.x) < SMALL_PX
	var full := level >= Motion.FULL_AT
	mat.set_shader_parameter("level", level)
	mat.set_shader_parameter("amp", float(m.get("amp", 0.0)))
	mat.set_shader_parameter("tilt", float(m.get("tilt", 0.0)))
	mat.set_shader_parameter("phase", float(m.get("phase", 0.0)))
	mat.set_shader_parameter("waves", float(m.get("waves", 2.0)))
	mat.set_shader_parameter("small", small)
	var line_px := 2.0 if small else (7.0 if full else 4.0)
	mat.set_shader_parameter("line_uv", line_px / maxf(1.0, box.y) if level > 0.0 else 0.0)
	mat.set_shader_parameter("aspect", box.x / maxf(1.0, box.y))
	var still := float(m.get("amp", 0.0)) <= 0.0 and float(m.get("tilt", 0.0)) == 0.0
	var dots: Array = [] if small or still else Motion.bubbles(m, seed)
	var packed := PackedVector3Array()
	for d: Array in dots:
		packed.append(Vector3(d[0], d[1], d[2]))
	while packed.size() < 5:
		packed.append(Vector3.ZERO)
	mat.set_shader_parameter("bubbles", packed)
	mat.set_shader_parameter("bubble_count", dots.size())

## 肚子遮罩左右沿（UV），起伏按这段宽度平均为零。
static func span_of(mask: Texture2D) -> Vector2:
	var _c := FrameCost.begin()
	var _r = _span_of_raw(mask)
	FrameCost.add("读回像素", _c)
	return _r

static func _span_of_raw(mask: Texture2D) -> Vector2:
	if mask == null:
		return Vector2(0, 1)
	var key := mask.resource_path if mask.resource_path != "" else str(mask.get_rid())
	if not _spans.has(key):
		var pre: Variant = Derived.used(key)
		_spans[key] = Vector2(pre.position.x, pre.end.x) if pre != null else span_image(_image(mask))
	return _spans[key]

static func span_image(img: Image) -> Vector2:
	if img == null or img.is_empty():
		return Vector2(0, 1)
	var used := img.get_used_rect()
	var w := float(img.get_width())
	return Vector2(used.position.x / w, used.end.x / w) if used.size.x > 0 else Vector2(0, 1)

func set_mouth(state: String) -> void:
	if mouth != state:
		mouth = state
		if not _detail and mode!="battle":
			_arrange()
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

func _timed_details() -> void:
	var c := FrameCost.begin()
	_paint_details()
	FrameCost.add("物品细节", c)

func _draw() -> void:
	var c := FrameCost.begin()
	_draw_raw()
	FrameCost.add("物品底", c)

func _draw_raw() -> void:
	if _box.size.x < 1.0:
		return
	if emphasis > 0.0:
		if mode == "battle":
			_draw_ring()
		else:
			if _art.is_empty():
				Cut.slab(self, _box.grow(7.0), Cut.ORANGE, 2)
			var p := _shown.end
			var dx := _shown.size.x * 0.35
			Cut.poly(self, [p.x-dx-13,p.y+12, p.x-dx+6,p.y+10, p.x-dx-8,p.y+37], Cut.ORANGE)
			Cut.poly(self, [p.x-dx+12,p.y+14, p.x-dx+32,p.y+9, p.x-dx+28,p.y+28], Cut.ORANGE)
			var a := _shown.position
			Cut.poly(self, [a.x+20,a.y-12, a.x-1,a.y-31, a.x+17,a.y-35], Cut.ORANGE)
	if _art.is_empty():
		_blank()

## 战斗里触发的那一下：沿物品外形等宽往外扩一圈橙边，垫在物品后面（做法同板上块的外线）。
## 轮廓从底图透明边取、磨顺；每个连通的实心块各一圈，里面的镂空不填。
## 宽 9 个单位：1280×720 下 6 像素、4K 下 18 像素（4 像素满屏时不够显眼）。
const RING := 9.0
static var _rings: Dictionary = {}

func _draw_ring() -> void:
	var tex: Texture2D = _art.get("base")
	if tex == null:
		return
	var face := Rect2(_face.position, _face.size)
	for norm: PackedVector2Array in ring_of(tex):
		var pts := PackedVector2Array()
		for q: Vector2 in norm:
			pts.append(face.position + q * face.size)
		# 外扩一整块涂橙、垫在物品后面，物品盖住里面，露出来的就是等宽的一圈；不用粗折线（拐角会起刺）
		for grown: PackedVector2Array in Geometry2D.offset_polygon(pts, RING, Geometry2D.JOIN_ROUND):
			if Geometry2D.is_polygon_clockwise(grown) != Geometry2D.is_polygon_clockwise(pts):
				continue   # 往外扩时冒出来的内洞，不画
			if Geometry2D.triangulate_polygon(grown).is_empty():
				continue
			draw_colored_polygon(grown, Cut.ORANGE)
			var loop := grown.duplicate()
			loop.append(grown[0])
			draw_polyline(loop, Cut.ORANGE, 1.0, true)

## 底图的外形轮廓（0..1），按图缓存；一张图第一次用时取一次。
static func ring_of(tex: Texture2D) -> Array:
	var _c := FrameCost.begin()
	var _r = _ring_of_raw(tex)
	FrameCost.add("描轮廓", _c)
	return _r

static func _ring_of_raw(tex: Texture2D) -> Array:
	var key := tex.resource_path if tex.resource_path != "" else str(tex.get_rid())
	if _rings.has(key):
		return _rings[key]
	var pre: Variant = Derived.ring(key)
	var out: Array = pre if pre != null else ring_image(_image(tex))
	_rings[key] = out
	return out

static func ring_image(img: Image) -> Array:
	var out: Array = []
	if img != null and not img.is_empty():
		var bits := BitMap.new()
		bits.create_from_image_alpha(img, 0.5)
		var size := Vector2(img.get_size())
		var polys := bits.opaque_to_polygons(Rect2i(Vector2i.ZERO, img.get_size()), maxf(2.0, size.y / 160.0))
		var biggest := 0.0
		for poly: PackedVector2Array in polys:
			biggest = maxf(biggest, absf(_poly_area(poly)))
		for poly: PackedVector2Array in polys:
			if absf(_poly_area(poly)) < biggest * 0.02:
				continue   # 零星小块不描
			var norm := _chaikin(_chaikin(poly))
			for i: int in norm.size():
				norm[i] = norm[i] / size
			out.append(norm)
	return out

static func _chaikin(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		out.append(a.lerp(b, 0.25))
		out.append(a.lerp(b, 0.75))
	return out

static func _poly_area(pts: PackedVector2Array) -> float:
	var sum := 0.0
	for i: int in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		sum += a.x * b.y - b.x * a.y
	return sum * 0.5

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
	var label := str(card.get("name", card.get("id", "Item")))
	var inner := w-16
	var point := Cut.px(31)
	var rows := Cut.wrap(Cut.title(),label,point,inner)
	if h >= 102 and rows.size() == 2:
		for i: int in 2:
			Cut.text(self,rows[i],Rect2(5,4+i*h*0.27,w-10,h*0.27),point,ink,true)
	else:
		Cut.text(self,label,Rect2(2,0,w-4,h*0.56),point,ink,true)
	draw_set_transform(Vector2.ZERO)

func _paint_details() -> void:
	if _box.size.x < 1:
		return
	var u := clampf(minf(size.x / 105.0, size.y / 145.0), 0.35, 1.3)
	if _detail:
		_draw_changes(u)
		_draw_contents(u)
	else:
		_draw_edges()
	if mouth:
		var mark := Art.mark("states",mouth)
		if mark:
			var rect := _mouth_rect(u)
			Cut.slab(_over,rect.grow(2.0),Cut.PAPER,1)
			_over.draw_texture_rect(mark,rect,false)
	_draw_tier()
	if mode == "fill" and not bool(card.get("hide_cells",false)):   # 图鉴里没见过的涂黑，不露占几格
		draw_cells(_over,Rect2(Vector2.ZERO,size),int(card.get("cells",1)))

func _draw_changes(u: float) -> void:
	var patched: Dictionary = card.patched if card.get("patched") is Dictionary else {}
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

func _flaw_rect_raw() -> Rect2:
	if not _has_flaw:
		return Rect2()
	if _detail:
		return Rect2(0,0,size.x,44)
	if not marks_small() and _flaw:
		var e := mark_edge()   # 缺陷放裂瓦图标，在右上角
		return Rect2(Vector2(clampf(_anchor.end.x-e*0.75,0,size.x-e),clampf(_anchor.position.y-e*0.25,0,size.y-e)).round(),Vector2.ONE*e)
	var edge := 15.0 if _tiny else clampf(minf(size.x,size.y)*0.23,15,25)
	return Rect2((_anchor.position-Vector2(edge*0.56,edge*0.4)).max(Vector2.ZERO).round(),Vector2.ONE*edge)

## 小图标多大：控件短边的两成多，最大 40。小到认不出（不到 22）或者是挤小的那种，退回旧的数字和裂纹。
func mark_edge() -> float:
	return clampf(floorf(minf(size.x,size.y)*0.26),0,40)

func marks_small() -> bool:
	return _tiny or mark_edge() < 22 or mode == "battle"   # 战斗里怎么标归战斗线，这里只管白天的架子、背包、货卡、图鉴

const MORE_PX := 24

## 强化图标：左下角一件排一个，最多三个；排不下时最后一格写「+2」。返回 [{rect, i}]，i = -1 是那格「+N」。
func _dent_marks_raw() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _detail or _dents.is_empty() or marks_small():
		return out
	var e := mark_edge()
	var limit := size.x
	if not _badge.is_zero_approx() and not bool(card.get("hide_tier",false)):
		limit = _tier_rect_raw().position.x-2
	var x0 := clampf(_anchor.position.x-4,0,maxf(0,size.x-e))
	var fit := clampi(floori((limit-x0+3)/(e+3)),1,3)
	var y := _anchor.end.y-(e if mode == "fill" else e*0.75)
	y = clampf(y,0,size.y-e)
	var n := _dents.size()
	var icons := n if n <= fit else fit-1
	for i: int in icons:
		out.append({"rect":Rect2(Vector2(x0+i*(e+3),y).round(),Vector2.ONE*e),"i":i})
	if icons < n:
		# 那一格写「+2」；格子太小写不下时只写总数「3」（配前面那一枚图标），不留半截
		var label := "+%d" % (n-icons)
		if Cut.title().get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,MORE_PX).x > e-2:
			label = str(n)
		out.append({"rect":Rect2(Vector2(x0+icons*(e+3),y).round(),Vector2.ONE*e),"i":-1,"more":n-icons,"label":label})
	return out

## 悬停说明：图标的框（控件里的坐标）、名字、效果。
func icon_tips() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _detail or marks_small():
		return out
	for m: Dictionary in dent_marks():
		if m.i >= 0:
			out.append({"rect":m.rect,"title":"Perk · "+_dent_names[m.i],"text":_dent_texts[m.i]})
		else:
			var rest := PackedStringArray()
			for j: int in range(_dents.size()-int(m.more),_dents.size()):
				rest.append(_dent_names[j])
			out.append({"rect":m.rect,"title":"More perks: %d" % int(m.more),"text":", ".join(rest)})
	if _has_flaw and _flaw and not bool(card.get("hide_flaw",false)):
		out.append({"rect":flaw_rect(),"title":"Flaw · "+_flaw_name,"text":_flaw_text})
	return out

func _mouth_rect(u: float) -> Rect2:
	var p := anchor("mouth")
	var top := 48.0 if _detail and _flaw else 0.0
	var water_top := _box.position.y+float(_art.get("bounds",Vector2(0.56,1)).x)*_box.size.y
	var bottom := minf(floorf(water_top)-2,maxf(p.y+4,top+30))
	if not _detail:
		bottom = minf(bottom,_shown.position.y+_shown.size.y*0.075)
	var corner := _has_flaw and not _detail
	var right_side := corner and not marks_small() and _flaw != null   # 缺陷图标在右上角时，口上的记号别压它
	var left := flaw_rect().end.x+2 if corner and not right_side else 0.0
	var right := flaw_rect().position.x-2 if right_side else size.x
	var edge := floorf(minf(clampf(41*u,30,48),minf(bottom-top,right-left)))
	edge = maxf(1,edge)
	var x := clampf(p.x-edge/2,left,maxf(left,right-edge))
	return Rect2(Vector2(roundf(x),bottom-edge),Vector2.ONE*edge)

func dent_texture(i: int) -> Texture2D:
	return _dents[i] if _detail and i>=0 and i<_dents.size() else null   # 说明卡那一排强化格用；小图自己画

func dent_rect(i: int) -> Rect2:
	if not _detail or i<0 or i>=_dents.size():
		return Rect2()
	if _dent_list:
		return Rect2(0,size.y-44*(_dents.size()-i),size.x-_badge.x-6,41)
	var start := (size.x-_badge.x-(_dent_size+4)*_dents.size())*0.5
	return Rect2(roundf(start+i*(_dent_size+4)),size.y-76,_dent_size,76)

func _count_rect_raw() -> Rect2:
	if _detail or _dents.is_empty():
		return Rect2()
	if _tiny:
		return Rect2(size.x-32,maxf(0,size.y-_badge.y-32),32,29)
	var x := clampf(_anchor.position.x-5,0,maxf(0,_tier_rect_raw().position.x-36))
	return Rect2(roundf(x),minf(size.y-30,_anchor.end.y-2),34,30)

func _tier_rect_raw() -> Rect2:
	if _badge.is_zero_approx():
		return Rect2()
	var end := size
	if not _tiny and not _detail:
		end.x = minf(size.x,_anchor.end.x+_badge.x*0.52)
		end.y = minf(size.y,_anchor.end.y+_badge.y-minf(7,_anchor.size.y*0.06))
	return Rect2((end-_badge).max(Vector2.ZERO).round(),_badge)

func _draw_edges() -> void:
	if not marks_small():
		_draw_mark_icons()
		return
	if _has_flaw:
		var crack := flaw_rect()
		_over.draw_set_transform(crack.position,0,crack.size/24)
		Cut.poly(_over,[-2,0,15,1,11,9,23,7,11,26,13,15,1,16,5,8],Cut.PAPER)
		Cut.poly(_over,[0,2,12,1,8,11,20,9,12,23,15,13,4,14,8,7],Cut.FOE)
		_over.draw_set_transform(Vector2.ZERO)
	if not _dents.is_empty():
		var rect := count_rect()
		var p := rect.position
		Cut.poly(_over,[p.x,p.y+1,p.x+6,p.y,p.x+9,p.y+14,p.x+14,p.y+1,p.x+16,p.y+19,p.x+2,p.y+20],Cut.INK)
		Cut.text(_over,str(_dents.size()),Rect2(p+Vector2(15,-3),rect.size-Vector2(15,0)),24,Cut.INK,true)

func _draw_mark_icons() -> void:
	if _has_flaw and not bool(card.get("hide_flaw",false)):   # 货卡右上角自己有「缺陷」牌，图上不再挂
		var r := flaw_rect()
		if _flaw:
			_over.draw_texture_rect(_flaw,r,false)
	for m: Dictionary in dent_marks():
		var r: Rect2 = m.rect
		if m.i >= 0 and _dents[m.i]:
			_over.draw_texture_rect(_dents[m.i],r,false)
		elif m.i >= 0:
			Cut.slab(_over,r,Cut.INK)   # 清单里没有这枚图标：墨牌写名字头一个字
			Cut.text(_over,_dent_names[m.i].left(1),r,24,Cut.PAPER,true)
		else:
			Cut.slab(_over,r,Cut.INK)
			Cut.text(_over,str(m.get("label","+%d" % int(m.more))),r,MORE_PX,Cut.PAPER,true)

const UI := preload("res://src/view/screens/ui_kit.gd")
const TIER_FACE_W := 41.0   # tier-* 零件里牌面的宽（逻辑单位）

func _draw_tier() -> void:
	var rect := tier_rect()
	if not rect.has_area() or bool(card.get("hide_tier",false)):
		return   # 商店的货卡下面已经写了「1 级」，图上不再挂等级牌
	var tier := clampi(int(card.tier),0,3)
	# 统筹 12-28 界面零件：tier-1..4（满级头上一顶冠），牌面约 41×38，锚点是牌面中心，按等级牌框的宽缩放
	var art: Texture2D = UI.tex("tier-%d" % (tier+1))
	if art != null:
		var k: float = rect.size.x/TIER_FACE_W
		_over.draw_texture_rect(art,Rect2(rect.get_center()-UI.pivot("tier-1")*k,UI.size("tier-1")*k),false)
		return
	# 等级牌：纸色细边的墨色方牌，顶上几道等宽短竖是几级，数字放大到 1280×720 下一眼读得出
	_over.draw_rect(rect.grow(1),Cut.PAPER)
	_over.draw_rect(rect.grow(-1),Cut.INK)
	for i: int in tier+1:
		var p := Vector2(rect.get_center().x+7*(i-tier*0.5),rect.position.y+1)
		_over.draw_rect(Rect2(p.x-1.5,p.y,3,8),Cut.PAPER)
	var text := Rect2(rect.position+Vector2(0,8),rect.size-Vector2(0,9))
	Cut.text(_over,str(tier+1),text,mini(Cut.px(32),int(text.size.y)),Cut.PAPER,true)   # 等级牌写数字

func _draw_marks() -> void:
	if _flaw:
		var flaw := flaw_rect()
		Cut.slab(_over,flaw,Cut.PAPER,1)
		_over.draw_texture_rect(_flaw,Rect2(3,2,40,40),false)
		Cut.text(_over,_flaw_name,Rect2(44,0,flaw.size.x-46,44),Cut.px(25),Cut.FOE,true)
	for i: int in _dents.size():
		var rect := dent_rect(i)
		Cut.slab(_over,rect,Cut.PAPER,2)
		var edge := minf(36 if _dent_list else 42,rect.size.x-4)
		var p := Vector2(3 if _dent_list else rect.get_center().x-edge/2,rect.position.y+2)
		if _dents[i]:
			_over.draw_texture_rect(_dents[i],Rect2(p,Vector2.ONE*edge),false)
		var caption := Rect2(rect.position+Vector2(0,43),Vector2(rect.size.x,32))
		if _dent_list:
			caption = rect.grow_individual(-42,0,-3,0)
		Cut.text(_over,_dent_names[i],caption,Cut.px(),Cut.INK,true)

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

## 占几格：图框左下角一到三个小方格，和架子横杆上的格子一个样式（墨色横杆、绿方块），落在留边里不压图。
static func draw_cells(c: CanvasItem, frame: Rect2, cells: int) -> void:
	var n := clampi(cells, 1, 3)
	var pad := frame.size * FILL_PAD
	var e := clampf(floorf(minf(frame.size.x, frame.size.y) * 0.09), 10.0, 18.0)
	var gap := floorf(e * 0.35)
	var x := frame.position.x + maxf(4.0, pad.x * 0.35)
	var y := frame.end.y - e - maxf(2.0, (pad.y - e) * 0.5)
	var bar := Rect2(x - 2, y + e * 0.3, n * e + (n - 1) * gap + 4, e * 0.55)
	c.draw_rect(bar, Cut.INK)
	for i: int in n:
		var sq := Rect2(x + i * (e + gap), y, e, e * 0.75)
		c.draw_rect(sq, Cut.ME)
		c.draw_rect(sq, Cut.INK, false, 1.5)
