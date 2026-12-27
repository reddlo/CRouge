extends SceneTree
## 事件选项小字（统筹 12-27）：全部场面、能开的每一天、三种摆法开出来的每个选项和它真出的小字，
## 普通和大字号都摆一遍：字不出自己的框、不出屏、不同的框不相压（选项文字、小字、居民名牌、左边的话）。
## 要全局类表，只在 check.py --live 导入过的副本里跑。
const Census := preload("res://src/run/choice_census.gd")

var bad: Array[String] = []
var counts := {"scenes":0,"views":0,"choices":0,"marks":0,"draws":0}

func _initialize() -> void:
	_run.call_deferred()

func _fail(where: String, why: String) -> void:
	if bad.size() < 40:
		bad.append(where+" "+why)
	elif bad.size() == 40:
		bad.append("……")

func _run() -> void:
	root.size = Vector2i(1280,720)
	root.content_scale_size = Vector2i(1920,1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	var views: Array[Dictionary] = []
	var seen := {}
	for sc: Dictionary in RunData.get_all()["scenes"]:
		if str(sc.id).begins_with("ending_"):
			continue
		counts.scenes += 1
		for day: int in Census.days_of(sc):
			for how: String in ["随手一","随手二","按需"]:
				var s: Dictionary = Census._open(sc,day,how)
				if s.is_empty():
					continue
				var v: Dictionary = RunFlow.view(s)
				if str(v.get("phase","")) != "event" or v.body.get("choices",[]).is_empty():
					continue
				var key := str(v.body.choices)+str(v.body.get("who",""))
				if seen.has(key):
					continue
				seen[key] = true
				v["_where"] = "%s（第 %d 天，%s）" % [sc.id,day,how]
				views.append(v)
	for v: Dictionary in views:
		counts.views += 1
		for c: Dictionary in v.body.choices:
			counts.choices += 1
			counts.marks += c.get("marks",[]).size()
	for big: bool in [false,true]:
		var page: Control = load("res://src/view/screens/event.tscn").instantiate()
		root.add_child(page)
		page.motion = 0
		for v: Dictionary in views:
			var view: Dictionary = v.duplicate(true)
			view["settings"] = {"large":big}
			page.show_view(view)
			page.set("spoken",view.body.get("lines",[]).size())   # 直接到选的时候
			page.queue_redraw()
			await process_frame
			counts.draws += 1
			_check(page,str(v._where)+(" 大字号" if big else ""))
		page.free()
	print("场面 %d，开出来 %d 页，选项 %d 个，小字 %d 条，画了 %d 次" % [counts.scenes,counts.views,counts.choices,counts.marks,counts.draws])
	if bad.is_empty():
		print("CHOICE_MARKS_PASS")
	else:
		for line: String in bad:
			printerr(line)
		print("CHOICE_MARKS_FAIL")
	quit(0 if bad.is_empty() else 1)

func _check(page: Control, where: String) -> void:
	if page.zone("answer0").is_empty():
		_fail(where,"没摆出选项")
		return
	var rows: Array = page.audit.filter(func(e: Dictionary) -> bool: return e.rect.end.y >= 560)
	for e: Dictionary in rows:
		var used: Rect2 = e.rect
		if not e.box.grow(2).encloses(used) or used.end.x > 1922 or used.end.y > 1082:
			_fail(where,"出框 %s %s 框 %s" % [e.text,used,e.box])
	for a: int in rows.size():
		for b: int in a:
			if rows[a].box != rows[b].box and rows[a].rect.grow(-1).intersects(rows[b].rect.grow(-1)):
				_fail(where,"压字 %s / %s" % [rows[a].text,rows[b].text])
