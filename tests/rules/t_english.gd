## 给玩家看的规则字全是英文（docs/design/22-english.md）：卡片（物品表的、实算的、对手那边的、3 级解锁那行、升级提示）、
## 木板、配件、强化、缺陷、开局、白天那行、名词解释、教学、引导、对手的招。
## 不许有中文字和中文标点、弯引号、分号、没填的 {占位}、「1 coins」「2 coin」「a 8 block」这类单复数和冠词错。
extends RefCounted

const CatalogT := preload("res://src/rules/catalog.gd")
const PhraseT := preload("res://src/rules/phrase.gd")
const Live := preload("res://src/rules/phrase_live.gd")
const Star := preload("res://src/rules/phrase_star.gd")
const IO := preload("res://src/rules/data_io.gd")

const RULES := [
	["中文字或中文标点", "[\\x{3000}-\\x{303f}\\x{3400}-\\x{9fff}\\x{ff00}-\\x{ffef}×]"],
	["弯引号、长横、省略号、分号", "[‘’“”—–…;]"],
	["没填的占位", "[{}]|<null>"],
	["单数配了复数", "(?<![0-9.+-])1 (?:coins|buckets|nights|items|slots|times|tips|deliveries|balls|blocks|bubbles|pieces|perks|parts)\\b"],
	["复数配了单数", "\\b(?:[2-9]|[1-9][0-9]+) (?:coin|bucket|night|slot|time|tip|delivery|perk)\\b"],
	["a / an 用错", "\\ba (?:8[0-9]*|11|18)(?![0-9])|\\ban (?!(?:8[0-9]*|11|18)(?![0-9]))[0-9]"],
	["重复的词", "\\b([a-z]+) \\1\\b"],
	["空格和标点", "  | [,.:]|,,|\\.\\.(?!\\.)|\\(\\)"],
]


static func run() -> bool:
	var rx: Array = RULES.map(func(r): return [r[0], RegEx.create_from_string(r[1])])
	var bad: Array = []
	var seen := {}
	var texts := _cards() + _systems() + _story()
	for pair in texts:
		var t: String = pair[1]
		if seen.has(t):
			continue
		seen[t] = true
		for r in rx:
			if (r[1] as RegEx).search(t) != null:
				bad.append("%s：%s：%s" % [pair[0], r[0], t])
	for line in bad.slice(0, 20):
		print("    " + line)
	print("  %d 句（不重复 %d 句），不合的 %d 句" % [texts.size(), seen.size(), bad.size()])
	return bad.is_empty() and seen.size() > 2000


static func _cards() -> Array:
	var out: Array = []
	var cat: RefCounted = CatalogT.default_catalog()
	var extra := {"money": 1, "ctx": {"nights": 1, "losses": 1, "spent": 6, "delivered": 1}}
	for id in cat.items:
		for tier in 4:
			var side := {"cells": 9, "money": 7, "ctx": extra["ctx"], "items": [{"id": "blank1", "tier": tier, "cell": 1},
				{"id": id, "tier": tier, "cell": 2, "flat": 3, "pct": 15}]}
			var got := [PhraseT.item_card(id, tier), PhraseT.item_card(id, tier, true), Live.single_card({"id": id, "tier": tier}, extra)]
			got.append_array(Live.side_cards(side))
			for card in got:
				for s in card.get("says", []):
					out.append([id, str(s["text"])])
					out.append([id + " 对手口气", PhraseT.pov_text(str(s["text"]))])
				for b in card.get("badges", []):
					out.append([id, str(b["says"])])
				if str(card.get("every", "")) != "":
					out.append([id, str(card["every"])])
			out.append([id + " ★", str(Star.star_line(id, tier).get("text", ""))])
			if tier > 0:
				out.append([id + " 升级提示", Star.star_note(id, tier)])
	return out


static func _systems() -> Array:
	var out: Array = []
	var db := SysData.db()
	for id in db["planks"]:
		for day in [1, 4, 8]:
			out.append(["木板 " + id, SysText.plank_text(id, day, db)])
	for id in db["parts"]:
		out.append(["配件 " + id, SysText.part_text(id, {}, db)])
	for id in db["dents"]:
		out.append(["强化 " + id, SysText.dent_text(id, db)])
		out.append(["强化 " + id, SysText.dent_text({"id": id, "from": db["quests"].keys()[0]}, db)])
	for n in db["flaws"]:
		out.append(["缺陷 " + str(n), str(db["flaws"][n].get("clause", ""))])
	for id in CatalogT.default_catalog().items:
		var it: Dictionary = CatalogT.default_catalog().items[id]
		if str(it.get("flaw", "")) != "":
			out.append(["缺陷 " + id, SysText.flaw_off_text(int(it["flaw"]), id, db, 1)])
		out.append(["白天 " + id, Day.card_line(id, 3, db)])
	for table in ["planks", "parts", "dents", "flaws", "quests", "handles"]:
		for id in db.get(table, {}):
			out.append([table, str(db[table][id].get("name", ""))])
			if table in ["quests", "handles"]:
				out.append([table, str(db[table][id].get("text", ""))])
				out.append([table, str(db[table][id].get("unlock", ""))])
				out.append([table, str(db[table][id].get("need", {}).get("left", "")).replace("{n}", "1")])
	return out


static func _story() -> Array:
	var out: Array = []
	var terms: Dictionary = IO.load_json("res://data/story/terms.json")["terms"]
	for k in terms:
		out.append(["名词", str(terms[k]["show"])])
		out.append(["名词", str(terms[k]["text"])])
	var teach: Dictionary = IO.load_json("res://data/story/teach.json")["topics"]
	for k in teach:
		for f in ["name", "text", "try"]:
			out.append(["教学 " + k, str(teach[k].get(f, "")).replace("{fam}", "Rolling")])
	for s in IO.load_json("res://data/story/guide.json")["steps"]:
		out.append(["引导 " + str(s["id"]), str(s["text"]).replace("{n}", "5")])
	var guide: Dictionary = IO.load_json("res://data/story/guide.json")
	for k in guide["lesson"]["say"]:
		out.append(["小课 " + str(k), str(guide["lesson"]["say"][k]).replace("{n}", "3")])
	for k in guide["coach"]:
		if k != "about":
			out.append(["战斗提示 " + str(k), str(guide["coach"][k]).replace("{item}", "Bowl Stack").replace("{foe}", "Cactus")])
	var open: Dictionary = IO.load_json("res://data/story/opening.json")
	for t in open["first_screen"] + open["segs"] + [open["end_choose"]]:
		out.append(["开局", str(t)])
	for f in ["d1", "d2", "d3", "d4", "d5", "d6", "d7", "d8", "wild"]:
		for x in IO.load_json("res://data/foes/%s.json" % f):
			out.append(["招 " + str(x["id"]), str(x.get("trick", ""))])
	return out
