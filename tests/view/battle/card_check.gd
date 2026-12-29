extends SceneTree
## 纯数据检查加卡内命中测试。不注入操作系统输入。

const Detail := preload("res://src/view/common/item_card.gd")
const Art := preload("res://src/view/common/item_art.gd")
const Item := preload("res://src/view/common/item_view.gd")
const Copy := preload("res://src/view/common/card_copy.gd")
const Water := preload("res://src/view/common/cup_text.gd")
const Live := preload("res://src/rules/phrase_live.gd")
const Fixtures := preload("res://tests/view/battle/fixtures.gd")
const Gallery := preload("res://tests/view/battle/gallery.gd")
const Cut := preload("res://src/view/common/cut_theme.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_water()
	_data()
	_preview()
	var card := Detail.new()
	root.add_child(card)
	_marks(card)
	_tiers()
	_cover()
	_slanted()
	for scale_factor: float in [1.0,1.25]:
		Cut.text_scale = scale_factor
		for dim: Vector2 in [Vector2(1398,370),Vector2(1448,494),Vector2(1190,493),Vector2(1080,406)]:
			card.size = dim
			_read(card)
			await process_frame
	print("CARD_PASS 空格不画，实算预览、原因、四行续行和四种尺寸两档字号")
	quit()

func _marks(card: Detail) -> void:
	var dents: Array = Fixtures.read("res://data/systems/dents.json")
	var flaws: Array = Fixtures.read("res://data/systems/flaws.json")
	assert(dents.size()==24 and flaws.size()==14)
	var art := {}
	for dent: Dictionary in dents:
		var tex := Art.mark("dents",dent.id)
		# 凹痕改名（强化）以后图标表的旧名还没跟上，只按编号认
		assert(tex and tex.get_size()==Vector2(192,192),str(dent.id))
		art[tex] = true
	for flaw: Dictionary in flaws:
		var tex := Art.mark("flaws",str(int(flaw.n)))
		assert(tex and tex.get_size()==Vector2(192,192),str(flaw.n))   # 缺陷改名后图标表的旧名还没跟上，只按编号认
		art[tex] = true
	assert(art.size()==38)
	card.size = Vector2(1398,370)
	var data := Gallery.SAMPLE.duplicate(true)
	data.dents = dents.slice(0,3)
	data.flaw = flaws[0]
	card.setup(data)
	var item := card.figure
	card._hover_at(item.position+item.flaw_rect().get_center())
	assert(card._explain=="Flaw")
	for i: int in 3:
		assert(item.dent_rect(i).size.x>=48 and item.dent_texture(i)==Art.mark("dents",dents[i].id))
		card._hover_at(item.position+item.dent_rect(i).get_center())
		assert(card._slot==4)
	for dim: Vector2 in [Vector2(106,166),Vector2(100,248),Vector2(90,158),Vector2(90,79)]:
		item.size = dim
		item.setup(data,"shelf")
		assert(item.dent_rect(2)==Rect2() and not item.dent_texture(0),"小图不画整套印记")
		assert(item.count_rect().has_area() and item.count_rect().end.x<=dim.x)
		assert(not item.flaw_rect().intersects(item._mouth_rect(1)))
	for raw: Variant in [null,"3"]:
		item.setup({"id":"gundan","flaw":raw})
		assert(item.flaw_rect()==Rect2() and not item.dent_texture(0))
	print("MARKS_PASS 24 痕、14 病，小图只留裂口和数量，大图显示图标和名字，悬停与卸病复用")

func _tiers() -> void:
	var item := Item.new()
	root.add_child(item)
	assert(item.has_method("tier_rect"),"小图缺档口")
	var sample := Gallery.SAMPLE.duplicate(true)
	var dents: Array = Fixtures.read("res://data/systems/dents.json")
	sample.flaw = {"n":2}
	for dim: Vector2 in [Vector2(106,166),Vector2(100,248),Vector2(90,158),Vector2(90,79),Vector2(230,306)]:
		item.size = dim
		for tier: int in 4:
			sample.tier = tier
			for count: int in 4:
				sample.dents = dents.slice(0,count)
				item.setup(sample)
				var badge: Rect2 = item.call("tier_rect")
				assert(badge.size.x>=32 and badge.size.y>=38 and Rect2(Vector2.ZERO,dim).encloses(badge))
				assert(not badge.intersects(item.flaw_rect()))
				assert(not badge.intersects(item.dent_rect(count-1)))
				assert(not badge.intersects(item.call("count_rect")))
	item.setup({"id":"gundan"})
	assert(item.call("tier_rect")==Rect2())
	item.free()
	print("TIER_PASS 四档、五种尺寸和零到三痕")

func _cover() -> void:
	var item := Item.new()
	root.add_child(item)
	var peak := 0.0
	var worst := ""
	var mask_peak := 0.0
	var mask_worst := ""
	var ranks: Array = []
	for src: Dictionary in Fixtures.items().values():
		var sample := src.duplicate()
		sample.tier = 3
		sample.dents = ["yan","jian","ji"]
		sample.flaw = {"n":1}
		for size: Vector2 in [Vector2(90,79),Vector2(90,158),Vector2(106,166),Vector2(100,248)]:
			var battle := size.y==248
			item.size = size
			item.setup(sample,"battle" if battle else "shelf")
			var ink := [item.tier_rect().grow(1),item.flaw_rect().grow(2),item.count_rect().grow(2)]
			var box := item._box
			if battle:
				item.set_mouth("盖")
				var mouth := item._mouth_rect(1)
				assert(mouth.end.y<=box.position.y+box.size.y*item._art.bounds.x,"口压水 "+sample.id)
				ink.append(mouth.grow(2))
			# 强化多出来的那格：写的字（「+2」或总数）要整个放得下，不许截成半截
			for m: Dictionary in item.dent_marks():
				if int(m.i) < 0:
					var label := str(m.get("label",""))
					var wide := Cut.title().get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,item.MORE_PX).x
					assert(label != "" and wide <= m.rect.size.x-2,"强化那格写不下「%s」 %s %s" % [label,sample.id,size])
			var fraction := _overlap(item,box,ink)
			ranks.append([fraction,"%s %dx%d" % [sample.id,int(size.x),int(size.y)]])
			if fraction>mask_peak:
				mask_peak = fraction
				mask_worst = str([sample.id,size])
			var area := 0.0
			for rect: Rect2 in ink:
				area += box.intersection(rect).get_area()
			if area/box.get_area()>peak:
				peak = area/box.get_area()
				worst = str([sample.id,size])
	item.free()
	print("小图外接矩形遮挡上界 ",snappedf(100*peak,0.01),"% ",worst)
	print("不透明像素抽样，最大占比 ",snappedf(100*mask_peak,0.01),"% ",mask_worst)
	ranks.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var top := PackedStringArray()
	for r: Array in ranks.slice(0, 5):
		top.append("%s %.2f%%" % [r[1], 100.0 * float(r[0])])
	print("遮挡最大的五件：", "；".join(top))
	assert(maxf(peak,mask_peak)<=0.2,"小图遮挡超过两成")
	print("COVER_PASS 324 件、四种尺寸，印记占比和口沿水位")

