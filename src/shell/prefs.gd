extends RefCounted
## 把设置落到引擎上：窗口、垂直同步、字号、动效（07-ui 第 12 节）。音量归 sound.gd。
## 只认 store.gd 的 DEFAULTS 里那几个键；--windowed 之类的命令行开关优先于设置（截图和自动玩要用）。

const Cut := preload("res://src/view/common/cut_theme.gd")


static var _last_mode: int = -1
static var _windowed_rect: Rect2i = Rect2i()


## 开机时整套落一遍；改设置时只落改的那一项（审查外壳 11：调音量不许动窗口）。
static func apply(prefs: Dictionary, lock_window: bool, only: String = "") -> void:
	Cut.text_scale = 1.25 if bool(prefs.get("large", false)) else 1.0
	Cut.motion = clampi(int(prefs.get("motion", 2)), 0, 2)
	if lock_window or DisplayServer.get_name() == "headless":
		return
	if only == "" or only == "vsync":
		var vsync := DisplayServer.VSYNC_ENABLED if bool(prefs.get("vsync", true)) else DisplayServer.VSYNC_DISABLED
		DisplayServer.window_set_vsync_mode(vsync)
	if only == "" or only == "window":
		_window(int(prefs.get("window", 0)))


## 给界面的那一份：界面只读 large、motion、patterns、dialogue 和四条音量。
static func for_view(prefs: Dictionary) -> Dictionary:
	return {"large": bool(prefs.get("large", false)), "motion": int(prefs.get("motion", 2)),
		"patterns": bool(prefs.get("patterns", false)), "dialogue": int(prefs.get("dialogue", 1)),
		"auto_fast": bool(prefs.get("auto_fast", true)), "speed": battle_speed(prefs)}


## 战斗页一开场的倍速：上次选的那一档；没选过（第一局第一场）是 1 倍。
static func battle_speed(prefs: Dictionary) -> float:
	var v := float(prefs.get("battle_speed", 1.0))
	return v if v in [0.5, 1.0, 2.0, 4.0] else 1.0




## 自己记上一次的模式，不靠 window_get_mode（无边框铺满时引擎会报成全屏）。
## 进无边框、全屏前记下窗口的位置大小，回「窗口」时还原；没记过就 1280×720 居中。玩家自己最大化的窗口不动。
static func _window(mode: int) -> void:
	if mode == _last_mode:
		return
	if _last_mode <= 0 and mode > 0:
		_windowed_rect = Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size())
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
			if _last_mode > 0:
				DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
				var r := _windowed_rect
				if r.size.x < 200:
					var screen := DisplayServer.window_get_current_screen()
					var ss := DisplayServer.screen_get_size(screen)
					r = Rect2i(DisplayServer.screen_get_position(screen) + (ss - Vector2i(1280, 720)) / 2, Vector2i(1280, 720))
				DisplayServer.window_set_size(r.size)
				DisplayServer.window_set_position(r.position)
	_last_mode = mode
