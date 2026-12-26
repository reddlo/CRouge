class_name RunBattle
## 战斗入口。规则引擎（src/rules/battle.gd 的 Battle.run）到了就用它；没到之前用按压力估算的假战斗顶上。
## 接口和契约三一模一样：run(me, foe, opts) -> {winner, reason, ticks, pressure, log}。

const ENGINE_PATH := "res://src/rules/battle.gd"
static var force_fake := false


static func has_engine() -> bool:
	return not force_fake and ResourceLoader.exists(ENGINE_PATH)


static func run(me: Dictionary, foe: Dictionary, opts: Dictionary) -> Dictionary:
	if has_engine():
		var script: Script = load(ENGINE_PATH)
		if script != null and script.has_method("run"):
			return script.call("run", me, foe, opts)
	return fake(me, foe, opts)


## 假战斗：一秒一步。每件按自己的秒数接满就响，落下预算折成的分量 × 臂；
## 压力差够离水线就沾水，一秒一声，连着三声赢；第 40 秒读板。日志只写看得见的几种事。
static func fake(me: Dictionary, foe: Dictionary, opts: Dictionary) -> Dictionary:
	var sides := [_units(me, 0), _units(foe, 1)]
	var log: Array = []
	var press := [0, 0]
	for s in 2:
		for u in sides[s]:
			_ev(log, 0, "开场", "%d:%d" % [s, u["cell"]], -1, str(u["id"]), int(u["tier"]), {"cells": int(u["cells"])})
	var line0 := int(opts.get("line", 300))
	var nails := int(opts.get("nails", 0))
	var calls := 0
	var who := -1
	var need := [int(me.get("calls_need", 3)), int(foe.get("calls_need", 3))]
	for sec in range(1, 41):
		var t := sec * 10
		for s in 2:
			for u in sides[s]:
				if sec % int(u["secs"]) == int(u["phase"]) % int(u["secs"]):
					var r := _ev(log, t, "响", "%d:%d" % [s, u["cell"]], -1, str(u["id"]), sec / int(u["secs"]), {})
					press[s] += int(u["w"]) * int(u["arm"])
					_ev(log, t, "落", "%d:%d" % [s, u["cell"]], r, "%d/%d/方" % [s, u["seg"]], int(u["w"]), {}, press[0] - press[1])
		var line := maxi(1, line0 * (10 - clampi((sec - 8) / 2 + 1, 0, 10)) / 10) if sec >= 8 else line0
		_ev(log, t, "压", "板", -1, "", 0, {"me": press[0], "foe": press[1], "line": line})
		var diff: int = press[0] - press[1]
		if nails > 0:
			while nails > 0 and diff * 4 >= line0 * (int(opts.get("nails", 0)) - nails + 1):
				nails -= 1
				_ev(log, t, "崩", "板", -1, "", nails, {})
			if nails > 0:
				if sec >= 34:
					_ev(log, t, "完", "板", -1, "", 1, {"why": "钉子没崩完"})
					return {"winner": 1, "reason": "钉子没崩完", "ticks": t, "pressure": press, "log": log}
				continue
		var low := 0 if diff >= line else (1 if diff <= -line else -1)
		if low != who:
			if who != -1 and calls > 0:
				_ev(log, t, "离", "垫子", -1, "", calls, {})
			who = low
			calls = 0
			if low != -1:
				_ev(log, t, "沾", "垫子", -1, str(low), 0, {})
		if low != -1 and sec >= 7:
			calls += 1
			_ev(log, t, "声", "垫子", -1, str(low), calls, {})
			if calls >= int(need[1 - low]):
				_ev(log, t, "完", "板", -1, "", low, {"why": "数满"})
				return {"winner": low, "reason": "数满", "ticks": t, "pressure": press, "log": log}
	var w := 0 if press[0] > press[1] else (1 if press[1] > press[0] else -1)
	_ev(log, 400, "完", "板", -1, "", w, {"why": "雨停"})
	return {"winner": w, "reason": "雨停", "ticks": 400, "pressure": press, "log": log}


static func _units(side: Dictionary, s: int) -> Array:
	var out: Array = []
	var arms: Array = side.get("arms", [1, 2, 3])
	var per := int(RunData.rules()["cells_per_seg"])
	for u in side.get("items", []):
		var it := RunData.item(str(u["id"]))
		if it.is_empty():
			continue
		var tier := int(u.get("tier", 0))
		var cells := int(it["cells"])
		var mid := int(u["cell"]) + (cells - 1) / 2
		var seg := clampi((mid - 1) / per, 0, 2)
		var secs := maxi(2, int(it["secs"]))
		var w := maxi(1, RunNumbers.power(it, tier) / maxi(1, 20 / secs))
		w = w * int(u.get("belly", 100)) / 100 * (100 + int(u.get("pct", 0))) / 100
		if u.get("inner") is Dictionary:
			var inn := RunData.item(str(u["inner"]["id"]))
			if not inn.is_empty():
				w += RunNumbers.power(inn, int(u["inner"]["tier"])) / maxi(1, 20 / maxi(2, int(inn["secs"]))) / 2
		out.append({"id": u["id"], "tier": tier, "cell": int(u["cell"]), "cells": cells, "secs": secs,
			"phase": int(u["cell"]) % secs, "w": w, "arm": int(arms[seg]), "seg": seg + 1})
	return out


static func _ev(log: Array, t: int, k: String, s: String, c: int, o: String, n: int, x: Dictionary, d: Variant = null) -> int:
	var e := {"i": log.size(), "t": t, "k": k, "s": s, "c": c, "o": o, "n": n, "ch": 0, "lv": 0, "x": x}
	if d != null:
		e["d"] = d
	log.append(e)
	return log.size() - 1
