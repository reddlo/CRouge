class_name BattleBoard
extends RefCounted

const Cut := preload("res://src/view/common/cut_theme.gd")
const Frame := preload("res://src/view/battle/battle_frame.gd")
const Blocks := preload("res://src/view/battle/block_print.gd")

static func draw(c: Control, f: Frame, margin: Vector2) -> void:
	var paper := Cut.PAPER.lerp(Cut.INK, 0.107)
	c.draw_rect(Rect2(-margin,Cut.BASE+2*margin).grow(2),paper)
	_support(c)
	_plank(c, f)
	_inlays(c, f)
	Blocks.piles(c, f)
	_sea(c, f, margin)
	_rack(c, f)
	_nails(c, f)
	_leverage(c, f)

static func _inlays(c: Control, f: Frame) -> void:
	for ref: String in f.game.planks:
		var plank: Dictionary = f.game.planks[ref]
		var tile := f.inlay_rect(ref)
		var at := f.board(tile.get_center())
		var hit := f.focus == ref
		var tilt := f.inlay_pulse(ref)*Frame.sign_side(int(plank.side))*0.058
		Cut.place(c,at,f.angle+tilt)
		var box := Rect2(-tile.size/2,tile.size)
		var fill := Cut.ORANGE if hit else (Cut.PAPER if ref == f.hover else Cut.team(int(plank.side)))
		Cut.slab(c,box.grow(3),Cut.INK)
		Cut.slab(c,box,fill,plank.slot)
		var ink := Cut.INK if hit or ref == f.hover else Cut.PAPER
		# 板材牌左头刻上和分量签同一组口：直口是我的，两道斜口是对面的，不靠颜色也分得出。
		notches_at(c,int(plank.side),Vector2(box.position.x+13,0),ink)
		Cut.text(c,plank.name,box.grow_individual(-24,-2,-2,-2),Cut.px(26),ink,true)
	Cut.place(c,Vector2.ZERO)

## 这一刻板前要亮哪几段的倍数牌（含 battle_trace 画的橙色那块）。
static func _tabs(f: Frame) -> Dictionary:
	var focus := f.hover
	if f.kind in ["落","移","减"] and not focus.contains("/"):
		focus = str(f.event.o)
	elif not focus.contains("/") and f.age("减") < 0.95 and f.previous("减").x.how in ["滚","敲","裂","推"]:
		focus = str(f.previous("减").o)
	# 刻线那一段由 battle_trace 画橙色段牌，这里不再叠一块墨色的。
	var lit := ""
	var act: Dictionary = f.action
	if f.has_path() and str(act.get("k","")) in ["落","移","减","钉","变"]:
		lit = str(act.x.to if act.k == "移" else act.o).left(4)
	var ink: Array[String] = []
	for side: int in 2:
		for seg: int in range(1,4):
			var key := "%d/%d/" % [side,seg]
			if key != lit and (f.alt or (focus.contains("/") and (focus+"/").begins_with(key))):
				ink.append(key)
	return {"ink":ink,"lit":lit}

static func _leverage(c: Control, f: Frame) -> void:
	for key: String in _tabs(f).ink:
		var has_wood: bool = key.left(3) in f.game.wood_by_segment
		var p := f.board(Vector2(Frame.segment(key),27 if has_wood else 55))
		Cut.place(c,p,f.angle)
		var box := Rect2(-51,-19,102,38) if has_wood else Rect2(-55,-29,110,58)
		Cut.slab(c,box,Cut.INK,1)
		Cut.text(c,f.game.factor(key),box.grow_individual(30,0,30,0),Cut.px(25 if has_wood else 35),Cut.PAPER,true)
	Cut.place(c,Vector2.ZERO)

static func _rack(c: Control, f: Frame) -> void:
	for side: int in 2:
		var rail := f.rails[side]
		Cut.place(c,Vector2(960+Frame.sign_side(side)*Frame.RACK_INSET,Frame.RACK),0, Vector2(Frame.sign_side(side),1))
		var w := rail[-1]
		Cut.poly(c, [-6,-13,w+10,-11,w+4,17,-2,16])
		for i: int in rail.size()-1:
			var x := (rail[i] + rail[i+1])*0.5
			if rail[i+1]-rail[i] < 55:
				Cut.cut(c,Vector2(x-3,-10),Vector2(x+1,7),6,Cut.PAPER)
				continue
			Cut.poly(c, [x-14,-12,x+15,-13,x+12,5,x-12,4], Cut.team(side))
			c.draw_rect(Rect2(x-4,-14,8,12), Cut.PAPER)
		Cut.place(c,Vector2.ZERO)
	for ref: String in f.items:
		var hook := f.anchor(ref,"hook") + Vector2(0,4)
		c.draw_line(Vector2(hook.x,Frame.RACK+8),hook,Cut.INK,7)
		Cut.slab(c,Rect2(hook-Vector2(10,13),Vector2(21,18)),Cut.INK)
		var mouth := f.anchor(ref,"mouth")
		if absf(hook.x - mouth.x) < 25:
			mouth.x += 23
		var w: Dictionary = f.state.water.get(ref,{})
		if w and int(w.rate) and f.tick >= int(w.since) and f.game.water_at(ref,f.tick) < w.cap:
			_rain(c,mouth,f.tick,mini(3, int(f.game.cards[ref].cells)+1),int(w.rate), f.power)

