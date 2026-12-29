extends SceneTree
## 由 isolated_desktop.py 启动。只按日志索引取样，不发送系统输入。

const View := preload("res://src/view/battle/battle_view.gd")
const Gallery := preload("res://tests/view/battle/gallery.gd")
const Linked := preload("res://tests/view/battle/integration.gd")
const Cut := preload("res://src/view/common/cut_theme.gd")
const Trace := preload("res://src/view/battle/battle_trace.gd")
const WaterDemo := preload("res://tests/view/battle/water_demo.gd")
const Fixtures := preload("res://tests/view/battle/fixtures.gd")
const Real := preload("res://src/rules/phrase_live.gd")
const Detail := preload("res://src/view/common/item_card.gd")
var view := View.new()
var cards := Fixtures.items()
var out: String
var rec: Dictionary
var target: Viewport

func _initialize() -> void:
	Cut.record_text = true
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	Cut.text_scale = 1.25 if args[2] == "large" else 1.0
	Cut.motion = 0 if args[3] == "still" else 2
	target = _viewport(args[4],args[1] == "profile")
	target.add_child(view)
	await process_frame
	match args[1]:
		"key": await _key()
		"flip": await _flip()
		"blind3": await _blind("day3-1",[53,66,121,210,281,304])
		"blind5": await _blind("day5-0",[56,77,124,217,287,306])
		"blindS": await _blind("strong5",[36,97,163,174,234,242])
		"common": await _common()
		"cards": await _cards()
		"marks": await _marks()
		"layout": await _layout_test()
		"boards": await _boards()
		"read": await _read()
		"profile": await _profile()
		"parts": await _parts()
		"events": await _events()
		"wood": await _wood()
		"wide": await _wide()
		"sweep": await _sweep()
		"sweep-a": await _sweep(0,2)
		"sweep-b": await _sweep(1,2)
		"piles": await _piles()
		"outcome": await _outcome()
		"p6": await _p6()
		"rules4": await _rules4()
		"play5": await _play5()
		"belly": await _belly()
		"fullwater": await _fullwater()
		"blocks": await _blocks()
		"icons": await _icons()
		"ramp": await _ramp_shots()
		_: push_error("未知截图组 " + args[1])
	if Cut.check_english(args[1]):
		quit(1)
		return
	print("CAPTURE_PASS")
	quit()

func _viewport(resolution: String, profile: bool) -> Viewport:
	var dims := resolution.split("x")
	var pixels := Vector2i(int(dims[0]),int(dims[1]))
	if not profile and root.size == pixels:
		print("窗口 ",root.size)
		return root
	# Windows 限制窗口不超过物理桌面。按项目的 canvas_items + expand 在目标像素数渲染。
	var viewport := SubViewport.new()
	viewport.size = pixels
	var factor := minf(pixels.x/Cut.BASE.x,pixels.y/Cut.BASE.y)
	viewport.size_2d_override = Vector2i((Vector2(pixels)/factor).round())
	viewport.size_2d_override_stretch = true
	viewport.msaa_2d = root.msaa_2d
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	print("独立视口 ",viewport.size," 逻辑尺寸 ",viewport.size_2d_override)
	return viewport

func _boards() -> void:
	var me := {"cells":9,"items":[{"id":"douyanban","cell":1,"tier":0},{"id":"gundan","cell":5,"tier":0}]}
	var foe := {"cells":9,"items":[{"id":"gundan","cell":2,"tier":1}]}
	var opts := {"line":900,"log":true,"day":4,"autoplay":false}
	var battle := Linked.Rules.run(me,foe,opts)
	assert(view.setup(me,foe,battle.log,cards,opts))
	await _take("01-depth")
	_start("day3-0")
	view.seek_seconds(view.replay.score.starts[view.replay.score.steps[2]]-1.7)
	await _take("02-fast")
	view.seek_seconds(view.replay.score.hits[-1]-0.001)
	view._process(0.1)
	await _take("03-win")
	var b := Fixtures.extra()
	b.log.resize(2)
	b.foe.items[0] = {"id":"ganchen","cell":3,"tier":0}
	b.log[1].o = "ganchen"
	Fixtures._add(b.log,1,"落","1:3","1/1/方",80,{},-80)
	Fixtures._add(b.log,3,"臂","1:3","1/1",100,{"up":1,"until":3868},-160)
	Fixtures._add(b.log,4,"落","0:8","0/3/圆",45,{},-25)
	Fixtures._add(b.log,50,"完","板","",1,{"why":"雨停"})
	assert(view.setup(b.me,b.foe,b.log,cards,b.opts))
	view.seek(20)
	await _take("04-sign")

