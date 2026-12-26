extends SceneTree
## 通用截图驱动：由 capture.py 在独立桌面里启动，不用自己跑。
## godot --path <项目> -s res://tools/capture/driver.gd -- <计划.json> <输出目录>
##
## 计划：{"scene": "res://…tscn 或 .gd（.gd 会 new() 一个）", "actions": [动作…]}
## 动作（按顺序执行）：
##   {"wait": 帧数}                     等几帧
##   {"sec": 秒}                        等几秒（墙钟）
##   {"shot": "名字"}                   截一张 <名字>.png
##   {"call": "方法", "args": [...], "path": "子节点路径（可省）"}   调场景上的方法
##   {"set": "属性", "value": 值, "path": "…"}                       设属性
##   {"click": [x, y]}                  在视口里点一下（1920×1080 设计坐标，只送进游戏，不碰系统鼠标）
##   {"hover": [x, y]}  {"drag": [[x1, y1], [x2, y2]]}  {"key": "SPACE"}
##   {"measure": "名字", "sec": 秒}     这几秒里记帧时间（墙钟、CPU、GPU 渲染时间）
##   {"until": "属性或无参方法", "path": "…", "timeout": 秒}   等它变成真
## 参数里 {"$json": "res://…json"} 会换成那个文件的内容。
## 结果写到 <输出目录>/capture.json：每张图、每段帧时间、内存峰值、启动用时、报错条数。

var plan: Dictionary = {}
var out: String = ""
var scene: Node
var report: Dictionary = {"shots": [], "measures": {}, "errors": [], "boot_ms": 0}
var failed := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("用法：-s res://tools/capture/driver.gd -- <计划.json> <输出目录>")
		quit(2)
		return
	plan = _read(args[0])
	out = args[1]
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _read(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		push_error("计划文件读不了：%s" % path)
		return {}
	return data


func _run() -> void:
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	if not _load_scene():
		_done(3)
		return
	await process_frame
	await process_frame
	report.boot_ms = Time.get_ticks_msec()
	print("CAPTURE t=%d 场景就绪" % Time.get_ticks_msec())
	for a: Dictionary in plan.get("actions", []):
		await _do(_expand(a))
		print("CAPTURE t=%d %s" % [Time.get_ticks_msec(), JSON.stringify(a).left(80)])
		if failed:
			break
	_done(1 if failed else 0)


func _load_scene() -> bool:
	var path := str(plan.get("scene", ProjectSettings.get_setting("application/run/main_scene", "")))
	if not ResourceLoader.exists(path):
		_fail("场景不存在：%s" % path)
		return false
	var res: Resource = load(path)
	if res is PackedScene:
		scene = (res as PackedScene).instantiate()
	elif res is Script:
		scene = (res as Script).new()
	if scene == null:
		_fail("场景实例化不了：%s" % path)
		return false
	root.add_child(scene)
	if scene is Control:
		(scene as Control).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return true


func _expand(v: Variant) -> Variant:
	if v is Dictionary:
		if v.size() == 1 and v.has("$json"):
			return JSON.parse_string(FileAccess.get_file_as_string(str(v["$json"])))
		var d := {}
		for k: Variant in v:
			d[k] = _expand(v[k])
		return d
	if v is Array:
		return (v as Array).map(_expand)
	return v


func _target(a: Dictionary) -> Node:
	var p := str(a.get("path", ""))
	return scene if p == "" else scene.get_node_or_null(p)


func _do(a: Dictionary) -> void:
	if a.has("measure"):
		await _measure(str(a.measure), float(a.get("sec", 3)))
	elif a.has("wait"):
		for i: int in int(a.wait):
			await process_frame
	elif a.has("sec"):
		await create_timer(float(a.sec)).timeout
	elif a.has("shot"):
		await _shot(str(a.shot))
	elif a.has("call"):
		var n := _target(a)
		if n == null or not n.has_method(str(a.call)):
			_fail("调不了 %s.%s" % [a.get("path", ""), a.call])
		else:
			await n.callv(str(a.call), a.get("args", []))
	elif a.has("set"):
		var n2 := _target(a)
		if n2 == null:
			_fail("找不到节点 %s" % a.get("path", ""))
		else:
			n2.set(str(a.set), a.value)
	elif a.has("until"):
		await _until(a)
	else:
		await _input(a)


func _input(a: Dictionary) -> void:
	if a.has("click"):
		await _mouse(_pt(a.click), true)
	elif a.has("hover"):
		await _mouse(_pt(a.hover), false)
	elif a.has("drag"):
		await _drag(_pt(a.drag[0]), _pt(a.drag[1]))
	elif a.has("key"):
		await _key(str(a.key))
	else:
		_fail("认不得的动作 %s" % a)


## 设计坐标（1920×1080，超宽时内容居中）换成视口坐标。
func _pt(xy: Array) -> Vector2:
	var vp := root.get_visible_rect().size
	var margin := ((vp - Vector2(1920, 1080)) * 0.5).round()
	return Vector2(float(xy[0]), float(xy[1])) + margin


func _mouse(p: Vector2, click: bool) -> void:
	var move := InputEventMouseMotion.new()
	move.position = p
	move.global_position = p
	root.push_input(move, true)
	await process_frame
	if not click:
		return
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = p
		e.global_position = p
		root.push_input(e, true)
		await process_frame


func _drag(a: Vector2, b: Vector2) -> void:
	await _mouse(a, false)
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = a
	root.push_input(e, true)
	for i: int in range(1, 9):
		var m := InputEventMouseMotion.new()
		m.position = a.lerp(b, i / 8.0)
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(m, true)
		await process_frame
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = b
	root.push_input(up, true)
	await process_frame


func _key(name: String) -> void:
	var code := OS.find_keycode_from_string(name)
	if code == KEY_NONE:
		_fail("认不得的键 %s" % name)
		return
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		root.push_input(e)
		await process_frame


func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := out.path_join(name + ".png")
	if img == null or img.save_png(path) != OK:
		_fail("截图写不了 %s" % path)
		return
	report.shots.append({"name": name, "size": [img.get_width(), img.get_height()],
		"static_mib": snappedf(OS.get_static_memory_usage() / 1048576.0, 0.1)})


func _measure(name: String, sec: float) -> void:
	var wall := PackedFloat32Array()
	var cpu := PackedFloat32Array()
	var gpu := PackedFloat32Array()
	var rid := root.get_viewport_rid()
	var end := Time.get_ticks_msec() + int(sec * 1000)
	var last := Time.get_ticks_usec()
	var peak := 0
	while Time.get_ticks_msec() < end:
		await process_frame
		var now := Time.get_ticks_usec()
		wall.append((now - last) / 1000.0)
		last = now
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu())
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		peak = maxi(peak, OS.get_static_memory_usage())
	report.measures[name] = {"frame_ms": _stats(wall), "cpu_ms": _stats(cpu), "gpu_ms": _stats(gpu),
		"static_peak_mib": snappedf(peak / 1048576.0, 0.1),
		"video_mib": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
		"texture_mib": snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.1)}


