class_name RunGain
## 白得一件（gain_item）：从今天摊上的池子里抽，tier 为 today 取今天摊上的档。


static func gain(state: Dictionary, spec: Dictionary) -> void:
	var id := str(spec.get("id", ""))
	var tier := -1
	if str(spec.get("from", "")) == "old_handle":
		var past: Array = state.get("past", [])
		if not past.is_empty() and past[-1].get("swallowed") is Dictionary:
			var sw: Dictionary = past[-1]["swallowed"]
			id = str(sw.get("id", ""))
			tier = mini(int(sw.get("tier", 0)), RunPool.roll_tier(state, "event"))
	if id == "" or RunData.item(id).is_empty():
		var pool := RunPool.ids(state)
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
		state["notes"].append("没地方放%s，折成了 %d 块" % [RunData.item(id)["name"], RunEconomy.sell_value(h)])
	else:
		state["notes"].append("得了一件%s·%s" % [RunData.item(id)["name"], RunCards.TIER_NAMES[tier]])
