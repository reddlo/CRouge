extends "res://tests/test_case.gd"
## 篝火约定的通用规则：时机、动作、次数、冷却、链深、执行顺序、没赶上、底线、伤与倒下。
## 用手搭的小战斗测规则本身，不依赖 data/ 里的数值。

const PactBattle := preload("res://scripts/pact/pact_battle.gd")
const PactUnit := preload("res://scripts/pact/pact_unit.gd")
const Pact := preload("res://scripts/pact/pact.gd")
const Rules := preload("res://scripts/pact/pact_rules.gd")
const BottomLines := preload("res://scripts/pact/bottom_lines.gd")
const GameFlow := preload("res://scripts/pact/game_flow.gd")


# ---------------------------------------------------------------- 搭建工具

func _ally(id: String, hp: int, extra: Dictionary = {}):
	var d := {"name": id, "hp": hp, "atk": 0, "interval": 999.0, "first": 999.0, "kind": "melee", "row": "back"}
	d.merge(extra, true)
	return PactUnit.from_dict(id, "ally", d)


func _enemy(id: String, atk: int, interval: float, first: float, rule := "weakest", hp := 1000):
	return PactUnit.from_dict(id, "enemy", {"name": id, "hp": hp, "atk": atk, "interval": interval, "first": first, "target_rule": rule})


func _pact(id: String, d: Dictionary):
	var base := {"times": "each", "target": "subject", "line": id}
	base.merge(d, true)
	return Pact.from_dict(id, base)


func _battle(units: Array, pacts: Array = []):
	var b = PactBattle.new()
	for u in units:
		b.add_unit(u)
	for p in pacts:
		b.add_pact(p)
	return b


func _run_until(b, t: float) -> void:
	while b.time < t - 0.0001 and not b.is_over():
		b.step()


func _count(b, type: String, key := "", value := "") -> int:
	var n := 0
	for ev in b.events:
		if ev["type"] == type and (key == "" or str(ev.get(key, "")) == value):
			n += 1
	return n


func _first(b, type: String, key := "", value := "") -> Dictionary:
	for ev in b.events:
		if ev["type"] == type and (key == "" or str(ev.get(key, "")) == value):
			return ev
	return {}


# ---------------------------------------------------------------- 时机与动作

func test_hurt_triggers_bandage_when_crossing_half() -> void:
	var monk = _ally("monk", 60, {"kind": "healer", "heal": 10})
	var kid = _ally("kid", 50)
	var e = _enemy("e", 13, 1.0, 1.0)
	var b = _battle([monk, kid, e], [_pact("p", {"speaker": "monk", "when": "hurt", "subject": "kid", "action": "bandage"})])
	_run_until(b, 1.05)
	assert_eq(kid.hp, 37, "第一刀后 37/50，还没挂彩")
	assert_eq(_count(b, "pact"), 0)
	_run_until(b, 2.05)
	assert_eq(_count(b, "hurt", "subject", "kid"), 1, "第二刀跌破一半")
	assert_eq(_count(b, "pact", "pact", "p"), 1, "挂彩当场兑现")
	assert_eq(kid.hp, 34, "24 + 包扎 10")


func test_condition_already_met_at_start_counts_as_start_trigger() -> void:
	var monk = _ally("monk", 60, {"kind": "healer", "heal": 10})
	var kid = _ally("kid", 50)
	kid.hp = 20
	var b = _battle([monk, kid, _enemy("e", 0, 999.0, 999.0)],
		[_pact("p", {"speaker": "monk", "when": "hurt", "subject": "kid", "action": "bandage"})])
	b.start()
	assert_eq(_count(b, "pact", "pact", "p"), 1, "开场就带伤，算开场触发一次")
	assert_eq(kid.hp, 30)


func test_targeted_guard_redirects_attacks_for_window() -> void:
	var vani = _ally("vani", 100)
	var kid = _ally("kid", 40)
	var e = _enemy("e", 5, 1.0, 1.0)
	var b = _battle([vani, kid, e], [_pact("g", {"speaker": "vani", "when": "targeted", "subject": "kid", "action": "guard"})])
	_run_until(b, 3.05)
	assert_eq(kid.hp, 40, "被瞄准时挡下，三秒窗口内都由瓦妮挨")
	assert_eq(vani.hp, 85)
	assert_eq(_count(b, "guarded", "subject", "vani"), 3)
	assert_eq(_count(b, "pact", "pact", "g"), 1, "窗口内冷却，不重复触发")


