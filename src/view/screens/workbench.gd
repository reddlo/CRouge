extends "res://src/view/screens/day_screen.gd"
## 只保存工作台上的挑选。试装后的数字完全取自服务给的卡片。
var donor: int
var recipient: int
var slot_name: String
var loose: Dictionary
var person_index: int
var flaw_index: int
var spare_index: int = -1
var scrap_card: Dictionary = {}
var return_to: String
const SLOTS := {"mouth":"Trigger part","lining":"Boost part","bottom":"Effect part"}   # 不说口、底（没人看得懂）

func service(key: String) -> Dictionary:
	if body.get("service") == null:
		return {}
	if key == "unflaw":
		return body.service.get("strip_flaw",body.service.get("unflaw",{}))
	return body.service.get(key,{})

func begin_service(kind: String, part: Dictionary = {}) -> void:
	return_to = overlay
	spare_index = -1
	donor = 0
	recipient = 1 if rack.owners.size() > 1 and part.is_empty() else 0
	loose = part
	slot_name = str(part.get("slot",""))
	person_index = 0
	flaw_index = 0
	open_panel(kind)

func back() -> void:
	if overlay in ["swap","unflaw","scrap"] and held.is_empty():
		open_panel(return_to)
	else:
		super.back()

func activate(z: Dictionary) -> void:
	match z.id:
		"swap","unflaw":
			begin_service(z.id)
		"scrap":
			scrap_card = rack.owners[0]
			begin_service("scrap")
		"scrap_prev","scrap_next":
			donor = posmod(donor+(-1 if z.id.ends_with("prev") else 1),rack.owners.size())
			scrap_card = rack.owners[donor]
		"return":
			back()
		"reselect":
			slot_name = ""
		"install":
			show_error("Pick a trigger or effect part and put it here.")
		"spares":
			begin_service("swap",view.bag.loose[0])
			spare_index = 0
		"spare_prev","spare_next":
			spare_index = posmod(spare_index+(-1 if z.id.ends_with("prev") else 1),view.bag.loose.size())
			loose = view.bag.loose[spare_index]
			slot_name = loose.slot
		"donor_prev","donor_next","recipient_prev","recipient_next":
			turn_piece(z.id)
		"flaw_prev","flaw_next":
			flaw_index = posmod(flaw_index+(-1 if z.id.ends_with("prev") else 1),flaws().size())
		"person_prev","person_next":
			person_index = posmod(person_index+(-1 if z.id.ends_with("prev") else 1),people().size())
		_:
			super.activate(z)

func turn_piece(id: String) -> void:
	var step: int = -1 if id.ends_with("prev") else 1
	var count: int = rack.owners.size()
	if id.begins_with("donor"):
		donor = posmod(donor+step,count)
		if donor == recipient:
			donor = posmod(donor+step,count)
	else:
		recipient = posmod(recipient+step,count)
		if recipient == donor and loose.is_empty():
			recipient = posmod(recipient+step,count)
	slot_name = str(loose.get("slot",""))

func drop(z: Dictionary) -> void:
	if z.get("id","") == "scrap":
		var svc: Dictionary = service("scrap")
		if not svc.get("ok",true):
			put_back(svc.why)
			return
		scrap_card = held.card
		begin_service("scrap")
		donor = rack.owners.find(scrap_card)
		return
	if overlay != "swap":
		super.drop(z)
		return
	if z.get("id","") == "install":
		slot_name = str(held.action.slot)
	held = {}

func paint_front() -> void:
	if overlay == "swap" and not held.is_empty():
		hover_slot()
		var r: Rect2 = zone("install").rect
		draw_rect(r.grow(-6),LIVE,false,10)
		var p: Vector2 = r.get_center() if keyboard else pointer
		front.cursor = p.clamp(Vector2(75,64),Vector2(1845,1031))
		front.label = SLOTS[held.action.slot]
		main_id = "install"
		_accent = main_id
	else:
		super.paint_front()
		if overlay == "swap":
			hover_slot()

