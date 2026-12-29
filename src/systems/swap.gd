## 换件：零件从哪来、能不能装（类型检查）、装上以后定义怎么变。
## 零件引用两种写法（契约四）：{"from":物品编号,"abil":第几条} 拆旧物得来；{"part":散装编号} 倒倒摊上买的。
extends RefCounted

const D := preload("res://src/systems/sys_data.gd")
const B := preload("res://src/systems/budget.gd")
const FX := preload("res://src/systems/fx.gd")

const SLOT_CN := {"mouth": "trigger", "bottom": "effect", "lining": "pad"}
const BELLY_ACTS := ["stash", "swallow"]


## 把零件引用解析成 {"slot","mouth"|"do"|"fx","flaw","name","ok","error"}。
## 从物品拆下来的只认它本来的口和底；★档那条是壁厚撑出来的，拆不走。
static func resolve(ref: Dictionary, slot: String, data: Dictionary) -> Dictionary:
	if ref.has("part"):
		var p: Dictionary = data.get("parts", {}).get(str(ref["part"]), {})
		if p.is_empty():
			return {"ok": false, "error": "There is no part %s." % ref["part"]}
		if str(p.get("slot", "")) != slot:
			return {"ok": false, "error": "%s is for the %s, not the %s." % [p["name"], SLOT_CN[p["slot"]], SLOT_CN[slot]]}
		return {"ok": true, "slot": slot, "name": p["name"], "mouth": p.get("mouth", {}),
			"do": p.get("do", []), "fx": p.get("fx", {}), "flaw": 0}
	if ref.has("slot") and str(ref["slot"]) != slot and SLOT_CN.has(str(ref["slot"])):
		return {"ok": false, "error": "This part is for the %s, not the %s." % [SLOT_CN[str(ref["slot"])], SLOT_CN[slot]]}
	var base := D.item_def(str(ref.get("from", "")), data)
	if base.is_empty():
		return {"ok": false, "error": "There is no item %s." % ref.get("from", "")}
	if bool(ref.get("clean", false)) and int(base.get("flaw", 0)) != 0:
		base = base.duplicate(true)
		preload("res://src/systems/flaw.gd").strip(base, int(base["flaw"]), data)
	var abil: Array = base.get("abil", [])
	var i := int(ref.get("abil", FX.main_index(base)))
	if i < 0 or i >= abil.size():
		return {"ok": false, "error": "%s has no effect number %d." % [base["name"], i + 1]}
	var flaw := 0 if bool(ref.get("clean", false)) else _flaw_here(base, slot, data)
	return {"ok": true, "slot": slot, "name": base["name"], "mouth": B.mouth_of(abil[i]),
		"do": abil[i].get("do", []).duplicate(true), "fx": {}, "flaw": flaw}


## 毛病住在哪一处。卸掉以前，那一处跟着毛病走。
static func _flaw_here(base: Dictionary, slot: String, data: Dictionary) -> int:
	var n := int(base.get("flaw", 0))
	if n == 0:
		return 0
	var f: Dictionary = data.get("flaws", {}).get(str(n), {})
	return n if str(f.get("home", "")) == slot else 0


## 拆得下来吗：这一处要在物品的 swap 名单上，并且没带着没卸的毛病。
static func can_detach(hand: Dictionary, slot: String, data: Dictionary) -> String:
	var base := D.item_def(str(hand["id"]), data)
	if slot != "lining" and not D.swappable(base, data).has(slot):
		return "%s can't change its %s." % [base.get("name", "?"), SLOT_CN[slot]]
	if slot != "lining" and not bool(hand.get("flaw_off", false)) and _flaw_here(base, slot, data) != 0:
		var f: Dictionary = data["flaws"][str(base["flaw"])]
		return "This part has the flaw %s. Get Flip to fix it first." % f.get("name", "")
	return ""


## 装上以后，外来零件的个数和组合是否成立。
static func check_count(hand: Dictionary, slot: String, data: Dictionary, opts: Dictionary = {}) -> String:
	var after := {}
	for s in D.SLOTS:
		after[s] = _has_part(hand, s)
	after[slot] = true
	var n := 0
	for s in after:
		n += 1 if after[s] else 0
	var cap: int = int(opts.get("foreign_max", D.rule(data, "foreign_max", 2)))
	if n > cap:
		return "An item can hold %d parts at most." % cap
	if after["mouth"] and after["bottom"] and not bool(opts.get("both_parts", false)):
		return "You can't change both the trigger and the effect."
	return ""


static func _has_part(hand: Dictionary, slot: String) -> bool:
	if slot == "lining":
		return str(hand.get("lining", "")) != ""
	return hand.get(slot, null) is Dictionary


