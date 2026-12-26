class_name RunVerbs
## 场面、托付、招呼的后果动词（data/story/verbs.json）加契约四的 away、debt。
## 写手只能用这张表；不认识的动词当场报错。$x 指 bind 里绑好的物品。

const KNOWN := ["money", "gain_item", "lose_item", "quest_in", "quest_give", "take_out", "nest", "tier_up", "dent",
	"flaw_off", "off_tonight", "switch", "lock_inner", "arch", "foe", "flag", "unflag", "person", "stall", "step",
	"help", "place", "fam_open", "say", "quest_double", "gain_part", "away", "debt",
	"bench", "flag_ever", "nails", "high", "plank", "wild", "heal_quest", "fam5", "deliver"]


static func ref(bind: Dictionary, r: Variant) -> int:
	var key := str(r).trim_prefix("$")
	return int(bind.get(key, 0))


static func is_inner(bind: Dictionary, r: Variant) -> bool:
	return bool(bind.get(str(r).trim_prefix("$") + ".inner", false))


static func item_of(state: Dictionary, bind: Dictionary, r: Variant) -> Dictionary:
	return RunShelf.get_item(state, ref(bind, r))


static func empty_bellies(state: Dictionary) -> Array:
	var out: Array = []
	for where in ["shelf", "bag"]:
		for h in state[where]:
			if RunScenesData.belly_kind(h) == "空":
				out.append(int(h["uid"]))
	return out


## 选项做不做得了：返回缺什么，空串是能做。
static func need_why(state: Dictionary, ch: Dictionary) -> String:
	for n in ch.get("need", []):
		var k := str(n.keys()[0])
		var v: Variant = n[k]
		var why := _need_one(state, k, v)
		if why != "":
			return why
	for v in ch.get("now", []):
		if v.has("debt") and state.get("debt") is Dictionary:
			return "已经欠着一笔"
		if v.has("quest_in") and _into_pick(v["quest_in"]) and empty_bellies(state).is_empty():
			return "没有空着的肚子"
	return ""


static func _need_one(state: Dictionary, k: String, v: Variant) -> String:
	match k:
		"money":
			return "块不够" if int(state["money"]) < int(v) else ""
		"free_cell":
			return "没有空格" if RunShelf.free_cells_total(state) < int(v) else ""
		"belly_empty", "empty_belly":
			return "没有空着的肚子" if empty_bellies(state).size() < maxi(1, int(v)) else ""
		"has":
			for h in state["shelf"]:
				if RunScenesData.match_item(state, h, v):
					return ""
			return "架上没有合适的"
		"here":
			return "" if RunPeople.available(state, str(v)) else "%s不在" % v
		"arch_free":
			return "拱上占着" if state["flags"].has("你.拱.占着") else ""
		"flag":
			return "" if state["flags"].has(str(v)) else "还不行"
		"no_flag":
			return "已经办过了" if state["flags"].has(str(v)) else ""
	return ""


static func _into_pick(v: Variant) -> bool:
	return not v is Dictionary or str(v.get("into", "pick")) == "pick"


static func apply(state: Dictionary, v: Dictionary, bind: Dictionary) -> void:
	var k := str(v.keys()[0])
	var x: Variant = v[k]
	if not KNOWN.has(k):
		push_error("动词不认识：%s" % k)
		state["notes"].append("（数据里有不认识的动词 %s，跳过）" % k)
		return
	if _apply_item(state, k, x, bind):
		return
	if _apply_world(state, k, x, bind):
		return
	_apply_misc(state, k, x, bind)