func _read() -> void:
	_start("strong3")
	var i := -1
	var j := -1
	for k: int in rec.log.size():
		var row: Dictionary = rec.log[k]
		if row.k != "臂":
			continue
		if i >= 0:
			j = k
			break
		if int(row.n) != 0 and int(row.t) >= 200:
			i = k
	if j == -1:
		push_error("截图需要第 20 秒后相邻的两次倍率变化")
		return
	var table := view.replay.score
	for n: int in 7:
		view.seek_seconds(lerpf(table.hits[i]+0.02,table.starts[j]-0.02,n/6.0))
		await _take("%02d" % (n+1))

func _layout_test() -> void:
	_start("day8-1")
	view.seek_event(_find("落",rec.log.size()>>1))
	var picture := await _take("01-board")
	var w := picture.get_width()
	var h := picture.get_height()
	if w*9<h*16:
		_probe(picture,45,2,Cut.FOE,"左上对面色牌")
		_probe(picture,w>>1,2,Cut.PAPER.lerp(Cut.INK,0.107),"顶部纸色")
		_probe(picture,w-45,2,Cut.ME,"右上我方色牌")
		_probe(picture,w>>1,h-3,Cut.WATER,"下沿水色")

func _probe(picture: Image, x: int, y: int, expected: Color, what: String) -> void:
	var actual := picture.get_pixel(x,y)
	print(what," ",actual.to_html(false)," 预期 ",expected.to_html(false))
	if Vector3(actual.r-expected.r,actual.g-expected.g,actual.b-expected.b).length()>0.035:
		push_error("战斗画面没有铺到"+what)

func _marks() -> void:
	view.hide()
	var page := Gallery.new()
	target.add_child(page)
	page.marks(cards)
	await _take("01-catalog")
	page.crowded(cards)
	await _take("02-crowded")
	var figure := page.card.figure
	page.card._hover_at(figure.position+figure.flaw_rect().get_center())
	assert(page.card._explain == "Flaw")
	await _take("03-flaw")
	page.card._hover_at(figure.position+figure.dent_rect(2).get_center())
	assert(page.card._slot == 4)
	await _take("04-dents")
	page.free()

func _cards() -> void:
	view.hide()
	var board := ColorRect.new()
	board.size = Vector2(target.size_2d_override) if target is SubViewport else target.get_visible_rect().size
	board.color = Cut.PAPER.lerp(Cut.INK,0.10)
	target.add_child(board)
	var stall := Detail.new()
	var floating := Detail.new()
	board.add_child(stall)
	board.add_child(floating)
	stall.size = Vector2(1398,370)
	stall.position = Vector2((board.size.x-1398)/2,65)
	floating.size = Vector2(1448,494)
	floating.position = Vector2((board.size.x-1448)/2,490)
	var now := {"items":[{"id":"gundan","tier":0,"cell":1}]}
	var after := {"items":[{"id":"gundan","tier":1,"cell":1}]}
	var preview := Real.preview(now,after,1)
	var base := Detail.with_values(cards.gundan,preview.now)
	base["tier"] = 1
	stall.setup(Detail.with_values(base,preview.after))
	# 截图用的这张照现在的引擎说法（Gallery.SAMPLE 是给 card_check 的老样例，句子是旧写法）
	var changed: Dictionary = RunCards.card({"uid":0,"id":"lengbandeng","tier":1,"cell":3,"mouth":null,"bottom":null,"lining":"",
		"inner":null,"quest":"","dents":[],"nights":0,"beside":{},"flaw_off":false})
	changed.patched = {"mouth":{"name":"Half Bucket Trigger","text":"Every 8s"},"lining":{"name":"Bamboo Lining","text":"Drops 10% more weight."},
		"bottom":{"name":"Well Stone Effect","text":"Drop an 82 block."}}
	changed.belly = {"kind":"套","name":"Wooden Egg","id":"gundan","tier":1,"text":"Also drop a 7 ball."}
	changed.dents = [{"name":"Wall","text":"Balls cannot roll out of this zone."}]
	floating.setup(changed)
	await _take("00-stall")
	for i: int in 5:
		floating._hover_at(floating.slot_rect(i).get_center())
		stall._hover_at(stall.slot_rect(i).get_center())
		await _take("0%d-slot" % (i+1))
	stall._hover_at(stall._info_rect().get_center())
	floating._hover_at(Vector2.ZERO)
	await _take("06-star")
	stall._hover_at(Vector2.ZERO)
	if floating.get("_terms") is Array and not floating.get("_terms").is_empty():   # 卡上的词脚注改成 _notes 以后没有 _terms 了，有才截
		floating._hover_at(floating.get("_terms")[0].box.get_center())
		await _take("07-term")
	board.free()

