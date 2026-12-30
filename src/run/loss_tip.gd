class_name RunLossTip
## 输了以后失败框里那一句「可以试试：……」（第七轮试玩：只告诉我对面谁厉害，没告诉我我哪儿错了）。
## 照这一场真发生的事挑一条，先后是：挪到外侧、能合成、空格能挂、配件没装 / 大物品里空着、最出力的再升一级。
## 两行：头一行说做什么，第二行说为什么（换行符隔开）。
## 数全取自这场的结算；挪到外侧那条真把架子挪过去再打一遍，只有更重才说（不给照做以后更差的主意）。
## 第八晚输了（这一局完了）不给，赢了不给，由调用方管；第八晚钉子没崩光另有一句 nails()。

const SEG := ["", "Inner", "Middle", "Outer"]


static func tip(s: Dictionary, me: Dictionary, foe: Dictionary, opts: Dictionary, res: Dictionary, cause: Dictionary = {}) -> String:
	# 「Try this」要和输的原因对得上（试玩：球都滚走了，建议却永远是合成）
	var fit := _fix_for(s, foe, opts, res, cause)
	if not fit.is_empty():
		return str(fit.get("text", ""))
	var p := plan(s, me, foe, opts, res)
	if str(cause.get("kind", "")) == "late" and str(p.get("kind", "")) == "level":
		# 输在慢上、架子又没什么可挪可合的：说快，不说再去合成一级
		return "Try this: get heavy sooner. Hang your quickest item farther out.
They were already filling at %ds." % roundi(int(cause.get("foe_dip", 0)) / 10.0)
	return str(p.get("text", ""))


## 这一场为什么输（试玩：「对面最好的只掉了 90，我最好的掉了 933，我却输了」看不懂）。只读这一场的日志，挑最说明问题的一条：
##   rolled  我掉得比对面多，可是四成以上滚下板或滚到对面去了：说掉了多少、滚走多少
##   held    我最出力的那件被对面减速、封住，少触发了两次以上：说被谁拖住几秒、少动几次
##   late    对面先沾水，我后来才重过它：说晚了几秒
##   lighter 就是比人轻：text 是空的，画面照原来的写法写对面最出力的那件
## 回 {kind, text, 和算出来的数}。一句话，二十个英文词以内，数都是日志里数出来的。
static func why(res: Dictionary) -> Dictionary:
	var st := stats(res.get("log", []))
	var gone := int(st["off"]) + int(st["over"])
	if int(st["mine"]) > int(st["theirs"]) and gone * 100 >= int(st["mine"]) * 40:
		var where := "rolled to their side" if int(st["over"]) > int(st["off"]) else "rolled away"
		st["kind"] = "rolled"
		st["text"] = "You dropped %d weight, more than their %d, but %d of it %s." % [int(st["mine"]), int(st["theirs"]), gone, where]
	elif int(st["missed"]) >= 2:
		st["kind"] = "held"
		st["text"] = "Their %s held up your %s for %ds, so it triggered %d fewer times." % [st["held_by"], st["held_name"],
			roundi(int(st["held_ticks"]) / 10.0), int(st["missed"])]
	elif int(st["foe_dip"]) >= 0 and int(st["lead"]) - int(st["foe_dip"]) >= 20:
		st["kind"] = "late"
		var dip_s := roundi(int(st["foe_dip"]) / 10.0)
		var lead_s := maxi(dip_s + 1, roundi(int(st["lead"]) / 10.0))
		st["text"] = "They started filling at %ds. You only got heavier at %ds, %ds too late." % [dip_s, lead_s, lead_s - dip_s]
	else:
		st["kind"] = "lighter"
		st["text"] = ""
	return st