## 「装满了先存着」（rain hold）却另有一条装满以后放出来的效果（条件带 water_full，例如委托「卡住的半句话」）：
## 主效果照样会做，不算永远不触发。
static func _releases_held(def: Dictionary) -> bool:
	for ab in def.get("abil", []):
		var cond: Variant = ab.get("if", [])
		var conds: Array = cond if cond is Array else [cond]
		if conds.has("water_full"):
			return true
	return false


## 口和底配不配：底要的口给不出来、口等的事正是底干的、倒却没处攒。
static func check_pair(mouth: Dictionary, acts: Array, def: Dictionary, data: Dictionary) -> String:
	var trig: Dictionary = data.get("price", {}).get("trig", {}).get(str(mouth.get("on", "full")), {})
	var mode := str(def.get("rain", "ring"))
	if str(mouth.get("on", "full")) == "full" and mode != "ring" and not (mode == "hold" and _releases_held(def)):
		return "%s, so this trigger would never go off." % ("It has no timer" if mode == "none" else "It holds when its timer is full")
	var uses_ev := false
	var kinds: Array = []
	for a in acts:
		kinds.append(str(a.get("a", "")))
		if a.get("a", "") == "grow" or str(a.get("pile", "")) == "ev":
			uses_ev = true
	for c in B.conds_of(mouth):
		if data.get("price", {}).get("ev_cond", []).has(c):
			uses_ev = true
	if uses_ev and not bool(trig.get("ev", false)):
		return "This effect needs a pile to work on, and this trigger doesn't give it one."
	for k in trig.get("feeds", []):
		if kinds.has(k):
			return "This trigger and this effect would keep setting each other off."
	if kinds.has("dump") and not _stashes(def, acts):
		return "It drops what it saved, but it can't save anything."
	return ""


static func _stashes(def: Dictionary, acts: Array) -> bool:
	for a in acts:
		if BELLY_ACTS.has(str(a.get("a", ""))):
			return true
	for ab in def.get("abil", []):
		for a in ab.get("do", []):
			if BELLY_ACTS.has(str(a.get("a", ""))):
				return true
	return false


## 换口：主效果的触发换成新的，自己的次数限制留着（限制只跟过去，不被拆掉），数字按口价重算。
static func put_mouth(def: Dictionary, spec: Dictionary, data: Dictionary) -> void:
	var abil: Array = def["abil"]
	var m := FX.main_index(def)
	var old: Dictionary = abil[m]
	var new_m: Dictionary = spec["mouth"].duplicate(true)
	if old.has("max"):
		new_m["max"] = mini(int(old["max"]), int(new_m.get("max", 99)))
	if old.has("mod") and not new_m.has("mod"):
		new_m["mod"] = old["mod"]
	var r := B.mouth_ratio(B.mouth_of(old), new_m, int(def["secs"]), data)
	var fresh := {"do": B.scale(old.get("do", []), r[0], r[1], true)}
	for k in new_m:
		fresh[k] = new_m[k]
	abil[m] = fresh
	def["_mk"] = r[0]      # 之后痕、托付、衬加的动作按这个比例缩（不超过 100），拼完去掉


## 换底：主效果的动作单换成新的。总额这样定（审查 break 第 1 条、11 第 6 节）：
## 宿主的校准系数先压到至多 100（高系数是给弱动作补的，不跟着新底走）；
## 旧底的 share 总额，旧底全是写死的数就按口价给；口不是接满时再封顶到口价；
## 新底全是落块的乘 fall_pct，带动块、动水、动邻居的乘 other_pct。
static func put_bottom(def: Dictionary, spec: Dictionary, data: Dictionary = {}) -> void:
	def["tune"] = mini(int(def.get("tune", 100)), 100)
	var abil: Array = def.get("abil", [])
	var mouth: Dictionary = B.mouth_of(abil[FX.main_index(def)]) if not abil.is_empty() else {"on": "full"}
	var mk := B.mouth_k(mouth, int(def.get("secs", 5)), data) if not data.is_empty() else 100
	var total := B.share_sum(FX.main_do(def))
	if total <= 0:
		total = mk
	if str(mouth.get("on", "full")) != "full":
		total = mini(total, mk)
	var new_do: Array = spec["do"]
	var new_sum := B.share_sum(new_do)
	if new_sum <= 0:
		FX.set_main_do(def, new_do.duplicate(true))
		return
	var r: Dictionary = data.get("rules", {})
	var pct := int(r.get("bottom_fall_pct", 85)) if _all_fall(new_do) else int(r.get("bottom_other_pct", 115))
	FX.set_main_do(def, B.scale(new_do, total * pct / 100, new_sum))


static func _all_fall(acts: Array) -> bool:
	for a in acts:
		if not ["fall", "grow"].has(str(a.get("a", ""))):
			return false
	return true
