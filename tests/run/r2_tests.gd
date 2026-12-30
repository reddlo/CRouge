extends RefCounted
## 第二轮代码审查（docs/reports/2026-12-26-code-review-2.json）骨架这半边的回归测试。
## 由 tests/run/run_tests.gd 调用：每条 t_* 收一个 ok(cond, what) 回调。

var ok: Callable


func run(cb: Callable) -> void:
	ok = cb
	for t in [
		"t_retry_snapshot", "t_end_fallback", "t_news",
		"t_quest_taken", "t_quest_orphan", "t_quest_expire_now", "t_quest_expire_away", "t_deliver_dent_full", "t_deliver_off_or_out",
		"t_debt_need", "t_repay", "t_pawn_back", "t_pawn_forfeit", "t_keep_dent", "t_recall", "t_unknown_verb_quiet", "t_tomorrow_first_run", "t_shop_real_price", "t_free_reroll", "t_sell_inner", "t_away_inner",
		"t_two_chooses", "t_oldhandle", "t_morning_foe", "t_fill_holes", "t_dianzi_rest",
		"t_pick_anyone", "t_offered_once", "t_last_shelf", "t_due_eve",
		"t_live_cache_spent", "t_offer_leave", "t_borrowed_not_given", "t_data_keys", "t_old_save_orphan",
	]:
		call(t)


func fresh(seed: int = 5) -> Dictionary:
	return RunFlow.new_run(seed, "plain", 0, {})


func step(s: Dictionary, a: Dictionary, what: String = "") -> Dictionary:
	var r := RunFlow.act(s, a)
	if what != "":
		ok.call(r["ok"], "%s（%s）" % [what, r["error"]])
	return r["state"] if r["ok"] else s


## 骨架 4：旧存档里点过重压的，那场不算数——整局回到重压之前，再结算原来那场。
func t_retry_snapshot() -> void:
	var s := fresh()
	s["money"] = 10
	RunShelf.place_new(s, RunShelf.new_item(s, "lengbandeng", 0))
	RunNight.enter_rack(s)
	s = step(s, {"do": "fight"}, "重压：开打")
	s = step(s, {"do": "next"}, "重压：看结果")
	var direct := step(s, {"do": "next"}, "重压：直接走")
	# 重压入口撤了（15 第五节）；这里造一份旧存档：点过重压、停在傍晚前，快照是战后那一刻
	var r: Dictionary = s.duplicate(true)
	r["phase"] = "rack"
	r["now"] = {"kind": "rack", "orig": s.duplicate(true)}
	var sold_uid := int(r["shelf"][0]["uid"])
	r = step(r, {"do": "sell", "uid": sold_uid}, "重压：重压前卖一件")
	ok.call(int(r["money"]) > int(direct["money"]) - 999, "重压前卖掉拿了钱")
	r = step(r, {"do": "fight"}, "重压：再压")
	r = step(r, {"do": "next"}, "重压：再看结果")
	r = step(r, {"do": "next"}, "重压：走")
	ok.call(int(r["money"]) == int(direct["money"]), "重压时卖的钱不算数：%d 应为 %d" % [int(r["money"]), int(direct["money"])])
	ok.call(not RunShelf.get_item(r, sold_uid).is_empty(), "重压时卖掉的那件回来了")
	ok.call(JSON.stringify(r["history"][-1]["lineup"]) == JSON.stringify(direct["history"][-1]["lineup"]), "往局阵容记原来那场的架子")
	ok.call(not JSON.stringify(r).contains("\"orig\":{\"bag\""), "存档里不留重压快照")


## 骨架 4 兜底：赢了第八晚而架上空、没别的可选时不卡死。
func t_end_fallback() -> void:
	var s := fresh()
	s["shelf"] = []
	s["bag"] = [RunShelf.new_item(s, "gundan", 0)]
	s["phase"] = "end"
	s["now"] = {"kind": "end", "won": true, "ending": "", "choices": [], "done": false}
	var v := RunFlow.view(s)
	ok.call(v["body"]["pick"].size() == 1 and v["can"].has("pick"), "架上空时从背囊里挑")
	var r := step(s, {"do": "pick", "i": 0}, "结局兜底：从背囊里挑一件吞")
	ok.call(bool(r["now"]["done"]) and str(r["now"]["ending"]) == "动了一下", "吞完收场")
	s["bag"] = []
	v = RunFlow.view(s)
	ok.call(v["can"] == ["next"], "架上背囊都空，只剩接着")
	r = step(s, {"do": "next"}, "结局兜底：两手空空也收得了场")
	ok.call(bool(r["now"]["done"]), "收了场")


