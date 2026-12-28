extends SceneTree
## 深查一：一局的状态。自动玩家整局打，每一步都查三样——
##   甲 只读的不许改状态：看画面、问预览、做一个不成立的动作以后，状态一个字不变；
##   乙 任何一步存了再读，接着走和不存不读走出来的一模一样（存档会把整数键变成字、把 2.0 变成 2）；
##   丙 同一个状态同一个动作算两遍，结果一样（没有藏在类里的记忆）。
## 用法：godot --headless --path . -s tests/deep/state_fuzz.gd -- [--seed 1] [--runs 6] [--bots random,smart] [--run 5] [--handle plain] [--rank 0]
## 有问题退出码 1。

const MAX_ACTS := 700

var problems: Array = []
var steps := 0
var chaos := false
var immortal := false
var acts_seen := {}


func _init() -> void:
	var a := _args()
	var bots: Array = str(a.get("bots", "random,smart")).split(",")
	var runs := int(a.get("runs", 4))
	var seed0 := int(a.get("seed", 1))
	chaos = a.has("chaos")
	immortal = a.has("immortal")
	for b in bots:
		for k in runs:
			var t0 := Time.get_ticks_msec()
			var day := play(str(b), seed0 + k, int(a.get("rank", 0)), int(a.get("run", 1)), str(a.get("handle", "plain")))
			print("%s 种子 %d 到第 %d 天，%.1f 秒，问题累计 %d" % [b, seed0 + k, day, (Time.get_ticks_msec() - t0) / 1000.0, problems.size()])
	print("真存真读 %d 回；核过今晚的对手 %d 晚，其中预制住户按难度档 %s" % [stored, foes_checked, JSON.stringify(foe_sets)])
	print("共 %d 步，核过价 %d 笔，问题 %d 条，动作 %s" % [steps, checked, problems.size(), JSON.stringify(acts_seen)])
	for k in floats:
		print("小数写法：", floats[k])
	for p in problems.slice(0, 40):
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


## 和真存盘一样：写成字再读回来。
static func disk(s: Dictionary) -> Dictionary:
	var j := JSON.new()
	j.parse(JSON.stringify(s, " ", false))
	return RunData._ints(j.data)


static func text(v: Variant) -> String:
	return JSON.stringify(v)


## 两份东西头一处不一样的地方，给人看的路径。
static func first_diff(a: Variant, b: Variant, path: String = "") -> String:
	if typeof(a) != typeof(b):
		return "%s：类型 %s ≠ %s（%s / %s）" % [path, type_string(typeof(a)), type_string(typeof(b)), str(a).left(60), str(b).left(60)]
	if a is Dictionary:
		for k in a:
			if not b.has(k):
				return "%s.%s：后一份没有" % [path, k]
			var d := first_diff(a[k], b[k], "%s.%s" % [path, k])
			if d != "":
				return d
		for k in b:
			if not a.has(k):
				return "%s.%s：前一份没有" % [path, k]
		return ""
	if a is Array:
		if a.size() != b.size():
			return "%s：长度 %d ≠ %d" % [path, a.size(), b.size()]
		for i in a.size():
			var d2 := first_diff(a[i], b[i], "%s[%d]" % [path, i])
			if d2 != "":
				return d2
		return ""
	return "" if a == b else "%s：%s ≠ %s" % [path, str(a).left(80), str(b).left(80)]


