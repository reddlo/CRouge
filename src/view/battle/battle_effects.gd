class_name BattleEffects
extends RefCounted
const MissWords := preload("res://src/view/battle/miss_words.gd")

const Cut := preload("res://src/view/common/cut_theme.gd")
const Frame := preload("res://src/view/battle/battle_frame.gd")
const Blocks := preload("res://src/view/battle/block_print.gd")
const Score := preload("res://src/view/battle/battle_score.gd")
const Trace := preload("res://src/view/battle/battle_trace.gd")

static func draw(c: Control, f: Frame) -> void:
	f.notes.clear()
	if f.state.winner >= 0 and f.state.why == "数满":
		_drain(c,f)
	if f.state.winner >= -1 and f.state.why == "雨停":
		_rain_stop(c,f)
	if not f.event:
		_notices(c,f)
		return
	var e := f.event
	if f.has_path():
		Trace.draw(c,f)
	match f.kind:
		"应": _reaction(c,f)
		"落": _fall(c,f)
		"移", "减": _move(c,f)
		"灌", "溢", "抽", "白流":
			if not f.has_path():
				Trace.liquid(c,f,e)
		"挡", "粘", "变", "钉": _tool(c,f)
		"加", "口", "揭","攒","吞","倒":
			var to := f.anchor(e.o, "mouth" if f.kind in ["口","揭"] else "center")
			var giver := str(e.get("x",{}).get("from",e.s)) if f.kind=="攒" else str(e.s)
			if not f.has_path() and giver in f.items and giver!=e.o:
				_join(c,f.anchor(giver),to,f.phase)
			if not f.has_path():
				_note(c,f,Vector2(to.x,446),_brief(e))
		"崩":
			var p := f.board(Vector2(-604+56*int(e.n),32))
			p += Vector2(-88*f.phase,-210*sin(f.phase*2.25)) * f.power
			Blocks.nail(c,p,1.1, -5*f.phase*f.power,false,f.power > 0.0)
			_popped(c,f,int(e.n))
		"姿态": _threshold(c,f)
		"潮":
			_note(c,f,Vector2(754,f.sea-56),"Earlier" if e.n > 0 else "Later")
	_plank_note(c,f,e)
	_notices(c,f)

## 第六轮试玩二 6：木板起作用时，那一段木板亮一下（inlay_pulse），旁边冒它的名字和结果「定型板：把 77 重量的圆球变成了方块」。
static func _plank_note(c: Control, f: Frame, e: Dictionary) -> void:
	var ref := str(e.get("s",""))
	if not ref in f.game.planks or f.kind in ["应","响","没成","到头"]:
		return
	var name: String = f.game.label(ref)
	var said: String = Trace.HUD.action(f,e).strip_edges()
	if said.begins_with(name):
		said = said.substr(name.length()).strip_edges().trim_prefix(":").strip_edges()
	if said == "":
		return
	var tile := f.inlay_rect(ref)
	var at := f.board(tile.get_center()-Vector2(0,170))
	_note(c,f,Vector2(at.x,at.y),"%s: %s" % [name,said])

## 每崩一根，板下正中报一次还剩几根；崩光那一下是大字「钉子崩光了」加一圈碎木。
static func _popped(c: Control, f: Frame, left: int) -> void:
	var at := Vector2(960,855 - 11*f.power*sin(f.phase*PI))
	if left > 0:
		Cut.slab(c,Rect2(at-Vector2(110,40),Vector2(220,80)),Cut.INK)
		Cut.text(c,"%d left" % left,Rect2(at-Vector2(106,40),Vector2(212,80)),Cut.px(40),Cut.PAPER,true)
		return
	for i: int in 7:
		var d := Vector2.UP.rotated(-1.4+i*0.47)
		var u := f.phase
		Cut.cut(c,at+d*(60+u*150),at+d*(110+u*170),16*(1.05-u),Cut.ORANGE)
	Cut.slab(c,Rect2(at-Vector2(230,56),Vector2(460,112)),Cut.ORANGE)
	Cut.text(c,"Last nail out!",Rect2(at-Vector2(226,56),Vector2(452,112)),Cut.px(64),Cut.INK,true)

## 雨停的收场：两边桶里的水并排亮出来，先比、再判。对方在左、我方在右，和桶同向。
const RAIN_STOP := Rect2(560,520,800,170)

