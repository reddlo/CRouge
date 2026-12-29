## 功能系统对外的入口：一局的骨架只调这里。
## 每个操作：旧状态进、新状态出，不改传进来的；做不了的 {"ok":false,"error":给玩家看的一句话}。
## data 省略时读 data/systems/ 和物品表；opts 放提法带来的规则（见 handles.json）。
class_name SysOps
extends RefCounted

const D := preload("res://src/systems/sys_data.gd")
const OB := preload("res://src/systems/ops_belly.gd")
const OP := preload("res://src/systems/ops_parts.gd")
const DT := preload("res://src/systems/ops_dent.gd")
const PL := preload("res://src/systems/planks.gd")
const SW := preload("res://src/systems/swap.gd")


static func _db(data: Dictionary) -> Dictionary:
	return data if not data.is_empty() else D.db()


## 这一天这套系统放开没有。第一局按总纲第 5 节逐天放开，以后各局全开。
static func unlocked(what: String, day: int, first_run: bool, data: Dictionary = {}) -> bool:
	if not first_run:
		return true
	var days: Dictionary = D.rule(_db(data), "unlock_day", {})
	return day >= int(days.get(what, 1))


# ---------- 升档 ----------

## 同名同档两件合成高一档。a 留下（uid 不变），b 没了。
## 两件的外来零件同一处不一样时不合；凹痕并起来超过上限要挑（keep 是留下的凹痕编号）。
static func merge(a: Dictionary, b: Dictionary, keep: Array = [], data: Dictionary = {}, opts: Dictionary = {}) -> Dictionary:
	var db := _db(data)
	var why := _merge_why(a, b, db, opts)
	if why != "":
		return OB.fail(why)
	var out: Dictionary = a.duplicate(true)
	out["tier"] = int(a["tier"]) + 1
	for s in ["mouth", "bottom"]:
		if not out.get(s, null) is Dictionary and b.get(s, null) is Dictionary:
			out[s] = b[s].duplicate()
	if str(out.get("lining", "")) == "":
		out["lining"] = str(b.get("lining", ""))
	why = _count_why(out, db, opts)
	if why != "":
		return OB.fail("After merging: " + why)
	_merge_belly(out, a, b)
	var dents: Variant = _merge_dents(a, b, keep, DT.cap_of(db, opts))
	if dents is String:
		return OB.fail(dents)        # 先让玩家挑痕，再查冲突
	out["dents"] = dents
	out["nights"] = maxi(int(a.get("nights", 0)), int(b.get("nights", 0)))
	out["flaw_off"] = bool(a.get("flaw_off", false)) or bool(b.get("flaw_off", false))
	out["beside"] = _max_map(a.get("beside", {}), b.get("beside", {}))
	# 肚子、凹痕、卸没卸毛病都并完了才复查（审查 功能系统 11）
	why = OP.check_item(out, db)
	if why != "":
		return OB.fail("After merging: " + why)
	var base := D.item_def(str(a["id"]), db)
	var star: Dictionary = base.get("star", {})
	var ev := {"k": "合", "uid": int(a["uid"]), "gone": int(b["uid"]), "tier": out["tier"],
		"star": not star.is_empty() and int(out["tier"]) == int(star.get("tier", 9))}
	if str(b.get("quest", "")) != "":
		ev["quest_moved"] = int(b["uid"])
	return OB.done(out, [ev], {"gone": int(b["uid"])})


