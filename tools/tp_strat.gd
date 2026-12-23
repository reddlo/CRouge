extends RefCounted
## 按「一套打法」走一局的自动玩家（tp_bots.gd 用）。
## 分法：belief 是心里认定的分法（推断对时就是这一局的分法）。听来的事说给心里认定的人；
## 他那件事拿不到时，夜里先劝他。其余全照 pol：
##   inn 驿站三选一、road 面包那场、past 第一夜怎么交代旧事、peddler 要不要问货郎、
##   n1 / n2 两夜各请谁答应哪一句（约定 id，"pay" 是替小柯还账，"" 是谁也不找）、
##   med1 / med2 清晨有钱就买金疮药、soup 渡口那碗汤、debt 讨债时怎么办、order 渡口开口的先后。

const G := preload("res://scripts/tp/tp_game.gd")
const Clues := preload("res://scripts/tp/tp_clues.gd")
const Talk := preload("res://scripts/tp/tp_talk.gd")

const SEG_KEY := {"债": "debt", "留": "stay", "别": "go"}
const ITEM_SEG := {"wall": "债", "slope": "留", "soup": "别"}
const SEG_ITEM := {"债": "wall", "留": "slope", "别": "soup"}
const BASE := {"inn": "wall", "road": "1", "past": "true", "peddler": true, "n1": "vani_block_kid", "n2": "", "pay": true,
	"med1": false, "med2": false, "soup": true, "debt": "me", "order": "unhurt"}

var belief := 0
var pol: Dictionary = BASE.duplicate()
## 应变：在这些关口先把几种走法各试一遍（只看到口信、伤、钱这些摆在明面上的东西）。
var adapt := false
var tries := 0


static func clone(g):
	var c = G.new()
	c.st = g.st.duplicate(true)
	return c


## 走到 stop_step（或结尾）为止。
func run(g, stop_step := "") -> void:
	var guard := 0
	while not bool(g.st["over"]) and guard < 400:
		if stop_step != "" and str(g.st["step"]) == stop_step:
			return
		if adapt:
			_maybe_rethink(g)
		var opts: Array = g.current()["options"]
		g.choose_at(_index(opts, decide(g)))
		guard += 1


static func _index(opts: Array, want: Array) -> int:
	for w in want:
		for i in opts.size():
			if str(opts[i]["id"]) == str(w):
				return i + 1
	return opts.size()


func _holder(seg: String) -> String:
	for p in Clues.SPLITS[belief]:
		if Clues.SPLITS[belief][p] == seg:
			return p
	return ""


func _pending_item(g) -> String:
	for it in g.st["items"]:
		if _holder(ITEM_SEG[it]) in Clues.targets(g):
			return it
	return ""


## 心里认为还得劝的人：他那件事已经不在手里、也不会再来，他也还没想通、没听岔。
func needs_persuade(g) -> String:
	var st: Dictionary = g.st
	for p in ["vani", "monk", "kid"]:
		if not g.present(p) or bool(st["resolved"][p]) or bool(st["deepened"].get(p, false)) or bool(st["silent"].get(p, false)):
			continue
		var item: String = SEG_ITEM[Clues.SPLITS[belief][p]]
		if item in st["items"]:
			continue
		if item == "soup" and not "soup" in st["items_used"] and bool(pol["soup"]):
			continue
		if item == "slope" and int(st["night"]) == 1:
			continue
		if item == "wall" and int(st["night"]) == 1 and bool(pol["peddler"]) and not "wall" in st["items_used"] \
				and str(st["step"]) in ["inn", "inn_res", "road", "road_res", "ditch", "ditch_after"]:
			continue
		return p
	return ""


func _night_plan(g) -> String:
	return str(pol["n1"]) if int(g.st["night"]) == 1 else str(pol["n2"])


## 走台词用：第二夜劝小柯去跟瓦妮认（占那一件事）。
func _want_confess(g) -> bool:
	var st: Dictionary = g.st
	return bool(pol.get("confess", false)) and g.present("kid") and g.present("vani") \
		and bool(st["k1_private"]) and str(st["vani_k1"]) == "none" and not bool(st["talk"].get("acted", false))


## 走台词用：第一夜先问小柯泥沟那条路（问话不占那一件事）。
func _want_ask(g) -> bool:
	var st: Dictionary = g.st
	return bool(pol.get("askk1", false)) and int(st["night"]) == 1 and g.present("kid") \
		and not bool(st.get("route_asked", false)) and not g.knows("K1")


