## 读日志的小工具，给画面、战后页、一局骨架用。只读日志，不碰引擎。
class_name LogRead
extends RefCounted

const CatalogT := preload("res://src/rules/catalog.gd")
const A := preload("res://src/rules/phrase_acts.gd")


## 日志里的「谁」→ {id, name, side, plank, cells, seg}。物品和板材都从「开场」那几条认，
## 不要拿「边:最里格」去拆格号：板材写「0:板1」，拆出来的数是它在阵容里排第几，不是格号。
static func names_of(log: Array, cat: RefCounted = null) -> Dictionary:
	if cat == null:
		cat = CatalogT.default_catalog()
	var out := {}
	for ev in log:
		if int(ev["t"]) > 0:
			break
		if ev["k"] != "开场":
			continue
		var x: Dictionary = ev.get("x", {})
		var id: String = ev["o"]
		var name: String = x.get("name", "")
		if name == "" and cat.items.has(id):
			name = cat.items[id]["name"]
		var s: String = ev["s"]
		out[s] = {"id": id, "name": name if name != "" else id, "side": int(s.substr(0, 1)),
			"plank": int(x.get("cells", 1)) == 0, "cells": int(x.get("cells", 1)), "seg": int(x.get("seg", 0))}
	return out


## 战后每件「落下」多少（试玩三第 18 条）：谁 → {n 它自己落的, goo 记在它名下的糊掉下来的}。
## 卡上写的是 n；糊掉下来的另记一笔，画面写「236，另有糊掉下来 6」。顶到对面的气不算落。
static func falls(log: Array) -> Dictionary:
	var out := {}
	for ev in log:
		if ev["k"] != "落" or str(ev["o"]).ends_with("气"):
			continue
		var who: String = ev["s"]
		if not out.has(who):
			out[who] = {"n": 0, "goo": 0}
		var key := "goo" if ev.get("x", {}).get("how", "") == "糊掉下来" else "n"
		out[who][key] = int(out[who][key]) + int(ev["n"])
	return out


# ---------- 战斗横幅：一次动作一句话（22-english，横幅一行放得下的短句） ----------

const SHAPE_MANY := {"方": "blocks", "圆": "balls", "软": "mud", "气": "bubbles"}
const SEG := ["", "inner", "middle", "outer"]
## 日志里「没成」「到头」的原因是记账用的编号（样本逐字比，不动），给玩家看的时候查这张表。
const WHY := {
	"第一次不生效": "it does nothing the first time",
	"先记着，下次补上": "it's saving this for next time",
	"那一堆已经没了": "that pile is gone",
	"那边没有块": "nothing is there",
	"没有能削的块": "nothing to cut",
	"没有能推的块": "nothing to push",
	"块被固定，推不动": "it's pinned",
	"推到中心，推不动了": "already at the center",
	"没有能变的块": "nothing to turn",
	"没有能固定的块": "nothing to pin",
	"没有能拆的块": "nothing to split",
	"没有能合并的块": "nothing to pull together",
	"别处没有同样的块": "no more of the same kind",
	"被按住，动不了": "that zone can't be pushed",
	"没有能交换的块": "nothing to swap",
	"没有气泡": "no bubbles",
	"跷跷板是平的": "the seesaw is level",
	"装着物品，存不了": "can't save with an item inside",
	"没有能吃的块": "nothing to eat",
	"已经吃饱了": "it's full",
	"没有可选的物品": "no item to pick",
	"没有存的东西": "nothing saved",
	"它还没放过块": "that item hasn't dropped anything",
	"它不能被复制": "that item can't be copied",
	"不能复制复制效果": "can't copy a copy",
	"自己的计时是空的": "its timer is empty",
	"对方计时是空的": "their timer is empty",
	"找不到动手的物品": "that item is gone",
	"正对面没有物品": "nothing is across from it",
	"对方没有物品": "they have no items",
	"没有被减速": "nothing is slowed",
	"没有圆球": "no balls",
	"那边没在装水": "nobody is filling a bucket",
	"装不进水，没装上": "that bucket can't fill right now",
	"多装已到上限": "no more extra water",
	"放的重量是零": "it weighs nothing",
	"那一段被占着": "that zone is taken",
	"被护着，削不动": "it can't be cut",
	"没有能做的事": "nothing to do",
	"被封住了": "it's frozen",
	"里面没有物品": "nothing is inside",
	"没有能搬的块": "nothing to move",
	"水里没有块": "nothing in the water",
	"它现在触发不了": "that item can't trigger now",
	"它刚触发过": "that item just triggered",
	"已经轻到底了": "it can't get any lighter",
	"现在减速不了它": "that item can't be slowed now",
	"刚恢复，减不了速": "it was just slowed",
	"刚解封，封不住": "it was just frozen",
	"已经封住了": "it's already frozen",
	"已经加速了": "it's already sped up",
	"拨到头": "the water can't move any more",
	"加到头": "that's as many buckets as it gets",
	"太快": "it can't go any faster",
	"用完了": "it's used up for this fight",
	"套娃": "that's as deep as it goes",
	"三层": "too many at once",
	"同链": "it already did this",
	"两秒": "it needs 2s between these",
}

