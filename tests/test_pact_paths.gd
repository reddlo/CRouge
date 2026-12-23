extends "res://tests/test_case.gd"
## 用真实数据把整局流程跑通：三条路的石坡结果与代价各不相同、不立约时小柯保不住、
## 确定性、无效输入、存档重放、篝火每个对象都能走到底、数据自检。

const GameFlow := preload("res://scripts/pact/game_flow.gd")
const GameData := preload("res://scripts/pact/game_data.gd")
const Report := preload("res://scripts/pact/battle_report.gd")

## 从开局到篝火选人之前：驿站选「还给他」→ 继续 → 泥沟观战 → 清单 → 余波 → 告示。
const TO_PICK := [0, 0, 0, 0, 0, 0]
## 篝火之后：清晨上坡 → 石坡观战 → 清单 → 余波 → 结尾。
const AFTER_CAMP := [0, 0, 0, 0]

const PATH_PAY := [0, 1, 0]  # 修士和小柯 → 替他还钱 → 说定
const PATH_GRUDGE := [0, 0, 0, 0, 1, 0]  # 修士和小柯 → 被拒 → 改口 → 还钱 → 「算了」改口 → 说定小柯的话
const PATH_VANI := [1, 0, 0]  # 瓦妮和小柯 → 看着他点 → 说定
const PATH_NONE := [4, 3, 0]  # 只和小柯谈 → 早点睡 → 睡下

var _data = GameData.load_default()


func _play(camp: Array):
	var f = GameFlow.new_game(7, _data)
	var err: String = f.replay(TO_PICK + camp + AFTER_CAMP)
	assert_eq(err, "", "整条路都应是合法选项")
	assert_eq(f.stage, "summary", "走到结尾清单")
	return f


func _slope(f) -> Dictionary:
	return f.results["slope"]["facts"]


func test_ditch_monk_bypasses_kid_and_kid_is_hurt() -> void:
	var f = _play(PATH_NONE)
	var d: Dictionary = f.results["ditch"]["facts"]
	assert_true(d["won"])
	assert_true(int(d.get("bypass_monk_xiaoke", 0)) > 0, "修士的治疗绕过欠账的小柯")
	assert_true(d["hurt_xiaoke"], "小柯挂彩")
	assert_false(d["down_xiaoke"], "泥沟里没人倒下")


func test_no_pact_kid_cannot_be_kept() -> void:
	var f = _play(PATH_NONE)
	assert_true(f.medicine, "钱没花，买了药")
	assert_true(_slope(f)["down_xiaoke"], "不立约，小柯在石坡倒下")
	assert_eq(f.falls.get("xiaoke"), 1, "第一次倒下：重伤")
	assert_true(f.wounds.get("xiaoke", false))


func test_pay_path_result_and_cost() -> void:
	var f = _play(PATH_PAY)
	var s := _slope(f)
	assert_eq(f.held_pacts, ["monk_bandage_kid"])
	assert_eq(f.money, 0, "钱给了修士")
	assert_false(f.medicine, "药买不成")
	assert_true(f.debts.is_empty(), "账两清")
	assert_true(s["won"])
	assert_false(s["down_xiaoke"], "小柯保住了")
	assert_true(s["fired_monk_bandage_kid"] > 0, "约定兑现过")
	assert_true(s["hits_xiaoke"] >= 10, "代价：小柯带伤上坡，箭全冲他来")
	assert_eq(s["hits_monk"], 0)
	assert_true(f.spontaneous.is_empty())


func test_vani_path_result_and_cost() -> void:
	var f = _play(PATH_VANI)
	var s := _slope(f)
	assert_true(f.medicine)
	assert_true(s["won"])
	assert_eq(s["hits_xiaoke"], 0, "小柯一箭不挨")
	assert_true(s["guarded_vani"] >= 10, "代价：瓦妮替他挨下")
	assert_true(s["hurt_vani"], "瓦妮挂彩")
	assert_eq(f.relations, [{"type": "debt_life", "debtor": "xiaoke", "creditor": "vani"}], "欠命成立")
	assert_false(f.debts.is_empty(), "面包账还挂着")


func test_grudge_path_result_and_cost() -> void:
	var f = _play(PATH_GRUDGE)
	var s := _slope(f)
	assert_true(f.medicine, "改口把钱收回来了，买了药")
	assert_true(s["won"])
	assert_eq(s["hits_xiaoke"], 0, "小柯藏着，一下没挨")
	assert_true(s["fired_kid_stab"] > 0)
	assert_true(s["near_monk"], "代价：修士被当成饵，濒死过")
	assert_false(s["down_monk"])
	assert_eq(f.spontaneous, {"monk": "monk_ignore_kid"}, "修士寒了心，自发立约")
	assert_true(f.wounds.get("monk", false), "修士明日带伤")


