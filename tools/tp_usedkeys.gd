extends SceneTree
## 调重复度用：走若干局，列出用到的台词键和字数（按用到次数 × 字数排）。
const G := preload("res://scripts/tp/tp_game.gd")
const S := preload("res://tools/tp_strat.gd")
const T := preload("res://scripts/tp/tp_text.gd")
func _initialize() -> void:
	var cnt := {}
	for s in 40:
		T.used = {}
		var g = G.create(s * 7 + 3, {})
		var b = S.new()
		b.belief = int(g.st["profile"]["split"])
		b.adapt = false
		b.pol = S.BASE.duplicate()
		b.run(g)
		for k in T.used:
			cnt[k] = int(cnt.get(k, 0)) + 1
	var rows: Array = []
	for k in cnt:
		var n := 0
		for l in T.lines(k):
			n += str(l).length()
		rows.append([k, cnt[k], n, cnt[k] * n])
	rows.sort_custom(func(a, b): return a[3] > b[3])
	for r in rows.slice(0, 70):
		print("%s %d %d" % [r[0], r[1], r[2]])
	quit()
