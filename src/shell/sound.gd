extends Node
## 声音胶水（接法见 docs/design/09-audio.md「接入」）：常驻一份 HeavyAudio。
## - 换画面换音乐；压一晚由 begin_battle 自己选曲。
## - 战斗日志只接 BattleView.event_hit 一个信号（战斗界面线定的）：落块在碰板帧、水斗的事在水斗动作帧发，
##   按画面演到的顺序原样转给 HeavyAudio.battle_event。
## - 每帧看战斗画面：暂停／继续、跳转（时钟往回走或一下跳太远）都转给声音。
## - 界面动作出了结果送 ui_event；事里每句第一次出现送 speak；四路音量跟设置。
## 声音线的脚本编译不过时整套静音，游戏照常走。

const AUDIO := "res://src/audio/audio.gd"
const EVENTS := "res://src/audio/events.gd"
const PHASE_MUSIC := {"title": "title", "handle": "title", "map": "day", "shop": "day", "event": "day",
	"pick": "day", "plank": "day", "wild": "day", "night": "day", "rack": "dusk", "end": "ending", "result": ""}
## 盖在一局上的外壳页：战斗声冻住，不收场（审查声音 0）。
const OVER := ["pause", "settings", "seen"]

var audio: Node
var ui_keys: Dictionary = {}
var trace: Array[Dictionary] = []   # 送给声音的战斗日志：{f 帧号, clock 演出时钟, i 日志下标, k, hit 画面上该碰板的时刻}
var tracing: bool = false
var _battle: Control
var _b: Dictionary = {}
var _last_clock: float = 0.0
var _was_playing: bool = false
var _preview_page: Control
var _preview_day: int = 1
var _preview_kind: String = "night"
var _event_page: Control
var _spoken: int = 0
var _speech_key: Array = []
var _replied: bool = false


func _ready() -> void:
	if not ResourceLoader.exists(AUDIO):
		return
	var script: Script = load(AUDIO)
	if script == null or not script.can_instantiate():
		push_warning("外壳：声音脚本编译不过，先静音")
		return
	audio = script.new()
	add_child(audio)
	var events: Script = load(EVENTS)
	if events != null and "UI" in events:
		ui_keys = events.get("UI")


func on() -> bool:
	return audio != null


func volumes(prefs: Dictionary) -> void:
	if not on():
		return
	for k: String in ["master", "music", "sfx", "ambient"]:
		audio.call("set_volume", k, clampf(float(prefs.get(k, 80)) / 100.0, 0.0, 1.0))


func on_view(view: Dictionary, page: Control) -> void:
	if not on():
		return
	var phase := str(view.get("phase", ""))
	if phase in OVER:
		if _battle != null:
			audio.call("set_battle_paused", true)
		return
	if phase != "battle" and _battle != null and not (phase == "result" and page == _preview_page):
		_end_battle()
	_route_preview(view, page if phase == "result" else null)
	var ended: bool = phase == "end" and bool(view.get("body", {}).get("done", false))
	if PHASE_MUSIC.has(phase) and not ended:  # 结局收场已经停乐，不再从头放（审查声音 4）
		audio.call("set_music", PHASE_MUSIC[phase])
	_show_speech(phase, view, page)


func on_act(action: Dictionary, ok: bool) -> void:
	if on() and (ui_keys.has(str(action.get("do", ""))) or not ok):
		audio.call("ui_event", action, ok)


func on_page_turn() -> void:
	if on():
		audio.call("ui_event", "page", true)


func run_over(moved: bool) -> void:
	if on():
		audio.call("finish_ending", moved)


## 战斗画面准备好了（日志已经交给它）。
func attach_battle(view_node: Control, opts: Dictionary, log: Array, day: int, kind: String) -> void:
	_connect_battle(view_node, opts, log, day, kind, false)


## 战后页的回放节点会复用。信号在 jump_to 定位后发，关闭时只是隐藏节点。
func _route_preview(view: Dictionary, page: Control) -> void:
	if is_instance_valid(page) and page.has_signal("preview_opened") and page.has_signal("preview_closed"):
		_preview_day = int(view.get("top", {}).get("day", 1))
		_preview_kind = str(view.get("body", {}).get("kind", "night"))
	else:
		page = null
	if _preview_page == page:
		return
	if is_instance_valid(_preview_page):
		_preview_page.disconnect("preview_opened", _open_preview)
		_preview_page.disconnect("preview_closed", _end_battle)
	_preview_page = page
	if _preview_page != null:
		_preview_page.connect("preview_opened", _open_preview)
		_preview_page.connect("preview_closed", _end_battle)


func _open_preview(view_node: Control) -> void:
	var replay: Object = view_node.get("replay")
	var score: Object = replay.get("score")
	_connect_battle(view_node, replay.get("options"), score.get("events"), _preview_day, _preview_kind, true)


