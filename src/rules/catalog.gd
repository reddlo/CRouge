## 物品表和预算公式：把「预算怎么分」算成四档整数（细则第 4 节、总纲第 8 节、第 20.4 节）。
## 编好的结果有缓存，同一件同一档只算一次。现拼的定义（阵容里的 def）按内容缓存。
extends RefCounted

const T := preload("res://src/rules/types.gd")
const IO := preload("res://src/rules/data_io.gd")

const DATA := "res://data"
const POUR_MAX_PCT := 90
const NEUTRAL_UNITS := {"pour": 1000, "drain": 1000, "goo": 10, "lid": 10, "open": 10}
## 写死 v 的这几样也按 grow_tier 跟等级涨：快进、倒退、减速、封住、加速、整场速度、复制百分比
const GROW_V := ["pour", "drain", "goo", "lid", "open", "speed", "copy"]
const FALL_KEYS := {0: "fall_sq", 1: "fall_rd", 2: "fall_sf"}
const WEIGHT_KEYS := {
	"gas": "gas", "grow": "grow", "knock": "knock", "turn": "turn", "nail": "nail",
	"crack": "crack", "gather": "gather", "swap": "swap", "swallow": "swallow",
	"stash": "stash", "again": "again", "boost_next": "boost_next",
	"boost_all": "boost_all", "arm_up": "arm_up", "arm_down": "arm_down",
}
const DROP_KEYS := ["share", "v", "k_share", "top_share", "odds", "split"]

static var _default: RefCounted = null
static var _tie_names: Dictionary = {}

var items := {}            # 编号 → 物品数据
var prices: Dictionary
var rules: Dictionary
var errors := PackedStringArray()
var _cache := {}
var _def_cache := {}         # 内容哈希 → [[定义, 编好的], …]
var _def_seq := 0
var _recent: Array = []
var _checked: Array = []                     # 最近查过没错的现拼定义 [原字典, 键数]                      # 最近编过的 [原字典, 档次, 编好的, 键数]


## 英文名 → 原来的中文名：只给「重量一样谁先手」比大小用，换成英文以后胜负和以前一样。
static func tie_names() -> Dictionary:
	if _tie_names.is_empty():
		_tie_names = IO.load_json(DATA + "/tie_names.json").get("names", {})
	return _tie_names


func _init(item_list: Array, p: Dictionary, r: Dictionary, where: String = "") -> void:
	prices = p
	rules = r
	for it in item_list:
		var bad := check_item(it, where)
		if bad != "":
			errors.append(bad)
			continue
		if items.has(it["id"]):
			errors.append("%s：物品编号 %s 重复" % [where, it["id"]])
		items[it["id"]] = it


## 默认物品表：data/items/*.json、data/blanks.json、data/planks/*.json（有就读），校准系数读 data/tune.json。
static func default_catalog() -> RefCounted:
	if _default == null:
		_default = load_dir(DATA)
	return _default


static func load_dir(root: String) -> RefCounted:
	var r: Variant = IO.load_json(root.path_join("rules.json"))
	var p: Variant = IO.load_json(root.path_join("prices.json"))
	var tune: Dictionary = {}
	if FileAccess.file_exists(root.path_join("tune.json")):
		var tv: Variant = IO.load_json(root.path_join("tune.json"))
		if tv is Dictionary:
			tune = tv
	var files := IO.list_json(root.path_join("items"))
	files.append(root.path_join("blanks.json"))
	files.append_array(IO.list_json(root.path_join("planks")))
	var all: Array = []
	var errs := PackedStringArray()
	for f in files:
		var got: Variant = IO.load_json(f)
		if not got is Array:
			errs.append("%s：不是一张物品表" % f)
			continue
		for it in got:
			if it is Dictionary and tune.has(it.get("id", "")):
				it = it.duplicate()
				it["tune"] = int(tune[it["id"]])
			all.append(it)
	var cat = new(all, p if p is Dictionary else {}, r if r is Dictionary else {}, root)
	cat.errors.append_array(errs)
	for e in cat.errors:
		push_error(e)
	return cat


# ---------- 检查 ----------

