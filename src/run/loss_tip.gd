class_name RunLossTip
## 输了以后失败框里那一句「可以试试：……」（第七轮试玩：只告诉我对面谁厉害，没告诉我我哪儿错了）。
## 照这一场真发生的事挑一条，先后是：挪到外侧、能合成、空格能挂、配件没装 / 大物品里空着、最出力的再升一级。
## 两行：头一行说做什么，第二行说为什么（换行符隔开）。
## 数全取自这场的结算；挪到外侧那条真把架子挪过去再打一遍，只有更重才说（不给照做以后更差的主意）。
## 第八晚输了（这一局完了）不给，赢了不给，由调用方管；第八晚钉子没崩光另有一句 nails()。

const SEG := ["", "Inner", "Middle", "Outer"]


static func tip(s: Dictionary, me: Dictionary, foe: Dictionary, opts: Dictionary, res: Dictionary) -> String:
	return str(plan(s, me, foe, opts, res).get("text", ""))


## 跟 tip 一样，多给是哪一条、照做要动哪几件（试算脚本照它改架子再打一遍）：{kind, text, …}。
static func plan(s: Dictionary, me: Dictionary, foe: Dictionary, opts: Dictionary, res: Dictionary) -> Dictionary:
	var log: Array = res.get("log", [])
	var mine := _mine(s, me, log)
	var ctx := {"foe": foe, "opts": opts, "before": int(res.get("pressure", [0, 0])[0])}
	var p := _move_out(s, me, foe, opts, res, mine)
	if p.is_empty():
		p = _merge(s, ctx)
	if p.is_empty():
		p = _hang(s, ctx)
	if p.is_empty():
		p = _unused(s, ctx)
	return p if not p.is_empty() else _level(s, mine, log)


## 照做一遍再打同一场：我方重出 5% 以上才算数（别给照做以后更差的主意）。apply 对副本动手，返回空串表示做成了。
static func _pays(s: Dictionary, ctx: Dictionary, apply: Callable) -> bool:
	if ctx.is_empty():
		return true   # 试算脚本单独查某一条时不带场面，照规则给
	var trial: Dictionary = s.duplicate(true)
	if str(apply.call(trial)) != "":
		return false
	var again := RunBattle.run(RunFoes.my_side(trial), ctx["foe"], ctx["opts"])
	if again.has("error"):
		return false
	var before := int(ctx["before"])
	return (int(again.get("pressure", [0, 0])[0]) - before) * 20 >= maxi(20, before)


## 我方每件：{uid, cell, name, n（这场自己放下的总重）, segs{段: 重}}，按 n 从大到小。
static func _mine(s: Dictionary, me: Dictionary, log: Array) -> Array:
	var by_ref := {}
	for u in me.get("items", []):
		var cell := int(u["cell"])
		var h := _at_cell(s, cell)
		by_ref["0:%d" % cell] = {"uid": int(h.get("uid", 0)), "cell": cell, "cells": RunShelf.cells_of(h) if not h.is_empty() else 1,
			"name": str(RunData.item(str(u["id"])).get("name", u["id"])), "n": 0, "segs": {}}
	for e in log:
		if str(e.get("k", "")) != "落" or not by_ref.has(str(e.get("s", ""))):
			continue
		var o := str(e.get("o", ""))
		if o.ends_with("气") or not o.begins_with("0/"):
			continue
		var r: Dictionary = by_ref[str(e["s"])]
		var seg := int(o.split("/")[1])
		r["n"] = int(r["n"]) + int(e.get("n", 0))
		r["segs"][seg] = int(r["segs"].get(seg, 0)) + int(e.get("n", 0))
	var out: Array = by_ref.values().filter(func(r): return int(r["n"]) > 0)
	out.sort_custom(func(a, b): return int(a["n"]) > int(b["n"]))
	return out


static func _at_cell(s: Dictionary, cell: int) -> Dictionary:
	for h in s["shelf"]:
		if int(h["cell"]) == cell:
			return h
	return {}