func hover_slot() -> void:
	if peek != null:
		peek.hide()
	if not changes.query.is_valid() or slot_name != "" or not loose.is_empty() or rack.owners.size() < 2:
		return
	var slot: String = held.get("action",{}).get("slot",focus_id)
	if slot in ["mouth","bottom"]:
		var host: Dictionary = rack.owners[recipient]
		var action := {"do":"swap_part","uid":int(host.uid),"slot":slot,"from":int(rack.owners[donor].uid)}
		show_changes(action,host,true)

func paint_overlay() -> void:
	if overlay in ["swap","unflaw","scrap"]:
		UI.draw(self,"info-frame",Rect2(56,34,1808,1008))   # 钉扣说明卡（统筹 12-28）
		button("back",Rect2(93,79,233,82),"Back",{},false,"",30)
		if overlay == "swap":
			workbench()
		elif overlay == "scrap":
			scrap()
		else:
			unflaw()
	else:
		super.paint_overlay()

func scrap() -> void:
	words(Rect2(421,66,1247,115),"Which part?",59,INK,true)
	carousel("scrap",126,scrap_card.name,rack.owners.size())
	slab(Rect2(116,331,754,454),GREEN,-6)
	cross_section(scrap_card,Rect2(198,357,586,387))
	for slot: String in ["mouth","bottom"]:
		var action := {"do":"scrap","uid":int(scrap_card.uid),"slot":slot}
		var svc: Dictionary = service("scrap")
		var price: String = "  "+Cut.coin_text(svc.price) if svc.has("price") else ""
		button("scrap_"+slot,Rect2(1012,354 if slot=="mouth" else 578,745,149),
			"Remove "+SLOTS[slot]+price,action,slot=="mouth","",51)
	words(Rect2(191,849,1520,119),"Remove %s? This item will be gone." % scrap_card.name,38,PLUM,false,1)

func carousel(id: String, x: float, label: String, count: int) -> void:
	words(Rect2(x+110,222,536,85),label,41,INK,true,1)
	if count > 1:
		button(id+"_prev",Rect2(x,224,96,81),"‹")
		button(id+"_next",Rect2(x+653,224,96,81),"›")

func workbench() -> void:
	words(Rect2(408,66,1247,115),"Parts on shelf" if spare_index >= 0 else "Flip · Workshop",59,INK,true)
	if rack.owners.size() < (2 if loose.is_empty() else 1):
		words(Rect2(300,400,1320,177),"No items fit.",45,PLUM,true,1)
		button("return",Rect2(731,796,451,94),"Back",{},true)
		return
	var a: Dictionary = rack.owners[donor] if loose.is_empty() else loose
	var b: Dictionary = rack.owners[recipient]
	if spare_index >= 0:
		carousel("spare",126,a.name,view.bag.loose.size())
	else:
		carousel("donor",126,a.name,rack.owners.size() if loose.is_empty() else 1)
	carousel("recipient",1052,b.name,rack.owners.size())
	var action: Dictionary = {"do":"swap_part","uid":int(b.uid),"slot":slot_name}
	var price: int
	if loose.is_empty():
		price = int(body.service.swap.price)
		action["from"] = int(a.uid)
	elif spare_index >= 0:
		action.loose = int(loose.get("i",spare_index))
		if slot_name == "lining":
			price = int(service("lining").get("price",0))
	if slot_name != "" and changes.query.is_valid():
		compare_swap(a,b,action,price)
		return
	var sample: Dictionary = preview_swap(action)
	draw_parts(a,sample.get("card",b))
	var note: String = "Remove %s? This item will be gone." % a.name if loose.is_empty() else str(loose.get("text",""))
	words(Rect2(126,719,736,136),note,31,PLUM,false,0,3)
	var why: String = str(sample.get("why",""))
	if slot_name == "":
		why = "Move the trigger or effect part to another item first."
	elif slot_name != "lining" and not service("swap").get("ok",true):
		why = service("swap").why
	elif slot_name == "lining" and not service("lining").get("ok",true):
		why = service("lining").why
	elif not can("swap_part"):
		why = "No swaps now."
	elif spendable() < price:
		why = "Cost: %s. You have %d." % [Cut.coin_text(price),spendable()]   # 第六轮试玩二 4：写清差多少
	words(Rect2(1042,705,754,153),preview_text(sample,b),27,INK,false,0,4)
	var label: String = "Fit"+(", "+Cut.coin_text(price) if price > 0 else "")
	if why != "" and slot_name != "":
		button("accept",Rect2(951,878,914,126),label,action,false,why,38)
		button("return",Rect2(183,887,581,108),"Back",{},true)
		return
	button("accept",Rect2(951,878,914,126),label,action,true,why,38)
	if loose.is_empty():
		words(Rect2(129,883,743,111),"Click to pick up, then click to fit.",28,PLUM)