func play(bot: String, seed: int, rank: int, run_no: int, handle: String) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7919 + bot.hash()
	var meta := {"runs": run_no - 1}
	if run_no > 1:
		meta["unlocked"] = ["plain", "jia", "gou", "dou", "tao", "ding"]
		meta["rank_open"] = rank
	var s := RunFlow.new_run(seed, handle, rank, meta)
	for n in MAX_ACTS:
		var tag := "%s/%d 第 %d 天第 %d 步 %s" % [bot, seed, int(s.get("day", 0)), int(s.get("step", 0)), s["phase"]]
		var before := text(s)
		var v := RunFlow.view(s)
		if str(v["phase"]) == "end" and bool(v["body"].get("done", false)):
			break
		var action := BotSmart.decide(v, s, rng) if bot == "smart" else BotBrain.decide(bot, v, rng)
		_invariants(s, tag)
		# 乱点：四回里有一回不照机器人的走，随手整理一下架子、当面交委托
		if chaos and rng.randf() < 0.25:
			var wild: Array = _pokes(s, rng)
			if v["can"].has("deliver") and not v["body"].get("deliver", []).is_empty():
				wild.append({"do": "deliver", "uid": int(v["body"]["deliver"][0]["uid"])})
			if not wild.is_empty():
				var w: Dictionary = wild[rng.randi() % wild.size()]
				if bool(RunFlow.act(s, w)["ok"]):
					action = w
		if str(s["phase"]) == "battle":
			_stale(s, tag)
		# 甲
		RunFlow.preview(s, action)
		for extra in _pokes(s, rng):
			RunFlow.preview(s, extra)
		RunFlow.act(s, {"do": "没有这个动作"})
		RunFlow.act(s, {"do": "go", "i": 99})
		RunFlow.act(s, {"do": "buy", "i": 99})
		if text(s) != before:
			problems.append("%s 只读的操作改了状态：%s" % [tag, first_diff(JSON.parse_string(before), JSON.parse_string(text(s)))])
			s = RunData._ints(JSON.parse_string(before))
		# 乙、丙
		var back := disk(s)
		if n % 7 == 0:
			_real_store(s, back, tag)
		if text(RunFlow.view(back)) != text(v):
			var d0 := first_diff(JSON.parse_string(text(v)), JSON.parse_string(text(RunFlow.view(back))))
			if d0 != "":
				problems.append("%s 存读以后画面不一样：%s" % [tag, d0])
			else:
				_float_note(first_diff(v, RunFlow.view(back)))
		var res := RunFlow.act(s, action)
		if not res["ok"]:
			action = BotBrain.fallback(v)
			res = RunFlow.act(s, action)
			if not res["ok"]:
				problems.append("%s 卡住：%s → %s" % [tag, JSON.stringify(action), res["error"]])
				break
		_prices(v, s, action, res, tag)
		_same_foe(v, s, action, res, tag)
		var again := RunFlow.act(s, action)
		var res2 := RunFlow.act(back, action)
		var t1 := text(disk(res["state"]))
		if text(disk(again["state"])) != t1:
			problems.append("%s 同一步算两遍不一样（%s）：%s" % [tag, JSON.stringify(action), first_diff(JSON.parse_string(t1), JSON.parse_string(text(disk(again["state"]))))])
		if bool(res2["ok"]) != bool(res["ok"]) or text(disk(res2["state"])) != t1:
			problems.append("%s 存读以后走一步不一样（%s）：%s" % [tag, JSON.stringify(action), first_diff(JSON.parse_string(t1), JSON.parse_string(text(disk(res2["state"]))))])
		# 往下走的那一份轮着用读回来的和没读的，两条路都踩到
		s = res2["state"] if n % 2 == 0 and bool(res2["ok"]) else res["state"]
		steps += 1
		# 不死：输了也把次数抹掉接着走，为的是让乱选的机器人也走得到第八天，后几天的事和委托才踩得到
		if immortal and int(s.get("high", 0)) > 0 and str(s["phase"]) != "end":
			s["high"] = 0
		acts_seen[str(action["do"])] = int(acts_seen.get(str(action["do"]), 0)) + 1
		if n == MAX_ACTS - 1:
			problems.append("%s/%d 走了 %d 步还没完" % [bot, seed, MAX_ACTS])
	return int(s.get("day", 0))


## 今晚的对手只有一套：顶栏、战前页摆给你看的那排，和点了开打以后真上场的那排，逐件一样（编号、等级、格子）；
## 预制住户在难度档 1 到 3 用的得是那一套写给这一档的阵容。
var foes_checked := 0
var foe_sets := {}


