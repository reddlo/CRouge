## 板材：铺在自己那半块板上的整局规则，一段一块（近、中、梢）。
## 规则层把它当成一件不占格、不接雨的物品，开口在那一段（细则第 19 节末）。
## 板材不按档次买卖；它的数字用「当天的平均档」按一格、plank_secs 秒的物品算。
extends RefCounted

const D := preload("res://src/systems/sys_data.gd")

const SEG_NAME := {1: "近段", 2: "中段", 3: "梢段"}


## 铺好的板材 [{id, seg}] → 战斗阵容里的 [{id, seg, tier, def}]。认不得的跳过并报错。
static func lay(planks: Array, day: int, data: Dictionary) -> Array:
	var out: Array = []
	var tiers: Array = D.rule(data, "plank_tier_by_day", [0, 0, 0, 1, 1, 1, 2, 2])
	var tier: int = int(tiers[clampi(day - 1, 0, tiers.size() - 1)])
	for p in planks:
		var row: Dictionary = data.get("planks", {}).get(str(p.get("id", "")), {})
		if row.is_empty():
			push_error("板材表里没有 %s" % p.get("id", ""))
			continue
		out.append({"id": row["id"], "seg": int(p.get("seg", 1)), "tier": tier, "def": def_of(row, data)})
	return out


## 板材写成物品定义的样子，引擎照物品编。
static func def_of(row: Dictionary, data: Dictionary) -> Dictionary:
	return {"id": row["id"], "name": row["name"], "cells": 1,
		"secs": int(D.rule(data, "plank_secs", 6)), "rain": "none",
		"tags": str(row.get("tags", "")), "abil": row.get("abil", []).duplicate(true),
		"tune": int(row.get("tune", 100)), "main": "板材", "fam": ""}


## 板材里改一边开关的（臂、数几声），合成一份。后铺的盖过先铺的。
static func side_mods(planks: Array, data: Dictionary) -> Dictionary:
	var mods := {}
	for p in planks:
		var row: Dictionary = data.get("planks", {}).get(str(p.get("id", "")), {})
		for k in row.get("side", {}):
			mods[k] = row["side"][k]
	return mods


## 铺一块：那一段原来有就换掉（旧的退回去，不给钱）。seg 不对、板材不存在，说清楚。
static func put(laid: Array, plank_id: String, seg: int, data: Dictionary) -> Dictionary:
	var row: Dictionary = data.get("planks", {}).get(plank_id, {})
	if row.is_empty():
		return {"ok": false, "error": "没有这块板材"}
	if seg < 1 or seg > 3:
		return {"ok": false, "error": "板材只能铺在近段、中段、梢段"}
	var only: Array = []
	for x in row.get("segs", [1, 2, 3]):
		only.append(int(x))      # JSON 读进来是小数，Array.has 拿整数比不上
	if not only.has(seg):
		return {"ok": false, "error": "「%s」只能铺在%s" % [row["name"], _seg_list(only)]}
	var out: Array = []
	var removed := ""
	for p in laid:
		if int(p["seg"]) == seg:
			removed = str(p["id"])
		else:
			out.append(p.duplicate())
	out.append({"id": plank_id, "seg": seg})
	var ev: Array = [{"k": "铺板", "id": plank_id, "seg": seg}]
	if removed != "":
		ev.append({"k": "撤板", "id": removed, "seg": seg})
	return {"ok": true, "error": "", "planks": out, "events": ev}


static func _seg_list(segs: Array) -> String:
	var names: Array = []
	for s in segs:
		names.append(SEG_NAME[int(s)])
	return "、".join(names)
