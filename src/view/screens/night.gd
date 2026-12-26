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

func paint() -> void:
	paper(PAPER)
	water(889)
	slab(Rect2(-margin.x-1,-28,margin.x+703,894),PLUM,-79)
	words(Rect2(60,47,561,135),"第 %d 晚" % top.day,95,PAPER,true)
	words(Rect2(75,198,525,67),"手里还攥着",34,PAPER)
	words(Rect2(58,248,540,227),"%d 块" % top.money,127,PAPER,true)
	var gains: Array = body.gains
	var events: Array = body.events if not body.events.is_empty() else ["没添什么。"]
	var a: int = max_rows(gains,1005)
	var b: int = max_rows(events,1005)
	if a+b <= 13:
		standing("提手",339,842,482,"carry")
		heading("收来的",46)
		var step: float = minf(63,513.0/maxi(a+b,1))
		var split: float = clampf(157+step*a+19,328,665-step*b)
		list_lines(gains,Rect2(788,154,1070,split-158),INK)
		heading("留下的",split)
		list_lines(events,Rect2(788,split+108,1070,683-split),INK)
	else:
		words(Rect2(74,451,532,69),"收来的",38,PAPER,true)
		list_lines(gains,Rect2(63,525,577,275),PAPER)
		heading("留下的",46)
		list_lines(events,Rect2(788,154,1070,637),INK)
	beam(Rect2(-margin.x,858,margin.x+735,71),-52)
	shape([224,1080,376,899,435,896,560,1080],INK)
	words(Rect2(787,804,1071,75),body.tomorrow,29,INK,false,0,2)
	quest_tab(Rect2(97,943,225,85))
	if not candidates.is_empty():
		button("bond",Rect2(733,930,508,102),"让这两件结成搭档",{},false,"",33)
	button("next",Rect2(1277,921,545,118),"下一天",{"do":"next"},true,"",46)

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

func heading(title: String, y: float) -> void:
	words(Rect2(788,y,1049,76),title,46,INK,true)
	beam(Rect2(786,y+85,1050,17),-4)

func max_rows(lines: Array, w: float) -> int:
	var rows: int = 0
	for text: String in lines:
		rows += wrap_text(_body,text,30 if large else 24,w).size()
	return rows

func list_lines(lines: Array, area: Rect2, ink: Color) -> void:
	var x: float = area.position.x
	var y: float = area.position.y
	var w: float = area.size.x-65
	var step: float = minf(63,area.size.y/maxi(max_rows(lines,w),1))
	for text: String in lines:
		var rows: int = wrap_text(_body,text,30 if large else 24,w).size()
		shape([0,17,24,0,41,4,12,23],GREEN if ink == INK else PAPER,Vector2(x,y+(step-23)/2))
		words(Rect2(x+65,y,w,step*rows),text,30,ink,false,0,rows)
		y += step*rows