func _same_foe(v: Dictionary, s: Dictionary, action: Dictionary, res: Dictionary, tag: String) -> void:
	if str(s["phase"]) != "rack" or str(action.get("do", "")) != "fight" or not bool(res["ok"]):
		return
	foes_checked += 1
	var key := func(arr: Array) -> String:
		return JSON.stringify(arr.map(func(u: Dictionary) -> Array: return [str(u["id"]), int(u["tier"]), int(u["cell"])]))
	var shown: String = key.call(v["body"]["foe"]["shelf"])
	var top: String = key.call(v["top"]["tonight"].get("shelf", []))
	var real: String = key.call(res["state"]["now"]["foe"]["items"])
	if shown != real or top != real:
		problems.append("%s 摆给你看的对手和真上场的不一样：战前页 %s，顶栏 %s，上场 %s" % [tag, shown.left(120), top.left(120), real.left(120)])
	var t: Dictionary = s["tonight"]
	var set_id := str(t.get("set", ""))
	if set_id == "" or str(t.get("kind", "")) != "住户":
		return
	for x in RunData.cached_json("res://data/foes/d%s.json" % set_id.get_slice("-", 0).trim_prefix("d"), []):
		if str(x.get("id", "")) != set_id:
			continue
		var r := mini(int(s.get("rank", 0)), 3)
		var want: Array = x["by_rank"][str(r)]["items"] if r > 0 and x.get("by_rank", {}).has(str(r)) else x["items"]
		if r == 0 and int(s.get("run_no", 0)) == 1:   # 头一局第 0 档放软（economy.json 的 first_run_foe_pct）
			want = RunFoes.soften(want, RunFoes.first_run_pct(int(s["day"])), x.get("key", []))
		var want_ids: Array = want.map(func(u: Dictionary) -> Array: return [str(u["id"]), int(u["tier"])])
		var got_ids: Array = (t["items"] as Array).map(func(u: Dictionary) -> Array: return [str(u["id"]), int(u["tier"])])
		foe_sets["%d" % r] = int(foe_sets.get("%d" % r, 0)) + 1
		if JSON.stringify(want_ids) != JSON.stringify(got_ids):
			problems.append("%s 难度档 %d 的 %s 用的不是这一档的阵容：该是 %s，现在 %s" % [tag, int(s.get("rank", 0)), set_id, str(want_ids).left(120), str(got_ids).left(120)])


## 画面上标的价和真付的、真得的一样：买货、买配件、刷新、卖。
func _prices(v: Dictionary, s: Dictionary, action: Dictionary, res: Dictionary, tag: String) -> void:
	if not bool(res["ok"]):
		return
	var after: Dictionary = res["state"]
	var body: Dictionary = v["body"]
	var shown := -1
	match str(action["do"]):
		"buy":
			if action.has("part"):
				shown = int(body["parts"][int(action["part"])]["price"])
			else:
				shown = int(body["goods"][int(action["i"])]["price"])
		"reroll":
			shown = int(body["reroll"])
		"sell":
			for c in v["shelf"]["items"] + v["bag"]["items"]:
				if int(c["uid"]) == int(action.get("uid", 0)):
					var re := RegEx.create_from_string("^卖了.*，得 ([0-9]+) 金币")
					for e in res["events"]:
						var m := re.search(str(e))
						if m != null and int(m.get_string(1)) != int(c.get("sell", -1)):
							problems.append("%s 卖价标 %d，真得 %d（%s）" % [tag, int(c.get("sell", -1)), int(m.get_string(1)), c.get("name", "")])
			return
		_:
			return
	checked += 1
	if int(after.get("last_paid", -1)) != shown:
		problems.append("%s %s 标价 %d，真付 %d" % [tag, JSON.stringify(action), shown, int(after.get("last_paid", -1))])
	if int(after["money"]) > int(s["money"]):
		problems.append("%s %s 花钱以后钱反而多了：%d → %d" % [tag, JSON.stringify(action), int(s["money"]), int(after["money"])])


var checked := 0


## 走真的存取那条路（写临时文件、改名、读回、迁移和验收）：哪一步的状态都得存得下、读得回、读回来一字不差。
const Store := preload("res://src/shell/store.gd")
var stored := 0


func _real_store(s: Dictionary, back: Dictionary, tag: String) -> void:
	var st: Object = Store.new("user://dev/tmp/deep-fuzz-%d/" % OS.get_process_id())
	if not st.save_run(s):
		problems.append("%s 存不下：%s" % [tag, st.take_errors()])
		return
	var got: Dictionary = st.load_run()
	stored += 1
	if got.is_empty():
		problems.append("%s 存下的这一步读不回来：%s" % [tag, st.take_errors()])
	elif text(got) != text(back):
		problems.append("%s 真存真读以后不一样：%s" % [tag, first_diff(JSON.parse_string(text(back)), JSON.parse_string(text(got)))])


