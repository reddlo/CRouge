extends SceneTree
## 打包前把场景大图（assets/art/scenes 和 scenes/v3 里的层）存成 .bc7z（见 src/view/common/packed_art.gd）。
## 从导入结果原样取数据（BC7 + mipmap），只多压一道 zstd：交给显卡的字节跟原来导入的一个不差，包里一层从 10.5 MiB 变三四百 KiB。
## 源 PNG 和导入设置不动；export_presets 里不带场景 PNG，只带 .bc7z。
##   godot --headless --path . --import            # 先导入
##   godot --headless --path . -s res://tools/art/pack_art.gd [--check]
## --check 只查每张 .bc7z 在不在、跟导入结果对不对得上，不写文件（tools/export/release.py 打完包再查一遍）。

const DIRS := ["res://assets/art/scenes/", "res://assets/art/scenes/v3/", "res://assets/art/ui/v3/"]   # ui/v3：白天界面零件（统筹 12-28）


func _initialize() -> void:
	var check := "--check" in OS.get_cmdline_user_args() or "--check" in OS.get_cmdline_args()
	var bad := 0
	var n := 0
	var packed_bytes := 0
	for png: String in sources():
		var image := (load(png) as Texture2D).get_image()
		if image == null or (not image.is_compressed() and not png.ends_with("-belly.png")):
			print("PACK_FAIL 不是显卡压缩导入（scenes 下除了 -belly 遮罩都该是 VRAM 压缩） %s" % png)
			bad += 1
			continue
		var out := PackedArt.packed_path(png)
		if not check and PackedArt.write_image(image, out) != OK:
			print("PACK_FAIL 写不了 %s" % out)
			bad += 1
			continue
		var back := PackedArt.read_image(out)
		if back == null or back.get_data() != image.get_data() or back.get_format() != image.get_format():
			print("PACK_FAIL 读回来跟导入结果不一样 %s" % out)
			bad += 1
			continue
		n += 1
		packed_bytes += FileAccess.get_file_as_bytes(out).size()
	print("PACK_DONE %d 张，共 %.1f MiB，坏 %d" % [n, packed_bytes / 1048576.0, bad])
	quit(1 if bad > 0 else 0)


## 要打包的层：场景目录里的 PNG（画面层是显卡压缩导入的；-belly 遮罩是无损导入、只在内存里读外沿，原样打）。
## 老场景的天和前景有了新画的（scenes/v3，跟 scenery.layer 同一个挑法）就读不到了，不打包。
static func sources() -> Array:
	var out: Array = []
	for dir: String in DIRS:
		for f: String in DirAccess.get_files_at(dir):
			if f.ends_with(".png") and not replaced(dir, f) and FileAccess.file_exists(dir + f + ".import"):
				out.append(dir + f)
	return out


## 老场景这一层已经被 scenes/v3 换掉了（天、前景换；水层照旧用老的）。
static func replaced(dir: String, f: String) -> bool:
	if dir.ends_with("/v3/"):
		return false
	var name := f.get_basename()
	if name.ends_with("-water") or name.ends_with("-belly"):
		return false
	var tail := "-sky" if name.ends_with("-sky") else ""
	var key := name.trim_suffix(tail).trim_suffix("-late")
	return FileAccess.file_exists(dir + "v3/" + key + tail + ".png")
