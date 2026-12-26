extends SceneTree
## 分批取规则线的随机阵容，在独立测试中从正式日志还原每一笔压力差。
const Linked := preload("res://tests/view/battle/integration.gd")
const Replay := preload("res://src/view/battle/battle_replay.gd")
const Fixtures := preload("res://tests/view/battle/fixtures.gd")
var bad: int = 0
var long_cases: Array[int] = []
var longest: float = 0.0
var top: int = -1
var rows: int = 0
var catalog: Dictionary = {}
var book: Linked.Book
var no_log: int = 0

func _initialize() -> void:
	var dataset: Dictionary = Fixtures.read("res://tests/rules/cross_cases.json")
	var cases: Array = dataset.cases
	var args := OS.get_cmdline_user_args()
	var start := int(args[0]) if args.size() else 0
	var count := int(args[1]) if args.size() >= 2 else 400
	var stop := mini(cases.size(),start+count)
	catalog = Fixtures.items()
	book = Linked.Book.new(Linked.Rules.IO.norm(catalog.values()),
		Linked.Rules.IO.load_json("res://data/prices.json"),
		Linked.Rules.IO.load_json("res://data/rules.json"),"data/items")
	for i: int in range(start,stop):
		_check(i,cases[i])
	print("STRESS [",start,",",stop,") 未生成日志 ",no_log," 场，",rows," 行，压力或胜负差错 ",bad,"，最长 ×",
		snappedf(longest,0.0001)," #",top,"，超时 ",long_cases.size()," ",long_cases.slice(0,12))
	quit(1 if no_log or bad or long_cases or stop <= start else 0)

## 随机题会比物品表晚一版。缺定义的题明确报文件和下标，不能把空日志当作压力复算错误。
func _missing(b: Dictionary) -> String:
	for side: Dictionary in [b.me,b.foe]:
		for item: Dictionary in side.items:
			for card: Dictionary in [item,item.get("inner",{})]:
				if card.is_empty() or card.get("def") is Dictionary or card.id in book.items:
					continue
				if card.id not in catalog:
					return "data/items 缺 " + str(card.id)
				return Linked.Book.check_item(Linked.Rules.IO.norm(catalog[card.id]),"data/items")
	return ""

func _check(i: int, b: Dictionary) -> void:
	var options: Dictionary = b.opts.duplicate()
	options.log = true
	options.source = "cross_cases.json #%d" % i
	var problem := _missing(b)
	if problem:
		printerr(options.source," ",problem)
		no_log += 1
		return
	options.catalog = book
	var result := Linked.Rules.run(b.me,b.foe,options)
	if result.has("error"):
		printerr(options.source," ",result.error)
		no_log += 1
		return
	options.erase("catalog")
	var game := Replay.new()
	if not game.setup(b.me,b.foe,result.log,catalog,options):
		bad += 1
		return
	var ratio := game.score.duration*10.0/game.score.last_tick
	if ratio > longest:
		longest = ratio
		top = i
	if ratio > 1.60001:
		long_cases.append(i)
		var counts := {}
		for event: Dictionary in result.log:
			counts[event.k] = int(counts.get(event.k,0))+1
		print("超时 #",i," 总拍 ",result.ticks," 时长 ",game.score.duration," 动作 ",counts)
	for e: Dictionary in result.log:
		rows += 1
		if not e.has("d"):
			continue
		game.seek(e.i)
		if game.pressure(0)-game.pressure(1) != e.d:
			print("压力差错 ",i,"#",e.i," ",e.k)
			bad += 1
			return
	game.seek(result.log.size()-1)
	if game.state.winner != result.winner or game.state.why != result.reason:
		bad += 1
