extends SceneTree
## 路边战斗的标签按什么分才对得上真实输率：拿存下的开打前状态（smart.gd --snaps），每只当天能出的野物照原样打一场，
## 记「野物家当 ÷ 我架上家当」和输赢。家当 = 格数 × 等级价。
##   godot --headless --path . -s tools/sim/balance/wild_ratio.gd -- --snaps 目录 --out 文件


func _init() -> void:
	var args := Array(OS.get_cmdline_user_args())
	var snaps := str(args[args.find("--snaps") + 1])
	var out := FileAccess.open(str(args[args.find("--out") + 1]), FileAccess.WRITE)
	var wilds: Array = RunData.cached_json("res://data/foes/wild.json", [])
	for name in DirAccess.get_files_at(snaps):
		var f := FileAccess.open("%s/%s" % [snaps, name], FileAccess.READ)
		var s: Dictionary = f.get_var(false)
		var day := int(s["day"])
		var mine := RunFoes.heft_points(s["shelf"].filter(func(h): return not bool(h.get("bench", false))))
		for w in wilds:
			if not w.get("by_day", {}).has(str(day)):
				continue
			var foe := RunFoes.wild(s, w)
			var sc := BotSmart.score(s, foe, false)
			out.store_line(JSON.stringify({"day": day, "w": str(w["id"]), "mine": mine, "foe": RunFoes.heft_points(foe["items"]),
				"lose": int(sc < -10000), "old": RunFoes._heft_word(s, w)}))
	quit(0)
