extends RefCounted
## 文字版原型的一局：状态（st，可存成 JSON）+ 流程。每一步生成一屏：几段文字和几个选项。
## 终端入口和 agent 入口都只调 current() / choose() / journal()，不碰内部状态。

const R := preload("res://scripts/tp/tp_rules.gd")
const T := preload("res://scripts/tp/tp_text.gd")
const P := preload("res://scripts/tp/tp_profile.gd")
const Talk := preload("res://scripts/tp/tp_talk.gd")
const Fight := preload("res://scripts/tp/tp_fight.gd")

const SCEN_PATH := "res://data/tp/scenario.json"
const SEG_KEY := {"债": "debt", "留": "stay", "别": "go"}
const PEOPLE := ["vani", "monk", "kid"]

static var _scen: Dictionary = {}

var st: Dictionary = {}


static func scen() -> Dictionary:
	if _scen.is_empty():
		var f := FileAccess.open(SCEN_PATH, FileAccess.READ)
		_scen = JSON.parse_string(f.get_as_text()) if f != null else {}
	return _scen


## memory：上一局记下的事（tp_memory.gd 读出来的），开局时拍一份快照存进状态里。
static func create(seed: int, memory: Dictionary = {}, profile: Dictionary = {}) -> RefCounted:
	var g = load("res://scripts/tp/tp_game.gd").new()
	g._init_state(seed, memory, profile)
	return g


func _init_state(seed: int, memory: Dictionary, profile: Dictionary) -> void:
	var prof := (profile if not profile.is_empty() else P.from_seed(seed)).duplicate()
	prof["split"] = int(prof["split"])
	var split: Dictionary = scen()["splits"][str(prof["split"])]
	st = {
		"seed": seed, "profile": prof, "seg": split.duplicate(),
		"memory": {"facts": memory.get("facts", []).duplicate(), "misreadings": memory.get("misreadings", []).duplicate()},
		"step": "", "screen": {}, "journal": [], "place": "", "over": false,
		"wound": {"vani": 0, "you": 0, "monk": 0, "kid": 0},
		"falls": {"vani": 0, "you": 0, "monk": 0, "kid": 0}, "gone": [],
		"money": int(scen()["money"]), "debt": true, "bread": 0, "inn": "", "past": "",
		"lie_exposed": false, "remedied": false, "vouch": false,
		"known": {}, "vani_k1": "none", "k1_private": false, "kid_lie_pending": false,
		"resolved": {"monk": false, "vani": false, "kid": false}, "how": {},
		"deepened": {}, "tried": {}, "suspect": {}, "silent": {},
		"pacts": [], "pact_order": 0, "pact_text": {}, "spont": {}, "kid_grudge": [], "ignore": [],
		"slope_saves": [], "slope_won": false, "slope_fought": false,
		"seen": [], "shown": {}, "talk": {}, "night": 0,
		"guess": {"1": "", "2": ""}, "soup": false, "ferry": {}, "outcome": "",
		"learned": [], "misread_seen": [], "shout": "",
	}
	_go("pro")


# ---------- 对外 ----------

func current() -> Dictionary:
	return st["screen"]


func journal() -> Array:
	return st["journal"]


## i 从 1 开始。返回空串表示成功，否则是错误说明。
func choose(i: int) -> String:
	if bool(st["over"]):
		return "这一局已经结束了。"
	var opts: Array = st["screen"]["options"]
	if i < 1 or i > opts.size():
		return "没有第 %d 项，请输入 1 到 %d。" % [i, opts.size()]
	var opt: Dictionary = opts[i - 1]
	_log(["", "▶ " + str(opt["label"])])
	_on(str(st["step"]), str(opt["id"]))
	return ""


## 写回本机记忆用：原有的加上这一局新听到的。
func memory_out() -> Dictionary:
	var facts: Array = st["memory"]["facts"].duplicate()
	for f in st["learned"]:
		if not f in facts:
			facts.append(f)
	var mis: Array = st["memory"]["misreadings"].duplicate()
	for m in st["misread_seen"]:
		if not m in mis:
			mis.append(m)
	return {"facts": facts, "misreadings": mis}


# ---------- 画面 ----------

func _screen(place: String = "") -> void:
	if place != "" and place != st["place"]:
		st["place"] = place
		_log(["", "【%s】" % place])
	st["screen"] = {"place": st["place"], "blocks": [], "options": [], "prompt": ""}


