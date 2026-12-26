class_name RunEvents
## 「事」：写好的场面、托付上门、送托付。管画面上的字、选项标签、选了以后发生什么。
## 选项标签按 06 第 7.2 节由后果生成，写手不手写；不预告故事结果。

const CN_DIGITS := ["零", "一", "二", "三", "四", "五", "六", "七", "八", "九"]


static func start_scene(state: Dictionary, sc: Dictionary) -> void:
	state["now"] = {"kind": "scene", "id": sc["id"], "bind": RunScenesData.bind(state, sc), "reply": null, "after": []}
	state["seen"].append(str(sc["id"]))


static func start_offer(state: Dictionary, qn: int) -> void:
	state["now"] = {"kind": "offer", "quest": qn, "reply": null, "after": []}
	state["offered"].append(qn)


static func start_delivery(state: Dictionary, uid: int) -> void:
	state["now"] = {"kind": "deliver", "uid": uid, "reply": null, "after": []}


static func scene_of(state: Dictionary) -> Dictionary:
	var now: Dictionary = state["now"]
	match str(now.get("kind", "")):
		"scene":
			for sc in RunData.get_all()["scenes"]:
				if str(sc["id"]) == str(now["id"]):
					return sc
		"offer":
			return _offer_scene(state, int(now["quest"]))
		"deliver":
			return _deliver_scene(state, int(now["uid"]))
	return {}


## 托付上门：一段现拼的短场面。
static func _offer_scene(state: Dictionary, qn: int) -> Dictionary:
	var q := RunQuests.by_n(qn)
	var to := str(q.get("to", ""))
	var days := int(q.get("days", 0))
	var say := "%s。%s%s" % [q.get("name", ""), ("给%s。" % to) if to != "" and to != "没写" else "", ("%s天。" % _cn(days)) if days > 0 else ""]
	return {"id": "offer_%d" % qn, "title": str(q.get("name", "")), "cast": [str(q.get("from", ""))],
		"stage": "%s拿着一样东西等在路口，看见你，往你肚子那儿比了比。" % q.get("from", ""),
		"lines": [{"who": str(q.get("from", "")), "text": say}],
		"choices": [
			{"text": "收下，塞进一件肚里", "need": [{"empty_belly": 1}], "now": [{"quest_in": qn}], "reply": null, "help": true},
			{"text": "摆摆手走开", "need": [], "now": [], "reply": null, "help": false}]}


static func _deliver_scene(state: Dictionary, uid: int) -> Dictionary:
	var h := RunShelf.get_item(state, uid)
	var q := RunQuests.by_id(str(h.get("quest", "")))
	var to := str(q.get("to", ""))
	return {"id": "deliver", "title": "送到", "cast": [to],
		"stage": "%s在门口。你肚里那件%s，它一眼就看见了。" % [to, q.get("name", "")],
		"lines": [{"who": to, "text": "放下吧。"}],
		"choices": [
			{"text": "从%s肚里拿出来，交给它" % RunData.item(str(h["id"])).get("name", ""), "need": [], "now": [{"deliver": uid}], "reply": null, "help": true},
			{"text": "再捎几天", "need": [], "now": [], "reply": null, "help": false}]}


## 画面数据 body。
static func body(state: Dictionary) -> Dictionary:
	var sc := scene_of(state)
	var now: Dictionary = state["now"]
	var bind: Dictionary = now.get("bind", {})
	var lines: Array = []
	for l in sc.get("lines", []):
		lines.append({"who": str(l["who"]), "text": fill(state, str(l["text"]), bind)})
	var choices: Array = []
	if now.get("reply") == null and not bool(now.get("chosen", false)):
		var cs: Array = sc.get("choices", [])
		for i in cs.size():
			var why := need_why(state, cs[i])
			choices.append({"i": i, "text": fill(state, str(cs[i]["text"]), bind), "marks": marks(state, cs[i], bind),
				"ok": why == "", "why": why})
	var reply: Variant = null
	if now.get("reply") is Dictionary:
		reply = {"who": str(now["reply"].get("who", "")), "text": fill(state, str(now["reply"].get("text", "")), bind)}
	var cast: Array = sc.get("cast", [""])
	return {"who": str(cast[0]) if not cast.is_empty() else "", "title": str(sc.get("title", "")),
		"stage": fill(state, str(sc.get("stage", "")), bind), "lines": lines, "choices": choices, "reply": reply}


