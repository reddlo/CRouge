extends SceneTree
## 某一段场面在自动玩家手里出现几成（统筹 12-27 写作线第 4 条：第六天倒倒那拍要到六成以上）。
## 用法：godot --headless --path . -s src/cli/scene_rate.gd -- [--runs 100] [--seed 1] [--scene daodao_shortest] [--keep 1] [--chain 10]
## --go_event 1：路口有「事」就去（跟 play_scenes 一样），量「能碰上」；默认 0 照自动玩家自己挑。
## --chain：每几局接着用同一份存档（第一局、第二局……），像真玩家一局接一局；1 就是每局都是第一局。
## 三种自动玩家轮着打；--keep 1（默认）不让高满三晚提前收场，每局都走到第八天，量的是「走到那天时出没出」。
## 印：路口摆出来的局数、真进去的局数、其中短版几局。

var a := {"runs": 100, "seed": 1, "scene": "daodao_shortest", "keep": 1, "chain": 10, "go_event": 0}


func _init() -> void:
	var args := Array(OS.get_cmdline_user_args())
	for i in range(0, args.size() - 1):
		if str(args[i]).begins_with("--"):
			var k := str(args[i]).trim_prefix("--")
			a[k] = str(args[i + 1]) if k == "scene" else int(args[i + 1])
	var offered := 0
	var entered := 0
	var short := 0
	var reached := 0
	var meta := RunSave.new_meta()
	var first := {"runs": 0, "offered": 0}
	for r in int(a["runs"]):
		if r % maxi(1, int(a["chain"])) == 0:
			meta = RunSave.new_meta()
		var no := int(meta.get("runs", 0)) + 1
		var res := _play(int(a["seed"]) * 1000 + r, meta, ["random", "greedy", "spec"][r % 3])
		meta = RunSave.merge_meta(meta, res["state"])
		if no == 1:
			first["runs"] += 1
			first["offered"] += int(res["offered"])
		offered += int(res["offered"])
		entered += int(res["entered"])
		short += int(res["short"])
		reached += int(res["reached"])
	var day := int(RunData.get_all()["scenes"].filter(func(sc): return str(sc["id"]) == str(a["scene"]))[0].get("when", {}).get("day", [0])[0])
	print("%s：打 %d 局，走到第 %d 天 %d 局；路口摆出来 %d 局（%d%%），真进去 %d 局，其中短版 %d 局" % [
		a["scene"], int(a["runs"]), day, reached, offered, roundi(100.0 * offered / maxi(1, int(a["runs"]))), entered, short])
	print("其中第一局 %d 局，摆出来 %d 局；第二局起 %d 局，摆出来 %d 局" % [first["runs"], first["offered"], int(a["runs"]) - first["runs"], offered - first["offered"]])
	quit(0)


func _play(seed: int, meta: Dictionary, bot: String) -> Dictionary:
	var out := {"offered": 0, "entered": 0, "short": 0, "reached": 0, "state": {}}
	var s := RunFlow.new_run(seed, "plain", 0, meta)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var want := str(a["scene"])
	for n in 900:
		var v := RunFlow.view(s)
		if str(v["phase"]) == "end" and bool(v["body"].get("done", false)):
			break
		if str(s["phase"]) == "map":
			if int(s["day"]) == 6:
				out["reached"] = 1
			for o in s["now"].get("options", []):
				if o is Dictionary and str(o.get("pay", {}).get("scene", "")) == want:
					out["offered"] = 1
		if str(s["phase"]) == "event" and str(s["now"].get("kind", "")) == "scene" and str(s["now"].get("id", "")) == want:
			out["entered"] = 1
			if RunScenesData.is_short(s, RunEvents.scene_of(s)):
				out["short"] = 1
		var act := BotBrain.decide(bot, v, rng)
		if int(a["go_event"]) == 1 and str(v["phase"]) == "map":
			for o in v["body"]["options"]:
				if str(o["kind"]) == "事":
					act = {"do": "go", "i": int(o["i"])}
		var r := RunFlow.act(s, act)
		if not r["ok"]:
			r = RunFlow.act(s, BotBrain.fallback(v))
			if not r["ok"]:
				break
		s = r["state"]
		if str(s["phase"]) == "result" and int(a["keep"]) == 1:
			s["high"] = 0
	out["state"] = s
	return out
