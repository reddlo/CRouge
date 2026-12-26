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


## 战后的转折点：压力差变化最大的几下。同一拍、同一个动手的、同一个起因算一下。
## 返回按时间排好的 [{t, sec, who, name, k, how, from, to, delta, head, head_name, i, main_i}]：
## k、how 取这一下里压力差变化最大的那条事件（main_i），重放从组首（i）开始。
## who 是动手的（物品、板材，或「板」「钱」），head 是这条连锁最早是谁响的；from/to 是压力差（我减对面）前后。
static func turning_points(log: Array, top: int = 3, cat: RefCounted = null) -> Array:
	var names := names_of(log, cat)
	var groups: Array = []
	var last_d := 0
	var cur: Dictionary = {}
	for ev in log:
		if not ev.has("d"):
			continue
		var d: int = int(ev["d"])
		var key := "%s|%s|%s" % [ev["t"], ev["s"], ev["c"]]
		if cur.is_empty() or cur["key"] != key:
			cur = {"key": key, "t": int(ev["t"]), "who": ev["s"], "k": ev["k"], "i": int(ev["i"]), "main_i": int(ev["i"]),
				"best": -1, "how": ev.get("x", {}).get("how", ""), "from": last_d, "to": d, "c": int(ev["c"])}
			groups.append(cur)
		var step := absi(d - last_d)
		if step > int(cur["best"]):                # 这一下里变化最大的那条事件当主因
			cur["best"] = step
			cur["main_i"] = int(ev["i"])
			cur["k"] = ev["k"]
			cur["how"] = ev.get("x", {}).get("how", "")
		cur["to"] = d
		last_d = d
	groups.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var da: int = absi(a["to"] - a["from"])
		var db: int = absi(b["to"] - b["from"])
		return da > db if da != db else a["t"] < b["t"])
	var out: Array = []
	for g in groups.slice(0, top):
		var head := _head(log, int(g["c"]))
		out.append({"t": g["t"], "sec": g["t"] / 10.0, "who": g["who"], "name": _name(names, g["who"]),
			"k": g["k"], "how": g["how"], "from": g["from"], "to": g["to"], "delta": g["to"] - g["from"],
			"head": head, "head_name": _name(names, head), "i": g["i"], "main_i": g["main_i"]})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:   # 同一拍按日志先后（试玩三第 19 条）
		return a["t"] < b["t"] if a["t"] != b["t"] else a["i"] < b["i"])
	return out


## 顺着起因找到这条连锁的头（谁响了、谁应了）。
static func _head(log: Array, c: int) -> String:
	var who := ""
	var guard := 0
	while c >= 0 and c < log.size() and guard < 64:
		var ev: Dictionary = log[c]
		if ev["k"] in ["响", "应"]:
			who = ev["s"]
		c = int(ev["c"])
		guard += 1
	return who


static func _name(names: Dictionary, who: String) -> String:
	if names.has(who):
		return names[who]["name"]
	return {"板": "板子", "钱": "剩余金币", "水面": "水面", "垫子": "垫子", "": ""}.get(who, who)


# ---------- 战斗横幅：一次动作一句话（15-plain-text） ----------

const SHAPE_ONE := {"方": "一个重 %d 的方块", "圆": "一个重 %d 的圆球", "软": "一团重 %d 的泥巴", "气": "一个减重 %d 的气泡"}
const SHAPE_NAME := {"方": "方块", "圆": "圆球", "软": "泥巴", "气": "气泡"}
const SEG := ["", "内侧", "中间", "外侧"]

static var _say_names: Dictionary = {}
static var _say_log: Array = []


## 日志第 i 条说成一句话给战斗横幅：「胶泥：放了一团重 63 的泥巴」「木盾：被封住 2 秒」。
## 不值得说的（水位、压力、连锁记账）返回空串。names 不给就从日志的「开场」认。
static func say(log: Array, i: int, names: Dictionary = {}) -> String:
	if log != _say_log or not names.is_empty():
		_say_log = log
		_say_names = names if not names.is_empty() else names_of(log)
	var ev: Dictionary = log[i]
	var k: String = ev["k"]
	var who: String = str(ev["s"])
	var actor := _actor(who)
	if actor == "":
		return ""
	var x: Dictionary = ev.get("x", {})
	var how: String = str(x.get("how", ""))
	var n: int = int(ev.get("n", 0))
	var o := str(ev.get("o", ""))
	match k:
		"落":
			var sh := o.get_slice("/", 2)
			var one: String = SHAPE_ONE.get(sh, "%d 重量") % n
			if how == "糊掉下来":
				return "%s：减速超出的部分变成泥巴，放了%s" % [actor, one]
			var side := int(o.get_slice("/", 0))
			if _side_of(who) >= 0 and side != _side_of(who):
				return "%s：在%s放了%s" % [actor, "我方" if side == 0 else "对方", one]
			return "%s：放了%s" % [actor, one]
		"口":
			var target := _actor(o)
			var secs := "%s 秒" % _secs(n)
			match how:
				"糊":
					return "%s：被%s减速 %s" % [target, actor, secs] if n > 0 else "%s：已经减速到头，多出的变成泥巴" % target
				"盖":
					return "%s：被%s封住 %s" % [target, actor, secs]
				"敞":
					return "%s：被%s加速 %s" % [target, actor, secs]
		"减":
			var verb: String = {"敲": "削掉了%s %d 重量", "推": "把%s推进了水里（%d 重量）", "吞": "吃掉了%s %d 重量",
				"戳": "戳破了%s（%d）", "裂": "拆开了%s，%d 重量掉进水里"}.get(how, "")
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
				return "%s：把存的 %d 重量给了%s" % [actor, n, _actor(o)]
			return "%s：存起来 %d 重量" % [actor, n]
		"倒":
			return "%s：把存的变成气泡" % actor if how == "吐气" else "%s：把存的 %d 重量放了下来" % [actor, n]
		"抽":
			return "" if _water(n, o) == "0" else "%s：让%s倒退 %s 秒" % [actor, _who(o, who), _water(n, o)]
		"灌":
			return "" if _water(n, o) == "0" else "%s：让%s快进 %s 秒" % [actor, _who(o, who), _water(n, o)]
		"加":
			match how:
				"下一块":
					return "%s：让%s下一个块重量 +%d" % [actor, _who(o, who), n]
				"每一块":
					return "%s：让%s以后的块重量 +%d" % [actor, _who(o, who), n]
				"加快":
					return "%s：让%s整场速度 +%d%%" % [actor, _who(o, who), n]
				"捞":
					return "%s：从水里捞回 %d 重量" % [actor, n]
				"按住":
					return "%s：让%s的块 %s 秒内推不走" % [actor, _seg(o), _secs(n)]
		"断":
			return "%s：让%s洒掉 %s 桶水" % [actor, "我方" if o == "0" else "对方", _secs(n)]
		"抢":
			return "%s：%s多装 %s 桶水" % [actor, "我方" if o == "0" else "对方", _secs(n)]
		"臂":
			return "%s：把%s当成更靠%s计算" % [actor, _seg(o), "外" if int(x.get("up", 0)) else "内"]
		"揭":
			if how == "抹":
				return "%s：清掉了%s的减速" % [actor, _actor(o)]
		"没成":
			var why := str(x.get("why", ""))
			return "%s：这次什么也没做" % actor if why in ["", "没成"] else "%s：这次没做成（%s）" % [actor, why]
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
