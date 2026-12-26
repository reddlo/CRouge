extends "res://src/view/screens/screen.gd"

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
	button("next",Rect2(1277,921,545,118),"去明天",{"do":"next"},true,"",46)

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
