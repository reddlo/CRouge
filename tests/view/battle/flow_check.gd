extends SceneTree
## 从一局的真实入口走到压板，按外壳的办法取得日志和战报，两个页面都走 setup。
const Page := preload("res://src/view/battle/battle_view.gd")
const After := preload("res://src/view/battle/after_view.gd")
const ShellStage := preload("res://src/shell/stage.gd")
const Turns := preload("res://src/view/battle/after_turns.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	assert(RunBattle.has_engine())
	_used_up()
	_both_sides()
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
		if seed==1:
			await _stage(battle,RunFlow.view(step.state))
		var result: Dictionary = RunFlow.view(step.state).body.duplicate(true)
		result.merge(run,false)
		result.erase("log")
		assert(result.me_cards==b.me_cards and result.foe_cards==b.foe_cards)
		for key: String in ["me_cards","foe_cards"]:
			b.opts[key] = b[key]
		b.opts.calls_need = run.get("calls_need",[])
		_battle(b,run,result)
		_after(b,run,result)
	print("FLOW_PASS RunFlow.act 真局、战斗与战后转折")
	quit()

func _stage(battle: Dictionary, result: Dictionary) -> void:
	var stage := ShellStage.new()
	stage.catalog = RunData.items()
	root.add_child(stage)
	var actions: Array[String] = []
	stage.acted.connect(func(action: Dictionary) -> void: actions.append(action.do))
	stage.show_view(battle)
	for frame: int in 240:
		if stage.battle_ready():
			break
		await process_frame
	assert(stage.battle_ready())
	var page := stage.page() as Page
	assert(page and page.ready_to_play)
	_match_cards(page.replay.cards,battle.body)
	assert(page.replay.options.calls_need==stage._battle.run.calls_need)
	_assert_pause(stage,page,battle,actions)
	page.set_speed(2)
	page.seek_seconds(page.replay.score.hits[-1]-0.01)
	page._process(0.01)
	page._process(1.1)
	stage.show_view({"phase":"pause","body":{"overlay":true}})
	page._process(4.0)
	assert(actions.is_empty() and not page.playing)
	var resumed := battle.duplicate(true)
	resumed.settings = {"auto_fast":false}
	stage.show_view(resumed)
	assert(stage.page()==page and page.speed==2 and not page.replay.options.auto_fast)
	page._process(0.89)
	assert(actions.is_empty())
	page._process(0.12)
	assert(actions==["next"])
	stage.show_view(result)
	var after := stage.page() as After
	_match_cards(after.analysis.game.cards,result.body)
	assert(after.analysis.turns.size()==result.body.turns.size() and not after.analysis.turns.is_empty())
	after._back()
	assert(actions==["next","pause"])
	stage.show_view({"phase":"pause","body":{"overlay":true}})
	stage.show_view(result)
	assert(stage.page()==after and actions==["next","pause"])
	stage.free()
	print("STAGE_PASS 真局异步算战、暂停余时、继续一次、战后打开暂停单")

func _assert_pause(stage: ShellStage, page: Page, battle: Dictionary, actions: Array[String]) -> void:
	var t := page.clock
	page._ask_pause()
	assert(actions==["pause"])
	page._process(4.0)
	assert(is_equal_approx(page.clock,t))
	stage.show_view({"phase":"pause","body":{"overlay":true}})
	assert(not page.playing)
	stage.show_view(battle)
	assert(page.playing and is_equal_approx(page.clock,t))
	actions.clear()

func _both_sides() -> void:
	var me := {"cells":9,"items":[]}
	for item: Array in [["douyanban",1],["douyanban",2],["douyanban",3],["baofu",4],["gundan",6],["huiqianhe",7]]:
		me.items.append({"id":item[0],"tier":0,"cell":item[1]})
	var foe := {"cells":9,"items":[]}
	var opts := {"line":9000,"log":true}
	var run := RunBattle.run(me,foe,opts)
	assert(not run.has("error"),str(run.get("error","")))
	opts.calls_need = run.calls_need
	var game := After.Analysis.Replay.new()
	assert(game.setup(me,foe,run.log,RunData.items(),opts))
	var depths: Array[int] = []
	var sent := 0
	var pulled := 0
	for e: Dictionary in run.log:
		var how := str(e.get("x",{}).get("how",""))
		if e.k=="加" and how=="加深":
			game.seek(e.i)
			assert(game.need==[e.x.need0,e.x.need1])
			depths.append(game.need[0])
		elif e.k=="攒" and how=="递":
			game.seek(e.i)
			assert(game.state.belly[e.x.from]==e.x.left and game.state.belly[e.o]==e.x.total)
			if e.s==e.o:
				pulled += 1
			else:
				sent += 1
	print("实战斗沿板 ",depths,"，包袱递出 ",sent," 次，会钱盒收来 ",pulled," 次")
	assert(depths==[4,5,5] and sent>0 and pulled>0)
	game.seek(0)
	assert(game.need==[3,3])
	game.seek(run.log.size()-1)
	assert(game.need==run.calls_need)
	print("HAND_PASS 斗沿板封顶、递出与收回")

func _used_up() -> void:
	var game := After.Analysis.Replay.new()
	for id: String in ["xintoushi","damenguo","dongua"]:
		var me := {"cells":9,"items":[{"id":id,"cell":1,"tier":0}]}
		var foe := {"cells":9,"items":[]}
		var opts := {"line":9000,"log":true}
		var run := RunBattle.run(me,foe,opts)
		assert(not run.has("error"),str(run.get("error","")))
		assert(game.setup(me,foe,run.log,RunData.items(),opts))
		var retired := -1
		for e: Dictionary in run.log:
			if e.k=="到头" and e.x.why=="用完了":
				retired = int(e.i)
		assert(retired>0,id+" 没有触发一次用完")
		game.seek(run.log.size()-1)
		var w: Dictionary = game.state.water["0:1"]
		print("一次用完 ",id,"，结束时每拍 ",w.rate,"，水量 ",game.water_at("0:1",run.ticks))
		assert(w.rate==0 and game.water_at("0:1",run.ticks)==0,id+" 用完后仍在接雨")
		game.seek(retired-1)
		assert(game.state.water["0:1"].rate>0)
		game.seek(retired+1)
		assert(game.state.water["0:1"].rate==0)
	print("RETIRE_PASS 三件用完后停雨，回拖恢复")

func _match_cards(shown: Dictionary, body: Dictionary) -> void:
	for side: int in 2:
		var list: Array = body.me_cards if side==0 else body.foe_cards
		assert(not list.is_empty())
		for frozen: Dictionary in list:
			var ref := "%d:%d" % [side,int(frozen.cell)]
			var card: Dictionary = shown[ref]
			for k: String in ["dents","belly","patched","flaw","uid"]:
				assert(card.has(k) and card[k]==frozen[k],ref+" 冻结卡片丢失 "+k)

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
	_match_cards(page.replay.cards,b)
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
	_match_cards(page.analysis.game.cards,result)
	var expected := LogRead.turning_points(run.log,3)
	print("引擎 ",expected.size()," 个转折，骨架 ",result.turns.size()," 个，画面 ",page.analysis.turns.size()," 个")
	assert(not expected.is_empty() and page.analysis.turns.size()==expected.size(),"战后转折卡丢失")
	for i: int in expected.size():
		var turn: Dictionary = page.analysis.turns[i]
		var ev: Dictionary = run.log[turn.i]
		assert(ev.t==expected[i].t and ev.s==expected[i].who and turn.before==expected[i].from and turn.d==expected[i].to)
		assert(turn.i==expected[i].i and turn.get("main_i")==expected[i].main_i and turn.word.length()>1,turn.word)
		page._press(page.curve.card_box(i).get_center())
		assert(page.preview.playing and is_equal_approx(page.preview.clock,page.preview.replay.score.starts[turn.i]))
		_match_cards(page.preview.replay.cards,result)
		page._close_preview()
	# 旧战报只存中文名。即使只缺一条，也应按整份日志重新定位。
	var legacy: Array = result.turns.duplicate(true)
	legacy[0].erase("ref")
	legacy[0]["who"] = "旧时的名称"
	assert(Turns.choose(page.analysis.game,legacy) == page.analysis.turns)
	page.free()
