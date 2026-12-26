extends SceneTree
## 数值文档（docs/design/05-run-and-economy.md）里的表都由这个脚本算出来。
## 用法：godot --headless --path . -s src/cli/play_stats.gd -- [--runs 40] [--seed 1]
## 印出 Markdown 表，直接贴进文档。

const BOTS := ["random", "greedy", "spec", "hoard", "spendall"]
const BOT_CN := {"random": "随机", "greedy": "贪心", "spec": "专精", "hoard": "囤钱", "spendall": "花光"}


func _init() -> void:
	var args := Array(OS.get_cmdline_user_args())
	var runs := 40
	var seed0 := 1
	for i in args.size():
		if args[i] == "--runs":
			runs = int(args[i + 1])
		if args[i] == "--seed":
			seed0 = int(args[i + 1])
	var all := {}
	for b in BOTS:
		all[b] = []
		for k in runs:
			all[b].append(play(b, seed0 + k))
	print(_table_overall(all, runs))
	print(_table_days(all))
	print(_table_seen(all))
	print(_table_points(all["greedy"], "贪心"))
	print(_table_ledger(all["greedy"], "贪心"))
	print(_table_ledger(all["hoard"], "囤钱"))
	quit(0)


func play(bot: String, seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7919 + bot.hash()
	var s := RunFlow.new_run(seed, "plain", 0, {})
	var st := {"seen": {}, "twin": false, "tier2": false, "ledger": {}, "nights": [], "ending": "", "day": 0, "pool": RunPool.ids(s).size()}
	for n in 700:
		var v := RunFlow.view(s)
		_watch(st, v)
		if str(v["phase"]) == "end" and bool(v["body"].get("done", false)):
			break
		var a := BotSmart.decide(v, s, rng) if bot == "smart" else BotBrain.decide(bot, v, rng)
		var r := RunFlow.act(s, a)
		if not r["ok"]:
			a = BotBrain.fallback(v)
			r = RunFlow.act(s, a)
			if not r["ok"]:
				break
		_ledger(st, s, r["state"], v, a)
		s = r["state"]
	st["day"] = int(s["day"])
	st["ending"] = str(s["now"].get("ending", ""))
	st["pool_end"] = RunPool.ids(s).size()
	for h in s["history"]:
		st["nights"].append(int(h["winner"]))
	return st


func _watch(st: Dictionary, v: Dictionary) -> void:
	match str(v["phase"]):
		"shop":
			for g in v["body"]["goods"]:
				st["seen"][str(g["card"]["id"])] = true
		"map":
			for o in v["body"]["options"]:
				for c in o.get("loot", []):
					st["seen"][str(c["id"])] = true
	if str(v["phase"]) == "rack" and not bool(v["body"].get("retry", false)):
		var d := str(int(v["top"]["day"]))
		if not st.has("pts"):
			st["pts"] = {}
		st["pts"][d] = [_points(v["shelf"]["items"]), _points(v["body"]["foe"]["shelf"]), _cells(v["shelf"]["items"]), _cells(v["body"]["foe"]["shelf"])]
	for c in v["shelf"]["items"] + v["bag"]["items"]:
		if (not c.get("partners", []).is_empty()):
			st["twin"] = true
		if int(c["tier"]) >= 2:
			st["tier2"] = true


## 钱的进出按天、按来路记。
func _ledger(st: Dictionary, s0: Dictionary, s1: Dictionary, v: Dictionary, a: Dictionary) -> void:
	var d := int(s1["money"]) - int(s0["money"])
	if d == 0:
		return
	var day := str(int(s0["day"]))
	var key := ""
	match str(a["do"]):
		"buy":
			key = "买货"
		"reroll":
			key = "重看"
		"sell":
			key = "卖"
		"choose", "pick":
			key = "事"
		"next":
			if str(v["phase"]) == "result" and str(v["body"]["kind"]) == "wild":
				key = "小板"
			elif str(v["phase"]) == "result":
				key = "夜里"
			else:
				key = "事"
		_:
			key = "其他"
	if not st["ledger"].has(day):
		st["ledger"][day] = {}
	st["ledger"][day][key] = int(st["ledger"][day].get(key, 0)) + d


func _points(cards: Array) -> int:
	var cost: Array = RunEconomy.e("tier_cost")
	var n := 0
	for c in cards:
		n += int(c["cells"]) * int(cost[int(c["tier"])])
	return n


func _cells(cards: Array) -> int:
	var n := 0
	for c in cards:
		n += int(c["cells"])
	return n


func _table_points(rs: Array, name: String) -> String:
	var out: Array = ["%s打法傍晚时两边的家当（升档份额：每格 薄100 厚180 实324 沉583，平均每局）：" % name, "",
		"| 天 | 我挂了几格 | 我的份额 | 对手几格 | 对手份额 | 我/对手 |", "|---|---|---|---|---|---|"]
	for d in range(1, 9):
		var n := 0
		var acc := [0, 0, 0, 0]
		for r in rs:
			if r.has("pts") and r["pts"].has(str(d)):
				n += 1
				for k in 4:
					acc[k] += int(r["pts"][str(d)][k])
		if n > 0:
			out.append("| %d | %.1f | %d | %.1f | %d | %d%% |" % [d, float(acc[2]) / n, acc[0] / n, float(acc[3]) / n, acc[1] / n, 100 * acc[0] / maxi(1, acc[1])])
	return "\n".join(out) + "\n"


func _table_overall(all: Dictionary, runs: int) -> String:
	var out: Array = ["| 打法 | 局数 | 平均走到第几天 | 过第八晚 | 夜战胜率 | 结局（先住下/动了一下/其他） |", "|---|---|---|---|---|---|"]
	for b in BOTS:
		var rs: Array = all[b]
		var days := 0
		var won8 := 0
		var n := 0
		var w := 0
		var ends := {"先住下": 0, "动了一下": 0, "其他": 0}
		for r in rs:
			days += int(r["day"])
			var e := str(r["ending"])
			if e != "先住下":
				won8 += 1
			ends[e if ends.has(e) else "其他"] = int(ends[e if ends.has(e) else "其他"]) + 1
			for x in r["nights"]:
				n += 1
				w += 1 if int(x) == 0 else 0
		out.append("| %s | %d | %.1f | %d%% | %d%% | %d/%d/%d |" % [BOT_CN[b], rs.size(), float(days) / rs.size(), 100 * won8 / rs.size(),
			100 * w / maxi(1, n), ends["先住下"], ends["动了一下"], ends["其他"]])
	return "\n".join(out) + "\n"


func _table_days(all: Dictionary) -> String:
	var out: Array = ["| 打法 | 第1晚 | 第2晚 | 第3晚 | 第4晚 | 第5晚 | 第6晚 | 第7晚 | 第8晚 |", "|---|---|---|---|---|---|---|---|---|"]
	for b in BOTS:
		var cells: Array = []
		for d in 8:
			var n := 0
			var w := 0
			for r in all[b]:
				if r["nights"].size() > d:
					n += 1
					w += 1 if int(r["nights"][d]) == 0 else 0
			cells.append("%d%%（%d）" % [100 * w / maxi(1, n), n] if n > 0 else "—")
		out.append("| %s | %s |" % [BOT_CN[b], " | ".join(cells)])
	return "夜战胜率（括号里是打到这一晚的局数）：\n\n" + "\n".join(out) + "\n"


func _table_seen(all: Dictionary) -> String:
	var out: Array = ["| 打法 | 开局货池 | 第五族后货池 | 一局见到几件不同的 | 凑出同名同档两件 | 手里有实档以上 |", "|---|---|---|---|---|---|"]
	for b in BOTS:
		var rs: Array = all[b]
		var seen := 0
		var tw := 0
		var t2 := 0
		var p0 := 0
		var p1 := 0
		for r in rs:
			seen += r["seen"].size()
			tw += 1 if r["twin"] else 0
			t2 += 1 if r["tier2"] else 0
			p0 += int(r["pool"])
			p1 += int(r["pool_end"])
		out.append("| %s | %.0f | %.0f | %.1f | %d%% | %d%% |" % [BOT_CN[b], float(p0) / rs.size(), float(p1) / rs.size(), float(seen) / rs.size(), 100 * tw / rs.size(), 100 * t2 / rs.size()])
	return "\n".join(out) + "\n"


func _table_ledger(rs: Array, name: String) -> String:
	var keys := ["夜里", "小板", "事", "卖", "买货", "重看"]
	var out: Array = ["%s打法逐日收支（每局平均，块；只算走到这一天的局）：" % name, "",
		"| 天 | 局数 | " + " | ".join(keys) + " | 净 |", "|---|---|" + "---|".repeat(keys.size()) + "---|"]
	for d in range(1, 9):
		var n := 0
		var sums := {}
		for r in rs:
			if not r["ledger"].has(str(d)):
				continue
			n += 1
			for k in r["ledger"][str(d)]:
				sums[k] = int(sums.get(k, 0)) + int(r["ledger"][str(d)][k])
		if n == 0:
			continue
		var cells: Array = []
		var net := 0
		for k in keys:
			var x := float(sums.get(k, 0)) / n
			net += int(sums.get(k, 0))
			cells.append("%.1f" % x)
		out.append("| %d | %d | %s | %.1f |" % [d, n, " | ".join(cells), float(net) / n])
	return "\n".join(out) + "\n"
