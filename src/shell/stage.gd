extends Control
## 画面切换：按 view.phase 找界面。普通画面是 src/view/screens/<phase>.tscn（只认 show_view 和 acted），
## 压一晚用 BattleView、战后用 AfterView；哪张画面还没到就用占位面板顶上。
## 战斗日志在后台线程算，算好之前画面上只写「在算」，不卡。

signal acted(action: Dictionary)
signal battle_shown(view_node: Control, opts: Dictionary, log: Array, day: int, kind: String)

const SCREENS := "res://src/view/screens/%s.tscn"
const BATTLE := "res://src/view/battle/battle_view.gd"
const Placeholder := preload("res://src/shell/placeholder.gd")
const Worker := preload("res://src/shell/worker.gd")
## 盖在一局画面上的外壳页：暂停单透明，底下那张留着；设置、见过的整页盖住，但底下那张也留着，
## 回去时原样露出来（审查外壳 9）。
const OVERLAYS := ["pause", "settings", "seen"]
const SEE_THROUGH := ["pause"]

var current: Control
var phase: String = ""
var view: Dictionary = {}
var catalog: Dictionary = {}
var _pages: Dictionary = {}
var _base: Control
var _worker: Worker
var _battle: Dictionary = {}  # {"key", "me", "foe", "opts", "run"}
var _wait: Label
var _base_was_playing: bool = false
var _back_from_overlay: bool = false
var _shown_key: Dictionary = {}  # 每张页现在装的是哪一场：{"battle": key, "result": key}


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_worker = Worker.new()
	_worker.done.connect(_on_done)
	add_child(_worker)
	_wait = Label.new()
	_wait.text = "Working..."
	_wait.add_theme_font_size_override("font_size", 40)
	_wait.position = Vector2(60, 40)
	_wait.hide()
	add_child(_wait)


func show_view(data: Dictionary) -> void:
	var _c := FrameCost.begin()
	_show_view_raw(data)
	FrameCost.add("换页", _c)
	

func _show_view_raw(data: Dictionary) -> void:
	view = data
	var was := phase
	phase = str(data.get("phase", ""))
	var page := _page("battle" if phase == "result" else phase)  # 战后分析页撤掉：结果那一步还用战斗画面
	var overlay := phase in OVERLAYS
	if not overlay:
		_back_from_overlay = was in OVERLAYS
	elif current != null and not str(current.get_meta("phase", "")) in OVERLAYS:
		_base = current
		_hold_base()
	for p: Control in _pages.values():
		p.visible = p == page or (phase in SEE_THROUGH and p == _base)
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
	if not overlay:
		_back_from_overlay = false
		_base = null


## 一局画面被外壳页盖住：战斗先停下，记住停之前在不在放。
func _hold_base() -> void:
	if _base != null and _base.has_method("set_overlay_open"):
		_base.call("set_overlay_open", true)  # 打完还没翻页时，两秒倒计时冻住
	if _base != null and _base.has_method("seek_seconds") and bool(_base.get("ready_to_play")):
		_base_was_playing = bool(_base.get("playing"))
		_base.call("pause")


## 这张画面上面没有外壳页盖着了（或者外壳没收那一下暂停）：让它重新接鼠标和按键。
func release_overlay() -> void:
	if current != null and not phase in OVERLAYS and current.has_method("set_overlay_open"):
		current.call("set_overlay_open", false)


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


## 开机后在标题上把各页先备好（每帧备一页，先在后台线程读好场景和脚本，主线程只实例化），
## 第一次进哪一页都不用当场建。顺序按一局里先碰到的先备。
const WARM := ["map", "shop", "event", "pick", "rack", "battle", "night", "plank", "wild", "end", "handle", "seen", "settings", "pause"]
var warmed: Dictionary = {}   # 页名 -> 实例化用了几毫秒（长跑脚本看）

func warm() -> void:
	for name: String in WARM:
		var path: String = BATTLE if name == "battle" else SCREENS % name
		if ResourceLoader.exists(path):
			ResourceLoader.load_threaded_request(path, "", true)
	for name: String in WARM:
		if _pages.has(name):
			continue
		var path: String = BATTLE if name == "battle" else SCREENS % name
		while ResourceLoader.exists(path) and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
		if ResourceLoader.exists(path):
			ResourceLoader.load_threaded_get(path)   # 留在资源缓存里，下面 load() 直接拿
		if _pages.has(name):
			continue
		var t0 := Time.get_ticks_msec()
		var node := _page(name)
		if node != current:
			node.visible = false
		warmed[name] = Time.get_ticks_msec() - t0
		await get_tree().process_frame
	# 战斗里四种块的图和轮廓也一帧备一张：第一次落某种块那一帧不当场读（day9 验收 battle/d4 一帧 125 毫秒）
	var t1 := Time.get_ticks_msec()
	for i: int in BlockPrint.KEYS.size():
		BlockPrint.warm(i)
		await get_tree().process_frame
	warmed["blocks"] = Time.get_ticks_msec() - t1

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
	var _c := FrameCost.begin()
	var _r = __make_raw(name)
	FrameCost.add("建页", _c)
	return _r

