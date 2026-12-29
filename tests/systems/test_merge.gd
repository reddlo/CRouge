extends RefCounted

const H := preload("res://tests/systems/h.gd")
const S := preload("res://src/systems/ops.gd")


func test_merge_basic(t) -> void:
	var r := S.merge(H.hand(1, "gundan", 0, 1), H.hand(2, "gundan", 0, 0))
	t.passed(r, "同名同档合")
	t.eq(r["item"]["tier"], 1, "合完高一档")
	t.eq(r["gone"], 2, "后一件没了")
	t.eq(r["item"]["uid"], 1, "前一件留下")


func test_merge_star_event(t) -> void:
	var id := H.star_item()
	var st := int(H.db()["items"][id]["star"]["tier"])
	var r := S.merge(H.hand(1, id, st - 1), H.hand(2, id, st - 1))
	t.eq(r["events"][0]["star"], true, "合到★那一档要报出来")
	t.eq(S.merge(H.hand(1, id, st), H.hand(2, id, st))["events"][0]["star"] if st < 3 else false, false, "过了★那一档不再报")


func test_merge_refusals(t) -> void:
	t.refused(S.merge(H.hand(1, "gundan"), H.hand(2, "menkan")), "the same item", "不同名")
	t.refused(S.merge(H.hand(1, "gundan", 0), H.hand(2, "gundan", 1)), "different levels", "不同档")
	t.refused(S.merge(H.hand(1, "gundan", 3), H.hand(2, "gundan", 3)), "top level", "到顶")
	t.refused(S.merge(H.hand(1, "gundan", 0, 1, {"stuck": true, "quest": "man"}), H.hand(2, "gundan")), "late", "长死的不升")
	t.refused(S.merge(H.hand(1, "gundan"), H.hand(1, "gundan")), "with itself", "自己合自己")


func test_merge_parts(t) -> void:
	var a := H.hand(1, "niwanzi", 0, 1, {"mouth": {"part": "k01"}})
	var b := H.hand(2, "niwanzi", 0, 0, {"lining": "c01"})
	var r := S.merge(a, b)
	t.passed(r, "零件在不同处，合在一起")
	t.eq(r["item"]["lining"], "c01", "b 的衬带过来")
	t.eq(r["item"]["mouth"], {"part": "k01"}, "a 的口留着")
	var c := H.hand(3, "niwanzi", 0, 0, {"mouth": {"part": "k02"}})
	t.refused(S.merge(a, c), "different triggers", "同一处不同零件不合")
	var d := H.hand(4, "niwanzi", 0, 0, {"bottom": {"part": "d01"}})
	t.refused(S.merge(a, d), "change both", "合完口底都是外来的不合")


func test_merge_dents_cap(t) -> void:
	var a := H.hand(1, "gundan", 0, 1, {"dents": [{"id": "jian"}, {"id": "yan"}]})
	var b := H.hand(2, "gundan", 0, 0, {"dents": [{"id": "yan"}, {"id": "gai"}, {"id": "ji"}]})
	t.refused(S.merge(a, b), "Pick 3", "超过三道要挑")
	var r := S.merge(a, b, ["jian", "gai", "ji"])
	t.passed(r, "挑了三道")
	t.eq(r["item"]["dents"].size(), 3, "留三道")
	var two := S.merge(H.hand(1, "gundan", 0, 1, {"dents": [{"id": "yan"}]}), H.hand(2, "gundan", 0, 0, {"dents": [{"id": "yan"}]}))
	t.eq(two["item"]["dents"].size(), 1, "同一道痕只留一道")


func test_merge_belly(t) -> void:
	var a := H.hand(1, "shiniezi", 0, 1, {"inner": H.hand(9, "gundan", 0, 0)})
	var b := H.hand(2, "shiniezi", 0, 0, {"quest": "man"})
	t.refused(S.merge(a, b), "Both have something", "两个肚子都有东西")
	var r := S.merge(H.hand(1, "shiniezi"), b)
	t.eq(r["item"]["quest"], "man", "托付跟到留下的那件")
	t.eq(r["events"][0]["quest_moved"], 2, "报出托付换了宿主")


func test_merge_fam_size_handle(t) -> void:
	var opts := {"merge_fam_size": true}
	t.passed(S.merge(H.hand(1, "gundan"), H.hand(2, "menkan"), [], {}, opts), "夹提：同族同格数也能合")
	t.refused(S.merge(H.hand(1, "gundan"), H.hand(2, "niwanzi"), [], {}, opts), "the same item", "夹提：格数不同不合")
