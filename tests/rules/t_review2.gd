## 第二轮代码审查「卡面与真效果」那几条（docs/reports/2026-12-26-code-review-2.json）：卡上的字要和真打一致。
## 每条一个小函数，返回对不上的说明；编号是报告里那一块的 index。
extends RefCounted

const CatalogT := preload("res://src/rules/catalog.gd")
const PhraseT := preload("res://src/rules/phrase.gd")
const Live := preload("res://src/rules/phrase_live.gd")
const IO := preload("res://src/rules/data_io.gd")
const Star := preload("res://src/rules/phrase_star.gd")


static func run() -> bool:
	var bad: Array = []
	bad.append_array(single_cases())
	bad.append_array(join_cases())
	bad.append_array(goo_cases())
	bad.append_array(unit_cases())
	bad.append_array(sense_cases())
	bad.append_array(flaw_cases())
	bad.append_array(split_cases())
	bad.append_array(room_cases())
	bad.append_array(copy_cases())
	bad.append_array(term_scan_cases())
	bad.append_array(star_cases())
	for line in bad.slice(0, 20):
		print("    " + line)
	print("  审查二卡面 %d 处对不上" % bad.size())
	return bad.is_empty()


# ---------- 拼字的小工具 ----------

static func _text(lines: Array) -> String:
	var out := PackedStringArray()
	for l in lines:
		out.append("%s|%s|%s|%s" % [l["on"], l["do"], l["to"], l["limit"]])
	return " / ".join(out)


static func _id(name: String) -> String:
	var cat: RefCounted = CatalogT.default_catalog()
	for id in cat.items:
		if cat.items[id]["name"] == name:
			return id
	return name


static func _static(name: String, tier: int) -> String:
	return _text(PhraseT.item_lines(_id(name), tier))


static func _live_side(items: Array, money: int = 20) -> String:
	var side := {"cells": 9, "money": money, "ctx": {"nights": 3, "losses": 1, "spent": 6}, "items": items}
	var cards := Live.side_cards(side)
	if cards.is_empty() or cards[0].has("error"):
		return "拼不出：%s" % [cards]
	return _text(cards[0]["lines"])


static func _live(name: String, tier: int) -> String:
	return _live_side([{"id": _id(name), "tier": tier, "cell": 1}])


static func _plank(name: String) -> String:
	var planks: Variant = IO.load_json("res://data/systems/planks.json")
	for row in planks:
		if row["name"] == name:
			var def := {"id": row["id"], "name": row["name"], "cells": 1, "secs": 6, "rain": "none",
				"tags": row.get("tags", ""), "abil": row.get("abil", [])}
			return _text(PhraseT.def_lines(def, 1))
	return "没有板材 " + name


## 两种卡（物品表的、上了架的）都要有 / 都不许有某段字。
static func _both(name: String, tiers: Array, must: Array, must_not: Array, tag: String) -> Array:
	var out: Array = []
	for tier in tiers:
		for pair in [["静", _static(name, tier)], ["实", _live(name, tier)]]:
			var text: String = pair[1]
			for w in must:
				if not text.contains(w):
					out.append("%s %s档%d %s卡上该有「%s」：%s" % [tag, name, tier, pair[0], w, text])
			for w in must_not:
				if text.contains(w):
					out.append("%s %s档%d %s卡上不该有「%s」：%s" % [tag, name, tier, pair[0], w, text])
	return out


# ---------- 0：还没上架的卡和架上的卡同一个出口 ----------

