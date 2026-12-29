class_name RunNight
## 压一场（小板和傍晚）、战后、当天小结、结局。


static func enter_rack(s: Dictionary) -> void:
	if int(s["day"]) == 3 and str(s["fam5"]) == "":
		s["fam5"] = RunPool.fifth_fam(s)
		var m := RunFlow.later_begin(s)
		s["notes"].append("Shops now also sell: %s" % RunWords.fam_name(str(s["fam5"])))  # 14 第 9 条
		RunFlow.later_end(s, m)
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


## 今晚的对手就是收件人：傍晚前能当面交的托付 [{uid,quest,name,to}]（14 第 17 条）。
static func deliver_list(s: Dictionary) -> Array:
	var t: Dictionary = s.get("tonight", {})
	var out: Array = []
	if str(t.get("kind", "")) != "住户":
		return out
	for r in s.get("quests", []):
		if bool(r.get("dead", false)):
			continue
		var q := RunQuests.by_id(str(r["id"]), s)
		if str(RunEvents.recipient(s, q, "")["to"]) == str(t.get("name", "")) and str(t.get("name", "")) != "":
			out.append({"uid": int(r["uid"]), "quest": str(r["id"]), "name": str(q.get("name", "")), "to": str(t["name"])})
	return out


## 当面交：进交货那页，走完收的人的话回到傍晚前；他先收了东西，今晚的阵容不动。
static func deliver_here(s: Dictionary, uid: int) -> String:
	var hit: Array = deliver_list(s).filter(func(d): return int(d["uid"]) == uid)
	if hit.is_empty():
		return "Tonight's rival isn't waiting for this"
	s["phase"] = "event"
	# 当面交了又选「先不交」可以来回点：每回都算见一面的话，「每见一面给 1 金币」的后续就能刷钱。一晚只算头一回。
	var first := int(s.get("rack_met_day", 0)) != int(s["day"])
	s["rack_met_day"] = int(s["day"])
	RunEvents.start_delivery(s, uid, str(hit[0]["quest"]), first)
	s["now"]["after"] = [{"do": "rack"}]
	# 回到傍晚前时，真交成了它才当面说收下那一句（data/story/handover.json）；选「再送几天」就不说（审查三 10）
	s["handover"] = {"to": str(hit[0]["to"]), "uid": uid, "quest": str(hit[0]["quest"])}
	return ""


## 回到傍晚前那页（不再跑一遍进傍晚的事）。
static func back_to_rack(s: Dictionary) -> void:
	s["phase"] = "rack"
	s["now"] = {"kind": "rack"}
	var ho: Variant = s.get("handover", "")
	s.erase("handover")
	var who := str(ho.get("to", "")) if ho is Dictionary else str(ho)
	if ho is Dictionary and s["quests"].any(func(r): return int(r["uid"]) == int(ho["uid"]) and str(r["id"]) == str(ho["quest"])):
		who = ""  # 委托还在手里：没交成
	var path := "res://data/story/handover.json"
	if who != "" and FileAccess.file_exists(path):
		var line: Dictionary = RunData.cached_json(path, {}).get("people", {}).get(who, {})
		if str(line.get("text", "")) != "":
			s["says"].append({"who": str(line.get("who", who)), "text": str(line["text"])})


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
	if res.has("error"):
		# 出错照赢处理并给奖励，写日志，绝不记成输（12 第 3 条）
		s["battle_errors"] = int(s.get("battle_errors", 0)) + 1
		push_error("战斗数据有错：%s" % res["error"])
		res = {"winner": 0, "reason": "error", "ticks": 0, "pressure": [0, 0], "log": [], "error": res["error"]}
		s["notes"].append("Something went wrong in that fight. It counts as your win.")
	var sum := RunResult.summarize(s, me, fs, opts, res)
	sum["day_stats"] = Day.night_stats(res.get("log", []), 0)
	# 输了给一句「可以试试：……」（第七轮试玩）；第八晚输了这一局就完了，不给
	# 输的真正原因，照这一场的日志算（只是一句字，不改胜负、不碰随机数）
	var cause: Dictionary = RunLossTip.why(res) if int(res.get("winner", 0)) == 1 else {}
	if not cause.is_empty():
		sum["why"] = str(cause.get("text", ""))
		sum["why_kind"] = str(cause.get("kind", ""))
	if int(res.get("winner", 0)) == 1 and not (night and int(s["day"]) >= int(RunEconomy.e("days"))):
		sum["tip"] = RunLossTip.tip(s, me, fs, opts, res, cause)
	elif int(res.get("winner", 0)) == 1:
		var why := RunLossTip.nails(opts, res)   # 第八晚输在钉子上：说清差多少（第八轮试玩）
		if why != "":
			sum["tip"] = why
	s["phase"] = "battle"
	s["now"] = {"kind": "night" if night else "wild", "me": me, "foe": fs, "opts": opts, "foe_name": foe["name"],
		"foe_kind": foe.get("kind", ""), "sum": sum}
	s["now"].merge(extra)
	# 开战那刻冻结双方卡片，战后重放一直用它（战斗审查 3）
	s["now"]["me_cards"] = s["shelf"].map(func(h): return RunCards.card(h, {"side": RunCards.side_of(s)}))
	s["now"]["foe_cards"] = RunView._foe_cards(foe["items"])


