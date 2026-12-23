extends "res://tests/test_case.gd"
## 文字版原型的流程测试：随机走、按选项文字走几条固定的路，检查规则落到剧情上的样子。

const G := preload("res://scripts/tp/tp_game.gd")
const S := preload("res://scripts/tp/tp_save.gd")
const M := preload("res://scripts/tp/tp_memory.gd")
const P := preload("res://scripts/tp/tp_profile.gd")

const P1 := {"sit": "B", "split": 1, "clues": {"first": "monk_again", "second": "kid_near", "third": "vani_sleep"}, "glance": 0}
const P2 := {"sit": "B", "split": 2, "clues": {"first": "monk_again", "second": "vani_watch", "third": "kid_far"}, "glance": 0}
const P4 := {"sit": "B", "split": 4, "clues": {"first": "monk_watch", "second": "vani_cold", "third": "kid_wait"}, "glance": 0}
const TALK_STEPS := ["talk", "fire_menu", "n1_fire", "tell", "pair_menu"]


func _g(profile: Dictionary, memory: Dictionary = {}):
	return G.create(1, memory, profile)


## 按选项文字里的一段字选。要找的不在这一屏，就先按「继续」「不问了」往下走（最多 20 屏）；
## 「继续」「跳过」本身找不到时当作已经走过。找不到就记一笔失败。
const PASS := ["继续", "不问了"]


func _find(g, want: String) -> int:
	var opts: Array = g.current()["options"]
	for i in opts.size():
		if str(opts[i]["label"]).contains(want):
			return i + 1
	return 0


func _pick(g, want: String) -> bool:
	for _i in 20:
		var n := _find(g, want)
		if n > 0:
			g.choose_at(n)
			return true
		if want in ["继续", "跳过"]:
			return true
		var moved := false
		for p in PASS:
			var m := _find(g, p)
			if m > 0 and not bool(g.st["over"]):
				g.choose_at(m)
				moved = true
				break
		if not moved:
			break
	var opts: Array = g.current()["options"]
	_fail("找不到选项「%s」，当前步：%s，可选：%s" % [want, g.st["step"], str(opts.map(func(o): return o["label"]))])
	return false


func _path(g, wants: Array) -> void:
	for w in wants:
		if not _pick(g, w):
			return


func _text(g) -> String:
	return "\n".join(g.journal())


const TO_N1 := ["继续", "墙", "继续", "小柯，还给他", "继续", "继续", "继续"]


func test_random_walks_reach_the_end() -> void:
	for s in 60:
		var g = G.create(s, {})
		var rng := RandomNumberGenerator.new()
		rng.seed = s * 7 + 1
		var steps := 0
		while not bool(g.st["over"]) and steps < 500:
			var opts: Array = g.current()["options"]
			if opts.is_empty():
				_fail("种子 %d 第 %d 步没有选项" % [s, steps])
				break
			if str(g.st["step"]) in TALK_STEPS:
				assert_true(opts.size() <= 6, "谈话菜单不超过 6 项（%s：%d 项）" % [g.st["step"], opts.size()])
			g.choose_at(rng.randi_range(1, opts.size()))
			steps += 1
		assert_true(bool(g.st["over"]), "种子 %d 走到结尾" % s)
		var t := _text(g)
		assert_false(t.contains("【缺台词") or t.contains("{"), "种子 %d 没有台词残留" % s)


func test_meeting_a_trigger_does_not_resolve() -> void:
	var g = _g(P1)
	_path(g, TO_N1)
	assert_false(bool(g.st["resolved"]["monk"]), "看了墙，修士只有一点反应，并不想通")
	assert_true("wall" in g.st["items"], "欠条墙那件事成了你手里的一句话")


func test_tell_right_person_resolves() -> void:
	var g = _g(P1)
	_path(g, TO_N1 + ["他没说全", "说给谁听", "空欠条", "修士"])
	assert_true(bool(g.st["resolved"]["monk"]), "说给背「债」的人，他想通")
	assert_false("wall" in g.st["items"], "这件事用掉了")
	assert_eq(str(g.st["step"]), "fire_menu", "不占当晚的名额，回到选人")


