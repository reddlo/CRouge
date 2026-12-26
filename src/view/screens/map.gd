extends "res://src/view/screens/workbench.gd"

var chosen: int = 0

func reset_page() -> void:
	super.reset_page()
	chosen = 0

func hover(z: Dictionary) -> void:
	if z.get("action",{}).get("do") == "go":
		chosen = int(z.id.trim_prefix("path"))

func paint() -> void:
	if not held.is_empty():
		organize()
		return
	world.paint(self,margin,1.0,false)
	header()
	side_panel()
	for i: int in body.options.size():
		path(i,body.options[i])
	second_button(0,"tonight","看今晚的对手",{})
	if not quests.is_empty():
		second_button(1,"quests","委托  %d" % quests.size(),{})
	paint_shelf()

func hit(pos: Vector2) -> Dictionary:
	var direct: Dictionary = super.hit(pos)
	return direct

## 16：三个去处排在场景区左边三分之二，一张卡一个去处：上面是那里的样子（原画按 0.7 缩），下面是牌子。
const CARD_W := 408.0
const ART_K := 0.7

func path(i: int, place: Dictionary) -> void:
	var cx: float = 16 + i*(CARD_W+12)
	var id: String = "path%d" % i
	var selected: bool = i == chosen and primary(id)
	var action: Dictionary = {"do":"go","i":int(place.i)}
	option(id)
	target(id,Rect2(cx,96,CARD_W,672),action)
	# 那里的样子：原来按 582 宽画的一套，整体缩到这张卡里。
	var x0: float = 45 + i*619
	var y: float = [378,404,391][i]
	var tilt: float = [31,-36,22][i]
	var origin := Vector2(cx,96)-Vector2(x0,130)*ART_K
	draw_set_transform(margin+origin,0,Vector2(ART_K,ART_K))
	var landmark: bool = i == 0 and world.landmark(self,Vector2(x0+2,y+16))
	match str(place.kind):
		"摊子":
			if landmark:
				standing(place.who,x0+477,y+26,221,mood(place))
			else:
				stall(Vector2(x0+45,y-233),place,i)
		"小板":
			if not landmark:
				weeds(Vector2(x0+66,y-144))
		_:
			standing(str(place.who),x0+(467 if landmark else 292),y+tilt*0.5+4,256,mood(place))
	shape([210,80,279,17,320,15,389,84],INK,Vector2(x0,y))
	beam(Rect2(x0,y,581,49),tilt)
	draw_set_transform(margin)
	if str(place.kind) == "小板":
		for j: int in place.get("loot",[]).size():
			var drop_card: Dictionary = place.loot[j]
			item(drop_card,Rect2(origin+Vector2(x0+258+j*127,y-111)*ART_K,Vector2(126,124)*ART_K))
	# 牌子：只有名字那一条是能点的样子，其余直接写字。
	var ticket := Rect2(cx,420,CARD_W,348)
	draw_rect(ticket,PAPER)
	draw_rect(ticket,INK,false,3)
	draw_rect(Rect2(cx,420,CARD_W,64),LIVE if selected else INK)
	words(Rect2(cx+16,422,CARD_W-24,60),"%d   %s" % [i+1,place.name],36,INK if selected else PAPER,true)
	var weight: String = str(place.get("weight",""))
	var span: float = CARD_W-32
	if weight != "":
		# 14 第 10 条：路边战斗进场前写明比今晚的对手轻、差不多还是重。
		var label: String = {"轻":"比今晚的轻","差不多":"和今晚的差不多","沉":"比今晚的重"}.get(weight,weight)
		words(Rect2(cx+CARD_W-196,492,180,38),label,24,PLUM if weight == "沉" else INK,true,2)
		span = CARD_W-226
	var kind: String = {"摊子":"商店","小板":"路边战斗","事":"事件"}.get(str(place.kind),str(place.kind))
	words(Rect2(cx+16,492,span,38),"%s  ·  %s" % [kind,place.place],24,PLUM,true)
	words(Rect2(cx+16,534,CARD_W-32,150),str(place.line),26,INK,false,0,4)
	if held.is_empty():
		if not delivery(place,cx):
			words(Rect2(cx+16,700,CARD_W-32,58),str(place.reward),26,INK,true,0,2)

