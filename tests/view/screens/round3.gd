extends "res://tests/view/screens/smoke.gd"
## 第三轮试玩（14-playtest3.md 第二节）界面那几条。每条一个函数，号对号。
const Shelf := preload("res://src/view/screens/shelf.gd")
var sent: Array[Dictionary] = []
var failed := 0
var done: Array[String] = []

func run() -> void:
	for name: String in ["t3"]:
		var before := failed
		await call(name)
		done.append(name+("" if failed == before else "✗"))
	print("ROUND3 ",done)
	print("ROUND3 PASS" if failed == 0 and done.size() > 0 else "ROUND3 FAIL %d" % failed)
	quit(1 if failed else 0)

func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		print("  没过：",what)

func open(sample: Variant, big: bool = false) -> Screen:
	var view: Dictionary = Samples.data(sample) if sample is String else sample
	view["settings"] = {"large":big}
	var page: Screen = load("res://src/view/screens/"+view.phase+".tscn").instantiate()
	root.add_child(page)
	page.motion = 0
	sent.clear()
	page.acted.connect(func(a: Dictionary) -> void: sent.append(a))
	page.show_view(view)
	await process_frame
	await process_frame
	return page

func redraw(page: Screen) -> void:
	page.queue_redraw()
	await process_frame
	await process_frame

## 3：傍晚前对面的架子按真格子画、标格号，和我的架子上下对齐；指到一件，正对面那件一起框出来。
func t3() -> void:
	var page := await open("rack")
	var rack: Variant = page.get("rack")
	var foe: Array = page.body.foe.shelf
	for i: int in foe.size():
		var z: Dictionary = page.zone("foe%d" % i)
		var x: float = Shelf.FIRST+(int(foe[i].cell)-1)*rack.pitch
		check(not z.is_empty() and absf(z.rect.position.x-x) < 3 and absf(z.rect.size.x-int(foe[i].cells)*rack.pitch) < 3,
			"对面第 %d 件没落在第 %d 格正上方 %s 应 x=%.0f" % [i,int(foe[i].cell),z.get("rect"),x])
	for c: Dictionary in page.view.shelf.items:
		var z: Dictionary = page.zone("own%d" % int(c.uid))
		var x: float = Shelf.FIRST+(int(c.cell)-1)*rack.pitch
		check(not z.is_empty() and absf(z.rect.position.x-x) < 3,"我的 %s 和对面不在同一套格子上" % c.name)
	var numbers := page.audit.filter(func(e: Dictionary) -> bool: return e.rect.position.y < 760 and str(e.text) in ["6","7"])
	check(numbers.size() >= 2,"对面空着的第 6、7 格没标格号")
	# 指到我的第 1 格滚蛋，框出对面第 1 格的大木盆；指到大木盆（三格，开口在中间第 2 格），框出我第 2 格的钟。
	page.point_at(page.zone("own1").rect.get_center())
	await redraw(page)
	check(page.get("opposed") == ["foe0"],"指到滚蛋没框出正对面的大木盆 %s" % [page.get("opposed")])
	page.point_at(page.zone("foe0").rect.get_center())
	await redraw(page)
	var clock: int = 0
	for c: Dictionary in page.view.shelf.items:
		if int(c.cell) == 2:
			clock = int(c.uid)
	check(page.get("opposed") == ["own%d" % clock],"指到大木盆没框出正对面的钟 %s" % [page.get("opposed")])
	page.free()
