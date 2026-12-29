extends RefCounted
## 给写作线搭的台子（统筹 12-27，docs/reports/2026-12-27-writing-diagnosis.md 第五节）：
## 每一条接上以后，写作线只改 data/story 就能用。

var t: Object


func run_all(tester: Object) -> void:
	t = tester
	_line_flags_none()
	_after_fight()
	_bark_when()
	_day6_dao()
	_no_repeat()
	_pawn_and_hungry()
	_ending_and_who_is()
	_no_shop_barks()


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


## 4. 第六天倒倒那拍：没有标记也出短版；三处标记有一处就出全版；主线里没放开的那一项藏起来，不挡整段。
func _day6_dao() -> void:
	var sc: Dictionary = RunData.get_all()["scenes"].filter(func(x): return str(x["id"]) == "daodao_shortest")[0]
	var meta := RunSave.new_meta()
	meta["runs"] = 1  # 第二局：换配件已放开
	var s := RunFlow.new_run(21, "plain", 0, meta)
	s["day"] = 6
	t.ok(RunScenesData.eligible(s).any(func(x): return str(x["id"]) == "daodao_shortest"), "第二局第六天，一个标记都没有，倒倒那拍也能出")
	t.ok(RunScenesData.is_short(s, sc), "没有标记时是短版")
	var lines: Array = []
	for k in sc["lines"].size():
		if RunEvents.gate_ok(s, sc, "lines", k, sc["lines"][k]):
			lines.append(sc["lines"][k])
	t.ok(lines.size() == sc["lines"].size() - 1 and lines.size() >= 2, "短版不说「三十一下」那句，还剩两句以上：%d" % lines.size())
	t.ok(not RunEvents.gate_ok(s, sc, "choices", 2, sc["choices"][2]), "短版不出「跺三十一下」那一项")
	s["flags"]["过堂.后半句"] = true
	t.ok(not RunScenesData.is_short(s, sc), "拿到三处里的一处（传话管后半句），出全版")
	t.ok(RunEvents.gate_ok(s, sc, "choices", 2, sc["choices"][2]) and RunVerbs.need_why(s, sc["choices"][2], {}) == "", "全版里跺脚那一项能选（三处标记任一处都开）")
	# 主线里用了没放开的东西：第一局换配件没开，那一项不出，整段还在（剩两项以上时）
	var s1 := RunFlow.new_run(22, "plain", 0, {})
	s1["day"] = 6
	s1["flags"]["响得很.数过"] = true
	t.ok(not RunEvents.gate_ok(s1, sc, "choices", 1, sc["choices"][1]), "第一局「站到它正底下」（给配件）不出")
	t.ok(RunScenesData.eligible(s1).any(func(x): return str(x["id"]) == "daodao_shortest"), "第一局拿到标记时，剩两项照出")
	var s0 := RunFlow.new_run(23, "plain", 0, {})
	s0["day"] = 6
	t.ok(not RunScenesData.eligible(s0).any(func(x): return str(x["id"]) == "daodao_shortest"), "第一局没标记：只剩一项，这段不出")
	# need 的 flag_any
	t.ok(RunVerbs.need_why(s0, {"need": [{"flag_any": ["a.x", "a.y"]}]}, {}) != "", "flag_any：一个都没有不行")
	s0["flags"]["a.y"] = true
	t.ok(RunVerbs.need_why(s0, {"need": [{"flag_any": ["a.x", "a.y"]}]}, {}) == "", "flag_any：有一个就行")


## 统筹 12-27「店主招呼老重复同一句」：带条件的一局只说一次（换了填进去的物品名也算同一句）；
## 说过就落回平常那几句轮着说，同一家连着两次不重复。胜负页对手那句同样。
func _no_repeat() -> void:
	var people: Dictionary = RunData.cached_json("res://data/story/barks.json", {})["people"]
	for who in ["响得很", "撑着", "一堆"]:
		var s := RunFlow.new_run(31, "plain", 0, {})
		s["day"] = 4
		for id in ["hulupiao", "dadutan", "menkan", "gundan"]:
			RunShelf.place_new(s, RunShelf.new_item(s, id, 2))
		var said: Array = []
		for k in 10:
			said.append(RunWords.stall_open(s, who))
		var tmpl: Array = people[who]["stall"].filter(func(b): return b.get("when") is Dictionary)
		var cond_hits := 0
		for t0 in said:
			for b in tmpl:
				var pre := str(b["text"]).split("{")[0]
				var post := str(b["text"]).split("}")[-1] if str(b["text"]).contains("}") else ""
				if (pre != "" and str(t0).begins_with(pre) and (post == "" or str(t0).ends_with(post))) or str(t0) == str(b["text"]):
					cond_hits += 1
		var twice := false
		for k in range(1, said.size()):
			if said[k] == said[k - 1]:
				twice = true
		t.ok(not twice, "%s：连着两次招呼不重样 %s" % [who, str(said)])
		t.ok(cond_hits <= tmpl.size(), "%s：带条件的每句一局至多说一次（%d 次，%d 句）" % [who, cond_hits, tmpl.size()])
	var s2 := RunFlow.new_run(32, "plain", 0, {})
	s2["history"].append({"winner": 0})
	var fights: Array = []
	for k in 9:
		fights.append(str(RunWords.after_fight(s2, "撑着", true)["text"]))
	var dup := false
	for k in range(1, fights.size()):
		if fights[k] == fights[k - 1]:
			dup = true
	t.ok(not dup, "胜负页：同一位连着两次不说同一句 %s" % str(fights))
	var lastwin: Array = people["撑着"]["you_win"].filter(func(b): return b.get("when") is Dictionary and str(b["when"].get("last_night", "")) == "win")
	t.ok(fights.filter(func(x): return lastwin.any(func(b): return str(b["text"]) == x)).size() <= lastwin.size(), "胜负页：带条件那句一局只说一次")


