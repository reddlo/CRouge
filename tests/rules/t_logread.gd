## 读日志：板材报得出自己的名字、被板材引动的事记在板材头上；转折点挑得出压力差变化最大的几下。
extends RefCounted

const Battle_ := preload("res://src/rules/battle.gd")
const LR := preload("res://src/rules/log_read.gd")

const PLANK := {"id": "t_zhuangban", "name": "撞板", "cells": 1, "secs": 6, "rain": "none", "tags": "",
	"abil": [{"on": "start", "do": [{"a": "fall", "shape": "方", "share": 100}]},
		{"on": "tick2", "do": [{"a": "push", "pile": {"side": "opp"}, "dir": "out", "share": 100}]}]}


static func run() -> bool:
	var ok := true
	var me := {"cells": 9, "items": [{"id": "gundan", "tier": 1, "cell": 1}, {"id": "yacangshi", "tier": 1, "cell": 7}],
		"planks": [{"id": "t_zhuangban", "seg": 1, "tier": 1, "def": PLANK}]}
	var foe := {"cells": 9, "items": [{"id": "shiniezi", "tier": 1, "cell": 4}, {"id": "langtou", "tier": 1, "cell": 1}]}
	var r := Battle_.run(me, foe, {"line": 450, "log": true})
	var names := LR.names_of(r["log"])
	if not names.has("0:板1") or names["0:板1"]["name"] != "撞板" or not names["0:板1"]["plank"]:
		print("  板材的名字没认出来：%s" % [names.get("0:板1")])
		ok = false
	var by_plank := 0
	for ev in r["log"]:
		if ev["s"] == "0:板1" and ev["k"] in ["应", "落", "移", "减"]:
			by_plank += 1
		if ev["k"] == "应" and ev["s"] != "0:板1" and ev.get("x", {}).get("on", "") == "tick2" and str(ev["s"]).begins_with("0:"):
			print("  板材引动的事记到了别人头上：%s" % [ev])
			ok = false
	if by_plank < 2:
		print("  板材动过的事日志里找不到（%d 条）" % by_plank)
		ok = false
	ok = _retire_water() and ok
	ok = _what_if() and ok
	ok = _turn_main() and ok
	ok = _same_tick_order() and ok
	ok = _goo_falls() and ok
	ok = _say_cases() and ok
	var turns := LR.turning_points(r["log"], 3)
	if turns.size() != 3:
		print("  转折点不够三个：%s" % [turns])
		ok = false
	for tp in turns:
		if tp["name"] == "" or tp["delta"] == 0:
			print("  转折点缺东西：%s" % [tp])
			ok = false
	if r.get("calls_need", []) != [3, 3]:
		print("  结果里没有数满几瓢：%s" % [r.get("calls_need")])
		ok = false
	print("  板材日志 %d 条，转折点：%s" % [by_plank, ", ".join(turns.map(func(tp): return "%.1f秒 %s %s %+d" % [tp["sec"], tp["name"], tp["k"], tp["delta"]]))])
	return ok


## 审查 8：用完了以后补一条「水」，rate=0，画面不再把水位画满。
static func _retire_water() -> bool:
	var def := {"id": "once", "name": "一次", "cells": 1, "secs": 2,
		"abil": [{"on": "full", "max": 1, "do": [{"a": "fall", "shape": "方", "v": 5}]}]}
	var r := Battle_.run({"cells": 9, "items": [{"id": "once", "cell": 1, "def": def}]}, {"cells": 9, "items": []},
		{"line": 4000, "log": true})
	var after := false
	for ev in r["log"]:
		if ev["k"] == "到头" and ev.get("x", {}).get("why", "") == "用完了":
			after = true
		elif after and ev["k"] == "水" and ev["s"] == "0:1":
			if int(ev["x"]["rate"]) == 0:
				return true
	print("  用完了以后没有 rate=0 的「水」")
	return false


## 审查 9：同一下里先落小的、再出大的，转折点要报大的那条，组首序号另给。
static func _turn_main() -> bool:
	var log := [
		{"i": 0, "t": 0, "k": "落", "s": "0:1", "c": -1, "o": "0/3/圆", "n": 300, "ch": 1, "lv": 1, "d": 900},
		{"i": 1, "t": 40, "k": "减", "s": "板", "c": -1, "o": "0/1/气", "n": 3, "ch": 5, "lv": 1, "d": 897, "x": {"how": "漏"}},
		{"i": 2, "t": 40, "k": "减", "s": "板", "c": -1, "o": "0/3/圆", "n": 300, "ch": 5, "lv": 1, "d": 0, "x": {"how": "滚"}}]
	var tp: Array = LR.turning_points(log, 2).filter(func(x): return x["t"] == 40)
	var good: bool = tp.size() == 1 and tp[0]["how"] == "滚" and tp[0]["i"] == 1 and tp[0]["main_i"] == 2 and tp[0]["delta"] == -900
	if not good:
		print("  转折点没报大的那条：%s" % [tp])
	return good