static func _rain_stop(c: Control, f: Frame) -> void:
	var judged := f.kind != "完" or f.phase >= 0.5 or f.power == 0.0
	var winner := int(f.state.winner)
	Cut.slab(c,RAIN_STOP.grow(6),Cut.INK,2)
	Cut.slab(c,RAIN_STOP,Cut.PAPER,2)
	for side: int in 2:
		var half := Rect2(RAIN_STOP.position.x+(RAIN_STOP.size.x/2 if side == 0 else 0.0)+10,RAIN_STOP.position.y+10,RAIN_STOP.size.x/2-20,RAIN_STOP.size.y-20)
		var lit := judged and winner == side
		Cut.slab(c,half,Cut.team(side) if lit else Cut.PAPER.lerp(Cut.INK,0.12),1)
		var ink := Cut.PAPER if lit else Cut.INK
		Cut.text(c,Cut.who(side),Rect2(half.position,Vector2(half.size.x,52)),Cut.px(34),ink,true)
		var amount := ("%.1f" % f.game.bucket_at(side,f.tick)).trim_suffix(".0")
		Cut.text(c,"Buckets: %s" % amount,Rect2(half.position+Vector2(0,52),Vector2(half.size.x,92)),Cut.px(64),ink,true)

static func _brief(e: Dictionary) -> String:
	match e.k:
		"口": return str({"盖":"Freeze","糊":"Slow","敞":"Speed up"}.get(e.x.how,""))
		"揭": return "Open"
		"加": return Trace.HUD.change_text(e.x,int(e.n))
		"攒":
			if e.get("x",{}).get("how")=="递":
				return "Got %d" % int(e.n) if e.s==e.o else "Sent %d" % int(e.n)
			return "Saved %d" % int(e.n)
		"吞": return "Ate %d" % int(e.n)
		_: return "Dropped %d" % int(e.n)

static func _fall(c: Control, f: Frame) -> void:
	var e := f.event
	var key := str(e.o)
	var shape := key[4]
	var n := int(e.n)
	var u := clampf((f.sec-f.score.starts[f.index]) / Score.FALL, 0,1)
	if f.power == 0.0:
		u = 0.82 if f.sec < f.score.hits[f.index] else 1.0
	var w := minf(Frame.block_width(n,shape),136)
	var h := w * (0.48 if shape in ["软","气"] else 0.98)
	var path := f.drop_path(e)
	var target := path[2]-Vector2(0,5+h/2)
	if shape == "气":
		h = Frame.gas_height(w)
		target = path[2]
	if u < 1:
		var bend := 0.42 if e.s in f.game.planks else minf(0.33,absf(path[1].x-path[0].x)/311.0)
		var p := path[0].lerp(path[1],clampf(u/maxf(0.001,bend),0,1))
		if u >= bend:
			var down := (u-bend)/(1.0-bend)
			p = path[1].lerp(target,lerpf(0.67,down*down,f.power))
		var dim := Vector2(w,h)*lerpf(0.36,1.0,smoothstep(0.0,0.53,u))
		Blocks.stamp(c,shape,p,dim,int(e.i),f.angle*u,true,false,int(key[0]))
		_speed_lines(c,p,dim,f.power)
	elif f.age("落") < 0.12:
		var pos := f.anchor(key)
		_speed_lines(c,pos,Vector2(w,h),f.power)
	if f.game.hurried.has(int(e.i)):
		# 提前触发的那一下只出几成力：在落下的块旁边写明
		_note(c,f,Vector2(target.x,target.y-h/2-40),"Early at %d%%" % int(f.game.hurried[int(e.i)]))

static func _speed_lines(c: Control, p: Vector2, size: Vector2, strength: float) -> void:
	if strength <= 0:
		return
	var q := p-Vector2(0,size.y*0.54)
	Cut.poly(c,[q.x-20,q.y-4,q.x-41,q.y-34,q.x-25,q.y-31],Cut.ORANGE)
	Cut.poly(c,[q.x+6,q.y-4,q.x+2,q.y-25,q.x+18,q.y-27],Cut.ORANGE)

static func _move(c: Control, f: Frame) -> void:
	var e := f.event
	var key := str(e.o)
	var way := str(f.x.how)
	var src := f.board(Vector2(Frame.segment(key),-57))
	var edge := minf(126, Frame.block_width(int(e.n), key[4]))
	var height := edge * (0.51 if key[4] in ["软","气"] else 0.98)
	if key in f.piles:
		src = f.anchor(key)
		var old: Rect2 = f.piles[key]
		if int(f.state.weights[key]) == int(e.n):
			edge = old.size.x
			height = old.size.y
	var dest := src
	var elapsed := f.phase
	if f.kind == "移":
		if f.sec >= f.score.hits[f.index]:
			return
		dest = f.board(Vector2(Frame.segment(f.x.to),-height/2-10))
		elapsed = f.phase/0.78
	elif way in ["漏","戳"]:
		_burst(c,f.board(Vector2(Frame.segment(key),119)),f.phase,Cut.ME)
		return
	elif way == "吞":
		if f.sec >= f.score.hits[f.index]:
			return
		dest = f.anchor(e.s)
		elapsed = f.phase/0.68
	else:
		var dir := Frame.sign_side(int(key[0]))
		dest = Vector2(960+dir*(584 if way == "滚" else absf(Frame.segment(key))),f.sea)
		# 关动效时，保留掉水前的位置，再直接切到水花。中途定格会压住板下的臂倒计时。
		if not f.power and f.sec < f.score.hits[f.index]:
			Blocks.stamp(c,key[4],src,Vector2(edge,height),int(e.i),f.angle,false,false,int(key[0]))
			return
		if f.sec >= f.score.hits[f.index]:
			_splash(c,dest,(f.phase-0.68)/0.32 if f.power else 0.5)
			return
		elapsed = f.phase/0.68
	_travel(c,f,key,src,dest,Vector2(edge,height),elapsed)

