class_name RunData
## 一局要读的全部数据。读一次缓存起来；读错了当场说清是哪个文件哪一条，并记进 errors。
## 只读文件，不碰节点、时间、随机。

const ITEMS_DIR := "res://data/items/"
const FAMS := ["滚", "摞", "粘", "顶", "溢", "憋", "套", "捎", "攒", "晃", "捞"]

static var _cache: Dictionary = {}
static var errors: PackedStringArray = []


static func get_all() -> Dictionary:
	if _cache.is_empty():
		_cache = _load_all()
	return _cache


static func reload() -> void:
	_cache = {}
	errors = []


static func items() -> Dictionary:
	return get_all()["items"]


static func item(id: String) -> Dictionary:
	if id == "":
		return {}
	var it: Dictionary = items().get(id, {})
	if it.is_empty():
		_fail("No item %s in the data" % id)
	return it


static func rules() -> Dictionary:
	return get_all()["rules"]


static func prices() -> Dictionary:
	return get_all()["prices"]


static func eco() -> Dictionary:
	return get_all()["eco"]


static func parts() -> Dictionary:
	return get_all()["parts"]


static func _load_all() -> Dictionary:
	var out := {}
	out["rules"] = read_json("res://data/rules.json", {})
	out["prices"] = read_json("res://data/prices.json", {})
	out["eco"] = read_json("res://data/run/economy.json", {})
	out["items"] = _load_items()
	out["tune"] = read_json("res://data/tune.json", {}) if FileAccess.file_exists("res://data/tune.json") else {}
	out["parts"] = {
		"triggers": read_json("res://data/parts/triggers.json", {}),
		"actions": read_json("res://data/parts/actions.json", {}),
		"targets": read_json("res://data/parts/targets.json", {}),
		"conditions": read_json("res://data/parts/conditions.json", {}),
	}
	out["wilds"] = read_json("res://data/run/wilds.json", [])
	out["people"] = read_json("res://data/run/people.json", []) if FileAccess.file_exists("res://data/run/people.json") else []
	out["quests"] = _index_quests(read_json("res://data/run/quests.json", []) if FileAccess.file_exists("res://data/run/quests.json") else [])
	out["scenes"] = RunScenesData.load_scenes()
	out["engine_planks"] = _load_engine_planks()
	out["planks"] = out["engine_planks"].values() if not out["engine_planks"].is_empty() else read_json("res://data/run/planks.json", [])
	out["ranks"] = read_json("res://data/run/ranks.json", [])
	return out


static func _load_items() -> Dictionary:
	var out := {}
	var dir := DirAccess.open(ITEMS_DIR)
	if dir == null:
		_fail("Can't open %s" % ITEMS_DIR)
		return out
	var names := Array(dir.get_files())
	names.sort()
	var tune: Dictionary = {}
	if FileAccess.file_exists("res://data/tune.json"):
		tune = read_json("res://data/tune.json", {})
	for f in names:
		if not str(f).ends_with(".json"):
			continue
		var path: String = ITEMS_DIR + str(f)
		var arr: Variant = read_json(path, [])
		if not arr is Array:
			_fail("%s should be a list" % path)
			continue
		for k in (arr as Array).size():
			var it: Dictionary = arr[k]
			var why := _check_item(it)
			if why != "":
				_fail("%s entry %d (%s): %s" % [path, k + 1, it.get("id", "?"), why])
				continue
			if out.has(it["id"]):
				# 和规则引擎的物品表一致：后读到的盖过先读到的，免得两边格数对不上
				_fail("%s entry %d: id %s is used twice, keeping this one" % [path, k + 1, it["id"]])
			var copy := it.duplicate(true)
			if tune.has(copy["id"]):
				copy["tune"] = int(tune[copy["id"]])
			out[copy["id"]] = copy
	return out


static func _check_item(it: Dictionary) -> String:
	for key in ["id", "name", "cells", "secs", "abil"]:
		if not it.has(key):
			return "missing field %s" % key
	var cells := int(it["cells"])
	if cells < 1 or cells > 3:
		return "cells must be 1-3, got %d" % cells
	if int(it["secs"]) < 2 or int(it["secs"]) > 14:
		return "secs must be 2-14"
	if str(it.get("fam", "")) != "" and not FAMS.has(str(it["fam"])):
		return "unknown fam"
	return ""


