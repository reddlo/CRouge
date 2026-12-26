extends SceneTree
## 14 第 18 条：战后「落下」用 LogRead.falls：自己落的记 n，糊掉下来的另记一笔，写「另有糊掉下来 6」。
const After := preload("res://src/view/battle/after_view.gd")
const F := preload("res://tests/view/battle/fixtures.gd")
const Cut := preload("res://src/view/common/cut_theme.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var bad := PackedStringArray()
	var b := F.extra()
	b.log.resize(2)
	F._add(b.log,10,"落","0:8","0/3/圆",230,{},230)
	F._add(b.log,20,"落","0:8","0/3/圆",6,{"how":"糊掉下来"},236)
	F._add(b.log,30,"落","1:3","1/1/方",50,{},186)
	F._add(b.log,400,"完","板","",0,{"why":"雨停"})
	var page := After.new()
	root.add_child(page)
	Cut.track(page)
	if not page.setup(b.me,b.foe,b.log,F.items(),{"winner":0},b.opts):
		bad.append("战后页打不开")
	else:
		var row: Dictionary = page.analysis.stats.get("0:8",{})
		if int(row.get("n",-1)) != 230 or int(row.get("goo",-1)) != 6:
			bad.append("落下没分开记 %s" % [row])
		page.queue_redraw()
		await process_frame
		await process_frame
		var texts := ""
		for e: Dictionary in Cut.tracked(page):
			texts += str(e.text)+"|"
		if not texts.contains("230|") or not texts.contains("另有糊掉下来 6"):
			bad.append("表里没写「230，另有糊掉下来 6」：%s" % texts.left(300))
		if int(page.analysis.stats.get("1:3",{}).get("goo",-1)) != 0:
			bad.append("没糊的那件也记了糊掉下来")
	page.free()
	for line: String in bad:
		printerr(line)
	print("FALLS_PASS" if bad.is_empty() else "FALLS_FAIL")
	quit(0 if bad.is_empty() else 1)
