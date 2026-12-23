extends RefCounted
## 测试用的小型战斗构造工具。

const Config := preload("res://scripts/combat/combat_config.gd")
const Unit := preload("res://scripts/combat/unit.gd")
const BattleGrid := preload("res://scripts/combat/battle_grid.gd")
const CombatState := preload("res://scripts/combat/combat_state.gd")


## overrides 可覆盖 max_hp / attack / move_range / attack_range / initiative。
static func unit(id: String, team: Unit.Team, cell: Vector2i, overrides := {}, is_leader := false) -> Unit:
	var stats := {"max_hp": 10, "attack": 4, "move_range": 3, "attack_range": 1, "initiative": 5}
	stats.merge(overrides, true)
	return Unit.new(id, id, team, stats, cell, is_leader)


static func leader(cell: Vector2i, overrides := {}) -> Unit:
	return unit("leader", Unit.Team.PLAYER, cell, overrides, true)


static func ally(id: String, cell: Vector2i, overrides := {}) -> Unit:
	return unit(id, Unit.Team.PLAYER, cell, overrides)


static func enemy(id: String, cell: Vector2i, overrides := {}) -> Unit:
	return unit(id, Unit.Team.ENEMY, cell, overrides)


static func state(units: Array[Unit],
		mode: Config.ControlMode = Config.ControlMode.FULL_PARTY,
		rule: Config.LeaderDeathRule = Config.LeaderDeathRule.END_RUN,
		size := Vector2i(8, 8), blocked: Array = []) -> CombatState:
	return CombatState.new(BattleGrid.new(size.x, size.y, blocked), units, mode, rule)
