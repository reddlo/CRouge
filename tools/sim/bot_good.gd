## BotGood：比 BotSmart 强一档的自动玩家（17-playtest4 第二节第 4 条：两位真人十八晚全赢，会摆的比人弱）。
## 以后定难度以它为准。和 BotSmart 的区别：
##   - 路口三个去处各在副本上走一遍（进店照它自己的买法买完、打野物、做事），回来摆好打今晚的对手，比收益再挑；
##   - 摆架子：随机试几十种以后，再拿最好的那种逐对换位置往上爬，掉水、挡板这类配合靠真打自然算进去；
##   - 买货：一件一件试，也试两件一起；能和手里凑成合档的另加分（主动凑合成）；
##     第 3 天起，今晚已经赢得稳的时候，只买明显加分的，钱留着凑大件、高档货。
## 看得见的和人一样：今晚的对手（名字、招、整排架子）从白天起就摊开（17 第二节第 3 条）。
extends RefCounted

const LOOK_STEPS := 40        # 路口往前看：副本上最多走几步回到路口或傍晚
const CLIMB_PASSES := 2       # 摆法爬山：逐对换位走几遍
const SAFE := 12000
## 快档（smart.py --fast）：路口往前看时店里用 BotSmart 的买法；摆架子只试前 12 种、爬山一遍；买货不试两件一起。
## 一局从约 85 秒降到二十来秒，用来先选方向。
static var fast := false           # 分数高过这个算「今晚赢得稳」（BotSmart.score：赢在 1 万以上，越早越高）


