extends SceneTree
## 块的轮廓打包前算好（day9 验收：第一次落某种块那一帧当场描轮廓，battle/d4 一帧 125 毫秒）。
## 查三样：outlines.res 十二张都在；跟当场描的一个点不差（图换了没重跑工具就红）；
## 从空缓存起把十二张都取一遍，一张都不当场描（旧写法每张都当场描，这里会红）。顺带报每张第一次取用了多久。
const Blocks := preload("res://src/view/battle/block_print.gd")
const FIRST_MAX_MS := 20.0
var bad := 0

func _initialize() -> void:
	var baked: Dictionary = Blocks.baked()
	for key: String in Blocks.KEYS:
		var shape := key.left(1)
		if not baked.has(key):
			bad += 1
			print("没过：outlines.res 缺 %s（跑 tools/art/block_outlines.gd）" % key)
			continue
		var fresh: PackedVector2Array = Blocks.trace(shape, load(Blocks.path_of(shape, int(key.right(1)))))
		if fresh != baked[key]:
			bad += 1
			print("没过：%s 的轮廓跟图对不上（换了图没重跑 tools/art/block_outlines.gd）" % key)
	Blocks._sources.clear()
	Blocks.built = 0
	var slowest := 0.0
	for key: String in Blocks.KEYS:
		var t0 := Time.get_ticks_usec()
		Blocks.source(key.left(1), int(key.right(1)))
		slowest = maxf(slowest, (Time.get_ticks_usec() - t0) / 1000.0)
	if Blocks.built > 0:
		bad += 1
		print("没过：取块的图时当场描了 %d 张轮廓" % Blocks.built)
	print("第一次取一张最慢 %.1f 毫秒（上限 %.0f，只报不拦：图已在资源缓存里时更快）" % [slowest, FIRST_MAX_MS])
	print("OUTLINE_PASS" if bad == 0 else "OUTLINE_FAIL %d" % bad)
	quit(1 if bad else 0)
