class_name RunTraits
## 每家店一条看得见的特色（data/run/stall_traits.json，统筹 12-27）。出货、标价、刷新、出售时照做。
## 头几天只给简单物品、教学日保底、同名保底、不出空店优先；池子不够就尽量满足，不硬凑。

const PATH := "res://data/run/stall_traits.json"
const FAM_SHARE := 3          # 「今天多卖某类」：五件里至少三件
const FAM_MIN_POOL := 5       # 当天能出的货里这类不足 5 件的不许抽（第一局头两天 solo 判严后快进只剩 1 件）


static func row(who: String) -> Dictionary:
	var d: Variant = RunData.cached_json(PATH, {})
	return d.get("traits", {}).get(who, {}) if d is Dictionary else {}


## 这家今天的特色：{kind, text, fam}；还没到 from_day、或做不到（掂掂当天已到顶）时是空字典（当普通店）。
static func of(state: Dictionary, who: String, fam: String = "") -> Dictionary:
	var r := row(who)
	if r.is_empty() or int(state.get("day", 1)) < int(r.get("from_day", 1)):
		return {}
	var kind := str(r.get("kind", ""))
	if kind == "twins" and not RunRules.unlocked(state, "merge"):
		return {}
	if (kind == "twins" or kind == "match") and bool(RunSys.opts(state).get("no_merge", false)):
		return {}  # 起始能力「两头钩」不能合成：夹板、木盒不出这句
	if kind == "better" and top_tier(state) >= 3:
		return {}
	if kind == "fam" and fam == "":
		return {}
	var text := str(r.get("text", "")).replace("{fam}", RunWords.fam_name(fam))
	if kind == "dao":
		# 第五轮 9：配件店只写已经放开的几样（衬第一局第五天，换配件和拆第二局，去缺陷第三局）；一样都没开就当普通店
		var bits: Array = []
		if RunRules.unlocked(state, "lining") or RunRules.unlocked(state, "swap"):
			bits.append("Sells parts")
		if RunRules.unlocked(state, "swap"):
			bits.append("changes items")
		if RunRules.unlocked(state, "flaw"):
			bits.append("fixes flaws")
		if bits.is_empty():
			return {}
		text = ", ".join(bits)
		text = text.substr(0, 1).to_upper() + text.substr(1) + "."
	return {"kind": kind, "text": text, "fam": fam}


## 今天商店里最高能出到几级（tier_odds 那一行有份额的最高一档）。
static func top_tier(state: Dictionary) -> int:
	var odds: Array = RunEconomy.e("tier_odds")
	var r: Array = odds[clampi(int(state.get("day", 1)) - 1, 0, odds.size() - 1)]
	var top := 0
	for i in r.size():
		if int(r[i]) > 0:
			top = i
	return top


## 「今天多卖某类」：从这一局已开的类里抽一类，同一个路口已经抽过的不再抽。
static func pick_fam(state: Dictionary, used: Array) -> String:
	var open: Array = state.get("fams", []).duplicate()
	if str(state.get("fam5", "")) != "":
		open.append(state["fam5"])
	var rng_was: Variant = state.get("rng", {}).duplicate()
	var pool := RunPool.goods_pool(state)  # 池子不够时会补几件、动 shop 流；这里只是数一数，用完还原
	state["rng"] = rng_was
	open = open.filter(func(f): return fam_count(pool, str(f)) >= FAM_MIN_POOL)
	var left: Array = open.filter(func(f): return not used.has("fam:" + str(f)))
	if left.is_empty():
		left = open
	if left.is_empty():
		return ""
	var f: String = RunRng.pick(state, "map", left)
	used.append("fam:" + f)
	return f


static func fam_count(pool: Array, f: String) -> int:
	return pool.filter(func(i): var it := RunData.item(str(i)); return str(it.get("fam", "")) == f or str(it.get("fam2", "")) == f).size()


## 选货时先从哪一小撮里挑、挑几件：[子池, 件数]。没有偏好返回 [[], 0]。
static func prefer(tr: Dictionary, pool: Array, n: int) -> Array:
	match str(tr.get("kind", "")):
		"small":
			return [pool.filter(func(i): return int(RunData.item(str(i))["cells"]) == 1), n]
		"big":
			return [pool.filter(func(i): return int(RunData.item(str(i))["cells"]) >= 2), n]
		"fam":
			var f := str(tr.get("fam", ""))
			return [pool.filter(func(i): return str(RunData.item(str(i)).get("fam", "")) == f or str(RunData.item(str(i)).get("fam2", "")) == f), mini(FAM_SHARE, n)]
	return [[], 0]


## 选完以后再改：两件一样、一件和手里一样、一件高一级、一件半价。尽量不动最后一件（同名保底和教学日保底换最后一件）。
static func post(state: Dictionary, tr: Dictionary, goods: Array) -> Array:
	if goods.is_empty():
		return goods
	var keep_last := goods.size() >= 2
	var span := goods.size() - 1 if keep_last else goods.size()
	match str(tr.get("kind", "")):
		"twins":
			if goods.size() >= 2:
				# 成对的那件最高 3 级（4 级的两件合不了）
				var t := mini(int(goods[0]["tier"]), 2)
				goods[0]["tier"] = t
				goods[1] = {"id": str(goods[0]["id"]), "tier": t}
		"match":
			var mine: Array = (state["shelf"] + state["bag"]).filter(func(h): return int(h["tier"]) < 3)
			if not mine.is_empty() and not goods.any(func(g): return mine.any(func(h): return str(h["id"]) == str(g["id"]) and int(h["tier"]) == int(g["tier"]))):
				var h: Dictionary = mine[RunRng.roll(state, "shop", mine.size())]
				goods[0] = {"id": str(h["id"]), "tier": int(h["tier"])}
		"better":
			var i := RunRng.roll(state, "shop", maxi(1, span))
			goods[i]["tier"] = mini(3, top_tier(state) + 1)
			goods[i]["better"] = true
		"half":
			goods[RunRng.roll(state, "shop", maxi(1, span))]["half"] = true
	return goods


## 「只卖小件」「只卖大件」的店：这件尺寸合不合（同名保底、教学保底也只从合的里挑，挑不出就不保底）。
static func size_ok(tr: Dictionary, id: String) -> bool:
	var cells := int(RunData.item(id).get("cells", 1))
	match str(tr.get("kind", "")):
		"small":
			return cells == 1
		"big":
			return cells >= 2
	return true


## 标价：半价向上取整；浅浅每件便宜 1 金币，最低 1。
static func price(tr: Dictionary, g: Dictionary, p: int) -> int:
	if bool(g.get("half", false)):
		p = (p + 1) / 2
	if str(tr.get("kind", "")) == "cheap":
		p = maxi(1, p - 1)
	return p


## 在当铺卖东西多得 1 金币；不许买了立刻卖能赚：最多卖到这件的正常价减 1。
static func sell_bonus(state: Dictionary, h: Dictionary, got: int) -> int:
	if str(state.get("phase", "")) != "shop" or str(state.get("now", {}).get("trait", {}).get("kind", "")) != "pawn":
		return got
	var cap := RunEconomy.price(str(h["id"]), int(h.get("tier", 0))) - 1
	return maxi(got, mini(got + 1, cap))


static func no_reroll(state: Dictionary) -> bool:
	return str(state.get("now", {}).get("trait", {}).get("kind", "")) == "cheap"
