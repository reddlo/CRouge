class_name RunShelf
## 架子和背囊上的事：摆、挪、收、卖、合、套、取。全部在调用方给的状态副本上改。
## 出错返回一句给玩家看的话，成功返回空串。

const SLOT_KEYS := ["uid", "id", "tier", "cell", "mouth", "bottom", "lining", "inner", "quest", "dents", "nights", "beside", "flaw_off"]


static func new_item(state: Dictionary, id: String, tier: int) -> Dictionary:
	var uid := int(state.get("next_uid", 1))
	state["next_uid"] = uid + 1
	return {"uid": uid, "id": id, "tier": tier, "cell": 0, "mouth": null, "bottom": null, "lining": "",
		"inner": null, "quest": "", "dents": [], "nights": 0, "beside": {}, "flaw_off": false}


static func cells_of(h: Dictionary) -> int:
	return int(RunData.item(str(h["id"])).get("cells", 1))


## 找一件：返回 {"where":"shelf|bag","i":下标}，找不到 where 为空。
static func find(state: Dictionary, uid: int) -> Dictionary:
	for where in ["shelf", "bag"]:
		var arr: Array = state[where]
		for i in arr.size():
			if int(arr[i]["uid"]) == uid:
				return {"where": where, "i": i}
	return {"where": "", "i": -1}


static func get_item(state: Dictionary, uid: int) -> Dictionary:
	var f := find(state, uid)
	if f["where"] == "":
		return {}
	return state[f["where"]][f["i"]]


## 第几格被谁占着：下标 1..cells，0 号不用。
static func occupancy(state: Dictionary, skip_uid: int = -1) -> Array:
	var n := RunRules.shelf_cells(state)
	var occ: Array = []
	occ.resize(n + 1)
	occ.fill(0)
	for h in state["shelf"]:
		if int(h["uid"]) == skip_uid:
			continue
		for k in cells_of(h):
			var c := int(h["cell"]) + k
			if c >= 1 and c <= n:
				occ[c] = int(h["uid"])
	return occ


static func fits(state: Dictionary, cell: int, size: int, skip_uid: int = -1) -> bool:
	var n := RunRules.shelf_cells(state)
	if cell < 1 or cell + size - 1 > n:
		return false
	var occ := occupancy(state, skip_uid)
	for k in size:
		if int(occ[cell + k]) != 0:
			return false
	return true


## 从最里一格往外找第一个放得下的位置，没有返回 0。
static func free_cell(state: Dictionary, size: int) -> int:
	for c in range(1, RunRules.shelf_cells(state) + 1):
		if fits(state, c, size):
			return c
	return 0


static func bag_free(state: Dictionary) -> bool:
	return state["bag"].size() < RunRules.bag_cells(state)


static func free_cells_total(state: Dictionary) -> int:
	var occ := occupancy(state)
	var n := 0
	for c in range(1, occ.size()):
		if int(occ[c]) == 0:
			n += 1
	return n + RunRules.bag_cells(state) - state["bag"].size()


## 新得的一件：先上架，挂不下进背囊，背囊也满就失败。
static func place_new(state: Dictionary, h: Dictionary) -> String:
	var c := free_cell(state, cells_of(h))
	if c > 0:
		h["cell"] = c
		state["shelf"].append(h)
		return ""
	if bag_free(state):
		h["cell"] = 0
		state["bag"].append(h)
		return ""
	return "No free slot"


static func take(state: Dictionary, uid: int) -> Dictionary:
	var f := find(state, uid)
	if f["where"] == "":
		return {}
	var h: Dictionary = state[f["where"]][f["i"]]
	state[f["where"]].remove_at(f["i"])
	return h


## 挪到架上第 cell 格。目标被一件占着、而且对调放得下，就对调。
static func move(state: Dictionary, uid: int, cell: int) -> String:
	var h := get_item(state, uid)
	if h.is_empty():
		return RunSys.NO_ITEM
	var size := cells_of(h)
	if fits(state, cell, size, uid):
		_put_on_shelf(state, uid, cell)
		return ""
	var occ := occupancy(state, uid)
	var other := 0
	for k in size:
		var c := cell + k
		if c >= occ.size():
			return "The shelf isn't that long"
		if int(occ[c]) != 0:
			if other != 0 and other != int(occ[c]):
				return "Two items are in the way"
			other = int(occ[c])
	return _swap(state, uid, cell, other)


static func _swap(state: Dictionary, uid: int, cell: int, other: int) -> String:
	var h := get_item(state, uid)
	var o := get_item(state, other)
	var from_bag: bool = find(state, uid)["where"] == "bag"
	var h_cell := int(h["cell"])
	var o_cell := int(o["cell"])
	if not from_bag and _adjacent(h, o):
		# 挨着的两件：在它俩占的那一段里对调先后
		var start := mini(h_cell, o_cell)
		if h_cell < o_cell:
			o["cell"] = start
			h["cell"] = start + cells_of(o)
		else:
			h["cell"] = start
			o["cell"] = start + cells_of(h)
		sort_shelf(state)
		return ""
	o["cell"] = -100  # 先把它挪开量一量
	var ok := fits(state, cell, cells_of(h), uid)
	if ok and not from_bag:
		h["cell"] = cell
		ok = fits(state, h_cell, cells_of(o), other)
		h["cell"] = h_cell
	o["cell"] = o_cell
	if not ok:
		return "They can't swap places"
	if from_bag:
		var oo := take(state, other)
		oo["cell"] = 0
		state["bag"].append(oo)
		_put_on_shelf(state, uid, cell)
		return ""
	h["cell"] = cell
	o["cell"] = h_cell
	sort_shelf(state)
	return ""


