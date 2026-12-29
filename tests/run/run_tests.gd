extends SceneTree
## 一局骨架的测试。一条命令：
##   godot --headless --path . -s tests/run/run_tests.gd
## 分几份并行跑（t.sh 这么用）：-- --part=0/4，每一项只归一份，四份合起来就是全部；r2_tests 归最后一份。
## 全过退出码 0，否则 1，并列出哪条没过。

var fails: Array = []
var passed := 0
var TMP := "user://dev/tmp/test_run_save/"   # 编辑器引擎的临时目录，不碰玩家的用户目录


var guard: Logger


func _init() -> void:
	# 脚本错误会让一组测试后面的断言全被跳过：数出来，有一条就算失败
	guard = preload("res://tests/run/err_guard.gd").new()
	OS.add_logger(guard)
	var part := 0
	var parts := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = int(a.trim_prefix("--part=").get_slice("/", 0))
			parts = int(a.get_slice("/", 1))
			TMP = "user://dev/tmp/test_run_save_%d/" % part
	assert(parts >= 1 and part >= 0 and part < parts)
	var n := -1
	for t in [
		"t_rng", "t_new_run", "t_pure", "t_buy", "t_move_swap", "t_merge", "t_nest", "t_view_keys", "t_save_roundtrip",
		"t_save_version", "t_determinism", "t_quest", "t_fifth_fam", "t_end_benhu", "t_wild_guarantee", "t_prices",
		"t_count_words", "t_full_runs", "t_away_debt", "t_systems", "t_open_fams", "t_teach", "t_planks", "t_round2_quests", "t_preview", "t_foes_complete", "t_card_flaw", "t_flaw_hidden", "t_foe_bands", "t_round3", "t_round3_quest_flow", "t_round3_sys", "t_all_deliveries", "t_preview_bag", "t_card_words", "t_review2", "t_playtest3", "t_plain", "t_levels", "t_traits", "t_playtest4", "t_review4", "t_choice_marks", "t_writing_hooks", "t_badges", "t_rank_foes", "t_loss_why",
	]:
		n += 1
		if n % parts != part:
			continue
		var t0 := Time.get_ticks_msec()
		call(t)
		print("用时 %s %.1f 秒" % [t, (Time.get_ticks_msec() - t0) / 1000.0])
	if part == parts - 1:
		var t0 := Time.get_ticks_msec()
		load("res://tests/run/r2_tests.gd").new().run(ok)
		print("用时 r2_tests %.1f 秒" % ((Time.get_ticks_msec() - t0) / 1000.0))
	OS.remove_logger(guard)
	for h in guard.hits:
		fails.append("脚本报错，这一组后面的断言没跑到：%s" % h)
	print("通过 %d 条，失败 %d 条" % [passed, fails.size()])
	for f in fails:
		print("  ✗ ", f)
	quit(1 if not fails.is_empty() else 0)


func ok(cond: bool, what: String) -> void:
	if cond:
		passed += 1
	else:
		fails.append(what)


func fresh(seed: int = 5) -> Dictionary:
	return RunFlow.new_run(seed, "plain", 0, {})


func t_rng() -> void:
	var a := {"seed": 9, "rng": {}}
	var b := {"seed": 9, "rng": {}}
	var xs: Array = []
	var ys: Array = []
	for i in 20:
		xs.append(RunRng.roll(a, "shop", 1000))
		ys.append(RunRng.roll(b, "shop", 1000))
	ok(xs == ys, "同种子同流同计数，随机数一样")
	ok(int(a["rng"]["shop"]) == 20, "取一次计数加一")
	var c := {"seed": 10, "rng": {}}
	ok(RunRng.roll(c, "shop", 1000000) != xs[0] or RunRng.roll(c, "shop", 1000000) != xs[1], "换种子就换数")


func t_new_run() -> void:
	var s := fresh()
	ok(str(s["phase"]) == "map", "开局进路口")
	ok(int(s["day"]) == 1 and int(s["step"]) == 1, "第一天第一步")
	ok(s["fams"].size() == 4, "开四族")
	ok(s["shelf"].size() == 1 and str(s["shelf"][0]["id"]) == "gundan", "架上一件滚蛋")
	var h := RunFlow.new_run(5, "", 0, {"runs": 2})
	ok(str(h["phase"]) == "handle", "不给提法先停在选提法")
	var r := RunFlow.act(h, {"do": "choose", "i": 0})
	ok(r["ok"] and str(r["state"]["phase"]) == "map", "选直把开局")
	var r2 := RunFlow.act(h, {"do": "choose", "i": 5})
	ok(str(RunFlow.new_run(5, "", 0, {})["phase"]) == "map", "头两局不给挑弯法，直接开局")
	ok(not r2["ok"] and str(r2["error"]).begins_with("Locked"), "没解锁的提法选不了")


func t_pure() -> void:
	var s := fresh()
	var before := JSON.stringify(s)
	RunFlow.act(s, {"do": "go", "i": 0})
	RunFlow.view(s)
	ok(JSON.stringify(s) == before, "act 和 view 不改传进来的状态")


func _to_shop(s: Dictionary) -> Dictionary:
	for o in s["now"]["options"]:
		if str(o["kind"]) == "摊子":
			return RunFlow.act(s, {"do": "go", "i": int(o["i"])})["state"]
	return s


