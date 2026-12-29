class_name BattleTrace
extends RefCounted
## 只画当前这条因果。预告段、开口下的刻线和飞块取同一组点，回拖也能对准。
const Frame := preload("res://src/view/battle/battle_frame.gd")
const Cut := preload("res://src/view/common/cut_theme.gd")
const HUD := preload("res://src/view/battle/battle_hud.gd")
const SEGMENTS := Frame.SEGMENTS

static func draw(c: Control, f: Frame) -> void:
	var e := f.action
	var from := f.anchor(f.focus,"open")
	var to := f.anchor(e.o)
	var near := from
	match e.k:
		"落":
			var path := f.drop_path(e)
			var touches := f.sec >= f.score.hits[int(e.i)]
			if not touches:
				if e.o[4] == "气":
					_line(c,PackedVector2Array([from,f.board(Vector2(Frame.segment(e.o),-6))]),Cut.ORANGE)
				elif e.s in f.game.planks:
					_line(c,PackedVector2Array([path[1],path[2]]),Cut.ORANGE)
				else:
					_line(c,path,Cut.ORANGE)
			_segment(c,f,e.o)
			near = path[1]
			f.notes.append(Rect2(minf(from.x,near.x)-80,394,absf(from.x-near.x)+160,75))
		"移","减","钉","变":
			_line(c,PackedVector2Array([from,to]),Cut.ORANGE)
			if e.k == "移":
				var there := f.board(Vector2(Frame.segment(e.x.to),-42))
				if to.distance_to(there)>30:
					_line(c,PackedVector2Array([to,there]),Cut.PAPER)
				_segment(c,f,e.x.to)
			else:
				_segment(c,f,e.o)
			near = from.lerp(to,clampf((430-from.y)/maxf(to.y-from.y,1),0,1))
		"口":
			# 生效帧收回箭头，露出口上的正式状态图标。
			if f.sec < f.score.hits[int(e.i)]:
				_between(c,f,f.focus,e.o,Cut.ORANGE)
		"灌","溢","抽","白流":
			liquid(c,f,e)
	if f.game.banner_ok.has(int(e.get("i",-1))):
		_label(c,f,near.x)

static func _segment(c: Control, f: Frame, key: String) -> void:
	var seg := Frame.segment(key)
	var text := "%s %s" % [SEGMENTS[int(key[2])],f.game.factor(key)]
	var center := f.board(Vector2(seg,0))
	Cut.place(c,center,f.angle)
	Cut.poly(c,[-103,-3,102,-7,98,8,-98,13],Cut.ORANGE)
	var inlaid: bool = key.left(3) in f.game.wood_by_segment
	var label := Rect2(-94,9,188,35) if inlaid else Rect2(-95,23,190,59)
	Cut.slab(c,label,Cut.ORANGE,1)
	Cut.text(c,text,label,Cut.px(25 if inlaid else 32),Cut.INK,true)
	Cut.place(c,Vector2.ZERO)

static func _line(c: Control, path: PackedVector2Array, dye: Color) -> void:
	var end := path[-1]
	var d := (end-path[-2]).normalized()
	if d == Vector2.ZERO:
		return
	var side := d.orthogonal()
	var head := end-d*18
	var shaft := path.duplicate()
	shaft[-1] = head
	c.draw_polyline(shaft,Cut.PAPER,15)
	c.draw_polyline(shaft,Cut.INK,11)
	c.draw_polyline(shaft,dye,5)
	_tip(c,end,d,side,Cut.INK,1.22)
	_tip(c,end-d*3,d,side,dye,0.91)

static func _tip(c: Control, p: Vector2, d: Vector2, side: Vector2, fill: Color, scale: float) -> void:
	var root := p-d*scale*32
	c.draw_colored_polygon(PackedVector2Array([p,root+side*18*scale,
		root+d*scale*7,root-side*18*scale]),fill)

static func _between(c: Control, f: Frame, src: String, dst: String, dye: Color) -> void:
	if src != dst:
		var a := f.anchor(src,"mouth")
		var b := f.anchor(dst,"mouth")
		var path := PackedVector2Array([a,Vector2(a.x,115),Vector2(b.x,115),b+Vector2(0,32)])
		_line(c,path,dye)
	_target(c,f,dst,dye)

