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
		return OB.fail("You can only change the trigger, the effect or the pad.")
	var why := SW.can_detach(hand, slot, data)
	if why != "":
		return OB.fail(why)
	var spec := SW.resolve(ref, slot, data)
	if not spec["ok"]:
		return OB.fail(spec["error"])
	if spec.get("flaw", 0) != 0:
		return OB.fail("This part has a flaw. Get Flip to fix it first.")
	why = SW.check_count(hand, slot, data, opts)
	if why != "":
		return OB.fail(why)
	var out: Dictionary = hand.duplicate(true)
	var returned: Variant = _old(hand, slot)
	if slot == "lining":
		out["lining"] = str(ref["part"]) if ref.has("part") else ""
		if not ref.has("part"):
			return OB.fail("You can only get pads at Flip's Shop.")
	else:
		out[slot] = ref.duplicate()
	why = _check_built(out, slot, spec, data)
	if why != "":
		return OB.fail(why)
	if str(out.get("quest", "")) != "":
		# 装着委托时也要按「交掉委托以后」的样子查一遍：委托（例如「装满先等着」）放行的组合，交了以后会变成永远不触发（审查三 12）
		var bare: Dictionary = out.duplicate(true)
		bare["quest"] = ""
		why = _check_built(bare, slot, spec, data)
		if why != "":
			return OB.fail("After the delivery: " + why)
	var ev := {"k": "换件", "uid": int(hand["uid"]), "slot": slot, "part": spec["name"]}
	return OB.done(out, [ev], {"returned": returned})


static func _old(hand: Dictionary, slot: String) -> Variant:
	if slot == "lining":
		var l := str(hand.get("lining", ""))
		return {"part": l} if l != "" else null
	var r: Variant = hand.get(slot, null)
	if not r is Dictionary:
		return null
	var back: Dictionary = r.duplicate()
	if not back.has("part"):
		back["slot"] = slot
	return back


## 装上以后整件拼一遍，看主效果的口和底配不配、衬用不用得上、肚子冲不冲突。
static func _check_built(out: Dictionary, slot: String, spec: Dictionary, data: Dictionary) -> String:
	if slot == "lining":
		var A := preload("res://src/systems/assemble.gd")
		var b := A.build(out, {}, data)
		if b.has("error"):
			return str(b["error"])
		var early := early_clash(b)
		return early if early != "" else _lining_ok(spec, D.item_def(str(out["id"]), data))
	return check_item(out, data)


## 一件物品整件拼一遍看成不成立：开场有水撞早口、挡口没沿、口底配不配、肚子冲不冲突。
## 换件、合档、收托付、交货留痕、加痕以后都跑它（审查 break must 2、should 3）。
static func check_item(out: Dictionary, data: Dictionary) -> String:
	var why := _check_raw(out, data)
	if why == "":
		return ""
	# 物品原装本来就这么写的（同名同档的光身子也报同一句），不算玩家装出来的冲突（审查二 骨架 11）
	var bare := {"uid": int(out.get("uid", 0)), "id": out.get("id", ""), "tier": int(out.get("tier", 0)), "cell": 0}
	if _check_raw(bare, data) == why:
		return ""
	return why


static func _check_raw(out: Dictionary, data: Dictionary) -> String:
	var A := preload("res://src/systems/assemble.gd")
	var b := A.build(out, {}, data)
	if b.has("error"):
		return str(b["error"])
	var def: Dictionary = b["def"]
	var early := early_clash(b)
	if early != "":
		return early
	var abil: Array = def.get("abil", [])
	var main: Dictionary = abil[FX.main_index(def)] if not abil.is_empty() else {}
	if str(main.get("on", "")) == "block" and not str(b["bi"].get("tags", "") + def.get("tags", "")).contains("沿"):
		return "It has no Wall, so this trigger would never go off."
	var why := SW.check_pair(B.mouth_of(main), main.get("do", []), def, data)
	if why != "":
		return why
	if OB.belly_busy(out, data) and OB.uses_belly(out, data):
		return "There's something inside, and this effect needs that room."
	return ""


