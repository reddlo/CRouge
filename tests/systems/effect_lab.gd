## 「真打一场，它确实起了作用」的量具：零件、凹痕、托付、弯法、卸毛病共用。
## 一场 = 我这边一架（宿主摆在某一格，别的格随机）对一架随机的对面，第 5 天。
## 同一架、同一个对面，「装上它」和「不装」各打一场，日志有一处不一样就算它起了作用。
## 对局只由「名字 + 第几场」的 FNV 散列定，不看字典次序，分几片跑结果都一样。
extends RefCounted

const D := preload("res://src/systems/sys_data.gd")
const S := preload("res://src/systems/ops.gd")
const A := preload("res://src/systems/assemble.gd")
const LAB := preload("res://tests/systems/plank_lab.gd")
const DAY := 5
const CELLS := 9


static func cat() -> RefCounted:
	return preload("res://src/rules/catalog.gd").default_catalog()


static func hand(uid: int, id: String, tier: int, cell: int) -> Dictionary:
	return {"uid": uid, "id": id, "tier": tier, "cell": cell, "mouth": null, "bottom": null, "lining": "",
		"inner": null, "quest": "", "dents": [], "nights": 2, "beside": {}, "flaw_off": false}


## 第 n 场的架子：宿主 host_id 摆在 cell（按 n 轮换），其余格随机填；返回 {"shelf": [手里的物品], "host": 下标, "foe": 对面阵容}。
static func setup(key: String, n: int, host_id: String, tier: int, ids: Array, c: RefCounted) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = LAB.fnv("%s#%d" % [key, n])
	var hc := int(c.items[host_id]["cells"])
	var at := 1 + (n * 3) % maxi(1, CELLS - hc + 1)
	var shelf: Array = []
	var cell := 1
	var uid := 10
	var host_i := -1
	while cell <= CELLS:
		if cell == at:
			host_i = shelf.size()
			shelf.append(hand(1, host_id, tier, cell))
			cell += hc
			continue
		var id: String = ids[rng.randi_range(0, ids.size() - 1)]
		var cells := int(c.items[id]["cells"])
		if cell + cells - 1 > CELLS or (cell < at and cell + cells > at):
			cell += 1
			continue
		shelf.append(hand(uid, id, rng.randi_range(0, 2), cell))
		uid += 1
		cell += cells
	var foe := {"cells": CELLS, "money": 5, "ctx": {}, "items": []}
	var fc := 1
	while fc <= CELLS:
		var fid: String = ids[rng.randi_range(0, ids.size() - 1)]
		var fcells := int(c.items[fid]["cells"])
		if fc + fcells - 1 > CELLS:
			break
		foe["items"].append({"id": fid, "tier": rng.randi_range(0, 2), "cell": fc})
		fc += fcells
	return {"shelf": shelf, "host": host_i, "foe": foe}


## 拼一边、打一场，返回日志的文本（比对用）。ctx 给 Assemble（quests、opts、past_item）。
static func fight(shelf: Array, foe: Dictionary, ctx: Dictionary, c: RefCounted) -> String:
	var cx: Dictionary = ctx.duplicate()
	cx["day"] = DAY
	var sd := A.side(shelf, ctx.get("planks", []), cx)
	var me := {"cells": CELLS, "money": 5, "ctx": {"nights": 2, "losses": 1, "delivered": 1, "spent": 10},
		"items": sd["items"], "planks": sd["planks"]}
	var f: Dictionary = foe.duplicate(true)
	var mods: Dictionary = sd.get("mods", {})
	if mods.has("arms"):
		me["arms"] = mods["arms"]
	if mods.has("foe_calls_need"):
		f["calls_need"] = int(mods["foe_calls_need"])
	var line: int = int(c.rules["water_line"][DAY - 1])
	var r: Dictionary = preload("res://src/rules/battle.gd").run(me, f, {"line": line, "log": true, "catalog": c})
	if r.has("error"):
		return "ERROR:" + str(r["error"])
	return JSON.stringify(r.get("log", []))


## 「装上」和「不装」打出来不一样，而且装上的那场没出错。
static func differs(with_log: String, without_log: String) -> bool:
	return not with_log.begins_with("ERROR") and not without_log.begins_with("ERROR") and with_log != without_log


## 把一样东西装到宿主上。kind：part、dent、quest、handle。返回 {"ok", "shelf", "ctx"}（都是新的）。
static func apply(kind: String, id: String, shelf: Array, hi: int, c: RefCounted) -> Dictionary:
	var db := D.db()
	var out: Array = shelf.duplicate(true)
	var host: Dictionary = out[hi]
	var ctx := {}
	var r := {}
	match kind:
		"part":
			var slot := str(db["parts"][id]["slot"])
			r = S.swap_part(host, slot, {"part": id})
		"dent":
			r = S.add_dent(host, {"id": id, "with": _partner(id, out, hi, c)} if id in ["shu", "rang", "nian"] else {"id": id})
			if id == "busuan" and r.get("ok", false):
				out[hi] = r["item"]
				var nested := _nest_any(out, hi, c, false)
				if nested.is_empty():
					return {"ok": false, "error": "装着托付再套不进东西"}
				return {"ok": true, "shelf": nested, "ctx": {"quests": [{"id": "changding", "uid": int(host["uid"]), "since": 3}]}}
		"quest":
			r = S.accept_quest(host, id, 3)
			if r.get("ok", false):
				r["item"]["quest_nights"] = 2
				ctx["quests"] = [{"id": id, "uid": int(host["uid"]), "since": 3}]
				ctx["past_item"] = str(out[(hi + 1) % out.size()]["id"])
		"handle":
			var rule: Dictionary = {}
			for h in db["handles"].values():
				if str(h["id"]) == id:
					rule = h.get("rule", {})
			ctx["opts"] = rule
			return {"ok": true, "shelf": out, "ctx": ctx}
	if not r.get("ok", false):
		return {"ok": false, "error": str(r.get("error", ""))}
	out[hi] = r["item"]
	return {"ok": true, "shelf": out, "ctx": ctx}


