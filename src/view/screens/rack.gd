extends "res://src/view/screens/workbench.gd"

func reset_page() -> void:
	super.reset_page()

func paint() -> void:
	header()
	side_panel()
	var foe: Dictionary = body.foe
	var who: String = foe.get("who",foe.name)
	var last: bool = int(top.day) == 8
	# 第八晚跟前七晚同一个版式（统筹 12-27），只在上半边多两样：大一圈的立绘、醒目的钉子那句
	# 对手画框 → 立绘（按可见轮廓等比放进 243×228，底边中心 (142.5, 324)；上环可以高过画框）
	UI.put(self,"foe-frame")
	_tight(portrait(who,mood(foe),true),Rect2(142.5-121.5,324-228,243,228))
	var warnings: Array = body.warn.duplicate()
	if last:
		warnings = warnings.filter(func(w: Variant) -> bool: return not str(w).to_lower().contains("nail"))
		eighth_notice(foe)
	else:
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
	primary_button("fight","Fight",{"do":"fight"})
	paint_shelf()
	rack.plank_names = {}
	frame_opposed(foe_cards)

## 17：开始战斗上方写骨架给的一句「今晚要比对方重 N 才能装水。水位越涨，这个数越小」（N 是当晚真数）。
func water_need(has_row: bool) -> void:
	var need: String = str(body.get("need_text",""))   # 骨架 cf9f3707 起给
	if int(top.day) == 8:
		need = "Pop all the nails to fill buckets.\nYou have %ds to do it." % int(body.get("nail_secs",34))
	if need == "":
		return
	var bottom: float = L.SECOND[0].position.y if has_row else L.PRIMARY.position.y
	# 写在钉扣说明卡的底边里面
	words(Rect2(1316,bottom-112,568,88),need,26,INK,true,0,3)
	if str(guide.get("point","")) == "need":
		target("need",Rect2(1316,bottom-112,568,88))   # 提示要指这句话时才登记，平时它不是热区

## 右栏说明卡的底：本页按钮最上面那一排的上沿再往上留 15。
func note_bottom() -> float:
	return (L.SECOND[0].position.y if not handover_row().is_empty() else L.PRIMARY.position.y)-15

## 当面交给今晚对手的几件、委托：[id, 字, 动作]。
func handover_row() -> Array:
	var handover: Array = body.get("deliver",[])
	var row: Array = []
	for i: int in mini(2,handover.size()):
		var d: Dictionary = handover[i]
		var label: String = "Give %s: %s" % [with_role(str(d.get("to",""))),d.get("name","")]
		row.append(["deliver%d" % i,label,{"do":"deliver","uid":int(d.uid)}])
	if not quests.is_empty():
		row.append(["quests","Deliveries: %d" % quests.size(),{}])
	return row

## 第八晚的钉子（第八轮试玩：「先崩开再重出」读不懂）：「比它重 288 崩一根钉子，重 1150 全崩光」。
func eighth_need() -> String:
	var n: int = int(body.get("need_diff",0))
	var nails: int = int(body.get("nails",0))
	if n <= 0 or nails <= 0:
		return "Pop all the nails first."
	return "Be %d heavier to pop a nail, %d to pop them all." % [int(body.get("nail_step",ceili(n/4.0))),int(body.get("nail_all",ceili(n*nails/4.0)))]

## 第八晚的左上：名字带身份，下面一条橙底大字（eighth_need），再下面一行它的招。
func eighth_notice(foe: Dictionary) -> void:
	name_with_role(Rect2(300,91,960,61),str(foe.name),42,INK)
	var strip := Rect2(300,154,960,65)
	slab(strip,LIVE)
	words(strip.grow(-8),eighth_need(),36,INK,true,0)
	var move: String = str(foe.get("trick",body.get("trick","")))
	if move != "":
		words(Rect2(304,222,958,73),"Trick: "+it_not_he(move),26,INK,true,0,2)

## 场景区左上：对手名字带身份（剧情线给 role），下面一句它说的话。招和提醒在右边说明栏。
## 场景区左上：对手名字带身份，名字下面写它的招（字大一号，玩家最该看的）；没有招才写它说的话。
func notice(foe: Dictionary, _warnings: Array) -> void:
	# 身份小一号写在名字前面（roles.json），不加括号
	var drawn: float = name_with_role(Rect2(272,96,990,70),str(foe.name),42,INK)
	var weight: String = weight_of(foe)
	var rule_x := 272+drawn+24
	if weight != "":   # 路边战斗的战前页写难度
		var label := "Difficulty: "+weight
		var w := width(_cut,label,38 if large else 30)
		words(Rect2(rule_x+6,104,w,56),label,30,PLUM if weight == "Hard" else INK,true)
		rule_x += w+30
	if rule_x <= 1200:
		UI.draw(self,"info-rule",Rect2(rule_x,128,1240-rule_x,8))
	var move: String = str(foe.get("trick",body.get("trick",top.get("tonight",{}).get("trick",""))))
	if move != "":
		# 招牌条：紫底白字；招里有「封」的，右头一枚封住标记
		UI.put(self,"foe-banner")
		var sealed: bool = move.to_lower().contains("freez")
		if sealed:
			UI.at(self,"icon-lock",Vector2(1190,224))
		words(Rect2(310,172,(1150 if sealed else 1225)-310,106),"Trick: "+it_not_he(move),34,PAPER,true,0,2)
	elif str(foe.get("line","")) != "":
		words(Rect2(276,166,986,124),str(foe.line),28,PLUM,false,0,3)
	money_hint(L.MONEY)