func compare_swap(a: Dictionary, b: Dictionary, action: Dictionary, price: int) -> void:
	var result: Dictionary = changes.request(action)
	changes.select(result,b,action)
	var why: String = "" if result.get("ok",false) else str(result.get("error","No preview."))
	if why.contains("Not enough coins.") and spendable() < price:
		why = "Cost: %s. You have %d." % [Cut.coin_text(price),spendable()]   # 第六轮试玩二 4
		changes.error = why
	changes.paint(self,b,rack.owners,323)
	var note: String = "Remove %s? This item will be gone." % a.name if loose.is_empty() else str(loose.get("text",""))
	if changes.unchanged() and int(b.cell) > 0:
		note += "  "+str(b.name)+" stays the same."
	if not result.get("drops",[]).is_empty():
		note += " Replace "+", ".join(result.drops)+"."
	if result.has("money") and int(result.money) != int(top.money):
		note += " Coins left: %d" % result.money
	words(Rect2(134,773,1650,92),note if why == "" else why,29,PLUM,false,1,2)
	var label: String = "Fit"+(", "+Cut.coin_text(price) if price > 0 else "")
	if why == "":
		button("accept",Rect2(951,878,914,126),label,action,true,"",38)
	if loose.is_empty():
		button("reselect",Rect2(126,887,735,108),"Move",{},why != "")
	else:
		button("return",Rect2(126,887,735,108),"Back",{},why != "")

func cross_section(card: Dictionary, area: Rect2) -> void:
	if common.place(card,area,layer,"card") == null:
		item(card,area)

func draw_parts(a: Dictionary, b: Dictionary) -> void:
	slab(Rect2(116,332,754,352),PLUM,7)
	slab(Rect2(1041,334,751,356),GREEN,-8)
	if loose.is_empty():
		cross_section(a,Rect2(181,359,390,294))
		for slot: String in ["mouth","bottom"]:
			var r := Rect2(625,367 if slot == "mouth" else 541,207,120)
			draw_line(Vector2(414,395 if slot == "mouth" else 622),r.get_center(),INK,9)
			slab(r,LIVE if held.is_empty() and (slot_name == "" and slot == "mouth") else PAPER)
			words(r,"Remove "+SLOTS[slot],43,INK,true,1,2)
			target(slot,r,{"slot":slot},"",{},true)
			if slot == "mouth" and slot_name == "":
				primary(slot)
	else:
		# 散装的配件：它自己的图标加名字（悬停看效果）；没有图标的旧配件照旧画口、底、垫的样子
		var icon := Rect2(398,362,190,190)
		if mark("parts",loose.get("id",loose.get("name","")),icon,true):
			tip(icon,"Part · "+str(loose.get("name","")),str(loose.get("text","")))
		else:
			part_shape(loose.slot,Vector2(304,376))
		words(Rect2(231,566,493,101),str(loose.get("name","Loose "+SLOTS[loose.slot])),41,PAPER,true,1)
	cross_section(b,Rect2(1090,354,420,309))
	target("install",Rect2(1041,334,751,356))
	shape([891,493,945,490,945,466,1018,505,944,542,944,520,891,521],INK)
	if slot_name != "":
		var pos: float = {"mouth":359,"bottom":572,"lining":467}[slot_name]
		slab(Rect2(1515,pos,235,80))
		words(Rect2(1515,pos,235,80),"Fix "+SLOTS[slot_name],31,PAPER,true,1)

