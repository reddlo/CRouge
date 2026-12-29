class_name RunFlow
## 一局的骨架（契约 4-run）。三个纯函数：状态进，新状态出，不改传进来的。
## 界面、文字版入口、自动玩家三家只认 view 和 act。

const V := 1
const NOT_NOW := "You can't do that now"
const ORGANIZE := ["move", "arrange", "bag", "sell", "merge", "nest", "take_out", "swap_part"]
const CAN := {
	"handle": ["choose", "pick", "fam"],
	"map": ["go"] + ORGANIZE,
	"shop": ["buy", "reroll", "leave", "scrap", "unflaw"] + ORGANIZE,
	"event": ["choose", "next"] + ORGANIZE,   # 事件里也能打开架子照常整理（17 第三节 2）
	"pick": ["pick", "leave"],
	"plank": ["lay", "leave"],
	"wild": ["fight", "leave"] + ORGANIZE,
	"rack": ["fight", "deliver"] + ORGANIZE,
	"battle": ["next"],
	"result": ["next"],  # 「改一处再压一次」撤了（15 第五节）
	"night": ["next", "acquaint"] + ORGANIZE,
	"end": ["pick", "choose", "next"],
}


## 末尾的 LANG_MARK：这一版起存档里的字是英文。没有它的是中文版存的，读档时要过一遍 RunOldText。
const LANG_MARK := "+en"


static func content_version() -> String:
	return "0.2.0+%d%s" % [RunData.items().size(), LANG_MARK]


## handle 传空串时先停在「选提法」。meta 是跨局存档（第几局、往局阵容、解锁）。
static func new_run(seed: int, handle: String, rank: int, meta: Dictionary) -> Dictionary:
	var s := {
		"v": V, "content": content_version(), "seed": seed, "rng": {},
		"handle": handle, "rank": clampi(rank, 0, RunRules.rank_max()), "day": 0, "step": 0, "phase": "handle",
		"money": int(RunEconomy.e("start_money")), "high": 0, "fams": [], "fam5": "",
		"shelf": [], "bag": [], "planks": [], "quests": [], "people": {}, "flags": {}, "seen": [],
		"tonight": {}, "now": {}, "history": [],
		"run_no": int(meta.get("runs", 0)) + 1, "next_uid": 1, "helps": {}, "last_help": "", "pity": 0,
		"offered": [], "given": [], "later": [], "notes": [], "nails": 0, "delivered": 0, "spent": 0,
		"past": meta.get("past", []).duplicate(true), "seen_ever": meta.get("seen", []).duplicate(),
		"unlocked": meta.get("unlocked", ["plain"]).duplicate(), "rank_open": int(meta.get("rank_open", 0)),
		"meta_ending5": meta.get("ending5", []).duplicate(),
		"meta_delta": {"flags": [], "seen": [], "past": null, "end": null, "places": [], "fam_open": [], "later": []},
		"switches": [], "stalls": [], "says": [], "loose_parts": [], "away": [], "debt": null, "skip_next": false,
		"clues": {}, "hist": RunHistory.snapshot(meta), "loose": [], "plank_spare": [], "fam_force": meta.get("fam_open_next", []).duplicate(),
		"fam_pick": {}, "tally": RunSave.tally_of(meta),
		"handle_best": (meta.get("handle_best", {}) as Dictionary).duplicate() if meta.get("handle_best") is Dictionary else {},
	}
	for st in RunRng.STREAMS:
		s["rng"][st] = 0
	if int(s["run_no"]) < int(RunRules.FROM_RUN["handle"]) and int(s["rank_open"]) == 0:
		s["handle"] = "plain"  # 弯法、难度阶第三局起才给挑；通关一次（开了难度）就从下一局起给挑（第五轮 17）
		s["rank"] = 0
		s["handle_fixed"] = true
	# 第二局起先挑一类这一局一定开（重玩诊断 1）。调用方直接给了开局的（测试、自动玩家）照旧不问。
	if handle == "" and int(s["run_no"]) >= 2:
		var cs: Array = RunPool.fam_choices(s, meta)
		if not cs.is_empty():
			s["fam_pick"] = {"options": cs, "i": 0}
	if str(s["handle"]) != "" and (s["fam_pick"] as Dictionary).is_empty():
		_begin(s)
	return s


## 选好提法以后真正开局：抽族、定这局来的人、架上一件滚蛋、进第一天。
static func _begin(s: Dictionary) -> void:
	var fp: Dictionary = s.get("fam_pick", {}) if s.get("fam_pick") is Dictionary else {}
	var opts: Array = fp.get("options", [])
	if not opts.is_empty():
		var f := str(opts[clampi(int(fp.get("i", 0)), 0, opts.size() - 1)]["fam"])
		s["fam_force"] = [f] + (s.get("fam_force", []) as Array).filter(func(x): return str(x) != f)
		s["fam_picked"] = f
	s["fams"] = RunPool.roll_fams(s)
	s["cast"] = RunPeople.cast(s)
	for name in s["cast"]:
		RunPeople.ensure(s, name)["here"] = true
	s["day"] = 0
	RunShelf.place_new(s, RunShelf.new_item(s, "gundan", 0))
	start_day(s)


