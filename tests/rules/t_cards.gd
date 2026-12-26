## 卡面的数和真打对得上（试玩第 5 条），卡面不漏占位符和开发备注（第 6 条）。
## 每件每档放进架子（随手带上加值、百分比、肚子、板材倍率），真打一场，日志里它头一次落的数要和卡上写的一样；
## 一格件再套进白板中里打一遍，卡上「肚里那件跟着」那行的数要和它在肚里头一次落的一样。
extends RefCounted

const CatalogT := preload("res://src/rules/catalog.gd")
const Battle_ := preload("res://src/rules/battle.gd")
const Live := preload("res://src/rules/phrase_live.gd")
const PhraseT := preload("res://src/rules/phrase.gd")
const IO := preload("res://src/rules/data_io.gd")

const MODS := [{}, {"flat": 3, "pct": 15}, {"belly": 130, "plank": 120}, {"flat": 7, "belly": 108}]
const BAD := ["{", "}", "第声", "<null>", "null", "负数", "拍", "开发"]


static func run() -> bool:
	var cat: RefCounted = CatalogT.default_catalog()
	var re := RegEx.create_from_string("落[方圆软]? ([0-9]+)")
	var bad: Array = []
	var tested := 0
	var ids: Array = cat.items.keys()
	ids.sort()
	for id in ids:
		for tier in 4:
			var c = cat.get_c(id, tier)
			if c == null or not _testable(c):
				continue
			var mods: Dictionary = MODS[(tier + id.length()) % MODS.size()]
			var placed := {"id": id, "tier": tier, "cell": 1}
			placed.merge(mods)
			var side := {"cells": 9, "money": 5, "ctx": {"nights": 2, "losses": 1, "delivered": 1, "spent": 6},
				"items": [placed]}
			tested += 1
			var why := _check(side, re, false)
			if why != "":
				bad.append("%s 档%d %s：%s" % [c.name, tier, mods, why])
			if c.cells == 1:
				var host := {"id": "blank2", "tier": tier, "cell": 1, "inner": {"id": id, "tier": tier}}
				host.merge(mods)
				side["items"] = [host]
				why = _check(side, re, true)
				if why != "":
					bad.append("套着的%s 档%d：%s" % [c.name, tier, why])
	bad.append_array(copy_cases(cat, re))
	var leaks := _leaks(cat)
	for line in (leaks + bad).slice(0, 12):
		print("    " + line)
	print("  %d 件次真打对卡面：对不上 %d；卡面和零件表漏字 %d 处" % [tested, bad.size(), leaks.size()])
	return bad.is_empty() and leaks.is_empty()


## 只测头一个口是「接满就落」、落点只有一处、数不随场上变的。
static func _testable(c) -> bool:
	if c.abils.is_empty() or c.mode != 0:
		return false
	var ab = c.abils[0]
	if ab.on != "full" or not ab.cond.is_empty() or ab.acts.is_empty():
		return false
	var act: Dictionary = ab.acts[0]
	if not act["a"] in ["fall", "fall_as", "glue_fall"]:
		return false
	for other in c.abils:                        # 自己给自己攒加值的，头一块随场上变，卡上写的是规则
		for a2 in other.acts:
			if a2["a"] in ["boost_next", "boost_all", "weaken"] and a2.get("who", "self") == "self":
				return false
	if act.get("seg", "") in ["spread", "ends"] or act.get("slip", 0):
		return false
	return not act.has("per") or act["per"] in Live.STATIC_PER


static func _check(side: Dictionary, re: RegEx, inner: bool) -> String:
	var cards := Live.side_cards(side)
	if cards.is_empty() or cards[0].has("error"):
		return "拼不出卡片 %s" % [cards]
	var want := -1
	for l in cards[0]["lines"]:
		if inner != str(l["on"]).begins_with(PhraseT.INNER_ON):
			continue
		var m := re.search(str(l["do"]))
		if m != null:
			want = m.get_string(1).to_int()
			break
	if want < 0:
		return "卡上没写落多少：%s" % [cards[0]["lines"]]
	var r := Battle_.run(side, {"cells": 9, "items": []}, {"line": 100000, "log": true})
	var seen := 0
	var rang := false
	for ev in r["log"]:
		if ev["k"] == "响" and ev["s"] == "0:1":
			rang = true
		if rang and ev["k"] == "落" and ev["s"] == "0:1" and not str(ev["o"]).ends_with("气") and not ev.get("x", {}).has("how"):
			seen += 1
			if seen == (2 if inner else 1):
				return "" if int(ev["n"]) == want else "卡上 %d，真落 %d" % [want, ev["n"]]
	return "一场里没落过"