## 走台词用：第一个清晨故意把一件事说错人，再当场改口。
func _misleading(g) -> bool:
	var st: Dictionary = g.st
	if not bool(pol.get("mislead", false)) or bool(st.get("recanted", false)):
		return false
	var step := str(st["step"])
	var from := str(st["tell_ctx"].get("from", "")) if step in ["m_menu", "tell"] else step
	if from != "m1" or not st.get("morning_wrong", {}).is_empty():
		return false
	return step == "tell" or (not st["items"].is_empty() and Clues.can_tell(g))


## 第二夜替小柯还账（不占那一件事）。
func _want_pay(g) -> bool:
	var st: Dictionary = g.st
	return bool(pol.get("pay", false)) and int(st["night"]) == 2 and g.present("monk") and bool(st["debt"]) \
		and int(st["bread"]) != 2 and int(st["money"]) >= 2 and not bool(st["silent"].get("monk", false))


func _plan_ok(g, plan: String) -> bool:
	if plan == "" or not g.scen()["pacts"].has(plan):
		return false
	if plan in g.st["talk"].get("refused", []):
		return false
	for p in g.st["pacts"]:
		if p["id"] == plan:
			return false
	return Talk._pact_offerable(g, plan)


func _plan_who(g, plan: String) -> String:
	if plan == "":
		return ""
	if plan == "pay":
		return "monk"
	return str(g.scen()["pacts"][plan]["who"])


func decide(g) -> Array:
	var st: Dictionary = g.st
	var step := str(st["step"])
	match step:
		"inn":
			return [pol["inn"]]
		"road":
			return [pol["road"]]
		"ditch_after":
			return ["peddler", "next"] if bool(pol["peddler"]) else ["next"]
		"n1_past":
			return [pol["past"]]
		"n1_fire", "fire_menu", "n2_fire":
			# 走「说错再改口」时，第一夜先把手里的事留到清晨。
			var hold: bool = bool(pol.get("mislead", false)) and int(st["night"]) == 1 and not bool(st.get("recanted", false))
			if _pending_item(g) != "" and not hold:
				return ["tell"]
			var need := needs_persuade(g)
			if need != "" and not need in st.get("talked", []):
				return ["p:" + need]
			if _want_pay(g) and not "monk" in st.get("talked", []):
				return ["p:monk"]
			if (_want_confess(g) or _want_ask(g)) and not "kid" in st.get("talked", []):
				return ["p:kid"]
			var plan := _night_plan(g)
			if not _plan_ok(g, plan) or _plan_who(g, plan) in st.get("talked", []):
				return ["none"]
			return ["p:" + _plan_who(g, plan), "none"]
		"tell":
			var ctx: Dictionary = st["tell_ctx"]
			if _misleading(g):
				if str(ctx["item"]) == "":
					return ["i:" + str(st["items"][0]), "back"]
				var right := _holder(ITEM_SEG[ctx["item"]])
				var wrong: Array = Clues.targets(g).filter(func(p): return p != right)
				return ["p:" + str(wrong[0]) if not wrong.is_empty() else "back", "back"]
			if str(ctx["item"]) == "":
				return ["i:" + _pending_item(g), "back"]
			return ["p:" + _holder(ITEM_SEG[ctx["item"]]), "back"]
		"m1", "m_menu", "m2_res":
			if bool(pol.get("mislead", false)) and Clues.recant_target(g) != "":
				return ["recant", "next"]
			if _misleading(g):
				return ["tell", "next"]
			if _pending_item(g) != "":
				return ["tell", "next"]
			var morning2 := step == "m2_res" or (step == "m_menu" and str(st["tell_ctx"].get("from", "")) != "m1")
			if bool(pol["med2"] if morning2 else pol["med1"]):
				for p in _med_order(g):
					return ["med:" + p, "next"]
			return ["next"]
		"m2":
			if "soup" in st["items"] or "soup" in st["items_used"] or not bool(pol["soup"]):
				return ["nosoup", "soup"]
			return ["soup"]
		"talk":
			return _talk(g)
		"talk_owe":
			return ["owe_you"]
		"n2_open":
			return ["yes", "next"] if bool(pol.get("remedy", true)) else ["no", "next"]
		"n2_open2":
			if str(st["debt_pending"]) != "":
				return ["debt:" + str(pol["debt"]), "debt:me"]
			return ["next"]
		"ferry_gate":
			return _speaker(g)
	return ["next"]


## 买药先给最要紧的：倒下过的，其次带伤的。
func _med_order(g) -> Array:
	var t: Array = g.med_targets()
	var fell: Array = g.st.get("fell", [])
	var a: Array = t.filter(func(p): return p in fell)
	return a + t.filter(func(p): return not p in fell)


