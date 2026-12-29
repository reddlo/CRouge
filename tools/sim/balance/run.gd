extends SceneTree
## 构筑和数值平衡的整局量具。由 tools/sim/balance/drive.py 并行调起。
##
## 和 tools/sim/smart.gd 的区别：
##   - 默认按第三局以后的规则打（十一族随机开四族、换配件、认熟都放开），--first 才是第一局；
##   - --fam 族：强开这一族，第 2 天起只买主族或副族是它的（--pure 只买主族是它的，不买桥件）；
##   - 会摆的玩家（BotSmart）之外，木板、散配件、放进肚里、收委托都拿今晚的对手真打一场再决定，
##     不再随手挑：量「这套系统值多少」时，电脑得是会用它的；
##   - --no plank,part,nest,quest,dent,bridge：关掉一套系统，和不关的比胜率差；
##   - --freeze 天：这一天打完以后只买架上已有的同名件（一招鲜：阵容定型后不再变）。
## 每晚的对手和 smart.gd 一样按局号轮着挑 data/foes 那一天的一套。

const MAX_ACTS := 900
const GAIN := 30

var fam := ""
var pure := false
var first := false
var freeze := 0
var no := {}
var lock_ids: Array = []      # --only：只买这几件（逗号分开），量一套固定阵容
var used := {}
var offers := {}             # "天|步|件|档" → [买得起过没有, 买了没有]
var marg: Array = []         # 每晚每件：[天, 件, 档, 原样赢没赢, 换成同大小同档白板赢没赢, 原样分, 白板分]


func _init() -> void:
	var a := _args()
	fam = str(a.get("fam", ""))
	pure = a.has("pure")
	first = a.has("first")
	freeze = int(a.get("freeze", 0))
	for k in str(a.get("no", "")).split(",", false):
		no[k] = true
	lock_ids = Array(str(a.get("only", "")).split(",", false))
	var foes := {}
	for d in range(1, 9):
		var got: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/foes/d%d.json" % d))
		foes[d] = got if got is Array else []
	var out := FileAccess.open(str(a["out"]), FileAccess.WRITE)
	var seed0 := int(a.get("seed", 1))
	for k in int(a.get("runs", 1)):
		out.store_line(JSON.stringify(_play(seed0 + k, foes)))
		out.flush()
	quit(0)


func _args() -> Dictionary:
	var out := {}
	var args := Array(OS.get_cmdline_user_args())
	var i := 0
	while i < args.size():
		var k := str(args[i]).trim_prefix("--")
		if i + 1 < args.size() and not str(args[i + 1]).begins_with("--"):
			out[k] = args[i + 1]
			i += 2
		else:
			out[k] = true
			i += 1
	return out


