class_name BattleEffects
extends RefCounted

const Cut := preload("res://src/view/common/cut_theme.gd")
const Frame := preload("res://src/view/battle/battle_frame.gd")
const Blocks := preload("res://src/view/battle/block_print.gd")
const Score := preload("res://src/view/battle/battle_score.gd")

static func draw(c: Control, f: Frame) -> void:
	f.notes.clear()
	if f.state.winner >= 0 and f.state.why == "数满":
		_drain(c,f)
	if not f.event:
		_notices(c,f)
		return
	var e := f.event
	match f.kind:
		"应": _reaction(c,f)
		"落": _fall(c,f)
		"移", "减": _move(c,f)
		"灌", "溢", "抽", "白流": _pour(c,f)
		"挡", "粘", "变", "钉": _tool(c,f)
		"加", "口", "揭","攒","吞","倒":
			var to := f.anchor(e.o, "mouth" if f.kind in ["口","揭"] else "center")
			if e.s in f.items and e.s != e.o:
				_join(c, f.anchor(e.s),to, f.phase)
			var word := _brief(e)
			_note(c,f,Vector2(to.x,421),word)
		"崩":
			var p := f.board(Vector2(-604+56*int(e.n),32))
			p += Vector2(-88*f.phase,-210*sin(f.phase*2.25)) * f.power
			Blocks.nail(c,p,1.3, -5*f.phase*f.power)
		"姿态": _threshold(c,f)
		"潮":
			_note(c,f,Vector2(754,f.sea-56),"赶潮" if e.n > 0 else "退潮")
	_notices(c,f)

static func _brief(e: Dictionary) -> String:
	match e.k:
		"口": return str(e.x.how)+"住" if e.x.how != "敞" else "敞开"
		"揭": return "揭开"
		"加": return "+%d" % int(e.n) if int(e.n) else str(e.x.get("tag",""))
		_: return "%s %d" % [e.k,int(e.n)]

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
	var start := f.anchor(e.s,"open") if e.s in f.items else Vector2(960+Frame.segment(key),390)
	if f.x.get("how") == "糊掉下来":
		var reveal := f.previous("揭")
		if reveal:
			start = f.anchor(reveal.o,"mouth")
	var target := f.board(Vector2(Frame.segment(key),-11-h/2))
	if shape == "气":
		h = Frame.gas_height(w)
		start = f.board(Vector2(Frame.segment(key),210))
		target = f.board(Vector2(Frame.segment(key),f.gas_top(key)+h/2))
	if u < 1:
		var local := (start-f.center).rotated(-f.angle)
		# 常规落块先沿开口垂直下坠，触板才按日志并进同形的堆。
		# 梢段越过水斗和指定落在别段的特例，提前把路线收回段内。
		if absf(local.x) < 676 and absf(local.x-Frame.segment(key)) < 225 and shape != "气":
			target.x = start.x
			target.y = f.center.y + tan(f.angle)*(start.x-960) - 10-h/2
		var p := start.lerp(target,lerpf(0.75,u*u,f.power))
		var dim := Vector2(w,h)*lerpf(0.6,1.0,smoothstep(0.0,0.38,u))
		Blocks.stamp(c,shape,p,dim,int(e.i),f.angle*u,true)
		_speed_lines(c,p,dim,f.power)
	elif f.age("落") < 0.12:
		var pos := f.anchor(key)
		_speed_lines(c,pos,Vector2(w,h),f.power)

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
			Blocks.stamp(c,key[4],src,Vector2(edge,height),int(e.i),f.angle)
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
			c.draw_set_transform(p,f.angle+spin*f.power)
			Cut.slab(c,Rect2(-dim/2,dim).grow(4),Cut.PAPER)
			c.draw_set_transform(Vector2.ZERO)
	Blocks.stamp(c,key[4],p,dim,int(f.event.i),f.angle+spin*f.power,false)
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
	if id < 0:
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
	_note(c,f,Vector2(target.x,422),"跟着响")

static func _pour(c: Control, f: Frame) -> void:
	var e := f.event
	var origin := str(e.s)
	if f.kind == "溢":
		for i: int in range(f.index-1,-1,-1):
			var prior: Dictionary = f.score.events[i]
			if prior.c != e.c:
				break
			if prior.k in ["灌","溢"]:
				origin = prior.o
				break
	var a := f.anchor(origin,"mouth")
	var b := f.anchor(e.o,"mouth")
	if f.kind == "抽":
		a = f.anchor(e.o)
		b = f.anchor(e.s,"mouth")
	if f.kind == "白流":
		b = Vector2(960+Frame.sign_side(int(origin[0]))*938,f.sea)
	var path := PackedVector2Array()
	for i: int in 13:
		var u := i / 12.0 * minf(1, f.phase*1.55+0.1)
		var p := a.lerp(b,u)
		p.y -= sin(u*PI)*minf(90,absf(a.x-b.x)*0.3)
		if f.kind == "白流":
			var edge := Vector2(b.x,369)
			p = a.lerp(edge,u*3.0) if u < 1.0/3 else edge.lerp(b,(u-1.0/3)*1.5)
		path.append(p)
	c.draw_polyline(path,Cut.INK,17)
	c.draw_polyline(path,Cut.WATER,11)
	var tip := path[path.size() >> 1]
	var drop := tip.lerp(Vector2(tip.x+13,f.sea),f.phase*f.phase)
	Cut.poly(c,[drop.x,drop.y-19,drop.x+8,drop.y,drop.x+1,drop.y+7,drop.x-7,drop.y],Cut.WATER)
	_note(c,f,Vector2(a.x if f.kind == "白流" else b.x,421),"白流" if f.kind == "白流" else "%s %d滴" % [f.kind,int(e.n)])

