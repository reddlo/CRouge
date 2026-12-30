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
	bad.append_array(plain2_cases())
	bad.append_array(miss_cases())
	bad.append_array(live_count_cases())
	bad.append_array(tier_grow_cases())
	bad.append_array(every_cases())
	for line in bad.slice(0, 120):
		print("    " + line)
	print("  审查二卡面 %d 处对不上" % bad.size())
	return bad.is_empty()


# ---------- 拼字的小工具 ----------

static func _text(lines: Array) -> String:
	var out := PackedStringArray()
	for l in lines:
		out.append("%s|%s|%s|%s" % [l["on"], l["do"], l["to"], l["limit"]])
	return " / ".join(out)


## 物品按编号认（名字会改）。
static func _id(id: String) -> String:
	return id


static func _static(name: String, tier: int) -> String:
	var card := PhraseT.item_card(_id(name), tier)
	return _text(card["lines"]) + _badge_text(card)


## 卡头小标签（第五轮试玩挪出正文）：带上它的整句一起比
static func _badge_text(card: Dictionary) -> String:
	return "".join(card.get("badges", []).map(func(b): return " 【%s】%s" % [b["text"], b.get("says", "")]))


static func _live_side(items: Array, money: int = 20) -> String:
	var side := {"cells": 9, "money": money, "ctx": {"nights": 3, "losses": 1, "spent": 6}, "items": items}
	var cards := Live.side_cards(side)
	if cards.is_empty() or cards[0].has("error"):
		return "拼不出：%s" % [cards]
	return _text(cards[0]["lines"]) + _badge_text(cards[0])


static func _live(name: String, tier: int) -> String:
	return _live_side([{"id": _id(name), "tier": tier, "cell": 1}])


static func _plank(name: String) -> String:
	var planks: Variant = IO.load_json("res://data/systems/planks.json")
	for row in planks:
		if row["id"] == name:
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
	for name in ["beilou", "chaowang", "qiancengbing"]:                     # 报告里写成「1」的几件
		var t := _text(Live.single_card({"id": _id(name), "tier": 0}).get("lines", []))
		if RegEx.create_from_string("(up to 1[^0-9.]|pull 1 back|drop a 1 )").search(t + " ") != null:
			out.append("0 %s 单件卡还写成 1：%s" % [name, t])
	var fat := _text(Live.single_card({"id": "gundan", "tier": 0, "belly": 150}).get("lines", []))
	if fat == _text(PhraseT.item_lines("gundan", 0)):
		out.append("0 肚子多五成的滚蛋，单件卡没算进去：%s" % fat)
	if fat.contains("inner") or fat.contains("x1"):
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
	var got := PhraseT.join_on("When it unfreezes", "When it unfreezes")
	return [] if got == "When it unfreezes" else ["2 两个一样的触发并成「%s」" % got]


# ---------- 3：糊一团至多 5 秒，多的落成软泥 ----------

static func goo_cases() -> Array:
	var out: Array = []
	var re := RegEx.create_from_string("slow [^.:]*? for ([0-9]+(?:\\.[0-9])?)s")
	var cat: RefCounted = CatalogT.default_catalog()
	var texts: Array = []
	for id in cat.items:
		for tier in 4:
			texts.append(["%s档%d" % [id, tier], _text(PhraseT.item_lines(id, tier))])
	for name in ["nipen", "nuomituan", "huidou", "nijiang"]:
		for tier in 4:
			texts.append(["%s档%d实" % [name, tier], _live(name, tier)])
	texts.append(["板材糊口泥", _plank("mianban")])
	for pair in texts:
		for m in re.search_all(pair[1]):
			if m.get_string(1).to_float() > 5.0 and true:
				out.append("3 %s 卡上糊住 %s 秒，真打一团至多 5 秒：%s" % [pair[0], m.get_string(1), pair[1]])
	# 泥盆减速减法后不到 5 秒（物品线 12-27），超出变泥巴由上面的全表扫描管
	return out


# ---------- 5：单位 ----------

