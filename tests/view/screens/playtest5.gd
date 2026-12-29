extends "res://tests/view/screens/round3.gd"
## 第五轮陌生玩家（day4 内部包）白天界面那十条，号对号。

func run() -> void:
	for name: String in ["k1","k2","k3","k4","k5","k6","k7","k8","k9"]:
		var before := failed
		await call(name)
		done.append(name+("" if failed == before else "✗"))
	print("PT5 ",done)
	print("PT5 PASS" if failed == 0 else "PT5 FAIL %d" % failed)
	quit(1 if failed else 0)

## 整理架子以后骨架回的新画面：只动架子（挪一件、互换、合成、收进背包都只改架子和背包）。
func organized(v: Dictionary, how: String) -> Dictionary:
	var out: Dictionary = v.duplicate(true)
	var items: Array = out.get("shelf",{}).get("items",[])
	match how:
		"move":
			if not items.is_empty():
				items[0].cell = int(out.shelf.get("cells",5))
		"swap":
			if items.size() >= 2:
				var c: int = int(items[0].cell)
				items[0].cell = items[1].cell
				items[1].cell = c
		"merge":
			if not items.is_empty():
				items[0].tier = mini(3,int(items[0].tier)+1)
		"bag":
			if not items.is_empty():
				var c: Dictionary = items.pop_back()
				c.cell = 0
				out.bag.items.append(c)
	return out

## 1：每个有选中状态的画面，拖动、互换、合成、放进背包之后，选中的还是原来那个。
func k1() -> void:
	for how: String in ["move","swap","merge","bag"]:
		var v: Dictionary = Samples.data("map")
		var page: Screen = await open(v)
		page.trigger("path2")
		page.send({"do":"move"})
		page.show_view(organized(v,how))
		await redraw(page)
		check(page.get("chosen") == 2,"路口：%s 以后选中跳到了 %d" % [how,page.get("chosen")])
		page.free()
		v = Samples.data("shop")
		page = await open(v)
		page.trigger("good3")
		page.send({"do":"move"})
		page.show_view(organized(v,how))
		await redraw(page)
		check(page.get("selected") == 3,"商店：%s 以后选中跳到了 %d" % [how,page.get("selected")])
		page.free()
		v = Samples.data("wild-three")
		page = await open(v)
		page.set("chosen",2)
		page.send({"do":"move"})
		page.show_view(organized(v,how))
		await redraw(page)
		check(page.get("chosen") == 2,"路边战斗：%s 以后选中跳到了 %d" % [how,page.get("chosen")])
		page.free()
		v = Samples.data("event")
		page = await open(v)
		page.set("cursor",1)
		page.send({"do":"move"})
		page.show_view(organized(v,how))
		await redraw(page)
		check(page.get("cursor") == 1,"事件：%s 以后选项跳到了 %d" % [how,page.get("cursor")])
		page.free()
		v = Samples.data("tonight")
		page = await open(v)
		page.trigger("tonight")
		await redraw(page)
		page.send({"do":"move"})
		page.show_view(organized(v,how))
		await redraw(page)
		check(page.overlay == "tonight","看对手：%s 以后那一层关了" % how)
		page.free()
	# 换了一页（去处变了）才从头来
	var v2: Dictionary = Samples.data("map")
	var p2: Screen = await open(v2)
	p2.trigger("path2")
	var other: Dictionary = v2.duplicate(true)
	other.top.step = int(other.top.step)+1
	p2.show_view(other)
	await redraw(p2)
	check(p2.get("chosen") == 0,"换了一步还留着上一步的选中")
	p2.free()

## 2：对手架子上的卡，「对方」「我方」统一换成「你」「它」；324 件×4 级全跑，换完不许剩「对方」「我方」，
## 换过的句子全部写进 .visual-check/pov-sentences.txt 给人看通不通。
func k2() -> void:
	var seen := {}
	var left: Array[String] = []
	for id: String in RunData.items().keys():
		for tier: int in 4:
			var c: Dictionary = RunCards.card({"uid":1,"id":id,"tier":tier,"cell":1})
			c["foe_view"] = true
			var texts: Array = Copy.rows(c)
			for row: Dictionary in Copy.says(c):
				texts.append(str(row.text))
				for m: Variant in row.get("marks",[]):
					if m is Dictionary and int(m.get("at",0))+int(m.get("len",0)) > str(row.text).length():
						left.append("标色越界：%s" % row.text)
			if c.get("star") is Dictionary:
				texts.append(Copy.pov_text(str(c.star.text)))
			for t: String in texts:
				if t.contains("对方") or t.contains("我方"):
					left.append(t)
				if t.contains("you") or t.contains("rival"):
					seen[t] = true
	check(left.is_empty(),"对手卡上还剩「对方」「我方」：%s" % [left.slice(0,5)])
	DirAccess.make_dir_recursive_absolute("res://tests/view/screens/.visual-check")
	var f := FileAccess.open("res://tests/view/screens/.visual-check/pov-sentences.txt",FileAccess.WRITE)
	if f != null:
		for t: String in seen:
			f.store_line(t)
	# 看今晚的对手那一层：停在对手物品上，说明栏的卡是换过的
	var page: Screen = await open("tonight")
	page.trigger("tonight")
	await redraw(page)
	check(bool(page.zone("foe0").card.get("foe_view",false)),"看今晚的对手：对手的卡没带 foe_view")
	page.free()
	page = await open("rack")
	check(bool(page.zone("foe0").card.get("foe_view",false)),"战前：对手的卡没带 foe_view")
	page.free()

