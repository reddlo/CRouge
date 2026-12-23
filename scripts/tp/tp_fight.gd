extends RefCounted
## 三场仗（泥沟、石坡、渡口）怎么写成一关一关的戏，以及结尾和这一局的清单。
## 规则全在 tp_rules.gd，这里只把事件写成字。

const R := preload("res://scripts/tp/tp_rules.gd")
const T := preload("res://scripts/tp/tp_text.gd")
const Talk := preload("res://scripts/tp/tp_talk.gd")
const Clues := preload("res://scripts/tp/tp_clues.gd")

const COMPANIONS := ["vani", "monk", "kid"]


# ---------- 泥沟：伏击，没有约定（combat.md 3.1） ----------

static func ditch(g) -> void:
	var st: Dictionary = g.st
	var victims := ["vani", "you", "kid"]
	for i in 3:
		var lines: Array = T.lines("ditch.g%d" % (i + 1))
		var gl := _glance(g, [victims[i]], i)
		if gl != "":
			lines.append(gl)
		lines.append_array(T.lines("ditch.g%d.after" % (i + 1)))
		g.block(lines)
	# 泥沟最后一记最重，当晚包不好；另两个人当晚包好。
	st["wound"] = {"vani": 0, "you": 0, "monk": 0, "kid": 1}


static func _glance(g, exclude: Array, salt: int, wound: Dictionary = {}) -> String:
	var pool: Array = []
	for p in COMPANIONS:
		if p in exclude or not g.present(p) or int(wound.get(p, 0)) >= R.DOWN:
			continue
		pool.append(p)
	if pool.is_empty():
		return ""
	var idx := int(g.st["profile"]["glance"]) + salt
	var who: String = pool[posmod(idx, pool.size())]
	return T.pick("glance." + who, idx)


# ---------- 一关的字 ----------

static func gate_lines(g, ev: Array, head: Array, salt: int, wound: Dictionary = {}) -> Array:
	var st: Dictionary = g.st
	var lines: Array = head.duplicate()
	var target := ""
	var busy: Array = []
	for e in ev:
		if e["type"] == "target":
			target = e["who"]
		if e["type"] == "act":
			busy.append(e["who"])
	for e in ev:
		match str(e["type"]):
			"act":
				var key := "battle.act." + str(e["act"])
				if e["act"] == "block" and e["for"] != target:
					key = "battle.act.catch"
				lines.append(T.one(key, {"who": e["who"], "for": e["for"]}))
				if st["pact_text"].has(e["pact"]):
					lines.append(T.one("battle.replay", {"text": _bare(st["pact_text"][e["pact"]])}))
				if e["act"] == "stab":
					lines.append(T.one("battle.stab_scar" if bool(e.get("kills_scar", false)) else "battle.stab_crew"))
			"cancel":
				lines.append(T.one("battle.cancel"))
			"land":
				var w := int(e["wound"])
				lines.append(T.one("battle.land.%d" % w, {"who": e["who"]}))
	var gl := _glance(g, busy + [target], salt, wound)
	var stopped := ev.any(func(e): return e["type"] == "stopped")
	if gl != "" and not stopped:
		lines.insert(mini(head.size(), lines.size()), gl)
	var speaker_now := ""
	for e in ev:
		if e["type"] == "land":
			st["_last_land_wound"] = int(e["wound"])
		if e["type"] == "land" and bool(e.get("speaker_hit", false)):
			speaker_now = e["who"]
	# 同一关有几笔记忆时，先说「救了」，其次「拿别人顶了」，最后才是「没回头」。
	var best: Dictionary = {}
	var rank := {"saved": 3, "used_other": 2, "missed": 1, "no_turn": 0}
	for e in ev:
		if e["type"] == "memory" and (best.is_empty() or int(rank[e["kind"]]) > int(rank[best["kind"]])):
			best = e
	if not best.is_empty() and speaker_now == "":
		var l := _memory_line(g, best)
		if l != "":
			lines.append(l)
	return lines


static func _bare(line: String) -> String:
	var i := line.find("：")
	return line.substr(i + 1) if i >= 0 else line


