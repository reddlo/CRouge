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
	var foe: Variant = b.get("foe")   # 结算页的 foe 只是名字，别的页是整份对手资料
	var loc: Dictionary = foe if foe is Dictionary else b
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
## 天肚子里的雨水（统筹 12-27）：照这张图自己的 sky-belly 遮罩画，不写死坐标。早上浅、傍晚满（跟 depth 走）。
## 遮罩按 240×135 取一行一行的左右沿，缓存在 _belly_rows；天层被竖着拉多长，水跟着拉多长。
static var _belly_rows: Dictionary = {}
const BELLY_COLS := 240
const BELLY_ROWS := 135

func sky_water(c: Control, r: Rect2) -> void:
	_belly_water(c, r, DIR+"v3/"+key.trim_suffix("-late")+"-sky-belly.png", true)

## 前景里的缸、桶（水口那只大缸和两只桶）：同一套，按各自的 belly 遮罩画
func ground_water(c: Control) -> void:
	_belly_water(c, Rect2(0,0,1920,1080), DIR+"v3/"+key.trim_suffix("-late")+"-belly.png", false)

## 水面一条平线：早上到肚子的三成，傍晚到九成（跟 depth 走），轻轻晃；天肚子最低点偶尔掉一滴（统筹 12-27）
func _belly_water(c: Control, r: Rect2, path: String, drip: bool) -> void:
	if not _belly_rows.has(path):
		_belly_rows[path] = _rows_of(path)
	var rows: Array = _belly_rows[path]
	if rows.is_empty():
		return
	var top: float = rows[0][0]
	var bottom: float = rows[-1][0]
	var t: float = Time.get_ticks_msec()/1000.0
	var base_fill: float = 0.6 if key == "title" else 0.3 + 0.6*depth   # 标题不分早晚，固定六成
	var fill: float = clampf(base_fill + 0.012*sin(t*1.7), 0.0, 1.0)
	var level: float = lerpf(bottom, top, fill)
	var row_h: float = r.size.y/BELLY_ROWS
	var line_drawn := false
	for row: Array in rows:
		if row[0] < level:
			continue
		var y: float = r.position.y + row[0]*r.size.y
		for k: int in range(1, row.size(), 2):
			var x0: float = r.position.x + float(row[k])*r.size.x
			var x1: float = r.position.x + float(row[k+1])*r.size.x
			c.draw_rect(Rect2(x0, y, x1-x0, row_h+0.6), Cut.WATER)
			if not line_drawn:
				c.draw_rect(Rect2(x0, y, x1-x0, maxf(2.0,row_h*0.5)), Color("#e3faff"))
		line_drawn = true
	if drip:
		# 最低那一行的正中掉一滴：每 4.5 秒一滴，0.8 秒落完
		var last: Array = rows[-1]
		var mid: float = r.position.x + (float(last[1])+float(last[2]))*0.5*r.size.x
		var phase: float = fmod(t, 4.5)
		if phase < 0.8:
			var y0: float = r.position.y + bottom*r.size.y + row_h
			var drop := Vector2(mid, y0 + phase*phase*260.0)
			c.draw_circle(drop, 6.0, Cut.WATER)
			c.draw_circle(drop, 6.0, Cut.INK, false, 2.0)

static func _rows_of(path: String) -> Array:
	if not ResourceLoader.exists(path) and not FileAccess.file_exists(path):
		return []
	var tex: Texture2D = texture(path)
	if tex == null:
		return []
	var img: Image = tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.resize(BELLY_COLS, BELLY_ROWS, Image.INTERPOLATE_BILINEAR)
	var out: Array = []
	for y: int in BELLY_ROWS:
		var row: Array = [float(y)/BELLY_ROWS]
		var inside := false
		for x: int in BELLY_COLS + 1:
			var on: bool = x < BELLY_COLS and img.get_pixel(x, y).a > 0.5
			if on != inside:
				row.append(float(x)/BELLY_COLS)
				inside = on
		if row.size() > 1:
			out.append(row)
	return out

static var _v3: Dictionary = {}
static func _v3_meta() -> Dictionary:
	if _v3.is_empty() and FileAccess.file_exists(DIR+"v3/meta.json"):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR+"v3/meta.json"))
		_v3 = d.get("scenes",{}) if d is Dictionary else {}
	return _v3