func test_tell_wrong_person_deepens_and_rescue_by_persuasion() -> void:
	var g = _g(P4)
	# ④ 里背「债」的是瓦妮，把墙的事说给修士：他听岔了。
	_path(g, TO_N1 + ["他没说全", "说给谁听", "空欠条", "修士"])
	assert_true(bool(g.st["deepened"]["monk"]), "说错了人，他的误会加深")
	assert_false(bool(g.st["resolved"]["vani"]))
	# 说错一次还能靠劝挽回：劝瓦妮「账的事」。
	_path(g, ["找瓦妮", "劝她", "账的事", "不一定是你想的那个人"])
	assert_true(bool(g.st["resolved"]["vani"]), "劝对了，背「债」的瓦妮想通")


func test_deepened_cannot_be_persuaded() -> void:
	var g = _g(P4)
	_path(g, TO_N1 + ["他没说全", "说给谁听", "空欠条", "修士", "找修士"])
	var labels: Array = g.current()["options"].map(func(o): return o["label"])
	assert_false("劝他" in labels, "听岔了的人，劝不动了")


func test_persuasion_wrong_topic_is_wasted_wrong_words_deepen() -> void:
	var g = _g(P1)
	_path(g, TO_N1 + ["他没说全", "找瓦妮", "劝她", "过河的事", "我走你后面"])
	assert_false(bool(g.st["resolved"]["vani"]), "话头不对：白说")
	assert_false(bool(g.st["deepened"].get("vani", false)))
	var g2 = _g(P1)
	_path(g2, TO_N1 + ["他没说全", "找瓦妮", "劝她", "孩子的事", "你真会丢下他"])
	assert_true(bool(g2.st["deepened"]["vani"]), "话头对、话说错：误会加深")
	var g3 = _g(P1)
	_path(g3, TO_N1 + ["他没说全", "找瓦妮", "劝她", "孩子的事", "不一定是这一个"])
	assert_true(bool(g3.st["resolved"]["vani"]))


func test_persuasion_shows_one_topic_at_a_time() -> void:
	var g = _g(P1)
	_path(g, TO_N1 + ["他没说全", "找瓦妮", "劝她", "孩子的事"])
	var labels: Array = g.current()["options"].map(func(o): return o["label"])
	assert_eq(labels.size(), 3, "一个话头只给两种说法加「算了」")


func test_inference_pace_all_profiles() -> void:
	for prof in P.all_profiles():
		var g = _g(prof)
		_path(g, ["继续", "后屋", "继续", "小柯，还给他", "继续", "继续", "继续"])
		assert_true(g.candidates().size() >= 2, "第一夜前还分不出 %s" % JSON.stringify(prof))
		_path(g, ["他没说全", "谁也不找", "继续", "继续", "继续", "继续", "继续"])
		assert_eq(g.candidates().size(), 1, "第二夜前两处线索合起来分得开 %s" % JSON.stringify(prof))


func test_no_single_clue_decides() -> void:
	const Clues := preload("res://scripts/tp/tp_clues.gd")
	for id in Clues.CATALOG:
		assert_true(Clues.cons(id).size() >= 2, "单看「%s」一处分不出" % id)


func test_debt_call_explains_and_offers_choices() -> void:
	var g = _g(P1)
	_path(g, TO_N1 + ["他没说全", "找瓦妮", "答应一句", "小柯的事", "小柯被盯上时，替他挡一下", "继续", "继续", "继续", "继续", "继续", "继续"])
	assert_true(_text(g).contains("瓦妮一被盯上，小柯就得扑过去替她挨那一下"), "讨债时说清明天会怎样")
	_pick(g, "我替他担")
	assert_true(g.st["pacts"].any(func(p): return p["id"] == "debt_you"), "你替小柯担下这一下")
	var g2 = _g(P1)
	_path(g2, TO_N1 + ["他没说全", "找瓦妮", "答应一句", "小柯的事", "小柯被盯上时，替他挡一下", "继续", "继续", "继续", "继续", "继续", "继续", "跟瓦妮商量", "继续"])
	assert_false(g2.st["pacts"].any(func(p): return str(p["id"]).begins_with("debt_")), "商量过了，谁也不用许")
	var labels: Array = g2.current()["options"].map(func(o): return o["label"])
	assert_false("找瓦妮" in labels, "商量占掉了今晚，不能再找人谈")
	assert_true("睡吧" in labels)


func test_lie_exposed_and_remedy() -> void:
	var g = _g(P2)
	_path(g, TO_N1 + ["麻七认错人了", "谁也不找", "继续", "继续", "继续", "继续", "继续"])
	assert_true(bool(g.st["lie_exposed"]), "石坡坡下被拆穿")
	_pick(g, "把那件事说清楚")
	assert_true(_text(g).contains("结解了"), "补救后修士当场解结")


