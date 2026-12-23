extends "res://tests/test_case.gd"
## 用真实数据把整局（v0.2：两夜三战）跑通：不同选择的胜负、伤亡、代价确有差别，不立约明显更糟，
## 钱只够一样，面包三种回应有人记得，跳过第一天，确定性，无效输入，存档重放，数据自检。
## 路线用「选项文字里的关键词」来走，不依赖选项序号，改对白顺序不会让测试失效。

const GameFlow := preload("res://scripts/pact/game_flow.gd")
const GameData := preload("res://scripts/pact/game_data.gd")
const Report := preload("res://scripts/pact/battle_report.gd")

var _data = GameData.load_default()


## 按关键词依次选择；关键词为空串表示选第一项。走不通时记失败并停下。
func _walk(f, steps: Array) -> bool:
	for kw in steps:
		var opts: Array = f.screen()["options"]
		var idx := -1
		if kw == "":
			idx = 0
		else:
			for i in opts.size():
				if str(opts[i]).contains(kw):
					idx = i
					break
		if idx < 0:
			_fail("在「%s」找不到含「%s」的选项：%s" % [f.screen()["title"], kw, str(opts)])
			return false
		f.choose(idx)
	return true


func _new(inn := "还给他"):
	var f = GameFlow.new_game(7, _data)
	_walk(f, [inn, "继续赶路", "观看战斗", "继续", "继续", "去篝火边"])
	return f


## 从清晨一走完石坡，到第二夜选人。buy=true 时给小柯买药（若可买）。
func _to_night2(f, buy: bool) -> void:
	if buy and str(f.screen()["options"]).contains("给小柯敷金疮药"):
		_walk(f, ["给小柯敷金疮药"])
	_walk(f, ["上路", "观看战斗", "继续", "继续", "去篝火边"])


## 从第二夜之后的清晨走到结尾。
func _to_end(f) -> void:
	_walk(f, ["上路", "观看战斗", "继续", "看结尾清单"])
	assert_eq(f.stage, "summary", "走到结尾清单")


func _slope(f) -> Dictionary:
	return f.results["slope"]["facts"]


func _ferry(f) -> Dictionary:
	return f.results["ferry"]["facts"]


# ---------------------------------------------------------------- 各条路

func _path_none():
	var f = _new()
	_walk(f, ["只和小柯谈", "早点睡", "睡下"])
	_to_night2(f, true)
	_walk(f, ["只和小柯谈", "睡吧", "睡下"])
	_to_end(f)
	return f


func _path_pay():
	var f = _new()
	_walk(f, ["和修士、小柯一起谈", "替他还", "就这么说定"])
	_to_night2(f, true)
	_walk(f, ["只和瓦妮谈", "陪她坐着", "睡下"])
	_to_end(f)
	return f


func _path_vani():
	var f = _new()
	_walk(f, ["和瓦妮、小柯一起谈", "看着他点", "就这么说定"])
	_to_night2(f, true)
	_walk(f, ["和瓦妮、小柯一起谈", "早点睡", "睡下"])
	_to_end(f)
	return f


func _path_grudge():
	var f = _new()
	_walk(f, ["和修士、小柯一起谈", "他饿", "改口", "替他还", "算了", "就这么说定"])
	_to_night2(f, true)
	_walk(f, ["只和瓦妮谈", "陪她坐着", "睡下"])
	_to_end(f)
	return f


func test_ditch_monk_bypasses_kid_and_kid_is_hurt() -> void:
	var f = _path_none()
	var d: Dictionary = f.results["ditch"]["facts"]
	assert_true(d["won"])
	assert_true(int(d.get("bypass_monk_xiaoke", 0)) > 0, "修士的治疗绕过欠账的小柯")
	assert_true(d["hurt_xiaoke"], "小柯挂彩")
	assert_eq(d["downs"], 0, "泥沟里没人倒下")


## v0.2.1：约定严格兑现后，瓦妮那条路第二夜「修士先包瓦妮」在渡口撤退，能过河的改为让小柯守着修士（原先用的是前者）。
func _path_vani_then_monk():
	var f = _new()
	_walk(f, ["和瓦妮、小柯一起谈", "看着他点", "就这么说定"])
	_to_night2(f, true)
	_walk(f, ["只和小柯谈", "修士再挨打", "就这么说定"])
	_to_end(f)
	return f


func _path_grudge_then_vani_stab():
	var f = _new()
	_walk(f, ["和修士、小柯一起谈", "他饿", "改口", "替他还", "算了", "就这么说定"])
	_to_night2(f, true)
	_walk(f, ["只和小柯谈", "抡锤的", "就这么说定"])
	_to_end(f)
	return f


