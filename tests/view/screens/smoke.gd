extends SceneTree
const Screen := preload("res://src/view/screens/screen.gd")

const Samples := preload("res://tests/view/screens/samples.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var bad: int = 0
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var folder: String = ""
	if not args.is_empty() and args[0].begins_with("@"):
		folder = args[0].substr(1)
		args.remove_at(0)
	if args.has("--large"):
		args.remove_at(args.find("--large"))
	if args.is_empty():
		args = PackedStringArray(Samples.FIRST + Samples.EXTRA)
	for n: String in args:
		var view: Dictionary = Samples.data(n)
		var page: Screen = load("res://src/view/screens/"+view.phase+".tscn").instantiate()
		root.add_child(page)
		page.show_view(view)
		page.turn = 0
		page.large = folder.ends_with("-large") or OS.get_cmdline_user_args().has("--large")
		await process_frame
		await process_frame
		for command: String in Samples.actions(n):
			var id: String = command.trim_prefix("@")
			if page.zone(id).is_empty():
				print(n," 缺少 ",id)
				bad += 1
				break
			page.point_at(page.zone(id).rect.get_center())
			if not command.begins_with("@"):
				page.click(true)
				page.click(false)
			await process_frame
			await process_frame
		print(n," zones=",page.zones.size()," labels=",page.audit.size())
		bad += inspect_layout(n,page)
		if page.zones.is_empty():
			quit(1)
			return
		if folder != "":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(folder.path_join(n+".png"))
		page.free()
	print("PASS" if not bad else "FAIL %d" % bad)
	quit(1 if bad else 0)

func inspect_layout(n: String, page: Screen) -> int:
	var bad: int = 0
	var bounds := Rect2(0,0,1920,1080)
	for i: int in page.audit.size():
		var a: Dictionary = page.audit[i]
		if not bounds.encloses(a.rect) or not a.box.grow(1).encloses(a.rect):
			print(n," 超出 ",a.text,"  ",a.rect,"  限 ",a.box)
			bad += 1
		for j: int in i:
			var b: Dictionary = page.audit[j]
			if a.layer == b.layer and a.rect.intersects(b.rect):
				print(n," 重叠 ",a.text," / ",b.text)
				bad += 1
	return bad
