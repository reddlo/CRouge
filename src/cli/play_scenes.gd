extends SceneTree
## 场面覆盖：自动玩家连着打很多局（跨局存档接着用），能去「事」就去，看每段场面有没有出现过。
## 用法：godot --headless --path . -s src/cli/play_scenes.gd -- [--chains 8] [--runs 12] [--seed 1]
## 印出从没出现过的场面和它们的出现条件，退出码 0。

var seen := {}
var choice_seen := {}
var errors: Array = []
var cheat := true


func _init() -> void:
	var a := {"chains": 8, "runs": 12, "seed": 1}
	var args := Array(OS.get_cmdline_user_args())
	for i in range(0, args.size() - 1):
		if str(args[i]).begins_with("--"):
			a[str(args[i]).trim_prefix("--")] = int(args[i + 1])
	var total := 0
	for c in int(a["chains"]):
		var meta := RunSave.new_meta()
		for r in int(a["runs"]):
			var s := _play(int(a["seed"]) * 1000 + c * 100 + r, meta, ["random", "greedy", "spec"][r % 3])
			meta = RunSave.merge_meta(meta, s)
			total += 1
	var all: Array = RunData.get_all()["scenes"]
	var never: Array = all.filter(func(sc): return not seen.has(str(sc["id"])))
	print("打了 %d 局，场面 %d 段，出现过 %d 段，从没出现 %d 段。" % [total, all.size(), all.size() - never.size(), never.size()])
	for sc in never:
		var w: Dictionary = sc.get("when", {})
		print("  %-24s %-10s 第%s天 %s %s" % [sc["id"], sc.get("kind", ""), w.get("day", []), sc.get("cast", []),
			JSON.stringify({"shelf": w.get("shelf", []), "history": w.get("history"), "flags_all": w.get("flags_all", []), "ending": w.get("ending")})])
	for e in errors.slice(0, 20):
		print("错：", e)
	print("")
	print(forced(never))
	quit(0)


## 自然没出现的，硬摆出来：直接进这段场面，每个选项各选一遍（选不了的写缺什么），看动词结不结算、出不出错。
func forced(list: Array) -> String:
	var out: Array = ["硬摆一遍（不看出现条件，直接进场面，每个选项各选一次）："]
	for sc in list:
		if str(sc.get("kind", "")) == "ending":
			continue
		var res: Array = []
		for i in sc["choices"].size():
			res.append(_force_one(sc, i))
		out.append("  %-24s %s" % [sc["id"], "；".join(res)])
	return "\n".join(out)


func _force_one(sc: Dictionary, i: int) -> String:
	var s := RunFlow.new_run(77, "plain", 0, RunSave.new_meta())
	s["day"] = int(sc.get("when", {}).get("day", [3])[0])
	s["money"] = 30
	for id in ["menkan", "hulupiao", "dadutan", "yaxiangdi", "guogai", "louqiqiu"]:
		RunShelf.place_new(s, RunShelf.new_item(s, id, 2))
	RunVerbs.quest_in(s, int(s["shelf"][1]["uid"]), 1)
	s["phase"] = "event"
	RunEvents.start_scene(s, sc)
	var bind: Dictionary = s["now"]["bind"]
	if bind.has("_fail"):
		return "%d:绑不到 %s" % [i, bind["_fail"]]
	var r := RunFlow.act(s, {"do": "choose", "i": i})
	if not r["ok"]:
		return "%d:%s" % [i, r["error"]]
	var s2: Dictionary = r["state"]
	if str(s2["phase"]) == "pick":
		r = RunFlow.act(s2, {"do": "pick", "i": 0})
		if not r["ok"]:
			return "%d:挑一件失败 %s" % [i, r["error"]]
	return "%d:成" % i


func _play(seed: int, meta: Dictionary, bot: String) -> Dictionary:
	var s := RunFlow.new_run(seed, "plain", 0, meta)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for n in 700:
		var v := RunFlow.view(s)
		_note(s, v)
		if str(v["phase"]) == "end" and bool(v["body"].get("done", false)):
			break
		var act := BotBrain.decide(bot, v, rng)
		if str(v["phase"]) == "map":
			for o in v["body"]["options"]:
				if str(o["kind"]) == "事":
					act = {"do": "go", "i": int(o["i"])}
		if str(v["phase"]) == "event" and v["can"].has("choose"):
			var ok: Array = v["body"]["choices"].filter(func(c): return c["ok"])
			if not ok.is_empty():
				act = {"do": "choose", "i": int(ok[rng.randi() % ok.size()]["i"])}
		var r := RunFlow.act(s, act)
		if not r["ok"]:
			r = RunFlow.act(s, BotBrain.fallback(v))
			if not r["ok"]:
				errors.append("%d %s %s" % [seed, v["phase"], r["error"]])
				break
		s = r["state"]
		if str(s["phase"]) == "result" and cheat:
			s["high"] = 0  # 覆盖测试专用：不让高满三晚提前收场，好走到后几天
	return s


func _note(s: Dictionary, v: Dictionary) -> void:
	if str(v["phase"]) == "event" and str(s["now"].get("kind", "")) == "scene":
		seen[str(s["now"]["id"])] = true
	if str(v["phase"]) == "end" and str(v["body"]["kind"]) != "":
		var id := str(RunEnd.SCENE_OF.get(str(v["body"]["kind"]), ""))
		if str(v["body"]["kind"]) == "平" and int(s.get("hist", {}).get("fengkou_layers", 6)) <= 1:
			id = "ending_flat_last"
		seen[id] = true
