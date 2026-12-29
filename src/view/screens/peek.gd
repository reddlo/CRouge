extends "res://src/view/screens/press.gd"
## 每张画面只有一块读条。指针只决定读什么，位置由版面分配，整块不设热区。
const UI := preload("res://src/view/screens/ui_kit.gd")
const Detail := preload("res://src/view/common/item_card.gd")
const Shelf := preload("res://src/view/screens/shelf.gd")
const Copy := preload("res://src/view/common/card_copy.gd")
const Notes := preload("res://src/view/common/term_notes.gd")
const Tags := preload("res://src/view/common/card_tags.gd")
const PARTS := ["Trigger part","Boost part","Inside","Effect part","Perk"]   # 15 换词：口、壁、肚、底、痕

var panel: Rect2
var columns: Array[Dictionary] = []
var captions: Array[String] = []
var reason: String
var hint: String
var page: int
var pages: int = 1
var source: String
var footnotes: Array[String] = []
var note_keys: Array[String] = []
## 画出来的词脚注占的框（画面坐标）和词的键：点一下直接到词表那一条（14 第 8 条）。
var note_boxes: Array[Dictionary] = []
## 卡头本事小标签画在哪（画面坐标）和词的键：悬停出名词解释，点一下到词表那一条。
var tag_boxes: Array[Dictionary] = []
## 说明栏里的小图标（强化、缺陷、配件）：框、名字、效果，交给画面去出悬停说明。
var tips: Array[Dictionary] = []

func tip(rect: Rect2, title: String, effect: String) -> void:
	if rect.has_area() and (title != "" or effect != ""):
		tips.append({"rect":rect,"title":title,"text":effect})
var hot_tag: String = "":
	set(value):
		if value != hot_tag:
			hot_tag = value
			queue_redraw()
var pending: Dictionary = {}
var foot_id: String

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	common.setup(self)
	z_index = 7
	size = Vector2(1920,1080)
	hide()

func present(origin: Vector2, big: bool, area: Rect2, pair: Array[Dictionary],
		titles: Array[String] = [], why: String = "", placement: String = "") -> void:
	large = big
	position = origin
	panel = area
	var key: String = str([pair[0].get("uid"),pair[0].get("id"),titles,area])
	if source != key:
		page = 0
		source = key
	var subject: Dictionary = pair[0] if not pair[0].is_empty() else pair.back()
	var current: String = str([subject.get("id",""),subject.get("terms",[])])
	if current != foot_id:
		foot_id = current
		footnotes = Notes.lines(subject)
		note_keys = Notes.keys(subject)
		pending = subject if not footnotes.is_empty() else {}
	columns = pair
	captions = titles
	reason = why
	hint = placement
	show()
	queue_redraw()

func turn(direction: int) -> bool:
	if not visible or pages < 2:
		return false
	page = posmod(page+direction,pages)
	queue_redraw()
	return true

func _draw() -> void:
	_draw_card()
	tag_tip()

func _draw_card() -> void:
	audit.clear()
	note_boxes.clear()
	tag_boxes.clear()
	tips.clear()
	common.begin(Vector2.ZERO,large,Cut.motion)
	layer = 6
	pages = 1
	var r: Rect2 = panel.grow(-8)
	if columns.size() == 1 and panel.size.x < 900:
		side_card(columns[0],panel)
		common.finish()
		return
	if merging() and panel.size.x < 900:
		side_card(columns[1],panel,columns[0])
		common.finish()
		return
	if columns.size() == 2 and panel.size.x < 900:
		diff_card(panel)
		common.finish()
		return
	slab(panel,INK,-2)
	if columns.size() == 1:
		single(columns[0],r)
	else:
		draw_pair(r)
	common.finish()
	if pages > 1:
		page_hint(r)

const BODY_POINT := 29   # 窄栏、宽栏读条正文的字号（read_rows 起手那一号），本事小标签跟它同一档

## 本事小标签（描边小框），从 area 左上角排，放不下折行；返回下面正文从哪开始（没有本事就原地，不留空行）。
func tag_row(card: Dictionary, area: Rect2, pt: int) -> float:
	var boxes: Array[Dictionary] = Tags.place(card,area,roundi(pt*(1.25 if large else 1.0)),_body)
	for b: Dictionary in boxes:
		var hot: bool = hot_tag == b.key
		Tags.frame(self,b.rect,INK,hot)
		words(b.rect.grow_individual(2-Tags.PAD,0,2-Tags.PAD,0),b.text,pt,PAPER if hot else INK,false,1)
		tag_boxes.append({"key":b.key,"rect":b.rect})
	return area.position.y if boxes.is_empty() else boxes.back().rect.end.y+Tags.ROW_GAP

