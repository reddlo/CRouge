extends RefCounted
## 跨局记忆：上一局听来的事（V2、E3、K1……）、见过的误会、见过的结尾、上一局怎么收场、读过的场面（再遇到换短写法）。存在本机的一个 JSON 文件里。

static func load_from(path: String) -> Dictionary:
	if path == "" or not FileAccess.file_exists(path):
		return {"facts": [], "misreadings": [], "endings": [], "read": [], "last": "", "runs": 0}
	var f := FileAccess.open(path, FileAccess.READ)
	var parsed = JSON.parse_string(f.get_as_text()) if f != null else null
	if not (parsed is Dictionary):
		return {"facts": [], "misreadings": [], "endings": [], "read": [], "last": "", "runs": 0}
	return {"facts": parsed.get("facts", []), "misreadings": parsed.get("misreadings", []),
		"endings": parsed.get("endings", []), "read": parsed.get("read", []), "last": str(parsed.get("last", "")),
		"runs": int(parsed.get("runs", 0))}


static func save_to(path: String, mem: Dictionary) -> bool:
	if path == "":
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(mem, "  "))
	return true


static func merge(old: Dictionary, add: Dictionary) -> Dictionary:
	var out := {"facts": old.get("facts", []).duplicate(), "misreadings": old.get("misreadings", []).duplicate(),
		"endings": old.get("endings", []).duplicate(), "read": old.get("read", []).duplicate(),
		"last": str(add.get("last", old.get("last", ""))), "runs": int(old.get("runs", 0))}
	for k in add.get("read", []):
		if not k in out["read"]:
			out["read"].append(k)
	for e in add.get("endings", []):
		if not e in out["endings"]:
			out["endings"].append(e)
	for f in add.get("facts", []):
		if not f in out["facts"]:
			out["facts"].append(f)
	for m in add.get("misreadings", []):
		if not m in out["misreadings"]:
			out["misreadings"].append(m)
	return out


static func clear(path: String) -> void:
	if path != "" and FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
