class_name RunEvents
## 「事」：写好的场面、托付上门、送托付。管画面上的字、选项标签、选了以后发生什么。
## 选项标签按 06 第 7.2 节由后果生成（RunMarks），不预告故事结果。

const CN_DIGITS := ["零", "一", "二", "三", "四", "五", "六", "七", "八", "九"]


static func start_scene(state: Dictionary, sc: Dictionary) -> void:
	state["now"] = {"kind": "scene", "id": sc["id"], "bind": RunScenesData.bind(state, sc), "reply": null, "after": []}
	keep_names(state, state["now"]["bind"])
	state["seen"].append(str(sc["id"]))
	for c in sc.get("clue", []):
		count_clue(state, str(c))
	_meet(state, sc.get("cast", []))
	var cast: Array = sc.get("cast", [])
	if not cast.is_empty():
		var bark := RunWords.scene_bark(state, str(cast[0]))  # 垫子、封口坛不开店：带条件的招呼在这里接一句（写作线第 7 条）
		if not bark.is_empty():
			state["now"]["bark"] = bark


static func start_offer(state: Dictionary, qn: int) -> void:
	state["now"] = {"kind": "offer", "quest": qn, "reply": null, "after": [], "bind": {}}
	state["offered"].append(qn)
	_meet(state, [str(RunQuests.by_n(qn, state).get("from", ""))])


## meet：算不算「见了收件人一面」。傍晚当面交能来回点，同一晚只算头一回（深查 5）。
static func start_delivery(state: Dictionary, uid: int, qid: String = "", meet: bool = true) -> void:
	if qid == "":
		qid = str(RunShelf.get_item(state, uid).get("quest", ""))
	state["now"] = {"kind": "deliver", "uid": uid, "quest": qid, "reply": null, "after": [], "bind": {"x": uid}}
	var q := RunQuests.by_id(qid, state)
	if meet:
		_meet(state, [str(q.get("to", ""))])


## 交货页记的那件换了（合成、套进去、挪进背包换了 uid）：按委托编号找现在装着它的那件，uid 和 bind.x 跟着改。
static func rebind_delivery(state: Dictionary) -> void:
	var now: Dictionary = state.get("now", {})
	if str(now.get("kind", "")) != "deliver" or str(now.get("quest", "")) == "":
		return
	var uid := holder_of(state, str(now["quest"]))
	if uid > 0 and uid != int(now.get("uid", 0)):
		now["uid"] = uid
		now.get("bind", {})["x"] = uid


## 现在装着这份委托的那件的 uid；找不到是 0。
static func holder_of(state: Dictionary, qid: String) -> int:
	for r in state.get("quests", []):
		if RunQuests.same(str(r["id"]), qid) and not RunShelf.get_item(state, int(r["uid"])).is_empty():
			return int(r["uid"])
	for h in state["shelf"] + state["bag"]:
		if str(h.get("quest", "")) != "" and RunQuests.same(str(h["quest"]), qid):
			return int(h["uid"])
	return 0


static func _meet(state: Dictionary, cast: Array) -> void:
	for who in cast:
		if state["people"].has(str(who)):
			RunPeople.ensure(state, str(who))["met"] = int(state["people"][str(who)].get("met", 0)) + 1
		RunLater.fire(state, "meet:%s" % who)


static func count_clue(state: Dictionary, c: String) -> void:
	state["clues"][c] = int(state["clues"].get(c, 0)) + 1


static func scene_of(state: Dictionary) -> Dictionary:
	var now: Dictionary = state["now"]
	match str(now.get("kind", "")):
		"scene":
			return RunScenesData.version(state, RunScenesData.by_id(str(now["id"])))  # 又见面了（契约七第五节）
		"offer":
			return _offer_scene(int(now["quest"]))
		"deliver":
			return _deliver_scene(state, int(now["uid"]), str(now.get("quest", "")))
	return {}


