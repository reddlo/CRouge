class_name RunHistory
## 往局记下的东西（06 第 5.1 节），给场面 when.history 查。开局时从 meta 抄一份进状态的 hist。

## when.history 认得的键（契约七第六节）。取值都是 [比法, 数] 这样的数组，这里不查。
const HISTORY_SPEC := {"runs": null, "dianzi_n": null, "fengkou_n": null, "places": null, "old_handles": null,
	"held_quests": null, "flaws_carried": null, "fengkou_layers": null, "daodao_knots": null, "endings": null, "last_ending": null}
const ENDING_KEYS := {"先住下": "settle", "动了一下": "moved", "本户": "household", "今晚我来": "tonight", "平": "flat"}


static func snapshot(meta: Dictionary) -> Dictionary:
	var ends: Array = []
	var knots := 0
	for e in meta.get("endings", []):
		ends.append(ENDING_KEYS.get(str(e), str(e)))
		if str(e) != "先住下":
			knots += 1
	var runs := int(meta.get("runs", 0))
	# 垫子的数：上一局最后报到几，这一局第一天就是几加一；老存档没记的照旧按局数推
	var dn: int = int(meta["dianzi_last"]) + 1 if meta.has("dianzi_last") else 2006 + runs * 8
	return {"runs": runs, "dianzi_n": dn, "fengkou_n": 2007 + runs * 8, "places": meta.get("places", {}),
		"old_handles": meta.get("past", []).size(), "held_quests": meta.get("held_quests", []),
		"flaws_carried": meta.get("flaws_carried", []), "fengkou_layers": 6 - meta.get("ending5", []).size(),
		"daodao_knots": mini(6, knots), "endings": ends, "last_ending": str(ends[-1]) if not ends.is_empty() else "",
		"seen_last": meta.get("seen_last", {}).duplicate(), "last_shelf": meta.get("last_shelf", []).duplicate(true),
		"seen_n": meta.get("seen_n", {}).duplicate(), "picks": meta.get("picks", {}).duplicate(),
		"report": meta.get("report", {}).duplicate(), "handle_nights": int(meta.get("handle_nights", 0))}


static func ok(state: Dictionary, hist: Dictionary) -> bool:
	var h: Dictionary = state.get("hist", {})
	for k in hist:
		if not HISTORY_SPEC.has(str(k)):
			push_error("场面条件 history 里有不认得的键：%s" % k)
			return false
		var cond: Variant = hist[k]
		var have: Variant = h.get(k, 0)
		if cond is Array and cond.size() == 2:
			if not _cmp(have, str(cond[0]), cond[1]):
				return false
		elif have != cond:
			return false
	return true


static func _cmp(have: Variant, op: String, v: Variant) -> bool:
	if op == "is":
		return str(have) == str(v)
	if op == "has":
		return have is Array and have.has(v)
	var n: int = have.size() if have is Array else int(have)
	match op:
		">=":
			return n >= int(v)
		"<=":
			return n <= int(v)
		">":
			return n > int(v)
		"<":
			return n < int(v)
		"==":
			return n == int(v)
	return false
