extends "res://tests/view/screens/round3.gd"
## 第七轮陌生玩家（day8 包）白天界面那几条：背包上面的「配件 N」、买完配件的下一步、对方木板那一栏。

const UI := preload("res://src/view/screens/ui_kit.gd")

func run() -> void:
	for name: String in ["s1","s2","s3"]:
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
	check(str(page.get("message")).contains("点它装到物品上"),"买完配件没说下一步（%s）" % page.get("message"))
	page.free()

## 三（0014、0424）：对方木板那一栏的字不出格、两边留出空，窄的外侧那格也不挤（三段各种内容、两种字号）。
func s3() -> void:
	var cases: Array = [[],[{"id":"a","name":"定型板","seg":3}],[{"id":"a","name":"定型板","seg":3},{"id":"b","name":"吞食板","seg":3}],
		[{"id":"a","name":"补偿板","seg":1},{"id":"b","name":"堵水板","seg":2},{"id":"c","name":"抽水板","seg":3}]]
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
