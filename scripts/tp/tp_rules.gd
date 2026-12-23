extends RefCounted
## 文字版原型的战斗规则，照 docs/design/combat.md。只有纯函数，不含对白和流程。
## 一场战斗用一个 Dictionary 表示（见 new_battle），可以直接存成 JSON。

## 身子从壮到弱（combat.md 3.3）。
const ORDER: Array = ["vani", "you", "monk", "kid"]
const OK := 0
const HURT := 1
const DOWN := 2
## 修士一场仗里能包几回（combat.md 写的是一回；第四轮改成两回，见 report-tp4）。
const HEAL_PER_BATTLE := 2


## 新开一场。wound 是开场伤势；gone 是已经永久离队的人。
static func new_battle(kind: String, wound: Dictionary, gone: Array, pacts: Array) -> Dictionary:
	return {
		"kind": kind,
		"wound": wound.duplicate(),
		"gone": gone.duplicate(),
		"pacts": pacts.duplicate(true),
		"heal_left": HEAL_PER_BATTLE,
		"last_actors": [],
		"gate_no": 0,
		"scar_dead": false,
		"down_this_battle": [],
	}


static func standing(b: Dictionary, exclude: Array = []) -> Array:
	var out: Array = []
	for p in ORDER:
		if p in b["gone"] or p in exclude:
			continue
		if int(b["wound"][p]) < DOWN:
			out.append(p)
	return out


## 带伤的优先；一样时挑身子最单薄的。
static func weakest(b: Dictionary, pool: Array) -> String:
	var best := ""
	for p in pool:
		if best == "":
			best = p
			continue
		var wp := int(b["wound"][p])
		var wb := int(b["wound"][best])
		if wp > wb or (wp == wb and ORDER.find(p) > ORDER.find(best)):
			best = p
	return best


## 没伤的优先；一样时挑最壮的。
static func strongest(b: Dictionary, pool: Array) -> String:
	var best := ""
	for p in pool:
		if best == "":
			best = p
			continue
		var wp := int(b["wound"][p])
		var wb := int(b["wound"][best])
		if wp < wb or (wp == wb and ORDER.find(p) < ORDER.find(best)):
			best = p
	return best


## 口信规则 → 这一记冲谁来（combat.md 3.3）。rule 形如 weak、strong、healer、bold、shy、named:kid。
static func pick_target(b: Dictionary, rule: String, exclude: Array = []) -> String:
	var pool := standing(b, exclude)
	if pool.is_empty():
		return ""
	match rule:
		"weak":
			return weakest(b, pool)
		"strong":
			return strongest(b, pool)
		"healer":
			return "monk" if "monk" in pool else weakest(b, pool)
		"bold":
			var actors: Array = b["last_actors"]
			if not actors.is_empty() and actors[-1] in pool:
				return actors[-1]
			return strongest(b, pool)
		"shy":
			var actors2: Array = b["last_actors"]
			if actors2.is_empty():
				return weakest(b, pool)
			var shy: Array = pool.filter(func(p): return not p in actors2)
			return weakest(b, shy) if not shy.is_empty() else weakest(b, pool)
	if rule.begins_with("named:"):
		var who := rule.substr(6)
		return who if who in pool else weakest(b, pool)
	return weakest(b, pool)


## 一句约定。when：targeted（他被盯上）、hit（他挨了）、acted（他动手了）。
## act：block 挡、pull 拉、heal 包、stab 捅、ignore 不管。times：once 下回、always 往后。
static func make_pact(id: String, who: String, target: String, when: String, act: String, times: String, order: int) -> Dictionary:
	return {"id": id, "who": who, "target": target, "when": when, "act": act, "times": times,
		"used": false, "order": order}


static func _sorted_pacts(b: Dictionary) -> Array:
	var list: Array = b["pacts"].duplicate()
	list.sort_custom(func(a, c): return int(a["order"]) < int(c["order"]))
	return list


## 这一关，who 还能不能为 target 动手。busy 是这一关已经动过手或正在开口的人。
static func can_act(b: Dictionary, p: Dictionary, busy: Array) -> bool:
	var who: String = p["who"]
	if bool(p["used"]):
		return false
	if not who in standing(b) or who in busy:
		return false
	for q in b["pacts"]:
		if q["act"] == "ignore" and q["who"] == who and q["target"] == p["target"] and not bool(q["used"]):
			return false
	if p["act"] == "heal":
		if who != "monk" or int(b["heal_left"]) <= 0 or p["target"] == "monk":
			return false
	return true


