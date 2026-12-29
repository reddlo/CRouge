extends SceneTree

const Cut := preload("res://src/view/common/cut_theme.gd")
const Item := preload("res://src/view/common/item_view.gd")
const Card := preload("res://src/view/common/item_card.gd")
const PanelInk := preload("res://src/view/common/cut_panel.gd")
const ButtonInk := preload("res://src/view/common/cut_button.gd")
const Tag := preload("res://src/view/common/price_tag.gd")
const Art := preload("res://src/view/common/item_art.gd")
const Fixtures := preload("res://tests/view/battle/fixtures.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	Cut.record_text = true
	var pane := PanelInk.new()
	pane.size = Vector2(1920,1080)
	root.add_child(pane)
	pane.theme = Cut.make()
	assert(Cut.title().fallbacks.is_empty())
	for ch: String in "Iil 0123456789 +40 weight · Outer ×3 at 7 slots":
		assert(Cut.body().has_char(ch.unicode_at(0)),ch)
	for label: String in ["Title","Pause","Continue","Shelf","123","Fight","Plank","Won","Hold"]:
		for i: int in label.length():
			assert(Cut.title().has_char(label.unicode_at(i)),label)
	var catalog := Fixtures.items()
	for entry: Dictionary in catalog.values():
		var text := str(entry.name)
		for i: int in text.length():
			assert(Cut.title().has_char(text.unicode_at(i)),text)
	var item := Item.new()
	pane.add_child(item)
	for key: String in ["gundan","lengbandeng","menhu","chengtuo"]:
		var card := {"id":key, "name":key, "tier":2}
		item.setup(card, "battle")
		assert(Art.get_art(card).has("mask"), key)
		for state: String in ["糊", "盖", "敞", ""]:
			item.set_mouth(state)
			item.set_water(1.5)
			assert(item.water == 1.0 and item.mouth == state)
	item.setup({"id":"no_such_item", "name":"Iron Weight"}, "shelf")
	item.flash()
	var tip := Card.new()
	pane.add_child(tip)
	tip.setup({"id":"gundan", "name":"Wooden Egg", "tags":["圆"], "secs":3, "tier":1,
		"lines":[{"on":"Every 3s:","do":"drop a 16 ball.","to":"","old":13}],
		"star":{"tier":2,"on":false,"text":"When lower, drop it one zone farther out."}})
	var button := ButtonInk.new("Buy", true)
	pane.add_child(button)
	button.lock("Not enough coins.")
	assert(button.disabled)
	pane.add_child(Tag.new())
	await process_frame
	await process_frame
	var bad := Cut.check_english("common")
	if not bad:
		print("COMMON_PASS ",4," names=",catalog.size())
	quit(1 if bad else 0)
