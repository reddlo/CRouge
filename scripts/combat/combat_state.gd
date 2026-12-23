extends RefCounted
## 一场战斗的完整规则状态：回合顺序、移动、攻击、死亡、胜负、控制模式。
## 不依赖任何节点或画面；画面层只读取这里的数据并调用公开方法。
## 所有行动都针对“当前行动单位”，非法操作返回 false 且不改变状态。

const Config := preload("res://scripts/combat/combat_config.gd")
const Unit := preload("res://scripts/combat/unit.gd")
const BattleGrid := preload("res://scripts/combat/battle_grid.gd")

## 任何状态变化后发出，画面层据此刷新。
signal changed
## 单位阵亡时发出。
signal unit_died(unit: Unit)

enum Outcome { ONGOING, VICTORY, DEFEAT }

const MAX_MESSAGES := 50

var grid: BattleGrid
var units: Array[Unit] = []
var round_number := 1
var outcome: Outcome = Outcome.ONGOING
var control_mode: Config.ControlMode
var leader_death_rule: Config.LeaderDeathRule
var has_moved := false
var has_attacked := false
## 战斗日志（最新在末尾）。
var messages: Array[String] = []

var _turn_order: Array[Unit] = []
var _turn_index := 0


func _init(
		p_grid: BattleGrid,
		p_units: Array[Unit],
		p_control_mode: Config.ControlMode = Config.DEFAULT_CONTROL_MODE,
		p_leader_death_rule: Config.LeaderDeathRule = Config.LEADER_DEATH_RULE) -> void:
	grid = p_grid
	units = p_units
	control_mode = p_control_mode
	leader_death_rule = p_leader_death_rule
	_validate_setup()
	_start_round()
	_check_outcome()


# ---------------------------------------------------------------- 查询

func current_unit() -> Unit:
	if is_over() or _turn_index >= _turn_order.size():
		return null
	return _turn_order[_turn_index]


func is_over() -> bool:
	return outcome != Outcome.ONGOING


func leader() -> Unit:
	for u in units:
		if u.is_leader:
			return u
	return null


func living_units(team: Unit.Team) -> Array[Unit]:
	var result: Array[Unit] = []
	for u in units:
		if u.team == team and u.is_alive:
			result.append(u)
	return result


func unit_at(c: Vector2i) -> Unit:
	for u in units:
		if u.is_alive and u.cell == c:
			return u
	return null


## 活着的单位占据的格子；except 用于排除行动单位自身。
func occupied_cells(except: Unit = null) -> Dictionary:
	var result := {}
	for u in units:
		if u.is_alive and u != except:
			result[u.cell] = true
	return result


## 本轮剩余的行动顺序（从当前单位开始，跳过已阵亡单位）。战斗结束后为空。
func remaining_turn_order() -> Array[Unit]:
	var result: Array[Unit] = []
	if is_over():
		return result
	for i in range(_turn_index, _turn_order.size()):
		if _turn_order[i].is_alive:
			result.append(_turn_order[i])
	return result


## 该单位是否由 AI 控制。敌人永远由 AI 控制；
## LEADER_ONLY 模式下同伴由 AI 控制，但若主角已阵亡（且规则允许继续），同伴交还玩家手控。
func is_ai_controlled(unit: Unit) -> bool:
	if unit.team == Unit.Team.ENEMY:
		return true
	if control_mode == Config.ControlMode.FULL_PARTY or unit.is_leader:
		return false
	var lead := leader()
	return lead != null and lead.is_alive


## 当前单位还能走到的格子 -> 步数。本回合已移动或战斗结束时为空。
func reachable_cells() -> Dictionary:
	var unit := current_unit()
	if unit == null or has_moved:
		return {}
	return grid.reachable_cells(unit.cell, unit.move_range, occupied_cells(unit))


func can_move_to(c: Vector2i) -> bool:
	return reachable_cells().has(c)


