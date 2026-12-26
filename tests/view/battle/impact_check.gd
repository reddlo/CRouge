extends SceneTree
## 声音只接 event_hit 一次。impact_frame 的序号必须正好是触板、舀水或开始洒水的那一行。
const View := preload("res://src/view/battle/battle_view.gd")
const Samples := preload("res://tests/view/battle/fixtures.gd")
var view := View.new()
var hits: Array[int] = []
var impacts: Array[int] = []
var count := 0
var kinds := {}

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.add_child(view)
	view.event_hit.connect(func(e: Dictionary) -> void: hits.append(int(e.i)))
	view.impact_frame.connect(_impact)
	var cards := Samples.items()
	var cases := 0
	for file: String in DirAccess.get_files_at(Samples.FOLDER):
		if not file.ends_with(".json"):
			continue
		var b := Samples.battle(file.get_basename())
		assert(view.setup(b.me,b.foe,b.log,cards,b.opts))
		view.set_process(false)
		_through(b.log)
		_step()
		cases += 1
		await process_frame
	assert(cases == 14 and kinds.size() == View.IMPACTS.size(),str(kinds))
	print("IMPACT_PASS ",cases," 场，",count," 次，",kinds)
	quit()

func _impact(i: int, kind: String) -> void:
	assert(view.replay.score.events[i].k == kind and kind in View.IMPACTS)
	assert(hits.back() == i)
	impacts.append(i)

func _through(logbook: Array) -> void:
	var table := view.replay.score
	for e: Dictionary in logbook:
		if e.k not in View.IMPACTS:
			continue
		var t := table.hits[int(e.i)]
		var offset := 0.18 if e.k == "落" else 0.0
		assert(is_equal_approx(t - table.starts[int(e.i)],offset))
		impacts.clear()
		hits.clear()
		view.seek_seconds(maxf(0,t - 0.001))
		view.set_speed(View.SPEEDS[int(e.i)%4])
		assert(impacts.is_empty() and hits.is_empty())
		if t >= 0.001:
			view._process(0.0005/view.speed)
			assert(impacts.is_empty())
		view._process(0.0006/view.speed)
		assert(impacts == [int(e.i)] and view.frame.index == int(e.i))
		view._process(0.0001/view.speed)
		assert(impacts.size() == 1)
		kinds[e.k] = int(kinds.get(e.k,0))+1
		count += 1

func _step() -> void:
	var table := view.replay.score
	for i: int in table.steps:
		if table.events[i].k != "落" or table.starts[i] < 0.01:
			continue
		view.seek_seconds(table.starts[i]-0.001)
		impacts.clear()
		hits.clear()
		view.step()
		assert(hits == [i] and impacts == [i])
		view.step(-1)
		view.seek(0)
		assert(hits == [i] and impacts == [i])
		return
	assert(false,"没找到可逐步的落块")
