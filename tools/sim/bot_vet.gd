## BotVet「老手」（19-playtest5 第二节）：第 2 天起认准一族，只买这一族（主族或副族是它）里能连起来的，
## 每晚照今晚的对手当场换位置（BotSmart 的摆法）。smart.gd 用 --bot vet_<族>，比如 vet_滚；
## 滚族另有一套「滚球连锁」优先买：木蛋、滚桶、门把手、圆底锅、辘轳，木板挑定型板。
extends RefCounted

const CHAIN := {"滚": ["gundan", "guntong", "menzhou", "yuandiguo", "lulu"]}
const CHAIN_PLANK := {"滚": "caoban"}


static func decide(fam: String, v: Dictionary, s: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	match str(v["phase"]):
		"shop":
			return _shop(fam, v, s, rng)
		"plank":
			var p := _plank(fam, v)
			if not p.is_empty():
				return p
	return BotSmart.decide(v, s, rng)


static func _mine(fam: String, id: String) -> bool:
	var it: Dictionary = RunData.item(id)
	return str(it.get("fam", "")) == fam or str(it.get("fam2", "")) == fam


static func _shop(fam: String, v: Dictionary, s: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var merge := BotSmart.safe_merge(v, s)
	if not merge.is_empty():
		return merge
	var day := int(s["day"])
	var foe := BotSmart._foe(s)
	var base := BotSmart._best_with(s, foe, rng)
	var goods: Array = v["body"]["goods"]
	var best := -9999999
	var best_i := -1
	var chain: Array = CHAIN.get(fam, [])
	for i in goods.size():
		var g: Dictionary = goods[i]
		if bool(g["sold"]) or not bool(g.get("ok", true)):
			continue
		var id := str(g["card"]["id"])
		if day >= 2 and not _mine(fam, id):
			continue
		var r := RunFlow.act(s, {"do": "buy", "i": i})
		if not r["ok"]:
			continue
		var sc := BotSmart._best_with(r["state"], foe, rng) - base
		if chain.has(id):
			sc += 3000                                  # 连锁件先买
		for h in s["shelf"] + s["bag"]:
			if str(h["id"]) == id and int(h["tier"]) == int(g["card"]["tier"]):
				sc += 1500                              # 能合档
				break
		if sc > best:
			best = sc
			best_i = i
	if best_i >= 0 and (best > 0 or day == 1):
		return {"do": "buy", "i": best_i}
	return {"do": "leave"}


static func _plank(fam: String, v: Dictionary) -> Dictionary:
	var want := str(CHAIN_PLANK.get(fam, ""))
	if want == "":
		return {}
	var b: Dictionary = v["body"]
	var list: Array = b["spare"] if not b["spare"].is_empty() else b["options"]
	var key := "spare" if not b["spare"].is_empty() else "i"
	for c in list:
		if str(c.get("id", "")) == want:
			var free: Array = c["segs"].filter(func(x): return str(c["seg_why"][str(x)]) == "")
			if not free.is_empty():
				return {"do": "lay", key: int(c["i"]), "seg": int(free[0])}
	return {}
