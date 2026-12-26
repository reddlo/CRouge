## 句子生成：把一件物品某一档的效果，按 data/parts/*.json 的说法拼成卡片要的 lines（契约四的卡片）。
## 每个「口」一行：{on 什么时候, do 做什么, to 落在哪/对谁, limit 限制}。至多三行，每行四段合起来不超过 22 个字。
## 数字全由编好的物品给出，不手写。只读数据，不碰节点。
class_name Phrase
extends RefCounted

const T := preload("res://src/rules/types.gd")
const IO := preload("res://src/rules/data_io.gd")
const CatalogT := preload("res://src/rules/catalog.gd")

const MAX_LINES := 4
const INNER_ON := "肚里那件跟着"
const MAX_CHARS := 22
const CN_NUM := ["零", "一", "两", "三", "四", "五", "六", "七", "八", "九", "十"]
const CN_ORD := ["零", "一", "二", "三", "四", "五", "六", "七", "八", "九", "十"]

const SHAPE_CARD := ["方块", "圆块", "软泥", "气"]   # 卡上写全名（试玩二第三节）
const SHAPE_TERM := ["方", "圆", "软", "气"]          # 词表的键（data/story/terms.json）
const TAG_TERMS := ["沿", "尖", "招", "容", "滑"]
## 对象随场上变的物品目标：照做这类不写折好的力道（审查二 卡面 11）
const DYNAMIC_WHO := ["fullest", "slowest", "opp_fast1", "opp_fast2", "opp_fast3", "opp_full", "opp_outer", "actor"]
const TAG_SAYS := ["正下方那段我的圆块滚不出去", "落块先戳破底下的气", "对面点名先点它", "套进去的多出五成力，至多十五成", "糊不上"]

static var _parts: Dictionary = {}
## 这一次拼卡的场合：every 多久一次，here 正下方那段怎么写，arms 三段的臂，terms 卡上用到的词。
static var _cx: Dictionary = {}


static func parts() -> Dictionary:
	if _parts.is_empty():
		for name in ["actions", "triggers", "conditions", "targets"]:
			_parts[name] = IO.load_json("res://data/parts/%s.json" % name)
	return _parts


## 物品表里的一件（还没上架：不写段和倍数，多久一次按它本来的秒数）。
static func item_lines(id: String, tier: int) -> Array:
	return item_card(id, tier).get("lines", [])


## 同上，带卡上用到的词：{lines, terms}。
static func item_card(id: String, tier: int) -> Dictionary:
	var c: T.Compiled = CatalogT.default_catalog().get_c(id, tier)
	return {"lines": [], "terms": []} if c == null else card_of(c)


## 现拼的定义（换过件的）。
static func def_lines(def: Dictionary, tier: int) -> Array:
	return card_of(CatalogT.default_catalog().get_def(IO.norm(def), tier)).get("lines", [])


## 唯一的出口：静态卡（物品表、现拼的定义）和实算卡（PhraseLive）都从这里拼，写法只有一种。
## cx 是场合（见 _cx）；没给的按「还没上架」写。返回 {lines, terms}。
static func card_of(c: T.Compiled, ov: Array = [], inner: T.Compiled = null, inner_ov: Array = [], cx: Dictionary = {}) -> Dictionary:
	_cx = cx.duplicate()
	_cx["terms"] = []
	if not _cx.has("every"):
		_cx["every"] = "每 %d 秒" % c.secs
	if not _cx.has("tags"):
		_cx["tags"] = c.tags
	var lines := lines_of(c, ov, inner, inner_ov)
	var falls := c.abils.any(func(a): return a.acts.any(func(x): return x["a"] in ["fall", "glue_fall", "fall_as", "dump", "fish"]))
	for k in TAG_TERMS.size():                    # 带沿、带尖这类本事也写在卡上，有空行才占一行
		if TAG_TERMS[k] == "尖" and not falls:     # 不落块的，带尖也用不上，不写
			continue
		if TAG_TERMS[k] == "容" and _cx.get("inner_fixed", false):   # 弯里弯给定了力道，容不起作用
			continue
		if T.has_tag(int(_cx["tags"]), TAG_TERMS[k]) and lines.size() < MAX_LINES:
			lines.append({"on": "带" + TAG_TERMS[k], "do": TAG_SAYS[k], "to": "", "limit": ""})
	if c.abils.any(func(a): return a.on == "full"):
		_term("接雨")
	for k in TAG_TERMS.size():
		if T.has_tag(int(_cx["tags"]), TAG_TERMS[k]) and (TAG_TERMS[k] != "尖" or falls):
			_term(TAG_TERMS[k])
			if TAG_TERMS[k] == "尖":                 # 带尖：落块先戳破底下的气
				_term("戳气")
	if inner != null:
		_term("套")
		_term("出几成力")
	for k in term_hits(lines):                    # 卡上出现、词表里有的词，一个不漏（词脚注用）
		_term(k)
	return {"lines": lines, "terms": _cx["terms"]}


