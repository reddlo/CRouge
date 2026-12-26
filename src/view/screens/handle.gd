extends "res://src/view/screens/screen.gd"

const FORMS := ["plain","gou","dou","jia","tao","ding"]
const NAMES := ["周正","两头钩","塌腰","并脚","弯里弯","一身坑"]
var selected: int = -1
var rank: int

func reset_page() -> void:
	rank = int(body.get("rank",0))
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
	words(Rect2(73,46,967,113),"挑个起始能力",79,INK,true)
	button("back",Rect2(1614,60,234,84),"回去")
	beam(Rect2(-margin.x,184,size.x,38),-13)
	for i: int in body.options.size():
		choice(i,body.options[i])
	slab(Rect2(-margin.x,643,size.x,492),PLUM,-19)
	var op: Dictionary = body.options[selected]
	words(Rect2(74,668,977,109),form_name(op,selected),65,PAPER,true)
	words(Rect2(75,794,984,189),op.text,36,PAPER,false,0,4)
	if body.has("rank_max") and body.has("rank") and can("pick"):
		difficulty()
	var action: Dictionary = {"do":"choose","i":int(op.get("i",selected))}
	button("start",Rect2(1129,893,697,121),"就这么弯",action,true,"",48)

func difficulty() -> void:
	words(Rect2(1249,662,456,92),"难度  第 %d 阶" % rank,38,PAPER,true,1)
	button("lower",Rect2(1129,661,102,99),"‹",{},false,"到底" if rank == 0 else "",36)
	var unavailable: String = "到顶" if rank >= body.rank_max else ""
	for opt: Dictionary in body.get("ranks",[]):
		if int(opt.rank) == rank+1 and opt.get("locked",false):
			unavailable = "未开"
		if int(opt.rank) == rank:
			words(Rect2(1134,774,692,93),opt.text,30,PAPER,false,1,2)
	button("higher",Rect2(1726,661,102,99),"›",{},false,unavailable,36)

func form_number(op: Dictionary, i: int) -> int:
	var named: int = NAMES.find(op.name)
	if named >= 0:
		return named
	var by_id: int = FORMS.find(op.id)
	return by_id if by_id >= 0 else i

func form_name(op: Dictionary, i: int) -> String:
	return NAMES[form_number(op,i)]

func choice(i: int, op: Dictionary) -> void:
	var x: float = 27+313*i
	var r := Rect2(x,231,301,385)
	var id: String = "handle%d" % i
	if selected == i:
		slab(r,GREEN,-8)
	var form: int = form_number(op,i)
	var x_pin: float = x+150
	var y_pin: float = 320 if form == 2 else 271
	draw_line(Vector2(x_pin,206),Vector2(x_pin,y_pin),INK,8)
	if not draw_form(form,Rect2(x+18,236,264,221),op.locked):
		handle_shape(form,Vector2(x+25,256),op.locked)
	var unlock: String = str(op.unlock).replace("（委托 32）","")
	words(Rect2(x+5,467,291,138),unlock if op.locked else form_name(op,i),
		25 if op.locked else 41,PAPER if selected == i else INK,not op.locked,1,3)
	option(id)
	target(id,r,{},unlock if op.locked else "")

func draw_form(i: int, dest: Rect2, locked: bool) -> bool:
	var who: String = resident_id("提手")
	var pose: String = FORMS[i]
	var tex: Texture2D = image_at("res://assets/art/characters/%s/%s.png" % [who,pose])
	if tex == null:
		return false
	var box: Array = _residents.get("poses",{}).get(who,{}).get(pose,{}).get("bounds",[])
	var region := Rect2(Vector2.ZERO,tex.get_size())
	if box.size() == 4:
		region = Rect2(box[0],box[1],box[2]-box[0],box[3]-box[1])
	var ratio: Vector2 = dest.size/region.size
	var span: Vector2 = region.size*minf(ratio.x,ratio.y)
	var to := Rect2(dest.get_center()-span*0.5,span)
	draw_texture_rect_region(tex,to,region,Color.BLACK if locked else Color.WHITE)
	return true

func handle_shape(i: int, p: Vector2, locked: bool) -> void:
	match i:
		0:
			shape([4,186,24,79,61,26,159,9,217,40,246,179,199,188,182,73,
				147,51,86,62,64,93,49,189],INK,p)
		1:
			shape([4,186,0,121,25,69,76,15,169,4,217,37,249,122,238,189,
				176,199,145,158,164,130,184,155,207,151,200,99,177,52,88,57,
				54,95,39,152,64,159,84,123,108,152,77,197],INK,p)
		2:
			shape([1,178,24,48,57,6,94,43,126,64,156,45,189,8,228,39,248,175,
				206,187,189,70,157,102,119,115,62,73,41,191],INK,p)
		3:
			shape([103,193,36,127,24,62,72,13,151,3,207,24,232,84,210,134,
				148,195,128,162,174,102,176,58,135,46,90,55,73,85,83,115,122,170],INK,p)
		4:
			shape([3,188,11,85,62,21,148,1,209,19,249,108,245,181,209,187,
				204,121,175,56,131,43,84,59,51,102,38,188],INK,p)
			shape([65,178,73,120,107,82,160,72,188,121,184,158,157,186,
				121,173,123,140,147,144,149,112,121,115,102,142,97,186],INK,p)
		5:
			shape([4,188,8,141,36,131,18,110,30,58,57,67,56,32,87,11,
				102,31,121,6,157,3,162,30,189,13,221,39,203,65,238,68,246,106,
				220,122,248,139,244,192,193,183,183,100,158,70,110,64,76,95,71,136,56,191],INK,p)
	if not locked:
		var band := Vector2(0,54 if i == 2 else 0)
		shape([95,13,151,5,163,42,107,53],PLUM,p+band)
		shape([105,15,145,8,148,16,111,22],GREEN,p+band)
		shape([117,32,145,21,139,29],PAPER,p+band)
