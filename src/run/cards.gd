class_name RunCards
## 把一件手里的物品（或一件货）拼成界面要的「卡片」。句子按零件表现拼，数字按预算公式现算。

const TIER_NAMES := ["薄", "厚", "实", "沉"]


## h 是手里的物品字典（契约 4-run 第 1 节），extra 里可放 price、sell、twin。
static func card(h: Dictionary, extra: Dictionary = {}) -> Dictionary:
	var it := RunData.item(str(h["id"]))
	if it.is_empty():
		return {}
	var tier := int(h.get("tier", 0))
	var star: Variant = it.get("star", null)
	var c := {
		"uid": int(h.get("uid", 0)), "id": it["id"], "name": it["name"], "cells": int(it["cells"]),
		"cell": int(h.get("cell", 0)), "tier": tier, "tier_name": TIER_NAMES[tier],
		"tags": _tags(it, h), "secs": int(it["secs"]), "fam": str(it.get("fam", "")),
		"flaw": flaw(it, h), "terms": [], "lines": [], "day_line": Day.card_line(str(it["id"]), tier),
		"star": null, "flavor": str(it.get("flavor", "")),
		"belly": null, "dents": dents(h), "patched": {"mouth": null, "bottom": null, "lining": null},
		"price": int(extra.get("price", RunEconomy.price(str(it["id"]), tier))),
		"sell": int(extra.get("sell", RunEconomy.sell_value(h))),
		"sell_note": "肚里的%s还你" % RunData.item(str(h["inner"].get("id", ""))).get("name", "") if h.get("inner") is Dictionary else "",
		"partners": extra.get("partners", []),
	}
	if star is Dictionary:
		# ★那条也走引擎的出口：到★档那一档的卡上和现在不同的那一行（不读物品表手写的 text）
		var st := int(star["tier"])
		var now_l: Array = Phrase.item_card(str(it["id"]), tier).get("lines", [])
		var star_l: Array = Phrase.item_card(str(it["id"]), st).get("lines", [])
		var diff: Array = star_l.filter(func(l): return not now_l.any(func(x): return x.get("on") == l.get("on") and x.get("do") == l.get("do")))
		var pick: Dictionary = diff[0] if not diff.is_empty() else (star_l[0] if not star_l.is_empty() else {})
		c["star"] = {"tier": st, "text": ("%s：%s" % [pick.get("on", ""), pick.get("do", "")]) if not pick.is_empty() else "", "on": tier >= st}
	# 没上架的卡也走引擎同一个出口（Phrase.card_of），说法和 terms 跟架上实算卡一致（契约四 2.3 补充）
	var pc := phrase_card(h, extra.get("side", {}))
	c["lines"] = pc["lines"]
	c["terms"] = pc["terms"]
	c["belly"] = belly(h, pc["lines"])
	c["patched"] = patched(h, pc["lines"])
	return c


## 卡上的效果行走引擎的出口 PhraseLive.single_card（肚子、百分比、凹痕加的空响都算进数，审查二 卡面 0）。
## 手里的（有 uid）先让功能系统拼成阵容里的一件；货、战利品、野物直接按 id、tier、inner。
## side 是这一边的 money、ctx（按钱、按晚数算的件要用）。出错退回 Phrase.item_card。返回 {lines, terms, n}。
static func phrase_card(h: Dictionary, side: Dictionary = {}) -> Dictionary:
	var tier := int(h.get("tier", 0))
	var bi: Dictionary = {}
	if h.has("uid") and int(h.get("uid", 0)) != 0:
		var built := Assemble.build(h, {}, SysData.db())
		if not built.has("error"):
			bi = built["bi"]
	else:
		bi = {"id": str(h["id"]), "tier": tier}
		if h.get("inner") is Dictionary:
			bi["inner"] = h["inner"]
	var r: Dictionary = {"error": "拼不成"}
	if not bi.is_empty():
		r = PhraseLive.single_card(bi, side) if h.has("uid") and int(h.get("uid", 0)) != 0 else PhraseLive.single_card(bi)
	if r.has("error"):
		var old := Phrase.item_card(str(h["id"]), tier)
		return {"lines": old.get("lines", []), "terms": old.get("terms", []), "n": int(old.get("n", 0))}
	return r


