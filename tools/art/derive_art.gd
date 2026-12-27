extends SceneTree
## 打包前算好图上的几样东西，写进 assets/art/derived.json（运行时 ArtDerived 读）：
## 物品图（不透明外框、24×24 透明格、外形轮廓）、肚子遮罩（外框，取左右沿）、居民立绘（外框，算脚底）。
## 跟运行时同一套算法（ItemView.used_image / alpha_image / ring_image），读的是源 PNG，不经过显卡。
##   godot --headless --path . -s res://tools/art/derive_art.gd
## 换了图要重跑；tests 里有一条查这份跟图对不对得上（数量、时间戳）。

const ItemView := preload("res://src/view/common/item_view.gd")
const OUT := "res://assets/art/derived.bin"
const Event := preload("res://src/view/screens/event.gd")

func _initialize() -> void:
	var index := {}
	var blob := PackedByteArray()
	var n := 0
	for dir: String in ["res://assets/art/items/", "res://assets/art/characters/"]:
		for sub: String in DirAccess.get_directories_at(dir):
			for f: String in DirAccess.get_files_at(dir + sub):
				if not f.ends_with(".png"):
					continue
				var path := dir + sub + "/" + f
				if f.ends_with("-cuts.png") or f.begins_with("paper-"):
					continue
				var img := Image.load_from_file(ProjectSettings.globalize_path(path))
				if img == null or img.is_empty():
					continue
				var px: Variant = img.get_used_rect() if dir.ends_with("characters/") else null   # 立绘按整像素记（算脚底，跟当场算的一样）
				var art := dir.ends_with("items/") and not f.contains("-")
				var row := ArtDerived.pack(ItemView.used_image(img), px, ItemView.alpha_image(img) if art else null, ItemView.ring_image(img) if art else null)
				index[path] = [blob.size(), row.size()]
				blob.append_array(row)
				n += 1
	n += _papers()
	var head := JSON.stringify(index).to_utf8_buffer()
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_32(head.size())
	f.store_buffer(head)
	f.store_buffer(blob)
	f.close()
	print("DERIVE_DONE %d 张" % n)
	quit()

## 事件里居民的剪纸边：每个居民每个姿态一张（框的大小写在文件名里，跟当场算的一模一样）。
func _papers() -> int:
	var root := "res://assets/art/characters/"
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(root + "meta.json"))
	var who_of := {}
	for who: String in meta.get("names", {}):
		who_of[str(meta.names[who])] = who
	var n := 0
	for id: String in meta.get("poses", {}):
		var poses: Dictionary = meta.poses[id]
		for f: String in DirAccess.get_files_at(root + id):
			if f.begins_with("paper-"):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(root + id + "/" + f))
		for f: String in DirAccess.get_files_at(root + id):
			if not f.ends_with(".png") or f.contains("-"):
				continue
			var state := f.get_basename()
			if bool(poses.get(state, poses.get("idle", {})).get("v3", false)):
				continue   # 新画风立绘自带粗轮廓，事件里不垫剪纸白边（event.cast_member 的 fresh）
			var img := Image.load_from_file(ProjectSettings.globalize_path(root + id + "/" + f))
			if img == null or img.is_empty():
				continue
			var b: Array = poses.get(state, poses.get("idle", {})).get("bounds", [])
			var src := Rect2(b[0], b[1], b[2] - b[0], b[3] - b[1]) if b.size() == 4 else Rect2(Vector2.ZERO, img.get_size())
			var extent := Vector2i(Event.actor_place(str(who_of.get(id, id)), state, src).size.ceil())
			var paper: Image = Event.paper_image(img, src, extent)
			paper.save_png(ProjectSettings.globalize_path("%s%s/paper-%s-%dx%d.png" % [root, id, state, extent.x, extent.y]))
			n += 1
	return n