static func unit_cases() -> Array:
	var out: Array = []
	out.append_array(_both("shuidan", [0, 3], ["skip ahead "], ["all the time"], "5"))
	for name in ["jiacenghu", "shouyaobeng", "wailongtou"]:
		out.append_array(_both(name, [0], [], ["all the time"], "5"))
	out.append_array(_both("youzha", [2, 3], ["0.9s"], ["7764", "7836"], "5"))
	var oil := _static("youzha", 2)                 # 减法后按方块加的挪到 3 级
	if RegEx.create_from_string("up to \\+[0-9]+(\\.[0-9])?s").search(oil) == null:
		out.append("5 大衣夹的「至多」没写杯：%s" % oil)
	out.append_array(_both("wutan", [2], ["if this item saved weight"], [], "5"))   # 卡面第二批：换算率去掉，攒着东西就固定多封几秒
	var jar := _static("wutan", 2)
	if RegEx.create_from_string("\\+[0-9]+(\\.[0-9])?s if this item saved weight").search(jar) == null:
		out.append("5 暖水瓶的「加的至多」没写秒：%s" % jar)
	out.append_array(_both("zhenmu", [0, 3], ["all fight"], ["400s", "40s"], "5"))
	return out


# ---------- 6：给自己、对面那段 ----------

static func sense_cases() -> Array:
	var out: Array = []
	out.append_array(_both("lulu", [2, 3], ["this item skips ahead"], [], "6"))
	out.append_array(_both("huqiangshua", [2, 3], ["this item skips ahead"], [], "6"))
	var cut := _plank("fengban")
	if not cut.contains("the zone across from it"):
		out.append("6 锯短一截动的是对面那段，卡上没写：%s" % cut)
	out.append_array(_both("douyanban", [0], ["both sides need 1 more bucket"], [], "6"))
	var re := RegEx.create_from_string("(ahead|back) s\\b")
	var cat: RefCounted = CatalogT.default_catalog()
	for id in cat.items:
		for tier in 4:
			var t := _text(PhraseT.item_lines(id, tier))
			if re.search(t) != null:
				out.append("6 %s档%d 快进、倒退没写几秒：%s" % [id, tier, t])
	return out


# ---------- 7：头几次不算、越落越轻、不接满就响的不写接满那行 ----------

static func flaw_cases() -> Array:
	var out: Array = []
	# 柴火垛「第一次不生效」、洋葱「越落越轻」减法时去掉了（物品线 12-27），只留泥垫子和刻了空响的套盒
	out.append_array(_both("nidianzi", [0], ["15% lighter each time"], [], "7"))
	var dented := _live_side([{"id": "taohe", "tier": 0, "cell": 1, "dry": 2}])
	if not dented.contains("the first 2 times do nothing"):
		out.append("7 刻了空响的套盒（dry 2），卡上没写：%s" % dented)
	var cured := _live_side([{"id": _id("chaihuoduo"), "tier": 0, "cell": 1, "dry": 0}])
	if cured.contains("the first time does nothing"):
		out.append("7 卸了毛病的柴火垛还写头一次不算：%s" % cured)
	var hold := {"id": "t_hold", "name": "憋着", "cells": 1, "secs": 7, "rain": "hold", "tags": "",
		"abil": [{"on": "full", "do": [{"a": "fall", "shape": "方", "share": 60}]},
			{"on": "front_fall", "do": [{"a": "fall", "shape": "方", "share": 40}]}]}
	var held := _text(PhraseT.def_lines(hold, 0))
	if held.contains("Every 7s"):
		out.append("7 憋着不响的件还写每 7 秒：%s" % held)
	return out


# ---------- 8：分段落写总数、倒别人肚子、放债给对面 ----------

static func split_cases() -> Array:
	var out: Array = []
	out.append_array(_both("doujia", [0], [" total"], [], "8"))
	out.append_array(_both("biandan", [0], [" total"], [], "8"))
	out.append_array(_both("huojie", [2, 3], ["all your items drop all their saved weight as blocks"], [], "8"))   # 减法后左右一起放挪到 3 级
	for tier in [2, 3]:
		var t := _static("huojie", tier)
		if not t.contains("all your items drop all their saved weight as blocks"):   # 三处并成一个主语（统筹 12-27）
			out.append("8 活结档%d 三处放下来没分清是谁的：%s" % [tier, t])
	out.append_array(_both("yihezhongli", [0, 3], ["in their inner zone"], [], "8"))
	out.append_array(_both("liqianxia", [0], ["in their inner zone"], [], "8"))
	return out


# ---------- 10：带容的写法 ----------

static func room_cases() -> Array:
	var out: Array = []
	out.append_array(_both("taohe", [0, 3], ["50% stronger"], [], "10"))
	var bent := _live_side([{"id": "taohe", "tier": 1, "cell": 1, "inner": {"id": "gundan", "tier": 1}, "inner_pct": 100}])
	if bent.contains("50% stronger"):
		out.append("10 力道由弯里弯给定时不该写带容：%s" % bent)
	return out


