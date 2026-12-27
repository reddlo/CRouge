extends SceneTree
## 手写的压力样例（-long、-full、-three、shop-dao、rack-past、result-*、night-*）里的卡片按现在的引擎重算：
## 名字、说法（says、lines、terms）、★句都照 RunCards；格号、uid、肚里、配件、强化、毛病这些手写的东西不动。
## 用法：godot --headless --path . -s tests/run/refresh_hand_fixtures.gd
const HAND := ["event-long","night-first","night-long","rack-past","result-rain","result-win","shop-dao","shop-long","wild-full","wild-three"]
const KEEP := ["uid","cell","belly","patched","dents","flaw","price","sell","sell_note","partners","quest","lock","tonight_only","seen","twin"]

func _init() -> void:
	for name: String in HAND:
		var path: String = "res://tests/fixtures/views/%s.json" % name
		var view: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		var cards: Dictionary = {}
		walk(view,cards)
		fix_live(view,cards)
		var f := FileAccess.open(ProjectSettings.globalize_path(path),FileAccess.WRITE)
		f.store_string(JSON.stringify(view," ",false)+"\n")
		f.close()
	print("重算 %d 份" % HAND.size())
	quit(0)

func walk(node: Variant, cards: Dictionary) -> void:
	if node is Array:
		for v: Variant in node:
			walk(v,cards)
	elif node is Dictionary:
		if node.has("id") and node.has("tier") and node.has("lines") and not RunData.item(str(node.id)).is_empty():
			refresh(node)
			cards["%s@%d" % [node.id,int(node.get("cell",0))]] = node
		for v: Variant in node.values():
			walk(v,cards)

func refresh(c: Dictionary) -> void:
	var h := {"uid":0,"id":str(c.id),"tier":int(c.tier),"cell":int(c.get("cell",0)),"mouth":null,"bottom":null,"lining":"",
		"inner":null,"quest":"","dents":[],"nights":0,"beside":{},"flaw_off":false}
	var fresh: Dictionary = RunCards.card(h)
	for k: String in fresh:
		if not KEEP.has(k):
			c[k] = fresh[k]

## 架上的实算行（live）跟着同一件改说法。
func fix_live(node: Variant, cards: Dictionary) -> void:
	if node is Array:
		for v: Variant in node:
			fix_live(v,cards)
	elif node is Dictionary:
		if node.get("live") is Array:
			for row: Variant in node.live:
				if row is Dictionary:
					var c: Dictionary = cards.get("%s@%d" % [row.get("id",""),int(row.get("cell",0))],{})
					if not c.is_empty():
						row.says = c.says
						row.lines = c.lines
						row.terms = c.terms
						row.name = c.name
		for v: Variant in node.values():
			fix_live(v,cards)
