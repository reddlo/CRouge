class_name BattleHUD
extends RefCounted
const MissWords := preload("res://src/view/battle/miss_words.gd")

const Blocks := preload("res://src/view/battle/block_print.gd")
const Frame := preload("res://src/view/battle/battle_frame.gd")
const Cut := preload("res://src/view/common/cut_theme.gd")
const Score := preload("res://src/view/battle/battle_score.gd")
const SCRUB := Rect2(492,1049,936,10)
const BACK := Rect2(1445,975,220,57)
const BUTTONS := ["暂停","逐步","慢速","1 倍","2 倍","4 倍"]
const SPEEDS := [0.5,1.0,2.0,4.0]
const OUTCOME := Rect2(560,200,800,664)
const OUTCOME_GO := Rect2(760,674,400,100)
const OUTCOME_AGAIN := Rect2(860,786,200,40)
const OUTCOME_WHY := Rect2(590,518,740,46)   # 「压你最多的是……」那一行（第六轮试玩二 1）
const OUTCOME_TIP := Rect2(590,574,740,42)   # 输了再加一句「可以试试：……」（第七轮试玩）：头一行说做什么，最该看，字大
const OUTCOME_TIP_WHY := Rect2(590,618,740,32)   # 第二行说为什么
## 胜负字样下面对手那一句的框（统筹 12-27 写作线第 2 条）：最多两行，大字号也放得下，不压「继续」。
const OUTCOME_SAY := Rect2(590,326,740,84)

static func button(i: int) -> Rect2:
	return Rect2(496+i*156,975,145,57)

static func button_at(p: Vector2) -> int:
	for i: int in BUTTONS.size():
		if button(i).has_point(p):
			return i
	return -1

static func draw(c: Control, f: Frame, playing: bool, speed: float, hovered: int, top: float, fast: bool = false, waiting: bool = false) -> void:
	var done := f.sec >= f.score.duration
	if top>0:
		c.draw_rect(Rect2(0,-top-2,340,top+2),Cut.FOE)
		c.draw_rect(Rect2(1605,-top-2,315,top+2),Cut.ME)
	# 两块名牌：直边、一道斜切，边线干净
	Cut.poly(c,[0,0,340,0,284,99,0,99],Cut.FOE)
	Cut.poly(c,[1605,0,1920,0,1920,99,1661,99],Cut.ME)
	Blocks.notches(c,1,Vector2(29,47),25)
	Blocks.notches(c,0,Vector2(1893,47),25)
	# 16：左上「对方 总重」，右上「我方 总重」。
	Cut.text(c,"对方",Rect2(44,4,100,48),Cut.px(36),Cut.PAPER,true)
	Cut.text(c,"总重 %d" % f.game.pressure(1),Rect2(44,48,240,42),Cut.px(28),Cut.PAPER,true,HORIZONTAL_ALIGNMENT_LEFT)
	Cut.text(c,"我方",Rect2(1776,4,100,48),Cut.px(36),Cut.PAPER,true)
	Cut.text(c,"总重 %d" % f.game.pressure(0),Rect2(1636,48,240,42),Cut.px(28),Cut.PAPER,true,HORIZONTAL_ALIGNMENT_RIGHT)
	var title := _detail(f) if not playing and f.hover else ""
	if title.is_empty():
		title = standing(f) if f.has_path() else headline(f)
	var is_title := not f.hover or playing
	Cut.text(c,title,Rect2(389,6,1142,83),Cut.px(44),Cut.INK,is_title)
	c.draw_line(Vector2(340,49),Vector2(385,49),Cut.INK,6)
	c.draw_line(Vector2(1535,49),Vector2(1580,49),Cut.INK,6)
	# 收场时控制条藏掉，只留结果那张
	if not (done and f.game.options.get("_outcome",false)):
		_controls(c,f,playing,speed,hovered,done,fast,waiting)

