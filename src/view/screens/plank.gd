extends "res://src/view/screens/workbench.gd"
const Parts := preload("res://src/view/screens/page_parts.gd")
## 旧的三选一只发 pick。收到 lay 时，同一块板展开三段，每段各画两个铺位。
var selected: int
var aiming: int
var manual: bool
var offers: Array
var replace_seg: int
var spare: bool
var replacing: int
var hover_seg: int = 0

func reset_page() -> void:
	super.reset_page()
	selected = 0
	aiming = 0
	manual = allowed.has("lay")
	spare = body.options.is_empty()
	offers = body.spare if spare else body.options
	replace_seg = 0
	replacing = 0

func paving() -> bool:
	return held.get("id","").begins_with("plank")

func hover(z: Dictionary) -> void:
	var id: String = z.get("id","")
	if id.begins_with("replace") and overlay == "replace":
		replacing = int(id.trim_prefix("replace"))
	# 鼠标路过不改选中（去点右下主按钮会路过别的木板、别的段）；键盘挪焦点才跟着换。
	if id.begins_with("plank") and not paving() and keyboard:
		selected = int(id.trim_prefix("plank"))
	hover_seg = 0
	if id.begins_with("seg") and id != "seg_here" and paving():
		# 停在一段上（鼠标或方向键）只预览这一段；要铺哪段就点那段，主按钮照旧铺到第一个空段
		hover_seg = int(id.trim_prefix("seg"))

func take(z: Dictionary) -> void:
	if not z.id.begins_with("plank"):
		super.take(z)
		return
	selected = int(z.id.trim_prefix("plank"))
	aiming = 0   # 第七轮试玩（0982–0986）：拿起来不替玩家挑段，点了哪一段才铺
	super.take(z)

## 手上拿着一块时按住另一块拖：换成拖那一块（0980–0981）。
func lift_while_held(z: Dictionary) -> bool:
	return str(z.get("id","")).begins_with("plank") and z.id != held.get("id","")

func drop(z: Dictionary) -> void:
	if not paving():
		super.drop(z)
		return
	var id: String = z.get("id","")
	if id == "seg_here":
		if aiming > 0 and blocked(aiming) == "":
			lay(aiming)
		else:
			show_error("Pick a zone.")
	elif id.begins_with("seg"):
		lay(int(id.trim_prefix("seg")))
	elif id.begins_with("plank") and id != held.id:
		take(z)
	else:
		back()

func _activate(z: Dictionary) -> void:
	if z.id == "switch":
		spare = not spare
		offers = body.spare if spare else body.options
		aiming = 0
		selected = 0
	elif z.id.begins_with("seg"):
		show_error("Pick a plank first.")
	else:
		super.activate(z)

func lay(seg: int) -> void:
	var why: String = blocked(seg)
	if why != "":
		show_error(why)
		return
	if here(seg).size() >= int(body.get("per_seg",2)):
		replace_seg = seg
		replacing = 0
		open_panel("replace")
		return
	send(command(seg))

func command(seg: int) -> Dictionary:
	var a := {"do":"lay","seg":seg}
	a["spare" if spare else "i"] = int(offers[selected].get("i",selected))
	return a

func here(seg: int) -> Array[Dictionary]:
	var mats: Array[Dictionary] = []
	for b: Dictionary in body.laid:
		if int(b.seg) == seg:
			mats.append(b)
	return mats

func has_room() -> bool:
	for seg: int in range(1,4):
		if blocked(seg) == "" and here(seg).size() < int(body.get("per_seg",2)):
			return true
	return false

func first_open() -> int:
	var full: int = 0
	for seg: int in range(1,4):
		if blocked(seg) != "":
			continue
		if here(seg).size() < int(body.get("per_seg",2)):
			return seg
		if not full:
			full = seg
	return full

