extends "res://src/view/screens/workbench.gd"

var offset: int
var chosen: int
var order: Array[int] = []

func ordered() -> void:
	order.clear()
	# 展开顺序只看架上的格号和背囊次序。提交时仍用流程给的 i。
	var positions: Dictionary = {}
	for card: Dictionary in rack.owners:
		var cell: int = int(card.cell)
		positions[int(card.uid)] = cell if cell > 0 else 100+positions.size()
	var rank: Array[int] = []
	for i: int in body.options.size():
		rank.append(int(positions.get(int(body.options[i].get("uid",-1)),1000+i)))
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return rank[a] < rank[b])

func option_card(i: int) -> Dictionary:
	var op: Dictionary = body.options[i]
	for c: Dictionary in rack.owners:
		if c.uid == op.get("uid",-1):
			return c
	return op.get("card",{})

func default_reading() -> Dictionary:
	if overlay == "" and chosen >= 0 and body.get("kind","") != "dent":
		return option_card(chosen)
	return super.default_reading()

func reset_page() -> void:
	var kept: int = chosen
	var kept_offset: int = offset
	super.reset_page()
	ordered()
	# 同一页刷新（整理了架子）：翻到哪页、选的哪件都留着；那件没了或不能选了才重选（第五轮 1）
	if refreshed and kept >= 0 and kept < body.options.size() and body.options[kept].get("ok",true):
		offset = clampi(kept_offset,0,maxi(0,body.options.size()-1))
		chosen = kept
		return
	offset = 0
	select_first()

func select_first() -> void:
	chosen = -1
	for i: int in range(offset,mini(offset+4,body.options.size())):
		if body.options[order[i]].get("ok",true):
			chosen = order[i]
			break

func hover(z: Dictionary) -> void:
	rack.focus_uid = -1
	if z.get("id","").begins_with("pick"):
		rack.focus_uid = int(z.card.get("uid",-1))
		if z.why == "":
			chosen = int(z.id.trim_prefix("pick"))

func activate(z: Dictionary) -> void:
	if z.id in ["prev","more"]:
		rack.focus_uid = -1
		offset += 4 if z.id == "more" else -4
		select_first()
	else:
		super.activate(z)

func paint() -> void:
	header()
	words(Rect2(62,114,1484,108),body.ask,53,INK,true,0,2)
	if body.skip:
		button("skip",Rect2(1592,129,271,86),"Skip",{"do":"leave"},chosen == -1)
	beam(Rect2(-margin.x,233,size.x,21),-12)
	var count: int = mini(body.options.size()-offset,4)
	for i: int in count:
		var x: float = 960.0 + (i-(count-1)*0.5)*422
		draw_pick(order[i+offset],x)
	if offset > 0:
		button("prev",Rect2(13,327,92,114),"‹")
	if body.options.size() > offset+4:
		button("more",Rect2(1815,327,92,114),"›")
	paint_shelf()

func draw_pick(i: int, x: float) -> void:
	var op: Dictionary = body.options[i]
	var id: String = "pick%d" % i
	var r := Rect2(x-192,255,383,253)
	var ok: bool = op.get("ok",true)
	var told: Dictionary = put_in(i) if body.get("kind","") == "item" else {}
	if told.get("why","") != "":
		ok = false
		op = op.duplicate()
		op.why = told.why
	if body.get("kind","") == "dent":
		r.size.y = 375
		draw_dent(i,op,r,id)
		return
	var card: Dictionary = option_card(i)
	draw_line(Vector2(x,243),Vector2(x,300),INK,8)
	if not card.is_empty():
		item(card,Rect2(x-153,253,306,133))
	else:
		slab(Rect2(x-61,263,122,111),GREEN,6)
		words(Rect2(x-58,265,117,108),str(op.get("name","")).left(1),63,PAPER,true,1)
	var live: bool = ok and chosen == i and primary(id)
	var desc: String = op.get("text","") if ok else str(op.why)
	if ok and told.get("text","") != "":
		desc = told.text
	if desc == "" and not card.is_empty():
		desc = "%s · %s" % [Plural.of(card.cells,"slot"),TIERS[int(card.tier)]]
	# 说明写几行就给几行高（物品说明变长了，不截断）
	var px: int = 30 if large else 24
	var rows: int = clampi(wrap_text(_body,desc,px,362).size(),1,6)
	var desc_h: float = maxf(68,rows*px*1.17+6)
	slab(Rect2(x-189,389,378,52+desc_h+20),LIVE if live else (INK if ok else PLUM),-6)   # 底下留 20 的边，第二行不贴底（第五轮 7）
	var fg: Color = INK if live else PAPER
	words(Rect2(x-180,389,360,53),"%d   %s" % [order.find(i)-offset+1,op.name],34,fg,true,1)
	words(Rect2(x-181,440,362,desc_h),desc,24,fg,false,1,rows)
	option(id)
	target(id,r,{"do":"pick","i":int(op.get("i",i))},"" if ok else str(op.why),card)

func draw_dent(i: int, op: Dictionary, r: Rect2, id: String) -> void:
	var x: float = r.get_center().x
	var active: bool = chosen == i and primary(id)
	var pass_on: bool = op.id == "skip"
	var label: String = "Skip" if pass_on else "Replace \"%s\"" % op.name
	slab(r,PAPER,-4)
	draw_line(Vector2(x,238),Vector2(x,271),INK,8)
	if pass_on:
		shape([0,14,130,7,129,-23,182,20,125,68,128,43,1,54],PLUM,Vector2(x-91,314))
	else:
		mark("dents",op.id,Rect2(x-52,256,104,104))
	var desc: String = str(op.get("text",""))
	if desc == "" and not pass_on:
		for c: Dictionary in rack.owners:
			for old: Dictionary in c.get("dents",[]):
				if old.id == op.id:
					desc = str(old.get("text",""))
	if pass_on:
		desc = "Keep all current perks."
	words(Rect2(x-176,355,352,178),desc,25,PLUM,false,1,4)
	slab(Rect2(x-187,540,374,84),LIVE if active else INK,-3)
	words(Rect2(x-181,540,362,84),label,33,INK if active else PAPER,true,1)
	option(id)
	target(id,r,{"do":"pick","i":int(op.i)},"" if op.get("ok",true) else str(op.why))

## 14 第 13 条：塞托付时问一声预览——成不了写原因；成了写「放进去：」加这件变了的那一行。
var _told: Dictionary = {}

func put_in(i: int) -> Dictionary:
	var op: Dictionary = body.options[i]
	var action := {"do":"pick","i":int(op.get("i",i))}
	var key: String = JSON.stringify([action,view.get("top",{}).get("day",0),body.ask])
	if _told.has(key):
		return _told[key]
	var result: Dictionary = changes.request(action)
	var out := {"why":"","text":""}
	if result.is_empty():
		pass
	elif not result.get("ok",true):
		out.why = str(result.get("error","No room inside."))
	else:
		var card: Dictionary = option_card(i)
		for entry: Dictionary in result.get("cards",[]):
			if entry.get("after") == null or (not card.is_empty() and str(entry.get("id","")) != str(card.get("id",""))):
				continue
			var before: Array = entry.now.get("lines",[]) if entry.get("now") is Dictionary else []
			var after: Array = entry.after.get("lines",[])
			for k: int in after.size():
				if k >= before.size() or after[k] != before[k]:
					out.text = "Inside: "+Copy.line(after,k).strip_edges()
					break
			if out.text != "":
				break
		if out.text == "":
			out.text = "Inside: no change."
	_told[key] = out
	return out
