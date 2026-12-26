class_name RunResult
## 战后：三四句话、压力差曲线、每件物品响了几次落了多少。句子都是真算出来的：「没有它」就是拿掉它重压一遍。


static var _last_without: Dictionary = {}


static func summarize(s: Dictionary, me: Dictionary, foe: Dictionary, opts: Dictionary, res: Dictionary) -> Dictionary:
	var log: Array = res.get("log", [])
	var shares := _shares(s, me, log, 0)
	var foe_shares := _shares(s, foe, log, 1)
	var sum := {"winner": int(res["winner"]), "reason": str(res.get("reason", "")), "ticks": int(res.get("ticks", 0)),
		"pressure": res.get("pressure", [0, 0]), "timeline": _timeline(log), "shares": shares}
	sum["turns"] = turns(log)
	# 垫子数的每一声（哪一边、第几声），给垫子早上那句报数用
	sum["calls"] = log.filter(func(e): return str(e.get("k", "")) == "声").map(func(e): return {"t": int(e["t"]), "side": int(str(e.get("o", "0"))), "n": int(e.get("n", 0))})
	_last_without = {}
	sum["words"] = _words(s, me, foe, opts, sum, foe_shares)
	# 「拿掉它」那一句的前后输赢和拍数（13 第 19 条，战斗线自己组句用）
	sum["without"] = _last_without.duplicate()
	return sum


static func _uid_at(s: Dictionary, cell: int) -> int:
	for h in s["shelf"]:
		if int(h["cell"]) == cell:
			return int(h["uid"])
	return 0


static func _shares(s: Dictionary, side: Dictionary, log: Array, who: int) -> Array:
	var by_cell := {}
	for u in side["items"]:
		by_cell[int(u["cell"])] = {"uid": _uid_at(s, int(u["cell"])) if who == 0 else 0, "cell": int(u["cell"]),
			"name": str(RunData.item(str(u["id"])).get("name", u["id"])), "n": 0, "rings": 0, "last": 0}
	for e in log:
		var src := str(e.get("s", ""))
		if not src.begins_with("%d:" % who):
			continue
		var cell := int(src.split(":")[1])
		if not by_cell.has(cell):
			continue
		var r: Dictionary = by_cell[cell]
		match str(e["k"]):
			"响", "应":
				r["rings"] = int(r["rings"]) + 1
				r["last"] = int(e["t"])
			"落":
				pass  # 落多少由 LogRead.falls 算（自己落的和糊掉下来的分开，顶给对面的气不算，14 第 18 条）
	var fl := LogRead.falls(log)
	for cell in by_cell:
		var f: Dictionary = fl.get("%d:%d" % [who, int(cell)], {})
		by_cell[cell]["n"] = int(f.get("n", 0))
		by_cell[cell]["goo"] = int(f.get("goo", 0))
	var out: Array = by_cell.values()
	var idlest := -1
	var idle_max := -1
	for k in out.size():
		var idle: int = (log[-1]["t"] if not log.is_empty() else 0) - int(out[k]["last"]) if int(out[k]["rings"]) > 0 else (log[-1]["t"] if not log.is_empty() else 0)
		out[k]["idle"] = idle
		if idle > idle_max:
			idle_max = idle
			idlest = k
	for k in out.size():
		out[k].erase("last")
	return out


## 压力差曲线：每条「压」事件一个点，d = 我 − 对面。
static func _timeline(log: Array) -> Array:
	var out: Array = [{"t": 0, "d": 0}]
	for e in log:
		if str(e["k"]) == "压":
			var x: Dictionary = e["x"]
			var d := int(x.get("me", 0)) - int(x.get("foe", 0))
			if out[-1]["t"] == int(e["t"]):
				out[-1]["d"] = d
			else:
				out.append({"t": int(e["t"]), "d": d})
	return out


## 两三个转折点：领先换人的地方。
static func _turns(tl: Array) -> Array:
	var out: Array = []
	for k in range(1, tl.size()):
		var a := int(tl[k - 1]["d"])
		var b := int(tl[k]["d"])
		if (a <= 0 and b > 0) or (a >= 0 and b < 0):
			out.append({"t": int(tl[k]["t"]), "text": "你领先" if b > 0 else "对面领先"})
	return out.slice(maxi(0, out.size() - 3))


static func _secs(t: int) -> String:
	return "%d.%d" % [t / 10, t % 10]


