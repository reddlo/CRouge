extends "res://tests/test_case.gd"

const F := preload("res://tests/fixtures.gd")
const Config := preload("res://scripts/combat/combat_config.gd")
const Unit := preload("res://scripts/combat/unit.gd")
const CombatState := preload("res://scripts/combat/combat_state.gd")
const CombatAI := preload("res://scripts/combat/combat_ai.gd")
const BattleFactory := preload("res://scripts/combat/battle_factory.gd")

const MAX_TURNS := 1000


func test_enemy_attacks_adjacent_target_without_moving() -> void:
	var e := F.enemy("e", Vector2i(2, 2), {"initiative": 9, "attack": 3})
	var l := F.leader(Vector2i(2, 3))
	var s := F.state([l, e])
	CombatAI.take_turn(s)
	assert_eq(e.cell, Vector2i(2, 2), "已经贴身就不移动")
	assert_eq(l.hp, 7)
	assert_eq(s.current_unit(), l, "AI 行动后结束回合")


func test_enemy_moves_into_range_and_attacks_weakest() -> void:
	# 主角 (1,0) 走 3 步就能打到；残血同伴 (1,2) 要走 4 步，正好在移动力内。
	var e := F.enemy("e", Vector2i(4, 0), {"initiative": 9, "move_range": 4, "attack": 2})
	var l := F.leader(Vector2i(0, 0), {"max_hp": 20})
	var weak := F.ally("weak", Vector2i(1, 2), {"max_hp": 5})
	var s := F.state([l, weak, e])
	CombatAI.take_turn(s)
	assert_eq(weak.hp, 3, "优先攻击可打到的最低血目标")
	assert_eq(l.hp, 20)
	assert_eq(s.grid.distance(e.cell, weak.cell), 1)


func test_enemy_approaches_when_out_of_reach() -> void:
	var e := F.enemy("e", Vector2i(7, 0), {"initiative": 9, "move_range": 2})
	var l := F.leader(Vector2i(0, 0))
	var s := F.state([l, e])
	CombatAI.take_turn(s)
	assert_eq(e.cell, Vector2i(5, 0), "朝目标走满移动力")
	assert_eq(l.hp, l.max_hp, "够不着就不攻击")


func test_ai_routes_around_wall() -> void:
	# 墙挡住直线路线，AI 要绕路而不是卡在墙边。
	var wall: Array = [Vector2i(3, 0), Vector2i(3, 1), Vector2i(3, 2)]
	var e := F.enemy("e", Vector2i(4, 0), {"initiative": 9, "move_range": 3})
	var l := F.leader(Vector2i(0, 0))
	var s := F.state([l, e], Config.ControlMode.FULL_PARTY, Config.LeaderDeathRule.END_RUN, Vector2i(6, 6), wall)
	CombatAI.take_turn(s)
	assert_eq(e.cell, Vector2i(4, 3), "沿最短可行路线绕墙")


func test_ranged_ai_keeps_distance_it_needs() -> void:
	var e := F.enemy("archer", Vector2i(7, 0), {"initiative": 9, "move_range": 2, "attack_range": 3})
	var l := F.leader(Vector2i(2, 0))
	var s := F.state([l, e])
	CombatAI.take_turn(s)
	assert_eq(e.cell, Vector2i(5, 0), "只走到射程边缘（步数最少）")
	assert_eq(l.hp, l.max_hp - e.attack)


func test_companion_ai_in_leader_only_mode_targets_enemies() -> void:
	var l := F.leader(Vector2i(0, 0), {"initiative": 1})
	var a := F.ally("a", Vector2i(0, 1), {"initiative": 9, "attack": 4})
	var e := F.enemy("e", Vector2i(3, 1), {"initiative": 5})
	var s := F.state([l, a, e], Config.ControlMode.LEADER_ONLY)
	assert_eq(s.current_unit(), a)
	assert_true(s.is_ai_controlled(a))
	CombatAI.take_turn(s)
	assert_eq(e.hp, 6, "AI 同伴攻击敌人")
	assert_eq(l.hp, l.max_hp, "AI 同伴不会攻击主角")
	assert_eq(s.grid.distance(a.cell, e.cell), 1)


func test_companion_ai_can_kill_and_win() -> void:
	var l := F.leader(Vector2i(0, 0), {"initiative": 1})
	var a := F.ally("a", Vector2i(2, 2), {"initiative": 9, "attack": 50})
	var e := F.enemy("e", Vector2i(2, 4), {"initiative": 5})
	var s := F.state([l, a, e], Config.ControlMode.LEADER_ONLY)
	CombatAI.take_turn(s)
	assert_false(e.is_alive)
	assert_eq(s.outcome, CombatState.Outcome.VICTORY)


func test_ai_does_nothing_when_battle_over() -> void:
	var l := F.leader(Vector2i(0, 0), {"attack": 99})
	var e := F.enemy("e", Vector2i(1, 0), {"initiative": 1})
	var s := F.state([l, e])
	s.attack(e)
	CombatAI.take_turn(s)
	assert_eq(s.outcome, CombatState.Outcome.VICTORY)
	assert_eq(l.cell, Vector2i(0, 0))


## 只控主角模式下，主角行动时什么都不做，其余单位全交给 AI，战斗必须能自然结束。
func test_leader_only_default_battle_resolves() -> void:
	var s := BattleFactory.create_default_battle(Config.ControlMode.LEADER_ONLY)
	var turns := _auto_play(s, false)
	assert_true(s.is_over(), "战斗应在 %d 个回合内结束" % MAX_TURNS)
	assert_true(turns < MAX_TURNS)
	_assert_board_consistent(s)


## 全部单位（包括主角）都交给 AI，检验 AI 之间对打能分出胜负、且不会出现非法站位。
func test_full_auto_default_battle_resolves() -> void:
	var s := BattleFactory.create_default_battle(Config.ControlMode.LEADER_ONLY)
	_auto_play(s, true)
	assert_true(s.is_over())
	_assert_board_consistent(s)


func _auto_play(s: CombatState, leader_uses_ai: bool) -> int:
	var turns := 0
	while not s.is_over() and turns < MAX_TURNS:
		var u := s.current_unit()
		if s.is_ai_controlled(u) or leader_uses_ai:
			CombatAI.take_turn(s)
		else:
			s.end_turn()
		turns += 1
	return turns


func _assert_board_consistent(s: CombatState) -> void:
	var seen := {}
	for u in s.units:
		if not u.is_alive:
			continue
		assert_true(s.grid.is_walkable(u.cell), "%s 站在不可走的格子" % u.id)
		assert_false(seen.has(u.cell), "%s 与其他单位重叠" % u.id)
		seen[u.cell] = true
		assert_true(u.hp > 0 and u.hp <= u.max_hp)
