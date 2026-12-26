extends "res://src/view/screens/day_screen.gd"
## 只保存工作台上的挑选。试装后的数字完全取自服务给的卡片。
var donor: int
var recipient: int
var slot_name: String
var loose: Dictionary
var person_index: int
var flaw_index: int
const SLOTS := {"mouth":"口","lining":"衬","bottom":"底"}

func begin_service(kind: String, part: Dictionary = {}) -> void:
	donor = 0
	recipient = 1 if rack.owners.size() > 1 and part.is_empty() else 0
	loose = part
	slot_name = str(part.get("slot",""))
	person_index = 0
	flaw_index = 0
	open_panel(kind)

func back() -> void:
	if overlay in ["swap","unflaw"] and held.is_empty():
		open_panel("service")
	else:
		super.back()

func activate(z: Dictionary) -> void:
	match z.id:
		"swap","unflaw":
			begin_service(z.id)
		"donor_prev","donor_next","recipient_prev","recipient_next":
			turn_piece(z.id)
		"flaw_prev","flaw_next":
			flaw_index = posmod(flaw_index+(-1 if z.id.ends_with("prev") else 1),flaws().size())
		"person_prev","person_next":
			person_index = posmod(person_index+(-1 if z.id.ends_with("prev") else 1),people().size())
		_:
			if z.id.begins_with("part"):
				begin_service("swap",body.parts[int(z.id.trim_prefix("part"))])
			else:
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
	if overlay != "swap":
		super.drop(z)
		return
	if z.get("id","") == "install":
		slot_name = str(held.action.slot)
	held = {}

func paint_front() -> void:
	if overlay == "swap" and not held.is_empty():
		var r: Rect2 = zone("install").rect
		draw_rect(r.grow(-6),LIVE,false,10)
		var p: Vector2 = r.get_center() if keyboard else pointer
		var label := Rect2(p-Vector2(71,58),Vector2(142,96))
		slab(label,INK)
		words(label,SLOTS[held.action.slot],46,PAPER,true,1)
	else:
		super.paint_front()

func paint_overlay() -> void:
	if overlay == "swap" or overlay == "unflaw":
		slab(Rect2(56,34,1808,1008),PAPER,-7)
		button("back",Rect2(93,79,233,82),"回摊上",{},false,"",30)
		if overlay == "swap":
			workbench()
		else:
			unflaw()
	else:
		super.paint_overlay()

func carousel(id: String, x: float, label: String, count: int) -> void:
	words(Rect2(x+110,222,536,85),label,41,INK,true,1)
	if count > 1:
		button(id+"_prev",Rect2(x,224,96,81),"‹")
		button(id+"_next",Rect2(x+653,224,96,81),"›")

func workbench() -> void:
	words(Rect2(408,66,1247,115),"倒倒  ·  换件",59,INK,true)
	if rack.owners.size() < (2 if loose.is_empty() else 1):
		words(Rect2(300,400,1320,177),"没有够用的物品",45,PLUM,true,1)
		primary("back")
		return
	var a: Dictionary = rack.owners[donor] if loose.is_empty() else loose
	var b: Dictionary = rack.owners[recipient]
	carousel("donor",126,a.name,rack.owners.size() if loose.is_empty() else 1)
	carousel("recipient",1052,b.name,rack.owners.size())
	draw_parts(a,b)
	var action: Dictionary = {"do":"swap_part","uid":int(b.uid),"slot":slot_name}
	var price: int
	if loose.is_empty():
		price = int(body.service.swap.price)
		action["from"] = int(a.uid)
	else:
		price = int(loose.price)
		action.part = loose.id
	var sample: Dictionary = preview_swap(action)
	var note: String = "拆掉%s，这件就没了。" % a.name if loose.is_empty() else str(loose.text)
	words(Rect2(126,719,736,136),note,31,PLUM,false,0,3)
	var why: String = str(sample.get("why",""))
	if slot_name == "":
		why = "先把口或底放到另一件上"
	words(Rect2(1042,705,754,153),preview_text(sample,b),27,INK,false,0,4)
	button("accept",Rect2(1033,887,758,108),"换上%s  %d 块" % [SLOTS.get(slot_name,""),price],action,true,why,38)
	words(Rect2(129,883,743,111),"也可以点一下拿起，再点一下装上。",28,PLUM)

func draw_parts(a: Dictionary, b: Dictionary) -> void:
	slab(Rect2(116,332,754,352),PLUM,7)
	slab(Rect2(1041,334,751,356),GREEN,-8)
	if loose.is_empty():
		item(a,Rect2(195,359,416,294))
		for slot: String in ["mouth","bottom"]:
			var r := Rect2(625,367 if slot == "mouth" else 541,207,120)
			slab(r,LIVE if held.is_empty() and (slot_name == "" and slot == "mouth") else PAPER)
			words(r,"拆"+SLOTS[slot],43,INK,true,1)
			target(slot,r,{"slot":slot},"",{},true)
			if slot == "mouth" and slot_name == "":
				primary(slot)
	else:
		words(Rect2(231,383,493,199),"散装"+SLOTS[loose.slot],76,PAPER,true,1)
	item(b,Rect2(1110,354,541,309))
	target("install",Rect2(1041,334,751,356))
	shape([891,493,945,490,945,466,1018,505,944,542,944,520,891,521],INK)
	if slot_name != "":
		var pos: float = {"mouth":359,"bottom":572,"lining":467}[slot_name]
		slab(Rect2(1515,pos,235,80))
		words(Rect2(1515,pos,235,80),"补"+SLOTS[slot_name],31,PAPER,true,1)

func preview_swap(action: Dictionary) -> Dictionary:
	var svc: Dictionary = body.service if body.get("service") != null else {}
	for p: Dictionary in svc.get("swap",{}).get("previews",[]):
		if p.uid == action.uid and p.slot == action.slot and p.get("from") == action.get("from") and p.get("part") == action.get("part"):
			return p
	return {}

func preview_text(sample: Dictionary, old: Dictionary) -> String:
	var before: String = descriptions(old)[0]
	if slot_name == "":
		return "原来  "+before
	if sample.has("card"):
		return "原来  "+before+"\n换后  "+descriptions(sample.card)[0]
	return "原来  "+before+"\n换后分量还看不清。"

func flaws() -> Array:
	return body.service.unflaw.get("options",[])

func people() -> Array:
	return body.service.unflaw.get("people",[])

func unflaw() -> void:
	words(Rect2(408,66,1247,115),"倒倒  ·  卸毛病",59,INK,true)
	if flaws().is_empty() or people().is_empty():
		words(Rect2(286,420,1348,178),"没有能卸的毛病" if flaws().is_empty() else "没人能接",45,PLUM,true,1)
		button("return",Rect2(731,796,451,94),"再看看",{"do":"pick","service":"unflaw"},true)
		return
	var f: Dictionary = flaws()[flaw_index]
	var who: Dictionary = people()[person_index]
	carousel("flaw",126,f.name,flaws().size())
	carousel("person",1052,who.name,people().size())
	item(f.get("card",f),Rect2(243,322,501,333))
	person(who.name,Rect2(1142,308,563,353))
	words(Rect2(143,674,703,126),f.text,30,PLUM,false,1,3)
	words(Rect2(1055,674,733,126),who.text,30,INK,false,1,3)
	var act: Dictionary = {"do":"unflaw","uid":int(f.uid),"who":who.id}
	button("accept",Rect2(678,842,613,125),"交给%s  %d 块" % [who.name,body.service.unflaw.price],act,true,who.get("why",""))
