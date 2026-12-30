class_name RunOldText
## 中文版存下来的一局里还躺着整句中文（路口卡、店里那句、往局的自己说的话……）。
## 读档时过一遍：凡是带中文的句子，按编号重新拼；拼不出就去掉那一句（22 号第 6 节：存档里只认编号）。
## 编号字段（who、place、kind、flags、fams……）照旧是中文，一个不动，判断「带不带中文」也不看它们。不动随机数。
## 中文那一套只改中文版存的档（content 末尾没有 RunFlow.LANG_MARK）。
## 英文版早几版存的整句按 RESTATE 换成现在的句式：只认那几种句子，别的字、编号、数一个不动。

static var _cjk: RegEx = RegEx.create_from_string("[\\x{3000}-\\x{303f}\\x{3400}-\\x{9fff}\\x{ff00}-\\x{ffef}]")


## 换过的英文句式：旧写法 → 现在的写法（卡片、木板、对手的招、店铺特色、排着的话）。
const RESTATE := [
	["\\b([Pp])ush ([0-9]+ of [^.:()]*?)(?: (in|out))(?=[.,) ]|$)(?! the)", "$1ush $3 $2"],
	["\\b(pushes|pulls) (your [a-z ]*?pile) in\\b(?! the)", "$1 in $2"],
	["\\bdrop it all as ", "drop all saved weight as "],
	["\\b(split [0-9]+ of [^.:()]*?),? in and out\\b", "$1, half in and half out"],
	["half goes in and half goes out", "half in and half out"],
	["add 3 bubbles under all 3 of (their|your) zones", "add 3 bubbles, one under each of $1 zones"],
	["(add 3 bubbles worth [a-z ]+?) under all 3 of (their|your) zones", "$1, one under each of $2 zones"],
	["^(At level [0-9]), instead ((?:when|every|for|at the) [^:]*: .*?)(?= \\(|, up to |, once per fight|\\.$)", "$1, $2 instead"],
	["^(At level [0-9]), instead ([a-z0-9][^:]*?)(?= \\(|, up to |, once per fight|\\.$)", "$1: $2 instead"],
	["\\bper 1s of it\\b", "for each second of it"],
	["\\(the max\\)", "(max)"],
	["[Ii]f your heaviest pile is big enough", "If that pile is big enough"],
	["When the slow ends", "When that slow ends"],
	["piece shaped like the heaviest", "piece matching the heaviest"],
	["s if it has saved weight\\)", "s if this item saved weight)"],
	["(At level [0-9], )by day, (get 1 coin the next morning)", "$1$2"],
	["By day: get 1 coin the next morning", "Get 1 coin the next morning"],
	["^(Has more|More) Skipping items", "$1 Time Skips items"],
	["^(Has more|More) Big Hits items", "$1 Saving Up items"],
	["It's (.+?) that we stayed because we LIKE rain", "We voted $1 that we stayed because we LIKE rain"],
]
static var _restate_rx: Array = RESTATE.map(func(p): return [RegEx.create_from_string(p[0]), p[1]])


static func restate(t: String) -> String:
	for p in _restate_rx:
		t = (p[0] as RegEx).sub(t, p[1], true)
	return t


## 整份存档走一遍；带标色的那种 {text, marks}，字变了标色跟着重算。
static func _restate_all(v: Variant) -> void:
	if v is Array:
		for i in v.size():
			if v[i] is String:
				v[i] = restate(v[i])
			else:
				_restate_all(v[i])
	elif v is Dictionary:
		for k in v:
			if v[k] is String:
				if not ID_KEYS.has(str(k)):
					var now := restate(v[k])
					if now != v[k]:
						v[k] = now
						if str(k) == "text" and v.get("marks") is Array and (v["marks"] as Array).all(func(m): return m is Dictionary and m.has("at")):
							v["marks"] = Phrase.marks_of(now)
			else:
				_restate_all(v[k])


