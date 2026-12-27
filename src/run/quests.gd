class_name RunQuests
## 托付：先读剧情线的 data/story/quests/<id>.json，没有就读 data/run/quests.json。
## 统一成 {n, id, name, from, to, days, dent, switch{}, accept[], carry[], deliver[], expire[], on_deliver[], on_expire[], pair[], clue[]}。

static var _cache: Dictionary = {}


static func all() -> Dictionary:
	if _cache.is_empty():
		_cache = _load()
	return _cache


static func _load() -> Dictionary:
	var out := {}
	var dir := DirAccess.open("res://data/story/quests/")
	if dir != null:
		for f in dir.get_files():
			if str(f).ends_with(".json"):
				var q: Variant = RunData.read_json("res://data/story/quests/" + str(f), {})
				if q is Dictionary and q.has("no"):
					out[int(q["no"])] = _norm(q)
	if out.is_empty():
		for n in RunData.get_all()["quests"]:
			out[int(n)] = _norm(RunData.get_all()["quests"][n])
	return out


static func _norm(q: Dictionary) -> Dictionary:
	var out := q.duplicate(true)
	out["n"] = int(q.get("no", q.get("n", 0)))
	var sw: Variant = q.get("switch", {})
	if sw is Array:
		var d := {}
		for x in sw:
			d[str(x["key"])] = x["v"]
		out["switch"] = d
	for k in ["accept", "carry", "deliver", "expire", "on_deliver", "on_expire", "pair", "clue"]:
		if not out.has(k):
			out[k] = []
	return out


## 给了 state 时，收件人、强化写成「$old.quest_to」「$old.quest_dent」的（「没送完的一件」）按存档那一局填成真值。
static func by_n(n: int, state: Dictionary = {}) -> Dictionary:
	return _old(all().get(n, {}), state)


static func by_id(id: String, state: Dictionary = {}) -> Dictionary:
	for n in all():
		if str(all()[n].get("id", "")) == id:
			return _old(all()[n], state)
	var other := str(_alias().get(id, ""))
	if other != "":
		for n in all():
			if str(all()[n].get("id", "")) == other:
				return _old(all()[n], state)
	return {}


static func _old(q: Dictionary, state: Dictionary) -> Dictionary:
	if state.is_empty() or q.is_empty():
		return q
	if not str(q.get("to", "")).begins_with("$old.") and not str(q.get("dent", "")).begins_with("$old."):
		return q
	var out := q.duplicate()
	for k in ["to", "dent"]:
		var v := str(q.get(k, ""))
		if v.begins_with("$old."):
			var got: Variant = RunWords._old_value(state, v.trim_prefix("$old."))
			out[k] = str(got) if got != null else ""
	return out


static var _alias_cache: Dictionary = {}


## 剧情和功能系统的托付编号对照（data/story/quest_ids.json），两个方向都记。
static func _alias() -> Dictionary:
	if _alias_cache.is_empty() and FileAccess.file_exists("res://data/story/quest_ids.json"):
		var d: Variant = RunData.read_json("res://data/story/quest_ids.json", {})
		for r in (d.get("rows", []) if d is Dictionary else []):
			_alias_cache[str(r["story_id"])] = str(r["systems_id"])
			_alias_cache[str(r["systems_id"])] = str(r["story_id"])
		_alias_cache["_"] = ""
	return _alias_cache


## 交给功能系统用的编号：它那份表里有剧情编号就用剧情的，没有就换成它自己的。
static func sys_id(id: String) -> String:
	if SysData.db().get("quests", {}).has(id):
		return id
	return str(_alias().get(id, id))


## 编号或拼音都认。
## state 给了时 $old.quest_to 这类按往局记录填好（审查四 6）。
static func resolve(v: Variant, state: Dictionary = {}) -> Dictionary:
	if v is int or v is float:
		return by_n(int(v), state)
	var s := str(v)
	if s.is_valid_int():
		return by_n(int(s), state)
	return by_id(s, state)


static func same(qid: String, v: Variant) -> bool:
	var want := str(resolve(v).get("id", ""))
	return want == qid or str(_alias().get(qid, "")) == want


static func held(state: Dictionary, v: Variant) -> bool:
	var id := str(resolve(v).get("id", ""))
	for r in state["quests"]:
		if str(r["id"]) == id:
			return true
	return false


## 托付在肚里时的战斗开关；捎着会变沉：每上架压一晚 belly 加 quest_belly_per_night。翻倍的（quest_double）按两倍算。
static func switches(qid: String, nights: int, double: bool = false) -> Dictionary:
	var q := by_id(qid)
	var out: Dictionary = (q.get("switch", {}) as Dictionary).duplicate()
	if double:
		for k in out:
			if out[k] is int:
				out[k] = int(out[k]) * 2
	out["belly"] = int(out.get("belly", 0)) + nights * int(RunEconomy.e("quest_belly_per_night"))
	return out
