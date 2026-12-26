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
var _event_page: Control
var _spoken: int = 0
var _event_key: int = 0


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
	if phase != "battle" and _battle != null:
		_end_battle()
	var ended: bool = phase == "end" and bool(view.get("body", {}).get("done", false))
	if PHASE_MUSIC.has(phase) and not ended:  # 结局收场已经停乐，不再从头放（审查声音 4）
		audio.call("set_music", PHASE_MUSIC[phase])
	_event_page = page if phase == "event" and "spoken" in page else null
	_spoken = 0
	_event_key = hash(view.get("body", {}).get("lines", []))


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
	if not on() or view_node == null:
		return
	_end_battle()
	_battle = view_node
	_b = {"opts": opts, "log": log, "day": maxi(1, day), "kind": "wild" if kind == "wild" else "night"}
	view_node.connect("event_hit", _send)
	audio.call("begin_battle", opts, _b.day, _b.kind)
	_last_clock = float(view_node.get("clock"))
	_was_playing = bool(view_node.get("playing"))


func _end_battle() -> void:
	if _battle != null and is_instance_valid(_battle):
		if _battle.is_connected("event_hit", _send):
			_battle.disconnect("event_hit", _send)
	_battle = null
	if on():
		audio.call("end_battle")


func _send(e: Dictionary) -> void:
	if _battle != null and not bool(_battle.get("playing")):
		_last_clock = float(_battle.get("clock"))  # 逐步：时钟是自己走的，不算跳转（审查声音 1）
	audio.call("battle_event", e)
	if tracing and trace.size() < 4000:
		var i := int(e.get("i", -1))
		var score: Object = _battle.get("replay").get("score")
		var hits: PackedFloat64Array = score.get("hits")
		trace.append({"f": Engine.get_process_frames(), "clock": snappedf(float(_battle.get("clock")), 0.0001),
			"i": i, "k": str(e.get("k", "")), "hit": snappedf(hits[i], 0.0001) if i >= 0 and i < hits.size() else -1.0})


func _process(_delta: float) -> void:
	if not on():
		return
	_watch_battle()
	_watch_speech()


func _watch_battle() -> void:
	if _battle == null or not is_instance_valid(_battle) or not bool(_battle.get("ready_to_play")):
		return
	var playing := bool(_battle.get("playing"))
	var clock := float(_battle.get("clock"))
	if playing != _was_playing:
		audio.call("set_battle_paused", not playing)
		_was_playing = playing
	var step := float(_battle.get("speed")) * get_process_delta_time() * 3.0 + 0.05
	if clock < _last_clock - 0.0001 or clock > _last_clock + step:
		var index := int(_battle.get("frame").get("index"))
		audio.call("seek_battle", _b.opts, _b.log, clampi(index, -1, (_b.log as Array).size() - 1), _b.day, _b.kind)
		if not playing:
			audio.call("set_battle_paused", true)
	_last_clock = clock


func _watch_speech() -> void:
	if _event_page == null or not is_instance_valid(_event_page):
		return
	var lines: Array = _event_page.get("body").get("lines", [])
	var shown := mini(int(_event_page.get("spoken")), lines.size())
	while _spoken < shown:
		var line: Dictionary = lines[_spoken]
		audio.call("speak", line.get("who", ""), str(line.get("text", "")))
		_spoken += 1