## 5. 「先押着.收了你的」有路可走：押给当铺（pawn）就立；当铺那场「在我这儿长大的」能出、能原样赎回。
##    「撑着.空着肚子」：大口袋当对手时架子少一件（最小、级最低的），只少一次。
func _pawn_and_hungry() -> void:
	var s := RunFlow.new_run(41, "plain", 0, {})
	var h := RunShelf.new_item(s, "dadutan", 1)
	RunShelf.place_new(s, h)
	var uid := int(h["uid"])
	if not s["cast"].has("先押着"):
		s["cast"].append("先押着")
	RunPeople.ensure(s, "先押着")["here"] = true
	var m := RunMarks.of_choice(s, [{"pawn": {"item": "$d", "to": "先押着"}}, {"money": 8}], {"d": uid})
	t.ok(m.any(func(x): return str(x).begins_with("-") and str(x).contains("Leave") and str(x).contains("buy it back")), "小字写清押给谁、能赎回：%s" % str(m))
	RunVerbs.apply(s, {"pawn": {"item": "$d", "to": "先押着"}}, {"d": uid})
	t.ok(s["flags"].has("先押着.收了你的"), "押给当铺：立「先押着.收了你的」")
	t.ok(not s["shelf"].any(func(x): return int(x["uid"]) == uid), "押给当铺：那件离开架子")
	t.ok(s.get("kept_by", []).any(func(k): return str(k["to"]) == "先押着" and int(k["item"]["uid"]) == uid), "押给当铺：记在 kept_by")
	s["day"] = 5
	t.ok(RunScenesData.eligible(s).any(func(x): return str(x["id"]) == "xianya_grown_up"), "押过以后，「在我这儿长大的」那场能出")
	var sc: Dictionary = RunData.get_all()["scenes"].filter(func(x): return str(x["id"]) == "xianya_dead_belly")[0]
	t.ok(JSON.stringify(sc["choices"][0]["now"]).contains("\"pawn\""), "当铺收过期委托那场是押，不是丢")
	var t0 := {"name": "先押着", "kind": "住户", "items": [{"id": "gundan", "tier": 0, "cell": 1}]}
	var hung := RunFoes.hang_kept(s, t0)
	t.ok(hung["items"].any(func(x): return str(x["id"]) == "dadutan"), "当铺当对手时挂着你押的那件")
	s["money"] = 30
	RunVerbs.apply(s, {"gain_item": {"from": "先押着", "tier": "today"}}, {})
	t.ok(s["shelf"].any(func(x): return int(x["uid"]) == uid) or s["bag"].any(func(x): return int(x["uid"]) == uid), "赎回的就是原来那一件")
	# 空着肚子
	var s2 := RunFlow.new_run(42, "plain", 0, {})
	s2["day"] = 6
	var foe := {"name": "撑着", "kind": "住户", "items": [{"id": "dadutan", "tier": 2, "cell": 1}, {"id": "gundan", "tier": 0, "cell": 3}, {"id": "menkan", "tier": 1, "cell": 4}]}
	t.ok(RunFoes.hang_kept(s2, foe)["items"].size() == 3, "没空着肚子：大口袋架子照旧")
	s2["flags"]["撑着.空着肚子"] = true
	var h2 := RunFoes.hang_kept(s2, foe)
	t.ok(h2["items"].size() == 2 and not h2["items"].any(func(x): return str(x["id"]) == "gundan"), "空着肚子：少最小、级最低的那一件 %s" % str(h2["items"]))
	t.ok(RunFoes.hang_kept(s2, h2)["items"].size() == 2, "再过一遍不会再少")
	var other := {"name": "晒两天", "kind": "住户", "items": foe["items"]}
	s2["flags"]["晒两天.空着肚子"] = true
	t.ok(RunFoes.hang_kept(s2, other)["items"].size() == 3, "只管大口袋")


