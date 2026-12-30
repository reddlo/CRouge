class_name BattleHUD
extends RefCounted
const Copy := preload("res://src/view/common/card_copy.gd")
const MissWords := preload("res://src/view/battle/miss_words.gd")

const Blocks := preload("res://src/view/battle/block_print.gd")
const Frame := preload("res://src/view/battle/battle_frame.gd")
const Cut := preload("res://src/view/common/cut_theme.gd")
const Score := preload("res://src/view/battle/battle_score.gd")
const SCRUB := Rect2(492,1049,936,10)
const BACK := Rect2(1445,975,220,57)
const BUTTONS := ["Pause","Step","Slow","1x","2x","4x"]
const SPEEDS := [0.5,1.0,2.0,4.0]
const OUTCOME := Rect2(450,200,1020,664)
const OUTCOME_GO := Rect2(760,674,400,100)
const OUTCOME_AGAIN := Rect2(860,786,200,40)
const OUTCOME_WHY := Rect2(480,518,960,46)   # 「压你最多的是……」那一行（第六轮试玩二 1）
const OUTCOME_TIP := Rect2(480,574,960,42)   # 输了再加一句「可以试试：……」（第七轮试玩）：头一行说做什么，最该看，字大
const OUTCOME_TIP_WHY := Rect2(480,618,960,32)   # 第二行说为什么
## 胜负字样下面对手那一句的框（统筹 12-27 写作线第 2 条）：最多两行，大字号也放得下，不压「继续」。
const OUTCOME_SAY := Rect2(480,326,960,84)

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
	Cut.text(c,"Rival",Rect2(44,4,100,48),Cut.px(36),Cut.PAPER,true)
	Cut.text(c,"Weight %d" % f.game.pressure(1),Rect2(44,48,240,42),Cut.px(28),Cut.PAPER,true,HORIZONTAL_ALIGNMENT_LEFT)
	Cut.text(c,"You",Rect2(1776,4,100,48),Cut.px(36),Cut.PAPER,true)
	Cut.text(c,"Weight %d" % f.game.pressure(0),Rect2(1636,48,240,42),Cut.px(28),Cut.PAPER,true,HORIZONTAL_ALIGNMENT_RIGHT)
	if f.game.options.get("bare",false):
		return   # 开场小课：顶上那句话和底下的控制条都不要，话由 Mat 说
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
		Cut.text(c,"Results in 2s. Click to see them now.",Rect2(580,975,535,57),Cut.px(29),Cut.INK)
		Cut.slab(c,Rect2(1126,975,210,57),Cut.ORANGE)
		Cut.text(c,"Results",Rect2(1126,975,210,57),Cut.px(30),Cut.INK,true)
		return
	if fast:
		# 试玩五 0038：「空档 ×3」没人懂
		Cut.text(c,"Fast-forward",Rect2(300,1033,190,41),Cut.px(22),Cut.INK,true)
	# 16：底下一条控制是系统键——细线描边、没有实心底、字小，和场面用一道线隔开。
	c.draw_line(Vector2(300,962),Vector2(1720,962),Cut.INK,3)
	for i: int in BUTTONS.size():
		var area := button(i)
		var current: bool = i >= 2 and speed == SPEEDS[i-2]
		var label: String = BUTTONS[i]
		if i == 0 and not playing:
			label = "Continue"
		if i == 1 and done:
			label = "Replay"
		c.draw_rect(area,Cut.INK,false,5 if current else 2)
		Cut.text(c,label,area,Cut.px(26),Cut.INK,current)
		if i == hovered:
			c.draw_line(area.position+Vector2(14,area.size.y-8),area.end-Vector2(14,8),Cut.INK,3)
	var t := f.tick * 0.1
	Cut.text(c,"%.1fs" % t,Rect2(314,975,171,63),Cut.px(33),Cut.INK,true)
	if f.game.options.get("review",false):
		c.draw_rect(BACK,Cut.INK,false,2)
		Cut.text(c,"Back",BACK,Cut.px(26),Cut.INK,false)
	else:
		Cut.text(c,"Hold Alt for weights",Rect2(1439,981,280,51),Cut.px(),Cut.INK,false)
	Cut.slab(c,SCRUB,Cut.PAPER)
	var x := SCRUB.position.x + SCRUB.size.x*f.sec/maxf(0.01,f.score.duration)
	if x > SCRUB.position.x+1:
		Cut.slab(c,Rect2(SCRUB.position,Vector2(x-SCRUB.position.x,10)),Cut.INK)
	Cut.poly(c,[x-11,1043,x+11,1041,x+9,1067,x-8,1069])

