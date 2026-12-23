extends RefCounted
## 从一场战斗真实发生的事件里统计数字、生成战后清单和看得见的战斗记录。
## 战后清单与余波对白只从这里取数，不另编。计数一律用「次」。

const PactBattle := preload("res://scripts/pact/pact_battle.gd")

const OUTCOME_NAMES := {
	PactBattle.Outcome.WIN: "胜",
	PactBattle.Outcome.LOSE: "全员倒下",
	PactBattle.Outcome.TIMEOUT: "撤退（拖得太久）",
	PactBattle.Outcome.RETREAT: "撤退（倒下两人）",
	PactBattle.Outcome.ONGOING: "未结束",
}


## 统计成扁平的 facts 字典，供余波条件与对白模板使用。
## 每个我方单位 id 的键：hits_ 挨打次数，taken_ 掉血，swings_ 出手次数，dealt_ 打出，
## heals_ 包扎别人或自己的次数，healed_ 治好的血，pheals_ 按约定包扎的次数，guards_ 替人挡下次数，
## kills_ 放倒人数，hurt_/near_/down_ 是否挂彩、濒死、倒下，got_heal_ 被包扎次数。
static func facts(b) -> Dictionary:
	var f := {"duration": snappedf(b.time, 0.1), "outcome": OUTCOME_NAMES[b.outcome],
		"won": b.outcome == PactBattle.Outcome.WIN, "retreat": b.outcome != PactBattle.Outcome.WIN,
		"bypass": 0, "guarded": 0, "missed": 0, "downs": 0, "enemies": b.enemies().size()}
	for u in b.allies():
		for k in ["hits_", "taken_", "swings_", "dealt_", "heals_", "healed_", "pheals_", "guards_", "kills_", "got_heal_"]:
			f[k + u.id] = 0
		f["hurt_" + u.id] = u.hurt_seen
		f["near_" + u.id] = u.near_death_seen
		f["down_" + u.id] = u.down
		f["present_" + u.id] = true
		if u.down:
			f["downs"] += 1
	for p in b.pacts:
		f["fired_" + p.id] = p.fired
	for ev in b.events:
		match ev["type"]:
			"hit":
				var vic: String = ev["subject"]
				var att: String = ev["attacker"]
				if f.has("hits_" + vic):
					f["hits_" + vic] += 1
					f["taken_" + vic] += int(ev["amount"])
				if f.has("swings_" + att):
					f["swings_" + att] += 1
					f["dealt_" + att] += int(ev["amount"])
			"heal":
				var hl: String = ev["healer"]
				f["heals_" + hl] = int(f.get("heals_" + hl, 0)) + 1
				f["healed_" + hl] = int(f.get("healed_" + hl, 0)) + int(ev["amount"])
				f["got_heal_" + ev["subject"]] = int(f.get("got_heal_" + ev["subject"], 0)) + 1
				if not (ev.get("origin", []) as Array).is_empty():
					f["pheals_" + hl] = int(f.get("pheals_" + hl, 0)) + 1
			"kill":
				f["kills_" + ev["subject"]] = int(f.get("kills_" + ev["subject"], 0)) + 1
			"bypass":
				f["bypass"] += 1
				var bk: String = "bypass_%s_%s" % [ev["subject"], ev["skipped"]]
				f[bk] = int(f.get(bk, 0)) + 1
			"guarded":
				f["guarded"] += 1
				f["guards_" + ev["subject"]] = int(f.get("guards_" + ev["subject"], 0)) + 1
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
		var skips := 0
		var lapsed := 0
		var missed := 0
		for ev in b.events:
			if ev.get("pact", "") != p.id:
				continue
			match ev["type"]:
				"cooldown_skip":
					skips += 1
				"lapsed":
					lapsed += 1
				"missed":
					missed += 1
		var head := "约定 %s「%s」：" % [n[p.speaker], p.line]
		head += "兑现 %d 次" % p.fired if p.fired > 0 else "这一场没有兑现"
		var notes := []
		if skips > 0:
			notes.append("另有 %d 次落在 3 秒限制里" % skips)
		if lapsed > 0:
			notes.append("%d 次等到能兑现时已经用不上" % lapsed)
		if missed > 0:
			notes.append("%d 次人忙着没赶上" % missed)
		if not notes.is_empty():
			head += "（" + "，".join(notes) + "）"
		lines.append(head)
	var bypass_pairs := {}
	for ev in b.events:
		match ev["type"]:
			"bypass":
				var k: String = "%s|%s" % [ev["subject"], ev["skipped"]]
				bypass_pairs[k] = int(bypass_pairs.get(k, 0)) + 1
			"rider":
				lines.append("附言成立：%s欠%s一条命" % [n[ev["debtor"]], n[ev["creditor"]]])
	for k in bypass_pairs:
		var parts: PackedStringArray = k.split("|")
		lines.append("%s的治疗绕过了%s %d 次（底线：%s）" % [n[parts[0]], n[parts[1]], bypass_pairs[k],
			data.bottom_line_text(parts[0], "no_mercy_debtor")])
	for u in b.allies():
		lines.append("%s：%s" % [u.name, unit_summary(u, f)])
	return lines


