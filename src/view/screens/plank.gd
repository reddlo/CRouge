extends "res://src/view/screens/workbench.gd"
## 旧的三选一只发 pick。收到 lay 时，同一块板展开三段，每段各画两个铺位。
var selected: int
var aiming: int
var manual: bool
var offers: Array

func reset_page() -> void:
	super.reset_page()
	selected = 0
	aiming = 0
	manual = allowed.has("lay")
	offers = body.options

func paving() -> bool:
	return held.get("id","").begins_with("plank")

func hover(z: Dictionary) -> void:
	var id: String = z.get("id","")
	if id.begins_with("plank") and not paving():
		selected = int(id.trim_prefix("plank"))
	if id.begins_with("seg") and paving():
		aiming = int(id.trim_prefix("seg"))

func take(z: Dictionary) -> void:
	if not z.id.begins_with("plank"):
		super.take(z)
		return
	selected = int(z.id.trim_prefix("plank"))
	aiming = first_open()
	super.take(z)

func drop(z: Dictionary) -> void:
	if not paving():
		super.drop(z)
		return
	var id: String = z.get("id","")
	if id.begins_with("seg"):
		lay(int(id.trim_prefix("seg")))
	elif id.begins_with("plank") and id != held.id:
		take(z)
	else:
		back()

func activate(z: Dictionary) -> void:
	if z.id.begins_with("seg"):
		show_error("先拿起一块板材")
	else:
		super.activate(z)

func lay(seg: int) -> void:
	var why: String = blocked(seg)
	if why != "":
		show_error(why)
		return
	var op: Dictionary = offers[selected]
	send({"do":"lay","i":int(op.get("i",selected)),"seg":seg})

func first_open() -> int:
	for seg: int in range(1,4):
		if blocked(seg) == "":
			return seg
	return 0

func blocked(seg: int) -> String:
	var op: Dictionary = offers[selected]
	for place: Variant in op.get("segments",[]):
		if place is Dictionary and int(place.seg) == seg:
			return "" if place.get("ok",true) else str(place.get("why","铺不了"))
	var allowed_segments: Array = op.get("segs",[])
	if not allowed_segments.is_empty():
		var names := PackedStringArray()
		for k: Variant in allowed_segments:
			if int(k) == seg:
				return ""
			names.append(segment(int(k)))
		return "只能铺在"+"、".join(names)
	return ""

func segment(n: int) -> String:
	return ["近段","中段","梢段"][n-1]

func paint() -> void:
	sky(float(top.sky),Vector2(987,-46))
	header()
	var title: String = "给板铺一层"
	if manual:
		title = "铺到哪一段？" if paving() else "挑一块板材"
		if body.get("displaced") != null:
			title = "换下来的，挪去哪？"
	words(Rect2(53,112,1098,105),title,61,INK,true)
	if manual and can("leave") and not paving():
		button("skip",Rect2(1545,126,318,80),"不拿",{"do":"leave"})
	water(562)
	shape([672,807,891,600,1019,606,1212,785],INK)
	for i: int in offers.size():
		candidate(i)
	beam(Rect2(50,505,1810,143),-4)
	for seg: int in range(1,4):
		surface(seg)
	instruction()
	paint_shelf()

func candidate(i: int) -> void:
	var op: Dictionary = offers[i]
	var x: float = 960+(i-(offers.size()-1)*0.5)*610-274
	var r := Rect2(x,225,548,207)
	var id: String = "plank%d" % i
	var live: bool = selected == i and primary(id)
	var fg: Color = INK if live else PAPER
	var fill: Color = LIVE if live else (GREEN if i == selected else PLUM)
	slab(r,fill,-6+i*6)
	var info: String = str(op.name)
	if not manual:
		info += "  ·  "+segment(int(op.seg))
	words(Rect2(x+27,234,504,67),"%d  %s" % [i+1,info],38,fg,true)
	words(Rect2(x+28,302,496,121),op.text,27,fg,false,0,3)
	if not paving():
		option(id)
	var act: Dictionary = {} if manual else {"do":"pick","i":int(op.get("i",i))}
	target(id,r,act,"",{},manual)
	if selected == i:
		var dest: int = aiming if paving() else (0 if manual else int(op.seg))
		if dest > 0:
			var a := Vector2(x+274,427)
			var b := Vector2(354+(dest-1)*600,501)
			draw_polyline(PackedVector2Array([a,a+Vector2(0,19),b-Vector2(0,18),b]),INK,7)
			shape([-21,-15,23,-17,0,10],INK,b)

func surface(seg: int) -> void:
	var x: float = 61+(seg-1)*600
	var rect := Rect2(x,516,589,120)
	var mats: Array = []
	for b: Dictionary in body.laid:
		if int(b.seg) == seg:
			mats.append(b)
	var why: String = blocked(seg) if manual else ""
	var active: bool = aiming == seg if paving() else (not manual and int(offers[selected].get("seg",0)) == seg)
	var primary_seg: bool = paving() and (aiming if aiming > 0 and blocked(aiming) == "" else first_open()) == seg
	var fill: Color = PLUM if why != "" else (GREEN if active or paving() else PAPER)
	var fg: Color = PAPER if fill != PAPER else INK
	slab(rect,fill,-4)
	if primary_seg:
		main_id = "seg%d" % seg
		_accent = main_id
		slab(Rect2(x+5,518,148,112),LIVE,-3)
	words(Rect2(x+7,518,142,110),segment(seg),35,INK if primary_seg else fg,true,1)
	if why != "":
		words(Rect2(x+163,524,406,100),why,29,PAPER,false,1,2)
	else:
		for j: int in 2:
			grain(Rect2(x+159+j*211,525,201,98),mats[j] if j < mats.size() else {},fill)
	if manual:
		var id: String = "seg%d" % seg
		target(id,rect,{},why if paving() else "")
		if paving():
			option(id)

func grain(area: Rect2, material: Dictionary, fill: Color) -> void:
	var p: Vector2 = area.position
	if not material.is_empty():
		slab(area,INK,-4)
		words(area.grow(-5),str(material.get("name",material.id)),28,PAPER,true,1,2)
	else:
		var ink: Color = PLUM if fill == PAPER else PAPER
		shape([0,9,190,2,200,9,99,12],ink,p)
		shape([0,94,22,83,195,90,133,94],ink,p)
		shape([19,57,81,42,157,41,106,48],ink,p)

func instruction() -> void:
	if not manual or guiding() or (not held.is_empty() and not paving()):
		return
	var tip: String = "拿起一块，拖到板上。也可以点一下拿起，再点要铺的段。"
	if paving():
		tip = str(offers[selected].name)+"　选一段铺上"
		if aiming > 0 and blocked(aiming) != "":
			tip = blocked(aiming)
		if message != "":
			tip = message
		button("put_back",Rect2(1563,661,301,71),"放下")
	slab(Rect2(56,659,1467,75),INK,-3)
	words(Rect2(79,660,1416,71),tip,27,PAPER,false,0,2)

func paint_front() -> void:
	if not paving():
		super.paint_front()
		return
	if not keyboard:
		front.cursor = (pointer-Vector2(0,74)).clamp(Vector2(160,65),Vector2(1760,995))
		front.label = str(offers[selected].name)
