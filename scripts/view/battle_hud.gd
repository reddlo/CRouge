extends CanvasLayer
## 战斗界面右侧的信息面板与按钮。只显示 CombatState 的数据，并把按钮转成信号。

signal end_turn_pressed
signal toggle_mode_pressed
signal restart_pressed

const Config := preload("res://scripts/combat/combat_config.gd")
const Unit := preload("res://scripts/combat/unit.gd")
const CombatState := preload("res://scripts/combat/combat_state.gd")

const PANEL_RECT := Rect2(720, 16, 540, 688)
const LOG_LINES := 7

var _status: Label
var _order: Label
var _hover: Label
var _log: Label
var _outcome: Label
var _end_turn_button: Button


func _init() -> void:
	var panel := PanelContainer.new()
	panel.position = PANEL_RECT.position
	panel.size = PANEL_RECT.size
	panel.clip_contents = true
	add_child(panel)
	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 12)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)

	_label(box, "CRouge 战斗原型", 22)
	_outcome = _label(box, "", 26)
	_status = _label(box, "", 16)

	var buttons := HBoxContainer.new()
	box.add_child(buttons)
	_end_turn_button = _button(buttons, "结束回合 [Space]", end_turn_pressed)
	_button(buttons, "切换控制模式 [Tab]", toggle_mode_pressed)
	_button(buttons, "重新开始 [R]", restart_pressed)

	_order = _label(box, "", 14)
	_hover = _label(box, "", 14)
	_log = _label(box, "", 14)
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_label(box, "左键：点蓝色格子移动，点红框敌人攻击。", 13).modulate = Color(1, 1, 1, 0.6)


func refresh(state: CombatState) -> void:
	var mode_text := "全队手控" if state.control_mode == Config.ControlMode.FULL_PARTY else "只控主控（其余同伴由 AI 控制）"
	var current := state.current_unit()
	var lines: Array[String] = [
		"第 %d 轮　控制模式：%s" % [state.round_number, mode_text],
		"主角阵亡规则：%s" % ("立即判负" if state.leader_death_rule == Config.LeaderDeathRule.END_RUN else "同伴接着打，全队阵亡才判负"),
	]
	if state.is_commander_successor():
		lines.append("主角已阵亡，由 %s 接任主控" % state.commander.display_name)
	if current != null:
		var who := "AI 行动中…" if state.is_ai_controlled(current) else "轮到你操作"
		lines.append("当前：%s（%s）　已移动：%s　已攻击：%s" % [
			current.display_name, who, _yes_no(state.has_moved), _yes_no(state.has_attacked)])
	_status.text = "\n".join(lines)
	_end_turn_button.disabled = current == null or state.is_ai_controlled(current)

	match state.outcome:
		CombatState.Outcome.VICTORY:
			_outcome.text = "胜利！按 R 重新开始"
			_outcome.modulate = Color(0.5, 1.0, 0.5)
		CombatState.Outcome.DEFEAT:
			_outcome.text = "失败……按 R 重新开始"
			_outcome.modulate = Color(1.0, 0.5, 0.5)
		_:
			_outcome.text = ""
	_outcome.visible = not _outcome.text.is_empty()

	var order_names: Array[String] = []
	for u in state.remaining_turn_order():
		order_names.append(u.display_name)
	var roster: Array[String] = []
	for u in state.units:
		roster.append("%s %s  HP %d/%d  攻%d 移%d 射程%d 先攻%d" % [
			"★" if u.is_leader else ("·" if u.team == Unit.Team.PLAYER else "×"),
			u.display_name, u.hp, u.max_hp, u.attack, u.move_range, u.attack_range, u.initiative,
		] + ("  [阵亡]" if not u.is_alive else ("  [主控]" if u == state.commander else "")))
	_order.text = "本轮剩余顺序：%s\n\n%s" % [" → ".join(order_names), "\n".join(roster)]

	var tail := state.messages.slice(maxi(0, state.messages.size() - LOG_LINES))
	_log.text = "日志：\n" + "\n".join(tail)


func show_hover(unit: Unit) -> void:
	if unit == null:
		_hover.text = ""
	else:
		_hover.text = "鼠标所指：%s  HP %d/%d" % [unit.display_name, unit.hp, unit.max_hp]


func _label(parent: Control, text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _button(parent: Control, text: String, pressed_signal: Signal) -> Button:
	var button := Button.new()
	button.text = text
	# 不抢键盘焦点，避免空格键既触发按钮又触发快捷键。
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(pressed_signal.emit)
	parent.add_child(button)
	return button


static func _yes_no(value: bool) -> String:
	return "是" if value else "否"
