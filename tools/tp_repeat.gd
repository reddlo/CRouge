extends SceneTree
## 重复度：同一个玩家（带着跨局记忆）连玩 10 局，每局新读到的字占这一局全部字的多少。
## 只算正文：界面上的提问和状态行（「今晚找谁说话？」「（你完好……）」）另记在 ui_old 里。
## 玩家用「会应变」的自动玩家，驿站、面包、旧事每局换着走；处境、分法随种子。取几位玩家的平均。
##   godot ... -s res://tools/tp_repeat.gd -- <输出.json> [玩家数] [局数] [起始玩家号] [fast]
const G := preload("res://scripts/tp/tp_game.gd")
const P := preload("res://scripts/tp/tp_profile.gd")
const S := preload("res://tools/tp_strat.gd")
const M := preload("res://scripts/tp/tp_memory.gd")
const T := preload("res://scripts/tp/tp_text.gd")

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var players := int(a[1]) if a.size() > 1 else 4
	var runs := int(a[2]) if a.size() > 2 else 10
	var first := int(a[3]) if a.size() > 3 else 0
	# fast：不推演，用每种处境最好的那一套（tools/tp_fixed_best.json）走，日常检查拿它查跨局对白和短写法都走得到。
	var fast := a.size() > 4 and a[4] == "fast"
	var best: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/tp_fixed_best.json"))["per_sit"]
	T.used = {}
	var curves: Array = []
	var oldtop := {}
	for p in players:
		var rng := RandomNumberGenerator.new()
		rng.seed = 4242 + (p + first) * 31
		var seen := {}
		var mem := {"facts": [], "misreadings": [], "endings": []}
		var curve: Array = []
		for r in runs:
			var g = G.create(rng.randi(), mem)
			var b = S.new()
			b.belief = int(g.st["profile"]["split"])
			b.adapt = not fast
			if fast:
				for k in best[str(g.st["profile"]["sit"])]:
					b.pol[k] = best[str(g.st["profile"]["sit"])][k]
			b.pol["inn"] = ["wall", "room", "porter"][rng.randi_range(0, 2)]
			b.pol["road"] = ["1", "2", "3"][rng.randi_range(0, 2)]
			b.pol["past"] = ["true", "true", "half", "lie"][rng.randi_range(0, 3)]
			b.run(g)
			var total := 0
			var fresh := 0
			var ui_old := 0
			var ui: Array = g.st.get("ui_lines", [])
			for l in g.journal():
				var s := str(l)
				if s.begins_with("▶") or s.strip_edges() == "":
					continue
				if s in ui:
					if seen.has(s):
						ui_old += s.length()
					seen[s] = true
					continue
				total += s.length()
				if not seen.has(s):
					fresh += s.length()
					seen[s] = true
				elif r >= 2:
					oldtop[s] = int(oldtop.get(s, 0)) + s.length()
			curve.append({"sit": g.st["profile"]["sit"], "split": g.st["profile"]["split"], "chars": total,
				"fresh": fresh, "old": total - fresh, "ui_old": ui_old, "ratio": float(fresh) / maxi(1, total), "outcome": g.st["outcome"]})
			mem = M.merge(mem, g.memory_out())
			mem["runs"] = int(mem.get("runs", 0)) + 1
		curves.append(curve)
	var avg: Array = []
	for r in runs:
		var s := 0.0
		for c in curves:
			s += float(c[r]["ratio"])
		avg.append(s / curves.size())
	FileAccess.open(a[0], FileAccess.WRITE).store_string(JSON.stringify({"avg": avg, "curves": curves, "oldtop": oldtop, "rows": [], "used": T.used.keys()}, "  "))
	var line := "每局新读到的字占比（%d 位玩家平均）：" % players
	var line2 := "每局读过的旧字（平均）："
	for r in runs:
		line += " %d:%.0f%%" % [r + 1, avg[r] * 100]
		var o := 0.0
		for c in curves:
			o += float(c[r]["old"])
		line2 += " %d:%.0f" % [r + 1, o / curves.size()]
	print(line)
	print(line2)
	quit(0)
