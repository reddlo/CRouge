class_name RunAct
## 白天的动作：选提法、走去处、摊子、事、挑一件、铺板材、整理架子。都在状态副本上改，出错返回一句话。


static func handle(s: Dictionary, what: String, a: Dictionary) -> String:
	var hs: Array = RunSys.handles()
	var i := int(a.get("i", -1))
	if what == "fam":
		var opts: Array = s.get("fam_pick", {}).get("options", [])
		if i < 0 or i >= opts.size():
			return "No such kind"
		s["fam_pick"]["i"] = i
		return ""
	if bool(s.get("handle_fixed", false)):
		if what == "pick":
			return "This difficulty isn't open yet"
		s["handle"] = "plain"   # 头两局只有普通开局；这一页只是挑这一局开哪一类
		RunFlow._begin(s)
		return ""
	if what == "pick":
		if i < 0 or i > mini(int(s.get("rank_open", 0)), RunRules.rank_max()):
			return "This difficulty isn't open yet"
		s["rank"] = i
		return ""
	if i < 0 or i >= hs.size():
		return "No such start"
	var id := str(hs[i]["id"])
	if not s["unlocked"].has(id):
		return "Locked: %s" % hs[i].get("unlock", "")
	s["handle"] = id
	RunFlow._begin(s)
	return ""


static func go(s: Dictionary, i: int) -> String:
	var opts: Array = s["now"].get("options", [])
	if i < 0 or i >= opts.size():
		return "No such place"
	var o: Dictionary = opts[i]
	var pay: Dictionary = o["pay"]
	match str(o["kind"]):
		RunMap.KIND_SHOP:
			_enter_shop(s, str(pay["keeper"]), str(pay.get("fam", "")))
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
				RunEvents.start_delivery(s, int(pay["deliver"]), str(pay.get("quest", "")))
	return ""


static func _enter_shop(s: Dictionary, keeper: String, fam: String = "") -> void:
	s["phase"] = "shop"
	s["shop_day"] = int(s["day"])  # 这天进过摊（傍晚前不来货郎，14 第四节）
	if fam == "" and str(RunTraits.row(keeper).get("kind", "")) == "fam":
		fam = RunTraits.pick_fam(s, [])
	s["now"] = {"kind": "shop", "keeper": keeper, "rerolls": 0, "free_rerolls": 0, "goods": [], "after": [],
		"trait": RunTraits.of(s, keeper, fam)}
	if keeper == "倒倒":
		s["now"]["parts"] = RunDao.roll_parts(s)
	s["now"]["line"] = RunWords.stall_open(s, keeper)
	# 先触发这个摊子排着的后续，再算白送几次重看（审查二 骨架 7）
	RunLater.fire(s, "stall:%s" % keeper)
	RunLater.fire(s, "meet:%s" % keeper)
	s["now"]["free_rerolls"] = RunStalls.mod_v(s, keeper, "free_reroll")
	_restock(s, "")


static func _restock(s: Dictionary, fam: String) -> void:
	var keeper := str(s["now"]["keeper"])
	var n := RunEconomy.shop_goods_count(s) + RunStalls.mod_v(s, keeper, "goods")
	var goods: Array = []
	var tr: Dictionary = s["now"].get("trait", {})
	for g in RunStalls.filter_goods(s, keeper, RunPool.roll_goods(s, maxi(1, n), fam, tr)):
		var row := {"id": g["id"], "tier": int(g["tier"]), "sold": false,
			"price": RunTraits.price(tr, g, RunStalls.price(s, keeper, str(g["id"]), int(g["tier"])))}
		if bool(g.get("half", false)):
			row["half"] = true
		goods.append(row)
	RunStalls.first_off(s, keeper, goods)
	s["now"]["goods"] = goods


static func shop(s: Dictionary, what: String, a: Dictionary) -> String:
	match what:
		"leave":
			RunFlow.end_step(s)
			return ""
		"reroll":
			if bool(s["now"].get("peddler", false)):
				return "Can't reroll a peddler"
			if RunTraits.no_reroll(s):
				return "This shop doesn't reroll"
			var cost := RunEconomy.reroll_cost(s) if int(s["now"].get("free_rerolls", 0)) <= 0 else 0
			if cost == 0:
				s["now"]["free_rerolls"] = int(s["now"]["free_rerolls"]) - 1
			if cost > 0:
				var err := RunDay.pay(s, "reroll", cost)
				if err != "":
					return err
			s["now"]["rerolls"] = int(s["now"]["rerolls"]) + 1
			_restock(s, "")
			return ""
		"buy":
			if a.has("part"):
				return RunDao.buy_part(s, int(a["part"]))
			return _buy(s, int(a.get("i", -1)))
		"scrap":
			return RunDao.scrap(s, a)
		"unflaw":
			return RunDao.unflaw(s, a)
	return RunFlow.NOT_NOW


