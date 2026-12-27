extends SceneTree
## 只推进演出时钟。逐步、拖动、末帧停留和弹层各自用独立输入，日志必须原样。
const View := preload("res://src/view/battle/battle_view.gd")
const Samples := preload("res://tests/view/battle/fixtures.gd")
var view := View.new()
var failed := PackedStringArray()
var turns := 0
var finished := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failed.append(label)

func _run() -> void:
	# 这里按原速核对时钟；正式播放的「1 倍」按 pace 1.25 走，另查一下
	check(is_equal_approx(view.pace, 1.25), "默认节奏不是 1.25")
	view.pace = 1.0
	root.add_child(view)
	view.continue_requested.connect(func() -> void: turns += 1)
	view.finished.connect(func() -> void: finished += 1)
	var b := Samples.battle("day3-0")
	var original: Array = b.log.duplicate(true)
	var opts: Dictionary = b.opts.duplicate(true)
	assert(view.setup(b.me,b.foe,b.log,Samples.items(),opts))
	view.set_process(false)
	_gap()
	_end()
	check(original==b.log and opts==b.opts,"写回外部日志或选项")
	opts.review = true
	opts.auto_fast = false
	assert(view.setup(b.me,b.foe,b.log,Samples.items(),opts))
	view.set_process(false)
	var score := view.replay.score
	view.seek_seconds(score.starts[score.steps[2]]-2)
	var start := view.clock
	view._process(0.1)
	check(is_equal_approx(view.clock,start+0.1),"重放忽略关快进")
	var before := turns
	_win()
	view._process(5.0)
	check(before==turns and not view.playing,"战后重放自动关闭")
	if failed:
		print("CLOCK_FAIL ",failed)
	else:
		print("CLOCK_PASS 预留一秒、原速、三倍、跨窗、拖动、两秒翻页、暂停、重放")
	quit(int(not failed.is_empty()))

func _gap() -> void:
	var score := view.replay.score
	var ring := score.starts[score.steps[2]]
	assert(score.events[score.steps[2]].k=="响")
	view.seek_seconds(ring-2)
	view._process(0.1)
	check(is_equal_approx(view.clock,ring-1.7),"空档未用三倍")
	check(view.get("effective_speed")==3.0,"声音拿不到三倍")
	view.seek_seconds(ring-1.3)
	view._process(0.25)
	check(is_equal_approx(view.clock,ring-0.85),"跨窗按一整帧快进或没快进")
	for speed: float in [0.5,1.0,2.0,4.0]:
		view.set_speed(speed)
		view.seek_seconds(ring-0.9)
		view._process(0.1)
		check(is_equal_approx(view.clock,ring-0.9+speed*0.1),"响前一秒没有恢复 "+str(speed))
		view.seek_seconds(ring-2)
		view._process(0.1)
		check(is_equal_approx(view.clock,ring-2+maxf(3,speed)*0.1),"空档倍速 "+str(speed))
	view.set_speed(1)
	if not view.has_method("set_auto_fast"):
		check(false,"缺少设置入口")
		return
	view.call("set_auto_fast",false)
	view.seek_seconds(ring-2)
	view._process(0.1)
	check(is_equal_approx(view.clock,ring-1.9) and view.get("effective_speed")==1.0,"关快进无效")
	view.step()
	var target := view.clock
	view.call("set_auto_fast",true)
	view.seek_seconds(ring-2)
	view.step()
	check(not view.playing and is_equal_approx(view.clock,target),"快进改变逐步停点")

func _win() -> void:
	view.seek_seconds(view.replay.score.hits[-1]-0.00001)
	view.play()
	view.set_process(false)
	view._process(0.0001)
	assert(view.replay.state.winner>=-1)

func _end() -> void:
	_win()
	view._process(1.22)
	check(turns==0 and finished==1,"收场过早退出或重复")
	if view.has_method("set_overlay_open"):
		view.call("set_overlay_open",true)
		view.pause()
		view._process(20.0)
		check(turns==0,"暂停单下仍翻页")
		view.call("set_overlay_open",false)
		view.seek_seconds(view.clock)
		check(view.is_processing(),"退回后两秒计时未恢复")
	else:
		check(false,"缺少暂停遮盖通路")
	view._process(0.77)
	check(turns==0,"两秒没到")
	view._process(0.011)
	view._process(5.0)
	check(turns==1,"两秒后没翻或多翻")
	_win()
	view._click(Vector2(13,300))
	view._process(5.0)
	check(turns==2,"点空白没立刻翻或多翻")
	_win()
	view.pause()
	view.seek_seconds(0)
	view._process(5.0)
	check(turns==2,"回拖仍翻页")
	view.seek_seconds(view.replay.score.duration)
	view._process(5.0)
	check(turns==2,"手动定位末帧仍翻页")
