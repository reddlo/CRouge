## 卡片句子（docs/design/15-plain-text.md）：一件物品某一档的效果，拼成「什么时候：做什么，多少。」的整句。
## 一个口一句，一张卡最多三句；合得起来的合成一句。动作怎么说在 phrase_acts.gd，说法全在 data/parts/*.json。
## 出口 card_of 返回：
##   says  [{text, marks}]：一句一条，marks 是要上色的数字和关键词 [{at, len, kind: "num"|"term", key}]，界面照画，不再自己拼；
##   lines 旧样子的兼容（每句一条，整句放在 on 里），界面换到 says 以后删；
##   terms 卡上出现的关键词（名词解释用）。
## 数字全由编好的物品给出，不手写。只读数据，不碰节点。
class_name Phrase
extends RefCounted

const T := preload("res://src/rules/types.gd")
const IO := preload("res://src/rules/data_io.gd")
const CatalogT := preload("res://src/rules/catalog.gd")
const A := preload("res://src/rules/phrase_acts.gd")

const MAX_LINES := 3
const MAX_CHARS := 28
const INNER_ON := "里面装的物品也会触发"
const DYNAMIC_WHO := A.DYNAMIC_WHO
## 后一个动作以这些字打头时前面加「并」（「，并固定……」）；以物品、我方打头的不加
const VERB_HEADS := ["在", "固定", "封住", "削掉", "吃掉", "攒", "存", "从", "放", "复制", "触发", "戳破", "震", "给", "清掉", "合并", "交换", "放下", "照", "捞"]
## 带金币那截的动作后面接别的事时，用「；」隔开（拼句时换掉）
const SEMI := "\u0001"
## 金币那一截的开头：拆成下一句时不加「同时」
const MONEY_HEADS := ["每有 1 金币", "当天每花掉", "这一局每输", "每打过 1 晚", "每完成 1 次委托", "架上每空", "我方每有 1 件物品", "自己每触发", "跷跷板每换"]
## 这几个开头说的是「这张卡的主人」的金币、输赢、委托、空格，句子里没写主语。
## 卡画在对手架子上时，界面在这几个开头前面加「对手」（「对手每有 1 金币，重量 +21」）；自己的卡不加。
const OWNER_HEADS := ["每有 1 金币", "当天每花掉", "这一局每输", "每完成 1 次委托", "架上每空"]
## 「那一堆」按触发说清是哪一堆
const EVENT_PILE := {"in_fall": "刚放下那一堆", "out_fall": "刚放下那一堆", "side_fall": "刚放下那一堆",
	"front_fall": "刚放下那一堆", "seg_fall": "刚放下那一堆", "roll_own": "滚动那一堆", "roll_opp": "滚动那一堆",
	"hit_own": "刚被动过的那一堆", "cross_in": "刚过来的那一堆", "cross_out": "刚过去的那一堆"}
## 「按那一下算」的那一下，按触发说成具体的东西
const EVENT_NOUN := {"sink_own": "掉水块", "sink_opp": "掉水块", "sink_any": "掉水块", "in_fall": "放下那个块",
	"out_fall": "放下那个块", "side_fall": "放下那个块", "front_fall": "放下那个块", "seg_fall": "放下那个块",
	"cross_in": "过来的那个块", "cross_out": "过去的那个块", "roll_own": "滚动那颗圆球", "roll_opp": "滚动那颗圆球",
	"waste_own": "浪费掉的秒数", "spill": "多出来的秒数", "spill_own": "多出来的秒数", "wet": "被快进的秒数", "hit_own": "被动那堆块", "pop_own": "破掉的气泡", "pop_opp": "破掉的气泡"}
## 开场就定下、整场有效的：不写「战斗开始时」
const PASSIVE := ["tag", "trait", "mortar", "stack_on", "boost_all", "speed", "weaken", "roll_clock"]
## 带的本事（标签）：一句话
const TAG_SAYS := {"沿": "我方圆球滚到它下方会停下，不会滚走", "尖": "这件物品放下的块会先戳破我方下面的气泡，让我方变重", "招": "对方会优先选中这件物品",
	"容": "放在里面的物品效果多 50%（不超过 150%）", "滑": "不会被减速"}
## 卡头小标签（不超过六个字）和它的名词解释键
const TAG_BADGE := {"沿": "有挡板", "尖": "先戳破气泡", "招": "对方先选它", "容": "大容量", "滑": "不会被减速"}
const TAG_TERM := {"沿": "挡板", "尖": "尖刺", "招": "嘲讽", "容": "大容量", "滑": "防减速"}
## 卡上的字换成名词解释的键：「里面装的物品」讲的是「放进去」
const TERM_ALIAS := {"里面装": "放进去", "多算一次": "倍数", "少算一次": "倍数"}


# ---------- 出口 ----------

## 物品表里的一件（还没上架：多久一次按它本来的秒数，放在「下方」）。
static func item_lines(id: String, tier: int) -> Array:
	return item_card(id, tier).get("lines", [])


static func item_card(id: String, tier: int, mirror: bool = false) -> Dictionary:
	var c: T.Compiled = CatalogT.default_catalog().get_c(id, tier)
	return {"says": [], "lines": [], "terms": []} if c == null else card_of(c, [], null, [], {"mirror": mirror})


## 现拼的定义（换过件的）。
static func def_lines(def: Dictionary, tier: int) -> Array:
	return def_card(def, tier).get("lines", [])


static func def_card(def: Dictionary, tier: int) -> Dictionary:
	return card_of(CatalogT.default_catalog().get_def(IO.norm(def), tier))


