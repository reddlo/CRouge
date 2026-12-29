class_name BlockPrint
extends RefCounted

const Cut := preload("res://src/view/common/cut_theme.gd")
const Art := preload("res://src/view/common/item_art.gd")
const Frame := preload("res://src/view/battle/battle_frame.gd")
const Parts := preload("res://src/view/battle/battle_parts.gd")

## 绿边一条直口、紫边两道斜口。分量签和板头用同一组刻法。
static func notches(c: CanvasItem, side: int, at: Vector2, size: float) -> void:
	Cut.place(c,at,0,Vector2.ONE*(size/20))
	if side==0:
		Cut.poly(c,[-5,-10,5,-10,5,10,-5,10],Cut.PAPER)
	else:
		Cut.poly(c,[-3,-10,4,-10,-8,10,-14,10],Cut.PAPER)
		Cut.poly(c,[8,-10,14,-10,3,10,-4,10],Cut.PAPER)
	Cut.place(c,Vector2.ZERO)

## 21 号文档：块的图源，assets/art/blocks/v3/<名>-<1..3>.png，每张一块（战斗定稿零件 art/src/battle/v3，由那里的 pack.py 出）。方块、圆球 1:1，泥巴、气泡 2:1。
## 外形轮廓从图的透明边自动取（只留最大的一块），按 0..1 存，画外线用。
const V2 := "res://assets/art/blocks/v3/"
const V2_NAME := {"方":"fang","圆":"yuan","软":"ni","气":"qi"}
const LINE := 3.0        # 外线宽：1920×1080 坐标里 3 个单位 = 1280×720 下 2 像素、4K 下 6 像素，块多大都不变
static var _sources: Dictionary = {}
## 轮廓打包前就算好（tools/art/block_outlines.gd 出 outlines.res，跟当场算的同一套、点一个不差）：
## 当场从图上描轮廓一张要七到十五毫秒，第一次落某种块那一帧会卡一下（day9 验收 battle/d4 一帧 125 毫秒）。
## 文件没有或缺这一张才当场算，built 记当场算了几张（检查看它）。
const OUTLINES := V2 + "outlines.res"
static var _baked: Dictionary = {}
static var _baked_loaded := false
static var built := 0
const KEYS := ["方0","方1","方2","圆0","圆1","圆2","软0","软1","软2","气0","气1","气2"]

static func baked() -> Dictionary:
	if not _baked_loaded:
		_baked_loaded = true
		if ResourceLoader.exists(OUTLINES):
			var res: Resource = load(OUTLINES)
			if res != null and res.has_meta("rings"):
				_baked = res.get_meta("rings")
	return _baked

## 当场描一张的轮廓（打包工具和检查也用这一个）。
static func trace(shape: String, tex: Texture2D) -> PackedVector2Array:
	var ring := _contour(tex, Rect2(Vector2.ZERO, tex.get_size()))
	if shape != "方":
		ring = _smooth(_smooth(ring))   # 描出来的是像素台阶，曲线形状磨两遍，4K 下外线不起毛
	return ring

static func path_of(shape: String, variant: int) -> String:
	return V2 + "%s-%d.png" % [V2_NAME[shape], posmod(variant, 3) + 1]

## 标题空闲时一帧备一张（外壳 stage.warm 调）：图读进来、轮廓从文件取，进战斗第一次落块不用当场读。
static func warm(i: int) -> void:
	var key: String = KEYS[i]
	source(key.left(1), int(key.right(1)))

static func source(shape: String, variant: int) -> Dictionary:
	var key := "%s%d" % [shape, posmod(variant, 3)]
	if _sources.has(key):
		return _sources[key]
	var tex: Texture2D = load(path_of(shape, variant))
	var region := Rect2(Vector2.ZERO, tex.get_size())
	var ring: PackedVector2Array
	if baked().has(key):
		ring = baked()[key]
	else:
		ring = trace(shape, tex)
		built += 1
	var out := {"tex": tex, "region": region, "outline": ring, "aspect": region.size.x / region.size.y}
	_sources[key] = out
	return out

## 透明边的轮廓：阈值 0.5 取实心，最大的一块，按区域归一到 0..1。
static func _contour(tex: Texture2D, region: Rect2) -> PackedVector2Array:
	var img := tex.get_image()
	if img == null or img.is_empty():
		return PackedVector2Array()
	if img.is_compressed():
		img.decompress()
	var part := img.get_region(Rect2i(region))
	var bits := BitMap.new()
	bits.create_from_image_alpha(part, 0.5)
	var best := PackedVector2Array()
	var best_area := 0.0
	for poly: PackedVector2Array in bits.opaque_to_polygons(Rect2i(Vector2i.ZERO, part.get_size()), maxf(2.0, part.get_height() / 160.0)):
		var area := absf(_area(poly))
		if area > best_area:
			best_area = area
			best = poly
	var size := Vector2(part.get_size())
	for i: int in best.size():
		best[i] = best[i] / size
	return best

