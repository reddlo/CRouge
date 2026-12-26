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
	var turns := LR.turning_points(r["log"], 3)
	if turns.size() != 3:
		print("  转折点不够三个：%s" % [turns])
		ok = false
	for tp in turns:
		if tp["name"] == "" or tp["delta"] == 0:
			print("  转折点缺东西：%s" % [tp])
			ok = false
	if r.get("calls_need", []) != [3, 3]:
		print("  结果里没有数满几格：%s" % [r.get("calls_need")])
		ok = false
	print("  板材日志 %d 条，转折点：%s" % [by_plank, ", ".join(turns.map(func(tp): return "%.1f秒 %s %s %+d" % [tp["sec"], tp["name"], tp["k"], tp["delta"]]))])
	return ok