## 拼这一件的句子之前，把上下文换成它自己的（等级、格数、肚量、落在哪）。
## PhraseLive 在 card_of 之前就要拼「复制的那句」，那时也得先调这个，不然用的是上一张卡剩下的（深查 6）。
static func begin_cx(c: T.Compiled, cx: Dictionary) -> void:
	A.cx = cx.duplicate()
	A.cx["tier"] = c.tier
	if not A.cx.has("every"):
		A.cx["every"] = "每 %d 秒" % c.secs
	if not A.cx.has("tags"):
		A.cx["tags"] = c.tags
	A.cx["cells"] = c.cells
	A.cx["cap"] = c.cap


## 唯一的出口：静态卡（物品表、现拼的定义）和实算卡（PhraseLive）都从这里拼，写法只有一种。
## ov[i][k] 是第 i 个口第 k 个动作「现在真会是多少」；inner 是里面装的那件。
## cx：every 多久一次，here 下方怎么写，tags，dry、fade，inner_fixed，mirror（战斗里对方的卡，左右对调）。
static func card_of(c: T.Compiled, ov: Array = [], inner: T.Compiled = null, inner_ov: Array = [], cx: Dictionary = {}) -> Dictionary:
	begin_cx(c, cx)
	var texts := sentences(c, ov, inner, inner_ov)
	var badges: Array = []                            # 一直有的本事做成卡头小标签，不占正文行（第五轮试玩：正文最多三行）
	for ch in TAG_SAYS:
		if ch == "尖" and not _falls(c):
			continue
		if ch == "容" and A.cx.get("inner_fixed", false):
			continue
		if T.has_tag(int(A.cx["tags"]), ch):
			badges.append({"text": TAG_BADGE[ch], "key": TAG_TERM[ch], "says": TAG_SAYS[ch]})
	if A.cx.get("mirror", false):
		texts = texts.map(func(s): return mirror_lr(s))
	var says: Array = []
	var lines: Array = []
	var terms: Array = []
	for s in texts:
		says.append({"text": s, "marks": marks_of(s)})
		lines.append({"on": s, "do": "", "to": "", "limit": ""})
	for k in term_hits(lines):
		terms.append(k)
	for b in badges:
		if not terms.has(b["key"]):
			terms.append(b["key"])
	return {"says": says, "lines": lines, "terms": terms, "every": _real_every(c), "badges": badges}


## 卡头该写的「每 N 秒」：真正按时触发的那个。接满就做的写物品秒数；只有每 2 秒的写每 2 秒；都没有写空（第四轮试玩）。
static func _real_every(c: T.Compiled) -> String:
	if c.mode != T.MODE_HOLD and c.cap > 0 and c.abils.any(func(a): return a.on == "full"):
		return str(A.cx.get("every", "每 %d 秒" % c.secs))
	if c.abils.any(func(a): return a.on == "tick2"):
		return "每 2 秒"
	return ""


static func _falls(c: T.Compiled) -> bool:
	return c.abils.any(func(a): return a.acts.any(func(x): return x["a"] in ["fall", "glue_fall", "fall_as", "dump", "fish"]))


## 战斗里对方的架子是反过来的：写它的卡时左右对调。
static func mirror_lr(s: String) -> String:
	return s.replace("左", "\u0001").replace("右", "左").replace("\u0001", "右")


## 一句里要上色的：数字（带小数、百分号、正负号）和关键词。
static func marks_of(s: String) -> Array:
	var out: Array = []
	for m in RegEx.create_from_string("[+]?[0-9]+(?:\\.[0-9]+)?%?").search_all(s):
		out.append({"at": m.get_start(), "len": m.get_end() - m.get_start(), "kind": "num"})
	_load_terms()
	for k in _term_keys:
		var at := s.find(k)
		while at >= 0:
			out.append({"at": at, "len": k.length(), "kind": "term", "key": k})
			at = s.find(k, at + k.length())
	out.sort_custom(func(a, b): return a["at"] < b["at"])
	return out


## 攒了、这张卡上又没有哪句把攒的放下来或递出去：头一处「攒」后面注一句（卡面第二批盲读：「攒到什么时候放」卡上没有）。
static func _note_no_release(c: T.Compiled, rows: Array) -> void:
	var releases := func(x: Dictionary) -> bool: return x["a"] in ["dump", "puff"] or (x["a"] == "hand" and not x.get("pull", 0))
	if c.abils.any(func(a): return a.acts.any(releases)):
		return
	for r in rows:
		var acts: PackedStringArray = r["acts"]
		for k in acts.size():
			if acts[k].begins_with("攒 ") or acts[k].begins_with("攒下"):
				acts[k] = (acts[k].trim_suffix("）") + "，" + NO_RELEASE + "）") if acts[k].ends_with("）") else (acts[k] + "（" + NO_RELEASE + "）")
				r["acts"] = acts
				return


const NO_RELEASE := "自己放不下来"


# ---------- 一个口一行 ----------
# row：{when, trig, conds（条件的说法）, acts（每个动作一段话）, limits（句末括号里）, mod [每几次, 是不是接满, 第几次…]}

