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
		return fail("物品表里找不到这件")
	if int(host["uid"]) == int(inner["uid"]):
		return fail("不能放进自己里面")
	if bool(host.get("stuck", false)):
		return fail("「%s」里面有过期的委托，放不了别的" % hb["name"])
	if int(ib["cells"]) >= int(hb["cells"]) and not bool(opts.get("nest_any_size", false)):
		return fail("「%s」不比「%s」小，套不进去" % [ib["name"], hb["name"]])
	if belly_busy(host, data):
		return fail("「%s」里面已经装着东西，先取出来" % hb["name"])
	if str(hb.get("rain", "ring")) != "ring" and not shakes_self(hb):
		return fail("「%s」不靠装水触发，放进去的物品永远不会触发" % hb["name"])
	if uses_belly(host, data) and not dent_free(host, data):
		return fail("「%s」里面要存东西，放不进去" % hb["name"])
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
		return "「%s」里面还装着东西，只能放一层" % ib["name"]
	if has_part(inner):
		return "「%s」装过配件，放不进别的物品里" % ib["name"]
	if bool(inner.get("stuck", false)):
		return "「%s」里面有过期的委托，放不进去" % ib["name"]
	if str(ib.get("rain", "ring")) != "ring":
		return "「%s」不靠装水触发，放进去也不会触发" % ib["name"]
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
		return "「%s」触发时没有效果，放进去没用" % ib["name"]
	if only_belly:
		# 套着的东西往宿主肚里攒不了（宿主肚里就是它自己），接满只会攒、吞、放债、倒的整场一次不成（审查 规则层 7）
		return "「%s」要用到里面的空间，放进去没用" % ib["name"]
	return ""


## 取出：套着的那件回背囊。托付取不出来。
static func take_out(host: Dictionary, data: Dictionary) -> Dictionary:
	if str(host.get("quest", "")) != "":
		return fail("委托取不出来，只能交给收件人")
	var inner: Variant = host.get("inner", null)
	if not inner is Dictionary:
		return fail("「%s」里面没有东西" % name_of(host, data))
	var out: Dictionary = host.duplicate(true)
	out["inner"] = null
	var back: Dictionary = inner.duplicate(true)
	back["cell"] = 0
	return done(out, [{"k": "取出", "uid": int(host["uid"]), "inner": int(back["uid"])}], {"out": back})


## 收下一件托付：肚子得空着（套着的、托付的都不行），没长死过。
static func accept(host: Dictionary, quest_id: String, day: int, data: Dictionary) -> Dictionary:
	var q: Dictionary = data.get("quests", {}).get(quest_id, {})
	if q.is_empty():
		return fail("没有这个委托")
	if bool(host.get("stuck", false)):
		return fail("「%s」里面有过期的委托，放不了别的" % name_of(host, data))
	if str(host.get("quest", "")) != "" or (host.get("inner", null) is Dictionary and not bool(q.get("belly_free", false))):
		return fail("「%s」里面已经装着东西，先腾出来" % name_of(host, data))
	if uses_belly(host, data) and not dent_free(host, data):
		return fail("「%s」里面要存东西，放不下委托" % name_of(host, data))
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
		return fail("「%s」里面没有委托" % name_of(host, data))
	if bool(host.get("stuck", false)):
		return fail("过期了，交不出去了")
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
		if str(r["error"]).begins_with("痕满了"):
			return r
		ev.append({"k": "没留痕", "uid": int(host["uid"]), "dent": dent, "why": r["error"]})
		return done(out, ev)
	return done(r["item"], ev + r["events"])


## 过期：效果留着，从此不能升档、不能再装别的。收件人第二天来坐着，那是剧情线的事。
static func expire(host: Dictionary, data: Dictionary) -> Dictionary:
	if str(host.get("quest", "")) == "":
		return fail("「%s」里面没有委托" % name_of(host, data))
	var out: Dictionary = host.duplicate(true)
	out["stuck"] = true
	return done(out, [{"k": "长死", "uid": int(host["uid"]), "quest": str(host["quest"])}])
