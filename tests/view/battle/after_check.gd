extends SceneTree

const View := preload("res://src/view/battle/after_view.gd")
const Fixtures := preload("res://tests/view/battle/fixtures.gd")
var looked: int = 0
var retry: int = 0
var leave: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var view := View.new()
	root.add_child(view)
	view.seek_requested.connect(func(_t: int, _index: int) -> void: looked += 1)
	view.leave_requested.connect(func() -> void: leave += 1)
	view.retry_requested.connect(func() -> void: retry += 1)
	var cards := Fixtures.items()
	var cases := 0
	for file: String in DirAccess.get_files_at(Fixtures.FOLDER):
		if not file.ends_with(".json"):
			continue
		var rec := Fixtures.battle(file.get_basename())
		assert(view.setup(rec.me,rec.foe,rec.log,cards,rec.result,rec.opts))
		assert(view.analysis.words.size() >= 3)
		assert(view.analysis.stats.size() == rec.me.items.size()+rec.foe.items.size())
		assert(view.analysis.turns.size() in [2,3])
		await process_frame
		_layers(view,rec)
		for turn: Dictionary in view.analysis.turns:
			view._press(view.curve.point(turn.t,turn.d))
			assert(view.preview.visible)
			view.preview._click(view.preview.HUD.BACK.get_center())
			assert(not view.preview.visible)
		view._press(view.TABS[1].get_center())
		assert(view.side == 1)
		view._press(view.LEAVE.get_center())
		view._press(view.RETRY.get_center())
		cases += 1
		assert(retry == cases and leave == cases)
		print(file," 层 ",view.section.slices.size()," 转折 ",view.analysis.turns.size())
	assert(cases == 14)
	print("AFTER_PASS ",cases," 次跳转 ",looked)
	quit()

func _layers(view: View, rec: Dictionary) -> void:
	for i: int in view.section.slices.size():
		var hit: Dictionary = view.section.slices[i]
		var e: Dictionary = rec.log[hit.layer.i]
		assert(e.k == "落" and e.t == hit.layer.t and e.s == hit.layer.source)
		view._hover_at(hit.box.get_center())
		assert(view.section.selection() == int(e.i))
		view._press(hit.box.get_center())
		assert(view.preview.visible and not view.preview.playing)
		assert(view.preview.frame.index == int(e.i))
		view.preview._click(view.preview.HUD.BACK.get_center())
		assert(not view.preview.visible)