static func _memory_line(g, e: Dictionary) -> String:
	var st: Dictionary = g.st
	match str(e["kind"]):
		"saved":
			var of: String = e["of"]
			return T.one("mem.saved." + of)
		"no_turn":
			if str(e["of"]) == "kid" and int(g.st.get("_last_land_wound", 0)) >= R.DOWN:
				return T.one("mem.no_turn.kid_down")
			return T.one("mem.no_turn." + str(e["of"]))
		"used_other":
			return T.one("mem.used_other." + str(e["victim"]), {"by": e["by"], "of": e["of"]})
		"missed":
			return T.one("mem.missed.any", {"who": e["of"]})
	return ""


# ---------- 石坡 ----------

static func _active_pacts(g) -> Array:
	var st: Dictionary = g.st
	var owe_you := Talk.you_owe_monk(g)
	var out: Array = []
	for p in st["pacts"]:
		if bool(p["used"]):
			continue
		if owe_you and p["who"] == "monk" and p["target"] == "you":
			continue
		out.append(p)
	return out


static func slope(g) -> void:
	var st: Dictionary = g.st
	var b := R.new_battle("slope", st["wound"], st["gone"], _active_pacts(g))
	var gates: Array = g.scen()["slope"]
	st["slope_fought"] = true
	for i in gates.size():
		var gate: Dictionary = gates[i].duplicate()
		var ev := R.resolve_gate(b, gate)
		var target := ""
		for e in ev:
			if e["type"] == "target":
				target = e["who"]
		var head := T.lines("battle.target.slope.%d" % (i + 1), {"who": target})
		g.block(gate_lines(g, ev, head, i, b["wound"]))
		_slope_memory(g, ev)
		if R.retreated(b):
			break
	_sync_used(g, b)
	st["slope_battle"] = {"wound": b["wound"], "down": b["down_this_battle"]}
	st["slope_won"] = not R.retreated(b)


static func _sync_used(g, b: Dictionary) -> void:
	for p in g.st["pacts"]:
		for q in b["pacts"]:
			if q["id"] == p["id"]:
				p["used"] = q["used"]


static func _slope_memory(g, ev: Array) -> void:
	var st: Dictionary = g.st
	for e in ev:
		if e["type"] != "memory":
			continue
		match str(e["kind"]):
			"saved":
				st["slope_saves"].append([e["by"], e["of"]])
				if e["of"] == "monk" and e["by"] == "kid" and bool(st["debt"]):
					st["debt"] = false
					st["debt_cleared_by_save"] = true
			"no_turn":
				if e["of"] == "kid":
					st["kid_no_turn"] = true
			"used_other":
				if e["victim"] == "monk":
					st["monk_used_by"] = e["by"]
				if e["victim"] == "vani" or e["victim"] == "you" or e["victim"] == "kid":
					pass


static func slope_after(g) -> void:
	var st: Dictionary = g.st
	var down: Array = st["slope_battle"]["down"]
	g.say("slope.won" if bool(st["slope_won"]) else "slope.retreat")
	if g.present("vani") and int(st["slope_battle"]["wound"]["vani"]) < R.DOWN:
		Clues.show_at(g, "slope")
	if "kid" in down:
		if g.present("vani") and int(st["slope_battle"]["wound"]["vani"]) < R.DOWN:
			g.say("slope.kid_down_carry")
			st["known"]["carry"] = true
		if not bool(st.get("k3_closed", false)):
			g.add("slope.weight_out")
			g.learn("K3")
	if bool(st["slope_won"]):
		# 倒下不等于不在：背回来的人也听得见（world.md 4.3）。背「留」的人只有一点反应，并不想通。
		g.say("slope.woman")
		st["known"]["scar_b"] = true
		Clues.meet(g, "slope")
	_spontaneous(g)


