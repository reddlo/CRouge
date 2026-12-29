class_name RunView
## 画面数据（契约 4-run 第 2 节）：这一刻画面上该有的一切。界面只读这个，不读状态。


static func build(s: Dictionary) -> Dictionary:
	var phase := str(s["phase"])
	var v := {"phase": phase, "top": top(s), "shelf": shelf(s), "bag": bag(s), "body": {}, "can": can(s), "quests": quests(s)}
	if not RunRules.unlocked(s, "merge") and _has_twins(s):
		v["shelf"]["merge_hint"] = "Merge: " + RunRules.lock_text(s, "merge")
	if int(s["day"]) > 0:
		var side := RunFoes.my_side(s)
		v["shelf"]["live"] = RunLive.cards(s)
		# 引擎给的词脚注 terms 带进物品卡片（13 第三节第 3 条）
		for c in v["shelf"]["items"]:
			for lc in v["shelf"]["live"]:
				if not bool(lc.get("plank", false)) and int(lc.get("cell", -9)) == int(c["cell"]):
					c["terms"] = lc.get("terms", [])
					c["lines"] = lc.get("lines", c["lines"])  # 架上的卡用实算那一份，和 live 同一句
					c["says"] = lc.get("says", c.get("says", []))
		v["top"]["arms"] = side.get("arms", [1, 2, 3])
	v["top"]["money_pressure"] = RunLive.money_pressure(s)
	match phase:
		"handle":
			v["body"] = _handle(s)
		"map":
			v["body"] = _map(s)
			if int(s["day"]) == 1 and int(s["step"]) == 1:
				v["body"]["opening"] = RunWords.opening().get("first_screen", [])
		"shop":
			v["body"] = _shop(s)
		"event":
			v["body"] = RunEvents.body(s)
		"pick":
			v["body"] = _pick(s)
		"plank":
			v["body"] = RunPlanks.view(s)
		"wild":
			v["body"] = _wild(s)
		"rack":
			v["body"] = _rack(s)
		"battle":
			v["body"] = _battle(s)
		"result":
			v["body"] = _result(s)
		"night":
			var hist: Array = s.get("history", [])
			var w := int(hist[-1]["winner"]) if not hist.is_empty() else -1
			v["body"] = {"won": "win" if w == 0 else ("lose" if w == 1 else "draw"), "gains": s["now"]["gains"], "events": s["now"]["events"], "tomorrow": s["now"]["tomorrow"],
				"tomorrow_lines": str(s["now"]["tomorrow"]).split("\n"), "acquaint": RunBonds.view(s),
				# 结算页右边放今晚对手的大立绘和它一句话（话和胜负页同一句：now.foe_say，剧情线 v2-story 结算时挑定）
				"foe": str(s["now"].get("foe_name", "")) if str(s["now"].get("foe_kind", "")) == "住户" else "",
				"foe_say": (s["now"].get("foe_say", {}) as Dictionary).duplicate() if s["now"].get("foe_say") is Dictionary else {}}
		"end":
			v["body"] = _end(s)
	v["top"]["news"] = _news(s, v["body"])
	v["top"]["opens"] = RunRules.opens(s)
	v["top"]["money_note"] = RunWords.money_cap_note(s)
	v["top"]["morning"] = s.get("morning", null)
	var belly_lock: Variant = RunRules.lock_text(s, "nest") if not RunRules.unlocked(s, "nest") else null
	for where in ["shelf", "bag"]:
		for c in v[where]["items"]:
			c["belly_lock"] = belly_lock  # 肚子还没开时卡上那一格写「第三天开」（14 第三节）
	# 画面数据是自己的一份：战斗页、傍晚页的 body 原来直接拿状态里的字典，下面藏缺陷、界面往卡片里添字都会改到存档上（深查 1）
	v = v.duplicate(true)
	if not RunRules.unlocked(s, "flaw"):
		_hide_flaw(v)  # 没教到毛病：卡片不亮毛病（原话照旧在说明里）
	return v


