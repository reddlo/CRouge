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
	ok(str(b["need_text"]) == "Be %d heavier to fill tonight. Less as water rises." % line, "need_text 现成的话")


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
	ok(str(v["quests"][0]["due_text"]) == "Deliver by tomorrow night" and str(v["quests"][0]["gain_text"]).begins_with("Deliver it to get"), "期限和报酬写成人话 %s / %s" % [v["quests"][0]["due_text"], v["quests"][0]["gain_text"]])
	s["phase"] = "event"
	RunEvents.start_delivery(s, int(h["uid"]), "changding")
	var b := RunEvents.body(s)
	ok(b["choices"].any(func(c): return str(c["text"]) == "Keep it and deliver later" and c["marks"] == ["(You keep the delivery)"]), "交货页「先不交」写清楚")
	var r := RunFlow.act(s, {"do": "choose", "i": 0})
	ok(r["ok"] and r["state"]["quests"].is_empty(), "背包里的委托交得掉")


## 4. 木板的数按当天涨，第 6 天的定桩板不再是 28 重；同一块铺下的每天重算。
func p_plank_scale() -> void:
	var nums := []
	for d in [1, 3, 6, 8]:
		var tx := SysText.plank_text("dingban", d)
		var m := RegEx.create_from_string("固定这一段 (\\d+) 重量").search(tx)
		nums.append(int(m.get_string(1)) if m else 0)
	ok(nums[2] > 28 and nums[0] < nums[1] and nums[1] < nums[2] and nums[2] < nums[3], "定桩板的数跟着天数涨 %s" % str(nums))
	var db := RunSys.db()
	var PL := preload("res://src/systems/planks.gd")
	var a: Array = PL.lay([{"id": "dingban", "seg": 2}], 3, db)
	var b: Array = PL.lay([{"id": "dingban", "seg": 2}], 7, db)
	ok(int(b[0]["tier"]) > int(a[0]["tier"]) and int(b[0]["def"]["cells"]) > int(a[0]["def"]["cells"]), "同一块板第 7 天比第 3 天等级高、按大物品算")


## 6. 路边战斗的难度标签（12-29 改）：按「对面家当 ÷ 我架上家当」当场算，不到 1.05 简单、不到 1.55 普通、再往上困难。
func p_wild_weight_tier() -> void:
	var s := RunFlow.new_run(41, "plain", 0, {"runs": 2})
	s["day"] = 7
	var w := {"heft": {"7": "轻"}}
	var same: Array = s["shelf"].map(func(h): return {"id": h["id"], "tier": int(h["tier"])})
	var mine := RunFoes.wild_weight(s, w, {"items": same})
	ok(mine == "Easy", "跟我方一样重的写简单：%s" % mine)
	var big := {"items": [{"id": "gunqiu", "tier": 3}, {"id": "gunqiu", "tier": 3}]}
	ok(RunFoes.wild_weight(s, w, big) == "Hard", "一排 4 级对我方 1 级写困难：%s" % RunFoes.wild_weight(s, w, big))
	for h in s["shelf"]:
		h["tier"] = 2
	var base := RunFoes.heft_points(s["shelf"])
	var mid := {"items": s["shelf"].map(func(h): return {"id": h["id"], "tier": 2}) + [{"id": "gundan", "tier": 0}]}
	var pct := RunFoes.heft_points(mid["items"]) * 100 / base
	ok(pct >= 105 and pct < 155 and RunFoes.wild_weight(s, w, mid) == "Normal", "对面家当是我的 %d%% 写普通：%s" % [pct, RunFoes.wild_weight(s, w, mid)])
	ok(RunFoes.wild_weight(s, w) == "Easy", "没给对面那一排时退回旧表")
	var opt := RunMap._wild(s)
	ok(str(opt["weight"]) != "", "地图上的路边战斗带标签")


