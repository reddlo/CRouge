class_name RunMap
## 路口：每一步三个去处。保底：每天至少一次小板；每一步至少一个摊子（除非这一步要补小板）。

const KIND_SHOP := "摊子"
const KIND_EVENT := "事"
const KIND_WILD := "小板"


static func roll_options(state: Dictionary) -> Array:
	var kinds: Array = [KIND_SHOP]
	var w: Dictionary = RunEconomy.e("map_kind_weights")
	var keys := [KIND_SHOP, KIND_EVENT, KIND_WILD]
	var weights: Array = [int(w[KIND_SHOP]), int(w[KIND_EVENT]), int(w[KIND_WILD])]
	for k in 2:
		kinds.append(keys[RunRng.weighted(state, "map", weights)])
	# 每步至少一处不是摊子；钱连最便宜的货都买不起时至多一个摊子（12 第 8 条）
	var broke := int(state["money"]) < int(RunEconomy.e("price_base")[0])
	for k in [1, 2]:
		if kinds[k] == KIND_SHOP and (broke or (k == 2 and kinds[1] == KIND_SHOP)):
			kinds[k] = KIND_EVENT if RunRng.chance(state, "map", 50) else KIND_WILD
	var wild_seen := bool(state.get("day_wild", false))
	if int(state["step"]) == int(RunEconomy.e("steps")) and not wild_seen and not kinds.has(KIND_WILD):
		kinds[2] = KIND_WILD
	# 补小板在前、补「事」在后：最后一步第三格换成小板时，该出的主线不会跟着被挤掉
	if (_mainline_due(state) or _teach_quest_due(state) or not _due_today(state).is_empty()) and not kinds.has(KIND_EVENT):
		var last_wild: bool = int(state["step"]) == int(RunEconomy.e("steps")) and not wild_seen and kinds.count(KIND_WILD) == 1
		kinds[2 if last_wild and kinds[1] == KIND_WILD else 1] = KIND_EVENT
	var out: Array = []
	var used_scenes: Array = []
	var used_keepers: Array = []
	for kind in kinds:
		var opt := _make(state, kind, used_scenes, used_keepers)
		opt["i"] = out.size()
		if not opt.has("weight"):
			opt["weight"] = ""  # 只有小板写轻重（契约四第三轮补充）
		out.append(opt)
		if str(opt["kind"]) == KIND_WILD:
			state["day_wild"] = true
		_mark_shown(state, opt)
	return out


## 摆上路口的「事」记下来：这一天没选的不再摆（day5 包截图里第一天三步都摆着「凑数」）；
## 这一局摆过的场面往后先让给没摆过的。送委托（是你自己接的、有期限）不算，照旧每步都摆。
static func _mark_shown(state: Dictionary, opt: Dictionary) -> void:
	var pay: Dictionary = opt.get("pay", {})
	var key := ""
	if pay.has("scene"):
		key = str(pay["scene"])
		var run: Array = state.get("run_shown", [])
		if not run.has(key):
			run.append(key)
		state["run_shown"] = run
	elif pay.has("offer"):
		key = "offer_%d" % int(pay["offer"])
	if key == "":
		return
	var day: Array = state.get("day_shown", [])
	if not day.has(key):
		day.append(key)
	state["day_shown"] = day


## 今天已经摆过、没被选的：同一天不再摆。
static func _shown_today(state: Dictionary, key: String) -> bool:
	return (state.get("day_shown", []) as Array).has(key)


## 「事」凑不出来（第一局还没教托付、没有该出的场面）时，这一步还没有小板就补小板，有了才补摊子：
## 不会三个全是摊子（12 第 8 条）。
static func _make(state: Dictionary, kind: String, used_scenes: Array, used_keepers: Array) -> Dictionary:
	if kind == KIND_EVENT:
		var ev := _event(state, used_scenes)
		if not ev.is_empty():
			return ev
		kind = KIND_SHOP if used_scenes.any(func(x): return str(x).begins_with("wild:")) else KIND_WILD
	if kind == KIND_WILD:
		return _wild(state, used_scenes)
	return _shop(state, used_keepers)


