extends "res://tests/test_case.gd"
## 文字版原型的战斗规则测试，逐条对照 combat.md。

const R := preload("res://scripts/tp/tp_rules.gd")


func _w(v := 0, y := 0, m := 0, k := 0) -> Dictionary:
	return {"vani": v, "you": y, "monk": m, "kid": k}


func _b(wound: Dictionary, pacts: Array = []) -> Dictionary:
	return R.new_battle("slope", wound, [], pacts)


func _landed(ev: Array) -> String:
	for e in ev:
		if e["type"] == "land":
			return e["who"]
	return ""


func _has(ev: Array, type: String, key := "", val: Variant = null) -> bool:
	for e in ev:
		if e["type"] == type and (key == "" or e.get(key) == val):
			return true
	return false


# 3.2 伤势只有三格
func test_three_wound_steps() -> void:
	var b := _b(_w())
	R.resolve_gate(b, {"rule": "strong", "hand": "archer"})
	assert_eq(int(b["wound"]["vani"]), R.HURT, "挨一记掉一格")
	R.resolve_gate(b, {"rule": "named:vani", "hand": "archer"})
	assert_eq(int(b["wound"]["vani"]), R.DOWN, "再挨就倒")
	assert_false("vani" in R.standing(b), "倒下的不算站着")


# 3.3 狠招冲谁来
func test_weakest_prefers_hurt_then_frail() -> void:
	var b := _b(_w(1, 0, 0, 0))
	assert_eq(R.pick_target(b, "weak"), "vani", "带伤的优先")
	var b2 := _b(_w(1, 0, 1, 0))
	assert_eq(R.pick_target(b2, "weak"), "monk", "都带伤时挑更单薄的")
	assert_eq(R.pick_target(_b(_w()), "weak"), "kid", "都没伤时挑小柯")


func test_strongest_prefers_unhurt_then_strong() -> void:
	assert_eq(R.pick_target(_b(_w()), "strong"), "vani")
	assert_eq(R.pick_target(_b(_w(1, 0, 0, 0)), "strong"), "you", "瓦妮带伤，没伤的里你最壮")


func test_healer_falls_back_to_weakest() -> void:
	assert_eq(R.pick_target(_b(_w()), "healer"), "monk")
	assert_eq(R.pick_target(_b(_w(0, 0, 2, 0)), "healer"), "kid", "修士倒了就挑最弱的")


func test_bold_hits_last_actor_else_strongest() -> void:
	var b := _b(_w())
	assert_eq(R.pick_target(b, "bold"), "vani", "没人出头就砸最壮的")
	b["last_actors"] = ["monk", "kid"]
	assert_eq(R.pick_target(b, "bold"), "kid", "几个人动手时取最后动手的")


func test_shy_hits_weakest_who_did_not_act() -> void:
	var b := _b(_w())
	assert_eq(R.pick_target(b, "shy"), "kid", "上一关没人动手就挑最弱的")
	b["last_actors"] = ["kid"]
	assert_eq(R.pick_target(b, "shy"), "monk")


func test_named_falls_back_when_down() -> void:
	assert_eq(R.pick_target(_b(_w()), "named:kid"), "kid")
	assert_eq(R.pick_target(_b(_w(1, 0, 0, 2)), "named:kid"), "vani", "点的人倒了，改挑最弱的")


# 4.2 做什么
func test_block_takes_the_hit_once() -> void:
	var p := R.make_pact("a", "vani", "kid", "targeted", "block", "once", 1)
	var b := _b(_w(0, 0, 0, 1), [p])
	var ev := R.resolve_gate(b, {"rule": "weak", "hand": "archer"})
	assert_eq(_landed(ev), "vani", "挡下的人自己挨")
	assert_eq(int(b["wound"]["kid"]), R.HURT)
	assert_true(_has(ev, "memory", "kind", "saved"), "记一笔救了")
	ev = R.resolve_gate(b, {"rule": "weak", "hand": "archer"})
	assert_eq(_landed(ev), "kid", "「下回」只兑现一回")