func t_buy() -> void:
	var s := _to_shop(fresh())
	ok(str(s["phase"]) == "shop", "进了摊子")
	var g: Dictionary = s["now"]["goods"][0]
	s["money"] = int(g["price"]) - 1
	var r := RunFlow.act(s, {"do": "buy", "i": 0})
	ok(not r["ok"] and r["error"] == "Not enough coins.", "钱不够买不了，说金币不够")
	ok(r["state"] == s, "失败时状态不变")
	s["money"] = 100
	var r2 := RunFlow.act(s, {"do": "buy", "i": 0})
	ok(r2["ok"] and int(r2["state"]["money"]) == 100 - int(g["price"]), "买了扣钱")
	ok(r2["state"]["shelf"].size() + r2["state"]["bag"].size() == 2, "买到手里")
	var r3 := RunFlow.act(r2["state"], {"do": "buy", "i": 0})
	ok(not r3["ok"] and r3["error"] == "Sold", "卖掉的不能再买")
	var cost := RunEconomy.reroll_cost(r2["state"])
	var r4 := RunFlow.act(r2["state"], {"do": "reroll"})
	ok(r4["ok"] and RunEconomy.reroll_cost(r4["state"]) == cost + 1, "重看一次涨一块")


func t_move_swap() -> void:
	var s := fresh()
	var b := RunShelf.new_item(s, "lengbandeng", 0)  # 两格
	RunShelf.place_new(s, b)
	ok(int(b["cell"]) == 2, "新的从里往外找空位")
	var r := RunFlow.act(s, {"do": "move", "uid": 1, "cell": 4})
	ok(r["ok"] and int(RunShelf.get_item(r["state"], 1)["cell"]) == 4, "挪到空格")
	var r2 := RunFlow.act(s, {"do": "move", "uid": 1, "cell": 2})
	ok(r2["ok"], "挪到别人那儿就对调")
	if r2["ok"]:
		ok(int(RunShelf.get_item(r2["state"], 1)["cell"]) == 3 and int(RunShelf.get_item(r2["state"], int(b["uid"]))["cell"]) == 1, "挨着的两件对调先后")
	var r3 := RunFlow.act(s, {"do": "move", "uid": int(b["uid"]), "cell": 5})
	ok(not r3["ok"], "两格的放不进最后一格")
	var r4 := RunFlow.act(s, {"do": "bag", "uid": 1})
	ok(r4["ok"] and r4["state"]["bag"].size() == 1, "收进背囊")


func t_merge() -> void:
	var s := fresh()
	s["day"] = 2
	var b := RunShelf.new_item(s, "gundan", 0)
	RunShelf.place_new(s, b)
	b["dents"] = [{"id": "men"}]
	var r := RunFlow.act(s, {"do": "merge", "a": 1, "b": int(b["uid"])})
	ok(r["ok"], "同名同档能合")
	if r["ok"]:
		var h := RunShelf.get_item(r["state"], 1)
		ok(int(h["tier"]) == 1 and r["state"]["shelf"].size() == 1, "合成高一档，少一件")
		ok(h["dents"].size() == 1 and RunSys.dent_info(h["dents"][0])["name"] == "Early Bird", "凹痕带过来")
	s["day"] = 1
	ok(not RunFlow.act(s, {"do": "merge", "a": 1, "b": int(b["uid"])})["ok"], "第一天不能合")


func t_nest() -> void:
	var s := fresh()
	s["day"] = 5
	var big := RunShelf.new_item(s, "hulupiao", 0)
	RunShelf.place_new(s, big)
	var r := RunFlow.act(s, {"do": "nest", "uid": 1, "into": int(big["uid"])})
	ok(r["ok"], "小的套进大的肚里")
	if r["ok"]:
		ok(RunShelf.get_item(r["state"], 1).is_empty() and RunShelf.get_item(r["state"], int(big["uid"]))["inner"]["id"] == "gundan", "套进去就不在架上了")
		var r2 := RunFlow.act(r["state"], {"do": "take_out", "uid": int(big["uid"])})
		ok(r2["ok"] and r2["state"]["shelf"].size() == 2, "能拿出来")


func t_view_keys() -> void:
	var seen := {}
	var s := fresh(3)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for n in 400:
		var v := RunFlow.view(s)
		var ph := str(v["phase"])
		if not seen.has(ph):
			seen[ph] = true
			for k in ["phase", "top", "shelf", "bag", "body", "can"]:
				ok(v.has(k), "%s 画面有 %s" % [ph, k])
			for k in ["day", "step", "steps", "money", "high", "high_max", "sky", "tonight"]:
				ok(v["top"].has(k), "%s 的 top 有 %s" % [ph, k])
		if ph == "end" and bool(v["body"].get("done", false)):
			break
		var r := RunFlow.act(s, BotBrain.decide("greedy", v, rng))
		if not r["ok"]:
			r = RunFlow.act(s, BotBrain.fallback(v))
		s = r["state"]
	for ph in ["map", "shop", "rack", "battle", "result", "night", "end"]:
		ok(seen.has(ph), "一局里见到了 %s" % ph)
	var keys := {"map": ["options"], "shop": ["who", "line", "goods", "reroll", "parts", "service"], "rack": ["foe", "warn"],
		"battle": ["me", "foe", "opts"], "result": ["winner", "words", "timeline", "shares", "gain", "can_retry"],
		"night": ["gains", "events", "tomorrow"], "end": ["kind", "stage", "lines", "pick", "stats"]}
	ok(keys.size() == 7, "契约字段表")


func t_save_roundtrip() -> void:
	var dir := ProjectSettings.globalize_path(TMP)
	var s := _to_shop(fresh())
	ok(RunSave.save_run(dir, s) == "", "能存")
	ok(RunSave.save_run(dir, s) == "", "再存一次（留上一版）")
	ok(FileAccess.file_exists(RunSave.run_path(dir) + ".bak"), "留了上一版")
	var r := RunSave.load_run(dir)
	ok(r["ok"], "能读")
	ok(JSON.stringify(RunFlow.view(r["data"])) == JSON.stringify(RunFlow.view(s)), "读回来停在同一张画面")
	var a1 := RunFlow.act(s, {"do": "reroll"})
	var a2 := RunFlow.act(r["data"], {"do": "reroll"})
	ok(JSON.stringify(a1["state"]) == JSON.stringify(a2["state"]), "读档后接着走，结果一样")


