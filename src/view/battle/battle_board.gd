class_name BattleBoard
extends RefCounted

const Cut := preload("res://src/view/common/cut_theme.gd")
const Frame := preload("res://src/view/battle/battle_frame.gd")
const Parts := preload("res://src/view/battle/battle_parts.gd")
const Blocks := preload("res://src/view/battle/block_print.gd")
const ItemView := preload("res://src/view/common/item_view.gd")

## 整张底图分三层画（性能 12-28）：底层（纸、支架、板、板材签、块堆、水、挂钩）每帧画；横杆不动，
## 单独一层，格子变了才重画；面层（水滴、钉子、倍数牌）每帧画。三层叠起来跟原来一张画的顺序一样。
static func draw(c: Control, f: Frame, margin: Vector2) -> void:
	draw_back(c, f, margin)
	rack_still(c, f)
	draw_front(c, f)

static func draw_back(c: Control, f: Frame, margin: Vector2) -> void:
	var paper := Cut.PAPER.lerp(Cut.INK, 0.107)
	c.draw_rect(Rect2(-margin,Cut.BASE+2*margin).grow(2),paper)
	_support(c)
	_plank(c, f)
	var t := FrameCost.begin()
	_inlays(c, f)
	FrameCost.add("·板材签", t)
	t = FrameCost.begin()
	Blocks.piles(c, f)
	FrameCost.add("·块堆", t)
	t = FrameCost.begin()
	_sea(c, f, margin)
	FrameCost.add("·水", t)
	t = FrameCost.begin()
	for ref: String in f.items:
		_hook(c, f, ref)   # 物品晃，挂钩跟着动；压在横杆底下
	FrameCost.add("·挂钩", t)

static func draw_front(c: Control, f: Frame) -> void:
	_rain_all(c, f)
	var t := FrameCost.begin()
	_nails(c, f)
	FrameCost.add("·钉子", t)
	t = FrameCost.begin()
	_leverage(c, f)
	FrameCost.add("·倍数牌", t)

## 木板签：木板的小图标，外面一圈敌我色；触发时再套一圈橙边（同物品）。画出来不到 48 像素就换只留主部件的简版。
## 名字和效果放进悬停详情（plank_tip）。
const PLANK_ICONS := "res://assets/art/marks/planks/"
const PLANK_SMALL := "res://assets/art/marks/planks_small/"
const INLAY := 56.0
const INLAY_LINE := 3.0

static var _icons: Dictionary = {}

## 图要留住引用：画的命令到渲染时才用到贴图，局部变量一出作用域贴图就被释放，画出来是一块白。
static func plank_icon(id: String, small: bool) -> Texture2D:
	var key := id + ("#s" if small else "")
	if _icons.has(key):
		return _icons[key]
	var path := (PLANK_SMALL if small else PLANK_ICONS) + id + ".png"
	if not ResourceLoader.exists(path):
		path = PLANK_ICONS + id + ".png"
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_icons[key] = tex
	return tex

static func _screen_scale(c: CanvasItem) -> float:
	var vp := c.get_viewport()
	var px := 1080.0
	if vp is Window:
		px = float((vp as Window).size.y)
	elif vp is SubViewport:
		px = float((vp as SubViewport).size.y)
	return px / 1080.0

