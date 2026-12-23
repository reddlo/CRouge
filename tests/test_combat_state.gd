extends "res://tests/test_case.gd"

const F := preload("res://tests/fixtures.gd")
const Config := preload("res://scripts/combat/combat_config.gd")
const Unit := preload("res://scripts/combat/unit.gd")
const CombatState := preload("res://scripts/combat/combat_state.gd")


func test_turn_order_by_initiative_then_listing_order() -> void:
	var l := F.leader(Vector2i(0, 0), {"initiative": 5})
	var a := F.ally("a", Vector2i(0, 1), {"initiative": 9})
	var e := F.enemy("e", Vector2i(7, 7), {"initiative": 5})
	var s := F.state([l, a, e])
	assert_eq(s.current_unit(), a, "先攻最高者先行动")
	s.end_turn()
	assert_eq(s.current_unit(), l, "先攻相同按列表顺序")
	s.end_turn()
	assert_eq(s.current_unit(), e)
	assert_eq(s.round_number, 1)
	s.end_turn()
	assert_eq(s.round_number, 2, "所有人行动完进入下一轮")
	assert_eq(s.current_unit(), a)


func test_move_within_range_once_per_turn() -> void:
	var l := F.leader(Vector2i(0, 0), {"move_range": 2})
	var s := F.state([l, F.enemy("e", Vector2i(7, 7), {"initiative": 1})])
	assert_false(s.move_to(Vector2i(0, 3)), "超出移动力")
	assert_eq(l.cell, Vector2i(0, 0))
	assert_true(s.move_to(Vector2i(1, 1)))
	assert_eq(l.cell, Vector2i(1, 1))
	assert_true(s.has_moved)
	assert_false(s.move_to(Vector2i(1, 2)), "一回合只能移动一次")
	assert_true(s.reachable_cells().is_empty())


func test_cannot_move_onto_obstacle_or_unit() -> void:
	var l := F.leader(Vector2i(0, 0))
	var a := F.ally("a", Vector2i(1, 0), {"initiative": 1})
	var s := F.state([l, a, F.enemy("e", Vector2i(7, 7), {"initiative": 1})],
		Config.ControlMode.FULL_PARTY, Config.LeaderDeathRule.END_RUN, Vector2i(8, 8), [Vector2i(0, 1)])
	assert_false(s.can_move_to(Vector2i(1, 0)), "不能站到队友身上")
	assert_false(s.can_move_to(Vector2i(0, 1)), "不能站到障碍上")
	assert_false(s.can_move_to(Vector2i(2, 0)), "不能穿过队友")


func test_attack_range_damage_and_once_per_turn() -> void:
	var l := F.leader(Vector2i(0, 0), {"attack": 3})
	var near := F.enemy("near", Vector2i(1, 0), {"initiative": 1})
	var far := F.enemy("far", Vector2i(3, 0), {"initiative": 1})
	var s := F.state([l, near, far])
	assert_false(s.can_attack(far), "超出射程")
	assert_true(s.attack(near))
	assert_eq(near.hp, 7)
	assert_false(s.attack(near), "一回合只能攻击一次")
	assert_eq(near.hp, 7)


func test_cannot_attack_ally() -> void:
	var l := F.leader(Vector2i(0, 0))
	var a := F.ally("a", Vector2i(1, 0), {"initiative": 1})
	var s := F.state([l, a, F.enemy("e", Vector2i(7, 7), {"initiative": 1})])
	assert_false(s.can_attack(a))
	assert_false(s.attack(a))
	assert_eq(a.hp, a.max_hp)


func test_ranged_attack_after_move() -> void:
	var l := F.leader(Vector2i(0, 0), {"attack_range": 3, "move_range": 2})
	var e := F.enemy("e", Vector2i(5, 0), {"initiative": 1})
	var s := F.state([l, e])
	assert_false(s.can_attack(e))
	assert_true(s.move_to(Vector2i(2, 0)))
	assert_true(s.can_attack(e), "移动后进入射程")
	assert_true(s.attack(e))
	assert_true(s.is_turn_exhausted())


