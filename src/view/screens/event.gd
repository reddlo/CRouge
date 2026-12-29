extends "res://src/view/screens/workbench.gd"

var spoken: int = 1
var cursor: int = 0
var pace: float
var revealed: float
var length: int
var actor_rect: Rect2
## 交托付以后：收的人第一句是 reply，其余在 reply_more，最后一条是拿到什么（gain），逐条点。
var reply_step: int = 0
## 14 第 7 条：「一口气听完」把几句全摆出来（transcript），点「听完了」才出选项；选项刚出来半秒内不接点击。
var transcript: bool = false
var _choices_open: bool = false
var _choices_ready: bool = false
const CHOICE_GUARD := 0.5
var _reply_key: String = ""
var _mask_of: Texture2D
var _paper_cut: Texture2D

## 审查四 11：在架子里整理一下，骨架回一个新画面；同一场事件就接着刚才那一句，架子也照样开着，不从头播。
var _scene_key: String = ""
var _shelf_open: bool = false

func open_panel(id: String) -> void:
	_shelf_open = id == "shelf"
	super.open_panel(id)

## 在架子里挪了一下（send 会先把弹层关掉）：记着架子开着，新画面回来照样开。
func send(action: Dictionary) -> void:
	var keep: bool = overlay == "shelf"
	super.send(action)
	_shelf_open = keep

func reset_page() -> void:
	var heard: int = spoken
	var kept_cursor: int = cursor
	var was_shelf: bool = _shelf_open
	var scene: String = JSON.stringify([body.get("who"),body.lines.map(func(l: Variant) -> String: return str(l.get("text",l.get("aside","")) if l is Dictionary else l)),
		body.choices.map(func(c: Dictionary) -> String: return str(c.get("text","")))])
	# 只有「在架子里整理了一下、同一场事件的新画面」才接着听；别的刷新照常从头播
	var same: bool = scene == _scene_key and was_shelf
	_scene_key = scene
	super.reset_page()
	transcript = false
	_choices_open = false
	_choices_ready = false
	var key: String = JSON.stringify([body.get("reply"),body.get("reply_more",[]),body.get("gain","")])
	if key != _reply_key:
		_reply_key = key
		reply_step = 0
	spoken = body.lines.size() if finished() else mini(1,body.lines.size())
	if same and not finished():
		spoken = clampi(heard,mini(1,body.lines.size()),body.lines.size())
	_shelf_open = false
	if same and was_shelf:
		overlay = "shelf"
		_shelf_open = true
	var pref: int = int(view.get("settings",{}).get("dialogue",2))
	pace = [16.0,36.0,0.0][clampi(pref,0,2)] if motion > 0 else 0.0
	start_line()
	if same:
		revealed = length   # 接着听的那句直接整句摆出来，不再一个字一个字打
	if refreshed and kept_cursor < body.choices.size() and body.choices[kept_cursor].ok:
		cursor = kept_cursor   # 同一页刷新不改选中的那项（第五轮 1）
		return
	cursor = 0
	for i: int in body.choices.size():
		if body.choices[i].ok:
			cursor = i
			break

func finished() -> bool:
	return body.get("reply") != null or (body.choices.is_empty() and can("next") and not can("choose"))

func inline_news() -> bool:
	return true

func replies() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if body.get("reply") is Dictionary:
		out.append(body.reply)
	for row: Variant in body.get("reply_more",[]):
		if row is Dictionary:
			out.append(row)
	if str(body.get("gain","")).strip_edges() != "":
		out.append({"who":"","aside":str(body.gain)})
	return out

func current() -> Dictionary:
	if finished():
		var seq := replies()
		return seq[clampi(reply_step,0,seq.size()-1)] if not seq.is_empty() else {}
	return body.lines[spoken-1] if spoken > 0 else {}

func utterance(line: Dictionary) -> String:
	for field: String in ["text","aside"]:
		var value: Variant = line.get(field)
		if value is String and value.strip_edges() not in ["","<null>"]:
			return value.strip_edges()
	return ""

func start_line() -> void:
	length = 0
	revealed = 1
	if pace > 0:
		length = utterance(current()).length()
		set_process(true)

func _process(delta: float) -> void:
	super._process(delta)
	if revealed < length:
		if overlay == "" and turn == 0:
			revealed = minf(length,revealed+pace*delta)
		set_process(true)

func guiding() -> bool:
	return super.guiding() and (guide.get("point","") != "choices.marks" or spoken >= body.lines.size())

