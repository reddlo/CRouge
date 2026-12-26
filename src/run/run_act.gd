class_name RunAct
## 白天的动作：选提法、走去处、摊子、事、挑一件、铺板材、整理架子。都在状态副本上改，出错返回一句话。


static func handle(s: Dictionary, what: String, a: Dictionary) -> String:
	var hs: Array = RunData.get_all()["handles"]
	var i := int(a.get("i", -1))
	if what == "pick":
		if i < 0 or i > mini(int(s.get("rank_open", 0)), RunRules.rank_max()):
			return "这一阶还没开"
		s["rank"] = i
		return ""
	if i < 0 or i >= hs.size():
		return "没有这种提法"
	var id := str(hs[i]["id"])
	if not s["unlocked"].has(id):
		return "还没解锁：%s" % hs[i].get("unlock", "")
	s["handle"] = id
	RunFlow._begin(s)
	return ""


static func go(s: Dictionary, i: int) -> String:
	var opts: Array = s["now"].get("options", [])
	if i < 0 or i >= opts.size():
		return "没有这个去处"
	var o: Dictionary = opts[i]
	var pay: Dictionary = o["pay"]
	match str(o["kind"]):
		RunMap.KIND_SHOP:
			_enter_shop(s, str(pay["keeper"]))
		RunMap.KIND_WILD:
			s["phase"] = "wild"
			s["now"] = {"kind": "wild", "options": [o], "after": []}
		RunMap.KIND_EVENT:
			s["phase"] = "event"
			if pay.has("scene"):
				for sc in RunData.get_all()["scenes"]:
					if str(sc["id"]) == str(pay["scene"]):
						RunEvents.start_scene(s, sc)
			elif pay.has("offer"):
				RunEvents.start_offer(s, int(pay["offer"]))
			else:
				RunEvents.start_delivery(s, int(pay["deliver"]))
	return ""


static func _enter_shop(s: Dictionary, keeper: String) -> void:
	s["phase"] = "shop"
	s["now"] = {"kind": "shop", "keeper": keeper, "rerolls": 0, "free_rerolls": RunStalls.mod_v(s, keeper, "free_reroll"), "goods": [], "after": []}
	RunLater.fire(s, "stall:%s" % keeper)
	RunLater.fire(s, "meet:%s" % keeper)
	_restock(s, "")


static func _restock(s: Dictionary, fam: String) -> void:
	var keeper := str(s["now"]["keeper"])
	var n := RunEconomy.shop_goods_count(s) + RunStalls.mod_v(s, keeper, "goods")
	var goods: Array = []
	for g in RunStalls.filter_goods(s, keeper, RunPool.roll_goods(s, maxi(1, n), fam)):
		goods.append({"id": g["id"], "tier": int(g["tier"]), "sold": false, "price": RunStalls.price(s, keeper, str(g["id"]), int(g["tier"]))})
	RunStalls.first_off(s, keeper, goods)
	s["now"]["goods"] = goods


static func shop(s: Dictionary, what: String, a: Dictionary) -> String:
	match what:
		"leave":
			RunFlow.end_step(s)
			return ""
		"reroll":
			var cost := RunEconomy.reroll_cost(s) if int(s["now"].get("free_rerolls", 0)) <= 0 else 0
			if cost == 0:
				s["now"]["free_rerolls"] = int(s["now"]["free_rerolls"]) - 1
			if int(s["money"]) < cost:
				return "块不够"
			s["money"] = int(s["money"]) - cost
			s["spent"] = int(s["spent"]) + cost
			s["now"]["rerolls"] = int(s["now"]["rerolls"]) + 1
			_restock(s, "")
			return ""
		"buy":
			return _buy(s, int(a.get("i", -1)))
	return "现在不能这样"


static func _buy(s: Dictionary, i: int) -> String:
	var goods: Array = s["now"]["goods"]
	if i < 0 or i >= goods.size():
		return "没有这件货"
	var g: Dictionary = goods[i]
	if bool(g["sold"]):
		return "卖掉了"
	if int(s["money"]) < int(g["price"]):
		return "块不够"
	var h := RunShelf.new_item(s, str(g["id"]), int(g["tier"]))
	var why := RunShelf.place_new(s, h)
	if why != "":
		s["next_uid"] = int(s["next_uid"]) - 1
		return why
	s["money"] = int(s["money"]) - int(g["price"])
	s["spent"] = int(s["spent"]) + int(g["price"])
	g["sold"] = true
	var twin := RunShelf.twin_of(s, h)
	if twin != 0 and RunRules.unlocked(s, "merge"):
		s["notes"].append("可以合：%s 两件同档（merge %d %d）" % [RunData.item(str(h["id"]))["name"], twin, int(h["uid"])])
	return ""


