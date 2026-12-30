## 卡片句子（docs/design/22-english.md 第 2 节）：一件物品某一档的效果，拼成「Every 7s: drop a 44 block.」这样的整句。
## 一个口一句，一张卡最多三句；合得起来的合成一句。动作怎么说在 phrase_acts.gd，说法全在 data/parts/*.json。
## 出口 card_of 返回：
##   says  [{text, marks}]：一句一条，marks 是要上色的数字和关键词 [{at, len, kind: "num"|"term", key}]，界面照画，不再自己拼；
##         关键词的 key 是名词解释表的编号（中文，不给玩家看），在句子里找的是表里 forms 那几个英文词形；
##   lines 旧样子的兼容（每句一条，整句放在 on 里），界面换到 says 以后删；
##   terms 卡上出现的关键词（名词解释用，也是编号）。
## 数字全由编好的物品给出，不手写。只读数据，不碰节点。
class_name Phrase
extends RefCounted

const T := preload("res://src/rules/types.gd")
const IO := preload("res://src/rules/data_io.gd")
const CatalogT := preload("res://src/rules/catalog.gd")
const A := preload("res://src/rules/phrase_acts.gd")

const MAX_LINES := 3
const MAX_CHARS := 64
const INNER_ON := "The item inside also triggers"
const DYNAMIC_WHO := A.DYNAMIC_WHO
const NO_RELEASE := "it can't drop this by itself"
## 拆出来的后一句、限了次数的后一句，句首写它
const THEN := "Then "
## 开场就定下、整场有效的：不写「At the start」
const PASSIVE := ["tag", "trait", "mortar", "stack_on", "boost_all", "speed", "weaken", "roll_clock"]
## 带的本事（标签）：一句话
const TAG_SAYS := {"沿": "Your balls stop at this item.", "尖": "Its pieces pop your bubbles below first, so you get heavier.",
	"招": "They pick this one first.", "容": "The item inside is 50% stronger, up to 150%.", "滑": "It can't be slowed."}
## 卡头小标签和它的名词解释键
const TAG_BADGE := {"沿": "Wall", "尖": "Spike", "招": "Bait", "容": "Roomy", "滑": "No Slow"}
const TAG_TERM := {"沿": "挡板", "尖": "尖刺", "招": "嘲讽", "容": "大容量", "滑": "防减速"}


# ---------- 出口 ----------

## 物品表里的一件（还没上架：多久一次按它本来的秒数，放在下方）。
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
		A.cx["every"] = "Every %ds" % c.secs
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


## 卡头该写的「Every Ns」：真正按时触发的那个。接满就做的写物品秒数；只有每 2 秒的写每 2 秒；都没有写空（第四轮试玩）。
static func _real_every(c: T.Compiled) -> String:
	if c.mode != T.MODE_HOLD and c.cap > 0 and c.abils.any(func(a): return a.on == "full"):
		return str(A.cx.get("every", "Every %ds" % c.secs))
	if c.abils.any(func(a): return a.on == "tick2"):
		return "Every 2s"
	return ""


static func _falls(c: T.Compiled) -> bool:
	return c.abils.any(func(a): return a.acts.any(func(x): return x["a"] in ["fall", "glue_fall", "fall_as", "dump", "fish"]))


## 战斗里对方的架子是反过来的：写它的卡时左右对调。
static func mirror_lr(s: String) -> String:
	return _swap(s, {"left": "right", "right": "left"})


## 对手架子上的卡：句子是照那件物品的主人写的，「their」其实是玩家。换成站在玩家这边说（整句一起换，不会换两遍）。
const POV := {"you're": "your rival is", "they're": "you're", "you get": "your rival gets", "you fill": "your rival fills",
	"you stop": "your rival stops", "you can": "your rival can", "yours": "your rival's", "your": "your rival's",
	"theirs": "yours", "their": "your", "they": "you", "them": "you"}


static func pov_text(s: String) -> String:
	return _swap(s, POV)


## 整句连标色一起换：标色按新句重算。
static func pov_row(row: Dictionary) -> Dictionary:
	var out := row.duplicate()
	out["text"] = pov_text(str(row.get("text", "")))
	out["marks"] = marks_of(out["text"])
	return out