static func _merge_why(a: Dictionary, b: Dictionary, db: Dictionary, opts: Dictionary) -> String:
	if bool(opts.get("no_merge", false)):
		return "You can't merge items with the Two-Part Start."
	if int(a.get("uid", -1)) == int(b.get("uid", -2)):
		return "You can't merge an item with itself."
	var da := D.item_def(str(a.get("id", "")), db)
	var dbb := D.item_def(str(b.get("id", "")), db)
	if da.is_empty() or dbb.is_empty():
		return "There is no such item."
	var same := str(a["id"]) == str(b["id"])
	if not same and bool(opts.get("merge_fam_size", false)):
		same = da.get("fam", "") == dbb.get("fam", "") and int(da["cells"]) == int(dbb["cells"])
	if not same:
		return "These aren't the same item."
	if int(a.get("tier", 0)) != int(b.get("tier", 0)):
		return "These are different levels."
	if int(a.get("tier", 0)) >= int(D.rule(db, "tier_max", 3)):
		return "It's already at the top level."
	if bool(a.get("stuck", false)) or bool(b.get("stuck", false)):
		return "There's a late delivery inside, so it can't go up a level."
	if OB.belly_busy(a, db) and (OB.belly_busy(b, db) or str(b.get("quest", "")) != ""):
		return "Both have something inside. Take one out first."
	if str(a.get("quest", "")) != "" and str(b.get("quest", "")) != "":
		return "Both have a delivery inside."
	for s in ["mouth", "bottom"]:
		var pa: Variant = a.get(s, null)
		var pb: Variant = b.get(s, null)
		if pa is Dictionary and pb is Dictionary and JSON.stringify(_no_slot(pa)) != JSON.stringify(_no_slot(pb)):
			return "They have different %ss. Take one off first." % SW.SLOT_CN[s]
	var la := str(a.get("lining", ""))
	var lb := str(b.get("lining", ""))
	if la != "" and lb != "" and la != lb:
		return "They have different pads. Make them match first."
	return ""


## 零件引用比较时不看 slot（旧存档的引用没有这个字段）。
static func _no_slot(ref: Dictionary) -> Dictionary:
	var c: Dictionary = ref.duplicate()
	c.erase("slot")
	return c


static func _count_why(h: Dictionary, db: Dictionary, opts: Dictionary = {}) -> String:
	var m: bool = h.get("mouth", null) is Dictionary
	var bt: bool = h.get("bottom", null) is Dictionary
	var n := int(m) + int(bt) + int(str(h.get("lining", "")) != "")
	var cap := int(opts.get("foreign_max", D.rule(db, "foreign_max", 2)))
	if n > cap:
		return "An item can hold %d parts at most." % cap
	if m and bt and not bool(opts.get("both_parts", false)):
		return "You can't change both the trigger and the effect."
	return ""


## 肚子：托付、套着的那件，连同跟着它们的账（变沉的晚数、加倍、系死）一起搬（审查 功能系统 8）。
static func _merge_belly(out: Dictionary, a: Dictionary, b: Dictionary) -> void:
	var q_from: Dictionary = a if str(a.get("quest", "")) != "" else (b if str(b.get("quest", "")) != "" else {})
	out["quest"] = str(q_from.get("quest", ""))
	for k in ["quest_nights", "quest_double", "stuck"]:
		out.erase(k)
		if not q_from.is_empty() and q_from.has(k):
			out[k] = q_from[k]
	var i_from: Dictionary = a if a.get("inner", null) is Dictionary else (b if b.get("inner", null) is Dictionary else {})
	out["inner"] = i_from["inner"].duplicate(true) if not i_from.is_empty() else null
	out.erase("inner_locked")
	if not i_from.is_empty() and i_from.has("inner_locked"):
		out["inner_locked"] = i_from["inner_locked"]


## 凹痕并起来，同一道只留一道；超过上限按 keep 留，keep 不对就报错。
static func _merge_dents(a: Dictionary, b: Dictionary, keep: Array, cap: int) -> Variant:
	var all: Array = []
	var seen := {}
	for d in a.get("dents", []) + b.get("dents", []):
		var k := DT._key(d)
		if not seen.has(k):
			seen[k] = true
			all.append(d.duplicate() if d is Dictionary else {"id": str(d)})
	if all.size() <= cap:
		return all
	if keep.size() != cap:
		return "That makes more than %d perks. Pick %d to keep." % [cap, cap]
	var out: Array = []
	for d in all:
		if keep.has(str(d.get("id", ""))) and out.size() < cap:
			out.append(d)
	if out.size() != cap:
		return "Those perks don't match. Pick again."
	return out


static func _max_map(x: Dictionary, y: Dictionary) -> Dictionary:
	var out: Dictionary = x.duplicate()
	for k in y:
		out[k] = maxi(int(out.get(k, 0)), int(y[k]))
	return out


# ---------- 转嫁毛病 ----------

