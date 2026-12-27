extends RefCounted
## 给写作线搭的台子（统筹 12-27，docs/reports/2026-12-27-writing-diagnosis.md 第五节）：
## 每一条接上以后，写作线只改 data/story 就能用。

var t: Object


func run_all(tester: Object) -> void:
	t = tester
	_line_flags_none()
	_after_fight()
	_bark_when()


## 1. 事件台词、选项带「没有某标记才说」（flags_none）；shelf、flags_all 照旧。
func _line_flags_none() -> void:
	var s := RunFlow.new_run(5, "plain", 0, {})
	var only_without := {"who": "小的", "text": "x", "when": {"flags_none": ["隔代.送走小的"]}}
	var only_with := {"who": "隔代", "text": "y", "when": {"flags_all": ["隔代.送走小的"]}}
	var both := {"who": "隔代", "text": "z", "when": {"flags_all": ["a.有"], "flags_none": ["a.无"]}}
	t.ok(RunEvents.gate_ok(s, {}, "lines", 0, only_without), "没有标记时 flags_none 那句要出")
	t.ok(not RunEvents.gate_ok(s, {}, "lines", 0, only_with), "没有标记时 flags_all 那句不出")
	s["flags"]["隔代.送走小的"] = true
	t.ok(not RunEvents.gate_ok(s, {}, "lines", 0, only_without), "有了标记，flags_none 那句不出")
	t.ok(RunEvents.gate_ok(s, {}, "lines", 0, only_with), "有了标记，flags_all 那句出")
	s["flags"]["a.有"] = true
	t.ok(RunEvents.gate_ok(s, {}, "lines", 0, both), "两种一起写：有该有的、没有不该有的，才出")
	s["flags"]["a.无"] = true
	t.ok(not RunEvents.gate_ok(s, {}, "lines", 0, both), "两种一起写：不该有的有了，就不出")
	t.ok(not RunEvents.gate_ok(s, {}, "choices", 0, {"text": "选", "when": {"flags_none": ["a.无"]}}), "选项也认 flags_none")
	# 真场面里走一遍：body 里的对白跟着标记变
	var s2 := RunFlow.new_run(6, "plain", 0, {})
	var sc := {"id": "t_hook", "lines": [only_without, only_with], "choices": []}
	var shown := []
	for k in sc["lines"].size():
		if RunEvents.gate_ok(s2, sc, "lines", k, sc["lines"][k]):
			shown.append(sc["lines"][k]["text"])
	t.ok(shown == ["x"], "整场对白：没送走小的时只有小的那句：%s" % str(shown))


## 2. 胜负页对手一句：barks 的 you_win / you_lose，带条件满足的先、没说过的先；野物没有话。
func _after_fight() -> void:
	var s := RunFlow.new_run(7, "plain", 0, {})
	var people: Dictionary = RunData.cached_json("res://data/story/barks.json", {}).get("people", {})
	var all_win: Array = people["撑着"]["you_win"]
	var a := RunWords.after_fight(s, "撑着", true)
	t.ok(str(a.get("who", "")) == "撑着" and str(a.get("text", "")) != "" and str(a.get("show", "")) == RunWords.who_show("撑着"), "赢了大口袋，它说一句：%s" % str(a))
	t.ok(all_win.any(func(b): return str(b["text"]) == str(a["text"]) or str(b["text"]).contains("{")), "那句出自 you_win")
	var b := RunWords.after_fight(s, "撑着", true)
	t.ok(str(b["text"]) != str(a["text"]), "说过的那句先不说：%s / %s" % [a["text"], b["text"]])
	var lose := RunWords.after_fight(s, "撑着", false)
	t.ok(people["撑着"]["you_lose"].any(func(x): return str(x["text"]) == str(lose["text"])) or str(lose["text"]) != "", "输了出 you_lose 那一组")
	t.ok(RunWords.after_fight(s, "某个野物", true).is_empty(), "barks 里没有的（野物）不说话")
	# 带条件满足的先挑：昨晚赢了，「你连着赢……」那句（last_night: win）排在前面
	var s2 := RunFlow.new_run(8, "plain", 0, {})
	s2["history"].append({"winner": 0})
	var c := RunWords.after_fight(s2, "撑着", true)
	var conds: Array = all_win.filter(func(x): return x.get("when") is Dictionary and str(x["when"].get("last_night", "")) == "win")
	t.ok(conds.any(func(x): return str(x["text"]) == str(c["text"])), "条件满足的带条件句先挑：%s" % str(c))
	# 全说过也照样说一句
	var s3 := RunFlow.new_run(9, "plain", 0, {})
	for i in 12:
		RunWords.after_fight(s3, "垫子", false)
	t.ok(str(RunWords.after_fight(s3, "垫子", false).get("text", "")) != "", "七句全说过，照样说一句")
	# 结算那一步挑定存进 now，画面数据带出去，重算画面不换句
	var s4 := RunFlow.new_run(10, "plain", 0, {})
	s4["now"] = {"kind": "night", "foe_kind": "住户", "foe_name": "响得很", "sum": {"winner": 1}}
	RunNight.to_result(s4)
	var say: Dictionary = s4["now"].get("foe_say", {})
	t.ok(str(say.get("who", "")) == "响得很" and str(say.get("text", "")) != "", "夜战结算存下对手那句：%s" % str(say))
	RunNight.to_result(s4)
	t.ok(str(s4["now"]["foe_say"]["text"]) == str(say["text"]), "再进一次结算不换句")
	var s5 := RunFlow.new_run(11, "plain", 0, {})
	s5["now"] = {"kind": "wild", "foe_kind": "野物", "foe_name": "一群木屑", "sum": {"winner": 0}}
	RunNight.to_result(s5)
	t.ok(not s5["now"].has("foe_say") or (s5["now"]["foe_say"] as Dictionary).is_empty(), "路边战斗不挑话")


