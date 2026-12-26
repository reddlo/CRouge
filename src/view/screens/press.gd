extends Control
## 所有版面用 1920×1080 的纸面坐标。只把水、天和大块底色延到两侧。
const INK := Color("181926")
const PAPER := Color("fffcf3")
const WATER := Color("60d6e6")
const LIVE := Color("ff722e")
const GREEN := Color("748249")
const PLUM := Color("594469")
const BASE := Color("f2efe7")
const TIERS := ["薄", "厚", "实", "沉"]
const PEOPLE := {"一堆":"heap", "倒倒":"dangling", "垫子":"wedge", "浅浅":"shallow", "封口":"sealed", "提手":"handle"}
const PINYIN := {
	"提手":"tishou","垫子":"dianzi","一堆":"yidui","倒倒":"daodao","浅浅":"qianqian","封口":"fengkou",
	"晒两天":"shailiangtian","一肚子":"yiduzi","响得很":"xiangdehen","隔代":"gedai","撑着":"chengzhe",
	"拿着呢":"nazhene","沾光":"zhanguang","漏网":"louwang","别晃":"biehuang","两片":"liangpian",
	"挨个儿":"aigeer","先押着":"xianyazhe","过堂":"guotang","没拆":"meichai","掂掂":"diandian"
}
const PILOT := {
	"gundan":"egg-thin", "lengbandeng":"bench-thick", "geqianchuan":"boat-thin",
	"luojingshi":"stone-solid", "yaxiangdi":"chest-thick", "tuoyouping":"bottle-thin",
	"ruanshizi":"persimmon-thick", "qiangtoucao":"grass-thin", "bantongshui":"bucket-thick",
	"tiegongji":"rooster-thick", "menkan":"doorstop-thin", "loushao":"ladle-thin",
	"wailongtou":"tap-thin", "tianpeng":"stall-thin", "dadutan":"jar-solid"
}

static var _images: Dictionary = {}
static var _feet: Dictionary = {}
static var _body: Font
static var _cut: Font
var large: bool = false
var audit: Array[Dictionary] = []
var layer: int = 0
const Common := preload("res://src/view/screens/common_items.gd")
var common := Common.new()
var margin: Vector2

func fonts() -> void:
	if _cut != null:
		return
	var system := SystemFont.new()
	system.font_names = PackedStringArray(["Noto Sans SC", "Microsoft YaHei", "Source Han Sans SC"])
	system.font_weight = 600
	_body = system
	for path: String in ["res://assets/font/NotoSansSC.ttf", "res://assets/font/SourceHanSansSC.ttf"]:
		if ResourceLoader.exists(path):
			_body = load(path)
			break
	var title_path := "res://assets/font/CRougeCut.ttf"
	if ResourceLoader.exists(title_path):
		_cut = load(title_path).duplicate()
	else:
		var face := FontFile.new()
		face.data = FileAccess.get_file_as_bytes(title_path)
		_cut = face
	_cut.fallbacks = [_body]

func paper(color: Color = BASE) -> void:
	draw_rect(Rect2(-margin, size), color)

func shape(points: Array, color: Color = INK, offset: Vector2 = Vector2.ZERO) -> void:
	var poly := PackedVector2Array()
	for i: int in range(0, points.size(), 2):
		poly.append(Vector2(points[i], points[i+1]) + offset)
	draw_colored_polygon(poly, color)

func slab(rect: Rect2, color: Color = INK, tilt: float = 0.0) -> void:
	var w: float = rect.size.x
	var h: float = rect.size.y
	var d: float = minf(minf(w, h) * 0.16, 16)
	shape([0,d, w*0.08,0, w*0.62,d*0.26+tilt*0.62, w,tilt,
		w-d*0.3,h*0.42+tilt, w,h*0.6+tilt, w-2,h+tilt,
		w*0.35,h+0.35*tilt-d*0.2, d,h, 0,h-d], color, rect.position)

