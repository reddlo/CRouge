extends SceneTree
const Screen := preload("res://src/view/screens/screen.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var folder: String = ""
	if not args.is_empty() and args[0].begins_with("@"):
		folder = args[0].substr(1)
		args.remove_at(0)
	if args.is_empty():
		args.append("map")
	for n: String in args:
		var path: String = "res://tests/fixtures/views/"+n+".json"
		var view: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		var page: Screen = load("res://src/view/screens/"+view.phase+".tscn").instantiate()
		root.add_child(page)
		page.show_view(view)
		page.turn = 0
		page.large = folder.ends_with("-large")
		await process_frame
		await process_frame
		print(n," zones=",page.zones.size()," labels=",page.audit.size())
		if page.zones.is_empty():
			quit(1)
			return
		if folder != "":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(folder.path_join(n+".png"))
		page.free()
	print("PASS")
	quit()
