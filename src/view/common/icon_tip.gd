class_name IconTip
extends Control
## 小图标悬停：图标旁边一块墨底，第一行名字（加粗），下面一句效果。压在所有画面、物品和说明栏上面。
## 坐标跟画面一样是 1920×1080 的逻辑坐标；position 由画面设成它的 margin。

const Cut := preload("res://src/view/common/cut_theme.gd")
const WIDTH := 560.0
const PAD := 14.0

var anchor := Rect2()
var title := ""
var text := ""
var large := false

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 40
	size = Vector2(1920,1080)
	hide()

## 换一个图标（或 rect 为空时收起）。同一个图标不重画。
func show_tip(rect: Rect2, name_line: String, effect: String, big: bool) -> void:
	if not rect.has_area() or (name_line == "" and effect == ""):
		if visible:
			hide()
		return
	if visible and rect == anchor and name_line == title and effect == text and big == large:
		return
	anchor = rect
	title = name_line
	text = effect
	large = big
	show()
	queue_redraw()

func box() -> Rect2:
	var px := 30 if large else 24
	var font := Cut.body()
	var inner := WIDTH-PAD*2
	var h := PAD*2
	if title != "":
		h += px*1.25*Cut.wrap(Cut.title(),title,px,inner).size()
	if text != "":
		h += px*1.25*Cut.wrap(font,text,px,inner).size()
	var w := WIDTH
	if text == "":
		w = minf(WIDTH,Cut.title().get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+PAD*2)
	var at := Vector2(anchor.position.x,anchor.end.y+8)
	if at.y+h > 1072:
		at.y = anchor.position.y-8-h
	at.x = clampf(at.x,8,1912-w)
	at.y = clampf(at.y,8,1072-h)
	return Rect2(at,Vector2(w,h))

func _draw() -> void:
	var r := box()
	var px := 30 if large else 24
	Cut.slab(self,r,Cut.INK)
	Cut.outline(self,r,Cut.PAPER,2)
	var y := r.position.y+PAD
	for value: String in [title,text]:
		if value.is_empty():
			continue
		var heading := value == title
		var face := Cut.title() if heading else Cut.body()
		for line: String in Cut.wrap(face,value,px,r.size.x-PAD*2):
			Cut.ink(self,face,Vector2(r.position.x+PAD,y+px),line,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Cut.WATER if heading else Cut.PAPER)
			y += px*1.25
