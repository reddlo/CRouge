extends "res://src/view/screens/day_screen.gd"

var bond_index: int
var candidates: Array

func reset_page() -> void:
	var kept: int = bond_index
	super.reset_page()
	if not refreshed:
		coin_clock = 0.0 if motion > 0 else COIN_DONE
		set_process(true)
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
	var lowest: float = 250.0
	for i: int in columns.size():
		var col := Rect2(30+i*w,0,w-20,0)
		heading(columns[i][0],180,col)
		lowest = maxf(lowest,list_lines(columns[i][1],Rect2(col.position.x,250,col.size.x,500),INK))
	if foe != "":
		income(lowest)
	# 右栏钉扣说明卡：现在有多少金币（右上一摞水滴币）、分隔线、明天会怎样
	UI.draw(self,"info-frame",Rect2(1297,91,606,card_bottom()-91))
	var r := Rect2(1330,L.READ.position.y+8,540,L.READ.size.y)
	UI.put(self,"coin-stack")
	words(Rect2(r.position.x,r.position.y,r.size.x,50),"现在有",28,PLUM,false)
	words(Rect2(r.position.x,r.position.y+48,r.size.x-200,96),"%d 金币" % int(top.money),64,INK,true)
	UI.draw(self,"info-rule",Rect2(1330,r.position.y+146,540,8))
	# 明天的预告一行一件（骨架 tomorrow_lines）；旧样例只有 tomorrow 一句时照旧拆
	var lines: Array = body.get("tomorrow_lines",[]) if body.get("tomorrow_lines") is Array else [tomorrow_text(str(body.get("tomorrow","")))]
	var y: float = r.position.y+160
	for line: Variant in lines:
		var text: String = str(line)
		if text.strip_edges() == "":
			continue
		var rows: int = maxi(1,wrap_text(_body,text,30 if large else 24,r.size.x).size())
		var h: float = rows*(30 if large else 24)*1.25+6
		if y+h > card_bottom()-16:
			break
		words(Rect2(r.position.x,y,r.size.x,h),text,24,INK,false,0,rows)
		y += h
	tomorrow_pictures(lines,y+12)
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
	# 对手站在托板上，上面结算对话框（零件自带朝下的尖）
	UI.put(self,"night-stage")
	standing(who,1010,710,380,state)
	var say: Dictionary = body.get("foe_say",{}) if body.get("foe_say") is Dictionary else {}
	var text: String = str(say.get("text",""))
	var bubble := Rect2(760,190,500,120)
	UI.put(self,"night-dialog")
	if text != "":
		words(bubble.grow(-16),text,28,INK,false,0,2)
	words(Rect2(760,740,500,36),with_role(who),26,PLUM,true,1)   # 名字贴在托板下面，不进我的区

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
	UI.draw(self,"info-rule",Rect2(col.position.x,y+58,col.size.x,8))

## 右栏说明卡的底：有次按钮就停在次按钮上面，没有就停在主按钮上面一截。
func card_bottom() -> float:
	if not quests.is_empty():
		return L.SECOND[1].position.y-15
	if not candidates.is_empty():
		return L.SECOND[0].position.y-15
	return L.PRIMARY.position.y-50

## 明天会怎样的小图：多一格、能合成升级（零件自带示例物品），排在预告那几行下面，放不下就不画。
func tomorrow_pictures(lines: Array, top_y: float) -> void:
	var joined: String = "".join(lines.map(func(l: Variant) -> String: return str(l)))
	var pics: Array[String] = []
	if joined.contains("多 1 格") or joined.contains("多一格"):
		pics.append("night-slot")
	if joined.contains("合成升级"):
		pics.append("night-merge")
	var x: float = 1336
	for pic: String in pics:
		var sz: Vector2 = UI.size(pic)
		if top_y+sz.y > card_bottom()-12:
			return
		UI.draw(self,pic,Rect2(Vector2(x,top_y),sz))
		x += sz.x+52

## 今晚收入的插图：托板、钱袋、动线，水滴币一枚枚落进袋口；关掉动效（或落完）直接是整组静帧。
## 币的枚数跟今晚进账走（一金币一枚，最多八枚）。放在收入那几行下面，挤不下就按比例缩。
const COIN_GAP := 0.22       # 两枚币之间隔几秒
const COIN_FALL := 0.5       # 一枚落多久
const COIN_DONE := 99.0
const PURSE_MOUTH := Vector2(359,516)
var coin_clock: float = COIN_DONE

func _process(delta: float) -> void:
	super._process(delta)
	if coin_clock < coins()*COIN_GAP+COIN_FALL:
		coin_clock += delta
		queue_redraw()
		set_process(true)

func coins() -> int:
	var total: int = 0
	var re := RegEx.create_from_string("(\\d+) ?(块|金币)")
	for g: Variant in body.get("gains",[]):
		for m: RegExMatch in re.search_all(str(g)):
			total += int(m.get_string(1))
	return clampi(total,1,8)

func income(lowest: float) -> void:
	var group: Rect2 = UI.rect("coin-income")
	var top_y: float = maxf(group.position.y,lowest+12)
	var room: float = 776.0-top_y
	if room < 160:
		return
	var k: float = minf(1.0,room/group.size.y)
	# 整组按左下角缩：托板贴底
	var base := Transform2D(0.0,Vector2(k,k),0.0,margin+Vector2(group.position.x,top_y+group.size.y*k)-Vector2(group.position.x,group.end.y)*k)
	draw_set_transform_matrix(base)
	var n: int = coins()
	if coin_clock >= n*COIN_GAP+COIN_FALL:
		UI.put(self,"coin-income")
	else:
		UI.put(self,"coin-plank")
		UI.put(self,"coin-streaks")
		UI.put(self,"coin-purse")
		for i: int in n:
			var u: float = clampf((coin_clock-i*COIN_GAP)/COIN_FALL,0.0,1.0)
			if u <= 0.0 or u >= 1.0:
				continue
			var from := PURSE_MOUTH+Vector2((i%4-1.5)*70,-190-(i/4)*40)
			var at: Vector2 = from.lerp(PURSE_MOUTH,u*u)
			UI.turned(self,"coin",at,(1.0-u)*0.6*(1 if i%2 else -1),base)
	draw_set_transform(margin)

func max_rows(lines: Array, w: float) -> int:
	var rows: int = 0
	for text: String in lines:
		rows += wrap_text(_body,text,30 if large else 24,w).size()
	return rows

## 收入每行前一个小图标：胜利一个勾、每晚的进账一只钟，别的照旧一片小叶子。返回写到哪儿了（下沿）。
func list_lines(lines: Array, area: Rect2, ink: Color) -> float:
	var x: float = area.position.x
	var y: float = area.position.y
	var w: float = area.size.x-50
	var px: int = 30 if large else 24
	var step: float = minf(52,area.size.y/maxi(max_rows(lines,w),1))
	for text: String in lines:
		var rows: int = wrap_text(_body,text,px,w).size()
		var icon: String = "icon-win" if text.begins_with("胜利") else ("icon-clock" if text.begins_with("每晚") else "")
		if icon != "" and ink == INK:
			UI.at(self,icon,Vector2(x+20,y+step*0.5))
		else:
			shape([0,17,24,0,41,4,12,23],GREEN if ink == INK else PAPER,Vector2(x,y+(step-23)/2))
		words(Rect2(x+50,y,w,step*rows),text,24,ink,false,0,rows)
		y += step*rows
	return y
