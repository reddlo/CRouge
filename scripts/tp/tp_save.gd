extends RefCounted
## 存档：只存种子（打乱过，不是明文）、开局时的记忆快照和选项编号；读档时从头重放。
## 存档里没有分法、表现和任何剧情。

const G := preload("res://scripts/tp/tp_game.gd")
const KEY := "lao-cheng-weight"
## 第四轮起种子决定处境和六种分法（v2）；第五轮「聊完不立约回到选人」改了流程（v3）。旧存档重放出来不是原来那一局，不读。
const VERSION := 3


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
	return {"v": VERSION, "k": _mask(str(seed)), "m": _mask(JSON.stringify(memory)), "memory_file": memory_file, "choices": []}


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


## 读不了时返回原因（给玩家看的话），读得了返回空串。
static func problem(save: Dictionary) -> String:
	if save.is_empty() or not save.has("k") or not save.has("choices"):
		return "存档坏了，读不出来。可以新开一局；跨局记忆不受影响。"
	if int(save.get("v", 0)) != VERSION:
		return "这份存档是旧版本留下的，这一版读不了（流程改过）。可以新开一局；跨局记忆不受影响。"
	return ""


## 按存档重放出当前这一局。
static func replay(save: Dictionary):
	var seed := int(_unmask(str(save["k"])))
	var mem = JSON.parse_string(_unmask(str(save["m"])))
	var g = G.create(seed, mem if mem is Dictionary else {})
	for c in save["choices"]:
		g.choose(int(c))
	return g
