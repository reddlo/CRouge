extends Control
## 画面切换：按 view.phase 找界面。普通画面是 src/view/screens/<phase>.tscn（只认 show_view 和 acted），
## 压一晚用 BattleView、战后用 AfterView；哪张画面还没到就用占位面板顶上。
## 战斗日志在后台线程算，算好之前画面上只写「在算」，不卡。

signal acted(action: Dictionary)
signal battle_shown(view_node: Control, opts: Dictionary, log: Array, day: int, kind: String)

const SCREENS := "res://src/view/screens/%s.tscn"
const BATTLE := "res://src/view/battle/battle_view.gd"
const AFTER := "res://src/view/battle/after_view.gd"
const Placeholder := preload("res://src/shell/placeholder.gd")
const Worker := preload("res://src/shell/worker.gd")
const OVERLAYS := ["pause"]

var current: Control
var phase: String = ""
var view: Dictionary = {}
var catalog: Dictionary = {}
var _pages: Dictionary = {}
var _base: Control
var _worker: Worker
var _battle: Dictionary = {}  # {"key", "me", "foe", "opts", "run"}
var _wait: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_worker = Worker.new()
	_worker.done.connect(_on_done)
	add_child(_worker)
	_wait = Label.new()
	_wait.text = "在算……"
	_wait.add_theme_font_size_override("font_size", 40)
	_wait.position = Vector2(60, 40)
	_wait.hide()
	add_child(_wait)


func show_view(data: Dictionary) -> void:
	view = data
	phase = str(data.get("phase", ""))
	var page := _page(phase)
	var overlay := phase in OVERLAYS
	if not overlay:
		_base = null
	elif current != null and not str(current.get_meta("phase", "")) in OVERLAYS:
		_base = current  # 暂停单盖在原画面上，底下那张留着
	for p: Control in _pages.values():
		p.visible = p == page or (overlay and p == _base)
	current = page
	move_child(page, -1)
	move_child(_wait, -1)
	match phase:
		"battle":
			_show_battle(data)
		"result":
			_show_after(data)
		_:
			page.call("show_view", data)


func show_error(why: String) -> void:
	if current != null and current.has_method("show_error"):
		current.call("show_error", why)


func busy() -> bool:
	return _worker.busy()


## 当前画面节点，自动玩和截图用。
func page() -> Control:
	return current


func battle_ready() -> bool:
	return not _battle.is_empty() and _battle.has("run") and not _worker.busy("battle")


func _process(_delta: float) -> void:
	_wait.visible = _worker.busy() and _worker.waited_ms() > 150


func _page(name: String) -> Control:
	var key := name
	if not _pages.has(key):
		var node := _make(name)
		node.set_meta("phase", name)
		node.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		add_child(node)
		_pages[key] = node
	return _pages[key]


func _make(name: String) -> Control:
	match name:
		"battle":
			if _usable(BATTLE):
				var b: Control = load(BATTLE).new()
				b.continue_requested.connect(func() -> void: acted.emit({"do": "next"}))
				b.pause_requested.connect(func() -> void: acted.emit({"do": "pause"}))
				return b
		"result":
			if _usable(AFTER):
				var a: Control = load(AFTER).new()
				a.retry_requested.connect(func() -> void: acted.emit({"do": "retry"}))
				a.leave_requested.connect(func() -> void: acted.emit({"do": "next"}))
				return a
		_:
			var path := SCREENS % name
			if ResourceLoader.exists(path):
				var node: Control = load(path).instantiate()
				if node.has_signal("acted"):
					node.connect("acted", acted.emit)
					return node
				push_warning("外壳：%s 的脚本编译不过，先用占位面板" % path)
				node.free()
	var ph := Placeholder.new()
	ph.acted.connect(acted.emit)
	return ph


## 别的线的脚本编译不过时 load 仍会回一个脚本，但实例化不了；这时用占位顶上，整局照常走。
func _usable(path: String) -> bool:
	if not ResourceLoader.exists(path):
		return false
	var script: Script = load(path)
	if script == null or not script.can_instantiate():
		push_warning("外壳：%s 编译不过，先用占位面板" % path)
		return false
	return true


func _key(me: Dictionary, foe: Dictionary, opts: Dictionary) -> int:
	return hash([me, foe, opts])


func _need_log(me: Dictionary, foe: Dictionary, opts: Dictionary) -> void:
	var key := _key(me, foe, opts)
	if not _battle.is_empty() and int(_battle.key) == key:
		if _battle.has("run"):
			return
		if _worker.busy("battle"):
			return
	_battle = {"key": key, "me": me, "foe": foe, "opts": opts}
	var full: Dictionary = opts.duplicate(true)
	full["log"] = true
	_worker.start("battle", func() -> Dictionary: return {"key": key, "run": RunBattle.run(me, foe, full)})


func _show_battle(data: Dictionary) -> void:
	var body: Dictionary = data.get("body", {})
	if current is Placeholder:
		current.call("show_view", data)
		return
	_need_log(body.get("me", {}), body.get("foe", {}), body.get("opts", {}))
	if _battle.has("run"):
		_setup_battle()


func _show_after(data: Dictionary) -> void:
	if current is Placeholder:
		current.call("show_view", data)
		return
	var src: Dictionary = data.get("shell", {}).get("battle", {})
	if _battle.is_empty() and not src.is_empty():
		_need_log(src.get("me", {}), src.get("foe", {}), src.get("opts", {}))
	if _battle.has("run"):
		_setup_after()


func _on_done(tag: String, result: Variant) -> void:
	if tag != "battle" or not result is Dictionary or _battle.is_empty() or int(result.key) != int(_battle.key):
		return
	_battle["run"] = result.run
	if phase == "battle":
		_setup_battle()
	elif phase == "result":
		_setup_after()


func _replay_opts() -> Dictionary:
	var o: Dictionary = _battle.opts.duplicate(true)
	o["source"] = "%s-%s" % [view.get("top", {}).get("day", 0), phase]
	o.merge(view.get("settings", {}), true)
	return o


func _setup_battle() -> void:
	var log: Array = _battle.run.get("log", [])
	if current.call("setup", _battle.me, _battle.foe, log, catalog, _replay_opts()):
		battle_shown.emit(current, _battle.opts, log, int(view.get("top", {}).get("day", 1)), str(view.get("body", {}).get("kind", "night")))
	else:
		_fallback("战斗画面放不了这一场：%s" % _battle.run.get("error", "日志对不上"))


func _setup_after() -> void:
	var log: Array = _battle.run.get("log", [])
	var result: Dictionary = view.get("body", {}).duplicate(true)
	result.merge(_battle.run, false)
	result.erase("log")
	if not current.call("setup", _battle.me, _battle.foe, log, catalog, result, _replay_opts()):
		_fallback("战后画面放不了这一场：%s" % _battle.run.get("error", "日志对不上"))


## 正式画面放不了这一场时（比如对面有规则层还不认的物品），换成占位面板，这一局照样能往下走。
## 原因写进日志（警告，不弹出错面板），并在占位面板上直说。
func _fallback(why: String) -> void:
	push_warning("外壳：" + why)
	var page := _page("fallback")
	for p: Control in _pages.values():
		p.visible = p == page
	current = page
	move_child(page, -1)
	page.call("show_view", view)
	page.call("show_error", why)
