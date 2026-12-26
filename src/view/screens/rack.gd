extends "res://src/view/screens/workbench.gd"

func paint() -> void:
	world.paint(self,margin,1.0)
	slab(Rect2(32,102,1203,628),PAPER,-7)
	slab(Rect2(1259,307,618,426),PAPER,-5)
	header()
	var foe: Dictionary = body.foe
	var who: String = foe.get("who",foe.name)
	standing(who,155,315,202,mood(foe))
	world.horizon(self,Vector2(895,122),294)
	notice(foe)
	row(Live.row(foe.shelf,foe.get("live",[]),foe.get("arms",[1,2,3])),Rect2(99,318,1131,213))
	planks(92,536,foe.get("planks",[]),"对面",PLUM)
	planks(92,645,body.get("planks",[]),"我的",GREEN)
	for i: int in body.warn.size():
		slab(Rect2(1287,347+81*i,27,34),PLUM,7)
		words(Rect2(1339,328+81*i,535,77),body.warn[i],30,INK,false,0,2)
	button("fight",Rect2(1280,597,583,132),"压",{"do":"fight"},true,"",72)
	paint_shelf()

func notice(foe: Dictionary) -> void:
	var move: String = foe.get("trick",body.get("trick",top.get("tonight",{}).get("trick","")))
	if move.is_empty():
		words(Rect2(282,115,585,90),foe.name,56,INK,true)
		words(Rect2(282,200,909,110),foe.origin,29,PLUM,false,0,3)
	else:
		words(Rect2(277,102,313,82),foe.name,48,INK,true)
		words(Rect2(596,110,285,65),foe.origin,26,PLUM,false,0,2)
		slab(Rect2(259,187,955,125),PLUM,-3)
		words(Rect2(280,188,916,119),move,33,PAPER,false,0,3)
	if guiding() and guide.get("point","") == "foe":
		money_hint(Rect2(1263,220,614,61))
	else:
		money_hint(Rect2(1263,104,614,58))
		if foe.line != "":
			slab(Rect2(1263,173,614,125),PAPER,-5)
			words(Rect2(1284,173,570,125),foe.line,28,INK,false,0,3)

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
