## 板材闸的量具（plank_fire.gd 和 test_planks_fire.gd 共用）。
## 对局全由「板材编号 + 第几场」定死：自己算的 FNV 散列当种子，不用 String.hash，也不靠字典次序。
extends RefCounted

const D := preload("res://src/systems/sys_data.gd")
const PL := preload("res://src/systems/planks.gd")
const DAY := 5


static func fnv(s: String) -> int:
	var h := 2166136261
	for b in s.to_utf8_buffer():
		h = ((h ^ b) * 16777619) & 0xFFFFFFFF
	return h


## 能上随机架子的物品编号，排好序。
static func pool(cat: RefCounted) -> Array:
	var ids: Array = []
	for id in cat.items:
		var it: Dictionary = cat.items[id]
		if str(it.get("main", "")) != "白板" and int(it.get("cells", 1)) <= 3:
			ids.append(str(id))
	ids.sort()
	return ids


## 第 n 场：两边随机架子，板材铺在我这边（单数场左右对调）。
static func match(row: Dictionary, n: int, ids: Array, cat: RefCounted, db: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = fnv("%s#%d" % [row["id"], n])
	var segs: Array = row.get("segs", [1, 2, 3])
	var me := _side(rng, ids, cat)
	me["planks"] = PL.lay([{"id": row["id"], "seg": int(segs[n % segs.size()])}], DAY, db)
	var foe := _side(rng, ids, cat)
	var swap := n % 2 == 1
	return {"a": foe if swap else me, "b": me if swap else foe, "tag": "%d:板1" % (1 if swap else 0)}


## 这一场板材动没动（日志里有它出手的事，开场和水不算）。
static func fired(m: Dictionary, cat: RefCounted) -> bool:
	var Battle := preload("res://src/rules/battle.gd")
	var line: int = int(cat.rules["water_line"][DAY - 1])
	var r: Dictionary = Battle.run(m["a"], m["b"], {"line": line, "log": true, "catalog": cat})
	for e in r.get("log", []):
		if str(e.get("s", "")) == str(m["tag"]) and not ["开场", "水"].has(str(e.get("k", ""))):
			return true
	return false


static func _side(rng: RandomNumberGenerator, ids: Array, cat: RefCounted) -> Dictionary:
	var items: Array = []
	var cell := 1
	while cell <= 9:
		var id: String = ids[rng.randi_range(0, ids.size() - 1)]
		var cells := int(cat.items[id]["cells"])
		if cell + cells - 1 > 9:
			break
		items.append({"id": id, "tier": rng.randi_range(0, 2), "cell": cell})
		cell += cells
	return {"cells": 9, "money": 5, "ctx": {"nights": 4, "losses": 1, "delivered": 2, "spent": 13}, "items": items}
