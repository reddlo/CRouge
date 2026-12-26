extends "res://src/view/screens/screen.gd"

const ENDINGS := {"先住下":"ending_settle","动了一下":"ending_moved","本户":"ending_household",
	"今晚我来":"ending_tonight","平":"ending_flat","差一粒":"ending_flat"}
var world := preload("res://src/view/screens/scenery.gd").new()
var selected: int
var progress: float
var swallowing: bool
var cards: Array[Dictionary] = []
var offset: int

func reset_page() -> void:
	selected = 0
	offset = 0
	progress = 0
	swallowing = false
	cards.clear()
	if ENDINGS.has(body.kind):
		world.still(ENDINGS[body.kind])
	# 架上空时骨架从背囊里列；can 里没有 pick 就不让挑，只给「回去」。
	if not can("pick"):
		return
	for choice: Dictionary in body.pick:
		var item_card: Dictionary = choice.get("card",choice)
		for c: Dictionary in view.get("shelf",{}).get("items",[])+view.get("bag",{}).get("items",[]):
			if int(c.get("uid",-1)) == int(choice.get("uid",-2)):
				item_card = c
		cards.append(item_card)

func hover(z: Dictionary) -> void:
	if z.get("id","").begins_with("swallow") and not swallowing:
		selected = int(z.id.trim_prefix("swallow"))

func back() -> void:
	if not swallowing:
		super.back()

func activate(z: Dictionary) -> void:
	if swallowing:
		return
	if z.id == "flip":
		offset = 0 if offset > 0 else 6
		selected = offset
	elif z.id.begins_with("swallow"):
		selected = int(z.id.trim_prefix("swallow"))
		swallowing = true
		if motion > 0:
			var tween := create_tween()
			tween.tween_method(move_board,0.0,1.0,0.83 if motion == 2 else 0.38)
			await tween.finished
		else:
			move_board(1)
			await get_tree().process_frame
		if swallowing:
			send(z.action)
	else:
		super.activate(z)

func move_board(t: float) -> void:
	progress = t
	queue_redraw()

func paint() -> void:
	if ENDINGS.has(body.kind) and cards.is_empty() and (body.get("choices",[]).is_empty() or not can("choose")):
		finale()
		return
	sky(0.28,Vector2(907,-16))
	water(866)
	if body.kind != "先住下":
		far_board(Vector2(8,271))
	var heading: String = body.kind if body.kind != "" else "最后一件"
	words(Rect2(62,59,824,148),heading,99,INK,true)
	words(Rect2(883,171,961,142),body.stage,34,PLUM,false,0,3)
	var y: float = 333
	for line: Dictionary in body.lines:
		var label: String = (show_of(str(line.who))+"　" if line.get("who","") != "" else "")+str(line.text)
		var rows: int = wrap_text(_body,label,35 if large else 31,944).size()
		var h: float = rows*44+9
		words(Rect2(884,y,944,h),label,34,INK,false,0,rows)
		y += h+18
	ending_board()
	# 账刻在水线下，和对白分两块。对白变长也不会把最后一句压在账面上。
	slab(Rect2(35,912,823,136),INK,-7)
	words(Rect2(53,907,787,136),record(),27,PAPER,false,1,3)
	if not cards.is_empty():
		choose_item()
	var choices: Array = body.get("choices",[]) if can("choose") else []
	for i: int in choices.size():
		var c: Dictionary = choices[i]
		button("ending%d" % i,Rect2(893+i*471,366,430,115),str(c.text),{"do":"choose","i":int(c.i)},cards.is_empty() and i == 0)
	if cards.is_empty() and choices.is_empty():
		var done: bool = body.get("done",false)
		button("next",Rect2(1255,893,569,120),"回去",{"do":"title" if done else "next"},true)

