class_name ItemCard
extends Control
## 第一层只有实算效果和五处改动。悬停后只展开眼前这一处，读完退出恢复原行。

const Cut := preload("res://src/view/common/cut_theme.gd")
const Item := preload("res://src/view/common/item_view.gd")
const Copy := preload("res://src/view/common/card_copy.gd")
const PARTS := ["口","壁","肚","底","痕"]
const EMPTY := ["原来的口","没装衬","肚里空着","原来的底","没有凹痕"]
const WORDS := {
	"糊":"接雨减半。糊到时候掉下来，变成软块。",
	"盖":"停接雨，也不响。盖着的时候糊不上。",
	"敞":"接雨加倍，盖住后仍然停接。",
	"溢":"装不下的水往外流，每走一步漏两成。",
	"灌":"把水倒给另一件，路上每走一步漏两成。",
	"劈":"一半往里，一半往外。单出的那份往里。",
	"沿":"这一段的圆块滚不出去。",
	"断水":"斗里舀到的水洒掉一些，还要再舀回来。",
	"抢水":"额外舀一瓢，接着往下舀。",
	"粘":"软块粘住这一段等量的圆块，让它滚不走。",
	"钉":"钉住的块滚不走、推不动，能被敲掉。",
	"顶气":"气在板底顶住这一段的块，每秒漏一点。",
	"沾水":"斗底浸到水里。离水就全洒了。",
	"套":"里面那件不接雨，外面接满时跟着动一次。"
}

var card: Dictionary = {}
var figure := Item.new()
var live: String = ""
var _terms: Array[Dictionary] = []
var _explain: String = ""
var _side_width: float = 0.0
var _slot: int = -1
var _lines: Array[String] = []
var _more: String = ""
var _status: PackedStringArray = []
static var _old := RegEx.create_from_string("（原[0-9]+(?:\\.[0-9]+)?）")

func _init() -> void:
	mouse_filter = MOUSE_FILTER_PASS
	figure.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(figure)
	resized.connect(_layout)
	mouse_exited.connect(inspect_slot.bind(-1))
	size = Vector2(1080,406)

## effect 来自 shelf.live、foe.live 或 RunFlow.preview 的 after 字段。
static func with_values(data: Dictionary, values: Dictionary) -> Dictionary:
	var out := data.duplicate()
	if values.has("lines"):
		out["original_lines"] = data.get("lines",[])
	out.merge(values,true)
	return out

static func effect(line: Dictionary) -> String:
	return Copy.effect(line)

func setup(data: Dictionary, status: String = "") -> void:
	card = data
	live = Copy.clean(status)
	_status = live.split("\n",false)
	_lines = Copy.rows(data)
	_more = _star()
	figure.setup(data,"card")
	_terms.clear()
	inspect_slot(-1)
	_layout()

func _layout() -> void:
	_side_width = minf(size.x*0.27,330.0)
	figure.position = Vector2(25,30)
	figure.size = Vector2(maxf(1,_side_width-50),maxf(1,size.y-60))
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hover_at(event.position)

func _hover_at(pos: Vector2) -> void:
	for i: int in PARTS.size():
		if slot_rect(i).has_point(pos):
			inspect_slot(i)
			return
	if figure.get_rect().has_point(pos):
		var local := pos-figure.position
		if figure.flaw_rect().has_point(local):
			_term("毛病")
			return
		for i: int in card.get("dents",[]).size():
			if figure.dent_rect(i).has_point(local):
				inspect_slot(4)
				return
		if card.get("flavor"):
			_term("风味")
			return
	if _info_rect().has_point(pos) and _more:
		_term("★")
		return
	for region: Dictionary in _terms:
		if region.box.has_point(pos):
			_term(region.word)
			return
	inspect_slot(-1)

## 读格只占卡内原有位置。父页面可把键盘焦点指到这五格，不吞掉页面的方向键。
func inspect_slot(index: int) -> void:
	var next := index if index >= 0 and index < PARTS.size() else -1
	if _slot != next or _explain:
		_slot = next
		_explain = ""
		queue_redraw()

func _term(word: String) -> void:
	if word != _explain or _slot >= 0:
		_slot = -1
		_explain = word
		queue_redraw()

func slot_text(index: int) -> String:
	if index<0 or index>=PARTS.size():
		return ""
	var value := Copy.slots(card,figure.stored)[index]
	if value:
		return value
	return "看不到" if card.get("hidden_parts",false) else EMPTY[index]

