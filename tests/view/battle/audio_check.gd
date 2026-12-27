extends SceneTree
## 走正式 Sound 路由，用记录器替代扬声器。所有操作都是直接调用画面方法，没有系统输入。
const Page := preload("res://src/view/battle/battle_view.gd")
const Sound := preload("res://src/shell/sound.gd")
const Fixtures := preload("res://tests/view/battle/fixtures.gd")

class Recorder extends Node:
	var begins := 0
	var ends := 0
	var paused := false
	var heard: Array[int] = []
	var seeks: Array[int] = []
	var at_day := 0
	var mode := ""

	func begin_battle(_opts: Dictionary, day: int, kind: String) -> void:
		begins += 1
		at_day = day
		mode = kind
		paused = false

	func end_battle() -> void:
		ends += 1

	func seek_battle(opts: Dictionary, log: Array, cursor: int, day: int, kind: String) -> void:
		assert(opts.day==day and cursor<log.size())
		paused = false
		seeks.append(cursor)
		at_day = day
		mode = kind

	func battle_event(e: Dictionary) -> void:
		heard.append(int(e.i))

	func set_music(_key: String) -> void:
		pass

	func set_battle_paused(value: bool) -> void:
		paused = value

var fail: Array[String] = []
var left := 0
var pauses := 0
var opened := 0
var closed := 0

func _initialize() -> void:
	_run.call_deferred()

func _expect(ok: bool, why: String) -> void:
	if not ok:
		fail.append(why)
		print("失败 ",why)

func _run() -> void:
	var b := Fixtures.battle("day3-1")
	_steps(b)
	_gap(Fixtures.battle("day3-0"))
	if fail.is_empty():
		print("AUDIO_PASS 逐步、空档快进不丢声音")
	quit(int(not fail.is_empty()))

func _steps(b: Dictionary) -> void:
	var view := Page.new()
	root.add_child(view)
	assert(view.setup(b.me,b.foe,b.log,Fixtures.items(),b.opts))
	var sound := Sound.new()
	var rec := Recorder.new()
	sound.audio = rec
	sound.attach_battle(view,b.opts,b.log,3,"night")
	var hit := 0
	for i: int in 24:
		view.step()
		sound._watch_battle()
		if not rec.heard.is_empty() and rec.heard.back()==view.frame.index:
			hit += 1
	print("逐步 ",hit,"/24 条，重置 ",rec.seeks.size()," 次")
	_expect(hit==24 and rec.seeks.is_empty() and rec.begins==1 and rec.paused,"声 1 逐步被误判为跳转")
	sound._end_battle()
	sound.free()
	rec.free()
	view.free()

func _gap(b: Dictionary) -> void:
	var view := Page.new()
	root.add_child(view)
	assert(view.setup(b.me,b.foe,b.log,Fixtures.items(),b.opts))
	var sound := Sound.new()
	var rec := Recorder.new()
	sound.audio = rec
	sound.attach_battle(view,b.opts,b.log,3,"night")
	var fast_frames := 0
	view.set_process(false)
	while view.playing:
		if view.effective_speed>view.speed:
			fast_frames += 1
		view._process(1.0/60.0)
		sound._watch_battle()
	_expect(fast_frames>0 and rec.seeks.is_empty(),"空档三倍被当成跳转")
	_expect(rec.heard==range(b.log.size()),"空档跨帧丢失或重复声音事件")
	print("空档快进 ",fast_frames," 帧，声音事件 ",rec.heard.size()," 条，重置 ",rec.seeks.size()," 次")
	sound._end_battle()
	sound.free()
	rec.free()
	view.free()