# ---------- 11：照做的对象随场变，不写折好的力道 ----------

static func copy_cases() -> Array:
	var out: Array = []
	out.append_array(_both("changbingyao", [2, 3], ["at up to "], [], "11"))   # 1 级改成照右边那件（对象不变），3 级才随场变
	var side := _live_side([{"id": _id("changbingyao"), "tier": 2, "cell": 1}, {"id": "gundan", "tier": 0, "cell": 2}])
	if not side.contains("at up to "):
		out.append("11 长柄舀挨着滚蛋，卡上该写至多八成力：%s" % side)
	return out


# ---------- 10 补：卡上出现、词表里有的词，terms 一个不漏 ----------

const LISTED := ["快进", "倒退", "减速", "封住", "加速", "固定", "方块", "圆球", "泥巴", "气泡", "内侧", "外侧", "攒"]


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
			out.append("10 名词解释的「%s」在 %d 张卡的 terms 里一次也没登记" % [k, cards])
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
		for l in PhraseT.item_card(id, maxi(0, st - 1))["says"]:
			var plain := str(l["text"]).trim_suffix(".")
			if text == plain or plain.ends_with(": " + text):
				out.append("5试 %s ★那行照抄了下一档的一条：%s" % [it["name"], text])
		if not Star.star_line(id, st).is_empty():
			out.append("5试 %s 到了★档还单列★那行" % it["name"])
	var want := {"mopan": ["At level 3, "], "poshuipen": [" instead", "their heaviest outer pile"], "fengtiao": ["(was "], "biandan": ["pin "]}
	for name in want:
		var t := str(Star.star_line(_id(name), 0).get("text", ""))
		for w in want[name]:
			if not t.contains(w):
				out.append("5试 %s ★那行该有「%s」：%s" % [name, w, t])
	if n < 100:
		out.append("5试 带★的件才 %d 件，没读到物品表？" % n)
	return out


# ---------- 统筹 12-27 第二遍大白话：十处说法 ----------

const GONE := ["below below", "drop below", "about 1", "clock", "tick", "layer", "shelf space", " a mud", "a 8 ", "a 11 ", "a 18 ", "an 1 "]


static func plain2_cases() -> Array:
	var out: Array = []
	var cat: RefCounted = CatalogT.default_catalog()
	for id in cat.items:
		for tier in 4:
			var t := _text(PhraseT.item_lines(id, tier))
			for w in GONE:
				if t.contains(w):
					out.append("12-27 %s %d级 还有「%s」：%s" % [id, tier + 1, w, t])
					break
	out.append_array(_both("chenggan", [0], ["counts 1 less time for 4s"], [], "12-27"))
	out.append_array(_both("ruanshizi", [0], ["They pick this one first"], [], "12-27"))
	out.append_array(_both("menhu", [0], ["item on the right skips ahead 1.3s"], [], "12-27"))
	out.append_array(_both("douyanban", [0], ["drop a 24 block"], [], "12-27"))
	var stars := 0
	for id in cat.items:
		if _text(PhraseT.item_lines(id, 1)).contains("lands here"):
			stars += 1
	if stars == 0:
		out.append("12-27 没有一件写「……的下一个块会落在这里」")
	return out


# ---------- 统筹 12-27：战斗里「没生效」的原因，八个字以内的大白话 ----------

## 日志里的原因是编号（中文，样本逐字比），给玩家看的在 LogRead.WHY：每个都要有，四五个词说完。
static func miss_cases() -> Array:
	var out: Array = []
	var re := RegEx.create_from_string("(?:miss\\([a-z_.]+, |\"why\": )\"([^\"]+)\"")
	for f in ["b_acts", "b_base", "b_core", "b_parts", "b_water"]:
		var text := FileAccess.get_file_as_string("res://src/rules/%s.gd" % f)
		for m in re.search_all(text):
			var why := LogRead.why_text(m.get_string(1))
			if why == "":
				out.append("没生效的原因没有英文：%s（%s）" % [m.get_string(1), f])
			elif why.length() > 36:
				out.append("没生效的原因太长：%s（%s）" % [why, f])
	return out


# ---------- 统筹 12-27：实算卡（店里单件、架上）不许比成品卡少句子 ----------

