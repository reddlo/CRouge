class_name RunVerbs
## 场面、托付、招呼的后果动词（data/story/verbs.json）加契约四的 away、debt。
## 写手只能用这张表；不认识的动词当场报错。$x 指 bind 里绑好的物品。

## 认得的键（契约七第二节、第六节）：取值 null 不查；数组是允许值；"int" "bool" "str" 查类型；对象按子键再查一层。
## 数据里写了这里没有的键，当场 push_error 并当不满足，不许静默跳过，不许印给玩家。
const NEED_SPEC := {
	"money": "int", "free_cell": "int", "belly_empty": "int", "empty_belly": "int", "has": null, "here": "str",
	"arch_free": "bool", "flag": "str", "flag_any": null, "no_flag": "str", "no_debt": "bool", "debt_payable": "bool", "has_away": null,
	"quest_left": {"who": "str", "min": "int"},
}
const DO_SPEC := {
	"gain_plank": {"id": "str", "price": "int"}, "money": "int",
	"gain_item": {"size": "int", "tier": null, "fam": "str", "from": "str", "tonight_only": "bool", "id": "str"},
	"lose_item": "str", "pawn": {"item": "str", "to": "str"}, "quest_in": null, "quest_give": null, "take_out": "str", "nest": {"uid": "str", "into": "str"},
	"tier_up": "str", "dent": {"who": "str", "dent": "str", "id": "str"}, "flaw_off": {"who": "str", "to": "str"},
	"off_tonight": "str", "switch": {"who": null, "key": "str", "v": null, "span": "str"}, "lock_inner": "str",
	"arch": ["prop", "prop_lean", "carry"], "foe": "str", "flag": "str", "unflag": "str",
	"person": {"who": "str", "key": "str", "v": null, "days": "int"}, "stall": {"who": "str", "mod": "str", "v": "int", "days": "int"},
	"step": null, "peek": "str", "help": "str", "place": {"where": "str", "d": "int"}, "fam_open": {"fam": "str", "runs": "int"},
	"say": {"who": null, "text": "str", "aside": "str"}, "quest_double": "str", "gain_part": {"slot": "str", "from": "str"},
	"away": {"item": "str", "days": "int", "to": "str", "back": null}, "debt": {"money": "int", "repay": "int", "days": "int"},
	"repay": null, "recall": "str",
	"bench": "str", "flag_ever": "str", "nails": "int", "high": "int", "plank": null, "wild": null, "heal_quest": null,
	"fam5": "str", "deliver": null,
}
## 动词名单（老调用方用；和 DO_SPEC 的键一致，测试查）。
const KNOWN := ["gain_plank", "money", "gain_item", "lose_item", "pawn", "quest_in", "quest_give", "take_out", "nest", "tier_up", "dent",
	"flaw_off", "off_tonight", "switch", "lock_inner", "arch", "foe", "flag", "unflag", "person", "stall", "step",
	"help", "place", "fam_open", "say", "quest_double", "gain_part", "away", "debt", "repay", "recall",
	"bench", "flag_ever", "nails", "high", "plank", "wild", "heal_quest", "fam5", "deliver", "peek"]
## back 里只许这几样（verbs.json 的 away）。
const BACK := ["money", "tier_up", "dent", "gain_part", "inner"]


const NOT_YET := "Not yet"
const IN_DEBT := "You already owe someone"


static func known() -> Array:
	return DO_SPEC.keys()