static func _main_seg(r: Dictionary) -> int:
	var best := 0
	for seg in r["segs"]:
		if best == 0 or int(r["segs"][seg]) > int(r["segs"][best]):
			best = int(seg)
	return best


## 1. 出力前三的一件大多落在内侧或中间，外侧倍数更大、挪得过去：真挪过去再打一遍，我方更重才说。
static func _move_out(s: Dictionary, me: Dictionary, foe: Dictionary, opts: Dictionary, res: Dictionary, mine: Array) -> Dictionary:
	var arms: Array = me.get("arms", RunRules.arms(s))
	if arms.size() < 3:
		return {}
	var cells := RunRules.shelf_cells(s)
	var per := int(RunData.rules()["cells_per_seg"])
	var outer_first := 2 * per + 1
	if cells < outer_first:
		return {}   # 架子还没长到外侧
	var before := int(res.get("pressure", [0, 0])[0])
	var best := {}
	for r in mine.slice(0, 3):
		var seg := _main_seg(r)
		if seg < 1 or seg > 2 or int(r["uid"]) == 0:
			continue
		if float(r["segs"][seg]) < float(r["n"]) * 0.6 or int(arms[2]) <= int(arms[seg - 1]):
			continue
		for cell in range(outer_first, cells - int(r["cells"]) + 2):
			var trial: Dictionary = s.duplicate(true)
			if RunShelf.move(trial, int(r["uid"]), cell) != "":
				continue
			var again := RunBattle.run(RunFoes.my_side(trial), foe, opts)
			if again.has("error"):
				continue
			var gain := int(again.get("pressure", [0, 0])[0]) - before
			if gain * 20 >= maxi(20, before) and (best.is_empty() or gain > int(best["gain"])):   # 至少重出 5%，太小的不算
				best = {"gain": gain, "name": r["name"], "seg": seg, "cell": cell, "uid": int(r["uid"])}
	if best.is_empty():
		return {}
	return {"kind": "move", "uid": best["uid"], "cell": best["cell"], "gain": best["gain"],
		"text": "Try this: move %s to slot %d (Outer x%d).\nThis fight it dropped mostly in %s x%d." % [best["name"], int(best["cell"]),
		int(arms[2]), SEG[int(best["seg"])], int(arms[int(best["seg"]) - 1])]}


## 2. 架上和背包里有能合成升级的一对。
static func _merge(s: Dictionary, ctx: Dictionary = {}) -> Dictionary:
	for h in s["shelf"] + s["bag"]:
		var ps: Array = RunSys.merge_partners(s, int(h["uid"]))
		if not ps.is_empty() and _pays(s, ctx, func(t): return RunSys.merge(t, int(h["uid"]), int(ps[0]), [])):
			return {"kind": "merge", "a": int(h["uid"]), "b": int(ps[0]) if not ps[0] is Dictionary else int(ps[0]["uid"]),
				"text": "Try this: merge your two %s." % _name(h)}
	return {}


## 3. 架子空着两格以上，背包里有挂得下的。
static func _hang(s: Dictionary, ctx: Dictionary = {}) -> Dictionary:
	var occ := RunShelf.occupancy(s)
	var empty := 0
	for c in range(1, occ.size()):
		if int(occ[c]) == 0:
			empty += 1
	if empty < 2:
		return {}
	for h in s["bag"]:
		var cell := RunShelf.free_cell(s, RunShelf.cells_of(h))
		if cell > 0 and _pays(s, ctx, func(t): return RunShelf.move(t, int(h["uid"]), cell)):
			return {"kind": "hang", "uid": int(h["uid"]), "cell": cell, "text": "Try this: put %s from your bag on the shelf.\nThe shelf still has %s free." % [_name(h), Plural.of(empty, "slot")]}
	return {}


