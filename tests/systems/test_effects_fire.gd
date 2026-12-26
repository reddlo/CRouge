## 每个零件、凹痕、托付、进战斗的弯法：重打 effect_witness.json 里记的见证场，装上和不装必须打得不一样。
## 没有见证（null）就是写了不生效；名单变了（加了新东西）要重跑 tests/systems/effect_fire.gd。
extends RefCounted

const D := preload("res://src/systems/sys_data.gd")
const L := preload("res://tests/systems/effect_lab.gd")
const LAB := preload("res://tests/systems/plank_lab.gd")
const F := preload("res://tests/systems/effect_fire.gd")


func test_every_effect_changes_a_battle(t) -> void:
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/systems/effect_witness.json"))
	t.ok(j is Dictionary, "effect_witness.json 读得到")
	if not j is Dictionary:
		return
	var ws: Dictionary = j["w"]
	var c := L.cat()
	var ids := LAB.pool(c)
	for job in F.jobs():
		var key := "%s/%s" % job
		var w: Variant = ws.get(key, null)
		if not ws.has(key):
			t.fail_msg("%s 没有见证（新加的？重跑 effect_fire.gd）" % key)
			continue
		if w == null:
			t.fail_msg("%s 找不到一场装上和不装打得不一样的：写了不生效" % key)
			continue
		t.ok(L.replay(job[0], job[1], w, ids, c), "%s 见证场重打一样了（%s）" % [key, str(w)])
