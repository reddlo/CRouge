extends RefCounted
## 篝火边的一次谈话。先选想做什么（问、劝、请他答应一句、别的事），再选怎么说；每层不超过 6 项。
## 一晚只做一件事（立约、劝、撤约、劝他去认）；问话和还账不算那一件。

const R := preload("res://scripts/tp/tp_rules.gd")
const T := preload("res://scripts/tp/tp_text.gd")

const PAIR_KEYS := {"vani:monk": "vani_monk", "monk:vani": "vani_monk", "monk:kid": "monk_kid",
	"kid:monk": "monk_kid", "vani:kid": "vani_kid", "kid:vani": "vani_kid"}
const SEG_KEY := {"债": "debt", "留": "stay", "别": "go"}
const RAISE := {"vani": ["V2", "V3"], "monk": ["E3", "E2"], "kid": ["K1", "K3"]}
## 请他答应一句：先选为了谁，再选做什么。编号固定，没有的项不显示，其余不移位。
const TARGET_NUM := {"kid": 1, "monk": 2, "vani": 3, "you": 4}
const ACT_NUM := {"block": 1, "pull": 2, "heal": 3, "stab": 4}
const ACTS := {"vani": ["block", "pull"], "monk": ["heal", "block"], "kid": ["block", "stab"]}
## 要先知道点什么才说得出口的那几句。
const SPECIAL := {"vani": ["vani_jisan", "vani_n4"], "monk": ["monk_listen"], "kid": ["kid_stab_named"]}


## who 为了 t 做 act 的那一句的 id（专门写过的优先）。
static func pact_id(g, who: String, act: String, t: String) -> String:
	var id := "kid_stab_for_" + t if act == "stab" else "%s_%s_%s" % [who, act, t]
	return id if g.scen()["pacts"].has(id) else ""


static func _target_acts(g, who: String, t: String) -> Array:
	var out: Array = []
	for a in ACTS[who]:
		var id := pact_id(g, who, a, t)
		if id != "" and _pact_offerable(g, id):
			out.append([a, id])
	return out


static func _specials(g, who: String) -> Array:
	var out: Array = SPECIAL[who].filter(func(pid): return _pact_offerable(g, pid))
	if who == "kid" and not "kid_rear" in g.st["talk"].get("refused", []):
		out.append("kid_rear")
	return out