## 托付上门：托付表里 accept 那几句。
static func _offer_scene(qn: int) -> Dictionary:
	var q := RunQuests.by_n(qn)
	var from := str(q.get("from", ""))
	var lines: Array = q.get("accept", [])
	if lines.is_empty():
		lines = [{"who": from, "text": "%s。%s天。" % [q.get("name", ""), count_words(int(q.get("days", 0)))]}]
	return {"id": "offer_%d" % qn, "title": str(q.get("name", "")), "cast": [from],
		"stage": "%s拿着一样东西等在路口，想托你送去。" % RunWords.who_show(from), "lines": lines,
		"choices": [
			{"text": "收下，放进一件物品里", "need": [], "now": [{"quest_in": {"quest": qn, "into": "pick"}}], "reply": null, "help": true},
			{"text": "摆摆手走开", "need": [], "now": [], "reply": null, "help": false}]}


static func _deliver_scene(state: Dictionary, uid: int, qid: String) -> Dictionary:
	var h := RunShelf.get_item(state, uid)
	if qid == "":
		qid = str(h.get("quest", ""))
	var q := RunQuests.by_id(qid, state)
	var keep := {"text": "先不交，以后再送", "need": [], "now": [], "reply": null, "help": false, "mark": "（委托留在你这儿）"}
	if str(q.get("to", "")) == "任选":
		# 任选：在场的每一位都能交（契约七第三节）
		var cs: Array = []
		for who in state.get("cast", []):
			if RunPeople.available(state, str(who)):
				cs.append({"text": "从{x}那儿拿下来，交给%s" % RunWords.who_show(str(who)), "need": [], "now": [{"deliver": {"uid": uid, "quest": qid, "to": str(who)}}], "reply": null, "help": false})
		return {"id": "deliver", "title": "送到", "cast": [""], "stage": "你带着的%s，谁都可以收。" % q.get("name", ""),
			"lines": [], "choices": cs + [keep]}
	var to := str(recipient(state, q, "")["to"])
	return {"id": "deliver", "title": "送到", "cast": [to],
		"stage": "%s在门口。你带着的%s，它一眼就看见了。" % [RunWords.who_show(to), q.get("name", "")],
		"lines": [],  # 路上说的 carry 不拿来开场：人站在收件人门口，先开口的该是收件人（剧情线第三轮）
		"choices": [
			{"text": "从{x}那儿拿下来，交给它", "need": [], "now": [{"deliver": {"uid": uid, "quest": qid}}], "reply": null, "help": false}, keep]}


## 收件人：任选时用玩家挑的那位；否则 RunMap.recipient（不在场按 to_else 换人，用他那份话）。
static func recipient(state: Dictionary, q: Dictionary, chosen: String) -> Dictionary:
	if chosen != "":
		return {"to": chosen, "deliver": q.get("deliver", [])}
	var r := RunMap.recipient(state, q)
	return r if not r.is_empty() else {"to": str(q.get("to", "")), "deliver": q.get("deliver", [])}


## 画面数据 body。
static func body(state: Dictionary) -> Dictionary:
	var sc := scene_of(state)
	var now: Dictionary = state["now"]
	var bind: Dictionary = now.get("bind", {})
	var lines: Array = []
	var ls: Array = sc.get("lines", [])
	for k in ls.size():
		if gate_ok(state, sc, "lines", k, ls[k]):
			lines.append(_line(state, ls[k], bind))
	if now.get("bark") is Dictionary and not (now["bark"] as Dictionary).is_empty():
		lines.append({"who": str(now["bark"]["who"]), "text": str(now["bark"]["text"]), "aside": ""})
	var choices: Array = []
	if now.get("reply") == null and not bool(now.get("chosen", false)):
		var cs: Array = sc.get("choices", [])
		for i in cs.size():
			if not gate_ok(state, sc, "choices", i, cs[i]):
				continue  # 架上没有那件就不出这一项（13 第 9 条）
			var why := RunVerbs.need_why(state, cs[i], bind)
			if why == "":
				why = str(pick_cands(state, sc, cs[i], bind)["why"])
			choices.append({"i": i, "text": fill(state, str(cs[i]["text"]), bind), "marks": marks(state, cs[i], bind),
				"ok": why == "", "why": why})
	var reply: Variant = null
	if now.get("reply") is Dictionary:
		reply = _line(state, now["reply"], bind)
	var cast: Array = sc.get("cast", [""])
	var more: Array = []
	for l in now.get("reply_more", []):
		more.append(_line(state, l, bind))
	return {"reply_more": more, "gain": str(now.get("gain", "")), "who": str(cast[0]) if not cast.is_empty() else "", "title": str(sc.get("title", "")),
		"stage": fill(state, str(sc.get("stage", "")), bind), "lines": lines, "choices": choices, "reply": reply,
		"says": state.get("says", []), "who_is": who_is(state, cast)}


