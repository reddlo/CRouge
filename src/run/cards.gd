class_name RunCards
## 把一件手里的物品（或一件货）拼成界面要的「卡片」。句子按零件表现拼，数字按预算公式现算。

const TIER_NAMES := ["Level 1", "Level 2", "Level 3", "Level 4"]


## h 是手里的物品字典（契约 4-run 第 1 节），extra 里可放 price、sell、twin。
static func card(h: Dictionary, extra: Dictionary = {}) -> Dictionary:
	var it := RunData.item(str(h["id"]))
	if it.is_empty():
		return {}
	var tier := int(h.get("tier", 0))
	var c := {
		"uid": int(h.get("uid", 0)), "id": it["id"], "name": it["name"], "cells": int(it["cells"]),
		"cell": int(h.get("cell", 0)), "tier": tier, "tier_name": TIER_NAMES[tier],
		"tags": _tags(it, h), "secs": int(it["secs"]), "fam": str(it.get("fam", "")),
		"flaw": flaw(it, h), "terms": [], "lines": [], "day_line": Day.card_line(str(it["id"]), tier),
		"star": null, "flavor": str(it.get("flavor", "")),
		"belly": null, "dents": dents(h), "patched": {"mouth": null, "bottom": null, "lining": null},
		"price": int(extra.get("price", RunEconomy.price(str(it["id"]), tier))),
		"sell": int(extra.get("sell", RunEconomy.sell_value(h))),
		"sell_note": "You get %s back from inside" % RunData.item(str(h["inner"].get("id", ""))).get("name", "") if h.get("inner") is Dictionary else "",
		"partners": extra.get("partners", []),
	}
	# 没上架的卡也走引擎同一个出口（Phrase.card_of），说法和 terms 跟架上实算卡一致（契约四 2.3 补充）
	var pc := phrase_card(h, extra.get("side", {}))
	c["lines"] = pc["lines"]
	c["says"] = pc.get("says", [])  # 引擎给的整句说明（界面卡面用它）
	c["terms"] = pc["terms"]
	c["badges"] = pc.get("badges", [])   # 卡头小标签 [{text,key,says}]：不会被减速、有挡板这类一直有的本事，不占正文（第五轮试玩）
	# 卡头的「每 N 秒」：真正按时触发的那个（只有每 2 秒的写 2，架上按此刻真实快慢），和正文一致；空串是不按时触发（第四轮试玩）
	c["every"] = str(pc.get("every", ""))
	c["every_secs"] = _seconds(c["every"])
	# ★那行走引擎的 PhraseStar.star_line：写「多出来的那条」，空的给 null，已到★档的也是 null（14 第 5 条）
	var sl := PhraseStar.star_line(str(it["id"]), tier)
	if not sl.is_empty() and str(sl.get("text", "")) != "":
		c["star"] = {"tier": int(sl["tier"]), "text": str(sl["text"]), "on": false}
		for x in sl.get("terms", []):
			if not c["terms"].has(x):
				c["terms"].append(x)
	c["belly"] = belly(h, pc["lines"], extra.get("state", {}))
	c["patched"] = patched(h, pc["lines"])
	# 第七轮试玩（1001）：套娃类、占两格以上，却自己要用里面存东西的（抽屉这类），卡上写一行「里面不能放物品」
	if str(it.get("fam", "")) == "套" and int(it["cells"]) >= 2 and _uses_belly(h):
		c["no_inner"] = true
	return c


## 卡头「Every 7s」里的那个数（不认字，只取第一个数）。
static func _seconds(every: String) -> float:
	var m := RegEx.create_from_string("[0-9]+(\\.[0-9]+)?").search(every)
	return float(m.get_string()) if m != null else 0.0


