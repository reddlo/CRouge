extends Control
## 最简单的占位面板：某种画面还没人做时顶上。列出画面数据的要点，每个能做的动作一个按钮，
## 让整局能串下去。和正式界面一样只发 acted(action)。

signal acted(action: Dictionary)

const Cut := preload("res://src/view/common/cut_theme.gd")

var view: Dictionary = {}
var _box: VBoxContainer
var _label: Label
var _buttons: HFlowContainer
var _msg: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Cut.PAPER
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	_box = VBoxContainer.new()
	_box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_box.offset_left = 60
	_box.offset_top = 40
	_box.offset_right = -60
	_box.offset_bottom = -40
	add_child(_box)
	_label = _make_label(28)
	_label.size_flags_vertical = SIZE_EXPAND_FILL
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_buttons = HFlowContainer.new()
	_box.add_child(_buttons)
	_msg = _make_label(26)


func show_view(data: Dictionary) -> void:
	view = data
	if not is_node_ready():
		await ready
	var body: Dictionary = data.get("body", {})
	_label.text = "[%s] (This screen isn't ready. Here is a simple one.)\n%s" % [data.get("phase", "?"), _summary(body)]
	_msg.text = ""
	for b: Node in _buttons.get_children():
		b.queue_free()
	for a: Dictionary in actions(data):
		var btn := Button.new()
		btn.text = str(a.get("label", ""))
		btn.add_theme_font_size_override("font_size", 30)
		btn.pressed.connect(acted.emit.bind(a.action))
		_buttons.add_child(btn)


func show_error(why: String) -> void:
	_msg.text = why


## 能点的按钮：选项一个个列出来，其余能做的动作各一个。
static func actions(data: Dictionary) -> Array:
	var body: Dictionary = data.get("body", {})
	var out: Array = []
	var can: Array = data.get("can", [])
	for key: String in ["options", "choices", "goods"]:
		var list: Variant = body.get(key, [])
		if not list is Array:
			continue
		for i: int in (list as Array).size():
			var o: Variant = list[i]
			var name := str(o.get("name", o.get("text", o.get("card", {}).get("name", i)))) if o is Dictionary else str(o)
			var verb: String = {"options": "go" if data.get("phase") == "map" else "pick", "choices": "choose", "goods": "buy"}[key]
			if verb == "pick" and data.get("phase") == "handle":
				verb = "choose"
			if can.has(verb) or can.is_empty():
				out.append({"label": "%d. %s" % [i + 1, name], "action": {"do": verb, "i": i, "handle": o.get("id", "") if o is Dictionary else ""}})
	for verb: String in ["fight", "next", "leave", "reroll"]:
		if can.has(verb):
			out.append({"label": {"fight": "Fight", "next": "Next", "leave": "Leave", "reroll": "Reroll"}[verb], "action": {"do": verb}})
	return out


func _summary(body: Dictionary) -> String:
	var lines: Array[String] = []
	for k: String in body:
		var v: Variant = body[k]
		var text := str(v) if not (v is Array or v is Dictionary) else JSON.stringify(v)
		lines.append("%s: %s" % [k, text.left(160)])
	return "\n".join(lines.slice(0, 14))


func _make_label(px: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", Cut.INK)
	_box.add_child(l)
	return l
