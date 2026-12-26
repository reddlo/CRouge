## 板材闸的量具：每块板材按固定种子打 200 场（第 5 天随机架子），数它动过几场，记下头一场动了的是第几场（见证场）。
##   Godot_console --headless --path . --script res://tests/systems/plank_fire.gd -- 0 4     第 0 片，共 4 片
##   …全部片跑完：-- merge 4，合成 data/systems/plank_fire.json
## 对局只由板材编号和场次定（plank_lab.gd），分几片、按什么次序跑，结果都一样。
extends SceneTree

const D := preload("res://src/systems/sys_data.gd")
const LAB := preload("res://tests/systems/plank_lab.gd")
const BATTLES := 200


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 2 and args[0] == "merge":
		_merge(int(args[1]))
		quit(0)
		return
	var shard := int(args[0]) if args.size() > 0 else 0
	var shards := int(args[1]) if args.size() > 1 else 1
	var db := D.db()
	var cat: RefCounted = preload("res://src/rules/catalog.gd").default_catalog()
	var ids := LAB.pool(cat)
	var out := {}
	var keys: Array = db["planks"].keys()
	keys.sort()
	for i in range(keys.size()):
		if i % shards != shard:
			continue
		var row: Dictionary = db["planks"][keys[i]]
		if row.get("abil", []).is_empty():
			continue
		var hits := 0
		var first := -1
		for n in range(BATTLES):
			if LAB.fired(LAB.match(row, n, ids, cat, db), cat):
				hits += 1
				if first < 0:
					first = n
		out[keys[i]] = {"hits": hits, "witness": first}
	var f := FileAccess.open("res://tests/systems/out/plank_fire_%d.json" % shard, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, " ", true))
	f.close()
	print("片 %d：%d 块" % [shard, out.size()])
	quit(0)


func _merge(shards: int) -> void:
	var hits := {}
	var witness := {}
	for i in range(shards):
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tests/systems/out/plank_fire_%d.json" % i))
		if not j is Dictionary:
			push_error("第 %d 片没有结果" % i)
			continue
		for k in j:
			hits[k] = int(j[k]["hits"])
			witness[k] = int(j[k]["witness"])
	var f := FileAccess.open("res://data/systems/plank_fire.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"_说明": "每块板材按固定种子打 %d 场（tests/systems/plank_lab.gd），hits 是动过的场数，witness 是头一场动了的场次（-1 是一场没动）。tests/systems/plank_fire.gd 生成；数据闸要 hits > 0，test_planks_fire 重打每块的见证场确认它真的动。" % BATTLES,
		"battles": BATTLES, "hits": hits, "witness": witness}, " ", true))
	f.close()
	print("合了 %d 块" % hits.size())