static func liquid(c: Control, f: Frame, e: Dictionary) -> void:
	var src := f.focus if f.focus else str(e.s)
	var dst := str(e.o)
	if e.k == "抽":
		src = e.o
		dst = e.s
	var a := f.anchor(src,"mouth")
	var b := f.anchor(dst,"mouth")
	var route := PackedVector2Array([a])
	if e.k == "白流":
		b = Vector2(960+Frame.sign_side(f.game.actor_side(src))*938,f.sea)
		route.append(Vector2(b.x,373))
	elif src != dst:
		# 从架下沿着吊绳走，箭头伸进接水那件。最高点留在架上，永远不越过战况。
		if a.y < 398 and b.y < 398:
			route.append(Vector2(a.x,115))
			route.append(Vector2(b.x,115))
		b.y += 39
		_target(c,f,dst,Cut.WATER)
	else:
		_target(c,f,dst,Cut.WATER)
		return
	route.append(b)
	_line(c,route,Cut.WATER)
	var t := clampf(f.phase,0.0,0.995)*(route.size()-1)
	var i := floori(t)
	var p := route[i].lerp(route[i+1],t-i)
	if f.kind == e.k:
		Cut.poly(c,[p.x,p.y-17,p.x+11,p.y,p.x+1,p.y+10,p.x-10,p.y],Cut.INK)
		Cut.poly(c,[p.x,p.y-11,p.x+7,p.y,p.x+1,p.y+6,p.x-6,p.y],Cut.WATER)

static func _target(c: Control, f: Frame, dst: String, dye: Color) -> void:
	if dst not in f.items:
		return
	var item: Control = f.items[dst]
	var pos := f.anchor(dst,"mouth")
	var r := minf(item.size.x*0.40,54)
	Cut.cut(c,pos-Vector2(r,12),pos+Vector2(r,10),26,Cut.INK)
	Cut.cut(c,pos-Vector2(r,10),pos+Vector2(r,8),14,dye)

static func message(f: Frame) -> String:
	var e := f.action
	# 15：横幅用引擎同一个出口（LogRead.say）说刚才发生了什么；落块后面小一号补段和总重变化。
	var said: String = HUD.said_plain(f,e,f.game.LogReadT.say(f.score.events,int(e.i),f.game.names)) if e.has("i") else ""
	if said != "":
		if e.k == "落":
			var tail: String = f.game.fall_text(e).get_slice("|",1)
			if f.game.hurried.has(int(e.i)):
				tail = "Early at %d%%" % int(f.game.hurried[int(e.i)])   # 段和总重让位：横条放不下两截
			return said+"|"+tail
		if e.k == "灌":
			var why := pour_reason(f,e)
			if why != "":
				return said+"|"+why
		return said
	var src := f.game.label(f.focus)
	if f.focus in f.game.planks:
		src = "Plank: "+src
	var n := int(e.n)
	if e.k == "落":
		if e.o[4] == "气":
			return "%s added a %d bubble." % [src,n]
		return "%s: %s" % [src,f.game.fall_text(e)]
	if e.k == "减" and e.x.how in ["敲","推","裂"]:
		var whom := Cut.who(int(e.o[0]))
		var move := "split" if e.x.how == "裂" else str({"敲":"cut","推":"pushed","并":"pulled","滚":"rolled"}.get(e.x.how,"moved"))
		return "%s %s. %s: %s %s" % [src,move,whom,HUD.shape(e.o[4]),f.game.impact(e)]
	if e.k == "移":
		var move := "split" if e.x.how == "裂" else str({"敲":"cut","推":"pushed","并":"pulled","滚":"rolled"}.get(e.x.how,"moved"))
		var dest := "%s: %s" % [Cut.who(int(e.x.to[0])),SEGMENTS[int(e.x.to[2])]]
		return "%s %s %s %d to %s" % [src,move,HUD.shape(e.o[4]),n,dest]
	if e.k == "溢":
		return "%s: %s skips ahead %s." % [src,f.game.label(e.o),HUD.secs(f,e.o,n)]
	if e.k == "灌" and pour_reason(f,e) != "":
		return HUD.action(f,e)+"|"+pour_reason(f,e)
	return HUD.action(f,e)

