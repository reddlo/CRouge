extends SceneTree
## 真实战报用 RunFlow 另测。这里把封顶、抵消、旧文案和开场提前量分别固定下来。
const Page := preload("res://src/view/battle/battle_view.gd")
const After := preload("res://src/view/battle/after_view.gd")
const F := preload("res://tests/view/battle/fixtures.gd")
var failures := PackedStringArray()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_levers()
	_depth()
	_summary()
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
	check("对方" in words and ("内侧" in words or "中间" in words) and "远一段" not in words,"8 横幅没说清哪段 "+words)
	if game.has_method("lever_note"):
		var tag: Dictionary = game.call("lever_note","1/1/1",3.0)
		check(tag.title=="对面近段当中段算" and tag.side==1 and tag.time=="整场","8 对面获利和整场")
		page.seek_event(4)
		tag = game.call("lever_note","1/1/0",4.0)
		check(tag.side==0 and tag.time=="8.0秒" and "不算" in tag.title,"8 对面被压近时我获利")
		page.seek_event(5)
		check(game.pressure(1)==80 and game.call("factor","1/1")=="×1+35","18 两道牌子、气与分量上限")
		page.seek_event(6)
		check(game.pressure(1)==90 and game.call("factor","1/1")=="×2","18 到期撤短臂")
		page.seek_event(2)
		check(game.call("factor","1/1")=="×1","18 回拖还原")
	else:
		check(false,"8 牌子没有受益人")
	var after := After.new()
	assert(after.setup(b.me,b.foe,b.log,F.items(),b.result,b.opts))
	check(after.section.has_method("segment_label") and "×2" in str(after.section.call("segment_label",2)),"18 切面只标原倍数")
	after.free()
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
			check("　要装 4 桶" in label and label.length() > 6 and "5 桶" not in label,"13 开场没写清要装 4 桶的来由 "+label)
		page.seek_event(3)
		check("5 桶" in str(game.call("goal",1)) and "4 桶" in str(game.call("goal",0)),"13 单边加深")
	else:
		check(false,"13 斗上没有开场的瓢数和来由")
	page.free()

func _summary() -> void:
	var b := F.extra()
	var a := After.Analysis.new()
	assert(a.setup(b.me,b.foe,b.log,F.items(),b.result,b.opts))
	var old := "没有滚蛋也赢，第 27.9 秒。"
	var loss := "差在压力上，收场我少 86。可以改一处再压一次，不算数。"
	var r := {"words":[loss,"你在第 31.9 秒舀满三瓢。","这句可以让位。",old]}
	var data := {"name":"滚蛋","cell":1,"winner_before":0,"winner_after":0,"ticks_before":319,"ticks_after":279}
	r.without = data
	a.can_retry = false
	a._summary(r)
	check("可以改" not in str(a.words) and "我少 86" in str(a.words),"15 禁用还在提示重压")
	check("拿掉滚蛋，反而早四秒赢" in str(a.words) and old not in a.words,"19 早赢")
	data.ticks_after = 339
	a._summary(r)
	check("没有滚蛋，要晚两秒才赢" in str(a.words),"19 晚赢")
	data.ticks_after = 319
	a._summary(r)
	check("滚蛋" not in str(a.words),"19 没差别")
	data.merge({"name":"门板","winner_after":1,"ticks_after":149},true)
	r.words = [loss,"第一晚","第三句","没有门板，你会在第 14.9 秒输。"]
	a.can_retry = true
	a._summary(r)
	check("没有门板，我会在第 14.9 秒输" in str(a.words) and "可以改" in str(a.words),"保护翻盘与可重压")