static func _travel(c: Control, f: Frame, key: String, src: Vector2, dest: Vector2, dim: Vector2, u: float) -> void:
	var rolling: bool = f.x.how == "滚"
	var shift := u*u if rolling else smoothstep(0,1,u)
	var p := src.lerp(dest,shift)
	var spin := 0.0
	if rolling:
		spin = (p.x-src.x) / maxf(10,dim.x*0.5)
	elif f.x.how == "裂":
		spin = 1.3*u*signf(dest.x-src.x)
	if f.kind == "减" and f.x.how != "吞":
		p.x = lerpf(src.x,dest.x,u*u) + signf(src.x-960)*sin(u*PI)*43
		p.y = lerpf(src.y,dest.y,pow(u,3)) + (p.x-src.x)*tan(f.angle)*(1-u)
		spin = signf(src.x-960)*(u*u*3.1 + u*0.4) if rolling else u*1.8
	else:
		p.y -= sin(u*PI)*(5 if rolling else 68)
	p = src.lerp(dest,0.57).lerp(p,f.power)
	if f.kind == "减" and f.x.how not in ["吞","漏","戳"]:
		if key[4] == "圆":
			c.draw_arc(p,dim.x*0.52,0,TAU,25,Cut.PAPER,6.0)
		else:
			Cut.place(c,p,f.angle+spin*f.power)
			Cut.slab(c,Rect2(-dim/2,dim).grow(4),Cut.PAPER)
			Cut.place(c,Vector2.ZERO)
	var side := (0 if p.x>=f.center.x else 1) if f.kind=="移" else int(key[0])
	Blocks.stamp(c,key[4],p,dim,int(f.event.i),f.angle+spin*f.power,false,false,side)
	Cut.cut(c,p-Vector2(signf(dest.x-src.x)*dim.x*0.8,14),p,10,Cut.FOE)

static func _join(c: Control, start: Vector2, end: Vector2, u: float) -> void:
	var mid := Vector2((start.x+end.x)/2,403)
	var tail := start.lerp(mid,minf(u*2,1))
	Cut.cut(c,start,tail,9,Cut.INK)
	if u > 0.5:
		Cut.cut(c,mid,mid.lerp(end,(u-0.5)*2),11,Cut.INK)

static func _reaction(c: Control, f: Frame) -> void:
	var e := f.event
	var id := int(e.c)
	if id < 0 or f.has_path():
		return
	var cause: Dictionary = f.score.events[id]
	var ref := str(cause.o) if cause.o in f.items or str(cause.o).contains("/") else str(cause.s)
	if cause.k == "声":
		ref = str(cause.o)
	var target := f.anchor(e.s,"open")
	var start := f.anchor(ref)
	if cause.k == "涨":
		start = Vector2(target.x,f.sea)
	var shorten := clampf((int(e.lv)-1)*0.12,0,0.4)
	_join(c,start.lerp(target,shorten),target,minf(1,f.phase/0.38))
	if f.action.is_empty():
		_note(c,f,Vector2(target.x,422),"Trigger")

static func _tool(c: Control, f: Frame) -> void:
	var p := f.anchor(f.event.o)
	match f.kind:
		"钉": Blocks.nail(c,p-Vector2(0,(1.0-f.phase)*127),1.0,0,true)
		"挡":
			Cut.slab(c,Rect2(p+Vector2(26,-43),Vector2(23,97)),Cut.FOE)
			_note(c,f,p-Vector2(0,78),"Wall")
		"粘":
			for i: int in 3:
				Cut.cut(c,p+Vector2(i*10,0), p+Vector2(57+i*9+29*f.phase,49),11,Cut.FOE)
			_note(c,f,p-Vector2(0,78),"Stuck")
		"变":
			var dir := 1 if f.phase < 0.5 else -1
			var q := p + Vector2(dir*58, -87 + fposmod(f.phase,0.5)*181)
			Cut.cut(c,q-Vector2(16*dir,24),q+Vector2(45*dir,56),23,Cut.PAPER)
			_burst(c,p,f.phase,Cut.FOE)

