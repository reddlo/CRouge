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


## 第二局起，开局前从三类里挑一类这一局一定开（重玩诊断 1）。回 [{fam, new, few}]：
## 头一个尽量是上一局没开过的，第二个是图鉴里见得最少的，第三个随便。剧情已经定了要开的不再拿来挑。
## 用自己的随机流，不动摊子、路口那几条的次序。
static func fam_choices(state: Dictionary, meta: Dictionary) -> Array:
	var forced: Array = state.get("fam_force", [])
	var last: Array = meta.get("last_fams", [])
	var cands: Array = RunRng.shuffled(state, "fam", RunData.FAMS.filter(func(f): return not forced.has(f)))
	if cands.size() < 3:
		return []
	var seen := {}
	var marks: Variant = meta.get("seen_marks", {})
	for id in (marks.get("items", []) if marks is Dictionary else []):
		var f := str(RunData.items().get(str(id), {}).get("fam", ""))
		seen[f] = int(seen.get(f, 0)) + 1
	var total := {}
	for id in RunData.items():
		if RunData.usable(str(id)):
			var f2 := str(RunData.items()[id].get("fam", ""))
			total[f2] = int(total.get(f2, 0)) + 1
	var share := func(f: String) -> int:
		return int(seen.get(f, 0)) * 1000 / maxi(1, int(total.get(f, 1)))
	var out: Array = []
	var fresh: Array = cands.filter(func(f): return not last.has(f))
	var a: String = fresh[0] if not fresh.is_empty() else cands[0]
	out.append(a)
	var rest: Array = cands.filter(func(f): return f != a)
	var b: String = rest[0]
	for f in rest:
		if int(share.call(f)) < int(share.call(b)):
			b = f
	out.append(b)
	out.append(rest.filter(func(f): return f != b)[0])
	var least: String = out[0]
	for f in out:
		if int(share.call(f)) < int(share.call(least)):
			least = f
	return out.map(func(f): return {"fam": f, "new": not last.is_empty() and not last.has(f), "few": f == least and not seen.is_empty()})


## 给玩家看的一类：名字、一句话、三件招牌的编号（data/run/fams.json）。
static func fam_info(fam: String) -> Dictionary:
	var row: Dictionary = RunData.cached_json("res://data/run/fams.json", {}).get(fam, {})
	return {"fam": fam, "name": RunWords.fam_name(fam), "text": str(row.get("text", "")), "show": row.get("show", [])}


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


## 给玩家的货池（商店、事件、路边战斗共用）：这一局开了的族里、这一天允许的难度档（RunLevels）以内的；
## 不够 MIN_POOL 件就从别的族补同档的；再不够才放宽一档。不出空店，也不至于三天都是同几件。
static func goods_pool(state: Dictionary) -> Array:
	var cap := RunLevels.max_level(state)
	var base: Array = ids(state).filter(func(i): return RunRules.shape_ok(state, i))
	while true:
		var pool: Array = base.filter(func(i): return RunLevels.level(str(i)) <= cap and (not RunLevels.solo_only(state) or RunLevels.solo(str(i))))
		if pool.size() < RunLevels.MIN_POOL:
			var extra: Array = RunData.items().keys().filter(func(i): return RunData.usable(str(i)) and not pool.has(i) \
				and RunRules.shape_ok(state, str(i)) and RunLevels.level(str(i)) <= cap and (not RunLevels.solo_only(state) or RunLevels.solo(str(i))))
			extra.sort()
			while pool.size() < RunLevels.MIN_POOL and not extra.is_empty():
				pool.append(extra.pop_at(RunRng.roll(state, "shop", extra.size())))
		if pool.size() >= RunLevels.MIN_POOL or cap >= 2:
			return pool if not pool.is_empty() else base
		cap += 1
	return base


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
static func roll_goods(state: Dictionary, n: int, only_fam: String = "", tr: Dictionary = {}) -> Array:
	var pool := goods_pool(state)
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
	# 店的特色：先从偏好的那一小撮里挑几件（只卖小件、大件、多卖某类），够不着就照常挑
	var pref: Array = RunTraits.prefer(tr, pool, n)
	var pref_left := int(pref[1])
	for k in n:
		var w: Array = weights.duplicate()
		if pref_left > 0:
			for j in pool.size():
				if not pref[0].has(pool[j]):
					w[j] = 0
			if w.all(func(x): return int(x) == 0):
				w = weights.duplicate()
				pref_left = 0
		if w.all(func(x): return int(x) == 0):
			break
		var i := RunRng.weighted(state, "shop", w)
		var id: String = pool[i]
		weights[i] = 0  # 一个摊上不重样
		pref_left -= 1
		if owned.has(id):
			twin_seen = true
		out.append({"id": id, "tier": roll_tier(state, "shop")})
	out = RunTraits.post(state, tr, out)
	var owned_fit: Array = owned.filter(func(i): return RunTraits.size_ok(tr, str(i)))
	return _teach_try(state, _pity(state, out, owned_fit, twin_seen), pool, tr)


## 第一局清早教新东西的那天，商店里至少有一件能马上试的（14 第 9 条、主人 12-26）：
## 教合成那天有一件和手里同名同级的；教「放进去」那天有一件能装下小物品的大件。
static func _teach_try(state: Dictionary, goods: Array, pool: Array, tr: Dictionary = {}) -> Array:
	if int(state.get("run_no", 1)) > 1 or goods.is_empty():
		return goods
	var day := int(state.get("day", 1))
	if day == int(RunRules.FIRST_RUN_DAY["merge"]):
		var mine: Array = (state["shelf"] + state["bag"]).filter(func(h): return int(h["tier"]) < 3 and RunTraits.size_ok(tr, str(h["id"])))
		if not mine.is_empty() and not goods.any(func(g): return mine.any(func(h): return str(h["id"]) == str(g["id"]) and int(h["tier"]) == int(g["tier"]))):
			var h: Dictionary = mine[0]
			goods[-1] = {"id": str(h["id"]), "tier": int(h["tier"])}
	elif day == int(RunRules.FIRST_RUN_DAY["nest"]):
		if not goods.any(func(g): return can_hold(str(g["id"]))):
			var hosts: Array = pool.filter(func(i): return can_hold(str(i)) and RunTraits.size_ok(tr, str(i)))
			if hosts.is_empty():
				hosts = RunData.items().keys().filter(func(i): return RunData.usable(str(i)) and can_hold(str(i)) and RunLevels.level(str(i)) <= 1 and RunTraits.size_ok(tr, str(i)))
				hosts.sort()
			if not hosts.is_empty():
				goods[-1] = {"id": str(hosts[RunRng.roll(state, "shop", hosts.size())]), "tier": int(goods[-1]["tier"])}
	return goods


## 这件能不能装下一件一格的小物品（拿入门的滚蛋试）。
static func can_hold(id: String) -> bool:
	if int(RunData.item(id).get("cells", 1)) < 2:
		return false
	var host := {"uid": 1, "id": id, "tier": 0, "cell": 1, "mouth": null, "bottom": null, "lining": "", "inner": null, "quest": "", "dents": [], "nights": 0, "beside": {}, "flaw_off": false}
	var inner := {"uid": 2, "id": "gundan", "tier": 0, "cell": 0, "mouth": null, "bottom": null, "lining": "", "inner": null, "quest": "", "dents": [], "nights": 0, "beside": {}, "flaw_off": false}
	return bool(SysOps.nest(host, inner)["ok"])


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
	var pool := goods_pool(state)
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
