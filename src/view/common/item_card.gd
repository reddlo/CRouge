class_name ItemCard
extends Control
## 实算效果、已改动的部位及两行词脚注。悬停完整图标时，原位看清这项的完整说明。

const Cut := preload("res://src/view/common/cut_theme.gd")
const Item := preload("res://src/view/common/item_view.gd")
const Copy := preload("res://src/view/common/card_copy.gd")
const Art := preload("res://src/view/common/item_art.gd")
const PARTS := ["T","+","In","E","P"]   # 触发配件、加成配件、里面装着、效果配件、强化（15：不说口壁肚底痕）
const Notes := preload("res://src/view/common/term_notes.gd")
const Tags := preload("res://src/view/common/card_tags.gd")

var card: Dictionary = {}
var figure := Item.new()
var live: String = ""
var _notes: Array[String] = []
var _noted := false
var _note_key := ""
var _slot_boxes: Array[Rect2] = []
var _foot := 0.0
var _foot_lines: Array[Dictionary] = []
var _line_h := 0.0
var _body_bottom := 0.0
var _explain: String = ""
var _side_width: float = 0.0
var _slot: int = -1
var _lines: Array[String] = []
var _more: String = ""
var _star_row: String = ""   # 「2 级解锁：……」写成卡上最后一行（主人 12-27：只有标签没内容不行）
var _status: PackedStringArray = []
var _badge_boxes: Array[Rect2] = []   # 卡头小标签的位置（悬停出名词解释，第五轮试玩）
var _badge_keys: Array[String] = []
var _tag_h := 0.0   # 本事小标签那一块（含下面空隙）多高；没有本事是 0
const HEAD := 86.0  # 卡头（名字、占几格那行和下面那道刻线）的高度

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
	out.merge(values,true)
	return out

static func effect(line: Dictionary) -> String:
	return Copy.effect(line)

func setup(data: Dictionary, status: String = "") -> void:
	card = data
	live = status
	_status = live.split("\n",false)
	_lines = Copy.rows(data)
	_star_row = _star()
	_more = ""
	figure.setup(data,"card")
	var key := str(data.get("id",data.get("name","")))+str(data.get("terms",[]))
	if key!=_note_key:
		_note_key = key
		_notes = Notes.lines(card)
		_noted = false
	inspect_slot(-1)
	_layout()

func _layout() -> void:
	_side_width = minf(size.x*0.27,330.0)
	figure.position = Vector2(25,30)
	figure.size = Vector2(maxf(1,_side_width-50),maxf(1,size.y-60))
	_measure(Copy.slots(card,figure.stored))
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
			_term("Flaw")
			return
		for i: int in card.get("dents",[]).size():
			if figure.dent_rect(i).has_point(local):
				inspect_slot(4)
				return
		if card.get("flavor"):
			_term("Story")
			return
	for i: int in _badge_boxes.size():
		if _badge_boxes[i].has_point(pos):
			_term("tag:"+_badge_keys[i])
			return
	if _info_rect().has_point(pos) and _more:
		_term("★")
		return
	inspect_slot(-1)

## 读格只占卡内原有位置。父页面可把键盘焦点指到这五格，不吞掉页面的方向键。
func inspect_slot(index: int) -> void:
	var next := index if slot_rect(index).has_area() else -1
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
	return "Hidden" if card.get("hidden_parts",false) else ""

func slot_rect(index: int) -> Rect2:
	return _slot_boxes[index] if index>=0 and index<_slot_boxes.size() else Rect2()

func _info_rect() -> Rect2:
	var x := _side_width+28
	var w := size.x-x-28
	return Rect2(x+w*0.30,20,w*0.25,53)

func _measure(changes: Array[String]) -> void:
	var x := _side_width+28
	var w := size.x-x-28
	var placed: Array[int] = []
	var used := 0.0
	var rows := 0
	_slot_boxes.resize(PARTS.size())
	_slot_boxes.fill(Rect2())
	for i: int in PARTS.size():
		if changes[i].is_empty():
			continue
		var need := _width(changes[i],Cut.px(24))+62
		var width := minf(w,need)
		if used+width>w or not rows:
			rows += 1
			used = 0.0
		var count := Cut.wrap(Cut.body(),changes[i],Cut.px(24),width-51).size()
		_slot_boxes[i] = Rect2(x+used,rows-1,width,count)
		rows += count-1
		used += width
		placed.append(i)
	var body := _status.size()
	for line: String in _lines:
		body += Cut.wrap(Cut.body(),line,24,w-2).size()
	_foot_lines.clear()
	for note: String in _notes+[_star_row]:
		if note == "":
			continue
		for part: String in Cut.wrap(Cut.body(),note,Cut.px(24),w):
			_foot_lines.append({"text":part,"color":Cut.ME if note == _star_row else Cut.FOE})
	var foot_rows := _foot_lines.size()
	_tag_h = Tags.block_height(card,w,_tag_px())
	_line_h = minf(44.0,(size.y-107-_tag_h)/maxi(1,body+rows+foot_rows))
	_foot = size.y-21-_line_h*foot_rows
	_body_bottom = _foot-_line_h*rows
	for i: int in placed:
		var box := _slot_boxes[i]
		box.position.y = _body_bottom+box.position.y*_line_h
		box.size.y *= _line_h
		_slot_boxes[i] = box