static func _index_quests(arr: Variant) -> Dictionary:
	var out := {}
	if arr is Array:
		for q in arr:
			out[int(q.get("n", 0))] = q
	return out


static func read_json(path: String, fallback: Variant) -> Variant:
	if not FileAccess.file_exists(path):
		_fail("Can't find %s" % path)
		return fallback
	var text := FileAccess.get_file_as_string(path)
	var json := JSON.new()
	var err := json.parse(text)
	if err != OK:
		_fail("%s line %d can't be read: %s" % [path, json.get_error_line(), json.get_error_message()])
		return fallback
	return _ints(json.data)


## JSON 读进来的数全是 float；整数值统一转回 int，规则层全整数。
static func _ints(v: Variant) -> Variant:
	if v is float:
		var f: float = v
		if f == floorf(f) and absf(f) < 9.0e15:
			return int(f)
		return f
	if v is Array:
		var a: Array = []
		for x in v:
			a.append(_ints(x))
		return a
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = _ints(v[k])
		return d
	return v


static func _fail(msg: String) -> void:
	errors.append(msg)
	push_error("数据错误：" + msg)


## 能出货的：带 needs（要的零件规则层还没收编）的先不出，宁可少几件，不让战斗报错。
## 试玩包用：只出已经有图的物品（外壳按项目设置 heavyend/only_art 打开）。图画齐以后就用不上了。
static var only_art := false


static func usable(id: String) -> bool:
	var it: Dictionary = items().get(id, {})
	if only_art and not ResourceLoader.exists("res://assets/art/items/%s/0.png" % id):
		return false
	return not it.is_empty() and (it.get("needs", []) as Array).is_empty() and str(it.get("main", "")) != "白板"


static func fam_items(fam: String) -> Array:
	var out: Array = []
	for id in items():
		if str(items()[id].get("fam", "")) == fam and usable(id):
			out.append(id)
	out.sort()
	return out


## 入门件：有 role 字段的按 role；现有 69 件没有 role，退而取每族文件里最前两件一格或二格的。
static func starters() -> Array:
	var out: Array = []
	var have_role := false
	for id in items():
		if items()[id].has("role"):
			have_role = true
			if str(items()[id]["role"]) == "入门" and usable(id):
				out.append(id)
	if have_role:
		out.sort()
		return out
	var per := int(eco().get("starters_per_fam", 2))
	for fam in FAMS:
		var n := 0
		for id in _file_order(fam).filter(func(i): return usable(i)):
			if n >= per:
				break
			if int(items()[id]["cells"]) <= 2:
				out.append(id)
				n += 1
	return out


static func _file_order(fam: String) -> Array:
	# 字典保持插入顺序，也就是文件里的顺序。
	var out: Array = []
	for id in items():
		if str(items()[id].get("fam", "")) == fam:
			out.append(id)
	return out


## 功能系统那条线的板材（data/planks/*.json，规则引擎也读它）。没有就是空的。
static func _load_engine_planks() -> Dictionary:
	var out := {}
	var dir := DirAccess.open("res://data/planks/")
	if dir == null:
		return out
	for f in dir.get_files():
		if str(f).ends_with(".json"):
			var arr: Variant = read_json("res://data/planks/" + str(f), [])
			if arr is Array:
				for p in arr:
					if p is Dictionary and p.has("id"):
						out[str(p["id"])] = {"id": p["id"], "name": str(p.get("name", p["id"])), "text": str(p.get("text", ""))}
	return out


static var _json_cache: Dictionary = {}


## 读一次就记住的 JSON（数据文件一局里不变）。弯法表每量一次格数都要查，原来每次读盘，一次一毫秒多。
static func cached_json(path: String, fallback: Variant) -> Variant:
	if not _json_cache.has(path):
		_json_cache[path] = read_json(path, fallback) if FileAccess.file_exists(path) else fallback
	return _json_cache[path]
