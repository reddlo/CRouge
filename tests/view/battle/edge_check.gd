extends SceneTree

const Cut := preload("res://src/view/common/cut_theme.gd")
const FightView := preload("res://src/view/battle/battle_view.gd")
const Score := preload("res://src/view/battle/battle_score.gd")
const After := preload("res://src/view/battle/after_view.gd")
const Fixtures := preload("res://tests/view/battle/fixtures.gd")
const Linked := preload("res://tests/view/battle/integration.gd")
const HUD := preload("res://src/view/battle/battle_hud.gd")
var retry := 0
var leave := 0
var hit := {}

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var view := FightView.new()
	root.add_child(view)
	var rec := Fixtures.extra()
	var catalog := Fixtures.items()
	_validate(rec.log)
	assert(view.setup(rec.me,rec.foe,rec.log,catalog,rec.opts))
	_period(view)
	_levers(view)
	var key := "0/3/圆"
	for strength: int in [0,1,2]:
		Cut.motion = strength
		for i: int in rec.log.size():
			view.seek_event(i)
			hit[rec.log[i].k] = true
			await process_frame
		assert(HUD.headline(view.frame) == "时间到，两边一样重，平局")
		view.seek_event(3)
		assert(view.replay.state.pins[key] == 33)
		view.step()
		assert(view.replay.state.weights[key] == 33 and view.replay.state.pins[key] == 33)
		view.step()
		assert(view.replay.state.weights[key] == 22 and view.replay.state.pins[key] == 22)
		view.step(-1)
		assert(view.replay.state.pins[key] == 33)
		_pointer(view)
	Cut.motion = 2
	await _quizzes(view)
	await _boards(view)
	view.hide()
	await _other_end(view,catalog)
	await _after(rec,catalog)
	_coverage()
	print("EDGE_PASS ",hit.size()," 种，补钉和推出梢段，三档动效，空架平局，钉子超时，说明卡和重压锁")
	quit()

func _boards(view: FightView) -> void:
	var b := Linked.planks()
	assert(view.setup(b.me,b.foe,b.log,b.cards,b.opts))
	assert(view.replay.planks.size() == 12)
	var reacted := {}
	for e: Dictionary in b.log:
		view.seek_event(int(e.i))
		hit[e.k] = true
		if e.k == "应" and e.s in view.replay.planks:
			reacted[e.s] = true
			var f := view.frame
			var t := view.replay.score
			view.seek_seconds(lerpf(t.starts[e.i],t.ends[e.i],0.65))
			assert(f.focus == e.s and f.inlay_pulse(e.s)>0)
			view._pointer(f.anchor(e.s))
			assert(f.hover == e.s and f.game.label(e.s) in HUD._detail(f))
			for other: String in f.game.planks:
				if e.s != other:
					assert(not f.inlay_rect(e.s).intersects(f.inlay_rect(other)))
					assert(not f.inlay_pulse(other))
		if e.k == "落" and e.s in view.replay.planks:
			assert(view.frame.focus == e.s and view.frame.drop_path(e)[0] == view.frame.anchor(e.s,"open"))
		await process_frame
	assert(reacted.size() == 12 and "抽" in hit)
	print("PLANK_PASS ",reacted.size()," 块，",b.log.size()," 行")

func _quizzes(view: FightView) -> void:
	var rows := 0
	for number: int in range(1,11):
		var q := Linked.quiz(number)
		assert(view.setup(q.me,q.foe,q.log,q.cards,q.opts))
		for e: Dictionary in q.log:
			view.seek_event(e.i)
			hit[e.k] = true
			if e.has("d"):
				assert(view.replay.pressure(0)-view.replay.pressure(1) == int(e.d))
			if number == 9 and e.k in ["抢","断","离"]:
				var expected := float({"抢":1.5,"断":1.0,"离":0.0}[e.k])
				assert(is_equal_approx(view.replay.bucket_at(0,e.t),expected))
				if e.k == "断":
					assert("洒掉" in HUD.headline(view.frame) and "桶" in HUD.headline(view.frame),HUD.headline(view.frame))
				elif e.k == "抢":
					assert("多装" in HUD.headline(view.frame) and "桶" in HUD.headline(view.frame),HUD.headline(view.frame))
			rows += 1
			await process_frame
		assert(view.replay.state.winner == q.result.winner)
	print("QUIZ_PASS 10 题 ",rows," 行")