static func sentences(c: T.Compiled, ov: Array = [], inner: T.Compiled = null, inner_ov: Array = []) -> Array:
	var rows: Array = []
	var flaw := _flaw_text(c)
	for i in c.abils.size():
		var ab: T.Ability = c.abils[i]
		if ab.on == "full" and c.mode == T.MODE_HOLD:   # 憋着不触发的：接满那几条永远不做，不写
			continue
		var row := ability_row(ab, ov[i] if i < ov.size() else [])
		if ab.on == "full" and flaw != "":
			row["limits"].append(flaw)
			flaw = ""
		rows.append(row)
	if inner != null:
		for i in inner.abils.size():
			var ab: T.Ability = inner.abils[i]
			if ab.on != "full":
				continue
			var row := ability_row(ab, inner_ov[i] if i < inner_ov.size() else [])
			row["when"] = INNER_ON
			row["trig"] = INNER_ON
			rows.append(row)
	_note_no_release(c, rows)
	if c.abils.any(func(a): return a.on == "start" and a.acts.any(func(x): return x["a"] == "trait" and x.get("k", "") == "sieve")):
		for r in rows:                                   # 转来的快进它一点也留不住：不说「被快进」，说「有快进传到它这里时」（卡面第二批，竹篮）
			if r["on"] == "wet" and r["when"] == "被快进时":
				r["when"] = "有快进传到它这里时"
				r["trig"] = r["when"]
	_merge_mod(rows)
	_merge_same(rows)
	_merge_sub(rows)
	_merge_capped(rows)
	_order_nth(rows)
	while _merge_extra(rows):
		pass
	while rows.size() > MAX_LINES and _merge_conds(rows):
		pass
	while _merge_whens(rows, rows.size() <= MAX_LINES):   # 做的事一样、时候不同的并成一句（并完太长的，句子够少就不并）
		pass
	while rows.size() < MAX_LINES and _split_long(rows):
		pass
	var out: Array = rows.map(func(r): return sentence(r))
	out = _one_per_line(out, MAX_LINES)
	while out.size() > MAX_LINES:                    # 还多：最后两句并成一条
		var last: String = out.pop_back()
		out[-1] = str(out[-1]) + last
	return out


## 一行只说一件事（第五轮试玩）：一行里有两句的（「……。减速结束时：……」「……。下次触发时，……」），卡上有空就拆成两行。
static func _one_per_line(out: Array, room: int) -> Array:
	var res: Array = []
	for k in out.size():
		var t: String = out[k]
		var cut := t.find("。")
		while cut >= 0 and cut < t.length() - 1 and res.size() + (out.size() - k) < room:
			res.append(t.substr(0, cut + 1))
			t = t.substr(cut + 1).strip_edges()
			cut = t.find("。")
		res.append(t)
	return res


## 大时机包含小时机的（水井、圆底锅）：小时机那条不并进大时机，另起一行、紧跟在后面，句首写「再」（第五轮试玩：一句两个条件读三遍才懂）。
## 「有块掉水时：放一个重 56 的方块。」「我方的块掉水时：再放一个重 56 的方块。」
const SUB_ON := {"sink_any": ["sink_own", "sink_opp"], "side_fall": ["out_fall", "in_fall"]}


static func _merge_sub(rows: Array) -> void:
	var i := 0
	while i < rows.size():
		var a: Dictionary = rows[i]
		var subs: Array = SUB_ON.get(str(a.get("on", "")), [])
		i += 1
		if subs.is_empty() or not a["conds"].is_empty() or not a["mod"].is_empty():
			continue
		var picked: Array = rows.filter(func(b): return b != a and str(b.get("on", "")) in subs and not b.get("again", false))
		for b in picked:
			var more: String = "，".join(b["acts"])
			var verb := VERB_HEADS.any(func(v): return more.begins_with(v)) or more.begins_with("把") or more.begins_with("让")
			b["acts"] = PackedStringArray([("再" if verb else "再让") + more])   # 「再让对方触发最勤的物品减速 3 秒」
			b["again"] = true
			rows.erase(b)
		var at := rows.find(a) + 1
		for b in picked:
			rows.insert(at, b)
			at += 1
		i = at


## 几件一起把攒的放下来、变成同一种块的，主语并成一个（船锚，统筹 12-27）：
## 「左边所有物品、自己和右边所有物品，都把攒的重量全部放下来，变成方块」。
## 同一个时候两条，只有一条限次数：并成一句，说清限的是哪条（门把手，统筹 12-27）：
## 「我方的圆球滚动时：相邻的物品加速 3.5 秒；另外整场速度 +10%，只有这条每场最多五次。」
static func _merge_capped(rows: Array) -> void:
	for a in rows:
		if a["when"] == "" or not a["limits"].is_empty() or not a["mod"].is_empty():
			continue
		for j in rows.size():
			var b: Dictionary = rows[j]
			if b == a or b["when"] != a["when"] or b["conds"] != a["conds"] or not b["mod"].is_empty() or b["limits"].is_empty():
				continue
			if not Array(b["limits"]).all(func(x): return str(x).begins_with("每场") and str(x).ends_with("次")):
				continue
			var first := "，".join(a["acts"])
			var more: String = "，".join(b["acts"])
			var cut := first.find("物品")
			if cut > 0 and more.begins_with(first.substr(0, cut + 2)):
				more = more.substr(cut + 2)              # 同一个主语不重复说
			var cap := "、".join(b["limits"]).replace("每场", "每场最多")
			a["acts"] = PackedStringArray(["%s；另外%s，只有这条%s" % [first, more, cap]])
			rows.remove_at(j)
			return