static func _swap(s: String, table: Dictionary) -> String:
	var rx := RegEx.create_from_string("(?i)\\b(%s)\\b" % "|".join(table.keys()))
	var out := ""
	var at := 0
	for m in rx.search_all(s):
		var word := m.get_string()
		var to: String = table[word.to_lower()]
		out += s.substr(at, m.get_start() - at) + (cap(to) if word[0] != word[0].to_lower() else to)
		at = m.get_end()
	return out + s.substr(at)


static func cap(s: String) -> String:
	return s.substr(0, 1).to_upper() + s.substr(1)


## 一句里要上色的：数字（带小数、百分号、秒、第几）和关键词。
static func marks_of(s: String) -> Array:
	var out: Array = []
	for m in RegEx.create_from_string("[+]?[0-9]+(?:\\.[0-9]+)?(?:-[0-9]+(?:\\.[0-9]+)?)?(?:%|(?:s|st|nd|rd|th)\\b)?").search_all(s):
		out.append({"at": m.get_start(), "len": m.get_end() - m.get_start(), "kind": "num"})
	for h in _find_terms(s):
		out.append({"at": h[0], "len": h[1], "kind": "term", "key": h[2]})
	out.sort_custom(func(a, b): return a["at"] < b["at"])
	return out


# ---------- 一个口一行 ----------
# row：{on, nth, when 什么时候, conds 条件, acts 每个动作一段话, uses 每场几次, notes 句末括号里, after 跟在后面的整句,
#       mod [每几次, 是不是接满, 第几次…], lead 句首（Then）, again 是不是「also」那种}

static func sentences(c: T.Compiled, ov: Array = [], inner: T.Compiled = null, inner_ov: Array = []) -> Array:
	var rows: Array = []
	var flaw := _flaw_text(c)
	for i in c.abils.size():
		var ab: T.Ability = c.abils[i]
		if ab.on == "full" and c.mode == T.MODE_HOLD:   # 憋着不触发的：接满那几条永远不做，不写
			continue
		var row := ability_row(ab, ov[i] if i < ov.size() else [])
		if ab.on == "full" and flaw != "":
			row["notes"].append(flaw)
			flaw = ""
		rows.append(row)
	if inner != null:
		for i in inner.abils.size():
			var ab: T.Ability = inner.abils[i]
			if ab.on != "full":
				continue
			var row := ability_row(ab, inner_ov[i] if i < inner_ov.size() else [])
			row["when"] = INNER_ON
			rows.append(row)
	_note_no_release(c, rows)
	if c.abils.any(func(a): return a.on == "start" and a.acts.any(func(x): return x["a"] == "trait" and x.get("k", "") == "sieve")):
		for r in rows:                                   # 转来的快进它一点也留不住：不说「被快进」（卡面第二批，竹篮）
			if r["on"] == "wet" and r["when"] == str(A.parts()["triggers"]["wet"]["card"]):
				r["when"] = "When a skip reaches it"
	_merge_mod(rows)
	_merge_same(rows)
	_merge_sub(rows)
	_merge_capped(rows)
	_order_nth(rows)
	while _merge_extra(rows):
		pass
	while _merge_whens(rows, true):                       # 做的事一样、时候不同的并成一句：先并能说成一个时候的（跷跷板往哪边歪都算）
		pass
	while rows.size() > MAX_LINES and _merge_whens(rows):   # 句子还多，再把不相干的两个时候也并起来
		pass
	while _line_count(rows) < MAX_LINES and _split_long(rows):
		pass
	return _to_lines(rows)


static func _line_count(rows: Array) -> int:
	return rows.reduce(func(n, r): return n + 1 + r["after"].size(), 0)


## 一行只说一件事：跟在后面的整句（When that slow ends……）有空就另起一行，没空接在同一行；还多就把最后两行并成一行。
static func _to_lines(rows: Array) -> Array:
	var roomy := _line_count(rows) <= MAX_LINES
	var out: Array = []
	for r in rows:
		out.append(sentence(r))
		for t in r["after"]:
			if roomy:
				out.append(str(t) + ".")
			else:
				out[-1] = "%s %s." % [out[-1], t]
	while out.size() > MAX_LINES:
		var last: String = out.pop_back()
		out[-1] = "%s %s" % [out[-1], last]
	return out


