extends RefCounted
## 专门检验正式规则入口和一局视图的对接，画面成品本身不调用规则或读数据目录。
const Rules := preload("res://src/rules/battle.gd")
const Book := preload("res://src/rules/catalog.gd")
const Fixtures := preload("res://tests/view/battle/fixtures.gd")

## 只用本题阵容的物品。自带 def 的规则题也照原样送入 Battle.run，不重算或改写定义。
static func _book(cards: Array, source: String) -> Book:
	var prices: Dictionary = Rules.IO.load_json("res://data/prices.json")
	var rules: Dictionary = Rules.IO.load_json("res://data/rules.json")
	var book := Book.new(Rules.IO.norm(cards),prices,rules,source)
	assert(book.errors.is_empty(),str(book.errors))
	return book

static func table_for(b: Dictionary, catalog: Dictionary) -> Book:
	var required := {}
	for side: Dictionary in [b.me,b.foe]:
		for item: Dictionary in side.items:
			if not item.get("def") is Dictionary:
				required[item.id] = catalog[item.id]
			if item.get("inner") is Dictionary:
				required[item.inner.id] = catalog[item.inner.id]
	return _book(required.values(),str(b.opts.get("source","battle.json")))

static func first_night() -> Dictionary:
	var battle: Dictionary = Fixtures.read("res://tests/fixtures/views/battle.json")
	var b: Dictionary = battle.body
	var result: Dictionary = Fixtures.read("res://tests/fixtures/views/result.json")
	# 与 views/result.json 同批的五件定义。物品线的数值仍在迭代，旧战报不能配新数值的日志。
	var catalog := {}
	for entry: Dictionary in Rules.IO.load_json("res://tests/view/battle/first_night.json"):
		catalog[entry.id] = entry
	for card: Dictionary in battle.shelf.items:
		catalog["0:%d" % int(card.cell)] = card
	var cfg: Dictionary = b.opts.duplicate()
	cfg["catalog"] = table_for(b,catalog)
	var run := Rules.run(b.me,b.foe,cfg)
	assert(run.winner == result.body.winner and run.ticks == result.body.ticks,
		"首晚日志和战报不一致  %d %d  实际 %d %d" % [int(result.body.winner),int(result.body.ticks),run.winner,run.ticks])
	b["cards"] = catalog
	b["result"] = result.body
	b["log"] = run.log
	b.opts.autoplay = false
	return b

## 细则第 21 节的固定题。把阵容和定义交给正式引擎，避免随机样本换版后漏测断、抢等事件。
static func quiz(number: int) -> Dictionary:
	var q: Dictionary = Rules.IO.load_json("res://tests/fixtures/quiz.json").quiz[number-1]
	assert(int(q.no) == number)
	var cards := {}
	for item: Dictionary in q.items:
		var full := {"tags":"","secs":1}
		full.merge(item,true)
		cards[item.id] = full
	var book := _book(cards.values(),"quiz.json")
	var cfg := {"line":int(q.line),"nails":int(q.get("nails",0)),"log":true,
		"catalog":book,"end_tick":mini(int(q.until),int(book.rules.end_tick))}
	var result := Rules.run(q.me,q.foe,cfg)
	assert(not result.has("error"))
	cfg.erase("catalog")
	cfg["autoplay"] = false
	cfg["source"] = "quiz.json 第 %d 题" % number
	return {"me":q.me,"foe":q.foe,"cards":cards,"opts":cfg,"log":result.log,"result":result}
