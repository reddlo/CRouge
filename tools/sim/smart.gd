extends SceneTree

const BotGood := preload("res://tools/sim/bot_good.gd")
const BotVet := preload("res://tools/sim/bot_vet.gd")
## 用骨架线的会摆玩家（src/cli/play_bot_smart.gd 的 BotSmart）量预制住户。由 tools/sim/smart.py 并行调起。
##
## run 模式：整局自动打完，每晚的对手换成 data/foes 里那一天的一套（按局号轮着挑），
##   每晚开打前把状态存成 <snaps>/d<天>_<局>.bin，最后一行一局写进 --out（JSON 行）。
##   godot --headless --path . -s tools/sim/smart.gd -- --mode run --seed 1 --runs 5 --snaps 目录 --out 文件 [--rank 0] [--bot smart|good|story|random|greedy]
## eval 模式：读 <snaps>/d<天>_*.bin，对 --foes 文件里每一套（可带 variants），让 BotSmart 当场试摆再打，
##   也照存档里原样的摆法打一场（惯用摆法），每套写一行 JSON 进 --out。
##   godot --headless --path . -s tools/sim/smart.gd -- --mode eval --day 3 --foes 文件 --snaps 目录 --out 文件 [--max 24] [--habit-only] [--wild]
##   --habit-only 只照存档原样打（随手玩家不重摆），adapt2 记 0。

const MAX_ACTS := 700
var hard := false           # --hard：头一局的放软不算，量第二局起第 0 档的线
var unwon := false          # --unwon：第二局起、还没赢下过第八晚的那一段
var foe_rank := ""         # --foe-rank 1/2/3：对手用 data/foes 每套的 by_rank 那一档（游戏还没读它，模拟台先量）
var game_foes := false    # --game-foes：每晚的对手照游戏自己挑（RunFoes），不按局号轮换预制住户
var detail := false        # --detail：每晚那一场带日志重打一遍，记每件触发几次、落多重、两边每桶装满的时刻


func _init() -> void:
	var a := _args()
	var mode := str(a.get("mode", "run"))
	var code := 0
	if mode == "run":
		code = _run_mode(a)
	elif mode == "eval":
		code = _eval_mode(a)
	quit(code)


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


func _load_json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("读不了 %s" % path)
		return null
	return JSON.parse_string(f.get_as_text())


## 一套预制住户 → 今晚对手的样子（和 RunFoes.tonight 返回的一样）。
func _foe_of(r: Dictionary, items: Array) -> Dictionary:
	var genes: Array = []
	for u in items:
		genes.append({"id": str(u["id"]), "tier": int(u["tier"])})
	return {"name": str(r.get("who", "")), "kind": "住户", "origin": "住户", "hint": str(r.get("hint", "")),
		"items": RunFoes.lay(genes), "line": str(r.get("line", "")), "prefab": str(r.get("id", ""))}


# ---------- run ----------

func _run_mode(a: Dictionary) -> int:
	detail = a.has("detail")
	game_foes = a.has("game-foes")
	BotGood.fast = a.has("fast")
	foe_rank = str(a.get("foe-rank", ""))
	hard = a.has("hard")
	unwon = a.has("unwon")
	var seed0 := int(a.get("seed", 1))
	var runs := int(a.get("runs", 1))
	var rank := int(a.get("rank", 0))
	var snaps := str(a.get("snaps", ""))
	var bot := str(a.get("bot", "smart"))
	var foes := {}
	for d in range(1, 9):
		var got: Variant = _load_json("res://data/foes/d%d.json" % d)
		foes[d] = got if got is Array else []
	var out := FileAccess.open(str(a["out"]), FileAccess.WRITE)
	var bad := 0
	for k in runs:
		var row := _play(seed0 + k, rank, foes, snaps, bot)
		bad += int(row.get("problem", "") != "")
		out.store_line(JSON.stringify(row))
		out.flush()
	return 1 if bad > 0 else 0


