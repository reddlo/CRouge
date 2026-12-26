class_name RunVerbs
## 场面后果的动词（06 第 7.3 节 now）。写手只能用这张表；不认识的动词当场报错。

const KNOWN := ["money", "gain_item", "quest_in", "lose_item", "bench", "flag", "flag_ever", "nails",
	"dent", "high", "plank", "wild", "heal_quest", "fam5", "deliver"]


static func empty_bellies(state: Dictionary) -> Array:
	var out: Array = []
	for where in ["shelf", "bag"]:
		for h in state[where]:
			if not h.get("inner") is Dictionary and str(h.get("quest", "")) == "":
				out.append(int(h["uid"]))
	return out


static func _name(state: Dictionary, bind: Dictionary, key: String) -> String:
	var h := RunShelf.get_item(state, int(bind.get(key, 0)))
	return str(RunData.item(str(h.get("id", ""))).get("name", "")) if not h.is_empty() else "那件"


static func mark(state: Dictionary, v: Dictionary, bind: Dictionary) -> String:
	var k := str(v.keys()[0])
	var x: Variant = v[k]
	match k:
		"money":
			return "块 %s%d" % ["+" if int(x) > 0 else "−", absi(int(x))]
		"gain_item":
			return "架子 ← 一件%s" % ("%d格的" % int(x["size"]) if x is Dictionary and x.has("size") else "")
		"quest_in":
			return "挑一件·肚空着的 ← %s" % RunQuests.by_n(int(x)).get("name", "托付")
		"lose_item":
			return "%s·整件" % _name(state, bind, str(x))
		"bench":
			return "%s·今晚不挂" % _name(state, bind, str(x))
		"dent":
			return "%s·痕 ← %s" % [_name(state, bind, str(x["who"])), x["id"]]
		"high":
			return "高 %s%d 晚" % ["+" if int(x) > 0 else "−", absi(int(x))]
		"plank":
			return "铺一块板材"
		"wild":
			return "压一场"
		"deliver":
			var h := RunShelf.get_item(state, int(x))
			return "%s·肚 → %s" % [RunData.item(str(h.get("id", ""))).get("name", ""), RunQuests.by_id(str(h.get("quest", ""))).get("name", "")]
	return ""


static func apply(state: Dictionary, v: Dictionary, bind: Dictionary) -> void:
	var k := str(v.keys()[0])
	var x: Variant = v[k]
	if not KNOWN.has(k):
		push_error("场面动词不认识：%s" % k)
		return
	match k:
		"money":
			state["money"] = maxi(0, int(state["money"]) + int(x))
			if int(x) < 0:
				state["spent"] = int(state.get("spent", 0)) - int(x)
		"gain_item":
			_gain(state, x)
		"quest_in":
			state["now"]["after"].append({"do": "quest_in", "quest": int(x)})
		"lose_item":
			RunShelf.take(state, int(bind.get(str(x), 0)))
		"bench":
			var h := RunShelf.get_item(state, int(bind.get(str(x), 0)))
			if not h.is_empty():
				h["bench"] = true
		"flag":
			state["flags"][str(x)] = int(state["day"])
		"flag_ever":
			state["flags"][str(x)] = int(state["day"])
			state["meta_delta"]["flags"].append(str(x))
		"nails":
			state["nails"] = int(state.get("nails", 0)) + int(x)
		"dent":
			RunShelf.add_dent(RunShelf.get_item(state, int(bind.get(str(x["who"]), 0))), str(x["id"]))
		"high":
			state["high"] = maxi(0, int(state["high"]) + int(x))
		"plank":
			state["now"]["after"].append({"do": "plank"})
		"wild":
			state["now"]["after"].append({"do": "wild"})
		"heal_quest":
			for where in ["shelf", "bag"]:
				for h in state[where]:
					h["quest_dead"] = false
		"fam5":
			state["fam5"] = str(x)
		"deliver":
			deliver(state, int(x))


static func _gain(state: Dictionary, x: Variant) -> void:
	var spec: Dictionary = x if x is Dictionary else {}
	var id := str(spec.get("id", ""))
	if id == "":
		var pool := RunPool.ids(state)
		if spec.has("size"):
			pool = pool.filter(func(i): return int(RunData.item(i)["cells"]) == int(spec["size"]))
		if pool.is_empty():
			return
		id = RunRng.pick(state, "event", pool)
	var tier: int = RunPool.roll_tier(state, "event") if str(spec.get("tier", "today")) == "today" else int(spec["tier"])
	var h := RunShelf.new_item(state, id, tier)
	if RunShelf.place_new(state, h) != "":
		state["money"] = int(state["money"]) + RunEconomy.sell_value(h)
		state["notes"].append("没地方放%s，折成了 %d 块" % [RunData.item(id)["name"], RunEconomy.sell_value(h)])


## 把一件托付放进 uid 的肚里。
static func quest_in(state: Dictionary, uid: int, qn: int) -> String:
	var h := RunShelf.get_item(state, uid)
	if h.is_empty():
		return "没有这件"
	if h.get("inner") is Dictionary or str(h.get("quest", "")) != "":
		return "肚里占着"
	var q := RunQuests.by_n(qn)
	h["quest"] = str(q.get("id", "q%d" % qn))
	h["quest_nights"] = 0
	var days := int(q.get("days", 0))
	state["quests"].append({"id": h["quest"], "n": qn, "uid": uid, "since": int(state["day"]),
		"due": int(state["day"]) + days if days > 0 else 0})
	return ""


## 送到：托付拿出来，宿主留一道凹痕，拿一笔钱，收件人记一次帮。
static func deliver(state: Dictionary, uid: int) -> void:
	var h := RunShelf.get_item(state, uid)
	if h.is_empty() or str(h.get("quest", "")) == "":
		return
	var q := RunQuests.by_id(str(h["quest"]))
	RunShelf.add_dent(h, str(q.get("dent", "")))
	var pay := 3 + 2 * int(q.get("days", 2))
	state["money"] = int(state["money"]) + pay
	state["delivered"] = int(state.get("delivered", 0)) + 1
	var to := str(q.get("to", ""))
	if to != "":
		state["helps"][to] = int(state["helps"].get(to, 0)) + 1
		state["last_help"] = to
		state["given"].append({"to": to, "quest": h["quest"], "day": state["day"]})
	if int(q.get("n", 0)) == 1:
		state["nails"] = int(state.get("nails", 0)) + 4
	state["quests"] = state["quests"].filter(func(r): return int(r["uid"]) != uid)
	h["quest"] = ""
	state["notes"].append("%s送到了，%d 块，%s添了一道「%s」" % [q.get("name", ""), pay, RunData.item(str(h["id"]))["name"], q.get("dent", "")])
