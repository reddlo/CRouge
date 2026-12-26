extends RefCounted

const FOLDER := "res://tests/fixtures/battles/"
const CATALOG := "res://data/items/"

static func read(path: String) -> Variant:
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK:
		push_error("%s 第%d行 %s" % [path,parser.get_error_line(),parser.get_error_message()])
		return null
	return parser.data

static func battle(name: String) -> Dictionary:
	var b: Dictionary = read(FOLDER + name + ".json")
	b.opts = {"line":int(b.line), "nails":int(b.nails), "source":name+".json"}
	return b

static func items() -> Dictionary:
	var out := {}
	for file: String in DirAccess.get_files_at(CATALOG):
		if file.ends_with(".json"):
			for entry: Dictionary in read(CATALOG + file):
				out[entry.id] = entry
	# 这批样本为两格笸箩、一格吹牛皮。物品线后来给同编号换了格数，按开场记录的尺寸选卡。
	for entry: Dictionary in read("res://tests/view/battle/sample_cards.json"):
		if entry.id not in out or int(out[entry.id].cells) != int(entry.cells):
			out[entry.id] = entry
	return out

## 固定的「钉」「减 / 推」和雨停平局。只用于视图测试，不作规则依据。
static func extra() -> Dictionary:
	var rows: Array = []
	_add(rows,0,"开场","0:8","gundan",1,{"cells":1})
	_add(rows,0,"开场","1:3","tuidan",0,{"cells":1})
	_add(rows,14,"落","0:8","0/3/圆",90,{"nail":8},270)
	_add(rows,20,"钉","0:8","0/3/圆",25,{},270)
	_add(rows,30,"减","1:3","0/3/圆",57,{"how":"推"},99)
	_add(rows,31,"减","1:3","0/3/圆",11,{"how":"敲"},66)
	_add(rows,40,"落","1:3","1/1/方",66,{},0)
	_add(rows,41,"压","板","",0,{"me":66,"foe":66,"line":400})
	_add(rows,400,"完","板","",-1,{"why":"雨停"})
	return {"me":{"items":[{"id":"gundan","cell":8,"tier":1,"uid":42}]},
		"foe":{"items":[{"id":"tuidan","cell":3,"tier":0,"name":"推杆"}]},
		"log":rows,"opts":{"line":400,"source":"extra/钉和推","autoplay":false},
		"result":{"winner":-1,"reason":"雨停","ticks":400,"can_retry":false}}

static func _add(book: Array, t: int, k: String, s: String, o: String, n: int, x: Dictionary,
		diff: int = -100000) -> void:
	var e := {"i":book.size(),"t":t,"k":k,"s":s,"o":o,"n":n,"c":-1,"ch":0,"lv":0,"x":x}
	if diff != -100000:
		e.d = diff
	book.append(e)
