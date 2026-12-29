class_name RunFoes
## 傍晚的对手和小板野物：造阵容、摆成战斗要的一边（契约 3-battle）。
## 预制住户的造法照原型 lineups.py：均匀抽满格子，同名至多两件，按当天的升档份额随机分档。

const RESIDENT_FOES := ["晒两天", "一肚子", "响得很", "隔代", "撑着", "拿着呢", "沾光", "漏网", "别晃", "两片", "挨个儿", "先押着", "过堂", "没拆", "掂掂", "一堆", "倒倒", "浅浅"]

## 往局对手的叫法、各种对手的来历。
const PAST_NAME := "You, run %d"
const ORIGIN_NEIGHBOR := "A neighbor"
const ORIGIN_JAR := "A neighbor from the Bottom"
const ORIGIN_WILD := "Roadside fight"


## 造一套阵容：[{id,tier}] 从里到外。fam 不空时七成的格子从这一族挑。
static func genes(state: Dictionary, stream: String, cells: int, fam: String, tier_pct: int) -> Array:
	var pool := RunPool.ids(state)
	# 头两天对手架上也只用简单和一般的（主人 12-26「看不懂」）；剩不下就照旧
	var cap := RunLevels.foe_max_level(state)
	var easy: Array = pool.filter(func(i): return RunLevels.level(str(i)) <= cap)
	if not easy.is_empty():
		pool = easy
	# 只从这一局开了的族加常驻入门件里出（RunPool.ids）；主族没开就不偏向它。
	var fam_pool: Array = RunData.fam_items(fam).filter(func(i): return pool.has(i)) if fam != "" else []
	var picked: Array = []
	var left := cells
	var guard := 0
	while left > 0 and guard < 50:
		guard += 1
		var src: Array = fam_pool if (not fam_pool.is_empty() and RunRng.chance(state, stream, 70)) else pool
		var fit: Array = src.filter(func(i): return int(RunData.item(i)["cells"]) <= left and picked.count(i) < 2)
		if fit.is_empty():
			fit = pool.filter(func(i): return int(RunData.item(i)["cells"]) <= left and picked.count(i) < 2)
		if fit.is_empty():
			break
		var id: String = RunRng.pick(state, stream, fit)
		picked.append(id)
		left -= int(RunData.item(id)["cells"])
	picked = RunRng.shuffled(state, stream, picked)
	return assign_tiers(state, stream, picked, tier_pct)


## 随机把升档份额分下去，用到不能再升为止（原型 assign_tiers）。
static func assign_tiers(state: Dictionary, stream: String, ids: Array, tier_pct: int) -> Array:
	var day := int(state["day"])
	var pts: Array = RunEconomy.e("foe_tier_points")
	var cost: Array = RunEconomy.e("tier_cost")
	var full := int(RunData.rules()["cells_by_day"][day - 1])
	var used_cells := 0
	for id in ids:
		used_cells += int(RunData.item(id)["cells"])
	var budget: int = int(pts[clampi(day - 1, 0, pts.size() - 1)]) * tier_pct / 100 * maxi(1, used_cells) / maxi(1, full)
	var tiers: Array = []
	var cells: Array = []
	var used := 0
	for id in ids:
		tiers.append(0)
		cells.append(int(RunData.item(id)["cells"]))
		used += cells[-1] * int(cost[0])
	while true:
		var options: Array = []
		for k in tiers.size():
			if int(tiers[k]) < 3 and used + int(cells[k]) * (int(cost[tiers[k] + 1]) - int(cost[tiers[k]])) <= budget:
				options.append(k)
		if options.is_empty():
			break
		var k: int = RunRng.pick(state, stream, options)
		used += int(cells[k]) * (int(cost[tiers[k] + 1]) - int(cost[tiers[k]]))
		tiers[k] = int(tiers[k]) + 1
	var out: Array = []
	for k in ids.size():
		out.append({"id": ids[k], "tier": tiers[k]})
	return out


## 从里到外摆上架：返回带 cell 的物品数组。
static func lay(genes_arr: Array) -> Array:
	var out: Array = []
	var cell := 1
	for g in genes_arr:
		out.append({"id": g["id"], "tier": int(g["tier"]), "cell": cell})
		cell += int(RunData.item(str(g["id"]))["cells"])
	return out