static func _benched(s: Dictionary, u: Dictionary) -> bool:
	for h in s["shelf"]:
		if int(h["cell"]) == int(u["cell"]) and bool(h.get("bench", false)):
			return true
	return false


static func to_result(s: Dictionary) -> String:
	s["phase"] = "result"
	# 对手的一句话在这一刻挑定存进 now，画面重画不再换句（统筹 12-27 写作线第 2 条）
	var now: Dictionary = s["now"]
	if str(now.get("kind", "")) == "night" and str(now.get("foe_kind", "")) == "住户" and not now.has("foe_say"):
		var w := int(now.get("sum", {}).get("winner", -1))
		now["foe_say"] = RunWords.after_fight(s, str(now.get("foe_name", "")), w == 0) if w == 0 or w == 1 else {}
	return ""


static func after_result(s: Dictionary, what: String) -> String:
	var now: Dictionary = s["now"]
	var night := str(now["kind"]) == "night"
	# 重压撤了；旧存档里重压那场（now.orig）照旧不算数，回到重压之前再结算
	if now.get("orig") is Dictionary:
		var orig: Dictionary = now["orig"]
		if orig.has("seed") and orig.has("now"):
			_restore(s, orig)  # 重压的那场不算数：整局回到重压之前
		else:
			s["now"] = orig  # 老存档只存了那场本身
		now = s["now"]
	if night:
		_settle_night(s, now)
	else:
		_settle_wild(s, now)
	return ""


static func _restore(s: Dictionary, snap: Dictionary) -> void:
	var keep_notes: Array = s["notes"]
	var keep_says: Array = s["says"]
	var keep_news: Array = s.get("news", [])
	s.clear()
	s.merge(snap.duplicate(true))
	s["notes"] = keep_notes
	s["says"] = keep_says
	s["news"] = keep_news


