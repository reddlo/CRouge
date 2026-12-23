extends "res://tests/test_case.gd"
## 主角阵亡相关规则：同伴接着打、接任主控、全灭判负、同伴获胜、重开恢复、旧的直接判负配置。

const F := preload("res://tests/fixtures.gd")
const Config := preload("res://scripts/combat/combat_config.gd")
const Unit := preload("res://scripts/combat/unit.gd")
const CombatState := preload("res://scripts/combat/combat_state.gd")
const CombatAI := preload("res://scripts/combat/combat_ai.gd")
const BattleFactory := preload("res://scripts/combat/battle_factory.gd")

const CONTINUE := Config.LeaderDeathRule.CONTINUE_WITH_COMPANIONS
const MAX_STEPS := 1000


func test_default_rule_is_companions_fight_on() -> void:
	assert_eq(Config.LEADER_DEATH_RULE, CONTINUE, "默认：主角阵亡后同伴接着打")
	assert_eq(BattleFactory.create_default_battle().leader_death_rule, CONTINUE)


func test_full_party_leader_death_battle_continues() -> void:
	var l := F.leader(Vector2i(0, 0))
	var a := F.ally("a", Vector2i(0, 2))
	var b := F.ally("b", Vector2i(0, 4))
	var k := _killer(Vector2i(7, 7))
	var s := F.state([l, a, b, k], Config.ControlMode.FULL_PARTY)
	_kill(s, k, l)
	assert_eq(s.outcome, CombatState.Outcome.ONGOING, "主角阵亡后战斗继续")
	assert_eq(s.commander, a, "下一名存活同伴接任主控")
	assert_true(s.is_commander_successor())
	assert_false(s.is_ai_controlled(a), "全队手控：同伴照常手控")
	assert_false(s.is_ai_controlled(b), "全队手控：同伴照常手控")
	s.end_turn()
	assert_eq(s.current_unit(), a, "跳过阵亡主角，轮到同伴")
	assert_true(s.move_to(Vector2i(1, 2)), "同伴可以正常行动")


func test_leader_only_next_companion_takes_command() -> void:
	var l := F.leader(Vector2i(0, 0))
	var a := F.ally("a", Vector2i(0, 2))
	var b := F.ally("b", Vector2i(0, 4))
	var k := _killer(Vector2i(7, 7))
	var s := F.state([l, a, b, k], Config.ControlMode.LEADER_ONLY)
	assert_eq(s.commander, l, "开局主控是主角")
	assert_true(s.is_ai_controlled(a))
	var changes: Array = []
	s.commander_changed.connect(func(prev: Unit, next: Unit) -> void: changes.append([prev, next]))
	_kill(s, k, l)
	assert_eq(s.outcome, CombatState.Outcome.ONGOING)
	assert_eq(s.commander, a, "按队伍顺序由下一名存活同伴接任")
	assert_false(s.is_ai_controlled(a), "接任者由玩家操作")
	assert_true(s.is_ai_controlled(b), "其余同伴仍由 AI 控制")
	assert_eq(changes, [[l, a]], "发出接任信号")
	assert_true(s.messages.has("a 接任主控（接替 leader）"), "日志说明谁接任")
	# 接任后切换模式仍然按主控划分。
	s.set_control_mode(Config.ControlMode.FULL_PARTY)
	assert_false(s.is_ai_controlled(b))
	s.set_control_mode(Config.ControlMode.LEADER_ONLY)
	assert_false(s.is_ai_controlled(a))
	assert_true(s.is_ai_controlled(b))


func test_succession_skips_dead_and_repeats() -> void:
	var l := F.leader(Vector2i(0, 0))
	var a := F.ally("a", Vector2i(0, 2))
	var b := F.ally("b", Vector2i(0, 4))
	var c := F.ally("c", Vector2i(0, 6))
	var k := _killer(Vector2i(7, 7))
	var s := F.state([l, a, b, c, k], Config.ControlMode.LEADER_ONLY)
	_kill(s, k, a)
	assert_eq(s.commander, l, "同伴阵亡不影响主控")
	_kill(s, k, l)
	assert_eq(s.commander, b, "跳过已阵亡的同伴")
	_kill(s, k, b)
	assert_eq(s.commander, c, "接任者阵亡后继续顺延")
	assert_false(s.is_ai_controlled(c))
	assert_eq(s.outcome, CombatState.Outcome.ONGOING)


func test_whole_party_dead_is_defeat() -> void:
	var l := F.leader(Vector2i(0, 0))
	var a := F.ally("a", Vector2i(0, 2))
	var k := _killer(Vector2i(7, 7))
	var s := F.state([l, a, k], Config.ControlMode.LEADER_ONLY)
	_kill(s, k, l)
	assert_eq(s.outcome, CombatState.Outcome.ONGOING)
	_kill(s, k, a)
	assert_eq(s.outcome, CombatState.Outcome.DEFEAT, "全队阵亡才判负")
	assert_null(s.current_unit())