## 第三个纯函数（契约四 2.3）：act 之前问一声，不改状态。
static func preview(state: Dictionary, action: Dictionary) -> Dictionary:
	return RunLive.preview(state, action)


static func view(state: Dictionary) -> Dictionary:
	return RunView.build(state)


static func act(state: Dictionary, action: Dictionary) -> Dictionary:
	var s: Dictionary = state.duplicate(true)
	s["notes"] = []
	s["says"] = []
	var what := str(action.get("do", ""))
	var phase := str(s["phase"])
	if what == "morning_read":
		s["morning"] = null
		return {"ok": true, "error": "", "state": s, "events": []}
	if what == "news_read":
		s["news"] = []  # 界面逐条看完以后发（契约四 2.3 top.news）
		return {"ok": true, "error": "", "state": s, "events": []}
	if not CAN.get(phase, []).has(what):
		return _fail(state, NOT_NOW)
	# kind=now 的只管这一次动作，下一次 act 就丢；later 的留到 news_read
	s["news"] = s.get("news", []).filter(func(n): return str(n.get("kind", "later")) != "now")
	s["_later"] = []
	var err := _dispatch(s, phase, what, action)
	if err != "":
		return _fail(state, err)
	if phase == "event" and ORGANIZE.has(what):
		RunEvents.rebind_delivery(s)  # 交货页里合成、套进去以后，按委托找现在装着它的那件（审查四 2）
	var events: Array = s["notes"].duplicate()
	for x in s["says"]:
		events.append("%s: \"%s\"" % [RunWords.who_show(str(x["who"])), x["text"]] if _who(x) != "" else str(x["text"]))
	_tidy_quests(s)
	_keep_news(s)
	_pin_next(s)
	return {"ok": true, "error": "", "state": s, "events": events}


## 回话里要报明晚的对手（{next_foe}、{next_trick}）的，选下去那一刻就抽定；留到看画面时才抽，等于看一眼就改了状态（深查甲）。
static func _pin_next(s: Dictionary) -> void:
	var now: Variant = s.get("now")
	if str(s["phase"]) == "event" and now is Dictionary \
			and JSON.stringify([now.get("reply"), now.get("after")]).contains("{next_"):
		RunFoes.next_foe(s)


## 找不到东西的托付账（东西被拿走、老存档里的死账）当场清掉，路口、牌子不再出它（审查二 骨架 1）。
static func _tidy_quests(s: Dictionary) -> void:
	var here: Array = []
	for where in ["shelf", "bag"]:
		for h in s[where]:
			here.append(int(h["uid"]))
			if h.get("inner") is Dictionary:
				here.append(int(h["inner"].get("uid", 0)))
	for a in s.get("away", []):
		here.append(int(a["item"].get("uid", 0)))
	s["quests"] = s["quests"].filter(func(r): return here.has(int(r["uid"])) and not bool(r.get("dead", false)))


## 说话人：旁白是空串，绝不出 <null>。
static func _who(x: Dictionary) -> String:
	var w: Variant = x.get("who", "")
	return "" if w == null or str(w) == "<null>" else str(w)


## 这次动作以后要告诉玩家的话（契约四 2.3 top.news）：notes 和 says 每次 act 都清，news 存到看过为止。
## 文字版的提示（带命令行用语的，整句用圆括号包着）不进 news。
static func _keep_news(s: Dictionary) -> void:
	var news: Array = s.get("news", [])
	for i in s["notes"].size():
		var text := str(s["notes"][i])
		if text != "" and not text.begins_with("("):
			news.append({"who": "", "text": text, "kind": "later" if _in_later(s, "n", i) else "now"})
	for i in s["says"].size():
		var x: Dictionary = s["says"][i]
		var text := str(x.get("text", ""))
		if text != "":
			news.append({"who": _who(x), "text": text, "kind": "later" if _in_later(s, "y", i) else "now"})
	s["news"] = news
	s.erase("_later")


static func _fail(state: Dictionary, err: String) -> Dictionary:
	return {"ok": false, "error": err, "state": state, "events": []}


