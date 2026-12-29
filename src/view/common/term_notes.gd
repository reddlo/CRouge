extends RefCounted
## 读词和记次分开。调用方缓存本次展示的两行，真正画出来再记一次，第三张不会半途换字。

const PATH := "res://data/story/terms.json"
const LIMIT := 3
static var _terms: Dictionary = {}
static var _seen: Dictionary = {}
## 这一局卡上出现过的全部词（不受脚注两行、三张的限制）。
static var _met: Dictionary = {}

static func lines(card: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for key: String in _keys(card):
		var row: Dictionary = _terms[key]
		out.append(str(row.show)+"  "+str(row.text))
	return out

## 一个词的整句解释「挡板　圆球滚到这里会停下」，没有这个词给空串（卡头小标签悬停用）。
static func text_of(key: String) -> String:
	if _terms.is_empty():
		_load()
	if not _terms.has(key):
		return ""
	var row: Dictionary = _terms[key]
	return str(row.show)+"  "+str(row.text)

## 这一局碰到过的词（词表默认只列这些，14 第 8 条），和词脚注同一份计数。
static func met() -> Array[String]:
	var out: Array[String] = []
	for key: String in _met:
		out.append(key)
	return out

## 卡上要出脚注的那几个词的键，和 lines() 同序。
static func keys(card: Dictionary) -> Array[String]:
	return _keys(card)

## 新开一局时清零。
static func reset() -> void:
	_seen.clear()
	_met.clear()

static func mark_seen(card: Dictionary) -> void:
	# 同名物品换格、升一档、重画、换个 uid，仍然只算一张。
	var id := str(card.get("id",card.get("name","")))
	if id.is_empty():
		return
	if _terms.is_empty():
		_load()
	var terms: Array = card.get("terms",[]).duplicate()
	# 卡上出现「委托」（肚里装着别人托的、或效果写到委托）时带上它的解释（主人 12-27）
	var belly: Variant = card.get("belly")
	var quest_here: bool = (belly is Dictionary and str(belly.get("kind","")) in ["托付","委托"]) or str(card.get("quest","")) != ""
	if not quest_here:
		for row: Variant in card.get("says",[]):
			if row is Dictionary and str(row.get("text","")).to_lower().contains("deliver"):
				quest_here = true
	if quest_here and not terms.has("委托"):
		terms.push_front("委托")
	for raw: Variant in terms:
		if _terms.has(str(raw)):
			_met[str(raw)] = true
	for key: String in _keys(card):
		if not _seen.has(key):
			_seen[key] = {}
		_seen[key][id] = true

static func _keys(card: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if _terms.is_empty():
		_load()
	var terms: Array = card.get("terms",[]).duplicate()
	# 卡上出现「委托」（肚里装着别人托的、或效果写到委托）时带上它的解释（主人 12-27）
	var belly: Variant = card.get("belly")
	var quest_here: bool = (belly is Dictionary and str(belly.get("kind","")) in ["托付","委托"]) or str(card.get("quest","")) != ""
	if not quest_here:
		for row: Variant in card.get("says",[]):
			if row is Dictionary and str(row.get("text","")).to_lower().contains("deliver"):
				quest_here = true
	if quest_here and not terms.has("委托"):
		terms.push_front("委托")
	for raw: Variant in terms:
		var key := str(raw)
		if not _terms.has(key) or out.has(key) or _seen.get(key,{}).size()>=LIMIT:
			continue
		out.append(key)
		if out.size()==2:
			break
	return out

static func _load() -> void:
	var source := JSON.new()
	if source.parse(FileAccess.get_file_as_string(PATH))!=OK:
		push_error("%s 第 %d 行 %s" % [PATH,source.get_error_line(),source.get_error_message()])
		return
	if not source.data is Dictionary or not source.data.get("terms") is Dictionary:
		push_error(PATH+" 缺少 terms 词表")
		return
	for key: String in source.data.terms:
		var row: Variant = source.data.terms[key]
		if not row is Dictionary or not row.get("show") is String or not row.get("text") is String:
			push_error(PATH+" 的 "+key+" 缺少 show 或 text")
			continue
		_terms[key] = row
