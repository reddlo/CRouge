extends SceneTree
## 从一局的真实入口走到压板，按外壳的办法取得日志和战报，两个页面都走 setup。
const Page := preload("res://src/view/battle/battle_view.gd")
const After := preload("res://src/view/battle/after_view.gd")
const Turns := preload("res://src/view/battle/after_turns.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	assert(RunBattle.has_engine())
	for seed: int in [1,2,3]:
		var state := _first_battle(seed)
		var battle := RunFlow.view(state)
		var b: Dictionary = battle.body
		var opts: Dictionary = b.opts.duplicate(true)
		opts.log = true
		var run := RunBattle.run(b.me,b.foe,opts)
		assert(not run.has("error") and not run.log.is_empty())
		var step := RunFlow.act(state,{"do":"next"})
		assert(step.ok and step.state.phase == "result")
		var result: Dictionary = RunFlow.view(step.state).body.duplicate(true)
		result.merge(run,false)
		result.erase("log")
		_battle(b,run,result)
		_after(b,run,result)
	print("FLOW_PASS RunFlow.act 真局、战斗与战后转折")
	quit()

func _first_battle(seed: int) -> Dictionary:
	var state := RunFlow.new_run(seed,"plain",0,{})
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for i: int in 90:
		var v := RunFlow.view(state)
		if v.phase == "battle":
			return state
		var r := RunFlow.act(state,BotBrain.decide("greedy",v,rng))
		if not r.ok:
			r = RunFlow.act(state,BotBrain.fallback(v))
		assert(r.ok,str(r.error))
		state = r.state
	assert(false,"RunFlow 没有开战")
	return {}

func _battle(b: Dictionary, run: Dictionary, result: Dictionary) -> void:
	var page := Page.new()
	root.add_child(page)
	assert(page.setup(b.me,b.foe,run.log,RunData.items(),b.opts))
	assert(page.ready_to_play and page.playing and page.replay.cards.size()>0)
	page.pause()
	page._show_item(page.replay.cards.keys()[0])
	assert(page._tip.visible)
	page.seek_event(run.log.size()-1)
	assert(page.replay.state.winner == result.winner and page.replay.score.last_tick == result.ticks)
	print("真局战斗 ",run.log.size()," 行，",result.ticks," 拍，胜方 ",result.winner)
	page.free()

func _after(b: Dictionary, run: Dictionary, result: Dictionary) -> void:
	var page := After.new()
	root.add_child(page)
	assert(page.setup(b.me,b.foe,run.log,RunData.items(),result,b.opts))
	var expected := LogRead.turning_points(run.log,3)
	print("引擎 ",expected.size()," 个转折，骨架 ",result.turns.size()," 个，画面 ",page.analysis.turns.size()," 个")
	assert(not expected.is_empty() and page.analysis.turns.size()==expected.size(),"战后转折卡丢失")
	for i: int in expected.size():
		var turn: Dictionary = page.analysis.turns[i]
		var ev: Dictionary = run.log[turn.i]
		assert(ev.t==expected[i].t and ev.s==expected[i].who and turn.before==expected[i].from and turn.d==expected[i].to)
		assert(turn.word.length()>1,turn.word)
		page._press(page.curve.card_box(i).get_center())
		assert(page.preview.playing and is_equal_approx(page.preview.clock,page.preview.replay.score.starts[turn.i]))
		page._close_preview()
	# 旧战报只存中文名。即使只缺一条，也应按整份日志重新定位。
	var legacy: Array = result.turns.duplicate(true)
	legacy[0].erase("ref")
	legacy[0]["who"] = "旧时的名称"
	assert(Turns.choose(page.analysis.game,legacy) == page.analysis.turns)
	page.free()
