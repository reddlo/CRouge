extends RefCounted
## 同伴拒绝提议的判定：底线、说过的话、格数、钱。底线的文字在 party.json，判定逻辑在这里，按 id 对应。
## 篝火边的每个提议（立约、撤约、行为、还钱）都先过这里；不通过就当场拒绝。

const Rules := preload("res://scripts/pact/pact_rules.gd")

const HELPFUL := ["bandage", "guard", "draw"]


## proposal：{"pact": Pact[, "pay_debt": true]}、{"revoke": Pact} 或 {"deed": "return_stolen"/"rearguard", "by": 同伴 id}
## debts：当前（含本次提议里打算还掉之后）的欠账列表。
## ctx：{lied: 你在驿站替人圆过谎, money, debt_price, held: [Pact], spontaneous: [约定 id]}
## 返回 {"who": 谁拒绝, "line": 底线 id 或 full/poor/said[, "pact": 说过的那句]}；没问题返回空字典。
static func check(proposal: Dictionary, companions: Array, debts: Array, held_counts: Dictionary = {}, ctx: Dictionary = {}) -> Dictionary:
	if proposal.has("revoke"):
		var r = proposal["revoke"]
		# 说出口的自发约定，守「不说谎」底线的人不收回。
		if ctx.get("spontaneous", []).has(r.id) and _has_line(companions, r.speaker, "no_lie"):
			return {"who": r.speaker, "line": "no_lie"}
		return {}
	if proposal.get("pay_debt", false):
		if ctx.get("lied", false):
			return {"who": "monk", "line": "no_lie"}
		if int(ctx.get("money", 0)) < int(ctx.get("debt_price", 0)):
			return {"who": "hero", "line": "poor"}
	for c in companions:
		for b in c.get("bottom_lines", []):
			if _violates(b["id"], c["id"], proposal, debts):
				return {"who": c["id"], "line": b["id"]}
	if proposal.has("pact"):
		var p = proposal["pact"]
		# 说过「不管某人」，就不再答应帮那个人。
		for h in ctx.get("held", []):
			if h.speaker == p.speaker and h.action == "ignore" and HELPFUL.has(p.action) and _beneficiary(p) == h.subject:
				return {"who": p.speaker, "line": "said", "pact": h.id}
		if int(held_counts.get(p.speaker, 0)) >= Rules.MAX_PACTS_PER_COMPANION:
			return {"who": p.speaker, "line": "full"}
	return {}


static func _beneficiary(p) -> String:
	return p.subject if p.target == "subject" or p.target == "attacker" else p.target


static func _has_line(companions: Array, cid: String, line_id: String) -> bool:
	for c in companions:
		if c["id"] == cid:
			for b in c.get("bottom_lines", []):
				if b["id"] == line_id:
					return true
	return false


static func _violates(line_id: String, cid: String, proposal: Dictionary, debts: Array) -> bool:
	if proposal.has("pact"):
		var p = proposal["pact"]
		if p.speaker != cid:
			return false
		match line_id:
			"no_mercy_debtor":
				var tgt: String = p.subject if p.target == "subject" else p.target
				return p.action == "bandage" and _owes(debts, tgt, cid)
			"no_free_guard":
				return p.action == "guard" and p.rider != "debt_life"
		return false
	if proposal.get("by", "") != cid:
		return false
	match line_id:
		"no_return_stolen":
			return proposal.get("deed", "") == "return_stolen"
		"no_abandon":
			return proposal.get("deed", "") == "rearguard"
		"no_lie":
			return proposal.get("deed", "") == "cover_lie"
	return false


static func _owes(debts: Array, debtor: String, creditor: String) -> bool:
	for d in debts:
		if d["debtor"] == debtor and d["creditor"] == creditor:
			return true
	return false