func slot_rect(index: int) -> Rect2:
	var pitch := minf(104.0,(size.x-_side_width-56)*0.112)
	return Rect2(_side_width+28+pitch*index,size.y-86,pitch-9,61)

func _info_rect() -> Rect2:
	var x := slot_rect(4).end.x+13
	return Rect2(x,size.y-86,size.x-x-28,61)

func _star() -> String:
	var info: Variant = card.get("star")
	if info is Dictionary and info.get("text"):
		var tier := clampi(int(info.get("tier",3)),0,3)
		var active := bool(info.get("on",int(card.get("tier",0)) >= tier))
		return ("★ " if active else "☆ %s档才有  " % Cut.TIERS[tier])+Copy.clean(str(info.text))
	return ""

func _draw() -> void:
	_terms.clear()
	Cut.slab(self,Rect2(Vector2.ZERO,size),Cut.INK,2)
	Cut.slab(self,Rect2(14,15,_side_width-18,size.y-30),Cut.ME,1)
	var x := _side_width+28.0
	var w := size.x-x-28.0
	if w < 1 or size.y < 90:
		return
	Cut.slab(self,Rect2(x-16,12,w+28,size.y-24),Cut.PAPER)
	_heading(x,w)
	var changes := Copy.slots(card,figure.stored)
	_bottom(changes)
	if _explain == "毛病":
		_flaw_info(x,w)
		return
	if _slot == 4 and not changes[4].is_empty():
		_dent_info(x,w)
		return
	_effects(x,w)
	if _slot >= 0:
		_detail(x,w,slot_text(_slot))
	elif not _explain.is_empty():
		var line := _more if _explain == "★" else str(WORDS.get(_explain,""))
		if _explain == "风味":
			line = str(card.get("flavor",""))
		var rect := Rect2(x-5,17,w+10,60)
		Cut.slab(self,rect,Cut.INK,1)
		_print(line,rect.grow(-7),Cut.px(26),Cut.PAPER)

func _heading(x: float, w: float) -> void:
	var tags: Variant = card.get("tags",[])
	var label := " · ".join(tags) if tags is Array else str(tags)
	var secs := int(card.get("secs",0))
	var speed := "%d 秒" % secs if secs else "不接雨"
	var meta := "%d 格   %s   %s   %s" % [int(card.get("cells",1)),label.replace("盖","滑"),speed,
		Cut.TIERS[clampi(int(card.get("tier",0)),0,3)]]
	Cut.text(self,str(card.get("name","")),Rect2(x,17,w*0.44,60),Cut.px(41),
		Cut.INK,true,HORIZONTAL_ALIGNMENT_LEFT)
	Cut.text(self,meta,Rect2(x+w*0.44,18,w*0.56,58),Cut.px(26),
		Cut.INK,false,HORIZONTAL_ALIGNMENT_RIGHT)
	Cut.cut(self,Vector2(x,80),Vector2(x+w,76),7,Cut.INK)

func _bottom(changes: Array[String]) -> void:
	for i: int in PARTS.size():
		var rect := slot_rect(i)
		var selected := _slot == i
		var active := not changes[i].is_empty()
		var muted := Cut.PAPER.lerp(Cut.INK,0.13)
		Cut.slab(self,rect,Cut.ME if active else muted,i)
		Cut.text(self,PARTS[i],rect.grow(-5),Cut.px(31),Cut.PAPER if active else Cut.INK,true)
		if selected:
			var p := rect.position
			Cut.cut(self,p-Vector2(1,6),p+Vector2(rect.size.x,-9),10,Cut.INK)
	var rect := _info_rect()
	if _more:
		var tier := clampi(int(card.star.get("tier",3)),0,3)
		var active := _more.begins_with("★")
		var label := "★ 已生效" if active else "☆ %s档才有" % Cut.TIERS[tier]
		Cut.text(self,label,rect,Cut.px(26),Cut.FOE,false,HORIZONTAL_ALIGNMENT_RIGHT)
		var left := rect.end.x-Cut.body().get_string_size(label,0,-1,Cut.px(26)).x
		_dots(Rect2(left,rect.position.y,rect.end.x-left,rect.size.y))
	elif card.get("flavor"):
		_print(str(card.flavor),rect,Cut.px(),Cut.FOE)