func say(key: String, vars: Dictionary = {}) -> void:
	block(T.lines(key, vars))


func block(lines: Array) -> void:
	if lines.is_empty():
		return
	st["screen"]["blocks"].append(lines)
	_log(lines)


## 并进上一段，不另起一段（同一个场面里的几句）。
func add(key: String, vars: Dictionary = {}) -> void:
	var l := T.lines(key, vars)
	var blocks: Array = st["screen"]["blocks"]
	if blocks.is_empty():
		block(l)
		return
	blocks[-1].append_array(l)
	_log(l)


func opt(id: String, label: String) -> void:
	st["screen"]["options"].append({"id": id, "label": label})


func prompt(key: String, vars: Dictionary = {}) -> void:
	var l := T.lines(key, vars)
	st["screen"]["prompt"] = "\n".join(l)
	_log(l)


func _log(lines: Array) -> void:
	if bool(st.get("nolog", false)):
		return
	st["journal"].append_array(lines)


func _go(step: String) -> void:
	st["step"] = step
	_build(step)
	if st["screen"]["options"].is_empty() and not bool(st["over"]):
		opt("next", "继续")


# ---------- 线索 ----------

## 露一处表现。cons：这处表现和哪几种分法对得上。
func tell(id: String, key: String, cons: Array, as_add := false) -> void:
	if as_add:
		add(key)
	else:
		say(key)
	st["seen"].append({"id": id, "step": st["step"], "cons": cons})
	st["shown"][id] = true


func candidates() -> Array:
	var c := [1, 2]
	for s in st["seen"]:
		c = c.filter(func(x): return x in s["cons"])
	return c


func split() -> int:
	return int(st["profile"]["split"])


func seg_of(who: String) -> String:
	return str(st["seg"][who])


func holder_of(seg: String) -> String:
	for p in PEOPLE:
		if st["seg"][p] == seg:
			return p
	return ""


func present(who: String) -> bool:
	return not (who in st["gone"])


func knows(fact: String) -> bool:
	return bool(st["known"].get(fact, false))


func learn(fact: String) -> void:
	st["known"][fact] = true
	if fact in ["V2", "V3", "E2", "E3", "K1", "K3"] and not fact in st["learned"]:
		st["learned"].append(fact)


func resolve(who: String, how: String) -> void:
	if bool(st["resolved"][who]):
		return
	st["resolved"][who] = true
	st["how"][who] = how
	if who != "monk":
		st["seen"].append({"id": "resolve_" + who, "step": st["step"], "cons": [split()]})
	var m := "%s:%s" % [who, seg_of(who)]
	if not m in st["misread_seen"]:
		st["misread_seen"].append(m)


# ---------- 流程 ----------