static func _detail(f: Frame) -> String:
	if f.hover in f.game.planks:
		var wood: Dictionary = f.game.planks[f.hover]
		var detail := str(wood.text)
		return "%s · %s plank  %s  %s" % [Cut.who(wood.side),["","Inner","Middle","Outer"][int(wood.seg)],wood.name,detail]
	if f.hover in ["0","1"]:
		var side := int(f.hover)
		var need := f.game.goal_count(side)
		var have := f.game.bucket_at(side,f.tick)
		var text := "%s: %.1f / %s, %.1fs each" % [Cut.who(side),have,Plural.of(need,"bucket"),f.game.period(side)*0.1]
		return text+(". Full buckets kept: %d" % floori(have) if floori(have) > 0 else "")
	if f.hover in ["压","水面"]:
		var delta := f.game.pressure(0)-f.game.pressure(1)
		var line := f.game.line_for(0 if delta>=0 else 1)
		return "Gap: %d. Need %d to fill. %d to go." % [absi(delta),line,maxi(0,line-absi(delta))]
	if f.hover.contains("/"):
		var key := f.hover
		var where: String = ["","Inner","Middle","Outer"][int(key[2])]
		var base := "%s · %s  %s" % [Cut.who(int(key[0])),where,f.game.factor(key)]
		if key.length() == 5:
			return "%s  %s %d, pinned %d" % [base,f.game.SHAPE_WORDS.get(key[4],key[4]),f.state.weights.get(key,0),f.state.pins.get(key,0)]
		base += "  Net %d  Total %d" % [f.game.net_at(key),f.game.segment_pressure(key)]
		for plank: Dictionary in f.game.planks.values():
			if plank.key == key:
				base += "  " + str(plank.name)
		return base
	return ""

static func label(f: Frame, ref: String) -> String:
	if ref.length()==3 and ref[1]=="/" and ref[0] in ["0","1"] and ref[2] in ["1","2","3"]:
		return Cut.who(int(ref[0]))+" · "+Frame.SEGMENTS[int(ref[2])]
	return f.game.label(ref)

## 钉子的读数（第八轮试玩）：还剩几根，比对方重多少才崩下一根，现在重（轻）多少。「先得比它重，再重出」读不懂。
static func nail_line(f: Frame) -> String:
	var n: Dictionary = f.game.nail_info()
	if n.is_empty():
		return "Nails left: %d. Pop them all to tip the board." % int(f.state.nails)
	var d := int(n.diff)
	return "Nails left: %d. Be %d heavier to pop one. Now %s." % [int(n.left),int(n.need),
		"even" if d == 0 else ("%d heavier" % d if d > 0 else "%d lighter" % -d)]

static func standing(f: Frame) -> String:
	var wet := int(f.state.wet)
	var delta := f.game.pressure(0)-f.game.pressure(1)
	var side := Cut.who(0 if delta > 0 else 1)
	var line := f.game.line_for(0 if delta>0 else 1)
	if int(f.state.nails):
		# 第八晚（17 第一节，玩家最喜欢的一场）：钉子没崩光，板子不动、桶不装水。
		return nail_line(f)
	if wet >= 0 and Frame.sign_side(wet)*delta<0:
		return "%s took the lead. %s might spill." % [side,Cut.who(wet)]
	if wet >= 0 and absi(delta)<line:
		return "%s might spill. Need %d more to keep filling." % [Cut.who(wet),line-absi(delta)]
	if wet >= 0 and f.tick >= f.game.count_from:
		var left := maxi(0,f.game.need[wet]-int(f.state.called))
		return "%s filling up. %d to go." % ["You're" if wet == 0 else "They're",left] if left else "%s: full!" % Cut.who(wet)
	if not delta:
		return "About even. Fill up first to win."
	if absi(delta) >= line:
		return "%s %s" % ["You're heavier." if delta > 0 else "They're heavier.","Too shallow." if f.tick < f.game.count_from else "Almost deep enough."]
	return "%s need %d more to start filling." % [side if delta > 0 else "They",line-absi(delta)]