static func has_cjk(v: Variant) -> bool:
	return v is String and _cjk.search(v) != null


## 这些键里的中文是编号，不是给玩家看的字。
const ID_KEYS := ["who", "fam", "fams", "fam5", "place", "kind", "what", "id", "tags", "shape", "from", "to", "cast",
	"keeper", "key", "terms", "want", "seg", "reason", "type", "hint", "foe", "side"]


## 显示字段里有没有中文：编号键下的字符串（和字符串数组）不算，字典照样往里看。
static func shows_cjk(v: Variant) -> bool:
	if v is Dictionary:
		for k in v:
			var x: Variant = v[k]
			if ID_KEYS.has(str(k)) and (x is String or (x is Array and (x as Array).all(func(i): return i is String))):
				continue
			if shows_cjk(x):
				return true
		return false
	if v is Array:
		return (v as Array).any(func(x): return shows_cjk(x))
	return has_cjk(v)


## 这一坨里有没有带中文的显示字段（只看给定的几个键）。
static func _dirty(d: Dictionary, keys: Array) -> bool:
	return keys.any(func(k): return d.has(k) and shows_cjk(d[k]))


static func is_old(d: Dictionary) -> bool:
	return not str(d.get("content", "")).ends_with(RunFlow.LANG_MARK)


## 旧的往局对手名「第 2 局的你」换成现在的叫法；不是这种名字返回空串。
static func past_name(who: String) -> String:
	var m := RegEx.create_from_string("^第 ?([0-9]+) ?局的你$").search(who)
	return RunFoes.PAST_NAME % int(m.get_string(1)) if m != null else ""


## 一局。就地改。改过一回就记上标记，下回不再动。
static func run(s: Dictionary) -> void:
	_restate_all(s)
	if not is_old(s):
		return
	s["content"] = str(s.get("content", "")) + RunFlow.LANG_MARK
	_names(s)
	_past_list(s.get("past", []))
	for h in s.get("history", []):
		if h is Dictionary and past_name(str(h.get("foe", ""))) != "":
			h["foe"] = past_name(str(h["foe"]))
	if s.get("tonight") is Dictionary:
		_foe(s, s["tonight"], int(s.get("day", 1)))
	if s.get("next_pin") is Dictionary and s["next_pin"].get("foe") is Dictionary:
		_foe(s, s["next_pin"]["foe"], int(s["next_pin"].get("day", 1)))
	for k in ["news", "says"]:
		if s.get(k) is Array:
			s[k] = (s[k] as Array).filter(func(x): return not (x is Dictionary and has_cjk(x.get("text", ""))))
	if s.get("notes") is Array:
		s["notes"] = (s["notes"] as Array).filter(func(x): return not has_cjk(x))
	_report(s)
	_report(s.get("meta_delta", {}))
	if s.get("morning") is Dictionary and shows_cjk(s["morning"]):
		s["morning"] = _morning(s)
	_later(s.get("later", []))
	if s.get("meta_delta") is Dictionary:
		_later(s["meta_delta"].get("later", []))
		if s["meta_delta"].get("past") is Dictionary:
			_past_list([s["meta_delta"]["past"]])
	if s.get("now") is Dictionary:
		_now(s, s["now"], str(s.get("phase", "")))


## 跨局记录里的往局阵容、带到下一局的话。
static func meta(m: Dictionary) -> void:
	_restate_all(m)
	if not is_old(m):
		return
	m["content"] = str(m.get("content", "")) + RunFlow.LANG_MARK
	_past_list(m.get("past", []))
	_report(m)
	_later(m.get("later_next", []))


static func _report(d: Variant) -> void:
	if d is Dictionary and d.get("report") is Dictionary and shows_cjk(d["report"]):
		d["report"] = {}


static func _past_list(past: Variant) -> void:
	if not past is Array:
		return
	for p in past:
		if p is Dictionary and _dirty(p, ["line", "origin"]):
			p["line"] = RunEnd.past_line(p)
			p["origin"] = RunEnd.past_origin(p)