static func decide(v: Dictionary, s: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	match str(v["phase"]):
		"map":
			return _map(v, s, rng)
		"shop":
			return _shop(v, s, rng)
		"rack", "wild":
			var a := _arrange(v, s, rng)
			return a if not a.is_empty() else {"do": "fight"}
	return BotSmart.decide(v, s, rng)


# ---------- 路口 ----------

static func _map(v: Dictionary, s: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var opts: Array = v["body"]["options"]
	var foe := BotSmart._foe(s)
	var best := -1
	var best_sc := -9999999
	for o in opts:
		var i := int(o["i"])
		var sc := _look(s, i, foe, rng)
		if sc > best_sc:
			best_sc = sc
			best = i
	if best < 0:
		return BotSmart.decide(v, s, rng)
	return {"do": "go", "i": best}


## 在副本上去第 i 个去处，用 BotSmart 的办法走完这一步，回来看今晚能打成什么样，再加上留下的钱。
static func _look(s: Dictionary, i: int, foe: Dictionary, rng: RandomNumberGenerator) -> int:
	var t: Dictionary = s.duplicate(true)
	var r := RunFlow.act(t, {"do": "go", "i": i})
	if not r["ok"]:
		return -9999999
	t = r["state"]
	var day := int(t["day"])
	var lrng := RandomNumberGenerator.new()
	lrng.seed = rng.seed + i * 131
	for n in LOOK_STEPS:
		var w := RunFlow.view(t)
		var ph := str(w["phase"])
		if ph in ["map", "rack", "night", "end", "result"] or int(t["day"]) != day:
			break
		var a: Dictionary = (_shop(w, t, lrng) if not fast else BotSmart.decide(w, t, lrng)) if ph == "shop" else BotSmart.decide(w, t, lrng)
		var rr := RunFlow.act(t, a)
		if not rr["ok"]:
			rr = RunFlow.act(t, BotBrain.fallback(w))
			if not rr["ok"]:
				break
		t = rr["state"]
	var lost := 0
	for h in t.get("history", []):
		lost += int(h.get("winner", 0))
	return BotSmart._best_with(t, foe, lrng) + _money_value(t) - lost * 3000


static func _money_value(t: Dictionary) -> int:
	return int(t.get("money", 0)) * (60 if int(t["day"]) < 8 else 0)


# ---------- 摆架子 ----------

static func _arrange(v: Dictionary, s: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	if not v["can"].has("arrange"):
		return {}
	var merge := BotSmart.safe_merge(v, s)
	if not merge.is_empty():
		return merge
	var night := str(v["phase"]) == "rack"
	var foe: Dictionary = BotSmart._foe(s) if night else s["now"]["options"][0]["pay"]["foe"]
	var cur := BotSmart.score(s, foe, night)
	var best := cur
	var best_o: Array = []
	var best_st := 0
	var cands: Array = BotSmart.candidates(s, rng)
	if fast:
		cands = cands.slice(0, 12)
	for order in cands:
		for start in [0, 1]:
			var sc := BotSmart.try_order(s, order, start, foe, night)
			if sc > best:
				best = sc
				best_o = order
				best_st = start
	if best_o.is_empty():
		best_o = s["shelf"].map(func(h): return int(h["uid"]))
	# 爬山：逐对换位，变好就留下
	for p in (1 if fast else CLIMB_PASSES):
		var improved := false
		for a in best_o.size():
			for b in range(a + 1, best_o.size()):
				var o2: Array = best_o.duplicate()
				var tmp: Variant = o2[a]
				o2[a] = o2[b]
				o2[b] = tmp
				var sc := BotSmart.try_order(s, o2, best_st, foe, night)
				if sc > best:
					best = sc
					best_o = o2
					improved = true
		if not improved:
			break
	if best > cur + 50:
		return {"do": "arrange", "order": best_o, "start": best_st}
	return {}


# ---------- 买货 ----------

static func _shop(v: Dictionary, s: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var merge := BotSmart.safe_merge(v, s)
	if not merge.is_empty():
		return merge
	var inst := BotBrain._install(v)
	if not inst.is_empty():
		return inst
	var foe := BotSmart._foe(s)
	var base := BotSmart._best_with(s, foe, rng)
	var day := int(s["day"])
	var goods: Array = v["body"]["goods"]
	var best := base
	var best_i := -1
	var singles := {}
	for i in goods.size():
		var g: Dictionary = goods[i]
		if bool(g["sold"]) or not bool(g.get("ok", true)):
			continue
		var r := RunFlow.act(s, {"do": "buy", "i": i})
		if not r["ok"]:
			continue
		var sc := BotSmart._best_with(r["state"], foe, rng) + _keep(g, s)
		singles[i] = [sc, r["state"]]
		if sc > best:
			best = sc
			best_i = i
	# 两件一起：头一件单买不划算、和第二件配起来才划算的
	for i in ({} if fast else singles):
		var t: Dictionary = singles[i][1]
		var w := RunFlow.view(t)
		var g2s: Array = w["body"].get("goods", [])
		for j in g2s.size():
			if j == i or bool(g2s[j]["sold"]) or not bool(g2s[j].get("ok", true)):
				continue
			var r2 := RunFlow.act(t, {"do": "buy", "i": j})
			if not r2["ok"]:
				continue
			var sc2 := BotSmart._best_with(r2["state"], foe, rng) + _keep(goods[i], s) + _keep(g2s[j], s)
			if sc2 > best:
				best = sc2
				best_i = int(i)
	# 留钱：第 3 天起，今晚已经赢得稳，只为明显的好处花钱
	var need := 200 if day < 3 else (900 if base > SAFE else 200)
	if best_i >= 0 and best > base + need:
		return {"do": "buy", "i": best_i}
	var money := int(v["top"]["money"])
	var reroll: Variant = v["body"].get("reroll")
	if reroll != null and money >= int(reroll) + 10 and int(reroll) <= 3:
		return {"do": "reroll"}
	return {"do": "leave"}


## 往后用得上：能和手里的凑成合档、档高、格大的另加分（今晚的分只看今晚）。
static func _keep(g: Dictionary, s: Dictionary) -> int:
	var c: Dictionary = g["card"]
	var sc := 200 * int(c["tier"]) + 80 * int(RunData.item(str(c["id"])).get("cells", 1))
	for h in s["shelf"] + s["bag"]:
		if str(h["id"]) == str(c["id"]) and int(h["tier"]) == int(c["tier"]):
			sc += 900
			break
	return sc