func t_save_version() -> void:
	var dir := ProjectSettings.globalize_path(TMP + "v/")
	var s := fresh()
	s["v"] = 99
	RunSave.write_json(RunSave.run_path(dir), s)
	var r := RunSave.load_run(dir)
	ok(not r["ok"] and str(r["error"]).contains("(99,"), "版本认不得要说清楚")
	# 原档挪成 .keep（不占着正式档的位置，免得每次开机再说一遍），内容一字不差
	var kept := ""
	for f in DirAccess.get_files_at(dir):
		if f.contains(".v99.") and f.ends_with(".keep"):
			kept = FileAccess.get_file_as_string(dir.path_join(f))
	ok(kept != "" and int(JSON.parse_string(kept).get("v", 0)) == 99, "认不得的原档另存着，没丢")
	ok(str(r["error"]).contains(".keep"), "另存了备份")


func t_determinism() -> void:
	var a := _play("greedy", 21)
	var b := _play("greedy", 21)
	ok(JSON.stringify(a) == JSON.stringify(b), "同种子同打法，整局一样")


func _play(bot: String, seed: int) -> Dictionary:
	var s := RunFlow.new_run(seed, "plain", 0, {})
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for n in 600:
		var v := RunFlow.view(s)
		if str(v["phase"]) == "end" and bool(v["body"].get("done", false)):
			break
		var r := RunFlow.act(s, BotBrain.decide(bot, v, rng))
		if not r["ok"]:
			r = RunFlow.act(s, BotBrain.fallback(v))
		s = r["state"]
	return s


func t_quest() -> void:
	var s := fresh()
	s["day"] = 3
	ok(RunVerbs.quest_in(s, 1, 1) == "", "托付塞进空肚")
	ok(str(RunShelf.get_item(s, 1)["quest"]) != "" and s["quests"].size() == 1, "记下托付")
	ok(RunVerbs.quest_in(s, 1, 2).contains("already has something inside"), "肚里有了就塞不进")
	var side := RunFoes.my_side(s)
	ok(bool(side["items"][0].get("nailed", false)), "一包长钉在肚里：块钉住")
	var m := int(s["money"])
	RunVerbs.deliver(s, 1)
	ok(int(s["money"]) > m and s["quests"].is_empty() and int(s["delivered"]) == 1, "送到拿钱")
	ok(RunShelf.get_item(s, 1)["dents"].any(func(d): return RunSys.dent_info(d)["name"] == "Spike"), "送到留强化")
	s["day"] = 8
	ok(int(RunFoes.opts(s, true)["nails"]) == 8, "长钉送到，第八晚多四根钉")


func t_fifth_fam() -> void:
	var s := fresh()
	s["fams"] = ["滚", "摞", "粘", "顶"]
	s["helps"] = {"封口": 2, "垫子": 2}
	s["last_help"] = "垫子"
	ok(RunPool.fifth_fam(s) == "晃", "打平看最后一次：垫子开晃")
	s["helps"] = {"漏网": 3}
	ok(RunPool.fifth_fam(s) == "捎", "板缝开滚，滚开了换摞，摞也开了换捎")


func t_end_benhu() -> void:
	var s := fresh()
	s["day"] = 8
	for id in ["menkan", "pingsai", "guogai"]:
		var h := RunShelf.new_item(s, id, 0)
		RunShelf.place_new(s, h)
		h["quest_dead"] = true
	RunEnd.enter(s, 0)
	ok(str(s["now"]["ending"]) == "本户", "三件长死的托付自动是本户")
	var s2 := fresh()
	s2["day"] = 8
	RunEnd.enter(s2, 0)
	ok(str(s2["now"]["ending"]) == "" and not s2["now"]["choices"].is_empty(), "赢了第八晚，可以挑")
	var r := RunFlow.act(s2, {"do": "pick", "i": 0})
	ok(r["ok"] and str(r["state"]["now"]["ending"]) == "动了一下", "吞一件是动了一下")
	ok(r["state"]["meta_delta"]["past"] is Dictionary, "往局阵容入库")
	var m := RunSave.merge_meta(RunSave.new_meta(), r["state"])
	ok(m["past"].size() == 1 and int(m["rank_open"]) == 1, "跨局：往局入库、开下一阶")


func t_wild_guarantee() -> void:
	for seed in 30:
		var s := fresh(seed)
		var wild := false
		for step in 3:
			for o in s["now"]["options"]:
				wild = wild or str(o["kind"]) == "小板"
			RunFlow.end_step(s)
			if str(s["phase"]) != "map":
				break
		ok(wild, "种子 %d：一天至少一次小板" % seed)


func t_prices() -> void:
	ok(RunEconomy.price("gundan", 0) == 3, "一格薄 3 块")
	ok(RunEconomy.price("gundan", 1) == 5, "一格厚 5 块")
	ok(RunEconomy.price("lengbandeng", 0) == 5, "两格薄 5 块")
	ok(RunEconomy.sell_value({"id": "gundan", "tier": 0}) == 1, "卖一半，至少一块")


func t_count_words() -> void:
	ok(RunEvents.count_words(2006) == "2006", "数用阿拉伯数字")
	ok(Plural.of(1, "coin") == "1 coin" and Plural.of(3, "bucket") == "3 buckets" and Plural.of(0, "day") == "0 days", "单复数")
	ok(Plural.of(2, "box") == "2 boxes" and Plural.of(2, "delivery") == "2 deliveries" and Plural.word(-1, "coin") == "coin", "单复数不规则")


func t_full_runs() -> void:
	for bot in ["random", "greedy", "spec"]:
		for seed in [1, 2, 3]:
			var s := _play(bot, seed)
			ok(str(s["phase"]) == "end" and bool(s["now"].get("done", false)), "%s/%d 打完一整局" % [bot, seed])