## 名牌底下那一行「它是谁」（roles.json 的 is）：只在头两回见它时给（统筹 12-27 写作线第 6 条）。
## 键是数据里的 who；见过三回以上、表里没写的不给。
const WHO_IS_MEETS := 2


static func who_is(state: Dictionary, cast: Array) -> Dictionary:
	var out := {}
	var roles: Dictionary = RunData.cached_json("res://data/story/roles.json", {}).get("people", {})
	for w in cast:
		var who := str(w)
		var is_text := str(roles.get(who, {}).get("is", ""))
		if is_text == "":
			continue
		var met := int(state.get("people", {}).get(who, {}).get("met", 0))
		if met <= WHO_IS_MEETS:
			out[who] = is_text
	return out


## 一句话：who 为 null 是旁白，字在 aside，who 写空串；绝不出 <null>。
static func _line(state: Dictionary, l: Dictionary, bind: Dictionary) -> Dictionary:
	var who: Variant = l.get("who", null)
	var text := str(l.get("text", "")) if l.get("text") != null else ""
	var aside := str(l.get("aside", "")) if l.get("aside") != null else ""
	if who == null and text == "" and aside != "":
		text = aside
	return {"who": str(who) if who != null else "", "text": fill(state, text, bind), "aside": fill(state, aside, bind)}


## 选一个。要玩家自己挑一件的（bind 里 choose），先进挑一件的画面，挑完再结算。
static func choose(state: Dictionary, i: int) -> String:
	var sc := scene_of(state)
	var cs: Array = sc.get("choices", [])
	if i < 0 or i >= cs.size() or not gate_ok(state, sc, "choices", i, cs[i]):
		return "没有这个选项"
	var now: Dictionary = state["now"]
	var why := RunVerbs.need_why(state, cs[i], now.get("bind", {}))
	if why != "":
		return why
	var pc := pick_cands(state, sc, cs[i], now.get("bind", {}))
	if str(pc["why"]) != "":
		return str(pc["why"])  # 候选是空的：不进挑选页（审查四 1）
	var var_name := str(pc["var"])
	if var_name != "":
		var opts: Array = pc["cands"].map(func(h): return int(h["uid"]))
		now["chosen"] = true
		state["phase"] = "pick"
		state["now"] = {"kind": "pick", "ask": "挑一件", "pick_kind": "item", "options": opts, "skip": true,
			"then": {"do": "bind", "var": var_name, "choice": i}, "scene_now": now, "after": []}
		return ""
	apply_choice(state, sc, i)
	return ""


## 这一项要自己挑一件时，挑哪几件：{var, cands, why}。没得挑时 why 写缺什么，选项压暗、不进挑选页（审查四 1）。
static func pick_cands(state: Dictionary, sc: Dictionary, ch: Dictionary, bind: Dictionary) -> Dictionary:
	var gone := gone_why(state, sc, ch, bind)
	if gone != "":
		return {"var": "", "cands": [], "why": gone}
	var var_name := _unbound_choose(bind, ch)
	if var_name == "" or not sc.get("bind", {}).has(var_name):
		return {"var": "", "cands": [], "why": ""}
	var spec: Dictionary = sc["bind"][var_name]
	var taken: Array = []
	for k in bind:
		if not str(k).contains(".") and int(bind[k]) > 0:
			taken.append(int(bind[k]))
	var cands: Array = RunScenesData._candidates(state, spec, taken)
	var why := ""
	if cands.is_empty():
		var f: Dictionary = spec.get("filter", {}) if spec.get("filter") is Dictionary else {}
		var other := not taken.is_empty() and not RunScenesData._candidates(state, spec, []).is_empty()
		why = "身上没有%s%s物品" % ["别的" if other else "", RunScenesData.want_text(f)]
	elif RunVerbs.taken_refs(ch).has("$" + var_name):
		# 要整件拿走的：肚里、身上有托付的不给挑（审查二 剧情 6）
		cands = cands.filter(func(h): return not RunVerbs.holds_quest(state, h) and RunSys.borrowed_why(h) == "")
		if cands.is_empty():
			why = "里面都装着别人的委托"
	return {"var": var_name, "cands": cands, "why": why}


