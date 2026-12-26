extends "res://src/view/screens/screen.gd"
var saved: bool
var selected: String
var first: bool
var elapsed: float = 0.0

const PIVOT := Vector2(1333,489)
const WATER_Y := 819.0
const LOOP := 7.6

func reset_page() -> void:
	saved = body.get("has_save",false)
	selected = "continue" if saved else "new"
	first = body.get("first",false) and not saved
	elapsed = 4.9 if motion == 0 else 0.0
	if first and motion > 0:
		set_process(true)

func _process(delta: float) -> void:
	super._process(delta)
	if first and motion > 0:
		elapsed = fmod(elapsed+delta,LOOP)
		set_process(true)

func hover(z: Dictionary) -> void:
	if not z.is_empty() and z.why == "":
		selected = z.id

func back() -> void:
	if first:
		first = false
		focus_id = ""
		queue_redraw()

func paint() -> void:
	if first:
		how_to_win()
		return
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

func how_to_win() -> void:
	sky(0.63,Vector2(776,15))
	water(WATER_Y)
	words(Rect2(70,59,861,160),"怎么算赢",115,INK,true)
	beam(Rect2(69,238,666,21),-8)
	words(Rect2(80,303,679,131),"把我这头压沉，\n让斗浸进水里舀。",45,INK,false,0,2)
	words(Rect2(80,480,673,123),"舀满三格，就赢这一晚。",43,PLUM,false,0,2)
	words(Rect2(80,642,657,129),"一共八晚，输满三晚就完。",40,INK,false,0,2)
	demonstration()
	button("new",Rect2(82,874,553,132),"去第一天",{"do":"new","tutorial":true},true,"",48)

func demonstration() -> void:
	var t: float = elapsed
	var hit: float = smoothstep(0.37,1.52,t)
	var lift: float = smoothstep(6.1,7.27,t)
	var low: float = hit-lift
	var angle: float = -0.327*low
	if motion == 2:
		angle -= 0.017*sin(smoothstep(1.15,1.98,t)*TAU)
	var water: float = clampf((t-1.39)*0.91,0,3)*(1-lift)
	shape([1076,1083,1308,488,1359,489,1575,1085],INK)
	shape([1277,1083,1333,713,1384,1085],WATER)
	draw_set_transform(margin+PIVOT,angle)
	beam(Rect2(-513,-22,1027,66),0)
	shape([-459,-23,-445,-116,-272,-120,-263,-22],INK)
	shape([-426,-99,-297,-99,-294,-91,-392,-88],PAPER)
	shape([-405,-115,-393,-183,-262,-193,-269,-116],INK)
	shape([-370,-119,-345,-190,-315,-194,-341,-116],GREEN)
	standing("提手",-137,-16,159)
	draw_set_transform(margin)
	var mine := PIVOT+Vector2(-400,37).rotated(angle)
	var theirs := PIVOT+Vector2(397,37).rotated(angle)
	scoop(mine,water,true)
	scoop(theirs,0,false)
	if water >= 3.0:
		slab(Rect2(765,183,376,105),GREEN,-9)
		words(Rect2(783,177,339,103),"这一晚赢了",42,PAPER,true,1)

func scoop(at: Vector2, filled: float, mine: bool) -> void:
	var p := at + Vector2(0,61)
	var plaque: Color = GREEN if mine else PLUM
	draw_line(at-Vector2(28,8),p-Vector2(67,-12),INK,13)
	draw_line(at+Vector2(23,-8),p+Vector2(56,12),INK,14)
	shape([-103,6,94,0,80,169,47,190,-64,184,-88,159],INK,p)
	for j: int in 3:
		var y: float = 120-j*49
		var x: float = 67+j*4
		shape([-x,y,x-4,y-3,x-8,y+39,-x+2,y+40],PAPER,p)
		var f: float = clampf(filled-j,0,1)
		if f > 0:
			var top_y: float = y+39-39*f
			shape([-x,top_y,x-4,top_y-3,x-8,y+39,-x+2,y+40],WATER,p)
	var label := Rect2(at+Vector2(-82,4),Vector2(164,53))
	slab(label,plaque,-4)
	words(label,"我" if mine else "对面",29,PAPER,true,1)
	if mine and p.y+175 >= WATER_Y:
		shape([-112,8,-156,-2,-136,8,-98,16],PAPER,Vector2(p.x,WATER_Y))
		shape([101,10,171,2,148,14,97,19],PAPER,Vector2(p.x,WATER_Y))
