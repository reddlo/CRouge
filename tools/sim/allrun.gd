## 全部预制阵容在 GDScript 规则层跑一遍，和原型比胜负、拍数。先跑 py -3 -X utf8 tools/sim/allrun.py。
##   Godot_console --headless --path . --script res://tools/sim/allrun.gd
extends SceneTree

const Battle_ := preload("res://src/rules/battle.gd")
const IO := preload("res://src/rules/data_io.gd")


func _init() -> void:
	var data: Variant = IO.load_json("res://tools/sim/out/allrun_cases.json")
	if not data is Dictionary:
		print("没有 tools/sim/out/allrun_cases.json，先跑 allrun.py")
		quit(2)
		return
	var cases: Array = data["cases"]
	var errors: Array = []
	var differ: Array = []
	for c in cases:
		var r: Dictionary = Battle_.run(c["me"], c["foe"], c["opts"])
		if r.has("error"):
			errors.append("%s：%s" % [c["name"], r["error"]])
		elif int(r["ticks"]) <= 0:
			errors.append("%s：0 拍就结束" % c["name"])
		elif int(r["winner"]) != int(c["winner"]) or int(r["ticks"]) != int(c["ticks"]):
			differ.append("%s：原型 %d 赢 %d 拍，GDScript %d 赢 %d 拍" % [c["name"], c["winner"], c["ticks"], r["winner"], r["ticks"]])
	print("GDScript：%d 场，报错 %d 条，和原型对不上 %d 场" % [cases.size(), errors.size(), differ.size()])
	for e in errors.slice(0, 30):
		print("  错 ", e)
	for d in differ.slice(0, 30):
		print("  差 ", d)
	quit(0 if errors.is_empty() and differ.is_empty() else 1)
