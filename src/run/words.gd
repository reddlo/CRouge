class_name RunWords
## 剧情线写的字：摊主开口（stalls.json、barks.json）、结局换句（ending_lines.json）、第一屏和顶栏（opening.json）。

## 场面文字里除 bind 变量以外能用的占位符（契约七第四节）。缺数据的那一句整句不出。
const FILL := ["dianzi_n", "fengkou_n", "report", "report_item", "knots", "handle_nights", "flaw_nick", "foe", "next_foe",
	"next_trick", "vote:", "old.run", "old.ate", "old.lost_night", "old.lost_to", "old.quest_to"]

static var _cache: Dictionary = {}


static func _json(name: String) -> Dictionary:
	if not _cache.has(name):
		var path := "res://data/story/%s.json" % name
		_cache[name] = RunData.read_json(path, {}) if FileAccess.file_exists(path) else {}
	return _cache[name]


static func opening() -> Dictionary:
	return _json("opening")


## 路口卡片上那一句。
static func stall_map(s: Dictionary, who: String) -> String:
	var arr: Array = _json("stalls").get("people", {}).get(who, {}).get("map", [])
	if arr.is_empty():
		return "摆着几样东西。"
	return str(arr[RunRng.roll(s, "map", arr.size())]["text"])


## 走进摊子第一句：barks 的 stall 里带条件、条件满足的先挑；挑不到用 stalls 的 open，没读过的先。
static func stall_open(s: Dictionary, who: String) -> String:
	for b in _json("barks").get("people", {}).get(who, {}).get("stall", []):
		if b.get("when") is Dictionary and not _read(s, str(b["text"])):
			var seen := _when(s, b["when"])
			if seen != "":
				var t := str(b["text"]).replace("{seen}", seen if seen != "*" else "").replace("{flaw_nick}", _flaw_nick(s))
				return _mark(s, fill_text(t))
	var arr: Array = _json("stalls").get("people", {}).get(who, {}).get("open", [])
	for o in arr:
		if not _read(s, str(o["text"])):
			return _mark(s, str(o["text"]))
	return str(arr[0]["text"]) if not arr.is_empty() else "看吧。"


static func _read(s: Dictionary, t: String) -> bool:
	return s.get("read_lines", []).has(t)


static func _mark(s: Dictionary, t: String) -> String:
	if not s.has("read_lines"):
		s["read_lines"] = []
	s["read_lines"].append(t)
	return t


## 条件满足返回「看见的那件」的名字（没有就 *），不满足返回空串。
static func _when(s: Dictionary, w: Dictionary) -> String:
	var seen := "*"
	for cond in w.get("shelf", []):
		if not RunScenesData.shelf_ok(s, cond):
			return ""
		for h in s["shelf"]:
			if RunScenesData.match_item(s, h, cond.get("count", {})):
				seen = str(RunData.item(str(h["id"]))["name"])
				break
	if w.has("last_night"):
		var hist: Array = s["history"]
		if hist.is_empty() or (int(hist[-1]["winner"]) == 0) != (str(w["last_night"]) == "win"):
			return ""
	if w.has("sky"):
		if (str(w["sky"]) == "early") != (int(s["step"]) == 1) and (str(w["sky"]) == "late") != (int(s["step"]) == 3):
			return ""
	if w.has("day"):
		var d: Array = w["day"]
		if int(s["day"]) < int(d[0]) or int(s["day"]) > int(d[-1]):
			return ""
	for f in w.get("flags_all", []):
		if not s["flags"].has(f):
			return ""
	return seen


## 结局里换掉的那一句：结局二看吞下的那件，其余看架上最沉的那件。
static func ending_swap(s: Dictionary, scene_id: String, frames: Array, swallowed: Dictionary) -> Array:
	var e: Dictionary = _json("ending_lines").get("endings", {}).get(scene_id, {})
	if e.is_empty():
		return frames
	var h := swallowed if scene_id == "ending_moved" and not swallowed.is_empty() else _heaviest(s)
	if h.is_empty():
		return frames
	var it := RunData.item(str(h["id"]))
	var line := ""
	for key in ["by_id", "by_fam", "by_size"]:
		var table: Variant = e.get(key, {})
		var k := str(h["id"]) if key == "by_id" else (str(it.get("fam", "")) if key == "by_fam" else str(it.get("cells", 1)))
		if table is Dictionary and table.has(k):
			line = str(table[k])
			break
	if line == "":
		return frames
	line = line.replace("{item}", str(it.get("name", "")))
	var out: Array = []
	for f in frames:
		out.append(str(f).replace(str(e.get("replace", "")), str(e.get("prefix", "")) + line) if str(e.get("replace", "")) != "" else f)
	return out


static func _heaviest(s: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	for h in s["shelf"]:
		if best.is_empty() or RunShelf.cells_of(h) * 10 + int(h["tier"]) > RunShelf.cells_of(best) * 10 + int(best["tier"]):
			best = h
	return best


## 「没花的 9 块，开场压 36」。
static func money_note(s: Dictionary) -> String:
	var r := RunData.rules()
	var m := mini(int(s["money"]), int(r.get("money_max", 20)))
	var w := m * int(r.get("money_w", 4))
	return str(opening().get("money_note", "没花的 {money} 块，开场压 {weight}")).replace("{money}", str(int(s["money"]))).replace("{weight}", str(w))


## 功能系统数据里的说明带 {n} {pct} 这类空：能算的算出来，算不出的写「一些」（11 第 1 节）。
static func fill_text(t: String, n: Variant = null) -> String:
	if n != null:
		t = t.replace("{n}", str(n))
	return RegEx.create_from_string("\\{[a-z_]+\\}").sub(t, "一些", true)


## 板材说明里的数：按当天的档、6 秒一格的物品算第一条效果的第一个动作。
static func plank_text(s: Dictionary, id: String) -> String:
	return SysText.plank_text(id, int(s.get("day", 1)))


static func _old_plank_text(s: Dictionary, id: String) -> String:
	var row: Dictionary = SysData.db().get("planks", {}).get(id, {})
	var t := str(row.get("text", ""))
	if not t.contains("{"):
		return t
	var tiers: Array = SysData.rule(SysData.db(), "plank_tier_by_day", [0, 0, 0, 1, 1, 1, 2, 2])
	var tier := int(tiers[clampi(int(s.get("day", 1)) - 1, 0, tiers.size() - 1)])
	var def := {"id": id, "name": row.get("name", id), "cells": 1, "secs": int(SysData.rule(SysData.db(), "plank_secs", 6)), "rain": "none",
		"abil": row.get("abil", []), "tune": int(row.get("tune", 100))}
	var n: Variant = null
	for ab in def["abil"]:
		for a in ab.get("do", []):
			if n == null:
				var v := RunNumbers.act_n(def, tier, a)
				if v > 0:
					n = v
	return fill_text(t, n)


## 架上头一件带毛病的那条毛病的诨名（flaws.json 的 nick，没有就用名字）。
static func _flaw_nick(s: Dictionary) -> String:
	var table: Array = RunData.read_json("res://data/systems/flaws.json", []) if FileAccess.file_exists("res://data/systems/flaws.json") else []
	for h in s["shelf"]:
		var n := int(RunData.item(str(h["id"])).get("flaw", 0))
		if n > 0 and not bool(h.get("flaw_off", false)):
			for f in table:
				if int(f["n"]) == n:
					return str(f.get("nick", f.get("name", "毛病")))
	return "毛病"