func test_successor_wins_battle() -> void:
	var l := F.leader(Vector2i(0, 0))
	var a := F.ally("a", Vector2i(6, 7), {"attack": 99, "initiative": 1})
	var k := _killer(Vector2i(7, 7))
	var s := F.state([l, a, k], Config.ControlMode.LEADER_ONLY)
	_kill(s, k, l)
	s.end_turn()
	assert_eq(s.current_unit(), a)
	assert_false(s.is_ai_controlled(a), "接任者由玩家手控")
	assert_true(s.attack(k))
	assert_eq(s.outcome, CombatState.Outcome.VICTORY, "同伴打赢也算胜利")


func test_ai_companion_wins_after_leader_death() -> void:
	var l := F.leader(Vector2i(0, 0))
	var a := F.ally("a", Vector2i(0, 4))
	var b := F.ally("b", Vector2i(6, 7), {"attack": 99, "initiative": 1})
	var k := _killer(Vector2i(7, 7))
	var s := F.state([l, a, b, k], Config.ControlMode.LEADER_ONLY)
	_kill(s, k, l)
	_advance_to(s, b)
	assert_true(s.is_ai_controlled(b), "非接任同伴仍由 AI 控制")
	CombatAI.take_turn(s)
	assert_eq(s.outcome, CombatState.Outcome.VICTORY)


## 只控主角模式下主角阵亡后：战斗不会卡住，玩家始终只操作主控一人。
func test_leader_only_never_stalls_after_leader_death() -> void:
	var l := F.leader(Vector2i(2, 2), {"max_hp": 1})
	var a := F.ally("a", Vector2i(0, 0))
	var b := F.ally("b", Vector2i(0, 7))
	var e1 := F.enemy("e1", Vector2i(3, 2), {"initiative": 9})
	var e2 := F.enemy("e2", Vector2i(7, 7))
	var s := F.state([l, a, b, e1, e2], Config.ControlMode.LEADER_ONLY)
	var steps := 0
	var saw_successor_turn := false
	while not s.is_over() and steps < MAX_STEPS:
		var u := s.current_unit()
		for p in s.living_units(Unit.Team.PLAYER):
			assert_eq(s.is_ai_controlled(p), p != s.commander, "只有主控归玩家")
		if s.is_ai_controlled(u):
			CombatAI.take_turn(s)
		else:
			assert_eq(u, s.commander)
			saw_successor_turn = saw_successor_turn or s.is_commander_successor()
			CombatAI.take_turn(s)  # 用 AI 代替玩家操作，确保战斗能推进
		steps += 1
	assert_false(l.is_alive, "主角在第一轮就被击杀")
	assert_true(saw_successor_turn, "接任者确实轮到了玩家操作")
	assert_true(s.is_over(), "战斗在 %d 步内结束，没有卡住" % MAX_STEPS)


func test_restart_restores_original_leader() -> void:
	var s := BattleFactory.create_default_battle(Config.ControlMode.LEADER_ONLY)
	var lead := s.leader()
	var enemy := _advance_to_team(s, Unit.Team.ENEMY)
	enemy.attack_range = 99
	lead.hp = 1
	assert_true(s.attack(lead))
	assert_true(s.is_commander_successor(), "前置：主角已阵亡并有人接任")
	var fresh := BattleFactory.create_default_battle(s.control_mode)
	assert_eq(fresh.commander, fresh.leader(), "重开后主控恢复为主角")
	assert_true(fresh.leader().is_alive)
	assert_false(fresh.is_commander_successor())
	assert_false(fresh.is_ai_controlled(fresh.leader()))
	for u in fresh.living_units(Unit.Team.PLAYER):
		if not u.is_leader:
			assert_true(fresh.is_ai_controlled(u), "重开后同伴回到 AI 控制")


func test_end_run_rule_still_available() -> void:
	var l := F.leader(Vector2i(0, 0))
	var a := F.ally("a", Vector2i(0, 2))
	var k := _killer(Vector2i(7, 7))
	var s := F.state([l, a, k], Config.ControlMode.LEADER_ONLY, Config.LeaderDeathRule.END_RUN)
	_kill(s, k, l)
	assert_true(a.is_alive)
	assert_eq(s.outcome, CombatState.Outcome.DEFEAT, "END_RUN：主角阵亡即判负")
	assert_eq(s.commander, l, "END_RUN 下不发生接任")
	assert_true(s.messages.has("主角阵亡，本局结束。"))


# ---------------------------------------------------------------- 工具

## 射程覆盖全图、一击必杀的敌人。
func _killer(cell: Vector2i) -> Unit:
	return F.enemy("killer", cell, {"attack": 99, "attack_range": 99, "initiative": 20})


## 推进回合直到 killer 行动，然后击杀 victim。
func _kill(s: CombatState, killer: Unit, victim: Unit) -> void:
	if s.current_unit() == killer and s.has_attacked:
		s.end_turn()  # 本回合已出过手，等它下一回合
	_advance_to(s, killer)
	assert_true(s.attack(victim), "killer 应能击杀 %s" % victim.id)
	assert_false(victim.is_alive)


func _advance_to(s: CombatState, unit: Unit) -> void:
	for i in 50:
		if s.current_unit() == unit:
			return
		s.end_turn()
	_fail("50 个回合内没轮到 %s" % unit.id)


func _advance_to_team(s: CombatState, team: Unit.Team) -> Unit:
	for i in 50:
		var u := s.current_unit()
		if u.team == team:
			return u
		s.end_turn()
	_fail("50 个回合内没轮到该阵营")
	return null