## 绑上的那几件记下名字：在事件里卖掉以后选项字不变成空白。
static func keep_names(state: Dictionary, bind: Dictionary) -> void:
	for k in bind.keys():
		var u: Variant = bind[k]
		if str(k).contains(".") or not (u is int or u is float) or int(u) <= 0:
			continue
		var nm := RunMarks._n(state, bind, k)
		if nm != "":
			bind[str(k) + ".name"] = nm


## 这一项说到的那件（架上、背包里绑定的）已经卖掉、交掉了：压暗（审查四 9）。
static func gone_why(state: Dictionary, sc: Dictionary, ch: Dictionary, bind: Dictionary) -> String:
	var text := JSON.stringify(ch.get("now", [])) + JSON.stringify(ch.get("later", [])) + str(ch.get("text", ""))
	var specs: Dictionary = sc.get("bind", {}) if sc.get("bind") is Dictionary else {}
	for k in specs:
		var key := str(k)
		var spec: Dictionary = specs[k] if specs[k] is Dictionary else {}
		if not ["shelf", "bag", "all"].has(str(spec.get("from", "shelf"))) or str(spec.get("pick", "")) == "away_item":
			continue
		if not (RegEx.create_from_string("\\$" + key + "(?![A-Za-z0-9_])").search(text) != null or text.contains("{" + key + "}")):
			continue
		var uid: Variant = bind.get(key, 0)
		if not (uid is int or uid is float) or int(uid) <= 0:
			continue
		if RunVerbs.target(state, bind, "$" + key).is_empty():
			return "那件已经不在了"
	return ""


## 挑选页点「算了」：回到这个事件的选项，接着选（审查四 1；读档落在空挑选页的局也从这里出来）。
static func back_from_pick(state: Dictionary) -> bool:
	var now: Dictionary = state["now"]
	if str(now.get("then", {}).get("do", "")) != "bind" or not now.get("scene_now") is Dictionary:
		return false
	var sn: Dictionary = now["scene_now"]
	sn["chosen"] = false
	for k in sn.get("bind", {}).keys():
		if str(k).ends_with(".choose"):
			sn["bind"][str(k).trim_suffix(".choose")] = 0  # 挑了一半的也放回去
	state["phase"] = "event"
	state["now"] = sn
	return true


static func _unbound_choose(bind: Dictionary, ch: Dictionary) -> String:
	var text := JSON.stringify(ch.get("now", [])) + JSON.stringify(ch.get("later", [])) + str(ch.get("text", ""))
	for k in bind:
		if str(k).ends_with(".choose") and int(bind.get(str(k).trim_suffix(".choose"), 0)) == 0:
			var v := str(k).trim_suffix(".choose")
			if text.contains("$" + v) or text.contains("{" + v + "}") or text.contains("\"" + v + "\""):
				return v
	return ""


## 挑完那件以后：还有没挑的 choose 变量就接着问（审查二 骨架 9），都挑完才结算同一个选项。
static func after_pick(state: Dictionary, uid: int) -> void:
	var then: Dictionary = state["now"]["then"]
	var now: Dictionary = state["now"]["scene_now"]
	now["bind"][str(then["var"])] = uid
	keep_names(state, now["bind"])
	state["phase"] = "event"
	state["now"] = now
	var sc := scene_of(state)
	var i := int(then["choice"])
	var next_var := _unbound_choose(now["bind"], sc["choices"][i])
	if next_var != "":
		now["chosen"] = false
		var err := choose(state, i)
		if err != "":
			now["chosen"] = true
			apply_choice(state, sc, i)
		return
	apply_choice(state, sc, i)