func test_death_frees_cell_and_skips_turn() -> void:
	var l := F.leader(Vector2i(0, 0), {"attack": 99, "initiative": 9})
	var e1 := F.enemy("e1", Vector2i(1, 0), {"initiative": 5})
	var e2 := F.enemy("e2", Vector2i(7, 7), {"initiative": 1})
	var s := F.state([l, e1, e2])
	var died: Array = []
	s.unit_died.connect(func(u: Unit) -> void: died.append(u))
	assert_true(s.attack(e1))
	assert_eq(e1.hp, 0, "生命值不低于 0")
	assert_false(e1.is_alive)
	assert_eq(died, [e1], "发出阵亡信号")
	assert_null(s.unit_at(Vector2i(1, 0)), "尸体不占格子")
	assert_false(s.can_attack(e1), "不能攻击已阵亡单位")
	assert_false(s.remaining_turn_order().has(e1))
	s.end_turn()
	assert_eq(s.current_unit(), e2, "阵亡单位的回合被跳过")
	s.end_turn()
	assert_eq(s.current_unit(), l)
	s.end_turn()
	assert_eq(s.current_unit(), e2, "新一轮不再包含阵亡单位")


func test_victory_when_all_enemies_dead() -> void:
	var l := F.leader(Vector2i(0, 0), {"attack": 99})
	var e := F.enemy("e", Vector2i(1, 0), {"initiative": 1})
	var s := F.state([l, e])
	s.attack(e)
	assert_eq(s.outcome, CombatState.Outcome.VICTORY)
	assert_true(s.is_over())
	assert_null(s.current_unit(), "战斗结束后没有行动单位")
	assert_true(s.remaining_turn_order().is_empty(), "战斗结束后没有剩余行动顺序")
	s.end_turn()
	assert_eq(s.outcome, CombatState.Outcome.VICTORY, "结束后操作无效")


func test_defeat_when_whole_party_dead() -> void:
	var e := F.enemy("e", Vector2i(1, 0), {"attack": 99, "initiative": 9})
	var l := F.leader(Vector2i(0, 0))
	var s := F.state([l, e], Config.ControlMode.FULL_PARTY, Config.LeaderDeathRule.CONTINUE_WITH_COMPANIONS)
	s.attack(l)
	assert_eq(s.outcome, CombatState.Outcome.DEFEAT)


func test_leader_death_ends_run_by_default_rule() -> void:
	var e := F.enemy("e", Vector2i(1, 0), {"attack": 99, "initiative": 9})
	var l := F.leader(Vector2i(0, 0))
	var a := F.ally("a", Vector2i(5, 5))
	var s := F.state([l, a, e], Config.ControlMode.FULL_PARTY, Config.LeaderDeathRule.END_RUN)
	s.attack(l)
	assert_true(a.is_alive)
	assert_eq(s.outcome, CombatState.Outcome.DEFEAT, "END_RUN：主角阵亡即判负")


func test_leader_death_continue_rule() -> void:
	var e := F.enemy("e", Vector2i(1, 0), {"attack": 99, "initiative": 9})
	var l := F.leader(Vector2i(0, 0))
	var a := F.ally("a", Vector2i(5, 5))
	var s := F.state([l, a, e], Config.ControlMode.LEADER_ONLY, Config.LeaderDeathRule.CONTINUE_WITH_COMPANIONS)
	assert_true(s.is_ai_controlled(a), "主角在世时同伴由 AI 控制")
	s.attack(l)
	assert_eq(s.outcome, CombatState.Outcome.ONGOING, "CONTINUE：同伴可继续作战")
	assert_false(s.is_ai_controlled(a), "主角阵亡后同伴交还玩家手控")
	s.end_turn()
	assert_eq(s.current_unit(), a)


func test_default_config_values() -> void:
	assert_eq(Config.LEADER_DEATH_RULE, Config.LeaderDeathRule.END_RUN, "默认：主角阵亡即判负")
	assert_eq(Config.DEFAULT_CONTROL_MODE, Config.ControlMode.FULL_PARTY)


func test_control_mode_switch() -> void:
	var l := F.leader(Vector2i(0, 0))
	var a := F.ally("a", Vector2i(1, 0))
	var e := F.enemy("e", Vector2i(7, 7))
	var s := F.state([l, a, e], Config.ControlMode.FULL_PARTY)
	assert_false(s.is_ai_controlled(l))
	assert_false(s.is_ai_controlled(a), "全队手控：同伴归玩家")
	assert_true(s.is_ai_controlled(e), "敌人永远是 AI")
	var changes := [0]
	s.changed.connect(func() -> void: changes[0] += 1)
	s.set_control_mode(Config.ControlMode.LEADER_ONLY)
	assert_eq(changes[0], 1, "切换模式会通知画面刷新")
	assert_false(s.is_ai_controlled(l), "主角永远归玩家")
	assert_true(s.is_ai_controlled(a), "只控主角：同伴归 AI")
	s.set_control_mode(Config.ControlMode.FULL_PARTY)
	assert_false(s.is_ai_controlled(a))
