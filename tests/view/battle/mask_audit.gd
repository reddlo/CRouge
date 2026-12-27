extends SceneTree
## 旧遮罩体检（20 号文档第四节接全部物品时）：每件每级的肚子遮罩，
## 「切碎」＝成形的块（不小于总面积 2%）有两块以上，最小一块不到最大一块的 15%；「碎渣」＝零星小块四粒以上；
## 「露边」＝遮罩上有水、底图那里却是透明或墨色的像素占遮罩的比例（shader 只换纸色，这里看画出来会不会缺一块）。
## 写进参数给的文件，一行一件。
const Art := preload("res://src/view/common/item_art.gd")

func _initialize() -> void:
	var out := str(OS.get_cmdline_user_args()[0]) if not OS.get_cmdline_user_args().is_empty() else "user://mask_audit.txt"
	var lines := PackedStringArray()
	var seen := {}
	var ids: Array = RunData.items().keys()
	ids.sort()
	var checked := 0
	for id: String in ids:
		for tier: int in 4:
			var art := Art.get_art({"id": id, "tier": tier})
			if art.is_empty():
				continue
			var key := "%s#%d" % [art.mask.resource_path, art.mask.get_instance_id()]
			if seen.has(key):
				continue
			seen[key] = true
			checked += 1
			var mask: Image = art.mask.get_image()
			var base: Image = art.base.get_image()
			for img: Image in [mask, base]:
				if img.is_compressed():
					img.decompress()
			var small := mask.duplicate()
			small.resize(mask.get_width() / 4, mask.get_height() / 4, Image.INTERPOLATE_NEAREST)
			var bsmall := base.duplicate()
			bsmall.resize(small.get_width(), small.get_height(), Image.INTERPOLATE_NEAREST)
			var parts: Array = _parts(small)
			var inside := 0
			var leak := 0
			for y: int in small.get_height():
				for x: int in small.get_width():
					if small.get_pixel(x, y).a < 0.5:
						continue
					inside += 1
					var b: Color = bsmall.get_pixel(x, y)
					if b.a < 0.5 or minf(b.r, minf(b.g, b.b)) < 0.55:
						leak += 1
			var notes := PackedStringArray()
			var total := 0
			for n: int in parts:
				total += n
			var big: Array = parts.filter(func(n: int) -> bool: return n >= maxi(20, roundi(total * 0.02)))
			var crumbs := parts.size() - big.size()
			if big.size() >= 2 and float(big.min()) < 0.15 * float(big.max()):
				notes.append("切碎：%d 块成形的，最小的只有最大的 %d%%" % [big.size(), roundi(100.0 * float(big.min()) / float(big.max()))])
			if crumbs >= 4:
				notes.append("碎渣：%d 粒零星小块（水会成点露出来）" % crumbs)
			var share := float(leak) / maxf(1, inside)
			if share > 0.25:
				notes.append("露边：遮罩里 %d%% 落在透明或墨色上" % roundi(share * 100))
			if inside == 0:
				notes.append("遮罩是空的")
			if not notes.is_empty():
				lines.append("%s %d级（%s）：%s" % [id, tier + 1, str(art.mask.resource_path).get_file(), "；".join(notes)])
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string("查了 %d 张遮罩，有问题的 %d 张\n%s\n" % [checked, lines.size(), "\n".join(lines)])
	f.close()
	print("MASK_AUDIT 查了 %d 张，有问题的 %d 张" % [checked, lines.size()])
	quit()

## 四连通块的大小。
func _parts(img: Image) -> Array:
	var w := img.get_width()
	var h := img.get_height()
	var done := PackedByteArray()
	done.resize(w * h)
	var sizes: Array = []
	for start: int in w * h:
		if done[start] or img.get_pixel(start % w, start / w).a < 0.5:
			continue
		var stack: Array[int] = [start]
		done[start] = 1
		var n := 0
		while not stack.is_empty():
			var p: int = stack.pop_back()
			n += 1
			var px := p % w
			var py := p / w
			for d: Vector2i in [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)]:
				var qx := px + d.x
				var qy := py + d.y
				if qx < 0 or qy < 0 or qx >= w or qy >= h:
					continue
				var q := qy * w + qx
				if done[q] or img.get_pixel(qx, qy).a < 0.5:
					continue
				done[q] = 1
				stack.append(q)
		sizes.append(n)
	return sizes
