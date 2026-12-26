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
	return {"板": "板子", "钱": "没花的钱", "水面": "水面", "垫子": "垫子", "": ""}.get(who, who)
