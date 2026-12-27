extends RefCounted
## 选项小字（协调者 12-27「闭着眼选」）：守住 docs/reports/2026-12-27-choice-marks.md 的第 2、3 条。
## 没人读的标记算错；整场只出「会影响之后的剧情 / 没有奖励」算错；两项以上的场面没有一个看得见得失算错；同场两项小字相同算错。

var t: Object


func run_all(tester: Object) -> void:
	t = tester
	var rep := RunChoiceMarks.census()
	var errs := RunChoiceMarks.errors(rep)
	t.ok(rep["scenes"].size() > 150, "选项小字普查开到了全部场面（%d 个）" % rep["scenes"].size())
	t.ok(rep["unread"].is_empty(), "选项写的标记都有人读：%s" % str(rep["unread"].slice(0, 6)))
	t.ok(errs.is_empty(), "选项小字：整场不只写剧情、每场有得失、同场不重样（%d 条）%s" % [errs.size(), str(errs.slice(0, 6))])
	# 生成的句子本身：帮人第三天前写清牵动什么，下文写清什么时候
	var s := RunFlow.new_run(77, "plain", 0, {})
	var m := RunMarks.of_choice(s, [{"help": "倒倒"}], {})
	t.ok(str(m).contains("帮了修理匠 倒倒一次") or str(m).contains("帮了倒倒一次") or m == [RunMarks.NONE], "帮人写帮了谁：%s" % str(m))
	var m2 := RunMarks.of_choice(s, [], {}, [{"after": "next_morning", "until": "once", "say": {"who": "垫子", "text": "x"}}])
	t.ok(m2 == ["（明早垫子会来找你）"], "只说一句话的下文写明早谁来：%s" % str(m2))
	var m3 := RunMarks.of_choice(s, [{"flag": "封口.谈成"}], {})
	t.ok(m3 == ["（结局会有下文）"], "结局读的标记写结局会有下文：%s" % str(m3))
