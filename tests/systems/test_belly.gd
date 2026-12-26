extends RefCounted

const H := preload("res://tests/systems/h.gd")
const S := preload("res://src/systems/ops.gd")


func test_nest_and_take_out(t) -> void:
	var r := S.nest(H.hand(1, "shiniezi", 0, 1), H.hand(2, "gundan", 1, 4))
	t.passed(r, "小的套进大的")
	t.eq(r["item"]["inner"]["uid"], 2, "肚里是它")
	t.eq(r["item"]["inner"]["cell"], 0, "套着的不占格")
	var o := S.take_out(r["item"])
	t.passed(o, "取出")
	t.eq(o["out"]["uid"], 2, "取出来的是它")
	t.eq(o["item"]["inner"], null, "肚子空了")


func test_nest_refusals(t) -> void:
	t.refused(S.nest(H.hand(1, "gundan"), H.hand(2, "menkan")), "不比", "一样大的套不进")
	t.refused(S.nest(H.hand(1, "madai"), H.hand(2, "gundan")), "要存东西", "吞东西的肚子不套")
	t.refused(S.nest(H.hand(1, "shiniezi", 0, 1, {"quest": "man"}), H.hand(2, "gundan")), "装着", "托付占着")
	t.refused(S.nest(H.hand(1, "shiniezi"), H.hand(2, "gundan", 0, 0, {"lining": "c01"})), "装过配件", "换过件的不套")
	t.refused(S.nest(H.hand(1, "shiniezi"), H.hand(2, "niwanzi", 0, 0, {"inner": H.hand(3, "gundan")})), "一层", "只套一层")
	t.refused(S.nest(H.hand(1, "shiniezi"), H.hand(2, "luojingshi")), "也不会触发", "不接雨的套进去白套")
	t.refused(S.take_out(H.hand(1, "shiniezi", 0, 1, {"quest": "man"})), "只能交", "托付取不出")


func test_quest_flow(t) -> void:
	var r := S.accept_quest(H.hand(1, "niwanzi"), "menkan", 3)
	t.passed(r, "收托付")
	t.eq(r["events"][0]["due"], 7, "第 3 天收，四天内交，最迟第 7 天")
	var d := S.deliver(r["item"])
	t.passed(d, "交货")
	t.eq(d["item"]["quest"], "", "肚子空了")
	t.eq(d["item"]["dents"][0]["id"], "yan", "留下沿")


func test_quest_refusals(t) -> void:
	var nested: Dictionary = S.nest(H.hand(1, "shiniezi"), H.hand(2, "gundan"))["item"]
	t.refused(S.accept_quest(nested, "man", 3), "装着", "套着东西不收托付")
	t.passed(S.accept_quest(nested, "youyudi", 3), "有余地：套着也收得下")
	t.refused(S.accept_quest(H.hand(1, "madai"), "man", 3), "要存东西", "吞东西的肚子不收托付")
	t.refused(S.accept_quest(H.hand(1, "gundan"), "meiyou", 3), "没有这个委托", "不存在的托付")


func test_expire_sticks(t) -> void:
	var h: Dictionary = S.accept_quest(H.hand(1, "gundan"), "man", 3)["item"]
	var e := S.expire(h)
	t.passed(e, "过期")
	t.eq(e["item"]["stuck"], true, "长死")
	t.refused(S.deliver(e["item"]), "过期", "长死的交不出去")
	t.refused(S.merge(e["item"], H.hand(2, "gundan")), "过期", "长死的不升档")
	t.refused(S.nest(H.hand(3, "shiniezi", 0, 1, {"stuck": true, "quest": "man"}), H.hand(2, "gundan")), "过期", "长死的不再装")


func test_deliver_full_dents(t) -> void:
	var h := H.hand(1, "gundan", 0, 1, {"quest": "menkan", "dents": [{"id": "jian"}, {"id": "gai"}, {"id": "ji"}]})
	t.refused(S.deliver(h), "痕满了", "痕满要挑")
	var r := S.deliver(h, "gai")
	t.passed(r, "挤掉一道")
	t.eq(r["item"]["dents"].size(), 3, "还是三道")
	var s := S.deliver(h, "skip")
	t.eq(s["item"]["dents"].size(), 3, "不留新痕")