## 物品、配件、强化这类 {id, name}：名字是旧的中文就按编号换成现在的。
static func _names(v: Variant) -> void:
	if v is Array:
		for x in v:
			_names(x)
		return
	if not v is Dictionary:
		return
	for k in v:
		_names(v[k])
	if v.has("id") and has_cjk(v.get("name", null)):
		var id := str(v["id"])
		for table in [RunData.items(), SysData.db().get("parts", {}), SysData.db().get("planks", {}), SysData.db().get("dents", {})]:
			if (table as Dictionary).has(id):
				v["name"] = str(table[id].get("name", id))
				return


## 排着的后续里那句话：场面数据里同一位、同一个时候的那句只有一条时换上它，否则这句不说了。
static func _later(list: Variant) -> void:
	if not list is Array:
		return
	for e in list:
		if not (e is Dictionary and e.get("say") is Dictionary and has_cjk(e["say"].get("text", ""))):
			continue
		var say: Variant = _say_of(str(e.get("scene", "")), e)
		if say == null:
			e.erase("say")
		else:
			e["say"] = say


static func _say_of(scene_id: String, e: Dictionary) -> Variant:
	var sc := RunScenesData.by_id(scene_id)
	var head := str(e.get("after", "")).get_slice(":", 0)
	var hits: Array = []
	for ch in sc.get("choices", []):
		for l in ch.get("later", []):
			if l is Dictionary and l.get("say") is Dictionary and str(l.get("after", "")).get_slice(":", 0) == head \
					and str(l["say"].get("who", "")) == str(e["say"].get("who", "")) and not has_cjk(l["say"].get("text", "")):
				hits.append(l["say"])
	return (hits[0] as Dictionary).duplicate(true) if hits.size() == 1 else null


## 对手那份字典（今晚的、钉住的、路口卡里的野物）：阵容不动，只换字。
static func _foe(s: Dictionary, t: Dictionary, day: int) -> void:
	if past_name(str(t.get("name", ""))) != "":
		t["name"] = past_name(str(t["name"]))
	var wild := str(t.get("kind", "")) == "野物"
	if not _dirty(t, ["origin", "line", "trick"] + (["name"] if wild else [])):
		return
	if str(t.get("kind", "")) == "往局":
		var rec: Array = s.get("past", []).filter(func(p): return RunFoes.PAST_NAME % int(p.get("run", -1)) == str(t.get("name", "")))
		t["origin"] = RunEnd.past_origin(rec[-1]) if not rec.is_empty() else ""
		t["line"] = RunEnd.past_line(rec[-1]) if not rec.is_empty() else ""
		t["trick"] = ""
		return
	var src := _wild_row(t, day) if wild else _neighbor_row(t, day)
	if wild:
		t["name"] = str(src.get("name", "A wild one"))
		t["origin"] = RunFoes.ORIGIN_WILD
	else:
		t["origin"] = RunFoes.ORIGIN_JAR if str(t.get("name", "")) == "封口" else RunFoes.ORIGIN_NEIGHBOR
	var had_trick := str(t.get("trick", "")) != ""
	t["line"] = str(src.get("line", ""))
	t["trick"] = str(src.get("trick", "")) if had_trick else ""
	for k in ["line", "trick"]:
		if has_cjk(t[k]):
			t[k] = ""  # 数据那一份还没换成英文


static func _ids(items: Array) -> Array:
	var out: Array = []
	for u in items:
		if not out.has(str(u.get("id", ""))):
			out.append(str(u.get("id", "")))
	out.sort()
	return out


static func _wild_row(t: Dictionary, day: int) -> Dictionary:
	var want := _ids(t.get("items", []))
	for w in RunData.cached_json("res://data/foes/wild.json", []):
		if _ids(w.get("by_day", {}).get(str(day), [])) == want:
			return w
	return {}


