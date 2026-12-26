class_name BlockPrint
extends RefCounted

const Cut := preload("res://src/view/common/cut_theme.gd")
const Art := preload("res://src/view/common/item_art.gd")
const Frame := preload("res://src/view/battle/battle_frame.gd")
const PATH := "res://assets/art/blocks/press.png"
const ROW := {"方":0,"圆":1,"软":2,"气":3}

static func stamp(c: CanvasItem, shape: String, at: Vector2, dims: Vector2, variant: int,
		angle: float = 0.0, strike: bool = false, pattern: bool = false) -> void:
	var plate := Art.texture(PATH)
	var uv := Rect2(posmod(variant, 3)*416+8, int(ROW[shape])*416+8, 400,400)
	c.draw_set_transform(at, angle)
	c.draw_texture_rect_region(plate, Rect2(-dims/2, dims), uv)
	if strike:
		c.draw_set_transform(at, angle, dims / 100)
		match shape:
			"方": Cut.poly(c, [-40,-38,37,-41,40,39,-39,40], Cut.ORANGE)
			"圆":
				Cut.poly(c, [-38,-10,-23,-32,3,-40,25,-31,38,-8,35,15,17,34,-6,39,
					-30,25,-39,5], Cut.ORANGE)
				Cut.cut(c, Vector2(-26,5),Vector2(14,-20),14,Cut.INK)
			"软": Cut.poly(c, [-40,-23,-25,-39,-5,-30,5,8,-12,-3,-33,-8],Cut.ORANGE)
			"气": Cut.poly(c, [-34,0,-15,-30,9,-37,36,0,17,26,-16,27],Cut.ORANGE)
	if pattern:
		c.draw_set_transform(at, angle, dims / 100)
		_pattern(c, shape)
	c.draw_set_transform(Vector2.ZERO)

static func _pattern(c: CanvasItem, shape: String) -> void:
	match shape:
		"方":
			Cut.poly(c, [-22,-12,18,-16,20,16,-18,17], Cut.PAPER)
			Cut.poly(c, [-15,-7,12,-9,12,9,-12,10])
		"圆":
			c.draw_arc(Vector2.ZERO, 29, 0, TAU, 18, Cut.PAPER, 4)
		"软":
			Cut.cut(c, Vector2(-35,-15), Vector2(-7,10), 8)
		"气":
			Cut.cut(c, Vector2(-18,2), Vector2(23,0), 10, Cut.ME)

static func piles(c: CanvasItem, f: Frame) -> void:
	var labels: Array[Dictionary] = []
	for key: String in f.piles:
		var rect: Rect2 = f.piles[key]
		var weight := int(f.state.weights[key])
		var angle := f.angle + float(f.tilt.get(key,0))
		var fly: bool = f.kind in ["移","减"] and f.event.o == key and f.sec < f.score.hits[f.index]
		if fly:
			weight -= int(f.event.n)
			if weight <= 0:
				continue
			var scale := minf(1, Frame.block_width(weight, key[4]) / rect.size.x)
			rect = Rect2(rect.position + rect.size * Vector2(0.5,1) * (1-scale), rect.size * scale)
		if f.age("落") < 0.19 and f.previous("落").o == key:
			var u := f.age("落") / 0.19
			var grow := sin(u*PI) * (1.0-u) * f.power
			var old := rect.size
			rect.size *= Vector2(1.0+0.027*grow, 1.0-0.22*grow)
			rect.position += (old-rect.size)*Vector2(0.5,1.0)
		var at := f.board(rect.get_center())
		var variant := int(key[2]) + int(key[0]) + (1 if weight > 100 else 0)
		var impact: bool = f.kind == "落" and f.event.o == key and f.game.cursor == f.index and f.age("落") < 0.09
		var pattern := bool(f.game.options.get("patterns",false))
		if key[4] == "方" and rect.size.y > rect.size.x*1.4:
			_stack(c,f,rect,variant,impact,pattern)
		else:
			stamp(c, key[4], at, rect.size, variant, angle, impact, pattern)
		if key[4] == "气" and not (impact or f.alt or key == f.hover):
			c.draw_set_transform(at,angle)
			Cut.text(c, "气",Rect2(-25,-24,50,45),Cut.px(),Cut.INK,true)
			c.draw_set_transform(Vector2.ZERO)
		if int(f.state.pins.get(key,0)) > 0:
			nail(c, f.board(Vector2(rect.get_center().x, rect.position.y+7)), 0.7, f.angle)
		if f.alt or key == f.hover:
			labels.append({"at":at,"text":("气 " if key[4]=="气" else "")+str(weight)})
	_weights(c, labels)

static func _stack(c: CanvasItem, f: Frame, rect: Rect2, variant: int, hit: bool, pattern: bool) -> void:
	var count := clampi(roundi(rect.size.y / rect.size.x),2,4)
	var h := rect.size.y / count
	for j: int in count:
		var at := Vector2(rect.get_center().x,rect.end.y-h*(j+0.5))
		var dim := Vector2(rect.size.x * (1.0-0.047*j),h-4)
		stamp(c,"方",f.board(at),dim,variant+j,f.angle,hit and j == count-1,pattern)

static func _weights(c: CanvasItem, labels: Array[Dictionary]) -> void:
	var placed: Array[Rect2] = []
	var font := Cut.title()
	var size := Cut.px(26)
	for row: Dictionary in labels:
		var at: Vector2 = row.at
		var w := maxf(40,font.get_string_size(row.text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x+14)
		var box := Rect2(at-Vector2(w/2,20),Vector2(w,40))
		for old: Rect2 in placed:
			if old.grow(6).intersects(box):
				box.position.y = old.position.y - 48
		if box.end.y < at.y:
			c.draw_line(at, box.get_center(),Cut.PAPER,6)
		placed.append(box)
		Cut.slab(c, box.grow(3), Cut.INK, 1)
		Cut.slab(c, box, Cut.PAPER)
		Cut.text(c, row.text, box, size, Cut.INK, true)

static func nail(c: CanvasItem, at: Vector2, scale: float, angle: float) -> void:
	c.draw_set_transform(at,angle,Vector2.ONE*scale)
	Cut.poly(c, [-5,-16,8,-16,3,27,-4,38,-7,2], Cut.PAPER)
	Cut.poly(c, [-19,-25,16,-28,21,-13,-17,-9],Cut.INK)
	Cut.poly(c, [-16,-21,13,-23,15,-15,-14,-13], Cut.PAPER)
	c.draw_set_transform(Vector2.ZERO)
