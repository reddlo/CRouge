extends Control
## 内存实验：字体在很多字号下画一批常用汉字，看工作集涨多少（量好后对照外面记的工作集）。
const Cut := preload("res://src/view/common/cut_theme.gd")
var sizes: Array = []
var text := ""

func run(n_sizes: int, msdf: bool = false) -> void:
	if msdf:
		for fnt: Font in [Cut.body(), Cut.title()]:
			if fnt is FontFile:
				(fnt as FontFile).multichannel_signed_distance_field = true
	var f := FileAccess.open("res://data/story/barks.json", FileAccess.READ)
	text = f.get_as_text().left(4000)
	for i: int in n_sizes:
		sizes.append(16 + i)
	print("FONT 开始 t=%d" % Time.get_ticks_msec())
	for k: int in 3:
		queue_redraw()
		await get_tree().process_frame
	print("FONT 画完 t=%d sizes=%d" % [Time.get_ticks_msec(), sizes.size()])

func _draw() -> void:
	var body: Font = Cut.body()
	var title: Font = Cut.title()
	for i: int in sizes.size():
		draw_string(body, Vector2(0, 30 + i * 5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, sizes[i])
		draw_string(title, Vector2(0, 30 + i * 5), text.left(800), HORIZONTAL_ALIGNMENT_LEFT, -1, sizes[i])