static func event(s: Dictionary, what: String, a: Dictionary) -> String:
	var now: Dictionary = s["now"]
	if what == "choose":
		if bool(now.get("chosen", false)):
			return "已经选过了"
		var err := RunEvents.choose(s, int(a.get("i", -1)))
		if err != "":
			return err
		if str(s["phase"]) != "event":
			return ""
		if now.get("reply") == null:
			RunFlow.end_step(s)
		return ""
	if not bool(now.get("chosen", false)):
		return "先选一个"
	RunFlow.end_step(s)
	return ""


## 排着的后续：挑一件塞托付、铺板材、压一场小板。
static func run_after(s: Dictionary, nxt: Dictionary, rest: Array) -> void:
	match str(nxt["do"]):
		"quest_in":
			var opts := RunVerbs.empty_bellies(s)
			var q := RunQuests.by_n(int(nxt["quest"]))
			s["phase"] = "pick"
			s["now"] = {"kind": "pick", "ask": "挑一件肚空着的，塞进%s" % q.get("name", "托付"), "pick_kind": "item",
				"options": opts, "skip": true, "then": nxt, "after": rest}
		"plank":
			enter_plank(s, false, rest)
		"wild":
			var o := RunMap._wild(s)
			o["i"] = 0
			s["phase"] = "wild"
			s["now"] = {"kind": "wild", "options": [o], "after": rest, "forced": true}
		_:
			s["now"]["after"] = rest
			RunFlow.end_step(s)


static func pick(s: Dictionary, what: String, a: Dictionary) -> String:
	var now: Dictionary = s["now"]
	if what == "leave":
		if not bool(now.get("skip", false)):
			return "这一步跳不过去"
		RunFlow.end_step(s)
		return ""
	var opts: Array = now["options"]
	var i := int(a.get("i", -1))
	if i < 0 or i >= opts.size():
		return "没有这一件"
	var then: Dictionary = now["then"]
	if str(then["do"]) == "bind":
		RunEvents.after_pick(s, int(opts[i]))
		if s["now"].get("reply") == null:
			RunFlow.end_step(s)
		return ""
	if str(then["do"]) == "quest_in":
		var err := RunVerbs.quest_in(s, int(opts[i]), int(then["quest"]))
		if err != "":
			return err
		s["notes"].append("%s收进了肚里" % RunQuests.by_n(int(then["quest"])).get("name", ""))
	RunFlow.end_step(s)
	return ""


## 板材三选一。正式的 84 块归功能系统；没到之前用 data/run/planks.json 的几块占位（战斗里还不生效）。
static func enter_plank(s: Dictionary, morning: bool = true, rest: Array = []) -> void:
	var all: Array = RunData.get_all()["planks"]
	var laid: Array = s["planks"].map(func(p): return str(p["id"]))
	var cands: Array = all.filter(func(p): return not laid.has(str(p["id"])))
	cands = RunRng.shuffled(s, "event", cands).slice(0, 3)
	var opts: Array = []
	for p in cands:
		opts.append({"id": p["id"], "name": p["name"], "text": p["text"], "seg": 1 + RunRng.roll(s, "event", 3)})
	if opts.is_empty():
		if morning:
			RunFlow.enter_map(s)
		else:
			s["now"] = {"after": rest}
			RunFlow.end_step(s)
		return
	s["phase"] = "plank"
	s["now"] = {"kind": "plank", "options": opts, "after": rest, "morning": morning}


static func plank(s: Dictionary, i: int) -> String:
	var opts: Array = s["now"].get("options", [])
	if opts.is_empty():
		return "没有板材可铺"
	if i < 0 or i >= opts.size():
		return "没有这一块"
	s["planks"].append({"id": opts[i]["id"], "seg": int(opts[i]["seg"])})
	if bool(s["now"].get("morning", false)):
		RunFlow.enter_map(s)
	else:
		RunFlow.end_step(s)
	return ""


static func organize(s: Dictionary, what: String, a: Dictionary) -> String:
	match what:
		"move":
			return RunShelf.move(s, int(a.get("uid", 0)), int(a.get("cell", 0)))
		"bag":
			return RunShelf.to_bag(s, int(a.get("uid", 0)))
		"sell":
			return RunShelf.sell(s, int(a.get("uid", 0)))
		"merge":
			var ha := RunShelf.get_item(s, int(a.get("a", 0)))
			if bool(ha.get("quest_dead", false)):
				return "长死了，升不了档"
			return RunShelf.merge(s, int(a.get("a", 0)), int(a.get("b", 0)), a.get("dents", []))
		"nest":
			return RunShelf.nest(s, int(a.get("uid", 0)), int(a.get("into", 0)))
		"take_out":
			return RunShelf.take_out(s, int(a.get("uid", 0)))
	return "现在不能这样"
