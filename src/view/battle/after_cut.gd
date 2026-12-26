class_name AfterCut
extends RefCounted
## 按实际分量线性切层。保留小于一像素的层，指向同一堆滚轮逐层选取。

const Cut := preload("res://src/view/common/cut_theme.gd")
const Analysis := preload("res://src/view/battle/after_analysis.gd")
const Frame := preload("res://src/view/battle/battle_frame.gd")
const LEFT := 85.0
const PITCH := 186.0
const BOARD := 463.0
const TOP := 302.0
const SHAPES := ["方","圆","软"]
const NAMES := ["梢","中","近","近","中","梢"]

var rows: Array[Dictionary] = []
var slices: Array[Dictionary] = []
var hover: int = -1
var source: String = ""
var analysis: Analysis

func prepare(data: Analysis) -> void:
	analysis = data
	rows.clear()
	slices.clear()
	hover = -1
	source = ""
	var state := data.game.state
	var solid := 1
	var gas := 1
	for key: String in state.weights:
		if key.ends_with("气"):
			gas = maxi(gas,state.weights[key])
		else:
			solid = maxi(solid,state.weights[key])
	for j: int in 6:
		var side := 1 if j < 3 else 0
		var seg := 3-j if j < 3 else j-2
		var prefix := "%d/%d/" % [side,seg]
		var x := LEFT + j * PITCH
		var shapes: Array[String] = []
		for shape: String in SHAPES:
			if int(state.weights.get(prefix+shape,0)) > 0:
				shapes.append(shape)
		var span := (PITCH-14.0)/maxi(1,shapes.size())
		for slot: int in shapes.size():
			var key := prefix+shapes[slot]
			_stack(key,Rect2(x+slot*span+8,TOP,span-6,BOARD-TOP-7), solid,false)
		if state.weights.get(prefix+"气",0):
			_stack(prefix+"气",Rect2(x+12,BOARD+52,(PITCH-24)*0.45,57),gas,true)

func _stack(key: String, box: Rect2, maximum: int, gas: bool) -> void:
	var mass := int(analysis.game.state.weights[key])
	var area := box
	area.size.y *= float(mass) / maximum
	if not gas:
		area.position.y = box.end.y-area.size.y
	var pile := {"box":area,"first":slices.size(),"key":key,"n":mass,"gas":gas}
	var edge := area.position.y if gas else area.end.y
	for layer: Dictionary in analysis.game.state.piles[key]:
		var height := float(layer.n)*box.size.y/maximum
		var origin := Vector2(area.position.x,edge if gas else edge-height)
		var rect := Rect2(origin,Vector2(area.size.x,height))
		slices.append({"box":rect, "pile":rows.size(), "layer":layer})
		edge += height if gas else -height
	pile["last"] = slices.size()-1
	rows.append(pile)

func select_at(pos: Vector2) -> void:
	hover = -1
	source = ""
	for i: int in slices.size():
		if slices[i].box.has_point(pos):
			hover = i
			source = str(slices[i].layer.source)
			return

func cycle(by: int) -> void:
	if hover < 0:
		return
	var pile: Dictionary = rows[slices[hover].pile]
	hover = wrapi(hover+by,pile.first,pile.last+1)
	source = str(slices[hover].layer.source)

func selection() -> int:
	return int(slices[hover].layer.i) if hover >= 0 else -1

func segment_label(j: int) -> String:
	var side := 1 if j<3 else 0
	var key := "%d/%d" % [side,3-j if j<3 else j-2]
	var label := "%s %s" % [NAMES[j],analysis.game.factor(key)]
	if j in [0,5] and not ("+" in label or "−" in label):
		label = Cut.who(side)+" "+label
	return label

