class_name RunNight
## 压一场（小板和傍晚）、战后、当天小结、结局。


static func enter_rack(s: Dictionary) -> void:
	if int(s["day"]) == 3 and str(s["fam5"]) == "":
		s["fam5"] = RunPool.fifth_fam(s)
		s["notes"].append("第五族开了：%s" % s["fam5"])
	s["phase"] = "rack"
	s["now"] = {"kind": "rack"}
	RunLater.fire(s, "rack")


## 小板：fight 压一场；leave 放弃这一步。
static func wild(s: Dictionary, what: String) -> String:
	if what == "leave":
		s["now"] = {"after": s["now"].get("after", [])}
		RunFlow.end_step(s)
		return ""
	var o: Dictionary = s["now"]["options"][0]
	var foe: Dictionary = o["pay"]["foe"]
	_battle(s, foe, false, {"loot": o["pay"]["loot"], "money": int(o["pay"]["money"]), "after": s["now"].get("after", [])})
	return ""


static func fight(s: Dictionary) -> String:
	var retry: Variant = s["now"].get("orig", null)
	_battle(s, s["tonight"], true, {"orig": retry})
	return ""


static func _battle(s: Dictionary, foe: Dictionary, night: bool, extra: Dictionary) -> void:
	var me := RunFoes.my_side(s)
	me["items"] = me["items"].filter(func(u): return not _benched(s, u))
	var fs := RunFoes.foe_side(s, foe)
	var opts := RunFoes.opts(s, night)
	var res := RunBattle.run(me, fs, opts)
	var sum := RunResult.summarize(s, me, fs, opts, res)
	s["phase"] = "battle"
	s["now"] = {"kind": "night" if night else "wild", "me": me, "foe": fs, "opts": opts, "foe_name": foe["name"],
		"foe_kind": foe.get("kind", ""), "sum": sum}
	s["now"].merge(extra)


static func _benched(s: Dictionary, u: Dictionary) -> bool:
	for h in s["shelf"]:
		if int(h["cell"]) == int(u["cell"]) and bool(h.get("bench", false)):
			return true
	return false


static func to_result(s: Dictionary) -> String:
	s["phase"] = "result"
	return ""


static func after_result(s: Dictionary, what: String) -> String:
	var now: Dictionary = s["now"]
	var night := str(now["kind"]) == "night"
	if what == "retry":
		if not night or now.get("orig") != null:
			return "这一场不能重压"
		s["phase"] = "rack"
		s["now"] = {"kind": "rack", "orig": now.duplicate(true)}
		return ""
	if now.get("orig") is Dictionary:
		now = now["orig"]  # 重压的那场不算数，回到原来那场结算
		s["now"] = now
	if night:
		_settle_night(s, now)
	else:
		_settle_wild(s, now)
	return ""


static func _settle_wild(s: Dictionary, now: Dictionary) -> void:
	var won := int(now["sum"]["winner"]) == 0
	if won:
		var loot: Dictionary = now["loot"]
		var h := RunShelf.new_item(s, str(loot["id"]), int(loot["tier"]))
		if RunShelf.place_new(s, h) != "":
			s["money"] = int(s["money"]) + RunEconomy.sell_value(h)
			s["notes"].append("没地方放%s，折成了 %d 块" % [RunData.item(str(loot["id"]))["name"], RunEconomy.sell_value(h)])
		s["money"] = int(s["money"]) + int(now["money"])
	elif RunRules.rank_v(s, "wild_dent") > 0:
		RunShelf.add_dent(RunShelf.outermost(s), "高")
	s["now"] = {"after": now.get("after", [])}
	RunFlow.end_step(s)