static func _shop(state: Dictionary, used: Array) -> Dictionary:
	var keepers: Array = RunPeople.stall_keepers(state).filter(func(n): return not used.has(n))
	if keepers.is_empty():
		keepers = RunPeople.stall_keepers(state)
	var who: String = RunRng.pick(state, "map", keepers)
	# 配件放开的第二天起，路口头一个摊子一定是倒倒（只这一次）：钱还来得及花在配件上（试玩六：第 8 天才头一回见到配件）
	if _dao_due(state) and keepers.has("倒倒"):
		who = "倒倒"
	if who == "倒倒" and _parts_open_day(state) > 0:
		state["dao_shown"] = true
	used.append(who)
	# 每家店一条特色（stall_traits.json），路口直接写这句；「今天多卖某类」同一个路口两家不抽同一类
	var fam := RunTraits.pick_fam(state, used) if str(RunTraits.row(who).get("kind", "")) == "fam" else ""
	var tr := RunTraits.of(state, who, fam)
	# 特色还没出现的那天（两片、隔代第 1 天）直接写卖几件，件数读真数
	var n := RunEconomy.shop_goods_count(state) + RunStalls.mod_v(state, who, "goods")
	var line := str(tr.get("text", "")) if not tr.is_empty() else "Sells %s." % Plural.of(maxi(1, n), "item")
	return {"kind": KIND_SHOP, "place": RunPeople.place_of(who), "who": who, "name": RunWords.shop_name(who),
		"line": line, "reward": "Buy and sell", "pay": {"keeper": who, "fam": fam}}


## 配件哪天放开：第一局是教内衬那天，第二局起头一天；还没放开是 0。
static func _parts_open_day(state: Dictionary) -> int:
	if not (RunSys.unlocked(state, "lining") or RunSys.unlocked(state, "swap")):
		return 0
	return int(RunRules.FIRST_RUN_DAY["lining"]) if int(state.get("run_no", 1)) <= 1 else 1


static func _dao_due(state: Dictionary) -> bool:
	var open := _parts_open_day(state)
	return open > 0 and int(state.get("day", 1)) > open and not bool(state.get("dao_shown", false))


static func _wild(state: Dictionary, used: Array = []) -> Dictionary:
	var taken: Array = used.filter(func(x): return str(x).begins_with("wild:")).map(func(x): return str(x).trim_prefix("wild:"))
	var w := RunFoes.pick_wild(state, taken)
	used.append("wild:%s" % str(w.get("name", "")))
	var foe := RunFoes.wild(state, w)
	var loot := RunPool.roll_loot(state, str(w.get("fam", "")))
	var money := RunEconomy.wild_money(int(state["day"]))
	var loot_name := str(RunData.item(str(loot["id"])).get("name", ""))
	return {"kind": KIND_WILD, "place": "板缝", "who": str(w["name"]), "name": str(w["name"]), "line": str(w.get("line", "")),
		"reward": "Win: %s and %s" % [loot_name, Plural.of(money, "coin")], "pay": {"foe": foe, "loot": loot, "money": money},
		"weight": RunFoes.wild_weight(state, w, foe)}


static func _event(state: Dictionary, used: Array) -> Dictionary:
	if _teach_quest_due(state) and not used.has("offer_%d" % TEACH_QUEST) and not _shown_today(state, "offer_%d" % TEACH_QUEST):
		return _offer(state, used)
	# 期限最后一天的路口必出收件人（11 第 7 节）。
	for r in _due_today(state):
		if not used.has("deliver_%d" % int(r["uid"])):
			used.append("deliver_%d" % int(r["uid"]))
			var qd := RunQuests.by_id(str(r["id"]), state)
			var tod := str(recipient(state, qd).get("to", qd.get("to", "")))
			return {"kind": KIND_EVENT, "place": _deliver_place(tod), "who": "" if tod == "任选" else tod, "name": "Deliver: %s" % qd.get("name", ""),
				"line": _deliver_line(tod, str(qd.get("name", ""))), "last": "Last day today", "need": "Needs: hand over %s" % qd.get("name", ""), "reward": _quest_pay(qd), "pay": {"deliver": int(r["uid"]), "quest": str(r["id"])}}
	var scenes: Array = _today_scenes(state).filter(func(s): return not used.has(str(s["id"])))
	var main: Array = scenes.filter(func(s): return str(s.get("kind", "")) == "mainline")
	if not main.is_empty():
		scenes = main
	if not main.is_empty():
		return _scene_opt(state, main, used)
	# 先看要不要送托付：收件人这一局在场，就有机会遇上。
	for r in state["quests"]:
		var q := RunQuests.by_n(int(r["n"]), state)
		var to := str(recipient(state, q).get("to", ""))
		if to != "" and not used.has("deliver_%d" % int(r["uid"])) and RunRng.chance(state, "map", 55):
			used.append("deliver_%d" % int(r["uid"]))
			return {"kind": KIND_EVENT, "place": _deliver_place(to), "who": "" if to == "任选" else to, "name": "Deliver: %s" % q.get("name", ""),
				"line": _deliver_line(to, str(q.get("name", ""))), "need": "Needs: hand over %s" % q.get("name", ""), "reward": _quest_pay(q), "pay": {"deliver": int(r["uid"]), "quest": str(r["id"])}}
	if not scenes.is_empty() and RunRng.chance(state, "map", 80):
		return _scene_opt(state, scenes, used)
	return _offer(state, used)