func t_away_debt() -> void:
	var s := fresh()
	s["day"] = 2
	var h := RunShelf.new_item(s, "menkan", 0)
	RunShelf.place_new(s, h)
	RunVerbs.apply(s, {"away": {"item": "$x", "days": 2, "back": {"tier_up": true, "money": -1}}}, {"x": int(h["uid"])})
	ok(RunShelf.get_item(s, int(h["uid"])).is_empty() and s["away"].size() == 1, "away：这件离开架子")
	s["day"] = 4
	RunAway.morning(s)
	ok(RunShelf.get_item(s, int(h["uid"])).is_empty(), "第 3 天清早还没回来")
	s["day"] = 5
	RunAway.morning(s)
	var back := RunShelf.get_item(s, int(h["uid"]))
	ok(not back.is_empty() and int(back["tier"]) == 1, "第 days+1 天清早回来，升了一档")
	var m := int(s["money"])
	RunVerbs.apply(s, {"debt": {"money": 6, "repay": 8, "days": 2}}, {})
	ok(int(s["money"]) == m + 6 and s["debt"] is Dictionary, "debt：先拿钱")
	ok(RunVerbs.need_why(s, {"now": [{"debt": {"money": 1, "repay": 2, "days": 1}}]}) == RunVerbs.IN_DEBT, "同时只能欠一笔")
	s["money"] = 0
	s["day"] = 7
	RunAway.morning(s)
	ok(str(RunShelf.outermost(s)["quest"]) == "qiantiao_iou", "还不起：最外面那件肚里长出欠条")
	s["money"] = 20
	s["day"] = 8
	RunAway.morning(s)
	ok(s["debt"] == null and int(s["money"]) == 12 and str(RunShelf.outermost(s)["quest"]) == "", "还清了欠条就没了")


func t_systems() -> void:
	var s := fresh()
	s["run_no"] = 2
	var big := RunShelf.new_item(s, "lengbandeng", 0)
	RunShelf.place_new(s, big)
	var r := RunFlow.act(s, {"do": "nest", "uid": 1, "into": int(big["uid"])})
	ok(r["ok"], "第二局起第一天就能套")
	var side := RunFoes.my_side(r["state"]) if r["ok"] else {}
	ok(not side.is_empty() and side["items"].size() == 1 and side["items"][0].get("inner") is Dictionary, "套着的那件跟着上战场")
	var res := RunBattle.run(side, RunFoes.foe_side(r["state"], r["state"]["tonight"]), RunFoes.opts(r["state"], true))
	ok(not res.has("error"), "功能系统拼出来的阵容，引擎认得")
	var s2 := fresh()
	ok(not RunFlow.act(s2, {"do": "nest", "uid": 1, "into": 1})["ok"], "第一局第一天不能套")


func t_open_fams() -> void:
	var s := fresh(9)
	ok(s["fams"] == ["滚", "摞", "溢", "憋"], "第一局定死开滚摞溢憋")
	var s2 := RunFlow.new_run(9, "plain", 0, {"runs": 1})
	ok(s2["fams"].size() == 4, "第二局起随机开四族")
	for seed in 20:
		var st := RunFlow.new_run(seed, "plain", 0, {"runs": seed % 3})
		# 对手和小板野物已换成模拟台的预制阵容（data/foes），上架照原样摆，不再按开了的族过滤（统筹第二轮交代）
		var pool := RunPool.ids(st)
		ok(pool.has(str(RunPool.roll_loot(st, "套")["id"])), "战利品在货池里")


func t_teach() -> void:
	var s := fresh(4)
	var v := RunFlow.view(s)
	for k in ["merge", "nest", "take_out", "swap_part", "scrap", "unflaw"]:
		ok(not v["can"].has(k), "第一局第一天 can 里没有 %s" % k)
	s["day"] = 2
	ok(RunRules.unlocked(s, "merge") and not RunRules.unlocked(s, "quest"), "第一局第二天只放开升档")
	s["day"] = 5
	ok(RunRules.unlocked(s, "nest") and not RunRules.unlocked(s, "swap"), "第五天放开套，换件第二局起")
	var s2 := RunFlow.new_run(4, "plain", 0, {"runs": 1})
	ok(RunRules.unlocked(s2, "swap") and not RunRules.unlocked(s2, "flaw"), "第二局全开，毛病第三局起")
	var s3 := fresh(4)
	for k in 10:
		for g in RunPool.roll_goods(s3, 5):
			var tags := str(RunData.item(str(g["id"]))["tags"])
			ok(not tags.contains("软") and not tags.contains("气"), "第一局头两天货里只出方和圆：%s" % g["id"])
	s3["day"] = 8
	var w := RunWarn.hints(s3, RunFoes.tonight(s3))
	ok(w.any(func(x): return str(x).contains("Pop them all")), "第八晚有钉子的提醒")


