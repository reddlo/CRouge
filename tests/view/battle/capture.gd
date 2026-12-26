extends SceneTree
## 由 isolated_desktop.py 启动。只按日志索引取样，不发送系统输入。

const View := preload("res://src/view/battle/battle_view.gd")
const After := preload("res://src/view/battle/after_view.gd")
const Gallery := preload("res://tests/view/battle/gallery.gd")
const Linked := preload("res://tests/view/battle/integration.gd")
const Cut := preload("res://src/view/common/cut_theme.gd")
const Fixtures := preload("res://tests/view/battle/fixtures.gd")
var view := View.new()
var cards := Fixtures.items()
var out: String
var rec: Dictionary

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	Cut.text_scale = 1.25 if args[2] == "large" else 1.0
	Cut.motion = 0 if args[3] == "still" else 2
	root.add_child(view)
	await process_frame
	match args[1]:
		"key": await _key()
		"after": await _after()
		"flip": await _flip()
		"common": await _common()
		"profile": await _profile()
		"events": await _events()
		"sweep": await _sweep()
		_: push_error("未知截图组 " + args[1])
	print("CAPTURE_PASS")
	quit()

func _common() -> void:
	view.hide()
	var page := Gallery.new()
	root.add_child(page)
	page.setup()
	await _take("01-shelf")
	page.card._term("裂")
	await _take("02-word")
	page.guide()
	await _take("02b-place")
	page.blocks()
	await _take("03-blocks")
	page.free()
	view.show()
	_start("day3-1")
	view.seek_event(105)
	view.pause()
	for ref: String in view.replay.cards:
		if view.replay.cards[ref].name == "没底的缸":
			view._show_item(ref)
	await _take("04-live")
	view._tip.hide()
	view.frame.hover = view.frame.piles.keys()[0]
	view._redraw()
	await _take("05-mass")

func _start(label: String) -> void:
	rec = Fixtures.extra() if label == "extra" else Fixtures.battle(label)
	rec.opts.autoplay = false
	view.setup(rec.me,rec.foe,rec.log,cards,rec.opts)
	view.playing = true
	view.set_process(false)

