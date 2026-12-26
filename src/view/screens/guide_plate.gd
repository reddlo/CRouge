extends "res://src/view/screens/press.gd"
## 说明卡是子控件。提示也放在子控件上，防止被卡遮住。
var pos: Vector2
var arrow: Vector2
var below: bool
var caption: String

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 25
	hide()

func attach(r: Rect2, hint: String, origin: Vector2, big: bool) -> Rect2:
	var center: Vector2 = r.get_center()
	below = center.y < 480
	pos.x = clampf(center.x-298,19,1213)
	pos.y = minf(r.end.y+22,948) if below else maxf(r.position.y-113,10)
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
	shape([-14,0,21,0,0,-20 if below else 20],INK,arrow)
	words(Rect2(pos+Vector2(14,3),Vector2(462,77)),caption,30,INK,false,1)
	words(Rect2(pos+Vector2(486,4),Vector2(193,74)),"跳过引导",25,PAPER,true,1)