func _overlap(item: Item, box: Rect2, ink: Array) -> float:
	var base: Image = item._art.base.get_image()
	var count := 0
	var cover := 0
	for y: int in 32:
		for x: int in 32:
			var uv := (Vector2(x,y)+Vector2.ONE*0.5)/32
			if base.get_pixelv(Vector2i(uv*Vector2(base.get_size()))).a<0.5:
				continue
			count += 1
			for rect: Rect2 in ink:
				if rect.has_point(box.position+uv*box.size):
					cover += 1
					break
	return float(cover)/maxi(1,count)

func _water() -> void:
	var cases := {0:"0 cups",1:"a little water",49:"a little water",99:"a little water",100:"0.1 cups",149:"0.1 cups",
		150:"0.2 cups",950:"1 cup",1000:"1 cup",1179:"1.2 cups",1900:"1.9 cups",1950:"2 cups",20000:"20 cups"}
	for n: int in cases:
		assert(Water.amount(n) == cases[n],str(n)+" "+Water.amount(n))
		assert(Water.line("%d 滴" % n) == cases[n])
	assert(Water.line("抽走 1.879 杯，灌 0.054 杯，落 18") == "抽走 1.9 cups，灌 a little water，落 18")
	assert(Water.line("每杯来水，水杯落方 42。") == "每杯来水，水杯落方 42。")
	# 15：引擎直接给整句（快进 N 秒），卡上不再把「滴」换成「杯」；战后页也拿掉了。
	for state: String in ["糊","盖","敞"]:
		var tex := Art.mark("states",state)
		assert(tex and tex.get_size()==Vector2(192,192))
	print("WATER_PASS ",cases.size()," 杯数边界，战后与卡片，糊盖敞原图")

