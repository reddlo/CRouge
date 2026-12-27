## 衬、托付、凹痕、毛病共用的「改一件物品」的写法。
## 一份 fx 只能动下面这些键，次序固定（见 03 文档第 2.3 节）。
## build = {"def": 物品定义, "bi": 战斗里的开关, "side": 一边的开关}
extends RefCounted

const KEYS := ["tags", "set", "rain", "secs_pct", "seg", "shape", "share_pct", "convert", "swap_shares",
	"reverse", "act_pct", "first_act",
	"add_act", "add_abil", "strip_cond", "eng", "side", "steal", "$neighbor_shapes"]


const NUM_SWITCHES := ["belly", "speed", "pct", "flat", "plank"]
const BOOL_SWITCHES := ["nailed", "split"]


## 物品的「主效果」。拼装一开始由 pin_main 记死在 def["_main"]，之后换口、加效果都不会漂。
## 没记的时候：物品写了 main_abil 就用它；否则第一条接满就响、而且不只是「倒」的；再没有就第一条。
static func main_index(def: Dictionary) -> int:
	if def.has("_main"):
		return int(def["_main"])
	return find_main(def)


static func find_main(def: Dictionary) -> int:
	var abil: Array = def.get("abil", [])
	if def.has("main_abil"):
		return clampi(int(def["main_abil"]), 0, maxi(0, abil.size() - 1))
	var first_full := -1
	for i in range(abil.size()):
		if abil[i].get("on", "") != "full":
			continue
		if first_full < 0:
			first_full = i
		var only_dump := true
		for a in abil[i].get("do", []):
			if str(a.get("a", "")) != "dump":
				only_dump = false
		if not only_dump:
			return i
	return maxi(first_full, 0)


static func pin_main(def: Dictionary) -> void:
	def["_main"] = find_main(def)


static func main_do(def: Dictionary) -> Array:
	var abil: Array = def.get("abil", [])
	if abil.is_empty():
		return []
	return abil[main_index(def)].get("do", [])


static func set_main_do(def: Dictionary, acts: Array) -> void:
	var abil: Array = def.get("abil", [])
	if abil.is_empty():
		def["abil"] = [{"on": "full", "do": acts}]
		return
	abil[main_index(def)]["do"] = acts


## 第一个落块动作的形状，没有落块就是空串。
static func main_shape(def: Dictionary) -> String:
	for a in main_do(def):
		if a.get("a", "") == "fall":
			return str(a.get("shape", "方"))
	return ""


## 按固定次序把一份 fx 用到 build 上。build 是调用方自己的副本，这里直接改它。
static func apply(build: Dictionary, fx: Dictionary, env: Dictionary) -> void:
	var def: Dictionary = build["def"]
	if fx.has("tags"):
		build["bi"]["tags"] = _union_tags(str(build["bi"].get("tags", "")), str(fx["tags"]))
	if fx.has("set"):
		_apply_set(build["bi"], fx["set"], def)
	if fx.has("rain"):
		def["rain"] = fx["rain"]
	if fx.has("secs_pct"):
		var s0 := int(def["secs"])
		def["secs"] = clampi(s0 * int(fx["secs_pct"]) / 100, 2, 14)
		# 份额那部分跟着预算变少；写死的秒数、百分比按同一比例缩（第五轮试玩：卡上不许有假数）
		var r := preload("res://src/systems/sys_text.gd")._secs_ratio(s0, int(fx["secs_pct"]), {})
		var B := preload("res://src/systems/budget.gd")
		for ab in def.get("abil", []):
			ab["do"] = B.scale_v(ab.get("do", []), r, 100)
	if fx.has("seg"):
		_each_fall(def, func(a: Dictionary) -> void: a["seg"] = fx["seg"])
	if fx.has("shape"):
		var shp: String = env.get("outer_shape", "") if fx["shape"] == "$out" else str(fx["shape"])
		if shp != "":
			_each_fall(def, func(a: Dictionary) -> void: a["shape"] = shp)
	if fx.has("share_pct"):
		var B := preload("res://src/systems/budget.gd")
		set_main_do(def, B.scale(main_do(def), int(fx["share_pct"]), 100, true))
	if fx.has("convert"):
		_convert(def, fx["convert"])
	if bool(fx.get("swap_shares", false)):
		_swap_shares(def)
	if bool(fx.get("reverse", false)):
		var r: Array = main_do(def).duplicate()
		r.reverse()
		set_main_do(def, r)
	if fx.has("act_pct"):
		_act_pct(def, fx["act_pct"])
	if fx.has("first_act"):
		set_main_do(def, _expand(fx["first_act"], def, env) + main_do(def))
	if fx.has("add_act"):
		set_main_do(def, main_do(def) + _expand(fx["add_act"], def, env))
	if fx.has("add_abil"):
		_add_abil(def, fx["add_abil"], env)
	if fx.has("strip_cond"):
		_strip_cond(def, str(fx["strip_cond"]))
	if fx.has("eng"):
		_apply_eng(build, fx["eng"])
	if fx.has("side"):
		for k in fx["side"]:
			build["side"][k] = fx["side"][k]
	if fx.has("steal"):
		_steal(def, fx["steal"], env)


static func _union_tags(a: String, b: String) -> String:
	var out := a
	for ch in b:
		if not out.contains(ch):
			out += ch
	return out