static func ability_row(ab: T.Ability, ovs: Array = []) -> Dictionary:
	A.cx["on"] = ab.on
	var said: Array = []
	for k in ab.acts.size():
		said.append(A.act_text(ab.acts[k], ovs[k] if k < ovs.size() else {}))
	var passive := ab.on == "start" and ab.acts.all(func(x): return x["a"] in PASSIVE)
	var when := "" if passive else trigger_text(ab)
	var lead := str(said[0]["pre"]) if not said.is_empty() else ""
	if lead != "" and said.all(func(x): return x["pre"] == lead):   # 全是按秒算的：句首就写「For every 1s it skips ahead」
		when = lead
	else:
		lead = ""
	var conds := PackedStringArray()
	var dumps: bool = ab.acts.any(func(x): return x["a"] in ["dump", "puff", "hand"])
	for code in ab.cond:
		if dumps and T.CONDITIONS[code] == "has_stash":   # 把攒的放下来，「攒着东西时」不用说
			continue
		conds.append(str(A.parts()["conditions"].get(T.CONDITIONS[code], {}).get("card", "")))
	var acts := PackedStringArray()
	var after := PackedStringArray()
	var prev := ""
	var full := {}                                      # 第几个动作 → 不写 it 的写法
	var longs := {}                                     # 写了 it 的那段 → 名字写全的（拆到下一句时换回来）
	var head := "%s, %s" % [when, ", ".join(conds)]
	head = head.replace("the item across", "the item across from it")
	for k in said.size():
		var x: Dictionary = said[k]
		var t: String = x["text"]
		if x["pre"] != "" and lead == "":
			t += " for each second of it"
		var who := A.target(ab.acts[k])
		var many := A.is_many(ab.acts[k].get("who", A.default_who(ab.acts[k]["a"])))
		if who.contains(" item") and head.contains(who):   # 冒号前面刚说过的那件：it（when the item on the right drops a piece: it skips ahead 2s）
			full[k] = t
			t = t.replace(who, "it")
		elif who.contains(" item") and prev == who and k > 0:   # 同一句里第二次说到同一件：that item、those items
			t = t.replace(who, "those items" if many else "that item")
		elif head.contains(" item ") and not head.contains("item of yours"):   # 前面刚说的是别的物品：说自己时写 this item，不写 it
			t = RegEx.create_from_string("^it(?= )").sub(t, "this item").replace(" its next piece", " this item's next piece")
		if head.contains("that pile is big enough"):
			t = t.replace("your heaviest pile", "it")
		prev = who
		acts.append(_with_notes(t, x["paren"], x["tail"]))
		if full.has(k):
			longs[acts[-1]] = _with_notes(full[k], x["paren"], x["tail"])
		if x["more"] != "":
			acts.append(x["more"])
		after.append_array(x["after"])
	acts = _more_mud(_join_dumps(_join_sides(acts)))
	when = _fold_block_conds(ab, when, conds)
	return {"on": ab.on, "nth": ab.nth, "when": when, "conds": conds, "acts": acts, "longs": longs, "after": after, "uses": ab.max_uses,
		"notes": PackedStringArray(), "mod": [ab.mod_a, ab.on == "full", ab.mod_b] if ab.mod_a else []}


## 一个动作：「drop a 44 block (+0.7 per coin), up to 60」。
static func _with_notes(text: String, paren: PackedStringArray, tail: PackedStringArray) -> String:
	if not paren.is_empty():
		text += " (%s)" % ", ".join(paren)
	return text if tail.is_empty() else "%s, %s" % [text, ", ".join(tail)]


## 「When any piece falls in the water, if it's a ball」→「When any ball falls in the water」：
## 条件只是说那个块是什么、是谁的，并进时机，不再单写（第四轮试玩）。
static func _fold_block_conds(ab: T.Ability, when: String, conds: PackedStringArray) -> String:
	for code in ab.cond:
		var name: String = T.CONDITIONS[code]
		var w := when
		match name:
			"ev_round":
				w = when.replace("piece", "ball")
			"ev_own":
				w = when.replace("any ", "your ")
			"ev_opp":
				w = when.replace("any ", "their ")
		var said := str(A.parts()["conditions"].get(name, {}).get("card", ""))
		if w != when and conds.has(said):
			when = w
			conds.remove_at(conds.find(said))
	return when