func _path_grudge_keep_money():
	var f = _new()
	_walk(f, ["和修士、小柯一起谈", "你恨他吗", "就这么说定"])
	_to_night2(f, false)
	_walk(f, ["只和小柯谈", "抡锤的", "就这么说定"])
	_walk(f, ["不买药"])
	_walk(f, ["观看战斗", "继续", "看结尾清单"])
	return f


func test_no_pact_is_clearly_worse() -> void:
	var f = _path_none()
	assert_false(_slope(f)["won"], "不立约：石坡撑不住，撤下来")
	assert_true(_slope(f)["down_xiaoke"], "小柯倒下")
	assert_true(f.left_party.has("xiaoke"), "渡口再倒一次，小柯永久离队")
	var total := 0
	for k in f.falls:
		total += f.falls[k]
	# 三条主要路线各配一个合适的第二夜选择：都过了河，没人离队，倒下次数都比不立约少。
	for g in [_path_pay(), _path_vani_then_monk(), _path_grudge_then_vani_stab()]:
		var t := 0
		for k in g.falls:
			t += g.falls[k]
		assert_true(t < total, "立了约的路倒下次数更少")
		assert_true(_ferry(g)["won"], "过了河")
		assert_true(g.left_party.is_empty(), "没人离队")


func test_second_night_choice_matters() -> void:
	# 同样是第一夜让瓦妮护小柯：第二夜什么都不改，渡口撤退；让小柯守着修士，就能过河。
	var stay = _path_vani()
	var fix = _path_vani_then_monk()
	assert_false(_ferry(stay)["won"], "昨天好用的约定，今天不一定好用")
	assert_true(_ferry(fix)["won"])

func test_pay_path_costs_medicine_and_the_kid_falls() -> void:
	var f = GameFlow.new_game(7, _data)
	_walk(f, ["还给他", "继续赶路", "观看战斗", "继续", "继续", "去篝火边", "和修士、小柯一起谈", "替他还", "就这么说定"])
	assert_eq(f.money, 3, "还账花两个铜子")
	assert_false(str(f.screen()["options"]).contains("敷金疮药"), "剩三个铜子，买不起四个铜子的药")
	_to_night2(f, true)
	assert_true(f.debts.is_empty(), "账清")
	# v0.2.1：账清了修士当晚就给小柯包伤（原断言「带伤上坡」不再成立），石坡打下来了；代价改为小柯仍倒一次、修士顾不上自己。
	assert_true(_slope(f)["won"], "好处：石坡打下来了（不立约会撤退）")
	assert_true(_slope(f)["down_xiaoke"], "代价：小柯还是倒了一次")
	assert_true(_slope(f)["hits_monk"] > 10, "代价：修士先顾小柯，自己挨了十几下")
	assert_true(_slope(f)["fired_monk_bandage_kid"] > 0, "修士按约定包了他")
	assert_true(str(f.screen()["lines"]).contains("这一行，划了"), "第二夜有人提起还清的账")


func test_vani_path_costs_vani_and_she_calls_the_debt() -> void:
	var f = _new()
	_walk(f, ["和瓦妮、小柯一起谈", "看着他点", "就这么说定"])
	_to_night2(f, true)
	assert_true(_slope(f)["won"])
	# v0.2 弓手有援兵、挡有 3 秒窗口，偶尔漏一两箭；原先断言「一下没挨」，改为「瓦妮替他挡下的远多于他自己挨的」。
	assert_true(_slope(f)["guards_vani"] > _slope(f)["hits_xiaoke"] * 3, "箭大都落在瓦妮身上")
	# 改了「兑现约定要用掉一手」之后，瓦妮在石坡濒死但没倒；她的代价转到第二夜讨债与渡口（见 test_second_night_choice_matters）。
	assert_true(_slope(f)["near_vani"], "代价：瓦妮替他挨到濒死")
	assert_eq(f.spontaneous.get("xiaoke"), "kid_shield_vani", "第二夜瓦妮讨债，小柯说出那句话")
	assert_true(f.held_pacts.has("kid_shield_vani"))


func test_grudge_path_costs_monk_and_he_never_looks_back() -> void:
	var f = _new()
	_walk(f, ["和修士、小柯一起谈", "他饿", "改口", "替他还", "算了", "就这么说定"])
	assert_eq(f.money, 5, "改口把钱收回来了")
	_to_night2(f, true)
	assert_true(_slope(f)["won"])
	assert_true(_slope(f)["down_monk"], "代价：修士被当成饵，倒下")
	assert_eq(f.spontaneous.get("monk"), "monk_ignore_kid", "修士说过不回头")
	_walk(f, ["只和修士谈", "收回吧"])
	assert_not_null(f.screen()["refusal"], "不收回说出口的话")
	assert_true(str(f.screen()["refusal"]["text"]).contains("不说谎"))