static func check_item(it: Variant, where: String) -> String:
	if not it is Dictionary:
		return "%s：有一条不是物品" % where
	var id: String = str(it.get("id", "?"))
	var head := "%s 物品 %s" % [where, id]
	for key in ["id", "name", "cells", "secs", "abil"]:
		if not it.has(key):
			return "%s：缺字段 %s" % [head, key]
	if not (it["cells"] is int) or it["cells"] < 1 or it["cells"] > 3:
		return "%s：cells 必须是 1 到 3" % head
	if not (it["secs"] is int) or it["secs"] < 1 or it["secs"] > 59:
		return "%s：secs 必须是 1 到 59 的整数" % head
	if it.has("rain") and not it["rain"] in ["ring", "hold", "none"]:
		return "%s：rain 只能是 hold 或 none" % head
	var bad := _check_abils(it["abil"], head)
	if bad == "" and it.has("star"):
		var star: Variant = it["star"]
		if not star is Dictionary or not star.has("tier"):
			return "%s：star 缺 tier" % head
		if star.has("abil"):
			bad = _check_abils(star["abil"], head + " ★")
	return bad


static func _check_abils(abils: Variant, head: String) -> String:
	if not abils is Array:
		return "%s：abil 不是数组" % head
	for k in abils.size():
		var ab: Variant = abils[k]
		var at := "%s 第 %d 个口" % [head, k + 1]
		if not ab is Dictionary or not ab.has("on") or not ab.has("do"):
			return "%s：缺 on 或 do" % at
		if ab["on"] != "full" and not T.TRIGGERS.has(ab["on"]):
			return "%s：不认识的触发 %s" % [at, ab["on"]]
		for c in _conds(ab):
			if not c in T.CONDITIONS:
				return "%s：不认识的条件 %s" % [at, c]
		var why := _check_ability_keys(ab)
		if why == "":
			for act in ab["do"]:
				why = _check_act(act)
				if why != "":
					break
		if why != "":
			return "%s：%s" % [at, why]
	return ""


static var _schema: Dictionary = {}


## 写法白名单（审查 3）：data/parts/schema.json，Python 那份读同一张表。
static func schema() -> Dictionary:
	if _schema.is_empty():
		var got: Variant = IO.load_json("res://data/parts/schema.json")
		_schema = got if got is Dictionary else {"common": [], "enum": {}, "actions": {}, "ability": []}
	return _schema


static func _check_ability_keys(ab: Dictionary) -> String:
	for key in ab:
		if not key in schema()["ability"]:
			return "口里不认识的键 %s" % key
	if ab.has("mod"):
		var m: Variant = ab["mod"]
		if not (m is Array and m.size() == 2 and m[0] is int and m[1] is int and m[0] >= 1 and m[1] >= 0 and m[1] <= m[0]):
			return "mod 要写 [每几次, 第几次]，第几次在 0 到每几次之间：%s" % [m]
	return ""


static func _tiers_or_int(v: Variant) -> bool:
	if v is int:
		return true
	if v is Array and v.size() == 4:
		for x in v:
			if not x is int:
				return false
		return true
	return false


static func _check_act(act: Variant) -> String:
	if not act is Dictionary or not act.has("a"):
		return "动作缺 a"
	var kind: String = str(act["a"])
	var rules: Variant = schema()["actions"].get(kind)
	if not kind in T.ACTIONS or rules == null:
		return "不认识的动作 %s" % kind
	for key in act:
		var v: Variant = act[key]
		var bad := ""
		if rules.has(key):
			bad = _check_value(kind, key, rules[key], v)
		elif not key in schema()["common"]:
			bad = "%s 不认识的键 %s" % [kind, key]
		elif key == "per":
			bad = "" if v in schema()["enum"]["per"] else "%s 的 per 不认识 %s" % [kind, v]
		elif key == "price":
			var ok: bool = str(v) in _price_keys()
			bad = "" if ok else "%s 的 price 不认识 %s" % [kind, v]
		elif key in ["share", "k_share", "top_share", "odds", "split", "per_max", "k10"]:
			bad = "" if v is int else "%s 的 %s 要整数" % [kind, key]
		elif key in ["v", "take_pct"]:
			bad = "" if _tiers_or_int(v) else "%s 的 %s 要整数或四档的数组" % [kind, key]
		if bad != "":
			return bad
	return ""