func test_hit_stab_hits_the_attacker_and_stays_hidden() -> void:
	var monk = _ally("monk", 60)
	var kid = _ally("kid", 10, {"stab": 30})
	var e = _enemy("e", 5, 1.0, 1.0, "weakest", 100)
	var b = _battle([monk, kid, e], [_pact("s", {"speaker": "kid", "when": "hit", "subject": "monk", "target": "attacker", "action": "stab"})])
	b.start()
	assert_true(kid.hidden, "立了「捅」约定的人开场先藏起来")
	_run_until(b, 1.05)
	assert_eq(monk.hp, 55, "藏着的人不算，弓手只能打修士（虽然小柯生命更少）")
	assert_eq(e.hp, 70, "修士挨打，小柯捅打他的人")
	assert_true(kid.hidden, "对方正盯着别人，趁乱不暴露")


func test_stab_speaker_reveals_when_subject_falls() -> void:
	var monk = _ally("monk", 5)
	var kid = _ally("kid", 10, {"stab": 1})
	var b = _battle([monk, kid, _enemy("e", 10, 1.0, 1.0)],
		[_pact("s", {"speaker": "kid", "when": "hit", "subject": "monk", "target": "attacker", "action": "stab"})])
	_run_until(b, 1.05)
	assert_true(monk.down)
	assert_false(kid.hidden, "对象倒下，约定失效，藏着的人现身")
	assert_eq(_count(b, "void", "pact", "s"), 1)


func test_down_and_kill_triggers() -> void:
	var a = _ally("a", 100, {"atk": 50, "interval": 1.0, "first": 1.0, "row": "front"})
	var c = _ally("c", 100, {"kind": "healer", "heal": 5})
	c.hp = 50
	var e = _enemy("e", 0, 999.0, 999.0, "weakest", 50)
	var b = _battle([a, c, e], [
		_pact("k", {"speaker": "c", "when": "kill", "subject": "a", "action": "bandage", "target": "c"}),
		_pact("d", {"speaker": "c", "when": "down", "subject": "a", "action": "ignore"}),
	])
	_run_until(b, 1.05)
	assert_eq(_count(b, "kill", "subject", "a"), 1, "得手")
	assert_eq(_count(b, "pact", "pact", "k"), 1, "得手时兑现")
	assert_eq(c.hp, 55)


func test_ignore_boosts_next_action() -> void:
	var c = _ally("c", 100, {"kind": "healer", "heal": 10, "interval": 1.0, "first": 2.0})
	var w = _ally("w", 100)
	w.hp = 30
	var kid = _ally("kid", 5)
	var b = _battle([c, w, kid, _enemy("e", 10, 5.0, 1.0)],
		[_pact("i", {"speaker": "c", "when": "down", "subject": "kid", "action": "ignore"})])
	_run_until(b, 1.05)
	assert_true(kid.down)
	assert_eq(_count(b, "pact", "pact", "i"), 1, "倒下时兑现「不管」")
	_run_until(b, 2.05)
	assert_eq(w.hp, 45, "省下的一手让下一次包扎乘 1.5")


# ---------------------------------------------------------------- 次数、冷却、链深、顺序、没赶上

func test_once_fires_only_once() -> void:
	var g = _ally("g", 100)
	var kid = _ally("kid", 50)
	var b = _battle([g, kid, _enemy("e", 1, 1.0, 1.0)],
		[_pact("o", {"speaker": "g", "when": "hit", "subject": "kid", "action": "draw", "target": "attacker", "times": "once"})])
	_run_until(b, 10.05)
	assert_eq(_count(b, "pact", "pact", "o"), 1, "「下回」只兑现一次")