func test_no_single_path_wins_on_every_dimension() -> void:
	var leaves := {}
	var i := 0
	for f in [_path_none(), _path_pay(), _path_vani(), _path_grudge(), _path_vani_then_monk(), _path_grudge_then_vani_stab(), _path_grudge_keep_money()]:
		var falls := 0
		for k in f.falls:
			falls += f.falls[k]
		var wounded := 0
		for k in f.wounds:
			wounded += 1 if f.wounds[k] else 0
		leaves[str(i)] = {"m": {"slope_won": 1 if _slope(f)["won"] else 0, "ferry_won": 1 if _ferry(f)["won"] else 0,
			"no_falls": -falls, "kept": -f.left_party.size(), "money": f.money, "bread_clear": 0 if f._has_bread_debt() else 1,
			"no_life_debt": -f.relations.size(), "unwounded": -wounded}}
		i += 1
	var Checks = load("res://scripts/pact/flow_checks.gd")
	assert_eq(Checks.dominant_leaves(leaves), [], "没有一条路在各方面都不输给其他所有路")


# ---------------------------------------------------------------- 钱、面包、跳过第一天

func test_notice_warns_about_second_fall() -> void:
	var f = _new()
	_walk(f, ["只和小柯谈", "早点睡", "睡下", "给小柯敷", "上路", "观看战斗", "继续", "继续"])
	assert_eq(f.stage, "notice2")
	assert_true(str(f.screen()["lines"]).contains("小柯已经倒下过一次"), "告示提醒：再倒一次就离队")


func test_money_buys_only_one_thing() -> void:
	var f = _new()
	_walk(f, ["只和小柯谈", "早点睡", "睡下", "给小柯敷金疮药"])
	assert_eq(f.money, 1, "买药花四个铜子")
	_walk(f, ["上路", "观看战斗", "继续", "继续", "去篝火边", "只和修士谈", "替他还"])
	assert_not_null(f.screen()["refusal"], "买了药就还不起账")
	assert_true(str(f.screen()["refusal"]["text"]).contains("钱不够"))


func test_cover_lie_blocks_paying_the_debt() -> void:
	var f = _new("是我拿的")
	_walk(f, ["和修士、小柯一起谈", "替他还"])
	assert_not_null(f.screen()["refusal"])
	assert_true(str(f.screen()["refusal"]["text"]).contains("不说谎"), "替人圆过谎，修士不收你的钱")
	assert_eq(f.money, 5)


func test_each_bread_answer_is_remembered() -> void:
	var expect := {"还给他": "当着他们骂过了", "是我拿的": "你干嘛替我认", "不吭声": "一句话没说"}
	for inn in expect:
		var f = _new(inn)
		_walk(f, ["只和小柯谈"])
		var text := str(f.screen()["lines"])
		assert_true(text.contains(expect[inn]), "第一夜小柯记得「%s」" % inn)
	var night2 := {"还给他": "叫我当着他们认", "是我拿的": "替我认了", "不吭声": "那半块硬了的面包"}
	for inn in night2:
		var f = _new(inn)
		_walk(f, ["只和瓦妮谈", "陪她坐着", "睡下"])
		_to_night2(f, true)
		assert_true(str(f.screen()["lines"]).contains(night2[inn]), "第二夜有人提起「%s」" % inn)


func test_return_unlocks_a_line_to_say() -> void:
	var f = _new("还给他")
	_walk(f, ["只和修士谈"])
	assert_true(str(f.screen()["options"]).contains("认了的账"), "让他认了，才有这句话可说")
	var g = _new("不吭声")
	_walk(g, ["只和修士谈"])
	assert_false(str(g.screen()["options"]).contains("认了的账"))


func test_skip_day_one_still_asks_about_the_bread() -> void:
	var f = _path_vani()
	_walk(f, ["跳过第一天"])
	assert_eq(f.stage, "skip_inn")
	assert_eq(f.screen()["options"].size(), 3, "面包那一句仍由玩家选")
	_walk(f, ["不吭声"])
	assert_eq(f.inn_choice, "silent")
	assert_true(f.results.has("ditch"), "泥沟照规则重打")
	_walk(f, ["继续", "去篝火边"])
	assert_eq(f.stage, "pick")


# ---------------------------------------------------------------- 确定性、输入、存档、数据

