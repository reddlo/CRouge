extends RefCounted
## 专门检验正式规则入口和一局视图的对接，画面成品本身不调用规则或读数据目录。
const Rules := preload("res://src/rules/battle.gd")
const Fixtures := preload("res://tests/view/battle/fixtures.gd")

static func first_night() -> Dictionary:
	var battle: Dictionary = Fixtures.read("res://tests/fixtures/views/battle.json")
	var b: Dictionary = battle.body
	var result: Dictionary = Fixtures.read("res://tests/fixtures/views/result.json")
	var catalog := Fixtures.items()
	for card: Dictionary in battle.shelf.items:
		catalog["0:%d" % int(card.cell)] = card
	var run := Rules.run(b.me,b.foe,b.opts)
	assert(run.winner == result.body.winner and run.ticks == result.body.ticks)
	b["cards"] = catalog
	b["result"] = result.body
	b["log"] = run.log
	b.opts.autoplay = false
	return b