## 自发约定（每人每局一次）：小柯记仇、修士寒心。瓦妮讨真话、讨债在第二夜开场。
static func _spontaneous(g) -> void:
	var st: Dictionary = g.st
	# 刚被瓦妮背回来的小柯，不会转头就记她的仇。
	if bool(st.get("kid_no_turn", false)) and not st["spont"].has("kid") and g.present("kid") and not g.knows("carry"):
		# 石坡之前没人会永久离队，小柯记的总是瓦妮。
		var who := "vani"
		st["spont"]["kid"] = "grudge"
		g.say("spont.kid_grudge")
		Talk.add_pact(g, "spont_kid", {"who": "kid", "target": who, "when": "targeted", "act": "ignore", "times": "once"},
			T.one("spont.kid_grudge"))
		if not who in st["kid_grudge"]:
			st["kid_grudge"].append(who)
	if st.has("monk_used_by") and not st["spont"].has("monk") and g.present("monk"):
		var by: String = st["monk_used_by"]
		st["spont"]["monk"] = "cold"
		g.say("spont.monk_cold", {"who": by})
		Talk.add_pact(g, "spont_monk", {"who": "monk", "target": by, "when": "targeted", "act": "ignore", "times": "always"},
			T.one("spont.monk_cold", {"who": by}))


## 第二夜：石坡之后的包扎（撒谎没补救的你、欠账的小柯不包）。
static func aftercare_slope(g) -> void:
	var st: Dictionary = g.st
	var no_heal: Array = []
	if bool(st["debt"]):
		no_heal.append("kid")
	if Talk.you_owe_monk(g):
		no_heal.append("you")
	var before: Dictionary = st["slope_battle"]["wound"]
	var r := R.aftercare(before, st["falls"], st["gone"], no_heal)
	# 倒下过的人次日带伤，只有金疮药补得回来（combat.md 第 6 节），还账也包不好。
	st["fell"] = st["slope_battle"]["down"].duplicate()
	st["wound"] = r["wound"]
	st["falls"] = r["falls"]
	st["gone"] = r["gone"]
	# 处境 B 的石坡上修士不会被盯上，所以他总站着包扎，小柯也救不到他。
	g.say("slope.heal")
	for p in st["fell"]:
		if g.present(p):
			g.add("slope.heal_fell", {"who": p})
	if "kid" in no_heal and int(before["kid"]) == R.HURT:
		g.add("slope.heal_not_kid")
	if "you" in no_heal and int(before["you"]) == R.HURT:
		g.add("slope.heal_not_you")


## 第二夜开场：瓦妮讨债（她在石坡救过谁、自发还没用掉）。
## 讨的是小柯时，先让玩家看清他要许下什么、明天会怎样，再由玩家决定：由他许、你替他担、占掉今晚去跟她商量。
static func debt_call(g) -> void:
	var st: Dictionary = g.st
	if st["spont"].has("vani") or not g.present("vani"):
		return
	for s in st["slope_saves"]:
		if s[0] != "vani" or not g.present(s[1]):
			continue
		var x: String = s[1]
		st["spont"]["vani"] = "debt"
		if x == "you":
			g.say("n2.debt.you")
			Talk.add_pact(g, "debt_you", {"who": "you", "target": "vani", "when": "targeted", "act": "block", "times": "once"},
				T.one("n2.debt.you"))
			return
		if R.refusal(x, "block", "vani", Talk.refusal_ctx(g)) != "":
			return
		st["debt_pending"] = x
		return


static func debt_options(g) -> void:
	g.say("n2.debt.warn")
	g.add("n2.debt.warn2")
	g.opt("debt:let", T.one("opt.debt.let"))
	g.opt("debt:me", T.one("opt.debt.me"))
	g.opt("debt:talk", T.one("opt.debt.talk"))


static func debt_choose(g, how: String) -> void:
	var st: Dictionary = g.st
	var x: String = st["debt_pending"]
	st["debt_pending"] = ""
	g._screen()
	match how:
		"let":
			g.say("n2.debt.let")
			var d := {"who": x, "target": "vani", "when": "targeted", "act": "block", "times": "once"}
			g.add("pact.ok", {"card": Talk.card_text(d)})
			Talk.add_pact(g, "debt_" + x, d, T.one("n2.debt.let"))
		"me":
			g.say("n2.debt.me")
			var d2 := {"who": "you", "target": "vani", "when": "targeted", "act": "block", "times": "once"}
			g.add("pact.ok", {"card": Talk.card_text(d2)})
			Talk.add_pact(g, "debt_you", d2, T.one("n2.debt.you"))
		"talk":
			g.say("n2.debt.talk")
			st["night_used"] = true


