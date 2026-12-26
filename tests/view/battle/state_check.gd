extends SceneTree
## 逐条对照审查题。短日志只负责把一种成因钉死，实战入口另见 flow_check.gd。
const View := preload("res://src/view/battle/battle_view.gd")
const After := preload("res://src/view/battle/after_view.gd")
const Replay := preload("res://src/view/battle/battle_replay.gd")
const Frame := preload("res://src/view/battle/battle_frame.gd")
const HUD := preload("res://src/view/battle/battle_hud.gd")
const FX := preload("res://src/view/battle/battle_effects.gd")
const Detail := preload("res://src/view/common/item_card.gd")
const Copy := preload("res://src/view/common/card_copy.gd")
const Cut := preload("res://src/view/common/cut_theme.gd")
const F := preload("res://tests/view/battle/fixtures.gd")
var cards: Dictionary
var errors: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	cards = F.items()
	_depth()
	_changes()
	_transfer()
	_words()
	_early()
	_roll()
	if errors.is_empty():
		print("STATE_PASS 斗沿板、五处、递送、用词、抢声与关动效预告")
	quit(int(not errors.is_empty()))

func _expect(ok: bool, what: String) -> void:
	if not ok:
		errors.append(what)
		print("失败 ",what)

func _scene() -> Dictionary:
	var b := F.extra()
	b.log.resize(2)
	b.opts.count_from = 60
	return b

func _game(b: Dictionary) -> Replay:
	var game := Replay.new()
	if b.log.back().k != "完":
		F._add(b.log,400,"完","板","",1,{"why":"雨停"})
	assert(game.setup(b.me,b.foe,b.log,cards,b.opts))
	return game

func _depth() -> void:
	var b := _scene()
	b.opts.calls_need = [4,5]
	F._add(b.log,0,"加","0:8","垫子",1,{"how":"加深","need0":3,"need1":4})
	F._add(b.log,4,"加","1:3","垫子",1,{"how":"加深","need0":4,"need1":5})
	F._add(b.log,6,"加","0:8","垫子",1,{"how":"加深","need0":4,"need1":5})
	F._add(b.log,70,"落","1:3","1/2/方",500,{},-1000)
	F._add(b.log,70,"沾","板","1",0,{})
	for n: int in range(1,6):
		F._add(b.log,69+n*10,"声","垫子","1",n,{})
	F._add(b.log,119,"完","板","",1,{"why":"数满"})
	var game := _game(b)
	var f := Frame.new()
	f.setup(game,{})
	f.sample(game.score.hits[9]+0.001)
	_expect(game.need==[4,5] and "还差 2 瓢" in HUD.standing(f),"2 第三瓢仍需两瓢 "+HUD.standing(f))
	game.seek(11)
	_expect(is_equal_approx(game.bucket_at(1,119),5),"2 第五瓢没画全")
	game.seek(2)
	_expect(game.need==[3,4],"2 单边加深随回拖恢复")
	game.seek(1)
	_expect(game.need==[3,3],"2 动作前不能预知最终值")
	b.log.resize(3)
	b.log[2].x = {"how":"加深"}
	b.opts.calls_need = [3,4]
	_expect(_game(b).need==[3,4],"2 旧日志要用最终格数")
	var report := After.Analysis.new()
	b.opts.erase("calls_need")
	assert(report.setup(b.me,b.foe,b.log,cards,{"calls_need":[3,4]},b.opts))
	_expect(report.game.need==[3,4],"2 战后沿用结果格数")

func _changes() -> void:
	var b := _scene()
	var mine := {"id":"gundan","cell":8,"patched":{"mouth":"换口","lining":"新衬","bottom":"换底"},
		"dents":[{"id":"yan","name":"沿","text":"留住圆块"}],"belly":{"kind":"托付","name":"欠条","left":2}}
	var theirs := {"id":"tuidan","cell":3,"patched":{"mouth":"布口"},"dents":[],"belly":{"kind":"空"}}
	b.opts.me_cards = [mine]
	b.opts.foe_cards = [theirs]
	b.me.items[0].dents = []
	var prior := cards.duplicate(true)
	var game := _game(b)
	var slots := Copy.slots(game.cards["0:8"],0)
	_expect(slots[0]=="换口" and slots[1]=="新衬" and "欠条" in slots[2] and slots[3]=="换底" and "沿" in slots[4],
		"3 我的冻结五处 "+str(slots))
	_expect(Copy.slots(game.cards["1:3"],0)[0]=="布口","3 对面冻结卡片")
	_expect(cards==prior,"3 不能把本局卡片写回目录")
	var page := After.new()
	root.add_child(page)
	var result := {"me_cards":[mine],"foe_cards":[theirs]}
	assert(page.setup(b.me,b.foe,b.log,cards,result,{}))
	page.jump_to(1)
	_expect("欠条" in Copy.slots(page.preview.replay.cards["0:8"],0)[2],"3 旧页面重放丢托付")
	page.free()
	b.opts = {"shelf_cards":[mine]}
	game = _game(b)
	_expect("欠条" in Copy.slots(game.cards["0:8"],0)[2],"3 旧外壳的 shelf_cards")
	var tip := Detail.new()
	tip.setup(game.cards["1:3"])
	_expect(tip.has_method("slot_text") and tip.call("slot_text",4)=="看不到","3 缺卡不能断言没有")
	tip.free()