## 一个值合不合取值说明：给 data 检查和测试用，返回空串是合。
static func check_value(spec: Variant, v: Variant, path: String) -> String:
	if spec == null:
		return ""
	if spec is Array:
		return "" if spec.has(v) else "%s 的取值 %s 不在 %s 里" % [path, v, spec]
	if spec is String:
		var ok: bool = (spec == "int" and (v is int or (v is float and v == floor(v)))) or (spec == "bool" and v is bool) or (spec == "str" and v is String)
		return "" if ok else "%s 应是 %s，写的是 %s" % [path, spec, v]
	if spec is Dictionary:
		if not v is Dictionary:
			return "%s 应是对象" % path
		for k in v:
			if not spec.has(k):
				return "%s 里有不认得的键 %s" % [path, k]
			var e := check_value(spec[k], v[k], "%s.%s" % [path, k])
			if e != "":
				return e
	return ""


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
	# 收件人没来、收过了、手里没有（契约七第三节）；托付上门那页收的正是这一件，不算「收过了」
	var dim := RunScenesData.choice_dim(state, ch, bind)
	if dim != "" and not (dim == RunScenesData.TAKEN and str(state.get("now", {}).get("kind", "")) == "offer"):
		return dim
	if _wants_last_shelf(ch) and state.get("hist", {}).get("last_shelf", []).is_empty():
		return "Nothing of yours is left at the Yard"
	for n in ch.get("need", []):
		var k := str(n.keys()[0])
		var v: Variant = n[k]
		if not NEED_SPEC.has(k):
			push_error("场面的 need 不认得：%s" % k)
			return NOT_YET  # 不认得的当不满足（契约七）
		var why := _need_one(state, k, v, bind)
		if why != "":
			return why
	for v in ch.get("now", []):
		if v.has("debt") and state.get("debt") is Dictionary:
			return IN_DEBT
		if v.has("quest_in") and _into_pick(v["quest_in"]):
			var q := RunQuests.resolve(v["quest_in"].get("quest") if v["quest_in"] is Dictionary else v["quest_in"])
			var ok := empty_bellies(state).any(func(u): return RunSys.can_accept(state, int(u), str(q.get("id", "")))) or not hook_slots(state).is_empty()
			if not ok:
				return "No item can hold it"
	return ""


## 拿走整件、送出去几天的选项：那件肚里或身上有别人的托付就不许选（和卖出时那句一致，审查二 骨架 1、剧情 6）。
static func _takes_holder(state: Dictionary, ch: Dictionary, bind: Dictionary) -> String:
	for r in taken_refs(ch):
		if ref(bind, r) > 0 and holds_quest(state, target(state, bind, r)):
			return "It holds a delivery"
		if ref(bind, r) > 0 and RunSys.borrowed_why(target(state, bind, r)) != "":
			return "It's only borrowed for tonight"  # 借来的不许拿去送、去押（审查二 covered 5）
	return ""


## 选项里会把哪几件整件拿走（lose_item、away）：返回 $变量 的列表。
static func taken_refs(ch: Dictionary) -> Array:
	var out: Array = []
	for v in ch.get("now", []):
		if not v is Dictionary:
			continue
		if v.has("lose_item"):
			out.append(str(v["lose_item"]))
		if v.has("pawn") and v["pawn"] is Dictionary:
			out.append(str(v["pawn"].get("item", "")))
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


static func _need_one(state: Dictionary, k: String, v: Variant, bind: Dictionary = {}) -> String:
	match k:
		"no_debt":
			return IN_DEBT if state.get("debt") is Dictionary else ""
		"debt_payable":
			var d: Variant = state.get("debt")
			if not d is Dictionary:
				return "You don't owe anything"
			return "Not enough coins to pay" if int(state["money"]) < int(d["repay"]) else ""
		"has_away":
			if str(v).begins_with("$"):
				return "" if not RunAway.item(state, ref(bind, v)).is_empty() else "That item isn't away"
			return "" if not state.get("away", []).is_empty() else "Nothing of yours is away"
		"quest_left":
			return _quest_left(state, v, bind)
		"money":
			return "Not enough coins" if int(state["money"]) < int(v) else ""
		"free_cell":
			return "No free slot" if RunShelf.free_cells_total(state) < int(v) else ""
		"belly_empty", "empty_belly":
			return "No empty item" if empty_bellies(state).size() < maxi(1, int(v)) else ""
		"has":
			for h in state["shelf"] + state["bag"]:  # 背包里的也算（17 第二节 5：委托背包里也能交）
				if RunScenesData.match_item(state, h, v):
					return ""
			return "You have no item that fits"
		"here":
			var key := str(v).trim_prefix("$")
			# 按存档绑的那位（旧提手的 receiver）：bind 里另记了 名字.who
			var who := str(bind.get(key + ".who", bind.get(key, ""))) if str(v).begins_with("$") else str(v)
			return "" if who != "" and RunPeople.available(state, who) else "%s isn't here this run" % (RunWords.who_show(who) if who != "" and not who.is_valid_int() else "Who it's for")
		"arch_free":
			return "You're already carrying a flaw" if state["flags"].has("你.拱.占着") else ""
		"flag":
			return "" if state["flags"].has(str(v)) else NOT_YET
		"flag_any":
			# 几个标记有一个就行（第六天倒倒那拍：三处听来的任得一处；统筹 12-27 写作线第 4 条）
			var fs: Array = v if v is Array else [v]
			return "" if fs.any(func(f): return state["flags"].has(str(f))) else NOT_YET
		"no_flag":
			return "Already done" if state["flags"].has(str(v)) else ""
	return ""