## 托付这一局交给谁（契约七第三节）：to 在场就是他；不在就按 to_else 的次序取第一位在场的，用他那份 deliver。
## 都不在返回空。to 写「没写」「任选」的不在这里定。
static func recipient(state: Dictionary, q: Dictionary) -> Dictionary:
	var cast: Array = state.get("cast", [])
	var to := str(q.get("to", ""))
	if to == "任选":
		# 第四声这类「交给谁由你挑一位在场的」：路口照样出，交货页再挑人（events.gd 任选那一支）
		return {"to": "任选", "deliver": q.get("deliver", [])} if not cast.is_empty() else {}
	if to != "" and cast.has(to):
		return {"to": to, "deliver": q.get("deliver", [])}
	for e in q.get("to_else", []):
		if e is Dictionary and cast.has(str(e.get("to", ""))):
			return {"to": str(e["to"]), "deliver": e.get("deliver", q.get("deliver", []))}
	return {}


static func _deliver_place(to: String) -> String:
	return "当中" if to == "任选" else RunPeople.place_of(to)


static func _deliver_line(to: String, name: String) -> String:
	if to == "任选":
		return "Anyone here can take this: %s." % name
	return "%s is waiting for this: %s." % [RunWords.who_show(to), name]


static func _due_today(state: Dictionary) -> Array:
	return state["quests"].filter(func(r): return int(r["due"]) == int(state["day"]) and not bool(r.get("dead", false)) \
		and str(RunQuests.by_id(str(r["id"]), state).get("to", "")) != "")


## 今天有该出的主线、这一天还没出过：这一步必有一个「事」。
static func _mainline_due(state: Dictionary) -> bool:
	for sc in _today_scenes(state):
		if str(sc.get("kind", "")) == "mainline":
			return true
	return false


## 今天还能摆的场面：这一天摆过的不算。只开到今天的主线（凑数、顺路送、今晚照旧）例外：
## 第一步摆一次，没选第二步不摆，最后一步再摆一次（牌上写「今天过了就没了」，统筹 12-27）。
static func _today_scenes(state: Dictionary) -> Array:
	var last_step := int(state.get("step", 1)) >= int(RunEconomy.e("steps"))
	return RunScenesData.eligible(state).filter(func(s): return not _shown_today(state, str(s["id"])) \
		or (last_step and str(s.get("kind", "")) == "mainline" and _ends_today(state, s)))


## 这个场面开到今天为止（过了今天就不再能出）。
static func _ends_today(state: Dictionary, sc: Dictionary) -> bool:
	var days: Array = sc.get("when", {}).get("day", [1, 8])
	return int(days[-1]) <= int(state["day"])


const LAST_CHANCE := "Gone after today"


static func _scene_opt(state: Dictionary, all: Array, used: Array) -> Dictionary:
	# 这一局还没摆过的先上；都摆过了才轮回来（第一局头几天种类够就不重）
	var run: Array = state.get("run_shown", [])
	var not_yet: Array = all.filter(func(x): return not run.has(str(x["id"])))
	var scenes := fresh_first(state, not_yet if not not_yet.is_empty() else all)
	var weights: Array = scenes.map(func(x): return int(x.get("weight", 3)))
	var sc: Dictionary = scenes[RunRng.weighted(state, "map", weights)]
	used.append(str(sc["id"]))
	var who := str(sc.get("cast", [""])[0])
	var out := {"kind": KIND_EVENT, "place": str(sc.get("place", "当中")), "who": who, "name": str(sc.get("title", "")),
		"line": str(sc.get("stage", "")), "need": _need_hint(sc), "reward": _reward_hint(sc), "pay": {"scene": sc["id"]}}
	# 最后一步还摆着只开到今天的场面：牌上写一句（第六轮试玩二 9）
	if int(state.get("step", 1)) >= int(RunEconomy.e("steps")) and _ends_today(state, sc):
		out["last"] = LAST_CHANCE
	return out


## 没见过的优先；都见过了，只在最久没见的那几段里挑（审查二 剧情 11，统筹定）。
## 老存档只有 seen 没有 seen_last 的，当作第 0 局见过，算最久。
static func fresh_first(state: Dictionary, scenes: Array) -> Array:
	var ever: Array = state.get("seen_ever", [])
	var unseen := scenes.filter(func(x): return not ever.has(str(x["id"])))
	if not unseen.is_empty():
		return unseen
	var last: Dictionary = state.get("hist", {}).get("seen_last", {})
	var oldest := 1 << 30
	for x in scenes:
		oldest = mini(oldest, int(last.get(str(x["id"]), 0)))
	return scenes.filter(func(x): return int(last.get(str(x["id"]), 0)) == oldest)


## 第一局第三天教托付：固定是半截旧挡板（托付 7），这一天第一步就摆出来。
const TEACH_QUEST := 7


