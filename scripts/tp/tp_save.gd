extends RefCounted
## 存档：只存种子（打乱过，不是明文）、开局时的记忆快照和选项编号；读档时从头重放。
## 存档里没有分法、表现和任何剧情。

const G := preload("res://scripts/tp/tp_game.gd")
const KEY := "lao-cheng-weight"


static func _mask(text: String) -> String:
	var src := text.to_utf8_buffer()
	var key := KEY.to_utf8_buffer()
	var out := PackedByteArray()
	out.resize(src.size())
	for i in src.size():
		out[i] = src[i] ^ key[i % key.size()]
	return Marshalls.raw_to_base64(out)


static func _unmask(text: String) -> String:
	var src := Marshalls.base64_to_raw(text)
	var key := KEY.to_utf8_buffer()
	var out := PackedByteArray()
	out.resize(src.size())
	for i in src.size():
		out[i] = src[i] ^ key[i % key.size()]
	return out.get_string_from_utf8()


static func new_save(seed: int, memory: Dictionary, memory_file: String) -> Dictionary:
	return {"v": 1, "k": _mask(str(seed)), "m": _mask(JSON.stringify(memory)), "memory_file": memory_file, "choices": []}


static func write(path: String, save: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(save))
	return true


static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	var parsed = JSON.parse_string(f.get_as_text()) if f != null else null
	return parsed if parsed is Dictionary else {}


## 按存档重放出当前这一局。
static func replay(save: Dictionary):
	var seed := int(_unmask(str(save["k"])))
	var mem = JSON.parse_string(_unmask(str(save["m"])))
	var g = G.create(seed, mem if mem is Dictionary else {})
	for c in save["choices"]:
		g.choose(int(c))
	return g
