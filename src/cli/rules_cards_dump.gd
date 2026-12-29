## 把全部成品卡面导成一个 json，给大白话总检查扫（py -3 -X utf8 tools/story/plain.py <导出的文件>）。
## 每件每档：物品表的卡、单独摆放的卡（PhraseLive.single_card）、摆上架的卡、战斗里对方那边的卡（左右对调），
## 外加 3 级解锁那一行和木板。物品名字放在 who 里（物品表归物品线，data/items 那边另扫）。
##   Godot_console --headless --path . --script res://src/cli/rules_cards_dump.gd [-- --out=res://.scratch/cards_text.json] [-- --print]
extends SceneTree

const CatalogT := preload("res://src/rules/catalog.gd")
const PhraseT := preload("res://src/rules/phrase.gd")
const Live := preload("res://src/rules/phrase_live.gd")
const Star := preload("res://src/rules/phrase_star.gd")
const IO := preload("res://src/rules/data_io.gd")


func _init() -> void:
	var out_path := "res://.scratch/cards_text.json"
	var show := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_path = a.substr(6)
		elif a == "--print":
			show = true
	var cat: RefCounted = CatalogT.default_catalog()
	var ids: Array = cat.items.keys()
	ids.sort()
	var rows: Array = []
	for id in ids:
		var it: Dictionary = cat.items[id]
		for tier in 4:
			var row := {"id": id, "who": it["name"], "tier": tier + 1,
				"card": _texts(PhraseT.item_card(id, tier)),
				"single": _texts(Live.single_card({"id": id, "tier": tier})),
				"shelf": _texts(_first(Live.side_cards({"cells": 9, "money": 10, "items": [{"id": id, "tier": tier, "cell": 1}]}))),
				"foe": _texts(PhraseT.item_card(id, tier, true))}
			if tier == 0:
				row["star"] = str(Star.star_line(id, 0).get("text", ""))
			rows.append(row)
			if show:
				print("%s L%d: %s" % [it["name"], tier + 1, " ".join(row["card"])])
	var planks: Variant = IO.load_json("res://data/systems/planks.json")
	for p in (planks if planks is Array else []):
		var def := {"id": p["id"], "name": p["name"], "cells": 1, "secs": 6, "rain": "none", "tags": p.get("tags", ""),
			"abil": p.get("abil", [])}
		if CatalogT.check_item(def, "planks") != "":
			continue
		rows.append({"id": p["id"], "who": p["name"], "plank": true, "card": _texts(PhraseT.def_card(def, 1))})
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"cards": rows}, " "))
	print("导出 %d 条卡面到 %s" % [rows.size(), out_path])
	quit(0)


func _first(cards: Array) -> Dictionary:
	return cards[0] if not cards.is_empty() and not cards[0].has("error") else {}


func _texts(card: Dictionary) -> Array:
	return card.get("says", []).map(func(s): return str(s["text"]))