## 要告诉玩家的话（契约四 2.3）：本页 body 里已经写着的不重复。
static func _news(s: Dictionary, body: Dictionary) -> Array:
	var here := JSON.stringify(body)
	var out: Array = []
	for n in s.get("news", []):
		if not here.contains(str(n["text"])):
			out.append({"who": str(n["who"]), "text": str(n["text"]), "kind": str(n.get("kind", "later"))})
	return out


static func _hide_flaw(v: Variant) -> void:
	if v is Dictionary:
		if v.has("flaw") and v.has("lines"):
			v["flaw"] = null
		for k in v:
			_hide_flaw(v[k])
	elif v is Array:
		for x in v:
			_hide_flaw(x)


static func can(s: Dictionary) -> Array:
	var out: Array = RunFlow.CAN.get(str(s["phase"]), []).duplicate()
	var now: Dictionary = s.get("now", {})
	match str(s["phase"]):
		"event":
			out = (["next"] if bool(now.get("chosen", false)) else ["choose"]) + RunFlow.ORGANIZE
		"pick":
			var back: bool = str(now.get("then", {}).get("do", "")) == "bind" or now.get("options", []).is_empty()
			if not bool(now.get("skip", false)) and not back:
				out.erase("leave")
		"handle":
			if (s.get("fam_pick", {}) as Dictionary).get("options", []).is_empty():
				out.erase("fam")
			if bool(s.get("handle_fixed", false)):
				out.erase("pick")
		"night":
			if now.get("acquaint", []).is_empty():
				out.erase("acquaint")
		"end":
			if bool(now.get("done", false)):
				out = []
			elif str(now.get("ending", "")) != "" or not bool(now.get("won", false)):
				out = ["next"]
			elif now.get("choices", []).is_empty():
				out = ["pick"] if not (s["shelf"].is_empty() and s["bag"].is_empty()) else ["next"]
			else:
				out = ["pick", "choose"]
	if s["shelf"].is_empty() and s["bag"].is_empty():
		for k in ["move", "bag", "sell", "merge", "nest", "take_out"]:
			out.erase(k)
	if str(s["phase"]) == "shop" and (bool(s["now"].get("peddler", false)) or RunTraits.no_reroll(s)):
		out.erase("reroll")
	if str(s["phase"]) == "rack" and RunNight.deliver_list(s).is_empty():
		out.erase("deliver")  # 今晚的对手不是收件人，没有能当面交的
	if not RunRules.unlocked(s, "merge"):
		out.erase("merge")
	if not RunRules.unlocked(s, "nest"):
		out.erase("nest")
		out.erase("take_out")
	var can_fit := RunRules.unlocked(s, "swap") or RunRules.unlocked(s, "lining")
	if not can_fit or (s.get("loose", []).is_empty() and not (RunDao.is_dao(s) and RunRules.unlocked(s, "swap"))):
		out.erase("swap_part")
	if not RunDao.is_dao(s) or not RunRules.unlocked(s, "scrap"):
		out.erase("scrap")
	if not RunDao.is_dao(s) or not RunRules.unlocked(s, "flaw"):
		out.erase("unflaw")
	return out


static func top(s: Dictionary) -> Dictionary:
	var steps := int(RunEconomy.e("steps"))
	var step := int(s.get("step", 0))
	var sky := 0.0
	var wild_fight := str(s.get("now", {}).get("kind", "")) == "wild" and ["battle", "result"].has(str(s["phase"]))
	match str(s["phase"]) if not wild_fight else "":
		"rack", "battle", "result":
			sky = 0.95
		"night", "end":
			sky = 1.0
		_:
			sky = clampf(float(step - 1) / float(steps + 1), 0.0, 1.0)
	var t: Dictionary = s.get("tonight", {})
	# 今晚的对手早上就抽定了，第 1 步起就给全（17 第二节 3）
	var tonight := {"name": "", "kind": "", "hint": ""}
	if not t.is_empty() and int(s.get("day", 0)) > 0:
		tonight = foe_card(s)
	var op := RunWords.opening()
	return {"lost_text": str(op.get("top_lost", "Lost {lost}/3 nights")).replace("{lost}", str(int(s["high"]))), "day": int(s["day"]), "step": mini(step, steps), "steps": steps, "money": int(s["money"]), "spendable": RunDay.spendable(s), "spent_today": int(s.get("spent", 0)), "high": int(s["high"]),
		"high_max": int(RunEconomy.e("high_max")), "last_night": int(s["day"]) >= int(RunEconomy.e("days")), "sky": snappedf(sky, 0.01), "tonight": tonight,
		"handle": str(s.get("handle", "")), "rank": int(s.get("rank", 0)), "fams": s.get("fams", []), "fam5": str(s.get("fam5", "")),
		"fam_cards": (s.get("fams", []) + ([s["fam5"]] if str(s.get("fam5", "")) != "" else [])).map(func(f): return RunPool.fam_info(str(f)))}


