extends "res://src/view/screens/day_screen.gd"

var spoken: int = 1
var cursor: int = 0

func reset_page() -> void:
	super.reset_page()
	spoken = body.lines.size() if body.get("reply") != null else mini(1,body.lines.size())
	cursor = 0
	for i: int in body.choices.size():
		if body.choices[i].ok:
			cursor = i
			break

func guiding() -> bool:
	return super.guiding() and (guide.get("point","") != "choices.marks" or spoken >= body.lines.size())

func hover(z: Dictionary) -> void:
	if z.get("id","").begins_with("answer") and z.why == "":
		cursor = int(z.id.trim_prefix("answer"))

func activate(z: Dictionary) -> void:
	match z.id:
		"more","speech":
			spoken = mini(body.lines.size(),spoken+1)
		"all":
			spoken = body.lines.size()
		"rack":
			open_panel("shelf")
		_:
			super.activate(z)

func paint() -> void:
	water(910)
	sky(top.sky,Vector2(-700,-61))
	if body.who in ["一堆","浅浅","垫子"]:
		far_board(Vector2(-184,289))
	beam(Rect2(-margin.x,813,margin.x+736,86),51)
	shape([212,1080,364,898,397,897,565,1080],INK)
	standing(body.who,358,846,704)
	slab(Rect2(106,884,547,88),PLUM,-12)
	words(Rect2(122,871,515,97),body.who,43,PAPER,true,1)
	button("rack",Rect2(77,49,264,83),"看架子")
	button("pause",Rect2(1706,43,158,69),"暂停",{"do":"pause"},false,"",29)
	words(Rect2(763,33,898,110),body.get("title",""),62,INK,true)
	words(Rect2(766,152,1081,138),body.stage,30,PLUM,false,0,3)
	beam(Rect2(756,307,1103,16),-6)
	speech()
	if body.get("reply") != null:
		button("next",Rect2(1344,913,498,104),"走了",{"do":"next"},true)
	elif spoken < body.lines.size():
		target("speech",Rect2(754,326,1119,455))
		button("all",Rect2(771,919,484,98),"一口气听完")
		button("more",Rect2(1340,919,498,98),"再听一句",{},true)
	else:
		answers()

func utterance(line: Dictionary) -> String:
	var who: String = str(line.who) if line.get("who") != null else ""
	var text: String = str(line.get("text",""))
	if text.is_empty():
		return str(line.get("aside",""))
	return (who+"　" if who != "" else "")+text

func speech() -> void:
	var pos: float = 342
	for i: int in spoken:
		var line: Dictionary = body.lines[i]
		var txt: String = utterance(line)
		var rows: int = wrap_text(_body,txt,30 if large else 27,1077).size()
		var h: float = maxi(1,rows)*38+8
		words(Rect2(767,pos,1077,h),txt,29,INK,false,0,rows)
		pos += h+8
	if body.get("reply") != null:
		slab(Rect2(746,646,1110,184),PLUM,-5)
		words(Rect2(785,648,1036,166),utterance(body.reply),36,PAPER,false,0,3)

func answers() -> void:
	for i: int in body.choices.size():
		var c: Dictionary = body.choices[i]
		var id: String = "answer%d" % i
		var r := Rect2(751,636+137*i,1114,120)
		var live: bool = c.ok and cursor == i and primary(id)
		var fg: Color = INK if live else PAPER
		slab(r,LIVE if live else (INK if c.ok else PLUM),-4)
		var tags: String = "   ".join(c.marks)
		if not c.ok:
			tags = c.why+"  "+tags
		words(Rect2(777,r.position.y,510,116),"%d   %s" % [i+1,c.text],32,fg,true,0,2)
		words(Rect2(1313,r.position.y,522,116),tags,25,fg,false,2,3)
		option(id)
		target(id,r,{"do":"choose","i":int(c.i)},"" if c.ok else c.why)

func paint_overlay() -> void:
	if overlay == "shelf":
		paint_shelf()
		button("back",Rect2(773,539,380,90),"接着听",{},true)
	else:
		super.paint_overlay()