func _levers(view: FightView) -> void:
	var f := view.frame
	var prefix := "0/1/"
	assert(f.gas_top(prefix+"气") == 97.0)
	f.state.arms[prefix+"1"] = {"amount":10,"until":70}
	assert(f.lever_top(prefix+"1")==101 and f.lever_top(prefix+"1")+66 < f.gas_top(prefix+"气"))
	f.state.arms[prefix+"0"] = {"amount":8,"until":50}
	assert(f.lever_top(prefix+"0")+66 < f.lever_top(prefix+"1"))
	assert(f.lever_top(prefix+"1")+66 < f.gas_top(prefix+"气"))
	assert(f.locate(f.board(Vector2(119,225))) == "0/1")
	f.state.arms.clear()

func _period(view: FightView) -> void:
	var game := view.replay
	game.sides[0].call_ticks = 7
	game.sides[1].call_ticks = 0
	assert(game.period(0) == 7 and game.period(1) == 10)
	game.sides[0].erase("call_ticks")
	game.sides[1].erase("call_ticks")

func _validate(logbook: Array) -> void:
	for field: String in ["n","x","o","i","k","t","s"]:
		var sample := logbook.duplicate(true)
		sample[2][field] = []
		assert(Score.validate(sample,"bad.json").begins_with("bad.json 第 2 条"))
	var bad := logbook.duplicate(true)
	bad[4].n = 500
	assert(Score.validate(bad,"bad.json").contains("分量不足"))
	var solo := Score.new()
	assert(solo.build([{"i":0,"t":400,"k":"完","s":"板","o":"","n":-1,"c":-1,"ch":0,"lv":0,
		"x":{"why":"雨停"}}]))
	assert(solo.tick_at(12.5) == 125 and solo.time_for_tick(125) == 12.5)

func _pointer(view: FightView) -> void:
	var f := view.frame
	view._pointer(f.anchor("0:8"))
	assert(view._tip.visible and view._tip.card.id == "gundan")
	view._pointer(f.anchor("0/3/圆"))
	assert(f.hover == "0/3/圆" and "钉住 33" in HUD._detail(f))
	view._pointer(f.bucket(0))
	assert(f.hover == "0" and "我方的斗" in HUD._detail(f))
	view._click(HUD.button(5).get_center())
	assert(view.speed == 4.0)
	view._click(HUD.SCRUB.get_center())
	assert(not view.playing and is_equal_approx(view.clock, view.replay.score.duration*0.5))
	view._dragging = false

func _other_end(view: FightView,catalog: Dictionary) -> void:
	view.show()
	var logbook := [{"i":0,"t":340,"k":"完","s":"板","o":"","n":1,"c":-1,"ch":0,"lv":0,
		"x":{"why":"钉子没崩完"}}]
	assert(view.setup({},{},logbook,catalog,{"line":1150,"nails":8,"autoplay":false}))
	view.seek(340)
	assert(view.replay.state.winner == 1 and "钉子没崩完" in HUD.headline(view.frame))
	await process_frame
	view.hide()

func _after(rec: Dictionary, catalog: Dictionary) -> void:
	var page := After.new()
	root.add_child(page)
	page.retry_requested.connect(func() -> void: retry += 1)
	page.leave_requested.connect(func() -> void: leave += 1)
	rec.result.words = ["两头一样重。","雨停了。","今晚平。"]
	rec.result.timeline = [{"t":14,"d":270},{"t":30,"d":99},{"t":40,"d":0}]
	rec.result.shares = [{"uid":42,"name":"滚蛋","rings":2,"n":90}]
	assert(page.setup(rec.me,rec.foe,rec.log,catalog,rec.result,rec.opts))
	assert(page.analysis.words == rec.result.words and page.analysis.stats["0:8"].rings == 2)
	page._press(page.RETRY.get_center())
	page._press(page.LEAVE.get_center())
	assert(retry == 0 and leave == 1)
	await process_frame

func _coverage() -> void:
	for file: String in DirAccess.get_files_at(Fixtures.FOLDER):
		if file.ends_with(".json"):
			for e: Dictionary in Fixtures.battle(file.get_basename()).log:
				hit[e.k] = true
	# 模拟台重出的样本未必每种都有；断、抢等由 all_impacts.json 那一场（impact_check）兜底
	var fixed: Dictionary = Linked.Rules.IO.load_json("res://tests/view/battle/all_impacts.json")
	var opts: Dictionary = fixed.opts.duplicate()
	opts.log = true
	opts.catalog = Linked.table_for(fixed,Fixtures.items())
	for e: Dictionary in Linked.Rules.run(fixed.me,fixed.foe,opts).log:
		hit[e.k] = true
	for k: String in Score.KINDS:
		assert(k in hit,k)