func _build(step: String) -> void:
	match step:
		"pro":
			_screen("老秤死的那一晚")
			say("pro.1")
			say("pro.2")
		"inn":
			_screen("驿站")
			say("inn.open")
			say("inn.weight")
			say("inn.bread")
			prompt("inn.ask")
			opt("wall", T.one("inn.opt.wall"))
			opt("room", T.one("inn.opt.room"))
			opt("porter", T.one("inn.opt.porter"))
		"inn_res":
			_screen()
			match str(st["inn"]):
				"wall":
					say("inn.wall")
					resolve("monk", "wall")
				"room":
					say("inn.room")
					learn("E3")
					st["known"]["scar_a"] = true
				"porter":
					say("inn.porter")
					st["known"]["ship_lent"] = true
		"road":
			_screen("路上")
			say("road.lost")
			opt("1", T.one("road.opt.1"))
			opt("2", T.one("road.opt.2"))
			opt("3", T.one("road.opt.3"))
		"road_res":
			_screen()
			var b := int(st["bread"])
			say("road.bread.%d" % b)
			if b != 2:
				st["seen"].append({"id": "monk_bread", "step": "road", "cons": [1, 2]})
			_road_yi()
		"ditch":
			_screen("泥沟")
			say("ditch.open")
			say("ditch.maqi")
			learn_past_half()
			Fight.ditch(self)
			say("ditch.end")
		"ditch_after":
			_screen()
			say("ditch.after")
			say("ditch.word")
		"n1_past":
			_screen("第一夜")
			st["night"] = 1
			say("n1.open")
			say("n1.past.ask")
			opt("true", T.one("n1.past.opt.true"))
			opt("half", T.one("n1.past.opt.half"))
			opt("lie", T.one("n1.past.opt.lie"))
		"n1_fire":
			_screen()
			say("n1.past." + str(st["past"]))
			say("n1.hook")
			st["known"]["hook"] = true
			if int(st["bread"]) == 3:
				say("n1.vani_bread3")
				st["known"]["route_hint"] = true
			_n1_open_tells()
			_talk_targets()
		"talk", "talk_owe":
			Talk.build(self, step)
		"n1_bed":
			_screen()
			_bed_tells(1)
		"m1":
			_screen("清晨")
			say("m1.morning")
		"slope_foot":
			_screen("石坡")
			say("slope.tian")
			if str(st["past"]) == "true":
				add("slope.tian.true")
			else:
				add("slope.tian.other")
				st["lie_exposed"] = str(st["past"]) == "lie"
		"slope":
			_screen()
			say("slope.open")
			Fight.slope(self)
		"slope_after":
			_screen()
			Fight.slope_after(self)
			say("slope.word")
		"n2_open":
			_screen("第二夜")
			st["night"] = 2
			say("n2.open")
			_n2_ready()
			_n2_past()
		"n2_open2":
			_screen()
			if str(st.get("remedy", "")) in ["yes", "no"]:
				_remedy(str(st["remedy"]) == "yes")
			_n2_after_past()
			Fight.aftercare_slope(self)
			_n2_open_tells()
			if str(st["past"]) == "true" and present("kid"):
				say("n2.k1")
				learn("K1")
				st["k1_private"] = true
			_guess_options("1")
		"n2_fire":
			_screen()
			_talk_targets()
		"n2_bed":
			_screen()
			_bed_tells(2)
			say("n2.end")
			_guess_options("2")
		"m2":
			_screen("渡口，清晨")
			# 处境 B 只有 3 个铜子，还账最多花 2 个，清晨总还剩一碗汤钱。
			say("m2.soup")
			opt("soup", T.one("opt.soup.yes"))
			opt("nosoup", T.one("opt.soup.no"))
		"m2_res":
			_screen()
			_soup()
		"ferry":
			_screen("渡口")
			Fight.ferry_start(self)
		"ferry_gate":
			_screen()
			Fight.ferry_gate_menu(self)
		"ferry_res":
			_screen()
			Fight.ferry_gate_run(self)
		"ending":
			_screen("对岸")
			Fight.ending(self)
		"summary":
			_screen("这一局")
			Fight.summary(self)
			st["over"] = true


func _on(step: String, id: String) -> void:
	match step:
		"pro":
			_go("inn")
		"inn":
			st["inn"] = id
			_go("inn_res")
		"inn_res":
			_go("road")
		"road":
			st["bread"] = int(id)
			_go("road_res")
		"road_res":
			_go("ditch")
		"ditch":
			_go("ditch_after")
		"ditch_after":
			_go("n1_past")
		"n1_past":
			st["past"] = id
			_go("n1_fire")
		"n1_fire", "n2_fire":
			_pick_talk(id)
		"talk", "talk_owe":
			Talk.on(self, step, id)
		"n1_bed":
			_go("m1")
		"m1":
			_go("slope_foot")
		"slope_foot":
			_go("slope")
		"slope":
			_go("slope_after")
		"slope_after":
			_go("n2_open")
		"n2_open":
			st["remedy"] = id
			_go("n2_open2")
		"n2_open2":
			_take_guess("1", id)
			_go("n2_fire")
		"n2_bed":
			_take_guess("2", id)
			_go("m2")
		"m2":
			if id == "soup":
				st["money"] = int(st["money"]) - 1
				st["soup"] = true
				_go("m2_res")
			elif id == "nosoup":
				_screen()
				say("m2.nosoup")
				st["step"] = "m2_res"
				opt("next", "继续")
			else:
				_go("ferry")
		"m2_res":
			if id == "answer":
				say_after_soup(true)
			elif id == "silent":
				say_after_soup(false)
			else:
				_go("ferry")
		"ferry":
			_go("ferry_gate")
		"ferry_gate":
			st["ferry"]["pick"] = id
			_go("ferry_res")
		"ferry_res":
			if Fight.ferry_done(self):
				_go("ending")
			else:
				_go("ferry_gate")
		"ending":
			_go("summary")


