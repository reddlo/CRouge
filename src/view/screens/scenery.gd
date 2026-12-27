extends RefCounted
## 三张原画共用同一坐标。只拉天的纵向、平移水面，板和岸不随进度动。
const DIR := "res://assets/art/scenes/"
const Cut := preload("res://src/view/common/cut_theme.gd")
const DEFAULTS := {
	"晒两天":"晒场","一肚子":"晒场","响得很":"晒场","隔代":"晒场","撑着":"水口","拿着呢":"水口",
	"漏网":"板缝","别晃":"板缝","两片":"板缝","封口":"封口家"
}
static var table: Dictionary = {}
# meta 给出了板沿。坐标以 1920 宽为基准，实测屋顶在板沿上方 114，桩脚在下方 52。
static var distant := Rect2(1038,492,802,166)
static var cache: Dictionary = {}
static var plain_board: Texture2D
const Art := preload("res://src/view/common/item_art.gd")
var key: String
var depth: float
var start: float
var goal: float
var progress: float = 1.0

func setup(view: Dictionary, motion: int) -> void:
	if table.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR+"meta.json"))
		if not data is Dictionary or not data.get("scenes") is Dictionary:
			push_error(DIR+"meta.json 缺 scenes")
			return
		table = data.scenes
		var plank: Array = data.get("fixed_plank",[])
		if plank.size() == 4:
			var k: float = 1920.0/data["size"][0]
			distant = Rect2(plank[0]*k,plank[1]*k-114,(plank[2]-plank[0])*k,166)
	var top: Dictionary = view.top
	var b: Dictionary = view.body
	var loc: Dictionary = b.get("foe",b)
	var place: String = b.get("place",view.get("place",top.get("place",loc.get("place",""))))
	if place == "" and view.phase == "map":
		place = b.options[0].get("place","")
	if place == "":
		place = DEFAULTS.get(loc.get("who",loc.get("name","")),"当中")
	var next: float = clampf(float(top.get("sky",0)),0,1)
	var late: bool = b.get("late",top.get("late",next >= 0.55))
	var new_key: String = lookup(place,late)
	if key == new_key and goal == next and motion > 0:
		return
	start = depth if key != "" and depth < next else maxf(0,next-0.12)
	key = new_key
	goal = next
	progress = 1 if motion == 0 or start == goal else 0
	depth = goal if progress == 1 else start

func still(id: String) -> void:
	setup({"phase":"still","top":{"sky":0.0},"body":{"place":id,"late":false}},0)
	if not table.has(id):
		push_error(DIR+"meta.json 找不到定格 "+id)
		return
	key = id

func lookup(place: String, late: bool) -> String:
	for k: String in table:
		var d: Dictionary = table[k]
		if d.late == late and (place.begins_with(d.name) or place == k.trim_suffix("-late")):
			return k
	return "dangzhong-late" if late else "dangzhong"

func advance(delta: float, motion: int) -> bool:
	if progress >= 1:
		return false
	progress = minf(1,progress+delta*(0.9 if motion == 2 else 3.5))
	depth = lerpf(start,goal,smoothstep(0,1,progress))
	return progress < 1

static func texture(path: String) -> Texture2D:
	if PackedArt.has(path):
		var packed := PackedArt.load_texture(path)
		if packed:
			return packed
	if Cut.can_load(path):
		return load(path) as Texture2D
	var image := Image.new()
	if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		push_error("读不到场景层 "+path)
		return null
	return ImageTexture.create_from_image(image)

## 场景各层交给 ItemArt 的缓存（最多九层，丢最久没用的）。cache 仍是 {key: [天, 水, 前景]}，只记当前这一组，不再自己囤。
func is_new() -> bool:
	return key != "" and PackedArt.exists(DIR+"v3/"+key.trim_suffix("-late")+".png")

func layer(index: int) -> Texture2D:
	var path: String = DIR+key+["-sky","-water",""][index]+".png"
	# 新画的场景（assets/art/scenes/v3，背景已调淡）先用；水层照旧用老的（新图水由程序画，还没接）
	var fresh: String = DIR+"v3/"+key.trim_suffix("-late")+["-sky","",""][index]+".png"
	if index != 1 and PackedArt.exists(fresh):
		path = fresh
	var tex: Texture2D = Art.scene(path)
	if not cache.has(key):
		cache.clear()
		cache[key] = [null, null, null]
	cache[key][index] = tex
	return tex