func hover(z: Dictionary) -> void:
	if z.get("id","").begins_with("answer") and z.why == "":
		cursor = int(z.id.trim_prefix("answer"))

func activate(z: Dictionary) -> void:
	match z.id:
		"more","speech":
			if finished():
				reply_step = mini(replies().size()-1,reply_step+1)
			else:
				spoken = mini(body.lines.size(),spoken+1)
			start_line()
		"all":
			# 第七轮试玩：点了「跳过对话」直接到选项，不再停在整段回看那一页、再点一次「去选择」；没有选项的到「离开」
			spoken = body.lines.size()
			length = 0
			transcript = false
		"heard":
			transcript = false
		"rack":
			open_panel("shelf")
		_:
			super.activate(z)

func paint() -> void:
	world.paint(self,margin,1.0)
	var line: Dictionary = current()
	var speaker: String = "" if line.get("who") == null else str(line.who)
	if speaker == "<null>":
		speaker = ""
	var state: String = mood(body)
	if speaker == body.who and (line.has("mood") or line.has("pose") or line.has("emotion") or line.has("state")):
		state = mood(line)
	cast_member(body.who,state)
	var txt: String = utterance(line)
	var choosing: bool = not finished() and spoken >= body.lines.size() and not body.choices.is_empty()
	_rows = answer_rows() if choosing and not transcript else ([] as Array[Dictionary])
	var paper: float = paper_top()
	if body.who != "" and speaker != body.who:
		var plate_y: float = minf(599,paper-84)
		var plate_x: float = 560
		if is_new_art(str(body.who),state) and actor_rect.size.x > 0:
			# 新图：名牌贴在它脚下
			plate_y = minf(actor_rect.end.y-8,paper-72)
			plate_x = clampf(actor_rect.get_center().x-270,20,700)
		slab(Rect2(plate_x,plate_y,540,72),PLUM)
		name_plate(Rect2(plate_x+7,plate_y,526,71),str(body.who),28)
	# 16：顶上照样是信息栏和系统区；看架子、委托是本页的次按钮，放在信息栏下面
	header()
	# 第五轮 5：垫一条纸色底，按钮跟背景的黑色图画分得开
	var strip_w: float = 460.0 if not quests.is_empty() else 236.0
	draw_rect(Rect2(12,90,strip_w,84),PAPER)
	draw_rect(Rect2(12,90,strip_w,84),INK,false,2)
	var rack_w := 212.0 if quests.is_empty() else 134.0
	button("rack",Rect2(24,100,rack_w,64),"Shelf",{},false,"",28)
	quest_tab(Rect2(24+rack_w+14,100,422-rack_w,64))
	if finished() and txt.is_empty():
		stage_exit()
		return
	slab(Rect2(-margin.x-12,paper,size.x+24,1138-paper),PAPER)
	if choosing and transcript:
		whole_talk()
		button("heard",Rect2(1360,942,480,98),"Choose",{},true)
	elif choosing:
		if not _choices_open:
			_choices_open = true
			_choices_ready = false
			if is_inside_tree():
				get_tree().create_timer(CHOICE_GUARD).timeout.connect(func() -> void: _choices_ready = true)
		last_words(speaker,txt)
		answers()
	else:
		stage()
		speech(speaker,txt)
		if finished() and reply_step+1 < replies().size():
			target("speech",Rect2(38,706,1825,225))
			button("more",Rect2(1360,942,480,98),"Next",{},true)
		elif finished():
			button("next",Rect2(1360,942,480,98),"Leave",{"do":"next"},true)
		else:
			target("speech",Rect2(38,706,1825,225))
			button("all",Rect2(882,942,433,98),"Skip",{},false,"",33)
			button("more",Rect2(1360,942,480,98),"Next",{},true)

const STAND_X := 380.0   # 新立绘在事件里站的横向中心（1920 坐标）

# 居民只上前景斜板。墨迹以外留窄纸缝，避免人和身后的摊印成同一块黑。
func cast_member(who: String, state: String) -> void:
	actor_rect = Rect2()
	if who == "":
		return
	var fresh: bool = is_new_art(who,state)
	var tex: Texture2D = portrait(who,state,fresh)
	if tex == null:
		return
	var src: Rect2 = bounds_for(who,state,tex)
	actor_rect = actor_place(who,state,src,fresh)
	if not world.is_new():
		beam(Rect2(117,641,899,89),-49)   # 旧场景没有近处板面，补一块；新场景自己画了板
	if not fresh and DisplayServer.get_name() != "headless":
		cut_gap(tex,src)   # 旧刀刻图才垫剪纸白边；新图自带粗轮廓
	draw_texture_rect_region(tex,actor_rect,src)

