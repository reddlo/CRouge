extends "res://src/view/screens/screen.gd"
var world := preload("res://src/view/screens/scenery.gd").new()
var saved: bool
var selected: String
var first: bool
var elapsed: float = 0.0

const PIVOT := Vector2(1333,489)
const WATER_Y := 819.0
const LOOP := 7.6

func reset_page() -> void:
	world.still("title")
	saved = body.get("has_save",false)
	selected = "continue" if saved else "new"
	first = body.get("first",false) and not saved
	elapsed = 4.9 if motion == 0 else 0.0
	if (first or fresh()) and motion > 0:
		set_process(true)

func _process(delta: float) -> void:
	super._process(delta)
	if first and motion > 0:
		elapsed = fmod(elapsed+delta,LOOP)
		set_process(true)
	elif fresh() and motion > 0:
		rock += delta
		queue_redraw()

func hover(z: Dictionary) -> void:
	if not z.is_empty() and z.why == "":
		selected = z.id

func back() -> void:
	if first:
		first = false
		focus_id = ""
		queue_redraw()

func paint() -> void:
	if first:
		how_to_win()
		return
	world.paint(self,margin,1.0)
	if fresh():
		new_title()
	else:
		words(Rect2(68,26,1098,245),"沉的那头",205,INK,true)
	# 按钮上只写它做什么（「走了」看不懂）。边线直了以后高低错落像没对齐：底边对齐，「新的一局」大一号，其余四个一样大。
	var labels := {"continue":"继续","new":"新的一局","seen":"图鉴","settings":"设置","quit":"退出游戏"}
	var planks: Array[Rect2] = [Rect2(60,913,315,117),Rect2(399,890,440,140),
		Rect2(863,913,315,117),Rect2(1202,913,315,117),Rect2(1541,913,315,117)]
	var i: int = 0
	for id: String in labels:
		var why: String = "还没有存档" if id == "continue" and not saved else ""
		slab(planks[i].grow(6),BASE,-3)
		button(id,planks[i],labels[id],{"do":id},selected == id,why,48 if id == "new" else 40)
		i += 1

## 新标题（v3，统筹 12-27）：板连同家当和提手绕支点极慢地一沉一浮（约 1 度，6.5 秒一个来回），
## 沉到底时右边板头碰水，冒一小圈水花；四个字用 logo 那层。关掉动效全部静止。
const V3 := "res://assets/art/scenes/v3/"
var rock: float = 0.0
var _title_meta: Dictionary = {}

func fresh() -> bool:
	return ResourceLoader.exists(V3+"title-plank.png")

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

func how_to_win() -> void:
	sky(0.63,Vector2(776,15))
	water(WATER_Y)
	words(Rect2(70,59,861,160),"怎么算赢",115,INK,true)
	beam(Rect2(69,238,666,21),-8)
	# 试玩四（17 第二节 1）：讲清要比对方重出一截才能装水、装满的桶不会丢。
	words(Rect2(80,303,679,131),"我这边要比对方重出一截，\n桶才会沉进水里装水。",45,INK,false,0,2)
	words(Rect2(80,480,673,123),"先装满 3 桶，就赢这一晚。\n装满的桶不会丢。",40,PLUM,false,0,2)
	words(Rect2(80,642,657,129),"一共八晚，输满 3 晚就结束。",40,INK,false,0,2)
	demonstration()
	button("new",Rect2(82,874,553,132),"开始第一天",{"do":"new","tutorial":true},true,"",48)

func demonstration() -> void:
	var t: float = elapsed
	var hit: float = smoothstep(0.37,1.52,t)
	var lift: float = smoothstep(6.1,7.27,t)
	var low: float = hit-lift
	var angle: float = -0.327*low
	if motion == 2:
		angle -= 0.017*sin(smoothstep(1.15,1.98,t)*TAU)
	var water: float = clampf((t-1.39)*0.91,0,3)*(1-lift)
	shape([1076,1083,1308,488,1359,489,1575,1085],INK)
	shape([1277,1083,1333,713,1384,1085],WATER)
	# 14 第 22 条：第一屏和战斗里一样「我」在右——整套示意左右镜像（R(-a)·M = M·R(a)）。
	draw_set_transform(margin+PIVOT,-angle,Vector2(-1,1))
	beam(Rect2(-513,-22,1027,66),0)
	shape([-459,-23,-445,-116,-272,-120,-263,-22],INK)
	shape([-426,-99,-297,-99,-294,-91,-392,-88],PAPER)
	shape([-405,-115,-393,-183,-262,-193,-269,-116],INK)
	shape([-370,-119,-345,-190,-315,-194,-341,-116],GREEN)
	standing("提手",-137,-16,159)
	draw_set_transform(margin)
	var mine := PIVOT+Vector2(400,37).rotated(-angle)
	var theirs := PIVOT+Vector2(-397,37).rotated(-angle)
	scoop(mine,water,true)
	scoop(theirs,0,false)
	if water >= 3.0:
		slab(Rect2(765,183,376,105),GREEN,-9)
		words(Rect2(783,177,339,103),"这一晚胜利",42,PAPER,true,1)

var scoop_at: Dictionary = {}

func scoop(at: Vector2, filled: float, mine: bool) -> void:
	scoop_at["我" if mine else "对方"] = at
	var p := at + Vector2(0,61)
	var plaque: Color = GREEN if mine else PLUM
	draw_line(at-Vector2(28,8),p-Vector2(67,-12),INK,13)
	draw_line(at+Vector2(23,-8),p+Vector2(56,12),INK,14)
	shape([-103,6,94,0,80,169,47,190,-64,184,-88,159],INK,p)
	for j: int in 3:
		var y: float = 120-j*49
		var x: float = 67+j*4
		shape([-x,y,x-4,y-3,x-8,y+39,-x+2,y+40],PAPER,p)
		var f: float = clampf(filled-j,0,1)
		if f > 0:
			var top_y: float = y+39-39*f
			shape([-x,top_y,x-4,top_y-3,x-8,y+39,-x+2,y+40],WATER,p)
	var label := Rect2(at+Vector2(-82,4),Vector2(164,53))
	slab(label,plaque,-4)
	words(label,"我方" if mine else "对方",29,PAPER,true,1)
	if mine and p.y+175 >= WATER_Y:
		shape([-112,8,-156,-2,-136,8,-98,16],PAPER,Vector2(p.x,WATER_Y))
		shape([101,10,171,2,148,14,97,19],PAPER,Vector2(p.x,WATER_Y))