# ---------- 渡口 ----------

static func willing(g, who: String) -> bool:
	var st: Dictionary = g.st
	return bool(st["resolved"][who]) and not bool(st["silent"].get(who, false))


static func ferry_start(g) -> void:
	var st: Dictionary = g.st
	var b := R.new_battle("ferry", st["wound"], st["gone"], _active_pacts(g))
	st["ferry"] = {"battle": b, "gate": 1, "spoken": [], "broken": [], "segs": 0, "follow": [], "weight": false,
		"named_seen": false, "pick": ""}
	g.say("ferry.open")
	var head: Array = T.lines("ferry.you.say")
	head.append_array(T.lines("ferry.tian"))
	if str(st["past"]) == "half":
		head.append_array(T.lines("ferry.tian.half"))
	if bool(st["vouch"]) and g.present("vani"):
		head.append_array(T.lines("ferry.vouch"))
	else:
		head.append_array(T.lines("ferry.novouch"))
	head.append_array(T.lines("ferry.scar.after_you"))
	head.append_array(T.lines("ferry.strike.scar", {"who": "you"}))
	var gate: Dictionary = g.scen()["ferry"][0].duplicate()
	gate["hand"] = "scar"
	gate["speaker"] = "you"
	var ev := R.resolve_gate(b, gate)
	var lines := gate_lines(g, ev, head, 10, b["wound"])
	_after_speech(g, "you", ev, lines)
	g.block(lines)
	# 你开口之后、第一名同伴开口之前，等船的人喊一句（只触动背「别」、还没想通的人）。
	var shout: Array = T.lines("ferry.shout")
	var bie: String = g.holder_of("别")
	if g.present(bie) and not bool(st["resolved"][bie]) and int(b["wound"][bie]) < R.DOWN:
		shout.append_array(T.lines("ferry.shout." + bie))
		st["shout"] = bie
	g.block(shout)
	st["ferry"]["gate"] = 2


static func _after_speech(g, who: String, ev: Array, lines: Array) -> void:
	var st: Dictionary = g.st
	var f: Dictionary = st["ferry"]
	var broke := false
	for e in ev:
		if e["type"] == "land" and e["who"] == who and int(e["wound"]) >= R.DOWN:
			broke = true
	if broke:
		f["broken"].append(who)
		lines.append(T.one("ferry.broken", {"who": who}))
	else:
		f["spoken"].append(who)
		f["segs"] = int(f["segs"]) + 1
		if who != "you":
			lines.append(T.one("ferry.spoken", {"who": who}))
	# 接着他说：在石坡被他救过的人，下一关可以跟着开口。
	f["follow"] = []
	if not broke:
		for s in st["slope_saves"]:
			if s[0] == who and s[1] != "you" and not s[1] in f["follow"]:
				f["follow"].append(s[1])


static func _status_line(g) -> String:
	var b: Dictionary = g.st["ferry"]["battle"]
	var parts: Array = []
	for p in ["you", "vani", "monk", "kid"]:
		if not g.present(p):
			continue
		var w: String = ["完好", "带伤", "倒下"][int(b["wound"][p])]
		parts.append("%s%s" % [T.name_of(p), w])
	return "（%s）" % "，".join(parts)


static func ferry_gate_menu(g) -> void:
	var st: Dictionary = g.st
	var f: Dictionary = st["ferry"]
	var b: Dictionary = f["battle"]
	g.block([_status_line(g)])
	g.prompt("ferry.ask")
	for p in COMPANIONS:
		if not g.present(p) or p in f["spoken"] or p in f["broken"] or int(b["wound"][p]) >= R.DOWN:
			continue
		if willing(g, p) or p in f["follow"]:
			g.opt("s:" + p, T.name_of(p))
	if st["screen"]["options"].is_empty():
		st["screen"]["prompt"] = ""
		g.opt("none", T.one("ferry.none.only"))
	else:
		g.opt("none", T.one("opt.ferry.none"))