## quest_left：$q 那件肚里的托付还剩至少 min 天（不限时的算够）。
static func _quest_left(state: Dictionary, v: Variant, bind: Dictionary) -> String:
	if not v is Dictionary:
		return NOT_YET
	var uid := ref(bind, v.get("who", ""))
	for r in state["quests"]:
		if int(r["uid"]) == uid:
			if int(r["due"]) <= 0 or int(r["due"]) - int(state["day"]) >= int(v.get("min", 1)):
				return ""
			return "Not enough days left"
	return "No delivery inside"


static func _wants_last_shelf(ch: Dictionary) -> bool:
	for v in ch.get("now", []):
		if v is Dictionary and v.get("gain_item") is Dictionary and str(v["gain_item"].get("from", "")) == "last_shelf":
			return true
	return false


static func _into_pick(v: Variant) -> bool:
	return not v is Dictionary or str(v.get("into", "pick")) == "pick"


static func apply(state: Dictionary, v: Dictionary, bind: Dictionary) -> void:
	var k := str(v.keys()[0])
	var x: Variant = v[k]
	pin_inner(state, bind)
	if not DO_SPEC.has(k):
		push_error("动词不认识：%s" % k)  # 当场报错，不印给玩家（契约七）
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
			var spec: Dictionary = x.duplicate() if x is Dictionary else {}
			if str(spec.get("from", "")) == "last_shelf":
				# 上一局结局一散在晒场的那几件里挑一件（契约七第二节）
				var ls: Array = state.get("hist", {}).get("last_shelf", [])
				if ls.is_empty():
					return true
				spec["id"] = str(ls[RunRng.roll(state, "event", ls.size())]["id"])
				spec.erase("from")
			RunGain.gain(state, spec)
		"lose_item":
			# 记下拿走的是什么，同一选项后面的 fam_open 还要问它是哪一族（审查二 骨架 9）
			var gone := target(state, bind, x)
			if not gone.is_empty():
				bind[str(x).trim_prefix("$") + ".id"] = str(gone.get("id", ""))
			if is_inner(bind, x):
				item_of(state, bind, x)["inner"] = null
			else:
				RunShelf.take(state, ref(bind, x))
		"pawn":
			# 押给某位：东西从你这儿拿走，记在 kept_by 里，立「<to>.收了你的」；以后花钱能原样赎回（gain_item from 它），
			# 它来当对手时挂在它架子最外头（统筹 12-27 写作线第 5 条：「在我这儿长大的」那场要有路可走）
			var it := target(state, bind, x.get("item", ""))
			var to := str(x.get("to", ""))
			if it.is_empty() or to == "":
				return true
			var taken: Dictionary
			if is_inner(bind, x.get("item", "")):
				taken = (it as Dictionary).duplicate(true)
				item_of(state, bind, x.get("item", ""))["inner"] = null
			else:
				taken = RunShelf.take(state, ref(bind, x.get("item", "")))
			if taken.is_empty():
				return true
			taken["cell"] = 0
			var kept: Array = state.get("kept_by", [])
			kept.append({"to": to, "item": taken})
			state["kept_by"] = kept
			state["flags"]["%s.收了你的" % to] = true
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
			RunAway.send(state, item_of(state, bind, x["item"]), int(x.get("days", 1)), x.get("back", []), str(x.get("to", "")), bind)
		"recall":
			RunAway.recall(state, ref(bind, x))
		"repay":
			RunAway.repay(state, ref(bind, x) if x is String else 0)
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
			var spec := str(x)
			for bk in bind:
				if not str(bk).contains("."):
					spec = spec.replace("$" + str(bk), str(bind[bk]) if int(bind[bk]) > 0 else "")  # 往局绑成 -1：取旧提手那一局  # old:$old 换成往局编号（审查二 骨架 9）
			RunFoes.override(state, spec)
		"person":
			RunPeople.set_state(state, str(x["who"]), str(x["key"]), x.get("v", true), int(x.get("days", 0)))
		"stall":
			var days := int(x.get("days", 0))
			var row := {"who": str(x["who"]), "mod": str(x["mod"]), "v": int(x.get("v", 1)),
				"until": int(state["day"]) + days - 1 if days > 0 else 99, "used": 0}
			# 整局有效的同一条只记一次：每进一次摊再触发也不越攒越多（审查二 骨架 7）
			if days > 0 or not state["stalls"].any(func(m): return str(m["who"]) == row["who"] and str(m["mod"]) == row["mod"] and int(m["v"]) == row["v"] and int(m["until"]) == 99):
				state["stalls"].append(row)
		"step":
			state["skip_next"] = true
		"peek":
			pass  # 回话里直接说出明晚的对手和它的招；动词只为小字写清买到了什么
		"help":
			state["helps"][str(x)] = int(state["helps"].get(str(x), 0)) + 1
			state["last_help"] = str(x)
			apply(state, help_reward(str(x)), bind)  # 统筹 12-27：帮了谁马上看得见，它的店到明晚便宜 1 金币，没店的送一件小东西
		"place":
			state["meta_delta"]["places"].append({"where": str(x["where"]), "d": int(x["d"])})
		"fam_open":
			var fam := str(x["fam"])
			if fam.begins_with("$"):
				var fid := str(item_of(state, bind, fam).get("id", bind.get(fam.trim_prefix("$") + ".id", "")))
				fam = str(RunData.item(fid).get("fam", "")) if fid != "" else ""
				if fam == "":
					push_error("fam_open 找不到 %s 是哪一族" % x["fam"])
					return true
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


