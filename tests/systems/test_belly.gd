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
	t.refused(S.nest(H.hand(1, "gundan"), H.hand(2, "menkan")), "isn't smaller", "一样大的套不进")
	var eater := _eater()
	t.ok(eater != "", "数据里还有要用里面存东西的大件（一件都没有说明这条规则没人用了）")
	if eater != "":
		t.refused(S.nest(H.hand(1, eater), H.hand(2, "gundan")), "to save weight", "吞东西的肚子不套（%s）" % eater)
	t.refused(S.nest(H.hand(1, "shiniezi", 0, 1, {"quest": "man"}), H.hand(2, "gundan")), "inside", "托付占着")
	t.refused(S.nest(H.hand(1, "shiniezi"), H.hand(2, "gundan", 0, 0, {"lining": "c01"})), "has a part on it", "换过件的不套")
	t.refused(S.nest(H.hand(1, "shiniezi"), H.hand(2, "niwanzi", 0, 0, {"inner": H.hand(3, "gundan")})), "Only one can go", "只套一层")
	t.refused(S.nest(H.hand(1, "shiniezi"), H.hand(2, "luojingshi")), "wouldn't trigger", "不接雨的套进去白套")
	t.refused(S.take_out(H.hand(1, "shiniezi", 0, 1, {"quest": "man"})), "Bring it to its owner", "托付取不出")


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
	t.refused(S.accept_quest(nested, "man", 3), "inside", "套着东西不收托付")
	t.passed(S.accept_quest(nested, "youyudi", 3), "有余地：套着也收得下")
	var eater := _eater()
	if eater != "":
		t.refused(S.accept_quest(H.hand(1, eater), "man", 3), "to save weight", "吞东西的肚子不收托付（%s）" % eater)
	t.refused(S.accept_quest(H.hand(1, "gundan"), "meiyou", 3), "no such delivery", "不存在的托付")


func test_expire_sticks(t) -> void:
	var h: Dictionary = S.accept_quest(H.hand(1, "gundan"), "man", 3)["item"]
	var e := S.expire(h)
	t.passed(e, "late")
	t.eq(e["item"]["stuck"], true, "长死")
	t.refused(S.deliver(e["item"]), "late", "长死的交不出去")
	t.refused(S.merge(e["item"], H.hand(2, "gundan")), "late", "长死的不升档")
	t.refused(S.nest(H.hand(3, "shiniezi", 0, 1, {"stuck": true, "quest": "man"}), H.hand(2, "gundan")), "late", "长死的不再装")


func test_deliver_full_dents(t) -> void:
	var h := H.hand(1, "gundan", 0, 1, {"quest": "menkan", "dents": [{"id": "jian"}, {"id": "gai"}, {"id": "ji"}]})
	t.refused(S.deliver(h), "no room for another perk", "痕满要挑")
	var r := S.deliver(h, "gai")
	t.passed(r, "挤掉一道")
	t.eq(r["item"]["dents"].size(), 3, "还是三道")
	var s := S.deliver(h, "skip")
	t.eq(s["item"]["dents"].size(), 3, "不留新痕")


## 按数据找一件还会吞、存东西的大件（主效果用到里面的空间，两格以上）；物品改了不用改测试。没有返回空串。
func _eater() -> String:
	var OB := preload("res://src/systems/ops_belly.gd")
	var ids: Array = H.db()["items"].keys()
	ids.sort()
	for id in ids:
		var it: Dictionary = H.db()["items"][id]
		if int(it.get("cells", 1)) >= 2 and str(it.get("rain", "ring")) == "ring" and OB.uses_belly(H.hand(1, str(id)), H.db()):
			return str(id)
	return ""


## 委托「卡住的半句话」：装满先等着、正对面放块才触发。主效果另有条件放出来，普通的物品收得下（物品改了以后 267 件收不下）。
func test_held_quest_accepted(t) -> void:
	var n := 0
	var ids: Array = H.db()["items"].keys()
	for id in ids:
		if S.accept_quest(H.hand(1, str(id)), "banjuhua", 3)["ok"]:
			n += 1
	t.ok(n * 2 > ids.size(), "卡住的半句话：大多数物品收得下（%d / %d）" % [n, ids.size()])
	t.passed(S.accept_quest(H.hand(1, "menkan"), "banjuhua", 3), "捕鼠夹收得下卡住的半句话")