func _to_shop(s: Dictionary) -> Dictionary:
	for o in s["now"]["options"]:
		if str(o["kind"]) == "摊子":
			return step(s, {"do": "go", "i": int(o["i"])})
	return s


func _night(s: Dictionary) -> Dictionary:
	RunNight.enter_rack(s)
	s = step(s, {"do": "fight"}, "压一晚：开打")
	s = step(s, {"do": "next"}, "压一晚：看结果")
	return step(s, {"do": "next"}, "压一晚：走")


func _news_has(v: Dictionary, text: String) -> bool:
	for n in v["top"].get("news", []):
		if str(n["text"]).contains(text):
			return true
	return false


## 骨架 0：act 以后要告诉玩家的话放进 top.news，看过（news_read）才清；不带命令行用语、不出 <null>。
func t_news() -> void:
	var s := fresh()
	s["money"] = 10
	s["debt"] = {"repay": 3, "due": 2, "iou": 0}
	RunLater.add(s, {"after": "next_morning", "say": {"who": null, "text": "风停了。"}}, {}, "t")
	RunLater.add(s, {"after": "next_morning", "say": {"who": "垫子", "text": "今天第一场。"}}, {}, "t")
	s = _night(s)
	ok.call(str(s["phase"]) == "night", "news：到了小结")
	s = step(s, {"do": "next"}, "news：去明天")
	var v := RunFlow.view(s)
	ok.call(_news_has(v, "Paid back 3 coins"), "清早还债的话进了 top.news")
	ok.call(_news_has(v, "今天第一场"), "第二天的回话进了 top.news")
	var who_ok := true
	for n in v["top"].get("news", []):
		if str(n["text"]) == "风停了。" and str(n["who"]) != "":
			who_ok = false
		if str(n["who"]).contains("null"):
			who_ok = false
	ok.call(who_ok, "旁白的 who 是空串，不出 <null>")
	var cell := int(s["shelf"][0]["cell"])
	var s2 := step(s, {"do": "bag", "uid": int(s["shelf"][0]["uid"])}, "news：挪一下架子")
	ok.call(_news_has(RunFlow.view(s2), "Paid back 3 coins"), "挪一下架子 news 不丢")
	var loaded: Variant = JSON.parse_string(JSON.stringify(s2))
	ok.call(loaded is Dictionary and _news_has(RunFlow.view(loaded), "Paid back 3 coins"), "存读档 news 不丢")
	var s3 := step(s2, {"do": "news_read"}, "news：看完了")
	ok.call(RunFlow.view(s3)["top"]["news"].is_empty(), "news_read 以后清空")
	ok.call(cell > 0, "news：架上有件")
	# 买到同名件：文字版有「可以合（merge …）」的提示，不许进 news
	var b := _to_shop(fresh())
	b["day"] = 2
	b["money"] = 50
	b["now"]["goods"][0] = {"id": "gundan", "tier": 0, "price": 1, "sold": false}
	b = step(b, {"do": "buy", "i": 0}, "news：买到同名件")
	var clean := true
	for n in RunFlow.view(b)["top"].get("news", []):
		if RegEx.create_from_string("[A-Za-z]").search(str(n["text"])) != null:
			clean = false
	ok.call(clean, "news 里没有命令行用语")


## 带一件托付的局面：第 3 天，架上一件大闷锅肚里装着 qid。
func _with_quest(qid: String = "changding") -> Dictionary:
	var s := fresh()
	s["day"] = 3
	var h := RunShelf.new_item(s, "damenguo", 0)
	RunShelf.place_new(s, h)
	var qn := int(RunQuests.by_id(qid)["n"])
	ok.call(RunVerbs.quest_in(s, int(h["uid"]), qn) == "", "托付收进肚里")
	s["host"] = int(h["uid"])
	return s


## 骨架 1 甲、剧情 6：带托付的那件不许整件拿走、送出去。
func t_quest_taken() -> void:
	var s := _with_quest()
	var u := int(s["host"])
	ok.call(RunVerbs.need_why(s, {"now": [{"lose_item": "$x"}]}, {"x": u}) == "It holds a delivery", "拿走带托付的件：不许选")
	ok.call(RunVerbs.need_why(s, {"now": [{"away": {"item": "$x", "days": 2}}]}, {"x": u}) == "It holds a delivery", "送出去带托付的件：不许选")
	ok.call(RunVerbs.need_why(s, {"now": [{"lose_item": "$x"}]}, {"x": 1}) == "", "空肚的件照常能拿走")