## 顶板拨的开关：执行和选项后面那句（RunMarks）读同一份，字跟着规则走。
static func arch_switches(how: String) -> Array:
	match how:
		"prop":
			return [{"who": "all", "key": "call_ticks", "v": 11, "span": "tonight"}]
		"prop_lean":
			return [{"who": "me", "key": "arms", "v": [2, 3, 4], "span": "tonight"}, {"who": "foe", "key": "arms", "v": [1, 1, 2], "span": "tonight"}]
	return []


## 一夜的觉送到垫子那儿（「垫子.今晚要你垫」）：它当晚睡这一夜，要你替它顶板——当晚照「站到板底下，站正」算，
## 垫子算歇过（从此从一数起）。同一天已经顶过板的不再叠一层（统筹 12-27 写作线第 7 条）。
static func dianzi_wants_you(state: Dictionary) -> void:
	var day := int(state["day"])
	if not state["switches"].any(func(w): return w is Dictionary and int(w.get("day", -1)) == day and str(w.get("from", "")) == "arch"):
		_arch(state, "prop")
	if not state["flags"].has("垫子.歇过"):
		apply(state, {"flag": "垫子.歇过"}, {})


static func _arch(state: Dictionary, how: String) -> void:
	var day := int(state["day"])
	for w in arch_switches(how):
		var w2: Dictionary = w.duplicate(true)
		w2["day"] = day
		w2["from"] = "arch"  # 记一下是顶板来的：同一天别叠两层（写作线第 7 条）
		state["switches"].append(w2)
	if how == "carry":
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
			if str(x) == "垫子.今晚要你垫":
				dianzi_wants_you(state)
			if str(x) == "垫子.歇过" and int(state.get("dianzi_rest", 0)) == 0:
				state["dianzi_rest"] = int(state["day"])  # 从第二天起垫子从一数起（审查二 剧情 2）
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
				state["notes"].append("New %s in your bag: %s" % [RunDao.SLOT_CN.get(slot, "part"), part["name"]])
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
				deliver(state, int(x["uid"]), str(x.get("quest", "")), "", str(x.get("to", "")))
			else:
				deliver(state, int(x))