## 今晚的对手。第八晚是封口；第三局起至多两晚是往局的你；其余是预制住户。
## 剧情换了今晚的对手（foe_pin），照它；有人打听过明晚的（next_pin），用打听到的那位（契约七第七节）。
static func tonight(state: Dictionary) -> Dictionary:
	var day := int(state["day"])
	if day != int(RunEconomy.e("days")):
		var pin: Variant = state.get("foe_pin")
		if pin is Dictionary and int(pin["day"]) == day:
			var by_spec := _from_spec(state, str(pin["spec"]))
			if not by_spec.is_empty():
				return hang_kept(state, by_spec)
		var np: Variant = state.get("next_pin")
		if np is Dictionary and int(np["day"]) == day:
			var f: Dictionary = np["foe"].duplicate(true)
			if str(f.get("kind", "")) == "往局":
				state["past_nights"] = int(state.get("past_nights", 0)) + 1
			return hang_kept(state, f)
	return hang_kept(state, _roll(state))


## 明晚的对手：头一回问起时就抽定存进状态，往后再问、第二天真来的都是这一位。最后一晚是封口，不走这里。
## 在副本上抽，不动今天的随机流；没人问的局照旧第二天当天抽。
static func next_foe(state: Dictionary) -> Dictionary:
	var day := int(state["day"]) + 1
	if day > int(RunEconomy.e("days")):
		return {}
	if day == int(RunEconomy.e("days")):
		return {"name": "封口", "kind": "住户", "trick": ""}
	var np: Variant = state.get("next_pin")
	if np is Dictionary and int(np["day"]) == day:
		return np["foe"]
	var probe: Dictionary = state.duplicate(true)
	probe["day"] = day
	var f := _roll(probe)
	state["next_pin"] = {"day": day, "foe": f}
	return f


static func _roll(state: Dictionary) -> Dictionary:
	var day := int(state["day"])
	var cells := foe_cells(day)
	var dp: Array = RunEconomy.e("foe_day_pct")
	var pct := (int(RunEconomy.e("foe_tier_pct")) + RunRules.rank_v(state, "foe_tier_pct")) * int(dp[clampi(day - 1, 0, dp.size() - 1)]) / 100
	var pre := _prefab(state, day)
	if day == int(RunEconomy.e("days")) and not pre.is_empty():
		return pre
	if day == int(RunEconomy.e("days")):
		var g := genes(state, "foe", int(RunData.rules()["cells_by_day"][day - 1]), "憋", pct)
		return {"name": "封口", "kind": "住户", "origin": ORIGIN_JAR, "hint": "憋", "items": lay(g), "line": "Same as ever."}
	var past := _past_for(state)
	if not past.is_empty():
		return past
	if not pre.is_empty():
		return pre
	var open: Array = state["fams"].duplicate()
	if str(state.get("fam5", "")) != "":
		open.append(state["fam5"])
	var fam: String = RunRng.pick(state, "foe", open)
	var name: String = RunRng.pick(state, "foe", RESIDENT_FOES)
	var g2 := genes(state, "foe", cells, fam, pct)
	return {"name": name, "kind": "住户", "origin": ORIGIN_NEIGHBOR, "hint": fam, "items": lay(g2), "line": ""}


## 难度档的对手：这一局的难度档在 1–3 时用那一套的 by_rank[档].items；第 4 档起是换规则的，对手照第 3 档；
## 第 0 档和没写 by_rank 的照 items（模拟台 2026-12-27 的坡度，第 3 档 = 改坡度前的旧阵容）。
static func rank_items(state: Dictionary, x: Dictionary) -> Array:
	var r := mini(int(state.get("rank", 0)), 3)
	var by: Variant = x.get("by_rank", {})
	if r > 0 and by is Dictionary and (by as Dictionary).has(str(r)):
		return by[str(r)]["items"]
	if r == 0:
		return soften(x["items"], soft_pct(state, int(x.get("day", 0))), x.get("key", []))
	return x["items"]


