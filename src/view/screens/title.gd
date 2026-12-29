extends "res://src/view/screens/screen.gd"
var world := preload("res://src/view/screens/scenery.gd").new()
var saved: bool
var selected: String
var first: bool
var elapsed: float = 0.0

const PIVOT := Vector2(1333,489)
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

## 统筹 12-28：左边三段字底下只留纸色，天只画上沿一道布边；右边示意用战斗的新零件，水用标题的新水面。
func how_to_win() -> void:
	sky(0.63,Vector2(776,15))
	world.new_water(self,margin)
	words(Rect2(70,59,861,160),"How to win",115,INK,true)
	beam(Rect2(69,238,666,21),-8)
	# 试玩四（17 第二节 1）：讲清要比对方重出一截才能装水、装满的桶不会丢。
	words(Rect2(80,303,679,131),"Be heavier than your rival\nto fill your buckets.",45,INK,false,0,2)
	words(Rect2(80,480,673,123),"Fill 3 buckets first to win.\nFull buckets stay full.",40,PLUM,false,0,2)
	words(Rect2(80,642,657,129),"Survive 8 nights. Lose 3 and it ends.",40,INK,false,0,2)
	demonstration()
	button("new",Rect2(82,874,553,132),"Play",{"do":"new","tutorial":true},true,"",48)

## 示意：战斗那架跷跷板缩到 0.6。提手站在我方（右）这头，梢段压一只滚桶；我方沉下去、桶进水，
## 装满一格刻度牌亮一格，满 3 格出「这一晚胜利」，然后抬回来重放。
const DEMO_SCALE := 0.6
const DEMO_PIVOT := Vector2(1340,667)   # 支架脚底刚好没进水面（标题水面 845）
const DEMO_TILT := 0.15   # 我方桶底刚好没进水面一截
const DEMO_ITEM := "guntong"

func demonstration() -> void:
	var t: float = elapsed
	var hit: float = smoothstep(0.37,1.52,t)
	var lift: float = smoothstep(6.1,7.27,t)
	var low: float = hit-lift
	var angle: float = DEMO_TILT*low
	if motion == 2:
		angle += 0.012*sin(smoothstep(1.15,1.98,t)*TAU)
	var water: float = clampf((t-1.39)*0.91,0,3)*(1-lift)
	var base := Transform2D(0.0,Vector2(DEMO_SCALE,DEMO_SCALE),0.0,margin+DEMO_PIVOT)
	Mini.draw(self,base,angle,[water,0.0],3,_demo_load)
	draw_set_transform(margin)
	for side: int in 2:
		var dx: float = (1.0 if side == 0 else -1.0)*Mini.Frame.RADIUS
		scoop_at["You" if side == 0 else "Rival"] = DEMO_PIVOT+Vector2(dx,tan(angle)*dx+23)*DEMO_SCALE
	var mine: Vector2 = scoop_at["You"]
	var water_y: float = world.waterline()
	if mine.y+190*DEMO_SCALE >= water_y-4:
		shape([-112,8,-156,-2,-136,8,-98,16],PAPER,Vector2(mine.x,water_y))
		shape([101,10,171,2,148,14,97,19],PAPER,Vector2(mine.x,water_y))
	if water >= 3.0:
		slab(Rect2(765,183,376,105),GREEN,-9)
		words(Rect2(783,177,339,103),"You win!",42,PAPER,true,1)

## 板上的东西（板的变换里画，x 朝我方、板上沿 y=0）：内侧站提手，梢段压一只真物品。
func _demo_load(plank: Transform2D) -> void:
	draw_set_transform_matrix(plank)
	standing("提手",250,2,380)
	var tex: Texture2D = Art.get_art({"id":DEMO_ITEM}).get("base")
	if tex != null:
		_tight(tex,Rect2(430,-200,260,200))

var scoop_at: Dictionary = {}
