extends SceneTree
## 真实战报用 RunFlow 另测。这里把封顶、抵消、旧文案和开场提前量分别固定下来。
const Page := preload("res://src/view/battle/battle_view.gd")
const F := preload("res://tests/view/battle/fixtures.gd")
var failures := PackedStringArray()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_levers()
	_depth()
	if failures:
		print("BOARDS_FAIL ",failures)
	else:
		print("BOARDS_PASS 归属与受益、临时倍率及封顶、开场格数、不可重压、早晚与翻盘")
	quit(int(not failures.is_empty()))

func check(ok: bool, why: String) -> void:
	if not ok:
		failures.append(why)

func _levers() -> void:
	var b := F.extra()
	b.log.resize(2)
	F._add(b.log,1,"落","1:3","1/1/方",50,{},-50)
	F._add(b.log,3,"臂","1:3","1/1",60,{"up":1,"until":3868},-100)
	F._add(b.log,4,"臂","0:8","1/1",10,{"up":0,"until":84},-90)
	F._add(b.log,6,"落","1:3","1/1/气",5,{},-80)
	F._add(b.log,9,"臂","板","1/1",0,{"up":0,"until":0},-90)
	F._add(b.log,20,"完","板","",1,{"why":"雨停"})
	var page := Page.new()
	root.add_child(page)
	assert(page.setup(b.me,b.foe,b.log,F.items(),b.opts))
	page.seek_event(3)
	var game := page.replay
	var words := Page.HUD.action(page.frame,b.log[3])
	# 15：横幅用引擎的说法，段名写内侧、中间、外侧
	check("their" in words and ("inner" in words or "middle" in words) and "远一段" not in words,"8 横幅没说清哪段 "+words)
	if game.has_method("lever_note"):
		var tag: Dictionary = game.call("lever_note","1/1/1",3.0)
		check(tag.title=="Inner multiplier +1" and tag.side==1 and tag.time=="All fight","8 对面获利和整场")
		page.seek_event(4)
		tag = game.call("lever_note","1/1/0",4.0)
		check(tag.side==0 and tag.time=="8.0s" and "no weight" in tag.title,"8 对面被压近时我获利")
		page.seek_event(5)
		check(game.pressure(1)==80 and game.call("factor","1/1")=="×1+35","18 两道牌子、气与分量上限")
		page.seek_event(6)
		check(game.pressure(1)==90 and game.call("factor","1/1")=="×2","18 到期撤短臂")
		page.seek_event(2)
		check(game.call("factor","1/1")=="×1","18 回拖还原")
	else:
		check(false,"8 牌子没有受益人")
	page.free()

func _depth() -> void:
	var b := F.extra()
	b.log.resize(2)
	b.me.items[0].id = "douyanban"
	b.log[0].o = "douyanban"
	F._add(b.log,0,"加","0:8","垫子",1,{"how":"加深","need0":4,"need1":4})
	F._add(b.log,80,"加","0:8","垫子",1,{"how":"加深","need0":4,"need1":5})
	F._add(b.log,90,"完","板","",1,{"why":"雨停"})
	var page := Page.new()
	assert(page.setup(b.me,b.foe,b.log,F.items(),b.opts))
	var game := page.replay
	assert(game.need==[3,3])
	if game.has_method("goal"):
		for side: int in 2:
			var label := str(game.call("goal",side))
			check("  Goal: 4 buckets" in label and label.length() > 6 and "5 buckets" not in label,"13 开场没写清要装 4 桶的来由 "+label)
		page.seek_event(3)
		check("5 buckets" in str(game.call("goal",1)) and "4 buckets" in str(game.call("goal",0)),"13 单边加深")
	else:
		check(false,"13 斗上没有开场的瓢数和来由")
	page.free()

