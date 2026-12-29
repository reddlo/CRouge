extends SceneTree
## 命令行入口：把 stutter_probe.gd 挂到根上跑。参数见那个文件。

func _initialize() -> void:
	root.add_child.call_deferred(load("res://tools/audio/stutter_probe.gd").new())
