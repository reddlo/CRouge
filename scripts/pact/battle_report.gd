extends RefCounted
## 从一场战斗真实发生的事件里统计数字、生成战后清单和看得见的战斗记录。
## 战后清单与余波对白只从这里取数，不另编。

const PactBattle := preload("res://scripts/pact/pact_battle.gd")

const OUTCOME_NAMES := {
	PactBattle.Outcome.WIN: "胜",
	PactBattle.Outcome.LOSE: "败",
	PactBattle.Outcome.TIMEOUT: "撤退（超时）",
	PactBattle.Outcome.ONGOING: "未结束",
}


## 统计成扁平的 facts 字典，供余波条件与对白模板使用。
static func facts(b) -> Dictionary:
	var f := {"duration": snappedf(b.time, 0.1), "outcome": OUTCOME_NAMES[b.outcome], "won": b.outcome == PactBattle.Outcome.WIN,
		"bypass": 0, "guarded": 0, "missed": 0}
	for u in b.allies():
		f["hits_" + u.id] = 0
		f["hurt_" + u.id] = u.hurt_seen
		f["near_" + u.id] = u.near_death_seen
		f["down_" + u.id] = u.down
		f["kills_" + u.id] = 0
	for p in b.pacts:
		f["fired_" + p.id] = p.fired
	for ev in b.events:
		match ev["type"]:
			"hit":
				var key: String = "hits_" + ev["subject"]
				if f.has(key):
					f[key] += 1
			"kill":
				f["kills_" + ev["subject"]] = int(f.get("kills_" + ev["subject"], 0)) + 1
			"bypass":
				f["bypass"] += 1
				var bk: String = "bypass_%s_%s" % [ev["subject"], ev["skipped"]]
				f[bk] = int(f.get(bk, 0)) + 1
			"guarded":
				f["guarded"] += 1
				var gk: String = "guarded_%s" % ev["subject"]
				f[gk] = int(f.get(gk, 0)) + 1
			"missed":
				f["missed"] += 1
	return f


## 战后清单：一行一条。
static func report_lines(b, data) -> Array[String]:
	var n: Dictionary = data.names
	var f := facts(b)
	var lines: Array[String] = []
	lines.append("结果：%s，用时 %.1f 秒" % [f["outcome"], f["duration"]])
	for p in b.pacts:
		if p.fired > 0:
			lines.append("约定兑现：%s「%s」 ×%d" % [n[p.speaker], p.line, p.fired])
		elif not p.voided:
			lines.append("约定没有触发：%s「%s」" % [n[p.speaker], p.line])
	var bypass_pairs := {}
	var guard_pairs := {}
	for ev in b.events:
		match ev["type"]:
			"bypass":
				var k: String = "%s|%s" % [ev["subject"], ev["skipped"]]
				bypass_pairs[k] = int(bypass_pairs.get(k, 0)) + 1
			"guarded":
				var g: String = "%s|%s" % [ev["subject"], ev["protected"]]
				guard_pairs[g] = int(guard_pairs.get(g, 0)) + 1
			"rider":
				lines.append("附言成立：%s欠%s一条命" % [n[ev["debtor"]], n[ev["creditor"]]])
			"missed":
				lines.append("没赶上：%s没能兑现「%s」" % [n[ev["subject"]], _pact_line(b, ev["pact"])])
	for k in guard_pairs:
		var parts: PackedStringArray = k.split("|")
		lines.append("%s替%s挡下 ×%d" % [n[parts[0]], n[parts[1]], guard_pairs[k]])
	for k in bypass_pairs:
		var parts: PackedStringArray = k.split("|")
		lines.append("%s的治疗绕过了%s ×%d（底线：%s）" % [n[parts[0]], n[parts[1]], bypass_pairs[k],
			data.bottom_line_text(parts[0], "no_mercy_debtor")])
	for u in b.allies():
		lines.append("%s：%s" % [u.name, _unit_summary(u, f)])
	return lines


static func _pact_line(b, pact_id: String) -> String:
	for p in b.pacts:
		if p.id == pact_id:
			return p.line
	return pact_id


static func _unit_summary(u, f: Dictionary) -> String:
	var hits: int = f["hits_" + u.id]
	var parts: Array[String] = []
	parts.append("挨打 %d 次" % hits if hits > 0 else "一下没挨")
	if u.down:
		parts.append("倒下")
	elif u.near_death_seen:
		parts.append("濒死过")
	elif u.hurt_seen:
		parts.append("挂过彩")
	if f.get("kills_" + u.id, 0) > 0:
		parts.append("放倒 %d 人" % f["kills_" + u.id])
	return "，".join(parts)


## 玩家在画面上看得见的一条战斗记录；不值得单列的返回空串。不含具体伤害数字。
static func _is_ally(b, uid: String) -> bool:
	var u = b.unit(uid)
	return u != null and u.side == "ally"


static func format_event(ev: Dictionary, b, n: Dictionary) -> String:
	var t := "[%5.1f秒] " % ev["t"]
	match ev["type"]:
		"hit":
			var victim = b.unit(ev["subject"])
			if victim != null and victim.side == "ally":
				return t + "%s 打中 %s" % [n[ev["attacker"]], n[ev["subject"]]]
			if int(ev.get("depth", 0)) > 0:
				return t + "%s 出手，打中 %s" % [n[ev["attacker"]], n[ev["subject"]]]
		"hurt":
			if _is_ally(b, ev["subject"]):
				return t + "%s 挂彩了" % n[ev["subject"]]
		"near_death":
			if _is_ally(b, ev["subject"]):
				return t + "%s 濒死！" % n[ev["subject"]]
		"down":
			return t + "%s 倒下" % n[ev["subject"]]
		"heal":
			if ev["healer"] == ev["subject"]:
				return t + "%s 给自己包扎" % n[ev["healer"]]
			return t + "%s 给 %s 包扎" % [n[ev["healer"]], n[ev["subject"]]]
		"bypass":
			return t + "%s 的治疗绕过了 %s" % [n[ev["subject"]], n[ev["skipped"]]]
		"guarded":
			return t + "%s 替 %s 挡下一击" % [n[ev["subject"]], n[ev["protected"]]]
		"hide":
			return t + "%s 一矮身，藏了起来" % n[ev["subject"]]
		"reveal":
			return t + "%s 现身了" % n[ev["subject"]]
		"pact":
			return t + "【约定】%s：「%s」" % [n[ev["subject"]], ev["line"]]
		"rider":
			return t + "【附言成立】%s 欠 %s 一条命" % [n[ev["debtor"]], n[ev["creditor"]]]
		"missed":
			return t + "%s 没赶上" % n[ev["subject"]]
		"end":
			return t + "战斗结束：%s" % OUTCOME_NAMES[ev["outcome"]]
	return ""
