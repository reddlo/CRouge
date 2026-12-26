extends "res://src/view/screens/press.gd"
## 每张画面只有一块读条。指针只决定读什么，位置由版面分配，整块不设热区。
const Detail := preload("res://src/view/common/item_card.gd")
const Copy := preload("res://src/view/common/card_copy.gd")
const PARTS := ["口","壁","肚","底","痕"]
var panel: Rect2
var columns: Array[Dictionary] = []
var captions: Array[String] = []
var reason: String
var hint: String
var page: int
var pages: int = 1
var source: String

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	common.setup(self)
	z_index = 7
	size = Vector2(1920,1080)
	hide()

func present(origin: Vector2, big: bool, area: Rect2, pair: Array[Dictionary],
		titles: Array[String] = [], why: String = "", placement: String = "") -> void:
	large = big
	position = origin
	panel = area
	var key: String = str([pair[0].get("uid"),pair[0].get("id"),titles,area])
	if source != key:
		page = 0
		source = key
	columns = pair
	captions = titles
	reason = why
	hint = placement
	show()
	queue_redraw()

func turn(direction: int) -> bool:
	if not visible or pages < 2:
		return false
	page = posmod(page+direction,pages)
	queue_redraw()
	return true

func _draw() -> void:
	audit.clear()
	common.begin(Vector2.ZERO,large,Cut.motion)
	layer = 6
	pages = 1
	var r: Rect2 = panel.grow(-8)
	slab(panel,INK,-2)
	if columns.size() == 1:
		single(columns[0],r)
	elif r.size.x < 900:
		var h: float = (r.size.y-8)*0.5
		for i: int in 2:
			comparison(i,Rect2(r.position+Vector2(0,(h+8)*i),Vector2(r.size.x,h)))
	else:
		var w: float = (r.size.x-60)*0.5
		for i: int in 2:
			comparison(i,Rect2(r.position+Vector2((w+60)*i,0),Vector2(w,r.size.y)))
		shape([-21,-5,1,-6,1,-18,23,0,1,18,1,6,-21,6],PAPER,r.get_center())
	common.finish()
	if pages > 1:
		var left: float = r.position.x+36 if columns.size() == 1 and r.size.x > 900 else r.end.x-194
		var region := Rect2(left,r.position.y+4,189,41)
		slab(region,INK,-1)
		words(region,"滚轮 / I  %d/%d" % [page+1,pages],24,PAPER,false,1)

func single(card: Dictionary, r: Rect2) -> void:
	var wide: bool = r.size.x > 900
	var title := Rect2(r.position,Vector2(300,r.size.y) if wide else Vector2(r.size.x,91))
	var content: Rect2 = r
	if wide:
		content.position.x += 301
		content.size.x -= 301
	else:
		content.position.y += 92
		content.size.y -= 92
	slab(content,PAPER,-1)
	var rows: Array[Dictionary] = effects(card)
	read_rows(content.grow(-13),rows)
	slab(title,PLUM,-2)
	var heading: String = str(card.name)+"  ·  "+str(TIERS[int(card.get("tier",0))])
	var meta: String = "%d 格" % int(card.get("cells",1))
	if card.get("fam","") != "":
		meta += "  "+str(card.fam)+"族"
	if float(card.get("secs",0)) > 0:
		meta += "  "+str(float(card.secs)).trim_suffix(".0")+" 秒"
	if card.get("tonight_only",false):
		meta += "  只借今晚"
	if wide:
		draw_title(title,card,heading,meta)
	else:
		var w: float = title.size.x-(248 if pages > 1 else 24)
		words(Rect2(title.position+Vector2(14,1),Vector2(w,49)),heading,34,PAPER,true)
		words(Rect2(title.position+Vector2(14,46),Vector2(title.size.x-23,43)),meta,26,PAPER)

func draw_title(r: Rect2, card: Dictionary, heading: String, meta: String) -> void:
	var x: float = r.position.x
	var h: float = 84 if meta.length() > 15 else 52
	var art := Rect2(x+8,r.position.y+6,r.size.x-16,r.size.y-87-h)
	if art.size.y > 95:
		slab(art,PAPER,-2)
		common.place(card,art.grow(-7),layer,"card")
	var top: float = r.end.y-h-69 if art.size.y > 95 else r.get_center().y-(h+66)*0.5
	words(Rect2(x+8,top,r.size.x-15,66),heading,34,PAPER,true,1)
	words(Rect2(x+6,top+65,r.size.x-13,h),meta,25,PAPER,false,1,2)

