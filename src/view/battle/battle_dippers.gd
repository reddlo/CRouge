class_name BattleDippers
extends RefCounted
## 吊耳跟板转，斗靠重力悬垂。洒水绕销翻身，归属牌和刻字分别变换。

const Cut := preload("res://src/view/common/cut_theme.gd")
const Frame := preload("res://src/view/battle/battle_frame.gd")
const Motion := preload("res://src/view/common/water_motion.gd")
const Parts := preload("res://src/view/battle/battle_parts.gd")

static func draw(c: Control, f: Frame) -> void:
	for side: int in 2:
		var dir := Frame.sign_side(side)
		var pos := f.bucket(side)
		var need := f.game.goal_count(side)
		var amount := f.game.bucket_at(side,f.tick)
		var wet: bool = f.state.wet == side
		var time := f.age("离") if int(f.previous("离").get("o",-1)) == side else INF
		var broken := f.age("断") if int(f.previous("断").get("o",-1)) == side else INF
		var spill := clampf(time / 0.56,0,1)
		var back := clampf(broken / 0.36,0,1)
		var turn := (smoothstep(0.0,0.38,spill) - smoothstep(0.55,1.0,spill)) * 1.95
		turn += sin(PI * back) * 0.52
		var count: bool = f.kind in ["声","抢"] and int(f.event.o) == side
		# 钉子没崩光：板子钉死，桶也不晃
		var stroke := _effort(f,side,wet,count) if not int(f.state.nails) else 0.0
		pos.y += stroke * 12.0 * f.power
		var rot := dir * (turn + stroke * 0.12) * f.power
		# 绕斗腹的销翻出，斗口向外，斗底不会扫到板上的堆。
		var pin := Vector2(0,88)
		var swing := pos + pin - pin.rotated(rot)
		_support(c, side, pos, swing, turn*f.power)
		# 20 号文档第四节：计分水桶和物品同一套水，只有正在装的那一截晃
		var m: Dictionary = {}
		if f.game.buckets.size() == 2:
			m = Motion.sample(f.game.buckets[side], f.sec, amount/maxf(1.0,need), 0.1/maxf(1.0,need))
		_well(c,side,swing,rot,amount,need,int(f.state.called) if count else -1,m,wet)
		if wet and pos.y + 198 >= f.sea and back >= 1.0 and spill >= 1.0:
			_scoop(c, f, dir, pos, amount/need, stroke)
		if spill < 1 or back < 1:
			var u := spill if spill < 1 else back
			# 即使正好采到落定时刻，水流也要在发声帧露出第一线。
			# 装满的桶锁住了：离水时只洒没满的那一截，水流细一些
			if spill < 1 or int(f.state.get("dry",[0,0])[side]) == 0:   # 新规则的「断」不洒水，只停装
				_spill(c,f,dir,swing,maxf(0.028,u) if f.power else 0.52,spill < 1 and floori(amount) == 0)
		if count:
			_count(c, f, side)
		var goal := goal_rect(side,pos,turn*f.power)
		_dry(c,f,side,goal.position+Vector2(132,0))
		if f.game.day<=3 or f.tick<=30 or need!=3:
			Cut.text(c,f.game.goal(side),goal,Cut.px(28),Cut.INK)

## 「先装满 3 桶获胜」贴着「我方」牌上沿放，任何倾斜都不压它（试玩五 0282）；
## 牌子太高、上面挨着物品时，挪到牌子朝板中间的那一侧。
static func goal_rect(side: int, pos: Vector2, turn: float) -> Rect2:
	var sign_top := pos.y - turn*19 - 94
	var y := sign_top - 48
	if y >= 467:
		return Rect2(pos.x-132,y,264,44)
	var inward := -Frame.sign_side(side)
	var x := pos.x + inward*(66+12) - (264.0 if inward < 0 else 0.0)
	return Rect2(x,sign_top+7,264,44)