static func _settle_wild(s: Dictionary, now: Dictionary) -> void:
	var won := int(now["sum"]["winner"]) == 0
	if won:
		var loot: Dictionary = now["loot"]
		var h := RunShelf.new_item(s, str(loot["id"]), int(loot["tier"]))
		if RunShelf.place_new(s, h) != "":
			s["money"] = int(s["money"]) + RunEconomy.sell_value(h)
			s["notes"].append("No room for %s. Sold it for %s." % [RunData.item(str(loot["id"]))["name"], Plural.of(RunEconomy.sell_value(h), "coin")])
		s["money"] = int(s["money"]) + int(now["money"])
		RunDay.on(s, {"k": "wild_win"})
	elif RunRules.rank_v(s, "wild_dent") > 0:
		RunSys.add_dent(s, RunShelf.outermost(s), "men")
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
		gains.append("Win: %s" % Plural.of(int(RunEconomy.e("water_win")), "coin"))
	elif w == 1:
		s["high"] = int(s["high"]) + 1
	var rang: Array = []
	for r in now["sum"]["shares"]:
		if int(r["rings"]) > 0:
			rang.append(int(r["uid"]))
	events += RunSys.after_night(s, w == 1, str(now["sum"]["reason"]), rang)
	var nested: int = s["shelf"].filter(func(h): return h.get("inner") is Dictionary).size()
	s["nested_night_max"] = maxi(int(s.get("nested_night_max", 0)), nested)
	_age(s, events)
	s["meta_delta"]["dianzi_last"] = RunEvents.dianzi_count(s)  # 下一局垫子从这个数往下接（审查二 剧情 2）
	s["report"] = RunWords.battle_report(now["sum"])  # 垫子明早报的那句（{report}、{report_item}）
	s["meta_delta"]["report"] = s["report"]
	s["history"].append({"day": day, "foe": now["foe_name"], "band": str(s["tonight"].get("band", "")), "winner": w, "lineup": _lineup(s)})
	var keep_notes: Array = s["notes"]
	s["notes"] = []
	RunDay.on(s, {"k": "night", "stats": now["sum"].get("day_stats", {"sunk_own": 0, "flips": 0, "sinks": 0})})
	events += s["notes"]
	s["notes"] = keep_notes
	if int(s["high"]) >= int(RunEconomy.e("high_max")) or day >= int(RunEconomy.e("days")):
		RunEnd.enter(s, w)
		return
	var inc := RunEconomy.income(s)
	s["money"] = int(s["money"]) + inc
	gains.append("Nightly pay: %s" % Plural.of(inc, "coin"))
	for h in s["shelf"]:
		h.erase("bench")
	s["phase"] = "night"
	s["now"] = {"kind": "night", "gains": gains, "events": events + s["notes"], "tomorrow": _tomorrow(s), "acquaint": RunBonds.candidates(s)}


## 过期的账当场删掉，不留 dead 行（牌子、路口、卡片都不会再出它，审查二 骨架 1）。
static func _age(s: Dictionary, events: Array) -> void:
	var day := int(s["day"])
	var due: Array = s["quests"].filter(func(r): return bool(r.get("dead", false)) or (int(r["due"]) > 0 and day >= int(r["due"])))
	s["quests"] = s["quests"].filter(func(r): return not due.has(r))
	for r in due:
		if bool(r.get("dead", false)):
			continue  # 老存档里已经过过期的
		var h := RunShelf.get_item(s, int(r["uid"]))
		if h.is_empty():
			h = RunAway.item(s, int(r["uid"]))  # 典当、代存在外头的那件照样过期
		if not h.is_empty():
			_expire(s, r, h, events)


static func _expire(s: Dictionary, r: Dictionary, h: Dictionary, events: Array) -> void:
	var q := RunQuests.by_id(str(r["id"]), s)
	# 过期只留一道痕，不再永久废掉那件（12 第 4 条）；记一笔，结局三照算
	if not bool(r.get("hook", false)):
		h["quest"] = ""
	h["expired"] = int(h.get("expired", 0)) + 1
	var dent := str(q.get("dent", ""))
	var added := false
	if not RunShelf.get_item(s, int(h["uid"])).is_empty():
		added = RunSys.add_dent(s, h, dent)
	elif h.get("dents", []).size() < 3 and dent != "":
		h["dents"] = h.get("dents", []) + [RunSys.dent_id(dent)]
		added = true
	var nm := str(RunData.item(str(h["id"]))["name"])
	# 强化满了加不上就不说「得到强化」（审查三 7）
	events.append(("%s ran out. %s is empty now. It only got the %s perk." % [q.get("name", ""), nm, RunSys.dent_info(dent)["name"]]) if added else ("%s ran out. %s is empty now." % [q.get("name", ""), nm]))
	for v in q.get("on_expire", []):
		RunVerbs.apply(s, v, {})
	for l in q.get("expire", []):
		var t := RunEvents.fill(s, str(l.get("text", "")), {})  # {vote:22} 这类占位填好，填不出的整句不出
		if t == "":
			continue
		events.append("%s: \"%s\"" % [RunWords.who_show(str(l["who"])), t] if l.get("who") != null and str(l["who"]) != "" else t)
	RunLater.fire(s, "expired:%d" % int(q.get("n", 0)))


