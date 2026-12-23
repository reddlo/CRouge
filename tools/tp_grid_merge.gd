extends SceneTree
## 合并 tp_grid.gd 的分段输出：最好的一套（48 组合里说齐且没人离队最多）、每种处境最好的一套、
## 交叉表（每种处境最好的那一套拿到别的处境去用）、每种处境有多少套能过关 / 全员不倒。
##   godot ... -s res://tools/tp_grid_merge.gd -- <结果.json> <分段输出…>
const G := preload("res://scripts/tp/tp_game.gd")
const P := preload("res://scripts/tp/tp_profile.gd")
const Grid := preload("res://tools/tp_grid.gd")


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var rows: Array = []
	for i in range(1, a.size()):
		var d = JSON.parse_string(FileAccess.open(a[i], FileAccess.READ).get_as_text())
		rows.append_array(d["rows"])
	var all := Grid.grid(G.create(1, {}, P.make("B", 1, 1)))
	var best_i := -1
	var best_s := -1.0
	var per_sit := {}
	var count := {}
	for sit in P.SITS:
		per_sit[sit] = [-1, -1.0]
		count[sit] = [0, 0]
	for r in rows:
		var by: Dictionary = r[1]
		var tot := 0.0
		for sit in P.SITS:
			var v: Array = by.get(sit, [0, 0])
			tot += float(v[0]) * 100 + float(v[1])
			var s := float(v[0]) * 100 + float(v[1])
			if s > float(per_sit[sit][1]):
				per_sit[sit] = [int(r[0]), s]
			if int(v[0]) >= 1:
				count[sit][0] += 1
			if int(v[1]) >= 1:
				count[sit][1] += 1
		if tot > best_s:
			best_s = tot
			best_i = int(r[0])
	var by_i := {}
	for r in rows:
		by_i[int(r[0])] = r[1]
	var cross := {}
	for sit in P.SITS:
		var vec := {}
		for s2 in P.SITS:
			vec[s2] = by_i[per_sit[sit][0]].get(s2, [0, 0])
		cross[sit] = {"pol": all[per_sit[sit][0]], "vec": vec}
	var out := {"size": all.size(), "best": {"pol": all[best_i], "by": by_i[best_i]}, "per_sit": cross, "count": count}
	FileAccess.open(a[0], FileAccess.WRITE).store_string(JSON.stringify(out, "  "))
	var b: Dictionary = by_i[best_i]
	var both := 0
	var nf := 0
	for sit in P.SITS:
		both += int(b.get(sit, [0, 0])[0])
		nf += int(b.get(sit, [0, 0])[1])
	print("只会一套（%d 套里最好的）：说齐且没人离队 %d/48，全员不倒 %d/48" % [all.size(), both, nf])
	print("  ", JSON.stringify(all[best_i]))
	var line := "  按处境（过/不倒）："
	for sit in P.SITS:
		line += " %s %d/%d" % [sit, int(b.get(sit, [0, 0])[0]), int(b.get(sit, [0, 0])[1])]
	print(line)
	print("每种处境：能过关的套数 / 能全员不倒的套数（共 %d 套）" % all.size())
	for sit in P.SITS:
		print("  %s  %d / %d" % [sit, int(count[sit][0]), int(count[sit][1])])
	quit()