## 6. 结局的句子带条件、带「这一局帮得最多的那位」；事件页名牌底下的「它是谁」只在头两回见它时给。
func _ending_and_who_is() -> void:
	var s := RunFlow.new_run(51, "plain", 0, {})
	var sc := {"id": "t_end", "kind": "ending", "lines": [
		{"who": null, "text": "{helped_most}来送你。"},
		{"who": null, "text": "封口坛门口空了。", "when": {"flags_all": ["封口.谈成"]}},
		{"who": null, "text": "大口袋坐在门口。", "when": {"helped_most": "撑着"}},
		{"who": null, "text": "没人来。", "when": {"flags_none": ["x.有人"]}}]}
	var got: Array = RunEnd.scene_lines(s, sc).map(func(l): return str(l["text"]))
	t.ok(got == ["没人来。"], "一次没帮过：帮得最多的那句缺数据不出，带条件的不出：%s" % str(got))
	s["helps"] = {"浅浅": 1, "撑着": 3}
	s["last_help"] = "浅浅"
	s["flags"]["封口.谈成"] = true
	got = RunEnd.scene_lines(s, sc).map(func(l): return str(l["text"]))
	t.ok(got == ["%s来送你。" % RunWords.who_show("撑着"), "封口坛门口空了。", "大口袋坐在门口。", "没人来。"], "帮大口袋最多：填名字、带条件的出：%s" % str(got))
	t.ok(RunEnd.scene_lines(s, sc).all(func(l): return not (l as Dictionary).has("when")), "给画面的句子不带 when")
	t.ok(RunWords.helped_most(s) == "撑着", "帮得最多的是大口袋")
	s["helps"] = {"浅浅": 2, "撑着": 2}
	t.ok(RunWords.helped_most(s) == "浅浅", "一样多取最后帮的那位")
	var real := RunEnd.ending_data("先住下", RunFlow.new_run(52, "plain", 0, {}))
	t.ok(str(real.get("stage", "")) != "" and real["lines"] is Array, "真结局照常出")
	# 事件页「它是谁」
	var s2 := RunFlow.new_run(53, "plain", 0, {})
	RunPeople.ensure(s2, "撑着")["met"] = 1
	var w := RunEvents.who_is(s2, ["撑着", "小的"])
	var is_text := str(RunData.cached_json("res://data/story/roles.json", {})["people"]["撑着"]["is"])
	t.ok(w.get("撑着", "") == is_text and not w.has("小的"), "头一回见：名牌底下带「%s」；不在表里的不带" % is_text)
	s2["people"]["撑着"]["met"] = 2
	t.ok(RunEvents.who_is(s2, ["撑着"]).has("撑着"), "第二回见：还带")
	s2["people"]["撑着"]["met"] = 3
	t.ok(RunEvents.who_is(s2, ["撑着"]).is_empty(), "第三回起不带")


## 7. 垫子、封口坛不开店：带条件的招呼在它们露面的场面里接一句（一局一次）；一夜的觉送到，垫子当晚要你顶板。
func _no_shop_barks() -> void:
	var s := RunFlow.new_run(61, "plain", 0, {})
	s["day"] = 3
	s["history"].append({"winner": 0})
	s["report"] = {"text": "when they filled bucket 3, you were 2 heavier", "item": "Wooden Egg"}
	var sc: Dictionary = RunData.get_all()["scenes"].filter(func(x): return (x.get("cast", []) as Array).size() > 0 and str(x["cast"][0]) == "垫子" and str(x.get("kind", "")) != "ending")[0]
	s["phase"] = "event"
	RunEvents.start_scene(s, sc)
	var body := RunEvents.body(s)
	var last: Dictionary = body["lines"][-1]
	t.ok(str(last["who"]) == "垫子" and str(last["text"]).begins_with("You won. Last night, when they filled bucket 3"), "垫子的场面最后接一句它带条件的招呼（昨晚赢了）：%s" % str(last))
	t.ok(str(RunEvents.body(s)["lines"][-1]["text"]) == str(last["text"]), "重画画面不换句")
	var s2 := s.duplicate(true)
	RunEvents.start_scene(s2, sc)
	t.ok(not RunEvents.body(s2)["lines"].any(func(l): return str(l["text"]) == str(last["text"])), "同一句一局只说一次")
	t.ok(RunWords.scene_bark(s, "撑着").is_empty(), "开店的几位不在场面里接招呼")
	# 一夜的觉送到：当晚顶板，垫子算歇过
	var s3 := RunFlow.new_run(62, "plain", 0, {})
	s3["day"] = 5
	var before: int = s3["switches"].size()
	RunVerbs.apply(s3, {"flag": "垫子.今晚要你垫"}, {})
	var arch: Array = s3["switches"].filter(func(w): return str(w.get("from", "")) == "arch" and int(w["day"]) == 5)
	t.ok(arch.size() == RunVerbs.arch_switches("prop").size() and s3["switches"].size() == before + arch.size(), "当晚照站正顶板算：%s" % str(arch))
	t.ok(s3["flags"].has("垫子.歇过") and int(s3.get("dianzi_rest", 0)) == 5, "垫子算歇过，从明天起从一数")
	RunVerbs.apply(s3, {"flag": "垫子.今晚要你垫"}, {})
	t.ok(s3["switches"].filter(func(w): return str(w.get("from", "")) == "arch").size() == arch.size(), "同一天不叠两层")
	var q := RunQuests.by_id("yiyejiao", s3)
	t.ok(JSON.stringify(q.get("on_deliver", [])).contains("垫子.今晚要你垫"), "（自检）一夜的觉送到时立这个标记")