static func _neighbor_row(t: Dictionary, day: int) -> Dictionary:
	var want := _ids(t.get("items", []))
	var loose := {}
	for d in range(1, int(RunEconomy.e("days"))):
		var path := "res://data/foes/d%d.json" % d
		if not FileAccess.file_exists(path):
			continue
		for x in RunData.cached_json(path, []):
			if str(x.get("who", "")) != str(t.get("name", "")):
				continue
			if str(x.get("id", "")) == str(t.get("set", "-")) or (d == day and _ids(x.get("items", [])) == want):
				return x
			if _ids(x.get("items", [])) == want:
				loose = x
	return loose


static func _morning(s: Dictionary) -> Variant:
	var probe := s.duplicate(true)
	probe["fam5_told"] = false if (s["morning"].get("items", []) as Array).any(func(i): return str(i.get("what", "")) == "fam5") else s.get("fam5_told", false)
	var m: Variant = RunMorning.build(probe)
	return m if m != null and not shows_cjk(m) else null


## 当前这一页。
static func _now(s: Dictionary, now: Dictionary, phase: String) -> void:
	if now.get("foe") is Dictionary and now["foe"].has("kind"):
		_foe(s, now["foe"], int(s.get("day", 1)))
	for k in ["foe_name"]:
		if past_name(str(now.get(k, ""))) != "":
			now[k] = past_name(str(now[k]))
	if now.get("scene_now") is Dictionary:
		_now(s, now["scene_now"], "event")
	for e in now.get("after", []) if now.get("after") is Array else []:
		if e is Dictionary and e.get("reply") is Dictionary and has_cjk(e["reply"].get("text", "")):
			e.erase("reply")
	if now.get("then") is Dictionary and now["then"].get("reply") is Dictionary and has_cjk(now["then"]["reply"].get("text", "")):
		now["then"].erase("reply")
	# 场面里对方回的话、拿到什么、接的那句招呼：拼不回原来那一项，不出
	if now.get("reply") is Dictionary and has_cjk(now["reply"].get("text", "")):
		now["reply"] = null
		now["reply_more"] = []
	if has_cjk(now.get("gain", "")):
		now["gain"] = ""
	if now.get("bark") is Dictionary and has_cjk(now["bark"].get("text", "")):
		now.erase("bark")
	if now.get("foe_say") is Dictionary and has_cjk(now["foe_say"].get("text", "")):
		now["foe_say"] = {}
	if now.get("sum") is Dictionary and has_cjk(now["sum"].get("tip", "")):
		now["sum"].erase("tip")
	match phase:
		"map", "wild":
			for o in now.get("options", []):
				_option(s, o)
		"shop":
			_shop(s, now)
		"pick":
			_pick(s, now)
		"night":
			if _dirty(now, ["gains", "events", "tomorrow"]):
				now["gains"] = (now.get("gains", []) as Array).filter(func(x): return not has_cjk(x))
				now["events"] = (now.get("events", []) as Array).filter(func(x): return not has_cjk(x))
				now["tomorrow"] = RunNight._tomorrow(s)
		"battle", "result":
			if shows_cjk(now.get("me_cards", [])) and s.get("shelf") is Array:
				now["me_cards"] = s["shelf"].map(func(h): return RunCards.card(h, {"side": RunCards.side_of(s)}))
			if shows_cjk(now.get("foe_cards", [])):
				var f: Dictionary = s.get("tonight", {}) if str(now.get("kind", "")) == "night" else now.get("foe", {})
				now["foe_cards"] = RunView._foe_cards(f.get("items", []))
		"end":
			for c in now.get("choices", []):
				if has_cjk(c.get("text", "")):
					c["text"] = "Under the planks" if str(c.get("kind", "")) == "今晚我来" else "The lid"