func test_lie_without_remedy_monk_refuses_you() -> void:
	var g = _g(P2)
	_path(g, TO_N1 + ["麻七认错人了", "谁也不找", "继续", "继续", "继续", "继续", "继续", "（不说）", "跳过", "找修士", "答应一句", "我自己的事", "我挨了"])
	assert_true(_text(g).contains("结没解，我不给你出手"), "撒谎没补救：修士不为你出手")


func test_debt_blocks_monk_pacts_for_kid() -> void:
	var g = _g(P1)
	_path(g, TO_N1 + ["他没说全", "找修士", "答应一句", "小柯的事", "小柯被盯上时，替他挡一下"])
	assert_true(_text(g).contains("账没清。我不给欠账的人出手"), "欠账的人修士不护")


func test_kid_refuses_rear() -> void:
	var g = _g(P1)
	_path(g, TO_N1 + ["他没说全", "找小柯", "答应一句", "另外一句", "你断后"])
	assert_true(_text(g).contains("断后就是留下"))


func test_truth_gives_private_k1_at_second_night() -> void:
	var g = _g(P1)
	_path(g, TO_N1 + ["他没说全", "谁也不找", "继续", "继续", "继续", "继续", "继续", "继续"])
	if str(g.st["debt_pending"]) != "":
		_pick(g, "由他许下")
	_path(g, ["跳过", "谁也不找"])
	assert_true(bool(g.st["k1_private"]), "说了真话，第二夜睡前小柯单独认 K1")
	assert_eq(str(g.st["vani_k1"]), "none", "瓦妮不知情")


func test_route_question_then_confess() -> void:
	var g = _g(P1)
	_path(g, ["继续", "墙", "继续", "是我拿的", "继续", "继续", "继续", "他没说全", "找小柯", "问点事", "泥沟那条路"])
	assert_true(bool(g.st["k1_private"]), "替他顶过面包，追问时他说出 K1")
	_path(g, ["别的事", "你自己去跟瓦妮说"])
	assert_eq(str(g.st["vani_k1"]), "self", "劝他去认，瓦妮当面听到")


func test_stab_at_ferry_kills_scar() -> void:
	var g = _g(P1)
	# 渡口头一记照口信是疤脸亲手冲你来（换一份敌情，好让这一记落在你身上）。
	g.st["ferry_guess"] = [{"rule": "named:you", "hand": "scar"}, {"rule": "weak", "hand": "crew"},
		{"rule": "weak", "hand": "crew"}, {"rule": "weak", "hand": "crew"}]
	_path(g, TO_N1 + ["他没说全", "找小柯", "答应一句", "我自己的事", "谁打我，你就捅谁", "继续", "继续", "继续", "继续", "继续", "继续"])
	if str(g.st["step"]) == "n2_open2" and str(g.st["debt_pending"]) != "":
		_pick(g, "由他许下")
	_path(g, ["跳过", "谁也不找", "跳过", "不喝", "继续", "继续"])
	assert_true(bool(g.st["ferry"]["battle"]["scar_dead"]), "你开口那一记是疤脸亲手的，小柯捅下去他就死了")
	assert_true(_text(g).contains("这一刀要是捅在疤脸身上，他活不成"), "约定卡事先写明")


func test_memory_raise_makes_them_suspicious() -> void:
	var mem := {"facts": ["V2", "E3", "K1"], "misreadings": []}
	var g = _g(P1, mem)
	_path(g, TO_N1 + ["他没说全", "找小柯", "问点事", "提起泥沟"])
	assert_true(_text(g).contains("她说的？"), "小柯起疑：看向他疑心的人")
	assert_true("vani" in g.st["kid_grudge"], "他记瓦妮的仇")


func test_no_pair_talk_and_no_guess_questions() -> void:
	var mem := {"facts": [], "misreadings": ["vani:留", "kid:别"]}
	var g = _g(P1, mem)
	_path(g, TO_N1 + ["他没说全", "谁也不找", "继续", "继续", "继续", "继续", "继续", "继续"])
	if str(g.st["debt_pending"]) != "":
		_pick(g, "由他许下")
	_pick(g, "找瓦妮")
	assert_false(_text(g).contains("叫两个人一起"), "「叫两个人一起」这一轮拿掉了")
	assert_false(_text(g).contains("你心里觉得谁背着哪一段"), "猜测题拿掉了")


