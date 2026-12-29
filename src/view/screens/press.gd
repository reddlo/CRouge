extends Control
## 所有版面用 1920×1080 的纸面坐标。只把水、天和大块底色延到两侧。
const INK := Color("181926")
const PAPER := Color("fffcf3")
const WATER := Color("60d6e6")
const LIVE := Color("ff722e")
const GREEN := Color("748249")
const PLUM := Color("594469")
const BASE := Color("f2efe7")
const TIERS := ["1 级", "2 级", "3 级", "4 级"]   # 15：等级写数字
const PEOPLE := {"一堆":"heap", "倒倒":"dangling", "垫子":"wedge", "浅浅":"shallow", "封口":"sealed", "提手":"handle"}
const PINYIN := {
	"提手":"tishou","垫子":"dianzi","一堆":"yidui","倒倒":"daodao","浅浅":"qianqian","封口":"fengkou",
	"晒两天":"shailiangtian","一肚子":"yiduzi","响得很":"xiangdehen","隔代":"gedai","撑着":"chengzhe",
	"拿着呢":"nazhene","沾光":"zhanguang","漏网":"louwang","别晃":"biehuang","两片":"liangpian",
	"挨个儿":"aigeer","先押着":"xianyazhe","过堂":"guotang","没拆":"meichai","掂掂":"diandian"
}
const Cut := preload("res://src/view/common/cut_theme.gd")
const Art := preload("res://src/view/common/item_art.gd")

static var _images: Dictionary = {}
static var _marks: Dictionary = {}
static var _feet: Dictionary = {}
static var _residents: Dictionary = {}
static var _body: Font
static var _cut: Font
var large: bool = false
var audit: Array[Dictionary] = []
var layer: int = 0
const Common := preload("res://src/view/screens/common_items.gd")
var common := Common.new()
var margin: Vector2

func fonts() -> void:
	_body = Cut.body()
	_cut = Cut.title()

func paper(color: Color = BASE) -> void:
	draw_rect(Rect2(-margin, size), color)

func shape(points: Array, color: Color = INK, offset: Vector2 = Vector2.ZERO) -> void:
	var poly := PackedVector2Array()
	for i: int in range(0, points.size(), 2):
		poly.append(Vector2(points[i], points[i+1]) + offset)
	draw_colored_polygon(poly, color)

## 块面和横杆都走 cut_theme 的同一个形状：直边、右下一道规整斜切。tilt 是老调用留下的，不再歪。
func slab(rect: Rect2, color: Color = INK, _tilt: float = 0.0) -> void:
	Cut.slab(self,rect,color)

## 横杆：一根直的，上下沿平行，没有刮痕。
func beam(rect: Rect2, _tilt: float = 0, color: Color = INK) -> void:
	draw_rect(rect,color)

func width(face: Font, s: String, px: int) -> float:
	return face.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x

## 「滚球 · 1 格 · 1 级」这类短句放不下时先收紧点号两边，再去掉全部空格；字号不缩。
func fit_line(msg: String, point: int, room: float) -> String:
	var px: int = roundi(point*(1.25 if large else 1.0))
	for shape: String in [msg,msg.replace(" · ","·"),msg.replace(" ","")]:
		if width(_body,shape,px) <= room:
			return shape
	return msg.replace(" ","")

const UNITS := "重秒桶格级次件倍晚天块枚%"
var _loose: bool = false   # 行数实在不够时放开「数字和单位不拆开」，宁可拆开也不出框
## 行尾有几个字要跟下一个字 c 一起挪到下一行：c 是数字、小数点或单位，行尾是数字（中间可隔一个空格）。
## 第五轮 6：哪些地方不许断行。数字、小数点、百分号、单位跟它前面的数不拆；正负号、乘号跟后面的数不拆；
## 「倍数 +1」「重量 +20」这种，符号前面隔一个空格的那个词（两到四个字）也跟着，整段一起挪到下一行。
## 句末标点不放行首，左括号、左引号不留行尾。行实在不够时（_loose）只守标点这一条。
const CLOSE := "，。！？：；、…」》）】”’%"
const OPEN := "「《（【“‘"

static func _digit(c: String) -> bool:
	return c.is_valid_int()

static func _signed_number_at(line: String, k: int) -> bool:
	return k+1 < line.length() and line[k] in ["+","-","×"] and _digit(line[k+1])