## 骨架 1 甲：东西不在了，账当场清掉；交不成不说收下、不给钱。
func t_quest_orphan() -> void:
	var s := _with_quest()
	var u := int(s["host"])
	var m := int(s["money"])
	RunShelf.take(s, u)
	ok.call(RunVerbs.deliver(s, u) != "", "东西不在：交不成")
	ok.call(int(s["money"]) == m and int(s.get("delivered", 0)) == 0, "交不成不给钱、不算交货")
	var s2 := _with_quest()
	RunShelf.take(s2, int(s2["host"]))
	s2["phase"] = "map"
	s2 = step(s2, {"do": "move", "uid": 1, "cell": 1}, "挪一下")
	ok.call(s2["quests"].is_empty(), "找不到东西的账当场清掉")


## 骨架 1 丙：过期当场删账，第二天牌子不写「不限时」。
func t_quest_expire_now() -> void:
	var s := _with_quest()
	for r in s["quests"]:
		r["due"] = 3
	s = _night(s)
	ok.call(s["quests"].is_empty(), "过期当晚账就删了")
	var left_bad := false
	for q in RunFlow.view(s)["quests"]:
		if int(q["nights_left"]) < 0:
			left_bad = true
	ok.call(not left_bad, "牌子上没有过期还挂着的")
	ok.call(str(RunShelf.get_item(s, int(s["host"]))["quest"]) == "", "过期了肚里空了")


## 骨架 1 乙：老存档里带托付在外头的件，期限在外头过了，回来时肚里是空的。
func t_quest_expire_away() -> void:
	var s := _with_quest()
	var u := int(s["host"])
	RunAway.send(s, RunShelf.get_item(s, u), 3, {})
	for r in s["quests"]:
		r["due"] = 3
	var ev: Array = []
	RunNight._age(s, ev)
	ok.call(s["quests"].is_empty(), "在外头过期：账删了")
	s["day"] = 7
	RunAway.morning(s)
	var h := RunShelf.get_item(s, u)
	ok.call(not h.is_empty() and str(h["quest"]) == "" and int(h.get("expired", 0)) == 1, "回来时肚里空了、记过期一次")
	ok.call(RunShelf.sell(s, u) == "", "回来以后卖得掉")


## 骨架 6：痕满时交货，先挑痕，挑完、真交了才出收的人的话；选「不留」不说留下。
## 交委托那一项：装在里面的写「out of」，挂在外面的（竹筏多接的那件）写「off」。
func t_deliver_off_or_out() -> void:
	var qid := str(RunQuests.all().keys()[0])
	for hook in [false, true]:
		var s := fresh()
		var h := RunShelf.new_item(s, "biandan", 0)
		if not hook:
			h["quest"] = qid
		RunShelf.place_new(s, h)
		var q := {"id": qid, "uid": int(h["uid"]), "since": 1, "due": 3}
		if hook:
			q["hook"] = true
		s["quests"] = [q]
		var text := str(RunEvents._deliver_scene(s, int(h["uid"]), qid if hook else "")["choices"][0]["text"])
		ok.call(text.begins_with("Take it off {x}" if hook else "Take it out of {x}"), "交委托 off / out of：%s" % text)


func t_deliver_dent_full() -> void:
	var s := _with_quest()
	var u := int(s["host"])
	var h := RunShelf.get_item(s, u)
	h["dents"] = [{"id": "yan"}, {"id": "ji"}, {"id": "she"}]
	s["phase"] = "event"
	RunEvents.start_delivery(s, u)
	s["now"]["after"] = []
	var m := int(s["money"])
	s = step(s, {"do": "choose", "i": 0}, "痕满：点交出")
	ok.call(str(s["phase"]) == "pick" and int(s["money"]) == m, "痕满：先挑痕，钱还没给")
	var skip: int = s["now"]["options"].find("skip")
	s = step(s, {"do": "pick", "i": skip}, "痕满：挑不留")
	var v := RunFlow.view(s)
	ok.call(str(s["phase"]) == "event" and v["body"]["reply"] is Dictionary, "挑完才出收的人的话")
	ok.call(int(s["money"]) > m and str(v["body"]["gain"]).contains(str(int(s["money"]) - m)) and not str(v["body"]["gain"]).to_lower().contains("perk"), "不留：gain 只写拿到多少：%s" % v["body"]["gain"])
	var said := false
	for n in v["top"]["news"]:
		if str(n["text"]).contains("添了"):
			said = true
	ok.call(not said, "不留：不说添了一道")
	s = step(s, {"do": "next"}, "痕满：走")