## 竹筏这类（Day.hooks）：还能多挂几件就列出它们。挂着的托付不进肚，记 {"hook":true}。
static func hook_slots(state: Dictionary) -> Array:
	var free: int = Day.hooks(state) - state["quests"].filter(func(r): return bool(r.get("hook", false))).size()
	if free <= 0:
		return []
	var out: Array = []
	for pair in Day.entries(state):
		if str(pair[1]["v"]) == "hook_quest" and not out.has(int(pair[0]["uid"])):
			out.append(int(pair[0]["uid"]))
	return out


## 把一件托付放进 uid 的肚里；uid 是竹筏这类而且肚子不空，就挂在它身上。
static func quest_in(state: Dictionary, uid: int, qn: int) -> String:
	var hh := RunShelf.get_item(state, uid)
	if hook_slots(state).has(uid) and not empty_bellies(state).has(uid):
		var q0 := RunQuests.by_n(qn, state)
		var days0 := int(q0.get("days", 0))
		state["quests"].append({"id": str(q0.get("id", "")), "n": qn, "uid": uid, "since": int(state["day"]),
			"due": int(state["day"]) + days0 if days0 > 0 else 0, "hook": true})
		state["notes"].append("%s now hangs on %s" % [q0.get("name", ""), RunData.item(str(hh["id"]))["name"]])
		return ""
	var q := RunQuests.by_n(qn, state)
	var err := RunSys.accept(state, uid, str(q.get("id", "")))
	if err != "":
		return err
	if not state.get("offered", []).has(qn):
		state["offered"].append(qn)  # 场面里收的也记下，路口不再托一次
	for c in q.get("clue", []):
		RunEvents.count_clue(state, str(c))
	return ""


const DELIVER_WAIT := "wait_dent_pick"  # 只当记号用，不给玩家看


