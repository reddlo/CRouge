extends RefCounted
## 第二轮代码审查（docs/reports/2026-12-26-code-review-2.json）骨架这半边的回归测试。
## 由 tests/run/run_tests.gd 调用：每条 t_* 收一个 ok(cond, what) 回调。

var ok: Callable


func run(cb: Callable) -> void:
	ok = cb
	for t in [
		"t_retry_snapshot", "t_end_fallback",
	]:
		call(t)


func fresh(seed: int = 5) -> Dictionary:
	return RunFlow.new_run(seed, "plain", 0, {})


func step(s: Dictionary, a: Dictionary, what: String = "") -> Dictionary:
	var r := RunFlow.act(s, a)
	if what != "":
		ok.call(r["ok"], "%s（%s）" % [what, r["error"]])
	return r["state"] if r["ok"] else s


## 骨架 4：重压那场不算数——整局回到重压之前，再结算原来那场。
func t_retry_snapshot() -> void:
	var s := fresh()
	s["money"] = 10
	RunShelf.place_new(s, RunShelf.new_item(s, "lengbandeng", 0))
	RunNight.enter_rack(s)
	s = step(s, {"do": "fight"}, "重压：开打")
	s = step(s, {"do": "next"}, "重压：看结果")
	var direct := step(s, {"do": "next"}, "重压：直接走")
	var r := step(s, {"do": "retry"}, "重压：点重压")
	var sold_uid := int(r["shelf"][0]["uid"])
	r = step(r, {"do": "sell", "uid": sold_uid}, "重压：重压前卖一件")
	ok.call(int(r["money"]) > int(direct["money"]) - 999, "重压前卖掉拿了钱")
	r = step(r, {"do": "fight"}, "重压：再压")
	r = step(r, {"do": "next"}, "重压：再看结果")
	r = step(r, {"do": "next"}, "重压：走")
	ok.call(int(r["money"]) == int(direct["money"]), "重压时卖的钱不算数：%d 应为 %d" % [int(r["money"]), int(direct["money"])])
	ok.call(not RunShelf.get_item(r, sold_uid).is_empty(), "重压时卖掉的那件回来了")
	ok.call(JSON.stringify(r["history"][-1]["lineup"]) == JSON.stringify(direct["history"][-1]["lineup"]), "往局阵容记原来那场的架子")
	ok.call(not JSON.stringify(r).contains("\"orig\":{\"bag\""), "存档里不留重压快照")


## 骨架 4 兜底：赢了第八晚而架上空、没别的可选时不卡死。
func t_end_fallback() -> void:
	var s := fresh()
	s["shelf"] = []
	s["bag"] = [RunShelf.new_item(s, "gundan", 0)]
	s["phase"] = "end"
	s["now"] = {"kind": "end", "won": true, "ending": "", "choices": [], "done": false}
	var v := RunFlow.view(s)
	ok.call(v["body"]["pick"].size() == 1 and v["can"].has("pick"), "架上空时从背囊里挑")
	var r := step(s, {"do": "pick", "i": 0}, "结局兜底：从背囊里挑一件吞")
	ok.call(bool(r["now"]["done"]) and str(r["now"]["ending"]) == "动了一下", "吞完收场")
	s["bag"] = []
	v = RunFlow.view(s)
	ok.call(v["can"] == ["next"], "架上背囊都空，只剩接着")
	r = step(s, {"do": "next"}, "结局兜底：两手空空也收得了场")
	ok.call(bool(r["now"]["done"]), "收了场")