static func _dispatch(s: Dictionary, phase: String, what: String, a: Dictionary) -> String:
	if ORGANIZE.has(what):
		return RunAct.organize(s, what, a)
	match phase:
		"handle":
			return RunAct.handle(s, what, a)
		"map":
			return RunAct.go(s, int(a.get("i", -1)))
		"shop":
			return RunAct.shop(s, what, a)
		"event":
			return RunAct.event(s, what, a)
		"pick":
			return RunAct.pick(s, what, a)
		"plank":
			return RunPlanks.lay(s, a) if what == "lay" else RunPlanks.leave(s)
		"wild":
			return RunNight.wild(s, what)
		"rack":
			return RunNight.deliver_here(s, int(a.get("uid", 0))) if what == "deliver" else RunNight.fight(s)
		"battle":
			return RunNight.to_result(s)
		"result":
			return RunNight.after_result(s, what)
		"night":
			if what == "acquaint":
				return RunBonds.acquaint(s, int(a.get("i", -1)))
			return RunNight.next_day(s)
		"end":
			return RunNight.end_act(s, what, a)
	return NOT_NOW


## 一天开始：格子长一格，换今晚的对手，第 2、4、6 天先铺板材。
static func start_day(s: Dictionary) -> void:
	s["day"] = int(s["day"]) + 1
	s["step"] = 1
	s["day_wild"] = false
	s["day_shown"] = []  # 路口这一天摆过的「事」（RunMap._mark_shown）
	# 先抽今晚的对手，再跑清早排着的后续：剧情在清早换的对手不会被盖掉（审查二 骨架 9）
	s["tonight"] = RunFoes.tonight(s)
	_morning(s)
	RunShelf.refit(s)
	s["morning"] = RunMorning.build(s)  # 清早那一屏（14 第 9 条），看完 morning_read 才清
	if RunRules.plank_morning(s):
		RunAct.enter_plank(s)
		return
	enter_map(s)


## 清早：昨晚只借一晚的东西收走，离开的回来，债到期，排着的 later 到点。这里说的话都是 later。
static func _morning(s: Dictionary) -> void:
	var m := later_begin(s)
	_morning_body(s)
	later_end(s, m)


## top.news 的 kind（契约四 2.3）：later_begin 和 later_end 之间加进 notes、says 的话算 later
## （第二天的回话、还债、东西回来、借的还回去、第五族开了），其余是这次动作当场的 now。
static func later_begin(s: Dictionary) -> Array:
	return [s.get("notes", []).size(), s.get("says", []).size()]


static func later_end(s: Dictionary, m: Array) -> void:
	var spans: Array = s.get("_later", [])
	spans.append({"n": [int(m[0]), s.get("notes", []).size()], "y": [int(m[1]), s.get("says", []).size()]})
	s["_later"] = spans


static func _in_later(s: Dictionary, key: String, i: int) -> bool:
	for sp in s.get("_later", []):
		if i >= int(sp[key][0]) and i < int(sp[key][1]):
			return true
	return false


static func _morning_body(s: Dictionary) -> void:
	for where in ["shelf", "bag"]:
		for h in s[where]:
			if bool(h.get("tonight_only", false)):
				s["notes"].append("%s went back" % RunData.item(str(h["id"])).get("name", ""))
			elif h.get("inner") is Dictionary and bool(h["inner"].get("tonight_only", false)):
				s["notes"].append("%s, from inside %s, went back" % [RunData.item(str(h["inner"]["id"])).get("name", ""), RunData.item(str(h["id"])).get("name", "")])
				h["inner"] = null  # 借来的东西套在肚里也一起收走
		s[where] = s[where].filter(func(h): return not bool(h.get("tonight_only", false)))
	s["switches"] = s["switches"].filter(func(w): return str(w["span"]) != "tonight")
	for h in s["shelf"] + s["bag"]:
		h.erase("bench")
	RunAway.morning(s)
	s["spent"] = 0  # 「今天花的」：按天清零（半截墙、大沙发读它）；整局的在 spent_total
	if int(s["day"]) > 1:
		RunDay.on(s, {"k": "morning"})
	RunLater.fire(s, "morning")


static func enter_map(s: Dictionary) -> void:
	s["phase"] = "map"
	s["now"] = {"options": RunMap.roll_options(s)}
	RunLater.fire(s, "next_step")


## 这一步办完：还有排着的后续（挑一件、铺板、压一场）先办，再走下一步，三步完了进傍晚。
static func end_step(s: Dictionary) -> void:
	var after: Array = s["now"].get("after", [])
	if not after.is_empty():
		var nxt: Dictionary = after.pop_front()
		RunAct.run_after(s, nxt, after)
		return
	s["step"] = int(s["step"]) + 1
	if bool(s.get("skip_next", false)):
		s["skip_next"] = false
		s["step"] = int(s["step"]) + 1
		s["notes"].append("Couldn't go there. That stop is used up.")
	if int(s["step"]) > int(RunEconomy.e("steps")):
		if RunPeddler.due(s):
			RunPeddler.enter(s)  # 这天一次摊都没进：傍晚前货郎路过，买完（或走开）再到傍晚前
			return
		RunNight.enter_rack(s)
	else:
		enter_map(s)