func _play(seed: int, foes: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7919 + 17
	var meta := {"runs": 0} if first else {"runs": 2, "rank_open": 1, "fam_open_next": [fam] if fam != "" else []}
	var s := RunFlow.new_run(seed, "plain", 0, meta)
	var row := {"seed": seed, "nights": [], "foes": [], "problem": "", "shelves": []}
	used = {}
	offers = {}
	marg = []
	var set_day := 0
	var snapped := 0
	for n in MAX_ACTS:
		var day := int(s["day"])
		if day != set_day and day >= 1:
			set_day = day
			var pool: Array = foes.get(day, [])
			if not pool.is_empty():
				var r: Dictionary = pool[(seed * 7 + day * 3) % pool.size()]
				var genes: Array = RunFoes.rank_items(s, r).map(func(u): return {"id": str(u["id"]), "tier": int(u["tier"])})
				s["tonight"] = {"name": str(r.get("who", "")), "kind": "住户", "origin": "住户", "hint": str(r.get("hint", "")),
					"items": RunFoes.lay(genes), "line": str(r.get("line", "")), "prefab": str(r.get("id", ""))}
				row["foes"].append(str(r["id"]))
		var v := RunFlow.view(s)
		if str(v["phase"]) == "end" and bool(v["body"].get("done", false)):
			break
		if str(v["phase"]) == "battle" and snapped != day and str(s.get("now", {}).get("kind", "")) == "night":
			snapped = day
			row["shelves"].append(_shelf_note(s))
			_marginals(s)
		var action := _decide(v, s, rng)
		var res := RunFlow.act(s, action)
		if not res["ok"]:
			res = RunFlow.act(s, BotBrain.fallback(v))
			if not res["ok"]:
				row["problem"] = "第 %d 天 %s 卡住：%s" % [day, v["phase"], res["error"]]
				break
		s = res["state"]
		if no.has("dent"):
			for h in s["shelf"] + s["bag"]:
				h["dents"] = []
				if h.get("inner") is Dictionary:
					h["inner"]["dents"] = []
	for r in s["history"]:
		row["nights"].append(int(r["winner"]))
	row["day"] = int(s["day"])
	row["fams"] = s["fams"] + ([s["fam5"]] if str(s["fam5"]) != "" else [])
	row["battle_errors"] = int(s.get("battle_errors", 0))
	row["used"] = used
	row["offers"] = offers.keys().map(func(k): return [k, offers[k][0], offers[k][1]])
	row["marg"] = marg
	return row


func _shelf_note(s: Dictionary) -> Dictionary:
	var cells := 0
	var mine := 0
	var parts := 0
	var dents := 0
	var nested := 0
	var quests := 0
	var bridges := 0
	var items: Array = []
	for h in s["shelf"]:
		var it: Dictionary = RunData.item(str(h["id"]))
		var c := int(it.get("cells", 1))
		cells += c
		if fam != "" and (str(it.get("fam", "")) == fam or str(it.get("fam2", "")) == fam):
			mine += c
		if str(it.get("fam2", "")) != "":
			bridges += 1
		parts += int(h.get("mouth") != null) + int(h.get("bottom") != null) + int(str(h.get("lining", "")) != "")
		dents += h.get("dents", []).size()
		nested += int(h.get("inner") is Dictionary)
		quests += int(str(h.get("quest", "")) != "")
		items.append([str(h["id"]), int(h["tier"]), int(h["cell"])])
	return {"day": int(s["day"]), "items": items, "cells": cells, "mine": mine, "gaps": RunRules.shelf_cells(s) - cells,
		"parts": parts, "dents": dents, "nested": nested, "quests": quests, "bridges": bridges,
		"planks": s["planks"].map(func(p): return str(p["id"])), "money": int(s["money"])}


func _mark(k: String) -> void:
	used[k] = int(used.get(k, 0)) + 1


# ---------- 怎么挑 ----------

func _decide(v: Dictionary, s: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var ph := str(v["phase"])
	if ph == "plank":
		return _plank(v, s)
	if ph == "pick" and str(s["now"].get("then", {}).get("do", "")) == "quest_in":
		return _quest(v, s)
	if ph == "rack":
		var o := _organize(v, s)
		if not o.is_empty():
			return o
	if ph == "shop":
		return _shop(v, s, rng)
	return BotSmart.decide(_plain(v), s, rng)


## 交给 BotSmart 以前：散配件不让它随手装（BotBrain._install 装到最贵那件上，不看合不合适）。
func _plain(v: Dictionary) -> Dictionary:
	var v2: Dictionary = v.duplicate(true)
	if v2.has("bag"):
		v2["bag"]["loose"] = []
	return v2


func _allowed(id: String, s: Dictionary) -> bool:
	var it: Dictionary = RunData.item(id)
	if not lock_ids.is_empty():
		return lock_ids.has(id)
	if no.has("bridge") and str(it.get("fam2", "")) != "":
		return false
	if freeze > 0 and int(s["day"]) > freeze:
		return (s["shelf"] + s["bag"]).any(func(h): return str(h["id"]) == id)
	if fam != "" and int(s["day"]) >= 2:
		if pure:
			return str(it.get("fam", "")) == fam
		return str(it.get("fam", "")) == fam or str(it.get("fam2", "")) == fam
	return true


func _shop(v: Dictionary, s: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var v2 := _plain(v)
	if v2["body"].get("reroll") == null:
		v2["body"]["reroll"] = 9999
	for g in v2["body"]["goods"]:
		if not _allowed(str(g["card"]["id"]), s):
			g["sold"] = true
	var a := BotSmart.decide(v2, s, rng)
	_note_offers(v, s, a)
	if str(a["do"]) in ["buy", "sell", "merge"] or no.has("part"):
		return a
	# 没有值得买的货了，再看散配件：买下来、装到最合适的那件上，今晚能好多少
	var foe := BotSmart._foe(s)
	var base := BotSmart.score(s, foe, true)
	var best := base + 100
	var best_i := -1
	for p in v["body"].get("parts", []):
		if bool(p["sold"]) or int(p["price"]) > int(v["top"]["money"]):
			continue
		var r := RunFlow.act(s, {"do": "buy", "part": int(p["i"])})
		if not r["ok"]:
			continue
		var t: Dictionary = r["state"]
		var li: int = t.get("loose", []).size() - 1
		for h in t["shelf"]:
			var r2 := RunFlow.act(t, {"do": "swap_part", "uid": int(h["uid"]), "slot": str(p["slot"]), "loose": li})
			if r2["ok"]:
				var sc := BotSmart.score(r2["state"], foe, true)
				if sc > best:
					best = sc
					best_i = int(p["i"])
	if best_i >= 0:
		_mark("buy_part")
		return {"do": "buy", "part": best_i}
	return a


## 开打前：手上的散配件、背包里的小件，各试一遍装上去、放进去，今晚变好就做。
func _organize(v: Dictionary, s: Dictionary) -> Dictionary:
	var foe := BotSmart._foe(s)
	var base := BotSmart.score(s, foe, true)
	var best := base + GAIN
	var best_a := {}
	if not no.has("part") and v["can"].has("swap_part"):
		var loose: Array = v["bag"].get("loose", [])
		for p in loose:
			for h in s["shelf"]:
				var a := {"do": "swap_part", "uid": int(h["uid"]), "slot": str(p["slot"]), "loose": int(p["i"])}
				var r := RunFlow.act(s, a)
				if r["ok"]:
					var sc := BotSmart.score(r["state"], foe, true)
					if sc > best:
						best = sc
						best_a = a
	if not no.has("nest") and v["can"].has("nest"):
		for b in s["bag"]:
			if b.get("inner") is Dictionary or str(b.get("quest", "")) != "":
				continue
			for h in s["shelf"]:
				if h.get("inner") is Dictionary or str(h.get("quest", "")) != "":
					continue
				var a := {"do": "nest", "uid": int(b["uid"]), "into": int(h["uid"])}
				var r := RunFlow.act(s, a)
				if r["ok"]:
					var sc := BotSmart.score(r["state"], foe, true)
					if sc > best:
						best = sc
						best_a = a
	if not best_a.is_empty():
		_mark(str(best_a["do"]))
	return best_a


func _plank(v: Dictionary, s: Dictionary) -> Dictionary:
	if no.has("plank"):
		return {"do": "leave"}
	var b: Dictionary = v["body"]
	var list: Array = b["spare"] if not b["spare"].is_empty() else b["options"]
	var key := "spare" if not b["spare"].is_empty() else "i"
	var foe := BotSmart._foe(s)
	var best := BotSmart.score(s, foe, true)
	var best_a := {}
	for c in list:
		for seg in c["segs"]:
			if str(c["seg_why"][str(seg)]) != "":
				continue
			var a := {"do": "lay", key: int(c["i"]), "seg": int(seg)}
			var r := RunFlow.act(s, a)
			if r["ok"]:
				var sc := BotSmart.score(r["state"], foe, true)
				if sc >= best:
					best = sc
					best_a = a
	if best_a.is_empty():
		return {"do": "leave"}
	_mark("plank")
	return best_a


func _quest(v: Dictionary, s: Dictionary) -> Dictionary:
	if no.has("quest"):
		return {"do": "leave"}
	var foe := BotSmart._foe(s)
	var best := BotSmart.score(s, foe, true) - 500
	var best_i := -1
	for i in s["now"]["options"].size():
		var r := RunFlow.act(s, {"do": "pick", "i": i})
		if r["ok"]:
			var sc := BotSmart.score(r["state"], foe, true)
			if sc > best:
				best = sc
				best_i = i
	if best_i < 0:
		return {"do": "leave"}
	_mark("quest")
	return {"do": "pick", "i": best_i}


## 摊上每件货：这次逛摊买得起过没有、最后买了没有。电脑买不买是真打今晚的对手比出来的，
## 所以「见到又买得起、却总不买」就是没人该拿，「见到就买」就是该查的强件。
func _note_offers(v: Dictionary, s: Dictionary, a: Dictionary) -> void:
	var goods: Array = v["body"]["goods"]
	for i in goods.size():
		var g: Dictionary = goods[i]
		var id := str(g["card"]["id"])
		if not _allowed(id, s):
			continue
		var k := "%d|%d|%s|%d" % [int(s["day"]), int(s["step"]), id, int(g["card"]["tier"])]
		var row: Array = offers.get(k, [0, 0])
		if not bool(g["sold"]) and int(g["price"]) <= int(v["top"]["money"]):
			row[0] = 1
		if str(a["do"]) == "buy" and int(a.get("i", -1)) == i and not a.has("part"):
			row[0] = 1
			row[1] = 1
		offers[k] = row


## 开打前架上每一件：换成同大小同档的白板（不带配件、强化、肚里的东西），同一个对手再打一场。
func _marginals(s: Dictionary) -> void:
	var foe := BotSmart._foe(s)
	var me := RunFoes.my_side(s)
	var fs := RunFoes.foe_side(s, foe)
	var opts := RunFoes.opts(s, true)
	opts["log"] = false
	var base := int(RunBattle.run(me, fs, opts)["winner"])
	for k in me["items"].size():
		var u: Dictionary = me["items"][k]
		var id := str(u["id"])
		var m2: Dictionary = me.duplicate(true)
		m2["items"][k] = {"id": "blank%d" % int(RunData.item(id).get("cells", 1)), "tier": int(u["tier"]), "cell": int(u["cell"])}
		var w := int(RunBattle.run(m2, fs, opts)["winner"])
		marg.append([int(s["day"]), id, int(u["tier"]), int(base == 0), int(w == 0)])
