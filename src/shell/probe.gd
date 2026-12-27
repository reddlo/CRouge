extends Node

const ART := "res://src/view/common/item_art.gd"
const PRESS := "res://src/view/screens/press.gd"
const SCENERY := "res://src/view/screens/scenery.gd"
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
var guard: Object = null   # 外壳的 guard：卡顿时取最近几笔动作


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
	if ms > 500.0 and guard != null:
		# 卡了半秒以上：记下在哪组、刚做过什么（长跑验收找卡顿用）
		var trail: Array = guard.get("trail")
		print("PROBE_HITCH %.0f %s %s" % [ms, group, " | ".join(trail.slice(maxi(0, trail.size() - 3)))])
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



## 纹理账本：各处缓存里留着的纹理，按来源分组估算字节（RGBA8，带 mipmap 乘 4/3）。按 RID 去重。
## 引擎没开放 texture_debug_usage，所以只能数我们自己留着引用的；和 RENDER_TEXTURE_MEM_USED 的差就是别处（字体图集等）。
static func inventory() -> Dictionary:
	var seen := {}
	var groups := {}
	var add := func(group: String, tex: Variant) -> void:
		if not tex is Texture2D:
			return
		var t: Texture2D = tex
		var rid := t.get_rid().get_id()
		if seen.has(rid):
			return
		seen[rid] = true
		var b := float(t.get_width() * t.get_height() * 4) * (4.0 / 3.0 if t.has_mipmaps() else 1.0)
		var path := t.resource_path
		var g := group
		if path.contains("/scenes/"):
			g = "场景大图"
		elif path.contains("/characters/"):
			g = "立绘"
		elif path.contains("/items/") or path.contains("/fx/pilot/"):
			g = "物品图"
		elif path.contains("/marks/"):
			g = "印记"
		var e: Dictionary = groups.get(g, {"n": 0, "mib": 0.0, "biggest": ""})
		e.n += 1
		e.mib += b / 1048576.0
		if e.biggest == "" or b > float(e.get("_big", 0)):
			e["_big"] = b
			e.biggest = "%s %dx%d" % [path.get_file(), t.get_width(), t.get_height()]
		groups[g] = e
	var walk := func(v: Variant, group: String, self_ref: Callable) -> void:
		if v is Texture2D:
			add.call(group, v)
		elif v is Dictionary:
			for x: Variant in (v as Dictionary).values():
				self_ref.call(x, group, self_ref)
		elif v is Array:
			for x: Variant in v:
				self_ref.call(x, group, self_ref)
	for pair: Array in [[ART, "_textures"], [ART, "_cache"], [ART, "_marks"], [PRESS, "_images"], [SCENERY, "cache"], [ART, "_big"], [ART, "_portraits"]]:
		if ResourceLoader.exists(pair[0]):
			var sc: Script = load(pair[0])
			walk.call(sc.get(pair[1]), "其他", walk)
	var total := 0.0
	for g: String in groups:
		groups[g].erase("_big")
		groups[g].mib = snappedf(groups[g].mib, 0.1)
		total += groups[g].mib
	return {"groups": groups, "ours_mib": snappedf(total, 0.1),
		"texture_mib": snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.1),
		"video_mib": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
		"static_mib": snappedf(OS.get_static_memory_usage() / 1048576.0, 0.1),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"t_ms": Time.get_ticks_msec()}
