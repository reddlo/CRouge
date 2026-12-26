extends "res://src/view/screens/screen.gd"
var selected: String = "resume"

func reset_page() -> void:
	# 外壳保留底下那张画面，说明卡和指引也必须压在暂停单下方。
	z_index = 64
	selected = "resume"

func back() -> void:
	send({"do":"resume"})

func hover(z: Dictionary) -> void:
	if not z.is_empty():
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
	var actions: Dictionary = {"resume":"接着压","settings":"设置","seen":"见过的","title":"存好，回标题","quit":"存好，走了"}
	var i: int = 0
	for id: String in actions:
		button(id,Rect2(1265,336+126*i,520,98),actions[id],{"do":id},selected == id)
		i += 1
