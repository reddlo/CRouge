extends "res://src/view/screens/day_screen.gd"

var bond_index: int
var candidates: Array

func reset_page() -> void:
	var kept: int = bond_index
	super.reset_page()
	candidates = body.get("acquaint",[]) if can("acquaint") else []
	bond_index = kept if refreshed and kept < candidates.size() else 0   # 同一页刷新不翻回第一对（第五轮 1）

func activate(z: Dictionary) -> void:
	match z.id:
		"bond":
			open_panel("bond")
		"pair_prev","pair_next":
			bond_index = posmod(bond_index+(-1 if z.id == "pair_prev" else 1),candidates.size())
		_:
			super.activate(z)

## 16：信息栏、系统区照旧；左边写今晚收入、得到的东西（空的那栏整栏不画）；右边写现在有多少金币、明天会怎样，
## 下面是按钮；底下和别的画面一样是我的架子和背包。
func paint() -> void:
	paper(PAPER)
	header()
	side_panel()
	mine_edge()
	words(Rect2(24,96,1240,80),title_text(),56,INK,true)
	var columns: Array = []
	if not body.gains.is_empty():
		columns.append(["今晚收入",body.gains.map(plain)])
	if not body.events.is_empty():
		columns.append(["得到的东西",body.events.map(plain)])
	var foe: String = str(body.get("foe",""))
	var width: float = 700.0 if foe != "" else 1220.0
	if foe != "":
		foe_corner(foe)
	var w: float = width/maxi(1,columns.size())
	for i: int in columns.size():
		var col := Rect2(30+i*w,0,w-20,0)
		heading(columns[i][0],180,col)
		list_lines(columns[i][1],Rect2(col.position.x,250,col.size.x,500),INK)
	var r: Rect2 = L.READ
	words(Rect2(r.position.x,r.position.y,r.size.x,50),"现在有",28,PLUM,false)
	words(Rect2(r.position.x,r.position.y+48,r.size.x,96),"%d 金币" % int(top.money),64,INK,true)
	# 明天的预告一行一件（骨架 tomorrow_lines）；旧样例只有 tomorrow 一句时照旧拆
	var lines: Array = body.get("tomorrow_lines",[]) if body.get("tomorrow_lines") is Array else [tomorrow_text(str(body.get("tomorrow","")))]
	var y: float = r.position.y+150
	for line: Variant in lines:
		var text: String = str(line)
		if text.strip_edges() == "":
			continue
		var rows: int = maxi(1,wrap_text(_body,text,30 if large else 24,r.size.x).size())
		var h: float = rows*(30 if large else 24)*1.25+6
		if y+h > L.SECOND[1].position.y-6:
			break
		words(Rect2(r.position.x,y,r.size.x,h),text,24,INK,false,0,rows)
		y += h
	if not candidates.is_empty():
		second_button(0,"bond","让这两件结成搭档",{})
	if not quests.is_empty():
		second_button(1,"quests","委托  %d" % quests.size(),{})
	primary_button("next","下一天",{"do":"next"})
	paint_shelf()

## 「第 1 晚：胜利」。胜负读骨架的 body.won（win / lose / draw）；旧样例没有时看收入里有没有「胜利：」。
func title_text() -> String:
	var won: String = str(body.get("won",""))
	if won == "":
		won = "win" if body.gains.any(func(g: Variant) -> bool: return str(g).begins_with("胜利")) else "lose"
	return "第 %d 晚：%s" % [int(top.day),{"win":"胜利","lose":"失败","draw":"平局"}.get(won,"失败")]

## 骨架的旧说法在界面这头改成主人定的：「N 块」→「N 金币」。
static func plain(line: Variant) -> String:
	var re := RegEx.create_from_string("(\\d+) ?块")
	return re.sub(str(line),"$1 金币",true)

## 「合成升级开了」→「从明天起可以合成升级」。其余「某某开了」同样改成「从明天起可以……」。
const OPENED := {"合成升级":"合成升级","放进去":"把物品放进去","委托":"接委托","木板":"铺木板","加成配件":"装加成配件","换配件":"换配件","升档":"合成升级","板材":"铺木板"}
static func tomorrow_text(text: String) -> String:
	var parts: PackedStringArray = text.trim_suffix("。").split("，")
	for i: int in parts.size():
		if parts[i].ends_with("开了"):
			var what: String = parts[i].trim_suffix("开了")
			parts[i] = "从明天起可以"+str(OPENED.get(what,what))
	return "，".join(parts)+"。"

