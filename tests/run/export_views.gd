extends SceneTree
## 跑真局，把每种 phase 第一次出现的画面数据导出成 tests/fixtures/views/<phase>.json。
## 手写的变体（-long、-full 之类最长文字、最挤架子）不动。
## 用法：godot --headless --path . -s tests/run/export_views.gd


func _init() -> void:
	var got := {}
	for seed in range(1, 60):
		for bot in ["random", "greedy"]:
			_scan(bot, seed, got)
	var h := RunFlow.new_run(1, "", 0, {})
	got["handle"] = RunFlow.view(h)
	var dir := ProjectSettings.globalize_path("res://tests/fixtures/views/")
	for ph in got:
		var f := FileAccess.open(dir.path_join("%s.json" % ph), FileAccess.WRITE)
		f.store_string(JSON.stringify(got[ph], " ", false) + "\n")
		f.close()
	print("导出 %d 种：%s" % [got.size(), ", ".join(got.keys())])
	quit(0)


func _scan(bot: String, seed: int, got: Dictionary) -> void:
	var s := RunFlow.new_run(seed, "plain", 0, {})
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for n in 600:
		var v := RunFlow.view(s)
		var ph := str(v["phase"])
		var key := ph
		if ph == "event" and v["body"].get("reply") is Dictionary:
			key = "event-reply"
		if ph == "end" and str(v["body"]["kind"]) == "":
			key = "end"
		elif ph == "end":
			key = {"先住下": "end-high", "动了一下": "end-swallowed", "本户": "end-benhu", "今晚我来": "end-under", "平": "end-flat"}.get(str(v["body"]["kind"]), "end-other")
		if not got.has(key) and int(v["top"]["day"]) >= (3 if ph == "rack" else 1):
			got[key] = v
		if ph == "end" and bool(v["body"].get("done", false)):
			return
		var a := BotBrain.decide(bot, v, rng)
		if ph == "map" and bot == "random":
			for o in v["body"]["options"]:
				if str(o["kind"]) == "事" and rng.randf() < 0.7:
					a = {"do": "go", "i": int(o["i"])}
		var r := RunFlow.act(s, a)
		if not r["ok"]:
			r = RunFlow.act(s, BotBrain.fallback(v))
		s = r["state"]
