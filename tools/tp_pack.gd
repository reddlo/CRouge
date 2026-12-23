extends SceneTree
## 把对白和规则数据打乱成 .pack（给试玩副本用；tp_text.gd 读得回来）。
##   godot --headless --no-header --path . -s res://tools/tp_pack.gd -- <输出文件夹>
const T := preload("res://scripts/tp/tp_text.gd")

func _initialize() -> void:
	var out := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	for name in ["lines", "scenario"]:
		var src := FileAccess.get_file_as_string("res://data/tp/%s.json" % name).to_utf8_buffer()
		var key := T.PACK_KEY.to_utf8_buffer()
		for i in src.size():
			src[i] = src[i] ^ key[i % key.size()]
		var f := FileAccess.open(out.path_join(name + ".pack"), FileAccess.WRITE)
		f.store_string(Marshalls.raw_to_base64(src))
	quit(0)