func _glued(line: String, k: int) -> bool:
	var a: String = line[k-1]
	var b: String = line[k]
	if CLOSE.contains(b) or OPEN.contains(a):
		return true
	if _loose:
		return false
	if (_digit(b) or b == "." or UNITS.contains(b)) and (_digit(a) or a == "." or a in ["+","-","×"]):
		return true
	if UNITS.contains(b) and a == " " and k >= 2 and _digit(line[k-2]):
		return true
	if _signed_number_at(line,k) and a == " ":
		return true
	# 「2 金币」整个不拆：不许「2 金／币」「2／金币」（第八轮试玩：路边战斗牌底掉下一个「币」）
	if a == "金" and b == "币":
		return true
	if (b == "金" and a == " " and k >= 2 and _digit(line[k-2])) or (b == " " and _digit(a) and k+1 < line.length() and line[k+1] == "金"):
		return true
	# 「重 16 的」（e6cce16b 起的写法）：「重」和后面的数不拆
	if a == " " and _digit(b) and k >= 2 and line[k-2] == "重":
		return true
	if b == " " and a == "重" and k+1 < line.length() and _digit(line[k+1]):
		return true
	if b == " " and _signed_number_at(line,k+1):
		return true
	# 符号数前面那个词（中文分不出词，取紧挨着的两个字：「倍数 +1」的「倍数」）不在中间断
	if k+1 < line.length() and line[k+1] == " " and _signed_number_at(line,k+2) and not " ，。：；、（）「」".contains(a):
		return true
	return false

func wrap_text(face: Font, msg: String, px: int, limit: float) -> PackedStringArray:
	var result := PackedStringArray()
	for line: String in msg.split("\n"):
		if width(face, line, px) <= limit:
			result.append(line)
			continue
		var start: int = 0
		var k: int = 1
		while k <= line.length():
			if k < line.length() and width(face,line.substr(start,k+1-start),px) <= limit:
				k += 1
				continue
			if k >= line.length():
				break
			# 第 k 个字放不下：从 k 往回找一个许断的地方；找不到（整段都连着）就硬断在 k
			var cut: int = k
			while cut > start+1 and _glued(line,cut):
				cut -= 1
			if cut <= start+1 or width(face,line.substr(cut,k+1-cut),px) > limit:
				cut = k
			result.append(line.substr(start,cut-start))
			start = cut
			while start < line.length() and line[start] == " ":
				start += 1
			k = start+1
		if start < line.length():
			result.append(line.substr(start))
	return result

func words(box: Rect2, msg: String, point: int = 30, color: Color = INK,
		cut: bool = false, align: int = 0, lines: int = 1, reveal: int = -1) -> void:
	var _c := FrameCost.begin()
	_words_raw(box,msg,point,color,cut,align,lines,reveal)
	FrameCost.add("写字", _c)

func _words_raw(box: Rect2, msg: String, point: int, color: Color,
		cut: bool, align: int, lines: int, reveal: int) -> void:
	if msg.is_empty():
		return
	var face: Font = _cut if cut and point >= 24 else _body
	var px: int = roundi(point * (1.25 if large else 1.0))
	var minimum: int = 30 if large else 24
	var rows: PackedStringArray
	while true:
		rows = wrap_text(face,msg,px,box.size.x) if lines > 1 else PackedStringArray([msg])
		if px <= minimum or (rows.size() <= lines and rows.size()*px*1.17 <= box.size.y and width(face,rows[0],px) <= box.size.x):
			break
		px -= 1
	if lines > 1 and rows.size() > lines:
		_loose = true
		rows = wrap_text(face,msg,px,box.size.x)
		_loose = false
	var advance: float = px * 1.17
	var y: float = box.get_center().y - (rows.size()-1) * advance / 2.0
	for row: String in rows:
		var w: float = width(face,row,px)
		var x: float = box.position.x + (box.size.x - w) * align / 2.0
		var base: float = y + (face.get_ascent(px) - face.get_descent(px))/2
		var visible_row: String = row if reveal < 0 else row.left(reveal)
		if reveal >= 0:
			reveal = maxi(0,reveal-row.length())
		draw_string(face,Vector2(roundf(x),roundf(base)),visible_row,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)
		var used := Rect2(x, y-px*0.5, w, px)
		audit.append({"layer":layer, "text":row, "rect":used, "box":box, "size":px, "cut":face == _cut})
		y += advance