## 动物品的。
static func _apply_item(state: Dictionary, k: String, x: Variant, bind: Dictionary) -> bool:
	match k:
		"gain_item":
			RunGain.gain(state, x if x is Dictionary else {})
		"lose_item":
			if is_inner(bind, x):
				item_of(state, bind, x)["inner"] = null
			else:
				RunShelf.take(state, ref(bind, x))
		"quest_in":
			var q := RunQuests.resolve(x.get("quest") if x is Dictionary else x)
			if _into_pick(x):
				state["now"]["after"].append({"do": "quest_in", "quest": int(q.get("n", 0))})
			else:
				quest_in(state, ref(bind, x["into"]), int(q.get("n", 0)))
		"quest_give":
			var q2 := RunQuests.resolve(x)
			for r in state["quests"]:
				if str(r["id"]) == str(q2.get("id", "")):
					deliver(state, int(r["uid"]))
					break
		"take_out":
			RunShelf.take_out(state, ref(bind, x))
		"nest":
			RunShelf.nest(state, ref(bind, x["uid"]), ref(bind, x["into"]), true)
		"tier_up":
			var h := item_of(state, bind, x)
			if not h.is_empty():
				h["tier"] = mini(3, int(h["tier"]) + 1)
		"dent":
			RunShelf.add_dent(item_of(state, bind, x["who"]), str(x.get("dent", x.get("id", ""))))
		"flaw_off":
			_flaw_off(state, bind, x)
		"off_tonight", "bench":
			var h2 := item_of(state, bind, x)
			if not h2.is_empty():
				h2["bench"] = true
		"lock_inner":
			var h3 := item_of(state, bind, x)
			if not h3.is_empty():
				h3["inner_locked"] = true
		"quest_double":
			var h4 := item_of(state, bind, x)
			if not h4.is_empty():
				h4["quest_double"] = true
		"away":
			RunAway.send(state, item_of(state, bind, x["item"]), int(x.get("days", 1)), x.get("back", {}))
		_:
			return false
	return true


static func _flaw_off(state: Dictionary, bind: Dictionary, x: Dictionary) -> void:
	var h := item_of(state, bind, x["who"])
	if h.is_empty():
		return
	h["flaw_off"] = true
	var flaw := str(RunData.item(str(h["id"])).get("flaw", "?"))
	var to := str(x.get("to", "arch"))
	if to == "arch":
		state["flags"]["你.拱.毛病"] = flaw
		state["flags"]["你.拱.占着"] = true
	else:
		RunPeople.ensure(state, to)["flaw"] = flaw


## 动人、动摊子、动今晚。
static func _apply_world(state: Dictionary, k: String, x: Variant, bind: Dictionary) -> bool:
	match k:
		"switch":
			var who: Variant = x.get("who", "me")
			if str(who).begins_with("$"):
				who = ref(bind, who)
			state["switches"].append({"who": who, "key": str(x["key"]), "v": x["v"], "span": str(x.get("span", "tonight")), "day": int(state["day"])})
		"arch":
			_arch(state, str(x))
		"foe":
			RunFoes.override(state, str(x))
		"person":
			RunPeople.set_state(state, str(x["who"]), str(x["key"]), x.get("v", true), int(x.get("days", 0)))
		"stall":
			var days := int(x.get("days", 0))
			state["stalls"].append({"who": str(x["who"]), "mod": str(x["mod"]), "v": int(x.get("v", 1)),
				"until": int(state["day"]) + days - 1 if days > 0 else 99, "used": 0})
		"step":
			state["skip_next"] = true
		"help":
			state["helps"][str(x)] = int(state["helps"].get(str(x), 0)) + 1
			state["last_help"] = str(x)
		"place":
			state["meta_delta"]["places"].append({"where": str(x["where"]), "d": int(x["d"])})
		"fam_open":
			var fam := str(x["fam"])
			if fam.begins_with("$"):
				fam = str(RunData.item(str(item_of(state, bind, fam).get("id", ""))).get("fam", ""))
			state["meta_delta"]["fam_open"].append({"fam": fam, "runs": int(x.get("runs", 1))})
		"debt":
			RunAway.borrow(state, int(x["money"]), int(x["repay"]), int(x["days"]))
		_:
			return false
	return true


static func _arch(state: Dictionary, how: String) -> void:
	var day := int(state["day"])
	match how:
		"prop":
			state["switches"].append({"who": "all", "key": "call_ticks", "v": 11, "span": "tonight", "day": day})
		"prop_lean":
			state["switches"].append({"who": "me", "key": "arms", "v": [2, 3, 4], "span": "tonight", "day": day})
			state["switches"].append({"who": "foe", "key": "arms", "v": [1, 1, 2], "span": "tonight", "day": day})
		"carry":
			state["flags"]["你.拱.能捎"] = true


