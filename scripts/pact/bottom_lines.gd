extends RefCounted
## 同伴底线的判定规则。底线的文字在 party.json，判定逻辑在这里，按 id 对应。
## 篝火边的每个提议（约定或行为）都先过这里；触犯底线就当场拒绝。

const Rules := preload("res://scripts/pact/pact_rules.gd")


## proposal：{"pact": Pact 对象} 或 {"deed": "return_stolen"/"rearguard", "by": 同伴 id}
## debts：当前（含本次提议里打算还掉之后）的欠账列表。
## 返回 {"who": 同伴 id, "line": 底线 id}；没触犯返回空字典。
static func check(proposal: Dictionary, companions: Array, debts: Array, held_counts: Dictionary = {}) -> Dictionary:
	for c in companions:
		for b in c.get("bottom_lines", []):
			if _violates(b["id"], c["id"], proposal, debts):
				return {"who": c["id"], "line": b["id"]}
	if proposal.has("pact"):
		var p = proposal["pact"]
		if int(held_counts.get(p.speaker, 0)) >= Rules.MAX_PACTS_PER_COMPANION:
			return {"who": p.speaker, "line": "full"}
	return {}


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
