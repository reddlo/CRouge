extends "res://src/view/screens/workbench.gd"

var spoken: int = 1
var cursor: int = 0
var pace: float
var revealed: float
var length: int
var actor_rect: Rect2
## 交托付以后：收的人第一句是 reply，其余在 reply_more，最后一条是拿到什么（gain），逐条点。
var reply_step: int = 0
var _reply_key: String = ""
var _mask_of: Texture2D
var _paper_cut: Texture2D

func reset_page() -> void:
	super.reset_page()
	var key: String = JSON.stringify([body.get("reply"),body.get("reply_more",[]),body.get("gain","")])
	if key != _reply_key:
		_reply_key = key
		reply_step = 0
	spoken = body.lines.size() if finished() else mini(1,body.lines.size())
	var pref: int = int(view.get("settings",{}).get("dialogue",2))
	pace = [16.0,36.0,0.0][clampi(pref,0,2)] if motion > 0 else 0.0
	start_line()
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
			spoken = body.lines.size()
			length = 0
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
	if body.who != "" and speaker != body.who:
		slab(Rect2(580,599,254,67),PLUM,-4)
		words(Rect2(587,596,240,65),body.who,32,PAPER,true,1)
	button("rack",Rect2(43,33,212,73),"看架子",{},false,"",30)
	quest_tab(Rect2(275,33,210,73))
	button("pause",Rect2(1712,34,157,71),"暂停",{"do":"pause"},false,"",29)
	var txt: String = utterance(line)
	var choosing: bool = not finished() and spoken >= body.lines.size() and not body.choices.is_empty()
	if finished() and txt.is_empty():
		stage_exit()
		return
	slab(Rect2(-margin.x-12,683,size.x+24,455),PAPER,-20)
	if choosing:
		last_words(speaker,txt)
		answers()
	else:
		stage()
		speech(speaker,txt)
		if finished() and reply_step+1 < replies().size():
			target("speech",Rect2(38,706,1825,225))
			button("more",Rect2(1360,942,480,98),"再听一句",{},true)
		elif finished():
			button("next",Rect2(1360,942,480,98),"走了",{"do":"next"},true)
		else:
			target("speech",Rect2(38,706,1825,225))
			button("all",Rect2(882,942,433,98),"一口气听完",{},false,"",33)
			button("more",Rect2(1360,942,480,98),"再听一句",{},true)

# 居民只上前景斜板。墨迹以外留窄纸缝，避免人和身后的摊印成同一块黑。
func cast_member(who: String, state: String) -> void:
	actor_rect = Rect2()
	if who == "":
		return
	var tex: Texture2D = portrait(who,state)
	if tex == null:
		return
	var src: Rect2 = bounds_for(who,state,tex)
	var area := Vector2(791,517)
	var foot: float = 613
	if who == "倒倒" and state == "idle":
		area.y = 561
		foot = 557
	var fit: Vector2 = area/src.size
	var span: Vector2 = src.size*minf(fit.x,fit.y)
	var x: float = minf(715-span.x*0.5,1011-span.x)
	actor_rect = Rect2(Vector2(x,foot-span.y),span)
	beam(Rect2(117,641,899,89),-49)
	if DisplayServer.get_name() != "headless":
		cut_gap(tex,src)
	draw_texture_rect_region(tex,actor_rect,src)

func cut_gap(tex: Texture2D, src: Rect2) -> void:
	const EDGE := 10
	if _mask_of != tex:
		var source: Image = tex.get_image()
		if source.is_compressed():
			source.decompress()
		var stamp: Image = source.get_region(Rect2i(src))
		var extent := Vector2i(actor_rect.size.ceil())
		stamp.resize(extent.x,extent.y,Image.INTERPOLATE_BILINEAR)
		var dim := extent+Vector2i.ONE*EDGE*2
		var canvas := Image.create_empty(dim.x,dim.y,false,stamp.get_format())
		canvas.blit_rect(stamp,Rect2i(Vector2i.ZERO,extent),Vector2i.ONE*EDGE)
		var mask := BitMap.new()
		mask.create_from_image_alpha(canvas,0.25)
		mask.grow_mask(EDGE,Rect2i(Vector2i.ZERO,dim))
		_paper_cut = paper_mask(mask)
		_mask_of = tex
	draw_texture_rect(_paper_cut,actor_rect.grow(EDGE),false,BASE)

func paper_mask(mask: BitMap) -> Texture2D:
	# L8 灰度只作透明度。先让每个像素成为 [灰度,255]，再倒转像素序和字节序，
	# 就得到 [255,灰度]。连全透明的像素也是白底，插值时不会渗进黑边。
	var img: Image = mask.convert_to_image()
	img.convert(Image.FORMAT_LA8)
	img.flip_x()
	img.flip_y()
	var bytes: PackedByteArray = img.get_data()
	bytes.reverse()
	return ImageTexture.create_from_image(Image.create_from_data(img.get_width(),img.get_height(),false,Image.FORMAT_LA8,bytes))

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
	button("next",Rect2(1428,899,401,112),"走了",{"do":"next"},true)

func stage() -> void:
	words(Rect2(58,707,568,105),body.get("title",""),59,INK,true)
	words(Rect2(61,823,567,214),body.stage,29,PLUM,false,0,6)
	shape([676,732,690,717,680,1044,669,1026],INK)

func speech(speaker: String, txt: String) -> void:
	var prefix: float = signature(speaker,Vector2(729,706),126)
	var x: float = 739+prefix
	var reveal: int = int(revealed) if revealed < length else -1
	words(Rect2(x,793,1850-x,135),txt,36,INK,false,0,4,reveal)
	if not finished() and not body.lines.is_empty():
		words(Rect2(1630,702,208,70),"%d / %d" % [spoken,body.lines.size()],27,PLUM,false,2)
	elif finished() and replies().size() > 1:
		words(Rect2(1630,702,208,70),"%d / %d" % [reply_step+1,replies().size()],27,PLUM,false,2)
	# 当场的得失跟在最后一句回话下面，小字，不另弹一层。
	if finished() and reply_step+1 >= replies().size() and not news_now.is_empty():
		var gained: String = "；".join(news_now)
		words(Rect2(x,930,1330-x,44),gained if gained.begins_with("得") else "得到："+gained,24,PLUM,false,0,1)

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
	slab(Rect2(at+Vector2(gap,1),Vector2(231,74)),PLUM,-4)
	words(Rect2(at+Vector2(gap+9,0),Vector2(213,71)),who,37,PAPER,true,1)
	return gap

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

func answers() -> void:
	for i: int in body.choices.size():
		var c: Dictionary = body.choices[i]
		var id: String = "answer%d" % i
		var r := Rect2(731,690+126*i,1143,112)
		var live: bool = c.ok and cursor == i and primary(id)
		var fg: Color = INK if live else PAPER
		slab(r,LIVE if live else (INK if c.ok else PLUM),-4)
		var tags: String = "   ".join(c.marks)
		if not c.ok:
			tags = c.why+"  "+tags
		words(Rect2(753,r.position.y,513,109),"%d   %s" % [i+1,c.text],32,fg,true,0,2)
		words(Rect2(1292,r.position.y,555,109),tags,25,fg,false,2,3)
		option(id)
		target(id,r,{"do":"choose","i":int(c.i)},"" if c.ok else c.why)

func paint_overlay() -> void:
	if overlay == "shelf":
		organize()
		if held.is_empty():
			button("back",Rect2(1485,554,357,102),"接着听",{},true)
	else:
		super.paint_overlay()