static func _apply_misc(state: Dictionary, k: String, x: Variant, bind: Dictionary) -> void:
	match k:
		"money":
			state["money"] = maxi(0, int(state["money"]) + int(x))
			if int(x) < 0:
				state["spent"] = int(state.get("spent", 0)) - int(x)
		"flag":
			state["flags"][str(x)] = true
		"unflag":
			state["flags"].erase(str(x))
		"flag_ever":
			state["flags"][str(x)] = true
			state["meta_delta"]["flags"].append(str(x))
		"say":
			state["says"].append({"who": str(x.get("who", "")), "text": RunEvents.fill(state, str(x.get("text", "")), bind)})
		"gain_part":
			state["loose_parts"].append({"slot": str(x.get("slot", "mouth")), "from": str(x.get("from", "倒倒"))})
			state["notes"].append("背囊里多了一件散装的%s（换件系统到了才能装）" % {"mouth": "口", "bottom": "底", "lining": "衬"}.get(str(x.get("slot", "")), "零件"))
		"nails":
			state["nails"] = int(state.get("nails", 0)) + int(x)
		"high":
			state["high"] = maxi(0, int(state["high"]) + int(x))
		"plank":
			state["now"]["after"].append({"do": "plank"})
		"wild":
			state["now"]["after"].append({"do": "wild"})
		"heal_quest":
			for where in ["shelf", "bag"]:
				for h in state[where]:
					h["quest_dead"] = false
		"fam5":
			state["fam5"] = str(x)
		"deliver":
			deliver(state, int(x))


## 把一件托付放进 uid 的肚里。
static func quest_in(state: Dictionary, uid: int, qn: int) -> String:
	var h := RunShelf.get_item(state, uid)
	if h.is_empty():
		return "没有这件"
	if RunScenesData.belly_kind(h) != "空":
		return "肚里占着"
	var q := RunQuests.by_n(qn)
	h["quest"] = str(q.get("id", "q%d" % qn))
	h["quest_nights"] = 0
	var days := int(q.get("days", 0))
	state["quests"].append({"id": h["quest"], "n": qn, "uid": uid, "since": int(state["day"]),
		"due": int(state["day"]) + days if days > 0 else 0})
	for c in q.get("clue", []):
		RunEvents.count_clue(state, str(c))
	return ""


## 送到：托付拿出来，宿主留一道凹痕，做托付表里 on_deliver 的事，收件人记一次帮。
static func deliver(state: Dictionary, uid: int) -> void:
	var h := RunShelf.get_item(state, uid)
	if h.is_empty() or str(h.get("quest", "")) == "":
		return
	var q := RunQuests.by_id(str(h["quest"]))
	RunShelf.add_dent(h, str(q.get("dent", "")))
	var on: Array = q.get("on_deliver", [])
	if on.is_empty():
		on = [{"money": 3 + 2 * int(q.get("days", 2))}]
	var m0 := int(state["money"])
	for v in on:
		apply(state, v, {})
	state["delivered"] = int(state.get("delivered", 0)) + 1
	var to := str(q.get("to", ""))
	if to != "":
		state["helps"][to] = int(state["helps"].get(to, 0)) + 1
		state["last_help"] = to
		RunPeople.ensure(state, to)["got"].append(int(q.get("n", 0)))
	state["quests"] = state["quests"].filter(func(r): return int(r["uid"]) != uid)
	h["quest"] = ""
	h["quest_dead"] = false
	for l in q.get("deliver", []):
		state["says"].append({"who": str(l["who"]), "text": str(l["text"])})
	state["notes"].append("%s送到了%s，%s添了一道「%s」" % [q.get("name", ""), ("，%d 块" % (int(state["money"]) - m0)) if int(state["money"]) > m0 else "",
		RunData.item(str(h["id"]))["name"], q.get("dent", "")])
	RunLater.fire(state, "delivered:%d" % int(q.get("n", 0)))