## 3：拖一件到另一件上，放不进去（骨架预览说不成）就直接互换，两个方向一样；不弹「放进去」。
func k3() -> void:
	for pair: Array in [["own1","own3"],["own3","own1"]]:
		var v: Dictionary = Samples.data("diff-skip")
		var page: Screen = await open(v)
		page.trigger(pair[0])
		await redraw(page)
		page.trigger(pair[1])
		await redraw(page)
		check(sent.size() == 1 and str(sent[0].get("do","")) in ["move","arrange"],"%s 拖到 %s：放不进去时没直接互换 %s" % [pair[0],pair[1],sent])
		check(page.zone("nest").is_empty(),"%s 拖到 %s：放不进去还亮着「放进去」" % pair)
		page.free()

## 货卡、背包、图鉴的物品图撑满自己的图框（留一成边），不按格数；架子上照旧按格数。第二行写「类型 · N 格 · N 级」。
func k4() -> void:
	check(Copy.kind_text({"fam":"滚","cells":1,"tier":0}) == "Level 1 · Rolling","第二行不是「滚球 · 1 格 · 1 级」：%s" % Copy.kind_text({"fam":"滚","cells":1,"tier":0}))
	for sample: String in ["shop-mixed","seen-full"]:
		var page: Screen = await open(sample)
		var fills: Array = []
		for view: ItemView in page.common.items:
			if not view.visible:
				continue
			if view.mode == "fill":
				fills.append(view)
				var inner := Rect2(Vector2.ZERO,view.size).grow_individual(-view.size.x*0.1+1,-view.size.y*0.1+1,-view.size.x*0.1+1,-view.size.y*0.1+1)
				var shown: Rect2 = view.get("_shown")
				check(inner.encloses(shown),"%s %s 的图出了留边 %s ⊄ %s" % [sample,view.card.get("name"),shown,inner])
				check(shown.size.x >= view.size.x*0.8-2 or shown.size.y >= view.size.y*0.8-2,"%s %s 没撑满图框 %s / %s" % [sample,view.card.get("name"),shown.size,view.size])
			elif sample == "shop-mixed":
				check(view.mode == "shelf","%s 架子上的 %s 不该撑满（%s）" % [sample,view.card.get("name"),view.mode])
		check(fills.size() >= (10 if sample == "shop-mixed" else 15),"%s 撑满的图只有 %d 件" % [sample,fills.size()])
		page.free()

## 新图没有刀痕层时不报错、不开刀痕，照样撑满。
func k5() -> void:
	var src := "res://assets/art/items/menhu/"
	var art: Dictionary = ItemArt._read(src,0,false)
	art.cuts = null
	ItemArt._cache["nocuts/0"] = art
	for mode: String in ["card","fill","shelf","battle"]:
		var view := ItemView.new()
		view.size = Vector2(200,200)
		view.setup({"id":"nocuts","name":"No Marks","tier":0,"cells":1},mode)
		get_root().add_child(view)
		await process_frame
		var mat: ShaderMaterial = view.get("_face").material
		check(mat.get_shader_parameter("show_cuts") != true,"%s：没有刀痕层还开了刀痕" % mode)   # 新着色器不带这个参数时是 null
		check((view.get("_shown") as Rect2).has_area(),"%s：没有刀痕层时没画出图" % mode)
		view.free()
	ItemArt._cache.erase("nocuts/0")