func test_per_battle_fires_once_per_battle() -> void:
	var g = _ally("g", 100)
	var kid = _ally("kid", 50)
	var b = _battle([g, kid, _enemy("e", 1, 1.0, 1.0)],
		[_pact("o", {"speaker": "g", "when": "hit", "subject": "kid", "action": "draw", "target": "attacker", "times": "per_battle"})])
	_run_until(b, 10.05)
	assert_eq(_count(b, "pact", "pact", "o"), 1, "「这一仗」每场一次")


func test_each_has_three_second_cooldown() -> void:
	var g = _ally("g", 1000)
	var kid = _ally("kid", 999)
	var b = _battle([g, kid, _enemy("e", 1, 1.0, 1.0)],
		[_pact("c", {"speaker": "g", "when": "hit", "subject": "kid", "action": "ignore"})])
	_run_until(b, 7.05)
	# 挨打在 1..7 秒每秒一次；冷却 3 秒 → 1、4、7 秒兑现。
	assert_eq(_count(b, "pact", "pact", "c"), 3)
	var times := []
	for ev in b.events:
		if ev["type"] == "pact":
			times.append(snappedf(ev["t"], 0.1))
	assert_eq(times, [1.0, 4.0, 7.0])


func test_pact_caused_events_carry_depth_and_limit() -> void:
	# 小柯捅（1 层）→ 敌人挨打事件 1 层 → 修士「敌人挨打时包小柯」（2 层，允许）
	# 修士包扎（2 层）→ 若再有约定由 2 层事件触发，应被拦下。用「得手」造 2 层事件：
	var monk = _ally("monk", 100)
	var kid = _ally("kid", 10, {"stab": 100})
	var vani = _ally("vani", 1000, {"stab": 100})
	var e1 = _enemy("e1", 1, 1.0, 1.0, "weakest", 100)
	var e2 = _enemy("e2", 0, 999.0, 999.0, "weakest", 100)
	var b = _battle([monk, kid, vani, e1, e2], [
		_pact("s1", {"speaker": "kid", "when": "hit", "subject": "monk", "target": "attacker", "action": "stab"}),
		_pact("s2", {"speaker": "vani", "when": "kill", "subject": "kid", "target": "e2", "action": "stab"}),
		_pact("s3", {"speaker": "monk", "when": "kill", "subject": "vani", "target": "monk", "action": "ignore"}),
	])
	_run_until(b, 1.05)
	assert_eq(_count(b, "pact", "pact", "s1"), 1, "0 层挨打 → 1 层捅")
	assert_eq(_count(b, "pact", "pact", "s2"), 1, "1 层得手 → 2 层捅")
	assert_true(e2.down)
	assert_eq(_count(b, "kill", "subject", "vani"), 1, "瓦妮得手（2 层事件）")
	assert_eq(_count(b, "pact", "pact", "s3"), 0, "2 层事件不再引发约定（链深上限 2）")


func test_pact_not_retriggered_by_its_own_events() -> void:
	var kid = _ally("kid", 1000, {"stab": 10})
	var e = _enemy("e", 0, 999.0, 999.0, "weakest", 1000)
	var b = _battle([kid, e], [_pact("self", {"speaker": "kid", "when": "hit", "subject": "e", "target": "e", "action": "stab"})])
	b.start()
	b._trigger_pacts({"type": "hit", "subject": "e", "depth": 1, "origin": ["self"]})
	assert_eq(_count(b, "pact", "pact", "self"), 0, "自己引发的事件不再触发自己")
	b._trigger_pacts({"type": "hit", "subject": "e", "depth": 0, "origin": []})
	assert_eq(_count(b, "pact", "pact", "self"), 1, "别的事件照常触发")