## 第 0 档分三段（统筹 12-28）：头一局、还没赢下过第八晚、赢过。前两段对手放软，赢过一次以后按全数。
## 「赢过」看这一局开局时记下的 rank_open（通关一次就开下一档），存在这一局的状态里，中途退出再进来不变。
static func soft_stage(state: Dictionary) -> String:
	var run := int(state.get("run_no", 0))
	if run <= 0 or int(state.get("rank_open", 0)) > 0:
		return "won"
	return "first" if run == 1 else "unwon"


static func soft_pct(state: Dictionary, day: int) -> int:
	var key := {"first": "first_run_foe_pct", "unwon": "unwon_foe_pct"}.get(soft_stage(state), "") as String
	var arr: Array = RunEconomy.e(key, []) if key != "" else []
	return int(arr[day - 1]) if day >= 1 and day <= arr.size() else 100


## 把一套对手的家当（格数 × 等级价）压到 pct 成：一次给一件降一级，先降等级最高的、同级先降靠外的；
## 花招件（keys）不动，招照样打得出来。展示、预览、实战都读 rank_items，所以三处是同一份。
static func soften(items: Array, pct: int, keys: Variant = []) -> Array:
	if pct >= 100:
		return items
	var cost: Array = RunEconomy.e("tier_cost")
	var out: Array = items.duplicate(true)
	var pts := func(arr: Array) -> int:
		var n := 0
		for u in arr:
			n += int(RunData.item(str(u["id"])).get("cells", 1)) * int(cost[clampi(int(u.get("tier", 0)), 0, cost.size() - 1)])
		return n
	var target: int = pts.call(out) * pct / 100
	while pts.call(out) > target:
		var at := -1
		for i in out.size():
			if int(out[i].get("tier", 0)) <= 0 or (keys is Array and (keys as Array).has(str(out[i]["id"]))):
				continue
			if at < 0 or int(out[i]["tier"]) >= int(out[at]["tier"]):
				at = i
		if at < 0:
			break
		out[at]["tier"] = int(out[at]["tier"]) - 1
	return out


## 模拟台的预制住户（data/foes/d<天>.json）：上架照 items 原样从里往外摆，第 3 到 6 晚带 trick。
## 同一位不连着三晚；阵容里有物品表没有的，那一套跳过。
static func _prefab(state: Dictionary, day: int) -> Dictionary:
	var path := "res://data/foes/d%d.json" % day
	if not FileAccess.file_exists(path):
		return {}
	var sets: Variant = RunData.cached_json(path, [])
	if not sets is Array:
		return {}
	var hist: Array = state.get("history", [])
	var recent: Array = hist.slice(maxi(0, hist.size() - 2)).map(func(h): return str(h.get("foe", "")))
	var ok: Array = (sets as Array).filter(func(x): return _items_known(x.get("items", [])) \
		and not (recent.size() == 2 and recent[0] == str(x.get("who", "")) and recent[1] == str(x.get("who", ""))))
	# 头两局的头两晚只抽「弱」；第三局起，上一晚是「强」这晚就避开「强」
	var band_ok := ok
	if int(state.get("run_no", 1)) <= 2 and day <= 2:
		band_ok = ok.filter(func(x): return str(x.get("band", "")) == "弱")
	elif not hist.is_empty() and str(hist[-1].get("band", "")) == "强":
		band_ok = ok.filter(func(x): return str(x.get("band", "")) != "强")
	if not band_ok.is_empty():
		ok = band_ok
	if ok.is_empty():
		return {}
	var x: Dictionary = RunRng.pick(state, "foe", ok)
	var origin := ORIGIN_JAR if str(x.get("who", "")) == "封口" else ORIGIN_NEIGHBOR
	return {"name": str(x["who"]), "kind": "住户", "origin": origin, "hint": str(x.get("hint", "")), "items": lay(rank_items(state, x)),
		"line": str(x.get("line", "")), "trick": str(x.get("trick", "")), "set": str(x.get("id", "")), "band": str(x.get("band", ""))}


## 跳过缺件的那套是防崩，但必须报错（tests/run 的 t_foes_complete 把全部阵容逐套查一遍）。
static func _items_known(items: Array) -> bool:
	for u in items:
		if not RunData.items().has(str(u.get("id", ""))):
			push_error("住户阵容里有物品表没有的：%s" % u.get("id", ""))
			return false
	return not items.is_empty()