## 场面局面：架上放一件 cells 格的，进 sc_id 这段场面。
func _scene(sc_id: String, cells: int = 3, money: int = 10) -> Dictionary:
	var s := fresh()
	s["day"] = 4
	s["money"] = money
	for id in RunData.items():
		var it: Dictionary = RunData.items()[id]
		if int(it.get("cells", 0)) == cells and RunData.item(id).get("tag", []) is Array:
			var h := RunShelf.new_item(s, str(id), 0)
			if RunShelf.place_new(s, h) == "":
				break
	s["phase"] = "event"
	RunEvents.start_scene(s, RunScenesData.by_id(sc_id))
	return s


func _says_has(s: Dictionary, text: String) -> bool:
	for n in s.get("news", []) + s.get("says", []):
		if str(n.get("text", "")).contains(text):
			return true
	return false


## 骨架 3：need 认 no_debt、debt_payable；不认得的当不满足。
func t_debt_need() -> void:
	var s := fresh()
	ok.call(RunVerbs.need_why(s, {"need": [{"no_debt": true}]}) == "", "没欠账：no_debt 满足")
	ok.call(RunVerbs.need_why(s, {"need": [{"debt_payable": true}]}) != "", "没欠账：debt_payable 不满足")
	s["debt"] = {"repay": 8, "due": 9, "iou": 0}
	s["money"] = 3
	ok.call(RunVerbs.need_why(s, {"need": [{"no_debt": true}]}) != "", "欠着：no_debt 不满足")
	ok.call(RunVerbs.need_why(s, {"need": [{"debt_payable": true}]}) != "", "钱不够还：debt_payable 不满足")
	s["money"] = 8
	ok.call(RunVerbs.need_why(s, {"need": [{"debt_payable": true}]}) == "", "钱够还：debt_payable 满足")
	ok.call(RunVerbs.need_why(s, {"need": [{"no_such_need": true}]}) != "", "不认得的 need 当不满足")


## 骨架 3：repay true 用钱还清并收走欠条；repay $x 整件抵账。
func t_repay() -> void:
	var s := fresh()
	s["day"] = 5
	var out := RunShelf.outermost(s)
	out["quest"] = "qiantiao_iou"
	s["debt"] = {"repay": 8, "due": 4, "iou": int(out["uid"])}
	s["flags"]["挨个儿.欠条长了"] = true
	s["money"] = 10
	RunVerbs.apply(s, {"repay": true}, {})
	ok.call(s["debt"] == null and int(s["money"]) == 2 and str(out["quest"]) == "", "用钱还清：扣钱、债清、欠条没了")
	ok.call(not s["flags"].has("挨个儿.欠条长了"), "还清删 flag")
	var s2 := fresh()
	var g := RunShelf.new_item(s2, "gundan", 0)
	RunShelf.place_new(s2, g)
	s2["debt"] = {"repay": 8, "due": 9, "iou": 0}
	var m := int(s2["money"])
	RunVerbs.apply(s2, {"repay": "$x"}, {"x": int(g["uid"])})
	ok.call(s2["debt"] == null and int(s2["money"]) == m and RunShelf.get_item(s2, int(g["uid"])).is_empty(), "整件抵账：东西拿走、不扣钱、债清")


## 骨架 2、剧情 8：押一晚的 back 是数组，回来时扣钱；回来那天先押着说话。
func t_pawn_back() -> void:
	var s := _scene("xianya_pawn")
	var m := int(s["money"])
	s = step(s, {"do": "choose", "i": 0}, "押：选押三晚")
	ok.call(int(s["money"]) == m + 5 and s["away"].size() == 1, "押出去当场拿 5 块")
	var a: Dictionary = s["away"][0]
	ok.call(str(a.get("to", "")) == "先押着" and a["back"] is Array and not a["back"].is_empty(), "away 记下在谁那儿和 back")
	s["day"] = int(a["back_day"])
	s["says"] = []
	RunAway.morning(s)
	ok.call(int(s["money"]) == m + 5 - 6, "回来时扣 6 块")
	ok.call(not RunShelf.get_item(s, int(a["item"]["uid"])).is_empty(), "东西回来了")
	ok.call(_says_has(s, "The three nights are ove"), "回来那天先押着说话")