static func shelf(s: Dictionary) -> Dictionary:
	var items: Array = []
	for h in s["shelf"]:
		items.append(_card(s, h))
	return {"cells": RunRules.shelf_cells(s) if int(s["day"]) > 0 else 0, "items": items, "planks": _laid(s),
		"segs": _seg_labels(s), "arms": RunRules.arms(s)}


static func bag(s: Dictionary) -> Dictionary:
	var items: Array = []
	for h in s["bag"]:
		items.append(_card(s, h))
	return {"cells": RunRules.bag_cells(s) if int(s["day"]) > 0 else 0, "items": items, "loose": RunDao.loose_view(s), "loose_max": RunSys.LOOSE_MAX}


static func _card(s: Dictionary, h: Dictionary) -> Dictionary:
	var partners: Array = RunSys.merge_partners(s, int(h["uid"])) if RunRules.unlocked(s, "merge") else []
	var c := RunCards.card(h, {"partners": partners, "side": RunCards.side_of(s), "state": s,
		"sell": RunTraits.sell_bonus(s, h, RunEconomy.sell_value(h))})  # 当铺多给的那 1 金币也算进卖价（审查三 11）
	c["tonight_only"] = bool(h.get("tonight_only", false))
	c["bench"] = bool(h.get("bench", false))
	for r in s.get("quests", []):
		if int(r["uid"]) == int(h["uid"]) and int(r["due"]) > 0:
			if c.get("belly") is Dictionary:
				c["belly"]["left"] = int(r["due"]) - int(s["day"])
	c["dead"] = bool(h.get("quest_dead", false))
	return c


static func _laid(s: Dictionary) -> Array:
	var out: Array = []
	var table: Dictionary = SysData.db().get("planks", {})
	for p in s["planks"]:
		var row: Dictionary = table.get(str(p["id"]), {})
		out.append({"id": p["id"], "name": str(row.get("name", p["id"])), "text": RunWords.plank_text(s, str(p["id"])), "seg": int(p["seg"])})
	return out


static func _handle(s: Dictionary) -> Dictionary:
	var opts: Array = []
	var hs: Array = RunSys.handles()
	for i in hs.size():
		var h: Dictionary = hs[i]
		var locked: bool = not s["unlocked"].has(str(h["id"]))
		var unlock := str(h.get("unlock", "")) if locked else ""
		var need: Variant = h.get("need")
		if locked and need is Dictionary:
			# 累计到哪儿了（重玩 2）：写在解锁那句后面
			unlock += " (%d/%d so far" % [mini(int(s.get("tally", {}).get(str(need["key"]), 0)), int(need["n"])), int(need["n"])]
			unlock += ", %s played)" % Plural.of(int(s.get("run_no", 1)) - 1, "run") if int(need.get("or_runs", 0)) > 0 else ")"
		# 重玩 4：这种开局打赢过的最高一档（没赢过是 -1）
		var best := int(s.get("handle_best", {}).get(str(h["id"]), -1)) if s.get("handle_best") is Dictionary else -1
		opts.append({"i": i, "id": h["id"], "name": h["name"], "text": h["text"] if not locked else "", "locked": locked, "unlock": unlock, "best": best})
	var ranks: Array = []
	for r in RunData.get_all()["ranks"]:
		ranks.append({"rank": int(r["rank"]), "text": str(r["text"]), "locked": int(r["rank"]) > int(s.get("rank_open", 0))})
	var out := {"options": opts, "rank": int(s["rank"]), "rank_max": RunRules.rank_max(), "ranks": ranks}
	if bool(s.get("handle_fixed", false)):
		out["options"] = opts.filter(func(o): return str(o["id"]) == "plain")
	# 这一局一定开哪一类（重玩诊断 1）：三类各一句话、三件招牌；new 上一局没开过，few 图鉴里见得最少
	var fp: Dictionary = s.get("fam_pick", {}) if s.get("fam_pick") is Dictionary else {}
	var fams: Array = []
	for i in (fp.get("options", []) as Array).size():
		var o: Dictionary = fp["options"][i]
		var info := RunPool.fam_info(str(o["fam"]))
		info["i"] = i
		info["new"] = bool(o.get("new", false))
		info["few"] = bool(o.get("few", false))
		info["items"] = (info["show"] as Array).map(func(id): return RunCards.card({"uid": 0, "id": str(id), "tier": 0, "cell": 0}))
		fams.append(info)
	if not fams.is_empty():
		out["fams"] = fams
		out["fam_i"] = int(fp.get("i", 0))
	return out