## 认熟那三种痕要一位搭档：熟、让挨着它的外侧（或里侧）那件；念要一件不挨着的。
static func _partner(id: String, shelf: Array, hi: int, c: RefCounted) -> String:
	var NB := preload("res://src/systems/neighbors.gd")
	var h: Dictionary = shelf[hi]
	var o := NB.outer_of(h, shelf, D.db())
	var i := NB.inner_of(h, shelf, D.db())
	if id == "nian":
		for x in shelf:
			if int(x["uid"]) != int(h["uid"]) and x != o and x != i:
				return str(x["id"])
		return str(h["id"])
	if not o.is_empty():
		return str(o["id"])
	return str(i.get("id", h["id"]))


## 找见证：按编号次序试宿主、试场次，头一个「装上和不装打得不一样」的。找不到返回 {}。
static func witness(kind: String, id: String, ids: Array, c: RefCounted, hosts_max: int = 8, tries: int = 12) -> Dictionary:
	var tried := 0
	for host_id in ids:
		for tier in [1, 2]:
			var first := true
			for n in range(tries):
				var st := setup("%s:%s:%s" % [kind, id, host_id], n, host_id, tier, ids, c)
				if st["host"] < 0:
					continue
				var base_shelf: Array = st["shelf"]
				var ctx0 := base_ctx(kind, id)
				base_shelf = prepare(kind, id, base_shelf, st["host"], c)
				if base_shelf.is_empty():
					break
				var w := apply(kind, id, base_shelf, st["host"], c)
				if not w["ok"]:
					break
				if first:
					tried += 1
					first = false
				var with_log := fight(w["shelf"], st["foe"], w["ctx"], c)
				var without_log := fight(base_shelf, st["foe"], ctx0, c)
				if differs(with_log, without_log):
					return {"host": host_id, "tier": tier, "n": n}
			if tried >= hosts_max:
				return {}
	return {}


## 重打见证场：还是不一样就算过。
static func replay(kind: String, id: String, w: Dictionary, ids: Array, c: RefCounted) -> bool:
	var st := setup("%s:%s:%s" % [kind, id, w["host"]], int(w["n"]), str(w["host"]), int(w["tier"]), ids, c)
	if st["host"] < 0:
		return false
	var base_shelf: Array = st["shelf"]
	base_shelf = prepare(kind, id, base_shelf, st["host"], c)
	if base_shelf.is_empty():
		return false
	var r := apply(kind, id, base_shelf, st["host"], c)
	if not r["ok"]:
		return false
	return differs(fight(r["shelf"], st["foe"], r["ctx"], c), fight(base_shelf, st["foe"], base_ctx(kind, id), c))


## 「不装」那一场的 ctx：弯里弯比的是「全力」，所以不装那场也得允许同大小套着（不然那场直接出错）。
static func base_ctx(kind: String, id: String) -> Dictionary:
	if kind == "handle" and id == "tao":
		return {"opts": {"nest_any_size": true}}
	if kind == "dent" and id == "busuan":
		return {"quests": [{"id": "changding", "uid": 1, "since": 3}]}
	return {}


## 有几样要先摆好才看得出：弯里弯、旧棉袄（容）要宿主肚里套着东西；「不算」要宿主肚里先有一件托付。
## 返回「不装」那一架；摆不出来返回空。
static func prepare(kind: String, id: String, shelf: Array, hi: int, c: RefCounted) -> Array:
	if (kind == "handle" and id == "tao") or (kind == "part" and id == "c05"):
		return _nest_any(shelf, hi, c, kind == "handle")
	if kind == "dent" and id == "busuan":
		var out: Array = shelf.duplicate(true)
		var r := S.accept_quest(out[hi], "changding", 3)
		if not r.get("ok", false):
			return []
		out[hi] = r["item"]
		return out
	return shelf


## 弯里弯要宿主肚里套着东西：把它里侧那件（没有就外侧）套进去，看的是「全力」那一下。
static func _nest_any(shelf: Array, hi: int, c: RefCounted, any_size: bool = true) -> Array:
	var out: Array = shelf.duplicate(true)
	for j in range(out.size()):
		if j == hi:
			continue
		var r := S.nest(out[hi], out[j], {}, {"nest_any_size": any_size})
		if r.get("ok", false):
			out[hi] = r["item"]
			out.remove_at(j)
			return out
	return []