static func _pact_line(b, pact_id: String) -> String:
	for p in b.pacts:
		if p.id == pact_id:
			return p.line
	return pact_id


static func unit_summary(u, f: Dictionary) -> String:
	var id: String = u.id
	var parts: Array[String] = []
	if f["hits_" + id] > 0:
		parts.append("挨打 %d 次，掉血 %d" % [f["hits_" + id], f["taken_" + id]])
	else:
		parts.append("一下没挨")
	if f["swings_" + id] > 0:
		parts.append("出手 %d 次，打出 %d" % [f["swings_" + id], f["dealt_" + id]])
	if f["heals_" + id] > 0:
		var pact_part := "（其中按约定 %d 次）" % f["pheals_" + id] if f["pheals_" + id] > 0 else ""
		parts.append("包扎 %d 次%s，治好 %d" % [f["heals_" + id], pact_part, f["healed_" + id]])
	if f["guards_" + id] > 0:
		parts.append("替人挡下 %d 次" % f["guards_" + id])
	if f["kills_" + id] > 0:
		parts.append("放倒 %d 人" % f["kills_" + id])
	if u.down:
		parts.append("倒下")
	elif u.near_death_seen:
		parts.append("濒死过")
	elif u.hurt_seen:
		parts.append("挂过彩")
	return "，".join(parts)


static func _is_ally(b, uid: String) -> bool:
	var u = b.unit(uid)
	return u != null and u.side == "ally"


## 玩家在画面上看得见的一条战斗记录；不值得单列的返回空串。不含具体伤害数字。
static func format_event(ev: Dictionary, b, n: Dictionary) -> String:
	var t := "[%5.1f秒] " % ev["t"]
	match ev["type"]:
		"hit":
			if _is_ally(b, ev["subject"]):
				return t + "%s 打中 %s" % [n[ev["attacker"]], n[ev["subject"]]]
			if int(ev.get("depth", 0)) > 0:
				return t + "%s 出手，打中 %s" % [n[ev["attacker"]], n[ev["subject"]]]
		"hurt":
			if _is_ally(b, ev["subject"]):
				return t + "%s 挂彩了" % n[ev["subject"]]
		"near_death":
			if _is_ally(b, ev["subject"]):
				return t + "%s 快不行了" % n[ev["subject"]]
		"down":
			return t + "%s 被 %s 打倒" % [n[ev["subject"]], n[ev["attacker"]]]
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
		"arrive":
			return t + "%s 赶到了" % n[ev["subject"]]
		"pact":
			return t + "【约定】%s：「%s」" % [n[ev["subject"]], ev["line"]]
		"rider":
			return t + "【附言成立】%s 欠 %s 一条命" % [n[ev["debtor"]], n[ev["creditor"]]]
		"missed":
			return t + "%s 忙着，没赶上兑现「%s」" % [n[ev["subject"]], _pact_line(b, ev["pact"])]
		"lapsed":
			return t + "%s 要兑现「%s」时，已经用不上了" % [n[ev["subject"]], _pact_line(b, ev["pact"])]
		"end":
			return t + "战斗结束：%s" % OUTCOME_NAMES[ev["outcome"]]
	return ""
