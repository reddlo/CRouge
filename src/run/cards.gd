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
		"lines": lines(it, tier), "day_line": Day.card_line(str(it["id"]), tier),
		"star": null, "flavor": str(it.get("flavor", "")),
		"belly": belly(h), "dents": dents(h), "patched": patched(h),
		"price": int(extra.get("price", RunEconomy.price(str(it["id"]), tier))),
		"sell": int(extra.get("sell", RunEconomy.sell_value(h))),
		"twin": bool(extra.get("twin", false)),
	}
	if star is Dictionary:
		c["star"] = {"tier": int(star["tier"]), "text": str(star.get("text", "")), "on": tier >= int(star["tier"])}
	return c


static func _tags(it: Dictionary, h: Dictionary) -> Array:
	var out: Array = []
	for ch in str(it.get("tags", "")):
		out.append(ch)
	return out


static func belly(h: Dictionary) -> Dictionary:
	if h.get("inner") is Dictionary:
		var inn: Dictionary = h["inner"]
		return {"kind": "套", "name": str(RunData.item(str(inn["id"])).get("name", "")), "id": inn["id"]}
	if str(h.get("quest", "")) != "":
		var q := RunQuests.by_id(str(h["quest"]))
		var nm := "欠条" if str(h["quest"]) == "qiantiao_iou" else str(q.get("name", h["quest"]))
		return {"kind": "长死" if bool(h.get("stuck", false)) else "托付", "name": nm, "id": h["quest"]}
	return {"kind": "空", "name": ""}


static func dents(h: Dictionary) -> Array:
	var out: Array = []
	for d in h.get("dents", []):
		out.append(RunSys.dent_info(d))
	return out


static func patched(h: Dictionary) -> Dictionary:
	var out := {"mouth": "", "bottom": "", "lining": ""}
	for slot in ["mouth", "bottom"]:
		var p: Variant = h.get(slot, null)
		if p is Dictionary:
			if p.has("from"):
				out[slot] = str(RunData.item(str(p["from"])).get("name", p["from"])) + ("的口" if slot == "mouth" else "的底")
			else:
				out[slot] = str(SysData.db().get("parts", {}).get(str(p.get("part", "")), {}).get("name", p.get("part", "")))
	if str(h.get("lining", "")) != "":
		out["lining"] = str(SysData.db().get("parts", {}).get(str(h["lining"]), {}).get("name", h["lining"]))
	return out


## 每条效果一行：{on, do, to, limit}，最多三行。
static func lines(it: Dictionary, tier: int) -> Array:
	var out: Array = []
	var abil: Array = RunNumbers.active(it, tier)["abil"]
	for ab in abil:
		if out.size() >= 3:
			break
		out.append(_line(it, tier, ab))
	return out


static func _line(it: Dictionary, tier: int, ab: Dictionary) -> Dictionary:
	var parts := RunData.parts()
	var trig: Dictionary = parts["triggers"].get(str(ab["on"]), {})
	var on := str(trig.get("cn", ab["on"])).replace("{nth}", _cn_num(int(ab.get("nth", 0))))
	var conds: Array = []
	var cif: Variant = ab.get("if", null)
	for c in (cif if cif is Array else ([cif] if cif != null else [])):
		conds.append(str(parts["conditions"].get(str(c), {}).get("cn", c)))
	if not conds.is_empty():
		on += "，若" + "、".join(conds)
	var dos: Array = []
	var to := ""
	for act in ab["do"]:
		dos.append(_act_text(it, tier, act))
		if to == "":
			to = _target(act)
	var limit := ""
	if ab.has("max"):
		limit = "每场 %d 次" % int(ab["max"])
	if ab.has("mod"):
		limit = ("%s，" % limit if limit != "" else "") + "每 %d 次一回" % int(ab["mod"][0])
	return {"on": on, "do": "，".join(dos), "to": to, "limit": limit}


static func _act_text(it: Dictionary, tier: int, act: Dictionary) -> String:
	var spec: Dictionary = RunData.parts()["actions"].get(str(act["a"]), {})
	var t := str(spec.get("cn", act["a"]))
	var n := RunNumbers.act_n(it, tier, act)
	var shown := n
	if RunNumbers.NEUTRAL_UNITS.has(str(act["a"])) and str(act["a"]) in ["pour", "drain"]:
		shown = maxi(1, n / 1000)  # 滴换成杯
	elif RunNumbers.NEUTRAL_UNITS.has(str(act["a"])):
		shown = maxi(1, n / 10)  # 拍换成秒
	t = t.replace("{n}", str(shown)).replace("{shape}", str(act.get("shape", "")))
	t = t.replace("{to}", str(act.get("to", ""))).replace("{dir}", DIR_CN.get(str(act.get("dir", "in")), "里"))
	t = t.replace("{tag}", str(act.get("tag", "")))
	return t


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