func __make_raw(name: String) -> Control:
	match name:
		"battle":
			if _usable(BATTLE):
				var b: Control = load(BATTLE).new()
				b.continue_requested.connect(func() -> void: acted.emit({"do": "next"}))
				b.pause_requested.connect(func() -> void: acted.emit({"do": "pause"}))
				b.guide_skipped.connect(func() -> void: acted.emit({"do": "skip_guide"}))
				return b
		_:
			var path := SCREENS % name
			if ResourceLoader.exists(path):
				var node: Control = load(path).instantiate()
				if node.has_signal("acted"):
					node.connect("acted", acted.emit)
					if node.has_signal("battle_shown"):   # 开场小课里嵌着的那块战斗画面：声音照样跟
						node.connect("battle_shown", battle_shown.emit)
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
	if int(_primed.get("key", -1)) == key and _primed.has("run"):
		_battle["run"] = _primed.run   # 后台已经算好了
		return
	var full: Dictionary = opts.duplicate(true)
	full["log"] = true
	# 当场算（第三轮 2）：带日志打一场只要 3 到 5 毫秒。原来丢给后台线程，算好之前战斗页上留的是上一场的收场
	# （第一场是一张空白页），远程的手冻住时那一帧就一直挂着。同步算完再装，第一帧就是这一场的开场。
	_battle["run"] = RunBattle.run(me, foe, full)


func _show_battle(data: Dictionary) -> void:
	var body: Dictionary = data.get("body", {})
	if current is Placeholder:
		current.call("show_view", data)
		return
	_need_log(body.get("me", {}), body.get("foe", {}), body.get("opts", {}))
	# 审查四 16：旧版本存下的战斗，用现在的规则重打胜负可能相反。这种局不重放，按存档里记的胜负直接到结果。
	if _stale(data):
		acted.emit({"do": "next"})
		return
	if _resume("battle"):
		return
	if _battle.has("run"):
		_setup_battle()


## 存档里记的胜负和现在重打的不一样（旧规则打的那一场）。
func _stale(data: Dictionary) -> bool:
	var saved := int(data.get("shell", {}).get("winner", -9))
	if saved == -9 or not _battle.has("run") or _battle.run.has("error"):
		return false
	return int(_battle.run.get("winner", saved)) != saved


## 结果那一步（主人 12-26：战后分析页撤掉、「改一处再压一次」拿掉）：停在这一场战斗的收场，
## 胜负、拿到什么由战斗画面自己写（有 show_outcome 就把结果交给它），点「继续」往下走。
## 接着打的存档停在这一步时，当场把这一场装好再跳到收场。
func _show_after(data: Dictionary) -> void:
	if current is Placeholder:
		current.call("show_view", data)
		return
	var src: Dictionary = data.get("shell", {}).get("battle", {})
	if not src.is_empty():
		_need_log(src.get("me", {}), src.get("foe", {}), src.get("opts", {}))
	if not _battle.has("run"):
		return
	var stale := _stale(data)
	if int(_shown_key.get("battle", -1)) != int(_battle.key) or stale:
		_setup_battle()
	if stale and current.get("replay") != null:
		current.get("replay").get("options")["stale"] = true   # 板上是重打的样子，收场只看结果那张
	# 结果亮着时开过暂停单再回来：战斗画面还当自己被盖着，「继续」和按键全不理（深查 2）
	release_overlay()
	if current.has_method("seek_seconds") and bool(current.get("ready_to_play")):
		current.call("pause")
		current.call("seek_seconds", float(current.get("replay").get("score").get("duration")))
	if current.has_method("show_outcome"):
		current.call("show_outcome", data.get("body", {}))