static func _apply_set(bi: Dictionary, s: Dictionary, def: Dictionary) -> void:
	for k in s:
		if NUM_SWITCHES.has(k):
			var base := 100 if k in ["belly", "plank"] else 0
			bi[k] = int(bi.get(k, base)) + int(s[k])
		elif BOOL_SWITCHES.has(k):
			bi[k] = bool(s[k])
		elif k == "start_water":
			bi[k] = _water(s[k], def)


## 系统给的「开场就有水」一律只算先接好几秒雨：full 是两秒（至多四成肚），half 是一秒半（至多四分之一肚）。
## 原型实跑：真给满，九秒的大件第 1 拍就砸；给四成，第三天两件大的同时在第 6 秒前后砸下来，
## 九成五对局 9.0 秒数满（03 第 11 节第 1 套）。头一下只许提前两秒。数字是滴，原样。
static func _water(v: Variant, def: Dictionary) -> Variant:
	var cells := int(def["cells"])
	var cap := cells * int(def["secs"]) * 1000
	if str(v) == "full":
		return mini(cap * 40 / 100, cells * 2000)
	if str(v) == "half":
		return mini(cap * 25 / 100, cells * 1500)
	return int(v)


static func _each_fall(def: Dictionary, f: Callable) -> void:
	for a in main_do(def):
		if a.get("a", "") == "fall":
			f.call(a)


static func _convert(def: Dictionary, c: Dictionary) -> void:
	var acts: Array = main_do(def)
	for a in acts:
		if a.get("a", "") == "fall" and str(a.get("shape", "方")) == str(c["from"]):
			var moved := mini(int(c["share"]), int(a.get("share", 0)) - 1)
			if moved <= 0:
				return
			a["share"] = int(a["share"]) - moved
			var b: Dictionary = {"a": "fall", "shape": c["to"], "share": moved}
			if a.has("seg"):
				b["seg"] = a["seg"]
			acts.append(b)
			return


## 动作单里的 {"a":"$main","pct":60} 展开成主效果那一串，share 打 pct 折。
## 别的动作的 share 乘「换口时记下的比例」（不超过 100）：口响得越勤，痕和托付加的那一下越小。
## shape 写 "$out" 的换成外侧邻居主效果的形状。
static func _expand(acts: Array, def: Dictionary, env: Dictionary) -> Array:
	var B := preload("res://src/systems/budget.gd")
	var mk := mini(100, int(def.get("_mk", 100)))
	var out: Array = []
	for a in acts:
		if a.get("a", "") == "$main":
			out += B.scale(main_do(def), int(a.get("pct", 100)), 100, true)
			continue
		var b: Dictionary = a.duplicate(true)
		if str(b.get("shape", "")) == "$out":
			b["shape"] = env.get("outer_shape", "") if str(env.get("outer_shape", "")) != "" else "方"
		out += B.scale([b], mk, 100, true) if mk < 100 else [b]
	return out


static func _add_abil(def: Dictionary, abils: Array, env: Dictionary) -> void:
	var list: Array = def.get("abil", [])
	for ab in abils:
		var c: Dictionary = ab.duplicate(true)
		c["do"] = _expand(ab.get("do", []), def, env)
		list.append(c)
	def["abil"] = list


static func _strip_cond(def: Dictionary, cond: String) -> void:
	for ab in def.get("abil", []):
		var c: Variant = ab.get("if", null)
		if c == null:
			continue
		var arr: Array = c.duplicate() if c is Array else [c]
		arr.erase(cond)
		if arr.is_empty():
			ab.erase("if")
		else:
			ab["if"] = arr if arr.size() > 1 else arr[0]


static func _apply_eng(build: Dictionary, eng: Dictionary) -> void:
	for k in eng:
		build["bi"][k] = eng[k]


## 「念」：带走对方主效果的第一个动作，打 pct 折。
static func _steal(def: Dictionary, s: Dictionary, env: Dictionary) -> void:
	var partner: Dictionary = env.get("partner", {})
	if partner.is_empty():
		return
	var src: Array = main_do(partner)
	if src.is_empty():
		return
	var B := preload("res://src/systems/budget.gd")
	var take: Array = src if bool(s.get("all", false)) else [src[0]]
	var pct := int(s.get("pct", 15)) * mini(100, int(def.get("_mk", 100))) / 100
	set_main_do(def, main_do(def) + B.scale(take, maxi(1, pct), 100, true))


## 「翻面」：主效果头两个带 share 的动作，份额对调。
static func _swap_shares(def: Dictionary) -> void:
	var idx: Array = []
	var acts: Array = main_do(def)
	for i in range(acts.size()):
		if acts[i].has("share"):
			idx.append(i)
	if idx.size() < 2:
		return
	var a: int = int(acts[idx[0]]["share"])
	acts[idx[0]]["share"] = acts[idx[1]]["share"]
	acts[idx[1]]["share"] = a


## 「甩尾」：最后一个带 share 的动作乘 last，其余乘 rest。
static func _act_pct(def: Dictionary, p: Dictionary) -> void:
	var acts: Array = main_do(def)
	var last := -1
	for i in range(acts.size()):
		if acts[i].has("share"):
			last = i
	for i in range(acts.size()):
		if acts[i].has("share"):
			var k := int(p.get("last", 100)) if i == last else int(p.get("rest", 100))
			acts[i]["share"] = maxi(1, int(acts[i]["share"]) * k / 100)