## 「对方 N 秒装不进水」：桶口压一道墨条，上面写还剩几秒。
static func _dry(c: Control, f: Frame, side: int, pos: Vector2) -> void:
	var until := int(f.state.get("dry",[0,0])[side])
	if f.tick >= until or f.state.winner >= -1:
		return
	# 挂在「先装满 3 桶获胜」那行的上面（桶身刻度、「我方」牌都在下面），不压它们
	var box := Rect2(pos.x-130,pos.y-50,260,44)
	Cut.slab(c,box,Cut.INK,1)
	Cut.text(c,"%s 秒装不进水" % ("%.1f" % ((until-f.tick)*0.1)),box,Cut.px(28),Cut.PAPER,true)

static func _effort(f: Frame, side: int, wet: bool, count: bool) -> float:
	var effort := 0.0
	if count:
		effort = -sin(f.phase*PI) * 1.28 + sin(f.phase*PI*2)*0.35
	elif wet:
		var beat := f.game.bucket_at(side, f.tick)
		effort = smoothstep(0.24, 0.92, fposmod(beat,1.0))
	var previous := f.previous("减")
	if f.age("减") < 0.34 and previous.x.how in ["滚","推","裂","敲"] and int(previous.o[0]) == side:
		effort -= sin(PI*f.age("减")/0.34)*1.7
	return effort

static func _support(c: Control, side: int, pos: Vector2, swing: Vector2, turn: float) -> void:
	var mirror := -Frame.sign_side(side)
	var hanger := pos - Vector2(0,turn*19)
	# 提梁和归属牌（零件 bucket-*.svg 的 bail、sign），不随桶身翻转；牌字程序排
	Parts.put(c, Parts.bucket_name(side,"bail"), hanger - Parts.BUCKET_HANG)
	if turn > 0.0:
		c.draw_line(hanger+Vector2(61*mirror,-31),pos+Vector2(mirror*93,75),Cut.INK,16)
	Cut.text(c,Cut.who(side),Rect2(hanger-Vector2(66,94),Vector2(132,58)),Cut.px(36),Cut.PAPER,true)

## 箍桶（零件 bucket-*.svg）：桶身和板缝 → 程序水（只在桶肚里）→ 桶沿、底箍 → 白底刻度牌。
## 刻度牌按要装几桶分格，装满的那一格整格变水蓝，正在装的那一格从下往上涨。
const PLATE := Rect2(47,10,58,163)   # 刻度牌（对方那张的朝向；我方左右镜像）
const PLATE_LINE := 6.9
const TICK_FROM := 27.0

static func _well(c: Control, side: int, p: Vector2, rot: float, level: float, need: int, strike: int, m: Dictionary = {}, filling: bool = false) -> void:
	var mirror := -Frame.sign_side(side)
	Cut.place(c,p,rot)
	Parts.put(c, Parts.bucket_name(side,"body"), -Parts.BUCKET_HANG)
	Cut.place(c,p,rot,Vector2(mirror,1))
	var h := 153.0 / need
	# 规则（17 第二节 1）：每装满一桶就锁住。锁住的那几格画成实心、打一道扣，离水也不洒、不晃。
	var locked := mini(floori(level+0.0001),need)
	if level > 0.0:
		if m.is_empty():
			_fill(c,level/need)
		else:
			_wave_fill(c,float(m.level),float(locked)/need,m)
	if locked > 0:
		_fill(c,float(locked)/need,LOCKED)
		for i: int in range(1,locked+1):
			_buckle(c,168-i*h+5)
	Cut.place(c,p,rot)
	Parts.put(c, Parts.bucket_name(side,"hoop"), -Parts.BUCKET_HANG)
	Cut.place(c,p,rot,Vector2(mirror,1))
	_plate(c,level,need,strike,filling)
	for i: int in range(1,need+1):
		var y := 168-i*h
		var at := p + Vector2(mirror*76,y+h/2+3).rotated(rot)
		Cut.place(c,at,rot)
		Cut.text(c,str(i),Rect2(-26,-h/2,52,h),mini(Cut.px(37),roundi(h-4)),Cut.INK,true)
	Cut.place(c,Vector2.ZERO)

static var _box: StyleBoxFlat = null

