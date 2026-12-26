extends SceneTree
## 把引擎自带的许可全文写出来：Godot 本身（MIT）和它打包进去的第三方组件。
## 用法：godot --headless --path . -s res://tools/export/licenses.gd -- <输出目录>

func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var f := FileAccess.open(out.path_join("Godot-Engine.txt"), FileAccess.WRITE)
	f.store_string("Godot Engine %s\n\n%s\n" % [Engine.get_version_info().string, Engine.get_license_text()])
	f.close()
	var parts := PackedStringArray()
	for info: Dictionary in Engine.get_copyright_info():
		parts.append("== %s ==" % info.name)
		for p: Dictionary in info.parts:
			parts.append("  文件：%s" % ", ".join(p.files))
			parts.append("  版权：%s" % "; ".join(p.copyright))
			parts.append("  许可：%s" % p.license)
		parts.append("")
	parts.append("\n==== 许可全文 ====\n")
	var texts: Dictionary = Engine.get_license_info()
	for k: String in texts:
		parts.append("== %s ==\n%s\n" % [k, texts[k]])
	f = FileAccess.open(out.path_join("Godot-third-party.txt"), FileAccess.WRITE)
	f.store_string("\n".join(parts))
	f.close()
	print("LICENSES_DONE ", texts.size())
	quit()