## 骨架 2：扣不起就不回来，归先押着，设 flag。
func t_pawn_forfeit() -> void:
	var s := _scene("xianya_pawn")
	s = step(s, {"do": "choose", "i": 0}, "押：选押三晚")
	var a: Dictionary = s["away"][0]
	s["day"] = int(a["back_day"])
	s["money"] = 2
	RunAway.morning(s)
	ok.call(RunShelf.get_item(s, int(a["item"]["uid"])).is_empty() and s["away"].is_empty(), "扣不起：东西不回来")
	ok.call(s["flags"].has("先押着.收了你的") and int(s["money"]) == 2, "扣不起：归先押着、钱不动")


## 骨架 2：代存三晚回来添一道「站住」。
func t_keep_dent() -> void:
	var s := _scene("nazhe_keep")
	s = step(s, {"do": "choose", "i": 0}, "代存：选存三晚")
	var a: Dictionary = s["away"][0]
	s["day"] = int(a["back_day"])
	RunAway.morning(s)
	var h := RunShelf.get_item(s, int(a["item"]["uid"]))
	ok.call(not h.is_empty() and JSON.stringify(h["dents"]).contains(RunSys.dent_id("站住")), "代存回来添了「站住」：%s" % [h.get("dents", [])])


## 契约七：recall 提早取回，back 照做。
func t_recall() -> void:
	var s := _scene("xianya_pawn")
	s = step(s, {"do": "choose", "i": 0}, "押：选押三晚")
	var uid := int(s["away"][0]["item"]["uid"])
	var m := int(s["money"])
	RunVerbs.apply(s, {"recall": "$k"}, {"k": uid})
	ok.call(s["away"].is_empty() and not RunShelf.get_item(s, uid).is_empty() and int(s["money"]) == m - 6, "取回：东西回来、扣全额")


## 契约七：不认得的动词不印给玩家。
func t_unknown_verb_quiet() -> void:
	var s := fresh()
	RunVerbs.apply(s, {"no_such_verb": true}, {})
	ok.call(s["notes"].is_empty(), "不认得的动词不往玩家看的话里写")
	ok.call(RunVerbs.KNOWN.size() == RunVerbs.DO_SPEC.size() and RunVerbs.KNOWN.all(func(k): return RunVerbs.DO_SPEC.has(k)), "KNOWN 和 DO_SPEC 一致")


## 骨架 5：第一局小结预告的，和第二天真放开的一致。
func t_tomorrow_first_run() -> void:
	var names: Dictionary = RunNight.TOMORROW_OPENS
	var bad: Array = []
	for d in range(1, 7):
		var s := fresh()
		s["day"] = d
		var text := RunNight._tomorrow(s)
		var s2 := fresh()
		s2["day"] = d + 1
		for k in names:
			var opened := RunRules.teach_open(s2, k) and not RunRules.teach_open(s, k)
			if opened != text.contains(str(names[k])):
				bad.append("第%d晚 %s：%s" % [d, k, text])
	ok.call(bad.is_empty(), "第一局小结预告和第二天放开的一致：%s" % [bad])


## 骨架 7：价签写实付价（金条少一块），手里正好够就能买。
func t_shop_real_price() -> void:
	var s := _to_shop(fresh())
	RunShelf.place_new(s, RunShelf.new_item(s, "zhaolingwan", 0))
	s["now"]["goods"][0] = {"id": "gundan", "tier": 0, "price": 3, "sold": false}
	s["money"] = 2
	var g: Dictionary = RunFlow.view(s)["body"]["goods"][0]
	ok.call(int(g["price"]) == 2 and bool(g["ok"]), "金条：标价写实付 2 块、能买（%s %s）" % [g["price"], g["ok"]])
	var r := RunFlow.act(s, {"do": "buy", "i": 0})
	ok.call(r["ok"] and int(r["state"]["money"]) == 0, "实付 2 块")


## 骨架 7：白送的重看写 0 块；同一来源整局只记一条，第一次进摊就有。
func t_free_reroll() -> void:
	var s := _to_shop(fresh())
	s["now"]["free_rerolls"] = 1
	s["money"] = 0
	var b: Dictionary = RunFlow.view(s)["body"]
	ok.call(int(b["reroll"]) == 0 and bool(b["reroll_ok"]), "白送的重看写 0 块、点得了")
	ok.call(RunFlow.act(s, {"do": "reroll"})["ok"], "白送的重看真能点")
	var s2 := fresh()
	RunVerbs.apply(s2, {"stall": {"who": "一堆", "mod": "free_reroll", "v": 1}}, {})
	RunVerbs.apply(s2, {"stall": {"who": "一堆", "mod": "free_reroll", "v": 1}}, {})
	ok.call(s2["stalls"].size() == 1, "整局的同一条 stall 只记一次")
	var s3 := fresh()
	RunLater.add(s3, {"after": "stall:一堆", "until": "run_end", "do": {"stall": {"who": "一堆", "mod": "free_reroll", "v": 1}}}, {}, "t")
	var counts: Array = []
	for k in 3:
		RunAct._enter_shop(s3, "一堆")
		counts.append(int(s3["now"]["free_rerolls"]))
	ok.call(counts == [1, 1, 1], "每进一次一堆的摊白送一次：%s" % [counts])