func delivery(place: Dictionary, x: float) -> bool:
	if not (place.get("deliver",false) or str(place.reward).contains("交出托付")):
		return false
	for q: Dictionary in quests:
		if q.get("want","") != place.who:
			continue
		if str(place.name).begins_with("送") and place.name != "送"+str(q.name):
			continue
		var r := Rect2(x+12,700,CARD_W-24,56)
		draw_rect(r,PLUM,false,3)
		words(r.grow(-3),"交给%s · %s" % [place.who,q.name],26,PLUM,false,1)
		return true
	return false

func stall(p: Vector2, place: Dictionary, i: int) -> void:
	var who: String = place.who
	if who == "倒倒":
		hanging(p,true,mood(place))
	elif who == "漏网" or who == "浅浅":
		fishing(p)
		standing(who,p.x+258,p.y+240,170,mood(place))
	elif who == "一堆":
		standing(who,p.x+239,p.y+228,258,mood(place))
	elif i == 1:
		hanging(p,false)
		standing(who,p.x+247,p.y+227,174,mood(place))
	elif i == 2:
		fishing(p)
		standing(who,p.x+258,p.y+242,164,mood(place))
	else:
		awning(p)
		standing(who,p.x+240,p.y+251,161,mood(place))

func hanging(p: Vector2, keeper: bool = true, state: String = "idle") -> void:
	shape([60,227,40,-26,72,-28,106,235],INK,p)
	shape([416,221,436,22,465,16,452,226],INK,p)
	beam(Rect2(p+Vector2(13,-12),Vector2(458,29)),36)
	draw_line(p+Vector2(89,39),p+Vector2(39,61),GREEN,12)
	draw_line(p+Vector2(435,62),p+Vector2(482,54),GREEN,11)
	if keeper:
		person("倒倒",Rect2(p+Vector2(146,6),Vector2(226,226)),state)

	for j: int in 2:
		var x: int = 143+202*j
		draw_line(p+Vector2(x,18),p+Vector2(x,123-j*52),INK,8)
		item({"id":["langtou","qizi"][j],"name":["榔头","起子"][j]},
			Rect2(p+Vector2(x-57,112-j*52),Vector2(121,110)))

func fishing(p: Vector2) -> void:
	shape([29,267,119,6,150,15,72,263],INK,p)
	shape([399,270,318,-16,356,-28,450,275],INK,p)
	shape([91,79,108,43,149,55,131,89],GREEN,p)
	shape([331,60,314,20,362,19,371,52],PLUM,p)
	var rope := PackedVector2Array([p+Vector2(114,44),p+Vector2(198,90),p+Vector2(277,74),p+Vector2(343,23)])
	draw_polyline(rope,INK,10)
	for j: int in 6:
		var u: float = j/5.0
		var x: float = 125+u*214
		var y: float = 41+sin(u*PI)*55-u*11
		draw_polyline(PackedVector2Array([p+Vector2(x,y),p+Vector2(x-35,151),p+Vector2(x+8,203)]),GREEN,6)
		draw_line(p+Vector2(x,152),p+Vector2(x+39,200),INK,6)


func awning(p: Vector2) -> void:
	shape([43,251,49,69,84,72,85,257,44,258],INK,p)
	shape([389,262,390,72,424,64,434,269],INK,p)
	shape([0,75,117,0,342,9,490,93,455,137,355,96,279,132,155,90,42,121],INK,p)
	shape([41,124,117,0,163,2,154,91],GREEN,p)
	shape([236,6,301,6,356,95,279,132],GREEN,p)
	shape([73,52,147,23,108,44],PAPER,p)


func weeds(p: Vector2) -> void:
	shape([124,158,79,90,33,80,74,75,98,89,62,21,108,76,127,132,159,65,147,146,211,96,156,159],GREEN,p)
	shape([130,153,101,44,79,12,52,6,75,-10,107,5,112,25,105,39,138,135,165,42,153,24,184,-23,205,-19,204,7,175,40,143,159],INK,p)
	shape([87,0,101,12,91,10],PAPER,p)