static func _tool(c: Control, f: Frame) -> void:
	var p := f.anchor(f.event.o)
	match f.kind:
		"钉": Blocks.nail(c,p-Vector2(0,(1.0-f.phase)*127),1.2,0)
		"挡":
			Cut.slab(c,Rect2(p+Vector2(26,-43),Vector2(23,97)),Cut.FOE)
			_note(c,f,p-Vector2(0,78),"挡")
		"粘":
			for i: int in 3:
				Cut.cut(c,p+Vector2(i*10,0), p+Vector2(57+i*9+29*f.phase,49),11,Cut.FOE)
			_note(c,f,p-Vector2(0,78),"粘")
		"变":
			var dir := 1 if f.phase < 0.5 else -1
			var q := p + Vector2(dir*58, -87 + fposmod(f.phase,0.5)*181)
			Cut.cut(c,q-Vector2(16*dir,24),q+Vector2(45*dir,56),23,Cut.PAPER)
			_burst(c,p,f.phase,Cut.FOE)

static func _threshold(c: Control, f: Frame) -> void:
	for ref: String in f.items:
		var card: Dictionary = f.game.cards[ref]
		var trigger := int(f.event.n) * Frame.sign_side(int(card.side))
		var word := "低" if trigger == 1 else ("高" if trigger == -1 else "平")
		var effects := str(card.get("text","")) + str(card.get("lines",[]))
		if word in effects:
			var a := f.anchor(ref,"hook")
			Cut.cut(c,a-Vector2(22,11),a+Vector2(28,2),16,Cut.PAPER)

static func _notices(c: Control, f: Frame) -> void:
	var shown := {}
	for i: int in range(f.index,-1,-1):
		var e: Dictionary = f.score.events[i]
		if f.sec-f.score.starts[i] > 1.2:
			break
		if e.k not in ["没成","到头"] or shown.has(e.s):
			continue
		shown[e.s] = true
		var p := f.anchor(e.s)
		_note(c,f,Vector2(p.x,421),str(e.x.why))

static func _note(c: Control, f: Frame, p: Vector2, line: String) -> void:
	var width := maxf(71,Cut.body().get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,Cut.px()).x+24)
	var at := Vector2(clampf(p.x,width/2+6,1914-width/2),p.y)
	var box := Rect2(at-Vector2(width/2,21),Vector2(width,43))
	var choices: Array[float] = [box.position.x]
	for other: Rect2 in f.notes:
		choices.append(other.end.x+10)
		choices.append(other.position.x-width-10)
	var best := INF
	for x: float in choices:
		var test := Rect2(Vector2(x,box.position.y),box.size)
		if x < 4 or test.end.x > 1916 or absf(test.get_center().x-p.x) >= best:
			continue
		if f.notes.any(func(old: Rect2) -> bool: return old.grow(7).intersects(test)):
			continue
		box = test
		best = absf(test.get_center().x-p.x)
	if best > 40:
		Cut.cut(c,Vector2(p.x,p.y-25),box.get_center(),8,Cut.INK)
	f.notes.append(box)
	Cut.slab(c,box,Cut.INK)
	Cut.text(c,line,box,Cut.px(),Cut.PAPER,true)

static func _burst(c: Control, p: Vector2, u: float, color: Color) -> void:
	for i: int in 3:
		var d := Vector2.UP.rotated(-0.78+i*0.81)
		Cut.cut(c,p+d*(18+u*64),p+d*(76+u*60),14*(1.01-u),color)

static func _splash(c: Control, p: Vector2, u: float) -> void:
	c.draw_set_transform(p,0,Vector2(1,0.4+0.6*sin(u*PI)))
	Cut.poly(c,[-97,2,-114,-68,-49,-17,-45,-80,-19,-65,2,-117,17,-83,22,-33,78,-67,48,-12,122,7],Cut.WATER)
	Cut.cut(c,Vector2(-19,-45),Vector2(12,-9),9)
	c.draw_set_transform(Vector2.ZERO)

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
