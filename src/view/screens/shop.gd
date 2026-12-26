extends "res://src/view/screens/workbench.gd"

var selected: int = 0
var inspected: int = -1
# 购买时没有 uid。等本次买入回传的新视图后，再用它给的 uid 完成指定落点。
var delivery: Dictionary = {}

func show_error(why: String) -> void:
	delivery = {}
	super.show_error(why)

func deliver(request: Dictionary, snapshot: Dictionary) -> void:
	if not is_inside_tree() or not is_same(snapshot,view) or int(request.i) >= body.goods.size():
		return
	var g: Dictionary = body.goods[request.i]
	if not g.sold or g.card.id != request.id:
		return
	var other: Dictionary = {}
	var added: Dictionary = {}
	for c: Dictionary in rack.owners:
		if c.uid == request.get("twin",-1):
			other = c
		if c.id == request.id and int(c.tier) == request.tier and not request.owned.has(c.uid):
			added = c
	if added.is_empty():
		return
	if not other.is_empty():
		compare(added,other)
	elif int(added.cell) != request.cell:
		if request.cell == 0 and can("bag"):
			send({"do":"bag","uid":int(added.uid)})
		elif request.cell > 0 and can("move") and rack.why_at(added,request.cell) == "":
			send({"do":"move","uid":int(added.uid),"cell":request.cell})

func remember_drop(cell: int, twin: int = -1) -> void:
	var owned: Array[int] = []
	for c: Dictionary in rack.owners:
		owned.append(int(c.uid))
	delivery = {"i":int(held.action.i),"id":held.card.id,"tier":int(held.card.tier),"cell":cell,"owned":owned,"twin":twin}

func reset_page() -> void:
	super.reset_page()
	if not delivery.is_empty():
		deliver.call_deferred(delivery,view)
		delivery = {}
	selected = 0
	inspected = -1
	for i: int in body.goods.size():
		if not body.goods[i].sold:
			selected = i
			break

func paint() -> void:
	header()
	words(Rect2(25,108,129,72),"摊子",43,INK,true)
	standing(body.who,202,230,139,mood(body))
	beam(Rect2(23,225,259,17),-4)
	words(Rect2(25,242,257,60),str(body.who),35,PLUM,true,1)
	var pitch: float = 1566.0/maxi(body.goods.size(),1)
	for i: int in body.goods.size():
		goods(i,body.goods[i],Rect2(301+i*pitch,102,pitch-12,201))
	actions()
	if held.is_empty() and not guiding():
		words(Rect2(53,688,1166,70),str(body.line),29,PLUM,false,0,2)
		money_hint(Rect2(1237,697,638,57))
	paint_shelf()

func default_reading() -> Dictionary:
	if overlay == "" and not body.goods.is_empty():
		return body.goods[selected].card
	return super.default_reading()

func buy_reason(g: Dictionary, index: int) -> String:
	if g.sold:
		return "卖了"
	if g.get("lock",false):
		return "锁着"
	# 同时缺钱、缺空位时，价签、悬停和提交都采用流程层选出的原因。
	if can("buy") and (not rack.has_room(g.card) or g.price > spendable() or not g.get("ok",true)):
		var preview: Dictionary = changes.request({"do":"buy","i":index})
		if not preview.is_empty():
			return "" if preview.ok else str(preview.error)
	if g.get("why","") != "":
		return g.why
	if not can("buy") or not g.get("ok",true):
		return "不能买"
	if g.price > spendable():
		return "块不够"
	if not rack.has_room(g.card):
		return "没有空格"
	return ""

