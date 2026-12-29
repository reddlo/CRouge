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
	ok(str(v["top"]["opens"].get("nest", "")) == "Opens on day 3" and not v["top"]["opens"].has("merge"), "第二天 top.opens 写肚子第三天开 %s" % str(v["top"]["opens"]))
	var cards: Array = v["shelf"]["items"]
	ok(not cards.is_empty() and str(cards[0].get("belly_lock", "")) == "Opens on day 3", "第二天 卡上肚子那格写第三天开")
	var host := RunShelf.new_item(s, "hulupiao", 0)
	RunShelf.place_new(s, host)
	var g: Dictionary = s["shelf"][0]
	var r := RunFlow.act(s, {"do": "nest", "uid": int(g["uid"]), "into": int(host["uid"])})
	ok(not r["ok"] and str(r["error"]) == "Opens on day 3", "第二天 拖进肚里报第三天开（%s）" % str(r["error"]))
	var s1 := first(1)
	ok(str(RunFlow.view(s1)["top"]["opens"].get("merge", "")) == "Opens on day 2", "第一天 合档写第二天开")
	var s3 := first(3)
	var v3 := RunFlow.view(s3)
	ok(not v3["top"]["opens"].has("nest") and v3["shelf"]["items"][0].get("belly_lock") == null, "第三天 肚子开了，不再写")
	ok(RunFlow.view(RunFlow.new_run(6, "plain", 0, {"runs": 1}))["top"]["opens"].is_empty(), "第二局起 top.opens 空")


## 第 12 条：托付牌上写的块数就是交到时真拿到的（底钱加剧情另给的）。
func p_quest_gain_real() -> void:
	var bad: Array = []
	for n in RunQuests.all():
		var q := RunQuests.by_n(int(n))
		var s := RunFlow.new_run(int(n), "plain", 0, {"runs": 2})
		s["day"] = 3
		var placed := false
		for id in ["menkan", "dadutan", "hulupiao", "yaxiangdi", "guogai", "lengbandeng", "gundan"]:
			var h := RunShelf.new_item(s, id, 0)
			if RunShelf.place_new(s, h) != "":
				continue
			if RunVerbs.quest_in(s, int(h["uid"]), int(n)) == "":
				placed = true
				break
		if not placed:
			continue
		var r: Dictionary = s["quests"][-1]
		var shown := ""
		for c in RunView.quests(s):
			if int(c["uid"]) == int(r["uid"]):
				shown = str(c["gain"])
		s["phase"] = "event"
		s["now"] = {"after": []}
		var m0 := int(s["money"])
		RunVerbs.deliver(s, int(r["uid"]), str(r["id"]))
		var got := int(s["money"]) - m0
		if not shown.begins_with(Plural.of(got, "coin")):
			bad.append("%s 牌上「%s」实给 %d" % [q.get("name", ""), shown, got])
	ok(bad.is_empty(), "托付牌写实给的总数：%s" % "；".join(bad.slice(0, 5)))


## 第 9 条：清早那一屏进 view：开了什么、一句话；第五族写「以后摊上会多出」。看完 morning_read 才清。
## 23-tutorial 改：清早只说今天多了什么，一天一页；怎么做、对着哪件试交给第一局的逐步提示，这里不再给。
func p_morning_screen() -> void:
	var s := RunFlow.new_run(21, "plain", 0, {})
	s["day"] = 1
	RunShelf.place_new(s, RunShelf.new_item(s, "menkan", 0))
	RunShelf.place_new(s, RunShelf.new_item(s, "menkan", 0))
	RunFlow.start_day(s)
	var m: Variant = RunFlow.view(s)["top"]["morning"]
	ok(m is Dictionary and m["items"].any(func(x): return str(x["what"]) == "merge"), "清早 第二天讲合档 %s" % str(m))
	if m is Dictionary:
		var it: Dictionary = m["items"].filter(func(x): return str(x["what"]) == "merge")[0]
		ok(str(it["line"]) != "" and int(it["try_uid"]) == 0 and str(it["try_text"]) == "", "清早 合档只有一句话，不带「现在就能试」（怎么做归逐步提示）")
		ok((m["items"] as Array).size() == 1, "清早 第二天只有一页（装水、帮忙那两页挪到真碰上的时候）：%d 页" % (m["items"] as Array).size())
	var r := RunFlow.act(s, {"do": "morning_read"})
	ok(r["ok"] and RunFlow.view(r["state"])["top"]["morning"] == null, "清早 看完 morning_read 才清")
	var s3: Dictionary = r["state"]
	s3["fam5"] = "捞"
	s3["fam5_day"] = 3
	s3["day"] = 3
	RunFlow.start_day(s3)
	var m4: Variant = RunFlow.view(s3)["top"]["morning"]
	ok(m4 is Dictionary and m4["items"].any(func(x): return str(x["what"]) == "fam5" and str(x["line"]).contains("Fishing")), "清早 第五族写以后商店里会多出（类型名用大白话） %s" % str(m4))
	var s2 := RunFlow.new_run(22, "plain", 0, {})
	s2["day"] = 2
	RunFlow.start_day(s2)
	var m3: Variant = RunFlow.view(s2)["top"]["morning"]
	ok(m3 is Dictionary and m3["items"].filter(func(x): return str(x["what"]) == "nest").size() == 1 and not m3["items"].any(func(x): return str(x["what"]) == "quest"), "清早 第三天肚子一次讲完（套和托付一条）")