static var _say_names: Dictionary = {}
static var _say_log: Array = []


## 「没成」「到头」的原因给玩家看的说法，小写开头、不带句号。
static func why_text(why: String) -> String:
	return str(WHY.get(why, ""))


## 日志第 i 条说成一句话给战斗横幅：「Caramel dropped 63 mud.」「Rug froze Broom for 2s.」
## 不值得说的（水位、压力、连锁记账）返回空串。names 不给就从日志的「开场」认。
static func say(log: Array, i: int, names: Dictionary = {}) -> String:
	if log != _say_log or not names.is_empty():
		_say_log = log
		_say_names = names if not names.is_empty() else names_of(log)
	var ev: Dictionary = log[i]
	var k: String = ev["k"]
	var who: String = str(ev["s"])
	var n: int = int(ev.get("n", 0))
	var o := str(ev.get("o", ""))
	if who == "板":                                   # 板自己的事：气泡漏气、收场（第四轮试玩：看得出好坏）
		return _say_board(ev, k, n, o)
	if k == "声":
		return "%s filled bucket %d." % ["You" if o == "0" else "They", n]
	var actor := _actor(who)
	if actor == "":
		return ""
	match k:
		"落":
			return _say_drop(log, i, who, actor)
		"口", "抽", "灌", "溢", "白流", "加", "揭":
			return _say_item(ev, k, who, actor, n, o)
		"减", "移", "变", "钉":
			return _say_pile(ev, k, actor, n, o)
		"攒":
			if str(ev.get("x", {}).get("how", "")) == "递":
				return "%s gave %d saved weight to %s." % [actor, n, _actor(o)]
			return "%s saved %d weight." % [actor, n]
		"倒":
			return "%s turned all %d it saved into bubbles." % [actor, n] if str(ev.get("x", {}).get("how", "")) == "吐气" \
				else "%s dropped all %d it saved." % [actor, n]
		"潮":
			return "" if n == 0 else "%s made the water rise %ss %s." % [actor, _secs(absi(n)), "sooner" if n > 0 else "later"]
		"断":
			return "%s stopped %s buckets for %ss." % [actor, "your" if o == "0" else "their", _secs(n)]
		"抢":
			return "%s added %s %s of water for %s." % [actor, _secs(n), "bucket" if n == 10 else "buckets", "you" if o == "0" else "them"]
		"臂":
			return "%s made %s count 1 %s time." % [actor, _seg(o), "more" if int(ev.get("x", {}).get("up", 0)) else "less"]
		"没成":
			var why := why_text(str(ev.get("x", {}).get("why", "")))
			var mine := "Your" if _side_of(who) == 0 else "Their"       # 写清是谁的哪件（第四轮试玩）
			return "%s %s: %s." % [mine, actor, why if why != "" else "nothing happened"]
	return ""