func test_always_keeps_firing_until_down() -> void:
	var p := R.make_pact("a", "vani", "kid", "targeted", "block", "always", 1)
	var b := _b(_w(0, 0, 0, 1), [p])
	R.resolve_gate(b, {"rule": "weak", "hand": "archer"})
	R.resolve_gate(b, {"rule": "named:kid", "hand": "archer"})
	assert_eq(int(b["wound"]["vani"]), R.DOWN, "「往后」带着伤也冲上去，直到倒下")


func test_pull_drops_strike_on_next_and_is_remembered() -> void:
	var p := R.make_pact("a", "vani", "kid", "targeted", "pull", "once", 1)
	var b := _b(_w(0, 0, 0, 1), [p])
	var ev := R.resolve_gate(b, {"rule": "weak", "hand": "archer"})
	assert_eq(_landed(ev), "monk", "按同一条规则落到下一个人")
	assert_true(_has(ev, "memory", "kind", "used_other"), "拿别人顶了")


func test_pull_then_block_cancels_strike() -> void:
	var a := R.make_pact("a", "vani", "kid", "targeted", "pull", "once", 1)
	var c := R.make_pact("c", "you", "monk", "targeted", "block", "once", 2)
	var b := _b(_w(0, 0, 0, 1), [a, c])
	var ev := R.resolve_gate(b, {"rule": "weak", "hand": "archer"})
	assert_true(_has(ev, "cancel"), "拉开后有人接着挡，这一记卸掉")
	assert_eq(_landed(ev), "")
	assert_eq(int(b["wound"]["you"]), R.OK)


func test_monk_pulls_only_when_next_is_himself() -> void:
	var p := R.make_pact("a", "monk", "kid", "targeted", "pull", "once", 1)
	var b := _b(_w(0, 0, 0, 0), [p])
	var ev := R.resolve_gate(b, {"rule": "weak", "hand": "archer"})
	assert_eq(_landed(ev), "monk", "下一个是他自己，他才拽")
	var b2 := _b(_w(0, 0, 0, 0), [p.duplicate()])
	b2["gone"] = ["monk"]
	var p2 := R.make_pact("b", "monk", "kid", "targeted", "pull", "once", 1)
	var b3 := _b(_w(1, 0, 0, 0), [p2])
	var ev3 := R.resolve_gate(b3, {"rule": "strong", "hand": "archer"})
	assert_eq(_landed(ev3), "you", "冲最壮的来，不归他拉")


func test_heal_twice_per_battle_and_not_self() -> void:
	var a := R.make_pact("a", "monk", "vani", "hit", "heal", "always", 1)
	var b := _b(_w(), [a])
	R.resolve_gate(b, {"rule": "strong", "hand": "archer"})
	assert_eq(int(b["wound"]["vani"]), R.OK, "挨了以后补回一格")
	R.resolve_gate(b, {"rule": "named:vani", "hand": "archer"})
	assert_eq(int(b["wound"]["vani"]), R.OK, "一场包得了两回")
	R.resolve_gate(b, {"rule": "named:vani", "hand": "archer"})
	assert_eq(int(b["wound"]["vani"]), R.HURT, "第三回包不了")
	var s := R.make_pact("s", "monk", "monk", "hit", "heal", "always", 1)
	var b2 := _b(_w(), [s])
	R.resolve_gate(b2, {"rule": "healer", "hand": "archer"})
	assert_eq(int(b2["wound"]["monk"]), R.HURT, "治伤的人战斗里包不了自己")


func test_heal_cannot_lift_the_fallen() -> void:
	var a := R.make_pact("a", "monk", "kid", "hit", "heal", "always", 1)
	var b := _b(_w(0, 0, 0, 1), [a])
	R.resolve_gate(b, {"rule": "weak", "hand": "archer"})
	assert_eq(int(b["wound"]["kid"]), R.DOWN, "倒下的包不了")


func test_one_action_per_gate() -> void:
	var a := R.make_pact("a", "vani", "kid", "targeted", "block", "once", 1)
	var c := R.make_pact("c", "vani", "vani", "hit", "heal", "always", 2)
	var b := _b(_w(0, 0, 0, 1), [a, c])
	var ev := R.resolve_gate(b, {"rule": "weak", "hand": "archer"})
	var acts := ev.filter(func(e): return e["type"] == "act")
	assert_eq(acts.size(), 1, "挡了就不能再做别的")


