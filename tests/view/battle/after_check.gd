extends SceneTree

const View := preload("res://src/view/battle/after_view.gd")
const Fixtures := preload("res://tests/view/battle/fixtures.gd")
const Linked := preload("res://tests/view/battle/integration.gd")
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
		assert((not view.analysis.loss_hint.is_empty()) == (rec.result.winner == 1))
		assert(view.analysis.stats.size() == rec.me.items.size()+rec.foe.items.size())
		assert(view.analysis.turns.size() in [2,3])
		await process_frame
		_layers(view,rec)
		for turn: Dictionary in view.analysis.turns:
			var slot := view.analysis.turns.find(turn)
			view._press(view.curve.card_box(slot).get_center())
			assert(view.preview.visible and view.preview.playing)
			assert(is_equal_approx(view.preview.clock,view.analysis.game.score.starts[turn.i]))
			view.preview._click(view.preview.HUD.BACK.get_center())
			assert(not view.preview.visible)
			view._press(view.curve.point(turn.t,turn.d))
			assert(view.preview.visible and view.preview.playing)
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
	_wood(view)
	_grouped(view)
	print("AFTER_PASS ",cases," 次跳转 ",looked)
	quit()

func _grouped(view: View) -> void:
	# 固定首轮 day1-0 26.2 秒「粘→滚」的压差和顺序，避免重出样本后行号失效。
	var b := Fixtures.extra()
	b.log.resize(2)
	Fixtures._add(b.log,10,"落","0:8","0/1/方",45,{},45)
	Fixtures._add(b.log,24,"落","1:3","1/2/圆",31,{},-17)
	Fixtures._add(b.log,262,"粘","板","1/1/圆",93,{},-17)
	Fixtures._add(b.log,262,"移","板","1/2/圆",31,{"how":"滚","to":"1/1/圆"},14)
	Fixtures._add(b.log,271,"完","板","",0,{"why":"雨停"})
	var group := {"t":262,"who":"板","k":"粘","from":-17,"to":14}
	b.result.turns = [group]
	assert(view.setup(b.me,b.foe,b.log,Fixtures.items(),b.result,b.opts))
	var turn: Dictionary = view.analysis.turns.front()
	assert(turn.i == 4 and turn.get("main_i")==5 and "圆块滚到近段" in turn.word,
		"从组首重放，标题说清改动压力的动作，实际是 "+str(turn))
	view._press(view.curve.card_box(0).get_center())
	assert(is_equal_approx(view.preview.clock,view.preview.replay.score.starts[4]))
	view._close_preview()
	group.who = "旧名称"
	group.ref = "板"
	assert(view.analysis.Moments.choose(view.analysis.game,[group]) == [turn])
	print("GROUP_PASS 粘后滚动取压力改变的那一行")

func _wood(view: View) -> void:
	var b := Linked.planks(true)
	b.result.turns = view.analysis.game.LogReadT.turning_points(b.log)
	assert(view.setup(b.me,b.foe,b.log,b.cards,b.result,b.opts))
	assert(view.analysis.turns.size() == 3)
	for side: int in 2:
		view.side = side
		var order := view.analysis.for_side(side)
		assert(order.size() == 15)
		for i: int in range(9,15):
			var ref := order[i]
			var row: Dictionary = view.analysis.stats[ref]
			assert(ref in view.analysis.game.planks and row.rings == 1)
			assert(row.n == i-9+5)
			var box := view.row_rect(i)
			assert(box.end.y < 925 and box.size.y >= 34)
			view._press(box.get_center())
			assert(view.preview.playing and view.preview.frame.focus == ref)
			view._close_preview()
	for turn: Dictionary in view.analysis.turns:
		var e: Dictionary = b.log[turn.i]
		assert(int(e.t) == turn.t and view.analysis.game.label(e.s) in turn.word)
	print("WOOD_ROWS_PASS 18 件物品与 12 块板材各自计数")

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