## 结一关。gate：{rule, hand（scar 疤脸亲手 / crew 手下 / archer 弓手）, speaker（可空）, stop（这一段说完疤脸停手）}。
## 返回事件列表，flow 拿去写成文字；b 会被就地更新。
static func resolve_gate(b: Dictionary, gate: Dictionary) -> Array:
	var ev: Array = []
	b["gate_no"] = int(b["gate_no"]) + 1
	var speaker: String = gate.get("speaker", "")
	var hand: String = gate.get("hand", "crew")
	var busy: Array = []
	if speaker != "":
		busy.append(speaker)
	if hand == "scar" and bool(b["scar_dead"]):
		ev.append({"type": "no_strike", "speaker": speaker})
		b["last_actors"] = []
		return ev
	var target := speaker if speaker != "" and bool(gate.get("aim_speaker", true)) else pick_target(b, gate["rule"])
	if target == "":
		return ev
	ev.append({"type": "target", "who": target, "hand": hand})
	if bool(gate.get("stop", false)):
		ev.append({"type": "stopped", "who": target})
		b["last_actors"] = []
		return ev
	var actors: Array = []
	var victim := target
	var cancelled := false
	var protected_by := ""
	for p in _sorted_pacts(b):
		if p["when"] != "targeted" or p["target"] != target or not (p["act"] in ["block", "pull"]):
			continue
		var live := _find(b, p["id"])
		if not can_act(b, live, busy):
			continue
		if live["act"] == "block":
			victim = live["who"]
			protected_by = live["who"]
			_use(live)
			busy.append(live["who"])
			actors.append(live["who"])
			ev.append({"type": "act", "who": live["who"], "pact": live["id"], "act": "block", "for": target})
			ev.append({"type": "memory", "kind": "saved", "by": live["who"], "of": target})
			break
		# 拉：同一条规则落到下一个人身上。
		var next := pick_target(b, gate["rule"], [target])
		if live["who"] == "monk" and next != "monk":
			continue
		_use(live)
		busy.append(live["who"])
		actors.append(live["who"])
		ev.append({"type": "act", "who": live["who"], "pact": live["id"], "act": "pull", "for": target, "next": next})
		if next == "":
			cancelled = true
			break
		var catcher := _blocker_for(b, next, busy)
		if not catcher.is_empty():
			_use(catcher)
			busy.append(catcher["who"])
			actors.append(catcher["who"])
			ev.append({"type": "act", "who": catcher["who"], "pact": catcher["id"], "act": "block", "for": next})
			ev.append({"type": "memory", "kind": "saved", "by": live["who"], "of": target})
			ev.append({"type": "memory", "kind": "saved", "by": catcher["who"], "of": next})
			cancelled = true
		else:
			victim = next
			ev.append({"type": "memory", "kind": "used_other", "by": live["who"], "of": target, "victim": next})
		break
	if cancelled:
		ev.append({"type": "cancel"})
	else:
		if protected_by == "" and victim == target and not _any_pull(ev):
			ev.append({"type": "memory", "kind": _no_help_kind(b, target, busy), "of": target})
		b["wound"][victim] = mini(int(b["wound"][victim]) + 1, DOWN)
		ev.append({"type": "land", "who": victim, "wound": int(b["wound"][victim]), "speaker_hit": victim == speaker})
		if int(b["wound"][victim]) == DOWN:
			b["down_this_battle"].append(victim)
		# 他挨了：包、捅。
		for p in _sorted_pacts(b):
			if p["when"] != "hit" or p["target"] != victim:
				continue
			var live2 := _find(b, p["id"])
			if not can_act(b, live2, busy):
				continue
			if live2["act"] == "heal":
				if int(b["wound"][victim]) != HURT:
					continue
				b["wound"][victim] = OK
				b["heal_left"] = int(b["heal_left"]) - 1
				_use(live2)
				busy.append(live2["who"])
				actors.append(live2["who"])
				ev.append({"type": "act", "who": live2["who"], "pact": live2["id"], "act": "heal", "for": victim})
				ev.append({"type": "memory", "kind": "saved", "by": live2["who"], "of": victim})
			elif live2["act"] == "stab":
				_stab(b, live2, hand, busy, actors, ev)
	# 他被盯上就捅（不救人，挨的人照挨）。
	for p in _sorted_pacts(b):
		if p["when"] == "targeted" and p["act"] == "stab" and p["target"] == target:
			var live3 := _find(b, p["id"])
			if can_act(b, live3, busy):
				_stab(b, live3, hand, busy, actors, ev)
	# 他动手了：话接话。
	var acted_now := actors.duplicate()
	for p in _sorted_pacts(b):
		if p["when"] != "acted" or not (p["target"] in acted_now):
			continue
		var live4 := _find(b, p["id"])
		if not can_act(b, live4, busy):
			continue
		if live4["act"] == "stab":
			_stab(b, live4, hand, busy, actors, ev)
	b["last_actors"] = actors
	return ev


