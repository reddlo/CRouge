extends SceneTree
## 同一份跨局记忆连着走六局（会应变），印每局的处境、结局、正文字数、新字数、用了几处短写法、碰到哪些跨局对白。
const G := preload("res://scripts/tp/tp_game.gd")
const S := preload("res://tools/tp_strat.gd")
const M := preload("res://scripts/tp/tp_memory.gd")
func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var mem := {}
	var seen := {}
	for r in 6:
		var g = G.create(rng.randi(), mem)
		var b = S.new()
		b.belief = int(g.st["profile"]["split"])
		b.adapt = true
		b.pol["inn"] = ["wall", "room", "porter"][rng.randi_range(0, 2)]
		b.run(g)
		var fresh := 0
		var total := 0
		for l in g.journal():
			var s := str(l)
			if s.begins_with("▶") or s.strip_edges() == "" or s in g.st.get("ui_lines", []):
				continue
			total += s.length()
			if not seen.has(s):
				fresh += s.length()
				seen[s] = true
		var shorts: int = g.st["read_now"].filter(func(k): return str(k).ends_with(".short") or str(k).ends_with(".short2")).size()
		print("第%d局 %s%d %s 正文%d字 新%d字 短写法%d处 跨局对白：%s" % [r + 1, g.st["profile"]["sit"], int(g.st["profile"]["split"]), g.st["outcome"], total, fresh, shorts, ",".join(g.st["echoed"])])
		mem = M.merge(mem, g.memory_out())
		mem["runs"] = int(mem.get("runs", 0)) + 1
	quit()