func _star() -> String:
	var info: Variant = card.get("star")
	if info is Dictionary and info.get("text"):
		var tier := clampi(int(info.get("tier",3)),0,3)
		var active := bool(info.get("on",int(card.get("tier",0)) >= tier))
		var said: String = Copy.pov_text(str(info.text)) if Copy.foe_view(card) else str(info.text)
		return "" if active else Copy.star_line(Cut.TIERS[tier],said)
	return ""

func _draw() -> void:
	Cut.slab(self,Rect2(Vector2.ZERO,size),Cut.INK,2)
	Cut.slab(self,Rect2(14,15,_side_width-18,size.y-30),Cut.ME,1)
	var x := _side_width+28.0
	var w := size.x-x-28.0
	if w < 1 or size.y < 90:
		return
	Cut.slab(self,Rect2(x-16,12,w+28,size.y-24),Cut.PAPER)
	_heading(x,w)
	var changes := Copy.slots(card,figure.stored)
	_measure(changes)
	if _explain == "Flaw":
		_flaw_info(x,w)
		return
	if _slot == 4 and not changes[4].is_empty():
		_dent_info(x,w)
		return
	_bottom(changes)
	_effects(x,w)
	_footnotes(x,w)
	if _slot >= 0:
		_detail(x,w,slot_text(_slot))
	elif not _explain.is_empty():
		var line := _more if _explain == "★" else ""
		if _explain == "Story":
			line = str(card.get("flavor",""))
		elif _explain.begins_with("tag:"):
			line = Notes.text_of(_explain.substr(4))
		var h := Cut.wrap(Cut.body(),line,Cut.px(26),w-4).size()*Cut.px(26)*1.18
		var rect := Rect2(x-5,17,w+10,maxf(h+14,60))
		Cut.slab(self,rect,Cut.INK,1)
		_print(line,rect.grow(-7),Cut.px(26),Cut.PAPER)

func _heading(x: float, w: float) -> void:
	# 跟右侧物品卡同一个入口：「占 1 格 · 气泡 · 每 6 秒」，名字旁没写等级，等级跟在末尾；本事另起一行
	var meta := Tags.head(card,true)
	var label := str(card.get("name",""))
	var name_w := clampf(Cut.title().get_string_size(label,0,-1,Cut.px(34)).x,w*0.30,w*0.5)
	Cut.text(self,label,Rect2(x,17,name_w,60),Cut.px(41),
		Cut.INK,true,HORIZONTAL_ALIGNMENT_LEFT)
	_print(meta,Rect2(x+name_w+12,17,w-name_w-12,60),Cut.px(26),Cut.INK)
	Cut.cut(self,Vector2(x,80),Vector2(x+w,76),7,Cut.INK)
	_badges(x,w)

## 本事小标签：刻线下面另起一行，描边小框，字和正文同一档，放不下折行；悬停出名词解释。
func _tag_px() -> int:
	return Cut.px(30)

func _badges(x: float, w: float) -> void:
	_badge_boxes.clear()
	_badge_keys.clear()
	for b: Dictionary in Tags.place(card,Rect2(x,HEAD+2,w,0),_tag_px()):
		var hot: bool = _explain == "tag:"+str(b.key)
		Tags.frame(self,b.rect,Cut.INK,hot)
		_print(str(b.text),b.rect.grow_individual(2-Tags.PAD,0,2-Tags.PAD,0),_tag_px(),Cut.PAPER if hot else Cut.INK)
		_badge_boxes.append(b.rect)
		_badge_keys.append(str(b.key))

