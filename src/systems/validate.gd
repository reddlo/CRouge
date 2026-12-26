## 数据闸：data/systems/ 每条都查一遍，错了写清「哪个文件哪一条哪里不对」。
## 1. 数量对不对；2. 引用的触发、条件、动作、凹痕、零件在不在；3. 去掉数字后意思一样的不许有两条。
extends RefCounted

const D := preload("res://src/systems/sys_data.gd")

const COUNTS := {"parts": 66, "planks": 84, "dents": 24, "quests": 48, "flaws": 14, "handles": 6}
const FX_KEYS := ["tags", "set", "rain", "secs_pct", "seg", "shape", "share_pct", "convert", "first_act",
	"add_act", "add_abil", "strip_cond", "eng", "side", "steal", "$neighbor_shapes", "belly_free", "reverse", "swap_shares", "act_pct"]
const TAG_CHARS := "方圆软气沿尖盖嘴招容"
const LANDS := ["here", "near", "mid", "tip", "spread", "heavy", "inward"]


## full=true 时数量不够也算错；铺数据的中途用 false。
static func check(data: Dictionary, full: bool) -> Array:
	var errs: Array = data.get("errors", []).duplicate()
	if full:
		for k in COUNTS:
			if data.get(k, {}).size() != COUNTS[k]:
				errs.append("%s 应有 %d 条，现在 %d 条" % [k, COUNTS[k], data.get(k, {}).size()])
	var parts_by_slot := {"mouth": 0, "bottom": 0, "lining": 0}
	for id in data.get("parts", {}):
		var p: Dictionary = data["parts"][id]
		parts_by_slot[str(p.get("slot", "?"))] = int(parts_by_slot.get(str(p.get("slot", "?")), 0)) + 1
		errs += _part(p, data)
	if full:
		for s in parts_by_slot:
			if parts_by_slot[s] != 22:
				errs.append("parts.json 的%s应有 22 个，现在 %d 个" % [s, parts_by_slot[s]])
	for id in data.get("dents", {}):
		errs += _fx_row("dents.json", data["dents"][id], data)
	for id in data.get("quests", {}):
		var q: Dictionary = data["quests"][id]
		errs += _fx_row("quests.json", q, data)
		if str(q.get("dent", "")) != "" and not data.get("dents", {}).has(str(q["dent"])):
			errs.append("quests.json %s：凹痕 %s 不存在" % [id, q["dent"]])
	for id in data.get("planks", {}):
		errs += _plank(data["planks"][id], data)
	errs += _dupes("parts.json", data.get("parts", {}), ["mouth", "do", "fx"])
	errs += _dupes("planks.json", data.get("planks", {}), ["tags", "abil", "side", "segs", "eng"], ["side"])
	errs += _dupes("dents.json", data.get("dents", {}), ["fx", "fx_beside", "fx_apart"])
	errs += _dupes("quests.json", data.get("quests", {}), ["fx", "belly_free"])
	return errs


static func _part(p: Dictionary, data: Dictionary) -> Array:
	var errs: Array = []
	var where := "parts.json %s" % p.get("id", "?")
	if str(p.get("text", "")) == "" or str(p.get("name", "")) == "":
		errs.append(where + "：缺名字或给玩家看的话")
	match str(p.get("slot", "")):
		"mouth":
			errs += _mouth(where, p.get("mouth", {}), data)
		"bottom":
			errs += _acts(where, p.get("do", []), data)
		"lining":
			errs += _fx(where, p.get("fx", {}), data)
		_:
			errs.append(where + "：slot 只能是 mouth、bottom、lining")
	return errs


static func _mouth(where: String, m: Dictionary, data: Dictionary) -> Array:
	var errs: Array = []
	var trig: Dictionary = data.get("price", {}).get("trig", {})
	if not trig.has(str(m.get("on", ""))):
		errs.append(where + "：口价表里没有触发 %s" % m.get("on", ""))
	var conds: Dictionary = data.get("price", {}).get("cond", {})
	var c: Variant = m.get("if", null)
	for x in (c if c is Array else ([] if c == null else [c])):
		if not conds.has(str(x)):
			errs.append(where + "：口价表里没有条件 %s" % x)
	return errs


