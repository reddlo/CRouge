class_name RunResult
## 战后：结算要用的那几样（谁赢、每件落了多少、每一桶）。分析页撤了（15 第五节）。


## 战后只算结算要用的：谁赢、为什么、几拍、总重、每件落了多少、每一桶。分析页撤了（15 第五节），
## 不再算折线、转折、「拿掉它会怎样」，省下的时间留给切页。
static func summarize(s: Dictionary, me: Dictionary, foe: Dictionary, opts: Dictionary, res: Dictionary) -> Dictionary:
	var log: Array = res.get("log", [])
	var sum := {"winner": int(res["winner"]), "reason": str(res.get("reason", "")), "ticks": int(res.get("ticks", 0)),
		"pressure": res.get("pressure", [0, 0]), "shares": _shares(s, me, log, 0)}
	# 垫子数的每一桶（哪一边、第几桶），给第二天垫子那句报数用
	sum["calls"] = log.filter(func(e): return str(e.get("k", "")) == "声").map(func(e): return {"t": int(e["t"]), "side": int(str(e.get("o", "0"))), "n": int(e.get("n", 0))})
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
