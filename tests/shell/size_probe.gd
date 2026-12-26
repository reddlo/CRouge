extends SceneTree
## 量存档和快照有多大：会摆的玩家打一局，每天傍晚记 state 的 JSON 大小、重压快照（now.orig）、往局记录（meta_delta.past）。
func _init() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	var s := RunFlow.new_run(6, "plain", 0, {})
	var meta := RunSave.new_meta()
	for n: int in 900:
		var v := RunFlow.view(s)
		if str(s.phase) == "result" and v.can.has("retry") and int(s.day) in [1, 4, 8]:
			var r0 := RunFlow.act(s, {"do": "retry"})
			if r0.ok:
				print("SIZE 第%d天 重压快照 now.orig %d 字节；整份 state %d 字节" % [s.day, JSON.stringify(r0.state.now.get("orig", {})).length(), JSON.stringify(r0.state).length()])
		if str(s.phase) == "map" and int(s.step) == 1:
			print("SIZE 第%d天清早 state %d 字节，history %d 条" % [s.day, JSON.stringify(s).length(), (s.history as Array).size()])
		if str(s.phase) == "end" and bool(s.now.get("done", false)):
			meta = RunSave.merge_meta(meta, s)
			print("SIZE 收场：meta %d 字节，往局记录 %d 字节" % [JSON.stringify(meta).length(), JSON.stringify(meta.past).length()])
			break
		var r := RunFlow.act(s, BotSmart.decide(v, s, rng))
		if not r.ok:
			r = RunFlow.act(s, BotBrain.fallback(v))
		if not r.ok:
			break
		s = r.state
	quit()