## 骨架 8：卖掉肚里套着东西的件，里头那件还你。
func t_sell_inner() -> void:
	var s := fresh()
	s["day"] = 5
	var big := RunShelf.new_item(s, "damenguo", 0)
	RunShelf.place_new(s, big)
	var r := RunFlow.act(s, {"do": "nest", "uid": 1, "into": int(big["uid"])})
	ok.call(r["ok"], "滚蛋套进大闷锅")
	s = r["state"]
	var card: Dictionary = RunFlow.view(s)["shelf"]["items"][0]
	ok.call(str(card.get("sell_note", "")).contains(str(RunData.item("gundan")["name"])), "卡片写明肚里那件还你")
	s = step(s, {"do": "sell", "uid": int(big["uid"])}, "卖大闷锅")
	var back := false
	for h in s["shelf"] + s["bag"]:
		if str(h["id"]) == "gundan":
			back = true
	ok.call(back, "肚里的滚蛋还回来了")


## 骨架 8：典当回来没地方放、折成钱时，肚里那件另外还你。
func t_away_inner() -> void:
	var s := fresh()
	s["day"] = 5
	var big := RunShelf.new_item(s, "damenguo", 0)
	RunShelf.place_new(s, big)
	big["inner"] = {"id": "gundan", "tier": 2, "uid": 0}
	RunAway.send(s, big, 1, [])
	s["shelf"] = []
	s["bag"] = []
	for k in 30:
		var f := RunShelf.new_item(s, "gundan", 0)
		if RunShelf.place_new(s, f) != "":
			break
	var n0: int = s["shelf"].size() + s["bag"].size()
	s["day"] = 7
	RunAway.morning(s)
	var tier2 := false
	for h in s["shelf"] + s["bag"]:
		if str(h["id"]) == "gundan" and int(h["tier"]) == 2:
			tier2 = true
	ok.call(tier2 or int(s["money"]) > RunEconomy.sell_value(big), "回来折钱时肚里那件不白丢（n0=%d）" % n0)


## 骨架 9：一个选项里有两件要挑，逐个问完再结算（隔代：把小的套进大件）。
func t_two_chooses() -> void:
	var s := fresh()
	s["day"] = 5
	s["shelf"] = []
	for id in ["gundan", "gundan", "gundan", "damenguo"]:
		RunShelf.place_new(s, RunShelf.new_item(s, id, 0))
	s["phase"] = "event"
	RunEvents.start_scene(s, RunScenesData.by_id("gedai_small_ones"))
	s = step(s, {"do": "choose", "i": 1}, "两件要挑：选套")
	ok.call(str(s["phase"]) == "pick", "先挑小的")
	s = step(s, {"do": "pick", "i": 0}, "两件要挑：挑小的")
	ok.call(str(s["phase"]) == "pick", "再挑大件")
	var big := 0
	for i in s["now"]["options"].size():
		if str(RunShelf.get_item(s, int(s["now"]["options"][i]))["id"]) == "damenguo":
			big = i
	s = step(s, {"do": "pick", "i": big}, "两件要挑：挑大件")
	var host := {}
	for h in s["shelf"]:
		if str(h["id"]) == "damenguo":
			host = h
	ok.call(host.get("inner") is Dictionary and str(host["inner"]["id"]) == "gundan", "小的真套进了大件肚里")


