extends RefCounted
## 战斗单位的纯数据。没有任何画面逻辑。

enum Team { PLAYER, ENEMY }

var id: String
var display_name: String
var team: Team
var max_hp: int
var hp: int
var attack: int
var move_range: int
var attack_range: int
var initiative: int
var cell: Vector2i
var is_leader: bool

var is_alive: bool:
	get:
		return hp > 0


## stats 需要包含 max_hp / attack / move_range / attack_range / initiative。
func _init(p_id: String, p_name: String, p_team: Team, stats: Dictionary, p_cell: Vector2i, p_is_leader := false) -> void:
	for key in ["max_hp", "attack", "move_range", "attack_range", "initiative"]:
		assert(stats.has(key), "单位 %s 缺少属性 %s" % [p_id, key])
	id = p_id
	display_name = p_name
	team = p_team
	max_hp = int(stats["max_hp"])
	hp = max_hp
	attack = int(stats["attack"])
	move_range = int(stats["move_range"])
	attack_range = int(stats["attack_range"])
	initiative = int(stats["initiative"])
	cell = p_cell
	is_leader = p_is_leader


## 扣血并返回实际扣除量；生命值不会低于 0。
func take_damage(amount: int) -> int:
	var dealt: int = clampi(amount, 0, hp)
	hp -= dealt
	return dealt


func is_enemy_of(other: RefCounted) -> bool:
	return team != other.team