static func _price_keys() -> Array:
	var keys: Array = []
	var prices: Variant = IO.load_json("res://data/prices.json")
	if prices is Dictionary:
		keys.append_array(prices["weight"].keys())
	for k in parts_actions():
		if parts_actions()[k] is Dictionary and parts_actions()[k].has("weight"):
			keys.append(k)
	return keys


static func _check_value(kind: String, key: String, rule: Variant, v: Variant) -> String:
	var enum_t: Dictionary = schema()["enum"]
	if rule is bool:
		return "" if (v is int and v == 1) or (v is bool and v) else "%s 的 %s 只能写 1" % [kind, key]
	if rule is String:
		match rule:
			"int":
				return "" if v is int else "%s 的 %s 要整数" % [kind, key]
			"who":
				return "" if v in enum_t["who"] else "%s 的 %s 不认识 %s" % [kind, key, v]
			"pile":
				return _check_pile(v)
			"tag":
				if not v is String or v == "":
					return "%s 的 tag 不认识 %s" % [kind, v]
				for ch in v:
					if T.TAG_CHARS.find(ch) < 0:
						return "%s 的 tag 不认识 %s" % [kind, v]
				return ""
		return "%s 的 %s 写法表里没定" % [kind, key]
	if rule is Array:
		return "" if v in rule else "%s 的 %s 不认识 %s" % [kind, key, v]
	return "%s 的 %s 写法表里没定" % [kind, key]


static func _check_pile(v: Variant) -> String:
	if v is String and v == "ev":
		return ""
	if not v is Dictionary:
		return "pile 写法不认得：%s" % [v]
	for k in v:
		var table: Variant = schema()["enum"].get("pile_" + str(k))
		if table == null:
			return "pile 里不认识的键 %s" % k
		if not v[k] in table:
			return "pile 的 %s 不认识 %s" % [k, v[k]]
	return ""


static func _conds(ab: Dictionary) -> Array:
	if not ab.has("if"):
		return []
	return ab["if"] if ab["if"] is Array else [ab["if"]]


# ---------- 公式 ----------

func budget100(item: Dictionary, tier: int) -> int:
	var secs: int = item["secs"]
	var bs: int = prices["battle_secs"]
	var slow := 100 if item.get("rain", "") == "none" else 100 * bs / (bs - secs)
	var size: int = prices["size"][item["cells"] - 1]
	var raw: int = 4 * size * secs * int(prices["tier"][tier]) * slow * int(item.get("cond", 100)) * flaw_factor(item) / 100
	return T.fdiv(raw, 1000000) - int(prices["tax"])


static var _flaw_k: Dictionary = {}


## 物品身上直接写的毛病开关（dry、fade）按 data/systems/flaws.json 的 k 给回预算。
static func flaw_factor(item: Dictionary) -> int:
	if _flaw_k.is_empty():
		_flaw_k["_"] = 0
		var rows: Variant = IO.load_json("res://data/systems/flaws.json") if FileAccess.file_exists("res://data/systems/flaws.json") else []
		for r in (rows if rows is Array else []):
			if r.get("strip", {}).get("op", "") == "eng_off":
				_flaw_k[r["strip"]["key"]] = int(r["k"])
	var keys: Array = _flaw_k.keys()
	keys.sort()
	var f := 100
	for key in keys:
		if key != "_" and item.get(key, 0):
			f = f * int(_flaw_k[key]) / 100
	return f


static var _parts_actions: Dictionary = {}


## 零件表（data/parts/actions.json）：新零件的单价写在它的 weight / weight_key。
static func parts_actions() -> Dictionary:
	if _parts_actions.is_empty():
		var got: Variant = IO.load_json("res://data/parts/actions.json")
		_parts_actions = got if got is Dictionary else {"_": {}}
	return _parts_actions


