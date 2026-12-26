extends RefCounted
## 物件和说明卡分别复用，换物件、换位置时不反复重建控件或材质。
const Item := preload("res://src/view/common/item_view.gd")
const Detail := preload("res://src/view/common/item_card.gd")
const Cut := preload("res://src/view/common/cut_theme.gd")

var items: Array[Item] = []
var cards: Array[Detail] = []
var item_index: int
var card_index: int
var enabled: bool = true
var margin: Vector2
var host: Control
var inspected: Detail
var slot: int = -1

func setup(parent: Control) -> void:
	host = parent

func begin(origin: Vector2, large: bool, motion: int) -> void:
	margin = origin
	item_index = 0
	card_index = 0
	Cut.text_scale = 1.25 if large else 1.0
	Cut.motion = motion

func available() -> bool:
	return enabled

func finish() -> void:
	for i: int in range(item_index,items.size()):
		items[i].hide()
	for i: int in range(card_index,cards.size()):
		cards[i].hide()
	if inspected != null and not inspected.visible:
		close_slot()

func read_slot(direction: int) -> bool:
	if card_index < 1 or not cards[card_index-1].visible:
		return false
	var next: Detail = cards[card_index-1]
	if inspected != next:
		close_slot()
		inspected = next
	slot = posmod(slot+direction+1,6)-1
	inspected.inspect_slot(slot)
	return true

func close_slot() -> void:
	if inspected != null:
		inspected.inspect_slot(-1)
	inspected = null
	slot = -1

func place(data: Dictionary, r: Rect2, detail: bool, layer: int, mode: String = "shelf") -> Control:
	if not enabled:
		return null
	var figure: Control
	if detail:
		if card_index == cards.size():
			var note := Detail.new()
			host.add_child(note)
			note.gui_input.connect(_card_input.bind(note))
			cards.append(note)
		var card: Detail = cards[card_index]
		card_index += 1
		if card.card != data:
			if inspected == card:
				close_slot()
			card.setup(data)
		figure = card
	else:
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
		figure = item
	figure.z_index = layer*4 + (2 if detail else 1)
	figure.position = margin+r.position
	figure.size = r.size
	figure.modulate = Color.WHITE
	figure.pivot_offset = Vector2.ZERO
	figure.rotation = 0
	figure.show()
	return figure

func reading(pos: Vector2) -> bool:
	for card: Detail in cards:
		if card.visible and card.z_index >= 10 and card.get_rect().grow(2).has_point(pos+margin):
			return true
	return false

func _card_input(event: InputEvent, card: Detail) -> void:
	if not event is InputEventMouseButton:
		return
	if event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		card.accept_event()
		host.call("back")
	elif card.z_index >= 10 and host.get("pressed").is_empty():
		card.accept_event()
