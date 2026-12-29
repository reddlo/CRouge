## 肚子上的操作：套、取出、收托付、交货、过期。套和托付抢同一个肚子。
## 全是纯函数：旧物品进，新物品出；做不了的 ok=false，error 是给玩家看的一句话。
extends RefCounted

const D := preload("res://src/systems/sys_data.gd")
const FX := preload("res://src/systems/fx.gd")
const BELLY_ACTS := ["stash", "swallow", "dump"]
const BELLY_ONLY := ["stash", "swallow", "lend", "dump", "puff"]


static func fail(msg: String) -> Dictionary:
	return {"ok": false, "error": msg}


static func done(item: Dictionary, events: Array, extra: Dictionary = {}) -> Dictionary:
	var out := {"ok": true, "error": "", "item": item, "events": events}
	out.merge(extra)
	return out


static func name_of(hand: Dictionary, data: Dictionary) -> String:
	return str(D.item_def(str(hand.get("id", "")), data).get("name", hand.get("id", "")))


## 肚里放着东西吗。托付「一张有余地」写了 belly_free，放着它也算空着。
static func belly_busy(hand: Dictionary, data: Dictionary) -> bool:
	if hand.get("inner", null) is Dictionary:
		return true
	var q := str(hand.get("quest", ""))
	if q == "":
		return false
	if dent_free(hand, data):
		return false
	return not bool(data.get("quests", {}).get(q, {}).get("belly_free", false))


## 凹痕「不算」：肚里装着托付，也能套、能攒、能吞。
static func dent_free(hand: Dictionary, data: Dictionary) -> bool:
	for d in hand.get("dents", []):
		var did: String = str(d.get("id", "")) if d is Dictionary else str(d)
		if bool(data.get("dents", {}).get(did, {}).get("fx", {}).get("belly_free", false)):
			return true
	return false


static func has_part(hand: Dictionary) -> bool:
	return hand.get("mouth", null) is Dictionary or hand.get("bottom", null) is Dictionary \
		or str(hand.get("lining", "")) != ""


## 拼好以后，它的效果里有没有要用肚子的（攒、吞、倒）。
static func uses_belly(hand: Dictionary, data: Dictionary) -> bool:
	var A := preload("res://src/systems/assemble.gd")
	var b := A.build(hand, {}, data)
	if b.has("error"):
		return false
	for ab in b["def"].get("abil", []):
		for a in ab.get("do", []):
			if BELLY_ACTS.has(str(a.get("a", ""))):
				return true
	return false


## 套：小的进大的肚子。只套一层；换过件的认生；宿主自己得接满就响。
static func nest(host: Dictionary, inner: Dictionary, data: Dictionary, opts: Dictionary = {}) -> Dictionary:
	var hb := D.item_def(str(host.get("id", "")), data)
	var ib := D.item_def(str(inner.get("id", "")), data)
	if hb.is_empty() or ib.is_empty():
		return fail("There is no such item.")
	if int(host["uid"]) == int(inner["uid"]):
		return fail("It can't go inside itself.")
	if bool(host.get("stuck", false)):
		return fail("%s has a late delivery inside, so nothing else fits." % hb["name"])
	if int(ib["cells"]) >= int(hb["cells"]) and not bool(opts.get("nest_any_size", false)):
		return fail("%s isn't smaller than %s, so it doesn't fit." % [ib["name"], hb["name"]])
	if belly_busy(host, data):
		return fail("%s already has something inside. Take it out first." % hb["name"])
	if str(hb.get("rain", "ring")) != "ring" and not shakes_self(hb):
		return fail("%s has no timer, so an item inside would never trigger." % hb["name"])
	if uses_belly(host, data) and not dent_free(host, data):
		return fail("%s needs its room to save weight." % hb["name"])
	var why := _inner_ok(inner, ib, data)
	if why != "":
		return fail(why)
	var out: Dictionary = host.duplicate(true)
	var moved: Dictionary = inner.duplicate(true)
	moved["cell"] = 0
	out["inner"] = moved
	return done(out, [{"k": "套", "uid": int(host["uid"]), "inner": int(inner["uid"])}], {"gone": int(inner["uid"])})


## 不接雨的宿主靠自己抖动肚里那件（基础档或 ★ 档有 shake、对象缺省或 self），也让套（物品线转来）。
static func shakes_self(def: Dictionary) -> bool:
	var abils: Array = def.get("abil", []).duplicate()
	if def.get("star") is Dictionary:
		abils += def["star"].get("abil", [])
	for ab in abils:
		for a in ab.get("do", []):
			if str(a.get("a", "")) == "shake" and ["", "self"].has(str(a.get("who", ""))):
				return true
	return false