const TERMS_PATH := "res://data/story/terms.json"
## 一个字的词容易撞上别的意思，只认这些写法（「正下方」不是方块，「板底」不是物品的底，「每块钱」才是钱块）。
const TERM_ONLY := {"块": "块钱", "方": "方(?=块|堆)", "圆": "圆(?=块|堆)", "软": "软(?=泥)",
	"底": "(?<!板)底(?!下)", "口": "(?<!开)口", "推": "推(?!迟)", "倒": "倒(?!流)"}
static var _term_keys: Array = []
static var _term_re: Dictionary = {}


## 一张卡的字里出现了词表（data/story/terms.json）的哪些词。长词先认，认过的字不再算进短词
## （「外侧邻居」不再算「外侧」「邻居」）；一个字的词按 TERM_ONLY 的写法认。
static func term_hits(lines: Array) -> Array:
	if _term_keys.is_empty() and FileAccess.file_exists(TERMS_PATH):
		var got: Variant = IO.load_json(TERMS_PATH)
		if got is Dictionary:
			_term_keys = got.get("terms", {}).keys()
			_term_keys.sort_custom(func(a, b): return a.length() > b.length())
			for k in TERM_ONLY:
				_term_re[k] = RegEx.create_from_string(TERM_ONLY[k])
	var text := ""
	for l in lines:
		text += "%s／%s／%s／%s／" % [l["on"], l["do"], l["to"], l["limit"]]
	var out: Array = []
	for k in _term_keys:
		var key: String = k
		var hit := -1
		if _term_re.has(key):
			var m: RegExMatch = _term_re[key].search(text)
			hit = -1 if m == null else m.get_start()
		else:
			hit = text.find(key)
		if hit < 0:
			continue
		out.append(key)
		text = text.replace(key, "＿".repeat(key.length())) if not _term_re.has(key) else text
	return out


static func _term(key: String) -> void:
	if _cx.has("terms") and not key in _cx["terms"]:
		_cx["terms"].append(key)


static func _terms_of(entry: Dictionary) -> void:
	for k in entry.get("terms", []):
		_term(k)


## ov[i][k] 是第 i 个口第 k 个动作「现在真会是多少」（phrase_live.gd 算），没有就照物品表的数。
## inner 是肚里套着的那件：它接满时的口另起一行，写成「肚里那件跟着」，数是折后的。
static func lines_of(c: T.Compiled, ov: Array = [], inner: T.Compiled = null, inner_ov: Array = []) -> Array:
	var rows: Array = []
	var flaw := _flaw_text(c)
	for i in c.abils.size():
		var ab: T.Ability = c.abils[i]
		if ab.on == "full" and c.mode == T.MODE_HOLD:   # 憋着不响的：接满那几条永远不做，不写（审查二 卡面 7）
			continue
		var row := _ability_row(ab, ov[i] if i < ov.size() else [])
		if ab.on == "full" and flaw != "":            # 头几次不算、每回轻几成写在头一条接满的口上
			row["limit"] = flaw if row["limit"] == "" else "%s，%s" % [row["limit"], flaw]
			flaw = ""
		rows.append(row)
	if inner != null:
		for i in inner.abils.size():
			var ab: T.Ability = inner.abils[i]
			if ab.on != "full":
				continue
			var row := _ability_row(ab, inner_ov[i] if i < inner_ov.size() else [])
			row["trig"] = INNER_ON
			row["on"] = INNER_ON if row["short"] == "" else "%s，%s" % [INNER_ON, row["short"]]
			rows.append(row)
	while rows.size() > MAX_LINES and _merge_pair(rows, true):
		pass
	while rows.size() > MAX_LINES and _merge_pair(rows, false):
		pass
	while rows.size() > MAX_LINES and _merge_numbers(rows):
		pass
	_fit(rows)
	var out: Array = []
	for r in rows:
		var line := _render(r)
		line["_mod"] = r.get("mod", [])
		var same: Dictionary = {}
		for o in out:                              # 只差「第几次」的并成一行：四次里来三回
			if o["on"] == line["on"] and o["do"] == line["do"] and o["to"] == line["to"] and o["limit"] == line["limit"] \
					and not o["_mod"].is_empty() and not line["_mod"].is_empty() and o["_mod"][0] == line["_mod"][0]:
				same = o
		if not same.is_empty():
			same["_mod"] = same["_mod"] + [line["_mod"][2]]
			continue
		out.append(line)
	for o in out:
		_say_mod(o)
		o.erase("_mod")
	return _split_long(out)