static func _say_board(ev: Dictionary, k: String, n: int, o: String) -> String:
	var x: Dictionary = ev.get("x", {})
	if k == "减" and str(x.get("how", "")) == "漏" and n > 0:
		return ("Your bubbles leaked, so you're %d heavier." if o.get_slice("/", 0) == "0" else "Their bubbles leaked, so they're %d heavier.") % n
	if k == "移" and str(x.get("how", "")) == "滚" and n > 0:   # 跷跷板歪了，球自己滚
		return _rolled(o, str(x.get("to", "")), n)
	if k == "离":                                       # 装满的桶不会丢（第四轮试玩）
		var t := "%s bucket left the water and spilled." % ("Your" if o == "0" else "Their")
		return t if n <= 0 else t + (" The full one is safe." if n == 1 else " The %d full ones are safe." % n)
	if k != "完":
		return ""
	var win := "You win!" if n == 0 else "They win."
	match str(x.get("why", "")):
		"雨停":
			if not n in [0, 1]:
				return "The rain stopped. The water is the same, so it's a draw."
			if str(x.get("by", "")) == "重":              # 水一样多，看重量判的
				return "The rain stopped. The water is the same, but %s heavier. %s" % ["you're" if n == 0 else "they're", win]
			return "The rain stopped, and %s more water. %s" % ["you have" if n == 0 else "they have", win]
		"数满":
			return "%s filled all the buckets. %s" % ["You" if n == 0 else "They", win]
		"钉子没崩完":
			return "The nails held. They win."
	return ""


## 「Your balls rolled out, 24 weight.」
static func _rolled(from: String, to: String, n: int) -> String:
	var whose := "Your" if from.get_slice("/", 0) == "0" else "Their"
	if from.get_slice("/", 0) != to.get_slice("/", 0):
		return "%s balls rolled over to %s side, %d weight." % [whose, "your" if to.get_slice("/", 0) == "0" else "their", n]
	return "%s balls rolled %s, %d weight." % [whose, _way(from, to, false), n]


static func _say_drop(log: Array, i: int, who: String, actor: String) -> String:
	var ev: Dictionary = log[i]
	var o := str(ev.get("o", ""))
	var one := A.one_piece(maxi(0, ["方", "圆", "软", "气"].find(o.get_slice("/", 2))), str(int(ev.get("n", 0))))
	var side := int(o.get_slice("/", 0))
	var where := " on %s side" % ("your" if side == 0 else "their")
	if str(ev.get("x", {}).get("how", "")) == "糊掉下来":   # 两种：减速结束掉下来（前一条是「揭」），超出的部分当场落下（第三轮审查 27）
		var j := i - 1                                 # 往前跳过记水位和同一团劈开的另一半
		while j >= 0 and (str(log[j].get("k", "")) == "水" or str(log[j].get("x", {}).get("how", "")) == "糊掉下来"):
			j -= 1
		if j >= 0 and str(log[j].get("k", "")) == "揭":
			return "The slow ended, and %s fell%s." % [one, where]
		return "It can't get any slower, so %s fell%s." % [one, where]
	return "%s dropped %s%s." % [actor, one, where if _side_of(who) >= 0 and side != _side_of(who) else ""]


## 对着物品做的事：减速、封住、快进、加重这些。对象是它自己时写 itself。
static func _say_item(ev: Dictionary, k: String, who: String, actor: String, n: int, o: String) -> String:
	var how := str(ev.get("x", {}).get("how", ""))
	var self_ := o == who
	var target := "itself" if self_ else _actor(o)
	var whose := "its" if self_ else _owner(_actor(o))
	match k:
		"口":
			match how:
				"糊":
					return "%s slowed %s for %ss." % [actor, target, _secs(n)] if n > 0 else "%s can't get any slower. The rest is mud." % _actor(o)
				"盖":
					return "%s froze %s for %ss." % [actor, target, _secs(n)]
				"敞":
					return "%s sped up for %ss." % [actor, _secs(n)] if self_ else "%s sped up %s for %ss." % [actor, target, _secs(n)]
		"抽", "灌":
			var secs := _water(n, o)
			if secs == "0":
				return ""
			if self_:
				return "%s %s %ss." % [actor, "went back" if k == "抽" else "skipped ahead", secs]
			return "%s made %s %s %ss." % [actor, target, "go back" if k == "抽" else "skip ahead", secs]
		"溢":                                          # 快进过头，多的转给外边一件（物品身上不说「水」，统筹 12-27）
			return "" if _water(n, o) == "0" else "%s gave %ss of extra time to %s." % [actor, _water(n, o), target]
		"白流":
			return "" if _water(n, "") == "0" else "%s wasted %ss of extra time." % [actor, _water(n, "")]
		"揭":
			return "%s cleared Slow from %s." % [actor, target] if how == "抹" else ""
		"加":
			match how:
				"下一块":
					return "%s made %s next piece %d heavier." % [actor, whose, n]
				"每一块":
					return "%s made %s later pieces %d heavier." % [actor, whose, n]
				"加快":
					return "%s made %s %d%% faster." % [actor, target, n]
				"捞":
					return "%s pulled %d back from the water." % [actor, n]
				"按住":
					return "%s held %s still for %ss." % [actor, _seg(o), _secs(n)]
				"借座":                                   # 第三轮审查 47：下一个块换位置、放的块变轻
					return "%s next piece lands under %s." % [_cap(whose), actor]
				"百分比":
					return "" if n >= 0 else "%s made %s pieces %d%% lighter." % [actor, whose, -n]
	return ""