## 全部预制阵容逐套查：缺件的「哪套哪件」。
static func missing_items() -> Array:
	var out: Array = []
	for d in range(1, 9):
		var path := "res://data/foes/d%d.json" % d
		if FileAccess.file_exists(path):
			for x in RunData.cached_json(path, []):
				for u in x.get("items", []):
					if not RunData.items().has(str(u.get("id", ""))):
						out.append("%s：%s" % [x.get("id", "d%d" % d), u.get("id", "")])
	if FileAccess.file_exists("res://data/foes/wild.json"):
		for w in RunData.cached_json("res://data/foes/wild.json", []):
			for day in w.get("by_day", {}):
				for u in w["by_day"][day]:
					if not RunData.items().has(str(u.get("id", ""))):
						out.append("路边战斗 %s 第 %s 天：%s" % [w.get("id", ""), day, u.get("id", "")])
			for u in w.get("loot", []):
				if not RunData.items().has(str(u.get("id", ""))):
					out.append("路边战斗 %s 战利品：%s" % [w.get("id", ""), u.get("id", "")])
	return out


static func _past_for(state: Dictionary) -> Dictionary:
	var past: Array = state.get("past", [])
	if int(state.get("run_no", 1)) < int(RunEconomy.e("past_from_run")) or past.is_empty():
		return {}
	if int(state.get("past_nights", 0)) >= int(RunEconomy.e("past_max_nights")):
		return {}
	if not RunRng.chance(state, "foe", 30):
		return {}
	var day := int(state["day"])
	for p in past:
		var lineup: Dictionary = p.get("by_day", {}).get(str(day), {})
		if not lineup.is_empty() and _items_known(lineup.get("items", [])):
			state["past_nights"] = int(state.get("past_nights", 0)) + 1
			return {"name": PAST_NAME % int(p["run"]), "kind": "往局", "origin": RunEnd.past_origin(p),
				"hint": str(p.get("hint", "")), "items": lineup["items"], "line": RunEnd.past_line(p), "past_id": p.get("id", "")}
	return {}


## 野物强弱的旋钮：wild_tier_plus 给每件加几档（封顶沉），量过以后调（12 第一节：野物对会摆的玩家赢 15% 到 25%）。
## 头两天保持好打；第三天起每件加两档，并把同一套按原样轮着补到比当晚少一格（量过：会摆的玩家下野物赢两成上下）。
static func _wild_scale(items: Array, day: int) -> Array:
	var arr: Array = RunEconomy.e("wild_tier_plus", [0])
	var plus := int(arr[clampi(day - 1, 0, arr.size() - 1)])
	var out: Array = items.map(func(u): return {"id": u["id"], "tier": mini(3, int(u.get("tier", 0)) + plus)})
	if day < int(RunEconomy.e("wild_fill_from", 99)) or out.is_empty():
		return out
	var target := int(RunData.rules()["cells_by_day"][day - 1]) - int(RunEconomy.e("wild_cells_minus"))
	var cells := 0
	for u in out:
		cells += int(RunData.item(str(u["id"]))["cells"])
	var base := out.duplicate()
	var k := 0
	while cells < target and k < 30:
		var u2: Dictionary = base[k % base.size()]
		var c := int(RunData.item(str(u2["id"]))["cells"])
		if cells + c <= target:
			out.append(u2.duplicate())
			cells += c
		k += 1
	return out


## 预制对手这一天摆几格：前几天不摆满，跟玩家买得起的格数走（理由见 05 文档）。
static func foe_cells(day: int) -> int:
	var cells := int(RunData.rules()["cells_by_day"][day - 1])
	var fill: Array = RunEconomy.e("foe_fill_pct")
	return maxi(2, cells * int(fill[clampi(day - 1, 0, fill.size() - 1)]) / 100)