## 立绘走 ItemArt 的有上限缓存（丢最久没用的）；印记这类小图照旧常驻。
static func image_at(path: String) -> Texture2D:
	var _c := FrameCost.begin()
	var _r = _image_at_raw(path)
	FrameCost.add("取小图标", _c)
	return _r

static func _image_at_raw(path: String) -> Texture2D:
	if path.contains("/characters/"):
		return Art.portrait(path)
	if not _images.has(path):
		_images[path] = Art.texture(path)
	return _images[path]

static func mark_info(group: String, label: Variant) -> Dictionary:
	if label == null or str(label).is_empty():
		return {}
	var dir: String = "res://assets/art/marks/"+group+"/"
	if not _marks.has(group):
		var file: String = dir+"meta.json"
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
		if not data is Dictionary or not data.get("names") is Dictionary or not data.get("items") is Dictionary:
			push_error(file+" 缺少 names 或 items")
			return {}
		for k: String in data.items:
			var entry: Dictionary = data.items[k]
			if not entry.has("file"):
				push_error(file+" 缺少图标路径 "+k)
				continue
			entry.path = dir+entry.file
			if entry.has("clause"):
				data.names[entry.clause] = k
		_marks[group] = data
	if label is Dictionary:
		label = label.get("n",label.get("id",label.get("name","")))
	var key: String = str(int(label)) if label is float else str(label)
	var bank: Dictionary = _marks[group]
	return bank.items.get(bank.names.get(key,key),{})

func mark(group: String, label: Variant, r: Rect2, backing: bool = false) -> bool:
	var entry: Dictionary = mark_info(group,label)
	if entry.is_empty():
		return false
	var tex: Texture2D = image_at(entry.path)
	if tex == null:
		push_error("缺图 "+str(entry.path))
		return false
	if backing:
		slab(r.grow(3),PAPER,-2)
	stamp(tex,r)
	return true

## 跟 mark 一样，但先裁掉图标四周的透明边，再等比撑满 r（图标画布上方常空着一截）。
func mark_tight(group: String, label: Variant, r: Rect2, backing: bool = false) -> bool:
	var entry: Dictionary = mark_info(group,label)
	if entry.is_empty():
		return false
	var tex: Texture2D = image_at(entry.path)
	if tex == null:
		return false
	if backing:
		slab(r.grow(3),PAPER)
	var used: Rect2 = ItemView.used_of(tex)
	var src := Rect2(used.position*tex.get_size(),used.size*tex.get_size())
	var k: float = minf(r.size.x/maxf(1,src.size.x),r.size.y/maxf(1,src.size.y))
	var dst := Rect2(r.get_center()-src.size*k*0.5,src.size*k)
	draw_texture_rect_region(tex,dst,src)
	return true

## 居民的身份（data/story/roles.json）：名字读着像半句话，前面带身份，例如「晾衣杆 晒两天」。
static var _roles: Dictionary = {}

static func role_of(who: String) -> String:
	var row: Variant = _person(who)
	return str(row.get("role","")) if row is Dictionary else ""

## 给玩家看的名字（data/story/roles.json 的 show，统筹 12-27）。外号（数据里的 who）不上任何画面；不在表里的原样。
## 地名、店名照剧情线的表（data/story/opening.json 的 names）：「当中」写「中街」，店名「{who}开的店」。
static var _names: Dictionary = {}
static func _name_table() -> Dictionary:
	if _names.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/opening.json"))
		_names = data.get("names",{}) if data is Dictionary and data.get("names") is Dictionary else {"_":true}
	return _names

static func place_show(place: String) -> String:
	return str(_name_table().get("place",{}).get(place,place))

static func shop_title(show: String) -> String:
	return str(_name_table().get("shop","{who}的商店")).replace("{who}",show)

static func show_of(who: String) -> String:
	var row: Variant = _person(who)
	return str(row.get("show",who)) if row is Dictionary and str(row.get("show","")) != "" else who

static func _person(who: String) -> Variant:
	if _roles.is_empty():
		var path := "res://data/story/roles.json"
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		_roles = data.get("people",{}) if data is Dictionary else {"_":{}}
	return _roles.get(who,{})

