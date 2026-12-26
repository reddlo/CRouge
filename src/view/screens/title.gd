extends "res://src/view/screens/screen.gd"
var saved: bool
var selected: String

func reset_page() -> void:
	saved = body.get("has_save",false)
	selected = "continue" if saved else "new"
	if body.get("first",false) and not saved:
		start_first.call_deferred()

func start_first() -> void:
	if is_inside_tree() and body.get("first",false):
		send({"do":"new","tutorial":true})

func hover(z: Dictionary) -> void:
	if not z.is_empty() and z.why == "":
		selected = z.id

func back() -> void:
	pass

func paint() -> void:
	sky(0.91,Vector2(705,19))
	far_board(Vector2(957,572))
	water(918)
	shape([307,1080,551,825,647,825,931,1080],INK)
	beam(Rect2(-margin.x,741,margin.x+1274,112))
	person("提手",Rect2(286,288,570,575))
	words(Rect2(73,31,1079,236),"沉的那头",193,INK,true)
	for i: int in 3:
		draw_line(Vector2(991+i*39,741),Vector2(968+i*39,772),GREEN,11)
	var labels: Dictionary = {"continue":"接着压","new":"新的一局","seen":"见过的","settings":"设置","quit":"走了"}
	var i: int = 0
	for id: String in labels:
		var why: String = "还没有存档" if id == "continue" and not saved else ""
		var x: float = [1382,1338,1378,1402,1369][i]
		button(id,Rect2(x,338+135*i,438,111),labels[id],{"do":id},selected == id,why,45)
		i += 1
