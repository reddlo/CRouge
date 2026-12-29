extends "res://tests/view/screens/round3.gd"
## 第七轮陌生玩家（day8 包）白天界面那几条：背包上面的「配件 N」、买完配件的下一步、对方木板那一栏。

const UI := preload("res://src/view/screens/ui_kit.gd")

func run() -> void:
	for name: String in ["s1","s2","s3","b1","b1_switch","b2","b3","b3_foot","b4"]:
		var before := failed
		await call(name)
		done.append(name+("" if failed == before else "✗"))
	print("PT7 ",done)
	print("PT7 PASS" if failed == 0 else "PT7 FAIL %d" % failed)
	quit(1 if failed else 0)

## 二（0281–0283）：「配件 N」不压在背包提手上（提手是背包图上沿露出来的那一截），两种字号都看。
func s1() -> void:
	var art: Rect2 = UI.rect("bag-base")
	var tex: Texture2D = UI.tex("bag-base")
	check(tex != null,"背包图读不到")
	if tex == null:
		return
	var img: Image = tex.get_image()
	if img.is_compressed():
		img.decompress()
	var body_top := 836.0   # 背包上沿在 837；上面那一截是提手和铆钉
	for big: bool in [false,true]:
		var page: Screen = await open("spares-tag",big)
		var z: Dictionary = page.zone("spares")
		check(not z.is_empty(),"有没装的配件却没有「配件」标签（大字号 %s）" % big)
		if not z.is_empty():
			var r: Rect2 = z.rect
			var hits := 0
			for y: int in range(int(r.position.y),int(minf(r.end.y,body_top))):
				for x: int in range(int(r.position.x),int(r.end.x),2):
					var u := (Vector2(x,y)-art.position)/art.size*Vector2(img.get_size())
					if u.x >= 0 and u.y >= 0 and u.x < img.get_width() and u.y < img.get_height() and img.get_pixelv(Vector2i(u)).a > 0.5:
						hits += 1
			check(hits == 0,"「配件」标签压在背包提手上（%d 个点，大字号 %s）" % [hits,big])
		page.free()

## 二：买到配件（背包上面的配件变多）提示条说下一步。
func s2() -> void:
	var v: Dictionary = Samples.data("spares-tag")
	var page: Screen = await open(v)
	var more: Dictionary = v.duplicate(true)
	more.bag.loose.append(more.bag.loose[0].duplicate())
	page.show_view(more)
	await redraw(page)
	await redraw(page)
	check(str(page.get("message")).contains("to fit it"),"买完配件没说下一步（%s）" % page.get("message"))
	page.free()

## 三（0014、0424）：对方木板那一栏的字不出格、两边留出空，窄的外侧那格也不挤（三段各种内容、两种字号）。
func s3() -> void:
	var cases: Array = [[],[{"id":"a","name":"Squaring Plank","seg":3}],[{"id":"a","name":"Squaring Plank","seg":3},{"id":"b","name":"Hungry Plank","seg":3}],
		[{"id":"a","name":"Payback Plank","seg":1},{"id":"b","name":"Slow-Water Plank","seg":2},{"id":"c","name":"Pump Plank","seg":3}]]
	for big: bool in [false,true]:
		for boards: Array in cases:
			var v: Dictionary = Samples.data("rack")
			v.body.foe["planks"] = boards
			var page: Screen = await open(v,big)
			var rects: Array = page.get("plank_rects")
			for i: int in rects.size():
				var seg: Rect2 = rects[i]
				for e: Dictionary in page.audit:
					var box: Rect2 = e.box
					if not seg.encloses(box):
						continue
					var used: Rect2 = e.rect
					check(used.position.x >= seg.position.x+6 and used.end.x <= seg.end.x-6,
						"对方木板第 %d 段的字挤到边上：%s（大字号 %s）" % [i+1,e.text,big])
			page.free()

## 第二位一（0982–0986）：拿起木板以后主按钮灰着、写「点要铺的那一段」，连点两下主按钮不铺；点了哪一段才铺那一段。
func b1() -> void:
	var page: Screen = await open("lay")
	_tap(page,"plank0")
	await redraw(page)
	var main: Dictionary = page.zone("seg_here")
	check(not main.is_empty() and str(main.get("why","")) != "","拿起木板后主按钮还能点（%s）" % main.get("why",""))
	sent.clear()
	_tap(page,"seg_here")
	_tap(page,"seg_here")
	await redraw(page)
	check(not sent.any(func(a: Dictionary) -> bool: return str(a.get("do","")) == "lay"),"连点主按钮就铺了：%s" % [sent])
	_tap(page,"seg3")
	await redraw(page)
	var laid: Array = sent.filter(func(a: Dictionary) -> bool: return str(a.get("do","")) == "lay")
	check(laid.size() == 1 and int(laid[0].seg) == 3,"点外侧那段没铺到外侧：%s" % [sent])
	page.free()