func finale() -> void:
	world.paint(self,margin,1.0)
	words(Rect2(61,18,793,141),body.kind,98,INK,true)
	var lines: Array[String] = [str(body.stage)]
	var postscript: String = ""
	for i: int in body.lines.size():
		var part: Dictionary = body.lines[i]
		var line: String = (show_of(str(part.who))+"　" if part.get("who","") != "" else "")+str(part.text)
		if i == body.lines.size()-1:
			postscript = line
		else:
			lines.append(line)
	# 最后一声留在水线下面，前面所有旁白只占原画留出的右上净区。
	var box := Rect2(882,172,968,312)
	var rows: Array[int] = []
	var total: int = 0
	for line: String in lines:
		var count: int = wrap_text(_body,line,34 if large else 31,box.size.x).size()
		rows.append(count)
		total += count
	var step: float = minf(44,(box.size.y-10*(lines.size()-1))/maxi(1,total))
	var y: float = box.position.y
	for i: int in lines.size():
		words(Rect2(box.position.x,y,box.size.x,step*rows[i]),lines[i],33,PLUM if i == 0 else INK,false,0,rows[i])
		y += step*rows[i]+10
	words(Rect2(1171,733,697,113),postscript,39,PLUM,false,0,2)
	slab(Rect2(1026,876,493,159),INK,-6)
	words(Rect2(1041,877,458,151),record(true),27,PAPER,false,1,4)
	button("next",Rect2(1545,879,321,149),"回去",{"do":"title" if body.get("done",false) else "next"},true,"",50)

func record(balanced: bool = false) -> String:
	var labels := {"nights_won":"低 %d 晚","nights_lost":"高 %d 晚","items_seen":"见过 %d 件",
		"money_spent":"花了 %d 金币","rings":"响了 %d 回","delivered":"送到 %d 件"}
	var values: PackedStringArray = []
	for key: String in labels:
		if body.stats.has(key):
			values.append(labels[key] % int(body.stats[key]))
	if balanced and values.size() == 4:
		return "%s　%s\n%s　%s" % [values[0],values[1],values[2],values[3]]
	return "　".join(values)

func ending_board() -> void:
	if body.kind == "先住下":
		person("提手",Rect2(50,215,704,704),"aloft")
		return
	if body.kind == "今晚我来":
		beam(Rect2(-margin.x-36,548,margin.x+904,86))
		standing("垫子",512,553,542,"rest")
		person("提手",Rect2(274,570,394,394))
		return
	shape([196,1081,439,787,516,802,727,1081],INK)
	var angle: float = smoothstep(0.52,0.94,progress)*0.118
	if body.kind == "本户":
		angle = 0.26
	draw_set_transform(margin+Vector2(480,745),angle)
	beam(Rect2(-margin.x-510,0,margin.x+902,90))
	if not cards.is_empty():
		person("提手",Rect2(-154,-400,505,505))
		if swallowing:
			draw_swallow(angle)
	elif body.kind == "平":
		person("封口",Rect2(-239,-441,468,468))
		person("提手",Rect2(-103,-587,230,230))
	else:
		person("提手",Rect2(-221,-415,578,578),"last")
	draw_set_transform(margin)

func draw_swallow(angle: float) -> void:
	var t: float = smoothstep(0.0,0.58,progress)
	var p: Vector2 = Vector2(488+157*(selected-offset),146).lerp(Vector2(73,-107),t)
	var rect := Rect2(Vector2(480,745)+p.rotated(angle)-Vector2(87,71),Vector2(174,142))
	var image: Control = common.place(cards[selected],rect,2)
	if image != null:
		image.rotation = angle
	else:
		item(cards[selected],Rect2(p-Vector2(87,71),Vector2(174,142)))

func choose_item() -> void:
	words(Rect2(894,674,737,79),"吞哪一件？",49,INK,true)
	if cards.size() > 6:
		button("flip",Rect2(1620,675,220,74),"换一排",{},false,"",27)
	for i: int in range(offset,mini(cards.size(),offset+6)):
		var id: String = "swallow%d" % i
		var x: float = 895+(i-offset)*157
		var r := Rect2(x,796,145,241)
		var live: bool = i == selected and primary(id)
		slab(r,PAPER,-5)
		if live:
			slab(Rect2(x,946,145,90),LIVE,-3)
		if i != selected or not swallowing:
			item(cards[i],Rect2(x+7,805,131,139))
		words(Rect2(x+5,947,135,78),cards[i].name,26,INK,true,1,2)
		option(id)
		target(id,r,{"do":"pick","i":int(body.pick[i].i)})
