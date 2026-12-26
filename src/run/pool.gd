class_name RunPool
## 这一局摊上出什么：开哪几族、第五族、货的档次、同名件保底。


## 开局开四族：从十一族里按 seed 抽。
const FIRST_RUN_FAMS := ["滚", "摞", "溢", "憋"]


## 第一局定死开滚、摞、溢、憋（教学好讲）；第二局起随机，剧情 fam_open 记下的先开。
static func roll_fams(state: Dictionary) -> Array:
	if int(state.get("run_no", 1)) <= 1:
		return FIRST_RUN_FAMS.duplicate()
	var fams := RunRng.shuffled(state, "shop", RunData.FAMS)
	var out: Array = []
	for f in state.get("fam_force", []):
		if RunData.FAMS.has(f) and not out.has(f) and out.size() < int(RunEconomy.e("open_fams")):
			out.append(f)
	for f in fams:
		if out.size() >= int(RunEconomy.e("open_fams")):
			break
		if not out.has(f):
			out.append(f)
	return out


## 这一局的货池：入门件常驻，加上开了的族（含第五族）全部件，再加以它们为一头的桥件。
static func ids(state: Dictionary) -> Array:
	var open: Array = state["fams"].duplicate()
	if str(state.get("fam5", "")) != "":
		open.append(state["fam5"])
	var out: Array = RunData.starters().duplicate()
	for id in RunData.items():
		var it: Dictionary = RunData.items()[id]
		if not RunData.usable(id):
			continue
		if open.has(str(it.get("fam", ""))) or (str(it.get("fam2", "")) != "" and open.has(str(it["fam2"]))):
			if not out.has(id):
				out.append(id)
	out.sort()
	return out


## 第三天傍晚前帮得最多的那位定第五族；打平看最后一次。已经开了就换成摞，再开了换捎。
static func fifth_fam(state: Dictionary) -> String:
	var helps: Dictionary = state.get("helps", {})
	var best := ""
	var best_n := 0
	var last: String = str(state.get("last_help", ""))
	for who in helps:
		var n := int(helps[who])
		if n > best_n or (n == best_n and who == last):
			best = who
			best_n = n
	var fam := RunPeople.fam5_of(best) if best != "" else ""
	if fam == "":
		fam = str(RunRng.pick(state, "shop", RunData.FAMS))
	for alt in [fam, "摞", "捎"]:
		if not state["fams"].has(alt):
			return alt
	for f in RunData.FAMS:
		if not state["fams"].has(f):
			return f
	return fam


static func roll_tier(state: Dictionary, stream: String) -> int:
	var odds: Array = RunEconomy.e("tier_odds")
	var row: Array = odds[clampi(int(state["day"]) - 1, 0, odds.size() - 1)]
	return maxi(0, RunRng.weighted(state, stream, row))


## 手里有的名字（含肚里套着的不算）。
static func owned_names(state: Dictionary) -> Array:
	var out: Array = []
	for where in ["shelf", "bag"]:
		for h in state[where]:
			if int(h["tier"]) < 3 and not out.has(str(h["id"])):
				out.append(str(h["id"]))
	return out


## 摊上 n 件货。手里有的名字权重乘 twin_weight；连续 twin_pity 个摊子没见到同名件，这次必有一件。
static func roll_goods(state: Dictionary, n: int, only_fam: String = "") -> Array:
	var pool := ids(state).filter(func(i): return RunRules.shape_ok(state, i))
	n = mini(n, pool.size())
	if only_fam != "":
		var narrowed: Array = pool.filter(func(i): return str(RunData.item(i).get("fam", "")) == only_fam)
		if narrowed.size() >= n:
			pool = narrowed
	var owned := owned_names(state)
	var weights: Array = []
	for id in pool:
		weights.append(int(RunEconomy.e("twin_weight")) if owned.has(id) else 1)
	var out: Array = []
	var twin_seen := false
	for k in n:
		var i := RunRng.weighted(state, "shop", weights)
		var id: String = pool[i]
		weights[i] = 0  # 一个摊上不重样
		if owned.has(id):
			twin_seen = true
		out.append({"id": id, "tier": roll_tier(state, "shop")})
	return _pity(state, out, owned, twin_seen)


static func _pity(state: Dictionary, goods: Array, owned: Array, twin_seen: bool) -> Array:
	if owned.is_empty():
		return goods
	if twin_seen:
		state["pity"] = 0
		return goods
	state["pity"] = int(state.get("pity", 0)) + 1
	if int(state["pity"]) <= int(RunEconomy.e("twin_pity")):
		return goods
	# 保底：换掉最后一件，换成手里某件同名，档次取手里那件的档（才合得上）。
	var id: String = RunRng.pick(state, "shop", owned)
	var tier := 0
	for where in ["shelf", "bag"]:
		for h in state[where]:
			if str(h["id"]) == id:
				tier = int(h["tier"])
	goods[goods.size() - 1] = {"id": id, "tier": tier}
	state["pity"] = 0
	return goods


## 小板的战利品：从池里抽一件，档次比摊上高一点。
static func roll_loot(state: Dictionary, fam: String) -> Dictionary:
	var pool := ids(state).filter(func(i): return RunRules.shape_ok(state, i))
	# 小板战利品优先给架上已有的同名件，同档，好合（11 第 10 节）
	var mine: Array = state["shelf"].filter(func(h): return int(h["tier"]) < 3 and pool.has(str(h["id"])))
	if not mine.is_empty() and RunRng.chance(state, "loot", 60):
		var h: Dictionary = mine[RunRng.roll(state, "loot", mine.size())]
		return {"id": str(h["id"]), "tier": int(h["tier"])}
	var narrowed: Array = pool.filter(func(i): return str(RunData.item(i).get("fam", "")) == fam)
	if not narrowed.is_empty() and RunRng.chance(state, "loot", 60):
		pool = narrowed
	var id: String = RunRng.pick(state, "loot", pool)
	var tier := mini(3, roll_tier(state, "loot") + (1 if RunRng.chance(state, "loot", 25) else 0))
	return {"id": id, "tier": tier}