## 毛病写在卡上：头 N 次不算（dry）、每回轻几成（fade）。上了架的按这一件身上的（凹痕会加、卸了会去），
## 没上架的按物品表（审查二 卡面 7）。
static func _flaw_text(c: T.Compiled) -> String:
	var out := PackedStringArray()
	var dry: int = int(_cx.get("dry", c.dry))
	var fade: int = int(_cx.get("fade", c.fade))
	if dry > 0:
		out.append("头%s次不算" % _cn(dry))
	if fade > 0:
		out.append("每回轻%s" % cheng(fade))
	return "，".join(out)


const MOD_TOKEN := "<mod>"


## 「每几次来一回」怎么写（卡面不出现「响」）：_mod 是 [每几次, 是不是接满引动, 第几次…（并过的有多个）]。
## 接满引动的只来一回：按此刻快慢写「每 18 秒」；四次来三回：「每 6 秒，第四次空过」；
## 别的事引动的只来一回：「每第三次」。
static func _say_mod(line: Dictionary) -> void:
	var lim := str(line["limit"])
	if not lim.contains(MOD_TOKEN):
		return
	var m: Array = line["_mod"]
	var a: int = m[0]
	var full: bool = m[1]
	var bs: Array = m.slice(2)
	var head := ""
	var rest := ""
	var on := str(line["on"])
	if bs.size() >= a:
		pass
	elif bs.size() == 1:
		var re := RegEx.create_from_string("^每 ([0-9]+(?:\\.[0-9])?) 秒")
		var hit := re.search(on)
		if full and hit:
			var t10 := int(round(float(hit.get_string(1)) * 10.0)) * a
			on = re.sub(on, "每 %s 秒" % _frac(t10, 10))
		else:
			head = "每第%s次" % CN_ORD[mini(a, 10)]
	else:                                       # 并过的：写哪几次空过，「第二、四次空过」
		var skips := PackedStringArray()
		for k in range(1, a + 1):
			if not bs.any(func(x): return int(x) % a == k % a):
				skips.append(CN_ORD[mini(k, 10)])
		head = "第%s次空过" % "、".join(skips)
	if head != "":
		on = "%s，%s" % [on, head] if on != "" else head
	line["on"] = on
	var parts_ := PackedStringArray()
	for x in lim.split("，"):
		if x == MOD_TOKEN:
			if rest != "":
				parts_.append(rest)
		elif x != "":
			parts_.append(x)
	line["limit"] = "，".join(parts_)


## 一行超 22 字、卡上还有空行：拆成两行（第二行 on 空着，是接着上一行的）。
## 去掉限制就不超的，限制挪到第二行；否则第一行写什么时候和限制，第二行写做什么、落哪。
static func _split_long(lines: Array) -> Array:
	var k := 0
	while k < lines.size() and lines.size() < MAX_LINES:
		var l: Dictionary = lines[k]
		if line_len(l) > MAX_CHARS and str(l["on"]) != "" and str(l["do"]) != "":
			var bare := {"on": l["on"], "do": l["do"], "to": l["to"], "limit": ""}
			if str(l["limit"]) != "" and line_len(bare) <= MAX_CHARS:
				lines[k] = bare
				lines.insert(k + 1, {"on": "", "do": "", "to": "", "limit": l["limit"]})
			else:
				lines[k] = {"on": l["on"], "do": "", "to": "", "limit": l["limit"]}
				lines.insert(k + 1, {"on": "", "do": l["do"], "to": l["to"], "limit": ""})
			k += 2
		else:
			k += 1
	return lines


## 一行四段合起来几个字（空格不算字）。
static func line_len(line: Dictionary) -> int:
	var n := 0
	for key in ["on", "do", "to", "limit"]:
		n += str(line[key]).replace(" ", "").length()
	return n


# ---------- 一个口 ----------
# 一行（row）在拼好之前是：on、trig（不带条件的触发）、short（条件的短说法）、
# segs（每个动作一段 {do, to, limit}）、limit（每场几次这类）、bare（省掉默认的「正下方」）。

