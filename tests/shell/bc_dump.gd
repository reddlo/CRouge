extends Node
## 把场景大图导入后的样子（解压回 RGBA）存成 PNG，和原稿逐像素比。另记显卡认不认 BC7、每层载入多久。

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[1]
	var dir := "res://assets/art/scenes/"
	var rd := RenderingServer.get_rendering_device()
	var bptc := rd != null and rd.texture_is_format_supported_for_usage(RenderingDevice.DATA_FORMAT_BC7_UNORM_BLOCK, RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT)
	print("BC 显卡支持 BC7：", bptc)
	for f: String in DirAccess.get_files_at(dir):
		if not f.ends_with(".png"):
			continue
		var t0 := Time.get_ticks_usec()
		var tex: Texture2D = ResourceLoader.load(dir + f, "", ResourceLoader.CACHE_MODE_IGNORE)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		var img := tex.get_image()
		var fmt := img.get_format()
		if img.is_compressed():
			img.decompress()
		img.clear_mipmaps()
		img.convert(Image.FORMAT_RGBA8)
		img.save_png(out.path_join(f))
		print("BC %s 格式 %d 载入 %.1fms" % [f, fmt, ms])
	print("BC 完")