static func build(g, step: String) -> void:
	var talk: Dictionary = g.st["talk"]
	if step == "talk_owe":
		g._screen()
		g.say("a.monk.owe.ask")
		g.opt("owe_you", T.one("opt.owe.you"))
		g.opt("owe_all", T.one("opt.owe.all"))
		return
	if not bool(talk.get("keep", false)):
		g._screen()
	talk["keep"] = false
	if talk["pair"] != "":
		_pair_menu(g)
		return
	var who: String = talk["who"]
	if bool(talk.get("fresh", false)):
		talk["fresh"] = false
		g.say("talk.open." + who)
		g.prompt("talk.menu.first")
	else:
		g.prompt("talk.menu")
	match str(talk.get("mode", "top")):
		"ask":
			for q in _questions(g, who):
				g.opt("q:" + q, T.one("q." + q))
			for f in _raisable(g, who):
				g.opt("r:" + f, T.one("raise.%s.%s" % [who, f]))
			g.opt("back", T.one("opt.back"))
		"persuade":
			g.prompt("talk.persuade.which", {"ta": _ta(who)})
			for seg in ["债", "留", "别"]:
				g.opt("topic:" + SEG_KEY[seg], T.one("topic." + seg))
			if who == "vani" and g.knows("V2") and not bool(talk.get("learned_v2_here", false)):
				g.opt("topic:v2", T.one("topic.v2"))
			g.opt("back", T.one("opt.back"))
		"persuade_how":
			g.prompt("talk.persuade.how")
			var key: String = talk["topic"]
			var pair := ["good", "bad"]
			if int(g.st["profile"]["glance"]) % 2 == 1:
				pair = ["bad", "good"]
			for kind in pair:
				g.opt("say:%s.%s" % [key, kind], T.one("persuade.%s.%s.%s" % [who, key, kind]))
			g.opt("back", T.one("opt.back"))
		"pact":
			g.prompt("talk.pact.whom")
			for t in TARGET_NUM:
				if t != who and not _target_acts(g, who, t).is_empty():
					g.opt("pt:" + t, T.one("opt.pact.for." + t), TARGET_NUM[t])
			if not _specials(g, who).is_empty():
				g.opt("m:pact_special", T.one("opt.pact.special"), 5)
			g.opt("back", T.one("opt.back"), 6)
		"pact_act":
			var t: String = talk["pact_t"]
			g.prompt("talk.pact.what", {"t": T.name_of(t) if t != "you" else "你"})
			for a in _target_acts(g, who, t):
				g.opt("pact:" + a[1], _pact_label(a[1]), ACT_NUM[a[0]])
			g.opt("m:pact", T.one("opt.back"), 6)
		"pact_special":
			var n := 0
			for pid in _specials(g, who):
				n += 1
				g.opt("pact:" + pid, T.one("opt.pact." + pid), n)
			g.opt("m:pact", T.one("opt.back"), 6)
		"other":
			for o in _others(g, who):
				g.opt(o[0], o[1])
			g.opt("back", T.one("opt.back"))
		_:
			if not _questions(g, who).is_empty() or not _raisable(g, who).is_empty():
				g.opt("m:ask", T.one("talk.top.ask"))
			if _can_persuade(g, who):
				g.opt("m:persuade", T.one("talk.top.persuade", {"ta": _ta(who)}))
			if not bool(g.st["silent"].get(who, false)):
				g.opt("m:pact", T.one("talk.top.pact", {"ta": _ta(who)}))
			if not _others(g, who).is_empty():
				g.opt("m:other", T.one("talk.top.other"))
			g.opt("end", T.one("opt.end"))


static func _ta(who: String) -> String:
	return "她" if who == "vani" else "他"


static func _can_persuade(g, who: String) -> bool:
	var st: Dictionary = g.st
	return not bool(st["resolved"][who]) and not bool(st["deepened"].get(who, false)) and not bool(st["silent"].get(who, false))


static func _others(g, who: String) -> Array:
	var st: Dictionary = g.st
	var out: Array = []
	if who == "monk" and bool(st["debt"]) and int(st["bread"]) != 2 and int(st["money"]) >= 2:
		out.append(["pay", T.one("opt.pay")])
	if bool(st["silent"].get(who, false)):
		return out
	if who == "kid" and bool(st["k1_private"]) and st["vani_k1"] == "none" and g.present("vani"):
		out.append(["confess", T.one("opt.confess")])
	if int(st["night"]) == 2:
		for p in st["pacts"]:
			if p["who"] == who and not bool(p["used"]) and st["pact_text"].has(p["id"]) and out.size() < 5:
				out.append(["withdraw:" + p["id"], T.one("opt.withdraw", {"who": who, "text": _bare(st["pact_text"][p["id"]])})])
	return out


static func _bare(line: String) -> String:
	var i := line.find("：")
	return line.substr(i + 1) if i >= 0 else line


# ---------- 问话 ----------

static func _questions(g, who: String) -> Array:
	var st: Dictionary = g.st
	var out: Array = []
	var asked: Array = st["talk"]["asked"]
	match who:
		"vani":
			if int(st["night"]) == 1 and g.knows("hook") and not g.knows("V2"):
				out.append("vani.jisan")
			var asks := int(st.get("sleep_asks", 0))
			if st["shown"].has("vani_sleep") and g.seg_of("vani") == "留" and not bool(st["resolved"]["vani"]) and not g.knows("V3") \
					and not bool(st.get("v3_closed", false)) and asks < 2:
				out.append("vani.sleep")
			if g.knows("carry") and not g.knows("V3") and not bool(st.get("v3_closed", false)):
				out.append("vani.carry")
		"monk":
			if str(st["inn"]) == "wall" and not g.knows("E3"):
				out.append("monk.number")
			if g.knows("E3") and not g.knows("E2"):
				out.append("monk.owe")
		"kid":
			if not g.knows("K1") and not bool(st.get("route_asked", false)):
				out.append("kid.route")
	return out.filter(func(q): return not q in asked or q == "vani.sleep")


