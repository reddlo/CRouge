extends RefCounted
## 篝火边的一次谈话：问话、提起上一局的事、立约、劝、还账、撤约、劝一对。
## 一晚只做一件事（立约、劝、撤、劝他去认）；问话和还账不算那一件。

const R := preload("res://scripts/tp/tp_rules.gd")
const T := preload("res://scripts/tp/tp_text.gd")

const PAIR_KEYS := {"vani:monk": "vani_monk", "monk:vani": "vani_monk", "monk:kid": "monk_kid",
	"kid:monk": "monk_kid", "vani:kid": "vani_kid", "kid:vani": "vani_kid"}
const SEG_KEY := {"债": "debt", "留": "stay", "别": "go"}
const KEY_SEG := {"debt": "债", "stay": "留", "go": "别"}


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
	_menu(g, who)


static func _menu(g, who: String) -> void:
	var st: Dictionary = g.st
	var talk: Dictionary = st["talk"]
	var asked: Array = talk["asked"]
	for q in _questions(g, who):
		if not q in asked or q == "vani.sleep":
			g.opt("q:" + q, T.one("q." + q))
	for f in _raisable(g, who):
		g.opt("r:" + f, T.one("raise.%s.%s" % [who, f]))
	if who == "monk" and bool(st["debt"]) and int(st["bread"]) != 2 and int(st["money"]) >= 2:
		g.opt("pay", T.one("opt.pay"))
	if not bool(st["silent"].get(who, false)):
		for pid in g.scen()["talk_pacts"][who]:
			if _pact_offerable(g, pid):
				g.opt("pact:" + pid, T.one("opt.pact." + pid))
		if who == "kid" and not "kid_rear" in talk.get("refused", []):
			g.opt("pact:kid_rear", T.one("opt.pact.kid_rear"))
		for pl in _persuasions(g, who):
			g.opt("persuade:" + pl, T.one("persuade.%s.%s" % [who, pl]))
		if who == "kid" and bool(st["k1_private"]) and st["vani_k1"] == "none" and g.present("vani"):
			g.opt("confess", T.one("opt.confess"))
		if int(st["night"]) == 2:
			for p in st["pacts"]:
				if p["who"] == who and not bool(p["used"]) and st["pact_text"].has(p["id"]):
					g.opt("withdraw:" + p["id"], T.one("opt.withdraw", {"who": who, "text": _bare(st["pact_text"][p["id"]])}))
	g.opt("end", T.one("opt.end"))


static func _bare(line: String) -> String:
	var i := line.find("：")
	return line.substr(i + 1) if i >= 0 else line


# ---------- 问话 ----------

static func _questions(g, who: String) -> Array:
	var st: Dictionary = g.st
	var out: Array = []
	match who:
		"vani":
			if int(st["night"]) == 1 and g.knows("hook") and not g.knows("V2"):
				out.append("vani.jisan")
			var asks := int(st.get("sleep_asks", 0))
			var saw_sleep: bool = st["shown"].has("vani_sleep") or st["shown"].has("vani_sleep_n2")
			if saw_sleep and g.seg_of("vani") == "留" and not bool(st["resolved"]["vani"]) and not g.knows("V3") \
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
	return out


static func _ask(g, q: String) -> void:
	var st: Dictionary = g.st
	match q:
		"vani.jisan":
			g.say("a.vani.jisan")
			g.learn("V2")
		"vani.sleep":
			var asks := int(st.get("sleep_asks", 0)) + 1
			st["sleep_asks"] = asks
			st["sleep_night"] = int(st["night"])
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
	_back(g)


static func _back(g) -> void:
	g.st["talk"]["keep"] = true
	g.st["screen"]["options"] = []
	build(g, "talk")


# ---------- 提起上一局的事：对方起疑 ----------

const RAISE := {"vani": ["V2", "V3"], "monk": ["E3", "E2"], "kid": ["K1", "K3"]}


static func _raisable(g, who: String) -> Array:
	var out: Array = []
	if bool(g.st["silent"].get(who, false)):
		return out
	for f in RAISE[who]:
		if f in g.st["memory"]["facts"] and not g.knows(f) and not bool(g.st["raised"].get(f, false) if g.st.has("raised") else false):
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
	_back(g)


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
	if pid == "vani_jisan" or pid == "vani_block_kid" or pid == "vani_pull_kid":
		if bool(st.get("vani_no_kid", false)):
			return false
	if pid == "vani_jisan" and (st["vani_k1"] != "none"):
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
	return str(st["past"]) == "lie" and bool(st["lie_exposed"]) and not bool(st["remedied"]) and int(st["night"]) >= 2


static func _make_pact(g, pid: String) -> void:
	var st: Dictionary = g.st
	var talk: Dictionary = st["talk"]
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
	if pid == "monk_listen" and (str(st["past"]) == "true" or bool(st["remedied"])):
		say_key = "say.monk_listen_liar"
	g.say(say_key)
	if str(d.get("card", "")) == "scar":
		g.add("card.scar")
	g.say("pact.ok", {"card": card_text(d)})
	add_pact(g, pid, d, T.lines(say_key)[-1])
	if pid == "monk_listen" and g.seg_of("monk") == "债":
		g.resolve("monk", "listen")
	talk["acted"] = true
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
	_back(g)


# ---------- 劝 ----------