static func _threshold(c: Control, f: Frame) -> void:
	for ref: String in f.items:
		var card: Dictionary = f.game.cards[ref]
		var trigger := int(f.event.n) * Frame.sign_side(int(card.side))
		var word := "You lead" if trigger == 1 else ("They lead" if trigger == -1 else "Even")
		var effects := str(card.get("text","")) + str(card.get("lines",[]))
		var old := "Lower" if trigger == 1 else ("Higher" if trigger == -1 else "Even")
		if word in effects or old in effects:
			var a := f.anchor(ref,"hook")
			Cut.cut(c,a-Vector2(22,11),a+Vector2(28,2),16,Cut.PAPER)

## 试玩四（乙 0810）：「两秒」「同链」是规则内部为什么没生效，玩家用不上，不画；
## 同一件最近一秒多只留最新一条。签放在等级牌下面一点，不压住它（乙 0768）。
static func notice_shown(e: Dictionary) -> bool:
	return e.k in ["没成","到头"] and not Score.quiet_miss(e)

static func _notices(c: Control, f: Frame) -> void:
	var shown := {}
	for i: int in range(f.index,-1,-1):
		var e: Dictionary = f.score.events[i]
		if f.sec-f.score.starts[i] > 1.0:
			break
		if not notice_shown(e) or shown.has(e.s) or not f.score.first_notice(i):
			continue
		shown[e.s] = true
		var p := f.anchor(e.s)
		# 写出是哪件的效果、换成人话（第六轮试玩二 5）：「冰屋：没有能封的」；同一件同一句一晚只冒一次
		_note(c,f,Vector2(p.x,446),MissWords.line_of(f.game,e))

static func _note(c: Control, f: Frame, p: Vector2, line: String) -> void:
	var width := maxf(71,Cut.body().get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,Cut.px()).x+24)
	var at := Vector2(clampf(p.x,width/2+6,1914-width/2),p.y)
	var box := Rect2(at-Vector2(width/2,21),Vector2(width,43))
	var choices: Array[float] = [box.position.x]
	for other: Rect2 in f.notes:
		choices.append(other.end.x+10)
		choices.append(other.position.x-width-10)
	var best := INF
	var top := box.position.y
	# 同一行左右都让不开（横幅正好在这一行），往下挪一行再找
	for dy: float in [0.0,52.0,104.0]:
		for x: float in choices:
			var test := Rect2(Vector2(x,top+dy),box.size)
			if x < 4 or test.end.x > 1916 or absf(test.get_center().x-p.x) >= best:
				continue
			if f.notes.any(func(old: Rect2) -> bool: return old.grow(7).intersects(test)):
				continue
			box = test
			best = absf(test.get_center().x-p.x)
		if best < INF:
			break
	if best > 40 and not f.has_path():
		Cut.cut(c,Vector2(p.x,p.y-25),box.get_center(),8,Cut.INK)
	f.notes.append(box)
	Cut.slab(c,box,Cut.INK)
	Cut.text(c,line,box,Cut.px(),Cut.PAPER,true)

static func _burst(c: Control, p: Vector2, u: float, color: Color) -> void:
	for i: int in 3:
		var d := Vector2.UP.rotated(-0.78+i*0.81)
		Cut.cut(c,p+d*(18+u*64),p+d*(76+u*60),14*(1.01-u),color)

static func _splash(c: Control, p: Vector2, u: float) -> void:
	Cut.place(c,p,0,Vector2(1,0.4+0.6*sin(u*PI)))
	Cut.poly(c,[-97,2,-114,-68,-49,-17,-45,-80,-19,-65,2,-117,17,-83,22,-33,78,-67,48,-12,122,7],Cut.WATER)
	Cut.cut(c,Vector2(-19,-45),Vector2(12,-9),9)
	Cut.place(c,Vector2.ZERO)

static func _drain(c: Control, f: Frame) -> void:
	var dir := Frame.sign_side(int(f.state.winner))
	var u := clampf(f.age("完")/0.62,0,1) if f.power else 1.0
	var start := f.board(Vector2(-dir*485,46))
	var end := f.board(Vector2(dir*749,52))
	var head := start.lerp(end,u)
	var tail := start.lerp(end,maxf(0,u-0.67))
	Cut.cut(c,tail,head,26,Cut.WATER)
	if u > 0.92:
		Cut.cut(c,head,f.bucket(f.state.winner)+Vector2(0,74),21,Cut.WATER)
