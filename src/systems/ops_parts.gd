## 换件和拆件。拆一件旧物得到它的口或底；口、底、衬装到别的物品上，数字按预算公式重算。
extends RefCounted

const D := preload("res://src/systems/sys_data.gd")
const SW := preload("res://src/systems/swap.gd")
const FX := preload("res://src/systems/fx.gd")
const B := preload("res://src/systems/budget.gd")
const OB := preload("res://src/systems/ops_belly.gd")


## 装一个零件。ref 是 {"from","abil"} 或 {"part"}。原来那处的外来零件退回来（returned）。
static func swap_part(hand: Dictionary, slot: String, ref: Dictionary, data: Dictionary, opts: Dictionary = {}) -> Dictionary:
	if not SW.SLOT_CN.has(slot):
		return OB.fail("只有口、底、衬能换")
	var why := SW.can_detach(hand, slot, data)
	if why != "":
		return OB.fail(why)
	var spec := SW.resolve(ref, slot, data)
	if not spec["ok"]:
		return OB.fail(spec["error"])
	if spec.get("flaw", 0) != 0:
		return OB.fail("这处带着毛病，拆下来也装不上；先找倒倒卸掉")
	var d2 := data
	if opts.has("foreign_max"):
		d2 = data.duplicate()
		d2["rules"] = data["rules"].duplicate()
		d2["rules"]["foreign_max"] = opts["foreign_max"]
	why = SW.check_count(hand, slot, d2)
	if why != "":
		return OB.fail(why)
	var out: Dictionary = hand.duplicate(true)
	var returned: Variant = _old(hand, slot)
	if slot == "lining":
		out["lining"] = str(ref["part"]) if ref.has("part") else ""
		if not ref.has("part"):
			return OB.fail("衬只有倒倒摊上买得到")
	else:
		out[slot] = ref.duplicate()
	why = _check_built(out, slot, spec, data)
	if why != "":
		return OB.fail(why)
	var ev := {"k": "换件", "uid": int(hand["uid"]), "slot": slot, "part": spec["name"]}
	return OB.done(out, [ev], {"returned": returned})


static func _old(hand: Dictionary, slot: String) -> Variant:
	if slot == "lining":
		var l := str(hand.get("lining", ""))
		return {"part": l} if l != "" else null
	var r: Variant = hand.get(slot, null)
	return r.duplicate() if r is Dictionary else null


## 装上以后整件拼一遍，看主效果的口和底配不配、衬用不用得上、肚子冲不冲突。
static func _check_built(out: Dictionary, slot: String, spec: Dictionary, data: Dictionary) -> String:
	var A := preload("res://src/systems/assemble.gd")
	var b := A.build(out, {}, data)
	if b.has("error"):
		return str(b["error"])
	var def: Dictionary = b["def"]
	var base := D.item_def(str(out["id"]), data)
	var early := early_clash(b)
	if early != "":
		return early
	if slot == "lining":
		return _lining_ok(spec, base)
	var abil: Array = def.get("abil", [])
	var main: Dictionary = abil[FX.main_index(def)] if not abil.is_empty() else {}
	if slot == "mouth" and str(main.get("on", "")) == "block" and not str(b["bi"].get("tags", "") + def.get("tags", "")).contains("沿"):
		return "它没有沿，挡不住东西，这张口永远张不开"
	var why := SW.check_pair(B.mouth_of(main), main.get("do", []), def, data)
	if why != "":
		return why
	if OB.belly_busy(out, data) and OB.uses_belly(out, data):
		return "肚里占着，这个底要用肚子，用不上"
	return ""


static func _lining_ok(spec: Dictionary, base: Dictionary) -> String:
	var fx: Dictionary = spec.get("fx", {})
	var mode := str(base.get("rain", "ring"))
	var touches_rain := fx.has("rain") or fx.has("secs_pct") or (fx.get("set", {}) as Dictionary).has("speed") \
		or (fx.get("set", {}) as Dictionary).has("start_water")
	if mode == "none" and touches_rain:
		return "它不接雨，这层衬用不上"
	if str(fx.get("tags", "")).contains("容") and int(base.get("cells", 1)) < 2:
		return "一格的肚子套不进别的，容衬用不上"
	if (fx.has("seg") or fx.has("shape") or fx.has("convert")) and FX.main_shape(base) == "":
		return "它不落块，这层衬用不上"
	return ""


## 拆一件：得到它的口或底（换过件的那处，退回的是那个外来零件）；套着的退回背囊。
## 肚里有托付的拆不得。handle 规则 scrap_both 时口底都给。
static func scrap(hand: Dictionary, slot: String, data: Dictionary, opts: Dictionary = {}) -> Dictionary:
	if str(hand.get("quest", "")) != "":
		return OB.fail("肚里有别人的东西，拆不得")
	if slot != "mouth" and slot != "bottom":
		return OB.fail("拆只拆得下口或底")
	var parts: Array = []
	var slots: Array = ["mouth", "bottom"] if bool(opts.get("scrap_both", false)) else [slot]
	for s in slots:
		var p := _part_of(hand, s, data)
		if p.has("error"):
			if s == slot:
				return OB.fail(p["error"])
			continue
		parts.append(p)
	var out_items: Array = []
	if hand.get("inner", null) is Dictionary:
		var back: Dictionary = hand["inner"].duplicate(true)
		back["cell"] = 0
		out_items.append(back)
	var ev := {"k": "拆件", "uid": int(hand["uid"]), "slot": slot}
	return {"ok": true, "error": "", "part": parts[0], "parts": parts, "out": out_items, "events": [ev], "gone": int(hand["uid"])}


static func _part_of(hand: Dictionary, slot: String, data: Dictionary) -> Dictionary:
	var own: Variant = hand.get(slot, null)
	if own is Dictionary:
		return own.duplicate()
	var why := SW.can_detach(hand, slot, data)
	if why != "":
		return {"error": why}
	var base := D.item_def(str(hand["id"]), data)
	var ref := {"from": str(hand["id"]), "abil": FX.main_index(base), "act": 0}
	if bool(hand.get("flaw_off", false)):
		ref["clean"] = true
	return ref


## 倒倒的「换件」服务：拆掉 donor，把它的那处直接装到 hand 上。donor 没了。
static func swap_from(hand: Dictionary, slot: String, donor: Dictionary, data: Dictionary, opts: Dictionary = {}) -> Dictionary:
	if int(hand["uid"]) == int(donor["uid"]):
		return OB.fail("拆了自己就没处装了")
	var s := scrap(donor, slot, data, {})
	if not s["ok"]:
		return s
	var r := swap_part(hand, slot, s["part"], data, opts)
	if not r["ok"]:
		return r
	r["gone"] = int(donor["uid"])
	r["out"] = s["out"]
	r["events"] = s["events"] + r["events"]
	return r


## 开场就有水，主效果又是「水面还没涨才做」：慢件靠这一下在第 6 秒前白拿一记两倍的。
## 原型实跑：第三天石碾子配满衬和早口，八成多对局 9.0 秒数满（03 第 11 节第 1 套）。
static func early_clash(b: Dictionary) -> String:
	if not b["bi"].has("start_water"):
		return ""
	var def: Dictionary = b["def"]
	var abil: Array = def.get("abil", [])
	if abil.is_empty():
		return ""
	if B.conds_of(abil[FX.main_index(def)]).has("before_rise"):
		return "开场就有水，又赶在涨水前加倍，这一下太便宜，不成"
	return ""
