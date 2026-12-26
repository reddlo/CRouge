extends SceneTree
## 走正式 Sound 路由，用记录器替代扬声器。所有操作都是直接调用画面方法，没有系统输入。
const Page := preload("res://src/view/battle/battle_view.gd")
const After := preload("res://src/view/battle/after_view.gd")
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
	var page := After.new()
	root.add_child(page)
	assert(page.setup(b.me,b.foe,b.log,Fixtures.items(),b.result,b.opts))
	_back(page)
	_preview(page,b)
	page.free()
	if fail.is_empty():
		print("AUDIO_PASS 逐步、战后返回、定位后接声和关闭解绑")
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

func _back(page: After) -> void:
	page.leave_requested.connect(func() -> void: left += 1)
	if not page.has_signal("pause_requested") or not page.has_method("_back"):
		_expect(false,"战 7 战后没有独立返回暂停的通路")
		return
	page.connect("pause_requested",func() -> void: pauses += 1)
	page.jump_to(3)
	page.preview.pause_requested.emit()
	_expect(not page.preview.visible and pauses==0 and left==0,"战 7 回放返回只关预览")
	page.call("_back")
	_expect(pauses==1 and left==0,"战 7 战报返回不能结算")
	page._press(page.LEAVE.get_center())
	_expect(pauses==1 and left==1,"战 7 走才结算")

func _preview(page: After, b: Dictionary) -> void:
	if not page.has_signal("preview_opened") or not page.has_signal("preview_closed"):
		_expect(false,"声 3 战后没有定位完成和回放关闭信号")
		return
	page.connect("preview_opened",func(_v: Control) -> void: opened += 1)
	page.connect("preview_closed",func() -> void: closed += 1)
	var sound := Sound.new()
	var rec := Recorder.new()
	sound.audio = rec
	var data := {"phase":"result","top":{"day":b.day},"body":{"kind":"wild"}}
	sound.on_view(data,page)
	var layer := int(page.section.slices.back().layer.i)
	page.jump_to(layer)
	var view := page.preview
	_expect(rec.seeks==[layer] and rec.paused and not view.playing,"声 3 切面停在落点并同步暂停")
	_expect(rec.at_day==b.day and rec.mode=="wild","声 3 还原战斗类型和天数")
	var ends := rec.ends
	page._close_preview()
	page._close_preview()
	_expect(rec.ends==ends+1 and sound._battle==null and closed==1,"声 3 隐藏时仅结束一次")
	var turn: Dictionary = page.analysis.turns.back()
	page._press(page.curve.card_box(page.analysis.turns.size()-1).get_center())
	var cursor := view.replay.cursor
	_expect(page.preview==view and view.playing and not rec.paused,"声 3 重开同一节点不带上一次暂停")
	_expect(rec.seeks==[layer,cursor] and cursor<turn.i,"声 3 自动重放只还原到已落定的日志")
	sound.on_view(data,page)
	view._process(view.replay.score.hits[turn.i]-view.clock+0.0001)
	_expect(rec.heard.count(turn.i)==1,"声 3 落块帧送一次声音")
	view.continue_requested.emit()
	_expect(opened==2 and closed==2 and not view.event_hit.is_connected(sound._send),"声 3 复用不重复绑定")
	print("战后定位 ",rec.seeks," 开关 ",opened,"/",closed," 次，碰板 ",rec.heard)
	sound.free()
	rec.free()
