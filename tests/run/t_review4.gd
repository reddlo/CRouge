extends RefCounted
## 第四轮代码审查（docs/reports/2026-12-27-code-review-4.md）归骨架的几条。run_tests.gd 的 t_review4 调 run_all。

var t: Object
var _ids: Array = []


func run_all(tester: Object) -> void:
	t = tester
	for f in get_method_list().map(func(m): return str(m["name"])).filter(func(n): return n.begins_with("r_")):
		call(f)


func ok(cond: bool, what: String) -> void:
	t.ok(cond, "审查四 " + what)


func _state(sc: Dictionary, k: int) -> Dictionary:
	var s := RunFlow.new_run(500 + k, "plain", 0, {"runs": 6, "past": [{"id": "p", "run": 2, "by_day": {"3": {"items": [{"id": "gundan", "tier": 0, "cell": 1}]}}, "swallowed": {"id": "gundan", "tier": 0}, "quest_to": "撑着", "quest_dent": "jian", "lost_night": 2, "lost_to": "晒两天"}]})
	var d: Variant = sc.get("when", {}).get("day", [3, 7])
	var day := clampi(int(d[0]) if d is Array else 4, 2, 8)
	while int(s["day"]) < day:
		RunFlow.start_day(s)
	s["shelf"] = []
	s["bag"] = []
	s["quests"] = []
	if _ids.is_empty():
		_ids = RunData.items().keys()
		_ids.sort()
	for j in 4:
		RunShelf.place_new(s, RunShelf.new_item(s, str(_ids[(k * 37 + j * 53) % _ids.size()]), (k + j) % 3))
	s["money"] = 30
	s["phase"] = "event"
	s["step"] = 1
	return s


## 从这一步起随便选，几步之内要能离开事件；卡在没得挑、退不出去的挑选页算卡死。
func _walk_out(s: Dictionary) -> String:
	for step in 12:
		var ph := str(s["phase"])
		if ph != "event" and ph != "pick":
			return ""
		var v := RunFlow.view(s)
		var r: Dictionary = {}
		if ph == "pick":
			if v["body"]["options"].is_empty():
				if not v["can"].has("leave"):
					return "挑一件没得挑也退不出去"
				r = RunFlow.act(s, {"do": "leave"})
			else:
				r = RunFlow.act(s, {"do": "pick", "i": 0})
		elif v["can"].has("next"):
			r = RunFlow.act(s, {"do": "next"})
		else:
			var oks: Array = v["body"]["choices"].filter(func(c): return bool(c["ok"]))
			if oks.is_empty():
				return "一个选项都选不了"
			r = RunFlow.act(s, {"do": "choose", "i": int(oks[-1]["i"])})
		if not r["ok"]:
			return "亮着却做不了：%s" % r["error"]
		s = r["state"]
	return "走了 12 步还在事件里"


## 1. 全部场面在「架子空、背包空、都套进去了、卖掉绑定那件」四种情形下都走得出去；每个亮着的选项都试。
func r_all_scenes_walk_out() -> void:
	var bad: Array = []
	var tried := 0
	for sc in RunData.get_all()["scenes"]:
		if str(sc["id"]).begins_with("ending_"):
			continue
		for how in ["架子空", "背包空", "都套进去", "卖掉绑定那件"]:
			var s := _state(sc, tried)
			RunEvents.start_scene(s, sc)
			if s["now"]["bind"].has("_fail"):
				continue
			# 场面开了以后再在事件里整理（审查四 1：先整理再选）
			match how:
				"架子空":
					for h in s["shelf"].duplicate():
						var rb := RunFlow.act(s, {"do": "bag", "uid": int(h["uid"])})
						if rb["ok"]:
							s = rb["state"]
				"背包空":
					for h in s["shelf"] + s["bag"]:
						var rs := RunFlow.act(s, {"do": "sell", "uid": int(h["uid"])})
						if rs["ok"]:
							s = rs["state"]
				"都套进去":
					for h in s["shelf"].duplicate():
						for h2 in s["shelf"]:
							if h2["uid"] == h["uid"]:
								continue
							var rn := RunFlow.act(s, {"do": "nest", "uid": int(h["uid"]), "into": int(h2["uid"])})
							if rn["ok"]:
								s = rn["state"]
								break
				"卖掉绑定那件":
					for k in s["now"]["bind"]:
						var u: Variant = s["now"]["bind"][k]
						if not str(k).contains(".") and (u is int or u is float) and int(u) > 0:
							var r0 := RunFlow.act(s, {"do": "sell", "uid": int(u)})
							if r0["ok"]:
								s = r0["state"]
			tried += 1
			var v := RunFlow.view(s)
			for c in v["body"]["choices"]:
				if not bool(c["ok"]):
					continue
				var r := RunFlow.act(s, {"do": "choose", "i": int(c["i"])})
				var why: String = "亮着却选不了：%s" % r["error"] if not r["ok"] else _walk_out(r["state"])
				if why != "":
					bad.append("%s（%s）第 %d 项：%s" % [sc["id"], how, int(c["i"]), why])
			if v["body"]["choices"].filter(func(c): return bool(c["ok"])).is_empty() and not v["can"].has("next"):
				bad.append("%s（%s）：一个选项都选不了" % [sc["id"], how])
	ok(bad.is_empty() and tried > 300, "全部场面四种情形都走得出去（试了 %d 次）%s" % [tried, str(bad.slice(0, 8))])