static func apply_choice(state: Dictionary, sc: Dictionary, i: int) -> void:
	var ch: Dictionary = sc["choices"][i]
	var m0 := int(state["money"])
	var now: Dictionary = state["now"]
	now["chosen"] = true
	if str(now.get("kind", "")) == "scene":
		RunScenesData.record_pick(state, str(now["id"]), i)
	if _defer_to_pick(state, sc, ch):
		return
	if bool(ch.get("help", false)) and not sc.get("cast", []).is_empty():
		RunVerbs.apply(state, {"help": str(sc["cast"][0])}, {})
	var dv: Array = ch.get("now", []).filter(func(v): return v is Dictionary and v.has("deliver"))
	if str(now.get("kind", "")) == "deliver" and not dv.is_empty():
		now["to"] = str(dv[0]["deliver"].get("to", "")) if dv[0]["deliver"] is Dictionary else ""
		_deliver_now(state, now)
		return
	for v in ch.get("now", []):
		RunVerbs.apply(state, v, now.get("bind", {}))
	for l in ch.get("later", []):
		RunLater.add(state, l, now.get("bind", {}), str(sc.get("id", "")))
	if ch.get("reply") is Dictionary:
		# 要先挑一件的（塞托付、挑哪件），先挑，挑完再说话（13 第 12 条）
		var waiting: Array = now.get("after", []).filter(func(x): return str(x.get("do", "")) == "quest_in")
		if not waiting.is_empty():
			waiting[0]["reply"] = ch["reply"]
			waiting[0]["bind"] = now.get("bind", {})
		else:
			now["reply"] = ch["reply"]


## 收托付要先挑肚子的：先只排挑肚子那一步，帮忙、别的动词、later 都等真收下了再算；
## 挑肚子那页点「走」就什么都不算（审查二 covered 4）。
static func _defer_to_pick(state: Dictionary, sc: Dictionary, ch: Dictionary) -> bool:
	var now: Dictionary = state["now"]
	var qs: Array = ch.get("now", []).filter(func(v): return v is Dictionary and v.has("quest_in") and RunVerbs._into_pick(v["quest_in"]))
	if qs.is_empty():
		return false
	var bind: Dictionary = now.get("bind", {})
	RunVerbs.apply(state, qs[0], bind)
	var waiting: Array = now.get("after", []).filter(func(x): return str(x.get("do", "")) == "quest_in")
	if waiting.is_empty():
		return false
	var rest: Array = ch.get("now", []).filter(func(v): return not qs.has(v))
	if bool(ch.get("help", false)) and not sc.get("cast", []).is_empty():
		rest.push_front({"help": str(sc["cast"][0])})
	waiting[0]["defer"] = {"now": rest, "later": ch.get("later", []), "bind": bind, "scene": str(sc.get("id", ""))}
	if ch.get("reply") is Dictionary:
		waiting[0]["reply"] = ch["reply"]
		waiting[0]["bind"] = bind
	return true


## 真收下了：补做排着的那几样。
static func run_deferred(state: Dictionary, d: Dictionary) -> void:
	var bind: Dictionary = d.get("bind", {})
	for v in d.get("now", []):
		RunVerbs.apply(state, v, bind)
	for l in d.get("later", []):
		RunLater.add(state, l, bind, str(d.get("scene", "")))


## 选项后面那句「选了会怎样」：至多两句，先得失后影响；什么都不动写（不影响物品）。
static func marks(state: Dictionary, ch: Dictionary, bind: Dictionary) -> Array:
	if str(ch.get("mark", "")) != "":
		return [str(ch["mark"])]  # 自己写明了选了会怎样的（交货页「先不交」）
	return RunMarks.of_choice(state, ch.get("now", []), bind, ch.get("later", []) if ch.get("later") is Array else [])


## 垫子今天报的数（审查二 剧情 2）：歇过的那天 D 之后从一数起，第 D+1 天是一；没歇过照往局接着数。
static func dianzi_count(state: Dictionary) -> int:
	var rest := int(state.get("dianzi_rest", 0))
	var day := int(state["day"])
	if rest > 0 and day > rest:
		return day - rest
	var hist: Dictionary = state.get("hist", {})
	return int(hist.get("dianzi_n", 2006)) + day - 1 + int(state.get("count_shift", 0))


## 换掉 {变量}：物品名、垫子的数、一堆的票数。还没挑的 choose 变量写「一件」；
## 填不出来的占位所在的那一句整句不出，不拿「那件」顶（契约七第四节）。
static func fill(state: Dictionary, text: String, bind: Dictionary) -> String:
	var t := text
	for key in bind:
		if str(key).contains("."):
			continue
		var nm := RunMarks._n(state, bind, key)
		if bool(bind.get(str(key) + ".choose", false)) and int(bind.get(key, 0)) == 0:
			nm = "一件"
		elif nm == "":
			nm = str(bind.get(str(key) + ".name", ""))  # 卖掉、交掉了：选项字照写原来的名字（选项另外压暗，审查四 9）
			if nm == "":
				continue  # 绑的东西不在了：留着占位，整句不出
		t = t.replace("{%s}" % key, nm)
		var h := RunShelf.get_item(state, int(bind[key]))
		if not h.is_empty() and h.get("inner") is Dictionary:
			t = t.replace("{inner}", str(RunData.item(str(h["inner"]["id"])).get("name", "")))
	# 其余占位统一走 RunWords.fill_line（契约七第四节）：逐句填，填不出的那一句不出
	var out := ""
	for sent in sentences(t):
		var f: Variant = RunWords.fill_line(state, sent)
		if f != null:
			out += str(f)
	return drop_unfilled(out)


