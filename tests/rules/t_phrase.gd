## 卡片句子（docs/design/15-plain-text.md 第二节）：物品表每件每档都要拼得出来，一张卡至多三句；
## 每句是「什么时候：做什么，多少。」的整句，以句号收尾，不用箭头、「随后」，不留占位符；
## 上色的位置（marks）要正好落在数字和关键词上；战斗里对方那边的卡左右对调。
## 一句超过 28 个字（括号里的限制不算）的逐条数出来，超的不许多于 5%（统筹 12-27：九成五以内）。
extends RefCounted

const CatalogT := preload("res://src/rules/catalog.gd")
const PhraseT := preload("res://src/rules/phrase.gd")

const LIMIT_PCT := 5
const BAD := ["→", "随后", "{", "}", "<null>", "null", "  "]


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
				for part in str(s["text"]).split("。", false):       # 按句算：一条里并了两句的分开数
					sentences += 1
					var n := PhraseT.core_len(part + "。")
					if n > PhraseT.MAX_CHARS:
						long.append("%s %d级 %d 字：%s" % [id, tier + 1, n, part])
	bad.append_array(_def_case())
	bad.append_array(_mirror_case())
	bad.append_array(_round5_case())
	if long.size() * 100 > sentences * LIMIT_PCT:
		bad.append("超 28 字的句子太多：%d / %d" % [long.size(), sentences])
	for line in bad.slice(0, 10):
		print("    " + line)
	print("  %d 件次 %d 条 %d 句，超 28 字（不算括号）%d 句，问题 %d 处" % [count, total, sentences, long.size(), bad.size()])
	return bad.is_empty()


static func _check(s: Dictionary) -> String:
	var text: String = s["text"]
	if not text.ends_with("。"):
		return "没有句号收尾"
	for w in BAD:
		if text.contains(w):
			return "有「%s」" % w
	for m in s["marks"]:
		var piece := text.substr(int(m["at"]), int(m["len"]))
		if m["kind"] == "num" and not RegEx.create_from_string("^[+]?[0-9]+(\\.[0-9]+)?%?$").search(piece):
			return "数字位置不对（%s）" % piece
		if m["kind"] == "term" and piece != str(m["key"]):
			return "关键词位置不对（%s）" % piece
	return ""


## 去掉括号里的限制以后几个字（空格不算）。
static func _core_len(t: String) -> int:
	return RegEx.create_from_string("（[^）]*）").sub(t, "", true).replace(" ", "").length()


static func _def_case() -> Array:
	var def := {"id": "x", "name": "拼的", "cells": 1, "secs": 5, "tags": "方",
		"abil": [{"on": "full", "do": [{"a": "fall", "shape": "圆", "share": 100}]}]}
	var says: Array = PhraseT.def_card(def, 1)["says"]
	if says.size() != 1 or not RegEx.create_from_string("^每 5 秒：放一个重 [0-9]+ 的圆球。$").search(str(says[0]["text"])):
		return ["现拼的 def 拼不出句子：%s" % [says]]
	return []


## 战斗里对方的卡左右对调：抹泥刀「右边的物品」在对方那边写成「左边的物品」。
static func _mirror_case() -> Array:
	var id := ""
	var cat: RefCounted = CatalogT.default_catalog()
	for k in cat.items:
		if cat.items[k]["name"] == "抹泥刀":
			id = k
	var mine := str(PhraseT.item_card(id, 0)["says"][0]["text"])
	var theirs := str(PhraseT.item_card(id, 0, true)["says"][0]["text"])
	if not mine.contains("右边") or theirs != mine.replace("右边", "左边"):
		return ["对方的卡没有左右对调：%s ／ %s" % [mine, theirs]]
	return []


## 第五轮试玩点名的写法：一个条件一行、减速封顶写成放多重的泥巴、升到★只是数字变大写「更强」。
static func _round5_case() -> Array:
	var out: Array = []
	var says := func(id: String, tier: int) -> Array: return PhraseT.item_card(id, tier)["says"].map(func(x): return str(x["text"]))
	var pan: Array = says.call("yuandiguo", 3)
	if pan.size() < 2 or not str(pan[1]).begins_with("右边的物品放块时：再"):
		out.append("圆底锅 4 级：右边那条要单独一行、写「再」：%s" % str(pan))
	if "".join(pan).contains("是右边那件放的"):
		out.append("圆底锅 4 级：还有「是右边那件放的」")
	var well: Array = says.call("luojingshi", 2)
	if not "".join(well).contains("我方的块掉水时：再") or not "".join(well).contains("对方的块掉水时：再"):
		out.append("水井 3 级：两个条件要各一行：%s" % str(well))
	var jar := "".join(says.call("fengnitan", 2))
	if jar.contains("多出的") or not jar.contains("并放一团重"):
		out.append("老酒坛 3 级：减速封顶要写成放多重的泥巴：%s" % jar)
	if not PhraseStar.star_note("guntong", 2).begins_with("更强：圆球 "):
		out.append("滚桶升 3 级只是数字变大，要写「更强：圆球 A → B 重」：%s" % PhraseStar.star_note("guntong", 2))
	if not PhraseStar.star_note("lulu", 2).begins_with("解锁新效果。"):
		out.append("辘轳升 3 级真多了效果，要写「解锁新效果。」加新的那一行：%s" % PhraseStar.star_note("lulu", 2))
	return out
