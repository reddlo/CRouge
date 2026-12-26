extends Control
## 渲染器对比用的场景：同一帧画面（战斗、路口、整理架子），可选加一层 FXAA 后处理（兼容渲染器没有 2D MSAA 时的替代）。
##   {"call": "screen", "args": ["map"]}     画面数据取 tests/fixtures/views/<名>.json
##   {"call": "battle", "args": ["day8-1", 9.0]}  停在第几秒
##   {"call": "fxaa", "args": [true]}
##   {"call": "size", "args": [3840, 2160]}  在离屏视口里按这个分辨率画（窗口被桌面限住时也能出 4K）
##   {"call": "save", "args": ["名字"]}        存离屏视口的图到截图输出目录

const View := preload("res://src/view/battle/battle_view.gd")
const FXAA := preload("res://tests/shell/fxaa.gdshader")

var page: Control
var post: ColorRect
var sv: SubViewport


func _ready() -> void:
	sv = SubViewport.new()
	sv.size = Vector2i(1920, 1080)
	sv.size_2d_override = Vector2i(1920, 1080)
	sv.size_2d_override_stretch = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.msaa_2d = get_viewport().msaa_2d
	sv.transparent_bg = false
	add_child(sv)


func size(w: int, h: int) -> void:
	sv.size = Vector2i(w, h)
	var tall := float(h) / float(w) > 1080.0 / 1920.0
	sv.size_2d_override = Vector2i(1920, roundi(1920.0 * h / w)) if tall else Vector2i(roundi(1080.0 * w / h), 1080)


func save(name: String) -> void:
	await RenderingServer.frame_post_draw
	var out: String = OS.get_cmdline_user_args()[1]
	sv.get_texture().get_image().save_png(out.path_join("%s-%dx%d.png" % [name, sv.size.x, sv.size.y]))


func _clear() -> void:
	if page != null:
		page.queue_free()
		page = null


func screen(name: String) -> void:
	_clear()
	page = load("res://src/view/screens/%s.tscn" % name).instantiate()
	sv.add_child(page)
	page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var v: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/views/%s.json" % name))
	v["settings"] = {"motion": 0}
	page.call("show_view", v)
	_front()


func battle(name: String, at: float) -> void:
	_clear()
	var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/battles/%s.json" % name))
	page = View.new()
	sv.add_child(page)
	page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	page.call("setup", rec.me, rec.foe, rec.log, RunData.items(), {"line": int(rec.line), "nails": int(rec.nails), "autoplay": false})
	page.call("seek_seconds", at)
	_front()


func fxaa(on: bool) -> void:
	if post == null:
		post = ColorRect.new()
		post.material = ShaderMaterial.new()
		(post.material as ShaderMaterial).shader = FXAA
		post.mouse_filter = MOUSE_FILTER_IGNORE
		sv.add_child(post)
		post.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	post.visible = on
	_front()


func _front() -> void:
	if post != null:
		sv.move_child(post, -1)
