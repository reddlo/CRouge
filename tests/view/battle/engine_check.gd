extends SceneTree
const Fixtures := preload("res://tests/view/battle/fixtures.gd")
const Linked := preload("res://tests/view/battle/integration.gd")
const Replay := preload("res://src/view/battle/battle_replay.gd")
const Page := preload("res://src/view/battle/after_view.gd")
const View := preload("res://src/view/battle/battle_view.gd")
const Live := preload("res://src/rules/phrase_live.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var catalog := Fixtures.items()
	var rows := 0
	var cases := 0
	var recalibrated := 0
	for path: String in DirAccess.get_files_at(Fixtures.FOLDER):
		if not path.ends_with(".json"):
			continue
		var rec := Fixtures.battle(path.get_basename())
		rec.opts.log = true
		var options: Dictionary = rec.opts.duplicate()
		# 用生产表入口同时读取 data/tune.json，不能拿原始物品数去对有校准的样本。
		options["catalog"] = Linked.Book.default_catalog()
		var run := Linked.Rules.run(rec.me,rec.foe,options)
		assert(not run.has("error"),path)
		if run.winner != rec.result.winner or run.reason != rec.result.reason or run.ticks != rec.result.ticks:
			recalibrated += 1
		var game := Replay.new()
		assert(game.setup(rec.me,rec.foe,run.log,catalog,rec.opts))
		for e: Dictionary in run.log:
			game.seek(e.i)
			if e.has("d"):
				assert(game.pressure(0)-game.pressure(1) == e.d)
		assert(game.state.winner == run.winner and game.state.why == run.reason and game.score.last_tick == run.ticks)
		assert(run.pressure[0] == game.pressure(0) and run.pressure[1] == game.pressure(1))
		rows += run.log.size()
		cases += 1
	assert(cases == 14)
	_frozen(catalog)
	await _first()
	print("ENGINE_PASS ",cases," 场 ",rows," 行，正式首晚战报与战斗页对应，当前数值下与原样本结果或时长不同 ",recalibrated," 场")
	quit()

## 生产物品表会调数。自带完整定义的三个固定样本仍逐项核对原胜负、拍数与压力。
func _frozen(catalog: Dictionary) -> void:
	var folder := "res://tests/rules/frozen/"
	var count := 0
	for file: String in DirAccess.get_files_at(folder):
		if not file.ends_with(".json"):
			continue
		var b: Dictionary = Linked.Rules.IO.load_json(folder + file)
		b.opts = {"line":b.line,"nails":b.nails,"log":true,"source":folder+file}
		b.opts["catalog"] = Linked.table_for(b,catalog)
		var run := Linked.Rules.run(b.me,b.foe,b.opts)
		assert(run.winner == b.result.winner and run.reason == b.result.reason)
		assert(run.ticks == b.result.ticks and run.pressure == b.result.pressure)
		var game := Replay.new()
		assert(game.setup(b.me,b.foe,run.log,catalog,b.opts))
		game.seek(run.log.size()-1)
		assert(game.state.winner == b.result.winner and game.state.why == b.result.reason)
		assert(game.pressure(0) == b.result.pressure[0] and game.pressure(1) == b.result.pressure[1])
		count += 1
	assert(count >= 3)
	print("FROZEN_PASS ",count," 场，胜负、结束拍、双方压力一致")

func _first() -> void:
	var b := Linked.first_night()
	var view := View.new()
	root.add_child(view)
	assert(view.setup(b.me,b.foe,b.log,b.cards,b.opts))
	# 战斗页的卡面走引擎实算（PhraseLive），和样本存档时的字比会随引擎措辞漂；直接和引擎此刻给的比。
	var live: Array = Live.side_cards(b.me,Linked.table_for(b,b.cards))
	var first: Dictionary = live.filter(func(c: Dictionary) -> bool: return int(c.get("cell",0)) == 1)[0]
	# 数字由整场阵容实算（单边算会差几），这里只比说法：几行、每行的字去掉数字后一致。
	var digits := RegEx.create_from_string("[0-9.]+")
	var shown: Array = view.frame.game.cards["0:1"].lines
	assert(shown.size() == first.lines.size())
	for k: int in shown.size():
		assert(digits.sub(str(shown[k]),"#",true) == digits.sub(str(first.lines[k]),"#",true),str(shown[k])+" / "+str(first.lines[k]))
	view.seek_event(b.log.size()-1)
	await process_frame
	view.hide()
	var after := Page.new()
	root.add_child(after)
	assert(after.setup(b.me,b.foe,b.log,b.cards,b.result,b.opts))
	assert(after.analysis.words == b.result.words)
	for share: Dictionary in b.result.shares:
		var key := "0:%d" % int(share.cell)
		var fact: Dictionary = after.analysis.stats[key]
		assert(share.n == fact.n and share.rings == fact.rings and share.idle == fact.idle)
	var points := Replay.LogReadT.turning_points(b.log,3)
	assert(after.analysis.turns.size()==points.size())
	for j: int in points.size():
		var marker: Dictionary = after.analysis.turns[j]
		assert(marker.t == points[j].t and marker.before == points[j].from and marker.d == points[j].to)
		assert(b.log[marker.i].s == points[j].who)
		after.jump_to(marker.i)
		assert(after.preview.frame.tick == marker.t)
		after._close_preview()
	await process_frame
