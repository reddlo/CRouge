extends SceneTree
## 只跑第二轮审查的回归测试：godot --headless --path . -s tests/run/r2_only.gd

var fails: Array = []
var passed := 0


func _init() -> void:
	load("res://tests/run/r2_tests.gd").new().run(ok)
	print("通过 %d 条，失败 %d 条" % [passed, fails.size()])
	for f in fails:
		print("  ✗ ", f)
	quit(1 if not fails.is_empty() else 0)


func ok(cond: bool, what: String) -> void:
	if cond:
		passed += 1
	else:
		fails.append(what)