static func _adjacent(a: Dictionary, b: Dictionary) -> bool:
	return int(a["cell"]) + cells_of(a) == int(b["cell"]) or int(b["cell"]) + cells_of(b) == int(a["cell"])


static func _put_on_shelf(state: Dictionary, uid: int, cell: int) -> void:
	var f := find(state, uid)
	var h: Dictionary = state[f["where"]][f["i"]]
	if f["where"] == "bag":
		state["bag"].remove_at(f["i"])
		state["shelf"].append(h)
	h["cell"] = cell
	sort_shelf(state)


static func sort_shelf(state: Dictionary) -> void:
	var arr: Array = state["shelf"]
	arr.sort_custom(func(a, b): return int(a["cell"]) < int(b["cell"]))


static func to_bag(state: Dictionary, uid: int) -> String:
	var f := find(state, uid)
	if f["where"] == "":
		return RunSys.NO_ITEM
	if f["where"] == "bag":
		return ""
	if not bag_free(state):
		return "Your bag is full"
	var h := take(state, uid)
	h["cell"] = 0
	state["bag"].append(h)
	return ""


## 卖：拿到卖价。肚里有托付的不让卖（托付不是你的）。
static func sell(state: Dictionary, uid: int) -> String:
	var h := get_item(state, uid)
	if h.is_empty():
		return RunSys.NO_ITEM
	if str(h.get("quest", "")) != "":
		return "It holds a delivery"
	var lock := RunSys.item_lock(state, uid)  # 借来的、挂着托付的不许卖
	if lock != "":
		return lock
	var got := RunTraits.sell_bonus(state, h, RunEconomy.sell_value(h))  # 当铺多给 1 金币，不许买了立刻卖能赚
	state["money"] = int(state["money"]) + got
	take(state, uid)
	state["notes"].append("Sold %s for %s" % [RunData.item(str(h["id"])).get("name", ""), Plural.of(got, "coin")])  # top.news 的 now
	if h.get("inner") is Dictionary:
		# 肚里套着的那件还你，和拆件、换件一致；先拿走外面那件再放，总有空位（审查二 骨架 8）
		var out: Dictionary = h["inner"].duplicate(true)
		h["inner"] = null
		if int(out.get("uid", 0)) <= 0:
			out["uid"] = int(state.get("next_uid", 1))
			state["next_uid"] = int(out["uid"]) + 1
		var nm := str(RunData.item(str(out.get("id", ""))).get("name", ""))
		if place_new(state, out) != "":
			var pay := RunEconomy.sell_value(out)
			state["money"] = int(state["money"]) + pay
			state["notes"].append("No room for %s from inside. Sold it for %s." % [nm, Plural.of(pay, "coin")])
		else:
			state["notes"].append("You get back %s from inside" % nm)
	RunDay.on(state, {"k": "sell", "item": h, "price": RunEconomy.price(str(h["id"]), int(h["tier"])), "sell": got})
	return ""


## 同名同档的另一件（给卡片的 twin 和自动问合并用）。
static func twin_of(state: Dictionary, h: Dictionary) -> int:
	for where in ["shelf", "bag"]:
		for o in state[where]:
			if int(o["uid"]) != int(h["uid"]) and str(o["id"]) == str(h["id"]) and int(o["tier"]) == int(h["tier"]) and int(h["tier"]) < 3:
				return int(o["uid"])
	return 0


static func outermost(state: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	for h in state["shelf"]:
		if best.is_empty() or int(h["cell"]) > int(best["cell"]):
			best = h
	return best


## 架子格数变了以后（天数增加或提法），超出的挪进背囊。
static func refit(state: Dictionary) -> void:
	var n := RunRules.shelf_cells(state)
	for h in state["shelf"].duplicate():
		if int(h["cell"]) + cells_of(h) - 1 > n:
			if to_bag(state, int(h["uid"])) != "":
				pass


## 挂在近、中、梢哪段（按正中那格算）。不在架上是空串。
static func seg_name(state: Dictionary, h: Dictionary) -> String:
	if int(h.get("cell", 0)) < 1:
		return ""
	var mid := int(h["cell"]) + (cells_of(h) - 1) / 2
	var per := int(RunData.rules()["cells_per_seg"])
	return ["近", "中", "梢"][clampi((mid - 1) / per, 0, 2)]


## 一次摆好整副架子：order 里的物品从 start 格起依次往外挨着挂，别的架上物品收进背囊。
## {"do":"arrange","order":[uid…],"start":1}；start 省略时让最外那件挂在最外格（外段臂长）。
static func arrange(state: Dictionary, order: Array, start: int = 0) -> String:
	var n := RunRules.shelf_cells(state)
	var total := 0
	var seen := {}
	for u in order:
		var h := get_item(state, int(u))
		if h.is_empty() or seen.has(int(u)):
			return RunSys.NO_ITEM
		seen[int(u)] = true
		total += cells_of(h)
	if total > n:
		return "It won't fit on the shelf"
	var off: Array = state["shelf"].filter(func(h): return not seen.has(int(h["uid"])))
	if state["bag"].size() + off.size() - _from_bag(state, order) > RunRules.bag_cells(state):
		return "Your bag can't hold what comes off"
	if start <= 0:
		start = n - total + 1
	if start < 1 or start + total - 1 > n:
		return "It won't fit on the shelf"
	for h in off:
		take(state, int(h["uid"]))
		h["cell"] = 0
		state["bag"].append(h)
	var cell := start
	for u in order:
		var h := take(state, int(u))
		h["cell"] = cell
		state["shelf"].append(h)
		cell += cells_of(h)
	sort_shelf(state)
	return ""


static func _from_bag(state: Dictionary, order: Array) -> int:
	var k := 0
	for u in order:
		if find(state, int(u))["where"] == "bag":
			k += 1
	return k