static func _shop(s: Dictionary, now: Dictionary) -> void:
	var keeper := str(now.get("keeper", ""))
	if has_cjk(now.get("line", "")):
		now["line"] = ""
	if now.get("trait") is Dictionary and has_cjk(now["trait"].get("text", "")):
		var tr := RunTraits.of(s, keeper, str(now["trait"].get("fam", "")))
		now["trait"]["text"] = str(tr.get("text", ""))
	for p in now.get("parts", []):
		if _dirty(p, ["name", "text"]):
			var row: Dictionary = SysData.db().get("parts", {}).get(str(p.get("id", "")), {})
			p["name"] = str(row.get("name", p.get("id", "")))
			p["text"] = str(row.get("text", ""))


static func _pick(s: Dictionary, now: Dictionary) -> void:
	if not has_cjk(now.get("ask", "")):
		return
	var then: Dictionary = now.get("then", {}) if now.get("then") is Dictionary else {}
	match str(then.get("do", "")):
		"quest_in":
			now["ask"] = "Pick an empty item to carry: %s" % RunQuests.by_n(int(then.get("quest", 0)), s).get("name", "delivery")
		"deliver_dent":
			now["ask"] = "No room for another perk. Pick one to replace, or skip."
		_:
			now["ask"] = "Pick one"


## 路口和路边战斗的卡片：按 pay 里的编号重写。
static func _option(s: Dictionary, o: Dictionary) -> void:
	var pay: Dictionary = o.get("pay", {}) if o.get("pay") is Dictionary else {}
	if pay.get("foe") is Dictionary:
		_foe(s, pay["foe"], int(s.get("day", 1)))
	if pay.get("loot") is Dictionary:
		_names(pay["loot"])
	if not _dirty(o, ["name", "line", "reward", "need", "last", "weight"]):
		return
	if str(o.get("weight", "")) != "":
		o["weight"] = str({"简单": "Easy", "普通": "Normal", "困难": "Hard"}.get(str(o["weight"]), ""))
	var last := str(o.get("last", "")) != ""
	o["need"] = ""
	o["last"] = ""
	if pay.has("keeper"):
		var who := str(pay["keeper"])
		var tr := RunTraits.of(s, who, str(pay.get("fam", "")))
		o["name"] = RunWords.shop_name(who)
		o["line"] = str(tr.get("text", "")) if not tr.is_empty() else "Sells items."
		o["reward"] = "Buy and sell"
	elif pay.has("foe"):
		var foe: Dictionary = pay["foe"]
		o["name"] = str(foe.get("name", ""))
		o["who"] = str(foe.get("name", ""))
		o["line"] = str(foe.get("line", ""))
		var loot := str(RunData.item(str(pay.get("loot", {}).get("id", ""))).get("name", ""))
		o["reward"] = "Win: %s and %s" % [loot, Plural.of(int(pay.get("money", 0)), "coin")]
	elif pay.has("scene"):
		var sc := RunScenesData.by_id(str(pay["scene"]))
		o["name"] = str(sc.get("title", ""))
		o["line"] = str(sc.get("stage", ""))
		o["need"] = RunMap._need_hint(sc)
		o["reward"] = RunMap._reward_hint(sc)
		o["last"] = RunMap.LAST_CHANCE if last else ""
	elif pay.has("offer"):
		var q := RunQuests.by_n(int(pay["offer"]), s)
		o["name"] = "A delivery for you"
		o["line"] = "%s is holding something." % RunWords.who_show(str(q.get("from", "")))
		o["need"] = RunMap.OFFER_NEED
		o["reward"] = RunMap._quest_pay(q, true)
	elif pay.has("deliver"):
		var qd := RunQuests.by_id(str(pay.get("quest", "")), s)
		var to := str(RunMap.recipient(s, qd).get("to", qd.get("to", "")))
		o["name"] = "Deliver: %s" % qd.get("name", "")
		o["line"] = RunMap._deliver_line(to, str(qd.get("name", "")))
		o["need"] = "Needs: hand over %s" % qd.get("name", "")
		o["reward"] = RunMap._quest_pay(qd)
		o["last"] = "Last day today" if last else ""