static func _controls(c: Control, f: Frame, playing: bool, speed: float, hovered: int, done: bool, fast: bool, waiting: bool) -> void:
	if waiting:
		Cut.text(c,"两秒后看结果，点画面立刻看",Rect2(580,975,535,57),Cut.px(29),Cut.INK)
		Cut.slab(c,Rect2(1126,975,210,57),Cut.ORANGE)
		Cut.text(c,"看结果",Rect2(1126,975,210,57),Cut.px(30),Cut.INK,true)
		return
	if fast:
		# 试玩五 0038：「空档 ×3」没人懂
		Cut.text(c,"没动静，快进",Rect2(300,1033,190,41),Cut.px(22),Cut.INK,true)
	# 16：底下一条控制是系统键——细线描边、没有实心底、字小，和场面用一道线隔开。
	c.draw_line(Vector2(300,962),Vector2(1720,962),Cut.INK,3)
	for i: int in BUTTONS.size():
		var area := button(i)
		var current: bool = i >= 2 and speed == SPEEDS[i-2]
		var label: String = BUTTONS[i]
		if i == 0 and not playing:
			label = "继续"
		if i == 1 and done:
			label = "重看"
		c.draw_rect(area,Cut.INK,false,5 if current else 2)
		Cut.text(c,label,area,Cut.px(26),Cut.INK,current)
		if i == hovered:
			c.draw_line(area.position+Vector2(14,area.size.y-8),area.end-Vector2(14,8),Cut.INK,3)
	var t := f.tick * 0.1
	Cut.text(c,"%.1f 秒" % t,Rect2(314,975,171,63),Cut.px(33),Cut.INK,true)
	if f.game.options.get("review",false):
		c.draw_rect(BACK,Cut.INK,false,2)
		Cut.text(c,"返回",BACK,Cut.px(26),Cut.INK,false)
	else:
		Cut.text(c,"按住 Alt 看全部重量",Rect2(1439,981,280,51),Cut.px(),Cut.INK,false)
	Cut.slab(c,SCRUB,Cut.PAPER)
	var x := SCRUB.position.x + SCRUB.size.x*f.sec/maxf(0.01,f.score.duration)
	if x > SCRUB.position.x+1:
		Cut.slab(c,Rect2(SCRUB.position,Vector2(x-SCRUB.position.x,10)),Cut.INK)
	Cut.poly(c,[x-11,1043,x+11,1041,x+9,1067,x-8,1069])

static func _detail(f: Frame) -> String:
	if f.hover in f.game.planks:
		var wood: Dictionary = f.game.planks[f.hover]
		var detail := str(wood.text).replace("本段","这一段").replace("己方","我方")
		return "%s的%s木板  %s  %s" % [Cut.who(wood.side),["","内侧","中间","外侧"][int(wood.seg)],wood.name,detail]
	if f.hover in ["0","1"]:
		var side := int(f.hover)
		var need := f.game.goal_count(side)
		var have := f.game.bucket_at(side,f.tick)
		var text := "%s装了 %.1f / %d 桶，每桶 %.1f 秒" % [Cut.who(side),have,need,f.game.period(side)*0.1]
		return text+("，装满的 %d 桶锁住了" % floori(have) if floori(have) > 0 else "")
	if f.hover in ["压","水面"]:
		var delta := f.game.pressure(0)-f.game.pressure(1)
		var line := f.game.line_for(0 if delta>=0 else 1)
		return "两边差 %d 重，差到 %d 就能装水，还差 %d" % [absi(delta),line,maxi(0,line-absi(delta))]
	if f.hover.contains("/"):
		var key := f.hover
		var where: String = ["","内侧","中间","外侧"][int(key[2])]
		var base := "%s%s  %s" % [Cut.who(int(key[0])),where,f.game.factor(key)]
		if key.length() == 5:
			return "%s  %s %d，固定 %d" % [base,f.game.SHAPE_WORDS.get(key[4],key[4]),f.state.weights.get(key,0),f.state.pins.get(key,0)]
		base += "  净重量 %d　总重 %d" % [f.game.net_at(key),f.game.segment_pressure(key)]
		for plank: Dictionary in f.game.planks.values():
			if plank.key == key:
				base += "  " + str(plank.name)
		return base
	return ""

static func label(f: Frame, ref: String) -> String:
	if ref.length()==3 and ref[1]=="/" and ref[0] in ["0","1"] and ref[2] in ["1","2","3"]:
		return Cut.who(int(ref[0]))+Frame.SEGMENTS[int(ref[2])]
	return f.game.label(ref)