## 小板野物：先用模拟台的 data/foes/wild.json（按天挑、阵容照 by_day 摆）；没有就用旧表现配。
## 路边战斗比当晚住户轻还是沉（14 第 10 条）：读模拟台在 wild.json 写的 heft（{天: 轻|差不多|沉}，和当晚住户同一把尺子量的），
## 没有那天的取最近一天；给玩家看写 Easy、Normal、Hard。没有 heft 的写空串。
const HEFT_CN := {"轻": "Easy", "差不多": "Normal", "沉": "Hard"}


## 路边战斗的标签（统筹 12-29）：按「对面家当 ÷ 我架上家当」当场算，家当 = 格数 × 等级价。
## 以前是模拟台按第 0 档会摆的玩家量出来的一张固定表，和玩家此刻架上有多少无关：量过，标「简单」的真实输率是 35%。
## 按比值分，照原样打的真实输率是 简单 6%、普通 35%、困难 73%（tools/sim/balance/wild_ratio.gd，第 0 档和第 2 档各三千场，两档一致）。
## 路边对手不随难度档变，但玩家在高档位会落后，比值自己就跟上了。foe 没给时退回旧表。
const WILD_EASY_PCT := 105
const WILD_HARD_PCT := 155


static func wild_weight(state: Dictionary, w: Dictionary, foe: Dictionary = {}) -> String:
	if foe.is_empty():
		return _heft_word(state, w)
	var mine := heft_points(state.get("shelf", []).filter(func(h): return not bool(h.get("bench", false))))
	var pct := heft_points(foe.get("items", [])) * 100 / maxi(1, mine)
	if pct < WILD_EASY_PCT:
		return "Easy"
	return "Normal" if pct < WILD_HARD_PCT else "Hard"


## 一排物品的家当：格数 × 等级价（和对手份额同一把尺子）。
static func heft_points(items: Array) -> int:
	var cost: Array = RunEconomy.e("tier_cost")
	var n := 0
	for u in items:
		n += int(RunData.item(str(u["id"])).get("cells", 1)) * int(cost[clampi(int(u.get("tier", 0)), 0, cost.size() - 1)])
	return n


static func _avg_tier(items: Array) -> float:
	if items.is_empty():
		return 0.0
	var sum := 0
	for u in items:
		sum += int(u.get("tier", 0))
	return float(sum) / items.size()


static func _heft_word(state: Dictionary, w: Dictionary) -> String:
	var heft: Variant = w.get("heft", {})
	if not heft is Dictionary or heft.is_empty():
		return ""
	var day := int(state["day"])
	var best := ""
	var gap := 99
	for k in heft:
		var g := absi(int(k) - day)
		if g < gap or (g == gap and int(k) < day):
			gap = g
			best = str(heft[k])
	return str(HEFT_CN.get(best, ""))


## avoid：这一步已经摆出来的野物名字，有别的可挑就不重样。
static func pick_wild(state: Dictionary, avoid: Array = []) -> Dictionary:
	var day := int(state["day"])
	var path := "res://data/foes/wild.json"
	var pool: Array = RunData.get_all()["wilds"]
	if FileAccess.file_exists(path):
		var all: Variant = RunData.cached_json(path, [])
		if all is Array:
			var ok: Array = (all as Array).filter(func(w): return w.get("by_day", {}).has(str(day)) and _items_known(w["by_day"][str(day)]))
			if not ok.is_empty():
				pool = ok
	var fresh: Array = pool.filter(func(w): return not avoid.has(str(w.get("name", ""))))
	return RunRng.pick(state, "wild", fresh if not fresh.is_empty() else pool)


## 小板野物：格子少一格，档次打七折。
static func wild(state: Dictionary, w: Dictionary) -> Dictionary:
	var day := int(state["day"])
	if w.get("by_day", {}).has(str(day)):
		return {"name": w["name"], "kind": "野物", "origin": ORIGIN_WILD, "hint": str(w.get("fam", "")), "items": lay(_wild_scale(w["by_day"][str(day)], day)),
			"line": str(w.get("line", "")), "trick": str(w.get("trick", ""))}
	var cells := maxi(2, foe_cells(day) - int(RunEconomy.e("wild_cells_minus")))
	var g := genes(state, "wild", cells, str(w.get("fam", "")), int(RunEconomy.e("wild_tier_pct")))
	return {"name": w["name"], "kind": "野物", "origin": ORIGIN_WILD, "hint": str(w.get("fam", "")), "items": lay(g), "line": str(w.get("line", ""))}