func _play(seed: int, rank: int, foes: Dictionary, snaps: String, bot: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7919 + 17
	# 第一局本来不给挑难度；量难度档时（--rank 大于 0）当作这一档已经开了，别的照第一局的规矩
	var s := RunFlow.new_run(seed, "plain", rank, {"runs": 0, "rank_open": rank})
	var row := {"seed": seed, "nights": [], "foes": [], "problem": "", "shelves": [], "fights": []}
	var fought := 0
	var set_day := 0
	var snapped := 0
	for n in MAX_ACTS:
		var day := int(s["day"])
		if day != set_day and day >= 1 and not game_foes:
			set_day = day
			var pool: Array = foes.get(day, [])
			if not pool.is_empty():
				var r: Dictionary = pool[(seed * 7 + day * 3) % pool.size()]
				# 和游戏同一个入口取件：头一局第 0 档放软也算进来；--hard 是第二局起的线（不放软）
				var its: Array = RunFoes.rank_items({"rank": 0, "run_no": 2 if hard or unwon else 1, "rank_open": 1 if hard else 0}, r)
				if foe_rank != "" and r.get("by_rank", {}).has(foe_rank):
					its = r["by_rank"][foe_rank]["items"]
				s["tonight"] = _foe_of(r, its)
				row["foes"].append(str(r["id"]))
		var v := RunFlow.view(s)
		if str(v["phase"]) == "end" and bool(v["body"].get("done", false)):
			break
		# 每晚这一场：秒数（拍÷10）、两边最后的总重、开打前手里剩的金币（17 第二节第 4 条）
		if str(v["phase"]) in ["battle", "result"] and fought != day and str(s.get("now", {}).get("kind", "")) == "night":
			fought = day
			var sm: Dictionary = s["now"].get("sum", {})
			var fr := {"day": day, "ticks": int(sm.get("ticks", 0)), "pressure": sm.get("pressure", [0, 0]),
				"winner": int(sm.get("winner", -1)), "money": int(s["money"])}
			if detail:
				fr.merge(_detail(s["now"]))
			row["fights"].append(fr)
		if str(v["phase"]) == "rack" and snapped != day:
			snapped = day
			row["shelves"].append(_shelf_note(s))
			if snaps != "":
				var f := FileAccess.open("%s/d%d_%d.bin" % [snaps, day, seed], FileAccess.WRITE)
				f.store_var(s, false)
		var action := _decide(bot, v, s, rng)
		var res := RunFlow.act(s, action)
		if not res["ok"]:
			res = RunFlow.act(s, BotBrain.fallback(v))
			if not res["ok"]:
				row["problem"] = "第 %d 天 %s 卡住：%s" % [day, v["phase"], res["error"]]
				break
		s = res["state"]
	for r in s["history"]:
		row["nights"].append(int(r["winner"]))
	row["day"] = int(s["day"])
	row["high"] = int(s["high"])
	row["battle_errors"] = int(s.get("battle_errors", 0))
	return row


## 这一场带日志重打：两边每件（间隔秒、触发次数、落下的总重），两边沾水和每桶装满的拍数。
func _detail(now: Dictionary) -> Dictionary:
	var opts: Dictionary = now["opts"].duplicate()
	opts["log"] = true
	var res := Battle.run(now["me"], now["foe"], opts)
	var units := {}
	for side in 2:
		var data: Dictionary = now["me"] if side == 0 else now["foe"]
		for u in data["items"]:
			units["%d:%d" % [side, int(u["cell"])]] = {"side": side, "id": str(u["id"]),
				"secs": int(RunData.item(str(u["id"])).get("secs", 0)), "rings": 0, "w": 0}
	var touch := [-1, -1]
	var calls := [[], []]
	for e in res.get("log", []):
		var k := str(e["k"])
		if k == "响" and units.has(str(e["s"])):
			units[str(e["s"])]["rings"] += 1
		elif k == "落" and units.has(str(e["s"])):
			units[str(e["s"])]["w"] += int(e["n"])
		elif k == "沾" and touch[int(str(e["o"]))] < 0:
			touch[int(str(e["o"]))] = int(e["t"])
		elif k == "声":
			calls[int(str(e["o"]))].append(int(e["t"]))
	return {"units": units.values(), "touch": touch, "calls": calls, "re_winner": int(res["winner"]), "re_ticks": int(res["ticks"]), "reason": str(res.get("reason", ""))}


## heavy：只买最重最慢的——店里买得起的挑格数最多、再挑间隔最长的；别的照会摆的。
func _heavy_shop(v: Dictionary, s: Dictionary) -> Dictionary:
	var merge := BotSmart.safe_merge(v, s)
	if not merge.is_empty():
		return merge
	var best := -1
	var key := -1
	var goods: Array = v["body"]["goods"]
	for i in goods.size():
		var g: Dictionary = goods[i]
		if bool(g["sold"]) or not bool(g.get("ok", true)):
			continue
		if not bool(RunFlow.act(s, {"do": "buy", "i": i})["ok"]):
			continue
		var it: Dictionary = RunData.item(str(g["card"]["id"]))
		var k := int(it.get("cells", 1)) * 100 + int(it.get("secs", 0))
		if k > key:
			key = k
			best = i
	return {"do": "buy", "i": best} if best >= 0 else {"do": "leave"}


## smart：会摆的（BotSmart）。story：见事就去、少逛摊——地图上先挑「事」，没有就打小板，都没有才进摊子；
## 进了摊子、摆架子、打仗都照会摆的来（14-playtest3 第四节「听故事的人」）。其余交给 BotBrain。
func _decide(bot: String, v: Dictionary, s: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	if bot.begins_with("vet_"):
		if str(v["phase"]) == "shop" and v["body"].get("reroll") == null:
			var vv: Dictionary = v.duplicate(true)
			vv["body"]["reroll"] = 9999
			return BotVet.decide(bot.trim_prefix("vet_"), vv, s, rng)
		return BotVet.decide(bot.trim_prefix("vet_"), v, s, rng)
	if bot == "heavy" and str(v["phase"]) == "shop":
		return _heavy_shop(v, s)
	if bot == "heavy":
		return BotSmart.decide(v, s, rng)
	if bot == "good":
		if str(v["phase"]) == "shop" and v["body"].get("reroll") == null:
			var vg: Dictionary = v.duplicate(true)
			vg["body"]["reroll"] = 9999
			return BotGood.decide(vg, s, rng)
		return BotGood.decide(v, s, rng)
	if bot == "story" and str(v["phase"]) == "map":
		var rank := {"事": 0, "小板": 1, "摊子": 2}
		var best := -1
		var best_r := 99
		for o in v["body"]["options"]:
			var r := int(rank.get(str(o["kind"]), 3))
			if r < best_r:
				best_r = r
				best = int(o["i"])
		if best >= 0:
			return {"do": "go", "i": best}
	if bot == "smart" or bot == "story":
		if str(v["phase"]) == "map":
			var a := BotSmart.decide(v, s, rng)
			return _pick_stall(a, v, s)
		if str(v["phase"]) == "shop" and v["body"].get("reroll") == null:
			# 路过的货郎没有「换一批」：BotSmart._shop 拿 null 当数会报错（已报系统线），这里先当换不起
			var v2: Dictionary = v.duplicate(true)
			v2["body"]["reroll"] = 9999
			return BotSmart.decide(v2, s, rng)
		return BotSmart.decide(v, s, rng)
	return BotBrain.decide(bot, v, rng)


## 路口有几家店时按特色挑（统筹 12-27）：手里有成对需求（有件只一个、合档已开）挑「总有两件一样」「总有一件和你手里的一样」；
## 钱少（不到 8）挑「便宜 1」「半价」；缺大件（架上背囊里没有 2 格以上的）挑「只卖大件」。都不沾就照 BotSmart 原来挑的那家。
## 只换店，不把「去店」换成别的。
func _pick_stall(a: Dictionary, v: Dictionary, s: Dictionary) -> Dictionary:
	if str(a.get("do", "")) != "go":
		return a
	var opts: Array = s["now"].get("options", [])
	var chosen := int(a["i"])
	if chosen < 0 or chosen >= opts.size() or str(opts[chosen].get("kind", "")) != "摊子":
		return a
	var want := _stall_wants(v, s)
	var best := chosen
	var best_r := 99
	for k in opts.size():
		var o: Dictionary = opts[k]
		if str(o.get("kind", "")) != "摊子":
			continue
		var tr := RunTraits.of(s, str(o["pay"]["keeper"]), str(o["pay"].get("fam", "")))
		var r := want.find(str(tr.get("kind", "")))
		if r >= 0 and r < best_r:
			best_r = r
			best = k
	return {"do": "go", "i": best}


func _stall_wants(v: Dictionary, s: Dictionary) -> Array:
	var out: Array = []
	var count := {}
	var big := false
	for h in s["shelf"] + s["bag"]:
		var id := str(h["id"])
		count[id] = int(count.get(id, 0)) + 1
		if int(RunData.item(id).get("cells", 1)) >= 2:
			big = true
	if RunRules.unlocked(s, "merge") and count.values().has(1):
		out += ["twins", "match"]
	if int(v["top"]["money"]) < 8:
		out += ["cheap", "half"]
	if not big:
		out.append("big")
	return out


## 开打前的架子：几件套着东西、空着几格、各族几件。给「放肚里」「留空格」这两类打法看出现没有。
func _shelf_note(s: Dictionary) -> Dictionary:
	var used := 0
	var nested := 0
	var fams := {}
	for h in s["shelf"]:
		var it: Dictionary = RunData.item(str(h["id"]))
		used += int(it.get("cells", 1))
		if h.get("inner") is Dictionary:
			nested += 1
		var fam := str(it.get("fam", ""))
		fams[fam] = int(fams.get(fam, 0)) + 1
	return {"day": int(s["day"]), "nested": nested, "gaps": RunRules.shelf_cells(s) - used, "fams": fams,
		"ids": s["shelf"].map(func(h): return str(h["id"]))}


# ---------- eval ----------

func _eval_mode(a: Dictionary) -> int:
	var day := int(a["day"])
	var max_n := int(a.get("max", 24))
	var habit_only := a.has("habit-only")
	var night := not a.has("wild")      # 白天小场（野物）不算夜里：第八天不上钉
	var rows: Variant = _load_json(str(a["foes"]))
	var states := _states(str(a["snaps"]), day, max_n)
	var out := FileAccess.open(str(a["out"]), FileAccess.WRITE)
	for r in rows:
		var variants: Array = r.get("variants", [r["items"]])
		var res: Array = []
		for items in variants:
			res.append(_eval_one(_foe_of(r, items), states, habit_only, night))
		out.store_line(JSON.stringify({"id": r["id"], "n": states.size(), "res": res}))
		out.flush()
	return 0


func _states(dir: String, day: int, max_n: int) -> Array:
	var out: Array = []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	var names: Array = Array(d.get_files()).filter(func(f): return str(f).begins_with("d%d_" % day))
	names.sort()
	for name in names.slice(0, max_n):
		var f := FileAccess.open("%s/%s" % [dir, name], FileAccess.READ)
		out.append(f.get_var(false))
	return out


## 一套对一组存档：重摆后赢几场、照原样赢几场（都是玩家的胜负，平算半场，乘 2 存整数）。
func _eval_one(foe: Dictionary, states: Array, habit_only := false, night := true) -> Dictionary:
	var adapt := 0
	var habit := 0
	for s0 in states:
		var s: Dictionary = s0.duplicate(true)
		s["tonight"] = foe
		habit += _points(BotSmart.score(s, foe, night))
		if habit_only:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = 4242
		var best := BotSmart.score(s, foe, night)
		for order in BotSmart.candidates(s, rng):
			for start in [0, 1]:
				best = maxi(best, BotSmart.try_order(s, order, start, foe, night))
		adapt += _points(best)
	return {"adapt2": adapt, "habit2": habit}


## BotSmart.score 的分：赢在 1 万以上，输在 −1 万以下，中间是平。
func _points(score: int) -> int:
	if score > 10000:
		return 2
	if score < -10000:
		return 0
	return 1