## 按句号、问号、叹号切开，标点和后引号跟着前一句。
static func sentences(t: String) -> Array:
	var out: Array = []
	var cut := 0
	for m in RegEx.create_from_string("[^。！？!?]+[。！？!?」”]*").search_all(t):
		out.append(t.substr(cut, m.get_end() - cut))
		cut = m.get_end()
	if cut < t.length():
		out.append(t.substr(cut))
	return out


## 剩下没换掉的 {占位}、$变量 不许漏出去（12 第 6 条）：所在那一句整句去掉。
static func drop_unfilled(t: String) -> String:
	var hole := RegEx.create_from_string("\\{[^{}]*\\}|\\$[a-z_]+")
	if hole.search(t) == null:
		return t
	var out := ""
	for sent in sentences(t):
		if hole.search(sent) == null:
			out += sent
	return out.strip_edges()


## 整数念成汉字（到九千九百九十九）：2006 → 两千零六。
static func count_words(n: int) -> String:
	if n < 0:
		return "负" + count_words(-n)
	if n < 10:
		return CN_DIGITS[n]
	if n < 20:
		return "十" + (CN_DIGITS[n % 10] if n % 10 != 0 else "")
	# 按四位一节：亿、万、（个），任意大的数都写得对（模拟台打到重量过万时撞过越界）
	var big := ["", "万", "亿", "万亿"]
	var groups: Array = []
	var x := n
	while x > 0:
		groups.append(x % 10000)
		x /= 10000
	var s := ""
	var need_zero := false
	for g in range(groups.size() - 1, -1, -1):
		var v: int = groups[g]
		if v == 0:
			need_zero = s != ""
			continue
		if s != "" and (need_zero or v < 1000):
			s += "零"
		need_zero = false
		var part := _four(v)
		if g > 0 and v == 2:
			part = "两"
		if s == "" and part.begins_with("一十"):
			part = part.substr(1)  # 十万，不写一十万
		s += part + str(big[g] if g < big.size() else "")
	return s


## 0 到 9999 写成汉字：两千零六、三百一十、十二。
static func _four(n: int) -> String:
	var units := ["", "十", "百", "千"]
	var s := ""
	var zero := false
	for k in range(3, -1, -1):
		var d: int = (n / int(pow(10, k))) % 10
		if d == 0:
			zero = s != ""
			continue
		if zero:
			s += "零"
		zero = false
		s += ("两" if d == 2 and k >= 2 else CN_DIGITS[d]) + units[k]
	return s


## 一句话、一个选项要不要出：只看剧情数据里它自己写的 when（shelf、flags_all、flags_none、flags_any；挡板那场剧情线已拆成两段，用整段的 when）。
static func gate_ok(state: Dictionary, sc: Dictionary, part: String, k: int, x: Dictionary) -> bool:
	var w: Variant = x.get("when", null)
	if w is Dictionary:
		for cond in w.get("shelf", []):
			if not RunScenesData.shelf_ok(state, cond):
				return false
		for f in w.get("flags_all", []):
			if not state["flags"].has(f):
				return false
		for f in w.get("flags_none", []):  # 有这个标记就不说（统筹 12-27 写作线第 1 条：送走了小的，小的不再接话）
			if state["flags"].has(f):
				return false
		var any: Array = w.get("flags_any", [])  # 有其中一个才说：短版（一个都没有）里这几句不出（写作线第 4 条）
		if not any.is_empty() and not any.any(func(f): return state["flags"].has(f)):
			return false
		if w.has("helped_most"):  # 这一局帮得最多的是这几位之一才说（结局用，写作线第 6 条）
			var hm := RunWords.helped_most(state)
			var want: Array = w["helped_most"] if w["helped_most"] is Array else [w["helped_most"]]
			if hm == "" or not want.has(hm):
				return false
	if part == "choices" and str(sc.get("kind", "")) == "mainline" and not RunScenesData.choice_open(state, x):
		return false  # 主线里用了没放开的东西的那一项不出（写作线第 4 条）
	if part == "choices":
		# 选项字里要填的那件（optional 绑定）没绑上：不出这一项，免得出空白的灰按钮（审查四 12）
		var bind: Dictionary = state.get("now", {}).get("bind", {})
		var specs: Dictionary = sc.get("bind", {}) if sc.get("bind") is Dictionary else {}
		var text := str(x.get("text", ""))
		for key in specs:
			if text.contains("{%s}" % key) and not bind.has(str(key) + ".choose"):
				var u: Variant = bind.get(str(key), 0)
				if (u is int or u is float) and int(u) == 0:
					return false
	return true