## 渡口的一关：照口信打（第四轮改的，combat.md 7.1 原来是「谁开口就冲谁」）。
## 口信里的「出头的」就是这一关开口的人；最后一段出口，这一关的狠招不落下来。
static func ferry_resolve(b: Dictionary, gate: Dictionary) -> Array:
	var sp: String = gate.get("speaker", "")
	if sp == "":
		return resolve_gate(b, gate)
	var g2 := gate.duplicate()
	g2["aim_speaker"] = bool(gate.get("stop", false))
	if str(g2["rule"]) == "bold":
		g2["rule"] = "named:" + sp
	return resolve_gate(b, g2)


static func _stab(b: Dictionary, p: Dictionary, hand: String, busy: Array, actors: Array, ev: Array) -> void:
	_use(p)
	busy.append(p["who"])
	actors.append(p["who"])
	var kills := hand == "scar" and not bool(b["scar_dead"])
	if kills:
		b["scar_dead"] = true
	ev.append({"type": "act", "who": p["who"], "pact": p["id"], "act": "stab", "for": p["target"], "kills_scar": kills})


static func _blocker_for(b: Dictionary, who: String, busy: Array) -> Dictionary:
	for p in _sorted_pacts(b):
		if p["when"] == "targeted" and p["target"] == who and p["act"] == "block":
			var live := _find(b, p["id"])
			if can_act(b, live, busy):
				return live
	return {}


static func _any_pull(ev: Array) -> bool:
	for e in ev:
		if e["type"] == "act" and e["act"] == "pull":
			return true
	return false


## 没人护：答应过却没做到是「没赶上」，没答应过是「没回头」。
static func _no_help_kind(b: Dictionary, target: String, _busy: Array) -> String:
	for p in b["pacts"]:
		if p["target"] == target and p["when"] == "targeted" and p["act"] in ["block", "pull"]:
			return "missed"
	return "no_turn"


static func _find(b: Dictionary, id: String) -> Dictionary:
	for p in b["pacts"]:
		if p["id"] == id:
			return p
	return {}


static func _use(p: Dictionary) -> void:
	if p["times"] == "once":
		p["used"] = true


## 这一场倒下了几个人；两个就得撤。
static func retreated(b: Dictionary) -> bool:
	return b["down_this_battle"].size() >= 2


## 战后：倒下的记一次，第二次永久离队；修士给没倒下、不欠账的人包好，包括他自己（combat.md 第 6 节）。
## no_heal：这一晚包不好的人（泥沟最后一记、欠账的、撒谎没补救的）。
static func aftercare(wound: Dictionary, falls: Dictionary, gone: Array, no_heal: Array) -> Dictionary:
	var w := wound.duplicate()
	var f := falls.duplicate()
	var g := gone.duplicate()
	var newly_gone: Array = []
	for p in ORDER:
		if p in g:
			continue
		if int(w[p]) == DOWN:
			f[p] = int(f[p]) + 1
			w[p] = HURT
			if int(f[p]) >= 2:
				g.append(p)
				newly_gone.append(p)
	var monk_up: bool = not ("monk" in g) and int(wound["monk"]) < DOWN
	if monk_up:
		for p in ORDER:
			if p in g or p in no_heal:
				continue
			if int(wound[p]) == HURT:
				w[p] = OK
	return {"wound": w, "falls": f, "gone": g, "newly_gone": newly_gone}


## 篝火边谈约定时，同伴肯不肯（底线归人物小传，这里照 combat.md 4.2 判定）。返回拒绝的原因，肯就返回空串。
## ctx：monk_debtors 欠修士账的人；vani_k1 瓦妮怎么知道 K1（none / self 小柯自己认的 / other 别人揭穿的）；
## kid_grudge 没回头看过小柯、还没救过他一回的人；ignore 自发说过「不管」的 [谁, 对谁]。
static func refusal(who: String, act: String, target: String, ctx: Dictionary) -> String:
	if act == "rear":
		return "kid_rear" if who == "kid" else ""
	match who:
		"vani":
			if target == "kid" and act in ["block", "pull"]:
				if ctx.get("vani_k1", "none") == "other":
					return "vani_sold"
				if ctx.get("vani_k1", "none") == "self" and act == "block":
					return "vani_sold_self"
		"monk":
			if act in ["block", "pull", "heal"] and target in ctx.get("monk_debtors", []):
				return "monk_debt"
			if act == "pull":
				return "monk_pull"
		"kid":
			if act in ["block", "pull"] and target in ctx.get("kid_grudge", []):
				return "kid_grudge"
	for pair in ctx.get("ignore", []):
		if pair[0] == who and pair[1] == target and act in ["block", "pull", "heal"]:
			return "ignore"
	return ""
