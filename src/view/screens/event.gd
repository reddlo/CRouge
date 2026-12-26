extends "res://src/view/screens/workbench.gd"

var spoken: int = 1
var cursor: int = 0
var text_offset: float
var on_right: bool
var pace: float
var revealed: float
var length: int

func reset_page() -> void:
	super.reset_page()
	spoken = body.lines.size() if body.get("reply") != null else mini(1,body.lines.size())
	on_right = facing(body.who,mood(body)) == "left"
	text_offset = -691 if on_right else 0
	var pref: int = int(view.get("settings",{}).get("dialogue",2))
	pace = [16.0,36.0,0.0][clampi(pref,0,2)] if motion > 0 else 0.0
	start_line()
	cursor = 0
	for i: int in body.choices.size():
		if body.choices[i].ok:
			cursor = i
			break

func start_line() -> void:
	length = 0
	revealed = 1
	if pace > 0 and spoken > 0 and body.get("reply") == null:
		length = utterance(body.lines[spoken-1]).length()
		set_process(true)

func _process(delta: float) -> void:
	super._process(delta)
	if revealed < length:
		if overlay == "" and turn == 0:
			revealed = minf(length,revealed+pace*delta)
		set_process(true)

func guiding() -> bool:
	return super.guiding() and (guide.get("point","") != "choices.marks" or spoken >= body.lines.size())

func hover(z: Dictionary) -> void:
	if z.get("id","").begins_with("answer") and z.why == "":
		cursor = int(z.id.trim_prefix("answer"))

func activate(z: Dictionary) -> void:
	match z.id:
		"more","speech":
			spoken = mini(body.lines.size(),spoken+1)
			start_line()
		"all":
			spoken = body.lines.size()
			length = 0
		"rack":
			open_panel("shelf")
		_:
			super.activate(z)

func paint() -> void:
	world.paint(self,margin,0.56 if on_right else 0.28)
	var dx: float = 1190 if on_right else 0
	var foot: float = 610 if on_right else 823
	var span: float = 526 if on_right else 679
	if not on_right:
		beam(Rect2(-margin.x,791,margin.x+706,86),51)
	else:
		beam(Rect2(1158,602,690,53),-4)
	standing(body.who,dx+358,foot,span,mood(body))
	var title_y: float = 777 if on_right else 867
	if guiding() and guide.get("point","") == "choices.marks":
		title_y = 926 if guided_answer() < 2 else 751
	slab(Rect2(dx+106,title_y+10,547,88),PLUM,-12)
	words(Rect2(dx+122,title_y,515,97),body.who,43,PAPER,true,1)
	slab(Rect2(text_offset+723,14,1170,1035),PAPER,-10)
	button("rack",Rect2(dx+77,49,264,83),"看架子")
	button("pause",Rect2(1706,43,158,69),"暂停",{"do":"pause"},false,"",29)
	words(Rect2(text_offset+763,33,898,110),body.get("title",""),62,INK,true)
	words(Rect2(text_offset+766,152,1081,138),body.stage,30,PLUM,false,0,3)
	beam(Rect2(text_offset+756,307,1103,16),-6)
	speech()
	if body.get("reply") != null:
		button("next",Rect2(text_offset+1344,913,498,104),"走了",{"do":"next"},true)
	elif spoken < body.lines.size():
		target("speech",Rect2(text_offset+754,326,1119,455))
		button("all",Rect2(text_offset+771,919,484,98),"一口气听完")
		button("more",Rect2(text_offset+1340,919,498,98),"再听一句",{},true)
	else:
		answers()

func guided_answer() -> int:
	for i: int in body.choices.size():
		if body.choices[i].ok:
			return i
	return 0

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
		var letters: int = int(revealed) if i == spoken-1 and revealed < length else -1
		words(Rect2(text_offset+767,pos,1077,h),txt,29,INK,false,0,rows,letters)
		pos += h+8
	if body.get("reply") != null:
		slab(Rect2(text_offset+746,646,1110,184),PLUM,-5)
		words(Rect2(text_offset+785,648,1036,166),utterance(body.reply),36,PAPER,false,0,3)

func answers() -> void:
	for i: int in body.choices.size():
		var c: Dictionary = body.choices[i]
		var id: String = "answer%d" % i
		var r := Rect2(text_offset+751,636+137*i,1114,120)
		var live: bool = c.ok and cursor == i and primary(id)
		var fg: Color = INK if live else PAPER
		slab(r,LIVE if live else (INK if c.ok else PLUM),-4)
		var tags: String = "   ".join(c.marks)
		if not c.ok:
			tags = c.why+"  "+tags
		words(Rect2(text_offset+777,r.position.y,510,116),"%d   %s" % [i+1,c.text],32,fg,true,0,2)
		words(Rect2(text_offset+1313,r.position.y,522,116),tags,25,fg,false,2,3)
		option(id)
		target(id,r,{"do":"choose","i":int(c.i)},"" if c.ok else c.why)

func paint_overlay() -> void:
	if overlay == "shelf":
		paint_shelf()
		button("back",Rect2(773,539,380,90),"接着听",{},true)
	else:
		super.paint_overlay()
