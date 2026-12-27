extends Control
## 肚里的水样片（20 号文档第四节）：闷壶甲、柴火垛乙、秤砣丙加一只计分水桶，十秒。
## 图从 art/samples/flat 的 svg 现画：去掉「水」层就是底图，「水」层的矩形拉满、只留它就是肚子遮罩。
## 由 capture.gd 的 belly 组调用，逐帧存图，另做两项像素检查（平均水位、减少动态两帧相同）。

const Cut := preload("res://src/view/common/cut_theme.gd")
const Motion := preload("res://src/view/common/water_motion.gd")
const Belly := preload("res://src/view/common/belly.gdshader")
const ItemView := preload("res://src/view/common/item_view.gd")
const Dippers := preload("res://src/view/battle/battle_dippers.gd")
const DIR := "res://tests/view/battle/water_samples/"
const LENGTH := 10.0
const FPS := 15

const STEPS := [
	[0.0, "涨水：水位上来，回弹不超过一格刻度的十分之一"],
	[2.0, "闷壶被快进：晃一下，再慢慢停"],
	[3.0, "柴火垛触发：水在 0.25 秒里落下去"],
	[4.0, "柴火垛被减速：晃得慢一半"],
	[6.0, "闷壶被封住：水面静止"],
	[7.5, "跷跷板歪了一下：全都晃一下"],
	[8.5, "秤砣快满：水线加粗、起伏变密"],
]

var items: Array = []        # [{name, rect, mat, bounds, track}]
var minis: Array = []
var bucket := Motion.track("bucket0")
var now := 0.0
var caption := ""

func build(view_size: Vector2) -> void:
	size = view_size
	var scale := view_size.y / 720.0
	var specs := [["menhu-a", "闷壶 · 甲"], ["chaihuoduo-b", "柴火垛 · 乙"], ["chengtuo-c", "秤砣 · 丙"]]
	for i: int in specs.size():
		var art := _load(str(specs[i][0]))
		var tex := TextureRect.new()
		tex.texture = art.base
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_SCALE
		tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var mat := ShaderMaterial.new()
		mat.shader = Belly
		mat.set_shader_parameter("belly", art.mask)
		mat.set_shader_parameter("bounds", art.bounds)
		mat.set_shader_parameter("span", art.span)
		tex.material = mat
		var box := Rect2(Vector2(30 + i * 300, 100) * scale, Vector2(300, 300) * scale)
		tex.position = box.position
		tex.size = box.size
		add_child(tex)
		items.append({"name": specs[i][1], "rect": box, "mat": mat, "bounds": art.bounds, "track": Motion.track(str(specs[i][0]))})
		# 同一件画小（不到 64 像素高）：只留水位和一条水线
		var mini := TextureRect.new()
		mini.texture = art.base
		mini.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mini.stretch_mode = TextureRect.STRETCH_SCALE
		mini.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var small_mat: ShaderMaterial = mat.duplicate()
		mini.material = small_mat
		mini.position = Vector2(120 + i * 300, 520) * scale
		mini.size = Vector2(80, 80) * scale
		add_child(mini)
		minis.append({"mat": small_mat, "size": mini.size})
	# 闷壶：涨水、2 秒被快进、6 到 7.5 秒被封住
	var a: Motion.Track = items[0].track
	a.fills.append_array([[0.6, 0.01], [1.3, 0.01], [2.0, 0.01]])
	a.kicks.append_array([[0.6, 0.01, 0.0], [2.0, 0.035, 0.03], [6.3, 0.03, 0.02], [7.5, 0.015, 0.05]])
	a.stop.append([6.0, 7.5])
	# 柴火垛：3 秒触发倒空，4 到 6 秒被减速
	var b: Motion.Track = items[1].track
	b.fills.append_array([[1.0, 0.01]])
	b.kicks.append_array([[3.0, 0.03, 0.0], [4.2, 0.035, 0.03], [7.5, 0.015, -0.05]])
	b.drains.append([3.0, 0.7])
	b.slow.append([4.0, 6.0])
	# 秤砣：慢慢涨到九成五
	var c: Motion.Track = items[2].track
	c.kicks.append_array([[1.0, 0.02, 0.0], [7.5, 0.015, 0.05]])
	c.fills.append_array([[1.0, 0.01]])
	bucket.kicks.append_array([[2.5, 0.025, 0.0], [5.5, 0.025, 0.0], [7.5, 0.02, 0.06]])
	bucket.fills.append_array([[2.5, 1.0], [5.5, 1.0]])

