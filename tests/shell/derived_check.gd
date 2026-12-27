extends SceneTree
## 打包前算好的图上数据（assets/art/derived.json、居民剪纸边 paper-*.png）跟图对不对得上：
## 每张物品图、遮罩、立绘都在表里；从源 PNG 现算一遍，外框、透明格、轮廓跟表里的一样；每个居民每个姿态的剪纸边都在、大小对。
## 换了图没重跑 tools/art/derive_art.gd 就过不了。  godot --headless --path . -s res://tests/shell/derived_check.gd

const ItemView := preload("res://src/view/common/item_view.gd")
const Event := preload("res://src/view/screens/event.gd")

var bad: Array[String] = []

func _initialize() -> void:
	ArtDerived.load_now()
	var n := 0
	for dir: String in ["res://assets/art/items/", "res://assets/art/characters/"]:
		for sub: String in DirAccess.get_directories_at(dir):
			for f: String in DirAccess.get_files_at(dir + sub):
				if not f.ends_with(".png") or f.ends_with("-cuts.png") or f.begins_with("paper-"):
					continue
				var path := dir + sub + "/" + f
				var img := Image.load_from_file(ProjectSettings.globalize_path(path))
				n += 1
				var u: Variant = ArtDerived.used(path)
				if u == null:
					_fail("%s 不在表里" % path)
					continue
				var live := ItemView.used_image(img)
				if (u as Rect2).position.distance_to(live.position) > 0.0002 or (u as Rect2).size.distance_to(live.size) > 0.0002:
					_fail("%s 外框不对 %s / %s" % [path, u, live])
				if dir.ends_with("items/") and not f.contains("-"):
					if ArtDerived.alpha(path) != ItemView.alpha_image(img):
						_fail("%s 透明格不对" % path)
					var ring: Array = ArtDerived.ring(path)
					var want: Array = ItemView.ring_image(img)
					if ring.size() != want.size():
						_fail("%s 轮廓块数 %d / %d" % [path, ring.size(), want.size()])
					else:
						for i: int in ring.size():
							var a: PackedVector2Array = ring[i]
							var b: PackedVector2Array = want[i]
							if a.size() != b.size():
								_fail("%s 轮廓点数不对" % path)
								break
							for k: int in a.size():
								if a[k].distance_to(b[k]) > 0.0002:
									_fail("%s 轮廓点偏了" % path)
									break
	n += _papers()
	print("查了 %d 张" % n)
	print("DERIVED_PASS" if bad.is_empty() else "DERIVED_FAIL %d" % bad.size())
	for line: String in bad.slice(0, 20):
		printerr(line)
	quit(0 if bad.is_empty() else 1)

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
			if not f.ends_with(".png") or f.contains("-"):
				continue
			var state := f.get_basename()
			if bool(poses.get(state, poses.get("idle", {})).get("v3", false)):
				continue   # 新画风立绘自带粗轮廓，事件里不垫剪纸白边（event.cast_member 的 fresh）
			var img := Image.load_from_file(ProjectSettings.globalize_path(root + id + "/" + f))
			var b: Array = poses.get(state, poses.get("idle", {})).get("bounds", [])
			var src := Rect2(b[0], b[1], b[2] - b[0], b[3] - b[1]) if b.size() == 4 else Rect2(Vector2.ZERO, img.get_size())
			var extent := Vector2i(Event.actor_place(str(who_of.get(id, id)), state, src).size.ceil())
			var path := "%s%s/paper-%s-%dx%d.png" % [root, id, state, extent.x, extent.y]
			n += 1
			if not FileAccess.file_exists(path):
				_fail("缺剪纸边 %s" % path)
				continue
			var have := Image.load_from_file(ProjectSettings.globalize_path(path))
			var want: Image = Event.paper_image(img, src, extent)
			have.convert(Image.FORMAT_LA8)
			if have.get_data() != want.get_data():
				_fail("剪纸边跟现算的不一样 %s" % path)
	return n

func _fail(why: String) -> void:
	bad.append(why)
