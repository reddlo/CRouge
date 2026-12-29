extends "res://src/view/screens/press.gd"
## 说明卡是子控件。提示也放在子控件上，防止被卡遮住。
var pos: Vector2
var arrow: Vector2
var below: bool
var side: bool
var pointing_left: bool
var caption: String
var note: bool = false   # 一句说明（不是一个动作）：牌子上多一个 OK，点了就收

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 25
	hide()

## 牌子整块占的地方（设计坐标）。检查用它核对：牌子不许盖住它指的东西。
func box() -> Rect2:
	return Rect2(pos,Vector2(686,86))

func ok_rect() -> Rect2:
	return Rect2(pos+Vector2(392,8),Vector2(88,70))

func attach(r: Rect2, hint: String, origin: Vector2, big: bool, id: String, is_note: bool = false) -> Rect2:
	note = is_note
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
		# 去处卡从上到下占满场景区，牌子放上面下面都会压着它：放在它旁边（别的卡的图上），箭头紧挨着指它
		side = true
		pointing_left = r.end.x+34+686 <= 1901 and (center.x < 640 or r.position.x-34-686 < 19)
		pos = Vector2(r.end.x+34 if pointing_left else r.position.x-34-686,112)
	elif id.begins_with("good"):
		# 货架上哪一件都不压：牌子放到右边说明栏里，箭头朝左指那件货
		side = true
		pointing_left = true
		pos = Vector2(1222,clampf(center.y-44,250,420))
	elif id in ["buy","go"]:
		pos = Vector2(1213,r.end.y+14)   # 主按钮：牌子放在它下面（背包的抬头上），不压它上面那排按钮
		below = true
	elif id.begins_with("plank") or id.begins_with("seg"):
		pos.y = 658
		below = true
	elif id in ["service","spares"]:
		pos = Vector2(560,560)
		below = false
	elif id.begins_with("foe"):
		pos = Vector2(1222,330)   # 傍晚前指对方的物品：引导条放在右边说明栏，不压对方的架子，也不压底下「要重多少」那句
		below = false
	elif id == "fight":
		pos = Vector2(758,112)
		below = false
	elif id.begins_with("pick"):
		# 挑一件那页：上面是问的那句话、左右可能还有别的选项，都不压：放到选项下面那条空里，箭头朝上
		pos = Vector2(clampf(center.x-343,19,1213),692)
		below = true
	# 牌子不许盖住它指的东西：算出来压着了就挪到那东西的上面，上面放不下放下面
	if Rect2(pos,Vector2(686,86)).intersects(r):
		side = false
		below = r.position.y < 122
		pos.x = clampf(center.x-343,19,1213)
		pos.y = r.end.y+22 if below else r.position.y-108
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
	if note:
		words(Rect2(pos+Vector2(14,3),Vector2(372,77)),caption,30,INK,false,1,2)
		slab(Rect2(ok_rect()),INK)
		words(ok_rect(),"OK",30,PAPER,true,1)
	else:
		words(Rect2(pos+Vector2(14,3),Vector2(462,77)),caption,30,INK,false,1,2)
	words(Rect2(pos+Vector2(486,4),Vector2(193,74)),"Skip",25,PAPER,true,1)