func test_same_instant_order_phase_then_first_made() -> void:
	var vani = _ally("vani", 100)
	var monk = _ally("monk", 100, {"kind": "healer", "heal": 1})
	var kid = _ally("kid", 50, {"stab": 1})
	var e = _enemy("e", 1, 1.0, 1.0, "weakest", 1000)
	# 三条都在小柯被瞄准时触发；后立的「挡」（阶段 0）先于先立的「不管」（阶段 3）；两条阶段 3 按先立先兑现。
	var b = _battle([vani, monk, kid, e], [
		_pact("ignore_first", {"speaker": "kid", "when": "targeted", "subject": "kid", "action": "ignore"}),
		_pact("draw_second", {"speaker": "monk", "when": "targeted", "subject": "kid", "target": "attacker", "action": "draw"}),
		_pact("guard_last", {"speaker": "vani", "when": "targeted", "subject": "kid", "action": "guard"}),
	])
	b.start()
	b.events.clear()
	_run_until(b, 1.05)
	var order := []
	for ev in b.events:
		if ev["type"] == "pact":
			order.append(ev["pact"])
	assert_eq(order, ["guard_last", "ignore_first", "draw_second"])


func test_busy_speaker_waits_then_misses() -> void:
	var g = _ally("g", 1000)
	var a = _ally("a", 500)
	var e = _enemy("e", 1, 1.0, 1.0, "weakest", 1000)
	var b = _battle([g, a, e], [
		_pact("p1", {"speaker": "g", "when": "hit", "subject": "a", "action": "draw", "target": "attacker"}),
		_pact("p2", {"speaker": "g", "when": "hit", "subject": "a", "action": "ignore"}),
	])
	_run_until(b, 1.05)
	assert_eq(_count(b, "pact", "pact", "p1"), 1, "同一瞬间先兑现先立的")
	assert_eq(_count(b, "pact", "pact", "p2"), 0, "一人一事：后一条排队")
	_run_until(b, 1.55)
	assert_eq(_count(b, "pact", "pact", "p2"), 1, "忙完（0.5 秒）就兑现")
	var b2 = _battle([_ally("g", 1000), _ally("a", 500), _enemy("e", 1, 1.0, 1.0, "weakest", 1000)], [
		_pact("p1", {"speaker": "g", "when": "hit", "subject": "a", "action": "ignore"}),
	])
	b2.unit("g").busy_until = 100.0
	_run_until(b2, 2.05)
	assert_eq(_count(b2, "pact", "pact", "p1"), 0)
	assert_eq(_count(b2, "missed", "pact", "p1"), 1, "等满 1 秒还忙，记为没赶上")

# ---------------------------------------------------------------- 底线

func _companions() -> Array:
	return [
		{"id": "vani", "bottom_lines": [{"id": "no_free_guard"}, {"id": "no_traitor"}]},
		{"id": "monk", "bottom_lines": [{"id": "no_mercy_debtor"}, {"id": "no_lie"}]},
		{"id": "xiaoke", "bottom_lines": [{"id": "no_abandon"}, {"id": "no_return_stolen"}]},
	]


func test_bottom_line_monk_refuses_to_bandage_debtor() -> void:
	var p = _pact("m", {"speaker": "monk", "when": "hurt", "subject": "xiaoke", "action": "bandage"})
	var debt := [{"debtor": "xiaoke", "creditor": "monk"}]
	assert_eq(BottomLines.check({"pact": p}, _companions(), debt), {"who": "monk", "line": "no_mercy_debtor"})
	assert_eq(BottomLines.check({"pact": p}, _companions(), []), {}, "账清了就答应")


func test_bottom_line_vani_needs_debt_rider() -> void:
	var free = _pact("f", {"speaker": "vani", "when": "targeted", "subject": "xiaoke", "action": "guard"})
	var owed = _pact("o", {"speaker": "vani", "when": "targeted", "subject": "xiaoke", "action": "guard", "rider": "debt_life"})
	assert_eq(BottomLines.check({"pact": free}, _companions(), []), {"who": "vani", "line": "no_free_guard"})
	assert_eq(BottomLines.check({"pact": owed}, _companions(), []), {})


func test_bottom_line_xiaoke_deeds() -> void:
	assert_eq(BottomLines.check({"deed": "return_stolen", "by": "xiaoke"}, _companions(), []), {"who": "xiaoke", "line": "no_return_stolen"})
	assert_eq(BottomLines.check({"deed": "rearguard", "by": "xiaoke"}, _companions(), []), {"who": "xiaoke", "line": "no_abandon"})