static func _ability_row(ab: T.Ability, ovs: Array = []) -> Dictionary:
	var trig := _trigger_text(ab)
	var shorts := PackedStringArray()
	for code in ab.cond:
		var name: String = T.CONDITIONS[code]
		var cd: Dictionary = parts()["conditions"].get(name, {})
		shorts.append(cd.get("short", cd.get("cn", name)))
		_terms_of(cd)
	var on := trig if shorts.is_empty() else "%s，%s" % [trig, "且".join(shorts)]
	var segs: Array = []
	for k in ab.acts.size():
		var act: Dictionary = ab.acts[k]
		var said := _act_text(act, ovs[k] if k < ovs.size() else {})
		segs.append({"do": said["do"], "to": "" if said["obj_used"] else _act_target(act), "limit": said["limit"]})
	var limits := PackedStringArray()
	if ab.mod_a:
		limits.append(MOD_TOKEN)
	if ab.max_uses:
		limits.append("每场%s次" % _cn(ab.max_uses))
	return {"on": on, "trig": trig, "short": "且".join(shorts), "segs": segs, "limit": "，".join(limits),
		"bare": false, "mod": [ab.mod_a, ab.on == "full", ab.mod_b] if ab.mod_a else []}


static func _render(r: Dictionary) -> Dictionary:
	var segs: Array = r["segs"]
	var to0: String = segs[0]["to"]
	var dos := PackedStringArray()
	var limits := PackedStringArray()
	if r["limit"] != "":
		limits.append(r["limit"])
	var mixed := false
	for sg in segs:
		mixed = mixed or str(sg["to"]) != to0
	for k in segs.size():
		var sg: Dictionary = segs[k]
		var to: String = sg["to"]
		if mixed:                                   # 对象不同就各写各的，免得「→ 外侧邻居」像是管整行
			dos.append(sg["do"] if to == "" else "%s → %s" % [sg["do"], to])
		else:
			dos.append(sg["do"])
		if sg["limit"] != "":
			limits.append(sg["limit"])
	if mixed:
		to0 = ""
	pass
	var limit := "，".join(limits)
	var on: String = r["on"]
	var text := "，".join(dos)
	if r.get("tight", false):                      # 还长：写短一点
		limit = limit.replace("每场", "限").replace("加的至多", "至多")
		for k in TIGHT:
			on = on.replace(k, TIGHT[k])
			text = text.replace(k, TIGHT[k])
			to0 = to0.replace(k, TIGHT[k])
	return {"on": on, "do": text, "to": to0, "limit": limit}


## 一行还超 22 字时换的短说法。
const TIGHT := {"板歪向对面时": "歪向对面时", "板歪向我时": "歪向我时", "板没歪向我时": "没歪向我时",
	"攒进肚里": "攒", "倒出肚里的成": "倒成", "抖肚里那件": "抖一下", "最重一堆": "最重的",
	"那堆上再落": "那堆再落", "每舀满一瓢": "每满一瓢", "舀满第": "满第", "，是圆块": "，圆块",
	"对面那件": "对面", "按再远一段算": "远算一段", "按近一段算": "近算一段", "下一块落我正下方": "下块落我这"}


## 几个触发并成一行：「板刚歪向我、板刚放平」写成「板刚歪向我、放平」。
static func join_on(a: String, b: String) -> String:
	if a == b:                                    # 同一件同一件事的几条口：触发只写一遍
		return a
	var k := 0
	while k < mini(a.length(), b.length()) - 1 and a[k] == b[k]:
		k += 1
	return "%s、%s" % [a, b.substr(k) if k >= 2 else b]


## 太长就先省掉默认的「正下方」，还长、而且行数没满，就在动作之间拆开，后一半写「随后」。
static func _fit(rows: Array) -> void:
	var k := 0
	while k < rows.size():
		var r: Dictionary = rows[k]
		var segs: Array = r["segs"]
		if rows.size() < MAX_LINES and segs.size() > 1 and line_len(_render(r)) > MAX_CHARS:
			var keep := segs.size() - 1
			while keep > 1 and line_len(_render(_with_segs(r, segs.slice(0, keep)))) > MAX_CHARS:
				keep -= 1
			var rest := {"on": "随后", "trig": "随后", "short": "", "segs": segs.slice(keep), "limit": "", "bare": false}
			r["segs"] = segs.slice(0, keep)
			rows.insert(k + 1, rest)
		k += 1
	pass                                          # 不再换短说法：同一条效果只许一种写法（试玩二第 17 条）