func _transfer() -> void:
	var b := _scene()
	F._add(b.log,10,"攒","0:8","0:8",80,{"total":80})
	F._add(b.log,20,"攒","0:8","1:3",73,{"how":"递","total":73,"left":7,"from":"0:8"})
	F._add(b.log,21,"攒","0:8","0:8",33,{"how":"递","total":40,"left":40,"from":"1:3"})
	F._add(b.log,30,"攒","0:8","1:3",40,{"how":"递","total":80,"left":0})
	var game := _game(b)
	var f := Frame.new()
	f.setup(game,{})
	game.seek(3)
	_expect(game.state.belly=={"0:8":7,"1:3":73} and "给了" in HUD.action(f,b.log[3]),"5 送出后两头余量和递给")
	game.seek(4)
	_expect(game.state.belly=={"0:8":40,"1:3":40} and ("给了" in HUD.action(f,b.log[4]) or "收" in HUD.action(f,b.log[4])),"5 反向收进时扣真正给方")
	game.seek(5)
	_expect(game.state.belly=={"0:8":0,"1:3":80},"5 旧版无 from 的包袱")
	game.seek(2)
	_expect(game.state.belly=={"0:8":80},"5 回拖还原")

func _words() -> void:
	var b := _scene()
	b.me.items[0].inner = {"id":"danzhu","tier":1}
	var game := _game(b)
	var f := Frame.new()
	f.setup(game,{})
	for row: Array in [["按住","1/2",20,"对方中段"],["百分比","0:8",-7,"-7%"],
			["滚的计时","板",20,"滚"],["滚的计时","板",0,"滚"],["加深","垫子",1,"瓢"],["撑着","垫子",15,"%"]]:
		var e := {"k":"加","s":"0:8","o":row[1],"n":row[2],"x":{"how":row[0]}}
		var sentence := HUD.action(f,e)
		if row[0]=="按住":
			_expect("秒" in sentence and "20" not in sentence,"6 按住按秒显示")
		for raw: String in ["1/2","+-","滚的计时","百分比","垫子"]:
			_expect(raw not in sentence+FX._brief(e),"6 露出编号或内部说法 "+sentence+" / "+FX._brief(e))
		_expect(row[3] in sentence,"6 说清动作 "+sentence)
	var preview := Replay.new()
	assert(preview.setup(b.me,b.foe,b.log,game.cards,b.opts))
	_expect("弹珠" in str(preview.cards["0:8"].belly.name),"6 战后套件显示 "+preview.cards["0:8"].belly.name)
	assert(preview.setup(b.me,b.foe,b.log,{},b.opts))
	_expect(preview.cards["0:8"].belly.name=="一件东西","6 未知套件不能露出 id")

func _early() -> void:
	var b := _scene()
	b.me.items[0].free_call = 10
	b.me.items.append({"cell":1,"tier":1,"id":"gundan","free_call":2})
	b.foe.items[0].free_call = 4
	F._add(b.log,21,"沾","板","0",0,{})
	F._add(b.log,29,"离","板","0",0,{})
	F._add(b.log,58,"沾","板","0",0,{})
	F._add(b.log,61,"声","垫子","0",1,{})
	F._add(b.log,64,"断","1:3","0",2,{"left":11})
	F._add(b.log,66,"离","板","0",1,{})
	F._add(b.log,67,"沾","板","0",0,{})
	F._add(b.log,68,"离","板","0",0,{})
	F._add(b.log,68,"沾","板","1",0,{})
	for t: int in range(69,103):
		F._add(b.log,t,"压","板","",0,{"me":1,"foe":401,"line":400})
	var game := _game(b)
	game.seek(4)
	_expect(game.bucket_at(0,60)==0,"8 水浅时不能消费抢声")
	game.seek(5)
	_expect(is_equal_approx(game.bucket_at(0,61),1.1) and is_equal_approx(game.bucket_at(0,63),1.3),"8 过计数线用最大值")
	game.seek(6)
	_expect(is_equal_approx(game.bucket_at(0,64),1.1),"8 断后不能又加")
	game.seek(8)
	_expect(is_equal_approx(game.bucket_at(0,67),0.1),"8 二次沾水不能又加")
	game.seek(40)
	game.seek(10)
	_expect(is_equal_approx(game.bucket_at(1,68),0.5),"8 两边各自记一次")
	game.seek(4)
	_expect(is_equal_approx(game.bucket_at(0,61),1.1),"8 无新日志跨过计数线仍要显示")
	game.seek(30)
	_expect(game.state.get("free_used",[])==[true,true],"8 缺少抢声快照")

func _roll() -> void:
	var b := F.battle("day5-0")
	var game := _game(b)
	var f := Frame.new()
	f.setup(game,{})
	var before := Cut.motion
	var tested := false
	for i: int in f._rolls:
		var obj: String = b.log[i].o
		Cut.motion = 2
		f.sample(game.score.starts[i]-0.25)
		if absf(f.angle)<0.001 or obj not in f.piles:
			continue
		for motion: int in [0,1,2]:
			Cut.motion = motion
			f.sample(game.score.starts[i]-0.25)
			_expect(absf(f.tilt.get(obj,0))>=0.15,"10 滚前半秒歪角过小，动效 "+str(motion))
		tested = true
		break
	Cut.motion = before
	_expect(tested,"10 样本没有找到要滚的圆块")