static func _teach_quest_due(state: Dictionary) -> bool:
	# 剧情线写了第一局第三天的主线 tutorial_menkan 时由它来发，这里不重复。
	return int(state.get("run_no", 1)) <= 1 and int(state["day"]) == 3 and not state["offered"].has(TEACH_QUEST) \
		and not RunQuests.by_n(TEACH_QUEST, state).is_empty() and RunScenesData.by_id("tutorial_menkan").is_empty()


static func _offer(state: Dictionary, used: Array) -> Dictionary:
	if not RunRules.unlocked(state, "quest"):
		return {}
	if _teach_quest_due(state) and not used.has("offer_%d" % TEACH_QUEST) and not _shown_today(state, "offer_%d" % TEACH_QUEST):
		used.append("offer_%d" % TEACH_QUEST)
		var q7 := RunQuests.by_n(TEACH_QUEST, state)
		return {"kind": KIND_EVENT, "place": RunPeople.place_of(str(q7["from"])), "who": str(q7["from"]), "name": "A delivery for you",
			"line": "%s is holding something." % RunWords.who_show(str(q7["from"])), "need": OFFER_NEED, "reward": _quest_pay(q7, true), "pay": {"offer": TEACH_QUEST}}
	if int(state.get("run_no", 1)) <= 1 and int(state["day"]) == 3:
		return {}
	var cands: Array = []
	for n in RunQuests.all():
		var q := RunQuests.by_n(int(n), state)
		var from := str(q.get("from", ""))
		var to := str(q.get("to", ""))
		if state["offered"].has(int(n)) or used.has("offer_%d" % int(n)) or used.has("offer_from_%s" % from) \
				or _shown_today(state, "offer_%d" % int(n)):
			continue
		if not state.get("cast", []).has(from):
			continue
		if to != "" and to != "没写" and to != "任选" and recipient(state, q).is_empty() and int(n) != 1:
			continue
		cands.append(int(n))
	if cands.is_empty():
		return {}
	var qn: int = RunRng.pick(state, "map", cands)
	used.append("offer_%d" % qn)
	var q2 := RunQuests.by_n(qn, state)
	used.append("offer_from_%s" % str(q2.get("from", "")))  # 同一步不出两个一样的「托你捎一样」
	return {"kind": KIND_EVENT, "place": RunPeople.place_of(str(q2["from"])), "who": str(q2["from"]), "name": "A delivery for you",
		"line": "%s is holding something." % RunWords.who_show(str(q2["from"])), "need": OFFER_NEED, "reward": _quest_pay(q2, true), "pay": {"offer": qn}}


## 去处卡上写清楚：need 是要你拿出什么（没有是空串），reward 是真给的报酬（没有是空串，界面就不写「奖励」）。
const OFFER_NEED := "Needs: an empty item to carry it in"


## 委托的报酬：交到时一共几枚金币，加一个强化。offer 为真时前面写「Deliver it to get」。
static func _quest_pay(q: Dictionary, offer: bool = false) -> String:
	var dn := str(RunSys.dent_info(str(q.get("dent", ""))).get("name", "")) if str(q.get("dent", "")) != "" else ""
	var t := Plural.of(RunVerbs.total_pay(q), "coin") + (" and the %s perk" % dn if dn != "" else "")
	return ("Deliver it to get " if offer else "Get ") + t


## 场面卡上的 need：选项里要你拿出来的东西（装委托、交出物品、花金币），挑最常见的一样写。
static func _need_hint(sc: Dictionary) -> String:
	for ch in sc.get("choices", []):
		for v in ch.get("now", []):
			match str(v.keys()[0]):
				"quest_in":
					return OFFER_NEED
				"lose_item":
					return "Needs: hand over an item"
	return ""


## 场面卡上的 reward：选项里真给的东西，只看种类（金币、物品、强化、木板、配件、升级），没有是空串。
static func _reward_hint(sc: Dictionary) -> String:
	var kinds: Array = []
	var coins := 0
	for ch in sc.get("choices", []):
		for v in ch.get("now", []):
			if str(v.keys()[0]) == "money":
				coins = maxi(coins, int(v["money"]))
	for ch in sc.get("choices", []):
		for v in ch.get("now", []):
			var k := str(v.keys()[0])
			var word := ""
			match k:
				"money":
					word = Plural.of(coins, "coin") if int(v[k]) > 0 else ""  # 写真数（qiwen/1013：只有 1 枚却写「金币」）
				"gain_item":
					word = "an item"
				"dent":
					word = "a perk"
				"tier_up":
					word = "a level up"
				"gain_plank":
					word = "a plank"
				"gain_part":
					word = "a part"
			if word != "" and not kinds.has(word):
				kinds.append(word)
	return ("May get: " + ", ".join(kinds)) if not kinds.is_empty() else ""
