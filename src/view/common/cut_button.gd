class_name CutButton
extends Button
## text、disabled、pressed 沿用原生 Button。主操作设 primary，锁住用 lock(reason)。

const Cut := preload("res://src/view/common/cut_theme.gd")
@export var primary: bool = false:
	set(value):
		primary = value
		queue_redraw()
@export var point: int = 32
var reason: String = ""

func _init(label: String = "", main: bool = false) -> void:
	text = label
	primary = main
	flat = true
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(92, 54)
	for k: String in ["normal", "pressed", "hover", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(k, StyleBoxEmpty.new())
		add_theme_color_override(k + "_color", Color.TRANSPARENT)
	for k: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_hover_pressed_color", "font_disabled_color", "font_outline_color"]:
		add_theme_color_override(k, Color.TRANSPARENT)
	add_theme_font_size_override("font_size", 1)

func lock(why: String = "") -> void:
	reason = why
	disabled = not reason.is_empty()
	tooltip_text = why
	mouse_default_cursor_shape = CURSOR_ARROW if disabled else CURSOR_POINTING_HAND
	queue_redraw()

func _draw() -> void:
	var area := Rect2(Vector2.ZERO, size)
	var active := is_hovered() and not disabled
	var fill := Cut.ORANGE if primary else Cut.INK
	var ink := Cut.INK if primary else Cut.PAPER
	if disabled:
		fill = Cut.INK.lerp(Cut.PAPER, 0.36)
		ink = Cut.PAPER
	if button_pressed or get_draw_mode() == BaseButton.DRAW_PRESSED:
		area = area.grow(-3.0)
	Cut.slab(self, area, fill, 1 if primary else 0)
	if active:
		Cut.cut(self, area.position + Vector2(11, size.y - 9), area.end - Vector2(11, 10), 5, ink)
	Cut.text(self, reason if disabled and reason else text, area.grow(-7), Cut.px(point), ink, true)
