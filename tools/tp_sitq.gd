extends SceneTree
## 调敌情用：给一份处境（JSON），在「只会一套」的全部打法上各走一局（分法①），列出能过关、能全员不倒的打法序号。
##   godot ... -s res://tools/tp_sitq.gd -- <输出.json> <段号> <段数> '<处境 JSON>'
const G := preload("res://scripts/tp/tp_game.gd")
const P := preload("res://scripts/tp/tp_profile.gd")
const S := preload("res://tools/tp_strat.gd")
const Grid := preload("res://tools/tp_grid.gd")

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var spec: Dictionary = JSON.parse_string(a[3])
	G.scen()["situations"]["X"] = spec
	var prof := P.make("X", 1, 136)
	var all := Grid.grid(G.create(1, {}, prof))
	var both: Array = []
	var nf: Array = []
	for i in range(int(a[1]), all.size(), int(a[2])):
		var g = G.create(1, {}, prof)
		g.st["nolog"] = true
		var b = S.new()
		b.belief = 1
		b.pol = all[i].duplicate()
		b.run(g)
		var r := S.result(g)
		if r["both"]:
			both.append(i)
		if r["nofall"]:
			nf.append(i)
	FileAccess.open(a[0], FileAccess.WRITE).store_string(JSON.stringify({"both": both, "nf": nf}))
	quit()