## 1. 旧存档停在空的挑选页（skip=false）：能点「算了」，回到选项页接着选；没得挑的选项压暗写缺什么。
func r_stuck_save_back() -> void:
	var sc: Dictionary = RunScenesData.by_id("zhanguang_soft")
	var s := _state(sc, 3)
	s["shelf"] = []
	s["bag"] = []
	RunShelf.place_new(s, RunShelf.new_item(s, "fengnitan", 0))
	RunEvents.start_scene(s, sc)
	var now: Dictionary = s["now"]
	now["chosen"] = true
	s["phase"] = "pick"
	s["now"] = {"kind": "pick", "ask": "挑一件", "pick_kind": "item", "options": [], "skip": false, "then": {"do": "bind", "var": "s", "choice": 0}, "scene_now": now, "after": []}
	var v := RunFlow.view(s)
	ok(v["can"].has("leave") and bool(v["body"]["skip"]), "空挑选页能退")
	var r := RunFlow.act(s, {"do": "leave"})
	ok(r["ok"] and str(r["state"]["phase"]) == "event" and not RunFlow.view(r["state"])["body"]["choices"].is_empty(), "退回到选项页")
	var s2: Dictionary = r["state"]
	for h in s2["shelf"].duplicate():
		s2 = RunFlow.act(s2, {"do": "sell", "uid": int(h["uid"])})["state"]
	var dim: Array = RunFlow.view(s2)["body"]["choices"].filter(func(c): return str(c["why"]).begins_with("You have no"))
	ok(not dim.is_empty() and not bool(dim[0]["ok"]), "没得挑的选项压暗、写缺什么：%s" % str(dim.map(func(c): return c["why"])))


## 2. 交货页里拿另一件同样的放到装着委托的那件上合成，再交：按委托找到合成出来的那件，交得成。
func r_deliver_after_merge() -> void:
	var s := RunFlow.new_run(905, "plain", 0, {"runs": 6})
	while int(s["day"]) < 5:
		RunFlow.start_day(s)
	s["shelf"] = []
	s["bag"] = []
	s["quests"] = []
	var a := RunShelf.new_item(s, "dadutan", 0)
	RunShelf.place_new(s, a)
	var b := RunShelf.new_item(s, "dadutan", 0)
	RunShelf.place_new(s, b)
	var q := RunQuests.by_id("changding", s)
	ok(RunVerbs.quest_in(s, int(b["uid"]), int(q["no"])) == "", "收下委托")
	s["phase"] = "event"
	RunEvents.start_delivery(s, int(b["uid"]), "changding")
	var r := RunFlow.act(s, {"do": "merge", "a": int(a["uid"]), "b": int(b["uid"]), "dents": []})
	ok(r["ok"], "交货页里合成 %s" % r["error"])
	var t: Dictionary = r["state"]
	ok(str(RunFlow.view(t)["body"]["choices"][0]["text"]) != "", "合成以后选项的字不空")
	var r2 := RunFlow.act(t, {"do": "choose", "i": 0})
	ok(r2["ok"] and int(r2["state"].get("delivered", 0)) == 1 and r2["state"]["quests"].is_empty(), "合成以后交得成")