## 全表的卡片（四档，带板材的阵容）和零件表的 cn、card、short：不许有占位符、开发备注、英文。
static func _leaks(cat: RefCounted) -> Array:
	var out: Array = []
	var ascii := RegEx.create_from_string("[A-Za-z_]")
	for id in cat.items:
		for tier in 4:
			for l in PhraseT.item_lines(id, tier):
				var text := "%s %s %s %s" % [l["on"], l["do"], l["to"], l["limit"]]
				for w in BAD:
					if text.contains(w):
						out.append("%s 档%d 卡面有「%s」：%s" % [id, tier, w, text])
				if ascii.search(text) != null:
					out.append("%s 档%d 卡面有英文：%s" % [id, tier, text])
	var planks: Variant = IO.load_json("res://data/systems/planks.json")   # 板材（功能系统线的表）也拼一遍
	for row in (planks if planks is Array else []):
		var def := {"id": row["id"], "name": row["name"], "cells": 1, "secs": 6, "rain": "none",
			"tags": row.get("tags", ""), "abil": row.get("abil", [])}
		if CatalogT.check_item(def, "planks") != "":
			out.append("板材 %s 的效果写法认不得：%s" % [row["id"], CatalogT.check_item(def, "planks")])
			continue
		for l in PhraseT.def_lines(def, 1):
			var text := "%s %s %s %s" % [l["on"], l["do"], l["to"], l["limit"]]
			for w in BAD:
				if text.contains(w):
					out.append("板材 %s 卡面有「%s」：%s" % [row["id"], w, text])
			if ascii.search(text) != null:
				out.append("板材 %s 卡面有英文：%s" % [row["id"], text])
	var parts := PhraseT.parts()
	for table in ["actions", "triggers", "conditions"]:
		for key in parts[table]:
			if key.begins_with("_"):
				continue
			for field in ["cn", "card", "short"]:
				var s: String = str(parts[table][key].get(field, ""))
				var bare := RegEx.create_from_string("\\{[a-z]+\\}").sub(s, "", true)
				if ascii.search(bare) != null or bare.contains("负数") or bare.contains("第声"):
					out.append("零件表 %s.%s.%s 有开发备注：%s" % [table, key, field, s])
	return out


## 照做：挨着白板小（落方）的照做件，卡上「照它落方 N」要和它头一次照做落的一样。
static func copy_cases(cat: RefCounted, re: RegEx) -> Array:
	var bad: Array = []
	for id in cat.items:
		for tier in 4:
			var c = cat.get_c(id, tier)
			if c == null or c.abils.is_empty() or c.mode != 0:
				continue
			var ab = c.abils[0]
			if ab.on != "full" or not ab.cond.is_empty() or ab.acts.is_empty() or ab.acts[0]["a"] != "copy":
				continue
			if ab.acts[0].get("who", "in") != "in":
				continue
			var side := {"cells": 9, "items": [{"id": "blank1", "tier": tier, "cell": 1}, {"id": id, "tier": tier, "cell": 2}]}
			var cards := Live.side_cards(side)
			var m := re.search(str(cards[1]["lines"][0]["do"]))
			if m == null:
				bad.append("%s 档%d：卡上没写照做落多少 %s" % [c.name, tier, cards[1]["lines"]])
				continue
			var r := Battle_.run(side, {"cells": 9, "items": []}, {"line": 100000, "log": true})
			var got := -1
			var rang := false
			for ev in r["log"]:
				if ev["k"] == "响" and ev["s"] == "0:2":
					rang = true
				if rang and ev["k"] == "落" and ev["s"] == "0:2":
					got = int(ev["n"])
					break
			if got != m.get_string(1).to_int():
				bad.append("%s 档%d：照做卡上 %s，真落 %d" % [c.name, tier, m.get_string(1), got])
	return bad
