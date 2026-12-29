extends "res://src/view/screens/screen.gd"
const Parts := preload("res://src/view/screens/page_parts.gd")
## 16：信息栏写「新的一局」；左边场景区两排六种起始能力；右边说明栏写选中那种的说明和难度，
## 下面次按钮「回到标题」、主按钮「开始这一局」。
## 还没开局，架子和背包都是空的，所以这一页不画我的区：场景区和说明栏铺到底，主按钮下面写解锁了几种。
const FORMS := ["plain","gou","dou","jia","tao","ding"]
var selected: int = -1
var rank: int

func reset_page() -> void:
	rank = int(body.get("rank",0))
	if selected >= 0 and selected < body.options.size() and not body.options[selected].locked:
		return
	selected = 0
	for i: int in body.options.size():
		if not body.options[i].locked:
			selected = i
			break

func back() -> void:
	send({"do":"title"})

func activate(z: Dictionary) -> void:
	if z.id.begins_with("handle"):
		selected = int(z.id.trim_prefix("handle"))
	elif z.id.begins_with("kind"):
		send({"do":"fam","i":int(z.id.trim_prefix("kind"))})
	elif z.id == "lower" or z.id == "higher":
		send({"do":"pick","i":rank+(-1 if z.id == "lower" else 1)})
	else:
		super.activate(z)

func paint() -> void:
	var kinds: Array = body.get("fams",[])
	var only_plain: bool = body.options.size() <= 1
	Parts.page_bar(self,"New run","Pick one group to include this run." if only_plain and not kinds.is_empty() else "Pick a starting skill.")
	Parts.side_column(self)
	if kinds.is_empty():
		for i: int in body.options.size():
			choice(i,body.options[i])
	else:
		# 重玩诊断 1：上面一排起始能力（缩小），下面一排三类物品挑一类。头两局只有普通开局，上面那排不画。
		if not only_plain:
			for i: int in body.options.size():
				small_choice(i,body.options[i])
		kind_row(kinds,int(body.get("fam_i",0)),104.0 if only_plain else 452.0)
	var op: Dictionary = body.options[selected]
	var r: Rect2 = info_card(386)
	words(Rect2(r.position.x,r.position.y,r.size.x-90,70),form_name(op,selected),48,INK,true)
	UI.draw(self,"info-rule",Rect2(r.position.x,r.position.y+72,r.size.x,8))
	var text: String = str(op.text)
	if op.get("locked",false):
		text += "\nUnlock: " + str(op.unlock)
	elif int(op.get("best",-1)) >= 0:
		text += "\nBest win: Difficulty %d." % int(op.best)
	Parts.paragraph(self,Rect2(r.position.x,r.position.y+90,r.size.x,r.size.y-90),text,30,INK,5)
	if body.has("rank_max") and body.has("rank") and can("pick"):
		difficulty()
	button("title",L.SECOND[0],"Main menu",{"do":"title"},false,"",30)
	var action: Dictionary = {"do":"choose","i":int(op.get("i",selected))}
	primary_button("start","Play",action,"Locked" if op.get("locked",false) else "")
	Parts.paragraph(self,Rect2(1300,796,600,250),progress_text(),26,PLUM,4)

func progress_text() -> String:
	if body.options.size() <= 1 and body.has("fams"):
		return "Pick a new skill from run 3 on."   # 头两局只有普通开局，不写「已解锁 1 / 1」
	var open: int = 0
	for op: Dictionary in body.options:
		if not op.get("locked",false):
			open += 1
	var tip: String = "Skills unlocked: %d / %d." % [open,body.options.size()]
	if open < body.options.size():
		tip += " See how to unlock each skill on the left."
	return tip