## 从日志里数：两边各掉了多少（mine、theirs）、我方滚下板的（off）和滚到对面的（over）、
## 对面第一次沾水是第几拍（foe_dip）、那以后我方第一次更重是第几拍（lead，没有是 -1）、
## 我方被拖得最久的那件：谁拖的、拖了几拍、折合少触发几次（held_*、missed）。
static func stats(log: Array) -> Dictionary:
	var out := {"mine": 0, "theirs": 0, "off": 0, "over": 0, "foe_dip": -1, "lead": -1,
		"held_ref": "", "held_name": "", "held_by": "", "held_ticks": 0, "missed": 0}
	var names := LogRead.names_of(log)
	var lost := {}      # 我方每件：被拖掉的拍数（减速折半）
	var held := {}      # 我方每件：被拖着的拍数
	var by := {}        # 我方每件：拖它最久的是对面哪件
	var drop := {}      # 我方每件：这一场掉了多少
	for e: Variant in log:
		if not e is Dictionary:
			continue
		var k := str(e.get("k", ""))
		var src := str(e.get("s", ""))
		var obj := str(e.get("o", ""))
		var x: Dictionary = e.get("x", {}) if e.get("x") is Dictionary else {}
		var n := int(e.get("n", 0))
		match k:
			"落":
				if not obj.ends_with("气") and src.begins_with("0:"):
					out["mine"] = int(out["mine"]) + n
					drop[src] = int(drop.get(src, 0)) + n
				elif not obj.ends_with("气") and src.begins_with("1:"):
					out["theirs"] = int(out["theirs"]) + n
			"减":
				if str(x.get("how", "")) == "滚" and obj.begins_with("0/"):
					out["off"] = int(out["off"]) + n
			"移":
				if str(x.get("how", "")) == "滚" and obj.begins_with("0/") and str(x.get("to", "")).begins_with("1/"):
					out["over"] = int(out["over"]) + n
			"沾":
				if obj == "1" and int(out["foe_dip"]) < 0:
					out["foe_dip"] = int(e.get("t", 0))
			"压":
				if int(out["foe_dip"]) >= 0 and int(out["lead"]) < 0 and int(x.get("me", 0)) > int(x.get("foe", 0)):
					out["lead"] = int(e.get("t", 0))
			"口":
				var how := str(x.get("how", ""))
				if how in ["糊", "盖"] and src.begins_with("1:") and obj.begins_with("0:"):
					var span := maxi(0, int(x.get("until", e.get("t", 0))) - int(e.get("t", 0)))
					held[obj] = int(held.get(obj, 0)) + span
					lost[obj] = int(lost.get(obj, 0)) + (span if how == "盖" else span / 2)
					if not by.has(obj):
						by[obj] = {}
					by[obj][src] = int(by[obj].get(src, 0)) + span
	for ref: Variant in lost:
		var id := str(names.get(ref, {}).get("id", ""))
		var period := maxi(1, int(float(RunData.item(id).get("secs", 0)) * 10.0))
		var missed := int(lost[ref]) / period if RunData.item(id).has("secs") else 0
		# 被拖住的得是真出力的一件（掉的占我方三成以上）：拖住一件本来就不掉东西的，不算输的原因
		if int(drop.get(ref, 0)) * 100 < int(out["mine"]) * 30 or int(out["mine"]) <= 0:
			continue
		if missed > int(out["missed"]):
			var worst := ""
			for who: Variant in by[ref]:
				if worst == "" or int(by[ref][who]) > int(by[ref][worst]):
					worst = str(who)
			out["missed"] = missed
			out["held_ref"] = str(ref)
			out["held_ticks"] = int(held[ref])
			out["held_name"] = str(names.get(ref, {}).get("name", ""))
			out["held_by"] = str(names.get(worst, {}).get("name", ""))
	return out


## 照原因给的那条主意：球滚走、被拖住，就把那一件换个位置真打一遍，更重才说；找不到更好的位置给一句通用的。
## late、lighter 回空（照原来的 plan 挑）。
static func _fix_for(s: Dictionary, foe: Dictionary, opts: Dictionary, res: Dictionary, cause: Dictionary) -> Dictionary:
	var kind := str(cause.get("kind", ""))
	if not kind in ["rolled", "held"]:
		return {}
	var uid := 0
	var name := ""
	if kind == "held":
		var cell := int(str(cause.get("held_ref", "0:0")).get_slice(":", 1))
		var h := _at_cell(s, cell)
		uid = int(h.get("uid", 0))
		name = str(cause.get("held_name", ""))
	else:
		var top := _top_roller(s, res.get("log", []))
		uid = int(top.get("uid", 0))
		name = str(top.get("name", ""))
	var spot := _best_cell(s, foe, opts, res, uid) if uid > 0 else 0
	if spot > 0:
		return {"kind": kind, "uid": uid, "cell": spot, "text": "Try this: move %s to slot %d.
%s" % [name, spot,
			"Tried it: you end up heavier with it there."]}
	if kind == "rolled":
		return {"kind": kind, "text": "Try this: add an item that drops blocks or mud.
Blocks stay put, and balls stick to mud."}
	return {}


## 我方掉球最多的那件：{uid, name}。
static func _top_roller(s: Dictionary, log: Array) -> Dictionary:
	var balls := {}
	for e: Variant in log:
		if e is Dictionary and str(e.get("k", "")) == "落" and str(e.get("s", "")).begins_with("0:") and str(e.get("o", "")).ends_with("圆"):
			balls[str(e["s"])] = int(balls.get(str(e["s"]), 0)) + int(e.get("n", 0))
	var best := ""
	for ref: Variant in balls:
		if best == "" or int(balls[ref]) > int(balls[best]):
			best = str(ref)
	if best == "":
		return {}
	var h := _at_cell(s, int(best.get_slice(":", 1)))
	return {"uid": int(h.get("uid", 0)), "name": _name(h)} if not h.is_empty() else {}


## 把这一件挪到别的格子真打一遍：我方重出 5% 以上里最好的那一格，没有回 0。
static func _best_cell(s: Dictionary, foe: Dictionary, opts: Dictionary, res: Dictionary, uid: int) -> int:
	var before := int(res.get("pressure", [0, 0])[0])
	var h := RunShelf.get_item(s, uid)
	if h.is_empty():
		return 0
	var best := 0
	var best_gain := 0
	for cell: int in range(1, RunRules.shelf_cells(s) - RunShelf.cells_of(h) + 2):
		if cell == int(h.get("cell", 0)):
			continue
		var trial: Dictionary = s.duplicate(true)
		if RunShelf.move(trial, uid, cell) != "":
			continue
		var again := RunBattle.run(RunFoes.my_side(trial), foe, opts)
		if again.has("error"):
			continue
		var gain := int(again.get("pressure", [0, 0])[0]) - before
		if gain * 20 >= maxi(20, before) and gain > best_gain:
			best_gain = gain
			best = cell
	return best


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
				"text": "Try this: you have a second %s. Merge them." % _name(h)}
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
			return {"kind": "part", "text": "Try this: fit the %s part.\nClick Parts above your bag, then click an item." % str(part.get("name", ""))}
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
