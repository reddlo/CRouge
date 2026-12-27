extends Control
## 外壳自己的一问一答：一句话，两个按钮，按钮上写清后果。盖在所有画面上面，不靠界面线的页面。
## 也带一条「提示」：存盘失败这类话放在这里，任何画面上都看得见（战斗、战后页没有 show_error）。

signal chosen(index: int)

const Cut := preload("res://src/view/common/cut_theme.gd")

var _box: PanelContainer
var _text: Label
var _row: HBoxContainer
var _toast: Label
var _toast_left: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_box = PanelContainer.new()
	_box.set_anchors_and_offsets_preset(PRESET_CENTER)
	_box.custom_minimum_size = Vector2(1000, 0)
	_box.position = Vector2(-500, -160)
	var style := StyleBoxFlat.new()
	style.bg_color = Cut.PAPER
	style.border_color = Cut.INK
	style.set_border_width_all(6)
	style.set_content_margin_all(36)
	_box.add_theme_stylebox_override("panel", style)
	add_child(_box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 30)
	_box.add_child(col)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 34)
	_text.add_theme_color_override("font_color", Cut.INK)
	col.add_child(_text)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 24)
	col.add_child(_row)
	_box.hide()
	_toast = Label.new()
	_toast.add_theme_font_size_override("font_size", 28)
	_toast.add_theme_color_override("font_color", Cut.PAPER)
	_toast.add_theme_color_override("font_outline_color", Cut.INK)
	_toast.add_theme_constant_override("outline_size", 10)
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	_toast.offset_top = 90
	_toast.offset_left = 200
	_toast.offset_right = -200
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_toast)
	_toast.hide()


func is_open() -> bool:
	return _box.visible


## 问一句。按钮从左到右编号 0、1……；选了发 chosen(编号)。
func ask(text: String, buttons: Array) -> void:
	print("SHELL_ASK " + text)
	_text.text = text
	for b: Node in _row.get_children():
		b.queue_free()
	for i: int in buttons.size():
		var b := Button.new()
		b.text = str(buttons[i])
		b.add_theme_font_size_override("font_size", 30)
		b.custom_minimum_size = Vector2(0, 84)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.pressed.connect(_pick.bind(i))
		_row.add_child(b)
	mouse_filter = MOUSE_FILTER_STOP
	_box.show()
	move_to_front()


func _pick(i: int) -> void:
	_box.hide()
	mouse_filter = MOUSE_FILTER_IGNORE
	chosen.emit(i)


## 一条提示，停几秒自己没掉。
func say(text: String, seconds: float = 4.0) -> void:
	print("SHELL_SAY " + text)   # 日志里留一行：长跑验收查坏档时「给了一句人话」
	_toast.text = text
	_toast.show()
	_toast_left = seconds
	move_to_front()
	set_process(true)


func _process(delta: float) -> void:
	_toast_left -= delta
	if _toast_left <= 0.0:
		_toast.hide()
		set_process(false)
