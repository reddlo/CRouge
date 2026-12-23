extends RefCounted
## 文字版原型的一局：状态（st，可存成 JSON）+ 流程。每一步生成一屏：几段文字和几个选项。
## 终端入口和 agent 入口都只调 current() / choose() / journal()，不碰内部状态。

const R := preload("res://scripts/tp/tp_rules.gd")
const T := preload("res://scripts/tp/tp_text.gd")
const P := preload("res://scripts/tp/tp_profile.gd")
const Talk := preload("res://scripts/tp/tp_talk.gd")
const Fight := preload("res://scripts/tp/tp_fight.gd")
const Clues := preload("res://scripts/tp/tp_clues.gd")
const Echo := preload("res://scripts/tp/tp_echo.gd")

const SCEN_PATH := "res://data/tp/scenario.json"
const SEG_KEY := {"债": "debt", "留": "stay", "别": "go"}
const PEOPLE := ["vani", "monk", "kid"]

static var _scen: Dictionary = {}

var st: Dictionary = {}
## 当前屏的表现事件，不进规则状态或存档。读档重放也会重新生成。
var battle_events: Array = []
var line_keys := {}
var display_keys := {}
var balance_line := -1
var opening_view := {}

func line_count() -> int:
	var count := 0
	for lines in st.screen.blocks:
		count += lines.size()
	return count

## 记录产生事件的原文位置。禁止表现层从伤势反推谁出手。
func mark_event(event: Dictionary, offset: int) -> void:
	var copy := event.duplicate()
	copy.line = line_count()+offset
	battle_events.append(copy)

func view_state() -> Dictionary:
	var wound: Dictionary = st.wound.duplicate()
	if st.ferry.has("battle"):
		wound = st.ferry.battle.wound.duplicate()
	elif st.has("slope_battle") and not st.has("fell"):
		wound = st.slope_battle.wound.duplicate()
	elif st.step == "ditch":
		for event in battle_events:
			if event.type == "land":
				wound[event.who] = event.wound
	return {"money":st.money, "debt":st.debt, "gone":st.gone.duplicate(), "wound":wound}



static func scen() -> Dictionary:
	if _scen.is_empty():
		_scen = T.load_json(SCEN_PATH)
		_add_generic_pacts(_scen)
	return _scen


## 约定零件按「谁、对谁、做什么」生成；scenario.json 里写的是专门的那几句。
static func _add_generic_pacts(s: Dictionary) -> void:
	var acts := {"vani": [["block", "targeted", "once"], ["pull", "targeted", "once"]],
		"monk": [["heal", "hit", "always"], ["block", "targeted", "once"]],
		"kid": [["block", "targeted", "once"], ["stab", "hit", "always"]]}
	for who in acts:
		for t in ["vani", "monk", "kid", "you"]:
			if t == who:
				continue
			for a in acts[who]:
				var id: String = "%s_%s_%s" % [who, a[0], t] if a[0] != "stab" else "kid_stab_for_" + t
				if s["pacts"].has(id):
					continue
				var d := {"who": who, "target": t, "when": a[1], "act": a[0], "times": a[2], "generic": true}
				if a[0] == "stab":
					d["card"] = "scar"
				s["pacts"][id] = d


func sit() -> Dictionary:
	return scen()["situations"][str(st["profile"]["sit"])]


## 渡口的敌情（自动玩家推演时可以换成别的处境的，看「还不知道渡口怎样」时哪种做法稳）。
func ferry_rules() -> Array:
	return st["ferry_guess"] if st.has("ferry_guess") else sit()["ferry"]


## memory：上一局记下的事（tp_memory.gd 读出来的），开局时拍一份快照存进状态里。
static func create(seed: int, memory: Dictionary = {}, profile: Dictionary = {}) -> RefCounted:
	var g = load("res://scripts/tp/tp_game.gd").new()
	g._init_state(seed, memory, profile)
	return g