static func _map(s: Dictionary) -> Dictionary:
	var opts: Array = []
	for o in s["now"]["options"]:
		# 路口卡片的字也过一遍填字：填不出的整句不出（审查二 骨架 9、剧情 5）
		var line := RunEvents.fill(s, str(o["line"]), o.get("pay", {}).get("bind", {}))
		var v := {"i": o["i"], "kind": o["kind"], "place": o["place"], "who": o["who"], "name": o["name"], "line": line, "reward": o["reward"],
			"weight": str(o.get("weight", "")), "need": str(o.get("need", "")), "last": str(o.get("last", "")), "deliver": o.get("pay", {}).has("deliver")}
		if str(o["kind"]) == RunMap.KIND_WILD:
			v["loot"] = [loot_card(s, o["pay"]["loot"])]
			v["money"] = int(o["pay"]["money"])
		opts.append(v)
	return {"options": opts}


static func _shop(s: Dictionary) -> Dictionary:
	var now: Dictionary = s["now"]
	var goods: Array = []
	var owned := RunPool.owned_names(s)
	for g in now["goods"]:
		var h := {"uid": 0, "id": g["id"], "tier": int(g["tier"])}
		# 价签写实付价，和 act 走同一个算价（Day.pay）：先减价，再和花得出去的比（审查二 骨架 7）
		var q := quote(s, "buy", int(g["price"])) if not bool(g["sold"]) else {"price": int(g["price"]), "ok": false, "why": "Sold"}
		goods.append({"half": bool(g.get("half", false)), "card": RunCards.card(h, {"price": int(q["price"]), "partners": partners_for(s, h)}), "price": int(q["price"]),
			"list_price": int(g["price"]), "sold": bool(g["sold"]), "lock": false, "ok": bool(q["ok"]) and not bool(g["sold"]),
			"why": str(q["why"])})
	var keeper := str(now["keeper"])
	var parts: Array = []
	for i in now.get("parts", []).size():
		var p: Dictionary = now["parts"][i]
		parts.append({"i": i, "id": p["id"], "name": p["name"], "slot": p["slot"], "text": SysText.part_text(str(p["id"])), "price": int(p["price"]), "sold": bool(p["sold"])})
	var reroll := {"price": 0, "ok": true, "why": ""} if int(now.get("free_rerolls", 0)) > 0 else quote(s, "reroll", RunEconomy.reroll_cost(s))
	var peddler := bool(now.get("peddler", false))
	var no_reroll := RunTraits.no_reroll(s)
	return {"who": keeper, "line": str(now.get("line", "")), "money_note": RunWords.money_note(s), "goods": goods,
		"reroll": 0 if peddler else int(reroll["price"]),
		"reroll_list": RunEconomy.reroll_cost(s), "reroll_ok": bool(reroll["ok"]) and not peddler and not no_reroll,
		"reroll_why": "Can't reroll a peddler" if peddler else ("This shop doesn't reroll" if no_reroll else str(reroll["why"])),
		"parts": parts, "service": RunDao.service_view(s), "peddler": peddler, "trait": str(now.get("trait", {}).get("text", ""))}


