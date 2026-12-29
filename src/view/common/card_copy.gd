extends RefCounted
## 只排版骨架、引擎给的实算行。不给卡片反推阵容，不以预览改写原卡。

## 引擎（3fec2ca8 起）直接给整句（says），界面只排版上色，不再把新说法换回旧词。
## 15 换词表：族写类型名，档写「N 级」。
const FAMILY_NAMES := {"滚":"Rolling","摞":"Stacking","粘":"Mud","顶":"Bubbles","溢":"Skipping",
	"憋":"Big Hits","套":"Nesting","捎":"Deliveries","攒":"Coins","晃":"Swinging","捞":"Fishing"}

static func family_name(fam: String) -> String:
	return str(FAMILY_NAMES.get(fam,fam))

## 货卡、图鉴第二行：「滚球 · 1 格 · 1 级」。图都撑满图框，占几格靠这句和左下的小方格说。
static func kind_text(card: Dictionary) -> String:
	var cells := int(card.get("cells",1))
	return "%s · %d %s · %s" % [family_name(str(card.get("fam",""))),cells,"slot" if cells == 1 else "slots",level_name(int(card.get("tier",0)))]

static func level_name(tier: int) -> String:
	return "Level %d" % (clampi(tier,0,3)+1)

static func star_line(tier_label: String, text: String) -> String:
	if text.begins_with("At level "):
		return text
	return "At %s: %s" % [tier_label.to_lower(),text]

static func clean(value: String) -> String:
	return value

static func effect(line: Dictionary, _previous: Dictionary = {}) -> String:
	# 变化的原因由 PhraseLive 算在 do 里。不能把换件前的数字再拼到新效果上。
	var when := clean(str(line.get("on","")))
	var what := clean(str(line.get("do","")))
	var to := clean(str(line.get("to","")))
	var cap := clean(str(line.get("limit","")))
	if to == "self":
		to = "this item"
	return clean((when+"  " if when else "")+what+(" → "+to if to else "")+(" ("+cap+")" if cap else ""))

## 引擎一张卡最多四行（Phrase.MAX_LINES）。on 空着的是接上一行的续行：缩进，不写「什么时候」。
const MAX_LINES := 4
const INDENT := "    "

static func is_follow(lines: Array, i: int) -> bool:
	return i > 0 and lines[i] is Dictionary and str(lines[i].get("on","")).is_empty()

## 第 i 行要画的字。续行带缩进；其余和 effect 一样。
static func line(lines: Array, i: int) -> String:
	var value: Variant = lines[i]
	if not value is Dictionary:
		return clean(str(value))
	return (INDENT if is_follow(lines,i) else "")+effect(value)

## 只换完整的英文代词。单次匹配避免 your 和 their 相互覆盖，保留原卡及关键词标记。
const POV := {"your":"their","their":"your","you":"they","they":"you","them":"you","yours":"theirs",
	"theirs":"yours","you're":"they're","they're":"you're","per coin":"per rival coin"}
static var _pronouns: RegEx

static func pov_text(text: String) -> String:
	return str(pov_row({"text":text}).text)

static func pov_row(row: Dictionary) -> Dictionary:
	if not _pronouns:
		_pronouns = RegEx.create_from_string("(?i)\\b("+"|".join(POV.keys())+")\\b")
	var out := row.duplicate(true)
	var text := str(row.text)
	var hits := _pronouns.search_all(text)
	hits.reverse()
	for hit: RegExMatch in hits:
		var word := hit.get_string()
		var value := str(POV[word.to_lower()])
		if word[0] != word[0].to_lower():
			value = value.left(1).to_upper()+value.substr(1)
		var delta := value.length()-word.length()
		for mark: Variant in out.get("marks",[]):
			if not mark is Dictionary:
				continue
			if int(mark.at) >= hit.get_end():
				mark.at = int(mark.at)+delta
			elif int(mark.at)+int(mark.len) >= hit.get_end():
				mark.len = int(mark.len)+delta
		text = text.left(hit.get_start())+value+text.substr(hit.get_end())
	out.text = text
	return out

static func foe_view(data: Dictionary) -> bool:
	return bool(data.get("foe_view",false))

## 对手卡上讲钱的那句后面补「（它现在有 N 金币）」。
static func foe_money_note(data: Dictionary, text: String) -> String:
	if not text.contains("per rival coin") or not data.has("foe_money") or text.contains("Rival coins: "):
		return text
	return text+" (Rival coins: %d)" % int(data.foe_money)

