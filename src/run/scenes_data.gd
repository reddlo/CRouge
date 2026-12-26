class_name RunScenesData
## 场面数据：先读剧情线的 data/story/，没有就读 data/run/scenes/（06 第 8 节那十二段转写的）。
## 管读、校验、挑得出哪段、绑变量。

const STORY_DIR := "res://data/story/"
const FALLBACK_DIR := "res://data/run/scenes/"


static func load_scenes() -> Array:
	var out := _read_dir(STORY_DIR)
	if out.is_empty():
		out = _read_dir(FALLBACK_DIR)
	return out


static func _read_dir(path: String) -> Array:
	var out: Array = []
	var dir := DirAccess.open(path)
	if dir == null:
		return out
	var names := Array(dir.get_files())
	names.sort()
	for f in names:
		if not str(f).ends_with(".json"):
			continue
		var d: Variant = RunData.read_json(path + str(f), {})
		if d is Dictionary and d.has("id") and d.has("choices"):
			out.append(d)
		elif d is Dictionary and d.has("scenes"):
			for s in d["scenes"]:
				out.append(s)
	return out


## 这一刻挑得出的场面（不含绑变量失败的）。
static func eligible(state: Dictionary) -> Array:
	var out: Array = []
	for sc in RunData.get_all()["scenes"]:
		if _ok(state, sc) and not bind(state, sc).has("_fail"):
			out.append(sc)
	return out


static func _ok(state: Dictionary, sc: Dictionary) -> bool:
	var id := str(sc["id"])
	if state["seen"].has(id):
		return false
	if str(sc.get("kind", "")) == "once_ever" and state.get("seen_ever", []).has(id):
		return false
	var w: Dictionary = sc.get("when", {})
	var days: Array = w.get("day", [1, 8])
	var day := int(state["day"])
	if day < int(days[0]) or day > int(days[-1]):
		return false
	for f in w.get("flags_all", []):
		if not state["flags"].has(f):
			return false
	for f in w.get("flags_none", []):
		if state["flags"].has(f):
			return false
	var cast: Array = sc.get("cast", [])
	if not cast.is_empty():
		var lead := str(cast[0])
		if lead == "旧提手":
			if state.get("past", []).is_empty():
				return false
		elif not state.get("cast", []).has(lead):
			return false
	for cond in w.get("shelf", []):
		if not _shelf_ok(state, cond):
			return false
	return true


static func _shelf_ok(state: Dictionary, cond: Dictionary) -> bool:
	var count: Dictionary = cond.get("count", {})
	var n := 0
	if count.has("free_cell"):
		n = RunShelf.free_cells_total(state)
	else:
		for h in state["shelf"]:
			if _match(h, count):
				n += 1
	var v := int(cond.get("value", 0))
	match str(cond.get("op", ">=")):
		"==":
			return n == v
		">=":
			return n >= v
		"<=":
			return n <= v
		">":
			return n > v
		"<":
			return n < v
	return false


static func _match(h: Dictionary, count: Dictionary) -> bool:
	var cells := RunShelf.cells_of(h)
	for k in count:
		match str(k):
			"size":
				if cells != int(count[k]):
					return false
			"size_min":
				if cells < int(count[k]):
					return false
			"has_inner":
				if not h.get("inner") is Dictionary:
					return false
			"quest_dead":
				if not bool(h.get("quest_dead", false)):
					return false
			"tag":
				if not str(RunData.item(str(h["id"])).get("tags", "")).contains(str(count[k])):
					return false
			"fam":
				if str(RunData.item(str(h["id"])).get("fam", "")) != str(count[k]):
					return false
			"tier":
				if int(h["tier"]) != int(count[k]):
					return false
			_:
				return false  # 查不了的条件当作不满足，宁可不出
	return true


## 绑变量：{名字: uid}。绑不到写 _fail。
static func bind(state: Dictionary, sc: Dictionary) -> Dictionary:
	var out := {}
	var used: Array = []
	for key in sc.get("bind", {}):
		var spec: Dictionary = sc["bind"][key]
		var uid := _bind_one(state, spec, used)
		if uid == 0:
			out["_fail"] = key
			return out
		used.append(uid)
		out[key] = uid
	return out


static func _bind_one(state: Dictionary, spec: Dictionary, used: Array) -> int:
	var from := str(spec.get("from", "shelf"))
	var arr: Array = []
	if from == "shelf" or from == "all":
		arr += state["shelf"]
	if from == "bag" or from == "all":
		arr += state["bag"]
	arr = arr.filter(func(h): return not used.has(int(h["uid"])))
	match str(spec.get("pick", "random")):
		"empty_belly":
			arr = arr.filter(func(h): return not h.get("inner") is Dictionary and str(h.get("quest", "")) == "")
		"has_quest":
			arr = arr.filter(func(h): return str(h.get("quest", "")) != "")
	if arr.is_empty():
		return 0
	var pick := str(spec.get("pick", "random"))
	var best: Dictionary = arr[0]
	for h in arr:
		match pick:
			"heaviest":
				if _weight(h) > _weight(best):
					best = h
			"lightest":
				if _weight(h) < _weight(best):
					best = h
			"outermost":
				if int(h["cell"]) > int(best["cell"]):
					best = h
			"innermost":
				if int(h["cell"]) < int(best["cell"]) and int(h["cell"]) > 0:
					best = h
	if pick == "random":
		best = arr[RunRng.roll(state, "event", arr.size())]
	return int(best["uid"])


static func _weight(h: Dictionary) -> int:
	return RunShelf.cells_of(h) * 10 + int(h["tier"])