## 右边说明栏没指东西时：一句怎么看说明，下面是提醒；指到物品时读条盖在上面。
func default_note(_foe: Dictionary, warnings: Array) -> void:
	UI.draw(self,"info-frame",Rect2(1297,91,606,note_bottom()-91))
	var r := Rect2(1323,L.READ.position.y+14,556,L.READ.size.y)
	words(Rect2(r.position.x,r.position.y,r.size.x,50),"Hover for details.",28,INK,true)
	for i: int in mini(3,warnings.size()):
		draw_rect(Rect2(r.position.x+2,r.position.y+76+66*i,10,30),PLUM)
		words(Rect2(r.position.x+22,r.position.y+60+66*i,r.size.x-22,62),it_not_he(str(warnings[i])),26,INK,false,0,2)

func tactic(line: String, span: float) -> String:
	var pt: int = 40 if large else 32
	return "\n".join(wrap_text(_body,line,pt,span))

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
	# 对手架底纸、横杆、每格一个格号底（统筹 12-28；格心跟我方那排同一组横坐标）；格号写在格号底上，不盖物品
	var rail_y: float = area.position.y+FOE_RAIL_DY
	UI.draw(self,"foe-mat",Rect2(cell_x(1)-2,rail_y+13,cells*rack.pitch+4,area.size.y-FOE_RAIL_DY-8))
	UI.draw(self,"rack-rail-foe",Rect2(cell_x(1)-2,rail_y,cells*rack.pitch+4,33))
	for cell: int in range(1,cells+1):
		var mid: float = cell_x(cell)+rack.pitch*0.5
		if not taken.has(cell):
			UI.at(self,"rack-hook",Vector2(mid,rail_y+21))
			UI.draw(self,"rack-empty-foe",Rect2(mid-minf(66,rack.pitch*0.5-6),rail_y+59,minf(132,rack.pitch-12),minf(158,area.size.y-FOE_RAIL_DY-70)))
		UI.at(self,"rack-stud-foe",Vector2(mid,rail_y+16.5))
		words(Rect2(mid-22,rail_y-3,44,40),str(cell),22,PAPER,true,1)
	var boxes: Array[Rect2] = []
	for c: Dictionary in cards:
		boxes.append(Rect2(cell_x(int(c.cell)),area.position.y+24,int(c.cells)*rack.pitch,area.size.y-24))
	var labels := item_labels(cards,boxes)
	for i: int in cards.size():
		var c: Dictionary = cards[i]
		var rect := boxes[i]
		var art := rect
		art.size.y = named_item(c,labels[i]).size.y
		# 图从横杆下面挂起（热区照旧是整格）：不盖格号
		item(c,art.grow_individual(0,-(FOE_RAIL_DY+30),0,0).grow(-6),false,area.position.y+FOE_RAIL_DY+30)
		target("foe%d" % i,rect,{},"",foe_card(c))   # 对手的卡：对方→你，我方→它（第五轮 2）

## 开口正对的那一格（和战斗里「正对面」同一条规矩）：两格件先看靠里那格，空了再看另一格；三格件看中间。
const FOE_RAIL_DY := 27.0   # 对方横杆（含透明边）上沿离这一排上沿多少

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
	words(Rect2(20,y,150,71),"Their planks",28,INK,true,0,2)
	# 对方木板条（只拉横段）和两道分段
	UI.draw(self,"foe-plank",Rect2(split[0]-2,y+3,split[3]-split[0]+4,71))
	for k: int in [1,2]:
		UI.at(self,"foe-seam",Vector2(split[k],y+38.5))
	for i: int in 3:
		var label: String = ["Inner","Middle","Outer"][i]
		var mats := PackedStringArray()
		for b: Dictionary in boards:
			if int(b.seg) == i+1:
				mats.append(str(b.get("name",b.id)))
		var rect := Rect2(split[i]+3,y,split[i+1]-split[i]-6,71)
		plank_rects.append(rect)
		var face := rect.grow_individual(-6,-4,-6,-18)   # 字在板面上，不压下沿厚边
		var px: int = 30 if large else 26
		var one: String = label+(" · "+", ".join(mats) if not mats.is_empty() else ": empty")
		# 第七轮试玩（0424）：一行放不下（外侧那格窄、大字号）就折成两行；字底下垫一块板面色，板上的装饰横线不压字
		var text: String = one if mats.size() <= 1 and width(_body,one,px) <= face.size.x-16 else label+"\n"+(", ".join(mats) if not mats.is_empty() else "Empty")
		if text.contains("\n"):
			face = rect.grow_individual(-6,0,-6,-2)   # 两行用满整块板高（压到一点下沿厚边，不出板）
		var w: float = 0.0
		for line: String in text.split("\n"):
			w = maxf(w,width(_body,line,px))
		var back := Rect2(face.get_center().x-minf(face.size.x,w+20)*0.5,face.position.y,minf(face.size.x,w+20),face.size.y)
		draw_rect(back,PAPER)
		words(face,text,26,PLUM,false,1,2)

## 住户一律称「它」（14 第 20 条）。骨架的提醒里还有「他」时界面先照改，骨架那边另报。
static func it_not_he(line: String) -> String:
	return line