## 难度在说明下面：‹ 难度 N › 一行，下面写这一级多了什么。
func difficulty() -> void:
	var y: float = 396
	if rank == 0:
		Parts.idle_key(self,"lower",Rect2(1300,y,96,76),"‹","Lowest difficulty")
	else:
		button("lower",Rect2(1300,y,96,76),"‹",{},false,"",36)
	var unavailable: String = "Highest difficulty" if rank >= int(body.rank_max) else ""
	var note: String = ""
	for opt: Dictionary in body.get("ranks",[]):
		if int(opt.rank) == rank+1 and opt.get("locked",false):
			unavailable = "Still locked."
		if int(opt.rank) == rank:
			note = "No extra rules." if rank == 0 else str(opt.text)
	words(Rect2(1406,y,388,76),"Difficulty %d" % rank,36,INK,true,1)
	if unavailable != "":
		Parts.idle_key(self,"higher",Rect2(1804,y,96,76),"›",unavailable)
	else:
		button("higher",Rect2(1804,y,96,76),"›",{},false,"",36)
	Parts.paragraph(self,Rect2(1300,y+86,600,96),note,28,PLUM,2)

## 起始能力缩成一排六格：图和名字；怎样解锁写在右边说明栏。
func small_choice(i: int, op: Dictionary) -> void:
	var r := Rect2(24+i*208,104,200,330)
	var id: String = "handle%d" % i
	if selected == i:
		slab(r,GREEN,-6)
	var form: int = form_number(op,i)
	var best: int = int(op.get("best",-1))
	var title_y := 226.0 if best < 0 else 192.0
	if not draw_form(form,Rect2(r.position.x+20,r.position.y+16,160,title_y-26),op.locked):
		words(Rect2(r.position.x,r.position.y+60,r.size.x,80),"?",60,INK,true,1)
	var fg: Color = PAPER if selected == i else INK
	words(Rect2(r.position.x+6,r.position.y+title_y,r.size.x-12,96 if best < 0 else 70),form_name(op,i),28,fg,true,1,2)
	if best >= 0:
		words(Rect2(r.position.x+6,r.position.y+264,r.size.x-12,60),"Won on Difficulty %d" % best,20,fg,false,1,2)
	option(id)
	target(id,r)

## 三类物品挑一类：名字、一句话、三件招牌的图。选中的整格绿底。
func kind_row(kinds: Array, picked: int, y: float) -> void:
	var h: float = 1056-y
	words(Rect2(24,y,1232,48),"Pick one group. The rest are random.",30,PLUM,true)
	for i: int in kinds.size():
		var k: Dictionary = kinds[i]
		var r := Rect2(24+i*416,y+56,400,h-56)
		var id: String = "kind%d" % i
		var on: bool = picked == i
		if on:
			slab(r,GREEN,-6)
		else:
			draw_rect(r,INK,false,3)
		var fg: Color = PAPER if on else INK
		var icon := Rect2(r.position.x+16,r.position.y+14,64,64)
		mark("families",str(k.get("fam","")),icon,on)
		words(Rect2(r.position.x+92,r.position.y+10,r.size.x-104,72),str(k.get("name","")),40,fg,true)
		var note: String = "New this run" if k.get("new",false) else ""
		if k.get("few",false):
			note += ("  " if note != "" else "") + "Least seen"
		var ty: float = r.position.y+92
		if note != "":
			words(Rect2(r.position.x+16,ty,r.size.x-32,36),note,22,fg if on else PLUM)
			ty += 40
		# 三件招牌的名称共用两行，留出大字号下的整词换行高度。
		var size: float = 120 if h > 500 else 96
		var label_h := 56.0 if large else 44.0
		var room: float = r.end.y-ty-size-label_h-18
		ty += Parts.paragraph(self,Rect2(r.position.x+16,ty,r.size.x-32,room),str(k.get("text","")),26,fg,5)
		var cards: Array = k.get("items",[])
		for j: int in cards.size():
			var box := Rect2(r.position.x+12+j*(size+8),r.end.y-size-label_h-8,size,size)
			if on:
				slab(box,PAPER,-3)
			item(cards[j],box.grow(-4))
			words(Rect2(box.position.x-4,box.end.y+2,size+8,label_h),str(cards[j].get("name","")),18,fg,false,1,2)
		option(id)
		target(id,r)