func beam(rect: Rect2, tilt: float = 0, color: Color = INK) -> void:
	slab(rect, color, tilt)
	var w: float = rect.size.x
	var h: float = rect.size.y
	var x: float = 0.08 + fmod(absf(rect.position.x), 3.0) * 0.08
	for i: int in 2:
		var length: float = w * (0.27 if i == 0 else 0.16)
		var y: float = h * (0.38 if i == 0 else 0.7) + tilt * x
		shape([x*w,y, x*w+length*0.42,y-h*0.11, x*w+length,y+tilt*length/w, x*w+length*0.38,y+h*0.07], PAPER, rect.position)
		x += 0.5

func width(face: Font, s: String, px: int) -> float:
	return face.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x

func wrap_text(face: Font, msg: String, px: int, limit: float) -> PackedStringArray:
	var result := PackedStringArray()
	for line: String in msg.split("\n"):
		if width(face, line, px) <= limit:
			result.append(line)
			continue
		var row := ""
		for c: String in line:
			if not row.is_empty() and width(face,row+c,px) > limit:
				result.append(row)
				row = ""
			row += c
		result.append(row)
	return result

func words(box: Rect2, msg: String, point: int = 30, color: Color = INK,
		cut: bool = false, align: int = 0, lines: int = 1) -> void:
	if msg.is_empty():
		return
	var face: Font = _cut if cut else _body
	var px: int = roundi(point * (1.25 if large else 1.0))
	var minimum: int = 30 if large else 24
	var rows: PackedStringArray
	while true:
		rows = wrap_text(face,msg,px,box.size.x) if lines > 1 else PackedStringArray([msg])
		if px <= minimum or (rows.size() <= lines and rows.size()*px*1.17 <= box.size.y and width(face,rows[0],px) <= box.size.x):
			break
		px -= 1
	var advance: float = px * 1.17
	var y: float = box.get_center().y - (rows.size()-1) * advance / 2.0
	for row: String in rows:
		var w: float = width(face,row,px)
		var x: float = box.position.x + (box.size.x - w) * align / 2.0
		var base: float = y + (face.get_ascent(px) - face.get_descent(px))/2
		draw_string(face,Vector2(roundf(x),roundf(base)),row,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)
		var used := Rect2(x, y-px*0.5, w, px)
		audit.append({"layer":layer, "text":row, "rect":used, "box":box, "size":px})
		y += advance

static func image_at(path: String) -> Texture2D:
	if not _images.has(path):
		var texture: Texture2D
		if ResourceLoader.exists(path):
			texture = load(path)
		elif FileAccess.file_exists(path):
			var img := Image.load_from_file(path)
			if img != null:
				img.generate_mipmaps()
				texture = ImageTexture.create_from_image(img)
		_images[path] = texture
	return _images[path]

func stamp(tex: Texture2D, rect: Rect2, tint: Color = Color.WHITE) -> void:
	if tex == null:
		return
	var bounds: Vector2 = tex.get_size()
	var fitted: Vector2 = bounds * minf(rect.size.x/bounds.x,rect.size.y/bounds.y)
	draw_texture_rect(tex,Rect2(rect.get_center()-fitted*0.5, fitted),false,tint)

func portrait(who: String, state: String) -> Texture2D:
	var folder: String = "res://assets/art/characters/%s/" % PINYIN.get(who,who)
	var tex: Texture2D = image_at(folder+state+".png")
	if tex == null and state != "idle":
		tex = image_at(folder+"idle.png")
	if tex == null:
		tex = image_at("res://art/style/characters/%s-%s.png" % [PEOPLE.get(who,"handle"),state])
	return tex

func person(who: String, rect: Rect2, state: String = "idle", tint: Color = Color.WHITE) -> void:
	stamp(portrait(who,state),rect,tint)

