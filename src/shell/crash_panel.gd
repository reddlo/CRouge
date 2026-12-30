extends Control
## 出错时盖在最上面的一层：一句人话、日志在哪、回标题。不吓人，不贴堆栈。

signal to_title
signal dismissed

const Cut := preload("res://src/view/common/cut_theme.gd")

var _text: Label
var _path: String = ""


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(Cut.INK, 0.72)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(dim)
	var box := VBoxContainer.new()
	box.set_anchors_preset(PRESET_CENTER)
	box.custom_minimum_size = Vector2(1100, 0)
	box.position = Vector2(-550, -200)
	box.add_theme_constant_override("separation", 28)
	add_child(box)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 34)
	_text.add_theme_color_override("font_color", Cut.PAPER)
	box.add_child(_text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	_button(row, "Title screen", func() -> void: to_title.emit())
	_button(row, "Close and keep playing", func() -> void: dismissed.emit())
	_button(row, "Open log folder", func() -> void: OS.shell_open(_path.get_base_dir()))
	hide()


func open(log_path: String, saved: bool) -> void:
	_path = log_path
	var where := "Error log saved to:\n%s" % log_path if log_path != "" else "Couldn't save the error log. The user folder may be read-only."
	_text.text = "Something went wrong and your last action didn't finish. %s\n%s" % [
		"Your progress before that is saved." if saved else "", where]
	show()
	move_to_front()


func _button(row: HBoxContainer, label: String, f: Callable) -> void:
	var b := Button.new()
	b.text = label
	b.add_theme_font_size_override("font_size", 30)
	b.pressed.connect(f)
	row.add_child(b)
