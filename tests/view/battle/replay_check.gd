extends SceneTree

const Replay := preload("res://src/view/battle/battle_replay.gd")
const Fixtures := preload("res://tests/view/battle/fixtures.gd")

var catalog := {}
var failures: Array[String] = []
var count := 0

func _initialize() -> void:
	catalog = Fixtures.items()
	for path: String in DirAccess.get_files_at(Fixtures.FOLDER):
		if path.ends_with(".json"):
			_check(path.get_basename())
	print("REPLAY ", count, " 场，错误 ", failures.size())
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
			failures.append(ref + " 舀水格数不符")
		if i > 0 and timeline.starts[i] < timeline.ends[i-1]:
			failures.append(ref + " 演出重叠")
	if view.state.winner != int(rec.result.winner) or view.state.why != rec.result.reason:
		failures.append(label + " 胜负不符")
	for i: int in range(rec.log.size()-1,-1,-7):
		view.seek(i)
		if hash(view.state) != seen[i]:
			failures.append("%s#%d 回拖后状态变了" % [label,i])
	count += 1
