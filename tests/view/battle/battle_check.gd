extends SceneTree
## 每行都通过完整视图取样，并以真实播放接口走到结果。可在 -- 后给单个样本名。

const View := preload("res://src/view/battle/battle_view.gd")
const Fixtures := preload("res://tests/view/battle/fixtures.gd")
var _done: int = 0
var _rows: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var view := View.new()
	root.add_child(view)
	view.finished.connect(func() -> void: _done += 1)
	var cards := Fixtures.items()
	var args := OS.get_cmdline_user_args()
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
		view.seek_seconds(0.0)
		view.play()
		view.set_process(false)
		while view.playing:
			view._process(1.0/60.0)
		assert(view.replay.state.winner == int(b.result.winner))
		print("PLAY ", path, " #",b.log.size(), " ",view.replay.state.why," ",view.replay.state.winner)
		_rows += b.log.size()
	print("BATTLE_PASS ",_done," rows=",_rows)
	quit(0 if cases and _done == cases else 1)