## 4. 选项小字坏处一定写：「一包长钉」收下写送到以后第八晚钉子多 4 根，不再另写已经算在报酬里的钱。
func r_marks_losses() -> void:
	var s := RunFlow.new_run(71, "plain", 0, {"runs": 2})
	var sc: Dictionary = RunScenesData.by_id("fengkou_bundle")
	var m: Array = RunMarks.of_choice(s, sc["choices"][0]["now"], {}, sc["choices"][0]["later"])
	ok(m.any(func(x): return str(x).begins_with("-After you deliver it") and str(x).contains("4 more nails")), "收下写钉子多 4 根：%s" % str(m))
	ok(not m.any(func(x): return str(x).contains("Get 14 coins")), "已经算在报酬里的钱不再写：%s" % str(m))
	var m2: Array = RunMarks.of_choice(s, sc["choices"][2]["now"], {}, sc["choices"][2]["later"])
	ok(m2.any(func(x): return str(x).contains("2 more nails")), "绕开走写钉子多 2 根：%s" % str(m2))
	var many: Array = RunMarks.of_choice(s, [{"money": 5}, {"gain_item": {}}, {"money": -3}, {"switch": {"who": "all", "key": "nails", "v": 1, "span": "run"}}], {})
	# 盲评 12-27：坏处占满两句也要留一句好处（给东西却没写算错）
	ok(many.has("-Pay 3 coins") and str(many).contains("nail") and many.has("+Get 5 coins") and str(many[0]).begins_with("+"), "好的在前、坏的照写（统筹 12-27）：%s" % str(many))


## 10. 「明天起，对方装水都快一点」真生效：只拨对方那一边。
func r_foe_call_ticks() -> void:
	var s := RunFlow.new_run(81, "plain", 0, {"runs": 2})
	s["switches"].append({"who": "foe", "key": "call_ticks", "v": 9, "span": "run", "day": 1})
	var fs := RunFoes.foe_side(s, s["tonight"])
	var ms := RunFoes.my_side(s)
	ok(int(fs.get("call_ticks", 0)) == 9 and int(ms.get("call_ticks", 0)) == 0 and int(RunFoes.opts(s, true).get("call_ticks", 10)) == 10, "只有对方每桶 9 拍：%s / %s" % [fs.get("call_ticks"), ms.get("call_ticks")])


## 12. 选项字里要填的那件没绑上（没有过期的委托）：不出这一项，不留空白的灰按钮。
func r_optional_bind_hidden() -> void:
	var sc: Dictionary = RunScenesData.by_id("fengkou_terms_late")
	var s := _state(sc, 5)
	RunEvents.start_scene(s, sc)
	var cs: Array = RunFlow.view(s)["body"]["choices"]
	ok(not cs.is_empty() and cs.all(func(c): return str(c["text"]).strip_edges() != "" and not str(c["text"]).contains("{")), "没有空白选项：%s" % str(cs.map(func(c): return c["text"])))


## 17 和路边战斗的 weight：得到物品写「N 级」；路边战斗页每个选项带 weight。
func r_words_weight() -> void:
	var s := RunFlow.new_run(91, "plain", 0, {"runs": 2})
	s["day"] = 4
	RunGain.gain(s, {"id": "gundan", "tier": 1})
	ok(s["notes"].any(func(n): return str(n).begins_with("Got a level 2")), "得到物品写几级：%s" % str(s["notes"]))
	var o := RunMap._wild(s)
	o["i"] = 0
	s["phase"] = "wild"
	s["now"] = {"kind": "wild", "options": [o], "after": []}
	var b: Dictionary = RunFlow.view(s)["body"]
	ok(["Easy", "Normal", "Hard", ""].has(str(b["options"][0].get("weight", "x"))) and b["options"][0].has("weight"), "路边战斗页带 weight：%s" % str(b["options"][0].get("weight", "")))