static func _words(s: Dictionary, me: Dictionary, foe: Dictionary, opts: Dictionary, sum: Dictionary, foe_shares: Array) -> Array:
	var w := int(sum["winner"])
	var out: Array = []
	match w:
		0:
			out.append("你在第 %s 秒%s。" % [_secs(int(sum["ticks"])), "舀满三瓢" if sum["reason"] == "数满" else "读板赢了"])
		1:
			out.append("对面在第 %s 秒%s。" % [_secs(int(sum["ticks"])), "舀满三瓢" if sum["reason"] == "数满" else ("赢了：钉子没崩完" if sum["reason"] == "钉子没崩完" else "读板赢了")])
		_:
			out.append("雨停了，两边一样重。")
	var top := _top(sum["shares"])
	if not top.is_empty():
		var me2 := me.duplicate()
		me2["_ticks"] = int(sum["ticks"])
		var line := _without(me2, foe, opts, top, w)
		if line != "":
			out.append(line)
	if w == 1:
		var p: Array = sum.get("pressure", [0, 0])
		out.append("差在压力上：收场时你 %d，对面 %d。可以改一处再压一次，不算数。" % [int(p[0]), int(p[1])])
	var ftop := _top(foe_shares)
	if not ftop.is_empty() and out.size() < 4:
		out.append("对面落得最多的是%s，%d。" % [ftop["name"], int(ftop["n"])])
	return out


static func _top(shares: Array) -> Dictionary:
	var best: Dictionary = {}
	for r in shares:
		if best.is_empty() or int(r["n"]) > int(best["n"]):
			best = r
	return best if not best.is_empty() and int(best["n"]) > 0 else {}


## 拿掉这件重压一遍，说真话。
static func _without(me: Dictionary, foe: Dictionary, opts: Dictionary, top: Dictionary, w: int) -> String:
	var me2 := me.duplicate(true)
	me2.erase("_ticks")
	me2["items"] = me2["items"].filter(func(u): return int(u["cell"]) != int(top["cell"]))
	var o2 := opts.duplicate()
	o2["log"] = false
	var r2 := RunBattle.run(me2, foe, o2)
	var w2 := int(r2["winner"])
	var t2 := _secs(int(r2.get("ticks", 0)))
	_last_without = {"name": str(top["name"]), "cell": int(top["cell"]), "winner_before": w, "ticks_before": int(me.get("_ticks", 0)),
		"winner_after": w2, "ticks_after": int(r2.get("ticks", 0))}
	if w == 0 and w2 != 0:
		return "没有%s，你会在第 %s 秒输。" % [top["name"], t2]
	if w == 0:
		var dt := int(r2.get("ticks", 0)) - int(me.get("_ticks", 0))
		if dt == 0:
			return ""  # 没差别就不提（13 第 19 条）
		if dt < 0:
			return "拿掉%s，反而早 %s 秒赢。" % [top["name"], _secs(-dt)]
		return "没有%s，要晚 %s 秒才赢。" % [top["name"], _secs(dt)]
	if w2 == 1 and int(r2.get("ticks", 0)) < int(me.get("_ticks", 9999)):
		return "%s落了 %d；没有它，第 %s 秒就输。" % [top["name"], int(top["n"]), t2]
	return "%s落了 %d。" % [top["name"], int(top["n"])]


## 转折点（12 第 7 条）：引擎的 LogRead.turning_points，压力差变化最大的两三下，写成一句人话。
static func turns(log: Array) -> Array:
	var out: Array = []
	if log.is_empty():
		return out
	for tp in LogRead.turning_points(log, 3):
		var who := str(tp["who"])
		var side := "你的" if who.begins_with("0:") else ("对面的" if who.begins_with("1:") else "")
		var head := str(tp.get("head_name", ""))
		var by := "（%s响了）" % head if head != "" and head != str(tp["name"]) else ""
		out.append({"ref": who, "head_ref": str(tp.get("head", "")), "t": int(tp["t"]), "sec": tp["sec"], "who": str(tp["name"]), "side": side, "k": str(tp["k"]), "how": str(tp["how"]),
			"from": int(tp["from"]), "to": int(tp["to"]),
			"text": "第 %.1f 秒，%s%s%s%s，压力差从 %d 到 %d" % [tp["sec"], side, tp["name"], by, _verb(tp), int(tp["from"]), int(tp["to"])]})
	return out


static func _verb(tp: Dictionary) -> String:
	var how := str(tp.get("how", ""))
	match str(tp["k"]):
		"落":
			return "落下一块"
		"移":
			return "把块%s走" % (how if how != "" else "挪")
		"减":
			return "让块%s进水里" % (how if how != "" else "掉")
		"臂":
			return "垫高了一段"
	return str(tp["k"])
