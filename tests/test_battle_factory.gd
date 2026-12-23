extends "res://tests/test_case.gd"

const Config := preload("res://scripts/combat/combat_config.gd")
const Unit := preload("res://scripts/combat/unit.gd")
const CombatState := preload("res://scripts/combat/combat_state.gd")
const BattleFactory := preload("res://scripts/combat/battle_factory.gd")


func test_default_battle_setup() -> void:
	var s := BattleFactory.create_default_battle()
	var leaders := 0
	var companions := 0
	for u in s.units:
		assert_true(s.grid.is_walkable(u.cell), "%s 初始位置可走" % u.id)
		if u.team == Unit.Team.PLAYER:
			if u.is_leader:
				leaders += 1
			else:
				companions += 1
	assert_eq(leaders, 1)
	assert_true(companions <= Config.MAX_COMPANIONS)
	assert_true(s.living_units(Unit.Team.ENEMY).size() > 0)
	assert_eq(s.outcome, CombatState.Outcome.ONGOING)
	assert_not_null(s.current_unit())
	assert_eq(s.control_mode, Config.DEFAULT_CONTROL_MODE)
	assert_eq(s.leader_death_rule, Config.LEADER_DEATH_RULE)


func test_restart_creates_fresh_state() -> void:
	var first := BattleFactory.create_default_battle()
	var victim := first.living_units(Unit.Team.ENEMY)[0]
	victim.take_damage(999)
	first.end_turn()
	var second := BattleFactory.create_default_battle(Config.ControlMode.LEADER_ONLY)
	assert_eq(second.round_number, 1)
	assert_eq(second.control_mode, Config.ControlMode.LEADER_ONLY, "重开保留指定的控制模式")
	for u in second.units:
		assert_eq(u.hp, u.max_hp, "重开后 %s 满血" % u.id)
		assert_false(first.units.has(u), "重开不复用上一局的单位对象")