static func _ask(g, q: String) -> void:
	var st: Dictionary = g.st
	match q:
		"vani.jisan":
			g.say("a.vani.jisan")
			g.learn("V2")
		"vani.sleep":
			var asks := int(st.get("sleep_asks", 0)) + 1
			st["sleep_asks"] = asks
			if asks == 1:
				g.say("a.vani.sleep.1")
			else:
				g.say("a.vani.sleep.2")
				g.learn("V3")
		"vani.carry":
			g.say("a.vani.carry")
			g.learn("V3")
		"monk.number":
			g.say("a.monk.number")
			g.learn("E3")
		"monk.owe":
			g._go("talk_owe")
			return
		"kid.route":
			st["route_asked"] = true
			if bool(st["kid_lie_pending"]):
				st["kid_lie_pending"] = false
				g.say("a.kid.route.lie")
			elif int(st["bread"]) == 2 or g.knows("route_hint"):
				g.say("a.kid.route.tell")
				g.learn("K1")
				st["k1_private"] = true
			else:
				g.say("a.kid.route.deny")
	_back(g, "top")


static func _back(g, mode: String = "top") -> void:
	g.st["talk"]["keep"] = true
	g.st["talk"]["mode"] = mode
	g.st["screen"]["options"] = []
	build(g, "talk")


# ---------- 提起上一局的事：对方起疑 ----------

static func _raisable(g, who: String) -> Array:
	var out: Array = []
	if bool(g.st["silent"].get(who, false)):
		return out
	var raised: Dictionary = g.st.get("raised", {})
	for f in RAISE[who]:
		if f in g.st["memory"]["facts"] and not g.knows(f) and not bool(raised.get(f, false)):
			out.append(f)
	return out


static func _raise(g, f: String) -> void:
	var st: Dictionary = g.st
	var who: String = st["talk"]["who"]
	if not st.has("raised"):
		st["raised"] = {}
	st["raised"][f] = true
	if suspect(g, who):
		g.end_night()
		return
	g.say("react.%s.%s" % [who, f])
	match f:
		"V2":
			g.learn("V2")
			st["v3_closed"] = true
			g.end_night()
			return
		"V3":
			g.learn("V3")
			st["vani_no_kid"] = true
		"E3":
			g.learn("E3")
		"E2":
			g.learn("E2")
		"K1":
			if not "vani" in st["kid_grudge"]:
				st["kid_grudge"].append("vani")
		"K3":
			st["k3_closed"] = true
	_back(g, "top")


## 起疑一次。第二次就当你在打听（暂定），这一局他不再开口。返回 true 表示已经闭嘴。
static func suspect(g, who: String) -> bool:
	var st: Dictionary = g.st
	var n := int(st["suspect"].get(who, 0)) + 1
	st["suspect"][who] = n
	if n >= 2:
		st["silent"][who] = true
		g.say("suspect.again", {"who": who})
		return true
	return false


# ---------- 立约 ----------

static func _pact_offerable(g, pid: String) -> bool:
	var st: Dictionary = g.st
	var d: Dictionary = g.scen()["pacts"][pid]
	if int(d.get("night", 1)) > int(st["night"]):
		return false
	if pid in st["talk"].get("refused", []):
		return false
	for p in st["pacts"]:
		if p["id"] == pid:
			return false
	if not g.present(d["target"]):
		return false
	match str(d.get("needs", "")):
		"V2":
			if not g.knows("V2"):
				return false
		"E3":
			if not g.knows("E3"):
				return false
		"K1":
			if not g.knows("K1") or (g.knows("scar_a") and g.knows("scar_b")):
				return false
		"k1_self":
			if st["vani_k1"] != "self":
				return false
	if pid in ["vani_jisan", "vani_block_kid", "vani_pull_kid"] and bool(st.get("vani_no_kid", false)):
		return false
	if pid == "vani_jisan" and st["vani_k1"] != "none":
		return false
	return true