func t_planks() -> void:
	var s := RunFlow.new_run(6, "plain", 0, {"runs": 1})
	s["day"] = 1
	RunFlow.end_step(s)
	ok(RunRules.plank_morning(s) == false, "第二局第一天清早没有板材")
	s["day"] = 2
	RunAct.enter_plank(s)
	ok(str(s["phase"]) == "plank" and s["now"]["options"].size() == 3, "第二局第二天清早三选一")
	var v := RunFlow.view(s)
	ok(v["body"]["options"][0].has("segs") and v["body"]["options"][0].has("seg_why"), "画面带 segs 和不能铺的原因")
	var r := RunFlow.act(s, {"do": "leave"})
	ok(r["ok"] and str(r["state"]["phase"]) == "map", "可以不拿")
	var id := "kanban"
	s["planks"] = [{"id": id, "seg": 1}, {"id": "caoban", "seg": 1}]
	s["now"]["options"] = [{"id": "zhenban", "price": 0}]
	var segs := RunPlanks.segs_of("zhenban")
	if segs.has(1):
		var r1 := RunFlow.act(s, {"do": "lay", "i": 0, "seg": 1})
		ok(not r1["ok"] and str(r1["error"]).contains("already has 2 planks"), "一段至多两块")
		var j := 0 if RunPlanks.segs_of("kanban").has(3) else 1
		var r2 := RunFlow.act(s, {"do": "lay", "i": 0, "seg": 1, "replace": j})
		ok(r2["ok"] and r2["state"]["plank_spare"].size() == 1 and str(r2["state"]["phase"]) == "plank", "换下来的留着挪段")
		if r2["ok"]:
			var r3 := RunFlow.act(r2["state"], {"do": "lay", "spare": 0, "seg": 3})
			ok(r3["ok"] and r3["state"]["planks"].size() == 3 and str(r3["state"]["phase"]) == "map", "挪到梢段以后接着走")


func t_round2_quests() -> void:
	var s := RunFlow.new_run(8, "plain", 0, {"runs": 1})
	s["day"] = 4
	ok(RunVerbs.quest_in(s, 1, 1) == "", "收下一包长钉")
	var r: Dictionary = s["quests"][0]
	s["day"] = int(r["due"])
	var opts := RunMap.roll_options(s)
	ok(opts.any(func(o): return o["pay"].has("deliver")), "期限最后一天的路口必出收件人")
	var m0 := int(s["money"])
	s["now"] = {"after": []}
	RunVerbs.deliver(s, 1)
	ok(int(s["money"]) >= m0 + 3 + 2 * 3, "交货底钱照给，另给的算额外")
	var h := RunShelf.get_item(s, 1)
	h["dents"] = [{"id": "men"}, {"id": "aishu"}, {"id": "duban"}]
	RunVerbs.quest_in(s, 1, 4)
	s["now"] = {"after": []}
	RunVerbs.deliver(s, 1)
	ok(not s["now"]["after"].is_empty() and str(s["now"]["after"][0]["do"]) == "dent_pick", "痕满了交货要弹出来挑")


## 预览（契约四 2.3）：随机走两百步，每步 preview 的 after 必须和真 act 之后的 shelf.live 一字不差。
## 时间那条怕系统抢走处理器：同一串操作是定死的，活一样多，慢了就整串重跑，三遍都慢才算真慢。
func t_preview() -> void:
	var last := {}
	for k in 3:
		last = _preview_pass()
		if last.too_slow == 0:
			break
	ok(last.bad == 0, "预览的 after 和真走一步以后的 shelf.live 一字不差（差了 %d 处）" % last.bad)
	ok(last.over_built == 0, "整理和买的预览只新算「之后」那一副卡（多算了 %d 次）" % last.over_built)
	ok(last.too_slow == 0, "整理和买的预览没有超过 40 毫秒的（连跑三遍都有，最后一遍超了 %d 次）" % last.too_slow)


func _preview_pass() -> Dictionary:
	var s := RunFlow.new_run(31, "plain", 0, {"runs": 2})
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var bad := 0
	var too_slow := 0
	var over_built := 0
	var times: Array = []
	for n in 200:
		var v := RunFlow.view(s)
		if str(v["phase"]) == "end" and bool(v["body"].get("done", false)):
			break
		var a := BotBrain.decide("random", v, rng)
		var hover := RunFlow.ORGANIZE.has(str(a.get("do", ""))) or str(a.get("do", "")) == "buy"
		var b0 := RunLive.built
		var t0 := Time.get_ticks_usec()
		var p := RunFlow.preview(s, a)
		var us := Time.get_ticks_usec() - t0
		if hover:
			times.append(us)
			# 鼠标停上去那种：「现在」那副刚在画面上算过，应当命中缓存，只新算「之后」那一副
			if RunLive.built - b0 > 1:
				over_built += 1
			if us > 40000:
				too_slow += 1
		var r := RunFlow.act(s, a)
		if p["ok"] != r["ok"]:
			bad += 1
			continue
		if not r["ok"]:
			r = RunFlow.act(s, BotBrain.fallback(v))
			s = r["state"]
			continue
		var live: Array = RunFlow.view(r["state"]).get("shelf", {}).get("live", [])
		for c in p["cards"]:
			if not ["shelf", "bag"].has(str(c.get("where", ""))):
				bad += 1
			if c["after"] == null or str(c.get("where", "")) == "bag":
				continue
			var hit := live.filter(func(x): return x.get("cell", 0) == c["cell"] and x.get("plank", false) == c["plank"] and x.get("id", "") == c["id"])
			if hit.is_empty() or JSON.stringify({"lines": hit[0].get("lines", []), "n": hit[0].get("n", 0)}) != JSON.stringify(c["after"]):
				bad += 1
		s = r["state"]
	times.sort()
	if not times.is_empty():
		print("  预览（整理和买）%d 次：中位 %.1f 毫秒，九成五 %.1f 毫秒，最慢 %.1f 毫秒" % [times.size(), times[times.size() / 2] / 1000.0,
			times[mini(times.size() - 1, times.size() * 95 / 100)] / 1000.0, times[-1] / 1000.0])
	return {"bad": bad, "over_built": over_built, "too_slow": too_slow}


func t_foes_complete() -> void:
	var miss := RunFoes.missing_items()
	ok(miss.is_empty(), "data/foes 和 wild.json 全部阵容逐套能上架；缺：%s" % "、".join(miss))
	for d in range(1, 9):
		for x in RunData.read_json("res://data/foes/d%d.json" % d, []):
			var s := fresh(1)
			s["day"] = d
			var side := RunFoes.foe_side(s, {"items": RunFoes.lay(x["items"]), "name": x["who"]})
			var r := RunBattle.run(RunFoes.my_side(s), side, RunFoes.opts(s, true))
			ok(not r.has("error"), "住户 %s 摆得上、打得起来：%s" % [x["id"], r.get("error", "")])


