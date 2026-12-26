extends SceneTree
const Fixtures := preload("res://tests/view/battle/fixtures.gd")
const Linked := preload("res://tests/view/battle/integration.gd")
const Replay := preload("res://src/view/battle/battle_replay.gd")
const Page := preload("res://src/view/battle/after_view.gd")
const View := preload("res://src/view/battle/battle_view.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var catalog := Fixtures.items()
	var rows := 0
	var cases := 0
	for path: String in DirAccess.get_files_at(Fixtures.FOLDER):
		if not path.ends_with(".json"):
			continue
		var rec := Fixtures.battle(path.get_basename())
		rec.opts.log = true
		var run := Linked.Rules.run(rec.me,rec.foe,rec.opts)
		assert(run.winner == rec.result.winner and run.reason == rec.result.reason)
		var game := Replay.new()
		assert(game.setup(rec.me,rec.foe,run.log,catalog,rec.opts))
		for e: Dictionary in run.log:
			game.seek(e.i)
			if e.has("d"):
				assert(game.pressure(0)-game.pressure(1) == e.d)
		assert(game.state.winner == rec.result.winner)
		assert(run.pressure[0] == game.pressure(0) and run.pressure[1] == game.pressure(1))
		rows += run.log.size()
		cases += 1
	assert(cases == 14)
	await _first()
	print("ENGINE_PASS ",cases," 场 ",rows," 行，正式首晚战报与战斗页对应")
	quit()

func _first() -> void:
	var b := Linked.first_night()
	var view := View.new()
	root.add_child(view)
	assert(view.setup(b.me,b.foe,b.log,b.cards,b.opts))
	assert(view.frame.game.cards["0:1"].lines[0].do == b.cards["0:1"].lines[0].do)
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
		assert(share.idlest == (after.analysis.quiet[0] == key))
	for j: int in b.result.turns.size():
		var marker: Dictionary = after.analysis.turns[j]
		assert(marker.t == b.result.turns[j].t and marker.word == b.result.turns[j].text)
		after.jump_to(marker.i)
		assert(after.preview.frame.tick == marker.t)
		after._close_preview()
	await process_frame