func _until(a: Dictionary) -> void:
	var n := _target(a)
	var key := str(a.until)
	var end := Time.get_ticks_msec() + int(float(a.get("timeout", 10)) * 1000)
	while Time.get_ticks_msec() < end:
		var v: Variant = n.call(key) if n != null and n.has_method(key) else (n.get(key) if n != null else null)
		if v:
			return
		await process_frame
	_fail("等不到 %s" % key)


static func _stats(arr: PackedFloat32Array) -> Dictionary:
	if arr.size() < 3:
		return {"n": arr.size()}
	var s := arr.duplicate()
	s.sort()
	var total := 0.0
	for v: float in s:
		total += v
	return {"n": s.size(), "avg": snappedf(total / s.size(), 0.01), "p50": snappedf(s[s.size() / 2], 0.01),
		"p95": snappedf(s[int(s.size() * 0.95)], 0.01), "p99": snappedf(s[mini(s.size() - 1, int(s.size() * 0.99))], 0.01),
		"max": snappedf(s[s.size() - 1], 0.01)}


func _fail(why: String) -> void:
	failed = true
	report.errors.append(why)
	push_error("截图驱动：" + why)


func _done(code: int) -> void:
	report["ok"] = code == 0
	var f := FileAccess.open(out.path_join("capture.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, " "))
		f.close()
	print("CAPTURE_DONE ok=%s shots=%d" % [code == 0, report.shots.size()])
	quit(code)
