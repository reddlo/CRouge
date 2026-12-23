extends SceneTree
## 把穷举出的最好一套（和每种处境各自最好的一套）写进 tools/tp_fixed_best.json：
## 「只会一套」的自动玩家用 best；tp_reach.gd 从 per_sit 出发找少见台词。
func _initialize() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.READ).get_as_text())
	FileAccess.open("res://tools/tp_fixed_best.json", FileAccess.WRITE).store_string(JSON.stringify(_out(d), "  ") + "\n")
	quit(0)


func _out(d: Dictionary) -> Dictionary:
	var per := {}
	for s in d["per_sit"]:
		per[s] = d["per_sit"][s]["pol"]
	return {"best": d["best"]["pol"], "per_sit": per}
