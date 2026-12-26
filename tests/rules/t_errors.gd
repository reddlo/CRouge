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
	["板材接雨", {"cells": 5, "items": [], "planks": [{"id": "gundan", "seg": 1}]}, "不接雨"],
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
	return ok
