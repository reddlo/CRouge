extends "res://src/view/screens/workbench.gd"

func reset_page() -> void:
	super.reset_page()
	if int(top.day) == 8:
		world.still("night8_eve")

func paint() -> void:
	if int(top.day) == 8:
		eighth_night()
		return
	header()
	side_panel()
	var foe: Dictionary = body.foe
	var who: String = foe.get("who",foe.name)
	standing(who,149,293,180,mood(foe))
	var warnings: Array = body.warn.duplicate()
	notice(foe,warnings)
	var foe_cards: Array = Live.row(foe.shelf,foe.get("live",[]),foe.get("arms",rack.arms))
	align(foe_cards)
	rack.plank_names = {}
	for b: Dictionary in body.get("planks",[]):
		var seg: int = int(b.get("seg",0))
		if not rack.plank_names.has(seg):
			rack.plank_names[seg] = []
		rack.plank_names[seg].append(str(b.get("name",b.get("id",""))))
	facing_row(foe_cards,Rect2(0,298,0,306 if held.is_empty() else 254))
	aligned_planks(612 if held.is_empty() else 560,foe.get("planks",[]))
	# 16：右边说明栏——上面读条，中间提醒（直接写字），下面本页按钮；主按钮「开始战斗」。
	var handover: Array = body.get("deliver",[])
	if not guiding():
		default_note(foe,warnings)

	# 次按钮并排放在主按钮上面一排（右侧物品卡要高）：当面交付、委托；三个以上才多占一排。
	var row: Array = handover_row()
	if row.size() <= 2:
		for i: int in row.size():
			row_button(i,row.size(),row[i][0],row[i][1],row[i][2])
	else:
		for i: int in 2:
			row_button(i,2,row[i][0],row[i][1],row[i][2])
		second_button(1,row[2][0],row[2][1],row[2][2])
	water_need(not row.is_empty())
	primary_button("fight","开始战斗",{"do":"fight"})
	paint_shelf()
	rack.plank_names = {}
	frame_opposed(foe_cards)

## 17：开始战斗上方写骨架给的一句「今晚要比对方重 N 才能装水，水位上涨以后会变少」（N 是当晚真数）。
func water_need(has_row: bool) -> void:
	var need: String = str(body.get("need_text",""))   # 骨架 cf9f3707 起给
	if need == "":
		return
	var bottom: float = L.SECOND[0].position.y if has_row else L.PRIMARY.position.y
	words(Rect2(1300,bottom-100,600,92),need,26,INK,true,0,3)

## 当面交给今晚对手的几件、委托：[id, 字, 动作]。
func handover_row() -> Array:
	var handover: Array = body.get("deliver",[])
	var row: Array = []
	for i: int in mini(2,handover.size()):
		var d: Dictionary = handover[i]
		row.append(["deliver%d" % i,"交给%s：%s" % [with_role(str(d.get("to",""))),d.get("name","")],{"do":"deliver","uid":int(d.uid)}])
	if not quests.is_empty():
		row.append(["quests","委托  %d" % quests.size(),{}])
	return row

## 第八晚要先把钉子撬光，再比重量（审查四 5）：「先把钉子全撬开，再比对方重 N 才能装水」。
func eighth_need() -> String:
	var n: int = int(body.get("need_diff",0))
	if n > 0:
		return "先把钉子全撬开，再比对方重 %d 才能装水。" % n
	return str(body.get("need_text",""))

func eighth_night() -> void:
	header(false)
	var foe: Dictionary = body.foe
	draw_set_transform(margin+Vector2(5,104),0,Vector2(0.30,0.30))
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
	planks(745,562 if held.is_empty() else 514,foe.get("planks",[]),"对方",PLUM)
	planks(745,654 if held.is_empty() else 604,body.get("planks",[]),"我的",GREEN)
	# 左栏从上往下：画（缩小一点）、提醒两句、要比对方重多少、当面交和委托、开始战斗（审查四 5）
	# 钉子那句下面「先把钉子全撬开……」已经写了，这里不重复；一句一行，太长的不上
	var shown: Array = body.warn.filter(func(w: Variant) -> bool: return not str(w).contains("钉") and width(_body,str(w),30 if large else 24) <= 631)
	for i: int in mini(2,shown.size()):
		slab(Rect2(29,446+46*i,22,20),PLUM,4)
		words(Rect2(64,434+46*i,631,44),shown[i],24,INK,false,0,1)
	words(Rect2(31,526,649,66),eighth_need(),26,INK,true,0,2)
	if held.is_empty():
		var row: Array = handover_row()
		for i: int in row.size():
			var w: float = (649.0-10*(row.size()-1))/row.size()
			button(row[i][0],Rect2(31+i*(w+10),596,w,56),row[i][1],row[i][2],false,"",24)
		button("fight",Rect2(31,659,649,86),"开始战斗",{"do":"fight"},true,"",54)
	paint_shelf()

