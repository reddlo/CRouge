extends RefCounted
## 物件控件只画图。热区统一交给所属画面，拖放时绝不截获按下或松开。
const Item := preload("res://src/view/common/item_view.gd")
const Cut := preload("res://src/view/common/cut_theme.gd")

var items: Array[Item] = []
var item_index: int
var enabled: bool = true
var margin: Vector2
var host: Control

func setup(parent: Control) -> void:
	host = parent

func begin(origin: Vector2, large: bool, motion: int) -> void:
	margin = origin
	item_index = 0
	Cut.text_scale = 1.25 if large else 1.0
	Cut.motion = motion

func available() -> bool:
	return enabled

func finish() -> void:
	for i: int in range(item_index,items.size()):
		items[i].hide()

func place(data: Dictionary, r: Rect2, layer: int, mode: String = "shelf") -> Control:
	if not enabled:
		return null
	if item_index == items.size():
		var piece := Item.new()
		host.add_child(piece)
		piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
		items.append(piece)
	var item: Item = items[item_index]
	item_index += 1
	if item.card != data or item.mode != mode:
		item.setup(data,mode)
		if data.has("mouth_state"):
			item.set_mouth(str(data.mouth_state).left(1))
	item.z_index = layer*4+1
	item.position = margin+r.position
	item.size = r.size
	item.modulate = Color.WHITE
	item.pivot_offset = Vector2.ZERO
	item.rotation = 0
	item.show()
	return item