func part_shape(slot: String, p: Vector2) -> void:
	match slot:
		"mouth":
			shape([17,19,348,10,345,83,249,103,241,169,98,162,106,109,19,94],INK,p)
			shape([43,41,316,33,284,65,131,72],PAPER,p)
			shape([111,109,239,98,225,123,132,131],GREEN,p)
		"bottom":
			shape([5,44,97,62,276,52,357,24,298,142,225,160,69,141],INK,p)
			shape([47,70,182,93,317,58,254,101,127,112],PAPER,p)
			shape([112,154,124,119,147,118,158,164],GREEN,p)
		"lining":
			shape([31,23,316,6,323,143,199,169,53,148],INK,p)
			shape([70,45,283,28,288,116,188,143,80,117],PAPER,p)
			for i: int in 3:
				shape([22,0,37,2,15,58,3,48],GREEN,p+Vector2(99+i*60,56))

func preview_swap(action: Dictionary) -> Dictionary:
	var svc: Dictionary = body.service if body.get("service") != null else {}
	for p: Dictionary in loose.get("previews",[]):
		if p.uid == action.uid:
			return p
	for p: Dictionary in svc.get("swap",{}).get("previews",[]):
		if p.uid == action.uid and p.slot == action.slot and p.get("from") == action.get("from") and p.get("part") == action.get("part"):
			return p
	return {}

func first_effect(card: Dictionary) -> String:
	var lines: Array[String] = Peek.Copy.rows(card)
	return lines[0] if not lines.is_empty() else str(card.get("name",""))

func preview_text(sample: Dictionary, old: Dictionary) -> String:
	var before: String = first_effect(old)
	if slot_name == "":
		return "Before: "+before
	if sample.has("card"):
		return "Before: "+before+"\nAfter: "+first_effect(sample.card)
	return "Before: "+before+"\nNew weight unknown."

func flaws() -> Array:
	var svc: Dictionary = service("unflaw")
	if svc.has("options"):
		return svc.options
	if rack.owners.any(func(c: Dictionary) -> bool: return c.has("flaw")):
		return rack.owners.filter(func(c: Dictionary) -> bool: return c.get("flaw") is Dictionary)
	return rack.owners

func people() -> Array:
	return service("unflaw").get("people",[{"name":"倒倒","text":"Flip can find someone to take this flaw.","auto":true}])

func unflaw() -> void:
	words(Rect2(408,66,1247,115),"Flip · Fix flaws",59,INK,true)
	if flaws().is_empty() or people().is_empty():
		words(Rect2(286,420,1348,178),"No flaws to fix." if flaws().is_empty() else "Nobody can take it.",45,PLUM,true,1)
		button("return",Rect2(731,796,451,94),"Back",{},true)
		return
	var f: Dictionary = flaws()[flaw_index]
	var who: Dictionary = people()[person_index]
	carousel("flaw",126,f.name,flaws().size())
	carousel("person",1052,show_of(who.name),people().size())
	var card: Dictionary = f.get("card",f)
	var flaw: Dictionary = card.flaw if card.get("flaw") is Dictionary else mark_info("flaws",f.get("text",""))
	item(card,Rect2(179,322,463,323))
	mark("flaws",flaw,Rect2(672,366,128,128))
	person(who.name,Rect2(1142,308,563,353))
	var caption: String = str(f.get("text","Pick an item for Flip."))
	if not flaw.is_empty():
		caption = "%s · %s" % [flaw.name,flaw.clause]
	words(Rect2(133,651,742,75),caption,31,PLUM,false,1,2)
	words(Rect2(115,729,783,94),flaw.get("off",""),28,INK,false,1,2)
	words(Rect2(1055,662,733,151),who.get("text",""),30,INK,false,1,4)
	var act: Dictionary = {"do":"unflaw","uid":int(f.uid)}
	var label: String = "Fix flaw"
	if not who.get("auto",false):
		act.to = who.name
		label = "Give to "+show_of(who.name)
	var result: Dictionary = changes.request(act)
	var why: String = str(who.get("why","")) if result.get("ok",true) else str(result.error)
	if not why.is_empty():
		words(Rect2(330,844,1263,107),why,30,PLUM,false,1,2)
		return
	button("accept",Rect2(678,842,613,125),"%s  %s" % [label,Cut.coin_text(service("unflaw").price)],act,true)
