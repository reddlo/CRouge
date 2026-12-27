extends RefCounted
## 图鉴「木板和配件」那一页：这几局见过哪些木板、哪些配件（跨局记在 meta.seen_marks）。
## 每次换画面看一眼：木板店摆出来的、铺下的、架子下面的，店里卖的配件、背包里的散装配件、物品上装着的。

## 这一页画面上露出来的木板和配件编号：{"planks":[id…], "parts":[id…]}
static func collect(v: Dictionary) -> Dictionary:
	var planks: Array = []
	var parts: Array = []
	var body: Variant = v.get("body")
	if body is Dictionary:
		for k: String in ["options","spare","laid"]:
			_ids(body.get(k),planks)
		if str(v.get("phase","")) in ["shop"]:
			_ids(body.get("parts"),parts)
	var shelf: Variant = v.get("shelf")
	if shelf is Dictionary:
		_ids(shelf.get("planks"),planks)
	var bag: Variant = v.get("bag")
	if bag is Dictionary:
		_ids(bag.get("loose"),parts)
	for side: String in ["shelf","bag"]:
		var holder: Variant = v.get(side)
		if not holder is Dictionary:
			continue
		for card: Variant in holder.get("items",[]):
			if card is Dictionary and card.get("patched") is Dictionary:
				for slot: String in ["mouth","bottom","lining"]:
					var p: Variant = card.patched.get(slot)
					if p is Dictionary and str(p.get("id","")) != "":
						parts.append(str(p.id))
	if str(v.get("phase","")) != "plank":
		planks = planks.filter(func(id: String) -> bool: return SysData.db().get("planks",{}).has(id))
	return {"planks":planks,"parts":parts.filter(func(id: String) -> bool: return SysData.db().get("parts",{}).has(id)),
		"items":items(v)}


## 这一页画面上露出来的物品（架上、背包、店里的货、对手的架子、战利品）：凡是一张物品卡就算见过。
## 图鉴「物品」那页和结局页的「物品见过几件」读它（深查 4：原来读的 meta.seen 记的是场面，图鉴一直是空的）。
const CARD_KEYS := ["id","name","cells","tier","lines"]

static func items(v: Dictionary) -> Array:
	var out: Array = []
	if str(v.get("phase","")) in ["seen","title","pause","settings"]:
		return out
	_cards(v,out,RunData.items(),0)
	return out

static func _cards(x: Variant, out: Array, table: Dictionary, depth: int) -> void:
	if depth > 8:
		return
	if x is Dictionary:
		if x.has_all(CARD_KEYS) and table.has(str(x.id)):
			if not out.has(str(x.id)):
				out.append(str(x.id))
			return
		for k: Variant in x:
			if x[k] is Dictionary or x[k] is Array:
				_cards(x[k],out,table,depth+1)
	elif x is Array:
		for e: Variant in x:
			if e is Dictionary or e is Array:
				_cards(e,out,table,depth+1)

static func _ids(list: Variant, out: Array) -> void:
	if not list is Array:
		return
	for e: Variant in list:
		if e is Dictionary and str(e.get("id","")) != "" and not out.has(str(e.id)):
			out.append(str(e.id))

## 并进 meta；有新见到的返回 true（外壳就存一次 meta）。
static func merge(meta: Dictionary, found: Dictionary) -> bool:
	var book: Dictionary = meta.get("seen_marks",{}) if meta.get("seen_marks") is Dictionary else {}
	var changed := false
	for kind: String in ["planks","parts","items"]:
		var have: Array = book.get(kind,[])
		for id: Variant in found.get(kind,[]):
			if not have.has(str(id)):
				have.append(str(id))
				changed = true
		book[kind] = have
	if changed:
		meta["seen_marks"] = book
	return changed

## 见过的物品编号（按见到的先后）。
static func seen_items(meta: Dictionary) -> Array:
	var book: Variant = meta.get("seen_marks")
	return (book.get("items",[]) as Array).duplicate() if book is Dictionary and book.get("items") is Array else []

## 图鉴那一页要的：全部木板、全部配件，各带名字、说明、见没见过（没见过的只给底）。
static func book(meta: Dictionary) -> Dictionary:
	var seen: Dictionary = meta.get("seen_marks",{}) if meta.get("seen_marks") is Dictionary else {}
	var out := {"planks":[],"parts":[]}
	var db: Dictionary = SysData.db()
	for id: String in db.get("planks",{}):
		var row: Dictionary = db.planks[id]
		var known: bool = (seen.get("planks",[]) as Array).has(id)
		out.planks.append({"id":id,"name":str(row.get("name",id)) if known else "？",
			"text":SysText.plank_text(id,1) if known else "","seen":known})
	for id: String in db.get("parts",{}):
		var row: Dictionary = db.parts[id]
		var known: bool = (seen.get("parts",[]) as Array).has(id)
		out.parts.append({"id":id,"name":str(row.get("name",id)) if known else "？",
			"text":SysText.part_text(id) if known else "","seen":known})
	return out
