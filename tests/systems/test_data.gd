extends RefCounted

const H := preload("res://tests/systems/h.gd")
const V := preload("res://src/systems/validate.gd")


func test_data_loads_without_errors(t) -> void:
	var d := H.db()
	t.eq(d.get("errors", []).size(), 0, "读数据没有报错 %s" % str(d.get("errors", [])))
	t.ok(d["items"].size() >= 69, "物品表至少有样品 69 件")


func test_validator_clean(t) -> void:
	var errs := V.check(H.db(), false)
	for e in errs:
		t.fail_msg(str(e))


func test_fingerprint_ignores_numbers(t) -> void:
	var a := {"fx": {"set": {"speed": 10}}}
	var b := {"fx": {"set": {"speed": 30}}}
	t.eq(V.fingerprint(a, ["fx"]), V.fingerprint(b, ["fx"]), "只差数字的两条指纹一样")


func test_dupe_detected(t) -> void:
	var rows := {"x": {"fx": {"tags": "沿"}}, "y": {"fx": {"tags": "沿"}}}
	t.eq(V._dupes("f", rows, ["fx"]).size(), 1, "重复的抓得出来")
