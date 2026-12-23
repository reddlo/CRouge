extends SceneTree
## 把 tp_bots.gd 的结果印成一张表。

func _initialize() -> void:
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.READ)
	var r: Dictionary = JSON.parse_string(f.get_as_text())
	var names := {"right": "推断对", "wrong": "推断错、不改口", "adapt": "会改主意", "random": "乱选", "copy": "照抄另一种分法"}
	print("玩家｜全部（说齐 / 说齐且不死人）｜看了墙｜没看墙")
	for k in ["right", "wrong", "adapt", "random", "copy"]:
		var parts: Array = []
		for p in ["all", "wall", "nowall"]:
			var d: Dictionary = r[k][p]
			parts.append("%.1f%% / %.1f%%（%d 局）" % [d["full_rate"] * 100, d["full_nobody_lost_rate"] * 100, d["runs"]])
		print("%s｜%s" % [names[k], "｜".join(parts)])
	print("只按单条表现字面猜：%.1f%%；对照两条线索：%.1f%%" % [r["guess"]["single_literal_hit"] * 100, r["guess"]["two_clues_hit"] * 100])
	quit(0)