## 我这一边：功能系统（Assemble）拼好每件，再拨场面给的开关；mods 里 arms 写到自己，foe_calls_need 留给对面。
static func my_side(state: Dictionary) -> Dictionary:
	var shelf: Array = state["shelf"].filter(func(h): return not bool(h.get("bench", false)))
	var built := RunSys.side(state, shelf)
	var items: Array = built.get("items", [])
	for u in items:
		var h: Dictionary = {}
		for x in shelf:
			if int(x["cell"]) == int(u["cell"]):
				h = x
		for w in state.get("switches", []):
			if typeof(w["who"]) == TYPE_INT and int(w["who"]) == int(h.get("uid", -1)):
				_apply_sw(u, {str(w["key"]): w["v"]})
	var mods: Dictionary = built.get("mods", {})
	var side := {"cells": RunRules.shelf_cells(state), "money": int(state["money"]), "arms": mods.get("arms", RunRules.arms(state)),
		"calls_need": int(RunData.rules()["calls_need"]), "ctx": ctx(state), "items": items, "planks": built.get("planks", []), "mods": mods}
	_side_switches(state, side, "me")
	return side


## 拨一边的开关（02 第 19 节）：calls_need、arms、money；物品上的给 all 时人人都加。
static func _side_switches(state: Dictionary, side: Dictionary, who: String) -> void:
	for w in state.get("switches", []):
		if typeof(w["who"]) == TYPE_INT or not [who, "all"].has(str(w["who"])):
			continue
		var k := str(w["key"])
		match k:
			"calls_need":
				side["calls_need"] = int(w["v"])
			"arms":
				side["arms"] = w["v"]
			"money":
				side["money"] = maxi(0, int(side["money"]) + int(w["v"]))
			"call_ticks":
				if str(w["who"]) == who:
					side["call_ticks"] = int(w["v"])  # 只拨一边的（「对方装水都快一点」）：这一边自己的拍数；all 走 opts（审查四 10）
			"nails":
				pass
			_:
				for u in side["items"]:
					_apply_sw(u, {k: w["v"]})


static func _merge_sw(into: Dictionary, sw: Dictionary) -> void:
	for k in sw:
		if into.has(k) and (sw[k] is int) and (into[k] is int):
			into[k] = int(into[k]) + int(sw[k])
		else:
			into[k] = sw[k]


## 场面给的开关叠在已有加成上，不盖掉（坐一晚更沉、隔着、带沿痕给软都照旧算上原来的）。
## belly、plank 是百分数，在原数（缺省 100）上加；pct、flat、speed 这类整数相加；tags 并起来；其余照写。
static func _apply_sw(u: Dictionary, sw: Dictionary) -> void:
	for k in sw:
		var v: Variant = sw[k]
		match k:
			"belly", "plank":
				u[k] = int(u.get(k, 100)) + int(v)
			"calls_need":
				pass
			"tags":
				u[k] = _union_tags(u.get(k, ""), v)
			_:
				if (v is int) and (u.get(k) is int):
					u[k] = int(u[k]) + int(v)
				else:
					u[k] = v


static func _union_tags(have: Variant, add: Variant) -> Variant:
	var adds: Array = Array(str(add).split("", false)) if add is String else add
	if have is Array:
		var out: Array = have.duplicate()
		for t in adds:
			if not out.has(t):
				out.append(t)
		return out
	var t2 := str(have)
	for t in adds:
		if not t2.contains(str(t)):
			t2 += str(t)
	return t2


static func ctx(state: Dictionary) -> Dictionary:
	var h: Array = state.get("history", [])
	var losses := 0
	for r in h:
		if int(r.get("winner", 0)) == 1:
			losses += 1
	return {"nights": h.size(), "losses": losses, "delivered": int(state.get("delivered", 0)), "spent": int(state.get("spent", 0))}


