extends SceneTree
## 「只会一套」的穷举（大取样用，tools/tp_big.sh 分段并行跑）：
## 一套 = 两夜各请谁答应哪一句 × 两个清晨买不买药 × 讨债怎么办、还不还账 × 渡口开口次序；
## 驿站看墙、面包让小柯还、说真话、问货郎、喝汤固定。分法全推断对。
## 每一套在 48 种组合（8 处境 × 6 分法）上各走一局，记下每种处境说齐且没人离队、全员不倒的局数。
##   godot ... -s res://tools/tp_grid.gd -- <输出.json> <段号> <段数>
const G := preload("res://scripts/tp/tp_game.gd")
const P := preload("res://scripts/tp/tp_profile.gd")
const S := preload("res://tools/tp_strat.gd")

const ORDERS := ["unhurt", ["kid", "monk", "vani"], ["kid", "vani", "monk"], ["monk", "kid", "vani"],
	["monk", "vani", "kid"], ["vani", "kid", "monk"], ["vani", "monk", "kid"]]


static func grid(g0) -> Array:
	var out: Array = []
	for n1 in S.values_of(g0, "n1"):
		for n2 in S.values_of(g0, "n2"):
			for med in [[false, false], [true, false], [false, true], [true, true]]:
				for debt in [["me", true], ["me", false], ["let", true], ["talk", true]]:
					for order in ORDERS:
						var pol: Dictionary = S.BASE.duplicate()
						pol["n1"] = n1
						pol["n2"] = n2
						pol["med1"] = med[0]
						pol["med2"] = med[1]
						pol["debt"] = debt[0]
						pol["pay"] = debt[1]
						pol["order"] = order
						out.append(pol)
	return out


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var part := int(a[1])
	var parts := int(a[2])
	var profs: Array = []
	var quick := a.size() > 3 and a[3] == "quick"
	for sit in P.SITS:
		for split in ([1] if quick else P.SPLITS):
			profs.append(P.make(sit, split, split * 131 + 5))
	var all := grid(G.create(1, {}, profs[0]))
	var rows: Array = []
	for i in range(part, all.size(), parts):
		var pol: Dictionary = all[i]
		var by := {}
		for prof in profs:
			var g = G.create(1, {}, prof)
			g.st["nolog"] = true
			var b = S.new()
			b.belief = int(prof["split"])
			b.pol = pol.duplicate()
			b.run(g)
			var r := S.result(g)
			var s: String = prof["sit"]
			if not by.has(s):
				by[s] = [0, 0]
			by[s][0] += int(r["both"])
			by[s][1] += int(r["nofall"])
		rows.append([i, by])
	var f := FileAccess.open(a[0], FileAccess.WRITE)
	f.store_string(JSON.stringify({"size": all.size(), "rows": rows}))
	quit()