static func _buy(s: Dictionary, i: int) -> String:
	var goods: Array = s["now"]["goods"]
	if i < 0 or i >= goods.size():
		return "No such item for sale"
	var g: Dictionary = goods[i]
	if bool(g["sold"]):
		return "Sold"
	if RunShelf.free_cell(s, int(RunData.item(str(g["id"]))["cells"])) == 0 and not RunShelf.bag_free(s):
		return "No free slot"
	var err := RunDay.pay(s, "buy", int(g["price"]))
	if err != "":
		return err
	g = s["now"]["goods"][i]  # 付过钱状态换了一份，重新取
	var h := RunShelf.new_item(s, str(g["id"]), int(g["tier"]))
	RunShelf.place_new(s, h)
	g["sold"] = true
	var partners := RunSys.merge_partners(s, int(h["uid"])) if RunRules.unlocked(s, "merge") else []
	if not partners.is_empty():
		s["notes"].append("(You can merge %s: merge %d %d)" % [RunData.item(str(h["id"]))["name"], int(partners[0]), int(h["uid"])])
	return ""


static func event(s: Dictionary, what: String, a: Dictionary) -> String:
	var now: Dictionary = s["now"]
	if what == "choose":
		if bool(now.get("chosen", false)):
			return "You already picked"
		var err := RunEvents.choose(s, int(a.get("i", -1)))
		if err != "":
			return err
		if str(s["phase"]) != "event":
			return ""
		if now.get("reply") == null:
			RunFlow.end_step(s)
		return ""
	if not bool(now.get("chosen", false)):
		return "Pick one first"
	RunFlow.end_step(s)
	return ""


## 排着的后续：挑一件塞托付、铺板材、压一场小板。
static func run_after(s: Dictionary, nxt: Dictionary, rest: Array) -> void:
	match str(nxt["do"]):
		"quest_in":
			var q := RunQuests.by_n(int(nxt["quest"]), s)
			var opts: Array = RunVerbs.empty_bellies(s).filter(func(u): return RunSys.can_accept(s, int(u), str(q.get("id", "")))) + RunVerbs.hook_slots(s)
			s["phase"] = "pick"
			s["now"] = {"kind": "pick", "ask": "Pick an empty item to carry: %s" % q.get("name", "delivery"), "pick_kind": "item",
				"options": opts, "skip": true, "then": nxt, "after": rest}
		"plank":
			enter_plank(s, false, rest)
		"dent_pick":
			RunBonds.enter_dent_pick(s, int(nxt["uid"]), str(nxt["quest"]), rest)
			s["now"]["then"]["reply"] = bool(nxt.get("reply", false))
			s["now"]["then"]["to"] = str(nxt.get("to", ""))
		"plank_one":
			RunPlanks.enter(s, [{"id": str(nxt["id"]), "price": 0}], false, rest)
		"rack":
			RunNight.back_to_rack(s)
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
		if RunEvents.back_from_pick(s):
			return ""  # 事件里挑一件：算了，回到选项（审查四 1）
		if not bool(now.get("skip", false)) and not now.get("options", []).is_empty():
			return "You can't skip this"
		RunFlow.end_step(s)  # 候选空了的挑选页总能退出去，不卡死一局
		return ""
	var opts: Array = now["options"]
	var i := int(a.get("i", -1))
	if i < 0 or i >= opts.size():
		return RunSys.NO_ITEM
	var then: Dictionary = now["then"]
	if str(then["do"]) == "deliver_dent":
		var rest: Array = now.get("after", [])
		s["now"] = {"after": rest}
		var res := RunVerbs.deliver(s, int(then["uid"]), str(then["quest"]), str(opts[i]), str(then.get("to", "")))
		if res == "" and bool(then.get("reply", false)):
			RunEvents.deliver_page(s, int(then["uid"]), str(then["quest"]), rest, str(then.get("to", "")))  # 挑完了才出收的人的话
			return ""
		RunFlow.end_step(s)
		return ""
	if str(then["do"]) == "bind":
		RunEvents.after_pick(s, int(opts[i]))
		if str(s["phase"]) == "pick":
			return ""  # 还有一件要挑
		if s["now"].get("reply") == null:
			RunFlow.end_step(s)
		return ""
	if str(then["do"]) == "quest_in":
		var err := RunVerbs.quest_in(s, int(opts[i]), int(then["quest"]))
		if err != "":
			return err
		_due_from_story(s, int(opts[i]), int(then["quest"]))
		if then.get("defer") is Dictionary:
			RunEvents.run_deferred(s, then["defer"])
		s["notes"].append("Packed: %s" % RunQuests.by_n(int(then["quest"]), s).get("name", ""))
		if then.get("reply") is Dictionary:
			# 挑完了才轮到对方说话（13 第 12 条）
			var rest: Array = now.get("after", [])
			s["phase"] = "event"
			s["now"] = {"kind": "reply_only", "reply": then["reply"], "chosen": true, "after": rest, "bind": then.get("bind", {})}
			return ""
	RunFlow.end_step(s)
	return ""