static func _lineup(s: Dictionary) -> Array:
	var out: Array = []
	for h in s["shelf"]:
		out.append({"id": h["id"], "tier": int(h["tier"]), "cell": int(h["cell"])})
	return out


## 第一局小结里预告第二天放开什么，一样一句（和真正放开的次序同一张表，审查二 骨架 5）。
const TOMORROW_OPENS := {"merge": "You can merge two of the same", "nest": "Small items can go inside big ones", "quest": "You can take deliveries",
	"plank": "You can pick a plank in the morning", "lining": "You can fit bonus parts on items"}


## 小结里明天的预告：一行一件（统筹 12-27）。第一行「Tomorrow is day 3:」，下面每件一行「· ……」，用换行连起来。
static func _tomorrow(s: Dictionary) -> String:
	return "\n".join(tomorrow_lines(s))


static func tomorrow_lines(s: Dictionary) -> Array:
	var d := int(s["day"]) + 1
	var out: Array = ["Tomorrow is day %d:" % d]
	var by_day: Array = RunData.rules()["cells_by_day"]
	var more := int(by_day[d - 1]) - int(by_day[d - 2])
	if more > 0:
		out.append("· %s on the shelf" % Plural.of(more, "more slot"))
	if int(s.get("run_no", 1)) == 1:
		for k in RunRules.FIRST_RUN_DAY:
			if int(RunRules.FIRST_RUN_DAY[k]) == d and TOMORROW_OPENS.has(k):
				out.append("· " + str(TOMORROW_OPENS[k]))
	if d == 3:
		out.append("· A new kind of item opens at night. It comes from whoever you help most.")
	for r in s["quests"]:
		if int(r["due"]) == d and not bool(r.get("dead", false)):
			var q := RunQuests.by_id(str(r["id"]), s)
			var to := str(RunMap.recipient(s, q).get("to", ""))
			if to == "任选":
				out.append("· Last day for %s. Anyone here can take it." % q.get("name", ""))
			elif to != "":
				out.append("· Last day for %s: take it to %s (%s)" % [q.get("name", ""), RunWords.who_show(to), RunPeople.place_show(RunPeople.place_of(to))])
	if d == int(RunEconomy.e("days")):
		out.append("· Tonight's rival is %s" % RunWords.who_show("封口"))
	if out.size() == 1:
		out[0] = "Tomorrow is day %d." % d  # 没有新东西时不留空的冒号
	return out


static func next_day(s: Dictionary) -> String:
	RunFlow.start_day(s)
	return ""


static func end_act(s: Dictionary, what: String, a: Dictionary) -> String:
	var now: Dictionary = s["now"]
	var stuck: bool = bool(now.get("won", false)) and str(now.get("ending", "")) == "" and s["shelf"].is_empty() \
		and now.get("choices", []).is_empty() and not bool(now.get("done", false))
	if not stuck:
		return RunEnd.act(s, what, a)
	# 兜底（审查二 骨架 4）：赢了而架上空、又没别的可选，从背囊里挑；背囊也空就让它先住下
	if what == "pick" and not s["bag"].is_empty():
		var i := int(a.get("i", -1))
		if i < 0 or i >= s["bag"].size():
			return "That's not in your bag"
		var h: Dictionary = s["bag"][i]
		s["bag"].remove_at(i)
		h["cell"] = 1
		s["shelf"].append(h)
		return RunEnd.act(s, "pick", {"i": 0})
	if what == "next" and s["bag"].is_empty():
		now["ending"] = "先住下"
		return RunEnd.act(s, "next", {})
	return RunEnd.PICK_FIRST if not s["bag"].is_empty() else RunFlow.NOT_NOW
