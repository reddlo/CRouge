extends Node
## 记帧时间和内存：按「画面/第几天」分组，每帧一条墙钟帧时间，外加视口的 CPU、GPU 渲染时间。
## 自动玩、截图工具、性能报告共用。

var group: String = "boot"
var _frames: Dictionary = {}   # group -> PackedFloat32Array（毫秒）
var _cpu: Dictionary = {}
var _gpu: Dictionary = {}
var _last: int = 0
var peak_static: int = 0
var peak_video: float = 0
var peak_texture: float = 0
var peak_objects: int = 0


func _ready() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_last = Time.get_ticks_usec()


func mark(phase: String, day: int) -> void:
	group = "%s/d%d" % [phase, day]


func sample() -> void:
	pass  # 每帧在 _process 里自动记，这里留给调用方显式打点用


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	_last = now
	var rid := get_viewport().get_viewport_rid()
	_push(_frames, ms)
	_push(_cpu, RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu())
	_push(_gpu, RenderingServer.viewport_get_measured_render_time_gpu(rid))
	peak_static = maxi(peak_static, OS.get_static_memory_usage())
	peak_video = maxf(peak_video, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
	peak_texture = maxf(peak_texture, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))
	peak_objects = maxi(peak_objects, int(Performance.get_monitor(Performance.OBJECT_COUNT)))


func _push(table: Dictionary, v: float) -> void:
	if not table.has(group):
		table[group] = PackedFloat32Array()
	var arr: PackedFloat32Array = table[group]
	if arr.size() < 20000:
		arr.append(v)
		table[group] = arr


static func stats(arr: PackedFloat32Array) -> Dictionary:
	if arr.size() < 3:
		return {"n": arr.size()}
	var s := arr.duplicate()
	s.sort()
	var total := 0.0
	for v: float in s:
		total += v
	var at := func(q: float) -> float: return snappedf(s[mini(s.size() - 1, int(q * s.size()))], 0.01)
	return {"n": s.size(), "avg": snappedf(total / s.size(), 0.01), "p50": at.call(0.5), "p95": at.call(0.95),
		"p99": at.call(0.99), "max": snappedf(s[s.size() - 1], 0.01)}


## 汇总：每组的帧时间，加上整体的内存峰值（MiB）。
func summary() -> Dictionary:
	var groups := {}
	for g: String in _frames:
		groups[g] = {"frame_ms": stats(_frames[g]), "cpu_ms": stats(_cpu[g]), "gpu_ms": stats(_gpu[g])}
	return {"groups": groups, "peak_static_mib": snappedf(peak_static / 1048576.0, 0.1),
		"peak_video_mib": snappedf(peak_video / 1048576.0, 0.1), "peak_texture_mib": snappedf(peak_texture / 1048576.0, 0.1),
		"peak_objects": peak_objects}
