extends SceneTree
## 计分水桶和肚子的水不许画出坏多边形（外壳线 ee4db6b1 上 battle_check 撞到 _wave_fill 三角化失败）。
## 水桶：水位 0 到 3 桶按 0.01 一步，锁住 0 到 3 桶，倾斜两头到底、起伏拉满、各种相位，全扫；
## 每个要画的多边形先自己三角化，失败一次就算没过。肚子：0、1 两头和中间，减速、封住、倒空的时刻都取一遍水面。
const Dippers := preload("res://src/view/battle/battle_dippers.gd")
const Motion := preload("res://src/view/common/water_motion.gd")
var bad := PackedStringArray()
var drawn := 0

class Probe extends Control:
	var fails: Array = []
	var count := 0
	var note := ""
	var steps := 0
	var done := false
	func check(pts: PackedVector2Array, _color: String) -> void:
		count += 1
		if Geometry2D.triangulate_polygon(pts).is_empty():
			fails.append(note + " " + str(pts))
	## 在画的回调里扫（画法只许在这里调）
	func _draw() -> void:
		for need: int in [3, 4, 5]:
			for k: int in need * 100 + 1:
				var amount := k / 100.0
				for tilt: float in [-1.0, -0.3, 0.0, 0.3, 1.0]:
					for amp: float in [0.0, 0.05, 0.5]:
						for phase: float in [0.0, 1.3, PI, 4.4]:
							var m := {"level": amount / need, "amp": amp, "tilt": tilt, "phase": phase, "waves": 3.0 if amount / need >= 0.9 else 2.0}
							note = "need %d 水 %.2f 倾斜 %.1f 起伏 %.2f 相位 %.1f" % [need, amount, tilt, amp, phase]
							Dippers._well(self, 0, Vector2(400, 300), 0.0, amount, need, -1, m)
							steps += 1
		done = true

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var probe := Probe.new()
	probe.size = Vector2(800, 600)
	root.add_child(probe)
	Dippers.probe = probe
	probe.queue_redraw()
	for i: int in 10:
		await process_frame
		if probe.done:
			break
	Dippers.probe = null
	var steps := probe.steps
	if not probe.done:
		bad.append("画的回调没跑到")
	for f: String in probe.fails.slice(0, 10):
		bad.append("水桶三角化失败：" + f)
	if probe.fails.size() > 10:
		bad.append("……共 %d 次" % probe.fails.size())
	# 肚子：每一刻的水面都在上下沿之间，平均等于水位
	var t := Motion.track("sweep")
	t.kicks.append_array([[0.2, 0.5, 1.0], [0.4, 0.5, -1.0]])
	t.drains.append([1.0, 1.0])
	t.slow.append([0.5, 1.5])
	t.stop.append([1.6, 2.4])
	t.fills.append([0.3, 1.0])
	for k: int in 101:
		var level := k / 100.0
		for sec: float in [0.0, 0.21, 0.45, 0.7, 1.05, 1.2, 1.8, 2.2, 2.6]:
			var m := Motion.sample(t, sec, level)
			for i: int in 41:
				var s := float(m.level) + Motion.offset(m, i / 40.0)
				if s < -0.0001 or s > 1.0001:
					bad.append("肚子水面出界：水位 %.2f 第 %.2f 秒 u=%.2f 水面 %.4f" % [level, sec, i / 40.0, s])
					break
	for line: String in bad.slice(0, 12):
		printerr(line)
	if bad.is_empty():
		print("SWEEP_PASS 水桶 %d 种、多边形 %d 个，三角化一次不失败；肚子 0 到 1 全扫不出界" % [steps, probe.count])
	else:
		print("SWEEP_FAIL ", bad.size())
	quit(0 if bad.is_empty() else 1)