## 试玩五（乙 0843）：快进的秒数比卡上写的少时，在横条上写原因。
## 卡上写的是能抽满时的数；从正对面抽来再灌的，正对面计时里只有这么多就只灌这么多；灌过头的转给下一件或白白浪费。
static func pour_reason(f: Frame, e: Dictionary) -> String:
	var events: Array = f.score.events
	var i := int(e.i)
	var j := i-1
	while j >= 0 and int(events[j].t) == int(e.t) and int(events[j].get("ch",0)) == int(e.get("ch",0)):
		var x: Dictionary = events[j]
		if x.k == "抽" and str(x.s) == str(e.s):
			return "That's all the item across had left."
		j -= 1
	j = i+1
	while j < events.size() and int(events[j].t) == int(e.t) and int(events[j].get("ch",0)) == int(e.get("ch",0)):
		var x: Dictionary = events[j]
		if x.k in ["溢","\u767d\u6d41"] and str(x.s) == str(e.o):
			return "Extra time didn't count."
		j += 1
	return ""

## 换边的那一击写成一句：「石桩：外侧 ×3，一下加了 1092」。
static func decisive_text(f: Frame, e: Dictionary) -> String:
	var src := f.game.label(str(e.s))
	var change := absi(f.game.diff_changes[int(e.i)])
	if e.k == "落":
		var where: String = f.game.fall_text(e).get_slice("|",1).get_slice(", ",0)
		return "%s: %s, added %d." % [src,where,change]
	var verb := "cut" if e.k == "减" else "moved"
	return "%s: %s %d." % [src,verb,change]

static func _label(c: Control, f: Frame, x: float) -> void:
	var big: bool = f.score.decisive.has(int(f.action.get("i",-1)))
	var full := decisive_text(f,f.action) if big else message(f)
	var text := full.get_slice("|",0)
	var sub := full.get_slice("|",1) if full.contains("|") else ""
	var point := Cut.px(42 if big else 31)
	var small := Cut.px(24)
	var side := f.game.actor_side(f.focus)
	var tag := 92.0 if side else 65.0
	var span := Cut.title().get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,point).x
	if sub != "":
		span += 16+Cut.body().get_string_size(sub,HORIZONTAL_ALIGNMENT_LEFT,-1,small).x
	var dir := 1.0 if x<960 else -1.0
	var w := minf(1590.0,span+tag+45)
	var dx := x+89 if dir > 0 else x-89-w
	var rect := Rect2(clampf(dx,18,1902-w),404 if not big else 392,w,55 if not big else 78)
	var at := Vector2(rect.position.x if dir>0 else rect.end.x,rect.get_center().y)
	var ink := Cut.INK
	var plate := Rect2(rect.position,Vector2(tag+5,rect.size.y))
	Cut.slab(c,rect.grow(4),Cut.PAPER,2)
	Cut.slab(c,rect,ink,1)
	Cut.slab(c,plate,Cut.team(side),2)
	Cut.text(c,Cut.who(side),plate,Cut.px(30),Cut.PAPER,true)
	var body := Rect2(rect.position+Vector2(tag+13,0),rect.size-Vector2(tag+25,0))
	if sub == "":
		Cut.text(c,text,body,point,Cut.PAPER,true)
	else:
		# 主句粗、后面那句小一号：倍数和总重变化
		var main_w := minf(body.size.x-12-Cut.body().get_string_size(sub,0,-1,small).x,Cut.title().get_string_size(text,0,-1,point).x+4)
		Cut.text(c,text,Rect2(body.position,Vector2(main_w,body.size.y)),point,Cut.PAPER,true,HORIZONTAL_ALIGNMENT_LEFT)
		Cut.text(c,sub,Rect2(body.position+Vector2(main_w+12,0),Vector2(body.size.x-main_w-12,body.size.y)),small,Cut.PAPER,false,HORIZONTAL_ALIGNMENT_LEFT)
	Cut.poly(c,[at.x-dir*26,at.y+3,at.x,at.y-13,at.x,at.y+11],Cut.team(side) if dir>0 else ink)
	f.notes.append(rect)
