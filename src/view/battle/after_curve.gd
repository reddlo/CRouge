class_name AfterCurve
extends RefCounted

const Cut := preload("res://src/view/common/cut_theme.gd")
const Analysis := preload("res://src/view/battle/after_analysis.gd")
const AREA := Rect2(179,671,1004,123)
const BASE := 732.5
var analysis: Analysis
var selected: Dictionary = {}

func point(tick: int, diff: int) -> Vector2:
	var at := tick / float(maxi(1,analysis.game.score.last_tick))
	return Vector2(AREA.position.x + at*AREA.size.x, BASE-59.0*diff/analysis.max_diff)

func card_box(slot: int) -> Rect2:
	var pitch := 1162.0/maxi(1,analysis.turns.size())
	return Rect2(62+slot*pitch,822,pitch-12,126)

func select_at(pos: Vector2) -> void:
	selected = {}
	for i: int in analysis.turns.size():
		if card_box(i).has_point(pos):
			selected = analysis.turns[i]
			return
	if not AREA.grow(21).has_point(pos):
		return
	var distance := INF
	for mark: Dictionary in analysis.turns:
		var p := point(mark.t,mark.d)
		var delta := absf(p.x-pos.x)
		var cost := delta+absf(p.y-pos.y)*0.08
		if delta < 17 and cost < distance:
			selected = mark
			distance = cost
	if selected:
		return
	for sample: Dictionary in analysis.trace:
		var dx := absf(point(sample.t,sample.d).x-pos.x)
		if dx < distance:
			selected = sample
			distance = dx

func draw(c: Control) -> void:
	Cut.text(c,"压力差",Rect2(76,615,188,48),Cut.px(32),Cut.INK,true,HORIZONTAL_ALIGNMENT_LEFT)
	var caption := "点折线或下方转折重放"
	if selected:
		caption = "%.1f 秒  %s" % [selected.t*0.1,lead(int(selected.d))]
	Cut.text(c,caption,Rect2(585,614,600,49),Cut.px(26),Cut.INK,false,HORIZONTAL_ALIGNMENT_RIGHT)
	Cut.text(c,"歪向我",Rect2(36,659,137,49),Cut.px(),Cut.ME,true)
	Cut.text(c,"歪向对面",Rect2(27,752,146,49),Cut.px(),Cut.FOE,true)
	c.draw_line(Vector2(AREA.position.x,BASE),Vector2(AREA.end.x,BASE),Cut.INK,3)
	var prev := Vector2(AREA.position.x,BASE)
	for entry: Dictionary in analysis.trace:
		var p := point(entry.t,entry.d)
		var elbow := Vector2(p.x,prev.y)
		var tint := Cut.ME if prev.y < BASE else Cut.FOE
		if absf(prev.y-BASE) > 1 and p.x-prev.x > 0.1:
			c.draw_rect(Rect2(prev.x,minf(BASE,prev.y),p.x-prev.x,absf(BASE-prev.y)),tint)
		c.draw_line(prev,elbow,Cut.INK,5)
		c.draw_line(elbow,p,Cut.INK,5)
		prev = p
	for i: int in analysis.turns.size():
		_mark(c,analysis.turns[i],card_box(i))
	if selected:
		var on := point(selected.t,selected.d)
		c.draw_line(Vector2(on.x,AREA.position.y),Vector2(on.x,AREA.end.y),Cut.INK,3)
		Cut.slab(c,Rect2(on-Vector2(10,10),Vector2(20,20)),Cut.INK,2)
		Cut.slab(c,Rect2(on-Vector2(6,6),Vector2(12,12)),Cut.PAPER,2)

static func lead(diff: int) -> String:
	if not diff:
		return "平手"
	return "%s多 %d" % [Cut.who(0 if diff>0 else 1),absi(diff)]

func _mark(c: Control, marker: Dictionary, box: Rect2) -> void:
	var p := point(marker.t,marker.d)
	var link := Vector2(box.get_center().x,box.position.y+3)
	c.draw_polyline(PackedVector2Array([p,Vector2(p.x,800),link]),Cut.INK,3)
	Cut.slab(c,Rect2(p-Vector2(9,9),Vector2(18,18)),Cut.INK)
	Cut.slab(c,Rect2(p-Vector2(4,4),Vector2(8,8)),Cut.PAPER)
	var active := int(selected.get("i",-1)) == int(marker.i)
	var dye := Cut.team(0 if marker.d>0 else 1) if marker.d else Cut.INK
	var ink := Cut.PAPER if active else Cut.INK
	Cut.slab(c,box,Cut.INK,1)
	Cut.slab(c,box.grow(-4),Cut.INK if active else Cut.PAPER,1)
	var left := box.position.x+10.0
	var top := box.position.y
	var band := Rect2(left,top+4,box.size.x-20,39)
	Cut.slab(c,band,dye)
	Cut.text(c,"%.1f 秒" % (marker.t*0.1),band.grow(-4),Cut.px(26),Cut.PAPER,true)
	var tip := band.end-Vector2(30,19)
	Cut.poly(c,[tip.x-6,tip.y-11,tip.x+10,tip.y,tip.x-6,tip.y+10],Cut.PAPER)
	Cut.text(c,marker.word,Rect2(left,top+44,box.size.x-20,38),Cut.px(26),ink)
	var line := "%s → %s" % [lead(int(marker.before)),lead(int(marker.d))]
	Cut.text(c,line,Rect2(left,top+80,box.size.x-20,38),Cut.px(),ink)