func _common() -> void:
	view.hide()
	var page := Gallery.new()
	target.add_child(page)
	page.setup()
	await _take("01-shelf")
	page.card._term("劈")
	await _take("02-word")
	page.guide()
	await _take("02b-place")
	page.blocks()
	await _take("03-blocks")
	page.free()
	view.show()
	_start("day3-1")
	view.seek_event(_find("响",rec.log.size() >> 1))
	view.pause()
	for ref: String in view.replay.cards:
		if int(view.replay.cards[ref].cells) > 1:
			view._show_item(ref)
			break
	assert(view._tip.visible)
	await _take("04-live")
	view._tip.hide()
	view.frame.hover = view.frame.piles.keys()[0]
	view._redraw()
	await _take("05-mass")

## 第四轮试玩规则（真引擎现算）：锁住的桶、离水只洒没满那截、「N 秒装不进水」、雨停比水、第八晚崩钉子。
func _rules4() -> void:
	_start("quiz9")
	await _moment("01-two-locked",_find("断"),0.15)
	view.seek_seconds(view.replay.score.hits[_find("断")]+0.4)
	await _take("02-dry")
	await _moment("03-leave-spill",_find("离"),0.3)
	var end: int = rec.log.size()-1
	await _moment("04-rain-compare",end,0.2)
	view.seek_seconds(view.replay.score.duration)
	await _take("05-rain-judged")
	# 第八晚：强架子对弱架子，三根钉子能一根根崩光
	var strong := Fixtures.battle("day8-0")
	var weak := Fixtures.battle("day1-0")
	var night := {"me":strong.me,"foe":weak.foe,"opts":strong.opts}
	var cfg: Dictionary = strong.opts.duplicate()
	cfg.nails = 3
	cfg.log = true
	cfg.catalog = Linked.table_for(night,cards)
	var result := Linked.Rules.run(night.me,night.foe,cfg)
	cfg.erase("catalog")
	cfg.autoplay = false
	cfg.source = "第八晚三根钉"
	rec = {"me":night.me,"foe":night.foe,"log":result.log,"opts":cfg}
	assert(view.setup(rec.me,rec.foe,rec.log,cards,rec.opts))
	view.set_process(false)
	view.seek_seconds(2.0)
	await _take("06-nails-held")
	var first := _find("崩")
	if first >= 0:
		await _moment("07-nail-pop",first,0.4)
		var last := _find("崩",first,false,0)
		if last >= 0:
			await _moment("08-nails-gone",last,0.3)
			view.seek_seconds(view.replay.score.ends[last]+0.3)
			await _take("09-board-moves")

## 第五轮陌生玩家：压牌两行、平的板、目标字不压牌子、路边战斗输了的收场、提前触发几成、换边那一击、快进少了的原因。
func _play5() -> void:
	var shot := {}
	for label: String in ["day1-0","day1-1","day2-0","day2-1","day3-0","day3-1","day5-0","day5-1","day8-0","day8-1","strong3","strong5","strong8"]:
		_start(label)
		view.pause()
		var score = view.replay.score
		for i: int in rec.log.size():
			var e: Dictionary = rec.log[i]
			if not shot.has("lever") and e.k == "臂" and int(e.n) != 0:
				view.seek_seconds(score.hits[i]+0.4)
				await _take("01-lever-pointer")
				view.seek_seconds(score.hits[i]+1.6)
				await _take("02-lever-later")
				shot["lever"] = true
			if not shot.has("flat") and e.k == "姿态" and int(e.n) == 0 and int(e.t) > 30:
				view.seek_seconds(score.ends[i]+0.3)
				await _take("03-flat")
				shot["flat"] = true
			if not shot.has("decisive") and score.decisive.has(i):
				await _moment("04-decisive",i,0.5)
				shot["decisive"] = true
			if not shot.has("pour") and e.k == "灌":
				view.seek_event(i)
				if view.frame.has_path() and Trace.pour_reason(view.frame,e) != "":
					await _moment("05-pour-reason",i,0.5)
					shot["pour"] = true
			if not shot.has("goal") and e.k == "沾" and int(e.o) == 0 and int(e.t) > 60:
				view.seek_seconds(score.ends[i]+0.6)
				await _take("06-goal-tilted")
				shot["goal"] = true
	# 提前触发：哨子右边挂一件会攒水的，开场后它被提前触发
	var me := {"cells":9,"items":[{"id":"yinshuicao","cell":1,"tier":1},{"id":"lulu","cell":2,"tier":1},{"id":"gundan","cell":4,"tier":1}]}
	var foe := {"cells":9,"items":[{"id":"gundan","cell":1,"tier":0}]}
	var opts := {"line":600,"log":true,"day":5,"autoplay":false}
	opts.catalog = Linked.table_for({"me":me,"foe":foe,"opts":opts},cards)
	var r := Linked.Rules.run(me,foe,opts)
	opts.erase("catalog")
	rec = {"me":me,"foe":foe,"log":r.log,"opts":opts}
	assert(view.setup(me,foe,r.log,cards,opts))
	view.set_process(false)
	for i: int in view.replay.hurried:
		await _moment("07-hurry",i,0.6)
		view.seek_seconds(view.replay.score.ends[i]-0.02)
		await _take("08-hurry-banner")
		break
	# 路边战斗输了：和赢一样停在收场
	_start("day1-1")
	view.seek_seconds(view.replay.score.duration)
	view.show_outcome({"winner":1,"kind":"wild","gain":{},"lives":2})
	await _take("09-wild-lose")
	print("play5 拍到 ",shot.keys())

