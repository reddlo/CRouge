class_name RunCards
## 把一件手里的物品（或一件货）拼成界面要的「卡片」。句子按零件表现拼，数字按预算公式现算。

const TIER_NAMES := ["薄", "厚", "实", "沉"]
const DIR_CN := {"in": "里", "out": "外"}
const SIDE_CN := {"own": "己方", "opp": "对面"}
const SEG_CN := {"here": "这一段", "near": "近段", "mid": "中段", "tip": "梢段", "away": "中段或梢段", "any": ""}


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
	var pc := phrase_card(h)
	c["lines"] = pc["lines"]
	c["terms"] = pc["terms"]
	c["belly"] = belly(h, pc["lines"])
	c["patched"] = patched(h, pc["lines"])
	return c


const CatalogT := preload("res://src/rules/catalog.gd")
const IO_ := preload("res://src/rules/data_io.gd")


## 静态卡：换过件、套着、带托付凹痕的先让功能系统拼成定义，再交给 Phrase.card_of；每次现算（卡面的字还在改）。
static func phrase_card(h: Dictionary) -> Dictionary:
	var cat: RefCounted = CatalogT.default_catalog()
	var tier := int(h.get("tier", 0))
	var comp: Variant = null
	if h.has("uid") and (h.get("mouth") is Dictionary or h.get("bottom") is Dictionary or str(h.get("lining", "")) != ""
			or str(h.get("quest", "")) != "" or not h.get("dents", []).is_empty() or bool(h.get("flaw_off", false))):
		var built := Assemble.build(h, {}, SysData.db())
		if not built.has("error"):
			comp = cat.get_def(IO_.norm(built["def"]), tier)
	if comp == null:
		comp = cat.get_c(str(h["id"]), tier)
	if comp == null:
		return {"lines": [], "terms": []}
	var inner: Variant = null
	if h.get("inner") is Dictionary:
		inner = cat.get_c(str(h["inner"]["id"]), int(h["inner"].get("tier", 0)))
	return Phrase.card_of(comp, [], inner, [])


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


## 每条效果一行：{on, do, to, limit}，最多三行。
## 每条效果一行：{on, do, to, limit}，最多三行。数字是装完、套完、换完以后真会落的（11 第 11 节、12 第 5 条）：
## 有手里的物品时先让功能系统拼一遍（Assemble.build），用拼好的定义和肚子倍率算。
static func lines(it: Dictionary, tier: int, h: Dictionary = {}) -> Array:
	var def := it
	var scale := 100
	if not h.is_empty() and h.has("uid"):
		var built := Assemble.build(h, {}, SysData.db())
		if not built.has("error"):
			def = built["def"]
			var bi: Dictionary = built["bi"]
			scale = int(bi.get("belly", 100)) * (100 + int(bi.get("pct", 0))) / 100
	var out: Array = []
	var abil: Array = RunNumbers.active(def, tier)["abil"]
	for ab in abil:
		if out.size() >= 3:
			break
		out.append(_line(def, tier, ab, scale))
	return out


static func _line(it: Dictionary, tier: int, ab: Dictionary, scale: int = 100) -> Dictionary:
	var parts := RunData.parts()
	var trig: Dictionary = parts["triggers"].get(str(ab["on"]), {})
	var on := str(trig.get("card", trig.get("cn", ab["on"])))
	var nth := int(ab.get("nth", 0))
	on = on.replace("第{nth}瓢", "每一瓢" if nth == 0 else "第%s瓢" % _cn_num(nth)).replace("{nth}", _cn_num(nth) if nth > 0 else "")
	var conds: Array = []
	var cif: Variant = ab.get("if", null)
	for c in (cif if cif is Array else ([cif] if cif != null else [])):
		var cs: Dictionary = parts["conditions"].get(str(c), {})
		conds.append(str(cs.get("card", cs.get("cn", c))))
	if not conds.is_empty():
		on += "，若" + "、".join(conds)
	var dos: Array = []
	var to := ""
	for act in ab["do"]:
		dos.append(_act_text(it, tier, act, scale))
		if to == "":
			to = _target(act)
	var limit := ""
	if ab.has("max"):
		limit = "每场 %d 次" % int(ab["max"])
	if ab.has("mod"):
		limit = ("%s，" % limit if limit != "" else "") + "每 %d 次一回" % int(ab["mod"][0])
	return {"on": _clean(on), "do": _clean("，".join(dos)), "to": _clean(to), "limit": limit}