func test_first_made_pact_fires_first() -> void:
	var a := R.make_pact("a", "monk", "kid", "targeted", "block", "once", 2)
	var c := R.make_pact("c", "vani", "kid", "targeted", "block", "once", 1)
	var b := _b(_w(0, 0, 0, 1), [a, c])
	var ev := R.resolve_gate(b, {"rule": "weak", "hand": "archer"})
	assert_eq(_landed(ev), "vani", "两个人都答应，先立的先兑现")


func test_stab_at_scar_hand_kills_him_and_his_later_strikes() -> void:
	var a := R.make_pact("a", "kid", "you", "hit", "stab", "always", 1)
	var b := R.new_battle("ferry", _w(), [], [a])
	var ev := R.resolve_gate(b, {"rule": "weak", "hand": "scar", "speaker": "you"})
	assert_eq(_landed(ev), "you", "捅不救人，挨的人照挨")
	assert_true(bool(b["scar_dead"]), "疤脸亲手那一关兑现了捅，他死了")
	var ev2 := R.resolve_gate(b, {"rule": "named:kid", "hand": "scar"})
	assert_true(_has(ev2, "no_strike"), "他后面的招都没了")


func test_stab_on_crew_does_not_kill_scar() -> void:
	var a := R.make_pact("a", "kid", "you", "hit", "stab", "always", 1)
	var b := R.new_battle("ferry", _w(), [], [a])
	R.resolve_gate(b, {"rule": "strong", "hand": "crew"})
	R.resolve_gate(b, {"rule": "named:you", "hand": "crew"})
	assert_false(bool(b["scar_dead"]), "手下的招捅下去不关他的命")


func test_acted_pact_chains_after_a_block() -> void:
	var a := R.make_pact("a", "vani", "kid", "targeted", "block", "once", 1)
	var c := R.make_pact("c", "kid", "vani", "acted", "stab", "once", 2)
	var b := R.new_battle("ferry", _w(), [], [a, c])
	var ev := R.resolve_gate(b, {"rule": "named:kid", "hand": "scar"})
	assert_true(bool(b["scar_dead"]), "她一动手，我就捅：声东击西")
	assert_eq(_landed(ev), "vani")


func test_ignore_pact_blocks_help() -> void:
	var a := R.make_pact("a", "kid", "vani", "targeted", "block", "always", 1)
	var g := R.make_pact("g", "kid", "vani", "targeted", "ignore", "once", 2)
	var b := _b(_w(), [a, g])
	var ev := R.resolve_gate(b, {"rule": "strong", "hand": "archer"})
	assert_eq(_landed(ev), "vani", "说过不管，就不为她出手")


func test_no_help_is_remembered_as_no_turn() -> void:
	var ev := R.resolve_gate(_b(_w()), {"rule": "weak", "hand": "archer"})
	assert_true(_has(ev, "memory", "kind", "no_turn"))


# 第 7 节 渡口
func test_speaker_is_the_target() -> void:
	var b := R.new_battle("ferry", _w(), [], [])
	var ev := R.resolve_gate(b, {"rule": "named:kid", "hand": "scar", "speaker": "vani"})
	assert_eq(_landed(ev), "vani", "谁开口，狠招就冲谁来")


func test_speaker_cannot_act_for_others() -> void:
	var a := R.make_pact("a", "vani", "vani", "targeted", "block", "always", 1)
	var b := R.new_battle("ferry", _w(), [], [a])
	var ev := R.resolve_gate(b, {"rule": "weak", "hand": "scar", "speaker": "vani"})
	assert_false(_has(ev, "act"), "开口的人这一关顾不上别的")