## 每桶最短时间：正在装的那一桶装到三成、七成时各一张，看刻度格里的进度。
func _ramp_shots() -> void:
	_start("day5-0")
	view.pause()
	var game = view.replay
	var shots := 0
	var t := 0.0
	while t < game.score.duration and shots < 3:
		view.seek_seconds(t)
		var side := int(game.state.wet)
		if side >= 0:
			var part: float = game.bucket_at(side, view.frame.tick) - floorf(game.bucket_at(side, view.frame.tick))
			if (shots == 0 and part > 0.25 and part < 0.4) or (shots == 1 and part > 0.65 and part < 0.8) or (shots == 2 and game.bucket_at(side, view.frame.tick) > 1.3 and part > 0.4 and part < 0.6):
				await _take("%02d-filling" % (shots + 1))
				shots += 1
		t += 0.1

## 木板签换成小图标：满板一张、木板触发一张、暂停悬停看木板详情一张。
func _icons() -> void:
	rec = Linked.full_night(cards)
	rec.opts.autoplay = false
	assert(view.setup(rec.me,rec.foe,rec.log,rec.cards,rec.opts))
	view.pause()
	view.seek_seconds(view.replay.score.duration * 0.4)
	await _take("01-planks")
	for i: int in rec.log.size():
		if str(rec.log[i].s) in view.replay.planks and rec.log[i].k in ["响","应","落"]:
			await _moment("02-plank-trigger", i, 0.4)
			break
	view.pause()
	view.seek_seconds(view.replay.score.duration * 0.4)
	view.frame.hover = str(view.replay.planks.keys()[0])
	view._redraw()
	await _take("03-plank-tip")
	view.frame.hover = ""

## 21 号文档：四种块、三个变体，最小、中等、最大三个尺寸，我方、对方两种外线，铺一整屏核对。
func _blocks() -> void:
	view.visible = false
	var sheet := BlockSheet.new()
	sheet.size = Vector2(target.get_visible_rect().size)
	target.add_child(sheet)
	await _take("blocks")
	sheet.queue_free()

class BlockSheet extends Control:
	const B := preload("res://src/view/battle/block_print.gd")
	const F := preload("res://src/view/battle/battle_frame.gd")
	const C := preload("res://src/view/common/cut_theme.gd")
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), C.PAPER.lerp(C.INK, 0.107))
		var shapes := ["方","圆","软","气"]
		var y := 30.0
		for shape: String in shapes:
			var x := 40.0
			var tallest := 0.0
			for side: int in 2:
				# 最小三个变体，再中等、最大各一个
				for spec: Array in [[1,0],[1,1],[1,2],[120,0],[1600,1]]:
					var width := F.block_width(int(spec[0]), shape)
					var height := F.gas_height(width) if shape == "气" else width * (0.49 if shape == "软" else 0.99)
					B.stamp(self, shape, Vector2(x + width / 2, y + height / 2), Vector2(width, height), int(spec[1]), 0.0, false, false, side)
					x += width + 14
					tallest = maxf(tallest, height)
				x += 80
			y += tallest + 40
		C.place(self, Vector2.ZERO)

## 旧遮罩的物品在战斗里的样子：第 2 天样本一场、第 7 天两家真住户对打一场，各取两刻。
func _fullwater() -> void:
	_start("day2-0")
	view.pause()
	for u: float in [0.45, 0.7]:
		view.seek_seconds(view.replay.score.duration * u)
		await _take("day2-%02d" % roundi(u * 100))
	var sets: Array = RunData.cached_json("res://data/foes/d7.json", [])
	var me := {"cells": 9, "money": 5, "items": RunFoes.lay(sets[0]["items"])}
	var foe := {"cells": 9, "money": 5, "items": RunFoes.lay(sets[1]["items"])}
	var opts := {"line": int(RunData.rules()["water_line"][6]), "log": true, "day": 7, "autoplay": false}
	opts.catalog = Linked.table_for({"me": me, "foe": foe, "opts": opts}, cards)
	var r := Linked.Rules.run(me, foe, opts)
	opts.erase("catalog")
	opts.source = "第 7 天"
	rec = {"me": me, "foe": foe, "log": r.log, "opts": opts}
	assert(view.setup(me, foe, r.log, cards, opts))
	view.pause()
	for u: float in [0.45, 0.7]:
		view.seek_seconds(view.replay.score.duration * u)
		await _take("day7-%02d" % roundi(u * 100))

