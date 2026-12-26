class_name PlacementGuide
extends Control
## 拿起物品时的画面层。可放的位置、相邻影响、可合并件由持有架子的界面给出。

const Cut := preload("res://src/view/common/cut_theme.gd")
const Item := preload("res://src/view/common/item_view.gd")
var _fits: Array[Rect2] = []
var _links: Array[Dictionary] = []
var _twins: Array[Item] = []

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()

func setup(fits: Array[Rect2], links: Array[Dictionary], twins: Array[Item] = []) -> void:
	_fits.assign(fits)
	_links.assign(links)
	for view: Item in twins:
		if view not in _twins and is_instance_valid(view):
			view.flash(false)
	_twins.assign(twins)
	show()
	queue_redraw()

func clear() -> void:
	hide()
	_fits.clear()
	_links.clear()
	_twins.clear()

func _draw() -> void:
	for area: Rect2 in _fits:
		for corner: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.ONE]:
			var p := area.position + corner*area.size
			var dir := Vector2.ONE - corner*2
			var dx := p+Vector2(dir.x*minf(38,area.size.x*0.42),0)
			var dy := p+Vector2(0,dir.y*minf(38,area.size.y*0.42))
			draw_polyline(PackedVector2Array([dx,p,dy]),Cut.ME,13)
			draw_polyline(PackedVector2Array([dx,p,dy]),Cut.PAPER,5)
	var labels: Array[Rect2] = []
	for link: Dictionary in _links:
		var a: Vector2 = link.from
		var b: Vector2 = link.to
		var label := str(link.text)
		var w := minf(size.x,Cut.body().get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,Cut.px()).x+27)
		var pos := a.lerp(b,0.5)-Vector2(w/2,23)
		pos.x = clampf(pos.x,0,size.x-w)
		pos.y = clampf(pos.y,0,maxf(0,size.y-46))
		var tag := Rect2(pos,Vector2(w,46))
		for other: Rect2 in labels:
			if tag.grow(5).intersects(other):
				tag.position.y = other.position.y-53 if other.position.y > 53 else other.end.y+7
		labels.append(tag)
		Cut.cut(self,a,tag.get_center(),10,Cut.INK)
		Cut.cut(self,b,tag.get_center(),10,Cut.INK)
	for i: int in labels.size():
		Cut.slab(self,labels[i],Cut.INK,i)
		Cut.text(self,str(_links[i].text),labels[i],Cut.px(),Cut.PAPER)
