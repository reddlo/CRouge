extends SceneTree
## 生成「发出去过的包」的真存档样例：拷进那个包的提交的临时 worktree 里跑，用当时的 RunFlow 和 BotBrain 打，
## 每到新的一天清早、傍晚前、铺板材时各存一份当时的 state（和那个包写进 run.json 的一模一样）。
## godot --headless --path <旧提交的 worktree> -s res://gen_old_saves.gd -- <输出目录> <前缀>

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	var tag: String = a[1]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var s := RunFlow.new_run(11, "plain", 0, {})
	var kept := {}
	for n: int in 400:
		var v := RunFlow.view(s)
		var key := "%s-d%d-%s" % [tag, int(s.day), str(s.phase)]
		if str(s.phase) in ["map", "rack", "plank"] and not kept.has(key) and int(s.day) <= 3:
			kept[key] = true
			var f := FileAccess.open(out.path_join(key + ".json"), FileAccess.WRITE)
			f.store_string(JSON.stringify(s, " ", false))
			f.close()
		if int(s.day) > 3 or (str(s.phase) == "end"):
			break
		var r := RunFlow.act(s, BotBrain.decide("greedy", v, rng))
		if not r.ok:
			r = RunFlow.act(s, BotBrain.fallback(v))
		if not r.ok:
			break
		s = r.state
	print("OLD_SAVES ", kept.size())
	quit()