func draw(c: Control, origin: Vector2) -> void:
	Cut.slab(c,Rect2(56,185,1173,420),Cut.INK,2)
	Cut.slab(c,Rect2(66,196,1152,400),Cut.PAPER,1)
	_header(c)
	for j: int in 6:
		var x := LEFT+j*PITCH
		var side := 1 if j < 3 else 0
		var rect := Rect2(x+1,BOARD,PITCH-1,46)
		Cut.slab(c,rect,Cut.team(side),j)
		var label := segment_label(j)
		Cut.text(c,label,rect.grow(-5),Cut.px(),Cut.PAPER,true)
	Cut.poly(c,[627,568,639,522,646,515,661,568])
	for i: int in slices.size():
		_layer(c,i)
	for row: Dictionary in rows:
		_mass(c,row,origin)
	if hover >= 0:
		var hit: Rect2 = slices[hover].box
		c.draw_rect(hit.grow(2),Cut.INK,false,3)
		Cut.cut(c,hit.position,Vector2(hit.end.x,hit.position.y),5,Cut.PAPER)

func _header(c: Control) -> void:
	Cut.text(c,"板的切面",Rect2(96,207,193,52),Cut.px(32),Cut.INK,true,HORIZONTAL_ALIGNMENT_LEFT)
	var caption := "点一层看它落下  ·  滚轮逐层选"
	if hover >= 0:
		var layer: Dictionary = slices[hover].layer
		var key := str(rows[slices[hover].pile].key)
		var name := analysis.game.label(layer.source)
		caption = "%.1f 秒  %s落%s，这层剩 %d" % [layer.t*0.1,name,key[4],layer.n]
	if slices.is_empty():
		caption = "板上什么都没留下"
	Cut.text(c,caption,Rect2(310,206,863,52),Cut.px(27),Cut.FOE,false,HORIZONTAL_ALIGNMENT_RIGHT)

func _layer(c: Control, i: int) -> void:
	var part := slices[i]
	var layer: Dictionary = part.layer
	var rect: Rect2 = part.box
	var ref := str(layer.source)
	var cell := int(analysis.stats.get(ref,{}).get("cell",0))
	var side := analysis.game.actor_side(ref)
	var tint := Cut.team(side) if side != -1 else Cut.INK
	var ink := Cut.INK if source and source != ref else tint
	if i % 2 == 0 and not source:
		ink = Cut.INK
	c.draw_rect(rect,ink)
	if rect.size.y > 3.5:
		c.draw_rect(Rect2(rect.position,Vector2(rect.size.x,1.9)),Cut.PAPER)
	if rect.size.y < 6 or cell == 0:
		return
	if ref in analysis.game.planks:
		var center := rect.get_center()
		var h := minf(9,rect.size.y*0.36)
		Cut.cut(c,center-Vector2(10,h),center+Vector2(10,h),6)
		Cut.cut(c,center-Vector2(-10,h),center+Vector2(-10,h),6)
		return
	var count := (cell-1)%3+1
	var angle := floori((cell-1)/3.0)-1
	var dx := minf(15,rect.size.x/5.0)
	var dy := minf(13,rect.size.y*0.33)
	for j: int in count:
		var p := rect.get_center() + Vector2((j-(count-1)*0.5)*dx,0)
		var d := Vector2(angle*dx*0.6,dy)
		Cut.cut(c,p-d,p+d,minf(5,dy*0.67),Cut.PAPER)

func _mass(c: Control, row: Dictionary, origin: Vector2) -> void:
	var rect: Rect2 = row.box
	var label := "%s %d" % [row.key[4],row.n]
	var area := Rect2(rect.position.x+1,rect.position.y-40,rect.size.x-2,35)
	if row.gas:
		area = Rect2(rect.end.x+1,523,91,44)
	elif rect.size.x<86:
		label = str(row.n)
	# 三堆并排时柱距只有 57 像素。保持字高，横向收窄并不限绘制宽度，四位数不能截尾。
	var font := Cut.title()
	var point := Cut.px()
	var width := font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,point).x
	var ratio := minf(1.0,area.size.x/maxf(width,1.0))
	var pen := area.get_center()+Vector2(-width*ratio,font.get_ascent(point)-font.get_descent(point))*0.5
	c.draw_set_transform(origin+pen.round(),0,Vector2(ratio,1))
	c.draw_string(font,Vector2.ZERO,label,HORIZONTAL_ALIGNMENT_LEFT,-1,point,Cut.INK)
	c.draw_set_transform(origin)