## 4. 有配件没装、大物品里面空着而背包有放得进的。
static func _unused(s: Dictionary, ctx: Dictionary = {}) -> Dictionary:
	for p in s.get("loose", []):
		var part: Dictionary = SysData.db().get("parts", {}).get(str(p.get("part", "")), {})
		if not part.is_empty():
			return {"kind": "part", "text": "Try this: fit the %s part.\nTap Parts above your bag, then tap an item." % str(part.get("name", ""))}
	for host in s["shelf"]:
		if RunScenesData.belly_kind(host) != "空":
			continue
		for small in s["bag"]:
			if RunShelf.cells_of(small) < RunShelf.cells_of(host) \
					and _pays(s, ctx, func(t): return RunSys.nest(t, int(small["uid"]), int(host["uid"]))):
				return {"kind": "nest", "uid": int(small["uid"]), "into": int(host["uid"]),
					"text": "Try this: put %s from your bag inside %s.\nThere's nothing in %s." % [_name(small), _name(host), _name(host)]}
	return {}


## 5. 都不成立：这场出力最大、还没到顶的那件再合成一级，附上两边最出力的各放了多少；都到顶了就换掉放得最少的那件。
static func _level(s: Dictionary, mine: Array, log: Array) -> Dictionary:
	var top := int(RunData.rules().get("tier_max", 3))
	var first := "Try this: buy two of the same, then merge them."
	for r in mine:
		var h := _at_cell(s, int(r["cell"]))
		if not h.is_empty() and int(h.get("tier", 0)) < top and not bool(h.get("stuck", false)):
			first = "Try this: find another level %d %s and merge up to level %d." % [int(h["tier"]) + 1, r["name"], int(h["tier"]) + 2]
			break
		if r == mine[-1]:
			first = "Try this: swap out %s. It only dropped %d weight." % [r["name"], int(r["n"])]
	var foe_best := {"n": 0, "name": ""}
	var names := LogRead.names_of(log)
	var fl := LogRead.falls(log)
	for ref in fl:
		if str(ref).begins_with("1:") and int(fl[ref]["n"]) > int(foe_best["n"]):
			foe_best = {"n": int(fl[ref]["n"]), "name": str(names.get(ref, {}).get("name", ""))}
	if mine.is_empty() or int(foe_best["n"]) <= 0 or str(foe_best["name"]) == "":
		return {"kind": "level", "text": first}
	return {"kind": "level", "text": first + "\nTheir %s dropped %d weight. Your best, %s, dropped %d." % [foe_best["name"], int(foe_best["n"]),
		mine[0]["name"], int(mine[0]["n"])]}


## 第八晚输在钉子上（第八轮试玩：总重比对方大却判输，不知道差多少）：下一根要重多少才崩、这一场最多重过多少。
## 引擎每拍末看一次差，「压」就是那一刻记的；不是输在钉子上的给空。
static func nails(opts: Dictionary, res: Dictionary) -> String:
	if str(res.get("reason", "")) != "钉子没崩完":
		return ""
	var popped := 0
	var best := 0
	var at := 0
	for e in res.get("log", []):
		if str(e.get("k", "")) == "崩":
			popped += 1
		elif str(e.get("k", "")) == "压":
			var d := int(e["x"]["me"]) - int(e["x"]["foe"])
			if d > best:
				best = d
				at = int(e["t"])
	var div := maxi(1, int(RunData.rules().get("nail_div", 4)))
	var need := ceili(float(int(opts.get("line", 0)) * (popped + 1)) / div)
	var left := int(opts.get("nails", 0)) - popped
	var first := "%s left. Be %d heavier to pop the next one." % [Plural.of(left, "nail"), need]
	if best <= 0:
		return first + "\nYou were never heavier in this fight."
	return first + "\nYour best lead was %d, at %ds." % [mini(best, need - 1), at / 10]


static func _name(h: Dictionary) -> String:
	return str(RunData.item(str(h["id"])).get("name", ""))
