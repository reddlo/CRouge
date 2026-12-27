extends RefCounted
## 给写作线搭的台子（统筹 12-27，docs/reports/2026-12-27-writing-diagnosis.md 第五节）：
## 每一条接上以后，写作线只改 data/story 就能用。

var t: Object


func run_all(tester: Object) -> void:
	t = tester
	_line_flags_none()


## 1. 事件台词、选项带「没有某标记才说」（flags_none）；shelf、flags_all 照旧。
func _line_flags_none() -> void:
	var s := RunFlow.new_run(5, "plain", 0, {})
	var only_without := {"who": "小的", "text": "x", "when": {"flags_none": ["隔代.送走小的"]}}
	var only_with := {"who": "隔代", "text": "y", "when": {"flags_all": ["隔代.送走小的"]}}
	var both := {"who": "隔代", "text": "z", "when": {"flags_all": ["a.有"], "flags_none": ["a.无"]}}
	t.ok(RunEvents.gate_ok(s, {}, "lines", 0, only_without), "没有标记时 flags_none 那句要出")
	t.ok(not RunEvents.gate_ok(s, {}, "lines", 0, only_with), "没有标记时 flags_all 那句不出")
	s["flags"]["隔代.送走小的"] = true
	t.ok(not RunEvents.gate_ok(s, {}, "lines", 0, only_without), "有了标记，flags_none 那句不出")
	t.ok(RunEvents.gate_ok(s, {}, "lines", 0, only_with), "有了标记，flags_all 那句出")
	s["flags"]["a.有"] = true
	t.ok(RunEvents.gate_ok(s, {}, "lines", 0, both), "两种一起写：有该有的、没有不该有的，才出")
	s["flags"]["a.无"] = true
	t.ok(not RunEvents.gate_ok(s, {}, "lines", 0, both), "两种一起写：不该有的有了，就不出")
	t.ok(not RunEvents.gate_ok(s, {}, "choices", 0, {"text": "选", "when": {"flags_none": ["a.无"]}}), "选项也认 flags_none")
	# 真场面里走一遍：body 里的对白跟着标记变
	var s2 := RunFlow.new_run(6, "plain", 0, {})
	var sc := {"id": "t_hook", "lines": [only_without, only_with], "choices": []}
	var shown := []
	for k in sc["lines"].size():
		if RunEvents.gate_ok(s2, sc, "lines", k, sc["lines"][k]):
			shown.append(sc["lines"][k]["text"])
	t.ok(shown == ["x"], "整场对白：没送走小的时只有小的那句：%s" % str(shown))
