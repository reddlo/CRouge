extends "res://src/view/screens/press.gd"
## 说明卡是子控件。提示也放在子控件上，防止被卡遮住。
var pos: Vector2
var arrow: Vector2
var below: bool
var side: bool
var pointing_left: bool
var caption: String

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 25
	hide()

func attach(r: Rect2, hint: String, origin: Vector2, big: bool, id: String) -> Rect2:
	var center: Vector2 = r.get_center()
	below = center.y < 480
	pos.x = clampf(center.x-298,19,1213)
	pos.y = minf(r.end.y+22,948) if below else maxf(r.position.y-113,10)
	side = id.begins_with("answer") or id == "next"
	if side:
		pointing_left = center.x < 960
		pos = Vector2(1200 if pointing_left else 33,center.y-44)
	elif id.begins_with("own") or id.begins_with("cell"):
		pos = Vector2(clampf(pos.x,171,621),732)
		if center.x >= 1300:
			pos = Vector2(560,690)   # 16：右下是说明栏的按钮，引导条让到左边
	elif id.begins_with("path"):
		pos.y = 103
		below = false
	elif id.begins_with("good"):
		pos = Vector2(maxf(295,pos.x),103)
		below = false
	elif id.begins_with("plank") or id.begins_with("seg"):
		pos.y = 658
		below = true
	elif id in ["service","spares"]:
		pos = Vector2(560,560)
		below = false
	elif id.begins_with("foe"):
		pos = Vector2(1222,420)   # 傍晚前指对方的物品：引导条放在右边说明栏，不压对方的架子
		below = false
	elif id == "fight":
		pos = Vector2(758,112)
		below = false
	elif id.begins_with("pick"):
		pos.y = 238
		below = false
	arrow = Vector2(clampf(center.x,pos.x+21,pos.x+662),pos.y if below else pos.y+86)
	position = origin
	caption = hint
	large = big
	show()
	queue_redraw()
	return Rect2(pos+Vector2(486,4),Vector2(193,74))

func _draw() -> void:
	audit.clear()
	layer = 4
	slab(Rect2(pos,Vector2(686,86)))
	slab(Rect2(pos+Vector2(8,7),Vector2(474,71)),LIVE,-2)
	if side and pointing_left:
		shape([8,24,-26,46,8,62],INK,pos)
	elif side:
		shape([677,24,712,46,678,62],INK,pos)
	else:
		shape([-14,0,21,0,0,-20 if below else 20],INK,arrow)
	words(Rect2(pos+Vector2(14,3),Vector2(462,77)),caption,30,INK,false,1,2)
	words(Rect2(pos+Vector2(486,4),Vector2(193,74)),"Skip",25,PAPER,true,1)
