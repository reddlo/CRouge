extends RefCounted
## 主人 12-26 的两条意见（docs/design/15-plain-text.md）：字说大白话、战后分析撤掉。run_tests.gd 的 t_plain 调 run_all。

var t: Object


func run_all(tester: Object) -> void:
	t = tester
	for f in get_method_list().map(func(m): return str(m["name"])).filter(func(n): return n.begins_with("p_")):
		call(f)


func ok(cond: bool, what: String) -> void:
	t.ok(cond, "白话 " + what)


func _to_result(seed: int) -> Dictionary:
	var s := RunFlow.new_run(seed, "plain", 0, {"runs": 2})
	s["day"] = 2
	RunNight.enter_rack(s)
	var r := RunFlow.act(s, {"do": "fight"})
	var st: Dictionary = r["state"]
	return RunFlow.act(st, {"do": "next"})["state"] if str(st["phase"]) == "battle" else st


## 第五节：战后页只留胜负、拿到什么、还能输几次；不再能「改一处再压一次」。
func p_result_slim() -> void:
	var st := _to_result(11)
	ok(str(st["phase"]) == "result", "打完到战后")
	var v := RunFlow.view(st)
	var keys: Array = v["body"].keys()
	keys.sort()
	ok(keys == ["foe_say", "gain", "kind", "last", "lives", "next_last", "tip", "why", "winner"], "战后只留胜负、拿到什么、还能输几次，加对手一句（统筹 12-27 写作线第 2 条）、第八晚和第七晚的标记（第六轮试玩一 1） %s" % str(keys))
	var won := int(v["body"]["winner"]) == 0
	ok(int(v["body"]["lives"]) == int(RunEconomy.e("high_max")) - int(st["high"]) - (0 if won else 1), "还能输几次算上这一场")
	ok(not v["can"].has("retry") and not RunFlow.act(st, {"do": "retry"})["ok"], "没有重压")
	var sum: Dictionary = st["now"]["sum"]
	ok(not sum.has("words") and not sum.has("without") and not sum.has("timeline") and not sum.has("turns"), "分析那几样不再算")
	var r := RunFlow.act(st, {"do": "next"})
	ok(r["ok"], "继续走得下去")


## 旧存档停在重压里那一场的战后页，照样能接着走（回到重压之前再结算）。
func p_old_retry_save() -> void:
	var st := _to_result(12)
	st["now"]["orig"] = st.duplicate(true)  # 旧存档：重压那场的战后页，快照是原来那场的战后
	var r := RunFlow.act(st, {"do": "next"})
	ok(r["ok"] and str(r["state"]["phase"]) != "result", "旧存档重压那场的战后页能接着走")
	var old := _to_result(13)
	old["now"]["sum"]["words"] = ["旧的"]
	old["now"]["sum"]["timeline"] = []
	ok(RunFlow.act(old, {"do": "next"})["ok"] and RunFlow.view(old)["body"].has("lives"), "旧存档带着分析字段也能看能走")