func test_deterministic_and_matches_live_playback() -> void:
	var a = _path_grudge()
	var b = _path_grudge()
	assert_eq(str(a.results["ferry"]["log"]), str(b.results["ferry"]["log"]), "同样选择，同样结果")
	var f = _new()
	_walk(f, ["和瓦妮、小柯一起谈", "看着他点", "就这么说定"])
	_to_night2(f, true)
	_walk(f, ["和瓦妮、小柯一起谈", "早点睡", "睡下", "上路"])
	assert_eq(f.current_battle_id(), "ferry")
	var live = f.make_battle("ferry")
	while not live.is_over():
		live.step()
	f.choose(0)
	assert_eq(str(Report.facts(live)), str(f.results["ferry"]["facts"]), "画面版逐帧播放与流程结算一致")


func test_invalid_choice_keeps_progress() -> void:
	var f = GameFlow.new_game(7, _data)
	var before: Dictionary = f.screen()
	assert_true(f.choose(99) != "", "给出提示")
	assert_eq(f.choices, [], "进度不变")
	assert_eq(f.screen(), before)
	assert_true(f.choose(-1) != "")


func test_replay_restores_same_screen() -> void:
	var f = _path_vani()
	var g = GameFlow.new_game(7, _data)
	g.replay(f.choices)
	assert_eq(str(g.screen()), str(f.screen()))


func test_story_data_is_complete() -> void:
	assert_eq(_data.validate(), [], "约定零件都合法")
	for sec in ["campfire1", "campfire2"]:
		var nodes: Dictionary = _data.story[sec]["nodes"]
		for nid in nodes:
			var n: Dictionary = nodes[nid]
			assert_true(n.get("options", []).size() > 0, "%s 有选项" % nid)
			for o in n["options"]:
				for key in ["goto", "refused", "accepted"]:
					if o.has(key) and o[key] != "@hub":
						assert_true(nodes.has(o[key]), "%s → %s 存在" % [nid, o[key]])
				for r in o.get("refused_by", {}).values():
					assert_true(r == "@hub" or nodes.has(r), "%s → %s 存在" % [nid, r])
				if o.has("propose"):
					for k in ["pact", "revoke"]:
						if o["propose"].has(k):
							assert_true(_data.pacts.has(o["propose"][k]), "%s 引用的约定存在" % nid)
			if n.has("pact"):
				assert_true(_data.pacts.has(n["pact"]))
		for t in _data.story[sec]["targets"]:
			assert_true(nodes.has(t["start"]))


# ---------------------------------------------------------------- v0.2.1 回归：第一夜选错，第二夜要有救

## 「瓦妮护修士」+ 清晨给小柯买药：上一版第二夜怎么选都有人永久离队。
func test_vani_guards_monk_still_has_a_second_night_that_keeps_everyone() -> void:
	var f = _new()
	_walk(f, ["和瓦妮、修士一起谈", "替他挡着点", "就这么说定", "给小柯敷", "上路", "观看战斗", "继续", "继续", "去篝火边"])
	assert_eq(f.stage, "pick")
	var Checks = load("res://scripts/pact/flow_checks.gd")
	var out := {"visited": 0, "screens": 0, "leaves": {}, "problems": []}
	Checks._dfs(f, {}, out, 50000)
	var best := 99
	for k in out["leaves"]:
		best = mini(best, out["leaves"][k]["left"].size())
	assert_eq(best, 0, "第二夜至少有一条走法谁也不离队")
	assert_eq(out["problems"], [])


# ---------------------------------------------------------------- 回归：「挂彩」与「带伤」的说法对得上

## 挂彩 = 战斗中曾跌破一半；带伤 = 战后仍有伤。渡口余波写谁挂了彩，结尾清单就不能写他「无恙」。
func test_hurt_in_last_battle_is_not_called_unhurt_in_summary() -> void:
	for f in [_path_pay(), _path_vani(), _path_grudge(), _path_none()]:
		var ferry: Dictionary = f.results["ferry"]["facts"]
		var rep: Array = f.screen()["report"]
		for cid in ["vani", "monk", "xiaoke"]:
			if f.left_party.has(cid) or not ferry.get("hurt_" + cid, false):
				continue
			var name: String = _data.names[cid]
			assert_false(rep.has("%s：无恙" % name), "%s渡口挂了彩，结尾不能写无恙" % name)
			var line := ""
			for r in rep:
				if str(r).begins_with(name + "："):
					line = r
			assert_true(line.contains("挂过彩") or line.contains("带伤"), "结尾写明%s是挂过彩已包好，还是带伤：%s" % [name, line])


func test_second_night_notice_mentions_swap() -> void:
	var f = _new()
	_walk(f, ["只和小柯谈", "早点睡", "睡下", "给小柯敷", "上路", "观看战斗", "继续", "继续"])
	assert_true(str(f.screen()["lines"]).contains("换一句"), "第二夜告示写明可以换一句")