## 卡上的句子：有 says（引擎整句）就照它，一句一条；没有再退回旧的 lines。
static func says(data: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: Variant in data.get("says",[]):
		if row is Dictionary and str(row.get("text","")) != "":
			var r: Dictionary = row
			if foe_view(data):
				r = pov_row(r)
				r.text = foe_money_note(data,str(r.text))
			out.append(r)
	if out.is_empty():
		for text: String in rows(data):
			out.append({"text":text,"marks":[]})
	return out

static func rows(data: Dictionary) -> Array[String]:
	var out: Array[String] = _rows(data)
	if foe_view(data):
		for i: int in out.size():
			out[i] = foe_money_note(data,pov_text(out[i]))
	return out

static func _rows(data: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var said: Array = data.get("says",[])
	if not said.is_empty():
		for row: Variant in said.slice(0,MAX_LINES):
			out.append(clean(str(row.get("text","")) if row is Dictionary else str(row)))
		return out
	var lines: Array = data.get("lines",[])
	for i: int in mini(MAX_LINES,lines.size()):
		out.append(line(lines,i))
	if out.is_empty() and data.get("text"):
		for sentence: String in str(data.text).split(". ",false,2):
			out.append(clean(sentence))
	return out

## 卡头小标签：一直有的本事（不会被减速、有挡板……），引擎给 badges [{text,key}]；老卡没这个字段时按单字标签补。
const BADGE_OF_TAG := {"沿": ["Wall","挡板"], "尖": ["Spike","尖刺"], "招": ["Bait","嘲讽"], "容": ["Roomy","大容量"], "滑": ["No Slow","防减速"]}

static func badges(card: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if card.get("badges") is Array:
		for b: Variant in card.badges:
			if b is Dictionary:
				out.append({"text":str(b.get("text","")),"key":str(b.get("key",""))})
	else:
		for ch: Variant in card.get("tags",[]):
			if BADGE_OF_TAG.has(str(ch)):
				out.append({"text":BADGE_OF_TAG[str(ch)][0],"key":BADGE_OF_TAG[str(ch)][1]})
	# 第七轮试玩（1001）：套娃类却自己要用里面（抽屉这类），卡头另写一行小字（骨架按 uses_belly 给 no_inner）
	if bool(card.get("no_inner",false)):
		out.append({"text":"Can't hold items","key":""})
	return out

static func describe(value: Variant) -> String:
	if value is Dictionary:
		var title := str(value.get("name",""))
		var detail := str(value.get("text",""))
		return (title+("  "+detail if detail else "")).strip_edges()
	return clean(str(value)) if value != null else ""

static func slots(data: Dictionary, stored: int) -> Array[String]:
	var patch: Dictionary = data.patched if data.get("patched") is Dictionary else {}
	var belly: Variant = data.get("belly")
	var content := ""
	if belly is Dictionary and str(belly.get("kind","空")) not in ["","空","空着"]:
		content = describe(belly)
		if not belly.get("text") and str(belly.kind) not in ["套","攒"]:   # 旧的单字（套、攒）不上卡
			content = (str({"托付":"Delivery","委托":"Delivery"}.get(belly.kind,""))+"  "+content).strip_edges()
		if int(belly.get("left",-1)) >= 0:
			content += "Nights left: %d" % int(belly.left)
	# 14 第 1 条：肚子还没开时那一格写「第三天开」（骨架的 belly_lock）。
	# 只有大件才有肚子：1 格的不写「第三天开」（主人 12-27）
	if content.is_empty() and int(data.get("cells",1)) > 1 and str(data.get("belly_lock","") if data.get("belly_lock") != null else "") != "":
		content = str(data.belly_lock)
	if stored > 0:
		if belly is Dictionary and belly.get("kind")=="攒":
			content = "Saved %d weight. Drops it all at once." % stored
		else:
			content += (", " if content else "")+"Saved %d weight" % stored
	var dents := PackedStringArray()
	for entry: Variant in data.get("dents",[]):
		var name := describe(entry)
		if name:
			dents.append(name)
	return [describe(patch.get("mouth")),describe(patch.get("lining",patch.get("wall"))),
		content,describe(patch.get("bottom")),", ".join(dents)]