func test_hurt_speaker_falls_mid_speech() -> void:
	var b := R.new_battle("ferry", _w(0, 0, 0, 1), [], [])
	var ev := R.resolve_gate(b, {"rule": "weak", "hand": "scar", "speaker": "kid"})
	var land: Dictionary = ev.filter(func(e): return e["type"] == "land")[0]
	assert_eq(int(land["wound"]), R.DOWN)
	assert_true(bool(land["speaker_hit"]), "当场倒下，那一段断了")


func test_last_segment_stops_the_strike() -> void:
	var b := R.new_battle("ferry", _w(0, 0, 0, 1), [], [])
	var ev := R.resolve_gate(b, {"rule": "weak", "hand": "scar", "speaker": "kid", "stop": true})
	assert_true(_has(ev, "stopped"))
	assert_eq(int(b["wound"]["kid"]), R.HURT, "最后一段出口，那一记不落")


func test_protector_can_block_for_speaker() -> void:
	var a := R.make_pact("a", "vani", "kid", "targeted", "block", "once", 1)
	var b := R.new_battle("ferry", _w(0, 0, 0, 1), [], [a])
	var ev := R.resolve_gate(b, {"rule": "weak", "hand": "scar", "speaker": "kid"})
	assert_eq(_landed(ev), "vani", "护开口的人")


# 第 6 节 战后
func test_aftercare_heals_monk_too_but_not_debtor() -> void:
	var r := R.aftercare(_w(1, 1, 1, 1), {"vani": 0, "you": 0, "monk": 0, "kid": 0}, [], ["kid"])
	assert_eq(int(r["wound"]["monk"]), R.OK, "战后修士也给自己包")
	assert_eq(int(r["wound"]["kid"]), R.HURT, "欠账的不包")


func test_aftercare_fallen_stays_hurt_and_second_fall_leaves() -> void:
	var r := R.aftercare(_w(2, 0, 0, 0), {"vani": 1, "you": 0, "monk": 0, "kid": 0}, [], [])
	assert_true("vani" in r["gone"], "同一局第二次倒下，永久离队")
	var r2 := R.aftercare(_w(0, 2, 0, 0), {"vani": 0, "you": 0, "monk": 0, "kid": 0}, [], [])
	assert_eq(int(r2["wound"]["you"]), R.HURT, "倒下过的人次日带伤")


func test_no_heal_when_monk_down() -> void:
	var r := R.aftercare(_w(1, 0, 2, 0), {"vani": 0, "you": 0, "monk": 0, "kid": 0}, [], [])
	assert_eq(int(r["wound"]["vani"]), R.HURT, "修士倒了就没人包")


func test_two_down_means_retreat() -> void:
	var b := _b(_w(1, 0, 0, 1))
	R.resolve_gate(b, {"rule": "weak", "hand": "archer"})
	assert_false(R.retreated(b))
	R.resolve_gate(b, {"rule": "named:vani", "hand": "archer"})
	assert_true(R.retreated(b), "一场倒下两个人就得撤")


# 4.2 底线
func test_bottom_lines() -> void:
	assert_eq(R.refusal("monk", "block", "kid", {"monk_debtors": ["kid"]}), "monk_debt", "欠账的人修士不挡")
	assert_eq(R.refusal("monk", "heal", "you", {"monk_debtors": ["you"]}), "monk_debt", "撒谎的你也算欠账")
	assert_eq(R.refusal("monk", "heal", "vani", {"monk_debtors": ["kid"]}), "")
	assert_eq(R.refusal("vani", "block", "kid", {"vani_k1": "other"}), "vani_sold", "别人揭穿的：挡、拉都不做")
	assert_eq(R.refusal("vani", "pull", "kid", {"vani_k1": "other"}), "vani_sold")
	assert_eq(R.refusal("vani", "block", "kid", {"vani_k1": "self"}), "vani_sold_self", "自己认的：不挡")
	assert_eq(R.refusal("vani", "pull", "kid", {"vani_k1": "self"}), "", "自己认的：点名时仍肯拉")
	assert_eq(R.refusal("kid", "rear", "", {}), "kid_rear", "小柯不肯断后")
	assert_eq(R.refusal("kid", "block", "vani", {"kid_grudge": ["vani"]}), "kid_grudge", "没回头看过他的人，他不护")