static func _with_segs(r: Dictionary, segs: Array) -> Dictionary:
	var c := r.duplicate()
	c["segs"] = segs
	return c


static func _trigger_text(ab: T.Ability) -> String:
	if ab.on == "full":
		return str(_cx.get("every", "接满"))
	var tr: Dictionary = parts()["triggers"].get(ab.on, {})
	_terms_of(tr)
	var cn: String = tr.get("card", tr.get("cn", ab.on))
	if cn.contains("{nth}"):
		cn = cn.replace("舀满第{nth}瓢", "每舀满一瓢") if ab.nth == 0 else cn.replace("{nth}", CN_ORD[mini(ab.nth, 10)])
	elif ab.nth > 0:                            # 没有 {nth} 的（每次涨水）：写成「第五次涨水」
		var nth := "第%s次" % CN_ORD[mini(ab.nth, 10)]
		cn = nth + cn.substr(2) if cn.begins_with("每次") else nth + cn
	return cn


static func _cn(n: int) -> String:
	return CN_NUM[n] if n >= 0 and n <= 10 else str(n)


## 动作说成什么。返回 {do, limit}。
static func _act_text(act: Dictionary, live: Dictionary = {}) -> Dictionary:
	var kind: String = act["a"]
	var pa: Dictionary = parts()["actions"].get(kind, {})
	_terms_of(pa)
	var tpl: String = pa.get("card", pa.get("cn", kind))
	var n: int = live.get("n", act.get("n", 0))
	var has_per: bool = act.has("per") and not live.get("resolved", false)   # 按什么算的已经算成数了
	var unit: String = pa.get("unit", "")
	var limits := PackedStringArray()
	if kind == "tide" and n < 0:
		tpl = pa.get("card_neg", tpl)
		n = -n
	if kind == "pour" and act.get("use", "") == "own":
		tpl = pa.get("card_own", tpl)
	if kind == "prick" and n:
		tpl = pa.get("card_n", tpl)
	if act.get("side", "") == "opp" and pa.has("card_opp"):
		tpl = pa["card_opp"]
	if act.get("pull", 0) and pa.has("card_pull"):
		tpl = pa["card_pull"]
	if act.has("set") and pa.has("card_" + str(act["set"])):
		tpl = pa["card_" + str(act["set"])]
	if has_per and not act.has("k10") and not act.has("top") and pa.has("card_per"):
		tpl = pa["card_per"]
	if kind == "copy" and act.get("who", "in") in DYNAMIC_WHO and pa.has("card_dyn"):
		tpl = pa["card_dyn"]                          # 照谁随场变：写上限，不写折好的力道（审查二 卡面 11）
	if int(act.get("ticks", 0)) >= _rule("end_tick") and pa.has("card_whole"):
		tpl = pa["card_whole"]                        # 不短于一场的写「整场」（审查二 卡面 5）
	if live.has("tpl") and pa.has(live["tpl"]):
		tpl = pa[live["tpl"]]
		unit = ""                                     # 换了说法（照它落方块 N），N 是分量不是几成
	if pa.has("limit"):
		limits.append(str(pa["limit"]).replace("{n}", _unit(n, unit)))
	var n_text := _unit(n, unit)                     # 水按滴算，大数不是「全部」（审查二 卡面 5）
	var head := ""
	var tail := ""
	if has_per:
		var per: Dictionary = parts()["targets"]["per"].get(act["per"], {"k": act["per"] + " +{k}", "p": act["per"] + " {p}%"})
		if act.has("k10"):
			var k10 := int(live.get("k10", act["k10"]))
			var div: int = {"cup": 1000, "sec": 10, "call": 10}.get(unit, 1)
			var k_text := str(k10 / 10) if k10 >= 100 and div == 1 else _frac(k10, 10 * div)
			tail = "，" + str(per["k"]).replace("{k}", k_text)
		elif act.has("top"):
			tail = "，" + _take_text(per, int(act["take_pct"]), unit)
			limits.append("加的至多 %s%s" % [_unit(int(act["top"]), unit), _unit_word(unit)])
		else:
			head = str(per.get("pre", ""))
			n_text = str(per["p"]).replace("{p}%", cheng(int(act["take_pct"]))).replace("{p}", str(act["take_pct"]))
			limits.append("至多 %s" % _unit(n, unit))
		if act.has("per_max") and not (act["per"] == "money" and int(act["per_max"]) >= 20):
			var pm: Dictionary = parts()["targets"]["per_max"]
			limits.append(str(pm.get(act["per"], pm.get("_", "至多算 {m}"))).replace("{m}", str(act["per_max"])))
	if head != "" or not n_text.is_valid_int() and not n_text.is_valid_float() and n_text != "半":
		tpl = tpl.replace(" {n} ", "{n}").replace(" {n}", "{n}")
	var obj_used := tpl.contains("{obj}") or (tpl.contains("{who}") and kind != "copy")   # 对象写进句子了，「→」那栏就空着
	var text := tpl.replace("{n}", n_text).replace("{obj}", _act_target(act) if tpl.contains("{obj}") else "").replace("{ticks}", _unit(int(act.get("ticks", 0)), "sec"))
	var shape: int = live.get("shape", act.get("shape", 0))
	if text.contains("{shape}"):
		_term(SHAPE_TERM[shape])
	text = text.replace("{shape}", SHAPE_CARD[shape])
	if act.get("to", null) is int:
		_term(SHAPE_TERM[act["to"]])
	text = text.replace("{to}", SHAPE_CARD[act["to"]] if act.get("to", null) is int else "")
	text = text.replace("{dir}", "里" if act.get("dir", "in") == "in" else "外")
	text = text.replace("{tag}", str(act.get("tag", "")))
	var who_name := _item_name(act.get("who", _default_who(kind)))
	text = text.replace("{who}", who_name if who_name != "" else "自己")   # 句子里的「自己」不能空着（审查二 卡面 6）
	text = text.replace("{give}", str(T.fdiv(n * int(act.get("give", 50)), 100)))
	text = text.replace("{kk}", str(live.get("kk", _frac(int(act.get("k10", 0)), 10))))
	text = text.replace("{k}", str(parts()["targets"].get("traits", {}).get(act.get("k", ""), act.get("k", ""))))
	var own_default := "own" if kind == "prick" else "opp"
	text = text.replace("{side}", "我" if act.get("side", own_default) == "own" else "对面")
	if live.has("why"):                         # 改过的数写明谁改的：「灌 0.7 杯（出七成力）」
		tail += "（%s）" % live["why"]
	if kind == "goo" and (not has_per or act.has("k10")):
		var cap := _rule("goo_cap")                  # 一团至多 5 秒，多的当场落成软泥（审查二 卡面 3）
		if n > cap:
			var more := "多的 %s 秒落成软泥" % _unit(n - cap, "sec")
			limits.append(more + tail if tail.begins_with("，") else more)
			text = text.replace(n_text, _unit(cap, "sec"))
			tail = "" if tail.begins_with("，") else tail
		elif has_per:
			limits.append("一团至多 %s 秒，多的落成软泥" % _unit(cap, "sec"))
	if act.get("seg", "") in ["spread", "ends"] and kind in ["fall", "gas", "glue_fall", "fall_as"]:
		text = text.replace(" " + n_text, "共 " + n_text)   # 分几段落的写总数，段名那栏写「平分」（审查二 卡面 8）
	if kind == "dump" and act.get("who", "self") != "self":
		text = "让%s%s" % [who_name, text]
	return {"do": head + text + tail, "limit": "，".join(limits), "obj_used": obj_used}


