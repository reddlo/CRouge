extends "res://src/view/screens/screen.gd"
var world := preload("res://src/view/screens/scenery.gd").new()
var saved: bool
var selected: String

func reset_page() -> void:
	world.still("title")
	saved = body.get("has_save",false)
	selected = "continue" if saved else "new"
	if fresh() and motion > 0:
		set_process(true)

func _process(delta: float) -> void:
	super._process(delta)
	if fresh() and motion > 0:
		rock += delta
		queue_redraw()

func hover(z: Dictionary) -> void:
	if not z.is_empty() and z.why == "":
		selected = z.id

## 开场那页「How to win」的字撤了（23-tutorial）：第一次点 New run 直接进开场小课（lesson.gd），标题一直是标题。
func paint() -> void:
	world.paint(self,margin,1.0)
	if fresh():
		new_title()
	else:
		words(Rect2(68,26,1098,245),"HEAVY END",205,INK,true)
	# 按钮上只写它做什么（「走了」看不懂）。边线直了以后高低错落像没对齐：底边对齐，「新的一局」大一号，其余四个一样大。
	var labels := {"continue":"Continue","new":"New run","seen":"Collection","settings":"Settings","quit":"Quit"}
	var planks: Array[Rect2] = [Rect2(60,913,315,117),Rect2(399,890,440,140),
		Rect2(863,913,315,117),Rect2(1202,913,315,117),Rect2(1541,913,315,117)]
	var i: int = 0
	for id: String in labels:
		var why: String = "No save yet." if id == "continue" and not saved else ""
		slab(planks[i].grow(6),BASE,-3)
		button(id,planks[i],labels[id],{"do":id},selected == id,why,48 if id == "new" else 40)
		i += 1

## 新标题（v3，统筹 12-27）：板连同家当和提手绕支点极慢地一沉一浮（约 1 度，6.5 秒一个来回），
## 沉到底时右边板头碰水，冒一小圈水花；四个字用 logo 那层。关掉动效全部静止。
const V3 := "res://assets/art/scenes/v3/"
var rock: float = 0.0
var _title_meta: Dictionary = {}

func fresh() -> bool:
	return PackedArt.exists(V3+"title-plank.png")

func new_title() -> void:
	if _title_meta.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(V3+"meta.json"))
		_title_meta = d.get("scenes",{}).get("title",{}) if d is Dictionary else {}
	var piv: Array = _title_meta.get("pivot",[1900,1212])
	var pivot := Vector2(piv[0],piv[1])*0.5
	var phase: float = sin(rock*TAU/6.5) if motion > 0 else 0.0
	var angle: float = deg_to_rad(1.0)*phase
	var plank: Texture2D = Art.scene(V3+"title-plank.png")
	if plank != null:
		draw_set_transform(margin+pivot,angle)
		draw_texture_rect(plank,Rect2(-pivot,Vector2(1920,1080)),false)
		draw_set_transform(margin)
	if motion > 0 and phase > 0.92:
		# 右边板头碰水：一小圈水花
		var box: Array = _title_meta.get("plank",[211,488,3573,1831])
		var tip := pivot+(Vector2(box[2],box[3])*0.5-pivot).rotated(angle)
		var k: float = (phase-0.92)/0.08
		for j: int in 5:
			var a: float = PI+j*PI/4
			draw_circle(tip+Vector2(cos(a),sin(a))*(14+30*k),5.0*(1.0-k*0.5),WATER)
	# 沉的那头真的浸进水里：水面以下再盖一层半透明的水
	var wl: float = world.waterline()
	draw_rect(Rect2(-margin.x-4,wl,1928+margin.x*2,1080+margin.y-wl+4),Color(WATER,0.72))
	draw_rect(Rect2(-margin.x-4,wl-3,1928+margin.x*2,6),Color("#e3faff"))
	var logo: Texture2D = Art.scene(V3+"title-logo.png")
	if logo != null:
		draw_texture_rect(logo,Rect2(0,0,1920,1080),false)