## 对面一边。
static func foe_side(state: Dictionary, foe: Dictionary) -> Dictionary:
	var day := int(state["day"])
	var items: Array = []
	for u in foe["items"]:
		items.append(u.duplicate(true))
	var by_day: Array = RunData.rules()["cells_by_day"]
	var fs := {"cells": int(by_day[day - 1]), "money": 3 + day / 2, "arms": RunData.rules()["arms"].duplicate(),
		"calls_need": int(RunData.rules()["calls_need"]), "ctx": {"nights": mini(day - 1, 4), "losses": (day - 1) / 4,
		"delivered": mini((day - 1) / 2, 3), "spent": mini(8 + day, 16)}, "items": items, "planks": foe.get("planks", [])}
	_side_switches(state, fs, "foe")
	var mods: Dictionary = my_side_mods(state)
	if mods.has("foe_calls_need"):
		fs["calls_need"] = int(mods["foe_calls_need"])
	return fs


static func my_side_mods(state: Dictionary) -> Dictionary:
	return RunSys.side(state, state["shelf"].filter(func(h): return not bool(h.get("bench", false)))).get("mods", {})


static func opts(state: Dictionary, night: bool) -> Dictionary:
	var day := int(state["day"])
	var nails := 0
	var extra := 0
	var ticks := int(RunData.rules()["call_ticks"])
	for w in state.get("switches", []):
		if str(w["who"]) == "all" or str(w["who"]) == "me":
			if str(w["key"]) == "nails":
				extra += int(w["v"])
			elif str(w["key"]) == "call_ticks" and str(w["who"]) == "all":
				ticks = int(w["v"])  # 两边一起的；只拨一边的在 _side_switches 里写进那一边
	if night and day == int(RunEconomy.e("days")):
		nails = maxi(0, int(RunEconomy.e("nails_base")) + int(state.get("nails", 0)) + extra + RunRules.rank_v(state, "nails_plus"))
	# 难度第 4 档起：装水的门槛高出一截（ranks.json 的 line_pct），界面上「今晚要比对方重 N」读的就是这里
	var line := int(RunData.rules()["water_line"][day - 1]) * (100 + RunRules.rank_v(state, "line_pct")) / 100
	var o := {"line": line, "nails": nails, "log": true}
	if ticks != int(RunData.rules()["call_ticks"]):
		o["call_ticks"] = ticks        # 只有开关改了一声几拍才写；不写时按规则的每桶最短时间（rules.call_ramp）
	return o


## foe 动词：今晚的对手换成这位。who:<居民名> 用他的预制阵容；old:<往局编号> 用那一局那一晚的架子。
## 记成「今晚指定对手」：清早就换的，start_day 再抽今晚的对手时照它，不会被盖掉。第八晚的封口换不掉。
## old:$old 这类还没填的绑定当「最近一局」。
static func override(state: Dictionary, spec: String) -> void:
	var day := int(state["day"])
	if day == int(RunEconomy.e("days")):
		return
	var t := _from_spec(state, spec)
	if t.is_empty():
		return
	state["foe_pin"] = {"day": day, "spec": spec}
	state["tonight"] = hang_kept(state, t)


static func _from_spec(state: Dictionary, spec: String) -> Dictionary:
	var day := int(state["day"])
	if spec.begins_with("old:") or spec == "old":
		var id := spec.trim_prefix("old:")
		var pasts: Array = state.get("past", []).duplicate()
		pasts.reverse()
		for p in pasts:
			if id == "" or id == "old" or id.begins_with("$") or str(p.get("id", "")) == id or str(p.get("run", "")) == id:
				var bd: Dictionary = p.get("by_day", {})
				var lineup: Dictionary = bd.get(str(day), bd.get(str(bd.keys().back()) if not bd.is_empty() else "", {}))
				if not lineup.is_empty() and _items_known(lineup.get("items", [])):
					return {"name": PAST_NAME % int(p["run"]), "kind": "往局", "origin": RunEnd.past_origin(p),
						"hint": str(p.get("hint", "")), "items": lineup["items"], "line": RunEnd.past_line(p)}
				return {}
		return {}
	var who := spec.trim_prefix("who:")
	var own := prefab_of(state, day, who)
	if not own.is_empty():
		return own
	var t := _roll(state)
	t["name"] = who
	t["origin"] = ORIGIN_NEIGHBOR
	return t