func _bottom(changes: Array[String]) -> void:
	for i: int in PARTS.size():
		var rect := slot_rect(i)
		if not rect.has_area():
			continue
		var side := minf(36,_line_h-3)
		var label := Rect2(rect.position+Vector2(0,1),Vector2(maxf(30,side),side))
		var icon := _slot_icon(i)
		if icon:
			# 装上的配件（口、垫、底）、强化：格子里放它的图标；选中的那格垫一道墨底
			Cut.slab(self,label.grow(2),Cut.INK if _slot==i else Cut.PAPER)
			draw_texture_rect(icon,label,false)
		else:
			Cut.slab(self,label,Cut.INK if _slot==i else Cut.ME,i)
			Cut.text(self,PARTS[i],label,Cut.px(24),Cut.PAPER,true)
		var room := rect.grow_individual(-maxf(30,side)-7,0,-8,0)
		_print(changes[i],room,Cut.px(24),Cut.INK)
	if _more:
		var rect := _info_rect()
		var tier := clampi(int(card.star.get("tier",3)),0,3)
		var label := "%s active" % Cut.TIERS[tier] if _more.begins_with("★") else "At %s" % Cut.TIERS[tier]
		Cut.text(self,label,rect,Cut.px(26),Cut.FOE)
		var width := minf(rect.size.x,Cut.body().get_string_size(label,0,-1,Cut.px(26)).x)
		_dots(Rect2(rect.get_center()-Vector2(width,rect.size.y)/2,Vector2(width,rect.size.y)))

## 这一格的图标：口、垫、底是装上的配件，强化是第一枚强化；没有就用字。
const SLOT_KEYS := ["mouth","lining","","bottom",""]
func _slot_icon(i: int) -> Texture2D:
	if i == 4:
		var dents: Array = card.get("dents",[])
		if not dents.is_empty() and dents[0] is Dictionary:
			return Art.mark("dents",str(dents[0].get("id",dents[0].get("name",""))))
		return null
	if SLOT_KEYS[i] == "":
		return null
	var patch: Dictionary = card.patched if card.get("patched") is Dictionary else {}
	var p: Variant = patch.get(SLOT_KEYS[i])
	return Art.mark("parts",str(p.id)) if p is Dictionary and str(p.get("id","")) != "" else null

func _footnotes(x: float, w: float) -> void:
	for i: int in _foot_lines.size():
		var area := Rect2(x,_foot+i*_line_h,w,_line_h)
		_print(_foot_lines[i].text,area,Cut.px(24),_foot_lines[i].color)
	if not _noted and _notes and is_visible_in_tree():
		Notes.mark_seen(card)
		_noted = true

func _flaw_info(x: float, w: float) -> void:
	var flaw: Dictionary = card.flaw
	# 卡头下面的本事小标签（不会被减速……）占了几行，就从它们下面算起，大字号时不压字
	var mid := (HEAD+_tag_h+size.y-21)*0.5+20
	var title := "Flaw · "+str(flaw.get("name",""))
	_print(title,Rect2(x,mid-80,w,52),Cut.px(30),Cut.FOE)
	_print(str(flaw.get("clause","")),Rect2(x,mid-26,w,52),Cut.px(29),Cut.INK)
	_print(str(flaw.get("off","")),Rect2(x,mid+28,w,52),Cut.px(26),Cut.INK)

## 强化说明一条一行：从本事小标签下面算起（大字号时标签折行变高，原来按卡头 86 算会压住第一行强化说明）。
func dent_rects(x: float, w: float) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var dents: Array = card.get("dents",[])
	if dents.is_empty():
		return out
	var start := HEAD+_tag_h
	var room := size.y-21-start
	var h := minf(70,room/dents.size())
	var top := start+(room-dents.size()*h)*0.5
	for i: int in dents.size():
		out.append(Rect2(x,top+i*h,w,h))
	return out

func _dent_info(x: float, w: float) -> void:
	var dents: Array = card.dents
	var rects := dent_rects(x,w)
	for i: int in dents.size():
		var rect := rects[i]
		var h := rect.size.y
		var tex := figure.dent_texture(i)
		if tex:
			draw_texture_rect(tex,Rect2(rect.position+Vector2(0,6),Vector2.ONE*(h-12)),false)
		_print(Copy.describe(dents[i]),Rect2(rect.position.x+h,rect.position.y,w-h,h),Cut.px(26),Cut.INK)

func _detail(x: float, w: float, line: String) -> void:
	var point := Cut.px(27)
	var room := w-96
	var lines := Cut.wrap(Cut.body(),line,point,room)
	var rows := lines.size()
	var height := minf(58.0,(size.y-36)/rows)
	var banner := Rect2(x-5,17,w+10,rows*height+4)
	Cut.slab(self,banner,Cut.INK,1)
	var label := Rect2(x+4,22,64,banner.size.y-10)
	Cut.slab(self,label,Cut.PAPER,_slot)
	Cut.text(self,PARTS[_slot],label,Cut.px(31),Cut.INK,true)
	for i: int in rows:
		var rect := Rect2(x+85,19+height*i,room,height)
		_print(lines[i],rect,point,Cut.PAPER)

func _effects(x: float,w: float) -> void:
	var said: Array[Dictionary] = Copy.says(card)
	for row: Dictionary in _effect_layout(x,w):
		if not row.status and row.index < said.size():
			_rich(said[row.index],row)
		else:
			_print(row.text,row.box,row.point,row.color)