static func focus_pair(c: Control, f: Frame) -> void:
	if not f.items.has(f.hover):
		return
	for ref: String in [f.hover,f.opposite(f.hover)]:
		if ref.is_empty():
			continue
		var rect: Rect2 = f.items[ref].get_rect().grow(-1)
		var dye := Cut.team(int(f.game.cards[ref].side))
		for dx: int in [0,1]:
			for dy: int in [0,1]:
				var at := rect.position+rect.size*Vector2(dx,dy)
				var bar := at+Vector2((1-2*dx)*minf(31,rect.size.x*0.34),0)
				var leg := at+Vector2(0,(1-2*dy)*36)
				c.draw_polyline(PackedVector2Array([bar,at,leg]),Cut.PAPER,12)
				c.draw_polyline(PackedVector2Array([bar,at,leg]),dye,7)
		if ref!=f.hover:
			var label := Rect2(rect.get_center().x-48,rect.position.y-34,96,33)
			Cut.slab(c,label,dye)
			Cut.text(c,"正对面",label,24,Cut.PAPER,true)

static func _rain(c: Control, p: Vector2, tick: float, count: int, rate: int, power: float) -> void:
	var h := clampf(p.y-Frame.RACK-22, 12, 60)
	for j: int in count:
		var dx := float(j - 1) * 15
		var offset := fposmod(tick*0.34*rate*0.01 + j*0.39,1.0)
		var y := p.y - 4 - offset * power * h * 0.37
		var length := h*(0.45 if j != 1 else 0.68)
		var x := p.x+dx
		Cut.poly(c, [x-3,y-length,x+1,y-length-5,x+6,y-6,x+3,y+2,x-5,y-1], Cut.WATER)

static func _support(c: Control) -> void:
	Cut.poly(c, [590,978,745,879,856,747,928,733,979,769,1031,749,1062,764,1195,939,1245,980])
	Cut.poly(c, [777,875,850,829,1087,834,1115,872],Cut.FOE)
	Cut.poly(c, [728,907,758,884,1116,883,1133,902],Cut.PAPER)
	Cut.poly(c, [712,924,1111,917,1157,944,651,955],Cut.FOE)
	Cut.cut(c,Vector2(804,853),Vector2(1092,843),12,Cut.INK)
	for i: int in 4:
		var x := 885.0 + i * 40
		Cut.poly(c,[x,795,x+12,791,x+24,798,x+17,811,x+4,810],Cut.PAPER)

static func _plank(c: Control, f: Frame) -> void:
	Cut.place(c,f.center,f.angle)
	Cut.poly(c, [-748,0,-688,2,-628,-2,-395,1,-160,-1,45,-4,301,0,475,-3,694,1,
		749,-2,740,42,752,60,727,70,746,81,739,105,618,110,553,106,413,113,299,104,
		118,111,-40,106,-191,101,-246,111,-615,114,-702,118,-745,107,-738,74,-751,54,-735,45])
	Cut.poly(c, [-508,86,-376,79,-416,88,-354,90,-494,96],Cut.FOE)
	Cut.poly(c, [146,50,431,20,398,30,491,34,370,45],Cut.FOE)
	Cut.cut(c,Vector2(-578,39),Vector2(-336,31),14)
	Cut.cut(c,Vector2(-503,57),Vector2(-396,47),8)
	Cut.cut(c,Vector2(42,82),Vector2(247,72),9)
	Cut.cut(c,Vector2(462,20),Vector2(595,12),8)
	for side: int in 2:
		var dir := Frame.sign_side(side)
		Cut.place(c,f.center,f.angle,Vector2(dir,1))
		Cut.poly(c,[612,6,738,4,756,32,746,76,752,100,636,109,620,84],Cut.team(side))
		Cut.poly(c,[645,35,682,24,721,48,714,80,687,94,650,85,638,54])
		Cut.poly(c,[658,43,683,39,703,53,699,72,671,76,655,62],Cut.team(side))
		for j: int in [1,2]:
			var x := 8 + j*Frame.SEG
			Cut.poly(c,[x-12,1,x+7,0,x,17],Cut.PAPER)
	Cut.place(c,Vector2.ZERO)

## 钉子旁只标个数；「先把钉子崩开」由顶上横幅说。
static func _nails(c: Control, f: Frame) -> void:
	var count := int(f.state.nails)
	for i: int in count:
		var p := f.board(Vector2(-604+56*i,32))
		Cut.slab(c,Rect2(p-Vector2(16,11),Vector2(33,37)),Cut.FOE)
		Blocks.nail(c,p,1.18,-0.11 if i%2 else 0.1)
	if count > 0:
		# 钉在对面梢段的板前。那一段亮倍数牌时让给牌子，钉子本身仍看得见。
		var tabs := _tabs(f)
		if "1/3/" in tabs.ink or tabs.lit == "1/3/":
			return
		var tag := f.board(Vector2(-604+56*count-6,32))
		Cut.slab(c,Rect2(tag-Vector2(0,13),Vector2(46,40)),Cut.INK)
		Cut.text(c,"×%d" % count,Rect2(tag-Vector2(0,13),Vector2(46,40)),Cut.px(26),Cut.PAPER,true)

