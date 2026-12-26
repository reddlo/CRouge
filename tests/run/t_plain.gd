extends RefCounted
## 主人 12-26 的两条意见（docs/design/15-plain-text.md）：字说大白话、战后分析撤掉。run_tests.gd 的 t_plain 调 run_all。

var t: Object


func run_all(tester: Object) -> void:
	t = tester
	for f in get_method_list().map(func(m): return str(m["name"])).filter(func(n): return n.begins_with("p_")):
		call(f)


func ok(cond: bool, what: String) -> void:
	t.ok(cond, "白话 " + what)


func _to_result(seed: int) -> Dictionary:
	var s := RunFlow.new_run(seed, "plain", 0, {"runs": 2})
	s["day"] = 2
	RunNight.enter_rack(s)
	var r := RunFlow.act(s, {"do": "fight"})
	var st: Dictionary = r["state"]
	return RunFlow.act(st, {"do": "next"})["state"] if str(st["phase"]) == "battle" else st


## 第五节：战后页只留胜负、拿到什么、还能输几次；不再能「改一处再压一次」。
func p_result_slim() -> void:
	var st := _to_result(11)
	ok(str(st["phase"]) == "result", "打完到战后")
	var v := RunFlow.view(st)
	var keys: Array = v["body"].keys()
	keys.sort()
	ok(keys == ["gain", "kind", "lives", "winner"], "战后只留胜负、拿到什么、还能输几次 %s" % str(keys))
	var won := int(v["body"]["winner"]) == 0
	ok(int(v["body"]["lives"]) == int(RunEconomy.e("high_max")) - int(st["high"]) - (0 if won else 1), "还能输几次算上这一场")
	ok(not v["can"].has("retry") and not RunFlow.act(st, {"do": "retry"})["ok"], "没有重压")
	var sum: Dictionary = st["now"]["sum"]
	ok(not sum.has("words") and not sum.has("without") and not sum.has("timeline") and not sum.has("turns"), "分析那几样不再算")
	var r := RunFlow.act(st, {"do": "next"})
	ok(r["ok"], "继续走得下去")


## 旧存档停在重压里那一场的战后页，照样能接着走（回到重压之前再结算）。
func p_old_retry_save() -> void:
	var st := _to_result(12)
	st["now"]["orig"] = st.duplicate(true)  # 旧存档：重压那场的战后页，快照是原来那场的战后
	var r := RunFlow.act(st, {"do": "next"})
	ok(r["ok"] and str(r["state"]["phase"]) != "result", "旧存档重压那场的战后页能接着走")
	var old := _to_result(13)
	old["now"]["sum"]["words"] = ["旧的"]
	old["now"]["sum"]["timeline"] = []
	ok(RunFlow.act(old, {"do": "next"})["ok"] and RunFlow.view(old)["body"].has("lives"), "旧存档带着分析字段也能看能走")