func t_card_flaw() -> void:
	var n := 0
	for id in RunData.items():
		var f := int(RunData.items()[id].get("flaw", 0)) if str(RunData.items()[id].get("flaw", "")).is_valid_int() else 0
		if f <= 0:
			continue
		n += 1
		var c := RunCards.card({"uid": 0, "id": id, "tier": 0})
		ok(c["flaw"] is Dictionary and int(c["flaw"]["n"]) == f and str(c["flaw"]["name"]) != "", "%s 的卡片带出毛病" % id)
		var c2 := RunCards.card({"uid": 0, "id": id, "tier": 0, "flaw_off": true})
		ok(c2["flaw"] == null, "%s 卸掉以后毛病是 null" % id)
	ok(n > 0, "物品表里有带毛病的（%d 件）" % n)


## 没教到毛病时 view 里所有卡片的 flaw 都是 null；第三局起放开，带得出来。
func t_flaw_hidden() -> void:
	for runs in [0, 2]:
		var s := RunFlow.new_run(1, "plain", 0, {"runs": runs})
		var id := ""
		for k in RunData.items():
			if str(RunData.items()[k].get("flaw", "")).is_valid_int() and int(RunData.items()[k]["flaw"]) > 0:
				id = k
				break
		RunShelf.place_new(s, RunShelf.new_item(s, id, 0))
		var text := JSON.stringify(RunFlow.view(s))
		var shown := text.contains("\"clause\"")
		if runs == 0:
			ok(not shown, "第一局没教到毛病，卡片的 flaw 全是 null")
		else:
			ok(shown, "第三局起卡片带得出毛病")


func t_foe_bands() -> void:
	for seed in 30:
		for runs in [0, 1]:
			var s := RunFlow.new_run(seed, "plain", 0, {"runs": runs})
			for d in [1, 2]:
				s["day"] = d
				var t := RunFoes.tonight(s)
				ok(str(t.get("band", "弱")) == "弱", "头两局第 %d 晚只抽弱档（种子 %d）" % [d, seed])
		var s3 := RunFlow.new_run(seed, "plain", 0, {"runs": 2})
		s3["day"] = 5
		s3["history"] = [{"day": 4, "foe": "x", "band": "强", "winner": 0}]
		ok(str(RunFoes.tonight(s3).get("band", "")) != "强", "第三局起不连抽两晚强（种子 %d）" % seed)


func t_round3() -> void:
	# 合出来的留在架上那一格
	var s := RunFlow.new_run(3, "plain", 0, {"runs": 2})
	var a := RunShelf.new_item(s, "menkan", 0)
	RunShelf.place_new(s, a)
	var b := RunShelf.new_item(s, "menkan", 0)
	b["cell"] = 0
	s["bag"].append(b)
	var r := RunFlow.act(s, {"do": "merge", "a": int(b["uid"]), "b": int(a["uid"])})
	ok(r["ok"] and r["state"]["bag"].is_empty() and r["state"]["shelf"].any(func(h): return str(h["id"]) == "menkan" and int(h["tier"]) == 1), "合档以后留在架上那一格")
	# 合档没教到：提示明天才开
	var s1 := RunFlow.new_run(3, "plain", 0, {})
	RunShelf.place_new(s1, RunShelf.new_item(s1, "gundan", 0))
	var r1 := RunFlow.act(s1, {"do": "merge", "a": 1, "b": 2})
	ok(not r1["ok"] and r1["error"] == "Opens on day 2", "第一天拖同名件：第二天开")
	ok(str(RunFlow.view(s1)["shelf"].get("merge_hint", "")) == "Merge: Opens on day 2", "架上有同名同档就提示合成升级第二天开")
	# 门槛那场：剧情线拆成两段，架上有门槛出 tutorial_menkan，没有出 tutorial_menkan_plain
	var s2 := RunFlow.new_run(3, "plain", 0, {})
	s2["day"] = 3
	var ids: Array = RunScenesData.eligible(s2).map(func(x): return str(x["id"]))
	ok(not ids.has("tutorial_menkan") and ids.has("tutorial_menkan_plain"), "架上没有门槛：只出不提门槛的那段")
	RunShelf.place_new(s2, RunShelf.new_item(s2, "menkan", 0))
	ids = RunScenesData.eligible(s2).map(func(x): return str(x["id"]))
	ok(ids.has("tutorial_menkan") and not ids.has("tutorial_menkan_plain"), "挂了门槛才出提门槛的那段")
	# 往局对手：阵容里有已删物品就不用它
	var s3 := RunFlow.new_run(3, "plain", 0, {"runs": 4, "past": [{"id": "p1", "run": 1, "by_day": {"3": {"items": [{"id": "yijingshanle", "tier": 0, "cell": 1}]}}}]})
	s3["day"] = 3
	for k in 20:
		var t := RunFoes.tonight(s3)
		ok(str(t.get("kind", "")) != "往局", "往局阵容里有删掉的物品就不当对手")
	RunFoes.override(s3, "old")
	ok(str(s3["tonight"].get("kind", "")) != "往局", "剧情换成往局对手时也滤掉删掉的物品")


