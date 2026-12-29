extends "res://src/view/screens/press.gd"
## 即时提示、手里拆下的零件和掀板都在物品与说明卡之上。静止时不处理帧。
var turn: float
var motion: int
var message: String
var label: String
var cursor: Vector2
var bounds: Vector2
var notice_area: Rect2

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 30
	hide()

func refresh(origin: Vector2, extent: Vector2, big: bool, intensity: int, t: float, note: String) -> void:
	margin = origin
	bounds = extent
	large = big
	motion = intensity
	turn = t
	message = note
	position = margin
	visible = turn > 0 or message != "" or label != ""
	if visible:
		queue_redraw()

func _draw() -> void:
	audit.clear()
	layer = 5
	if label != "":
		var span: float = 142 if width(_cut,label,46) <= 130 else 291
		var rect := Rect2(cursor-Vector2(span/2,52),Vector2(span,96))
		slab(rect,INK)
		words(rect,label,46,PAPER,true,1)
	if message != "":
		var r := Rect2(250,634,1420,133)
		if notice_area.has_area():
			r.size = notice_area.size.min(Vector2(1420,178))
			r.position = notice_area.get_center()-r.size*0.5
		slab(r,INK,-4)
		words(r.grow(-9),message,32,PAPER,false,1,4)
	if turn > 0:
		flip()

func flip() -> void:
	# 板的里端先抬，露出一小段厚度，直到外端也翻出画面。
	var progress: float = 1.0-turn
	var lift: float = 1.0-progress*progress
	var tilt: float = 0.185*sin(progress*PI) if motion == 2 else 0.0
	var lip: float = (bounds.y+220)*lift-130
	var over: float = bounds.y*0.3
	draw_set_transform(Vector2(-margin.x,-margin.y+lip),-tilt)
	draw_rect(Rect2(-over,-bounds.y*2,bounds.x+over*2,bounds.y*2),INK)
	beam(Rect2(-over,-24,bounds.x+over*2,78+30*sin(progress*PI)),-18,PLUM)
	draw_set_transform(Vector2.ZERO)