## 钉子的读数（第六轮试玩二 2）：还剩几根，再重多少崩一根；对方领先时先得比它重。
static func nail_line(f: Frame) -> String:
	var n: Dictionary = f.game.nail_info()
	if n.is_empty():
		return "还有 %d 根钉子，崩光了板才会动" % int(f.state.nails)
	if not bool(n.ahead):
		return "钉子还剩 %d/%d 根：先得比它重，再重出 %d 才崩一根" % [int(n.left),int(n.total),int(n.need)]
	return "钉子还剩 %d/%d 根：再重 %d 就崩一根" % [int(n.left),int(n.total),int(n.more)]

static func standing(f: Frame) -> String:
	var wet := int(f.state.wet)
	var delta := f.game.pressure(0)-f.game.pressure(1)
	var side := Cut.who(0 if delta > 0 else 1)
	var line := f.game.line_for(0 if delta>0 else 1)
	if int(f.state.nails):
		# 第八晚（17 第一节，玩家最喜欢的一场）：钉子没崩光，板子不动、桶不装水。
		return nail_line(f)
	if wet >= 0 and Frame.sign_side(wet)*delta<0:
		return "%s反超了，%s快要离开水面" % [side,Cut.who(wet)]
	if wet >= 0 and absi(delta)<line:
		return "%s快要离开水面，再重 %d 才能接着装" % [Cut.who(wet),line-absi(delta)]
	if wet >= 0 and f.tick >= f.game.count_from:
		var left := maxi(0,f.game.need[wet]-int(f.state.called))
		return "%s在装水，还差 %d 桶" % [Cut.who(wet),left] if left else "%s的桶装满了" % Cut.who(wet)
	if not delta:
		return "两边差不多重，谁先装满谁赢"
	if absi(delta) >= line:
		return "%s更重，%s" % [side,"水还浅" if f.tick < f.game.count_from else "马上就能装水"]
	return "%s更重，再重 %d 就能装水" % [side,line-absi(delta)]

static func headline(f: Frame) -> String:
	if f.state.winner >= -1:
		# 雨停的收场先比水：两边桶并排亮出来（battle_effects._rain_stop），判之前只写这一句
		if f.state.why == "雨停" and f.kind == "完" and f.phase < 0.5:
			return "雨停了，比谁的水多"
		# 收场的话一律用引擎的 LogRead.say（引擎线 12-27），它不说才用界面自己的
		var end := f.score.events.size()-1
		if end >= 0 and f.score.events[end].k == "完":
			var said := said_plain(f,f.score.events[end],f.game.LogReadT.say(f.score.events,end,f.game.names))
			if said != "":
				return said
		if f.state.winner == -1:
			return "时间到，两边差不多重，平局"
		var side := int(f.state.winner)
		var cause := "先装满了水桶" if f.state.why == "数满" else str(f.state.why)
		return "%s%s，%s" % [Cut.who(side),cause,"我方胜利" if side == 0 else "对方胜利"]
	if f.event and not Score.quiet_miss(f.event):
		return action(f, f.event)
	if f.state.wet >= 0:
		var side := int(f.state.wet)
		if f.tick <= f.game.count_from:
			# 每桶最短时间（模拟台 00d5e6b2）：头一晚顺带说一句一桶最快几秒
			if f.game.day <= 1 and f.game.first_bucket_secs() > 0:
				return "水还浅，第 6 秒起才能装水，一桶水最快也要 %d 秒" % f.game.first_bucket_secs()
			return "水还浅，第 6 秒起才能装水"
		return "%s在装水，还差 %d 桶" % [Cut.who(side),maxi(0,f.game.need[side]-int(f.state.called))]
	if int(f.state.nails):
		return nail_line(f)
	if f.tick < 55:
		return "物品时间到就触发。我方要比对方重出一截，桶才能装水。"
	return "谁先装满水桶谁赢"

## 引擎的话界面这头再顺一遍：开场「剩余金币：…」前面写我方、对方。
## 块的写法照引擎（e6cce16b 起「放一个重 16 的方块」），界面不再改成「16 重的」。
static func said_plain(f: Frame, e: Dictionary, said: String) -> String:
	if said == "":
		return said
	if said.begins_with("剩余金币") and str(e.get("o","")).length() > 0 and str(e.o)[0] in ["0","1"]:
		said = Cut.who(int(str(e.o)[0]))+said
	return said

