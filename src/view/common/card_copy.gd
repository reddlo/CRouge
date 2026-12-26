extends RefCounted
## 只排版骨架、引擎给的实算行。不给卡片反推阵容，不以预览改写原卡。

const Water := preload("res://src/view/common/cup_text.gd")
const LEGACY := {
	"己方高着":"板歪向对面时", "己方低着":"板歪向我时", "高着时":"板歪向对面时",
	"低着时":"板歪向我时", "往你这边歪":"板歪向我时", "己方":"我", "你":"我",
	"每数一声":"每舀满一格", "一截":"一些", "多算一臂":"按再远一段算", "少算一臂":"按近一段算",
	"开口那一段":"正下方那段", "本段":"正下方那段", "同段":"正下方那段",
	"裂开":"劈开", "裂 ":"劈 ", "断声":"断水", "抢声":"抢水"
}
static var _number := RegEx.create_from_string("[0-9]+(?:\\.[0-9]+)?")
static var _call := RegEx.create_from_string("数到第([一二三四五0-9]+)声")

static func clean(value: String) -> String:
	for word: String in LEGACY:
		if word in value:
			value = value.replace(word,LEGACY[word])
	if "数到第" in value:
		value = _call.sub(value,"舀满第$1格",true)
	return Water.line(value)

static func _compare(now: String, before: String) -> String:
	if before.is_empty() or now == before:
		return now
	# 换口后动作可能全变，不能把旧的「敲 3」当作新的「落方 8」的原数。
	if _number.sub(now,"",true) != _number.sub(before,"",true):
		return now
	var current := _number.search_all(now)
	var previous := _number.search_all(before)
	if current.size() != previous.size():
		return now
	for i: int in range(current.size()-1,-1,-1):
		if current[i].get_string() != previous[i].get_string():
			now = _insert(now,current[i].get_end(),previous[i].get_string())
	return now

static func _insert(value: String, at: int, old: String) -> String:
	return value.left(at)+"（原"+old+"）"+value.substr(at)

static func _action(line: Dictionary, previous: Dictionary) -> String:
	var now := clean(str(line.get("do","")))
	var original: Variant = line.get("original",line.get("old",line.get("base")))
	if original == null or str(original).is_empty():
		return _compare(now,clean(str(previous.get("do",""))))
	var first := _number.search(now)
	if first and first.get_string() != str(original):
		return _insert(now,first.get_end(),str(original))
	return now

static func effect(line: Dictionary, previous: Dictionary = {}) -> String:
	var when := clean(str(line.get("on","")))
	var what := _action(line,previous)
	var to := clean(str(line.get("to","")))
	var cap := clean(str(line.get("limit","")))
	if to == "自己":
		to = "这件"
	when = _compare(when,clean(str(previous.get("on",""))))
	cap = _compare(cap,clean(str(previous.get("limit",""))))
	return (when+"  " if when else "")+what+(" → "+to if to else "")+("（"+cap+"）" if cap else "")

static func rows(data: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var lines: Array = data.get("lines",[])
	var before: Array = data.get("original_lines",[])
	for i: int in mini(3,lines.size()):
		var old: Dictionary = before[i] if i < before.size() and before[i] is Dictionary else {}
		out.append(effect(lines[i],old) if lines[i] is Dictionary else clean(str(lines[i])))
	if out.is_empty() and data.get("text"):
		for sentence: String in str(data.text).split("。",false,2):
			out.append(clean(sentence))
	return out

static func describe(value: Variant) -> String:
	if value is Dictionary:
		var title := str(value.get("name",""))
		var detail := str(value.get("text",""))
		return clean(title+("  "+detail if detail else ""))
	return clean(str(value)) if value != null else ""

static func slots(data: Dictionary, stored: int) -> Array[String]:
	var patch: Dictionary = data.get("patched",{})
	var belly: Variant = data.get("belly")
	var content := ""
	if belly is Dictionary and str(belly.get("kind","空")) != "空":
		content = str(belly.get("kind",""))+"  "+describe(belly)
		if int(belly.get("left",-1)) >= 0:
			content += "  还剩 %d 晚" % int(belly.left)
	if stored > 0:
		content += ("，" if content else "")+"攒了 %d" % stored
	var dents := PackedStringArray()
	for entry: Variant in data.get("dents",[]):
		var name := describe(entry)
		if name:
			dents.append(name)
	return [describe(patch.get("mouth")),describe(patch.get("lining",patch.get("wall"))),
		content,describe(patch.get("bottom")),"、".join(dents)]