## 7. 几处字。
func p_words() -> void:
	ok(RunWords.shop_name("挨个儿") == "Hoop's Shop" and RunWords.shop_name("一堆") == "The Beans' Shop" and RunWords.shop_name("隔代") == "The Boxes' Shop", "店名用所有格：%s" % RunWords.shop_name("挨个儿"))
	ok(RunWords.qty(2) == "2", "数用阿拉伯数字")
	var s := RunFlow.new_run(51, "plain", 0, {"runs": 2})
	s["day"] = 5
	for l in RunNight.tomorrow_lines(s):
		ok(not str(l).ends_with("：") or RunNight.tomorrow_lines(s).size() > 1, "明天是第几天后面不空着：%s" % l)
	var tx := SysText.plank_text("chenban", 3)
	ok(not tx.contains("一些"), "吞食板写出数：%s" % tx)


## 8. 顶板两个选项写清得失：站正是装水慢，站歪写出倍数；之后的得失也写。
func p_arch_marks() -> void:
	var s := RunFlow.new_run(61, "plain", 0, {"runs": 2})
	var sc: Dictionary = RunData.cached_json("res://data/story/scenes/dianzi_rest.json", {})
	var m0: Array = RunMarks.of_choice(s, sc["choices"][0]["now"], {}, sc["choices"][0]["later"])
	var m1: Array = RunMarks.of_choice(s, sc["choices"][1]["now"], {}, sc["choices"][1]["later"])
	ok(m0 != m1, "两个顶板选项写的不一样：%s / %s" % [m0, m1])
	ok(str(m0[0]).contains("fill slower"), "站正写装水慢：%s" % str(m0))
	ok(str(m1[0]).contains("Your Outer zone counts x4"), "站歪写出外侧倍数（盲评 12-27 只写外侧）：%s" % str(m1))
	ok(m1.any(func(x): return str(x).begins_with("-Starting tomorrow")), "之后的得失也写：%s" % str(m1))
	var before: int = s["switches"].size()
	RunVerbs._arch(s, "prop_lean")
	ok(s["switches"].size() == before + 2 and s["switches"][-2]["v"] == [2, 3, 4], "顶板照同一份开关拨")


## 协调者 12-27：接委托的小字先写送给谁，再写路上装在哪。
func p_quest_in_mark() -> void:
	var s := RunFlow.new_run(71, "plain", 0, {"runs": 2})
	var q := RunQuests.by_id("changding", s)
	var m := RunMarks.of(s, {"quest_in": {"quest": int(q["no"]), "into": "pick"}}, {})
	ok(m.begins_with("+New delivery: %s" % q["name"]) and m.contains("It rides in a big item of yours"), "接委托写送给谁、装在哪：%s" % m)


## 协调者 12-27：「今天多卖某类」只抽当天能出的货里至少 5 件的类；第一局第 1 天快进只剩 1 件，不许抽到。
func p_fam_trait_pool() -> void:
	var bad := 0
	var miss := 0
	for k in 30:
		var s := RunFlow.new_run(200 + k, "plain", 0, {"runs": 0})
		if k % 2 == 1:
			RunFlow.start_day(s)  # 第 1 天和第 2 天各一半
		var pool := RunPool.goods_pool(s)
		var rng0: Dictionary = s["rng"].duplicate()
		var f := RunTraits.pick_fam(s, [])
		ok(s["rng"].get("shop") == rng0.get("shop"), "抽类不动出货的随机流")
		if f != "" and RunTraits.fam_count(pool, f) < RunTraits.FAM_MIN_POOL:
			bad += 1
		var t: Dictionary = s.duplicate(true)
		RunAct._enter_shop(t, "晒两天", "")
		var tr: Dictionary = t["now"]["trait"]
		if not tr.is_empty() and t["now"]["goods"].filter(func(g): return RunTraits.fam_count([g["id"]], str(tr["fam"])) == 1).size() < RunTraits.FAM_SHARE:
			miss += 1
	ok(bad == 0 and miss == 0, "第一局头两天抽到的类都凑得出（抽到不足 5 件的 %d 次，没凑出三件 %d 次）" % [bad, miss])
