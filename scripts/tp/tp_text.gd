extends RefCounted
## 对白数据：data/tp/lines.json。按键取一组行，花括号换成名字或原话。
## 记下每个用到的键，遍历检查拿它找永远碰不到的台词。

const PATH := "res://data/tp/lines.json"
const NAMES := {"you": "你", "vani": "瓦妮", "monk": "修士", "kid": "小柯"}

static var _data: Dictionary = {}
static var used: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f == null:
			push_error("读不到对白文件 %s" % PATH)
			return {}
		var parsed = JSON.parse_string(f.get_as_text())
		_data = parsed if parsed is Dictionary else {}
	return _data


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
