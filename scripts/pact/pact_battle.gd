extends RefCounted
## 一场自动战斗：固定步长推进，无随机，可脱离画面运行与测试。
## 约定由一套通用规则执行（_trigger_pacts / _fire），不为任何一条路写死结果。
## 所有发生过的事都记在 events 里，战后清单、余波对白、画面演出都从这里读。

const Rules := preload("res://scripts/pact/pact_rules.gd")

enum Outcome { ONGOING, WIN, LOSE, TIMEOUT, RETREAT }

var battle_id := ""
var battle_name := ""
var climb_time := 0.0
var tick := 0
var time := 0.0
var units: Array = []
var pacts: Array = []
## 欠账：[{debtor, creditor}]。治疗者不给欠他账的人治伤（修士底线）。
var debts: Array = []
## 开打前就欠着的命债：[{debtor, creditor}]。还欠着的，附言不再重复成立。
var owed_lives: Array = []
var outcome := Outcome.ONGOING
var events: Array = []

var _by_id := {}
var _guards := {}  # subject_id -> {guard, until}
var _pending: Array = []
var _started := false


func add_unit(u) -> void:
	units.append(u)
	_by_id[u.id] = u


func add_pact(p) -> void:
	p.order = pacts.size()
	pacts.append(p)


func unit(unit_id: String):
	return _by_id.get(unit_id)


func allies() -> Array:
	return units.filter(func(u): return u.side == "ally")


func enemies() -> Array:
	return units.filter(func(u): return u.side == "enemy")


## 已经到场的敌人（援兵到场前不算）。
func present_enemies() -> Array:
	return units.filter(func(u): return u.side == "enemy" and u.present)


func is_debtor(debtor_id: String, creditor_id: String) -> bool:
	for d in debts:
		if d["debtor"] == debtor_id and d["creditor"] == creditor_id:
			return true
	return false


func is_over() -> bool:
	return outcome != Outcome.ONGOING


# ---------------------------------------------------------------- 推进

func start() -> void:
	if _started:
		return
	_started = true
	for p in pacts:
		if p.action == "stab":
			var s = unit(p.speaker)
			if s != null and s.alive() and not s.hidden:
				s.hidden = true
				_log({"type": "hide", "subject": s.id})
	for u in allies():
		_emit({"type": "start", "subject": u.id})
	# 开场时已经满足的状态，算作开场触发一次。
	for u in allies():
		_update_thresholds(u, null, 0, [])


func step() -> void:
	if not _started:
		start()
	if is_over():
		return
	tick += 1
	time = tick * Rules.DT
	_process_pending()
	_process_deferred()
	for u in units:
		if not u.present and time >= u.arrive - 0.0001:
			u.present = true
			_log({"type": "arrive", "subject": u.id})
	for u in units:
		if u.alive() and u.present and time >= u.next_act - 0.0001:
			_act(u)
			u.next_act += u.interval
	_expire_guards()
	_check_outcome()


func run_to_end() -> void:
	while not is_over():
		step()


# ---------------------------------------------------------------- 本性行动

func _act(u) -> void:
	if u.side == "enemy":
		var t = _enemy_target(u)
		if t != null:
			_attack(u, t, u.atk, 0, [])
		return
	if u.kind == "healer":
		_healer_act(u)
		return
	if u.hidden or u.guard_until > time:
		return
	if time < climb_time:
		return
	var foe = _weakest(present_enemies().filter(func(e): return e.alive()))
	if foe != null and u.atk > 0:
		var dmg: int = u.atk
		if u.boost:
			dmg = int(round(dmg * Rules.IGNORE_BOOST))
			u.boost = false
		_attack(u, foe, dmg, 0, [])


func _enemy_target(e):
	var visible := allies().filter(func(a): return a.alive() and not a.hidden)
	if visible.is_empty():
		return null
	if e.forced_target_id != "" and e.forced_until > time:
		var f = unit(e.forced_target_id)
		if f != null and visible.has(f):
			return f
	match e.target_rule:
		"front":
			for a in visible:
				if a.row == "front":
					return a
		"strongest":
			return _strongest(visible)
		"back":
			var back := visible.filter(func(a): return a.row == "back")
			if not back.is_empty():
				return _weakest(back)
	return _weakest(visible)


## 生命最多者；同样多时取队伍里靠前的。
func _strongest(list: Array):
	var best = null
	for u in list:
		if best == null or u.hp > best.hp:
			best = u
	return best


## 生命最少者；同样少时取队伍里靠前的。
func _weakest(list: Array):
	var best = null
	for u in list:
		if best == null or u.hp < best.hp:
			best = u
	return best


func _healer_act(h) -> void:
	var wounded := allies().filter(func(a): return a.alive() and a.ratio() < Rules.HEAL_THRESHOLD)
	wounded.sort_custom(func(a, b): return a.ratio() < b.ratio() or (a.ratio() == b.ratio() and units.find(a) < units.find(b)))
	for w in wounded:
		if is_debtor(w.id, h.id):
			_log({"type": "bypass", "subject": h.id, "skipped": w.id})
			continue
		_heal(h, w, 0, [])
		return