## 从暂停、设置、见过的退回来，而且这张页装的正是这一场：不重装，停在原来那一刻、原来的倍速，
## 只把刚改的设置（图案、字号）并进去重画；原来在放就接着放，放完了就停在完的那一刻。
func _resume(which: String) -> bool:
	if not _back_from_overlay or _battle.is_empty() or int(_shown_key.get(which, -1)) != int(_battle.key):
		return false
	if current.has_method("set_overlay_open"):
		current.call("set_overlay_open", false)
	if which == "battle" and current.has_method("seek_seconds"):
		var replay: Object = current.get("replay")
		if replay != null and replay.get("options") is Dictionary:
			(replay.get("options") as Dictionary).merge(view.get("settings", {}), true)
		if current.has_method("set_auto_fast"):
			current.call("set_auto_fast", bool(view.get("settings", {}).get("auto_fast", true)))
		current.call("seek_seconds", float(current.get("clock")))
		var duration := float(replay.get("score").get("duration")) if replay != null else 0.0
		if _base_was_playing and float(current.get("clock")) < duration:
			current.call("play")
	else:
		current.queue_redraw()
	return true


func _on_done(tag: String, result: Variant) -> void:
	if tag != "battle" or not result is Dictionary or _battle.is_empty() or int(result.key) != int(_battle.key):
		return
	_battle["run"] = result.run
	if phase == "battle":
		_setup_battle()
	elif phase == "result":
		_show_after(view)


## 给战斗、战后两页的选项：骨架给的双方实战卡片原名转过去（me_cards 另给一份 shelf_cards），
## 双边要数几声（calls_need）取这一场的结果。
func _replay_opts() -> Dictionary:
	return replay_opts_for(_battle.opts, view, phase, _battle.get("run", {}))

static func replay_opts_for(battle_opts: Dictionary, data: Dictionary, which: String, run: Dictionary) -> Dictionary:
	var o: Dictionary = battle_opts.duplicate(true)
	o["source"] = "%s-%s" % [data.get("top", {}).get("day", 0), which]
	o.merge(data.get("settings", {}), true)
	var body: Dictionary = data.get("body", {})
	for k: String in ["me_cards", "foe_cards"]:
		if body.get(k) is Array:
			o[k] = body[k]
	if o.has("me_cards"):
		o["shelf_cards"] = o["me_cards"]
	o["calls_need"] = run.get("calls_need", [])
	return o


## 后台线程里先把下一场战斗算好、谱排好（外壳算动作时顺手做，main._act_and_view）：
## 进战斗那一帧只要把排好的谱装上，不再当场把整场日志过一遍。data 是带着 settings 的战斗页画面。
static func prepare(data: Dictionary, catalog: Variant) -> Dictionary:
	var body: Dictionary = data.get("body", {})
	var me: Dictionary = body.get("me", {})
	var foe: Dictionary = body.get("foe", {})
	var opts: Dictionary = body.get("opts", {})
	var full: Dictionary = opts.duplicate(true)
	full["log"] = true
	var out := {"key": hash([me, foe, opts]), "run": RunBattle.run(me, foe, full)}
	if out.run.has("error") or not out.run.get("log") is Array:
		return out
	var o := replay_opts_for(opts, data, "battle", out.run)
	var replay: RefCounted = load("res://src/view/battle/battle_replay.gd").new()
	if replay.call("setup", me, foe, out.run.log, catalog, o.duplicate()):
		out["replay"] = replay
		out["opts"] = o
	return out

var _primed: Dictionary = {}

## 外壳把后台算好的那一场交过来；下一次装的正是这一场就直接用。
func prime(prep: Dictionary) -> void:
	_primed = prep


func _setup_battle() -> void:
	var _c := FrameCost.begin()
	__setup_battle_raw()
	FrameCost.add("装战斗", _c)
	

func __setup_battle_raw() -> void:
	var log: Array = _battle.run.get("log", [])
	var o := _replay_opts()
	if int(_primed.get("key", -1)) == int(_battle.key) and _primed.has("replay") and str(o) == str(_primed.get("opts")):
		o["_replay"] = _primed.replay   # 谱在后台排好了：战斗页直接装上
	_primed = {}
	if current.call("setup", _battle.me, _battle.foe, log, catalog, o):
		_shown_key["battle"] = int(_battle.key)
		if current.has_method("set_coach"):
			# 第一场战斗里停一下说的几句（引导给了才有；结果那一步、没有引导时是空的，清掉）
			var hint: Variant = view.get("guide", {})
			current.call("set_coach", hint if phase == "battle" and hint is Dictionary and hint.has("coach") else {})
		battle_shown.emit(current, _battle.opts, log, int(view.get("top", {}).get("day", 1)), str(view.get("body", {}).get("kind", "night")))
	else:
		_fallback("This fight can't be shown (%s). You can just continue." % _battle.run.get("error", "the fight log is incomplete"))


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