static func refusal_ctx(g) -> Dictionary:
	var st: Dictionary = g.st
	var debtors: Array = []
	if bool(st["debt"]):
		debtors.append("kid")
	if you_owe_monk(g):
		debtors.append("you")
	var ign: Array = []
	for p in st["pacts"]:
		if p["act"] == "ignore":
			ign.append([p["who"], p["target"]])
	return {"monk_debtors": debtors, "vani_k1": st["vani_k1"], "kid_grudge": st["kid_grudge"], "ignore": ign}


## 撒了谎、在石坡被拆穿、第二夜又没补救：修士算你欠账（从第二夜起）。
static func you_owe_monk(g) -> bool:
	var st: Dictionary = g.st
	if bool(st.get("recanted", false)):
		return true
	return str(st["past"]) == "lie" and bool(st["lie_exposed"]) and not bool(st["remedied"]) and int(st["night"]) >= 2


static func _make_pact(g, pid: String) -> void:
	var st: Dictionary = g.st
	if pid == "kid_rear":
		g.say("refuse.kid_rear")
		_refused(g, pid)
		return
	var d: Dictionary = g.scen()["pacts"][pid]
	var why := R.refusal(d["who"], d["act"], d["target"], refusal_ctx(g))
	if why != "":
		var key := "refuse." + why
		if why == "monk_debt" and d["target"] == "you":
			key = "refuse.monk_debt_you"
		g.say(key, {"who": d["who"]})
		_refused(g, pid)
		return
	var say_key := "say." + pid
	if not T.has(say_key):
		say_key = "say.%s.%s" % [d["who"], d["act"]]
	if pid == "monk_listen" and (str(st["past"]) == "true" or bool(st["remedied"])):
		say_key = "say.monk_listen_liar"
	var tv := {"t": T.name_of(d["target"]) if d["target"] != "you" else "你", "ta": {"vani": "她", "you": "你"}.get(str(d["target"]), "他")}
	g.say(say_key, tv)
	if str(d.get("card", "")) == "scar":
		g.add("card.scar")
	g.say("pact.ok", {"card": card_text(d)})
	add_pact(g, pid, d, T.lines(say_key, tv)[-1])
	if pid == "monk_listen" and g.seg_of("monk") == "债" and not bool(st["deepened"].get("monk", false)) \
			and not bool(st["resolved"]["monk"]):
		g.add("listen.commit")
		g.resolve("monk", "listen")
	st["talk"]["acted"] = true
	g.end_night()


static func add_pact(g, pid: String, d: Dictionary, text: String) -> void:
	var st: Dictionary = g.st
	st["pact_order"] = int(st["pact_order"]) + 1
	st["pacts"].append(R.make_pact(pid, d["who"], d["target"], d["when"], d["act"], d["times"], int(st["pact_order"])))
	st["pact_text"][pid] = text


static func _refused(g, pid: String) -> void:
	var talk: Dictionary = g.st["talk"]
	if not talk.has("refused"):
		talk["refused"] = []
	talk["refused"].append(pid)
	_back(g, "top")


static func _pact_label(pid: String) -> String:
	if T.has("opt.pact." + pid):
		return T.one("opt.pact." + pid)
	var d: Dictionary = load("res://scripts/tp/tp_game.gd").scen()["pacts"][pid]
	var tg: String = d["target"]
	return T.one("opt.pact.act." + str(d["act"]), {"t": T.name_of(tg) if tg != "you" else "我", "ta": {"vani": "她", "you": "我"}.get(tg, "他")})