static func headline(f: Frame) -> String:
	if f.state.winner >= -1:
		# 雨停的收场先比水：两边桶并排亮出来（battle_effects._rain_stop），判之前只写这一句
		if f.state.why == "雨停" and f.kind == "完" and f.phase < 0.5:
			return "Rain stopped. Who has more water?"
		# 收场的话一律用引擎的 LogRead.say（引擎线 12-27），它不说才用界面自己的
		var end := f.score.events.size()-1
		if end >= 0 and f.score.events[end].k == "完":
			var said := said_plain(f,f.score.events[end],f.game.LogReadT.say(f.score.events,end,f.game.names))
			if said != "":
				return said
		if f.state.why == "钉子没崩完":
			return "Some nails held. You lost."
		if f.state.winner == -1:
			return "Time is up. About even. A tie!"
		var side := int(f.state.winner)
		var cause := "filled up first" if f.state.why == "数满" else "had more water" if f.state.why == "雨停" else "won"
		return "%s %s. %s" % [Cut.who(side),cause,"You win!" if side == 0 else "They win!"]
	if f.event and not Score.quiet_miss(f.event):
		return action(f, f.event)
	if f.state.wet >= 0:
		var side := int(f.state.wet)
		if f.tick <= f.game.count_from:
			# 每桶最短时间（模拟台 00d5e6b2）：头一晚顺带说一句一桶最快几秒
			if f.game.day <= 1 and f.game.first_bucket_secs() > 0:
				return "Filling starts at 6s. Each bucket takes at least %ds." % f.game.first_bucket_secs()
			return "Filling starts at 6s."
		return "%s filling up. %d to go." % ["You're" if side == 0 else "They're",maxi(0,f.game.need[side]-int(f.state.called))]
	if int(f.state.nails):
		return nail_line(f)
	if f.tick < 55:
		return "Items trigger on time. Get heavier to fill your buckets."
	return "Fill up first to win."

## 引擎的话界面这头再顺一遍：开场「剩余金币：…」前面写我方、对方。
## 块的写法照引擎（e6cce16b 起「放一个重 16 的方块」），界面不再改成「16 重的」。
static func said_plain(f: Frame, e: Dictionary, said: String) -> String:
	if said == "":
		return said
	if said.begins_with("Coins left") and str(e.get("o","")).length() > 0 and str(e.o)[0] in ["0","1"]:
		said = Cut.who(int(str(e.o)[0]))+": "+said
	return said

## 物品身上的进度按快进秒数说（不说水、杯）：那件物品每拍攒多少，折成秒。
## 试玩五（乙 0837）：块只叫方块、圆球、泥巴、气泡四个词，别的叫法不留。
static func shape(code: String) -> String:
	return str({"方":"block","圆":"ball","软":"mud","气":"bubble"}.get(code,code))

static func secs(f: Frame, ref: Variant, drops: int) -> String:
	var w: Dictionary = f.game.state.water.get(str(ref),{})
	var per_tick := float(int(w.get("rate",0))*int(f.game.cards.get(str(ref),{}).get("cells",1)))
	if per_tick <= 0:
		return ""
	return "%ss" % ("%.1f" % (drops/per_tick/10.0)).trim_suffix(".0")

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
		"响": return src + " triggered"
		"应": return src + (": triggered at the start" if x.get("on") == "start" else ": triggered")
		"落":
			if e.s == "钱":
				var side := int(e.o[0])
				var money := int(f.game.sides[side].get("money",0))
				var amount := absi(f.game.diff_changes[int(e.i)])
				return "%s: %s left. Start with +%d weight." % [Cut.who(side),Cut.coin_text(money),amount]
			if e.o[4] == "气": return "%s: added a %d bubble." % [src,n]
			return "%s: %s" % [src,f.game.fall_text(e).replace("|",", ")]
		"移":
			# 一句完整的短话：谁把谁的什么、往哪边、多重。跷跷板自己让球滚的那种在 LogRead.say 里
			var whose := "your" if int(e.o[0]) == 0 else "their"
			var many := str({"方":"blocks","圆":"balls","气":"bubbles"}.get(str(e.o[4]) if str(e.o).length() > 4 else "",shape("软")))
			if src == "板":
				return f.game.LogReadT._rolled(str(e.o),str(x.to),n)
			if int(e.o[0]) != int(x.to[0]):
				return "%s %s %d of %s %s over to %s side." % [src,"rolled" if way == "滚" else "moved",n,whose,many,"your" if int(x.to[0]) == 0 else "their"]
			var where := "out" if int(x.to[2]) > int(e.o[2]) else "in"
			if way == "并": return "%s pulled %d together %s." % [src,n,where]
			if way == "裂": return "%s split %d in half." % [src,n]
			return "%s %s %d of %s %s %s." % [src,"rolled" if way == "滚" else "pushed",n,whose,many,where]
		"减":
			if way == "吞": return "%s ate %d." % [src,n]
			if way in ["漏","戳"]: return "Bubble popped. Lost %d weight." % n
			return _dropped(f,e,src,way)
		"变": return "%s turned %d %s into %s." % [src,n,shape(e.o[4]),shape(str(x.to))]
		"钉": return "%s pinned %d." % [src,n]
		"挡","粘": return "%s stopped %d from rolling." % ["Wall" if e.k=="挡" else "Mud",n]
		"灌","溢":
			if not n: return "%s skipped too far." % obj
			return "%s: %s skips ahead %s." % [src,obj,secs(f,e.o,n)]
		"抽": return "%s: %s goes back %s." % [src,obj,secs(f,e.o,n)]
		"\u767d\u6d41": return "%s wasted %s." % [src,secs(f,e.s,n)]   # 日志事件键
		"口": return "%s: %s got %s for %.1fs." % [src,obj,{"盖":"Freeze","糊":"Slow","敞":"Speed up"}.get(way,way),n*0.1]
		"揭": return "%s lost %s." % [obj,{"盖":"Freeze","糊":"Slow","敞":"Speed up"}.get(str(x.was),str(x.was))]
		"加": return _change(f,e,src,obj)
		"攒": return _stash(f,e,src,obj)
		"吞": return "%s ate %d weight." % [src,n]
		"倒": return "%s dropped all %d it saved." % [src,n]
		"臂": return "%s: %s, up to %d." % [src,f.game.lever_title(e.o,bool(x.up)),n] if n else "Zone back to normal."
		"潮": return "Water rises %s by %.1fs." % ["earlier" if n > 0 else "later",absf(n)*0.1]
		"涨": return "Water rose. Need a lead of %d to fill." % int(x.line)
		"姿态": return ("%s took the lead." % Cut.who(0 if n > 0 else 1)) if n else "About even."
		_: return _water(f,e,src)

