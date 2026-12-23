extends RefCounted
## 简单战斗 AI：敌人和“交给 AI 的同伴”共用。
## 策略：
##   1. 原地就能打到人 -> 打血最少的那个；
##   2. 否则找一个走得到、且能打到人的格子，优先目标血少、其次步数少；
##   3. 都没有 -> 朝最近的敌对单位靠近；
##   4. 能攻击就攻击，然后结束回合。
## 全部是确定性的（无随机），方便测试和复现。

const CombatState := preload("res://scripts/combat/combat_state.gd")
const Unit := preload("res://scripts/combat/unit.gd")
const BattleGrid := preload("res://scripts/combat/battle_grid.gd")


## 替当前单位走完整个回合（移动 + 攻击 + 结束回合）。
static func take_turn(state: CombatState) -> void:
	var unit := state.current_unit()
	if unit == null:
		return
	if _weakest(state.attackable_targets()) == null:
		var dest := choose_destination(state)
		if dest != unit.cell:
			state.move_to(dest)
	var target := _weakest(state.attackable_targets())
	if target != null:
		state.attack(target)
	state.end_turn()


## 计算当前单位本回合要走到的格子（可能就是原地）。
static func choose_destination(state: CombatState) -> Vector2i:
	var unit := state.current_unit()
	var opponents := _opponents(state, unit)
	if opponents.is_empty():
		return unit.cell

	var candidates := {unit.cell: 0}
	candidates.merge(state.reachable_cells())

	# 优先：能打到人的落脚点。
	var best_cell := unit.cell
	var best_key := []
	for c: Vector2i in candidates:
		var target := _weakest(_opponents_in_range(c, unit.attack_range, opponents))
		if target == null:
			continue
		var key := [target.hp, candidates[c]]
		if best_key.is_empty() or _key_less(key, best_key):
			best_key = key
			best_cell = c
	if not best_key.is_empty():
		return best_cell

	# 其次：朝最近的敌对单位靠近（按真实寻路距离，绕开障碍与其他单位）。
	var sources: Array = []
	for o in opponents:
		sources.append(o.cell)
	var blockers := state.occupied_cells(unit)
	for o in opponents:
		blockers.erase(o.cell)
	var field := state.grid.distance_field(sources, blockers)
	for c: Vector2i in candidates:
		var d: int = field.get(c, _fallback_distance(c, opponents))
		var key := [d, candidates[c]]
		if best_key.is_empty() or _key_less(key, best_key):
			best_key = key
			best_cell = c
	return best_cell


static func _opponents(state: CombatState, unit: Unit) -> Array[Unit]:
	var other_team := Unit.Team.ENEMY if unit.team == Unit.Team.PLAYER else Unit.Team.PLAYER
	return state.living_units(other_team)


static func _opponents_in_range(from: Vector2i, attack_range: int, opponents: Array[Unit]) -> Array[Unit]:
	var result: Array[Unit] = []
	for o in opponents:
		if BattleGrid.distance(from, o.cell) <= attack_range:
			result.append(o)
	return result


## 按字典序比较两个整数元组。
static func _key_less(a: Array, b: Array) -> bool:
	for i in mini(a.size(), b.size()):
		if a[i] != b[i]:
			return a[i] < b[i]
	return a.size() < b.size()


## 血量最少的目标；同血量取列表中靠前的。
static func _weakest(targets: Array[Unit]) -> Unit:
	var best: Unit = null
	for t in targets:
		if best == null or t.hp < best.hp:
			best = t
	return best


## 寻路不可达时（例如被队友堵死）退回曼哈顿距离，并加大权重以优先可达路线。
static func _fallback_distance(c: Vector2i, opponents: Array[Unit]) -> int:
	var nearest := 1 << 20
	for o in opponents:
		nearest = mini(nearest, BattleGrid.distance(c, o.cell))
	return 1000 + nearest