## 期限照嘴上说的天数（剧情那份），牌子和话用同一个数，每过一晚减一（13 第 11 条）；一天的按两天。
static func _due_from_story(s: Dictionary, uid: int, qn: int) -> void:
	var days := int(RunQuests.by_n(qn, s).get("days", 0))
	if days <= 0:
		return
	days = maxi(2, days)
	for r in s["quests"]:
		if int(r["uid"]) == uid and int(r.get("n", 0)) == qn:
			r["due"] = int(r["since"]) + days


## 板材三选一。正式的 84 块归功能系统；没到之前用 data/run/planks.json 的几块占位（战斗里还不生效）。
static func enter_plank(s: Dictionary, morning: bool = true, rest: Array = []) -> void:
	RunPlanks.enter(s, RunPlanks.options(s), morning, rest)


static func organize(s: Dictionary, what: String, a: Dictionary) -> String:
	match what:
		"move":
			return RunShelf.move(s, int(a.get("uid", 0)), int(a.get("cell", 0)))
		"arrange":
			return RunShelf.arrange(s, a.get("order", []), int(a.get("start", 0)))
		"bag":
			return RunShelf.to_bag(s, int(a.get("uid", 0)))
		"sell":
			return RunShelf.sell(s, int(a.get("uid", 0)))
		"merge":
			# a 是拿起来的，b 是放上去的那件：合出来的留在玩家放下的地方（b 的位置，架上或背包），统筹 12-27
			if not RunRules.unlocked(s, "merge"):
				return RunRules.lock_text(s, "merge")  # 13 第 14 条；14 第三节写第几天开
			var ma := int(a.get("a", 0))
			var mb := int(a.get("b", 0))
			var at: String = RunShelf.find(s, mb)["where"]
			var cell_b := int(RunShelf.get_item(s, mb).get("cell", 0))
			var err := RunSys.merge(s, ma, mb, a.get("dents", []))
			if err != "":
				return err
			return _place_merged(s, ma, at, cell_b)
		"nest":
			return RunSys.nest(s, int(a.get("uid", 0)), int(a.get("into", 0)))
		"take_out":
			return RunSys.take_out(s, int(a.get("uid", 0)))
		"swap_part":
			if a.has("from") and str(s["phase"]) != "shop":
				return RunDao.ONLY_DAO
			return RunDao.swap(s, a)
	return RunFlow.NOT_NOW


## 合出来的那件挪到 b 原来的位置：b 在架上就放回那一格（放不下就留在原处或进背包），b 在背包就进背包。
static func _place_merged(s: Dictionary, uid: int, at: String, cell: int) -> String:
	var h := RunShelf.get_item(s, uid)
	if h.is_empty():
		return ""
	if at == "bag":
		return RunShelf.to_bag(s, uid) if RunShelf.find(s, uid)["where"] == "shelf" else ""
	if at == "shelf" and RunShelf.fits(s, cell, RunShelf.cells_of(h), uid):
		RunShelf._put_on_shelf(s, uid, cell)
	return ""
