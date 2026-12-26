extends "res://src/view/screens/press.gd"
## 这块字板不截鼠标。停在货物、空格或另一件上时只用宿主刚刚查回的字句。
const Detail := preload("res://src/view/common/item_card.gd")
var columns: Array[Dictionary]
var captions: Array[String]
var reason: String
var compact: bool
var hint: String

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 7
	size = Vector2(1920,1080)

func present(origin: Vector2, big: bool, small: bool, pair: Array[Dictionary],
		titles: Array[String], why: String, placement: String) -> void:
	large = big
	position = origin
	columns = pair
	captions = titles
	reason = why
	compact = small
	hint = placement
	show()
	queue_redraw()

func _draw() -> void:
	audit.clear()
	layer = 6
	var y: float = 703 if compact else 316
	var h: float = 167 if compact else 366
	var x: float = 117 if compact else 41
	var w: float = 1685 if compact else 1398
	var col: float = (w-88)*0.5
	slab(Rect2(x,y,w,h),INK,-2)
	for i: int in 2:
		draw_column(i,Rect2(x+8+(col+72)*i,y+8,col,h-16))
	var p := Vector2(x+w*0.5,y+h*0.5)
	shape([-27,-7,2,-8,2,-22,29,0,2,22,2,7,-27,8],PAPER,p)

func draw_column(i: int, r: Rect2) -> void:
	var data: Dictionary = columns[i]
	var other: Dictionary = columns[1-i]
	var accent: Color = PLUM if i == 0 or reason != "" else GREEN
	slab(r,PAPER,-2)
	var x: float = r.position.x
	var y: float = r.position.y
	var w: float = r.size.x
	var h: float = 58 if compact else 72
	slab(Rect2(x,y,w,h),accent,-1)
	words(Rect2(x+14,y,99,h),"现在" if i == 0 else "之后",33,PAPER,true,1)
	words(Rect2(x+121,y,w-135,h),captions[i],26,PAPER,false,2)
	var content := Rect2(x+15,y+h+3,w-30,r.size.y-h-8)
	if i == 1 and (reason != "" or hint != ""):
		words(content,reason if reason != "" else hint,30,PLUM,false,1,2 if compact else 5)
		return
	if data.is_empty():
		words(content,"今天还没挂上" if i == 0 else "不在架上",29,INK,false,1)
		return
	var rows: Array = data.get("lines",[])
	var previous: Array = other.get("lines",[])
	var selected: Array[int] = entries(rows,previous)
	var step: float = minf(95,content.size.y/maxi(1,selected.size()))
	for j: int in selected.size():
		var k: int = selected[j]
		var line: String = Detail.effect(rows[k]) if rows[k] is Dictionary else str(rows[k])
		var changed: bool = k >= previous.size() or rows[k] != previous[k]
		var at: float = content.position.y+j*step
		if changed:
			slab(Rect2(x+14,at+9,11,step-18),accent,-2)
		words(Rect2(x+36,at,w-50,step),line,27,accent if changed else INK,false,0,2 if step < 106 else 3)

func entries(rows: Array, old: Array) -> Array[int]:
	var out: Array[int] = []
	if compact:
		for i: int in rows.size():
			if i >= old.size() or rows[i] != old[i]:
				out.append(i)
				return out
	for i: int in mini(1 if compact else 3,rows.size()):
		out.append(i)
	return out
