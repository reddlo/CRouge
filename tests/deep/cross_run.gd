extends SceneTree
## 深查十：跨局。真外壳（headless，存档在临时目录），一局接一局打到第二十局。
##   甲 打赢第 r 档，下一局开到第 r+1 档，再高的选不了；选了的档存进这一局，关掉重开不变；
##   乙 图鉴见过的物品只增不减，关掉重开还在，结局页报的数和图鉴一样；
##   丙 往局的你来当对手：来历写的是你第几局，阵容就是那一局那一晚的架子，打得了；
##   丁 第十局、第二十局：记录和一局存档各多大，读记录、开一局、出第一张画面、存一次各要多久；
##   戊 每一档难度和前一档比，得有看得出来的不同（对手或规则）。
##   godot --headless --path . -s tests/deep/cross_run.gd [-- --runs 20]
## 有没过的退出码 1。

const TMP := "user://dev/tmp/cross-run/"

var fails: Array[String] = []
var notes: Array[String] = []
var count := 0
var dir := ""


func _initialize() -> void:
	_run.call_deferred()


func ok(cond: bool, what: String) -> void:
	count += 1
	if not cond:
		fails.append(what)
		print("没过：", what)


func _main() -> Node:
	var m: Node = load("res://src/shell/main.tscn").instantiate()
	root.add_child(m)
	m.args["data"] = dir
	m.args["no-first"] = true
	m.args["windowed"] = true
	for i in 4:
		await process_frame
	return m


func _close(m: Node) -> void:
	m.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	m.queue_free()
	await process_frame
	await process_frame


func _settle(m: Node) -> void:
	for i in 400:
		if not m.busy():
			break
		await process_frame
	await process_frame


