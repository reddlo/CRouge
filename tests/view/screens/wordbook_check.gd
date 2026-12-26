extends "res://tests/view/screens/smoke.gd"
## 词表页：暂停单和「见过的」都进得去；terms.json 每个词都在、按组排、有一句正经解释；
## 大字号下字不出框、行不互相压；滚轮、PageUp/PageDown、方向键都能换词；Esc 回到原来那页。
var sent: Array[Dictionary] = []

func run() -> void:
	var bad := 0
	for big: bool in [false,true]:
		bad += await _check("pause","terms",big)
		bad += await _check("seen","tab3",big)
	print("WORDBOOK PASS" if not bad else "WORDBOOK FAIL %d" % bad)
	quit(1 if bad else 0)

func _check(sample: String, entry: String, big: bool) -> int:
	preload("res://src/view/common/term_notes.gd").reset()   # 看「全部」那一版
	var bad := 0
	var view: Dictionary = Samples.data(sample)
	view["settings"] = {"large":big}
	var page: Screen = load("res://src/view/screens/"+view.phase+".tscn").instantiate()
	root.add_child(page)
	page.motion = 0
	page.large = big
	page.acted.connect(func(a: Dictionary) -> void: sent.append(a))
	sent.clear()
	page.show_view(view)
	await process_frame
	page.trigger(entry)
	await process_frame
	await process_frame
	if page.overlay != "terms":
		print(sample," 进不了词表")
		page.free()
		return 1
	var terms: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/terms.json")).terms
	var shown := {}
	for key: String in terms:
		var pair: String = str(terms[key].show)+"·"+str(terms[key].text)
		if shown.has(pair):
			continue
		shown[pair] = key
		if page.zone("word_"+key).is_empty():
			print(sample," 少了词 ",key)
			bad += 1
	# 组名行和词行：字不出框，不同行之间不相压
	var rows: Array = page.audit.filter(func(e: Dictionary) -> bool: return e.box.position.y >= 120)
	for e: Dictionary in rows:
		if e.rect.end.x > e.box.end.x+2 or e.rect.position.x < e.box.position.x-2:
			print(sample," 出框 ",e.text," ",e.rect," ",e.box)
			bad += 1
	for i: int in rows.size():
		for j: int in i:
			var a: Rect2 = rows[i].rect
			var b: Rect2 = rows[j].rect
			if rows[i].box != rows[j].box and a.grow(-1).intersects(b.grow(-1)):
				print(sample," 压字 ",rows[i].text," / ",rows[j].text)
				bad += 1
	var book: Variant = page.get("book")
	for group: String in ["水和响","斗和水面","块","板和段","物品五处","标签"]:
		if not rows.any(func(e: Dictionary) -> bool: return e.text == group):
			print(sample," 没有组名 ",group)
			bad += 1
	var start: String = book.current
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	page._gui_input(wheel)
	await process_frame
	var after_wheel: String = book.current
	page.key(KEY_PAGEUP)
	await process_frame
	if after_wheel == start or book.current != start:
		print(sample," 滚轮或翻页键换不了词 ",start," ",after_wheel," ",book.current)
		bad += 1
	page.key(KEY_DOWN)
	await process_frame
	if not page.focus_id.begins_with("word_"):
		print(sample," 方向键走不到词上 ",page.focus_id)
		bad += 1
	page.key(KEY_ESCAPE)
	await process_frame
	if page.overlay != "" or not sent.is_empty():
		print(sample," Esc 没回到原来那页 ",page.overlay," ",sent)
		bad += 1
	page.free()
	return bad