static func _plate_box() -> StyleBoxFlat:
	if _box == null:
		_box = StyleBoxFlat.new()
		_box.bg_color = Cut.PAPER
		_box.border_color = Cut.INK
		_box.set_border_width_all(roundi(PLATE_LINE))
		_box.set_corner_radius_all(9)
		_box.anti_aliasing = true
	return _box

## 刻度牌：白底墨框，格线从桶肚伸进牌里。
static func _plate(c: Control, level: float, need: int, strike: int, filling: bool) -> void:
	var h := 153.0 / need
	var inner := PLATE.grow(-PLATE_LINE*0.5)
	c.draw_style_box(_plate_box(), PLATE.grow(PLATE_LINE*0.5))
	for i: int in range(1,need+1):
		var top := inner.position.y if i == need else 168-i*h
		var bottom := 168-(i-1)*h
		if i == 1:
			bottom = inner.end.y
		var cell := Rect2(inner.position.x, top, inner.size.x, bottom-top)
		var part := clampf(level - float(i - 1), 0.0, 1.0)
		if i == strike:
			c.draw_rect(cell, Cut.ORANGE)
		elif part >= 1.0:
			c.draw_rect(cell, Cut.WATER)
		elif filling and part > 0.0:
			var tall := cell.size.y * part
			c.draw_rect(Rect2(cell.position.x, cell.end.y - tall, cell.size.x, tall), Cut.WATER)
	for i: int in range(1,need+1):
		var y := 168-i*h
		c.draw_line(Vector2(TICK_FROM,y), Vector2(PLATE.end.x-1,y), Cut.INK, 5.85)

const LOCKED := Color(0.16,0.52,0.62)

## 桶肚（零件的 belly 层，对方那张的朝向）：上沿 y 15，底 y 168，左壁是一道二次曲线。
## 程序水只画在这里面，盖过水面以下的板缝；桶沿、底箍后画，压在水上。
const BELLY_TOP := 15.0
const BELLY_BOTTOM := 168.0
const BELLY_STEPS := 12

static func _belly() -> PackedVector2Array:
	var pts := PackedVector2Array([Vector2(-95,15),Vector2(44,15),Vector2(43,168),Vector2(-72,168)])
	for i: int in range(1,BELLY_STEPS):
		pts.append(_curve(float(i)/BELLY_STEPS))
	return pts

## 左壁：(-72,168) 经控制点 (-87,114) 到 (-95,15)。
static func _curve(t: float) -> Vector2:
	var u := 1.0 - t
	return u*u*Vector2(-72,168) + 2.0*u*t*Vector2(-87,114) + t*t*Vector2(-95,15)

## 桶肚里某一高度的左右内壁。
static func _edges(y: float) -> Vector2:
	var right := lerpf(44.0, 43.0, (y-BELLY_TOP)/(BELLY_BOTTOM-BELLY_TOP))
	# 左壁 y 随 t 单调变小，二分找 t
	var lo := 0.0
	var hi := 1.0
	for _i: int in 14:
		var mid := (lo+hi)*0.5
		if _curve(mid).y > y:
			lo = mid
		else:
			hi = mid
	return Vector2(_curve((lo+hi)*0.5).x, right)

## 一道横过桶肚的扣带，中间一个方扣。
static func _buckle(c: Control, y: float) -> void:
	var e := _edges(y)
	Cut.poly(c,[e.x+2,y-3,e.y-2,y-4,e.y-3,y+4,e.x+3,y+5],Cut.INK)
	var mid := (e.x+e.y)*0.5
	Cut.poly(c,[mid-13,y-9,mid+12,y-10,mid+13,y+10,mid-12,y+11],Cut.INK)
	Cut.poly(c,[mid-7,y-4,mid+6,y-5,mid+7,y+5,mid-6,y+6],Cut.PAPER)

## 正在装的那一截：水面 = 平均水位 + 起伏 + 倾斜（WaterMotion.offset），起伏不越过锁住的那条线。
## 一条浅色水线（九成以上加粗），几个硬边小气泡往上走。
const SURFACE_STEPS := 14
const DEEP_SHARE := 0.12
const DEEP := Color(0.247,0.702,0.8)
const LINE := Color(0.89,0.98,1.0)