## 肚里的水样片：十秒逐帧（15 帧每秒），再做两项像素检查。
func _belly() -> void:
	view.visible = false
	var demo := WaterDemo.new()
	target.add_child(demo)
	demo.build(Vector2(target.get_visible_rect().size))
	var frames := int(WaterDemo.LENGTH * WaterDemo.FPS)
	for n: int in frames + 1:
		demo.show_at(float(n) / WaterDemo.FPS)
		await _take("frame-%03d" % n)
	demo.queue_free()
	await process_frame
	await _water_pixels()

## 平均水位：长方形肚子、带起伏和倾斜，0、0.5、1 三个水位，逐列找水面，平均和真水位差不超过 1 像素。
## 减少动态：动效关时，隔开 0.7 秒的两帧逐像素相同。
func _water_pixels() -> void:
	const Belly := preload("res://src/view/common/belly.gdshader")
	const Motion := preload("res://src/view/common/water_motion.gd")
	const ItemV := preload("res://src/view/common/item_view.gd")
	var bad := PackedStringArray()
	var white := Image.create(200, 300, false, Image.FORMAT_RGBA8)
	white.fill(Color.WHITE)
	var tex := TextureRect.new()
	tex.texture = ImageTexture.create_from_image(white)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_SCALE
	tex.size = Vector2(200, 300)
	tex.position = Vector2(10, 10)
	var mat := ShaderMaterial.new()
	mat.shader = Belly
	mat.set_shader_parameter("belly", tex.texture)
	mat.set_shader_parameter("bounds", Vector2(0.1, 0.9))
	mat.set_shader_parameter("span", Vector2(0.0, 1.0))
	tex.material = mat
	var back := ColorRect.new()
	back.color = Color.WHITE
	back.size = Vector2(target.get_visible_rect().size)
	target.add_child(back)
	target.add_child(tex)
	for level: float in [0.0, 0.5, 1.0]:
		var m := {"level": level, "amp": 0.05 if level == 0.5 else 0.0, "tilt": 0.04 if level == 0.5 else 0.0, "phase": 0.6, "waves": 2.0}
		ItemV.apply_motion(mat, tex.size, Vector2(0.1, 0.9), m)
		mat.set_shader_parameter("bubble_count", 0)
		var img := await _grab()
		var k := float(img.get_width()) / target.get_visible_rect().size.x   # 逻辑坐标 → 像素
		var tops: Array[float] = []
		for x: int in range(ceili(12 * k), floori(208 * k)):
			for y: int in range(floori(10 * k), ceili(310 * k)):
				var px := img.get_pixel(x, y)
				if px.b > px.r + 0.1:
					tops.append(float(y) / k - 10.0)
					break
		var want := lerpf(0.9, 0.1, level) * 300.0
		if level == 0.0:
			if not tops.is_empty():
				bad.append("水位 0 却画了水（%d 列）" % tops.size())
		else:
			var mean := 0.0
			for t: float in tops:
				mean += t
			mean /= maxf(1, tops.size())
			if tops.size() < floori(180 * k) or absf(mean - want) > 1.0:
				bad.append("水位 %.1f：平均水面 %.2f，应为 %.2f（%d 列）" % [level, mean, want, tops.size()])
	# 减少动态：两帧逐像素相同
	var keep := Cut.motion
	Cut.motion = 0
	var track := Motion.track("still")
	track.kicks.append([0.2, 0.04, 0.05])
	ItemV.apply_motion(mat, tex.size, Vector2(0.1, 0.9), Motion.sample(track, 0.5, 0.5), track.seed)
	var one := await _grab()
	ItemV.apply_motion(mat, tex.size, Vector2(0.1, 0.9), Motion.sample(track, 1.2, 0.5), track.seed)
	var two := await _grab()
	Cut.motion = keep
	if one.get_data() != two.get_data():
		bad.append("减少动态打开后两帧不同")
	tex.queue_free()
	back.queue_free()
	for line: String in bad:
		printerr(line)
	print("WATERPIX_PASS 平均水位误差不超过 1 像素，减少动态两帧相同" if bad.is_empty() else "WATERPIX_FAIL %d" % bad.size())

func _grab() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return target.get_texture().get_image()

func _start(label: String) -> void:
	if label.begins_with("quiz"):
		rec = Linked.quiz(int(label.substr(4)))
	elif label == "planks":
		rec = Linked.planks()
	else:
		rec = Fixtures.extra() if label == "extra" else Fixtures.battle(label)
	rec.opts.autoplay = false
	assert(view.setup(rec.me,rec.foe,rec.log,rec.get("cards",cards),rec.opts))
	view.playing = true
	view.set_process(false)

