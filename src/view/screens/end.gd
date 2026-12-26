extends "res://src/view/screens/screen.gd"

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
	for choice: Dictionary in body.pick:
		var item_card: Dictionary = choice.get("card",choice)
		for c: Dictionary in view.get("shelf",{}).get("items",[]):
			if c.uid == choice.uid:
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
	sky(0.28,Vector2(907,-16))
	far_board(Vector2(147,349))
	water(865)
	words(Rect2(62,63,948,152),str(body.kind),99,INK,true)
	words(Rect2(883,179,961,136),body.stage,34,PLUM,false,0,3)
	for i: int in body.lines.size():
		var line: Dictionary = body.lines[i]
		words(Rect2(884,340+i*90,944,85),line.who+"　"+line.text,35,INK,true,0,2)
	var stats: Dictionary = body.stats
	var text: String = "低 %d 晚　高 %d 晚　见过 %d 件　花了 %d 块　响了 %d 回" % [
		stats.nights_won,stats.nights_lost,stats.items_seen,stats.money_spent,stats.rings]
	words(Rect2(880,570,974,79),text,27,PLUM,false,0,2)
	ending_board()
	if cards.is_empty():
		button("next",Rect2(1255,893,569,120),"回去",{"do":"next"},true)
	else:
		choose_item()

func ending_board() -> void:
	shape([196,1081,439,787,516,802,727,1081],INK)
	var angle: float = smoothstep(0.52,0.94,progress)*0.118
	draw_set_transform(margin+Vector2(480,745),angle)
	beam(Rect2(-margin.x-510,0,margin.x+902,90))
	if cards.is_empty():
		person("提手",Rect2(-449,-478,424,424),"aloft")
	else:
		person("提手",Rect2(-158,-401,505,505))
		if swallowing:
			var t: float = smoothstep(0.0,0.58,progress)
			var p: Vector2 = Vector2(560+146*(selected-offset),146).lerp(Vector2(73,-107),t)
			var rect := Rect2(Vector2(480,745)+p.rotated(angle)-Vector2(87,71),Vector2(174,142))
			var image: Control = common.place(cards[selected],rect,false,2)
			if image != null:
				image.rotation = angle
			else:
				item(cards[selected],Rect2(p-Vector2(87,71),Vector2(174,142)))
	draw_set_transform(margin)

func choose_item() -> void:
	words(Rect2(894,674,737,79),"吞哪一件？",49,INK,true)
	if cards.size() > 6:
		button("flip",Rect2(1620,675,220,74),"换一排",{},false,"",27)
	for i: int in range(offset,mini(cards.size(),offset+6)):
		var id: String = "swallow%d" % i
		var x: float = 895+(i-offset)*157
		var r := Rect2(x,796,145,241)
		var live: bool = i == selected and primary(id)
		slab(r,LIVE if live else PAPER,-5)
		if i != selected or not swallowing:
			item(cards[i],Rect2(x+7,805,131,139))
		words(Rect2(x+5,947,135,78),cards[i].name,26,INK,true,1,2)
		option(id)
		target(id,r,{"do":"pick","i":int(body.pick[i].i)})
