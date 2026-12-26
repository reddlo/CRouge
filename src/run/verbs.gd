class_name RunVerbs
## 场面、托付、招呼的后果动词（data/story/verbs.json）加契约四的 away、debt。
## 写手只能用这张表；不认识的动词当场报错。$x 指 bind 里绑好的物品。

const KNOWN := ["gain_plank", "money", "gain_item", "lose_item", "quest_in", "quest_give", "take_out", "nest", "tier_up", "dent",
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


## $x 若是 inner_of 绑的「肚里那件」：还套着就返回宿主肚里那一份（改它就是改内件），
## 已经拿出来了就按它自己的 uid 在架上、背囊里找。别的照旧返回绑定的那件（审查 功能系统 10）。
static func target(state: Dictionary, bind: Dictionary, r: Variant) -> Dictionary:
	if not is_inner(bind, r):
		return item_of(state, bind, r)
	var key := str(r).trim_prefix("$")
	var own := int(bind.get(key + ".uid", 0))
	if own > 0:
		var found := RunShelf.get_item(state, own)
		if not found.is_empty():
			return found
	var host := item_of(state, bind, r)
	return host["inner"] if host.get("inner", null) is Dictionary else {}


## 绑上「肚里那件」时记下它自己的 uid；内件没有 uid（往局带回来的）就补发一个。
static func pin_inner(state: Dictionary, bind: Dictionary) -> void:
	for k in bind.keys():
		var key := str(k)
		if not key.ends_with(".inner") or bind.has(key.trim_suffix(".inner") + ".uid"):
			continue
		var host := RunShelf.get_item(state, int(bind.get(key.trim_suffix(".inner"), 0)))
		if host.get("inner", null) is Dictionary:
			if int(host["inner"].get("uid", 0)) <= 0:
				host["inner"]["uid"] = int(state.get("next_uid", 1))
				state["next_uid"] = int(host["inner"]["uid"]) + 1
			bind[key.trim_suffix(".inner") + ".uid"] = int(host["inner"]["uid"])


static func empty_bellies(state: Dictionary) -> Array:
	var out: Array = []
	for where in ["shelf", "bag"]:
		for h in state[where]:
			if RunScenesData.belly_kind(h) == "空":
				out.append(int(h["uid"]))
	return out


## 选项做不做得了：返回缺什么，空串是能做。bind 是场面绑好的物品。
static func need_why(state: Dictionary, ch: Dictionary, bind: Dictionary = {}) -> String:
	var held := _takes_holder(state, ch, bind)
	if held != "":
		return held
	for n in ch.get("need", []):
		var k := str(n.keys()[0])
		var v: Variant = n[k]
		var why := _need_one(state, k, v)
		if why != "":
			return why
	for v in ch.get("now", []):
		if v.has("debt") and state.get("debt") is Dictionary:
			return "已经欠着一笔"
		if v.has("quest_in") and _into_pick(v["quest_in"]):
			var q := RunQuests.resolve(v["quest_in"].get("quest") if v["quest_in"] is Dictionary else v["quest_in"])
			var ok := empty_bellies(state).any(func(u): return RunSys.can_accept(state, int(u), str(q.get("id", "")))) or not hook_slots(state).is_empty()
			if not ok:
				return "没有收得下它的肚子"
	return ""


## 拿走整件、送出去几天的选项：那件肚里或身上有别人的托付就不许选（和卖出时那句一致，审查二 骨架 1、剧情 6）。
static func _takes_holder(state: Dictionary, ch: Dictionary, bind: Dictionary) -> String:
	for r in taken_refs(ch):
		if ref(bind, r) > 0 and holds_quest(state, target(state, bind, r)):
			return "肚里有别人的托付"
	return ""


## 选项里会把哪几件整件拿走（lose_item、away）：返回 $变量 的列表。
static func taken_refs(ch: Dictionary) -> Array:
	var out: Array = []
	for v in ch.get("now", []):
		if not v is Dictionary:
			continue
		if v.has("lose_item"):
			out.append(str(v["lose_item"]))
		elif v.has("away") and v["away"] is Dictionary:
			out.append(str(v["away"].get("item", "")))
	return out


## 这件肚里有托付，或者身上挂着托付。
static func holds_quest(state: Dictionary, h: Dictionary) -> bool:
	if h.is_empty():
		return false
	var q := str(h.get("quest", ""))
	if q != "" and q != "qiantiao_iou":
		return true
	var uid := int(h.get("uid", 0))
	return state["quests"].any(func(r): return int(r["uid"]) == uid)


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
	pin_inner(state, bind)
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
			RunSys.take_out(state, ref(bind, x))
		"nest":
			RunSys.nest(state, ref(bind, x["uid"]), ref(bind, x["into"]), true)
		"tier_up":
			var h := target(state, bind, x)
			if not h.is_empty():
				h["tier"] = mini(3, int(h["tier"]) + 1)
		"dent":
			var dh := target(state, bind, x["who"])
			if is_inner(bind, x["who"]) and RunShelf.get_item(state, int(dh.get("uid", 0))).is_empty():
				var dr := SysOps.add_dent(dh, {"id": RunSys.dent_id(str(x.get("dent", x.get("id", ""))))}, "", {}, RunSys.opts(state))
				if dr["ok"]:
					dh.merge(dr["item"], true)     # 还套着：直接改宿主肚里那一份
			else:
				RunSys.add_dent(state, dh, str(x.get("dent", x.get("id", ""))))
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
			var h4 := target(state, bind, x)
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
	var to := str(x.get("to", "arch"))
	if to == "arch":
		h["flaw_off"] = true
		state["flags"]["你.拱.毛病"] = str(RunData.item(str(h["id"])).get("flaw", "?"))
		state["flags"]["你.拱.占着"] = true
		return
	RunPeople.ensure(state, to)
	var err := RunSys.strip_flaw(state, int(h["uid"]), to)
	if err != "":
		state["notes"].append(err)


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
		"gain_plank":
			var price := int(x.get("price", 0))
			state["money"] = maxi(0, int(state["money"]) - price)
			state["spent"] = int(state.get("spent", 0)) + price
			state["spent_total"] = int(state.get("spent_total", 0)) + price
			state["now"]["after"].append({"do": "plank_one", "id": str(x["id"])})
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
				state["spent_total"] = int(state.get("spent_total", 0)) - int(x)
		"flag":
			state["flags"][str(x)] = true
		"unflag":
			state["flags"].erase(str(x))
		"flag_ever":
			state["flags"][str(x)] = true
			state["meta_delta"]["flags"].append(str(x))
		"say":
			state["says"].append({"who": str(x["who"]) if x.get("who") != null else "", "text": RunEvents.fill(state, str(x.get("text", "")), bind)})
		"gain_part":
			var slot := str(x.get("slot", "mouth"))
			var cands: Array = SysData.db().get("parts", {}).values().filter(func(p): return str(p["slot"]) == slot)
			cands.sort_custom(func(a, b): return str(a["id"]) < str(b["id"]))
			if not cands.is_empty():
				var part: Dictionary = cands[RunRng.roll(state, "event", cands.size())]
				RunSys.add_loose(state, {"part": part["id"]})
				state["notes"].append("背囊里多了一件散装的%s：%s" % [{"mouth": "口", "bottom": "底", "lining": "衬"}.get(slot, "零件"), part["name"]])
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
			if x is Dictionary:
				deliver(state, int(x["uid"]), str(x.get("quest", "")))
			else:
				deliver(state, int(x))


## 扁担这类（Day.hooks）：还能多挂几件就列出它们。挂着的托付不进肚，记 {"hook":true}。
static func hook_slots(state: Dictionary) -> Array:
	var free: int = Day.hooks(state) - state["quests"].filter(func(r): return bool(r.get("hook", false))).size()
	if free <= 0:
		return []
	var out: Array = []
	for pair in Day.entries(state):
		if str(pair[1]["v"]) == "hook_quest" and not out.has(int(pair[0]["uid"])):
			out.append(int(pair[0]["uid"]))
	return out


## 把一件托付放进 uid 的肚里；uid 是扁担这类而且肚子不空，就挂在它身上。
static func quest_in(state: Dictionary, uid: int, qn: int) -> String:
	var hh := RunShelf.get_item(state, uid)
	if hook_slots(state).has(uid) and not empty_bellies(state).has(uid):
		var q0 := RunQuests.by_n(qn)
		var days0 := int(q0.get("days", 0))
		state["quests"].append({"id": str(q0.get("id", "")), "n": qn, "uid": uid, "since": int(state["day"]),
			"due": int(state["day"]) + days0 if days0 > 0 else 0, "hook": true})
		state["notes"].append("%s挂在%s身上" % [q0.get("name", ""), RunData.item(str(hh["id"]))["name"]])
		return ""
	var q := RunQuests.by_n(qn)
	var err := RunSys.accept(state, uid, str(q.get("id", "")))
	if err != "":
		return err
	for c in q.get("clue", []):
		RunEvents.count_clue(state, str(c))
	return ""


const DELIVER_WAIT := "等挑痕"


## 送到：托付拿出来，宿主留一道凹痕，做托付表里 on_deliver 的事，收件人记一次帮。
## 返回空串是交成了；DELIVER_WAIT 是痕满了、先挑一道再交；别的是没交成的原因（账一并清掉）。
static func deliver(state: Dictionary, uid: int, qid: String = "", replace: String = "") -> String:
	var h := RunShelf.get_item(state, uid)
	var hooked: Array = state["quests"].filter(func(r): return int(r["uid"]) == uid and bool(r.get("hook", false)) and (qid == "" or str(r["id"]) == qid))
	if h.is_empty() or (str(h.get("quest", "")) == "" and hooked.is_empty()):
		state["quests"] = state["quests"].filter(func(r): return not (int(r["uid"]) == uid and (qid == "" or str(r["id"]) == qid)))
		return "东西不在手上了"
	var q := RunQuests.by_id(str(h["quest"]) if hooked.is_empty() else str(hooked[0]["id"]))
	var dents0: Array = h.get("dents", []).duplicate(true)
	if hooked.is_empty():
		var err := RunSys.deliver(state, uid, replace)
		if err == RunSys.DENT_FULL:
			state["now"]["after"].push_front({"do": "dent_pick", "uid": uid, "quest": str(h["quest"])})
			return DELIVER_WAIT
		if err != "":
			state["notes"].append("交不出去：%s" % err)
			return err
	else:
		RunSys.add_dent(state, h, str(q.get("dent", "")))
	h = RunShelf.get_item(state, uid)
	# 交货底钱照给（11 第 7 节），托付表里另给的算额外
	var on: Array = [{"money": 3 + 2 * int(q.get("days", 2))}] + q.get("on_deliver", [])
	var m0 := int(state["money"])
	for v in on:
		apply(state, v, {})
	state["delivered"] = int(state.get("delivered", 0)) + 1
	var to := str(q.get("to", ""))
	if to != "":
		state["helps"][to] = int(state["helps"].get(to, 0)) + 1
		state["last_help"] = to
		RunPeople.ensure(state, to)["got"].append(int(q.get("n", 0)))
	var qid2 := str(q.get("id", ""))
	state["quests"] = state["quests"].filter(func(r): return not (int(r["uid"]) == uid and str(r["id"]) == qid2))
	for l in q.get("deliver", []):
		state["says"].append({"who": str(l["who"]) if l.get("who") != null else "", "text": str(l["text"])})
	var dents1: Array = RunShelf.get_item(state, uid).get("dents", [])
	var left := str(q.get("dent", "")) != "" and JSON.stringify(dents1) != JSON.stringify(dents0)
	var got := int(state["money"]) - m0
	state["last_deliver"] = {"got": got, "left": left}
	var dent_bit := "，%s添了一道「%s」" % [RunData.item(str(h["id"]))["name"], RunSys.dent_info(str(q.get("dent", "")))["name"]] if left else ""
	state["notes"].append("%s送到了%s%s" % [q.get("name", ""), ("，%d 块" % got) if got > 0 else "", dent_bit])
	var last_dent: Variant = RunShelf.get_item(state, uid).get("dents", []).back() if not RunShelf.get_item(state, uid).get("dents", []).is_empty() else ""
	RunDay.on(state, {"k": "deliver", "uid": uid, "dent": RunSys.dent_info(last_dent)["id"] if last_dent is Dictionary or str(last_dent) != "" else ""})
	RunLater.fire(state, "delivered:%d" % int(q.get("n", 0)))
	return ""
