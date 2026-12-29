extends "res://src/view/screens/press.gd"
## 第一局的提示牌（23-tutorial 第五节，试玩后改）。牌子不贴着它指的东西：指的东西用橙框圈出来，
## 牌子自己找这一页上本来空着的地方落脚，不盖任何字、任何物品、任何能点的东西。
## 说明卡是子控件，牌子也放在子控件上，防止被卡遮住。
const SIZE := Vector2(560,100)
const SIZE_LARGE := Vector2(590,140)   # 大字号：还是放得进右边说明栏（宽 606）
const STEP := 26.0
## 各页都先试右边说明栏里那张图的位置（那里只有画，没有字也点不了）；占着就在全页找离它最近的空处。
const HOME := Vector2(1322,404)

var pos: Vector2
var ring: Rect2
var caption: String
var note: bool = false   # 一句说明（不是一个动作）：牌子上多一个 OK，点了就收
var bare: bool = false   # 只圈不写（玩家已经照着做了前半步，后半步圈出来就够）
var crowded: bool = false   # 这一页实在没有空处，压着了字或物品（检查会报）
var pulse: float = 0.0
var _last_key: String = ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 25
	hide()

## 牌子整块占的地方（设计坐标）。检查用它核对：牌子不许盖住任何字、物品和能点的东西。
func box() -> Rect2:
	return Rect2(pos,SIZE_LARGE if large else SIZE)

func hide_rect() -> Rect2:
	var b := box()
	var w: float = 150.0 if not large else 176.0
	var h: float = (b.size.y-28)*0.5 if note else 56.0
	return Rect2(b.end.x-w-12,b.end.y-h-10 if note else b.get_center().y-h*0.5,w,h)

func ok_rect() -> Rect2:
	var r := hide_rect()
	return Rect2(r.position.x,box().position.y+10,r.size.x,r.size.y)

func text_rect() -> Rect2:
	var b := box()
	return Rect2(b.position.x+18,b.position.y+8,hide_rect().position.x-b.position.x-34,b.size.y-16)

## 把牌子摆好。target 是它指的东西（圈橙框），blockers 是这一页所有的字、物品和热区。
## key 是这条提示的编号：同一条提示只要原来的位置还空着就不挪，不在玩家眼前跳来跳去。
func attach(target: Rect2, hint: String, origin: Vector2, big: bool, blockers: Array[Rect2],
		key: String, is_note: bool = false, ring_only: bool = false) -> void:
	large = big
	note = is_note
	bare = ring_only
	ring = target
	caption = hint
	position = origin
	if not bare:
		var size: Vector2 = SIZE_LARGE if large else SIZE
		if key != _last_key or not _free(Rect2(pos,size),blockers,target):
			_settle(size,blockers,target)
		_last_key = key
	show()
	queue_redraw()

func _free(r: Rect2, blockers: Array[Rect2], target: Rect2) -> bool:
	if not Rect2(8,8,1904,1064).encloses(r) or r.grow(6).intersects(target):
		return false
	for b: Rect2 in blockers:
		if b.intersects(r):
			return false
	return true

## 先试固定的那个位置，再从它往外一圈圈找最近的空处；全页都没有，就落在压得最少的地方并记下 crowded。
func _settle(size: Vector2, blockers: Array[Rect2], target: Rect2) -> void:
	crowded = false
	var best := HOME
	var best_cost: float = INF
	var y: float = 10.0
	while y <= 1070.0-size.y:
		var x: float = 10.0
		while x <= 1910.0-size.x:
			var r := Rect2(Vector2(x,y),size)
			var cost: float = Vector2(x,y).distance_to(HOME)
			if not _free(r,blockers,target):
				var area: float = r.grow(6).intersection(target).get_area()*4.0
				for b: Rect2 in blockers:
					area += r.intersection(b).get_area()
				cost += 100000.0+area
			if cost < best_cost:
				best_cost = cost
				best = Vector2(x,y)
			x += STEP
		y += STEP
	pos = best
	crowded = best_cost >= 100000.0

## 整行排字：最后一行不许只剩一个短词（「Then buy / it.」），剩了就把行收窄一点重排。
static func rows_of(face: Font, msg: String, px: int, limit: float) -> PackedStringArray:
	var rows := Cut.wrap(face,msg,px,limit)
	var narrow: float = limit
	while rows.size() > 1 and not rows[-1].strip_edges().contains(" ") and narrow > limit*0.5:
		narrow -= limit*0.05
		var again := Cut.wrap(face,msg,px,narrow)
		if again.size() > rows.size():
			break
		rows = again
	return rows

func _process(delta: float) -> void:
	pulse += delta
	queue_redraw()

func _draw() -> void:
	audit.clear()
	layer = 4
	set_process(visible and Cut.motion > 0)
	# 橙框：圈住它指的东西
	var glow: float = 0.75+0.25*sin(pulse*4.0) if Cut.motion > 0 else 1.0
	var r := ring.grow(5)
	draw_rect(r.grow(3),Color(INK,0.9),false,3)
	draw_rect(r,Color(LIVE,glow),false,7)
	if bare:
		return
	var b := box()
	slab(b.grow(5),INK)
	slab(b,LIVE)
	var t := text_rect()
	var px: int = roundi(30*(1.25 if large else 1.0))
	var rows := rows_of(_body,caption,px,t.size.x)
	while (rows.size()*px*1.18 > t.size.y or rows.size() > 3) and px > 22:
		px -= 1
		rows = rows_of(_body,caption,px,t.size.x)
	var step: float = px*1.18
	var top: float = t.get_center().y-step*rows.size()*0.5
	for i: int in rows.size():
		var w: float = width(_body,rows[i],px)
		var base: float = top+step*i+step*0.5+(_body.get_ascent(px)-_body.get_descent(px))*0.5
		Cut.ink(self,_body,Vector2(roundf(t.position.x),roundf(base)),rows[i],HORIZONTAL_ALIGNMENT_LEFT,-1,px,INK)
		audit.append({"layer":layer,"text":rows[i],"rect":Rect2(t.position.x,top+step*i+(step-px)*0.5,w,px),"box":t,"size":px,"cut":false})
	slab(hide_rect(),INK)
	words(hide_rect().grow(-4),"Hide tips",24,PAPER,true,1)
	if note:
		slab(ok_rect(),PAPER)
		words(ok_rect().grow(-4),"OK",28,INK,true,1)
