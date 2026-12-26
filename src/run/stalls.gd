class_name RunStalls
## 场面改过的摊子（stall 动词）：price 每件 ±v、first_off 头一件便宜 v、free_reroll v 次重看不要钱、
## no_heavy 不卖沉档、reserve_same_name 回回留一件你架上有的同名件、half_size1 一格的半价、goods 摊上件数 ±v。


static func _mods(state: Dictionary, keeper: String, mod: String) -> Array:
	var day := int(state["day"])
	return state.get("stalls", []).filter(func(m): return str(m["who"]) == keeper and str(m["mod"]) == mod and int(m["until"]) >= day)


static func mod_v(state: Dictionary, keeper: String, mod: String) -> int:
	var n := 0
	for m in _mods(state, keeper, mod):
		n += int(m["v"])
	return n


static func has(state: Dictionary, keeper: String, mod: String) -> bool:
	return not _mods(state, keeper, mod).is_empty()


static func price(state: Dictionary, keeper: String, id: String, tier: int) -> int:
	var p := RunEconomy.price(id, tier) + mod_v(state, keeper, "price")
	if has(state, keeper, "half_size1") and int(RunData.item(id)["cells"]) == 1:
		p = p / 2
	return maxi(1, p)


static func filter_goods(state: Dictionary, keeper: String, goods: Array) -> Array:
	var out: Array = goods
	if has(state, keeper, "no_heavy"):
		out = out.map(func(g): return {"id": g["id"], "tier": mini(2, int(g["tier"]))})
	if has(state, keeper, "reserve_same_name"):
		var owned := RunPool.owned_names(state)
		if not owned.is_empty() and not out.any(func(g): return owned.has(str(g["id"]))):
			var id: String = owned[0]
			var tier := 0
			for h in state["shelf"] + state["bag"]:
				if str(h["id"]) == id:
					tier = int(h["tier"])
			out[out.size() - 1] = {"id": id, "tier": tier}
	return out


static func first_off(state: Dictionary, keeper: String, goods: Array) -> void:
	var off := mod_v(state, keeper, "first_off")
	if off > 0 and not goods.is_empty():
		goods[0]["price"] = maxi(1, int(goods[0]["price"]) - off)
		for m in _mods(state, keeper, "first_off"):
			m["until"] = -1  # 只管下一个摊子
