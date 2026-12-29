extends RefCounted
## 只排版骨架、引擎给的实算行。不给卡片反推阵容，不以预览改写原卡。

## 引擎（3fec2ca8 起）直接给整句（says），界面只排版上色，不再把新说法换回旧词。
## 15 换词表：族写类型名，档写「N 级」。
const FAMILY_NAMES := {"滚":"滚球","摞":"堆叠","粘":"泥巴","顶":"气泡","溢":"快进","憋":"蓄力","套":"套娃",
	"\u634e":"跑腿","攒":"囤货","晃":"摇摆","捞":"打捞"}

static func family_name(fam: String) -> String:
	return str(FAMILY_NAMES.get(fam,fam))

## 货卡、图鉴第二行：「滚球 · 1 格 · 1 级」。图都撑满图框，占几格靠这句和左下的小方格说。
static func kind_text(card: Dictionary) -> String:
	return "%s · %d 格 · %s" % [family_name(str(card.get("fam",""))),int(card.get("cells",1)),level_name(int(card.get("tier",0)))]

static func level_name(tier: int) -> String:
	return "%d 级" % (clampi(tier,0,3)+1)

## 「N 级解锁：……」那一句。引擎的句子自己以「3 级时：」开头时不再加前缀（不然写成「3 级解锁：3 级时：……」）。
static func star_line(tier_label: String, text: String) -> String:
	if RegEx.create_from_string("^\\s*\\d+\\s*级时").search(text) != null:
		return text
	# 「2 级解锁：改成：放……」两个冒号连着（第八轮试玩）：换成「2 级解锁，改成：放……」
	for head: String in ["改成：","还会：","不再：","多一条：","减到：","加强到："]:
		if text.begins_with(head):
			return "%s解锁，%s" % [tier_label,text]
	return "%s解锁：%s" % [tier_label,text]

## 第六轮试玩一 8：「（58% 效果）」看不懂。里面装着的那件写成「里面那件每次按 58% 的力道跟着触发：……」，
## 别处的写「（按 N% 的力道）」。
static var _inner_rx: RegEx
static var _pct_rx: RegEx
static func clean(value: String) -> String:
	if not value.contains("% 效果"):
		return value
	if _inner_rx == null:
		_inner_rx = RegEx.create_from_string("^(\\s*)里面装的物品也会触发：(.*)（(\\d+)% 效果）(。?)$")
		_pct_rx = RegEx.create_from_string("（(\\d+)% 效果）")
	var m := _inner_rx.search(value)
	if m != null:
		return "%s里面那件每次按 %s%% 的力道跟着触发：%s%s" % [m.get_string(1),m.get_string(3),m.get_string(2),m.get_string(4)]
	return _pct_rx.sub(value,"（按 $1% 的力道）",true)

static func effect(line: Dictionary, _previous: Dictionary = {}) -> String:
	# 变化的原因由 PhraseLive 算在 do 里。不能把换件前的数字再拼到新效果上。
	var when := clean(str(line.get("on","")))
	var what := clean(str(line.get("do","")))
	var to := clean(str(line.get("to","")))
	var cap := clean(str(line.get("limit","")))
	if to == "自己":
		to = "这件"
	return clean((when+"  " if when else "")+what+(" → "+to if to else "")+("（"+cap+"）" if cap else ""))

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

## 第五轮 2：画在对手架子上的卡（看今晚的对手、路边战斗、战前、战斗里点开对手的物品），句子是照那件物品主人写的，
## 「对方」其实是玩家、「我方」是对手。统一在这里换：对方→你，我方→对手。卡片数据带 foe_view 就换，数据本身不改。
const POV_NOUNS := ["物品","圆球","方块","泥巴","气泡","块","桶"]
static var _pov: Array = []
## 先换「我方圆球」「对方的」这种带名词的（写成「它的圆球」「你的」），剩下的「对方」「我方」再换成「你」「它」。
static func pov_pairs() -> Array:
	if _pov.is_empty():
		# 写作线 12-27：「它」读者以为说的是那件物品，对手一边改叫「对手」
		_pov = [["我方的","对手的"],["对方的","你的"]]
		for seg: String in ["内侧","中间","外侧"]:   # 「对方外侧」→「你的外侧」（统筹定的叫法）
			_pov.append(["对方"+seg,"你的"+seg])
			_pov.append(["我方"+seg,"对手的"+seg])
		for n: String in POV_NOUNS:
			_pov.append(["我方"+n,"对手的"+n])
			_pov.append(["对方"+n,"你的"+n])
		_pov.append_array([["对方","你"],["我方","对手"]])
		_pov.append(["每有 1 金币","对手每有 1 金币"])   # 第六轮试玩二 10：对手卡上的钱是它自己的
	return _pov