## 送到：托付拿出来，宿主留一道凹痕，做托付表里 on_deliver 的事，收件人记一次帮。
## 返回空串是交成了；DELIVER_WAIT 是痕满了、先挑一道再交；别的是没交成的原因（账一并清掉）。
static func deliver(state: Dictionary, uid: int, qid: String = "", replace: String = "", chosen: String = "") -> String:
	var h := RunShelf.get_item(state, uid)
	var hooked: Array = state["quests"].filter(func(r): return int(r["uid"]) == uid and bool(r.get("hook", false)) and (qid == "" or str(r["id"]) == qid))
	if h.is_empty() or (str(h.get("quest", "")) == "" and hooked.is_empty()):
		state["quests"] = state["quests"].filter(func(r): return not (int(r["uid"]) == uid and (qid == "" or str(r["id"]) == qid)))
		return "You don't have it anymore"
	var q := RunQuests.by_id(str(h["quest"]) if hooked.is_empty() else str(hooked[0]["id"]), state)
	var dents0: Array = h.get("dents", []).duplicate(true)
	if hooked.is_empty():
		var err := RunSys.deliver(state, uid, replace)
		if err == RunSys.DENT_FULL:
			state["now"]["after"].push_front({"do": "dent_pick", "uid": uid, "quest": str(h["quest"]), "to": chosen})
			return DELIVER_WAIT
		if err != "":
			state["notes"].append("Couldn't deliver: %s" % err)
			return err
		# 功能系统表里没写强化、强化按存档那一局填的（「没送完的一件」）：交到时照填好的那个给
		var sysq: Dictionary = SysData.db().get("quests", {}).get(RunQuests.sys_id(str(q.get("id", ""))), {})
		if str(sysq.get("dent", "")) == "" and str(q.get("dent", "")) != "":
			RunSys.add_dent(state, RunShelf.get_item(state, uid), str(q["dent"]))
	else:
		RunSys.add_dent(state, h, str(q.get("dent", "")))
	h = RunShelf.get_item(state, uid)
	# 交货底钱照给（11 第 7 节），托付表里另给的算额外
	var on: Array = [{"money": base_pay(q)}] + q.get("on_deliver", [])
	var m0 := int(state["money"])
	for v in on:
		apply(state, v, {})
	state["delivered"] = int(state.get("delivered", 0)) + 1
	var to := str(RunEvents.recipient(state, q, chosen)["to"])
	if to != "":
		state["helps"][to] = int(state["helps"].get(to, 0)) + 1
		state["last_help"] = to
		RunPeople.ensure(state, to)["got"].append(int(q.get("n", 0)))
	var qid2 := str(q.get("id", ""))
	state["quests"] = state["quests"].filter(func(r): return not (int(r["uid"]) == uid and str(r["id"]) == qid2))
	for l in RunEvents.recipient(state, q, chosen)["deliver"]:
		state["says"].append({"who": str(l["who"]) if l.get("who") != null else "", "text": str(l["text"])})
	var dents1: Array = RunShelf.get_item(state, uid).get("dents", [])
	var left := str(q.get("dent", "")) != "" and JSON.stringify(dents1) != JSON.stringify(dents0)
	var got := int(state["money"]) - m0
	state["last_deliver"] = {"got": got, "left": left}
	var dent_bit := " %s gets the %s perk." % [RunData.item(str(h["id"]))["name"], RunSys.dent_info(str(q.get("dent", "")))["name"]] if left else ""
	state["notes"].append("Delivered: %s.%s%s" % [q.get("name", ""), (" You get %s." % Plural.of(got, "coin")) if got > 0 else "", dent_bit])
	var last_dent: Variant = RunShelf.get_item(state, uid).get("dents", []).back() if not RunShelf.get_item(state, uid).get("dents", []).is_empty() else ""
	RunDay.on(state, {"k": "deliver", "uid": uid, "dent": RunSys.dent_info(last_dent)["id"] if last_dent is Dictionary or str(last_dent) != "" else ""})
	RunLater.fire(state, "delivered:%d" % int(q.get("n", 0)))
	for l in q.get("later", []):
		if l is Dictionary:
			RunLater.add(state, l, {}, "quest_%s" % qid2)  # 托付交到以后排上的后续（剧情线第三轮）
	return ""


## 交到时的底钱：3 + 2 × 天数（11 第 7 节）。
static func base_pay(q: Dictionary) -> int:
	return 3 + 2 * int(q.get("days", 2))


## 交到时一共给多少：底钱加托付表 on_deliver 里另给的钱（托付牌写这个数，14 第 12 条）。
static func total_pay(q: Dictionary) -> int:
	var n := base_pay(q)
	for v in q.get("on_deliver", []):
		if v is Dictionary and v.has("money") and (v["money"] is int or v["money"] is float):
			n += int(v["money"])
	return n


## 帮了谁当场给的好处（统筹 12-27「帮了某某一次」改成马上看得见的）：开店的，它的店到明晚为止每件便宜 1 金币；
## 不开店的，它送一件 1 格的小物品。第三天按帮的次数定新开哪类物品的规则照旧（RunPool.fifth_fam）。
static func help_reward(who: String) -> Dictionary:
	if RunPeople.STALLS.has(who):
		return {"stall": {"who": who, "mod": "price", "v": -1, "days": 2}}
	return {"gain_item": {"size": 1, "tier": "today"}}
