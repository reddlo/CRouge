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
	# 物品表也真读一遍：写了规则层不认的零件、重复编号，都在这里露出来。
	var cat: RefCounted = (load("res://src/rules/catalog.gd") as GDScript).default_catalog()
	for e: String in cat.errors:
		bad += 1; print("编译不过 物品表 ", e)
	print("检查完，坏 ", bad)
	quit(bad)
