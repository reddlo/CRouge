class_name RunBonds
## 11 第 7 节：认熟由玩家在小结里点（每晚至多一对）；痕满了交货时弹出来挑一道换掉。

const BOND_KINDS := ["shu", "rang", "nian"]


## after_night 会自己给挨满三晚的两件发痕；这里先撤掉，改成小结里的候选。
static func strip_auto(state: Dictionary, events: Array) -> Array:
	var keep: Array = []
	for ev in events:
		var d := str(ev.get("dent", ""))
		if BOND_KINDS.has(d):
			var h := RunShelf.get_item(state, int(ev.get("uid", 0)))
			if not h.is_empty():
				var ds: Array = h.get("dents", [])
				for k in range(ds.size() - 1, -1, -1):
					if RunSys.dent_info(ds[k])["id"] == d:
						ds.remove_at(k)
						break
			continue
		keep.append(ev)
	return keep


## 挨满 beside_nights 晚、这一种痕两边都还没有的相邻两件。
static func candidates(state: Dictionary) -> Array:
	if not RunRules.unlocked(state, "acquaint"):
		return []
	var need := int(SysData.rule(SysData.db(), "beside_nights", 3))
	var shelf: Array = state["shelf"].duplicate()
	shelf.sort_custom(func(a, b): return int(a["cell"]) < int(b["cell"]))
	var out: Array = []
	for k in range(shelf.size() - 1):
		var a: Dictionary = shelf[k]
		var b: Dictionary = shelf[k + 1]
		if int(a["cell"]) + RunShelf.cells_of(a) != int(b["cell"]):
			continue
		if int(a.get("beside", {}).get(str(b["uid"]), 0)) < need:
			continue
		var kind := _kind(a, b)
		if _has(a, kind) or _has(b, kind):
			continue
		out.append({"a": int(a["uid"]), "b": int(b["uid"]), "kind": kind})
	return out


static func _kind(a: Dictionary, b: Dictionary) -> String:
	var da := RunData.item(str(a["id"]))
	var db := RunData.item(str(b["id"]))
	if str(da.get("fam", "")) != "" and da.get("fam", "") == db.get("fam", ""):
		return "shu"
	if int(da.get("cells", 1)) != int(db.get("cells", 1)):
		return "rang"
	return "nian"


static func _has(h: Dictionary, kind: String) -> bool:
	for d in h.get("dents", []):
		if RunSys.dent_info(d)["id"] == kind:
			return true
	return false


## 小结里点「让这两件认个熟」。
static func acquaint(s: Dictionary, i: int) -> String:
	var cs: Array = s["now"].get("acquaint", [])
	if i < 0 or i >= cs.size():
		return "No such pair"
	var c: Dictionary = cs[i]
	var a := RunShelf.get_item(s, int(c["a"]))
	var b := RunShelf.get_item(s, int(c["b"]))
	if a.is_empty() or b.is_empty():
		return "Those two aren't both on the shelf"  # 小结里卖掉了其中一件
	var ra := SysOps.add_dent(a, {"id": c["kind"], "with": str(b["id"])}, "", {}, RunSys.opts(s))
	var rb := SysOps.add_dent(b, {"id": c["kind"], "with": str(a["id"])}, "", {}, RunSys.opts(s))
	if not ra["ok"] and not rb["ok"]:
		return str(ra["error"])
	if ra["ok"]:
		RunSys.put_back(s, ra["item"])
	if rb["ok"]:
		RunSys.put_back(s, rb["item"])
	s["now"]["acquaint"] = []
	s["notes"].append("%s and %s got to know each other: %s" % [RunData.item(str(a["id"]))["name"], RunData.item(str(b["id"]))["name"], RunSys.dent_info(c["kind"])["name"]])
	return ""


static func view(s: Dictionary) -> Array:
	var out: Array = []
	var cs: Array = s["now"].get("acquaint", [])
	for i in cs.size():
		var a := RunShelf.get_item(s, int(cs[i]["a"]))
		var b := RunShelf.get_item(s, int(cs[i]["b"]))
		if a.is_empty() or b.is_empty():
			continue  # 卖掉了其中一件，这一对不再列
		out.append({"i": i, "a": int(cs[i]["a"]), "b": int(cs[i]["b"]), "names": [RunData.item(str(a.get("id", ""))).get("name", ""), RunData.item(str(b.get("id", ""))).get("name", "")],
			"dent": RunSys.dent_info(cs[i]["kind"])})
	return out


## 交货时痕满了：进挑一件的画面，挑一道换掉或者不留。
static func enter_dent_pick(s: Dictionary, uid: int, qid: String, rest: Array) -> void:
	var h := RunShelf.get_item(s, uid)
	var opts: Array = []
	for d in h.get("dents", []):
		opts.append(RunSys.dent_info(d)["id"])
	opts.append("skip")
	var q := RunQuests.by_id(qid, s)
	s["phase"] = "pick"
	s["now"] = {"kind": "pick", "ask": "%s has no room for a perk. Delivering %s gives %s. Pick one to replace, or skip." % [RunData.item(str(h["id"]))["name"], q.get("name", ""), RunSys.dent_info(str(q.get("dent", "")))["name"]],
		"pick_kind": "dent", "options": opts, "skip": false, "then": {"do": "deliver_dent", "uid": uid, "quest": qid}, "after": rest}