## 物品身上的进度按快进秒数说（不说水、杯）：那件物品每拍攒多少，折成秒。
## 试玩五（乙 0837）：块只叫方块、圆球、泥巴、气泡四个词，别的叫法不留。
static func shape(code: String) -> String:
	return str({"方":"方块","圆":"圆球","软":"泥巴","气":"气泡"}.get(code,code))

static func secs(f: Frame, ref: Variant, drops: int) -> String:
	var w: Dictionary = f.game.state.water.get(str(ref),{})
	var per_tick := float(int(w.get("rate",0))*int(f.game.cards.get(str(ref),{}).get("cells",1)))
	if per_tick <= 0:
		return ""
	return "%s 秒" % ("%.1f" % (drops/per_tick/10.0)).trim_suffix(".0")

static func action(f: Frame, e: Dictionary) -> String:
	# 15：先用引擎的说法（LogRead.say），它不说的再用界面自己的。
	if e.has("i") and int(e.i) < f.score.events.size():
		var said: String = said_plain(f,e,f.game.LogReadT.say(f.score.events,int(e.i),f.game.names))
		if said != "":
			return said
	var src := label(f,e.s)
	var obj := label(f,e.o)
	var n := int(e.n)
	var x: Dictionary = e.get("x",{})
	var way := str(x.get("how",""))
	match e.k:
		"响": return src + " 触发了"
		"应": return src + ("：开场触发" if x.get("on") == "start" else "：触发")
		"落":
			if e.s == "钱":
				var side := int(e.o[0])
				var money := int(f.game.sides[side].get("money",0))
				var amount := absi(f.game.diff_changes[int(e.i)])
				return "%s剩余 %d 金币：开局增加 %d 重量" % [Cut.who(side),money,amount]
			if e.o[4] == "气": return "%s：贴一个减重 %d 的气泡" % [src,n]
			return "%s：%s" % [src,f.game.fall_text(e).replace("｜","，")]
		"移":
			if int(e.o[0]) != int(x.to[0]):
				return "%d 重量滚到了%s那边" % [n,Cut.who(int(x.to[0]))]
			var where := "往外" if int(x.to[2]) > int(e.o[2]) else "往里"
			if way == "并": return "%s 把 %d 重量%s合并" % [src,n,where]
			if way == "裂": return "%s 把 %d 重量拆成两半，分到两边" % [src,n]
			return "%s %s%s了 %d" % [src if src != "板" else "圆球",where,way,n]
		"减":
			if way == "吞": return "%s 吃掉了 %d" % [src,n]
			if way in ["漏","戳"]: return "气泡破了，少了 %d 重" % n
			return _dropped(f,e,src,way)
		"变": return "%s 把 %d 重量的%s变成了%s" % [src,n,shape(e.o[4]),shape(str(x.to))]
		"钉": return "%s 固定了 %d" % [src,n]
		"挡","粘": return "%s住了 %d 重，滚不走" % [e.k,n]
		"灌","溢":
			if not n: return "%s 快进过头，这次没用上" % obj
			return "%s 让%s快进 %s" % [src,obj,secs(f,e.o,n)]
		"抽": return "%s 让%s倒退 %s" % [src,obj,secs(f,e.o,n)]
		"\u767d\u6d41": return "%s 快进过头，白白浪费 %s" % [src,secs(f,e.s,n)]   # 日志事件键
		"口": return "%s 让%s%s %.1f 秒" % [src,obj,{"盖":"封住","糊":"减速","敞":"加速"}.get(way,way),n*0.1]
		"揭": return "%s 不再%s" % [obj,{"盖":"封住","糊":"减速","敞":"加速"}.get(str(x.was),str(x.was))]
		"加": return _change(f,e,src,obj)
		"攒": return _stash(f,e,src,obj)
		"吞": return "%s 吃掉了 %d 重" % [src,n]
		"倒": return "%s 把攒的 %d 重量全部放下来了" % [src,n]
		"臂": return "%s　%s，至多 %d" % [src,f.game.lever_title(e.o,bool(x.up)),n] if n else "这一段恢复原样"
		"潮": return "水位%s %.1f 秒上涨" % ["提前" if n > 0 else "推迟",absf(n)*0.1]
		"涨": return "水位涨了，现在重 %d 就能装水" % int(x.line)
		"姿态": return ("%s变得更重" % Cut.who(0 if n > 0 else 1)) if n else "两边差不多重了"
		_: return _water(f,e,src)