## 右边：今晚对手的大立绘（你赢了它受挫，你输了它起劲），上面一个话框放它那一句（body.foe_say，和胜负页同一句）。
func foe_corner(who: String) -> void:
	var won: String = str(body.get("won",""))
	var state: String = "upset" if won == "win" else ("eager" if won == "lose" else "idle")
	standing(who,1010,760,430,state)
	var say: Dictionary = body.get("foe_say",{}) if body.get("foe_say") is Dictionary else {}
	var text: String = str(say.get("text",""))
	var bubble := Rect2(760,190,500,120)
	draw_rect(bubble,PAPER)
	draw_rect(bubble,INK,false,3)
	shape([0,0,30,0,10,34],PAPER,Vector2(960,bubble.end.y-2))
	draw_line(Vector2(960,bubble.end.y),Vector2(970,bubble.end.y+34),INK,3)
	draw_line(Vector2(990,bubble.end.y),Vector2(970,bubble.end.y+34),INK,3)
	if text != "":
		words(bubble.grow(-16),text,28,INK,false,0,2)
	words(Rect2(760,768,500,40),with_role(who),26,PLUM,true,1)

func paint_overlay() -> void:
	if overlay != "bond":
		super.paint_overlay()
		return
	var pair: Dictionary = candidates[bond_index]
	slab(Rect2(97,69,1730,937),PAPER,-5)
	words(Rect2(264,82,1394,117),"让这两件结成搭档",58,INK,true,1)
	beam(Rect2(206,207,1511,43),-6)
	for i: int in 2:
		var uid: int = int(pair.a if i == 0 else pair.b)
		var x: float = 328+i*828
		for card: Dictionary in view.shelf.items+view.bag.items:
			if int(card.uid) == uid:
				item(card,Rect2(x,259,433,272),false,229)
				break
		words(Rect2(x-40,535,513,86),pair.names[i],42,INK,true,1,2)
	var dent: Dictionary = pair.dent
	mark("dents",dent.id,Rect2(856,293,206,206))
	slab(Rect2(840,532,240,89),PLUM,-4)
	words(Rect2(849,531,222,89),dent.name,39,PAPER,true,1)
	words(Rect2(235,639,1450,118),dent.get("text",""),32,INK,false,1,3)
	if candidates.size() > 1:
		button("pair_prev",Rect2(155,368,113,108),"‹")
		button("pair_next",Rect2(1652,368,113,108),"›")
		words(Rect2(762,764,396,65),"%d / %d" % [bond_index+1,candidates.size()],28,PLUM,false,1)
	button("back",Rect2(281,848,612,105),"暂不结搭档")
	button("acquaint",Rect2(1027,847,612,105),"结成搭档",{"do":"acquaint","i":int(pair.i)},true)

func heading(title: String, y: float, col: Rect2 = Rect2(40,0,1210,0)) -> void:
	words(Rect2(col.position.x,y,col.size.x,60),title,38,INK,true)
	draw_line(Vector2(col.position.x,y+62),Vector2(col.end.x,y+62),INK,3)

func max_rows(lines: Array, w: float) -> int:
	var rows: int = 0
	for text: String in lines:
		rows += wrap_text(_body,text,30 if large else 24,w).size()
	return rows

func list_lines(lines: Array, area: Rect2, ink: Color) -> void:
	var x: float = area.position.x
	var y: float = area.position.y
	var w: float = area.size.x-50
	var px: int = 30 if large else 24
	var step: float = minf(52,area.size.y/maxi(max_rows(lines,w),1))
	for text: String in lines:
		var rows: int = wrap_text(_body,text,px,w).size()
		shape([0,17,24,0,41,4,12,23],GREEN if ink == INK else PAPER,Vector2(x,y+(step-23)/2))
		words(Rect2(x+50,y,w,step*rows),text,24,ink,false,0,rows)
		y += step*rows
