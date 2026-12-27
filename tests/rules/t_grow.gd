## 1 格小件每升一级要摸得到（第五轮试玩「木蛋升级感觉不到」）：相邻两级至少有一个数涨两成。
## 按「什么时候 + 做什么 + 第几个」配对比 n；两级之间一个也配不上（整套效果换了）算多了新效果，不判。
## 封顶处照旧：快进到了自己容量的上限的那个数不算（再升也不会涨）。
## 木蛋这类每 3 秒一颗的单数小件，另外要求每级至少 +8 重。
extends RefCounted

const CatalogT := preload("res://src/rules/catalog.gd")
const MIN_PCT := 20
const SMALL_ADD := {"gundan": 8}


static func keyed(c) -> Dictionary:
	var out := {}
	for ab in c.abils:
		for x in ab.acts:
			var k := "%s|%s|%s" % [ab.on, x["a"], str(x.get("who", ""))]
			var i := 0
			while out.has("%s|%d" % [k, i]):
				i += 1
			var capped: bool = x["a"] == "pour" and c.cap > 0 and int(x.get("n", 0)) >= c.cap * CatalogT.POUR_MAX_PCT / 100
			out["%s|%d" % [k, i]] = 0 if capped else int(x.get("n", 0))
	return out


static func check(cat: RefCounted, id: String) -> Array:
	var bad: Array = []
	for t in range(3):
		var a := keyed(cat.get_c(id, t))
		var b := keyed(cat.get_c(id, t + 1))
		var best := -999
		var any := false
		for k in a:
			if b.has(k) and int(a[k]) > 0 and int(b[k]) > 0:
				any = true
				best = maxi(best, int(round(100.0 * float(b[k]) / float(a[k]))) - 100)
		if any and best < MIN_PCT:
			bad.append("%s %d→%d 级：最多涨 %d%%" % [cat.items[id]["name"], t + 1, t + 2, best])
		if SMALL_ADD.has(id):
			var n0: int = cat.get_c(id, t).abils[0].acts[0]["n"]
			var n1: int = cat.get_c(id, t + 1).abils[0].acts[0]["n"]
			if n1 - n0 < int(SMALL_ADD[id]):
				bad.append("%s %d→%d 级：只多 %d 重" % [cat.items[id]["name"], t + 1, t + 2, n1 - n0])
	return bad


## 全表：每升一级至少一个数变大；快进不比上一级少；一口快进合计不超过肚量九成（和 tools/proto lint 同一条）。
static func check_all(cat: RefCounted, id: String) -> Array:
	var bad: Array = []
	var name: String = cat.items[id]["name"]
	for t in range(4):
		var c = cat.get_c(id, t)
		for ab in c.abils:
			var poured := 0
			for x in ab.acts:
				if x["a"] == "pour":
					poured += int(x["n"]) * (3 if str(x.get("who", "")) == "outs3" else 1)
			if c.cap > 0 and poured > c.cap * CatalogT.POUR_MAX_PCT / 100:
				bad.append("%s %d 级：一口快进合计 %d 超过肚量九成" % [name, t + 1, poured])
		if t == 3:
			break
		var a := keyed(c)
		var b := keyed(cat.get_c(id, t + 1))
		var common := false
		var grew := false
		for k in a:
			if b.has(k) and int(a[k]) > 0:
				common = true
				grew = grew or int(b[k]) > int(a[k])
				if str(k).contains("|pour|") and int(b[k]) < int(a[k]):
					bad.append("%s %d→%d 级：快进变少 %d → %d" % [name, t + 1, t + 2, a[k], b[k]])
		if common and not grew:
			bad.append("%s %d→%d 级：一个数都没涨" % [name, t + 1, t + 2])
	return bad


static func run() -> bool:
	var cat: RefCounted = CatalogT.default_catalog()
	var bad: Array = []
	var n := 0
	for id in cat.items:
		var it: Dictionary = cat.items[id]
		if str(it.get("fam", "")) == "":
			continue
		bad.append_array(check_all(cat, id))
		if int(it.get("cells", 0)) != 1:
			continue
		n += 1
		bad.append_array(check(cat, id))
	for l in bad:
		print("    " + l)
	print("  1 格物品 %d 件，涨不到两成的 %d 处" % [n, bad.size()])
	return bad.is_empty()