## 居民站在前景斜板上的框：按立绘有效区等比放进固定的一块（倒倒站着时矮一截）。剪纸边按这个框的大小算。
## fresh：新画风立绘，长边收到 510（1280 宽下 340 像素），站在场景左下的留白里（docs/design/scenes/batches 布局甲 x 0–640），不挡场景。
static func actor_place(who: String, state: String, src: Rect2, fresh: bool = false) -> Rect2:
	var area := Vector2(791,517)
	var foot: float = 613
	if who == "倒倒" and state == "idle":
		area.y = 561
		foot = 557
	if fresh:
		area = Vector2(510,510).min(area)
	var fit: Vector2 = area/src.size
	var span: Vector2 = src.size*minf(fit.x,fit.y)
	var x: float = (STAND_X-span.x*0.5) if fresh else minf(715-span.x*0.5,1011-span.x)
	return Rect2(Vector2(x,foot-span.y),span)

## 打包前算好的剪纸边（tools/art/derive_art.gd）：立绘旁边 paper-<姿态>-<宽>x<高>.png，宽高对不上就当场算。
static func paper_path(tex: Texture2D, extent: Vector2i) -> String:
	var p := tex.resource_path
	return "%s/paper-%s-%dx%d.png" % [p.get_base_dir(),p.get_file().get_basename(),extent.x,extent.y] if p != "" else ""

## 剪纸边：立绘有效区缩到框的大小，四周留 EDGE，按透明度长出 EDGE 那么宽的一圈纸（LA8：亮度全白，透明度是纸）。
const EDGE := 10
static func paper_image(source: Image, src: Rect2, extent: Vector2i) -> Image:
	var stamp: Image = source.get_region(Rect2i(src))
	stamp.resize(extent.x,extent.y,Image.INTERPOLATE_BILINEAR)
	var dim := extent+Vector2i.ONE*EDGE*2
	var canvas := Image.create_empty(dim.x,dim.y,false,stamp.get_format())
	canvas.blit_rect(stamp,Rect2i(Vector2i.ZERO,extent),Vector2i.ONE*EDGE)
	var mask := BitMap.new()
	mask.create_from_image_alpha(canvas,0.25)
	mask.grow_mask(EDGE,Rect2i(Vector2i.ZERO,dim))
	# L8 灰度只作透明度。先让每个像素成为 [灰度,255]，再倒转像素序和字节序，
	# 就得到 [255,灰度]。连全透明的像素也是白底，插值时不会渗进黑边。
	var img: Image = mask.convert_to_image()
	img.convert(Image.FORMAT_LA8)
	img.flip_x()
	img.flip_y()
	var bytes: PackedByteArray = img.get_data()
	bytes.reverse()
	return Image.create_from_data(img.get_width(),img.get_height(),false,Image.FORMAT_LA8,bytes)

func cut_gap(tex: Texture2D, src: Rect2) -> void:
	var _c := FrameCost.begin()
	_cut_gap_raw(tex, src)
	FrameCost.add("剪纸边", _c)
	

func _cut_gap_raw(tex: Texture2D, src: Rect2) -> void:
	if _mask_of != tex:
		var extent := Vector2i(actor_rect.size.ceil())
		var pre := paper_path(tex,extent)
		if pre != "" and ResourceLoader.exists(pre):
			_paper_cut = load(pre) as Texture2D
		else:
			var source: Image = tex.get_image()
			if source.is_compressed():
				source.decompress()
			_paper_cut = ImageTexture.create_from_image(paper_image(source,src,extent))
		_mask_of = tex
	draw_texture_rect(_paper_cut,actor_rect.grow(EDGE),false,BASE)

func bounds_for(who: String, state: String, tex: Texture2D) -> Rect2:
	var poses: Dictionary = _residents.get("poses",{}).get(resident_id(who),{})
	var b: Array = poses.get(state,poses.get("idle",{})).get("bounds",[])
	if b.size() != 4:
		return Rect2(Vector2.ZERO,tex.get_size())
	return Rect2(b[0],b[1],b[2]-b[0],b[3]-b[1])

func stage_exit() -> void:
	slab(Rect2(-margin.x-10,822,size.x+20,313),PAPER,-14)
	words(Rect2(61,844,1289,85),body.get("title",""),54,INK,true)
	words(Rect2(65,938,1272,109),body.stage,31,PLUM,false,0,3)
	button("next",Rect2(1428,899,401,112),"Leave",{"do":"next"},true)