## 每一步都该成立的事：钱不为负、格子不叠、编号不重、每天只压一晚、委托指着的东西还在。
func _invariants(s: Dictionary, tag: String) -> void:
	if int(s["money"]) < 0:
		problems.append("%s 钱是负的：%d" % [tag, int(s["money"])])
	var uids := {}
	var all: Array = []
	for h in s["shelf"] + s["bag"]:
		all.append(h)
		if h.get("inner") is Dictionary and int(h["inner"].get("uid", 0)) > 0:
			all.append(h["inner"])
	for a in s.get("away", []):
		if a.get("item") is Dictionary:
			all.append(a["item"])
	for h in all:
		var u := int(h.get("uid", 0))
		if uids.has(u):
			problems.append("%s 两件物品同一个编号 %d（%s、%s）" % [tag, u, uids[u], h.get("id", "")])
		uids[u] = str(h.get("id", ""))
		if u >= int(s.get("next_uid", 1)):
			problems.append("%s 物品编号 %d 不小于下一个要发的 %d" % [tag, u, int(s.get("next_uid", 1))])
	var occ := {}
	for h in s["shelf"]:
		for k in RunShelf.cells_of(h):
			var c := int(h["cell"]) + k
			if c < 1 or c > RunRules.shelf_cells(s) or occ.has(c):
				problems.append("%s 第 %d 格摆得不对（%s）" % [tag, c, h["id"]])
			occ[c] = true
	for h in s["bag"]:
		if int(h["cell"]) != 0:
			problems.append("%s 背包里的 %s 带着格号 %d" % [tag, h["id"], int(h["cell"])])
	if s["bag"].size() > RunRules.bag_cells(s):
		problems.append("%s 背包超了" % tag)
	var days := {}
	for r in s["history"]:
		if days.has(int(r["day"])):
			problems.append("%s 第 %d 天压了两晚" % [tag, int(r["day"])])
		days[int(r["day"])] = true
	if str(s["phase"]) in ["map", "shop", "event", "wild", "rack", "plank"] and int(s["day"]) > 0 and s["history"].size() != int(s["day"]) - 1:
		problems.append("%s 第 %d 天白天，压过的晚数却是 %d" % [tag, int(s["day"]), s["history"].size()])
	for r in s["quests"]:
		if not uids.has(int(r["uid"])):
			problems.append("%s 委托 %s 指着的物品 %d 不在了" % [tag, r.get("id", ""), int(r["uid"])])
	for h in all:
		var q := str(h.get("quest", ""))
		if q != "" and q != "qiantiao_iou" and not s["quests"].any(func(r): return int(r["uid"]) == int(h["uid"])):
			problems.append("%s %s 里面装着委托 %s，委托栏里却没有" % [tag, h["id"], q])
	if int(s.get("step", 0)) > int(RunEconomy.e("steps")) + 3:  # 没进过摊的那天多一步货郎
		problems.append("%s 走到了第 %d 步" % [tag, int(s["step"])])


## 停在战斗那一步的存档读回来，画面会重打一场；打出来的胜负要和存着的一样，不然会被当成旧版本的局跳过不演。
func _stale(s: Dictionary, tag: String) -> void:
	var now: Dictionary = disk(s)["now"]
	var o: Dictionary = now["opts"].duplicate(true)
	o["log"] = true
	var r: Dictionary = RunBattle.run(now["me"], now["foe"], o)
	if r.has("error"):
		if str(now["sum"].get("reason", "")) != "出错":
			problems.append("%s 存读以后这一场打不了：%s" % [tag, r["error"]])
	elif int(r["winner"]) != int(now["sum"]["winner"]):
		problems.append("%s 存读以后重打，胜负从 %d 变成 %d" % [tag, int(now["sum"]["winner"]), int(r["winner"])])


## 只是 5.0 和 5 的差别：每个位置记一次，最后单列（画面上可能把 5.0 印出来）。
var floats := {}


func _float_note(d: String) -> void:
	var key := RegEx.create_from_string("\\[\\d+\\]").sub(d.get_slice("：", 0), "[]", true)
	if not floats.has(key):
		floats[key] = d


## 随手问几个整理架子的预览：挪、收、卖、合、套。
func _pokes(s: Dictionary, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	var all: Array = s["shelf"] + s["bag"]
	if all.is_empty():
		return out
	var h: Dictionary = all[rng.randi() % all.size()]
	var g: Dictionary = all[rng.randi() % all.size()]
	out.append({"do": "move", "uid": int(h["uid"]), "cell": 1 + rng.randi() % 9})
	out.append({"do": "bag", "uid": int(h["uid"])})
	out.append({"do": "sell", "uid": int(h["uid"])})
	out.append({"do": "merge", "a": int(h["uid"]), "b": int(g["uid"])})
	out.append({"do": "nest", "uid": int(h["uid"]), "into": int(g["uid"])})
	out.append({"do": "take_out", "uid": int(g["uid"])})
	return out