# ---------------------------------------------------------------- 攻击与治疗

func _attack(attacker, target, dmg: int, depth: int, origin: Array) -> void:
	if target.side == "ally":
		_emit({"type": "targeted", "subject": target.id, "attacker": attacker.id, "depth": depth, "origin": origin})
	if attacker.down or target.down:
		return
	var actual = target
	var g = _guards.get(target.id)
	if g != null and g["until"] > time - 0.0001:
		var guard = unit(g["guard"])
		if guard != null and guard.alive():
			actual = guard
			_log({"type": "guarded", "subject": guard.id, "protected": target.id, "attacker": attacker.id})
	attacker.last_target_id = actual.id
	_damage(attacker, actual, dmg, depth, origin)


func _damage(attacker, victim, dmg: int, depth: int, origin: Array) -> void:
	if victim.down:
		return
	victim.hp = max(0, victim.hp - dmg)
	_emit({"type": "hit", "subject": victim.id, "attacker": attacker.id, "amount": dmg, "depth": depth, "origin": origin})
	if victim.hp == 0:
		_fall(victim, attacker, depth, origin)
		return
	_update_thresholds(victim, attacker, depth, origin)


func _update_thresholds(u, attacker, depth: int, origin: Array) -> void:
	var r: float = u.ratio()
	var attacker_id: String = attacker.id if attacker != null else ""
	if r < Rules.HURT_RATIO and not u.below_hurt:
		u.below_hurt = true
		u.hurt_seen = true
		_emit({"type": "hurt", "subject": u.id, "attacker": attacker_id, "depth": depth, "origin": origin})
	if r < Rules.NEAR_DEATH_RATIO and not u.below_near:
		u.below_near = true
		u.near_death_seen = true
		_emit({"type": "near_death", "subject": u.id, "attacker": attacker_id, "depth": depth, "origin": origin})


func _fall(victim, attacker, depth: int, origin: Array) -> void:
	victim.down = true
	victim.hidden = false
	_emit({"type": "down", "subject": victim.id, "attacker": attacker.id, "depth": depth, "origin": origin})
	if attacker.side == "ally":
		_emit({"type": "kill", "subject": attacker.id, "victim": victim.id, "depth": depth, "origin": origin})
	# 对象或说话人倒下，相关约定失效。
	for p in pacts:
		if p.voided or (p.subject != victim.id and p.speaker != victim.id):
			continue
		p.voided = true
		_log({"type": "void", "pact": p.id})
		var s = unit(p.speaker)
		if s != null and s.alive() and s.hidden and p.action == "stab" and not _has_live_stab(s.id):
			s.hidden = false
			_log({"type": "reveal", "subject": s.id})


func _has_live_stab(speaker_id: String) -> bool:
	for p in pacts:
		if p.speaker == speaker_id and p.action == "stab" and not p.voided:
			return true
	return false


func _heal(healer, target, depth: int, origin: Array) -> void:
	if target.down or healer.heal <= 0:
		return
	var amount: int = healer.heal
	if healer.boost:
		amount = int(round(amount * Rules.IGNORE_BOOST))
		healer.boost = false
	target.hp = min(target.max_hp, target.hp + amount)
	if target.ratio() >= Rules.HURT_RATIO:
		target.below_hurt = false
	if target.ratio() >= Rules.NEAR_DEATH_RATIO:
		target.below_near = false
	_log({"type": "heal", "subject": target.id, "healer": healer.id, "amount": amount, "depth": depth, "origin": origin})


# ---------------------------------------------------------------- 约定

func _emit(ev: Dictionary) -> void:
	_log(ev)
	if Rules.WHEN_NAMES.has(ev["type"]):
		_trigger_pacts(ev)


func _log(ev: Dictionary) -> void:
	ev["t"] = time
	if not ev.has("depth"):
		ev["depth"] = 0
	events.append(ev)


func _trigger_pacts(ev: Dictionary) -> void:
	var depth: int = ev.get("depth", 0)
	if depth >= Rules.MAX_CHAIN_DEPTH:
		return
	var origin: Array = ev.get("origin", [])
	var matched := []
	for p in pacts:
		if p.voided or p.pending or p.when != ev["type"] or p.subject != ev["subject"]:
			continue
		if p.used or origin.has(p.id):
			continue
		if p.cooldown_until > time + 0.0001:
			# 冷却中：持续状态先记下，冷却结束再看；瞬间的事不补，但记一笔。
			if Rules.PERSISTENT_WHEN.has(p.when):
				p.deferred = ev
			else:
				_log({"type": "cooldown_skip", "pact": p.id, "subject": p.speaker, "for": ev["subject"]})
			continue
		var s = unit(p.speaker)
		if s == null or s.down:
			continue
		matched.append(p)
	matched.sort_custom(func(a, b):
		var pa := Rules.phase_of(a.action)
		var pb := Rules.phase_of(b.action)
		return pa < pb or (pa == pb and a.order < b.order))
	for p in matched:
		var s = unit(p.speaker)
		if s.busy_until > time + 0.0001:
			p.pending = true
			_pending.append({"pact": p, "ev": ev, "deadline": time + Rules.REACT_WAIT})
		else:
			_fire(p, ev)