func stage() -> void:
	words(Rect2(58,707,568,105),body.get("title",""),59,INK,true)
	words(Rect2(61,823,567,214),body.stage,29,PLUM,false,0,6)
	shape([676,732,690,717,680,1044,669,1026],INK)

func speech(speaker: String, txt: String) -> void:
	var prefix: float = signature(speaker,Vector2(729,706),126)
	var x: float = 739+prefix
	var reveal: int = int(revealed) if revealed < length else -1
	# 旁白（没人说话）不画名牌，往上用到名牌那一块（让开右上角「几 / 几」）：三句七十来个字大字号也放得下，字号不缩
	var top: float = 793.0 if speaker != "" else 766.0
	words(Rect2(x,top,1850-x,928-top),txt,36,INK,false,0,4,reveal)
	if not finished() and not body.lines.is_empty():
		words(Rect2(1630,702,208,70),"%d / %d" % [spoken,body.lines.size()],27,PLUM,false,2)
	elif finished() and replies().size() > 1:
		words(Rect2(1630,702,208,70),"%d / %d" % [reply_step+1,replies().size()],27,PLUM,false,2)
	# 当场的得失跟在最后一句回话下面，小字，不另弹一层。
	if finished() and reply_step+1 >= replies().size() and not news_now.is_empty():
		# 骨架的句子自带动词（「得了一件……」「……送到了」），照原句写，不另加前缀；放不下折两行。
		words(Rect2(x,928,1340-x,104),", ".join(news_now),24,PLUM,false,0,2)

func last_words(speaker: String, txt: String) -> void:
	var y: float = 706
	if guiding():
		y = 811 if cursor == 0 else 698
	signature(speaker,Vector2(54,y),80)
	var reveal: int = int(revealed) if revealed < length else -1
	var h: float = 151 if guiding() else 239
	words(Rect2(59,y+90,613,h),txt,32,INK,false,0,6,reveal)

func signature(who: String, at: Vector2, span: float) -> float:
	if who == "":
		return 0
	var gap: float = 0
	if who != body.who:
		if who == "全场":
			chatter(at,span)
		else:
			var model: String = {"薄的":"两片","厚的":"两片","小的":"隔代","旧提手":"提手"}.get(who,who)
			head(model,Rect2(at,Vector2(span,span)),mood(current()))
		gap = span+21
	slab(Rect2(at+Vector2(gap,1),Vector2(540,74)),PLUM,-4)
	name_plate(Rect2(at+Vector2(gap+9,0),Vector2(522,71)),who,30)
	return gap

## 名牌：名字；头两回见它时底下再带一行「它是谁」（roles.json 的 is，写作线第 6 条），两行都在名牌里，不挤下面的话。
func name_plate(r: Rect2, who: String, point: int) -> void:
	var is_text: String = str(body.get("who_is",{}).get(who,"")) if body.get("who_is") is Dictionary else ""
	if is_text == "":
		words(r,with_role(who),point,PAPER,true,1)
		return
	words(Rect2(r.position,Vector2(r.size.x,r.size.y*0.56)),with_role(who),point-2,PAPER,true,1)
	words(Rect2(r.position+Vector2(0,r.size.y*0.52),Vector2(r.size.x,r.size.y*0.48)),is_text,24,PAPER,false,1)

func chatter(at: Vector2, span: float) -> void:
	# 群声用场上和场外的人物叠印，不给「全场」杜撰一张脸。
	var crowd: Array[String] = []
	for row: Dictionary in body.lines:
		var name: String = str(row.get("who",""))
		if name in PINYIN and not name in crowd:
			crowd.append(name)
	if crowd.is_empty():
		crowd.append(body.who)
	for i: int in mini(3,crowd.size()):
		var area := Rect2(at+Vector2(i*span*0.12,i*span*0.43),Vector2(span*0.92,span*0.59))
		head(crowd[i],area,"idle")

func head(who: String, area: Rect2, state: String) -> void:
	var tex: Texture2D = portrait(who,state)
	if tex == null:
		return
	var src: Rect2 = bounds_for(who,state,tex)
	if who == "倒倒":
		src.position.y += src.size.y*0.68
		src.size.y *= 0.32
	else:
		src.size.y = minf(src.size.y,maxf(src.size.x*0.82,src.size.y*0.51))
	var ratio: Vector2 = area.size/src.size
	var span: Vector2 = src.size*minf(ratio.x,ratio.y)
	draw_texture_rect_region(tex,Rect2(area.get_center()-span*0.5,span),src)