static func _wave_fill(c: Control, ratio: float, floor_ratio: float, m: Dictionary) -> void:
	if ratio*153.0 < 0.5:
		return   # 不到半像素：没水可画
	var y := clampf(168 - 153*ratio, 15, 168)
	var e := _edges(clampf(y,15,167.9))
	var room := maxf(0.0, minf(ratio-floor_ratio, 1.0-ratio)) * 0.9
	var motion := m.duplicate()
	var reach := float(m.amp) + absf(float(m.tilt))*0.5
	if reach > room:
		motion.amp = float(m.amp) * room / maxf(reach,0.0001)
		motion.tilt = float(m.tilt) * room / maxf(reach,0.0001)
	# 起伏不到半像素、或水面左右不到半像素宽：画平的
	var wavy := (float(motion.amp) + absf(float(motion.tilt))*0.5) * 153.0 >= 0.5 and e.y - e.x >= 0.5
	var top := PackedVector2Array()
	for i: int in SURFACE_STEPS+1:
		var u := float(i)/SURFACE_STEPS
		var dy := 153.0*Motion.offset(motion,u) if wavy else 0.0
		top.append(Vector2(lerpf(e.x,e.y,u), clampf(y - dy, 15, 168)))
	# 深蓝只在桶底固定一薄层（12%），不跟水位走；锁住的几桶另用深色加扣盖在上面
	_below(c, top, DEEP if ratio <= DEEP_SHARE else Cut.WATER)
	if ratio > DEEP_SHARE and floor_ratio < DEEP_SHARE:
		_fill(c,DEEP_SHARE,DEEP)
	if y < 160:
		c.draw_polyline(top,LINE,5.0 if ratio >= Motion.FULL_AT else 3.0)
		if wavy:
			var low := 168 - 153*floor_ratio
			for b: Array in Motion.bubbles(motion, 1.3, 3):
				var by := lerpf(low, y, float(b[1]) / maxf(ratio,0.001))
				if by > y + 8 and by < low - 6:
					var bx := lerpf(_edges(by).x+8, _edges(by).y-8, float(b[0]))
					c.draw_circle(Vector2(bx,by), 4.0, LINE)

## 桶肚（纸色那块）的轮廓。水 = 桶肚和「水面以下」的交：先拼一块水面以下的大区域再求交，
## 水面怎么起伏、多低多高都不会拼出自相交或重点的多边形（ee4db6b1 上 battle_check 撞到过）。
static var INNER := _belly()
static var probe: Object = null   # 检查用：每个要画的多边形先交给它三角化

static func _below(c: Control, surface: PackedVector2Array, color: Color) -> void:
	var region := PackedVector2Array([Vector2(-400, surface[0].y)])
	for q: Vector2 in surface:
		if region[-1].distance_squared_to(q) > 0.0001:
			region.append(q)
	region.append_array([Vector2(400, surface[-1].y), Vector2(400, 400), Vector2(-400, 400)])
	for piece: PackedVector2Array in Geometry2D.intersect_polygons(INNER, region):
		_area(c, piece, color)

## 画一块：重合的点先去掉，面积不到半个像素不画；三角化不了的交给检查记下（正常不会有）。
static func _area(c: Control, pts: PackedVector2Array, color: Color) -> void:
	var clean := PackedVector2Array()
	for q: Vector2 in pts:
		if clean.is_empty() or clean[-1].distance_squared_to(q) > 0.0001:
			clean.append(q)
	if clean.size() > 2 and clean[0].distance_squared_to(clean[-1]) <= 0.0001:
		clean.remove_at(clean.size()-1)
	if clean.size() < 3 or absf(_signed_area(clean)) < 0.5:
		return
	if probe != null:
		probe.check(clean, str(color))
		return
	if Geometry2D.triangulate_polygon(clean).is_empty():
		push_warning("水桶的水多边形三角化不了，这一块不画：%s" % clean)
		return
	c.draw_colored_polygon(clean, color)

