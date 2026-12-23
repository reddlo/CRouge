extends "res://tests/test_case.gd"
## 文字版入口：分步调用、存档、无效输入、确定性、与画面版共用流程、不泄露隐藏内容、导出、多局互不影响。

const TextPlay := preload("res://scripts/pact/text_play.gd")
const GameFlow := preload("res://scripts/pact/game_flow.gd")

const DIR := "user://test_text_play"
## 驿站 → 泥沟 → 余波 → 告示 → 篝火（编号从 1 开始，与玩家输入一致）
const TO_PICK := ["1", "1", "1", "1", "1", "1"]
const AFTER := ["1", "1", "1", "1"]
const PATHS := {
	"pay": ["1", "2", "1"],
	"grudge": ["1", "1", "1", "1", "2", "1"],
	"vani": ["2", "1", "1"],
}
## 画面上不该出现的东西：同伴的秘密、具体生命数值。
const HIDDEN := ["济贫箱", "挪用", "眼线", "寡妇", "hp", "/50", "/60", "/120"]


func _path(name: String) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var p := ProjectSettings.globalize_path("%s/%s" % [DIR, name])
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(p)
	return p


func _play(save: String, seq: Array) -> String:
	var last := ""
	for c in seq:
		var r: Dictionary = TextPlay.run(["choose", save, c])
		assert_eq(r["code"], 0, "选项 %s 应当有效：%s" % [c, r["text"]])
		last = r["text"]
		for h in HIDDEN:
			assert_false(last.contains(h), "输出不应包含「%s」" % h)
	return last


func test_new_look_choose_steps() -> void:
	var save := _path("a.json")
	var r: Dictionary = TextPlay.run(["new", save, "5"])
	assert_eq(r["code"], 0)
	assert_true(r["text"].contains("驿站的黑面包"))
	assert_true(r["text"].contains("可选："))
	assert_eq(TextPlay.run(["new", save])["code"], 1, "存档已存在时拒绝")
	assert_eq(TextPlay.run(["look", save])["text"], r["text"], "重看当前画面")
	var c: Dictionary = TextPlay.run(["choose", save, "1"])
	assert_eq(c["code"], 0)
	assert_true(c["text"].contains("吃了。"))


func test_invalid_input_keeps_progress() -> void:
	var save := _path("b.json")
	TextPlay.run(["new", save])
	TextPlay.run(["choose", save, "1"])
	var before := FileAccess.get_file_as_string(save)
	for bad in ["0", "9", "abc", "-1", ""]:
		var r: Dictionary = TextPlay.run(["choose", save, bad])
		assert_eq(r["code"], 1, "无效输入「%s」" % bad)
		assert_true(r["text"].contains("进度没有改变"))
	assert_eq(FileAccess.get_file_as_string(save), before, "存档没变")
	assert_eq(TextPlay.run(["look", _path("missing.json")])["code"], 1, "找不到存档时给出提示")


func test_three_paths_finish_and_differ() -> void:
	var outs := {}
	for name in PATHS:
		var save := _path("%s.json" % name)
		TextPlay.run(["new", save, "1"])
		outs[name] = _play(save, TO_PICK + PATHS[name] + AFTER)
		assert_true(outs[name].contains("结尾清单"), "%s 走到结尾" % name)
	assert_true(outs["pay"].contains("面包账已清"))
	assert_true(outs["vani"].contains("小柯欠瓦妮一条命"))
	assert_true(outs["grudge"].contains("约定（自发）"))


func test_battle_report_shows_pact_lines_from_events() -> void:
	var save := _path("c.json")
	TextPlay.run(["new", save])
	var out := _play(save, TO_PICK + PATHS["grudge"] + ["1", "1"])
	assert_true(out.contains("—— 战斗记录 ——"))
	assert_true(out.contains("【约定】小柯：「他再挨打，我趁乱捅刀子。」"))
	assert_true(out.contains("—— 战后清单 ——"))


func test_same_choices_same_output_and_matches_graphical_flow() -> void:
	var a := _path("d1.json")
	var b := _path("d2.json")
	TextPlay.run(["new", a, "3"])
	TextPlay.run(["new", b, "3"])
	var seq: Array = TO_PICK + PATHS["vani"] + ["1", "1"]
	var oa := _play(a, seq)
	var ob := _play(b, seq)
	assert_eq(oa, ob, "固定种子 + 同样选择 → 同样结果")
	var flow = GameFlow.new_game(3)
	flow.replay(seq.map(func(s): return int(s) - 1))
	assert_eq(TextPlay.render(flow), oa, "与画面版共用的流程得到同一画面")


func test_parallel_games_do_not_interfere() -> void:
	var a := _path("e1.json")
	var b := _path("e2.json")
	TextPlay.run(["new", a])
	TextPlay.run(["new", b])
	TextPlay.run(["choose", a, "2"])
	TextPlay.run(["choose", b, "3"])
	assert_true(TextPlay.run(["look", a])["text"].contains("你没拿"))
	assert_true(TextPlay.run(["look", b])["text"].contains("没人说话"))


func test_restart_is_saved_and_replayed() -> void:
	var save := _path("f.json")
	TextPlay.run(["new", save])
	_play(save, TO_PICK + PATHS["pay"] + AFTER)
	var r: Dictionary = TextPlay.run(["choose", save, "1"])
	assert_true(r["text"].contains("驿站的黑面包"), "重开一局")
	assert_true(TextPlay.run(["look", save])["text"].contains("驿站的黑面包"), "重开后读档仍在新一局开头")


func test_export_lists_screens_options_and_choices_in_order() -> void:
	var save := _path("g.json")
	var out := _path("g.md")
	TextPlay.run(["new", save])
	_play(save, TO_PICK + ["1", "1"])
	var r: Dictionary = TextPlay.run(["export", save, out])
	assert_eq(r["code"], 0)
	var text := FileAccess.get_file_as_string(out)
	assert_true(text.contains("## 第 1 步"))
	assert_true(text.contains("**选择：1. 「小柯，还给他。」**"))
	assert_true(text.contains("**选择：1. 「他饿。他才十四岁。」**"))
	assert_true(text.find("## 第 1 步") < text.find("## 第 8 步"))
	assert_true(text.contains("## 当前画面"))
	assert_true(text.contains("【拒绝】"), "最后画面是被拒绝的那一幕")