static func ferry_gate_run(g) -> void:
	var st: Dictionary = g.st
	var f: Dictionary = st["ferry"]
	var b: Dictionary = f["battle"]
	var n := int(f["gate"])
	var gate: Dictionary = g.scen()["ferry"][n - 1].duplicate()
	var pick: String = f["pick"]
	var head: Array = []
	var speaker := ""
	if pick.begins_with("s:"):
		speaker = pick.substr(2)
		if not willing(g, speaker):
			var saver := ""
			for s in st["slope_saves"]:
				if s[1] == speaker and s[0] in f["spoken"]:
					saver = s[0]
			# 处境 B 里石坡上能被救的只有瓦妮和小柯。
			head.append_array(T.lines("ferry.follow." + speaker, {"by": saver}))
		head.append_array(T.lines("ferry.seg." + g.seg_of(speaker), {"who": speaker}))
		gate["hand"] = "scar"
		gate["speaker"] = speaker
		gate["stop"] = int(f["segs"]) == 3 and "you" in f["spoken"] and not bool(b["scar_dead"])
		if not bool(gate["stop"]) and not bool(b["scar_dead"]):
			head.append_array(T.lines("ferry.after." + g.seg_of(speaker)))
			head.append_array(T.lines("ferry.strike.scar", {"who": speaker}))
	else:
		f["follow"] = []
		if str(gate["hand"]) == "scar" and not bool(b["scar_dead"]):
			head.append_array(T.lines("ferry.strike.named"))
			if not bool(f["named_seen"]):
				f["named_seen"] = true
				if g.present("vani") and st["vani_k1"] == "none":
					head.append_array(T.lines("ferry.named.vani"))
					st["vani_k1_after"] = true
	var ev := R.resolve_gate(b, gate)
	if speaker == "" and str(gate["hand"]) == "crew":
		var t := ""
		for e in ev:
			if e["type"] == "target":
				t = e["who"]
		head.append_array(T.lines("ferry.strike.crew", {"who": t}))
	var lines := gate_lines(g, ev, head, 10 + n, b["wound"])
	for e in ev:
		if e["type"] == "no_strike":
			lines.append(T.one("battle.no_strike"))
		if e["type"] == "stopped":
			lines.append_array(T.lines("ferry.stop", {"who": speaker}))
			f["spoken"].append(speaker)
			f["segs"] = 4
		if e["type"] == "land" and e["who"] == "kid" and str(gate["hand"]) == "scar" and not bool(f["weight"]):
			f["weight"] = true
			lines.append(T.one("ferry.weight"))
	if speaker != "" and int(f["segs"]) < 4:
		_after_speech(g, speaker, ev, lines)
	g.block(lines)
	f["gate"] = n + 1
	_sync_used_ferry(g, b)


static func _sync_used_ferry(g, b: Dictionary) -> void:
	_sync_used(g, b)


static func ferry_done(g) -> bool:
	var st: Dictionary = g.st
	var f: Dictionary = st["ferry"]
	var b: Dictionary = f["battle"]
	var done := false
	if R.retreated(b):
		st["outcome"] = "retreat"
		done = true
	elif int(f["segs"]) >= 4:
		st["outcome"] = "dead" if bool(b["scar_dead"]) else "stop"
		done = true
	elif int(f["gate"]) > 4:
		st["outcome"] = "dead" if bool(b["scar_dead"]) else "held"
		done = true
	if done:
		var r := R.aftercare(b["wound"], st["falls"], st["gone"], [])
		st["falls"] = r["falls"]
		st["newly_gone"] = r["newly_gone"]
		st["gone"] = r["gone"]
		st["ferry_down"] = b["down_this_battle"].duplicate()
		if bool(st.get("vani_k1_after", false)):
			st["vani_k1"] = "other"
	return done


# ---------- 结尾 ----------

static func _spoken(g, who: String) -> bool:
	return who in g.st["ferry"]["spoken"]