func _init_state(seed: int, memory: Dictionary, profile: Dictionary) -> void:
	var prof := (profile if not profile.is_empty() else P.from_seed(seed)).duplicate()
	prof["split"] = int(prof["split"])
	if not prof.has("sit"):
		prof["sit"] = "B"
	var split: Dictionary = scen()["splits"][str(prof["split"])]
	st = {
		"seed": seed, "profile": prof, "seg": split.duplicate(),
		"memory": {"facts": memory.get("facts", []).duplicate(), "misreadings": memory.get("misreadings", []).duplicate(),
			"endings": memory.get("endings", []).duplicate(), "read": memory.get("read", []).duplicate(),
			"runs": int(memory.get("runs", 0)), "last": str(memory.get("last", ""))},
		"read_now": [], "echoed": [],
		"step": "", "screen": {}, "journal": [], "place": "", "over": false,
		"wound": {"vani": 0, "you": 0, "monk": 0, "kid": 0},
		"falls": {"vani": 0, "you": 0, "monk": 0, "kid": 0}, "gone": [],
		"money": int(scen()["situations"][str(prof["sit"])]["money"]), "debt": true, "bread": 0, "inn": "", "past": "",
		"lie_exposed": false, "remedied": false, "vouch": false,
		"known": {}, "vani_k1": "none", "k1_private": false, "kid_lie_pending": false,
		"resolved": {"monk": false, "vani": false, "kid": false}, "how": {},
		"deepened": {}, "tried": {}, "suspect": {}, "silent": {},
		"pacts": [], "pact_order": 0, "pact_text": {}, "spont": {}, "kid_grudge": [], "ignore": [],
		"slope_saves": [], "slope_won": false, "slope_fought": false,
		"seen": [], "shown": {}, "talk": {}, "night": 0,
		"guess": {"1": "", "2": ""}, "soup": false, "ferry": {}, "outcome": "",
		"learned": [], "misread_seen": [], "shout": "",
		"items": [], "items_used": [], "wrong_told": {}, "tell_ctx": {}, "night_used": false, "debt_pending": "",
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
	var nums := option_nums()
	var at := nums.find(i)
	if at < 0:
		return "没有第 %d 项。" % i
	var opt: Dictionary = opts[at]
	_log(["", "▶ " + str(opt["label"])])
	opening_view = view_state()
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
	var ends: Array = st["memory"].get("endings", []).duplicate()
	if st.has("ending_id") and not st["ending_id"] in ends:
		ends.append(st["ending_id"])
	var read: Array = st["memory"].get("read", []).duplicate()
	for k in st.get("read_now", []):
		if not k in read:
			read.append(k)
	var out := {"facts": facts, "misreadings": mis, "endings": ends, "read": read}
	if st.has("ending_id"):
		out["last"] = st["ending_id"]
	return out


# ---------- 画面 ----------

func _screen(place: String = "") -> void:
	battle_events.clear()
	line_keys.clear()
	display_keys.clear()
	balance_line = -1
	if place != "" and place != st["place"]:
		st["place"] = place
		_log(["", "【%s】" % place])
	st["screen"] = {"place": st["place"], "blocks": [], "options": [], "prompt": ""}


func _screen_lines(key: String, vars: Dictionary) -> Array:
	var i := line_count()
	line_keys[i] = key
	var selected := _pick(key)
	display_keys[i] = selected
	var lines := T.lines(selected,vars)
	if key.begins_with("inn.bread"):
		balance_line = i+lines.size()-1
	return lines


func say(key: String, vars: Dictionary = {}) -> void:
	block(_screen_lines(key,vars))


## 驿站、泥沟有几种走法（随种子换）：key.v1、key.v2。
const VARIANTS := {"inn.open": 0, "inn.weight": 0, "inn.bread": 0, "inn.bread.m7": 0,
	"ditch.open": 1, "ditch.maqi": 1, "ditch.end": 1}


## 这一句实际用哪个键：先挑走法，再看读过没有——读过的场面换短写法（有 .short 才换）。
func _pick(key: String) -> String:
	var k := key
	if VARIANTS.has(key):
		var gl := int(st["profile"]["glance"])
		var v: int = (gl % 3) if int(VARIANTS[key]) == 0 else ((gl / 3) % 3)
		if v > 0 and T.has("%s.v%d" % [key, v]):
			k = "%s.v%d" % [key, v]
	var read: Array = st["memory"].get("read", [])
	if T.has(k + ".short") and k in read:
		# 第三回起，有更短的就用更短的。
		if T.has(k + ".short2") and (k + ".short") in read:
			return k + ".short2"
		if not (k + ".short") in st["read_now"]:
			st["read_now"].append(k + ".short")
		return k + ".short"
	if not k in st["read_now"]:
		st["read_now"].append(k)
	return k


func block(lines: Array) -> void:
	if lines.is_empty():
		return
	st["screen"]["blocks"].append(lines)
	_log(lines)


## 并进上一段，不另起一段（同一个场面里的几句）。
## 以前的局里读过（记在跨局记忆里）；这一局读到的也记下。
func seen_before(tag: String) -> bool:
	if not tag in st["read_now"]:
		st["read_now"].append(tag)
	return tag in st["memory"].get("read", [])


## 界面上的提问和状态（不算正文，重复度统计时分开算）。
func ui(lines: Array) -> void:
	if not st.has("ui_lines"):
		st["ui_lines"] = []
	for l in lines:
		if not l in st["ui_lines"]:
			st["ui_lines"].append(l)


## 给只拿行、不直接印的地方用（同样换走法、换短写法）。
func lines_of(key: String, vars: Dictionary = {}) -> Array:
	return T.lines(_pick(key), vars)


func add(key: String, vars: Dictionary = {}) -> void:
	var l := _screen_lines(key,vars)
	var blocks: Array = st["screen"]["blocks"]
	if blocks.is_empty():
		block(l)
		return
	blocks[-1].append_array(l)
	_log(l)


## 各菜单的固定编号：这一屏没有的项不显示，其余项不移位。
const FIXED := {
	"p:vani": 1, "p:monk": 2, "p:kid": 3, "tell": 4, "none": 5,
	"s:vani": 1, "s:monk": 2, "s:kid": 3,
	"i:wall": 1, "i:slope": 2, "i:soup": 3, "back": 6,
	"m:ask": 1, "m:persuade": 2, "m:pact": 3, "m:other": 4, "end": 5,
	"topic:debt": 1, "topic:stay": 2, "topic:go": 3, "topic:v2": 4,
	"q:vani.jisan": 1, "q:vani.sleep": 2, "q:vani.carry": 3, "q:monk.number": 1, "q:monk.owe": 2, "q:kid.route": 1,
	"r:V2": 4, "r:V3": 5, "r:E3": 4, "r:E2": 5, "r:K1": 4, "r:K3": 5,
	"pay": 1, "confess": 2,
	"debt:let": 1, "debt:me": 2, "debt:talk": 3,
	"wall": 1, "room": 2, "porter": 3, "1": 1, "2": 2, "3": 3, "true": 1, "half": 2, "lie": 3,
	"peddler": 1, "soup": 1, "nosoup": 2, "yes": 1, "no": 2, "owe_you": 1, "owe_all": 2,
}


## num：固定编号；不给就查 FIXED；都没有就补最小的空号。
func opt(id: String, label: String, num: int = 0) -> void:
	var o := {"id": id, "label": label}
	if num <= 0 and FIXED.has(id):
		num = FIXED[id]
	if num > 0:
		o["num"] = num
	st["screen"]["options"].append(o)


## 这一屏的选项编号（给显示和输入用）。
func option_nums() -> Array:
	return load("res://scripts/tp/tp_render.gd").option_nums(st["screen"]["options"])


## 按这一屏的第 i 项选（不看编号，自动玩家和测试用）。
func choose_at(i: int) -> String:
	var nums := option_nums()
	if i < 1 or i > nums.size():
		return "没有第 %d 项。" % i
	return choose(int(nums[i - 1]))


## 按选项 id 选（自动玩家和测试用）。
func choose_id(id: String) -> String:
	var opts: Array = st["screen"]["options"]
	for i in opts.size():
		if str(opts[i]["id"]) == id:
			return choose(option_nums()[i])
	return "没有这一项：%s" % id


func prompt(key: String, vars: Dictionary = {}) -> void:
	var l := T.lines(key, vars)
	ui(l)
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
	glimpse(T.lines(key))
	st["seen"].append({"id": id, "step": st["step"], "cons": cons})
	st["shown"][id] = true


## 人物的动作和神情（线索、反应、仗里的一瞥）：用 k 略过时照样印出来。
func glimpse(lines: Array) -> void:
	if not st.has("glimpses"):
		st["glimpses"] = []
	for l in lines:
		if not l in st["glimpses"]:
			st["glimpses"].append(l)


func is_glimpse(line: String) -> bool:
	return line in st.get("glimpses", [])


func candidates() -> Array:
	var c := [1, 2, 3, 4, 5, 6]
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
			Echo.at(self, "pro")
		"inn":
			_screen("驿站")
			say("inn.open")
			add("inn.first." + str(st["profile"]["sit"]))
			Echo.at(self, "inn")
			say("inn.weight")
			say(T.var_key("inn.bread", "m%d" % int(st["money"])))
			prompt("inn.ask")
			opt("wall", T.one("inn.opt.wall"))
			opt("room", T.one("inn.opt.room"))
			opt("porter", T.one("inn.opt.porter"))
		"inn_res":
			_screen()
			match str(st["inn"]):
				"wall":
					say("inn.wall")
					Clues.meet(self, "wall")
				"room":
					say("inn.room")
					learn("E3")
					st["known"]["scar_a"] = true
				"porter":
					say("inn.porter")
					st["known"]["ship_lent"] = true
					if not "soup" in st["items"]:
						st["items"].append("soup")
		"road":
			_screen("路上")
			say("road.lost")
			opt("1", T.one("road.opt.1"))
			opt("2", T.one("road.opt.2"))
			opt("3", T.one("road.opt.3"))
		"road_res":
			_screen()
			say("road.bread.%d" % int(st["bread"]))
			Clues.show_at(self, "bread")
			Clues.show_at(self, "road")
			Echo.at(self, "road")
		"ditch":
			_screen("泥沟")
			say("ditch.open")
			say("ditch.maqi")
			Echo.at(self, "ditch")
			learn_past_half()
			Fight.ditch(self)
			say("ditch.end")
		"ditch_after":
			_screen()
			say(T.var_key("ditch.after", str(sit()["hurt"])))
			Clues.show_at(self, "ditch_after")
			# 两句口信（石坡、渡口）第一夜之前都到，谁带来、怎么带来随处境变。
			say("ditch.word." + str(st["profile"]["sit"]))
			say("slope.word." + str(st["profile"]["sit"]))
			if not ("wall" in st["items"] or "wall" in st["items_used"]) and int(st["money"]) >= 1:
				opt("peddler", T.one("opt.peddler"))
				opt("next", T.one("opt.peddler.no"), 2)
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
			say(T.var_key("n1.hook", str(sit()["hurt"])))
			st["known"]["hook"] = true
			if int(st["bread"]) == 3:
				say("n1.vani_bread3")
				st["known"]["route_hint"] = true
			Clues.show_at(self, "n1_open")
			Echo.at(self, "n1")
			_talk_targets()
		"talk", "talk_owe":
			Talk.build(self, step)
		"n1_bed":
			_screen()
			_bed_tells(1)
		"m1":
			_screen("清晨")
			say("m1.morning" if int(st["money"]) < med_cost() else "m1.morning.rich")
			_morning_options()
		"m_menu":
			_screen()
			_morning_options()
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
			Echo.at(self, "slope")
		"n2_open":
			_screen("第二夜")
			st["night"] = 2
			say("n2.open")
			Echo.at(self, "n2")
			_n2_ready()
			_n2_past()
		"n2_open2":
			_screen()
			if str(st.get("remedy", "")) in ["yes", "no"]:
				_remedy(str(st["remedy"]) == "yes")
			_n2_after_past()
			Fight.aftercare_slope(self)
			if str(st["debt_pending"]) != "":
				Fight.debt_options(self)
		"n2_fire", "fire_menu":
			_screen()
			_talk_targets()
		"tell":
			_screen()
			_tell_menu()
		"n2_bed":
			_screen()
			_bed_tells(2)
			say("n2.end")
		"m2":
			_screen("渡口，清晨")
			say("m2.soup")
			Echo.at(self, "m2")
			if int(st["money"]) >= 1:
				opt("soup", T.one("opt.soup.yes"))
			else:
				add("m2.broke")
			opt("nosoup", T.one("opt.soup.no"))
		"m2_res":
			_screen()
			_soup()
			_morning_options()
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
			if id == "peddler":
				st["money"] = int(st["money"]) - 1
				_screen()
				say("peddler.say")
				Clues.meet(self, "wall", true)
				st["step"] = "peddler"
				opt("next", "继续")
			else:
				_go("n1_past")
		"peddler":
			_go("n1_past")
		"n1_past":
			st["past"] = id
			_go("n1_fire")
		"n1_fire", "n2_fire", "fire_menu":
			_pick_talk(id)
		"tell":
			_on_tell(id)
		"m_menu":
			_on_morning(id)
		"debt":
			_go("fire_menu")
		"talk", "talk_owe":
			Talk.on(self, step, id)
		"n1_bed":
			_go("m1")
		"m1":
			_on_morning(id)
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
			if id.begins_with("debt:"):
				Fight.debt_choose(self, id.substr(5))
				st["step"] = "debt"
				opt("next", "继续")
			else:
				_go("fire_menu")
		"n2_bed":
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
				_morning_options()
			else:
				_go("ferry")
		"m2_res":
			_on_morning(id)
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


# ---------- 夜里露的表现 ----------

func _bed_tells(night: int) -> void:
	if night == 1:
		Clues.show_at(self, "n1_bed")
	elif str(st["past"]) == "true" and present("kid") and not bool(st["k1_private"]):
		# 你说过真话：小柯趁别人睡下，单独对你说出 K1（不占名额）。
		say("n2.k1")
		learn("K1")
		st["k1_private"] = true


# ---------- 听来的事：说给谁听（不占当晚的名额） ----------

## 清晨的菜单：编号固定，没有的项不显示。
const MED_NUM := {"kid": 3, "monk": 4, "vani": 5, "you": 6}


func _morning_options() -> void:
	if Clues.can_tell(self):
		opt("tell", T.one("opt.tell"), 1)
	var w: String = Clues.recant_target(self)
	if w != "":
		opt("recant", T.one("opt.recant", {"who": w}), 2)
	for p in med_targets():
		opt("med:" + p, T.one("opt.med", {"who": p}), MED_NUM[p])
	opt("next", "继续", 7)


## 金疮药：三个铜子一贴（combat.md 第 6 节是四个，第四轮改），带伤的、倒下过的都补得回来（combat.md 第 6 节）。
static func med_cost() -> int:
	return 3


func med_targets() -> Array:
	if int(st["money"]) < med_cost():
		return []
	return ["kid", "monk", "vani", "you"].filter(func(p): return present(p) and int(st["wound"][p]) > 0)


func _buy_med(who: String) -> void:
	st["money"] = int(st["money"]) - med_cost()
	st["wound"][who] = 0
	if st.has("fell"):
		st["fell"].erase(who)
	st["med"] = st.get("med", []) + [who]
	say("med.buy", {"who": who})


func _on_morning(id: String) -> void:
	var where := str(st["step"])
	if where == "m_menu":
		where = str(st["tell_ctx"].get("from", "m1"))
	if id == "tell":
		st["tell_ctx"] = {"from": where, "item": ""}
		_go("tell")
		return
	if id.begins_with("med:"):
		_screen()
		_buy_med(id.substr(4))
		st["step"] = "m_menu"
		st["tell_ctx"] = {"from": where, "item": ""}
		_morning_options()
		return
	if id == "recant":
		_screen()
		Clues.recant(self)
		st["tell_ctx"] = {"from": where, "item": ""}
		st["step"] = "m_menu"
		_morning_options()
		return
	st["morning_wrong"] = {}
	if where == "m1":
		_go("slope_foot")
	else:
		_go("ferry")


func _tell_menu() -> void:
	var ctx: Dictionary = st["tell_ctx"]
	if str(ctx["item"]) == "":
		prompt("tell.which")
		for it in st["items"]:
			opt("i:" + it, T.one("opt.item." + it))
	else:
		prompt("tell.whom")
		for p in Clues.targets(self):
			opt("p:" + p, T.name_of(p))
	opt("back", T.one("opt.back"))


func _on_tell(id: String) -> void:
	var ctx: Dictionary = st["tell_ctx"]
	var back_to: String = ctx["from"]
	if back_to in ["m1", "m2_res"]:
		back_to = "m_menu"
	if id == "back":
		_go(back_to)
		return
	if id.begins_with("i:"):
		ctx["item"] = id.substr(2)
		_go("tell")
		return
	_screen()
	Clues.tell_item(self, str(ctx["item"]), id.substr(2))
	ctx["item"] = ""
	st["step"] = back_to
	if back_to == "m_menu":
		_morning_options()
	else:
		_talk_targets()


# ---------- 篝火谈话：先选人 ----------

func _talk_targets() -> void:
	if bool(st["night_used"]) and int(st["night"]) == 2:
		# 今晚已经跟瓦妮商量过了，只剩不占名额的事。
		if Clues.can_tell(self):
			opt("tell", T.one("opt.tell"))
		opt("none", T.one("opt.talk.sleep"))
		return
	prompt("n1.who" if int(st["night"]) == 1 else "n2.who")
	for p in PEOPLE:
		if present(p):
			opt("p:" + p, T.one("opt.talk." + p))
	if Clues.can_tell(self):
		opt("tell", T.one("opt.tell"))
	opt("none", T.one("opt.talk.none"))


func _pick_talk(id: String) -> void:
	if id == "tell":
		st["tell_ctx"] = {"from": "fire_menu", "item": ""}
		_go("tell")
		return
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
	st["talked"] = []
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
		opt("next", "继续")


# ---------- 第二夜开场 ----------

func _n2_ready() -> void:
	for p in PEOPLE:
		if not present(p) or not bool(st["resolved"][p]) or bool(st["silent"].get(p, false)):
			continue
		say("n2.ready.other", {"who": p})
		if p == "vani" and seg_of(p) == "留" and present("kid"):
			add("n2.ready.vani_stay_private")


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


func truth_label() -> String:
	return guess_label([holder_of("债"), holder_of("留"), holder_of("别")])


# ---------- 汤摊 ----------

func _soup() -> void:
	say("m2.soup.talk")
	Clues.meet(self, "soup")