static func _acts(where: String, acts: Array, data: Dictionary) -> Array:
	var errs: Array = []
	var known: Dictionary = _actions()
	for a in acts:
		var kind := str(a.get("a", ""))
		if kind != "$main" and not known.has(kind):
			errs.append(where + "：动作 %s 不在零件表里" % kind)
		if a.has("seg") and a.get("a", "") == "fall" and not LANDS.has(str(a["seg"])):
			errs.append(where + "：落点 %s 不认识" % a["seg"])
	return errs


static func _fx(where: String, fx: Dictionary, data: Dictionary) -> Array:
	var errs: Array = []
	for k in fx:
		if not FX_KEYS.has(k):
			errs.append(where + "：fx 里不许有 %s" % k)
	for ch in str(fx.get("tags", "")):
		if not TAG_CHARS.contains(ch):
			errs.append(where + "：标签 %s 不认识" % ch)
	errs += _acts(where, fx.get("first_act", []) + fx.get("add_act", []), data)
	for ab in fx.get("add_abil", []):
		errs += _mouth(where, ab, data)
		errs += _acts(where, ab.get("do", []), data)
	return errs


static func _fx_row(file: String, row: Dictionary, data: Dictionary) -> Array:
	var where := "%s %s" % [file, row.get("id", "?")]
	var errs: Array = []
	if str(row.get("text", "")) == "":
		errs.append(where + "：缺给玩家看的话")
	for key in ["fx", "fx_beside", "fx_apart"]:
		if row.has(key):
			var fx: Dictionary = row[key]
			if fx.has("by_size"):
				for size in fx["by_size"]:
					errs += _fx(where, fx["by_size"][size], data)
			else:
				errs += _fx(where, fx, data)
	return errs


static func _plank(row: Dictionary, data: Dictionary) -> Array:
	var where := "planks.json %s" % row.get("id", "?")
	var errs: Array = []
	if str(row.get("text", "")) == "":
		errs.append(where + "：缺给玩家看的话")
	if row.get("abil", []).is_empty() and str(row.get("tags", "")) == "" and row.get("side", {}).is_empty() and row.get("eng", {}).is_empty():
		errs.append(where + "：什么规矩都没改")
	for ab in row.get("abil", []):
		errs += _mouth(where, ab, data)
		errs += _acts(where, ab.get("do", []), data)
	var text := str(row.get("text", ""))
	if text.contains("加一成") or text.contains("重一成"):
		errs.append(where + "：板材只改规矩，不写某某加一成")
	return errs


static var _act_cache: Dictionary = {}

static func _actions() -> Dictionary:
	if _act_cache.is_empty():
		var f := FileAccess.get_file_as_string("res://data/parts/actions.json")
		var j: Variant = JSON.parse_string(f)
		_act_cache = j if j is Dictionary else {}
	return _act_cache


## 去掉数字以后的指纹：所有数换成 #（负数换成 -#，方向是意思的一部分），再比。
static func fingerprint(row: Dictionary, keys: Array, raw: Array = []) -> String:
	var part := {}
	for k in keys:
		if row.has(k):
			part[k] = row[k] if raw.has(k) else _strip_nums(row[k])
	return JSON.stringify(part, "", true)


static func _strip_nums(v: Variant) -> Variant:
	if v is int or v is float:
		return "-#" if v < 0 else "#"
	if v is Array:
		var out: Array = []
		for x in v:
			out.append(_strip_nums(x))
		return out
	if v is Dictionary:
		var out := {}
		for k in v:
			out[k] = _strip_nums(v[k])
		return out
	return v


static func _dupes(file: String, rows: Dictionary, keys: Array, raw: Array = []) -> Array:
	var seen := {}
	var errs: Array = []
	for id in rows:
		var fp := fingerprint(rows[id], keys, raw)
		if seen.has(fp):
			errs.append("%s：%s 和 %s 去掉数字后一样" % [file, seen[fp], id])
		else:
			seen[fp] = id
	return errs