## 试玩二第 19 条：拿掉一件，早几秒、晚几秒、输赢翻不翻；没差别就不说。
static func _what_if() -> bool:
	var WI := preload("res://src/rules/what_if.gd")
	var dummy := {"id": "kong", "name": "空壳", "cells": 1, "secs": 5, "rain": "none", "abil": []}
	var me := {"cells": 9, "items": [{"id": "gundan", "tier": 1, "cell": 1}, {"id": "kong", "cell": 2, "def": dummy},
		{"id": "yacangshi", "tier": 2, "cell": 7}]}
	var foe := {"cells": 9, "items": [{"id": "shiniezi", "tier": 1, "cell": 4}]}
	var opts := {"line": 450}
	var big := WI.without(me, foe, opts, 0, 7)
	var none := WI.without(me, foe, opts, 0, 2)
	var ok: bool = big["name"] == "压舱石" and not big["same"] and big["words"] != "" and none["same"] and none["words"] == ""
	print("  拿掉压舱石：%s（%+.1f 秒，翻了 %s）；拿掉空壳：%s" % [big["words"], big["dsec"], big["flip"], "不提" if none["words"] == "" else none["words"]])
	return ok



## 同一拍里的几个转折，按日志先后排（试玩三第 19 条）：先发生的小转折排在后发生的大转折前面。
static func _same_tick_order() -> bool:
	var log := [
		{"i": 0, "t": 0, "k": "开场", "s": "0:1", "c": -1, "o": "gundan", "n": 1, "x": {"cells": 1}},
		{"i": 1, "t": 50, "k": "落", "s": "0:1", "c": -1, "o": "0/1/方", "n": 10, "d": 10},
		{"i": 2, "t": 50, "k": "落", "s": "1:1", "c": -1, "o": "1/1/方", "n": 100, "d": -90},
		{"i": 3, "t": 50, "k": "落", "s": "0:2", "c": -1, "o": "0/1/方", "n": 40, "d": -50},
	]
	var got: Array = LR.turning_points(log, 3).map(func(tp): return int(tp["i"]))
	if got != [1, 2, 3]:
		print("  同一拍的转折没按日志先后排：%s" % [got])
		return false
	return true


## 战后「落下」：糊掉下来的另记一笔（试玩三第 18 条）。泥盆一下糊 8 秒，多的 3 秒落成软泥 15，记在 goo 里，不进 n。
static func _goo_falls() -> bool:
	var pen := {"id": "t_nipen", "name": "泥盆", "cells": 1, "secs": 2,
		"abil": [{"on": "full", "do": [{"a": "goo", "who": "opp_fast1", "v": 80}, {"a": "fall", "shape": "方", "v": 7}]}]}
	var me := {"cells": 9, "items": [{"id": "t_nipen", "tier": 0, "cell": 1, "def": pen}]}
	var foe := {"cells": 9, "items": [{"id": "gundan", "tier": 0, "cell": 1}]}
	var r := Battle_.run(me, foe, {"line": 100000, "log": true, "end_tick": 25})
	var got: Dictionary = LR.falls(r["log"]).get("0:1", {})
	if int(got.get("n", -1)) != 7 or int(got.get("goo", -1)) != 15:
		print("  落下没把糊掉下来的另记：%s" % [got])
		return false
	return true


## 战斗横幅：日志里一次动作出一句整句（主人 12-26 意见，15-plain-text），界面直接显示。
static func _say_cases() -> bool:
	var box := {"id": "t_box", "name": "方盒", "cells": 1, "secs": 2, "abil": [{"on": "full", "do": [{"a": "fall", "shape": "方", "v": 9}]}]}
	var lid := {"id": "t_lid", "name": "盖板", "cells": 1, "secs": 2, "abil": [{"on": "full", "do": [{"a": "lid", "who": "front", "v": 20}]}]}
	var me := {"cells": 9, "items": [{"id": "t_box", "tier": 0, "cell": 1, "def": box}]}
	var foe := {"cells": 9, "items": [{"id": "t_lid", "tier": 0, "cell": 1, "def": lid}]}
	var r := Battle_.run(me, foe, {"line": 100000, "log": true, "end_tick": 60})
	var said := {}
	var names := LR.names_of(r["log"])                 # 现拼的件日志里没名字，按阵容补上
	names["0:1"]["name"] = "方盒"
	names["1:1"]["name"] = "盖板"
	for i in r["log"].size():
		var t := LR.say(r["log"], i, names)
		if t != "":
			said[t] = true
	var ok := true
	for want in ["方盒：放了一个重 9 的方块", "方盒：被盖板封住 2 秒"]:
		if not said.has(want):
			print("  横幅句子里没有「%s」：%s" % [want, said.keys()])
			ok = false
	return ok
