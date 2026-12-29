## 凹痕：交货留下的（18 种）、输一晚压出来的（3 种）、和同一位邻居挨满三晚的（3 种）。
## 买不到，每件 dent_cap 道封顶。同一道痕（连同搭档）一件上只有一道。
extends RefCounted

const D := preload("res://src/systems/sys_data.gd")
const NB := preload("res://src/systems/neighbors.gd")


static func _key(d: Variant) -> String:
	if d is Dictionary:
		return str(d.get("id", "")) + "|" + str(d.get("with", ""))
	return str(d) + "|"


static func cap_of(data: Dictionary, opts: Dictionary) -> int:
	return int(opts.get("dent_cap", D.rule(data, "dent_cap", 3)))


## 加一道痕。满了：replace 写要挤掉的那道的编号；replace 为空就报错让玩家挑，code 写 perks_full（别处按这个编号认，不认报错的字）。
static func add_dent(hand: Dictionary, ref: Dictionary, replace: String, data: Dictionary, opts: Dictionary = {}) -> Dictionary:
	if not data.get("dents", {}).has(str(ref.get("id", ""))):
		return {"ok": false, "error": "There is no such perk."}
	var dents: Array = hand.get("dents", []).duplicate(true)
	for d in dents:
		if _key(d) == _key(ref):
			return {"ok": false, "error": "It already has this perk."}
	var gone := ""
	if dents.size() >= cap_of(data, opts):
		var at := -1
		for i in range(dents.size()):
			var did: String = str(dents[i].get("id", "")) if dents[i] is Dictionary else str(dents[i])
			if did == replace:
				at = i
		if at < 0:
			return {"ok": false, "code": "perks_full", "error": D.PERKS_FULL}
		gone = replace
		dents.remove_at(at)
	dents.append(ref.duplicate())
	var out: Dictionary = hand.duplicate(true)
	out["dents"] = dents
	var why: String = preload("res://src/systems/ops_parts.gd").check_item(out, data)
	if why != "":
		return {"ok": false, "error": "This perk doesn't fit: " + why}
	var ev := {"k": "凹痕", "uid": int(hand.get("uid", 0)), "dent": str(ref["id"])}
	if gone != "":
		ev["gone"] = gone
	return {"ok": true, "error": "", "item": out, "events": [ev]}


## 输一晚：架上最外面那件压出一道痕。哪一种看怎么输的：
## 那晚它一声没响 → 闷；被数满 → 挨数；雨停读板输 → 读板。
## info = {"cause": "数满"|"雨停", "rang": [那晚响过的 uid]}；opts.pick_uid 给「钉提」用。
static func after_loss(shelf: Array, info: Dictionary, data: Dictionary, opts: Dictionary = {}) -> Dictionary:
	var target := _outermost(shelf, data)
	if opts.has("pick_uid"):
		for x in shelf:
			if int(x["uid"]) == int(opts["pick_uid"]) and int(x.get("cell", 0)) > 0:
				target = x
	if target.is_empty():
		return {"ok": true, "error": "", "shelf": shelf.duplicate(true), "events": []}
	var dent := "duban"
	if not info.get("rang", []).has(int(target["uid"])):
		dent = "men"
	elif str(info.get("cause", "")) == "数满":
		dent = "aishu"
	var r := add_dent(target, {"id": dent}, "", data, opts)
	if not r["ok"]:
		return {"ok": true, "error": "", "shelf": shelf.duplicate(true),
			"events": [{"k": "没压出痕", "uid": int(target["uid"]), "why": r["error"]}]}
	return {"ok": true, "error": "", "shelf": _replace(shelf, r["item"]), "events": r["events"]}


static func _outermost(shelf: Array, data: Dictionary) -> Dictionary:
	var best := {}
	var edge := -1
	for x in shelf:
		var c := int(x.get("cell", 0))
		if c <= 0:
			continue
		var e := c + NB.cells_of(x, data)
		if e > edge:
			edge = e
			best = x
	return best


static func _replace(shelf: Array, item: Dictionary) -> Array:
	var out: Array = []
	for x in shelf:
		out.append(item.duplicate(true) if int(x["uid"]) == int(item["uid"]) else x.duplicate(true))
	return out