## PhraseLive.single_card 给单件（货、背囊、战利品、野物）拼卡：不带段名、倍数、此刻快慢，
## 只算它自己身上的东西（肚子、百分比、套着的那件）。不按场上变的件，和物品表的卡一字不差。
static func single_cases() -> Array:
	var out: Array = []
	var cat: RefCounted = CatalogT.default_catalog()
	var same := 0
	for id in cat.items:
		for tier in 4:
			var c = cat.get_c(id, tier)
			if c == null or _has_per(c):
				continue
			var got: Dictionary = Live.single_card({"id": id, "tier": tier})
			var want: Array = PhraseT.item_lines(id, tier)
			if _text(got.get("lines", [])) != _text(want):
				out.append("0 %s档%d 单件卡和物品表的卡不一样：%s ≠ %s" % [c.name, tier, _text(got.get("lines", [])), _text(want)])
			else:
				same += 1
	for name in ["背篓", "抄网", "千层饼"]:                     # 报告里写成「1」的几件
		var t := _text(Live.single_card({"id": _id(name), "tier": 0}).get("lines", []))
		if RegEx.create_from_string("(捎|捞回|落[^ ]*) 1[^0-9.]").search(t + " ") != null:
			out.append("0 %s 单件卡还写成 1：%s" % [name, t])
	var fat := _text(Live.single_card({"id": "gundan", "tier": 0, "belly": 150}).get("lines", []))
	if fat == _text(PhraseT.item_lines("gundan", 0)):
		out.append("0 肚子多五成的滚蛋，单件卡没算进去：%s" % fat)
	if fat.contains("近段") or fat.contains("×"):
		out.append("0 单件卡不该写段名和倍数：%s" % fat)
	var nest := _text(Live.single_card({"id": "taohe", "tier": 1, "inner": {"id": "gundan", "tier": 1}}).get("lines", []))
	if not nest.contains(PhraseT.INNER_ON):
		out.append("0 套着滚蛋的套盒，单件卡没写肚里那件：%s" % nest)
	return out


static func _has_per(c) -> bool:
	for ab in c.abils:
		for act in ab.acts:
			if act.has("per"):
				return true
	return false


# ---------- 2：同一件同一件事几条口并成一行时，触发不写两遍 ----------

static func join_cases() -> Array:
	var got := PhraseT.join_on("第三次涨水时", "第三次涨水时")
	return [] if got == "第三次涨水时" else ["2 两个一样的触发并成「%s」" % got]


# ---------- 3：糊一团至多 5 秒，多的落成软泥 ----------

static func goo_cases() -> Array:
	var out: Array = []
	var re := RegEx.create_from_string("糊住[^|/]*? ([0-9]+(?:\\.[0-9])?) 秒")
	var cat: RefCounted = CatalogT.default_catalog()
	var texts: Array = []
	for id in cat.items:
		for tier in 4:
			texts.append(["%s档%d" % [id, tier], _text(PhraseT.item_lines(id, tier))])
	for name in ["泥盆", "糯米团", "灰斗", "泥浆"]:
		for tier in 4:
			texts.append(["%s档%d实" % [name, tier], _live(name, tier)])
	texts.append(["板材糊口泥", _plank("糊口泥")])
	for pair in texts:
		for m in re.search_all(pair[1]):
			if m.get_string(1).to_float() > 5.0:
				out.append("3 %s 卡上糊住 %s 秒，真打一团至多 5 秒：%s" % [pair[0], m.get_string(1), pair[1]])
	out.append_array(_both("泥盆", [0, 3], ["落成软泥"], [], "3"))
	return out


# ---------- 5：单位 ----------

static func unit_cases() -> Array:
	var out: Array = []
	out.append_array(_both("水担", [0, 3], ["杯"], ["全灌", "全部"], "5"))
	for name in ["夹层壶", "手摇泵", "豁嘴罐"]:
		out.append_array(_both(name, [0], [], ["全灌", "全部"], "5"))
	out.append_array(_both("油榨", [0, 3], ["0.9 杯"], ["7764", "7836", "九十成"], "5"))
	var oil := _static("油榨", 0)
	if RegEx.create_from_string("至多 [0-9]+(\\.[0-9])? 杯").search(oil) == null:
		out.append("5 油榨的「至多」没写杯：%s" % oil)
	out.append_array(_both("捂坛", [0], ["0.2 秒"], ["至多 28"], "5"))
	var jar := _static("捂坛", 0)
	if RegEx.create_from_string("加的至多 [0-9]+(\\.[0-9])? 秒").search(jar) == null:
		out.append("5 捂坛的「加的至多」没写秒：%s" % jar)
	out.append_array(_both("枕木", [0, 3], ["整场"], ["400 秒"], "5"))
	return out