static func _signed_area(pts: PackedVector2Array) -> float:
	var sum := 0.0
	for i: int in pts.size():
		var a := pts[i]
		var b := pts[(i+1) % pts.size()]
		sum += a.x*b.y - b.x*a.y
	return sum * 0.5

static func _fill(c: Control, ratio: float, color: Color = Cut.WATER) -> void:
	if ratio*153.0 < 0.5:
		return
	var y := clampf(168 - 153*ratio, 15, 168)
	var e := _edges(clampf(y,15,167.9))
	_below(c, PackedVector2Array([Vector2(e.x,y),Vector2(e.y,y)]), color)
	var left := e.x
	var right := e.y
	if probe == null and color == Cut.WATER and y < 149:
		Cut.cut(c,Vector2(left+4,y+11),Vector2(right-30,y+6),7,Cut.PAPER)
		Cut.poly(c,[left,y,right,y,right-1,y+5,left+1,y+6],Cut.INK)

static func _scoop(c: Control, f: Frame, dir: int, pos: Vector2, level: float, stroke: float) -> void:
	var water := f.sea-pos.y
	var top := 164.0-153.0*level
	var h := clampf((1.0 + f.power*stroke*0.22),0.82,1.22)
	Cut.place(c,pos,0,Vector2(-dir,1))
	Cut.poly(c,[-169,water+21,-162,water-35,-172,54*h,-148,73*h,-137,-26*h,-116,-45*h,
		-91,-13*h,-71,14,-54,top+7,-79,top+11,-93,28,-117,9,-123,73,-110,water-17,-84,water+8],Cut.WATER)
	Cut.poly(c,[-168,35,-175,-29*h,-155,-9,-154,33,-163,26],Cut.WATER)
	Cut.poly(c,[-104,-51*h,-101,-85*h,-80,-68*h,-84,-44*h],Cut.WATER)
	Cut.poly(c,[-70,-22*h,-43,-40*h,-55,-17*h,-72,-10*h],Cut.WATER)
	Cut.cut(c,Vector2(-146,7),Vector2(-136,63),8)
	Cut.cut(c,Vector2(-108,-21),Vector2(-77,26),7)
	Cut.place(c,Vector2.ZERO)

static func _spill(c: Control, f: Frame, dir: int, p: Vector2, u: float, all: bool) -> void:
	var q := sin(u*PI)
	if q < 0.01:
		return
	var width := (32 if all else 17)*maxf(q,0.02)
	var origin := p + Vector2(dir*8,4)
	var dest := Vector2(clampf(p.x+dir*(45+u*55),48,1872), f.sea+12)
	for j: int in 2:
		var start := origin + Vector2(-dir*24*j, 34*j)
		var knee := start + Vector2(dir*(41-12*j),24 + 37*u)
		var tip := dest + Vector2(-dir*37*j,0)
		var h := lerpf(knee.y,tip.y,0.46)
		var path := PackedVector2Array([start,knee,Vector2(tip.x-dir*8,h),tip])
		c.draw_polyline(path,Cut.WATER,width)
		Cut.cut(c,knee,Vector2(tip.x-dir*6,h),5*q)
		Cut.poly(c,[tip.x-32*q,tip.y,tip.x-48*q,tip.y-47*q,tip.x,tip.y-22*q,
			tip.x+49*q,tip.y-57*q,tip.x+23*q,tip.y],Cut.WATER)

static func _count(c: Control, f: Frame, side: int) -> void:
	var n := int(f.state.called)
	var label: String = str(n)   # 15：数字直接写
	if f.kind == "抢":
		label = "抢"
	var at := Vector2(960,855 - 11*f.power*sin(f.phase*PI))
	Cut.slab(c,Rect2(at-Vector2(84,52),Vector2(168,104)), Cut.team(side))
	Cut.text(c,label,Rect2(at-Vector2(80,55),Vector2(160,110)),Cut.px(70),Cut.PAPER,true)
