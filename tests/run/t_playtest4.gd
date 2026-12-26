extends RefCounted
## 第四轮试玩（docs/design/17-playtest4.md）归骨架和系统的几条。run_tests.gd 的 t_playtest4 调 run_all。

var t: Object


func run_all(tester: Object) -> void:
	t = tester
	for f in get_method_list().map(func(m): return str(m["name"])).filter(func(n): return n.begins_with("p_")):
		call(f)


func ok(cond: bool, what: String) -> void:
	t.ok(cond, "试玩四 " + what)


## 1. 第 1 步就看得到今晚的对手：名字、招、整排架子，和战前页同一份；第 8 天照样。
func p_foe_from_step1() -> void:
	for day in [1, 3, 8]:
		var s := RunFlow.new_run(11 + day, "plain", 0, {"runs": 2})
		while int(s["day"]) < day:
			RunFlow.start_day(s)
		var top: Dictionary = RunFlow.view(s)["top"]
		var tn: Dictionary = top["tonight"]
		ok(str(tn.get("name", "")) != "" and not tn.get("shelf", []).is_empty() and tn.has("trick") and tn.has("live"), "第 %d 天第 1 步就有名字和整排架子 %s" % [day, str(tn.get("name", ""))])
		RunNight.enter_rack(s)
		var rb: Dictionary = RunFlow.view(s)["body"]
		var ids := func(cs: Array) -> Array: return cs.map(func(c): return [c["id"], c["tier"], c["cell"]])
		ok(ids.call(rb["foe"]["shelf"]) == ids.call(tn["shelf"]) and str(rb["foe"]["name"]) == str(tn["name"]) and str(rb["foe"]["trick"]) == str(tn["trick"]), "第 %d 天白天看到的和战前页同一份" % day)


## 2. 战前页写今晚要比对方重多少才能装水。
func p_need_diff() -> void:
	var s := RunFlow.new_run(21, "plain", 0, {"runs": 2})
	s["day"] = 4
	s["tonight"] = RunFoes.tonight(s)
	RunNight.enter_rack(s)
	var b: Dictionary = RunFlow.view(s)["body"]
	var line := int(RunFoes.opts(s, true)["line"])
	ok(int(b["need_diff"]) == line and line > 0, "need_diff 是当晚的离水线 %d" % line)
	ok(str(b["need_text"]) == "今晚要比对方重 %d 才能装水，水位上涨后会变少" % line, "need_text 现成的话")


## 3. 委托：背包里的也能交（事件里「交给某某」不再说架上没有合适的）；期限写「明晚前送到」；交货页「先不交」写清楚。
func p_quest_bag() -> void:
	var s := RunFlow.new_run(31, "plain", 0, {"runs": 2})
	s["day"] = 3
	var h := RunShelf.new_item(s, "dadutan", 0)
	RunShelf.place_new(s, h)
	var q := RunQuests.by_id("changding", s)
	ok(RunVerbs.quest_in(s, int(h["uid"]), int(q["no"])) == "", "收下一包长钉")
	RunShelf.to_bag(s, int(h["uid"]))
	ok(RunVerbs._need_one(s, "has", {"quest": "changding"}, {}) == "", "带委托的那件在背包里，need has 也认")
	var sc := {"id": "t", "bind": {"x": {"pick": "first", "from": "shelf", "filter": {"quest": "changding"}}}, "choices": []}
	ok(int(RunScenesData.bind(s, sc).get("x", 0)) == int(h["uid"]), "找带委托的那件时背包里的也绑得上")
	s["quests"][-1]["due"] = 4
	var v := RunFlow.view(s)
	ok(str(v["quests"][0]["due_text"]) == "明晚前送到" and str(v["quests"][0]["gain_text"]).begins_with("送到后得"), "期限和报酬写成人话 %s / %s" % [v["quests"][0]["due_text"], v["quests"][0]["gain_text"]])
	s["phase"] = "event"
	RunEvents.start_delivery(s, int(h["uid"]), "changding")
	var b := RunEvents.body(s)
	ok(b["choices"].any(func(c): return str(c["text"]) == "先不交，以后再送" and c["marks"] == ["（委托留在你这儿）"]), "交货页「先不交」写清楚")
	var r := RunFlow.act(s, {"do": "choose", "i": 0})
	ok(r["ok"] and r["state"]["quests"].is_empty(), "背包里的委托交得掉")
