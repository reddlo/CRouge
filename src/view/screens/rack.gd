extends "res://src/view/screens/workbench.gd"

func reset_page() -> void:
	super.reset_page()
	if int(top.day) == 8:
		world.still("night8_eve")

func paint() -> void:
	if int(top.day) == 8:
		eighth_night()
		return
	slab(Rect2(32,102,1203,628),PAPER,-7)
	slab(Rect2(1259,307,618,426),PAPER,-5)
	header()
	var foe: Dictionary = body.foe
	var who: String = foe.get("who",foe.name)
	standing(who,149,293,180,mood(foe))
	var warnings: Array = body.warn.duplicate()
	notice(foe,warnings)
	if warnings.is_empty():
		words(Rect2(1298,337,536,211),"指向对面的物品，\n看看它怎么响。",32,PLUM,false,1,2)
	row(Live.row(foe.shelf,foe.get("live",[]),foe.get("arms",rack.arms)),Rect2(80,298,1138,231 if held.is_empty() else 202))
	planks(92,536 if held.is_empty() else 511,foe.get("planks",[]),"对面",PLUM)
	planks(92,645 if held.is_empty() else 601,body.get("planks",[]),"我的",GREEN)
	for i: int in warnings.size():
		slab(Rect2(1287,347+81*i,27,34),PLUM,7)
		words(Rect2(1339,328+81*i,535,77),warnings[i],30,INK,false,0,2)
	button("fight",Rect2(1280,597,583,132 if held.is_empty() else 79),"压",{"do":"fight"},true,"",72)
	paint_shelf()

func eighth_night() -> void:
	header(false)
	var foe: Dictionary = body.foe
	draw_set_transform(margin+Vector2(5,104),0,Vector2(0.36,0.36))
	world.paint(self,Vector2.ZERO,1.0)
	draw_set_transform(margin)
	slab(Rect2(709,103,1186,642),PAPER,-4)
	words(Rect2(732,103,225,78),foe.name,45,INK,true)
	words(Rect2(965,105,290,72),foe.origin,26,PLUM,false,0,2)
	money_hint(Rect2(1265,112,606,62))
	var trick: String = str(foe.get("trick",""))
	if not trick.is_empty():
		slab(Rect2(727,191,1145,87),PLUM,-3)
		words(Rect2(756,192,1085,80),tactic(trick,1085),32,PAPER,false,0,2)
	words(Rect2(741,282,1105,64),foe.line,29,INK,false,0,2)
	row(Live.row(foe.shelf,foe.get("live",[]),foe.get("arms",rack.arms)),Rect2(738,350,1120,199 if held.is_empty() else 153))
	planks(745,562 if held.is_empty() else 514,foe.get("planks",[]),"对面",PLUM)
	planks(745,654 if held.is_empty() else 604,body.get("planks",[]),"我的",GREEN)
	for i: int in body.warn.size():
		slab(Rect2(29,511+51*i,26,24),PLUM,4)
		words(Rect2(70,498+51*i,625,49),body.warn[i],27,INK)
	if held.is_empty():
		button("fight",Rect2(31,659,649,86),"压",{"do":"fight"},true,"",54)
	paint_shelf()

func notice(foe: Dictionary, warnings: Array) -> void:
	var move: String = foe.get("trick",body.get("trick",top.get("tonight",{}).get("trick","")))
	var origin: String = foe.get("origin","")
	if move.is_empty() and origin.length() > 12:
		move = origin
		origin = ""
	if move.is_empty() and not warnings.is_empty():
		move = str(warnings.pop_front())
	words(Rect2(272,100,586,76),foe.name,49,INK,true)
	words(Rect2(870,106,332,65),origin,26,PLUM,false,2,2)
	if not move.is_empty():
		slab(Rect2(256,182,959,111),PLUM,-3)
		words(Rect2(278,182,917,108),tactic(move,917),32,PAPER,false,0,3)
	if guiding() and guide.get("point","") == "foe":
		money_hint(Rect2(1263,220,614,61))
	else:
		money_hint(Rect2(1263,104,614,58))
		if foe.line != "":
			slab(Rect2(1263,173,614,125),PAPER,-5)
			words(Rect2(1284,173,570,125),foe.line,28,INK,false,0,3)

func tactic(line: String, span: float) -> String:
	var pt: int = 40 if large else 32
	if width(_body,line,pt) <= span:
		return line
	var mid: int = ceili(line.length()*0.5)
	for j: int in maxi(1,mid/2):
		for i: int in [mid-j,mid+j]:
			if i < line.length() and "，。；、".contains(line[i]):
				return line.left(i+1)+"\n"+line.substr(i+1)
	return line

func planks(x: float, y: float, boards: Array, who: String, color: Color) -> void:
	beam(Rect2(x,y,1142,78),-4,color)
	slab(Rect2(x-45,y-4,203,81))
	words(Rect2(x-37,y,184,71),who,35,PAPER,true,1)
	for i: int in 3:
		var label: String = ["近段","中段","梢段"][i]
		var mats := PackedStringArray()
		for b: Dictionary in boards:
			if int(b.seg) == i+1:
				mats.append(str(b.get("name",b.id)))
		var rect := Rect2(x+174+323*i,y,310,71)
		slab(rect,color)
		var joiner: String = "\n" if mats.size() > 1 else " · "
		words(rect,label+(joiner+"、".join(mats) if not mats.is_empty() else ""),26,PAPER,true,1,2)
		if i > 0:
			draw_line(rect.position-Vector2(6,6),rect.position+Vector2(-11,59),INK,8)