## 天坠的幅度：新场景只拉到 1.25 倍（事件页坠到最低时水面、居民头顶、地标都还看得清，统筹 12-27）；旧图照 meta。
const NEW_SKY_STRETCH := 1.25
func sky_stretch(meta: Dictionary) -> float:
	if is_new():
		return lerpf(1.0, NEW_SKY_STRETCH, depth)
	return lerpf(meta.sky_scale_y[0],meta.sky_scale_y[1],depth)

## 新场景下沿的水（统筹 12-27）：水面一条平线，往下整片水蓝，左右一直铺到画面外（带鱼屏），
## 几道浅色波纹慢慢移，水面下一道略深的倒影带。旧水层不再用。水面高度按张（4K 坐标）。
const WATERLINE := {"title": 1690, "fengkoujia": 1600, "night8_eve": 1600}
const WATERLINE_DEFAULT := 1640

func waterline() -> float:
	return float(WATERLINE.get(key.trim_suffix("-late"), WATERLINE_DEFAULT))*0.5

func new_water(c: Control, margin: Vector2, dy: float = 0.0) -> void:
	var y: float = waterline()+dy
	var left: float = -margin.x-4
	var right: float = 1924+margin.x
	c.draw_rect(Rect2(left,y,right-left,1080+margin.y-y+4),Cut.WATER)
	c.draw_rect(Rect2(left,y+10,right-left,26),Color("#4fc2d3"))   # 倒影带，略深
	var t: float = Time.get_ticks_msec()/1000.0 if Cut.motion > 0 else 0.0
	for i: int in 4:
		var wy: float = y+50+i*44
		if wy > 1080+margin.y:
			break
		var shift: float = fmod(t*(18+i*6)+i*310, 560.0)
		var x: float = left-560+shift
		while x < right:
			c.draw_rect(Rect2(x,wy,180-i*20,5),Color("#e3faff"))
			x += 560
	c.draw_rect(Rect2(left,y-3,right-left,6),Color("#e3faff"))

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
	var k: float = sky_stretch(meta)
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
	var sky_y: float = sky_stretch(meta)
	draw_layer(c,layer(0),Rect2(0,0,1920,1080*sky_y),margin,maxf(ink,0.72))
	sky_water(c,Rect2(0,0,1920,1080*sky_y))

func paint(c: Control, margin: Vector2, ink: float, fixed: bool = true) -> void:
	if key == "" or DisplayServer.get_name() == "headless":
		return
	var meta: Dictionary = table[key]
	var sky_y: float = sky_stretch(meta)
	var water_y: float = lerpf(meta.water_dy[0],meta.water_dy[1],depth)*0.5
	draw_layer(c,layer(0),Rect2(0,0,1920,1080*sky_y),margin,maxf(ink,0.72))
	sky_water(c,Rect2(0,0,1920,1080*sky_y))
	if is_new():
		new_water(c,margin,water_y)
	else:
		draw_layer(c,layer(1),Rect2(0,water_y,1920,1080),margin,maxf(ink,0.63))
	if fixed:
		draw_layer(c,layer(2),Rect2(0,0,1920,1080),margin,ink)
		ground_water(c)

const NEW_CROPS := {"甲": Rect2(740,100,620,560), "乙": Rect2(560,100,620,560)}

# 路口把该处的岸、摊或屋子安在远处那块板上，跟近处的人错开。
func landmark(c: Control, pos: Vector2) -> bool:
	if key == "" or not cache.has(key):
		return false
	# 新分层场景（meta 里写了 layout）：裁主要地标那一块（docs/design/scenes/art.md 第二节「路口裁剪」）
	var layout: String = str(table.get(key,{}).get("layout",""))
	if layout == "" and is_new():
		layout = str(_v3_meta().get(key.trim_suffix("-late"),{}).get("layout",""))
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
	if ResourceLoader.exists(DIR+"v3/dangzhong.png"):
		# 新画风：从中街新图里取远跷跷板那一块（板面 y 830）
		var far: Texture2D = Art.scene(DIR+"v3/dangzhong.png")
		var fsrc := Rect2(2700,540,1050,330)
		var fk: float = width/fsrc.size.x
		c.draw_texture_rect_region(far,Rect2(origin,fsrc.size*fk),fsrc)
		return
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
