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
	var foe_cards: Array = Live.row(foe.shelf,foe.get("live",[]),foe.get("arms",rack.arms))
	align(foe_cards)
	facing_row(foe_cards,Rect2(0,298,0,231 if held.is_empty() else 202))
	planks(92,536 if held.is_empty() else 511,foe.get("planks",[]),"对面",PLUM)
	planks(92,645 if held.is_empty() else 601,body.get("planks",[]),"我的",GREEN)
	for i: int in warnings.size():
		slab(Rect2(1287,347+81*i,27,34),PLUM,7)
		words(Rect2(1339,328+81*i,535,77),warnings[i],30,INK,false,0,2)
	button("fight",Rect2(1280,597,583,132 if held.is_empty() else 79),"压",{"do":"fight"},true,"",72)
	paint_shelf()
	frame_opposed(foe_cards)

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

## 14 第 3 条：对面的架子和我的架子用同一套格子，格号对格号。
var opposed: Array[String] = []
var foe_cells: int = 0

func align(foe_cards: Array) -> void:
	var cells: int = rack.count
	for c: Dictionary in foe_cards:
		cells = maxi(cells,int(c.cell)+int(c.cells)-1)
	# 说明栏从 x=1256 起；对面一行不能伸进去，比平时的架子窄一点。
	rack.pitch = (1070.0 if cells > 6 else 900.0)/maxi(5,cells)
	foe_cells = cells

func cell_x(cell: int) -> float:
	return Shelf.FIRST+(cell-1)*rack.pitch

func facing_row(cards: Array, area: Rect2) -> void:
	var cells: int = foe_cells
	var taken := {}
	for c: Dictionary in cards:
		for k: int in range(int(c.cell),int(c.cell)+int(c.cells)):
			taken[k] = true
	beam(Rect2(cell_x(1),area.position.y,cells*rack.pitch,22))
	for cell: int in range(1,cells+1):
		if not taken.has(cell):
			words(Rect2(cell_x(cell),area.position.y+24,rack.pitch,area.size.y-24),str(cell),33,PLUM,true,1)
	for i: int in cards.size():
		var c: Dictionary = cards[i]
		var rect := Rect2(cell_x(int(c.cell)),area.position.y+24,int(c.cells)*rack.pitch,area.size.y-24)
		var art: Rect2 = named_item(c,rect)
		item(c,art.grow(-6),false,area.position.y+17)
		words(Rect2(rect.position.x+4,rect.position.y,40,30),str(int(c.cell)),22,PLUM,true,0)
		target("foe%d" % i,rect,{},"",c)

## 开口正对的那一格（和战斗里「正对面」同一条规矩）：两格件先看靠里那格，空了再看另一格；三格件看中间。
static func across(card: Dictionary, others: Array) -> int:
	var count := int(card.cells)
	var first := int(card.cell)+(0 if count == 2 else count >> 1)
	for cell: int in range(first,first+(2 if count == 2 else 1)):
		for i: int in others.size():
			var o: Dictionary = others[i]
			if cell >= int(o.cell) and cell < int(o.cell)+int(o.cells):
				return i
	return -1

func frame_opposed(foe_cards: Array) -> void:
	opposed.clear()
	var mine: Array = rack.shelf.get("items",[])
	var z: Dictionary = zone(focus_id)
	var card: Dictionary = z.get("card",{})
	if card.is_empty() or not (focus_id.begins_with("foe") or focus_id.begins_with("own")):
		return
	if focus_id.begins_with("own") and int(card.get("cell",0)) > 0:
		var j := across(card,foe_cards)
		if j >= 0:
			opposed.append("foe%d" % j)
	elif focus_id.begins_with("foe"):
		var j := across(card,mine)
		if j >= 0:
			opposed.append("own%d" % int(mine[j].uid))
	for id: String in opposed+[focus_id]:
		var r: Rect2 = zone(id).get("rect",Rect2())
		if r.has_area():
			draw_rect(r.grow(2),PAPER,false,10)
			draw_rect(r.grow(2),GREEN if id.begins_with("own") else PLUM,false,6)