## 场景区左上：对手名字带身份（剧情线给 role），下面一句它说的话。招和提醒在右边说明栏。
## 场景区左上：对手名字带身份，名字下面写它的招（字大一号，玩家最该看的）；没有招才写它说的话。
func notice(foe: Dictionary, _warnings: Array) -> void:
	# 身份小一号写在名字前面（roles.json），不加括号
	var drawn: float = name_with_role(Rect2(272,96,990,70),str(foe.name),42,INK)
	var weight: String = weight_of(foe)
	if weight != "":   # 路边战斗的战前页写难度
		words(Rect2(272+drawn+30,104,300,56),"难度："+weight,30,PLUM if weight == "困难" else INK,true)
	var move: String = str(foe.get("trick",body.get("trick",top.get("tonight",{}).get("trick",""))))
	if move != "":
		words(Rect2(276,166,986,124),"它的招："+it_not_he(move),34,INK,true,0,2)
	elif str(foe.get("line","")) != "":
		words(Rect2(276,166,986,124),str(foe.line),28,PLUM,false,0,3)
	money_hint(L.MONEY)

## 右边说明栏没指东西时：一句怎么看说明，下面是提醒；指到物品时读条盖在上面。
func default_note(_foe: Dictionary, warnings: Array) -> void:
	var r: Rect2 = L.READ
	words(Rect2(r.position.x,r.position.y,r.size.x,50),"把鼠标放到物品上看说明",28,INK,true)
	for i: int in mini(3,warnings.size()):
		draw_rect(Rect2(r.position.x+2,r.position.y+76+66*i,10,30),PLUM)
		words(Rect2(r.position.x+22,r.position.y+60+66*i,r.size.x-22,62),it_not_he(str(warnings[i])),26,INK,false,0,2)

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
		var label: String = ["内侧","中间","外侧"][i]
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
	beam(Rect2(cell_x(1),area.position.y,cells*rack.pitch,26))
	# 格号写在杆子上（整数），不盖物品。
	for cell: int in range(1,cells+1):
		words(Rect2(cell_x(cell),area.position.y,rack.pitch,26),str(cell),22,PAPER,true,1)
	for i: int in cards.size():
		var c: Dictionary = cards[i]
		var rect := Rect2(cell_x(int(c.cell)),area.position.y+24,int(c.cells)*rack.pitch,area.size.y-24)
		var art: Rect2 = named_item(c,rect)
		item(c,art.grow(-6),false,area.position.y+17)
		target("foe%d" % i,rect,{},"",foe_card(c))   # 对手的卡：对方→你，我方→它（第五轮 2）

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

## 对面的板材条：三段的分界和下面架子的格子分界是同一组横坐标。
var plank_rects: Array[Rect2] = []

func aligned_planks(y: float, boards: Array) -> void:
	var split: Array[float] = rack.edges()
	plank_rects.clear()
	# 16：不能点的段标不画成牌子：细线分格、直接写字。
	words(Rect2(20,y,150,71),"对方木板",28,INK,true,0)
	draw_line(Vector2(split[0],y+70),Vector2(split[3],y+70),INK,3)
	for i: int in 3:
		var label: String = ["内侧","中间","外侧"][i]
		var mats := PackedStringArray()
		for b: Dictionary in boards:
			if int(b.seg) == i+1:
				mats.append(str(b.get("name",b.id)))
		var rect := Rect2(split[i]+3,y,split[i+1]-split[i]-6,71)
		plank_rects.append(rect)
		draw_line(Vector2(split[i],y+6),Vector2(split[i],y+70),INK,3)
		var joiner: String = "\n" if mats.size() > 1 else " · "
		words(rect,label+(joiner+"、".join(mats) if not mats.is_empty() else "：空"),26,PLUM,false,1,2)

## 住户一律称「它」（14 第 20 条）。骨架的提醒里还有「他」时界面先照改，骨架那边另报。
static func it_not_he(line: String) -> String:
	return line.replace("他","它")