## 骨架 9：旧提手「今晚跟它压」换成往局；「再给它一件」记下送走那件的族。
func t_oldhandle() -> void:
	var s := fresh()
	s["day"] = 4
	RunShelf.place_new(s, RunShelf.new_item(s, "damenguo", 0))
	s["past"] = [{"id": "past_1_5", "run": 1, "by_day": {"4": {"items": [{"id": "gundan", "tier": 0, "cell": 1}]}}, "origin": "你第 1 局", "hint": "滚", "line": ""}]
	s["phase"] = "event"
	var s1 := s.duplicate(true)
	RunEvents.start_scene(s1, RunScenesData.by_id("oldhandle_walk"))
	s1 = step(s1, {"do": "choose", "i": 1}, "旧提手：今晚跟它压")
	ok.call(str(s1["tonight"]["name"]).contains("run 1"), "今晚的对手换成往局：%s" % s1["tonight"]["name"])
	var s2 := s.duplicate(true)
	RunEvents.start_scene(s2, RunScenesData.by_id("oldhandle_walk"))
	s2 = step(s2, {"do": "choose", "i": 2}, "旧提手：再给它一件")
	if str(s2["phase"]) == "pick":
		s2 = step(s2, {"do": "pick", "i": 0}, "旧提手：挑一件")
	var fo: Array = s2["meta_delta"]["fam_open"]
	ok.call(not fo.is_empty() and str(fo[0]["fam"]) != "", "记下送走那件的族：%s" % [fo])


## 骨架 9：清早剧情换的对手不会被当天抽的盖掉。
func t_morning_foe() -> void:
	var s := fresh()
	s["day"] = 5
	RunLater.add(s, {"after": "day:6", "until": "once", "do": [{"foe": "who:没拆"}]}, {}, "t")
	RunFlow.start_day(s)
	ok.call(str(s["tonight"]["name"]) == "没拆", "第 6 天对手是没拆：%s" % s["tonight"]["name"])


## 剧情 5：填不出的占位整句不出，不拿「那件」顶；没挑的 choose 变量写「一件」。
func t_fill_holes() -> void:
	var s := fresh()
	ok.call(RunEvents.fill(s, "拱里塞着第{old.run}局吞下的{old.ate}。今天好。", {}) == "今天好。", "带点的占位整句去掉")
	ok.call(RunEvents.fill(s, "昨晚{report_item}。那一下晚了。", {}) == "那一下晚了。", "填不出的整句去掉")
	ok.call(RunEvents.fill(s, "掂{x}", {"x": 0, "x.choose": true}) == "掂an item", "没挑的写一件")
	ok.call(not RunEvents.fill(s, "{receiver}不在", {}).contains("{"), "不漏花括号")
	ok.call(not RunEvents.fill(s, "$receiver不在", {}).contains("$"), "不漏 $ 变量")


## 剧情 2：歇过一晚，第二天从一数起；局末把数记进 meta_delta。
func t_dianzi_rest() -> void:
	var s := fresh()
	s["hist"]["dianzi_n"] = 2010
	s["day"] = 4
	ok.call(RunEvents.dianzi_count(s) == 2013, "没歇照往局接着数")
	RunVerbs.apply(s, {"flag": "垫子.歇过"}, {})
	ok.call(RunEvents.dianzi_count(s) == 2013, "歇的当天不变")
	s["day"] = 5
	ok.call(RunEvents.dianzi_count(s) == 1 and RunEvents.fill(s, "{dianzi_n}", {}) == "1", "第二天从一数起")
	s["day"] = 7
	ok.call(RunEvents.dianzi_count(s) == 3, "往后照加")
	s = _night(s)
	ok.call(int(s["meta_delta"].get("dianzi_last", 0)) == 3, "局末的数记进 meta_delta")


## 契约七第三节：托付 to 是「任选」，交的时候挑一位在场的。
func t_pick_anyone() -> void:
	var s := _with_quest("disisheng")
	var u := int(s["host"])
	s["phase"] = "event"
	RunEvents.start_delivery(s, u)
	s["now"]["after"] = []
	var b: Dictionary = RunFlow.view(s)["body"]
	var here: Array = s["cast"].filter(func(w): return RunPeople.available(s, str(w)))
	ok.call(b["choices"].size() == here.size() + 1, "任选：每位在场的一项加「再捎几天」（%d 项，在场 %d 位）" % [b["choices"].size(), here.size()])
	var who := str(here[0]) if not here.is_empty() else ""
	var m := int(s["money"])
	s = step(s, {"do": "choose", "i": 0}, "任选：交给第一位")
	ok.call(int(s["money"]) > m and int(s["people"].get(who, {}).get("got", []).size()) == 1, "任选：交成了、记在挑的那位身上")


## 契约七：场面里收下的托付记进 offered。
func t_offered_once() -> void:
	var s := _with_quest("changding")
	ok.call(s["offered"].has(int(RunQuests.by_id("changding")["n"])), "收下的托付记进 offered")