## 约定卡：给玩家看的界面，照零件写清谁、什么时候、做什么、几回。
static func card_text(d: Dictionary) -> String:
	var when := {"targeted": "被盯上", "hit": "挨了", "acted": "动手了"}
	var act := {"block": "挡", "pull": "拽开", "heal": "包", "stab": "捅打他的人", "ignore": "不管"}
	var times := "下回" if d["times"] == "once" else "往后"
	var tgt := T.name_of(d["target"]) if d["target"] != d["who"] else "自己"
	return "%s｜%s%s时｜%s｜%s" % [T.name_of(d["who"]), tgt, when[d["when"]], act[d["act"]], times]


# ---------- 劝 ----------

## 劝：话头对上他的误会，劝得开的那句让他想通，推远的那句让误会加深；话头不对，白说。
static func _persuade(g, topic: String, kind: String) -> void:
	var st: Dictionary = g.st
	var who: String = st["talk"]["who"]
	if topic == "v2":
		g.say("persuade.vani.v2")
		g.say("res.vani.v2")
		g.resolve("vani", "persuade")
	else:
		var actual: String = SEG_KEY[g.seg_of(who)]
		if topic == actual:
			g.say("res.%s.%s.%s" % [who, topic, kind])
			if kind == "good":
				g.resolve(who, "persuade")
			else:
				st["deepened"][who] = true
				st["tried"][who] = "bad"
		else:
			g.say("res.%s.miss" % who)
			st["tried"][who] = "miss"
	st["talk"]["acted"] = true
	g.end_night()


# ---------- 劝一对（要上一局问出来的误会，两人都会起疑） ----------

static func pair_options(g) -> Array:
	var st: Dictionary = g.st
	var out: Array = []
	for pair in [["vani", "monk"], ["monk", "kid"], ["vani", "kid"]]:
		var ok := true
		for p in pair:
			if not g.present(p) or bool(st["resolved"][p]) or bool(st["silent"].get(p, false)) or _mem_segs(g, p).is_empty():
				ok = false
		if ok:
			out.append(pair)
	return out


static func _pair_menu(g) -> void:
	var st: Dictionary = g.st
	var talk: Dictionary = st["talk"]
	var ab: PackedStringArray = str(talk["pair"]).split(":")
	var stage := "first" if str(talk.get("pa", "")) == "" else "second"
	var who := ab[0] if stage == "first" else ab[1]
	g.prompt("pair." + stage, {"who": who})
	for s in _mem_segs(g, who):
		g.opt("pairseg:" + s, T.one("pair.%s.%s" % [who, SEG_KEY[s]]))
	g.opt("end", T.one("opt.back"))


static func _mem_segs(g, who: String) -> Array:
	var out: Array = []
	for m in g.st["memory"]["misreadings"]:
		var s := str(m)
		if s.begins_with(who + ":"):
			out.append(s.substr(who.length() + 1))
	return out


static func _pair_say(g) -> void:
	var st: Dictionary = g.st
	var talk: Dictionary = st["talk"]
	var ab: PackedStringArray = str(talk["pair"]).split(":")
	var a := ab[0]
	var b := ab[1]
	var sa: String = talk["pa"]
	var sb: String = talk["pb"]
	g.say("pair.say", {"a": T.one("pair.%s.%s" % [a, SEG_KEY[sa]]), "B": b, "b": T.one("pair.%s.%s" % [b, SEG_KEY[sb]])})
	var right: bool = g.seg_of(a) == sa and g.seg_of(b) == sb
	var silenced := false
	for p in [a, b]:
		if suspect(g, p):
			silenced = true
		else:
			g.add("pair.suspect", {"who": p})
	if right and not silenced:
		g.say("pair.ok." + str(PAIR_KEYS[a + ":" + b]))
		g.resolve(a, "pair")
		g.resolve(b, "pair")
	else:
		g.say("pair.fail")
		st["tried"][a] = "miss"
		st["tried"][b] = "miss"
	talk["acted"] = true
	g.end_night()


# ---------- 撤约前的请求 ----------

