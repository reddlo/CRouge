extends Control
## 「篝火约定」原型的画面层：只读 GameFlow.screen()，把按钮点击转成 GameFlow.choose(i)。
## 规则与流程都在 scripts/pact/，这里不做任何判定。整局只用鼠标。

const GameFlow := preload("res://scripts/pact/game_flow.gd")
const BattleCanvas := preload("res://scripts/pact_view/battle_canvas.gd")

const FONT_NAMES := ["Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Noto Sans CJK SC", "PingFang SC", "Source Han Sans SC"]
const SPEAKER_COLORS := {
	"vani": "#e0a070", "monk": "#e8e2b8", "xiaoke": "#9fd88f", "hero": "#8fb4ff",
}

var flow
var font: SystemFont

var _title: Label
var _main: VBoxContainer
var _scroll: ScrollContainer
var _text_box: VBoxContainer
var _options: VBoxContainer
var _status: RichTextLabel
var _log: RichTextLabel
var _canvas
var _battle_bar: HBoxContainer
var _speed_buttons := {}
var _pause_button: Button


func _ready() -> void:
	font = SystemFont.new()
	font.font_names = PackedStringArray(FONT_NAMES)
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 18
	theme = th
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_layout()
	flow = GameFlow.new_game(0)
	_render()


func _build_layout() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.07, 0.09)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := HBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 16
	root.offset_top = 12
	root.offset_right = -16
	root.offset_bottom = -12
	root.add_theme_constant_override("separation", 16)
	add_child(root)

	_main = VBoxContainer.new()
	_main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_main.size_flags_stretch_ratio = 2.6
	_main.add_theme_constant_override("separation", 10)
	root.add_child(_main)

	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 24)
	_title.add_theme_color_override("font_color", Color(1, 0.85, 0.5))
	_main.add_child(_title)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_main.add_child(_scroll)
	_text_box = VBoxContainer.new()
	_text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text_box.add_theme_constant_override("separation", 8)
	_scroll.add_child(_text_box)

	_canvas = BattleCanvas.new()
	_canvas.custom_minimum_size = Vector2(860, 470)
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.visible = false
	_canvas.finished.connect(_on_battle_finished)
	_canvas.logged.connect(_on_logged)
	_main.add_child(_canvas)

	_battle_bar = HBoxContainer.new()
	_battle_bar.visible = false
	_pause_button = _make_button("暂停", _on_pause)
	_pause_button.name = "Pause"
	_battle_bar.add_child(_pause_button)
	for s in [1.0, 2.0, 4.0]:
		var b := _make_button("%d 倍速" % int(s), func(): _set_speed(s))
		b.name = "Speed%d" % int(s)
		_speed_buttons[s] = b
		_battle_bar.add_child(b)
	_main.add_child(_battle_bar)

	_options = VBoxContainer.new()
	_options.add_theme_constant_override("separation", 6)
	_main.add_child(_options)

	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 8)
	root.add_child(side)
	var st_title := Label.new()
	st_title.text = "队伍（公开信息）"
	st_title.add_theme_color_override("font_color", Color(0.7, 0.7, 0.75))
	side.add_child(st_title)
	_status = RichTextLabel.new()
	_status.bbcode_enabled = true
	_status.fit_content = false
	_status.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_status.add_theme_font_size_override("normal_font_size", 15)
	side.add_child(_status)
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.add_theme_font_size_override("normal_font_size", 14)
	_log.visible = false
	side.add_child(_log)


func _make_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(cb)
	return b


# ---------------------------------------------------------------- 渲染

func _render() -> void:
	var s: Dictionary = flow.screen()
	_title.text = s["title"]
	_clear(_text_box)
	_clear(_options)
	_canvas.visible = false
	_battle_bar.visible = false
	_scroll.visible = true
	for l in s["lines"]:
		_add_line(l)
	if s.get("refusal") != null:
		_add_panel("拒绝", s["refusal"]["text"], Color(0.45, 0.12, 0.12), Color(1, 0.6, 0.55))
	if s.get("card") != null:
		_add_panel("约定卡（未定）", s["card"]["text"], Color(0.3, 0.24, 0.08), Color(1, 0.85, 0.4))
	if s.get("report") != null:
		for r in s["report"]:
			_add_plain("· " + r, Color(0.85, 0.88, 0.95))
	for i in s["options"].size():
		var idx: int = i
		var ob := _make_button("%d. %s" % [i + 1, s["options"][i]], func(): _choose(idx))
		ob.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ob.name = "Option%d" % (i + 1)
		_options.add_child(ob)
	_render_status()
	if s["kind"] == "battle":
		_log.visible = false
	_scroll.scroll_vertical = 0


func _render_status() -> void:
	_status.clear()
	for line in flow.public_status():
		_status.append_text(_escape(line) + "\n")


func _add_line(l: Dictionary) -> void:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if l["who"] == "":
		r.append_text("[color=#a8a8b0]%s[/color]" % _escape(l["text"]))
	else:
		var c: String = SPEAKER_COLORS.get(l["who"], "#ffffff")
		r.append_text("[color=%s]%s[/color]：%s" % [c, _escape(l["name"]), _escape(l["text"])])
	_text_box.add_child(r)


func _add_plain(text: String, color: Color) -> void:
	var lab := Label.new()
	lab.text = text
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lab.add_theme_color_override("font_color", color)
	_text_box.add_child(lab)


func _add_panel(head: String, text: String, bg: Color, fg: Color) -> void:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = fg
	sb.set_border_width_all(2)
	sb.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", sb)
	var lab := Label.new()
	lab.text = "【%s】%s" % [head, text]
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lab.add_theme_color_override("font_color", fg)
	panel.add_child(lab)
	_text_box.add_child(panel)


static func _escape(t: String) -> String:
	return t.replace("[", "[lb]")


func _clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


# ---------------------------------------------------------------- 输入

func _choose(i: int) -> void:
	var s: Dictionary = flow.screen()
	if s["kind"] == "battle":
		_start_battle(s["battle"])
		return
	var err: String = flow.choose(i)
	if err != "":
		push_warning(err)
	_render()


func _start_battle(bid: String) -> void:
	_scroll.visible = false
	_clear(_options)
	_canvas.visible = true
	_battle_bar.visible = true
	_log.visible = true
	_log.clear()
	_canvas.paused = false
	_pause_button.text = "暂停"
	_set_speed(1.0)
	_canvas.setup(flow.make_battle(bid), flow.data.names, font)


func _on_logged(text: String) -> void:
	var c := "#ffd75a" if text.contains("【") else "#c8c8d0"
	_log.append_text("[color=%s]%s[/color]\n" % [c, _escape(text)])


func _on_battle_finished() -> void:
	var rb := _make_button("看战后清单", func():
		flow.choose(0)
		_render())
	rb.name = "Option1"
	_options.add_child(rb)


func _on_pause() -> void:
	_canvas.paused = not _canvas.paused
	_pause_button.text = "继续" if _canvas.paused else "暂停"


func _set_speed(s: float) -> void:
	_canvas.speed = s
	for k in _speed_buttons:
		_speed_buttons[k].modulate = Color(1, 0.85, 0.4) if k == s else Color(1, 1, 1)
