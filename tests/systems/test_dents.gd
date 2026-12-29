extends RefCounted

const H := preload("res://tests/systems/h.gd")
const S := preload("res://src/systems/ops.gd")
const A := preload("res://src/systems/assemble.gd")


func test_add_dent(t) -> void:
	var r := S.add_dent(H.hand(1, "gundan"), {"id": "jian"})
	t.passed(r, "加一道")
	t.refused(S.add_dent(r["item"], {"id": "jian"}), "already has this perk", "同一道不加两次")
	t.refused(S.add_dent(H.hand(1, "gundan"), {"id": "meiyou"}), "no such perk", "不存在的痕")


func test_after_loss_kinds(t) -> void:
	var shelf := [H.hand(1, "gundan", 0, 1), H.hand(2, "niwanzi", 0, 2), H.hand(3, "menkan", 0, 0)]
	var a := S.after_loss(shelf, {"cause": "数满", "rang": [1, 2]})
	t.eq(a["shelf"][1]["dents"][0]["id"], "aishu", "被数满：最外那件挨数")
	var b := S.after_loss(shelf, {"cause": "雨停", "rang": [2]})
	t.eq(b["shelf"][1]["dents"][0]["id"], "duban", "雨停读板：读板")
	var c := S.after_loss(shelf, {"cause": "数满", "rang": [1]})
	t.eq(c["shelf"][1]["dents"][0]["id"], "men", "一声没响：闷")
	t.eq(c["shelf"][2]["dents"].size(), 0, "背囊里的不挨")
	var d := S.after_loss(shelf, {"cause": "数满", "rang": []}, {}, {"pick_uid": 1})
	t.eq(d["shelf"][0]["dents"][0]["id"], "men", "钉提：自己挑落在谁身上")


func test_after_night_bonds(t) -> void:
	var shelf := [H.hand(1, "gundan", 0, 1), H.hand(2, "menkan", 0, 2), H.hand(3, "madai", 0, 3), H.hand(4, "shiniezi", 0, 6)]
	var s := shelf
	for i in range(3):
		s = S.after_night(s)["shelf"]
	t.eq(s[0]["nights"], 3, "过了三晚")
	t.eq(s[0]["beside"]["2"], 3, "1 和 2 挨了三晚")
	t.eq(s[0]["dents"].size(), 0, "不再自动结痕")
	t.eq(S.bond_options(s).size(), 2, "两对可以认熟，隔一格的不算")
	var r := S.after_night(s, {}, {"bond": [1, 2]})
	t.eq(r["shelf"][0]["dents"][0], {"id": "shu", "with": "menkan"}, "同族：熟")
	var r2 := S.after_night(r["shelf"], {}, {"bond": [2, 3]})
	var kinds := {}
	for d in r2["shelf"][1]["dents"]:
		kinds[d["id"]] = d["with"]
	t.eq(kinds.get("rang", ""), "madai", "一大一小：让")
	t.eq(r2["shelf"][1]["dents"].size(), 2, "捕鼠夹一道熟一道让")
	var r3 := S.after_night(r2["shelf"], {}, {"bond": [1, 4]})
	t.eq(r3["events"][0]["k"], "认不了熟", "没挨着的认不了")


func test_bond_effects(t) -> void:
	var a := H.hand(1, "gundan", 0, 1, {"dents": [{"id": "shu", "with": "menkan"}]})
	var b := H.hand(2, "menkan", 0, 2)
	t.eq(A.item(a, {"shelf": [a, b]}).get("speed", 0), 12, "熟：挨着快一点")
	var apart := a.duplicate(true)
	apart["cell"] = 5
	t.eq(A.item(apart, {"shelf": [apart, b]}).get("speed", 0), 0, "分开就不快")
	var n := H.hand(1, "gundan", 0, 5, {"dents": [{"id": "nian", "with": "saozhou"}]})
	var bi := A.item(n, {"shelf": [n]})
	var acts: Array = bi["def"]["abil"][0]["do"]
	t.eq(acts[acts.size() - 1]["a"], "push", "念：分开后带着扫帚的推")
	t.eq(acts[acts.size() - 1]["share"], 20, "两成力")


func test_loss_dent_effect(t) -> void:
	var h := H.hand(1, "gundan", 0, 1, {"dents": [{"id": "aishu"}]})
	var bi := A.item(h)
	var last: Dictionary = bi["def"]["abil"][bi["def"]["abil"].size() - 1]
	t.eq(last["on"], "call_opp", "挨数：数到第二声时")
	t.eq(last["do"][0]["share"], 60, "照自己的样子，六成")
