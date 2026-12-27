## 零件、凹痕、托付、弯法的见证场：每一样找一场「装上和不装打得不一样」的对局，写进 data/systems/effect_witness.json。
##   Godot_console --headless --path . --script res://tests/systems/effect_fire.gd -- 0 4    第 0 片，共 4 片
##   全部片跑完：-- merge 4
## 找不到见证的写 null，test_effects_fire 会报出来（那就是写了不生效的东西）。
## 两头钩、并脚只改操作规矩，不进战斗，由 test_review2.gd 按操作验。
extends SceneTree

const D := preload("res://src/systems/sys_data.gd")
const L := preload("res://tests/systems/effect_lab.gd")
const LAB := preload("res://tests/systems/plank_lab.gd")
const NO_BATTLE := ["plain", "gou", "jia"]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 2 and args[0] == "merge":
		_merge(int(args[1]))
		quit(0)
		return
	var shard := int(args[0]) if args.size() > 0 else 0
	var shards := int(args[1]) if args.size() > 1 else 1
	var c := L.cat()
	var ids := LAB.pool(c)
	var out := {}
	var i := 0
	for job in jobs():
		if i % shards == shard:
			var w := L.witness(job[0], job[1], ids, c)
			out["%s/%s" % job] = w if not w.is_empty() else null
		i += 1
	var f := FileAccess.open("res://tests/systems/out/effect_fire_%d.json" % shard, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, " ", true))
	f.close()
	print("片 %d：%d 样" % [shard, out.size()])
	quit(0)


static func jobs() -> Array:
	var db := D.db()
	var out: Array = []
	for kind in ["parts", "dents", "quests", "handles"]:
		var keys: Array = db[kind].keys()
		keys.sort()
		for k in keys:
			if kind == "handles" and NO_BATTLE.has(str(k)):
				continue
			out.append([kind.trim_suffix("s"), str(k)])
	return out


func _merge(shards: int) -> void:
	var all := {}
	for i in range(shards):
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tests/systems/out/effect_fire_%d.json" % i))
		if j is Dictionary:
			all.merge(j)
	var f := FileAccess.open("res://data/systems/effect_witness.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"_说明": "每个零件、凹痕、托付、弯法的见证场：宿主、档、第几场（tests/systems/effect_lab.gd 定死对局）。null 是没找到，说明它写了不生效。tests/systems/effect_fire.gd 生成。", "w": all}, " ", true))
	f.close()
	print("合了 %d 样" % all.size())
