extends "res://tests/test_case.gd"
## 文字版原型的流程测试：随机走、按选项文字走几条固定的路，检查规则落到剧情上的样子。

const G := preload("res://scripts/tp/tp_game.gd")
const S := preload("res://scripts/tp/tp_save.gd")
const M := preload("res://scripts/tp/tp_memory.gd")

const P1 := {"split": 1, "yi": "kid_cross", "plan": "n1_bed", "glance": 0}
const P2 := {"split": 2, "yi": "kid_wait", "plan": "n1_open_kid", "glance": 0}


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
	for s in 40:
		var g = G.create(s, {})
		var rng := RandomNumberGenerator.new()
		rng.seed = s * 7 + 1
		var steps := 0
		while not bool(g.st["over"]) and steps < 400:
			var opts: Array = g.current()["options"]
			if opts.is_empty():
				_fail("种子 %d 第 %d 步没有选项" % [s, steps])
				break
			g.choose(rng.randi_range(1, opts.size()))
			steps += 1
		assert_true(bool(g.st["over"]), "种子 %d 走到结尾" % s)
		var t := _text(g)
		assert_false(t.contains("【缺台词") or t.contains("{"), "种子 %d 没有台词残留" % s)


func test_full_route_split1() -> void:
	var g = _g(P1)
	_path(g, TO_N1 + ["他没说全", "找瓦妮", "季三", "小柯被盯上时，替他挡一下", "继续", "继续", "继续", "继续", "继续",
		"继续", "跳过", "找修士", "小柯那块面包", "小柯挨了", "跳过", "喝一碗", "你跟我们过河", "继续", "继续",
		"瓦妮", "继续", "修士", "继续", "小柯", "继续"])
	assert_eq(str(g.st["outcome"]), "stop", "四段说齐，疤脸停手")
	assert_true(_text(g).contains("先还了"), "麻七说过买的、有人作保：疤脸先把船还了")


func test_inference_pace() -> void:
	for prof in [P1, P2]:
		var g = _g(prof)
		_path(g, TO_N1)
		assert_eq(g.candidates().size(), 2, "第一夜前还剩两种分法")
		_path(g, ["他没说全", "谁也不找", "继续", "继续", "继续", "继续", "继续", "继续"])
		assert_eq(str(g.st["step"]), "n2_open2")
		assert_eq(g.candidates().size(), 1, "第二夜谈话前分得开")


func test_lie_exposed_and_remedy() -> void:
	var g = _g(P2)
	_path(g, TO_N1 + ["麻七认错人了", "谁也不找", "继续", "继续", "继续", "继续", "继续"])
	assert_true(bool(g.st["lie_exposed"]), "石坡坡下被拆穿")
	assert_true(_text(g).contains("今晚你把那件事说一遍"), "瓦妮讨真话")
	_pick(g, "把那件事说清楚")
	assert_true(_text(g).contains("结解了"), "补救后修士当场解结")
	assert_true(bool(g.st["vouch"]))


func test_lie_without_remedy_monk_refuses_you() -> void:
	var g = _g(P2)
	_path(g, TO_N1 + ["麻七认错人了", "谁也不找", "继续", "继续", "继续", "继续", "继续", "（不说）", "跳过", "找修士", "我挨了"])
	assert_true(_text(g).contains("结没解，我不给你出手"), "撒谎没补救：修士不为你出手")


func test_debt_blocks_monk_pacts_for_kid() -> void:
	var g = _g(P1)
	_path(g, TO_N1 + ["他没说全", "找修士", "小柯被盯上时，替他挡一下"])
	assert_true(_text(g).contains("账没清。我不给欠账的人出手"), "欠账的人修士不护")


func test_kid_refuses_rear() -> void:
	var g = _g(P1)
	_path(g, TO_N1 + ["他没说全", "找小柯", "你断后"])
	assert_true(_text(g).contains("断后就是留下"))


func test_persuasion_right_wrong_and_miss() -> void:
	# 分法①：瓦妮背「留」。
	var g = _g(P1)
	_path(g, TO_N1 + ["他没说全", "找瓦妮", "不一定是这一个"])
	assert_true(bool(g.st["resolved"]["vani"]), "劝对了，她想通")
	var g2 = _g(P1)
	_path(g2, TO_N1 + ["他没说全", "找瓦妮", "你真会丢下他"])
	assert_true(bool(g2.st["deepened"].get("vani", false)), "推远的那句：误会加深")
	var g3 = _g(P1)
	_path(g3, TO_N1 + ["他没说全", "找瓦妮", "我走你后面"])
	assert_false(bool(g3.st["resolved"]["vani"]), "劝的是别的误会：白说")
	assert_eq(str(g3.st["tried"].get("vani", "")), "miss")


