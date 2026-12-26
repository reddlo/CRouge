extends "res://src/view/screens/screen.gd"

var bond_index: int
var candidates: Array

func reset_page() -> void:
	bond_index = 0
	candidates = body.get("acquaint",[]) if can("acquaint") else []

func activate(z: Dictionary) -> void:
	match z.id:
		"bond":
			open_panel("bond")
		"pair_prev","pair_next":
			bond_index = posmod(bond_index+(-1 if z.id == "pair_prev" else 1),candidates.size())
		_:
			super.activate(z)

## 16：信息栏、系统区照旧；左边写今晚收来什么、留下什么；右边说明栏写现在有多少金币、明天会怎样，下面是按钮。
func paint() -> void:
	paper(PAPER)
	header()
	side_panel()
	words(Rect2(24,96,1240,80),"第 %d 晚" % int(top.day),56,INK,true)
	var gains: Array = body.gains
	var events: Array = body.events if not body.events.is_empty() else ["没添什么。"]
	# 收来的、留下的各占左边一半，行多时字跟着收
	heading("收来的",180,Rect2(30,0,600,0))
	list_lines(gains,Rect2(30,250,600,520),INK)
	heading("留下的",180,Rect2(650,0,600,0))
	list_lines(events,Rect2(650,250,600,520),INK)
	var r: Rect2 = L.READ
	words(Rect2(r.position.x,r.position.y,r.size.x,50),"现在有",28,PLUM,false)
	words(Rect2(r.position.x,r.position.y+48,r.size.x,96),"%d 金币" % int(top.money),64,INK,true)
	words(Rect2(r.position.x,r.position.y+160,r.size.x,120),str(body.tomorrow),28,INK,false,0,3)
	if not candidates.is_empty():
		second_button(0,"bond","让这两件结成搭档",{})
	if not quests.is_empty():
		second_button(1,"quests","委托  %d" % quests.size(),{})
	primary_button("next","下一天",{"do":"next"})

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
	button("back",Rect2(281,848,612,105),"先放着")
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