## 块掉下板（第六轮试玩一 4）：写谁的块、怎么掉的、这一边丢了多少重，不写「滚落 130×3，总重−390」这种算式。
static func _dropped(f: Frame, e: Dictionary, src: String, way: String) -> String:
	var who := Cut.who(int(e.o[0]))
	var what := shape(e.o[4])
	var gone: Dictionary = f.game.lost(e)
	var tail := "丢了 %d" % int(gone.n) if int(gone.n) > 0 else ("气泡顶着，这块本来就不算重" if gone.buoyed else "这块本来就不算重")
	match way:
		"滚": return "%s的%s滚出板外，%s" % [who,what,tail]
		"敲": return "%s 削掉%s的%s，%s" % [src,who,what,tail]
		"推": return "%s 把%s的%s推下板，%s" % [src,who,what,tail]
		"裂": return "%s的%s拆开后掉进水里，%s" % [who,what,tail]
	return "%s的%s掉进水里，%s" % [who,what,tail]

static func _stash(f: Frame, e: Dictionary, src: String, obj: String) -> String:
	if e.get("x",{}).get("how")!="递":
		return "%s 攒了 %d 重量" % [src,int(e.n)]
	if e.s!=e.o:
		return "%s 交给%s %d 重" % [src,obj,int(e.n)]
	var giver := label(f,str(e.x.get("from","")))
	return "%s 从%s收来 %d" % [src,giver,int(e.n)] if giver else "%s 收来 %d" % [src,int(e.n)]

static func _change(f: Frame, e: Dictionary, src: String, obj: String) -> String:
	var x: Dictionary = e.x
	var n := int(e.n)
	match x.how:
		"按住": return "%s 按住%s %s" % [src,obj,change_text(x,n)]
		"滚的计时": return src+"  "+change_text(x,n)
		"加深":
			if not x.has_all(["need0","need1"]):
				return src+"  "+change_text(x,n)
			if x.need0==x.need1:
				return "%s 两边都要装满 %d 桶" % [src,int(x.need0)]
			return "%s 我方要装 %d 桶，对方 %d 桶" % [src,int(x.need0),int(x.need1)]
		"撑着": return "%s 让%s要多重 %d%% 才能装水" % [src,Cut.who(1-f.game.actor_side(e.s)),n]
		_: return obj+"  "+change_text(x,n)

static func change_text(x: Dictionary, n: int) -> String:
	match x.how:
		"按住": return ("%.1f" % (n*0.1)).trim_suffix(".0")+" 秒"
		"百分比": return "重量 %+d%%" % n
		"加快": return ("触发快了 %d%%" if n >= 0 else "触发慢了 %d%%") % absi(n)
		"滚的计时": return "圆球马上滚" if n else "圆球暂时不滚"
		"加深":
			if x.has_all(["need0","need1"]):
				return "我方 %d 桶，对方 %d 桶" % [int(x.need0),int(x.need1)]
			return "要多装 %d 桶" % n
		"撑着": return "要多重 %d%% 才能装水" % n
		"捞": return "打捞回 %d 重" % n
		_: return "%s %+d" % [x.how,n] if n else trait_name(x)

static func trait_name(x: Dictionary) -> String:
	var tag := str(x.get("tag",""))
	return {"gas_keep":"气泡不会漏气","fish_any":"也能打捞对方的块","lid_rain":"被封住也照样计时",
		"no_leak":"快进不会浪费","backflow":"快进过头时转给左边的物品","sieve":"快进全都白白浪费","盖":"防减速"}.get(tag,tag if tag else str(x.how))