## 这一下真要付多少、付不付得起：问 Day.pay 同一个算价，不改状态。
static func quote(s: Dictionary, what: String, base: int) -> Dictionary:
	var r := Day.pay(RunDay._light(s), what, base)
	return {"price": int(r["price"]), "ok": bool(r["ok"]), "why": str(r["error"])}


static func _pick(s: Dictionary) -> Dictionary:
	var now: Dictionary = s["now"]
	var opts: Array = []
	var arr: Array = now["options"]
	for i in arr.size():
		if str(now.get("pick_kind", "")) == "dent":
			var di := RunSys.dent_info(str(arr[i])) if str(arr[i]) != "skip" else {"name": "No perk"}
			opts.append({"i": i, "uid": 0, "id": str(arr[i]), "name": str(di["name"]), "ok": true, "why": ""})
			continue
		var h := RunShelf.get_item(s, int(arr[i]))
		opts.append({"i": i, "uid": int(arr[i]), "name": str(RunData.item(str(h.get("id", ""))).get("name", "")), "ok": true, "why": ""})
	return {"ask": now["ask"], "kind": now.get("pick_kind", "item"), "options": opts, "skip": bool(now.get("skip", false)) or str(now.get("then", {}).get("do", "")) == "bind" or now.get("options", []).is_empty()}


static func _foe_cards(items: Array) -> Array:
	var out: Array = []
	for u in items:
		out.append(RunCards.card({"uid": 0, "id": u["id"], "tier": int(u["tier"]), "cell": int(u["cell"])}))
	return out


static func _wild(s: Dictionary) -> Dictionary:
	var opts: Array = []
	for o in s["now"]["options"]:
		opts.append({"i": o["i"], "name": o["name"], "line": o["line"], "shelf": _foe_cards(o["pay"]["foe"]["items"]),
			"loot": [loot_card(s, o["pay"]["loot"])], "money": int(o["pay"]["money"]),
			"weight": str(o.get("weight", "")) if o.has("weight") else RunFoes.wild_weight(s, {"name": o["name"]}, o["pay"]["foe"])})  # 简单／普通／困难，和路口同一份
	return {"options": opts}


static func _rack(s: Dictionary) -> Dictionary:
	var out := _rack_body(s)
	var foe: Dictionary = out["foe"]
	for c in foe["shelf"]:
		for lc in foe.get("live", []):
			if not bool(lc.get("plank", false)) and int(lc.get("cell", -9)) == int(c["cell"]):
				c["terms"] = lc.get("terms", [])
	return out


static func _rack_body(s: Dictionary) -> Dictionary:
	var t: Dictionary = s["tonight"]
	var need := need_diff(s)
	var div := maxi(1, int(RunData.rules().get("nail_div", 4)))
	var nails := int(RunFoes.opts(s, true).get("nails", 0))
	return {"foe": foe_card(s), "nail_step": ceili(float(need) / div), "nail_all": ceili(float(need * nails) / div),
		"nail_secs": int(RunData.rules().get("nail_deadline", 340)) / 10, "planks": _laid(s), "warn": RunWarn.hints(s, t), "money_note": RunWords.money_note(s),
		"deliver": RunNight.deliver_list(s), "need_diff": need, "nails": nails,
		"need_text": "Be %d heavier to fill tonight. Less as water rises." % need}


## 今晚的对手，一份给白天的「看今晚的对手」和战前页共用（17 第二节 3）：名字、来历、招、整排架子、实算的卡。
static func foe_card(s: Dictionary) -> Dictionary:
	var t: Dictionary = s.get("tonight", {})
	if t.is_empty():
		return {}
	return {"name": t["name"], "who": t["name"], "show": RunWords.who_show(str(t["name"])), "kind": t["kind"],
		"origin": t.get("origin", ""), "hint": str(t.get("hint", "")), "shelf": _foe_cards(t["items"]),
		"live": PhraseLive.side_cards(RunFoes.foe_side(s, t)), "trick": str(t.get("trick", "")),
		"planks": [], "line": t.get("line", ""), "money": int(RunFoes.foe_side(s, t).get("money", 0))}   # 对手自己的钱（卡上「它每有 1 金币」）