func blocked(seg: int) -> String:
	var op: Dictionary = offers[selected]
	for place: Variant in op.get("segments",[]):
		if place is Dictionary and int(place.seg) == seg:
			return "" if place.get("ok",true) else str(place.get("why","No room."))
	var allowed_segments: Array = op.get("segs",[])
	if not allowed_segments.is_empty():
		var names := PackedStringArray()
		for k: Variant in allowed_segments:
			if int(k) == seg:
				return ""
			names.append(segment(int(k)))
		var why: String = op.get("seg_why",{}).get(str(seg),"")
		return why if why != "" else "Only fits "+", ".join(names)
	return ""

## 木板卡第二行：能铺哪几段，照骨架给的 segs 写（「只能铺在内侧」的木板写「能铺：内侧」）。怎么拿、怎么铺写在下面那行提示里。
static func seg_line(op: Dictionary) -> String:
	var names: PackedStringArray = []
	for k: Variant in op.get("segs",[1,2,3]):
		names.append(["Inner","Middle","Outer"][clampi(int(k),1,3)-1])
	return "Fits: "+", ".join(names)

func segment(n: int) -> String:
	return ["Inner","Middle","Outer"][n-1]

## 16：信息栏、系统区照旧；左边场景区上面是可拿的木板，下面是跷跷板的三段；
## 右边说明栏写选中那块木板的说明和铺下去会怎样，下面次按钮（换着看、不拿、放下），主按钮拿起或铺下；
## 最下面是我的区（架子和背包），停在一件上，右边换成那件的物品卡。
func paint() -> void:
	header()
	side_panel()
	mine_edge()
	var title: String = "Pick a plank"
	if manual:
		title = "Which zone?" if paving() else "Pick up"
		if spare or body.get("displaced") != null:
			title = "Where should the old plank go?"
	words(Rect2(24,94,1232,80),title,52,INK,true)
	for i: int in offers.size():
		candidate(i)
	beam(Rect2(16,460,1248,150),-2)
	for seg: int in range(1,4):
		surface(seg)
	instruction()
	detail()
	buttons()
	paint_shelf()

## 说明栏：选中那块木板叫什么、做什么；铺的时候再写这一段铺下去会怎样。
func detail() -> void:
	var r: Rect2 = info_card(L.SECOND[0].position.y-15)
	var op: Dictionary = offers[selected]
	words(Rect2(r.position.x,r.position.y,r.size.x-90,64),str(op.name),44,INK,true)
	UI.draw(self,"info-rule",Rect2(r.position.x,r.position.y+66,r.size.x,8))
	var used: float = Parts.paragraph(self,Rect2(r.position.x,r.position.y+84,r.size.x,170),str(op.text),28,INK,5)
	var note: String = ""
	var look: int = hover_seg if hover_seg > 0 else aiming
	if paving() and look > 0:
		note = blocked(look)
		if note == "" and changes.query.is_valid():
			note = lay_note(command(look),"")
	elif not manual:
		note = "Lay in " + segment(int(op.seg))
	Parts.paragraph(self,Rect2(r.position.x,r.position.y+100+used,r.size.x,150),note,26,PLUM,4)

## 次按钮一排在主按钮上面；主按钮：没拿起时「拿起这块」，拿起后「铺到某一段」。
func buttons() -> void:
	var row: Array = []
	# 换下来的木板，三段都铺满了：主按钮是「不要了」，硬要铺就点「拿起这块」去换掉别的（不再来回顶）
	var spare_full: bool = manual and spare and can("leave") and not paving() and not has_room()
	if manual and can("leave") and not paving():
		if not body.options.is_empty() and not body.get("spare",[]).is_empty():
			row.append(["switch","New plank" if spare else "Old plank",{}])
		if spare_full:
			row.append(["take_plank","Pick up",{}])
		else:
			row.append(["skip","Skip",{"do":"leave"}])
	if paving():
		row.append(["put_back","Put down",{}])
	for i: int in row.size():
		row_button(i,row.size(),row[i][0],row[i][1],row[i][2])
	if not manual:
		primary_button("take_plank","Take plank",{"do":"pick","i":int(offers[selected].get("i",selected))})
	elif spare_full:
		primary_button("skip","Skip",{"do":"leave"})
	elif not paving():
		primary_button("take_plank","Pick up",{})
	else:
		# 第七轮试玩（0982–0986）：原来拿起来以后同一个位置变成「铺到中间」，连点两下就铺掉了。
		# 拿起以后主按钮灰着，写「点要铺的那一段」；点了哪一段（或键盘挪到那一段按确认）才铺。
		var why: String = "Pick one of the 3 zones above." if first_open() > 0 else "No room."
		primary_button("seg_here","Pick a zone." if first_open() > 0 else "No room.",{},why)