func _data() -> void:
	var count := 0
	var unknown := PackedStringArray()
	var catalog := Fixtures.items()
	for id: String in catalog:
		if not FileAccess.file_exists("res://assets/art/items/"+id+"/meta.json"):
			unknown.append(id)
		for tier: int in 4:
			var side := {"cells":9,"items":[{"id":id,"tier":tier,"cell":1}]}
			var live: Dictionary = Live.side_cards(side)[0]
			assert(not live.has("error"),str(live))
			var rows := Copy.rows(live)
			assert(rows.size()<=Copy.MAX_LINES and rows.size()==mini(Copy.MAX_LINES,live.get("lines",[]).size()))
			for row: String in rows:
				for stale: String in ["{","}","<null>","己方","低着","高着","第声","臂 6.0秒"," 滴","每数一声"]:
					assert(stale not in row,id+" "+row)
			count += 1
	print("CARDS_DATA_PASS ",count," 件次，缺图按刻名黑坯画 ",unknown)

func _preview() -> void:
	var now := {"items":[{"id":"gundan","tier":0,"cell":1}]}
	var after := {"items":[{"id":"gundan","tier":1,"cell":1}]}
	var result := Live.preview(now,after,1)
	var old := result.duplicate(true)
	var card := Detail.with_values(result.now,result.after)
	var text := "".join(Copy.rows(card))
	# 引擎现在把整件的 n 记 -1（不再是单个数）；看卡面字确实换成了合档后的数。
	var before := "".join(Copy.rows(result.now))
	assert(before != text and "（原" not in text and "Every " in text and "ball" in text,before+" / "+text)
	assert(old == result)
	var swapped := Copy.effect({"do":"Hit for 9"},{"do":"Drop a 6 ball"})
	assert(swapped == "Hit for 9")
	assert(Copy.effect({"do":"Push 12, hit for 7"},{"do":"Push 8, hit for 4"}) == "Push 12, hit for 7")
	assert(Copy.rows({"lines":["One","Two","Three","Four","Five"]}) == ["One","Two","Three","Four"])
	# 引擎给 says 时照整句一条一条排
	assert(Copy.rows({"says":[{"text":"Every 3s: drop a 9 ball.","marks":[]}],"lines":[{"on":"Old","do":"","to":"","limit":""}]}) == ["Every 3s: drop a 9 ball."])

func _read(card: Detail) -> void:
	card.setup(Gallery.SAMPLE)
	var modified := Copy.slots(card.card,0)
	assert(modified.size()==5 and modified[0] and not modified[1] and modified[2] and modified[3] and modified[4])
	assert(Copy.slots({"patched":{"lining":"Bamboo Lining"}},0)[1] == "Bamboo Lining")
	assert(Copy.slots({},5)[2] == "Saved 5 weight")   # 换词（e6cce16b）：名词「存」改回「攒」，带上单位
	assert(card._lines.size()==3 and "+10 per coin" in card._lines[0] and "（原" not in card._lines[0])
	for i: int in 5:
		var rect := card.slot_rect(i)
		if not modified[i]:
			assert(rect==Rect2())
			continue
		assert(Rect2(Vector2.ZERO,card.size).encloses(rect))
		assert(not rect.intersects(card._info_rect()))
		card._hover_at(rect.get_center())
		assert(card._slot == i and card._explain.is_empty())
	# 主人 12-27：「N 级解锁」不再只是个标签，内容写在卡上最后一行
	var star: Variant = card.card.get("star")
	if star is Dictionary and not bool(star.get("on",false)) and str(star.get("text","")) != "":
		assert(card._star_row.contains("At level ") and card._star_row.contains(str(star.text).left(4)))
	card._hover_at(card.figure.get_rect().get_center())
	assert(card._explain=="Story")
	card._hover_at(Vector2.ZERO)
	assert(card._slot == -1 and card._explain.is_empty())
	card.inspect_slot(4)
	card.setup({"name":"Unknown","id":"missing"})
	assert(card._slot==-1 and card._lines.is_empty() and card.figure._art.is_empty())