func effects(card: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for text: String in Copy.rows(card):
		rows.append({"text":text,"color":INK})
	if card.get("star") is Dictionary:
		var star: Dictionary = card.star
		var tag: String = "★  " if star.on else "★ "+TIERS[int(star.tier)]+"档  "
		rows.append({"text":tag+str(star.text),"color":PLUM})
	var parts: Array[String] = Copy.slots(card,0)
	for i: int in parts.size():
		if not parts[i].is_empty():
			rows.append({"text":PARTS[i]+"  ·  "+parts[i],"color":PLUM})
	if card.get("flaw") is Dictionary:
		rows.append({"text":card.flaw.name+"  ·  "+card.flaw.clause,"color":PLUM})
	if rows.is_empty() and card.get("flavor","") != "":
		rows.append({"text":str(card.flavor),"color":PLUM})
	return rows

func comparison(i: int, r: Rect2) -> void:
	var data: Dictionary = columns[i]
	var other: Dictionary = columns[1-i]
	var accent: Color = PLUM if i == 0 or reason != "" else GREEN
	var h: float = 54 if r.size.y < 210 else 68
	var header := Rect2(r.position,Vector2(r.size.x,h))
	var body := Rect2(r.position+Vector2(0,h),r.size-Vector2(0,h))
	slab(r,PAPER,-2)
	var rows: Array[Dictionary] = []
	if i == 1 and (reason != "" or hint != ""):
		rows.append({"text":reason if reason != "" else hint,"color":PLUM})
	elif data.is_empty():
		rows.append({"text":"今天还没挂上" if i == 0 else "不在架上","color":INK})
	else:
		var lines: Array = data.get("lines",[])
		var previous: Array = other.get("lines",[])
		for k: int in mini(lines.size(),3):
			var line: String = Detail.effect(lines[k]) if lines[k] is Dictionary else str(lines[k])
			var changed: bool = k >= previous.size() or lines[k] != previous[k]
			rows.append({"text":line,"color":accent if changed else INK,"changed":changed})
	read_rows(body.grow_individual(-13,-4,-13,-4),rows)
	slab(header,accent,-1)
	words(Rect2(r.position+Vector2(11,0),Vector2(99,h)),"现在" if i == 0 else "之后",30,PAPER,true,1)
	var span: float = r.size.x-135
	if pages > 1 and (i == 1) == (panel.size.x > 900):
		span -= 188
	words(Rect2(r.position+Vector2(118,0),Vector2(span,h)),captions[i],26,PAPER,false,2)

func read_rows(r: Rect2, rows: Array[Dictionary]) -> void:
	if rows.is_empty():
		return
	var minimum: int = 30 if large else 24
	var px: int = 35 if large else 29
	var parts: Array[Dictionary]
	var total: int
	while true:
		parts = []
		for row: Dictionary in rows:
			for line: String in wrap_text(_body,row.text,px,r.size.x-21):
				parts.append({"text":line,"color":row.color,"changed":row.get("changed",false)})
		total = maxi(1,floori(r.size.y/(px*1.17)))
		if parts.size() <= total or px == minimum:
			break
		px -= 1
	var count: int = maxi(1,ceili(parts.size()/float(total)))
	pages = maxi(count,pages)
	var start: int = mini(page,count-1)*total
	var h: float = minf(80,r.size.y/maxi(1,mini(total,parts.size()-start)))
	for j: int in range(start,mini(start+total,parts.size())):
		var row: Dictionary = parts[j]
		var at: Vector2 = r.position+Vector2(0,h*(j-start))
		if row.changed:
			slab(Rect2(at+Vector2(0,5),Vector2(10,h-10)),row.color,-2)
		words(Rect2(at+Vector2(19,0),Vector2(r.size.x-19,h)),row.text,floori(px/1.25) if large else px,row.color)
