extends Node
## 窗口模式实测（审查外壳 11）：在独立桌面里开真窗口，窗口、最大化、无边框、全屏来回切，每步记下模式、位置、大小。
## py -3 tools/capture/capture.py plan tests/shell/window_check.json --res 1280x720,1920x1080 --out .visual-check/window

var main: Node
var log: Array = []
var fails: Array = []


func run() -> void:
	main = load("res://src/shell/main.tscn").instantiate()
	add_child(main)
	for i: int in 20:
		await get_tree().process_frame
	var start := _rect()
	_note("开机", start)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
	await _frames()
	var maxed := _rect()
	await _apply("master", 40)
	_check("最大化以后调音量，窗口不缩回", DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MAXIMIZED and _rect() == maxed)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	await _frames()
	start = _rect()
	await _apply("window", 1)
	var screen := DisplayServer.window_get_current_screen()
	_check("切无边框：无边框、铺满整屏", DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_BORDERLESS) and DisplayServer.window_get_size() == DisplayServer.screen_get_size(screen))
	await _apply("window", 0)
	_check("无边框切回窗口：有边框、回到原来的位置大小", not DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_BORDERLESS) and _rect() == start)
	await _apply("window", 2)
	_check("切全屏", DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN])
	await _apply("window", 0)
	_check("全屏切回窗口：回到原来的位置大小", DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED and _rect() == start)
	await _apply("window", 1)
	await _apply("window", 2)
	await _apply("window", 0)
	_check("无边框→全屏→窗口：回到原来的位置大小", _rect() == start and not DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_BORDERLESS))
	await _apply("vsync", false)
	_check("改垂直同步不动窗口", _rect() == start)
	var out: String = OS.get_cmdline_user_args()[1]
	var f := FileAccess.open(out.path_join("window.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"log": log, "fails": fails}, " "))
	f.close()
	print("WINDOW_CHECK fails=%d %s" % [fails.size(), fails])


func _rect() -> Rect2i:
	return Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size())


func _frames() -> void:
	for i: int in 8:
		await get_tree().process_frame


func _apply(key: String, value: Variant) -> void:
	main.on_action({"do": "setting", "key": key, "value": value})
	await _frames()
	_note("%s=%s" % [key, value], _rect())


func _note(what: String, r: Rect2i) -> void:
	log.append({"step": what, "mode": DisplayServer.window_get_mode(), "pos": [r.position.x, r.position.y],
		"size": [r.size.x, r.size.y], "borderless": DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_BORDERLESS)})


func _check(what: String, cond: bool) -> void:
	log.append({"check": what, "ok": cond})
	if not cond:
		fails.append(what)