## 今晚一开场要比对方重多少才能装水：当晚的离水线（第 8 天、难度阶、开关改过的都算进 RunFoes.opts）。
static func need_diff(s: Dictionary) -> int:
	return int(RunFoes.opts(s, true).get("line", 0))


static func _battle(s: Dictionary) -> Dictionary:
	var now: Dictionary = s["now"]
	return {"me": now["me"], "foe": now["foe"], "opts": now["opts"], "kind": now["kind"], "foe_name": now["foe_name"],
		"me_cards": now.get("me_cards", []), "foe_cards": now.get("foe_cards", [])}


## 战后页只留胜负、拿到什么、还能输几次（15 第五节）。重压撤了；旧存档停在重压那场的，什么也不给。
static func _result(s: Dictionary) -> Dictionary:
	var now: Dictionary = s["now"]
	var sum: Dictionary = now["sum"]
	var won := int(sum["winner"]) == 0
	var gain := {}
	if now.get("orig") != null:
		gain = {}
	elif str(now["kind"]) == "wild" and won:
		gain = {"money": int(now["money"]), "items": [loot_card(s, now["loot"])]}
	elif str(now["kind"]) == "night":
		gain = {"money": int(RunEconomy.e("water_win")) if won else 0}
	var lost_now := 1 if str(now["kind"]) == "night" and int(sum["winner"]) == 1 and now.get("orig") == null else 0
	# 第八晚只打一次（输了直接结局，跟输满三晚是两回事）：last 标这一晚；第七晚 next_last 预告明晚
	var days := int(RunEconomy.e("days"))
	var night := str(now["kind"]) == "night"
	return {"winner": int(sum["winner"]), "kind": now["kind"], "gain": gain,
		"lives": maxi(0, int(RunEconomy.e("high_max")) - int(s["high"]) - lost_now),
		"last": night and int(s["day"]) >= days, "next_last": night and int(s["day"]) == days - 1,
		"tip": str(sum.get("tip", "")) if int(sum["winner"]) == 1 else "",
		"why": str(sum.get("why", "")) if int(sum["winner"]) == 1 else "",
		"foe_say": (now.get("foe_say", {}) as Dictionary).duplicate() if now.get("foe_say") is Dictionary else {}}


static func _end(s: Dictionary) -> Dictionary:
	var now: Dictionary = s["now"]
	var kind := str(now["ending"])
	var data := RunEnd.ending_data(kind, s) if kind != "" else {"stage": str(RunWords.opening().get("end_choose", "You won Night 8. Now pick what to do.")), "lines": []}
	var pick: Array = []
	if bool(now["won"]) and kind == "" :
		# 架上空、又没别的可选时，从背囊里挑（和 RunNight.end_act 的兜底一致）
		var from: Array = s["shelf"] if not s["shelf"].is_empty() or not now["choices"].is_empty() else s["bag"]
		for i in from.size():
			pick.append({"i": i, "uid": int(from[i]["uid"]), "name": str(RunData.item(str(from[i]["id"]))["name"])})
	var won := 0
	for r in s["history"]:
		if int(r["winner"]) == 0:
			won += 1
	var order := ["先住下", "动了一下", "本户", "今晚我来", "平"]
	return {"ending_no": order.find(kind) + 1, "ending_total": order.size(), "handles": _handle_progress(s), "kind": kind, "stage": data["stage"], "lines": data["lines"], "pick": pick, "choices": now["choices"] if kind == "" else [],
		"done": bool(now["done"]), "stats": {"nights_won": won, "nights_lost": s["history"].size() - won,
		"money_spent": int(s.get("spent_total", 0)), "delivered": int(s.get("delivered", 0)), "day": int(s["day"])}}


