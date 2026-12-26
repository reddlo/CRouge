extends RefCounted
## 远程的手：什么时候算「一场打完了」（第三轮第六节：感想要等这一场真打完再催）。

var t: Object


func _init(runner: Object) -> void:
	t = runner


func all() -> void:
	var H: Script = load("res://tools/hand/hand.gd")
	# 上一场停在收场（同一个旧日志、时钟到头），刚点了「压」：不算这一场打完
	var mem := {}
	t.ok(not H.judge(mem, "rack", 0, 0.0, 0.0), "傍晚前：没打完")
	t.ok(not H.judge(mem, "battle", 111, 30.0, 30.0), "开打第一帧画的是上一场的收场：不算这一场打完")
	t.ok(not H.judge(mem, "battle", 222, 0.0, 25.0), "这一场开场：没打完")
	t.ok(not H.judge(mem, "battle", 222, 12.0, 25.0), "打到一半：没打完")
	t.ok(H.judge(mem, "battle", 222, 25.0, 25.0), "这一场演到头：算打完")
	t.ok(not H.judge(mem, "battle", 222, 25.0, 25.0), "同一场只报一次")
	t.ok(not H.judge(mem, "result", 0, 0.0, 0.0), "演到头以后点看战后：不再报")
	# 没演完就离开战斗（跳过）：也算一场
	var mem2 := {}
	H.judge(mem2, "battle", 333, 1.0, 25.0)
	t.ok(H.judge(mem2, "result", 0, 0.0, 0.0), "没演完就离开战斗：算打完")
	# 从没见它在放就离开（比如一直是别的页）：不算
	var mem3 := {}
	t.ok(not H.judge(mem3, "result", 0, 0.0, 0.0), "没进过战斗：不算")