func test_three_paths_leave_different_teams() -> void:
	var pay := _slope(_play(PATH_PAY))
	var vani := _slope(_play(PATH_VANI))
	var grudge := _slope(_play(PATH_GRUDGE))
	assert_true(grudge["duration"] < pay["duration"] and grudge["duration"] < vani["duration"], "记恨那条路打得最快")
	assert_true(vani["duration"] > pay["duration"], "瓦妮那条路离开前排，打得最慢")
	var who_paid := [pay["hits_xiaoke"] > 0, vani["guarded_vani"] > 0, grudge["hits_monk"] > 0]
	assert_eq(who_paid, [true, true, true], "三条路各由不同的人挨箭")


func test_deterministic_and_matches_live_playback() -> void:
	var a = _play(PATH_GRUDGE)
	var b = _play(PATH_GRUDGE)
	assert_eq(str(a.results["slope"]["log"]), str(b.results["slope"]["log"]), "同样选择，同样结果")
	# 画面版另建一份战斗逐帧推进，结果应与流程内部结算一致。
	var f = GameFlow.new_game(7, _data)
	f.replay(TO_PICK + PATH_GRUDGE + [0])
	assert_eq(f.current_battle_id(), "slope")
	var live = f.make_battle("slope")
	while not live.is_over():
		live.step()
	f.choose(0)
	assert_eq(str(Report.facts(live)), str(f.results["slope"]["facts"]))


func test_invalid_choice_keeps_progress() -> void:
	var f = GameFlow.new_game(7, _data)
	var before: Dictionary = f.screen()
	var err: String = f.choose(99)
	assert_true(err != "", "给出提示")
	assert_eq(f.choices, [], "进度不变")
	assert_eq(f.screen(), before)
	assert_true(f.choose(-1) != "")


func test_refusal_shows_bottom_line_and_change_of_mind() -> void:
	var f = GameFlow.new_game(7, _data)
	f.replay(TO_PICK + [0, 0])
	var s: Dictionary = f.screen()
	assert_not_null(s["refusal"], "触犯底线当场拒绝")
	assert_true(str(s["refusal"]["text"]).contains("欠他账的人，他不施恩"))
	f.choose(0)
	f.choose(0)
	s = f.screen()
	assert_not_null(s["card"], "改口后出现约定卡")
	assert_eq(s["card"]["text"], "修士 ｜ 小柯挂彩时 ｜ 对小柯 ｜ 包，排在别人前面 ｜ 每次")
	assert_eq(f.money, 5, "说定之前不扣钱")


func test_replay_restores_same_screen() -> void:
	var f = _play(PATH_VANI)
	var g = GameFlow.new_game(7, _data)
	g.replay(f.choices)
	assert_eq(str(g.screen()), str(f.screen()))


func test_story_data_is_complete() -> void:
	assert_eq(_data.validate(), [], "约定零件都合法")
	var nodes: Dictionary = _data.story["campfire"]["nodes"]
	for nid in nodes:
		var n: Dictionary = nodes[nid]
		assert_true(n.get("options", []).size() > 0, "%s 有选项" % nid)
		for o in n["options"]:
			for key in ["goto", "refused", "accepted"]:
				if o.has(key):
					assert_true(nodes.has(o[key]), "%s → %s 存在" % [nid, o[key]])
			if o.has("propose") and o["propose"].has("pact"):
				assert_true(_data.pacts.has(o["propose"]["pact"]))
		if n.has("pact"):
			assert_true(_data.pacts.has(n["pact"]))
	for t in _data.story["campfire"]["targets"]:
		assert_true(nodes.has(t["start"]))


## 篝火每个可选对象都能走到清晨，且一路上的每个画面都有选项、有对白。
func test_every_campfire_target_reaches_morning() -> void:
	var targets: Array = _data.story["campfire"]["targets"]
	for ti in targets.size():
		var reached := _explore(TO_PICK + [ti], {}, 0)
		assert_true(reached, "%s 能走到清晨" % targets[ti]["label"])


func _explore(seq: Array, seen: Dictionary, depth: int) -> bool:
	var f = GameFlow.new_game(7, _data)
	f.replay(seq)
	if f.stage == "morning":
		return true
	var s: Dictionary = f.screen()
	assert_true(s["options"].size() > 0, "画面有选项：%s" % f.node_id)
	assert_true(s["lines"].size() > 0, "画面有对白：%s" % f.node_id)
	var key := "%s|%s|%s" % [f.stage, f.node_id, str(f.tentative)]
	if seen.has(key) or depth > 10:
		return false
	seen[key] = true
	var ok := false
	for i in s["options"].size():
		if _explore(seq + [i], seen, depth + 1):
			ok = true
	return ok