static func _lining_ok(spec: Dictionary, base: Dictionary) -> String:
	var fx: Dictionary = spec.get("fx", {})
	var mode := str(base.get("rain", "ring"))
	var touches_rain := fx.has("rain") or fx.has("secs_pct") or (fx.get("set", {}) as Dictionary).has("speed") \
		or (fx.get("set", {}) as Dictionary).has("start_water")
	if mode == "none" and touches_rain:
		return "It has no timer, so this pad does nothing."
	if str(fx.get("tags", "")).contains("容") and int(base.get("cells", 1)) < 2:
		return "A 1-slot item can't hold anything, so this pad does nothing."
	if (fx.has("seg") or fx.has("shape") or fx.has("convert")) and FX.main_shape(base) == "":
		return "It doesn't drop pieces, so this pad does nothing."
	var shares := 0
	for a in FX.main_do(base):
		if a.has("share"):
			shares += 1
	if (fx.has("swap_shares") or fx.has("act_pct") or fx.has("reverse")) and shares < 2:
		return "It only does one thing, so this pad does nothing."
	return ""


## 拆一件：得到它的口或底（换过件的那处，退回的是那个外来零件）；套着的退回背囊。
## 肚里有托付的拆不得。handle 规则 scrap_both 时口底都给。
static func scrap(hand: Dictionary, slot: String, data: Dictionary, opts: Dictionary = {}) -> Dictionary:
	if str(hand.get("quest", "")) != "":
		return OB.fail("There's a delivery inside, so you can't take it apart.")
	if slot != "mouth" and slot != "bottom":
		return OB.fail("You can only take off the trigger or the effect.")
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
		var back: Dictionary = own.duplicate()
		if not back.has("part"):
			back["slot"] = slot          # 拆下来的口记着是口（审查 功能系统 4）
		return back
	var why := SW.can_detach(hand, slot, data)
	if why != "":
		return {"error": why}
	var base := D.item_def(str(hand["id"]), data)
	var ref := {"from": str(hand["id"]), "abil": FX.main_index(base), "act": 0, "slot": slot}
	if bool(hand.get("flaw_off", false)):
		ref["clean"] = true
	return ref


## 倒倒的「换件」服务：拆掉 donor，把它的那处直接装到 hand 上。donor 没了。
static func swap_from(hand: Dictionary, slot: String, donor: Dictionary, data: Dictionary, opts: Dictionary = {}) -> Dictionary:
	if int(hand["uid"]) == int(donor["uid"]):
		return OB.fail("You can't take an item apart for itself.")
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


## 开场就有水（开场水、开场敞开、肚子改小），主效果又是「涨水前才出力」或「只在开场」：
## 慢件靠这一下在第 6 秒前白拿一记。三条绕路一起堵（审查 break must 2）。
static func early_clash(b: Dictionary) -> String:
	var def: Dictionary = b["def"]
	var abil: Array = def.get("abil", [])
	if abil.is_empty():
		return ""
	var main: Dictionary = abil[FX.main_index(def)]
	var early_mouth := B.conds_of(main).has("before_rise") or str(main.get("on", "")) == "start"
	if not early_mouth:
		return ""
	if _wet_start(b):
		return "That is too much at the start for one item."
	return ""


static func _wet_start(b: Dictionary) -> bool:
	if b["bi"].has("start_water"):
		return true
	var def: Dictionary = b["def"]
	var base_secs := int(b.get("base_secs", def.get("secs", 5)))
	if int(def.get("secs", base_secs)) < base_secs:
		return true
	for ab in def.get("abil", []):
		if str(ab.get("on", "")) != "start":
			continue
		for a in ab.get("do", []):
			if str(a.get("a", "")) == "open" and str(a.get("who", "")) == "self":
				return true
	return false