func test_save_replay_and_memory_file() -> void:
	var save := S.new_save(16, {}, "")
	var g = S.replay(save)
	for c in [1, 1, 1, 1]:
		g.choose_at(c)
		save["choices"].append(c)
	var g2 = S.replay(save)
	assert_eq(g2.journal(), g.journal(), "存档重放出同样的画面")
	assert_false(JSON.stringify(save).contains("split"), "存档里没有分法")
	var path := "user://tp_test_memory.json"
	M.save_to(path, {"facts": ["V2"], "misreadings": [], "runs": 1})
	assert_eq(M.load_from(path)["facts"], ["V2"])
	M.clear(path)
	assert_eq(M.load_from(path)["facts"], [], "清空记忆")


## 走到渡口前，按需要改一下局面（定向测试：证明少见的场面走得到）。
func _to_ferry(prof: Dictionary):
	var g = _g(prof)
	_path(g, TO_N1 + ["他没说全", "谁也不找", "继续", "继续", "继续", "继续", "继续", "继续"])
	if str(g.st["debt_pending"]) != "":
		_pick(g, "跟瓦妮商量")
	_path(g, ["跳过", "睡吧" if bool(g.st["night_used"]) else "谁也不找", "跳过", "不喝", "继续"])
	return g


func test_pull_then_catch_at_ferry() -> void:
	var g = _to_ferry(P1)
	assert_eq(str(g.st["step"]), "ferry")
	const R := preload("res://scripts/tp/tp_rules.gd")
	var b: Dictionary = g.st["ferry"]["battle"]
	b["pacts"].append(R.make_pact("vani_pull_kid", "vani", "kid", "targeted", "pull", "once", 90))
	b["pacts"].append(R.make_pact("kid_block_you", "kid", "you", "targeted", "block", "once", 91))
	g.st["pact_text"]["vani_pull_kid"] = "瓦妮：拽一把可以。"
	g.st["pact_text"]["kid_block_you"] = "小柯：你被盯上，下回我挡。"
	# 后三关都冲最弱的；你和小柯都带伤，最弱的是小柯，拉开以后落到你身上，小柯接着挡。
	g.st["ferry_guess"] = [{"rule": "weak", "hand": "crew"}, {"rule": "weak", "hand": "crew"},
		{"rule": "weak", "hand": "crew"}, {"rule": "weak", "hand": "crew"}]
	b["wound"] = {"vani": 0, "you": 1, "monk": 0, "kid": 1}
	for _i in 6:
		if not bool(g.st["over"]):
			g.choose_at(g.current()["options"].size())
	assert_true(_text(g).contains("这一下落空了"), "拉开以后有人接着挡，这一记卸掉")


func test_missing_only_the_ship_segment() -> void:
	var g = _to_ferry(P1)
	for p in ["vani", "monk", "kid"]:
		g.st["resolved"][p] = true
	g.st["ferry"]["battle"]["wound"] = {"vani": 0, "you": 1, "monk": 0, "kid": 0}
	# 你带着伤开口：渡口第一记冲你来，你那一段断在半截。
	var b: Dictionary = g.st["ferry"]["battle"]
	b["wound"]["you"] = 2
	g.st["ferry"]["spoken"].erase("you")
	g.st["ferry"]["segs"] = 0
	g.st["ferry_guess"] = [{"rule": "strong", "hand": "crew"}, {"rule": "strong", "hand": "crew"},
		{"rule": "strong", "hand": "crew"}, {"rule": "strong", "hand": "crew"}]
	_path(g, ["继续", "瓦妮", "继续", "修士", "继续", "小柯", "继续", "继续"])
	assert_true(_text(g).contains("没提船"), "只缺船那一段：阿满问他是谁")


func test_resolved_and_misheard_lines_differ() -> void:
	const T := preload("res://scripts/tp/tp_text.gd")
	var d: Dictionary = T.data()
	for k in d:
		var s := str(k)
		if s.begins_with("item.ok."):
			assert_true("".join(d[k]).contains("到了渡口，我"), "想通的人答应到渡口开口：%s" % s)
		if s.begins_with("item.wrong."):
			var txt := "".join(d[k])
			assert_false(txt.contains("到了渡口"), "听岔的人不答应开口：%s" % s)
			assert_false(txt.contains("解开"), "听岔的人不解结：%s" % s)
			assert_false(txt.contains("我以为"), "听岔的人不承认误会：%s" % s)