## 悬停在标签上：标签下面压一条墨底的名词解释（放不下就摆到标签上面），不挤动正文。
func tag_tip() -> void:
	if hot_tag == "":
		return
	for b: Dictionary in tag_boxes:
		if b.key != hot_tag:
			continue
		var text: String = Tags.explain(hot_tag).replace("  ",": ")
		if text == "":
			return
		var w: float = panel.size.x-24
		var lines: int = wrap_text(_body,text,30 if large else 24,w-20).size()
		var h: float = lines*(30 if large else 24)*1.17+16
		var at := Rect2(panel.position.x+12,b.rect.end.y+4,w,h)
		if at.end.y > panel.end.y-4:
			at.position.y = b.rect.position.y-4-h
		draw_rect(at,INK)
		words(at.grow(-8),text,24,PAPER,false,0,lines)
		return

func draw_pair(r: Rect2) -> void:
	if r.size.y >= 278 and r.size.x > 900:
		r = annotate(r)
	if r.size.x < 900:
		r.size.y -= 44   # 底下一行留给翻页提示
		var h: float = (r.size.y-8)*0.5
		for i: int in 2:
			comparison(i,Rect2(r.position+Vector2(0,(h+8)*i),Vector2(r.size.x,h)))
	else:
		var w: float = (r.size.x-60)*0.5
		for i: int in 2:
			comparison(i,Rect2(r.position+Vector2((w+60)*i,0),Vector2(w,r.size.y)))
		shape([-21,-5,1,-6,1,-18,23,0,1,18,1,6,-21,6],PAPER,r.get_center())

func annotate(r: Rect2) -> Rect2:
	if footnotes.is_empty():
		return r
	var strip: Rect2 = r
	var side: bool = r.size.x > 1000 and r.size.y < 230
	var across: bool = r.size.x > 1230 and not side
	# 宽栏一条一行；有哪条一行写不下就都给两行（名词解释变长了，不截断）
	var wide_rows: int = 1
	var span: float = (r.size.x/footnotes.size() if across else (613.0 if side else r.size.x))-19
	for note: String in footnotes:
		# 按真正画字的宽度量：词名占掉的那一截先扣掉（17：数字和单位不拆开后，估宽会少算一行）
		var term: String = note.get_slice("  ",0)
		var note_w: float = span-(width(_body,term,30 if large else 24)+8)
		wide_rows = maxi(wide_rows,mini(3,wrap_text(_body,note.trim_prefix(term+"  "),30 if large else 24,note_w).size()))
	if side and wide_rows*(30 if large else 24)*1.17+4 > r.size.y:
		return r   # 栏太矮（引导时只剩一行高），一条名词解释都放不下就不放，点卡底的词照样能查
	if side:
		strip.position.x = r.end.x-613
		strip.size.x = 613
		r.size.x -= 619
	else:
		var per_note: float = (42 if large else 39)*(maxi(2,wide_rows) if r.size.x < 900 else wide_rows)   # 窄栏只放一条脚注，至少折两行，长的折三行
		strip.size.y = per_note*(1 if across or r.size.x < 900 else footnotes.size())
		strip.position.y = r.end.y-strip.size.y
		r.size.y -= strip.size.y+5
	slab(strip,PLUM,-1)
	var step: Vector2 = strip.size
	if across:
		step.x /= footnotes.size()
	else:
		step.y = strip.size.y if r.size.x < 900 else minf(63*wide_rows,step.y/footnotes.size())
	var shown_notes: int = 1 if r.size.x < 900 and not across else footnotes.size()
	# 右侧竖条里两条都要折三行时放不下：只放第一条，占满整条（不出框；第二个词点卡底的词能查）
	if side and footnotes.size() > 1 and wide_rows*(30 if large else 24)*1.17+4 > step.y:
		shown_notes = 1
		step.y = strip.size.y
	for i: int in shown_notes:
		var offset := Vector2(i*step.x,0) if across else Vector2(0,i*step.y)
		var box := Rect2(strip.position+offset,step).grow_individual(-10,0,-9,0)
		var term: String = footnotes[i].get_slice("  ",0)
		var w: float = width(_body,term,30 if large else 24)+8
		words(Rect2(box.position,Vector2(w-5,box.size.y)),term,24,WATER)
		words(box.grow_individual(-w,0,0,0),footnotes[i].trim_prefix(term+"  "),24,PAPER,false,0,maxi(2,wide_rows) if r.size.x < 900 else wide_rows)
		if i < note_keys.size():
			note_boxes.append({"key":note_keys[i],"rect":box})
	if not pending.is_empty():
		Notes.mark_seen(pending)
		pending = {}
	return r

