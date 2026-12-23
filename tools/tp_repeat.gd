extends SceneTree
## 重复度：同一个玩家（带着跨局记忆）连玩 10 局，每局新读到的字占这一局全部字的多少。
## 玩家用「会应变」的自动玩家，驿站、面包、旧事每局换着走；处境、分法随种子。取几位玩家的平均。
##   godot ... -s res://tools/tp_repeat.gd -- <输出.json> [玩家数] [局数] [起始玩家号]
const G := preload("res://scripts/tp/tp_game.gd")
const P := preload("res://scripts/tp/tp_profile.gd")
const S := preload("res://tools/tp_strat.gd")
const M := preload("res://scripts/tp/tp_memory.gd")

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var players := int(a[1]) if a.size() > 1 else 4
	var runs := int(a[2]) if a.size() > 2 else 10
	var first := int(a[3]) if a.size() > 3 else 0
	var curves: Array = []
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
			b.adapt = true
			b.pol["inn"] = ["wall", "room", "porter"][rng.randi_range(0, 2)]
			b.pol["road"] = ["1", "2", "3"][rng.randi_range(0, 2)]
			b.pol["past"] = ["true", "true", "half", "lie"][rng.randi_range(0, 3)]
			b.run(g)
			var total := 0
			var fresh := 0
			for l in g.journal():
				var s := str(l)
				if s.begins_with("▶") or s.strip_edges() == "":
					continue
				total += s.length()
				if not seen.has(s):
					fresh += s.length()
					seen[s] = true
			curve.append({"sit": g.st["profile"]["sit"], "split": g.st["profile"]["split"], "chars": total,
				"fresh": fresh, "ratio": float(fresh) / maxi(1, total), "outcome": g.st["outcome"]})
			mem = M.merge(mem, g.memory_out())
		curves.append(curve)
	var avg: Array = []
	for r in runs:
		var s := 0.0
		for c in curves:
			s += float(c[r]["ratio"])
		avg.append(s / curves.size())
	FileAccess.open(a[0], FileAccess.WRITE).store_string(JSON.stringify({"avg": avg, "curves": curves}, "  "))
	var line := "每局新读到的字占比（%d 位玩家平均）：" % players
	for r in runs:
		line += " %d:%.0f%%" % [r + 1, avg[r] * 100]
	print(line)
	quit(0)
