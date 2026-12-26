## 把物品表里每件物品的卡片句子印出来，人工过一遍用。
##   Godot_console --headless --path . --script res://src/cli/rules_phrase.gd [-- --all-tiers]
extends SceneTree

const CatalogT := preload("res://src/rules/catalog.gd")
const PhraseT := preload("res://src/rules/phrase.gd")


func _init() -> void:
	var all_tiers := "--all-tiers" in OS.get_cmdline_user_args()
	var cat: RefCounted = CatalogT.default_catalog()
	var ids: Array = cat.items.keys()
	ids.sort()
	var too_long := 0
	for id in ids:
		var it: Dictionary = cat.items[id]
		if it.get("main", "") == "白板":
			continue
		var tiers := [0, 1, 2, 3] if all_tiers else [0]
		if not all_tiers and it.has("star"):
			tiers.append(int(it["star"]["tier"]))
		for tier in tiers:
			var lines: Array = PhraseT.item_lines(id, tier)
			var head := "%s%s" % [it["name"], "薄厚实沉"[tier]]
			for k in lines.size():
				var l: Dictionary = lines[k]
				var n := PhraseT.line_len(l)
				var flag := "" if n <= PhraseT.MAX_CHARS else "  ←%d字" % n
				if n > PhraseT.MAX_CHARS:
					too_long += 1
				print("%-8s %s：%s%s%s%s" % [head if k == 0 else "", l["on"], l["do"],
					"（%s）" % l["to"] if l["to"] != "" else "", "　" + l["limit"] if l["limit"] != "" else "", flag])
			if lines.size() > PhraseT.MAX_LINES:
				print("    ←%d 行" % lines.size())
	print("超长 %d 行" % too_long)
	quit()
