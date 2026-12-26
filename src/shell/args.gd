extends RefCounted
## 读 -- 后面的命令行：--key value 或单独的 --flag（值为 true）。

static func parse(raw: PackedStringArray) -> Dictionary:
	var out: Dictionary = {}
	var i := 0
	while i < raw.size():
		var a := raw[i]
		if a.begins_with("--"):
			var key := a.substr(2)
			if key.contains("="):
				out[key.get_slice("=", 0)] = key.get_slice("=", 1)
			elif i + 1 < raw.size() and not raw[i + 1].begins_with("--"):
				out[key] = raw[i + 1]
				i += 1
			else:
				out[key] = true
		i += 1
	return out