## 压完一晚（不论输赢）：架上每件 nights+1，捎着托付的 quest_nights+1；紧挨着的两件互相记一晚。
## 认熟不再自动：每晚至多一对，玩家在小结里点「让这两件认个熟」，传 opts.bond = [uid, uid]。
## 那两件要紧挨着、挨满 beside_nights 晚，各得一道：同族 → 熟；一大一小 → 让；别的 → 念。
## 同一种挨着的痕一件只留一道：新搭档顶掉旧搭档（11 第 7 节）。
static func after_night(shelf: Array, data: Dictionary, opts: Dictionary = {}) -> Dictionary:
	var out: Array = []
	for x in shelf:
		var y: Dictionary = x.duplicate(true)
		if int(y.get("cell", 0)) > 0:
			y["nights"] = int(y.get("nights", 0)) + 1
			if str(y.get("quest", "")) != "" and not bool(y.get("stuck", false)):
				y["quest_nights"] = int(y.get("quest_nights", 0)) + 1
		out.append(y)
	for pair in NB.pairs(out, data):
		var a := _find(out, pair[0])
		var b := _find(out, pair[1])
		_bump(a, b)
		_bump(b, a)
	var events: Array = []
	var bond: Array = opts.get("bond", [])
	if bond.size() == 2:
		var r := bond_pair(out, int(bond[0]), int(bond[1]), data, opts)
		if not r["ok"]:
			events.append({"k": "认不了熟", "why": r["error"]})
		else:
			out = r["shelf"]
			events += r["events"]
	return {"ok": true, "error": "", "shelf": out, "events": events}


## 能认熟的对子：紧挨着、挨满了晚数。小结里列给玩家挑。
static func bond_options(shelf: Array, data: Dictionary) -> Array:
	var need: int = int(D.rule(data, "beside_nights", 3))
	var opts: Array = []
	for pair in NB.pairs(shelf, data):
		var a := _find(shelf, pair[0])
		if int(a.get("beside", {}).get(str(pair[1]), 0)) >= need:
			opts.append(pair)
	return opts


static func bond_pair(shelf: Array, ua: int, ub: int, data: Dictionary, opts: Dictionary = {}) -> Dictionary:
	var ok := false
	for p in bond_options(shelf, data):
		if (p[0] == ua and p[1] == ub) or (p[0] == ub and p[1] == ua):
			ok = true
	if not ok:
		return {"ok": false, "error": "These 2 haven't been next to each other for 3 nights."}
	var a := _find(shelf, ua)
	var b := _find(shelf, ub)
	var kind := _bond(a, b, data)
	var out: Array = shelf
	var events: Array = []
	for p in [[a, b], [b, a]]:
		var h: Dictionary = _find(out, int(p[0]["uid"])).duplicate(true)
		var keep: Array = []
		for d in h.get("dents", []):
			if not (d is Dictionary and str(d.get("id", "")) == kind):
				keep.append(d)
		h["dents"] = keep
		var r := add_dent(h, {"id": kind, "with": str(p[1]["id"])}, "", data, opts)
		if r["ok"]:
			out = _replace(out, r["item"])
			events += r["events"]
		else:
			events.append({"k": "没留痕", "uid": int(h["uid"]), "why": r["error"]})
	return {"ok": true, "error": "", "shelf": out, "events": events}


static func _find(shelf: Array, uid: int) -> Dictionary:
	for x in shelf:
		if int(x["uid"]) == uid:
			return x
	return {}


static func _bump(a: Dictionary, b: Dictionary) -> int:
	var beside: Dictionary = a.get("beside", {})
	var key := str(int(b["uid"]))
	beside[key] = int(beside.get(key, 0)) + 1
	a["beside"] = beside
	return int(beside[key])


static func _bond(a: Dictionary, b: Dictionary, data: Dictionary) -> String:
	var da := D.item_def(str(a["id"]), data)
	var db_ := D.item_def(str(b["id"]), data)
	if str(da.get("fam", "")) != "" and da.get("fam", "") == db_.get("fam", ""):
		return "shu"
	if int(da.get("cells", 1)) != int(db_.get("cells", 1)):
		return "rang"
	return "nian"
