extends RefCounted
## 对白数据：data/tp/lines.json。按键取一组行，花括号换成名字或原话。
## 记下每个用到的键，遍历检查拿它找永远碰不到的台词。

const PATH := "res://data/tp/lines.json"
const NAMES := {"you": "你", "vani": "瓦妮", "monk": "修士", "kid": "小柯"}

static var _data: Dictionary = {}
static var used: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = load_json(PATH)
	return _data


const PACK_KEY := "lao-cheng-weight"


## 读数据文件。试玩副本里没有 .json，只有打乱过的 .pack（tools/tp_export.sh 生成），一样能读。
static func load_json(path: String) -> Dictionary:
	var text := ""
	if FileAccess.file_exists(path):
		text = FileAccess.get_file_as_string(path)
	else:
		var pack := path.get_basename() + ".pack"
		if not FileAccess.file_exists(pack):
			push_error("读不到数据文件 %s" % path)
			return {}
		var raw := Marshalls.base64_to_raw(FileAccess.get_file_as_string(pack))
		var key := PACK_KEY.to_utf8_buffer()
		for i in raw.size():
			raw[i] = raw[i] ^ key[i % key.size()]
		text = raw.get_string_from_utf8()
	var parsed = JSON.parse_string(text)
	return parsed if parsed is Dictionary else {}


static func has(key: String) -> bool:
	return data().has(key)


static func name_of(id: String) -> String:
	return NAMES.get(id, id)


## 取一组行。vars 里的 who、by、of、for 这类值如果是人物 id，会自动换成名字。
static func lines(key: String, vars: Dictionary = {}) -> Array:
	var d := data()
	used[key] = true
	if not d.has(key):
		return ["【缺台词：%s】" % key]
	var out: Array = []
	for raw in d[key]:
		out.append(fill(str(raw), vars))
	return out


static func one(key: String, vars: Dictionary = {}) -> String:
	var l := lines(key, vars)
	return "" if l.is_empty() else str(l[0])


## 一组同类台词里按序号挑一句（看见镜头的神情）。
static func pick(key: String, index: int, vars: Dictionary = {}) -> String:
	var l := lines(key, vars)
	return "" if l.is_empty() else str(l[posmod(index, l.size())])


static func fill(s: String, vars: Dictionary) -> String:
	var out := s
	for k in vars:
		var v := str(vars[k])
		out = out.replace("{%s}" % k, NAMES.get(v, v))
	return out


## 有变体就用变体（key.suffix），没有就用原键。
static func var_key(key: String, suffix: String) -> String:
	var k := key + "." + suffix
	return k if has(k) else key