func level_of(i: int, t: float) -> float:
	match i:
		0:
			if t < 2.0:
				return lerpf(0.15, 0.55, t / 2.0)
			return minf(0.82, 0.75 + (t - 2.0) * 0.008)
		1:
			if t < 3.0:
				return lerpf(0.2, 0.7, t / 3.0)
			return minf(0.45, (t - 3.0) * 0.06)
		_:
			return lerpf(0.3, 0.95, smoothstep(0.0, 9.0, t))

func bucket_level(t: float) -> float:
	return lerpf(1.2, 2.75, t / LENGTH)

func show_at(t: float) -> void:
	now = t
	caption = ""
	for s: Array in STEPS:
		if t >= float(s[0]):
			caption = str(s[1])
	for i: int in items.size():
		var it: Dictionary = items[i]
		var m := Motion.sample(it.track, t, level_of(i, t))
		ItemView.apply_motion(it.mat, it.rect.size, it.bounds, m, it.track.seed)
		ItemView.apply_motion(minis[i].mat, minis[i].size, it.bounds, m, it.track.seed)
	queue_redraw()

func _draw() -> void:
	var scale := size.y / 720.0
	draw_rect(Rect2(Vector2.ZERO, size), Cut.PAPER.lerp(Cut.INK, 0.107))
	Cut.text(self, caption, Rect2(Vector2(20, 18) * scale, Vector2(1240, 70) * scale), Cut.px(40), Cut.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
	Cut.text(self, "%.1f 秒" % now, Rect2(Vector2(1120, 18) * scale, Vector2(140, 70) * scale), Cut.px(30), Cut.INK, false)
	for i: int in items.size():
		var it: Dictionary = items[i]
		var r: Rect2 = it.rect
		Cut.text(self, "%s　水位 %d%%" % [it.name, roundi(level_of(i, now) * 100)], Rect2(r.position + Vector2(0, r.size.y + 6 * scale), Vector2(r.size.x, 40 * scale)), Cut.px(26), Cut.INK, false)
	# 计分水桶：同一套，只有正在装的那一截晃
	var amount := bucket_level(now)
	var m := Motion.sample(bucket, now, amount / 3.0, 0.1 / 3.0)
	Dippers._well(self, 0, Vector2(1080, 260) * scale, 0.0, amount, 3, -1, m)
	draw_set_transform(Vector2.ZERO)
	Cut.text(self, "画小了（不到 64 像素高）：只留水位和一条水线", Rect2(Vector2(30, 610) * scale, Vector2(900, 40) * scale), Cut.px(24), Cut.INK, false, HORIZONTAL_ALIGNMENT_LEFT)
	Cut.text(self, "计分水桶　%.2f 桶（锁住 %d）" % [amount, floori(amount)], Rect2(Vector2(930, 470) * scale, Vector2(330, 40) * scale), Cut.px(26), Cut.INK, false)

## svg → 底图（去掉水层）和肚子遮罩（只留水层，矩形拉满）。
static func _load(name: String) -> Dictionary:
	var svg := FileAccess.get_file_as_string(DIR + name + ".svg")
	var water := RegEx.create_from_string("(?s)<g id=\"water\"[^>]*>.*?</g>")
	var base_svg := water.sub(svg, "")
	# 肚子遮罩：只留「肚子」层（填白）；墨线压在上面的地方 shader 只换纸色，不盖墨
	var belly := RegEx.create_from_string("(?s)<g id=\"belly\"[^>]*>.*?</g>").search(svg)
	var head_end := svg.find(">", svg.find("<svg")) + 1
	var mask_svg := svg.substr(0, head_end) + belly.get_string() + "</svg>"
	var base := Image.new()
	base.load_svg_from_string(base_svg, 1.0)
	var mask := Image.new()
	mask.load_svg_from_string(mask_svg, 1.0)
	var used := mask.get_used_rect()
	var h := float(mask.get_height())
	var w := float(mask.get_width())
	base.generate_mipmaps()
	mask.generate_mipmaps()
	return {"base": ImageTexture.create_from_image(base), "mask": ImageTexture.create_from_image(mask),
		"bounds": Vector2(used.position.y / h, used.end.y / h), "span": Vector2(used.position.x / w, used.end.x / w)}
