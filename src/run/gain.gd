class_name RunGain
## 白得一件（gain_item）：从今天摊上的池子里抽，tier 为 today 取今天摊上的档。


static func gain(state: Dictionary, spec: Dictionary) -> void:
	if _redeem(state, str(spec.get("from", ""))):
		return
	var id := str(spec.get("id", ""))
	var tier := -1
	if str(spec.get("from", "")) == "old_handle":
		var past: Array = state.get("past", [])
		if not past.is_empty() and past[-1].get("swallowed") is Dictionary:
			var sw: Dictionary = past[-1]["swallowed"]
			id = str(sw.get("id", ""))
			tier = mini(int(sw.get("tier", 0)), RunPool.roll_tier(state, "event"))
	if id == "" or RunData.item(id).is_empty():
		var pool := RunPool.goods_pool(state)
		if spec.has("size"):
			pool = pool.filter(func(i): return int(RunData.item(i)["cells"]) == int(spec["size"]))
		if spec.has("fam"):
			var f: Array = pool.filter(func(i): return str(RunData.item(i).get("fam", "")) == str(spec["fam"]))
			pool = f if not f.is_empty() else pool
		if pool.is_empty():
			return
		id = RunRng.pick(state, "event", pool)
	if tier < 0:
		var t: Variant = spec.get("tier", "today")
		tier = RunPool.roll_tier(state, "event") if str(t) == "today" else int(t)
	var h := RunShelf.new_item(state, id, tier)
	if bool(spec.get("tonight_only", false)):
		h["tonight_only"] = true
	if RunShelf.place_new(state, h) != "":
		state["money"] = int(state["money"]) + RunEconomy.sell_value(h)
		state["notes"].append("No room for %s. Sold it for %s." % [RunData.item(id)["name"], Plural.of(RunEconomy.sell_value(h), "coin")])
	else:
		state["notes"].append("Got a level %d %s%s" % [tier + 1, RunData.item(id)["name"], ", for tonight only" if bool(h.get("tonight_only", false)) else ""])


## from 是扣着你东西的那位（state.kept_by）：赎回来的就是那一件原样，不另抽。
static func _redeem(state: Dictionary, who: String) -> bool:
	if who == "":
		return false
	var kept: Array = state.get("kept_by", [])
	for k in kept.size():
		if str(kept[k].get("to", "")) == who:
			var h: Dictionary = kept[k]["item"].duplicate(true)
			kept.remove_at(k)
			state["kept_by"] = kept
			var name := str(RunData.item(str(h["id"])).get("name", ""))
			if RunShelf.place_new(state, h) != "":
				state["money"] = int(state["money"]) + RunEconomy.sell_value(h)
				state["notes"].append("Bought back %s, but there's no room. Sold it for %s." % [name, Plural.of(RunEconomy.sell_value(h), "coin")])
			else:
				state["notes"].append("Bought back %s" % name)
			return true
	return false
