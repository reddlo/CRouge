extends "res://src/view/screens/screen.gd"

var selected: int = -1
var rank: int

func reset_page() -> void:
	rank = int(body.rank)
	if selected >= 0 and selected < body.options.size() and not body.options[selected].locked:
		return
	selected = 0
	for i: int in body.options.size():
		if not body.options[i].locked:
			selected = i
			break

func back() -> void:
	send({"do":"title"})

func activate(z: Dictionary) -> void:
	if z.id.begins_with("handle"):
		selected = int(z.id.trim_prefix("handle"))
	elif z.id == "lower" or z.id == "higher":
		send({"do":"pick","i":rank+(-1 if z.id == "lower" else 1)})
	else:
		super.activate(z)

func paint() -> void:
	words(Rect2(73,46,967,113),"怎么提？",79,INK,true)
	button("back",Rect2(1614,60,234,84),"回去")
	beam(Rect2(-margin.x,184,size.x,38),-13)
	for i: int in body.options.size():
		choice(i,body.options[i])
	slab(Rect2(-margin.x,643,size.x,492),PLUM,-19)
	var op: Dictionary = body.options[selected]
	words(Rect2(74,668,977,109),op.name,65,PAPER,true)
	words(Rect2(75,794,984,189),op.text,36,PAPER,false,0,4)
	words(Rect2(1249,662,456,92),"难度  第 %d 阶" % rank,38,PAPER,true,1)
	button("lower",Rect2(1129,661,102,99),"‹",{},false,"到底" if rank == 0 else "",36)
	var unavailable: String = "到顶" if rank >= body.rank_max else ""
	for opt: Dictionary in body.get("ranks",[]):
		if int(opt.rank) == rank+1 and opt.get("locked",false):
			unavailable = "未开"
		if int(opt.rank) == rank:
			words(Rect2(1134,774,692,93),opt.text,30,PAPER,false,1,2)
	button("higher",Rect2(1726,661,102,99),"›",{},false,unavailable,36)
	var action: Dictionary = {"do":"choose","i":int(op.get("i",selected))}
	button("start",Rect2(1129,893,697,121),"就这么提",action,true,"",48)

func choice(i: int, op: Dictionary) -> void:
	var x: float = 27+313*i
	var r := Rect2(x,231,301,385)
	var id: String = "handle%d" % i
	if selected == i:
		slab(r,GREEN,-8)
	var ink: Color = INK if op.locked else PLUM
	if i == 5:
		for offset: int in [91,204]:
			draw_line(Vector2(x+offset,206),Vector2(x+offset,375),INK,8)
	else:
		draw_line(Vector2(x+159,206),Vector2(x+159,304),INK,8)
	var form: int = ["plain","hook","loop","twist","bent","none"].find(op.id)
	handle_shape(form if form >= 0 else i,Vector2(x+23,256),ink,op.locked)
	words(Rect2(x+5,467,291,138),str(op.unlock) if op.locked else str(op.name),
		25 if op.locked else 41,PAPER if selected == i else INK,not op.locked,1,3)
	option(id)
	target(id,r,{},str(op.unlock) if op.locked else "")

func handle_shape(i: int, pos: Vector2, ink: Color, locked: bool) -> void:
	var paths: Array = [
		[5,186,26,75,71,21,170,8,230,53,246,172,207,181,191,72,154,48,84,58,59,93,48,182],
		[2,181,21,97,57,29,172,4,219,32,241,122,221,182,162,180,149,136,191,142,202,116,180,57,84,70,52,117,45,186],
		[0,178,4,67,43,11,179,0,238,59,249,175,192,202,134,174,126,105,164,113,174,154,208,143,194,77,169,52,74,56,44,85,45,179],
		[9,186,15,113,161,30,190,65,49,139,56,184],
		[3,177,57,105,39,63,102,6,190,13,241,151,194,172,156,61,112,52,94,72,115,108,52,186],
		[9,194,25,97,83,78,105,115,65,132,57,188]
	]
	shape(paths[i],INK,pos)
	if i == 3:
		shape([247,182,222,111,67,22,43,65,184,137,205,191],INK,pos)
	if i == 5:
		shape([149,134,171,81,223,99,251,173,200,190,188,135],INK,pos)
	else:
		shape([91,22,158,3,180,39,102,54],ink,pos)
	if not locked:
		shape([120,26,154,14,145,23],PAPER,pos)
		shape([3,164,57,161,53,201,5,197],INK,pos)
		shape([17,175,41,174,40,189,19,188],PAPER,pos)