## 磨角（Chaikin）：每条边取四分之一、四分之三两点，台阶磨成顺滑的曲线，形状不变大小。
static func _smooth(pts: PackedVector2Array) -> PackedVector2Array:
	if pts.size() < 3:
		return pts
	var out := PackedVector2Array()
	for i: int in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		out.append(a.lerp(b, 0.25))
		out.append(a.lerp(b, 0.75))
	return out

static func _area(pts: PackedVector2Array) -> float:
	var sum := 0.0
	for i: int in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		sum += a.x * b.y - b.x * a.y
	return sum * 0.5

## 外线：轮廓按这块的实际大小放好，往外扩一道线宽，整块涂敌我色垫在图后面，图盖住里面，露出来的就是一道等宽的边。
## 用填充不用粗折线：粗折线在拐角处会出尖刺。外圈再描一道 1 个单位的细线做抗锯齿。线宽不随块的大小变。
## 外扩那一圈只跟形状、变体和这块在自己画笔里的框有关（框是相对落点的，跟板转到哪、块在哪都无关）：
## 扩边、三角化算一次记下来，堆没变就不再每帧重算。气泡、泥巴的轮廓五六百个点，三角化一次就要半毫秒多，
## 第八晚满板时这一步一帧八九毫秒（性能 12-28）。三角形交给 canvas_item_add_triangle_array，
## 和 draw_colored_polygon 每次自己三角化出来的是同一组，画出来一个像素不差。
static var _rings: Dictionary = {}
const RINGS_MAX := 1024

static func outline(c: CanvasItem, shape: String, variant: int, face: Rect2, color: Color) -> void:
	var norm: PackedVector2Array = source(shape, variant).outline
	if norm.size() < 3:
		c.draw_rect(face.grow(LINE * 0.5), color, false, LINE)
		return
	var key := [shape, posmod(variant, 3), face]
	var ring: Dictionary
	if _rings.has(key):
		ring = _rings[key]
	else:
		ring = _ring(norm, face)
		if _rings.size() >= RINGS_MAX:
			_rings.clear()   # 动画里框一直在变的那些不留着越攒越多
		_rings[key] = ring
	if ring.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), ring.tris, ring.points, PackedColorArray([color]))
	c.draw_polyline(ring.edge, color, 1.0, true)

## 轮廓放进框、往外扩一道线宽，连三角形和描边用的闭合折线一起返回；扩不出来或三角化不了返回空（不画）。
static func _ring(norm: PackedVector2Array, face: Rect2) -> Dictionary:
	var pts := PackedVector2Array()
	for q: Vector2 in norm:
		pts.append(face.position + q * face.size)
	var grown := Geometry2D.offset_polygon(pts, LINE, Geometry2D.JOIN_ROUND)
	if grown.is_empty():
		return {}
	var ring: PackedVector2Array = grown[0]
	var tris := Geometry2D.triangulate_polygon(ring)
	if tris.is_empty():
		return {}
	var edge := ring.duplicate()
	edge.append(ring[0])
	return {"points": ring, "tris": tris, "edge": edge}

## 按图的宽高比放进这堆的框，不单向拉伸：气泡贴着框顶（挂在板下），其余贴着框底（压在板上）。
static func fit(shape: String, dims: Vector2, aspect: float) -> Rect2:
	var size := dims
	if dims.x / maxf(dims.y, 0.001) > aspect:
		size.x = dims.y * aspect
	else:
		size.y = dims.x / aspect
	var top := -dims.y/2 if shape == "气" else dims.y/2 - size.y
	return Rect2(Vector2(-size.x/2, top), size)

static func stamp(c: CanvasItem, shape: String, at: Vector2, dims: Vector2, variant: int,
		angle: float = 0.0, strike: bool = false, pattern: bool = false, side: int = -1) -> void:
	var src := source(shape, variant)
	Cut.place(c,at, angle)
	var face := fit(shape, dims, float(src.aspect))
	if side>=0:
		outline(c, shape, variant, face, Cut.team(side))
	c.draw_texture_rect_region(src.tex,face,src.region)
	if strike:
		Cut.place(c,at, angle, dims / 100)
		match shape:
			"方": Cut.poly(c, [-40,-38,37,-41,40,39,-39,40], Cut.ORANGE)
			"圆":
				Cut.poly(c, [-38,-10,-23,-32,3,-40,25,-31,38,-8,35,15,17,34,-6,39,
					-30,25,-39,5], Cut.ORANGE)
				Cut.cut(c, Vector2(-26,5),Vector2(14,-20),14,Cut.INK)
			"软": Cut.poly(c, [-40,-23,-25,-39,-5,-30,5,8,-12,-3,-33,-8],Cut.ORANGE)
			"气": Cut.poly(c, [-34,0,-15,-30,9,-37,36,0,17,26,-16,27],Cut.ORANGE)
	if pattern:
		Cut.place(c,at, angle, dims / 100)
		_pattern(c, shape)
	Cut.place(c,Vector2.ZERO)