static func unstab_requests(g) -> void:
	var st: Dictionary = g.st
	if not (g.knows("scar_a") and g.knows("scar_b")):
		return
	var has_stab := false
	for p in st["pacts"]:
		if p["act"] == "stab" and not bool(p["used"]):
			has_stab = true
	if not has_stab:
		return
	if g.present("monk"):
		g.say("n2.unstab.monk")
	if g.present("kid"):
		g.add("n2.unstab.kid")
	if g.present("vani"):
		g.add("n2.unstab.vani")


# ---------- 选择 ----------

static func on(g, step: String, id: String) -> void:
	var st: Dictionary = g.st
	var talk: Dictionary = st["talk"]
	if step == "talk_owe":
		g._screen()
		g.say("a.monk.owe")
		g.learn("E2")
		if id == "owe_all" and g.present("vani"):
			g.add("a.monk.owe.all")
		talk["asked"].append("monk.owe")
		st["step"] = "talk"
		_back(g, "top")
		return
	if talk["pair"] != "":
		if id == "end":
			g._screen()
			g.say("talk.end")
			g.end_night()
		elif str(talk.get("pa", "")) == "":
			talk["pa"] = id.substr(8)
			g._screen()
			build(g, "talk")
		else:
			talk["pb"] = id.substr(8)
			g._screen()
			_pair_say(g)
		return
	if id == "end":
		# 只是聊完了（问话、还账都不算那一件事）：回到选人，这一晚还没过去。
		g._screen()
		g.say("talk.end")
		var talked: Array = st.get("talked", [])
		if not talk.get("who", "") in talked:
			talked.append(talk.get("who", ""))
		st["talked"] = talked
		st["talk"] = {}
		st["step"] = "fire_menu"
		g._talk_targets()
		return
	if id == "back":
		g._screen()
		_back(g, "top")
		return
	if id.begins_with("m:"):
		g._screen()
		_back(g, id.substr(2))
		return
	if id.begins_with("pt:"):
		g._screen()
		talk["pact_t"] = id.substr(3)
		_back(g, "pact_act")
		return
	if id.begins_with("topic:"):
		var topic := id.substr(6)
		g._screen()
		if topic == "v2":
			_persuade(g, "v2", "good")
			return
		talk["topic"] = topic
		_back(g, "persuade_how")
		return
	if id.begins_with("say:"):
		var parts := id.substr(4).split(".")
		g._screen()
		g.say("persuade.%s.%s.%s" % [talk["who"], parts[0], parts[1]])
		_persuade(g, parts[0], parts[1])
		return
	if id.begins_with("q:"):
		var q := id.substr(2)
		talk["asked"].append(q)
		g._screen()
		if q == "vani.jisan":
			talk["learned_v2_here"] = true
		_ask(g, q)
		return
	g._screen()
	if id.begins_with("r:"):
		_raise(g, id.substr(2))
	elif id == "pay":
		st["money"] = int(st["money"]) - 2
		st["debt"] = false
		g.say("say.pay")
		# 账清了，当晚就包（characters.md 3.2）。泥沟那一记当晚包不好，所以第一夜还清也照样带伤进石坡。
		if int(st["night"]) == 2 and int(st["wound"]["kid"]) == R.HURT and not "kid" in st.get("fell", []):
			st["wound"]["kid"] = R.OK
		_back(g, "top")
	elif id.begins_with("pact:"):
		_make_pact(g, id.substr(5))
	elif id.begins_with("withdraw:"):
		var pid := id.substr(9)
		st["pacts"] = st["pacts"].filter(func(p): return p["id"] != pid)
		g.say("say.withdraw", {"who": talk["who"]})
		talk["acted"] = true
		g.end_night()
	elif id == "confess":
		g.say("say.confess")
		st["vani_k1"] = "self"
		st["pacts"] = st["pacts"].filter(func(p): return not (p["who"] == "vani" and p["target"] == "kid"))
		talk["acted"] = true
		g.end_night()