## 傍晚那场的结算：水钱、高一晚、凹痕、捎着的晚数、托付过期。然后是小结或结局。
static func _settle_night(s: Dictionary, now: Dictionary) -> void:
	var w := int(now["sum"]["winner"])
	var gains: Array = []
	var events: Array = []
	var day := int(s["day"])
	if w == 0:
		s["money"] = int(s["money"]) + int(RunEconomy.e("water_win"))
		gains.append("今晚的水：%d 块" % int(RunEconomy.e("water_win")))
	elif w == 1:
		s["high"] = int(s["high"]) + 1
		var out := RunShelf.outermost(s)
		if RunShelf.add_dent(out, "高"):
			events.append("%s压出一道凹痕「高」" % RunData.item(str(out["id"]))["name"])
	_age(s, events)
	s["history"].append({"day": day, "foe": now["foe_name"], "winner": w, "lineup": _lineup(s)})
	if int(s["high"]) >= int(RunEconomy.e("high_max")) or day >= int(RunEconomy.e("days")):
		RunEnd.enter(s, w)
		return
	var inc := RunEconomy.income(s)
	s["money"] = int(s["money"]) + inc
	gains.append("每晚的进账：%d 块" % inc)
	for h in s["shelf"]:
		h.erase("bench")
	s["phase"] = "night"
	s["now"] = {"kind": "night", "gains": gains, "events": events + s["notes"], "tomorrow": _tomorrow(s)}


static func _age(s: Dictionary, events: Array) -> void:
	var day := int(s["day"])
	for h in s["shelf"]:
		h["nights"] = int(h.get("nights", 0)) + 1
		if str(h.get("quest", "")) != "":
			h["quest_nights"] = int(h.get("quest_nights", 0)) + 1
	_neighbours(s, events)
	for r in s["quests"]:
		if int(r["due"]) > 0 and day >= int(r["due"]) and not bool(r.get("dead", false)):
			r["dead"] = true
			var h := RunShelf.get_item(s, int(r["uid"]))
			if not h.is_empty():
				h["quest_dead"] = true
				var q := RunQuests.by_id(str(h["quest"]))
				events.append("%s过期了，长死在%s肚里" % [q.get("name", ""), RunData.item(str(h["id"]))["name"]])
				for v in q.get("on_expire", []):
					RunVerbs.apply(s, v, {})
				for l in q.get("expire", []):
					events.append("%s：「%s」" % [l["who"], l["text"]])
				RunLater.fire(s, "expired:%d" % int(q.get("n", 0)))


## 挨着的两件每晚记一笔，挨满三晚各添一道「挨」。
static func _neighbours(s: Dictionary, events: Array) -> void:
	var shelf: Array = s["shelf"]
	for k in range(shelf.size() - 1):
		var a: Dictionary = shelf[k]
		var b: Dictionary = shelf[k + 1]
		if int(a["cell"]) + RunShelf.cells_of(a) != int(b["cell"]):
			continue
		var key := str(b["uid"])
		var n := int(a["beside"].get(key, 0)) + 1
		a["beside"][key] = n
		if n == 3:
			var ok_a := RunShelf.add_dent(a, "挨")
			var ok_b := RunShelf.add_dent(b, "挨")
			if ok_a or ok_b:
				events.append("%s和%s挨满三晚" % [RunData.item(str(a["id"]))["name"], RunData.item(str(b["id"]))["name"]])


static func _lineup(s: Dictionary) -> Array:
	var out: Array = []
	for h in s["shelf"]:
		out.append({"id": h["id"], "tier": int(h["tier"]), "cell": int(h["cell"])})
	return out


static func _tomorrow(s: Dictionary) -> String:
	var d := int(s["day"]) + 1
	var bits: Array = ["明天第%s天" % RunEvents.count_words(d)]
	var by_day: Array = RunData.rules()["cells_by_day"]
	if int(by_day[d - 1]) > int(by_day[d - 2]):
		bits.append("架子多一格")
	if int(s.get("run_no", 1)) == 1:
		var unlock: Dictionary = RunEconomy.e("unlock")
		var names := {"merge": "升档", "plank": "板材", "nest": "套", "quest": "托付", "swap": "换件"}
		for k in unlock:
			if int(unlock[k]) == d:
				bits.append("%s开了" % names.get(k, k))
	if d == 3:
		bits.append("傍晚看你帮了谁")
	if d == int(RunEconomy.e("days")):
		bits.append("晚上压封口")
	return "，".join(bits) + "。"


static func next_day(s: Dictionary) -> String:
	RunFlow.start_day(s)
	return ""


static func end_act(s: Dictionary, what: String, a: Dictionary) -> String:
	return RunEnd.act(s, what, a)