func _take(key: String) -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var picture := target.get_texture().get_image()
	var err := picture.save_png(out.path_join(key+".png"))
	if err != OK:
		push_error("写图失败 %s %d" % [key,err])
	print(key, " ",picture.get_size(), " t=",snappedf(view.frame.tick,0.1)," event=",view.frame.index)
	if view.frame.kind == "响":
		var active: Control = view.frame.items[view.frame.event.s]
		print("焦点 ",active.emphasis," 尺寸 ",active.size," 版面 ",active._box)
	return picture

## 不报错的找法：从后往前找第一条这种事件，没有回 -1。
func _seek_kind(kind: String) -> int:
	for i: int in range(rec.log.size()-1,-1,-1):
		if rec.log[i].k == kind:
			return i
	return -1

func _find(kind: String, first: int = 0, backwards: bool = false, n: int = -1) -> int:
	var end: int = -1 if backwards else rec.log.size()
	for i: int in range(first,end,-1 if backwards else 1):
		var e: Dictionary = rec.log[i]
		if e.k == kind and (n < 0 or int(e.n) == n):
			return i
	push_error("%s 从第 %d 条找不到%s" % [rec.opts.source,first,kind])
	return -1

func _moment(key: String, i: int, phase: float = 0.5) -> void:
	assert(i >= 0)
	var table := view.replay.score
	view.seek_seconds(lerpf(table.starts[i],table.ends[i],phase))
	await _take(key)

func _key() -> void:
	_start("day3-1")
	await _moment("00-money",_find("落"),0.5)
	var ring := _find("响",rec.log.size() >> 1)
	await _moment("01-ring",ring)
	await _moment("02-fall",_find("落",ring),0.38)
	await _moment("03-count",_find("声"),0.52)
	await _moment("05-full",rec.log.size()-1,1.0)
	# 原来按「离水洒 2 桶」找，规则改成装满的桶锁住以后样本里没有了：找任一次离水，没有就跳过
	_start("day3-1")
	var leave := _seek_kind("离")
	if leave >= 0:
		await _moment("04-spill",leave)
	_start("strong8")
	view.frame.alt = true
	await _moment("06-packed",_find("响",rec.log.size()-1,true),0.53)
	view.frame.alt = false
	_start("day8-1")
	await _moment("07-late",_find("灌",rec.log.size()-1,true),0.62)
	_start("nails")
	await _moment("08-nails",_find("崩"),0.48)

func _wide() -> void:
	_start("strong8")
	view.replay.options.patterns = true
	view.frame.alt = true
	await _moment("01-patterns",_find("响",rec.log.size()-1,true),0.56)
	_start("nails")
	for event: Dictionary in rec.log:
		if event.k == "减" and event.x.how == "敲":
			await _moment("02-lever",int(event.i),0.65)
			break
	_start("quiz9")
	await _moment("03-cut",_find("断"),0.56)
	_start("strong5")

func _flip() -> void:
	_start("day3-1")
	var end: int = rec.log.size() - 1
	var spill := _find("离",end,true,2)
	var hit := _find("落",spill,true)
	var wet := _find("沾",spill)
	var second := _find("声",spill,true)
	var rows := [[second,0.6],[int(rec.log[hit].c),0.62],[hit,0.22],[hit,0.66],[hit,0.97],
		[spill,0.31],[spill,0.72],[_find("落",wet,true),0.95],[wet,0.60],
		[_find("声",wet),0.62],[_find("声",wet,false,2),0.6],[_find("声",wet,false,3),0.7],[end,0.96]]
	for row: Array in rows:
		await _moment("%03d-%02d" % [int(row[0]),roundi(row[1]*100)],row[0],row[1])

func _blind(label: String, ticks: Array[int]) -> void:
	_start(label)
	var table := view.replay.score
	for j: int in ticks.size():
		var i := -1
		var best := INF
		for event: Dictionary in rec.log:
			var delta := absf(float(event.t)-ticks[j])
			if event.k == "落" and event.c >= 0 and delta < best:
				i = int(event.i)
				best = delta
		assert(i >= 0)
		await _moment("%d-1" % (j+1),int(rec.log[i].c),0.67)
		view.seek_seconds(lerpf(table.starts[i],table.hits[i],0.68))
		await _take("%d-2" % (j+1))
		view.seek_seconds(lerpf(table.hits[i],table.ends[i],0.77))
		await _take("%d-3" % (j+1))