## 百分数一律写几成：50 → 五成，85 → 八成半，12 → 一成多，8 → 不到一成，150 → 十五成。
static func cheng(p: int) -> String:
	if p <= 0:
		return "%d%%" % p
	if p < 10:
		return "不到一成"
	var t := p / 10
	var head := _cn(t) if t <= 10 else _cn2(t)
	if p % 10 == 0:
		return head + "成"
	return head + ("成半" if p % 10 == 5 else "成多")


static func _cn2(n: int) -> String:
	if n <= 10:
		return _cn(n)
	if n < 20:
		return "十" + CN_ORD[n - 10]
	if n < 100:
		return CN_ORD[n / 10] + "十" + (CN_ORD[n % 10] if n % 10 else "")
	return str(n)


static func _unit(n: int, unit: String) -> String:
	match unit:
		"pct":
			return cheng(n)
		"cup":
			return _frac(n, 1000)
		"sec":
			return _frac(n, 10)
		"call":
			if n == 5:
				return "半"
			return _cn(n / 10) if n % 10 == 0 else _frac(n, 10)
	return str(n)


static func _unit_word(unit: String) -> String:
	return {"cup": " 杯", "sec": " 秒"}.get(unit, "")


static func _rule(key: String) -> int:
	return int(CatalogT.default_catalog().rules.get(key, 0))