func learn_past_half() -> void:
	st["known"]["past_public"] = true


# ---------- 驿站、路上 ----------

func _road_yi() -> void:
	match str(st["profile"]["yi"]):
		"vani_road":
			tell("vani_road", "tell.vani_road.%d" % split(), [1, 2])
		"kid_cross":
			tell("kid_cross", "tell.kid_cross", [1, 2])
		"kid_wait":
			tell("kid_wait", "tell.kid_wait", [1, 2])


# ---------- 夜里露的表现 ----------

func _kid_near_cons() -> Array:
	return [1, 2] if int(st["bread"]) == 2 else [1]


func _n1_open_tells() -> void:
	var plan := str(st["profile"]["plan"])
	var yi := str(st["profile"]["yi"])
	if split() == 1:
		if plan == "n1_open":
			tell("kid_near", "tell.kid_near", _kid_near_cons())
		if plan == "n1_follow":
			tell("kid_cross_again", "tell.kid_cross_again", [1])
		if yi == "kid_wait":
			tell("kid_wait_follow1", "tell.kid_wait_follow.1", [1, 2])
	else:
		if int(st["bread"]) == 2:
			# 你替他顶过面包，他挨着你坐；这一处两种分法都说得通。
			tell("kid_near", "tell.kid_near", [1, 2])
		elif plan == "n1_open_kid":
			tell("kid_far", "tell.kid_far", [2])
		if plan == "n1_open_vani":
			tell("vani_watch", "tell.vani_watch", [2])
		if plan == "n1_follow":
			tell("kid_wait_follow2", "tell.kid_wait_follow.2", [2])
	if int(st["bread"]) == 2:
		tell("monk_bread", "tell.monk_bread_late", [1, 2])


func _bed_tells(night: int) -> void:
	if night == 1:
		if bool(st["resolved"]["monk"]):
			say("tell.monk_knot_tight")
		else:
			tell("monk_knot", "tell.monk_knot", [1, 2])
		if split() == 1 and str(st["profile"]["plan"]) == "n1_bed":
			tell("vani_sleep", "tell.vani_sleep", [1], true)
		if split() == 2 and st["shown"].has("vani_watch"):
			tell("vani_watch_bed", "tell.vani_watch_bed", [2], true)
	else:
		if split() == 2 and st["shown"].has("vani_watch") and not st["shown"].has("vani_watch_bed2"):
			st["shown"]["vani_watch_bed2"] = true
			say("tell.vani_watch_bed")


## 第二夜开场：补上这一局还没露过的那几处，保证第二夜谈话之前分得开。
func _n2_open_tells() -> void:
	var unsure := candidates().size() > 1
	var vani_open := not bool(st["resolved"]["vani"])
	var kid_open := not bool(st["resolved"]["kid"])
	var bread2 := int(st["bread"]) == 2
	if split() == 1:
		if vani_open and not st["shown"].has("vani_sleep") and (unsure or kid_open):
			tell("vani_sleep_n2", "tell.vani_sleep_n2", [1])
		elif unsure and kid_open:
			if not bread2:
				tell("kid_near", "tell.kid_near", [1])
			else:
				tell("kid_cross", "tell.kid_cross", [1, 2])
				tell("kid_cross_again", "tell.kid_cross_again", [1], true)
		if kid_open and not st["shown"].has("kid_near") and not bread2:
			tell("kid_near", "tell.kid_near", [1], true)
	else:
		if vani_open and not st["shown"].has("vani_watch"):
			tell("vani_watch", "tell.vani_watch", [2])
		elif unsure and kid_open and not bread2:
			tell("kid_far", "tell.kid_far", [2])
		elif unsure:
			tell("vani_watch", "tell.vani_watch", [2])
		if kid_open and not st["shown"].has("kid_far") and not bread2:
			tell("kid_far", "tell.kid_far", [2], true)


# ---------- 篝火谈话：先选人 ----------

func _talk_targets() -> void:
	prompt("n1.who" if int(st["night"]) == 1 else "n2.who")
	for p in PEOPLE:
		if present(p):
			opt("p:" + p, T.one("opt.talk." + p))
	if int(st["night"]) == 2:
		for pair in Talk.pair_options(self):
			opt("pair:" + pair[0] + ":" + pair[1], T.one("opt.talk.pair", {"a": pair[0], "b": pair[1]}))
	opt("none", T.one("opt.talk.none"))