## 压牌钉在板子前沿，掉水的块从牌后过。暂停在半空时仍能读出倒计时。
## 试玩四（甲 0594、乙 0810）：牌子各占自己那一段的正下方，不左右让位，不越过别段的木板名、桶的刻度；
## 内侧（挨着支点）、同一段两块、或整块会压到水面时，缩成一行小签「×+1 3.8 秒」。
const LEVER_FULL := Vector2(220,66)
const LEVER_CHIP := Vector2(160,56)
const LEVER_POINT := 12.0   # 牌子刚出来的 1.2 秒，从弄出它的那件物品拉一道线指过来

## 两行写开，不让「×+1」和秒数粘成一个数（试玩五 0119、0495）。
static func lever_lines(note: Dictionary, compact: bool) -> PackedStringArray:
	return PackedStringArray([str(note.short if compact else note.head),str(note.left)])

static func draw_levers(c: Control, f: Frame) -> void:
	var per_seg := {}
	for key: String in f.state.arms:
		per_seg[key.left(4)] = int(per_seg.get(key.left(4),0))+1
	for key: String in f.state.arms:
		var note := f.game.lever_note(key,f.tick)
		var seg := key.left(4)
		var two := int(per_seg[seg]) > 1
		var row := int(key.ends_with("1")) if two else 0
		var x := Frame.segment(key)
		var compact := key[2] == "1" or two
		if f.board(Vector2(x,101+LEVER_FULL.y)).y > f.sea-6:
			compact = true
		if key[2] == "1":
			# 内侧小牌往外靠，让开支点
			x += Frame.sign_side(int(key[0]))*40
		var size := LEVER_CHIP if compact else LEVER_FULL
		var at := f.board(Vector2(x,101+row*(LEVER_CHIP.y+4)))
		Cut.place(c,at,f.angle)
		var color := Cut.team(note.side)
		var w := size.x/2
		Cut.poly(c,[-w,0,w,-3,w-2,size.y,-w+2,size.y-1],color)
		var lines := lever_lines(note,compact)
		var half := size.y/2
		Cut.text(c,lines[0],Rect2(-w+4,0,size.x-8,half+2),Cut.px(24 if not compact else 22),Cut.PAPER,true)
		Cut.text(c,lines[1],Rect2(-w+4,half-1,size.x-8,half),Cut.px(21),Cut.PAPER,false)
		Cut.place(c,Vector2.ZERO)
		if float(note.age) < LEVER_POINT and (f.items.has(str(note.from)) or str(note.from) in f.game.planks):
			var tip := f.board(Vector2(x,101)) + Vector2(0,-4)
			Cut.cut(c,f.anchor(str(note.from)),tip,7,color)
			Cut.poly(c,[tip.x-13,tip.y-16,tip.x+13,tip.y-16,tip.x,tip.y+2],color)

static func _sea(c: Control, f: Frame, margin: Vector2) -> void:
	var y := f.sea
	var bottom := 1084+margin.y
	Cut.poly(c,[-margin.x-3,y+2,91,y-3,205,y+1,474,y,669,y-3,740,y+4,918,y-3,1297,y,1543,y-3,
		1782,y+4,1923+margin.x,y-1,1923+margin.x,bottom,-margin.x-3,bottom], Cut.WATER)
	for i: int in 4:
		var x := 360 + i*400
		var q := Vector2(x, y+18+(i%2)*12)
		Cut.cut(c,q,q+Vector2(124+i*13,-7),9,Cut.PAPER)
		if f.waves > 0.0:
			var height := (15.0 + f.power * 5.0 * sin(f.sec*16+i)) * f.waves
			Cut.poly(c,[x-68,y+6,x-22,y-height,x+18,y-3,x+64,y-height*0.6,x+94,y+5],Cut.WATER)
			Cut.cut(c,q-Vector2(12,height),q+Vector2(62,-height-3),6,Cut.PAPER)

## 在当前画笔位置下刻敌我口（不改画笔），给转着的板材牌用。
static func notches_at(c: Control, side: int, at: Vector2, color: Color) -> void:
	var k := 0.6
	if side==0:
		Cut.poly(c,[at.x-5*k,at.y-10*k*1.5,at.x+5*k,at.y-10*k*1.5,at.x+5*k,at.y+10*k*1.5,at.x-5*k,at.y+10*k*1.5],color)
	else:
		Cut.poly(c,[at.x-3*k,at.y-15*k,at.x+4*k,at.y-15*k,at.x-8*k,at.y+15*k,at.x-14*k,at.y+15*k],color)
		Cut.poly(c,[at.x+8*k,at.y-15*k,at.x+14*k,at.y-15*k,at.x+3*k,at.y+15*k,at.x-4*k,at.y+15*k],color)