## 动板上的块：「Broom pushed 44 of their outer blocks in.」
static func _say_pile(ev: Dictionary, k: String, actor: String, n: int, o: String) -> String:
	var x: Dictionary = ev.get("x", {})
	var how := str(x.get("how", ""))
	var pile := _pile(o)
	if n <= 0:
		return ""
	match k:
		"减":
			match how:
				"敲":
					return "%s cut %d off %s." % [actor, n, pile]
				"推":
					return "%s pushed %d of %s into the water." % [actor, n, pile]
				"吞":
					return "%s ate %d of %s." % [actor, n, pile]
				"戳":
					return "%s popped %d of %s." % [actor, n, pile]
				"裂":
					return "%s split %s. %d fell in the water." % [actor, pile, n]
		"移":
			var verb: String = {"推": "pushed", "吹": "blew", "滚": "rolled", "裂": "split", "并": "pulled", "换": "swapped"}.get(how, "")
			var to := str(x.get("to", ""))
			if verb == "":
				return ""
			return "%s %s %d of %s %s." % [actor, verb, n, pile, _way(o, to, how == "并")]
		"变":
			return "%s turned %d of %s into %s." % [actor, n, pile, SHAPE_MANY.get(str(x.get("to", "")), "blocks")]
		"钉":
			return "%s pinned %d of %s." % [actor, n, pile]
	return ""


## 往哪儿挪：同一边写 in、out，过了中心写到哪边；合并写到哪一段。
static func _way(from: String, to: String, name_zone: bool) -> String:
	if from.get_slice("/", 0) != to.get_slice("/", 0):
		return "over to %s side" % ("your" if to.get_slice("/", 0) == "0" else "their")
	if name_zone:
		return "into %s" % _seg(to)
	return "in" if int(to.get_slice("/", 1)) < int(from.get_slice("/", 1)) else "out"


static func _actor(ref: String) -> String:
	if ref == "钱":
		return "Leftover coins"
	if _say_names.has(ref):
		return str(_say_names[ref]["name"])
	return ""


## 「Broom's」；名字本来就以 s 结尾的只加撇号：「Marbles'」。
static func _owner(name: String) -> String:
	return name + ("'" if name.ends_with("s") else "'s")


static func _cap(t: String) -> String:
	return t.substr(0, 1).to_upper() + t.substr(1)


static func _side_of(ref: String) -> int:
	return int(ref.substr(0, 1)) if ref.length() > 1 and ref[1] == ":" else -1


## 块堆「0/1/方」→「your inner blocks」。
static func _pile(ref: String) -> String:
	if ref.count("/") < 2:
		return _seg(ref)
	return "%s %s %s" % ["your" if ref.get_slice("/", 0) == "0" else "their", SEG[int(ref.get_slice("/", 1))],
		SHAPE_MANY.get(ref.get_slice("/", 2), "pieces")]


## 段「0/2」→「your middle zone」。
static func _seg(ref: String) -> String:
	return "%s %s zone" % ["your" if ref.get_slice("/", 0) == "0" else "their", SEG[clampi(int(ref.get_slice("/", 1)), 0, 3)]]


static func _secs(ticks: int) -> String:
	return str(ticks / 10) if ticks % 10 == 0 else "%d.%d" % [ticks / 10, ticks % 10]


## 水（滴）按那件物品的格数折成秒。
static func _water(drops: int, ref: String) -> String:
	var cells: int = int(_say_names.get(ref, {}).get("cells", 1))
	var t := drops / (100 * maxi(1, cells))
	return _secs(t)
