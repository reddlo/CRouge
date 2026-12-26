extends RefCounted
## 第三轮试玩（docs/design/14-playtest3.md）归骨架和系统的几条。run_tests.gd 的 t_playtest3 调 run_all。

var t: Object


func run_all(tester: Object) -> void:
	t = tester
	for f in get_method_list().map(func(m): return str(m["name"])).filter(func(n): return n.begins_with("p_")):
		call(f)


func ok(cond: bool, what: String) -> void:
	t.ok(cond, "试玩三 " + what)


func first(day: int, seed: int = 5) -> Dictionary:
	var s := RunFlow.new_run(seed, "plain", 0, {})
	s["day"] = day
	return s


## 第三节：合档第二天、肚子（套和托付）第三天、板材第四天、衬第五天；没开的写「第几天开」。
func p_teach_days() -> void:
	ok(RunRules.FIRST_RUN_DAY == {"merge": 2, "nest": 3, "quest": 3, "plank": 4, "lining": 5}, "第一局放开的次序")
	var s := first(2)
	var v := RunFlow.view(s)
	ok(str(v["top"]["opens"].get("nest", "")) == "第三天开" and not v["top"]["opens"].has("merge"), "第二天 top.opens 写肚子第三天开 %s" % str(v["top"]["opens"]))
	var cards: Array = v["shelf"]["items"]
	ok(not cards.is_empty() and str(cards[0].get("belly_lock", "")) == "第三天开", "第二天 卡上肚子那格写第三天开")
	var host := RunShelf.new_item(s, "hulupiao", 0)
	RunShelf.place_new(s, host)
	var g: Dictionary = s["shelf"][0]
	var r := RunFlow.act(s, {"do": "nest", "uid": int(g["uid"]), "into": int(host["uid"])})
	ok(not r["ok"] and str(r["error"]) == "第三天开", "第二天 拖进肚里报第三天开（%s）" % str(r["error"]))
	var s1 := first(1)
	ok(str(RunFlow.view(s1)["top"]["opens"].get("merge", "")) == "第二天开", "第一天 合档写第二天开")
	var s3 := first(3)
	var v3 := RunFlow.view(s3)
	ok(not v3["top"]["opens"].has("nest") and v3["shelf"]["items"][0].get("belly_lock") == null, "第三天 肚子开了，不再写")
	ok(RunFlow.view(RunFlow.new_run(6, "plain", 0, {"runs": 1}))["top"]["opens"].is_empty(), "第二局起 top.opens 空")
