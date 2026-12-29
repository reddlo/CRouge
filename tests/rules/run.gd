## 规则层全部测试，一条命令：
##   Godot_console --headless --path . --script res://tests/rules/run.gd [-- --speed] [-- --only=quiz,fixtures]
extends SceneTree

const SUITES := {
	"quiz": ["规则题", preload("res://tests/rules/t_quiz.gd")],
	"fixtures": ["原型样本逐行比", preload("res://tests/rules/t_fixtures.gd")],
	"errors": ["阵容出错要报清楚", preload("res://tests/rules/t_errors.gd")],
	"speed": ["速度（不记日志）", preload("res://tests/rules/t_speed.gd")],
	"cross": ["随机对局两份实现逐行比", preload("res://tests/rules/t_cross.gd")],
	"phrase": ["卡片句子", preload("res://tests/rules/t_phrase.gd")],
	"logread": ["读日志：名字和转折点", preload("res://tests/rules/t_logread.gd")],
	"cards": ["卡面的数和真打对得上、不漏字", preload("res://tests/rules/t_cards.gd")],
	"piao": ["斗里的水论瓢不论格", preload("res://tests/rules/t_piao.gd")],
	"review2": ["审查二：卡面和真效果", preload("res://tests/rules/t_review2.gd")],
	"english": ["给玩家看的规则字全是英文、单复数对", preload("res://tests/rules/t_english.gd")],
	"fire": ["卡上每个口真打里都发生过", preload("res://tests/rules/t_lines_fire.gd")],
	"grow": ["1 格小件每升一级至少一个数涨两成", preload("res://tests/rules/t_grow.gd")],
}


func _init() -> void:
	var only := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7).split(",")
	var ok := true
	for key in SUITES:
		if not only.is_empty() and not key in only:
			continue
		print("【%s】" % SUITES[key][0])
		var passed: bool = SUITES[key][1].run()
		print("  通过" if passed else "  没过")
		ok = ok and passed
	print("全部通过" if ok else "有没过的")
	quit(0 if ok else 1)