func _events() -> void:
	var seen := {}
	for label: String in ["day1-0","day1-1","day2-0","day2-1","day3-0","day3-1","day5-0",
			"day5-1","day8-0","day8-1","nails","strong3","strong5","strong8","quiz2","quiz9","extra","planks"]:
		_start(label)
		for i: int in view.replay.score.steps:
			var e: Dictionary = rec.log[i]
			var tag := str(e.k)
			if e.k in ["移","减","口"]:
				tag += str(e.x.how)
			if e.k == "应" and e.c < 0 or e.k == "离" and not e.n or e.k == "落" and e.s == "钱":
				continue
			if seen.has(tag):
				continue
			seen[tag] = true
			var phase := 0.86 if e.k == "口" else 0.56
			await _moment("%02d-%s-%s-%03d" % [seen.size(),tag,label,i],i,phase)
	print("动作 ",seen.keys())

func _sweep(start: int = 0,stride: int = 1) -> void:
	var drawn := 0
	var cases := ["extra","planks"]
	for n: int in range(1,11):
		cases.append("quiz%d" % n)
	for path: String in DirAccess.get_files_at(Fixtures.FOLDER):
		if path.ends_with(".json"):
			cases.append(path.get_basename())
	for k: int in range(start,cases.size(),stride):
		_start(cases[k])
		var table := view.replay.score
		for i: int in table.steps:
			var e: Dictionary = table.events[i]
			for u: float in [0.0,0.5,0.93]:
				view.frame.alt = u == 0.93
				view.seek_seconds(lerpf(table.starts[i],table.ends[i],u))
				await process_frame
				drawn += 1
			if e.k == "落":
				view.seek_event(i)
				await process_frame
				drawn += 1
	print("SWEEP_PASS ", drawn, " 帧")

func _wood() -> void:
	_start("planks")
	for e: Dictionary in rec.log:
		if e.s not in view.replay.planks:
			continue
		if e.k == "应" and e.s == "0:板1":
			await _moment("01-start",int(e.i),0.51)
		if e.k == "落" and e.s in ["0:板2","1:板5"]:
			await _moment("02-drop-"+str(e.s[0]),int(e.i),0.36)
	view.seek_event(_find("抽"))
	view.pause()
	view._pointer(view.frame.anchor("1:板6"))
	await _take("03-detail")

func _profile() -> void:
	_start("strong8")
	var total := view.replay.score.duration
	for i: int in 90:
		view.seek_seconds(total*i/90.0)
		await process_frame
	view.seek_seconds(0)
	view.set_speed(2)
	view.play()
	view.set_process(false)
	await _measure(ceili(total*30),false)
	if view.clock < total - 0.001:
		push_error("未播放到末尾")
	await _measure(420,true)
	await RenderingServer.frame_post_draw
	print("计时后读回视口 ",target.get_texture().get_image().get_size())

## 分段量：第八晚和别的晚各放一整场（1 倍速、每帧 1/60 秒），每帧取 FrameCost 各段（毫秒）和整帧墙钟，
## 打各段的 p50 / p95 / 合计。量第八晚为什么重。
const PARTS_LABELS := ["day5-0","day8-0","strong8"]

func _parts() -> void:
	FrameCost.enabled = true
	for label: String in PARTS_LABELS:
		_start(label)
		view.set_speed(1)
		view.play()
		view.set_process(false)
		var table := {}
		var walls := PackedFloat64Array()
		var total := view.replay.score.duration
		await process_frame
		FrameCost.take()
		var last := Time.get_ticks_usec()
		var n := 0
		while view.clock < total - 0.001 and n < 2400:
			view._process(1.0/60)
			await process_frame
			var now := Time.get_ticks_usec()
			walls.append((now-last)*0.001)
			last = now
			var parts := FrameCost.take()
			for k: String in parts:
				if not table.has(k):
					table[k] = PackedFloat64Array()
					table[k].resize(n)
				table[k].append(float(parts[k]))
			for k: String in table:
				if table[k].size() < n+1:
					table[k].append(0.0)
			n += 1
		walls.sort()
		print("PARTS %s frames=%d wall p50 %.2f p95 %.2f" % [label,n,walls[walls.size()/2],walls[int(walls.size()*0.95)]])
		var keys: Array = table.keys()
		keys.sort()
		for k: String in keys:
			var a: PackedFloat64Array = table[k]
			var sum := 0.0
			for v: float in a:
				sum += v
			a.sort()
			print("  %-8s p50 %6.2f p95 %6.2f avg %6.2f" % [k,a[a.size()/2],a[int(a.size()*0.95)],sum/maxi(1,a.size())])
	FrameCost.enabled = false

func _measure(count: int, random_seek: bool) -> void:
	var stats := PackedFloat64Array()
	var logic := PackedFloat64Array()
	var last := Time.get_ticks_usec()
	for i: int in count:
		var start := Time.get_ticks_usec()
		if random_seek:
			view.seek_seconds(view.replay.score.duration * fposmod(i*0.38619,1.0))
		else:
			view._process(1.0/60)
		var finish := Time.get_ticks_usec()
		await process_frame
		var now := Time.get_ticks_usec()
		stats.append((now-last)*0.001)
		logic.append((finish-start)*0.001)
		last = now
	stats.sort()
	logic.sort()
	print("PROFILE ", "seek" if random_seek else "play", " frames=", stats.size(),
		" frame_ms=",_quantiles(stats)," sample_ms=",_quantiles(logic))

