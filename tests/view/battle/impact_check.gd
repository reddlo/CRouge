extends SceneTree
## 声音只接 event_hit 一次。impact_frame 的序号必须正好是触板、舀水或开始洒水的那一行。
const View := preload("res://src/view/battle/battle_view.gd")
const Samples := preload("res://tests/view/battle/fixtures.gd")
var view := View.new()
var hits: Array[int] = []
var impacts: Array[int] = []
var count := 0
var routes := 0
var previews := 0
var kinds := {}

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.add_child(view)
	view.event_hit.connect(func(e: Dictionary) -> void: hits.append(int(e.i)))
	view.impact_frame.connect(_impact)
	var cards := Samples.items()
	var cases := 0
	# 样本由模拟台重出，哪几种出现随数值变；日志里有的每一种都要演到，至少五种。
	var logged := {}
	for file: String in DirAccess.get_files_at(Samples.FOLDER):
		if not file.ends_with(".json"):
			continue
		var b := Samples.battle(file.get_basename())
		for e: Dictionary in b.log:
			if e.k in View.IMPACTS:
				logged[e.k] = true
		assert(view.setup(b.me,b.foe,b.log,cards,b.opts))
		view.set_process(false)
		_through(b.log)
		_step()
		_routes()
		cases += 1
		await process_frame
	assert(cases == 14 and kinds.size() == logged.size() and logged.size() >= 5,str(kinds)+" 日志里有 "+str(logged.keys()))
	assert(routes > 0 and previews > 0)
	print("TRACE_PASS ",routes," 次物品落块，",previews," 次预告")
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

func _routes() -> void:
	var f := view.frame
	var table := view.replay.score
	for i: int in table.steps:
		var e: Dictionary = table.events[i]
		if e.s not in f.items:
			continue
		if e.k in ["响","应"]:
			view.seek_seconds(lerpf(table.starts[i],table.ends[i],0.68))
			if f.action.get("k","") == "落":
				assert(f.has_path() and f.action.c == e.i and f.action.s == e.s)
				_one(e.s)
				previews += 1
		if e.k != "落" or e.o[4] == "气":
			continue
		view.seek_seconds(table.hits[i]-0.0001)
		_one(e.s)
		assert(f.has_path() and f.action.i==i)
		var path := f.drop_path(e)
		var foot := (path[-1]-f.center).rotated(-f.angle)
		assert(is_equal_approx(path[1].x,path[2].x))
		assert(absf(foot.x-f.segment(e.o))<f.SEG*0.5)
		view.seek_event(i)
		_one(e.s)
		assert(is_equal_approx(foot.x,f.piles[e.o].get_center().x))
		routes += 1

func _one(source: String) -> void:
	assert(view.frame.focus==source)
	for ref: String in view.frame.items:
		assert((view.frame.items[ref].emphasis>0) == (ref==source))
