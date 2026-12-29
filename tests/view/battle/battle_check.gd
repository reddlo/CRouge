extends SceneTree
const Cut := preload("res://src/view/common/cut_theme.gd")
## 每行都通过完整视图取样，并以真实播放接口走到结果。可在 -- 后给单个样本名。

const View := preload("res://src/view/battle/battle_view.gd")
const Fixtures := preload("res://tests/view/battle/fixtures.gd")
var _done: int = 0
var _rows: int = 0
var _events: Array[int] = []
var _hits: Array[int] = []
var _duck: Array[bool] = []

func _initialize() -> void:
	Cut.record_text = true
	_run.call_deferred()

func _run() -> void:
	var view := View.new()
	root.add_child(view)
	view.finished.connect(func() -> void: _done += 1)
	view.event_started.connect(func(e: Dictionary) -> void: _events.append(int(e.i)))
	view.event_hit.connect(func(e: Dictionary) -> void: _hits.append(int(e.i)))
	view.rain_duck_changed.connect(func(quiet: bool) -> void: _duck.append(quiet))
	var cards := Fixtures.items()
	var args := OS.get_cmdline_user_args()
	if args.has("--data"):
		args.remove_at(args.find("--data")+1)
		args.remove_at(args.find("--data"))
	var bad := 0
	var cases: int = 0
	for path: String in DirAccess.get_files_at(Fixtures.FOLDER):
		if not path.ends_with(".json") or (args.size() and not path.get_basename() in args):
			continue
		var b := Fixtures.battle(path.get_basename())
		assert(view.setup(b.me,b.foe,b.log,cards,b.opts))
		cases += 1
		view.pause()
		for speed: float in [0.5,1.0,2.0,4.0]:
			view.set_speed(speed)
			assert(view.speed == speed)
		for i: int in view.replay.score.steps:
			view.seek_event(i)
			assert(view.replay.cursor >= i)
			view.seek_seconds(lerpf(view.replay.score.starts[i],view.replay.score.ends[i],0.48))
			assert(view.frame.index == i)
			await process_frame
		view.seek(0)
		view.step()
		assert(not view.playing)
		_events.clear()
		_hits.clear()
		_duck.clear()
		view.seek_seconds(0.0)
		view.play()
		view.set_process(false)
		while view.playing:
			view._process(1.0/60.0)
		assert(view.replay.state.winner == int(b.result.winner))
		assert(_events == range(b.log.size()) and _hits == _events)
		assert(_duck.size() >= 2 and _duck[0] and not _duck[-1])
		print("PLAY ", path, " #",b.log.size(), " ",view.replay.state.why," ",view.replay.state.winner)
		_rows += b.log.size()
		bad += Cut.check_english(path)
	print("BATTLE_PASS ",_done," rows=",_rows)
	quit(0 if not bad and cases and _done == cases else 1)