static func trigger_text(ab: T.Ability) -> String:
	if ab.on == "full":
		return str(A.cx.get("every", "Every so often"))
	var s: String = str(A.parts()["triggers"].get(ab.on, {}).get("card", ab.on))
	if s.contains("{nth}"):
		return s.replace("When", "Each time").replace("bucket {nth}", "a bucket") if ab.nth == 0 else s.replace("{nth}", str(ab.nth))
	if ab.nth > 0:                                   # 「The 5th time the water rises」
		return s.replace("When", "The %s time" % A.nth(ab.nth))
	return s


## 一行拼成一句：「When X, if Y: do this (note) and do that, once per fight.」开场就整场有效的不写什么时候。
## 太长的把「across from it」缩成「across」。
static func sentence(r: Dictionary) -> String:
	var s := _sentence(r)
	return s if core_len(s) <= MAX_CHARS else s.replace(" across from it", " across")


static func _sentence(r: Dictionary) -> String:
	var acts: Array = Array(r["acts"])
	var body := A.join_and(acts)
	if r.get("again", false) and A.is_order(body):
		body = "also " + body
	var notes := PackedStringArray(_mod_notes(r))
	notes.append_array(r["notes"])
	if not notes.is_empty():
		body = "%s (%s)" % [body, ", ".join(notes)] if not body.ends_with(")") else "%s, %s)" % [body.trim_suffix(")"), ", ".join(notes)]
	if int(r["uses"]) > 0:                             # 挂两件事的写「(each once per fight)」，说清是各算各的
		body += (", %s" if acts.size() < 2 else " (each %s)") % uses_text(int(r["uses"]))
	var when: String = r["when"]
	var cond := " and ".join(r["conds"])
	if when != "":
		var w := when if r["mod"].is_empty() else _mod_when(r, when)
		return "%s%s: %s." % [w, ", " + cond if cond != "" else "", body]
	if cond != "":
		return "%s, %s." % [cap(cond), body]
	if str(r.get("lead", "")) != "" and body.begins_with("it "):   # 前一句多半刚说过别的物品：说自己写 this item
		body = "this item " + body.substr(3)
	return cap(str(r.get("lead", "")) + body) + "."


static func uses_text(n: int) -> String:
	return "once per fight" if n == 1 else "up to %d times" % n


## 毛病：头 N 次不生效（dry）、每次轻几成（fade）。上了架的按这一件身上的，没上架的按物品表（审查二 卡面 7）。
static func _flaw_text(c: T.Compiled) -> String:
	var out := PackedStringArray()
	var dry: int = int(A.cx.get("dry", c.dry))
	var fade: int = int(A.cx.get("fade", c.fade))
	if dry > 0:
		out.append("the first time does nothing" if dry == 1 else "the first %d times do nothing" % dry)
	if fade > 0:
		out.append("%s lighter each time, down to 40%%" % A.pct(fade))   # 按次数线性减、算开场那块（第三轮审查 36）
	return ", ".join(out)


## 攒了、这张卡上又没有哪句把攒的放下来或递出去：头一处「save」后面注一句（卡面第二批盲读：「攒到什么时候放」卡上没有）。
static func _note_no_release(c: T.Compiled, rows: Array) -> void:
	var releases := func(x: Dictionary) -> bool: return x["a"] in ["dump", "puff"] or (x["a"] == "hand" and not x.get("pull", 0))
	if c.abils.any(func(a): return a.acts.any(releases)):
		return
	for r in rows:
		var acts: PackedStringArray = r["acts"]
		for k in acts.size():
			if acts[k].begins_with("save "):
				acts[k] = _add_note(acts[k], NO_RELEASE)
				r["acts"] = acts
				return


## 往一个动作的括号里再加一句；括号后面可能还有「, up to 40」。
static func _add_note(act: String, note: String) -> String:
	if act.contains(")"):
		return act.replace(")", ", %s)" % note)
	var at := act.find(", up to")
	return "%s (%s)" % [act, note] if at < 0 else "%s (%s)%s" % [act.substr(0, at), note, act.substr(at)]