func goods(i: int, g: Dictionary, r: Rect2) -> void:
	var id: String = "good%d" % i
	var reason: String = buy_reason(g,i)
	if selected == i:
		slab(r,GREEN,-4)
	var center: float = r.get_center().x
	var inset: float = 84 if guiding() and guide.get("point","") == "goods" else 1
	var left: float = 14 if inset > 1 else 81
	var right: float = 16
	if inset == 1:
		var family: String = str(g.card.get("fam",""))
		if mark("families",family,Rect2(r.position.x+16,r.position.y+9,49,49),true):
			var family_tag := Rect2(r.position.x+6,r.position.y+62,72,45)
			slab(family_tag,INK,-1)
			words(family_tag,family+"族",25,PAPER,true,1)
		if g.card.get("flaw") is Dictionary:
			right = 110
			var flaw: Dictionary = g.card.flaw
			var label := Rect2(r.end.x-108,r.position.y+6,102,134)
			slab(label,PLUM,-1)
			mark("flaws",flaw,Rect2(label.position+Vector2(28,5),Vector2(44,44)),true)
			words(Rect2(label.position+Vector2(4,51),Vector2(94,81)),flaw.name,24,PAPER,false,1,2)
	item(g.card,Rect2(r.position+Vector2(left,inset),Vector2(r.size.x-left-right,146-inset)))
	beam(Rect2(r.position.x,r.position.y+147,r.size.x,17),-4)
	# 价签写实付（goods[].price）；和标价（list_price）不同就把标价划掉摆在前头。
	var price: String = "%d 块" % g.price
	if reason != "":
		price += " · "+(reason if reason.length() <= 4 else "买不了")
		draw_rect(Rect2(r.position,Vector2(r.size.x,142)),Color(INK,0.2))
	var tag := Rect2(center-r.size.x*0.46,r.position.y+147,r.size.x*0.92,52)
	slab(tag,INK if reason == "" else PLUM,-1)
	var listed: int = int(g.get("list_price",g.price))
	if listed != int(g.price):
		var old := Rect2(tag.position+Vector2(8,0),Vector2(tag.size.x*0.3,tag.size.y))
		words(old,str(listed),24,WATER,false,1)
		var mid: float = old.get_center().y
		draw_line(Vector2(old.position.x+6,mid+2),Vector2(old.end.x-6,mid-2),WATER,3)
		tag = tag.grow_individual(-tag.size.x*0.3,0,0,0)
	words(tag,price,27,PAPER,true,1)
	option(id)
	target(id,r,{"do":"buy","i":i},reason,g.card,true)

func actions() -> void:
	var buyable: bool = false
	if not body.goods.is_empty():
		var g: Dictionary = body.goods[selected]
		var reason: String = buy_reason(g,selected)
		buyable = reason == ""
		button("buy",Rect2(1471,317,404,101),"买%s  %d 块" % [g.card.name,g.price],{"do":"buy","i":selected},true,reason,41)
	# 重看能不能点只听骨架的 reroll_ok / reroll_why；白送的重看价是 0。
	var reroll: String = ""
	if not can("reroll"):
		reroll = "不能重看"
	elif not bool(body.get("reroll_ok",spendable() >= int(body.reroll))):
		reroll = str(body.get("reroll_why","")) if str(body.get("reroll_why","")) != "" else "块不够"
	var cost: String = "白送" if int(body.reroll) == 0 else "%d 块" % int(body.reroll)
	# 骨架的原因可能带括号说明（「块不够（有 1 块粘在罐底花不出去）」）：按钮上只写括号前那句，点了再说全的。
	var short: String = reroll.get_slice("（",0).strip_edges() if reroll != "" else ""
	button("reroll",Rect2(1471,431,404,79),"再看一眼 "+cost,{"do":"reroll"},false,short,30)
	if short != reroll:
		zones[zones.size()-1].why = reroll
	var services: PackedStringArray = []
	if not body.get("parts",[]).is_empty():
		services.append("散件")
	if not service("swap").is_empty():
		services.append("换件")
	elif not service("scrap").is_empty():
		services.append("拆件")
	if not service("unflaw").is_empty():
		services.append("卸毛病")
	if not services.is_empty():
		button("service",Rect2(1471,520,404,74)," · ".join(services),{},false,"",27)
		button("leave",Rect2(1471,604,404,73),"走了",{"do":"leave"},not buyable)
	else:
		button("leave",Rect2(1471,549,404,129),"走了",{"do":"leave"},not buyable)

func hover_action(z: Dictionary, card: Dictionary) -> Dictionary:
	if held.is_empty() and z.get("id","") == "good%d" % inspected:
		return {}
	return super.hover_action(z,card)

