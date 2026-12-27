extends SceneTree
## 核对游戏实际加载的贴图和 assets 里的 png 是否一样。
## godot --headless --path . -s res://art/src/items/v3/tex_check.gd -- 编号 编号 ... [dir:res://assets/art/marks/planks ...]
## 每件四级的主图逐张比：load() 拿到的（导入缓存）对 Image.load_from_file()（文件本身），平均每像素差超过 1 就算失败。


func _initialize() -> void:
	var bad := 0
	var n := 0
	var paths: Array[String] = []
	for key in OS.get_cmdline_user_args():
		if key.begins_with("dir:"):  # dir:res://assets/art/marks/planks —— 目录里全部 png
			var dir := key.trim_prefix("dir:")
			for f in DirAccess.get_files_at(dir):
				if f.ends_with(".png"):
					paths.append(dir.path_join(f))
			continue
		for i in 4:
			for suffix in ["", "-belly"]:
				paths.append("res://assets/art/items/%s/%d%s.png" % [key, i, suffix])
	if true:
		for path in paths:
			if true:
				var md5_ok := _md5_ok(path)
				if not md5_ok:
					print("TEX_FAIL 导入缓存记的源文件 md5 和文件不一样（没重新导入） ", path)
					bad += 1
					continue
				var tex: Texture2D = load(path)
				var file := Image.load_from_file(ProjectSettings.globalize_path(path))
				if tex == null or file == null:
					print("TEX_FAIL 读不到 ", path)
					bad += 1
					continue
				var img := tex.get_image()
				if img.is_compressed():
					img.decompress()
				img.clear_mipmaps()
				file.clear_mipmaps()
				img.convert(Image.FORMAT_RGBA8)
				file.convert(Image.FORMAT_RGBA8)
				n += 1
				if img.get_size() != file.get_size():
					print("TEX_FAIL 尺寸不同 ", path, " ", img.get_size(), " ", file.get_size())
					bad += 1
					continue
				var a := img.get_data()
				var b := file.get_data()
				# 导入时会改全透明像素的颜色（fix_alpha_border），只比文件里不透明的像素
				var diff := 0
				var cnt := 0
				for j in range(0, mini(a.size(), b.size()) - 3, 4 * 5):
					if b[j + 3] == 0:
						continue
					cnt += 1
					for c in 4:
						diff += absi(a[j + c] - b[j + c])
				var mean := float(diff) / maxf(1.0, cnt * 4.0)
				if mean > 1.0:
					print("TEX_FAIL 游戏里的贴图和文件不一样（导入缓存是旧的） ", path, " 平均差 ", snappedf(mean, 0.01))
					bad += 1
	print("TEX_OK=%d TEX_BAD=%d" % [n, bad])
	quit(1 if bad else 0)


func _md5_ok(path: String) -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(path + ".import") != OK:
		return false
	var dest: String = str(cfg.get_value("remap", "path", ""))
	var rec := ConfigFile.new()
	if rec.load(dest.get_basename() + ".md5") != OK:
		return false
	return str(rec.get_value("", "source_md5", "")) == FileAccess.get_md5(path)
