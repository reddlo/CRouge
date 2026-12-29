extends SceneTree

const Replay := preload("res://src/view/battle/battle_replay.gd")
const Fixtures := preload("res://tests/view/battle/fixtures.gd")

var catalog := {}
var failures: Array[String] = []
var count := 0
var roll_checks := 0

func _initialize() -> void:
	catalog = Fixtures.items()
	for path: String in DirAccess.get_files_at(Fixtures.FOLDER):
		if path.ends_with(".json"):
			_check(path.get_basename())
	if roll_checks == 0:
		failures.append("没有验证梢段滚落的压力")
	print("REPLAY ", count, " 场，错误 ", failures.size(),"，梢段滚落 ",roll_checks)
	for message: String in failures.slice(0, 12):
		printerr(message)
	quit(0 if count == 14 and failures.is_empty() else 1)

func _check(label: String) -> void:
	var rec := Fixtures.battle(label)
	var view := Replay.new()
	if not view.setup(rec.me, rec.foe, rec.log, catalog, rec.opts):
		failures.append(view.score.error)
		return
	var timeline := view.score
	var ratio := timeline.duration / (timeline.last_tick * 0.1)
	print("%s %d 行 %.2f 秒 ×%.3f" % [label, rec.log.size(), timeline.duration,ratio])
	if ratio > 1.60001:
		failures.append(label + " 演出超时")
	var seen: Array[int] = []
	for e: Dictionary in rec.log:
		var i := int(e.i)
		var ref := "%s#%d" % [label,i]
		if e.k == "响" and int(view.water_at(e.s, e.t)) != int(view.state.water[e.s].cap):
			failures.append(ref + " 未满就响")
		view.seek(i)
		seen.append(hash(view.state))
		if e.has("d") and view.pressure(0) - view.pressure(1) != int(e.d):
			failures.append(ref + " 层数重算压力差错误")
		if e.k == "压" and (view.pressure(0) != int(e.x.me) or view.pressure(1) != int(e.x.foe)):
			failures.append(ref + " 压力不符")
		if e.k == "声" and view.bucket_at(int(e.o), e.t) < int(e.n):
			failures.append(ref + " 舀水瓢数不符")
		if i > 0 and timeline.starts[i] < timeline.ends[i-1]:
			failures.append(ref + " 演出重叠")
		_timing(timeline,i,ref)
		if e.k in ["落","减"] and not view.diff_changes[i]:
			# 两种写法：整段抵消写「总重不变」；被气泡顶着写「不算重」，那一段得真有气泡
			var said: String = view.impact(e)
			var floated := int(view.state.weights.get(str(e.o).left(4) + "气", 0)) > 0
			if not "total unchanged" in said and not (floated and "held up by a bubble" in said):
				failures.append(ref + " 抵消后压力应不变：" + said)
		if e.k == "减" and e.x.how == "滚" and e.o.ends_with("/3/圆"):
			var loss := int(e.n) * 3
			if absi(view.diff_changes[i]) == loss:
				roll_checks += 1
				if view.impact(e) != "%d x3, total −%d" % [int(e.n),loss]:
					failures.append(ref + " 梢段落水的分量与压力不对应")
	if view.state.winner != int(rec.result.winner) or view.state.why != rec.result.reason:
		failures.append(label + " 胜负不符")
	for i: int in range(rec.log.size()-1,-1,-7):
		view.seek(i)
		if hash(view.state) != seen[i]:
			failures.append("%s#%d 回拖后状态变了" % [label,i])
	count += 1

func _timing(score: Replay.Score, i: int, ref: String) -> void:
	var e: Dictionary = score.events[i]
	if e.k == "落" and not is_equal_approx(score.hits[i] - score.starts[i],0.18):
		failures.append(ref + " 落地时长不对")
	if e.k == "响":
		var j := i + 1
		while j < score.events.size() and int(score.events[j].c) == i:
			j += 1
		if score.ends[j-1]-score.starts[i] < 0.34999:
			failures.append(ref + " 一次响及其动作少于 0.35 秒")
	if not is_equal_approx(score.tick_at(score.starts[i]),e.t):
		failures.append(ref + " 拍号与演出时间不符")
	if not is_equal_approx(score.tick_at(score.time_for_tick(e.t)),e.t):
		failures.append(ref + " 跳到该拍失败")
