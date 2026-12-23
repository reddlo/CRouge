extends RefCounted
## 构建原型用的默认战斗。数值和名字都是占位，等正式设计替换。
## 每次调用都返回全新的状态，“重新开始”就是再调一次。

const Config := preload("res://scripts/combat/combat_config.gd")
const Unit := preload("res://scripts/combat/unit.gd")
const BattleGrid := preload("res://scripts/combat/battle_grid.gd")
const CombatState := preload("res://scripts/combat/combat_state.gd")

const GRID_WIDTH := 12
const GRID_HEIGHT := 8
const OBSTACLES: Array[Vector2i] = [
	Vector2i(4, 1), Vector2i(4, 2), Vector2i(7, 5), Vector2i(7, 6),
	Vector2i(5, 4), Vector2i(6, 3),
]


static func create_default_battle(
		control_mode: Config.ControlMode = Config.DEFAULT_CONTROL_MODE,
		leader_death_rule: Config.LeaderDeathRule = Config.LEADER_DEATH_RULE) -> CombatState:
	var grid := BattleGrid.new(GRID_WIDTH, GRID_HEIGHT, OBSTACLES)
	var units: Array[Unit] = [
		Unit.new("leader", "主角", Unit.Team.PLAYER,
			_stats(30, 8, 4, 1, 12), Vector2i(1, 3), true),
		Unit.new("ally_melee", "近战同伴", Unit.Team.PLAYER,
			_stats(28, 7, 3, 1, 10), Vector2i(1, 5)),
		Unit.new("ally_ranged", "远程同伴", Unit.Team.PLAYER,
			_stats(18, 6, 3, 3, 11), Vector2i(0, 4)),
		Unit.new("ally_scout", "斥候同伴", Unit.Team.PLAYER,
			_stats(20, 5, 5, 1, 14), Vector2i(1, 1)),
		Unit.new("enemy_a", "甲兵", Unit.Team.ENEMY,
			_stats(16, 5, 3, 1, 9), Vector2i(10, 2)),
		Unit.new("enemy_b", "乙兵", Unit.Team.ENEMY,
			_stats(16, 5, 3, 1, 8), Vector2i(10, 5)),
		Unit.new("enemy_archer", "射手", Unit.Team.ENEMY,
			_stats(12, 4, 2, 3, 7), Vector2i(11, 4)),
		Unit.new("enemy_boss", "首领", Unit.Team.ENEMY,
			_stats(30, 8, 3, 1, 6), Vector2i(11, 3)),
	]
	return CombatState.new(grid, units, control_mode, leader_death_rule)


static func _stats(max_hp: int, attack: int, move_range: int, attack_range: int, initiative: int) -> Dictionary:
	return {
		"max_hp": max_hp,
		"attack": attack,
		"move_range": move_range,
		"attack_range": attack_range,
		"initiative": initiative,
	}