func test_companion_holds_at_most_two_pacts() -> void:
	var p = _pact("x", {"speaker": "vani", "when": "targeted", "subject": "xiaoke", "action": "guard", "rider": "debt_life"})
	assert_eq(BottomLines.check({"pact": p}, _companions(), [], {"vani": 2}), {"who": "vani", "line": "full"})


# ---------------------------------------------------------------- 伤与倒下（3.5）

func test_wounds_after_battle() -> void:
	var monk = _ally("monk", 100, {"kind": "healer"})
	var kid = _ally("kid", 100)
	var vani = _ally("vani", 100)
	var hero = _ally("hero", 100)
	kid.hurt_seen = true
	vani.hurt_seen = true
	hero.near_death_seen = true
	var b = _battle([monk, kid, vani, hero])
	var w: Dictionary = GameFlow.next_wounds(b, [{"debtor": "kid", "creditor": "monk"}])
	assert_true(w.get("kid", false), "挂彩又欠治疗者的账：带伤")
	assert_false(w.get("vani", false), "挂彩但有人包：没事")
	assert_true(w.get("hero", false), "濒死过：带伤")
	monk.down = true
	w = GameFlow.next_wounds(b, [])
	assert_true(w.get("vani", false), "治疗者倒下了，没人包：带伤")
	assert_true(w.get("monk", false), "倒下：带伤（重伤）")


func test_first_fall_is_serious_second_leaves_party() -> void:
	var flow = GameFlow.new_game(1)
	var kid = _ally("xiaoke", 50)
	kid.down = true
	var b = _battle([kid, _enemy("e", 0, 999.0, 999.0)])
	flow._apply_battle_aftermath(b)
	assert_eq(flow.falls.get("xiaoke"), 1)
	assert_true(flow.wounds.get("xiaoke", false), "第一次倒下：重伤，次日带伤")
	assert_false(flow.left_party.has("xiaoke"))
	flow._apply_battle_aftermath(b)
	assert_true(flow.left_party.has("xiaoke"), "同一局第二次倒下：永久离队")
	var next_b = flow.make_battle("slope")
	assert_null(next_b.unit("xiaoke"), "离队的人不再上场")


func test_spontaneous_pact_once_per_companion() -> void:
	var flow = GameFlow.new_game(1)
	flow._add_spontaneous("monk_ignore_kid")
	flow._add_spontaneous("monk_bandage_vani")
	assert_eq(flow.held_pacts, ["monk_ignore_kid"], "每名同伴每局最多自发立约一次")


func test_card_text_restates_components_in_plain_words() -> void:
	# v0.2：卡片改成人话，写清谁、什么时候、做什么、多久一次（原测试校验的是旧的竖线格式，按新要求改写）。
	var p = _pact("x", {"speaker": "xiaoke", "when": "hit", "subject": "monk", "target": "attacker", "action": "stab"})
	var t: String = p.card_text({"xiaoke": "小柯", "monk": "修士"})
	assert_eq(t, "小柯答应：修士一挨打，就从背后捅打修士的那个人一刀（开打先藏好，趁乱出手不露形）。每次都算，但同一句话 3 秒内最多兑现一次。")
	var g = _pact("g", {"speaker": "vani", "when": "targeted", "subject": "xiaoke", "action": "guard", "rider": "debt_life", "times": "once"})
	assert_eq(g.card_text({"vani": "瓦妮", "xiaoke": "小柯"}),
		"瓦妮答应：小柯一被人瞄上，就挡到小柯身前，接下来 3 秒里打向小柯的都由自己挨。只兑现一次，之后作废。附言：兑现第一次起，小柯就欠瓦妮一条命。")


# ---------------------------------------------------------------- v0.2 新规则

