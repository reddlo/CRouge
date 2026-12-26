extends RefCounted
## 读写存档的胶水：run.json、meta.json 走一局骨架的 RunSave（先写临时文件再改名、留上一版、认不得版本另存不删）；
## settings.json 由外壳自己管。所有函数出错都回一句人话，不吞。

const DIR := "user://heavyend/"
const SETTINGS_V := 1
const DEFAULTS := {
	"master": 80, "music": 80, "sfx": 80, "ambient": 80,
	"large": false, "motion": 2, "window": 0, "vsync": true, "patterns": false, "dialogue": 1,
	"guide_done": false,
}

var dir: String = DIR
var errors: Array[String] = []


func _init(folder: String = DIR) -> void:
	dir = folder


func settings_path() -> String:
	return dir.path_join("settings.json")


func load_settings() -> Dictionary:
	var out: Dictionary = DEFAULTS.duplicate(true)
	var r: Dictionary = _read(settings_path())
	if not r.ok:
		_note(r.error)
		return out
	var data: Dictionary = r.data
	for k: String in DEFAULTS:
		if data.has(k) and typeof(data[k]) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT]:
			out[k] = _typed(k, data[k])
	return out


func save_settings(prefs: Dictionary) -> void:
	var data: Dictionary = prefs.duplicate(true)
	data["v"] = SETTINGS_V
	data["content"] = ProjectSettings.get_setting("application/config/version", "")
	_note(RunSave.write_json(settings_path(), data))


func load_meta() -> Dictionary:
	var r: Dictionary = RunSave.load_meta(dir)
	if not r.ok:
		_note(r.error)
	return r.data


func save_meta(meta: Dictionary) -> void:
	_note(RunSave.write_json(RunSave.meta_path(dir), meta))


func has_run() -> bool:
	return FileAccess.file_exists(RunSave.run_path(dir))


## 读一局：坏了或版本不对时 RunSave 已经另存备份，这里只把话转给玩家。
## 旧包的存档按 data/run/renamed.json 把改过名的物品编号换成现编号；换不了（那件删了、或根本不认识）
## 就按契约说清楚、另存一份、不删，这一局不接。
func load_run() -> Dictionary:
	var r: Dictionary = RunSave.load_run(dir)
	if not r.ok:
		_note(r.error)
		return {}
	var state: Dictionary = r.data
	var why := migrate(state, renamed(), RunData.items())
	if why != "":
		var keep := RunSave.run_path(dir) + ".old-items.keep"
		DirAccess.copy_absolute(RunSave.run_path(dir), keep)
		_note("这一局存档接不上：%s。原文件另存为 %s，没删。" % [why, keep])
		return {}
	return state


static func renamed() -> Dictionary:
	var path := "res://data/run/renamed.json"
	if not FileAccess.file_exists(path):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d.get("items", {}) if d is Dictionary else {}


## 就地换编号。回空串是成功，否则是一句说明。只看架上、背囊里的物品（含套着的、补上去的口和底）。
static func migrate(state: Dictionary, table: Dictionary, items: Dictionary) -> String:
	var lost: Array[String] = []
	for key: String in ["shelf", "bag"]:
		for h: Variant in state.get(key, []):
			if h is Dictionary:
				_swap(h, table, items, lost)
	if lost.is_empty():
		return ""
	return "里面有现在已经没有的物品 %s" % "、".join(lost)


static func _swap(h: Dictionary, table: Dictionary, items: Dictionary, lost: Array[String]) -> void:
	for k: String in ["id", "from"]:
		if not h.has(k) or not h[k] is String:
			continue
		var id: String = h[k]
		if table.has(id):
			if table[id] == null:
				lost.append(id)
			else:
				h[k] = str(table[id])
		elif k == "id" and not items.is_empty() and not items.has(id):
			lost.append(id)
	for sub: String in ["inner", "mouth", "bottom"]:
		if h.get(sub) is Dictionary:
			_swap(h[sub], table, items, lost)


func save_run(state: Dictionary) -> void:
	if state.is_empty():
		return
	_note(RunSave.save_run(dir, state))


func clear_run() -> void:
	RunSave.clear_run(dir)


## 清掉存档：一局、跨局都删，设置留着。删之前各留一份 .cleared 备份，防手滑。
func clear_all() -> void:
	for path: String in [RunSave.run_path(dir), RunSave.meta_path(dir)]:
		if FileAccess.file_exists(path):
			DirAccess.copy_absolute(path, path + ".cleared")
			DirAccess.remove_absolute(path)


func take_errors() -> Array[String]:
	var out: Array[String] = errors.duplicate()
	errors.clear()
	return out


func _typed(k: String, v: Variant) -> Variant:
	match typeof(DEFAULTS[k]):
		TYPE_BOOL:
			return bool(v)
		TYPE_INT:
			return int(v)
	return v


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": true, "data": {}, "error": ""}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		var keep := path + ".broken"
		DirAccess.copy_absolute(path, keep)
		return {"ok": false, "data": {}, "error": "设置文件坏了，已另存为 %s，先用默认设置" % keep}
	return {"ok": true, "data": parsed, "error": ""}


func _note(err: String) -> void:
	if err != "":
		errors.append(err)
		push_warning("存档：" + err)
