## 读 data/ 下的 JSON。数字一律变成整数，读错了当场说清楚哪个文件。
extends RefCounted


static func load_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		push_error("读不了数据文件 %s：文件不存在" % path)
		return null
	var text := FileAccess.get_file_as_string(path)
	var parser := JSON.new()
	var err := parser.parse(text)
	if err != OK:
		push_error("读不了数据文件 %s：第 %d 行 %s" % [path, parser.get_error_line(), parser.get_error_message()])
		return null
	return norm(parser.data)


## JSON 读进来的数全是浮点，整数值换回 int。返回新对象，不改原来的；里面本来就没有浮点的原样返回。
static func norm(v: Variant) -> Variant:
	if not _has_float(v):
		return v
	return _norm(v)


static func _has_float(v: Variant) -> bool:
	match typeof(v):
		TYPE_FLOAT:
			return true
		TYPE_ARRAY:
			for x in v:
				if _has_float(x):
					return true
		TYPE_DICTIONARY:
			for x in v.values():
				if _has_float(x):
					return true
	return false


static func _norm(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			var f: float = v
			if f == floorf(f) and absf(f) < 9.0e15:
				return int(f)
			return f
		TYPE_ARRAY:
			var out: Array = []
			for x in v:
				out.append(_norm(x))
			return out
		TYPE_DICTIONARY:
			var d: Dictionary = {}
			for k in v:
				d[k] = _norm(v[k])
			return d
	return v


static func list_json(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	var da := DirAccess.open(dir)
	if da == null:
		return out
	for name in da.get_files():
		if name.ends_with(".json"):
			out.append(dir.path_join(name))
	out.sort()
	return out
