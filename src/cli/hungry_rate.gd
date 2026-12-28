extends SceneTree
## 空着肚子的大口袋难多少（统筹 12-27 写作线第 5 条「量一下难度别差太多」）：
## 自动玩家打到第 4 到 7 天傍晚，拿当时的架子各跟大口袋的当天阵容、少一件的阵容压一场，比赢的场数。
## 用法：godot --headless --path . -s src/cli/hungry_rate.gd -- [--runs 60] [--seed 1]

func _init() -> void:
	var a := {"runs": 60, "seed": 1}
	var args := Array(OS.get_cmdline_user_args())
	for i in range(0, args.size() - 1):
		if str(args[i]).begins_with("--"):
			a[str(args[i]).trim_prefix("--")] = int(args[i + 1])
	var n := 0
	var win_full := 0
	var win_hungry := 0
	for r in int(a["runs"]):
		var s := RunFlow.new_run(int(a["seed"]) * 1000 + r, "plain", 0, {})
		var rng := RandomNumberGenerator.new()
		rng.seed = r
		var done := {}
		for k in 900:
			var v := RunFlow.view(s)
			if str(v["phase"]) == "end":
				break
			var day := int(s["day"])
			if str(s["phase"]) == "rack" and day >= 4 and day <= 7 and not done.has(day):
				done[day] = true
				var t := RunFoes.prefab_of(s, day, "撑着")
				if not t.is_empty():
					t = t.duplicate(true)
					t["name"] = "撑着"
					t["kind"] = "住户"
					var me := RunFoes.my_side(s)
					var opts := RunFoes.opts(s, true)
					var full := RunBattle.run(me, RunFoes.foe_side(s, t), opts)
					s["flags"]["撑着.空着肚子"] = true
					var h := RunFoes.hungry(s, t)
					var hung := RunBattle.run(RunFoes.my_side(s), RunFoes.foe_side(s, h), opts)
					s["flags"].erase("撑着.空着肚子")
					n += 1
					win_full += 1 if int(full.get("winner", 1)) == 0 else 0
					win_hungry += 1 if int(hung.get("winner", 1)) == 0 else 0
			var r2 := RunFlow.act(s, BotBrain.decide("greedy", v, rng))
			if not r2["ok"]:
				r2 = RunFlow.act(s, BotBrain.fallback(v))
				if not r2["ok"]:
					break
			s = r2["state"]
			if str(s["phase"]) == "result":
				s["high"] = 0
	print("跟大口袋压了 %d 场：照常赢 %d 场（%d%%），空着肚子（少一件）赢 %d 场（%d%%）" % [n, win_full, roundi(100.0 * win_full / maxi(1, n)), win_hungry, roundi(100.0 * win_hungry / maxi(1, n))])
	quit(0)
