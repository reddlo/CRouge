extends SceneTree
## 21 号文档：四种块、每种三个变体都取得到图和轮廓；外线等宽（不随块的大小变）、轮廓够实（不是碎渣）。
const Blocks := preload("res://src/view/battle/block_print.gd")
var bad := PackedStringArray()

func _initialize() -> void:
	var shapes := 0
	for shape: String in ["方","圆","软","气"]:
		for v: int in 3:
			var src := Blocks.source(shape, v)
			var ring: PackedVector2Array = src.outline
			if src.tex == null:
				bad.append("%s 第 %d 个变体没有图" % [shape, v + 1])
				continue
			if ring.size() < 6:
				bad.append("%s 第 %d 个变体取不到轮廓（%d 点）" % [shape, v + 1, ring.size()])
				continue
			var area := absf(Blocks._area(ring))
			if area < 0.2:
				bad.append("%s 第 %d 个变体轮廓只占 %d%%，像碎渣" % [shape, v + 1, roundi(area * 100)])
			shapes += 1
	if Blocks.LINE != 3.0:
		bad.append("外线宽不是 3 个单位（1280 下 2 像素、4K 下 6 像素）")
	for line: String in bad:
		printerr(line)
	print("BLOCK_PASS %d 种块各有图和干净轮廓，外线 3 个单位等宽" % shapes if bad.is_empty() else "BLOCK_FAIL %d" % bad.size())
	quit(0 if bad.is_empty() else 1)
