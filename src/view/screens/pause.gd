extends "res://src/view/screens/screen.gd"
var book := preload("res://src/view/screens/wordbook.gd").new()
var selected: String = "resume"

func reset_page() -> void:
	# 外壳保留底下那张画面，说明卡和指引也必须压在暂停单下方。
	z_index = 64
	selected = "resume"

func back() -> void:
	if overlay == "terms":
		open_panel("")
	else:
		send({"do":"resume"})

func activate(z: Dictionary) -> void:
	if z.id == "terms":
		open_panel("terms")
	else:
		super.activate(z)

func full_panel() -> bool:
	return overlay == "terms"

func paint_overlay() -> void:
	if overlay == "terms":
		book.paint(self)
	else:
		super.paint_overlay()

func hover(z: Dictionary) -> void:
	if overlay == "" and not z.is_empty():
		selected = z.id

func transparent_page() -> bool:
	return body.get("overlay",true)

func paint() -> void:
	if body.get("overlay",true):
		paper(Color(INK,0.42))
	else:
		water(890)
		sky(0.71)
		beam(Rect2(-margin.x,696,margin.x+1468,106),-121)
		person("提手",Rect2(369,231,493,489),"carry")
	slab(Rect2(1110,-margin.y-34,864+margin.x,size.y+69),PLUM)
	for x: int in [1314,1712]:
		draw_line(Vector2(x,-margin.y),Vector2(x,197),INK,21)
	slab(Rect2(1222,132,604,167),PAPER,-19)
	words(Rect2(1240,129,567,151),"歇一歇",76,INK,true,1)
	var actions: Dictionary = {"resume":"接着压","terms":"词表","settings":"设置","seen":"见过的","title":"存好，回标题","quit":"存好，走了"}
	var i: int = 0
	for id: String in actions:
		button(id,Rect2(1265,317+118*i,520,92),actions[id],{"do":id},selected == id)
		i += 1

## 词表开着时，滚轮和 PageUp/PageDown 按词表顺序换词；Esc 回到原来那页。
func _gui_input(event: InputEvent) -> void:
	if overlay == "terms" and event is InputEventMouseButton and event.pressed \
			and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		focus_id = book.step(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		queue_redraw()
		accept_event()
		return
	super._gui_input(event)

func key(code: Key) -> bool:
	if overlay == "terms" and code in [KEY_PAGEUP,KEY_PAGEDOWN]:
		keyboard = true
		focus_id = book.step(-1 if code == KEY_PAGEUP else 1)
		queue_redraw()
		return true
	return super.key(code)