func _talk(g) -> Array:
	var st: Dictionary = g.st
	var talk: Dictionary = st["talk"]
	var who := str(talk.get("who", ""))
	var mode := str(talk.get("mode", "top"))
	if who == "":
		return ["end"]
	if needs_persuade(g) == who:
		var key: String = SEG_KEY[Clues.SPLITS[belief][who]]
		match mode:
			"top":
				return ["m:persuade", "end"]
			"persuade":
				return ["topic:" + key, "back"]
			"persuade_how":
				return ["say:%s.good" % key, "back"]
		return ["back", "end"]
	if who == "kid" and _want_ask(g):
		match mode:
			"top":
				return ["m:ask", "end"]
			"ask":
				return ["q:kid.route", "back"]
		return ["back", "end"]
	if who == "kid" and _want_confess(g):
		match mode:
			"top":
				return ["m:other", "end"]
			"other":
				return ["confess", "back"]
		return ["back", "end"]
	if who == "monk" and _want_pay(g):
		match mode:
			"top":
				return ["m:other", "end"]
			"other":
				return ["pay", "back"]
		return ["back", "end"]
	var plan := _night_plan(g)
	if not _plan_ok(g, plan) or _plan_who(g, plan) != who or bool(talk.get("acted", false)):
		return ["back", "end"] if mode != "top" else ["end"]
	var d: Dictionary = g.scen()["pacts"][plan]
	match mode:
		"top":
			return ["m:pact", "end"]
		"pact":
			if plan in Talk.SPECIAL[who]:
				return ["m:pact_special", "back"]
			return ["pt:" + str(d["target"]), "back"]
		"pact_act", "pact_special":
			return ["pact:" + plan, "m:pact"]
	return ["back", "end"]


func _speaker(g) -> Array:
	var b: Dictionary = g.st["ferry"]["battle"]
	var opts: Array = g.current()["options"]
	var ids: Array = []
	for o in opts:
		if str(o["id"]).begins_with("s:"):
			ids.append(str(o["id"]))
	if pol["order"] is Array:
		var out: Array = []
		for p in pol["order"]:
			if "s:" + p in ids:
				out.append("s:" + p)
		return out + ["none"]
	var fine: Array = ids.filter(func(i): return int(b["wound"][i.substr(2)]) == 0)
	var hurt: Array = ids.filter(func(i): return int(b["wound"][i.substr(2)]) != 0)
	if str(pol["order"]) == "you_last":
		fine = fine.filter(func(i): return i != "s:you") + fine.filter(func(i): return i == "s:you")
	return fine + hurt + ["none"]


# ---------- 应变 ----------

## 每一夜开始、每个清晨、渡口每一关，先在副本上把几种做法各走一遍，挑结果最好的。
## 两句口信第一夜之前都到了，推演一直看到结尾。
func _maybe_rethink(g) -> void:
	var st: Dictionary = g.st
	var step := str(st["step"])
	var key := "%s:%d" % [step, int(st["night"])]
	if step == "ferry_gate":
		key += ":%d" % int(st["ferry"].get("segs", 0)) + ":" + str(st["ferry"].get("gate", 0))
	if st.has("_thought") and key in st["_thought"]:
		return
	if not step in ["n1_fire", "m1", "n2_open", "m2", "ferry_gate"]:
		return
	if not st.has("_thought"):
		st["_thought"] = []
	st["_thought"].append(key)
	match step:
		"n1_fire":
			_choose(g, _variants(g, ["n1", "med1"]), _variants(g, ["n2", "order_lite"]))
		"m1":
			_choose(g, _variants(g, ["med1", "n2", "order", "debt"]))
		"n2_open":
			_choose(g, _variants(g, ["n2", "debt", "pay", "order"]))
		"m2":
			_choose(g, _variants(g, ["soup", "med2"]))
		"ferry_gate":
			_choose_speaker(g)


func _variants(g, keys: Array) -> Array:
	var out: Array = [{}]
	for k in keys:
		var vals: Array = values_of(g, k)
		var nxt: Array = []
		for o in out:
			for v in vals:
				var o2: Dictionary = o.duplicate()
				o2["order" if k == "order_lite" else k] = v
				nxt.append(o2)
		out = nxt
	return out


