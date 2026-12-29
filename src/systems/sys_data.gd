## 功能系统的数据：读 data/systems/ 和物品表，校验，缓存。
## 只读文件，不碰节点、时间、随机。错了把「哪个文件哪一条」写进 errors，不吞。
class_name SysData
extends RefCounted

const SYS_DIR := "res://data/systems/"
const ITEM_DIR := "res://data/items/"
const SLOTS := ["mouth", "bottom", "lining"]
## 「1 coin」「3 coins」
static func coins(n: int) -> String:
	return preload("res://src/run/plural.gd").of(n, "coin")


## 居民给玩家看的名字（data/story/roles.json 的 show）；键是数据里的 who。
static func who_show(who: String) -> String:
	var got: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/roles.json"))
	return str(got.get("people", {}).get(who, {}).get("show", who)) if got is Dictionary else who


const PERKS_FULL := "It has no room for another perk. Swap one out or skip this one."
const SHAPES := ["方", "圆", "软"]

static var _db: Dictionary = {}


## 整份数据。第一次调用时读盘；测试可以用 use() 换成自己拼的。
static func db() -> Dictionary:
	if _db.is_empty():
		_db = load_all()
	return _db


static func use(custom: Dictionary) -> void:
	_db = custom


static func reset() -> void:
	_db = {}


static func load_all() -> Dictionary:
	var errors: Array = []
	var out := {
		"rules": _read(SYS_DIR + "rules.json", errors),
		"price": _read(SYS_DIR + "mouth_price.json", errors),
		"parts": _index(_read(SYS_DIR + "parts.json", errors), "parts.json", errors),
		"planks": _index(_read(SYS_DIR + "planks.json", errors), "planks.json", errors),
		"dents": _index(_read(SYS_DIR + "dents.json", errors), "dents.json", errors),
		"flaws": _index(_read(SYS_DIR + "flaws.json", errors), "flaws.json", errors, "n"),
		"handles": _index(_read(SYS_DIR + "handles.json", errors), "handles.json", errors),
		"items": _load_items(errors),
	}
	var quests: Variant = _read(SYS_DIR + "quests.json", errors)
	out["quests"] = _index(quests.get("list", []) if quests is Dictionary else [], "quests.json", errors)
	out["quest_groups"] = quests.get("groups", []) if quests is Dictionary else []
	out["errors"] = errors
	for e in errors:
		push_error("功能系统数据：" + str(e))
	return out


static func _read(path: String, errors: Array) -> Variant:
	if not FileAccess.file_exists(path):
		errors.append("%s 不存在" % path)
		return {}
	var text := FileAccess.get_file_as_string(path)
	var json := JSON.new()
	if json.parse(text) != OK:
		errors.append("%s 第 %d 行：%s" % [path, json.get_error_line(), json.get_error_message()])
		return {}
	return json.data


static func _index(list: Variant, file: String, errors: Array, key: String = "id") -> Dictionary:
	var out := {}
	if not list is Array:
		errors.append("%s 应当是一个数组" % file)
		return out
	for i in range(list.size()):
		var row: Variant = list[i]
		if not row is Dictionary or not row.has(key):
			errors.append("%s 第 %d 条缺 %s" % [file, i + 1, key])
			continue
		var k: String = str(int(row[key])) if key == "n" else str(row[key])
		if out.has(k):
			errors.append("%s 第 %d 条：%s 重复" % [file, i + 1, k])
		out[k] = row
	return out


static func _load_items(errors: Array) -> Dictionary:
	var out := {}
	# 校准系数读 data/tune.json，和物品表（rules/catalog.gd）一样盖在物品上。
	# 不盖的话，装了配件、强化的那件按物品表原始系数重算，数字整个跳一截（第五轮试玩：搓团垫写少 15%，瘸腿凳反而变重）
	var tune: Variant = _read("res://data/tune.json", errors) if FileAccess.file_exists("res://data/tune.json") else {}
	var dir := DirAccess.open(ITEM_DIR)
	if dir == null:
		errors.append("%s 打不开" % ITEM_DIR)
		return out
	var files := Array(dir.get_files())
	files.sort()
	for f in files:
		if not str(f).ends_with(".json"):
			continue
		var list: Variant = _read(ITEM_DIR + str(f), errors)
		if not list is Array:
			continue
		for row in list:
			if row is Dictionary and row.has("id"):
				if tune is Dictionary and tune.has(row["id"]):
					row["tune"] = int(tune[row["id"]])
				out[row["id"]] = row
	return out


# ---------- 物品表上的几个查法 ----------

static func item_def(item_id: String, data: Dictionary) -> Dictionary:
	return data.get("items", {}).get(item_id, {})


## 物品哪几处能拆。数据没写 swap 时：改规则、怪东西和带次数限制的不能拆，其余口底都能拆。
static func swappable(base: Dictionary, data: Dictionary) -> Array:
	if base.has("swap"):
		return base["swap"]
	var off: Array = data.get("rules", {}).get("swap_default_off_roles", [])
	if off.has(base.get("role", "")):
		return []
	for ab in base.get("abil", []):
		if ab.has("max") or ab.has("mod"):
			return []
	return ["mouth", "bottom"]


static func rule(data: Dictionary, key: String, fallback: Variant) -> Variant:
	return data.get("rules", {}).get(key, fallback)
