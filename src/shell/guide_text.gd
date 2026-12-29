extends RefCounted
## 引导的字（data/story/guide.json）：开场小课里 Mat 的话、第一局逐步提示。只读一次。

const PATH := "res://data/story/guide.json"

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_data = d if d is Dictionary else {"steps": [], "lesson": {}}
	return _data


static func lesson_line(key: String) -> String:
	return str(data().get("lesson", {}).get("say", {}).get(key, ""))


static func steps() -> Array:
	return data().get("steps", [])