## 空着肚子来的那位（「<who>.空着肚子」，托付没送到就立）：架子上少最小、级最低的那一件（统筹 12-27 写作线第 5 条；
## 06「收件人空着肚子来找你」）。只少一件，只少不是你押给它的那件。
const HUNGRY := ["撑着"]


static func hungry(state: Dictionary, t: Dictionary) -> Dictionary:
	var name := str(t.get("name", ""))
	if bool(t.get("hungry", false)) or not HUNGRY.has(name) or str(t.get("kind", "")) != "住户" or not state["flags"].has("%s.空着肚子" % name):
		return t
	var items: Array = t.get("items", [])
	if items.size() <= 1:
		return t
	var at := 0
	for i in items.size():
		var a: Dictionary = items[i]
		var b: Dictionary = items[at]
		var ka := [int(RunData.item(str(a["id"])).get("cells", 1)), int(a.get("tier", 0))]
		var kb := [int(RunData.item(str(b["id"])).get("cells", 1)), int(b.get("tier", 0))]
		if ka[0] < kb[0] or (ka[0] == kb[0] and ka[1] < kb[1]):
			at = i
	var out := t.duplicate(true)
	out["items"].remove_at(at)
	out["hungry"] = true
	return out


## 扣着你东西的那位（state.kept_by）来当对手时，把那件挂到它自己架子最外头来压你；格子不够就撤掉外头的。
## 空着肚子的先少一件，再挂扣着的那件。
static func hang_kept(state: Dictionary, t: Dictionary) -> Dictionary:
	t = hungry(state, t)
	var name := str(t.get("name", ""))
	var mine: Array = state.get("kept_by", []).filter(func(k): return str(k.get("to", "")) == name)
	if mine.is_empty() or str(t.get("kind", "")) != "住户":
		return t
	var out := t.duplicate(true)
	var h: Dictionary = mine[0]["item"]
	var need := int(RunData.item(str(h["id"])).get("cells", 1))
	var cells := int(RunData.rules()["cells_by_day"][clampi(int(state["day"]) - 1, 0, 7)])
	var items: Array = out.get("items", [])
	while not items.is_empty():
		var last: Dictionary = items[-1]
		var end := int(last["cell"]) + int(RunData.item(str(last["id"])).get("cells", 1))
		if end + need - 1 <= cells:
			break
		items.pop_back()
	var at := 1
	if not items.is_empty():
		at = int(items[-1]["cell"]) + int(RunData.item(str(items[-1]["id"])).get("cells", 1))
	items.append({"id": str(h["id"]), "tier": int(h.get("tier", 0)), "cell": at})
	out["items"] = items
	return out


## 这一位自己的预制阵容：当天有就用当天的；没有就往前找最近一天的（格子只少不多，摆得下），再没有往后找。
## 换对手是换人，不是只换名字（审查二 骨架 9）。
static func prefab_of(state: Dictionary, day: int, who: String) -> Dictionary:
	var days: Array = []
	for d in range(day, 0, -1):
		days.append(d)
	for d in range(day + 1, int(RunEconomy.e("days"))):
		days.append(d)
	for d in days:
		var path := "res://data/foes/d%d.json" % d
		if not FileAccess.file_exists(path):
			continue
		var sets: Array = (RunData.cached_json(path, []) as Array).filter(func(x): return str(x.get("who", "")) == who and _items_known(x.get("items", [])))
		if sets.is_empty():
			continue
		var x: Dictionary = RunRng.pick(state, "foe", sets)
		return {"name": who, "kind": "住户", "origin": ORIGIN_NEIGHBOR, "hint": str(x.get("hint", "")), "items": lay(rank_items(state, x)),
			"line": str(x.get("line", "")), "trick": str(x.get("trick", "")) if d == day else "", "set": str(x.get("id", "")), "band": str(x.get("band", ""))}
	return {}


## 只把规则引擎认得的板材交给战斗（data/planks/ 里有的）；占位板材只在画面上。
static func engine_planks(laid: Array) -> Array:
	var known: Dictionary = RunData.get_all().get("engine_planks", {})
	return laid.filter(func(p): return known.has(str(p["id"]))).duplicate(true)