## 「加上几成」跨单位时（方堆的分量折成水、肚里的分量折成秒），写成「每 100 份 +0.9 杯」（审查二 卡面 5）。
static func _take_text(per: Dictionary, take: int, unit: String) -> String:
	var k_tpl := str(per.get("k", ""))
	if unit in ["cup", "sec"] and k_tpl.contains("每份"):
		var base := 100 if unit == "cup" else 10
		var raw := T.fdiv(take * base, 100)
		return k_tpl.replace("每份", "每 %d 份" % base).replace("{k}", _unit(raw, unit) + _unit_word(unit))
	return "+" + str(per["p"]).replace("{p}%", cheng(take)).replace("{p}", str(take))


static func _frac(n: int, per: int) -> String:
	if n % per == 0:
		return str(n / per)
	var tenth := n * 10 / per
	if tenth % 10 == 0:
		return str(tenth / 10)
	return "%d.%d" % [tenth / 10, tenth % 10]


## 动作落在哪、对谁。
static func _act_target(act: Dictionary) -> String:
	var kind: String = act["a"]
	var tg: Dictionary = parts()["targets"]
	match kind:
		"fall", "dump", "fish", "fall_as", "glue_fall":
			if kind == "dump" and act.get("who", "self") != "self":
				return "各自正下方"
			if act.get("slip", 0):
				return "%s，%s" % [str(_cx.get("here", "正下方")), tg["land"].get("slip", "板歪向我时落外一段")]
			var seg_name: String = act.get("seg", "here")
			if seg_name == "here":
				return str(_cx.get("here", "正下方"))
			if seg_name in ["near", "mid", "tip"] and _cx.has("arms"):
				var k := ["near", "mid", "tip"].find(seg_name)
				_term("臂")
				return "我%s ×%d" % [tg["land"][seg_name], _cx["arms"][k]]   # 读者二轮：没写是谁那头
			return tg["land"].get(seg_name, "")
		"gas":
			var own: bool = act.get("side", "") == "own"
			var seg: String = act.get("seg", "heavy")
			if seg == "heavy":
				return "我最重处" if own else "对面最重处"
			if seg == "here":
				return "正下方那段" if own else "对面同一段"
			if seg == "spread":
				return "我三段" if own else "对面三段"
			return ("我" if own else "对面") + str(tg["land"].get(seg, ""))
		"knock", "push", "turn", "nail", "crack", "swallow":
			return pile_text(act.get("pile", {}), "opp")
		"gather":
			return pile_text(act.get("pile", {}), "own")
		"grow":
			return "那一堆"
		"swap":
			return "开口那段"
		"arm_up", "arm_down":
			var seg: String = act.get("seg", "tip")
			var opp: bool = kind == "arm_down"         # 按近一段算动的总是对面那头（审查二 卡面 6）
			if seg == "here":
				return "对面同一段" if opp else "正下方那段"
			if seg == "heavy":
				return "对面最重处" if opp else "我最重处"
			return ("对面" if opp else "") + str(tg["land"].get(seg, seg))
		"drain":
			return _item_name(act.get("from", "front"))
		"stash", "cut", "rush", "tide", "prick", "rollall", "roll_out", "roll_clock", "trait", "deepen", "prop", "lend":
			return ""
		"carry":
			return pile_text(act.get("pile", {}), "own")
		"puff":
			var seg3: String = act.get("seg", "heavy")
			return "对面最重处" if seg3 == "heavy" else "对面" + str(tg["land"].get(seg3, "这段"))
		"gas_drift":
			return "我的气" if act.get("side", "opp") == "own" else "对面的气"
		"pin":
			var seg2: String = act.get("seg", "here")
			if act.get("side", "own") == "own":
				return "正下方那段" if seg2 == "here" else "我" + str(tg["land"].get(seg2, seg2))
			return "对面" + ("同一段" if seg2 == "here" else str(tg["land"].get(seg2, seg2)))
	if kind in ["hand", "hurry"]:                   # 对象写进句子里了（「催外侧邻居马上动一次」）
		return ""
	if kind == "copy":                              # 照做的块落在自己正下方
		return str(_cx.get("here", "正下方"))
	var who: String = act.get("who", _default_who(kind))
	if who == "self" and kind in ["goo", "lid", "open", "wipe", "pour"]:
		return "自己"
	return _item_name(who)


static func _default_who(kind: String) -> String:
	if kind in ["again", "pour", "goo", "lid", "open", "mortar", "hurry", "hand"]:
		return "out"
	if kind in ["tag", "wipe", "stack_on"]:
		return "sides"
	if kind == "copy" or kind == "seat":
		return "in"
	if kind == "weaken":
		return "front"
	return "self"


