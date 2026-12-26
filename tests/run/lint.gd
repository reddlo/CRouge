extends SceneTree
## 把 src/run 和 src/cli 下每个脚本都编译一遍，报出语法错。
func _init() -> void:
	var bad := 0
	for dir in ["res://src/run/", "res://src/cli/"]:
		var d := DirAccess.open(dir)
		if d == null:
			continue
		for f in d.get_files():
			if f.ends_with(".gd"):
				var sc: GDScript = load(dir + f)
				if sc == null or not sc.can_instantiate():
					bad += 1
					print("编译不过：", dir + f)
	print("lint: %d 个有错" % bad)
	quit(1 if bad > 0 else 0)
