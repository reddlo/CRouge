extends Control
## 胜负页对手那句的看图用页面（统筹 12-27 写作线第 2 条）：tools/capture 的计划里 call show_say 再 shot。
const HUD := preload("res://src/view/battle/battle_hud.gd")
const Cut := preload("res://src/view/common/cut_theme.gd")
const Frame := preload("res://src/view/battle/battle_frame.gd")

var body: Dictionary = {}

func _ready() -> void:
	size = Vector2(1920,1080)
	get_window().content_scale_size = Vector2i(1920,1080)
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS

func show_say(winner: int, who: String, show: String, text: String, kind: String = "night", large: bool = false) -> void:
	Cut.text_scale = 1.25 if large else 1.0
	body = {"winner":winner,"kind":kind,"gain":{"money":3 if winner == 0 else 0},"lives":2,
		"foe_say":{"who":who,"show":show,"text":text} if text != "" else {}}
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#c9c2b0"))
	if not body.is_empty():
		Cut.track(self)
		HUD.draw_outcome(self,Frame.new(),body)
