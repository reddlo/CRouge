extends "res://src/view/screens/day_screen.gd"

var chosen: int = 0

func reset_page() -> void:
	super.reset_page()
	chosen = 0

func hover(z: Dictionary) -> void:
	if z.get("action",{}).get("do") == "go":
		chosen = int(z.id.trim_prefix("path"))

func paint() -> void:
	sky(float(top.sky))
	far_board(Vector2(1555,191))
	water(438)
	for i: int in body.options.size():
		path(i,body.options[i])
	header()
	paint_shelf()

func path(i: int, place: Dictionary) -> void:
	var x: float = 45 + i*619
	var y: float = [378,404,391][i]
	var tilt: float = [31,-36,22][i]
	var id: String = "path%d" % i
	var selected: bool = i == chosen and primary(id)
	var action: Dictionary = {"do":"go","i":int(place.i)}
	option(id)
	target(id,Rect2(x,132,582,601),action)
	match str(place.kind):
		"摊子":
			stall(Vector2(x+45,y-233))
		"小板":
			weeds(Vector2(x+66,y-144))
			for j: int in place.get("loot",[]).size():
				var drop_card: Dictionary = place.loot[j]
				item(drop_card,Rect2(x+258+j*127,y-111,126,124))
		_:
			person(str(place.who),Rect2(x+130,y-299,309,313))
	shape([210,80,279,17,320,15,389,84],INK,Vector2(x,y))
	beam(Rect2(x,y,581,49),tilt)
	var ticket := Rect2(x+8,468,565,260)
	slab(ticket,PAPER,-4)
	slab(Rect2(x+8,461,565,78),LIVE if selected else INK,-1)
	words(Rect2(x+26,464,528,70),"%d   %s" % [i+1,place.name],41,INK if selected else PAPER,true)
	words(Rect2(x+30,543,521,43),"%s  ·  %s  ·  %s" % [place.kind,place.place,place.who],25,PLUM,true)
	words(Rect2(x+30,582,522,98),str(place.line),26,INK,false,0,3)
	if held.is_empty():
		words(Rect2(x+30,676,524,44),str(place.reward),29,INK,true)

func stall(p: Vector2) -> void:
	shape([43,251,49,69,84,72,85,257,44,258],INK,p)
	shape([389,262,390,72,424,64,434,269],INK,p)
	shape([0,75,117,0,342,9,490,93,455,137,355,96,279,132,155,90,42,121],INK,p)
	shape([41,124,117,0,163,2,154,91],GREEN,p)
	shape([236,6,301,6,356,95,279,132],GREEN,p)
	shape([73,52,147,23,108,44],PAPER,p)
	item({"id":"dadutan","name":"大肚坛"},Rect2(p+Vector2(95,117),Vector2(156,129)))
	item({"id":"yaxiangdi","name":"压箱底"},Rect2(p+Vector2(241,123),Vector2(148,134)))

func weeds(p: Vector2) -> void:
	shape([124,158,79,90,33,80,74,75,98,89,62,21,108,76,127,132,159,65,147,146,211,96,156,159],GREEN,p)
	shape([130,153,101,44,79,12,52,6,75,-10,107,5,112,25,105,39,138,135,165,42,153,24,184,-23,205,-19,204,7,175,40,143,159],INK,p)
	shape([87,0,101,12,91,10],PAPER,p)
