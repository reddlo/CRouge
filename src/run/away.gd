class_name RunAway
## 契约四末尾的两个动词：away（物品离开几天再回来）、debt（欠债）。每天清早结一次。
## back 按 verbs.json 写成动词数组（money、tier_up、dent、gain_part），$x 和场面里的变量都指这件；
## 老存档里的字典写法照认。扣不起就不回来，归 to 那位，设「<to>.收了你的」。


## 这件离开架子 days 天，第 days+1 天清早回来，回来时做 back 里的事。to 是东西在谁那儿。
static func send(state: Dictionary, h: Dictionary, days: int, back: Variant, to: String = "", bind: Dictionary = {}) -> void:
	if h.is_empty():
		return
	var it := RunShelf.take(state, int(h["uid"]))
	var b := bind.duplicate()
	b["x"] = int(it["uid"])
	state["away"].append({"item": it, "back_day": int(state["day"]) + days + 1, "back": _norm_back(back), "to": to, "bind": b})
	state["notes"].append("%s left. It's back in %s." % [RunData.item(str(it["id"]))["name"], Plural.of(days, "day")])


## 老写法 {"money":-1,"tier_up":true,"dent":"沿","inner":"id"} 换成动词数组。
static func _norm_back(back: Variant) -> Array:
	if back is Array:
		return back.duplicate(true)
	var out: Array = []
	if back is Dictionary:
		if back.has("money"):
			out.append({"money": int(back["money"])})
		if back.has("tier_up"):
			out.append({"tier_up": "$x"})
		if back.has("dent"):
			out.append({"dent": {"who": "$x", "dent": str(back["dent"])}})
		if back.has("inner"):
			out.append({"inner": str(back["inner"])})
	return out


## 在外头（典当、代存）的那件，按 uid 找；不在外头返回空。
static func item(state: Dictionary, uid: int) -> Dictionary:
	for a in state.get("away", []):
		if int(a["item"].get("uid", 0)) == uid:
			return a["item"]
	return {}


static func borrow(state: Dictionary, money: int, repay: int, days: int) -> void:
	if state.get("debt") is Dictionary:
		return
	state["money"] = int(state["money"]) + money
	state["debt"] = {"repay": repay, "due": int(state["day"]) + days, "iou": 0}
	state["notes"].append("Borrowed %s. Pay back %d on the morning of day %d." % [Plural.of(money, "coin"), repay, int(state["day"]) + days])


## 每天清早：到期的东西回来，到期的债扣钱；扣不起，最外面那件肚里长出一张欠条，还清才没。
static func morning(state: Dictionary) -> void:
	var day := int(state["day"])
	var keep: Array = []
	var due: Array = []
	for a in state["away"]:
		if day >= int(a["back_day"]):
			due.append(a)
		else:
			keep.append(a)
	state["away"] = keep
	for a in due:
		_return(state, a)
	_debt(state, day)


## 提早取回（recall）：back 照做，扣钱照扣全额。
static func recall(state: Dictionary, uid: int) -> void:
	for i in state["away"].size():
		var a: Dictionary = state["away"][i]
		if int(a["item"].get("uid", 0)) == uid:
			state["away"].remove_at(i)
			_return(state, a)
			return


static func _return(state: Dictionary, a: Dictionary) -> void:
	var h: Dictionary = a["item"]
	h["cell"] = 0
	var back: Array = _norm_back(a.get("back", []))
	var name := str(RunData.item(str(h["id"]))["name"])
	var cost := 0
	for v in back:
		if v is Dictionary and v.has("money") and int(v["money"]) < 0:
			cost -= int(v["money"])
	var to := str(a.get("to", ""))
	if cost > 0 and int(state["money"]) < cost and to != "":
		_forfeit(state, a, name, cost)
		return
	var bind: Dictionary = a.get("bind", {"x": int(h["uid"])})
	_orphan_quest(state, h)
	_place_back(state, h, name)
	for v in back:
		if not v is Dictionary or v.is_empty():
			continue
		var k := str(v.keys()[0])
		if k == "inner":
			_put_inner(state, int(h["uid"]), str(v["inner"]))
		elif RunVerbs.BACK.has(k):
			RunVerbs.apply(state, v, bind)
		else:
			push_error("away 的 back 不认得：%s" % k)
	RunLater.fire(state, "returned:%d" % int(h["uid"]))