func _pick_talk(id: String) -> void:
	if id == "none":
		_screen()
		say("talk.none")
		end_night()
		return
	if id.begins_with("pair:"):
		st["talk"] = {"who": "", "pair": id.substr(5), "asked": [], "acted": false}
		_go("talk")
		return
	st["talk"] = {"who": id.substr(2), "pair": "", "asked": [], "acted": false, "fresh": true}
	_go("talk")


## 这一晚的事说完了，转到睡前。
func end_night() -> void:
	st["talk"] = {}
	var nxt := "n1_bed" if int(st["night"]) == 1 else "n2_bed"
	if st["screen"]["options"].is_empty():
		# 并在同一屏里接着往下。
		st["step"] = nxt
		_bed_screen_append(nxt)
	else:
		_go(nxt)


func _bed_screen_append(nxt: String) -> void:
	if nxt == "n1_bed":
		_bed_tells(1)
		opt("next", "继续")
	else:
		_bed_tells(2)
		say("n2.end")
		_guess_options("2")


# ---------- 第二夜开场 ----------

func _n2_ready() -> void:
	for p in PEOPLE:
		if not present(p) or not bool(st["resolved"][p]) or bool(st["silent"].get(p, false)):
			continue
		if p == "monk":
			say("n2.ready.monk")
		elif p == "vani" and seg_of(p) == "留":
			say("n2.ready.vani_stay")
			if present("kid"):
				add("n2.ready.vani_stay_private")
		elif p == "kid" and seg_of(p) == "留":
			say("n2.ready.kid_stay")
		else:
			say("n2.ready.other", {"who": p})


func _n2_past() -> void:
	match str(st["past"]):
		"half":
			say("n2.half")
		"lie":
			if bool(st["lie_exposed"]):
				say("n2.lie.knot")
				# 瓦妮的自发约定在第二夜开场之前用不掉，这时总由她来讨。
				st["spont"]["vani"] = "truth"
				add("n2.lie.vani")
				opt("yes", T.one("opt.remedy.yes"))
				opt("no", T.one("opt.remedy.no"))


func _remedy(yes: bool) -> void:
	if yes:
		say("n2.remedy.yes")
		st["remedied"] = true
		st["vouch"] = true
		st["kid_lie_pending"] = true
	else:
		say("n2.remedy.no")


func _n2_after_past() -> void:
	if str(st["past"]) == "true":
		st["vouch"] = true
	elif str(st["past"]) == "lie" and not bool(st["remedied"]):
		st["kid_lie_pending"] = true
	Fight.debt_call(self)
	Talk.unstab_requests(self)


# ---------- 猜分法（只记录） ----------

const GUESSES := [
	["monk", "vani", "kid"], ["monk", "kid", "vani"], ["vani", "monk", "kid"],
	["vani", "kid", "monk"], ["kid", "monk", "vani"], ["kid", "vani", "monk"],
]


static func guess_label(g: Array) -> String:
	return "%s背「债」，%s背「留」，%s背「别」" % [T.name_of(g[0]), T.name_of(g[1]), T.name_of(g[2])]


func _guess_options(which: String) -> void:
	prompt("guess.ask." + which)
	for i in GUESSES.size():
		opt("g%d" % i, guess_label(GUESSES[i]))
	opt("gskip", T.one("opt.guess.skip"))


func _take_guess(which: String, id: String) -> void:
	if id.begins_with("g") and id != "gskip":
		st["guess"][which] = guess_label(GUESSES[int(id.substr(1))])
	else:
		st["guess"][which] = "跳过"


func truth_label() -> String:
	return guess_label([holder_of("债"), holder_of("留"), holder_of("别")])


# ---------- 汤摊 ----------

func _soup() -> void:
	say("m2.soup.talk")
	var who := holder_of("别")
	if who == "vani":
		add("m2.soup.vani")
		resolve("vani", "soup")
	else:
		add("m2.soup.kid")
		if not bool(st["resolved"]["kid"]):
			opt("answer", T.one("opt.soup.kid.answer"))
			opt("silent", T.one("opt.soup.kid.silent"))
		else:
			add("m2.soup.kid.answered")


func say_after_soup(answered: bool) -> void:
	_screen()
	say("m2.soup.kid.answered" if answered else "m2.soup.kid.silent")
	resolve("kid", "soup")
	opt("next", "继续")
