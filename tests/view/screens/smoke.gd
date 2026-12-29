extends SceneTree
const Screen := preload("res://src/view/screens/screen.gd")

const Samples := preload("res://tests/view/screens/samples.gd")

var glyphs := FontFile.new()
var coverage: Dictionary = {}

func _initialize() -> void:
	if glyphs.load_dynamic_font("res://assets/font/LilitaOne-Regular.ttf") != OK:
		printerr("无法打开标题字库")
		quit(1)
		return
	run.call_deferred()

func render_target(folder: String) -> Viewport:
	if folder == "":
		return root
	# Windows 把超过桌面的窗口夹小。保持窗口在独立桌面，用真正的目标像素数画子视口。
	var dims: PackedStringArray = folder.get_file().get_slice("-",0).split("x")
	var pixels := Vector2i(int(dims[0]),int(dims[1]))
	var vp := SubViewport.new()
	vp.size = pixels
	vp.size_2d_override = Vector2i(roundi(1080.0*pixels.x/pixels.y),1080)
	vp.size_2d_override_stretch = true
	vp.msaa_2d = root.msaa_2d
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	return vp

func underlay(vp: Viewport, large: bool) -> Screen:
	var shop: Screen = load("res://src/view/screens/shop.tscn").instantiate()
	vp.add_child(shop)
	shop.motion = 0
	shop.large = large
	shop.show_view(Samples.data("shop"))
	return shop

func run() -> void:
	var bad: int = 0
	Screen.guard_seconds = 0.0   # 截图时按样例的步骤连点；换屏 0.4 秒的防护另有检查，这里不拦（有窗口时也一样）
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.has("--data"):
		var at := args.find("--data")
		args.remove_at(at+1)
		args.remove_at(at)
	var folder: String = ""
	if not args.is_empty() and args[0].begins_with("@"):
		folder = args[0].substr(1)
		args.remove_at(0)
	if args.has("--large"):
		args.remove_at(args.find("--large"))
	if args.has("--real"):
		args = PackedStringArray(load("res://tests/view/screens/real.gd").get_script_constant_map().PAGES)
	if args.is_empty():
		args = PackedStringArray(Samples.FIRST + Samples.EXTRA + Samples.REST)
	var vp: Viewport = render_target(folder)
	for n: String in args:
		var view: Dictionary = Samples.data(n)
		var base: Screen
		var big: bool = folder.ends_with("-large") or OS.get_cmdline_user_args().has("--large")
		if n == "pause-shop":
			base = underlay(vp,big)
		var page: Screen = load("res://src/view/screens/"+view.phase+".tscn").instantiate()
		vp.add_child(page)
		page.motion = 0
		page.show_view(view)
		page.turn = 0
		page.large = big
		await process_frame
		await process_frame
		bad += await interact_sample(page,n)
		print(n," zones=",page.zones.size()," labels=",page.audit.size())
		bad += inspect_layout(n,page)
		bad += old_words(n,page)
		if page.zones.is_empty():
			quit(1)
			return
		if folder != "":
			await RenderingServer.frame_post_draw
			if vp.get_texture().get_image().save_png(folder.path_join(n+".png")) != OK:
				bad += 1
		page.free()
		if base != null:
			base.free()
	print("PASS" if not bad else "FAIL %d" % bad)
	quit(1 if bad else 0)

## 名词解释一页一页往后翻，直到这个词的热区出现；翻满一圈还没有就停（调用处会报「缺少」）。
func turn_to(page: Screen, id: String) -> void:
	var book: Variant = page.get("book")
	var total: int = int(book.pages()) if book != null else 0
	for i: int in total:
		if not page.zone(id).is_empty() or page.zone("wpage_next").is_empty():
			return
		page.point_at(page.zone("wpage_next").rect.get_center())
		page.click(true)
		page.click(false)
		await process_frame
		await process_frame