static func _item_name(key: String) -> String:
	var tg: Dictionary = parts()["targets"]
	var card: Dictionary = tg.get("card_items", {})
	if card.has(key):
		return str(card[key])
	return str(tg["items"].get(key, key))


## 块堆的说法：〈己方|对面〉〈这一段|近段|中段|梢段|中梢段〉最〈重|轻〉〈一堆|的方圆软〉
static func pile_text(spec: Variant, default_side: String) -> String:
	if spec is String:
		return "那一堆"
	var side: String = spec.get("side", default_side)
	var seg: String = spec.get("seg", "any")
	var seg_cn: String = {"here": "正下方", "near": "近段", "mid": "中段", "tip": "梢段", "away": "中段或梢段", "any": ""}.get(seg, "")
	var shape: String = spec.get("shape", "any")
	return "%s%s最%s%s" % ["我" if side == "own" else "对面", seg_cn,
		"轻" if spec.get("pick", "") == "light" else "重", "一堆" if shape == "any" else "的" + SHAPE_CARD[T.SHAPE_NAMES.find(shape)]]


# ---------- 超过三行时并行 ----------

## 并掉一对，返回并没并。same_trig：同一个触发、条件不同的并成「低着落圆 12；平着落方 16」；
## 否则做的事一样、触发不同的并成「板子放平、己方变低：落方 9」。挑并完最短的那一对。
static func _merge_pair(rows: Array, same_trig: bool) -> bool:
	var best := -1
	var best_j := -1
	var best_len := 1000000
	var best_row: Dictionary = {}
	for i in rows.size():
		for j in range(i + 1, rows.size()):
			var a: Dictionary = rows[i]
			var b: Dictionary = rows[j]
			if a["limit"] != b["limit"]:
				continue
			var m: Dictionary = {}
			if same_trig:
				if a["trig"] != b["trig"] or a["short"] == "" or b["short"] == "":
					continue
				var text := "%s%s；%s%s" % [a["short"], _flat_do(a), b["short"], _flat_do(b)]
				m = {"on": a["trig"], "trig": a["trig"], "short": "", "limit": a["limit"], "bare": false,
					"segs": [{"do": text, "to": "", "limit": ""}]}
			else:
				var ra := _render(a)
				var rb := _render(b)
				if ra["do"] != rb["do"] or ra["to"] != rb["to"]:
					continue
				m = a.duplicate()
				m["on"] = join_on(a["on"], b["on"])
			var n := line_len(_render(m))
			if n < best_len:
				best = i
				best_j = j
				best_len = n
				best_row = m
	if best < 0:
		return false
	rows[best] = best_row
	rows.remove_at(best_j)
	return true


## 还超三行：说法一样、只有数不同的并成「对面第一声、对面第二声：对面多压 30／40% 才沾水」。
static func _merge_numbers(rows: Array) -> bool:
	var re := RegEx.create_from_string("[0-9]+(\\.[0-9]+)?")
	for i in rows.size():
		for j in range(i + 1, rows.size()):
			var ra := _render(rows[i])
			var rb := _render(rows[j])
			if ra["to"] != rb["to"] or ra["limit"] != rb["limit"]:
				continue
			var na := re.search_all(ra["do"])
			var nb := re.search_all(rb["do"])
			if na.size() != nb.size() or re.sub(ra["do"], "#", true) != re.sub(rb["do"], "#", true):
				continue
			var text: String = ra["do"]
			for k in range(na.size() - 1, -1, -1):
				var a: String = na[k].get_string()
				var b: String = nb[k].get_string()
				if a != b:
					text = text.substr(0, na[k].get_start()) + a + "／" + b + text.substr(na[k].get_end())
			var m: Dictionary = rows[i].duplicate()
			m["on"] = join_on(rows[i]["on"], rows[j]["on"])
			m["segs"] = [{"do": text, "to": ra["to"], "limit": ""}]
			m["limit"] = ra["limit"]
			rows[i] = m
			rows.remove_at(j)
			return true
	return false


## 并进一行时，每个动作自己带上对象（正下方不写）。
static func _flat_do(r: Dictionary) -> String:
	var parts_out := PackedStringArray()
	for sg in r["segs"]:
		var to: String = sg["to"]
		parts_out.append(sg["do"] if to == "" else "%s → %s" % [sg["do"], to])
	return "，".join(parts_out)
