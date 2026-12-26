extends "res://src/view/screens/day_screen.gd"

var offset: int
var chosen: int

func reset_page() -> void:
	super.reset_page()
	offset = 0
	select_first()

func select_first() -> void:
	chosen = -1
	for i: int in range(offset,mini(offset+4,body.options.size())):
		if body.options[i].get("ok",true):
			chosen = i
			break

func hover(z: Dictionary) -> void:
	if z.get("id","").begins_with("pick") and z.why == "":
		chosen = int(z.id.trim_prefix("pick"))

func activate(z: Dictionary) -> void:
	if z.id in ["prev","more"]:
		offset += 4 if z.id == "more" else -4
		select_first()
	else:
		super.activate(z)

func paint() -> void:
	header()
	words(Rect2(62,114,1484,108),body.ask,53,INK,true,0,2)
	if body.skip:
		button("skip",Rect2(1592,129,271,86),"算了",{"do":"leave"},chosen == -1)
	beam(Rect2(-margin.x,245,size.x,32),-12)
	var count: int = mini(body.options.size()-offset,4)
	for i: int in count:
		var x: float = 960.0 + (i-(count-1)*0.5)*422
		draw_pick(i+offset,x)
	if offset > 0:
		button("prev",Rect2(13,414,92,114),"‹")
	if body.options.size() > offset+4:
		button("more",Rect2(1815,414,92,114),"›")
	paint_shelf()

func draw_pick(i: int, x: float) -> void:
	var op: Dictionary = body.options[i]
	var id: String = "pick%d" % i
	var r := Rect2(x-192,280,383,444)
	var ok: bool = op.get("ok",true)
	var card: Dictionary = op.get("card",{})
	for c: Dictionary in rack.owners:
		if c.uid == op.get("uid",-1):
			card = c
			break
	draw_line(Vector2(x,259),Vector2(x,411),INK,9)
	if not card.is_empty():
		item(card,Rect2(x-159,340,318,204))
	else:
		slab(Rect2(x-61,366,122,130),GREEN,12)
		words(Rect2(x-58,367,117,129),str(op.get("name","")).left(1),63,PAPER,true,1)
	var live: bool = ok and chosen == i and primary(id)
	slab(Rect2(x-189,566,378,150),LIVE if live else (INK if ok else PLUM),-6)
	var fg: Color = INK if live else PAPER
	words(Rect2(x-180,568,360,71),"%d   %s" % [i-offset+1,op.name],34,fg,true,1)
	var desc: String = op.get("text","") if ok else str(op.why)
	if desc == "" and not card.is_empty():
		desc = "%d 格 · %s" % [card.cells,TIERS[int(card.tier)]]
	words(Rect2(x-181,636,362,74),desc,24,fg,false,1,2)
	option(id)
	target(id,r,{"do":"pick","i":int(op.get("i",i))},"" if ok else str(op.why))
