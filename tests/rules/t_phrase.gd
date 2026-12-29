## 卡片句子（docs/design/15-plain-text.md 第二节）：物品表每件每档都要拼得出来，一张卡至多三句；
## 每句是「When X: do this.」的整句，冒号后面小写、句号收尾，不用箭头、分号，不留占位符；
## 上色的位置（marks）要正好落在数字和关键词上；战斗里对方那边的卡左右对调。
## 一句超过 64 个字母（空格、括号里的、句尾的「, up to 40」不算）的逐条数出来，超的不许多于 5%。
extends RefCounted

const CatalogT := preload("res://src/rules/catalog.gd")
const PhraseT := preload("res://src/rules/phrase.gd")

const LIMIT_PCT := 5
const BAD := ["→", ";", "{", "}", "<null>", "null", "  ", " ,", ",,", "()"]


static func run() -> bool:
	var cat: RefCounted = CatalogT.default_catalog()
	var bad: Array = []
	var count := 0
	var total := 0
	var long: Array = []
	var sentences := 0
	for id in cat.items:
		for tier in 4:
			var card := PhraseT.item_card(id, tier)
			var says: Array = card["says"]
			count += 1
			if says.is_empty() and not cat.items[id]["abil"].is_empty():
				bad.append("%s %d级：一句都没有" % [id, tier + 1])
			if says.size() > PhraseT.MAX_LINES:
				bad.append("%s %d级：%d 句" % [id, tier + 1, says.size()])
			for s in says:
				total += 1
				var why := _check(s)
				if why != "":
					bad.append("%s %d级：%s：%s" % [id, tier + 1, why, s["text"]])
				for part in str(s["text"]).split(". ", false):       # 按句算：一条里并了两句的分开数
					sentences += 1
					var n := PhraseT.core_len(part)
					if n > PhraseT.MAX_CHARS:
						long.append("%s %d级 %d 个字母：%s" % [id, tier + 1, n, part])
	bad.append_array(_def_case())
	bad.append_array(_mirror_case())
	bad.append_array(_round5_case())
	bad.append_array(_marks_case())
	bad.append_array(_pov_case())
	if long.size() * 100 > sentences * LIMIT_PCT:
		bad.append("超 64 个字母的句子太多：%d / %d" % [long.size(), sentences])
	for line in bad.slice(0, 10):
		print("    " + line)
	print("  %d 件次 %d 条 %d 句，超 64 个字母（不算括号）%d 句，问题 %d 处" % [count, total, sentences, long.size(), bad.size()])
	return bad.is_empty()


static func _check(s: Dictionary) -> String:
	var text: String = s["text"]
	if not text.ends_with("."):
		return "没有句号收尾"
	if text[0] != text[0].to_upper():
		return "句首没大写"
	if RegEx.create_from_string(": [A-Z]").search(text) != null:
		return "冒号后面要小写"
	for w in BAD:
		if text.contains(w):
			return "有「%s」" % w
	for m in s["marks"]:
		var piece := text.substr(int(m["at"]), int(m["len"]))
		if m["kind"] == "num" and not RegEx.create_from_string("^[+]?[0-9]+(\\.[0-9]+)?(-[0-9]+(\\.[0-9]+)?)?(%|s|st|nd|rd|th)?$").search(piece):
			return "数字位置不对（%s）" % piece
		if m["kind"] == "term" and not piece.to_lower() in _forms(str(m["key"])):
			return "关键词位置不对（%s）" % piece
	return ""


static func _forms(key: String) -> Array:
	return preload("res://src/rules/data_io.gd").load_json("res://data/story/terms.json")["terms"].get(key, {}).get("forms", [])