const K_CN := {"no_leak": "水过它不漏", "backflow": "装不下的水往里走", "sieve": "流过它的水全白流", "gas_keep": "顶过去的气不漏",
	"lid_rain": "盖着也照接雨", "fish_any": "对面的也捞"}
const FALL_LIKE := ["fall", "grow", "gas", "boost_next", "boost_all", "again"]


static func _act_text(it: Dictionary, tier: int, act: Dictionary, scale: int = 100) -> String:
	var spec: Dictionary = RunData.parts()["actions"].get(str(act["a"]), {})
	var n := RunNumbers.act_n(it, tier, act)
	var t := str(spec.get("card", spec.get("cn", act["a"])))
	if str(act.get("side", "")) == "opp" and spec.has("card_opp"):
		t = str(spec["card_opp"])
	elif n < 0 and spec.has("card_neg"):
		t = str(spec["card_neg"])
	elif act.has("set") and spec.has("card_" + str(act["set"])):
		t = str(spec["card_" + str(act["set"])])
	var shown := n
	match str(spec.get("unit", "")):
		"cup":
			shown = maxi(1, absi(n) / 1000)
		"sec", "call":
			shown = maxi(1, absi(n) / 10)
		_:
			if FALL_LIKE.has(str(act["a"])):
				shown = n * scale / 100
	t = t.replace("{n}", str(shown)).replace("{shape}", str(act.get("shape", "")))
	t = t.replace("{to}", str(act.get("to", ""))).replace("{dir}", DIR_CN.get(str(act.get("dir", "in")), "里"))
	t = t.replace("{tag}", str(act.get("tag", ""))).replace("{side}", "对面" if str(act.get("side", "")) == "opp" else "我")
	t = t.replace("{ticks}", str(maxi(1, int(act.get("ticks", 10)) / 10))).replace("{who}", _target(act))
	t = t.replace("{seg}", str(RunData.parts()["targets"].get("land", {}).get(str(act.get("seg", "here")), "正下方")))
	t = t.replace("{give}", str(act.get("give", 50))).replace("{k}", str(K_CN.get(str(act.get("k", "")), "")))
	return t


## 没换掉的 {占位} 一律去掉，免得字里漏出程序的东西（12 第 6 条）。
static func _clean(t: String) -> String:
	var re := RegEx.create_from_string("\\{[a-z_]+\\}")
	return re.sub(t, "", true).replace("  ", " ").strip_edges()


static func _target(act: Dictionary) -> String:
	var tg: Dictionary = RunData.parts()["targets"]
	if act.has("who"):
		return str(tg["items"].get(str(act["who"]), act["who"]))
	var pile: Variant = act.get("pile", null)
	if pile is Dictionary:
		var s: String = SIDE_CN.get(str(pile.get("side", "own")), "") + SEG_CN.get(str(pile.get("seg", "any")), "")
		return s + "一堆" + (str(pile["shape"]) if pile.has("shape") and str(pile["shape"]) != "any" else "")
	if pile is String and pile == "ev":
		return "那一堆"
	if act.has("seg"):
		return str(tg["land"].get(str(act["seg"]), act["seg"]))
	if str(act["a"]) in ["fall", "gas", "dump"]:
		return "正下方"
	return "自己"


static func _cn_num(n: int) -> String:
	var cn := ["", "一", "二", "三", "四", "五", "六"]
	return cn[n] if n < cn.size() else str(n)


## 毛病（契约四 2.3）：{n,name,clause,off}，卸掉了或没有是 null。
static func flaw(it: Dictionary, h: Dictionary) -> Variant:
	var n := int(it.get("flaw", 0)) if str(it.get("flaw", "")).is_valid_int() else 0
	if n <= 0 or bool(h.get("flaw_off", false)):
		return null
	var f: Dictionary = SysData.db().get("flaws", {}).get(str(n), {})
	if f.is_empty():
		return null
	return {"n": n, "name": str(f.get("name", "")), "clause": str(f.get("clause", "")), "off": SysText.flaw_off_text(n, str(it["id"]))}
