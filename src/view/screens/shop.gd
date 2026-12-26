extends "res://src/view/screens/day_screen.gd"

var selected: int = 0

func reset_page() -> void:
	super.reset_page()
	selected = 0
	for i: int in body.goods.size():
		if not body.goods[i].sold:
			selected = i
			break

func paint() -> void:
	paper(PAPER.lerp(INK,0.082))
	header()
	words(Rect2(52,107,270,104),"摊子",78,INK,true)
	words(Rect2(56,228,242,60),str(body.who),37,PLUM,true)
	var pitch: float = 1566.0/maxi(body.goods.size(),1)
	for i: int in body.goods.size():
		goods(i,body.goods[i],Rect2(301+i*pitch,102,pitch-12,201))
	if not body.goods.is_empty():
		detail(body.goods[selected].card,Rect2(41,316,1398,370))
	actions()
	words(Rect2(53,693,1814,56),str(body.line),30,PLUM,true)
	paint_shelf()

func buy_reason(g: Dictionary) -> String:
	if g.get("why","") != "":
		return g.why
	if g.sold:
		return "卖了"
	if g.get("lock",false):
		return "锁着"
	if not can("buy"):
		return "不能买"
	if g.price > top.money:
		return "块不够"
	if not rack.has_room(g.card):
		return "没有空格"
	return ""

func goods(i: int, g: Dictionary, r: Rect2) -> void:
	var id: String = "good%d" % i
	var reason: String = buy_reason(g)
	if selected == i:
		slab(r,GREEN,-4)
	var center: float = r.get_center().x
	item(g.card,Rect2(r.position+Vector2(15,1),Vector2(r.size.x-30,142)))
	beam(Rect2(r.position.x,r.position.y+147,r.size.x,17),-4)
	var price: String = "%d 块" % g.price
	if reason != "":
		price += " · "+reason
		draw_rect(Rect2(r.position,Vector2(r.size.x,142)),Color(INK,0.2))
	var tag := Rect2(center-r.size.x*0.46,r.position.y+147,r.size.x*0.92,52)
	slab(tag,INK if reason == "" else PLUM,-1)
	words(tag,price,27,PAPER,true,1)
	option(id)
	target(id,r,{"do":"buy","i":i},reason,g.card,true)

func actions() -> void:
	var buyable: bool = false
	if not body.goods.is_empty():
		var g: Dictionary = body.goods[selected]
		var reason: String = buy_reason(g)
		buyable = reason == ""
		button("buy",Rect2(1471,317,404,101),"买下 %d 块" % g.price,{"do":"buy","i":selected},true,reason,41)
	var reroll: String = "" if top.money >= body.reroll and can("reroll") else "块不够"
	button("reroll",Rect2(1471,435,404,83),"再看一眼 %d 块" % body.reroll,{"do":"reroll"},false,reroll,30)
	if body.service != null or not body.parts.is_empty():
		button("service",Rect2(1471,534,404,76),"散件 · 换件 · 卸毛病",{},false,"",27)
		button("leave",Rect2(1471,628,404,75),"走了",{"do":"leave"},not buyable)
	else:
		button("leave",Rect2(1471,549,404,129),"走了",{"do":"leave"},not buyable)

func key(code: Key) -> bool:
	if code == KEY_R and overlay == "" and held.is_empty():
		trigger("reroll")
		return true
	return super.key(code)

func hover(z: Dictionary) -> void:
	if z.get("id","").begins_with("good") and held.is_empty():
		selected = int(z.action.i)

func take(z: Dictionary) -> void:
	if z.id.begins_with("good"):
		selected = int(z.action.i)
	super.take(z)

func drop(z: Dictionary) -> void:
	if not held.id.begins_with("good"):
		super.drop(z)
		return
	var action: Dictionary = held.action.duplicate()
	var dest: Dictionary = z.get("action",{})
	if dest.has("cell"):
		var why: String = rack.why_at(held.card,dest.cell)
		if why != "":
			show_error(why)
			return
		action.cell = dest.cell
	elif dest.has("bag"):
		action.cell = 0
	elif z.get("id","") != "buy":
		held = {}
		if not z.is_empty() and z.id != "leave":
			show_error("挑一个空位")
		return
	send(action)

func activate(z: Dictionary) -> void:
	if z.id == "service":
		open_panel("service")
	else:
		super.activate(z)

func paint_overlay() -> void:
	if overlay == "service":
		service_menu()
	else:
		super.paint_overlay()

func service_menu() -> void:
	slab(Rect2(125,95,1670,890),PAPER,-7)
	words(Rect2(179,136,1343,108),"倒倒的散件",61,INK,true)
	for i: int in body.parts.size():
		var part: Dictionary = body.parts[i]
		var y: float = 267+i*121
		var why: String = str(part.get("why","块不够" if top.money < part.price else ""))
		slab(Rect2(191,y,1220,99),GREEN if i%2 == 0 else PLUM,-2)
		words(Rect2(223,y,293,99),part.name,39,PAPER,true)
		words(Rect2(524,y,845,99),part.text,28,PAPER,false,0,2)
		button("part%d" % i,Rect2(1432,y,292,101),"买 %d 块" % part.price,{"do":"buy","part":part.id},false,why,30)
	if body.service != null:
		for k: String in ["swap","unflaw"]:
			if not body.service.has(k):
				continue
			var svc: Dictionary = body.service[k]
			var label: String = "换件" if k == "swap" else "卸毛病"
			var why: String = "" if svc.ok else str(svc.why)
			button(k,Rect2(195 if k == "swap" else 976,677,741,114),"%s  %d 块" % [label,svc.price],{"do":"pick","service":k},false,why)
	button("back",Rect2(698,844,506,88),"回摊上",{},true)