static func _pattern(c: CanvasItem, shape: String) -> void:
	match shape:
		"方":
			Cut.poly(c, [-22,-12,18,-16,20,16,-18,17], Cut.PAPER)
			Cut.poly(c, [-15,-7,12,-9,12,9,-12,10])
		"圆":
			c.draw_arc(Vector2.ZERO, 29, 0, TAU, 18, Cut.PAPER, 4)
		"软":
			Cut.cut(c, Vector2(-35,-15), Vector2(-7,10), 8)
		"气":
			Cut.cut(c, Vector2(-18,2), Vector2(23,0), 10, Cut.ME)

static func piles(c: CanvasItem, f: Frame) -> void:
	var visible := _rows(f)
	var tags := labels(f,visible)
	for row: Dictionary in visible:
		var key: String = row.key
		var rect: Rect2 = row.rect
		var angle := f.angle+float(f.tilt.get(key,0))
		var at := f.board(rect.get_center())
		var variant := int(key[2])+int(row.side)+(1 if row.weight>100 else 0)
		var impact: bool = f.kind=="落" and f.event.o==key and f.game.cursor==f.index and f.age("落")<0.09
		var pattern := bool(f.game.options.get("patterns",false))
		if key[4]=="方" and rect.size.y>rect.size.x*1.4:
			_stack(c,f,rect,variant,impact,pattern,row.side)
		else:
			stamp(c,key[4],at,rect.size,variant,angle,impact,pattern,row.side)
		if key[4]=="气" and not row.has("shown"):
			Cut.text(c,"Bubble",Rect2(at-Vector2(43,22),Vector2(86,44)),Cut.px(),Cut.INK,true)
		if int(f.state.pins.get(key,0))>0:
			nail(c,f.board(Vector2(rect.get_center().x,rect.position.y+7)),0.7,f.angle)
		if not row.has("shown"):
			var tag := f.board(Vector2(rect.get_center().x,rect.end.y-7))
			_crest(c,tag,row.side)

## 分量签画在最上层，避开已经画出的字（横幅、提示、板材名、压牌、钉数）。
## 挤得找不到空处的签不画，那堆补画半边记号；最重那堆总要画。
static func weights(c: CanvasItem, f: Frame, reserved: Array[Rect2]) -> void:
	var rows := labels(f,[],reserved)
	var drawn: Array[Dictionary] = []
	for row: Dictionary in rows:
		if row.get("dropped",false):
			_crest(c,f.board(Vector2(row.rect.get_center().x,row.rect.end.y-7)),row.side)
		else:
			drawn.append(row)
	_weights(c,drawn)

static func _rows(f: Frame) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for key: String in f.piles:
		var rect: Rect2 = f.piles[key]
		var weight := int(f.state.weights[key])
		if f.kind in ["移","减"] and f.event.o==key and f.sec<f.score.hits[f.index]:
			weight -= int(f.event.n)
			if weight<=0:
				continue
			var scale := minf(1,Frame.block_width(weight,key[4])/rect.size.x)
			rect = Rect2(rect.position+rect.size*Vector2(0.5,1)*(1-scale),rect.size*scale)
		if f.age("落")<0.19 and f.previous("落").o==key:
			var u := f.age("落")/0.19
			var grow := sin(u*PI)*(1.0-u)*f.power
			var old := rect.size
			rect.size *= Vector2(1.0+0.027*grow,1.0-0.22*grow)
			rect.position += (old-rect.size)*Vector2(0.5,1.0)
		rows.append({"key":key,"side":int(key[0]),"weight":weight,"rect":rect})
	rows.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		return a.weight>b.weight if a.weight!=b.weight else a.key<b.key)
	return rows

static func _stack(c: CanvasItem, f: Frame, rect: Rect2, variant: int, hit: bool, pattern: bool, side: int) -> void:
	var count := clampi(roundi(rect.size.y / rect.size.x),2,4)
	var h := rect.size.y / count
	for j: int in count:
		var at := Vector2(rect.get_center().x,rect.end.y-h*(j+0.5))
		var dim := Vector2(rect.size.x * (1.0-0.047*j),h-4)
		stamp(c,"方",f.board(at),dim,variant+j,f.angle,hit and j==count-1,pattern,side)

