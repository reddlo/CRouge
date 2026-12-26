class_name BotBrain
## 三种自动玩家怎么挑动作。只看画面数据（view），和人玩时看到的一样。
## random：能做的里随便挑；greedy：买每块钱最划算的、能合就合；spec：认准架上最多的那一族，只买它和同名件。


static func decide(bot: String, v: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var b: Dictionary = v["body"]
	match str(v["phase"]):
		"handle":
			return {"do": "choose", "i": 0}
		"map":
			return _map(bot, v, rng)
		"shop":
			return _shop(bot, v, rng)
		"event":
			if v["can"].has("next"):
				return {"do": "next"}
			var ok: Array = b["choices"].filter(func(c): return c["ok"])
			if ok.is_empty():
				return {"do": "choose", "i": 0}
			return {"do": "choose", "i": int((ok[rng.randi() % ok.size()] if bot == "random" else ok[0])["i"])}
		"pick":
			return {"do": "pick", "i": 0} if not b["options"].is_empty() else {"do": "leave"}
		"plank":
			return {"do": "pick", "i": rng.randi() % maxi(1, b["options"].size())}
		"wild":
			var tidy := _tidy(v)
			if not tidy.is_empty():
				return tidy
			return {"do": "fight"} if bot != "random" or rng.randf() < 0.75 else {"do": "leave"}
		"rack":
			var tidy2 := _tidy(v)
			if tidy2.is_empty() and bot != "random":
				tidy2 = _arrange(v)
			return tidy2 if not tidy2.is_empty() else {"do": "fight"}
		"battle", "result", "night":
			if str(v["phase"]) == "night":
				var tidy3 := _tidy(v)
				if not tidy3.is_empty():
					return tidy3
			return {"do": "next"}
		"end":
			if v["can"].has("pick") and not b["pick"].is_empty():
				return {"do": "pick", "i": 0}
			return {"do": "next"}
	return fallback(v)


## 出错时退一步：能走就走。
static func fallback(v: Dictionary) -> Dictionary:
	for d in ["leave", "next", "fight"]:
		if v["can"].has(d):
			return {"do": d}
	if v["can"].has("go"):
		return {"do": "go", "i": 0}
	if v["can"].has("choose"):
		return {"do": "choose", "i": v["body"].get("choices", [{"i": 0}]).size() - 1}
	if v["can"].has("pick"):
		return {"do": "pick", "i": 0}
	return {"do": "next"}


static func _map(bot: String, v: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var opts: Array = v["body"]["options"]
	if bot == "random":
		return {"do": "go", "i": rng.randi() % opts.size()}
	var money := int(v["top"]["money"])
	var best := 0
	var score := -999
	for o in opts:
		var sc := 0
		match str(o["kind"]):
			"摊子":
				sc = money * 2
			"小板":
				sc = 9 + int(v["top"]["day"])
			"事":
				sc = 6
		if sc > score:
			score = sc
			best = int(o["i"])
	return {"do": "go", "i": best}


static func _shop(bot: String, v: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var merge := _merge(v)
	if not merge.is_empty() and bot != "random":
		return merge
	var b: Dictionary = v["body"]
	var money := int(v["top"]["money"])
	var free := _free_cells(v)
	var cands: Array = []
	for i in b["goods"].size():
		var g: Dictionary = b["goods"][i]
		if g["sold"] or int(g["price"]) > money or not _fits(v, int(g["card"]["cells"]), free):
			continue
		cands.append(i)
	if bot == "hoard":
		# 囤钱：手里留着 keep 块不动，只花多出来的
		var keep := 4 + 2 * int(v["top"]["day"])
		cands = cands.filter(func(i): return money - int(b["goods"][i]["price"]) >= keep)
	if cands.is_empty():
		if bot == "spendall" and money >= int(b["reroll"]):
			return {"do": "reroll"}
		if bot != "random" and bot != "hoard" and money >= int(b["reroll"]) + 6 and int(v["top"]["day"]) >= 2:
			return {"do": "reroll"}
		return {"do": "leave"}
	if bot == "random":
		if rng.randf() < 0.2:
			return {"do": "leave"}
		return {"do": "buy", "i": cands[rng.randi() % cands.size()]}
	var fam := _main_fam(v)
	var best: int = cands[0]
	var best_sc := -1
	for i in cands:
		var c: Dictionary = b["goods"][i]["card"]
		var sc := (100 + 60 * int(c["tier"])) * 10 / maxi(1, int(b["goods"][i]["price"]))
		if bool(c["twin"]):
			sc += 40
		if bot == "spec":
			if str(c["fam"]) == fam:
				sc += 60
			elif not bool(c["twin"]):
				sc -= 30
		if sc > best_sc:
			best_sc = sc
			best = i
	if bot == "spec" and best_sc < 20 and money >= int(b["reroll"]) + 4:
		return {"do": "reroll"}
	return {"do": "buy", "i": best}


static func _merge(v: Dictionary) -> Dictionary:
	if not v["can"].has("merge"):
		return {}
	var all: Array = v["shelf"]["items"] + v["bag"]["items"]
	for a in all:
		if not bool(a["twin"]):
			continue
		for c in all:
			if int(c["uid"]) != int(a["uid"]) and str(c["id"]) == str(a["id"]) and int(c["tier"]) == int(a["tier"]) and not bool(c.get("dead", false)) and not bool(a.get("dead", false)):
				if str(c["belly"]["kind"]) == "空":
					return {"do": "merge", "a": int(a["uid"]), "b": int(c["uid"])}
	return {}


static func _main_fam(v: Dictionary) -> String:
	var n := {}
	for c in v["shelf"]["items"] + v["bag"]["items"]:
		n[c["fam"]] = int(n.get(c["fam"], 0)) + 1
	var best := ""
	for f in n:
		if best == "" or int(n[f]) > int(n[best]):
			best = f
	return best


static func _free_cells(v: Dictionary) -> Array:
	var cells := int(v["shelf"]["cells"])
	var free: Array = []
	for c in range(1, cells + 1):
		free.append(c)
	for it in v["shelf"]["items"]:
		for k in int(it["cells"]):
			free.erase(int(it["cell"]) + k)
	return free


static func _fits(v: Dictionary, size: int, free: Array) -> bool:
	if v["bag"]["items"].size() < int(v["bag"]["cells"]):
		return true
	for c in free:
		var ok := true
		for k in size:
			if not free.has(int(c) + k):
				ok = false
		if ok:
			return true
	return false


## 背囊里有东西而架上有位置，就挂上去；能合就合；背囊里有比架上同大小更好的，就换上去；背囊满了卖最便宜的。
static func _tidy(v: Dictionary) -> Dictionary:
	var m := _merge(v)
	if not m.is_empty():
		return m
	for c in v["bag"]["items"]:
		for o in v["shelf"]["items"]:
			if int(o["cells"]) == int(c["cells"]) and int(c["price"]) > int(o["price"]) and str(o["belly"]["kind"]) == "空":
				return {"do": "move", "uid": int(c["uid"]), "cell": int(o["cell"])}
	if v["bag"]["items"].size() >= int(v["bag"]["cells"]) and int(v["bag"]["cells"]) > 0 and v["can"].has("sell"):
		var cheap: Dictionary = v["bag"]["items"][0]
		for c in v["bag"]["items"]:
			if int(c["price"]) < int(cheap["price"]) and not bool(c["twin"]):
				cheap = c
		if str(cheap["belly"]["kind"]) != "托付":
			return {"do": "sell", "uid": int(cheap["uid"])}
	var free := _free_cells(v)
	for c in v["bag"]["items"]:
		for f in free:
			var ok := true
			for k in int(c["cells"]):
				if not free.has(int(f) + k):
					ok = false
			if ok:
				return {"do": "move", "uid": int(c["uid"]), "cell": int(f)}
	return {}


static func tally(row: Dictionary, v: Dictionary, action: Dictionary, s: Dictionary) -> void:
	match str(action["do"]):
		"buy":
			row["bought"] = int(row["bought"]) + 1
		"reroll":
			row["rerolls"] = int(row["rerolls"]) + 1
		"fight":
			if str(v["phase"]) == "wild":
				row["wilds"] = int(row["wilds"]) + 1
	if str(v["phase"]) == "result" and str(v["body"]["kind"]) == "wild" and int(v["body"]["winner"]) == 0:
		row["wild_wins"] = int(row["wild_wins"]) + 1
	row["money_max"] = maxi(int(row["money_max"]), int(s["money"]))


## 值钱的往外挂（外段臂长）：相邻两件里里侧那件每格更值钱，就对调。一次只挪一步。
static func _arrange(v: Dictionary) -> Dictionary:
	var items: Array = v["shelf"]["items"].duplicate()
	items.sort_custom(func(a, b): return int(a["cell"]) < int(b["cell"]))
	for k in range(items.size() - 1):
		var a: Dictionary = items[k]
		var b: Dictionary = items[k + 1]
		if int(a["cell"]) + int(a["cells"]) != int(b["cell"]):
			continue
		if _per_cell(a) > _per_cell(b) + 1:
			return {"do": "move", "uid": int(a["uid"]), "cell": int(b["cell"])}
	return {}


static func _per_cell(c: Dictionary) -> int:
	return int(c["price"]) * 10 / maxi(1, int(c["cells"]))
