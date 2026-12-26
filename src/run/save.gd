class_name RunSave
## 存档（契约 4-run 第 3 节）：run.json 一局，meta.json 跨局，past/<编号>.json 往局阵容。
## 先写临时文件再改名，留一份上一版（.bak）。版本认不得：说清楚、另存备份、不删。

const DEFAULT_DIR := "user://heavyend/"
const V := 1


static func run_path(dir: String) -> String:
	return dir.path_join("run.json")


static func meta_path(dir: String) -> String:
	return dir.path_join("meta.json")


## 写一个 JSON 文件。返回空串是成功，否则是一句说明。
static func write_json(path: String, data: Dictionary) -> String:
	var dir := path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir):
		var e := DirAccess.make_dir_recursive_absolute(dir)
		if e != OK:
			return "建不了存档目录 %s（错误 %d）" % [dir, e]
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return "写不了 %s（错误 %d）" % [tmp, FileAccess.get_open_error()]
	f.store_string(JSON.stringify(data, " ", false))
	f.close()
	if FileAccess.file_exists(path):
		var bak := path + ".bak"
		if FileAccess.file_exists(bak):
			DirAccess.remove_absolute(bak)
		var e1 := DirAccess.rename_absolute(path, bak)
		if e1 != OK:
			return "留不了上一版 %s（错误 %d）" % [bak, e1]
	var e2 := DirAccess.rename_absolute(tmp, path)
	if e2 != OK:
		return "改名失败 %s（错误 %d）" % [path, e2]
	return ""


## 读一个 JSON 文件：{"ok","data","error"}。没有文件 ok=true、data 为空。
static func read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": true, "data": {}, "error": ""}
	var text := FileAccess.get_file_as_string(path)
	var j := JSON.new()
	if j.parse(text) != OK:
		var keep := _backup(path, "broken")
		return {"ok": false, "data": {}, "error": "存档 %s 坏了（第 %d 行：%s），已另存为 %s" % [path, j.get_error_line(), j.get_error_message(), keep]}
	var data: Variant = RunData._ints(j.data)
	if not data is Dictionary:
		return {"ok": false, "data": {}, "error": "存档 %s 不是一个对象" % path}
	var v := int(data.get("v", 0))
	if v != V:
		var keep2 := _backup(path, "v%d" % v)
		return {"ok": false, "data": {}, "error": "存档 %s 是第 %d 版，这个游戏只认第 %d 版；原文件已另存为 %s，没删" % [path, v, V, keep2]}
	return {"ok": true, "data": data, "error": ""}


static func _backup(path: String, tag: String) -> String:
	var keep := "%s.%s.keep" % [path, tag]
	var n := 1
	while FileAccess.file_exists(keep):
		n += 1
		keep = "%s.%s.%d.keep" % [path, tag, n]
	DirAccess.copy_absolute(path, keep)
	return keep


static func save_run(dir: String, state: Dictionary) -> String:
	return write_json(run_path(dir), state)


static func load_run(dir: String) -> Dictionary:
	return read_json(run_path(dir))


static func clear_run(dir: String) -> void:
	if FileAccess.file_exists(run_path(dir)):
		write_json(dir.path_join("last_run.json"), read_json(run_path(dir)).get("data", {}))
		DirAccess.remove_absolute(run_path(dir))


static func new_meta() -> Dictionary:
	return {"v": V, "content": RunFlow.content_version(), "runs": 0, "past": [], "seen": [], "flags": [],
		"unlocked": ["plain"], "rank_open": 0, "endings": [], "ending5": [], "high3": 0, "reached8": [],
		"held_quests": [], "places": {}, "fam_open_next": [], "later_next": []}


static func load_meta(dir: String) -> Dictionary:
	var r := read_json(meta_path(dir))
	if not r["ok"]:
		return {"ok": false, "data": new_meta(), "error": r["error"]}
	var m: Dictionary = r["data"] if not (r["data"] as Dictionary).is_empty() else new_meta()
	for k in new_meta():
		if not m.has(k):
			m[k] = new_meta()[k]
	return {"ok": true, "data": m, "error": ""}


## 一局完了，把它留下的东西并进跨局存档。返回新的 meta，不改传进来的。
static func merge_meta(meta: Dictionary, state: Dictionary) -> Dictionary:
	var m := meta.duplicate(true)
	var d: Dictionary = state.get("meta_delta", {})
	var end: Dictionary = d.get("end", {}) if d.get("end") is Dictionary else {}
	m["runs"] = int(m["runs"]) + 1
	for x in d.get("seen", []):
		if not m["seen"].has(x):
			m["seen"].append(x)
	for x in d.get("flags", []):
		if not m["flags"].has(x):
			m["flags"].append(x)
	if d.get("past") is Dictionary:
		m["past"].append(d["past"])
		while m["past"].size() > int(RunEconomy.e("past_keep")):
			m["past"].pop_front()
	if not end.is_empty():
		m["endings"].append(str(end["kind"]))
		_unlocks(m, end)
	m["held_quests"] = d.get("held_quests", [])
	for p in d.get("places", []):
		var pl: Dictionary = m.get("places", {})
		pl[str(p["where"])] = clampi(int(pl.get(str(p["where"]), 0)) + int(p["d"]), -2, 2)
		m["places"] = pl
	var fo: Array = []
	for f in d.get("fam_open", []):
		for k in int(f["runs"]):
			fo.append(str(f["fam"]))
	m["fam_open_next"] = fo
	m["later_next"] = d.get("later", [])
	return m


## 六种提法的解锁（data/systems/handles.json 的 unlock 那一句）。
static func _unlocks(m: Dictionary, end: Dictionary) -> void:
	var handle := str(end["handle"])
	if int(end["day"]) >= 8 and not m["reached8"].has(handle):
		m["reached8"].append(handle)
	if int(end["high"]) >= 3:
		m["high3"] = int(m["high3"]) + 1
	var won := bool(end["won"])
	if won:
		m["rank_open"] = maxi(int(m["rank_open"]), int(end["rank"]) + 1)
	if str(end["kind"]) == "平" and not m["ending5"].has(handle):
		m["ending5"].append(handle)
	m["scraps"] = int(m.get("scraps", 0)) + int(end.get("scraps", 0))
	var want := {"gou": int(m["scraps"]) >= 5, "dou": int(end.get("delivered", 0)) >= 3, "jia": int(end.get("tier3_made", 0)) >= 3,
		"tao": int(end.get("nested_night", 0)) >= 3, "ding": bool(end.get("ransom", false))}
	for h in want:
		if want[h] and not m["unlocked"].has(h):
			m["unlocked"].append(h)
