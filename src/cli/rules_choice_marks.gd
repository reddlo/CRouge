extends SceneTree
## 选项小字普查（协调者 12-27「闭着眼选」）：每个场面造一个像样的状态开起来，读页面上每个选项的小字。
## 数出：只出「会影响之后的剧情」或「没有奖励」的选项、整场都只出这两句的场面、同场小字一模一样的、
## 整场没有一个看得见得失的场面，以及没人读的标记。
## 用法：Godot_console --headless --path . --script res://src/cli/rules_choice_marks.gd [-- --json=res://.scratch/choice_marks.json]
## 出错（上面任一类不为零）退出码 1。

func _init() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--json="):
			out = a.trim_prefix("--json=")
	var rep := RunChoiceMarks.census()
	print(RunChoiceMarks.summary(rep))
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		f.store_string(JSON.stringify(rep, "  "))
	quit(1 if RunChoiceMarks.errors(rep).size() > 0 else 0)
