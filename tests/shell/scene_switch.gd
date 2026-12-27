extends Control
## 换地点那一下卡多久：依次换到十个地点（场景各层第一次载入），量换的那一帧和前后最长一帧。
const Scenery := preload("res://src/view/screens/scenery.gd")
var world := Scenery.new()
var stamps: Array = []

func _draw() -> void:
	if world.key != "":
		world.paint(self, Vector2.ZERO, 1.0)

func run() -> void:
	world.still("dangzhong")
	queue_redraw()
	for i: int in 10:
		await get_tree().process_frame
	var keys := ["shaichang", "shuikou", "banfeng", "fengkoujia", "dangzhong-late", "shaichang-late", "shuikou-late", "banfeng-late", "fengkoujia-late", "dangzhong"]
	var worst := 0.0
	for k: String in keys:
		if not Scenery.table.has(k):
			continue
		world.still(k)
		var t0 := Time.get_ticks_usec()
		queue_redraw()
		await RenderingServer.frame_post_draw
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		worst = maxf(worst, ms)
		print("SWITCH %s %.1fms" % [k, ms])
		for i: int in 5:
			await get_tree().process_frame
	print("SWITCH 最长一帧 %.1fms" % worst)