static func _def_case() -> Array:
	var def := {"id": "x", "name": "拼的", "cells": 1, "secs": 5, "tags": "方",
		"abil": [{"on": "full", "do": [{"a": "fall", "shape": "圆", "share": 100}]}]}
	var says: Array = PhraseT.def_card(def, 1)["says"]
	if says.size() != 1 or not RegEx.create_from_string("^Every 5s: drop an? [0-9]+ ball\\.$").search(str(says[0]["text"])):
		return ["现拼的 def 拼不出句子：%s" % [says]]
	return []


## 战斗里对方的卡左右对调：抹泥刀（wadao）「the item on the right」在对方那边写成「the item on the left」。
static func _mirror_case() -> Array:
	var id := "wadao"
	var mine := str(PhraseT.item_card(id, 0)["says"][0]["text"])
	var theirs := str(PhraseT.item_card(id, 0, true)["says"][0]["text"])
	if not mine.contains("on the right") or theirs != mine.replace("on the right", "on the left"):
		return ["对方的卡没有左右对调：%s ／ %s" % [mine, theirs]]
	return []


## 第五轮试玩点名的写法：一个条件一行、减速封顶写成放多重的泥巴、升到★只是数字变大写「Stronger」。
static func _round5_case() -> Array:
	var out: Array = []
	var says := func(id: String, tier: int) -> Array: return PhraseT.item_card(id, tier)["says"].map(func(x): return str(x["text"]))
	var pan: Array = says.call("yuandiguo", 3)
	if pan.size() < 2 or not str(pan[1]).begins_with("When the item on the right drops a piece: also "):
		out.append("圆底锅 4 级：右边那条要单独一行、写「also」：%s" % str(pan))
	var well: Array = says.call("luojingshi", 2)
	if not "".join(well).contains("When your piece falls in the water: also ") or not "".join(well).contains("When their piece falls in the water: also "):
		out.append("水井 3 级：两个条件要各一行：%s" % str(well))
	var jar := "".join(says.call("fengnitan", 2))
	if not RegEx.create_from_string("drop [0-9]+ mud").search(jar):
		out.append("老酒坛 3 级：减速封顶要写成放多重的泥巴：%s" % jar)
	if not PhraseStar.star_note("guntong", 2).begins_with("Stronger: ball "):
		out.append("滚桶升 3 级只是数字变大，要写「Stronger: ball B (was A).」：%s" % PhraseStar.star_note("guntong", 2))
	if not PhraseStar.star_note("lulu", 2).begins_with("New: "):
		out.append("纺车升 3 级真多了效果，要写「New: 」加新的那一行：%s" % PhraseStar.star_note("lulu", 2))
	return out


## 关键词按整词认、变形也认：slowed 算减速，slowest、fastest 不算；falls in the water 不算水位。
static func _marks_case() -> Array:
	var keys := func(t: String) -> Array: return PhraseT.marks_of(t).filter(func(m): return m["kind"] == "term").map(func(m): return [m["key"], t.substr(m["at"], m["len"])])
	var out: Array = []
	for pair in [["Your slowest other item skips ahead 2s.", [["快进", "skips ahead"]]],
			["When it is slowed: slow their fastest item for 2s.", [["减速", "slowed"], ["减速", "slow"]]],
			["The items next to it also have No Slow.", [["防减速", "No Slow"]]],
			["When your ball falls in the water: save 3 weight.", [["圆球", "ball"], ["掉水", "falls in the water"], ["攒", "save"], ["重量", "weight"]]]]:
		if keys.call(pair[0]) != pair[1]:
			out.append("标词不对：%s → %s" % [pair[0], keys.call(pair[0])])
	return out


## 对手架子上的卡换成站在玩家这边说：their → your，your → your rival's，标色跟着挪。
static func _pov_case() -> Array:
	var got: Dictionary = PhraseT.pov_row({"text": "Every 8s, if they're heavier: pin 9 of your heaviest pile and cut 5 off theirs."})
	if got["text"] != "Every 8s, if you're heavier: pin 9 of your rival's heaviest pile and cut 5 off yours." or got["marks"].is_empty():
		return ["换口气不对：%s" % got]
	return []