static func _water(f: Frame, e: Dictionary, src: String) -> String:
	match e.k:
		"沾": return "%s开始装水了" % Cut.who(int(e.o))
		"离":
			var kept := floori(f.game.bucket_at(int(e.o),f.tick))
			if kept > 0:
				return "%s的桶离开了水，没装满的那截洒了，装满的 %d 桶还在" % [Cut.who(int(e.o)),kept]
			return "%s的桶离开了水，%s" % [Cut.who(int(e.o)),"没装满的那截洒了"]
		"声": return "%s装满第 %d 桶" % [Cut.who(int(e.o)),int(e.n)]
		"断" when not e.get("x",{}).has("left"):
			return "%s 让%s %s 秒装不进水" % [src,Cut.who(int(e.o)),("%.1f" % (int(e.n)*0.1)).trim_suffix(".0")]
		"断","抢":
			var side := int(e.o)
			var level := int(e.x.left)
			var period := f.game.period(side)
			var amount := "%d 桶" % floori(float(level)/period)
			if level % period:
				amount += "又 %.1f 秒" % ((level%period)*0.1)
			if not level:
				return "%s 让%s的桶洒光了" % [src,Cut.who(side)]
			return "%s 让%s的桶%s %s" % [src,Cut.who(side),"只剩" if e.k == "断" else "装到",amount]
		"崩": return "崩了一根钉子，还剩 %d 根" % int(e.n) if e.n else "钉子崩光了，板子动了！"
		"没成","到头": return MissWords.line_of(f.game,e)
		_: return "先装满 3 桶水的一方获胜"

## 收场的结果：大字胜利或失败，拿到什么、还能输几次；大按钮「继续」，旁边小的「重看战斗」。
static func draw_outcome(c: Control, f: Frame, body: Dictionary) -> void:
	# 旧存档（审查四 16）：板上是新规则重打的样子，胜负可能和存的相反，整个盖住只看结果
	var stale := f != null and f.game != null and bool(f.game.options.get("stale",false))
	c.draw_rect(Rect2(-400,-400,2720,1880),Color(Cut.INK,0.92 if stale else 0.45))
	push_ring(c,f,int(body.get("winner",-1)))
	Cut.slab(c,OUTCOME,Cut.PAPER,2)
	c.draw_rect(OUTCOME,Cut.INK,false,4)
	var winner: int = int(body.get("winner",f.state.get("winner",-1) if f != null and f.state is Dictionary else -1))
	var big: String = "胜利" if winner == 0 else ("失败" if winner == 1 else "平局")
	Cut.text(c,big,Rect2(OUTCOME.position.x,OUTCOME.position.y+10,OUTCOME.size.x,110),Cut.px(96),Cut.ME if winner == 0 else Cut.FOE,true)
	var say: Dictionary = body.get("foe_say",{}) if body.get("foe_say") is Dictionary else {}
	if str(say.get("text","")) != "":
		var said := "%s：「%s」" % [str(say.get("show",say.get("who",""))),str(say.text)]
		var size := Cut.px(28)
		var rows := say_lines(said,OUTCOME_SAY.size.x,size)
		var h := OUTCOME_SAY.size.y/2.0
		var top := OUTCOME_SAY.position.y + (h*0.5 if rows.size() == 1 else 0.0)
		for i in rows.size():
			Cut.text(c,rows[i],Rect2(OUTCOME_SAY.position.x,top+h*i,OUTCOME_SAY.size.x,h),size,Cut.INK,false)
	var gain: Dictionary = body.get("gain",{}) if body.get("gain") is Dictionary else {}
	var got := PackedStringArray()
	if int(gain.get("money",0)) > 0:
		got.append("%d 金币" % int(gain.money))
	for it: Variant in gain.get("items",[]):
		if it is Dictionary:
			got.append(str(it.get("name","")))
	var line1: String = "拿到：" + ("、".join(got) if not got.is_empty() else "没有")
	Cut.text(c,line1,Rect2(OUTCOME.position.x+30,OUTCOME.position.y+216,OUTCOME.size.x-60,50),Cut.px(32),Cut.INK,false)
	var why := push_line(f,winner)
	if why != "":
		Cut.text(c,why,OUTCOME_WHY,Cut.px(28),Cut.FOE if winner == 1 else Cut.ME,true)
	var tip := str(body.get("tip","")) if winner == 1 else ""
	if tip != "":
		Cut.text(c,tip.get_slice("\n",0),OUTCOME_TIP,Cut.px(32),Cut.INK,true)
		if tip.contains("\n"):
			Cut.text(c,tip.get_slice("\n",1),OUTCOME_TIP_WHY,Cut.px(26),Cut.INK,false)
	# 骨架给的是 lives（还能输几次）；旧的 high、high_max 也认。
	var lives: int = int(body.lives) if body.has("lives") else maxi(0,int(body.get("high_max",3))-int(body.get("high",0)))
	var line2 := "还能输 %d 次" % lives
	if bool(body.get("last",false)):
		line2 = "第八晚拿下了" if winner == 0 else "第八晚没拿下，这一局到这里"
	elif bool(body.get("next_last",false)) and lives > 0:
		line2 = "还能输 %d 次。明晚是最后一晚，只打一次" % lives
	if str(body.get("kind","")) == "wild":
		# 试玩四（甲 0099）：路边战斗也写一句结果，不算输的次数
		line2 = "路边战斗赢了，东西已经拿到" if winner == 0 else "路边战斗输了，不算输的次数"
	Cut.text(c,line2,Rect2(OUTCOME.position.x+30,OUTCOME.position.y+264,OUTCOME.size.x-60,50),Cut.px(30),Cut.INK,false)
	Cut.slab(c,OUTCOME_GO,Cut.ORANGE,1)
	Cut.text(c,"继续",OUTCOME_GO,Cut.px(44),Cut.INK,true)
	c.draw_rect(OUTCOME_AGAIN,Cut.INK,false,2)
	Cut.text(c,"重看战斗",OUTCOME_AGAIN,Cut.px(24),Cut.INK,false)