## 第 17 条：今晚的对手就是收件人时，傍晚前那页能当面交；走一遍收的人的话再回到傍晚前，战斗不变。
func p_deliver_to_foe() -> void:
	var s := RunFlow.new_run(31, "plain", 0, {"runs": 2})
	s["day"] = 4
	var q: Dictionary = {}
	var h: Dictionary = {}
	for n in RunQuests.all():
		var qq := RunQuests.by_n(int(n))
		var to := str(qq.get("to", ""))
		if to == "" or to == "没写" or to == "任选" or not s["cast"].has(to):
			continue
		for id in ["menkan", "dadutan", "hulupiao", "yaxiangdi", "guogai"]:
			var x := RunShelf.new_item(s, id, 0)
			if RunShelf.place_new(s, x) == "" and RunVerbs.quest_in(s, int(x["uid"]), int(n)) == "":
				q = qq
				h = x
				break
		if not q.is_empty():
			break
	ok(not q.is_empty(), "当面交 找得到一件收件人在场的托付")
	if q.is_empty():
		return
	var foe := RunFoes.prefab_of(s, 4, str(q["to"]))
	if foe.is_empty():
		foe = {"name": str(q["to"]), "kind": "住户", "origin": "住户", "hint": "", "items": [{"id": "gundan", "tier": 0, "cell": 1}], "line": ""}
	s["tonight"] = foe
	RunNight.enter_rack(s)
	var v := RunFlow.view(s)
	var list: Array = v["body"].get("deliver", [])
	ok(list.size() == 1 and int(list[0]["uid"]) == int(h["uid"]) and str(list[0]["to"]) == str(q["to"]), "当面交 傍晚前那页列出能交给今晚对手的 %s" % str(list))
	var m0 := int(s["money"])
	var items0: Array = s["tonight"]["items"].duplicate(true)
	var r := RunFlow.act(s, {"do": "deliver", "uid": int(h["uid"])})
	ok(r["ok"] and str(r["state"]["phase"]) == "event", "当面交 进交货那页 %s" % str(r.get("error", "")))
	var st: Dictionary = r["state"]
	for k in 12:
		if str(st["phase"]) != "event" and str(st["phase"]) != "pick":
			break
		var b := RunEvents.body(st) if str(st["phase"]) == "event" else {}
		var a := {"do": "choose", "i": 0} if str(st["phase"]) == "event" and not b.get("choices", []).is_empty() else ({"do": "pick", "i": 0} if str(st["phase"]) == "pick" else {"do": "next"})
		var r2 := RunFlow.act(st, a)
		if not r2["ok"]:
			break
		st = r2["state"]
	ok(str(st["phase"]) == "rack", "当面交 走完回到傍晚前（%s）" % st["phase"])
	ok(st["quests"].is_empty() and int(st["money"]) > m0, "当面交 交了、拿到钱")
	ok(st["tonight"]["items"] == items0 and str(st["tonight"]["name"]) == str(q["to"]), "当面交 战斗不变")
	var hv: Dictionary = RunData.cached_json("res://data/story/handover.json", {}).get("people", {}).get(str(q["to"]), {})
	if not hv.is_empty():
		ok(st["news"].any(func(n): return str(n["text"]) == str(hv["text"])), "当面交 它当面收下说 handover 那句")
	ok(RunFlow.view(st)["body"].get("deliver", []).is_empty(), "当面交 交过的不再列")