## 点了「交出」：交成了才出收的人的话和拿到什么；痕满了先挑一道，挑完再说（审查二 骨架 6）；没交成不说收下。
static func _deliver_now(state: Dictionary, now: Dictionary) -> void:
	var res := RunVerbs.deliver(state, int(now.get("uid", 0)), str(now.get("quest", "")), "", str(now.get("to", "")))
	if res == "":
		_deliver_reply(state, now)
	elif res == RunVerbs.DELIVER_WAIT:
		state["now"]["after"][0]["reply"] = true
	else:
		now["reply"] = {"who": null, "text": "它在门口等着，可那样东西已经不在你手上，交不成。"}


## 挑完痕、真交了以后的那一页：只有收的人的话和拿到什么。
static func deliver_page(state: Dictionary, uid: int, qid: String, rest: Array, to: String = "") -> void:
	state["phase"] = "event"
	state["now"] = {"kind": "reply_only", "uid": uid, "quest": qid, "chosen": true, "after": rest, "bind": {"x": uid}, "reply": null, "to": to}
	_deliver_reply(state, state["now"])


## 交了托付：先走一段收的人的反应（剧情线写的 deliver 那几句），再说拿到了什么（13 第 10 条）。
static func _deliver_reply(state: Dictionary, now: Dictionary) -> void:
	var last: Dictionary = state.get("last_deliver", {"got": 0, "left": true})
	state.erase("last_deliver")
	var got := int(last.get("got", 0))
	var q := RunQuests.by_id(str(now.get("quest", "")), state)
	var rc := recipient(state, q, str(now.get("to", "")))
	var to := str(rc["to"])
	var lines: Array = rc["deliver"].duplicate() if rc["deliver"] is Array else []
	if lines.is_empty():
		lines = [{"who": to, "text": "收下了。"}]
	var texts: Array = lines.map(func(l): return str(l.get("text", "")))
	state["says"] = state.get("says", []).filter(func(x): return not texts.has(str(x.get("text", ""))))
	# 先依次出收的人那几句，再出拿到什么（剧情线写的 gain，{money}{host} 填真数）
	now["reply"] = lines[0]
	now["reply_more"] = lines.slice(1)
	var host := str(RunData.item(str(RunShelf.get_item(state, int(now.get("uid", 0))).get("id", ""))).get("name", ""))
	# 剧情线的模板：「得到 {money} 金币；{host}得到强化「{dent_name}」：{dent_text}」，强化的名字和效果按编号从 dents.json 取
	var g := str(q.get("gain", ""))
	if g == "" or g.contains("块"):
		g = "得到 {money} 金币；{host}得到强化「{dent_name}」：{dent_text}"
	var dent: Dictionary = SysData.db().get("dents", {}).get(RunSys.dent_id(str(q.get("dent", ""))), {})
	if not bool(last.get("left", true)) or dent.is_empty() or host == "":
		g = g.split("；")[0].trim_suffix("。") + "。"  # 没留强化：分号后半句整个去掉
	elif not g.ends_with("。"):
		g += "" if str(dent.get("text", "")).ends_with("。") else "。"
	now["gain"] = g.replace("{money}", str(got)).replace("{host}", host).replace("{dent_name}", str(dent.get("name", ""))).replace("{dent_text}", str(dent.get("text", "")).trim_suffix("。") + "。").replace("。。", "。")
