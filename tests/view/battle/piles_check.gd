extends SceneTree
const View := preload("res://src/view/battle/battle_view.gd")
const Blocks := preload("res://src/view/battle/block_print.gd")
const F := preload("res://tests/view/battle/fixtures.gd")
var errors := PackedStringArray()

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		errors.append(what)

func _run() -> void:
	var page := View.new()
	root.add_child(page)
	var b := F.extra()
	assert(page.setup(b.me,b.foe,b.log,F.items(),b.opts))
	_front(page.frame)
	_labels(page.frame)
	page.free()
	if errors:
		print("PILE_FAIL ",errors)
	else:
		print("PILE_PASS 对面按开口、一二三格，双色双形、分量常驻、仅前三、气、跨垫、Alt 与同重")
	quit(int(not errors.is_empty()))

func _front(f: View.Frame) -> void:
	if not f.has_method("opposite"):
		check(false,"缺正对面框")
		return
	var original := f.game.cards
	f.game.cards = {"a":{"cell":1,"cells":2,"side":0},"b":{"cell":3,"cells":3,"side":0},
		"c":{"cell":6,"cells":1,"side":0},"x":{"cell":1,"cells":1,"side":1},
		"y":{"cell":2,"cells":1,"side":1},"z":{"cell":3,"cells":3,"side":1}}
	check(f.call("opposite","a")=="x","二格先看靠里")
	f.game.cards.erase("x")
	check(f.call("opposite","a")=="y","二格里空再看外")
	check(f.call("opposite","y")=="a","一格对面被大件盖住")
	check(f.call("opposite","b")=="z","三格开口正对中间")
	f.game.cards.z.cells = 1
	check(f.call("opposite","b")=="" and f.call("opposite","c")=="","三格边缘和空位不能错框")
	f.game.cards = original

func _labels(f: View.Frame) -> void:
	var block: Script = Blocks
	if not block.has_method("labels") or not block.has_method("ticket"):
		check(false,"缺敌我形状与分量常驻")
		return
	check(block.call("ticket",0)!=block.call("ticket",1),"敌我不能只用颜色")
	f.state.weights = {"0/1/方":13,"0/2/圆":5,"1/2/气":15,"1/3/软":97}
	var rows := _measure(f,block)
	check(rows.size()==4 and rows[0].key=="1/3/软" and rows[0].weight==97,"空处能标四堆")
	f.state.weights["0/1/方"] = 97
	rows = _measure(f,block)
	check(not rows[0].best,"并列时不能标唯一最重")
	f.state.weights = {"1/2/方":485,"1/2/圆":1140,"1/2/软":698,"0/1/圆":1000,"0/3/圆":550,"0/3/软":530}
	rows = _measure(f,block)
	check(rows.size()==3 and rows[0].weight==1140 and rows[1].weight==1000 and rows[2].weight==698,"挤时只看最重三堆")
	f.alt = true
	rows = _measure(f,block)
	check(rows.size()==6,"Alt 要能看全")
	for j: int in rows.size():
		var r: Dictionary = rows[j]
		check(r.side==int(r.key[0]),"按所在半边判归属")
		for i: int in j:
			check(not r.box.intersects(rows[i].box),"标签相撞")
	f.alt = false
	f.hover = "0/3/软"
	rows = _measure(f,block)
	check(rows.any(func(r: Dictionary) -> bool:return r.key==f.hover),"指到小堆能查分量")
	f.hover = ""
	f.state.weights = {"1/1/方":80}
	f.kind = "移"
	f.event = {"n":30,"o":"1/1/方","x":{"to":"0/1/方"}}
	f.index = f.score.steps[0]
	f.sec = f.score.hits[f.index]-0.1
	rows = _measure(f,block)
	check(rows.size()==1 and rows[0].weight==50 and rows[0].side==1,"飞起后余量")
	f.kind = ""
	f.state.weights = {"1/1/方":50,"0/1/方":30}
	rows = _measure(f,block)
	check(rows.size()==2 and rows[1].weight==30 and rows[1].side==0,"过垫子换归属")

func _measure(f: View.Frame, block: Script) -> Array:
	f._arrange_piles()
	return block.call("labels",f)
