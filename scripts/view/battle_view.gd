extends Node2D
## 战斗画面：只负责绘制与输入，把玩家操作转成 CombatState 的方法调用。
## 规则全部在 scripts/combat/ 里，这里不做任何规则判断以外的决定。

const Config := preload("res://scripts/combat/combat_config.gd")
const Unit := preload("res://scripts/combat/unit.gd")
const CombatState := preload("res://scripts/combat/combat_state.gd")
const CombatAI := preload("res://scripts/combat/combat_ai.gd")
const BattleFactory := preload("res://scripts/combat/battle_factory.gd")
const BattleHud := preload("res://scripts/view/battle_hud.gd")

const CELL_SIZE := 56
const BOARD_ORIGIN := Vector2(24, 72)
## AI 每个回合之间的停顿（秒），方便看清发生了什么。
const AI_STEP_DELAY := 0.45

const COLOR_FLOOR := Color(0.18, 0.19, 0.22)
const COLOR_FLOOR_ALT := Color(0.21, 0.22, 0.25)
const COLOR_GRID_LINE := Color(0.32, 0.33, 0.38)
const COLOR_OBSTACLE := Color(0.42, 0.36, 0.30)
const COLOR_REACHABLE := Color(0.25, 0.55, 0.95, 0.35)
const COLOR_HOVER := Color(1, 1, 1, 0.12)
const COLOR_TARGET := Color(1.0, 0.3, 0.25)
const COLOR_CURRENT := Color(1.0, 0.85, 0.2)
const COLOR_LEADER := Color(0.30, 0.75, 0.95)
const COLOR_COMPANION := Color(0.30, 0.80, 0.50)
const COLOR_ENEMY := Color(0.85, 0.32, 0.30)
const COLOR_HP_BACK := Color(0.1, 0.1, 0.1)
const COLOR_HP := Color(0.35, 0.9, 0.4)

var state: CombatState
var _hud: BattleHud
var _hover_cell := Vector2i(-1, -1)
## 每次重开都会递增，用来丢弃上一局遗留的 AI 计时器回调。
var _generation := 0
var _ai_pending := false


func _ready() -> void:
	_hud = BattleHud.new()
	add_child(_hud)
	_hud.end_turn_pressed.connect(_on_end_turn)
	_hud.toggle_mode_pressed.connect(_on_toggle_mode)
	_hud.restart_pressed.connect(_on_restart)
	_start_battle(Config.DEFAULT_CONTROL_MODE)


func _start_battle(mode: Config.ControlMode) -> void:
	_generation += 1
	_ai_pending = false
	state = BattleFactory.create_default_battle(mode)
	state.changed.connect(_on_state_changed)
	_on_state_changed()


# ---------------------------------------------------------------- 输入

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var cell := _cell_at(event.position)
		if cell != _hover_cell:
			_hover_cell = cell
			_hud.show_hover(state.unit_at(cell))
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_on_cell_clicked(_cell_at(event.position))
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE, KEY_ENTER:
				_on_end_turn()
			KEY_TAB:
				_on_toggle_mode()
			KEY_R:
				_on_restart()
			_:
				return
		get_viewport().set_input_as_handled()


func _on_cell_clicked(cell: Vector2i) -> void:
	if not _is_player_turn():
		return
	var target := state.unit_at(cell)
	if target != null and state.can_attack(target):
		state.attack(target)
	elif state.can_move_to(cell):
		state.move_to(cell)
	else:
		return
	if state.is_turn_exhausted():
		state.end_turn()


func _on_end_turn() -> void:
	if _is_player_turn():
		state.end_turn()


func _on_toggle_mode() -> void:
	var next := Config.ControlMode.LEADER_ONLY \
		if state.control_mode == Config.ControlMode.FULL_PARTY \
		else Config.ControlMode.FULL_PARTY
	state.set_control_mode(next)


func _on_restart() -> void:
	_start_battle(state.control_mode)


func _is_player_turn() -> bool:
	var unit := state.current_unit()
	return unit != null and not state.is_ai_controlled(unit)


# ---------------------------------------------------------------- AI 驱动

func _on_state_changed() -> void:
	_hud.refresh(state)
	_hud.show_hover(state.unit_at(_hover_cell))
	queue_redraw()
	_schedule_ai()


func _schedule_ai() -> void:
	if _ai_pending or state.is_over():
		return
	var unit := state.current_unit()
	if unit == null or not state.is_ai_controlled(unit):
		return
	_ai_pending = true
	get_tree().create_timer(AI_STEP_DELAY).timeout.connect(_run_ai.bind(_generation))


func _run_ai(generation: int) -> void:
	if generation != _generation:
		return
	var unit := state.current_unit()
	# 等待期间玩家可能切换了控制模式，执行前再确认一次。
	# 执行期间保持 _ai_pending，避免回合中途的 changed 信号重复排队。
	if unit != null and state.is_ai_controlled(unit):
		CombatAI.take_turn(state)
	_ai_pending = false
	_schedule_ai()


# ---------------------------------------------------------------- 绘制

func _cell_at(screen_pos: Vector2) -> Vector2i:
	var local := screen_pos - BOARD_ORIGIN
	return Vector2i(floori(local.x / CELL_SIZE), floori(local.y / CELL_SIZE))


func _cell_rect(cell: Vector2i) -> Rect2:
	return Rect2(BOARD_ORIGIN + Vector2(cell) * CELL_SIZE, Vector2(CELL_SIZE, CELL_SIZE))


func _draw() -> void:
	if state == null:
		return
	_draw_board()
	_draw_highlights()
	for u in state.units:
		if u.is_alive:
			_draw_unit(u)


func _draw_board() -> void:
	for y in state.grid.height:
		for x in state.grid.width:
			var cell := Vector2i(x, y)
			var rect := _cell_rect(cell)
			var color := COLOR_FLOOR if (x + y) % 2 == 0 else COLOR_FLOOR_ALT
			if state.grid.is_blocked(cell):
				color = COLOR_OBSTACLE
			draw_rect(rect, color)
			draw_rect(rect, COLOR_GRID_LINE, false, 1.0)


func _draw_highlights() -> void:
	if _is_player_turn():
		for cell: Vector2i in state.reachable_cells():
			draw_rect(_cell_rect(cell).grow(-2), COLOR_REACHABLE)
		for t in state.attackable_targets():
			draw_rect(_cell_rect(t.cell).grow(-1), COLOR_TARGET, false, 3.0)
	if state.grid.in_bounds(_hover_cell):
		draw_rect(_cell_rect(_hover_cell), COLOR_HOVER)
	var current := state.current_unit()
	if current != null:
		draw_rect(_cell_rect(current.cell).grow(-1), COLOR_CURRENT, false, 3.0)


func _draw_unit(u: Unit) -> void:
	var rect := _cell_rect(u.cell).grow(-8)
	var color := COLOR_ENEMY
	if u.team == Unit.Team.PLAYER:
		# 主控（主角或接任者）用主角色，方便看出接任者是谁。
		color = COLOR_LEADER if u == state.commander else COLOR_COMPANION
	draw_rect(rect, color)
	var font := ThemeDB.fallback_font
	var glyph := u.display_name.substr(0, 1)
	var font_size := 20
	var text_size := font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var baseline := rect.get_center() + Vector2(-text_size.x / 2, font.get_ascent(font_size) / 2 - 2)
	draw_string(font, baseline, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.BLACK)
	# 血条
	var bar := Rect2(rect.position.x, rect.end.y + 2, rect.size.x, 4)
	draw_rect(bar, COLOR_HP_BACK)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * u.hp / float(u.max_hp), bar.size.y)), COLOR_HP)