static func _persuasions(g, who: String) -> Array:
	var st: Dictionary = g.st
	if bool(st["resolved"][who]) or bool(st["deepened"].get(who, false)):
		return []
	var out: Array = []
	for pair in g.scen()["persuade"][who]:
		out.append("%s.%s" % [pair[0], pair[1]])
	# 修士在这两种分法里都背「债」，只有那两句；瓦妮、小柯四句都列，让玩家按自己的推断挑。
	if who == "vani" and g.knows("V2") and not bool(st["talk"].get("learned_v2_here", false)):
		out.append("v2")
	return out


static func _persuade(g, pl: String) -> void:
	var st: Dictionary = g.st
	var who: String = st["talk"]["who"]
	if pl == "v2":
		g.say("res.vani.v2")
		g.resolve("vani", "persuade")
	else:
		var parts := pl.split(".")
		var actual: String = SEG_KEY[g.seg_of(who)]
		if parts[0] == actual:
			g.say("res.%s.%s.%s" % [who, parts[0], parts[1]])
			if parts[1] == "good":
				g.resolve(who, "persuade")
			else:
				st["deepened"][who] = true
				st["tried"][who] = "bad"
		else:
			g.say("res.%s.miss" % who)
			st["tried"][who] = "miss"
	st["talk"]["acted"] = true
	g.end_night()


# ---------- 劝一对 ----------

static func pair_options(g) -> Array:
	var st: Dictionary = g.st
	var mis: Array = st["memory"]["misreadings"]
	var out: Array = []
	for pair in [["vani", "monk"], ["monk", "kid"], ["vani", "kid"]]:
		var ok := true
		for p in pair:
			if not g.present(p) or bool(st["resolved"][p]) or bool(st["silent"].get(p, false)):
				ok = false
			var has := false
			for m in mis:
				if str(m).begins_with(p + ":"):
					has = true
			if not has:
				ok = false
		if ok:
			out.append(pair)
	return out


static func _pair_menu(g) -> void:
	var st: Dictionary = g.st
	var ab: PackedStringArray = str(st["talk"]["pair"]).split(":")
	var a := ab[0]
	var b := ab[1]
	g.prompt("talk.menu")
	for sa in _mem_segs(g, a):
		for sb in _mem_segs(g, b):
			var label := "「%s，你当是%s；%s，你当是%s。」" % [T.name_of(a), T.one("pair.%s.%s" % [a, SEG_KEY[sa]]),
				T.name_of(b), T.one("pair.%s.%s" % [b, SEG_KEY[sb]])]
			g.opt("pairsay:%s:%s" % [sa, sb], label)
	g.opt("end", T.one("opt.end"))


static func _mem_segs(g, who: String) -> Array:
	var out: Array = []
	for m in g.st["memory"]["misreadings"]:
		var s := str(m)
		if s.begins_with(who + ":"):
			out.append(s.substr(who.length() + 1))
	return out


static func _pair_say(g, sa: String, sb: String) -> void:
	var st: Dictionary = g.st
	var ab: PackedStringArray = str(st["talk"]["pair"]).split(":")
	var a := ab[0]
	var b := ab[1]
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
	st["talk"]["acted"] = true
	g.end_night()


# ---------- 撤、劝他去认、还账 ----------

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


static func on(g, step: String, id: String) -> void:
	var st: Dictionary = g.st
	if step == "talk_owe":
		g._screen()
		g.say("a.monk.owe")
		g.learn("E2")
		if id == "owe_all" and g.present("vani"):
			g.add("a.monk.owe.all")
		st["talk"]["asked"].append("monk.owe")
		st["step"] = "talk"
		_back(g)
		return
	if id == "end":
		g._screen()
		g.say("talk.end")
		g.end_night()
		return
	if id.begins_with("q:"):
		var q := id.substr(2)
		st["talk"]["asked"].append(q)
		g._screen()
		if q == "vani.jisan":
			st["talk"]["learned_v2_here"] = true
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
		if int(st["night"]) == 2 and int(st["wound"]["kid"]) == R.HURT:
			st["wound"]["kid"] = R.OK
		_back(g)
	elif id.begins_with("pact:"):
		_make_pact(g, id.substr(5))
	elif id.begins_with("persuade:"):
		_persuade(g, id.substr(9))
	elif id.begins_with("withdraw:"):
		var pid := id.substr(9)
		st["pacts"] = st["pacts"].filter(func(p): return p["id"] != pid)
		g.say("say.withdraw", {"who": st["talk"]["who"]})
		st["talk"]["acted"] = true
		g.end_night()
	elif id == "confess":
		g.say("say.confess")
		st["vani_k1"] = "self"
		st["pacts"] = st["pacts"].filter(func(p): return not (p["who"] == "vani" and p["target"] == "kid"))
		st["talk"]["acted"] = true
		g.end_night()
	elif id.begins_with("pairsay:"):
		var parts := id.split(":")
		_pair_say(g, parts[1], parts[2])


## 约定卡：给玩家看的界面，照零件写清谁、什么时候、做什么、几回。
static func card_text(d: Dictionary) -> String:
	var when := {"targeted": "被盯上", "hit": "挨了", "acted": "动手了"}
	var act := {"block": "挡", "pull": "拽开", "heal": "包", "stab": "捅打他的人", "ignore": "不管"}
	var times := "下回" if d["times"] == "once" else "往后"
	var tgt := T.name_of(d["target"]) if d["target"] != d["who"] else "自己"
	return "%s｜%s%s时｜%s｜%s" % [T.name_of(d["who"]), tgt, when[d["when"]], act[d["act"]], times]