## 一口气听完：这一场的几句话从头到尾摆在对白区，谁说的写在前头。
func whole_talk() -> void:
	var rows: Array[String] = []
	for line: Dictionary in body.lines:
		var who: String = "" if line.get("who") == null else str(line.who)
		if who == "<null>":
			who = ""
		var said: String = utterance(line)
		if not said.is_empty():
			rows.append((with_role(who)+":" if who != "" else "")+said)
	var box := Rect2(729,696,1130,240)
	# 按每句要几行分高度（长句多分一点）：均分时四句以上每句只剩一行，大字号下长句出框
	var px: int = roundi(28*(1.25 if large else 1.0))
	var need: Array[int] = []
	var total: int = 0
	for row: String in rows:
		need.append(maxi(1,ceili(width(_body,row,px)/box.size.x)))
		total += need[-1]
	var y: float = box.position.y
	for i: int in rows.size():
		var h: float = box.size.y*need[i]/maxi(1,total)
		var lines: int = maxi(need[i],floori(h/(px*1.17)))
		words(Rect2(box.position.x,y,box.size.x,h),rows[i],28,INK,false,0,lines)
		y += h

func trigger(id: String) -> void:
	if id.begins_with("answer") and not _choices_ready:
		return
	super.trigger(id)

## 选项后面的小字：剧情线每条前面带「＋」（好处）或「－」（坏处，marks.gd 的 loss）。好的在前、坏的在后，
## 不带号的（之后才知道的、只借今晚……）夹在中间。好处苔绿、坏处灰紫，每条垫一小块纸色底，深色条、橙色选中条上都读得清；
## 去了颜色也靠加减号分得开。
const MARK_GAP := 8.0
static func sorted_marks(marks: Array) -> Array[Dictionary]:
	var good: Array[Dictionary] = []
	var plain: Array[Dictionary] = []
	var bad: Array[Dictionary] = []
	for m: Variant in marks:
		var t: String = str(m).strip_edges()
		if t.begins_with("-"):
			bad.append({"text":t,"kind":"bad"})
		elif t.begins_with("+"):
			good.append({"text":t,"kind":"good"})
		elif t != "":
			plain.append({"text":t,"kind":"plain"})
	return good+plain+bad

func mark_color(kind: String) -> Color:
	return GREEN if kind == "good" else (PLUM.lerp(Color("8d8794"),0.35) if kind == "bad" else INK)

## 小字一块一块往右靠着排，一行放不下就折行；一条本身比整行还长就在块里折成几行。
## 返回每块相对小字区右上角的位置（rect）、块里几行字（lines）和整块多高（height）。
func mark_layout(marks: Array[Dictionary], room: float) -> Dictionary:
	var px: int = 30 if large else 24
	var line_h: float = px*1.17
	var rows: Array = [[]]
	var used: float = 0.0
	for m: Dictionary in marks:
		var w: float = width(_body,m.text,px)+16
		var lines: int = 1
		if w > room:
			w = room
			lines = wrap_text(_body,m.text,px,room-16).size()
		if used > 0 and used+MARK_GAP+w > room:
			rows.append([])
			used = 0.0
		used += (MARK_GAP if used > 0 else 0.0)+w
		rows.back().append({"text":m.text,"kind":m.kind,"w":w,"lines":lines})
	var out: Array[Dictionary] = []
	var y: float = 0.0
	for row: Array in rows:
		if row.is_empty():
			continue
		var x: float = -MARK_GAP
		var tall: int = 1
		for chip: Dictionary in row:
			x += chip.w+MARK_GAP
			tall = maxi(tall,chip.lines)
		for chip: Dictionary in row:
			out.append({"text":chip.text,"kind":chip.kind,"lines":chip.lines,"rect":Rect2(-x,y,chip.w,chip.lines*line_h+2)})
			x -= chip.w+MARK_GAP
		y += tall*line_h+2+3
	return {"chips":out,"height":maxf(0.0,y-3)}

## 选项条：选项文字和小字各占各的宽度。小字整块放得进右边（一两行、每条不折）就并排；
## 放不下就整块挪到选项文字下面一行，用满整条宽，选项条跟着加高。字号都不缩。
const BAR_X := 731.0
const BAR_W := 1143.0
const TEXT_X := 753.0
const RIGHT := 1847.0
const BARS_BOTTOM := 946.0   # 三项都排在「下一句」那块（y≥942）上面，连点不会落到选项上
const PAPER_TOP := 683.0
var _rows: Array[Dictionary] = []

