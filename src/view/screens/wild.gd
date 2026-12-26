extends "res://src/view/screens/workbench.gd"
var chosen: int

func reset_page() -> void:
	super.reset_page()
	chosen = 0

func hover(z: Dictionary) -> void:
	if z.get("id","").begins_with("wild"):
		chosen = int(z.id.trim_prefix("wild"))

func paint() -> void:
	world.paint(self,margin,1.0)
	world.horizon(self,Vector2(1033,118),356)
	slab(Rect2(24,105,937,97),PAPER,-7)
	header()
	water(620)
	words(Rect2(47,111,851,90),"小板  ·  赢了就拿走",48,INK,true)
	button("leave",Rect2(1555,119,305,80),"不压了",{"do":"leave"})
	if body.options.size() == 1:
		single(body.options[0])
	else:
		for i: int in body.options.size():
			contest(i,body.options[i])
	paint_shelf()

func single(op: Dictionary) -> void:
	slab(Rect2(35,218,1061,510),PAPER,-8)
	if op.has("who"):
		standing(op.who,967,327,136,mood(op))
	words(Rect2(57,237,841,85),op.name,49,PLUM,true)
	words(Rect2(57,335,1059,91),op.line,29,INK,false,0,2)
	row(op.shelf,Rect2(68,454,1020,252))
	slab(Rect2(1132,231,737,482),PAPER,-11)
	words(Rect2(1180,245,624,78),"这一场  ·  %d 块" % op.money,38,INK,true,1)
	loot(op.loot,Rect2(1170,336,647,214),"loot")
	button("fight",Rect2(1173,571,661,105),"压一场",{"do":"fight"},true,"",51)
	option("fight")

func contest(i: int, op: Dictionary) -> void:
	var x: float = 45+i*624
	var id: String = "wild%d" % i
	var live: bool = chosen == i and primary(id)
	var fg: Color = INK if live else PAPER
	var rect := Rect2(x,216,567,507)
	slab(rect,PAPER,-3)
	words(Rect2(x+15,219,535,60),op.name,38,PLUM,true,1)
	words(Rect2(x+16,284,533,49),op.line,27,INK,false,1)
	row(op.shelf,Rect2(x+22,344,523,139),"villain%d_" % i)
	loot(op.loot,Rect2(x+23,497,512,105),"loot%d_" % i)
	slab(Rect2(x+10,616,547,95),LIVE if live else INK,-7)
	words(Rect2(x+15,611,535,98),"%d   压一场  ·  %d 块" % [i+1,op.money],34,fg,true,1)
	option(id)
	target(id,Rect2(x+10,616,547,95),{"do":"pick","i":int(op.i)})

func loot(cards: Array, rect: Rect2, prefix: String) -> void:
	var pitch: float = rect.size.x/maxi(1,cards.size())
	for i: int in cards.size():
		var c: Dictionary = cards[i]
		var r := Rect2(rect.position+Vector2(i*pitch,0),Vector2(pitch,rect.size.y))
		var art: Rect2 = r
		if rect.size.y < 140:
			art.size.x = 178
			words(Rect2(r.position+Vector2(185,2),Vector2(pitch-188,r.size.y)),c.name,32,INK,true)
		else:
			art.size.y -= 53
			words(Rect2(r.position.x,r.end.y-51,pitch,47),c.name,31,INK,true,1)
		slab(art,GREEN,2)
		item(c,art.grow(-6))
		target(prefix+str(i),r,{},"",c)