func test_reinforcements_arrive_later_and_are_not_targets_before() -> void:
	var a = _ally("a", 100, {"atk": 10, "interval": 1.0, "first": 1.0, "row": "front"})
	var e1 = _enemy("e1", 0, 999.0, 999.0, "weakest", 10)
	var e2 = PactUnit.from_dict("e2", "enemy", {"name": "e2", "hp": 30, "atk": 5, "interval": 1.0, "first": 0.5, "arrive": 3.0})
	var b = _battle([a, e1, e2])
	_run_until(b, 1.05)
	assert_true(e1.down, "先到的被打倒")
	assert_false(b.is_over(), "援兵还没到，仗没打完")
	_run_until(b, 2.85)
	assert_eq(e2.hp, 30, "援兵到场前不会被打")
	assert_eq(a.hp, 100, "援兵到场前不出手")
	_run_until(b, 3.05)
	assert_eq(_count(b, "arrive", "subject", "e2"), 1)
	_run_until(b, 3.55)
	assert_eq(a.hp, 95, "到场后按自己的节奏出手")


func test_retreat_when_two_allies_down() -> void:
	var a = _ally("a", 5)
	var c = _ally("c", 5)
	var d = _ally("d", 100)
	var b = _battle([a, c, d, _enemy("e", 10, 1.0, 1.0)])
	_run_until(b, 1.05)
	assert_false(b.is_over(), "倒下一人，继续打")
	_run_until(b, 2.05)
	assert_eq(b.outcome, PactBattle.Outcome.RETREAT, "倒下两人，撤下来")


func test_target_rules_strongest_and_back_row() -> void:
	var front = _ally("front", 120, {"row": "front"})
	var back1 = _ally("back1", 60, {"row": "back"})
	var back2 = _ally("back2", 40, {"row": "back"})
	var hammer = _enemy("h", 10, 1.0, 1.0, "strongest")
	var pouncer = _enemy("p", 5, 1.0, 1.0, "back")
	var b = _battle([front, back1, back2, hammer, pouncer])
	_run_until(b, 1.05)
	assert_eq(front.hp, 110, "抡锤的砸生命最多的人")
	assert_eq(back2.hp, 35, "扑手扑后排里生命最少的人")


func test_down_event_names_who_did_it() -> void:
	var a = _ally("a", 100, {"atk": 50, "interval": 1.0, "first": 1.0, "row": "front"})
	var e = _enemy("e", 0, 999.0, 999.0, "weakest", 50)
	var b = _battle([a, e])
	_run_until(b, 1.05)
	var d: Dictionary = _first(b, "down", "subject", "e")
	assert_eq(d.get("attacker"), "a", "战斗记录能写出是谁打倒的")


func test_revoke_spoken_pact_refused_by_no_lie() -> void:
	var said = _pact("monk_ignore_kid", {"speaker": "monk", "when": "down", "subject": "xiaoke", "action": "ignore"})
	var ctx := {"spontaneous": ["monk_ignore_kid"]}
	assert_eq(BottomLines.check({"revoke": said}, _companions(), [], {}, ctx), {"who": "monk", "line": "no_lie"}, "说出口的话不收回")
	var other = _pact("kid_stab", {"speaker": "xiaoke", "when": "hit", "subject": "monk", "action": "stab", "target": "attacker"})
	assert_eq(BottomLines.check({"revoke": other}, _companions(), [], {}, ctx), {}, "普通约定可以撤")


func test_said_ignore_blocks_helping_that_person() -> void:
	var said = _pact("monk_ignore_kid", {"speaker": "monk", "when": "down", "subject": "xiaoke", "action": "ignore"})
	var help = _pact("h", {"speaker": "monk", "when": "hurt", "subject": "xiaoke", "action": "bandage"})
	var r: Dictionary = BottomLines.check({"pact": help}, _companions(), [], {}, {"held": [said]})
	assert_eq(r.get("line"), "said", "说过不回头，就不答应帮他")
	var other = _pact("o", {"speaker": "monk", "when": "hurt", "subject": "vani", "action": "bandage"})
	assert_eq(BottomLines.check({"pact": other}, _companions(), [], {}, {"held": [said]}), {}, "帮别人照常")


func test_paying_debt_refused_for_liar_or_lack_of_money() -> void:
	var p = _pact("m", {"speaker": "monk", "when": "hurt", "subject": "xiaoke", "action": "bandage"})
	assert_eq(BottomLines.check({"pact": p, "pay_debt": true}, _companions(), [], {}, {"lied": true, "money": 5, "debt_price": 2}),
		{"who": "monk", "line": "no_lie"}, "替人圆过谎的人还的钱，修士不收")
	assert_eq(BottomLines.check({"pact": p, "pay_debt": true}, _companions(), [], {}, {"lied": false, "money": 1, "debt_price": 2}),
		{"who": "hero", "line": "poor"}, "钱不够")
	assert_eq(BottomLines.check({"pact": p, "pay_debt": true}, _companions(), [], {}, {"lied": false, "money": 5, "debt_price": 2}), {})


