## 把手里的一件物品（契约四）拼成战斗阵容里的一件（契约三）。
## 纯函数：不改传进来的东西，不碰节点、时间、随机。
## 次序写死：★档 → 卸掉的毛病 → 口 → 底 → 衬 → 托付 → 凹痕 → 挨着谁。理由见 03 文档第 2.3 节。
class_name Assemble
extends RefCounted

const D := preload("res://src/systems/sys_data.gd")
const FX := preload("res://src/systems/fx.gd")
const SW := preload("res://src/systems/swap.gd")
const FL := preload("res://src/systems/flaw.gd")
const NB := preload("res://src/systems/neighbors.gd")


## ctx：{"day","quests":[{id,uid,since,due}],"shelf":[手里的物品],"past":{原来那件的编号}}
## 返回战斗里的一件；出错时只有 {"error": 一句话}。
static func item(hand: Dictionary, ctx: Dictionary = {}, data: Dictionary = {}) -> Dictionary:
	var db := data if not data.is_empty() else D.db()
	var built := build(hand, ctx, db)
	if built.has("error"):
		return {"error": built["error"]}
	return built["bi"]


## 一边的阵容：架上 cell>0 的每件拼好，附上板材和一边的开关。
static func side(shelf: Array, planks: Array, ctx: Dictionary, data: Dictionary = {}) -> Dictionary:
	var db := data if not data.is_empty() else D.db()
	var c := ctx.duplicate()
	c["shelf"] = shelf
	var items: Array = []
	var mods := {}
	var errors: Array = []
	for hand in shelf:
		if int(hand.get("cell", 0)) <= 0:
			continue
		var b := build(hand, c, db)
		if b.has("error"):
			errors.append(b["error"])
			continue
		items.append(b["bi"])
		for k in b["side"]:
			mods[k] = maxi(int(mods.get(k, 0)), int(b["side"][k]))
	var PL := preload("res://src/systems/planks.gd")
	mods.merge(PL.side_mods(planks, db), true)
	if ctx.get("opts", {}).has("arms"):
		mods["arms"] = ctx["opts"]["arms"]
	var out := {"items": items, "planks": PL.lay(planks, int(ctx.get("day", 1)), db), "mods": mods}
	if not errors.is_empty():
		out["errors"] = errors
	return out


## 完整的拼装过程，给 side() 和测试用：{"def","bi","side"} 或 {"error"}。def 里带着 _main 记号。
static func build(hand: Dictionary, ctx: Dictionary, db: Dictionary) -> Dictionary:
	var base := D.item_def(str(hand.get("id", "")), db)
	if base.is_empty():
		return {"error": "There is no item %s." % hand.get("id", "")}
	var tier := clampi(int(hand.get("tier", 0)), 0, 3)
	var b := {"_db": db, "def": resolve_star(base, tier), "bi": {"id": hand["id"], "tier": tier,
		"cell": int(hand.get("cell", 0))}, "side": {}, "base_secs": int(base.get("secs", 5))}
	FX.pin_main(b["def"])       # 主效果的下标一开始就记死（审查 break should 4）
	if bool(hand.get("flaw_off", false)):
		FL.strip(b["def"], int(base.get("flaw", 0)), db)
	var err := _parts(b, hand, db)
	if err != "":
		return {"error": err}
	_quest(b, hand, ctx, db)
	_dents(b, hand, ctx, db)
	_handle(b, hand, ctx.get("opts", {}))
	_finish(b, hand, base, tier, db)
	return b


## 弯法带来的规矩（handles.json 的 rule，骨架放进 ctx.opts）。
static func _handle(b: Dictionary, hand: Dictionary, opts: Dictionary) -> void:
	if opts.is_empty():
		return
	var empty := not (hand.get("inner", null) is Dictionary) and str(hand.get("quest", "")) == ""
	if int(opts.get("nap_empty", 0)) > 0 and empty:
		FX.apply(b, {"add_abil": [{"on": "start", "do": [{"a": "lid", "who": "self", "v": int(opts["nap_empty"])}]}]}, {})
	if bool(opts.get("nail_all", false)):
		b["bi"]["nailed"] = true
	var inner: Variant = hand.get("inner", null)
	if not inner is Dictionary:
		return
	var host_cells := int(b["def"].get("cells", 1))
	var inner_cells := int(D.item_def(str(inner.get("id", "")), b["_db"]).get("cells", 1))
	if bool(opts.get("nest_any_size", false)):
		b["bi"]["inner_any"] = true          # 引擎见了才跳过「内件要比宿主小」的检查（审查 规则层 0）
	if bool(opts.get("nest_full", false)):
		# 全力，但大的套进小的按宿主格数 ÷ 内件格数折（三格套进一格只出三成多）
		b["bi"]["inner_pct"] = mini(100, 100 * host_cells / maxi(1, inner_cells))