## 块掉下板（第六轮试玩一 4）：写谁的块、怎么掉的、这一边丢了多少重，不写「滚落 130×3，总重−390」这种算式。
static func _dropped(f: Frame, e: Dictionary, src: String, way: String) -> String:
	var who := Cut.who(int(e.o[0]))
	var what := shape(e.o[4])
	var gone: Dictionary = f.game.lost(e)
	var tail := "lost %d." % int(gone.n) if int(gone.n) > 0 else ("a bubble held it up." if gone.buoyed else "it had no weight.")
	match way:
		"滚": return "%s: %s rolled off, %s" % [who,what,tail]
		"敲": return "%s cut weight. %s: %s, %s" % [src,who,what,tail]
		"推": return "%s pushed it off. %s: %s, %s" % [src,who,what,tail]
		"裂": return "%s: %s split and fell in, %s" % [who,what,tail]
	return "%s: %s fell in the water, %s" % [who,what,tail]

static func _stash(f: Frame, e: Dictionary, src: String, obj: String) -> String:
	if e.get("x",{}).get("how")!="递":
		return "%s saved %d." % [src,int(e.n)]
	if e.s!=e.o:
		return "%s gave %s %d weight." % [src,obj,int(e.n)]
	var giver := label(f,str(e.x.get("from","")))
	return "%s got weight from %s: %d." % [src,giver,int(e.n)] if giver else "%s got %d." % [src,int(e.n)]

static func _change(f: Frame, e: Dictionary, src: String, obj: String) -> String:
	var x: Dictionary = e.x
	var n := int(e.n)
	match x.how:
		"按住": return "%s held %s for %s." % [src,obj,change_text(x,n)]
		"滚的计时": return src+"  "+change_text(x,n)
		"加深":
			if not x.has_all(["need0","need1"]):
				return src+"  "+change_text(x,n)
			if x.need0==x.need1:
				return "%s: both need %s." % [src,Plural.of(int(x.need0),"bucket")]
			return "%s: you need %s, they need %d." % [src,Plural.of(int(x.need0),"bucket"),int(x.need1)]
		"撑着": return "%s: %s must be %d%% heavier to fill." % [src,Cut.who(1-f.game.actor_side(e.s)),n]
		_: return obj+"  "+change_text(x,n)

