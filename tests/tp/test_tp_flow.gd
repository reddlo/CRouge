extends "res://tests/test_case.gd"
## 文字版原型的流程测试：随机走、按选项文字走几条固定的路，检查规则落到剧情上的样子。

const G := preload("res://scripts/tp/tp_game.gd")
const S := preload("res://scripts/tp/tp_save.gd")
const M := preload("res://scripts/tp/tp_memory.gd")
const P := preload("res://scripts/tp/tp_profile.gd")

const P1 := {"split": 1, "clues": {"first": "monk_again", "second": "kid_cross", "third": "vani_sleep"}, "glance": 0}
const P2 := {"split": 2, "clues": {"first": "monk_watch", "second": "vani_road", "third": "kid_far"}, "glance": 0}
const P4 := {"split": 4, "clues": {"first": "monk_watch", "second": "vani_cold", "third": "kid_wait"}, "glance": 0}
const TALK_STEPS := ["talk", "fire_menu", "n1_fire", "tell", "pair_menu"]


func _g(profile: Dictionary, memory: Dictionary = {}):
	return G.create(1, memory, profile)


## 按选项文字里的一段字选；找不到就记一笔失败。
func _pick(g, want: String) -> bool:
	var opts: Array = g.current()["options"]
	for i in opts.size():
		if str(opts[i]["label"]).contains(want):
			g.choose(i + 1)
			return true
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
			g.choose(rng.randi_range(1, opts.size()))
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
		assert_true(Clues.CATALOG[id][1].size() >= 2, "单看「%s」一处分不出" % id)


func test_debt_call_explains_and_offers_choices() -> void:
	var g = _g(P1)
	_path(g, TO_N1 + ["他没说全", "找瓦妮", "请他答应", "小柯被盯上时，替他挡一下", "继续", "继续", "继续", "继续", "继续", "继续"])
	assert_true(_text(g).contains("她一开口，他就得替她挨那一锤"), "讨债时说清明天会怎样")
	_pick(g, "我替他担")
	assert_true(g.st["pacts"].any(func(p): return p["id"] == "debt_you"), "你替小柯担下这一下")
	var g2 = _g(P1)
	_path(g2, TO_N1 + ["他没说全", "找瓦妮", "请他答应", "小柯被盯上时，替他挡一下", "继续", "继续", "继续", "继续", "继续", "继续", "跟瓦妮商量", "跳过"])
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
	_path(g, TO_N1 + ["麻七认错人了", "谁也不找", "继续", "继续", "继续", "继续", "继续", "（不说）", "跳过", "找修士", "请他答应", "我挨了"])
	assert_true(_text(g).contains("结没解，我不给你出手"), "撒谎没补救：修士不为你出手")


func test_debt_blocks_monk_pacts_for_kid() -> void:
	var g = _g(P1)
	_path(g, TO_N1 + ["他没说全", "找修士", "请他答应", "小柯被盯上时，替他挡一下"])
	assert_true(_text(g).contains("账没清。我不给欠账的人出手"), "欠账的人修士不护")


func test_kid_refuses_rear() -> void:
	var g = _g(P1)
	_path(g, TO_N1 + ["他没说全", "找小柯", "请他答应", "你断后"])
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
	_path(g, TO_N1 + ["他没说全", "找小柯", "请他答应", "谁打我，你就捅谁", "继续", "继续", "继续", "继续", "继续", "继续"])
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


func test_pair_persuasion_from_memory() -> void:
	var mem := {"facts": [], "misreadings": ["vani:留", "kid:别"]}
	var g = _g(P1, mem)
	_path(g, ["继续", "后屋", "继续", "小柯，还给他", "继续", "继续", "继续", "他没说全", "谁也不找",
		"继续", "继续", "继续", "继续", "继续", "继续"])
	if str(g.st["debt_pending"]) != "":
		_pick(g, "由他许下")
	_path(g, ["跳过", "叫两个人一起", "瓦妮和小柯", "要你丢下他", "总算有人带你过河"])
	assert_true(bool(g.st["resolved"]["vani"]) and bool(g.st["resolved"]["kid"]), "点破两人的误会，一晚劝动两个")
	assert_eq(int(g.st["suspect"]["vani"]), 1, "上一局问出来的，两人都会起疑")


func test_save_replay_and_memory_file() -> void:
	var save := S.new_save(16, {}, "")
	var g = S.replay(save)
	for c in [1, 1, 1, 1]:
		g.choose(c)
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
	_path(g, ["继续", "没人开口", "继续", "没人开口"])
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
	_path(g, ["继续", "瓦妮", "继续", "修士", "继续", "小柯", "继续", "继续"])
	assert_true(_text(g).contains("没提船"), "只缺船那一段：阿满问他是谁")