## 某一项能取哪些值（约定只列这一局还有人在、说得出口的）。
static func values_of(g, k: String) -> Array:
	match k:
		"inn":
			return ["wall", "room", "porter"]
		"road":
			return ["1", "2", "3"]
		"past":
			return ["true", "half", "lie"]
		"peddler", "med1", "med2", "soup", "pay":
			return [true, false]
		"debt":
			return ["me", "let", "talk"]
		"order_lite":
			return ["unhurt", ["kid", "vani", "monk"], ["vani", "monk", "kid"]]
		"order":
			return ["unhurt", ["kid", "monk", "vani"], ["kid", "vani", "monk"], ["monk", "kid", "vani"],
				["monk", "vani", "kid"], ["vani", "kid", "monk"], ["vani", "monk", "kid"]]
		"n1", "n2":
			var out: Array = [""]
			for id in g.scen()["pacts"]:
				var d: Dictionary = g.scen()["pacts"][id]
				if not (g.present(str(d["who"])) and g.present(str(d["target"]))):
					continue
				if k == "n1" and int(d.get("night", 1)) > 1:
					continue
				if k == "n2" and int(g.st["night"]) == 2 and not Talk._pact_offerable(g, id):
					continue
				out.append(id)
			return out
	return []


## 每种做法 v 各推一遍到结尾；给了 inner，就再把 inner 里的后手各配一遍，取最好的那个当 v 的分。
func _choose(g, variants: Array, inner: Array = [{}]) -> void:
	var best := -1e9
	var best_v: Dictionary = {}
	var keep: Dictionary = pol.duplicate()
	for v in variants:
		var s := -1e9
		for w in inner:
			var c = clone(g)
			c.st["nolog"] = true
			var sub = new()
			sub.belief = belief
			sub.pol = keep.duplicate()
			if not v.has("order"):
				sub.pol["order"] = "unhurt"
			for k in w:
				sub.pol[k] = w[k]
			for k in v:
				sub.pol[k] = v[k]
			sub.run(c, "")
			tries += 1
			s = maxf(s, score_end(c))
		if s > best:
			best = s
			best_v = v
	for k in best_v:
		pol[k] = best_v[k]


func _choose_speaker(g) -> void:
	var best := -1e9
	var best_id := ""
	for o in g.current()["options"]:
		var c = clone(g)
		c.st["nolog"] = true
		c.choose_id(str(o["id"]))
		var sub = new()
		sub.belief = belief
		sub.pol = pol.duplicate()
		sub.pol["order"] = "unhurt"
		sub.run(c, "")
		tries += 1
		var s := score_end(c)
		if s > best:
			best = s
			best_id = str(o["id"])
	pol["_gate_pick"] = best_id
	# 这一关就按试出来的那个人开口；下一关再试。
	var ids: Array = [best_id]
	pol["order"] = [best_id.substr(2)] if best_id.begins_with("s:") else []
	if best_id == "none":
		pol["order"] = []
	var _unused := ids


static func score_slope(g) -> float:
	var st: Dictionary = g.st
	var s := 0.0
	if bool(st.get("slope_won", false)):
		s += 1000
	var w: Dictionary = st.get("wound", {})
	for p in st["falls"]:
		s -= 200 * int(st["falls"][p])
		s -= 20 * int(w.get(p, 0))
	s -= 300 * st["gone"].size()
	s += int(st["money"])
	return s


## 石坡那一仗的结果（推演走完以后看）。
static func score_slope_of(g) -> float:
	var st: Dictionary = g.st
	var s := 0.0
	if bool(st.get("slope_won", false)):
		s += 300
	for p in st.get("slope_battle", {}).get("down", []):
		s -= 100
	return s


static func score_end(g) -> float:
	var st: Dictionary = g.st
	var segs := int(st["ferry"].get("segs", 0))
	var full := segs >= 4
	var nobody: bool = st["gone"].is_empty() and str(st["outcome"]) != "dead"
	var falls := 0
	for p in st["falls"]:
		falls += int(st["falls"][p])
	var s := segs * 100.0
	if full and nobody:
		s += 5000
	if nobody:
		s += 500
	s -= falls * 50
	return s


## 这一局的结果：full 说齐、nobody 没人离队也没人死、nofall 没人倒下过。
static func result(g) -> Dictionary:
	var st: Dictionary = g.st
	var full: bool = int(st["ferry"].get("segs", 0)) >= 4
	var nobody: bool = st["gone"].is_empty() and str(st["outcome"]) != "dead"
	var falls := 0
	for p in st["falls"]:
		falls += int(st["falls"][p])
	return {"full": full, "nobody": nobody, "both": full and nobody, "nofall": full and nobody and falls == 0}
