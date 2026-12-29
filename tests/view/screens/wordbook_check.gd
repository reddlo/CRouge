extends "res://tests/view/screens/smoke.gd"
## 名词解释：暂停单和「图鉴」都进得去；terms.json 每个词都翻得到（一栏大字，跟着选中的词翻）；
## 字不出框、行不相压；滚轮、PageUp/PageDown、方向键都能换词；Esc 回到原来那页。
var sent: Array[Dictionary] = []

func run() -> void:
	var bad := _check_wrap()
	for big: bool in [false,true]:
		bad += await _check("pause","terms",big)
		bad += await _check("seen","tab3",big)
	print("WORDBOOK PASS" if not bad else "WORDBOOK FAIL %d" % bad)
	quit(1 if bad else 0)

## 留够一组词的宽度。前一行即使能多放一个数字，也不该把单位推到下一行。
func _check_wrap() -> int:
	var bad := 0
	for face: Font in [Cut.body(),Cut.title()]:
		for point: int in [24,30]:
			for group: String in ["3 buckets","+40 weight","1.5 seconds","58% power"]:
				var width := face.get_string_size(group,HORIZONTAL_ALIGNMENT_LEFT,-1,point).x
				var actual := Cut.wrap(face,"Add "+group+"\n\nDeliveries",point,width)
				if actual != PackedStringArray(["Add",group,"","Deliveries"]):
					print("换行拆词或丢空行 ",group," ",actual)
					bad += 1
	return bad

func _check(sample: String, entry: String, big: bool) -> int:
	var bad := 0
	var view: Dictionary = Samples.data(sample)
	view["settings"] = {"large":big}
	var page: Screen = load("res://src/view/screens/"+view.phase+".tscn").instantiate()
	root.add_child(page)
	page.motion = 0
	page.acted.connect(func(a: Dictionary) -> void: sent.append(a))
	sent.clear()
	page.show_view(view)
	await process_frame
	page.trigger(entry)
	await process_frame
	await process_frame
	if page.overlay != "terms":
		print(sample," 进不了名词解释")
		page.free()
		return 1
	var terms: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/terms.json")).terms
	var book: Variant = page.get("book")
	var seen := {}
	for i: int in terms.size()+1:
		page.queue_redraw()
		await process_frame
		seen[book.current] = true
		if page.zone("word_"+str(book.current)).is_empty():
			print(sample," 选中的词不在这一屏 ",book.current)
			bad += 1
		var rows: Array = page.audit.filter(func(e: Dictionary) -> bool: return e.box.position.y >= 110)
		for e: Dictionary in rows:
			if e.rect.end.x > e.box.end.x+2 or e.rect.end.y > 1082:
				print(sample," 出框 ",e.text)
				bad += 1
		for a: int in rows.size():
			for b: int in a:
				if rows[a].box != rows[b].box and rows[a].rect.grow(-1).intersects(rows[b].rect.grow(-1)):
					print(sample," 压字 ",rows[a].text," / ",rows[b].text)
					bad += 1
		page.key(KEY_DOWN)   # 17：上下键一条一条走，PageDown 改成翻一页
	for key: String in terms:
		if not seen.has(key):
			print(sample," 翻不到 ",key)
			bad += 1
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	var before: String = book.current
	page._gui_input(wheel)
	await process_frame
	if book.current == before:
		print(sample," 滚轮换不了词")
		bad += 1
	page.key(KEY_ESCAPE)
	await process_frame
	if page.overlay != "" or not sent.is_empty():
		print(sample," Esc 没回到原来那页 ",page.overlay," ",sent)
		bad += 1
	bad += Cut.check_english(sample)
	page.free()
	return bad
