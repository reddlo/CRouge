class_name RunPeddler
## 路过的货郎（14 第四节）：这天一次摊都没进的，傍晚前有一位背着货路过。三件，按当天的价和档，不能重看。
## 随机走单独的 peddler 流：抽货时把 shop 流的计数借过来用完再还，不动摊子的次序；旧存档没有这条流从 0 起。

const N := 3


static func due(s: Dictionary) -> bool:
	var day := int(s["day"])
	return day >= 1 and int(s.get("shop_day", 0)) != day and int(s.get("peddler_day", 0)) != day


static func enter(s: Dictionary) -> void:
	var day := int(s["day"])
	s["peddler_day"] = day
	var keepers: Array = RunPeople.stall_keepers(s)
	var keeper: String = RunRng.pick(s, "peddler", keepers) if not keepers.is_empty() else "浅浅"
	var rng: Dictionary = s["rng"]
	var shop_k := int(rng.get("shop", 0))
	var pity := int(s.get("pity", 0))
	rng["shop"] = int(rng.get("peddler", 0))
	var rolled: Array = RunPool.roll_goods(s, N)
	rng["peddler"] = int(rng["shop"])
	rng["shop"] = shop_k
	s["pity"] = pity
	var goods: Array = []
	for g in rolled:
		goods.append({"id": g["id"], "tier": int(g["tier"]), "sold": false, "price": RunStalls.price(s, keeper, str(g["id"]), int(g["tier"]))})
	s["phase"] = "shop"
	s["now"] = {"kind": "shop", "keeper": keeper, "peddler": true, "rerolls": 0, "free_rerolls": 0, "goods": goods, "after": [],
		"line": "%s is passing by with a sack. Three things. No rerolls." % RunWords.who_show(keeper)}