## 老存档：在外头时托付过了期、账已删，肚里却还装着——当过期算，肚子腾空（审查二 剧情 6）。
static func _orphan_quest(state: Dictionary, h: Dictionary) -> void:
	var q := str(h.get("quest", ""))
	if q == "" or q == "qiantiao_iou":
		return
	var uid := int(h["uid"])
	if state["quests"].any(func(r): return int(r["uid"]) == uid):
		return
	h["quest"] = ""
	h["expired"] = int(h.get("expired", 0)) + 1


## 扣不起：东西不回来，归 to 那位。
static func _forfeit(state: Dictionary, a: Dictionary, name: String, cost: int) -> void:
	var to := str(a["to"])
	state["flags"]["%s.收了你的" % to] = true
	var kept: Array = state.get("kept_by", [])
	kept.append({"to": to, "item": a["item"]})
	state["kept_by"] = kept
	state["notes"].append("%s wants %s in return for %s. You can't pay, so it keeps it." % [RunWords.who_show(to), Plural.of(cost, "coin"), name])


## 回来：先放回架上或背囊；都满就折钱，肚里套着的那件另外还你（审查二 骨架 8）。
static func _place_back(state: Dictionary, h: Dictionary, name: String) -> void:
	if RunShelf.place_new(state, h) == "":
		state["notes"].append("%s is back" % name)
		return
	var inner: Variant = h.get("inner")
	h["inner"] = null
	state["money"] = int(state["money"]) + RunEconomy.sell_value(h)
	state["notes"].append("%s is back, but there's no room. Sold it for %s." % [name, Plural.of(RunEconomy.sell_value(h), "coin")])
	if inner is Dictionary:
		var out: Dictionary = inner.duplicate(true)
		if int(out.get("uid", 0)) <= 0:
			out["uid"] = int(state.get("next_uid", 1))
			state["next_uid"] = int(out["uid"]) + 1
		RunSys.place_out(state, [out])


static func _put_inner(state: Dictionary, uid: int, id: String) -> void:
	var h := RunShelf.get_item(state, uid)
	if not h.is_empty() and RunScenesData.belly_kind(h) == "空":
		h["inner"] = {"id": id, "tier": 0}


static func _debt(state: Dictionary, day: int) -> void:
	var d: Variant = state.get("debt")
	if not d is Dictionary or day < int(d["due"]):
		return
	if day == int(d["due"]):
		RunLater.fire(state, "debt_due")
	var repay := int(d["repay"])
	if int(state["money"]) >= repay:
		state["money"] = int(state["money"]) - repay
		_clear(state)
		state["notes"].append("Paid back %s" % Plural.of(repay, "coin"))
		return
	if int(d.get("iou", 0)) == 0:
		var out := RunShelf.outermost(state)
		if not out.is_empty() and RunScenesData.belly_kind(out) == "空":
			out["quest"] = "qiantiao_iou"
			d["iou"] = int(out["uid"])
			state["flags"]["挨个儿.欠条长了"] = true
			state["notes"].append("Can't pay %s. An IOU is now inside %s." % [Plural.of(repay, "coin"), RunData.item(str(out["id"]))["name"]])
			RunLater.fire(state, "debt_grown")


## 当场还清（repay）：uid 为 0 是用钱还；否则这件整件抵账，归挨个儿，不扣钱。
static func repay(state: Dictionary, uid: int) -> void:
	var d: Variant = state.get("debt")
	if not d is Dictionary:
		return
	if uid > 0:
		var h := RunShelf.get_item(state, uid)
		if h.is_empty():
			return
		RunShelf.take(state, uid)
		_clear(state)
		state["notes"].append("Gave %s to clear the debt" % RunData.item(str(h["id"]))["name"])
		return
	var m := int(d["repay"])
	if int(state["money"]) < m:
		return
	state["money"] = int(state["money"]) - m
	state["spent"] = int(state.get("spent", 0)) + m
	state["spent_total"] = int(state.get("spent_total", 0)) + m
	_clear(state)
	state["notes"].append("Paid back %s" % Plural.of(m, "coin"))


static func _clear(state: Dictionary) -> void:
	var d: Dictionary = state["debt"]
	var h := RunShelf.get_item(state, int(d.get("iou", 0)))
	if not h.is_empty() and str(h.get("quest", "")) == "qiantiao_iou":
		h["quest"] = ""
	state["flags"].erase("挨个儿.欠条长了")
	state["debt"] = null