func _take(key: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	var err := picture.save_png(out.path_join(key+".png"))
	if err != OK:
		push_error("写图失败 %s %d" % [key,err])
	print(key, " ",picture.get_size(), " t=",snappedf(view.frame.tick,0.1)," event=",view.frame.index)
	if view.frame.kind == "响":
		var active: Control = view.frame.items[view.frame.event.s]
		print("焦点 ",active.emphasis," 尺寸 ",active.size," 版面 ",active._box)

func _at(key: String, tick: int, kind: String, phase: float = 0.5, nth: int = 0) -> void:
	for e: Dictionary in rec.log:
		if int(e.t) < tick or e.k != kind:
			continue
		if nth > 0:
			nth -= 1
			continue
		var i := int(e.i)
		var table := view.replay.score
		view.seek_seconds(lerpf(table.starts[i],table.ends[i],phase))
		await _take(key)
		return
	push_error("%s 没找到第 %d 拍以后的%s" % [key,tick,kind])

func _key() -> void:
	_start("day3-1")
	await _at("01-ring",80,"响")
	await _at("02-fall",83,"落",0.38)
	await _at("03-count",182,"声",0.52)
	await _at("04-spill",186,"离",0.50)
	view.seek_seconds(view.replay.score.duration)
	await _take("05-full")
	_start("strong8")
	view.frame.alt = true
	await _at("06-packed",244,"响",0.53)
	view.frame.alt = false
	_start("day8-1")
	await _at("07-late",145,"灌",0.62)
	_start("nails")
	await _at("08-nails",1,"崩",0.48)

func _after() -> void:
	var page := After.new()
	root.add_child(page)
	for label: String in ["day3-1","strong8","day8-1"]:
		_start(label)
		view.hide()
		page.setup(rec.me,rec.foe,rec.log,cards,rec.result,rec.opts)
		if label == "strong8":
			page._press(page.TABS[1].get_center())
			page._hover_at(page.section.slices.back().box.get_center())
		await _take(label)
	page.jump_to(page.section.slices.back().layer.i)
	await _take("preview")
	var b := Linked.first_night()
	page.setup(b.me,b.foe,b.log,b.cards,b.result,b.opts)
	await _take("first-night")

func _flip() -> void:
	_start("day5-0")
	for row: Array in [[116,0.42],[126,0.49],[127,0.20],[127,0.50],[127,0.85],[128,0.44],
			[129,0.60],[130,0.24],[138,0.58],[146,0.49],[152,0.45],[153,0.92]]:
		var i := int(row[0])
		var s := view.replay.score
		view.seek_seconds(lerpf(s.starts[i],s.ends[i],row[1]))
		await _take("%03d-%02d" % [i,roundi(row[1]*100)])

func _events() -> void:
	var rows := {"day1-0":[15,18,24,30,32,35,40],"day1-1":[30,32,43,45,52,58,91,105],
		"day2-0":[39,45,46,55],"day2-1":[26,45],"day3-0":[48,88,123],"day3-1":[50,51,58,88],
		"day5-0":[39],"day5-1":[89,99,154],"nails":[74,82],"strong3":[89],"strong5":[273],
		"extra":[3,4,5,8]}
	var n := 0
	for label: String in rows:
		_start(label)
		var table := view.replay.score
		for i: int in rows[label]:
			var e: Dictionary = rec.log[i]
			var phase := 0.86 if e.k == "口" else 0.56
			view.seek_seconds(lerpf(table.starts[i],table.ends[i],phase))
			await _take("%02d-%s-%03d" % [n,label,i])
			n += 1

func _sweep() -> void:
	var drawn := 0
	var cases := ["extra"]
	for path: String in DirAccess.get_files_at(Fixtures.FOLDER):
		if path.ends_with(".json"):
			cases.append(path.get_basename())
	for label: String in cases:
		_start(label)
		var table := view.replay.score
		for i: int in table.steps:
			var e: Dictionary = table.events[i]
			for u: float in [0.0,0.5,0.93]:
				view.frame.alt = u == 0.93
				view.seek_seconds(lerpf(table.starts[i],table.ends[i],u))
				await process_frame
				drawn += 1
			if e.k == "落":
				view.seek_event(i)
				await process_frame
				drawn += 1
	print("SWEEP_PASS ", drawn, " 帧")

func _profile() -> void:
	_start("strong8")
	var total := view.replay.score.duration
	for i: int in 90:
		view.seek_seconds(total*i/90.0)
		await process_frame
	await _measure(980,false)
	await _measure(420,true)

func _measure(count: int, random_seek: bool) -> void:
	var stats := PackedFloat64Array()
	var logic := PackedFloat64Array()
	var last := Time.get_ticks_usec()
	for i: int in count:
		var start := Time.get_ticks_usec()
		var at := fposmod(i*0.38619,1.0) if random_seek else i / float(count - 1)
		view.seek_seconds(view.replay.score.duration * at)
		var finish := Time.get_ticks_usec()
		await process_frame
		var now := Time.get_ticks_usec()
		stats.append((now-last)*0.001)
		logic.append((finish-start)*0.001)
		last = now
	stats.sort()
	logic.sort()
	print("PROFILE ", "seek" if random_seek else "play", " frames=", stats.size(),
		" frame_ms=",_quantiles(stats)," sample_ms=",_quantiles(logic))

func _quantiles(sorted: PackedFloat64Array) -> String:
	var n := sorted.size()-1
	return "p50 %.3f p95 %.3f p99 %.3f max %.3f" % [sorted[roundi(n*0.50)],
		sorted[roundi(n*0.95)],sorted[roundi(n*0.99)],sorted[-1]]
