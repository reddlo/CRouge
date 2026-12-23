extends SceneTree
## 按给定打法走一局并打印全文（调规则用）。 -- <处境> <分法> '<pol json>'
const G := preload("res://scripts/tp/tp_game.gd")
const P := preload("res://scripts/tp/tp_profile.gd")
const S := preload("res://tools/tp_strat.gd")

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var prof := P.make(a[0], int(a[1]), 7)
	var g = G.create(1, {}, prof)
	var b = S.new()
	b.belief = int(a[1])
	if a.size() > 2:
		var extra: Dictionary = JSON.parse_string(a[2])
		for k in extra:
			b.pol[k] = extra[k]
	b.adapt = a.size() > 3 and a[3] == "adapt"
	b.run(g)
	var j: Array = g.journal()
	var from := 0
	for i in j.size():
		if str(j[i]).contains("【石坡】"):
			from = i
	for i in range(from, j.size()):
		print(j[i])
	print(JSON.stringify(S.result(g)), " ", JSON.stringify(b.pol))
	quit()
