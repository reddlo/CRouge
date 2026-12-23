extends SceneTree
## 开发辅助：启动主场景，等几帧后截图并退出。需要有窗口（不能 --headless）。
## 用法：godot --path . -s res://tools/screenshot.gd -- <输出 png 的绝对路径> [等待帧数]

const DEFAULT_FRAMES := 90


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("用法：godot --path . -s res://tools/screenshot.gd -- <输出.png> [等待帧数]")
		quit(2)
		return
	var output := args[0]
	var frames := int(args[1]) if args.size() > 1 else DEFAULT_FRAMES
	var main_scene: String = ProjectSettings.get_setting("application/run/main_scene")
	change_scene_to_file(main_scene)
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var err := image.save_png(output)
	if err != OK:
		printerr("截图保存失败：%s" % error_string(err))
		quit(1)
		return
	print("截图已保存：%s" % output)
	quit(0)
