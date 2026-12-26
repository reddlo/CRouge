class_name RunAway
## 契约四末尾的两个动词：away（物品离开几天再回来）、debt（欠债）。每天清早结一次。


## 这件离开架子 days 天，第 days+1 天清早回来，回来时做 back 里的事。
static func send(state: Dictionary, h: Dictionary, days: int, back: Variant) -> void:
	if h.is_empty():
		return
	var it := RunShelf.take(state, int(h["uid"]))
	state["away"].append({"item": it, "back_day": int(state["day"]) + days + 1, "back": back if back is Dictionary else {}})
	state["notes"].append("%s离开了，%d 天后回来" % [RunData.item(str(it["id"]))["name"], days])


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
	state["notes"].append("借了 %d 块，第%s天早上还 %d" % [money, RunEvents.count_words(int(state["day"]) + days), repay])


## 每天清早：到期的东西回来，到期的债扣钱；扣不起，最外面那件肚里长出一张欠条，还清才没。
static func morning(state: Dictionary) -> void:
	var day := int(state["day"])
	var keep: Array = []
	for a in state["away"]:
		if day >= int(a["back_day"]):
			_return(state, a)
		else:
			keep.append(a)
	state["away"] = keep
	_debt(state, day)


static func _return(state: Dictionary, a: Dictionary) -> void:
	var h: Dictionary = a["item"]
	h["cell"] = 0
	var back: Dictionary = a["back"]
	if back.has("money"):
		state["money"] = maxi(0, int(state["money"]) + int(back["money"]))
	if back.has("tier_up"):
		h["tier"] = mini(3, int(h["tier"]) + 1)
	if back.has("dent"):
		var ds: Array = h.get("dents", [])
		if ds.size() < 3:
			ds.append(RunSys.dent_id(str(back["dent"])))
			h["dents"] = ds
	if back.has("inner") and RunScenesData.belly_kind(h) == "空":
		h["inner"] = {"id": str(back["inner"]), "tier": 0}
	var name := str(RunData.item(str(h["id"]))["name"])
	if RunShelf.place_new(state, h) != "":
		state["money"] = int(state["money"]) + RunEconomy.sell_value(h)
		state["notes"].append("%s回来了，可没地方放，折成了 %d 块" % [name, RunEconomy.sell_value(h)])
	else:
		state["notes"].append("%s回来了" % name)


static func _debt(state: Dictionary, day: int) -> void:
	var d: Variant = state.get("debt")
	if not d is Dictionary or day < int(d["due"]):
		return
	var repay := int(d["repay"])
	if int(state["money"]) >= repay:
		state["money"] = int(state["money"]) - repay
		_clear_iou(state, int(d.get("iou", 0)))
		state["debt"] = null
		state["notes"].append("还了 %d 块债" % repay)
		return
	if int(d.get("iou", 0)) == 0:
		var out := RunShelf.outermost(state)
		if not out.is_empty() and RunScenesData.belly_kind(out) == "空":
			out["quest"] = "qiantiao_iou"
			d["iou"] = int(out["uid"])
			state["notes"].append("还不起 %d 块，%s肚里长出一张欠条" % [repay, RunData.item(str(out["id"]))["name"]])


static func _clear_iou(state: Dictionary, uid: int) -> void:
	var h := RunShelf.get_item(state, uid)
	if not h.is_empty() and str(h.get("quest", "")) == "qiantiao_iou":
		h["quest"] = ""