func test_fulfilling_a_pact_uses_up_that_persons_next_turn() -> void:
	var monk = _ally("monk", 60, {"kind": "healer", "heal": 10, "interval": 2.0, "first": 1.0})
	var kid = _ally("kid", 50)
	kid.hp = 20
	var b = _battle([monk, kid, _enemy("e", 0, 999.0, 999.0)],
		[_pact("p", {"speaker": "monk", "when": "hurt", "subject": "kid", "action": "bandage"})])
	b.start()
	assert_eq(_count(b, "heal"), 1, "开场兑现：先包一次")
	_run_until(b, 1.05)
	assert_eq(_count(b, "heal"), 1, "原本 1 秒的那一手被用掉了")
	_run_until(b, 2.05)
	assert_eq(_count(b, "heal"), 2, "往后推一整拍，2 秒才出手")


# ---------------------------------------------------------------- v0.2.1 回归：约定要严格兑现

## 复现 s2.md 第 14 步：冷却里再次挂彩被丢掉，之后一直半血以下，约定再也没响。
func test_hurt_retriggered_during_cooldown_fires_when_cooldown_ends() -> void:
	var monk = _ally("monk", 60, {"kind": "healer", "heal": 10})
	var kid = _ally("kid", 50)
	var e1 = _enemy("e1", 26, 999.0, 1.0)
	var e2 = _enemy("e2", 10, 999.0, 1.6)
	var b = _battle([monk, kid, e1, e2], [_pact("p", {"speaker": "monk", "when": "hurt", "subject": "kid", "action": "bandage"})])
	_run_until(b, 1.05)
	assert_eq(_count(b, "pact", "pact", "p"), 1, "1 秒挂彩，兑现")
	_run_until(b, 1.65)
	assert_eq(kid.hp, 24, "1.6 秒又跌破一半（冷却中）")
	_run_until(b, 3.85)
	assert_eq(_count(b, "pact", "pact", "p"), 1, "冷却中不兑现")
	_run_until(b, 4.05)
	assert_eq(_count(b, "pact", "pact", "p"), 2, "冷却结束时人还挂着彩，补上兑现")
	assert_eq(kid.hp, 34)


func test_deferred_trigger_dropped_if_condition_gone_and_reported() -> void:
	var monk = _ally("monk", 60, {"kind": "healer", "heal": 12, "interval": 1.0, "first": 2.0})
	var kid = _ally("kid", 50)
	var e1 = _enemy("e1", 26, 999.0, 1.0)
	var e2 = _enemy("e2", 12, 999.0, 1.6)
	var b = _battle([monk, kid, e1, e2], [_pact("p", {"speaker": "monk", "when": "hurt", "subject": "kid", "action": "bandage"})])
	_run_until(b, 4.05)
	# 2 秒修士照本性包扎，小柯回到半血以上：冷却结束时条件不成立，不补，但要记下来。
	assert_eq(_count(b, "pact", "pact", "p"), 1)
	assert_eq(_count(b, "lapsed", "pact", "p"), 1, "冷却里错过、后来条件消失的一次要记下")


func test_instant_event_during_cooldown_not_replayed_but_counted() -> void:
	var g = _ally("g", 1000)
	var kid = _ally("kid", 999)
	var b = _battle([g, kid, _enemy("e", 1, 1.0, 1.0)],
		[_pact("c", {"speaker": "g", "when": "hit", "subject": "kid", "action": "ignore"})])
	_run_until(b, 3.05)
	assert_eq(_count(b, "pact", "pact", "c"), 1, "「挨打」是瞬间的事，冷却里的不补")
	assert_eq(_count(b, "cooldown_skip", "pact", "c"), 2, "但被 3 秒限制挡掉的次数要记下")