## 输了写对手哪件压你最多、赢了写我方哪件最出力，一句：「压你最多的是淘米箩：放了 2140，都在外侧 ×3」。
## 那件在架子上同时描一圈亮边（第六轮试玩二 1：不加页、不加点击）。
static func push_line(f: Frame, winner: int) -> String:
	if f == null or f.game == null or winner < 0 or not f.game.has_method("top_push"):
		return ""
	var top: Dictionary = f.game.top_push(winner)
	if top.is_empty():
		return ""
	var where := ""
	if int(top.seg) > 0:
		# 第七轮试玩：「放了 552」读不出算没算倍数。写原重，再说落在哪段、那段再算几倍
		where = "，%s%s，%s ×%d" % ["都落在" if float(top.share) >= 0.95 else "大多落在",Frame.SEGMENTS[int(top.seg)],
			"再算" if int(top.arm) > 1 else "只算",int(top.arm)]
	var head := "压你最多的是%s" if winner == 1 else "我方最出力的是%s"
	return (head % f.game.label(str(top.ref)))+"：放了 %d 重%s" % [int(top.total),where]

static func push_ring(c: Control, f: Frame, winner: int) -> void:
	if f == null or f.game == null or winner < 0 or not f.game.has_method("top_push"):
		return
	var top: Dictionary = f.game.top_push(winner)
	if top.is_empty() or not f.items.has(str(top.ref)):
		return
	var view: Control = f.items[str(top.ref)]
	var t: Transform2D = view.get_transform()
	var a := Vector2(-6,-6)
	var b := view.size+Vector2(6,6)
	var ring := PackedVector2Array([t*a,t*Vector2(b.x,a.y),t*b,t*Vector2(a.x,b.y),t*a])
	c.draw_polyline(ring,Cut.ORANGE,6)

## 对手那句按框宽折成至多两行：按字累加，第三行起并进第二行（Cut.text 会再收紧字距，不低于 24 px）。
static func say_lines(line: String, width: float, size: int) -> PackedStringArray:
	var font := Cut.body()
	var rows := PackedStringArray()
	var cur := ""
	for ch in line:
		if cur != "" and font.get_string_size(cur + ch,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x > width:
			rows.append(cur)
			cur = ""
		cur += ch
	if cur != "":
		rows.append(cur)
	if rows.size() > 2:
		var rest := "".join(rows.slice(1))
		rows = PackedStringArray([rows[0],rest])
	return rows