## 有身份写「身份 名字」（修理匠 倒倒），没有只写名字（铃铛）。
static func with_role(who: String) -> String:
	var role := role_of(who)
	return (role+" "+show_of(who)) if role != "" else show_of(who)

## 身份小一号写在名字前面，不加括号；返回占的宽度。
func name_with_role(box: Rect2, who: String, point: int, color: Color, cut: bool = true) -> float:
	var role := role_of(who)
	var shown := show_of(who)
	var px: int = roundi(point*(1.25 if large else 1.0))
	var small: int = roundi(px*0.72)
	var x := box.position.x
	if role != "":
		var rw: float = width(_body,role,small)
		words(Rect2(x,box.position.y,rw+4,box.size.y),role,roundi(point*0.72),color,false,0)
		x += rw+10
	words(Rect2(x,box.position.y,box.end.x-x,box.size.y),shown,point,color,cut)
	return x-box.position.x+width(_cut if cut else _body,shown,px)

static func resident_id(who: String) -> String:
	const FILE := "res://assets/art/characters/meta.json"
	if _residents.is_empty() and FileAccess.file_exists(FILE):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if data is Dictionary and data.get("names") is Dictionary and data.get("poses") is Dictionary:
			_residents = data
		else:
			push_error(FILE+" 缺少 names 或 poses")
			_residents = {"names":{},"poses":{}}
	return _residents.get("names",{}).get(who,PINYIN.get(who,"tishou"))

## 新画法（v3）的立绘：自带粗轮廓，不用再垫剪纸白边。
static func is_new_art(who: String, state: String = "idle") -> bool:
	var poses: Dictionary = _residents.get("poses",{}).get(resident_id(who),{})
	return bool(poses.get(state,poses.get("idle",{})).get("v3",false))

static func facing(who: String, state: String = "idle") -> String:
	var id: String = resident_id(who)
	state = _residents.get("states",{}).get(state,state)
	var poses: Dictionary = _residents.get("poses",{}).get(id,{})
	return poses.get(state,poses.get("idle",{})).get("facing","right")

func stamp(tex: Texture2D, rect: Rect2, tint: Color = Color.WHITE) -> void:
	if tex == null:
		return
	var bounds: Vector2 = tex.get_size()
	var fitted: Vector2 = bounds * minf(rect.size.x/bounds.x,rect.size.y/bounds.y)
	draw_texture_rect(tex,Rect2(rect.get_center()-fitted*0.5, fitted),false,tint)

static func mood(data: Dictionary) -> String:
	var tag: String = str(data.get("mood",data.get("pose",data.get("emotion",data.get("state","idle")))))
	return _residents.get("states",{}).get(tag,tag)

## big：事件、结局用的大版（线按长边 340 像素换算，新图才有 <状态>-big.png，旧图退回小版）。
func portrait(who: String, state: String, big: bool = false) -> Texture2D:
	var folder: String = "res://assets/art/characters/%s/" % resident_id(who)
	state = _residents.get("states",{}).get(state,state)
	if not state in ["idle","eager","upset","lie","farewell","last","aloft","carry","rest","stomp","down","plain","jia","gou","tao","dou","ding"]:
		state = "idle"
	var tex: Texture2D = image_at(folder+state+"-big.png") if big and ResourceLoader.exists(folder+state+"-big.png") else null
	if tex == null:
		tex = image_at(folder+state+".png")
	if tex == null and state != "idle":
		tex = image_at(folder+"idle.png")
	if tex == null:
		tex = image_at("res://art/style/characters/%s-%s.png" % [PEOPLE.get(who,"handle"),state])
	return tex

## 显示长边超过 BIG_FROM 的（事件、结局、图鉴），新图用大版，线不会被拉得太粗。
const BIG_FROM := 300.0

func person(who: String, rect: Rect2, state: String = "idle", tint: Color = Color.WHITE) -> void:
	if who == "提手":
		rect = hero_squash(rect,Vector2(rect.get_center().x,rect.end.y))
	stamp(portrait(who,state,maxf(rect.size.x,rect.size.y) > BIG_FROM),rect,tint)

func standing(who: String, x: float, y: float, span: float, state: String = "idle") -> void:
	var _c := FrameCost.begin()
	_standing_raw(who, x, y, span, state)
	FrameCost.add("站人", _c)

