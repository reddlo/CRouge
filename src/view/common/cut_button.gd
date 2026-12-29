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
	# 锁住后整句替代按钮标题。最窄时也要装得下最长的词和所有行。
	var minimum := Vector2(92,54)
	if disabled:
		for word: String in Cut.wrap(Cut.title(),reason,24,0):
			minimum.x = maxf(minimum.x,Cut.title().get_string_size(word,0,-1,24).x+14)
		var rows := Cut.wrap(Cut.title(),reason,24,maxf(size.x,minimum.x)-14)
		minimum.y = maxf(minimum.y,rows.size()*27+14)
	custom_minimum_size = minimum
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
	var box := area.grow(-7)
	var label := reason if disabled and reason else text
	var px := Cut.px(point)
	var rows := Cut.wrap(Cut.title(),label,px,box.size.x)
	while px > 24 and rows.size()*px*1.125 > box.size.y:
		px -= 1
		rows = Cut.wrap(Cut.title(),label,px,box.size.x)
	var step := px*1.125
	box.position.y = box.get_center().y-rows.size()*step*0.5
	box.size.y = step
	for row: String in rows:
		Cut.text(self,row,box,px,ink,true)
		box.position.y += step
