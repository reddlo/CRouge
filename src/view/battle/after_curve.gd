class_name AfterCurve
extends RefCounted

const Cut := preload("res://src/view/common/cut_theme.gd")
const Analysis := preload("res://src/view/battle/after_analysis.gd")
const AREA := Rect2(159,730,1014,161)
const BASE := 810.5
var analysis: Analysis
var selected: Dictionary = {}

func point(tick: int, diff: int) -> Vector2:
	var at := tick / float(maxi(1,analysis.game.score.last_tick))
	return Vector2(AREA.position.x + at*AREA.size.x, BASE-78.0*diff/analysis.max_diff)

func select_at(pos: Vector2) -> void:
	selected = {}
	if not AREA.grow(25).has_point(pos):
		return
	var distance := INF
	for mark: Dictionary in analysis.turns:
		var delta := absf(point(mark.t,mark.d).x-pos.x)
		if delta < minf(22,distance):
			selected = mark
			distance = delta
	if selected:
		return
	for sample: Dictionary in analysis.trace:
		var dx := absf(point(sample.t,sample.d).x-pos.x)
		if dx < distance:
			selected = sample
			distance = dx

func draw(c: Control) -> void:
	Cut.text(c,"压力差",Rect2(76,647,205,62),Cut.px(34),Cut.INK,true,HORIZONTAL_ALIGNMENT_LEFT)
	var caption := "点折线回看"
	if selected:
		caption = "%.1f 秒  压力差 %+d" % [selected.t*0.1,selected.d]
	Cut.text(c,caption,Rect2(650,655,535,49),Cut.px(26),Cut.INK,false,HORIZONTAL_ALIGNMENT_RIGHT)
	Cut.text(c,"我低",Rect2(64,721,93,49),Cut.px(),Cut.ME,true)
	Cut.text(c,"对面低",Rect2(42,842,110,49),Cut.px(),Cut.FOE,true)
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
	var previous := 66.0
	var remaining := analysis.turns.size()
	for marker: Dictionary in analysis.turns:
		var x := point(marker.t,marker.d).x
		var start := clampf(x-145,previous,1210-remaining*296)
		_mark(c,marker,start)
		previous = start + 296
		remaining -= 1
	if selected:
		var on := point(selected.t,selected.d)
		c.draw_line(Vector2(on.x,AREA.position.y),Vector2(on.x,AREA.end.y),Cut.INK,3)
		Cut.slab(c,Rect2(on-Vector2(9,9),Vector2(18,18)),Cut.PAPER,2)

func _mark(c: Control, marker: Dictionary, start: float) -> void:
	var p := point(marker.t,marker.d)
	c.draw_polyline(PackedVector2Array([p,Vector2(p.x,889),Vector2(start+145,905)]),Cut.INK,3)
	Cut.slab(c,Rect2(p-Vector2(9,9),Vector2(18,18)),Cut.INK)
	Cut.slab(c,Rect2(p-Vector2(4,4),Vector2(8,8)),Cut.PAPER)
	var label := "%.1f秒 %s" % [marker.t*0.1,marker.word]
	Cut.text(c,label,Rect2(start,906,290,49),Cut.px(),Cut.INK)