func can_attack(target: Unit) -> bool:
	var unit := current_unit()
	if unit == null or has_attacked or target == null:
		return false
	if not target.is_alive or not unit.is_enemy_of(target):
		return false
	return BattleGrid.distance(unit.cell, target.cell) <= unit.attack_range


func attackable_targets() -> Array[Unit]:
	var result: Array[Unit] = []
	for u in units:
		if can_attack(u):
			result.append(u)
	return result


## 当前单位已经无事可做（已移动且已攻击）。
func is_turn_exhausted() -> bool:
	return has_moved and has_attacked


# ---------------------------------------------------------------- 行动

func move_to(c: Vector2i) -> bool:
	if not can_move_to(c):
		return false
	var unit := current_unit()
	unit.cell = c
	has_moved = true
	_log("%s 移动到 (%d, %d)" % [unit.display_name, c.x, c.y])
	changed.emit()
	return true


func attack(target: Unit) -> bool:
	if not can_attack(target):
		return false
	var unit := current_unit()
	var dealt := target.take_damage(unit.attack)
	has_attacked = true
	_log("%s 攻击 %s，造成 %d 点伤害（剩余 %d）" % [unit.display_name, target.display_name, dealt, target.hp])
	if not target.is_alive:
		_log("%s 阵亡" % target.display_name)
		unit_died.emit(target)
	_check_outcome()
	changed.emit()
	return true


func end_turn() -> void:
	if is_over():
		return
	_turn_index += 1
	while _turn_index < _turn_order.size() and not _turn_order[_turn_index].is_alive:
		_turn_index += 1
	if _turn_index >= _turn_order.size():
		round_number += 1
		_start_round()
	has_moved = false
	has_attacked = false
	changed.emit()


func set_control_mode(mode: Config.ControlMode) -> void:
	if mode == control_mode:
		return
	control_mode = mode
	_log("控制模式切换为：%s" % ("全队手控" if mode == Config.ControlMode.FULL_PARTY else "只控主角"))
	changed.emit()


# ---------------------------------------------------------------- 内部

func _validate_setup() -> void:
	var leaders := 0
	var companions := 0
	var seen := {}
	for u in units:
		assert(grid.is_walkable(u.cell), "单位 %s 站在不可走的格子上" % u.id)
		assert(not seen.has(u.cell), "单位 %s 与其他单位重叠" % u.id)
		seen[u.cell] = true
		if u.team == Unit.Team.PLAYER:
			if u.is_leader:
				leaders += 1
			else:
				companions += 1
	assert(leaders == 1, "我方必须恰好有 1 名主角")
	assert(companions <= Config.MAX_COMPANIONS, "同伴数量超过上限 %d" % Config.MAX_COMPANIONS)


## 按先攻从高到低排序；先攻相同时按 units 中的原始顺序。
func _start_round() -> void:
	var order: Array[Unit] = []
	for u in units:
		if u.is_alive:
			order.append(u)
	var index_of := {}
	for i in units.size():
		index_of[units[i]] = i
	order.sort_custom(func(a: Unit, b: Unit) -> bool:
		if a.initiative != b.initiative:
			return a.initiative > b.initiative
		return index_of[a] < index_of[b])
	_turn_order = order
	_turn_index = 0
	_log("—— 第 %d 轮 ——" % round_number)


func _check_outcome() -> void:
	if is_over():
		return
	if living_units(Unit.Team.ENEMY).is_empty():
		outcome = Outcome.VICTORY
		_log("胜利！")
	elif living_units(Unit.Team.PLAYER).is_empty():
		outcome = Outcome.DEFEAT
		_log("全队阵亡，失败。")
	elif leader_death_rule == Config.LeaderDeathRule.END_RUN and not leader().is_alive:
		outcome = Outcome.DEFEAT
		_log("主角阵亡，本局结束。")


func _log(text: String) -> void:
	messages.append(text)
	if messages.size() > MAX_MESSAGES:
		messages.pop_front()