## 第二位一（0980–0981）：手上拿着一块时按住另一块拖，换成拖那一块。
func b1_switch() -> void:
	var page: Screen = await open("lay")
	_tap(page,"plank0")
	await redraw(page)
	var other: Dictionary = page.zone("plank1")
	page.point_at(other.rect.get_center())
	page.click(true)
	page.point_at(other.rect.get_center()+Vector2(40,30))
	await redraw(page)
	check(str(page.held.get("id","")) == "plank1","按住另一块拖，手上还是 %s" % page.held.get("id",""))
	page.free()

func _tap(page: Screen, id: String) -> void:
	var z: Dictionary = page.zone(id)
	if z.is_empty():
		check(false,"缺少 "+id)
		return
	page.point_at(z.rect.get_center())
	page.click(true)
	page.click(false)

## 第二位二（0813–0818、0903–0910）：小件拖到大件上放不进去、只换了位置，要说为什么；悬停时也说。两件一样大的正常换位不说。
func b2() -> void:
	var v: Dictionary = Samples.data("nest")
	var page: Screen = await open(v)
	page.changes.query = func(a: Dictionary) -> Dictionary:
		if str(a.get("do","")) == "nest":
			return {"ok":false,"error":"Leaky Ball has a part. It won't fit inside."}
		return {"ok":true}
	page.changes.results.clear()
	var small: Dictionary = {}
	var big: Dictionary = {}
	var same: Dictionary = {}
	for c: Dictionary in page.view.shelf.items:
		if int(c.cells) == 1 and small.is_empty():
			small = c
		elif int(c.cells) == 1 and same.is_empty():
			same = c
		elif int(c.cells) >= 2 and big.is_empty():
			big = c
	check(not small.is_empty() and not big.is_empty(),"样例里没有一小一大两件")
	if not small.is_empty() and not big.is_empty():
		var plan: Dictionary = page.drop_plan(small,big)
		check(str(plan.get("kind","")) == "move" and str(plan.get("note","")).contains("has a part. It won't fit inside Swap only."),
			"放不进去换了位置没说原因：%s" % plan)
	if not small.is_empty() and not same.is_empty():
		check(str(page.drop_plan(small,same).get("note","")) == "","一样大的两件换位置也说了放不进")
	page.free()

## 第二位三（1001）：套娃类占两格以上、里面自己要用的（抽屉），卡头写「里面不能放物品」；按骨架给的 no_inner，不写死名单。
func b3() -> void:
	var drawer: Dictionary = RunCards.card({"id":"chouti","tier":0,"uid":1})
	var box: Dictionary = RunCards.card({"id":"taohe","tier":0,"uid":2})
	check(bool(drawer.get("no_inner",false)) and not bool(box.get("no_inner",false)),"抽屉、套盒的 no_inner 不对")
	check(Copy.badges(drawer).any(func(b: Dictionary) -> bool: return str(b.text) == "Can't hold items"),"抽屉卡头没写「里面不能放物品」")
	check(not Copy.badges(box).any(func(b: Dictionary) -> bool: return str(b.text) == "Can't hold items"),"套盒也写了「里面不能放物品」")

## 统筹 12-29：抽屉多了那行标签以后，名词解释压到右侧卡底的厚边。放不下就少写一条，不压边。两种字号、四级。
func b3_foot() -> void:
	var low := 0
	for big: bool in [false,true]:
		for tier: int in 4:
			Notes.reset()
			var v: Dictionary = Samples.data("shop")
			var card: Dictionary = RunCards.card({"id":"chouti","tier":tier,"uid":900+tier})
			v.body.goods[0].card = card
			var page: Screen = await open(v,big)
			page.trigger("good0")
			await redraw(page)
			await redraw(page)
			var peek: Variant = page.get("peek")
			check(peek != null and not peek.side_rows.is_empty(),"点了抽屉右边没出说明卡")
			if peek == null:
				page.free()
				continue
			var frame: Rect2 = page.reading_area()
			for e: Dictionary in peek.audit:
				if e.rect.position.y > frame.get_center().y:
					low += 1
				if peek.side_rows.any(func(r: Dictionary) -> bool: return r.box == e.box):
					continue
				check(e.rect.end.y <= frame.end.y-18,"抽屉 %d 级小字压到卡底：%s（大字号 %s）" % [tier+1,e.text,big])
			page.free()
	check(low > 0,"这几张卡下半截没有字，等于没查")

## 第二位四：架子还没长到第 7 格，「外侧」那一段写浅、注明「第 7 格起」；长到了就照常。两种字号。
func b4() -> void:
	for big: bool in [false,true]:
		var page: Screen = await open("map",big)
		var short: bool = int(page.view.shelf.get("cells",5)) < 7
		var found: bool = page.audit.any(func(e: Dictionary) -> bool: return str(e.text).contains("at 7 slots"))
		check(found == short,"架子 %d 格时「第 7 格起」%s（大字号 %s）" % [int(page.view.shelf.get("cells",5)),"没写" if short else "多写了",big])
		page.free()
		page = await open("night-first",big)
		var long9: bool = int(page.view.shelf.get("cells",5)) >= 7
		var found9: bool = page.audit.any(func(e: Dictionary) -> bool: return str(e.text).contains("at 7 slots"))
		check(found9 != long9,"架子 %d 格时「第 7 格起」不对（大字号 %s）" % [int(page.view.shelf.get("cells",5)),big])
		page.free()