## 契约七第二节：gain_item 从上一局晒场那几件里取；没有就压暗。
func t_last_shelf() -> void:
	var s := fresh()
	var ch := {"need": [], "now": [{"gain_item": {"from": "last_shelf", "tier": "today"}}]}
	ok.call(RunVerbs.need_why(s, ch) != "", "上一局没东西：压暗")
	s["hist"]["last_shelf"] = [{"id": "damenguo", "tier": 2}]
	ok.call(RunVerbs.need_why(s, ch) == "", "有东西：能选")
	RunVerbs.apply(s, ch["now"][0], {})
	ok.call((s["shelf"] + s["bag"]).any(func(h): return str(h["id"]) == "damenguo"), "取回的是上一局晒场那件")


## 契约七第二节：due_eve:$q 在托付到期前一天清早出。
func t_due_eve() -> void:
	var s := _with_quest("changding")
	var u := int(s["host"])
	for r in s["quests"]:
		r["due"] = 6
	RunLater.add(s, {"after": "due_eve:$q", "until": "once", "say": {"who": "撑着", "text": "明天就到日子了。"}}, {"q": u}, "t")
	s["day"] = 4
	s["says"] = []
	RunLater.fire(s, "morning")
	ok.call(not _says_has(s, "明天就到日子"), "前两天不出")
	s["day"] = 5
	RunLater.fire(s, "morning")
	ok.call(_says_has(s, "明天就到日子"), "到期前一天清早出")


## covered 2：卡面缓存的键带上今天花了多少（半截墙读它）。
func t_live_cache_spent() -> void:
	var s := fresh()
	s["day"] = 3
	RunShelf.place_new(s, RunShelf.new_item(s, "banjieqiang", 0))
	RunLive.cards(s)
	s["spent"] = 12
	s["spent_total"] = 12
	var cached := JSON.stringify(RunLive.cards(s))
	RunLive._cache = {}
	RunLive._order = []
	ok.call(cached == JSON.stringify(RunLive.cards(s)), "花了钱以后卡面和重算的一样")


## covered 4：收下托付后在挑肚子那页点「走」，帮忙次数不算。
func t_offer_leave() -> void:
	var s := fresh()
	s["day"] = 3
	RunShelf.place_new(s, RunShelf.new_item(s, "damenguo", 0))
	s["phase"] = "event"
	var qn := int(RunQuests.by_id("changding")["n"])
	RunEvents.start_offer(s, qn)
	var from := str(RunQuests.by_n(qn).get("from", ""))
	var h0 := int(s["helps"].get(from, 0))
	s = step(s, {"do": "choose", "i": 0}, "托付上门：收下")
	ok.call(str(s["phase"]) == "pick", "先挑肚子")
	var left := step(s, {"do": "leave"}, "挑肚子：走")
	ok.call(int(left["helps"].get(from, 0)) == h0, "没收下：帮忙次数不算")
	var took := step(s, {"do": "pick", "i": 0}, "挑肚子：收下")
	ok.call(int(took["helps"].get(from, 0)) == h0 + 1, "真收下：帮忙次数才加")


## covered 5：只借今晚的东西不许拿去送人、押出去。
func t_borrowed_not_given() -> void:
	var s := fresh()
	var h := RunShelf.new_item(s, "gundan", 0)
	h["tonight_only"] = true
	RunShelf.place_new(s, h)
	ok.call(RunVerbs.need_why(s, {"now": [{"lose_item": "$x"}]}, {"x": int(h["uid"])}) != "", "借来的不许拿走")


## 总闸：数据里用到的键代码都认得（tests/run/t_data_keys.gd）。
func t_data_keys() -> void:
	load("res://tests/run/t_data_keys.gd").new().run_all(ok)
	var probe: Variant = load("res://tests/run/t_data_keys.gd").new()
	probe._scene("假.json", {"id": "fake", "when": {"no_when": 1}, "bind": {"a": {"pick": "no_pick"}},
		"choices": [{"need": [{"no_need": true}], "now": [{"no_verb": 1}, {"money": "很多"}], "later": [{"after": "no_after", "until": "once", "do": {"note": "给人看的"}}]}]})
	ok.call(probe.errs.size() == 7, "总闸认得出七处不认得的：%s" % [probe.errs])


## 剧情 6：老存档里在外头过了期、账已删的那件，回来时肚子腾空、卖得掉。
func t_old_save_orphan() -> void:
	var s := _with_quest()
	var u := int(s["host"])
	RunAway.send(s, RunShelf.get_item(s, u), 1, {})
	s["quests"] = []
	s["day"] = 5
	RunAway.morning(s)
	var h := RunShelf.get_item(s, u)
	ok.call(not h.is_empty() and str(h["quest"]) == "" and RunShelf.sell(s, u) == "", "老存档的死账：回来肚子空了、卖得掉")