static func pov_text(text: String) -> String:
	for pair: Array in pov_pairs():
		text = text.replace(pair[0],pair[1])
	return text

## 一整句连标色的位置一起换（「对方」两个字换成「你」一个字，后面的标色往前挪）。
static func pov_row(row: Dictionary) -> Dictionary:
	var text: String = str(row.get("text",""))
	var marks: Array = []
	for m: Variant in row.get("marks",[]):
		marks.append((m as Dictionary).duplicate() if m is Dictionary else m)
	for pair: Array in pov_pairs():
		var at: int = text.find(pair[0])
		while at >= 0:
			var cut: int = pair[0].length()-pair[1].length()
			text = text.substr(0,at)+pair[1]+text.substr(at+pair[0].length())
			for m: Variant in marks:
				if m is Dictionary and int(m.get("at",0)) > at:
					m.at = int(m.at)-cut
			at = text.find(pair[0],at+pair[1].length())
	var out: Dictionary = row.duplicate()
	out.text = text
	out.marks = marks
	return out

## 引擎整句（带标色位置）也照 clean 换说法：把「（N% 效果）」那段挪掉、句头换掉，后面的标色跟着挪。
static func clean_row(row: Dictionary) -> Dictionary:
	var text: String = str(row.get("text",""))
	var fixed: String = clean(text)
	if fixed == text:
		return row
	var marks: Array = []
	for m: Variant in row.get("marks",[]):
		marks.append((m as Dictionary).duplicate() if m is Dictionary else m)
	# 换掉的只有句头和括号两处：括号前的标色按句头长度差挪，括号后的不会有数（括号在句末）
	var head_old: int = text.find("：")
	var head_new: int = fixed.find("：")
	var shift: int = head_new-head_old if text.begins_with("里面装的物品也会触发") or text.strip_edges().begins_with("里面装的物品也会触发") else 0
	var paren: int = text.find("（")
	for m: Variant in marks:
		if m is Dictionary:
			var at: int = int(m.get("at",0))
			var token: String = text.substr(at,int(m.get("len",0)))
			var near: int = -1
			if paren >= 0 and at >= paren:
				near = fixed.find(token)   # 原来标在括号里的数，句头那个百分数上照样标
			else:
				near = fixed.find(token,maxi(0,at+(shift if at > head_old else 0)-2))
			m.at = near if near >= 0 else clampi(at,0,fixed.length())
	var out: Dictionary = row.duplicate()
	out.text = fixed
	out.marks = marks
	return out

static func foe_view(data: Dictionary) -> bool:
	return bool(data.get("foe_view",false))

## 对手卡上讲钱的那句后面补「（它现在有 N 金币）」。
static func foe_money_note(data: Dictionary, text: String) -> String:
	if not text.contains("对手每有 1 金币") or not data.has("foe_money") or text.contains("对手现在有"):
		return text
	return text+"（对手现在有 %d 金币）" % int(data.foe_money)

## 卡上的句子：有 says（引擎整句）就照它，一句一条；没有再退回旧的 lines。
static func says(data: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: Variant in data.get("says",[]):
		if row is Dictionary and str(row.get("text","")) != "":
			var r: Dictionary = clean_row(row)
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
		for sentence: String in str(data.text).split("。",false,2):
			out.append(clean(sentence))
	return out

## 卡头小标签：一直有的本事（不会被减速、有挡板……），引擎给 badges [{text,key}]；老卡没这个字段时按单字标签补。
const BADGE_OF_TAG := {"沿": ["有挡板","挡板"], "尖": ["先戳破气泡","尖刺"], "招": ["对方先选它","嘲讽"], "容": ["大容量","大容量"], "滑": ["不会被减速","防减速"]}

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
		out.append({"text":"里面不能放物品","key":""})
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
			content = (str(belly.kind)+"  "+content).strip_edges()
		if int(belly.get("left",-1)) >= 0:
			content += "  还剩 %d 晚" % int(belly.left)
	# 14 第 1 条：肚子还没开时那一格写「第三天开」（骨架的 belly_lock）。
	# 只有大件才有肚子：1 格的不写「第三天开」（主人 12-27）
	if content.is_empty() and int(data.get("cells",1)) > 1 and str(data.get("belly_lock","") if data.get("belly_lock") != null else "") != "":
		content = str(data.belly_lock)
	if stored > 0:
		if belly is Dictionary and belly.get("kind")=="攒":
			content = "攒了 %d 重量，放出来时一起放下" % stored
		else:
			content += ("，" if content else "")+"攒了 %d 重量" % stored
	var dents := PackedStringArray()
	for entry: Variant in data.get("dents",[]):
		var name := describe(entry)
		if name:
			dents.append(name)
	return [describe(patch.get("mouth")),describe(patch.get("lining",patch.get("wall"))),
		content,describe(patch.get("bottom")),"、".join(dents)]
