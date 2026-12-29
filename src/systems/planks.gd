## 板材：铺在自己那半块板上的整局规则，一段一块（近、中、梢）。
## 规则层把它当成一件不占格、不接雨的物品，开口在那一段（细则第 19 节末）。
## 板材不按档次买卖；它的数字用「当天的平均档」按一格、plank_secs 秒的物品算。
extends RefCounted

const D := preload("res://src/systems/sys_data.gd")

const SEG_NAME := {1: "inner", 2: "middle", 3: "outer"}


## 铺好的板材 [{id, seg}] → 战斗阵容里的 [{id, seg, tier, def}]。认不得的跳过并报错。
static func lay(planks: Array, day: int, data: Dictionary) -> Array:
	var out: Array = []
	var tiers: Array = D.rule(data, "plank_tier_by_day", [0, 0, 0, 1, 1, 1, 2, 2])
	var tier: int = int(tiers[clampi(day - 1, 0, tiers.size() - 1)])
	# 木板的数跟着当天涨（17 第二节 6）：按当天的平均等级，也按当天的物品大小算（铺下的每天重算，卡上的数跟着变）
	var sizes: Array = D.rule(data, "plank_cells_by_day", [1, 1, 1, 1, 1, 1, 1, 1])
	var cells: int = int(sizes[clampi(day - 1, 0, sizes.size() - 1)])
	for p in planks:
		var row: Dictionary = data.get("planks", {}).get(str(p.get("id", "")), {})
		if row.is_empty():
			push_error("板材表里没有 %s" % p.get("id", ""))
			continue
		var df := def_of(row, data)
		# 写秒数的（快进、倒退、减速、封住、加速）只按 1 格算，等级照涨（引擎乘 grow_tier 1.15/1.3/1.5），封顶照规则（审查四 3）
		df["cells"] = 1 if secs_plank(row) else cells
		var e := {"id": row["id"], "seg": int(p.get("seg", 1)), "tier": tier, "def": df}
		for k in row.get("eng", {}):
			e[k] = row["eng"][k]          # 板材自己的开关（包袱皮的 empty_belly_pct）
		out.append(e)
	return out


## 这块板写的是秒数（GROW_V 那几样）：不跟当天的物品大小涨。
static func secs_plank(row: Dictionary) -> bool:
	var Cat := preload("res://src/rules/catalog.gd")
	for ab in row.get("abil", []):
		for a in ab.get("do", []):
			if Cat.GROW_V.has(str(a.get("a", ""))):
				return true
	return false


## 板材写成物品定义的样子，引擎照物品编。
## 一块板一次给多少按它的口算（和换口同一张口价表、同一个夹法）：一场只响一次的给得多，每两秒都响的给得少
## （审查 fun should 3：原来一律 share 100，低频板全是摆设）。
static func def_of(row: Dictionary, data: Dictionary) -> Dictionary:
	var B := preload("res://src/systems/budget.gd")
	var secs := int(D.rule(data, "plank_secs", 6))
	var abil: Array = []
	for ab in row.get("abil", []):
		var c: Dictionary = ab.duplicate(true)
		var pct := B.clamp_pct(B.mouth_k(B.mouth_of(c), secs, data), c, data)
		c["do"] = B.scale(c.get("do", []), pct, 100)
		var src: Array = ab.get("do", [])
		for i in mini(src.size(), c["do"].size()):
			if src[i].has("times"):
				c["do"][i]["times"] = int(src[i]["times"])  # 次数不跟份额缩放，也得是整数（吞食板吃两次）
		abil.append(c)
	return {"id": row["id"], "name": row["name"], "cells": 1,
		"secs": secs, "rain": "none",
		"tags": str(row.get("tags", "")), "abil": abil,
		"tune": int(row.get("tune", 100)), "main": "板材", "fam": ""}


## 板材里改一边开关的（臂、数几声），合成一份。后铺的盖过先铺的。
static func side_mods(planks: Array, data: Dictionary) -> Dictionary:
	var mods := {}
	for p in planks:
		var row: Dictionary = data.get("planks", {}).get(str(p.get("id", "")), {})
		for k in row.get("side", {}):
			mods[k] = row["side"][k]
	return mods


## 铺一块：玩家自己挑段（11 第 5 节）。一段至多两块（plank_per_seg），满了要指定换下哪块（replace）；
## 换下来的退到 removed，骨架可以让玩家挪去别段（再调一次 put）。同一块不铺两次。
static func put(laid: Array, plank_id: String, seg: int, data: Dictionary, replace: String = "") -> Dictionary:
	var row: Dictionary = data.get("planks", {}).get(plank_id, {})
	if row.is_empty():
		return {"ok": false, "error": "There is no such plank."}
	if seg < 1 or seg > 3:
		return {"ok": false, "error": "A plank goes in the inner, middle or outer zone."}
	var why := seg_why(row, seg)
	if why != "":
		return {"ok": false, "error": why}
	var cap := int(D.rule(data, "plank_per_seg", 2))
	var out: Array = []
	var here := 0
	var removed := ""
	for p in laid:
		if str(p["id"]) == plank_id and str(p["id"]) != replace:
			return {"ok": false, "error": "You already laid %s." % row["name"]}
		if str(p["id"]) == replace and replace != "":
			removed = replace
			continue
		if int(p["seg"]) == seg:
			here += 1
		out.append(p.duplicate())
	if here >= cap:
		return {"ok": false, "error": "This zone already has %d planks. Pick one to swap out." % cap}
	out.append({"id": plank_id, "seg": seg})
	var ev: Array = [{"k": "铺板", "id": plank_id, "seg": seg}]
	if removed != "":
		ev.append({"k": "撤板", "id": removed})
	return {"ok": true, "error": "", "planks": out, "events": ev, "removed": removed}


## 这一段能不能铺；不能就给压暗时写的那句。
static func seg_why(row: Dictionary, seg: int) -> String:
	var only: Array = []
	for x in row.get("segs", [1, 2, 3]):
		only.append(int(x))      # JSON 读进来是小数，Array.has 拿整数比不上
	if not only.has(seg):
		return "%s only fits in the %s zone." % [row["name"], _seg_list(only)]
	return ""


static func _seg_list(segs: Array) -> String:
	var names: Array = []
	for s in segs:
		names.append(SEG_NAME[int(s)])
	return " or ".join(names)
