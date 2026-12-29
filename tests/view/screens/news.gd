extends "res://tests/view/screens/smoke.gd"
## top.news：切到新画面后逐条摆，点一下、空格、回车都能翻；全看完才发 news_read；
## 暂停回来接着上次那条；同一批话不重放第二遍。交托付：reply、reply_more、gain 逐条点完才「走了」。
## 1280×720 普通和大字号都不出框。

var sent: Array[Dictionary] = []

func run() -> void:
	var bad: int = 0
	for big: bool in [false,true]:
		bad += await _news("map",big)
		bad += await _news("night",big)
		bad += await _deliver(big)
		bad += await now_inline(big)
	bad += await leftovers()
	print("NEWS PASS" if not bad else "NEWS FAIL %d" % bad)
	quit(1 if bad else 0)

func _page(phase: String, big: bool) -> Screen:
	var page: Screen = load("res://src/view/screens/"+phase+".tscn").instantiate()
	root.add_child(page)
	page.motion = 0
	page.large = big
	page.acted.connect(func(a: Dictionary) -> void: sent.append(a))
	return page

func _draw_once(page: Screen) -> void:
	page.queue_redraw()
	await process_frame
	await process_frame

func _overflow(page: Screen, what: String) -> int:
	var bad := 0
	for entry: Dictionary in page.audit:
		var used: Rect2 = entry.rect
		if used.size.x > entry.box.size.x+2 or used.position.y < -2 or used.end.y > 1082:
			print(what," 出框 ",entry.text," ",used," 框 ",entry.box)
			bad += 1
	return bad

func _texts(page: Screen) -> String:
	var out := ""
	for entry: Dictionary in page.audit:
		out += str(entry.text)
	return out.replace(" ","")

func _news(base: String, big: bool) -> int:
	var bad := 0
	var view: Dictionary = Samples.data("news-"+base)
	view.settings = {"large":big}
	var page := _page(view.phase,big)
	sent.clear()
	page.show_view(view)
	await _draw_once(page)
	var n: int = Samples.NEWS.size()
	for i: int in n:
		if page.overlay != "news" or page.news_index != i:
			print(base," 第 %d 条没摆出来 overlay=%s index=%d" % [i+1,page.overlay,page.news_index])
			return bad+1
		var want: String = str(Samples.NEWS[i].text).replace(" ","")
		if not _texts(page).contains(want.left(12)):
			print(base," 第 %d 条字没画出来" % (i+1))
			bad += 1
		bad += _overflow(page,"%s %s 第 %d 条" % [base,"大字" if big else "",i+1])
		if i == 0:
			# 暂停回来：不丢、不从头、不发 news_read
			page.back()
			page.show_view(view)
			await _draw_once(page)
			if page.overlay != "news" or page.news_index != 0 or sent.any(func(a: Dictionary) -> bool: return a.do == "news_read"):
				print(base," 暂停回来丢了")
				bad += 1
		page.key([KEY_SPACE,KEY_ENTER,KEY_KP_ENTER][i%3] if i < n-1 else KEY_ENTER)
		await _draw_once(page)
		if i == 0:
			page.show_view(view)
			await _draw_once(page)
			if page.news_index != 1:
				print(base," 同一批话又从头摆")
				bad += 1
	var reads := sent.filter(func(a: Dictionary) -> bool: return a.do == "news_read").size()
	if reads != 1:
		print(base," news_read 发了 %d 次" % reads)
		bad += 1
	var quiet: Dictionary = Samples.data(base)
	page.show_view(quiet)
	if page.overlay == "news":
		print(base," 没有话还弹")
		bad += 1
	page.free()
	return bad

func _deliver(big: bool) -> int:
	var bad := 0
	var view: Dictionary = Samples.data("event-deliver")
	var page := _page("event",big)
	sent.clear()
	page.show_view(view)
	await _draw_once(page)
	var expect: Array[String] = [str(view.body.reply.text),str(view.body.reply_more[0].text),str(view.body.reply_more[1].aside),str(view.body.gain)]
	for i: int in expect.size():
		if not _texts(page).contains(expect[i].replace(" ","").left(10)):
			print("交托付 第 %d 条没画出来" % (i+1))
			bad += 1
		bad += _overflow(page,"交托付 第 %d 条" % (i+1))
		if i < expect.size()-1:
			if not sent.is_empty():
				print("交托付 没看完就走了")
				bad += 1
			page.key(KEY_ENTER)
			await _draw_once(page)
	page.key(KEY_ENTER)
	await _draw_once(page)
	if sent.size() != 1 or sent[0].do != "next":
		print("交托付 看完没走 ",sent)
		bad += 1
	page.free()
	return bad

## kind=now 的当场得失写在本页回话下面，不进弹层；kind=later 的照旧弹层。
func now_inline(big: bool) -> int:
	var page := _page("event",big)
	page.show_view(Samples.data("event-now"))
	await _draw_once(page)
	var bad := 0
	if page.news.size() != 1 or page.news_now != ["Salt Jar, level 1, tonight only"]:
		print("当场得失没分出来 ",page.news," ",page.news_now)
		bad += 1
	page.news_index = 0
	page.open_panel("")
	await _draw_once(page)
	if not _texts(page).contains("SaltJar,level1"):
		print("当场得失没写在回话下面")
		bad += 1
	bad += _overflow(page,"当场得失")
	page.free()
	return bad

## 骨架留给界面的三处：价签划掉原价、白送的重看能点、折价说明、结局页从背囊挑或只能回去。
func leftovers() -> int:
	var bad := 0
	var shop := _page("shop",false)
	var sale: Dictionary = Samples.data("shop-sale")
	var listed: String = str(int(sale.body.goods[0].list_price))   # 按样例里当时那件货的标价查
	shop.show_view(sale)
	await _draw_once(shop)
	var reroll: Dictionary = shop.zone("reroll")
	if reroll.is_empty() or reroll.why != "":
		print("白送的重看点不了 ",reroll)
		bad += 1
	if not _texts(shop).contains(listed):
		print("原价没画")
		bad += 1
	shop.free()
	var end := _page("end",false)
	end.show_view(Samples.data("end-bag"))
	await _draw_once(end)
	if end.zone("swallow0").is_empty() or end.cards.is_empty() or not end.cards[0].has("lines"):
		print("架上空时没从背囊挑")
		bad += 1
	end.show_view(Samples.data("end-next"))
	await _draw_once(end)
	if not end.zone("swallow0").is_empty() or end.zone("next").is_empty():
		print("只能 next 时走不下去")
		bad += 1
	end.free()
	return bad
