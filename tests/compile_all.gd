extends SceneTree
func _init() -> void:
	var bad := 0
	var stack: Array[String] = ["res://src"]
	while not stack.is_empty():
		var d: String = stack.pop_back()
		for s in DirAccess.get_directories_at(d): stack.append(d + "/" + s)
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				var r: Resource = load(d + "/" + f)
				if r == null or not (r as GDScript).can_instantiate():
					bad += 1; print("编译不过 ", d + "/" + f)
	print("检查完，坏 ", bad)
	quit(bad)
