extends SceneTree
## 找少见台词有没有人走得到：随机挑「只会一套」的打法、换着走驿站、面包、旧事，加上「认路」「说错再改口」，
## 在随机组合上走很多局，看给出的台词键有没有用到，用到了就印出那一局的设定和打法。
##   godot ... -s res://tools/tp_reach.gd -- <局数> <台词键,…>        印出每个键有没有走到
##   godot ... -s res://tools/tp_reach.gd -- <局数> <输出.json> [种子]  记下用到的台词键（日常检查并进覆盖统计）
## 出发的打法取 tools/tp_fixed_best.json 里每种处境最好的一套（七成）或随便一套（三成）。
const G := preload("res://scripts/tp/tp_game.gd")
const P := preload("res://scripts/tp/tp_profile.gd")
const S := preload("res://tools/tp_strat.gd")
const T := preload("res://scripts/tp/tp_text.gd")
const Grid := preload("res://tools/tp_grid.gd")
const Echo := preload("res://scripts/tp/tp_echo.gd")

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[0])
	var out := a[1] if a[1].ends_with(".json") else ""
	var want: Array = [] if out != "" else Array(a[1].split(","))
	var seen := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 99 + (int(a[2]) if a.size() > 2 else 0)
	var all := Grid.grid(G.create(1, {}, P.make("B", 1, 1)))
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/tp_fixed_best.json"))
	var best: Dictionary = d["per_sit"]
	var found := {}
	for i in n:
		var prof := P.make(P.SITS[rng.randi_range(0, 7)], P.SPLITS[rng.randi_range(0, 5)], rng.randi())
		var pol: Dictionary = (best[prof["sit"]] if best.has(prof["sit"]) and rng.randf() < 0.7 else all[rng.randi_range(0, all.size() - 1)]).duplicate()
		pol["inn"] = ["wall", "room", "porter"][rng.randi_range(0, 2)]
		pol["road"] = ["1", "2", "3"][rng.randi_range(0, 2)]
		pol["past"] = ["true", "half", "lie"][rng.randi_range(0, 2)]
		pol["confess"] = rng.randf() < 0.3
		pol["mislead"] = rng.randf() < 0.3
		pol["askk1"] = rng.randf() < 0.4
		if rng.randf() < 0.15:
			pol["inn"] = "room"
			pol["n1"] = "monk_listen"
		pol["remedy"] = rng.randf() < 0.7
		if rng.randf() < 0.5:
			pol["inn"] = "wall"
			pol["road"] = "1"
			pol["past"] = "true"
		T.used = {}
		# 一半的局带一份随手编的跨局记忆（走过几局、见过哪种结尾），好走到跨局对白。
		var mem := {}
		if rng.randf() < 0.5:
			var e: String = ["dead", "retreat", "held_many", "stop_return", "stop_stay", "stop_leave"][rng.randi_range(0, 5)]
			mem = {"facts": ["V3", "E2", "K1", "K3"].slice(0, rng.randi_range(0, 4)), "misreadings": [], "endings": [e], "last": e,
				"runs": rng.randi_range(1, 9), "read": []}
			# 一个场面一局只出一句跨局对白：随手当作读过一部分，好让排在后面的也轮得到。
			for ec in Echo.LIST:
				if rng.randf() < 0.5:
					mem["read"].append(ec[1])
		var g = G.create(1, mem, prof)
		g.st["nolog"] = true
		var b = S.new()
		b.belief = int(prof["split"])
		b.pol = pol
		b.run(g)
		for k in T.used:
			seen[k] = true
		for k in want:
			if T.used.has(k) and not found.has(k):
				found[k] = {"profile": prof, "pol": pol}
	if out != "":
		FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify({"used": seen.keys(), "rows": []}))
	for k in want:
		print(k, "  ", JSON.stringify(found[k]) if found.has(k) else "没走到")
	quit(0)