## ★档：到了那一档就换成另一套效果，校准系数相乘，标签并上。结果里不再有 star。
static func resolve_star(base: Dictionary, tier: int) -> Dictionary:
	var def: Dictionary = base.duplicate(true)
	var star: Variant = def.get("star", null)
	def.erase("star")
	if star is Dictionary and tier >= int(star.get("tier", 9)):
		if star.has("abil"):
			def["abil"] = star["abil"].duplicate(true)
		def["tune"] = int(def.get("tune", 100)) * int(star.get("tune", 100)) / 100
		def["tags"] = FX._union_tags(str(def.get("tags", "")), str(star.get("tags", "")))
	return def


static func _parts(b: Dictionary, hand: Dictionary, db: Dictionary) -> String:
	for slot in ["mouth", "bottom"]:
		var ref: Variant = hand.get(slot, null)
		if not ref is Dictionary:
			continue
		var spec := SW.resolve(ref, slot, db)
		if not spec["ok"]:
			return spec["error"]
		if slot == "mouth":
			SW.put_mouth(b["def"], spec, db)
		else:
			SW.put_bottom(b["def"], spec, db)
	var lining := str(hand.get("lining", ""))
	if lining != "":
		var spec := SW.resolve({"part": lining}, "lining", db)
		if not spec["ok"]:
			return spec["error"]
		FX.apply(b, spec["fx"], {})
	return ""


## 托付：在肚里时的效果，加上「捎着会变沉」（quest_grow）。
static func _quest(b: Dictionary, hand: Dictionary, ctx: Dictionary, db: Dictionary) -> void:
	var qid := str(hand.get("quest", ""))
	if qid == "":
		return
	var q: Dictionary = db.get("quests", {}).get(qid, {})
	if q.is_empty():
		return
	var nights := quest_nights(hand, ctx)
	b["bi"]["belly"] = int(b["bi"].get("belly", 100)) + quest_grow(hand, nights, db)
	var env := {"partner": D.item_def(str(ctx.get("past_item", "")), db)}
	FX.apply(b, q.get("fx", {}), env)
	b["bi"]["ctx"] = {"nights": nights}


## 变沉：按上架压过的晚数，第一晚 +5，第二晚再 +10，第三晚起再 +20（11 第 7 节）。
## 过期长死以后退回 quest_stuck_belly − 100（108 就是 +8），效果留着。
static func quest_grow(hand: Dictionary, nights: int, db: Dictionary) -> int:
	if bool(hand.get("stuck", false)):
		return int(D.rule(db, "quest_stuck_belly", 108)) - 100
	var steps: Array = D.rule(db, "quest_grow_steps", [5, 10, 20])
	var g := 0
	for i in range(nights):
		g += int(steps[mini(i, steps.size() - 1)])
	return g


## 这件托付上架压过几晚：手里那件的 quest_nights（after_night 每晚给架上捎着托付的加一）。
## 老存档没有这个字段时，退回「今天 − 收下那天」。
static func quest_nights(hand: Dictionary, ctx: Dictionary) -> int:
	if hand.has("quest_nights"):
		return int(hand["quest_nights"])
	for q in ctx.get("quests", []):
		if int(q.get("uid", -1)) == int(hand.get("uid", -2)):
			return maxi(0, int(ctx.get("day", 1)) - int(q.get("since", ctx.get("day", 1))))
	return 0


## 同一种痕在一件身上只生效一道（两位「熟人」不叠两份快）。
static func _dents(b: Dictionary, hand: Dictionary, ctx: Dictionary, db: Dictionary) -> void:
	var done := {}
	for d in hand.get("dents", []):
		var ref: Dictionary = d if d is Dictionary else {"id": str(d)}
		if done.has(str(ref.get("id", ""))):
			continue
		var dent: Dictionary = db.get("dents", {}).get(str(ref.get("id", "")), {})
		if dent.is_empty():
			continue
		var env := NB.env_for(hand, ref, ctx, db)
		var fx: Dictionary = NB.pick_fx(dent, env)
		if not fx.is_empty():
			FX.apply(b, fx, env)
			done[str(ref.get("id", ""))] = true


## 收尾：肚子倍率封顶、套着的那件、要不要带 def。
static func _finish(b: Dictionary, hand: Dictionary, base: Dictionary, tier: int, db: Dictionary) -> void:
	var bi: Dictionary = b["bi"]
	if bi.has("belly"):
		bi["belly"] = mini(int(bi["belly"]), int(D.rule(db, "belly_cap", 160)))
	var inner: Variant = hand.get("inner", null)
	if inner is Dictionary:
		bi["inner"] = {"id": inner["id"], "tier": int(inner.get("tier", 0))}
	var plain := resolve_star(base, tier)
	var out: Dictionary = b["def"].duplicate(true)
	out.erase("_main")
	out.erase("_mk")
	if JSON.stringify(plain) != JSON.stringify(out):
		out["main_abil"] = int(b["def"]["_main"])
		bi["def"] = ints(out)


## JSON 读进来的数都是小数；拼出去的定义一律换回整数（规则层全整数）。
static func ints(v: Variant) -> Variant:
	if v is float and v == floorf(v):
		return int(v)
	if v is Array:
		var out: Array = []
		for x in v:
			out.append(ints(x))
		return out
	if v is Dictionary:
		var out := {}
		for k in v:
			out[k] = ints(v[k])
		return out
	return v
