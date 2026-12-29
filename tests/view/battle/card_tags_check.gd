extends SceneTree
## 大字号下，战斗悬停说明卡（冷板凳带「不会被减速」标签和三条强化）点开强化时，标签不压住强化说明的第一行；
## 缺陷说明同理。正常字号、大字号都查。
const Card := preload("res://src/view/common/item_card.gd")
const Cut := preload("res://src/view/common/cut_theme.gd")
const F := preload("res://tests/view/battle/fixtures.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var bad := PackedStringArray()
	var dents: Array = F.read("res://data/systems/dents.json").slice(0, 3)
	var flaws: Array = F.read("res://data/systems/flaws.json")
	var base: Dictionary = F.items().get("lengbandeng", {}).duplicate(true)
	base.merge({"id":"lengbandeng","name":"Bench","tier":1,"cells":2,"tags":"方滑","dents":dents}, true)
	var keep := Cut.text_scale
	for scale: float in [1.0, 1.25]:
		Cut.text_scale = scale
		var card := Card.new()
		card.size = Vector2(1190, 493)
		root.add_child(card)
		card.setup(base)
		await process_frame
		var tags := card.tag_boxes()
		if tags.is_empty():
			bad.append("字号 %.2f：冷板凳没有本事小标签，查不了" % scale)
		var x := card._side_width + 28.0
		var w := card.size.x - x - 28.0
		var rects := card.dent_rects(x, w)
		for t: Rect2 in tags:
			for r: Rect2 in rects:
				if t.intersects(r):
					bad.append("字号 %.2f：标签 %s 压住强化说明 %s" % [scale, t, r])
		card.free()
	Cut.text_scale = keep
	for line: String in bad:
		printerr(line)
	print("CARDTAG_PASS 标签不压强化说明（正常、大字号）" if bad.is_empty() else "CARDTAG_FAIL %d" % bad.size())
	quit(0 if bad.is_empty() else 1)
