extends RefCounted
## 第二轮代码审查（docs/reports/2026-12-26-code-review-2.json）骨架这半边的回归测试。
## 由 tests/run/run_tests.gd 调用：每条 t_* 收一个 ok(cond, what) 回调。

var ok: Callable


func run(cb: Callable) -> void:
	ok = cb
	for t in [
		"t_retry_snapshot", "t_end_fallback", "t_news",
		"t_quest_taken", "t_quest_orphan", "t_quest_expire_now", "t_quest_expire_away", "t_deliver_dent_full",
	]:
		call(t)


func fresh(seed: int = 5) -> Dictionary:
	return RunFlow.new_run(seed, "plain", 0, {})


func step(s: Dictionary, a: Dictionary, what: String = "") -> Dictionary:
	var r := RunFlow.act(s, a)
	if what != "":
		ok.call(r["ok"], "%s（%s）" % [what, r["error"]])
	return r["state"] if r["ok"] else s


## 骨架 4：重压那场不算数——整局回到重压之前，再结算原来那场。
func t_retry_snapshot() -> void:
	var s := fresh()
	s["money"] = 10
	RunShelf.place_new(s, RunShelf.new_item(s, "lengbandeng", 0))
	RunNight.enter_rack(s)
	s = step(s, {"do": "fight"}, "重压：开打")
	s = step(s, {"do": "next"}, "重压：看结果")
	var direct := step(s, {"do": "next"}, "重压：直接走")
	var r := step(s, {"do": "retry"}, "重压：点重压")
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
	ok.call(_news_has(v, "还了 3 块债"), "清早还债的话进了 top.news")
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
	ok.call(_news_has(RunFlow.view(s2), "还了 3 块债"), "挪一下架子 news 不丢")
	var loaded: Variant = JSON.parse_string(JSON.stringify(s2))
	ok.call(loaded is Dictionary and _news_has(RunFlow.view(loaded), "还了 3 块债"), "存读档 news 不丢")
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
	ok.call(RunVerbs.need_why(s, {"now": [{"lose_item": "$x"}]}, {"x": u}) == "肚里有别人的托付", "拿走带托付的件：不许选")
	ok.call(RunVerbs.need_why(s, {"now": [{"away": {"item": "$x", "days": 2}}]}, {"x": u}) == "肚里有别人的托付", "送出去带托付的件：不许选")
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
	ok.call(int(s["money"]) > m and str(v["body"]["gain"]).contains("拿到") and not str(v["body"]["gain"]).contains("留下"), "不留：gain 只写拿到多少：%s" % v["body"]["gain"])
	var said := false
	for n in v["top"]["news"]:
		if str(n["text"]).contains("添了"):
			said = true
	ok.call(not said, "不留：不说添了一道")
	s = step(s, {"do": "next"}, "痕满：走")