func _condition_holds(p) -> bool:
	var subj = unit(p.subject)
	if subj == null or subj.down:
		return false
	match p.when:
		"hurt":
			return subj.ratio() < Rules.HURT_RATIO
		"near_death":
			return subj.ratio() < Rules.NEAR_DEATH_RATIO
	return false


func _process_deferred() -> void:
	for p in pacts:
		if p.deferred == null or p.cooldown_until > time + 0.0001:
			continue
		var ev: Dictionary = p.deferred
		p.deferred = null
		var s = unit(p.speaker)
		if p.voided or p.used or s == null or s.down or not _condition_holds(p):
			_log({"type": "lapsed", "pact": p.id, "subject": p.speaker, "for": ev["subject"]})
			continue
		if s.busy_until > time + 0.0001:
			p.pending = true
			_pending.append({"pact": p, "ev": ev, "deadline": time + Rules.REACT_WAIT})
		else:
			_fire(p, ev)


func _process_pending() -> void:
	var keep := []
	for entry in _pending:
		var p = entry["pact"]
		var s = unit(p.speaker)
		if p.voided or s == null or s.down:
			p.pending = false
			continue
		if s.busy_until <= time + 0.0001:
			p.pending = false
			_fire(p, entry["ev"])
		elif time > entry["deadline"] + 0.0001:
			p.pending = false
			_log({"type": "missed", "pact": p.id, "subject": p.speaker, "for": entry["ev"]["subject"]})
		else:
			keep.append(entry)
	_pending = keep


func _resolve_target(p, ev: Dictionary):
	match p.target:
		"subject":
			return unit(ev["subject"])
		"attacker":
			return unit(str(ev.get("attacker", "")))
		_:
			return unit(p.target)


func _fire(p, ev: Dictionary) -> void:
	var s = unit(p.speaker)
	var target = _resolve_target(p, ev)
	# 「不管」不作用在对象身上，对象倒下也照样兑现；其余动作需要对象还在场。
	if target == null or (target.down and p.action != "ignore"):
		_log({"type": "lapsed", "pact": p.id, "subject": p.speaker, "for": ev["subject"]})
		return
	p.fired += 1
	if p.times == "each":
		p.cooldown_until = time + Rules.EACH_COOLDOWN
	else:
		p.used = true
	s.busy_until = time + Rules.REACT_BUSY
	# 兑现一句话要用掉这个人的一手：他自己的下一次出手往后推一整拍。
	if p.action != "ignore":
		s.next_act = maxf(s.next_act, time + s.interval)
	var depth: int = ev.get("depth", 0) + 1
	var origin: Array = (ev.get("origin", []) as Array).duplicate()
	origin.append(p.id)
	_log({"type": "pact", "pact": p.id, "subject": s.id, "for": ev["subject"], "target": target.id,
		"line": p.line, "depth": depth})
	if p.rider == "debt_life" and p.fired == 1 and not _owes_life(ev["subject"], s.id):
		_log({"type": "rider", "pact": p.id, "rider": p.rider, "creditor": s.id, "debtor": ev["subject"]})
	match p.action:
		"guard":
			_guards[target.id] = {"guard": s.id, "until": time + Rules.GUARD_WINDOW}
			s.guard_until = time + Rules.GUARD_WINDOW
		"bandage":
			_heal(s, target, depth, origin)
		"stab":
			_stab(s, target, depth, origin)
		"draw":
			target.forced_target_id = s.id
			target.forced_until = time + Rules.DRAW_WINDOW
		"ignore":
			s.boost = true


func _owes_life(debtor: String, creditor: String) -> bool:
	for r in owed_lives:
		if r["debtor"] == debtor and r["creditor"] == creditor:
			return true
	return false


## 背刺。对象正盯着别人时出手，出手后不暴露（趁乱）。
func _stab(s, target, depth: int, origin: Array) -> void:
	if target.last_target_id == s.id and s.hidden:
		s.hidden = false
		_log({"type": "reveal", "subject": s.id})
	var dmg: int = s.stab
	if s.boost:
		dmg = int(round(dmg * Rules.IGNORE_BOOST))
		s.boost = false
	_damage(s, target, dmg, depth, origin)


func _expire_guards() -> void:
	for k in _guards.keys():
		if _guards[k]["until"] < time - 0.0001:
			_guards.erase(k)


func _check_outcome() -> void:
	var downed := allies().filter(func(a): return a.down).size()
	if enemies().all(func(e): return e.down):
		outcome = Outcome.WIN
	elif allies().all(func(a): return a.down):
		outcome = Outcome.LOSE
	elif downed >= Rules.RETREAT_WHEN_DOWN:
		outcome = Outcome.RETREAT
	elif time >= Rules.MAX_BATTLE_TIME - 0.0001:
		outcome = Outcome.TIMEOUT
	if outcome != Outcome.ONGOING:
		_log({"type": "end", "outcome": outcome})
