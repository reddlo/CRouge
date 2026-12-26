## 板材闸的量具：每块板材在随机阵容里打 200 场（第 5 天），数它真的动过几场。一次都没动的，数据闸拦下。
##   Godot_console --headless --path . --script res://tests/systems/plank_fire.gd -- 0 4     第 0 片，共 4 片
## 每片写 tests/systems/out/plank_fire_<片>.json；全部跑完再 -- merge 4，合成 data/systems/plank_fire.json。
## 这里的随机只在量具里（种子固定），系统代码里没有随机。
extends SceneTree

const D := preload("res://src/systems/sys_data.gd")
const PL := preload("res://src/systems/planks.gd")
const BATTLES := 200
const DAY := 5


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 2 and args[0] == "merge":
		_merge(int(args[1]))
		quit(0)
		return
	var shard := int(args[0]) if args.size() > 0 else 0
	var shards := int(args[1]) if args.size() > 1 else 1
	var db := D.db()
	var Battle := preload("res://src/rules/battle.gd")
	var Cat := preload("res://src/rules/catalog.gd")
	var cat: RefCounted = Cat.default_catalog()
	var ids: Array = []
	for id in cat.items:
		var it: Dictionary = cat.items[id]
		if str(it.get("main", "")) != "白板" and int(it.get("cells", 1)) <= 3:
			ids.append(id)
	ids.sort()
	var line: int = int(cat.rules["water_line"][DAY - 1])
	var out := {}
	var keys: Array = db["planks"].keys()
	keys.sort()
	for i in range(keys.size()):
		if i % shards != shard:
			continue
		var row: Dictionary = db["planks"][keys[i]]
		if row.get("abil", []).is_empty():
			continue
		out[keys[i]] = _count(row, ids, cat, line, Battle, db)
	var f := FileAccess.open("res://tests/systems/out/plank_fire_%d.json" % shard, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, " ", true))
	f.close()
	print("片 %d：%d 块" % [shard, out.size()])
	quit(0)


func _count(row: Dictionary, ids: Array, cat: RefCounted, line: int, Battle: GDScript, db: Dictionary) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(row["id"]))
	var segs: Array = row.get("segs", [1, 2, 3])
	var hits := 0
	for n in range(BATTLES):
		var seg := int(segs[n % segs.size()])
		var me := _side(rng, ids, cat)
		me["planks"] = PL.lay([{"id": row["id"], "seg": seg}], DAY, db)
		var foe := _side(rng, ids, cat)
		var swap := n % 2 == 1
		var r: Dictionary = Battle.run(foe if swap else me, me if swap else foe, {"line": line, "log": true, "catalog": cat})
		var tag := "%d:板1" % (1 if swap else 0)
		for e in r.get("log", []):
			if str(e.get("s", "")) == tag and not ["开场", "水"].has(str(e.get("k", ""))):
				hits += 1
				break
	return hits


func _side(rng: RandomNumberGenerator, ids: Array, cat: RefCounted) -> Dictionary:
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


func _merge(shards: int) -> void:
	var all := {}
	for i in range(shards):
		var p := "res://tests/systems/out/plank_fire_%d.json" % i
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
		if j is Dictionary:
			all.merge(j)
	var f := FileAccess.open("res://data/systems/plank_fire.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"_说明": "每块板材第 5 天随机阵容打 %d 场，动过的场数。tests/systems/plank_fire.gd 生成，数据闸读它：0 场的拦下。" % BATTLES, "battles": BATTLES, "hits": all}, " ", true))
	f.close()
	print("合了 %d 块" % all.size())
