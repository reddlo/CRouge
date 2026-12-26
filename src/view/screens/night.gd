extends "res://src/view/screens/screen.gd"

func paint() -> void:
	paper(PAPER)
	water(889)
	slab(Rect2(-margin.x-1,-28,margin.x+703,894),PLUM,-79)
	words(Rect2(60,47,561,135),"第 %d 晚" % top.day,95,PAPER,true)
	words(Rect2(75,198,525,67),"手里还攥着",34,PAPER)
	words(Rect2(58,248,540,227),"%d 块" % top.money,127,PAPER,true)
	person("提手",Rect2(121,481,424,424),"carry")
	beam(Rect2(-margin.x,858,margin.x+735,71),-52)
	shape([224,1080,376,899,435,896,560,1080],INK)
	words(Rect2(788,46,1049,76),"收来的",46,INK,true)
	beam(Rect2(786,131,1050,17),-4)
	list_lines(body.gains,168,53)
	words(Rect2(788,454,1049,76),"留下的",46,INK,true)
	beam(Rect2(786,539,1050,17),-4)
	list_lines(body.events if not body.events.is_empty() else ["没添什么。"],570,60)
	words(Rect2(810,805,1050,78),body.tomorrow,29,INK,true,0,2)
	button("next",Rect2(1277,921,545,118),"去明天",{"do":"next"},true,"",46)

func list_lines(lines: Array, start: float, step: float) -> void:
	for i: int in lines.size():
		var y: float = start + i*step
		shape([0,17,24,0,41,4,12,23],GREEN,Vector2(789,y+16))
		words(Rect2(853,y,1005,step),str(lines[i]),30)