func test_wrong_persuasion_leaves_her_unwilling_without_slope() -> void:
	var g = _g(P1)
	_path(g, ["继续", "后屋", "继续", "小柯，还给他", "继续", "继续", "继续", "他没说全", "找瓦妮", "你真会丢下他"])
	assert_false(bool(g.st["resolved"]["vani"]))
	assert_false(_text(g).contains("老秤要留下的孩子"), "劝错以后这一局不再列劝她的话")


func test_vani_tells_twice_for_v3() -> void:
	var g = _g(P1)
	_path(g, TO_N1 + ["他没说全", "谁也不找", "继续", "继续", "继续"])
	# 让石坡打不下来：不立约，瓦妮背「留」的契机碰不到。
	_path(g, ["继续", "继续", "继续"])
	if bool(g.st["resolved"]["vani"]):
		return
	_path(g, ["跳过", "找瓦妮", "为什么让小柯睡在你和火中间", "为什么让小柯睡在你和火中间"])
	assert_true(g.knows("V3"), "问到第二次，她说出放下孩子的事")


func test_truth_gives_private_k1_and_confess() -> void:
	var g = _g(P1)
	_path(g, TO_N1 + ["他没说全", "谁也不找", "继续", "继续", "继续", "继续", "继续", "继续"])
	assert_true(bool(g.st["k1_private"]), "说了真话，第二夜开场小柯单独认 K1")
	assert_eq(str(g.st["vani_k1"]), "none", "瓦妮不知情")
	_path(g, ["跳过", "找小柯", "你自己去跟瓦妮说"])
	assert_eq(str(g.st["vani_k1"]), "self")


func test_stab_at_ferry_kills_scar() -> void:
	var g = _g(P1)
	_path(g, TO_N1 + ["他没说全", "找小柯", "谁打我，你就捅谁", "继续", "继续", "继续", "继续", "继续", "继续", "跳过",
		"谁也不找", "跳过", "喝一碗", "你跟我们过河", "继续", "继续"])
	assert_true(bool(g.st["ferry"]["battle"]["scar_dead"]), "你开口那一记是疤脸亲手的，小柯捅下去他就死了")
	assert_true(_text(g).contains("这一刀要是捅在疤脸身上，他活不成"), "约定卡事先写明")


func test_pull_then_catch_cancels_at_ferry() -> void:
	var g = _g(P1)
	_path(g, TO_N1 + ["他没说全", "找小柯", "修士被盯上时，替他挡一下", "继续", "继续", "继续", "继续", "继续", "继续",
		"跳过", "找瓦妮", "把他拽开", "跳过", "不喝", "继续", "继续", "没人开口", "继续", "没人开口"])
	var t := _text(g)
	assert_true(t.contains("这一下落空了") or not g.st["pacts"].any(func(p): return p["id"] == "vani_pull_kid" and not bool(p["used"])),
		"拉开以后有人接着挡，这一记卸掉")


func test_memory_raise_makes_them_suspicious() -> void:
	var mem := {"facts": ["V2", "E3", "K1"], "misreadings": []}
	var g = _g(P1, mem)
	_path(g, TO_N1 + ["他没说全", "找小柯", "提起泥沟"])
	assert_true(_text(g).contains("她说的？"), "小柯起疑：看向他疑心的人")
	assert_true("vani" in g.st["kid_grudge"], "他记瓦妮的仇")
	var g2 = _g(P1, mem)
	_path(g2, TO_N1 + ["他没说全", "找修士", "提起老秤"])
	assert_true(g2.knows("E3"))
	assert_eq(int(g2.st["suspect"]["monk"]), 1)


func test_pair_persuasion_from_memory() -> void:
	var mem := {"facts": [], "misreadings": ["vani:留", "kid:别"]}
	var g = _g(P1, mem)
	_path(g, ["继续", "后屋", "继续", "小柯，还给他", "继续", "继续", "继续", "他没说全", "谁也不找", "继续", "继续", "继续"])
	# 石坡没立约，可能打不下来；第二夜把两人叫到一起。
	_path(g, ["继续", "继续"])
	if bool(g.st["resolved"]["vani"]):
		return
	_path(g, ["跳过", "叫到一起", "要你丢下他；小柯，你当是总算有人带你过河"])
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