## 卡头本事另起一行做成小标签：右侧说明栏里标签都画出来、不出栏；悬停出名词解释，点一下到词表那一条。
func k6() -> void:
	var page: Screen = await open("read-tags")
	page.point_at(page.zone("good0").rect.get_center())
	await redraw(page)
	var peek: Variant = page.get("peek")
	var card: Dictionary = page.zone("good0").card
	check(peek != null and peek.tag_boxes.size() == Copy.badges(card).size(),"右侧说明栏没画全本事标签 %s" % [peek.tag_boxes if peek != null else null])
	if peek == null or peek.tag_boxes.is_empty():
		page.free()
		return
	var tag: Dictionary = peek.tag_boxes[0]
	check(peek.panel.encloses(tag.rect),"本事标签出了说明栏 %s" % tag.rect)
	var z: Dictionary = page.hit(tag.rect.get_center())
	check(str(z.get("id","")) == "tag_"+str(tag.key),"本事标签不能悬停 %s" % z)
	page.point_at(tag.rect.get_center())
	await redraw(page)
	check(peek.hot_tag == str(tag.key),"悬停标签没出名词解释（hot_tag=%s）" % peek.hot_tag)
	page.trigger("tag_"+str(tag.key))
	await redraw(page)
	check(page.overlay == "terms","点本事标签没打开名词解释")
	page.free()

## 小图标在白天：架子、货卡上的强化和缺陷是图标，说明栏里强化、缺陷、配件带图标；停在图标上出名字和效果。
func k7() -> void:
	var page: Screen = await open("shop-icons")
	var kinds := {}
	for t: Dictionary in page.tips:
		kinds[str(t.title).get_slice(" · ",0)] = true
	check(kinds.has("Perk") and kinds.has("Flaw"),"架子、货卡上没登记强化、缺陷图标的悬停 %s" % [kinds.keys()])
	if not page.tips.is_empty():
		var t: Dictionary = page.tips[0]
		page.point_at(t.rect.get_center())
		await redraw(page)
		check(page.icon_tip.visible and page.icon_tip.title == t.title,"停在图标上没出名字和效果")
		page.point_at(Vector2(5,1075))
		await redraw(page)
		check(not page.icon_tip.visible,"指针挪开了说明还在")
	page.point_at(page.zone("good1").rect.get_center())
	await redraw(page)
	var side: Array = page.more_tips()
	check(side.any(func(t: Dictionary) -> bool: return str(t.title).begins_with("Part")) and side.any(func(t: Dictionary) -> bool: return str(t.title).begins_with("Perk")),
		"说明栏里配件、强化没带图标 %s" % [side.map(func(t: Dictionary) -> String: return t.title)])
	page.free()

## 木板店卡上「能铺：……」照骨架给的 segs 写：84 块木板逐块走真局的木板页（RunPlanks.view），跟数据里的 segs 对。
func k8() -> void:
	var Plank := preload("res://src/view/screens/plank.gd")
	var s: Dictionary = RunFlow.new_run(7,"plain",0,{})
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/systems/planks.json"))
	var wrong: Array = []
	for row: Dictionary in rows:
		s["now"] = {"options":[{"id":row.id}]}
		var op: Dictionary = RunPlanks.view(s).options[0]
		var want: PackedStringArray = []
		for k: Variant in row.get("segs",[1,2,3]):
			want.append(["Inner","Middle","Outer"][int(k)-1])
		if Plank.seg_line(op) != "Fits: "+", ".join(want):
			wrong.append("%s：%s / 数据 %s" % [row.name,Plank.seg_line(op),want])
	check(rows.size() == 84 and wrong.is_empty(),"木板卡能铺哪几段跟数据不符（%d 块）%s" % [rows.size(),wrong.slice(0,5)])

## 第七轮试玩：同名不同级的拖到一起只换位置，换完要说一声为什么没合成；下一次换画面就不再说。
func k9() -> void:
	for gap: int in [1,0]:
		var v: Dictionary = Samples.data("neighbor")
		var items: Array = v.shelf.items
		items[1].id = items[0].id
		items[1].tier = int(items[0].get("tier",0))+gap
		items[0].partners = []
		if not v["can"].has("merge"):
			v["can"].append("merge")
		v["can"].erase("nest")
		var page: Screen = await open(v)
		page.held = {"id":"own%d" % int(items[0].uid),"card":items[0]}
		var hint: String = page.get("rack").relation(page,items[0],items[1])
		page.compare(items[0],items[1])
		check(not sent.is_empty(),"同名不同级拖过去应当照样换位置")
		page.show_view(organized(v,"swap"))
		await redraw(page)
		check(("level" in page.message) == (gap == 1),"等级差 %d 时换完说的是「%s」" % [gap,page.message])
		check(("level" in hint) == (gap == 1),"等级差 %d 时拖着提示的是「%s」" % [gap,hint])
		page.show_view(organized(v,"swap"))
		check(page.message == "","再换画面还在说「%s」" % page.message)
		page.free()