static func price_key(act: Dictionary) -> String:
	var kind: String = act["a"]
	if act.has("price"):
		return act["price"]
	var part: Dictionary = parts_actions().get(kind, {})
	if part.has("weight_key"):
		return part["weight_key"]
	if part.has("weight"):
		return kind
	if kind == "fall" or kind == "dump" or kind == "glue_fall":
		return FALL_KEYS[T.SHAPE_NAMES.find(act.get("shape", "方"))]
	if kind == "push":
		return "push" if act.get("dir", "in") == "in" else "push_out"
	return WEIGHT_KEYS.get(kind, "")


func amount(act: Dictionary, share: int, budget: int, tune: int, tier: int) -> int:
	var kind: String = act["a"]
	var pool: int = budget * share * tune * int(act.get("odds", 100))
	if NEUTRAL_UNITS.has(kind):
		var price: int = prices["neutral"][kind]
		var grow := int(_grow[tier])   # 秒数跟等级涨（第四轮试玩；1 格小件涨得快，第五轮试玩）
		return maxi(1, T.fdiv(pool * int(NEUTRAL_UNITS[kind]) * grow, price * int(prices["tier"][tier]) * 1000000))
	var key := price_key(act)
	var price := 0
	if prices["weight"].has(key):
		price = prices["weight"][key]
	elif parts_actions().get(key, {}).has("weight"):
		price = parts_actions()[key]["weight"]
	else:
		errors.append("动作 %s 没有单价，不能按 share 算" % kind)
		return 1
	return maxi(1, T.fdiv(pool, price * 1000000))


static func _pick(value: Variant, tier: int) -> Variant:
	return value[tier] if value is Array else value


func _compile_act(act: Dictionary, budget: int, tune: int, tier: int, cap: int) -> Dictionary:
	var out := {}
	for k in act:
		if not k in DROP_KEYS:
			out[k] = act[k]
	if act.has("share"):
		var n := amount(act, act["share"], budget, tune, tier)
		if act["a"] == "pour" and cap:
			n = mini(n, cap * POUR_MAX_PCT / 100)
		out["n"] = maxi(1, T.fdiv(n, int(act.get("split", 1))))
	elif act.has("v"):
		out["n"] = int(_pick(act["v"], tier))
		if act["a"] in GROW_V and not act["v"] is Array:   # 写死的秒数、百分比也跟等级涨（第四轮试玩）
			out["n"] = T.fdiv(out["n"] * int(_grow[tier]), 100)
			if act["a"] == "pour" and cap:
				out["n"] = mini(out["n"], cap * POUR_MAX_PCT / 100)
	else:
		out["n"] = 0
	if act.has("k_share"):
		out["k10"] = amount(act, int(act["k_share"]) * 10, budget, tune, tier)
	if act.has("top_share"):
		out["top"] = amount(act, act["top_share"], budget, tune, tier)
	if out.has("take_pct"):
		out["take_pct"] = int(_pick(out["take_pct"], tier))
	for key in ["shape", "to"]:
		if out.has(key) and out[key] != "any":
			out[key] = T.SHAPE_NAMES.find(out[key])
	out["_op"] = T.ACTIONS.find(act["a"])
	return out


## 这一件写死秒数的等级系数：1 格的物品用 grow_tier_small（每级 +25% 以上，第五轮试玩「升级感觉不到」），其余 grow_tier。
## 木板没有类型（fam），照旧。
var _grow: Array = [100, 100, 100, 100]


static func grow_table(item: Dictionary, p: Dictionary) -> Array:
	if int(item.get("cells", 0)) == 1 and str(item.get("fam", "")) != "" and p.has("grow_tier_small"):
		return p["grow_tier_small"]
	return p.get("grow_tier", [100, 100, 100, 100])