# ---------- 6：给自己、对面那段 ----------

static func sense_cases() -> Array:
	var out: Array = []
	out.append_array(_both("辘轳", [2, 3], ["灌给自己"], [], "6"))
	out.append_array(_both("糊墙刷", [2, 3], ["灌给自己"], [], "6"))
	var cut := _plank("锯短一截")
	if not cut.contains("对面同一段"):
		out.append("6 锯短一截动的是对面那段，卡上没写：%s" % cut)
	out.append_array(_both("斗沿板", [0], ["两边都要多舀"], [], "6"))
	var re := RegEx.create_from_string("灌给(\\||，|$| )")
	var cat: RefCounted = CatalogT.default_catalog()
	for id in cat.items:
		for tier in 4:
			var t := _text(PhraseT.item_lines(id, tier))
			if re.search(t) != null:
				out.append("6 %s档%d「灌给」后面没写给谁：%s" % [id, tier, t])
	return out


# ---------- 7：头几次不算、越落越轻、不接满就响的不写接满那行 ----------

static func flaw_cases() -> Array:
	var out: Array = []
	out.append_array(_both("柴火垛", [0, 3], ["头一次不算"], [], "7"))
	out.append_array(_both("球胆", [0, 3], ["每回轻一成"], [], "7"))
	out.append_array(_both("泥点子", [0], ["每回轻一成半"], [], "7"))
	var dented := _live_side([{"id": "taohe", "tier": 0, "cell": 1, "dry": 2}])
	if not dented.contains("头两次不算"):
		out.append("7 刻了空响的套盒（dry 2），卡上没写：%s" % dented)
	var cured := _live_side([{"id": _id("柴火垛"), "tier": 0, "cell": 1, "dry": 0}])
	if cured.contains("不算"):
		out.append("7 卸了毛病的柴火垛还写头一次不算：%s" % cured)
	var hold := {"id": "t_hold", "name": "憋着", "cells": 1, "secs": 7, "rain": "hold", "tags": "",
		"abil": [{"on": "full", "do": [{"a": "fall", "shape": "方", "share": 60}]},
			{"on": "front_fall", "do": [{"a": "fall", "shape": "方", "share": 40}]}]}
	var held := _text(PhraseT.def_lines(hold, 0))
	if held.contains("每 7 秒"):
		out.append("7 憋着不响的件还写每 7 秒：%s" % held)
	return out


# ---------- 8：分段落写总数、倒别人肚子、放债给对面 ----------

static func split_cases() -> Array:
	var out: Array = []
	out.append_array(_both("豆荚", [0], ["平分"], ["各一份"], "8"))
	out.append_array(_both("扁担", [0], ["平分"], [], "8"))
	out.append_array(_both("活结", [0, 3], ["里侧", "外侧"], [], "8"))
	for tier in [0, 3]:
		var t := _static("活结", tier)
		var said := t.split("把肚里攒的全倒出来").size() - 1
		var plain := t.count("|把肚里攒的全倒出来")
		if plain > 1 or said < 1:
			out.append("8 活结档%d 三句倒出来写成一样：%s" % [tier, t])
	out.append_array(_both("一盒重礼", [0, 3], ["对面近段"], [], "8"))
	out.append_array(_both("利钱匣", [0], ["对面近段"], [], "8"))
	return out


# ---------- 10：带容的写法 ----------