## 倒倒把物品上的毛病卸下来，记到一个人名下。people 是状态里的 people（不改原件）。
static func strip_flaw(hand: Dictionary, person: String, people: Dictionary, data: Dictionary = {}) -> Dictionary:
	var db := _db(data)
	var base := D.item_def(str(hand.get("id", "")), db)
	var n := int(base.get("flaw", 0))
	if n == 0:
		return OB.fail("%s has no flaw to fix." % base.get("name", ""))
	if bool(hand.get("flaw_off", false)):
		return OB.fail("It's already fixed.")
	var f: Dictionary = db.get("flaws", {}).get(str(n), {})
	if f.is_empty() or not bool(f.get("open", true)):
		return OB.fail("This flaw can't be fixed.")
	var A := preload("res://src/systems/assemble.gd")
	var FL := preload("res://src/systems/flaw.gd")
	var cur := A.resolve_star(base, int(hand.get("tier", 0)))
	cur["flaw"] = base.get("flaw", "")
	if not FL.strippable(cur, db):
		return OB.fail("The flaw %s can't be fixed." % f.get("name", ""))
	var refuse: Dictionary = D.rule(db, "flaw_refuse_lines", {})
	if D.rule(db, "flaw_refuse", []).has(person):
		return OB.fail(str(refuse.get(person, "%s won't take it." % D.who_show(person))))
	if int(people.get(person, {}).get("flaw", 0)) != 0:
		return OB.fail("%s already has a flaw and can't take another." % D.who_show(person))
	var out: Dictionary = hand.duplicate(true)
	out["flaw_off"] = true
	var ppl: Dictionary = people.duplicate(true)
	var who: Dictionary = ppl.get(person, {}).duplicate()
	who["flaw"] = n
	ppl[person] = who
	return OB.done(out, [{"k": "卸毛病", "uid": int(hand["uid"]), "flaw": n, "to": person}], {"people": ppl})


# ---------- 转发：肚子、零件、凹痕、板材 ----------

static func nest(host: Dictionary, inner: Dictionary, data: Dictionary = {}, opts: Dictionary = {}) -> Dictionary:
	return OB.nest(host, inner, _db(data), opts)

static func take_out(host: Dictionary, data: Dictionary = {}) -> Dictionary:
	return OB.take_out(host, _db(data))

static func accept_quest(host: Dictionary, quest_id: String, day: int, data: Dictionary = {}) -> Dictionary:
	return OB.accept(host, quest_id, day, _db(data))

static func deliver(host: Dictionary, replace: String = "", data: Dictionary = {}, opts: Dictionary = {}) -> Dictionary:
	return OB.deliver(host, replace, _db(data), opts)

static func expire(host: Dictionary, data: Dictionary = {}) -> Dictionary:
	return OB.expire(host, _db(data))

static func swap_part(hand: Dictionary, slot: String, ref: Dictionary, data: Dictionary = {}, opts: Dictionary = {}) -> Dictionary:
	return OP.swap_part(hand, slot, ref, _db(data), opts)

static func swap_from(hand: Dictionary, slot: String, donor: Dictionary, data: Dictionary = {}, opts: Dictionary = {}) -> Dictionary:
	return OP.swap_from(hand, slot, donor, _db(data), opts)

static func scrap(hand: Dictionary, slot: String, data: Dictionary = {}, opts: Dictionary = {}) -> Dictionary:
	return OP.scrap(hand, slot, _db(data), opts)

static func add_dent(hand: Dictionary, ref: Dictionary, replace: String = "", data: Dictionary = {}, opts: Dictionary = {}) -> Dictionary:
	return DT.add_dent(hand, ref, replace, _db(data), opts)

static func after_loss(shelf: Array, info: Dictionary, data: Dictionary = {}, opts: Dictionary = {}) -> Dictionary:
	return DT.after_loss(shelf, info, _db(data), opts)

static func after_night(shelf: Array, data: Dictionary = {}, opts: Dictionary = {}) -> Dictionary:
	return DT.after_night(shelf, _db(data), opts)

static func bond_options(shelf: Array, data: Dictionary = {}) -> Array:
	return DT.bond_options(shelf, _db(data))

static func lay_plank(laid: Array, plank_id: String, seg: int, data: Dictionary = {}, replace: String = "") -> Dictionary:
	return PL.put(laid, plank_id, seg, _db(data), replace)
