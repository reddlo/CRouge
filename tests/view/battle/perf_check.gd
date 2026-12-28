extends SceneTree
## 第八晚的脚本用时不能比别的晚重太多（性能 12-28：满板时块的外线每帧重新扩边、三角化，第八晚一帧二十毫秒）。
## 两场轮流放（第五晚当「别的晚」，第八晚），各放一段 1 倍速，每帧把脚本里画和算的各段（FrameCost）加起来，
## 三轮各取中位数，再取三轮的中间那个比。阈值 3 倍：改前是 1.4 倍（第五晚本身也慢），改后约 2 倍；
## 机器忙会把两场一起拖慢，比值不跟着跳。另查一样：同一段再放一遍，块的外线一个都不再重算。
const View := preload("res://src/view/battle/battle_view.gd")
const Fixtures := preload("res://tests/view/battle/fixtures.gd")
const Blocks := preload("res://src/view/battle/block_print.gd")
const FRAMES := 360
const ROUNDS := 3
const RATIO_MAX := 3.0
const TOP := ["战斗逐帧","战斗底层","战斗水桶","战斗特效","战斗压牌","战斗分量签","战斗条栏","物品底","物品细节"]

var view := View.new()
var bad := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.add_child(view)
	await process_frame
	FrameCost.enabled = true
	var ratios: Array[float] = []
	for r: int in ROUNDS:
		var other := await _median("day5-0")
		var eighth := await _median("day8-0")
		ratios.append(eighth/maxf(other,0.001))
		print("PERF round %d 第五晚 %.2f ms 第八晚 %.2f ms 比 %.2f" % [r,other,eighth,ratios[-1]])
	ratios.sort()
	var ratio: float = ratios[ratios.size()/2]
	if ratio > RATIO_MAX:
		bad += 1
		print("没过：第八晚每帧脚本用时是第五晚的 %.2f 倍（上限 %.1f）" % [ratio,RATIO_MAX])
	await _reuse("day8-0")
	FrameCost.enabled = false
	print("PERF_PASS ratio=%.2f" % ratio if bad == 0 else "PERF_FAIL %d" % bad)
	quit(1 if bad else 0)

func _load(label: String) -> void:
	var rec: Dictionary = Fixtures.battle(label)
	rec.opts.autoplay = false
	view.setup(rec.me,rec.foe,rec.log,rec.get("cards",Fixtures.items()),rec.opts)
	view.set_speed(1)
	view.playing = true
	view.set_process(false)

## 从第 8 秒起放一段，每帧脚本用时（毫秒）的中位数。
func _median(label: String) -> float:
	_load(label)
	view.seek_seconds(minf(8.0,view.replay.score.duration*0.3))
	view.set_process(false)   # 跳转会把视图自己的逐帧打开；这里只由下面手动推
	await process_frame
	FrameCost.take()
	var per := PackedFloat64Array()
	for i: int in FRAMES:
		view._process(1.0/60)
		await process_frame
		var parts := FrameCost.take()
		var sum := 0.0
		for k: String in TOP:
			sum += float(parts.get(k,0.0))
		per.append(sum)
	per.sort()
	return per[per.size()/2]

## 同一段再放一遍：块的外线已经算过，不该再多出新的（按同一串时刻跳着画）。
func _reuse(label: String) -> void:
	_load(label)
	view.pause()   # 停着跳：不让视图自己按真时间往前走
	Blocks._rings.clear()   # 前面几轮攒的满了会整个清掉，这里从空的起量
	var start := minf(8.0,view.replay.score.duration*0.3)
	for pass_i: int in 2:
		var before: int = Blocks._rings.size()
		for i: int in 120:
			view.seek_seconds(start+i/60.0)
			await process_frame
		if pass_i == 1 and Blocks._rings.size() != before:
			bad += 1
			print("没过：同一段放第二遍，块的外线又重算了 %d 个" % (Blocks._rings.size()-before))