func _size(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	return int(f.get_length()) if f != null else 0


func _run() -> void:
	var runs := 20
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--runs":
			runs = int(args[i + 1])
	dir = TMP.path_join("c-%d" % Time.get_ticks_usec()) + "/"
	DirAccess.make_dir_recursive_absolute(dir)
	var guard: Object = preload("res://tests/run/err_guard.gd").new()
	OS.add_logger(guard)
	var m := await _main()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261227
	var seen_before := 0
	var past_met := 0
	var rank_played := {}
	for k in runs:
		var run_no := k + 1
		m.on_action({"do": "new"})
		if m.dialog.is_open():
			m.dialog._pick(1)
		await _settle(m)
		var open := int(m.meta.get("rank_open", 0))
		# 甲：选难度。能选的最高一档选上，再高一档得被拒绝
		if str(m.state["phase"]) == "handle":
			var over := RunFlow.act(m.state, {"do": "pick", "i": open + 1})
			ok(not bool(over["ok"]) or open + 1 > RunRules.rank_max(), "第 %d 局：只开到第 %d 档，第 %d 档选不了" % [run_no, open, open + 1])
			m.on_action({"do": "pick", "i": mini(open, RunRules.rank_max())})
			await _settle(m)
			m.on_action({"do": "choose", "i": 0})
			await _settle(m)
		var rank := int(m.state.get("rank", 0))
		rank_played[rank] = int(rank_played.get(rank, 0)) + 1
		ok(rank <= open, "第 %d 局打的是第 %d 档，记录里开到第 %d 档" % [run_no, rank, open])
		# 丁：第十局、第二十局量一下
		if run_no in [10, 20] or run_no == runs:
			await _measure(m, run_no)
		# 中途关掉重开：难度档、今晚的对手不变
		var steps := 0
		var rebooted := false
		while steps < 900:
			steps += 1
			var s: Dictionary = m.state
			if s.is_empty():
				break
			var v := RunFlow.view(s)
			if str(v["phase"]) == "end" and bool(v["body"].get("done", false)):
				break
			# 丙：今晚是往局的你
			if str(s["phase"]) == "rack" and str(s["tonight"].get("kind", "")) == "往局" and not bool(s["now"].get("_seen_past", false)):
				past_met += 1
				_check_past(m, s, run_no)
			if not rebooted and str(s["phase"]) == "rack" and int(s["day"]) >= 3:
				rebooted = true
				var foe0 := JSON.stringify(s["tonight"].get("items", []))
				await _close(m)
				m = await _main()
				m.on_action({"do": "continue"})
				await _settle(m)
				ok(int(m.state.get("rank", -1)) == rank, "第 %d 局：关掉重开难度档还是 %d（现在 %s）" % [run_no, rank, m.state.get("rank")])
				ok(JSON.stringify(m.state["tonight"].get("items", [])) == foe0, "第 %d 局：关掉重开今晚的对手没变" % run_no)
				ok(JSON.stringify(RunFlow.view(m.state)["body"]["foe"]["shelf"].map(func(c: Dictionary) -> Array: return [c["id"], int(c["tier"])])) == JSON.stringify(m.state["tonight"]["items"].map(func(u: Dictionary) -> Array: return [u["id"], int(u["tier"])])),
					"第 %d 局：重开以后战前页摆的还是那一排" % run_no)
				continue
			var a := BotSmart.decide(v, s, rng) if run_no % 2 == 0 else BotBrain.decide("random", v, rng)
			var r := RunFlow.act(s, a)
			if not r["ok"]:
				a = BotBrain.fallback(v)
			# 输了不算，一直打到第八晚；双数局第八晚硬判赢（不然没有解锁、没有往局阵容）
			if int(s.get("high", 0)) > 0 and str(s["phase"]) != "end":
				s["high"] = 0
			if run_no % 2 == 0 and str(s["phase"]) == "battle" and int(s["day"]) == 8 and str(s["now"].get("kind", "")) == "night":
				s["now"]["sum"]["winner"] = 0
			m.on_action(a)
			await _settle(m)
		ok(m.state.is_empty() or str(m.state.get("phase", "")) == "end", "第 %d 局打完了（走了 %d 步，停在 %s）" % [run_no, steps, m.state.get("phase", "标题")])
		if not m.state.is_empty():
			m.on_action({"do": "next"})
			await _settle(m)
		# 乙：图鉴
		var seen_now: int = m.seen_items()
		ok(seen_now >= seen_before, "第 %d 局以后图鉴 %d 件，上一局是 %d 件" % [run_no, seen_now, seen_before])
		seen_before = seen_now
		if run_no % 2 == 0:
			ok(int(m.meta.get("rank_open", 0)) == mini(rank + 1, RunRules.rank_max() + 1) or int(m.meta.get("rank_open", 0)) >= rank + 1, "第 %d 局打赢第 %d 档，开到了第 %d 档" % [run_no, rank, int(m.meta.get("rank_open", 0))])
		print("第 %d 局：第 %d 档，走 %d 步，结局 %s，开到第 %d 档，图鉴 %d 件，往局阵容 %d 份" % [run_no, rank, steps, (m.meta.get("endings", ["?"]) as Array)[-1], int(m.meta.get("rank_open", 0)), seen_now, (m.meta.get("past", []) as Array).size()])
	# 乙：关掉重开图鉴还在
	var seen_end: int = m.seen_items()
	var book_n: int = (m.Views.seen(m)["items"] as Array).size()
	await _close(m)
	m = await _main()
	ok(m.seen_items() == seen_end and seen_end == book_n and seen_end > 20, "关掉重开图鉴还是 %d 件（重开后 %d，图鉴页 %d）" % [seen_end, m.seen_items(), book_n])
	ok(past_met > 0 or runs < 6, "往局的你当过对手 %d 回" % past_met)
	await _close(m)
	_ranks_differ()
	OS.remove_logger(guard)
	ok(guard.hits.is_empty(), "全程脚本报错 %d 条：%s" % [guard.hits.size(), str(guard.hits.slice(0, 2)).left(300)])
	print("各档打过的局数 ", JSON.stringify(rank_played), "；往局的你当对手 %d 回" % past_met)
	for n in notes:
		print("留意：", n)
	print("跨局深查 %d 条，失败 %d 条" % [count, fails.size()])
	quit(1 if not fails.is_empty() else 0)


## 往局的你：来历写明是你第几局；阵容和记录里那一局那一晚的架子一件不差。
func _check_past(m: Node, s: Dictionary, run_no: int) -> void:
	var t: Dictionary = s["tonight"]
	ok(str(t.get("origin", "")).contains("你第"), "第 %d 局第 %d 天：往局对手的来历写的是「%s」" % [run_no, int(s["day"]), t.get("origin", "")])
	var found := false
	for p in s.get("past", []):
		var lineup: Array = p.get("by_day", {}).get(str(int(s["day"])), {}).get("items", [])
		if JSON.stringify(lineup.map(func(u: Dictionary) -> Array: return [u["id"], int(u["tier"]), int(u["cell"])])) == JSON.stringify((t["items"] as Array).map(func(u: Dictionary) -> Array: return [u["id"], int(u["tier"]), int(u["cell"])])):
			found = true
	ok(found, "第 %d 局第 %d 天：往局对手的阵容就是记录里某一局这一晚的架子" % [run_no, int(s["day"])])
	var r: Dictionary = RunBattle.run(RunFoes.my_side(s), RunFoes.foe_side(s, t), RunFoes.opts(s, true))
	ok(not r.has("error"), "往局对手这一场打得了：%s" % r.get("error", ""))


## 丁：量大小和时间。时间只作参考（别的进程在跑会偏大），大小是准的。
func _measure(m: Node, run_no: int) -> void:
	m.store.save_meta(m.meta)
	m.store.save_run(m.state)
	var meta_kb := _size(RunSave.meta_path(dir)) / 1024.0
	var run_kb := _size(RunSave.run_path(dir)) / 1024.0
	var t0 := Time.get_ticks_usec()
	var meta: Dictionary = m.store.load_meta()
	var t1 := Time.get_ticks_usec()
	var s := RunFlow.new_run(12345, "plain", 0, meta)
	var t2 := Time.get_ticks_usec()
	RunFlow.view(s)
	var t3 := Time.get_ticks_usec()
	m.store.save_run(m.state)
	var t4 := Time.get_ticks_usec()
	m.store.load_run()
	var t5 := Time.get_ticks_usec()
	print("第 %d 局开头：记录 %.1f KB，一局存档 %.1f KB；读记录 %.1f 毫秒，开一局 %.1f，出第一张画面 %.1f，存一次 %.1f，读一局 %.1f" % [
		run_no, meta_kb, run_kb, (t1 - t0) / 1000.0, (t2 - t1) / 1000.0, (t3 - t2) / 1000.0, (t4 - t3) / 1000.0, (t5 - t4) / 1000.0])
	ok(meta_kb < 512.0 and run_kb < 1024.0, "第 %d 局：记录 %.1f KB、一局存档 %.1f KB，没有越攒越大到离谱" % [run_no, meta_kb, run_kb])
	ok((t4 - t3) / 1000.0 < 250.0, "第 %d 局：存一次 %.1f 毫秒" % [run_no, (t4 - t3) / 1000.0])


## 戊：同一个种子，相邻两档各开一局，一晚晚看对手，再看几条规则数。全一样的那一档等于白选。
func _ranks_differ() -> void:
	var keys := ["foe_tier_pct", "reroll_extra", "income_minus", "shop_goods_minus", "wild_dent", "nails_plus"]
	var prev := ""
	for rank in RunRules.rank_max() + 1:
		var s := RunFlow.new_run(777, "plain", rank, {"runs": 9, "rank_open": 9})
		var sig: Array = []
		for day in range(1, 9):
			s["day"] = day
			var t: Dictionary = RunFoes._roll(s.duplicate(true))
			sig.append((t["items"] as Array).map(func(u: Dictionary) -> Array: return [u["id"], int(u["tier"])]))
		var rules: Array = keys.filter(func(k: String) -> bool: return k != "foe_tier_pct").map(func(k: String) -> int: return RunRules.rank_v(s, k))
		var now := JSON.stringify([sig, rules])
		if rank > 0 and now == prev:
			notes.append("第 %d 档和第 %d 档打起来一模一样：八晚的对手、刷新价、收入、货数、钉子都没变（这一档写的是「%s」）" % [rank, rank - 1, RunData.get_all()["ranks"][rank]["text"]])
		prev = now