static func change_text(x: Dictionary, n: int) -> String:
	match x.how:
		"按住": return ("%.1f" % (n*0.1)).trim_suffix(".0")+"s"
		"百分比": return "Weight %+d%%" % n
		"加快": return ("Triggers %d%% faster" if n >= 0 else "Triggers %d%% slower") % absi(n)
		"滚的计时": return "Balls roll now" if n else "Balls stop for now"
		"加深":
			if x.has_all(["need0","need1"]):
				return "Buckets: you %d, rival %d" % [int(x.need0),int(x.need1)]
			return "Extra buckets: %d" % n
		"撑着": return "Need %d%% more weight" % n
		"捞": return "Fished up %d weight" % n
		_: return "%s %+d" % [str({"下一块":"Next piece","每一块":"Each piece"}.get(x.how,"Weight")),n] if n else trait_name(x)

static func trait_name(x: Dictionary) -> String:
	var tag := str(x.get("tag",""))
	if x.how == "借座":
		return "Next drop moves"
	if x.how == "标签":
		var labels := PackedStringArray()
		for code: String in tag:
			if Copy.BADGE_OF_TAG.has(code):
				labels.append(Copy.BADGE_OF_TAG[code][0])
		if not labels.is_empty():
			return ", ".join(labels)
	return {"gas_keep":"Bubbles don't leak","fish_any":"Can fish up their pieces too","lid_rain":"Timer runs while frozen",
		"no_leak":"No wasted time","backflow":"Extra time goes left","sieve":"All skips go to waste","盖":"No Slow"}.get(tag,tag if tag else str(x.how))

static func _water(f: Frame, e: Dictionary, src: String) -> String:
	match e.k:
		"沾": return "%s: filling now." % Cut.who(int(e.o))
		"离":
			var kept := floori(f.game.bucket_at(int(e.o),f.tick))
			if kept > 0:
				return "%s: spilled the rest. Full buckets kept: %d." % [Cut.who(int(e.o)),kept]
			return "%s: out of the water. %s" % [Cut.who(int(e.o)),"Spilled the last bit."]
		"声": return "%s filled bucket %d." % [Cut.who(int(e.o)),int(e.n)]
		"断" when not e.get("x",{}).has("left"):
			return "%s: %s can't fill for %ss." % [src,Cut.who(int(e.o)),("%.1f" % (int(e.n)*0.1)).trim_suffix(".0")]
		"断","抢":
			var side := int(e.o)
			var level := int(e.x.left)
			var period := f.game.period(side)
			var amount := "Buckets: %d" % floori(float(level)/period)
			if level % period:
				amount += " + %.1fs" % ((level%period)*0.1)
			if not level:
				return "%s: %s spilled it all." % [src,Cut.who(side)]
			return "%s: %s %s %s." % [src,Cut.who(side),"down to" if e.k == "断" else "up to",amount]
		"崩": return "Nail broke. %d left." % int(e.n) if e.n else "Last nail out! The board moved!"
		"没成","到头": return MissWords.line_of(f.game,e)
		_: return "Fill 3 buckets first to win."

