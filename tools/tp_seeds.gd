extends SceneTree
## 列出每种处境的头两个种子（亲自试玩挑局用）。
const P := preload("res://scripts/tp/tp_profile.gd")
func _initialize() -> void:
	var got := {}
	for s in range(1, 400):
		var p := P.from_seed(s)
		var k := str(p["sit"])
		if not got.has(k):
			got[k] = []
		if got[k].size() < 2:
			got[k].append("%d(分法%d)" % [s, int(p["split"])])
	for k in P.SITS:
		print(k, " ", got.get(k, []))
	quit(0)