func activate(z: Dictionary) -> void:
	if z.id == "take_plank" and manual:
		take(zone("plank%d" % selected))
	elif z.id == "seg_here":
		show_error("Pick a zone.")
	else:
		_activate(z)

func candidate(i: int) -> void:
	var op: Dictionary = offers[i]
	var x: float = 24+i*416
	var r := Rect2(x,186,400,240)
	var id: String = "plank%d" % i
	var fg: Color = PAPER if i == selected else INK
	slab(r,GREEN if i == selected else PAPER,-4+i*4)
	if i != selected:
		draw_rect(r,INK,false,3)
	# 跟物品货卡一个样子：图在上、字在下（名字，下面一行铺哪一段）；整句说明在右边说明栏
	var icon := Rect2(x+200-78,192,156,118)   # 约卡片高度的一半，裁掉图标上方的空白
	if mark_tight("planks",op.get("id",op.name),icon,i == selected):
		tip(icon,"Plank · "+str(op.name),str(op.get("text","")))
	words(Rect2(x+12,314,376,52),str(op.name),34,fg,true,1)
	var where: String = "Lay in "+segment(int(op.get("seg",1))) if not manual else seg_line(op)
	words(Rect2(x+12,368,376,50),where,24,fg,false,1)
	if not paving():
		option(id)
	var act: Dictionary = {} if manual else {"do":"pick","i":int(op.get("i",i))}
	target(id,r,act,"",{},manual)
	if selected == i:
		var dest: int = aiming if paving() else (0 if manual else int(op.seg))
		if dest > 0:
			var a := Vector2(x+200,426)
			var b := Vector2(24+(dest-1)*416+60,462)
			draw_polyline(PackedVector2Array([a,a+Vector2(0,12),b-Vector2(0,12),b]),INK,6)
			shape([-18,-13,20,-15,0,9],INK,b)

func surface(seg: int) -> void:
	var x: float = 24+(seg-1)*416
	var rect := Rect2(x,470,400,130)
	var mats: Array[Dictionary] = here(seg)
	var why: String = blocked(seg) if manual else ""
	var active: bool = aiming == seg if paving() else (not manual and int(offers[selected].get("seg",0)) == seg)
	# 不能铺的段变灰（跟木板图标下面那排三格里的空格同一个意思），能铺、正对着的那段绿
	var fill: Color = IDLE_FILL if why != "" else (GREEN if active else PAPER)
	var fg: Color = IDLE_INK if why != "" else (PAPER if fill != PAPER else INK)
	slab(rect,fill,-3)
	words(Rect2(x+6,474,112,122),segment(seg)+"\n×%d" % arm(seg),30,fg,true,1,2)
	if why != "":
		words(Rect2(x+124,476,268,118),why,24,IDLE_INK,false,1,3)
	else:
		for j: int in 2:
			grain(Rect2(x+124+j*136,478,128,114),mats[j] if j < mats.size() else {},fg)
	if manual:
		var id: String = "seg%d" % seg
		target(id,rect,command(seg) if paving() else {},why if paving() else "")
		if paving():
			option(id)

