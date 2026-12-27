## 阵容有错要当场说清楚，不开打；输入不许被改。
extends RefCounted

const Battle_ := preload("res://src/rules/battle.gd")

const CASES := [
	["重叠", {"cells": 5, "items": [{"id": "shiniezi", "cell": 1}, {"id": "gundan", "cell": 2}]}, "同时放了"],
	["越界", {"cells": 5, "items": [{"id": "shiniezi", "cell": 4}]}, "超出了"],
	["没有这件", {"cells": 5, "items": [{"id": "meiyou", "cell": 1}]}, "没有 meiyou"],
	["套不进", {"cells": 5, "items": [{"id": "gundan", "cell": 1, "inner": {"id": "niwanzi"}}]}, "套不进去"],
	["def 坏了", {"cells": 5, "items": [{"id": "x", "cell": 1, "def": {"id": "x", "name": "坏", "cells": 1, "secs": 5,
		"abil": [{"on": "full", "do": [{"a": "feixing"}]}]}}]}, "不认识的动作"],
	["落点写错（审查 3）", {"cells": 5, "items": [{"id": "x", "cell": 1, "def": {"id": "x", "name": "坏", "cells": 1, "secs": 5,
		"abil": [{"on": "full", "do": [{"a": "fall", "shape": "方", "seg": "heavy", "v": 5}]}]}}]}, "seg 不认识 heavy"],
	["动作里多了不认识的键", {"cells": 5, "items": [{"id": "x", "cell": 1, "def": {"id": "x", "name": "坏", "cells": 1, "secs": 5,
		"abil": [{"on": "full", "do": [{"a": "fall", "shape": "方", "v": 5, "seat": 1}]}]}}]}, "不认识的键 seat"],
	["mod 第几次超出（审查 1）", {"cells": 5, "items": [{"id": "x", "cell": 1, "def": {"id": "x", "name": "坏", "cells": 1, "secs": 5,
		"abil": [{"on": "full", "mod": [3, 4], "do": [{"a": "fall", "shape": "方", "v": 5}]}]}}]}, "mod"],
	["板材接雨", {"cells": 5, "items": [], "planks": [{"id": "gundan", "seg": 1}]}, "不计时"],
	["板材段号", {"cells": 5, "items": [], "planks": [{"id": "luojingshi", "seg": 4}]}, "seg"],
]


static func run() -> bool:
	var ok := true
	for c in CASES:
		var side: Dictionary = c[1]
		var before := side.duplicate(true)
		var r := Battle_.run(side, {"cells": 5, "items": []}, {"line": 180})
		var err: String = r.get("error", "")
		var good := err.contains(c[2]) and side == before
		print("  %s：%s" % [c[0], err if good else "没报对（%s）" % err])
		ok = ok and good
	var plain := {"cells": 5, "items": [{"id": "gundan", "cell": 1, "tier": 1}]}
	var snap := plain.duplicate(true)
	Battle_.run(plain, plain, {"line": 180, "log": true})
	if plain != snap:
		print("  正常的阵容被改了")
		ok = false
	ok = _side_ticks() and ok
	return ok


## 第 19 节：call_ticks 写在一边，只管这边沾水时一声几拍，盖过整场的。
static func _side_ticks() -> bool:
	var stone := {"cells": 9, "items": [{"id": "yacangshi", "cell": 7, "start_water": "full"}]}
	var empty := {"cells": 9, "items": []}
	var me8 := stone.duplicate(true)
	me8["call_ticks"] = 8
	var foe8 := empty.duplicate(true)
	foe8["call_ticks"] = 8
	var got := [Battle_.run(stone, empty, {"line": 120})["ticks"], Battle_.run(me8, empty, {"line": 120})["ticks"],
		Battle_.run(stone, foe8, {"line": 120})["ticks"], Battle_.run(me8, empty, {"line": 120, "call_ticks": 12})["ticks"],
		Battle_.run(stone, empty, {"line": 120, "call_ticks": 12})["ticks"]]
	# 每桶最短时间（rules.call_ramp 3、4、5 秒）：第 6 秒起沾水，18 秒满三桶；一声 8 拍的一边按八成（24、34、40 拍），12 拍按一成二
	var good: bool = got == [180, 158, 180, 158, 208]
	print("  一声几拍按边写：%s %s" % [got, "对" if good else "该是 [180, 158, 180, 158, 208]"])
	return good