# 只截顶栏里的一小片天和远处那块板。水面和前景都不铺到操作面板下面。
func desk(c: Control, bounds: Rect2) -> void:
	if key == "" or DisplayServer.get_name() == "headless":
		return
	var meta: Dictionary = table[key]
	var k: float = lerpf(meta.sky_scale_y[0],meta.sky_scale_y[1],depth)
	var height: float = minf(bounds.size.y,74.0*k)
	var sky := Rect2(bounds.position,Vector2(bounds.size.x,height))
	c.draw_texture_rect_region(layer(0),sky,Rect2(1660,0,2180,1130))
	var width: float = minf(205,bounds.size.x*0.64)
	horizon(c,Vector2(bounds.position.x+7,bounds.end.y-width*0.21-3),width)

## 只画天（路口用：16 分区后水不从场景区中间穿过）。
func paint_sky(c: Control, margin: Vector2, ink: float) -> void:
	if key == "" or DisplayServer.get_name() == "headless":
		return
	var meta: Dictionary = table[key]
	var sky_y: float = lerpf(meta.sky_scale_y[0],meta.sky_scale_y[1],depth)
	draw_layer(c,layer(0),Rect2(0,0,1920,1080*sky_y),margin,maxf(ink,0.72))

func paint(c: Control, margin: Vector2, ink: float, fixed: bool = true) -> void:
	if key == "" or DisplayServer.get_name() == "headless":
		return
	var meta: Dictionary = table[key]
	var sky_y: float = lerpf(meta.sky_scale_y[0],meta.sky_scale_y[1],depth)
	var water_y: float = lerpf(meta.water_dy[0],meta.water_dy[1],depth)*0.5
	draw_layer(c,layer(0),Rect2(0,0,1920,1080*sky_y),margin,maxf(ink,0.72))
	draw_layer(c,layer(1),Rect2(0,water_y,1920,1080),margin,maxf(ink,0.63))
	if fixed:
		draw_layer(c,layer(2),Rect2(0,0,1920,1080),margin,ink)

const NEW_CROPS := {"甲": Rect2(740,100,620,560), "乙": Rect2(560,100,620,560)}

# 路口把该处的岸、摊或屋子安在远处那块板上，跟近处的人错开。
func landmark(c: Control, pos: Vector2) -> bool:
	if key == "" or not cache.has(key):
		return false
	# 新分层场景（meta 里写了 layout）：裁主要地标那一块（docs/design/scenes/art.md 第二节「路口裁剪」）
	var layout: String = str(table.get(key,{}).get("layout",""))
	if layout in NEW_CROPS:
		var r: Rect2 = NEW_CROPS[layout]
		var s: Vector2 = r.size*minf(360/r.size.x,276/r.size.y)
		c.draw_texture_rect_region(layer(2),Rect2(pos-Vector2(0,s.y),s),Rect2(r.position*2,r.size*2))
		return true
	var crop: Rect2 = {
		"shuikou":Rect2(12,372,830,502), "dangzhong":Rect2(0,169,731,499),
		"fengkoujia":Rect2(0,106,1131,965), "shaichang":Rect2(155,117,870,673),
		"banfeng":Rect2(0,0,1180,825)
	}.get(key.trim_suffix("-late"),Rect2(0,0,1110,999))
	var span: Vector2 = crop.size*minf(360/crop.size.x,276/crop.size.y)
	c.draw_texture_rect_region(layer(2),Rect2(pos-Vector2(0,span.y),span),Rect2(crop.position*2,crop.size*2))
	return true

func horizon(c: Control, origin: Vector2, width: float) -> void:
	if not cache.has(key):
		return
	# 五个地点的板坐标一致。标题定格没有遮到板沿的岸、桶或招牌。
	if plain_board == null:
		plain_board = texture(DIR+"title.png")
	var src := Rect2(distant.position*2,distant.size*2)
	var span: Vector2 = distant.size*(width/distant.size.x)
	var w: float = span.x
	var h: float = span.y
	c.shape([-7,h*0.53,w*0.59,h*0.45,w*0.65,-6,w*0.9,-3,w*0.91,h*0.42,
		w+7,h*0.51,w+4,h*0.95,w*0.6,h*1.1,-11,h*0.95],c.BASE,origin)
	c.draw_texture_rect_region(plain_board,Rect2(origin,span),src)

func draw_layer(c: Control, tex: Texture2D, r: Rect2, margin: Vector2, alpha: float) -> void:
	if tex == null:
		return
	var tint := Color(Color.WHITE,alpha)
	c.draw_texture_rect(tex,r,false,tint)
	if margin.x > 0:
		for i: int in 2:
			var src := Rect2(0 if i == 0 else tex.get_width()-2,0,2,tex.get_height())
			var side := Rect2(-margin.x if i == 0 else 1920,r.position.y,margin.x,r.size.y)
			c.draw_texture_rect_region(tex,side,src,tint)
