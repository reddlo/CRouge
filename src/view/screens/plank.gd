extends "res://src/view/screens/day_screen.gd"

var selected: int

func reset_page() -> void:
	super.reset_page()
	selected = 0

func hover(z: Dictionary) -> void:
	if z.get("id","").begins_with("plank"):
		selected = int(z.id.trim_prefix("plank"))

func paint() -> void:
	sky(float(top.sky),Vector2(987,-46))
	header()
	words(Rect2(53,116,1041,113),"给板铺一层",62,INK,true)
	water(570)
	shape([672,807,891,600,1019,606,1212,785],INK)
	beam(Rect2(50,569,1810,75))
	for seg: int in range(1,4):
		surface(seg)
	for i: int in body.options.size():
		var op: Dictionary = body.options[i]
		var x: float = 67+i*610
		var r := Rect2(x,255,548,208)
		var id: String = "plank%d" % i
		var live: bool = selected == i and primary(id)
		var fg: Color = INK if live else PAPER
		slab(r,LIVE if live else PLUM,-6+i*6)
		words(Rect2(x+27,271,504,66),"%d  %s  ·  %s" % [i+1,op.name,segment(op.seg)],38,fg,true)
		words(Rect2(x+28,345,496,95),op.text,27,fg,false,0,2)
		option(id)
		target(id,r,{"do":"pick","i":int(op.get("i",i))})
		if selected == i:
			var a := Vector2(x+274,459)
			var b := Vector2(354+(op.seg-1)*600,544)
			draw_polyline(PackedVector2Array([a,a+Vector2(0,19),b-Vector2(0,18),b]),INK,7)
			shape([-21,-15,23,-17,0,10],INK,b)
	paint_shelf()

func segment(n: int) -> String:
	return ["近段","中段","梢段"][n-1]

func surface(seg: int) -> void:
	var x: float = 61+(seg-1)*600
	var r := Rect2(x,550,589,75)
	var mats := PackedStringArray()
	for b: Dictionary in body.laid:
		if int(b.seg) == seg:
			mats.append(str(b.get("name",b.id)))
	var op: Dictionary = body.options[selected]
	var preview: bool = int(op.seg) == seg
	slab(r,GREEN if preview else INK,-4)
	for cut: int in 3:
		shape([1,53,48,0,56,9,22,52],PAPER,Vector2(x+22+cut*46,557))
	var name_text: String = segment(seg)+(" → "+op.name if preview else "")
	if not mats.is_empty():
		name_text += "\n"+"、".join(mats)
	words(Rect2(x+170,552,407,70),name_text,30,PAPER,true,1,2)