## 选项后面那句：168 段每个选项拼一遍，没有空词、没有旧符号（← → · 肚 块 痕），至多两句，什么都不动写（没有奖励），只改剧情的写（会影响之后的剧情）。
func p_choice_marks() -> void:
	var bad: Array = []
	var n := 0
	var old := RegEx.create_from_string("←|→|·|肚|痕|毛病|托付|摊|\\d+\\s*块|那件|\\{|<null>|变化|影响|改了|有变|标签")
	for sc in RunData.get_all()["scenes"]:
		var s := RunFlow.new_run(7, "plain", 0, {"runs": 3})
		s["day"] = int(sc.get("when", {}).get("day", [3, 3])[0])
		for id in ["menkan", "dadutan", "hulupiao", "gundan"]:
			RunShelf.place_new(s, RunShelf.new_item(s, id, 1))
		var bind := RunScenesData.bind(s, sc)
		for ch in sc.get("choices", []):
			var ms := RunEvents.marks(s, ch, bind)
			n += 1
			if ms.is_empty() or ms.size() > 4:  # 好处至多两句，坏处照写（统筹 12-27）
				bad.append("%s：%d 句" % [sc["id"], ms.size()])
			for m in ms:
				var t := str(m)
				for id in RunData.items():
					t = t.replace(str(RunData.item(str(id))["name"]), "某物")  # 物品名是物品线的，不在这里查
				for p in RunPeople.all():
					t = t.replace(str(p["name"]), "某位")  # 居民的名字也不查
				t = RegEx.create_from_string("委托「[^」]*」").sub(t, "委托「某件」", true)  # 委托名是剧情起的（糊了的标签），不查
				if t.begins_with("（") or t.length() <= 2 or (old.search(t) != null and t != RunMarks.STORY) or t.contains("（）"):
					bad.append("%s：%s" % [sc["id"], t])
	ok(n > 300 and bad.is_empty(), "选项后面那句（%d 个选项）：%s" % [n, "；".join(bad.slice(0, 6))])
	var s2 := RunFlow.new_run(8, "plain", 0, {})
	ok(RunEvents.marks(s2, {"now": [{"money": 2}]}, {}) == ["+Get 2 coins"], "得钱写＋得 2 金币（好处标＋，统筹 12-27）")
	ok(RunEvents.marks(s2, {"now": [{"gain_item": {"tonight_only": true}}]}, {}) == ["+Borrow an item for tonight only"], "借来的写借到什么、只借今晚")
	ok(RunEvents.marks(s2, {"now": [{"debt": {"money": 6, "repay": 8, "days": 3}}]}, {}) == ["+Borrow 6 coins. Pay back 8 in 3 days."], "借钱")
	ok(RunEvents.marks(s2, {"now": [{"flag": "x"}]}, {}) == [RunMarks.NONE], "只改剧情、说不清好坏的写没有得失（统筹 12-27）")
	ok(RunEvents.marks(s2, {"now": []}, {}) == [RunMarks.NONE], "什么都不动写没有奖励")
	ok(RunEvents.marks(s2, {"now": [{"person": {"who": "浅浅", "key": "closed"}}, {"money": -3}, {"stall": {"who": "倒倒", "mod": "price", "v": -1, "days": 2}}]}, {}) == ["+%s, till tomorrow night: each item 1 coin cheaper" % RunWords.shop_name("倒倒"), "-%s is closed tomorrow" % RunWords.who_show("浅浅"), "-Pay 3 coins"], "好的在前，坏的在后（统筹 12-27）")
	ok(RunEvents.marks(s2, {"now": [{"step": true}]}, {}) == ["-1 less stop today"], "step 写今天少逛一处")
	ok(RunEvents.marks(s2, {"now": [{"stall": {"who": "沾光", "mod": "first_off", "v": 1, "days": 0}}]}, {}) == ["+%s, this run: next item 1 coin off" % RunWords.shop_name("沾光")], "stall 写实")
	ok(RunEvents.marks(s2, {"now": [{"switch": {"who": "foe", "key": "call_ticks", "v": 9, "span": "run"}}]}, {}) == ["-This run, their buckets fill faster"], "switch 写真效果")


## 卡片带上引擎给的整句说明 says：架上的用实算那一份，背包、商店的用单独摆一格的。
func p_card_says() -> void:
	var s := RunFlow.new_run(9, "plain", 0, {"runs": 2})
	s["day"] = 3
	var v := RunFlow.view(s)
	var c: Dictionary = v["shelf"]["items"][0]
	ok(c.has("says") and c["says"] is Array and not c["says"].is_empty(), "架上的卡带 says")
	var live: Array = v["shelf"]["live"].filter(func(l): return not bool(l.get("plank", false)) and int(l["cell"]) == int(c["cell"]))
	ok(not live.is_empty() and c["says"] == live[0].get("says", []), "架上的卡 says 和实算一致")
	var g := RunCards.card({"uid": 0, "id": "menkan", "tier": 1})
	ok(g["says"] == PhraseLive.single_card({"id": "menkan", "tier": 1})["says"], "商店的货 says 走同一个出口")
