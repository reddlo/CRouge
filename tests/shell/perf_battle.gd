extends Control
## 性能测量用的场景：放一场真实的满架战斗（tests/fixtures/battles/<名字>.json），给 capture.py 的计划调。
##   {"call": "start", "args": ["strong8", 1.0]}  然后 {"measure": "battle", "sec": 8}

const View := preload("res://src/view/battle/battle_view.gd")

var view: Control


func start(name: String, speed: float = 1.0) -> void:
	var path := "res://tests/fixtures/battles/%s.json" % name
	var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	if view != null:
		view.queue_free()
	view = View.new()
	add_child(view)
	view.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var opts := {"line": int(rec.line), "nails": int(rec.nails), "source": name, "autoplay": true, "speed": speed}
	if not view.setup(rec.me, rec.foe, rec.log, RunData.items(), opts):
		push_error("满架战斗放不了：%s" % name)
	print("PERF_BATTLE %s 物品 %d 对 %d，日志 %d 条" % [name, rec.me.items.size(), rec.foe.items.size(), rec.log.size()])