## 先按正文实际宽度折行，再按原句偏移切成同色的段。数字、术语、触发条件原位加粗。
func _rich(said: Dictionary, row: Dictionary) -> void:
	var text: String = row.text
	var colon := str(said.get("text","")).find(":")
	var style := PackedInt32Array()
	style.resize(text.length())
	for mark: Dictionary in said.get("marks",[]):
		var start := int(mark.at)-int(row.offset)
		for i: int in range(maxi(0,start),mini(text.length(),start+int(mark.len))):
			style[i] = 2 if mark.kind == "term" else 1
	var point: int = row.point
	var base: float = row.box.get_center().y+(Cut.body().get_ascent(point)-Cut.body().get_descent(point))*0.5
	var start := 0
	while start < text.length():
		var end := start+1
		while end < text.length() and style[end] == style[start] and end+row.offset != colon+1:
			end += 1
		var pos := Vector2(row.box.position.x+_width(text.left(start),point),base).round()
		var color: Color = [Cut.INK,Cut.ME,Cut.FOE][style[start]]
		var run := text.substr(start,end-start)
		Cut.ink(self,Cut.body(),pos,run,HORIZONTAL_ALIGNMENT_LEFT,-1,point,color)
		if start+row.offset <= colon or style[start] != 0:
			Cut.ink(self,Cut.body(),pos+Vector2.RIGHT,run,HORIZONTAL_ALIGNMENT_LEFT,-1,point,color)
		start = end

func _effect_layout(x: float,w: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var start := HEAD+_tag_h
	var room := _body_bottom-start
	var point := Cut.px(30)
	while true:
		out.clear()
		for i: int in _lines.size()+_status.size():
			var status := i >= _lines.size()
			var text: String = _status[i-_lines.size()] if status else _lines[i]
			var px := mini(point,Cut.px(25)) if status else point
			var at := 0
			for line: String in Cut.wrap(Cut.body(),text,px,w-2):
				at = text.find(line,at)
				out.append({"text":line,"index":i,"offset":at,"point":px,"status":status,
					"color":Cut.FOE if status else Cut.INK})
				at += line.length()
		if point <= 24 or out.size()*(point+3) <= room:
			break
		point = maxi(24,point-2)
	var h := minf(65,room/maxi(1,out.size()))
	var top := start+(room-out.size()*h)*0.5
	for i: int in out.size():
		out[i]["box"] = Rect2(x,top+i*h,w,h)
	return out

## 给检查用：本事小标签的框（卡内坐标）。
func tag_boxes() -> Array[Rect2]:
	_measure(Copy.slots(card,figure.stored))
	var x := _side_width+28.0
	var out: Array[Rect2] = []
	for b: Dictionary in Tags.place(card,Rect2(x,HEAD+2,size.x-x-28.0,0),_tag_px()):
		out.append(b.rect)
	return out

## 给检查用：每行实际占的框、字号。只算效果行，不含状态行。
func effect_boxes() -> Array[Dictionary]:
	_measure(Copy.slots(card,figure.stored))
	var x := _side_width+28.0
	var w := size.x-x-28.0
	var out: Array[Dictionary] = []
	for row: Dictionary in _effect_layout(x,w):
		if row.status or row.text.is_empty():
			continue
		var point: int = row.point
		var width := _width(row.text,point)
		var used := Rect2(row.box.position.x,row.box.get_center().y-point*0.5,width,point)
		out.append({"text":row.text,"index":row.index,"box":row.box,"used":used,"point":point})
	return out

func _width(value: String, point: int) -> float:
	return Cut.body().get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,point).x

func _print(line: String, rect: Rect2, point: int, color: Color) -> void:
	if line.is_empty() or rect.size.x < 1:
		return
	var rows := Cut.wrap(Cut.body(),line,point,rect.size.x)
	while point > 24 and rows.size()*(point+2) > rect.size.y:
		point -= 1
		rows = Cut.wrap(Cut.body(),line,point,rect.size.x)
	var step := minf(point*1.18,rect.size.y/maxi(1,rows.size()))
	var base := rect.get_center().y+(Cut.body().get_ascent(point)-Cut.body().get_descent(point)-step*(rows.size()-1))*0.5
	for i: int in rows.size():
		Cut.ink(self,Cut.body(),Vector2(rect.position.x,base+i*step).round(),rows[i],HORIZONTAL_ALIGNMENT_LEFT,-1,point,color)

func _dots(box: Rect2) -> void:
	for i: int in range(3,int(box.size.x),7):
		draw_rect(Rect2(box.position.x+i,box.end.y-5,4,3),Cut.FOE)