## 收场的结果：大字胜利或失败，拿到什么、还能输几次；大按钮「继续」，旁边小的「重看战斗」。
static func draw_outcome(c: Control, f: Frame, body: Dictionary) -> void:
	# 旧存档（审查四 16）：板上是新规则重打的样子，胜负可能和存的相反，整个盖住只看结果
	var stale := f != null and f.game != null and bool(f.game.options.get("stale",false))
	c.draw_rect(Rect2(-400,-400,2720,1880),Color(Cut.INK,0.92 if stale else 0.45))
	push_ring(c,f,int(body.get("winner",-1)))
	Cut.slab(c,OUTCOME,Cut.PAPER,2)
	c.draw_rect(OUTCOME,Cut.INK,false,4)
	var winner: int = int(body.get("winner",f.state.get("winner",-1) if f != null and f.state is Dictionary else -1))
	var big: String = "You win!" if winner == 0 else ("You lost" if winner == 1 else "Tie")
	Cut.text(c,big,Rect2(OUTCOME.position.x,OUTCOME.position.y+10,OUTCOME.size.x,110),Cut.px(96),Cut.ME if winner == 0 else Cut.FOE,true)
	var say: Dictionary = body.get("foe_say",{}) if body.get("foe_say") is Dictionary else {}
	if str(say.get("text","")) != "":
		var said := "%s: \"%s\"" % [str(say.get("show",RunWords.who_show(str(say.get("who",""))))),str(say.text)]
		var size := Cut.px(28)
		var rows := Cut.wrap(Cut.body(),said,size,OUTCOME_SAY.size.x)
		while rows.size() > 2 and size > 24:
			size -= 1
			rows = Cut.wrap(Cut.body(),said,size,OUTCOME_SAY.size.x)
		var h := OUTCOME_SAY.size.y/2.0
		var top := OUTCOME_SAY.position.y + (h*0.5 if rows.size() == 1 else 0.0)
		for i in rows.size():
			Cut.text(c,rows[i],Rect2(OUTCOME_SAY.position.x,top+h*i,OUTCOME_SAY.size.x,h),size,Cut.INK,false)
	var gain: Dictionary = body.get("gain",{}) if body.get("gain") is Dictionary else {}
	var got := PackedStringArray()
	if int(gain.get("money",0)) > 0:
		got.append(Cut.coin_text(int(gain.money)))
	for it: Variant in gain.get("items",[]):
		if it is Dictionary:
			got.append(str(it.get("name","")))
	var line1: String = "Got: " + (", ".join(got) if not got.is_empty() else "Nothing")
	Cut.text(c,line1,Rect2(OUTCOME.position.x+30,OUTCOME.position.y+216,OUTCOME.size.x-60,50),Cut.px(32),Cut.INK,false)
	# 输了：先写这一场真正的原因（骨架照日志算的那一句）；就是比人轻、或者赢了，照原来写最出力的那件
	var why := str(body.get("why","")) if winner == 1 else ""
	if why == "":
		why = push_line(f,winner)
	if why != "":
		var tint := Cut.FOE if winner == 1 else Cut.ME
		var rows := Cut.wrap(Cut.title(),why,Cut.px(28),OUTCOME_WHY.size.x)
		if rows.size() <= 1:
			Cut.text(c,why,OUTCOME_WHY,Cut.px(28),tint,true)
		else:
			# 一行放不下：折两行，字小一号，占原来那一行上下各让出的一点地方
			rows = load("res://src/view/screens/guide_plate.gd").rows_of(Cut.title(),why,Cut.px(24),OUTCOME_WHY.size.x)   # 第二行不留孤零零一个词
			var step := (OUTCOME_WHY.size.y+16.0)/2.0
			for i: int in mini(rows.size(),2):
				Cut.text(c,rows[i],Rect2(OUTCOME_WHY.position.x,OUTCOME_WHY.position.y-10+step*i,OUTCOME_WHY.size.x,step),Cut.px(24),tint,true)
	var tip := str(body.get("tip","")) if winner == 1 else ""
	if tip != "":
		Cut.text(c,tip.get_slice("\n",0),OUTCOME_TIP,Cut.px(32),Cut.INK,true)
		if tip.contains("\n"):
			Cut.text(c,tip.get_slice("\n",1),OUTCOME_TIP_WHY,Cut.px(26),Cut.INK,false)
	# 骨架给的是 lives（还能输几次）；旧的 high、high_max 也认。
	var lives: int = int(body.lives) if body.has("lives") else maxi(0,int(body.get("high_max",3))-int(body.get("high",0)))
	var line2 := "Lives left: %d" % lives
	if bool(body.get("last",false)):
		line2 = "You won Night 8!" if winner == 0 else "You lost Night 8. Run over."
	elif bool(body.get("next_last",false)) and lives > 0:
		line2 = "Lives left: %d. One try tomorrow night." % lives
	if str(body.get("kind","")) == "wild":
		# 试玩四（甲 0099）：路边战斗也写一句结果，不算输的次数
		line2 = "You won the roadside fight. Reward collected." if winner == 0 else "You lost the roadside fight. No loss counted."
	Cut.text(c,line2,Rect2(OUTCOME.position.x+30,OUTCOME.position.y+264,OUTCOME.size.x-60,50),Cut.px(30),Cut.INK,false)
	Cut.slab(c,OUTCOME_GO,Cut.ORANGE,1)
	Cut.text(c,"Continue",OUTCOME_GO,Cut.px(44),Cut.INK,true)
	c.draw_rect(OUTCOME_AGAIN,Cut.INK,false,2)
	Cut.text(c,"Replay",OUTCOME_AGAIN,Cut.px(24),Cut.INK,false)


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
		where = ", %s %s (%sx%d)" % ["all in" if float(top.share) >= 0.95 else "mostly in",Frame.SEGMENTS[int(top.seg)],
			"" if int(top.arm) > 1 else "only ",int(top.arm)]
	var head := "Their best item: %s" if winner == 1 else "Your best item: %s"
	return (head % f.game.label(str(top.ref)))+". It dropped %d weight%s." % [int(top.total),where]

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