## 右边所有物品和左边所有物品做同一件事、数也一样：并成「左右所有物品」（卡面第二批，骨牌）。
static func _join_sides(acts: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	var skip := -1
	for k in acts.size():
		if k == skip:
			continue
		var t := acts[k]
		if t.begins_with("右边所有物品") and skip < 0:
			var twin := acts.find("左边所有物品" + t.substr(6))
			if twin > k:
				skip = twin
				t = "左右所有物品" + t.substr(6)
		out.append(t)
	return out


static func _join_dumps(acts: PackedStringArray) -> PackedStringArray:
	var rx := RegEx.create_from_string("^(?:让(.+?))?把攒的全部放下来，变成(\\S+)$")
	var out := PackedStringArray()
	var k := 0
	while k < acts.size():
		var m := rx.search(acts[k])
		if m == null:
			out.append(acts[k])
			k += 1
			continue
		var shape := m.get_string(2)
		var who := PackedStringArray([m.get_string(1) if m.get_string(1) != "" else "自己"])
		var j := k + 1
		while j < acts.size():
			var m2 := rx.search(acts[j])
			if m2 == null or m2.get_string(2) != shape:
				break
			who.append(m2.get_string(1) if m2.get_string(1) != "" else "自己")
			j += 1
		if who.size() == 1:
			out.append(acts[k])
		else:
			var names := "、".join(who.slice(0, who.size() - 1)) + "和" + who[-1]
			out.append("%s，都把攒的重量全部放下来，变成%s" % [names, shape])
		k = j
	return out


static func ability_row(ab: T.Ability, ovs: Array = []) -> Dictionary:
	var acts := PackedStringArray()
	var prev := ""
	A.cx["ev"] = EVENT_NOUN.get(ab.on, "那一下")
	A.cx["on"] = ab.on
	A.cx["ev_pile"] = EVENT_PILE.get(ab.on, "那一堆")
	for k in ab.acts.size():
		var said := A.act_text(ab.acts[k], ovs[k] if k < ovs.size() else {})
		var t: String = said["text"]
		if prev.ends_with("物品") and t.contains(prev):   # 同一句里第二次说到同一件，写「它」；几件的写「它们」
			var many := prev.contains("所有") or prev.contains("三件") or prev.contains("两件") or prev.contains("相邻")
			t = t.replace(prev, "那几件" if many else "那件")   # 「它」只指这件物品自己（统筹 12-27）
		prev = A.target(ab.acts[k])
		if said.has("money"):                           # 金币那截接在它管的那个动作后面，和后面的事用「；」隔开（第四轮试玩）
			var inside := PackedStringArray()           # 每有多少就加多少，统一放括号：「（每有 1 金币，重量 +0.7）」（统筹 12-27）
			if said["limit"] != "":
				inside.append(str(said["limit"]))
			inside.append(str(said["money"]).replace("重量 +", "共重 +") if t.contains("，共重 ") else str(said["money"]))   # 几块共重的：加的是总重（第五轮盲读）
			if str(said["money_limit"]) != "":
				inside.append(str(said["money_limit"]))
			acts.append(t + "（%s）" % "，".join(inside))
			continue
		elif said["limit"] != "":
			t += "（%s）" % said["limit"]
		acts.append(t)
	if not acts.is_empty():
		acts[-1] = acts[-1].trim_suffix(SEMI)
	acts = _join_dumps(acts)
	acts = _join_sides(acts)
	var conds := PackedStringArray()
	var dumps: bool = ab.acts.any(func(x): return x["a"] in ["dump", "puff", "hand"])
	for code in ab.cond:
		if dumps and T.CONDITIONS[code] == "has_stash":   # 把攒的放下来，「攒着东西时」不用说
			continue
		var cd: Dictionary = A.parts()["conditions"].get(T.CONDITIONS[code], {})
		conds.append(str(cd.get("short", cd.get("cn", ""))))
	var limits := PackedStringArray()
	if ab.max_uses:
		limits.append("每场%s次" % A.cn(ab.max_uses))
	var passive := ab.on == "start" and ab.acts.all(func(x): return x["a"] in PASSIVE)
	var when := "" if passive else trigger_text(ab)
	var lead := "每被快进 1 秒，"                       # 「被快进时：每被快进 1 秒，存 8 重量」→「每被快进 1 秒：存 8 重量」
	if ab.on == "wet" and not acts.is_empty() and Array(acts).all(func(t): return str(t).begins_with(lead)):
		when = lead.trim_suffix("，")
		for k in acts.size():
			acts[k] = acts[k].substr(lead.length())
	when = _fold_block_conds(ab, when, conds)
	return {"on": ab.on, "nth": ab.nth, "when": when, "trig": when, "conds": conds, "acts": acts, "limits": limits,
		"mod": [ab.mod_a, ab.on == "full", ab.mod_b] if ab.mod_a else []}


## 「我方的块掉水时，那个块是圆球时」→「我方的圆球掉水时」；「有块掉水时，是我方的块时」→「我方的块掉水时」。
## 时机里说到「块」、条件又只是说那个块是什么的，并进时机，条件不再单写（第四轮试玩）。
static func _fold_block_conds(ab: T.Ability, when: String, conds: PackedStringArray) -> String:
	for code in ab.cond:
		var name: String = T.CONDITIONS[code]
		var cd: Dictionary = A.parts()["conditions"].get(name, {})
		var said := str(cd.get("short", cd.get("cn", "")))
		var w := when
		match name:
			"ev_round":
				w = when.replace("的块", "的圆球") if when.contains("的块") else when.replace("有块", "有圆球")
			"ev_own":
				w = when.replace("有块", "我方的块")
			"ev_opp":
				w = when.replace("有块", "对方的块")
		if w != when and conds.has(said):
			when = w
			conds.remove_at(conds.find(said))
	return when


static func trigger_text(ab: T.Ability) -> String:
	if ab.on == "full":
		return str(A.cx.get("every", "每隔一段时间"))
	var tr: Dictionary = A.parts()["triggers"].get(ab.on, {})
	var s: String = tr.get("card", tr.get("cn", ab.on))
	if s.contains("{nth}"):
		s = s.replace("装满第 {nth} 桶", "每装满 1 桶") if ab.nth == 0 else s.replace("{nth}", str(ab.nth))
	elif ab.nth > 0:                               # 没有 {nth} 的（每次涨水）：写成「第 5 次涨水时」
		s = ("第 %d 次" % ab.nth) + (s.substr(2) if s.begins_with("每次") else s)
	return s


## 一行拼成一句：「什么时候，条件：做什么，做什么（限制），每场一次。」开场就整场有效的不写什么时候。
## 统筹 12-27：条件放前面不放括号；两件事用逗号连着写；「不超过 38 重量」写成句尾「，最高 38 重」，「每场一次」也放句尾。
static func sentence(r: Dictionary) -> String:
	var body := "，".join(r["acts"]).replace(SEMI + "，", "；").replace(SEMI, "")
	var conds: PackedStringArray = r["conds"]
	var cond_text := ""
	if not conds.is_empty():
		var parts_ := PackedStringArray()
		for k in conds.size():
			var cd: String = conds[k]
			parts_.append(cd.trim_suffix("时") if k < conds.size() - 1 else cd)
		cond_text = "、".join(parts_)
		if not (cond_text.ends_with("时") or cond_text.ends_with("后") or cond_text.ends_with("以前")):
			cond_text += "时"
	var tail := PackedStringArray()
	tail.append_array(_mod_limits(r))
	tail.append_array(r["limits"])
	var when: String = r["when"]
	var head := str(r.get("lead", ""))
	if when != "":
		var w := _mod_when(r, when) if not r["mod"].is_empty() else when
		head = w + ("，" + cond_text if cond_text != "" else "") + "："   # 先说什么时候，条件跟在后面：「每 9 秒，对方更重时：」（卡面第二批）
	elif cond_text != "":
		head = (head + "，" if head != "" else "") + cond_text + "："
	var out := ""
	if not tail.is_empty() and r["acts"].size() >= 2 and not body.ends_with("）") and not tail[0].contains("一次比一次轻"):
		tail[0] = "以上" + tail[0]                       # 几件事共用一个限制：「（以上每 4 次一轮，第 4 次不生效）」
	if not tail.is_empty() and body.ends_with("）"):        # 动作的括号和句末的括号并成一个
		out = "%s%s，%s）。" % [head, body.trim_suffix("）"), "，".join(tail)]
	else:
		out = "%s%s%s。" % [head, body, "（%s）" % "，".join(tail) if not tail.is_empty() else ""]
	return plain_limits(out)


## 「不超过 38 重量」→「最高 38 重」；括号里只剩「最高……」「每场几次」的，拆掉括号接在句尾。
static func plain_limits(s: String) -> String:
	s = RegEx.create_from_string("不超过 ([0-9.]+%?) 重量").sub(s, "最高 $1 重", true)
	s = RegEx.create_from_string("不超过 ([0-9.]+%?)( 秒| 桶)?(?![^（]*越大越弱)").sub(s, "最高 $1$2", true)
	var rx := RegEx.create_from_string("（([^（）]*)）")
	var m := rx.search(s)
	while m != null:
		var inner := m.get_string(1)
		var plain := true
		for p in inner.split("，"):
			if not (p.begins_with("最高 ") or (p.begins_with("每场") and p.ends_with("次"))):
				plain = false
		if plain:
			s = s.substr(0, m.get_start()) + "，" + inner + s.substr(m.get_end())
			m = rx.search(s, m.get_start())
		else:
			m = rx.search(s, m.get_end())
	return s


## 毛病：头 N 次不生效（dry）、每次轻几成（fade）。上了架的按这一件身上的，没上架的按物品表（审查二 卡面 7）。
static func _flaw_text(c: T.Compiled) -> String:
	var out := PackedStringArray()
	var dry: int = int(A.cx.get("dry", c.dry))
	var fade: int = int(A.cx.get("fade", c.fade))
	if dry > 0:
		out.append("第一次触发不生效" if dry == 1 else "前%s次触发不生效" % A.cn(dry))
	if fade > 0:
		out.append("这件放的块一次比一次轻，每次少 %s，最低到原来的 40%%" % A.pct(fade))   # 按次数线性减、算开场那块（第三轮审查 36）
	return "，".join(out)


# ---------- 每几次一回 ----------

## 接满引动、只有一个「第几次」的：秒数乘上去，「每 18 秒」。
static func _mod_when(r: Dictionary, when: String) -> String:
	var m: Array = r["mod"]
	var bs: Array = m.slice(2)
	if bool(m[1]) and bs.size() == 1:
		var re := RegEx.create_from_string("^每 ([0-9]+(?:\\.[0-9])?) 秒")
		var hit := re.search(when)
		if hit:
			var t10 := int(round(float(hit.get_string(1)) * 10.0)) * int(m[0])
			return re.sub(when, "每 %s 秒" % A.frac(t10, 10))
	return when


static func _mod_limits(r: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var m: Array = r["mod"]
	if m.is_empty():
		return out
	var a: int = m[0]
	var bs: Array = m.slice(2)
	if bs.size() >= a or (bool(m[1]) and bs.size() == 1):
		return out
	if bs.size() == 1:
		out.append("每触发 %d 次只生效 1 次" % a)
		return out
	var skips := PackedStringArray()
	for k in range(1, a + 1):
		if not bs.any(func(x): return int(x) % a == k % a):
			skips.append(str(k))
	out.append("每触发 %d 次，第 %s 次不生效" % [a, "、".join(skips)])
	return out


## 句子太长、卡上还有空：多个动作的拆成两句，后一句写「同时……」。
static func _split_long(rows: Array) -> bool:
	for i in rows.size():
		var r: Dictionary = rows[i]
		var acts: PackedStringArray = r["acts"]
		if acts.size() < 2 or core_len(sentence(r)) <= MAX_CHARS:
			continue
		if not r["limits"].is_empty() or not _mod_limits(r).is_empty():   # 有管整口的限制：不拆，限制只写一次「以上……」（统筹 12-27）；「每第三次」已经写成「每 18 秒」的照拆
			continue
		if str(r.get("lead", "")) == "同时":          # 不再拆出第二个「同时」：「让自己减速」说成「自己减速」放得下就并着（统筹 12-27 大滚筒）
			var tight := PackedStringArray([acts[0]])
			for k in range(1, acts.size()):
				tight.append(acts[k].replace("让自己", "自己") if acts[k].begins_with("让自己") else acts[k])
			if core_len(sentence(_with_acts(r, tight))) <= MAX_CHARS:
				rows[i] = _with_acts(r, tight)
				continue
		var keep := acts.size() - 1
		while keep > 1 and core_len(sentence(_with_acts(r, acts.slice(0, keep)))) > MAX_CHARS:
			keep -= 1
		rows[i] = _with_acts(r, acts.slice(0, keep))
		var passive: bool = str(r["when"]) == "" and str(r.get("lead", "")) == "" and r["conds"].is_empty() and not r.get("again", false)
		var lead := "" if MONEY_HEADS.any(func(h): return acts[keep].begins_with(h)) or passive else "同时"   # 开场就整场有效的拆开不写「同时」（第五轮试玩）；拆出来的那句再拆照写「同时」
		if lead == "" and keep == acts.size() - 1 and _shape_said_before(rows, i, acts[keep]):
			# 前面几句也放这种块：金币那截放进这一句的括号，说清只加在这一块上（念读：存钱罐「这个方块」指哪个拿不准）
			var inner := acts[keep]
			for shape in ["方块", "圆球", "泥巴"]:
				inner = inner.replace("，%s再重" % shape, "再重")
			if inner.ends_with("）"):
				inner = inner.substr(0, inner.find("（")) + "，" + inner.substr(inner.find("（") + 1).trim_suffix("）")
			var host: String = acts[keep - 1]
			host = host.trim_suffix("）") + "，" + inner + "）" if host.ends_with("）") else host + "（" + inner + "）"
			var kept := acts.slice(0, keep - 1)
			kept.append(host)
			rows[i] = _with_acts(r, kept)
			return true
		var rest := acts.slice(keep)
		if lead == "":                               # 拆出去的金币句：「这个方块再重」，说清只加在上一句放的那块上
			for shape in ["方块", "圆球", "泥巴"]:
				rest[0] = rest[0].replace("，%s再重" % shape, "，这个%s再重" % shape)
		rows.insert(i + 1, {"when": "", "trig": "", "lead": lead, "conds": PackedStringArray(), "acts": rest,
			"limits": PackedStringArray(r["limits"]), "mod": (r["mod"] as Array).duplicate()})   # 「每场一次」这类管整口的，拆出去的那句也写（第三轮审查 17）
		return true
	return false


## 金币那截说的块（方块、圆球、泥巴），前面几句里也放过：拆成下一句会分不清加在哪一块上。
static func _shape_said_before(rows: Array, i: int, money: String) -> bool:
	for shape in ["方块", "圆球", "泥巴"]:
		if money.contains("，%s再重" % shape):
			for j in i:
				if "，".join(rows[j]["acts"]).contains(shape):
					return true
	return false


static func _with_acts(r: Dictionary, acts: PackedStringArray) -> Dictionary:
	var c := r.duplicate()
	c["acts"] = acts
	return c


## 去掉括号里的限制以后几个字（空格不算）：每句不超过 28 个字按这个数。一条里并了两句的，按最长那句算。
static func core_len(t: String) -> int:
	var bare := RegEx.create_from_string("（[^）]*）").sub(t, "", true)
	bare = RegEx.create_from_string("，(最高 [0-9.]+%?( 重| 秒| 桶| 效果)?|(多出|少掉)的重量到 [0-9.]+ 为止|每场[一两三四五六七八九十]次)(?=[。，]|$)").sub(bare, "", true)   # 句尾的限制跟括号一样不算
	var heads := "|".join(MONEY_HEADS.map(func(h): return str(h).replace(" ", " ?")))
	bare = RegEx.create_from_string("，(%s)[^。；]*" % heads).sub(bare, "", true)   # 金币那截跟括号一样算附带的，不算进主句字数
	bare = bare.replace(" ", "")
	var most := 0
	for part in bare.split("。", false):
		most = maxi(most, part.length() + 1)
	return most


# ---------- 并行 ----------

## 只差「第几次」的几个口并成一行。
static func _merge_mod(rows: Array) -> void:
	var k := 0
	while k < rows.size():
		var j := k + 1
		while j < rows.size():
			var a: Dictionary = rows[k]
			var b: Dictionary = rows[j]
			if not a["mod"].is_empty() and not b["mod"].is_empty() and a["mod"][0] == b["mod"][0] \
					and _key(a) == _key(b):
				a["mod"] = a["mod"] + [b["mod"][2]]
				rows.remove_at(j)
			else:
				j += 1
		k += 1


static func _key(r: Dictionary) -> String:
	return "%s|%s|%s|%s" % [r["when"], ",".join(r["conds"]), "，".join(r["acts"]), ",".join(r["limits"])]


## 同一个时候、没有条件和次数限制的几条口并成一句；一模一样的动作只写一次，带上「做两次」。
static func _merge_same(rows: Array) -> void:
	var k := 0
	while k < rows.size():
		var a: Dictionary = rows[k]
		var j := k + 1
		while j < rows.size():
			var b: Dictionary = rows[j]
			if a["when"] != "" and a["when"] == b["when"] and a["conds"] == b["conds"] and a["limits"] == b["limits"] \
					and a["mod"].is_empty() and b["mod"].is_empty():
				a["acts"] = a["acts"] + b["acts"]
				rows.remove_at(j)
			else:
				j += 1
		a["acts"] = _stash_order(_count_same(a["acts"]))
		k += 1


## 同一下先放下攒的、再吃新的：按人想的顺序说「吃掉……，下次触发时变成方块放下」（统筹 12-27）
static func _stash_order(acts: PackedStringArray) -> PackedStringArray:
	var at := -1
	for i in acts.size():
		if acts[i].begins_with("把攒的全部放下来，变成") and not acts[i].contains("（"):
			at = i
	if at < 0:
		return acts
	for j in range(at + 1, acts.size()):
		if acts[j].begins_with("吃掉") or acts[j].begins_with("攒 "):
			var out := PackedStringArray()
			for i in acts.size():
				if i != at:
					out.append(acts[i])
			# 「下次触发时」那半句放在最后（第五轮试玩：投石机「放下，放一个重 89 的方块」读不出是一块还是两块）
			var shape := acts[at].get_slice("变成", 1)
			var tail := "，下次触发时变成%s放下" % shape
			if core_len("，".join(out) + tail + "。") + 6 > MAX_CHARS:   # 连着说太长（前面还有「每 6 秒：」）：另起一句
				tail = "。下次触发时，把吃掉的变成%s放下" % shape
			out[out.size() - 1] = out[out.size() - 1] + tail
			return out
	return acts


static func _count_same(acts: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	var times: Array = []
	for t in acts:
		var at := out.find(t)
		if at >= 0:
			times[at] += 1
		else:
			out.append(t)
			times.append(1)
	for i in out.size():
		if times[i] > 1 and out[i].begins_with("在") and (out[i].contains("放一个") or out[i].contains("放一团")):
			out[i] = out[i].replace("放一个", "放%s个" % A.cn(times[i])).replace("放一团", "放%s团" % A.cn(times[i]))
		elif times[i] > 1:
			out[i] = "%s（做%s次）" % [out[i], A.cn(times[i])] if not out[i].ends_with("）") \
				else out[i].trim_suffix("）") + "，做%s次）" % A.cn(times[i])
	return out


## 同一个时候，后一条只多一个条件的：一个条件一行（第五轮试玩），不并进前一句。
## 多条件那条另起一行紧跟在后面，句首写「再」，名词写全：
## 「每 6 秒：放一个重 59 的圆球。」「每 6 秒，攒着东西时：再放一个重 68 的圆球。」
static func _merge_extra(rows: Array) -> bool:
	for i in rows.size():
		for j in range(i + 1, rows.size()):
			var a: Dictionary = rows[i]
			var b: Dictionary = rows[j]
			if not a["conds"].is_empty() and b["conds"].is_empty():   # 带条件的写在前面也算（杯子塔）：没条件的那条当主句
				var tmp := a
				a = b
				b = tmp
			if a.get("again", false) or b.get("again", false) or a["when"] == "" or a["when"] != b["when"] \
					or not a["conds"].is_empty() or b["conds"].is_empty() \
					or not a["mod"].is_empty() or not b["mod"].is_empty() or not (b["limits"].is_empty() or b["limits"] == a["limits"]):
				continue
			var more: String = "，".join(b["acts"])
			var verb := VERB_HEADS.any(func(v): return more.begins_with(v)) or more.begins_with("把") or more.begins_with("让")
			var nb: Dictionary = b.duplicate(true)
			var cond := "、".join(b["conds"])               # 时候跟上一行一样，不再写；条件写在句首：「攒着东西时，再放一个重 68 的圆球。」
			if not (cond.ends_with("时") or cond.ends_with("后") or cond.ends_with("以前")):
				cond += "时"
			var parts_b := PackedStringArray(b["acts"])       # 几个动作分开留着：太长时后面的能拆成「同时……」（卡面第二批，奶油派）
			var both := RegEx.create_from_string("^(.+倒退 [0-9.]+ 秒)，(.+快进 [0-9.]+ 秒)$").search(parts_b[-1])
			if both:                                     # 「倒退几秒，快进几秒」是一个动作两半：也分开留着
				parts_b[-1] = both.get_string(1)
				parts_b.append(both.get_string(2))
			parts_b[0] = "%s，%s%s" % [cond, "再" if verb else "再让", parts_b[0]]   # 「再让正对面的物品倒退 6.8 秒」
			nb["acts"] = parts_b
			nb["when"] = ""
			nb["trig"] = ""
			nb["conds"] = PackedStringArray()
			nb["again"] = true
			rows.erase(b)
			var at := rows.find(a) + 1
			while at < rows.size() and rows[at].get("again", false):
				at += 1
			rows.insert(at, nb)
			return true
	return false


## 同一个时候、条件不同的并成一句：「我方变得更重时：右边没有物品时，……；……」
static func _merge_conds(rows: Array) -> bool:
	for i in rows.size():
		for j in range(i + 1, rows.size()):
			var a: Dictionary = rows[i]
			var b: Dictionary = rows[j]
			if a["when"] != b["when"] or a["when"] == "" or (a["conds"].is_empty() and b["conds"].is_empty()) \
					or not a["mod"].is_empty() or not b["mod"].is_empty():
				continue
			var m := a.duplicate(true)
			m["acts"] = PackedStringArray(["%s%s；%s%s" % [_cond_head(a), "，".join(a["acts"]), _cond_head(b), "，".join(b["acts"])]])
			m["conds"] = PackedStringArray()
			m["limits"] = a["limits"] if a["limits"] == b["limits"] else a["limits"] + b["limits"]
			rows[i] = m
			rows.remove_at(j)
			return true
	return false


static func _cond_head(r: Dictionary) -> String:
	if r["conds"].is_empty():
		return ""
	return "、".join(r["conds"]) + "，"


## 做的事一样、时候不同的并成一句：「我方变得更重时、两边变得差不多重时：……」
static func _merge_whens(rows: Array, short_only: bool = false) -> bool:
	for i in rows.size():
		for j in range(i + 1, rows.size()):
			var a: Dictionary = rows[i]
			var b: Dictionary = rows[j]
			if "，".join(a["acts"]) != "，".join(b["acts"]) or a["conds"] != b["conds"] or a["limits"] != b["limits"] \
					or a["when"] == "" or b["when"] == "":
				continue
			var m := a.duplicate(true)
			m["when"] = join_on(a["when"], b["when"])
			if short_only and str(m["when"]).contains("、") and not str(m["when"]).contains("时、第 "):   # 顿号连两个不同的时机要读两遍：放得下就各写一句（卡面第二批）
				continue
			if short_only and str(m["when"]).length() > 12 and not str(m["when"]).contains("时、第 "):
				continue
			rows[i] = m
			rows.remove_at(j)
			return true
	return false


## 几个时候并成一个，一样的只写一份。
static func join_on(a: String, b: String) -> String:
	if a == b:
		return a
	var both := ["我方变得更重时", "对方变得更重时"]
	if a in both and b in both:                       # 板子往哪边歪都算
		return "跷跷板倒向任意一边时"
	var tilt := ["跷跷板倒向任意一边时", "两边变得差不多重时"]
	if a in tilt and b in tilt:
		return "跷跷板倒向一边或放平时"
	var rx := RegEx.create_from_string("^(.*第 )([0-9]+) (\\S)(.*)$")   # 「对方装满第 1 桶和第 2 桶时」「第 1 次和第 3 次水位上涨时」
	var ma := rx.search(a)
	var mb := rx.search(b)
	if ma and mb and ma.get_string(1) == mb.get_string(1) and ma.get_string(3) == mb.get_string(3) and ma.get_string(4) == mb.get_string(4):
		var n1 := mini(ma.get_string(2).to_int(), mb.get_string(2).to_int())
		var n2 := maxi(ma.get_string(2).to_int(), mb.get_string(2).to_int())
		var u := ma.get_string(3)
		return "%s%d %s%s、第 %d %s%s" % [ma.get_string(1), n1, u, ma.get_string(4), n2, u, ma.get_string(4)]   # 两个时候分开写（第五轮盲读：「第 1 桶和第 2 桶时」读不出是两次）
	return "%s、%s" % [a, b]


## 同一种「第几桶」「第几次」的几条按先后排，小的在前（统筹 12-27）。
static func _order_nth(rows: Array) -> void:
	var idx: Array = []
	for k in rows.size():
		if str(rows[k].get("on", "")) in ["call_me", "call_opp", "rise"] and int(rows[k].get("nth", 0)) > 0:
			idx.append(k)
	for on in ["call_me", "call_opp", "rise"]:
		var mine: Array = idx.filter(func(k): return rows[k]["on"] == on)
		var sorted_rows: Array = mine.map(func(k): return rows[k])
		sorted_rows.sort_custom(func(x, y): return int(x["nth"]) < int(y["nth"]))
		for q in mine.size():
			rows[mine[q]] = sorted_rows[q]


# ---------- 兼容和小工具 ----------

static func parts() -> Dictionary:
	return A.parts()


## 一句几个字（空格不算字）。
static func line_len(line: Dictionary) -> int:
	var n := 0
	for key in ["on", "do", "to", "limit"]:
		n += str(line.get(key, "")).replace(" ", "").length()
	return n


static func _unit(n: int, u: String) -> String:
	return A.unit(n, u)


static func _unit_word(u: String) -> String:
	return A.unit_word(u)


static func _frac(n: int, per: int) -> String:
	return A.frac(n, per)


static func _rule(key: String) -> int:
	return A.rule(key)


static func cheng(p: int) -> String:
	return A.pct(p)


const TERMS_PATH := "res://data/story/terms.json"
static var _term_keys: Array = []


## 名词解释的键（data/story/terms.json，剧情线的表），长的在前。卡上要上色的关键词也是这些。
static func _load_terms() -> void:
	if _term_keys.is_empty() and FileAccess.file_exists(TERMS_PATH):
		var got: Variant = IO.load_json(TERMS_PATH)
		if got is Dictionary:
			_term_keys = got.get("terms", {}).keys()
			_term_keys.sort_custom(func(a, b): return a.length() > b.length())


## 一张卡的字里出现了名词解释的哪些词，按卡面顺序。长词先认，认过的字不再算进短词。
static func term_hits(lines: Array) -> Array:
	_load_terms()
	var text := ""
	for l in lines:
		text += "%s／%s／%s／%s／" % [l.get("on", ""), l.get("do", ""), l.get("to", ""), l.get("limit", "")]
	for k in TERM_ALIAS:
		text = text.replace(k, TERM_ALIAS[k] + "＿".repeat(maxi(0, k.length() - str(TERM_ALIAS[k]).length())))
	var found: Array = []
	for k in _term_keys:
		var key: String = k
		var at := text.find(key)
		if at < 0:
			continue
		found.append([at, key])
		text = text.replace(key, "＿".repeat(key.length()))
	found.sort_custom(func(a, b): return a[0] < b[0])
	return found.map(func(x): return x[1])
