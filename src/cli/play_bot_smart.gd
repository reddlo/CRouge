class_name BotSmart
## 「会摆的」自动玩家（12 第一节）：人的替身。看得见的和人一样（对面的架子中午起就摊开），
## 区别只在它肯花力气：每次整理都拿今晚的对手真打几十种摆法，挑最好的；买货也先试打再买。
## 引擎不记日志一场两三毫秒，一次整理几十场够用。

const TRIES := 28


static func decide(v: Dictionary, s: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	match str(v["phase"]):
		"map":
			return _map(v, s, rng)
		"shop":
			return _shop(v, s, rng)
		"wild":
			var tidy := _arrange(s, v, rng)
			if not tidy.is_empty():
				return tidy
			return {"do": "fight"}  # 量野物强弱时要每场都打，人也多半会打
		"rack":
			var a := _arrange(s, v, rng)
			return a if not a.is_empty() else {"do": "fight"}
	return BotBrain.decide("greedy", v, rng)


## 对手：中午以后是今晚那位；之前用今晚那位也行（看得见的是名字和主族，阵容状态里已经定了）。
static func _foe(s: Dictionary) -> Dictionary:
	return s.get("tonight", {})


## 打一场，给个分：赢得越早越好，输得越晚越好，再加压力差。
static func score(s: Dictionary, foe: Dictionary, night: bool) -> int:
	if foe.is_empty() or s["shelf"].is_empty():
		return -100000
	var me := RunFoes.my_side(s)
	var fs := RunFoes.foe_side(s, foe)
	var opts := RunFoes.opts(s, night)
	opts["log"] = false
	var r := RunBattle.run(me, fs, opts)
	var p: Array = r.get("pressure", [0, 0])
	var base := 0
	match int(r["winner"]):
		0:
			base = 20000 - int(r["ticks"]) * 10
		1:
			base = -20000 + int(r["ticks"]) * 10
	return base + clampi(int(p[0]) - int(p[1]), -5000, 5000)


## 摆法：架上和背囊里的物品，挑一组挂得下的、排个先后、贴里或贴外。随机试 TRIES 种加几种规整的。
static func candidates(s: Dictionary, rng: RandomNumberGenerator) -> Array:
	var all: Array = s["shelf"] + s["bag"].filter(func(h): return true)
	var n := RunRules.shelf_cells(s)
	var outs: Array = []
	var by_value := all.duplicate()
	by_value.sort_custom(func(a, b): return _value(a) < _value(b))
	outs.append(_fit(by_value, n, false))
	var rev := by_value.duplicate()
	rev.reverse()
	outs.append(_fit(rev, n, true))
	outs.append(s["shelf"].map(func(h): return int(h["uid"])))
	for k in TRIES:
		var sh := all.duplicate()
		for i in range(sh.size() - 1, 0, -1):
			var j := rng.randi() % (i + 1)
			var t: Variant = sh[i]
			sh[i] = sh[j]
			sh[j] = t
		outs.append(_fit(sh, n, rng.randf() < 0.5))
	return outs


## 按这个先后挑挂得下的；top_first 为真时先挑值钱的再排序。
static func _fit(arr: Array, n: int, top_first: bool) -> Array:
	var src := arr.duplicate()
	if top_first:
		src.sort_custom(func(a, b): return _value(a) > _value(b))
	var used := 0
	var pick: Array = []
	for h in src:
		var c := RunShelf.cells_of(h)
		if used + c <= n:
			pick.append(h)
			used += c
	var order: Array = []
	for h in arr:
		if pick.has(h):
			order.append(int(h["uid"]))
	return order


static func _value(h: Dictionary) -> int:
	return RunEconomy.price(str(h["id"]), int(h["tier"])) * 10 / maxi(1, RunShelf.cells_of(h))


## 试一种摆法的分（在副本上摆）。
static func try_order(s: Dictionary, order: Array, start: int, foe: Dictionary, night: bool) -> int:
	var t: Dictionary = s.duplicate(true)
	t["notes"] = []
	if RunShelf.arrange(t, order, start) != "":
		return -999999
	return score(t, foe, night)


static func _arrange(s: Dictionary, v: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	if not v["can"].has("arrange") or bool(s.get("now", {}).get("smart_done", false)):
		return {}
	var merge := safe_merge(v, s)
	if not merge.is_empty():
		return merge
	var night := str(v["phase"]) == "rack"
	var foe: Dictionary = _foe(s) if night else s["now"]["options"][0]["pay"]["foe"]
	var cur := score(s, foe, night)
	var best := cur
	var best_a: Dictionary = {}
	for order in candidates(s, rng):
		for start in [0, 1]:
			var sc := try_order(s, order, start, foe, night)
			if sc > best + 50:
				best = sc
				best_a = {"do": "arrange", "order": order, "start": start}
	return best_a


static func _wild_ok(s: Dictionary) -> bool:
	var foe: Dictionary = s["now"]["options"][0]["pay"]["foe"]
	return score(s, foe, false) > -5000 or int(s["day"]) <= 2


## 买货：每件能买的先在副本上买下、摆好，打一场今晚的对手，比现在好就买最好的那件。
static func _shop(v: Dictionary, s: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var merge := safe_merge(v, s)
	if not merge.is_empty():
		return merge
	var inst := BotBrain._install(v)
	if not inst.is_empty():
		return inst
	var foe := _foe(s)
	var base := _best_with(s, foe, rng)
	var best := base
	var best_i := -1
	var goods: Array = v["body"]["goods"]
	for i in goods.size():
		var g: Dictionary = goods[i]
		if bool(g["sold"]) or not bool(g.get("ok", true)):
			continue
		var r := RunFlow.act(s, {"do": "buy", "i": i})
		if not r["ok"]:
			continue
		var sc := _best_with(r["state"], foe, rng) + _keep_value(g)
		if sc > best:
			best = sc
			best_i = i
	if best_i >= 0:
		return {"do": "buy", "i": best_i}
	var swap := _sell_for_room(s, goods, foe, base, rng)
	if not swap.is_empty():
		return swap
	if bool(v["body"].get("reroll_ok", true)) and int(v["top"]["money"]) >= int(v["body"]["reroll"]) + 8 and int(v["body"]["reroll"]) <= 3:
		return {"do": "reroll"}
	return {"do": "leave"}


## 没地方放才买不下时，会摆的人会先卖掉最不值钱的一件再买（试玩四：后几天剩的钱要看会换货的玩家）。
static func _sell_for_room(s: Dictionary, goods: Array, foe: Dictionary, base: int, rng: RandomNumberGenerator) -> Dictionary:
	var all: Array = (s["shelf"] + s["bag"]).filter(func(h): return str(h.get("quest", "")) == "" and not h.get("inner") is Dictionary)
	if all.is_empty():
		return {}
	all.sort_custom(func(a, b): return _value(a) < _value(b))
	var cheap: Dictionary = all[0]
	var r0 := RunFlow.act(s, {"do": "sell", "uid": int(cheap["uid"])})
	if not r0["ok"]:
		return {}
	for i in goods.size():
		var g: Dictionary = goods[i]
		if bool(g["sold"]) or int(g["price"]) <= RunEconomy.price(str(cheap["id"]), int(cheap["tier"])):
			continue
		if RunFlow.act(s, {"do": "buy", "i": i})["ok"]:
			continue  # 本来就买得下，上面已经算过了
		var r := RunFlow.act(r0["state"], {"do": "buy", "i": i})
		if r["ok"] and _best_with(r["state"], foe, rng) + _keep_value(g) > base:
			return {"do": "sell", "uid": int(cheap["uid"])}
	return {}


## 摆好以后最好的分（少试几种，省时间）。
static func _best_with(s: Dictionary, foe: Dictionary, rng: RandomNumberGenerator) -> int:
	var best := score(s, foe, true)
	var cands := candidates(s, rng).slice(0, 10)
	for order in cands:
		best = maxi(best, try_order(s, order, 0, foe, true))
	return best


## 往后用得上：同名能合、档高的，多给一点分，免得只看今晚。
static func _keep_value(g: Dictionary) -> int:
	var c: Dictionary = g["card"]
	return (300 if (not c.get("partners", []).is_empty()) else 0) + 150 * int(c["tier"])


static func _map(v: Dictionary, s: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var opts: Array = v["body"]["options"]
	var money := int(v["top"]["money"])
	var best := 0
	var best_sc := -99999
	for o in opts:
		var sc := 0
		match str(o["kind"]):
			"摊子":
				sc = money * 3
			"小板":
				sc = 12  # 不先偷看能不能赢，人看见战利品就去；这样量出来的野物胜率才是真的
			"事":
				sc = 10
		if sc > best_sc:
			best_sc = sc
			best = int(o["i"])
	return {"do": "go", "i": best}


static func _wild_win_hint(s: Dictionary, i: int) -> bool:
	var o: Dictionary = s["now"]["options"][i]
	return score(s, o["pay"]["foe"], false) > 0


## 合档动作先在副本上试一下：被退回（合了以后口底冲突之类）就当没有可合的，接着买和摆（审查二 骨架 11）。
static func safe_merge(v: Dictionary, s: Dictionary) -> Dictionary:
	var m := BotBrain._merge(v)
	if m.is_empty():
		return {}
	var r := RunFlow.act(s, m)
	return m if bool(r.get("ok", false)) else {}