static func _inlays(c: Control, f: Frame) -> void:
	var small := INLAY * _screen_scale(c) < 48.0
	for ref: String in f.game.planks:
		var plank: Dictionary = f.game.planks[ref]
		var tile := f.inlay_rect(ref)
		var at := f.board(tile.get_center())
		var hit := f.focus == ref
		var tilt := f.inlay_pulse(ref)*Frame.sign_side(int(plank.side))*0.058
		Cut.place(c,at,f.angle+tilt)
		var box := Rect2(-Vector2.ONE*INLAY/2, Vector2.ONE*INLAY)
		var tex := plank_icon(str(plank.get("id","")), small)
		if tex == null:
			# 没有图标的旧板：照旧写名字
			Cut.slab(c,Rect2(-tile.size/2,tile.size),Cut.team(int(plank.side)),plank.slot)
			Cut.text(c,plank.name,Rect2(-tile.size/2,tile.size).grow(-2),Cut.px(26),Cut.PAPER,true)
			continue
		# 板是墨色的，图标也是墨线：垫一块纸色方牌才看得清，外面一圈敌我色；触发时再套一圈橙边
		if hit:
			c.draw_rect(box.grow(INLAY_LINE + 2 + ItemView.RING), Cut.ORANGE)
		c.draw_rect(box.grow(INLAY_LINE + 2), Cut.team(int(plank.side)) if ref != f.hover else Cut.ORANGE)
		c.draw_rect(box.grow(2), Cut.PAPER)
		c.draw_texture_rect(tex, box, false)
		# 去色也分得开：左下角刻敌我口（直口我方、两道斜口对方）
		notches_at(c,int(plank.side),Vector2(box.position.x+5,box.end.y-6),Cut.INK)
	Cut.place(c,Vector2.ZERO)

## 沿图标外形外扩一圈、整块涂色垫在图标后面（同物品的橙边、块的外线）。
static func _ring(c: CanvasItem, tex: Texture2D, box: Rect2, width: float, color: Color) -> void:
	for norm: PackedVector2Array in ItemView.ring_of(tex):
		var pts := PackedVector2Array()
		for q: Vector2 in norm:
			pts.append(box.position + q * box.size)
		for grown: PackedVector2Array in Geometry2D.offset_polygon(pts, width, Geometry2D.JOIN_ROUND):
			if Geometry2D.is_polygon_clockwise(grown) != Geometry2D.is_polygon_clockwise(pts):
				continue
			if not Geometry2D.triangulate_polygon(grown).is_empty():
				c.draw_colored_polygon(grown, color)

## 悬停（暂停时）木板：左边放大图标，右边名字和效果。
const TIP := Vector2(640, 168)