func trigger(id: String) -> void:
	# 货架点一次只看，真正买入只认价签旁的买键，或从货架拖到落点。
	if overlay == "" and held.is_empty() and id.begins_with("good"):
		var z: Dictionary = zone(id)
		if not z.is_empty():
			selected = int(z.action.i)
			inspected = selected
			queue_redraw()
		return
	if overlay == "" and id in ["leave","pause","reroll","service","tonight","quests","buy"]:
		held = {}
		pressed = {}
		dragged = false
		message = ""
	super.trigger(id)

func click(down: bool) -> void:
	var finish_drag: bool = not down and dragged and overlay == ""
	super.click(down)
	# 拖到无效格也要收手，下一次点击直接作用于按钮。
	if finish_drag and not held.is_empty():
		held = {}
		queue_redraw()

func key(code: Key) -> bool:
	if code == KEY_G and overlay == "" and held.is_empty() and focus_id.begins_with("good"):
		var z: Dictionary = zone(focus_id)
		if not z.is_empty() and z.why == "":
			take(z)
		elif not z.is_empty():
			show_error(z.why)
		return true
	if code == KEY_R and overlay == "" and held.is_empty():
		trigger("reroll")
		return true
	return super.key(code)

func hover(z: Dictionary) -> void:
	if z.get("id","").begins_with("good") and held.is_empty() and inspected == -1:
		selected = int(z.action.i)

func take(z: Dictionary) -> void:
	if z.id.begins_with("good"):
		inspected = -1
		selected = int(z.action.i)
	super.take(z)

func drop(z: Dictionary) -> void:
	if overlay == "swap" or not held.id.begins_with("good"):
		super.drop(z)
		return
	var action: Dictionary = held.action.duplicate()
	var dest: Dictionary = z.get("action",{})
	if dest.has("cell"):
		var why: String = rack.why_at(held.card,dest.cell)
		if why != "":
			put_back(why)
			return
		remember_drop(int(dest.cell))
	elif dest.has("bag"):
		remember_drop(0)
	elif z.get("id","").begins_with("own") and can("merge") and rack.twin(held.card,z.card):
		remember_drop(-1,int(z.card.uid))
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
	for i: int in body.get("parts",[]).size():
		var part: Dictionary = body.parts[i]
		var y: float = 267+i*121
		var why: String = str(part.get("why",""))
		if part.get("sold",false):
			why = "卖了"
		elif view.bag.get("loose",[]).size() >= view.bag.get("loose_max",6):
			why = "散件满了"
		elif why == "" and spendable() < part.price:
			why = "块不够"
		slab(Rect2(191,y,1220,99),GREEN if i%2 == 0 else PLUM,-2)
		words(Rect2(223,y,293,99),part.name,39,PAPER,true)
		words(Rect2(524,y,845,99),part.text,28,PAPER,false,0,2)
		button("part%d" % i,Rect2(1432,y,292,101),"买 %d 块" % part.price,
			{"do":"buy","part":int(part.get("i",i))},false,why,30)
	if body.get("service") != null:
		service_buttons()
	button("back",Rect2(698,844,506,88),"回摊上",{},true)

func service_buttons() -> void:
	var labels := {"swap":"换件","scrap":"拆件","unflaw":"卸毛病"}
	var ids: Array[String] = []
	for key: String in labels:
		if not service(key).is_empty():
			ids.append(key)
	if ids.is_empty():
		return
	var pitch: float = 1557.0/ids.size()
	for i: int in ids.size():
		var id: String = ids[i]
		var svc: Dictionary = service(id)
		if svc.is_empty():
			continue
		var why: String = "" if svc.ok else str(svc.why)
		if why == "" and spendable() < svc.price:
			why = "块不够"
		if why == "" and rack.owners.size() < (2 if id == "swap" else 1):
			why = "没有够用的物品"
		var label: String = "%s  %d 块" % [labels[id],svc.price]
		button(id,Rect2(195+pitch*i,677,pitch-31,114),label,{},false,why)