static func ticket(side: int) -> Array:
	if side==0:
		return [0,2,98,0,100,9,100,37,72,39,1,40]
	return [0,0,98,1,100,38,0,40,11,19]

static func _crest(c: CanvasItem, at: Vector2, side: int) -> void:
	# 色弱试看说 1280 下太小：放大到 40×28，刻口 20。
	Cut.place(c,at-Vector2(20,14),0,Vector2(0.40,0.70))
	Cut.poly(c,ticket(side),Cut.team(side))
	notches(c,side,at,20)

## 分量牌按实际剩余重量排。正常全部显示，挤在一起才收起第四堆以后，指到或 Alt 仍可查看。
static func labels(f: Frame, visible: Array[Dictionary] = [], reserved: Array[Rect2] = []) -> Array[Dictionary]:
	var rows := visible if visible else _rows(f)
	var crowded := false
	var bottom := minf(926,f.sea-46)
	var occupied: Array[Rect2] = []
	for i: int in rows.size():
		var row := rows[i]
		var rect: Rect2 = row.rect
		row.best = i==0 and rows.size()>1 and row.weight>rows[1].weight
		var prefix := "Heaviest " if row.best else ""
		row.text = prefix+("Bubble " if row.key[4]=="气" else "")+str(row.weight)
		var top := f.board(Vector2(rect.get_center().x,rect.position.y))
		row.at = f.board(rect.get_center()) if row.key[4]=="气" else top
		var font := Cut.px(27)
		var width := ceilf(Cut.title().get_string_size(row.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font).x)+37
		# 试玩四（甲 0561、0575）：气泡的数字贴着水面会被切掉，签底至少离水面 8。
		var y := minf(float(row.at.y)-(19 if row.key[4]=="气" else 44),bottom)
		row.box = Rect2(roundf(row.at.x-width/2),roundf(y),width,38)
		if _occupied(occupied,row.box):
			crowded = true
		occupied.append(row.box)
	var shown: Array[Dictionary] = []
	occupied = reserved.duplicate()
	for i: int in rows.size():
		var row := rows[i]
		if crowded and i>=3 and not f.alt and row.key!=f.hover:
			continue
		row.shown = true
		var free := _free_box(occupied,row.box,bottom)
		if free.size.x <= 0.0:
			if i>0:
				row.dropped = true
				shown.append(row)
				continue
			free = row.box
		row.box = free
		shown.append(row)
		occupied.append(row.box)
	return shown

static func _occupied(placed: Array[Rect2], box: Rect2) -> bool:
	for old: Rect2 in placed:
		if old.grow(5).intersects(box):
			return true
	return false

## 先上下挪，再左右挪；都不行返回空框。
static func _free_box(placed: Array[Rect2], box: Rect2, bottom: float = 926) -> Rect2:
	var start := box.position
	for dx: int in [0,-72,72,-144,144]:
		for dy: int in [0,-46,46,-92,92,-138,138]:
			box.position = Vector2(clampf(start.x+dx,4,1916-box.size.x),clampf(start.y+dy,399,bottom))
			if not _occupied(placed,box):
				return box
	return Rect2()

static func _weights(c: CanvasItem, rows: Array[Dictionary]) -> void:
	for row: Dictionary in rows:
		var box: Rect2 = row.box
		if not box.has_point(row.at):
			c.draw_line(row.at,box.get_center(),Cut.team(row.side),4)
		var scale := box.size/Vector2(100,40)
		Cut.place(c,box.position,0,scale)
		Cut.poly(c,ticket(row.side),Cut.team(row.side))
		var offset := Vector2(16 if row.side==1 else box.size.x-12,19)
		notches(c,row.side,box.position+offset,14)
		var rect := box.grow_individual(-27,0,-5,0) if row.side==1 else box.grow_individual(-4,0,-20,0)
		Cut.text(c,row.text,rect,Cut.px(27),Cut.PAPER,true)

## 钉子（零件 nail-fixed / nail-flying.svg，转心 (34,32)）。plate 是钉着时的紫色垫片，trail 是崩飞时的短线。
const NAIL_PIN := Vector2(34,32)

static func nail(c: CanvasItem, at: Vector2, scale: float, angle: float, plate: bool = false, trail: bool = false) -> void:
	Cut.place(c,at,angle,Vector2.ONE*scale)
	if plate:
		Parts.put(c,"nail-plate",-NAIL_PIN)
	if trail:
		Parts.put(c,"nail-trail",-NAIL_PIN)
	Parts.put(c,"nail",-NAIL_PIN)
	Cut.place(c,Vector2.ZERO)