static func _uses_belly(h: Dictionary) -> bool:
	const OB := preload("res://src/systems/ops_belly.gd")
	return OB.uses_belly(h, SysData.db())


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
	var r: Dictionary = {"error": "no build"}
	if not bi.is_empty():
		r = PhraseLive.single_card(bi, side) if h.has("uid") and int(h.get("uid", 0)) != 0 else PhraseLive.single_card(bi)
	if r.has("error"):
		var old := Phrase.item_card(str(h["id"]), tier)
		return {"says": old.get("says", []), "lines": old.get("lines", []), "terms": old.get("terms", []), "n": int(old.get("n", 0)),
			"every": str(old.get("every", "")), "badges": old.get("badges", [])}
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
static func belly(h: Dictionary, lines: Array = [], state: Dictionary = {}) -> Variant:
	if h.get("inner") is Dictionary:
		var inn: Dictionary = h["inner"]
		var row: Array = lines.filter(func(l): return str(l.get("on", "")).begins_with(Phrase.INNER_ON))
		var t := "It triggers when the big item does"
		if not row.is_empty():
			var on := str(row[0]["on"]).trim_suffix("：").trim_suffix(":")
			var dd := str(row[0]["do"])
			t = on if dd == "" else "%s: %s" % [on, dd]  # 「on」本身已是整句时不再拼出「.:」
		return {"kind": "套", "name": str(RunData.item(str(inn["id"])).get("name", "")), "text": t, "id": inn["id"]}
	if str(h.get("quest", "")) != "":
		var q := RunQuests.by_id(str(h["quest"]), state)
		var iou := str(h["quest"]) == "qiantiao_iou"
		var nm := "IOU" if iou else str(q.get("name", h["quest"]))
		var sq: Dictionary = SysData.db().get("quests", {}).get(RunQuests.sys_id(str(h["quest"])), {})
		var t2 := "A debt. It stays until you pay." if iou else str(sq.get("text", "Take it to %s" % (RunWords.who_show(str(q.get("to", ""))) if str(q.get("to", "")) != "" else "its owner")))
		return {"kind": "托付", "name": nm, "text": t2, "id": h["quest"], "to": str(RunMap.recipient(state, q).get("to", q.get("to", ""))) if not state.is_empty() else str(q.get("to", "")), "left": int(h.get("quest_left", -1)),
			"dead": bool(h.get("stuck", false))}
	if int(h.get("stash", 0)) > 0:
		return {"kind": "攒", "name": "Saved", "text": "%d saved inside. It all drops at once." % int(h["stash"])}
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
			nm = "%s %s" % [str(RunData.item(str(p["from"])).get("name", p["from"])), RunDao.SLOT_CN["mouth" if slot == "mouth" else "bottom"]]
		else:
			nm = str(SysData.db().get("parts", {}).get(str(p.get("part", "")), {}).get("name", p.get("part", "")))
		var t := str(main.get("on", "")) if slot == "mouth" else str(main.get("do", ""))
		out[slot] = {"name": nm, "text": t if t != "" else SysText.part_text(str(p.get("part", "")), h), "id": str(p.get("part", ""))}   # id：界面画配件图标
	if str(h.get("lining", "")) != "":
		var lid := str(h["lining"])
		out["lining"] = {"name": str(SysData.db().get("parts", {}).get(lid, {}).get("name", lid)), "text": SysText.part_text(lid, h), "id": lid}
	return out


## 毛病（契约四 2.3）：{n,name,clause,off}，卸掉了或没有是 null。
static func flaw(it: Dictionary, h: Dictionary) -> Variant:
	var n := int(it.get("flaw", 0)) if str(it.get("flaw", "")).is_valid_int() else 0
	if n <= 0 or bool(h.get("flaw_off", false)):
		return null
	var f: Dictionary = SysData.db().get("flaws", {}).get(str(n), {})
	if f.is_empty():
		return null
	return {"n": n, "name": str(f.get("name", "")), "clause": str(f.get("clause", "")), "off": SysText.flaw_off_text(n, str(it["id"]), {}, int(h.get("tier", 0)))}
