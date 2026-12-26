extends RefCounted
## 把设置落到引擎上：窗口、垂直同步、音量、字号、动效（07-ui 第 12 节）。
## 只认 store.gd 的 DEFAULTS 里那几个键；--windowed 之类的命令行开关优先于设置（截图和自动玩要用）。

const Cut := preload("res://src/view/common/cut_theme.gd")
const BUSES := {"master": "Master", "music": "Music", "sfx": "SFX", "ambient": "Ambient"}


static func apply(prefs: Dictionary, lock_window: bool) -> void:
	Cut.text_scale = 1.25 if bool(prefs.get("large", false)) else 1.0
	Cut.motion = clampi(int(prefs.get("motion", 2)), 0, 2)
	_volumes(prefs)
	if lock_window or DisplayServer.get_name() == "headless":
		return
	var vsync := DisplayServer.VSYNC_ENABLED if bool(prefs.get("vsync", true)) else DisplayServer.VSYNC_DISABLED
	DisplayServer.window_set_vsync_mode(vsync)
	_window(int(prefs.get("window", 0)))


## 给界面的那一份：界面只读 large、motion、patterns、dialogue 和四条音量。
static func for_view(prefs: Dictionary) -> Dictionary:
	return {"large": bool(prefs.get("large", false)), "motion": int(prefs.get("motion", 2)),
		"patterns": bool(prefs.get("patterns", false)), "dialogue": int(prefs.get("dialogue", 1))}


static func _volumes(prefs: Dictionary) -> void:
	for k: String in BUSES:
		var bus := AudioServer.get_bus_index(BUSES[k])
		if bus < 0:
			continue
		var v := clampi(int(prefs.get(k, 80)), 0, 100)
		AudioServer.set_bus_mute(bus, v == 0)
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(v, 1) / 100.0))


static func _window(mode: int) -> void:
	match mode:
		1:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			var screen := DisplayServer.window_get_current_screen()
			DisplayServer.window_set_position(DisplayServer.screen_get_position(screen))
			DisplayServer.window_set_size(DisplayServer.screen_get_size(screen))
		2:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_:
			if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