## 这一边的 money、ctx，给按钱、按晚数算的件用。
static func side_of(s: Dictionary) -> Dictionary:
	return {"money": int(s.get("money", 0)), "ctx": RunFoes.ctx(s)}


static func _tags(it: Dictionary, h: Dictionary) -> Array:
	var out: Array = []
	for ch in str(it.get("tags", "")):
		out.append(ch)
	return out


## 肚里：{name,text,kind}（kind：套、托付、攒），text 写它现在给这件带来什么；空着是 null。
static func belly(h: Dictionary, lines: Array = []) -> Variant:
	if h.get("inner") is Dictionary:
		var inn: Dictionary = h["inner"]
		var row: Array = lines.filter(func(l): return str(l.get("on", "")).begins_with(Phrase.INNER_ON))
		var t := ("%s：%s" % [row[0]["on"], row[0]["do"]]) if not row.is_empty() else "接满时它跟着动一次"
		return {"kind": "套", "name": str(RunData.item(str(inn["id"])).get("name", "")), "text": t, "id": inn["id"]}
	if str(h.get("quest", "")) != "":
		var q := RunQuests.by_id(str(h["quest"]))
		var nm := "欠条" if str(h["quest"]) == "qiantiao_iou" else str(q.get("name", h["quest"]))
		var sq: Dictionary = SysData.db().get("quests", {}).get(RunQuests.sys_id(str(h["quest"])), {})
		var t2 := "还不起的债，还清才没" if nm == "欠条" else str(sq.get("text", "捎着，交给%s" % q.get("to", "收件人")))
		return {"kind": "托付", "name": nm, "text": t2, "id": h["quest"], "to": str(q.get("to", "")), "left": int(h.get("quest_left", -1)),
			"dead": bool(h.get("stuck", false))}
	if int(h.get("stash", 0)) > 0:
		return {"kind": "攒", "name": "攒着的", "text": "肚里攒着 %d，倒出来时一起落" % int(h["stash"])}
	return null


static func dents(h: Dictionary) -> Array:
	var out: Array = []
	for d in h.get("dents", []):
		out.append(RunSys.dent_info(d))
	return out


## 换上的口、底、衬：{name,text} 或 null；text 用引擎同一个出口的说法（口写什么时候，底写做什么，衬用零件说明）。
static func patched(h: Dictionary, lines: Array = []) -> Dictionary:
	var out := {"mouth": null, "bottom": null, "lining": null}
	var main: Dictionary = lines[0] if not lines.is_empty() else {}
	for slot in ["mouth", "bottom"]:
		var p: Variant = h.get(slot, null)
		if not p is Dictionary:
			continue
		var nm := ""
		if p.has("from"):
			nm = str(RunData.item(str(p["from"])).get("name", p["from"])) + ("的口" if slot == "mouth" else "的底")
		else:
			nm = str(SysData.db().get("parts", {}).get(str(p.get("part", "")), {}).get("name", p.get("part", "")))
		var t := str(main.get("on", "")) if slot == "mouth" else str(main.get("do", ""))
		out[slot] = {"name": nm, "text": t if t != "" else SysText.part_text(str(p.get("part", "")), h)}
	if str(h.get("lining", "")) != "":
		var lid := str(h["lining"])
		out["lining"] = {"name": str(SysData.db().get("parts", {}).get(lid, {}).get("name", lid)), "text": SysText.part_text(lid, h)}
	return out


## 毛病（契约四 2.3）：{n,name,clause,off}，卸掉了或没有是 null。
static func flaw(it: Dictionary, h: Dictionary) -> Variant:
	var n := int(it.get("flaw", 0)) if str(it.get("flaw", "")).is_valid_int() else 0
	if n <= 0 or bool(h.get("flaw_off", false)):
		return null
	var f: Dictionary = SysData.db().get("flaws", {}).get(str(n), {})
	if f.is_empty():
		return null
	return {"n": n, "name": str(f.get("name", "")), "clause": str(f.get("clause", "")), "off": SysText.flaw_off_text(n, str(it["id"]))}