## 按金币、晚数、委托、花掉金币变的件，实算卡主句写现在的数，「每有 1 金币……」那句照留（现在 +N）。
static func live_count_cases() -> Array:
	var out: Array = []
	var cat: RefCounted = CatalogT.default_catalog()
	var extra := {"money": 10, "ctx": {"nights": 3, "losses": 2, "spent": 5, "delivered": 2}}
	for id in cat.items:
		if str(id).begins_with("blank"):
			continue
		for tier in 4:
			var want := _count(PhraseT.item_card(id, tier))
			var one := _count(Live.single_card({"id": id, "tier": tier}, extra))
			var side := {"cells": 9, "money": extra["money"], "ctx": extra["ctx"], "items": [{"id": id, "tier": tier, "cell": 1}]}
			var cards := Live.side_cards(side)
			var shelf := _count(cards[0]) if not cards.is_empty() and not cards[0].has("error") else want
			if one < want or shelf < want:
				out.append("实算卡少了句子 %s档%d：成品 %d 句，单件 %d 句，架上 %d 句" % [id, tier, want, one, shelf])
	var t := " ".join(Live.single_card({"id": "jiuzhangben", "tier": 0}, extra).get("says", []).map(func(x): return str(x["text"])))
	if not t.contains("per coin spent today") or not t.contains("now +"):
		out.append("大沙发单件卡没留花钱那句、没写现在加了多少：" + t)
	var z := " ".join(Live.single_card({"id": "jiuzhangben", "tier": 0}, {"money": 0, "ctx": {}}).get("says", []).map(func(x): return str(x["text"])))
	if z.contains("now +"):
		out.append("加成是 0 时不该写括号：" + z)
	return out


static func _count(card: Dictionary) -> int:
	var n := 0
	for x in card.get("says", []):
		n += str(x["text"]).split(". ", false).size()
	return n


# ---------- 第四轮试玩：升一级卡上一定看得见变化 ----------

## 灌出去顶到自己肚量九成（封顶照旧）的几件，数涨不上去，交物品线另给东西；卡上一个数都没有的（把计时进度全部给）另算。
const GROW_KNOWN := []   # 火柴、破木桶、喷壶、椰子、布囊、长嘴壶、海螺 已各加一块随等级涨的方块（物品线）


## 任何物品相邻两级，卡面不许一字不差（秒数、百分比也跟等级涨，2 级 ×1.15、3 级 ×1.3、4 级 ×1.5）。
static func tier_grow_cases() -> Array:
	var out: Array = []
	var cat: RefCounted = CatalogT.default_catalog()
	for id in cat.items:
		if str(id).begins_with("blank"):
			continue
		for tier in 3:
			var a := " ".join(PhraseT.item_card(id, tier).get("says", []).map(func(x): return str(x["text"])))
			var b := " ".join(PhraseT.item_card(id, tier + 1).get("says", []).map(func(x): return str(x["text"])))
			if a == b and not RegEx.create_from_string("[0-9]").search(a) == null and not id in GROW_KNOWN:
				out.append("升级一字不变 %s %d→%d级：%s" % [id, tier + 1, tier + 2, a])
	return out


# ---------- 第四轮试玩：卡头的「每 N 秒」必须在正文里出现 ----------

static func every_cases() -> Array:
	var out: Array = []
	var cat: RefCounted = CatalogT.default_catalog()
	for id in cat.items:
		if str(id).begins_with("blank"):
			continue
		for tier in 4:
			var kinds := {"成品": PhraseT.item_card(id, tier), "对方": PhraseT.item_card(id, tier, true),
				"单件": Live.single_card({"id": id, "tier": tier})}
			var cards := Live.side_cards({"cells": 9, "items": [{"id": id, "tier": tier, "cell": 1}]})
			if not cards.is_empty() and not cards[0].has("error"):
				kinds["架上"] = cards[0]
			for k in kinds:
				var card: Dictionary = kinds[k]
				var every := str(card.get("every", "?"))
				var text := " ".join(card.get("says", []).map(func(x): return str(x["text"])))
				if every == "?" or (every != "" and not text.contains(every)):
					out.append("卡头秒数不在正文里 %s %d级 %s：卡头「%s」：%s" % [id, tier + 1, k, every, text])
	for name in ["changduantui", "chengganzi", "yacaishi"]:
		var e := str(PhraseT.item_card(name, 0).get("every", ""))
		if e == "" or not " ".join(PhraseT.item_card(name, 0)["says"].map(func(x): return str(x["text"]))).begins_with(e):
			out.append("%s 卡头「%s」和正文开头不一致" % [name, e])
	return out