## 剧情线第三轮的字：清早一屏用 teach.json；当面交说 handover 那句；托付交到排 later；招呼 when.open；交货页不拿 carry 开场。
func p_story_round3() -> void:
	var s := RunFlow.new_run(41, "plain", 0, {})
	s["day"] = 1
	RunFlow.start_day(s)
	var m: Dictionary = s["morning"]
	var teach: Dictionary = RunData.cached_json("res://data/story/teach.json", {})["topics"]
	ok(str(m["items"][0]["line"]) == str(teach["merge"]["text"]) and str(m["items"][0]["pic"]) == str(teach["merge"]["pic"]) and str(m["items"][0]["who"]) == str(teach["merge"].get("who", "")), "剧情 清早一屏用 teach.json 的字")
	# 托付交到以后排上 later：门槛那句第二天清早出
	var s2 := RunFlow.new_run(42, "plain", 0, {"runs": 2})
	s2["day"] = 3
	var q := RunQuests.by_id("menkan")
	var placed := false
	for id in ["dadutan", "hulupiao", "yaxiangdi", "guogai"]:
		var h := RunShelf.new_item(s2, id, 0)
		if RunShelf.place_new(s2, h) == "" and RunVerbs.quest_in(s2, int(h["uid"]), int(q["no"])) == "":
			placed = true
			s2["now"] = {"after": []}
			RunVerbs.deliver(s2, int(h["uid"]), "menkan")
			break
	var said: Array = q.get("later", []).filter(func(l): return str(l.get("after", "")) == "next_morning").map(func(l): return str(l.get("say", {}).get("text", "")))
	ok(placed and not said.is_empty() and s2["later"].any(func(e): return str(e.get("after", "")) == "next_morning" and said.has(str(e.get("say", {}).get("text", "")))), "剧情 托付交到以后排上第二天清早那句")
	# 招呼 when.open
	var s3 := RunFlow.new_run(43, "plain", 0, {})
	s3["day"] = 2
	s3["step"] = 1
	ok(RunWords._when(s3, {"open": "nest"}) == "", "剧情 肚子没开，招呼不提")
	s3["day"] = 3
	ok(RunWords._when(s3, {"open": "nest"}) != "", "剧情 肚子开了，招呼能说")
	ok(RunStoryKeys.build()["when"].has("open"), "剧情 名单里有 when.open")
	# 交货页：不拿 carry 开场
	var s4 := RunFlow.new_run(44, "plain", 0, {"runs": 2})
	s4["day"] = 3
	for id in ["dadutan", "hulupiao", "yaxiangdi", "guogai"]:
		var h4 := RunShelf.new_item(s4, id, 0)
		if RunShelf.place_new(s4, h4) == "" and RunVerbs.quest_in(s4, int(h4["uid"]), int(q["no"])) == "":
			s4["phase"] = "event"
			RunEvents.start_delivery(s4, int(h4["uid"]), "menkan")
			var carry: Array = q.get("carry", [])
			var b := RunEvents.body(s4)
			ok(carry.is_empty() or not b["lines"].any(func(l): return str(l["text"]) == str(carry[0]["text"])), "剧情 交货页不拿路上那句开场")
			break


## 第四节：这天没进过摊，傍晚前货郎路过：三件、按当天的价、不能重看，走开才到傍晚前；单独的随机流，不动摊子的次序。
func p_peddler() -> void:
	var s := RunFlow.new_run(51, "plain", 0, {"runs": 2})
	s["step"] = int(RunEconomy.e("steps"))
	s["phase"] = "event"
	s["now"] = {"after": []}
	var shop_k := int(s["rng"].get("shop", 0))
	RunFlow.end_step(s)
	ok(str(s["phase"]) == "shop" and bool(s["now"].get("peddler", false)), "货郎 没进过摊，傍晚前货郎路过")
	ok(s["now"]["goods"].size() == 3, "货郎 三件")
	ok(int(s["rng"].get("shop", 0)) == shop_k and int(s["rng"].get("peddler", 0)) > 0, "货郎 走单独的流，摊子的计数不动")
	var v := RunFlow.view(s)
	ok(bool(v["body"]["peddler"]) and int(v["body"]["reroll"]) == 0 and not bool(v["body"]["reroll_ok"]) and str(v["body"]["reroll_why"]) == "Can't reroll a peddler" and not v["can"].has("reroll"), "货郎 不能刷新，reroll 给 0 不给 null")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var bot_a: Dictionary = BotSmart.decide(v, s, rng)
	ok(not bot_a.is_empty() and str(bot_a.get("do", "")) != "reroll", "货郎 会摆的自动玩家看这一页不报错、不去刷新 %s" % str(bot_a))
	var g: Dictionary = s["now"]["goods"][0]
	ok(int(g["price"]) == RunStalls.price(s, str(s["now"]["keeper"]), str(g["id"]), int(g["tier"])), "货郎 按当天的价")
	ok(not RunFlow.act(s, {"do": "reroll"})["ok"], "货郎 重看被拒")
	var r := RunFlow.act(s, {"do": "leave"})
	ok(r["ok"] and str(r["state"]["phase"]) == "rack", "货郎 走开以后到傍晚前")
	var s2 := RunFlow.new_run(52, "plain", 0, {"runs": 2})
	RunAct._enter_shop(s2, "浅浅")
	s2["step"] = int(RunEconomy.e("steps"))
	s2["now"]["after"] = []
	RunFlow.end_step(s2)
	ok(str(s2["phase"]) == "rack", "货郎 这天进过摊就不来")
	var s3 := RunFlow.new_run(53, "plain", 0, {"runs": 2})
	s3["money"] = 44
	ok(str(RunFlow.view(s3)["top"]["money_note"]) == "44 coins, only 20 count", "钱 超过封顶写明只算多少")
	s3["money"] = 12
	ok(str(RunFlow.view(s3)["top"]["money_note"]) == "", "钱 没超不写")


