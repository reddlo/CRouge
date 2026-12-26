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
	return "没有空格"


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
		return "没有这件"
	var size := cells_of(h)
	if fits(state, cell, size, uid):
		_put_on_shelf(state, uid, cell)
		return ""
	var occ := occupancy(state, uid)
	var other := 0
	for k in size:
		var c := cell + k
		if c >= occ.size():
			return "架子没那么长"
		if int(occ[c]) != 0:
			if other != 0 and other != int(occ[c]):
				return "那儿挤着两件，挪不过去"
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
		return "对调放不下"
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
		return "没有这件"
	if f["where"] == "bag":
		return ""
	if not bag_free(state):
		return "背囊满了"
	var h := take(state, uid)
	h["cell"] = 0
	state["bag"].append(h)
	return ""


## 卖：拿到卖价。肚里有托付的不让卖（托付不是你的）。
static func sell(state: Dictionary, uid: int) -> String:
	var h := get_item(state, uid)
	if h.is_empty():
		return "没有这件"
	if str(h.get("quest", "")) != "":
		return "肚里有别人的托付"
	var got := RunEconomy.sell_value(h)
	state["money"] = int(state["money"]) + got
	take(state, uid)
	RunDay.on(state, {"k": "sell", "item": h, "price": RunEconomy.price(str(h["id"]), int(h["tier"])), "sell": got})
	return ""


## 同名同档两件合成高一档，留在 a 的位置。凹痕两件合起来挑，至多三道。
static func merge(state: Dictionary, a: int, b: int, keep_dents: Array) -> String:
	if a == b:
		return "要两件"
	var ha := get_item(state, a)
	var hb := get_item(state, b)
	if ha.is_empty() or hb.is_empty():
		return "没有这件"
	if str(ha["id"]) != str(hb["id"]) or int(ha["tier"]) != int(hb["tier"]):
		return "要同名同档"
	if int(ha["tier"]) >= 3:
		return "已经是沉档"
	if str(hb.get("quest", "")) != "" or hb.get("inner") is Dictionary:
		return "那件肚里占着"
	if not RunRules.unlocked(state, "merge"):
		return "第二天才能升档"
	var pool: Array = []
	for d in ha["dents"] + hb["dents"]:
		if not pool.has(d):
			pool.append(d)
	var dents: Array = []
	for d in (keep_dents if not keep_dents.is_empty() else pool):
		if pool.has(d) and dents.size() < RunDents.MAX_DENTS:
			dents.append(d)
	take(state, b)
	ha["tier"] = int(ha["tier"]) + 1
	ha["dents"] = dents
	if find(state, a)["where"] == "shelf" and not fits(state, int(ha["cell"]), cells_of(ha), a):
		return to_bag(state, a)
	return ""


## 把 uid 套进 into 的肚里：要更小的，肚要空着。
static func nest(state: Dictionary, uid: int, into: int, force: bool = false) -> String:
	var h := get_item(state, uid)
	var host := get_item(state, into)
	if h.is_empty() or host.is_empty() or uid == into:
		return "没有这件"
	if not force and not RunRules.unlocked(state, "nest"):
		return "第三天才能套"
	if cells_of(h) >= cells_of(host):
		return "要比它小的才套得进"
	if host.get("inner") is Dictionary or str(host.get("quest", "")) != "":
		return "肚里占着"
	if h.get("inner") is Dictionary or str(h.get("quest", "")) != "":
		return "这件自己肚里有东西"
	take(state, uid)
	host["inner"] = {"id": h["id"], "tier": int(h["tier"]), "uid": int(h["uid"]), "dents": h["dents"]}
	return ""


static func take_out(state: Dictionary, uid: int) -> String:
	var host := get_item(state, uid)
	if host.is_empty():
		return "没有这件"
	if not host.get("inner") is Dictionary:
		return "肚里没套东西"
	if bool(host.get("inner_locked", false)):
		return "口系死了，拿不出来"
	var inn: Dictionary = host["inner"]
	var h := new_item(state, str(inn["id"]), int(inn["tier"]))
	h["dents"] = inn.get("dents", [])
	var why := place_new(state, h)
	if why != "":
		state["next_uid"] = int(state["next_uid"]) - 1
		return why
	host["inner"] = null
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


static func add_dent(h: Dictionary, dent: String) -> bool:
	if h.is_empty() or h["dents"].size() >= RunDents.MAX_DENTS:
		return false
	h["dents"].append(dent)
	return true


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