func page_hint(r: Rect2) -> void:
	var single_wide: bool = columns.size() == 1 and r.size.x > 900
	# 窄说明栏（16 的右边三分之一）里翻页提示放在底边，不压标题。
	var rect := Rect2(r.end.x-184,r.position.y+5,180,39) if r.size.x > 900 else Rect2(r.end.x-184,r.end.y-42,180,39)
	var text: String = "Scroll / I  %d/%d" % [page+1,pages]
	if single_wide:
		rect.position.x = r.position.x+88
		if r.size.y < 145:
			rect = Rect2(r.position+Vector2(384,2),Vector2(184,38))
	slab(rect,INK,-2)
	words(rect,text,24,PAPER,false,1)

func single(card: Dictionary, r: Rect2) -> void:
	var wide: bool = r.size.x > 900
	var span: float = 574 if r.size.y < 145 else 367
	var title := Rect2(r.position,Vector2(span,r.size.y) if wide else Vector2(r.size.x,91))
	var content: Rect2 = r
	if wide:
		content.position.x += span+2
		content.size.x -= span+2
	else:
		content.position.y += 92
		content.size.y -= 92
	if not wide:
		content.size.y -= 44   # 窄说明栏底下留一行给翻页提示
	content = annotate(content)
	slab(content,PAPER,-1)
	var body: Rect2 = content.grow_individual(-6,-5,-11,-5)
	var below: float = tag_row(card,Rect2(body.position,Vector2(body.size.x-21,0)),BODY_POINT)
	read_rows(body.grow_individual(0,body.position.y-below,0,0),effects(card))
	slab(title,PLUM,-2)
	var heading: String = str(card.name)+"  ·  "+str(TIERS[int(card.get("tier",0))])
	var meta: String = Tags.head(card)   # 本事小标签不上这行，另起一行画在效果上面
	if card.get("tonight_only",false):
		meta += " · Tonight only"
	if wide:
		draw_title(title,card,heading,meta)
	else:
		var w: float = title.size.x-(248 if pages > 1 else 24)
		words(Rect2(title.position+Vector2(14,1),Vector2(w,49)),heading,34,PAPER,true)
		words(Rect2(title.position+Vector2(14,46),Vector2(title.size.x-23,43)),meta,26,PAPER)

func draw_title(r: Rect2, card: Dictionary, heading: String, meta: String) -> void:
	var x: float = r.position.x
	if r.size.y < 145:
		var half := r.size.y*0.5
		words(Rect2(x+8,r.position.y,370 if pages > 1 else r.size.x-16,half),heading,32,PAPER,true,1)
		words(Rect2(x+8,r.position.y+half,r.size.x-16,half),meta,25,PAPER,false,1)
		return
	if pages > 1:
		r = r.grow_individual(0,-43,0,0)
	var h: float = 77 if width(_body,meta,30 if large else 24) > r.size.x-13 else 46
	var title_h: float = 74 if width(_cut,heading,30 if large else 24) > r.size.x-15 else 49
	var art := Rect2(x+8,r.position.y+6,r.size.x-16,r.size.y-13-title_h-h)
	if art.size.y > 80:
		slab(art,PAPER,-2)
		common.place(card,art.grow(-7),layer,"card")
		r = r.grow_individual(0,-art.size.y-13,0,0)
	var step: float = minf(title_h,r.size.y-h)
	var y: float = r.position.y+maxf(0,(r.size.y-step-h)*0.5)
	var span: float = r.size.x-15
	words(Rect2(x+8,y,span,step),heading,34,PAPER,true,1,2)
	words(Rect2(x+6,y+step,r.size.x-13,r.end.y-y-step),meta,25,PAPER,false,1,2)