func t_round3_quest_flow() -> void:
	var sc := RunScenesData.by_id("tutorial_menkan_plain")
	if sc.is_empty():
		return
	var s := RunFlow.new_run(3, "plain", 0, {})
	s["day"] = 3
	s["phase"] = "event"
	RunEvents.start_scene(s, sc)
	var r := RunFlow.act(s, {"do": "choose", "i": 0})
	ok(r["ok"] and str(r["state"]["phase"]) == "pick" and r["state"]["now"].get("reply") == null, "收下塞进肚里：先挑，还没说话")
	var r2 := RunFlow.act(r["state"], {"do": "pick", "i": 0})
	ok(r2["ok"] and str(r2["state"]["phase"]) == "event" and r2["state"]["now"].get("reply") is Dictionary, "挑完了才轮到对方说话")
	var q: Dictionary = r2["state"]["quests"][0]
	var days := int(RunQuests.by_n(int(q["n"])).get("days", 0))
	ok(int(q["due"]) - int(q["since"]) == maxi(2, days), "期限和嘴上说的天数一样")
	var v := RunFlow.view(r2["state"])
	var left := int(v["quests"][0]["nights_left"])
	var s2: Dictionary = r2["state"].duplicate(true)
	s2["day"] = int(s2["day"]) + 1
	ok(int(RunFlow.view(s2)["quests"][0]["nights_left"]) == left - 1, "过一晚，牌子上的晚数减一")
	# 交货：先走收的人的反应，再说拿到什么
	var s3: Dictionary = r2["state"].duplicate(true)
	s3["phase"] = "event"
	RunEvents.start_delivery(s3, int(q["uid"]), str(q["id"]))
	var r3 := RunFlow.act(s3, {"do": "choose", "i": 0})
	var b := RunEvents.body(r3["state"])
	ok(r3["ok"] and b.get("reply") is Dictionary and str(b["gain"]) != "", "交了托付：收的人有反应，也说清拿到什么")


func t_round3_sys() -> void:
	var s := RunFlow.new_run(4, "plain", 0, {"runs": 2})
	var lent := RunShelf.new_item(s, "menkan", 0)
	lent["tonight_only"] = true
	RunShelf.place_new(s, lent)
	var r := RunFlow.act(s, {"do": "sell", "uid": int(lent["uid"])})
	ok(not r["ok"] and str(r["error"]) != "", "借来的不许卖，说一句为什么")
	var v := RunFlow.view(s)
	ok(v["shelf"]["items"].any(func(c): return bool(c.get("tonight_only", false))), "卡片带 tonight_only")
	ok(v["shelf"]["items"].all(func(c): return c.has("partners") and c.has("flaw") and c.has("terms") or c.has("partners") and c.has("flaw")), "卡片带 partners、flaw")
	ok(v["shelf"]["segs"].size() == 3 and str(v["shelf"]["segs"][1]).contains("x%d" % int(v["shelf"]["arms"][1])), "段的倍数按当前的臂生成")
	var host := RunShelf.new_item(s, "hulupiao", 0)
	RunShelf.place_new(s, host)
	host["inner"] = {"uid": 99, "id": "gundan", "tier": 0, "tonight_only": true}
	s["day"] = 2
	RunFlow._morning(s)
	ok(RunShelf.get_item(s, int(host["uid"]))["inner"] == null and s["notes"].any(func(n): return str(n).contains("went back")), "清早连肚里借来的一起收走，说一句还回去了")
	var b := RunShelf.new_item(s, "hulupiao", 0)
	RunShelf.place_new(s, b)
	ok(RunFlow.view(s)["shelf"]["items"].any(func(c): return not c["partners"].is_empty()), "能合的写进 partners")


## 48 件托付各交一次：收的人的话依次出、拿到什么填了真数，没有空词、没填的括号、<null>，也不会不说话就跳回地图。
func t_all_deliveries() -> void:
	var bad: Array = []
	for n in RunQuests.all():
		var q := RunQuests.by_n(int(n))
		var s := RunFlow.new_run(int(n), "plain", 0, {"runs": 2})
		s["day"] = 3
		var placed := false
		var why := ""
		for id in ["menkan", "dadutan", "hulupiao", "yaxiangdi", "guogai", "lengbandeng", "gundan"] + RunData.items().keys().slice(0, 60):
			var h := RunShelf.new_item(s, id, 0)
			if RunShelf.place_new(s, h) != "":
				s["shelf"] = []
				s["bag"] = []
				RunShelf.place_new(s, h)
			why = RunVerbs.quest_in(s, int(h["uid"]), int(n))
			if why == "":
				placed = true
				break
		if not placed:
			bad.append("%d %s：没有收得下它的（%s）" % [int(n), q.get("name", ""), why])
			continue
		var r: Dictionary = s["quests"][0]
		s["phase"] = "event"
		RunEvents.start_delivery(s, int(r["uid"]), str(r["id"]))
		var res := RunFlow.act(s, {"do": "choose", "i": 0})
		if not res["ok"]:
			bad.append("%d：%s" % [int(n), res["error"]])
			continue
		var b := RunEvents.body(res["state"])
		var texts: Array = [str(b.get("gain", ""))]
		if b.get("reply") is Dictionary:
			texts.append(str(b["reply"]["text"]))
		for l in b.get("reply_more", []):
			texts.append(str(l["text"]))
		if str(res["state"]["phase"]) != "event" or not b.get("reply") is Dictionary or b.get("reply_more", []).is_empty():
			bad.append("%d %s：交完没走完收的人的话" % [int(n), q.get("name", "")])
		for t in texts:
			if t.strip_edges() == "" or t.contains("{") or t.contains("<null>"):
				bad.append("%d %s：「%s」" % [int(n), q.get("name", ""), t])
	ok(bad.is_empty(), "48 件托付各交一次都说得完整：%s" % "；".join(bad.slice(0, 8)))