## 第 10 条：小板写比当晚住户轻、差不多还是沉（按模拟台的胜率）；别的去处是空串。
func p_wild_weight() -> void:
	var s := RunFlow.new_run(61, "plain", 0, {"runs": 2})
	s["day"] = 3
	s["tonight"] = {"name": "x", "kind": "住户", "band": "中", "items": []}
	ok(RunFoes.wild_weight(s, {"heft": {"3": "轻", "4": "沉"}}) == "Easy", "路边战斗 读 heft 那一天：轻写简单")
	ok(RunFoes.wild_weight(s, {"heft": {"3": "差不多"}}) == "Normal", "路边战斗 差不多写普通")
	ok(RunFoes.wild_weight(s, {"heft": {"1": "轻", "4": "沉"}}) == "Hard", "路边战斗 没有那天取最近一天：沉写困难")
	ok(RunFoes.wild_weight(s, {"win": {"3": 80}}) == "", "路边战斗 没有 heft 写空串")
	var seen_wild := false
	for seed in 20:
		var st := RunFlow.new_run(600 + seed, "plain", 0, {"runs": 2})
		for o in RunMap.roll_options(st):
			if str(o["kind"]) == RunMap.KIND_WILD:
				seen_wild = true
				if not ["Easy", "Normal", "Hard", ""].has(str(o["weight"])):
					ok(false, "野物 路口小板写了轻重 %s" % str(o["weight"]))
			elif str(o["weight"]) != "":
				ok(false, "野物 别的去处 weight 是空串")
	ok(seen_wild, "野物 路口出过小板")


## 第 5 条：卡上★那行走 PhraseStar.star_line，空的给 null，到了★档也是 null，terms 并进卡。
func p_star_line() -> void:
	var bad: Array = []
	var n := 0
	for id in RunData.items():
		var it := RunData.item(str(id))
		if not it.get("star") is Dictionary:
			continue
		for tier in 4:
			var c := RunCards.card({"uid": 0, "id": str(id), "tier": tier})
			var sl := PhraseStar.star_line(str(id), tier)
			var want: Variant = null if sl.is_empty() or str(sl.get("text", "")) == "" else str(sl["text"])
			var got: Variant = null if c["star"] == null else str(c["star"]["text"])
			if got != want or (c["star"] != null and (bool(c["star"]["on"]) or str(c["star"]["text"]).strip_edges() == "")):
				bad.append("%s 档%d：%s / %s" % [id, tier, str(got), str(want)])
			if c["star"] != null:
				n += 1
				for x in sl.get("terms", []):
					if not c["terms"].has(x):
						bad.append("%s 档%d 缺词 %s" % [id, tier, str(x)])
	ok(n > 0 and bad.is_empty(), "★行用引擎出口（%d 张）：%s" % [n, "；".join(bad.slice(0, 5))])


## 第 18 条：战后每件落多少用 LogRead.falls：n 是自己落的，goo 是糊掉下来的，顶给对面的气不算。
func p_shares_falls() -> void:
	var s := RunFlow.new_run(71, "plain", 0, {})
	var side := {"items": [{"id": "gundan", "tier": 0, "cell": 1}]}
	var log := [
		{"i": 0, "t": 10, "k": "落", "s": "0:1", "c": -1, "o": "方", "n": 10, "ch": 0, "lv": 0},
		{"i": 1, "t": 20, "k": "落", "s": "0:1", "c": -1, "o": "软", "n": 6, "ch": 0, "lv": 0, "x": {"how": "糊掉下来"}},
		{"i": 2, "t": 30, "k": "落", "s": "0:1", "c": -1, "o": "气", "n": 9, "ch": 0, "lv": 0},
	]
	var sh: Array = RunResult._shares(s, side, log, 0)
	ok(sh.size() == 1 and int(sh[0]["n"]) == 10 and int(sh[0]["goo"]) == 6, "战后 落 10、另有糊掉下来 6、气不算 %s" % str(sh))
