extends SceneTree
## 失败框「可以试试」试算（第七轮试玩）：机器人打真局，每输一场照建议改架子再打同一场，看我方是不是更重。
## 用法：godot --headless --path . -s tests/run/loss_tip_sim.gd -- [局数]
## 配件、升级两条没法自动照做，只计数不算进比例。

func _init() -> void:
	var runs := 40
	for a in OS.get_cmdline_user_args():
		if a.is_valid_int():
			runs = int(a)
	var stats := {}
	var heavier := 0
	var tried := 0
	var samples: Array = []
	for seed in runs:
		for bot in ["random", "greedy"]:
			var s := RunFlow.new_run(3000 + seed, "plain", 0, {"runs": 1})
			var rng := RandomNumberGenerator.new()
			rng.seed = 3000 + seed
			var seen_battle := -1
			for step in 900:
				var v := RunFlow.view(s)
				if str(v["phase"]) == "end" and bool(v["body"].get("done", false)):
					break
				if str(s["phase"]) == "battle" and seen_battle != step - 1:
					seen_battle = step
					for r in _checks(s):
						stats[r.kind] = int(stats.get(r.kind, 0)) + 1
						if r.has("heavier"):
							var k: String = r.kind
							if not stats.has(k + "·更重"):
								stats[k + "·更重"] = 0
							stats[k + "·更重"] = int(stats[k + "·更重"]) + (1 if r.heavier else 0)
							if k.begins_with("给出的"):
								tried += 1
								heavier += 1 if r.heavier else 0
							if samples.size() < 14:
								samples.append("%s %s → %d（原来 %d）" % [r.kind, r.text, r.after, r.before])
				var r2 := RunFlow.act(s, BotBrain.decide(bot, v, rng))
				if not r2["ok"]:
					r2 = RunFlow.act(s, BotBrain.fallback(v))
				s = r2["state"]
	for line in samples:
		print(line)
	print("TIP_SIM 各条：", stats, "  照做后更重 %d / %d = %.0f%%" % [heavier, tried, 100.0 * heavier / maxf(1, tried)])
	quit()


## 这一场给出的那条（first），再把后面几条各自单独试一遍（合成、挂上、放进去），各自算比例。
func _checks(s: Dictionary) -> Array:
	var now: Dictionary = s["now"]
	var sum: Dictionary = now.get("sum", {})
	if str(sum.get("tip", "")) == "":
		return []
	var res := RunBattle.run(now["me"], now["foe"], now["opts"])
	var out: Array = []
	var first: Dictionary = RunLossTip.plan(s, now["me"], now["foe"], now["opts"], res)
	out.append(_try(s, res, first, "给出的·"))
	for p in [RunLossTip._merge(s), RunLossTip._hang(s), RunLossTip._unused(s)]:
		if not p.is_empty() and str(p.get("kind", "")) != "part":
			out.append(_try(s, res, p, "单试·"))
	return out


func _try(s: Dictionary, res: Dictionary, p: Dictionary, tag: String) -> Dictionary:
	var now: Dictionary = s["now"]
	var out := {"kind": tag + str(p.get("kind", "")), "text": str(p.get("text", ""))}
	var trial: Dictionary = s.duplicate(true)
	var err := "跳过"
	match str(p.get("kind", "")):
		"move", "hang":
			err = RunShelf.move(trial, int(p["uid"]), int(p["cell"]))
		"merge":
			err = RunSys.merge(trial, int(p["a"]), int(p["b"]), [])
		"nest":
			err = RunSys.nest(trial, int(p["uid"]), int(p["into"]))
	if err != "":
		return out
	var again := RunBattle.run(RunFoes.my_side(trial), now["foe"], now["opts"])
	out["before"] = int(res.get("pressure", [0, 0])[0])
	out["after"] = int(again.get("pressure", [0, 0])[0])
	out["heavier"] = out.after > out.before
	return out
