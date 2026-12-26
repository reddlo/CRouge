## 每块有效果的板材，重打 plank_fire.json 里记的见证场，确认它真的动（对局由编号和场次定死）。
extends RefCounted

const H := preload("res://tests/systems/h.gd")
const LAB := preload("res://tests/systems/plank_lab.gd")


func test_every_plank_fires_in_its_witness_match(t) -> void:
	var fire: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/systems/plank_fire.json"))
	t.ok(fire is Dictionary, "plank_fire.json 读得到")
	if not fire is Dictionary:
		return
	var db := H.db()
	var cat: RefCounted = preload("res://src/rules/catalog.gd").default_catalog()
	var ids := LAB.pool(cat)
	for id in db["planks"]:
		var row: Dictionary = db["planks"][id]
		if row.get("abil", []).is_empty():
			continue
		var n := int(fire["witness"].get(id, -1))
		t.ok(n >= 0, "%s「%s」没有见证场" % [id, row["name"]])
		if n >= 0:
			t.ok(LAB.fired(LAB.match(row, n, ids, cat, db), cat), "%s「%s」第 %d 场没动（种子不固定，或板材改过要重跑 plank_fire.gd）" % [id, row["name"], n])