static func _inner_ok(inner: Dictionary, ib: Dictionary, data: Dictionary) -> String:
	if inner.get("inner", null) is Dictionary or str(inner.get("quest", "")) != "":
		return "%s has something inside already. Only one can go in another." % ib["name"]
	if has_part(inner):
		return "%s has a part on it, so it can't go inside." % ib["name"]
	if bool(inner.get("stuck", false)):
		return "%s has a late delivery inside, so it can't go in." % ib["name"]
	if str(ib.get("rain", "ring")) != "ring":
		return "%s has no timer, so it wouldn't trigger inside." % ib["name"]
	var has_full := false
	var only_belly := true
	for ab in ib.get("abil", []):
		if ab.get("on", "") != "full":
			continue
		has_full = true
		for a in ab.get("do", []):
			if not BELLY_ONLY.has(str(a.get("a", ""))):
				only_belly = false
	if not has_full:
		return "%s does nothing when it triggers, so there's no point." % ib["name"]
	if only_belly:
		# 套着的东西往宿主肚里攒不了（宿主肚里就是它自己），接满只会攒、吞、放债、倒的整场一次不成（审查 规则层 7）
		return "%s needs its own room, so it wouldn't work inside." % ib["name"]
	return ""


## 取出：套着的那件回背囊。托付取不出来。
static func take_out(host: Dictionary, data: Dictionary) -> Dictionary:
	if str(host.get("quest", "")) != "":
		return fail("You can't take a delivery out. Bring it to its owner.")
	var inner: Variant = host.get("inner", null)
	if not inner is Dictionary:
		return fail("There's nothing inside %s." % name_of(host, data))
	var out: Dictionary = host.duplicate(true)
	out["inner"] = null
	var back: Dictionary = inner.duplicate(true)
	back["cell"] = 0
	return done(out, [{"k": "取出", "uid": int(host["uid"]), "inner": int(back["uid"])}], {"out": back})


## 收下一件托付：肚子得空着（套着的、托付的都不行），没长死过。
static func accept(host: Dictionary, quest_id: String, day: int, data: Dictionary) -> Dictionary:
	var q: Dictionary = data.get("quests", {}).get(quest_id, {})
	if q.is_empty():
		return fail("There is no such delivery.")
	if bool(host.get("stuck", false)):
		return fail("%s has a late delivery inside, so nothing else fits." % name_of(host, data))
	if str(host.get("quest", "")) != "" or (host.get("inner", null) is Dictionary and not bool(q.get("belly_free", false))):
		return fail("%s already has something inside. Empty it first." % name_of(host, data))
	if uses_belly(host, data) and not dent_free(host, data):
		return fail("%s needs its room to save weight, so a delivery doesn't fit." % name_of(host, data))
	var out: Dictionary = host.duplicate(true)
	out["quest"] = quest_id
	out["quest_nights"] = 0
	var A := preload("res://src/systems/assemble.gd")
	var OP := preload("res://src/systems/ops_parts.gd")
	var built := A.build(out, {}, data)
	var why := OP.check_item(out, data) if not built.has("error") else ""
	if why != "":
		return fail(why)
	var days := int(q.get("days", 0))
	var ev := {"k": "收托付", "uid": int(host["uid"]), "quest": quest_id, "since": day, "due": day + days if days > 0 else 0}
	return done(out, [ev])


## 交货：托付离开肚子，留下一道凹痕。痕满了要挑一道换掉（replace=凹痕编号），或者 replace="skip" 不留。
static func deliver(host: Dictionary, replace: String, data: Dictionary, opts: Dictionary = {}) -> Dictionary:
	var qid := str(host.get("quest", ""))
	if qid == "":
		return fail("There's no delivery inside %s." % name_of(host, data))
	if bool(host.get("stuck", false)):
		return fail("It's too late to deliver this.")
	var q: Dictionary = data["quests"][qid]
	var out: Dictionary = host.duplicate(true)
	out["quest"] = ""
	out.erase("quest_nights")       # 交货以后变沉的账清零，下一件从头算
	var ev: Array = [{"k": "交货", "uid": int(host["uid"]), "quest": qid}]
	var dent := str(q.get("dent", ""))
	if dent == "" or replace == "skip" or not data.get("dents", {}).has(dent):
		return done(out, ev)
	var DT := preload("res://src/systems/ops_dent.gd")
	var r := DT.add_dent(out, {"id": dent, "from": qid}, replace, data, opts)
	if not r["ok"]:
		if str(r["error"]).begins_with(D.PERKS_FULL):
			return r
		ev.append({"k": "没留痕", "uid": int(host["uid"]), "dent": dent, "why": r["error"]})
		return done(out, ev)
	return done(r["item"], ev + r["events"])


## 过期：效果留着，从此不能升档、不能再装别的。收件人第二天来坐着，那是剧情线的事。
static func expire(host: Dictionary, data: Dictionary) -> Dictionary:
	if str(host.get("quest", "")) == "":
		return fail("There's no delivery inside %s." % name_of(host, data))
	var out: Dictionary = host.duplicate(true)
	out["stuck"] = true
	return done(out, [{"k": "长死", "uid": int(host["uid"]), "quest": str(host["quest"])}])
