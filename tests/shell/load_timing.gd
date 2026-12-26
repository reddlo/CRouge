extends Node
## 内存实验：几种载场景大图的办法各做八次，记进程时间，对照外面量到的工作集。
const Art := preload("res://src/view/common/item_art.gd")
var keep: Array = []

func _mem() -> String:
	return "t=%d tex %.0f" % [Time.get_ticks_msec(), Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0]

func _pause(sec: float) -> void:
	var end := Time.get_ticks_msec() + int(sec * 1000)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame

func run(only: String = "") -> void:
	var names := ["dangzhong", "dangzhong-late", "shaichang", "shaichang-late", "shuikou", "shuikou-late", "banfeng", "banfeng-late"]
	await _pause(2)
	print("TIMING 开始 ", _mem())
	for mode: String in ([only] if only != "" else ["readback_only", "half_keep", "full_keep"]):
		for n: String in names:
			var p := "res://assets/art/scenes/%s.png" % n
			match mode:
				"readback_only":
					var t: Texture2D = ResourceLoader.load(p, "", ResourceLoader.CACHE_MODE_IGNORE)
					var img := t.get_image()
					img = null
					t = null
				"half_keep":
					keep.append(Art._load_fit(p, true))
				"full_keep":
					keep.append(ResourceLoader.load(p, "", ResourceLoader.CACHE_MODE_IGNORE))
				"full_drop":
					var t3: Texture2D = ResourceLoader.load(p, "", ResourceLoader.CACHE_MODE_IGNORE)
					t3 = null
				"portrait_feet":
					var t4: Texture2D = load("res://assets/art/characters/%s/idle.png" % ["aigeer", "biehuang", "chengzhe", "aigeer", "biehuang", "chengzhe", "aigeer", "biehuang"][names.find(n)])
					var im := t4.get_image()
					keep.append(t4)
			await get_tree().process_frame
		print("TIMING ", mode, " 完 ", _mem())
		await _pause(3)
		if mode == "half_keep":
			keep.clear()
			await _pause(3)
			print("TIMING 清掉 ", _mem())