func interact_sample(page: Screen, n: String) -> int:
	# 真局画面可能先摆着前一步的剧情后续台词（top.news）；这里查的是底下那页，台词由 news.gd 查。
	if page.overlay in ["news","morning"] and not n.begins_with("news-") and not n.begins_with("morning") and not Samples.actions(n).is_empty():
		page.news_index = page.news.size()-1
		page.open_panel("")
		await process_frame
	if n in ["title-start","title-dip","title-fill"]:
		page.set("elapsed",{"title-start":0.18,"title-dip":1.56,"title-fill":3.75}[n])
		page.queue_redraw()
		await process_frame
		await process_frame
	for command: String in Samples.actions(n):
		if command.begins_with("^"):
			# 停在第 N 个登记了悬停说明的小图标上（截图看悬停说明）
			var all: Array = page.tips+page.more_tips()
			var k: int = int(command.substr(1))
			if k < all.size():
				page.point_at(all[k].rect.get_center())
			await process_frame
			await process_frame
			continue
		if command.begins_with("?"):
			# 名词解释里的词：从当前页往后翻，翻遍所有页去找，不写死在第几页
			command = "@"+command.substr(1)
			await turn_to(page,command.substr(1))
		var id: String = command.trim_prefix("@").trim_prefix("~")
		if page.zone(id).is_empty():
			print(n," 缺少 ",id)
			return 1
		page.point_at(page.zone(id).rect.get_center())
		if command.begins_with("~"):
			page.click(true)
			page.point_at(page.pointer+Vector2(17,0))
		elif not command.begins_with("@"):
			page.click(true)
			page.click(false)
		await process_frame
		await process_frame
	if n == "rejected":
		page.show_error("「浆糊罐」里面要存东西，放不进别的物品")
		await process_frame
		await process_frame
	return 0

## 样例画面上不许再有 15 号换词表左边那些旧写法（17 之后样例按引擎和剧情重出，回退了就报）。
const OLD_WORDS := "接满|落方|落圆|瓢|[0-9.]+ ?杯|头一次响|正下方|块不够|近段|梢段|糊住|盖住|钉住|舀|合档|背囊|板材|弯法|升档"   # 居民对白里的「表决」是剧情原话，不查
func old_words(n: String, page: Screen) -> int:
	var re := RegEx.create_from_string(OLD_WORDS)
	var texts: Array = page.audit.map(func(e: Dictionary) -> String: return str(e.text))
	var peek: Variant = page.get("peek")
	if peek != null and peek.visible:
		texts.append_array(peek.audit.map(func(e: Dictionary) -> String: return str(e.text)))
	var bad: int = 0
	for t: String in texts:
		var m: RegExMatch = re.search(t)
		if m != null:
			print(n," 旧写法「",m.get_string(),"」：",t)
			bad += 1
	return bad

func inspect_layout(n: String, page: Screen) -> int:
	var bad: int = 0
	if page.guiding() and page.zone(page.guided_zone()).is_empty():
		print(n," 找不到引导目标 ",page.guide.point)
		bad += 1
	if page.view.phase == "event":
		var actor: Rect2 = page.get("actor_rect")
		var distant: Rect2 = preload("res://src/view/screens/scenery.gd").distant
		var cover: float = actor.intersection(distant).get_area()/distant.get_area()
		if cover > 1.0/3.0:
			print(n," 居民遮住远处的板 ",cover)
			bad += 1
	var bounds := Rect2(0,0,1920,1080)
	var labels: Array[Dictionary] = page.audit.duplicate()
	var ids: Dictionary = {}
	for z: Dictionary in page.zones:
		if ids.has(z.id) or not bounds.encloses(z.rect):
			print(n," 重复或越界热区 ",z.id," ",z.rect)
			bad += 1
		ids[z.id] = true
	if page.get("peek") != null and page.get("peek").visible:
		bad += inspect_reading(n,page,labels)
	if page.front.visible:
		labels.append_array(page.front.audit)
	if page.plate.visible:
		labels.append_array(page.plate.audit)
	for i: int in labels.size():
		var a: Dictionary = labels[i]
		if a.cut:
			for ch: String in a.text:
				if not coverage.has(ch):
					coverage[ch] = glyphs.has_char(ch.unicode_at(0))
				if not coverage[ch]:
					print(n," 刻字缺字 ",ch," / ",a.text)
					bad += 1
		if not bounds.encloses(a.rect) or not a.box.grow(1).encloses(a.rect):
			print(n," 超出 ",a.text,"  ",a.rect,"  限 ",a.box)
			bad += 1
		for j: int in i:
			var b: Dictionary = labels[j]
			if (a.layer == b.layer or a.layer == 4) and a.rect.intersects(b.rect):
				print(n," 重叠 ",a.text," / ",b.text)
				bad += 1
	return bad

func inspect_reading(n: String, page: Screen, labels: Array[Dictionary]) -> int:
	var bad: int = 0
	var note: Variant = page.get("peek")
	labels.append_array(note.audit)
	if note.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		print(n," 说明栏接收指针")
		bad += 1
	for z: Dictionary in page.zones:
		if note.panel.intersects(z.rect):
			print(n," 说明栏挡住 ",z.id," ",note.panel," ",z.rect)
			bad += 1
	return bad
