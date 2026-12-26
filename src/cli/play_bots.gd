extends SceneTree
## 自动玩家：随机、贪心、专精三种，整局自动打完。查卡死、报错、负数、存档往返一致。
##
## 用法：godot --headless --path . -s src/cli/play_bots.gd -- [--runs 20] [--seed 1] [--bots random,greedy,spec] [--rank 0] [--csv 路径] [--quiet]
## 每局一行结果；最后一段汇总。发现问题退出码 1。

const MAX_ACTS := 600

var problems: Array = []
var rows: Array = []
var verbose := false
var fail_kinds := {}
var run_no := 1  # --run 2 让自动玩家打第二局（全开），默认第一局


func _init() -> void:
	var a := _args()
	var bots: Array = str(a.get("bots", "random,greedy,spec")).split(",")
	var runs := int(a.get("runs", 10))
	var seed0 := int(a.get("seed", 1))
	var rank := int(a.get("rank", 0))
	var quiet := a.has("quiet")
	verbose = a.has("verbose")
	run_no = int(a.get("run", 1))
	for b in bots:
		for k in runs:
			var row := play(str(b), seed0 + k, rank)
			rows.append(row)
			if not quiet:
				print(_row_text(row))
	print(_summary())
	if a.has("csv"):
		_write_csv(str(a["csv"]))
	for p in problems.slice(0, 30):
		print("问题：", p)
	quit(1 if not problems.is_empty() else 0)


func _args() -> Dictionary:
	var out := {}
	var args := Array(OS.get_cmdline_user_args())
	var i := 0
	while i < args.size():
		var k := str(args[i]).trim_prefix("--")
		if i + 1 < args.size() and not str(args[i + 1]).begins_with("--"):
			out[k] = args[i + 1]
			i += 2
		else:
			out[k] = true
			i += 1
	return out


