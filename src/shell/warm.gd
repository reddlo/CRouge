extends RefCounted
## 下一页要用哪些图：外壳在后台线程算完动作和下一页画面时顺手列出来（物品、居民、场景），
## 主线程拿到以后分几帧读好再换页（main._load_then_refresh），换页那一帧不再当场读图。
## 只在外壳的后台线程里用（一次只跑一件），自己的静态表不和主线程共用。

const Cut := preload("res://src/view/common/cut_theme.gd")
const ITEMS := "res://assets/art/items/"
const PEOPLE := "res://assets/art/characters/"
static var _names: Dictionary = {}

## 画面里用到的物品图（架子、背包、货、对手、战利品……凡是带 id 和 tier 的卡）和居民立绘。
static var enabled := true   # --no-warm 时整个不读（量内存时对照用）
static var scenes := true    # --no-warm-scenes：不先读场景层（对照用）
static var people := true    # --no-warm-people：不先读立绘（对照用）

static func textures(v: Dictionary) -> Array:
	if not enabled:
		return []
	# 只读这一页真画的（量过：数据里带着、画面上不画的图读了又放，显卡那边的空间收不回来）：
	# 架子、背包、货架上的货、挑的东西、对手架子上的；店主、事件里的人、对手的立绘；场景的天和前景
	var paths: Dictionary = {}
	for side: String in ["shelf", "bag"]:
		if v.get(side) is Dictionary:
			_cards(v[side].get("items", []), paths, 0)
	var body: Variant = v.get("body")
	if body is Dictionary:
		for g: Variant in body.get("goods", []):
			if g is Dictionary:
				_cards(g.get("card", {}), paths, 0)
		for o: Variant in body.get("options", []):
			if o is Dictionary and o.get("card") is Dictionary:
				_cards(o.card, paths, 0)
			if o is Dictionary:   # 路边战斗：对方架子上的、打赢了能拿的
				_cards(o.get("shelf", []), paths, 0)
				_cards(o.get("loot", []), paths, 0)
			if o is Dictionary and str(v.get("phase", "")) == "map":   # 地图上每条路口站着的人
				_person(str(o.get("who", "")), paths)
		if body.get("foe") is Dictionary:
			_cards(body.foe.get("shelf", []), paths, 0)
			_person(str(body.foe.get("who", "")), paths)
		for key: String in ["who", "keeper", "shopkeeper"]:
			if body.get(key) is String:
				_person(str(body[key]), paths, str(v.get("phase", "")) in ["event", "end"])
	# 这一页的场景三层（天、水、前景）：跟画面同一套挑法（scenery.setup），场景层缓存只留九层，回到去过的地方常要重读
	if scenes and v.get("top") is Dictionary and v.get("body") is Dictionary and str(v.get("phase", "")) in ["map", "shop", "event", "pick", "rack", "night", "wild", "plank", "end"]:
		var sc: RefCounted = load("res://src/view/screens/scenery.gd").new()
		sc.call("setup", v, 0)
		var key := str(sc.get("key"))
		var phase := str(v.get("phase", ""))
		if phase == "end":   # 结局页是定格的那一张（end.gd 的 ENDINGS）
			var endings: Dictionary = load("res://src/view/screens/end.gd").get_script_constant_map().get("ENDINGS", {})
			key = str(endings.get(str((v.body as Dictionary).get("kind", "")), key))
		elif phase == "rack" and int((v.top as Dictionary).get("day", 0)) >= 8:
			key = "night8_eve"
		if key != "":
			# 水那一层只有睡前、地图、路边、过夜这几页画（商店、事件、木板店不画，读了白占）
			for tail: String in (["-sky", "-water", ""] if phase in ["rack", "map", "wild", "night"] else ["-sky", ""]):
				var path := "res://assets/art/scenes/" + key + tail + ".png"
				# 新画的场景（scenes/v3）天和前景先用，跟 scenery.layer 同一个挑法
				var fresh := "res://assets/art/scenes/v3/" + key.trim_suffix("-late") + tail + ".png"
				if tail != "-water" and PackedArt.exists(fresh):
					path = fresh
				paths[path] = true
	# 结局页：回标题那三层也先读好（外壳收着，回标题不用当场读）
	if str(v.get("phase", "")) == "end":
		for tail: String in ["-sky", "-water", ""]:
			paths["res://assets/art/scenes/title" + tail + ".png"] = true
	# 只列路径，不在这条线程里读：后台线程读图（直接 load 或 load_threaded_request）引擎那边每读一张都要多占一块显存，
	# 量过一局下来多一两百兆。主线程拿到路径后分几帧读（main._load_then_refresh）。
	var out: Array = []
	for p: String in paths:
		if Cut.can_load(p) or PackedArt.has(p):   # 跟界面读图同一道关：导入结果或打包的 .bc7z 在才列；开发态没导入的（界面检查的副本）由界面当场读 PNG
			out.append(p)
	return out

static func _cards(x: Variant, paths: Dictionary, depth: int) -> void:
	if depth > 1:
		return
	if x is Dictionary:
		if x.has("id") and x.has("tier") and x.has("cells"):
			var base := ITEMS + str(x.id) + "/" + str(int(x.tier))
			for tail: String in [".png", "-belly.png"]:   # 刀痕层只在说明卡里用，不先读
				paths[base + tail] = true
	elif x is Array:
		for e: Variant in x:
			_cards(e, paths, depth + 1)

static func _person(who: String, paths: Dictionary, big: bool = false) -> void:
	if who == "" or not people:
		return
	if _names.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PEOPLE + "meta.json")) if FileAccess.file_exists(PEOPLE + "meta.json") else null
		_names = data.get("names", {}) if data is Dictionary else {"_": ""}
	var id := str(_names.get(who, who))
	paths[PEOPLE + id + "/idle.png"] = true
	if big and FileAccess.file_exists(PEOPLE + id + "/idle-big.png.import"):
		paths[PEOPLE + id + "/idle-big.png"] = true   # 事件、结局里画得大的用大版