## 选一个。返回给玩家看的错误，成功返回空串。
static func choose(state: Dictionary, i: int) -> String:
	var sc := scene_of(state)
	var cs: Array = sc.get("choices", [])
	if i < 0 or i >= cs.size():
		return "没有这个选项"
	var ch: Dictionary = cs[i]
	var why := need_why(state, ch)
	if why != "":
		return why
	var now: Dictionary = state["now"]
	now["chosen"] = true
	if bool(ch.get("help", false)) and not sc.get("cast", []).is_empty():
		var who := str(sc["cast"][0])
		state["helps"][who] = int(state["helps"].get(who, 0)) + 1
		state["last_help"] = who
	for v in ch.get("now", []):
		RunVerbs.apply(state, v, now.get("bind", {}))
	for l in ch.get("later", []):
		state["later"].append({"scene": sc.get("id", ""), "later": l, "day": state["day"]})
	if ch.get("reply") is Dictionary:
		now["reply"] = ch["reply"]
	return ""


static func need_why(state: Dictionary, ch: Dictionary) -> String:
	for n in ch.get("need", []):
		var k := str(n.keys()[0])
		var v: Variant = n[k]
		match k:
			"money":
				if int(state["money"]) < int(v):
					return "块不够"
			"free_cell":
				if RunShelf.free_cells_total(state) < int(v):
					return "没有空格"
			"empty_belly":
				if RunVerbs.empty_bellies(state).is_empty():
					return "没有空着的肚子"
			"flag":
				if not state["flags"].has(str(v)):
					return "还不行"
			"no_flag":
				if state["flags"].has(str(v)):
					return "已经办过了"
	return ""


## 选项右边的小标签（06 第 7.2 节）。
static func marks(state: Dictionary, ch: Dictionary, bind: Dictionary) -> Array:
	var out: Array = []
	for v in ch.get("now", []):
		var m := RunVerbs.mark(state, v, bind)
		if m != "":
			out.append(m)
	if out.is_empty():
		out.append("不动架子")
	return out


## 换掉 {变量}：物品名、垫子的数、一堆的票数。
static func fill(state: Dictionary, text: String, bind: Dictionary) -> String:
	var t := text
	for key in bind:
		if str(key).begins_with("_"):
			continue
		var h := RunShelf.get_item(state, int(bind[key]))
		var nm := str(RunData.item(str(h.get("id", ""))).get("name", "")) if not h.is_empty() else ""
		t = t.replace("{%s}" % key, nm)
		if not h.is_empty() and h.get("inner") is Dictionary:
			t = t.replace("{inner}", str(RunData.item(str(h["inner"]["id"])).get("name", "")))
	t = t.replace("{count}", count_words(2006 + int(state["day"]) - 1 + int(state.get("count_shift", 0))))
	t = t.replace("{两千零九}", count_words(2006 + int(state["day"]) - 1))
	var re := RegEx.create_from_string("\\{vote:(\\w+)\\}")
	for m in re.search_all(t):
		var a := m.get_string(1)
		var total := int(state.get("grains", 40))
		var yes := total if a == "all" else int(a)
		t = t.replace(m.get_string(0), "%s比%s" % [count_words(yes), count_words(total - yes)])
	return t


static func _cn(n: int) -> String:
	return count_words(n)


## 整数念成汉字（到九千九百九十九）：2006 → 两千零六。
static func count_words(n: int) -> String:
	if n < 10:
		return CN_DIGITS[n] if n != 2 or true else "两"
	if n < 20:
		return "十" + (CN_DIGITS[n % 10] if n % 10 != 0 else "")
	var units := ["", "十", "百", "千"]
	var digits: Array = []
	var x := n
	while x > 0:
		digits.append(x % 10)
		x /= 10
	var s := ""
	var zero := false
	for k in range(digits.size() - 1, -1, -1):
		var d: int = digits[k]
		if d == 0:
			zero = true
			continue
		if zero and s != "":
			s += "零"
		zero = false
		var dc: String = CN_DIGITS[d]
		if d == 2 and k >= 2:
			dc = "两"
		s += dc + units[k]
	return s