static func plank_tip(c: Control, f: Frame, playing: bool) -> void:
	if playing or not (f.hover in f.game.planks):
		return
	var plank: Dictionary = f.game.planks[f.hover]
	var tile := f.inlay_rect(f.hover)
	var anchor := f.board(tile.get_center())
	var pos := Vector2(clampf(anchor.x - TIP.x/2, 20, 1900 - TIP.x), anchor.y + 70)
	if pos.y + TIP.y > 950:
		pos.y = anchor.y - 70 - TIP.y
	var r := Rect2(pos, TIP)
	c.draw_rect(r.grow(4), Cut.INK)
	c.draw_rect(r, Cut.PAPER)
	c.draw_rect(Rect2(r.position, Vector2(10, r.size.y)), Cut.team(int(plank.side)))
	var tex := plank_icon(str(plank.get("id","")), false)
	var icon := Rect2(r.position + Vector2(24, 12), Vector2(144, 144))
	if tex:
		c.draw_texture_rect(tex, icon, false)
	var text_x := icon.end.x + 18
	Cut.text(c, "%s的%s木板 · %s" % [Cut.who(int(plank.side)), Frame.SEGMENTS[int(plank.get("seg",0))], plank.name],
		Rect2(Vector2(text_x, r.position.y + 12), Vector2(r.end.x - text_x - 16, 44)), Cut.px(32), Cut.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
	Cut.text(c, str(plank.text), Rect2(Vector2(text_x, r.position.y + 58), Vector2(r.end.x - text_x - 16, r.size.y - 66)),
		Cut.px(26), Cut.INK, false, HORIZONTAL_ALIGNMENT_LEFT)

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

## 横杆（零件 rail-*.svg）：纸白直杆、墨边圆角，两头各一个敌我色挡头，每格格心一个敌我色卡口。
## 杆身要按格数伸长，用代码画；挂钩（hook.svg）的直段按挂点距离伸长，弯头和底扣用贴图。
const RAIL_TOP := -13.0
const RAIL_H := 29.0
const RAIL_LINE := 7.5
const HOOK_SOCKET := Vector2(21,82)   # 底扣接物品处
const HOOK_BEND := 43.0               # 直段到这里接弯头
const STEM := 7.4

## 圆角矩形：墨边 line，四角半径 r（直角矩形 + 四个圆，几何量固定，不走 StyleBox）。
static func _round_rect(c: Control, r: Rect2, radius: float, fill: Color, line: float) -> void:
	_round_fill(c, r, radius, Cut.INK)
	_round_fill(c, r.grow(-line), maxf(radius-line, 0.0), fill)

static func _round_fill(c: Control, r: Rect2, radius: float, color: Color) -> void:
	if radius < 0.5:
		c.draw_rect(r, color)
		return
	c.draw_rect(r.grow_individual(-radius,0,-radius,0), color)
	c.draw_rect(r.grow_individual(0,-radius,0,-radius), color)
	for q: Vector2 in [r.position+Vector2(radius,radius), Vector2(r.end.x-radius,r.position.y+radius),
			r.end-Vector2(radius,radius), Vector2(r.position.x+radius,r.end.y-radius)]:
		c.draw_circle(q, radius, color)

## 横杆那一层画什么只看两排格子的边界。
static func rack_key(f: Frame) -> Array:
	return [f.rails.duplicate(true)]

static func rack_still(c: Control, f: Frame) -> void:
	var t := FrameCost.begin()
	for side: int in 2:
		var rail := f.rails[side]
		Cut.place(c,Vector2(960+Frame.sign_side(side)*Frame.RACK_INSET,Frame.RACK),0, Vector2(Frame.sign_side(side),1))
		var w := rail[-1]
		var bar := Rect2(-6,RAIL_TOP,w+14,RAIL_H)
		_round_rect(c, bar, 9.0, Cut.PAPER, RAIL_LINE)
		for x: float in [bar.position.x+4.5, bar.end.x-30.0]:
			_round_rect(c, Rect2(x,RAIL_TOP+3.5,25.5,22), 5.0, Cut.team(side), 5.4)
			c.draw_circle(Vector2(x+12.75,RAIL_TOP+14.5),3.65,Cut.PAPER)
		for i: int in rail.size()-1:
			var x := (rail[i] + rail[i+1])*0.5
			if rail[i+1]-rail[i] < 55:
				c.draw_rect(Rect2(x-2,-9,4,16), Cut.INK)
				continue
			_slot(c, x, Cut.team(side))
		Cut.place(c,Vector2.ZERO)
	FrameCost.add("·横杆", t)

## 正在接水的物品口上往上冒的水滴（每帧动）。
static func _rain_all(c: Control, f: Frame) -> void:
	for ref: String in f.items:
		var mouth := f.anchor(ref,"mouth")
		var hook := f.anchor(ref,"hook")
		if absf(hook.x - mouth.x) < 25:
			mouth.x += 23
		var w: Dictionary = f.state.water.get(ref,{})
		if w and int(w.rate) and f.tick >= int(w.since) and f.game.water_at(ref,f.tick) < w.cap:
			_rain(c,mouth,f.tick,mini(3, int(f.game.cards[ref].cells)+1),int(w.rate), f.power)

## 卡口：rail 零件的 slot 层，格心在 x，杆轴在 0。
static func _slot(c: Control, x: float, color: Color) -> void:
	var pts := PackedVector2Array([Vector2(x-12,-10.2),Vector2(x+12,-10.2),Vector2(x+10.5,8),
		Vector2(x+5,12),Vector2(x-5,12),Vector2(x-10.5,8)])
	c.draw_colored_polygon(pts, color)
	pts.append(pts[0])
	c.draw_polyline(pts, Cut.INK, 5.1, true)
	c.draw_rect(Rect2(x-3.3,-7.5,6.6,11.4), Cut.PAPER)

## 挂钩：直段从杆里伸到弯头，弯头和底扣用贴图；离杆太近时整只等比缩小，弯头不钻进杆里。
static func _hook(c: Control, f: Frame, ref: String) -> void:
	var at := f.anchor(ref,"hook") + Vector2(0,9)
	var room := at.y - (Frame.RACK + RAIL_TOP + RAIL_H) - 4.0
	var k := clampf(room / (HOOK_SOCKET.y - HOOK_BEND), 0.5, 1.0)
	var bend := at + Vector2(0, -(HOOK_SOCKET.y - HOOK_BEND)*k)
	c.draw_line(Vector2(at.x, Frame.RACK), bend + Vector2(0,1), Cut.INK, STEM*k)
	Cut.place(c, at, 0, Vector2.ONE*k)
	Parts.put(c, "hook", -HOOK_SOCKET)
	Cut.place(c, Vector2.ZERO)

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

## 底座：两条撑开的木腿和支点（零件 support.svg），在板后；脚底由后画的水面盖住。
static func _support(c: Control) -> void:
	Parts.put(c, "support", Parts.SUPPORT_AT)

## 板：纸白整板（零件 plank.svg，1500×104），上沿中心是板轴。每侧三段的刻线、两头敌我色端箍都在图里，
## 整张一起跟板转，木纹和刻线不抖、缝里不漏底色。左梢钉着钉子时换掉那一小段木纹的版本。
const PLANK_TOP := 0.0
const PLANK_BOTTOM := 104.0
const PLANK_END := 750.0

static func _plank(c: Control, f: Frame) -> void:
	Cut.place(c,f.center,f.angle)
	Parts.put(c, "plank-bare" if int(f.state.nails) > 0 else "plank", -Parts.PLANK_AXIS)
	Cut.place(c,Vector2.ZERO)

## 钉子旁只标个数；「先把钉子崩开」由顶上横幅说。
static func _nails(c: Control, f: Frame) -> void:
	var count := int(f.state.nails)
	_nail_meter(c,f)
	for i: int in count:
		var p := f.board(Vector2(-604+56*i,32))
		Blocks.nail(c,p,1.0,f.angle+(-0.06 if i%2 else 0.05),true)
	if count > 0:
		# 钉在对面梢段的板前。那一段亮倍数牌时让给牌子，钉子本身仍看得见。
		var tabs := _tabs(f)
		if "1/3/" in tabs.ink or tabs.lit == "1/3/":
			return
		var tag := f.board(Vector2(-604+56*count-6,32))
		Cut.slab(c,Rect2(tag-Vector2(0,13),Vector2(46,40)),Cut.INK)
		Cut.text(c,"×%d" % count,Rect2(tag-Vector2(0,13),Vector2(46,40)),Cut.px(26),Cut.PAPER,true)

## 支点旁的钉子读数（第六轮试玩二 2）：「钉子 3/4  再重 120 崩一根」，对方领先时写「先得比它重」。
static func _nail_meter(c: Control, f: Frame) -> void:
	var n: Dictionary = f.game.nail_info() if f.game.has_method("nail_info") else {}
	if n.is_empty() or f.kind == "崩":   # 崩钉那一下由大字「还剩 N 根」说，读数让开
		return
	var line := "钉子 %d/%d　%s" % [int(n.left),int(n.total),"再重 %d 崩一根" % int(n.more) if bool(n.ahead) else "先得比它重"]
	var size := Cut.px(26)
	var w := Cut.body().get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x+36
	var at := Vector2(f.center.x,f.center.y+150)
	var box := Rect2(at-Vector2(w*0.5,24),Vector2(w,48))
	Cut.slab(c,box,Cut.INK)
	Cut.text(c,line,box,size,Cut.ORANGE if bool(n.ahead) else Cut.PAPER,true)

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
