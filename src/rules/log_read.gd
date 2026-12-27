## 读日志的小工具，给画面、战后页、一局骨架用。只读日志，不碰引擎。
class_name LogRead
extends RefCounted

const CatalogT := preload("res://src/rules/catalog.gd")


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


# ---------- 战斗横幅：一次动作一句话（15-plain-text） ----------

const SHAPE_ONE := {"方": "一个重 %d 的方块", "圆": "一个重 %d 的圆球", "软": "一团重 %d 的泥巴", "气": "一个减重 %d 的气泡"}
const SHAPE_NAME := {"方": "方块", "圆": "圆球", "软": "泥巴", "气": "气泡"}
const SEG := ["", "内侧", "中间", "外侧"]

static var _say_names: Dictionary = {}
static var _say_log: Array = []


## 日志第 i 条说成一句话给战斗横幅：「太妃糖：放了一团重 63 的泥巴」「木盾：被封住 2 秒」。
## 不值得说的（水位、压力、连锁记账）返回空串。names 不给就从日志的「开场」认。
static func say(log: Array, i: int, names: Dictionary = {}) -> String:
	if log != _say_log or not names.is_empty():
		_say_log = log
		_say_names = names if not names.is_empty() else names_of(log)
	var ev: Dictionary = log[i]
	var k: String = ev["k"]
	var who: String = str(ev["s"])
	var x: Dictionary = ev.get("x", {})
	var how: String = str(x.get("how", ""))
	var n: int = int(ev.get("n", 0))
	var o := str(ev.get("o", ""))
	if who == "板":                                   # 板自己的事：气泡漏气、收场（第四轮试玩：看得出好坏）
		if k == "减" and how == "漏" and n > 0:
			var bs := "我方" if o.get_slice("/", 0) == "0" else "对方"
			return "%s下面的气泡漏掉 %d，%s又重了 %d" % [bs, n, bs, n]
		if k == "离":                                   # 装满的桶不会丢（第四轮试玩）
			var ws := "我方" if o == "0" else "对方"
			return "%s的桶离开水面，没满的那一截洒了" % ws + ("，装满的 %d 桶还在" % n if n > 0 else "")
		if k == "完":
			var w := "我方" if n == 0 else ("对方" if n == 1 else "")
			match str(x.get("why", "")):
				"雨停":
					if w == "":
						return "雨停了，两边水一样多，平局"
					if str(x.get("by", "")) == "重":              # 水一样多，看重量判的
						return "雨停了，水一样多，%s更重，%s胜利" % [w, w]
					return "雨停了，%s水更多，%s胜利" % [w, w]
				"数满":
					return "%s装满了桶，%s胜利" % [w, w]
				"钉子没崩完":
					return "钉子没崩完，对方胜利"
		return ""
	var actor := _actor(who)
	if actor == "":
		return ""
	match k:
		"落":
			var sh := o.get_slice("/", 2)
			var one: String = SHAPE_ONE.get(sh, "%d 重量") % n
			if how == "糊掉下来":                        # 两种：减速结束掉下来（前一条是「揭」），超出的部分当场落下（第三轮审查 27）
				var where_side := "我方" if int(o.get_slice("/", 0)) == 0 else "对方"
				var j := i - 1                             # 往前跳过记水位和同一团劈开的另一半
				while j >= 0 and (str(log[j].get("k", "")) == "水" or str(log[j].get("x", {}).get("how", "")) == "糊掉下来"):
					j -= 1
				var ended := j >= 0 and str(log[j].get("k", "")) == "揭"
				if ended:
					return "%s：减速结束，在%s放了%s" % [actor, where_side, one]
				return "%s：减速加不上去了，多出来的变成%s，落在%s" % [actor, one, where_side]
			var side := int(o.get_slice("/", 0))
			if _side_of(who) >= 0 and side != _side_of(who):
				return "%s：在%s放了%s" % [actor, "我方" if side == 0 else "对方", one]
			return "%s：放了%s" % [actor, one]
		"口":
			var target := _actor(o)
			var secs := "%s 秒" % _secs(n)
			match how:
				"糊":
					return "%s：被%s减速 %s" % [target, actor, secs] if n > 0 else "%s：减速已到上限，多出的变成泥巴" % target
				"盖":
					return "%s：被%s封住 %s" % [target, actor, secs]
				"敞":
					return "%s：被%s加速 %s" % [target, actor, secs]
		"减":
			var verb: String = {"敲": "削掉了%s %d 重量", "推": "把%s推得掉水了（%d 重量）", "吞": "吃掉了%s %d 重量",
				"戳": "戳破了%s，共 %d 重量", "裂": "拆开了%s，%d 重量掉水"}.get(how, "")
			return "" if verb == "" else "%s：%s" % [actor, verb % [_pile(o), n]]
		"移":
			var to := str(x.get("to", ""))
			match how:
				"推", "吹", "滚", "裂", "并", "换":
					var w: String = {"推": "推到", "吹": "吹到", "滚": "滚到", "裂": "拆开一半到", "并": "合并到", "换": "换到"}[how]
					return "%s：把%s%s%s（%d 重量）" % [actor, _pile(o), w, _seg(to), n]
		"变":
			return "%s：把%s变成了%s（%d 重量）" % [actor, _pile(o), SHAPE_NAME.get(str(x.get("to", "")), ""), n]
		"钉":
			return "%s：固定了%s %d 重量" % [actor, _pile(o), n]
		"攒":
			if how == "递":
				return "%s：把攒的 %d 重量给了%s" % [actor, n, _actor(o)]
			return "%s：攒 %d 重量" % [actor, n]
		"倒":
			return "%s：把攒的变成气泡" % actor if how == "吐气" else "%s：把攒的 %d 重量放了下来" % [actor, n]
		"抽":
			return "" if _water(n, o) == "0" else "%s：%s倒退 %s 秒" % [actor, _who(o, who), _water(n, o)]
		"灌":
			return "" if _water(n, o) == "0" else "%s：%s快进 %s 秒" % [actor, _who(o, who), _water(n, o)]
		"溢":                                          # 快进过头，多的转给外边一件（物品身上不说「水」，统筹 12-27）
			return "" if _water(n, o) == "0" else "%s：快进过头，多的 %s 秒转给了%s" % [actor, _water(n, o), _actor(o)]
		"白流":
			return "" if _water(n, "") == "0" else "%s：快进过头，%s 秒白白浪费" % [actor, _water(n, "")]
		"加":
			match how:
				"下一块":
					return "%s：%s下一个块重量 +%d" % [actor, _who(o, who), n]
				"每一块":
					return "%s：%s以后的块重量 +%d" % [actor, _who(o, who), n]
				"加快":
					return "%s：%s整场速度 +%d%%" % [actor, _who(o, who), n]
				"捞":
					return "%s：从水里捞回 %d 重量" % [actor, n]
				"按住":
					return "%s：%s的块 %s 秒内推不走" % [actor, _seg(o), _secs(n)]
				"借座":                                   # 第三轮审查 47：下一个块换位置、放的块变轻
					return "%s：%s的下一个块落到它这里" % [actor, _who(o, who)]
				"百分比":
					return "" if n >= 0 else "%s：%s这场放的块轻 %d%%" % [actor, _who(o, who), -n]
		"潮":
			return "" if n == 0 else "%s：水位%s %s 秒上涨" % [actor, "提前" if n > 0 else "推迟", _secs(absi(n))]
		"断":
			return "%s：让%s %s 秒装不进水" % [actor, "我方" if o == "0" else "对方", _secs(n)]
		"抢":
			return "%s：%s多装 %s 桶水" % [actor, "我方" if o == "0" else "对方", _secs(n)]
		"臂":
			return "%s：%s倍数 %s" % [actor, _seg(o), "+1" if int(x.get("up", 0)) else "-1"]
		"揭":
			if how == "抹":
				return "%s：清掉了%s的减速" % [actor, _actor(o)]
		"没成":
			var why := str(x.get("why", ""))
			var mine := "我方" if _side_of(who) == 0 else "对方"       # 写清是谁的哪件（第四轮试玩）
			return "%s的%s：这次没成" % [mine, actor] if why == "" else "%s的%s：没成，%s" % [mine, actor, why]
	return ""