static func ending(g) -> void:
	var st: Dictionary = g.st
	var out := str(st["outcome"])
	match out:
		"stop":
			g.say("end.cross")
			var last: String = st["ferry"]["spoken"][-1]
			g.say("end.amang.ask", {"who": last})
			if not st["ferry_down"].is_empty() or not st["gone"].is_empty():
				var fell: Array = st["ferry_down"] + st["gone"]
				g.say("end.scar.leave", {"who": fell[0]})
			elif bool(st["vouch"]):
				g.say("end.scar.return")
			else:
				g.say("end.scar.stay")
			_requests(g, true)
		"held":
			g.say("ferry.held")
			g.say("end.held.far")
			var missing := _missing(g)
			if missing.size() == 1:
				g.add("end.miss." + str(missing[0]))
			else:
				g.add("end.miss.many")
			_requests(g, false)
		"dead":
			var who := "kid" if g.present("kid") else ("vani" if g.present("vani") else "monk")
			var l: Array = T.lines("end.dead")
			l[1] = "%s：说完了。" % T.name_of(who)
			g.block(l)
			g.say("end.dead2")
		"retreat":
			g.say("ferry.retreat")
			g.say("end.nocross")
	for p in st.get("newly_gone", []):
		if p != "you":
			g.say("end.gone." + p)


static func _requests(g, near: bool) -> void:
	var st: Dictionary = g.st
	for p in COMPANIONS:
		if not g.present(p) or not _spoken(g, p):
			continue
		if p == "vani":
			g.say("end.req.vani_long" if g.knows("V3") else "end.req.vani")
		else:
			g.say("end.req." + p)
	if _spoken(g, "you"):
		g.say("end.req.you")
		if bool(st["vouch"]):
			g.add("end.req.you.near" if near else "end.req.you.far")
		else:
			g.add("end.req.you.refused")


static func _missing(g) -> Array:
	var out: Array = []
	if not _spoken(g, "you"):
		out.append("船")
	for p in COMPANIONS:
		if not _spoken(g, p):
			out.append(g.seg_of(p))
	return out


static func summary(g) -> void:
	var st: Dictionary = g.st
	g.say("sum.title")
	var lines: Array = []
	for p in COMPANIONS:
		var seg: String = {"债": "他欠的，不用还了。", "留": "把那孩子留下。", "别": "别让他一个人过河。"}[g.seg_of(p)]
		if _spoken(g, p):
			lines.append(T.one("sum.seg.ok", {"who": p, "seg": seg}))
		else:
			lines.append(T.one("sum.seg.no", {"who": p, "seg": seg, "why": _why(g, p)}))
	g.block(lines)
	var scar := {"stop": "sum.scar.stop", "held": "sum.scar.held", "dead": "sum.scar.dead", "retreat": "sum.scar.retreat"}
	g.say(scar[str(st["outcome"])])
	g.say("sum.memory")
	g.say("sum.end")


static func _why(g, p: String) -> String:
	var st: Dictionary = g.st
	var f: Dictionary = st["ferry"]
	if not g.present(p) or p in st.get("newly_gone", []):
		return T.one("why.gone")
	if p in f["broken"]:
		return T.one("why.broken")
	if int(f["battle"]["wound"][p]) >= R.DOWN:
		return T.one("why.down")
	if bool(st["silent"].get(p, false)):
		return T.one("why.silent")
	if bool(st["resolved"][p]):
		return T.one("why.turn")
	var parts: Array = [T.one("why.unresolved")]
	var item: String = {"债": "wall", "留": "slope", "别": "soup"}[g.seg_of(p)]
	var holder_of_item := ""
	for q in st["wrong_told"]:
		if st["wrong_told"][q] == item:
			holder_of_item = q
	if holder_of_item != "":
		parts.append(T.one("why.item_other", {"who": holder_of_item}))
	elif item in st["items"]:
		parts.append(T.one("why.item_unsaid"))
	elif not item in st["items_used"]:
		parts.append(T.one({"wall": "why.wall", "slope": "why.slope", "soup": "why.soup"}[item]))
	if st["wrong_told"].has(p):
		parts.append(T.one("why.item_wrong", {"who": p}))
	var tried := str(st["tried"].get(p, ""))
	if str(st["tried"].get(p, "")) == "bad":
		parts.append(T.one("why.bad"))
	elif tried == "miss":
		parts.append(T.one("why.miss"))
	if str(st["shout"]) == p:
		parts.append(T.one("why.shout", {"who": p}))
	return "".join(parts)
