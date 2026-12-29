extends SceneTree
## 战斗里四种块的外形轮廓打包前算好，存成 assets/art/blocks/v3/outlines.res（BlockPrint.trace 同一套算法，点一个不差）。
## 运行时第一次落某种块就不用当场从图上描（一张七到十五毫秒）。换了块的图要重跑；检查（tests/view/battle/outline_check.gd）对着查。
##   godot --headless --path . -s res://tools/art/block_outlines.gd
const Blocks := preload("res://src/view/battle/block_print.gd")

func _initialize() -> void:
	var rings := {}
	for key: String in Blocks.KEYS:
		var shape := key.left(1)
		var tex: Texture2D = load(Blocks.path_of(shape, int(key.right(1))))
		rings[key] = Blocks.trace(shape, tex)
	var res := Resource.new()
	res.set_meta("rings", rings)
	var err := ResourceSaver.save(res, Blocks.OUTLINES)
	print("OUTLINES_DONE %d 张" % rings.size() if err == OK else "OUTLINES_FAIL %d" % err)
	quit(0 if err == OK else 1)