func effects(card: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for text: String in Copy.rows(card):
		rows.append({"text":text,"color":INK})
	if card.get("star") is Dictionary:
		var star: Dictionary = card.star
		var star_text: String = Copy.pov_text(str(star.text)) if Copy.foe_view(card) else str(star.text)
		var line: String = "★  "+star_text if star.on else "★ "+Copy.star_line(TIERS[int(star.tier)],star_text)
		rows.append({"text":line,"color":PLUM})
	var parts: Array[String] = Copy.slots(card,0)
	for i: int in parts.size():
		if not parts[i].is_empty():
			rows.append({"text":PARTS[i]+"  ·  "+parts[i],"color":PLUM})
	if card.get("flaw") is Dictionary:
		rows.append({"text":card.flaw.name+"  ·  "+card.flaw.clause,"color":PLUM})
	if not str(card.get("day_line","")).is_empty():
		rows.append({"text":str(card.day_line),"color":PLUM})
	if rows.is_empty() and card.get("flavor","") != "":
		rows.append({"text":str(card.flavor),"color":PLUM})
	return rows

func comparison(i: int, r: Rect2) -> void:
	var data: Dictionary = columns[i]
	var other: Dictionary = columns[1-i]
	var accent: Color = PLUM if i == 0 or reason != "" else GREEN
	var h: float = 54 if r.size.y < 210 else 68
	var header := Rect2(r.position,Vector2(r.size.x,h))
	var body := Rect2(r.position+Vector2(0,h),r.size-Vector2(0,h))
	slab(r,PAPER,-2)
	var rows: Array[Dictionary] = []
	if i == 1 and (reason != "" or hint != ""):
		rows.append({"text":reason if reason != "" else hint,"color":PLUM})
	elif data.is_empty():
		rows.append({"text":"Off the shelf today" if i == 0 else "Off the shelf","color":INK})
	else:
		var lines: Array = data.get("lines",[])
		var previous: Array = other.get("lines",[])
		var top: float = tag_row(data,Rect2(body.position+Vector2(13,4),Vector2(body.size.x-47,0)),BODY_POINT)
		body = body.grow_individual(0,body.position.y+4-top,0,0)
		for k: int in mini(lines.size(),Copy.MAX_LINES):
			var line: String = Copy.line(lines,k)
			var changed: bool = k >= previous.size() or lines[k] != previous[k]
			rows.append({"text":line,"color":accent if changed else INK,"changed":changed})
	read_rows(body.grow_individual(-13,-4,-13,-4),rows)
	slab(header,accent,-1)
	words(Rect2(r.position+Vector2(11,0),Vector2(99,h)),"Now" if i == 0 else "After",30,PAPER,true,1)
	var span: float = r.size.x-135
	if pages > 1 and (i == 1) == (panel.size.x > 900):
		span -= 188
	words(Rect2(r.position+Vector2(118,0),Vector2(span,h)),captions[i],26,PAPER,false,2,2)

func read_rows(r: Rect2, rows: Array[Dictionary]) -> void:
	if rows.is_empty():
		return
	var minimum: int = 30 if large else 24
	var px: int = 35 if large else 29
	var parts: Array[Dictionary]
	var total: int
	while true:
		parts = []
		for row: Dictionary in rows:
			var lines: PackedStringArray = wrap_text(_body,row.text,px,r.size.x-21)
			for i: int in lines.size():
				parts.append({"text":lines[i],"color":row.color,"changed":row.get("changed",false),"left":lines.size()-i})
		total = maxi(1,floori(r.size.y/(px*1.17)))
		if parts.size() <= total or px == minimum:
			break
		px -= 1
	var starts: Array[int] = [0]
	for i: int in parts.size():
		var used: int = i-starts.back()
		var left: int = parts[i].left
		if used == total or (used > 0 and left <= total and left+used > total):
			starts.append(i)
	var count: int = starts.size()
	pages = maxi(count,pages)
	starts.append(parts.size())
	var start: int = starts[mini(page,count-1)]
	var end: int = starts[mini(page,count-1)+1]
	var h: float = minf(65,r.size.y/maxi(1,end-start))
	# 行高比字小时（数字和单位不拆开以后一行可能多出一截）字跟着缩，不伸出栏底
	px = mini(px,floori(h/1.17))
	for j: int in range(start,end):
		var row: Dictionary = parts[j]
		var at: Vector2 = r.position+Vector2(0,h*(j-start))
		if row.changed:
			slab(Rect2(at+Vector2(0,5),Vector2(10,h-10)),row.color,-2)
		words(Rect2(at+Vector2(19,0),Vector2(r.size.x-19,h)),row.text,floori(px/1.25) if large else px,row.color)

## 右侧物品卡（主人 12-27：看懂物品最要紧）。占满右侧从信息栏下到按钮上的整块：
## 名字和等级；一行小字「占 2 格 · 打捞 · 每 6 秒」；全部效果，一条一行自动换行，是卡上最大的字，永远全显示；
## 再是名词解释（放不下就少放）；「N 级解锁」那句最后。不翻页、不截断。商店、战前、路边战斗、图鉴、背包同一张卡。
const EFFECT_POINTS := [34,32,30,28,26,24] # 字号（大字号再乘 1.25）；画出来不小于 30 逻辑像素，即 1280×720 下 20 像素
const NOTE_POINT := 24                      # 画出来不小于 24 逻辑像素，即 1280×720 下 16 像素
const EFFECT_FLOOR := 30
const NOTE_FLOOR := 24
const NOTE_EDGE := 20.0   # 小字离卡底至少这么多

var side_rows: Array[Dictionary] = []      # 给检查用：这张卡画了哪些效果行（文字、框、字号）

## 合成升级（两边都有、等级变了、没有报错）：右侧仍是一张卡，标题写「1 级 → 2 级」，变了的数字标色。
func merging() -> bool:
	return columns.size() == 2 and reason == "" and not columns[0].is_empty() and not columns[1].is_empty() \
		and int(columns[0].get("tier",0)) != int(columns[1].get("tier",0))

func side_card(card: Dictionary, r: Rect2, before: Dictionary = {}) -> void:
	side_rows.clear()
	_gap = 6.0
	UI.draw(self,"info-frame",r)   # 钉扣说明卡（统筹 12-28 界面零件）
	var x: float = r.position.x+16
	var w: float = r.size.x-32
	var y: float = r.position.y+10
	var scale: float = 1.25 if large else 1.0
	var bottom: float = r.end.y-8
	# 效果：从大到小试，放得下就用；画出来最小 30（1280×720 下 20 像素）。最小字号都放不下时标题区收紧一点。
	var effects: Array[String] = Copy.rows(card)
	var extras: Array[String] = side_extras(card)
	var note_pt: int = NOTE_POINT
	var points: Array = EFFECT_POINTS.filter(func(p: int) -> bool: return roundi(p*scale) >= EFFECT_FLOOR)
	var pt: int = points.back()
	var head: Array = [54,40,8]
	var extra_info: Array[Dictionary] = extra_rows(card)
	var ew: float = w-(EXTRA_ICON+8 if extra_info.any(func(e: Dictionary) -> bool: return e.group != "") else 0.0)   # 带图标的几行让出图标那一截
	var need: float = _block_height(effects,pt,w,scale)+_block_height(extras,note_pt,ew,scale)+Tags.block_height(card,w,roundi(pt*scale),_body)
	if need > bottom-y-102:
		head = [46,34,4]
		_gap = 3.0
		if large:
			note_pt = ceili(NOTE_FLOOR/scale)   # 大字号下配件、缺陷按画出来的大小守 16 像素底线
	var extras_h: float = _block_height(extras,note_pt,ew,scale)
	var level: String = str(TIERS[clampi(int(card.get("tier",0)),0,3)])
	if not before.is_empty():
		level = str(TIERS[clampi(int(before.get("tier",0)),0,3)])+" to "+level
	words(Rect2(x,y,w,head[0]-2),str(card.get("name",""))+"  "+level,36,INK,true)
	y += head[0]
	# 拖着货时（买下、挪位）小字那行换成这一下会怎样：「先挂第 3 格 · 剩 5 金币」
	var doing: String = captions[1] if captions.size() == 2 and before.is_empty() else ""
	words(Rect2(x,y,w,head[1]-6),doing if doing != "" else Tags.head(card).replace(" · ","  ·  "),24,GREEN if doing != "" else PLUM,doing != "")
	y += head[1]
	draw_line(Vector2(x,y),Vector2(x+w,y),INK,2)
	y += head[2]
	# 本事小标签另起一行，字和效果同一档：字号连同标签一起试
	for p: int in points:
		if Tags.block_height(card,w,roundi(p*scale),_body)+_block_height(effects,p,w,scale)+extras_h <= bottom-y:
			pt = p
			break
	y = tag_row(card,Rect2(x,y,w,0),pt)
	var old_rows: Array[String] = []
	if not before.is_empty():
		old_rows = Copy.rows(before)
	for k: int in effects.size():
		var text: String = effects[k]
		var h: float = _block_height([text],pt,w,scale)
		if before.is_empty():
			words(Rect2(x,y,w,h),text,pt,INK,false,0,_wrap_count(text,pt,w,scale))
		else:
			_marked(Rect2(x,y,w,h),text,old_rows[k] if k < old_rows.size() else "",pt,scale)
		side_rows.append({"text":text,"box":Rect2(x,y,w,h),"point":pt})
		y += h
	# 配件、缺陷这些也是效果，跟在后面用小一号，同样永远全显示
	# 强化、缺陷、配件这几行前面带它们的图标，悬停看名字和效果
	for k: int in extras.size():
		var text: String = extras[k]
		var h: float = _block_height([text],note_pt,ew,scale)
		var tx: float = x+w-ew
		var info: Dictionary = extra_info[k] if k < extra_info.size() else {}
		if str(info.get("group","")) != "":
			var edge: float = minf(EXTRA_ICON,h-2)
			var icon := Rect2(x,y+(h-edge)*0.5,edge,edge)
			if mark(info.group,info.id,icon):
				tip(icon,info.title,info.effect)
		words(Rect2(tx,y,ew,h),text,note_pt,PLUM,false,0,_wrap_count(text,note_pt,ew,scale))
		side_rows.append({"text":text,"box":Rect2(tx,y,ew,h),"point":note_pt})
		y += h
	# 名词解释：放不下就少放；「N 级解锁」最后
	# 钉扣卡底边有一截厚边，小字留到厚边以上；放不下就少写一条，不压在边上
	var note_bottom: float = r.end.y-NOTE_EDGE
	var star: String = _star_line(card)
	var star_h: float = _block_height([star],note_pt,w,scale) if star != "" else 0.0
	for i: int in footnotes.size():
		var text: String = footnotes[i].replace("  ",": ")
		var h: float = _block_height([text],note_pt,w,scale)
		if y+h+star_h > note_bottom:
			break
		words(Rect2(x,y,w,h),text,note_pt,INK.lerp(PLUM,0.5),false,0,_wrap_count(text,note_pt,w,scale))
		if i < note_keys.size():
			note_boxes.append({"key":note_keys[i],"rect":Rect2(x,y,w,h)})
		y += h+4
	if star != "" and y+star_h <= note_bottom:
		words(Rect2(x,y,w,star_h),star,note_pt,PLUM,false,0,_wrap_count(star,note_pt,w,scale))
	if not pending.is_empty():
		Notes.mark_seen(pending)
		pending = {}

## 一行效果，和合成前同一行比，变了的数字用绿色加粗画。换行和 words 一样走 wrap_text。
func _marked(box: Rect2, text: String, old: String, pt: int, scale: float) -> void:
	var px: int = roundi(pt*scale)
	var changed := {}
	var now_nums: Array = _numbers(text)
	var old_nums: Array = _numbers(old)
	for i: int in now_nums.size():
		if i >= old_nums.size() or now_nums[i].v != old_nums[i].v:
			for c: int in range(now_nums[i].at,now_nums[i].at+now_nums[i].v.length()):
				changed[c] = true
	var lines: PackedStringArray = wrap_text(_body,text,px,box.size.x)
	var advance: float = px*1.17
	var y: float = box.get_center().y-(lines.size()-1)*advance/2.0
	var at: int = 0
	for line: String in lines:
		var x: float = box.position.x
		var base: float = y+(_body.get_ascent(px)-_body.get_descent(px))/2
		at = text.find(line,at)
		var start := 0
		while start < line.length():
			var hot := changed.has(at+start)
			var end := start+1
			while end < line.length() and changed.has(at+end) == hot:
				end += 1
			x = box.position.x+width(_body,line.left(start),px)
			var run := line.substr(start,end-start)
			Cut.ink(self,_body,Vector2(roundf(x),roundf(base)),run,HORIZONTAL_ALIGNMENT_LEFT,-1,px,GREEN if hot else INK)
			if hot:
				Cut.ink(self,_body,Vector2(roundf(x)+1,roundf(base)),run,HORIZONTAL_ALIGNMENT_LEFT,-1,px,GREEN)
			start = end
		x = box.position.x+width(_body,line,px)
		at += line.length()
		audit.append({"layer":layer,"text":line,"rect":Rect2(box.position.x,y-px*0.5,x-box.position.x,px),"box":box,"size":px,"cut":false})
		y += advance

static func _numbers(text: String) -> Array:
	var out: Array = []
	var run := ""
	for i: int in text.length()+1:
		var c: String = text[i] if i < text.length() else ""
		if c != "" and (c.is_valid_int() or (c == "." and run != "")):
			run += c
		elif run != "":
			out.append({"v":run,"at":i-run.length()})
			run = ""
	return out

func _wrap_count(text: String, pt: int, w: float, scale: float) -> int:
	return maxi(1,wrap_text(_body,text,roundi(pt*scale),w).size())

var _gap: float = 6.0   # 右侧卡上每段之间的空；挤的时候收到 3

func _block_height(texts: Array, pt: int, w: float, scale: float) -> float:
	var h := 0.0
	for text: Variant in texts:
		h += _wrap_count(str(text),pt,w,scale)*roundi(pt*scale)*1.17+_gap
	return h

func _star_line(card: Dictionary) -> String:
	if not card.get("star") is Dictionary or str(card.star.get("text","")) == "" or bool(card.star.get("on",false)):
		return ""
	var text: String = Copy.pov_text(str(card.star.text)) if Copy.foe_view(card) else str(card.star.text)
	return Copy.star_line(TIERS[clampi(int(card.star.get("tier",2)),0,3)],text)

## 17：现在／之后不再上下两张卡翻页（第一屏一模一样，差别要滚下去才看得到）。
## 只列变了的句子：新增的、变了的写「之后」那句，没了的写「No longer: 」；做不成时原因写在最下面（按钮上方）。
func diff_card(r: Rect2) -> void:
	side_rows.clear()
	_gap = 6.0
	UI.draw(self,"info-frame",r)   # 钉扣说明卡（统筹 12-28 界面零件）
	var before: Dictionary = columns[0]
	var after: Dictionary = columns[1]
	var subject: Dictionary = after if not after.is_empty() else before
	var x: float = r.position.x+16
	var w: float = r.size.x-32
	var y: float = r.position.y+10
	var scale: float = 1.25 if large else 1.0
	words(Rect2(x,y,w,52),str(subject.get("name",""))+"  "+str(TIERS[clampi(int(subject.get("tier",0)),0,3)]),36,INK,true)
	y += 54
	var sub: String = captions[1] if captions.size() > 1 else ""
	words(Rect2(x,y,w,34),sub if sub != "" else "Changes",24,PLUM,sub != "")
	y += 38
	draw_line(Vector2(x,y),Vector2(x+w,y),INK,2)
	y += 8
	var old_rows: Array[String] = []
	var new_rows: Array[String] = []
	if not before.is_empty():
		old_rows.append_array(Copy.rows(before)+side_extras(before))
	if not after.is_empty():
		new_rows.append_array(Copy.rows(after)+side_extras(after))
	var rows: Array[Dictionary] = diff_rows(old_rows,new_rows,not after.is_empty())
	var reason_h: float = _block_height([reason],NOTE_POINT,w,scale)+8 if reason != "" else 0.0
	var texts: Array = rows.map(func(e: Dictionary) -> String: return e.text)
	var pt: int = EFFECT_POINTS.back()
	for p: int in EFFECT_POINTS:
		if roundi(p*scale) >= EFFECT_FLOOR and _block_height(texts,p,w,scale) <= r.end.y-8-reason_h-y:
			pt = p
			break
	for e: Dictionary in rows:
		var h: float = _block_height([e.text],pt,w,scale)
		words(Rect2(x,y,w,h),e.text,pt,e.color,false,0,_wrap_count(e.text,pt,w,scale))
		side_rows.append({"text":e.text,"box":Rect2(x,y,w,h),"point":pt})
		y += h
	if reason != "":
		var h: float = reason_h-8
		words(Rect2(x,r.end.y-8-h,w,h),reason,NOTE_POINT,PLUM,true,0,_wrap_count(reason,NOTE_POINT,w,scale))

## 第五轮 18：按效果比，不按整句比。整句拆成一个个分句（按「。」），数字抹掉当「样子」：
## 样子在两边都有就是同一个效果（数变了写新的那句），只在之前有的才是「不再」，只在之后有的是新的。
static func clauses(rows: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for row: String in rows:
		for part: String in row.split(".",false):
			var t: String = part.strip_edges()
			if t != "":
				out.append(t+".")
	return out

static func shape_of(text: String) -> String:
	return RegEx.create_from_string("[0-9.]+").sub(text,"#",true)

static func diff_rows(old_rows: Array[String], new_rows: Array[String], done: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var olds: Array[String] = clauses(old_rows)
	var news: Array[String] = clauses(new_rows)
	var old_shapes: Array = olds.map(func(t: String) -> String: return shape_of(t))
	var new_shapes: Array = news.map(func(t: String) -> String: return shape_of(t))
	for t: String in news:
		if olds.has(t):
			continue
		out.append({"text":t,"color":INK})   # 新的效果，或者数变了的那句
	if done:
		for i: int in olds.size():
			if not news.has(olds[i]) and not new_shapes.has(old_shapes[i]):
				out.append({"text":"No longer: "+olds[i],"color":PLUM})
	if out.is_empty():
		out.append({"text":"No change." if done else "Can't do that. No change.","color":PLUM})
	return out

func side_extras(card: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for e: Dictionary in extra_rows(card):
		out.append(e.text)
	return out

const EXTRA_ICON := 34.0
const SLOT_KEYS := ["mouth","lining","","bottom"]

## 说明栏效果后面那几行：第一次什么时候动、配件（口、垫、底）、里面装着、每个强化一行、缺陷、当天那句。
## 带图标的给 group 和 id（配件、强化、缺陷），悬停说明用 title 和 effect。
func extra_rows(card: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var plain := func(text: String) -> Dictionary: return {"text":text,"group":"","id":"","title":"","effect":""}
	if Shelf.first_secs(card) != "":
		out.append(plain.call(Shelf.first_text(card)))   # 第五轮 10：第一次什么时候动（架上那件左上角也写着）
	var parts: Array[String] = Copy.slots(card,0)
	var patch: Dictionary = card.patched if card.get("patched") is Dictionary else {}
	for i: int in 4:
		if parts[i].is_empty():
			continue
		var text: String = ["Part","Part","Inside","Part"][i]+":" + parts[i]
		var p: Variant = patch.get(SLOT_KEYS[i]) if SLOT_KEYS[i] != "" else null
		if p is Dictionary and str(p.get("id","")) != "":
			out.append({"text":text,"group":"parts","id":str(p.id),"title":"Part · "+str(p.get("name","")),"effect":str(p.get("text",""))})
		else:
			out.append(plain.call(text))
	for d: Variant in card.get("dents",[]):
		var name: String = Copy.describe(d)
		if name == "":
			continue
		if d is Dictionary:
			# 一个强化一行：名字后面接一句效果（跟配件一样，用悬停说明里那句），放不下就这一行折行，字号不缩
			var said: String = str(d.get("name",""))+("  "+str(d.text) if str(d.get("text","")) != "" else "")
			out.append({"text":"Perk: "+(said if said.strip_edges() != "" else name),"group":"dents","id":str(d.get("id",d.get("name",""))),
				"title":"Perk · "+str(d.get("name","")),"effect":str(d.get("text",""))})
		else:
			out.append(plain.call("Perk: "+name))
	if card.get("flaw") is Dictionary:
		var f: Dictionary = card.flaw
		out.append({"text":"Flaw: %s" % str(f.get("clause",f.get("name",""))),"group":"flaws","id":str(int(f.get("n",0))),
			"title":"Flaw · "+str(f.get("name","")),"effect":str(f.get("clause",""))})
	if not str(card.get("day_line","")).is_empty():
		out.append(plain.call(str(card.day_line)))
	return out
