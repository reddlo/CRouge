extends RefCounted
## 读旧存档时的迁移（审查外壳 3、5）。
## - 一局：缺了这一版才有的必需键，说明是更早的包存的（day1、day1b），统筹定「不接着打」：收起来、说一句。
##   以后加的键写进 OPTIONAL，给默认值，让每个发出去的包都能接着打。
## - 物品编号：按 data/run/renamed.json 递归换掉整份存档里改过名的；玩家自己架上、背囊里有已删的就拒收。
## - 跨局：往局阵容和见过的，改名的换掉，删掉的剔掉。

const OLD_BUILD := "This run is from an older version and can't continue. A copy was saved. Your unlocks are safe."
## 这一版以后新加进一局状态的键和它们的默认值。新包加键时写在这里，旧包的局才接得上。
const OPTIONAL := {"fam_pick": {}, "tally": {}, "handle_best": {}}

static var _required: Array = []


static func renamed() -> Dictionary:
	var path := "res://data/run/renamed.json"
	if not FileAccess.file_exists(path):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d.get("items", {}) if d is Dictionary else {}


## 这一版一局状态里一定有的键：拿没选提法的新局取键表（不会真开局）。
static func required_keys() -> Array:
	if _required.is_empty():
		_required = RunFlow.new_run(1, "", 0, {"runs": 99}).keys()
	return _required


## 回空串是能接；否则是说给玩家的一句话。会就地补可选键、换改名的编号。
static func run(state: Dictionary, items: Dictionary) -> String:
	for k: String in OPTIONAL:
		if not state.has(k):
			state[k] = OPTIONAL[k].duplicate(true) if OPTIONAL[k] is Dictionary or OPTIONAL[k] is Array else OPTIONAL[k]
	for k: Variant in required_keys():
		if not state.has(k):
			return OLD_BUILD
	var why := RunSave.validate_run(state)
	if why != "":
		push_warning("外壳：存档不完整：" + why)
		return "This save is incomplete and can't continue. A copy was saved."
	var table := renamed()
	var lost: Array[String] = []
	for key: String in ["shelf", "bag"]:
		for h: Variant in state[key]:
			_own(h, table, items, lost)
	if not lost.is_empty():
		return "This run uses items that were removed (%s). It can't continue. A copy was saved." % ", ".join(lost)
	_rename_deep(state, table)
	RunOldText.run(state)  # 中文版存下的整句：按编号重拼，拼不出的去掉
	return ""


## 玩家自己的物品：删掉的、不认识的记下来。
static func _own(h: Variant, table: Dictionary, items: Dictionary, lost: Array[String]) -> void:
	if not h is Dictionary:
		return
	var id := str(h.get("id", ""))
	if table.has(id) and table[id] == null:
		lost.append(id)
	elif not table.has(id) and not items.is_empty() and not items.has(id):
		lost.append(id)
	for sub: String in ["inner"]:
		_own(h.get(sub), table, items, lost)


## 整份存档里凡是 id、from、o 的值是改过名的旧编号，就换成新的。
static func _rename_deep(v: Variant, table: Dictionary) -> void:
	if v is Dictionary:
		for k: Variant in v.keys():
			var x: Variant = v[k]
			if k in ["id", "from"] and x is String and table.has(x) and table[x] != null:
				v[k] = table[x]
			else:
				_rename_deep(x, table)
	elif v is Array:
		for x: Variant in v:
			_rename_deep(x, table)


static func _renamed_list(ids: Array, table: Dictionary, drop: Callable) -> Array:
	var out: Array = []
	for id: Variant in ids:
		var s := str(table.get(id, id)) if table.get(id) != null else str(id)
		if not drop.call(str(id)) and not out.has(s):
			out.append(s)
	return out


## 跨局：往局阵容里删掉的物品剔掉、改名的换掉；见过的同样处理。
static func meta(m: Dictionary, items: Dictionary) -> void:
	var table := renamed()
	var gone := func(id: String) -> bool:
		return (table.has(id) and table[id] == null) or (not table.has(id) and not items.is_empty() and not items.has(id))
	# meta.seen 是一局骨架记的「见过哪些场面」，不是物品（深查 4）：原来按物品表筛，每次开机都把场面编号全剔光，
	# 一辈子只出一次的场面会再出、「又见面了」的说法永远轮不到。这里只管改名表里写明删掉、改名的，别的原样留着。
	var listed := func(id: String) -> bool:
		return table.has(id) and table[id] == null
	m["seen"] = _renamed_list(m.get("seen", []), table, listed)
	if m.get("won_with") is Array:
		m["won_with"] = _renamed_list(m["won_with"], table, gone)
	# 见过的物品另记在 seen_marks.items（外壳从画面上收的）：删掉的、不认识的剔掉，改名的换掉
	if m.get("seen_marks") is Dictionary and m["seen_marks"].get("items") is Array:
		m["seen_marks"]["items"] = _renamed_list(m["seen_marks"]["items"], table, gone)
	for p: Variant in m.get("past", []):
		if not p is Dictionary:
			continue
		for day: Variant in (p.get("by_day", {}) as Dictionary).values():
			if day is Dictionary and day.get("items") is Array:
				day["items"] = (day["items"] as Array).filter(func(h: Variant) -> bool:
					return h is Dictionary and not gone.call(str(h.get("id", ""))))
	_rename_deep(m.get("past", []), table)
	RunOldText.meta(m)