static func room_cases() -> Array:
	var out: Array = []
	out.append_array(_both("套盒", [0, 3], ["多出五成力"], ["七成五"], "10"))
	var bent := _live_side([{"id": "taohe", "tier": 1, "cell": 1, "inner": {"id": "gundan", "tier": 1}, "inner_pct": 100}])
	if bent.contains("带容"):
		out.append("10 力道由弯里弯给定时不该写带容：%s" % bent)
	return out


# ---------- 11：照做的对象随场变，不写折好的力道 ----------

static func copy_cases() -> Array:
	var out: Array = []
	out.append_array(_both("长柄舀", [0, 3], ["至多八成力"], ["（八成力）"], "11"))
	out.append_array(_both("学步车", [0], ["至多"], [], "11"))
	var side := _live_side([{"id": _id("长柄舀"), "tier": 0, "cell": 1}, {"id": "gundan", "tier": 0, "cell": 2}])
	if not side.contains("至多八成力"):
		out.append("11 长柄舀挨着滚蛋，卡上该写至多八成力：%s" % side)
	return out


# ---------- 10 补：卡上出现、词表里有的词，terms 一个不漏 ----------

const LISTED := ["臂", "邻居", "加重", "正对面", "板平", "戳气", "照做", "震", "抽", "抹", "再落一遍", "加快"]


static func term_scan_cases() -> Array:
	var out: Array = []
	var cat: RefCounted = CatalogT.default_catalog()
	var seen := {}
	var cards := 0
	for id in cat.items:
		for tier in 4:
			var card := PhraseT.item_card(id, tier)
			cards += 1
			for k in PhraseT.term_hits(card["lines"]):
				if not k in card["terms"]:
					out.append("10 %s档%d 卡上有「%s」，terms 里没有：%s" % [id, tier, k, card["terms"]])
			for k in card["terms"]:
				seen[k] = true
			if tier == 1:                                  # 上了架的卡（带段名、倍数）也查一张
				var live := Live.side_cards({"cells": 9, "items": [{"id": id, "tier": tier, "cell": 4}]})
				if not live.is_empty() and not live[0].has("error"):
					for k in PhraseT.term_hits(live[0]["lines"]):
						if not k in live[0]["terms"]:
							out.append("10 %s档%d 架上卡有「%s」，terms 里没有" % [id, tier, k])
					for k in live[0]["terms"]:
						seen[k] = true
	for k in LISTED:
		if not seen.has(k):
			out.append("10 审查列的词「%s」在 %d 张卡的 terms 里一次也没登记" % [k, cards])
	return out


# ---------- 试玩三第 5 条：★那行只写多出来或换掉的 ----------

static func star_cases() -> Array:
	var out: Array = []
	var cat: RefCounted = CatalogT.default_catalog()
	var n := 0
	for id in cat.items:
		var it: Dictionary = cat.items[id]
		if not it.get("star") is Dictionary:
			continue
		n += 1
		var st := int(it["star"]["tier"])
		if st == 0:
			continue
		var got: Dictionary = Star.star_line(id, 0)
		var text: String = str(got.get("text", ""))
		if text.strip_edges() == "":
			out.append("5试 %s ★那行是空的" % it["name"])
			continue
		for l in PhraseT.item_lines(id, maxi(0, st - 1)):
			var plain := "%s：%s" % [l["on"], l["do"]]
			if str(l["do"]) != "" and (text == plain or text == str(l["do"])):
				out.append("5试 %s ★那行照抄了下一档的一条：%s" % [it["name"], text])
		if not Star.star_line(id, st).is_empty():
			out.append("5试 %s 到了★档还单列★那行" % it["name"])
	var want := {"磨盘": ["改成"], "泼水盆": ["改成", "对面梢段"], "封条": ["多一条", "一共"], "扁担": ["钉住"]}
	for name in want:
		var t := str(Star.star_line(_id(name), 0).get("text", ""))
		for w in want[name]:
			if not t.contains(w):
				out.append("5试 %s ★那行该有「%s」：%s" % [name, w, t])
	if n < 100:
		out.append("5试 带★的件才 %d 件，没读到物品表？" % n)
	return out
