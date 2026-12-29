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
	FrameCost.enabled = true
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_last = Time.get_ticks_usec()


var _frames_seen := 0
var _held: Dictionary = {}
var slow_frames: Array = []   # 超过 33 毫秒的帧（各段、渲染、process），报告里带出去
var _fresh := 0            # 换到一种没见过的页面后头几帧记成「头一回」
var _phases_seen := {}

var stage: Object = null    # 外壳的 stage：每帧看现在是哪一页（换页那一帧比自动玩记页面早）
var _last_page := ""
var _since_switch := 0
var _page_stats: Dictionary = {}   # 页 -> {头一回那几帧最慢、之后换进来头 6 帧最慢、帧时合计、帧数}

func mark(phase: String, day: int) -> void:
	group = "%s/d%d" % [phase, day]

## 换页统计：每种页面头一回进来那几帧的最慢、之后每次换进来头几帧的最慢、平时的平均。
func page_summary() -> Dictionary:
	var out := _page_stats.duplicate(true)
	for k: String in out:
		out[k] = {"first_max": snappedf(out[k].first_max, 0.1), "switch_max": snappedf(out[k].switch_max, 0.1),
			"avg": snappedf(out[k].sum / maxi(1, out[k].n), 0.01), "frames": out[k].n}
	return out


func sample() -> void:
	pass  # 每帧在 _process 里自动记，这里留给调用方显式打点用


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	_last = now
	var cost := FrameCost.take()
	var render_cpu := RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu()
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	var on_page := str(stage.get("phase")) if stage != null else group
	# 自动玩换页后要截完图才 mark：换页头几帧 group 还是上一页的。这一帧画的是哪一页按外壳当前的页记，天数照 group 的
	# （day9 验收里路口页自己的头一帧被记成 night/d1、shop/d4，看着像藏起来的路口在白画）
	var label := group
	if stage != null and on_page != "" and group.contains("/"):
		label = "%s/%s" % [on_page, group.get_slice("/", 1)]
	if stage != null and on_page != _last_page:
		_last_page = on_page
		_since_switch = 0
		if not _phases_seen.has(on_page):
			_phases_seen[on_page] = true
			_fresh = 6
	_since_switch += 1
	var row: Dictionary = _page_stats.get(on_page, {"first_max": 0.0, "switch_max": 0.0, "sum": 0.0, "n": 0})
	if _fresh > 0:
		row.first_max = maxf(row.first_max, ms)
	elif _since_switch <= 6:
		row.switch_max = maxf(row.switch_max, ms)
	row.sum += ms
	row.n += 1
	_page_stats[on_page] = row
	# 引擎记的「process 那一步用了多久」是上一帧的：上一帧的慢帧记录等到这一帧再补上、打出来
	if not _held.is_empty():
		_held["proc"] = snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.1)
		# 慢帧先攒在内存里，最后一起写进报告：每帧都打日志会拖慢下一帧（写盘慢时一串连着慢）
		if slow_frames.size() < 3000:
			slow_frames.append(_held)
		_held = {}
	if ms > 33.0 and _frames_seen > 3:
		# 超过 33 毫秒的帧：哪组、是不是这一页头几帧、各段花了多少、渲染线程和显卡各多少
		_held = {"ms": snappedf(ms, 0.1), "group": label, "mark": group, "page": on_page, "fresh": _fresh, "since": _since_switch,
			"parts": cost, "render_cpu": snappedf(render_cpu, 0.1), "gpu": snappedf(gpu, 0.1)}
	_frames_seen += 1
	_fresh = maxi(0, _fresh - 1)
	if ms > 500.0 and guard != null:
		# 卡了半秒以上：记下在哪组、刚做过什么、这一帧各段（换页、存档、取图……）、process 那一步、渲染、内存，
		# 下次再碰上能看出是游戏自己在算、在等盘，还是整个进程被挂起（各段都小、process 也小就是外面的事）
		var trail: Array = guard.get("trail")
		print("PROBE_HITCH %.0f %s %s %s" % [ms, label, " | ".join(trail.slice(maxi(0, trail.size() - 3))), JSON.stringify({
			"parts": cost, "render_cpu": snappedf(render_cpu, 0.1), "gpu": snappedf(gpu, 0.1),
			"proc_prev": snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.1),
			"static_mib": snappedf(OS.get_static_memory_usage() / 1048576.0, 0.1),
			"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT))})])
	var rid := get_viewport().get_viewport_rid()
	_push(_frames, ms, label)
	_push(_cpu, RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu(), label)
	_push(_gpu, RenderingServer.viewport_get_measured_render_time_gpu(rid), label)
	peak_static = maxi(peak_static, OS.get_static_memory_usage())
	peak_video = maxf(peak_video, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
	peak_texture = maxf(peak_texture, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))
	peak_objects = maxi(peak_objects, int(Performance.get_monitor(Performance.OBJECT_COUNT)))


var lean := false   # --lean-probe：不留每帧的帧时（长跑量内存时，免得量的东西自己越攒越多）

func _push(table: Dictionary, v: float, key: String) -> void:
	if lean:
		return
	if not table.has(key):
		table[key] = PackedFloat32Array()
	var arr: PackedFloat32Array = table[key]
	if arr.size() < 20000:
		arr.append(v)
		table[key] = arr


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
		elif path.contains("/items/"):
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