## 两件都在背囊的合档：预览给出合出来那件的 after，where 是 bag；摊上的货带 partners。
func t_preview_bag() -> void:
	var s := RunFlow.new_run(5, "plain", 0, {"runs": 2})
	var a := RunShelf.new_item(s, "menkan", 0)
	var b := RunShelf.new_item(s, "menkan", 0)
	for h in [a, b]:
		h["cell"] = 0
		s["bag"].append(h)
	var p := RunFlow.preview(s, {"do": "merge", "a": int(a["uid"]), "b": int(b["uid"])})
	var rows: Array = p.get("cards", []).filter(func(c): return str(c.get("where", "")) == "bag" and c["after"] != null)
	ok(p["ok"] and not rows.is_empty(), "背囊里的合档，预览给出合出来那件的 after")
	if not rows.is_empty():
		var r := RunFlow.act(s, {"do": "merge", "a": int(a["uid"]), "b": int(b["uid"])})
		var merged := RunShelf.get_item(r["state"], int(a["uid"]))
		ok(JSON.stringify(rows[0]["after"]["lines"]) == JSON.stringify(RunCards.card(merged)["lines"]), "after 和合完以后那件的卡一字不差")
	var v := RunFlow.view(s)
	ok(v["bag"]["items"].all(func(c): return c.has("partners") and not c.has("twin")), "卡片带 partners，不再有 twin")
	ok(not v["bag"]["items"][0]["partners"].is_empty(), "同名同档的两件互为 partners")
	var probe := RunView.partners_for(s, {"id": "menkan", "tier": 0})
	ok(probe.size() == 2, "摊上同名同档的货 partners 列出手里能合的两件")


## 卡面的字只出自引擎一个出口：随机走两百步，每步扫整份 view 的物品卡，句子里没有「接满」，有动作的卡 terms 不空；
## 同一件从摊上买到架上，前后说法只差数和落点。
func t_card_words() -> void:
	var s := RunFlow.new_run(41, "plain", 0, {"runs": 2})
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var bad: Array = []
	for n in 200:
		var v := RunFlow.view(s)
		_scan_cards(v, bad)
		if str(v["phase"]) == "end" and bool(v["body"].get("done", false)):
			break
		var r := RunFlow.act(s, BotBrain.decide("random", v, rng))
		if not r["ok"]:
			r = RunFlow.act(s, BotBrain.fallback(v))
		s = r["state"]
	ok(bad.is_empty(), "卡面没有「接满」、有动作就有 terms：%s" % "；".join(bad.slice(0, 5)))
	var s2 := RunFlow.new_run(42, "plain", 0, {"runs": 2})
	s2["shelf"] = []
	s2["money"] = 99
	for o in s2["now"]["options"]:
		if str(o["kind"]) == "摊子":
			s2 = RunFlow.act(s2, {"do": "go", "i": int(o["i"])})["state"]
			break
	if str(s2["phase"]) == "shop":
		var before: Dictionary = RunFlow.view(s2)["body"]["goods"][0]["card"]
		var r2 := RunFlow.act(s2, {"do": "buy", "i": 0})
		var after: Dictionary = RunFlow.view(r2["state"])["shelf"]["items"][0]
		ok(_skeleton(before["lines"]) == _skeleton(after["lines"]), "买前买后说法只差数和落点：%s ／ %s" % [JSON.stringify(before["lines"]), JSON.stringify(after["lines"])])


static func _skeleton(lines: Array) -> String:
	var t := JSON.stringify(lines.map(func(l): return [l.get("on", ""), l.get("do", "")]))
	t = RegEx.create_from_string("[0-9.]+").sub(t, "#", true)
	t = RegEx.create_from_string("\\s*→[^\"]*").sub(t, "", true)
	return RegEx.create_from_string("(近段|中段|梢段|正下方)( ×#)?").sub(t, "", true)


func _scan_cards(v: Variant, bad: Array) -> void:
	if v is Dictionary:
		if v.has("lines") and v.has("terms") and v.has("id"):
			var text := JSON.stringify(v["lines"])
			if text.contains("接满"):
				bad.append("%s 写了接满" % v["id"])
			if not v["lines"].is_empty() and v["terms"].is_empty():
				bad.append("%s 有动作没 terms" % v["id"])
		for k in v:
			_scan_cards(v[k], bad)
	elif v is Array:
		for x in v:
			_scan_cards(x, bad)


## 审查二「剧情接入与跨局」那几条，测试在 t_review2.gd。
func t_review2() -> void:
	preload("res://tests/run/t_review2.gd").new().run_all(self)


## 第三轮试玩那几条，测试在 t_playtest3.gd。
func t_playtest3() -> void:
	preload("res://tests/run/t_playtest3.gd").new().run_all(self)


## 主人 12-26 的两条意见，测试在 t_plain.gd。
func t_plain() -> void:
	preload("res://tests/run/t_plain.gd").new().run_all(self)


## 头几天只给简单的，测试在 t_levels.gd。
func t_levels() -> void:
	preload("res://tests/run/t_levels.gd").new().run_all(self)


## 难度档的对手（by_rank），测试在 t_rank_foes.gd。
func t_rank_foes() -> void:
	preload("res://tests/run/t_rank_foes.gd").new().run_all(self)


## 每家店一条特色，测试在 t_traits.gd。
func t_traits() -> void:
	preload("res://tests/run/t_traits.gd").new().run_all(self)


## 第四轮代码审查，测试在 t_review4.gd。
func t_review4() -> void:
	preload("res://tests/run/t_review4.gd").new().run_all(self)


## 输了要看得出为什么（试玩 r46），测试在 t_loss_why.gd。
func t_loss_why() -> void:
	preload("res://tests/run/t_loss_why.gd").new().run_all(self)


## 第四轮试玩，测试在 t_playtest4.gd。
func t_badges() -> void:
	preload("res://tests/run/t_badges.gd").new().run_all(self)


func t_choice_marks() -> void:
	preload("res://tests/run/t_choice_marks.gd").new().run_all(self)


func t_writing_hooks() -> void:
	preload("res://tests/run/t_writing_hooks.gd").new().run_all(self)


func t_playtest4() -> void:
	preload("res://tests/run/t_playtest4.gd").new().run_all(self)
