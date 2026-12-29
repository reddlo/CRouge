extends "res://tests/view/screens/smoke.gd"
## 真局：第一天进「凑数」选「接住浅浅递来的」。当场得到的写在回话下面，不先弹一层；
## 回话点完才走。要全局类表，只在 check.py --live 的副本里跑。
func run() -> void:
	var bad := 0
	var hits := 0
	for seed_value: int in range(1,60):
		var state: Dictionary = RunFlow.new_run(seed_value,"plain",0,{})
		var v: Dictionary = RunFlow.view(state)
		var go := -1
		for o: Dictionary in v.body.get("options",[]):
			if o.kind == "事" and str(o.get("name","")) == "Filling In":
				go = int(o.i)
		if go < 0:
			continue
		state = RunFlow.act(state,{"do":"go","i":go}).state
		v = RunFlow.view(state)
		var pick := -1
		for c: Dictionary in v.body.get("choices",[]):
			if str(c.text).contains("Take Drip"):
				pick = int(c.i)
		if pick < 0:
			continue
		var r: Dictionary = RunFlow.act(state,{"do":"choose","i":pick})
		v = RunFlow.view(r.state)
		var page: Screen = load("res://src/view/screens/event.tscn").instantiate()
		root.add_child(page)
		page.motion = 0
		page.show_view(v)
		await process_frame
		await process_frame
		print("原始 ",v.top.get("news",[]))
		print("种子 %d：当场 %s，弹层 %s，回话 %d 句" % [seed_value,page.news_now,page.news.map(func(n: Dictionary) -> String: return n.text),page.replies().size()])
		if page.overlay == "news" or page.news_now.is_empty():
			print("  当场得失还在弹层里，或没给出来")
			bad += 1
		for i: int in page.replies().size():
			if i == page.replies().size()-1:
				var drawn := ""
				for e: Dictionary in page.audit:
					drawn += str(e.text)
				if not drawn.contains(page.news_now[0].left(4)) if not page.news_now.is_empty() else true:
					print("  最后一句回话下面没写当场得失")
					bad += 1
			page.key(KEY_ENTER)
			await process_frame
			await process_frame
		page.free()
		hits += 1
		if hits >= 2:
			break
	if hits == 0:
		bad += 1
		print("59 个种子第一天都没有凑数")
	print("NEWS_REAL PASS" if not bad else "NEWS_REAL FAIL %d" % bad)
	quit(1 if bad else 0)