# ---------- 每几次一回 ----------

## 接满引动、只有一个「第几次」的：秒数乘上去，「Every 18s」。
static func _mod_when(r: Dictionary, when: String) -> String:
	var m: Array = r["mod"]
	if bool(m[1]) and m.size() == 3:
		var re := RegEx.create_from_string("^Every ([0-9]+(?:\\.[0-9])?)s")
		var hit := re.search(when)
		if hit:
			var t10 := int(round(float(hit.get_string(1)) * 10.0)) * int(m[0])
			return re.sub(when, "Every %ss" % A.frac(t10, 10))
	return when


static func _mod_notes(r: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var m: Array = r["mod"]
	if m.is_empty():
		return out
	var a: int = m[0]
	var bs: Array = m.slice(2)
	if bs.size() >= a or (bool(m[1]) and bs.size() == 1):
		return out
	if bs.size() == 1:
		out.append("only every %s time" % A.nth(a))
		return out
	var skips: Array = range(1, a + 1).filter(func(k): return not bs.any(func(x): return int(x) % a == k % a))
	if skips == [a]:
		out.append("but not every %s time" % A.nth(a))
	else:
		out.append("but not the %s of every %d times" % [A.join_and(skips.map(func(k): return A.nth(k))), a])
	return out


# ---------- 并行 ----------

## 只差「第几次」的几个口并成一行。
static func _merge_mod(rows: Array) -> void:
	var k := 0
	while k < rows.size():
		var j := k + 1
		while j < rows.size():
			var a: Dictionary = rows[k]
			var b: Dictionary = rows[j]
			if not a["mod"].is_empty() and not b["mod"].is_empty() and a["mod"][0] == b["mod"][0] and _key(a) == _key(b):
				a["mod"] = a["mod"] + [b["mod"][2]]
				rows.remove_at(j)
			else:
				j += 1
		k += 1


static func _key(r: Dictionary) -> String:
	return "%s|%s|%s|%d" % [r["when"], ",".join(r["conds"]), ",".join(r["acts"]), r["uses"]]


## 同一个时候、同样的条件和次数限制的几条口并成一句；一模一样的动作只写一次，带上「twice」。
static func _merge_same(rows: Array) -> void:
	var k := 0
	while k < rows.size():
		var a: Dictionary = rows[k]
		var j := k + 1
		while j < rows.size():
			var b: Dictionary = rows[j]
			if a["when"] != "" and a["when"] == b["when"] and a["conds"] == b["conds"] and a["uses"] == b["uses"] \
					and a["mod"].is_empty() and b["mod"].is_empty():
				a["acts"] = _more_mud(a["acts"] + b["acts"])
				a["longs"] = a["longs"].merged(b["longs"])
				a["after"] = a["after"] + b["after"]
				a["notes"] = a["notes"] + b["notes"]
				rows.remove_at(j)
			else:
				j += 1
		a["acts"] = _count_same(a["acts"])
		_stash_order(a)
		k += 1


## 同一句里放两回泥巴：后一回写 more，不然像写重了。
static func _more_mud(acts: PackedStringArray) -> PackedStringArray:
	var rx := RegEx.create_from_string("^drop ([0-9]+) mud$")
	var seen := false
	for i in acts.size():
		if rx.search(acts[i]) != null:
			if seen:
				acts[i] = rx.sub(acts[i], "drop $1 more mud")
			seen = true
	return acts


static func _count_same(acts: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for t in acts:
		if not t in out:
			out.append(t)
	for i in out.size():
		var times := acts.count(out[i])
		if times > 1:
			out[i] = _add_times(out[i], "twice" if times == 2 else "%d times" % times)
	return out


static func _add_times(act: String, times: String) -> String:
	var cuts := [act.find(" ("), act.find(", ")].filter(func(x): return x >= 0)
	var at: int = act.length() if cuts.is_empty() else cuts.min()
	return "%s %s%s" % [act.substr(0, at), times, act.substr(at)]


## 同一下先放下攒的、再吃新的：按人想的顺序说「eat 44 of ... Next time, drop it as a ball.」（统筹 12-27）
static func _stash_order(r: Dictionary) -> void:
	var acts: PackedStringArray = r["acts"]
	var head := "drop all saved weight as "
	var at := -1
	for i in acts.size():
		if acts[i].begins_with(head) and not acts[i].contains("("):
			at = i
	if at < 0:
		return
	for j in range(at + 1, acts.size()):
		if acts[j].begins_with("eat ") or acts[j].begins_with("save "):
			var shape := acts[at].substr(head.length())
			acts.remove_at(at)
			r["acts"] = acts
			r["after"] = PackedStringArray(["Next time, drop what it %s as %s" % ["ate" if acts[j - 1].begins_with("eat ") else "saved", shape]]) + r["after"]
			return


## 右边所有物品和左边所有物品做同一件事、数也一样：并成「all other items」（卡面第二批，骨牌）。
static func _join_sides(acts: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	var gone := -1
	for k in acts.size():
		if k == gone:
			continue
		var t := acts[k]
		for pair in [["all items on the right", "all items on the left", "all your other items"], ["each item on the right", "each item on the left", "each of your other items"],
				["make all your balls roll one zone", "make all their balls roll one zone", "all balls roll one zone, yours and theirs"],
				["make all their balls roll one zone", "make all your balls roll one zone", "all balls roll one zone, yours and theirs"]]:
			var twin := acts.find(t.replace(pair[0], pair[1]))
			if t.contains(pair[0]) and twin > k:
				gone = twin
				t = t.replace(pair[0], pair[2])
		out.append(t)
	return out


## 左边、自己、右边一起把攒的放下来：主语并成一个（船锚，统筹 12-27）。
static func _join_dumps(acts: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray(acts)
	for shape in A.SHAPE_Q:
		var said := ["drop all saved weight as " + shape, "all items on the left drop all saved weight as " + shape, "all items on the right drop all saved weight as " + shape]
		if said.all(func(t): return out.has(t)):
			var at: int = said.map(func(t): return out.find(t)).min()
			out = PackedStringArray(Array(out).filter(func(t): return not t in said))
			out.insert(at, "all your items drop all their saved weight" + ("" if shape == "mud" else " as %ss" % shape.get_slice(" ", 1)) + (" as mud" if shape == "mud" else ""))
	return out


## 大时机包含小时机的（水井、圆底锅）：小时机那条另起一行、紧跟在后面，写 also（第五轮试玩：一句两个条件读三遍才懂）。
## 「When any piece falls in the water: drop a 56 block.」「When your piece falls in the water: also drop a 56 block.」
const SUB_ON := {"sink_any": ["sink_own", "sink_opp"], "side_fall": ["out_fall", "in_fall"]}


static func _merge_sub(rows: Array) -> void:
	for a in rows.duplicate():
		var subs: Array = SUB_ON.get(str(a["on"]), [])
		if subs.is_empty() or not a["conds"].is_empty() or not a["mod"].is_empty():
			continue
		for b in rows.filter(func(x): return str(x["on"]) in subs and not x.get("again", false)):
			b["again"] = true
			_move_after(rows, b, a)


## 把 b 挪到 a 后面、a 已有的「also」行之后。
static func _move_after(rows: Array, b: Dictionary, a: Dictionary) -> void:
	rows.erase(b)
	var at := rows.find(a) + 1
	while at < rows.size() and rows[at].get("again", false):
		at += 1
	rows.insert(at, b)


## 同一个时候两条，只有一条限次数：限次数的另起一句写「Then ……, up to 5 times.」，次数只管它（门把手，统筹 12-27）。
static func _merge_capped(rows: Array) -> void:
	for a in rows.duplicate():
		if a["when"] == "" or a["uses"] or not a["mod"].is_empty():
			continue
		for b in rows.duplicate():
			if b == a or b["when"] != a["when"] or b["conds"] != a["conds"] or not b["mod"].is_empty() or not b["uses"]:
				continue
			b["when"] = ""
			b["conds"] = PackedStringArray()
			b["lead"] = THEN
			rows.erase(b)
			rows.insert(rows.find(a) + 1, b)
			return


## 同一个时候，后一条只多一个条件的：一个条件一行（第五轮试玩），紧跟在后面，时候不再写：
## 「Every 6s: drop a 59 ball.」「If it has saved weight, also drop a 68 ball.」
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
					or not a["mod"].is_empty() or not b["mod"].is_empty() or not (b["uses"] == 0 or b["uses"] == a["uses"]):
				continue
			b["when"] = ""
			b["again"] = true
			_move_after(rows, b, a)
			return true
	return false


## 做的事一样、时候不同的并成一句：「When the seesaw tips: ……」
static func _merge_whens(rows: Array, short_only: bool = false) -> bool:
	for i in rows.size():
		for j in range(i + 1, rows.size()):
			var a: Dictionary = rows[i]
			var b: Dictionary = rows[j]
			if ",".join(a["acts"]) != ",".join(b["acts"]) or a["conds"] != b["conds"] or a["uses"] != b["uses"] \
					or a["when"] == "" or b["when"] == "":
				continue
			var when := join_on(a["when"], b["when"])
			if short_only and when.contains(" or when "):   # 两个不相干的时机要读两遍：放得下就各写一句（卡面第二批）
				continue
			a["when"] = when
			rows.remove_at(j)
			return true
	return false


## 几个时候并成一个，一样的只写一份。
static func join_on(a: String, b: String) -> String:
	if a == b:
		return a
	var tr: Dictionary = A.parts()["triggers"]
	var low := str(tr["low"]["card"])
	var high := str(tr["high"]["card"])
	var both := [low, high]
	if a in both and b in both:                       # 板子往哪边歪都算
		return "When the seesaw tips"
	var tilt := ["When the seesaw tips", str(tr["flat"]["card"])]
	if a in tilt and b in tilt:
		return "When the seesaw tips or levels out"
	var rx := RegEx.create_from_string("^(When (?:you|they) fill bucket |The )([0-9]+)(st|nd|rd|th|)( time .*|)$")
	var ma := rx.search(a)
	var mb := rx.search(b)
	if ma and mb and ma.get_string(1) == mb.get_string(1) and ma.get_string(4) == mb.get_string(4):   # 「When they fill bucket 1 or 2」
		var ns := [ma.get_string(2).to_int(), mb.get_string(2).to_int()]
		ns.sort()
		if ma.get_string(4) == "":
			return "%s%d or %d" % [ma.get_string(1), ns[0], ns[1]]
		return "The %s and %s%s" % [A.nth(ns[0]), A.nth(ns[1]), ma.get_string(4)]
	return "%s or %s" % [a, b.substr(0, 1).to_lower() + b.substr(1)]


## 同一种「第几桶」「第几次」的几条按先后排，小的在前（统筹 12-27）。
static func _order_nth(rows: Array) -> void:
	for on in ["call_me", "call_opp", "rise"]:
		var idx: Array = range(rows.size()).filter(func(k): return rows[k]["on"] == on and int(rows[k]["nth"]) > 0)
		var sorted_rows: Array = idx.map(func(k): return rows[k])
		sorted_rows.sort_custom(func(x, y): return int(x["nth"]) < int(y["nth"]))
		for q in idx.size():
			rows[idx[q]] = sorted_rows[q]


# ---------- 太长的拆开 ----------

## 句子太长、卡上还有空：多个动作的拆成两句，后一句写「Then ……」。每场几次的，两句都写；每几次一回的不拆。
static func _split_long(rows: Array) -> bool:
	for i in rows.size():
		var r: Dictionary = rows[i]
		var acts: PackedStringArray = r["acts"]
		var far := _split_land(r)
		if not far.is_empty():
			rows[i] = far
			return true
		if acts.size() < 2 or core_len(sentence(r)) <= MAX_CHARS or not r["notes"].is_empty() or not _mod_notes(r).is_empty():
			continue
		var keep := acts.size() - 1
		while keep > 1 and core_len(sentence(_with_acts(r, acts.slice(0, keep)))) > MAX_CHARS:
			keep -= 1
		var passive: bool = r["when"] == "" and str(r.get("lead", "")) == "" and r["conds"].is_empty() and not r.get("again", false)
		var rest := _with_acts(r, PackedStringArray(Array(acts.slice(keep)).map(func(t): return r["longs"].get(t, t))))
		rest["on"] = ""
		rest["when"] = ""
		rest["again"] = false
		rest["conds"] = PackedStringArray()
		rest["mod"] = []
		rest["lead"] = "" if passive else THEN          # 开场就整场有效的拆开不写 Then（第五轮试玩）
		r["after"] = PackedStringArray()
		rows[i] = _with_acts(r, acts.slice(0, keep))
		rows.insert(i + 1, rest)
		return true
	return false


## 只有「全部放下来」一件事、还是太长的：放到哪一段另起一句。
## 「When you stop filling a bucket: drop all saved weight as a block.」「It lands in the outer zone.」
static func _split_land(r: Dictionary) -> Dictionary:
	if r["acts"].size() != 1 or core_len(sentence(r)) <= MAX_CHARS:
		return {}
	var m := RegEx.create_from_string("^(drop all saved weight as [a-z ]+?)( in the (?:inner|middle|outer) zone)$").search(r["acts"][0])
	if m == null:
		return {}
	var out := _with_acts(r, PackedStringArray([m.get_string(1)]))
	out["after"] = PackedStringArray([("It lands" if not m.get_string(1).ends_with("s") else "They land") + m.get_string(2)]) + r["after"]
	return out


static func _with_acts(r: Dictionary, acts: PackedStringArray) -> Dictionary:
	var c := r.duplicate()
	c["acts"] = acts
	return c


## 去掉括号和句尾的限制以后几个字母（空格不算）：一句不超过 64 个按这个数。一条里有两句的，按最长那句算。
static func core_len(t: String) -> int:
	var bare := RegEx.create_from_string(" \\([^)]*\\)").sub(t, "", true)
	bare = RegEx.create_from_string(", (?:up to [+-]?[0-9.]+(?:s|%)?(?: times| power)?|once per fight)(?=[,.]|$)").sub(bare, "", true)
	var most := 0
	for part in bare.split(". ", false):
		most = maxi(most, part.trim_suffix(".").replace(" ", "").length() + 1)
	return most


# ---------- 兼容和小工具 ----------

static func parts() -> Dictionary:
	return A.parts()


## 一句几个字母（空格不算）。
static func line_len(line: Dictionary) -> int:
	var n := 0
	for key in ["on", "do", "to", "limit"]:
		n += str(line.get(key, "")).replace(" ", "").length()
	return n


static func _frac(n: int, per: int) -> String:
	return A.frac(n, per)


static func cheng(p: int) -> String:
	return A.pct(p)


# ---------- 名词解释的词 ----------

const TERMS_PATH := "res://data/story/terms.json"
static var _term_rx: RegEx
static var _term_of: Dictionary = {}


## 名词解释表（data/story/terms.json）：键是编号，forms 是它在句子里的英文词形（Slow、slowed、slows……），整词认、不分大小写。
static func _load_terms() -> void:
	if _term_rx != null:
		return
	var got: Variant = IO.load_json(TERMS_PATH) if FileAccess.file_exists(TERMS_PATH) else null
	for k in (got.get("terms", {}) if got is Dictionary else {}):
		for w in got["terms"][k].get("forms", []):
			_term_of[str(w).to_lower()] = k
	var words: Array = _term_of.keys()
	words.sort_custom(func(a, b): return a.length() > b.length())   # 长的先认：falls in the water 不算成 the water
	_term_rx = RegEx.create_from_string("(?i)\\b(?:%s)\\b" % ("|".join(words) if not words.is_empty() else "$^"))


## 一句里的关键词：[[位置, 长度, 编号]]，按先后。
static func _find_terms(s: String) -> Array:
	_load_terms()
	return _term_rx.search_all(s).map(func(m): return [m.get_start(), m.get_end() - m.get_start(), _term_of[m.get_string().to_lower()]])


## 一张卡的字里出现了名词解释的哪些词（编号），按卡面顺序，不重复。
static func term_hits(lines: Array) -> Array:
	var found: Array = []
	for l in lines:
		for key in ["on", "do", "to", "limit"]:
			for h in _find_terms(str(l.get(key, ""))):
				if not h[2] in found:
					found.append(h[2])
	return found
