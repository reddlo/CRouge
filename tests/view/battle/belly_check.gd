extends SceneTree
## 肚里的水（20 号文档第四节）：起伏按宽度平均为零、两头收到零、回弹不超过上限、减少动态只留水位、
## 同一时刻取两次一样（不靠帧积分），以及水的动画不动结算时刻。像素那两项在 capture.gd 的 belly 组。
const Motion := preload("res://src/view/common/water_motion.gd")
const Cut := preload("res://src/view/common/cut_theme.gd")
const View := preload("res://src/view/battle/battle_view.gd")
const Score := preload("res://src/view/battle/battle_score.gd")
const F := preload("res://tests/view/battle/fixtures.gd")
var bad := PackedStringArray()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var t := Motion.track("x")
	t.kicks.append_array([[0.5, 0.05, 0.08], [1.0, 0.04, -0.06]])
	t.fills.append([0.8, 1.0])
	t.drains.append([2.0, 0.6])
	t.slow.append([1.2, 1.8])
	t.stop.append([2.4, 3.0])
	for level: float in [0.0, 0.01, 0.2, 0.5, 0.88, 0.95, 1.0]:
		for sec: float in [0.0, 0.55, 0.9, 1.1, 1.5, 2.1, 2.7, 3.4]:
			var m := Motion.sample(t, sec, level, 0.01)
			var mean := 0.0
			for i: int in 400:
				mean += Motion.offset(m, (float(i) + 0.5) / 400.0)
			mean /= 400.0
			if absf(mean) > 0.0005:
				bad.append("水位 %.2f 第 %.1f 秒：起伏平均 %.4f 不为零" % [level, sec, mean])
			var room := minf(float(m.level), 1.0 - float(m.level))
			if float(m.amp) + absf(float(m.tilt)) * 0.5 > room + 0.0001:
				bad.append("水位 %.2f 第 %.1f 秒：起伏越过上下沿" % [level, sec])
			if sec < 2.0 or sec > 2.25:
				if float(m.level) > level + 0.0100001 or float(m.level) < level - 0.0100001:
					bad.append("水位 %.2f 第 %.1f 秒：回弹 %.4f 超过上限" % [level, sec, float(m.level) - level])
			if Motion.sample(t, sec, level, 0.01) != m:
				bad.append("同一时刻取两次不一样")
	# 被封住时静止：封住的两个时刻水面一样
	var a := Motion.sample(t, 2.5, 0.5)
	var b := Motion.sample(t, 2.9, 0.5)
	if a.phase != b.phase or a.amp != b.amp or a.tilt != b.tilt:
		bad.append("被封住时水面还在动")
	# 倒空：0.25 秒里落下去，过后就是真水位
	if float(Motion.sample(t, 2.1, 0.0).level) <= 0.0 or float(Motion.sample(t, 2.3, 0.0).level) != 0.0:
		bad.append("倒空没有在 0.25 秒里落下去")
	# 减少动态：只留水位
	var keep := Cut.motion
	Cut.motion = 0
	var still := Motion.sample(t, 0.6, 0.4)
	if float(still.amp) != 0.0 or float(still.tilt) != 0.0 or float(still.level) != 0.4 or Motion.sample(t, 1.3, 0.4) != still:
		bad.append("减少动态打开后水还在动")
	Cut.motion = keep
	# 水的动画不动结算时刻：战斗页装上后的时间轴和单独排出来的一样
	var rec := F.battle("day3-1")
	rec.opts.autoplay = false
	var view := View.new()
	root.add_child(view)
	if not view.setup(rec.me, rec.foe, rec.log, F.items(), rec.opts):
		bad.append("装不上战斗")
	else:
		var alone := Score.new()
		alone.build(rec.log, "day3-1")
		if alone.duration != view.replay.score.duration or alone.hits != view.replay.score.hits:
			bad.append("水的动画改了结算时刻")
		if view.replay.tracks.is_empty():
			bad.append("没记下物品的水账")
	view.free()
	for line: String in bad.slice(0, 12):
		printerr(line)
	print("BELLY_PASS 起伏平均为零、两头收住、回弹有上限、封住静止、倒空 0.25 秒、减少动态静止、结算时刻不变" if bad.is_empty() else "BELLY_FAIL %d" % bad.size())
	quit(0 if bad.is_empty() else 1)