func compile_item(item: Dictionary, tier: int, key: String) -> T.Compiled:
	_grow = grow_table(item, prices)
	var star: Variant = item.get("star", null)
	var on_star: bool = star is Dictionary and tier >= int(star["tier"])
	var abil_src: Array = star["abil"] if on_star and star.has("abil") else item["abil"]
	var tune: int = int(item.get("tune", 100))
	if on_star:
		tune = tune * int(star.get("tune", 100)) / 100
	var tags := T.tag_bits(item.get("tags", ""))
	if on_star:
		tags |= T.tag_bits(star.get("tags", ""))
	var budget := budget100(item, tier)
	var rain: String = item.get("rain", "ring")
	var c := T.Compiled.new()
	c.mode = T.MODE_NONE if rain == "none" else (T.MODE_HOLD if rain == "hold" else T.MODE_RING)
	c.base_ticks = 0 if c.mode == T.MODE_NONE else int(item["secs"]) * int(rules["ticks_per_sec"])
	c.cap = 0 if c.mode == T.MODE_NONE else int(item["cells"]) * int(item["secs"]) * int(rules["drops_per_cup"])
	c.id = item["id"]
	c.name = item["name"]
	c.tie = str(tie_names().get(c.name, c.name))
	c.tier = tier
	c.cells = item["cells"]
	c.secs = item["secs"]
	c.tags = tags
	c.fam = item.get("fam", "")
	c.main = item.get("main", "")
	c.key = key
	c.src = item
	c.dry = int(item.get("dry", 0))
	c.fade = int(item.get("fade", 0))
	c.abils = []
	for ab in abil_src:
		c.abils.append(_compile_ab(ab, budget, tune, tier, c.cap))
	return c


func _compile_ab(ab: Dictionary, budget: int, tune: int, tier: int, cap: int) -> T.Ability:
	var a := T.Ability.new()
	a.on = ab["on"]
	if a.on == "full":
		a.kind = -1
	else:
		a.kind = T.TRIGGERS[a.on][0]
		a.test = T.TRIGGERS[a.on][1]
	a.nth = int(ab.get("nth", 0))
	a.cond = PackedInt32Array()
	for name in _conds(ab):
		a.cond.append(T.CONDITIONS.find(name))
		a.water_full = a.water_full or name == "water_full"
	a.acts = []
	for act in ab["do"]:
		var ca := _compile_act(act, budget, tune, tier, cap)
		a.acts.append(ca)
		if ca["a"] == "copy":
			a.has_copy = true
	a.max_uses = int(ab.get("max", 0))
	var mod: Array = ab.get("mod", [])
	if mod.size() == 2:
		a.mod_a = mod[0]
		a.mod_b = mod[1]
	return a


# ---------- 取件 ----------

func get_c(id: String, tier: int) -> T.Compiled:
	var key := "%s#%d" % [id, tier]
	var got: Variant = _cache.get(key)
	if got != null:
		return got
	if not items.has(id):
		return null
	var c := compile_item(items[id], tier, id)
	_cache[key] = c
	return c


## 现拼的定义：按内容缓存，内容一样就是同一件。先按内容的哈希分桶，再逐个比内容，免得每次都序列化。
func get_def(def: Dictionary, tier: int) -> T.Compiled:
	for k in range(_recent.size() - 1, -1, -1):  # 同一份字典刚编过（模拟台反复打同一架）就不再算哈希
		var r: Array = _recent[k]
		if is_same(r[0], def) and r[1] == tier and r[3] == def.size():
			return r[2]
	var h := def.hash() * 4 + tier
	var bucket: Array = _def_cache.get(h, [])
	var got: T.Compiled = null
	for pair in bucket:
		if pair[0] == def:
			got = pair[1]
			break
	if got == null:
		var copy := def.duplicate(true)            # 存一份自己的，调用的人以后改了也不影响
		got = compile_item(copy, tier, "def:%d" % _def_seq)
		_def_seq += 1
		bucket.append([copy, got])
		_def_cache[h] = bucket
	_recent.append([def, tier, got, def.size()])
	if _recent.size() > 64:
		_recent.pop_front()
	return got


## 现拼的定义有没有错；同一份字典查过就不再查。
func def_error(def: Dictionary, where: String) -> String:
	for r in _checked:
		if is_same(r[0], def) and r[1] == def.size():
			return ""
	var bad := check_item(def, where)
	if bad == "":
		_checked.append([def, def.size()])
		if _checked.size() > 64:
			_checked.pop_front()
	return bad


## 换一个档次重编同一件（照做用）。
func recompile(c: T.Compiled, tier: int) -> T.Compiled:
	if c.key.begins_with("def:"):
		return get_def(c.src, tier)          # src 是缓存里那份副本，内容不变
	return get_c(c.id, tier)