## 托付详情（契约四 2.3）：谁托的、要交给谁、给什么、还剩几晚、现在能不能交。
static func quests(s: Dictionary) -> Array:
	var out: Array = []
	for r in s.get("quests", []):
		var q := RunQuests.by_id(str(r["id"]), s)
		var rc := RunMap.recipient(s, q)  # 写真会收的那位：收件人不在按 to_else 换的人；任选写「任选」
		var to := str(rc.get("to", q.get("to", "")))
		var dent := RunSys.dent_info(str(q.get("dent", "")))
		var left := int(r["due"]) - int(s["day"]) if int(r["due"]) > 0 else -1
		var sq: Dictionary = SysData.db().get("quests", {}).get(RunQuests.sys_id(str(r["id"])), {})
		out.append({"id": str(r["id"]), "uid": int(r["uid"]), "name": str(q.get("name", "")), "from": str(q.get("from", "")),
			"text": str(sq.get("text", q.get("belly", q.get("inside", "")))),
			"want": to, "gain": _pay_text(q, dent),
			"nights_left": left, "due_text": _due_text(s, left),
			"gain_text": "Deliver it to get " + _pay_text(q, dent),
			"ready": to != "" and (to == "任选" or RunPeople.available(s, to)) and not bool(r.get("dead", false))})
	return out


## 委托的报酬那几个字：「5 coins and the Spike perk」。
static func _pay_text(q: Dictionary, dent: Dictionary) -> String:
	var t := Plural.of(RunVerbs.total_pay(q), "coin")
	return t + " and the %s perk" % dent["name"] if str(dent.get("name", "")) != "" else t


## 委托的期限写成不会算错的话（17 第二节 5）：今晚前、明晚前、第几天晚上前送到；不限时写「No due date」。
static func _due_text(s: Dictionary, left: int) -> String:
	if left < 0:
		return "No due date"
	if left == 0:
		return "Deliver by tonight"
	if left == 1:
		return "Deliver by tomorrow night"
	return "Deliver by night %d" % (int(s["day"]) + left)


## 弯法还差什么（12 第 10 条）：每种的解锁那句话，解了的写已解。
static func _handle_progress(s: Dictionary) -> Array:
	var out: Array = []
	for h in RunSys.handles():
		var done: bool = s.get("unlocked", []).has(str(h["id"])) or str(h.get("unlock", "")) == ""
		out.append({"id": h["id"], "name": h["name"], "done": done, "need": "" if done else str(h.get("unlock", ""))})
	return out


static func _has_twins(s: Dictionary) -> bool:
	for h in s["shelf"] + s["bag"]:
		if not RunSys.merge_partners(s, int(h["uid"])).is_empty():
			return true
	return false


## 近段、中段、梢段的倍数按当前的臂生成（弯法、板材会改），不写死 ×1 ×2 ×3。
static func _seg_labels(s: Dictionary) -> Array:
	var arms: Array = RunFoes.my_side(s).get("arms", RunRules.arms(s)) if int(s.get("day", 0)) > 0 else RunRules.arms(s)
	var names := ["Inner", "Middle", "Outer"]
	var out: Array = []
	for k in 3:
		out.append("%s x%d" % [names[k], int(arms[k]) if k < arms.size() else k + 1])
	return out


## 还没到手的一件（摊上的货、战利品）买来或拿到以后能和手里哪些合（契约四 2.3 补充）：问功能系统同一个判断。
static func partners_for(s: Dictionary, hand: Dictionary) -> Array:
	if not RunRules.unlocked(s, "merge"):
		return []
	var probe := {"uid": -1, "id": str(hand["id"]), "tier": int(hand.get("tier", 0)), "cell": 0, "dents": [], "inner": null, "quest": "",
		"mouth": null, "bottom": null, "lining": "", "nights": 0, "beside": {}, "flaw_off": false}
	var out: Array = []
	for where in ["shelf", "bag"]:
		for h in s[where]:
			if RunSys.borrowed_why(h) == "" and SysOps._merge_why(h, probe, RunSys.db(), RunSys.opts(s)) == "":
				out.append(int(h["uid"]))
	return out


static func loot_card(s: Dictionary, loot: Dictionary) -> Dictionary:
	return RunCards.card(loot, {"partners": partners_for(s, loot)})