## 打一整局，返回一行统计。
func play(bot: String, seed: int, rank: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7919 + bot.hash()
	var s := RunFlow.new_run(seed, "plain", rank, {"runs": run_no - 1})
	var row := {"bot": bot, "seed": seed, "acts": 0, "fails": 0, "day": 0, "high": 0, "ending": "", "money_max": 0,
		"spent": 0, "bought": 0, "wins": 0, "wild_wins": 0, "wilds": 0, "items": 0, "tiers": 0, "rerolls": 0, "nights": []}
	var phase_streak := 0
	var last_phase := ""
	for n in MAX_ACTS:
		var v := RunFlow.view(s)
		_check(s, v, bot, seed)
		if str(v["phase"]) == "end" and bool(v["body"].get("done", false)):
			break
		var action := BotSmart.decide(v, s, rng) if bot == "smart" else BotBrain.decide(bot, v, rng)
		var res := RunFlow.act(s, action)
		row["acts"] = int(row["acts"]) + 1
		if not res["ok"]:
			row["fails"] = int(row["fails"]) + 1
			var fk := "%s：%s" % [action["do"], res["error"]]
			fail_kinds[fk] = int(fail_kinds.get(fk, 0)) + 1
			if verbose:
				print("  退回：%s %s → %s" % [v["phase"], JSON.stringify(action), res["error"]])
			action = BotBrain.fallback(v)
			res = RunFlow.act(s, action)
			if not res["ok"]:
				problems.append("%s/%d 第 %d 天 %s 卡住：%s → %s" % [bot, seed, int(s["day"]), v["phase"], JSON.stringify(action), res["error"]])
				break
		BotBrain.tally(row, v, action, res["state"])
		s = res["state"]
		phase_streak = phase_streak + 1 if str(s["phase"]) == last_phase else 0
		last_phase = str(s["phase"])
		if phase_streak > 80:
			problems.append("%s/%d 在 %s 原地打转" % [bot, seed, last_phase])
			break
		if n == MAX_ACTS - 1:
			problems.append("%s/%d 走了 %d 步还没完" % [bot, seed, MAX_ACTS])
	row["day"] = int(s["day"])
	row["high"] = int(s["high"])
	row["ending"] = str(s["now"].get("ending", "")) if str(s["phase"]) == "end" else "没完"
	row["spent"] = int(s.get("spent_total", 0))
	var u: Dictionary = row.get("sys", {})
	u["deliver"] = int(s.get("delivered", 0))
	u["accepted"] = s["quests"].size() + int(s.get("delivered", 0))
	var dents := 0
	for h in s["shelf"] + s["bag"]:
		dents += h.get("dents", []).size()
	u["dents"] = dents
	u["planks_on"] = s["planks"].size()
	row["sys"] = u
	for h in s["shelf"] + s["bag"]:
		row["items"] = int(row["items"]) + 1
		row["tiers"] = int(row["tiers"]) + int(h["tier"])
	for r in s["history"]:
		row["nights"].append(int(r["winner"]))
		if int(r["winner"]) == 0:
			row["wins"] = int(row["wins"]) + 1
	if int(s.get("battle_errors", 0)) > 0:
		problems.append("%s/%d 战斗报错 %d 次" % [bot, seed, int(s["battle_errors"])])
	_roundtrip(s, bot, seed)
	return row


## 每一步都查：钱不为负、格子不重叠、画面数据能转成 JSON。
func _check(s: Dictionary, v: Dictionary, bot: String, seed: int) -> void:
	var tag := "%s/%d 第 %d 天 %s" % [bot, seed, int(s["day"]), s["phase"]]
	if int(s["money"]) < 0:
		problems.append("%s 钱是负的：%d" % [tag, int(s["money"])])
	if int(s["high"]) < 0:
		problems.append("%s 高是负的" % tag)
	var occ := {}
	for h in s["shelf"]:
		if int(h["cell"]) < 1:
			problems.append("%s 架上物品格号 %d" % [tag, int(h["cell"])])
		for k in RunShelf.cells_of(h):
			var c := int(h["cell"]) + k
			if occ.has(c):
				problems.append("%s 第 %d 格挤了两件" % [tag, c])
			occ[c] = true
			if c > RunRules.shelf_cells(s):
				problems.append("%s 物品伸出架子：第 %d 格" % [tag, c])
	if s["bag"].size() > RunRules.bag_cells(s):
		problems.append("%s 背囊超了" % tag)
	if str(v["phase"]) == "event" and not v["body"]["choices"].is_empty() and v["body"]["choices"].all(func(c): return not c["ok"]):
		problems.append("%s 事里一个选项都选不了：%s" % [tag, v["body"].get("title", "")])
	if v["body"].is_empty() and not ["battle"].has(str(v["phase"])):
		problems.append("%s 空页" % tag)
	var leak := leaks(v)
	if leak != "":
		problems.append("%s 字里漏出：%s" % [tag, leak])
	if v["can"].is_empty() and not (str(v["phase"]) == "end"):
		problems.append("%s 没有能做的事" % tag)


## 存档往返：存成 JSON 再读回来，画面要一模一样，接着走一步结果也一样。
func _roundtrip(s: Dictionary, bot: String, seed: int) -> void:
	var text := JSON.stringify(s)
	var j := JSON.new()
	j.parse(text)
	var back: Dictionary = RunData._ints(j.data)
	if JSON.stringify(RunFlow.view(back)) != JSON.stringify(RunFlow.view(s)):
		problems.append("%s/%d 存档往返以后画面不一样" % [bot, seed])


func _row_text(r: Dictionary) -> String:
	return "%-6s 种子%-4d 到第%d天 高%d 结局:%-4s 夜:%s 买%d件 花%d块 重看%d 小板%d/%d 手里%d件(档和%d) 动作%d 退回%d" % [
		r["bot"], r["seed"], r["day"], r["high"], r["ending"], "".join(r["nights"].map(func(w): return "胜" if w == 0 else ("负" if w == 1 else "平"))),
		r["bought"], r["spent"], r["rerolls"], r["wild_wins"], r["wilds"], r["items"], r["tiers"], r["acts"], r["fails"]]


func _summary() -> String:
	var out: Array = ["—— 汇总 ——"]
	var by := {}
	for r in rows:
		if not by.has(r["bot"]):
			by[r["bot"]] = []
		by[r["bot"]].append(r)
	for b in by:
		var rs: Array = by[b]
		var won8 := 0
		var days := 0
		var nights := 0
		var nw := 0
		for r in rs:
			days += int(r["day"])
			if str(r["ending"]) != "先住下" and str(r["ending"]) != "没完":
				won8 += 1
			for w in r["nights"]:
				nights += 1
				nw += 1 if int(w) == 0 else 0
		out.append("%s：%d 局，平均走到第 %.1f 天，过第八晚 %d 局，夜战胜率 %d%%" % [b, rs.size(), float(days) / rs.size(), won8, 100 * nw / maxi(1, nights)])
	out.append("每局平均用到几次功能系统：")
	var keys := ["merge", "nest", "take_out", "swap_part", "scrap", "buy_part", "unflaw", "plank", "quest_in", "accepted", "deliver", "dents", "planks_on"]
	var cn := {"merge": "升档", "nest": "套", "take_out": "取出", "swap_part": "换件", "scrap": "拆件", "buy_part": "买散件", "unflaw": "卸毛病",
		"plank": "铺板材", "quest_in": "收托付（挑肚子）", "accepted": "托付进肚", "deliver": "交货", "dents": "终局凹痕", "planks_on": "终局板材"}
	for b in by:
		var line: Array = []
		for k in keys:
			var tot := 0
			for r in by[b]:
				tot += int(r.get("sys", {}).get(k, 0))
			line.append("%s %.2f" % [cn[k], float(tot) / by[b].size()])
		out.append("  %s：%s" % [b, "，".join(line)])
	var fk: Array = fail_kinds.keys()
	fk.sort_custom(func(x, y): return int(fail_kinds[x]) > int(fail_kinds[y]))
	out.append("被退回的动作（自动玩家试了不成立的，按次数）：")
	for k in fk.slice(0, 12):
		out.append("  %d × %s" % [int(fail_kinds[k]), k])
	out.append("问题 %d 条" % problems.size())
	return "\n".join(out)


func _write_csv(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		print("写不了 ", path)
		return
	f.store_line("bot,seed,day,high,ending,wins,bought,spent,rerolls,wild_wins,wilds,items,tiers,nights")
	for r in rows:
		var nights := "".join(r["nights"].map(func(w): return str(w)))
		f.store_line("%s,%d,%d,%d,%s,%d,%d,%d,%d,%d,%d,%d,%d,%s" % [r["bot"], r["seed"], r["day"], r["high"], r["ending"], r["wins"],
			r["bought"], r["spent"], r["rerolls"], r["wild_wins"], r["wilds"], r["items"], r["tiers"], nights])


## 给玩家看的字里不许有占位符、<null>、程序英文（12 第 6 条）。卡片的 id、动作名这类键不算。
const SKIP_KEYS := ["id", "kind", "phase", "can", "slot", "pick_kind", "fam", "opts", "me", "foe", "items", "quest", "options_id"]
static var LEAK := RegEx.create_from_string("\\{[a-z_]+\\}|<null>|第声|写 opp|reset|ripe|side ")


static func leaks(v: Variant, key: String = "") -> String:
	if v is String:
		var m := LEAK.search(v)
		return "%s=「%s」" % [key, v] if m != null else ""
	if v is Dictionary:
		for k in v:
			if SKIP_KEYS.has(str(k)) and not (v[k] is Dictionary and str(k) == "foe"):
				continue
			var r := leaks(v[k], str(k))
			if r != "":
				return r
	if v is Array:
		for x in v:
			var r2 := leaks(x, key)
			if r2 != "":
				return r2
	return ""
