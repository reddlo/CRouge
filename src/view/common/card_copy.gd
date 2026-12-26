extends RefCounted
## 只排版骨架、引擎给的实算行。不给卡片反推阵容，不以预览改写原卡。

const Water := preload("res://src/view/common/cup_text.gd")
const LEGACY := {
	"己方高着":"板歪向对面时", "己方低着":"板歪向我时", "高着时":"板歪向对面时",
	"低着时":"板歪向我时", "往你这边歪":"板歪向我时", "己方":"我", "你":"我",
	"每数一声":"每舀满一瓢", "一截":"一些", "多算一臂":"按再远一段算", "少算一臂":"按近一段算",
	"开口那一段":"正下方那段", "本段":"正下方那段", "同段":"正下方那段",
	"裂开":"劈开", "裂 ":"劈 ", "断声":"断水", "抢声":"抢水"
}
## 15 换词表：族写类型名，档写「N 级」。
const FAMILY_NAMES := {"滚":"滚球","摞":"堆叠","粘":"泥巴","顶":"气泡","溢":"快进","憋":"蓄力","套":"套娃",
	"捎":"跑腿","攒":"存钱","晃":"摇摆","捞":"打捞"}

static func family_name(fam: String) -> String:
	return str(FAMILY_NAMES.get(fam,fam))

static func level_name(tier: int) -> String:
	return "%d 级" % (clampi(tier,0,3)+1)

static var _call := RegEx.create_from_string("数到第([一二三四五0-9]+)声")

static func clean(value: String) -> String:
	for word: String in LEGACY:
		if word in value:
			value = value.replace(word,LEGACY[word])
	if "数到第" in value:
		value = _call.sub(value,"舀满第$1瓢",true)
	return Water.line(value)

static func effect(line: Dictionary, _previous: Dictionary = {}) -> String:
	# 变化的原因由 PhraseLive 算在 do 里。不能把换件前的数字再拼到新效果上。
	var when := clean(str(line.get("on","")))
	var what := clean(str(line.get("do","")))
	var to := clean(str(line.get("to","")))
	var cap := clean(str(line.get("limit","")))
	if to == "自己":
		to = "这件"
	return (when+"  " if when else "")+what+(" → "+to if to else "")+("（"+cap+"）" if cap else "")

## 引擎一张卡最多四行（Phrase.MAX_LINES）。on 空着的是接上一行的续行：缩进，不写「什么时候」。
const MAX_LINES := 4
const INDENT := "　　"

static func is_follow(lines: Array, i: int) -> bool:
	return i > 0 and lines[i] is Dictionary and str(lines[i].get("on","")).is_empty()

## 第 i 行要画的字。续行带缩进；其余和 effect 一样。
static func line(lines: Array, i: int) -> String:
	var value: Variant = lines[i]
	if not value is Dictionary:
		return clean(str(value))
	return (INDENT if is_follow(lines,i) else "")+effect(value)

static func rows(data: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var lines: Array = data.get("lines",[])
	for i: int in mini(MAX_LINES,lines.size()):
		out.append(line(lines,i))
	if out.is_empty() and data.get("text"):
		for sentence: String in str(data.text).split("。",false,2):
			out.append(clean(sentence))
	return out

static func describe(value: Variant) -> String:
	if value is Dictionary:
		var title := str(value.get("name",""))
		var detail := str(value.get("text",""))
		return Water.line((title+("  "+detail if detail else "")).strip_edges())
	return clean(str(value)) if value != null else ""

static func slots(data: Dictionary, stored: int) -> Array[String]:
	var patch: Dictionary = data.patched if data.get("patched") is Dictionary else {}
	var belly: Variant = data.get("belly")
	var content := ""
	if belly is Dictionary and str(belly.get("kind","空")) not in ["","空","空着"]:
		content = describe(belly)
		if not belly.get("text"):
			content = (str(belly.kind)+"  "+content).strip_edges()
		if int(belly.get("left",-1)) >= 0:
			content += "  还剩 %d 晚" % int(belly.left)
	# 14 第 1 条：肚子还没开时那一格写「第三天开」（骨架的 belly_lock）。
	if content.is_empty() and str(data.get("belly_lock","") if data.get("belly_lock") != null else "") != "":
		content = str(data.belly_lock)
	if stored > 0:
		if belly is Dictionary and belly.get("kind")=="攒":
			content = "攒了 %d，倒出来时一起落" % stored
		else:
			content += ("，" if content else "")+"攒了 %d" % stored
	var dents := PackedStringArray()
	for entry: Variant in data.get("dents",[]):
		var name := describe(entry)
		if name:
			dents.append(name)
	return [describe(patch.get("mouth")),describe(patch.get("lining",patch.get("wall"))),
		content,describe(patch.get("bottom")),"、".join(dents)]