## 斜长的图（撬棍、望远镜、弹弓、鱼钩、镰刀，加三张自造的极端斜图）：四种格子、满配角标，被盖都不超过两成；
## 同一件、同一种格子里角标换不换边不随强化多少变。
func _slanted() -> void:
	var item := Item.new()
	root.add_child(item)
	var bad := PackedStringArray()
	var lines := PackedStringArray()
	var catalog := Fixtures.items()
	var shapes := {"斜杠↘": _bar(Vector2(0.08,0.08),Vector2(0.92,0.92)), "斜杠↙": _bar(Vector2(0.92,0.08),Vector2(0.08,0.92)),
		"贴底和右边": _corner()}
	var cases: Array = []
	for id: String in ["qiaogun","taotong","chenggan","changbinggou","naogou"]:
		if catalog.has(id):
			cases.append([id, catalog[id], null])
	for name: String in shapes:
		cases.append([name, catalog["gundan"], shapes[name]])
	for c: Array in cases:
		var sample: Dictionary = c[1].duplicate()
		sample.tier = 3
		var worst := 0.0
		for size: Vector2 in [Vector2(90,79),Vector2(90,158),Vector2(106,166)]:
			item.size = size
			var flips := []
			for full: bool in [false, true]:
				sample.dents = ["yan","jian","ji"] if full else []
				sample.flaw = {"n":1} if full else null
				item.setup(sample,"shelf")
				if c[2] != null:
					item._art = {"base":c[2],"mask":c[2],"size":Vector2(c[2].get_size()),"bounds":Vector2(0.5,0.95),"center":Vector2(0.5,0.6)}
					item._arrange()
				flips.append(item._flip)
				if full:
					var ink := [item.tier_rect().grow(1),item.flaw_rect().grow(2),item.count_rect().grow(2)]
					for m: Dictionary in item.dent_marks():
						ink.append(m.rect)
					var f := _overlap(item,item._box,ink)
					worst = maxf(worst,f)
					if f > 0.2:
						bad.append("%s %s 被盖 %.1f%%" % [c[0],size,100*f])
			if flips[0] != flips[1]:
				bad.append("%s %s 角标换边随强化多少变了" % [c[0],size])
		lines.append("%s %.1f%%" % [c[0],100*worst])
	item.free()
	print("斜长图被盖最多：","；".join(lines))
	for line: String in bad:
		printerr(line)
	assert(bad.is_empty(),"斜长图让不开角标")
	print("SLANT_PASS 斜长图 %d 件（含自造 3 张）" % cases.size())

## 自造的斜图：一根粗杠从 a 到 b（按 0..1 画在 200×200 上）。
func _bar(a: Vector2, b: Vector2) -> ImageTexture:
	var img := Image.create(200,200,false,Image.FORMAT_RGBA8)
	img.fill(Color(0,0,0,0))
	for y: int in 200:
		for x: int in 200:
			var p := Vector2(x,y)/200.0
			var ab := b-a
			var t := clampf((p-a).dot(ab)/ab.length_squared(),0,1)
			if (a+ab*t).distance_to(p) < 0.09:
				img.set_pixel(x,y,Color(0.1,0.1,0.15,1))
	return ImageTexture.create_from_image(img)

## 自造的极端图：沿底边和右边各一条粗边（正好压在等级、强化底下）。
func _corner() -> ImageTexture:
	var img := Image.create(200,200,false,Image.FORMAT_RGBA8)
	img.fill(Color(0,0,0,0))
	for y: int in 200:
		for x: int in 200:
			if y > 150 or x > 150:
				img.set_pixel(x,y,Color(0.1,0.1,0.15,1))
	return ImageTexture.create_from_image(img)
