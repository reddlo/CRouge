extends RefCounted
## 战斗中的一个单位（我方或敌方）。只存数据，规则在 pact_battle.gd。

var id := ""
var name := ""
var side := "ally"  # "ally" / "enemy"
var kind := "melee"  # melee / healer / rogue / archer / blade
var row := "front"
var max_hp := 1
var hp := 1
var atk := 0
var heal := 0
var stab := 0
var interval := 1.0
var first := 1.0
var target_rule := "weakest"  # weakest / front / strongest / back
var arrive := 0.0  # 援兵：开打后几秒到场
var present := true

# 运行时状态
var next_act := 0.0
var down := false
var hidden := false
var busy_until := 0.0
var guard_until := 0.0
var boost := false
var last_target_id := ""
var forced_target_id := ""
var forced_until := 0.0
var below_hurt := false
var below_near := false
var hurt_seen := false
var near_death_seen := false


static func from_dict(unit_id: String, side_name: String, d: Dictionary):
	var u = load("res://scripts/pact/pact_unit.gd").new()
	u.id = unit_id
	u.side = side_name
	u.name = str(d.get("name", unit_id))
	u.kind = str(d.get("kind", "melee"))
	u.row = str(d.get("row", "front"))
	u.max_hp = int(d.get("hp", 1))
	u.hp = u.max_hp
	u.atk = int(d.get("atk", 0))
	u.heal = int(d.get("heal", 0))
	u.stab = int(d.get("stab", 0))
	u.interval = float(d.get("interval", 1.0))
	u.first = float(d.get("first", 1.0))
	u.target_rule = str(d.get("target_rule", "weakest"))
	u.arrive = float(d.get("arrive", 0.0))
	u.present = u.arrive <= 0.0
	u.next_act = u.arrive + u.first
	return u


func alive() -> bool:
	return not down


func ratio() -> float:
	return float(hp) / float(max_hp)
