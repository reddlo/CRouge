## 读日志：板材报得出自己的名字、被板材引动的事记在板材头上；战后落下、横幅句子。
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
	ok = _goo_falls() and ok
	ok = _say_cases() and ok
	ok = _say_real() and ok
	if r.get("calls_need", []) != [3, 3]:
		print("  结果里没有数满几瓢：%s" % [r.get("calls_need")])
		ok = false
	print("  板材日志 %d 条" % by_plank)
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
	names["0:1"]["name"] = "Box"
	names["1:1"]["name"] = "Lid"
	for i in r["log"].size():
		var t := LR.say(r["log"], i, names)
		if t != "":
			said[t] = true
	var ok := true
	for want in ["Box dropped a 9 block.", "Lid froze Box for 2s."]:
		if not said.has(want):
			print("  横幅句子里没有「%s」：%s" % [want, said.keys()])
			ok = false
	return ok


## 真打几场，横幅的每一句都不许有中文、没换的占位、句尾要有标点；日志里出现过的「没成」原因都要有英文。
static func _say_real() -> bool:
	var bad := {}
	var cjk := RegEx.create_from_string("[\\x{3000}-\\x{9fff}\\x{ff00}-\\x{ffef}%{]")
	for path in ["day1-0", "day2-1", "day3-0", "day5-1", "day8-0", "day8-1", "nails", "strong5", "strong8"]:
		var log: Array = preload("res://src/rules/data_io.gd").load_json("res://tests/fixtures/battles/%s.json" % path)["log"]
		for i in log.size():
			var t := LR.say(log, i, {} if i else LR.names_of(log))
			if t != "" and (cjk.search(t.replace("% faster", "").replace("% lighter", "")) != null or not t.right(1) in [".", "!"]):
				bad[t] = true
			var why := str(log[i].get("x", {}).get("why", ""))
			if log[i]["k"] in ["没成", "到头"] and LR.why_text(why) == "":
				bad["没有英文的原因：" + why] = true
	for t in bad.keys().slice(0, 10):
		print("  横幅：" + t)
	return bad.is_empty()