func answer_rows() -> Array[Dictionary]:
	var px_tag: int = 30 if large else 24
	var px_label: int = 38 if large else 30
	var full: float = RIGHT-TEXT_X
	var out: Array[Dictionary] = []
	for i: int in body.choices.size():
		var c: Dictionary = body.choices[i]
		var marks: Array[Dictionary] = sorted_marks(c.get("marks",[]))
		var why: String = "" if c.ok else (str(c.why) if str(c.get("why","")) != "" else "Can't pick this now.")   # 压暗的选项一定写原因（审查四 1）
		var label: String = "%d   %s" % [i+1,c.text]
		var label_w: float = width(_cut,label,px_label)+24
		var why_h: float = px_tag*1.17+4 if why != "" else 0.0
		var side_room: float = full-label_w-24
		var lay: Dictionary = mark_layout(marks,side_room) if side_room > 160 else {}
		var side: bool = not lay.is_empty() and lay.height <= 2*(px_tag*1.17+2)+3 \
			and lay.chips.all(func(chip: Dictionary) -> bool: return chip.lines == 1) \
			and (why == "" or width(_body,why,px_tag) <= side_room)
		var e := {"c":c,"why":why,"label":label,"label_w":label_w,"why_h":why_h,"side":side}
		if side:
			e.lay = lay
			e.label_lines = 1
			e.label_h = px_label*1.17
			e.h = maxf(80,maxf(e.label_h,why_h+lay.height)+16)
		else:
			e.lay = mark_layout(marks,full)
			e.label_lines = wrap_text(_cut,label,px_label,full).size()
			e.label_h = e.label_lines*px_label*1.17
			var below: float = why_h+e.lay.height
			e.h = maxf(80,10+e.label_h+(6+below if below > 0 else 0.0)+10)
		out.append(e)
	return out

## 选项组从「下一句」那块往上排；排高了，对白区（纸底）跟着往上让，居民名牌挪到纸底上面，不压选项。
func answers_top() -> float:
	var total: float = 0.0
	for e: Dictionary in _rows:
		total += e.h+6
	return maxf(110,BARS_BOTTOM-total)

func paper_top() -> float:
	return minf(PAPER_TOP,answers_top()-14) if not _rows.is_empty() else PAPER_TOP

func answers() -> void:
	var y: float = answers_top()
	for i: int in _rows.size():
		var e: Dictionary = _rows[i]
		var c: Dictionary = e.c
		var id: String = "answer%d" % i
		var r := Rect2(BAR_X,y,BAR_W,e.h)
		var live: bool = c.ok and cursor == i and primary(id)
		# 选不了的跟别处不能点的键一个样：灰底、写原因（第八轮试玩：紫底以为能点，点了没反应）
		var fg: Color = INK if live else (PAPER if c.ok else IDLE_TEXT)
		slab(r,LIVE if live else (INK if c.ok else IDLE_FILL))
		if e.side:
			words(Rect2(TEXT_X,r.position.y,e.label_w,r.size.y),e.label,30,fg,true,0,1)
			answer_marks(e,r.get_center().y-(e.why_h+e.lay.height)*0.5,RIGHT-TEXT_X-e.label_w-24,fg)
		else:
			words(Rect2(TEXT_X,r.position.y+10,RIGHT-TEXT_X,e.label_h),e.label,30,fg,true,0,e.label_lines)
			answer_marks(e,r.position.y+10+e.label_h+6,RIGHT-TEXT_X,fg)
		option(id)
		target(id,r,{"do":"choose","i":int(c.i)},e.why)
		y += e.h+6

func answer_marks(e: Dictionary, top: float, room: float, fg: Color) -> void:
	if e.why != "":
		words(Rect2(RIGHT-room,top,room,e.why_h-4),e.why,24,fg,false,2)
		top += e.why_h
	for chip: Dictionary in e.lay.chips:
		var box: Rect2 = chip.rect
		box.position += Vector2(RIGHT,top)
		draw_rect(box,PAPER)
		words(box.grow_individual(-8,0,-8,0),chip.text,24,mark_color(chip.kind),false,2 if chip.lines > 1 else 1,chip.lines)

func paint_overlay() -> void:
	if overlay == "shelf":
		organize()
		if held.is_empty():
			primary_button("back","Continue",{})
	else:
		super.paint_overlay()