func _standing_raw(who: String, x: float, y: float, span: float, state: String = "idle") -> void:
	var big: bool = span > BIG_FROM
	var tex: Texture2D = portrait(who,state,big)
	if tex == null:
		return
	var fk: String = "%s/%s%s" % [who, state, "/big" if big else ""]  # 按人和姿态记脚底，不拿纹理当键（缓存丢掉的图不会被这里拽住）
	if not _feet.has(fk):
		var pre: Variant = ArtDerived.used_px(tex.resource_path)   # 打包前算好的外框，不从显卡读回立绘
		if pre != null:
			var used_px: Rect2i = pre
			_feet[fk] = Vector2(used_px.get_center().x,used_px.end.y)
		else:
			var img: Image = tex.get_image()
			if img.is_compressed():
				img.decompress()
			var used: Rect2i = img.get_used_rect()
			_feet[fk] = Vector2(used.get_center().x,used.end.y)
	var factor: float = span/maxf(tex.get_width(),tex.get_height())
	var rect := Rect2(Vector2(x,y)-_feet[fk]*factor,tex.get_size()*factor)
	if who == "提手":
		rect = hero_squash(rect,Vector2(x,y))
	draw_texture_rect(tex,rect,false)

## 提手一点点动（统筹 12-27）：每 3.2 秒落地压一下（竖着扁 4%、横着宽 2%，0.3 秒回来），脚底不动；关掉动效就不动。
## 画面要持续重画才看得见；不重画的页停在原样。
func hero_squash(rect: Rect2, foot: Vector2) -> Rect2:
	if Cut.motion <= 0:
		return rect
	var t: float = fmod(Time.get_ticks_msec()/1000.0, 3.2)
	if t > 0.3:
		return rect
	var k: float = sin(t/0.3*PI)
	var s := Vector2(1.0+0.02*k, 1.0-0.04*k)
	var size: Vector2 = rect.size*s
	var pos := Vector2(foot.x-(foot.x-rect.position.x)*s.x, foot.y-(foot.y-rect.position.y)*s.y)
	return Rect2(pos,size)

## fill：货卡、背包、图鉴里撑满图框（留一成边）并在左下角标格数；架子和战斗照旧按格数画。
func item(card: Dictionary, rect: Rect2, hidden: bool = false, hook_y: float = -1, fill: bool = false) -> void:
	var figure: Control = common.place(card,rect,layer,"fill" if fill else "shelf")
	if figure != null:
		if hidden:
			figure.modulate = Color.BLACK
		elif has_method("tip"):
			# 物品上的强化、缺陷图标：悬停出名字和效果
			for t: Dictionary in figure.call("icon_tips"):
				call("tip",Rect2(rect.position+t.rect.position,t.rect.size),t.title,t.text)
		if hook_y >= 0:
			var pin: Vector2 = figure.call("anchor","hook")
			draw_line(Vector2(rect.position.x+pin.x,hook_y),rect.position+pin,INK,7)
		return
	if hook_y >= 0:
		draw_line(Vector2(rect.get_center().x,hook_y),rect.get_center(),INK,7)
	if fill and not bool(card.get("hide_cells",false)):
		ItemView.draw_cells(self,rect,int(card.get("cells",1)))
	var tier: int = int(card.get("tier",0))
	var tex: Texture2D = Art.get_art(card).get("base")
	if tex != null:
		stamp(tex,rect,Color.BLACK if hidden else Color.WHITE)
		return
	var r: Rect2 = rect.grow(-minf(rect.size.x,rect.size.y)*0.12)
	slab(r)
	if not hidden:
		slab(r.grow(-7-tier*2),PAPER)
		words(r.grow(-10), str(card.get("name","物")).left(1), 40, INK,true,1)

## 路边野物的图（12-27）：按名字在 data/foes/wild.json 里找编号，assets/art/characters/wild/<编号>.png；没画好的返回 null。
static var _wild_ids: Dictionary = {}
func wild_art(name: String) -> Texture2D:
	if _wild_ids.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/foes/wild.json"))
		if data is Array:
			for w: Variant in data:
				if w is Dictionary:
					_wild_ids[str(w.get("name",""))] = str(w.get("id",""))
	var id: String = str(_wild_ids.get(name,""))
	var path: String = "res://assets/art/characters/wild/%s.png" % id
	return image_at(path) if id != "" and ResourceLoader.exists(path) else null