func _quantiles(sorted: PackedFloat64Array) -> String:
	var n := sorted.size()-1
	return "p50 %.3f p95 %.3f p99 %.3f max %.3f" % [sorted[roundi(n*0.50)],
		sorted[roundi(n*0.95)],sorted[roundi(n*0.99)],sorted[-1]]

## 第 7 条验收：day1、day3、day8 各取块最多的一刻；day8 另铺两边板材、加钉，取块、气、钉、牌子同时在的一刻。
func _piles() -> void:
	for label: String in ["day1-1","day3-1"]:
		_start(label)
		await _busiest(label,false)
	rec = _full_night()
	assert(view.setup(rec.me,rec.foe,rec.log,rec.cards,rec.opts))
	view.playing = true
	view.set_process(false)
	await _busiest("day8-full",true)

func _busiest(label: String, everything: bool) -> void:
	var best := -1.0
	var pick := 0
	var table := view.replay.score
	for i: int in table.events.size():
		view.seek_event(i)
		var f := view.frame
		var gas := 0
		for key: String in f.piles:
			gas += int(key[4]=="气")
		var pins := 0
		for key: String in f.state.pins:
			pins += int(int(f.state.pins[key])>0)
		var score := f.piles.size()*10.0+(minf(gas,1)+minf(pins,1)+minf(f.state.arms.size(),1))*(30.0 if everything else 1.0)
		if score>best:
			best = score
			pick = i
	view.seek_event(pick)
	var f := view.frame
	print(label," 块 ",f.piles.size()," 钉 ",f.state.pins," 臂 ",f.state.arms," 堆 ",f.piles.keys())
	await _take(label)
	f.alt = true
	view._redraw()
	await _take(label+"-alt")
	f.alt = false
	view._redraw()

func _full_night() -> Dictionary:
	return Linked.full_night(cards)

## 15 第五节：收场画在战斗画面上。
## 第六轮试玩：第八晚钉子读数（开场、崩第一根前后）、块掉下板和「没成」的人话。
func _p6() -> void:
	_start("nails")
	await _moment("01-nails-start",mini(40,rec.log.size()-1),0.5)
	var pop := _find("崩")
	if pop > 0:
		await _moment("02-nails-before",pop-1,0.9)
		await _moment("03-nails-after",pop,0.6)
	for label: String in ["day8-1","strong8","day5-1"]:
		_start(label)
		for event: Dictionary in rec.log:
			if event.k == "减" and str(event.get("x",{}).get("how","")) == "滚":
				await _moment("04-roll-"+label,int(event.i),0.5)
				break
		for event: Dictionary in rec.log:
			if event.k == "没成":
				await _moment("05-miss-"+label,int(event.i),0.4)
				break
	for label: String in ["planks","day8-1","strong8"]:
		_start(label)
		for event: Dictionary in rec.log:
			if str(event.get("s","")) in view.replay.planks and not event.k in ["应","响","没成","到头"] and int(event.get("t",0)) > 0:
				await _moment("06-plank-"+label,int(event.i),0.5)
				break

func _outcome() -> void:
	_start("day3-1")
	view.seek_seconds(view.replay.score.duration)
	view.show_outcome({"winner":0,"gain":{"money":3,"items":[{"name":"Magnifying Glass"}]},"high":1})
	await _take("win")
	view.show_outcome({"winner":1,"gain":{},"high":2})
	await _take("lose")
	view.show_outcome({"winner":1,"gain":{},"lives":0,"kind":"night","last":true,"tip":"1 nail left. Be 1150 heavier to pop it.\nYour biggest lead was 918 at 22s."})
	await _take("lose-last")
	view.show_outcome({"winner":1,"gain":{},"lives":1,"kind":"night","tip":"Try Sandwich in slot 8 (Outer ×3).\nIts pieces landed in the middle (×2)."})
	await _take("lose-tip-move")
	view.show_outcome({"winner":1,"gain":{},"lives":2,"kind":"wild","tip":"Find another Level 3 Brick. Merge them to get Level 4.\nTheir Paddle dropped 1212 weight. Your Brick dropped 441."})
	await _take("lose-tip-level")
	view.show_outcome({"winner":1,"gain":{},"lives":1,"kind":"night","foe_say":{"show":"Bell","text":"One tap and I knew your Wooden Egg was empty. Bring it back full and I will tap it again!"},"tip":"Try merging your two Bows."})
	await _take("lose-tip-merge")
	view.show_outcome({"winner":0,"gain":{"money":3},"lives":2,"kind":"night","next_last":true})
	await _take("win-seventh")
