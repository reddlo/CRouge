extends SceneTree
## 量帧时间：满屏 18 件物品（两边各九格）加两只计分水桶，正常速度放 4 秒，
## 记主视口每帧渲染的 CPU、GPU 时间和脚本处理时间。参数：输出文件、分辨率（1280x720 或 3840x2160）。
const View := preload("res://src/view/battle/battle_view.gd")
const F := preload("res://tests/view/battle/fixtures.gd")
const Linked := preload("res://tests/view/battle/integration.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := str(args[0])
	var dims := str(args[1]).split("x")
	var pixels := Vector2i(int(dims[0]), int(dims[1]))
	var target: Viewport = root
	if root.size != pixels:
		var sub := SubViewport.new()
		sub.size = pixels
		var factor := minf(pixels.x / 1920.0, pixels.y / 1080.0)
		sub.size_2d_override = Vector2i((Vector2(pixels) / factor).round())
		sub.size_2d_override_stretch = true
		sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(sub)
		target = sub
	var cards := F.items()
	var ones: Array = []
	for id: String in RunData.items().keys():
		if int(RunData.items()[id].get("cells", 1)) == 1:
			ones.append(id)
	ones.sort()
	var me := {"cells": 9, "items": []}
	var foe := {"cells": 9, "items": []}
	for i: int in 9:
		me.items.append({"id": ones[(i * 7) % ones.size()], "cell": i + 1, "tier": 2})
		foe.items.append({"id": ones[(i * 11 + 3) % ones.size()], "cell": i + 1, "tier": 2})
	var opts := {"line": 400, "log": true, "day": 6}
	opts.catalog = Linked.table_for({"me": me, "foe": foe, "opts": opts}, cards)
	var r := Linked.Rules.run(me, foe, opts)
	opts.erase("catalog")
	opts.autoplay = false
	var view := View.new()
	target.add_child(view)
	view.size = Vector2(1920, 1080)
	assert(view.setup(me, foe, r.log, cards, opts))
	var rid := target.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	view.seek_seconds(3.0)
	view.play()
	var cpu: Array[float] = []
	var gpu: Array[float] = []
	var proc: Array[float] = []
	for n: int in 300:
		await process_frame
		await RenderingServer.frame_post_draw
		if n < 60:
			continue
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		proc.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	var line := "%s 物品 %d 件：渲染 CPU 平均 %.3f ms、GPU 平均 %.3f ms（第 95 百分位 %.3f ms），脚本处理平均 %.3f ms，%d 帧" % [
		str(args[1]), view.frame.items.size(), _mean(cpu), _mean(gpu), _p95(gpu), _mean(proc), gpu.size()]
	print(line)
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_line(line)
	f.close()
	quit()

func _mean(a: Array[float]) -> float:
	var s := 0.0
	for x: float in a:
		s += x
	return s / maxf(1, a.size())

func _p95(a: Array[float]) -> float:
	var b := a.duplicate()
	b.sort()
	return b[mini(b.size() - 1, int(b.size() * 0.95))] if not b.is_empty() else 0.0