## 野物图的不透明外框：打包前算好的（derived.bin）先用；没有才从图上读，读过记下来。
## 原来每画一帧都从显卡读回整张图再找外框，路口有路边战斗那张牌时，指一下、点一下就一帧四十多毫秒（day9 验收）。
static var _wild_used: Dictionary = {}
func wild_used(tex: Texture2D) -> Rect2i:
	var path: String = tex.resource_path
	if _wild_used.has(path):
		return _wild_used[path]
	var pre: Variant = ArtDerived.used_px(path)
	var used: Rect2i
	if pre != null:
		used = pre
	else:
		var img: Image = tex.get_image()
		if img.is_compressed():
			img.decompress()
		used = img.get_used_rect()
	_wild_used[path] = used
	return used

## 野物站着画：脚底落在 foot，长边 span
func wild_standing(name: String, foot: Vector2, span: float) -> bool:
	var tex: Texture2D = wild_art(name)
	if tex == null:
		return false
	var used: Rect2i = wild_used(tex)
	var k: float = span/maxf(used.size.x,used.size.y)
	var size := Vector2(used.size)*k
	draw_texture_rect_region(tex,Rect2(foot-Vector2(size.x*0.5,size.y),size),Rect2(used))
	return true

## 新画风的天兜和远跷跷板（extra03 的贴图画好之前，先从中街那张新场景里取，统筹 12-27）
const NEW_SKY := "res://assets/art/scenes/v3/dangzhong-sky.png"
const NEW_GROUND := "res://assets/art/scenes/v3/dangzhong.png"
const FAR_SRC := Rect2(2700,540,1050,330)   # 4K 里远跷跷板那一块（板面 y 830）

## 天只画上沿一道布边（统筹 12-28：天肚子从左上角压下来盖住标题和字）。取中街新天没有天肚子的那一段，
## 一正一反接着铺满（带鱼屏也铺到边），接缝处上下沿对得上。depth、anchor 留给旧画法。
const SKY_EDGE_SRC := Rect2(1680,0,2160,124)   # 4K 里天的上沿，最深约 82 像素

func sky(depth: float, anchor: Vector2 = Vector2(740,0)) -> void:
	if PackedArt.exists(NEW_SKY):
		var tex: Texture2D = Art.scene(NEW_SKY)
		if tex != null:
			var w: float = SKY_EDGE_SRC.size.x*0.5
			var h: float = SKY_EDGE_SRC.size.y*0.5
			var x: float = -margin.x
			var flip := false
			while x < 1920+margin.x:
				# 反着的那张：以这张右沿为原点左右镜像再画
				draw_set_transform(margin+(Vector2(x+w,0) if flip else Vector2(x,0)),0,Vector2(-1,1) if flip else Vector2.ONE)
				draw_texture_rect_region(tex,Rect2(0,0,w,h),SKY_EDGE_SRC)
				x += w
				flip = not flip
			draw_set_transform(margin)
			return
	_old_sky(depth,anchor)

func _old_sky(depth: float, anchor: Vector2) -> void:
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
	if PackedArt.exists(NEW_GROUND):
		var tex: Texture2D = Art.scene(NEW_GROUND)
		if tex != null:
			var k: float = 347.0/FAR_SRC.size.x
			draw_texture_rect_region(tex,Rect2(pos-Vector2(0,(830-FAR_SRC.position.y)*k),FAR_SRC.size*k),FAR_SRC)
			return
	_old_far_board(pos)

func _old_far_board(pos: Vector2) -> void:
	beam(Rect2(pos,Vector2(347,13)))
	shape([81,26,117,10,139,10,163,26,81,26],INK,pos)
	shape([232,0,232,-16,245,-21,245,-50,284,-50,284,-21,299,-15,299,0],INK,pos)
	draw_rect(Rect2(pos+Vector2(240,-45),Vector2(49,6)),PLUM)
	for x: int in [209,310]:
		draw_rect(Rect2(pos+Vector2(x,-15),Vector2(8,15)),INK)
		draw_rect(Rect2(pos+Vector2(x-4,-18),Vector2(16,5)),INK)