func _flaw_info(x: float, w: float) -> void:
	var flaw: Dictionary = card.flaw
	var mid := 86+(size.y-190)*0.5
	var title := "毛病   "+str(flaw.get("name",""))
	_print(title,Rect2(x,mid-80,w,52),Cut.px(30),Cut.FOE)
	_print(Copy.clean(str(flaw.get("clause",""))),Rect2(x,mid-26,w,52),Cut.px(29),Cut.INK)
	_print(Copy.clean(str(flaw.get("off",""))),Rect2(x,mid+28,w,52),Cut.px(26),Cut.INK)

func _dent_info(x: float, w: float) -> void:
	var dents: Array = card.dents
	var h := minf(70,(size.y-190)/dents.size())
	var top := 86+(size.y-190-dents.size()*h)*0.5
	for i: int in dents.size():
		var rect := Rect2(x,top+i*h,w,h)
		var tex := figure.dent_texture(i)
		if tex:
			draw_texture_rect(tex,Rect2(rect.position+Vector2(0,6),Vector2.ONE*(h-12)),false)
		_print(Copy.describe(dents[i]),Rect2(rect.position.x+h,rect.position.y,w-h,h),Cut.px(26),Cut.INK)

func _detail(x: float, w: float, line: String) -> void:
	var point := Cut.px(27)
	var room := w-96
	var count := maxi(1,floori(room/point))
	var rows := clampi(ceili(float(line.length())/count),1,4)
	var height := 58.0
	var chars := ceili(float(line.length())/rows)
	var banner := Rect2(x-5,17,w+10,rows*height+4)
	Cut.slab(self,banner,Cut.INK,1)
	var label := Rect2(x+4,22,64,banner.size.y-10)
	Cut.slab(self,label,Cut.PAPER,_slot)
	Cut.text(self,PARTS[_slot],label,Cut.px(31),Cut.INK,true)
	for i: int in rows:
		var rect := Rect2(x+85,19+height*i,room,height)
		_print(line.substr(i*chars,chars),rect,point,Cut.PAPER)

func _effects(x: float,w: float) -> void:
	var room := size.y-190
	var status_count := mini(2,_status.size())
	var n := maxi(1,_lines.size()+status_count)
	var h := minf(65,room/n)
	var top := 86+(room-n*h)*0.5
	for i: int in _lines.size():
		var r := Rect2(x,top+i*h,w,h)
		_print(_lines[i],r,Cut.px(30),Cut.INK,true)
	for i: int in status_count:
		var r := Rect2(x,top+(i+_lines.size())*h,w,h)
		_print(_status[i],r,Cut.px(25),Cut.FOE)

func _width(value: String, point: int) -> float:
	return Cut.body().get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,point).x

func _print(line: String, rect: Rect2, point: int, color: Color, explain: bool = false) -> void:
	if line.is_empty() or rect.size.x < 1:
		return
	var width := _width(line,point)
	if width > rect.size.x:
		point = maxi(24,floori(point*rect.size.x/width))
		width = _width(line,point)
	var scale_x := minf(1.0,rect.size.x/maxf(1.0,width))
	var baseline := Vector2(0,(Cut.body().get_ascent(point)-Cut.body().get_descent(point))*0.5)
	draw_set_transform(Vector2(rect.position.x,rect.get_center().y).round(),0,Vector2(scale_x,1))
	draw_string(Cut.body(),baseline.round(),line,HORIZONTAL_ALIGNMENT_LEFT,-1,point,color)
	draw_set_transform(Vector2.ZERO)
	if not explain:
		return
	for old: RegExMatch in _old.search_all(line):
		var x := rect.position.x+scale_x*_width(line.left(old.get_start()+2),point)
		var n := scale_x*_width(old.get_string().substr(2,old.get_string().length()-3),point)
		Cut.cut(self,Vector2(x-3,rect.get_center().y+3),Vector2(x+n+3,rect.get_center().y-3),4,Cut.FOE)
	for word: String in WORDS:
		var start := line.find(word)
		while start >= 0:
			var left := _width(line.left(start),point)*scale_x
			var box := Rect2(rect.position+Vector2(left,0),Vector2(_width(word,point)*scale_x,rect.size.y))
			_terms.append({"word":word,"box":box})
			_dots(box)
			start = line.find(word,start+word.length())

func _dots(box: Rect2) -> void:
	for i: int in range(3,int(box.size.x),7):
		draw_rect(Rect2(box.position.x+i,box.end.y-5,4,3),Cut.FOE)
