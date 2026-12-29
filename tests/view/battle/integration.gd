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
	var battle: Dictionary = Rules.IO.load_json("res://tests/view/battle/first_night.json")
	var b: Dictionary = battle.body
	var result: Dictionary = battle.result
	var catalog: Dictionary = battle.items
	for card: Dictionary in battle.shelf:
		catalog["0:%d" % int(card.cell)] = card
	var cfg: Dictionary = b.opts.duplicate()
	cfg["catalog"] = table_for(b,catalog)
	var run := Rules.run(b.me,b.foe,cfg)
	assert(run.winner == result.winner and run.ticks == result.ticks and run.pressure == result.pressure,
		"首晚日志和战报不一致  %d %d  实际 %d %d" % [int(result.winner),int(result.ticks),run.winner,run.ticks])
	b["cards"] = catalog
	b["result"] = result
	b["log"] = run.log
	b.opts.autoplay = false
	return b

## 两边各六块木头，两片并排在同一段。闷壶会从正对面抽水给外邻。
static func planks(packed: bool = false) -> Dictionary:
	var items := Fixtures.items()
	var data := {"me":{"items":[{"id":"menhu","tier":0,"cell":1},{"id":"xintoushi","tier":0,"cell":2}]},
		"foe":{"items":[{"id":"xintoushi","tier":0,"cell":1}]},
		"opts":{"line":950,"log":true,"end_tick":80,"source":"双层板材"}}
	var names := ["Bamboo","Teak","Larch","Willow","Birch","Red Maple"]
	for side: Dictionary in [data.me,data.foe]:
		if packed:
			side.items = []
			for cell: int in range(1,10):
				side.items.append({"id":"gundan","tier":0,"cell":cell})
		side.planks = []
		for i: int in names.size():
			var action := {"a":"fall","shape":"方" if i%2 == 0 else "圆","v":i+5}
			var piece := {"id":"wood%d" % i,"name":names[i],"cells":1,"secs":1,"rain":"none",
				"text":"Every 2s: drop a %d %s. Once per fight." % [int(action.v),"block" if action.shape == "方" else "ball"],
				"abil":[{"on":"tick2","max":1,"do":[action]}]}
			side.planks.append({"id":piece.id,"seg":(i>>1)+1,"tier":0,"def":piece})
	var cfg: Dictionary = data.opts.duplicate()
	cfg.catalog = table_for(data,items)
	var result := Rules.run(data.me,data.foe,cfg)
	assert(not result.has("error"))
	data.merge({"log":result.log,"result":result,"cards":items})
	return data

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

## 第八晚满板：day8-0 两边各铺三块板材、封口板三根钉，交给正式引擎重算。块、气、钉、压牌会同时出现。
static func full_night(cards: Dictionary) -> Dictionary:
	const Planks := preload("res://src/systems/planks.gd")
	const Data := preload("res://src/systems/sys_data.gd")
	var b := Fixtures.battle("day8-0")
	var db := Data.db()
	b.me["planks"] = Planks.lay([{"id":"dingban","seg":1},{"id":"qingban","seg":2},{"id":"buban","seg":3}],8,db)
	b.foe["planks"] = Planks.lay([{"id":"chaoban","seg":1},{"id":"gangban","seg":2},{"id":"zhuaban","seg":3}],8,db)
	var cfg: Dictionary = b.opts.duplicate()
	cfg.nails = 3
	cfg.log = true
	cfg.catalog = table_for(b,cards)
	var result := Rules.run(b.me,b.foe,cfg)
	assert(not result.has("error"),str(result.get("error","")))
	cfg.erase("catalog")
	cfg.autoplay = false
	cfg.source = "day8-0 加板材和钉"
	return {"me":b.me,"foe":b.foe,"log":result.log,"cards":cards,"opts":cfg}