func form_number(op: Dictionary, i: int) -> int:
	var by_id: int = FORMS.find(str(op.get("id","")))
	return by_id if by_id >= 0 else i

## 名字照数据（普通开局、合成开局……），不再用旧的造型名。
func form_name(op: Dictionary, _i: int) -> String:
	return str(op.get("name",""))

## 场景区两排，每排三种。选中的整格绿底；没解锁的是剪影，下面写怎样解锁。
func choice(i: int, op: Dictionary) -> void:
	var r := Rect2(24+(i%3)*416,104+(i/3)*486,400,466)
	var id: String = "handle%d" % i
	if selected == i:
		slab(r,GREEN,-6)
	var form: int = form_number(op,i)
	if not draw_form(form,Rect2(r.position.x+50,r.position.y+14,300,259),op.locked):
		handle_shape(form,Vector2(r.position.x+75,r.position.y+60),op.locked)
	var fg: Color = PAPER if selected == i else INK
	words(Rect2(r.position.x+10,r.position.y+281,r.size.x-20,61),form_name(op,i),38,fg,true,1)
	if op.locked:
		words(Rect2(r.position.x+16,r.position.y+346,r.size.x-32,112),"Unlock: "+str(op.unlock),24,fg,false,1,3)
	option(id)
	target(id,r)

func draw_form(i: int, dest: Rect2, locked: bool) -> bool:
	var who: String = resident_id("提手")
	var pose: String = FORMS[i]
	var tex: Texture2D = image_at("res://assets/art/characters/%s/%s.png" % [who,pose])
	if tex == null:
		return false
	var box: Array = _residents.get("poses",{}).get(who,{}).get(pose,{}).get("bounds",[])
	var region := Rect2(Vector2.ZERO,tex.get_size())
	if box.size() == 4:
		region = Rect2(box[0],box[1],box[2]-box[0],box[3]-box[1])
	var ratio: Vector2 = dest.size/region.size
	var span: Vector2 = region.size*minf(ratio.x,ratio.y)
	var to := Rect2(dest.get_center()-span*0.5,span)
	draw_texture_rect_region(tex,to,region,Color.BLACK if locked else Color.WHITE)
	return true

func handle_shape(i: int, p: Vector2, locked: bool) -> void:
	match i:
		0:
			shape([4,186,24,79,61,26,159,9,217,40,246,179,199,188,182,73,
				147,51,86,62,64,93,49,189],INK,p)
		1:
			shape([4,186,0,121,25,69,76,15,169,4,217,37,249,122,238,189,
				176,199,145,158,164,130,184,155,207,151,200,99,177,52,88,57,
				54,95,39,152,64,159,84,123,108,152,77,197],INK,p)
		2:
			shape([1,178,24,48,57,6,94,43,126,64,156,45,189,8,228,39,248,175,
				206,187,189,70,157,102,119,115,62,73,41,191],INK,p)
		3:
			shape([103,193,36,127,24,62,72,13,151,3,207,24,232,84,210,134,
				148,195,128,162,174,102,176,58,135,46,90,55,73,85,83,115,122,170],INK,p)
		4:
			shape([3,188,11,85,62,21,148,1,209,19,249,108,245,181,209,187,
				204,121,175,56,131,43,84,59,51,102,38,188],INK,p)
			shape([65,178,73,120,107,82,160,72,188,121,184,158,157,186,
				121,173,123,140,147,144,149,112,121,115,102,142,97,186],INK,p)
		5:
			shape([4,188,8,141,36,131,18,110,30,58,57,67,56,32,87,11,
				102,31,121,6,157,3,162,30,189,13,221,39,203,65,238,68,246,106,
				220,122,248,139,244,192,193,183,183,100,158,70,110,64,76,95,71,136,56,191],INK,p)
	if not locked:
		var band := Vector2(0,54 if i == 2 else 0)
		shape([95,13,151,5,163,42,107,53],PLUM,p+band)
		shape([105,15,145,8,148,16,111,22],GREEN,p+band)
		shape([117,32,145,21,139,29],PAPER,p+band)