static func _actor(ref: String) -> String:
	if ref == "钱":
		return "剩余金币"
	if _say_names.has(ref):
		return str(_say_names[ref]["name"])
	return ""


## 对象是它自己时写「自己」。
static func _who(ref: String, actor_ref: String) -> String:
	return "自己" if ref == actor_ref else _actor(ref)


static func _side_of(ref: String) -> int:
	return int(ref.substr(0, 1)) if ref.length() > 1 and ref[1] == ":" else -1


## 块堆「0/1/方」→「我方内侧的方块」。
static func _pile(ref: String) -> String:
	if ref.count("/") < 2:
		return _seg(ref)
	return "%s%s的%s" % ["我方" if ref.get_slice("/", 0) == "0" else "对方", SEG[int(ref.get_slice("/", 1))],
		SHAPE_NAME.get(ref.get_slice("/", 2), "块")]


## 段「0/2」→「我方中间」。
static func _seg(ref: String) -> String:
	return "%s%s" % ["我方" if ref.get_slice("/", 0) == "0" else "对方", SEG[clampi(int(ref.get_slice("/", 1)), 0, 3)]]


static func _secs(ticks: int) -> String:
	return str(ticks / 10) if ticks % 10 == 0 else "%d.%d" % [ticks / 10, ticks % 10]


## 水（滴）按那件物品的格数折成秒。
static func _water(drops: int, ref: String) -> String:
	var cells: int = int(_say_names.get(ref, {}).get("cells", 1))
	var t := drops / (100 * maxi(1, cells))
	return _secs(t)
