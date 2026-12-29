extends SceneTree

const Cut := preload("res://src/view/common/cut_theme.gd")
const FightView := preload("res://src/view/battle/battle_view.gd")
const Score := preload("res://src/view/battle/battle_score.gd")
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
		# 收场那句用引擎 LogRead.say（引擎线 12-27）；雨停先写「比谁的水多」，判完才写胜负
		assert(HUD.headline(view.frame) == "Rain stopped. Who has more water?" or HUD.headline(view.frame).ends_with("a draw."),HUD.headline(view.frame))
		view.seek_seconds(view.replay.score.duration)
		assert(HUD.headline(view.frame).ends_with("a draw."),HUD.headline(view.frame))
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
				# 17 第二节 1：断只让人装不进水，装满的两桶锁住不退，离水也还在
				var expected := float({"抢":1.5,"断":2.0,"离":2.0}[e.k])
				assert(is_equal_approx(view.replay.bucket_at(0,e.t),expected),"%s %s" % [e.k,view.replay.bucket_at(0,e.t)])
				if e.k == "断":
					assert("can't fill" in HUD.headline(view.frame),HUD.headline(view.frame))
				elif e.k == "抢":
					assert("extra" in HUD.headline(view.frame) and "bucket" in HUD.headline(view.frame),HUD.headline(view.frame))
			rows += 1
			await process_frame
		assert(view.replay.state.winner == q.result.winner)
	print("QUIZ_PASS 10 题 ",rows," 行")

func _levers(view: FightView) -> void:
	var f := view.frame
	var prefix := "0/1/"
	assert(f.gas_top(prefix+"气") == 97.0)
	# 试玩四：内侧和同一段两块都是小牌（高 56），中间、外侧一块是整牌（高 66）；气泡挂在它们下面。
	var chip := 56.0
	f.state.arms[prefix+"1"] = {"amount":10,"until":70}
	assert(f.lever_top(prefix+"1")==101 and f.lever_top(prefix+"1")+chip < f.gas_top(prefix+"气"))
	f.state.arms[prefix+"0"] = {"amount":8,"until":50}
	assert(f.lever_top(prefix+"0")+chip < f.lever_top(prefix+"1"))
	assert(f.lever_top(prefix+"1")+chip < f.gas_top(prefix+"气"))
	assert(f.locate(f.board(Vector2(119,175))) == "0/1")
	f.state.arms.clear()
	f.state.arms["0/2/1"] = {"amount":10,"until":70}
	assert(f.lever_top("0/2/1")+66 < f.gas_top("0/2/气"))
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
	assert(Score.validate(bad,"bad.json").contains("重量不足"))
	var solo := Score.new()
	assert(solo.build([{"i":0,"t":400,"k":"完","s":"板","o":"","n":-1,"c":-1,"ch":0,"lv":0,
		"x":{"why":"雨停"}}]))
	assert(solo.tick_at(12.5) == 125 and solo.time_for_tick(125) == 12.5)

func _pointer(view: FightView) -> void:
	var f := view.frame
	view._pointer(f.anchor("0:8"))
	assert(view._tip.visible and view._tip.card.id == "gundan")
	view._pointer(f.anchor("0/3/圆"))
	assert(f.hover == "0/3/圆" and "pinned 33" in HUD._detail(f),HUD._detail(f))
	view._pointer(f.bucket(0))
	assert(f.hover == "0" and "You:" in HUD._detail(f))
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
	assert(view.replay.state.winner == 1 and "nail" in HUD.headline(view.frame).to_lower())
	await process_frame
	view.hide()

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