func standing(who: String, x: float, y: float, span: float, state: String = "idle") -> void:
	var tex: Texture2D = portrait(who,state)
	if tex == null:
		return
	if not _feet.has(tex):
		var img: Image = tex.get_image()
		if img.is_compressed():
			img.decompress()
		var used: Rect2i = img.get_used_rect()
		_feet[tex] = Vector2(used.get_center().x,used.end.y)
	var factor: float = span/maxf(tex.get_width(),tex.get_height())
	var rect := Rect2(Vector2(x,y)-_feet[tex]*factor,tex.get_size()*factor)
	draw_texture_rect(tex,rect,false)

func item(card: Dictionary, rect: Rect2, hidden: bool = false, hook_y: float = -1) -> void:
	var figure: Control = common.place(card,rect,false,layer)
	if figure != null:
		if hidden:
			figure.modulate = Color.BLACK
		if hook_y >= 0:
			var pin: Vector2 = figure.call("anchor","hook")
			draw_line(Vector2(rect.position.x+pin.x,hook_y),rect.position+pin,INK,7)
		return
	if hook_y >= 0:
		draw_line(Vector2(rect.get_center().x,hook_y),rect.get_center(),INK,7)
	var id: String = str(card.get("id",""))
	var tier: int = int(card.get("tier",0))
	var tex: Texture2D = image_at("res://assets/art/items/%s/%d.png" % [id,tier])
	if tex == null and PILOT.has(id):
		tex = image_at("res://art/style/items/%s.png" % PILOT[id])
	if tex != null:
		stamp(tex,rect,Color.BLACK if hidden else Color.WHITE)
		return
	var r: Rect2 = rect.grow(-minf(rect.size.x,rect.size.y)*0.12)
	slab(r)
	if not hidden:
		slab(r.grow(-7-tier*2),PAPER)
		words(r.grow(-10), str(card.get("name","物")).left(1), 40, INK,true,1)

func sky(depth: float, anchor: Vector2 = Vector2(740,0)) -> void:
	var low: float = 86 + 152 * depth
	var edge: float = 1920+margin.x-anchor.x
	shape([0,-200,edge,-200,edge,4,958,low*0.43,823,low*0.84,655,low,
		563,low-7,422,low*0.75,296,low*0.38,163,low*0.26,112,-14], INK, anchor)
	shape([26,-200,edge,-200,edge,-12,946,low*0.43-15,818,low*0.84-17,652,low-19,
		570,low-23,427,low*0.75-16,297,low*0.38-19,174,low*0.26-16,140,-27], WATER, anchor)
	shape([516,low-45,545,low-34,587,low+8,567,low+13],INK,anchor)
	shape([638,low-40,658,low-54,654,low+19,626,low+7],INK,anchor)
	shape([604,low-21,622,low+12,606,low+47,589,low+17],WATER,anchor)
	shape([271,-34,492,low*0.22,552,low*0.17,666,low*0.28,927,-35],PAPER,anchor)

func water(y: float) -> void:
	var a: float = -margin.x
	var b: float = 1920+margin.x
	shape([a,y+16,358,y,670,y+13,1090,y-6,1470,y+7,b,y-9,b,1150,a,1150],WATER)
	for p: Vector2 in [Vector2(a+30,y+56),Vector2(571,y+26),Vector2(1330,y+73),Vector2(b-310,y+33)]:
		shape([0,0,181,-4,239,5,93,8],PAPER,p)

func far_board(pos: Vector2) -> void:
	beam(Rect2(pos,Vector2(347,13)))
	shape([81,26,117,10,139,10,163,26,81,26],INK,pos)
	shape([232,0,232,-16,245,-21,245,-50,284,-50,284,-21,299,-15,299,0],INK,pos)
	draw_rect(Rect2(pos+Vector2(240,-45),Vector2(49,6)),PLUM)
	for x: int in [209,310]:
		draw_rect(Rect2(pos+Vector2(x,-15),Vector2(8,15)),INK)
		draw_rect(Rect2(pos+Vector2(x-4,-18),Vector2(16,5)),INK)