func test_morning_recant_once_with_cost() -> void:
	var g = _g(P1)
	# 清晨把墙的事说错给瓦妮（①里背「债」的是修士）。
	_path(g, TO_N1 + ["他没说全", "谁也不找", "继续", "说给谁听", "空欠条", "瓦妮"])
	assert_true(bool(g.st["deepened"]["vani"]), "清晨说错，她听岔了")
	_pick(g, "我说错了人")
	assert_true("wall" in g.st["items"], "改口以后，那件事回到你手里")
	assert_true(bool(g.st["recanted"]), "整局只能改口一次")
	assert_true(_text(g).contains("到了渡口，我不给你出手"), "代价：修士记你一个结")
	assert_eq(int(g.st["suspect"]["vani"]), 1, "听岔的人起疑一次")
	_path(g, ["说给谁听", "空欠条", "修士"])
	assert_true(bool(g.st["resolved"]["monk"]), "再说给对的人，他想通")
	var labels: Array = g.current()["options"].map(func(o): return o["label"])
	assert_false(labels.any(func(l): return str(l).contains("说错了人")), "不能再改第二回")


func test_peddler_sells_the_wall_for_a_coin() -> void:
	var g = _g(P1)
	_path(g, ["继续", "后屋", "继续", "小柯，还给他", "继续", "继续", "给货郎一个铜子"])
	assert_true("wall" in g.st["items"], "没看墙，花一个铜子从货郎那儿听到空欠条的事")
	assert_eq(int(g.st["money"]), 2)


func test_porter_gives_the_river_story_early() -> void:
	var g = _g(P1)
	_path(g, ["继续", "脚夫", "继续"])
	assert_true("soup" in g.st["items"], "问脚夫的事，老板娘顺口说了疤脸从没过过河")


func test_menu_numbers_stay_fixed() -> void:
	# 第一夜选人：说完听来的事以后「谁也不找」仍是 5，不往前挪。
	var g = _g(P1)
	_path(g, TO_N1 + ["他没说全"])
	var nums: Array = g.option_nums()
	var ids: Array = g.current()["options"].map(func(o): return o["id"])
	assert_eq(int(nums[ids.find("none")]), 5, "谁也不找是第 5 项")
	_path(g, ["说给谁听", "空欠条", "修士"])
	ids = g.current()["options"].map(func(o): return o["id"])
	assert_false("tell" in ids, "手里没有事了")
	assert_eq(int(g.option_nums()[ids.find("none")]), 5, "少了一项，其余不移位")
	assert_eq(g.choose(4), "没有第 4 项。", "空出来的号选不了")


func test_old_save_is_refused_clearly() -> void:
	assert_true(S.problem({"v": 1, "k": "x", "m": "y", "choices": []}).contains("旧版本"), "旧存档给出清楚的提示")
	assert_true(S.problem({}).contains("坏了"), "坏存档给出清楚的提示")
	assert_eq(S.problem(S.new_save(5, {}, "")), "", "新存档读得了")


func test_leaving_a_talk_without_acting_keeps_the_night() -> void:
	var g = _g(P1)
	_path(g, TO_N1 + ["他没说全", "找修士", "就这样吧"])
	assert_eq(str(g.st["step"]), "fire_menu", "只是聊完了，回到选人")
	assert_eq(int(g.st["night"]), 1)
	_path(g, ["找瓦妮", "答应一句", "小柯的事", "小柯被盯上时"])
	assert_true(g.st["pacts"].any(func(p): return p["id"] == "vani_block_kid"), "这一晚还能立约")


func test_memory_brings_short_scenes_and_new_lines() -> void:
	var g = _g(P1)
	_path(g, TO_N1)
	assert_true(g.st["echoed"].is_empty(), "没有记忆的第一局没有跨局对白")
	var mem := M.merge({}, g.memory_out())
	mem["runs"] = 3
	var g2 = _g(P1, mem)
	_path(g2, TO_N1)
	assert_true(g2.st["read_now"].has("pro.1.short") or g2.st["read_now"].has("inn.open.short"), "读过的场面用短写法")
	assert_false(g2.st["echoed"].is_empty(), "走过几局以后有以前听不到的话")