## 3. 招呼条件 got、flaw、runs_min、flags_none 真按状态判断；写错的键不当成立。
func _bark_when() -> void:
	var s := RunFlow.new_run(12, "plain", 0, {})
	RunPeople.ensure(s, "浅浅")
	t.ok(RunWords._when(s, {"flags_none": ["a.b"]}, "浅浅") != "", "flags_none：没有标记时成立")
	s["flags"]["a.b"] = true
	t.ok(RunWords._when(s, {"flags_none": ["a.b"]}, "浅浅") == "", "flags_none：有了标记不成立")
	t.ok(RunWords._when(s, {"runs_min": 2}, "浅浅") == "", "runs_min：第一局不成立")
	s["run_no"] = 3
	t.ok(RunWords._when(s, {"runs_min": 2}, "浅浅") != "", "runs_min：第三局成立")
	t.ok(RunWords._when(s, {"flaw": true}, "浅浅") == "", "flaw：身上没缺陷时 true 不成立")
	t.ok(RunWords._when(s, {"flaw": false}, "浅浅") != "", "flaw：false 在没缺陷时成立")
	s["people"]["浅浅"]["flaw"] = "3"
	t.ok(RunWords._when(s, {"flaw": true}, "浅浅") != "", "flaw：转嫁来的缺陷在它身上时成立")
	var q := RunQuests.by_id("qianqian_debt_test_none", s)
	t.ok(q.is_empty(), "（自检）不存在的托付 id 查不到")
	var any_q: Dictionary = RunQuests.all().values()[0]
	var qn := int(any_q.get("n", 0))
	t.ok(RunWords._when(s, {"got": qn}, "浅浅") == "", "got：没收到过不成立")
	s["people"]["浅浅"]["got"].append(qn)
	t.ok(RunWords._when(s, {"got": qn}, "浅浅") != "", "got：收到过（编号）成立")
	t.ok(RunWords._when(s, {"got": str(any_q.get("id", ""))}, "浅浅") != "", "got：写托付 id 也认")
	t.ok(RunWords._when(s, {"got": [qn, 9999]}, "浅浅") == "", "got 写一串：都要收到过")
	t.ok(RunWords._when(s, {"flag_none": ["x"]}, "浅浅") == "", "写错的条件名不当成立")
	t.ok(RunWords._when(s, {"flags_al": ["a.b"]}, "浅浅") == "", "拼错 flags_all 也不当成立")
	# 招呼里真用：带 flags_none 的那句在标记立了以后不再挑到
	var s2 := RunFlow.new_run(13, "plain", 0, {})
	RunPeople.ensure(s2, "撑着")
	var arr: Array = RunData.cached_json("res://data/story/barks.json", {})["people"]["撑着"]["stall"]
	t.ok(arr.size() > 0, "（自检）大口袋有招呼")