func _connect_battle(view_node: Control, opts: Dictionary, log: Array, day: int, kind: String, preview: bool) -> void:
	if not on() or view_node == null:
		return
	_end_battle()
	_battle = view_node
	_b = {"opts": opts, "log": log, "day": maxi(1, day), "kind": "wild" if kind == "wild" else "night",
		"through": -1}
	view_node.connect("event_hit", _send)
	_last_clock = float(view_node.get("clock"))
	_was_playing = bool(view_node.get("playing"))
	if preview:
		_seek_battle()
	else:
		audio.call("begin_battle", opts, _b.day, _b.kind)
		if not _was_playing:
			audio.call("set_battle_paused", true)


func _end_battle() -> void:
	if _battle != null and is_instance_valid(_battle):
		if _battle.is_connected("event_hit", _send):
			_battle.disconnect("event_hit", _send)
	_battle = null
	_b.clear()
	if on():
		audio.call("end_battle")


func _send(e: Dictionary) -> void:
	var index: int = int(e.get("i", -1))
	_sync_playing(bool(_battle.get("playing")))
	if not _was_playing:
		# 逐步先挪时钟再发 event_hit。认下这次落点，避免同一帧又按跳转重开整场。
		_last_clock = float(_battle.get("clock"))
		var log: Array = _b.log
		for skipped: int in range(int(_b.through) + 1, mini(index, log.size())):
			if log[skipped].k == "压":
				audio.call("battle_event", log[skipped])
	_b.through = index
	audio.call("battle_event", e)
	if tracing and trace.size() < 4000:
		var score: Object = _battle.get("replay").get("score")
		var hits: PackedFloat64Array = score.get("hits")
		trace.append({"f": Engine.get_process_frames(), "clock": snappedf(float(_battle.get("clock")), 0.0001),
			"i": index, "k": str(e.get("k", "")), "hit": snappedf(hits[index], 0.0001) if index >= 0 and index < hits.size() else -1.0})


func _process(_delta: float) -> void:
	if not on():
		return
	_watch_battle()
	_watch_speech()


func _watch_battle() -> void:
	if _battle == null or not is_instance_valid(_battle) or not bool(_battle.get("ready_to_play")):
		return
	var clock := float(_battle.get("clock"))
	_sync_playing(bool(_battle.get("playing")))
	var step := float(_battle.get("speed")) * get_process_delta_time() * 3.0 + 0.05
	var ahead: bool = clock > _last_clock + step
	# 逐步从「完」走到演出末帧只补动作的尾巴，日志没往前走。此时重置会截断胜负声。
	if clock < _last_clock - 0.0001 or (ahead and _battle.get("replay").get("cursor") != _b.through):
		_seek_battle()
	_last_clock = clock


func _sync_playing(playing: bool) -> void:
	if playing != _was_playing:
		audio.call("set_battle_paused", not playing)
		_was_playing = playing


func _seek_battle() -> void:
	# frame.index 是动作起点。复位到已碰板的游标，不能让尚在空中的块先压低一头。
	var cursor: int = int(_battle.get("replay").get("cursor"))
	_b.through = clampi(cursor, -1, (_b.log as Array).size() - 1)
	audio.call("seek_battle", _b.opts, _b.log, _b.through, _b.day, _b.kind)
	if not _was_playing:
		audio.call("set_battle_paused", true)


func _show_speech(phase: String, view: Dictionary, page: Control) -> void:
	_event_page = null
	if phase in ["pause", "settings", "seen"]:
		return # 暂时盖住原页，不忘掉已经说过的话。
	if phase not in ["event", "shop", "end"]:
		_speech_key.clear()
		return
	var top: Dictionary = view.get("top", {})
	var body: Dictionary = view.get("body", {})
	var key: Array = [phase, top.get("day"), top.get("step"), body.get("who")]
	if phase == "shop":
		key.append(body.get("line", ""))
	else:
		key.append(body.get("title", body.get("kind")))
		key.append(body.get("lines", []))
	var first: bool = key != _speech_key
	if first:
		_speech_key = key.duplicate(true)
		_spoken = 0
		_replied = false
	if phase == "event" and is_instance_valid(page) and "spoken" in page:
		_event_page = page
		_watch_speech()
	elif first and phase == "shop":
		audio.call("speak", body.get("who", ""), str(body.get("line", "")))
	elif first and phase == "end" and not body.get("done", false):
		# 结局的几行一起排出来，只让最后一位有动静的居民响一次。
		var lines: Array = body.get("lines", [])
		for i: int in range(lines.size() - 1, -1, -1):
			if _say(lines[i]):
				break


func _say(line: Dictionary) -> bool:
	var who: Variant = line.get("who")
	if who == null or who == "":
		return false
	return bool(audio.call("speak", who, str(line.get("text", ""))))


func _watch_speech() -> void:
	if not is_instance_valid(_event_page):
		return
	var body: Dictionary = _event_page.get("body")
	var lines: Array = body.get("lines", [])
	if body.get("reply") is Dictionary:
		_spoken = lines.size()
		if not _replied:
			_replied = true
			_say(body.reply)
		return
	var shown: int = mini(int(_event_page.get("spoken")), lines.size())
	if shown > _spoken:
		# 直接翻到末句时只响画面正在说的这一句。
		_spoken = shown
		_say(lines[shown - 1])