## 铺好的木板：图标，下面写名字（悬停看说明）；空位是虚线框。
func grain(area: Rect2, material: Dictionary, ink: Color) -> void:
	if not material.is_empty():
		var name: String = str(material.get("name",material.get("id","")))
		var icon := Rect2(area.get_center().x-32,area.position.y+2,64,64)
		if mark("planks",material.get("id",name),icon,true):
			tip(icon,"Plank · "+name,str(material.get("text","")))
			words(Rect2(area.position.x,area.position.y+68,area.size.x,area.size.y-68),name,24,ink,true,1,1)
		else:
			slab(area,INK)
			words(area.grow(-5),name,24,PAPER,true,1,3)
		return
	for side: Array in [[area.position,Vector2(area.end.x,area.position.y)],[Vector2(area.end.x,area.position.y),area.end],
			[area.end,Vector2(area.position.x,area.end.y)],[Vector2(area.position.x,area.end.y),area.position]]:
		draw_dashed_line(side[0],side[1],ink,3,10)
	words(area,"空",24,ink,false,1)

## 场景区最下面一行提示，直接写字，不画成牌子。
func instruction() -> void:
	if not manual or guiding() or (not held.is_empty() and not paving()):
		return
	var tip: String = "Pick a plank, then a zone. Or drag it there."
	if paving():
		tip = "Pick a zone for %s." % offers[selected].name
		if aiming > 0 and here(aiming).size() >= int(body.get("per_seg",2)):
			var mats: Array[Dictionary] = here(aiming)
			tip = "Full. Pick this zone to replace %s or %s." % [mats[0].name,mats[1].name]
		if message != "":
			tip = message
	Parts.paragraph(self,Rect2(24,632,1232,130),tip,28,PLUM,3)

func lay_note(action: Dictionary, fallback: String) -> String:
	var result: Dictionary = changes.request(action)
	if not result.get("ok",true):
		return str(result.error)
	var title: String = "%s in %s" % [offers[selected].name,segment(int(action.seg))]
	for delta: Dictionary in result.get("cards",[]):
		if not delta.get("plank",false) or delta.id != offers[selected].id or delta.get("after") == null:
			continue
		var lines: Array = delta.after.get("lines",[])
		if not lines.is_empty():
			return title+"  "+Live.Detail.effect(lines[0])
	return title if not result.is_empty() else fallback

func paint_overlay() -> void:
	if overlay != "replace":
		super.paint_overlay()
		return
	var op: Dictionary = offers[selected]
	var mats: Array[Dictionary] = here(replace_seg)
	popup(Rect2(141,86,1635,890),"Put %s in %s" % [op.name,segment(replace_seg)],44)
	words(Rect2(221,287,1483,98),op.text,33,PLUM,false,0,2)
	beam(Rect2(199,408,1510,42),-12)
	for i: int in mats.size():
		var x: float = 230+749*i
		var z: Dictionary = command(replace_seg)
		z.replace = i
		var id: String = "replace%d" % i
		words(Rect2(x,485,681,149),mats[i].get("text",""),30,INK,false,0,4)
		button(id,Rect2(x,666,681,109),"Replace %s" % mats[i].name,z,replacing == i)
		option(id)
	words(Rect2(243,819,889,87),"You can move the old plank.",31,PLUM)
	button("back",Rect2(1278,819,382,87),"Back")

func paint_front() -> void:
	if not paving():
		super.paint_front()
		return
	if not keyboard:
		front.cursor = (pointer-Vector2(0,74)).clamp(Vector2(160,65),Vector2(1760,995))
		front.label = str(offers[selected].name)

## 说明栏在右边：停在架子上的一件，右边换成那件的物品卡。
func reading_area() -> Rect2:
	if overlay != "":
		return super.reading_area()
	return side_read_rect()

func arm(seg: int) -> int:
	var arms: Array = top.get("arms",[1,2,3])
	return int(arms[seg-1]) if arms.size() >= seg else seg

## 17：铺木板这一步不能挪物品（骨架 can 里只有 lay、leave）。按住架子上的物品想拖去合成时，当场说一句，不再没反应。
func click(down: bool) -> void:
	if down and held.is_empty() and overlay == "" and hit(pointer).get("id","").begins_with("own") and not can("move"):
		show_error("Finish laying planks before moving items.")
	super.click(down)
